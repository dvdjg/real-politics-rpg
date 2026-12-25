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

DIRECTOR_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/director_agent_smoke.gd 2>&1)"
printf '%s\n' "$DIRECTOR_OUTPUT"
if ! printf '%s' "$DIRECTOR_OUTPUT" | grep -q "DIRECTOR_AGENT_SMOKE_OK"; then
  echo "falló el smoke del Amo del Calabozo" >&2
  exit 1
fi

VOICE_LAB_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/voice_lab_autotest.gd 2>&1)"
printf '%s
' "$VOICE_LAB_OUTPUT"
if ! printf '%s' "$VOICE_LAB_OUTPUT" | grep -q "VOICE_LAB_AUTOTEST_OK"; then
  echo "falló el smoke del laboratorio de voz" >&2
  exit 1
fi

DIALOGUE_SPIKE_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/dialogue_spike_autotest.gd 2>&1)"
printf '%s
' "$DIALOGUE_SPIKE_OUTPUT"
if ! printf '%s' "$DIALOGUE_SPIKE_OUTPUT" | grep -q "DIALOGUE_SPIKE_AUTOTEST_OK"; then
  echo "falló el smoke del spike de diálogo clásico" >&2
  exit 1
fi

VOICE_RULES_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/voice_spike_autotest.gd 2>&1)"
printf '%s\n' "$VOICE_RULES_OUTPUT" | grep -E "VOICE_SPIKE_" || true
if ! printf '%s' "$VOICE_RULES_OUTPUT" | grep -q "VOICE_SPIKE_RULES_OK"; then
  echo "falló la matriz de reglas del spike de voz PC" >&2
  exit 1
fi

LORE_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/npc_lore_loader_smoke.gd 2>&1)"
printf '%s\n' "$LORE_OUTPUT"
if ! printf '%s' "$LORE_OUTPUT" | grep -q "NPC_LORE_LOADER_OK"; then
  echo "falló el smoke del cargador de NPCs del lore" >&2
  exit 1
fi

PHASE5_CONTRACT_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/phase5_contract_smoke.gd 2>&1)"
printf '%s\n' "$PHASE5_CONTRACT_OUTPUT"
if ! printf '%s' "$PHASE5_CONTRACT_OUTPUT" | grep -q "PHASE5_CONTRACT_SMOKE_OK"; then
  echo "falló el smoke del contrato JSON de Fase 5" >&2
  exit 1
fi

PHASE1_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_town_phase1_smoke.tscn -- --autotest 2>&1)"
printf '%s\n' "$PHASE1_OUTPUT"
if ! printf '%s' "$PHASE1_OUTPUT" | grep -q "PHASE1_SMOKE_OK"; then
  echo "falló el smoke test de la Fase 1" >&2
  exit 1
fi

PHASE2_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_town_phase2_smoke.tscn -- --autotest 2>&1)"
printf '%s\n' "$PHASE2_OUTPUT"
if ! printf '%s' "$PHASE2_OUTPUT" | grep -q "PHASE2_SMOKE_OK"; then
  echo "falló el smoke test de la Fase 2" >&2
  exit 1
fi

PIPELINE3D_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_pipeline3d_smoke.tscn -- --autotest 2>&1)"
printf '%s\n' "$PIPELINE3D_OUTPUT"
if ! printf '%s' "$PIPELINE3D_OUTPUT" | grep -q "PIPELINE3D_SMOKE_OK"; then
  echo "falló el smoke test del pipeline 3D" >&2
  exit 1
fi

MARCELINO_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_marcelino_showcase.tscn -- --autotest 2>&1)"
printf '%s\n' "$MARCELINO_OUTPUT"
if ! printf '%s' "$MARCELINO_OUTPUT" | grep -q "MARCELINO_SHOWCASE_OK"; then
  echo "falló el smoke del modelo Marcelino" >&2
  exit 1
fi

PC_APP_OUTPUT="$("$GODOT_BIN" --headless --path "$PROJECT" --scene res://scenes/scn_town_phase2_smoke.tscn -- --pc-autotest 2>&1)"
printf '%s\n' "$PC_APP_OUTPUT" | grep -E "PC_APP_" || true
if ! printf '%s' "$PC_APP_OUTPUT" | grep -q "PC_APP_SMOKE_OK"; then
  echo "falló el smoke de la aplicación nativa PC" >&2
  exit 1
fi

PLAYER_SIM_OUTPUT="$("$PYTHON_BIN" "$ROOT/scripts/tools/player_simulate.py" --headless --godot-bin "$GODOT_BIN" 2>&1)"
printf '%s\n' "$PLAYER_SIM_OUTPUT"
if ! printf '%s' "$PLAYER_SIM_OUTPUT" | grep -q "PLAYER_SIM_OK"; then
  echo "falló la simulación de jugador de la Fase 2" >&2
  exit 1
fi

set +e
TRACE_OUTPUT="$("$PYTHON_BIN" "$ROOT/scripts/tools/ui_sessions.py" trace 2>&1)"
TRACE_STATUS=$?
set -e
printf '%s\n' "$TRACE_OUTPUT"
if [ $TRACE_STATUS -ne 0 ] || ! printf '%s' "$TRACE_OUTPUT" | grep -q "TRACE_OK"; then
  echo "falló la verificación de trazas de sesiones UI" >&2
  exit 1
fi

echo "TESTS_OK"
