import json
import time
from collections.abc import Callable, Iterator

import httpx

from .datasets import Dataset, Row

BASE = "https://www.datos.gov.co"
ATTEMPTS = 5


def _retryable(e: Exception) -> bool:
    if isinstance(e, httpx.TransportError):
        return True
    return isinstance(e, httpx.HTTPStatusError) and (
        e.response.status_code == 429 or e.response.status_code >= 500
    )


def get_with_retry(
    client: httpx.Client, url: str, params: dict, headers: dict, sleep: Callable[[float], None]
) -> httpx.Response:
    for attempt in range(ATTEMPTS):
        try:
            r = client.get(url, params=params, headers=headers)
            r.raise_for_status()
            return r
        except (httpx.TransportError, httpx.HTTPStatusError) as e:
            if attempt == ATTEMPTS - 1 or not _retryable(e):
                raise
            sleep(2 ** (attempt + 1))
    raise AssertionError("unreachable")


def pages(
    ds: Dataset,
    since: str | None,
    client: httpx.Client,
    token: str | None,
    page_size: int = 50_000,
    after: str | None = None,
    sleep: Callable[[float], None] = time.sleep,
) -> Iterator[list[Row]]:
    headers = {"User-Agent": "Mirador/0.1 (+https://cerkya.com)"}
    if token:
        headers["X-App-Token"] = token
    select = ",".join((":id", ":updated_at", *ds.fetch_columns))
    while True:
        where = []
        if since:
            where.append(f":updated_at > '{since}'")
        if after:
            where.append(f":id > '{after}'")
        params = {"$select": select, "$order": ":id", "$limit": str(page_size)}
        if where:
            params["$where"] = " AND ".join(where)
        r = get_with_retry(client, f"{BASE}/resource/{ds.socrata_id}.json", params, headers, sleep)
        page = json.loads(r.text, strict=False)
        if not page:
            return
        yield page
        if len(page) < page_size:
            return
        after = page[-1][":id"]
