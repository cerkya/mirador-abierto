import re
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

from .company_types import COMPANY_TYPES
from .redact import (
    company_nit,
    mask_ids_in_text,
    person_number,
    person_number_as_name,
    remove_numbers,
)
from .telefonos import telefono_marcable

Row = dict[str, Any]
AMOUNT_COLUMNS = frozenset({"valor_del_contrato", "valor_pagado", "valor"})


@dataclass(frozen=True)
class Dataset:
    source_id: str
    socrata_id: str
    table: str
    columns: tuple[str, ...]
    redact: Callable[[Row, Row], None] = field(default=lambda raw, out: None)
    name_columns: tuple[str, ...] = ()
    personal_id_columns: tuple[str, ...] = ()
    vacuum_after: bool = False

    @property
    def fetch_columns(self) -> tuple[str, ...]:
        return (*self.columns, *self.personal_id_columns)

    def transform(self, raw: Row) -> Row:
        out: Row = {"socrata_id": raw[":id"], "source_updated_at": raw.get(":updated_at")}
        for c in self.columns:
            v = raw.get(c)
            if isinstance(v, dict):
                v = v.get("url")
            out[c] = mask_ids_in_text(v) if isinstance(v, str) else v
        for c in self.name_columns:
            if person_number_as_name(out.get(c)):
                out[c] = None
        self.redact(raw, out)
        dropped = [raw.get(c) for c in self.columns if raw.get(c) and out.get(c) is None]
        numbers = {
            n
            for v in [*(raw.get(c) for c in self.personal_id_columns), *dropped]
            if isinstance(v, str) and (n := person_number(v))
        }
        if numbers:
            for c in self.columns:
                if c not in AMOUNT_COLUMNS and isinstance(out.get(c), str):
                    out[c] = remove_numbers(out[c], numbers)
        return out


def _rues_company(raw: Row, out: Row) -> None:
    kind = (raw.get("organizacion_juridica") or "").strip().upper()
    out["nit"] = company_nit(raw.get("nit")) if kind in COMPANY_TYPES else None
    if out["nit"] is None:
        out["digito_verificacion"] = None


def _rues_establishment(raw: Row, out: Row) -> None:
    out["nit_propietario"] = company_nit(raw.get("nit_propietario"))
    if out["nit_propietario"] is None:
        out["digito_verificacion"] = None


def _secop_contract(raw: Row, out: Row) -> None:
    is_nit = (raw.get("tipodocproveedor") or "").strip().upper() == "NIT"
    out["documento_proveedor"] = company_nit(raw.get("documento_proveedor")) if is_nit else None


def _superfinanciera(raw: Row, out: Row) -> None:
    out["numeroidentificacion"] = company_nit(raw.get("numeroidentificacion"))


def _supersolidaria(raw: Row, out: Row) -> None:
    out["nit"] = company_nit(re.sub(r"\D", "", raw.get("nit") or ""))


def _fogacoop(raw: Row, out: Row) -> None:
    out["nit"] = company_nit(raw.get("nit"))


def _reps_sede(raw: Row, out: Row) -> None:
    is_nit = (raw.get("tipoid") or "").strip().upper() == "NI"
    person = (raw.get("claseprestador") or "").strip().upper() == "PROFESIONAL INDEPENDIENTE"
    out["numeroidentificacion"] = (
        company_nit(str(raw.get("numeroidentificacion") or "")) if is_nit and not person else None
    )
    if out["numeroidentificacion"] is None:
        out["direcci_nsede"] = None
        out["t_lefonosede"] = None
    else:
        bogota = raw.get("municipiosede") == "11001" or (
            (raw.get("municipiosededesc") or "").strip().upper().startswith("BOGOT")
        )
        out["t_lefonosede"] = telefono_marcable(raw.get("t_lefonosede"), bogota)


_INVIMA_CUM = (
    "expediente",
    "producto",
    "titular",
    "registrosanitario",
    "fechaexpedicion",
    "fechavencimiento",
    "estadoregistro",
    "expedientecum",
    "consecutivocum",
    "cantidadcum",
    "descripcioncomercial",
    "estadocum",
    "fechaactivo",
    "fechainactivo",
    "muestramedica",
    "unidad",
    "atc",
    "descripcionatc",
    "viaadministracion",
    "concentracion",
    "principioactivo",
    "unidadmedida",
    "cantidad",
    "unidadreferencia",
    "formafarmaceutica",
    "nombrerol",
    "tiporol",
    "modalidad",
    "ium",
)


DATASETS: dict[str, Dataset] = {
    d.source_id: d
    for d in [
        Dataset(
            "rues-c82u-588k",
            "c82u-588k",
            "rues_matriculas",
            (
                "codigo_camara",
                "camara_comercio",
                "matricula",
                "razon_social",
                "sigla",
                "clase_identificacion",
                "nit",
                "digito_verificacion",
                "cod_ciiu_act_econ_pri",
                "cod_ciiu_act_econ_sec",
                "fecha_matricula",
                "fecha_renovacion",
                "ultimo_ano_renovado",
                "fecha_vigencia",
                "fecha_cancelacion",
                "tipo_sociedad",
                "organizacion_juridica",
                "categoria_matricula",
                "estado_matricula",
                "fecha_actualizacion",
            ),
            _rues_company,
            ("razon_social", "sigla"),
            ("numero_identificacion", "num_identificacion_representante_legal"),
        ),
        Dataset(
            "rues-nb3d-v3n7",
            "nb3d-v3n7",
            "rues_establecimientos",
            (
                "codigo_camara",
                "camara_comercio",
                "matricula",
                "ultimo_ano_renovado",
                "fecha_renovacion",
                "razon_social",
                "estado_matricula",
                "cod_ciiu_act_econ_pri",
                "cod_ciiu_act_econ_sec",
                "fecha_cancelacion",
                "nit_propietario",
                "digito_verificacion",
                "codigo_camara_propietario",
                "camara_comercio_propitario",
                "matr_cula_propietario",
                "tipo_propietario",
                "categoria_matricula",
                "fecha_matricula",
            ),
            _rues_establishment,
            ("razon_social",),
            ("numero_identificacion",),
        ),
        Dataset(
            "superfinanciera-sr9n-792w",
            "sr9n-792w",
            "superfinanciera_entidades",
            (
                "tipo_entidad",
                "cod_entidad",
                "razon_social",
                "direccion",
                "ciudad",
                "numeroidentificacion",
                "uripaginaweb",
            ),
            _superfinanciera,
            ("razon_social",),
        ),
        Dataset(
            "invima-cum-i7cb-raxc",
            "i7cb-raxc",
            "invima_cum",
            _INVIMA_CUM,
        ),
        Dataset(
            "invima-cum-vencidos-vwwf-4ftk",
            "vwwf-4ftk",
            "invima_cum_vencidos",
            _INVIMA_CUM,
        ),
        Dataset(
            "secop-ii-jbjy-vk9h",
            "jbjy-vk9h",
            "secop_contratos",
            (
                "nombre_entidad",
                "nit_entidad",
                "codigo_entidad",
                "departamento",
                "ciudad",
                "orden",
                "sector",
                "proceso_de_compra",
                "id_contrato",
                "referencia_del_contrato",
                "estado_contrato",
                "descripcion_del_proceso",
                "objeto_del_contrato",
                "tipo_de_contrato",
                "modalidad_de_contratacion",
                "fecha_de_firma",
                "fecha_de_inicio_del_contrato",
                "fecha_de_fin_del_contrato",
                "tipodocproveedor",
                "documento_proveedor",
                "proveedor_adjudicado",
                "es_pyme",
                "valor_del_contrato",
                "valor_pagado",
                "urlproceso",
                "ultima_actualizacion",
            ),
            _secop_contract,
            ("proveedor_adjudicado",),
            (
                "identificaci_n_representante_legal",
                "n_mero_de_documento_supervisor",
                "n_mero_de_documento_ordenador_del_gasto",
                "n_mero_de_documento_ordenador_de_pago",
                "n_mero_de_cuenta",
            ),
            vacuum_after=True,
        ),
        Dataset(
            "secop-multas-it5q-hg94",
            "it5q-hg94",
            "secop_multas",
            (
                "id_proceso",
                "referencia_proceso",
                "id_contrato",
                "codigo_entidad_creadora",
                "nombre_entidad_creadora",
                "nombre_proveedor_objeto_de",
                "valor",
                "valor_pagado",
                "fecha_evento",
                "numero_de_acto",
                "tipo_de_sancion",
                "estado",
                "tipo",
                "fecha_carga",
            ),
            name_columns=("nombre_proveedor_objeto_de",),
            personal_id_columns=("as_codigo_proveedor_objeto",),
        ),
        Dataset(
            "supersolidaria-kg2d-yfyg",
            "kg2d-yfyg",
            "supersolidaria_entidades",
            (
                "codentidad",
                "fechaultirepo",
                "mes",
                "a_o",
                "nombreentidad",
                "sigla",
                "nit",
                "nombretipo",
                "departamento",
                "municipio",
                "codactividad",
                "nombreactividad",
                "supervision",
            ),
            _supersolidaria,
            ("nombreentidad", "sigla"),
        ),
        Dataset(
            "fogacoop-atd2-5jyz",
            "atd2-5jyz",
            "fogacoop_cooperativas",
            (
                "nit",
                "razonsocial",
                "sigla",
                "fechainscripcion",
                "nombredpto",
                "nombremnpio",
                "inscrita",
            ),
            _fogacoop,
            ("razonsocial", "sigla"),
        ),
        Dataset(
            "fogafin-j54b-d3i3",
            "j54b-d3i3",
            "fogafin_entidades",
            (
                "codigo_tipo_entidad_de_la",
                "tipo_de_entidad",
                "codigo_entidad_de_la",
                "nombre_entidad_de_la",
                "fecha_de_inscripcion_a_fogafin",
            ),
            name_columns=("nombre_entidad_de_la",),
        ),
        Dataset(
            "sic-73dx-n59j",
            "73dx-n59j",
            "sic_sanciones",
            (
                "radicado",
                "res_sancion",
                "fecha_emitida",
                "multado",
                "valor",
                "conducta",
                "sector",
            ),
            name_columns=("multado",),
        ),
        Dataset(
            "reps-c36g-9fc2",
            "c36g-9fc2",
            "reps_sedes",
            (
                "codigoprestador",
                "nombreprestador",
                "codigohabilitacionsede",
                "nombresede",
                "tipoid",
                "numeroidentificacion",
                "naturalezajuridica",
                "ese",
                "municipiosede",
                "departamentodededesc",
                "municipiosededesc",
                "direcci_nsede",
                "t_lefonosede",
                "claseprestador",
                "fecha_corte_reps",
            ),
            _reps_sede,
            ("nombreprestador", "nombresede"),
        ),
    ]
}
