# AGENTS.md

Shared instructions for every AI coding agent working in this repository
(Claude Code, Codex, Cursor, Copilot, ...). Claude Code imports this file from
`CLAUDE.md`; other agents read it directly. Keep tool-specific guidance out of
this file.

## Purpose

Template for full-stack applications: a Go REST API in `backend/` (hexagonal
architecture, shared library
[`github.com/raykavin/gobox`](https://github.com/raykavin/gobox) for config,
logging, HTTP server, OIDC, database, pagination and health checks) and a
React + TypeScript single-page application in `frontend/` (Vite), developed
in one dev container. A real project is created by cloning the template and
running `make init` on the host; confirm the product's purpose in `README.md`
before acting.

**Template status.** The structure and tooling are real; the application is
not wired yet:

- `backend/cmd/api/main.go` is a placeholder (prints "Hello World");
  `backend/internal/app/*.go` and `backend/internal/adapter/inbound/http/route.go`
  are empty package stubs; directories holding only `.gitkeep` are
  placeholders for the backend layers below.
- Comments in `backend/internal/config/config.go` mention files that do not
  exist yet (`internal/infra/oidc/flow.go`, `.../http/handler/auth.go`,
  `.../http/middleware/cors.go`); they describe intended components.
- `frontend/src/App.tsx` is a starter screen. The frontend has no router,
  API client, state library, test runner or CSS framework yet; choosing one
  is a decision (see "Ask for explicit approval before").

To turn the template into a real project, follow
`.claude/skills/bootstrap-project/SKILL.md`.

## Stack

- **Backend:** Go 1.27 · Gin (via `gobox/httpserver`) · GORM (via
  `gobox/database/gorm`), SQLite in the example config, Postgres for
  production (a Postgres 18 service also runs next to the dev container) ·
  Viper YAML config (via `gobox/config`) · zerolog (via `gobox/logger`) ·
  OIDC (via `gobox/oidcauth`) · swaggo/swag · golangci-lint.
- **Frontend:** React 19 · TypeScript 6 (`strict`) · Vite 8 with
  `@vitejs/plugin-react` · ESLint 9 flat config (typescript-eslint,
  react-hooks, react-refresh) · plain CSS with custom properties
  (`src/index.css`) · Node.js with pnpm (default) or npm,
  or Bun with `frontend/bunfig.toml`.
- **Images:** `backend/Dockerfile` (multi-stage Alpine, non-root) and
  `frontend/Dockerfile` (Node.js or Bun build, nginx runtime).
- **Dev environment:** one VS Code dev container (Debian trixie with Go and
  Node.js for tooling, optional Bun and the fish shell).

## Repository layout

| Path | Content |
| --- | --- |
| `backend/` | Go module (`go.mod`; module path `my-app` in the raw template), `configs/*.example.yml`, `scripts/sh/`, production `Dockerfile` |
| `frontend/` | Vite app (`package.json`, `src/`, `public/`, `index.html`), production `Dockerfile` |
| `.devcontainer/` | Dev container, lifecycle scripts, `.env.example` |
| `.claude/` | Rules, references, skills, commands, subagents, hooks and settings for AI agents |
| `Makefile` | Task entry point for both sides |

Go commands run inside `backend/`, frontend commands inside `frontend/` (or
through the Makefile from the root). Never put Go files outside `backend/`
or frontend code outside `frontend/`. Each Dockerfile's build context is its
own folder: everything it copies must live there.

## Backend layers and dependencies

Paths are relative to `backend/`.

| Layer | Path | Responsibility |
| --- | --- | --- |
| Entrypoints | `cmd/<binary>/main.go` | Flags, config load, call `internal/app`, start/stop the process. No business logic. One binary per lifecycle (api, worker, migrator). |
| Composition | `internal/app/` | Manual dependency injection, in order: `databases.go` → `repositories.go` → `services.go` → `usecases.go` → `handlers.go`. |
| Domain | `internal/domain/{entity,valueobject,errs}` | Entities, value objects, invariants, shared domain sentinels. No I/O. |
| Ports | `internal/port/` | Interfaces consumed by use cases: repositories, external services, `Logger`. |
| Use cases | `internal/usecase/<context>/<operation>.go` | One business operation per file; orchestrates domain + ports. |
| Inbound adapters | `internal/adapter/inbound/http/` | `handler/` (bind, validate, call one use case, map errors), `presentation/` (map results to responses), `route.go` (routes + middleware), `docs/` (generated Swagger). |
| DTOs | `internal/dto/` | HTTP request/response structs with Gin `binding` tags. |
| Outbound adapters | `internal/adapter/outbound/<tech>/` | Implement ports (e.g. `sqlite/`, `postgres/`); the only place with GORM queries, drivers and third-party clients. |
| Infrastructure | `internal/infra/{httpserver,database,log,oidc,cli}` | Thin bootstrapping wrappers over gobox. |
| Config | `internal/config/` | Typed config, `Load(Options)`, per-entry-point `Compose(ValidateX...)`. |
| Request context | `internal/userctx/` | User identity carried in `context.Context`. |

`internal/port/reader/` and `internal/domain/writer/` are reserved
placeholders; confirm their intended use with the maintainer before relying
on them and default to `internal/port/`.

- `domain` imports nothing from `adapter`, `infra`, `config` or `app`
  (GORM tags/types on entities are accepted for persistence mapping).
- `usecase` imports only `domain` and `port`, never `adapter/*` or `dto`.
- `adapter/outbound/*` implements `port` interfaces; handlers never
  implement business rules.
- Wiring happens only in `internal/app/`, called once per `cmd/*/main.go`.
  No DI framework without an explicit decision.

## Frontend structure

Today: `src/main.tsx` (mounts `<App />` in `StrictMode`), `src/App.tsx`
(root component), `src/index.css` (design tokens as CSS custom properties,
light and dark), `src/App.css`, `public/` (favicon, web manifest) and
`index.html`. Paths below are relative to `frontend/`; create a folder only
when the first file needs it.

| Path | Responsibility |
| --- | --- |
| `src/main.tsx` | Bootstraps React; global providers are added here. |
| `src/app/` | App shell: routing, layout, global providers, error boundary. |
| `src/features/<feature>/` | One business area: its components, hooks, API functions and types. |
| `src/components/` | Shared presentational components, no business logic or data fetching. |
| `src/hooks/` | Shared hooks not tied to one feature. |
| `src/api/` | HTTP client, response envelope and error types. The only code that calls `fetch`. |
| `src/index.css`, `src/styles/` | Design tokens and global styles. |

- Components get data through hooks backed by `src/api/`; they never call
  `fetch` directly.
- `components/` and `hooks/` never import from `features/`; a feature may
  import shared code, not another feature's internals.
- If a project already uses a different layout, follow it.

## How backend and frontend integrate

- **Development:** Vite serves the SPA on `:8080` and proxies `/api` to the
  API on `:3000` (`frontend/vite.config.ts`). `VITE_API_BASE_URL` (from
  `.devcontainer/.env.local`) sets the API origin; empty means same origin,
  through the proxy. The backend's `cors.allowed_origins` lists the
  frontend origin for credentialed calls.
- **Contract:** routes under `/api/v1`; responses use the gobox envelope
  `{ success, message, data, errors }`; search and pagination through
  `POST /<resource>/search`. Swagger (`backend/internal/adapter/inbound/http/docs`)
  documents it, and the frontend types in `src/api/` and `src/features/`
  mirror it.
- **Authentication:** the backend runs the OIDC login (gobox
  `middlewares.NewAuth`) and gives the browser only an HttpOnly session
  cookie. The SPA never receives or stores tokens; it sends
  `credentials: 'include'` and echoes the `csrf_token` cookie in the
  `X-CSRF-Token` header on mutating requests.
- **A contract change updates both sides in the same change:** handler,
  DTO, Swagger annotations, frontend types and calling code.
- `VITE_*` variables are embedded in the public JavaScript bundle at build
  time: never put secrets in them.

Details and snippets: `.claude/docs/fullstack-integration.md`.

## Commands

Run inside the dev container from the repository root, except `make init`
and the production image targets, which run on the host. `PKG_MANAGER` is set
by the build argument in `.devcontainer/docker-compose.yml`. Keep exactly
one matching lockfile in `frontend/` after setup. Use `pnpm-lock.yaml`
for pnpm, `package-lock.json` for npm or `bun.lock` for Bun. Check the
init steps offline with `sh .devcontainer/test-init.sh` and
`sh .devcontainer/test-frontend.sh`.

| Task | Command |
| --- | --- |
| Configure the template (host) | `make init`; one step: `make init-project`, `init-frontend`, `init-git`, `init-ai`, `init-ruflo` |
| Apply the configuration (container) | `make setup` (run on creation); one step: `make setup-git`, `setup-proxy`, `setup-go`, `setup-frontend`, `setup-shell` |
| Backend compile / vet | `cd backend && go build ./... && go vet ./...` |
| Backend tests (race detector) | `make back-test` (`go test -v -race ./...`) |
| Backend lint | `make back-lint` (`golangci-lint run`) |
| Run the API | `make back-run` (`go run ./cmd/api` in `backend/`; serves on :3000 once wired) |
| Swagger docs | `make back-swagger` |
| Frontend dev server | `make front-dev` (Vite on :8080) |
| Frontend lint | `make front-lint` (`$PKG_MANAGER run lint`, ESLint) |
| Frontend typecheck | `make front-typecheck` (`$PKG_MANAGER run typecheck`, `tsc -b`) |
| Frontend build | `make front-build` (`tsc -b && vite build` → `frontend/dist`) |
| Frontend tests | No test runner yet; `make front-test` says so and exits 0 |
| Both sides | `make dev` (API + Vite), `make lint`, `make test` |
| Production images / push | `make back-build` · `make back-deploy` · `make front-build-image` (need Docker, i.e. run on the host) |
| Start an AI session | `make ai` |
| Prepare frontend tools in a linked Git worktree | `make ai-prepare-react` (optional, from the worktree root) |
| Test agent orchestration offline | `make ai-test` (Node.js) |
| Test agent runtime integration | `make ai-test-cli` (Node.js, Git, Claude Code, simulated provider) |
| Repair AI tooling | `make ai-setup` |

## Conventions

**Shared**
- Code, comments, commit messages and versioned docs in English.
- Make the smallest coherent change; report unrelated improvements instead
  of making them.
- Never expose secrets in code, logs, docs, examples, responses or the
  frontend bundle. If you find a real credential anywhere, report its
  location without reproducing it.
- Real config files (`backend/configs/*.yml`), `.devcontainer/.env.local`
  and `frontend/.env*.local` are gitignored; only `*.example.*` files are
  versioned.
- Update `README.md`, `MANUAL.md`, Swagger annotations and these agent
  instructions in the same change that alters what they describe.

**Backend**
- Idiomatic Go, explicit composition, minimal abstraction; `snake_case.go`
  files; `context.Context` first in every I/O call.
- Before writing a logger, config loader, response envelope, paginator, OIDC
  verifier, DB factory, retry or HTTP client, use gobox
  (`.claude/docs/gobox.md`). Check gobox and `go.mod` before adding a
  dependency.
- Errors: sentinels + `fmt.Errorf("...: %w", err)`; handlers map domain
  errors to HTTP status explicitly. Log through `port.Logger`.
- Every new setting: `mapstructure` field in `internal/config`, a
  `ValidateX` composed by the entry point, and an entry in
  `configs/*.example.yml`.
- Authentication via `gobox/oidcauth`; CORS/CSRF/authorization via
  `gobox/httpserver/middlewares`. Never reimplement them.

**Frontend**
- TypeScript `strict`, no `any` without a comment explaining why; types for
  every API payload.
- Function components and hooks; keep state as local as possible; derive
  instead of duplicating state.
- Every data-driven view handles loading, error and empty states; every
  interactive element works with the keyboard and has an accessible name.
- Reuse the existing tokens in `src/index.css` and existing components
  before adding styles or components.
- A new runtime dependency (router, data fetching, state, forms, UI kit,
  CSS framework, test runner) needs approval; check `package.json` first.

## Rules and references

Read the rule for the area you are about to change before editing it, and
before creating files there. Rules are short and mandatory; references hold
patterns and rationale.

| Area | Rule | Reference |
| --- | --- | --- |
| Security across the stack: auth, CORS/CSRF, secrets, XSS | `.claude/rules/shared/security.md` | `.claude/docs/fullstack-integration.md` |
| Dockerfiles, scripts, Makefile, dev container, CI | `.claude/rules/shared/infrastructure.md` | — |
| Go code, errors, logging, config | `.claude/rules/go/go.md` | `.claude/docs/gobox.md` |
| HTTP API, handlers, DTOs | `.claude/rules/go/api.md` | `.claude/docs/api-patterns.md` |
| Persistence, entities, migrations | `.claude/rules/go/database.md` | `.claude/docs/database-patterns.md` |
| Go tests | `.claude/rules/go/testing.md` | — |
| TypeScript, frontend tooling, dependencies | `.claude/rules/typescript/typescript.md` | — |
| React components, hooks, state, forms | `.claude/rules/react/components.md` | `.claude/docs/react-patterns.md` |
| Frontend API calls, auth, errors | `.claude/rules/react/api-integration.md` | `.claude/docs/fullstack-integration.md` |
| Accessibility, responsiveness, visual consistency, SEO | `.claude/rules/react/ui.md` | `.claude/docs/ui-guidelines.md` |
| Frontend tests | `.claude/rules/react/testing.md` | — |

Procedures: `.claude/skills/implement-feature/` (feature workflow, backend,
frontend or both), `.claude/skills/validate/` (definition of done),
`.claude/skills/bootstrap-project/` (template → real project),
`.claude/skills/deploy/` (production images).

## Working agreement

**Sources of truth, in order:** (1) explicit requirements of the task;
(2) public contracts already implemented (routes, response format, DB
schema, routes and behavior users rely on in the UI); (3) this file and
`.claude/rules/`; (4) `.claude/docs/`; (5) conventions in the existing code;
(6) general engineering practice. If two sources at the same level conflict,
stop and ask.

**Before coding:** read `README.md`, look for an equivalent implementation
in the repository (and in gobox for backend concerns), and identify which
side and which layer the change belongs to.

**Delegation:** Keep routine changes direct. For parallel work assign exact
disjoint paths, check the baseline of each isolated checkout and inspect
all changes before integrating. Hand off accepted results in dependency
order. The coordinator remains responsible for combined validation. Run
`make ai-test` when changing orchestration behavior and distinguish offline
tests from provider calls.

**Definition of done:**
1. Backend changed: `go build ./...`, `go vet ./...`, `make back-lint` and
   `make back-test` pass. Frontend changed: `make front-lint`,
   `make front-typecheck` and `make front-build` pass. If a step cannot run,
   say so explicitly; never claim it passed.
2. New or changed behavior has tests (`.claude/rules/go/testing.md`,
   `.claude/rules/react/testing.md`).
3. Public contracts are preserved, or the break was explicitly approved and
   both sides were updated.
4. Documentation is updated.
5. The final report states what changed, why, and how it was validated.

**Ask for explicit approval before:**
- Incompatible API changes (response format, removed/renamed fields, HTTP verbs).
- Changing the authentication/authorization mechanism.
- Migrations that drop/rename columns or tables, or `ALTER` tables with real data.
- Deleting relevant files or modules.
- Changing framework, database or structural technology (GORM, Gin, React, Vite, ...).
- New runtime dependencies or high-impact dev dependencies (ORM, DI
  framework, message broker, router, state or data-fetching library, UI kit,
  CSS framework, test runner).
- A visual redesign, a new visual identity, or changing whether pages are
  indexed by search engines.
- Changes to gobox that affect other consumers without coordinating a version.
- Changes to the production build/deploy pipeline (Dockerfiles, nginx, CI).
- Removing tests or reducing coverage.
- Broad changes outside the requested scope.

**Never:**
- Invent requirements, product copy or architectural decisions.
- Copy or reimplement something gobox already provides.
- Skip hooks (`--no-verify`) or disable lint, type checks or tests to make a
  task pass.
- Delete the persistent caches `/go/bin`, `/go/pkg` (Go tools/modules),
  `frontend/node_modules`, the pnpm store or `~/.claude` (Claude Code
  credentials, settings and plugins). Use the package manager to change
  dependencies.
