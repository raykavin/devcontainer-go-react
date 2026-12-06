---
description: Review UI files with the ui-reviewer subagent - accessibility, responsiveness, loading/error/empty states, visual consistency, and SEO only for public pages. Read-only.
argument-hint: "[files, folder or route - defaults to changed UI files]"
disable-model-invocation: true
allowed-tools:
  - Bash(git status *)
  - Bash(git diff *)
---

# Review the UI

Scope requested: $ARGUMENTS

Changed UI files (`git status --short frontend`):

!`git status --short frontend`

1. **Scope.** Use the files, folder or route given above; otherwise the
   changed `.tsx`, `.css`, `frontend/index.html` and `frontend/public/`
   files listed. If there is nothing to review, say so and stop.
2. **Delegate** to the `ui-reviewer` subagent with the exact scope and
   whether the screens are internal or public (ask the user if you can't
   tell from the code).
3. Reuse current browser evidence or inspect the running app with
   agent-browser when available, without changing application data.
   Check relevant states and widths from the UI rules. Report if only
   static review was possible.
4. Add `web-design-guidelines` or an ECC accessibility specialist only
   for a concrete gap in the project review. Keep all reviews read-only,
   avoid external design searches and merge duplicate findings.
5. Return one report grouped as **Critical**, **Blocking**, **Should fix** and **Nit**,
   with `path:line`, evidence, impact, the affected screen/state and the concrete fix. Distinguish static inference from browser evidence.
6. Do not modify files. End by asking which findings to fix.
