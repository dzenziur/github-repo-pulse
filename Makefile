# Project commands. Run `make` or `make help` to list them.
# New targets go under the matching section and get a line in `help`.

.DEFAULT_GOAL := help
.PHONY: help up down build shell load test dbt dbt-build docs results export demo-failures demo-snapshot

# Loader window (UTC): first hour as YYYY-MM-DD-H and number of hours.
START ?= 2026-01-15-12
HOURS ?= 6

help:
	@echo Usage: make TARGET
	@echo make up    - load, build, test and export, then serve the docs on :8080
	@echo "                and the dashboard on :3000 (same as docker compose up; START and HOURS apply)"
	@echo "make down  - stop and remove the containers (the data volume is kept)"
	@echo make build - build the Docker image
	@echo make shell - open a shell in the container
	@echo make load  - download GH Archive files and load raw.gh_events
	@echo "                (override with START=2026-01-15-12 HOURS=6)"
	@echo make test  - run the Python tests
	@echo make dbt-build - run and test all dbt models
	@echo make dbt ARGS="..." - run any dbt command, e.g. ARGS="debug"
	@echo "make docs  - generate and serve the dbt docs on :8080 (data must be loaded)"
	@echo make results - print row counts and the lineage diagram of the last build
	@echo "make export - write the report tables as Parquet files in the data volume (export/)"
	@echo make demo-failures - break a copy of the data and show the tests failing
	@echo make demo-snapshot - build the repository name history in two steps on a copy

up:
	docker compose up

down:
	docker compose down --remove-orphans

build:
	docker compose build

shell:
	docker compose run --rm app bash

load:
	docker compose run --rm app python ingest/load.py --start $(START) --hours $(HOURS)

test:
	docker compose run --rm app python -m pytest tests

dbt-build:
	docker compose run --rm app sh -c "dbt deps && dbt build"

dbt:
	docker compose run --rm app dbt $(ARGS)

docs:
	docker compose run --rm --service-ports app sh -c "dbt deps && dbt docs generate && dbt docs serve --host 0.0.0.0 --port 8080 --no-browser"

results:
	docker compose run --rm app python scripts/results.py

export:
	docker compose run --rm app python scripts/export_dashboard_data.py

demo-failures:
	docker compose run --rm app sh scripts/demo_failures.sh

demo-snapshot:
	docker compose run --rm app sh scripts/demo_snapshot.sh
