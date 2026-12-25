extends SceneTree
## Para qué sirve: smoke sin LLM de la quest «El acta fuera de sitio»; valida grafo multi-NPC, flags, reescrituras, staging de objeto/NPC, careo, rechazo de propuestas inválidas y reinicio.
## Quién la usa: run_tests/CI y QA antes de abrir la UI; no requiere modelo ni audio.
## Necesita: DialogueSpikeEngine.
## Límites: no evalúa la UI ni la calidad del texto generado por el LLM; las propuestas ADC se simulan con JSON válido e inválido.

func _initialize() -> void:
	var errors: Array[String] = []
	_test_quest(errors)
	_test_rewrites(errors)
	_test_staging(errors)
	_test_invalid_proposals(errors)
	_test_restart(errors)
	if errors.is_empty():
		print("DIALOGUE_SPIKE_AUTOTEST_OK npcs=3 quest=ok repeat=ok rewrites=ok staging=ok invalid=ok restart=ok")
		quit(0)
		return
	push_error("DIALOGUE_SPIKE_AUTOTEST_FAIL: " + "; ".join(errors.slice(0, 8)))
	quit(1)

func _test_quest(errors: Array[String]) -> void:
	var engine := DialogueSpikeEngine.new()
	if engine.location_name() != "Puerta del ayuntamiento" or engine.npcs_here() != ["marcelino"]:
		errors.append("estado inicial incorrecto")
	_assert_witty(engine, errors)
	var start_keys: Array[String] = []
	for item in engine.available_options():
		start_keys.append(str(item.get("id", "")))
	for expected in ["marcelino:m_presentarse", "marcelino:m_pedir_acta", "travel:contratacion", "travel:tasca"]:
		if not start_keys.has(expected):
			errors.append("falta opción inicial %s" % expected)
	var first := engine.choose_option("marcelino:m_presentarse")
	if str(first.get("player_text", "")) == "" or str(first.get("npc_text", "")) == "":
		errors.append("respuesta inicial vacía")
	if not bool(engine.flags.get("auditor", false)) or not bool(engine.flags.get("acta_desaparecida", false)):
		errors.append("presentarse no activa flags")
	engine.choose_option("travel:contratacion")
	if engine.location_name() != "Despacho de Contratación" or engine.npcs_here() != ["nieves"]:
		errors.append("viaje a Contratación falla")
	engine.choose_option("nieves:n_preguntar_acta")
	if not bool(engine.flags.get("nieves_defensiva", false)):
		errors.append("Nieves no registra defensiva")
	engine.choose_option("nieves:n_presentar_factura")
	if not bool(engine.flags.get("declaracion_nieves", false)) or not bool(engine.flags.get("pista_roque", false)):
		errors.append("factura no desbloquea pista de Roque")
	engine.choose_option("travel:tasca")
	if engine.npcs_here() != ["roque"]:
		errors.append("viaje a tasca falla")
	var truck := engine.choose_option("roque:r_preguntar_camion")
	if truck.is_empty() or not bool(engine.flags.get("testimonio_roque", false)):
		errors.append("Roque no confirma el camión con pista_roque")
	engine.choose_option("travel:puerta")
	var return_key := "marcelino:m_volver_con_pruebas"
	var has_return := false
	for item in engine.available_options():
		if str(item.get("id", "")) == return_key:
			has_return = true
	if not has_return:
		errors.append("no aparece volver con pruebas")
	var returned := engine.choose_option(return_key)
	if returned.is_empty() or not bool(engine.flags.get("marcelino_confirma_entrega", false)):
		errors.append("Marcelino no confirma la entrega")
	var final_keys: Array[String] = []
	for item in engine.available_options():
		final_keys.append(str(item.get("id", "")))
	for expected in ["marcelino:m_final_denunciar", "marcelino:m_final_negociar", "marcelino:m_final_publicar"]:
		if not final_keys.has(expected):
			errors.append("falta final %s" % expected)
	engine.choose_option("marcelino:m_final_denunciar")
	if not engine.ended or not bool(engine.flags.get("final_denuncia", false)):
		errors.append("final denuncia no termina la escena")
	if not engine.choose_option("marcelino:m_final_negociar").is_empty():
		errors.append("se puede elegir tras terminar")

func _test_rewrites(errors: Array[String]) -> void:
	var engine := DialogueSpikeEngine.new()
	engine.choose_option("marcelino:m_pedir_acta")
	engine.choose_option("travel:contratacion")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.choose_option("travel:tasca")
	engine.choose_option("roque:r_saludo")
	var payload := engine.build_adc_payload()
	var risky_npcs: Dictionary = {}
	for item in payload.get("repeat_risk", []):
		if item is Dictionary:
			risky_npcs[str(item.get("npc_id", ""))] = true
	for npc_id in ["marcelino", "nieves", "roque"]:
		if not risky_npcs.has(npc_id):
			errors.append("repeat_risk sin %s" % npc_id)
	var proposal := {
		"obj": "ignorado",
		"rewrites": [
			{"npc_id": "marcelino", "option_id": "m_pedir_acta", "label": "¿Puedo ver el acta de la fuente, por favor?", "reply": "El cajón 4 está vacío. Pídale el acta a Nieves, en Contratación."},
			{"npc_id": "nieves", "option_id": "n_preguntar_acta", "label": "Si el acta no está en el archivo, ¿quién la tiene?", "reply": "Le insisto: el expediente está tramitado. Si el acta no aparece en el archivo, no es un asunto de mi departamento."},
			{"npc_id": "roque", "option_id": "r_saludo", "label": "Buenas. ¿Qué se cuenta esta semana por la tasca?", "reply": "Lo de siempre: gente que entra, gente que sale y nadie que paga a tiempo. ¿Qué va a tomar?"},
		],
	}
	var applied := engine.apply_adc_proposal(proposal)
	if int(applied.get("applied", 0)) < 6 or engine.adc_variant_count() < 6:
		errors.append("reescrituras multi-NPC no aplicadas: %s" % str(applied))
	engine.choose_option("travel:puerta")
	var marcelino_again := engine.choose_option("marcelino:m_pedir_acta")
	if not bool(marcelino_again.get("used_adc_label", false)) or not bool(marcelino_again.get("used_adc_reply", false)):
		errors.append("Marcelino no usa variante ADC")
	if str(marcelino_again.get("player_text", "")) != "¿Puedo ver el acta de la fuente, por favor?":
		errors.append("label ADC de Marcelino no coincide")
	engine.choose_option("travel:contratacion")
	var nieves_again := engine.choose_option("nieves:n_preguntar_acta")
	if not bool(nieves_again.get("used_adc_reply", false)):
		errors.append("Nieves no usa variante ADC")
	engine.choose_option("travel:tasca")
	var roque_again := engine.choose_option("roque:r_saludo")
	if not bool(roque_again.get("used_adc_label", false)) or not bool(roque_again.get("used_adc_reply", false)):
		errors.append("Roque no usa variante ADC")
	var first_all := engine.choose_option("roque:r_saludo")
	if str(first_all.get("player_text", "")) == str(roque_again.get("player_text", "")):
		errors.append("la repetición no varía la etiqueta")

func _test_staging(errors: Array[String]) -> void:
	var engine := DialogueSpikeEngine.new()
	engine.choose_option("travel:contratacion")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.choose_option("nieves:n_preguntar_acta")
	if engine.stagnation_turns < 4:
		errors.append("no se detecta estancamiento: %d" % engine.stagnation_turns)
	var proposal := engine.build_staging_test_proposal()
	if proposal.is_empty():
		errors.append("no hay propuesta de staging determinista")
		return
	if str(engine.object_locations.get("factura_grava", "")) == "mostrador_marcelino" or not engine.npcs_here().has("nieves"):
		pass
	var applied := engine.apply_adc_proposal(proposal)
	if not engine.staging_used or int(applied.get("applied", 0)) < 3:
		errors.append("staging no aplicado: %s" % str(applied))
	if str(engine.object_locations.get("factura_grava", "")) != "mostrador_marcelino":
		errors.append("factura no movida al mostrador")
	if str(engine.npc_locations.get("nieves", "")) != "puerta":
		errors.append("Nieves no movida a la puerta")
	if not (engine.options_by_npc["nieves"] as Dictionary).has("careo_factura"):
		errors.append("falta opción careo_factura")
	engine.choose_option("travel:puerta")
	var careo_key := ""
	for item in engine.available_options():
		if str(item.get("id", "")) == "nieves:careo_factura":
			careo_key = str(item.get("id", ""))
	if careo_key == "":
		errors.append("careo_factura no disponible en la puerta")
		return
	var careo := engine.choose_option(careo_key)
	if careo.is_empty() or not bool(engine.flags.get("careo_abierto", false)):
		errors.append("careo no activa flag")
	var entregar_disponible := false
	for item in engine.available_options():
		if str(item.get("id", "")) == "nieves:n_entregar_acta":
			entregar_disponible = true
	if not entregar_disponible:
		errors.append("n_entregar_acta no disponible tras careo")
	engine.choose_option("nieves:n_entregar_acta")
	if not bool(engine.flags.get("acta_recuperada", false)):
		errors.append("entregar acta no activa flag")
	var final_disponible := false
	for item in engine.available_options():
		if str(item.get("id", "")) == "marcelino:m_final_denunciar":
			final_disponible = true
	if not final_disponible:
		errors.append("final no disponible tras recuperar acta")
	if not engine.build_staging_test_proposal().is_empty():
		errors.append("staging se puede repetir")

func _test_invalid_proposals(errors: Array[String]) -> void:
	var engine := DialogueSpikeEngine.new()
	var invalid := engine.apply_adc_proposal({
		"staging": {
			"place_objects": [{"object_id": "factura_grava", "location_id": "mostrador_marcelino"}, {"object_id": "inventado", "location_id": "puerta"}],
			"place_npcs": [{"npc_id": "fantasma", "location_id": "puerta"}],
		},
		"dialogue_patch": {"npc_id": "marcelino", "option_id": "roto", "label": "Corto", "reply": "Malo", "effects": {"flags": {"x": true}}},
		"rewrites": [{"npc_id": "marcelino", "option_id": "m_pedir_acta", "label": "Necesito ver el acta de la fuente.", "reply": "No está aquí. Se la llevó Nieves, de Contratación. Si quiere el acta, hable con ella."}],
	})
	if int(invalid.get("applied", 1)) != 0 or engine.staging_used:
		errors.append("propuesta inválida aplicada: %s" % str(invalid))
	if engine.adc_variant_count() != 0:
		errors.append("rewrite duplicado aplicado")
	var banned := engine.apply_adc_proposal({"rewrites": [{"npc_id": "roque", "option_id": "r_saludo", "label": "¿En qué puedo ayudarte?", "reply": "Lo siento, no puedo responder a esa pregunta."}]})
	if int(banned.get("applied", 1)) != 0:
		errors.append("fórmula de asistente aceptada")
	var unknown_patch := engine.apply_adc_proposal({"dialogue_patch": {"npc_id": "marcelino", "option_id": "prueba_rota", "label": "Una frase suficientemente larga", "reply": "Una respuesta suficientemente larga", "requires_location": "marte", "effects": {"flags": {"x": true}}}})
	if int(unknown_patch.get("applied", 1)) != 0:
		errors.append("patch con localización inválida aceptado")

func _test_restart(errors: Array[String]) -> void:
	var engine := DialogueSpikeEngine.new()
	engine.choose_option("marcelino:m_presentarse")
	engine.choose_option("travel:contratacion")
	engine.choose_option("nieves:n_preguntar_acta")
	engine.apply_adc_proposal({"rewrites": [{"npc_id": "nieves", "option_id": "n_preguntar_acta", "label": "¿Me dice dónde está el acta, por favor?", "reply": "No está en mi despacho. Búsquela en el archivo."}]})
	engine.restart()
	if engine.turn_count != 0 or engine.current_location != "puerta" or engine.adc_variant_count() != 0 or engine.staging_used or not engine.flags.get("factura_visible", false):
		errors.append("restart no limpia estado")
	if engine.npc_locations.get("nieves", "") != "contratacion" or engine.object_locations.get("factura_grava", "") != "mostrador_nieves":
		errors.append("restart no repone escena")

func _assert_witty(engine: DialogueSpikeEngine, errors: Array[String]) -> void:
	for npc_id in engine.options_by_npc:
		for option_id in engine.options_by_npc[npc_id]:
			var option: Dictionary = engine.options_by_npc[npc_id][option_id]
			for kind in ["label", "reply"]:
				var texts: Array = [str(option.get(kind, ""))]
				texts.append_array(option.get(kind + "_variants", []))
				for text in texts:
					var lower := str(text).to_lower()
					for banned in ["asistente", "en qué puedo ayudarte", "cómo puedo ayudarte", "lo siento", "no puedo responder", "prompt", "ficha"]:
						if lower.find(banned) >= 0:
							errors.append("%s:%s usa fórmula prohibida" % [npc_id, option_id])
					if str(text).length() < 8 or str(text).length() > 240:
						errors.append("%s:%s longitud rara" % [npc_id, option_id])
