# github-repo-pulse

A dbt project on DuckDB, with a Python loader. Everything runs in Docker.

## Tech stack

| Layer | Tooling |
|---|---|
| Load | Python 3.13 |
| Warehouse | DuckDB 2.0 |
| Transform and test | dbt Core 1.12, dbt-duckdb 1.11, `dbt_utils` 1.4 |
| Runtime | Docker Compose |
| Commands | GNU Make |

Versions are pinned in `requirements.txt` and `dbt/package-lock.yml`.

## Quick start

Requires [Docker](https://docs.docker.com/get-docker/) (running) and
[GNU Make](https://www.gnu.org/software/make/), plus internet access for the first run: it pulls
the Python base image, installs the dependencies and downloads the data.

```bash
git clone <repo-url>
cd github-repo-pulse
make up        # same as `docker compose up`
```

`make up` builds the image, downloads and loads the data, runs and tests all dbt models and then
serves the dbt documentation (lineage graph, model and test pages) on
<http://localhost:8080> until you press Ctrl+C. Running it again is safe: cached files are not
downloaded twice and the incremental models process only new rows.

The individual steps are available as separate commands:

```bash
make help      # list available commands
make build     # build the Docker image
make shell     # open a shell in the container
make load      # download GH Archive files and load them into DuckDB
make test      # run the Python tests
make dbt-build # install dbt packages, then run and test all dbt models
make docs      # generate and serve the dbt documentation on http://localhost:8080
make results   # print row counts and the lineage diagram of the last build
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
make up   START=2026-01-15-12 HOURS=6   # the same window for the whole pipeline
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
merge time. Every model and column has a description, and keys and categorical columns are
covered by tests (see Data quality).

The reporting models answer three questions:

| Model | Question |
|---|---|
| `rpt_repo_attention_hourly` | Which repositories received the most stars in each hour (top 20, variable `top_n`), and how did their rank change from the previous hour? |
| `rpt_pr_health` | How many pull requests does each repository merge, close without merging or leave open, and what is its merge rate? Median hours to merge counts only pull requests opened and merged inside the window. Repositories with fewer than 5 pull requests (variable `min_pull_requests`) are left out. |
| `rpt_activity_concentration` | For each event type, what share of its events comes from the 10, 100 and 1000 busiest repositories? |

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

## Documentation

`make up` and `make docs` serve the site that `dbt docs generate` builds: every model with its
columns, tests and compiled SQL, plus the lineage graph (the round button at the bottom right;
its resource filter hides tests). The start page is `dbt/models/overview.md`.

## Results

Numbers from a default run (621,509 raw events), produced by `make results`. A run from an empty
volume, including the downloads, takes about 40 seconds on a laptop; `dbt build` alone takes
about 5 seconds and passes all 110 checks (2 seeds, 16 models, 83 data tests, 9 unit tests).

| Schema | Relation | Rows |
|---|---|---:|
| `raw` | `gh_events` | 621,509 |
| `seeds` | `event_types` | 3 |
| `seeds` | `tracked_repositories` | 12 |
| `staging` | `stg_gh__events` | 621,509 |
| `staging` | `stg_gh__pull_request_events` | 49,402 |
| `staging` | `stg_gh__push_events` | 551,183 |
| `staging` | `stg_gh__watch_events` | 20,924 |
| `intermediate` | `int_gh__events_enriched` | 621,509 |
| `intermediate` | `int_gh__pull_request_lifecycle` | 37,594 |
| `marts` | `dim_actor` | 187,762 |
| `marts` | `dim_date` | 730 |
| `marts` | `dim_event_type` | 3 |
| `marts` | `dim_repo` | 265,619 |
| `marts` | `fct_events` | 621,509 |
| `marts` | `fct_pull_requests` | 37,594 |
| `marts` | `fct_repo_activity_hourly` | 371,808 |
| `marts` | `rpt_activity_concentration` | 9 |
| `marts` | `rpt_pr_health` | 747 |
| `marts` | `rpt_repo_attention_hourly` | 169 |

Lineage (generated from `target/manifest.json`):

```mermaid
flowchart LR
  subgraph raw
    n0["gh_events"]
  end
  subgraph seeds
    n14["event_types"]
    n15["tracked_repositories"]
  end
  subgraph staging
    n13["stg_gh__events"]
    n16["stg_gh__watch_events"]
    n17["stg_gh__pull_request_events"]
    n18["stg_gh__push_events"]
  end
  subgraph intermediate
    n1["int_gh__events_enriched"]
    n2["int_gh__pull_request_lifecycle"]
  end
  subgraph marts
    n3["dim_actor"]
    n4["dim_date"]
    n5["dim_event_type"]
    n6["dim_repo"]
    n7["fct_events"]
    n8["fct_pull_requests"]
    n9["fct_repo_activity_hourly"]
    n10["rpt_activity_concentration"]
    n11["rpt_pr_health"]
    n12["rpt_repo_attention_hourly"]
  end
  n13 --> n1
  n15 --> n1
  n17 --> n2
  n13 --> n3
  n14 --> n5
  n13 --> n6
  n15 --> n6
  n1 --> n7
  n2 --> n8
  n7 --> n9
  n7 --> n10
  n8 --> n11
  n6 --> n11
  n9 --> n12
  n6 --> n12
  n0 --> n13
  n13 --> n16
  n13 --> n17
  n13 --> n18
```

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
    overview.md      start page of the dbt documentation site
  seeds/             small reference CSV files
  tests/             singular tests and the custom generic test
  macros/            json_field, generate_schema_name
  packages.yml       dbt packages (dbt_utils), pinned by package-lock.yml
  dbt_project.yml    project configuration
  profiles.yml       connection to the DuckDB file (no credentials)
tests/               pytest tests for the loader
scripts/             up.sh (whole pipeline), demo_failures.sh, results.py
docs/                data limitations
Dockerfile           image: Python 3.13 + pinned dependencies
docker-compose.yml   service (`up` runs scripts/up.sh), bind-mounted code, data volume
requirements.txt     pinned Python dependencies
Makefile             project commands (`make help`)
```
