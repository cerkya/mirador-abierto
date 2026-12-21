import re
import unicodedata

COMPANY_NIT = re.compile(r"^[89]\d{8}$")
MARKER = (
    r"(?:\bC\.?\s?[CE]\.?|\bc[eé]dulas?(?:\s+de\s+(?:ciudadan[ií]a|extranjer[ií]a))?"
    r"|\bdocumentos?(?:\s+de\s+identidad)?|\bidentificaci[oó]n|\bpasaporte|\bT\.?\s?I\.?"
    r"|\bidentificad[oa]s?\s+con\s+(?:el\s+)?(?=n[uú]mero)|\bNUIP|\bRUT|\bc\.\s?de\s?c\.?"
    r"|\bP\.?\s?P\.?\s?T\.?|\bP\.?\s?E\.?\s?P\.?)"
)
SEPARATOR = r"(?:\s*(?:Nro\.?|N\.?\s?[oº°]\.?|n[uú]mero|#|:|\.))*\s*"
NUMBER = r"(?:[A-Z]{0,3}(?:\d{1,3}(?:[., ]\d{3})+|\d{5,12})(?:-\d)?)"
NUMBERS = f"{NUMBER}(?:\\s*(?:,|y|e|/)\\s*{NUMBER})*"
ID_IN_TEXT = re.compile(f"({MARKER}{SEPARATOR}){NUMBERS}", re.IGNORECASE)
NIT_IN_TEXT = re.compile(f"(\\bNIT{SEPARATOR})({NUMBER})", re.IGNORECASE)
NAME_DASH_ID = re.compile(
    r"(\b[A-ZÁÉÍÓÚÑ]{2,}(?:\s+(?:DE|DEL|LA|LOS|LAS|Y|[A-ZÁÉÍÓÚÑ]{2,}))*\s+[-–]\s+)"
    r"(\d{1,3}(?:\.\d{3}){2,3}|\d{7,10})(?![\d.]?\d)"
)
PHONE_NUMBER = r"\+?\d(?:[ .-]?\d){5,}"
PHONE_AFTER_LABEL = re.compile(
    rf"(\b(?:tel[eé]fonos?|tels?|celulares?|cels?|m[oó]viles?)\.?\s*[:#]?\s*)({PHONE_NUMBER})",
    re.IGNORECASE,
)
EXTENSION = re.compile(r"(\bext\.?\s*[:#]?\s*)\d{1,6}\b", re.IGNORECASE)
MOBILE = re.compile(r"(?<![\d$.,-])3\d{2}[ .-]?\d{3}[ .-]?\d{4}(?![\d]|[.,]\d)")
PHONE_MASK = "[teléfono]"
MASK = "[cédula]"
EMAIL = re.compile(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)*")
EMAIL_MASK = "[correo]"
BARE_NUMBER = re.compile(r"^[\d.\s-]{5,15}$")


def company_nit(value: str | None) -> str | None:
    if not value:
        return None
    digits = re.sub(r"[.,\s]", "", value).split("-")[0]
    if len(digits) == 10 and digits[0] in "89":
        digits = digits[:9]
    return digits if COMPANY_NIT.match(digits) else None


def mask_ids_in_text(text: str | None) -> str | None:
    if not text:
        return text
    text = unicodedata.normalize("NFC", text)
    text = ID_IN_TEXT.sub(lambda m: m.group(1) + MASK, text)
    text = NIT_IN_TEXT.sub(
        lambda m: m.group(0) if company_nit(m.group(2)) else m.group(1) + MASK, text
    )
    text = NAME_DASH_ID.sub(
        lambda m: m.group(0) if company_nit(m.group(2)) else m.group(1) + MASK, text
    )
    text = PHONE_AFTER_LABEL.sub(lambda m: m.group(1) + PHONE_MASK, text)
    text = EXTENSION.sub(lambda m: m.group(1) + PHONE_MASK, text)
    text = MOBILE.sub(PHONE_MASK, text)
    return EMAIL.sub(EMAIL_MASK, text)


def person_number_as_name(value: str | None) -> bool:
    return bool(value) and bool(BARE_NUMBER.match(value)) and company_nit(value) is None


def person_number(value: str | None) -> str | None:
    if not value:
        return None
    digits = re.sub(r"[.\s]", "", value).split("-")[0]
    if re.fullmatch(r"\d{5,11}", digits) and company_nit(digits) is None:
        return digits
    return None


def remove_numbers(text: str, numbers: set[str]) -> str | None:
    plain = re.sub(r"[.\s-]", "", text)
    if plain in numbers:
        return None
    for n in numbers:
        pattern = r"(?<![\d.])" + r"\.?".join(n) + r"(?!\d)"
        text = re.sub(pattern, MASK, text)
    return text
