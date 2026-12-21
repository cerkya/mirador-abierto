import re
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from pathlib import Path

import pdfplumber

HEADER_WORDS = ("NOMBRE", "PRODUCTO", "PRECIO", "CALIDAD", "PRESENTACIÓN", "CANTIDAD", "UNIDAD")
VARIATION = {"estable": "estable", "sub": "sube", "baj": "baja"}


@dataclass(frozen=True)
class Row:
    producto: str
    presentacion: str
    cantidad: Decimal
    precio_extra: Decimal | None
    precio_primera: Decimal | None
    precio_unidad: Decimal | None
    variacion: str | None


def clean_price(text: str | None) -> Decimal | None:
    if not text:
        return None
    s = re.sub(r"[$\s]", "", text)
    if s in ("", "-", "N/A", "n/a"):
        return None
    if "," in s and "." in s:
        s = (
            s.replace(".", "").replace(",", ".")
            if s.rfind(",") > s.rfind(".")
            else s.replace(",", "")
        )
    elif "," in s:
        s = s.replace(",", "")
    elif re.fullmatch(r"\d{1,3}(\.\d{3})+", s):
        s = s.replace(".", "")
    try:
        return Decimal(s)
    except InvalidOperation:
        return None


def _first(row: list, indices: range) -> str | None:
    for i in indices:
        if i < len(row) and row[i] and str(row[i]).strip():
            return str(row[i]).strip()
    return None


def _variation(text: str | None) -> str | None:
    if not text:
        return None
    low = text.lower()
    return next((v for k, v in VARIATION.items() if k in low), None)


def parse_row(row: list) -> Row | None:
    if not row or len(row) < 15:
        return None
    producto = _first(row, range(0, 3))
    if not producto or any(w in producto.upper() for w in HEADER_WORDS):
        return None
    extra = clean_price(_first(row, range(12, 15)))
    primera = clean_price(_first(row, range(15, 18)))
    if extra is None and primera is None:
        return None
    presentacion = _first(row, range(3, 6)) or ""
    cantidad = clean_price(_first(row, range(6, 9))) or Decimal(1)
    return Row(
        producto=producto,
        presentacion=presentacion,
        cantidad=cantidad,
        precio_extra=extra,
        precio_primera=primera,
        precio_unidad=clean_price(_first(row, range(18, 21))),
        variacion=_variation(_first(row, range(21, 24))),
    )


def parse_pdf(path: Path | str) -> list[Row]:
    rows: list[Row] = []
    seen: set[tuple[str, str, Decimal]] = set()
    with pdfplumber.open(path) as pdf:
        for page in pdf.pages:
            for table in page.extract_tables():
                for raw in table:
                    row = parse_row(raw)
                    if row is None:
                        continue
                    key = (row.producto, row.presentacion, row.cantidad)
                    if key not in seen:
                        seen.add(key)
                        rows.append(row)
    return rows
