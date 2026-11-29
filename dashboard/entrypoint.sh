#!/bin/sh
# Waits for a fresh export, builds the static site from it and serves it on :3000.
#
# The export (`make export`, run by `docker compose up` after the dbt build) ends by writing
# $EXPORT_DIR/_ready. The marker must be newer than this container's start, so a marker left by
# an earlier run is not mistaken for the current one.
set -eu

EXPORT_DIR="${EXPORT_DIR:-/data/export}"
touch /tmp/started

echo "Waiting for a fresh export in $EXPORT_DIR (written after the dbt build) ..."
until [ -f "$EXPORT_DIR/_ready" ] && [ "$EXPORT_DIR/_ready" -nt /tmp/started ]; do
    sleep 2
done

mkdir -p src/data
rm -f src/data/*.parquet
cp "$EXPORT_DIR"/*.parquet src/data/

npm run build
echo "Dashboard: http://localhost:3000"
exec npm run serve
