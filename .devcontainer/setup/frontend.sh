#!/bin/sh
# Frontend dependencies with the PKG_MANAGER selected by make init-frontend.
# Installs inside the container (make setup-frontend, part of make setup).
# The --check and --check-build modes run on the host and only inspect lockfiles.
set -eu

case "${PKG_MANAGER:-}" in
  pnpm) lock=pnpm-lock.yaml ;;
  npm)  lock=package-lock.json ;;
  bun)  lock=bun.lock ;;
  *) echo "Set PKG_MANAGER to pnpm, npm or bun in docker-compose.yml." >&2; exit 1 ;;
esac

cd "$(dirname "$0")/../../frontend"
for file in pnpm-lock.yaml package-lock.json bun.lock bun.lockb yarn.lock npm-shrinkwrap.json; do
  if [ -f "$file" ] && [ "$file" != "$lock" ]; then
    echo "Found frontend/$file but $PKG_MANAGER expects $lock. Select the matching manager or migrate the lockfile first." >&2
    exit 1
  fi
done
case "${1:-}" in
  --check) exit 0 ;;
  --check-build)
    if [ ! -f "$lock" ]; then
      echo "Missing frontend/$lock. Run $PKG_MANAGER install in frontend/ before building the image." >&2
      exit 1
    fi
    exit 0 ;;
  "") ;;
  *) echo "Usage: sh $0 [--check|--check-build]" >&2; exit 1 ;;
esac

log() { echo "> $*"; }
info() { echo "  $*"; }
log "Setting up frontend (React, package manager: $PKG_MANAGER)"
if [ ! -f package.json ]; then
  info "No package.json found in frontend/, skipping frontend setup"
  exit 0
fi

if [ "$PKG_MANAGER" = "pnpm" ]; then
  if ! command -v pnpm > /dev/null 2>&1; then
    info "Enabling pnpm via corepack"
    sudo corepack enable
    corepack prepare pnpm@latest --activate
  fi
  # Without an explicit store-dir pnpm creates the store on the project's
  # filesystem (/workspaces/.pnpm-store) instead of the pnpm_store volume
  pnpm config set store-dir /home/vscode/.local/share/pnpm/store --global
fi

log "Installing frontend dependencies"
"$PKG_MANAGER" install

log "Verifying frontend tools"
"$PKG_MANAGER" --version
if [ "$PKG_MANAGER" = bun ]; then
  bun run tsc --version
else
  node --version
  ./node_modules/.bin/tsc --version
fi

log "Running initial frontend lint"
"$PKG_MANAGER" run lint || info "Initial lint failed. Run make front-lint for details."
