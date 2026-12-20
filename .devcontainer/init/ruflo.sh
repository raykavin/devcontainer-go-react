#!/bin/sh
# Optional Ruflo profile, a versioned project choice independent of the AI
# tooling. make ruflo-setup installs the selected profile inside the container.
#
# Writes .devcontainer/ruflo.profile.
#
# Usage: make init-ruflo
. "$(dirname "$0")/lib.sh"

section "Ruflo"
echo "Optional Ruflo: minimal (memory), balanced (+ routing, 4 agents), advanced (8 agents)."
echo "Balanced adds routing. Native agent orchestration also works with Ruflo off."
PROFILE=$(ask_choice "Ruflo profile" "off minimal balanced advanced" "$(cat "$RUFLO_PROFILE")")

printf '%s\n' "$PROFILE" > "$RUFLO_PROFILE"
log "Updated $RUFLO_PROFILE"
