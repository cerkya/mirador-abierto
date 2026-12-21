import os
from contextlib import nullcontext
from datetime import date
from decimal import Decimal
from pathlib import Path

import httpx
import pytest

import prices.sipsa.__main__ as sipsa_main
from prices.corabastos.importer import Price
from prices.sipsa.client import ENDPOINT, download, from_file
from prices.sipsa.crosscheck import crosscheck
from prices.sipsa.importer import import_recent
from prices.sipsa.parse import parse_response
from prices.sipsa.record import main as record_main

FIXTURE = Path(__file__).parent / "fixtures" / "sipsa_parcial_sample.xml"


def test_parse_keeps_rows_since_the_cutoff_with_typed_fields():
    rows = list(parse_response(FIXTURE, since=date(2026, 11, 20)))
    assert len(rows) == 38
    cebolla = next(r for r in rows if r.articulo == "Cebolla cabezona blanca" and r.fuente_id == 1)
    assert cebolla.fecha == date(2026, 11, 26)
    assert cebolla.fuente == "Bogotá, D.C., Corabastos"
    assert cebolla.municipio_id == "11001"
    assert (cebolla.minimo_kg, cebolla.maximo_kg, cebolla.promedio_kg) == (
        Decimal(1800),
        Decimal(2200),
        Decimal(2000),
    )


def test_parse_rounds_long_decimals_to_cents():
    rows = parse_response(FIXTURE, since=date(2026, 11, 20))
    arracacha = next(r for r in rows if r.articulo == "Arracacha*" and r.fuente_id == 1)
    assert arracacha.maximo_kg == Decimal("3666.67")


def test_parse_includes_other_markets():
    rows = list(parse_response(FIXTURE, since=date(2026, 11, 20)))
    assert {r.fuente_id for r in rows} == {1, 56}


def test_download_posts_a_soap_12_request_and_streams_to_a_file(tmp_path):
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["ct"] = request.headers["content-type"]
        seen["body"] = request.content.decode()
        seen["url"] = str(request.url)
        return httpx.Response(200, content=FIXTURE.read_bytes())

    out = tmp_path / "r.xml"
    download(out, client=httpx.Client(transport=httpx.MockTransport(handler)))
    assert seen["url"] == ENDPOINT
    assert seen["ct"].startswith("application/soap+xml")
    assert "promediosSipsaParcial" in seen["body"]
    assert out.read_bytes() == FIXTURE.read_bytes()


class FakeStore:
    def __init__(self):
        self.rows = []
        self.runs = []

    def upsert(self, rows):
        self.rows.extend(rows)

    def record_run(self, status, rows=None, error=None):
        self.runs.append((status, rows, error))


def test_import_recent_stores_the_last_days_and_records_the_run(tmp_path):
    store = FakeStore()

    def fake_download(path):
        Path(path).write_bytes(FIXTURE.read_bytes())

    n = import_recent(date(2026, 11, 28), fake_download, store, days=14)
    assert n == 38
    assert len(store.rows) == 38
    assert store.runs == [("ok", 38, None)]


def test_import_recent_records_a_failed_download():
    store = FakeStore()

    def broken(path):
        raise httpx.ConnectTimeout("timeout")

    n = import_recent(date(2026, 11, 28), broken, store, days=14)
    assert n is None
    assert store.runs == [("failed", None, "ConnectTimeout: timeout")]


def corabastos(producto, extra, primera, kilos):
    return Price(producto, "BULTO", kilos, extra, primera, "estable", kilos, None, None)


def test_crosscheck_matches_names_and_flags_large_differences():
    sipsa = [
        r
        for r in parse_response(FIXTURE, since=date(2026, 11, 26))
        if r.fuente_id == 1 and r.fecha == date(2026, 11, 26)
    ]
    rows = [
        corabastos("CEBOLLA CABEZONA BLANCA", Decimal(90000), Decimal(85000), Decimal(50)),
        corabastos("ZANAHORIA", Decimal(400000), Decimal(390000), Decimal(50)),
        corabastos("HUEVO ROJO AA", Decimal(15000), Decimal(15000), None),
        corabastos("PRODUCTO RARO", Decimal(1), Decimal(1), Decimal(1)),
    ]
    report = crosscheck(rows, sipsa)
    assert [m.producto for m in report.matches] == ["CEBOLLA CABEZONA BLANCA", "ZANAHORIA"]
    cebolla = report.matches[0]
    assert cebolla.corabastos_kg == Decimal(1750)
    assert cebolla.sipsa_kg == Decimal(2000)
    assert not cebolla.outlier
    assert report.matches[1].outlier
    assert report.unmatched == ["PRODUCTO RARO"]


def test_import_recent_reads_a_recorded_file(tmp_path):
    store = FakeStore()

    n = import_recent(date(2026, 11, 28), from_file(FIXTURE), store, days=14)
    assert n == 38
    assert len(store.rows) == 38
    assert store.runs == [("ok", 38, None)]


def test_import_recent_records_a_missing_file_as_a_failed_run(tmp_path):
    store = FakeStore()
    missing = tmp_path / "nope.xml"

    n = import_recent(date(2026, 11, 28), from_file(missing), store, days=14)
    assert n is None
    assert store.rows == []
    assert len(store.runs) == 1
    status, rows, error = store.runs[0]
    assert (status, rows) == ("failed", None)
    assert error.startswith("FileNotFoundError: ")


def test_import_recent_records_an_unreadable_file_as_a_failed_run(tmp_path):
    locked = tmp_path / "locked.xml"
    locked.write_bytes(FIXTURE.read_bytes())
    locked.chmod(0)
    if os.access(locked, os.R_OK):
        pytest.skip("running as root; every file is readable")
    store = FakeStore()

    n = import_recent(date(2026, 11, 28), from_file(locked), store, days=14)
    assert n is None
    assert store.rows == []
    assert store.runs[0][0] == "failed"
    assert store.runs[0][2].startswith("PermissionError: ")


class FakeCorabastos:
    def __init__(self, conn):
        pass

    def latest_day(self):
        return None


@pytest.fixture
def cli(monkeypatch):
    store = FakeStore()
    monkeypatch.setenv("DATABASE_URL", "postgresql://unused")
    monkeypatch.setattr(sipsa_main.psycopg, "connect", lambda *a, **k: nullcontext(object()))
    monkeypatch.setattr(sipsa_main, "SipsaPgStore", lambda conn: store)
    monkeypatch.setattr(sipsa_main, "PgStore", FakeCorabastos)

    def no_network(path):
        raise AssertionError("--xml must not call DANE")

    monkeypatch.setattr(sipsa_main, "download", no_network)
    return store


def test_cli_without_xml_still_downloads_from_dane(cli, monkeypatch, capsys):
    every_row = list(parse_response(FIXTURE, since=date(2000, 1, 1)))
    calls = []

    def fake_download(path):
        calls.append(path)
        Path(path).write_bytes(FIXTURE.read_bytes())

    monkeypatch.setattr(sipsa_main, "download", fake_download)
    code = sipsa_main.main(["--days", "100000"])
    assert code == 0
    assert len(calls) == 1
    assert cli.runs == [("ok", len(every_row), None)]
    assert capsys.readouterr().out == f"sipsa: {len(every_row)} rows from the last 100000 days\n"


def test_cli_xml_imports_the_file_instead_of_calling_dane(cli, capsys):
    every_row = list(parse_response(FIXTURE, since=date(2000, 1, 1)))

    code = sipsa_main.main(["--xml", str(FIXTURE), "--days", "100000"])
    assert code == 0
    assert len(cli.rows) == len(every_row)
    assert cli.runs == [("ok", len(every_row), None)]
    assert capsys.readouterr().out == f"sipsa: {len(every_row)} rows from the last 100000 days\n"


def test_cli_xml_with_a_missing_file_records_a_failed_run(cli, tmp_path, capsys):
    code = sipsa_main.main(["--xml", str(tmp_path / "nope.xml")])
    assert code == 1
    assert cli.rows == []
    assert [r[0] for r in cli.runs] == ["failed"]
    assert cli.runs[0][2].startswith("FileNotFoundError: ")
    assert capsys.readouterr().out == "sipsa: download failed; see import_runs\n"


def test_record_saves_the_response_and_counts_recent_rows(tmp_path, capsys):
    out = tmp_path / "sipsa.xml"

    def fake_download(path):
        Path(path).write_bytes(FIXTURE.read_bytes())

    code = record_main([str(out), "--days", "100000"], fetch=fake_download)
    assert code == 0
    assert out.read_bytes() == FIXTURE.read_bytes()
    rows = len(list(parse_response(FIXTURE, since=date(2000, 1, 1))))
    assert capsys.readouterr().out == (
        f"sipsa: recorded {out.stat().st_size} bytes, {rows} rows from the last 100000 days\n"
    )


def test_record_reports_a_failed_download_and_exits_1(tmp_path, capsys):
    out = tmp_path / "sipsa.xml"

    def broken(path):
        raise httpx.ConnectError("EOF in violation of protocol")

    code = record_main([str(out)], fetch=broken)
    assert code == 1
    assert not out.exists()
    captured = capsys.readouterr()
    assert captured.out == ""
    assert captured.err == "sipsa: record failed: ConnectError: EOF in violation of protocol\n"
