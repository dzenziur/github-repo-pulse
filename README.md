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
make dbt-build # install dbt packages, then run and test all dbt models
make demo-failures # break a copy of the data and show the tests failing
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
| Seeds | `seeds` | `tracked_repositories`, `event_types` |
| Staging | `staging` | `stg_gh__events` (typed, deduplicated), `stg_gh__push_events`, `stg_gh__pull_request_events`, `stg_gh__watch_events` |
| Intermediate | `intermediate` | `int_gh__events_enriched`, `int_gh__pull_request_lifecycle` |
| Dimensions | `marts` | `dim_repo`, `dim_actor`, `dim_date`, `dim_event_type` |
| Facts | `marts` | `fct_events` (incremental, delete+insert), `fct_pull_requests` (incremental, merge), `fct_repo_activity_hourly` |
| Reporting | `marts` | `rpt_repo_attention_hourly`, `rpt_pr_health`, `rpt_activity_concentration` |

Staging and intermediate models are views; dimensions, `fct_repo_activity_hourly` and reporting
models are tables. JSON fields are extracted by the `json_field` macro. The pull request
lifecycle is derived from event timestamps with window functions, because the source has no
merge time. Every model has column descriptions and tests (unique, not null, accepted values,
relationships, unique combinations from `dbt_utils`).

The two incremental facts read only rows loaded since the last run (`_loaded_at` watermark), so
`make dbt-build` after a new `make load` does not reprocess old data.

## Data quality

`make dbt-build` runs 83 data tests and 9 unit tests next to the models.

| Kind | What it covers |
|---|---|
| Generic (built in) | `unique`, `not_null`, `accepted_values`, `relationships` on sources, staging, dimensions and facts |
| Generic (`dbt_utils`) | `unique_combination_of_columns`, `expression_is_true`, `accepted_range` |
| Custom generic | `hour_completeness`: fails for every hour without events inside the loaded range (a lost archive file) |
| Singular | Reconciliations: `fct_events` against staging per event type, hourly activity against the event count, `fct_pull_requests` against staging |
| Unit tests | Pull request lifecycle (merged, merged without an `opened` event, reopened, closed, labels only), bot and tracked flags, repository rename, incremental watermark of `fct_events` |
| Contracts | Enforced on every mart: columns and types are declared in YAML, and the build fails on a mismatch. Incremental facts use `on_schema_change: fail` |

The accepted-values test on pull request actions has `severity: warn`, because GitHub may add
actions. All other tests fail the build.

`make demo-failures` shows the tests failing. It copies the database, breaks the copy (a missing
hour, events without an actor, an unexpected action), runs `dbt test --store-failures` and prints
the rows dbt stored in the `dbt_test__audit` schema. The real database is not touched.

## Project structure

```
ingest/
  load.py            downloads GH Archive files, loads raw.gh_events
dbt/
  models/
    staging/         source declaration and staging models
    intermediate/    events enriched, pull request lifecycle
    marts/core/      dimensions and facts
    marts/reporting/ reporting tables
  seeds/             small reference CSV files
  tests/             singular tests and the custom generic test
  macros/            json_field, generate_schema_name
  packages.yml       dbt packages (dbt_utils), pinned by package-lock.yml
  dbt_project.yml    project configuration
  profiles.yml       connection to the DuckDB file (no credentials)
tests/               pytest tests for the loader
scripts/             demo_failures.sh
docs/                data limitations
Dockerfile           image: Python 3.13 + pinned dependencies
docker-compose.yml   service, bind-mounted code, data volume
requirements.txt     pinned Python dependencies
Makefile             project commands (`make help`)
```
