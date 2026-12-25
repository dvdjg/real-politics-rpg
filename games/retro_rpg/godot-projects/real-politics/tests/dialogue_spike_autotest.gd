extends SceneTree
## Para qué sirve: smoke sin LLM del spike de diálogo clásico; valida grafo, variantes autorales, repetición, propuesta ADC, validación y reinicio.
## Quién la usa: run_tests/CI y QA antes de abrir la UI; no requiere modelo ni audio.
## Necesita: DialogueSpikeEngine.
## Límites: no evalúa la UI ni la calidad del LLM; la propuesta ADC se simula con JSON válido e inválido.

func _initialize() -> void:
	var engine := DialogueSpikeEngine.new()
	var errors: Array[String] = []
	var choices := engine.available_options()
	if choices.size() != 6:
		errors.append("opciones=%d" % choices.size())
	if engine.intro_line().strip_edges() == "" or engine.scene_title().strip_edges() == "":
		errors.append("intro/escena vacías")
	for id in ["saludo", "fuente", "acta", "amigo", "soborno", "salir"]:
		if not engine.options.has(id):
			errors.append("falta opción %s" % id)
			continue
		var option: Dictionary = engine.options[id]
		if str(option.get("label", "")).strip_edges() == "" or str(option.get("reply", "")).strip_edges() == "":
			errors.append("%s sin label/reply" % id)
		if (option.get("label_variants", []) as Array).is_empty() or (option.get("reply_variants", []) as Array).is_empty():
			errors.append("%s sin variantes autorales" % id)
		for kind in ["label", "reply"]:
			var texts: Array = [str(option.get(kind, ""))]
			texts.append_array(option.get(kind + "_variants", []))
			for text in texts:
				var lower := str(text).to_lower()
				for banned in ["asistente", "en qué puedo ayudarte", "cómo puedo ayudarte", "lo siento", "no puedo responder", "prompt", "ficha"]:
					if lower.find(banned) >= 0:
						errors.append("%s %s usa fórmula prohibida: %s" % [id, kind, banned])
				if str(text).length() < 8 or str(text).length() > 240:
					errors.append("%s %s longitud rara" % [id, kind])
	var first := engine.choose_option("saludo")
	if first.is_empty() or not bool(engine.flags.get("auditor", false)):
		errors.append("saludo no activa flag auditor")
	if str(first.get("player_text", "")) == "" or str(first.get("npc_text", "")) == "":
		errors.append("saludo sin textos")
	var fuente_1 := engine.choose_option("fuente")
	var fuente_2 := engine.choose_option("fuente")
	if bool(fuente_1.get("repeat", true)) or not bool(fuente_2.get("repeat", false)):
		errors.append("repetición mal detectada")
	if str(fuente_1.get("player_text", "")) == str(fuente_2.get("player_text", "")):
		errors.append("etiqueta repetida no varía")
	if str(fuente_1.get("npc_text", "")) == str(fuente_2.get("npc_text", "")):
		errors.append("respuesta repetida no varía")
	var payload := engine.build_adc_payload()
	if not payload.has("repeat_risk") or not payload.has("recent_events") or not payload.has("available_options"):
		errors.append("payload ADC incompleto")
	var risky_ids: Array = []
	for item in payload.get("repeat_risk", []):
		if item is Dictionary:
			risky_ids.append(str(item.get("option_id", "")))
	if not risky_ids.has("fuente"):
		errors.append("payload ADC sin riesgo de repetición de fuente")
	if JSON.stringify(payload).length() < 80:
		errors.append("payload ADC no serializable")
	var proposal := {
		"observation": "El jugador insiste en la fuente y Marcelino responde con evasivas; conviene variar el chiste sin cambiar el efecto.",
		"variants": [{
			"option_id": "fuente",
			"label": "¿Y esa fuente existe o es solo un rumor con presupuesto?",
			"reply": "¿La fuente? Es el único monumento que da sombra sin estar construido. ¿Qué acta busca?",
		}],
	}
	var applied := engine.apply_adc_proposal(proposal)
	if int(applied.get("applied", 0)) != 2 or engine.adc_variant_count() != 2:
		errors.append("propuesta ADC válida no aplicada: %s" % str(applied))
	if engine.last_observation().find("insiste en la fuente") < 0:
		errors.append("observación ADC no guardada")
	var fuente_3 := engine.choose_option("fuente")
	if not bool(fuente_3.get("used_adc_label", false)) or not bool(fuente_3.get("used_adc_reply", false)):
		errors.append("tercera visita no usa variante ADC")
	if str(fuente_3.get("player_text", "")) != "¿Y esa fuente existe o es solo un rumor con presupuesto?":
		errors.append("label ADC no coincide")
	if str(fuente_3.get("npc_text", "")) != "¿La fuente? Es el único monumento que da sombra sin estar construido. ¿Qué acta busca?":
		errors.append("reply ADC no coincide")
	var invalid := engine.apply_adc_proposal({
		"observation": "Lo siento, como asistente no puedo responder a eso.",
		"variants": [
			{"option_id": "inventada", "label": "Texto inventado", "reply": "Respuesta inventada"},
			{"option_id": "acta", "label": "¿Me da el acta, por favor?", "reply": "Lo siento, no puedo responder a esa pregunta."},
			{"option_id": "fuente", "label": "¿Y esa fuente existe o es solo un rumor con presupuesto?", "reply": "¿La fuente? Es el único monumento que da sombra sin estar construido. ¿Qué acta busca?"},
		],
	})
	if int(invalid.get("applied", 1)) != 0 or engine.last_observation().find("insiste en la fuente") < 0:
		errors.append("propuesta ADC inválida no rechazada: %s" % str(invalid))
	engine.choose_option("salir")
	if not engine.ended:
		errors.append("salir no termina la escena")
	if not engine.choose_option("fuente").is_empty():
		errors.append("se puede elegir tras terminar")
	engine.restart()
	if engine.ended or engine.turn_count != 0 or engine.adc_variant_count() != 0 or not engine.flags.is_empty():
		errors.append("restart no limpia estado")
	if errors.is_empty():
		print("DIALOGUE_SPIKE_AUTOTEST_OK options=6 variants=ok repeat=ok adc_apply=ok adc_reject=ok restart=ok")
		quit(0)
		return
	push_error("DIALOGUE_SPIKE_AUTOTEST_FAIL: " + "; ".join(errors.slice(0, 8)))
	quit(1)
