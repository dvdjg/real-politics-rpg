extends SceneTree
## Para qué sirve: spike aislado de Fase 5; carga un GGUF con llama.cpp, hace 10 peticiones con contrato JSON y valida en C++20.
## Quién la usa: `scripts/tools/phase5_llm_spike.py` y pruebas manuales; sin modelo termina con error explícito.
## Necesita: NativeLlamaBackend, NativeDecisionContract y un GGUF accesible; en Windows la extensión debe incluir llama.cpp.
## Límites: no toca el mundo ni guarda partida; usa plantilla ChatML de Qwen2.5 y un fallback determinista si el contrato falla.

const MAX_TOKENS := 96
const CALL_COUNT := 10
const THREADS := 4
const ALLOWED_ACTIONS := ["talk", "wait", "observe"]
const CONTEXTS := [
	"El ciudadano se acerca a la puerta del ayuntamiento y te saluda.",
	"El ciudadano te pide un favor junto a la puerta cerrada.",
	"El ciudadano espera tu respuesta en silencio.",
	"El ciudadano pregunta si el ayuntamiento está abierto.",
	"El ciudadano parece nervioso y mira la puerta.",
	"El ciudadano te ofrece una disculpa por llegar tarde.",
	"El ciudadano intenta entrar sin cita previa.",
	"El ciudadano te pregunta por el horario de atención.",
	"El ciudadano espera a que le expliques el trámite.",
	"El ciudadano guarda silencio y espera tu decisión.",
]

func _initialize() -> void:
	var model_path := OS.get_environment("PHASE5_MODEL")
	if model_path.is_empty():
		push_error("PHASE5_MODEL no está definido")
		quit(1)
		return
	if not ClassDB.class_exists("NativeLlamaBackend") or not ClassDB.class_exists("NativeDecisionContract"):
		push_error("faltan clases nativas de Fase 5")
		quit(1)
		return
	var native_backend: Object = ClassDB.instantiate("NativeLlamaBackend")
	var contract: Object = ClassDB.instantiate("NativeDecisionContract")
	var load_start := Time.get_ticks_msec()
	var loaded := bool(native_backend.call("load_model", model_path, 2048, 0, THREADS))
	var load_ms := Time.get_ticks_msec() - load_start
	print("PHASE5_LOAD loaded=%s load_ms=%d threads=%d" % [str(loaded), load_ms, THREADS])
	if not loaded:
		print("PHASE5_LLM_FAIL error=load_model detail=%s" % str(native_backend.call("get_last_error")))
		quit(1)
		return
	var allowed := PackedStringArray(ALLOWED_ACTIONS)
	var grammar := FileAccess.get_file_as_string(OS.get_environment("PHASE5_GRAMMAR")) if OS.get_environment("PHASE5_GRAMMAR") != "" else ""
	print("PHASE5_GRAMMAR enabled=%s" % str(grammar != ""))
	var valid_count := 0
	var fallback_count := 0
	var total_generated := 0
	var total_prompt := 0
	var total_decode_ms := 0.0
	for index in range(CALL_COUNT):
		var prompt := _build_prompt(str(CONTEXTS[index]))
		var start_ms := Time.get_ticks_msec()
		var raw := str(native_backend.call("generate", prompt, MAX_TOKENS, 0.0, 1234 + index, grammar))
		var call_ms := Time.get_ticks_msec() - start_ms
		var stats: Dictionary = native_backend.call("get_last_stats")
		var validation: Dictionary = contract.call("validate_decision", raw, allowed)
		var valid := bool(validation.get("ok", false))
		var action := ""
		var error := ""
		if valid:
			var decision: Dictionary = validation.get("decision", {})
			action = str(decision.get("action", ""))
			valid_count += 1
		else:
			error = str(validation.get("error", "invalid_decision"))
			action = _fallback_action(index)
			fallback_count += 1
		total_generated += int(stats.get("generated_tokens", 0))
		total_prompt += int(stats.get("prompt_tokens", 0))
		total_decode_ms += float(stats.get("decode_ms", 0.0))
		print("PHASE5_CALL index=%d valid=%s action=%s error=%s call_ms=%d prompt_tokens=%d generated_tokens=%d tps=%.2f raw=%s" % [
			index + 1,
			str(valid),
			action,
			error,
			call_ms,
			int(stats.get("prompt_tokens", 0)),
			int(stats.get("generated_tokens", 0)),
			float(stats.get("tokens_per_s", 0.0)),
			raw.strip_edges().substr(0, 180),
		])
		if raw.is_empty():
			print("PHASE5_NATIVE_ERROR %s" % str(native_backend.call("get_last_error")))
	native_backend.call("unload_model")
	var unloaded := not bool(native_backend.call("is_model_loaded"))
	var average_tps := 0.0
	if total_decode_ms > 0.0 and total_generated > 0:
		average_tps = float(total_generated) * 1000.0 / total_decode_ms
	print("PHASE5_LLM_OK calls=%d valid=%d fallbacks=%d prompt_tokens=%d generated_tokens=%d decode_ms=%.1f tokens_per_s=%.2f load_ms=%d" % [
		CALL_COUNT,
		valid_count,
		fallback_count,
		total_prompt,
		total_generated,
		total_decode_ms,
		average_tps,
		load_ms,
	])
	print("PHASE5_UNLOAD_OK unloaded=%s" % str(unloaded))
	quit(0 if valid_count + fallback_count == CALL_COUNT and unloaded else 1)

func _build_prompt(context: String) -> String:
	var system_prompt := "Eres Marcelino, conserje del ayuntamiento en un CRPG político. Debes elegir UNA sola acción para responder al ciudadano. Responde SOLO con un objeto JSON válido, sin markdown ni texto extra. Formato exacto: {\"action\":\"talk\",\"dialogue\":\"frase breve\",\"emotion_delta\":{\"trust\":0}}. El campo action debe ser exactamente uno de: talk, wait, observe."
	var user_prompt := "Situación: %s\nAcciones permitidas: talk, wait, observe.\nElige exactamente una acción y responde con el objeto JSON." % context
	return "<|im_start|>system\n%s<|im_end|>\n<|im_start|>user\n%s<|im_end|>\n<|im_start|>assistant\n" % [system_prompt, user_prompt]

func _fallback_action(index: int) -> String:
	var preferred: Array[String] = ["talk", "talk", "wait", "talk", "observe", "talk", "wait", "observe", "talk", "observe"]
	return preferred[index % preferred.size()]
