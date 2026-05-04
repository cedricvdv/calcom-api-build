# Cal.com API v2 — Dockerfile patché pour build sur GH Actions runners (Ubuntu x86_64).
#
# Comparé à apps/api/v2/Dockerfile upstream :
#   - Base Debian (node:20-bookworm-slim) au lieu d'Alpine → glibc, plus tolérant
#     pour les modules natifs (deasync, sqlite3, swc-core) qui plantent sur Alpine ARM64.
#   - apt-get install des build deps (python3, make, g++, git, openssl)
#   - YARN_NETWORK_CONCURRENCY=8 + timeouts longs → évite les TLS handshake timeouts
#     observés en concurrency=50 (default yarn 4) sur runners contraints.
#
# Ce Dockerfile est COPIÉ par .github/workflows/build.yml par-dessus
# apps/api/v2/Dockerfile dans le clone Cal.com avant docker build.

FROM node:20-bookworm-slim AS build

ARG DATABASE_DIRECT_URL
ARG DATABASE_URL

WORKDIR /calcom

# Build deps for native modules. Debian glibc + apt = compile reliably on amd64 + arm64.
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 make g++ git ca-certificates openssl libssl-dev \
    && rm -rf /var/lib/apt/lists/*
ENV PYTHON=/usr/bin/python3

ENV NODE_ENV="production"
ENV NODE_OPTIONS="--max-old-space-size=8192"
ENV DATABASE_DIRECT_URL=${DATABASE_DIRECT_URL}
ENV DATABASE_URL=${DATABASE_URL}
ENV USE_POOL="true"

COPY . .

# Yarn 4 défault networkConcurrency=50 = trop agressif sur runners contraints.
# Connections TLS droppées → retries 30s → builds qui hang.
ENV YARN_NETWORK_CONCURRENCY=8
ENV YARN_HTTP_TIMEOUT=600000
ENV YARN_HTTP_RETRY=5
RUN yarn install --network-timeout 600000

RUN yarn workspace @calcom/api-v2 run generate-schemas
RUN yarn workspace @calcom/api-v2 run build:docker
RUN yarn workspace @calcom/api-v2 run build

EXPOSE 80

CMD [ "yarn", "workspace", "@calcom/api-v2", "start:prod"]
