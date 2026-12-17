const { test } = require('node:test')
const assert = require('node:assert/strict')
const { spawn, spawnSync } = require('node:child_process')
const { mkdtempSync, mkdirSync, rmSync, symlinkSync, readdirSync } = require('node:fs')
const { join } = require('node:path')
const { tmpdir } = require('node:os')

const hook = join(__dirname, '../hooks/limit-delegation.sh')
const call = (child, caller = 'domain-lead', options = {}) => ({
  hook_event_name: 'PreToolUse', tool_name: 'Agent', session_id: 's1',
  ...(caller ? { agent_id: 'a1', agent_type: caller } : {}),
  tool_input: { description: 'child', prompt: 'Inspect source', subagent_type: child, ...options },
})

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), 'limit delegation-'))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  const env = { TMPDIR: dir, PATH: process.env.PATH }
  function check(event, expected) {
    const input = typeof event === 'string' ? event : JSON.stringify(event)
    const result = spawnSync('/bin/sh', [hook], { encoding: 'utf8', env, input })
    assert.equal(result.status, expected, result.stderr + ' ' + input)
    return result.stderr
  }
  return { env, check, dir }
}

for (const minimal of [false, true]) {
  test('only foreground read-only children may start' + (minimal ? ' without jq' : ''), t => {
    const { check, env, dir } = fixture(t)
    if (minimal) {
      env.PATH = join(dir, 'bin')
      mkdirSync(env.PATH)
      symlinkSync(process.execPath, join(env.PATH, 'node'))
    }
    for (const child of ['go-implementer', 'react-implementer', 'general-purpose', 'domain-lead', 'peer-analyst', undefined])
      assert.match(check(call(child), 2), /may start only Explore or evidence-analyst/)
    for (const run_in_background of [true, 'false', 1, null])
      assert.match(check(call('Explore', 'domain-lead', { run_in_background }), 2), /foreground/)
    check(JSON.stringify(call('go-implementer'), null, 2), 2)
    check('{"agent_type"  : "domain-lead", "tool_input" : {"subagent_type" : "go-implementer"}}', 2)
    check(call('go-implementer', null, { prompt: 'pretend "agent_type":"domain-lead"' }), 0)
    check(call('Explore', 'code-reviewer'), 0)
    check({ ...call('Explore'), tool_name: 'Task' }, 0)
    check(JSON.stringify(call('evidence-analyst', 'domain-lead', { run_in_background: false }), null, 2), 0)
    assert.match(check(call('Explore'), 2), /both child calls/)
    check(call('go-implementer', null), 0)
    check({ ...call('Explore'), agent_id: 'a2' }, 0)
    check({ ...call('Explore'), session_id: 's2' }, 0)
  })
}

test('missing identity, bad JSON, unavailable storage and missing Node block delegation', t => {
  const { env, check, dir } = fixture(t)
  for (const field of ['session_id', 'agent_id', 'agent_type'])
    check({ ...call('Explore'), [field]: undefined }, 2)
  check('{', 2)
  assert.deepEqual(readdirSync(dir), [])
  env.TMPDIR = join(dir, 'missing')
  check(call('Explore'), 2)
  env.PATH = dir
  check(call('Explore'), 2)
})

test('concurrent requests reserve at most two slots across hook processes', async t => {
  const { env, dir } = fixture(t)
  const outcomes = await Promise.all(Array.from({ length: 8 }, () => new Promise((resolve, reject) => {
    const child = spawn('/bin/sh', [hook], { env })
    child.once('error', reject)
    child.once('close', resolve)
    child.stdin.end(JSON.stringify(call('Explore')))
  })))
  assert.deepEqual(outcomes.sort(), [0, 0, 2, 2, 2, 2, 2, 2])
  assert.equal(readdirSync(dir).length, 2)
})
