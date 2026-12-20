#!/bin/sh
# Project identity and toolchain: project name, Go version and timezone.
#
# Writes:
#   .devcontainer/.env.local          PROJECT_NAME, TZ
#   .devcontainer/devcontainer.json   container display name
#   .devcontainer/docker-compose.yml  workspace container_name and the
#                                     GO_VERSION and TZ build args
#
# Usage: make init-project   (needs .env.local: make init-env)
. "$(dirname "$0")/lib.sh"
require_env_file

section "Project"
CUR_TZ="$(env_get TZ)"
[ -n "$CUR_TZ" ] || CUR_TZ="$(compose_get TZ)"

PROJECT_NAME=$(ask_match "Project name" "$(env_get PROJECT_NAME)" \
  '^[A-Za-z0-9][A-Za-z0-9_.-]*$' "letters, digits, '.', '_' or '-'")
GO_VERSION=$(ask_choice "Go version" "1.27 1.26" "$(compose_get GO_VERSION)")
TIMEZONE=$(ask_match "Timezone" "$CUR_TZ" '^[A-Za-z0-9_+/-]+$' "e.g. America/Sao_Paulo")

log "Updating $ENV_FILE"
env_set PROJECT_NAME "$PROJECT_NAME"
env_set TZ           "$TIMEZONE"

log "Updating $DEVCONTAINER_JSON"
sed_inplace "$DEVCONTAINER_JSON" -e "s|\"name\": \"[^\"]*\"|\"name\": \"$PROJECT_NAME DevContainer (Go + React)\"|"

log "Updating $COMPOSE_FILE"
# container_name is rewritten only inside the workspace service block (from
# "  workspace:" up to the next 2-space key); postgres keeps its own name
sed_inplace "$COMPOSE_FILE" \
  -e "/^  workspace:/,/^  [^ ]/s|container_name: .*|container_name: dev_$PROJECT_NAME|"
compose_set GO_VERSION "$GO_VERSION"
compose_set TZ         "$TIMEZONE"
