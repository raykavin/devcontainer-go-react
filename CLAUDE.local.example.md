<!--
Template for CLAUDE.local.md: personal Claude Code instructions for this
project. CLAUDE.local.md is gitignored; this example is versioned.

  cp CLAUDE.local.example.md CLAUDE.local.md

make init-ai creates the copy for you when you enable Claude Code or ECC.

Claude Code loads CLAUDE.local.md with CLAUDE.md in every session. Block-level
HTML comments like this one are stripped before loading, so the commented
examples below cost no context until you uncomment them. Keep the file short.

Never write passwords, tokens or other credentials here. Point to where they
live instead (e.g. "the OIDC client secret is in backend/configs/api.yml").
-->

# Personal preferences

<!-- Examples:
- Reply in Brazilian Portuguese; keep code, comments, commits and docs in English.
- Show the plan and wait for my confirmation before editing more than 3 files.
- Never commit or push; I review and commit myself.
- When a change touches the UI, open it with agent-browser and show me a screenshot.
- Ask before using design add-ons (ui-design, anti-ui-slop); I prefer small visual changes.
-->

# Local environment

<!-- Examples:
- API: http://localhost:3000 · health: http://localhost:3001/healthz · SPA: http://localhost:8080
- Local config: backend/configs/api.yml (copied from backend/configs/api.example.yml).
- Dev database: Postgres service "postgres" (see .devcontainer/docker-compose.yml).
- VITE_API_BASE_URL is empty in my .devcontainer/.env.local: the SPA calls the API through the Vite proxy.
- Test identity provider: https://auth.dev.example.com/realms/example
-->

# Current focus

<!-- Examples:
- Working on <ticket> in branch feat/<name>; main areas: backend/internal/usecase/<context>/, frontend/src/features/<feature>/.
- The customers screen is internal (dashboard); no SEO work there.
- Known flaky test: <TestName>; ignore it unless the task is about it.
-->
