import httpx
import pytest

from imports import geocode
from imports.geocode import (
    SCOPES,
    Cached,
    GeocoderUnavailable,
    Nominatim,
    Sede,
    clave,
    run,
    run_colombia,
    scope_for,
)

BOGOTA = SCOPES["bogota"]


class FakeStore:
    def __init__(self, sedes, cache=None):
        self.rows = {s.socrata_id: s for s in sedes}
        self.cache = dict(cache or {})
        self.coords = {s.socrata_id: (s.latitud, s.clave) for s in sedes}

    def sedes(self, scope):
        return [Sede(i, s.direccion, *self.coords[i]) for i, s in self.rows.items()]

    def cached(self, keys):
        return {k: v for k, v in self.cache.items() if k in keys}

    def save(self, key, found):
        self.cache[key] = Cached(*found) if found else Cached(None, None)

    def set_coordinates(self, ids, lat, lon, key):
        for i in ids:
            self.coords[i] = ((lat, lon), key)

    def clear_coordinates(self, ids):
        for i in ids:
            self.coords[i] = (None, None)

    def clear_orphans(self, scope):
        pass


class FakeGeocoder:
    def __init__(self, answers=None, fail_on=None):
        self.answers = answers or {}
        self.fail_on = fail_on
        self.asked = []

    def buscar(self, direccion, scope):
        self.asked.append(direccion)
        if direccion == self.fail_on:
            raise GeocoderUnavailable("503")
        return self.answers.get(direccion)


def sede(i, direccion, latitud=None, clave=None):
    return Sede(f"row-{i}", direccion, latitud, clave)


def test_an_address_is_asked_once_and_both_sites_there_get_the_pin():
    store = FakeStore([sede(1, "CL 45 # 12-30"), sede(2, "Calle 45 No. 12-30 Piso 2")])
    geocoder = FakeGeocoder({"Calle 45 12-30": (4.63, -74.07)})
    summary = run(store, geocoder, BOGOTA)
    assert geocoder.asked == ["Calle 45 12-30"]
    assert summary.geocodificadas == 1
    assert store.coords["row-1"][0] == (4.63, -74.07)
    assert store.coords["row-2"][0] == (4.63, -74.07)


def test_a_second_run_asks_nobody_because_found_addresses_are_cached():
    store = FakeStore([sede(1, "CL 45 # 12-30")])
    run(store, FakeGeocoder({"Calle 45 12-30": (4.63, -74.07)}), BOGOTA)
    again = FakeGeocoder()
    summary = run(store, again, BOGOTA)
    assert again.asked == []
    assert summary.desde_cache == 1


def test_an_address_with_no_result_is_stored_and_never_asked_again():
    store = FakeStore([sede(1, "CL 45 # 12-30")])
    first = FakeGeocoder()
    summary = run(store, first, BOGOTA)
    assert summary.sin_resultado == 1
    assert store.cache["BOGOTA|CALLE 45 12-30"] == Cached(None, None)
    second = FakeGeocoder()
    run(store, second, BOGOTA)
    assert first.asked == ["Calle 45 12-30"]
    assert second.asked == []
    assert store.coords["row-1"] == (None, None)


def test_a_new_site_in_a_later_import_is_the_only_one_asked():
    store = FakeStore([sede(1, "CL 45 # 12-30")])
    run(store, FakeGeocoder({"Calle 45 12-30": (4.63, -74.07)}), BOGOTA)
    store.rows["row-2"] = sede(2, "KR 7 # 32-16")
    store.coords["row-2"] = (None, None)
    geocoder = FakeGeocoder({"Carrera 7 32-16": (4.62, -74.06)})
    run(store, geocoder, BOGOTA)
    assert geocoder.asked == ["Carrera 7 32-16"]


def test_the_limit_caps_new_requests_and_reports_what_is_left():
    store = FakeStore([sede(i, f"CL {i} # 1-1") for i in range(1, 6)])
    geocoder = FakeGeocoder()
    summary = run(store, geocoder, BOGOTA, limit=2)
    assert len(geocoder.asked) == 2
    assert summary.pendientes == 3


def test_an_unavailable_geocoder_stops_the_run_and_stores_nothing_for_that_address():
    store = FakeStore([sede(1, "CL 1 # 1-1"), sede(2, "CL 2 # 2-2"), sede(3, "CL 3 # 3-3")])
    geocoder = FakeGeocoder({"Calle 1 1-1": (4.6, -74.1)}, fail_on="Calle 2 2-2")
    summary = run(store, geocoder, BOGOTA)
    assert summary.interrumpida
    assert geocoder.asked == ["Calle 1 1-1", "Calle 2 2-2"]
    assert set(store.cache) == {"BOGOTA|CALLE 1 1-1"}


def test_a_changed_address_loses_its_old_pin_and_is_asked_again():
    store = FakeStore([sede(1, "CL 9 # 9-9", (4.6, -74.1), "BOGOTA|CALLE 45 12-30")])
    geocoder = FakeGeocoder({"Calle 9 9-9": (4.7, -74.0)})
    run(store, geocoder, BOGOTA)
    assert geocoder.asked == ["Calle 9 9-9"]
    assert store.coords["row-1"] == ((4.7, -74.0), "BOGOTA|CALLE 9 9-9")


def test_an_address_that_can_no_longer_be_read_loses_its_pin():
    store = FakeStore([sede(1, "VEREDA LA PALMA", (4.6, -74.1), "BOGOTA|CALLE 45 12-30")])
    run(store, FakeGeocoder(), BOGOTA)
    assert store.coords["row-1"] == (None, None)


def client(seen, hits=None, status=200):
    def handler(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        return httpx.Response(status, json=hits or [])

    return httpx.Client(transport=httpx.MockTransport(handler))


def hit(lat, lon, category="building", type_="hospital"):
    return {"lat": str(lat), "lon": str(lon), "category": category, "type": type_}


def test_nominatim_is_asked_for_colombia_inside_bogota_with_a_user_agent_naming_the_contact():
    seen = []
    geo = Nominatim(client(seen, [hit(4.63, -74.07)]), "ayuda@ejemplo.co", lambda s: None)
    assert geo.buscar("Calle 45 12-30", BOGOTA) == (4.63, -74.07)
    request = seen[0]
    assert request.url.host == "nominatim.openstreetmap.org"
    assert request.headers["user-agent"] == "Mirador (Cerkya) ayuda@ejemplo.co"
    q = request.url.params
    assert q["q"] == "Calle 45 12-30, Bogotá, Colombia"
    assert q["countrycodes"] == "co"
    assert q["bounded"] == "1"
    assert q["viewbox"] == "-74.3,4.85,-73.98,4.45"
    assert q["format"] == "jsonv2"


def test_nominatim_requests_are_at_least_a_second_apart():
    now = [100.0]
    pauses = []

    def sleep(seconds):
        pauses.append(seconds)
        now[0] += seconds

    geo = Nominatim(client([], []), "a@b.co", sleep, lambda: now[0])
    for _ in range(3):
        geo.buscar("Calle 45 12-30", BOGOTA)
    assert len(pauses) == 2
    assert all(p >= 1.0 for p in pauses)


@pytest.mark.parametrize(
    "answer",
    [
        hit(4.60, -74.08, "highway", "residential"),
        hit(6.25, -75.56),
        hit(4.60, -73.50),
    ],
)
def test_nominatim_ignores_a_street_centre_or_a_place_outside_bogota(answer):
    geo = Nominatim(client([], [answer]), "a@b.co", lambda s: None)
    assert geo.buscar("Calle 45 12-30", BOGOTA) is None


def test_nominatim_failures_are_reported_as_unavailable_not_as_no_result():
    geo = Nominatim(client([], status=429), "a@b.co", lambda s: None)
    with pytest.raises(GeocoderUnavailable):
        geo.buscar("Calle 45 12-30", BOGOTA)


def test_the_command_refuses_to_run_without_the_contact_email(monkeypatch, capsys):
    monkeypatch.delenv("DEVELOPER_CONTACT_EMAIL", raising=False)
    assert geocode.main([]) == 2
    assert "DEVELOPER_CONTACT_EMAIL" in capsys.readouterr().err


def test_running_as_a_module_uses_the_imported_classes(monkeypatch):
    import runpy

    import imports.geocode as geocode

    calls = []
    monkeypatch.setattr(geocode, "main", lambda argv=None: calls.append(argv) or 0)
    monkeypatch.setattr("sys.argv", ["python -m imports.geocode"])
    try:
        runpy.run_module("imports.geocode", run_name="__main__")
    except SystemExit as e:
        assert e.code == 0
    assert calls == [None]


def test_bogota_keeps_its_box_and_cache_keys_when_named_by_its_divipola_code():
    assert scope_for("11001") is BOGOTA
    assert BOGOTA.codigo == "11001"
    assert clave(BOGOTA, "Calle 45 12-30") == "BOGOTA|CALLE 45 12-30"


def test_a_municipality_is_searched_around_its_dane_seat_with_its_department():
    medellin = scope_for("05001")
    assert medellin.codigo == "05001"
    assert medellin.ciudad == "Medellín, Antioquia"
    assert medellin.contains(6.21, -75.57)
    assert not medellin.contains(4.63, -74.07)
    assert clave(medellin, "Calle 10 5-20") == "05001|CALLE 10 5-20"


def test_an_unknown_municipality_code_is_refused():
    with pytest.raises(KeyError):
        scope_for("99999")


def test_nominatim_names_the_municipality_and_department_outside_bogota():
    seen = []
    geo = Nominatim(client(seen, [hit(6.21, -75.57)]), "a@b.co", lambda s: None)
    assert geo.buscar("Calle 10 5-20", scope_for("05001")) == (6.21, -75.57)
    assert seen[0].url.params["q"] == "Calle 10 5-20, Medellín, Antioquia, Colombia"


class CountryStore(FakeStore):
    def __init__(self, by_town):
        super().__init__([s for sedes in by_town.values() for s in sedes])
        self.by_town = by_town
        self.asked_towns = []

    def municipios(self):
        return list(self.by_town)

    def sedes(self, scope):
        self.asked_towns.append(scope.codigo)
        ids = {s.socrata_id for s in self.by_town[scope.codigo]}
        return [s for s in super().sedes(scope) if s.socrata_id in ids]


def test_colombia_goes_town_by_town_in_the_stores_order_and_shares_the_limit():
    store = CountryStore(
        {
            "05001": [sede(1, "Calle 10 5-20"), sede(2, "Calle 11 5-20")],
            "76001": [sede(3, "Calle 12 5-20")],
            "11001": [sede(4, "Calle 13 5-20")],
        }
    )
    geocoder = FakeGeocoder({"Calle 10 5-20": (6.21, -75.57)})
    summary = run_colombia(store, geocoder, limit=3)
    assert store.asked_towns == ["05001", "76001", "11001"]
    assert geocoder.asked == ["Calle 10 5-20", "Calle 11 5-20", "Calle 12 5-20"]
    assert summary.geocodificadas == 1
    assert summary.sin_resultado == 2
    assert summary.pendientes == 1
    assert "05001|CALLE 10 5-20" in store.cache


def test_colombia_stops_at_the_first_nominatim_outage():
    store = CountryStore({"05001": [sede(1, "Calle 10 5-20")], "76001": [sede(2, "Calle 12 5-20")]})
    summary = run_colombia(store, FakeGeocoder(fail_on="Calle 10 5-20"))
    assert store.asked_towns == ["05001"]
    assert summary.interrumpida
