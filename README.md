# Full Stack Devcontainer Template (Go + React)

[![Go Devcontainer](https://img.shields.io/badge/Go%20+%20React%20Devcontainer-blue?style=flat&logo=go)](https://github.com/raykavin/devcontainer-full)

Single-container full stack template (Go + React) optimized for AI coding agents, with an interactive setup and persistent caches.

> **Usage manual:** [MANUAL.md](MANUAL.md) walks through creating a project, daily development on both sides, working with Claude Code, the optional AI add-ons, building the production images and troubleshooting. This README is the overview and reference.

Merges [devcontainer-go](https://github.com/raykavin/devcontainer-go) and a React (Vite) frontend setup, with the same AI agent configuration adapted to both sides.

## Purpose

Provide one consistent environment where an AI agent (or you) can build, run, test, and lint both the backend and the frontend from the same shell. No container hopping, no split terminals, no per-machine setup. The repository ships with a hexagonal Go skeleton over [`gobox`](https://github.com/raykavin/gobox), a Vite + React + TypeScript app, and organized instructions for AI agents that cover backend, frontend and how they integrate.

## Project Layout

```
.devcontainer/          Development container: compose, Dockerfile, lifecycle scripts, .env.example
.claude/                Claude Code configuration: rules, skills, commands, subagents, hooks, settings, references
backend/                Go module (API on :3000), configs/*.example.yml, scripts/sh, production Dockerfile
frontend/               React + TypeScript (Vite on :8080), production Dockerfile (nginx)
MANUAL.md               Usage manual
AGENTS.md               Shared instructions for every AI coding agent (backend, frontend, integration)
CLAUDE.md               Claude Code entry point (imports AGENTS.md)
CLAUDE.local.example.md Template for personal Claude instructions (CLAUDE.local.md, gitignored)
.mcp.example.json       MCP server examples (gopls, GitHub, Context7); none is active by default
Makefile                Task entry point for both sides
init.sh                 Interactive configurator (runs on the host)
```

The Vite dev server proxies `/api` to the Go backend on `:3000` (see `frontend/vite.config.ts`), and the backend's example config allows the `http://localhost:8080` origin, so the frontend can call the API either through the proxy or directly.

## How to Use

Quick start below; the step-by-step version, including joining an existing project, is in [MANUAL.md](MANUAL.md).

### 1. Clone

```sh
git clone https://github.com/raykavin/devcontainer-full.git my-project
cd my-project
```

### 2. Configure

```sh
./init.sh
```

Runs on the host and needs only POSIX `sh`. Each question shows a default (press Enter to accept):

```
Project name [my-app]:
Go version (1.27/1.26) [1.27]:
Node.js version (24/22/20) [24]:
Package manager (pnpm/npm) [pnpm]:
Timezone [America/Belem]:
Git user.name / user.email / origin URL / initial branch
Install the Claude Code extension for VS Code? (y/n) [y]:
Install ECC? (y/n) [n]:
Add-ons (names or groups separated by spaces, 'all' or 'none') [ponytail grill-me caveman agent-browser find-skills web-design-guidelines]:
```

Where the answers go:

| File | Content | Versioned |
| --- | --- | --- |
| `.devcontainer/.env.local` | Project name, timezone, Git identity/remote/branch, `VITE_API_BASE_URL`, tokens. Created from `.env.example` | No |
| `.devcontainer/devcontainer.json` | Container name, `PKG_MANAGER`, AI tooling flags (`AI_INSTALL_CLAUDE`, `AI_INSTALL_ECC`, `AI_ADDONS`), Claude Code extension | Yes |
| `.devcontainer/docker-compose.yml` | Workspace container name, Go and Node.js versions, timezone build args | Yes |
| `CLAUDE.local.md` | Copied from `CLAUDE.local.example.md` when you enable Claude Code or ECC (only if missing) | No |

At the end it offers to delete itself and open VS Code directly inside the dev container (`code --folder-uri vscode-remote://dev-container+...`), so the build starts without the "Reopen in Container" click. Answer `n` to keep the script. It is idempotent and can be re-run at any time; then run "Dev Containers: Rebuild Container".

**Teammates cloning a project created from this template** (where `init.sh` may be gone) create their personal file by hand:

```sh
cp .devcontainer/.env.example .devcontainer/.env.local   # then edit it
```

The container does not start without `.devcontainer/.env.local`.

### 3. First start

`post-create.sh` runs automatically inside the container and:

1. Initializes (or validates) the Git repository and configures `user.name` / `user.email` / `origin`
2. Sets up the private Go proxy if `GO_PRIVATE_PROXY_HOST` / `GO_PRIVATE_PROXY_PORT` / `GIT_CONFIG_TOKEN` are set
3. Fixes the ownership of the named volumes and installs the AI tooling you selected (`setup-ai.sh`, see [AI tooling](#ai-tooling))
4. Runs `go mod init $PROJECT_NAME` in `backend/` (if `go.mod` is absent), `go mod tidy` and installs Go tools (`gopls`, `goimports`, `dlv`, `staticcheck`, `golangci-lint`) with `GOTOOLCHAIN=auto`, so a tool that needs a newer Go downloads that toolchain into `/go/pkg` only to build itself
5. Enables pnpm through corepack (when selected), installs the frontend dependencies and runs the frontend lint
6. Links the fish configuration and sets fish as the default shell

### 4. Steps that remain manual

- **Tokens.** Fill `GIT_CONFIG_TOKEN` (private Go proxy) and the MCP credentials in `.devcontainer/.env.local`, then rebuild. Never put them in versioned files.
- **Claude Code sign-in.** Run `claude` in the container terminal or open the Claude Code panel, and follow the login. Login is never automated; credentials persist in the `claude_code` volume.
- **Application config.** `cp backend/configs/api.example.yml backend/configs/api.yml` and fill in real values.
- **Lockfile.** Commit `frontend/pnpm-lock.yaml` after the first install; the production frontend image needs it.
- **Turning the template into a project.** Module rename, `cmd/api` wiring, frontend shell and API client, lint/CI setup: follow `.claude/skills/bootstrap-project/checklist.md`, or run `/bootstrap-project` in Claude Code.

### Reuse in an existing project

Copy `.devcontainer/`, `Makefile`, `AGENTS.md`, `CLAUDE.md`, `.claude/` and `.mcp.example.json` into any project that follows the `backend/` + `frontend/` layout, then adapt `AGENTS.md` (structure, commands, template status) and the `paths:` of the rules to that project. The post-create script skips every step whose result already exists (`.git`, `go.mod`, installed AI tooling). Details: [MANUAL.md, "Adapt the template to a new project"](MANUAL.md#11-adapt-the-template-to-a-new-project).

## Development vs Production

|               | Development                                                               | Production                                          |
| ------------- | ------------------------------------------------------------------------- | --------------------------------------------------- |
| Backend image | `mcr.microsoft.com/devcontainers/go` (prebuilt, MCR)                      | `backend/Dockerfile` (multi-stage Alpine, non-root) |
| Frontend      | Vite dev server on :8080                                                  | `frontend/Dockerfile` (Node build, nginx runtime)   |
| Node.js       | Copied from the official `node` image on Docker Hub (multi-stage, no nvm) | Official `node` image (build stage only)            |

The production Dockerfiles live directly in `backend/` and `frontend/`, so each build's context matches the folder it's building:

```sh
docker build -f backend/Dockerfile  -t myapp-api:1.0.0 backend/
docker build -f frontend/Dockerfile --build-arg VITE_API_BASE_URL=https://api.example.com -t myapp-web:1.0.0 frontend/
# or: make back-build / make front-build-image   (run on the host; Docker is not available inside the dev container)
```

## Makefile Targets

```
make back-run           # Run the Go API (go run ./cmd/api; a placeholder until wired)
make back-test          # Backend tests with the race detector
make back-lint          # golangci-lint
make back-swagger       # Generate Swagger docs
make back-mocks         # Generate backend mocks with mockgen (MOCK_ARGS=...)
make back-build         # Production backend image
make back-deploy        # Push the backend image
make front-dev          # Vite dev server on :8080
make front-lint         # ESLint
make front-typecheck    # tsc -b
make front-test         # Frontend tests (prints a notice until a test runner is added)
make front-build        # Production frontend build (frontend/dist)
make front-build-image  # Production frontend image
make dev                # Backend and frontend together
make test               # back-test + front-test
make lint               # back-lint + front-lint
make ai                 # Open Claude Code with Sonnet and an Opus advisor
make ai-setup           # Install or repair the optional AI tooling (inside the container)
```

`front-lint` and `front-test` fall back to a notice only when `package.json` has no such script; a failing script fails the target.

## Persistent Caches

Named volumes survive container rebuilds:

```
go_bin         →  /go/bin
go_pkg         →  /go/pkg
node_modules   →  /workspaces/frontend/node_modules
pnpm_store     →  ~/.local/share/pnpm/store
claude_code    →  ~/.claude   (Claude Code credentials, settings, history, plugins, skills, ~/.claude.json)
postgres_data  →  Postgres data of the dev database service
```

`CLAUDE_CONFIG_DIR=/home/vscode/.claude` keeps `.claude.json` (onboarding, trusted folders, MCP approvals) inside the volume as well.

## AI Agents

### How the instructions are organized

| Location | Type | Loaded |
| --- | --- | --- |
| `AGENTS.md` | Shared instructions for every agent: purpose, stack, backend layers, frontend structure, how both sides integrate, commands, conventions, approval gates, definition of done | Every session (Claude Code imports it from `CLAUDE.md`; other agents read it natively) |
| `CLAUDE.md` | Claude Code-specific notes: context loading, skills, commands, subagents, guardrails, MCP, how to use plugins and add-ons | Every Claude Code session |
| `CLAUDE.local.md` | Your personal notes and preferences (gitignored) | Every session, if present |
| `.claude/rules/shared/*.md` | Rules for both sides: security, infrastructure | Only when Claude reads or edits matching files (`paths:`) |
| `.claude/rules/go/*.md` | Go code, HTTP API, persistence, Go tests | Same, for `backend/` files |
| `.claude/rules/typescript/*.md` | TypeScript, frontend tooling and dependencies | Same, for `frontend/` TypeScript and config files |
| `.claude/rules/react/*.md` | Components, hooks, state and forms; API integration; accessibility, responsiveness, visual consistency and SEO; frontend tests | Same, for `frontend/src/` files |
| `.claude/docs/*.md` | References: gobox catalog, API and persistence patterns, backend ↔ frontend integration, React patterns, UI guidelines (internal vs public) | Only when a rule or skill points to them |
| `.claude/skills/*/SKILL.md` | Procedures: `/implement-feature`, `/validate`, `/handoff`, `/bootstrap-project`, `/deploy` | Description always (except the user-only `/bootstrap-project` and `/deploy`); body when invoked |
| `.claude/commands/*.md` | User shortcuts: `/fix-issue`, `/review-changes`, `/add-tests`, `/add-mock`, `/add-config`, `/audit-deps`, `/add-component`, `/connect-endpoint`, `/review-ui` (list in `CLAUDE.md`) | Only when you type them |
| `.claude/agents/*.md` | `Explore` for file searches, `code-reviewer`, `security-auditor` and `ui-reviewer` for read-only reviews | When delegated to |
| `.claude/hooks/validate-bash.sh` | `PreToolUse` guard for Bash commands | On every Bash tool call |
| `.claude/hooks/check-edited-file.sh` | `PostToolUse` check of the file just written: ESLint (errors only) for `frontend/**/*.ts(x)`, `gofmt -l` for `backend/**/*.go`. Never modifies files; no type check, build or tests | After each Edit/Write |
| `.claude/settings.json` | Shared permissions, hook registration, MCP approval | Every session |
| `.claude/settings.local.json` | Your personal overrides (gitignored) | Every session, if present |

**Why `AGENTS.md` lives at the repository root.** The root is where agents look for it (Codex, Cursor, Copilot, Gemini and others read `./AGENTS.md`). Claude Code reads `AGENTS.md` on its own only when no `CLAUDE.md` exists. Here `CLAUDE.md` imports it with `@AGENTS.md`, so both share one source and no rule is duplicated.

Startup context stays small: only `CLAUDE.md`, `AGENTS.md` and your `CLAUDE.local.md` load in every session. Rules, references and procedures load when the task needs them, and only for the side being changed.

### AI tooling

`init.sh` asks whether to install Claude Code and ECC, then which add-ons to install (only when one of the two is enabled). Everything is installed **inside the container** by `.devcontainer/setup-ai.sh`; nothing is required on the host.

| Choice | What happens |
| --- | --- |
| Claude Code = yes | `anthropic.claude-code` is enabled in `devcontainer.json` (VS Code installs it when the container is created) and the Claude Code CLI is installed with the [official native installer](https://code.claude.com/docs/en/setup) into `~/.local/bin`, linked to `/usr/local/bin/claude`. The extension bundles its own binary for the chat panel; the CLI adds `claude` to the terminal. |
| ECC = yes | [ECC](https://github.com/affaan-m/ECC) is installed as a Claude Code plugin at user scope with the commands from its README: `claude plugin marketplace add affaan-m/ECC` and `claude plugin install ecc@ecc`. Needs the Claude Code CLI (installed automatically), Git and Node.js 18+. |
| Add-ons | Each selected add-on is installed with its project's official method (table below). |
| Both = no | The extension line is commented out, no add-on is offered and `setup-ai.sh` exits without installing anything. |

**Node.js.** The dev container image already ships the Node.js version chosen in `init.sh`; `setup-ai.sh` never replaces it. ECC and ponytail hooks need Node.js 18+, and the `skills` installer used by every skill add-on needs 22.20+. With Node.js 20, skill add-ons are skipped and reported; choose 22 or 24 to get them.

Behavior:

- **Idempotent.** Each step checks the current state first. Re-running `init.sh`, `make ai-setup` or rebuilding the container never duplicates installs. Plugins and skills persist in the `claude_code` volume and are skipped when present; the Claude Code CLI, the agent-browser CLI and its Chrome live in the container and are reinstalled once per new container.
- **Project files are untouched.** ECC and the add-ons are installed at user scope (`~/.claude`), so `.claude/`, `CLAUDE.md`, `AGENTS.md` and the MCP files stay as versioned. Existing skills in `~/.claude/skills` are never overwritten, and an add-on whose name matches one of the project's skills or commands is refused (a user skill would take precedence over the project's).
- **Partial installs and retries.** Add-ons are installed one by one; a failure doesn't stop the others. `post-create.sh` continues and prints what failed. Fix the cause (usually network or proxy) and run `make ai-setup`: finished parts are skipped.
- **Changing your mind.** Re-run `./init.sh` (or edit `AI_INSTALL_*`, `AI_ADDONS` and the `ai:claude-extension` line in `devcontainer.json`) and rebuild or run `make ai-setup`. Disabling a choice stops future installs but does not uninstall what is already in the volume. To remove: `claude plugin uninstall ecc@ecc` or `ponytail@ponytail` for plugins; delete the folder under `~/.claude/skills/` for skills.

**ECC cost and overlaps.** ECC 2.2.3 adds 427 skills and 72 agents, about 35k tokens of always-on context per session (`claude plugin details ecc@ecc`). Its components live under the `ecc:` namespace, so nothing is installed twice, but several overlap with this repository and with the add-ons: `ecc:react-reviewer`, `ecc:typescript-reviewer`, `ecc:a11y-architect`, `ecc:seo-specialist` (agents) and `ecc:seo`, `ecc:accessibility`, `ecc:frontend-design-direction`, `ecc:react-testing` (skills). Don't also run ECC's `install.sh` or `npx ecc-universal` installers: stacking install methods duplicates skills and hooks. How to use ECC with this template: [MANUAL.md, "Use ECC with this template"](MANUAL.md#9-use-ecc-with-this-template).

### Add-ons

Selected by name or by group in `init.sh`. Groups: `workflow` (ponytail, grill-me, caveman, find-skills), `browser` (agent-browser), `design` (the six design skills), `uizze` (the four UIZZE skills), `seo` (seo-audit, ai-seo); `all` and `none` also work. Default: `ponytail grill-me caveman agent-browser find-skills web-design-guidelines`.

| Add-on | Group | Source (license) | Installed as | What it gives you |
| --- | --- | --- | --- | --- |
| `ponytail` | workflow | [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail) (MIT) | Plugin `ponytail@ponytail`, user scope | Always-on "smallest working solution" mode, set by its hooks at every session start; `/ponytail [lite\|full\|ultra\|off]`, `/ponytail-review`, `/ponytail-audit` |
| `grill-me` | workflow | [mattpocock/skills](https://github.com/mattpocock/skills) (MIT) | Skills `grill-me` + `grilling` | `/grill-me`: Claude interviews you about a plan until you agree on every decision |
| `caveman` | workflow | [JuliusBrussee/caveman](https://github.com/JuliusBrussee/caveman) (Apache-2.0) | Skill `caveman` only | `/caveman`: terse replies that keep every technical detail, until "stop caveman" |
| `find-skills` | workflow | [vercel-labs/skills](https://github.com/vercel-labs/skills) (MIT) | Skill `find-skills` | Claude searches skills.sh and installs more skills with `npx skills` when you ask for a capability |
| `agent-browser` | browser | [vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser) (Apache-2.0) | npm CLI `agent-browser` + Chrome for Testing (`agent-browser install --with-deps`, about 0.5 GB with system libraries) + skill `agent-browser` | Browser automation: open the running app, click through flows, screenshots, accessibility snapshots |
| `web-design-guidelines` | design | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) (MIT) | Skill `web-design-guidelines` | Reviews UI files against Vercel's [Web Interface Guidelines](https://github.com/vercel-labs/web-interface-guidelines) (snapshot bundled, no network) and reports `file:line` findings |
| `anti-ui-slop` | design, uizze | [uizze/uizze](https://github.com/uizze/uizze) (Apache-2.0, see its NOTICE) | Skill `anti-ui-slop` | UIZZE's workflow against generic UI: work from the product, a design contract, required states and a finish gate. Pre-approves `WebFetch` while active; optional paid UIZZE MCP |
| `ui-design` | design, uizze | [uizze/uizze](https://github.com/uizze/uizze) (Apache-2.0) | Skill `ui-design` | Design or improve screens (new work, operate/dashboard, polish, distill, audit playbooks), preserving an established visual system |
| `image-to-ui` | design, uizze | [uizze/uizze](https://github.com/uizze/uizze) (MIT) | Skill `image-to-ui` | Implements a screenshot or mockup 1:1 in the project's stack, then renders and compares |
| `ui-radar` | design, uizze | [uizze/uizze](https://github.com/uizze/uizze) (MIT) | Skill `ui-radar` | Searches real web/iOS UI references in UIZZE's public catalog (`uizze.com/api/search`) to answer one design question |
| `canvas-design` | design | [anthropics/skills](https://github.com/anthropics/skills) (Apache-2.0; bundled fonts under OFL) | Skill `canvas-design` (about 5.6 MB with fonts) | Posters, illustrations and other static visual assets as PNG/PDF. Not for app UI |
| `seo-audit` | seo | [coreyhaines31/marketingskills](https://github.com/coreyhaines31/marketingskills) (MIT) | Skill `seo-audit` | Technical and on-page SEO audit of public pages |
| `ai-seo` | seo | [coreyhaines31/marketingskills](https://github.com/coreyhaines31/marketingskills) (MIT) | Skill `ai-seo` | Visibility of public content in AI answers (AEO/GEO, `llms.txt`) |

Skills are installed with the official [`skills`](https://github.com/vercel-labs/skills) installer (`npx skills add <repo> --skill <name> --global --agent claude-code --copy`), with its telemetry disabled. `--copy` writes real files to `~/.claude/skills/`, inside the `claude_code` volume. To update one, delete its folder and run `make ai-setup`, or run that command again for it.

**How they apply.** Installing an add-on changes nothing in the project. `CLAUDE.md` tells Claude to use the design add-ons only for design work (new screens, approved redesigns, UI reviews, mockups, visual assets) and the SEO add-ons only for public pages; routine work follows `.claude/rules/react/ui.md` and the existing visual system, and redesigns, indexing and content strategy still need approval. `ui-radar` sends its query to uizze.com and `anti-ui-slop` may fetch web references (it pre-approves `WebFetch`); `seo-audit` and `ai-seo` read an optional `.agents/product-marketing.md` (or `.claude/product-marketing.md`) context file, which the template does not create. Usage and examples: [MANUAL.md, "Optional add-ons"](MANUAL.md#optional-add-ons).

**ECC rule packs (optional, manual).** Claude Code plugins cannot ship rules, so ECC's README documents copying them by hand. They are not automated here: the `common` pack has no `paths:` scope, loads in every session, and includes guidance that conflicts with idiomatic Go. If you want them, copy only the path-scoped packs you need (e.g. `golang`, `typescript`) into `~/.claude/rules/ecc/`.

### MCP servers

| Server | Purpose | Prerequisites |
| --- | --- | --- |
| `gopls` | Go code intelligence (search, references, diagnostics, vulncheck), started inside `backend/` | None; `gopls` is installed by `post-create.sh`. Pre-approved in `.claude/settings.json` (`enabledMcpjsonServers`) once you accept the folder trust prompt |
| `github` | GitHub issues, PRs and code (read-only via `X-MCP-Readonly`) | `GITHUB_PERSONAL_ACCESS_TOKEN` |
| `context7` | Up-to-date library documentation (React, Vite, TypeScript, Go libraries) | `CONTEXT7_API_KEY` (free key at context7.com) |

All three live in `.mcp.example.json`; no MCP server is active until you enable it. Credentials are always referenced as `${VAR}` and expanded from the container environment, never written into the files. The `gopls` entry runs `gopls mcp` from `backend/` (the Go module is not at the repository root).

To enable a server:

1. For `github`/`context7`, put the credential in `.devcontainer/.env.local` and rebuild the container, so the variable exists inside it.
2. Choose the scope:
   - **Shared with the team:** copy the server entries you want from `.mcp.example.json` into `mcpServers` in `.mcp.json` (or `cp .mcp.example.json .mcp.json` and delete the ones you don't use) and commit it. Each developer approves the servers on first use; `gopls` is already pre-approved.
   - **Only for you:** add the server at local scope (stored in `~/.claude.json`, inside the volume):

     ```sh
     claude mcp add --scope local gopls -- sh -c 'cd "$(git rev-parse --show-toplevel)/backend" && exec gopls mcp'
     claude mcp add-json github '{"type":"http","url":"https://api.githubcopilot.com/mcp/","headers":{"Authorization":"Bearer ${GITHUB_PERSONAL_ACCESS_TOKEN}","X-MCP-Readonly":"true"}}' --scope local
     ```
3. Check with `claude mcp list` or `/mcp` inside Claude Code.

## Notes

- This is a personal template, meant to evolve over time
- Default shell inside the container is fish
- Go versions offered by `init.sh` are the ones with `-trixie` tags on `mcr.microsoft.com/devcontainers/go`
- `gopls` is configured to ignore `frontend/`, so Go tooling stays fast in the monorepo
- Official Claude Code references: [memory](https://code.claude.com/docs/en/memory), [settings](https://code.claude.com/docs/en/settings), [MCP](https://code.claude.com/docs/en/mcp), [skills](https://code.claude.com/docs/en/skills), [subagents](https://code.claude.com/docs/en/sub-agents), [hooks](https://code.claude.com/docs/en/hooks), [dev containers](https://code.claude.com/docs/en/devcontainer)

---

Built to make full stack development with AI agents easier.
