from datetime import date, datetime
from zoneinfo import ZoneInfo

from prices.corabastos.calendar import (
    bulletin_url,
    give_up_at,
    is_business_day,
    previous_business_day,
)

BOGOTA = ZoneInfo("America/Bogota")


def test_weekends_and_colombian_holidays_are_not_business_days():
    assert is_business_day(date(2026, 11, 26))
    assert not is_business_day(date(2026, 11, 28))
    assert not is_business_day(date(2026, 11, 29))
    assert not is_business_day(date(2026, 12, 8))
    assert not is_business_day(date(2026, 12, 25))


def test_previous_business_day_skips_weekends_and_holidays():
    assert previous_business_day(date(2026, 11, 30)) == date(2026, 11, 27)
    assert previous_business_day(date(2026, 12, 9)) == date(2026, 12, 7)


def test_bulletin_url_follows_the_wordpress_upload_path():
    assert bulletin_url(date(2026, 11, 26)) == (
        "https://corabastos.com.co/wp-content/uploads/2026/11/Boletin_diario_20261126.pdf"
    )


def test_retry_window_ends_at_ten_the_next_business_day():
    assert give_up_at(date(2026, 11, 27)) == datetime(2026, 11, 30, 10, 0, tzinfo=BOGOTA)
    assert give_up_at(date(2026, 12, 7)) == datetime(2026, 12, 9, 10, 0, tzinfo=BOGOTA)
