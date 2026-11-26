#!/bin/sh
# Shows that the data tests can fail.
#
# Works on a throwaway copy of the database (/data/scratch): it breaks the copy on purpose,
# runs the tests with --store-failures and prints the rows dbt kept for each failing test.
# The real database in /data is not touched.
set -eu

export DATA_DIR=/data/scratch
rm -rf "$DATA_DIR"
mkdir -p "$DATA_DIR"
cp /data/warehouse.duckdb "$DATA_DIR/warehouse.duckdb"

echo "== Breaking the copy of raw.gh_events"
python - <<'PY'
import duckdb

con = duckdb.connect("/data/scratch/warehouse.duckdb")

# 1. A whole hour is missing, as if one archive file was lost.
con.execute("""
    DELETE FROM raw.gh_events
    WHERE created_at >= '2026-01-15 14:00' AND created_at < '2026-01-15 15:00'
""")
# 2. Three push events lost their actor.
con.execute("""
    UPDATE raw.gh_events SET actor = NULL
    WHERE id IN (SELECT id FROM raw.gh_events WHERE type = 'PushEvent' LIMIT 3)
""")
# 3. Two watch events carry an action that GitHub does not use for stars.
con.execute("""
    UPDATE raw.gh_events SET payload = '{"action": "unstarted"}'
    WHERE id IN (SELECT id FROM raw.gh_events WHERE type = 'WatchEvent' LIMIT 2)
""")
# 4. One pull request event has a new, unknown action (this test only warns).
con.execute("""
    UPDATE raw.gh_events SET payload = json_merge_patch(payload, '{"action": "quarantined"}')
    WHERE id IN (SELECT id FROM raw.gh_events WHERE type = 'PullRequestEvent' LIMIT 1)
""")
print("done")
PY

echo
echo "== dbt test --store-failures (only failures and warnings are shown)"
dbt test --store-failures 2>&1 | grep -E "FAIL|WARN|Found|Done" || true

echo
echo "== Rows stored by dbt in schema dbt_test__audit (first 3 per test)"
python - <<'PY'
import duckdb

con = duckdb.connect("/data/scratch/warehouse.duckdb", read_only=True)
tables = [r[0] for r in con.execute(
    "SELECT table_name FROM information_schema.tables "
    "WHERE table_schema = 'dbt_test__audit' ORDER BY 1"
).fetchall()]
stored = 0
for table in tables:
    total = con.execute(f'SELECT count(*) FROM dbt_test__audit."{table}"').fetchone()[0]
    if total == 0:
        continue  # the test passed, so there is nothing to show
    stored += 1
    print(f"\n-- {table}: {total} row(s)")
    result = con.execute(f'SELECT * FROM dbt_test__audit."{table}" LIMIT 3')
    columns = [d[0] for d in result.description]
    for row in result.fetchall():
        print("  ", dict(zip(columns, (str(v)[:40] for v in row))))
print(f"\n{stored} of {len(tables)} tests stored failing rows; the rest passed and stored nothing.")
PY

rm -rf "$DATA_DIR"
echo
echo "== Throwaway copy removed"
