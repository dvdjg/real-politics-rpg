extends Control
## Para qué sirve: spike de diálogo clásico con opciones fáciles (ratón, 1-6, flechas/Enter), respuestas estilo LucasArts y ADC asíncrono en hilo de baja prioridad.
## Quién la usa: el usuario con `real-politics.exe -- --dialogue-spike` y QA mediante `scripts/tools/dialogue_spike_pc.py`; el grafo y las variantes viven en `DialogueSpikeEngine`.
## Necesita: `DialogueSpikeEngine`, `NativeLLMBackend` opcional con un GGUF local; sin modelo el ADC cae a observación determinista y variantes autorales.
## Límites: escena de prueba no canónica; sin audio; el ADC de este spike solo propone observaciones y variantes de opciones/respuestas, no nodos ni quests nuevos.

const TITLE := "Spike de diálogo clásico · El expediente de la fuente vacía"
const ADC_SYSTEM_PROMPT := "Eres el Amo del Calabozo (ADC), director de una aventura gráfica política con humor ácido estilo LucasArts de los 90. Observas una conversación clásica entre el jugador y Marcelino, conserje del ayuntamiento. Devuelve SOLO un objeto JSON válido, sin markdown: {\"variants\":[{\"option_id\":\"...\",\"label\":\"...\",\"reply\":\"...\"}]}. Elige UNA sola opción de repeat_risk y escribe una etiqueta de jugador y una respuesta de Marcelino NUEVAS, distintas de todas las frases de recent_events y que conserven EXACTAMENTE la intención indicada en intent: cambia el chiste, la comparación absurda o el giro seco, no solo una palabra ni el tema. label: 8-140 caracteres; reply: 12-220. No menciones IA, prompts, fichas, asistentes ni «en qué puedo ayudarte». Si no hay repetición, devuelve variants vacío."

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
var _adc_status: Label
var _adc_hint: Label
var _adc_obs: RichTextLabel
var _adc_stats: Label
var _transcript: RichTextLabel
var _options_box: VBoxContainer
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
		_adc_llm = _backend.configure(_model_path, 3072, 220, 0.45, 8)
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
	subtitle.text = "Diálogo clásico en texto · sin voz · elige con el ratón, las teclas 1–6 o ↑↓ + Enter · R reinicia"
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
	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 4)
	options_column.add_child(_options_box)
	var hint := Label.new()
	hint.text = "Teclas 1–6 para elegir · ↑/↓ para mover la selección · Enter para confirmar"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.62, 0.69, 0.77))
	options_column.add_child(hint)
	var adc_panel := PanelContainer.new()
	adc_panel.custom_minimum_size = Vector2(420.0, 0.0)
	adc_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.96)))
	body.add_child(adc_panel)
	var adc_column := VBoxContainer.new()
	adc_column.add_theme_constant_override("separation", 6)
	adc_panel.add_child(adc_column)
	var adc_title := Label.new()
	adc_title.text = "Amo del Calabozo (ADC)"
	adc_title.add_theme_font_size_override("font_size", 17)
	adc_column.add_child(adc_title)
	_adc_status = Label.new()
	_adc_status.add_theme_font_size_override("font_size", 13)
	_adc_status.add_theme_color_override("font_color", Color(0.55, 0.86, 0.68))
	adc_column.add_child(_adc_status)
	_adc_hint = Label.new()
	_adc_hint.text = "El ADC observa y propone en su propio hilo de baja prioridad. Nunca bloquea la conversación: sus variantes se aplican en la siguiente repetición."
	_adc_hint.add_theme_font_size_override("font_size", 12)
	_adc_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adc_hint.add_theme_color_override("font_color", Color(0.72, 0.79, 0.87))
	adc_column.add_child(_adc_hint)
	_adc_obs = RichTextLabel.new()
	_adc_obs.bbcode_enabled = true
	_adc_obs.selection_enabled = true
	_adc_obs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_adc_obs.add_theme_font_size_override("normal_font_size", 13)
	adc_column.add_child(_adc_obs)
	_adc_stats = Label.new()
	_adc_stats.add_theme_font_size_override("font_size", 12)
	_adc_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adc_stats.add_theme_color_override("font_color", Color(0.7, 0.77, 0.85))
	adc_column.add_child(_adc_stats)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	var restart_button := Button.new()
	restart_button.text = "Reiniciar (R)"
	restart_button.add_theme_font_size_override("font_size", 13)
	restart_button.pressed.connect(_on_restart_pressed)
	footer.add_child(restart_button)
	var footer_note := Label.new()
	footer_note.text = "Escena de prueba no canónica · sin STT/TTS"
	footer_note.add_theme_font_size_override("font_size", 11)
	footer_note.add_theme_color_override("font_color", Color(0.55, 0.62, 0.7))
	footer.add_child(footer_note)

func _restart_scene(write_log: bool = true) -> void:
	_adc_generation += 1
	_adc_pending_payload = {}
	_engine.restart()
	_transcript_entries.clear()
	_append_entry("npc", "Marcelino", _engine.intro_line())
	_render_transcript()
	_selected_index = 0
	_rebuild_options()
	_refresh_adc_panel()
	if write_log:
		_write_log("restart", {"model": _model_path, "adc_llm": _adc_llm})

func _on_restart_pressed() -> void:
	_restart_scene(true)

func _append_entry(kind: String, speaker: String, text: String) -> void:
	_transcript_entries.append({"kind": kind, "speaker": speaker, "text": text})
	_render_transcript()

func _render_transcript() -> void:
	var parts: Array[String] = []
	for entry in _transcript_entries:
		var kind := str(entry.get("kind", ""))
		var speaker := _escape_bbcode(str(entry.get("speaker", "")))
		var text := _escape_bbcode(str(entry.get("text", "")))
		if kind == "player":
			parts.append("[color=#f0d264]Tú:[/color] %s\n" % text)
		elif kind == "npc":
			parts.append("[color=#7fd6a4]%s:[/color] %s\n" % [speaker, text])
		else:
			parts.append("[color=#8fa7c4]%s[/color]\n" % text)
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
		button.text = "%d. %s" % [index + 1, str(choice.get("label", ""))]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0.0, 38.0)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 15)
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

func _on_option_pressed(option_id: String) -> void:
	if _engine.ended:
		return
	var result := _engine.choose_option(option_id)
	if result.is_empty():
		return
	_append_entry("player", "Tú", str(result.get("player_text", "")))
	_append_entry("npc", str(result.get("speaker", "Marcelino")), str(result.get("npc_text", "")))
	if bool(result.get("ended", false)):
		_append_entry("system", "", "— Fin de la escena. Pulsa Reiniciar (R) para volver a empezar. —")
	_write_log("turn", result)
	_selected_index = 0
	_rebuild_options()
	_refresh_adc_panel()
	if not _engine.ended:
		var should_schedule := bool(result.get("repeat", false)) or _engine.turn_count == 2 or (_engine.turn_count % 4 == 0)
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
	_adc_thread = Thread.new()
	var start_error := _adc_thread.start(Callable(self, "_adc_worker").bind(payload), Thread.PRIORITY_LOW)
	if start_error != OK:
		_adc_thread = null
		_adc_busy = false
		var fallback := _fallback_proposal(payload)
		_handle_adc_result({"ok": false, "proposal": fallback, "ms": 0, "error": "thread_start", "generation": int(payload.get("generation", -1))})
		return
	_refresh_adc_panel()

func _adc_worker(payload: Dictionary) -> Dictionary:
	var generation := int(payload.get("generation", -1))
	if _backend == null or not _adc_llm:
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": 0, "error": "no_llm", "generation": generation}
	var result: Dictionary = _backend.chat_free(ADC_SYSTEM_PROMPT, JSON.stringify(payload), 360, 0.5, 4242, [])
	var elapsed := int(result.get("ms", 0))
	if not bool(result.get("ok", false)):
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": elapsed, "error": str(result.get("error", "llm_error")), "generation": generation}
	var text := str(result.get("text", ""))
	var proposal := _parse_json_object(text)
	if proposal.is_empty():
		return {"ok": false, "proposal": _fallback_proposal(payload), "ms": elapsed, "error": "invalid_json", "raw": text, "generation": generation}
	proposal["observation"] = _observation_from_payload(payload)
	return {"ok": true, "proposal": proposal, "ms": elapsed, "raw": text, "generation": generation}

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

func _observation_from_payload(payload: Dictionary) -> String:
	var events: Array = payload.get("recent_events", []) if payload.get("recent_events", []) is Array else []
	if events.is_empty():
		return "El ADC observa la escena: Marcelino custodia la puerta y dosifica la información con sequedad."
	var last: Dictionary = events[events.size() - 1] if events[events.size() - 1] is Dictionary else {}
	var text := str(last.get("option_text", "")).strip_edges()
	if text.length() > 90:
		text = text.substr(0, 87).strip_edges() + "…"
	var visits := int(last.get("visit_count", 1))
	if visits > 1:
		return "El jugador insiste en «%s» (visita %d); Marcelino responde con otra variante para no repetirse." % [text, visits]
	return "El jugador elige «%s»; Marcelino responde en personaje y el ADC lo registra para la escena." % text

func _fallback_proposal(payload: Dictionary) -> Dictionary:
	return {"observation": _observation_from_payload(payload), "variants": []}

func _handle_adc_result(result: Dictionary) -> void:
	var generation := int(result.get("generation", -1))
	if generation != _adc_generation:
		return
	var proposal: Dictionary = result.get("proposal", {}) if result.get("proposal", {}) is Dictionary else {}
	if str(proposal.get("observation", "")).strip_edges() == "":
		proposal["observation"] = str(_fallback_proposal(_engine.build_adc_payload()).get("observation", ""))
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
		"variants": proposal.get("variants", []),
	})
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

func _refresh_adc_status() -> void:
	if _adc_status == null:
		return
	if _adc_thread != null:
		_adc_status.text = "● ADC analizando en segundo plano (hilo baja prioridad)" + ".".repeat(_adc_dots)
		_adc_status.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	elif not _adc_llm:
		_adc_status.text = "● ADC local sin LLM · variantes autorales activas"
		_adc_status.add_theme_color_override("font_color", Color(0.78, 0.72, 0.9))
	else:
		_adc_status.text = "● ADC listo · esperando la próxima señal"
		_adc_status.add_theme_color_override("font_color", Color(0.55, 0.86, 0.68))

func _refresh_adc_panel() -> void:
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
	for id in _engine.visit_counts:
		repeats += maxi(0, int(_engine.visit_counts[id]) - 1)
	_adc_stats.text = "Turnos: %d · Repeticiones: %d · Variantes ADC: %d\nModelo: %s" % [
		_engine.turn_count,
		repeats,
		_engine.adc_variant_count(),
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

func _run_autoplay() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await _autoplay_press(KEY_1)
	await _autoplay_press(KEY_2)
	await _autoplay_press(KEY_2)
	if int(_engine.visit_counts.get("fuente", 0)) != 2:
		_autoplay_errors.append("repeticion_no_registrada")
	var deadline := Time.get_ticks_msec() + 40000
	while _adc_completed_count < 1 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if _adc_completed_count < 1:
		_autoplay_errors.append("adc_timeout")
	await _autoplay_press(KEY_2)
	_stop_adc_thread()
	_refresh_adc_panel()
	await get_tree().create_timer(0.3).timeout
	if int(_engine.visit_counts.get("fuente", 0)) != 3:
		_autoplay_errors.append("tercera_visita_no_registrada")
	var labels: Array[String] = []
	var replies: Array[String] = []
	for event in _engine.ledger:
		if str(event.get("option_id", "")) == "fuente":
			labels.append(str(event.get("option_text", "")))
			replies.append(str(event.get("reply_text", "")))
	if _unique_count(labels) < 2 or _unique_count(replies) < 2:
		_autoplay_errors.append("variantes_no_distintas")
	if _engine.adc_observations.is_empty():
		_autoplay_errors.append("adc_sin_observacion")
	var used_adc := false
	for event in _engine.ledger:
		if str(event.get("option_id", "")) == "fuente" and (bool(event.get("used_adc_label", false)) or bool(event.get("used_adc_reply", false))):
			used_adc = true
	await _capture_if_needed()
	if _autoplay_errors.is_empty():
		print("DIALOGUE_SPIKE_UI_OK options=6 turns=%d repeats=%d distinct_labels=%d distinct_replies=%d adc_llm=%s adc_observations=%d adc_variants=%d used_adc=%s model=%s" % [
			_engine.turn_count,
			maxi(0, int(_engine.visit_counts.get("fuente", 0)) - 1),
			_unique_count(labels),
			_unique_count(replies),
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

func _unique_count(values: Array[String]) -> int:
	var seen: Dictionary = {}
	for value in values:
		seen[value] = true
	return seen.size()

func _capture_if_needed() -> void:
	if _screenshot_path == "":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_screenshot_path.get_base_dir())
	var image := get_viewport().get_texture().get_image()
	var save_error := image.save_png(_screenshot_path)
	if save_error != OK:
		_autoplay_errors.append("screenshot_%s" % error_string(save_error))
