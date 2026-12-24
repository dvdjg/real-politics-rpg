extends SceneTree
## Para qué sirve: smoke sin modelo del contrato JSON C++20 de Fase 5 (valida, rechaza y acota rangos).
## Quién la usa: `scripts/run_tests.ps1`/`.sh` y CI; comprueba `NativeDecisionContract` en cualquier plataforma.
## Necesita: clase nativa `NativeDecisionContract` registrada por la GDExtension.
## Límites: no carga llama.cpp ni prueba inferencia real; el spike con GGUF es `phase5_llm_spike.py`.

func _initialize() -> void:
	if not ClassDB.class_exists("NativeDecisionContract"):
		push_error("falta NativeDecisionContract")
		quit(1)
		return
	var contract: Object = ClassDB.instantiate("NativeDecisionContract")
	var allowed := PackedStringArray(["talk", "wait", "observe"])
	var valid: Dictionary = contract.call(
		"validate_decision",
		'{"action":"talk","dialogue":"Hola","emotion_delta":{"trust":2.5},"need_delta":{"social":99},"relation_deltas":[{"target_id":"player","trust":-150,"familiarity":20}]}',
		allowed
	)
	var decision: Dictionary = valid.get("decision", {})
	var rejected_raw: Dictionary = contract.call("validate_decision", 'talk{"action":"talk"}', allowed)
	var rejected_action: Dictionary = contract.call("validate_decision", '{"action":"attack"}', allowed)
	var rejected_type: Dictionary = contract.call("validate_decision", '{"action":"talk","dialogue":42}', allowed)
	var ok := bool(valid.get("ok", false)) \
		and str(decision.get("action", "")) == "talk" \
		and float((decision.get("emotion_delta", {}) as Dictionary).get("trust", 0.0)) == 1.0 \
		and float((decision.get("need_delta", {}) as Dictionary).get("social", 0.0)) == 25.0 \
		and float(((decision.get("relation_deltas", []) as Array)[0] as Dictionary).get("trust", 0.0)) == -100.0 \
		and not bool(rejected_raw.get("ok", true)) \
		and not bool(rejected_action.get("ok", true)) \
		and not bool(rejected_type.get("ok", true))
	if not ok:
		push_error("PHASE5_CONTRACT_FAIL valid=%s raw=%s action=%s type=%s" % [str(valid), str(rejected_raw), str(rejected_action), str(rejected_type)])
		quit(1)
		return
	print("PHASE5_CONTRACT_SMOKE_OK valid=true invalid_rejected=true clamped=true")
	quit(0)
