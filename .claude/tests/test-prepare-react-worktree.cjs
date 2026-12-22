// Use real linked Git worktrees with stand-in package managers. No registry,
// developer configuration or cached packages required.
const { test } = require('node:test')
const assert = require('node:assert/strict')
const { execFileSync, spawnSync } = require('node:child_process')
const fs = require('node:fs')
const { join } = require('node:path')
const { tmpdir } = require('node:os')

const hook = '.claude/hooks/prepare-react-worktree.cjs'
const project = join(__dirname, '../..')
const settings = require('../settings.json')
const command = settings.hooks.PreToolUse.find(rule => rule.matcher === 'Edit|Write|MultiEdit').hooks[0].command
const locks = { npm: 'package-lock.json', pnpm: 'pnpm-lock.yaml', bun: 'bun.lock' }

function fixture(t, manager = 'npm') {
  const root = fs.mkdtempSync(join(tmpdir(), 'react preparation-'))
  t.after(() => fs.rmSync(root, { recursive: true, force: true }))
  const main = join(root, 'main')
  const worker = join(main, '.claude/worktrees/worker one')
  const log = join(root, 'calls')
  const env = {
    HOME: root, PATH: join(root, 'bin') + ':' + process.env.PATH, LOG: log,
    CLAUDE_PROJECT_DIR: main, AI_PREPARE_REACT_WORKTREE: '1',
  }
  const write = (file, content = '') => {
    fs.mkdirSync(join(file, '..'), { recursive: true })
    fs.writeFileSync(file, content, { mode: 0o755 })
  }
  const git = (...args) => execFileSync('git', args, { cwd: main, env, encoding: 'utf8' })
  write(join(main, hook), fs.readFileSync(join(project, hook)))
  write(join(main, 'Makefile'), fs.readFileSync(join(project, 'Makefile')))
  write(join(main, '.devcontainer/docker-compose.yml'), '  PKG_MANAGER: "' + manager + '"\n')
  write(join(main, 'frontend/package.json'), '{}')
  write(join(main, 'frontend', locks[manager]), 'locked')
  write(join(main, 'frontend/src/sample.tsx'))
  write(join(main, '.gitignore'), 'node_modules/\n/.claude/worktrees/\n')
  const sentinel = join(main, 'frontend/node_modules/keep')
  write(sentinel, 'original')
  git('init', '-q')
  git('add', '.')
  git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'fixture')
  git('worktree', 'add', '-q', '--detach', worker, 'HEAD')
  write(join(root, 'bin', manager), `#!/bin/sh
set -eu
echo "$PWD $0 $*" >> "$LOG"
test -f "${locks[manager]}" && test -f package.json || exit 1
mkdir -p node_modules/.bin
echo changed > package.json
echo changed > "${locks[manager]}"
case "$MODE" in
  fail) echo private-registry-detail >&2; exit 1 ;;
  partial) exit 0 ;;
esac
for tool in eslint tsc vite; do
  echo '#!/bin/sh' > "node_modules/.bin/$tool"
  chmod +x "node_modules/.bin/$tool"
done
`)
  const event = { agent_type: 'react-implementer', cwd: worker, tool_input: { file_path: 'frontend/src/sample.tsx' } }
  function run(expected, changes = {}, overrides = {}, manual = false) {
    const before = git('-C', worker, 'status', '--porcelain')
    const result = spawnSync(manual ? 'make' : '/bin/sh', manual ? ['ai-prepare-react'] : ['-c', command], {
      cwd: manual ? worker : main, env: { ...env, MODE: '', ...overrides },
      input: JSON.stringify({ ...event, ...changes }), encoding: 'utf8',
    })
    assert.equal(result.status, expected, result.stdout + result.stderr)
    assert.equal(fs.readFileSync(sentinel, 'utf8'), 'original')
    assert.equal(git('-C', worker, 'status', '--porcelain'), before)
    return result.stderr
  }
  return { main, worker, log, run, modules: join(worker, 'frontend/node_modules') }
}

for (const [manager, args] of Object.entries({
  npm: 'ci --ignore-scripts --include=dev --no-audit --no-fund',
  pnpm: 'install --frozen-lockfile --ignore-scripts --ignore-pnpmfile --config.extend-node-path=false',
  bun: 'install --frozen-lockfile --ignore-scripts',
})) {
  test('prepare ' + manager + ' once before editing with the selected lockfile', t => {
    const { run, main, worker, log, modules } = fixture(t, manager)
    run(0, {}, { PKG_MANAGER: manager })
    run(0, { cwd: main, tool_input: { file_path: join(worker, 'frontend/src/new.tsx') } })
    run(0, {}, { CLAUDE_PROJECT_DIR: worker })
    const calls = fs.readFileSync(log, 'utf8').trim().split('\n')
    assert.equal(calls.length, 1)
    assert.ok(calls[0].startsWith(join(worker, '.react-install-')))
    assert.ok(calls[0].endsWith('/' + manager + ' ' + args))
    for (const tool of ['eslint', 'tsc', 'vite']) fs.accessSync(join(modules, '.bin', tool), fs.constants.X_OK)
  })
}

test('disabled, non-React and ordinary edits do not install anything', t => {
  const { run, log, modules } = fixture(t)
  run(0, {}, { AI_PREPARE_REACT_WORKTREE: '' })
  run(0, { agent_type: 'go-implementer' })
  run(0, { agent_type: undefined })
  assert.ok(!fs.existsSync(log) && !fs.existsSync(modules))
  run(0, {}, { AI_PREPARE_REACT_WORKTREE: '' }, true)
  assert.ok(fs.existsSync(modules))
})

test('reject the primary tree, unregistered paths, wrong manager and redirected modules', t => {
  const { main, worker, run, log, modules } = fixture(t)
  run(2, { cwd: main })
  run(2, { cwd: join(main, '.claude/worktrees/unknown') })
  run(2, { tool_input: { file_path: 'frontend/src/../../backend/x.go' } })
  run(2, {}, { PKG_MANAGER: 'pnpm' })
  run(2, {}, { PKG_MANAGER: 'unknown' })
  fs.symlinkSync(join(main, 'frontend/node_modules'), modules)
  run(2)
  assert.ok(fs.lstatSync(modules).isSymbolicLink())
  assert.ok(!fs.existsSync(log))
  assert.ok(fs.existsSync(join(worker, 'frontend/package-lock.json')))
})

test('incomplete user installs are preserved and install errors leave a clean retry', t => {
  const { run, modules, log } = fixture(t)
  assert.doesNotMatch(run(2, {}, { MODE: 'fail' }), /private-registry-detail/)
  assert.ok(!fs.existsSync(modules))
  run(2, {}, { MODE: 'partial' })
  assert.ok(!fs.existsSync(modules))
  fs.mkdirSync(modules)
  fs.writeFileSync(join(modules, 'mine'), 'keep')
  run(2)
  assert.equal(fs.readFileSync(join(modules, 'mine'), 'utf8'), 'keep')
  assert.equal(fs.readFileSync(log, 'utf8').trim().split('\n').length, 2)
})

test('a missing, mixed or uncommitted lockfile never starts an install', t => {
  const { worker, run, log } = fixture(t)
  const lock = join(worker, 'frontend/package-lock.json')
  fs.writeFileSync(lock, 'local edits')
  run(2)
  fs.writeFileSync(lock, 'locked')
  const other = join(worker, 'frontend/bun.lock')
  fs.writeFileSync(other, 'mixed')
  run(2)
  fs.unlinkSync(other)
  fs.unlinkSync(lock)
  run(2)
  assert.ok(!fs.existsSync(log))
})

test('standalone Vega uses the same opt-in and linked worktree checks', t => {
  const { run, log, worker } = fixture(t)
  const standalone = { agent_type: undefined }
  const env = { AI_REACT_SESSION: '1', CLAUDE_PROJECT_DIR: worker }
  run(0, standalone, { ...env, AI_PREPARE_REACT_WORKTREE: '' })
  run(0, { ...standalone, agent_id: 'unrelated' }, env)
  run(0, { agent_type: 'go-implementer' }, env)
  assert.ok(!fs.existsSync(log))
  run(0, standalone, env)
  assert.ok(fs.existsSync(log))
})
