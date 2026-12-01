# Builds the web app and serves it as static files with Caddy.
# Built from the repo root because the app reads data/ at build time.

FROM node:24-bookworm-slim AS build
WORKDIR /app
COPY web/package.json web/package-lock.json ./web/
RUN cd web && npm ci
COPY data ./data
COPY web ./web
# Stills are kept out of git; a build from GitHub downloads them here.
RUN cd web && npm run fetch-stills && npm run build

FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/web/dist /srv
