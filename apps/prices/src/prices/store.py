from dataclasses import astuple
from datetime import date

import psycopg
from psycopg.rows import class_row

from .corabastos.importer import Price
from .sipsa.parse import SipsaRow

SOURCE_ID = "corabastos-boletin"
COLUMNS = (
    "producto, presentacion, cantidad, precio_extra, precio_primera, variacion,"
    " kilos, libra_extra, libra_primera"
)


class PgStore:
    def __init__(self, conn: psycopg.Connection, source_id: str = SOURCE_ID):
        self.conn = conn
        self.source_id = source_id

    def has_day(self, day: date) -> bool:
        row = self.conn.execute(
            "select 1 from market_prices where source_id = %s and fecha = %s limit 1",
            (self.source_id, day),
        ).fetchone()
        return row is not None

    def save(self, day: date, rows: list[Price]) -> None:
        with self.conn.transaction():
            self.conn.execute(
                "delete from market_prices where source_id = %s and fecha = %s",
                (self.source_id, day),
            )
            with self.conn.cursor() as cur:
                cur.executemany(
                    f"insert into market_prices (source_id, fecha, {COLUMNS})"
                    " values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                    [(self.source_id, day, *astuple(r)) for r in rows],
                )

    def prices_for(self, day: date) -> list[Price]:
        with self.conn.cursor(row_factory=class_row(Price)) as cur:
            cur.execute(
                f"select {COLUMNS} from market_prices"
                " where source_id = %s and fecha = %s order by producto",
                (self.source_id, day),
            )
            return cur.fetchall()

    def latest_day(self) -> date | None:
        row = self.conn.execute(
            "select max(fecha) from market_prices where source_id = %s", (self.source_id,)
        ).fetchone()
        return row[0] if row else None

    def record_run(self, status: str, rows: int | None = None, error: str | None = None) -> None:
        self.conn.execute(
            "insert into import_runs (source_id, status, finished_at, row_count, error)"
            " values (%s, %s, now(), %s, %s)",
            (self.source_id, status, rows, error),
        )


SIPSA_COLUMNS = (
    "fecha, fuente_id, fuente, municipio_id, municipio, departamento, grupo, articulo,"
    " minimo_kg, maximo_kg, promedio_kg"
)


class SipsaPgStore:
    def __init__(self, conn: psycopg.Connection, source_id: str = "dane-sipsa"):
        self.conn = conn
        self.source_id = source_id

    def upsert(self, rows: list[SipsaRow]) -> None:
        with self.conn.transaction(), self.conn.cursor() as cur:
            cur.executemany(
                f"insert into sipsa_prices ({SIPSA_COLUMNS})"
                " values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)"
                " on conflict (fecha, fuente_id, articulo) do update set"
                " minimo_kg = excluded.minimo_kg, maximo_kg = excluded.maximo_kg,"
                " promedio_kg = excluded.promedio_kg, imported_at = now()",
                [astuple(r) for r in rows],
            )

    def rows_for(self, day: date, fuente_id: int) -> list[SipsaRow]:
        with self.conn.cursor(row_factory=class_row(SipsaRow)) as cur:
            cur.execute(
                f"select {SIPSA_COLUMNS} from sipsa_prices"
                " where fecha = %s and fuente_id = %s order by articulo",
                (day, fuente_id),
            )
            return cur.fetchall()

    def record_run(self, status: str, rows: int | None = None, error: str | None = None) -> None:
        PgStore(self.conn, self.source_id).record_run(status, rows, error)
