extends Control
## Para qué sirve: spike de diálogo clásico de «El acta fuera de sitio» con opciones fáciles, tres NPCs, ADC asíncrono en hilo de baja prioridad y staging de objetos/NPCs.
## Quién la usa: el usuario con `real-politics.exe -- --dialogue-spike` y QA mediante `scripts/tools/dialogue_spike_pc.py`; el grafo, flags y staging viven en `DialogueSpikeEngine`.
## Necesita: `DialogueSpikeEngine`, `NativeLLMBackend` opcional con un GGUF local; sin modelo el ADC cae a observación determinista, variantes autorales y staging de fallback.
## Límites: escena de prueba no canónica; sin audio; el ADC solo propone reescrituras, staging y opciones validadas de este grafo.

const TITLE := "Spike de diálogo clásico · El acta fuera de sitio"
const ADC_SYSTEM_PROMPT := "Eres el Amo del Calabozo (ADC), director de una aventura gráfica política. Observas una conversación clásica entre el jugador y tres NPCs: Marcelino (conserje), Nieves (Contratación) y Roque (taberna). Devuelve SOLO un objeto JSON válido, sin markdown: {\"rewrites\":[{\"npc_id\":\"...\",\"option_id\":\"...\",\"label\":\"...\",\"reply\":\"...\"}]}. Reescribe como máximo 2 opciones de repeat_risk (de NPCs distintos si puedes). Para cada una, parafrasea ligeramente existing_label y existing_reply que aparecen en repeat_risk: conserva EXACTAMENTE su información, intención, efectos y tratamiento (usted para Marcelino y Nieves; Roque puede tutear); no añadas ni quites nombres, lugares, fechas, objetos ni hechos; cambia solo la formulación para que no suene repetido y no copies literalmente. No inventes IDs, flags ni efectos; no uses fórmulas de asistente («en qué puedo ayudarte», «lo siento», «como asistente») ni menciones IA, prompts o fichas. label: 8-140 caracteres; reply: 12-220. No devuelvas staging ni dialogue_patch: el host los aplica de forma determinista si detecta estancamiento."

var _engine: DialogueSpikeEngine
var _backend: NativeLLMBackend
var _model_path: String = ""
var _adc_llm: bool = false
var _adc_thread: Thread
var _adc_busy: bool = false
var _adc_stopping: bool = false
var _adc_pending_payload: Dictionary = {}
var _adc_generation: int = 0
var _adc_completed_count: int = 0
var _adc_last_llm_ok: bool = false
var _adc_dots: int = 0
var _adc_timer: float = 0.0
var _adc_started_ms: int = 0
var _adc_cancel_sent: bool = false
var _adc_timeout_ms: int = 45000
var _adc_status: Label
var _adc_hint: Label
var _adc_obs: RichTextLabel
var _adc_stats: Label
var _scene_info: Label
var _transcript: RichTextLabel
var _options_box: VBoxContainer
var _options_scroll: ScrollContainer
var _option_buttons: Array[Button] = []
var _option_ids: Array[String] = []
var _selected_index: int = 0
var _transcript_entries: Array[Dictionary] = []
var _session_log_path: String = ""
var _screenshot_path: String = ""
var _autoplay: bool = false
var _autoplay_errors: Array[String] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_engine = DialogueSpikeEngine.new()
	_autoplay = OS.get_environment("RP_DIALOGUE_AUTOPLAY") == "1"
	_adc_timeout_ms = 45000
	_screenshot_path = OS.get_environment("RP_DIALOGUE_SCREENSHOT")
	_model_path = _resolve_file(["RP_DIALOGUE_MODEL", "RP_VOICE_MODEL", "RP_LLM_MODEL", "PHASE5_MODEL"], [
		OS.get_user_data_dir().path_join("models/Qwen3-1.7B-Q4_K_M.gguf"),
		ProjectSettings.globalize_path("res://../../../../builds/models/Qwen3-1.7B-Q4_K_M.gguf").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/models/Qwen3-1.7B-Q4_K_M.gguf").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/models/Qwen3-1.7B-Q4_K_M.gguf").simplify_path(),
		OS.get_user_data_dir().path_join("models/qwen2.5-1.5b-instruct-q4_k_m.gguf"),
		ProjectSettings.globalize_path("res://../../../../builds/models/qwen2.5-1.5b-instruct-q4_k_m.gguf").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/models/qwen2.5-1.5b-instruct-q4_k_m.gguf").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/models/qwen2.5-1.5b-instruct-q4_k_m.gguf").simplify_path(),
		ProjectSettings.globalize_path("res://../../../../builds/models/qwen2.5-0.5b-instruct-q4_k_m.gguf").simplify_path(),
	])
	if OS.get_environment("RP_DIALOGUE_NO_ADC") != "1" and _model_path != "":
		_backend = NativeLLMBackend.new()
		_adc_llm = _backend.configure(_model_path, 3072, 420, 0.45, 8)
		if not _adc_llm:
			_backend = null
	_build_ui()
	_open_session_log()
	_restart_scene(false)
	if _autoplay:
		call_deferred("_run_autoplay")

func _exit_tree() -> void:
	_stop_adc_thread()
	if _backend != null:
		_backend.unload_model()
		_backend = null

func _process(delta: float) -> void:
	if _adc_thread != null and not _adc_thread.is_alive():
		var result: Variant = _adc_thread.wait_to_finish()
		_adc_thread = null
		_adc_busy = false
		_handle_adc_result(result if result is Dictionary else {})
		if not _adc_pending_payload.is_empty() and not _adc_stopping:
			var next_payload := _adc_pending_payload
			_adc_pending_payload = {}
			_start_adc_thread(next_payload)
		_refresh_adc_panel()
	if _adc_thread != null and not _adc_cancel_sent and Time.get_ticks_msec() - _adc_started_ms >= _adc_timeout_ms:
		_adc_cancel_sent = true
		if _backend != null:
			_backend.cancel_generation()
		_write_log("adc_timeout", {"timeout_ms": _adc_timeout_ms})
	if _adc_busy:
		_adc_timer += delta
		if _adc_timer >= 0.35:
			_adc_timer = 0.0
			_adc_dots = (_adc_dots + 1) % 4
			_refresh_adc_status()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode
	if key >= KEY_1 and key <= KEY_9:
		_select_index(int(key - KEY_1))
		get_viewport().set_input_as_handled()
	elif key == KEY_UP:
		_move_selection(-1)
		get_viewport().set_input_as_handled()
	elif key == KEY_DOWN:
		_move_selection(1)
		get_viewport().set_input_as_handled()
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		if not _engine.ended and _selected_index >= 0:
			_choose_index(_selected_index)
		get_viewport().set_input_as_handled()
	elif key == KEY_R:
		_on_restart_pressed()
		get_viewport().set_input_as_handled()

func _resolve_file(env_names: Array, candidates: Array) -> String:
	for env_name in env_names:
		var value := OS.get_environment(str(env_name))
		if value != "" and FileAccess.file_exists(value):
			return value
	for candidate in candidates:
		if candidate != "" and FileAccess.file_exists(str(candidate)):
			return str(candidate)
	return ""

func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.25, 0.31, 0.39)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.07, 0.09)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	var title := Label.new()
	title.text = TITLE
	title.add_theme_font_size_override("font_size", 21)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Diálogo clásico en texto · sin voz · elige con el ratón, las teclas 1–9 o ↑↓ + Enter · R reinicia"
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.79, 0.87))
	column.add_child(subtitle)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	column.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	var transcript_panel := PanelContainer.new()
	transcript_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	transcript_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.14, 0.96)))
	left.add_child(transcript_panel)
	_transcript = RichTextLabel.new()
	_transcript.bbcode_enabled = true
	_transcript.scroll_following = true
	_transcript.selection_enabled = true
	_transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_transcript.add_theme_font_size_override("normal_font_size", 15)
	transcript_panel.add_child(_transcript)
	var options_panel := PanelContainer.new()
	options_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.14, 0.96)))
	left.add_child(options_panel)
	var options_column := VBoxContainer.new()
	options_column.add_theme_constant_override("separation", 5)
	options_panel.add_child(options_column)
	var options_title := Label.new()
	options_title.text = "¿Qué haces?"
	options_title.add_theme_font_size_override("font_size", 15)
	options_column.add_child(options_title)
	_options_scroll = ScrollContainer.new()
	_options_scroll.custom_minimum_size = Vector2(0.0, 190.0)
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	options_column.add_child(_options_scroll)
	_options_box = VBoxContainer.new()
	_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_box.add_theme_constant_override("separation", 4)
	_options_scroll.add_child(_options_box)
	var hint := Label.new()
	hint.text = "Teclas 1–9 para elegir · ↑/↓ para mover la selección · Enter para confirmar"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.62, 0.69, 0.77))
	options_column.add_child(hint)
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(430.0, 0.0)
	right.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.96)))
	body.add_child(right)
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 6)
	right.add_child(right_column)
	var scene_title := Label.new()
	scene_title.text = "Escena"
	scene_title.add_theme_font_size_override("font_size", 15)
	right_column.add_child(scene_title)
	_scene_info = Label.new()
	_scene_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scene_info.add_theme_font_size_override("font_size", 12)
	_scene_info.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	right_column.add_child(_scene_info)
	var separator := HSeparator.new()
	right_column.add_child(separator)
	var adc_title := Label.new()
	adc_title.text = "Amo del Calabozo (ADC)"
	adc_title.add_theme_font_size_override("font_size", 17)
	right_column.add_child(adc_title)
	_adc_status = Label.new()
	_adc_status.add_theme_font_size_override("font_size", 13)
	_adc_status.add_theme_color_override("font_color", Color(0.55, 0.86, 0.68))
	right_column.add_child(_adc_status)
	_adc_hint = Label.new()
	_adc_hint.text = "El ADC observa y propone en su propio hilo de baja prioridad. Nunca bloquea la conversación; sus variantes y el staging se aplican en la siguiente interacción."
	_adc_hint.add_theme_font_size_override("font_size", 12)
	_adc_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adc_hint.add_theme_color_override("font_color", Color(0.72, 0.79, 0.87))
	right_column.add_child(_adc_hint)
	_adc_obs = RichTextLabel.new()
	_adc_obs.bbcode_enabled = true
	_adc_obs.selection_enabled = true
	_adc_obs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_adc_obs.add_theme_font_size_override("normal_font_size", 13)
	right_column.add_child(_adc_obs)
	_adc_stats = Label.new()
	_adc_stats.add_theme_font_size_override("font_size", 12)
	_adc_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adc_stats.add_theme_color_override("font_color", Color(0.7, 0.77, 0.85))
	right_column.add_child(_adc_stats)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	var restart_button := Button.new()
	restart_button.text = "Reiniciar (R)"
	restart_button.add_theme_font_size_override("font_size", 13)
	restart_button.pressed.connect(_on_restart_pressed)
	footer.add_child(restart_button)
	var footer_note := Label.new()
	footer_note.text = "Escena de prueba no canónica · sin STT/TTS · ADC offline"
	footer_note.add_theme_font_size_override("font_size", 11)
	footer_note.add_theme_color_override("font_color", Color(0.55, 0.62, 0.7))
	footer.add_child(footer_note)

func _restart_scene(write_log: bool = true) -> void:
	_adc_generation += 1
	_adc_pending_payload = {}
	_engine.restart()
	_transcript_entries.clear()
	_append_entry("system", "", "Estás en la puerta del ayuntamiento. Marcelino está en la puerta; Nieves, en Contratación; Roque, en la tasca de la plaza.")
	_render_transcript()
	_selected_index = 0
	_rebuild_options()
	_refresh_adc_panel()
	if write_log:
		_write_log("restart", {"model": _model_path, "adc_llm": _adc_llm})

func _on_restart_pressed() -> void:
	_restart_scene(true)

func _append_entry(kind: String, speaker: String, text: String, target: String = "") -> void:
	_transcript_entries.append({"kind": kind, "speaker": speaker, "text": text, "target": target})
	_render_transcript()

func _render_transcript() -> void:
	var parts: Array[String] = []
	for entry in _transcript_entries:
		var kind := str(entry.get("kind", ""))
		var speaker := _escape_bbcode(str(entry.get("speaker", "")))
		var target := _escape_bbcode(str(entry.get("target", "")))
		var text := _escape_bbcode(str(entry.get("text", "")))
		if kind == "player":
			parts.append("[color=#f0d264]Tú → %s:[/color] %s" % [target, text])
		elif kind == "npc":
			parts.append("[color=#7fd6a4]%s:[/color] %s" % [speaker, text])
		elif kind == "adc":
			parts.append("[color=#c9a7ff]%s[/color]" % text)
		else:
			parts.append("[color=#8fa7c4]%s[/color]" % text)
	_transcript.text = "\n".join(parts)

func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")

func _rebuild_options() -> void:
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	_option_buttons.clear()
	_option_ids.clear()
	_selected_index = 0
	_option_ids.clear()
	if _engine.ended:
		var ended_label := Label.new()
		ended_label.text = "Escena terminada. Pulsa Reiniciar (R) para volver a empezar."
		ended_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ended_label.add_theme_color_override("font_color", Color(0.72, 0.79, 0.87))
		_options_box.add_child(ended_label)
		return
	var choices := _engine.available_options()
	for index in range(choices.size()):
		var choice: Dictionary = choices[index]
		var id := str(choice.get("id", ""))
		var button := Button.new()
		var label_text := str(choice.get("label", ""))
		if str(choice.get("kind", "")) == "dialogue":
			label_text = "%s · %s" % [str(choice.get("target", "")), label_text]
		button.text = "%d. %s" % [index + 1, label_text]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0.0, 36.0)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_on_option_pressed.bind(id))
		button.mouse_entered.connect(_on_option_hovered.bind(index))
		_options_box.add_child(button)
		_option_buttons.append(button)
		_option_ids.append(id)
	_update_option_highlight()

func _on_option_hovered(index: int) -> void:
	if index >= 0 and index < _option_buttons.size():
		_selected_index = index
		_update_option_highlight()

func _update_option_highlight() -> void:
	for index in range(_option_buttons.size()):
		_option_buttons[index].modulate = Color(1.0, 0.91, 0.5) if index == _selected_index else Color.WHITE
	if _selected_index >= 0 and _selected_index < _option_buttons.size() and _options_scroll != null:
		_options_scroll.ensure_control_visible(_option_buttons[_selected_index])

func _move_selection(delta: int) -> void:
	if _option_buttons.is_empty():
		return
	_selected_index = clampi(_selected_index + delta, 0, _option_buttons.size() - 1)
	_update_option_highlight()

func _select_index(index: int) -> void:
	if index < 0 or index >= _option_ids.size():
		return
	_selected_index = index
	_update_option_highlight()
	_choose_index(index)

func _choose_index(index: int) -> void:
	if index < 0 or index >= _option_ids.size():
		return
	_on_option_pressed(_option_ids[index])

func _on_option_pressed(option_key: String) -> void:
	if _engine.ended:
		return
	var result := _engine.choose_option(option_key)
	if result.is_empty():
		return
	if str(result.get("kind", "")) == "travel":
		_append_entry("system", "", str(result.get("player_text", "")))
		_write_log("travel", result)
		_selected_index = 0
		_rebuild_options()
		_refresh_adc_panel()
		return
	_append_entry("player", "Tú", str(result.get("player_text", "")), str(result.get("speaker", "")))
	_append_entry("npc", str(result.get("speaker", "")), str(result.get("npc_text", "")))
	if bool(result.get("ended", false)):
		_append_entry("system", "", "— Fin de la escena. Pulsa Reiniciar (R) para volver a empezar. —")
	_write_log("turn", result)
	_selected_index = 0
	_rebuild_options()
	_refresh_adc_panel()
	if not _engine.ended:
		var should_schedule := bool(result.get("repeat", false)) or _engine.stagnation_turns >= 4 or (_engine.turn_count % 4 == 0)
		if should_schedule:
			_schedule_adc("repeticion" if bool(result.get("repeat", false)) else "observacion")

func _schedule_adc(reason: String) -> void:
	if _adc_stopping:
		return
	var payload := _engine.build_adc_payload()
	payload["reason"] = reason
	payload["generation"] = _adc_generation
	if _adc_thread != null:
		_adc_pending_payload = payload
		_refresh_adc_panel()
		return
	_start_adc_thread(payload)

func _start_adc_thread(payload: Dictionary) -> void:
	_adc_busy = true
	_adc_started_ms = Time.get_ticks_msec()
	_adc_cancel_sent = false
	_adc_thread = Thread.new()
	var start_error := _adc_thread.start(Callable(self, "_adc_worker").bind(payload), Thread.PRIORITY_LOW)
	if start_error != OK:
		_adc_thread = null
		_adc_busy = false
		var fallback := _fallback_proposal(payload)
		_handle_adc_result({"ok": false, "proposal": fallback, "ms": 0, "error": "thread_start", "generation": int(payload.get("generation", -1)), "payload": payload})
		return
	_refresh_adc_panel()

func _adc_worker(payload: Dictionary) -> Dictionary:
	var generation := int(payload.get("generation", -1))
	if _backend == null or not _adc_llm:
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": 0, "error": "no_llm", "generation": generation, "payload": payload}
	var result: Dictionary = _backend.chat_free(ADC_SYSTEM_PROMPT, JSON.stringify(payload), 320, 0.45, 4242, [])
	var elapsed := int(result.get("ms", 0))
	if not bool(result.get("ok", false)):
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": elapsed, "error": str(result.get("error", "llm_error")), "generation": generation, "payload": payload}
	var text := str(result.get("text", ""))
	var proposal := _parse_json_object(text)
	if proposal.is_empty():
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": elapsed, "error": "invalid_json", "raw": text, "generation": generation, "payload": payload}
	return {"ok": true, "proposal": proposal, "ms": elapsed, "raw": text, "generation": generation, "payload": payload}

func _parse_json_object(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var first := text.find("{")
	var last := text.rfind("}")
	if first >= 0 and last > first:
		text = text.substr(first, last - first + 1)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}

func _fallback_proposal(payload: Dictionary) -> Dictionary:
	if bool(payload.get("allow_staging", false)) and int(payload.get("stagnation_turns", 0)) >= 4:
		return {
			"observation": _observation_from_payload(payload),
			"diagnosis": "El jugador repite preguntas sin conseguir un dato nuevo; conviene forzar un careo con la factura delante de Marcelino.",
			"staging": {
				"place_objects": [{"object_id": "factura_grava", "location_id": "mostrador_marcelino"}],
				"place_npcs": [{"npc_id": "nieves", "location_id": "puerta"}],
				"reason": "Forzar un careo entre Nieves y Marcelino delante del jugador.",
			},
			"dialogue_patch": {
				"npc_id": "nieves",
				"option_id": "careo_factura",
				"label": "¿Esta es la factura de grava que firmó usted, Nieves?",
				"reply": "Sí, y no es la factura de ninguna fuente. Marcelino, ¿por qué está este papel en tu mostrador?",
				"intent": "confrontar a Nieves con la factura de grava delante de Marcelino",
				"requires_location": "puerta",
				"requires_flags": ["factura_visible", "nieves_presente"],
				"hide_if_flags": ["careo_abierto"],
				"effects": {"flags": {"careo_abierto": true}},
			},
		}
	return {"observation": _observation_from_payload(payload), "rewrites": []}

func _observation_from_payload(payload: Dictionary) -> String:
	var last: Dictionary = payload.get("last_event", {}) if payload.get("last_event", {}) is Dictionary else {}
	var npc_id := str(last.get("npc_id", ""))
	var npc_name := str({"marcelino": "Marcelino", "nieves": "Nieves", "roque": "Roque"}.get(npc_id, "El NPC"))
	var intent := str(last.get("intent", "")).strip_edges()
	var visits := int(last.get("visit_count", 1))
	var stagnation := int(payload.get("stagnation_turns", 0))
	if bool(payload.get("allow_staging", false)) and stagnation >= 4:
		return "El jugador repite preguntas sin avances (%d turnos); el ADC prepara un careo con la factura para desbloquear la escena." % stagnation
	if str(last.get("repeat", false)):
		return "El jugador insiste en %s (visita %d); el NPC responde con otra variante para no repetirse." % [intent if intent != "" else "su pregunta", visits]
	if str(last.get("kind", "")) == "travel":
		return "El jugador se traslada a %s; el ADC registra el cambio de lugar." % str(payload.get("location_name", "otra zona"))
	if intent != "":
		return "El jugador elige %s; el NPC responde en personaje y el ADC lo registra." % intent
	return "El ADC observa la escena y espera la siguiente acción del jugador."

func _handle_adc_result(result: Dictionary) -> void:
	var generation := int(result.get("generation", -1))
	if generation != _adc_generation:
		return
	var payload: Dictionary = result.get("payload", {}) if result.get("payload", {}) is Dictionary else {}
	var proposal: Dictionary = result.get("proposal", {}) if result.get("proposal", {}) is Dictionary else {}
	if not bool(result.get("ok", false)) and str(result.get("error", "")) != "no_llm":
		proposal = _fallback_proposal(payload)
	var was_staging := _engine.staging_used
	if _engine.stagnation_turns >= 4 and not _engine.staging_used:
		var staging_fallback := _engine.build_staging_test_proposal()
		if not staging_fallback.is_empty():
			for key in ["diagnosis", "staging", "dialogue_patch"]:
				if staging_fallback.has(key):
					proposal[key] = staging_fallback[key]
			_write_log("adc_staging_fallback", {"reason": "estancamiento_detectado"})
	var staging_before := _engine.staging_used
	var staging_snapshot: Dictionary = proposal.get("staging", {}) if proposal.get("staging", {}) is Dictionary else {}
	if _engine.staging_summary(staging_snapshot) != "":
		proposal["observation"] = _engine.staging_summary(staging_snapshot)
	elif str(proposal.get("observation", "")).strip_edges() == "":
		proposal["observation"] = _observation_from_payload(payload)
	var applied := _engine.apply_adc_proposal(proposal)
	_adc_last_llm_ok = bool(result.get("ok", false))
	_adc_completed_count += 1
	_write_log("adc_result", {
		"ok": bool(result.get("ok", false)),
		"llm": _adc_llm,
		"ms": int(result.get("ms", 0)),
		"error": str(result.get("error", "")),
		"applied": int(applied.get("applied", 0)),
		"rejected": applied.get("rejected", []),
		"observation": str(applied.get("observation", "")),
		"rewrites": proposal.get("rewrites", proposal.get("variants", [])),
		"staging": proposal.get("staging", {}),
		"dialogue_patch": proposal.get("dialogue_patch", {}),
	})
	if not was_staging and _engine.staging_used:
		var summary := _engine.staging_summary(staging_snapshot)
		if summary != "":
			_append_entry("adc", "", summary)
		_rebuild_options()
	_refresh_adc_panel()

func _stop_adc_thread() -> void:
	_adc_stopping = true
	_adc_pending_payload = {}
	if _adc_thread != null:
		if _backend != null:
			_backend.cancel_generation()
		_adc_thread.wait_to_finish()
		_adc_thread = null
	_adc_busy = false
	_adc_cancel_sent = false

func _refresh_adc_status() -> void:
	if _adc_status == null:
		return
	if _adc_thread != null:
		_adc_status.text = "● ADC analizando en segundo plano (hilo baja prioridad)" + ".".repeat(_adc_dots)
		_adc_status.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	elif not _adc_llm:
		_adc_status.text = "● ADC local sin LLM · variantes y staging de fallback"
		_adc_status.add_theme_color_override("font_color", Color(0.78, 0.72, 0.9))
	else:
		_adc_status.text = "● ADC listo · esperando la próxima señal"
		_adc_status.add_theme_color_override("font_color", Color(0.55, 0.86, 0.68))

func _refresh_scene_info() -> void:
	if _scene_info == null:
		return
	var names: Array[String] = []
	for npc_id in _engine.npcs_here():
		names.append(str({"marcelino": "Marcelino", "nieves": "Nieves", "roque": "Roque"}.get(npc_id, npc_id)))
	var objects: Array[String] = []
	for item in _engine.objects_here():
		objects.append("%s (%s)" % [str(item.get("name", "")), str(item.get("slot_name", ""))])
	_scene_info.text = "Lugar: %s\nNPCs: %s\nObjetos: %s" % [
		_engine.location_name(),
		", ".join(names) if not names.is_empty() else "nadie",
		", ".join(objects) if not objects.is_empty() else "ninguno",
	]

func _refresh_adc_panel() -> void:
	_refresh_scene_info()
	_refresh_adc_status()
	if _adc_obs == null:
		return
	var observations: Array[String] = _engine.adc_observations
	if observations.is_empty():
		_adc_obs.text = "[color=#8fa7c4]Aún no ha terminado ninguna observación. El ADC está a la escucha.[/color]"
	else:
		var lines: Array[String] = []
		var start := maxi(0, observations.size() - 3)
		for index in range(start, observations.size()):
			lines.append("[color=#d9b8ff]•[/color] " + _escape_bbcode(observations[index]))
		_adc_obs.text = "\n".join(lines)
	var repeats := 0
	for key in _engine.visit_counts:
		repeats += maxi(0, int(_engine.visit_counts[key]) - 1)
	_adc_stats.text = "Turnos: %d · Repeticiones: %d · Sin avance: %d\nVariantes ADC: %d · Staging ADC: %s\nModelo: %s" % [
		_engine.turn_count,
		repeats,
		_engine.stagnation_turns,
		_engine.adc_variant_count(),
		"sí" if _engine.staging_used else "no",
		_model_path.get_file() if _model_path != "" else "sin modelo",
	]

func _open_session_log() -> void:
	var log_dir := ProjectSettings.globalize_path("user://dialogue_spike/sessions")
	DirAccess.make_dir_recursive_absolute(log_dir)
	_session_log_path = log_dir.path_join("session_%s.jsonl" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_"))
	_write_log("session_start", {"model": _model_path, "adc_llm": _adc_llm, "autoplay": _autoplay})
	print("DIALOGUE_SPIKE_SESSION %s" % _session_log_path)

func _write_log(event: String, data: Dictionary) -> void:
	if _session_log_path == "":
		return
	var file := FileAccess.open(_session_log_path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(_session_log_path, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	var payload := {"time": Time.get_datetime_string_from_system(), "event": event}
	for key in data:
		payload[key] = data[key]
	file.store_line(JSON.stringify(payload))
	file.close()

func _autoplay_press(key: int) -> void:
	var down := InputEventKey.new()
	down.keycode = key
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = key
	up.physical_keycode = key
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame

func _autoplay_choose(option_key: String) -> bool:
	var index := _option_ids.find(option_key)
	if index < 0 or index > 8:
		_autoplay_errors.append("opcion_no_disponible:" + option_key)
		return false
	await _autoplay_press(KEY_1 + index)
	return true

func _run_autoplay() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await _autoplay_choose("travel:contratacion")
	for _index in range(5):
		if not await _autoplay_choose("nieves:n_preguntar_acta"):
			break
	if _engine.stagnation_turns < 4:
		_autoplay_errors.append("sin_estancamiento")
	var deadline := Time.get_ticks_msec() + 65000
	while not _engine.staging_used and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if not _engine.staging_used:
		_autoplay_errors.append("staging_no_aplicado")
	if str(_engine.object_locations.get("factura_grava", "")) != "mostrador_marcelino":
		_autoplay_errors.append("factura_no_movida")
	if str(_engine.npc_locations.get("nieves", "")) != "puerta":
		_autoplay_errors.append("nieves_no_movida")
	await _autoplay_choose("travel:puerta")
	var careo_key := ""
	for key in _option_ids:
		if key.ends_with(":careo_factura"):
			careo_key = key
			break
	if careo_key == "":
		_autoplay_errors.append("careo_factura_ausente")
	else:
		await _autoplay_choose(careo_key)
	if not bool(_engine.flags.get("careo_abierto", false)):
		_autoplay_errors.append("careo_no_abierto")
	var entregar_key := ""
	for key in _option_ids:
		if key.ends_with(":n_entregar_acta"):
			entregar_key = key
			break
	if entregar_key == "":
		_autoplay_errors.append("entregar_acta_ausente")
	else:
		await _autoplay_choose(entregar_key)
	if not bool(_engine.flags.get("acta_recuperada", false)):
		_autoplay_errors.append("acta_no_recuperada")
	var final_available := false
	for key in _option_ids:
		if key.ends_with(":m_final_denunciar"):
			final_available = true
	if not final_available:
		_autoplay_errors.append("final_no_desbloqueado")
	var used_adc := false
	for event in _engine.ledger:
		if bool(event.get("used_adc_label", false)) or bool(event.get("used_adc_reply", false)):
			used_adc = true
	_stop_adc_thread()
	_refresh_adc_panel()
	await get_tree().create_timer(0.25).timeout
	await _capture_if_needed()
	if _autoplay_errors.is_empty():
		print("DIALOGUE_SPIKE_UI_OK options=%d turns=%d staging=true careo=true acta_recuperada=true final_unlocked=true adc_llm=%s adc_observations=%d adc_variants=%d used_adc=%s model=%s" % [
			_engine.available_options().size(),
			_engine.turn_count,
			str(_adc_last_llm_ok),
			_engine.adc_observations.size(),
			_engine.adc_variant_count(),
			str(used_adc),
			_model_path.get_file() if _model_path != "" else "none",
		])
		get_tree().quit(0)
	else:
		push_error("DIALOGUE_SPIKE_UI_FAIL " + ", ".join(_autoplay_errors))
		get_tree().quit(1)

func _capture_if_needed() -> void:
	if _screenshot_path == "":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_screenshot_path.get_base_dir())
	var image := get_viewport().get_texture().get_image()
	var save_error := image.save_png(_screenshot_path)
	if save_error != OK:
		_autoplay_errors.append("screenshot_%s" % error_string(save_error))
