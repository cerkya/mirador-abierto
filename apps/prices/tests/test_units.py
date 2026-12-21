from decimal import Decimal

from prices.corabastos.units import kilos, per_libra


def test_weight_presentations_convert_to_kilos():
    assert kilos("ARROZ CORRIENTE", "BULTO", Decimal("50")) == Decimal("50")
    assert kilos("TOMATE CHONTO", "KILO", Decimal("1")) == Decimal("1")
    assert kilos("PLATANO HARTON", "CANASTILLA", Decimal("22")) == Decimal("22")
    assert kilos("CEBADA", "25 LIBRAS", Decimal("1")) == Decimal("12.5")
    assert kilos("MAIZ", "TONELADA", Decimal("1000")) == Decimal("1000")


def test_count_and_volume_presentations_have_no_weight():
    assert kilos("HUEVO ROJO AA", "30 UNIDADES", Decimal("1")) is None
    assert kilos("CILANTRO", "ATADO", Decimal("10")) is None
    assert kilos("ACEITE (1000 c.c)", "CAJA", Decimal("12")) is None


def test_per_libra_is_half_a_kilo_rounded_to_pesos():
    assert per_libra(Decimal("160000"), Decimal("50")) == Decimal("1600")
    assert per_libra(Decimal("58000"), Decimal("12.5")) == Decimal("2320")
    assert per_libra(Decimal("65000"), Decimal("22")) == Decimal("1477")
    assert per_libra(Decimal("1000"), None) is None
