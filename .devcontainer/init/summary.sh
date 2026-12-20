#!/bin/sh
# Prints the current configuration, read from the files the init steps write,
# and the steps that remain manual. Changes nothing.
#
# Usage: make init-summary
. "$(dirname "$0")/lib.sh"

AI_CLAUDE="$(json_get AI_INSTALL_CLAUDE)"
AI_ECC="$(json_get AI_INSTALL_ECC)"
AI_ADDONS="$(json_get AI_ADDONS)"
[ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ] || AI_ADDONS=""
if [ "$(compose_get PKG_MANAGER)" = bun ]; then
  FRONTEND="Bun (Node.js $(compose_get NODE_VERSION) for tooling)"
else
  FRONTEND="Node.js $(compose_get NODE_VERSION) ($(compose_get PKG_MANAGER))"
fi

echo ""
log "Configuration:"
echo "    Ruflo:        $(cat "$RUFLO_PROFILE")"
if [ -f "$ENV_FILE" ]; then
  echo "    Project:      $(env_get PROJECT_NAME)"
  echo "    Go:           $(compose_get GO_VERSION)"
  echo "    Frontend:     $FRONTEND"
  echo "    Timezone:     $(env_get TZ)"
  echo "    Git:          $(env_get GIT_CONFIG_DEV_USERNAME) <$(env_get GIT_CONFIG_DEV_EMAIL)> -> $(env_get GIT_REPO_ADDRESS) ($(env_get GIT_INIT_DEFAULT_BRANCH))"
else
  echo "    Project:      $ENV_FILE is missing (make init-env)"
  echo "    Go:           $(compose_get GO_VERSION)"
  echo "    Frontend:     $FRONTEND"
fi
echo "    Claude Code:  $(to_yes_no "$AI_CLAUDE") (VS Code extension + CLI)"
echo "    ECC:          $(to_yes_no "$AI_ECC")"
echo "    Add-ons:      ${AI_ADDONS:-none}"
echo ""
echo "Still up to you:"
echo "  - Tokens (Go private proxy, MCP servers) go in $ENV_FILE, never in versioned files."
if [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; then
  echo "  - After the container builds, sign in once: run 'claude' or open the Claude Code panel."
  echo "  - If the AI step fails during the build, run 'make ai-setup' in the container."
fi
echo "  - Changed answers on an existing container? Run 'Dev Containers: Rebuild Container'."
echo ""
