# syntax=docker/dockerfile:1
# OpsFlow frontend image - Team Vega (Redmine D2-01.2)
# Stage 1 builds the React/Vite static assets; stage 2 serves them with an unprivileged
# nginx that also reverse-proxies /api and /health to the backend Service (ASM-07).
# Build (from repo root):  docker build -t opsflow-vega-frontend:<git-sha> frontend
ARG NODE_IMAGE=node:24-alpine
ARG NGINX_IMAGE=nginxinc/nginx-unprivileged:stable-alpine

# ---- build: compile static assets (node and node_modules never reach the runtime image)
FROM ${NODE_IMAGE} AS build
WORKDIR /app
COPY package.json package-lock.json* ./
# The client repo ships no package-lock.json for the frontend (see ASM-09): use npm ci
# when a lock file exists, otherwise npm install.
RUN if [ -f package-lock.json ]; then npm ci --no-audit --no-fund; \
    else npm install --no-audit --no-fund; fi
COPY index.html vite.config.js ./
COPY src ./src
RUN npm run build

# ---- runtime: nginx running as non-root (uid 101), listening on 8080
FROM ${NGINX_IMAGE} AS runtime
USER 0
RUN apk update && apk upgrade --no-cache
ARG APP_VERSION=1.0.0
ARG GIT_SHA=unknown
ARG BUILD_DATE=unknown
LABEL org.opencontainers.image.title="opsflow-frontend" \
    org.opencontainers.image.description="Nexora OpsFlow web UI (static) + /api reverse proxy" \
    org.opencontainers.image.vendor="BJIT Academy - Team T06 Vega" \
    org.opencontainers.image.version="${APP_VERSION}" \
    org.opencontainers.image.revision="${GIT_SHA}" \
    org.opencontainers.image.created="${BUILD_DATE}"

# Where nginx forwards /api and /health. Overridden per environment by the Kubernetes
# manifest (ConfigMap/env); the default is the backend Service name.
ENV BACKEND_HOST=opsflow-backend \
    BACKEND_PORT=8080

# The nginx entrypoint renders /etc/nginx/templates/*.template into /etc/nginx/conf.d/
# at start-up, substituting only variables that are set (BACKEND_HOST, BACKEND_PORT).
COPY nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/dist /usr/share/nginx/html

USER 101
EXPOSE 8080
