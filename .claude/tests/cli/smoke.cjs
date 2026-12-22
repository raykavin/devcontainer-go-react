// Optional black-box tests. Real CLI and Git, synthetic responses on loopback.
// Only copy the project definitions into a temporary repo. Never use the
// developer's Claude home, credentials, MCP servers or application files.
const { test } = require('node:test')
const assert = require('node:assert/strict')
const { execFile, execFileSync } = require('node:child_process')
const { createServer } = require('node:http')
const { tmpdir } = require('node:os')
const { join, resolve } = require('node:path')
const fs = require('node:fs')
const run = require('node:util').promisify(execFile)
const src = resolve(__dirname, '..', '..')
const react = fs.existsSync(join(src, 'agents/react-implementer.md'))
const tasks = [
  { id: 'a', role: 'go', task: 'First fixture', paths: [react ? 'backend/internal/one.go' : 'internal/one.go'] },
  { id: 'b', role: react ? 'react' : 'go', task: 'Second fixture', paths: [react ? 'frontend/src/Two.tsx' : 'internal/two.go'] },
]

// Emit one Messages API content block. The fixture chooses every action,
// so this exercises tool dispatch and isolation, not model decision quality.
function respond(res, model, block) {
  res.writeHead(200, { 'Content-Type': 'text/event-stream', Connection: 'close' })
  const send = (type, data = {}) => res.write('event: ' + type + '\ndata: ' + JSON.stringify({ type, ...data }) + '\n\n')
  const tool = block.type === 'tool_use'
  send('message_start', { message: { id: 'msg_fixture', type: 'message', role: 'assistant', model,
    content: [], stop_reason: null, stop_sequence: null, usage: { input_tokens: 10, output_tokens: 1 } } })
  send('content_block_start', { index: 0, content_block: tool ? { ...block, input: {} } : { type: 'text', text: '' } })
  send('content_block_delta', { index: 0, delta: tool
    ? { type: 'input_json_delta', partial_json: JSON.stringify(block.input) }
    : { type: 'text_delta', text: block.text } })
  send('content_block_stop', { index: 0 })
  send('message_delta', { delta: { stop_reason: tool ? 'tool_use' : 'end_turn', stop_sequence: null }, usage: { output_tokens: 10 } })
  send('message_stop')
  res.end()
}

for (const mode of ['workers', 'pipeline', 'compare', 'review', 'mesh', 'hierarchical', 'sessions']) {
  test('Claude CLI with simulated provider: ' + mode, async t => {
    const home = fs.mkdtempSync(join(tmpdir(), 'orchestration-'))
    const cwd = join(home, 'project')
    t.after(() => fs.rmSync(home, { recursive: true, force: true }))
    const env = { HOME: home, TMPDIR: home, PATH: process.env.PATH }
    const git = (...args) => execFileSync('git', args, { cwd, env, encoding: 'utf8' }).trim()
    for (const item of ['agents', 'workflows', 'skills/orchestrate', 'settings.json', 'hooks']) {
      fs.cpSync(join(src, item), join(cwd, '.claude', item), { recursive: true })
    }
    fs.copyFileSync(join(src, '../.gitignore'), join(cwd, '.gitignore'))
    if (mode === 'sessions') {
      for (const file of ['Makefile', 'scripts/sh/ai-session.sh'])
        fs.cpSync(join(src, '..', file), join(cwd, file))
    }
    git('init', '-q', '-b', 'main')
    git('add', '.')
    const commit = () => git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid',
      'commit', '--allow-empty', '-qm', 'fixture')
    commit()
    git('switch', '-qc', 'fixture')
    commit()
    const base = git('rev-parse', 'HEAD')
    const args = { mode, base, tasks, scope: 'fixture', approved: true, security: true, ui: react,
      hypotheses: ['race', 'stale config'] }
    const sent = new Set()
    let nativeReviews = 0
    let peerReceived = false, childCalled = false, writerRefused = false, writerStarted = false
    function choose(request) {
      const messages = JSON.stringify(request.messages)
      const tools = request.tools.map(t => t.name)
      // Only the main session's conversation contains the CLI prompt.
      const main = messages.includes('fixture-request')
      const call = (id, name, input) => {
        sent.add(id)
        return { type: 'tool_use', id: 'toolu_' + id, name, input }
      }
      if (mode === 'sessions') {
        if (messages.includes('four-terminal-request') && !sent.has('nash'))
          return call('nash', 'Agent', { subagent_type: 'code-reviewer',
            prompt: 'fixture-native-review', description: 'Review integrated diff' })
        if (messages.includes('fixture-native-review') && !messages.includes('four-terminal-request') &&
            !tools.includes('Write') && !tools.includes('Edit')) {
          nativeReviews++
          return { type: 'text', text: 'Fixture review complete.' }
        }
      }
      if (main && !sent.has('start')) {
        if (mode === 'hierarchical' || mode === 'mesh') {
          return call('start', 'Agent', { subagent_type: mode === 'mesh' ? 'peer-analyst' : 'domain-lead',
            prompt: 'fixture-receiver', description: 'Inspect fixture', run_in_background: mode === 'mesh' })
        }
        return call('start', 'Workflow', { name: 'orchestrated-run', args })
      }
      if ((mode === 'workers' || mode === 'sessions') && !tools.includes('Workflow') && tools.includes('Write')) {
        const task = tasks.find(t => messages.includes(t.paths[0]))
        if (task && !sent.has(task.id)) return call(task.id, 'Write', {
          file_path: task.paths[0], content: task.role === 'go' ? 'package internal\n' : 'export const marker = true\n',
        })
      }
      if (mode === 'hierarchical') {
        const lead = !main && messages.includes('fixture-receiver') && tools.includes('Agent')
        // The lead first asks for a writer, which the delegation hook must refuse.
        if (lead && !sent.has('writer'))
          return call('writer', 'Agent', { subagent_type: react ? 'react-implementer' : 'go-implementer',
            prompt: 'fixture-writer', description: 'Attempt a writer child' })
        if (lead) {
          const refusal = request.messages.flatMap(m => Array.isArray(m.content) ? m.content : [])
            .find(c => c.type === 'tool_result' && c.tool_use_id === 'toolu_writer')
          if (refusal?.is_error && JSON.stringify(refusal.content).includes('limit-delegation.sh')) writerRefused = true
        }
        if (lead && !sent.has('leaf'))
          return call('leaf', 'Agent', { subagent_type: 'evidence-analyst', prompt: 'fixture-leaf',
            description: 'Inspect source references', run_in_background: false })
        if (messages.includes('fixture-writer') && tools.includes('Write')) writerStarted = true
        if (messages.includes('fixture-leaf') && tools.includes('Read') && !tools.includes('Agent')) childCalled = true
      }
      if (mode === 'mesh') {
        // Peers are addressed by the agent ID returned at launch; the Agent tool takes no name.
        const receiver = messages.match(/agentId: ([\w-]+)/)?.[1]
        if (main && receiver && !sent.has('right'))
          return call('right', 'Agent', { subagent_type: 'peer-analyst',
            prompt: 'fixture-sender to ' + receiver, description: 'Send peer evidence' })
        const target = messages.match(/fixture-sender to ([\w-]+)/)?.[1]
        if (!main && target && tools.includes('SendMessage') && !sent.has('peer'))
          return call('peer', 'SendMessage', { to: target, message: 'fixture-evidence', summary: 'Send bounded peer evidence' })
        if (!main && messages.includes('fixture-receiver') && messages.includes('fixture-evidence'))
          peerReceived = true
      }
      const taskId = messages.match(/Handoff ID: ([\w-]+)\./)?.[1]
      if (!taskId) return { type: 'text', text: 'Synthetic response.' }
      // Quoted permissions exercise the runtime notice parser on affected CLIs.
      const evidence = mode === 'review'
        ? ['Checked .claude/settings.json:1 "permissions": {"allow": ["Bash(go test *)"], "deny": ["Read(./.env)"]}.']
        : ['Synthetic evidence from .claude/settings.json:1']
      const data = { taskId, status: 'done', evidence, risks: [] }
      if (mode === 'workers' || mode === 'sessions') {
        const task = tasks.find(t => t.id === taskId)
        const worktree = git('worktree', 'list', '--porcelain').split('\n')
          .filter(line => line.startsWith('worktree ')).map(line => line.slice(9))
          .find(dir => fs.existsSync(join(dir, task.paths[0])))
        if (!worktree) return { type: 'text', text: JSON.stringify({ taskId, status: 'failed', reason: 'No write' }) }
        Object.assign(data, {
          worktree, baseline: git('-C', worktree, 'rev-parse', 'HEAD'), changedFiles: task.paths,
          checks: [{ command: 'test -f ' + task.paths[0], status: 'passed', detail: 'Fixture saw worker file.' }],
        })
      }
      return { type: 'text', text: JSON.stringify(data) }
    }
    const server = createServer(async (req, res) => {
      if (!req.url.startsWith('/v1/messages')) return res.writeHead(404).end()
      let body = ''
      for await (const chunk of req) body += chunk
      const request = JSON.parse(body)
      respond(res, request.model, choose(request))
    })
    await new Promise((ok, fail) => server.once('error', fail).listen(0, '127.0.0.1', ok))
    t.after(() => server.close())
    const provider = { ...env, CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC: '1',
      ANTHROPIC_API_KEY: 'synthetic-test-only', ANTHROPIC_BASE_URL: 'http://127.0.0.1:' + server.address().port }
    if (mode === 'sessions') {
      // Run the real Make targets non-interactively. Relay reports as text to
      // exercise the fallback without discovering or contacting live sessions.
      fs.writeFileSync(join(home, 'claude'), `#!/bin/sh
export PATH="$ORIGINAL_PATH"
exec claude -p "$REQUEST" --verbose --output-format stream-json --strict-mcp-config --max-turns 4 --allowedTools Write Agent "$@" </dev/null
`, { mode: 0o755 })
      async function launch(profile, prompt) {
        const { stdout } = await run('make', ['-s', 'ai-' + profile], {
          cwd, timeout: 45000, env: { ...provider, REQUEST: prompt,
            PATH: home + ':' + env.PATH, ORIGINAL_PATH: env.PATH },
        })
        const events = stdout.trim().split('\n').map(line => JSON.parse(line))
        const { tools, cwd: tree } = events.find(e => e.subtype === 'init')
        const result = events.find(e => e.type === 'result' && e.subtype === 'success')
        assert.ok(result)
        const writer = profile === 'sirius' || profile === 'vega'
        if (profile !== 'polaris') {
          assert.ok(!tools.includes('Agent') && !tools.includes('Task') && !tools.includes('Workflow'))
          assert.equal(tools.includes('Write'), writer)
          assert.equal(tools.includes('Edit'), writer)
        }
        if (!writer) assert.equal(tree, cwd)
        return { tree, report: result.result }
      }
      const writers = await Promise.all(tasks.map((task, i) =>
        launch(i ? 'vega' : 'sirius', 'Handoff ID: ' + task.id + '. Write ' + task.paths[0])))
      assert.notEqual(writers[0].tree, writers[1].tree)
      for (const [i, { tree, report }] of writers.entries()) {
        assert.notEqual(tree, cwd)
        assert.equal(git('-C', tree, 'rev-parse', 'HEAD'), base)
        const handoff = JSON.parse(report)
        assert.equal(handoff.worktree, tree)
        assert.equal(handoff.taskId, tasks[i].id)
        assert.equal(handoff.status, 'done')
        assert.equal(handoff.baseline, base)
        assert.ok(!fs.existsSync(join(tree, tasks[1 - i].paths[0])))
        assert.ok(fs.existsSync(join(tree, tasks[i].paths[0])))
      }
      const relay = writers.map(w => w.report).join('\n')
      await launch('polaris', 'Check these reports. ' + relay)
      await Promise.all([
        launch('rigel', 'Verify acceptance criteria. ' + relay),
        launch('nash', 'Review the integrated diff. ' + relay),
      ])
      assert.equal(nativeReviews, 0)
      await launch('polaris', 'four-terminal-request ' + relay)
      assert.equal(nativeReviews, 1)
      assert.equal(git('status', '--porcelain'), '')
      return
    }
    const { stdout } = await run('claude', ['-p', 'fixture-request', '--model', 'sonnet',
      // Keep workflow output available until the assertions read it. HOME is disposable.
      '--verbose', '--output-format', 'stream-json', '--strict-mcp-config',
      '--allowedTools', 'Workflow(orchestrated-run)', 'Agent', 'SendMessage',
      ...(mode === 'workers' ? ['Write'] : []), '--max-turns', '7'],
    { cwd, timeout: 45000, env: provider })
    const events = stdout.trim().split('\n').map(line => JSON.parse(line))
    assert.ok(events.some(e => e.type === 'result' && e.subtype === 'success'))
    if (mode === 'mesh') return assert.ok(peerReceived, 'peer did not receive evidence from the other peer')
    if (mode === 'hierarchical') {
      assert.ok(writerRefused, 'delegation hook did not refuse the writer child')
      assert.ok(!writerStarted, 'lead started a writer child')
      return assert.ok(childCalled, 'lead did not start a read-only child')
    }
    const end = events.find(e => e.subtype === 'task_notification' && e.status === 'completed')
    assert.ok(end, 'workflow did not complete')
    const { result, agentCount } = JSON.parse(fs.readFileSync(end.output_file, 'utf8'))
    assert.equal(result.status, 'results-received')
    assert.equal(result.validated, false)
    assert.equal(agentCount, { workers: 2, pipeline: 2, compare: 3, review: react ? 4 : 3 }[mode])
    if (mode === 'review' && !result.results.some(r => r.report?.startsWith('[harness:')))
      t.diagnostic('This CLI added no notice to the reports; the notice path was not exercised.')
    if (mode !== 'workers') return
    const trees = git('worktree', 'list', '--porcelain').split('\n')
      .filter(line => line.startsWith('worktree ')).slice(1).map(line => line.slice(9))
    assert.equal(trees.length, 2)
    for (const row of result.results) {
      assert.ok(trees.includes(row.data.worktree))
      assert.equal(row.data.baseline, base)
      assert.ok(fs.existsSync(join(row.data.worktree, row.data.changedFiles[0])))
    }
    assert.equal(git('status', '--porcelain'), '')
    for (const dir of trees) {
      assert.equal(git('-C', dir, 'rev-parse', 'HEAD'), base)
      assert.equal(tasks.filter(t => fs.existsSync(join(dir, t.paths[0]))).length, 1)
    }
    for (const task of tasks) assert.ok(trees.some(dir => fs.existsSync(join(dir, task.paths[0]))))
  })
}
