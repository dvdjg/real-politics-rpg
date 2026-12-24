class_name AgentDecisionCycle
extends RefCounted
## Para qué sirve: ciclo de decisión de un NPC (percibir, recuperar memoria, construir prompt, consultar backend, validar y aplicar).
## Quién la usa: simulación de mundo/UI y pruebas; se le inyecta un LLMBackend o usa el fallback por reglas.
## Necesita: CharacterProfile válido, world_context con sim_minute/available_actions/location_id y backend conforme a LLMBackend.
## Límites: no escribe la verdad objetiva; acota acciones/deltas y delega la ejecución del mundo en el host.

enum Trigger { SCHEDULED, NEED_THRESHOLD, INTERACTION, PLAN_BROKEN, DIRECTOR_NUDGE }

const MAX_ACTIONS := 8
const MAX_MEMORIES := 8
const MAX_DIALOGUE_LENGTH := 500
const MEMORY_HALF_LIFE_MINUTES := 1440.0
const EMOTION_KEYS := ["joy", "fear", "anger", "sadness", "trust"]
const NEED_KEYS := ["hunger", "rest", "social", "achievement", "control", "security"]
const RELATION_KEYS := ["trust", "affection", "familiarity", "debt", "rivalry"]

var _llm_backend: LLMBackend

func _init(llm_backend: LLMBackend = null) -> void:
	if llm_backend != null:
		_llm_backend = llm_backend
	else:
		_llm_backend = LLMBackend.new()

func run(profile: CharacterProfile, world_context: Dictionary) -> Dictionary:
	var sim_minute := int(world_context.get("sim_minute", 0))
	var actions := perceive(profile, world_context)
	var query := str(world_context.get("query", "%s %s" % [profile.current_activity, profile.hidden_agenda]))
	var memories := retrieve_memories(profile, sim_minute, query)
	var prompt := build_prompt(profile, world_context, memories, actions)
	var backend_used := "rule_based"
	var raw_decision: Dictionary = {}
	if _llm_backend.is_available():
		backend_used = "llm"
		var response := _llm_backend.request_decision(prompt)
		if bool(response.get("ok", false)):
			var response_decision: Variant = response.get("decision", {})
			if response_decision is Dictionary:
				raw_decision = response_decision
		else:
			backend_used = "rule_based_fallback"
	if raw_decision.is_empty():
		raw_decision = _fallback_decision(profile, actions)
	var decision := validate_decision(raw_decision, actions)
	apply_decision(profile, decision, world_context)
	var memory_ids: Array[String] = []
	for memory in memories:
		memory_ids.append(memory.id)
	return {
		"trigger": int(world_context.get("trigger", Trigger.SCHEDULED)),
		"backend": backend_used,
		"actions_considered": actions,
		"retrieved_memory_ids": memory_ids,
		"prompt": prompt,
		"decision": decision,
	}

func perceive(profile: CharacterProfile, world_context: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw_actions: Variant = world_context.get("available_actions", [])
	if raw_actions is Array:
		for raw_action in raw_actions:
			if result.size() >= MAX_ACTIONS:
				break
			if raw_action is Dictionary:
				var action: Dictionary = raw_action
				if str(action.get("id", "")) != "":
					result.append(action.duplicate(true))
	if result.is_empty():
		result = _default_actions(profile)
	return result

func retrieve_memories(profile: CharacterProfile, sim_minute: int, query: String) -> Array[MemoryItem]:
	var scored: Array[Dictionary] = []
	for memory in profile.memory_stream:
		var similarity := _lexical_similarity(memory.content, query)
		var score := memory.retrieval_score(sim_minute, similarity, MEMORY_HALF_LIFE_MINUTES)
		scored.append({"score": score, "memory": memory})
	scored.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	var selected: Array[MemoryItem] = []
	for entry in scored:
		if selected.size() >= MAX_MEMORIES:
			break
		var memory: MemoryItem = entry["memory"]
		memory.last_recalled_minute = sim_minute
		selected.append(memory)
	return selected

func build_prompt(profile: CharacterProfile, world_context: Dictionary, memories: Array[MemoryItem], actions: Array[Dictionary]) -> Dictionary:
	var memory_lines: Array[String] = []
	for memory in memories:
		memory_lines.append("%s (importancia %d, valencia %.2f)" % [memory.content, memory.importance, memory.emotional_valence])
	var relation_lines: Array[String] = []
	for target_id in profile.relationships:
		var raw_relation: Variant = profile.relationships[target_id]
		if raw_relation is CharacterRelation:
			var relation: CharacterRelation = raw_relation
			relation_lines.append("%s: confianza=%.0f afecto=%.0f deuda=%.0f rivalidad=%.0f" % [relation.target_id, relation.trust, relation.affection, relation.debt, relation.rivalry])
	return {
		"system": "Decide la siguiente acción del personaje como JSON. Respeta su personalidad, necesidades, recuerdos y relaciones. Elige solo una de las acciones permitidas.",
		"character": profile.get_context_summary(),
		"personality": {
			"openness": profile.personality.openness,
			"conscientiousness": profile.personality.conscientiousness,
			"extraversion": profile.personality.extraversion,
			"agreeableness": profile.personality.agreeableness,
			"neuroticism": profile.personality.neuroticism,
			"ambition": profile.personality.ambition,
			"loyalty": profile.personality.loyalty,
			"clientelism_tendency": profile.personality.clientelism_tendency,
			"impulsivity": profile.personality.impulsivity,
			"statism_axis": profile.personality.statism_axis,
		},
		"goals": {
			"short_term": profile.goals_short_term,
			"medium_term": profile.goals_medium_term,
			"frustrations": profile.frustrations,
			"future_desire": profile.future_desire,
		},
		"needs": {
			"hunger": profile.needs.hunger,
			"rest": profile.needs.rest,
			"social": profile.needs.social,
			"achievement": profile.needs.achievement,
			"control": profile.needs.control,
			"security": profile.needs.security,
		},
		"memories": memory_lines,
		"relations": relation_lines,
		"world": {
			"sim_minute": int(world_context.get("sim_minute", 0)),
			"location_id": profile.current_location_id,
			"nearby_character_ids": world_context.get("nearby_character_ids", PackedStringArray()),
			"recent_events": world_context.get("recent_events", []),
		},
		"allowed_actions": actions,
		"response_schema": {
			"action": "string, uno de allowed_actions[].id",
			"target_id": "string opcional",
			"dialogue": "string breve opcional",
			"emotion_delta": "dict opcional con joy/fear/anger/sadness/trust entre -1 y 1",
			"need_delta": "dict opcional con claves de needs entre -25 y 25",
			"relation_deltas": "array opcional de {target_id, trust, affection, familiarity, debt, rivalry}",
			"memory_summary": "string opcional",
		},
	}

func validate_decision(raw_decision: Dictionary, actions: Array[Dictionary]) -> Dictionary:
	var allowed_ids: Array[String] = []
	for action in actions:
		allowed_ids.append(str(action.get("id", "")))
	var chosen_id := str(raw_decision.get("action", ""))
	if not allowed_ids.has(chosen_id):
		chosen_id = allowed_ids[0] if not allowed_ids.is_empty() else "wait"
	var dialogue := str(raw_decision.get("dialogue", "")).strip_edges()
	if dialogue.length() > MAX_DIALOGUE_LENGTH:
		dialogue = dialogue.substr(0, MAX_DIALOGUE_LENGTH)
	return {
		"action": chosen_id,
		"target_id": str(raw_decision.get("target_id", "")),
		"dialogue": dialogue,
		"emotion_delta": _sanitize_emotion_delta(raw_decision.get("emotion_delta", {})),
		"need_delta": _sanitize_need_delta(raw_decision.get("need_delta", {})),
		"relation_deltas": _sanitize_relation_deltas(raw_decision.get("relation_deltas", [])),
		"memory_summary": str(raw_decision.get("memory_summary", "")).strip_edges(),
	}

func apply_decision(profile: CharacterProfile, decision: Dictionary, world_context: Dictionary) -> void:
	var sim_minute := int(world_context.get("sim_minute", 0))
	var emotion_delta: Dictionary = decision.get("emotion_delta", {})
	for key in EMOTION_KEYS:
		if emotion_delta.has(key):
			var current_emotion := float(profile.emotions.get(key, 0.0))
			profile.emotions[key] = clampf(current_emotion + float(emotion_delta[key]), -1.0, 1.0)
	var need_delta: Dictionary = decision.get("need_delta", {})
	if not need_delta.is_empty():
		profile.needs.hunger = clampf(profile.needs.hunger + float(need_delta.get("hunger", 0.0)), 0.0, 100.0)
		profile.needs.rest = clampf(profile.needs.rest + float(need_delta.get("rest", 0.0)), 0.0, 100.0)
		profile.needs.social = clampf(profile.needs.social + float(need_delta.get("social", 0.0)), 0.0, 100.0)
		profile.needs.achievement = clampf(profile.needs.achievement + float(need_delta.get("achievement", 0.0)), 0.0, 100.0)
		profile.needs.control = clampf(profile.needs.control + float(need_delta.get("control", 0.0)), 0.0, 100.0)
		profile.needs.security = clampf(profile.needs.security + float(need_delta.get("security", 0.0)), 0.0, 100.0)
	var relation_deltas: Array = decision.get("relation_deltas", [])
	for delta in relation_deltas:
		if not (delta is Dictionary):
			continue
		var target_id := str(delta.get("target_id", ""))
		if target_id == "":
			continue
		var relation := profile.get_or_create_relation(target_id)
		relation.trust = clampf(relation.trust + float(delta.get("trust", 0.0)), -100.0, 100.0)
		relation.affection = clampf(relation.affection + float(delta.get("affection", 0.0)), -100.0, 100.0)
		relation.familiarity = clampf(relation.familiarity + float(delta.get("familiarity", 0.0)), 0.0, 100.0)
		relation.debt = clampf(relation.debt + float(delta.get("debt", 0.0)), -100.0, 100.0)
		relation.rivalry = clampf(relation.rivalry + float(delta.get("rivalry", 0.0)), 0.0, 100.0)
		relation.last_updated_minute = sim_minute
	profile.current_location_id = str(world_context.get("location_id", profile.current_location_id))
	profile.current_activity = str(decision.get("action", profile.current_activity))
	var memory_summary := str(decision.get("memory_summary", ""))
	if memory_summary != "":
		var memory := MemoryItem.new()
		memory.id = "mem_%s_%d_%d" % [profile.id, sim_minute, profile.memory_stream.size()]
		memory.sim_minute = sim_minute
		memory.kind = "action"
		memory.content = memory_summary
		memory.importance = 3
		memory.emotional_valence = clampf(float(emotion_delta.get("joy", 0.0)) - float(emotion_delta.get("anger", 0.0)), -1.0, 1.0)
		var participants := PackedStringArray()
		var target_id := str(decision.get("target_id", ""))
		if target_id != "":
			participants.append(target_id)
		memory.participants = participants
		profile.add_memory(memory)

func _default_actions(_profile: CharacterProfile) -> Array[Dictionary]:
	return [
		{"id": "wait", "description": "Esperar y observar"},
		{"id": "work", "description": "Realizar actividad laboral"},
		{"id": "talk", "description": "Iniciar conversación con alguien cercano"},
		{"id": "rest", "description": "Descansar"},
	]

func _fallback_decision(profile: CharacterProfile, actions: Array[Dictionary]) -> Dictionary:
	var chosen := "wait"
	if not actions.is_empty():
		chosen = str(actions[0].get("id", "wait"))
	var urgent_need := profile.needs.most_urgent()
	var need_action_map := {
		"hunger": "eat",
		"rest": "rest",
		"social": "talk",
		"achievement": "work",
		"control": "work",
		"security": "wait",
	}
	var preferred := str(need_action_map.get(urgent_need, "wait"))
	for action in actions:
		if str(action.get("id", "")) == preferred:
			chosen = preferred
			break
	return {
		"action": chosen,
		"dialogue": "",
		"emotion_delta": {},
		"need_delta": {},
		"relation_deltas": [],
		"memory_summary": "",
	}

func _sanitize_emotion_delta(raw_value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not (raw_value is Dictionary):
		return result
	var raw_delta: Dictionary = raw_value
	for key in EMOTION_KEYS:
		if raw_delta.has(key) and (typeof(raw_delta[key]) == TYPE_INT or typeof(raw_delta[key]) == TYPE_FLOAT):
			result[key] = clampf(float(raw_delta[key]), -1.0, 1.0)
	return result

func _sanitize_need_delta(raw_value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not (raw_value is Dictionary):
		return result
	var raw_delta: Dictionary = raw_value
	for key in NEED_KEYS:
		if raw_delta.has(key) and (typeof(raw_delta[key]) == TYPE_INT or typeof(raw_delta[key]) == TYPE_FLOAT):
			result[key] = clampf(float(raw_delta[key]), -25.0, 25.0)
	return result

func _sanitize_relation_deltas(raw_value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not (raw_value is Array):
		return result
	for raw_delta in raw_value:
		if result.size() >= MAX_ACTIONS:
			break
		if not (raw_delta is Dictionary):
			continue
		var delta: Dictionary = raw_delta
		var target_id := str(delta.get("target_id", "")).strip_edges()
		if target_id == "":
			continue
		var sanitized: Dictionary = {"target_id": target_id}
		for key in RELATION_KEYS:
			if delta.has(key) and (typeof(delta[key]) == TYPE_INT or typeof(delta[key]) == TYPE_FLOAT):
				sanitized[key] = clampf(float(delta[key]), -25.0, 25.0)
		result.append(sanitized)
	return result

func _lexical_similarity(text: String, query: String) -> float:
	var normalized_text := text.to_lower()
	var tokens := query.to_lower().split(" ", false)
	if tokens.is_empty():
		return 0.0
	var hits := 0
	for token in tokens:
		if token.length() >= 3 and normalized_text.contains(token):
			hits += 1
	return clampf(float(hits) / float(tokens.size()), 0.0, 1.0)
