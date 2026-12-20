#!/bin/sh
# Creates .devcontainer/.env.local, the personal settings loaded into the
# container (gitignored), from the versioned .devcontainer/.env.example.
# An existing file is never touched.
#
# Usage: make init-env
. "$(dirname "$0")/lib.sh"

if [ -f "$ENV_FILE" ]; then
  info "$ENV_FILE already exists, keeping it"
else
  cp "$ENV_EXAMPLE" "$ENV_FILE"
  log "Created $ENV_FILE from $ENV_EXAMPLE (gitignored)"
fi
