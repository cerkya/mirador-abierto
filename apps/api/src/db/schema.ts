import { sql } from 'drizzle-orm';
import {
  date,
  doublePrecision,
  index,
  integer,
  jsonb,
  numeric,
  pgTable,
  primaryKey,
  serial,
  text,
  timestamp,
} from 'drizzle-orm/pg-core';

export const importRuns = pgTable(
  'import_runs',
  {
    id: serial('id').primaryKey(),
    sourceId: text('source_id').notNull(),
    status: text('status', { enum: ['running', 'ok', 'failed'] }).notNull(),
    startedAt: timestamp('started_at', { withTimezone: true }).notNull().defaultNow(),
    finishedAt: timestamp('finished_at', { withTimezone: true }),
    rowCount: integer('row_count'),
    error: text('error'),
  },
  (t) => [index('import_runs_source_finished_idx').on(t.sourceId, t.finishedAt)],
);

export const marketPrices = pgTable(
  'market_prices',
  {
    sourceId: text('source_id').notNull(),
    fecha: date('fecha').notNull(),
    producto: text('producto').notNull(),
    presentacion: text('presentacion').notNull(),
    cantidad: numeric('cantidad').notNull(),
    precioExtra: numeric('precio_extra'),
    precioPrimera: numeric('precio_primera'),
    variacion: text('variacion', { enum: ['estable', 'sube', 'baja'] }),
    kilos: numeric('kilos'),
    libraExtra: numeric('libra_extra'),
    libraPrimera: numeric('libra_primera'),
    importedAt: timestamp('imported_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({
      name: 'market_prices_pk',
      columns: [t.sourceId, t.fecha, t.producto, t.presentacion, t.cantidad],
    }),
    index('market_prices_producto_fecha_idx').on(t.producto, t.fecha.desc()),
  ],
);

export const sipsaPrices = pgTable(
  'sipsa_prices',
  {
    fecha: date('fecha').notNull(),
    fuenteId: integer('fuente_id').notNull(),
    fuente: text('fuente').notNull(),
    municipioId: text('municipio_id').notNull(),
    municipio: text('municipio').notNull(),
    departamento: text('departamento').notNull(),
    grupo: text('grupo').notNull(),
    articulo: text('articulo').notNull(),
    minimoKg: numeric('minimo_kg', { precision: 12, scale: 2 }).notNull(),
    maximoKg: numeric('maximo_kg', { precision: 12, scale: 2 }).notNull(),
    promedioKg: numeric('promedio_kg', { precision: 12, scale: 2 }).notNull(),
    importedAt: timestamp('imported_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({ name: 'sipsa_prices_pk', columns: [t.fecha, t.fuenteId, t.articulo] }),
    index('sipsa_prices_articulo_fecha_idx').on(t.articulo, t.fecha.desc()),
  ],
);

export const ciclorrutas = pgTable('ciclorrutas', {
  codigo: text('codigo').primaryKey(),
  coordenadas: jsonb('coordenadas').notNull(),
  importedAt: timestamp('imported_at', { withTimezone: true }).notNull().defaultNow(),
});

export const lugares = pgTable('lugares', {
  codigo: text('codigo').primaryKey(),
  nombre: text('nombre').notNull(),
  tipo: text('tipo').notNull(),
  latitud: doublePrecision('latitud').notNull(),
  longitud: doublePrecision('longitud').notNull(),
  radio: integer('radio'),
  alias: text('alias').array().notNull().default(sql`'{}'`),
  importedAt: timestamp('imported_at', { withTimezone: true }).notNull().defaultNow(),
});
