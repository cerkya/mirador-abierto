import httpx

from imports.datasets import DATASETS
from imports.runner import import_dataset

SECOP = DATASETS["secop-ii-jbjy-vk9h"]
MULTAS = DATASETS["secop-multas-it5q-hg94"]


def api(n):
    def handler(request: httpx.Request) -> httpx.Response:
        if "$where" in request.url.params and ":id >" in request.url.params["$where"]:
            return httpx.Response(200, json=[])
        return httpx.Response(
            200,
            json=[{":id": f"row-{i}", ":updated_at": "2026-11-27T10:00:00.000Z"} for i in range(n)],
        )

    return httpx.Client(transport=httpx.MockTransport(handler))


def down():
    return httpx.Client(transport=httpx.MockTransport(lambda request: httpx.Response(400)))


class Store:
    def __init__(self, notices=(), fails=None):
        self.events = []
        self.notices = list(notices)
        self.fails = fails

    def get_watermark(self, source_id):
        return None

    def set_watermark(self, source_id, value):
        pass

    def upsert(self, ds, rows):
        self.events.append(("upsert", len(rows)))

    def start_run(self, source_id):
        return 1

    def finish_run(self, run_id, status, rows=None, error=None):
        self.events.append(("finish", status))

    def get_checkpoint(self, source_id):
        return None

    def set_checkpoint(self, source_id, checkpoint):
        pass

    def clear_checkpoint(self, source_id):
        pass

    def vacuum(self, table):
        self.events.append(("vacuum", table))
        if self.fails:
            raise self.fails
        return self.notices


def test_a_secop_run_vacuums_its_table_after_finishing_and_logs_it():
    store, logs = Store(), []
    n = import_dataset(SECOP, store, api(2), None, page_size=10, log=logs.append)
    assert n == 2
    assert store.events[-2:] == [("finish", "ok"), ("vacuum", "secop_contratos")]
    assert len(logs) == 1
    assert logs[0].startswith("secop-ii-jbjy-vk9h: vacuum (analyze) secop_contratos in ")


def test_a_failed_secop_run_still_vacuums_what_it_loaded():
    store, logs = Store(), []
    n = import_dataset(SECOP, store, down(), None, log=logs.append)
    assert n is None
    assert store.events[-2:] == [("finish", "failed"), ("vacuum", "secop_contratos")]


def test_other_datasets_are_not_vacuumed():
    store, logs = Store(), []
    import_dataset(MULTAS, store, api(2), None, page_size=10, log=logs.append)
    assert ("vacuum", "secop_contratos_multas") not in store.events
    assert all(e[0] != "vacuum" for e in store.events)
    assert logs == []


def test_a_vacuum_postgres_skipped_is_logged_as_a_warning():
    store = Store(notices=['permission denied to vacuum "secop_contratos", skipping it'])
    logs = []
    import_dataset(SECOP, store, api(1), None, page_size=10, log=logs.append)
    assert logs[-1] == (
        'secop-ii-jbjy-vk9h: vacuum warning: permission denied to vacuum "secop_contratos",'
        " skipping it"
    )


def test_a_failed_vacuum_is_logged_and_keeps_the_run_result():
    store, logs = Store(fails=RuntimeError("connection lost")), []
    n = import_dataset(SECOP, store, api(2), None, page_size=10, log=logs.append)
    assert n == 2
    assert logs == ["secop-ii-jbjy-vk9h: vacuum failed: RuntimeError: connection lost"]
