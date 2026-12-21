import argparse
import csv
import os
import sys
import time
from collections import defaultdict
from collections.abc import Callable
from dataclasses import dataclass, field
from functools import cache
from pathlib import Path
from typing import Protocol

import httpx
import psycopg

from .direcciones import normalizar_direccion

NOMINATIM = "https://nominatim.openstreetmap.org/search"
MIN_INTERVAL = 1.1
PRECISE = {"building", "amenity", "healthcare", "office", "shop"}
PRECISE_PLACES = {"house", "building"}


@dataclass(frozen=True)
class Scope:
    nombre: str
    codigo: str
    ciudad: str
    south: float
    west: float
    north: float
    east: float

    def contains(self, lat: float, lon: float) -> bool:
        return self.south <= lat <= self.north and self.west <= lon <= self.east

    @property
    def viewbox(self) -> str:
        return f"{self.west},{self.north},{self.east},{self.south}"


SCOPES = {"bogota": Scope("BOGOTA", "11001", "Bogotá", 4.45, -74.30, 4.85, -73.98)}
DIVIPOLA = Path(__file__).parent / "data" / "divipola_gdxc-w37w.csv"
SEAT_MARGIN = 0.12


@cache
def _municipios() -> dict[str, Scope]:
    scopes = {}
    with DIVIPOLA.open(encoding="utf-8") as f:
        for row in csv.DictReader(f):
            lat = float(row["latitud"].replace(",", "."))
            lon = float(row["longitud"].replace(",", "."))
            codigo = row["cod_mpio"]
            scopes[codigo] = Scope(
                codigo,
                codigo,
                f"{row['nom_mpio'].title()}, {row['dpto'].title()}",
                lat - SEAT_MARGIN,
                lon - SEAT_MARGIN,
                lat + SEAT_MARGIN,
                lon + SEAT_MARGIN,
            )
    return scopes


def scope_for(codigo: str) -> Scope:
    if codigo == SCOPES["bogota"].codigo:
        return SCOPES["bogota"]
    return _municipios()[codigo]


@dataclass(frozen=True)
class Sede:
    socrata_id: str
    direccion: str
    latitud: float | None
    clave: str | None


@dataclass(frozen=True)
class Cached:
    latitud: float | None
    longitud: float | None


class GeocoderUnavailable(Exception):
    pass


class GeoStore(Protocol):
    def municipios(self) -> list[str]: ...
    def sedes(self, scope: Scope) -> list[Sede]: ...
    def cached(self, keys: list[str]) -> dict[str, Cached]: ...
    def save(self, key: str, found: tuple[float, float] | None) -> None: ...
    def set_coordinates(self, ids: list[str], lat: float, lon: float, key: str) -> None: ...
    def clear_coordinates(self, ids: list[str]) -> None: ...
    def clear_orphans(self, scope: Scope) -> None: ...


class Geocoder(Protocol):
    def buscar(self, direccion: str, scope: Scope) -> tuple[float, float] | None: ...


class Nominatim:
    """Looks addresses up on OpenStreetMap's public Nominatim, at most one request every
    1.1 seconds and with a User-Agent that names Mirador and its contact, as its usage policy
    requires."""

    def __init__(
        self,
        client: httpx.Client,
        contacto: str,
        sleep: Callable[[float], None] = time.sleep,
        clock: Callable[[], float] = time.monotonic,
    ):
        self.client = client
        self.headers = {"User-Agent": f"Mirador (Cerkya) {contacto}"}
        self.sleep = sleep
        self.clock = clock
        self.last: float | None = None

    def _wait(self) -> None:
        if self.last is not None:
            pause = MIN_INTERVAL - (self.clock() - self.last)
            if pause > 0:
                self.sleep(pause)
        self.last = self.clock()

    def buscar(self, direccion: str, scope: Scope) -> tuple[float, float] | None:
        self._wait()
        params = {
            "q": f"{direccion}, {scope.ciudad}, Colombia",
            "format": "jsonv2",
            "limit": "5",
            "countrycodes": "co",
            "viewbox": scope.viewbox,
            "bounded": "1",
        }
        try:
            r = self.client.get(NOMINATIM, params=params, headers=self.headers)
            r.raise_for_status()
            hits = r.json()
        except (httpx.TransportError, httpx.HTTPStatusError, ValueError) as e:
            raise GeocoderUnavailable(f"{type(e).__name__}: {e}") from e
        for hit in hits:
            precise = hit.get("category") in PRECISE or (
                hit.get("category") == "place" and hit.get("type") in PRECISE_PLACES
            )
            lat, lon = float(hit["lat"]), float(hit["lon"])
            if precise and scope.contains(lat, lon):
                return lat, lon
        return None


@dataclass
class Summary:
    geocodificadas: int = 0
    sin_resultado: int = 0
    desde_cache: int = 0
    pendientes: int = 0
    interrumpida: bool = False
    sedes: int = 0
    claves: list[str] = field(default_factory=list)


def clave(scope: Scope, direccion: str) -> str:
    return f"{scope.nombre}|{direccion.upper()}"


def run(store: GeoStore, geocoder: Geocoder, scope: Scope, limit: int | None = None) -> Summary:
    summary = Summary()
    store.clear_orphans(scope)
    groups: dict[str, list[Sede]] = defaultdict(list)
    queries: dict[str, str] = {}
    unreadable: list[str] = []
    for sede in store.sedes(scope):
        normal = normalizar_direccion(sede.direccion)
        if normal is None:
            if sede.latitud is not None:
                unreadable.append(sede.socrata_id)
            continue
        key = clave(scope, normal)
        queries[key] = normal
        groups[key].append(sede)
    summary.sedes = sum(len(g) for g in groups.values())
    if unreadable:
        store.clear_coordinates(unreadable)
    known = store.cached(list(groups))

    def apply(key: str, found: Cached | tuple[float, float] | None) -> None:
        if isinstance(found, Cached):
            found = None if found.latitud is None else (found.latitud, found.longitud)
        stale = [s for s in groups[key] if s.clave != key or s.latitud is None]
        if found is not None:
            ids = [s.socrata_id for s in stale]
            if ids:
                store.set_coordinates(ids, found[0], found[1], key)
        else:
            store.clear_coordinates([s.socrata_id for s in groups[key] if s.latitud is not None])

    pending = []
    for key in groups:
        if key in known:
            apply(key, known[key])
            summary.desde_cache += 1
        else:
            pending.append(key)
    for position, key in enumerate(pending):
        if limit is not None and position >= limit:
            summary.pendientes = len(pending) - position
            break
        try:
            found = geocoder.buscar(queries[key], scope)
        except GeocoderUnavailable as e:
            summary.interrumpida = True
            summary.pendientes = len(pending) - position
            print(f"geocode: stopped, Nominatim unavailable ({e})", file=sys.stderr)
            break
        store.save(key, found)
        apply(key, found)
        if found is None:
            summary.sin_resultado += 1
        else:
            summary.geocodificadas += 1
    return summary


def run_colombia(store: GeoStore, geocoder: Geocoder, limit: int | None = None) -> Summary:
    total = Summary()
    for codigo in store.municipios():
        left = None if limit is None else max(limit - total.geocodificadas - total.sin_resultado, 0)
        town = run(store, geocoder, scope_for(codigo), left)
        total.geocodificadas += town.geocodificadas
        total.sin_resultado += town.sin_resultado
        total.desde_cache += town.desde_cache
        total.pendientes += town.pendientes
        total.sedes += town.sedes
        if town.interrumpida:
            total.interrumpida = True
            break
    return total


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        prog="python -m imports.geocode",
        description="Geocode company REPS sites once with Nominatim; already answered addresses "
        "(found or not) are never asked again.",
    )
    ap.add_argument(
        "--scope",
        default="bogota",
        help="bogota, a DIVIPOLA municipality code such as 05001, or colombia for every "
        "municipality with company sites, largest first",
    )
    ap.add_argument("--limit", type=int, help="most new addresses to ask Nominatim in this run")
    args = ap.parse_args(argv)
    contacto = os.environ.get("DEVELOPER_CONTACT_EMAIL", "").strip()
    if not contacto:
        print(
            "geocode: DEVELOPER_CONTACT_EMAIL is not set; Nominatim's usage policy needs a "
            "contact in the User-Agent",
            file=sys.stderr,
        )
        return 2
    from .store import PgGeoStore

    try:
        scope = SCOPES.get(args.scope) or (
            None if args.scope == "colombia" else scope_for(args.scope)
        )
    except KeyError:
        print(f"geocode: unknown scope {args.scope}", file=sys.stderr)
        return 2

    with (
        httpx.Client(timeout=httpx.Timeout(30)) as client,
        psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn,
    ):
        store, geocoder = PgGeoStore(conn), Nominatim(client, contacto)
        if args.scope == "colombia":
            summary = run_colombia(store, geocoder, args.limit)
        else:
            summary = run(store, geocoder, scope, args.limit)
    print(
        f"geocode {args.scope}: {summary.geocodificadas} found, {summary.sin_resultado} without "
        f"result, {summary.desde_cache} already known, {summary.pendientes} left"
    )
    return 1 if summary.interrumpida else 0


if __name__ == "__main__":
    from imports.geocode import main as imported_main

    sys.exit(imported_main())
