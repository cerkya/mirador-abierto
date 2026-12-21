import csv
import io
import math
import re
import time
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from typing import Any

import httpx

from .datasets import Dataset
from .layers import LayerError, SnapshotStore, import_snapshot
from .redact import mask_ids_in_text
from .socrata import get_with_retry, pages

TABLE = "zonas_wifi"
CKAN = "https://datos.cali.gov.co/api/3/action/resource_show"
HEADERS = {"User-Agent": "Mirador/0.1 (+https://cerkya.com)"}
LATITUDES = (-4.3, 13.5)
LONGITUDES = (-82.0, -66.8)
DMS = re.compile(r"^(\d+(?:\.\d+)?)°\s*(\d+(?:\.\d+)?)'\s*(\d+(?:\.\d+)?)\"?\s*([NSEOW])?$")
PAIR = re.compile(r"^\(\s*(-?\d+(?:\.\d+)?)[\s,]+(-?\d+(?:\.\d+)?)\s*\)$")
NUMBERED = re.compile(r"^(\d+)_(?:ZW\s+)?(.+)$")

Raw = dict[str, Any]
Coordinates = tuple[float, float]

__all__ = ["WIFI_SOURCES", "LayerError", "WifiSource", "fetch_wifi", "import_wifi"]


def _number(value: Any) -> float | None:
    if isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        number = float(value)
    elif isinstance(value, str):
        text = value.strip().rstrip("°").strip()
        dms = DMS.match(text)
        if dms:
            degrees, minutes, seconds, hemisphere = dms.groups()
            number = float(degrees) + float(minutes) / 60 + float(seconds) / 3600
            if hemisphere in ("S", "O", "W"):
                number = -number
        else:
            try:
                number = float(text)
            except ValueError:
                return None
    else:
        return None
    return number if math.isfinite(number) else None


@dataclass(frozen=True)
class Point:
    field: str

    @property
    def fields(self) -> tuple[str, ...]:
        return (self.field,)

    def read(self, raw: Raw) -> Coordinates | None:
        value = raw.get(self.field)
        coords = value.get("coordinates") if isinstance(value, dict) else None
        if not isinstance(coords, list) or len(coords) != 2:
            return None
        lon, lat = (_number(c) for c in coords)
        return None if lat is None or lon is None else (lat, lon)


@dataclass(frozen=True)
class LatLon:
    lat: str
    lon: str
    west: bool = False

    @property
    def fields(self) -> tuple[str, ...]:
        return (self.lat, self.lon)

    def read(self, raw: Raw) -> Coordinates | None:
        lat, lon = _number(raw.get(self.lat)), _number(raw.get(self.lon))
        if lat is None or lon is None:
            return None
        marked_east = str(raw.get(self.lon, "")).strip().upper().endswith("E")
        return (lat, -abs(lon) if self.west and not marked_east else lon)


@dataclass(frozen=True)
class Pair:
    field: str

    @property
    def fields(self) -> tuple[str, ...]:
        return (self.field,)

    def read(self, raw: Raw) -> Coordinates | None:
        value = raw.get(self.field)
        found = PAIR.match(value.strip()) if isinstance(value, str) else None
        return (float(found.group(1)), float(found.group(2))) if found else None


@dataclass(frozen=True)
class WifiSource:
    source_id: str
    name_field: str
    coordinates: Point | LatLon | Pair
    address_fields: tuple[str, ...] = ()
    socrata_id: str | None = None
    ckan_resource: str | None = None
    mac_roman_text: bool = False
    numbered_names: bool = False

    @property
    def prefix(self) -> str:
        return self.source_id.removesuffix("-zonas-wifi")

    @property
    def columns(self) -> tuple[str, ...]:
        return tuple(
            dict.fromkeys((self.name_field, *self.address_fields, *self.coordinates.fields))
        )


WIFI_SOURCES: dict[str, WifiSource] = {
    source.source_id: source
    for source in [
        WifiSource(
            "pereira-zonas-wifi",
            "nombre_de_la_zona_wifi",
            Point("georeferenciaci_n"),
            ("direcci_n",),
            socrata_id="ffwn-j5cw",
        ),
        WifiSource(
            "bucaramanga-zonas-wifi",
            "nombre_zona_wifi",
            LatLon("latitud", "longitud", west=True),
            ("direccion",),
            socrata_id="9n9m-2dqq",
        ),
        WifiSource(
            "cali-zonas-wifi",
            "NOMBRE DE LA ZONA WIFI",
            LatLon("Latitud", "Longitud"),
            ("DIRECCIÓN",),
            ckan_resource="dbe631ec-92ed-46d0-86ea-98224cbffe32",
            numbered_names=True,
        ),
        WifiSource(
            "zipaquira-zonas-wifi",
            "zonawifi",
            Point("geocoded_column"),
            socrata_id="2seq-65bi",
        ),
        WifiSource(
            "acacias-zonas-wifi",
            "zona_wifi",
            LatLon("latitud", "longitud"),
            ("direccion",),
            socrata_id="r7mn-ty3w",
        ),
        WifiSource("itagui-zonas-wifi", "name", Point("point"), socrata_id="qa8v-6ivg"),
        WifiSource(
            "ibague-zonas-wifi",
            "ubicaci_n",
            LatLon("n", "w", west=True),
            socrata_id="wtm6-uphs",
        ),
        WifiSource(
            "puerto-gaitan-zonas-wifi",
            "name",
            LatLon("latitude", "longitude"),
            socrata_id="9m8p-xnb2",
        ),
        WifiSource(
            "valle-del-cauca-zonas-wifi",
            "ubicacion",
            LatLon("latitud", "longitud"),
            ("direccion", "municipio"),
            socrata_id="8zhi-vkbj",
        ),
        WifiSource(
            "risaralda-zonas-wifi",
            "ubicaci_n",
            Pair("georreferenciacion"),
            ("municipio",),
            socrata_id="52st-rqi9",
            mac_roman_text=True,
        ),
        WifiSource(
            "casanare-zonas-wifi",
            "nombre_de_la_zona",
            LatLon("latitud", "longitud"),
            ("municipio",),
            socrata_id="hvbw-s5i3",
        ),
    ]
}


def _repair(text: str) -> str:
    if "√" not in text:
        return text
    try:
        return text.encode("mac_roman").decode("utf-8")
    except (UnicodeEncodeError, UnicodeDecodeError):
        return text


def _text(source: WifiSource, value: Any) -> str | None:
    if not isinstance(value, str):
        return None
    clean = " ".join((_repair(value) if source.mac_roman_text else value).split())
    return mask_ids_in_text(clean) if clean else None


def _inside_colombia(coords: Coordinates | None) -> bool:
    if coords is None:
        return False
    lat, lon = coords
    return LATITUDES[0] <= lat <= LATITUDES[1] and LONGITUDES[0] <= lon <= LONGITUDES[1]


def _row(source: WifiSource, raw: Raw, row_id: Any) -> dict[str, Any] | None:
    name = _text(source, raw.get(source.name_field))
    if source.numbered_names:
        numbered = NUMBERED.match(name or "")
        row_id, name = numbered.groups() if numbered else (None, None)
    coords = source.coordinates.read(raw)
    if not isinstance(row_id, str) or not row_id or not name or not _inside_colombia(coords):
        return None
    parts = [_text(source, raw.get(f)) for f in source.address_fields]
    address = ", ".join(p for p in parts if p)
    return {
        "codigo": f"{source.prefix}:{row_id}",
        "nombre": name,
        "direccion": address or None,
        "latitud": coords[0],
        "longitud": coords[1],
    }


def _socrata_rows(
    source: WifiSource,
    client: httpx.Client,
    token: str | None,
    page_size: int,
    sleep: Callable[[float], None],
) -> Iterator[tuple[Raw, Any]]:
    dataset = Dataset(source.source_id, source.socrata_id or "", TABLE, source.columns)
    for page in pages(dataset, None, client, token, page_size, sleep=sleep):
        for raw in page:
            yield raw, raw.get(":id")


def _decode(content: bytes) -> str:
    try:
        return content.decode("cp1252")
    except UnicodeDecodeError:
        return content.decode("latin-1")


def _ckan_rows(
    source: WifiSource, client: httpx.Client, sleep: Callable[[float], None]
) -> Iterator[tuple[Raw, Any]]:
    meta = get_with_retry(client, CKAN, {"id": source.ckan_resource}, HEADERS, sleep).json()
    url = (meta.get("result") or {}).get("url") if meta.get("success") else None
    if not isinstance(url, str) or not url.startswith("https://"):
        raise LayerError(f"CKAN gave no download URL for {source.ckan_resource}")
    text = _decode(get_with_retry(client, url, {}, HEADERS, sleep).content)
    for raw in csv.DictReader(io.StringIO(text), delimiter=";"):
        yield raw, None


def fetch_wifi(
    source: WifiSource,
    client: httpx.Client,
    sleep: Callable[[float], None] = time.sleep,
    token: str | None = None,
    page_size: int = 1000,
) -> list[dict[str, Any]]:
    raws = (
        _ckan_rows(source, client, sleep)
        if source.ckan_resource
        else _socrata_rows(source, client, token, page_size, sleep)
    )
    rows: list[dict[str, Any]] = []
    codes: set[str] = set()
    for raw, row_id in raws:
        row = _row(source, raw, row_id)
        if row is None:
            continue
        if row["codigo"] in codes:
            raise LayerError(f"repeated zone {row['codigo']}")
        codes.add(row["codigo"])
        rows.append(row)
    return rows


def import_wifi(
    source: WifiSource,
    store: SnapshotStore,
    client: httpx.Client,
    token: str | None = None,
    sleep: Callable[[float], None] = time.sleep,
) -> int | None:
    return import_snapshot(
        source.source_id,
        TABLE,
        store,
        lambda: fetch_wifi(source, client, sleep, token),
        per_source=True,
    )
