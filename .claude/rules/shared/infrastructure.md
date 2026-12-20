---
paths:
  - "backend/Dockerfile"
  - "frontend/Dockerfile"
  - "**/.dockerignore"
  - "Makefile"
  - "backend/scripts/**"
  - ".devcontainer/**"
  - "backend/.golangci.yml"
  - ".github/**"
  - ".gitlab-ci.yml"
  - ".vscode/**"
---

# Build, scripts and environment rules

## Makefile and scripts

- The Makefile at the root is the task entry point for both sides; backend
  targets run inside `backend/` and may delegate to `backend/scripts/sh/*.sh`,
  frontend targets run `$(PKG_MANAGER) run <script>` inside `frontend/`.
  Every path a target or script references must exist.
- Targets must propagate failures. A fallback is allowed only when the
  underlying script does not exist (e.g. `front-test` before a test runner
  is adopted), never to hide a failing check.
- Image targets (`back-build`, `back-deploy`, `front-build-image`) need
  Docker, which is not available inside the dev container; run them on the
  host.
- The Makefile orchestrates initialization and the scripts do the work:
  `make init` runs the host steps in `.devcontainer/init/` and `make setup`
  the container steps in `.devcontainer/setup/`. Keep one concern per
  script, each runnable alone through its `init-<name>` or `setup-<name>`
  target, and declare real dependencies as prerequisites.

## Production images

- **Backend** (`backend/Dockerfile`, context `backend/`): multi-stage, build
  on `golang:1.27-alpine3.23`, runtime on `alpine:3.23`, non-root user,
  `HEALTHCHECK` through `scripts/sh/healthcheck.sh`, whose port must match
  `application.health_server_listen_port`. Configs are mounted at runtime
  (`${APP_HOME}/config.yml`), never copied into the image.
- **Frontend** (`frontend/Dockerfile`, context `frontend/`): the `PKG_MANAGER`
  build argument selects pnpm or Bun with `install --frozen-lockfile`,
  or npm with `npm ci`. Commit the matching lockfile. Only `dist/` goes
  into the `nginx:alpine` runtime.
  `VITE_API_BASE_URL` is a build argument and ends up in the public bundle.
- Each image copies only from its own folder. The root `.dockerignore` does
  not apply to these contexts; a context-specific ignore file belongs in
  `backend/` or `frontend/`.
- Never copy real configs or env files into an image.

## Lint and type-check configuration

- Backend: a new `backend/.golangci.yml` enables `govet`, `errcheck`,
  `staticcheck`, `ineffassign`, `unused` and the `gofmt`/`goimports`
  formatters, with a 3m timeout, in the v2 schema (`version: "2"`):
  `make setup-go` installs golangci-lint v2.
- Frontend: `eslint.config.js`, `tsconfig*.json` and `vite.config.ts` are
  shared configuration. Don't loosen them (disabling rules, turning off
  `strict`, adding `skipLibCheck`-style escapes) to make a check pass.

## Dev container

- `.devcontainer/devcontainer.json`, `docker-compose.yml` and `.env.example`
  are versioned; `.env.local` holds personal values and is gitignored.
  `containerEnv` overrides `env_file`, so personal values never go in
  `containerEnv`.
- `make init-frontend` writes `PKG_MANAGER` to Compose build args. The
  development image exports it to the workspace and Make reads Compose on
  the host.
- Named volumes persist across rebuilds and are never deleted by agents:
  `/go/bin`, `/go/pkg`, `frontend/node_modules`, the pnpm store
  (`~/.local/share/pnpm/store`), `~/.claude`, and `postgres_data`.
- Lifecycle steps must be idempotent: `make setup` (`postCreateCommand`,
  once per container), `post-start.sh` (every start, ownership fixes only),
  and every `.devcontainer/setup/` step, which skips work already done. AI
  tooling and Ruflo never fail `make setup`. Setup targets refuse to run
  outside a container.
- The `.devcontainer/init/` steps run on the host and must only need `make`,
  POSIX `sh` and standard Unix utilities (`sed`, `grep`, `od`, `mktemp`);
  everything else is installed inside the container. Each step offers the
  current values as defaults and edits only its own files. Check them with
  `sh .devcontainer/test-init.sh` and `sh .devcontainer/test-frontend.sh`.

## CI/CD

- Changes to the production build or deploy pipeline (Dockerfiles, nginx
  configuration, CI) require approval.
