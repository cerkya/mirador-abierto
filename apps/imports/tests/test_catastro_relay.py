import httpx
import pytest
from test_layers import FakeStore, wifi

from imports.ciclorrutas import CICLORRUTAS, fetch_lines
from imports.layers import LAYERS, fetch_layer, import_layer

WIFI = LAYERS["bogota-zonas-wifi"]
ZONAL = LAYERS["transmilenio-paraderos-zonales"]
CATASTRO = "https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services"
TOKEN = "0123456789abcdef0123456789abcdef"


def capture(requests, features=()):
    def handler(request: httpx.Request) -> httpx.Response:
        requests.append(request)
        return httpx.Response(200, json={"features": list(features)})

    return httpx.Client(transport=httpx.MockTransport(handler))


def relay_env(monkeypatch, url="https://relay.example.com/", token=TOKEN):
    for name, value in (("CATASTRO_RELAY_URL", url), ("RELAY_TOKEN", token)):
        if value is None:
            monkeypatch.delenv(name, raising=False)
        else:
            monkeypatch.setenv(name, value)


def test_the_wifi_layer_goes_through_the_relay_with_the_token(monkeypatch):
    relay_env(monkeypatch)
    requests = []
    store = FakeStore()

    n = import_layer(WIFI, store, capture(requests, [wifi(1), wifi(2)]))

    assert n == 2
    [request] = requests
    assert request.url.copy_with(query=None) == (
        "https://relay.example.com/catastro/serviciospublicos/conectividad/MapServer/0/query"
    )
    assert dict(request.url.params) == {
        "where": "1=1",
        "outFields": "OBJECTID,CONNOMBRE,CONDIRECCION,LATITUD,LONGITUD",
        "orderByFields": "OBJECTID",
        "returnGeometry": "false",
        "resultOffset": "0",
        "resultRecordCount": "1000",
        "f": "json",
    }
    assert request.headers["x-relay-token"] == TOKEN
    assert request.headers["user-agent"] == "Mirador/0.1 (+https://cerkya.com)"


def test_the_bike_lanes_go_through_the_relay(monkeypatch):
    relay_env(monkeypatch, url="https://relay.example.com")
    requests = []

    fetch_lines(CICLORRUTAS, capture(requests))

    [request] = requests
    assert request.url.copy_with(query=None) == (
        "https://relay.example.com/catastro/Mapa_Referencia/Mapa_Referencia/MapServer/19/query"
    )
    assert request.url.params["outSR"] == "4326"
    assert request.headers["x-relay-token"] == TOKEN


def test_transmilenio_layers_never_go_through_the_relay(monkeypatch):
    relay_env(monkeypatch)
    requests = []

    fetch_layer(ZONAL, capture(requests))

    [request] = requests
    assert request.url.copy_with(query=None) == f"{ZONAL.url}/query"
    assert request.url.host == "gis.transmilenio.gov.co"
    assert "x-relay-token" not in request.headers


@pytest.mark.parametrize(
    "url, token",
    [(None, None), ("https://relay.example.com", None), (None, TOKEN), ("", TOKEN)],
)
def test_catastro_is_called_directly_unless_both_relay_variables_are_set(monkeypatch, url, token):
    relay_env(monkeypatch, url=url, token=token)
    requests = []
    store = FakeStore()

    n = import_layer(WIFI, store, capture(requests, [wifi(1)]))

    assert n == 1
    [request] = requests
    assert request.url.copy_with(query=None) == (
        f"{CATASTRO}/serviciospublicos/conectividad/MapServer/0/query"
    )
    assert request.url.params["resultOffset"] == "0"
    assert "x-relay-token" not in request.headers
    assert request.headers["user-agent"] == "Mirador/0.1 (+https://cerkya.com)"


def test_the_layer_urls_still_name_catastro():
    assert WIFI.url == f"{CATASTRO}/serviciospublicos/conectividad/MapServer/0"
    assert CICLORRUTAS.url == f"{CATASTRO}/Mapa_Referencia/Mapa_Referencia/MapServer/19"
