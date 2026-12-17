const { test } = require('node:test')
const assert = require('node:assert/strict')
const { execFileSync, spawnSync } = require('node:child_process')
const { mkdtempSync, mkdirSync, writeFileSync, rmSync, symlinkSync } = require('node:fs')
const { join, dirname } = require('node:path')
const { tmpdir } = require('node:os')

test('edited-file hook checks the active registered tree and skips unrelated paths', t => {
  const root = mkdtempSync(join(tmpdir(), 'edited file-'))
  t.after(() => rmSync(root, { recursive: true, force: true }))
  const repo = join(root, 'main')
  const worker = join(repo, '.claude/worktrees/worker')
  const hook = join(__dirname, '../hooks/check-edited-file.sh')
  const git = (...args) => execFileSync('git', args, { cwd: repo, env: { HOME: root, PATH: process.env.PATH }, stdio: 'pipe' })
  mkdirSync(repo)
  git('init', '-q')
  git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', 'commit', '--allow-empty', '-qm', 'base')
  git('worktree', 'add', '-q', '--detach', worker, 'HEAD')

  function fixture(file, content = '', mode = 0o644) {
    mkdirSync(dirname(file), { recursive: true })
    writeFileSync(file, content, { mode })
  }
  const go = 'backend/internal/example.go'
  const ts = 'frontend/src/Example.tsx'
  fixture(join(root, 'bin/gofmt'), '#!/bin/sh\necho "$3"\n', 0o755)
  for (const dir of [repo, worker, root]) {
    fixture(join(dir, go))
    fixture(join(dir, ts))
    fixture(join(dir, 'frontend/node_modules/.bin/eslint'), '#!/bin/sh\npwd\nexit 1\n', 0o755)
  }
  function check(cwd, file, expected) {
    const result = spawnSync('sh', [hook], {
      cwd: repo, encoding: 'utf8',
      env: { HOME: root, CLAUDE_PROJECT_DIR: repo, PATH: join(root, 'bin') + ':' + process.env.PATH },
      input: JSON.stringify({ cwd, tool_input: { file_path: file } }),
    })
    assert.equal(result.status, expected, result.stderr + ' (' + file + ')')
    return result.stderr
  }
  assert.match(check(repo, join(repo, go), 2), /not gofmt-formatted/)
  assert.match(check(worker, join(worker, go), 2), /not gofmt-formatted/)
  assert.ok(check(worker, ts, 2).includes(join(worker, 'frontend')))
  assert.ok(check(repo, join(worker, ts), 2).includes(join(worker, 'frontend')))
  assert.ok(check(repo, ts, 2).includes(join(repo, 'frontend')))
  check(root, ts, 0)
  check(repo, join(root, go), 0)
  check(repo, '../' + ts, 0)
  symlinkSync(join(root, ts), join(worker, 'frontend/src/link.tsx'))
  check(worker, 'frontend/src/link.tsx', 0)
  check(worker, 'frontend/src/missing.tsx', 0)
})
