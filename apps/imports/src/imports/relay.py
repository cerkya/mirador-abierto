import argparse
import json
import os
import sys
import time
from typing import Any

import httpx

from imports.ciclorrutas import CICLORRUTAS, LineLayer, fetch_lines, import_lines
from imports.layers import LAYERS, Layer, SnapshotStore, fetch_layer, import_layer

pause = time.sleep
SOURCES: dict[str, Layer | LineLayer] = {**LAYERS, CICLORRUTAS.source_id: CICLORRUTAS}


def live_client() -> httpx.Client:
    return httpx.Client(timeout=httpx.Timeout(30, read=300))


def fetch(
    layer: Layer | LineLayer, client: httpx.Client, page_size: int = 1000
) -> list[dict[str, Any]]:
    """The rows of a point or line layer, as the nightly import reads them."""
    if isinstance(layer, LineLayer):
        return fetch_lines(layer, client, page_size, pause)
    return fetch_layer(layer, client, page_size, pause)


def load(
    layer: Layer | LineLayer, store: SnapshotStore, client: httpx.Client, page_size: int = 1000
) -> int | None:
    """Imports a point or line layer with the nightly import's checks."""
    if isinstance(layer, LineLayer):
        return import_lines(layer, store, client, page_size, pause)
    return import_layer(layer, store, client, page_size, pause)


def record(layer: Layer | LineLayer, client: httpx.Client, page_size: int = 1000) -> dict[str, str]:
    pages: dict[str, str] = {}

    def keep(response: httpx.Response) -> None:
        response.read()
        pages[response.request.url.params.get("resultOffset", "0")] = response.text

    client.event_hooks["response"].append(keep)
    fetch(layer, client, page_size)
    return pages


def replay_client(pages: dict[str, str]) -> httpx.Client:
    def serve(request: httpx.Request) -> httpx.Response:
        page = pages.get(request.url.params.get("resultOffset", "0"))
        if page is None:
            return httpx.Response(404, text="page not recorded")
        return httpx.Response(200, text=page)

    return httpx.Client(transport=httpx.MockTransport(serve))


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        prog="python -m imports.relay",
        description="Fetch an ArcGIS layer where it is reachable and load it where it is not.",
    )
    ap.add_argument("command", choices=["record", "replay"])
    ap.add_argument("layer", choices=sorted(SOURCES))
    ap.add_argument("pages", help="JSON file with the recorded pages")
    args = ap.parse_args(argv)
    layer = SOURCES[args.layer]

    if args.command == "record":
        try:
            with live_client() as client:
                pages = record(layer, client)
                rows = len(fetch(layer, replay_client(pages)))
        except Exception as e:
            print(f"{layer.source_id}: record failed: {type(e).__name__}: {e}", file=sys.stderr)
            return 1
        with open(args.pages, "w") as f:
            json.dump(pages, f)
        print(f"{layer.source_id}: recorded {rows} rows in {len(pages)} pages")
        return 0

    import psycopg

    from imports.store import PgStore

    with open(args.pages) as f:
        pages = json.load(f)
    with (
        replay_client(pages) as client,
        psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn,
    ):
        n = load(layer, PgStore(conn), client)
    print(f"{layer.source_id}: {'failed' if n is None else f'{n} rows'}")
    return 0 if n else 1


if __name__ == "__main__":
    sys.exit(main())
