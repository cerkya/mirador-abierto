import datetime
import io
import zipfile

import pytest

from latest_gtfs import check, latest

BUCKET = "https://storage.googleapis.com/gtfs-estaticos/"


def obj(name, size=115_000_000):
    return {"name": name, "size": str(size)}


def feed(**tables):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as z:
        for name, text in tables.items():
            z.writestr(f"{name}.txt", text)
    return out.getvalue()


def test_picks_the_newest_daily_feed():
    objects = [obj("GTFS_20261027.zip"), obj("GTFS_20261209.zip"), obj("GTFS_20261207.zip")]
    assert latest(objects) == ("2026-12-09", BUCKET + "GTFS_20261209.zip")


def test_skips_a_newest_file_much_smaller_than_usual():
    objects = [obj(f"GTFS_202612{d:02d}.zip") for d in range(1, 8)]
    objects.append(obj("GTFS_20261208.zip", 72_480_680))
    assert latest(objects) == ("2026-12-07", BUCKET + "GTFS_20261207.zip")


def test_ignores_other_names_in_the_bucket():
    objects = [
        obj("GTFS-2027-01-01.zip"),
        obj("GTFS_20270101.zip.tmp"),
        obj("paraderos.zip"),
        obj("GTFS_20261013.zip"),
    ]
    assert latest(objects) == ("2026-10-13", BUCKET + "GTFS_20261013.zip")


def test_fails_when_no_feed_is_listed():
    with pytest.raises(SystemExit, match="no GTFS"):
        latest([obj("otra-cosa.zip")])


def test_check_accepts_a_feed_running_past_thirty_days():
    zip_bytes = feed(feed_info="feed_publisher_name,feed_end_date\nTM,20271231\n")
    assert check(zip_bytes, datetime.date(2026, 12, 9)) == datetime.date(2027, 12, 31)


def test_check_rejects_the_feed_that_ends_on_new_years_eve():
    zip_bytes = feed(feed_info="feed_publisher_name,feed_end_date\nTM,20261231\n")
    with pytest.raises(SystemExit, match="ends on 2026-12-31"):
        check(zip_bytes, datetime.date(2026, 12, 9))


def test_check_falls_back_to_the_calendar():
    zip_bytes = feed(
        calendar="﻿service_id,start_date,end_date\nA,20260101,20270630\nB,20260101,20261231\n"
    )
    assert check(zip_bytes, datetime.date(2026, 12, 9)) == datetime.date(2027, 6, 30)


def test_check_fails_without_any_end_date():
    with pytest.raises(SystemExit, match="no feed_end_date"):
        check(feed(agency="agency_name\nTM\n"), datetime.date(2026, 12, 9))


def test_check_boundary_is_thirty_days():
    today = datetime.date(2026, 12, 9)
    ok = feed(feed_info="feed_publisher_name,feed_end_date\nTM,20270108\n")
    assert check(ok, today) == datetime.date(2027, 1, 8)
    short = feed(feed_info="feed_publisher_name,feed_end_date\nTM,20270107\n")
    with pytest.raises(SystemExit, match="ends on 2027-01-07, less than 30 days after 2026-12-09"):
        check(short, today)


def test_check_reads_a_feed_info_row_missing_the_end_cell_as_no_date():
    zip_bytes = feed(
        feed_info="feed_publisher_name,feed_end_date\nTM\n",
        calendar="service_id,start_date,end_date\nA,20260101,20271231\n",
    )
    assert check(zip_bytes, datetime.date(2026, 12, 9)) == datetime.date(2027, 12, 31)
