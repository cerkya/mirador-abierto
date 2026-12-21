import os
from datetime import date
from decimal import Decimal

import pytest

from prices.corabastos.importer import Price
from prices.store import PgStore

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)


def price(name, libra):
    return Price(
        name,
        "BULTO",
        Decimal(50),
        Decimal(160000),
        Decimal(150000),
        "estable",
        Decimal(50),
        Decimal(libra),
        Decimal(1500),
    )


def test_saves_a_day_and_records_the_run(conn):
    store = PgStore(conn)
    day = date(2026, 11, 26)
    assert not store.has_day(day)
    store.save(day, [price("ARROZ CORRIENTE", 1600), price("ARROZ ORYZICA", 1700)])
    store.record_run("ok", rows=2)
    assert store.has_day(day)
    rows = conn.execute(
        "select producto, libra_extra from market_prices where fecha = %s order by producto", (day,)
    ).fetchall()
    assert rows == [("ARROZ CORRIENTE", Decimal(1600)), ("ARROZ ORYZICA", Decimal(1700))]
    run = conn.execute(
        "select source_id, status, row_count from import_runs order by id desc limit 1"
    ).fetchone()
    assert run == ("corabastos-boletin", "ok", 2)


def test_saving_the_same_day_again_replaces_it(conn):
    store = PgStore(conn)
    day = date(2026, 11, 26)
    store.save(day, [price("ARROZ CORRIENTE", 1650)])
    rows = conn.execute("select producto, libra_extra from market_prices where fecha = %s", (day,))
    assert rows.fetchall() == [("ARROZ CORRIENTE", Decimal(1650))]


def test_reads_back_a_saved_day_and_the_latest_day(conn):
    store = PgStore(conn)
    day = date(2026, 11, 26)
    assert store.latest_day() == day
    assert [p.producto for p in store.prices_for(day)] == ["ARROZ CORRIENTE"]
    assert store.prices_for(day)[0].libra_extra == Decimal(1650)
