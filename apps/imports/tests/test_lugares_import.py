import tempfile
from pathlib import Path

import httpx
import pytest

from imports import lugares
from imports.layers import LayerError
from imports.lugares import (
    GEOFABRIK_URL,
    LUGARES_COLUMNS,
    SOURCE_ID,
    Ajustes,
    check_new_names,
    import_lugares,
)

FIXTURE = Path(__file__).parent / "fixtures" / "lugares.osm"
URL = "https://download.test/colombia/lugares.osm"
STOPS = [
    (round(4.58 + i * 0.01, 2), round(-74.10 + j * 0.01, 2)) for i in range(8) for j in range(5)
]
AJUSTES = Ajustes.from_dict(
    {"genericos": ["parque", "cai", "auditorio", "coliseo", "salon comunal", "unidad medica"]}
)


class FakeLugares:
    def __init__(self, rows=(), stops=STOPS):
        self.rows = list(rows)
        self.stops = stops
        self.runs = []
        self.started = []
        self.writes = []

    def start_run(self, source_id):
        self.started.append(source_id)
        return len(self.started)

    def finish_run(self, run_id, status, rows=None, error=None):
        self.runs.append((self.started[run_id - 1], status, rows, error))

    def row_count(self, table, source=None):
        assert table == "lugares" and source is None
        return len(self.rows)

    def replace_all(self, table, rows, source=None, columns=None):
        self.writes.append((table, source, columns))
        self.rows = rows

    def stop_points(self):
        return list(self.stops)

    def place_names(self):
        return [r["nombre"] for r in self.rows]


def serving(body=None, status=200, seen=None):
    def handler(request):
        if seen is not None:
            seen.append(str(request.url))
        return httpx.Response(status, content=body if body is not None else FIXTURE.read_bytes())

    return httpx.Client(transport=httpx.MockTransport(handler))


@pytest.fixture(autouse=True)
def scratch(tmp_path, monkeypatch):
    monkeypatch.setattr(tempfile, "tempdir", str(tmp_path))
    return tmp_path


def first_rows():
    store = FakeLugares()
    assert import_lugares(store, serving(), URL, AJUSTES) is not None
    return store.rows


def renamed(rows):
    return [{**r, "nombre": f"Antes {i}"} if i % 2 else r for i, r in enumerate(rows)]


def test_the_first_run_downloads_the_extract_writes_the_sitios_and_deletes_the_file(scratch):
    seen = []
    store = FakeLugares()
    n = import_lugares(store, serving(seen=seen), URL, AJUSTES)
    assert seen == [URL]
    assert n == len(store.rows) > 0
    assert store.writes == [("lugares", None, LUGARES_COLUMNS)]
    assert store.runs == [(SOURCE_ID, "ok", n, None)]
    assert [r["codigo"] for r in store.rows] == sorted(r["codigo"] for r in store.rows)
    hospital = next(r for r in store.rows if r["codigo"] == "osm-n162")
    assert hospital == {
        "codigo": "osm-n162",
        "nombre": "Hospital San Ignacio",
        "tipo": "hospital",
        "latitud": 4.596,
        "longitud": -74.075,
        "radio": None,
        "alias": hospital["alias"],
    }
    assert isinstance(hospital["alias"], list)
    assert all(set(r) == set(LUGARES_COLUMNS) for r in store.rows)
    assert list(scratch.iterdir()) == []


def test_the_run_log_line_counts_every_drop(capsys):
    import_lugares(FakeLugares(), serving(), URL, AJUSTES)
    assert capsys.readouterr().out.splitlines()[0] == (
        "lugares: 16 sitios; dropped quitar=0, categoria=0, prominencia=3, nombre=4, campus=2,"
        " mismo_nombre=3, alcance=1"
    )


def test_a_failed_download_marks_the_run_failed_keeps_the_rows_and_deletes_the_file(scratch):
    old = [{"codigo": "osm-n1", "nombre": "Viejo"}]
    store = FakeLugares(rows=old)
    assert import_lugares(store, serving(status=404), URL, AJUSTES) is None
    assert store.rows == old
    assert store.writes == []
    assert store.runs[0][:3] == (SOURCE_ID, "failed", None)
    assert "404" in store.runs[0][3]
    assert list(scratch.iterdir()) == []


def test_no_stops_within_reach_leaves_nothing_and_the_run_fails():
    old = [{"codigo": "osm-n1", "nombre": "Viejo"}]
    store = FakeLugares(rows=old, stops=[])
    assert import_lugares(store, serving(), URL, AJUSTES) is None
    assert store.rows == old
    assert store.runs[0][1] == "failed"


def test_fewer_than_half_the_previous_rows_fails_the_run():
    rows = first_rows()
    old = rows * 3
    store = FakeLugares(rows=old)
    assert import_lugares(store, serving(), URL, AJUSTES) is None
    assert store.rows == old
    assert "keeping the old ones" in store.runs[0][3]


def test_more_than_15_percent_new_names_fails_the_run_and_keeps_the_old_rows():
    old = renamed(first_rows())
    store = FakeLugares(rows=old)
    assert import_lugares(store, serving(), URL, AJUSTES) is None
    assert store.rows == old
    assert store.writes == []
    status, error = store.runs[0][1], store.runs[0][3]
    assert status == "failed"
    assert error.startswith("LayerError: ")
    assert "--aceptar-cambios" in error


def test_aceptar_cambios_lets_a_deliberate_change_through():
    rows = first_rows()
    store = FakeLugares(rows=renamed(rows))
    assert import_lugares(store, serving(), URL, AJUSTES, aceptar_cambios=True) == len(rows)
    assert store.rows == rows
    assert store.runs[0][1] == "ok"


def test_new_names_up_to_15_percent_pass_and_one_more_fails():
    previous = [f"Lugar {i}" for i in range(20)]
    check_new_names(previous, [*previous[:17], "Nuevo 1", "Nuevo 2", "Nuevo 3"], False)
    with pytest.raises(LayerError, match="20% of the names are new"):
        check_new_names(previous, [*previous[:16], "N1", "N2", "N3", "N4"], False)
    check_new_names(previous, [*previous[:16], "N1", "N2", "N3", "N4"], True)


def test_names_compare_folded_and_the_first_run_is_exempt():
    check_new_names(["Museo del Oro"], ["museo  DEL oro"], False)
    check_new_names([], ["Nuevo 1", "Nuevo 2"], False)


def run_main(monkeypatch, argv, store, ajustes=lambda: AJUSTES):
    connected = []

    class Conn:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

    real_client = httpx.Client
    monkeypatch.setenv("DATABASE_URL", "postgres://x")
    monkeypatch.setattr(lugares, "GEOFABRIK_URL", URL)
    monkeypatch.setattr(
        lugares.psycopg, "connect", lambda url, **k: connected.append((url, k)) or Conn()
    )
    monkeypatch.setattr(lugares, "PgStore", lambda conn: store)
    monkeypatch.setattr(lugares, "load_ajustes", ajustes)
    monkeypatch.setattr(
        lugares.httpx,
        "Client",
        lambda **k: real_client(
            transport=httpx.MockTransport(
                lambda request: httpx.Response(200, content=FIXTURE.read_bytes())
            )
        ),
    )
    code = lugares.main(argv)
    assert connected == [("postgres://x", {"autocommit": True})]
    return code


def test_the_command_reads_the_geofabrik_colombia_extract():
    assert GEOFABRIK_URL == "https://download.geofabrik.de/south-america/colombia-latest.osm.pbf"


def test_the_command_imports_and_exits_0(monkeypatch, capsys, scratch):
    store = FakeLugares()
    assert run_main(monkeypatch, [], store) == 0
    assert f"{SOURCE_ID}: {len(store.rows)} rows" in capsys.readouterr().out
    assert list(scratch.iterdir()) == []


def test_the_command_exits_1_when_the_guard_stops_the_run(monkeypatch, capsys):
    old = renamed(first_rows())
    store = FakeLugares(rows=old)
    assert run_main(monkeypatch, [], store) == 1
    assert store.rows == old
    assert f"{SOURCE_ID}: failed" in capsys.readouterr().out


def test_the_command_passes_aceptar_cambios(monkeypatch):
    store = FakeLugares(rows=renamed(first_rows()))
    assert run_main(monkeypatch, ["--aceptar-cambios"], store) == 0
    assert store.runs[-1][1] == "ok"


def test_running_as_a_module_calls_main(monkeypatch):
    import runpy

    calls = []
    monkeypatch.setattr(lugares, "main", lambda argv=None: calls.append(argv) or 0)
    monkeypatch.setattr("sys.argv", ["python -m imports.lugares"])
    with pytest.raises(SystemExit) as e:
        runpy.run_module("imports.lugares", run_name="__main__")
    assert e.value.code == 0
    assert calls == [None]


def test_a_broken_override_file_marks_the_run_failed_and_exits_1(monkeypatch, capsys):
    def broken():
        raise ValueError("bad override file")

    old = [{"codigo": "osm-n1", "nombre": "Viejo"}]
    store = FakeLugares(rows=old)
    assert run_main(monkeypatch, [], store, broken) == 1
    assert store.rows == old
    assert store.writes == []
    assert store.runs == [(SOURCE_ID, "failed", None, "ValueError: bad override file")]
    assert f"{SOURCE_ID}: failed" in capsys.readouterr().out
