class_name DirectorAgent
extends RefCounted
## Para qué sirve: meta-agente Amo del Calabozo que resume el mundo, detecta estancamiento y propone intervenciones narrativas acotadas.
## Quién la usa: orquestador de simulación (aplica las acciones validadas) y pruebas de la Fase 2.
## Necesita: world_state (threads, focus_character_ids, player_context, recent_key_events), perfiles y backend LLM opcional.
## Límites: no muta directamente el mundo ni el timeline objetivo; máximo 2 acciones por tick, todas validadas por lista blanca.

const ACTION_INJECT_EVENT := "inject_event"
const ACTION_NUDGE_GOAL := "nudge_goal"
const ACTION_REWRITE_SEED := "rewrite_seed"
const ACTION_INTRODUCE_CHARACTER := "introduce_character"
const ACTION_ADAPT_CHARACTER := "adapt_character"
const ACTION_FORCE_ENCOUNTER := "force_encounter"
const ACTION_ADJUST_PARAMETER := "adjust_parameter"
const ACTION_NOOP := "no_op"
const ALLOWED_ACTIONS := [
	ACTION_INJECT_EVENT,
	ACTION_NUDGE_GOAL,
	ACTION_REWRITE_SEED,
	ACTION_INTRODUCE_CHARACTER,
	ACTION_ADAPT_CHARACTER,
	ACTION_FORCE_ENCOUNTER,
	ACTION_ADJUST_PARAMETER,
	ACTION_NOOP,
]
const ALLOWED_PARAMETERS := [
	"openness", "conscientiousness", "extraversion", "agreeableness", "neuroticism",
	"ambition", "loyalty", "clientelism_tendency", "impulsivity", "statism_axis",
	"hunger", "rest", "social", "achievement", "control", "security",
	"joy", "fear", "anger", "sadness", "trust",
]
const MAX_ACTIONS_PER_TICK := 2
const MAX_CHARACTER_SUMMARIES := 12
const MAX_RECENT_EVENTS := 10
const MAX_PATCH_LENGTH := 400
const MAX_SEED_SUMMARY_LENGTH := 1200
const MAX_REASON_LENGTH := 300

var pulse_interval_sim_minutes: int = 60
var deep_review_interval_sim_minutes: int = 360
var stagnation_threshold_sim_minutes: int = 240
var last_pulse_sim_minute: int = -1000000000
var last_deep_review_sim_minute: int = -1000000000
var intervention_log: Array[Dictionary] = []
var _llm_backend: LLMBackend

func _init(llm_backend: LLMBackend = null) -> void:
	if llm_backend != null:
		_llm_backend = llm_backend
	else:
		_llm_backend = LLMBackend.new()

func collect_view(sim_minute: int, world_state: Dictionary, profiles: Array) -> Dictionary:
	var thread_summaries: Array[Dictionary] = []
	var stagnant_thread_ids: Array[String] = []
	var raw_threads: Variant = world_state.get("threads", [])
	if raw_threads is Array:
		for raw_thread in raw_threads:
			if not (raw_thread is Dictionary):
				continue
			var thread: Dictionary = (raw_thread as Dictionary).duplicate(true)
			var last_advanced := int(thread.get("last_advanced_minute", sim_minute))
			var inactive_minutes := maxi(0, sim_minute - last_advanced)
			thread["inactive_minutes"] = inactive_minutes
			thread_summaries.append(thread)
			var status := str(thread.get("status", "active"))
			if status == "active" and inactive_minutes >= stagnation_threshold_sim_minutes:
				stagnant_thread_ids.append(str(thread.get("id", "")))
	var character_summaries: Array[Dictionary] = []
	var focus_ids := _to_string_array(world_state.get("focus_character_ids", []))
	for raw_profile in profiles:
		if character_summaries.size() >= MAX_CHARACTER_SUMMARIES:
			break
		if not (raw_profile is CharacterProfile):
			continue
		var profile: CharacterProfile = raw_profile
		if not focus_ids.is_empty() and not focus_ids.has(profile.id):
			continue
		character_summaries.append(_summarize_character(profile))
	var recent_events: Array = []
	var raw_events: Variant = world_state.get("recent_key_events", [])
	if raw_events is Array:
		for index in range(raw_events.size()):
			if index >= MAX_RECENT_EVENTS:
				break
			recent_events.append(raw_events[index])
	var pulse_due := sim_minute - last_pulse_sim_minute >= pulse_interval_sim_minutes
	var deep_review_due := sim_minute - last_deep_review_sim_minute >= deep_review_interval_sim_minutes
	return {
		"sim_minute": sim_minute,
		"chapter_id": str(world_state.get("chapter_id", "")),
		"threads": thread_summaries,
		"stagnant_thread_ids": stagnant_thread_ids,
		"characters": character_summaries,
		"recent_key_events": recent_events,
		"player_context": world_state.get("player_context", {}),
		"trigger_reason": str(world_state.get("trigger_reason", "")),
		"cadence": {
			"pulse_due": pulse_due,
			"deep_review_due": deep_review_due,
		},
	}

func run_tick(sim_minute: int, world_state: Dictionary, profiles: Array) -> Dictionary:
	var view := collect_view(sim_minute, world_state, profiles)
	var cadence: Dictionary = view.get("cadence", {})
	var pulse_due := bool(cadence.get("pulse_due", false))
	var deep_review_due := bool(cadence.get("deep_review_due", false))
	var trigger_reason := str(view.get("trigger_reason", ""))
	var stagnation_detected := not (view.get("stagnant_thread_ids", []) as Array).is_empty()
	if not (pulse_due or deep_review_due or stagnation_detected or trigger_reason != ""):
		return {"acted": false, "view": view, "actions": [], "backend": "none"}
	if pulse_due:
		last_pulse_sim_minute = sim_minute
	if deep_review_due:
		last_deep_review_sim_minute = sim_minute
	var prompt := build_prompt(view, deep_review_due)
	var backend_used := "rule_based_noop"
	var raw_actions: Array = []
	if _llm_backend.is_available():
		backend_used = "llm"
		var response := _llm_backend.request_director_actions(prompt)
		if bool(response.get("ok", false)):
			var response_actions: Variant = response.get("actions", [])
			if response_actions is Array:
				raw_actions = response_actions
		else:
			backend_used = "rule_based_fallback"
	var accepted_actions := validate_actions(raw_actions, view)
	if accepted_actions.is_empty() and stagnation_detected:
		var fallback_action := _fallback_stagnation_action(view)
		var fallback_actions := validate_actions([fallback_action], view)
		if not fallback_actions.is_empty():
			accepted_actions = fallback_actions
			backend_used = "rule_based_fallback"
	var record := {
		"sim_minute": sim_minute,
		"actions": accepted_actions,
		"backend": backend_used,
		"deep_review": deep_review_due,
		"trigger_reason": trigger_reason,
	}
	intervention_log.append(record)
	return {
		"acted": true,
		"view": view,
		"prompt": prompt,
		"actions": accepted_actions,
		"backend": backend_used,
	}

func _fallback_stagnation_action(view: Dictionary) -> Dictionary:
	var characters_value: Variant = view.get("characters", [])
	if characters_value is Array:
		for raw_character in characters_value:
			if raw_character is Dictionary:
				var character_id := str((raw_character as Dictionary).get("id", ""))
				if character_id != "":
					return {
						"type": ACTION_NUDGE_GOAL,
						"character_id": character_id,
						"goal": "Investigar el estancamiento de la trama y buscar una salida",
						"priority": 6,
						"duration_minutes": 60,
						"reason": "Hilo estancado detectado por el fallback determinista del Amo del Calabozo",
					}
	return {
		"type": ACTION_INJECT_EVENT,
		"event_type": "stagnation_rumor",
		"target_ids": [],
		"severity": 1,
		"payload": {"source": "director_rule_fallback"},
		"duration_minutes": 30,
		"reason": "Hilo estancado detectado por el fallback determinista del Amo del Calabozo",
	}

func build_prompt(view: Dictionary, deep_review: bool) -> Dictionary:
	return {
		"system": "Eres el Amo del Calabozo de una simulación social. Recibes un resumen del mundo, no el estado completo. Propón como máximo dos intervenciones justificadas para mantener vivas las tramas sin contradecir los hechos consolidados. Responde solo con JSON válido.",
		"task": "revision_profunda" if deep_review else "pulso",
		"world_view": view,
		"allowed_actions": ALLOWED_ACTIONS,
		"limits": {
			"max_actions": MAX_ACTIONS_PER_TICK,
			"max_patch_length": MAX_PATCH_LENGTH,
			"max_seed_summary_length": MAX_SEED_SUMMARY_LENGTH,
		},
		"response_schema": {
			"actions": [
				{
					"type": "uno de allowed_actions",
					"reason": "motivo breve",
					"target_ids": "lista opcional de personajes",
					"event_type": "para inject_event",
					"character_id": "para nudge_goal, rewrite_seed, adapt_character, adjust_parameter",
					"goal": "para nudge_goal",
					"patch": "para rewrite_seed o adapt_character",
					"character_seed": "para introduce_character",
					"character_ids": "para force_encounter",
					"location_id": "para force_encounter",
					"parameter": "para adjust_parameter",
					"value": "numero para adjust_parameter",
					"duration_minutes": "duracion opcional de la intervencion",
				},
			],
		},
	}

func validate_actions(raw_actions: Array, view: Dictionary) -> Array[Dictionary]:
	var accepted: Array[Dictionary] = []
	var known_character_ids: Array[String] = []
	var raw_characters: Variant = view.get("characters", [])
	if raw_characters is Array:
		for raw_character in raw_characters:
			if raw_character is Dictionary:
				known_character_ids.append(str((raw_character as Dictionary).get("id", "")))
	for raw_action in raw_actions:
		if accepted.size() >= MAX_ACTIONS_PER_TICK:
			break
		if not (raw_action is Dictionary):
			continue
		var action: Dictionary = (raw_action as Dictionary).duplicate(true)
		var action_type := str(action.get("type", ""))
		if not ALLOWED_ACTIONS.has(action_type):
			continue
		var validated := _validate_action(action_type, action, known_character_ids)
		if not validated.is_empty():
			accepted.append(validated)
	return accepted

func _summarize_character(profile: CharacterProfile) -> Dictionary:
	var last_memory := ""
	if not profile.memory_stream.is_empty():
		last_memory = profile.memory_stream[profile.memory_stream.size() - 1].content
	var active_goals: Array[String] = []
	for goal in profile.goals_short_term:
		active_goals.append(goal)
		if active_goals.size() >= 3:
			break
	return {
		"id": profile.id,
		"name": profile.display_name,
		"location_id": profile.current_location_id,
		"current_activity": profile.current_activity,
		"emotions": profile.emotions.duplicate(true),
		"most_urgent_need": profile.needs.most_urgent(),
		"frustrations": profile.frustrations,
		"short_term_goals": active_goals,
		"hidden_agenda": profile.hidden_agenda,
		"seed_version": profile.seed_version,
		"last_memory": last_memory,
	}

func _validate_action(action_type: String, action: Dictionary, known_ids: Array[String]) -> Dictionary:
	var reason := _truncate(str(action.get("reason", "")).strip_edges(), MAX_REASON_LENGTH)
	match action_type:
		ACTION_INJECT_EVENT:
			var event_type := str(action.get("event_type", "")).strip_edges()
			if event_type == "":
				return {}
			return {
				"type": action_type,
				"event_type": event_type,
				"target_ids": _sanitize_ids(action.get("target_ids", []), known_ids, true),
				"severity": clampi(int(action.get("severity", 1)), 0, 3),
				"payload": action.get("payload", {}),
				"duration_minutes": maxi(0, int(action.get("duration_minutes", 0))),
				"reason": reason,
			}
		ACTION_NUDGE_GOAL:
			var character_id := str(action.get("character_id", ""))
			var goal := _truncate(str(action.get("goal", "")).strip_edges(), MAX_PATCH_LENGTH)
			if not known_ids.has(character_id) or goal == "":
				return {}
			return {
				"type": action_type,
				"character_id": character_id,
				"goal": goal,
				"priority": clampi(int(action.get("priority", 5)), 1, 10),
				"duration_minutes": maxi(0, int(action.get("duration_minutes", 0))),
				"reason": reason,
			}
		ACTION_REWRITE_SEED:
			var character_id := str(action.get("character_id", ""))
			var patch := _truncate(str(action.get("patch", "")).strip_edges(), MAX_PATCH_LENGTH)
			if not known_ids.has(character_id) or patch == "":
				return {}
			return {
				"type": action_type,
				"character_id": character_id,
				"patch": patch,
				"preserve_objective_history": true,
				"reason": reason,
			}
		ACTION_INTRODUCE_CHARACTER:
			var raw_seed: Variant = action.get("character_seed", {})
			if not (raw_seed is Dictionary):
				return {}
			var seed: Dictionary = (raw_seed as Dictionary).duplicate(true)
			var seed_id := str(seed.get("id", "")).strip_edges()
			var seed_name := str(seed.get("name", seed.get("display_name", ""))).strip_edges()
			if seed_id == "" or seed_name == "" or str(seed.get("seed_narrative", "")) == "":
				return {}
			seed["id"] = seed_id
			seed["name"] = seed_name
			seed["seed_narrative"] = _truncate(str(seed.get("seed_narrative", "")), MAX_SEED_SUMMARY_LENGTH)
			return {
				"type": action_type,
				"character_seed": seed,
				"location_id": str(action.get("location_id", "")),
				"reason": reason,
			}
		ACTION_ADAPT_CHARACTER:
			var character_id := str(action.get("character_id", ""))
			var raw_changes: Variant = action.get("changes", action.get("patch", {}))
			if not known_ids.has(character_id):
				return {}
			if raw_changes is Dictionary:
				if (raw_changes as Dictionary).is_empty():
					return {}
				return {
					"type": action_type,
					"character_id": character_id,
					"changes": (raw_changes as Dictionary).duplicate(true),
					"reason": reason,
				}
			var patch := _truncate(str(raw_changes).strip_edges(), MAX_PATCH_LENGTH)
			if patch == "":
				return {}
			return {
				"type": action_type,
				"character_id": character_id,
				"patch": patch,
				"reason": reason,
			}
		ACTION_FORCE_ENCOUNTER:
			var character_ids := _sanitize_ids(action.get("character_ids", []), known_ids, true)
			var location_id := str(action.get("location_id", "")).strip_edges()
			if character_ids.size() < 2 or location_id == "":
				return {}
			return {
				"type": action_type,
				"character_ids": character_ids,
				"location_id": location_id,
				"duration_minutes": maxi(1, int(action.get("duration_minutes", 30))),
				"reason": reason,
			}
		ACTION_ADJUST_PARAMETER:
			var character_id := str(action.get("character_id", ""))
			var parameter := str(action.get("parameter", ""))
			if not known_ids.has(character_id) or not ALLOWED_PARAMETERS.has(parameter):
				return {}
			var raw_value: Variant = action.get("value", null)
			if not (typeof(raw_value) == TYPE_INT or typeof(raw_value) == TYPE_FLOAT):
				return {}
			return {
				"type": action_type,
				"character_id": character_id,
				"parameter": parameter,
				"value": clampf(float(raw_value), -100.0, 100.0),
				"duration_minutes": clampi(int(action.get("duration_minutes", 60)), 1, 10080),
				"reason": reason,
			}
		ACTION_NOOP:
			return {"type": action_type, "reason": reason}
	return {}

func _sanitize_ids(raw_value: Variant, known_ids: Array[String], require_known: bool) -> Array[String]:
	var result: Array[String] = []
	var candidates := _to_string_array(raw_value)
	for candidate in candidates:
		if require_known and not known_ids.has(candidate):
			continue
		if not result.has(candidate):
			result.append(candidate)
	return result

func _to_string_array(raw_value: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw_value is Array or raw_value is PackedStringArray:
		for item in raw_value:
			var text := str(item).strip_edges()
			if text != "":
				result.append(text)
	return result

func _truncate(text: String, max_length: int) -> String:
	if text.length() <= max_length:
		return text
	return text.substr(0, max_length)
