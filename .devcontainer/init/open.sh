#!/bin/sh
# Opens VS Code directly inside the dev container, so the build starts
# without the "Reopen in Container" click. With --ask (used by make init) it
# asks first.
#
# Usage: make init-open   (needs .env.local: the container does not start without it)
. "$(dirname "$0")/lib.sh"
require_env_file

if [ "${1:-}" = --ask ]; then
  OPEN_NOW=$(ask_choice "Open VS Code in the dev container now?" "y n" "y")
  if [ "$OPEN_NOW" != "y" ]; then
    echo "Open the folder in VS Code and choose 'Reopen in Container'."
    echo "If the container was already built, run 'Dev Containers: Rebuild Container'."
    exit 0
  fi
fi

if ! command -v code > /dev/null 2>&1; then
  echo "'code' CLI not found. Open the folder manually and choose 'Reopen in Container'."
  exit 0
fi

# Encode the absolute folder path as lowercase hex, as required by the
# vscode-remote://dev-container+<hex> URI scheme
HEX=$(printf '%s' "$(pwd)" | od -A n -t x1 | tr -d ' \n')
log "Opening VS Code directly in the dev container (build starts automatically)"
exec code --folder-uri "vscode-remote://dev-container+${HEX}$(json_get workspaceFolder)"
