#!/bin/sh
# The whole pipeline in one command: load -> build and test -> documentation site.
#
# Safe to run again: cached archive files are not downloaded twice, a load replaces the rows of
# each file, and the incremental models only process rows loaded since the last build.
# The window comes from START and HOURS (UTC); the defaults match `make load`.
set -eu

echo "== 1/4 Load GH Archive files into DuckDB"
python ingest/load.py --start "${START:-2026-01-15-12}" --hours "${HOURS:-6}"

echo
echo "== 2/4 Install dbt packages"
dbt deps

echo
echo "== 3/4 Build and test the models"
dbt build

echo
echo "== 4/4 Generate and serve the documentation"
dbt docs generate
echo "Documentation (lineage graph, models, tests): http://localhost:8080"
exec dbt docs serve --host 0.0.0.0 --port 8080 --no-browser
