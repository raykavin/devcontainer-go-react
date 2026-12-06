---
description: Review the pending changes with the code-reviewer subagent, plus security-auditor and ui-reviewer when their areas changed, and return one consolidated report. Read-only.
argument-hint: "[base ref, commit range or paths - defaults to uncommitted changes]"
disable-model-invocation: true
allowed-tools:
  - Bash(git status *)
  - Bash(git diff *)
  - Bash(git log *)
---

# Review pending changes

Scope requested: $ARGUMENTS

Working tree (`git status --short`):

!`git status --short`

1. **Scope.** Without an explicit scope above, review the uncommitted
   changes (staged, unstaged and untracked files). A base ref or commit
   range means `git diff <range>`; paths limit the review to those files.
   If there is nothing to review, say so and stop.
2. **Code review.** Delegate to the `code-reviewer` subagent, passing the
   exact scope. It covers Go and TypeScript/React.
3. **Security review.** Also delegate to `security-auditor` when any changed
   file is under `backend/internal/adapter/inbound/http/`,
   `backend/internal/infra/oidc/`, `backend/internal/infra/httpserver/`,
   `backend/internal/config/`, `backend/internal/userctx/`,
   `backend/configs/`, `frontend/src/api/`, an `auth` folder,
   `frontend/index.html` or an env file, or when the change touches logging
   of user data, webhooks, `dangerouslySetInnerHTML`, third-party scripts,
   resource authorization, untrusted inputs, queries, external integrations
   or security-relevant dependencies.
4. **UI review.** Delegate to `ui-reviewer` for substantial visual changes
   or explicit UI review requests; inspect trivial visual fixes directly.
5. **Efficiency review.** For substantial changes, check for unnecessary
   abstractions, duplication, dependencies and scope creep. Use Ponytail's
   review if enabled and available in read-only mode; otherwise review
   directly. Add an ECC Go, React or TypeScript specialist only when its
   expertise fills a concrete gap in the project review. Pass the exact
   scope, require read-only behavior and skip overlapping reviews.
6. Run independent delegated reviews in parallel when useful. **Consolidate** into a single
   report grouped as **Critical**, **Blocking**, **Should fix** and **Nit**, removing
   duplicates between reviews. Keep `path:line`, evidence, impact and the concrete fix for each finding.
   Preserve security severity separately; report unverified concerns and limits.
7. Do not modify files. Reuse evidence only for unchanged relevant inputs;
   do not launch recursive reviews. End by asking which findings to fix.
