#!/usr/bin/env bash
# Compile-only syntax check of every .nut file in mod/ with the official Squirrel 3.2 compiler.
# BB runs Squirrel 3.0.x; 3.2 accepts a superset, so this catches syntax errors, not 3.0 incompatibilities.
#
#   tools/check_syntax.sh           (builds third_party/squirrel/bin/sq on first run)
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SQ_DIR="$REPO/third_party/squirrel"
SQ="$SQ_DIR/bin/sq"

if [ ! -x "$SQ" ]; then
  [ -d "$SQ_DIR/.git" ] || git clone --quiet --depth 1 --branch v3.2 https://github.com/albertodemichelis/squirrel "$SQ_DIR"
  (cd "$SQ_DIR" && make sq64 CC=clang CXX=clang++ >/dev/null 2>&1)
fi

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
fail=0; n=0
while IFS= read -r -d '' f; do
  n=$((n+1))
  if ! out="$("$SQ" -c -o "$tmp/out.cnut" "$f" 2>&1)"; then
    echo "FAIL ${f#$REPO/}"; echo "$out" | sed 's/^/    /'; fail=$((fail+1))
  elif [ -n "$out" ]; then
    echo "WARN ${f#$REPO/}: $out"
  fi
done < <(find "$REPO/mod" -name '*.nut' -print0)
# UI scripts: plain syntax check with node, when installed.
if command -v node >/dev/null 2>&1; then
  while IFS= read -r -d '' f; do
    n=$((n+1))
    if ! out="$(node --check "$f" 2>&1)"; then
      echo "FAIL ${f#$REPO/}"; echo "$out" | sed 's/^/    /'; fail=$((fail+1))
    fi
  done < <(find "$REPO/mod" -name '*.js' -print0)
fi
# The game runs Squirrel 3.0.4: tables have no keys()/values(), and there's no startswith/endswith. 3.2 has them,
# so the compiler above can't catch these (seen in game, bug sweep).
if hits="$(grep -rnE '\.keys\(\)|\.values\(\)|(^|[^.A-Za-z_])(startswith|endswith)\(' "$REPO/mod" --include='*.nut')"; then
  echo "FAIL Squirrel 3.2-only calls (the game runs 3.0.4):"; echo "$hits" | sed "s|$REPO/|    |"; fail=$((fail+1))
fi
# In 3.0.4 append, push, extend, insert, reverse, sort, resize, clear, apply and rawset return null (3.2 returns the array), so their
# result must never be used as a value (sweep 5: extend's result broke every trade screen in 0.19.3).
if hits="$(grep -rnE '(return[[:space:]]+|[=(,][[:space:]]*)[A-Za-z_:][A-Za-z0-9_.:]*(\[[^]]*\])*(\([^()]*\))?\.(extend|append|push|insert|reverse|sort|resize|clear|apply|rawset)\(' "$REPO/mod" --include='*.nut')"; then
  echo "FAIL array call whose result is used (null in the game's Squirrel 3.0.4):"; echo "$hits" | sed "s|$REPO/|    |"; fail=$((fail+1))
fi
echo "checked $n files, $fail failed"
[ "$fail" -eq 0 ]
