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
```

All project commands run through the `Makefile`. Python, dbt and DuckDB are installed in the image
only; nothing is installed on the host. Data lives in a Docker volume (`/data` in the container).

## Project structure

```
ingest/              Python loader
dbt/                 dbt project
Dockerfile           image: Python 3.13 + pinned dependencies
docker-compose.yml   service, bind-mounted code, data volume
requirements.txt     pinned Python dependencies
Makefile             project commands (`make help`)
```
