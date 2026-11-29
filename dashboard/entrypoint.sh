#!/bin/sh
# Waits for the export, builds the static site from it and serves it on :3000.
#
# The export (`make export`, run by `docker compose up` after the dbt build) ends by writing
# $EXPORT_DIR/_ready, and scripts/up.sh deletes that marker when a pipeline run starts. The short
# pause below gives a run that starts at the same moment time to delete a marker left by an
# earlier run, so the site is not built from old data. Restarting only this container simply
# rebuilds the site from the last export.
set -eu

EXPORT_DIR="${EXPORT_DIR:-/data/export}"

echo "Waiting for the export in $EXPORT_DIR (written after the dbt build) ..."
sleep 5
until [ -f "$EXPORT_DIR/_ready" ]; do
    sleep 2
done

mkdir -p src/data
rm -f src/data/*.parquet
cp "$EXPORT_DIR"/*.parquet src/data/

npm run build
echo "Dashboard: http://localhost:3000"
exec npm run serve
