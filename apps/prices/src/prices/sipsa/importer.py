import tempfile
from collections.abc import Callable
from datetime import date, timedelta
from pathlib import Path
from typing import Protocol

from .parse import SipsaRow, parse_response


class Store(Protocol):
    def upsert(self, rows: list[SipsaRow]) -> None: ...
    def record_run(
        self, status: str, rows: int | None = None, error: str | None = None
    ) -> None: ...


def import_recent(
    today: date,
    download: Callable[[Path], None],
    store: Store,
    days: int = 14,
) -> int | None:
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "sipsa.xml"
        try:
            download(path)
        except Exception as e:
            store.record_run("failed", error=f"{type(e).__name__}: {e}")
            return None
        rows = list(parse_response(path, since=today - timedelta(days=days)))
    store.upsert(rows)
    store.record_run("ok", rows=len(rows))
    return len(rows)
