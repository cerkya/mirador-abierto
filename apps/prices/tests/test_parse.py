from decimal import Decimal
from pathlib import Path

from prices.corabastos.parse import clean_price, parse_pdf, parse_row

FIXTURE = Path(__file__).parent / "fixtures" / "boletin_20261126_p4_p11.pdf"


def test_clean_price_reads_colombian_formats():
    assert clean_price("$16,000") == Decimal("16000")
    assert clean_price("$16.000") == Decimal("16000")
    assert clean_price("$16.000,50") == Decimal("16000.50")
    assert clean_price("-") is None
    assert clean_price("") is None


def test_parse_row_maps_the_bulletin_columns():
    row = [
        "",
        "PAPA PASTUSA",
        "",
        "",
        "BULTO",
        "",
        "",
        "50",
        "",
        "",
        "BULTO",
        "",
        "",
        "$150,000",
        "",
        "",
        "$145,000",
        "",
        "",
        "$3,000",
        "",
        "",
        "Bajo",
        "",
    ]
    r = parse_row(row)
    assert r.producto == "PAPA PASTUSA"
    assert r.presentacion == "BULTO"
    assert r.cantidad == Decimal("50")
    assert r.precio_extra == Decimal("150000")
    assert r.precio_primera == Decimal("145000")
    assert r.precio_unidad == Decimal("3000")
    assert r.variacion == "baja"


def test_parse_row_skips_headers_and_rows_without_prices():
    assert parse_row(["", "Nombre", "", "", "Presentación"] + [""] * 19) is None
    assert parse_row(["", "PAPA", "", "", "BULTO"] + [""] * 19) is None


def test_parse_pdf_reads_every_price_row_of_the_real_bulletin():
    rows = parse_pdf(FIXTURE)
    assert len(rows) == 37
    names = {r.producto for r in rows}
    assert {"ARROZ CORRIENTE", "HUEVO ROJO AA", "CEBADA"} <= names
    arroz = next(r for r in rows if r.producto == "ARROZ CORRIENTE")
    assert (arroz.presentacion, arroz.cantidad, arroz.precio_extra) == (
        "BULTO",
        Decimal("50"),
        Decimal("160000"),
    )
