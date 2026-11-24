# syntax=docker/dockerfile:1
# OpsFlow backend image - Team Vega (Redmine D2-01.1)
# Build (from repo root):  docker build -t opsflow-vega-backend:<git-sha> backend
# Run tests in a container: docker build --target test backend
ARG NODE_IMAGE=node:24-alpine

# ---- deps: production dependencies only, exactly as locked in package-lock.json
FROM ${NODE_IMAGE} AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund \
 && npm cache clean --force

# ---- test: optional target (not part of the default build) - runs the backend unit tests
FROM ${NODE_IMAGE} AS test
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY src ./src
COPY test ./test
RUN npm test

# ---- runtime: minimal image that only runs the API
FROM ${NODE_IMAGE} AS runtime
ARG APP_VERSION=1.0.0
ARG GIT_SHA=unknown
ARG BUILD_DATE=unknown
LABEL org.opencontainers.image.title="opsflow-backend" \
      org.opencontainers.image.description="Nexora OpsFlow REST API" \
      org.opencontainers.image.vendor="BJIT Academy - Team T06 Vega" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${GIT_SHA}" \
      org.opencontainers.image.created="${BUILD_DATE}"

ENV NODE_ENV=production \
    PORT=8080 \
    APP_VERSION=${APP_VERSION} \
    GIT_SHA=${GIT_SHA}

# The runtime never installs packages: remove npm/npx/corepack/yarn to shrink the
# image and cut the number of bundled libraries Trivy has to report on.
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
           /opt/yarn* /usr/local/bin/yarn /usr/local/bin/yarnpkg

WORKDIR /app
# Files stay owned by root (read-only for the app user): the process cannot modify its own code.
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
# Files copied from the Windows/VirtualBox shared folder arrive world-writable (777).
# Remove write access for non-root users so the app user cannot modify its own code.
RUN chmod -R go-w /app/package.json /app/src
# Numeric UID/GID of the built-in "node" user so Kubernetes runAsNonRoot can verify it.
USER 1000:1000
EXPOSE 8080
# Node runs as PID 1 and the app handles SIGTERM itself (graceful shutdown in server.js).
CMD ["node", "src/server.js"]
