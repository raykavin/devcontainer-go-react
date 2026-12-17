#!/bin/sh
# ============================================================================
# PreToolUse hook for the Agent tool (registered in .claude/settings.json).
#
# A subagent's `tools:` list cannot restrict which agent types it starts
# (Agent(type) is not enforced for subagents), so this hook does it. Claude
# Code adds agent_type to the hook input only for calls made inside a
# subagent; calls from the main session always pass. A domain-lead may start
# only the read-only Explore and evidence-analyst agents. Exit code 2 blocks
# the call and sends stderr back to the lead.
# ============================================================================

input="$(cat)"

caller=""
child=""
if command -v jq > /dev/null 2>&1; then
  caller="$(printf '%s' "$input" | jq -r '.agent_type // empty' 2>/dev/null)"
  child="$(printf '%s' "$input" | jq -r '.tool_input.subagent_type // empty' 2>/dev/null)"
else
  child="$(printf '%s' "$input" | sed -n 's/.*"subagent_type"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
fi

# Also match the raw payload, with any spacing, so a lead stays restricted
# without jq or if jq fails. Quotes inside string values are escaped, so a
# prompt cannot forge this key. If a future CLI stopped sending agent_type,
# the hierarchical case of .claude/tests/cli/smoke.cjs would fail.
if printf '%s' "$input" | grep -Eq '"agent_type"[[:space:]]*:[[:space:]]*"domain-lead"'; then
  caller=domain-lead
fi

if [ "$caller" = domain-lead ]; then
  case "$child" in
    Explore | evidence-analyst) exit 0 ;;
  esac
  echo "Blocked by .claude/hooks/limit-delegation.sh: a domain-lead may start only Explore or evidence-analyst, not '${child:-the default agent}'." >&2
  echo "Report the blocked step to the coordinator instead of working around it." >&2
  exit 2
fi

exit 0
