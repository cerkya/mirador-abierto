import hashlib
import json

import httpx
import pytest
from test_layers import FakeStore, fake_arcgis, no_sleep

from imports import relay
from imports.ciclorrutas import CICLORRUTAS, fetch_lines, import_lines


def lanes(n):
    return [
        {
            "attributes": {"RBICODIGO": i, "OBJECTID": i},
            "geometry": {"paths": [[[-74.07, 4.6], [-74.06, 4.61]]]},
        }
        for i in range(1, n + 1)
    ]


def digest(store):
    return hashlib.sha256(json.dumps([store.replaced, store.existing]).encode()).hexdigest()


@pytest.mark.parametrize(
    ("existing", "pulled", "kept_old"),
    [(0, 1, False), (10, 5, False), (11, 5, True), (16_000, 7_999, True), (16_000, 8_000, False)],
)
def test_a_pull_below_half_of_the_stored_lanes_keeps_them(existing, pulled, kept_old):
    store = FakeStore(existing=existing)
    before = digest(store)
    n = import_lines(CICLORRUTAS, store, fake_arcgis(lanes(pulled), []), sleep=no_sleep)
    if kept_old:
        assert n is None
        assert digest(store) == before
        assert store.runs == [
            (
                "bogota-red-biciusuarios",
                "failed",
                None,
                f"LayerError: only {pulled} of {existing} stops came back; keeping the old ones",
            )
        ]
    else:
        assert n == pulled
        assert store.existing == pulled
        assert store.runs == [("bogota-red-biciusuarios", "ok", pulled, None)]


@pytest.mark.parametrize(
    "answer",
    [
        httpx.ConnectError("no route to host"),
        httpx.ConnectTimeout("timed out"),
        httpx.Response(403),
        httpx.Response(200, text="<html>Acceso denegado</html>"),
    ],
)
def test_an_unreachable_or_broken_source_fails_the_run_and_keeps_the_old_lanes(answer):
    def handler(request: httpx.Request) -> httpx.Response:
        if isinstance(answer, Exception):
            raise answer
        return answer

    store = FakeStore(existing=3)
    before = digest(store)
    client = httpx.Client(transport=httpx.MockTransport(handler))
    assert import_lines(CICLORRUTAS, store, client, sleep=no_sleep) is None
    assert digest(store) == before
    assert store.runs[0][:3] == ("bogota-red-biciusuarios", "failed", None)


def test_the_relay_replay_applies_the_same_short_pull_check(monkeypatch):
    monkeypatch.setattr(relay, "pause", no_sleep)
    pages = relay.record(CICLORRUTAS, fake_arcgis(lanes(5), []), page_size=2)
    store = FakeStore(existing=12)
    before = digest(store)
    assert relay.load(CICLORRUTAS, store, relay.replay_client(pages), page_size=2) is None
    assert digest(store) == before
    assert "only 5 of 12" in store.runs[0][3]
    del pages["2"]
    assert relay.load(CICLORRUTAS, store, relay.replay_client(pages), page_size=2) is None
    assert digest(store) == before


def test_the_request_asks_for_every_lane_and_names_no_place():
    seen = []
    fetch_lines(CICLORRUTAS, fake_arcgis(lanes(1), seen), sleep=no_sleep)
    assert seen[0]["where"] == "1=1"
    assert not {"geometry", "geometryType", "distance", "inSR", "spatialRel"} & set(seen[0])
