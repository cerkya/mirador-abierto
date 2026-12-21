import csv
import datetime
import io
import json
import re
import statistics
import sys
import urllib.parse
import urllib.request
import zipfile

BUCKET = "https://storage.googleapis.com/gtfs-estaticos/"
LISTING = "https://storage.googleapis.com/storage/v1/b/gtfs-estaticos/o"
NAME = re.compile(r"GTFS_(\d{4})(\d{2})(\d{2})\.zip")
RECENT = 10
MIN_SHARE_OF_MEDIAN = 0.8
MIN_DAYS_LEFT = 30


def latest(objects):
    """Newest daily feed whose size is not far below the recent median (a truncated upload)."""
    dated = []
    for obj in objects:
        match = NAME.fullmatch(obj.get("name", ""))
        if match:
            dated.append(("-".join(match.groups()), obj["name"], int(obj.get("size", 0))))
    if not dated:
        raise SystemExit("no GTFS_YYYYMMDD.zip found in the bucket")
    dated.sort()
    median = statistics.median(size for _, _, size in dated[-RECENT:])
    for fecha, name, size in reversed(dated):
        if size >= MIN_SHARE_OF_MEDIAN * median:
            return fecha, BUCKET + name
    raise SystemExit("every recent GTFS file is much smaller than usual")


def feed_end(zip_bytes):
    """Last service date in feed_info.txt, or in calendar.txt when feed_info has none."""
    with zipfile.ZipFile(io.BytesIO(zip_bytes)) as feed:
        names = set(feed.namelist())
        for table, column in (("feed_info.txt", "feed_end_date"), ("calendar.txt", "end_date")):
            if table not in names:
                continue
            rows = csv.DictReader(io.TextIOWrapper(feed.open(table), encoding="utf-8-sig"))
            dates = [(row.get(column) or "").strip() for row in rows]
            dates = [d for d in dates if d]
            if dates:
                return datetime.datetime.strptime(max(dates), "%Y%m%d").date()
    raise SystemExit("the feed has no feed_end_date or calendar end_date")


def check(zip_bytes, today):
    """Fail the build when the feed stops running within MIN_DAYS_LEFT days."""
    end = feed_end(zip_bytes)
    if end < today + datetime.timedelta(days=MIN_DAYS_LEFT):
        raise SystemExit(f"the feed ends on {end}, less than {MIN_DAYS_LEFT} days after {today}")
    return end


def listing():
    objects, token = [], None
    while True:
        query = {"prefix": "GTFS_", "fields": "items(name,size),nextPageToken"}
        if token:
            query["pageToken"] = token
        url = f"{LISTING}?{urllib.parse.urlencode(query)}"
        with urllib.request.urlopen(url, timeout=60) as response:
            page = json.load(response)
        objects += page.get("items", [])
        token = page.get("nextPageToken")
        if not token:
            return objects


def main(argv):
    if argv[1:2] == ["--check"]:
        with open(argv[2], "rb") as f:
            end = check(f.read(), datetime.date.today())
        print(f"feed runs until {end}", file=sys.stderr)
        return
    fecha, url = latest(listing())
    print(fecha, file=sys.stderr)
    print(url)


if __name__ == "__main__":
    main(sys.argv)
