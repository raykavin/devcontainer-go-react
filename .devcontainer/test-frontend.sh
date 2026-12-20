#!/bin/sh
# Run from the repository root. No Docker, runtime or network needed.
set -eu
unset PKG_MANAGER
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.devcontainer" "$tmp/frontend" "$tmp/bin"
cp Makefile "$tmp/"
cp -R .devcontainer/init "$tmp/.devcontainer/"
cp .devcontainer/.env.example .devcontainer/devcontainer.json .devcontainer/docker-compose.yml \
   .devcontainer/ruflo.profile "$tmp/.devcontainer/"
mkdir -p "$tmp/.devcontainer/setup"
cp .devcontainer/setup/frontend.sh "$tmp/.devcontainer/setup/"
cp frontend/package.json "$tmp/frontend/"
cd "$tmp"
export PATH="$tmp/bin:$PATH"

# Record the Docker CLI arguments without building or publishing an image.
printf '%s\n' '#!/bin/sh' 'echo "$*"' > bin/docker
chmod +x bin/docker

setup() {
  # Answer the frontend step: runtime, then Node.js version and package manager.
  printf '%s\n' "$@" | make --no-print-directory init-frontend >output 2>&1 || { cat output; exit 1; }
}

check() {
  grep -Fq "PKG_MANAGER: \"$1\"" .devcontainer/docker-compose.yml
  grep -Fq "NODE_VERSION: \"$2\"" .devcontainer/docker-compose.yml
  make -n front-dev front-lint front-typecheck front-build >commands
  for script in dev lint typecheck build; do
    grep -Fq "$1 run $script" commands
  done
  case "$1" in
    pnpm) lock=pnpm-lock.yaml ;;
    npm) lock=package-lock.json ;;
    bun) lock=bun.lock ;;
  esac
  if [ ! -f "frontend/$lock" ]; then
    if make front-build-image >commands 2>&1; then exit 1; fi
    grep -Fq "Missing frontend/$lock" commands
    touch "frontend/$lock"
    make front-build-image >commands
    rm "frontend/$lock"
  else
    make front-build-image >commands
  fi
  grep -Fq -- "--build-arg PKG_MANAGER=$1 " commands
}

setup node 24 pnpm
setup '' '' ''
check pnpm 24
setup node 22 npm
check npm 22
setup '' '' ''
check npm 22
setup invalid bun
grep -Fq 'Invalid option: invalid' output
if grep -Eq 'Node.js version|Package manager' output; then exit 1; fi
check bun 24
setup ''
grep -Fq 'Frontend runtime (node/bun) [bun]' output
check bun 24

# The Bun setup must not delegate the frontend checks to Node or npx.
printf '%s\n' '#!/bin/sh' 'echo "$*" >> ../bun-calls' > bin/bun
printf '%s\n' '#!/bin/sh' 'exit 1' > bin/node
cp bin/node bin/npx
chmod +x bin/bun bin/node bin/npx
PKG_MANAGER=bun sh .devcontainer/setup/frontend.sh >output
grep -Fxq 'install' bun-calls
grep -Fxq 'run tsc --version' bun-calls
grep -Fxq 'run lint' bun-calls

setup node '' ''
check pnpm 24

# A stale selection must never cause an automatic lockfile migration.
echo original > frontend/pnpm-lock.yaml
if printf 'bun\n' | make init-frontend >output 2>&1; then exit 1; fi
grep -Fq 'frontend/pnpm-lock.yaml' output
check pnpm 24
if PKG_MANAGER=bun sh .devcontainer/setup/frontend.sh --check 2>/dev/null; then exit 1; fi
test "$(cat frontend/pnpm-lock.yaml)" = original
test ! -e frontend/bun.lock
touch frontend/bun.lock
if make front-build-image >output 2>&1; then exit 1; fi
grep -Fq 'frontend/bun.lock' output

echo 'Frontend selection checks passed'
