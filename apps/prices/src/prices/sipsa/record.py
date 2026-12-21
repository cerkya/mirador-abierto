import argparse
import sys
from datetime import datetime, timedelta
from pathlib import Path

from ..corabastos.calendar import BOGOTA
from .client import download
from .parse import parse_response


def main(argv: list[str] | None = None, fetch=download) -> int:
    ap = argparse.ArgumentParser(
        prog="python -m prices.sipsa.record",
        description="Save DANE's SIPSA response for python -m prices.sipsa --xml.",
    )
    ap.add_argument("out", type=Path, help="XML file to write")
    ap.add_argument("--days", type=int, default=14)
    args = ap.parse_args(argv)
    try:
        fetch(args.out)
        since = datetime.now(BOGOTA).date() - timedelta(days=args.days)
        rows = sum(1 for _ in parse_response(args.out, since=since))
    except Exception as e:
        args.out.unlink(missing_ok=True)
        print(f"sipsa: record failed: {type(e).__name__}: {e}", file=sys.stderr)
        return 1
    print(
        f"sipsa: recorded {args.out.stat().st_size} bytes, {rows} rows from the last"
        f" {args.days} days"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
