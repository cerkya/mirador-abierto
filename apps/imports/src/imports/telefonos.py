import re

SEPARATOR = re.compile(r"[/,;]|\s+y\s+|\s-\s|-(?=\d{7})")
EXTENSION = re.compile(r"\b(?:ext|extension|extensión)\b.*$", re.IGNORECASE)
BOGOTA_AREA = "601"


def _dialable(digits: str, bogota: bool) -> str | None:
    if len(set(digits)) < 3:
        return None
    if digits.startswith("00"):
        digits = digits[2:]
    if digits.startswith("57") and len(digits) in (10, 12):
        digits = digits[2:]
    if re.fullmatch(r"3\d{9}", digits) or re.fullmatch(r"60[1-8]\d{7}", digits):
        return digits
    if re.fullmatch(r"018000\d{6}", digits):
        return digits
    if re.fullmatch(r"[1-8]\d{7}", digits):
        return f"60{digits}"
    if re.fullmatch(r"[2-8]\d{6}", digits) and bogota:
        return f"{BOGOTA_AREA}{digits}"
    return None


def telefono_marcable(raw: str | None, bogota: bool) -> str | None:
    """Returns the first number in a REPS phone field that a phone can dial as it is
    (mobile, landline with area code, or a toll-free line), or None."""
    if not raw:
        return None
    text = EXTENSION.sub("", raw)
    candidates = [text, *SEPARATOR.split(text)]
    for candidate in candidates:
        digits = re.sub(r"\D", "", candidate)
        if (number := _dialable(digits, bogota)) is not None:
            return number
    return None
