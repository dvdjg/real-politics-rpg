class_name NativeLLMBackend
extends LLMBackend
## Para qué sirve: adaptador GDScript que envuelve NativeLlamaBackend (C++/GDExtension) detrás de LLMBackend.
## Quién la usa: AgentDecisionCycle/DirectorAgent cuando se configura un GGUF local con NativeLlamaBackend.
## Necesita: clase nativa NativeLlamaBackend registrada, modelo GGUF cargado y respuestas JSON parseables.
## Límites: `generate` nativo es síncrono y bloquea el hilo llamante; sin modelo devuelve ok=false y no muta estado. El prompt de decisión usa ChatML de Qwen2.5 y gramática GBNF opcional.

var context_size: int = 2048
var max_tokens: int = 192
var temperature: float = 0.0
var seed: int = 1234
var use_grammar: bool = true

var _native: Object
var _contract: Object
var _model_path: String = ""

func _init() -> void:
	if ClassDB.class_exists("NativeLlamaBackend"):
		_native = ClassDB.instantiate("NativeLlamaBackend")
	if ClassDB.class_exists("NativeDecisionContract"):
		_contract = ClassDB.instantiate("NativeDecisionContract")

func configure(model_path: String, p_context_size: int = 2048, p_max_tokens: int = 192, p_temperature: float = 0.0, p_threads: int = 0) -> bool:
	context_size = p_context_size
	max_tokens = p_max_tokens
	temperature = p_temperature
	if _native == null:
		return false
	var loaded := bool(_native.call("load_model", model_path, context_size, 0, p_threads))
	if loaded:
		_model_path = model_path
	return loaded

func is_available() -> bool:
	if _native == null:
		return false
	return bool(_native.call("is_model_loaded"))

func request_decision(prompt: Dictionary) -> Dictionary:
	if not is_available():
		return {"ok": false, "error": "native_model_not_loaded"}
	var allowed_actions := _extract_allowed_actions(prompt)
	if _contract == null or allowed_actions.is_empty():
		return {"ok": false, "error": "decision_contract_unavailable", "raw": ""}
	var chat_prompt := _format_chat_prompt(prompt, allowed_actions)
	if prompt.has("user_prompt") and prompt.has("system"):
		chat_prompt = _format_raw_chat_prompt(str(prompt.get("system", "")), str(prompt.get("user_prompt", "")))
	var grammar := _build_decision_grammar(allowed_actions) if use_grammar else ""
	var raw := str(_native.call("generate", chat_prompt, max_tokens, temperature, seed, grammar))
	var validated: Dictionary = _contract.call("validate_decision", raw, allowed_actions)
	if not bool(validated.get("ok", false)):
		if OS.get_environment("RP_LLM_DEBUG") == "1":
			print("LLM_DECISION_INVALID error=%s raw=%s native=%s grammar=%s" % [str(validated.get("error", "")), raw, str(_native.call("get_last_error")), str(_native.call("get_last_stats"))])
		return {"ok": false, "error": str(validated.get("error", "invalid_decision")), "raw": raw}
	return {"ok": true, "decision": validated.get("decision", {})}

func chat_free(system_prompt: String, user_prompt: String, p_max_tokens: int = 192, p_temperature: float = 0.3, p_seed: int = 1234, p_history: Array = []) -> Dictionary:
	if not is_available():
		return {"ok": false, "error": "native_model_not_loaded"}
	var chat_prompt := _format_raw_chat_prompt(system_prompt, user_prompt, p_history)
	var start_ms := Time.get_ticks_msec()
	var raw := str(_native.call("generate", chat_prompt, p_max_tokens, p_temperature, p_seed, ""))
	var elapsed := Time.get_ticks_msec() - start_ms
	var text := clean_free_text(raw)
	if text == "":
		return {"ok": false, "error": "empty_response", "raw": raw, "ms": elapsed, "stats": get_last_stats()}
	return {"ok": true, "text": text, "raw": raw, "ms": elapsed, "stats": get_last_stats()}

static func clean_free_text(raw: String) -> String:
	var crlf := String.chr(13) + String.chr(10)
	var text := raw.replace(crlf, String.chr(10)).replace(String.chr(13), String.chr(10))
	var open_tag := "<think>"
	var close_tag := "</think>"
	while true:
		var start := text.find(open_tag)
		if start < 0:
			break
		var finish := text.find(close_tag, start + open_tag.length())
		if finish < 0:
			text = text.substr(0, start)
			break
		text = text.substr(0, start) + text.substr(finish + close_tag.length())
	text = text.replace(open_tag, "").replace(close_tag, "")
	for marker in ["<|im_end|>", "<|endoftext|>", "<|im_start|>", "<|im_start|>assistant", "<|assistant|>", "</s>", "/no_think"]:
		text = text.replace(marker, "")
	return text.strip_edges()

func request_director_actions(prompt: Dictionary) -> Dictionary:
	if not is_available():
		return {"ok": false, "error": "native_model_not_loaded"}
	var chat_prompt := _format_director_chat_prompt(prompt)
	var grammar := _build_director_grammar(prompt) if use_grammar else ""
	var raw := str(_native.call("generate", chat_prompt, max_tokens, temperature, seed, grammar))
	var parsed := _parse_json_object(raw)
	if parsed.is_empty():
		if OS.get_environment("RP_LLM_DEBUG") == "1":
			print("LLM_DIRECTOR_INVALID raw=%s native=%s stats=%s" % [raw, str(_native.call("get_last_error")), str(_native.call("get_last_stats"))])
		return {"ok": false, "error": "invalid_json_response", "raw": raw}
	var raw_actions: Variant = parsed.get("actions", [])
	if not (raw_actions is Array):
		return {"ok": false, "error": "missing_actions_array", "raw": raw}
	return {"ok": true, "actions": raw_actions}

func get_backend_info() -> Dictionary:
	if _native == null:
		return {"compiled": false, "model_loaded": false}
	return _native.call("get_backend_info")

func get_model_path() -> String:
	return _model_path

func get_last_stats() -> Dictionary:
	if _native == null:
		return {}
	return _native.call("get_last_stats")

func cancel_generation() -> void:
	if _native != null:
		_native.call("request_cancel")

func unload_model() -> void:
	if _native != null:
		_native.call("unload_model")
	_model_path = ""

func _parse_json_object(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var first_brace := text.find("{")
	var last_brace := text.rfind("}")
	if first_brace >= 0 and last_brace > first_brace:
		text = text.substr(first_brace, last_brace - first_brace + 1)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}

func _format_director_chat_prompt(prompt: Dictionary) -> String:
	var view: Dictionary = prompt.get("world_view", {}) if prompt.get("world_view", {}) is Dictionary else {}
	var compact_characters: Array[Dictionary] = []
	var raw_characters: Variant = view.get("characters", [])
	if raw_characters is Array:
		for raw_character in raw_characters:
			if not (raw_character is Dictionary):
				continue
			var character: Dictionary = raw_character
			compact_characters.append({
				"id": str(character.get("id", "")),
				"name": str(character.get("name", "")),
				"current_activity": str(character.get("current_activity", "")),
				"most_urgent_need": str(character.get("most_urgent_need", "")),
				"short_term_goals": character.get("short_term_goals", []),
				"frustrations": character.get("frustrations", []),
				"hidden_agenda": str(character.get("hidden_agenda", "")),
			})
	var payload := {
		"task": str(prompt.get("task", "pulso")),
		"characters": compact_characters,
		"stagnant_thread_ids": view.get("stagnant_thread_ids", []),
		"recent_key_events": view.get("recent_key_events", []),
		"trigger_reason": str(view.get("trigger_reason", "")),
		"max_actions": 2,
	}
	var system_prompt := "Eres el Amo del Calabozo de una simulación social. Recibes un resumen del mundo, no el estado completo. Propón como máximo dos intervenciones justificadas para mantener vivas las tramas sin contradecir los hechos consolidados. Responde SOLO con un objeto JSON válido, sin markdown ni texto extra. Formato exacto: {\"actions\":[{\"type\":\"nudge_goal\",\"character_id\":\"<id>\",\"goal\":\"frase breve\",\"reason\":\"frase breve\",\"priority\":6}]}. Si no hace falta intervenir usa {\"actions\":[{\"type\":\"no_op\",\"reason\":\"frase breve\"}]}. Los personajes disponibles y sus ids están en el JSON del usuario."
	return "<|im_start|>system\n%s<|im_end|>\n<|im_start|>user\n%s<|im_end|>\n<|im_start|>assistant\n" % [system_prompt, JSON.stringify(payload)]

func _first_known_character_id(prompt: Dictionary) -> String:
	var view: Dictionary = prompt.get("world_view", {}) if prompt.get("world_view", {}) is Dictionary else {}
	var raw_characters: Variant = view.get("characters", [])
	if raw_characters is Array:
		for raw_character in raw_characters:
			if raw_character is Dictionary:
				var character_id := str((raw_character as Dictionary).get("id", "")).strip_edges()
				if character_id != "":
					return character_id
	return ""

func _build_director_grammar(prompt: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("root ::= " + " ".join(PackedStringArray([
		_gbnf_literal("{"),
		_gbnf_literal("\"actions\":"),
		_gbnf_literal("["),
		"action",
		_gbnf_literal("]"),
		_gbnf_literal("}"),
	])))
	var character_id := _first_known_character_id(prompt)
	if character_id != "":
		lines.append("action ::= nudge | noop")
		lines.append("nudge ::= " + " ".join(PackedStringArray([
			_gbnf_literal("{"),
			_gbnf_literal("\"type\":"),
			_gbnf_literal("\"nudge_goal\""),
			_gbnf_literal(","),
			_gbnf_literal("\"character_id\":"),
			_gbnf_literal("\"" + character_id + "\""),
			_gbnf_literal(","),
			_gbnf_literal("\"goal\":"),
			"string",
			_gbnf_literal(","),
			_gbnf_literal("\"reason\":"),
			"string",
			_gbnf_literal(","),
			_gbnf_literal("\"priority\":"),
			"digit",
			_gbnf_literal("}"),
		])))
		lines.append("noop ::= " + " ".join(PackedStringArray([
			_gbnf_literal("{"),
			_gbnf_literal("\"type\":"),
			_gbnf_literal("\"no_op\""),
			_gbnf_literal(","),
			_gbnf_literal("\"reason\":"),
			"string",
			_gbnf_literal("}"),
		])))
	else:
		lines.append("action ::= inject")
		lines.append("inject ::= " + " ".join(PackedStringArray([
			_gbnf_literal("{"),
			_gbnf_literal("\"type\":"),
			_gbnf_literal("\"inject_event\""),
			_gbnf_literal(","),
			_gbnf_literal("\"event_type\":"),
			_gbnf_literal("\"stagnation_rumor\""),
			_gbnf_literal(","),
			_gbnf_literal("\"severity\":"),
			_gbnf_literal("1"),
			_gbnf_literal(","),
			_gbnf_literal("\"reason\":"),
			"string",
			_gbnf_literal("}"),
		])))
	lines.append("string ::= " + _gbnf_literal("\"") + " [^\"]* " + _gbnf_literal("\""))
	lines.append("digit ::= " + " | ".join(PackedStringArray([
		_gbnf_literal("1"), _gbnf_literal("2"), _gbnf_literal("3"),
		_gbnf_literal("4"), _gbnf_literal("5"), _gbnf_literal("6"),
		_gbnf_literal("7"), _gbnf_literal("8"), _gbnf_literal("9"),
	])))
	return "\n".join(lines) + "\n"

func _format_raw_chat_prompt(system_prompt: String, user_prompt: String, history: Array = []) -> String:
	var effective_user := user_prompt
	var effective_system := system_prompt
	if _model_path.to_lower().contains("qwen3"):
		if not effective_system.ends_with("/no_think"):
			effective_system += " /no_think"
		if not effective_user.ends_with("/no_think"):
			effective_user += "
/no_think"
	var parts: Array[String] = ["<|im_start|>system"]
	parts.append(effective_system)
	parts.append("<|im_end|>")
	for entry in history:
		if not (entry is Dictionary):
			continue
		var role := str((entry as Dictionary).get("role", "")).strip_edges().to_lower()
		var content := str((entry as Dictionary).get("content", "")).strip_edges()
		if (role != "user" and role != "assistant") or content == "":
			continue
		parts.append("<|im_start|>" + role)
		parts.append(content)
		parts.append("<|im_end|>")
	parts.append("<|im_start|>user")
	parts.append(effective_user)
	parts.append("<|im_end|>")
	parts.append("<|im_start|>assistant")
	parts.append("")
	return "
".join(parts)

func _extract_allowed_actions(prompt: Dictionary) -> PackedStringArray:
	var allowed_actions := PackedStringArray()
	var raw_actions: Variant = prompt.get("allowed_actions", [])
	if raw_actions is Array:
		for raw_action in raw_actions:
			if raw_action is Dictionary:
				var action_id := str((raw_action as Dictionary).get("id", ""))
				if action_id != "" and not allowed_actions.has(action_id):
					allowed_actions.append(action_id)
	return allowed_actions

func _format_chat_prompt(prompt: Dictionary, allowed_actions: PackedStringArray) -> String:
	var action_list := ", ".join(allowed_actions)
	var system_prompt := "Eres un NPC de un CRPG político y eliges UNA acción. Responde SOLO con un objeto JSON válido, sin markdown ni texto extra. Acciones permitidas: %s. Formato exacto: {\"action\":\"<acción>\",\"dialogue\":\"frase breve\",\"emotion_delta\":{\"trust\":0}}. El campo action debe ser exactamente una de las acciones permitidas." % action_list
	var extra_system := str(prompt.get("system_extra", "")).strip_edges()
	if extra_system != "":
		system_prompt += " " + extra_system
	var payload := {
		"character": prompt.get("character", {}),
		"goals": prompt.get("goals", {}),
		"needs": prompt.get("needs", {}),
		"memories": prompt.get("memories", []),
		"relations": prompt.get("relations", []),
		"world": prompt.get("world", {}),
		"allowed_actions": prompt.get("allowed_actions", allowed_actions),
		"stage": prompt.get("stage", 0),
		"scene_fact": prompt.get("scene_fact", ""),
		"action_guide": prompt.get("action_guide", []),
	}
	return "<|im_start|>system\n%s<|im_end|>\n<|im_start|>user\n%s<|im_end|>\n<|im_start|>assistant\n" % [system_prompt, JSON.stringify(payload)]

func _build_decision_grammar(allowed_actions: PackedStringArray) -> String:
	var action_options := PackedStringArray()
	for action_id in allowed_actions:
		action_options.append(_gbnf_literal("\"" + action_id + "\""))
	var grammar_lines := PackedStringArray()
	grammar_lines.append("root ::= %s %s action %s %s string %s %s %s %s num %s %s" % [
		_gbnf_literal("{"),
		_gbnf_literal("\"action\":"),
		_gbnf_literal(","),
		_gbnf_literal("\"dialogue\":"),
		_gbnf_literal(","),
		_gbnf_literal("\"emotion_delta\":"),
		_gbnf_literal("{"),
		_gbnf_literal("\"trust\":"),
		_gbnf_literal("}"),
		_gbnf_literal("}"),
	])
	grammar_lines.append("action ::= " + " | ".join(action_options))
	grammar_lines.append("string ::= %s [^\"]* %s" % [_gbnf_literal("\""), _gbnf_literal("\"")])
	grammar_lines.append("num ::= %s | %s | %s" % [_gbnf_literal("0"), _gbnf_literal("1"), _gbnf_literal("-1")])
	return "\n".join(grammar_lines) + "\n"

func _gbnf_literal(text: String) -> String:
	var quote := String.chr(34)
	var backslash := String.chr(92)
	var escaped := text.replace(backslash, backslash + backslash).replace(quote, backslash + quote)
	return quote + escaped + quote
