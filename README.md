# dbt-analytics

A dbt project on DuckDB, with a Python loader.

## Tech stack

| Layer | Tooling |
|---|---|
| Load | Python |
| Warehouse | DuckDB |
| Transform and test | dbt |
| Commands | GNU Make |

## Quick start

Requires [GNU Make](https://www.gnu.org/software/make/).

```bash
git clone <repo-url>
cd dbt-analytics

make help      # list available commands
```

All project commands run through the `Makefile`.

## Project structure

```
ingest/            Python loader
dbt/               dbt project
requirements.txt   pinned Python dependencies
Makefile           project commands (`make help`)
```
