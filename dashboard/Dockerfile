FROM node:22-slim

# No usage data is sent to the Framework's maintainers.
ENV OBSERVABLE_TELEMETRY_DISABLE=true

WORKDIR /dashboard

# Dependencies first: this layer is cached until the lock file changes.
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

COPY observablehq.config.js entrypoint.sh ./
COPY src ./src

# The Parquet files come from the export in the data volume when the container starts.
EXPOSE 3000
CMD ["sh", "entrypoint.sh"]
