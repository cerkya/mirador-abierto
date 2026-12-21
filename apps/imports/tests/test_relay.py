import json

import httpx
from test_layers import FakeStore, fake_arcgis, wifi

from imports import relay
from imports.layers import LAYERS, fetch_layer, import_layer

WIFI = LAYERS["bogota-zonas-wifi"]


def test_recorded_pages_replay_into_the_same_rows_the_live_service_gives():
    features = [wifi(i) for i in range(1, 6)]
    pages = relay.record(WIFI, fake_arcgis(features, []), page_size=2)
    assert sorted(pages) == ["0", "2", "4"]

    store = FakeStore()
    n = import_layer(WIFI, store, relay.replay_client(pages), page_size=2)

    live = fetch_layer(WIFI, fake_arcgis(features, []), page_size=2)
    assert n == 5
    assert store.replaced == [(WIFI.table, live)]
    assert store.runs == [(WIFI.source_id, "ok", 5, None)]


def test_a_missing_recorded_page_fails_the_run_and_keeps_the_old_table():
    features = [wifi(i) for i in range(1, 6)]
    pages = relay.record(WIFI, fake_arcgis(features, []), page_size=2)
    del pages["2"]

    store = FakeStore(existing=588)
    n = import_layer(WIFI, store, relay.replay_client(pages), page_size=2, sleep=lambda s: None)

    assert n is None
    assert store.replaced == []
    assert store.runs[0][:2] == (WIFI.source_id, "failed")


def test_the_record_command_writes_the_pages_as_json(tmp_path, monkeypatch, capsys):
    features = [wifi(i) for i in range(1, 4)]
    monkeypatch.setattr(relay, "live_client", lambda: fake_arcgis(features, []))
    out = tmp_path / "pages.json"

    code = relay.main(["record", "bogota-zonas-wifi", str(out)])

    assert code == 0
    assert list(json.loads(out.read_text())) == ["0"]
    assert "bogota-zonas-wifi: recorded 3 rows in 1 pages" in capsys.readouterr().out


def test_the_record_command_fails_when_the_service_is_unreachable(tmp_path, monkeypatch, capsys):
    def refuse(request):
        raise httpx.ConnectError("Network is unreachable")

    monkeypatch.setattr(
        relay, "live_client", lambda: httpx.Client(transport=httpx.MockTransport(refuse))
    )
    monkeypatch.setattr(relay, "pause", lambda s: None)
    out = tmp_path / "pages.json"

    code = relay.main(["record", "bogota-zonas-wifi", str(out)])

    assert code == 1
    assert not out.exists()
    assert "bogota-zonas-wifi: record failed: ConnectError" in capsys.readouterr().err
