#!/bin/sh
# fish for the vscode user (runs inside the container): links
# .devcontainer/config.fish into ~/.config/fish/conf.d and makes fish the
# login shell.
#
# Run last by `make setup`: tools that run `su vscode -c "..."` with a POSIX
# script break once the login shell is fish. Safe to re-run:  make setup-shell
set -e

log()  { echo "> $*"; }
info() { echo "  $*"; }

cd "$(dirname "$0")/../.."

log "Linking fish configuration"
mkdir -p "$HOME/.config/fish/conf.d"
ln -sf "$(pwd)/.devcontainer/config.fish" "$HOME/.config/fish/conf.d/devcontainer.fish"

if [ "$(getent passwd vscode | cut -d: -f7)" = /usr/bin/fish ]; then
  info "fish is already the default shell for vscode"
else
  log "Setting fish as default shell for vscode user"
  sudo chsh -s /usr/bin/fish vscode || true
fi
