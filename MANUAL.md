# Usage Manual

Step-by-step guide to working with this template: creating a project,
day-to-day development of the backend and the frontend inside the dev
container, working with Claude Code and the optional add-ons, building the
production images and fixing common problems.

`README.md` is the overview and reference (layout, `make init` answers, init and setup steps, AI
tooling behavior, add-on sources, MCP details); this manual links to it
instead of repeating it. Architecture and coding rules live in `AGENTS.md`.

## Contents

1. [Prerequisites](#1-prerequisites)
2. [Create a project from the template](#2-create-a-project-from-the-template)
3. [Join an existing project](#3-join-an-existing-project)
4. [Configure the environment](#4-configure-the-environment)
5. [Daily development](#5-daily-development)
6. [Turn the template into an application](#6-turn-the-template-into-an-application)
7. [Work with Claude Code](#7-work-with-claude-code)
8. [Manage the optional AI tooling](#8-manage-the-optional-ai-tooling)
9. [Use ECC with this template](#9-use-ecc-with-this-template)
10. [Extend the AI setup](#10-extend-the-ai-setup)
11. [Adapt the template to a new project](#11-adapt-the-template-to-a-new-project)
12. [Build and publish the production images](#12-build-and-publish-the-production-images)
13. [Persistent data and resets](#13-persistent-data-and-resets)
14. [Troubleshooting](#14-troubleshooting)

## 1. Prerequisites

On the host you only need:

- Docker with Compose v2 (Docker Engine on Linux, Docker Desktop on macOS or
  Windows).
- VS Code with the Dev Containers extension
  (`ms-vscode-remote.remote-containers`).
- Git, `make` and a POSIX shell to run `make init` (Linux, macOS or WSL).
- Optional: the `code` command on your `PATH`, so `make init` can open the
  container for you.

The container installs Go, the selected frontend tools and any enabled AI
tools. Nothing else is required on the host.

## 2. Create a project from the template

1. Clone the template under the new project's name and run the configurator:

   ```sh
   git clone https://github.com/raykavin/devcontainer-go-react.git my-app
   cd my-app
   make init
   ```

2. Answer the questions (Enter accepts the default shown in brackets). The
   steps run in this order: project name, Go version and timezone
   (`init-project`); frontend runtime, Node.js with pnpm or npm, or Bun
   (`init-frontend`); Git identity, remote and initial branch (`init-git`);
   Claude Code, ECC and add-ons (`init-ai`, section 8); the Ruflo profile
   (`init-ruflo`). Each step saves its answers when it finishes. The
   [setup table](README.md#2-configure) shows where the template saves each
   answer.

3. At the end, `make init` prints the configuration and offers to open VS
   Code directly in the dev container. Answer `n` to open it later: run
   `make init-open`, or open the folder in VS Code and run **Dev Containers:
   Reopen in Container**.

4. Wait for the first build. The container runs `make setup`, which
   configures Git, the optional private Go proxy, the AI tooling, Ruflo,
   `go.mod`, the Go tools, the frontend dependencies and the shell; follow
   its progress in the terminal VS Code opens. It takes a few minutes the
   first time; later rebuilds reuse the cached volumes and skip what is
   already installed. Steps, order and dependencies: README,
   [Initialization and setup](README.md#initialization-and-setup).

5. Check the environment in the container terminal:

   ```sh
   go version && golangci-lint version
   echo "$PKG_MANAGER"                  # pnpm, npm or bun
   "$PKG_MANAGER" --version
   make help
   claude --version                     # if you chose Claude Code or ECC
   ```

6. Finish the manual steps: tokens in `.devcontainer/.env.local`
   (section 4), application config
   (`cp backend/configs/api.example.yml backend/configs/api.yml`) and the
   Claude Code sign-in (section 7).

### Change one setting later

Every answer belongs to one step, and a step can run alone. It offers the
current values as defaults and edits only its own files:

| To change | On the host | Then |
| --- | --- | --- |
| Project name, Go version, timezone | `make init-project` | Rebuild the container |
| Frontend runtime, Node.js version, package manager | `make init-frontend` | Rebuild the container (below) |
| Git identity, remote, initial branch | `make init-git` | Rebuild the container |
| Claude Code, ECC, add-ons | `make init-ai` | Rebuild, or `make ai-setup` in the container for new add-ons |
| Ruflo profile | `make init-ruflo` | `make ruflo-setup` in the container |
| Check the current values | `make init-summary` | — |

Inside the container, re-run a setup step the same way: `make setup-go`,
`make setup-frontend`, `make setup-proxy`, `make ai-setup` or the whole
`make setup`. Finished work is skipped.

### Changing the frontend runtime

Use `make init-frontend` on the host or edit
`services.workspace.build.args.PKG_MANAGER` in
`.devcontainer/docker-compose.yml`. The choices are
`pnpm` (default), `npm` and `bun`. The dev image exports the value for every
shell. When upgrading an older template, move any `PKG_MANAGER` override from
`devcontainer.json` to Compose and remove the old entry.

- **Node.js** asks for the version and package manager. Use `pnpm-lock.yaml`
  for pnpm or `package-lock.json` for npm.
- **Bun** skips those questions. The image adds Bun and bunx and keeps Node.js
  24 for optional AI tools. Keep `frontend/bunfig.toml` so `bun run` uses Bun
  for Vite, TypeScript and ESLint even when Node is installed. Commit `bun.lock`.

For an existing project, make the switch on a branch. Preserve the current
lockfile in Git and review the migration with your team. Setup refuses a
conflicting lockfile and never deletes one. Keep only the selected manager's
lockfile in `frontend/`. If you need the container to create the new lockfile,
move the old one out of `frontend/` first. A fresh install may resolve different
versions. Rebuild the container, review the generated lockfile, then run
`make front-lint`, `make front-typecheck` and `make front-build`. Commit
the lockfile and Compose selection together.

## 3. Join an existing project

After cloning a project created from this template:

```sh
make init-git    # creates .devcontainer/.env.local and asks for your Git identity
# add any tokens you need to .devcontainer/.env.local
cp backend/configs/api.example.yml backend/configs/api.yml
# edit backend/configs/api.yml with real values for local development
```

`make init-git` changes only your gitignored `.env.local`; the project's
versioned choices (Go and Node.js versions, package manager, AI tooling,
Ruflo profile) stay as committed. To create the file by hand instead:
`cp .devcontainer/.env.example .devcontainer/.env.local`, then edit it.

Then open the folder in VS Code and run **Dev Containers: Reopen in
Container**. The container does not start without `.devcontainer/.env.local`.

Both files are gitignored and stay on your machine. If you want personal
Claude Code instructions, also copy `CLAUDE.local.example.md` to
`CLAUDE.local.md` (section 7). The AI tooling selection (`AI_INSTALL_*`,
`AI_ADDONS`) is versioned in `.devcontainer/devcontainer.json`, so you get
the team's choice; change it locally as described in section 8.

## 4. Configure the environment

### Personal settings: `.devcontainer/.env.local`

Loaded into the container by `docker-compose.yml` (`env_file`). Never commit
it; `.devcontainer/.env.example` is the versioned template.

| Variable | Used for |
| --- | --- |
| `PROJECT_NAME` | `go mod init` in `backend/` on the first start |
| `TZ` | Container timezone |
| `GIT_CONFIG_DEV_USERNAME`, `GIT_CONFIG_DEV_EMAIL` | `git config --global user.name/user.email` |
| `GIT_REPO_ADDRESS`, `GIT_INIT_DEFAULT_BRANCH` | `origin` remote and initial branch |
| `VITE_API_BASE_URL` | API origin for the Vite dev server. Empty means same origin through the `/api` proxy. Public: it ends up in the browser |
| `GIT_CONFIG_TOKEN`, `GO_PRIVATE_PROXY_HOST`, `GO_PRIVATE_PROXY_PORT` | Private Go module proxy (all three required) |
| `GITHUB_PERSONAL_ACCESS_TOKEN`, `CONTEXT7_API_KEY` | Optional MCP servers |

Rules:

- Values are read literally. Wrap a value in single quotes if it contains
  `$` or ` #`.
- Changes apply only to a new container: run **Dev Containers: Rebuild
  Container**. Reloading the window is not enough.
- Every lifecycle step is idempotent, so rebuilding is always safe.
- Compose stores the versioned frontend choice in the `PKG_MANAGER` build
  argument. The AI flags live in `devcontainer.json`. Keep personal values
  and tokens out of both files.

### Private Go module proxy

When `GO_PRIVATE_PROXY_HOST`, `GO_PRIVATE_PROXY_PORT`,
`GIT_CONFIG_DEV_USERNAME` and `GIT_CONFIG_TOKEN` are all set,
`make setup-proxy` (`.devcontainer/setup/proxy.sh`) runs on container
creation. It starts a local nginx TLS proxy for the host, points the host
name to it in `/etc/hosts`, configures Git to authenticate with your token
and sets `GOPRIVATE`, `GONOSUMDB` and `GONOPROXY`. The token is written only
to the container's Git configuration, never to the repository. nginx does
not survive a container restart: run `make setup-proxy` again, which keeps
the certificate and only reloads or starts nginx.

### Application configuration

- **Backend:** `backend/configs/api.yml`, copied from
  `backend/configs/api.example.yml`. The real file is gitignored and holds
  secrets (OIDC client secret, DSN). Sections: `application`, `server`,
  `oidc`, `cors`, `databases`; every field is documented in
  `backend/internal/config/config.go`. Add settings with `/add-config` in
  Claude Code, or by hand following `.claude/rules/go/go.md`
  ("Configuration").
- **Frontend:** only `VITE_*` variables reach the code, through
  `import.meta.env`, and they are embedded in the public bundle. Never put
  secrets in them. Declare each one in `frontend/src/vite-env.d.ts`
  (`.claude/docs/fullstack-integration.md`). Personal overrides go in
  `frontend/.env.local` (gitignored).
- **CORS:** the backend's `cors.allowed_origins` must list the frontend
  origin (`http://localhost:8080` in the example) when the frontend calls
  the API directly with credentials.

## 5. Daily development

All commands run in the container terminal (fish shell) from the repository
root. The full list is `make help`.

| Task | Backend | Frontend |
| --- | --- | --- |
| Run | `make back-run` (API on :3000) | `make front-dev` (Vite on :8080) |
| Both | `make dev` | |
| Compile / type-check | `cd backend && go build ./... && go vet ./...` | `make front-typecheck` (`tsc -b`) |
| Lint | `make back-lint` | `make front-lint` (ESLint) |
| Tests | `make back-test` (race detector) | `make front-test` (a notice until a test runner is added) |
| Production build | `make back-build` (image, on the host) | `make front-build` (`frontend/dist`) |
| Docs | `make back-swagger` | |
| Debug | VS Code **Run and Debug** → "API Launcher" (Delve) | "Frontend Launcher", or "Fullstack Launcher" for both |

Both ports are forwarded to the host, so open `http://localhost:8080` in
your browser. `make lint` and `make test` run both sides.

Notes:

- `backend/cmd/api/main.go` is a placeholder until you wire it (section 6).
  The debug launcher passes `-config configs/api.yml`; `make back-run`
  passes no flags, so give the flag a default or update the target when you
  wire `cmd/api`.
- Go tools live in `/go/bin` and frontend packages in the `node_modules` and
  pnpm store volumes; all survive rebuilds.
- The template has no `backend/.golangci.yml` yet, so golangci-lint runs
  with its defaults until you add one.
- The VS Code "Frontend Launcher" runs `make front-dev` for all three managers.
- In `frontend/`, add dependencies with `pnpm add <pkg>`, `npm install <pkg>`
  or `bun add <pkg>` according to the project selection. New
  runtime dependencies (router, state, data fetching, UI kit, test runner)
  are a decision: `AGENTS.md` lists them under approvals.

### Where new code goes

The backend layers and the frontend structure, with their dependency rules,
are in `AGENTS.md`. A typical full-stack feature touches, in order:

| Step | Location |
| --- | --- |
| Entity, value objects, business rules | `backend/internal/domain/` |
| Repository or external service interface | `backend/internal/port/` |
| Business operation (one file per operation) | `backend/internal/usecase/<context>/` |
| Database or third-party implementation | `backend/internal/adapter/outbound/<tech>/` |
| Request/response structs | `backend/internal/dto/` |
| HTTP handler, presenter, route, Swagger | `backend/internal/adapter/inbound/http/` |
| Wiring | `backend/internal/app/` |
| API client (once per project) | `frontend/src/api/` |
| Feature types, API functions, hooks, components | `frontend/src/features/<feature>/` |
| Shared components and hooks | `frontend/src/components/`, `frontend/src/hooks/` |
| Tests | Next to the code (`*_test.go`; `*.test.tsx` once a runner exists) |

Before writing backend infrastructure code (logger, config, pagination,
OIDC, database factory, HTTP client, retry), check whether
[gobox](https://github.com/raykavin/gobox) already provides it
(`.claude/docs/gobox.md`). The frontend API client, error handling and
authentication flow follow `.claude/docs/fullstack-integration.md`.

### Definition of done

Backend changes pass `go build ./...`, `go vet ./...`, `make back-lint` and
`make back-test`; frontend changes pass `make front-lint`,
`make front-typecheck` and `make front-build`. New behavior has tests,
public contracts are preserved (or both sides updated with approval) and the
docs are updated. The full list and the changes that need approval are in
`AGENTS.md` ("Working agreement").

## 6. Turn the template into an application

The skeleton has real infrastructure wrappers and a starter frontend, but
the application is not wired yet. Run `/bootstrap-project` in Claude Code,
or follow `.claude/skills/bootstrap-project/checklist.md` by hand. It
covers:

- decisions to confirm (module path, ID type, schema strategy, production
  database, frontend router, data fetching, styling, test runner, internal
  or public app, deployment topology);
- renaming the module and wiring `backend/cmd/api/main.go` (config, logger,
  database, `internal/app`, HTTP and health servers with graceful shutdown);
- the frontend shell, the API client and the authentication flow;
- configuration, lint config, CI for both sides, the frontend lockfile and docs;
- known template issues to fix before the first production build
  (section 12).

## 7. Work with Claude Code

### First session

1. Open the Claude Code panel in VS Code, or run `claude` in the terminal,
   and sign in. Sign-in is never automated; credentials persist in the
   `claude_code` volume, so you sign in once per machine, not per rebuild.
2. Accept the folder trust prompt. Until you do, the project's permissions,
   hooks and MCP approvals in `.claude/settings.json` are ignored.
3. Optional: create `CLAUDE.local.md` from `CLAUDE.local.example.md`
   (`make init-ai` does it for you) with personal preferences. It is gitignored
   and loads in every session. Never put credentials in it.

Claude reads `CLAUDE.md` and `AGENTS.md` at startup, and the rules in
`.claude/rules/` when it touches matching files: Go rules for `backend/`,
TypeScript and React rules for `frontend/`, shared rules for security and
infrastructure files on both sides. You don't need to repeat the project's
conventions in your prompts.

### Named sessions

Use this optional mode to work with terminals you control. Start from a
trusted repository with a committed HEAD. Open four terminals as the same
user in the same container and run one line in each from the project root.

```sh
make ai-polaris
make ai-sirius
make ai-vega
make ai-rigel
```

Each command starts only its own session. You can omit an unused writer.
For a dedicated code review session, run `make ai-nash` in a fifth terminal.
Otherwise Polaris delegates Nash's review to the existing `code-reviewer`
subagent on demand. Use one review route per revision.

Polaris coordinates with Sonnet and the Opus advisor. Sirius owns the Go code
in `backend/`. Vega handles React and TypeScript in `frontend/`. Each writer gets a fresh
`--worktree` based on local HEAD. Uncommitted changes stay in the main
checkout. Rigel and Nash use that checkout without direct editing or
delegation tools. They retain Bash, so their instructions limit its use
to testing and inspection for Rigel and read-only inspection for Nash.

For Vega, `AI_PREPARE_REACT_WORKTREE=1 make ai-vega` opts into the existing
frontend preparation hook before the first source edit. It requires a
committed manifest and matching lockfile. Leave it off for manual setup.

In Polaris, run `/list-agents` and confirm the local names and working
directories. Then try the following request.

```text
/orchestrate sessions Implement the agreed search contract in the Go handler and React screen, then check the acceptance criteria and review the diff.
```

Polaris sends the agreed contract, task ID, baseline, owned paths and checks
to each selected writer. The writers leave their changes uncommitted.
Polaris verifies the reports and integrates the changes. Two independent
checks can then run in parallel on the same revision.

- **Rigel (QA)** tests behavior against the acceptance criteria. The report
  includes expected and observed results, failures and skipped checks.
- **Nash (code review)** checks the diff for correctness, architecture,
  security risks, performance and test quality. Findings include severity
  and source locations.

Polaris checks both reports, coordinates fixes and runs `/validate`.
Keep worktrees until integration is verified.
For a new baseline, start new writers after closing the old sessions.
Only publish or merge with explicit approval.

**If a session is missing**, check `claude --version`, project trust and
[local messaging](https://code.claude.com/docs/en/cross-session-messaging).
The CLI needs access to local sockets. If messaging is unavailable, paste
each unsent assignment into its intended terminal and return the JSON
report to Polaris. Relay QA and dedicated code review reports separately.
If delivery is uncertain, check the receiving terminal before resending
or switching to a subagent.

**Custom names** are optional. Set any of `AI_POLARIS_NAME`,
`AI_SIRIUS_NAME`, `AI_VEGA_NAME`, `AI_RIGEL_NAME` and `AI_NASH_NAME` in
`.devcontainer/.env.local` and rebuild, or export the same values in all
terminals before launch. For example, `export AI_POLARIS_NAME=Orion`
renames the lead while the command stays `make ai-polaris`. Use distinct
names with letters, digits, dots, underscores or hyphens. Avoid a leading
hyphen. For individual work, `make ai` has no profile or roster.

### Coordinate a complex change

Start `make ai`. Try `/orchestrate pipeline Trace the request flow and verify the contract`
for dependent stages. Use `/orchestrate workers Implement the agreed API and React changes`
after agreeing on the shared interfaces and tests. The coordinator checks
the current commit, assigns exact files to `go-implementer` and `react-implementer` and
inspects the worktrees before integration. Uncommitted inputs stay in
the main session. The coordinator runs the combined checks there.

For automatic React preparation, commit the frontend manifest and matching
lockfile, then start `AI_PREPARE_REACT_WORKTREE=1 make ai`. Leave the flag unset
to disable automatic installs. To prepare one linked tree manually, open
its root and run `make ai-prepare-react`. The helper checks ESLint, TypeScript
and Vite. If a tree has an incomplete installation, keep its changes and
use a fresh tree or finish in the main checkout. See the
[preparation guide](.claude/docs/orchestration.md#react-worktree-preparation).

Check each JSON handoff against the actual worktree, including untracked
files. In `/orchestrated-run`, inspect `reason` on rejected reports and
`summaryReason` on rejected synthesis. Keep successful siblings and resolve
the missing evidence before integration. A received report still requires
independent verification.

Use `/orchestrate compare` or `swarm` for independent hypotheses. Request
`mesh` for a direct peer exchange or `hierarchical` for one lead with
specialists. These investigations are read only. Check `/tasks` or
`/workflows` for actual runs. Ruflo remains optional.

Run `make ai-test` for the offline suite and `make ai-test-cli` for the
installed CLI with a local simulated provider. See the
[orchestration guide](.claude/docs/orchestration.md) for structured
inputs, costs and how to handle blocked or incomplete results.

### Start a Sonnet session with an Opus advisor

From the project root inside the container, run `make ai`. It starts
`claude --model sonnet --advisor opus` for this session. Sonnet edits files,
runs checks and can ask Opus for guidance on a difficult decision. `Explore`
uses Haiku for file searches. In an application built from this template,
ask it to trace a request from its React caller to its Go handler and cite
both locations.

To use the same models when starting from VS Code, merge these two keys
into your `.claude/settings.local.json` and open a new Claude session.

```json
{
  "model": "sonnet",
  "advisorModel": "opus"
}
```

Check `/advisor` for the selected advisor and `/tasks` for the model of a
running subagent. The transcript shows `Advising` and the result when an
advisor call occurs. The advisor is experimental and requires a compatible
CLI, provider and model pair. If unavailable, `claude --model opusplan`
uses Opus in plan mode and Sonnet for execution when both are available.
See the [advisor requirements](https://code.claude.com/docs/en/advisor#requirements).

To measure usage, run the same task in two fresh checkouts of the same
commit. Use your usual setup in one and `make ai` in the other. Record
`/usage` before and after each run and compare API cost or subscription
usage alongside validation results and rework. Each advisor call reads the
full conversation, and eligible subagents can also consult it.

### Skills and commands

Type `/` in Claude Code to list them.

| Use | Type |
| --- | --- |
| Implement a feature (backend, frontend or both) | `/implement-feature Add GET /api/v1/customers/{id} and a customer detail page` |
| Fix a bug | `/fix-issue Creating a customer with a duplicate email shows a blank error message` |
| Review pending changes | `/review-changes` (or `/review-changes main..HEAD`, or file paths) |
| Add tests | `/add-tests backend/internal/usecase/customer` |
| Hand-written mock of a Go port | `/add-mock CustomerRepository` |
| New backend setting | `/add-config server.max_body_bytes int64 request body limit, default 1 MiB, optional` |
| Dependency audit | `/audit-deps` (or `/audit-deps frontend`) |
| New React component | `/add-component CustomerTable paginated list of customers with sorting` |
| Call a backend endpoint from the frontend | `/connect-endpoint POST /api/v1/customers/search` |
| Review UI changes | `/review-ui` (or file paths) |
| Run the definition-of-done checks | `/validate` (or `/validate frontend`) |
| Bootstrap the template | `/bootstrap-project` |
| Build and push the images (on the host) | `/deploy` |

Claude can also start `/orchestrate`, `/implement-feature` and `/validate` on its own when a
request matches them. The others run only when you type them. Details are in
`CLAUDE.md`. With ECC installed, its commands show up in the same menu as
`/ecc:<name>` (section 9).

### Hooks

Three project hooks run automatically; all are fast and touch only what is
relevant:

| Hook | When | What it does |
| --- | --- | --- |
| `validate-bash.sh` | Before every Bash command | Blocks `--no-verify`, deleting the Go, Node, pnpm or Claude caches or `.git`, and printing local secret files |
| `limit-delegation.sh` | Before every Agent call | Limits each `domain-lead` to two foreground calls to `Explore` or `evidence-analyst` per session |
| `check-edited-file.sh` | After each Edit/Write | Checks only the file just written: ESLint errors for `frontend/**/*.ts(x)` (skipped until `node_modules` exists), `gofmt -l` for `backend/**/*.go`. Reports problems back to Claude; never fixes or rewrites files, never runs the type checker, build or tests |

Type checks, builds and tests run in `/validate`, not on every edit.

### Optional add-ons

Installed when you select them in `make init-ai` (sources, licenses and install
method: README, [Add-ons](README.md#add-ons)). See what you have with
`claude plugin list` and `ls ~/.claude/skills`.

**Workflow and browser**

| Add-on | How to use it | Notes for this repository |
| --- | --- | --- |
| `ponytail` | Always on. `/ponytail lite\|full\|ultra\|off` changes the level; `/ponytail-review` reviews the current diff, `/ponytail-audit` the whole repository | Aims for the smallest change that solves the task and prefers what the project already has, which matches "use gobox first" and "check `package.json` first". Its band shows in the terminal CLI, not in the VS Code panel; `/ponytail band` hides it. Task data stays local in `~/.config/ponytail/band/` |
| `grill-me` | `/grill-me` before `/implement-feature`, to settle open decisions | Asks in rounds, with a recommended answer for each question, and looks up in the code what it can answer itself |
| `caveman` | `/caveman` or "caveman mode"; "stop caveman" or "normal mode" to go back | Shortens prose only: code, commands, paths and error messages stay exact. Off until you call it |
| `find-skills` | Ask "is there a skill for X?" | Installing runs `npx skills add`, which asks for your permission. Install globally (`-g`): a project install writes into this repository's `.claude/skills/` and shows up in `git status`. Read a third-party skill before keeping it |
| `agent-browser` | Ask Claude to open the running app (`make front-dev`), click through a flow, check a layout at a given width or take a screenshot. The CLI is on your PATH too: `agent-browser open http://localhost:8080`, `agent-browser snapshot -i`, `agent-browser close` | The `ui-reviewer` subagent and `/validate` use it when available. Chrome is downloaded again on each new container |

**Design** (use per task; none of them changes anything on install)

| Add-on | How to use it | When it fits |
| --- | --- | --- |
| `web-design-guidelines` | `/web-design-guidelines frontend/src/features/customers/*.tsx` | Quick review of UI code against Vercel's Web Interface Guidelines; complements `/review-ui` with `file:line` findings. Works offline |
| `anti-ui-slop` | `/anti-ui-slop` before designing a new screen | New screens or an approved redesign, so the result fits the product instead of a generic look. It may fetch web references while active (it pre-approves `WebFetch`) |
| `ui-design` | `/ui-design <screen and goal>` | Designing or polishing a screen; its "operate" playbook fits dashboards and internal tools. It keeps an established visual system unless a redesign was approved |
| `image-to-ui` | `/image-to-ui` with a screenshot or mockup attached | Reproducing a supplied design in React; it renders the result and compares it with the image (agent-browser helps) |
| `ui-radar` | `/ui-radar how do apps lay out a billing settings page?` | Looking up real-world UI references for one design question. Sends your question to uizze.com: never include source code, internal data or unreleased product details |
| `canvas-design` | `/canvas-design poster for the product launch` | Static visual assets (PNG/PDF), not application UI |

**SEO** (public pages only)

| Add-on | How to use it | When it fits |
| --- | --- | --- |
| `seo-audit` | `/seo-audit` on the public site or specific pages | Technical and on-page SEO review of public, indexable pages |
| `ai-seo` | `/ai-seo` | Visibility of public content in AI assistants (structured content, `llms.txt`) |

Both read an optional `.agents/product-marketing.md` (or
`.claude/product-marketing.md`) with product context. The template does not
create it; add it only if your product has public marketing pages.

**Internal tools vs public pages.** The template is generic. Dashboards and
authenticated screens follow `.claude/rules/react/ui.md` and
`.claude/docs/ui-guidelines.md` for accessibility, responsiveness and
consistency, and get no SEO work. Public pages add metadata and, when the
task asks for it, SEO. A new visual identity, a redesign, indexing
(`robots`, sitemaps) or content strategy is your decision: Claude asks
before changing them, whatever add-ons are installed.

**Keeping design or SEO skills out of the way.** Installed skills list
their descriptions in every session, and Claude may pick one when a request
matches. `CLAUDE.md` already limits them to design and SEO tasks. To make
some of them run only when you type them, on your machine, add
`skillOverrides` to `.claude/settings.local.json`:

```json
{
  "skillOverrides": {
    "ai-seo": "user-invocable-only",
    "seo-audit": "user-invocable-only",
    "canvas-design": "user-invocable-only"
  }
}
```

`"off"` hides a skill entirely. Plugin skills (ponytail, ECC) are not
affected; disable those plugins instead (section 9).

The repository's `AGENTS.md`, `CLAUDE.md` and rules win when an add-on
suggests something different.

### Renew context with a handoff

Based on [Aysllan Ferreira's handoff guide](https://cta.aysllan.com/plano).
The native `/handoff` skill implements the guide's six-part handoff
without requiring an external plugin or additional installation.

1. When a session grows long, starts repeating mistakes, or needs to
   pause for the day, invoke `/handoff` (or `/handoff foca no <problem>`).
2. Claude checks actual files and Git state, writes `handoff.md` in
   the project root, and shows failed attempts and the next step for
   confirmation.
3. After confirming, run `/clear` yourself or open a new session in
   the same project.
4. Run `/handoff ler` (English alias: `/handoff read`). Claude verifies
   the files against the handoff, reports drift and asks whether to
   proceed before implementing.

The file records objective, current state (tested and untested), files
involved, changes made, failed attempts (FAILED, DISCARDED, DO NOT REPEAT)
and the first next step. Explicitly recording why attempts failed is
essential; do not turn this into a generic conversation summary.

The handoff is local and ignored by Git by default. It never replaces
commits, project rules, tests or required approvals. Do not include
secrets; inspect it before sharing. Earlier compacted history may be
missing, and the skill must disclose that limitation. No fixed context
threshold or automatic clearing is imposed. Use it for long sessions,
not every minor edit; keep normal project validation and reviewer
selection after resuming. Ponytail, Caveman and ECC remain optional.

### A typical feature workflow

1. Describe the feature with `/implement-feature`. For large changes, ask
   for a plan first (plan mode: Shift+Tab in the CLI) and approve it.
   `/grill-me` helps settle open decisions before that.
2. Answer the questions Claude raises: API contract, schema changes, new
   frontend dependencies and anything listed under "Ask for explicit
   approval before" in `AGENTS.md`.
3. Look at the result in the browser (`make dev`, or ask Claude to check it
   with agent-browser).
4. Run `/review-changes` (it adds `ui-reviewer` and `security-auditor` when
   their areas changed) and ask Claude to fix the findings you agree with.
5. Make sure `/validate` passed, then review the diff and commit yourself.

### Guardrails

| Behavior | Examples |
| --- | --- |
| Runs without asking | `go build/vet/test`, `golangci-lint`, `make back-test/back-lint/back-swagger/front-lint/front-typecheck/front-build/lint/test`, `pnpm run lint/typecheck/build`, `pnpm list/why/outdated`, read-only Git |
| Asks first | `git push`, `git reset --hard`, `git clean`, `make back-build/back-deploy/front-build-image`, and write options of the commands above: `go env -w/-u`, `gofmt -w`, `go build -o`, `go test` output and profile files, `--fix` for golangci-lint and ESLint, `git diff/log/show --output` |
| Denied | Reading `.devcontainer/.env.local`, `backend/configs/api.yml`, root `.env*`, `frontend/.env`, `.env.local`, `.env.*.local` |
| Blocked by the hook | `--no-verify`, deleting `/go/bin`, `/go/pkg`, `node_modules`, the pnpm store, `~/.claude` or `.git`, printing secret files |

Installing packages (`pnpm add`, `go get`) is not pre-approved, so Claude
asks first. When the hook blocks
a command, Claude explains why it needed it; if you agree, run the command
yourself. Personal permission tweaks go in `.claude/settings.local.json`
(gitignored), never in the shared `settings.json`.

### MCP servers

None is active by default. The most useful one is `gopls` (Go code
intelligence, no credentials). The Go module lives in `backend/`, so start
it there:

```sh
claude mcp add --scope local gopls -- sh -c 'cd "$(git rev-parse --show-toplevel)/backend" && exec gopls mcp'
```

To share it with the team, or to enable GitHub or Context7 (handy for
React, Vite and TypeScript docs), follow README,
[MCP servers](README.md#mcp-servers). Check with `/mcp` inside Claude Code.

### Other agents

Codex, Cursor, Copilot and other agents read `AGENTS.md` at the repository
root. It points to the rules and references under `.claude/` as plain
Markdown files, so those agents can follow the same conventions. The
add-ons and hooks are Claude Code-specific.

## 8. Manage the optional AI tooling

### What `make init-ai` asks

1. **Claude Code extension and CLI** (`y`/`n`).
2. **ECC** (`y`/`n`).
3. **Add-ons**, only when one of the two above is `y`. It prints each add-on
   with a one-line description, grouped, and accepts any mix of names and
   groups separated by spaces:

   | Input | Meaning |
   | --- | --- |
   | Enter | Keep the current selection (the defaults on a fresh template: `ponytail grill-me caveman agent-browser find-skills web-design-guidelines`) |
   | `workflow` | ponytail, grill-me, caveman, find-skills |
   | `browser` | agent-browser |
   | `design` | web-design-guidelines, anti-ui-slop, ui-design, image-to-ui, ui-radar, canvas-design |
   | `uizze` | anti-ui-slop, ui-design, image-to-ui, ui-radar |
   | `seo` | seo-audit, ai-seo |
   | `all` / `none` | Every add-on / no add-on |
   | e.g. `workflow seo canvas-design` | Groups and names combined |

   Unknown names are rejected and the question is asked again.
   `make init-ai` warns when `make init-frontend` selected Node.js 20 and
   you pick skill add-ons (they need 22.20+) and when ECC is combined with the design or SEO add-ons
   (overlapping skills, section 9).

The answers are written to `.devcontainer/devcontainer.json`
(`AI_INSTALL_CLAUDE`, `AI_INSTALL_ECC`, `AI_ADDONS` and the
`ai:claude-extension` line). The installs themselves run inside the
container (`make ai-setup`, part of `make setup`), at user scope in
`~/.claude`, so they never modify the project's `.claude/` and survive
rebuilds in the `claude_code` volume.

### Dependencies

| Item | Needs | Installed where |
| --- | --- | --- |
| Claude Code CLI | Network (claude.ai) | `~/.local/bin`, per container |
| ECC, ponytail | Claude Code CLI, Git, Node.js 18+ (hooks) | Plugins in `~/.claude/plugins` (volume) |
| Skill add-ons | Node.js 22.20+ and npm (`npx skills`), network (GitHub, npm) | `~/.claude/skills` (volume) |
| agent-browser | Node.js 22.20+, network; `sudo` for its system libraries (about 0.5 GB with Chrome) | Global npm package and Chrome, per container; skill in the volume |

`make ai-setup` never installs or replaces Node.js: the container's version
comes from the `NODE_VERSION` build argument chosen with `make init-frontend`.

### Common tasks

| Task | How |
| --- | --- |
| Change what is installed | Run `make init-ai` on the host (or edit `AI_INSTALL_CLAUDE`, `AI_INSTALL_ECC`, `AI_ADDONS` and the `ai:claude-extension` line in `.devcontainer/devcontainer.json`), then rebuild or run `make ai-setup` |
| Decline everything | Answer `n` to Claude Code and ECC; no add-on question is asked and nothing is installed |
| Retry a failed install | `make ai-setup` in the container (below) |
| Install for yourself without changing the team's selection | `AI_ADDONS="seo-audit ai-seo" make ai-setup` |
| Update the Claude Code CLI | `claude update` (the VS Code extension updates through VS Code) |
| Check installed plugins and skills | `claude plugin list`, `ls ~/.claude/skills` |
| Pause ECC / remove ECC | `claude plugin disable ecc@ecc` / `claude plugin uninstall ecc@ecc` |
| Update a skill add-on | Delete its folder in `~/.claude/skills/` and run `make ai-setup` |
| Remove an add-on | `claude plugin uninstall ponytail@ponytail`; for a skill, delete its folder in `~/.claude/skills/`; `sudo npm uninstall -g agent-browser` |
| Configure ECC hooks | `/plugin configure ecc@ecc` inside Claude Code |

Turning a choice off stops future installs; it does not uninstall what is
already in the `claude_code` volume.

### When an install fails

`make ai-setup` installs each item separately, so one failure doesn't stop
the others, and it never fails the container: `make setup` continues
and the rest of the environment works. At the end it lists what failed:

```
  [!] AI tooling setup did not complete (failed: ui-radar seo-audit). The rest of the dev container is unaffected.
  [!] Everything else was installed. Fix the issue above (usually network/proxy access) and retry
  [!] inside the container; finished parts are skipped:
  [!]     make ai-setup
```

Fix the cause and run `make ai-setup`. Everything already installed is
skipped, so only the missing items are retried. Common causes are in
section 14.

An add-on whose name matches one of the project's skills or commands
(`.claude/skills/<name>`, `.claude/commands/<name>.md`) is refused, because
a personal skill would take precedence over the project's. Rename one of
them if that happens. Skills already present in `~/.claude/skills` are never
overwritten.

## 9. Use ECC with this template

[ECC](https://github.com/affaan-m/ECC) is a generic, multi-language plugin
(version 2.2.3; size and context cost in README,
[AI tooling](README.md#ai-tooling)). Nothing in the repository has to change
to use it: once installed, all of it is available under the `ecc:`
namespace. Some pieces are useful for a Go + React project, and some
overlap with this repository's rules and with the add-ons.

### Recommended daily workflow

Keep Ponytail in full mode for ordinary implementation (use
`/ponytail full` when installed), ECC on demand with minimal hooks, and
project guardrails active. The installer prints these recommendations
without changing existing plugin preferences. Use lite for complex
architecture and ultra for focused simplification if appropriate.

| Task | Workflow |
| --- | --- |
| Small bug or feature | Existing code first, smallest coherent change, project validation |
| Complex feature | Plan mode or ECC plan, project implementation skill, targeted review, validation |
| Substantial diff | Project review, Ponytail simplicity review if available, ECC specialist only for a concrete gap |
| Repository simplification | Explicit Ponytail audit, agree on scope, implement and validate |

Do not use plugin commands when the plugin is disabled or unavailable.
Keep required tests, security and architectural boundaries. Avoid repeated
checks unless their inputs change, and do not count per-file hooks as full
validation. Use `/context` to inspect usage, `/compact` at logical milestones
and `/clear` between unrelated tasks after preserving needed decisions.
Compare token usage, diff size, new dependencies, validation results and
regressions across comparable tasks rather than optimizing line count alone.
No global model or compaction thresholds are imposed.

### Automatic UI/UX tool selection

The project instructions guide Claude to choose optional tools from the
task rather than requiring a separate slash command for each step.

| Request | Workflow |
| --- | --- |
| Create a dashboard | anti-ui-slop, complementary ui-design when useful, implementation, browser inspection, ui-reviewer |
| Improve spacing or typography | ui-design, focused implementation and visual verification |
| Reproduce a supplied mockup | image-to-ui, implementation and browser comparison |
| Review a screen | ui-reviewer, web-design-guidelines or ECC specialist only for additional coverage |
| Add a button or fix icon alignment | Existing components and tokens, focused checks |
| Find visual references | ui-radar only on explicit request |

For substantial visual changes, review the running app and delegate the
project's read-only reviewer before final validation. Do not repeat a
review that already covers the same unchanged scope. Keep redesign and
dependency approval gates, internal/public distinctions and privacy rules.
Selection is instruction-driven, not a guaranteed hook: an optional skill
must be installed, enabled and callable. Otherwise follow the native UI
rules and report missing runtime checks.

### Communication efficiency with Caveman

Caveman is an optional skill, not an always-on hook. Claude is instructed
to select it automatically for routine development communication when
installed, enabled and callable. You can also invoke `/caveman` manually
and say "stop caveman" to return to normal communication; that preference
must be respected. Keep progress updates, summaries and validation reports
concise, but retain technical details, failures and blockers. Documentation,
source code, commit messages, pull requests and application content retain
their normal quality and style. Expand architectural or security explanations
when needed. If the skill is unavailable, use concise communication directly.

Ponytail targets implementation complexity; Caveman targets conversational
output; ECC provides targeted development assistance. None is a substitute
for project rules or validation.

### Native review agents

The project reviewers are the primary review layer; ECC and Ponytail
supplement concrete gaps, not every review.

| Agent | Model | Automatic trigger |
| --- | --- | --- |
| code-reviewer | Sonnet | Substantial features, non-trivial fixes, contract changes and refactors |
| security-auditor | Opus | Security-sensitive changes, regardless of size |
| ui-reviewer | Sonnet | New screens and substantial visual changes |

Explicit review requests also trigger the relevant reviewer. Trivial
low-risk fixes can be inspected directly. Reviewers are read-only,
do not spawn other agents, and report evidence, impact and suggested
fixes using Critical, Blocking, Should fix and Nit; security severity
is retained separately. The parent may run independent reviews in parallel,
deduplicate findings, correct in-scope issues and validate. Reuse review
results only for unchanged inputs. Model choices are per agent, not a
global subagent model override. If delegation is unavailable, report the
limitation and review directly.

### Calling ECC components

| Component | How |
| --- | --- |
| Commands and skills | Type `/ecc:<name>`, e.g. `/ecc:go-review`, `/ecc:plan "Add customer import"` |
| Subagents | Claude may delegate to them based on their description. Ask explicitly with `@agent-ecc:<name>` or "use the ecc:react-reviewer agent" |
| Hooks | Run automatically in every session, alongside the project's hooks |

The prefix keeps ECC apart from the repository: `code-reviewer` is the
project's subagent, `ecc:code-reviewer` is ECC's.

### What is useful here

Start with the repository's own tool; use ECC as a complement.

| Need | Repository first | ECC complement |
| --- | --- | --- |
| Plan a large change | Plan mode, then `/implement-feature` | `/ecc:plan "<feature>"` |
| Review Go changes | `/review-changes` | `/ecc:go-review` (`go-reviewer` agent) |
| Review React/TypeScript changes | `/review-changes`, `/review-ui` | `ecc:react-reviewer`, `ecc:typescript-reviewer` agents |
| Fix Go build, vet or lint errors | `/validate` | `/ecc:go-build` |
| Accessibility in depth | `/review-ui`, `.claude/rules/react/ui.md` | `ecc:a11y-architect` agent, `/ecc:accessibility` |
| Test patterns | `/add-tests`, `/fix-issue` | `/ecc:golang-testing`, `/ecc:react-testing` |

### Overlaps with the add-ons

ECC's components are namespaced, so installing both never duplicates a
file, but several cover the same ground. Pick one per task:

| Area | Add-on | ECC |
| --- | --- | --- |
| SEO | `seo-audit`, `ai-seo` | `ecc:seo` skill, `ecc:seo-specialist` agent |
| Design direction | `anti-ui-slop`, `ui-design` | `ecc:frontend-design-direction`, `ecc:design-system` |
| Accessibility review | `web-design-guidelines` | `ecc:accessibility`, `ecc:a11y-architect` |
| Browser checks | `agent-browser` | `ecc:browser-qa` (needs a browser automation MCP: claude-in-chrome, Playwright or Puppeteer) |

If you install ECC, you can skip the `seo` group and keep the design
add-ons you actually use.

### Conflicts and which side wins

The repository's `AGENTS.md`, `CLAUDE.md` and `.claude/rules/` win when ECC
says something different; `CLAUDE.md` tells Claude so. Known differences:

- **Coverage.** ECC's testing guidance aims for 80%+ coverage. This
  repository has no coverage gate unless a task asks for one.
- **Proactive agents.** Several ECC agents ask Claude to use them
  proactively. If Claude delegates to them where you expected the
  repository's workflow, name the tool you want (`/implement-feature`,
  `/review-changes`).
- **Architecture and stack.** ECC's patterns are generic: they don't know
  gobox, this project's layers or its frontend decisions, and may suggest
  libraries the project hasn't approved. Follow `AGENTS.md`.
- **Rule packs.** Don't copy ECC's `common` rule pack into `~/.claude/rules`
  (README, [AI tooling](README.md#ai-tooling)).

### Context cost

- ECC adds about 35k tokens of always-on context
  (`claude plugin details ecc@ecc`).
- Skill and command descriptions share a budget of about 1% of the context
  window, and the least-used are dropped first. With hundreds of ECC
  entries, Claude rarely finds one on its own: call the ones you want by
  name.
- Pause ECC when you don't need it: `claude plugin disable ecc@ecc`. To turn
  it off only in this project, on your machine, add this to
  `.claude/settings.local.json`:

  ```json
  { "enabledPlugins": { "ecc@ecc": false } }
  ```

### Hooks and profiles

Choose how much ECC's hooks do with `/plugin configure ecc@ecc`:

| Option | Effect |
| --- | --- |
| `hook_profile: standard` (default) | Adds GateGuard (asks Claude for concrete facts before the first edit of each file and before Bash commands), config protection (blocks edits to existing linter and formatter configs) and an end-of-turn JS/TS format and type check |
| `hook_profile: minimal` | Keeps a small set of session hooks |
| `hooks_enabled: false` | Keeps ECC's skills, commands and agents without any hook |

`minimal` is a reasonable start: the project's hooks already block
destructive commands and check each edited file. The `standard` end-of-turn
check formats edited JS/TS files only when the project has a Prettier or
Biome config (the template has none); if you add one, make it match the
code style (no semicolons, single quotes).

## 10. Extend the AI setup

Keep shared, tool-agnostic guidance in `AGENTS.md` and Claude Code-specific
notes in `CLAUDE.md`. Everything else has a dedicated place:

| To add | Create | Notes |
| --- | --- | --- |
| A mandatory rule for an area | `.claude/rules/<shared\|go\|typescript\|react>/<area>.md` | Start with a `paths:` list (paths from the repository root) so it loads only for matching files; add it to the table in `AGENTS.md` |
| Background or patterns | `.claude/docs/<topic>.md` | Never loaded automatically; reference it from a rule or skill |
| A multi-step procedure | `.claude/skills/<name>/SKILL.md` | `name` and `description` frontmatter; add `disable-model-invocation: true` if only people should start it |
| A prompt shortcut | `.claude/commands/<name>.md` | `description`, `argument-hint`, `$ARGUMENTS` in the body; this repository marks commands `disable-model-invocation: true` |
| A specialized reviewer or helper | `.claude/agents/<name>.md` | `name`, `description`, `tools`; read-only agents also set `disallowedTools: Write, Edit` |
| A command that must never run | `.claude/hooks/validate-bash.sh` | Add a pattern and a `block` message; keep the list short |
| How a `domain-lead` may delegate | `.claude/hooks/limit-delegation.cjs` | Keep the allowed list read-only; update `.claude/tests/test-limit-delegation.cjs` |
| A per-file check after edits | `.claude/hooks/check-edited-file.sh` | Only fast, read-only checks on the edited file, using tools the project already has; no `--fix`, builds or tests |
| A shared permission | `.claude/settings.json` | `allow`, `ask` or `deny` rules |
| A new optional add-on | `.devcontainer/setup/ai.sh` (`ADDONS_KNOWN` and the install `case`), `.devcontainer/init/ai.sh` (`ADDONS_KNOWN`, groups and descriptions), README and this manual | Use the add-on's official install method, user scope, and a check that skips it when already present |

Use the existing files as models, avoid names that clash with built-in
commands (`/review`, `/init`, `/security-review`, ...) and with add-on
names, and list new skills and commands in `CLAUDE.md`.

## 11. Adapt the template to a new project

For a project created with `make init`, `/bootstrap-project` (section 6)
covers the application. When the AI setup itself has to fit a different
project, adapt these files:

| File | What to change |
| --- | --- |
| `AGENTS.md` | Purpose, "Template status" (remove it once wired), stack, repository layout, backend layers and frontend structure as they really are, commands table, approvals |
| `.claude/rules/**` | The `paths:` globs, if your folders differ (e.g. `web/` instead of `frontend/`, `apps/api` instead of `backend/`); delete rules for a side you don't have |
| `.claude/docs/fullstack-integration.md` | Your API contract (envelope, errors, pagination) and authentication flow, if they don't follow gobox |
| `.claude/docs/ui-guidelines.md` | Whether the app is internal, public or both; your design system |
| `.claude/settings.json` | Pre-approved commands and denied secret files for your layout and package manager |
| `.claude/hooks/check-edited-file.sh` | The `backend/` and `frontend/` prefixes and the ESLint path |
| `.mcp.example.json` | The `backend/` directory in the `gopls` entry |
| `scripts/sh/ai-session.sh` | Optional terminal profiles and their project-specific scopes |
| `Makefile` | Target names; keep the ones referenced by `AGENTS.md` and the skills, or update them together |
| `.devcontainer/devcontainer.json` | Default `AI_ADDONS` for the team (e.g. add `seo` for a public site) |

A frontend-only or backend-only project can keep the shared rules and the
side it uses, and drop the other side's rules, docs, commands and Makefile
targets.

## 12. Build and publish the production images

Docker is not available inside the dev container: run these on the host.

```sh
make back-build PROJECT_NAME=my-app VERSION=1.2.0         # image my-app-api:1.2.0
make back-deploy PROJECT_NAME=my-app VERSION=1.2.0        # push my-app-api:1.2.0
make front-build-image PROJECT_NAME=my-app VERSION=1.2.0  # image my-app-web:1.2.0
```

- The backend container runs `/usr/local/bin/<name> -config /<name>/config.yml`.
  Mount the real config file there; it is never baked into the image.
- `make front-build-image` reads the project selection from Compose unless you
  override `PKG_MANAGER`. Commit the [matching lockfile](README.md#2-configure)
  first. Docker uses a frozen install with pnpm or Bun and `npm ci` with npm.
  Only `dist/` goes into nginx. The default API origin is the placeholder
  `https://api.example.com`. To set your own, use
  `docker build --build-arg PKG_MANAGER=bun --build-arg VITE_API_BASE_URL=... frontend/`
  with the project's manager. A direct Docker build defaults to pnpm.
- There is no `front-deploy` target; push the web image with `docker push`
  (`.claude/skills/deploy/deploy-config.md`).
- Known template issues to fix before production (listed in the bootstrap
  checklist) include the missing `backend/.dockerignore` and nginx running
  as root without an SPA fallback. The frontend build excludes local
  dependencies, build outputs, `.npmrc` and `.env*` files.
- In Claude Code, `/deploy` runs the pre-flight checks and asks before
  building or pushing.

## 13. Persistent data and resets

Named volumes survive rebuilds:

| Volume | Mounted at | Holds |
| --- | --- | --- |
| `go_bin` | `/go/bin` | Go tools (`make setup-go` keeps them across rebuilds; update one with `GOTOOLCHAIN=auto go install <package>@latest`) |
| `go_pkg` | `/go/pkg` | Module and build cache, downloaded toolchains |
| `node_modules` | `/workspaces/frontend/node_modules` | Frontend dependencies |
| `pnpm_store` | `~/.local/share/pnpm/store` | pnpm package store |
| `claude_code` | `/home/vscode/.claude` | Claude Code credentials, settings, history, plugins, skills |
| `postgres_data` | `/var/lib/postgresql` (Postgres service) | Development database, in a per-major-version subdirectory |

- Sign out of Claude Code: `/logout` inside Claude Code.
- Reinstall frontend dependencies in `frontend/` with `"$PKG_MANAGER" install`.
  Don't delete `node_modules` (the hook blocks it): it is a volume mount.
- Full reset: close VS Code, find the project's volumes with
  `docker volume ls` (their names start with the Compose project name) and
  remove them with `docker volume rm`. You will need to sign in to Claude
  Code again; Go modules, frontend packages and the AI add-ons are
  downloaded again, and the development database is lost.
- Free disk space used by old image layers: `docker builder prune` on the
  host.

## 14. Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| Container doesn't start; Compose says `.env.local` is not found | Create it: `cp .devcontainer/.env.example .devcontainer/.env.local` |
| Changed `.env.local` but nothing changed | Run **Dev Containers: Rebuild Container**; env files are read when the container is created |
| Port 3000, 8080 or 5432 already allocated | Another container from this template is running. Stop it or change the published port in `docker-compose.yml` |
| Container name `postgres_dev` already in use | Another project from this template is running its database. Stop it, or rename the service's `container_name` |
| `postgres_dev` keeps restarting and its log mentions `/var/lib/postgresql/data (unused mount/volume)` | The volume is mounted at the pre-18 path. Mount `postgres_data` at `/var/lib/postgresql`, as in the current `docker-compose.yml`. Data from an older major version is not upgraded automatically: dump it with the old image and restore it |
| Frontend calls fail with CORS errors | Add the frontend origin to `cors.allowed_origins` in `backend/configs/api.yml`, or leave `VITE_API_BASE_URL` empty to go through the Vite proxy |
| Mutating requests return 403 | Missing CSRF header: the API client must echo the `csrf_token` cookie in `X-CSRF-Token` (`.claude/docs/fullstack-integration.md`) |
| Build log shows "AI tooling setup did not complete" or "AI tooling setup incomplete" | Usually network or proxy. Fix it and run `make ai-setup`; the rest of the container works (section 8) |
| Skill add-ons fail with "the skills installer needs Node.js >= 22.20" | The container uses Node.js 20. Choose 22 or 24 with `make init-frontend` (or `NODE_VERSION` in `docker-compose.yml`) and rebuild. ECC and ponytail still work on 20 |
| An add-on is refused because the project has a skill or command with the same name | Intended: a personal skill would shadow the project's. Rename one of them |
| agent-browser can't start Chrome | Run `agent-browser install --with-deps` again; it reinstalls the browser and its system libraries |
| `claude: command not found` | Claude Code wasn't selected or its install failed: `make ai-setup`, then open a new terminal |
| Claude ignores project permissions, hooks or MCP approvals | The folder isn't trusted yet: accept the trust prompt in a new session |
| The edit hook reports ESLint errors | Intended: fix them. It only runs ESLint on the edited file and never changes it |
| `claude mcp list` warns `Missing environment variables` | Set the variable in `.devcontainer/.env.local` and rebuild |
| ECC's `chrome-devtools` MCP server shows as failed | It looks for an installed Google Chrome, which the container doesn't have (agent-browser's Chrome for Testing is separate). Harmless; use agent-browser for browser checks |
| A Bash command was blocked by `validate-bash.sh` | Intended guardrail (section 7). Run the command yourself if you really need it |
| Saving a frontend file adds semicolons or double quotes | The VS Code Prettier extension formats with its defaults, which differ from the project's style. Add a Prettier config matching ESLint (bootstrap checklist) or disable format on save for TypeScript |
| `go mod tidy` or `go get` can't reach private modules | Check the private proxy variables (section 4), then rebuild |
| `make front-build-image` fails on the lockfile | Check the selected manager and commit its lockfile (section 12) |
| Container creation stops with an error from `make setup` | A required step failed (Git, Go module or tools, frontend dependencies, shell). Fix the cause and run `make setup`, or only the failed step, in the container terminal |
| `make setup-...` says it runs inside the dev container | Setup targets change global Git and system settings, so they refuse to run on the host. Use `make init` there |
| Private modules fail after the container restarted | nginx stopped with the container: run `make setup-proxy` |
