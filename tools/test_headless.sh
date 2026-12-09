#!/usr/bin/env bash
# Runs the headless logic tests (tests/headless) with the Squirrel 3.2 interpreter built by check_syntax.sh.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SQ="$REPO/third_party/squirrel/bin/sq"
[ -x "$SQ" ] || "$REPO/tools/check_syntax.sh" >/dev/null
cd "$REPO/tests/headless"
"$SQ" test_core.nut
