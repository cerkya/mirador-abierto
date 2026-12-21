import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type {
  Boletin,
  MercadoSipsa,
  MercadoSipsaDelDia,
  OpcionesBoletin,
  Precio,
  PreciosDeps,
  PreciosSipsa,
  PuntoHistoria,
  Variacion,
} from '../precios/types.js';

const FUENTE = 'corabastos-boletin';

type Fila = {
  fecha: string;
  producto: string;
  presentacion: string;
  cantidad: string;
  precio_extra: string | null;
  precio_primera: string | null;
  libra_extra: string | null;
  libra_primera: string | null;
  variacion: Variacion | null;
};

type FilaHistoria = {
  producto: string;
  presentacion: string;
  cantidad: string;
  fecha: string;
  libra_primera: string;
};

type FilaMercadoSipsa = {
  municipio_id: string;
  municipio: string;
  departamento: string;
  fuente_id: number;
  fuente: string;
  fecha: string;
};

type FilaSipsa = FilaMercadoSipsa & {
  grupo: string;
  articulo: string;
  minimo_kg: string | null;
  maximo_kg: string | null;
  promedio_kg: string;
};

const SEMANAS = 12;

const enEspanol = (a: string, b: string) => a.localeCompare(b, 'es');

const clave = (producto: string, presentacion: string, cantidad: number | string) =>
  `${producto}\u0000${presentacion}\u0000${Number(cantidad)}`;

const numero = (valor: string | null) => (valor === null ? null : Number(valor));

async function historiaSemanal(db: PostgresJsDatabase, dia: string) {
  const filas = await db.execute<FilaHistoria>(sql`
    select distinct on (m.producto, m.presentacion, m.cantidad, date_trunc('week', m.fecha))
      m.producto, m.presentacion, m.cantidad, to_char(m.fecha, 'YYYY-MM-DD') as fecha, m.libra_primera
    from market_prices m
    where m.source_id = ${FUENTE}
      and m.libra_primera is not null
      and m.fecha <= ${dia}::date
      and m.fecha >= date_trunc('week', ${dia}::date) - make_interval(weeks => ${SEMANAS - 1})
      and (m.producto, m.presentacion, m.cantidad) in (
        select producto, presentacion, cantidad
        from market_prices
        where source_id = ${FUENTE} and fecha = ${dia}::date
      )
    order by m.producto, m.presentacion, m.cantidad, date_trunc('week', m.fecha), m.fecha desc
  `);
  const porProducto = new Map<string, PuntoHistoria[]>();
  for (const f of filas) {
    const k = clave(f.producto, f.presentacion, f.cantidad);
    const puntos = porProducto.get(k) ?? [];
    puntos.push({ fecha: f.fecha, libraPrimera: Number(f.libra_primera) });
    porProducto.set(k, puntos);
  }
  return porProducto;
}

export function createPreciosDeps(db: PostgresJsDatabase): PreciosDeps {
  return {
    async boletin(fecha?: string, opciones?: OpcionesBoletin): Promise<Boletin | null> {
      const dia = fecha
        ? sql`${fecha}::date`
        : sql`(select max(fecha) from market_prices where source_id = ${FUENTE})`;
      const filas = await db.execute<Fila>(sql`
        select to_char(fecha, 'YYYY-MM-DD') as fecha, producto, presentacion, cantidad,
          precio_extra, precio_primera, libra_extra, libra_primera, variacion
        from market_prices
        where source_id = ${FUENTE}
          and fecha = ${dia}
        order by producto, presentacion, cantidad
      `);
      const primera = filas[0];
      if (!primera) return null;
      const historia = opciones?.historia ? await historiaSemanal(db, primera.fecha) : null;
      return {
        fecha: primera.fecha,
        fuente: FUENTE,
        items: filas.map(
          (f): Precio => ({
            producto: f.producto,
            presentacion: f.presentacion,
            cantidad: Number(f.cantidad),
            precioExtra: numero(f.precio_extra),
            precioPrimera: numero(f.precio_primera),
            libraExtra: numero(f.libra_extra),
            libraPrimera: numero(f.libra_primera),
            variacion: f.variacion,
            ...(historia && {
              historia: historia.get(clave(f.producto, f.presentacion, f.cantidad)) ?? [],
            }),
          }),
        ),
      };
    },

    async mercadosSipsa(): Promise<MercadoSipsa[]> {
      const filas = await db.execute<FilaMercadoSipsa>(sql`
        select distinct on (fuente_id) municipio_id, municipio, departamento, fuente_id, fuente,
          to_char(fecha, 'YYYY-MM-DD') as fecha
        from sipsa_prices
        order by fuente_id, fecha desc
      `);
      return filas
        .map(
          (f): MercadoSipsa => ({
            municipioId: f.municipio_id,
            municipio: f.municipio,
            departamento: f.departamento,
            fuenteId: f.fuente_id,
            fuente: f.fuente,
            fecha: f.fecha,
          }),
        )
        .sort((a, b) => enEspanol(a.municipio, b.municipio) || enEspanol(a.fuente, b.fuente));
    },

    async sipsa(municipioId: string): Promise<PreciosSipsa | null> {
      const filas = await db.execute<FilaSipsa>(sql`
        select to_char(p.fecha, 'YYYY-MM-DD') as fecha, p.fuente_id, p.fuente, p.municipio_id,
          p.municipio, p.departamento, p.grupo, p.articulo, p.minimo_kg, p.maximo_kg, p.promedio_kg
        from sipsa_prices p
        join (
          select fuente_id, max(fecha) as fecha
          from sipsa_prices
          where municipio_id = ${municipioId}
          group by fuente_id
        ) ultimo on ultimo.fuente_id = p.fuente_id and ultimo.fecha = p.fecha
        where p.municipio_id = ${municipioId}
      `);
      const primera = filas[0];
      if (!primera) return null;
      const mercados = new Map<number, MercadoSipsaDelDia>();
      for (const f of filas) {
        const mercado = mercados.get(f.fuente_id) ?? {
          fuenteId: f.fuente_id,
          fuente: f.fuente,
          fecha: f.fecha,
          items: [],
        };
        mercado.items.push({
          articulo: f.articulo,
          grupo: f.grupo,
          minimoKg: numero(f.minimo_kg),
          maximoKg: numero(f.maximo_kg),
          promedioKg: Number(f.promedio_kg),
        });
        mercados.set(f.fuente_id, mercado);
      }
      return {
        municipioId: primera.municipio_id,
        municipio: primera.municipio,
        departamento: primera.departamento,
        mercados: [...mercados.values()]
          .sort((a, b) => enEspanol(a.fuente, b.fuente))
          .map((m) => ({ ...m, items: m.items.sort((a, b) => enEspanol(a.articulo, b.articulo)) })),
      };
    },
  };
}
