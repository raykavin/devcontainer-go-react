#!/bin/sh
# Backend Go module and development tools (runs inside the container):
# backend/go.mod (go mod init $PROJECT_NAME when absent, then go mod tidy),
# GOPRIVATE, and gopls, goimports, dlv, staticcheck and golangci-lint v2 in
# /go/bin.
#
# Run by `make setup`; safe to re-run:  make setup-go
# A tool already in /go/bin, built from the same package with a Go release at
# least as new as the image's, is kept. To update one, run
# `GOTOOLCHAIN=auto go install <package>@latest`.
set -e

log()  { echo "> $*"; }
info() { echo "  $*"; }

cd "$(dirname "$0")/../../backend"

# /go/bin and /go/pkg are named volumes and are owned by root on first creation
if [ ! -w /go/bin ] || [ ! -w /go/pkg ]; then
  log "Adjusting Go directory permissions"
  sudo chmod -R 777 /go/bin /go/pkg
fi

export PATH="$PATH:/go/bin"

log "Setting up backend (Go)"
if [ ! -f go.mod ]; then
  info "Creating module: $PROJECT_NAME"
  go mod init "$PROJECT_NAME"
else
  info "go.mod already exists, skipping"
fi

go mod tidy

if [ -n "$GOPRIVATE" ]; then
  log "Setting private Go repositories"
  go env -w GOPRIVATE="$GOPRIVATE"
fi

GO_CURRENT="$(go env GOVERSION | sed 's/^go//')"

# at_least VERSION MINIMUM -> true when VERSION >= MINIMUM (dotted numbers)
at_least() {
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" = "$2" ]
}

# install_tool PACKAGE -> go install PACKAGE@latest unless /go/bin already has
# a binary built from PACKAGE with a Go release >= the image's. An older build
# can reject modules that need the newer release.
install_tool() {
  bin="/go/bin/${1##*/}"
  if [ -x "$bin" ]; then
    built="$(go version "$bin" 2>/dev/null | sed -n 's/.*: go\([0-9.]*\).*/\1/p')"
    path="$(go version -m "$bin" 2>/dev/null | awk '$1 == "path" { print $2; exit }')"
    if [ "$path" = "$1" ] && [ -n "$built" ] && at_least "$built" "$GO_CURRENT"; then
      info "${1##*/} already installed (go$built), skipping"
      return 0
    fi
  fi
  # A tool's latest release may require a newer Go than the image ships.
  # GOTOOLCHAIN=auto lets `go install` download that toolchain (cached in the
  # go_pkg volume) only to build the tool; the project keeps using the image's
  # Go version.
  GOTOOLCHAIN=auto go install "$1@latest"
}

log "Installing Go development tools"
install_tool golang.org/x/tools/gopls
install_tool golang.org/x/tools/cmd/goimports
install_tool github.com/go-delve/delve/cmd/dlv
install_tool honnef.co/go/tools/cmd/staticcheck
# v2 module path: the v1 line (github.com/golangci/golangci-lint/cmd/...) is
# frozen at v1.64.x and reports false typecheck errors on current Go versions.
install_tool github.com/golangci/golangci-lint/v2/cmd/golangci-lint

log "Verifying installed Go tools"
gopls version
dlv version
golangci-lint version

log "Running initial backend lint"
golangci-lint run || true
