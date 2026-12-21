import json
import os
from pathlib import Path

import psycopg
import pytest

ADMIN = os.environ.get("TEST_DATABASE_URL", "")
URL = ADMIN.rsplit("/", 1)[0] + "/mirador_imports_test"
DRIZZLE = Path(__file__).parents[2] / "api" / "drizzle"


@pytest.fixture(scope="session")
def conn():
    if not ADMIN:
        pytest.fail(
            "TEST_DATABASE_URL is unset: run these tests with scripts/with-db.sh (pnpm check does)"
        )
    with psycopg.connect(ADMIN, autocommit=True) as admin:
        admin.execute("drop database if exists mirador_imports_test with (force)")
        admin.execute("create database mirador_imports_test")
    journal = json.loads((DRIZZLE / "meta" / "_journal.json").read_text())
    with psycopg.connect(URL, autocommit=True) as c:
        for entry in journal["entries"]:
            for stmt in (
                (DRIZZLE / f"{entry['tag']}.sql").read_text().split("--> statement-breakpoint")
            ):
                c.execute(stmt)
        yield c
