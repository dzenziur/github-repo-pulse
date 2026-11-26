# dbt-analytics

A dbt project on DuckDB, with a Python loader. Everything runs in Docker.

## Tech stack

| Layer | Tooling |
|---|---|
| Load | Python 3.13 |
| Warehouse | DuckDB |
| Transform and test | dbt |
| Runtime | Docker Compose |
| Commands | GNU Make |

## Quick start

Requires [Docker](https://docs.docker.com/get-docker/) and [GNU Make](https://www.gnu.org/software/make/).

```bash
git clone <repo-url>
cd dbt-analytics

make help      # list available commands
make build     # build the Docker image
make shell     # open a shell in the container
make load      # download GH Archive files and load them into DuckDB
make test      # run the Python tests
make dbt-build # run and test all dbt models
```

All project commands run through the `Makefile`. Python, dbt and DuckDB are installed in the image
only; nothing is installed on the host. Data lives in a Docker volume (`/data` in the container).

## Data

The source is [GH Archive](https://www.gharchive.org/): hourly dumps of public GitHub events. The
loader downloads the files at run time (they are not stored in the repository) and loads push, pull
request and watch events into `raw.gh_events` in `/data/warehouse.duckdb`.

The window is a parameter (UTC). The default is 6 hours starting 2026-01-15 12:00:

```bash
make load START=2026-01-15-12 HOURS=6
```

Downloaded files are cached in the volume and not fetched again; re-running a load replaces the
rows of each file instead of duplicating them. What the data does and does not cover is described
in [docs/data_limitations.md](docs/data_limitations.md).

## Models

The dbt project lives in `dbt/` and reads `raw.gh_events`. Any dbt command can be run with
`make dbt ARGS="..."`, for example `make dbt ARGS="run --select stg_gh__events"`.

| Layer | Schema | Models |
|---|---|---|
| Staging | `staging` | `stg_gh__events` (typed, deduplicated), `stg_gh__push_events`, `stg_gh__pull_request_events`, `stg_gh__watch_events` |

Staging models are views. JSON fields are extracted by the `json_field` macro, and the staging
models carry unique, not-null, accepted-values and relationship tests.

## Project structure

```
ingest/
  load.py            downloads GH Archive files, loads raw.gh_events
dbt/
  models/staging/    staging models, sources and tests
  macros/            json_field, generate_schema_name
  dbt_project.yml    project configuration
  profiles.yml       connection to the DuckDB file (no credentials)
tests/               pytest tests for the loader
docs/                data limitations
Dockerfile           image: Python 3.13 + pinned dependencies
docker-compose.yml   service, bind-mounted code, data volume
requirements.txt     pinned Python dependencies
Makefile             project commands (`make help`)
```
