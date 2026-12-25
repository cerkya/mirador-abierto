from datetime import datetime

import psycopg
from psycopg import sql

from .datasets import Dataset, Row
from .geocode import Cached, Sede
from .layers import COLUMNS
from .runner import Checkpoint

IMPORTS_LOCK = 7_301_202_612


class PgStore:
    def __init__(self, conn: psycopg.Connection):
        self.conn = conn

    def upsert(self, ds: Dataset, rows: list[Row]) -> None:
        if not rows:
            return
        cols = ["socrata_id", "source_updated_at", *ds.columns]
        table = sql.Identifier(ds.table)
        data = [sql.Identifier(c) for c in cols[1:]]
        compared = [sql.Identifier(c) for c in ds.columns]
        stmt = sql.SQL(
            "insert into {table} ({cols}) values ({vals}) on conflict (socrata_id) do update set"
            " {updates}, imported_at = now() where ({current}) is distinct from ({incoming})"
        ).format(
            table=table,
            cols=sql.SQL(", ").join(map(sql.Identifier, cols)),
            vals=sql.SQL(", ").join(sql.Placeholder() * len(cols)),
            updates=sql.SQL(", ").join(sql.SQL("{c} = excluded.{c}").format(c=c) for c in data),
            current=sql.SQL(", ").join(sql.SQL("{t}.{c}").format(t=table, c=c) for c in compared),
            incoming=sql.SQL(", ").join(sql.SQL("excluded.{c}").format(c=c) for c in compared),
        )
        with self.conn.transaction(), self.conn.cursor() as cur:
            cur.executemany(stmt, [[r.get(c) for c in cols] for r in rows])

    def vacuum(self, table: str) -> list[str]:
        if not self.conn.autocommit:
            raise RuntimeError("vacuum needs an autocommit connection")
        notices: list[str] = []

        def keep(diagnostic: psycopg.errors.Diagnostic) -> None:
            notices.append(diagnostic.message_primary or "")

        self.conn.add_notice_handler(keep)
        try:
            self.conn.execute(sql.SQL("vacuum (analyze) {}").format(sql.Identifier(table)))
        finally:
            self.conn.remove_notice_handler(keep)
        return notices

    def row_count(self, table: str, source: str | None = None) -> int:
        query = sql.SQL("select count(*) from {}").format(sql.Identifier(table))
        if source is not None:
            query = sql.SQL("{} where fuente = %s").format(query)
        row = self.conn.execute(query, () if source is None else (source,)).fetchone()
        return row[0]

    def replace_all(
        self,
        table: str,
        rows: list[Row],
        source: str | None = None,
        columns: tuple[str, ...] = COLUMNS,
    ) -> None:
        tag = [] if source is None else [source]
        cols = (*columns, *(["fuente"] if tag else []))
        stmt = sql.SQL("insert into {table} ({cols}) values ({vals})").format(
            table=sql.Identifier(table),
            cols=sql.SQL(", ").join(map(sql.Identifier, cols)),
            vals=sql.SQL(", ").join(sql.Placeholder() * len(cols)),
        )
        delete = sql.SQL("delete from {}").format(sql.Identifier(table))
        with self.conn.transaction(), self.conn.cursor() as cur:
            if source is None:
                cur.execute(delete)
            else:
                cur.execute(sql.SQL("{} where fuente = %s").format(delete), (source,))
            cur.executemany(stmt, [[*(r[c] for c in columns), *tag] for r in rows])

    def place_names(self) -> list[str]:
        return [r[0] for r in self.conn.execute("select nombre from lugares").fetchall()]

    def stop_points(self) -> list[tuple[float, float]]:
        return [
            (lat, lon)
            for lat, lon in self.conn.execute(
                "select latitud, longitud from estaciones_troncales"
                " union all select latitud, longitud from paraderos_zonales"
            ).fetchall()
        ]

    def get_watermark(self, source_id: str) -> str | None:
        row = self.conn.execute(
            "select updated_at from import_watermarks where source_id = %s", (source_id,)
        ).fetchone()
        return row[0] if row else None

    def set_watermark(self, source_id: str, value: str) -> None:
        self.conn.execute(
            "insert into import_watermarks (source_id, updated_at) values (%s, %s)"
            " on conflict (source_id) do update set updated_at = excluded.updated_at,"
            " set_at = now()",
            (source_id, value),
        )

    def try_lock_imports(self) -> bool:
        return self.conn.execute("select pg_try_advisory_lock(%s)", (IMPORTS_LOCK,)).fetchone()[0]

    def latest_run(self, source_id: str) -> tuple[str, datetime] | None:
        return self.conn.execute(
            "select status, started_at from import_runs where source_id = %s"
            " order by id desc limit 1",
            (source_id,),
        ).fetchone()

    def start_run(self, source_id: str) -> int:
        self.conn.execute(
            "update import_runs set status = 'failed', finished_at = now(),"
            " error = 'interrupted before it finished'"
            " where source_id = %s and status = 'running'",
            (source_id,),
        )
        row = self.conn.execute(
            "insert into import_runs (source_id, status) values (%s, 'running') returning id",
            (source_id,),
        ).fetchone()
        return row[0]

    def finish_run(
        self, run_id: int, status: str, rows: int | None = None, error: str | None = None
    ) -> None:
        self.conn.execute(
            "update import_runs set status = %s, finished_at = now(), row_count = %s, error = %s"
            " where id = %s",
            (status, rows, error, run_id),
        )

    def get_checkpoint(self, source_id: str) -> Checkpoint | None:
        row = self.conn.execute(
            "select since, after_id, newest from import_checkpoints where source_id = %s",
            (source_id,),
        ).fetchone()
        return Checkpoint(*row) if row else None

    def set_checkpoint(self, source_id: str, checkpoint: Checkpoint) -> None:
        self.conn.execute(
            "insert into import_checkpoints (source_id, since, after_id, newest)"
            " values (%s, %s, %s, %s) on conflict (source_id) do update set"
            " since = excluded.since, after_id = excluded.after_id, newest = excluded.newest,"
            " set_at = now()",
            (source_id, checkpoint.since, checkpoint.after, checkpoint.newest),
        )

    def clear_checkpoint(self, source_id: str) -> None:
        self.conn.execute("delete from import_checkpoints where source_id = %s", (source_id,))


class PgGeoStore:
    def __init__(self, conn: psycopg.Connection):
        self.conn = conn

    def municipios(self):
        rows = self.conn.execute(
            "select municipiosede from reps_sedes"
            " where direcci_nsede is not null and numeroidentificacion is not null"
            " and municipiosede is not null"
            " group by municipiosede order by count(distinct upper(direcci_nsede)) desc, 1"
        ).fetchall()
        return [r[0] for r in rows]

    def sedes(self, scope):
        rows = self.conn.execute(
            "select socrata_id, direcci_nsede, latitud, geocodificado_clave from reps_sedes"
            " where direcci_nsede is not null and numeroidentificacion is not null"
            " and municipiosede = %s",
            (scope.codigo,),
        ).fetchall()
        return [Sede(*r) for r in rows]

    def cached(self, keys):
        if not keys:
            return {}
        rows = self.conn.execute(
            "select clave, latitud, longitud from reps_geocodificaciones where clave = any(%s)",
            (keys,),
        ).fetchall()
        return {k: Cached(lat, lon) for k, lat, lon in rows}

    def save(self, key, found):
        lat, lon = found or (None, None)
        self.conn.execute(
            "insert into reps_geocodificaciones (clave, estado, latitud, longitud, fuente)"
            " values (%s, %s, %s, %s, 'nominatim') on conflict (clave) do update set"
            " estado = excluded.estado, latitud = excluded.latitud, longitud = excluded.longitud,"
            " geocodificado_en = now()",
            (key, "ok" if found else "sin_resultado", lat, lon),
        )

    def set_coordinates(self, ids, lat, lon, key):
        self.conn.execute(
            "update reps_sedes set latitud = %s, longitud = %s, geocodificado_clave = %s"
            " where socrata_id = any(%s)",
            (lat, lon, key, ids),
        )

    def clear_coordinates(self, ids):
        if ids:
            self.conn.execute(
                "update reps_sedes set latitud = null, longitud = null, geocodificado_clave = null"
                " where socrata_id = any(%s)",
                (ids,),
            )

    def clear_orphans(self, scope):
        self.conn.execute(
            "update reps_sedes set latitud = null, longitud = null, geocodificado_clave = null"
            " where latitud is not null and (direcci_nsede is null or numeroidentificacion is null)"
        )
