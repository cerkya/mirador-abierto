import tempfile
from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from enum import Enum
from typing import Protocol

from .calendar import bulletin_url, give_up_at, is_business_day
from .parse import Row, parse_pdf
from .units import kilos, per_libra


class Outcome(Enum):
    IMPORTED = "imported"
    ALREADY_IMPORTED = "already_imported"
    NOT_A_BUSINESS_DAY = "not_a_business_day"
    RETRY_LATER = "retry_later"
    GAVE_UP = "gave_up"


@dataclass(frozen=True)
class Price:
    producto: str
    presentacion: str
    cantidad: Decimal
    precio_extra: Decimal | None
    precio_primera: Decimal | None
    variacion: str | None
    kilos: Decimal | None
    libra_extra: Decimal | None
    libra_primera: Decimal | None


class Store(Protocol):
    def has_day(self, day: date) -> bool: ...
    def save(self, day: date, rows: list[Price]) -> None: ...
    def record_run(
        self, status: str, rows: int | None = None, error: str | None = None
    ) -> None: ...


def to_price(row: Row) -> Price:
    kg = kilos(row.producto, row.presentacion, row.cantidad)
    return Price(
        producto=row.producto,
        presentacion=row.presentacion,
        cantidad=row.cantidad,
        precio_extra=row.precio_extra,
        precio_primera=row.precio_primera,
        variacion=row.variacion,
        kilos=kg,
        libra_extra=per_libra(row.precio_extra, kg),
        libra_primera=per_libra(row.precio_primera, kg),
    )


def import_day(
    day: date,
    now: datetime,
    fetch: Callable[[str], bytes | None],
    store: Store,
) -> Outcome:
    if not is_business_day(day):
        return Outcome.NOT_A_BUSINESS_DAY
    if store.has_day(day):
        return Outcome.ALREADY_IMPORTED
    pdf = fetch(bulletin_url(day))
    if pdf is None:
        if now < give_up_at(day):
            return Outcome.RETRY_LATER
        store.record_run("failed", error=f"no bulletin for {day.isoformat()}")
        return Outcome.GAVE_UP
    with tempfile.NamedTemporaryFile(suffix=".pdf") as f:
        f.write(pdf)
        f.flush()
        prices = [to_price(r) for r in parse_pdf(f.name)]
    store.save(day, prices)
    store.record_run("ok", rows=len(prices))
    return Outcome.IMPORTED
