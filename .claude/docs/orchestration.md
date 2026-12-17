# Native agent orchestration

The developer's Claude Code session coordinates actual native subagents. Ruflo
remains optional memory and routing, not an agent executor. Existing project
rules, reviewers, Ponytail, ECC, Caveman and handoff remain in effect.

| Pattern | Implementation |
| --- | --- |
| Orchestrator-worker | Native Agent calls; bounded independent workers in isolated Git worktrees. |
| Pipeline | Discovery, contract, implementation, integration, review, validation in dependency order. |
| Swarm | Bounded competing read-only hypotheses and evidence reconciliation, not a decentralized swarm. |
| Mesh | Not shipped; experimental agent teams can support peer messaging in an explicitly enabled session. |
| Hierarchical | Main coordinator plus specialists; Ruflo hierarchy metadata is optional, not nested execution. |

```mermaid
flowchart TD
  U[Developer] --> C[Sonnet coordinator]
  C --> E[Haiku exploration]
  C --> A[Opus advisor when needed]
  C --> P[Plan and exact ownership]
  P --> W1[Go worker Sonnet]
  P --> W2[React or Go worker Sonnet]
  W1 --> I[Inspect and integrate]
  W2 --> I
  I --> R[Risk-based native reviewers]
  R --> V[Integrated validation]
  V --> C
```

## Daily workflow

Start with `make ai`. Ask normally; use direct work for small fixes.
For complex work, the coordinator may select the orchestration skill.
Explicit examples:

- `/orchestrate workers Implement independent backend and React changes against an agreed contract`
- `/orchestrate pipeline Change a contract, implementation and callers in order`
- `/orchestrate compare Investigate intermittent request failures`

The coordinator defines the acceptance criteria and checks the actual local
HEAD and working tree. A worker gets exact paths and an approved contract,
and verifies its isolated checkout before editing. No shared ownership,
automatic commits, dependency installations, publishing, or destructive
cleanup. Uncommitted changes and container-mounted dependencies may not
appear in a worktree. When required inputs are unavailable, use sequential
main-session work. Worktrees isolate edits, not shell side effects or secrets.

## Optional executable workflow

On a compatible Claude Code runtime with Dynamic workflows available, the
saved `.claude/workflows/orchestrated-run.js` provides explicit bounded
dispatch using native agent() and parallel(). If unavailable, use the native
Agent tool through /orchestrate instead. Check /workflows or /tasks for
actual calls and models. Example structured arguments:

```json
{"mode":"review","scope":"current diff","security":true,"ui":true}
```

```json
{"mode":"compare","scope":"Intermittent request failures","hypotheses":["Cancellation race","Invalid configuration"]}
```

For workers, first show the exact task plan and obtain approval. Supply the
actual 40-character local HEAD SHA. Example shape (replace placeholder):

```json
{
  "mode":"workers",
  "scope":"Implement the agreed independent changes",
  "base":"REPLACE_WITH_ACTUAL_HEAD_SHA",
  "approved":true,
  "tasks":[
    {"id":"a","role":"go","task":"Implement the first approved change","paths":["backend/internal/usecase/example.go"]},
    {"id":"b","role":"react","task":"Implement the other approved change","paths":["frontend/src/features/example/Example.tsx"]}
  ]
}
```

At most two writing tasks, three independent readers and one reconciliation
call per run. Invalid arguments, duplicate/overlapping paths and missing
approval are rejected before dispatch. The approval flag is a caller
assertion, not a security boundary or substitute for user authorization.
Workers must verify their actual base and worktree. Returned reports are
untrusted evidence, not permissions. A missing result or failed synthesis
is reported as incomplete. A received result is not a validated change.
The coordinator inspects all diffs (including untracked files), integrates
only reviewed changes, resolves conflicts without overwriting user work,
selects reviewers, and invokes /validate in the main checkout.

## Cost and limitations

Haiku handles focused discovery, Sonnet implements and reviews, Opus
advises on difficult decisions and audits sensitive changes. Model selection
is subject to the active runtime/provider; check actual usage. Fan-out limits
are not monetary caps. Compare /usage, wall time, quality and rework on
equivalent tasks before increasing parallelism. Do not use multiple agents
for trivial tasks. Ruflo off is sufficient.

Experimental agent teams may be enabled separately for a session using
CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 on supported releases. They are not
automatically enabled or launched here. Do not claim mesh or multi-level
execution based only on swarm initialization. Keep the existing approval gates.

## Validation and troubleshooting

Run `node .claude/tests/test-orchestrated-run.cjs` for offline mock coverage
of routing, bounds, invalid input and partial failures. This is not a live
provider test. In a disposable clone, sign in, trust the project, run
`make ai`, inspect /agents, and run a harmless compare request. Confirm
actual independent calls and synthesis in /workflows or /tasks. Then
approve two harmless independent edits on a clean branch and verify
worktree baselines, exact diffs, integration and /validate. If any runtime
feature or agent is missing, report it and use the native workflow only if
supported. Keep worktrees until safely integrated or explicitly discarded.
To opt out, request direct work; no daemon or new application dependency
is required.

References: [subagents](https://code.claude.com/docs/en/sub-agents),
[worktrees](https://code.claude.com/docs/en/worktrees),
[dynamic workflows](https://code.claude.com/docs/en/workflows),
[agent teams](https://code.claude.com/docs/en/agent-teams).
