from datetime import UTC, datetime, timedelta
from zoneinfo import ZoneInfo

import httpx
import pytest

from imports import __main__ as cli
from imports.datasets import DATASETS
from imports.layers import COLUMNS, LAYERS, LayerError, fetch_layer, import_layer
from imports.wifi import WIFI_SOURCES, import_wifi

ZONAL = LAYERS["transmilenio-paraderos-zonales"]
TRONCAL = LAYERS["transmilenio-estaciones-troncales"]
WIFI = LAYERS["bogota-zonas-wifi"]


def zonal(i, **over):
    attrs = {
        "objectid": i,
        "cenefa": f"{i:03}A01",
        "nombre": f"Paradero {i}",
        "direccion_bandera": "AC 1 - KR 9",
        "latitud": 4.5 + i / 1000,
        "longitud": -74.0 - i / 1000,
    }
    attrs.update(over)
    return {"attributes": attrs}


def troncal(i, **over):
    attrs = {
        "objectid": i,
        "num_est": f"{i:05}",
        "nom_est": f"Estación {i}",
        "ub_est": "Kra 5 a Cl 33 Sur",
        "latitud": 4.6 + i / 1000,
        "longitud": -74.1 - i / 1000,
    }
    attrs.update(over)
    return {"attributes": attrs}


def wifi(i, **over):
    attrs = {
        "OBJECTID": i,
        "ENTIDAD": 82,
        "CONNOMBRE": f"Parque {i} ",
        "CONEQUIPAMIENTO": "Zona WiFi DADEP",
        "CONDIRECCION": "Calle 26 # 13-19",
        "LATITUD": 4.6 + i / 1000,
        "LONGITUD": -74.07 - i / 1000,
        "LOCALIDAD": 3,
    }
    attrs.update(over)
    return {"attributes": attrs}


def fake_arcgis(features, seen, honour_offset=True):
    def handler(request: httpx.Request) -> httpx.Response:
        q = dict(request.url.params)
        seen.append({"path": request.url.path, **q})
        offset = int(q["resultOffset"]) if honour_offset else 0
        size = int(q["resultRecordCount"])
        page = features[offset : offset + size]
        body = {"features": page}
        if offset + size < len(features):
            body["exceededTransferLimit"] = True
        return httpx.Response(200, json=body)

    return httpx.Client(transport=httpx.MockTransport(handler))


def respond(body, status=200):
    return httpx.Client(
        transport=httpx.MockTransport(lambda request: httpx.Response(status, json=body))
    )


def no_sleep(seconds):
    pass


class FakeStore:
    def __init__(self, existing=0):
        self.existing = existing
        self.replaced = []
        self.runs = []
        self.started = []
        self.sources = []
        self.columns = []

    def start_run(self, source_id):
        self.started.append(source_id)
        return len(self.started)

    def finish_run(self, run_id, status, rows=None, error=None):
        self.runs.append((self.started[run_id - 1], status, rows, error))

    def row_count(self, table, source=None):
        return self.existing

    def replace_all(self, table, rows, source=None, columns=COLUMNS):
        self.replaced.append((table, rows))
        self.sources.append(source)
        self.columns.append(columns)
        self.existing = len(rows)


@pytest.mark.parametrize(
    ("layer", "make", "first"),
    [
        (ZONAL, zonal, {"codigo": "001A01", "nombre": "Paradero 1"}),
        (TRONCAL, troncal, {"codigo": "00001", "nombre": "Estación 1"}),
        (WIFI, wifi, {"codigo": "1", "nombre": "Parque 1"}),
    ],
)
def test_fetch_pages_by_offset_and_returns_the_five_stored_columns(layer, make, first):
    seen = []
    rows = fetch_layer(
        layer, fake_arcgis([make(i) for i in range(1, 6)], seen), page_size=2, sleep=no_sleep
    )
    assert [r["codigo"] for r in rows][:1] == [first["codigo"]]
    assert len(rows) == 5
    assert set(rows[0]) == {"codigo", "nombre", "direccion", "latitud", "longitud"}
    assert rows[0]["nombre"] == first["nombre"]
    assert isinstance(rows[0]["latitud"], float)
    assert [s["resultOffset"] for s in seen] == ["0", "2", "4"]
    assert seen[0]["path"] == httpx.URL(layer.url).path + "/query"
    assert seen[0]["orderByFields"] == layer.object_id_field
    assert seen[0]["returnGeometry"] == "false"
    assert seen[0]["f"] == "json"
    assert set(seen[0]["outFields"].split(",")) == set(layer.out_fields)


def test_the_two_layers_read_the_licensed_services():
    assert ZONAL.url.endswith("/Zonal/consulta_paraderos/FeatureServer/0")
    assert TRONCAL.url.endswith(
        "/ConsultaSubgerenciaPlanificacionSITP/Consulta_Planificacion_SITP/FeatureServer/2"
    )


def test_the_transmilenio_layers_still_ask_for_the_same_fields_in_objectid_order():
    for layer, make, fields in [
        (ZONAL, zonal, "objectid,cenefa,nombre,direccion_bandera,latitud,longitud"),
        (TRONCAL, troncal, "objectid,num_est,nom_est,ub_est,latitud,longitud"),
    ]:
        seen = []
        fetch_layer(layer, fake_arcgis([make(1)], seen), sleep=no_sleep)
        assert seen[0]["orderByFields"] == "objectid"
        assert seen[0]["outFields"] == fields


def test_only_the_wifi_layer_replaces_its_own_source_rows():
    assert [layer.source_id for layer in LAYERS.values() if layer.per_source] == [WIFI.source_id]


def test_the_wifi_layer_reads_bogota_free_public_internet_points():
    assert WIFI.url == (
        "https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services"
        "/serviciospublicos/conectividad/MapServer/0"
    )
    assert WIFI.table == "zonas_wifi"


def test_the_wifi_layer_maps_its_upper_case_fields_and_keeps_no_other_column():
    seen = []
    rows = fetch_layer(WIFI, fake_arcgis([wifi(41), wifi(42)], seen), sleep=no_sleep)
    assert rows[0] == {
        "codigo": "41",
        "nombre": "Parque 41",
        "direccion": "Calle 26 # 13-19",
        "latitud": pytest.approx(4.641),
        "longitud": pytest.approx(-74.111),
    }
    assert [r["codigo"] for r in rows] == ["41", "42"]
    assert set(seen[0]["outFields"].split(",")) == {
        "OBJECTID",
        "CONNOMBRE",
        "CONDIRECCION",
        "LATITUD",
        "LONGITUD",
    }


def test_a_wifi_service_that_ignores_the_offset_is_caught_by_its_object_id():
    with pytest.raises(LayerError, match="repeated object 1"):
        fetch_layer(
            WIFI,
            fake_arcgis([wifi(i) for i in range(1, 4)], [], honour_offset=False),
            page_size=2,
            sleep=no_sleep,
        )


def test_zonal_and_troncal_map_their_own_field_names():
    z = fetch_layer(ZONAL, fake_arcgis([zonal(1)], []), sleep=no_sleep)[0]
    t = fetch_layer(TRONCAL, fake_arcgis([troncal(7)], []), sleep=no_sleep)[0]
    assert z == {
        "codigo": "001A01",
        "nombre": "Paradero 1",
        "direccion": "AC 1 - KR 9",
        "latitud": pytest.approx(4.501),
        "longitud": pytest.approx(-74.001),
    }
    assert t == {
        "codigo": "00007",
        "nombre": "Estación 7",
        "direccion": "Kra 5 a Cl 33 Sur",
        "latitud": pytest.approx(4.607),
        "longitud": pytest.approx(-74.107),
    }


def test_stops_without_usable_coordinates_are_left_out():
    features = [
        zonal(1),
        zonal(2, latitud=None),
        zonal(3, longitud=None),
        zonal(4, latitud=95.0),
        zonal(5, longitud=-200.0),
        zonal(6, latitud=0.0, longitud=0.0),
        zonal(7, latitud="4.5"),
        zonal(8),
    ]
    rows = fetch_layer(ZONAL, fake_arcgis(features, []), sleep=no_sleep)
    assert [r["codigo"] for r in rows] == ["001A01", "008A01"]


def test_stops_without_a_code_or_a_name_are_left_out():
    features = [zonal(1, cenefa=None), zonal(2, cenefa="  "), zonal(3, nombre=" "), zonal(4)]
    rows = fetch_layer(ZONAL, fake_arcgis(features, []), sleep=no_sleep)
    assert [r["codigo"] for r in rows] == ["004A01"]


def test_text_is_tidied_and_a_cedula_in_it_is_masked_before_storage():
    features = [
        zonal(1, nombre="  Br.   San   Bernardo ", direccion_bandera="  "),
        zonal(2, nombre="Colegio C.C. 1020304050", direccion_bandera="Cédula 79.123.456"),
    ]
    a, b = fetch_layer(ZONAL, fake_arcgis(features, []), sleep=no_sleep)
    assert a["nombre"] == "Br. San Bernardo"
    assert a["direccion"] is None
    assert b["nombre"] == "Colegio C.C. [cédula]"
    assert b["direccion"] == "Cédula [cédula]"


def test_an_error_body_with_status_200_is_a_failure():
    client = respond({"error": {"code": 400, "message": "Invalid query parameters"}})
    with pytest.raises(LayerError, match="400.*Invalid query parameters"):
        fetch_layer(ZONAL, client, sleep=no_sleep)


def test_a_body_without_features_is_a_failure():
    with pytest.raises(LayerError, match="features"):
        fetch_layer(ZONAL, respond({"fields": []}), sleep=no_sleep)


def test_a_server_that_ignores_the_offset_is_a_failure_not_an_endless_loop():
    seen = []
    client = fake_arcgis([zonal(i) for i in range(1, 6)], seen, honour_offset=False)
    with pytest.raises(LayerError, match="repeated"):
        fetch_layer(ZONAL, client, page_size=2, sleep=no_sleep)
    assert len(seen) == 2


def test_more_pages_promised_but_an_empty_page_is_a_failure():
    client = respond({"features": [], "exceededTransferLimit": True})
    with pytest.raises(LayerError, match="empty"):
        fetch_layer(ZONAL, client, sleep=no_sleep)


def test_a_repeated_stop_code_across_pages_is_a_failure():
    features = [zonal(1), zonal(2, cenefa="001A01")]
    with pytest.raises(LayerError, match="repeated"):
        fetch_layer(ZONAL, fake_arcgis(features, []), page_size=1, sleep=no_sleep)


def test_server_errors_and_dropped_connections_are_retried_with_backoff():
    inner = fake_arcgis([zonal(1)], [])
    failures = [httpx.ReadError("reset"), 503, 429]

    def handler(request):
        if failures:
            f = failures.pop(0)
            if isinstance(f, Exception):
                raise f
            return httpx.Response(f)
        return inner.get(str(request.url))

    waits = []
    rows = fetch_layer(
        ZONAL, httpx.Client(transport=httpx.MockTransport(handler)), sleep=waits.append
    )
    assert len(rows) == 1
    assert waits == [2, 4, 8]


def test_a_client_error_is_not_retried():
    waits = []
    with pytest.raises(httpx.HTTPStatusError):
        fetch_layer(ZONAL, respond({}, status=404), sleep=waits.append)
    assert waits == []


def test_import_replaces_the_table_and_records_the_run():
    store = FakeStore()
    n = import_layer(ZONAL, store, fake_arcgis([zonal(i) for i in range(1, 4)], []), sleep=no_sleep)
    assert n == 3
    assert store.sources == [None]
    assert store.runs == [("transmilenio-paraderos-zonales", "ok", 3, None)]
    assert store.replaced[0][0] == "paraderos_zonales"
    assert [r["codigo"] for r in store.replaced[0][1]] == ["001A01", "002A01", "003A01"]


def test_a_failed_download_leaves_the_table_alone_and_records_the_error():
    store = FakeStore(existing=100)
    client = respond({"error": {"code": 500, "message": "boom"}})
    assert import_layer(ZONAL, store, client, sleep=no_sleep) is None
    assert store.replaced == []
    assert store.runs[0][:3] == ("transmilenio-paraderos-zonales", "failed", None)
    assert "boom" in store.runs[0][3]


def test_an_empty_answer_is_refused_even_on_the_first_load():
    store = FakeStore()
    assert import_layer(ZONAL, store, respond({"features": []}), sleep=no_sleep) is None
    assert store.replaced == []
    assert "no stops" in store.runs[0][3]


def test_a_sharply_smaller_answer_is_refused_and_a_moderate_drop_is_taken():
    store = FakeStore(existing=10)
    small = fake_arcgis([zonal(i) for i in range(1, 5)], [])
    assert import_layer(ZONAL, store, small, sleep=no_sleep) is None
    assert store.replaced == []
    assert "4 of 10" in store.runs[0][3]
    ok = fake_arcgis([zonal(i) for i in range(1, 7)], [])
    assert import_layer(ZONAL, store, ok, sleep=no_sleep) == 6
    assert len(store.replaced) == 1


def test_layers_do_not_share_ids_or_tables_with_the_socrata_datasets():
    sources = [*DATASETS, *LAYERS]
    assert len(set(sources)) == len(sources)
    tables = [d.table for d in DATASETS.values()] + [layer.table for layer in LAYERS.values()]
    assert len(set(tables)) == len(tables)


class CliStore:
    def __init__(self, locked=False, runs=None):
        self.locked = locked
        self.runs = runs or {}

    def try_lock_imports(self):
        return not self.locked

    def latest_run(self, source_id):
        return self.runs.get(source_id)


def run_main(monkeypatch, argv, layer_result=1, store=None):
    calls = []
    store = store or CliStore()

    class Conn:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

    monkeypatch.setenv("DATABASE_URL", "postgres://x")
    monkeypatch.setattr(cli.psycopg, "connect", lambda *a, **k: Conn())
    monkeypatch.setattr(cli, "PgStore", lambda conn: store)
    monkeypatch.setattr(
        cli, "import_dataset", lambda ds, *a, **k: calls.append(("dataset", ds.source_id)) or 1
    )
    monkeypatch.setattr(
        cli,
        "import_layer",
        lambda layer, *a, **k: calls.append(("layer", layer.source_id)) or layer_result,
    )
    monkeypatch.setattr(
        cli, "import_wifi", lambda source, *a, **k: calls.append(("wifi", source.source_id)) or 1
    )
    monkeypatch.setattr(
        cli, "import_lines", lambda layer, *a, **k: calls.append(("lines", layer.source_id)) or 1
    )
    monkeypatch.setattr("sys.argv", ["imports", *argv])
    return cli.main(), calls


def test_the_plain_command_runs_the_socrata_imports_and_the_stop_layers(monkeypatch):
    code, calls = run_main(monkeypatch, [])
    assert code == 0
    assert [c for c in calls if c[0] == "layer"] == [("layer", s) for s in LAYERS]
    assert [c[1] for c in calls if c[0] == "dataset"] == list(DATASETS)


def test_the_plain_command_imports_the_quick_layers_before_the_long_socrata_datasets(monkeypatch):
    code, calls = run_main(monkeypatch, [])
    assert code == 0
    assert calls == (
        [("layer", s) for s in LAYERS]
        + [("lines", "bogota-red-biciusuarios")]
        + [("wifi", s) for s in WIFI_SOURCES]
        + [("dataset", s) for s in DATASETS]
    )


def test_dataset_flag_picks_a_layer_or_a_socrata_source(monkeypatch):
    code, calls = run_main(monkeypatch, ["--dataset", "transmilenio-estaciones-troncales"])
    assert (code, calls) == (0, [("layer", "transmilenio-estaciones-troncales")])
    code, calls = run_main(monkeypatch, ["--dataset", "secop-multas-it5q-hg94"])
    assert (code, calls) == (0, [("dataset", "secop-multas-it5q-hg94")])
    code, calls = run_main(monkeypatch, ["--dataset", "bogota-red-biciusuarios"])
    assert (code, calls) == (0, [("lines", "bogota-red-biciusuarios")])


def test_the_exit_code_is_1_when_a_layer_fails(monkeypatch):
    code, calls = run_main(
        monkeypatch, ["--dataset", "transmilenio-paraderos-zonales"], layer_result=None
    )
    assert code == 1
    assert calls == [("layer", "transmilenio-paraderos-zonales")]


BOGOTA = ZoneInfo("America/Bogota")
NIGHTLY_RUN = datetime(2026, 12, 22, 2, 0, 30, tzinfo=BOGOTA)


def bogota(day, hour, minute=0):
    return datetime(2026, 12, day, hour, minute, tzinfo=BOGOTA)


def since_nightly(seconds):
    return cli.last_nightly(datetime.now(UTC)) + timedelta(seconds=seconds)


def test_the_catch_up_boundary_is_the_most_recent_02_00_in_bogota():
    assert cli.last_nightly(bogota(23, 1, 59)) == bogota(22, 2)
    assert cli.last_nightly(bogota(23, 2)) == bogota(23, 2)
    assert cli.last_nightly(bogota(22, 4)) == bogota(22, 2)
    assert cli.last_nightly(bogota(22, 22)) == bogota(22, 2)
    assert cli.last_nightly(bogota(22, 7).astimezone(UTC)) == bogota(22, 2)


def test_a_nightly_ok_run_at_02_00_30_counts_until_the_next_02_00():
    ok = ("ok", NIGHTLY_RUN)
    assert cli.up_to_date(ok, bogota(22, 4)) is True
    assert cli.up_to_date(ok, bogota(22, 22)) is True
    assert cli.up_to_date(ok, bogota(23, 1, 59)) is True
    assert cli.up_to_date(ok, bogota(23, 2)) is False
    assert cli.up_to_date(("failed", NIGHTLY_RUN), bogota(22, 4)) is False
    assert cli.up_to_date(("running", NIGHTLY_RUN), bogota(22, 4)) is False
    assert cli.up_to_date(None, bogota(22, 4)) is False


def test_a_run_exits_0_without_importing_anything_while_another_holds_the_lock(monkeypatch, capsys):
    code, calls = run_main(monkeypatch, [], store=CliStore(locked=True))
    assert (code, calls) == (0, [])
    assert capsys.readouterr().out == "another import is running\n"


def test_catch_up_skips_a_source_whose_latest_run_is_ok_since_the_last_nightly(monkeypatch, capsys):
    store = CliStore(runs={"transmilenio-estaciones-troncales": ("ok", since_nightly(30))})
    argv = ["--catch-up", "--dataset", "transmilenio-estaciones-troncales"]
    code, calls = run_main(monkeypatch, argv, store=store)
    assert (code, calls) == (0, [])
    assert capsys.readouterr().out == "transmilenio-estaciones-troncales: up to date\n"


def test_catch_up_runs_a_source_whose_latest_run_failed_is_running_is_older_or_missing(
    monkeypatch, capsys
):
    store = CliStore(
        runs={
            "transmilenio-estaciones-troncales": ("ok", since_nightly(30)),
            "transmilenio-paraderos-zonales": ("failed", since_nightly(30)),
            "secop-ii-jbjy-vk9h": ("running", since_nightly(30)),
            "secop-multas-it5q-hg94": ("ok", since_nightly(-1)),
        }
    )
    code, calls = run_main(monkeypatch, ["--catch-up"], store=store)
    assert code == 0
    sources = [s for _, s in calls]
    assert "transmilenio-estaciones-troncales" not in sources
    assert sources == [
        *(s for s in LAYERS if s != "transmilenio-estaciones-troncales"),
        "bogota-red-biciusuarios",
        *WIFI_SOURCES,
        *DATASETS,
    ]
    assert "transmilenio-estaciones-troncales: up to date\n" in capsys.readouterr().out


def test_without_catch_up_every_selected_source_runs_even_when_recently_ok(monkeypatch):
    store = CliStore(runs={s: ("ok", since_nightly(30)) for s in [*LAYERS, *DATASETS]})
    code, calls = run_main(monkeypatch, [], store=store)
    assert code == 0
    assert [s for _, s in calls] == [*LAYERS, "bogota-red-biciusuarios", *WIFI_SOURCES, *DATASETS]


def test_layers_and_wifi_still_write_the_five_stop_columns():
    store = FakeStore()
    for layer, make in [(ZONAL, zonal), (TRONCAL, troncal), (WIFI, wifi)]:
        assert import_layer(layer, store, fake_arcgis([make(1)], []), sleep=no_sleep) == 1
    source = WIFI_SOURCES["pereira-zonas-wifi"]
    pereira = {
        ":id": "row-1",
        ":updated_at": "2026-12-01T00:00:00.000Z",
        "nombre_de_la_zona_wifi": "ALTAGRACIA",
        "georeferenciaci_n": {"type": "Point", "coordinates": [-75.712668, 4.740152]},
    }
    assert import_wifi(source, store, respond([pereira]), sleep=no_sleep) == 1
    assert store.columns == [("codigo", "nombre", "direccion", "latitud", "longitud")] * 4
    assert set(store.replaced[-1][1][0]) == {"codigo", "nombre", "direccion", "latitud", "longitud"}


def test_an_ok_run_reported_in_utc_still_counts_against_the_bogota_nightly():
    now = datetime(2026, 12, 22, 15, 0, tzinfo=UTC)
    assert cli.up_to_date(("ok", datetime(2026, 12, 22, 7, 0, 30, tzinfo=UTC)), now) is True
    assert cli.up_to_date(("ok", datetime(2026, 12, 22, 6, 59, 59, tzinfo=UTC)), now) is False
