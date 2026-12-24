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
	var grammar := _build_decision_grammar(allowed_actions) if use_grammar else ""
	var raw := str(_native.call("generate", chat_prompt, max_tokens, temperature, seed, grammar))
	var validated: Dictionary = _contract.call("validate_decision", raw, allowed_actions)
	if not bool(validated.get("ok", false)):
		if OS.get_environment("RP_LLM_DEBUG") == "1":
			print("LLM_DECISION_INVALID error=%s raw=%s native=%s grammar=%s" % [str(validated.get("error", "")), raw, str(_native.call("get_last_error")), str(_native.call("get_last_stats"))])
		return {"ok": false, "error": str(validated.get("error", "invalid_decision")), "raw": raw}
	return {"ok": true, "decision": validated.get("decision", {})}

func request_director_actions(prompt: Dictionary) -> Dictionary:
	if not is_available():
		return {"ok": false, "error": "native_model_not_loaded"}
	var prompt_text := JSON.stringify(prompt)
	var raw := str(_native.call("generate", prompt_text, max_tokens, temperature, seed))
	var parsed := _parse_json_object(raw)
	if parsed.is_empty():
		return {"ok": false, "error": "invalid_json_response", "raw": raw}
	var raw_actions: Variant = parsed.get("actions", [])
	var actions: Array = raw_actions if raw_actions is Array else []
	return {"ok": true, "actions": actions}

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
	var payload := {
		"character": prompt.get("character", {}),
		"goals": prompt.get("goals", {}),
		"needs": prompt.get("needs", {}),
		"memories": prompt.get("memories", []),
		"relations": prompt.get("relations", []),
		"world": prompt.get("world", {}),
		"allowed_actions": allowed_actions,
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
