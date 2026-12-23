import argparse
import os
import sys
from datetime import UTC, datetime, time, timedelta
from zoneinfo import ZoneInfo

import httpx
import psycopg

from .ciclorrutas import CICLORRUTAS, import_lines
from .datasets import DATASETS
from .layers import LAYERS, import_layer
from .runner import import_dataset
from .store import PgStore
from .wifi import WIFI_SOURCES, import_wifi

BOGOTA = ZoneInfo("America/Bogota")
NIGHTLY = time(2)


def last_nightly(now: datetime) -> datetime:
    local = now.astimezone(BOGOTA)
    start = datetime.combine(local.date(), NIGHTLY, BOGOTA)
    return start if local >= start else start - timedelta(days=1)


def up_to_date(run: tuple[str, datetime] | None, now: datetime) -> bool:
    return run is not None and run[0] == "ok" and run[1] >= last_nightly(now)


def main() -> int:
    ap = argparse.ArgumentParser(prog="python -m imports")
    ap.add_argument(
        "--dataset",
        action="append",
        choices=sorted([*DATASETS, *LAYERS, CICLORRUTAS.source_id, *WIFI_SOURCES]),
    )
    ap.add_argument("--max-rows", type=int)
    ap.add_argument("--page-size", type=int, default=50_000)
    ap.add_argument(
        "--catch-up",
        action="store_true",
        help="import only the sources without an ok run since the last 02:00 America/Bogota",
    )
    args = ap.parse_args()
    token = os.environ.get("SOCRATA_APP_TOKEN")
    failed = False
    client = httpx.Client(timeout=httpx.Timeout(30, read=300))
    with client, psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn:
        store = PgStore(conn)
        if not store.try_lock_imports():
            print("another import is running")
            return 0
        for source_id in args.dataset or [
            *LAYERS,
            CICLORRUTAS.source_id,
            *WIFI_SOURCES,
            *DATASETS,
        ]:
            if args.catch_up and up_to_date(store.latest_run(source_id), datetime.now(UTC)):
                print(f"{source_id}: up to date")
                continue
            if source_id in LAYERS:
                n = import_layer(LAYERS[source_id], store, client)
            elif source_id == CICLORRUTAS.source_id:
                n = import_lines(CICLORRUTAS, store, client)
            elif source_id in WIFI_SOURCES:
                n = import_wifi(WIFI_SOURCES[source_id], store, client, token)
            else:
                n = import_dataset(
                    DATASETS[source_id], store, client, token, args.page_size, args.max_rows
                )
            failed |= n is None
            print(f"{source_id}: {'failed' if n is None else f'{n} rows'}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
