# Helpers shared by the host-side init steps in this directory. Sourced, not run:
#   . "$(dirname "$0")/lib.sh"
#
# The steps run on the host, before the container exists, so they need only
# POSIX sh and standard Unix utilities (sed, grep, od, mktemp). Each step reads
# the current values from the files it edits and offers them as defaults, so
# re-running a step with the same answers changes nothing.

# The constants below are used by the steps that source this file
# shellcheck disable=SC2034
set -e

# Every path below is relative to the repository root
cd "$(dirname "$0")/../.."

DEVCONTAINER_JSON=".devcontainer/devcontainer.json"
COMPOSE_FILE=".devcontainer/docker-compose.yml"
ENV_EXAMPLE=".devcontainer/.env.example"
ENV_FILE=".devcontainer/.env.local"
RUFLO_PROFILE=".devcontainer/ruflo.profile"
CLAUDE_LOCAL_EXAMPLE="CLAUDE.local.example.md"
CLAUDE_LOCAL="CLAUDE.local.md"

[ -f "$DEVCONTAINER_JSON" ] || { echo "Missing $DEVCONTAINER_JSON; is this the template repository?" >&2; exit 1; }

# --- output ---------------------------------------------------------------------
log()  { echo "> $*"; }
info() { echo "  $*"; }
warn() { echo "  [!] $*" >&2; }
section() { printf '\n== %s ==\n' "$1"; }

# --- questions ------------------------------------------------------------------
ask() {
  # ask "Question" "default"
  printf "%s [%s]: " "$1" "$2" >&2
  if ! read -r answer; then
    echo "" >&2
    echo "No input received; aborting without further changes." >&2
    exit 1
  fi
  [ -z "$answer" ] && answer="$2"
  echo "$answer"
}

ask_choice() {
  # ask_choice "Question" "opt1 opt2 ..." "default"
  while true; do
    v=$(ask "$1 ($(echo "$2" | tr ' ' '/'))" "$3") || exit 1
    for opt in $2; do
      [ "$v" = "$opt" ] && echo "$v" && return
    done
    echo "  Invalid option: $v" >&2
  done
}

ask_match() {
  # ask_match "Question" "default" "ERE" "hint" -> repeats until the answer matches
  while true; do
    v=$(ask "$1" "$2") || exit 1
    if printf '%s' "$v" | grep -Eq "$3"; then
      echo "$v"
      return
    fi
    echo "  Invalid value: $v ($4)" >&2
  done
}

ask_yes_no() {
  # ask_yes_no "Question" "y|n" -> prints "true" or "false"
  v=$(ask_choice "$1" "y n" "$2") || exit 1
  if [ "$v" = "y" ]; then echo true; else echo false; fi
}

to_yn() { if [ "$1" = "true" ]; then echo y; else echo n; fi; }
to_yes_no() { if [ "$1" = "true" ]; then echo yes; else echo no; fi; }

# --- files ----------------------------------------------------------------------
sed_inplace() {
  # sed_inplace FILE EXPRESSION... (portable across GNU and BSD sed)
  _file="$1"
  shift
  _tmp="$(mktemp)"
  sed "$@" "$_file" > "$_tmp" && cat "$_tmp" > "$_file"
  rm -f "$_tmp"
}

json_get() {
  # json_get KEY -> first "KEY": "value" in devcontainer.json
  grep -o "\"$1\": \"[^\"]*\"" "$DEVCONTAINER_JSON" | head -1 | sed 's/.*: "\(.*\)"/\1/'
}

json_set() {
  # json_set KEY VALUE -> rewrites "KEY": "..." inside devcontainer.json
  sed_inplace "$DEVCONTAINER_JSON" -e "s|\"$1\": \"[^\"]*\"|\"$1\": \"$2\"|"
}

compose_get() {
  # compose_get KEY -> first KEY: "value" in docker-compose.yml (build args)
  grep -o "$1: \"[^\"]*\"" "$COMPOSE_FILE" | head -1 | sed 's/.*"\(.*\)"/\1/'
}

compose_set() {
  # compose_set KEY VALUE -> rewrites every KEY: "..." in docker-compose.yml
  sed_inplace "$COMPOSE_FILE" -e "s|$1: \"[^\"]*\"|$1: \"$2\"|"
}

# --- .env.local -----------------------------------------------------------------
require_env_file() {
  [ -f "$ENV_FILE" ] && return 0
  echo "Missing $ENV_FILE. Create it with: make init-env" >&2
  exit 1
}

env_get() {
  # env_get KEY -> value from .env.local, without surrounding quotes
  line="$(grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -n 1)" || true
  value="${line#*=}"
  case "$value" in
    \"*\") value="${value#\"}"; value="${value%\"}" ;;
    \'*\') value="${value#\'}"; value="${value%\'}" ;;
  esac
  printf '%s' "$value"
}

env_quote() {
  # Prints the value in a form docker compose reads literally
  case "$1" in
    *\$* | *" #"* | \#* | " "* | *" " | \"* | \'*)
      case "$1" in *\'*) return 1 ;; esac
      printf "'%s'" "$1"
      ;;
    *) printf '%s' "$1" ;;
  esac
}

env_set() {
  # env_set KEY VALUE -> replaces KEY in .env.local, or appends it
  if ! formatted="$(env_quote "$2")"; then
    warn "$1 mixes a single quote with \$ or #; set it by hand in $ENV_FILE"
    return 0
  fi
  _tmp="$(mktemp)"
  found=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "$1="*) printf '%s=%s\n' "$1" "$formatted"; found=1 ;;
      *) printf '%s\n' "$line" ;;
    esac
  done < "$ENV_FILE" > "$_tmp"
  [ "$found" -eq 1 ] || printf '%s=%s\n' "$1" "$formatted" >> "$_tmp"
  cat "$_tmp" > "$ENV_FILE"
  rm -f "$_tmp"
}
