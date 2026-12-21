import json
from pathlib import Path

import pytest

from imports.lugares import (
    AJUSTES_PATH,
    BBOX,
    TIPOS,
    Ajustes,
    build,
    extract,
    fold,
    id_batches,
    load_ajustes,
    missing_override_ids,
)

FIXTURE = Path(__file__).parent / "fixtures" / "lugares.osm"
GENERICOS = ["parque", "cai", "auditorio", "coliseo", "salon comunal", "unidad medica"]
STOPS = [
    (round(4.58 + i * 0.01, 2), round(-74.10 + j * 0.01, 2)) for i in range(8) for j in range(5)
]
BASE = {"genericos": GENERICOS}


def ajustes(**over):
    return Ajustes.from_dict({**BASE, **over})


def run(**over):
    a = ajustes(**over)
    raws = extract(FIXTURE, BBOX, a.osm_ids())
    sitios, counts = build(raws, a, STOPS)
    return {s.id: s for s in sitios}, counts


@pytest.fixture(scope="module")
def plain():
    return run()


def test_category_maps_tags_to_tipo_and_skips_the_rest(plain):
    sitios, _ = plain
    assert sitios["osm-n162"].tipo == "hospital"
    assert sitios["osm-n163"].tipo == "centro_medico"
    assert sitios["osm-n120"].tipo == "museo"
    assert sitios["osm-r100"].tipo == "universidad"
    assert sitios["osm-n187"].tipo == "localidad"
    assert sitios["osm-n185"].tipo == "barrio"
    assert sitios["osm-w141"].tipo == "eventos"
    for dropped in ("osm-n160", "osm-n161", "osm-n164", "osm-n165", "osm-w200"):
        assert dropped not in sitios


def test_extract_keeps_named_objects_inside_the_box_only():
    ids = {r.id for r in extract(FIXTURE, BBOX, frozenset())}
    assert "osm-n191" not in ids
    assert "osm-n165" not in ids
    assert "osm-n190" in ids


def test_prominence_lets_parks_venues_and_churches_in_by_area_or_wikidata(plain):
    sitios, counts = plain
    assert sitios["osm-w130"].tipo == "parque"
    assert sitios["osm-n132"].tipo == "parque"
    assert "osm-w131" not in sitios
    assert "osm-w140" not in sitios
    assert "osm-w141" in sitios
    assert sitios["osm-n151"].tipo == "iglesia"
    assert "osm-n150" not in sitios
    assert counts["prominencia"] == 3


def test_name_quality_collapses_spaces_and_drops_short_letterless_and_generic_names(plain):
    sitios, counts = plain
    assert sitios["osm-n162"].nombre == "Hospital San Ignacio"
    for dropped in ("osm-n170", "osm-n171", "osm-n172", "osm-w173"):
        assert dropped not in sitios
    assert counts["nombre"] == 4


def test_point_is_the_centroid_of_the_largest_outer_ring_and_radio_rounds_to_50(plain):
    sitios, _ = plain
    uni = sitios["osm-r100"]
    assert uni.lat == pytest.approx(4.6055, abs=1e-6)
    assert uni.lon == pytest.approx(-74.0855, abs=1e-6)
    assert uni.radio == 700
    assert sitios["osm-w130"].radio is None
    assert sitios["osm-n162"].radio is None


def test_inside_campus_is_tested_against_the_polygon_not_the_radio(plain):
    sitios, counts = plain
    assert "osm-w110" not in sitios
    assert "osm-n122" not in sitios
    assert "osm-n120" in sitios
    assert "osm-n121" in sitios
    assert counts["campus"] == 2


def test_same_name_merge_keeps_the_largest_area_then_the_lowest_id(plain):
    sitios, counts = plain
    assert "osm-w181" in sitios and "osm-n180" not in sitios
    assert "osm-n182" in sitios and "osm-n183" not in sitios
    assert "osm-n184" in sitios
    assert "osm-n185" in sitios and "osm-n186" not in sitios
    assert "osm-n187" in sitios
    assert counts["mismo_nombre"] == 3


def test_reach_drops_a_sitio_with_no_stop_within_2000_m(plain):
    sitios, counts = plain
    assert "osm-n190" not in sitios
    assert counts["alcance"] == 1
    sitios_sin_paraderos, _ = build(extract(FIXTURE, BBOX, frozenset()), ajustes(), [])
    assert sitios_sin_paraderos == []


def test_aliases_come_from_alt_name_and_short_name_without_repeating_the_name(plain):
    sitios, _ = plain
    assert sitios["osm-n162"].alias == ("San Ignacio", "HUSI")
    assert sitios["osm-r100"].alias == ("Universidad G.", "UG")
    assert sitios["osm-n163"].alias == ()


def test_override_alias_adds_aliases_folded_once():
    sitios, _ = run(alias={"osm-r100": ["la grande", "ug"]})
    assert sitios["osm-r100"].alias == ("Universidad G.", "UG", "la grande")


def test_override_incluir_brings_in_an_object_outside_the_rules():
    sitios, _ = run(incluir={"osm-w200": "terminal"})
    assert sitios["osm-w200"].tipo == "terminal"
    assert sitios["osm-w200"].nombre == "Terminal Central"


def test_override_agregar_adds_a_hand_entry():
    entry = {"id": "mirador-plaza-x", "nombre": "Plaza X", "tipo": "interes"}
    entry |= {"lat": 4.6, "lon": -74.07}
    sitios, _ = run(agregar=[entry])
    plaza = sitios["mirador-plaza-x"]
    assert (plaza.nombre, plaza.tipo, plaza.lat, plaza.lon) == ("Plaza X", "interes", 4.6, -74.07)


def test_override_quitar_drops_an_object():
    sitios, counts = run(quitar=["osm-n201"])
    assert "osm-n201" not in sitios
    assert counts["quitar"] == 1


def test_override_renombrar_replaces_the_name():
    sitios, _ = run(renombrar={"osm-n202": "Teatro Nuevo"})
    assert sitios["osm-n202"].nombre == "Teatro Nuevo"


def test_override_punto_moves_the_point_and_keeps_the_radio():
    sitios, _ = run(punto={"osm-r100": [4.6012, -74.0805]})
    uni = sitios["osm-r100"]
    assert (uni.lat, uni.lon, uni.radio) == (4.6012, -74.0805, 700)


def test_override_genericos_is_the_list_of_dropped_names():
    sitios, _ = run(genericos=["parque"])
    assert "osm-n172" in sitios
    assert "osm-w173" not in sitios


def test_an_override_on_a_missing_id_is_reported_not_raised():
    a = ajustes(alias={"osm-n999999": ["nada"]}, quitar=["osm-w888"])
    raws = extract(FIXTURE, BBOX, a.osm_ids())
    build(raws, a, STOPS)
    assert missing_override_ids(a, raws) == ["osm-n999999", "osm-w888"]


def test_fold_lowercases_strips_accents_and_collapses_spaces():
    assert fold("  Clínica   Doble Ñ ") == "clinica doble n"


def test_shipped_override_file_is_well_formed():
    raw = json.loads(AJUSTES_PATH.read_text(encoding="utf-8"))
    a = load_ajustes()
    ids = a.osm_ids()
    assert ids and all(i[:5] in ("osm-n", "osm-w", "osm-r") and i[5:].isdigit() for i in ids)
    assert set(a.incluir.values()) <= TIPOS
    assert "la nacho" in a.alias["osm-r10307846"]
    for entry in raw["agregar"]:
        assert entry["id"].startswith("mirador-")
        assert entry["tipo"] in TIPOS
        assert BBOX[1] < entry["lat"] < BBOX[3] and BBOX[0] < entry["lon"] < BBOX[2]
    assert "salon comunal" in a.genericos


def test_id_batches_bound_the_id_filter_chunks_each_pass_allocates():
    ids = [7 << 23, (7 << 23) + 1, 3 << 23, 9 << 23, 5, 3 << 23]
    assert list(id_batches(ids, max_chunks=2)) == [[5, 3 << 23], [7 << 23, (7 << 23) + 1, 9 << 23]]
    assert list(id_batches([], max_chunks=2)) == []
