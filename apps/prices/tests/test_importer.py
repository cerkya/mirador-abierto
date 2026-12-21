from datetime import date, datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from prices.corabastos.importer import Outcome, import_day

BOGOTA = ZoneInfo("America/Bogota")
PDF = (Path(__file__).parent / "fixtures" / "boletin_20261126_p4_p11.pdf").read_bytes()


class FakeStore:
    def __init__(self):
        self.saved = {}
        self.runs = []

    def has_day(self, day):
        return day in self.saved

    def save(self, day, rows):
        self.saved[day] = rows

    def record_run(self, status, rows=None, error=None):
        self.runs.append((status, rows, error))


def at(y, m, d, h):
    return datetime(y, m, d, h, tzinfo=BOGOTA)


def test_imports_a_published_bulletin_with_libra_prices():
    store = FakeStore()
    out = import_day(date(2026, 11, 26), at(2026, 11, 26, 15), lambda url: PDF, store)
    assert out is Outcome.IMPORTED
    rows = store.saved[date(2026, 11, 26)]
    assert len(rows) == 37
    arroz = next(r for r in rows if r.producto == "ARROZ CORRIENTE")
    assert str(arroz.libra_extra) == "1600"
    assert store.runs == [("ok", 37, None)]


def test_skips_days_without_a_bulletin():
    store = FakeStore()
    out = import_day(date(2026, 11, 28), at(2026, 11, 28, 15), lambda url: PDF, store)
    assert out is Outcome.NOT_A_BUSINESS_DAY
    assert store.runs == []


def test_does_not_download_a_day_already_imported():
    store = FakeStore()
    store.saved[date(2026, 11, 26)] = []
    calls = []
    out = import_day(date(2026, 11, 26), at(2026, 11, 26, 15), calls.append, store)
    assert out is Outcome.ALREADY_IMPORTED
    assert calls == []


def test_missing_bulletin_waits_until_ten_the_next_business_day():
    store = FakeStore()
    out = import_day(date(2026, 11, 27), at(2026, 11, 30, 9), lambda url: None, store)
    assert out is Outcome.RETRY_LATER
    assert store.runs == []


def test_missing_bulletin_after_the_deadline_is_recorded_as_failed():
    store = FakeStore()
    out = import_day(date(2026, 11, 27), at(2026, 11, 30, 10), lambda url: None, store)
    assert out is Outcome.GAVE_UP
    assert store.runs == [("failed", None, "no bulletin for 2026-11-27")]
