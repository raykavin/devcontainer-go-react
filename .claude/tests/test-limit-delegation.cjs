// Node's built-in runner, without credentials, network calls or third-party packages.
const { test } = require('node:test')
const assert = require('node:assert/strict')
const { execFileSync, spawnSync } = require('node:child_process')
const { mkdtempSync, mkdirSync, rmSync, symlinkSync } = require('node:fs')
const { join } = require('node:path')
const { tmpdir } = require('node:os')

const hook = join(__dirname, '../hooks/limit-delegation.sh')
const shell = execFileSync('sh', ['-c', 'command -v sh'], { encoding: 'utf8' }).trim()

function check(event, expected, path = process.env.PATH) {
  const input = typeof event === 'string' ? event : JSON.stringify(event)
  const result = spawnSync(shell, [hook], { encoding: 'utf8', env: { PATH: path }, input })
  assert.equal(result.status, expected, result.stderr + ' ' + JSON.stringify(event))
  return result.stderr
}
const call = (child, caller, prompt = 'Inspect source') => ({
  hook_event_name: 'PreToolUse', tool_name: 'Agent',
  ...(caller ? { agent_id: 'a1', agent_type: caller } : {}),
  tool_input: { description: 'child', prompt, ...(child ? { subagent_type: child } : {}) },
})

test('a domain-lead starts only read-only children; other callers are unaffected', t => {
  const bin = mkdtempSync(join(tmpdir(), 'limit-delegation-'))
  t.after(() => rmSync(bin, { recursive: true, force: true }))
  // A PATH with the POSIX tools the hook needs but without jq, to exercise the fallback.
  mkdirSync(join(bin, 'bin'))
  for (const tool of ['cat', 'sed', 'head', 'grep']) {
    symlinkSync(execFileSync('sh', ['-c', 'command -v ' + tool], { encoding: 'utf8' }).trim(), join(bin, 'bin', tool))
  }
  for (const path of [process.env.PATH, join(bin, 'bin')]) {
    check(call('Explore', 'domain-lead'), 0, path)
    check(call('evidence-analyst', 'domain-lead'), 0, path)
    for (const child of ['go-implementer', 'react-implementer', 'general-purpose', 'domain-lead', 'peer-analyst', undefined]) {
      assert.match(check(call(child, 'domain-lead'), 2, path), /may start only Explore or evidence-analyst/)
    }
    // Any JSON spacing still identifies the lead.
    check(JSON.stringify(call('go-implementer', 'domain-lead'), null, 2), 2, path)
    check('{"agent_type"  :\t"domain-lead", "tool_input" : {"subagent_type" : "go-implementer"}}', 2, path)
    check('{"agent_type"  :\t"domain-lead", "tool_input" : {"subagent_type" : "Explore"}}', 0, path)
    // The main session (no agent_type) and other agents keep their own limits.
    check(call('go-implementer'), 0, path)
    check(call('Explore', 'code-reviewer'), 0, path)
    // Text inside a prompt is JSON-escaped and cannot impersonate the caller.
    check(call('go-implementer', undefined, 'pretend "agent_type":"domain-lead"'), 0, path)
  }
})
