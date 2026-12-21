import argparse
import os
import sys
from datetime import date, datetime

import httpx
import psycopg

from ..store import PgStore
from .calendar import BOGOTA, is_business_day, previous_business_day
from .importer import Outcome, import_day

USER_AGENT = "Mirador/0.1 (+https://cerkya.com)"


def fetch(url: str) -> bytes | None:
    r = httpx.get(url, headers={"User-Agent": USER_AGENT}, timeout=60, follow_redirects=True)
    if r.status_code == 200 and r.content[:4] == b"%PDF":
        return r.content
    return None


def days_to_try(today: date) -> list[date]:
    days = [previous_business_day(today)]
    if is_business_day(today):
        days.append(today)
    return days


def main() -> int:
    ap = argparse.ArgumentParser(prog="python -m prices.corabastos")
    ap.add_argument("--day", type=date.fromisoformat, action="append")
    args = ap.parse_args()
    now = datetime.now(BOGOTA)
    days = args.day or days_to_try(now.date())
    with psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn:
        store = PgStore(conn)
        results = {d: import_day(d, now, fetch, store) for d in days}
    for d, out in results.items():
        print(f"corabastos {d.isoformat()}: {out.value}")
    return 1 if Outcome.GAVE_UP in results.values() else 0


if __name__ == "__main__":
    sys.exit(main())
