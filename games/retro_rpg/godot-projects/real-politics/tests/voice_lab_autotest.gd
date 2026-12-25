extends SceneTree
## Para qué sirve: smoke sin modelo del laboratorio de voces; valida fichas, contextos, prompts e historial/autonomía.
## Quién la usa: run_tests/CI y QA antes de abrir la UI; no llama al LLM.
## Necesita: VoiceLabEngine/VoiceLabProfiles; no requiere audio ni modelo.
## Límites: no evalúa la calidad de las respuestas del LLM ni la UI.

func _initialize() -> void:
	var engine := VoiceLabEngine.new()
	var errors: Array[String] = []
	if engine.context_ids().size() != 5:
		errors.append("contextos=%d" % engine.context_ids().size())
	for id in ["marcelino", "nieves", "roque", "amo", "modelo"]:
		var info: Dictionary = engine.profile(id)
		for field in ["name", "scene_title", "scene_description", "quest_objective", "identity", "psychology", "thoughts", "knowledge", "memories", "concerns", "relations", "environment", "habits", "voice", "rules"]:
			if not info.has(field) or str(info.get(field, "")).strip_edges() == "":
				errors.append("%s sin %s" % [id, field])
		var dossier := engine.dossier(id)
		for section in ["ESTADO ACTUAL", "IDENTIDAD", "PSICOLOGÍA", "CONOCIMIENTOS", "RECUERDOS", "RELACIONES", "HÁBITOS", "VOZ Y ESTILO"]:
			if dossier.find(section) < 0:
				errors.append("%s dossier sin %s" % [id, section])
		engine.select_context(id)
		var prompt := engine.build_chat_prompt(id, "Hola, ¿qué tal?")
		var prompt_system := str(prompt.get("system", ""))
		var prompt_user := str(prompt.get("user_prompt", ""))
		if prompt_user.find("Hola, ¿qué tal?") < 0:
			errors.append("%s prompt sin texto del jugador" % id)
		if id == "modelo":
			if prompt_system.find("asistente de IA local") < 0:
				errors.append("modelo sin instrucción de asistente")
		else:
			if prompt_system.find(str(info.get("name", ""))) < 0:
				errors.append("%s prompt sin nombre" % id)
			for section in ["FICHA Y CONTEXTO COMPLETO", "ESTADO ACTUAL", "CÓMO RESPONDER AHORA", "EJEMPLOS DE TU VOZ"]:
				if prompt_system.find(section) < 0:
					errors.append("%s prompt sin %s" % [id, section])
			if not (prompt.get("history", null) is Array):
				errors.append("%s prompt sin historial estructurado" % id)
	engine.select_context("marcelino")
	var prompt_without_history := engine.build_chat_prompt("marcelino", "Hola.")
	if str(prompt_without_history.get("system", "")).find("HISTORIAL RECIENTE") >= 0:
		errors.append("el system prompt duplica el historial")
	engine.record_exchange("marcelino", "¿Me deja pasar?", "Está bien, pase.")
	if engine.history_lines("marcelino").find("¿Me deja pasar?") < 0:
		errors.append("historial no registra el intercambio")
	var prompt_with_history := engine.build_chat_prompt("marcelino", "Gracias.")
	var structured_history: Variant = prompt_with_history.get("history", null)
	if not (structured_history is Array) or (structured_history as Array).size() != 2:
		errors.append("prompt sin historial estructurado de 2 mensajes")
	elif str((structured_history as Array)[0].get("role", "")) != "user" or str((structured_history as Array)[1].get("role", "")) != "assistant":
		errors.append("roles de historial incorrectos")
	var auto_prompt := engine.build_autonomous_prompt("marcelino")
	if str(auto_prompt.get("user_prompt", "")).find("Estado actual") < 0 or str(auto_prompt.get("system", "")).find("JSON") < 0:
		errors.append("prompt autónomo incompleto")
	var applied := engine.apply_autonomous_result("marcelino", "{\"action\":\"move\",\"location\":\"Tasca de la plaza\",\"activity\":\"tomar un café\",\"thought\":\"Voy a hablar con Roque.\",\"dialogue\":\"\"}")
	if str(applied.get("location", "")) != "Tasca de la plaza" or str(engine.state("marcelino").get("location", "")) != "Tasca de la plaza":
		errors.append("turno autónomo no actualizó ubicación")
	var applied_text := engine.apply_autonomous_result("marcelino", "action: move
location: Tasca de la plaza
activity: tomar un café
thought: Voy a hablar con Roque.
dialogue:")
	if str(applied_text.get("location", "")) != "Tasca de la plaza" or not bool(applied_text.get("parsed", false)):
		errors.append("turno autónomo no parsea líneas clave: valor")
	var open_think := String.chr(60) + "think" + String.chr(62)
	var close_think := String.chr(60) + "/think" + String.chr(62)
	var raw_think := " " + open_think + "

razonamiento privado

" + close_think + "

Hola, vecino."
	if VoiceLabEngine.strip_echo_from_text("Hola, Marcelino. ¿Qué se le ofrece?", "Buenos días. ¿Qué se le ofrece?") != "Hola, Marcelino.":
		errors.append("echo guard no recorta la frase del asistente")
	if VoiceLabEngine.strip_echo_from_text("¿Qué se le ofrece?", "Buenos días. ¿Qué se le ofrece?") != "":
		errors.append("echo guard no descarta eco completo")
	var greeting_prompt := engine.build_chat_prompt("marcelino", "Hola, Marcelino.")
	if str(greeting_prompt.get("system", "")).to_lower().find("acta") >= 0:
		errors.append("saludo contamina el prompt con acta")
	var offer_prompt := engine.build_chat_prompt("marcelino", "Hola, Marcelino. ¿Qué se le ofrece?")
	if str(offer_prompt.get("system", "")).find("ofreciéndome ayuda") < 0 or str(offer_prompt.get("system", "")).find("No repitas su pregunta") < 0:
		errors.append("escena de ofrecer ayuda sin reacción en personaje")
	var source_prompt := engine.build_chat_prompt("marcelino", "Estoy investigando lo de la fuente.")
	if str(source_prompt.get("system", "")).find("cajón 4") >= 0:
		errors.append("prompt de fuente filtra el cajón 4")
	if NativeLLMBackend.clean_free_text(raw_think) != "Hola, vecino.":
		errors.append("clean_free_text deja etiquetas de razonamiento")
	if VoiceLabEngine.strip_speaker_prefix("Marcelino", "Marcelino: Hola, vecino.") != "Hola, vecino.":
		errors.append("strip_speaker_prefix no limpia el nombre")
	if errors.is_empty():
		print("VOICE_LAB_AUTOTEST_OK profiles=5 contexts=5 dossier_sections=ok prompt=ok autonomous_move=ok")
		quit(0)
		return
	push_error("VOICE_LAB_AUTOTEST_FAIL: " + "; ".join(errors.slice(0, 6)))
	quit(1)
