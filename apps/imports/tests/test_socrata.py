import httpx

from imports.datasets import DATASETS
from imports.runner import Checkpoint, import_dataset
from imports.socrata import pages

DS = DATASETS["secop-multas-it5q-hg94"]


def fake_api(rows, seen):
    def handler(request: httpx.Request) -> httpx.Response:
        q = dict(request.url.params)
        seen.append({"path": request.url.path, "token": request.headers.get("x-app-token"), **q})
        where = q.get("$where", "")
        after = where.split(":id > '")[1].split("'")[0] if ":id > '" in where else ""
        since = (
            where.split(":updated_at > '")[1].split("'")[0] if ":updated_at > '" in where else ""
        )
        page = [r for r in rows if r[":id"] > after and r[":updated_at"] > since]
        return httpx.Response(200, json=page[: int(q["$limit"])])

    return httpx.Client(transport=httpx.MockTransport(handler))


def rows(n, updated="2026-11-27T10:00:00.000Z"):
    return [
        {
            ":id": f"row-{i:03}",
            ":updated_at": updated,
            "nombre_entidad_creadora": "ENT",
            "valor": "1",
        }
        for i in range(n)
    ]


def test_pages_walk_by_id_with_the_token_and_only_the_allowed_columns():
    seen = []
    got = list(pages(DS, since=None, page_size=2, client=fake_api(rows(5), seen), token="tok"))
    assert [len(p) for p in got] == [2, 2, 1]
    assert seen[0]["path"] == "/resource/it5q-hg94.json"
    assert seen[0]["token"] == "tok"
    assert seen[0]["$order"] == ":id"
    assert seen[0]["$select"].startswith(":id,:updated_at,")
    assert "representante" not in seen[0]["$select"]
    assert seen[1]["$where"] == ":id > 'row-001'"


def test_pages_since_a_watermark_only_ask_for_newer_rows():
    seen = []
    data = rows(2, "2026-11-01T00:00:00.000Z") + [
        {":id": "row-900", ":updated_at": "2026-11-28T00:00:00.000Z"}
    ]
    got = list(
        pages(
            DS,
            since="2026-11-20T00:00:00.000Z",
            page_size=10,
            client=fake_api(data, seen),
            token=None,
        )
    )
    assert [r[":id"] for p in got for r in p] == ["row-900"]
    assert seen[0]["$where"] == ":updated_at > '2026-11-20T00:00:00.000Z'"
    assert seen[0]["token"] is None


class FakeStore:
    def __init__(self, watermark=None, checkpoint=None):
        self.watermark = watermark
        self.checkpoint = checkpoint
        self.checkpoints = []
        self.upserted = []
        self.runs = []
        self.started = []

    def get_watermark(self, source_id):
        return self.watermark

    def upsert(self, ds, rows):
        self.upserted.extend(rows)

    def set_watermark(self, source_id, value):
        self.watermark = value

    def start_run(self, source_id):
        self.started.append(source_id)
        return len(self.started)

    def finish_run(self, run_id, status, rows=None, error=None):
        self.runs.append((self.started[run_id - 1], status, rows, error))

    def get_checkpoint(self, source_id):
        return self.checkpoint

    def set_checkpoint(self, source_id, checkpoint):
        self.checkpoint = checkpoint
        self.checkpoints.append(checkpoint)

    def clear_checkpoint(self, source_id):
        self.checkpoint = None


def no_sleep(seconds):
    pass


def test_import_dataset_redacts_upserts_and_moves_the_watermark():
    store = FakeStore()
    data = rows(3)
    data[1][":updated_at"] = "2026-11-28T01:00:00.000Z"
    n = import_dataset(DS, store, client=fake_api(data, []), token=None, page_size=2)
    assert n == 3
    assert [r["socrata_id"] for r in store.upserted] == ["row-000", "row-001", "row-002"]
    assert store.watermark == "2026-11-28T01:00:00.000Z"
    assert store.runs == [("secop-multas-it5q-hg94", "ok", 3, None)]


def test_a_capped_test_run_does_not_move_the_watermark():
    store = FakeStore()
    n = import_dataset(DS, store, client=fake_api(rows(5), []), token=None, page_size=2, max_rows=3)
    assert n == 4
    assert store.watermark is None


def test_a_failed_download_keeps_the_watermark_and_records_the_error():
    store = FakeStore(watermark="2026-11-01T00:00:00.000Z")

    def boom(request):
        return httpx.Response(500)

    n = import_dataset(
        DS,
        store,
        client=httpx.Client(transport=httpx.MockTransport(boom)),
        token=None,
        sleep=no_sleep,
    )
    assert n is None
    assert store.watermark == "2026-11-01T00:00:00.000Z"
    assert store.runs[0][1] == "failed"


def test_pages_accept_raw_control_characters_inside_text_values():
    body = '[{":id": "row-000", ":updated_at": "2026-11-27T10:00:00.000Z", "valor": "a\tb\x01c"}]'
    client = httpx.Client(
        transport=httpx.MockTransport(lambda request: httpx.Response(200, text=body))
    )
    got = list(pages(DS, since=None, page_size=2, client=client, token=None))
    assert got[0][0]["valor"] == "a\tb\x01c"


def flaky_api(data, failures, seen):
    inner = fake_api(data, seen)

    def handler(request: httpx.Request) -> httpx.Response:
        if failures:
            failure = failures.pop(0)
            if isinstance(failure, Exception):
                raise failure
            return httpx.Response(failure)
        return inner.get(str(request.url), headers=request.headers)

    return httpx.Client(transport=httpx.MockTransport(handler))


def test_pages_retry_a_dropped_connection_and_server_errors_with_backoff():
    waits = []
    failures = [httpx.ReadError("Connection reset by peer"), 503, 429]
    client = flaky_api(rows(3), failures, [])
    got = list(pages(DS, None, client, None, page_size=2, sleep=waits.append))
    assert [r[":id"] for p in got for r in p] == ["row-000", "row-001", "row-002"]
    assert waits == [2, 4, 8]


def test_pages_give_up_after_five_attempts():
    waits = []
    client = flaky_api(rows(3), [httpx.ReadError("reset")] * 5, [])
    try:
        list(pages(DS, None, client, None, page_size=2, sleep=waits.append))
    except httpx.ReadError:
        pass
    else:
        raise AssertionError("expected the last error to be raised")
    assert waits == [2, 4, 8, 16]


def test_pages_do_not_retry_a_client_error():
    waits = []
    client = flaky_api(rows(3), [404], [])
    try:
        list(pages(DS, None, client, None, page_size=2, sleep=waits.append))
    except httpx.HTTPStatusError as e:
        assert e.response.status_code == 404
    else:
        raise AssertionError("expected a 404")
    assert waits == []


def test_pages_start_after_a_given_id():
    seen = []
    got = list(pages(DS, None, fake_api(rows(4), seen), None, page_size=10, after="row-001"))
    assert [r[":id"] for p in got for r in p] == ["row-002", "row-003"]
    assert seen[0]["$where"] == ":id > 'row-001'"


def test_a_run_is_started_before_loading_and_finished_after():
    store = FakeStore()
    order = []
    store.start_run = lambda source_id: order.append("start") or 1
    store.started = [DS.source_id]
    real_upsert = store.upsert
    store.upsert = lambda ds, rows: order.append("upsert") or real_upsert(ds, rows)
    import_dataset(DS, store, client=fake_api(rows(2), []), token=None, page_size=10)
    assert order == ["start", "upsert"]
    assert store.runs == [(DS.source_id, "ok", 2, None)]


def test_a_failed_page_leaves_a_checkpoint_at_the_last_loaded_row():
    store = FakeStore()
    data = rows(5)
    data[1][":updated_at"] = "2026-11-28T01:00:00.000Z"
    calls = []

    def handler(request):
        calls.append(request)
        if len(calls) >= 3:
            raise httpx.ReadError("Connection reset by peer")
        return fake_api(data, []).get(str(request.url))

    client = httpx.Client(transport=httpx.MockTransport(handler))
    n = import_dataset(DS, store, client, None, page_size=2, sleep=no_sleep)
    assert n is None
    assert store.runs[0][:3] == (DS.source_id, "failed", 4)
    assert store.checkpoint == Checkpoint(
        since=None, after="row-003", newest="2026-11-28T01:00:00.000Z"
    )
    assert store.watermark is None


def test_the_next_run_resumes_from_the_checkpoint_and_then_clears_it():
    store = FakeStore(
        checkpoint=Checkpoint(since=None, after="row-003", newest="2026-11-28T01:00:00.000Z")
    )
    seen = []
    n = import_dataset(DS, store, client=fake_api(rows(5), seen), token=None, page_size=2)
    assert n == 1
    assert seen[0]["$where"] == ":id > 'row-003'"
    assert [r["socrata_id"] for r in store.upserted] == ["row-004"]
    assert store.watermark == "2026-11-28T01:00:00.000Z"
    assert store.checkpoint is None
    assert store.runs == [(DS.source_id, "ok", 1, None)]


def test_a_checkpoint_from_an_older_watermark_is_ignored():
    store = FakeStore(
        watermark="2026-11-20T00:00:00.000Z",
        checkpoint=Checkpoint(since=None, after="row-003", newest=None),
    )
    seen = []
    n = import_dataset(DS, store, client=fake_api(rows(2), seen), token=None, page_size=10)
    assert n == 2
    assert seen[0]["$where"] == ":updated_at > '2026-11-20T00:00:00.000Z'"


def test_a_capped_test_run_never_reads_or_writes_a_checkpoint():
    store = FakeStore(checkpoint=Checkpoint(since=None, after="row-003", newest=None))
    seen = []
    import_dataset(DS, store, client=fake_api(rows(5), seen), token=None, page_size=2, max_rows=2)
    assert "$where" not in seen[0]
    assert store.checkpoints == []
    assert store.checkpoint == Checkpoint(since=None, after="row-003", newest=None)
