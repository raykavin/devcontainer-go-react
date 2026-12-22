# CLAUDE.md

Claude Code entry point. The project context, architecture, commands and
rules shared with other agents live in `AGENTS.md`, imported below. Add only
Claude Code-specific guidance to this file.

@AGENTS.md

## How context is loaded

- **Every session:** this file, `AGENTS.md` (import above) and, if present,
  your personal `CLAUDE.local.md`.
- **On demand:** `.claude/rules/**/*.md` declare `paths:` and load when you
  read or edit a matching file. Rules are grouped by scope: `shared/` (both
  sides), `go/`, `typescript/` and `react/`. When you are about to *create*
  files in an area, read its rule first (table in `AGENTS.md`).
- **Never automatically:** `.claude/docs/*.md` references. Open one when a
  rule or skill points to it.

## Skills (`.claude/skills/`)

| Skill | When |
| --- | --- |
| `/implement-feature` | Adding or changing an endpoint, use case, entity, repository, integration, screen, component or the API calls between them. |
| `/orchestrate [pattern] <task>` | Coordinate independent work, ordered handoffs or competing hypotheses. |
| `/validate` | Before reporting any code change as done (checks the side(s) that changed). |
| `/handoff [ler\\|focus]` | Save verified session state or read it in a fresh session. User-invoked only. |
| `/bootstrap-project` | Turning a fresh clone of the template into a real project. User-invoked only. |
| `/deploy` | Building/pushing the production images. User-invoked only. |

Use the user-invoked `/handoff` skill before clearing a long session or
when repeated failures indicate context degradation. The skill writes the
root `handoff.md` from verified files and Git evidence, including failed
attempts. After the user runs `/clear`, `/handoff ler` verifies the current
state and asks before continuing. Do not clear automatically or resume
unrelated work from an old handoff.

## Commands (`.claude/commands/`)

Shortcuts that only the user triggers (`disable-model-invocation:
true`), so they add nothing to the context until they are typed. Multi-step
procedures that Claude should also pick up on its own belong in skills.

| Command | What it does |
| --- | --- |
| `/fix-issue <bug>` | Reproduce (test first when a runner exists), fix the root cause, validate. Backend or frontend. |
| `/review-changes [range\|paths]` | `code-reviewer`, plus `security-auditor` and `ui-reviewer` when their areas changed; one consolidated, read-only report. |
| `/add-tests <target>` | Tests for a Go package/file/function, or for a frontend module once a test runner exists. |
| `/add-mock <Interface>` | Hand-written functional mock of a Go `port` interface. |
| `/add-config <key> <type> <purpose>` | New backend setting: field, `ValidateX`, `configs/*.example.yml`, tests. |
| `/audit-deps [backend\|frontend] [module]` | Vulnerabilities, updates, unused modules/packages, gobox version; report only. |
| `/add-component <Name> <purpose>` | React component with typed props, states, accessibility and the project's styling. |
| `/connect-endpoint <METHOD /api/v1/...>` | Typed frontend API function + hook for a backend endpoint, synced with its DTOs/Swagger. |
| `/review-ui [paths]` | `ui-reviewer` on UI files: accessibility, responsiveness, states, visual consistency, SEO for public pages. Read-only. |

## Subagents (`.claude/agents/`)

Optional named sessions use `/orchestrate sessions` from Polaris. Sirius and
Vega implement in separate worktrees. Rigel tests acceptance criteria.
Nash reviews the integrated diff in a dedicated session or via one native
`code-reviewer` call. This satisfies the general review below. Keep required
specialist reviews. Only the coordinator delegates.

`make ai` runs Sonnet with Opus as its advisor. The main session owns
integration and final validation. Keep simple changes direct. For useful
independent work or explicit coordination use `/orchestrate`. Assign only
disjoint approved paths to `go-implementer` and `react-implementer`
in separate worktrees based on local HEAD. Verify actual worker paths and
revisions before integration. Leave dependent edits in the main checkout
when they need uncommitted inputs. Use `evidence-analyst` for independent
hypotheses. Only explicit mesh and hierarchical requests use `peer-analyst`
and `domain-lead`, respectively. See `.claude/docs/orchestration.md`.

Consult the advisor for a difficult
architecture or contract decision, a recurring error, or an unresolved risk
before delivery.

For a scoped search across files, give `Explore` (Haiku) the question and
relevant paths. Ask for `path:line` references. Handle quick lookups
directly and prefer `gopls` for Go symbol queries when available. Use each
subagent's configured model when delegating.

Project reviewers are the primary review layer. Select them automatically
after implementation and before final validation, according to risk:

- `code-reviewer` (Sonnet): substantial features, non-trivial fixes,
  cross-package refactors, changed contracts and explicit code reviews.
  Review correctness, architecture, reuse, complexity and tests.
- `security-auditor` (Opus): security-sensitive changes, including
  auth, permissions, inputs, secrets, sensitive data, database queries,
  external integrations, webhooks and security-relevant dependencies.
  Run even for a small change if the risk warrants it.
- `ui-reviewer` (Sonnet): new screens, substantial visual changes and
  explicit UI or accessibility reviews. Reuse browser evidence.

Trivial changes need only direct inspection and applicable validation.
Explicit review requests take precedence over the automatic scope.
Run independent reviews in parallel when useful, pass the exact scope
and evidence, and reuse findings only while relevant inputs are unchanged.
Native reviewers are read-only and do not delegate recursively. The parent
agent consolidates findings (Critical, Blocking, Should fix, Nit), resolves
in-scope issues subject to approval gates, and validates the final change.
Use Ponytail or ECC specialists only for concrete gaps in native review,
not as a mandatory second review. If delegation is unavailable, inspect
directly and disclose that limitation. Never claim a review ran if it did not.

## Guardrails (`.claude/settings.json`)

- Pre-approved: Go build/vet/test, golangci-lint, frontend lint, typecheck
  and build scripts, `make back-test|back-lint|back-swagger|front-lint|front-typecheck|front-build|lint|test`,
  read-only Git and package listings. Asks first: `git push`,
  `git reset --hard`, `git clean`, `make back-build|back-deploy|front-build-image`,
  and the write options of pre-approved commands (`go env -w|-u`,
  `gofmt -w`, `go build -o`, `go test` output files, `--fix` for
  golangci-lint and ESLint, `git diff|log|show --output`).
  Denied: reading `.devcontainer/.env.local`, `backend/configs/api.yml`,
  root `.env*` files and `frontend/.env` / `.env.local` / `.env.*.local`.
- `PreToolUse` hook `.claude/hooks/validate-bash.sh` blocks `--no-verify`,
  deleting the Go, Node or Claude caches or `.git`, and printing local
  secret files. When a command is blocked, do not look for a workaround;
  explain why the command was needed and let the user decide.
- `PreToolUse` hook `.claude/hooks/limit-delegation.sh` lets a
  `domain-lead` make at most two foreground calls per session and lead ID
  to `Explore` or `evidence-analyst`. Never retry a refused delegation.
  Calls from the main session are unaffected.
- With `AI_PREPARE_REACT_WORKTREE=1`, the React pre-edit hook prepares the
  linked tree from its committed frontend lockfile. Keep this developer
  choice unchanged. Report a blocked install and preserve the worktree.
- `PostToolUse` hook `.claude/hooks/check-edited-file.sh` checks only the
  file you just wrote: ESLint (errors only, no `--fix`) for
  `frontend/**/*.ts(x)` and `gofmt -l` for `backend/**/*.go`. It never
  modifies files and never runs the type checker, build or tests; run
  `/validate` for those. Fix what it reports before moving on.

## MCP servers

- No server is active by default. `.mcp.example.json` documents `gopls`,
  GitHub and Context7; a developer enables them in `.mcp.json` or at local
  scope (`README.md`, "MCP servers").
- When `gopls` is available (pre-approved through `enabledMcpjsonServers`;
  it runs in `backend/`), prefer its tools for Go code intelligence before
  grepping: `go_workspace`, `go_search`, `go_file_context`,
  `go_package_api`, `go_symbol_references`, `go_diagnostics`,
  `go_vulncheck`.

## Plugins and add-ons

ECC and the optional add-ons are installed per developer at user scope, and
their skills, agents and hooks are generic. When they conflict with this
repository's `AGENTS.md`, `CLAUDE.md` or `.claude/rules/`, follow the
repository.

- **Workflow add-ons** (ponytail, grill-me, caveman, find-skills):
  suggest skills found with `find-skills`, but install one only after the
  user approves, and only globally (`-g`), never into this repository's
  `.claude/skills/`.
- **Design add-ons** (web-design-guidelines, anti-ui-slop, ui-design,
  image-to-ui, ui-radar, canvas-design): use them when the task is design
  work (new screen design, an approved redesign, a UI review, reproducing a
  supplied mockup, visual assets) or when the user invokes them. For routine
  feature work, follow `.claude/rules/react/ui.md` and the existing visual
  system; extending a screen is not a redesign. Searching external
  catalogs (ui-radar, UIZZE) happens only when the user asks; never send
  source code, internal data or unreleased product details in those queries.
- **SEO add-ons** (seo-audit, ai-seo): only for public, indexable pages
  and only when the task is about search or AI visibility. Internal and
  authenticated screens get no SEO work. Indexing, `robots`, sitemaps and
  content strategy changes need approval.
- **agent-browser**: use it to look at the running app (`make front-dev`)
  when a change affects what users see; prefer it over guessing from code.

## UI/UX workflow

Select available design skills automatically when their invocation supports
it; do not require the user to name each tool. Apply the project UI rules
first. Scale the workflow to the visual scope and avoid overlapping skills.

| Task | Preferred tool |
| --- | --- |
| New screen or approved substantial redesign | `anti-ui-slop` for product-specific design direction; `ui-design` for layout and visual refinement when complementary |
| Typography, spacing, hierarchy or visual polish | `ui-design` |
| Supplied screenshot or mockup | `image-to-ui` |
| Substantial UI change or explicit UI review | Project `ui-reviewer` subagent |
| Targeted standards or accessibility review | `web-design-guidelines` or an ECC accessibility specialist if additional coverage is needed |
| Visible change | `agent-browser` for runtime inspection |
| External visual references | `ui-radar` only on explicit request |

For ordinary component additions and small fixes, reuse existing components
and tokens; no separate design workflow is required. For new screens or
substantial redesigns, establish the design direction before editing,
implement with Ponytail simplicity principles, inspect the running app,
delegate a read-only UI review, resolve in-scope findings and validate.
Reuse browser evidence and consolidate findings rather than repeating reviews.

Optional tools are not prerequisites: if missing, disabled or user-invoked
only, apply the project rules directly and report any missing verification.
Do not install tools, bypass approval gates, fetch external design references
without permission, or send private project details to external catalogs.
Never claim a skill or browser check ran when it did not.

## Development efficiency

Prefer the smallest correct, readable and maintainable change. Search for
existing implementations, standard library features, gobox utilities and
frontend components before adding code. Avoid speculative abstractions,
unnecessary dependencies and unrelated refactoring. Never trade correctness,
security, accessibility, architectural boundaries or meaningful tests for
fewer lines.

- **Ponytail:** when enabled, use its simplicity guidance throughout
  implementation. Full mode is recommended for daily work; lite for complex
  architectural work and ultra for focused simplification. Respect the
  developer's selected mode. Use its read-only review for substantial changes
  and repository-wide audit only when requested.
- **ECC:** when enabled, use relevant specialists on demand: planning for
  complex or cross-module work, Go/React/TypeScript review for non-trivial
  changes, and targeted build or testing assistance when needed. Prefer the
  project's workflows; do not run overlapping reviews or checks by default.
  Minimal hooks are recommended because the project has its own guardrails.
- **Caveman:** when installed, enabled and callable by the model, activate
  it for routine development communication unless the developer opts out.
  Respect the selected mode and requests to stop; do not reactivate it
  after an opt-out. Keep progress updates, implementation reports, errors
  and validation summaries concise without omitting technical details,
  blockers or failed checks. Expand when requested or when architectural
  and security decisions need context. Never compress source code,
  comments, documentation, specifications, commit messages, PR descriptions,
  or user-facing application content. If unavailable, communicate concisely
  without claiming the skill was invoked.
- **Context:** keep exploration scoped; prefer gopls when available, delegate
  independent work only when useful, and compact at logical milestones while
  retaining requirements, decisions, constraints and pending checks. Use a
  fresh session for unrelated tasks. Do not pin a cheaper model for all agents.
- **Fallback:** if a plugin or its relevant capability is unavailable, follow
  the same project-native workflow without it. Do not install or enable
  plugins automatically, override user settings, or claim a review ran when
  it did not.

Scale effort to risk: small changes need focused implementation and validation;
complex changes need contract analysis, proportional planning and targeted
review. Project instructions and approval gates take precedence over generic
plugin advice. See MANUAL.md, section 9, for configuration and examples.
