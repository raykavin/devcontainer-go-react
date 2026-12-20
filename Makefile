PROJECT_NAME ?= my-app
# The dev image exports this. Host builds read the same choice from Compose.
PKG_MANAGER  ?= $(shell sed -n 's/^[[:space:]]*PKG_MANAGER: "\([^"]*\)".*/\1/p' .devcontainer/docker-compose.yml)
VERSION      ?= 1.0.0

# The Makefile orchestrates; the scripts do the work and can also run alone.
#   make init   on the host, before the first build: asks the configuration
#               questions and writes .devcontainer/* (.devcontainer/init/)
INIT := .devcontainer/init

.PHONY: help
help:
	@echo "Initialization (host, before opening the container):"
	@echo "  init               Run every init step below, then offer to open VS Code"
	@echo "  init-env           Create .devcontainer/.env.local from .env.example (if missing)"
	@echo "  init-project       Project name, Go version and timezone"
	@echo "  init-frontend      Frontend runtime: Node.js (pnpm or npm) or Bun"
	@echo "  init-git           Git identity, origin URL and initial branch"
	@echo "  init-ai            Claude Code, ECC and add-ons (+ CLAUDE.local.md)"
	@echo "  init-ruflo         Ruflo profile"
	@echo "  init-summary       Show the current configuration and the manual steps left"
	@echo "  init-open          Open VS Code inside the dev container"
	@echo ""
	@echo "Development (inside the dev container unless noted):"
	@echo "  back-run           Run the Go API (go run ./cmd/api in backend/)"
	@echo "  back-test          Run backend tests"
	@echo "  back-lint          Run golangci-lint on the backend"
	@echo "  back-build         Build production backend image (backend/Dockerfile; on the host)"
	@echo "  back-deploy        Push the backend image (scripts/sh/deploy.sh; on the host)"
	@echo "  back-mocks         Generate backend mocks (pass args as MOCK_ARGS)"
	@echo "  back-swagger       Generate backend Swagger docs (scripts/sh/swagger.sh)"
	@echo "  front-dev          Start the Vite dev server (frontend/)"
	@echo "  front-test         Run frontend tests (notice only until a test script exists)"
	@echo "  front-lint         Run frontend lint (ESLint)"
	@echo "  front-typecheck    Type-check the frontend (tsc -b)"
	@echo "  front-build        Build the frontend for production (dist/)"
	@echo "  front-build-image  Build production frontend image (frontend/Dockerfile; on the host)"
	@echo "  dev                Run backend and frontend together"
	@echo "  test               Run all tests (backend + frontend)"
	@echo "  lint               Run all linters (backend + frontend)"
	@echo ""
	@echo "AI tooling (inside the dev container):"
	@echo "  ai                 Start Claude Code with Sonnet and an Opus advisor"
	@echo "  ai-prepare-react   Prepare frontend tools in this linked worktree"
	@echo "  ai-test            Run offline orchestration tests (Node.js)"
	@echo "  ai-test-cli        Exercise Claude Code with a simulated local provider"
	@echo "  ai-setup           Install/repair optional AI tooling"
	@echo "  ruflo-setup        Install or verify the selected Ruflo profile"
	@echo "  ruflo-status       Check the profile and native storage"

# --- Initialization (host) ------------------------------------------------------
# Each step saves its answers when it finishes and offers the current values as
# defaults, so any step can be re-run alone. Steps run in the order listed;
# init-ai reads the Node.js version chosen by init-frontend.
.PHONY: init init-env init-project init-frontend init-git init-ai init-ruflo init-summary init-open
init: init-project init-frontend init-git init-ai init-ruflo
	@sh $(INIT)/summary.sh
	@sh $(INIT)/open.sh --ask

init-env:
	@sh $(INIT)/env.sh

# Both steps write .devcontainer/.env.local
init-project init-git: init-env

init-project:
	@sh $(INIT)/project.sh

init-frontend:
	@sh $(INIT)/frontend.sh

init-git:
	@sh $(INIT)/git.sh

init-ai:
	@sh $(INIT)/ai.sh

init-ruflo:
	@sh $(INIT)/ruflo.sh

init-summary:
	@sh $(INIT)/summary.sh

init-open:
	@sh $(INIT)/open.sh

# --- Backend --------------------------------------------------------------------
.PHONY: back-run
back-run:
	@cd backend && go run ./cmd/api

.PHONY: back-test
back-test:
	@cd backend && go test -v -race ./...

.PHONY: back-lint
back-lint:
	@cd backend && golangci-lint run

.PHONY: back-build
back-build:
	@docker build -f backend/Dockerfile \
		--build-arg APP_NAME=$(PROJECT_NAME) \
		-t $(PROJECT_NAME)-api:$(VERSION) backend/

.PHONY: back-deploy
back-deploy:
	@cd backend && scripts/sh/deploy.sh $(PROJECT_NAME)-api $(VERSION)

.PHONY: back-mocks
back-mocks:
	@cd backend && scripts/sh/generate-mocks.sh $(MOCK_ARGS)

.PHONY: back-swagger
back-swagger:
	@cd backend && scripts/sh/swagger.sh

# --- Frontend -------------------------------------------------------------------
.PHONY: front-dev
front-dev:
	@cd frontend && $(PKG_MANAGER) run dev -- --host

# The fallback applies only when package.json has no such script; a failing
# script still fails the target (and make test / make lint).
.PHONY: front-test
front-test:
	@cd frontend && if grep -q '"test":' package.json; then $(PKG_MANAGER) run test; \
		else echo "No frontend test script defined (no test runner configured yet)"; fi

.PHONY: front-lint
front-lint:
	@cd frontend && if grep -q '"lint":' package.json; then $(PKG_MANAGER) run lint; \
		else echo "No frontend lint script defined"; fi

.PHONY: front-typecheck
front-typecheck:
	@cd frontend && $(PKG_MANAGER) run typecheck

.PHONY: front-build
front-build:
	@cd frontend && $(PKG_MANAGER) run build

.PHONY: front-build-image
front-build-image:
	@PKG_MANAGER="$(PKG_MANAGER)" sh .devcontainer/setup/frontend.sh --check-build
	@docker build -f frontend/Dockerfile \
		--build-arg PKG_MANAGER=$(PKG_MANAGER) \
		--build-arg PROJECT_NAME=$(PROJECT_NAME) \
		-t $(PROJECT_NAME)-web:$(VERSION) frontend/

# --- Both sides -----------------------------------------------------------------
.PHONY: dev
dev:
	@$(MAKE) -j2 back-run front-dev

.PHONY: test
test: back-test front-test

.PHONY: lint
lint: back-lint front-lint

# --- AI tooling -----------------------------------------------------------------
.PHONY: ai
ai:
	@claude --model sonnet --advisor opus

.PHONY: ai-prepare-react
ai-prepare-react:
	@PKG_MANAGER="$(PKG_MANAGER)" node .claude/hooks/prepare-react-worktree.cjs --here

.PHONY: ai-test
ai-test:
	@node --test .claude/tests/*.cjs

.PHONY: ai-test-cli
ai-test-cli:
	@node --test .claude/tests/cli/smoke.cjs

.PHONY: ai-setup
ai-setup:
	@sh .devcontainer/setup/ai.sh

.PHONY: ruflo-setup ruflo-status
ruflo-setup:
	@sh .devcontainer/ruflo.sh setup

ruflo-status:
	@sh .devcontainer/ruflo.sh status
