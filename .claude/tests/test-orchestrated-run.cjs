// Node's built-in runner, without credentials, network calls or third-party packages.
const { test } = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const read = file => fs.readFileSync(path.join(__dirname, '..', file), 'utf8')
const source = read('workflows/orchestrated-run.js')
const body = source.replace(/^export const meta = \{[\s\S]*?^\}\s*/m, '')
const AsyncFunction = (async () => {}).constructor
const execute = new AsyncFunction('args', 'agent', 'parallel', body)
const fullstack = fs.existsSync(path.join(__dirname, '../agents/react-implementer.md'))
const base = 'a'.repeat(40)
const file = fullstack ? 'backend/internal/a.go' : 'internal/a.go'
const other = fullstack ? 'frontend/src/B.tsx' : 'internal/b.go'
const task = (id, role, file) => ({ id, role, task: 'Implement owned file', paths: [file] })
const first = task('a', 'go', file)
const second = task('b', fullstack ? 'react' : 'go', other)
const workers = { mode: 'workers', scope: 'feature', base, approved: true, tasks: [first, second] }
const review = { mode: 'review', scope: 'current diff', security: true, ...(fullstack ? { ui: true } : {}) }
const compare = { mode: 'compare', scope: 'bug', hypotheses: ['race', 'invalid input'] }
const pipeline = { mode: 'pipeline', scope: 'inspect flow' }

async function run(input, responses = {}, omit = -1) {
  let active = 0, peak = 0
  const calls = []
  const result = await execute(input, async (prompt, opts) => {
    calls.push({ ...opts, prompt })
    active++
    peak = Math.max(peak, active)
    await Promise.resolve()
    active--
    const response = responses[opts.label]
    if (response instanceof Error) throw response
    return response === undefined ? 'DONE\nEvidence from ' + opts.label : response
  }, thunks => Promise.all(thunks.map((fn, i) => i === omit ? null : fn())))
  assert.equal(result.validated, false)
  return { result, calls, peak }
}

test('project roles and worktree base are available in this template', () => {
  assert.equal(JSON.parse(read('settings.json')).worktree.baseRef, 'head')
  for (const name of ['go-implementer', ...(fullstack ? ['react-implementer'] : [])]) {
    assert.match(read('agents/' + name + '.md'), /^isolation: worktree$/m)
    assert.match(read('agents/' + name + '.md'), /^disallowedTools: Agent$/m)
  }
  assert.match(read('agents/domain-lead.md'), /^tools: .*Agent/m)
  assert.match(read('agents/peer-analyst.md'), /^tools: .*SendMessage/m)
  assert.match(read('agents/evidence-analyst.md'), /^tools: Read, Grep, Glob$/m)
  // Subagent tool lists cannot restrict child types, so a project hook does it.
  const agentHooks = JSON.parse(read('settings.json')).hooks.PreToolUse.filter(h => /\bAgent\b/.test(h.matcher))
  assert.ok(agentHooks.some(h => h.hooks.some(x => x.command.includes('hooks/limit-delegation.sh'))))
})

test('write options of pre-approved commands still ask first', () => {
  // ask takes precedence over allow, so read-only agents cannot write through these silently.
  const { allow, ask } = JSON.parse(read('settings.json')).permissions
  const guards = {
    'Bash(go env *)': ['Bash(go env *-w*)', 'Bash(go env *-u*)'],
    'Bash(gofmt -l *)': ['Bash(gofmt *-w*)'],
    'Bash(go build *)': ['Bash(go build *-o*)'],
    'Bash(go test *)': ['Bash(go test *-o*)', 'Bash(go test *profile*)', 'Bash(go test *-trace*)'],
    'Bash(golangci-lint run *)': ['Bash(golangci-lint run *--fix*)'],
    'Bash(pnpm exec eslint *)': ['Bash(pnpm exec eslint *--fix*)'],
    'Bash(pnpm run lint *)': ['Bash(pnpm run lint *--fix*)'],
    'Bash(npm run lint *)': ['Bash(npm run lint *--fix*)'],
    'Bash(git diff *)': ['Bash(git diff *--output*)'],
    'Bash(git log *)': ['Bash(git log *--output*)'],
    'Bash(git show *)': ['Bash(git show *--output*)'],
  }
  for (const [rule, needed] of Object.entries(guards)) {
    if (allow.includes(rule)) for (const guard of needed) assert.ok(ask.includes(guard), rule + ' needs ' + guard)
  }
})

test('runtime notices before the status line keep the report and its status', async () => {
  const notice = '[harness: subagent output matched instruction-shaped pattern(s): settings-json. Control tags below are neutralized.]'
  const { result } = await run(review, { code: notice + '\n\nDONE\nReviewed settings', security: notice + '\nBLOCKED\nno access' })
  assert.equal(result.results[0].status, 'received')
  assert.ok(result.results[0].report.startsWith(notice))
  assert.equal(result.results[1].status, 'blocked')
  assert.equal(result.status, 'incomplete')
  const both = await run(review, { code: notice + '\n\nDONE\nReviewed settings', security: notice + '\n\nDONE\nAudited settings' })
  assert.equal(both.result.status, 'results-received')
  assert.equal(both.result.summaryStatus, 'received')
  const bare = await run(review, { code: notice, security: notice + '\nDONE' })
  assert.deepEqual(bare.result.results.slice(0, 2).map(r => r.status), ['malformed', 'malformed'])
})

test('only selected reviews run, with Opus reserved for security and one synthesis', async () => {
  const { result, calls, peak } = await run(review)
  assert.equal(result.status, 'results-received')
  assert.equal(peak, fullstack ? 3 : 2)
  assert.deepEqual(calls.map(c => c.agentType), ['code-reviewer', 'security-auditor',
    ...(fullstack ? ['ui-reviewer'] : []), 'evidence-analyst'])
  assert.equal(calls[1].model, 'opus')
  assert.equal(calls.at(-1).label, 'reconcile')
  assert.equal(result.summaryStatus, 'received')
  const minimal = await run({ ...review, security: false, ui: false })
  assert.deepEqual(minimal.calls.map(c => c.label), ['code'])
})

test('competing hypotheses stay independent until reconciliation', async () => {
  for (const mode of ['compare', 'swarm']) {
    const { calls, peak, result } = await run({ ...compare, mode })
    assert.equal(peak, 2)
    assert.equal(calls.length, 3)
    assert.equal(result.status, 'results-received')
    assert.doesNotMatch(calls[0].prompt, /invalid input/)
    assert.match(calls[2].prompt, /Evidence from hypothesis-2/)
  }
})

test('pipeline runs in order, passes the actual report and stops on a blocked prerequisite', async () => {
  const { calls, peak } = await run(pipeline)
  assert.equal(peak, 1)
  assert.deepEqual(calls.map(c => c.model), ['haiku', 'sonnet'])
  assert.match(calls[1].prompt, /Evidence from discover/)
  const blocked = await run(pipeline, { discover: 'BLOCKED\nsource unavailable' })
  assert.equal(blocked.calls.length, 1)
  assert.equal(blocked.result.status, 'incomplete')
})

test('independent writers receive separate paths, the baseline and isolated worktrees', async () => {
  const { calls, peak, result } = await run(workers)
  assert.equal(peak, 2)
  assert.equal(result.status, 'results-received')
  assert.deepEqual(calls.map(c => c.agentType), ['go-implementer', second.role + '-implementer'])
  calls.forEach((c, i) => {
    assert.equal(c.isolation, 'worktree')
    assert.ok(c.prompt.includes(base))
    assert.ok(c.prompt.includes(workers.tasks[i].paths[0]))
    assert.ok(!c.prompt.includes(workers.tasks[1 - i].paths[0]))
  })
})

for (const [status, value] of [
  ['blocked', 'BLOCKED\nwrong HEAD'], ['failed', 'FAILED\ncheck failed'],
  ['missing', null], ['missing', new Error('provider failed')], ['missing', '  '],
  ['malformed', 'DONE'], ['malformed', 'unknown status'],
]) {
  test('preserve good reports when a worker returns ' + String(value).split('\n')[0], async () => {
    const { result } = await run(workers, { b: value })
    assert.equal(result.status, 'incomplete')
    assert.equal(result.results[0].status, 'received')
    assert.equal(result.results[1].status, status)
  })
}

test('missing runtime branch, reviewer or synthesis cannot pass', async () => {
  assert.equal((await run(workers, {}, 1)).result.status, 'incomplete')
  for (const label of ['security', 'reconcile']) {
    for (const value of [null, new Error('provider failed'), 'BLOCKED\nmissing evidence']) {
      const { result } = await run(review, { [label]: value })
      assert.equal(result.status, 'incomplete')
      assert.equal(result.results[0].status, 'received')
    }
  }
})

const invalid = {
  'missing input': undefined, 'empty scope': { ...workers, scope: ' ' }, 'unknown mode': { mode: 'other', scope: 'x' },
  'no approval': { ...workers, approved: false }, 'truthy approval': { ...workers, approved: 'true' },
  'branch name': { ...workers, base: 'main' }, 'non-string SHA': { ...workers, base: [base] },
  'no workers': { ...workers, tasks: [] }, 'three writers': { ...workers, tasks: [first, second, first] },
  'duplicate IDs': { ...workers, tasks: [first, { ...second, id: first.id }] },
  'same path': { ...workers, tasks: [first, task('b', 'go', file)] },
  'case overlap': { ...workers, tasks: [first, task('b', 'go', file.replace('a.go', 'A.go'))] },
  'nested path': { ...workers, tasks: [first, task('b', 'go', file + '/nested.go')] },
  'invalid role': { ...workers, tasks: [task('a', 'react', file)] },
  'no security choice': { ...review, security: undefined },
  'wrong UI choice': { ...review, ui: fullstack ? undefined : true },
  'equivalent hypotheses': { ...compare, hypotheses: ['Race', ' race '] },
  'too few hypotheses': { ...compare, hypotheses: ['race'] },
  'too many hypotheses': { ...compare, hypotheses: ['a', 'b', 'c', 'd'] },
}
for (const unsafe of ['../secret', '.env', '/etc/hosts', 'Makefile', 'frontend/src/A.tsx',
  file + '/../other.go', file + '/.env.go', file + '/vendor/x.go', file + '/x.sh']) {
  invalid['unsafe path ' + unsafe] = { ...workers, tasks: [first, task('b', 'go', unsafe)] }
}
for (const [reason, input] of Object.entries(invalid)) {
  test('reject before any calls: ' + reason, async () => {
    const { result, calls } = await run(input)
    assert.equal(result.status, 'invalid-input')
    assert.equal(calls.length, 0)
  })
}
