#!/bin/sh
# Optional AI tooling: Claude Code, ECC and the Claude Code add-ons. Nothing is
# installed here; make ai-setup installs the selection inside the container.
#
# Writes:
#   .devcontainer/devcontainer.json   AI_INSTALL_CLAUDE, AI_INSTALL_ECC,
#                                     AI_ADDONS and the Claude Code extension
#                                     line ("ai:claude-extension")
#   CLAUDE.local.md                   copied from CLAUDE.local.example.md when
#                                     Claude Code or ECC is enabled (if missing)
#
# Usage: make init-ai   (warns about skill add-ons when make init-frontend
#                        selected Node.js 20)
. "$(dirname "$0")/lib.sh"

# --- add-ons ------------------------------------------------------------------
ADDONS_KNOWN="ponytail grill-me caveman agent-browser find-skills web-design-guidelines anti-ui-slop ui-design image-to-ui ui-radar canvas-design seo-audit ai-seo"
ADDONS_DEFAULT="ponytail grill-me caveman agent-browser find-skills web-design-guidelines"
ADDON_GROUPS="workflow browser design uizze seo"

group_members() {
  # group_members NAME -> prints the add-ons of a group; fails for non-groups
  case "$1" in
    workflow) echo "ponytail grill-me caveman find-skills" ;;
    browser) echo "agent-browser" ;;
    design) echo "web-design-guidelines anti-ui-slop ui-design image-to-ui ui-radar canvas-design" ;;
    uizze) echo "anti-ui-slop ui-design image-to-ui ui-radar" ;;
    seo) echo "seo-audit ai-seo" ;;
    all) echo "$ADDONS_KNOWN" ;;
    *) return 1 ;;
  esac
}

ask_addons() {
  # ask_addons "Question" "default" -> prints the selected add-ons in canonical
  # order (empty for none); accepts add-on names and group names, and repeats
  # until every word is known
  while true; do
    v=$(ask "$1" "$2") || exit 1
    if [ "$v" = "none" ]; then
      echo ""
      return
    fi
    expanded=""
    bad=""
    for name in $v; do
      if members="$(group_members "$name")"; then
        expanded="$expanded $members"
      else
        case " $ADDONS_KNOWN " in
          *" $name "*) expanded="$expanded $name" ;;
          *) bad="$bad $name" ;;
        esac
      fi
    done
    if [ -z "$bad" ]; then
      picked=""
      for name in $ADDONS_KNOWN; do
        case " $expanded " in *" $name "*) picked="$picked $name" ;; esac
      done
      echo "${picked# }"
      return
    fi
    echo "  Unknown add-on(s) or group(s):$bad" >&2
    echo "  Use names from the list above, the groups $ADDON_GROUPS, 'all' or 'none'." >&2
  done
}

has_any() {
  # has_any "list" word... -> true when the list contains any of the words
  list=" $1 "
  shift
  for w in "$@"; do
    case "$list" in *" $w "*) return 0 ;; esac
  done
  return 1
}

# --- Claude Code extension --------------------------------------------------------
CLAUDE_EXT_ON='^[[:space:]]*"anthropic\.claude-code",'

set_claude_extension() {
  # Comments/uncomments the "anthropic.claude-code" line marked
  # "ai:claude-extension" in customizations.vscode.extensions
  if [ "$1" = "true" ]; then
    sed_inplace "$DEVCONTAINER_JSON" -e 's|^\([[:space:]]*\)//[[:space:]]*\("anthropic\.claude-code",\)|\1\2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" && return 0
  else
    sed_inplace "$DEVCONTAINER_JSON" -e 's|^\([[:space:]]*\)\("anthropic\.claude-code",\)|\1// \2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" || return 0
  fi
  warn "Could not find the 'ai:claude-extension' line in $DEVCONTAINER_JSON."
  echo "      Edit customizations.vscode.extensions by hand (\"anthropic.claude-code\")." >&2
}

# --- questions ------------------------------------------------------------------
section "AI tooling"
echo "AI tooling (installed inside the dev container; nothing is installed on this host)"
echo "  Claude Code: official VS Code extension + CLI. You sign in yourself."
echo "  ECC (https://github.com/affaan-m/ECC): Claude Code plugin with extra skills,"
echo "    agents and hooks. Needs the Claude Code CLI (installed automatically)."
echo "    Adds ~35k tokens of skill descriptions to every session (ECC 2.2.3)."
AI_CLAUDE=$(ask_yes_no "Install the Claude Code extension for VS Code?" "$(to_yn "$(json_get AI_INSTALL_CLAUDE)")")
AI_ECC=$(ask_yes_no    "Install ECC?"                                   "$(to_yn "$(json_get AI_INSTALL_ECC)")")

if [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; then
  if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
    CUR_ADDONS="$(json_get AI_ADDONS)"
    [ -n "$CUR_ADDONS" ] || CUR_ADDONS="none"
  else
    CUR_ADDONS="$ADDONS_DEFAULT"
  fi
  echo ""
  echo "Claude Code add-ons (installed inside the dev container, for your user only)."
  echo "Each one is optional; the design and SEO ones are used only when a task needs them."
  echo "  workflow:"
  echo "    ponytail               plugin, active in every session: smallest-solution mode, /ponytail-review"
  echo "    grill-me               skill: /grill-me, Claude interviews you to stress-test a plan"
  echo "    caveman                skill: /caveman, terse replies until you say 'stop caveman'"
  echo "    find-skills            skill: finds and installs more skills from skills.sh"
  echo "  browser:"
  echo "    agent-browser          browser automation CLI + skill; downloads Chrome for Testing (~0.5 GB with libraries)"
  echo "  design:"
  echo "    web-design-guidelines  skill: reviews UI code against Vercel's Web Interface Guidelines (offline)"
  echo "    anti-ui-slop           skill (UIZZE): product-specific UI, design contract and finish gate"
  echo "    ui-design              skill (UIZZE): design or improve screens from the product's own UI"
  echo "    image-to-ui            skill (UIZZE): implements a screenshot or mockup 1:1, then compares"
  echo "    ui-radar               skill (UIZZE): finds real UI references on uizze.com"
  echo "    canvas-design          skill (Anthropic): posters and visual assets as PNG/PDF, not app UI"
  echo "  seo (public pages only):"
  echo "    seo-audit              skill: technical and on-page SEO audit"
  echo "    ai-seo                 skill: visibility in AI answers (AEO/GEO, llms.txt)"
  echo "  Groups: workflow, browser, design (all six design skills), uizze (the four UIZZE"
  echo "  skills), seo. Mix names and groups, e.g. 'workflow browser web-design-guidelines'."
  AI_ADDONS=$(ask_addons "Add-ons (names or groups separated by spaces, 'all' or 'none')" "$CUR_ADDONS")

  if [ "$(compose_get NODE_VERSION)" = "20" ] && [ -n "$AI_ADDONS" ] && [ "$AI_ADDONS" != "ponytail" ]; then
    warn "Skill add-ons are installed with the 'skills' installer, which needs Node.js 22.20+."
    echo "      With Node.js 20 they will be skipped (reported by make ai-setup); choose 22 or 24 with make init-frontend to get them." >&2
  fi
  if [ "$AI_ECC" = "true" ] && has_any "$AI_ADDONS" seo-audit ai-seo web-design-guidelines anti-ui-slop ui-design; then
    echo "  Note: ECC also ships 'seo', accessibility and frontend design skills. They live under the" >&2
    echo "        ecc: namespace, so nothing is installed twice, but they overlap with these add-ons;" >&2
    echo "        call the one you want by name (MANUAL.md, 'Use ECC with this template')." >&2
  fi
else
  AI_ADDONS=""
fi

# --- devcontainer.json ----------------------------------------------------------
log "Updating $DEVCONTAINER_JSON"
json_set AI_INSTALL_CLAUDE "$AI_CLAUDE"
json_set AI_INSTALL_ECC    "$AI_ECC"
if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
  json_set AI_ADDONS       "$AI_ADDONS"
elif [ -n "$AI_ADDONS" ]; then
  warn "No \"AI_ADDONS\" entry in $DEVCONTAINER_JSON; add it to containerEnv by hand:"
  echo "      \"AI_ADDONS\": \"$AI_ADDONS\"" >&2
fi
set_claude_extension "$AI_CLAUDE"

# --- personal Claude instructions -----------------------------------------------
if { [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; } \
  && [ ! -e "$CLAUDE_LOCAL" ] && [ -f "$CLAUDE_LOCAL_EXAMPLE" ]; then
  cp "$CLAUDE_LOCAL_EXAMPLE" "$CLAUDE_LOCAL"
  log "Created $CLAUDE_LOCAL from $CLAUDE_LOCAL_EXAMPLE (gitignored)"
fi
