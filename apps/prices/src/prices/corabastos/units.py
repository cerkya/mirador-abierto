import re
from decimal import ROUND_HALF_UP, Decimal

WEIGHT_PER_COUNT = {
    "KILO": Decimal(1),
    "BULTO": Decimal(1),
    "CANASTILLA": Decimal(1),
    "BOLSA": Decimal(1),
    "CAJA": Decimal(1),
    "CAJA DE MADERA": Decimal(1),
    "TONELADA": Decimal(1),
}
LIBRAS_PACK = re.compile(r"^(\d+)\s+LIBRAS?$")
VOLUME = re.compile(r"c\.?c|ml|litro|gal[oó]n", re.IGNORECASE)
KILOS_PER_LIBRA = Decimal("0.5")


def kilos(producto: str, presentacion: str, cantidad: Decimal) -> Decimal | None:
    pres = presentacion.strip().upper()
    if VOLUME.search(producto):
        return None
    pack = LIBRAS_PACK.match(pres)
    if pack:
        return Decimal(pack.group(1)) * KILOS_PER_LIBRA * cantidad
    per = WEIGHT_PER_COUNT.get(pres)
    return per * cantidad if per is not None else None


def per_libra(price: Decimal | None, kg: Decimal | None) -> Decimal | None:
    if price is None or not kg:
        return None
    return (price / kg * KILOS_PER_LIBRA).quantize(Decimal(1), rounding=ROUND_HALF_UP)
