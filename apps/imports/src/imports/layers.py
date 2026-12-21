import json
import math
import os
import time
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import Any, Protocol

import httpx

from .redact import mask_ids_in_text
from .socrata import get_with_retry

SERVICES = "https://gis.transmilenio.gov.co/arcgis/rest/services"
CATASTRO = "https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services"
COLUMNS = ("codigo", "nombre", "direccion", "latitud", "longitud")
MIN_KEPT_RATIO = 0.5


class LayerError(Exception):
    pass


@dataclass(frozen=True)
class Layer:
    source_id: str
    url: str
    table: str
    id_field: str
    name_field: str
    address_field: str
    lat_field: str = "latitud"
    lon_field: str = "longitud"
    object_id_field: str = "objectid"
    per_source: bool = False

    @property
    def out_fields(self) -> tuple[str, ...]:
        return tuple(
            dict.fromkeys(
                (
                    self.object_id_field,
                    self.id_field,
                    self.name_field,
                    self.address_field,
                    self.lat_field,
                    self.lon_field,
                )
            )
        )


LAYERS: dict[str, Layer] = {
    layer.source_id: layer
    for layer in [
        Layer(
            "transmilenio-paraderos-zonales",
            f"{SERVICES}/Zonal/consulta_paraderos/FeatureServer/0",
            "paraderos_zonales",
            "cenefa",
            "nombre",
            "direccion_bandera",
        ),
        Layer(
            "transmilenio-estaciones-troncales",
            f"{SERVICES}/ConsultaSubgerenciaPlanificacionSITP"
            "/Consulta_Planificacion_SITP/FeatureServer/2",
            "estaciones_troncales",
            "num_est",
            "nom_est",
            "ub_est",
        ),
        Layer(
            "bogota-zonas-wifi",
            f"{CATASTRO}/serviciospublicos/conectividad/MapServer/0",
            "zonas_wifi",
            "OBJECTID",
            "CONNOMBRE",
            "CONDIRECCION",
            "LATITUD",
            "LONGITUD",
            "OBJECTID",
            per_source=True,
        ),
    ]
}


class SnapshotStore(Protocol):
    def start_run(self, source_id: str) -> int: ...
    def finish_run(
        self, run_id: int, status: str, rows: int | None = None, error: str | None = None
    ) -> None: ...
    def row_count(self, table: str, source: str | None = None) -> int: ...
    def replace_all(
        self,
        table: str,
        rows: list[dict[str, Any]],
        source: str | None = None,
        columns: tuple[str, ...] = COLUMNS,
    ) -> None: ...


def _text(value: Any) -> str | None:
    if not isinstance(value, str):
        return None
    clean = " ".join(value.split())
    return mask_ids_in_text(clean) if clean else None


def _coordinate(value: Any, limit: float) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    number = float(value)
    return number if math.isfinite(number) and abs(number) <= limit else None


def _row(layer: Layer, attrs: dict[str, Any]) -> dict[str, Any] | None:
    code = _text(str(attrs[layer.id_field])) if attrs.get(layer.id_field) is not None else None
    name = _text(attrs.get(layer.name_field))
    lat = _coordinate(attrs.get(layer.lat_field), 90)
    lon = _coordinate(attrs.get(layer.lon_field), 180)
    if not code or not name or lat is None or lon is None or (lat == 0 and lon == 0):
        return None
    return {
        "codigo": code,
        "nombre": name,
        "direccion": _text(attrs.get(layer.address_field)),
        "latitud": lat,
        "longitud": lon,
    }


def arcgis_route(url: str) -> tuple[str, dict[str, str]]:
    """The URL to call for an ArcGIS `url` and the headers it needs besides the user agent.

    Catastro answers only from a few countries, so when `CATASTRO_RELAY_URL` and `RELAY_TOKEN`
    are both set a Catastro URL goes through the relay's `/catastro/<path>` with the token.
    Other URLs, and Catastro without both variables, are called directly.
    """
    relay = os.environ.get("CATASTRO_RELAY_URL", "").rstrip("/")
    token = os.environ.get("RELAY_TOKEN", "")
    if relay and token and url.startswith(f"{CATASTRO}/"):
        return f"{relay}/catastro/{url.removeprefix(f'{CATASTRO}/')}", {"x-relay-token": token}
    return url, {}


def query_features(
    url: str,
    query: dict[str, str],
    object_id_field: str,
    client: httpx.Client,
    page_size: int = 1000,
    sleep: Callable[[float], None] = time.sleep,
) -> Iterator[dict[str, Any]]:
    """Yields every feature of an ArcGIS layer `/query`, paging by offset.

    `query` adds parameters such as `outFields` to `where=1=1` and the paging ones. A service
    that repeats an object id, answers an error body or promises a page it does not send
    raises `LayerError`.
    """
    target, extra = arcgis_route(f"{url}/query")
    headers = {"User-Agent": "Mirador/0.1 (+https://cerkya.com)", **extra}
    seen_objects: set[Any] = set()
    offset = 0
    while True:
        params = {
            "where": "1=1",
            **query,
            "resultOffset": str(offset),
            "resultRecordCount": str(page_size),
            "f": "json",
        }
        r = get_with_retry(client, target, params, headers, sleep)
        body = json.loads(r.text, strict=False)
        if "error" in body:
            error = body["error"] or {}
            raise LayerError(f"ArcGIS error {error.get('code')}: {error.get('message')}")
        features = body.get("features")
        if not isinstance(features, list):
            raise LayerError("ArcGIS answer has no features list")
        for feature in features:
            object_id = feature["attributes"].get(object_id_field)
            if object_id in seen_objects:
                raise LayerError(f"repeated object {object_id}: the service ignored the offset")
            seen_objects.add(object_id)
            yield feature
        if not body.get("exceededTransferLimit"):
            return
        if not features:
            raise LayerError("empty page although the service promised more")
        offset += len(features)


def fetch_layer(
    layer: Layer,
    client: httpx.Client,
    page_size: int = 1000,
    sleep: Callable[[float], None] = time.sleep,
) -> list[dict[str, Any]]:
    query = {
        "outFields": ",".join(layer.out_fields),
        "orderByFields": layer.object_id_field,
        "returnGeometry": "false",
    }
    rows: list[dict[str, Any]] = []
    codes: set[str] = set()
    for feature in query_features(
        layer.url, query, layer.object_id_field, client, page_size, sleep
    ):
        row = _row(layer, feature["attributes"])
        if row is None:
            continue
        if row["codigo"] in codes:
            raise LayerError(f"repeated stop code {row['codigo']}")
        codes.add(row["codigo"])
        rows.append(row)
    return rows


def import_snapshot(
    source_id: str,
    table: str,
    store: SnapshotStore,
    fetch: Callable[[], list[dict[str, Any]]],
    per_source: bool = False,
    columns: tuple[str, ...] = COLUMNS,
) -> int | None:
    run_id = store.start_run(source_id)
    scope = source_id if per_source else None
    try:
        rows = fetch()
        if not rows:
            raise LayerError("the service returned no stops")
        before = store.row_count(table, scope)
        if len(rows) < before * MIN_KEPT_RATIO:
            raise LayerError(f"only {len(rows)} of {before} stops came back; keeping the old ones")
        store.replace_all(table, rows, scope, columns)
    except Exception as e:
        store.finish_run(run_id, "failed", error=f"{type(e).__name__}: {e}")
        return None
    store.finish_run(run_id, "ok", rows=len(rows))
    return len(rows)


def import_layer(
    layer: Layer,
    store: SnapshotStore,
    client: httpx.Client,
    page_size: int = 1000,
    sleep: Callable[[float], None] = time.sleep,
) -> int | None:
    return import_snapshot(
        layer.source_id,
        layer.table,
        store,
        lambda: fetch_layer(layer, client, page_size, sleep),
        layer.per_source,
    )
