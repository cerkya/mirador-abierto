export type Variacion = 'estable' | 'sube' | 'baja';

/** One weekly point of a product's first-quality price per libra. */
export type PuntoHistoria = { fecha: string; libraPrimera: number };

export type Precio = {
  producto: string;
  presentacion: string;
  cantidad: number;
  precioExtra: number | null;
  precioPrimera: number | null;
  libraExtra: number | null;
  libraPrimera: number | null;
  variacion: Variacion | null;
  historia?: PuntoHistoria[];
};

export type Boletin = { fecha: string; fuente: string; items: Precio[] };

export type OpcionesBoletin = { historia?: boolean };

/** A DANE SIPSA wholesale market and the latest day it has prices for. */
export type MercadoSipsa = {
  municipioId: string;
  municipio: string;
  departamento: string;
  fuenteId: number;
  fuente: string;
  fecha: string;
};

/** One product's SIPSA prices per kilogram on a market's latest day. */
export type ItemSipsa = {
  articulo: string;
  grupo: string;
  minimoKg: number | null;
  maximoKg: number | null;
  promedioKg: number;
};

export type MercadoSipsaDelDia = {
  fuenteId: number;
  fuente: string;
  fecha: string;
  items: ItemSipsa[];
};

/** The SIPSA markets of one town (DIVIPOLA code), each on its own latest day. */
export type PreciosSipsa = {
  municipioId: string;
  municipio: string;
  departamento: string;
  mercados: MercadoSipsaDelDia[];
};

export type PreciosDeps = {
  boletin: (fecha?: string, opciones?: OpcionesBoletin) => Promise<Boletin | null>;
  mercadosSipsa: () => Promise<MercadoSipsa[]>;
  sipsa: (municipioId: string) => Promise<PreciosSipsa | null>;
};
