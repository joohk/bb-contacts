#!/usr/bin/env bash
# Runs the headless logic tests (tests/headless) with the Squirrel 3.2 interpreter built by check_syntax.sh, and checks
# that the UI preview's mock still sends the same tables as the scripts (tests/ui, needs node).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SQ="$REPO/third_party/squirrel/bin/sq"
[ -x "$SQ" ] || "$REPO/tools/check_syntax.sh" >/dev/null
cd "$REPO/tests/headless"

run() {  # sq exits 0 even when a script fails: go by what it says
  local out; out="$("$SQ" "$@" 2>&1)" || true
  echo "$out"
  case "$out" in *FAIL*|*"AN ERROR"*) exit 1 ;; *"ALL PASS"*) ;; *) echo "FAIL $1: no result"; exit 1 ;; esac
}
run test_core.nut
run test_town_screen.nut
# With the game's own scripts, if you have them (BB_NUT: the folder that holds scripts/): opening and closing, for real.
NUT="${BB_NUT:-$REPO/extracted/bb/nut}"
if [ -d "$NUT/scripts" ]; then run test_town_dialog.nut "$NUT"; else echo "SKIPPED (town dialog): no game scripts in $NUT"; fi
if command -v node >/dev/null 2>&1 && [ -f "$REPO/tests/ui/check_contract.js" ]; then
  "$SQ" test_town_screen.nut json | node "$REPO/tests/ui/check_contract.js"
fi
