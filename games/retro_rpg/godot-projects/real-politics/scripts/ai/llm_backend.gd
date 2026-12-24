class_name LLMBackend
extends RefCounted
## Para qué sirve: interfaz base de backend LLM (disponibilidad, decisión de agente y acciones del director).
## Quién la usa: AgentDecisionCycle, DirectorAgent y adaptadores como NativeLLMBackend.
## Necesita: implementaciones que devuelvan los diccionarios {ok, decision} o {ok, actions} esperados.
## Límites: la implementación base no genera texto; devuelve ok=false para activar el fallback por reglas.

func is_available() -> bool:
	return false

func request_decision(_prompt: Dictionary) -> Dictionary:
	return {"ok": false, "error": "backend_not_configured"}

func request_director_actions(_prompt: Dictionary) -> Dictionary:
	return {"ok": false, "error": "backend_not_configured"}
