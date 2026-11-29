import duckdb
import pytest

from scripts import export_dashboard_data as export

# Only the columns the export queries read; the report tables are copied as they are.
SETUP = """
    create schema marts;
    create schema snapshots;

    create table marts.fct_events as
        select * from (values
            (1, timestamp '2026-01-15 12:00:00'),
            (2, timestamp '2026-01-15 13:30:00')
        ) as t(event_id, created_at);
    create table marts.dim_repo as
        select * from (values
            (10, 'octo/tracked', true, 'language'),
            (20, 'someone/other', false, null)
        ) as t(repo_id, repo_name, is_tracked, tracked_category);
    create table marts.dim_actor as select 1 as actor_id;
    create table marts.fct_pull_requests as select 1 as pull_request_id;
    create table marts.fct_repo_activity_hourly as
        select * from (values
            (10, timestamp '2026-01-15 12:00:00', 5, 3, 1, 1, 2, 0),
            (20, timestamp '2026-01-15 12:00:00', 9, 9, 0, 0, 1, 1)
        ) as t(repo_id, event_hour, total_events, push_events, pull_request_events,
               star_events, distinct_actors, bot_events);

    create table marts.rpt_hourly_activity as select timestamp '2026-01-15 12:00:00' as event_hour,
        'PushEvent' as event_type, 12 as events;
    create table marts.rpt_repo_attention_hourly as select timestamp '2026-01-15 12:00:00' as event_hour,
        1 as star_rank, 10 as repo_id;
    create table marts.rpt_pr_health as select 10 as repo_id, 7 as pull_requests;
    create table marts.rpt_activity_concentration as select 'PushEvent' as event_type, 10 as top_n;

    create table snapshots.snap_repo_names as
        select * from (values
            (10, 'octo/old', timestamp '2026-01-15 12:00:00', timestamp '2026-01-15 14:00:00'),
            (10, 'octo/new', timestamp '2026-01-15 14:00:00', null),
            (20, 'someone/other', timestamp '2026-01-15 12:00:00', null)
        ) as t(repo_id, repo_name, dbt_valid_from, dbt_valid_to);
"""


@pytest.fixture
def con():
    connection = duckdb.connect(":memory:")
    connection.execute(SETUP)
    return connection


def read(path, query):
    return duckdb.sql(query.format(path=path.as_posix())).fetchall()


def test_publish_writes_every_file_and_the_marker(con, tmp_path):
    counts = export.publish(con, tmp_path)
    assert set(counts) == set(export.EXPORTS)
    for name in export.EXPORTS:
        assert (tmp_path / f"{name}.parquet").exists()
    assert (tmp_path / export.MARKER).exists()


def test_overview_counts_the_facts(con, tmp_path):
    export.publish(con, tmp_path)
    row = read(tmp_path / "overview.parquet", "select events, repositories, actors, pull_requests from '{path}'")
    assert row == [(2, 2, 1, 1)]


def test_tracked_activity_keeps_only_tracked_repositories(con, tmp_path):
    export.publish(con, tmp_path)
    rows = read(tmp_path / "tracked_repo_activity.parquet", "select repo_name, category, total_events from '{path}'")
    assert rows == [("octo/tracked", "language", 5)]


def test_name_history_keeps_only_repositories_with_more_than_one_name(con, tmp_path):
    export.publish(con, tmp_path)
    rows = read(tmp_path / "name_history.parquet", "select repo_id, repo_name from '{path}' order by dbt_valid_from")
    assert rows == [(10, "octo/old"), (10, "octo/new")]
    summary = read(tmp_path / "name_history_summary.parquet", "select repositories, renamed_repositories, versions from '{path}'")
    assert summary == [(2, 1, 3)]


def test_publish_replaces_files_of_an_earlier_export(con, tmp_path):
    (tmp_path / "stale.parquet").write_bytes(b"old")
    export.publish(con, tmp_path)
    assert not (tmp_path / "stale.parquet").exists()
