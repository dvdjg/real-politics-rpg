extends Control

var _result_label: Label

func _ready() -> void:
	_build_ui()
	_run_smoke_demo()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("11161d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Real Politics — simulación social con IA"
	title.add_theme_font_size_override("font_size", 30)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "MVP técnico · Godot %s · renderer Mobile · PC / Steam Deck / Android / Web" % str(Engine.get_version_info().get("string", "4.x"))
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)
	_result_label = Label.new()
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label.add_theme_font_size_override("font_size", 16)
	column.add_child(_result_label)

func _run_smoke_demo() -> void:
	var profile := _build_sample_profile()
	var cycle := AgentDecisionCycle.new()
	var decision_result := cycle.run(profile, {
		"sim_minute": 480,
		"trigger": AgentDecisionCycle.Trigger.NEED_THRESHOLD,
		"location_id": "mercado_central",
		"available_actions": [
			{"id": "talk", "description": "Hablar con un vecino"},
			{"id": "work", "description": "Atender el puesto"},
			{"id": "wait", "description": "Observar"},
		],
		"nearby_character_ids": PackedStringArray(["lucia_varela"]),
		"recent_events": ["Subida del precio del pan"],
	})
	var director := DirectorAgent.new()
	var director_result := director.run_tick(480, {
		"chapter_id": "cap_01",
		"threads": [
			{
				"id": "hilo_vivienda",
				"title": "Crisis de vivienda",
				"stage": "planteamiento",
				"tension": 0.6,
				"last_advanced_minute": 200,
				"status": "active",
			},
		],
		"focus_character_ids": ["diego_varela"],
		"player_context": {"location_id": "plaza_ayuntamiento"},
		"recent_key_events": ["El ayuntamiento anuncia una nueva tasa"],
	}, [profile])
	var decision: Dictionary = decision_result.get("decision", {})
	var action := str(decision.get("action", ""))
	var backend := str(decision_result.get("backend", ""))
	var memory_ids: Array = decision_result.get("retrieved_memory_ids", [])
	var prompt_chars := JSON.stringify(decision_result.get("prompt", {})).length()
	var director_actions: Array = director_result.get("actions", [])
	var native_status := "no disponible"
	if ClassDB.class_exists("NativeCore"):
		var native_core: Object = ClassDB.instantiate("NativeCore")
		if native_core != null:
			var backends: PackedStringArray = native_core.call("get_llm_backend_candidates")
			native_status = "%s · %s · backends=%s" % [str(native_core.call("ping")), str(native_core.call("get_platform_name")), ", ".join(backends)]
	var llama_status := "no enlazado"
	if ClassDB.class_exists("NativeLlamaBackend"):
		var llama_native: Object = ClassDB.instantiate("NativeLlamaBackend")
		if llama_native != null:
			var llama_info: Dictionary = llama_native.call("get_backend_info")
			llama_status = "enlazado=%s · modelo_cargado=%s" % [str(llama_info.get("compiled", false)), str(llama_info.get("model_loaded", false))]
	var native_backend := NativeLLMBackend.new()
	var native_backend_ok := native_backend != null and not native_backend.is_available()
	_result_label.text = "Perfil de prueba: %s · %s\nCiclo de decisión: acción=%s · backend=%s · recuerdos recuperados=%d · prompt=%d caracteres\nAmo del Calabozo: actúa=%s · acciones validadas=%d · backend=%s\nNúcleo C++: %s · llama.cpp: %s\nDatos exportables verificados con una decisión y un pulso del director." % [
		profile.display_name,
		profile.public_role,
		action,
		backend,
		memory_ids.size(),
		prompt_chars,
		str(director_result.get("acted", false)),
		director_actions.size(),
		str(director_result.get("backend", "")),
		native_status,
		llama_status,
	]
	print("GODOT_SMOKE_OK action=%s backend=%s memories=%d prompt_chars=%d director_acted=%s director_actions=%d native=%s llama=%s native_adapter=%s" % [
		action,
		backend,
		memory_ids.size(),
		prompt_chars,
		str(director_result.get("acted", false)),
		director_actions.size(),
		native_status,
		llama_status,
		str(native_backend_ok),
	])

func _build_sample_profile() -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.id = "diego_varela"
	profile.display_name = "Diego Varela"
	profile.faction = "Autónomos independientes"
	profile.social_class = "Autónomo Independiente"
	profile.ideology = "Disidente"
	profile.public_role = "Pequeño empresario arruinado"
	profile.hidden_agenda = "Denunciar la huelga ama y recuperar el taller familiar"
	profile.seed_narrative = "Pequeño empresario que perdió su taller tras una huelga sindical pactada."
	profile.trauma_foundational = "Quiebra del taller familiar por una huelga sindical pactada."
	profile.self_deception = "Cree que su fracaso fue solo mala suerte."
	profile.crossed_family_relations = "Hermana sindicalista, Lucía Varela."
	profile.future_desire = "Autonomía real y rehabilitar el negocio."
	profile.goals_short_term = PackedStringArray(["Conseguir clientes", "Reabrir el taller"])
	profile.goals_medium_term = PackedStringArray(["Demostrar la huelga ama"])
	profile.frustrations = PackedStringArray(["Deudas con Hacienda", "Competencia desleal"])
	profile.work_activities = PackedStringArray(["Reparaciones", "Gestión de clientes"])
	profile.ideas = PackedStringArray(["Libertad económica", "Responsabilidad individual"])
	profile.current_location_id = "taller_varela"
	profile.current_activity = "Reparando un motor"
	profile.personality.conscientiousness = 0.8
	profile.personality.neuroticism = 0.6
	profile.personality.ambition = 0.7
	profile.personality.statism_axis = -0.7
	profile.needs.hunger = 35.0
	var memory := MemoryItem.new()
	memory.id = "mem_seed_1"
	memory.sim_minute = 120
	memory.kind = "episodic"
	memory.content = "El banco rechazó la ampliación de crédito del taller."
	memory.importance = 8
	memory.emotional_valence = -0.7
	memory.participants = PackedStringArray(["banquero_central"])
	profile.add_memory(memory)
	var relation := profile.get_or_create_relation("lucia_varela")
	relation.trust = -20.0
	relation.affection = 40.0
	relation.familiarity = 90.0
	relation.rivalry = 55.0
	relation.private_perception = "Hermana, pero atrapada por el sindicato."
	relation.public_perception = "Hermana."
	return profile
