import shutil
from collections.abc import Callable
from pathlib import Path

import httpx

ENDPOINT = "https://appweb.dane.gov.co/sipsaWS/SrvSipsaUpraBeanService"
ENVELOPE = (
    '<soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope"'
    ' xmlns:ser="http://servicios.sipsa.co.gov.dane/">'
    "<soap:Header/><soap:Body><ser:promediosSipsaParcial/></soap:Body></soap:Envelope>"
)
HEADERS = {
    "Content-Type": "application/soap+xml; charset=utf-8",
    "User-Agent": "Mirador/0.1 (+https://cerkya.com)",
}


def download(path: Path | str, client: httpx.Client | None = None) -> None:
    c = client or httpx.Client(timeout=httpx.Timeout(30, read=600))
    with c, c.stream("POST", ENDPOINT, content=ENVELOPE, headers=HEADERS) as r:
        r.raise_for_status()
        with open(path, "wb") as f:
            for chunk in r.iter_bytes():
                f.write(chunk)


def from_file(src: Path | str) -> Callable[[Path | str], None]:
    def copy(path: Path | str) -> None:
        shutil.copyfile(src, path)

    return copy
