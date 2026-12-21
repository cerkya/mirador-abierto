import argparse
import os
import sys

import httpx
import psycopg

from .ciclorrutas import CICLORRUTAS, import_lines
from .datasets import DATASETS
from .layers import LAYERS, import_layer
from .runner import import_dataset
from .store import PgStore
from .wifi import WIFI_SOURCES, import_wifi


def main() -> int:
    ap = argparse.ArgumentParser(prog="python -m imports")
    ap.add_argument(
        "--dataset",
        action="append",
        choices=sorted([*DATASETS, *LAYERS, CICLORRUTAS.source_id, *WIFI_SOURCES]),
    )
    ap.add_argument("--max-rows", type=int)
    ap.add_argument("--page-size", type=int, default=50_000)
    args = ap.parse_args()
    token = os.environ.get("SOCRATA_APP_TOKEN")
    failed = False
    client = httpx.Client(timeout=httpx.Timeout(30, read=300))
    with client, psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn:
        store = PgStore(conn)
        for source_id in args.dataset or [
            *LAYERS,
            CICLORRUTAS.source_id,
            *WIFI_SOURCES,
            *DATASETS,
        ]:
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
