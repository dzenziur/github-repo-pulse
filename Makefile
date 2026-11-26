# Project commands. Run `make` or `make help` to list them.
# New targets go under the matching section and get a line in `help`.

.DEFAULT_GOAL := help
.PHONY: help build shell

help:
	@echo Usage: make TARGET
	@echo make build - build the Docker image
	@echo make shell - open a shell in the container

build:
	docker compose build

shell:
	docker compose run --rm app
