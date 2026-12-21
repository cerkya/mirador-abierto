export type Empresa = {
  nit: string;
  dv: string | null;
  nombre: string;
  ciudad: string | null;
  desde: string | null;
  estado: string | null;
  renovado: string | null;
};

export type BusquedaEmpresa = { tipo: 'nit'; nit: string } | { tipo: 'nombre'; prefijo: string };

export type ConteoMultas = { total: number; ultima: string | null };

export type FichaEmpresa = {
  rues: Empresa | null;
  sfc: { nombre: string; ciudad: string | null } | null;
  supersolidaria: { ahorro: boolean } | null;
  seguro: boolean;
  multas: ConteoMultas;
  sic: ConteoMultas;
};

export type EmpresasDeps = {
  buscar: (q: BusquedaEmpresa) => Promise<Empresa[]>;
  ficha: (nit: string) => Promise<FichaEmpresa>;
};
