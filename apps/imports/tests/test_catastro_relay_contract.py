import httpx
import pytest
from test_layers import FakeStore, fake_arcgis, wifi

from imports import relay as snapshots
from imports.ciclorrutas import CICLORRUTAS, fetch_lines
from imports.layers import LAYERS, arcgis_route, fetch_layer, import_layer
from imports.wifi import WIFI_SOURCES, import_wifi

WIFI = LAYERS["bogota-zonas-wifi"]
RELAY = "https://abc123.relay.example.test"
RELAY_HOST = "abc123.relay.example.test"
TOKEN = "0123456789abcdef0123456789abcdef"
WIFI_PATH = "/catastro/serviciospublicos/conectividad/MapServer/0/query"
FIRST_PAGES = [
    f"{WIFI_PATH}?where=1%3D1&outFields=OBJECTID%2CCONNOMBRE%2CCONDIRECCION%2CLATITUD%2CLONGITUD"
    "&orderByFields=OBJECTID&returnGeometry=false&resultOffset=0&resultRecordCount=1000&f=json",
    "/catastro/Mapa_Referencia/Mapa_Referencia/MapServer/19/query"
    "?where=1%3D1&outFields=OBJECTID%2CRBICODIGO&orderByFields=OBJECTID&returnGeometry=true"
    "&outSR=4326&resultOffset=0&resultRecordCount=1000&f=json",
]


@pytest.fixture(autouse=True)
def relay_env(monkeypatch):
    monkeypatch.setenv("CATASTRO_RELAY_URL", RELAY)
    monkeypatch.setenv("RELAY_TOKEN", TOKEN)


def recording(requests, respond=lambda request: httpx.Response(200, json={"features": []})):
    def handler(request: httpx.Request) -> httpx.Response:
        requests.append(request)
        return respond(request)

    return httpx.Client(transport=httpx.MockTransport(handler))


def test_the_first_pages_ask_the_relay_for_the_paths_and_queries_its_contract_test_holds():
    requests = []
    fetch_layer(WIFI, recording(requests))
    fetch_lines(CICLORRUTAS, recording(requests))

    assert [r.url.raw_path.decode() for r in requests] == FIRST_PAGES
    assert {r.url.host for r in requests} == {RELAY_HOST}


def test_every_page_goes_through_the_relay_with_the_token():
    seen = []
    requests = []
    client = fake_arcgis([wifi(i) for i in range(1, 6)], seen)
    client.event_hooks["request"].append(requests.append)

    rows = fetch_layer(WIFI, client, page_size=2)

    assert len(rows) == 5
    assert [s["resultOffset"] for s in seen] == ["0", "2", "4"]
    assert {s["path"] for s in seen} == {WIFI_PATH}
    assert [r.url.host for r in requests] == [RELAY_HOST] * 3
    assert [r.headers["x-relay-token"] for r in requests] == [TOKEN] * 3


@pytest.mark.parametrize(
    "url",
    [
        "https://serviciosgis.catastrobogota.gov.co.evil.example/arcgis/rest/services/a/query",
        "https://evil.example/https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services/a",
        "http://serviciosgis.catastrobogota.gov.co/arcgis/rest/services/a/MapServer/0/query",
        "https://serviciosgis.catastrobogota.gov.co/arcgis/rest/servicesX/a/MapServer/0/query",
        "https://serviciosgis.catastrobogota.gov.co:8443/arcgis/rest/services/a/query",
        "https://user@serviciosgis.catastrobogota.gov.co/arcgis/rest/services/a/query",
        "https://gis.transmilenio.gov.co/arcgis/rest/services/Zonal/a/FeatureServer/0/query",
    ],
)
def test_only_catastro_service_urls_are_rewritten_or_given_the_token(url):
    assert arcgis_route(url) == (url, {})


def test_the_token_reaches_no_host_but_the_relay_and_only_under_catastro():
    requests = []
    store = FakeStore()
    client = recording(requests)
    for layer in LAYERS.values():
        import_layer(layer, store, client, sleep=lambda s: None)
    fetch_lines(CICLORRUTAS, client, sleep=lambda s: None)
    for source in WIFI_SOURCES.values():
        import_wifi(source, store, client, "socrata-app-token", sleep=lambda s: None)

    hosts = {r.url.host for r in requests}
    assert {RELAY_HOST, "gis.transmilenio.gov.co", "www.datos.gov.co"} <= hosts
    assert "serviciosgis.catastrobogota.gov.co" not in hosts
    for r in requests:
        assert TOKEN not in str(r.url)
        if r.url.host == RELAY_HOST:
            assert r.url.path.startswith("/catastro/")
            assert r.headers["x-relay-token"] == TOKEN
        else:
            assert "x-relay-token" not in r.headers


def test_a_relay_502_is_retried_through_the_relay_and_never_falls_back_to_catastro():
    requests = []
    slept = []
    store = FakeStore(existing=588)
    client = recording(
        requests, lambda request: httpx.Response(502, json={"error": "upstream_unavailable"})
    )

    n = import_layer(WIFI, store, client, sleep=slept.append)

    assert n is None
    assert store.replaced == []
    assert [r.url.host for r in requests] == [RELAY_HOST] * 5
    assert slept == [2, 4, 8, 16]
    assert TOKEN not in store.runs[0][3]


@pytest.mark.parametrize(
    "answer",
    [
        httpx.Response(401, json={"error": "unauthorized"}),
        httpx.Response(302, headers={"location": "https://evil.example/steal"}),
    ],
)
def test_a_relay_refusal_or_redirect_fails_the_run_after_one_request(answer):
    requests = []
    store = FakeStore(existing=588)

    n = import_layer(WIFI, store, recording(requests, lambda request: answer))

    assert n is None
    assert store.replaced == []
    assert [r.url.host for r in requests] == [RELAY_HOST]
    assert TOKEN not in store.runs[0][3]


def test_recorded_pages_still_replay_where_the_relay_variables_are_set():
    pages = snapshots.record(WIFI, fake_arcgis([wifi(i) for i in range(1, 6)], []), page_size=2)
    store = FakeStore()

    n = import_layer(WIFI, store, snapshots.replay_client(pages), page_size=2)

    assert sorted(pages) == ["0", "2", "4"]
    assert store.runs == [(WIFI.source_id, "ok", 5, None)]
    assert n == 5
