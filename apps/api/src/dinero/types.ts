/** The raw JSON bodies of the two Superfinanciera datasets on datos.gov.co. */
export type DineroDeps = {
  trm: () => Promise<unknown>;
  tasas: () => Promise<unknown>;
};

export type Trm = { valor: number; fecha: string; vigenteHasta: string };

export type Modalidad = { modalidad: string; interesBancarioCorriente: number; usura: number };

export type Tasas = {
  resolucion: string | null;
  vigenciaDesde: string;
  vigenciaHasta: string | null;
  modalidades: Modalidad[];
};
