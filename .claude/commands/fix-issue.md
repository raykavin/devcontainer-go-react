---
description: Fix a bug test-first - reproduce it (with a failing test when the side has a test runner), fix the root cause with the smallest change, then validate. Backend or frontend.
argument-hint: "<bug description, error message or issue link>"
disable-model-invocation: true
---

# Fix an issue

Issue: $ARGUMENTS

For an explicit orchestration request or independent diagnostic questions,
the main session may use `/orchestrate swarm` for competing hypotheses or
`/orchestrate pipeline` for dependent stages. Keep one implementation path
after diagnosis, reuse the evidence below, and validate the integrated fix.
Workers never invoke orchestration themselves. Small fixes stay direct.

1. **Understand.** Restate the expected vs. actual behavior in one or two
   sentences. If the report is ambiguous about the expected behavior, ask
   before changing code.
2. **Locate.** Find the code path involved: backend through the gopls MCP
   tools (`go_search`, `go_symbol_references`) when available, before
   grepping; frontend from the screen or component the user sees down to
   the hook and API call. A wrong value on screen may come from the API:
   check the response before blaming the UI. Identify the side and layer
   that own the defect (`AGENTS.md`) and read that area's rule in
   `.claude/rules/`.
3. **Reproduce.**
   - Backend: a Go test that fails for the reported reason
     (`.claude/rules/go/testing.md`).
   - Frontend with a test runner: a behavior test that fails
     (`.claude/rules/react/testing.md`). Without one: reproduce in the
     running app (agent-browser when installed) and write down the exact
     steps; don't add a runner without approval.
   - If the bug can't be reproduced (environment, timing, external
     service), explain why and agree on another verification before fixing.
4. **Fix the root cause** with the smallest coherent change, in the layer
   that owns it. Don't patch symptoms (a handler or component hiding a
   use-case or API defect). If the fix changes the API contract, update both
   sides and ask first when it breaks compatibility. Report unrelated
   problems instead of fixing them.
   Reuse existing helpers and standard library features before writing new
   code. Apply Ponytail guidance when enabled, without removing required
   validation or regression tests. Use ECC build/testing assistance only
   if it helps diagnose a non-trivial failure; avoid unrelated cleanup.
5. **Review.** Apply the risk criteria in `CLAUDE.md`: delegate
   `code-reviewer` for non-trivial fixes and `security-auditor` for
   security-sensitive changes regardless of size. Include `ui-reviewer`
   for substantial visual changes. Reuse evidence, resolve in-scope
   findings subject to approval gates and avoid duplicate reviews.
   Small low-risk fixes need only direct inspection.
6. **Validate.** Run the new test or repeat the reproduction steps, then
   `/validate` for the side(s) touched.
7. **Report:** root cause, the fix (`path:line`), the regression test or
   reproduction steps, the validation results, and any public contract
   affected.
