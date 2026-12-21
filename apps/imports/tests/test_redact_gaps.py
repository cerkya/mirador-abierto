import re
import unicodedata

import httpx
import pytest

from imports.datasets import DATASETS
from imports.redact import company_nit, mask_ids_in_text
from imports.runner import import_dataset


@pytest.mark.parametrize(
    "text",
    [
        "identificado con NIT 79123456-2",
        "NIT. 1020304050-1",
        "C.C. 79 123 456",
        "C.C. No.: 79123456",
        "cédulas de ciudadanía 79123456 y 80123456",
        "T.I. 1020304050",
        "identificación No. 79123456",
        "C.C. No. 79,123,456",
        "pasaporte AB123456 y cédula 79123456-5",
        unicodedata.normalize("NFD", "cédula 79123456"),
    ],
)
def test_person_id_forms_are_masked(text):
    digits = re.sub(r"[^\d]", "", mask_ids_in_text(text))
    for n in ("79123456", "80123456", "1020304050"):
        assert n not in digits
    assert "[cédula]" in mask_ids_in_text(text)


def test_a_company_nit_in_text_is_kept():
    assert mask_ids_in_text("CONTRATISTA NIT 900.123.456-1") == "CONTRATISTA NIT 900.123.456-1"


def test_company_nit_with_dv_glued_is_kept():
    assert company_nit("9001234561") == "900123456"


def test_natural_person_label_with_padding():
    d = DATASETS["rues-c82u-588k"]
    row = {":id": "1", "nit": "900123456", "organizacion_juridica": "Persona Natural "}
    assert d.transform(row)["nit"] is None


def test_amount_equal_to_a_personal_number_survives():
    d = DATASETS["secop-ii-jbjy-vk9h"]
    row = {
        ":id": "1",
        "valor_del_contrato": "12345678",
        "tipodocproveedor": "CC",
        "documento_proveedor": "12345678",
    }
    assert d.transform(row)["valor_del_contrato"] == "12345678"


def test_any_failure_is_recorded_as_a_failed_run():
    class Store:
        runs = []

        def get_watermark(self, s):
            return None

        def upsert(self, ds, rows):
            raise RuntimeError("db gone")

        def start_run(self, source_id):
            return 1

        def finish_run(self, run_id, status, rows=None, error=None):
            self.runs.append(status)

        def get_checkpoint(self, source_id):
            return None

    def ok(request):
        return httpx.Response(200, json=[{":id": "a", ":updated_at": "2026-11-27T00:00:00Z"}])

    store = Store()
    client = httpx.Client(transport=httpx.MockTransport(ok))
    assert import_dataset(DATASETS["secop-multas-it5q-hg94"], store, client, None) is None
    assert store.runs == ["failed"]


@pytest.mark.parametrize(
    "text",
    [
        "Cédula de Ciudadanía Nro. 79123456",
        "CC N.o 79123456",
        "documento No. 79123456",
        "identificado con el número 79123456",
        "NUIP 1023456789",
        "RUT 79123456-1",
        "con c. de c. 79123456",
        "JUAN PEREZ - 79123456",
        "MARIA DE LOS ANGELES GOMEZ – 79.123.456",
    ],
)
def test_more_id_shapes_are_masked(text):
    masked = mask_ids_in_text(text)
    assert not re.search(r"\d{5}", re.sub(r"[.\s]", "", masked))
    assert "[cédula]" in masked


def test_masked_id_keeps_the_surrounding_text():
    assert (
        mask_ids_in_text("supervisor con c. de c. 79123456 del contrato")
        == "supervisor con c. de c. [cédula] del contrato"
    )


@pytest.mark.parametrize(
    "text,left_over",
    [
        ("contacto celular 3001234567", "contacto celular [teléfono]"),
        ("llamar al 3001234567 hoy", "llamar al [teléfono] hoy"),
        ("llamar al 300 123 4567 hoy", "llamar al [teléfono] hoy"),
        ("tel. 6012345678 ext 12", "tel. [teléfono] ext [teléfono]"),
        ("Teléfono: 601 234 5678", "Teléfono: [teléfono]"),
        ("móvil 3101234567.", "móvil [teléfono]."),
        ("Cel. 3101234567 y tel 2345678", "Cel. [teléfono] y tel [teléfono]"),
    ],
)
def test_phone_numbers_are_masked(text, left_over):
    assert mask_ids_in_text(text) == left_over


@pytest.mark.parametrize(
    "text",
    [
        "valor del contrato $ 3.000.000.000",
        "valor de $3000000000 pesos",
        "valor total 12345678 pesos",
        "adición de 1.500.000 en 2024",
        "vigencia 2023 a 2025",
        "contrato CO1.PCCNTR.1234567 de obra",
        "CONSORCIO VIAS SAS NIT 900.123.456-1",
        "CONTRATISTA NIT 900123456 - OBRA CIVIL",
        "celebración de la feria 2025",
        "hotel 12345 y extensión de 6 meses",
        "CONSTRUCTORA ABC - 900123456",
    ],
)
def test_money_years_contract_ids_and_company_nits_survive(text):
    assert mask_ids_in_text(text) == unicodedata.normalize("NFC", text)


@pytest.mark.parametrize(
    "organizacion,kept",
    [
        ("SOCIEDADES POR ACCIONES SIMPLIFICADAS SAS", "900123456"),
        ("sociedad limitada ", "900123456"),
        ("EMPRESAS UNIPERSONALES", "900123456"),
        ("FUNDACIONES", "900123456"),
        ("PERSONA NATURAL", None),
        ("", None),
        (None, None),
        ("ALGO NUEVO NO LISTADO", None),
    ],
)
def test_rues_keeps_a_nit_only_for_listed_company_types(organizacion, kept):
    d = DATASETS["rues-c82u-588k"]
    row = {
        ":id": "1",
        "nit": "900123456",
        "digito_verificacion": "1",
        "organizacion_juridica": organizacion,
    }
    out = d.transform(row)
    assert out["nit"] == kept
    assert out["digito_verificacion"] == ("1" if kept else None)


def test_rues_row_with_blank_type_and_cedula_shaped_nit_loses_it():
    d = DATASETS["rues-c82u-588k"]
    row = {":id": "1", "nit": "801234567", "organizacion_juridica": ""}
    assert d.transform(row)["nit"] is None
