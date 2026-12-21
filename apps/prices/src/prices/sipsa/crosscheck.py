import unicodedata
from dataclasses import dataclass, field
from decimal import ROUND_HALF_UP, Decimal

from ..corabastos.importer import Price
from .parse import SipsaRow

OUTLIER = Decimal("0.30")


@dataclass(frozen=True)
class Match:
    producto: str
    corabastos_kg: Decimal
    sipsa_kg: Decimal
    outlier: bool


@dataclass
class Report:
    matches: list[Match] = field(default_factory=list)
    unmatched: list[str] = field(default_factory=list)


def normalize(name: str) -> str:
    plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode()
    return " ".join(plain.replace("*", " ").lower().split())


def crosscheck(corabastos: list[Price], sipsa: list[SipsaRow]) -> Report:
    by_name = {normalize(r.articulo): r for r in sipsa}
    report = Report()
    for p in corabastos:
        prices = [x for x in (p.precio_extra, p.precio_primera) if x is not None]
        if not p.kilos or not prices:
            continue
        s = by_name.get(normalize(p.producto))
        if s is None:
            report.unmatched.append(p.producto)
            continue
        kg = (sum(prices) / len(prices) / p.kilos).quantize(Decimal(1), rounding=ROUND_HALF_UP)
        outlier = s.promedio_kg > 0 and abs(kg / s.promedio_kg - 1) > OUTLIER
        report.matches.append(Match(p.producto, kg, s.promedio_kg, outlier))
    return report
