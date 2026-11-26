# Project commands. Run `make` or `make help` to list them.
# New targets go under the matching section and get a line in `help`.

.DEFAULT_GOAL := help
.PHONY: help build shell load test dbt dbt-build demo-failures

# Loader window (UTC): first hour as YYYY-MM-DD-H and number of hours.
START ?= 2026-01-15-12
HOURS ?= 6

help:
	@echo Usage: make TARGET
	@echo make build - build the Docker image
	@echo make shell - open a shell in the container
	@echo make load  - download GH Archive files and load raw.gh_events
	@echo "                (override with START=2026-01-15-12 HOURS=6)"
	@echo make test  - run the Python tests
	@echo make dbt-build - run and test all dbt models
	@echo make dbt ARGS="..." - run any dbt command, e.g. ARGS="debug"
	@echo make demo-failures - break a copy of the data and show the tests failing

build:
	docker compose build

shell:
	docker compose run --rm app

load:
	docker compose run --rm app python ingest/load.py --start $(START) --hours $(HOURS)

test:
	docker compose run --rm app python -m pytest tests

dbt-build:
	docker compose run --rm app sh -c "dbt deps && dbt build"

dbt:
	docker compose run --rm app dbt $(ARGS)

demo-failures:
	docker compose run --rm app sh scripts/demo_failures.sh
