import os
import time

import psycopg
import pytest

from imports.datasets import DATASETS
from imports.runner import Checkpoint
from imports.store import PgStore

pytestmark = pytest.mark.skipif(
    os.environ.get("MIRADOR_DB_TESTS") != "1", reason="needs the local Postgres (pnpm check)"
)

DS = DATASETS["secop-ii-jbjy-vk9h"]


def raw(i, objeto, updated="2026-11-27T10:00:00.000Z"):
    return {
        ":id": f"row-{i}",
        ":updated_at": updated,
        "id_contrato": f"C{i}",
        "tipodocproveedor": "Cédula de Ciudadanía",
        "documento_proveedor": "1020304050",
        "proveedor_adjudicado": "ANA RUIZ",
        "objeto_del_contrato": objeto,
    }


def test_every_dataset_table_accepts_its_transformed_rows(conn):
    store = PgStore(conn)
    for ds in DATASETS.values():
        store.upsert(ds, [ds.transform({":id": "x", ":updated_at": "2026-11-27T10:00:00.000Z"})])
        assert conn.execute(f"select count(*) from {ds.table}").fetchone() == (1,)


def test_upsert_replaces_a_row_and_never_stores_the_persons_number(conn):
    store = PgStore(conn)
    store.upsert(DS, [DS.transform(raw(1, "APOYO C.C. 1020304050"))])
    store.upsert(DS, [DS.transform(raw(1, "APOYO ACTUALIZADO C.C. 1020304050"))])
    rows = conn.execute(
        "select objeto_del_contrato, documento_proveedor, proveedor_adjudicado"
        " from secop_contratos where socrata_id = 'row-1'"
    ).fetchall()
    assert rows == [("APOYO ACTUALIZADO C.C. [cédula]", None, "ANA RUIZ")]
    dump = conn.execute("select secop_contratos::text from secop_contratos").fetchall()
    assert not any("1020304050" in r[0] for r in dump)


def test_watermark_round_trip_and_runs(conn):
    store = PgStore(conn)
    assert store.get_watermark(DS.source_id) is None
    store.set_watermark(DS.source_id, "2026-11-27T10:00:00.000Z")
    store.set_watermark(DS.source_id, "2026-11-28T10:00:00.000Z")
    assert store.get_watermark(DS.source_id) == "2026-11-28T10:00:00.000Z"


def test_a_run_records_when_it_started_and_when_it_finished(conn):
    store = PgStore(conn)
    conn.execute("delete from import_runs")
    run_id = store.start_run(DS.source_id)
    assert conn.execute(
        "select status, finished_at from import_runs where id = %s", (run_id,)
    ).fetchone() == ("running", None)
    conn.execute("select pg_sleep(0.05)")
    store.finish_run(run_id, "ok", rows=2)
    row = conn.execute(
        "select source_id, status, row_count, finished_at > started_at from import_runs"
        " where id = %s",
        (run_id,),
    ).fetchone()
    assert row == ("secop-ii-jbjy-vk9h", "ok", 2, True)


def test_starting_a_run_marks_an_older_unfinished_run_of_that_source_as_interrupted(conn):
    store = PgStore(conn)
    conn.execute("delete from import_runs")
    killed = store.start_run(DS.source_id)
    other = store.start_run("rues-c82u-588k")
    store.start_run(DS.source_id)
    rows = dict(
        conn.execute("select id, status || ':' || coalesce(error, '') from import_runs").fetchall()
    )
    assert rows[killed] == "failed:interrupted before it finished"
    assert rows[other] == "running:"


def test_checkpoint_round_trip(conn):
    store = PgStore(conn)
    assert store.get_checkpoint(DS.source_id) is None
    store.set_checkpoint(DS.source_id, Checkpoint(since=None, after="row-1", newest=None))
    store.set_checkpoint(
        DS.source_id, Checkpoint(since="2026-11-01", after="row-9", newest="2026-11-28")
    )
    assert store.get_checkpoint(DS.source_id) == Checkpoint(
        since="2026-11-01", after="row-9", newest="2026-11-28"
    )
    store.clear_checkpoint(DS.source_id)
    assert store.get_checkpoint(DS.source_id) is None


def test_a_reps_professional_is_stored_by_name_without_number_contact_or_address(conn):
    reps = DATASETS["reps-c36g-9fc2"]
    PgStore(conn).upsert(
        reps,
        [
            reps.transform(
                {
                    ":id": "row-reps-1",
                    ":updated_at": "2026-04-17T19:56:17.901Z",
                    "codigohabilitacionsede": "910010001701",
                    "nombreprestador": "ANA MARIA RUIZ",
                    "nombresede": "ANA MARIA RUIZ",
                    "tipoid": "CC",
                    "numeroidentificacion": "52123456",
                    "direcci_nsede": "CALLE 5 # 4-20",
                    "email_sede": "ana@correo.com",
                    "t_lefonosede": "3001234567",
                    "claseprestador": "Profesional Independiente",
                }
            )
        ],
    )
    dump = conn.execute(
        "select reps_sedes::text from reps_sedes where socrata_id = 'row-reps-1'"
    ).fetchone()[0]
    assert "ANA MARIA RUIZ" in dump
    for secret in ("52123456", "ana@correo.com", "3001234567", "CALLE 5"):
        assert secret not in dump


def reps_company(**kw):
    reps = DATASETS["reps-c36g-9fc2"]
    return reps.transform(
        {
            ":id": "row-reps-co",
            ":updated_at": "2026-04-17T19:56:17.901Z",
            "codigohabilitacionsede": "110010000101",
            "nombreprestador": "CLINICA DEL COUNTRY",
            "nombresede": "CLINICA DEL COUNTRY",
            "tipoid": "NI",
            "numeroidentificacion": "860000000",
            "direcci_nsede": "CL 45 # 12-30",
            "t_lefonosede": "3203016139",
            "municipiosede": "11001",
            "municipiosededesc": "BOGOTÁ",
            "claseprestador": "Instituciones Prestadoras de Servicios de Salud - IPS",
            **kw,
        }
    )


def test_a_reps_company_keeps_its_site_phone_and_a_reimport_keeps_its_pin(conn):
    from imports.geocode import SCOPES, Sede
    from imports.store import PgGeoStore

    reps = DATASETS["reps-c36g-9fc2"]
    store, geo = PgStore(conn), PgGeoStore(conn)
    conn.execute("delete from reps_sedes")
    store.upsert(reps, [reps_company()])
    assert conn.execute("select t_lefonosede from reps_sedes").fetchone() == ("3203016139",)
    geo.set_coordinates(["row-reps-co"], 4.63, -74.07, "BOGOTA|CALLE 45 12-30")
    store.upsert(reps, [reps_company(t_lefonosede="6016911477")])
    row = conn.execute("select t_lefonosede, latitud, longitud from reps_sedes").fetchone()
    assert row == ("6016911477", 4.63, -74.07)
    assert geo.sedes(SCOPES["bogota"]) == [
        Sede("row-reps-co", "CL 45 # 12-30", 4.63, "BOGOTA|CALLE 45 12-30")
    ]


def test_geocodes_are_cached_by_address_with_failures_and_orphan_pins_are_cleared(conn):
    from imports.geocode import SCOPES, Cached
    from imports.store import PgGeoStore

    reps = DATASETS["reps-c36g-9fc2"]
    geo = PgGeoStore(conn)
    conn.execute("delete from reps_sedes")
    conn.execute("delete from reps_geocodificaciones")
    geo.save("BOGOTA|CALLE 1 1-1", (4.6, -74.1))
    geo.save("BOGOTA|CALLE 2 2-2", None)
    assert geo.cached(["BOGOTA|CALLE 1 1-1", "BOGOTA|CALLE 2 2-2", "BOGOTA|CALLE 3 3-3"]) == {
        "BOGOTA|CALLE 1 1-1": Cached(4.6, -74.1),
        "BOGOTA|CALLE 2 2-2": Cached(None, None),
    }
    PgStore(conn).upsert(reps, [reps_company()])
    geo.set_coordinates(["row-reps-co"], 4.63, -74.07, "BOGOTA|CALLE 45 12-30")
    PgStore(conn).upsert(reps, [reps_company(tipoid="CC", numeroidentificacion="52123456")])
    geo.clear_orphans(SCOPES["bogota"])
    assert conn.execute("select latitud, longitud, direcci_nsede from reps_sedes").fetchone() == (
        None,
        None,
        None,
    )


def test_geo_store_lists_towns_by_company_addresses_and_reads_one_town_by_code(conn):
    from imports.geocode import scope_for
    from imports.store import PgGeoStore

    conn.execute("delete from reps_sedes")
    rows = [
        ("a", "05001", "MEDELLÍN", "CL 10 5-20", "900123456"),
        ("b", "05001", "MEDELLÍN", "CL 11 5-20", "900123456"),
        ("c", "11001", "BOGOTÁ", "CL 45 12-30", "900123456"),
        ("d", "05615", "RIONEGRO", "CL 1 1-1", None),
    ]
    for socrata_id, codigo, nombre, direccion, nit in rows:
        conn.execute(
            "insert into reps_sedes (socrata_id, municipiosede,"
            " municipiosededesc, direcci_nsede, numeroidentificacion)"
            " values (%s, %s, %s, %s, %s)",
            (socrata_id, codigo, nombre, direccion, nit),
        )
    store = PgGeoStore(conn)
    assert store.municipios() == ["05001", "11001"]
    assert sorted(s.socrata_id for s in store.sedes(scope_for("05001"))) == ["a", "b"]
    assert [s.socrata_id for s in store.sedes(scope_for("11001"))] == ["c"]


def versions(conn, socrata_id):
    return conn.execute(
        "select xmin::text, objeto_del_contrato from secop_contratos where socrata_id = %s",
        (socrata_id,),
    ).fetchone()


def test_upsert_leaves_a_row_that_did_not_change_alone(conn):
    store = PgStore(conn)
    store.upsert(DS, [DS.transform(raw(20, "OBRA"))])
    before = versions(conn, "row-20")
    store.upsert(DS, [DS.transform(raw(20, "OBRA"))])
    assert versions(conn, "row-20") == before


def source_date(conn, socrata_id):
    return conn.execute(
        "select xmin::text, source_updated_at from secop_contratos where socrata_id = %s",
        (socrata_id,),
    ).fetchone()


def test_upsert_rewrites_a_row_whose_data_changed_with_its_source_date(conn):
    store = PgStore(conn)
    store.upsert(DS, [DS.transform(raw(21, "OBRA"))])
    first = versions(conn, "row-21")
    store.upsert(DS, [DS.transform(raw(21, "OBRA NUEVA", updated="2026-11-28T10:00:00.000Z"))])
    second = source_date(conn, "row-21")
    assert versions(conn, "row-21")[1] == "OBRA NUEVA" and second[0] != first[0]
    assert second[1].isoformat() == "2026-11-28T10:00:00+00:00"


def test_upsert_keeps_the_old_source_date_when_only_the_date_moved(conn):
    store = PgStore(conn)
    store.upsert(DS, [DS.transform(raw(23, "OBRA"))])
    before = source_date(conn, "row-23")
    store.upsert(DS, [DS.transform(raw(23, "OBRA", updated="2026-11-29T10:00:00.000Z"))])
    after = source_date(conn, "row-23")
    assert after == before
    assert after[1].isoformat() == "2026-11-27T10:00:00+00:00"


def test_vacuum_refuses_a_connection_inside_a_transaction_and_leaves_it_usable(conn):
    with psycopg.connect(conn.info.dsn) as manual:
        with pytest.raises(RuntimeError, match="autocommit"):
            PgStore(manual).vacuum("secop_contratos")
        assert manual.execute("select 1").fetchone() == (1,)


def test_vacuum_analyzes_the_table_and_reports_no_warning_when_allowed(conn):
    store = PgStore(conn)
    store.upsert(DS, [DS.transform(raw(22, "OBRA"))])
    assert store.vacuum("secop_contratos") == []
    conn.execute("select pg_stat_clear_snapshot()")
    assert conn.execute(
        "select last_vacuum is not null, last_analyze is not null from pg_stat_user_tables"
        " where relname = 'secop_contratos'"
    ).fetchone() == (True, True)


def test_vacuum_reports_the_warning_when_the_role_may_not_vacuum(conn):
    conn.execute("drop role if exists mirador_sin_vacuum")
    conn.execute("create role mirador_sin_vacuum")
    conn.execute("set role mirador_sin_vacuum")
    try:
        notices = PgStore(conn).vacuum("secop_contratos")
    finally:
        conn.execute("reset role")
        conn.execute("drop role mirador_sin_vacuum")
    assert len(notices) == 1
    assert "secop_contratos" in notices[0] and "skipping" in notices[0]


def test_a_normal_incremental_run_leaves_rows_with_the_same_data_alone(conn):
    import httpx

    from imports.runner import import_dataset

    store = PgStore(conn)
    conn.execute("delete from import_watermarks where source_id = %s", (DS.source_id,))
    conn.execute("delete from import_checkpoints where source_id = %s", (DS.source_id,))
    stamp = ["2026-12-19T15:00:00.000Z"]

    def source(request):
        where = request.url.params.get("$where", "")
        newer = f":updated_at > '{stamp[0]}'" not in where and ":id >" not in where
        return httpx.Response(200, json=[raw(30, "OBRA", updated=stamp[0])] if newer else [])

    client = httpx.Client(transport=httpx.MockTransport(source))
    assert import_dataset(DS, store, client, None, page_size=10, log=lambda m: None) == 1
    before = versions(conn, "row-30")
    stamp[0] = "2026-12-20T15:00:00.000Z"
    assert import_dataset(DS, store, client, None, page_size=10, log=lambda m: None) == 1
    assert versions(conn, "row-30") == before


def test_only_one_connection_holds_the_imports_lock_until_it_closes(conn):
    with psycopg.connect(conn.info.dsn, autocommit=True) as first:
        assert PgStore(first).try_lock_imports() is True
        with psycopg.connect(conn.info.dsn, autocommit=True) as second:
            assert PgStore(second).try_lock_imports() is False
    with psycopg.connect(conn.info.dsn, autocommit=True) as later:
        store = PgStore(later)
        deadline = time.monotonic() + 2
        while not store.try_lock_imports():
            assert time.monotonic() < deadline
            time.sleep(0.05)


def test_latest_run_returns_the_newest_run_of_the_source(conn):
    store = PgStore(conn)
    conn.execute("delete from import_runs")
    assert store.latest_run(DS.source_id) is None
    store.finish_run(store.start_run(DS.source_id), "ok", rows=1)
    store.start_run("rues-c82u-588k")
    store.finish_run(store.start_run(DS.source_id), "failed", error="boom")
    status, started_at = store.latest_run(DS.source_id)
    assert status == "failed" and started_at.tzinfo is not None
