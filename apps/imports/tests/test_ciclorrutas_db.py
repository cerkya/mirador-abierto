import json
import os

import pytest

from imports.ciclorrutas import CICLORRUTAS, LINE_COLUMNS
from imports.store import PgStore

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)


def line(codigo, points):
    return {"codigo": codigo, "coordenadas": json.dumps(points, separators=(",", ":"))}


def test_the_lanes_table_stores_the_points_as_json_and_replaces_them(conn):
    conn.execute("delete from ciclorrutas")
    store = PgStore(conn)
    store.replace_all(
        CICLORRUTAS.table, [line("1", [[-74.07, 4.6], [-74.06, 4.61]])], columns=LINE_COLUMNS
    )
    store.replace_all(
        CICLORRUTAS.table,
        [line("2", [[-74.05, 4.6], [-74.04, 4.61]]), line("3-1", [[-74.1, 4.7], [-74.1, 4.71]])],
        columns=LINE_COLUMNS,
    )
    assert store.row_count(CICLORRUTAS.table) == 2
    assert conn.execute("select codigo, coordenadas from ciclorrutas order by 1").fetchall() == [
        ("2", [[-74.05, 4.6], [-74.04, 4.61]]),
        ("3-1", [[-74.1, 4.7], [-74.1, 4.71]]),
    ]
