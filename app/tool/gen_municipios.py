import csv, json, sys

SRC, OUT = sys.argv[1], sys.argv[2]

CONSULTA = {
    "05042": "Santafé de Antioquia", "05237": "Don Matías", "05647": "San Andrés",
    "05664": "San Pedro", "05674": "San Vicente", "11001": "Bogotá",
    "13001": "Cartagena", "13468": "Mompós", "15332": "Güicán", "19418": "López",
    "19548": "Piendamó", "19760": "Sotará", "20443": "Manaure", "23586": "Purísima",
    "23670": "San Andrés Sotavento", "25662": "San Juan de Río Seco",
    "47161": "Cerro San Antonio", "47170": "Chibolo", "52224": "Cuaspud",
    "52835": "Tumaco", "54001": "Cúcuta", "70742": "Sincé", "70823": "Tolú Viejo",
    "73443": "Mariquita", "76001": "Cali", "86573": "Leguízamo",
    "94343": "Barranco Minas", "97777": "Papunaua",
}
MINUSCULAS = {"de", "del", "la", "las", "los", "y", "e", "el"}


def titulo(texto):
    palabras = []
    for i, p in enumerate(texto.lower().split(" ")):
        if "." in p:
            palabras.append(p.upper())
        elif i > 0 and p in MINUSCULAS:
            palabras.append(p)
        else:
            palabras.append(p[:1].upper() + p[1:])
    return " ".join(palabras)


filas = []
with open(SRC, encoding="utf-8") as f:
    for r in csv.DictReader(f):
        codigo = r["cod_mpio"]
        nombre = titulo(r["nom_mpio"])
        fila = [
            codigo,
            nombre,
            titulo(r["dpto"]),
            round(float(r["latitud"].replace(",", ".")), 5),
            round(float(r["longitud"].replace(",", ".")), 5),
        ]
        if codigo in CONSULTA:
            fila.append(CONSULTA[codigo])
        filas.append(fila)
filas.sort(key=lambda f: f[0])
with open(OUT, "w", encoding="utf-8") as f:
    f.write("[\n")
    f.write(",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in filas))
    f.write("\n]\n")
print(len(filas))
