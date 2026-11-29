#!/bin/sh
# The whole pipeline in one command: load -> build and test -> export -> documentation site.
# The dashboard service (docker-compose.yml) waits for the export and then builds its site.
#
# Safe to run again: cached archive files are not downloaded twice, a load replaces the rows of
# each file, and the incremental models only process rows loaded since the last build.
# The window comes from START and HOURS (UTC); the defaults match `make load`.
set -eu

# The dashboard service waits for this marker; remove the one from the previous run first.
rm -f "${DATA_DIR:-/data}/export/_ready"

echo "== 1/5 Load GH Archive files into DuckDB"
python ingest/load.py --start "${START:-2026-01-15-12}" --hours "${HOURS:-6}"

echo
echo "== 2/5 Install dbt packages"
dbt deps

echo
echo "== 3/5 Build and test the models"
dbt build

echo
echo "== 4/5 Export the report data for the dashboard"
python scripts/export_dashboard_data.py

echo
echo "== 5/5 Generate and serve the documentation"
dbt docs generate
echo "Documentation (lineage graph, models, tests): http://localhost:8080"
echo "Dashboard (ready a little later, after its build): http://localhost:3000"
exec dbt docs serve --host 0.0.0.0 --port 8080 --no-browser
