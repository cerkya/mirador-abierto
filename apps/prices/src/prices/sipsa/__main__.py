import argparse
import os
import sys
from datetime import datetime

import psycopg

from ..corabastos.calendar import BOGOTA
from ..store import PgStore, SipsaPgStore
from .client import download, from_file
from .crosscheck import crosscheck
from .importer import import_recent

CORABASTOS_FUENTE_ID = 1


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="python -m prices.sipsa")
    ap.add_argument("--days", type=int, default=14)
    ap.add_argument(
        "--xml",
        metavar="PATH",
        help="import a file saved by python -m prices.sipsa.record instead of calling DANE",
    )
    args = ap.parse_args(argv)
    fetch = from_file(args.xml) if args.xml else download
    today = datetime.now(BOGOTA).date()
    with psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn:
        sipsa = SipsaPgStore(conn)
        n = import_recent(today, fetch, sipsa, days=args.days)
        if n is None:
            print("sipsa: download failed; see import_runs")
            return 1
        print(f"sipsa: {n} rows from the last {args.days} days")
        coraba = PgStore(conn)
        day = coraba.latest_day()
        if day is None:
            return 0
        report = crosscheck(coraba.prices_for(day), sipsa.rows_for(day, CORABASTOS_FUENTE_ID))
    outliers = [m for m in report.matches if m.outlier]
    print(
        f"crosscheck {day}: {len(report.matches)} matched, {len(outliers)} differ by more than"
        f" 30%, {len(report.unmatched)} without a SIPSA match"
    )
    for m in outliers:
        print(f"  {m.producto}: Corabastos {m.corabastos_kg}/kg, SIPSA {m.sipsa_kg}/kg")
    return 0


if __name__ == "__main__":
    sys.exit(main())
