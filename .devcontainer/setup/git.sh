#!/bin/sh
# Git repository, identity and origin remote (runs inside the container), from
# GIT_CONFIG_DEV_USERNAME, GIT_CONFIG_DEV_EMAIL, GIT_REPO_ADDRESS and
# GIT_INIT_DEFAULT_BRANCH in .devcontainer/.env.local (make init-git).
# Switches to a local develop branch when one exists.
#
# Run by `make setup`; safe to re-run:  make setup-git
set -e

log()  { echo "> $*"; }
info() { echo "  $*"; }

cd "$(dirname "$0")/../.."
WORKSPACE="$(pwd)"

log "Configuring Git"
if [ ! -d ".git" ]; then
  info "Initializing repository (branch: $GIT_INIT_DEFAULT_BRANCH)"
  git init --initial-branch="$GIT_INIT_DEFAULT_BRANCH"
else
  info "Repository already exists, skipping init"
fi

# --add appends a duplicate on every run; add the entry only once
if ! git config --global --get-all safe.directory | grep -Fxq "$WORKSPACE"; then
  git config --global --add safe.directory "$WORKSPACE"
fi
git config --global user.name  "$GIT_CONFIG_DEV_USERNAME"
git config --global user.email "$GIT_CONFIG_DEV_EMAIL"

if git remote | grep -q "^origin$"; then
  CURRENT_URL="$(git remote get-url origin)"
  if [ "$CURRENT_URL" != "$GIT_REPO_ADDRESS" ]; then
    info "Updating origin URL"
    git remote set-url origin "$GIT_REPO_ADDRESS"
  else
    info "Origin already configured correctly"
  fi
else
  info "Adding origin remote"
  git remote add origin "$GIT_REPO_ADDRESS"
fi

if git show-ref --verify --quiet "refs/heads/$GIT_INIT_DEFAULT_BRANCH"; then
  git branch --set-upstream-to="origin/$GIT_INIT_DEFAULT_BRANCH" "$GIT_INIT_DEFAULT_BRANCH" 2>/dev/null || true
fi

log "Checking out develop branch"
if git show-ref --verify --quiet "refs/heads/develop"; then
  if git rev-parse --abbrev-ref HEAD | grep -q "^develop$"; then
    info "Already on develop branch"
  else
    info "Switching to develop branch"
    git checkout develop
  fi
fi
