from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

import holidays

BOGOTA = ZoneInfo("America/Bogota")
GIVE_UP_HOUR = time(10, 0)
_CO = holidays.country_holidays("CO", years=range(2024, 2036))


def is_business_day(day: date) -> bool:
    return day.weekday() < 5 and day not in _CO


def previous_business_day(day: date) -> date:
    d = day - timedelta(days=1)
    while not is_business_day(d):
        d -= timedelta(days=1)
    return d


def next_business_day(day: date) -> date:
    d = day + timedelta(days=1)
    while not is_business_day(d):
        d += timedelta(days=1)
    return d


def bulletin_url(day: date) -> str:
    return (
        f"https://corabastos.com.co/wp-content/uploads/{day:%Y}/{day:%m}/"
        f"Boletin_diario_{day:%Y%m%d}.pdf"
    )


def give_up_at(day: date) -> datetime:
    return datetime.combine(next_business_day(day), GIVE_UP_HOUR, tzinfo=BOGOTA)
