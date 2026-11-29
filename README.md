# github-repo-pulse

A dbt project on DuckDB, with a Python loader. Everything runs in Docker.

## Tech stack

| Layer | Tooling |
|---|---|
| Load | Python 3.13 |
| Warehouse | DuckDB 2.0 |
| Transform and test | dbt Core 1.12, dbt-duckdb 1.11, `dbt_utils` 1.4 |
| Export | Parquet files written by DuckDB |
| Dashboard | Observable Framework 1.13 (static site, DuckDB-Wasm in the browser), Node 22 image |
| Runtime | Docker Compose |
| Commands | GNU Make |

Versions are pinned in `requirements.txt`, `dbt/package-lock.yml` and `dashboard/package-lock.json`.

## Quick start

Requires [Docker](https://docs.docker.com/get-docker/) (running) and
[GNU Make](https://www.gnu.org/software/make/), plus internet access for the first run: it pulls
the Python and Node base images, installs the dependencies and downloads the data.

```bash
git clone https://github.com/dzenziur/github-repo-pulse.git
cd github-repo-pulse
make up        # same as `docker compose up`
```

`make up` builds the images, downloads and loads the data, runs and tests all dbt models, exports
the report data and then serves two sites until you press Ctrl+C: the dbt documentation (lineage
graph, model and test pages) on <http://localhost:8080> and the dashboard on
<http://localhost:3000>, which appears a little later, once its build is done. Running it again is
safe: cached files are not downloaded twice and the incremental models process only new rows.

The individual steps are available as separate commands:

```bash
make help      # list available commands
make down      # stop and remove the containers (the data volume is kept)
make build     # build the Docker images
make shell     # open a shell in the container
make load      # download GH Archive files and load them into DuckDB
make test      # run the Python tests
make dbt-build # install dbt packages, then run and test all dbt models
make docs      # generate and serve the dbt documentation on http://localhost:8080
make results   # print row counts and the lineage diagram of the last build
make export    # write the report tables as Parquet files in the data volume (export/)
make demo-failures # break a copy of the data and show the tests failing
make demo-snapshot # build the repository name history in two steps on a copy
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
| Intermediate | `intermediate` | `int_gh__events_enriched`, `int_gh__pull_request_lifecycle`, `int_gh__repo_current_name` |
| Snapshot | `snapshots` | `snap_repo_names` |
| Dimensions | `marts` | `dim_repo`, `dim_actor`, `dim_date`, `dim_event_type` |
| Facts | `marts` | `fct_events` (incremental, delete+insert), `fct_pull_requests` (incremental, merge), `fct_repo_activity_hourly` |
| Reporting | `marts` | `rpt_repo_attention_hourly`, `rpt_pr_health`, `rpt_activity_concentration`, `rpt_hourly_activity` |

Staging and intermediate models are views; dimensions, `fct_repo_activity_hourly` and reporting
models are tables. JSON fields are extracted by the `json_field` macro. The pull request
lifecycle is derived from event timestamps with window functions, because the source has no
merge time. Every model and column has a description, and keys and categorical columns are
covered by tests (see Data quality).

The reporting models answer four questions:

| Model | Question |
|---|---|
| `rpt_repo_attention_hourly` | Which repositories received the most stars in each hour (top 20, variable `top_n`), and how did their rank change from the previous hour? |
| `rpt_pr_health` | How many pull requests does each repository merge, close without merging or leave open, and what is its merge rate? Median hours to merge counts only pull requests opened and merged inside the window. Repositories with fewer than 5 pull requests (variable `min_pull_requests`) are left out. |
| `rpt_activity_concentration` | For each event type, what share of its events comes from the 10, 100 and 1000 busiest repositories? |
| `rpt_hourly_activity` | How many events of each type happened in each hour, in how many repositories, by how many actors, and how many came from bots? |

The two incremental facts read only rows loaded since the last run (`_loaded_at` watermark), so
`make dbt-build` after a new `make load` does not reprocess old data.

`dim_repo` keeps only the latest name of a repository. `snap_repo_names` keeps the history: a
snapshot (slowly changing dimension, type 2) over `int_gh__repo_current_name` with the `timestamp`
strategy. A changed name closes the old row (`dbt_valid_to`) and adds a new one; `dbt_valid_from`
is the event time at which the name first appeared. A snapshot records changes between runs, so
the history grows with every `make load` of a later window followed by `make dbt-build`.
`make demo-snapshot` shows it on a copy: it loads the default six hours in two steps, snapshots
after each and prints the repositories whose name changed in between. Snapshots are not rebuilt by
`--full-refresh`, and a deleted snapshot table cannot be recomputed from the source.

## Data quality

`make dbt-build` runs 98 data tests and 9 unit tests next to the models.

| Kind | What it covers |
|---|---|
| Generic (built in) | `unique`, `not_null`, `accepted_values`, `relationships` on sources, staging, dimensions and facts |
| Generic (`dbt_utils`) | `unique_combination_of_columns`, `expression_is_true`, `accepted_range` |
| Custom generic | `hour_completeness`: fails for every hour without events inside the loaded range (a lost archive file) |
| Singular | Reconciliations: `fct_events` against staging per event type, hourly activity against the event count, `fct_pull_requests` against staging, the hourly report against the event count; the name history has one current row per repository and no overlapping periods |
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

## Dashboard

`make export` writes small report-sized extracts of the marts to `/data/export` as Parquet files:
the four reports, an overview row, the activity of the tracked repositories and the repositories
that have more than one name in the snapshot. The file `_ready` is written last. `make up` runs it
after the dbt build.

`make up` also serves a dashboard on <http://localhost:3000>: a static site built with
[Observable Framework](https://observablehq.com/framework/) from those Parquet files. The browser
reads them with its own DuckDB (DuckDB-Wasm), so the site needs no database. Pages: an overview
(totals, events and bot events per hour), a comparison of the tracked repositories, the hourly star
ranking, pull request health, concentration of the activity and the repository name history. Data
appears once DuckDB has started in the browser, which can take several seconds.

The `dashboard` service builds the site when its container starts, from the last export in the
data volume, and does not follow later loads until `make up` runs again. Its code is in
`dashboard/` (pages in `src/`), dependencies are pinned in `dashboard/package-lock.json` and the
Framework's usage reporting is switched off in the image.

## Results

Numbers from a default run (621,509 raw events), produced by `make results`. A run from an empty
volume, including the downloads, takes about 50 seconds on a laptop until the documentation and
the dashboard are both served; `dbt build` alone takes about 6 seconds and passes all 128 checks
(2 seeds, 18 models, 1 snapshot, 98 data tests, 9 unit tests).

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
| `intermediate` | `int_gh__repo_current_name` | 265,619 |
| `snapshots` | `snap_repo_names` | 265,619 |
| `marts` | `dim_actor` | 187,762 |
| `marts` | `dim_date` | 730 |
| `marts` | `dim_event_type` | 3 |
| `marts` | `dim_repo` | 265,619 |
| `marts` | `fct_events` | 621,509 |
| `marts` | `fct_pull_requests` | 37,594 |
| `marts` | `fct_repo_activity_hourly` | 371,808 |
| `marts` | `rpt_activity_concentration` | 9 |
| `marts` | `rpt_hourly_activity` | 18 |
| `marts` | `rpt_pr_health` | 747 |
| `marts` | `rpt_repo_attention_hourly` | 169 |

Lineage (generated from `target/manifest.json`):

```mermaid
flowchart LR
  subgraph raw
    n0["gh_events"]
  end
  subgraph seeds
    n18["event_types"]
    n19["tracked_repositories"]
  end
  subgraph staging
    n14["stg_gh__events"]
    n15["stg_gh__pull_request_events"]
    n16["stg_gh__push_events"]
    n17["stg_gh__watch_events"]
  end
  subgraph intermediate
    n1["int_gh__events_enriched"]
    n2["int_gh__pull_request_lifecycle"]
    n3["int_gh__repo_current_name"]
  end
  subgraph snapshots
    n20["snap_repo_names"]
  end
  subgraph marts
    n4["dim_actor"]
    n5["dim_date"]
    n6["dim_event_type"]
    n7["dim_repo"]
    n8["fct_events"]
    n9["fct_pull_requests"]
    n10["fct_repo_activity_hourly"]
    n11["rpt_activity_concentration"]
    n12["rpt_pr_health"]
    n13["rpt_repo_attention_hourly"]
    n21["rpt_hourly_activity"]
  end
  n14 --> n1
  n19 --> n1
  n15 --> n2
  n14 --> n3
  n14 --> n4
  n18 --> n6
  n14 --> n7
  n19 --> n7
  n1 --> n8
  n2 --> n9
  n8 --> n10
  n8 --> n11
  n9 --> n12
  n7 --> n12
  n10 --> n13
  n7 --> n13
  n0 --> n14
  n14 --> n15
  n14 --> n16
  n14 --> n17
  n3 --> n20
  n8 --> n21
```

## Project structure

```
ingest/
  load.py            downloads GH Archive files, loads raw.gh_events
dbt/
  models/
    staging/         source declaration and staging models
    intermediate/    events enriched, pull request lifecycle, current repository name
    marts/core/      dimensions and facts
    marts/reporting/ reporting tables
    overview.md      start page of the dbt documentation site
  seeds/             small reference CSV files
  snapshots/         repository name history (snap_repo_names)
  tests/             singular tests and the custom generic test
  macros/            json_field, generate_schema_name
  packages.yml       dbt packages (dbt_utils), pinned by package-lock.yml
  dbt_project.yml    project configuration
  profiles.yml       connection to the DuckDB file (no credentials)
tests/               pytest tests for the loader and the export
dashboard/           Observable Framework site: pages in src/, Dockerfile, entrypoint
scripts/             up.sh (whole pipeline), export_dashboard_data.py, demo_failures.sh, demo_snapshot.sh, results.py
docs/                data limitations
Dockerfile           image: Python 3.13 + pinned dependencies
docker-compose.yml   services app (`up` runs scripts/up.sh) and dashboard, bind-mounted code, data volume
requirements.txt     pinned Python dependencies
Makefile             project commands (`make help`)
```
