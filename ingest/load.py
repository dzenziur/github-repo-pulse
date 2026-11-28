"""Download GH Archive hourly files and load them into DuckDB (raw.gh_events).

Usage (through the Makefile): make load START=2026-01-15-12 HOURS=6

Files are cached in $DATA_DIR/raw and downloaded only once. Loading is idempotent
per file: rows of a file are replaced, never duplicated.
"""

import argparse
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

import duckdb

BASE_URL = "https://data.gharchive.org"
# The default urllib User-Agent is rejected by the server (HTTP 403).
USER_AGENT = "github-repo-pulse-loader"
EVENT_TYPES = ("PushEvent", "PullRequestEvent", "WatchEvent")

DDL = """
CREATE SCHEMA IF NOT EXISTS raw;
CREATE TABLE IF NOT EXISTS raw.gh_events (
    id           VARCHAR,
    type         VARCHAR,
    actor        JSON,
    repo         JSON,
    payload      JSON,
    created_at   TIMESTAMP,
    _source_file VARCHAR,
    _loaded_at   TIMESTAMP
);
"""

INSERT = """
INSERT INTO raw.gh_events
SELECT id, type, actor, repo, payload, created_at, ?, now()::TIMESTAMP
FROM read_json(
    ?,
    format = 'newline_delimited',
    columns = {
        id: 'VARCHAR', type: 'VARCHAR', actor: 'JSON', repo: 'JSON',
        payload: 'JSON', created_at: 'TIMESTAMP'
    }
)
WHERE type IN (SELECT unnest(?))
"""


def parse_start(value: str) -> datetime:
    """Parse the GH Archive hour notation 'YYYY-MM-DD-H' (UTC, hour without padding)."""
    try:
        return datetime.strptime(value, "%Y-%m-%d-%H").replace(tzinfo=timezone.utc)
    except ValueError:
        raise argparse.ArgumentTypeError(f"expected YYYY-MM-DD-H, got {value!r}")


def hour_names(start: datetime, hours: int) -> list[str]:
    """File stems for `hours` consecutive hours, e.g. '2026-01-15-12'."""
    stems = []
    for offset in range(hours):
        moment = start + timedelta(hours=offset)
        stems.append(f"{moment:%Y-%m-%d}-{moment.hour}")
    return stems


def download(stem: str, raw_dir: Path) -> tuple[Path, bool]:
    """Fetch one hourly file unless it is already cached. Returns (path, downloaded)."""
    target = raw_dir / f"{stem}.json.gz"
    if target.exists():
        return target, False
    partial = target.with_suffix(".part")
    request = urllib.request.Request(
        f"{BASE_URL}/{stem}.json.gz", headers={"User-Agent": USER_AGENT}
    )
    with urllib.request.urlopen(request, timeout=60) as response, open(partial, "wb") as out:
        while chunk := response.read(1 << 20):
            out.write(chunk)
    partial.rename(target)  # a half-downloaded file never looks complete
    return target, True


def load_file(con: duckdb.DuckDBPyConnection, path: Path) -> int:
    """Replace the rows of one source file in raw.gh_events. Returns the row count."""
    con.execute("BEGIN")
    try:
        con.execute("DELETE FROM raw.gh_events WHERE _source_file = ?", [path.name])
        con.execute(INSERT, [path.name, str(path), list(EVENT_TYPES)])
        count = con.execute(
            "SELECT count(*) FROM raw.gh_events WHERE _source_file = ?", [path.name]
        ).fetchone()[0]
        con.execute("COMMIT")
    except Exception:
        con.execute("ROLLBACK")
        raise
    return count


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--start", type=parse_start, required=True,
                        help="first hour, UTC, as YYYY-MM-DD-H (e.g. 2026-01-15-12)")
    parser.add_argument("--hours", type=int, default=6, help="number of hours (default: 6)")
    args = parser.parse_args()
    if args.hours < 1:
        parser.error("--hours must be at least 1")

    data_dir = Path(os.environ["DATA_DIR"])
    raw_dir = data_dir / "raw"
    raw_dir.mkdir(parents=True, exist_ok=True)

    con = duckdb.connect(str(data_dir / "warehouse.duckdb"))
    con.execute(DDL)

    total = 0
    for stem in hour_names(args.start, args.hours):
        try:
            path, downloaded = download(stem, raw_dir)
        except urllib.error.URLError as error:
            print(f"{stem}: download failed ({error})", file=sys.stderr)
            return 1
        rows = load_file(con, path)
        total += rows
        status = "downloaded" if downloaded else "cached"
        print(f"{path.name}: {status}, {rows} rows loaded")

    in_table = con.execute("SELECT count(*) FROM raw.gh_events").fetchone()[0]
    print(f"done: {total} rows from this run, {in_table} rows in raw.gh_events")
    return 0


if __name__ == "__main__":
    sys.exit(main())
