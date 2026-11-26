# Project commands. Run `make` or `make help` to list them.
# New targets go under the matching section and get a line in `help`.

.DEFAULT_GOAL := help
.PHONY: help build shell load test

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

build:
	docker compose build

shell:
	docker compose run --rm app

load:
	docker compose run --rm app python ingest/load.py --start $(START) --hours $(HOURS)

test:
	docker compose run --rm app python -m pytest tests
