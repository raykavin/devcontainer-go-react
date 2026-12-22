// Exercise the real Make targets without opening a session or using a provider.
const { test } = require('node:test')
const assert = require('node:assert/strict')
const { execFileSync, spawnSync } = require('node:child_process')
const fs = require('node:fs')
const { join } = require('node:path')
const { tmpdir } = require('node:os')

const project = join(__dirname, '../..')
const react = fs.existsSync(join(project, '.claude/agents/react-implementer.md'))

function fixture(t) {
  const home = fs.mkdtempSync(join(tmpdir(), 'session profiles-'))
  t.after(() => fs.rmSync(home, { recursive: true, force: true }))
  const cwd = join(home, 'repo')
  const env = { HOME: home, TEST_EXIT: '0', PATH: home + ':' + process.env.PATH }
  fs.mkdirSync(join(cwd, 'scripts/sh'), { recursive: true })
  for (const file of ['Makefile', 'scripts/sh/ai-session.sh'])
    fs.copyFileSync(join(project, file), join(cwd, file))
  fs.writeFileSync(join(home, 'claude'), `#!/bin/sh
printf '%s\\0' "$@" "react=$AI_REACT_SESSION"
exit "$TEST_EXIT"
`, { mode: 0o755 })
  const git = (...args) => execFileSync('git', args, { cwd, env })
  git('init', '-q', '-b', 'main')
  function launch(target, overrides = {}) {
    return spawnSync('make', ['--no-print-directory', target], {
      cwd, env: { ...env, ...overrides }, encoding: 'utf8',
    })
  }
  function args(target, overrides) {
    const proc = launch(target, overrides)
    assert.equal(proc.status, 0, proc.stderr)
    return proc.stdout.split('\0').slice(0, -1)
  }
  function commit() {
    git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
      'commit', '-qm', 'fixture', '--allow-empty')
  }
  return { args, launch, commit }
}

test('make ai stays unchanged and named profiles propagate CLI failures', t => {
  const { args, launch } = fixture(t)
  assert.deepEqual(args('ai'), ['--model', 'sonnet', '--advisor', 'opus', 'react='])
  assert.notEqual(launch('ai-polaris', { TEST_EXIT: '7' }).status, 0)
})

test('only the lead coordinates, only writers get a worktree and edit tools', t => {
  const { args, commit } = fixture(t)
  commit()
  for (const name of ['Polaris', 'Sirius', 'Vega', 'Rigel']) {
    const argv = args('ai-' + name.toLowerCase())
    const flag = key => argv[argv.indexOf(key) + 1]
    const writer = name === 'Sirius' || name === 'Vega'
    assert.equal(flag('--name'), name)
    assert.equal(argv.filter(arg => arg === '--name').length, 1)
    assert.equal(argv.includes('--worktree'), writer)
    assert.equal(argv.includes('--advisor'), name === 'Polaris')
    assert.equal(argv.includes('react=1'), react && name === 'Vega')
    const prompt = flag('--append-system-prompt')
    if (name === 'Polaris') {
      assert.match(prompt, /\/orchestrate sessions/)
      assert.ok(!argv.includes('--tools'))
      continue
    }
    const tools = flag('--tools').split(',')
    for (const tool of ['Read', 'ListAgents', 'SendMessage']) assert.ok(tools.includes(tool))
    for (const tool of ['Agent', 'Task', 'Workflow']) assert.ok(!tools.includes(tool))
    for (const tool of ['Edit', 'Write']) assert.equal(tools.includes(tool), writer)
    const agent = !writer ? 'code-reviewer' : react && name === 'Vega' ? 'react-implementer' : 'go-implementer'
    assert.ok(prompt.includes('.claude/agents/' + agent + '.md'))
    if (writer) assert.match(prompt, name === 'Sirius' ? /You own Go/ : react ? /You own React/ : /You own Go adapters/)
  }
})

test('custom labels reach the lead and worker without changing role or worktree', t => {
  const { args, commit } = fixture(t)
  commit()
  const env = { AI_POLARIS_NAME: 'Lead', AI_VEGA_NAME: 'Vega.2' }
  for (const target of ['ai-polaris', 'ai-vega']) {
    const argv = args(target, env)
    assert.equal(argv[argv.indexOf('--name') + 1], target === 'ai-vega' ? 'Vega.2' : 'Lead')
    assert.match(argv[argv.indexOf('--append-system-prompt') + 1], /lead=Lead.*Vega\.2/)
    assert.equal(argv.includes('--worktree'), target === 'ai-vega')
  }
})

test('unsafe or duplicate labels and an unborn writer baseline stop before launch', t => {
  const { launch } = fixture(t)
  for (const result of [launch('ai-vega'), ...['--help', 'a/b', 'rigel', 'a\nb'].map(
    name => launch('ai-polaris', { AI_SIRIUS_NAME: name }))]) {
    assert.notEqual(result.status, 0)
    assert.equal(result.stdout, '')
  }
})
