extends SceneTree
## Para qué sirve: smoke del Amo del Calabozo; detecta un hilo estancado y exige una intervención válida de como máximo 2 acciones.
## Quién la usa: run_tests/CI y la app PC; sin LLM usa el fallback determinista rule_based_fallback.
## Necesita: DirectorAgent con backend base (no disponible); no requiere modelo ni red.
## Límites: no evalúa la calidad narrativa ni llama a llama.cpp; valida el contrato y el límite por tick.

func _initialize() -> void:
	var director := DirectorAgent.new()
	var profile := CharacterProfile.new()
	profile.id = "npc_bonifacio"
	profile.display_name = "Bonifacio"
	profile.current_location_id = "aula"
	profile.current_activity = "estudiar"
	var world_state := {
		"chapter_id": "smoke",
		"threads": [{"id": "hilo_aula", "status": "active", "last_advanced_minute": 0, "summary": "El aula lleva horas sin avanzar"}],
		"focus_character_ids": ["npc_bonifacio"],
		"recent_key_events": [],
		"player_context": {"location_id": "aula"},
		"trigger_reason": "smoke",
	}
	var result := director.run_tick(300, world_state, [profile])
	var actions_value: Variant = result.get("actions", [])
	var actions: Array = actions_value if actions_value is Array else []
	var errors: Array[String] = []
	if not bool(result.get("acted", false)):
		errors.append("no actuó con hilo estancado")
	if actions.is_empty():
		errors.append("no propuso ninguna intervención")
	if actions.size() > DirectorAgent.MAX_ACTIONS_PER_TICK:
		errors.append("superó el máximo de 2 acciones por tick")
	for raw_action in actions:
		if not (raw_action is Dictionary):
			errors.append("acción no es diccionario")
			continue
		var action_type := str((raw_action as Dictionary).get("type", ""))
		if not DirectorAgent.ALLOWED_ACTIONS.has(action_type):
			errors.append("tipo no permitido: %s" % action_type)
	if str(result.get("backend", "")) != "rule_based_fallback":
		errors.append("backend inesperado: %s" % str(result.get("backend", "")))
	if not errors.is_empty():
		push_error("DIRECTOR_AGENT_SMOKE_FAIL: " + "; ".join(errors))
		quit(1)
		return
	print("DIRECTOR_AGENT_SMOKE_OK actions=%d max=%d backend=%s type=%s" % [actions.size(), DirectorAgent.MAX_ACTIONS_PER_TICK, str(result.get("backend", "")), str((actions[0] as Dictionary).get("type", ""))])
	quit(0)
