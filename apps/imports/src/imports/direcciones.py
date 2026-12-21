import re
import unicodedata

VIAS = {
    "CL": "Calle",
    "CLL": "Calle",
    "CALLE": "Calle",
    "CR": "Carrera",
    "CRA": "Carrera",
    "KR": "Carrera",
    "CARRERA": "Carrera",
    "AV": "Avenida",
    "AVDA": "Avenida",
    "AVENIDA": "Avenida",
    "AC": "Avenida Calle",
    "AK": "Avenida Carrera",
    "DG": "Diagonal",
    "DIAG": "Diagonal",
    "DIAGONAL": "Diagonal",
    "TV": "Transversal",
    "TRANSV": "Transversal",
    "TRANSVERSAL": "Transversal",
}
VIA_WORDS = "|".join(sorted(VIAS, key=len, reverse=True))
SECOND_VIA = "CALLE|CLL|CL|CARRERA|CRA|CR|KR"
ADDRESS = re.compile(
    rf"\b(?P<via>{VIA_WORDS})(?:\s+(?P<via2>{SECOND_VIA}))?\s+"
    r"(?P<num>\d{1,3})\s*(?P<letra>[A-Z](?![A-Z]))?\s*(?P<bis>BIS\b)?\s*"
    r"(?P<sentido>SUR|ESTE)?(?:[\s#-]|\bN\b)*"
    r"(?P<n1>\d{1,3})\s*(?P<l1>[A-Z](?![A-Z]))?\s*(?:BIS\b)?[\s-]*(?P<n2>\d{1,3})\b"
    r"(?:\s*(?P<sentido2>SUR|ESTE)\b)?"
)


def _plain(text: str) -> str:
    decomposed = unicodedata.normalize("NFD", text)
    return "".join(c for c in decomposed if unicodedata.category(c) != "Mn").upper()


def _via(first: str, second: str | None) -> str:
    name = VIAS[first]
    return f"{name} {VIAS[second]}" if second and name == "Avenida" else name


def normalizar_direccion(raw: str | None) -> str | None:
    """Rewrites a Colombian street address (`CL 45 # 12-30`) as `Calle 45 12-30`, dropping the
    unit that follows (floor, office, local). Returns None when it has no street and number."""
    if not raw:
        return None
    text = re.sub(r"\bN(?:O|[°º])(?![A-Z])\.?|[,;().]", " ", _plain(raw))
    m = ADDRESS.search(re.sub(r"\s+", " ", text))
    if not m:
        return None
    via = _via(m["via"], m["via2"])
    head = f"{via} {m['num']}{m['letra'] or ''}{' Bis' if m['bis'] else ''}"
    if m["sentido"]:
        head += f" {m['sentido'].title()}"
    placa = f"{m['n1']}{m['l1'] or ''}-{m['n2']}"
    return f"{head} {placa}{' Sur' if m['sentido2'] == 'SUR' else ' Este' if m['sentido2'] else ''}"
