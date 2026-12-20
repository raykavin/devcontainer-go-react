#!/bin/sh
# Offline checks for the host init steps (make init, make init-*). Run from the
# repository root. No Docker, network, VS Code or credentials needed.
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.devcontainer" "$tmp/frontend" "$tmp/bin"
cp Makefile CLAUDE.local.example.md "$tmp/"
cp -R .devcontainer/init "$tmp/.devcontainer/"
cp .devcontainer/.env.example .devcontainer/devcontainer.json .devcontainer/docker-compose.yml \
   .devcontainer/ruflo.profile "$tmp/.devcontainer/"
mkdir -p "$tmp/.devcontainer/setup"
cp .devcontainer/setup/frontend.sh "$tmp/.devcontainer/setup/"
cp frontend/package.json "$tmp/frontend/"
cd "$tmp"
export PATH="$tmp/bin:$PATH"

# Record the VS Code CLI call instead of opening an editor.
printf '%s\n' '#!/bin/sh' "echo \"\$*\" > '$tmp/code-args'" > bin/code
chmod +x bin/code

ENV=.devcontainer/.env.local
JSON=.devcontainer/devcontainer.json
COMPOSE=.devcontainer/docker-compose.yml
PROFILE=.devcontainer/ruflo.profile
FILES="$ENV $JSON $COMPOSE $PROFILE CLAUDE.local.md"

# run TARGET ANSWER... -> make TARGET with one answer per line; must succeed
run() {
  target=$1
  shift
  printf '%s\n' "$@" | make --no-print-directory "$target" >output 2>&1 || { cat output; exit 1; }
}
# fails TARGET ANSWER... -> make TARGET must fail
fails() {
  target=$1
  shift
  if printf '%s\n' "$@" | make --no-print-directory "$target" >output 2>&1; then
    cat output
    echo "Unexpected success: make $target"
    exit 1
  fi
}
has() { grep -Fq -- "$2" "$1" || { echo "Expected '$2' in $1"; exit 1; }; }
lacks() { if grep -Fq -- "$2" "$1"; then echo "Unexpected '$2' in $1"; exit 1; fi; }
sums() {
  for f in $FILES; do
    if [ -e "$f" ]; then printf '%s %s\n' "$f" "$(cksum < "$f")"; else echo "$f missing"; fi
  done
}
# only_changed FILE... -> compares with the snapshot in "before"; only FILEs differ
only_changed() {
  sums > after
  for f in $FILES; do
    case " $* " in *" $f "*) continue ;; esac
    if [ "$(grep "^$f " before)" != "$(grep "^$f " after)" ]; then
      echo "Unexpected change in $f"
      exit 1
    fi
  done
}

# Steps that edit .env.local refuse to run without it; init-env creates it once.
fails init-open
has output 'make init-env'
run init-env
has output 'Created .devcontainer/.env.local'
echo 'KEEP=1' >> "$ENV"
run init-env
has "$ENV" 'KEEP=1'
rm "$ENV"

# Full run in the documented order: project, frontend, Git, AI, Ruflo, summary, open.
run init svc.api 1.26 Europe/Lisbon node 22 npm 'Ray K' ray@example.com git@github.com:me/svc.git \
  develop y n 'find-skills caveman' balanced n
has "$ENV" 'PROJECT_NAME=svc.api'
has "$ENV" 'TZ=Europe/Lisbon'
has "$ENV" 'GIT_CONFIG_DEV_USERNAME=Ray K'
has "$ENV" 'GIT_REPO_ADDRESS=git@github.com:me/svc.git'
has "$ENV" 'GIT_INIT_DEFAULT_BRANCH=develop'
has "$JSON" '"name": "svc.api DevContainer (Go + React)"'
has "$JSON" '"AI_INSTALL_CLAUDE": "true"'
has "$JSON" '"AI_INSTALL_ECC": "false"'
has "$JSON" '"AI_ADDONS": "caveman find-skills"'
has "$COMPOSE" 'container_name: dev_svc.api'
has "$COMPOSE" 'container_name: postgres_dev'
has "$COMPOSE" 'GO_VERSION: "1.26"'
has "$COMPOSE" 'NODE_VERSION: "22"'
has "$COMPOSE" 'PKG_MANAGER: "npm"'
has "$COMPOSE" 'TZ: "Europe/Lisbon"'
has "$PROFILE" 'balanced'
test -f CLAUDE.local.md
has output 'Project:      svc.api'
has output 'Add-ons:      caveman find-skills'
has output 'Frontend:     Node.js 22 (npm)'
test ! -e code-args
order=$(grep -n '^== ' output | cut -d' ' -f2 | tr '\n' ' ')
test "$order" = "Project Frontend Git AI Ruflo "

# Re-running with the current values as defaults changes nothing.
sums > before
run init '' '' '' '' '' '' '' '' '' '' '' '' '' '' n
sums > after
cmp -s before after || { diff before after; exit 1; }

# Each step edits only its own files.
sums > before
run init-ruflo minimal
has "$PROFILE" 'minimal'
only_changed "$PROFILE"
sums > before
# shellcheck disable=SC2016  # a literal $ that must be stored quoted
run init-git 'Ray $HOME' '' '' main
has "$ENV" "GIT_CONFIG_DEV_USERNAME='Ray \$HOME'"
only_changed "$ENV"
sums > before
run init-git '' '' '' ''
sums > after
cmp -s before after || { echo 'init-git did not keep a quoted value'; exit 1; }
sums > before
run init-project app 1.27 UTC
has "$JSON" '"name": "app DevContainer (Go + React)"'
has "$COMPOSE" 'GO_VERSION: "1.27"'
only_changed "$ENV" "$JSON" "$COMPOSE"
sums > before
run init-frontend bun
has "$COMPOSE" 'PKG_MANAGER: "bun"'
has "$COMPOSE" 'NODE_VERSION: "24"'
only_changed "$COMPOSE"
run init-frontend node 20 pnpm

# AI off comments out the extension and clears the add-ons; on restores them
# and never overwrites an existing CLAUDE.local.md.
rm CLAUDE.local.md
sums > before
run init-ai n n
has "$JSON" '// "anthropic.claude-code",'
has "$JSON" '"AI_ADDONS": ""'
test ! -e CLAUDE.local.md
only_changed "$JSON"
echo personal > CLAUDE.local.md
run init-ai y n 'workflow seo'
lacks "$JSON" '// "anthropic.claude-code",'
has "$JSON" '"AI_ADDONS": "ponytail grill-me caveman find-skills seo-audit ai-seo"'
has output 'needs Node.js 22.20+'
test "$(cat CLAUDE.local.md)" = personal
run init-frontend node 24 pnpm

# Invalid answers are asked again; missing input aborts the step unchanged.
run init-project 'bad name' good 1.99 1.26 'bad zone!' UTC
has output 'Invalid value: bad name'
has output 'Invalid option: 1.99'
has "$ENV" 'PROJECT_NAME=good'
sums > before
fails init-git 'only one answer'
has output 'No input received'
only_changed

# init-open passes the folder to VS Code as a dev-container URI.
run init-open
hex=$(printf '%s' "$tmp" | od -A n -t x1 | tr -d ' \n')
test "$(cat code-args)" = "--folder-uri vscode-remote://dev-container+$hex/workspaces"
rm code-args
run init '' '' '' '' '' '' '' '' '' '' '' '' '' '' y
test -f code-args

echo 'Init checks passed'
