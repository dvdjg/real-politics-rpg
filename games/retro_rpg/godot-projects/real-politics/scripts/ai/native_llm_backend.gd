class_name NativeLLMBackend
extends LLMBackend
## Para qué sirve: adaptador GDScript que envuelve NativeLlamaBackend (C++/GDExtension) detrás de LLMBackend.
## Quién la usa: AgentDecisionCycle/DirectorAgent cuando se configura un GGUF local con NativeLlamaBackend.
## Necesita: clase nativa NativeLlamaBackend registrada, modelo GGUF cargado y respuestas JSON parseables.
## Límites: `generate` nativo es síncrono y bloquea el hilo llamante; sin modelo devuelve ok=false y no muta estado.

var context_size: int = 2048
var max_tokens: int = 192
var temperature: float = 0.0
var seed: int = 1234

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
	var prompt_text := JSON.stringify(prompt)
	var raw := str(_native.call("generate", prompt_text, max_tokens, temperature, seed))
	var allowed_actions := PackedStringArray()
	var raw_actions: Variant = prompt.get("allowed_actions", [])
	if raw_actions is Array:
		for raw_action in raw_actions:
			if raw_action is Dictionary:
				var action_id := str((raw_action as Dictionary).get("id", ""))
				if action_id != "":
					allowed_actions.append(action_id)
	if _contract == null or allowed_actions.is_empty():
		return {"ok": false, "error": "decision_contract_unavailable", "raw": raw}
	var validated: Dictionary = _contract.call("validate_decision", raw, allowed_actions)
	if not bool(validated.get("ok", false)):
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
