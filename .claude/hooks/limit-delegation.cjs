// PreToolUse for Agent and its legacy Task alias. Read actual JSON fields
// only. In particular, never infer the caller from text inside a prompt.
const fs = require('node:fs')
const { createHash } = require('node:crypto')
const { tmpdir } = require('node:os')
const { join } = require('node:path')

function refuse(reason) {
  console.error(reason)
  process.exit(2)
}

function authorize(event) {
  const { agent_type, agent_id, session_id, tool_input } = event
  if (agent_id && !agent_type) refuse('Missing subagent type.')
  if (agent_type !== 'domain-lead') return
  if (!['Explore', 'evidence-analyst'].includes(tool_input?.subagent_type))
    refuse('A domain-lead may start only Explore or evidence-analyst.')
  if (tool_input.run_in_background !== undefined && tool_input.run_in_background !== false)
    refuse('A domain-lead may only delegate in the foreground.')
  if (![session_id, agent_id].every(id => typeof id === 'string' && id.trim()))
    refuse('A domain-lead requires session_id and agent_id.')

  // Two atomic reservations, shared across processes and resumed calls.
  // Never include prompts, raw identifiers or a caller-supplied path on disk.
  const key = createHash('sha256').update(JSON.stringify([session_id, agent_id])).digest('hex')
  for (const slot of [1, 2]) {
    try {
      fs.mkdirSync(join(tmpdir(), 'claude-domain-lead-' + key + '-' + slot), { mode: 0o700 })
      return
    } catch (error) {
      if (error.code !== 'EEXIST') throw error
    }
  }
  refuse('A domain-lead has already used both child calls in this session.')
}

try {
  authorize(JSON.parse(fs.readFileSync(0, 'utf8')))
} catch {
  refuse('Cannot parse hook input or reserve a delegation slot.')
}
