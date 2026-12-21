import pytest

from imports.direcciones import normalizar_direccion


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("CL 45 # 12-30", "Calle 45 12-30"),
        ("CRA 14 # 79 - 45", "Carrera 14 79-45"),
        ("KR 16 # 82 74 CS 205", "Carrera 16 82-74"),
        ("Cra. 19 C No. 90-14  Consultorio 505", "Carrera 19C 90-14"),
        ("AC 24 43A-34", "Avenida Calle 24 43A-34"),
        ("AK 68 # 22-10", "Avenida Carrera 68 22-10"),
        ("Avenida Carrera 15 # 122 - 35 Consultorio 408", "Avenida Carrera 15 122-35"),
        ("AV. CALLE 26 # 59-51 Torre 2", "Avenida Calle 26 59-51"),
        ("DG 40 SUR 12-30", "Diagonal 40 Sur 12-30"),
        ("TV 93 # 53-32", "Transversal 93 53-32"),
        ("CALLE 69 A BIS # 90 - 67 PISO 1", "Calle 69A Bis 90-67"),
        ("CRA 34B # 38 -82 SUR PISO 1", "Carrera 34B 38-82 Sur"),
        ("CL 18 # 77 51/67 OF 403 y 412", "Calle 18 77-51"),
        ("CR 58 D N° 146-51 LOCAL 253 B", "Carrera 58D 146-51"),
        ("CALLE 65 SUR N 78H-51 LC 3-14", "Calle 65 Sur 78H-51"),
        ("CARRERA 9 # 81-25 LOCAL 1 PISO 1 y 2", "Carrera 9 81-25"),
    ],
)
def test_a_colombian_street_address_is_rewritten_for_the_geocoder(raw, expected):
    assert normalizar_direccion(raw) == expected


@pytest.mark.parametrize("raw", [None, "", "VEREDA LA PALMA KM 4", "SIN DIRECCION", "0"])
def test_an_address_without_a_street_and_number_is_not_looked_up(raw):
    assert normalizar_direccion(raw) is None
