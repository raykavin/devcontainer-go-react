# Deploy configuration

Both images are built on the host (Docker is not available inside the dev
container). Each Dockerfile's build context is its own folder.

## Make targets

| Target | Runs | Variables |
| --- | --- | --- |
| `make back-build` | `docker build -f backend/Dockerfile --build-arg APP_NAME=$(PROJECT_NAME) -t $(PROJECT_NAME)-api:$(VERSION) backend/` | `PROJECT_NAME` (default `my-app`), `VERSION` (default `1.0.0`) |
| `make back-deploy` | `backend/scripts/sh/deploy.sh $(PROJECT_NAME)-api $(VERSION)` → `docker push <image>:<version>` | same |
| `make front-build-image` | `docker build -f frontend/Dockerfile --build-arg PKG_MANAGER=$(PKG_MANAGER) --build-arg PROJECT_NAME=$(PROJECT_NAME) -t $(PROJECT_NAME)-web:$(VERSION) frontend/` | same; `VITE_API_BASE_URL` is **not** passed (see below) |

There is no `front-deploy` target: push the web image with
`docker push $(PROJECT_NAME)-web:$(VERSION)` (or a registry-prefixed tag).
`backend/scripts/sh/build.sh <image> <version>` is an equivalent standalone
backend build.

## Backend image (`backend/Dockerfile`)

- Build stage `golang:1.27-alpine3.23`, `CGO_ENABLED=1` (needed by the SQLite
  driver), entrypoint `cmd/api/main.go` (`GO_BUILD_ENTRYPOINT`), extra flags
  via `GO_BUILD_FLAGS`.
- Runtime stage `alpine:3.23`, non-root user `APP_NAME` (uid/gid 1001),
  timezone from `TZ`, logs in `/var/log/<APP_NAME>`.
- Starts `/usr/local/bin/<APP_NAME> -config <APP_HOME>/config.yml`: mount the
  real config file at `/<APP_NAME>/config.yml`; it is never baked into the
  image.
- `HEALTHCHECK` runs `scripts/sh/healthcheck.sh` (`wget` on
  `http://localhost:${HEALTH_SERVER_LISTEN_PORT:-3001}/healthz`), which
  matches `health_server_listen_port: 3001` in `configs/api.example.yml`.

## Frontend image (`frontend/Dockerfile`)

- Make reads `PKG_MANAGER` from Compose unless overridden. Direct Docker
  builds default to pnpm. Node.js builds use Corepack and frozen pnpm
  installs or `npm ci`. Bun builds use `oven/bun` and a frozen install.
- `VITE_API_BASE_URL` build argument, default `https://api.example.com`;
  it is compiled into the public bundle. Empty means same origin.
- Runtime stage `nginx:alpine` serving `dist/` on port 80, `HEALTHCHECK`
  with `curl -f http://localhost/`.

## Registry naming

`deploy.sh` pushes `<PROJECT_NAME>-api:<VERSION>` exactly as built, which
targets Docker Hub. To push elsewhere, tag first and push the tagged name:

```sh
docker tag my-app-api:1.2.0 registry.example.com/team/my-app-api:1.2.0
docker push registry.example.com/team/my-app-api:1.2.0
```

Don't put the registry into `PROJECT_NAME`: it is also the binary and user
name inside the backend image.

## Pre-flight checks

- [ ] `/validate all` passed for the commit being built; working tree clean.
- [ ] Every `COPY` source exists in its build context.
- [ ] Commit exactly one lockfile in `frontend/` matching `PKG_MANAGER`
      (`pnpm-lock.yaml`, `package-lock.json` or `bun.lock`).
- [ ] **API origin:** decide the production `VITE_API_BASE_URL` and build
      with `docker build -f frontend/Dockerfile --build-arg
      PKG_MANAGER=<manager> --build-arg VITE_API_BASE_URL=<origin or empty> ...`, since `make
      front-build-image` uses the Dockerfile's placeholder default.
- [ ] Verify both build contexts exclude secrets. Check `backend/configs/*.yml`
      because the root `.dockerignore` does not apply to `backend/`.
      `frontend/.dockerignore` excludes local dependencies, environment files
      and `.npmrc`. Vite embeds `VITE_*` values in the public bundle.
- [ ] The version tag was never pushed before.
