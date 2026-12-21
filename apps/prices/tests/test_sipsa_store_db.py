import os
from datetime import date
from decimal import Decimal

import pytest

from prices.sipsa.parse import SipsaRow
from prices.store import SipsaPgStore

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)


def row(promedio):
    return SipsaRow(
        date(2026, 11, 26),
        1,
        "Bogotá, D.C., Corabastos",
        "11001",
        "BOGOTÁ, D.C.",
        "BOGOTÁ, D.C.",
        "VERDURAS Y HORTALIZAS",
        "Zanahoria",
        Decimal(1500),
        Decimal(1900),
        Decimal(promedio),
    )


def test_upsert_is_idempotent_and_keeps_the_latest_value(conn):
    store = SipsaPgStore(conn)
    store.upsert([row(1700)])
    store.upsert([row(1750)])
    rows = conn.execute("select articulo, promedio_kg from sipsa_prices").fetchall()
    assert rows == [("Zanahoria", Decimal("1750.00"))]
    store.record_run("ok", rows=1)
    run = conn.execute("select source_id, status from import_runs order by id desc limit 1")
    assert run.fetchone() == ("dane-sipsa", "ok")


def test_reads_the_rows_of_one_market_and_day(conn):
    store = SipsaPgStore(conn)
    rows = store.rows_for(date(2026, 11, 26), fuente_id=1)
    assert [r.articulo for r in rows] == ["Zanahoria"]
    assert store.rows_for(date(2026, 11, 25), fuente_id=1) == []
