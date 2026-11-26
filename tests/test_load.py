import gzip
import json
from datetime import datetime, timezone

import duckdb
import pytest

from ingest import load


def make_event(event_id, event_type, created_at="2026-01-15T12:00:01Z"):
    return {
        "id": event_id,
        "type": event_type,
        "actor": {"id": 1, "login": "octocat"},
        "repo": {"id": 2, "name": "octocat/hello"},
        "payload": {"action": "started"},
        "public": True,
        "created_at": created_at,
    }


@pytest.fixture
def source_file(tmp_path):
    """A small hourly file: three tracked events and one ignored type."""
    events = [
        make_event("1", "PushEvent"),
        make_event("2", "WatchEvent"),
        make_event("3", "PullRequestEvent"),
        make_event("4", "ForkEvent"),
    ]
    path = tmp_path / "2026-01-15-12.json.gz"
    with gzip.open(path, "wt") as f:
        f.write("\n".join(json.dumps(e) for e in events) + "\n")
    return path


@pytest.fixture
def con():
    connection = duckdb.connect(":memory:")
    connection.execute(load.DDL)
    return connection


def test_hour_names_have_unpadded_hours_and_cross_midnight():
    start = datetime(2026, 1, 15, 22, tzinfo=timezone.utc)
    assert load.hour_names(start, 4) == [
        "2026-01-15-22",
        "2026-01-15-23",
        "2026-01-16-0",
        "2026-01-16-1",
    ]


def test_load_keeps_only_tracked_event_types(con, source_file):
    assert load.load_file(con, source_file) == 3
    types = {r[0] for r in con.execute("SELECT type FROM raw.gh_events").fetchall()}
    assert types == {"PushEvent", "WatchEvent", "PullRequestEvent"}


def test_load_is_idempotent(con, source_file):
    first = load.load_file(con, source_file)
    second = load.load_file(con, source_file)
    total = con.execute("SELECT count(*) FROM raw.gh_events").fetchone()[0]
    assert first == second == total == 3


def test_reloading_one_file_leaves_other_files_untouched(con, source_file, tmp_path):
    other = tmp_path / "2026-01-15-13.json.gz"
    with gzip.open(other, "wt") as f:
        f.write(json.dumps(make_event("9", "PushEvent")) + "\n")
    load.load_file(con, source_file)
    load.load_file(con, other)
    load.load_file(con, source_file)
    counts = dict(
        con.execute(
            "SELECT _source_file, count(*) FROM raw.gh_events GROUP BY 1"
        ).fetchall()
    )
    assert counts == {source_file.name: 3, other.name: 1}


def test_loaded_rows_are_typed_and_traceable(con, source_file):
    load.load_file(con, source_file)
    created_at, source, loaded_at = con.execute(
        "SELECT created_at, _source_file, _loaded_at FROM raw.gh_events WHERE id = '1'"
    ).fetchone()
    assert created_at == datetime(2026, 1, 15, 12, 0, 1)
    assert source == source_file.name
    assert loaded_at is not None


def test_cached_file_is_not_downloaded_again(tmp_path):
    cached = tmp_path / "2026-01-15-12.json.gz"
    cached.write_bytes(b"already here")
    path, downloaded = load.download("2026-01-15-12", tmp_path)
    assert path == cached
    assert downloaded is False
    assert cached.read_bytes() == b"already here"
