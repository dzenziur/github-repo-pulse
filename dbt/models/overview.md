{% docs __overview__ %}

# gh_analytics

Analytics models over [GH Archive](https://www.gharchive.org/) events: pushes, pull request
actions and stars of public GitHub repositories, in an hourly window loaded into DuckDB.

## Layers

| Layer | What it holds |
|---|---|
| `source` | `raw.gh_events`, loaded by `ingest/load.py`; dbt only reads it |
| `staging` | typed, deduplicated events, one model per event type |
| `intermediate` | events with hour, bot and tracked-repository flags; the pull request lifecycle; the current name of each repository |
| `snapshots` | `snap_repo_names`: the history of repository names, one row per name and period |
| `marts` | dimensions, facts and reporting tables, with enforced contracts |

Open the lineage graph (the round button at the bottom right) to see how the layers connect; its
resource filter hides tests and unit tests. Each model page lists its columns, its tests and the
SQL it compiles to.

## Things to know

- The window is short and covers only push, pull request and watch events.
- Pull request merge time is derived from event timestamps; `hours_to_merge` exists only for
  pull requests opened and merged inside the window.
- Bots are identified by the `[bot]` suffix of the login.
- The name history in `snap_repo_names` grows across runs: a rename is recorded only when the
  old name was seen in an earlier run and the new one in a later one.

{% enddocs %}
