import time
from collections.abc import Callable
from dataclasses import dataclass
from typing import Protocol

import httpx

from .datasets import Dataset, Row
from .socrata import pages


@dataclass(frozen=True)
class Checkpoint:
    since: str | None
    after: str
    newest: str | None


class Store(Protocol):
    def get_watermark(self, source_id: str) -> str | None: ...
    def set_watermark(self, source_id: str, value: str) -> None: ...
    def upsert(self, ds: Dataset, rows: list[Row]) -> None: ...
    def start_run(self, source_id: str) -> int: ...
    def finish_run(
        self, run_id: int, status: str, rows: int | None = None, error: str | None = None
    ) -> None: ...
    def get_checkpoint(self, source_id: str) -> Checkpoint | None: ...
    def set_checkpoint(self, source_id: str, checkpoint: Checkpoint) -> None: ...
    def clear_checkpoint(self, source_id: str) -> None: ...
    def vacuum(self, table: str) -> list[str]: ...


def import_dataset(
    ds: Dataset,
    store: Store,
    client: httpx.Client,
    token: str | None,
    page_size: int = 50_000,
    max_rows: int | None = None,
    sleep: Callable[[float], None] = time.sleep,
    log: Callable[[str], None] = print,
) -> int | None:
    count = _load(ds, store, client, token, page_size, max_rows, sleep)
    if ds.vacuum_after:
        _vacuum(ds, store, log)
    return count


def _vacuum(ds: Dataset, store: Store, log: Callable[[str], None]) -> None:
    start = time.monotonic()
    try:
        notices = store.vacuum(ds.table)
    except Exception as e:
        log(f"{ds.source_id}: vacuum failed: {type(e).__name__}: {e}")
        return
    log(f"{ds.source_id}: vacuum (analyze) {ds.table} in {time.monotonic() - start:.1f}s")
    for notice in notices:
        log(f"{ds.source_id}: vacuum warning: {notice}")


def _load(
    ds: Dataset,
    store: Store,
    client: httpx.Client,
    token: str | None,
    page_size: int,
    max_rows: int | None,
    sleep: Callable[[float], None],
) -> int | None:
    run_id = store.start_run(ds.source_id)
    since = store.get_watermark(ds.source_id)
    capped = max_rows is not None
    resume = None if capped else store.get_checkpoint(ds.source_id)
    if resume is not None and resume.since != since:
        resume = None
    after = resume.after if resume else None
    newest = resume.newest if resume else since
    count = 0
    try:
        for page in pages(ds, since, client, token, page_size, after=after, sleep=sleep):
            store.upsert(ds, [ds.transform(r) for r in page])
            count += len(page)
            newest = max([newest or "", *(r[":updated_at"] for r in page)])
            if capped and count >= max_rows:
                store.finish_run(run_id, "ok", rows=count, error="capped test run")
                return count
            if not capped:
                store.set_checkpoint(ds.source_id, Checkpoint(since, page[-1][":id"], newest))
    except Exception as e:
        store.finish_run(run_id, "failed", rows=count, error=f"{type(e).__name__}: {e}")
        return None
    if newest and newest != since:
        store.set_watermark(ds.source_id, newest)
    if not capped:
        store.clear_checkpoint(ds.source_id)
    store.finish_run(run_id, "ok", rows=count)
    return count
