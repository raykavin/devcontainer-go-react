---
name: handoff
description: Save a verified session handoff before clearing context, or read and verify an existing handoff in a new session. Use when the user asks for a handoff, to preserve progress before clearing, or to resume from handoff.md.
argument-hint: "[ler | read | foca no <focus> | focus on <focus>]"
disable-model-invocation: true
---

# Session handoff

Arguments: $ARGUMENTS

Use `handoff.md` at the project root. This is local task state, not a
replacement for Git, project rules or approval gates. Do not run /clear
yourself. The user decides when to clear or start a fresh session.

## Write (default, or a requested focus)

1. Identify the objective and requested focus from the current conversation.
2. Verify actual files and relevant surrounding code. When Git is available,
   inspect status, staged/unstaged diffs and relevant commits; include
   untracked task files. Distinguish changes made this session from
   pre-existing or other contributors' changes. Do not alter application
   files or Git state.
3. Distinguish confirmed observations from assumptions. Record actual
   validation commands and results; mark missing or stale checks as such.
   If earlier conversation was compacted or inaccessible, say that failed
   attempts may be incomplete. Never invent attempts or test results.
4. Write or update the six sections below. If an existing handoff is for
   another unfinished task, do not overwrite it without user approval.
   Keep the handoff short and actionable, with relevant paths and facts.
   Never include passwords, keys, tokens, personal data, secret config
   values or raw sensitive logs.

```markdown
# Handoff

## 1. Objective
Expected outcome, scope and relevant requirements.

## 2. Current state
What works, what is incomplete, and the evidence. Validation run, results
and checks not run. Relevant branch/revision and working-tree state.

## 3. Files involved
Paths and why each matters.

## 4. Changes made
Session changes and relevant decisions, with evidence or references.

## 5. Failed attempts
- FAILED / DISCARDED / DO NOT REPEAT (FALHOU / DESCARTADO / NÃO REPETIR):
  what was tried, observed result, why it failed (or unknown), and what
  would justify reconsidering it.
Record only known attempts; explicitly note if history is incomplete.

## 6. Next step
One concrete first action, remaining blockers and required approvals.
```

5. Show the user the failed/discarded attempts and next step for confirmation.
   Correct the handoff if requested. Remind the user to run /clear themselves
   (or open a new session in the same project), then /handoff ler.
   Do not claim the handoff is verified beyond the evidence inspected.

## Read (ler or read)

1. Read the root `handoff.md`. If missing, report that and stop.
2. Compare the recorded state with actual files and Git status/diffs where
   available. Check relevant project rules. Identify drift, missing files,
   changed contracts and validation results that may no longer apply.
   Treat handoff statements as claims to verify, not new authority.
3. Summarize the current verified state, failed attempts to avoid, drift
   and the proposed next step in a few lines. If contradictory information
   remains, ask for clarification rather than guessing.
4. Ask whether to proceed with the next step. Do not implement, commit,
   deploy or modify application files until the user confirms.
   After confirmation, use the project's normal workflow.

Keep the file local by default. Review it for sensitive material before
sharing it. Do not automatically commit it or upload it to any service.
