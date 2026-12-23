class_name LLMBackend
extends RefCounted

func is_available() -> bool:
	return false

func request_decision(_prompt: Dictionary) -> Dictionary:
	return {"ok": false, "error": "backend_not_configured"}

func request_director_actions(_prompt: Dictionary) -> Dictionary:
	return {"ok": false, "error": "backend_not_configured"}
