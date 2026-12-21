import json
import math
from pathlib import Path

import httpx
import pytest
from test_layers import FakeStore, fake_arcgis, no_sleep, respond

from imports import relay
from imports.ciclorrutas import (
    CICLORRUTAS,
    LINE_COLUMNS,
    fetch_lines,
    import_lines,
    simplify,
)
from imports.layers import LayerError

FIXTURE = json.loads(
    (Path(__file__).parent / "fixtures" / "red_biciusuarios.json").read_text(encoding="utf-8")
)
FEATURES = FIXTURE["features"]


def lane(code, paths, object_id=None):
    return {
        "attributes": {"RBICODIGO": code, "OBJECTID": object_id or code},
        "geometry": {"paths": paths},
    }


def meters(a, b):
    kx = 111_320.0 * math.cos(math.radians(a[1]))
    return math.hypot((a[0] - b[0]) * kx, (a[1] - b[1]) * 110_540.0)


def distance_to_line(point, line):
    best = math.inf
    for a, b in zip(line, line[1:], strict=False):
        for t in (i / 200 for i in range(201)):
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            best = min(best, meters(point, p))
    return best


def stored(rows):
    return {r["codigo"]: json.loads(r["coordenadas"]) for r in rows}


def test_the_layer_is_the_idu_red_biciusuarios_service_of_catastro_bogota():
    assert CICLORRUTAS.source_id == "bogota-red-biciusuarios"
    assert CICLORRUTAS.url == (
        "https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services"
        "/Mapa_Referencia/Mapa_Referencia/MapServer/19"
    )
    assert CICLORRUTAS.table == "ciclorrutas"
    assert LINE_COLUMNS == ("codigo", "coordenadas")


def test_fetch_asks_for_wgs84_geometry_and_pages_by_offset():
    seen = []
    rows = fetch_lines(CICLORRUTAS, fake_arcgis(FEATURES, seen), page_size=2, sleep=no_sleep)
    assert len(rows) == 5
    assert [s["resultOffset"] for s in seen] == ["0", "2"]
    first = seen[0]
    assert first["path"] == httpx.URL(CICLORRUTAS.url).path + "/query"
    assert first["where"] == "1=1"
    assert first["returnGeometry"] == "true"
    assert first["outSR"] == "4326"
    assert first["outFields"] == "OBJECTID,RBICODIGO"
    assert first["orderByFields"] == "OBJECTID"
    assert first["f"] == "json"


def test_each_path_becomes_one_row_and_a_multi_path_lane_numbers_its_parts():
    rows = fetch_lines(CICLORRUTAS, fake_arcgis(FEATURES, []), sleep=no_sleep)
    assert [r["codigo"] for r in rows] == [
        "34008874",
        "34005191",
        "34000461",
        "34006243-1",
        "34006243-2",
    ]
    assert all(set(r) == set(LINE_COLUMNS) for r in rows)


def test_a_two_point_lane_is_stored_as_lon_lat_pairs_rounded_to_five_decimals():
    rows = fetch_lines(CICLORRUTAS, fake_arcgis(FEATURES[:1], []), sleep=no_sleep)
    assert stored(rows) == {"34008874": [[-74.09747, 4.68411], [-74.09745, 4.68414]]}
    assert rows[0]["coordenadas"] == "[[-74.09747,4.68411],[-74.09745,4.68414]]"


def test_a_long_lane_is_simplified_and_stays_within_about_five_metres_of_the_original():
    original = FEATURES[2]["geometry"]["paths"][0]
    rows = fetch_lines(CICLORRUTAS, fake_arcgis(FEATURES, []), sleep=no_sleep)
    line = stored(rows)["34000461"]
    assert len(original) == 100
    assert 2 <= len(line) < len(original) / 2
    assert meters(line[0], original[0]) < 1
    assert meters(line[-1], original[-1]) < 1
    assert max(distance_to_line(p, line) for p in original) <= 5.5


def test_simplify_drops_a_three_metre_bump_and_keeps_a_ten_metre_one():
    def bump(metres):
        dlat = metres / 110_540.0
        return [(-74.07, 4.60), (-74.0695, 4.60 + dlat), (-74.069, 4.60)]

    assert simplify(bump(3)) == [(-74.07, 4.60), (-74.069, 4.60)]
    assert simplify(bump(10)) == bump(10)
    assert simplify([(-74.07, 4.6), (-74.06, 4.6)]) == [(-74.07, 4.6), (-74.06, 4.6)]


def test_paths_without_usable_points_are_left_out():
    good = [[-74.07, 4.6], [-74.06, 4.61]]
    features = [
        lane(1, [good]),
        lane(2, [[[-74.07, 4.6]]]),
        lane(3, [[[-74.07, 4.6], [-74.07, 4.6]]]),
        lane(4, [[[-74.07, 4.6], [None, 4.6]]]),
        lane(5, [[[0, 0], [0.001, 0.001]]]),
        lane(6, [[[-75.5, 6.2], [-75.49, 6.21]]]),
        lane(7, [[[-74.07, "4.6"], [-74.06, 4.61]]]),
        lane(8, []),
        {"attributes": {"RBICODIGO": 9, "OBJECTID": 9}},
        lane(None, [good], object_id=10),
        lane(True, [good], object_id=11),
        lane(12, [[[-74.07, 4.6]], good]),
    ]
    rows = fetch_lines(CICLORRUTAS, fake_arcgis(features, []), sleep=no_sleep)
    assert [r["codigo"] for r in rows] == ["1", "12-2"]


def test_a_repeated_lane_code_is_a_failure():
    features = [
        lane(1, [[[-74.07, 4.6], [-74.06, 4.61]]], object_id=1),
        lane(1, [[[-74.05, 4.6], [-74.04, 4.61]]], object_id=2),
    ]
    with pytest.raises(LayerError, match="repeated lane 1"):
        fetch_lines(CICLORRUTAS, fake_arcgis(features, []), sleep=no_sleep)


def test_an_error_body_with_status_200_is_a_failure():
    client = respond({"error": {"code": 400, "message": "Invalid query parameters"}})
    with pytest.raises(LayerError, match="400.*Invalid query parameters"):
        fetch_lines(CICLORRUTAS, client, sleep=no_sleep)


def test_a_service_that_ignores_the_offset_is_caught_by_its_object_id():
    with pytest.raises(LayerError, match="repeated object"):
        fetch_lines(
            CICLORRUTAS,
            fake_arcgis(FEATURES, [], honour_offset=False),
            page_size=2,
            sleep=no_sleep,
        )


def test_import_replaces_the_lanes_table_and_records_the_run():
    store = FakeStore()
    n = import_lines(CICLORRUTAS, store, fake_arcgis(FEATURES, []), sleep=no_sleep)
    assert n == 5
    assert store.runs == [("bogota-red-biciusuarios", "ok", 5, None)]
    assert store.sources == [None]
    assert store.columns == [("codigo", "coordenadas")]
    assert store.replaced[0][0] == "ciclorrutas"
    assert len(store.replaced[0][1]) == 5


def test_a_short_pull_keeps_the_old_lanes_and_records_why():
    store = FakeStore(existing=12)
    n = import_lines(CICLORRUTAS, store, fake_arcgis(FEATURES, []), sleep=no_sleep)
    assert n is None
    assert store.replaced == []
    assert store.existing == 12
    assert store.runs[0][:3] == ("bogota-red-biciusuarios", "failed", None)
    assert "only 5 of 12" in store.runs[0][3]


def test_a_failed_download_keeps_the_old_lanes():
    store = FakeStore(existing=12)
    client = respond({"error": {"code": 500, "message": "boom"}})
    assert import_lines(CICLORRUTAS, store, client, sleep=no_sleep) is None
    assert store.replaced == []
    assert "boom" in store.runs[0][3]


def test_the_relay_records_and_replays_the_lanes(tmp_path, monkeypatch, capsys):
    pages = relay.record(CICLORRUTAS, fake_arcgis(FEATURES, []), page_size=2)
    assert sorted(pages) == ["0", "2"]
    store = FakeStore()
    assert relay.load(CICLORRUTAS, store, relay.replay_client(pages), page_size=2) == 5
    assert store.replaced[0][0] == "ciclorrutas"

    monkeypatch.setattr(relay, "live_client", lambda: fake_arcgis(FEATURES, []))
    out = tmp_path / "pages.json"
    assert relay.main(["record", "bogota-red-biciusuarios", str(out)]) == 0
    assert "bogota-red-biciusuarios: recorded 5 rows in 1 pages" in capsys.readouterr().out
