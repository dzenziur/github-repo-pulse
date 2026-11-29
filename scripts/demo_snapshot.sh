#!/bin/sh
# Shows how the snapshot snap_repo_names builds history.
#
# A snapshot only records changes between runs, so the demo loads the default six hours in two
# steps on a throwaway database (/data/scratch-snapshot): hours 12-14, snapshot, then hours
# 15-17, snapshot again. Repositories renamed between the two steps get a second row.
# Downloaded archive files are reused from /data/raw; the real database is not touched.
set -eu

# `dbt snapshot` does not build the views it reads, so they are rebuilt first. In the full
# pipeline `dbt build` handles that order itself.
run_snapshot() {
    dbt run --select +int_gh__repo_current_name 2>&1 | grep -E "ERROR|Done" || true
    dbt snapshot 2>&1 | grep -E "snapshotting|ERROR|Done" || true
}

export DATA_DIR=/data/scratch-snapshot
rm -rf "$DATA_DIR"
mkdir -p "$DATA_DIR"
ln -s /data/raw "$DATA_DIR/raw"

report() {
python - "$1" <<'PY'
import sys

import duckdb

con = duckdb.connect("/data/scratch-snapshot/warehouse.duckdb", read_only=True)
total, repos, renamed, open_rows = con.execute("""
    SELECT count(*), count(DISTINCT repo_id),
           count(DISTINCT repo_id) FILTER (WHERE repo_id IN (
               SELECT repo_id FROM snapshots.snap_repo_names GROUP BY repo_id HAVING count(*) > 1)),
           count(*) FILTER (WHERE dbt_valid_to IS NULL)
    FROM snapshots.snap_repo_names
""").fetchone()
print(f"{sys.argv[1]}: {total} rows, {repos} repositories, {open_rows} current rows, "
      f"{renamed} repositories with more than one name")
PY
}

echo "== Step 1: load hours 12-14, then run the snapshot"
python ingest/load.py --start 2026-01-15-12 --hours 3
run_snapshot
report "after step 1"

echo
echo "== A second snapshot run without new data changes nothing"
run_snapshot
report "after a repeat run"

echo
echo "== Step 2: load hours 15-17, then run the snapshot again"
python ingest/load.py --start 2026-01-15-15 --hours 3
run_snapshot
report "after step 2"

echo
echo "== Repositories whose name changed between the two steps (first 5)"
python - <<'PY'
import duckdb

con = duckdb.connect("/data/scratch-snapshot/warehouse.duckdb", read_only=True)
rows = con.execute("""
    SELECT repo_id, repo_name, dbt_valid_from, dbt_valid_to
    FROM snapshots.snap_repo_names
    WHERE repo_id IN (SELECT repo_id FROM snapshots.snap_repo_names GROUP BY repo_id HAVING count(*) > 1)
    ORDER BY repo_id, dbt_valid_from
    LIMIT 10
""").fetchall()
for repo_id, name, valid_from, valid_to in rows:
    print(f"  {repo_id}  {name[:34]:34}  {str(valid_from)[:19]} -> {str(valid_to)[:19] if valid_to else 'current'}")
PY

echo
echo "== Tests on the snapshot"
dbt test --select snap_repo_names assert_repo_name_history_is_consistent 2>&1 | grep -E "PASS|FAIL|ERROR|Done"

rm -rf "$DATA_DIR"
echo
echo "== Throwaway database removed"
