import httpx
import pytest

from imports import __main__ as cli
from imports.datasets import DATASETS
from imports.layers import COLUMNS, LAYERS, import_layer
from imports.wifi import WIFI_SOURCES, LayerError, fetch_wifi, import_wifi

BOGOTA = LAYERS["bogota-zonas-wifi"]
CALI_CSV_URL = (
    "https://datos.cali.gov.co/dataset/e5713540-c470-4f5f-8d06-e80d0f732b27/resource"
    "/dbe631ec-92ed-46d0-86ea-98224cbffe32/download/zonas-wi-fi-de-cali-2025.csv"
)
CALI_HEADER = (
    "NOMBRE DE LA ZONA WIFI;DIRECCIÓN;BARRIO;COMUNA;CODIGO;Latitud;Longitud;"
    "CORREO ELECTRÓNICO;PROVEEDOR CONECTIVIDAD;VELOCIDAD;HORARIOS"
)
CALI_ROWS = [
    "001_ZW Parque Ingenio;Calle 16 con Cra 83;El Ingenio;17;760032000;3.38625;-76.52961;"
    "wifi@cali.gov.co;REMI;20 MB. Canal dedicado;24 horas. 7 dias a la semana.",
    "002_ZW Canchas Panamericanas;Cra 34 con Calle 9;Eucarístico;19;760042388;3.42416;"
    "-76.53801;wifi@cali.gov.co;REMI;20 MB. Canal dedicado;24 horas. 7 dias a la semana.",
    "057_La Castilla;Cancha Principal y Cancha Multiple lado Escuela Publica;La Castilla;RURAL;"
    "760009;3.493181;-76.576443;wifi@cali.gov.co;REMI;20 MB. Canal dedicado;"
    "24 horas. 7 dias a la semana.",
    "079_La Voragine;Vía Pueblo Pance –IPS La Voragine e IEO Pance;"
    "Corregimiento Pance Vereda La Voragine;RURAL;76001029;3.344209;-76.590941;wifi@cali.gov.co;"
    "REMI;20 MB. Canal dedicado;24 horas. 7 dias a la semana.",
    "081_ZW Parque El Guabal;Cr 42 a entre Cl 13 a Cl 13 c  Cancha e Guabal;El Guabal;10;760041;"
    "3.41607;-7653001;wifi@cali.gov.co;REMI;20 MB. Canal dedicado;24 horas. 7 dias a la semana.",
]


def no_sleep(seconds):
    pass


def socrata(rows, seen=None):
    def handler(request: httpx.Request) -> httpx.Response:
        q = dict(request.url.params)
        if seen is not None:
            seen.append({"path": request.url.path, **q})
        where = q.get("$where", "")
        after = where.split(":id > '")[1].split("'")[0] if ":id > '" in where else ""
        page = [r for r in rows if r[":id"] > after]
        return httpx.Response(200, json=page[: int(q["$limit"])])

    return httpx.Client(transport=httpx.MockTransport(handler))


def ckan(lines, seen=None, success=True):
    def handler(request: httpx.Request) -> httpx.Response:
        if seen is not None:
            seen.append(str(request.url))
        if request.url.path == "/api/3/action/resource_show":
            return httpx.Response(200, json={"success": success, "result": {"url": CALI_CSV_URL}})
        body = "\r\n".join([CALI_HEADER, *lines]) + "\r\n"
        return httpx.Response(200, content=body.encode("cp1252"))

    return httpx.Client(transport=httpx.MockTransport(handler))


def row(i, **fields):
    return {":id": f"row-{i:03}", ":updated_at": "2026-12-01T00:00:00.000Z", **fields}


def pereira(i, **over):
    fields = {
        "nombre_de_la_zona_wifi": "ALTAGRACIA",
        "direcci_n": "PARQUE PRINCIPAL ALTAGRACIA",
        "georeferenciaci_n": {"type": "Point", "coordinates": [-75.712668, 4.740152 + i / 1e4]},
    }
    fields.update(over)
    return row(i, **fields)


class SourceStore:
    def __init__(self, rows=None):
        self.rows = {k: list(v) for k, v in (rows or {}).items()}
        self.runs = []
        self.started = []

    def start_run(self, source_id):
        self.started.append(source_id)
        return len(self.started)

    def finish_run(self, run_id, status, rows=None, error=None):
        self.runs.append((self.started[run_id - 1], status, rows, error))

    def row_count(self, table, source=None):
        assert table == "zonas_wifi"
        return len(self.rows.get(source, []))

    def replace_all(self, table, rows, source=None, columns=COLUMNS):
        assert table == "zonas_wifi" and source is not None and columns == COLUMNS
        self.rows[source] = rows


def fetch(source_id, raw):
    return fetch_wifi(WIFI_SOURCES[source_id], socrata(raw), sleep=no_sleep)


def test_every_wifi_dataset_is_its_own_source():
    assert {s: (w.socrata_id or w.ckan_resource) for s, w in WIFI_SOURCES.items()} == {
        "pereira-zonas-wifi": "ffwn-j5cw",
        "bucaramanga-zonas-wifi": "9n9m-2dqq",
        "cali-zonas-wifi": "dbe631ec-92ed-46d0-86ea-98224cbffe32",
        "valle-del-cauca-zonas-wifi": "8zhi-vkbj",
        "risaralda-zonas-wifi": "52st-rqi9",
        "casanare-zonas-wifi": "hvbw-s5i3",
        "zipaquira-zonas-wifi": "2seq-65bi",
        "acacias-zonas-wifi": "r7mn-ty3w",
        "itagui-zonas-wifi": "qa8v-6ivg",
        "ibague-zonas-wifi": "wtm6-uphs",
        "puerto-gaitan-zonas-wifi": "9m8p-xnb2",
    }


def test_wifi_source_ids_do_not_clash_with_the_layers_or_the_datasets():
    sources = [*WIFI_SOURCES, *LAYERS, *DATASETS]
    assert len(set(sources)) == len(sources)


def test_a_socrata_point_column_gives_the_coordinates_and_the_id_is_prefixed_by_source():
    seen = []
    rows = fetch_wifi(WIFI_SOURCES["pereira-zonas-wifi"], socrata([pereira(0)], seen))
    assert rows == [
        {
            "codigo": "pereira:row-000",
            "nombre": "ALTAGRACIA",
            "direccion": "PARQUE PRINCIPAL ALTAGRACIA",
            "latitud": pytest.approx(4.740152),
            "longitud": pytest.approx(-75.712668),
        }
    ]
    assert seen[0]["path"] == "/resource/ffwn-j5cw.json"
    assert seen[0]["$order"] == ":id"
    assert set(seen[0]["$select"].split(",")) == {
        ":id",
        ":updated_at",
        "nombre_de_la_zona_wifi",
        "direcci_n",
        "georeferenciaci_n",
    }


def test_bucaramanga_dms_text_is_read_with_west_negative():
    rows = fetch(
        "bucaramanga-zonas-wifi",
        [
            row(
                1,
                nombre_zona_wifi="ALTÍSIMO DE MORRORICO",
                direccion="CRA. 50 # 24-20",
                latitud="7° 4'10.49\"N",
                longitud="73° 4'14.84\"O",
            )
        ],
    )
    assert rows[0]["codigo"] == "bucaramanga:row-001"
    assert rows[0]["nombre"] == "ALTÍSIMO DE MORRORICO"
    assert rows[0]["direccion"] == "CRA. 50 # 24-20"
    assert rows[0]["latitud"] == pytest.approx(7 + 4 / 60 + 10.49 / 3600)
    assert rows[0]["longitud"] == pytest.approx(-(73 + 4 / 60 + 14.84 / 3600))


def test_a_bucaramanga_longitude_without_its_hemisphere_letter_is_west():
    rows = fetch(
        "bucaramanga-zonas-wifi",
        [row(1, nombre_zona_wifi="X", latitud="7° 9'1.28\"N", longitud="73° 7'48.25\"")],
    )
    assert rows[0]["longitud"] == pytest.approx(-(73 + 7 / 60 + 48.25 / 3600))


def test_risaralda_reads_its_pair_text_and_repairs_the_mis_encoded_names():
    rows = fetch(
        "risaralda-zonas-wifi",
        [
            row(
                1,
                municipio="Apia",
                ubicaci_n="Galer√≠a",
                georreferenciacion="(5.10562  -75.94199)",
            ),
            row(
                2,
                municipio="Pereira",
                ubicaci_n="Estaci√≥n Villegas",
                georreferenciacion="(4.7975  -75.82654)",
            ),
        ],
    )
    assert rows == [
        {
            "codigo": "risaralda:row-001",
            "nombre": "Galería",
            "direccion": "Apia",
            "latitud": pytest.approx(5.10562),
            "longitud": pytest.approx(-75.94199),
        },
        {
            "codigo": "risaralda:row-002",
            "nombre": "Estación Villegas",
            "direccion": "Pereira",
            "latitud": pytest.approx(4.7975),
            "longitud": pytest.approx(-75.82654),
        },
    ]


def test_text_that_is_not_mac_roman_mojibake_is_kept_as_it_is():
    rows = fetch(
        "risaralda-zonas-wifi",
        [row(1, municipio="Apia", ubicaci_n="Vereda √ La María", georreferenciacion="(5.1 -75.9)")],
    )
    assert rows[0]["nombre"] == "Vereda √ La María"


def test_valle_del_cauca_reads_separate_lat_lon_text_and_names_the_town_in_the_address():
    rows = fetch(
        "valle-del-cauca-zonas-wifi",
        [
            row(
                1,
                municipio="Alcalá",
                ubicacion="Parque Ppal",
                direccion="Entre Calle 6B y Kra 5C",
                latitud="4.674941",
                longitud="-75.781749",
            )
        ],
    )
    assert rows == [
        {
            "codigo": "valle-del-cauca:row-001",
            "nombre": "Parque Ppal",
            "direccion": "Entre Calle 6B y Kra 5C, Alcalá",
            "latitud": pytest.approx(4.674941),
            "longitud": pytest.approx(-75.781749),
        }
    ]


def test_ibague_reads_its_n_and_w_columns_with_degree_signs_and_w_as_west():
    rows = fetch(
        "ibague-zonas-wifi",
        [
            row(1, ubicaci_n="Zona Vibra Barrio Baltazar", n="4.443500", w="-75.246037"),
            row(2, ubicaci_n="Parque", n="4.428332°", w="75.185668°"),
        ],
    )
    assert [(r["nombre"], r["latitud"], r["longitud"]) for r in rows] == [
        ("Zona Vibra Barrio Baltazar", pytest.approx(4.4435), pytest.approx(-75.246037)),
        ("Parque", pytest.approx(4.428332), pytest.approx(-75.185668)),
    ]
    assert rows[0]["direccion"] is None


@pytest.mark.parametrize(
    ("source_id", "raw", "expected"),
    [
        (
            "casanare-zonas-wifi",
            {
                "nombre_de_la_zona": "Alcaldia",
                "municipio": "Aguazul",
                "latitud": "5.16815",
                "longitud": "-72.55023",
            },
            ("Alcaldia", "Aguazul", 5.16815, -72.55023),
        ),
        (
            "zipaquira-zonas-wifi",
            {
                "zonawifi": "ALTAMIRA",
                "geocoded_column": {"type": "Point", "coordinates": [-74.0069, 5.03233]},
            },
            ("ALTAMIRA", None, 5.03233, -74.0069),
        ),
        (
            "acacias-zonas-wifi",
            {
                "zona_wifi": "ZW BACHUE",
                "direccion": "Carrera 33 Calle 17",
                "latitud": "3.993251",
                "longitud": "-73.774377",
            },
            ("ZW BACHUE", "Carrera 33 Calle 17", 3.993251, -73.774377),
        ),
        (
            "itagui-zonas-wifi",
            {
                "name": "Calle 39 X Carrera 66",
                "point": {"type": "Point", "coordinates": [-75.63044119999999, 6.1750877]},
            },
            ("Calle 39 X Carrera 66", None, 6.1750877, -75.6304412),
        ),
        (
            "puerto-gaitan-zonas-wifi",
            {"name": "ZWF BATEAS 2", "latitude": "4.31151700", "longitude": "-72.10606200"},
            ("ZWF BATEAS 2", None, 4.311517, -72.106062),
        ),
    ],
)
def test_each_source_maps_its_own_name_address_and_coordinates(source_id, raw, expected):
    rows = fetch(source_id, [row(1, **raw)])
    got = rows[0]
    assert (got["nombre"], got["direccion"]) == expected[:2]
    assert got["latitud"] == pytest.approx(expected[2])
    assert got["longitud"] == pytest.approx(expected[3])


def test_cali_csv_is_found_through_ckan_and_read_as_windows_1252_with_semicolons():
    seen = []
    rows = fetch_wifi(WIFI_SOURCES["cali-zonas-wifi"], ckan(CALI_ROWS, seen), sleep=no_sleep)
    assert seen[0] == (
        "https://datos.cali.gov.co/api/3/action/resource_show"
        "?id=dbe631ec-92ed-46d0-86ea-98224cbffe32"
    )
    assert seen[1] == CALI_CSV_URL
    assert rows == [
        {
            "codigo": "cali:001",
            "nombre": "Parque Ingenio",
            "direccion": "Calle 16 con Cra 83",
            "latitud": pytest.approx(3.38625),
            "longitud": pytest.approx(-76.52961),
        },
        {
            "codigo": "cali:002",
            "nombre": "Canchas Panamericanas",
            "direccion": "Cra 34 con Calle 9",
            "latitud": pytest.approx(3.42416),
            "longitud": pytest.approx(-76.53801),
        },
        {
            "codigo": "cali:057",
            "nombre": "La Castilla",
            "direccion": "Cancha Principal y Cancha Multiple lado Escuela Publica",
            "latitud": pytest.approx(3.493181),
            "longitud": pytest.approx(-76.576443),
        },
        {
            "codigo": "cali:079",
            "nombre": "La Voragine",
            "direccion": "Vía Pueblo Pance –IPS La Voragine e IEO Pance",
            "latitud": pytest.approx(3.344209),
            "longitud": pytest.approx(-76.590941),
        },
    ]


def test_a_ckan_answer_without_success_is_a_failure():
    with pytest.raises(LayerError, match="CKAN"):
        fetch_wifi(WIFI_SOURCES["cali-zonas-wifi"], ckan(CALI_ROWS, success=False), no_sleep)


def test_a_cali_file_with_a_byte_windows_1252_lacks_is_read_as_latin_1():
    body = "\r\n".join([CALI_HEADER, CALI_ROWS[0].replace("Cra 83", "Cra 83 \x81")])
    client = httpx.Client(
        transport=httpx.MockTransport(
            lambda request: (
                httpx.Response(200, json={"success": True, "result": {"url": CALI_CSV_URL}})
                if request.url.path == "/api/3/action/resource_show"
                else httpx.Response(200, content=body.encode("latin-1"))
            )
        )
    )
    rows = fetch_wifi(WIFI_SOURCES["cali-zonas-wifi"], client, sleep=no_sleep)
    assert rows[0]["direccion"] == "Calle 16 con Cra 83 \x81"


def test_a_cali_row_whose_name_has_no_number_is_left_out():
    rows = fetch_wifi(
        WIFI_SOURCES["cali-zonas-wifi"],
        ckan(["Parque Sin Codigo;Calle 1;B;1;1;3.4;-76.5;x;y;z;w", CALI_ROWS[0]]),
        sleep=no_sleep,
    )
    assert [r["codigo"] for r in rows] == ["cali:001"]


@pytest.mark.parametrize(
    "coordinates",
    [
        {"latitud": "", "longitud": "-72.5"},
        {"latitud": "5.1", "longitud": None},
        {"latitud": "0", "longitud": "0"},
        {"latitud": "-72.55023", "longitud": "5.16815"},
        {"latitud": "14.0", "longitud": "-72.5"},
        {"latitud": "-4.5", "longitud": "-72.5"},
        {"latitud": "5.1", "longitud": "-81.9"},
        {"latitud": "5.1", "longitud": "-82.1"},
        {"latitud": "5.1", "longitud": "-66.7"},
        {"latitud": "abc", "longitud": "-72.5"},
        {"latitud": "nan", "longitud": "-72.5"},
    ],
)
def test_rows_without_coordinates_inside_colombia_are_dropped(coordinates):
    raw = [
        row(1, nombre_de_la_zona="Fuera", municipio="Yopal", **coordinates),
        row(2, nombre_de_la_zona="Dentro", municipio="Yopal", latitud="5.3", longitud="-72.4"),
    ]
    rows = fetch("casanare-zonas-wifi", raw)
    expected = ["Dentro"]
    if coordinates == {"latitud": "5.1", "longitud": "-81.9"}:
        expected = ["Fuera", "Dentro"]
    assert [r["nombre"] for r in rows] == expected


def test_rows_without_a_name_are_dropped_and_a_cedula_in_the_text_is_masked():
    rows = fetch(
        "casanare-zonas-wifi",
        [
            row(1, nombre_de_la_zona="  ", municipio="Yopal", latitud="5.3", longitud="-72.4"),
            row(
                2,
                nombre_de_la_zona="Casa de  C.C. 1020304050",
                municipio="Yopal",
                latitud="5.3",
                longitud="-72.4",
            ),
        ],
    )
    assert [r["nombre"] for r in rows] == ["Casa de C.C. [cédula]"]


def test_a_repeated_row_id_is_a_failure():
    with pytest.raises(LayerError, match="repeated zone pereira:row-001"):
        fetch_wifi(
            WIFI_SOURCES["pereira-zonas-wifi"],
            httpx.Client(
                transport=httpx.MockTransport(
                    lambda request: httpx.Response(200, json=[pereira(1), pereira(1)])
                )
            ),
            sleep=no_sleep,
        )


def test_socrata_pages_are_walked_by_id():
    seen = []
    rows = fetch_wifi(
        WIFI_SOURCES["pereira-zonas-wifi"],
        socrata([pereira(i) for i in range(5)], seen),
        page_size=2,
        sleep=no_sleep,
    )
    assert len(rows) == 5
    assert [s.get("$where") for s in seen] == [None, ":id > 'row-001'", ":id > 'row-003'"]


def test_a_pereira_import_leaves_bogota_and_other_sources_alone():
    store = SourceStore({"bogota-zonas-wifi": [{"codigo": "41"}], "cali-zonas-wifi": [{}] * 3})
    n = import_wifi(
        WIFI_SOURCES["pereira-zonas-wifi"], store, socrata([pereira(i) for i in range(4)])
    )
    assert n == 4
    assert store.rows["bogota-zonas-wifi"] == [{"codigo": "41"}]
    assert len(store.rows["cali-zonas-wifi"]) == 3
    assert [r["codigo"] for r in store.rows["pereira-zonas-wifi"]] == [
        f"pereira:row-{i:03}" for i in range(4)
    ]
    assert store.runs == [("pereira-zonas-wifi", "ok", 4, None)]


def test_a_pereira_import_under_half_its_old_rows_keeps_them():
    old = [{"codigo": f"pereira:old-{i}"} for i in range(10)]
    store = SourceStore({"pereira-zonas-wifi": old, "bogota-zonas-wifi": [{}] * 100})
    n = import_wifi(
        WIFI_SOURCES["pereira-zonas-wifi"], store, socrata([pereira(i) for i in range(4)])
    )
    assert n is None
    assert store.rows["pereira-zonas-wifi"] == old
    assert store.runs[0][:2] == ("pereira-zonas-wifi", "failed")
    assert "4 of 10" in store.runs[0][3]


def test_a_failed_download_keeps_the_sources_old_rows_and_records_the_error():
    old = [{"codigo": "cali:001"}]
    store = SourceStore({"cali-zonas-wifi": old})
    broken = httpx.Client(transport=httpx.MockTransport(lambda request: httpx.Response(404)))
    assert import_wifi(WIFI_SOURCES["cali-zonas-wifi"], store, broken, sleep=no_sleep) is None
    assert store.rows["cali-zonas-wifi"] == old
    assert store.runs[0][:2] == ("cali-zonas-wifi", "failed")
    assert "404" in store.runs[0][3]


def test_a_bogota_import_replaces_only_bogota_rows_and_counts_only_them():
    features = [
        {
            "attributes": {
                "OBJECTID": i,
                "CONNOMBRE": f"Parque {i}",
                "CONDIRECCION": "Calle 26 # 13-19",
                "LATITUD": 4.6,
                "LONGITUD": -74.07,
            }
        }
        for i in range(1, 4)
    ]
    client = httpx.Client(
        transport=httpx.MockTransport(
            lambda request: httpx.Response(200, json={"features": features})
        )
    )
    store = SourceStore({"pereira-zonas-wifi": [{}] * 100, "bogota-zonas-wifi": [{}] * 4})
    assert import_layer(BOGOTA, store, client, sleep=no_sleep) == 3
    assert len(store.rows["pereira-zonas-wifi"]) == 100
    assert [r["codigo"] for r in store.rows["bogota-zonas-wifi"]] == ["1", "2", "3"]


def run_main(monkeypatch, argv, wifi_result=1):
    calls = []

    class Conn:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

    monkeypatch.setenv("DATABASE_URL", "postgres://x")
    monkeypatch.setattr(cli.psycopg, "connect", lambda *a, **k: Conn())

    class Store:
        def try_lock_imports(self):
            return True

    monkeypatch.setattr(cli, "PgStore", lambda conn: Store())
    monkeypatch.setattr(cli, "import_dataset", lambda ds, *a, **k: calls.append(ds.source_id) or 1)
    monkeypatch.setattr(
        cli, "import_layer", lambda layer, *a, **k: calls.append(layer.source_id) or 1
    )
    monkeypatch.setattr(
        cli, "import_lines", lambda layer, *a, **k: calls.append(layer.source_id) or 1
    )

    def wifi(source, *a, **k):
        calls.append(source.source_id)
        return wifi_result(source.source_id) if callable(wifi_result) else wifi_result

    monkeypatch.setattr(cli, "import_wifi", wifi)
    monkeypatch.setattr("sys.argv", ["imports", *argv])
    return cli.main(), calls


def test_the_nightly_run_imports_every_wifi_source_after_the_layers(monkeypatch):
    code, calls = run_main(monkeypatch, [])
    assert code == 0
    assert calls == [*LAYERS, "bogota-red-biciusuarios", *WIFI_SOURCES, *DATASETS]


def test_one_failing_wifi_source_does_not_stop_the_others(monkeypatch):
    code, calls = run_main(
        monkeypatch, [], wifi_result=lambda s: None if s == "cali-zonas-wifi" else 3
    )
    assert code == 1
    assert calls == [*LAYERS, "bogota-red-biciusuarios", *WIFI_SOURCES, *DATASETS]


def test_dataset_flag_picks_one_wifi_source(monkeypatch):
    code, calls = run_main(monkeypatch, ["--dataset", "ibague-zonas-wifi"])
    assert (code, calls) == (0, ["ibague-zonas-wifi"])


def test_a_dms_without_seconds_and_an_east_longitude_are_dropped():
    rows = fetch(
        "bucaramanga-zonas-wifi",
        [
            row(1, nombre_zona_wifi="A", latitud="7° 4'N", longitud="73° 4'14.84\"O"),
            row(2, nombre_zona_wifi="B", latitud="7° 4'10.49\"N", longitud="73° 4'14.84\"E"),
        ],
    )
    assert rows == []


def test_risaralda_accepts_a_comma_inside_its_pair_text():
    rows = fetch(
        "risaralda-zonas-wifi",
        [row(1, municipio="Apia", ubicaci_n="X", georreferenciacion="(5.1,-75.9)")],
    )
    assert (rows[0]["latitud"], rows[0]["longitud"]) == (
        pytest.approx(5.1),
        pytest.approx(-75.9),
    )
