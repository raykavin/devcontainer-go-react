#!/bin/sh
# Claude blocks a PreToolUse call only on exit 2. Fail closed even if Node
# is unavailable or the helper cannot start.
node "${0%/*}/limit-delegation.cjs" || {
  echo "Blocked by .claude/hooks/limit-delegation.sh: could not authorize this delegation. Report it to the coordinator." >&2
  exit 2
}
