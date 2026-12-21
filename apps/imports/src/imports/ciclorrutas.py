import json
import math
import time
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from typing import Any

import httpx

from .layers import CATASTRO, LayerError, SnapshotStore, import_snapshot, query_features

LINE_COLUMNS = ("codigo", "coordenadas")
TOLERANCE_METERS = 5.0
DECIMALS = 5
BOGOTA_BOX = (-74.6, 3.7, -73.9, 4.9)
METERS_PER_DEGREE_LAT = 110_540.0
METERS_PER_DEGREE_LON = 111_320.0

Point = tuple[float, float]


@dataclass(frozen=True)
class LineLayer:
    """An ArcGIS polyline layer stored as one row of `(lon, lat)` points per path."""

    source_id: str
    url: str
    table: str
    id_field: str
    object_id_field: str = "OBJECTID"


CICLORRUTAS = LineLayer(
    "bogota-red-biciusuarios",
    f"{CATASTRO}/Mapa_Referencia/Mapa_Referencia/MapServer/19",
    "ciclorrutas",
    "RBICODIGO",
)


def _segment_distance(p: Point, a: Point, b: Point) -> float:
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = dx * dx + dy * dy
    t = (
        0.0
        if length == 0
        else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / length))
    )
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def simplify(points: Sequence[Point], tolerance: float = TOLERANCE_METERS) -> list[Point]:
    """Douglas-Peucker on `(lon, lat)` points, measuring `tolerance` in metres."""
    if len(points) < 3:
        return list(points)
    kx = METERS_PER_DEGREE_LON * math.cos(math.radians(points[0][1]))
    flat = [(lon * kx, lat * METERS_PER_DEGREE_LAT) for lon, lat in points]
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    pending = [(0, len(points) - 1)]
    while pending:
        first, last = pending.pop()
        farthest, index = 0.0, -1
        for i in range(first + 1, last):
            d = _segment_distance(flat[i], flat[first], flat[last])
            if d > farthest:
                farthest, index = d, i
        if index >= 0 and farthest > tolerance:
            keep[index] = True
            pending += [(first, index), (index, last)]
    return [p for p, kept in zip(points, keep, strict=True) if kept]


def _point(value: Any) -> Point | None:
    if not isinstance(value, list) or len(value) < 2:
        return None
    lon, lat = value[0], value[1]
    if any(isinstance(c, bool) or not isinstance(c, (int, float)) for c in (lon, lat)):
        return None
    west, south, east, north = BOGOTA_BOX
    if not (west <= lon <= east and south <= lat <= north):
        return None
    return float(lon), float(lat)


def _line(path: Any) -> list[list[float]] | None:
    if not isinstance(path, list):
        return None
    points = [_point(p) for p in path]
    if len(points) < 2 or any(p is None for p in points):
        return None
    line: list[list[float]] = []
    for lon, lat in simplify(points):
        rounded = [round(lon, DECIMALS), round(lat, DECIMALS)]
        if not line or line[-1] != rounded:
            line.append(rounded)
    return line if len(line) >= 2 else None


def _rows(layer: LineLayer, feature: dict[str, Any]) -> list[dict[str, Any]]:
    code = feature["attributes"].get(layer.id_field)
    paths = (feature.get("geometry") or {}).get("paths")
    if isinstance(code, bool) or not isinstance(code, int) or not isinstance(paths, list):
        return []
    rows = []
    for i, path in enumerate(paths, start=1):
        line = _line(path)
        if line is None:
            continue
        rows.append(
            {
                "codigo": f"{code}-{i}" if len(paths) > 1 else str(code),
                "coordenadas": json.dumps(line, separators=(",", ":")),
            }
        )
    return rows


def fetch_lines(
    layer: LineLayer,
    client: httpx.Client,
    page_size: int = 1000,
    sleep: Callable[[float], None] = time.sleep,
) -> list[dict[str, Any]]:
    """Every usable path of the layer, simplified to about 5 m and rounded to 5 decimals."""
    query = {
        "outFields": f"{layer.object_id_field},{layer.id_field}",
        "orderByFields": layer.object_id_field,
        "returnGeometry": "true",
        "outSR": "4326",
    }
    rows: list[dict[str, Any]] = []
    codes: set[str] = set()
    for feature in query_features(
        layer.url, query, layer.object_id_field, client, page_size, sleep
    ):
        for row in _rows(layer, feature):
            if row["codigo"] in codes:
                raise LayerError(f"repeated lane {row['codigo']}")
            codes.add(row["codigo"])
            rows.append(row)
    return rows


def import_lines(
    layer: LineLayer,
    store: SnapshotStore,
    client: httpx.Client,
    page_size: int = 1000,
    sleep: Callable[[float], None] = time.sleep,
) -> int | None:
    """Replaces the layer's table, keeping the old rows when fewer than half come back."""
    return import_snapshot(
        layer.source_id,
        layer.table,
        store,
        lambda: fetch_lines(layer, client, page_size, sleep),
        columns=LINE_COLUMNS,
    )
