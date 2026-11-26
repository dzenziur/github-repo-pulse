FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    DATA_DIR=/data \
    DBT_ENGINE_PROJECT_DIR=/app/dbt \
    DBT_ENGINE_PROFILES_DIR=/app/dbt

WORKDIR /app

# Dependencies first: this layer is cached until requirements.txt changes.
COPY requirements.txt .
RUN pip install -r requirements.txt

# Source code is bind-mounted at run time (see docker-compose.yml);
# downloaded files and the DuckDB database live in the /data volume,
# which docker-compose.yml mounts at $DATA_DIR.
CMD ["bash"]
