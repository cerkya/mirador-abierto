import os

import pytest

from imports.layers import LAYERS
from imports.lugares import LUGARES_COLUMNS
from imports.store import PgStore

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)


def sitio(codigo, nombre="Hospital San Ignacio", radio=None, alias=()):
    return {
        "codigo": codigo,
        "nombre": nombre,
        "tipo": "hospital",
        "latitud": 4.596,
        "longitud": -74.075,
        "radio": radio,
        "alias": list(alias),
    }


def stop(code, lat=4.6, lon=-74.1):
    return {"codigo": code, "nombre": "P", "direccion": None, "latitud": lat, "longitud": lon}


@pytest.fixture
def clean(conn):
    conn.execute("delete from lugares")
    for layer in LAYERS.values():
        conn.execute(f"delete from {layer.table}")
    yield conn


def test_the_lugares_table_takes_its_seven_columns_and_replaces_them(clean):
    store = PgStore(clean)
    store.replace_all("lugares", [sitio("osm-n1"), sitio("osm-n2")], columns=LUGARES_COLUMNS)
    store.replace_all(
        "lugares",
        [sitio("osm-r9", "Universidad Nacional", 600, ["la nacho", "unal"]), sitio("osm-n2")],
        columns=LUGARES_COLUMNS,
    )
    assert store.row_count("lugares") == 2
    assert clean.execute(
        "select codigo, nombre, tipo, latitud, longitud, radio, alias from lugares order by 1"
    ).fetchall() == [
        ("osm-n2", "Hospital San Ignacio", "hospital", 4.596, -74.075, None, []),
        ("osm-r9", "Universidad Nacional", "hospital", 4.596, -74.075, 600, ["la nacho", "unal"]),
    ]


def test_alias_defaults_to_an_empty_list(clean):
    clean.execute(
        "insert into lugares (codigo, nombre, tipo, latitud, longitud)"
        " values ('osm-n1', 'X', 'barrio', 4.6, -74.1)"
    )
    assert clean.execute("select alias, radio from lugares").fetchone() == ([], None)


def test_the_import_reads_the_previous_names_and_every_stop(clean):
    store = PgStore(clean)
    store.replace_all("lugares", [sitio("osm-n1", "Chapinero")], columns=LUGARES_COLUMNS)
    store.replace_all("paraderos_zonales", [stop("Z1", 4.61, -74.07)])
    store.replace_all("estaciones_troncales", [stop("T1", 4.62, -74.08)])
    assert store.place_names() == ["Chapinero"]
    assert sorted(store.stop_points()) == [(4.61, -74.07), (4.62, -74.08)]
