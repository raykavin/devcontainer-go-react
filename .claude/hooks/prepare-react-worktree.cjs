// Opt-in PreToolUse hook for react-implementer, also usable from a linked
// checkout via make ai-prepare-react. Never install into the primary volume.
const fs = require('node:fs')
const path = require('node:path')
const { execFileSync } = require('node:child_process')

// pnpm shims must resolve relative to the final directory instead of
// exporting NODE_PATH entries into the temporary install directory.
const managers = {
  pnpm: ['pnpm-lock.yaml', 'install', '--frozen-lockfile', '--ignore-scripts', '--ignore-pnpmfile', '--config.extend-node-path=false'],
  npm: ['package-lock.json', 'ci', '--ignore-scripts', '--include=dev', '--no-audit', '--no-fund'],
  bun: ['bun.lock', 'install', '--frozen-lockfile', '--ignore-scripts'],
}
const stat = file => fs.lstatSync(file, { throwIfNoEntry: false })
function requireState(ok, message) {
  if (!ok) throw new Error(message)
}

function prepare(tree, head) {
  const frontend = path.join(tree, 'frontend')
  requireState(fs.realpathSync(frontend) === frontend, 'Refusing a redirected frontend directory.')
  const modules = path.join(frontend, 'node_modules')
  const manager = process.env.PKG_MANAGER ?? fs.readFileSync(path.join(tree, '.devcontainer/docker-compose.yml'), 'utf8')
    .match(/^\s*PKG_MANAGER: "([^"]+)"/m)?.[1]
  requireState(Object.hasOwn(managers, manager), 'Expected PKG_MANAGER pnpm, npm or bun.')
  const [lock, ...args] = managers[manager]
  const locks = ['pnpm-lock.yaml', 'package-lock.json', 'bun.lock', 'yarn.lock', 'bun.lockb', 'npm-shrinkwrap.json']
  const found = locks.filter(name => stat(path.join(frontend, name)))
  requireState(found.length === 1 && found[0] === lock, 'Expected only frontend/' + lock + ' for ' + manager + '.')

  function checkTools(dir) {
    requireState(stat(dir)?.isDirectory(), 'Expected a private node_modules directory.')
    for (const name of ['eslint', 'tsc', 'vite']) {
      const bin = path.join(dir, '.bin', name)
      requireState(fs.realpathSync(bin).startsWith(dir + path.sep), 'Tool points outside this worktree.')
      fs.accessSync(bin, fs.constants.X_OK)
    }
  }

  // Never repair, remove or overwrite an existing install. In particular,
  // npm ci must never see the developer's node_modules or project files.
  const inputs = ['package.json', lock].map(name => {
    const file = path.join(frontend, name)
    requireState(stat(file)?.isFile(), 'Expected a regular frontend/' + name + '.')
    const committed = execFileSync('git', ['show', head + ':frontend/' + name], {
      cwd: tree, stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 32 * 1024 * 1024,
    })
    requireState(committed.equals(fs.readFileSync(file)), 'Expected committed frontend/' + name + '.')
    return { name, committed }
  })
  if (stat(modules)) return checkTools(modules)
  const stage = fs.mkdtempSync(path.join(tree, '.react-install-'))
  try {
    for (const { name, committed } of inputs) fs.writeFileSync(path.join(stage, name), committed)
    try {
      execFileSync(manager, args, {
        cwd: stage, env: { ...process.env, NODE_ENV: 'development', CI: 'true' },
        stdio: 'ignore', timeout: 120000,
      })
    } catch {
      throw new Error(manager + ' install failed. Check availability, lockfile and registry access.')
    }
    const prepared = path.join(stage, 'node_modules')
    checkTools(prepared)
    requireState(!stat(modules), 'Another install appeared. Retry after it completes.')
    fs.renameSync(prepared, modules)
  } finally {
    fs.rmSync(stage, { recursive: true, force: true })
  }
}

function main() {
  const manual = process.argv[2] === '--here'
  let event
  if (!manual) {
    if (process.env.AI_PREPARE_REACT_WORKTREE !== '1') return
    event = JSON.parse(fs.readFileSync(0, 'utf8'))
    const standalone = process.env.AI_REACT_SESSION === '1' && !event.agent_id && !event.agent_type
    if (!standalone && event.agent_type !== 'react-implementer') return
  }
  // Anchor discovery in the trusted project. Never run Git in a directory
  // obtained only from tool_input or assume .claude/worktrees is a checkout.
  const root = manual ? process.cwd() : process.env.CLAUDE_PROJECT_DIR
  requireState(root, 'Missing project directory.')
  const list = execFileSync('git', ['worktree', 'list', '--porcelain', '-z'], { cwd: root, encoding: 'utf8' })
  const target = manual ? fs.realpathSync(root) : path.resolve(event.cwd || root, event.tool_input.file_path)
  for (const record of list.split('\0\0').slice(1)) {
    const [location, revision] = record.split('\0')
    if (!location.startsWith('worktree ') || !revision?.startsWith('HEAD ')) continue
    const tree = location.slice('worktree '.length)
    if (manual ? target !== tree : !target.startsWith(tree + '/frontend/src/')) continue
    prepare(tree, revision.slice(5))
    if (manual) console.log('React worktree ready.')
    return
  }
  throw new Error('Expected a linked Git worktree and a React source path.')
}

try {
  main()
} catch (error) {
  // Package manager messages can include private registry information.
  const reason = error.code || error.status ? 'Check Git, committed inputs, package manager and frontend tools.' : error.message
  console.error('React worktree preparation blocked. ' + reason)
  process.exit(2)
}
