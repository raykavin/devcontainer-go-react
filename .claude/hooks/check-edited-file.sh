#!/bin/sh
# ============================================================================
# PostToolUse hook for Edit/Write/MultiEdit (registered in .claude/settings.json).
#
# Checks only the file that was just written, with the project's own tools:
#   frontend/**/*.ts(x)  ESLint from frontend/node_modules (errors only)
#   backend/**/*.go      gofmt -l (lists the file when it is not formatted)
#
# Never modifies files (no --fix, no gofmt -w), never installs anything and
# never runs the type checker, build or tests: those are project-wide and run
# in /validate. Exit 2 sends the findings back to Claude (ESLint errors, Go
# file not formatted or not parseable); anything else (tool missing, file
# outside these areas, unreadable hook input) exits 0 silently.
# ============================================================================

input="$(cat)"
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"

# Resolve relative tool paths from the hook event, which may refer to a worker.
file=""
if command -v jq > /dev/null 2>&1; then
  file="$(printf '%s' "$input" | jq -r --arg root "$root" '
    (.cwd // $root) as $cwd | .tool_input.file_path // empty |
    if startswith("/") then . else $cwd + "/" + . end
  ' 2>/dev/null)"
elif command -v node > /dev/null 2>&1; then
  file="$(printf '%s' "$input" | ROOT="$root" node -e '
    let s = ""
    process.stdin.on("data", (d) => (s += d)).on("end", () => {
      try {
        const event = JSON.parse(s)
        const path = event.tool_input?.file_path
        if (path) process.stdout.write(require("path").resolve(event.cwd || process.env.ROOT, path))
      } catch {}
    })' 2>/dev/null)"
else
  file="$(printf '%s' "$input" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
fi
[ -n "$file" ] || exit 0

# Only run tools from the project or one of its registered Git worktrees.
# Resolve symlinks and traversal before comparing paths. Never run Git in
# an arbitrary directory supplied by the hook event.
case "$file" in /*) ;; *) file="$root/$file" ;; esac
[ -f "$file" ] || exit 0
file="$(realpath -e -- "$file" 2>/dev/null)" || exit 0
root="$(realpath -e -- "$root" 2>/dev/null)" || exit 0
tree="$(
  { printf 'worktree %s\n' "$root"; git -C "$root" worktree list --porcelain 2>/dev/null; } |
    while IFS= read -r record; do
      case "$record" in
        'worktree '*)
          dir="${record#worktree }"
          case "$file" in
            "$dir"/frontend/* | "$dir"/backend/*) printf '%s\n' "$dir"; break ;;
          esac ;;
      esac
    done
)"
[ -n "$tree" ] || exit 0
root="$tree"
rel="${file#"$root"/}"

case "$rel" in
  */node_modules/* | frontend/dist/*) exit 0 ;;

  frontend/*.ts | frontend/*.tsx)
    eslint="$root/frontend/node_modules/.bin/eslint"
    [ -x "$eslint" ] || exit 0
    if ! out="$(cd "$root/frontend" && "$eslint" --quiet --no-warn-ignored -- "${rel#frontend/}" 2>&1)"; then
      echo "ESLint errors in $rel (fix them in the code, don't disable the rule):" >&2
      printf '%s\n' "$out" | sed '/^[[:space:]]*$/d' | head -n 40 >&2
      exit 2
    fi
    ;;

  backend/*.go)
    command -v gofmt > /dev/null 2>&1 || exit 0
    if ! out="$(gofmt -l -- "$root/$rel" 2>&1)"; then
      echo "gofmt could not parse $rel:" >&2
      printf '%s\n' "$out" | head -n 20 >&2
      exit 2
    fi
    if [ -n "$out" ]; then
      echo "$rel is not gofmt-formatted. Run gofmt -w $rel (it asks for approval) or fix the formatting with Edit." >&2
      exit 2
    fi
    ;;
esac

exit 0
