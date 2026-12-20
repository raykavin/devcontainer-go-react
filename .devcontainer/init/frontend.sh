#!/bin/sh
# Frontend runtime: Node.js with pnpm or npm, or Bun. Refuses a package
# manager whose lockfile does not match the one in frontend/, so a stale
# selection never migrates the lockfile.
#
# Writes .devcontainer/docker-compose.yml: the NODE_VERSION and PKG_MANAGER
# build args (the dev image exports PKG_MANAGER; the Makefile reads it here
# on the host).
#
# Usage: make init-frontend
. "$(dirname "$0")/lib.sh"

section "Frontend"
CURRENT_MANAGER=$(compose_get PKG_MANAGER)
case "$CURRENT_MANAGER" in
  bun) CURRENT_RUNTIME=bun ;;
  npm|pnpm) CURRENT_RUNTIME=node ;;
  *) echo "Expected PKG_MANAGER (pnpm, npm or bun) in $COMPOSE_FILE." >&2; exit 1 ;;
esac
FRONTEND_RUNTIME=$(ask_choice "Frontend runtime" "node bun" "$CURRENT_RUNTIME")
if [ "$FRONTEND_RUNTIME" = bun ]; then
  PKG_MANAGER=bun
  NODE_VERSION=24
  echo "  Bun runs frontend scripts. Node.js 24 stays available for optional tools."
else
  NODE_VERSION=$(ask_choice "Node.js version" "24 22 20" "$(compose_get NODE_VERSION)")
  [ "$CURRENT_MANAGER" != bun ] || CURRENT_MANAGER=pnpm
  PKG_MANAGER=$(ask_choice "Package manager" "pnpm npm" "$CURRENT_MANAGER")
fi
PKG_MANAGER="$PKG_MANAGER" sh .devcontainer/setup-frontend.sh --check

log "Updating $COMPOSE_FILE"
compose_set NODE_VERSION "$NODE_VERSION"
compose_set PKG_MANAGER  "$PKG_MANAGER"
