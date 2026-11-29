"""Exports the data the dashboard shows to Parquet files in $DATA_DIR/export.

The dashboard is a static site: the browser reads these files with its own DuckDB, so it never
touches the warehouse. Only small, report-sized tables are exported (the full facts and the whole
name history stay in the database). A marker file `_ready` is written last; the dashboard service
waits for it, so it never builds from a half-written export.

Run it with `make export` after `make dbt-build`.
"""
import os
from datetime import datetime, timezone
from pathlib import Path

import duckdb

DATA_DIR = Path(os.environ.get("DATA_DIR", "/data"))

# Output file name (without .parquet) -> query. Each query is one table shown on a dashboard page.
EXPORTS = {
    "overview": """
        select
            (select count(*) from marts.fct_events) as events,
            (select count(*) from marts.dim_repo) as repositories,
            (select count(*) from marts.dim_actor) as actors,
            (select count(*) from marts.fct_pull_requests) as pull_requests,
            (select min(created_at) from marts.fct_events) as first_event_at,
            (select max(created_at) from marts.fct_events) as last_event_at
    """,
    "hourly_activity": """
        select * from marts.rpt_hourly_activity
        order by event_hour, event_type
    """,
    "repo_attention": """
        select * from marts.rpt_repo_attention_hourly
        order by event_hour, star_rank, repo_id
    """,
    "pr_health": """
        select * from marts.rpt_pr_health
        order by pull_requests desc, repo_id
    """,
    "activity_concentration": """
        select * from marts.rpt_activity_concentration
        order by event_type, top_n
    """,
    # Only the tracked repositories: a handful of well-known repos to compare side by side.
    "tracked_repo_activity": """
        select
            repo.repo_name,
            repo.tracked_category as category,
            activity.event_hour,
            activity.total_events,
            activity.push_events,
            activity.pull_request_events,
            activity.star_events,
            activity.distinct_actors,
            activity.bot_events
        from marts.fct_repo_activity_hourly as activity
        inner join marts.dim_repo as repo
            on activity.repo_id = repo.repo_id
        where repo.is_tracked
        order by repo.repo_name, activity.event_hour
    """,
    # Only repositories with more than one name: the rest of the snapshot is one row each.
    "name_history": """
        select repo_id, repo_name, dbt_valid_from, dbt_valid_to
        from snapshots.snap_repo_names
        where repo_id in (
            select repo_id from snapshots.snap_repo_names group by repo_id having count(*) > 1
        )
        order by repo_id, dbt_valid_from
    """,
    "name_history_summary": """
        with per_repo as (
            select repo_id, count(*) as versions
            from snapshots.snap_repo_names
            group by repo_id
        )
        select
            count(*) as repositories,
            count(*) filter (where versions > 1) as renamed_repositories,
            coalesce(sum(versions), 0) as versions
        from per_repo
    """,
}

MARKER = "_ready"


def export_all(con, out_dir):
    """Writes one Parquet file per entry of EXPORTS and returns {name: row count}."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    counts = {}
    for name, query in EXPORTS.items():
        path = out_dir / f"{name}.parquet"
        con.execute(f"copy ({query}) to '{path.as_posix()}' (format parquet)")
        counts[name] = con.execute(f"select count(*) from read_parquet('{path.as_posix()}')").fetchone()[0]
    return counts


def publish(con, out_dir):
    """Replaces the export: removes the marker and old files, exports, then writes the marker."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / MARKER).unlink(missing_ok=True)
    for old in out_dir.glob("*.parquet"):
        old.unlink()
    counts = export_all(con, out_dir)
    (out_dir / MARKER).write_text(datetime.now(timezone.utc).isoformat() + "\n")
    return counts


def main():
    out_dir = DATA_DIR / "export"
    con = duckdb.connect(str(DATA_DIR / "warehouse.duckdb"), read_only=True)
    counts = publish(con, out_dir)
    print(f"Exported {len(counts)} files to {out_dir}")
    for name, rows in counts.items():
        size = (out_dir / f"{name}.parquet").stat().st_size
        print(f"  {name:24} {rows:>7,} rows  {size / 1024:>7.1f} KiB")


if __name__ == "__main__":
    main()
