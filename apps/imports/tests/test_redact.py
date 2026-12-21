import pytest

from imports.redact import company_nit, mask_ids_in_text


@pytest.mark.parametrize(
    "value",
    ["900123456", "860034313", "800.197.268", "899999001-7", " 901234567 "],
)
def test_company_nits_are_kept(value):
    assert company_nit(value) == value.strip().replace(".", "").split("-")[0]


@pytest.mark.parametrize(
    "value",
    ["79876543", "1020304050", "52123456", "123456789", "700123456", "", None, "N/A"],
)
def test_anything_that_could_be_a_persons_number_is_dropped(value):
    assert company_nit(value) is None


@pytest.mark.parametrize(
    "text, expected",
    [
        (
            "PRESTAR SERVICIOS JUAN PEREZ C.C. 1.020.304.050",
            "PRESTAR SERVICIOS JUAN PEREZ C.C. [cédula]",
        ),
        (
            "identificado con cédula de ciudadanía No. 79876543 de Bogotá",
            "identificado con cédula de ciudadanía No. [cédula] de Bogotá",
        ),
        ("CC 52123456", "CC [cédula]"),
        ("Cedula 1.000.123", "Cedula [cédula]"),
        ("documento de identidad número 1094567890", "documento de identidad número [cédula]"),
        ("C.E. 456789", "C.E. [cédula]"),
    ],
)
def test_ids_in_free_text_are_masked(text, expected):
    assert mask_ids_in_text(text) == expected


@pytest.mark.parametrize(
    "text",
    [
        "CONTRATO No. 123-2026 por valor de 45.000.000",
        "Proceso CD-SDS-1234-2026",
        "NIT 900.123.456-1",
        None,
    ],
)
def test_text_without_person_ids_is_unchanged(text):
    assert mask_ids_in_text(text) == text


@pytest.mark.parametrize(
    "text, expected",
    [
        ("notificaciones@banco.com.co", "[correo]"),
        ("Escribir a juan.perez_77@gmail.com hoy", "Escribir a [correo] hoy"),
        ("notificacionesjudiciales@andinavidasegur", "[correo]"),
        ("www.banco.com.co", "www.banco.com.co"),
    ],
)
def test_emails_in_text_are_masked(text, expected):
    assert mask_ids_in_text(text) == expected
