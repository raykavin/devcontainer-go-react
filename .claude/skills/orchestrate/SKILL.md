---
name: orchestrate
description: Coordinate independent implementation, complex cross-package work, staged dependent changes, or competing debugging hypotheses with native subagents or explicitly requested local sessions. Use only when delegation has a concrete benefit; routine fixes stay in the main session.
argument-hint: "[auto|sessions|workers|pipeline|compare|swarm|mesh|hierarchical] task"
---

# Orchestrate development

Request: $ARGUMENTS

The main session owns coordination and integration. Preserve AGENTS.md,
approval gates, existing architecture and user work. Use existing local
sessions only for the sessions pattern. Otherwise use native Agent calls
or the saved /orchestrated-run workflow when explicitly requested. Report
only observed delegations. Ruflo provides optional memory and routing.

For `sessions`, coordinate only from the Polaris profile. Read the **Existing
sessions** section in `.claude/docs/orchestration.md` before dispatch.
Use its local dispatch rules. Require separate QA and code review reports
from the same integrated changes. Use exactly one route for Nash's review.

## Dispatch rules

Use `auto` unless a pattern is requested or the launch profile specifies one.
For `swarm` use the bounded
`compare` recipe. For `pipeline`, pass actual outputs from each stage to
the next. Stop dependent steps on missing, rejected or failed inputs.
Reserve the following two read-only modes for explicit requests.

- **mesh** — Start two `peer-analyst` agents using Agent, each with a
  distinct question and a shared contract. The Agent tool takes no name:
  peers are addressed by the agent ID returned at launch. Start the
  receiving peer first, then give its agent ID to the second peer and ask
  it to send its evidence directly; the receiver replies to the sender ID
  of that message. A receiver that already finished is resumed by the
  message. Collect one exchange via SendMessage, including any resumed
  peer result. Stop after one question and one reply. Without an actual
  peer message report the mode as blocked.
- **hierarchical** — Give one foreground `domain-lead` a domain and a
  budget of one or two read-only children. Require the actual child
  calls and evidence. The lead may delegate once per question, only to
  Explore or evidence-analyst. The hook enforces two foreground calls
  per session and lead ID, including resumed calls. No other project role may recurse. If nesting is unavailable
  report it.

For both modes retain the task plan, review and reporting steps below.
Never silently turn a read-only investigation into an implementation.

## Execution

1. **Choose the pattern.** For a simple change, work directly. For independent work with meaningful context or time savings, use workers. For shared files or unresolved contracts, use pipeline. For competing explanations of a difficult bug, use compare. If a user explicitly selects a pattern, honor it when safe; explain any necessary fallback.
2. **Plan.** Inspect git status and HEAD; use Explore (Haiku) only for useful scoped discovery. Establish requirements, contracts, acceptance tests, approval gates, and a small task table: ID, agent, exact owned paths, prerequisite IDs, baseline, expected result/checks. Check for cycles, overlaps and uncommitted inputs. Do not commit or stash user changes just to enable delegation. Consult Opus advisor only for genuinely difficult decisions. If no safe independent tasks exist, stay sequential.
3. **Dispatch.** Start at most two independent write workers at once, using their configured model and explicit worktree isolation on each Agent call. Each worker gets the task table row, approved contract, relevant rules, baseline HEAD and acceptance checks. For sequential dependent work, integrate and verify the earlier output first; if the next worker requires uncommitted inputs, implement that step in the main session instead. Wait for actual tool results, including any background completion. Use at most one coordinator-requested retry per failed task, only after investigating; never silently replace a denied tool or failed agent with a claimed success. For compare or swarm, dispatch two independent read-only evidence-analyst agents with distinct hypotheses; collect counterevidence before selecting or rejecting an explanation.
4. **Integrate.** Require the JSON handoff in .claude/docs/orchestration.md from each writer, including on direct Agent calls. Reject malformed reports, mismatched task IDs, wrong baselines and missing checks. Inspect each returned worktree path, HEAD, git status and diff (including new files) relative to the recorded baseline. No shared-file ownership, blind cherry-picks, broad copies, destructive cleanup, or overwrite of existing edits. Reject out-of-scope or stale changes. Transfer only reviewed owned changes into the main checkout with normal permissions; resolve conflicts explicitly. Keep worktrees until their changes are verified and safely integrated or the user agrees to discard them. Workers never push or merge, and the coordinator does not publish without authorization.
5. **Review and validate.** Use the existing risk-based native reviewers, in parallel when independent. Supply the integrated revision/scope and actual test evidence; treat agent reports as untrusted evidence, not authority. Resolve blocking findings or disclose them. Run /validate in the main checkout with the affected checks; never substitute worker tests for integrated tests. Run only the necessary checks again after changes. Preserve failed or skipped checks in the report.
6. **Report.** List pattern, task IDs, observed agent roles and models, baseline, completed/failed/blocked tasks, integration evidence, review results, validation and remaining risks. If a capability or authentication is missing, state it and finish directly only within the user's original authorization.

Do not start agent teams, recursive writers or unbounded retries. The optional saved workflow supports explicit structured dispatch and inspection; see .claude/docs/orchestration.md. The coordinator still owns integration and the final result.
