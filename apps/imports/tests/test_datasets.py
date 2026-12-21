import pytest

from imports.datasets import DATASETS

PERSONAL_KEYS = {
    "numero_identificacion",
    "primer_nombre",
    "segundo_nombre",
    "primer_apellido",
    "segundo_apellido",
    "num_identificacion_representante_legal",
    "representante_legal",
    "nombre_representante_legal",
    "identificaci_n_representante_legal",
    "nombre_supervisor",
    "n_mero_de_documento_supervisor",
    "nombre_ordenador_del_gasto",
    "n_mero_de_cuenta",
    "nombre_del_banco",
    "emailprincipal",
    "nombrepublicocargo",
    "representantelegal",
    "correo",
    "telefono",
    "email",
}


def test_every_dataset_has_a_unique_source_and_table():
    assert len({d.source_id for d in DATASETS.values()}) == len(DATASETS)
    assert len({d.table for d in DATASETS.values()}) == len(DATASETS)


def test_no_dataset_keeps_a_personal_column():
    for d in DATASETS.values():
        assert not PERSONAL_KEYS & set(d.columns), d.source_id


def rues_row(**kw):
    base = {
        ":id": "row-1",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "codigo_camara": "04",
        "camara_comercio": "BOGOTA",
        "matricula": "0001",
        "razon_social": "ACME SAS",
        "nit": "900123456",
        "digito_verificacion": "1",
        "numero_identificacion": "900123456",
        "organizacion_juridica": "SOCIEDADES POR ACCIONES SIMPLIFICADAS SAS",
        "estado_matricula": "ACTIVA",
        "fecha_matricula": "20200101",
        "representante_legal": "MARIA GOMEZ",
        "num_identificacion_representante_legal": "52123456",
        "primer_nombre": "",
        "cod_ciiu_act_econ_pri": "4711",
    }
    return {**base, **kw}


def test_rues_company_keeps_its_nit_and_drops_the_representative():
    out = DATASETS["rues-c82u-588k"].transform(rues_row())
    assert out["nit"] == "900123456"
    assert out["digito_verificacion"] == "1"
    assert out["razon_social"] == "ACME SAS"
    assert out["socrata_id"] == "row-1"
    assert "representante_legal" not in out
    assert "52123456" not in str(out.values())


def test_rues_natural_person_keeps_the_name_but_never_the_number():
    row = rues_row(
        razon_social="PEDRO PEREZ",
        nit="79876543",
        digito_verificacion="5",
        numero_identificacion="79876543",
        organizacion_juridica="PERSONA NATURAL",
        primer_nombre="PEDRO",
    )
    out = DATASETS["rues-c82u-588k"].transform(row)
    assert out["razon_social"] == "PEDRO PEREZ"
    assert out["nit"] is None
    assert out["digito_verificacion"] is None
    assert "79876543" not in str(list(out.values()))


def test_rues_natural_person_with_a_company_shaped_number_still_loses_it():
    row = rues_row(nit="900000001", organizacion_juridica="PERSONA NATURAL")
    assert DATASETS["rues-c82u-588k"].transform(row)["nit"] is None


def test_establishment_owner_nit_follows_the_company_rule():
    ds = DATASETS["rues-nb3d-v3n7"]
    base = {
        ":id": "r",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "razon_social": "TIENDA",
        "numero_identificacion": "79876543",
    }
    assert ds.transform({**base, "nit_propietario": "79876543"})["nit_propietario"] is None
    assert ds.transform({**base, "nit_propietario": "900123456"})["nit_propietario"] == "900123456"


def test_secop_person_contractor_keeps_the_name_and_loses_document_and_free_text_ids():
    row = {
        ":id": "c1",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "id_contrato": "CO1.PCCNTR.1",
        "nombre_entidad": "ALCALDIA",
        "nit_entidad": "899999061",
        "tipodocproveedor": "Cédula de Ciudadanía",
        "documento_proveedor": "1020304050",
        "proveedor_adjudicado": "ANA RUIZ",
        "objeto_del_contrato": "PRESTAR SERVICIOS ANA RUIZ C.C. 1020304050",
        "descripcion_del_proceso": "APOYO",
        "valor_del_contrato": "45000000",
        "nombre_supervisor": "LUIS",
        "n_mero_de_cuenta": "123",
        "urlproceso": {"url": "https://x"},
    }
    out = DATASETS["secop-ii-jbjy-vk9h"].transform(row)
    assert out["proveedor_adjudicado"] == "ANA RUIZ"
    assert out["documento_proveedor"] is None
    assert out["objeto_del_contrato"] == "PRESTAR SERVICIOS ANA RUIZ C.C. [cédula]"
    assert out["nit_entidad"] == "899999061"
    assert out["urlproceso"] == "https://x"
    assert "1020304050" not in str(list(out.values()))


def test_secop_company_contractor_keeps_its_nit():
    row = {
        ":id": "c2",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "tipodocproveedor": "NIT",
        "documento_proveedor": "900123456",
    }
    assert DATASETS["secop-ii-jbjy-vk9h"].transform(row)["documento_proveedor"] == "900123456"


def test_superfinanciera_drops_people_and_email():
    row = {
        ":id": "s",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "razon_social": "BANCO X",
        "numeroidentificacion": "860002964",
        "representante_legal": "JOSE",
        "emailprincipal": "jose@x.co",
        "nombrepublicocargo": "PRESIDENTE",
    }
    out = DATASETS["superfinanciera-sr9n-792w"].transform(row)
    assert out["numeroidentificacion"] == "860002964"
    assert {"representante_legal", "emailprincipal", "nombrepublicocargo"}.isdisjoint(out)


def test_a_name_column_that_only_holds_a_persons_number_is_dropped():
    ds = DATASETS["secop-ii-jbjy-vk9h"]
    base = {":id": "c", ":updated_at": "2026-11-27T10:00:00.000Z"}
    assert (
        ds.transform({**base, "proveedor_adjudicado": "1.020.304.050"})["proveedor_adjudicado"]
        is None
    )
    assert (
        ds.transform({**base, "proveedor_adjudicado": "900123456"})["proveedor_adjudicado"]
        == "900123456"
    )
    assert (
        ds.transform({**base, "valor_del_contrato": "45000000"})["valor_del_contrato"] == "45000000"
    )


def test_every_dataset_declares_its_name_columns():
    for d in DATASETS.values():
        assert set(d.name_columns) <= set(d.columns), d.source_id


def test_a_persons_number_is_removed_wherever_it_appears_in_the_row():
    ds = DATASETS["secop-ii-jbjy-vk9h"]
    row = {
        ":id": "c",
        ":updated_at": "2026-11-27T10:00:00.000Z",
        "tipodocproveedor": "Cédula de Ciudadanía",
        "documento_proveedor": "1020304050",
        "objeto_del_contrato": "1020304050 PRESTACION DE SERVICIOS",
        "referencia_del_contrato": "1020304050",
        "n_mero_de_documento_supervisor": "52123456",
        "descripcion_del_proceso": "SUPERVISA 52.123.456",
        "valor_del_contrato": "11020304050",
    }
    out = ds.transform(row)
    assert out["objeto_del_contrato"] == "[cédula] PRESTACION DE SERVICIOS"
    assert out["referencia_del_contrato"] is None
    assert out["descripcion_del_proceso"] == "SUPERVISA [cédula]"
    assert out["valor_del_contrato"] == "11020304050"
    assert "n_mero_de_documento_supervisor" not in out


def test_a_company_nit_in_a_personal_id_column_is_not_treated_as_a_person():
    ds = DATASETS["rues-c82u-588k"]
    row = rues_row(numero_identificacion="900123456", matricula="900123456")
    assert ds.transform(row)["matricula"] == "900123456"


def test_rues_matricula_equal_to_the_persons_id_is_dropped():
    ds = DATASETS["rues-c82u-588k"]
    row = rues_row(
        organizacion_juridica="PERSONA NATURAL",
        numero_identificacion="79876543",
        matricula="79876543",
    )
    assert ds.transform(row)["matricula"] is None


def test_personal_id_columns_are_fetched_but_never_stored():
    for d in DATASETS.values():
        assert not set(d.personal_id_columns) & set(d.columns), d.source_id
        assert set(d.personal_id_columns) <= set(d.fetch_columns), d.source_id


STAMP = {":id": "z", ":updated_at": "2026-11-27T10:00:00.000Z"}
SUPERSOLIDARIA = "supersolidaria-kg2d-yfyg"
FOGACOOP = "fogacoop-atd2-5jyz"
FOGAFIN = "fogafin-j54b-d3i3"
SIC = "sic-73dx-n59j"


def supersolidaria_row(**kw):
    base = {
        **STAMP,
        "codentidad": "3",
        "fechaultirepo": "2026-09-30T17:00:00.000",
        "mes": "SEPTIEMBRE",
        "a_o": "2026",
        "nombreentidad": "FONDO DE EMPLEADOS DE LA ASOCIACION BANCARIA",
        "sigla": "FEDEABC",
        "nit": "860-013-476-9",
        "nombretipo": "Multiactiva con ahorro y credito",
        "departamento": "BOGOTÁ, D.C.",
        "municipio": "BOGOTÁ, D.C.",
        "codactividad": "2",
        "nombreactividad": "Servicios de ahorro y credito",
        "supervision": "2",
        "representantelegal": "FEDERICO ORLANDO CASTRO NAVARRO",
        "correo": "contacto@fedeabc.com",
        "telefono": "3001234567",
    }
    return {**base, **kw}


def test_the_four_company_check_datasets_are_registered_with_their_socrata_ids():
    assert {
        SUPERSOLIDARIA: ("kg2d-yfyg", "supersolidaria_entidades"),
        FOGACOOP: ("atd2-5jyz", "fogacoop_cooperativas"),
        FOGAFIN: ("j54b-d3i3", "fogafin_entidades"),
        SIC: ("73dx-n59j", "sic_sanciones"),
    } == {
        k: (DATASETS[k].socrata_id, DATASETS[k].table)
        for k in (SUPERSOLIDARIA, FOGACOOP, FOGAFIN, SIC)
    }


def test_supersolidaria_keeps_the_entity_and_its_nit_without_dashes_or_check_digit():
    out = DATASETS[SUPERSOLIDARIA].transform(supersolidaria_row())
    assert out["nit"] == "860013476"
    assert out["nombreentidad"] == "FONDO DE EMPLEADOS DE LA ASOCIACION BANCARIA"
    assert out["nombretipo"] == "Multiactiva con ahorro y credito"
    assert out["fechaultirepo"] == "2026-09-30T17:00:00.000"
    assert out["socrata_id"] == "z"


def test_supersolidaria_never_stores_the_legal_representative_email_or_phone():
    ds = DATASETS[SUPERSOLIDARIA]
    out = ds.transform(supersolidaria_row())
    assert {"representantelegal", "correo", "telefono"}.isdisjoint(ds.fetch_columns)
    assert {"representantelegal", "correo", "telefono"}.isdisjoint(out)
    dump = str(list(out.values()))
    for leaked in ("CASTRO NAVARRO", "fedeabc.com", "3001234567"):
        assert leaked not in dump


def test_supersolidaria_drops_a_nit_that_could_be_a_persons_number():
    out = DATASETS[SUPERSOLIDARIA].transform(supersolidaria_row(nit="79.876.543-2"))
    assert out["nit"] is None
    assert "79876543" not in str(list(out.values()))


def test_fogacoop_keeps_the_nit_and_never_the_email_phone_or_address():
    ds = DATASETS[FOGACOOP]
    raw = {
        **STAMP,
        "nit": "800000122",
        "razonsocial": "Cooperativa de Ahorro y Crédito Coomonómeros",
        "sigla": "COOMONÓMEROS",
        "fechainscripcion": "2003-09-23T00:00:00.000",
        "nombredpto": "Atlántico",
        "nombremnpio": "Barranquilla",
        "inscrita": "Inscrita",
        "email": "coomonomeros@coomonomeros.com.co",
        "telefono": "6053553781",
        "direccion": "Monómeros Vía 40",
    }
    out = ds.transform(raw)
    assert out["nit"] == "800000122"
    assert out["razonsocial"] == "Cooperativa de Ahorro y Crédito Coomonómeros"
    assert out["inscrita"] == "Inscrita"
    assert {"email", "telefono", "direccion"}.isdisjoint(ds.fetch_columns)
    assert {"email", "telefono", "direccion"}.isdisjoint(out)


def test_fogacoop_drops_a_nit_that_could_be_a_persons_number():
    out = DATASETS[FOGACOOP].transform({**STAMP, "nit": "79876543", "razonsocial": "X"})
    assert out["nit"] is None


def test_fogafin_keeps_the_codes_that_join_to_superfinanciera():
    out = DATASETS[FOGAFIN].transform(
        {
            **STAMP,
            "codigo_tipo_entidad_de_la": "1",
            "tipo_de_entidad": "ESTABLECIMIENTOS BANCARIOS",
            "codigo_entidad_de_la": "2",
            "nombre_entidad_de_la": "BANCO POPULAR S. A.",
            "fecha_de_inscripcion_a_fogafin": "11/02/1986",
        }
    )
    assert out["codigo_tipo_entidad_de_la"] == "1"
    assert out["codigo_entidad_de_la"] == "2"
    assert out["nombre_entidad_de_la"] == "BANCO POPULAR S. A."


def sic_row(multado, **kw):
    return {
        **STAMP,
        "radicado": "11 124234",
        "res_sancion": "2804",
        "fecha_emitida": "2013-01-31T00:00:00.000",
        "multado": multado,
        "valor": "2947500",
        "conducta": "Información y publicidad engañosa",
        "sector": "Servicios de financiación",
        **kw,
    }


@pytest.mark.parametrize(
    "name",
    [
        "CREDIVALORES - CREDISERVICIOS S.A.S.",
        "JUAN CARLOS PLAZAS DIAZ",
        "FUNDACION ATENEA",
    ],
)
def test_sic_keeps_the_name_of_the_sanctioned_party(name):
    assert DATASETS[SIC].transform(sic_row(name))["multado"] == name


def test_sic_never_stores_an_id_number_in_the_name_or_the_text():
    ds = DATASETS[SIC]
    assert ds.transform(sic_row("1.020.304.050"))["multado"] is None
    out = ds.transform(sic_row("ANA RUIZ C.C. 1020304050", conducta="CC 1020304050 engaño"))
    assert out["multado"] == "ANA RUIZ C.C. [cédula]"
    assert out["conducta"] == "CC [cédula] engaño"
    assert out["res_sancion"] == "2804"


def test_every_company_check_dataset_is_picked_up_by_the_nightly_run():
    from imports.__main__ import DATASETS as nightly

    assert {SUPERSOLIDARIA, FOGACOOP, FOGAFIN, SIC} <= set(nightly)


REPS = "reps-c36g-9fc2"


def reps_row(**kw):
    return {
        **STAMP,
        "codigoprestador": "9100100019",
        "nombreprestador": "E.S.E. HOSPITAL SAN RAFAEL DE LETICIA",
        "codigohabilitacionsede": "910010001901",
        "nombresede": "E.S.E. HOSPITAL SAN RAFAEL",
        "tipoid": "NI",
        "numeroidentificacion": "838000096",
        "naturalezajuridica": "Pública",
        "ese": "SI",
        "municipio_prestador": "91001",
        "departamentoprestadordesc": "Amazonas",
        "municipioprestadordesc": "LETICIA",
        "direccionprestador": "Carrera 10  NO. 13-78 Leticia (Amazonas)",
        "email_prestador": "gerencia@hospital.gov.co",
        "telefonoprestador": "3203048903-3204650596",
        "municipiosede": "91001",
        "departamentodededesc": "Amazonas",
        "municipiosededesc": "LETICIA",
        "direcci_nsede": "CRA 10 # 13-78",
        "email_sede": "calidad@hospital.gov.co",
        "t_lefonosede": "3203016139",
        "claseprestador": "Instituciones Prestadoras de Servicios de Salud - IPS",
        "fecha_corte_reps": "Fecha corte REPS: Mar 12 2026  3:11PM",
        **kw,
    }


def test_reps_sedes_are_registered_and_picked_up_by_the_nightly_run():
    from imports.__main__ import DATASETS as nightly

    assert (DATASETS[REPS].socrata_id, DATASETS[REPS].table) == ("c36g-9fc2", "reps_sedes")
    assert REPS in nightly


def test_reps_keeps_a_clinic_with_its_nit_sede_address_and_site_phone_but_no_emails():
    out = DATASETS[REPS].transform(reps_row())
    assert out["nombreprestador"] == "E.S.E. HOSPITAL SAN RAFAEL DE LETICIA"
    assert out["nombresede"] == "E.S.E. HOSPITAL SAN RAFAEL"
    assert out["numeroidentificacion"] == "838000096"
    assert out["codigohabilitacionsede"] == "910010001901"
    assert out["direcci_nsede"] == "CRA 10 # 13-78"
    assert out["municipiosededesc"] == "LETICIA"
    assert out["fecha_corte_reps"] == "Fecha corte REPS: Mar 12 2026  3:11PM"
    assert out["t_lefonosede"] == "3203016139"
    assert {
        "email_prestador",
        "email_sede",
        "telefonoprestador",
        "direccionprestador",
    }.isdisjoint(out)


@pytest.mark.parametrize("tipoid", ["CC", "CE", "PT"])
def test_reps_keeps_an_independent_professionals_name_but_never_their_number_or_address(tipoid):
    out = DATASETS[REPS].transform(
        reps_row(
            tipoid=tipoid,
            numeroidentificacion="52123456",
            nombreprestador="ANA MARIA RUIZ",
            nombresede="ANA MARIA RUIZ 52123456",
            direcci_nsede="CALLE 5 # 4-20 APTO 301",
            claseprestador="Profesional Independiente",
            naturalezajuridica="Privada",
            ese="NO",
        )
    )
    assert out["nombreprestador"] == "ANA MARIA RUIZ"
    assert out["nombresede"] == "ANA MARIA RUIZ [cédula]"
    assert out["numeroidentificacion"] is None
    assert out["direcci_nsede"] is None
    assert out["t_lefonosede"] is None
    assert out["municipiosededesc"] == "LETICIA"
    assert "52123456" not in repr(out)
    assert "3203016139" not in repr(out)


def test_reps_treats_a_nit_that_is_not_a_company_nit_as_a_person():
    out = DATASETS[REPS].transform(reps_row(numeroidentificacion="52123456"))
    assert out["numeroidentificacion"] is None
    assert out["direcci_nsede"] is None
    assert out["t_lefonosede"] is None
    assert out["nombreprestador"] == "E.S.E. HOSPITAL SAN RAFAEL DE LETICIA"


def test_reps_treats_an_independent_professional_as_a_person_even_with_a_company_like_nit():
    out = DATASETS[REPS].transform(
        reps_row(
            tipoid="NI",
            numeroidentificacion="900123456",
            claseprestador="Profesional Independiente",
        )
    )
    assert out["numeroidentificacion"] is None
    assert out["direcci_nsede"] is None
    assert "900123456" not in repr(out)


def test_reps_never_stores_the_site_phone_of_a_non_nit_provider():
    out = DATASETS[REPS].transform(reps_row(tipoid="CC", t_lefonosede="3203016139"))
    assert out["t_lefonosede"] is None
    assert "3203016139" not in repr(out)


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("3203016139", "3203016139"),
        ("6103793-6103795-3112948435", "6016103793"),
        ("57(1)6911477", "6016911477"),
        ("(601) 691 14 77", "6016911477"),
        ("6912345 ext 12", "6016912345"),
        ("018000123456", "018000123456"),
        ("0", None),
        ("", None),
        (None, None),
        ("12345", None),
        ("0000000000", None),
        ("N/A", None),
    ],
)
def test_reps_keeps_one_dialable_site_phone_and_drops_junk(raw, expected):
    out = DATASETS[REPS].transform(
        reps_row(t_lefonosede=raw, municipiosede="11001", municipiosededesc="BOGOTÁ")
    )
    assert out["t_lefonosede"] == expected


def test_reps_drops_a_seven_digit_landline_outside_bogota_because_its_area_code_is_unknown():
    out = DATASETS[REPS].transform(reps_row(t_lefonosede="5921234"))
    assert out["t_lefonosede"] is None


def test_reps_fetches_the_site_phone_column():
    assert "t_lefonosede" in DATASETS[REPS].fetch_columns


def test_expired_medicines_load_next_to_the_cum():
    cum = DATASETS["invima-cum-i7cb-raxc"]
    vencidos = DATASETS["invima-cum-vencidos-vwwf-4ftk"]
    assert vencidos.socrata_id == "vwwf-4ftk"
    assert vencidos.table == "invima_cum_vencidos"
    assert vencidos.columns == cum.columns
    assert "registrosanitario" in vencidos.columns
