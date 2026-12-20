#!/bin/sh
# Git identity, origin remote and initial branch used inside the container
# (make setup-git applies them on the first start).
#
# Writes .devcontainer/.env.local: GIT_CONFIG_DEV_USERNAME,
# GIT_CONFIG_DEV_EMAIL, GIT_REPO_ADDRESS and GIT_INIT_DEFAULT_BRANCH.
#
# Usage: make init-git   (needs .env.local: make init-env)
. "$(dirname "$0")/lib.sh"
require_env_file

section "Git"
GIT_USERNAME=$(ask "Git user.name"           "$(env_get GIT_CONFIG_DEV_USERNAME)")
GIT_EMAIL=$(ask    "Git user.email"          "$(env_get GIT_CONFIG_DEV_EMAIL)")
GIT_REPO=$(ask     "Git remote (origin) URL" "$(env_get GIT_REPO_ADDRESS)")
GIT_BRANCH=$(ask_match "Initial branch name" "$(env_get GIT_INIT_DEFAULT_BRANCH)" \
  '^[^[:space:],]+$' "no spaces or commas")

log "Updating $ENV_FILE"
env_set GIT_CONFIG_DEV_USERNAME "$GIT_USERNAME"
env_set GIT_CONFIG_DEV_EMAIL    "$GIT_EMAIL"
env_set GIT_REPO_ADDRESS        "$GIT_REPO"
env_set GIT_INIT_DEFAULT_BRANCH "$GIT_BRANCH"
