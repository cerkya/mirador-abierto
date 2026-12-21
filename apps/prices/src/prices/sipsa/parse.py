import xml.etree.ElementTree as ET
from collections.abc import Iterator
from dataclasses import dataclass
from datetime import date
from decimal import Decimal
from pathlib import Path

CENTS = Decimal("0.01")


@dataclass(frozen=True)
class SipsaRow:
    fecha: date
    fuente_id: int
    fuente: str
    municipio_id: str
    municipio: str
    departamento: str
    grupo: str
    articulo: str
    minimo_kg: Decimal
    maximo_kg: Decimal
    promedio_kg: Decimal


def _money(text: str | None) -> Decimal:
    return Decimal(text or "0").quantize(CENTS)


def parse_response(path: Path | str, since: date) -> Iterator[SipsaRow]:
    for _, el in ET.iterparse(path):
        if el.tag != "return":
            continue
        fecha = date.fromisoformat((el.findtext("enmaFecha") or "")[:10])
        if fecha >= since:
            yield SipsaRow(
                fecha=fecha,
                fuente_id=int(Decimal(el.findtext("fuenId") or "0")),
                fuente=el.findtext("fuenNombre") or "",
                municipio_id=el.findtext("muniId") or "",
                municipio=el.findtext("muniNombre") or "",
                departamento=el.findtext("deptNombre") or "",
                grupo=el.findtext("grupNombre") or "",
                articulo=(el.findtext("artiNombre") or "").strip(),
                minimo_kg=_money(el.findtext("minimoKg")),
                maximo_kg=_money(el.findtext("maximoKg")),
                promedio_kg=_money(el.findtext("promedioKg")),
            )
        el.clear()
