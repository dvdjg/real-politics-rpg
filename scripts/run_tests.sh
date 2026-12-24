#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/games/retro_rpg/godot-projects/real-politics"
GDEXT="$PROJECT/gdextension"
PYTHON_BIN="${PYTHON:-}"
if [ -z "$PYTHON_BIN" ]; then
  if command -v python >/dev/null 2>&1; then
    PYTHON_BIN=python
  else
    PYTHON_BIN=python3
  fi
fi
GODOT_BIN="${GODOT_BIN:-godot}"

"$PYTHON_BIN" -m SCons -C "$GDEXT" tests -j8
TEST_BIN="$GDEXT/_build/tests/jsonl_logger_tests"
if [ -f "${TEST_BIN}.exe" ]; then
  TEST_BIN="${TEST_BIN}.exe"
fi
"$TEST_BIN"

"$GODOT_BIN" --headless --path "$PROJECT" --import
SMOKE_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/phase0_smoke.gd 2>&1)"
printf '%s\n' "$SMOKE_OUTPUT"
if ! printf '%s' "$SMOKE_OUTPUT" | grep -q "PHASE0_SMOKE_OK"; then
  echo "falló el smoke test de Godot/C++" >&2
  exit 1
fi

PHASE1_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_town_phase1_smoke.tscn -- --autotest 2>&1)"
printf '%s\n' "$PHASE1_OUTPUT"
if ! printf '%s' "$PHASE1_OUTPUT" | grep -q "PHASE1_SMOKE_OK"; then
  echo "falló el smoke test de la Fase 1" >&2
  exit 1
fi

echo "TESTS_OK"
