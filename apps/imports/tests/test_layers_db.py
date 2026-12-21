import os

import httpx
import psycopg
import pytest

from imports.layers import LAYERS, import_layer
from imports.store import PgStore
from imports.wifi import WIFI_SOURCES, import_wifi

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)

ZONAL = LAYERS["transmilenio-paraderos-zonales"]


def stop(code, name="Paradero", lat=4.6, lon=-74.1, address="AC 1 - KR 9"):
    return {"codigo": code, "nombre": name, "direccion": address, "latitud": lat, "longitud": lon}


def feature(i, **over):
    attrs = {
        "objectid": i,
        "cenefa": f"{i:03}A01",
        "nombre": f"Paradero {i}",
        "direccion_bandera": "AC 1 - KR 9",
        "latitud": 4.5,
        "longitud": -74.1,
    }
    attrs.update(over)
    return {"attributes": attrs}


def service(features):
    return httpx.Client(
        transport=httpx.MockTransport(
            lambda request: httpx.Response(200, json={"features": features})
        )
    )


@pytest.fixture
def clean(conn):
    for layer in LAYERS.values():
        conn.execute(f"delete from {layer.table}")
    conn.execute("delete from import_runs")
    yield conn


def test_every_layer_table_takes_its_rows_and_counts_them(clean):
    store = PgStore(clean)
    for layer in LAYERS.values():
        scope = layer.source_id if layer.per_source else None
        assert store.row_count(layer.table, scope) == 0
        store.replace_all(layer.table, [stop("A"), stop("B", address=None)], scope)
        assert store.row_count(layer.table, scope) == 2
    assert clean.execute(
        "select codigo, nombre, direccion, latitud, longitud from paraderos_zonales order by 1"
    ).fetchall() == [
        ("A", "Paradero", "AC 1 - KR 9", 4.6, -74.1),
        ("B", "Paradero", None, 4.6, -74.1),
    ]


def test_the_wifi_table_takes_the_points_with_their_columns_and_source(clean):
    store = PgStore(clean)
    store.replace_all(
        "zonas_wifi",
        [stop("41", name="Parque 41"), stop("42", address=None)],
        "bogota-zonas-wifi",
    )
    assert clean.execute(
        "select codigo, nombre, direccion, latitud, longitud, fuente from zonas_wifi order by 1"
    ).fetchall() == [
        ("41", "Parque 41", "AC 1 - KR 9", 4.6, -74.1, "bogota-zonas-wifi"),
        ("42", "Paradero", None, 4.6, -74.1, "bogota-zonas-wifi"),
    ]


def test_a_wifi_source_replaces_and_counts_only_its_own_rows(clean):
    store = PgStore(clean)
    store.replace_all("zonas_wifi", [stop("41"), stop("42")], "bogota-zonas-wifi")
    store.replace_all("zonas_wifi", [stop("pereira:a")], "pereira-zonas-wifi")
    store.replace_all("zonas_wifi", [stop("pereira:b"), stop("pereira:c")], "pereira-zonas-wifi")
    assert store.row_count("zonas_wifi", "pereira-zonas-wifi") == 2
    assert store.row_count("zonas_wifi", "bogota-zonas-wifi") == 2
    assert store.row_count("zonas_wifi") == 4
    assert clean.execute("select codigo, fuente from zonas_wifi order by 1").fetchall() == [
        ("41", "bogota-zonas-wifi"),
        ("42", "bogota-zonas-wifi"),
        ("pereira:b", "pereira-zonas-wifi"),
        ("pereira:c", "pereira-zonas-wifi"),
    ]


def test_a_wifi_row_without_a_source_is_refused(clean):
    with pytest.raises(psycopg.errors.NotNullViolation):
        PgStore(clean).replace_all("zonas_wifi", [stop("41")])


def test_replace_drops_stops_that_are_gone_and_updates_the_ones_that_moved(clean):
    store = PgStore(clean)
    store.replace_all("paraderos_zonales", [stop("A"), stop("B"), stop("C")])
    store.replace_all("paraderos_zonales", [stop("A", lon=-74.2), stop("D")])
    assert clean.execute(
        "select codigo, longitud from paraderos_zonales order by 1"
    ).fetchall() == [
        ("A", -74.2),
        ("D", -74.1),
    ]


def test_a_failed_replace_keeps_the_old_stops(clean):
    store = PgStore(clean)
    store.replace_all("paraderos_zonales", [stop("A"), stop("B")])
    with pytest.raises(psycopg.errors.NotNullViolation):
        store.replace_all("paraderos_zonales", [stop("C"), stop("D", name=None)])
    assert store.row_count("paraderos_zonales") == 2
    assert clean.execute("select codigo from paraderos_zonales order by 1").fetchall() == [
        ("A",),
        ("B",),
    ]


def test_two_imports_end_to_end_replace_the_snapshot_and_record_runs(clean):
    first = [feature(1), feature(2), feature(3)]
    assert import_layer(ZONAL, PgStore(clean), service(first)) == 3
    second = [feature(1, nombre="Renombrado"), feature(3), feature(4)]
    assert import_layer(ZONAL, PgStore(clean), service(second)) == 3
    assert clean.execute("select codigo, nombre from paraderos_zonales order by 1").fetchall() == [
        ("001A01", "Renombrado"),
        ("003A01", "Paradero 3"),
        ("004A01", "Paradero 4"),
    ]
    runs = clean.execute(
        "select source_id, status, row_count, finished_at is not null from import_runs order by id"
    ).fetchall()
    assert runs == [(ZONAL.source_id, "ok", 3, True)] * 2


def test_a_sharp_drop_keeps_the_table_and_records_a_failed_run(clean):
    store = PgStore(clean)
    store.replace_all("paraderos_zonales", [stop(f"S{i}") for i in range(10)])
    assert import_layer(ZONAL, store, service([feature(1)])) is None
    assert store.row_count("paraderos_zonales") == 10
    assert clean.execute("select status, error from import_runs").fetchone()[0] == "failed"


def test_a_failing_wifi_import_keeps_every_row(clean):
    store = PgStore(clean)
    store.replace_all("zonas_wifi", [stop("41")], "bogota-zonas-wifi")
    store.replace_all("zonas_wifi", [stop("pereira:a"), stop("pereira:b")], "pereira-zonas-wifi")
    query = "select codigo, nombre, direccion, latitud, longitud, fuente from zonas_wifi order by 1"
    before = clean.execute(query).fetchall()
    broken = httpx.Client(transport=httpx.MockTransport(lambda request: httpx.Response(404)))
    assert import_wifi(WIFI_SOURCES["pereira-zonas-wifi"], store, broken) is None
    assert clean.execute(query).fetchall() == before
