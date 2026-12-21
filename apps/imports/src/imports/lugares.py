import argparse
import json
import math
import os
import sys
import tempfile
from array import array
from collections import Counter, defaultdict
from collections.abc import Iterable, Iterator, Sequence
from dataclasses import dataclass, field, replace
from pathlib import Path, PurePosixPath
from typing import Any, Protocol
from urllib.parse import urlparse

import httpx
import osmium
import psycopg

from .layers import LayerError, SnapshotStore, import_snapshot
from .store import PgStore

GEOFABRIK_URL = "https://download.geofabrik.de/south-america/colombia-latest.osm.pbf"
SOURCE_ID = "osm-lugares-bogota"
TABLE = "lugares"
LUGARES_COLUMNS = ("codigo", "nombre", "tipo", "latitud", "longitud", "radio", "alias")
MAX_NEW_NAMES = 0.15
DROPS = ("quitar", "categoria", "prominencia", "nombre", "campus", "mismo_nombre", "alcance")
HEADERS = {"User-Agent": "Mirador/0.1 (+https://cerkya.com)"}
AJUSTES_PATH = Path(__file__).parent / "data" / "lugares_ajustes.json"
BBOX = (-74.25, 4.35, -73.97, 4.85)

CATEGORIES: tuple[tuple[str, str, str], ...] = (
    ("amenity", "university", "universidad"),
    ("amenity", "college", "instituto"),
    ("amenity", "hospital", "hospital"),
    ("amenity", "clinic", "centro_medico"),
    ("shop", "mall", "centro_comercial"),
    ("place", "neighbourhood", "barrio"),
    ("place", "quarter", "barrio"),
    ("place", "suburb", "localidad"),
    ("leisure", "park", "parque"),
    ("leisure", "stadium", "estadio"),
    ("leisure", "sports_centre", "deporte"),
    ("tourism", "museum", "museo"),
    ("amenity", "library", "biblioteca"),
    ("amenity", "theatre", "teatro"),
    ("amenity", "arts_centre", "teatro"),
    ("amenity", "marketplace", "plaza_mercado"),
    ("tourism", "attraction", "interes"),
    ("tourism", "theme_park", "interes"),
    ("place", "square", "interes"),
    ("amenity", "events_venue", "eventos"),
    ("amenity", "exhibition_centre", "eventos"),
    ("amenity", "conference_centre", "eventos"),
    ("aeroway", "aerodrome", "aeropuerto"),
    ("amenity", "townhall", "alcaldia"),
    ("office", "government", "entidad"),
    ("amenity", "courthouse", "justicia"),
    ("amenity", "place_of_worship", "iglesia"),
)
TIPOS = frozenset({tipo for _, _, tipo in CATEGORIES} | {"terminal"})
MIN_AREA = {"parque": 20_000.0, "eventos": 10_000.0}
WIKIDATA_ONLY = frozenset({"iglesia"})
KEPT_TAGS = frozenset(
    {key for key, _, _ in CATEGORIES} | {"name", "alt_name", "short_name", "wikidata"}
)
CAMPUS_INSIDE = frozenset({"universidad", "instituto", "biblioteca", "centro_medico", "teatro"})
CAMPUS_OUTSIDE = frozenset({"universidad", "hospital", "centro_comercial"})
TWIN_METERS = 300.0
TWIN_METERS_BARRIO = 1_500.0
REACH_METERS = 2_000.0
MIN_RADIO = 250
ID_CHUNK_BITS = 23
MAX_ID_CHUNKS = 200
ACCENTS = str.maketrans("áéíóúüñ", "aeiouun")

Ring = tuple[tuple[float, float], ...]


@dataclass(frozen=True)
class RawPlace:
    id: str
    tags: dict[str, str]
    lat: float
    lon: float
    area: float = 0.0
    ring: Ring | None = None


@dataclass(frozen=True)
class Sitio:
    id: str
    nombre: str
    tipo: str
    lat: float
    lon: float
    radio: int | None = None
    alias: tuple[str, ...] = ()
    area: float = 0.0
    ring: Ring | None = field(default=None, repr=False)


@dataclass(frozen=True)
class Ajustes:
    alias: dict[str, list[str]] = field(default_factory=dict)
    incluir: dict[str, str] = field(default_factory=dict)
    agregar: list[dict[str, Any]] = field(default_factory=list)
    quitar: frozenset[str] = frozenset()
    renombrar: dict[str, str] = field(default_factory=dict)
    punto: dict[str, tuple[float, float]] = field(default_factory=dict)
    genericos: frozenset[str] = frozenset()

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "Ajustes":
        """Reads the override file's JSON shape; `punto` values are `[lat, lon]`."""
        return cls(
            alias={k: list(v) for k, v in data.get("alias", {}).items()},
            incluir=dict(data.get("incluir", {})),
            agregar=list(data.get("agregar", [])),
            quitar=frozenset(data.get("quitar", [])),
            renombrar=dict(data.get("renombrar", {})),
            punto={k: (float(v[0]), float(v[1])) for k, v in data.get("punto", {}).items()},
            genericos=frozenset(fold(g) for g in data.get("genericos", [])),
        )

    def osm_ids(self) -> frozenset[str]:
        """Every OSM id the overrides name."""
        return frozenset([*self.alias, *self.incluir, *self.quitar, *self.renombrar, *self.punto])


def load_ajustes(path: Path = AJUSTES_PATH) -> Ajustes:
    """Loads the hand-kept override file."""
    return Ajustes.from_dict(json.loads(path.read_text(encoding="utf-8")))


def fold(text: str) -> str:
    """Lowercases, drops Spanish accents and collapses spaces, as the app's `_fold`."""
    return " ".join(text.lower().translate(ACCENTS).split())


def classify(tags: dict[str, str]) -> str | None:
    """The `tipo` of the first category row the tags match, or None."""
    for key, value, tipo in CATEGORIES:
        if tags.get(key) == value:
            return tipo
    return None


def is_prominent(tipo: str, tags: dict[str, str], area: float) -> bool:
    """Whether a noisy category clears its area or `wikidata` bar."""
    if "wikidata" in tags:
        return True
    if tipo in WIKIDATA_ONLY:
        return False
    return area >= MIN_AREA.get(tipo, 0.0)


def clean_name(name: str, genericos: Iterable[str]) -> str | None:
    """The name with spaces collapsed, or None when it is too short, letterless or generic."""
    nombre = " ".join(name.split())
    if len(nombre) < 4 or not any(c.isalpha() for c in nombre):
        return None
    if fold(nombre) in genericos:
        return None
    return nombre


def ring_centroid(ring: Sequence[tuple[float, float]]) -> tuple[float, float, float] | None:
    """Area in m² and centroid `(area, lat, lon)` of a closed `(lon, lat)` ring."""
    if len(ring) < 4:
        return None
    kx = 111_320.0 * math.cos(math.radians(ring[0][1]))
    ky = 110_540.0
    a = cx = cy = 0.0
    for (x1, y1), (x2, y2) in zip(ring, ring[1:], strict=False):
        px1, py1, px2, py2 = x1 * kx, y1 * ky, x2 * kx, y2 * ky
        c = px1 * py2 - px2 * py1
        a += c
        cx += (px1 + px2) * c
        cy += (py1 + py2) * c
    if abs(a) < 1e-6:
        return None
    return abs(a) / 2, cy / (3 * a) / ky, cx / (3 * a) / kx


def radio_for(area: float) -> int | None:
    """√(area/π) rounded to 50 m, or None under 250 m."""
    radio = int(round(math.sqrt(area / math.pi) / 50)) * 50
    return radio if radio >= MIN_RADIO else None


def assemble_rings(ways: Iterable[Sequence[int]]) -> list[list[int]]:
    """Joins way node-id lists end to end into closed rings; open leftovers are dropped."""
    pending = [list(w) for w in ways if len(w) >= 2]
    rings = []
    while pending:
        ring = pending.pop()
        while ring[0] != ring[-1]:
            for i, w in enumerate(pending):
                if w[0] == ring[-1]:
                    ring.extend(w[1:])
                elif w[-1] == ring[-1]:
                    ring.extend(reversed(w[:-1]))
                else:
                    continue
                pending.pop(i)
                break
            else:
                break
        if ring[0] == ring[-1] and len(ring) >= 4:
            rings.append(ring)
    return rings


def point_in_ring(lat: float, lon: float, ring: Ring) -> bool:
    """Ray-casting test of a point against a `(lon, lat)` ring."""
    inside = False
    for (x1, y1), (x2, y2) in zip(ring, ring[1:], strict=False):
        if (y1 > lat) != (y2 > lat) and lon < x1 + (lat - y1) * (x2 - x1) / (y2 - y1):
            inside = not inside
    return inside


def haversine(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Great-circle metres between two points."""
    p1, p2 = math.radians(lat1), math.radians(lat2)
    h = (
        math.sin((p2 - p1) / 2) ** 2
        + math.cos(p1) * math.cos(p2) * math.sin(math.radians(lon2 - lon1) / 2) ** 2
    )
    return 2 * 6_371_000 * math.asin(math.sqrt(h))


def drop_inside_campus(sitios: list[Sitio]) -> list[Sitio]:
    """Drops a faculty-like sitio whose point lies inside a larger campus, hospital or mall."""
    campuses = [s for s in sitios if s.tipo in CAMPUS_OUTSIDE and s.ring]
    boxes = {
        s.id: (
            min(p[1] for p in s.ring),
            max(p[1] for p in s.ring),
            min(p[0] for p in s.ring),
            max(p[0] for p in s.ring),
        )
        for s in campuses
    }

    def inside(s: Sitio) -> bool:
        for c in campuses:
            south, north, west, east = boxes[c.id]
            if (
                c.id != s.id
                and c.area > s.area
                and south <= s.lat <= north
                and west <= s.lon <= east
                and point_in_ring(s.lat, s.lon, c.ring)
            ):
                return True
        return False

    return [s for s in sitios if s.tipo not in CAMPUS_INSIDE or not inside(s)]


def merge_same_name(sitios: list[Sitio]) -> list[Sitio]:
    """Folds sitios sharing a folded name within 300 m (1,500 m between barrios) into one."""
    groups: dict[str, list[Sitio]] = defaultdict(list)
    for s in sitios:
        groups[fold(s.nombre)].append(s)
    kept = []
    for group in groups.values():
        rest = sorted(group, key=lambda s: (-s.area, _id_key(s.id)))
        while rest:
            winner, rest = rest[0], rest[1:]
            twins, others = [], []
            for s in rest:
                limit = (
                    TWIN_METERS_BARRIO
                    if winner.tipo == "barrio" and s.tipo == "barrio"
                    else TWIN_METERS
                )
                near = haversine(winner.lat, winner.lon, s.lat, s.lon) <= limit
                (twins if near else others).append(s)
            alias = _unique_aliases(winner.nombre, [winner.alias, *(t.alias for t in twins)])
            kept.append(replace(winner, alias=alias))
            rest = others
    return kept


def drop_unreachable(
    sitios: list[Sitio], stops: Iterable[tuple[float, float]], meters: float = REACH_METERS
) -> list[Sitio]:
    """Keeps the sitios with a stop `(lat, lon)` within `meters`."""
    cell = 0.02
    grid: dict[tuple[int, int], list[tuple[float, float]]] = defaultdict(list)
    for lat, lon in stops:
        grid[(math.floor(lat / cell), math.floor(lon / cell))].append((lat, lon))

    def reachable(s: Sitio) -> bool:
        ci, cj = math.floor(s.lat / cell), math.floor(s.lon / cell)
        return any(
            haversine(s.lat, s.lon, lat, lon) <= meters
            for di in (-1, 0, 1)
            for dj in (-1, 0, 1)
            for lat, lon in grid.get((ci + di, cj + dj), ())
        )

    return [s for s in sitios if reachable(s)]


def missing_override_ids(ajustes: Ajustes, raws: Iterable[RawPlace]) -> list[str]:
    """Override ids the extract no longer has, sorted."""
    present = {r.id for r in raws}
    return sorted(ajustes.osm_ids() - present)


def build(
    raws: Iterable[RawPlace], ajustes: Ajustes, stops: Iterable[tuple[float, float]]
) -> tuple[list[Sitio], Counter[str]]:
    """Applies rules 1A and 1B to the extract; returns the sitios sorted by id and drop counts."""
    counts: Counter[str] = Counter()
    sitios = []
    for raw in raws:
        if raw.id in ajustes.quitar:
            counts["quitar"] += 1
            continue
        tipo = ajustes.incluir.get(raw.id)
        if tipo is None:
            tipo = classify(raw.tags)
            if tipo is None:
                counts["categoria"] += 1
                continue
            if not is_prominent(tipo, raw.tags, raw.area):
                counts["prominencia"] += 1
                continue
        name = ajustes.renombrar.get(raw.id, raw.tags.get("name", ""))
        nombre = clean_name(name, ajustes.genericos)
        if nombre is None:
            counts["nombre"] += 1
            continue
        alias = _unique_aliases(nombre, [_tag_aliases(raw.tags), ajustes.alias.get(raw.id, [])])
        sitios.append(
            Sitio(
                raw.id,
                nombre,
                tipo,
                raw.lat,
                raw.lon,
                radio_for(raw.area),
                alias,
                raw.area,
                raw.ring,
            )
        )

    n = len(sitios)
    sitios = drop_inside_campus(sitios)
    counts["campus"] += n - len(sitios)
    n = len(sitios)
    sitios = merge_same_name(sitios)
    counts["mismo_nombre"] += n - len(sitios)

    for entry in ajustes.agregar:
        sitios.append(
            Sitio(
                entry["id"],
                entry["nombre"],
                entry["tipo"],
                float(entry["lat"]),
                float(entry["lon"]),
                alias=tuple(entry.get("alias", ())),
            )
        )
    sitios = [
        replace(s, lat=ajustes.punto[s.id][0], lon=ajustes.punto[s.id][1])
        if s.id in ajustes.punto
        else s
        for s in sitios
    ]
    n = len(sitios)
    sitios = drop_unreachable(sitios, stops)
    counts["alcance"] += n - len(sitios)
    sitios = [replace(s, lat=round(s.lat, 6), lon=round(s.lon, 6)) for s in sitios]
    return sorted(sitios, key=lambda s: s.id), counts


def extract(
    path: Path | str, bbox: tuple[float, float, float, float], extra_ids: Iterable[str]
) -> list[RawPlace]:
    """Reads named places from an OSM file, loading only the nodes the matching areas need.

    Named nodes and relations, then named ways, then relation member ways, then member nodes;
    the last two in id batches so each `IdFilter` stays small.

    `bbox` is `(west, south, east, north)`; `extra_ids` are OSM ids kept whatever their tags.
    """
    extra = frozenset(extra_ids)
    west, south, east, north = bbox
    places: list[RawPlace] = []
    relations: dict[int, tuple[dict[str, str], list[int]]] = {}

    def wanted(prefix: str, osm_id: int, tags: Any) -> bool:
        return f"osm-{prefix}{osm_id}" in extra or classify(tags) is not None

    def in_box(lat: float, lon: float) -> bool:
        return south <= lat <= north and west <= lon <= east

    for o in _named(path, osmium.osm.NODE | osmium.osm.RELATION):
        if o.is_node():
            if wanted("n", o.id, o.tags) and o.location.valid():
                lat, lon = o.location.lat, o.location.lon
                if in_box(lat, lon):
                    places.append(RawPlace(f"osm-n{o.id}", _kept(o.tags), lat, lon))
        elif o.tags.get("type") in ("multipolygon", "boundary") and wanted("r", o.id, o.tags):
            outer = [m.ref for m in o.members if m.type == "w" and m.role in ("outer", "")]
            if outer:
                relations[o.id] = (_kept(o.tags), outer)

    way_refs: dict[int, array] = {}
    closed_ways: dict[int, dict[str, str]] = {}
    for o in _named(path, osmium.osm.WAY):
        if len(o.nodes) >= 4 and o.nodes[0].ref == o.nodes[-1].ref and wanted("w", o.id, o.tags):
            closed_ways[o.id] = _kept(o.tags)
            way_refs[o.id] = array("q", (n.ref for n in o.nodes))

    members = {ref for _, outer in relations.values() for ref in outer} - way_refs.keys()
    for o in _by_id(path, osmium.osm.WAY, members):
        way_refs[o.id] = array("q", (n.ref for n in o.nodes))
    del members

    needed = {ref for refs in way_refs.values() for ref in refs}
    locations: dict[int, tuple[float, float]] = {}
    for o in _by_id(path, osmium.osm.NODE, needed):
        if o.location.valid():
            locations[o.id] = (o.location.lon, o.location.lat)
    del needed

    def coords(refs: Sequence[int]) -> Ring | None:
        try:
            return tuple(locations[r] for r in refs)
        except KeyError:
            return None

    def add_area(osm_id: str, tags: dict[str, str], rings: list[Ring]) -> None:
        best = None
        for ring in rings:
            g = ring_centroid(ring)
            if g and (best is None or g[0] > best[0][0]):
                best = (g, ring)
        if best is None:
            return
        (area, lat, lon), ring = best
        if in_box(lat, lon):
            places.append(RawPlace(osm_id, tags, lat, lon, area, ring))

    for way_id, tags in closed_ways.items():
        ring = coords(way_refs[way_id])
        add_area(f"osm-w{way_id}", tags, [ring] if ring else [])
    for rel_id, (tags, outer) in relations.items():
        parts = [way_refs[w] for w in outer if w in way_refs]
        rings = [r for r in (coords(ids) for ids in assemble_rings(parts)) if r]
        add_area(f"osm-r{rel_id}", tags, rings)
    return places


def id_batches(ids: Iterable[int], max_chunks: int = MAX_ID_CHUNKS) -> Iterator[list[int]]:
    """Sorted ids split so each batch spans at most `max_chunks` `IdFilter` bitmap chunks.

    pyosmium's `IdFilter` allocates 1 MB per 2^23-id range it touches, so one filter over
    ids spread across Colombia's node-id space costs about 1.5 GB.
    """
    batch: list[int] = []
    chunks = 0
    last = None
    for i in sorted(set(ids)):
        chunk = i >> ID_CHUNK_BITS
        if chunk != last:
            if chunks == max_chunks:
                yield batch
                batch, chunks = [], 0
            chunks += 1
            last = chunk
        batch.append(i)
    if batch:
        yield batch


def _by_id(path: Path | str, entities: Any, ids: Iterable[int]) -> Iterator[Any]:
    for batch in id_batches(ids):
        yield from osmium.FileProcessor(str(path), entities).with_filter(
            osmium.filter.IdFilter(batch)
        )


def _named(path: Path | str, entities: Any) -> osmium.FileProcessor:
    return osmium.FileProcessor(str(path), entities).with_filter(osmium.filter.KeyFilter("name"))


def _kept(tags: Any) -> dict[str, str]:
    return {t.k: t.v for t in tags if t.k in KEPT_TAGS}


def _tag_aliases(tags: dict[str, str]) -> list[str]:
    return [part for key in ("alt_name", "short_name") for part in tags.get(key, "").split(";")]


def _unique_aliases(nombre: str, groups: Iterable[Iterable[str]]) -> tuple[str, ...]:
    seen = {fold(nombre)}
    out = []
    for group in groups:
        for alias in group:
            clean = " ".join(alias.split())
            key = fold(clean)
            if clean and key not in seen:
                seen.add(key)
                out.append(clean)
    return tuple(out)


def _id_key(sitio_id: str) -> tuple[str, int]:
    prefix, _, number = sitio_id.rpartition("-")
    kind, digits = number[:1], number[1:]
    return (prefix + kind, int(digits)) if digits.isdigit() else (sitio_id, 0)


class LugaresStore(SnapshotStore, Protocol):
    def stop_points(self) -> list[tuple[float, float]]: ...
    def place_names(self) -> list[str]: ...


def download(client: httpx.Client, url: str, dest: Path) -> None:
    """Streams `url` to `dest` without holding the file in memory."""
    with client.stream("GET", url, headers=HEADERS, follow_redirects=True) as r:
        r.raise_for_status()
        with dest.open("wb") as f:
            for chunk in r.iter_bytes(1 << 20):
                f.write(chunk)


def check_new_names(previous: Iterable[str], current: Iterable[str], aceptar: bool) -> None:
    """Raises when more than 15% of the folded names are not in the previous run's rows.

    The first run (no previous rows) and `aceptar` skip the check.
    """
    known = {fold(n) for n in previous}
    names = [fold(n) for n in current]
    if aceptar or not known or not names:
        return
    share = sum(n not in known for n in names) / len(names)
    if share > MAX_NEW_NAMES:
        raise LayerError(
            f"{share:.0%} of the names are new since the last run (limit"
            f" {MAX_NEW_NAMES:.0%}); keeping the old ones. Run with --aceptar-cambios"
            " when the change is deliberate"
        )


def row(s: Sitio) -> dict[str, Any]:
    """The `lugares` table row of a sitio."""
    return {
        "codigo": s.id,
        "nombre": s.nombre,
        "tipo": s.tipo,
        "latitud": s.lat,
        "longitud": s.lon,
        "radio": s.radio,
        "alias": list(s.alias),
    }


def import_lugares(
    store: LugaresStore,
    client: httpx.Client,
    url: str = GEOFABRIK_URL,
    ajustes: Ajustes | None = None,
    aceptar_cambios: bool = False,
) -> int | None:
    """Downloads the extract to a temporary file, builds the sitios and replaces `lugares`.

    Any error, or a guard of `import_snapshot` or `check_new_names`, records a failed run and
    keeps the old rows. Returns the row count, or None on failure.
    """
    suffix = "".join(PurePosixPath(urlparse(url).path).suffixes)

    def fetch() -> list[dict[str, Any]]:
        rules = ajustes if ajustes is not None else load_ajustes()
        fd, name = tempfile.mkstemp(suffix=suffix)
        os.close(fd)
        path = Path(name)
        try:
            download(client, url, path)
            raws = extract(path, BBOX, rules.osm_ids())
        finally:
            path.unlink(missing_ok=True)
        sitios, counts = build(raws, rules, store.stop_points())
        dropped = ", ".join(f"{k}={counts[k]}" for k in DROPS)
        missing = missing_override_ids(rules, raws)
        print(
            f"lugares: {len(sitios)} sitios; dropped {dropped}"
            + (f"; overrides missing from the extract: {', '.join(missing)}" if missing else "")
        )
        check_new_names(store.place_names(), [s.nombre for s in sitios], aceptar_cambios)
        return [row(s) for s in sitios]

    return import_snapshot(SOURCE_ID, TABLE, store, fetch, columns=LUGARES_COLUMNS)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        prog="python -m imports.lugares",
        description="Rebuild the lugares table from the Geofabrik Colombia extract.",
    )
    ap.add_argument(
        "--aceptar-cambios",
        action="store_true",
        help="write the result even when more than 15%% of the names are new",
    )
    args = ap.parse_args(argv)
    with (
        httpx.Client(timeout=httpx.Timeout(30, read=300)) as client,
        psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as conn,
    ):
        n = import_lugares(
            PgStore(conn), client, GEOFABRIK_URL, aceptar_cambios=args.aceptar_cambios
        )
    print(f"{SOURCE_ID}: {'failed' if n is None else f'{n} rows'}")
    return 1 if n is None else 0


if __name__ == "__main__":
    from imports.lugares import main as imported_main

    sys.exit(imported_main())
