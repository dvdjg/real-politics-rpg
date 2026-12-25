extends Control
## Para qué sirve: laboratorio de voz ampliado con fichas psicológicas completas, varios NPC/quests, Amo del Calabozo, modelo directo, PTT y turnos autónomos.
## Quién la usa: el usuario en Windows (`real-politics.exe -- --voice-spike`) y QA; el estado/prompts viven en `VoiceLabEngine`.
## Necesita: `VoiceLabEngine`, Qwen3-1.7B local, Whisper/Piper opcionales; sin voz externa sigue en texto y SAPI.
## Límites: trama y fichas de prueba no canónicas; el chat es libre (sin whitelist de acciones); el turno LLM final es síncrono en un hilo.

const TITLE := "Laboratorio de agentes · fichas completas, quests, Amo y modelo directo"
const AUDIO_CONFIG_PATH := "user://voice_spike/audio_devices_lab.cfg"
const DEFAULT_DEVICE_TEXT := "Predeterminado del sistema"
const WHISPER_PROMPT := "Auditoría del expediente de la fuente en el ayuntamiento. Marcelino, Nieves y Roque. Hola, buenos días."
const BUSY_TEXT := {"stt": "Transcribiendo audio…", "chat": "El personaje está pensando con todo su contexto…", "auto": "El personaje decide su turno autónomo…", "tts": "Generando voz…"}

var _engine: VoiceLabEngine
var _backend: NativeLLMBackend
var _model_path: String = ""
var _llm_loaded: bool = false
var _active_id: String = "marcelino"
var _busy: bool = false
var _busy_kind: String = ""
var _busy_dots: int = 0
var _busy_timer: float = 0.0
var _job_thread: Thread
var _pending_text: String = ""
var _last_assistant_reply: String = ""
var _pending_id: String = ""
var _transcript_entries: Array[Dictionary] = []
var _provisional_entry: int = -1
var _transcript: RichTextLabel
var _dossier: RichTextLabel
var _status: Label
var _context_info: Label
var _job_label: Label
var _text_input: LineEdit
var _send_button: Button
var _talk_button: Button
var _auto_button: Button
var _restart_button: Button
var _report_button: Button
var _tts_toggle: CheckButton
var _prov_voice_toggle: CheckButton
var _mic_option: OptionButton
var _speaker_option: OptionButton
var _level_meter: ProgressBar
var _level_label: Label
var _context_buttons: Dictionary = {}
var _last_prompt_preview: String = ""

var _recording: bool = false
var _recording_started_ms: int = 0
var _recording_counter: int = 0
var _max_observed_level: float = 0.0
var _level_value: float = 0.0
var _fallback_attempted: bool = false
var _capture_bus: int = -1
var _recorder: AudioEffectRecord
var _capture: AudioEffectCapture
var _mic_player: AudioStreamPlayer
var _audio_player: AudioStreamPlayer
var _whisper_bin: String = ""
var _whisper_model: String = ""
var _piper_bin: String = ""
var _piper_voice: String = ""
var _piper_pythonpath: String = ""
var _tts_voice_id: String = ""
var _stt_ms_last: int = 0
var _tts_engine_last: String = ""
var _tts_counter: int = 0
var _session_log_path: String = ""
var _screenshot_path: String = ""
var _autoplay_errors: Array[String] = []
var _suppress_audio_save: bool = false
var _last_llm_ms: int = 0
var _last_reused_tokens: int = 0
var _pending_tts_text: String = ""
var _mute_playback: bool = false
var _tts_verified_count: int = 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_engine = VoiceLabEngine.new()
	_active_id = _engine.active_id
	_mute_playback = OS.get_environment("RP_LAB_AUTOPLAY") == "1" or OS.get_environment("RP_VOICE_MUTE") == "1"
	_model_path = _resolve_file(["RP_VOICE_MODEL", "RP_LLM_MODEL", "PHASE5_MODEL"], [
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
	_backend = NativeLLMBackend.new()
	_llm_loaded = _model_path != "" and _backend.configure(_model_path, 3072, 192, 0.35, 8)
	if not _llm_loaded:
		_backend = null
	_resolve_audio_tools()
	_build_ui()
	_setup_audio()
	_open_session_log()
	_render_transcript()
	_select_context("marcelino", false)
	_job_label.text = "Listo. Habla o escribe; el personaje lee su ficha, su historia y su entorno."
	_screenshot_path = OS.get_environment("RP_LAB_SCREENSHOT")
	if OS.get_environment("RP_LAB_AUTOPLAY") == "1":
		call_deferred("_run_autoplay")
	elif _screenshot_path != "":
		call_deferred("_capture_and_quit")

func _process(delta: float) -> void:
	_update_audio_meter(delta)
	_maybe_fallback_microphone()
	_update_job_feedback(delta)
	if _job_thread != null and not _job_thread.is_alive():
		var kind := _busy_kind
		var result: Variant = _job_thread.wait_to_finish()
		_job_thread = null
		_handle_job_result(kind, result)

func _input(event: InputEvent) -> void:
	if not _recording:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_stop_recording()
	elif event is InputEventScreenTouch and not event.pressed:
		_stop_recording()
	elif event.is_action_pressed("ui_cancel"):
		_stop_recording()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _recording:
		_stop_recording()

func _resolve_file(env_names: Array, candidates: Array) -> String:
	for env_name in env_names:
		var value := OS.get_environment(str(env_name))
		if value != "" and FileAccess.file_exists(value):
			return value
	for candidate in candidates:
		if candidate != "" and FileAccess.file_exists(str(candidate)):
			return str(candidate)
	return ""

func _resolve_audio_tools() -> void:
	_whisper_bin = _resolve_file(["RP_WHISPER_BIN"], [
		ProjectSettings.globalize_path("res://../../../../builds/voice/whisper-build/bin/whisper-cli.exe").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/whisper-build/bin/whisper-cli.exe").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/whisper-build/bin/whisper-cli.exe").simplify_path(),
	])
	_whisper_model = _resolve_file(["RP_WHISPER_MODEL"], [
		ProjectSettings.globalize_path("res://../../../../builds/voice/ggml-small-q5_1.bin").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/ggml-small-q5_1.bin").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/ggml-small-q5_1.bin").simplify_path(),
		ProjectSettings.globalize_path("res://../../../../builds/voice/ggml-base-q5_1.bin").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/ggml-base-q5_1.bin").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/ggml-base-q5_1.bin").simplify_path(),
	])
	_piper_bin = _resolve_file(["RP_PIPER_BIN"], [
		ProjectSettings.globalize_path("res://../../../../builds/voice/piper_wheel/bin/piper.exe").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/piper_wheel/bin/piper.exe").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/piper_wheel/bin/piper.exe").simplify_path(),
	])
	_piper_voice = _resolve_file(["RP_PIPER_VOICE"], [
		ProjectSettings.globalize_path("res://../../../../builds/voice/piper_voices/es_ES-davefx-medium.onnx").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/piper_voices/es_ES-davefx-medium.onnx").simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/piper_voices/es_ES-davefx-medium.onnx").simplify_path(),
	])
	_piper_pythonpath = OS.get_environment("RP_PIPER_PYTHONPATH")
	if _piper_pythonpath == "":
		for candidate in [
			ProjectSettings.globalize_path("res://../../../../builds/voice/piper_wheel").simplify_path(),
			OS.get_executable_path().get_base_dir().path_join("../../../../../builds/voice/piper_wheel").simplify_path(),
			OS.get_executable_path().get_base_dir().path_join("../../../../../../builds/voice/piper_wheel").simplify_path(),
		]:
			if DirAccess.dir_exists_absolute(str(candidate)):
				_piper_pythonpath = str(candidate)
				break
	for voice in DisplayServer.tts_get_voices():
		if str(voice.get("language", "")).to_lower().begins_with("es"):
			_tts_voice_id = str(voice.get("id", ""))
			break
	if _piper_pythonpath != "":
		var current_pythonpath := OS.get_environment("PYTHONPATH")
		if current_pythonpath.find(_piper_pythonpath) < 0:
			var separator := ";" if OS.get_name() == "Windows" else ":"
			OS.set_environment("PYTHONPATH", _piper_pythonpath + (separator + current_pythonpath if current_pythonpath != "" else ""))

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.07, 0.09)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	column.add_child(_status)
	var context_row := HBoxContainer.new()
	context_row.add_theme_constant_override("separation", 6)
	column.add_child(context_row)
	for id in _engine.context_ids():
		var button := Button.new()
		var info := _engine.profile(str(id))
		button.text = str(info.get("name", id))
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_context_pressed.bind(str(id)))
		context_row.add_child(button)
		_context_buttons[str(id)] = button
	var status_spacer := Control.new()
	status_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_row.add_child(status_spacer)
	_restart_button = Button.new()
	_restart_button.text = "Reiniciar memoria"
	_restart_button.add_theme_font_size_override("font_size", 13)
	_restart_button.pressed.connect(_on_restart_pressed)
	context_row.add_child(_restart_button)
	_report_button = Button.new()
	_report_button.text = "Guardar informe"
	_report_button.add_theme_font_size_override("font_size", 13)
	_report_button.pressed.connect(_on_report_pressed)
	context_row.add_child(_report_button)
	_context_info = Label.new()
	_context_info.add_theme_font_size_override("font_size", 12)
	_context_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context_info.add_theme_color_override("font_color", Color(0.78, 0.84, 0.91))
	column.add_child(_context_info)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	column.add_child(body)
	var transcript_panel := PanelContainer.new()
	transcript_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	transcript_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.14, 0.96)))
	body.add_child(transcript_panel)
	var transcript_margin := _panel_margin(10)
	transcript_panel.add_child(transcript_margin)
	_transcript = RichTextLabel.new()
	_transcript.bbcode_enabled = true
	_transcript.scroll_following = true
	_transcript.selection_enabled = true
	_transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_transcript.add_theme_font_size_override("normal_font_size", 15)
	transcript_margin.add_child(_transcript)
	var dossier_panel := PanelContainer.new()
	dossier_panel.custom_minimum_size = Vector2(500.0, 0.0)
	dossier_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.96)))
	body.add_child(dossier_panel)
	var dossier_margin := _panel_margin(10)
	dossier_panel.add_child(dossier_margin)
	var dossier_column := VBoxContainer.new()
	dossier_column.add_theme_constant_override("separation", 4)
	dossier_margin.add_child(dossier_column)
	var dossier_title := Label.new()
	dossier_title.text = "Ficha psicológica, memoria y contexto"
	dossier_title.add_theme_font_size_override("font_size", 16)
	dossier_column.add_child(dossier_title)
	_dossier = RichTextLabel.new()
	_dossier.bbcode_enabled = false
	_dossier.selection_enabled = true
	_dossier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dossier.add_theme_font_size_override("normal_font_size", 12)
	dossier_column.add_child(_dossier)

	var controls := PanelContainer.new()
	controls.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.14, 0.96)))
	column.add_child(controls)
	var control_margin := _panel_margin(7)
	controls.add_child(control_margin)
	var control_column := VBoxContainer.new()
	control_column.add_theme_constant_override("separation", 5)
	control_margin.add_child(control_column)
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	control_column.add_child(input_row)
	_text_input = LineEdit.new()
	_text_input.placeholder_text = "Escribe al personaje/contexto activo y pulsa Intro o Enviar…"
	_text_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_input.add_theme_font_size_override("font_size", 16)
	_text_input.text_submitted.connect(_on_text_submitted)
	input_row.add_child(_text_input)
	_send_button = Button.new()
	_send_button.text = "Enviar"
	_send_button.pressed.connect(_on_send_pressed)
	input_row.add_child(_send_button)
	_talk_button = Button.new()
	_talk_button.text = "Hablar (mantener PTT)"
	_talk_button.button_down.connect(_on_talk_down)
	_talk_button.button_up.connect(_on_talk_up)
	input_row.add_child(_talk_button)
	_auto_button = Button.new()
	_auto_button.text = "Turno autónomo (LLM)"
	_auto_button.pressed.connect(_on_autonomous_pressed)
	input_row.add_child(_auto_button)
	_job_label = Label.new()
	_job_label.text = "Listo."
	_job_label.add_theme_font_size_override("font_size", 12)
	_job_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.80))
	control_column.add_child(_job_label)
	var device_row := HBoxContainer.new()
	device_row.add_theme_constant_override("separation", 6)
	control_column.add_child(device_row)
	var mic_label := Label.new()
	mic_label.text = "Micrófono:"
	mic_label.add_theme_font_size_override("font_size", 13)
	device_row.add_child(mic_label)
	_mic_option = OptionButton.new()
	_mic_option.custom_minimum_size = Vector2(250.0, 0.0)
	_mic_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_option.item_selected.connect(_on_mic_device_selected)
	device_row.add_child(_mic_option)
	var speaker_label := Label.new()
	speaker_label.text = "Altavoces:"
	speaker_label.add_theme_font_size_override("font_size", 13)
	device_row.add_child(speaker_label)
	_speaker_option = OptionButton.new()
	_speaker_option.custom_minimum_size = Vector2(250.0, 0.0)
	_speaker_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_option.item_selected.connect(_on_speaker_device_selected)
	device_row.add_child(_speaker_option)
	_level_label = Label.new()
	_level_label.text = "Nivel:"
	_level_label.add_theme_font_size_override("font_size", 12)
	device_row.add_child(_level_label)
	_level_meter = ProgressBar.new()
	_level_meter.custom_minimum_size = Vector2(140.0, 17.0)
	_level_meter.max_value = 100.0
	_level_meter.show_percentage = false
	var meter_bg := StyleBoxFlat.new()
	meter_bg.bg_color = Color(0.08, 0.10, 0.13)
	meter_bg.border_color = Color(0.30, 0.36, 0.44)
	meter_bg.set_border_width_all(1)
	meter_bg.set_corner_radius_all(3)
	var meter_fill := StyleBoxFlat.new()
	meter_fill.bg_color = Color(0.30, 0.82, 0.48)
	meter_fill.set_corner_radius_all(3)
	_level_meter.add_theme_stylebox_override("background", meter_bg)
	_level_meter.add_theme_stylebox_override("fill", meter_fill)
	device_row.add_child(_level_meter)
	var options_row := HBoxContainer.new()
	options_row.add_theme_constant_override("separation", 12)
	control_column.add_child(options_row)
	_tts_toggle = CheckButton.new()
	_tts_toggle.text = "Voz TTS"
	_tts_toggle.button_pressed = true
	options_row.add_child(_tts_toggle)
	_prov_voice_toggle = CheckButton.new()
	_prov_voice_toggle.text = "Voz rápida provisional (SAPI)"
	_prov_voice_toggle.button_pressed = false
	options_row.add_child(_prov_voice_toggle)
	var direct_note := Label.new()
	direct_note.text = "Chat libre: el LLM lee la ficha completa, historial y estado; Turno autónomo usa el LLM como cerebro del NPC."
	direct_note.add_theme_font_size_override("font_size", 12)
	direct_note.add_theme_color_override("font_color", Color(0.62, 0.70, 0.79))
	options_row.add_child(direct_note)
	_audio_player = AudioStreamPlayer.new()
	add_child(_audio_player)

func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.32, 0.38, 0.46, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style

func _panel_margin(amount: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", amount)
	margin.add_theme_constant_override("margin_top", amount)
	margin.add_theme_constant_override("margin_right", amount)
	margin.add_theme_constant_override("margin_bottom", amount)
	return margin

func _setup_audio() -> void:
	_create_capture_bus()
	_populate_audio_devices()
	_restart_microphone_stream()
	AudioServer.set_input_device_active(true)
	_update_talk_button()

func _create_capture_bus() -> void:
	_capture_bus = AudioServer.bus_count
	AudioServer.add_bus(_capture_bus)
	AudioServer.set_bus_name(_capture_bus, "VoiceLabCapture")
	AudioServer.set_bus_volume_db(_capture_bus, -80.0)
	_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(_capture_bus, _capture)
	_recorder = AudioEffectRecord.new()
	AudioServer.add_bus_effect(_capture_bus, _recorder)

func _teardown_capture_pipeline() -> void:
	if _recorder != null:
		_recorder.set_recording_active(false)
	if _mic_player != null:
		_mic_player.stop()
		if _mic_player.get_parent() != null:
			_mic_player.get_parent().remove_child(_mic_player)
		_mic_player.queue_free()
		_mic_player = null
	AudioServer.set_input_device_active(false)
	if _capture_bus >= 0:
		AudioServer.remove_bus(_capture_bus)
	_capture_bus = -1
	_recorder = null
	_capture = null

func _restart_microphone_stream() -> void:
	if _recorder == null or _capture_bus < 0:
		return
	if _mic_player != null:
		_mic_player.stop()
		if _mic_player.get_parent() != null:
			_mic_player.get_parent().remove_child(_mic_player)
		_mic_player.queue_free()
	_mic_player = AudioStreamPlayer.new()
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = "VoiceLabCapture"
	add_child(_mic_player)
	_mic_player.play()
	_capture.clear_buffer()
	_recorder.set_recording_active(false)

func _update_audio_meter(delta: float) -> void:
	var target := 0.0
	if _capture != null:
		var frames := _capture.get_buffer(_capture.get_frames_available())
		if frames.size() > 0 and _recording:
			var sum_squares := 0.0
			var peak := 0.0
			for frame_value in frames:
				var frame: Vector2 = frame_value
				var amplitude := maxf(absf(frame.x), absf(frame.y))
				peak = maxf(peak, amplitude)
				sum_squares += amplitude * amplitude
			target = clampf(maxf(sqrt(sum_squares / float(frames.size())) * 6.0, peak * 2.5), 0.0, 1.0)
	if not _recording:
		target = 0.0
	_level_value = lerpf(_level_value, target, clampf(delta * 18.0, 0.0, 1.0))
	if _recording:
		_max_observed_level = maxf(_max_observed_level, _level_value)
	if _level_meter != null:
		_level_meter.value = _level_value * 100.0
	if _level_label != null:
		_level_label.text = "● REC" if _recording else "Nivel:"
		_level_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.35) if _recording else Color(0.75, 0.8, 0.86))

func _update_job_feedback(delta: float) -> void:
	if _job_label == null:
		return
	if _busy:
		_busy_timer += delta
		if _busy_timer >= 0.35:
			_busy_timer = 0.0
			_busy_dots = (_busy_dots + 1) % 4
		_job_label.text = str(BUSY_TEXT.get(_busy_kind, "Procesando…")) + ".".repeat(_busy_dots)
	elif _recording:
		_job_label.text = "Grabando… suelta para transcribir (Esc cancela)."
	else:
		_job_label.text = "Listo."

func _render_transcript() -> void:
	var parts: Array[String] = []
	for entry in _transcript_entries:
		match str(entry.get("kind", "")):
			"system":
				parts.append("[color=#8fa7c4]%s[/color]\n\n" % str(entry.get("text", "")))
			"stt":
				parts.append("[color=#9fb0c4]STT (%d ms): %s[/color]\n" % [int(entry.get("ms", 0)), str(entry.get("text", ""))])
			"player":
				parts.append("[color=#f0d264]Tú → %s:[/color] %s\n" % [str(entry.get("target", "")), str(entry.get("text", ""))])
			"provisional":
				parts.append("[color=#d9b8ff]%s (provisional):[/color] [color=#c9a7ff]%s[/color]\n" % [str(entry.get("name", "")), str(entry.get("text", ""))])
			"turn":
				parts.append("[color=#7fd6a4]%s:[/color] %s\n" % [str(entry.get("name", "")), str(entry.get("text", ""))])
	_transcript.text = "".join(parts)

func _append_system(text: String) -> void:
	_transcript_entries.append({"kind": "system", "text": text})
	_render_transcript()

func _append_stt(text: String, ms: int) -> void:
	_transcript_entries.append({"kind": "stt", "text": text, "ms": ms})
	_render_transcript()

func _append_player(target_name: String, text: String) -> void:
	_transcript_entries.append({"kind": "player", "target": target_name, "text": text})
	_render_transcript()

func _append_provisional(name: String, text: String) -> void:
	_transcript_entries.append({"kind": "provisional", "name": name, "text": text})
	_provisional_entry = _transcript_entries.size() - 1
	_render_transcript()

func _replace_provisional(name: String, text: String) -> void:
	var final_entry := {"kind": "turn", "name": name, "text": text}
	if _provisional_entry >= 0 and _provisional_entry < _transcript_entries.size():
		_transcript_entries[_provisional_entry] = final_entry
	else:
		_transcript_entries.append(final_entry)
	_provisional_entry = -1
	_render_transcript()

func _refresh_dossier() -> void:
	var info := _engine.profile(_active_id)
	var dossier_text := _engine.dossier(_active_id)
	if _last_prompt_preview != "":
		dossier_text += "\n\nÚLTIMO CONTEXTO ENVIADO AL LLM (extracto):\n" + _last_prompt_preview
	_dossier.text = dossier_text
	_context_info.text = "%s\n%s" % [str(info.get("scene_title", "")), str(info.get("scene_description", ""))]
	var state := _engine.state(_active_id)
	_status.text = "Contexto: %s · Ubicación: %s · Actividad: %s · LLM: %s (%s) · Historial: %d mensajes · Turnos autónomos: sí" % [
		str(info.get("name", "")),
		str(state.get("location", "")),
		str(state.get("activity", "")),
		"activo" if _llm_loaded else "NO cargado",
		_model_path.get_file() if _model_path != "" else "sin modelo",
		(_engine.histories.get(_active_id, []) as Array).size(),
	]
	for id in _context_buttons:
		var button: Button = _context_buttons[id]
		button.disabled = _busy
		button.modulate = Color(1.0, 0.86, 0.45) if str(id) == _active_id else Color.WHITE

func _select_context(id: String, log_switch: bool = true) -> void:
	if not _engine.select_context(id):
		return
	_active_id = id
	_last_prompt_preview = ""
	if log_switch:
		var info := _engine.profile(id)
		_append_system("— Contexto activo: %s —\n%s" % [str(info.get("name", id)), str(info.get("scene_description", ""))])
	_refresh_dossier()
	_update_talk_button()
	if _text_input != null:
		_text_input.grab_focus()

func _on_context_pressed(id: String) -> void:
	if _busy or _recording:
		return
	_stop_all_speech()
	_select_context(id, true)

func _update_talk_button() -> void:
	if _talk_button == null:
		return
	_talk_button.disabled = _busy or _whisper_bin == "" or _whisper_model == ""
	if _whisper_bin == "" or _whisper_model == "":
		_talk_button.text = "Hablar (STT no instalado)"
	elif _recording:
		_talk_button.text = "Suelta para enviar (grabando)"
	else:
		_talk_button.text = "Hablar (mantener PTT)"

func _set_busy(busy: bool, kind: String = "") -> void:
	_busy = busy
	_busy_kind = kind if busy else ""
	_busy_dots = 0
	_busy_timer = 0.0
	_send_button.disabled = busy
	_text_input.editable = not busy
	_auto_button.disabled = busy
	_restart_button.disabled = busy
	_report_button.disabled = busy
	_tts_toggle.disabled = busy
	_prov_voice_toggle.disabled = busy
	_update_talk_button()
	for id in _context_buttons:
		(_context_buttons[id] as Button).disabled = busy or _recording
	if not busy and _text_input != null:
		_text_input.grab_focus()

func _launch_job(kind: String, callable: Callable) -> void:
	_busy_kind = kind
	_job_thread = Thread.new()
	var start_error := _job_thread.start(callable)
	if start_error != OK:
		_job_thread = null
		_append_system("No se pudo lanzar el trabajo %s: %s" % [kind, error_string(start_error)])
		_set_busy(false)
		_refresh_dossier()

func _chat_worker(system_prompt: String, user_prompt: String, history: Array) -> Dictionary:
	return _backend.chat_free(system_prompt, user_prompt, 160, 0.35, 1234, history)

func _auto_worker(system_prompt: String, user_prompt: String) -> Dictionary:
	return _backend.chat_free(system_prompt, user_prompt, 192, 0.25, 4321)

func _submit_text(raw_text: String) -> void:
	if _busy:
		return
	var text := raw_text.strip_edges()
	if text == "":
		_job_label.text = "Escribe o dicta algo antes de enviar."
		return
	if not _llm_loaded:
		_append_system("El modelo local no está cargado; no puedo responder como cerebro del personaje.")
		return
	_text_input.text = ""
	_start_chat_turn(text)

func _start_chat_turn(text: String) -> void:
	_stop_all_speech()
	var info := _engine.profile(_active_id)
	_pending_id = _active_id
	_pending_text = text
	var name := str(info.get("name", _pending_id))
	_append_player(name, text)
	_append_provisional(name, str(info.get("provisional", "Un momento…")))
	_speak_provisional(str(info.get("provisional", "Un momento…")))
	var prompts := _engine.build_chat_prompt(_pending_id, text)
	var history_value: Array = prompts.get("history", []) if prompts.get("history", []) is Array else []
	_last_prompt_preview = "Sistema (%d caracteres): %s…\nHistorial: %d mensajes\nUsuario: %s" % [str(prompts.get("system", "")).length(), str(prompts.get("system", "")).substr(0, 500), history_value.size(), str(prompts.get("user_prompt", ""))]
	_set_busy(true, "chat")
	_launch_job("chat", Callable(self, "_chat_worker").bind(str(prompts.get("system", "")), str(prompts.get("user_prompt", "")), history_value))

func _stop_all_speech() -> void:
	if not DisplayServer.tts_get_voices().is_empty():
		DisplayServer.tts_stop()
	if _audio_player != null:
		_audio_player.stop()

func _speak_provisional(text: String) -> void:
	if _mute_playback or not _prov_voice_toggle.button_pressed or not _tts_toggle.button_pressed or text.strip_edges() == "":
		return
	if DisplayServer.tts_get_voices().is_empty():
		return
	DisplayServer.tts_speak(text, _tts_voice_id, 50, 1.0, 1.15, 0, true)
	_write_session("provisional_tts", {"text": text})

func _on_text_submitted(text: String) -> void:
	_submit_text(text)

func _on_send_pressed() -> void:
	_submit_text(_text_input.text)

func _on_autonomous_pressed() -> void:
	if _busy or _recording or not _llm_loaded:
		return
	_pending_id = _active_id
	var info := _engine.profile(_active_id)
	var prompts := _engine.build_autonomous_prompt(_pending_id)
	_last_prompt_preview = "Turno autónomo · Sistema (%d caracteres): %s…\nUsuario: %s" % [str(prompts.get("system", "")).length(), str(prompts.get("system", "")).substr(0, 450), str(prompts.get("user_prompt", ""))]
	_append_system("— Turno autónomo de %s (el LLM decide movimiento/interacción) —" % str(info.get("name", _pending_id)))
	_set_busy(true, "auto")
	_launch_job("auto", Callable(self, "_auto_worker").bind(str(prompts.get("system", "")), str(prompts.get("user_prompt", ""))))

func _handle_job_result(kind: String, result_value: Variant) -> void:
	if kind == "stt":
		var result: Dictionary = result_value if result_value is Dictionary else {}
		var raw_text := str(result.get("text", "")).strip_edges()
		var text := _normalize_stt_text(raw_text)
		var text_before_echo := text
		text = VoiceLabEngine.strip_echo_from_text(text, _last_assistant_reply)
		_stt_ms_last = int(result.get("ms", 0))
		_write_session("stt_result", {"raw": raw_text, "normalized": text, "echo_guard_before": text_before_echo, "ms": _stt_ms_last, "exit": result.get("exit_code", -1)})
		if int(result.get("exit_code", 1)) != 0 or text == "":
			if text_before_echo != "" and text == "":
				_append_system("STT solo captó mi propia voz; no envío el turno. Acerca el micro o espera a que termine la voz.")
			else:
				_append_system("STT no entendió el audio (código %d, texto: %s). Habla más cerca del micro o escribe." % [int(result.get("exit_code", 1)), raw_text if raw_text != "" else "vacío"])
			_set_busy(false)
			_refresh_dossier()
			return
		_append_stt(text, _stt_ms_last)
		_start_chat_turn(text)
		return
	if kind == "chat":
		var result: Dictionary = result_value if result_value is Dictionary else {}
		var info := _engine.profile(_pending_id)
		var name := str(info.get("name", _pending_id))
		var reply := VoiceLabEngine.strip_speaker_prefix(name, str(result.get("text", ""))) if bool(result.get("ok", false)) else ""
		if bool(result.get("ok", false)) and reply != "":
			var stats: Dictionary = result.get("stats", {}) if result.get("stats", {}) is Dictionary else {}
			_last_llm_ms = int(result.get("ms", 0))
			_last_reused_tokens = int(stats.get("reused_prompt_tokens", 0))
			_engine.record_exchange(_pending_id, _pending_text, reply)
			_last_assistant_reply = reply
			_replace_provisional(name, reply)
			_write_session("turn", {"id": _pending_id, "user": _pending_text, "reply": reply, "ms": _last_llm_ms, "reused": _last_reused_tokens, "stats": stats})
			_refresh_dossier()
			_update_status_line()
			_stop_all_speech()
			_start_tts_job(reply)
		else:
			var error_text := str(result.get("error", "error_desconocido"))
			if bool(result.get("ok", false)):
				error_text = "empty_response"
			_replace_provisional(name, "[El cerebro del personaje no pudo responder: %s]" % error_text)
			_refresh_dossier()
			_set_busy(false)
		return
	if kind == "auto":
		var result: Dictionary = result_value if result_value is Dictionary else {}
		var info := _engine.profile(_pending_id)
		var name := str(info.get("name", _pending_id))
		if bool(result.get("ok", false)):
			var raw_reply := str(result.get("text", ""))
			var applied := _engine.apply_autonomous_result(_pending_id, raw_reply)
			var visible := "acción=%s · %s" % [str(applied.get("action", "?")), str(applied.get("dialogue", "")) if str(applied.get("dialogue", "")) != "" else str(applied.get("thought", ""))]
			_transcript_entries.append({"kind": "turn", "name": "%s (autónomo)" % name, "text": visible})
			_write_session("autonomous", {"id": _pending_id, "result": applied, "raw": raw_reply})
			_last_prompt_preview = ""
			_refresh_dossier()
			_update_status_line()
		else:
			_append_system("No se pudo completar el turno autónomo: %s" % str(result.get("error", "error")))
		_set_busy(false)
		_refresh_dossier()
		return
	if kind == "tts":
		var result: Dictionary = result_value if result_value is Dictionary else {}
		var wav_path := str(result.get("wav", ""))
		if int(result.get("exit_code", 1)) == 0 and wav_path != "" and FileAccess.file_exists(wav_path):
			var stream: AudioStreamWAV = AudioStreamWAV.load_from_file(wav_path)
			if stream != null:
				_tts_engine_last = "Piper"
				_audio_player.stream = stream
				if not _mute_playback:
					_audio_player.play()
				_tts_verified_count += 1
				var wav_bytes := FileAccess.get_file_as_bytes(wav_path).size()
				_write_session("tts", {"engine": "Piper", "wav": wav_path, "bytes": wav_bytes})
				_set_busy(false)
				_refresh_dossier()
				return
		if int(result.get("exit_code", 1)) != 0 and wav_path != "" and FileAccess.file_exists(wav_path):
			DirAccess.remove_absolute(wav_path)
		_speak_sapi(_pending_tts_text)
		_set_busy(false)
		_refresh_dossier()
		return
	_set_busy(false)
	_refresh_dossier()

func _update_status_line() -> void:
	var info := _engine.profile(_active_id)
	var state := _engine.state(_active_id)
	_status.text = "Contexto: %s · Ubicación: %s · Actividad: %s · LLM: %s (%s) · Historial: %d mensajes · Último turno: %d ms%s" % [
		str(info.get("name", "")),
		str(state.get("location", "")),
		str(state.get("activity", "")),
		"activo" if _llm_loaded else "NO cargado",
		_model_path.get_file() if _model_path != "" else "sin modelo",
		(_engine.histories.get(_active_id, []) as Array).size(),
		_last_llm_ms,
		(" · KV reutilizada: %d tokens" % _last_reused_tokens) if _last_reused_tokens > 0 else "",
	]

func _start_tts_job(text: String) -> void:
	if not _tts_toggle.button_pressed or text.strip_edges() == "":
		_set_busy(false)
		_refresh_dossier()
		return
	_pending_tts_text = text
	if _piper_bin != "" and _piper_voice != "" and _piper_pythonpath != "":
		_busy_kind = "tts"
		_tts_counter += 1
		var work_dir := ProjectSettings.globalize_path("user://voice_spike")
		var cache_dir := OS.get_environment("RP_TTS_CACHE_DIR")
		if cache_dir == "":
			cache_dir = work_dir.path_join("tts_cache")
		DirAccess.make_dir_recursive_absolute(cache_dir)
		var cache_key := (text + "|" + _piper_voice).sha256_text()
		var wav_path := cache_dir.path_join(cache_key + ".wav")
		if FileAccess.file_exists(wav_path):
			var cached_stream: AudioStreamWAV = AudioStreamWAV.load_from_file(wav_path)
			if cached_stream != null and cached_stream.data.size() > 0:
				_tts_engine_last = "Piper-cache"
				_audio_player.stream = cached_stream
				if not _mute_playback:
					_audio_player.play()
				_tts_verified_count += 1
				_write_session("tts_cache_hit", {"key": cache_key})
				_set_busy(false)
				_refresh_dossier()
				return
			DirAccess.remove_absolute(wav_path)
		var text_path := work_dir.path_join("tts_text_input_%d.txt" % _tts_counter)
		_launch_job("tts", Callable(self, "_tts_worker").bind(text, text_path, wav_path))
	else:
		_speak_sapi(text)
		_set_busy(false)
		_refresh_dossier()

func _tts_worker(text: String, text_path: String, wav_path: String) -> Dictionary:
	var file := FileAccess.open(text_path, FileAccess.WRITE)
	if file == null:
		return {"exit_code": 1, "wav": ""}
	file.store_string(text)
	file.close()
	var output: Array = []
	var exit_code := OS.execute(_piper_bin, ["--model", _piper_voice, "--input_file", text_path, "--output_file", wav_path], output, true)
	if exit_code == 0:
		var wav_file := FileAccess.open(wav_path, FileAccess.READ)
		if wav_file == null or wav_file.get_length() <= 44:
			exit_code = 1
		elif wav_file != null:
			wav_file.close()
		if exit_code != 0 and FileAccess.file_exists(wav_path):
			DirAccess.remove_absolute(wav_path)
	return {"exit_code": exit_code, "wav": wav_path if exit_code == 0 else ""}

func _speak_sapi(text: String) -> void:
	if _mute_playback:
		_tts_engine_last = "SAPI-muted"
		return
	if DisplayServer.tts_get_voices().is_empty():
		_tts_engine_last = "no disponible"
		return
	_tts_engine_last = "SAPI"
	DisplayServer.tts_speak(text, _tts_voice_id, 50, 1.0, 1.1, 0, true)

func _on_talk_down() -> void:
	if _busy or _recording or _recorder == null or _whisper_bin == "" or _whisper_model == "":
		return
	_stop_all_speech()
	_recording = true
	_recording_started_ms = Time.get_ticks_msec()
	_level_value = 0.0
	_max_observed_level = 0.0
	_fallback_attempted = false
	if _capture != null:
		_capture.clear_buffer()
	_recorder.set_recording_active(true)
	_update_talk_button()

func _on_talk_up() -> void:
	_stop_recording()

func _stop_recording() -> void:
	if not _recording:
		return
	_recording = false
	_update_talk_button()
	if _recorder != null:
		_recorder.set_recording_active(false)
	var stream: AudioStreamWAV = _recorder.get_recording() if _recorder != null else null
	if stream == null:
		_append_system("No se pudo obtener la grabación del micrófono. Revisa el dispositivo o permiso.")
		return
	var record_ms := Time.get_ticks_msec() - _recording_started_ms
	if record_ms < 250:
		_append_system("Grabación demasiado corta (%d ms): mantén pulsado Hablar mientras hablas y suelta al terminar." % record_ms)
		return
	_recording_counter += 1
	var wav_dir := ProjectSettings.globalize_path("user://voice_lab")
	DirAccess.make_dir_recursive_absolute(wav_dir)
	var wav_path := wav_dir.path_join("input_%d.wav" % _recording_counter)
	var save_error := stream.save_to_wav(wav_path)
	if save_error != OK:
		_append_system("No se pudo guardar el audio: %s" % error_string(save_error))
		return
	_write_session("ptt_recorded", {"ms": record_ms, "wav": wav_path})
	_set_busy(true, "stt")
	_launch_job("stt", Callable(self, "_stt_worker").bind(wav_path))

func _stt_worker(wav_path: String) -> Dictionary:
	var start_ms := Time.get_ticks_msec()
	var text_base := wav_path.get_basename()
	var txt_path := text_base + ".txt"
	if FileAccess.file_exists(txt_path):
		DirAccess.remove_absolute(txt_path)
	var threads := clampi(maxi(4, OS.get_processor_count()), 4, 8)
	var output: Array = []
	var exit_code := OS.execute(_whisper_bin, [
		"-m", _whisper_model, "-f", wav_path, "-nt", "-t", str(threads), "-l", "es", "-sns",
		"--prompt", WHISPER_PROMPT, "-otxt", "-of", text_base,
	], output, true)
	var transcript := ""
	if FileAccess.file_exists(txt_path):
		transcript = FileAccess.get_file_as_string(txt_path).strip_edges()
	if transcript == "":
		transcript = _clean_whisper_output(output)
	return {"exit_code": exit_code, "ms": Time.get_ticks_msec() - start_ms, "text": transcript}

func _clean_whisper_output(output: Array) -> String:
	var collected: Array[String] = []
	for raw_line in output:
		for piece in str(raw_line).replace("\r\n", "\n").replace("\r", "\n").split("\n"):
			var line := piece.strip_edges()
			if line == "":
				continue
			if line.begins_with("whisper") or line.begins_with("ggml_") or line.begins_with("system_info") or line.begins_with("main:") or line.begins_with("read_audio") or line.begins_with("error:") or line.begins_with("warning:"):
				continue
			collected.append(line)
	return " ".join(collected).strip_edges()

func _normalize_stt_text(raw_text: String) -> String:
	var text := raw_text.strip_edges()
	if text == "":
		return ""
	var lower := text.to_lower()
	for marker in ["[música]", "[musica]", "[blank_audio]", "[silencio]", "[inaudible]", "(música)", "(musica)"]:
		lower = lower.replace(marker, "")
	if lower.strip_edges() == "":
		return ""
	if lower.begins_with("[") and lower.ends_with("]"):
		return ""
	return text

func _populate_audio_devices() -> void:
	var mic_devices := _device_names(AudioServer.get_input_device_list())
	var speaker_devices := _device_names(AudioServer.get_output_device_list())
	var saved := _load_audio_preferences()
	_fill_device_option(_mic_option, mic_devices, str(saved.get("microphone", "")))
	_fill_device_option(_speaker_option, speaker_devices, str(saved.get("speakers", "")))
	_apply_selected_devices(false)

func _device_names(raw_devices: Variant) -> Array[String]:
	var names: Array[String] = []
	if raw_devices is PackedStringArray:
		for raw_name in raw_devices:
			var device_name := str(raw_name).strip_edges()
			if device_name != "" and not names.has(device_name):
				names.append(device_name)
	elif raw_devices is Array:
		for raw_name in raw_devices:
			var device_name := str(raw_name).strip_edges()
			if device_name != "" and not names.has(device_name):
				names.append(device_name)
	return names

func _fill_device_option(option: OptionButton, devices: Array[String], saved: String) -> void:
	option.clear()
	var values: Array[String] = ["Default"]
	for device_name in devices:
		if device_name != "Default" and not values.has(device_name):
			values.append(device_name)
	for index in range(values.size()):
		var value := values[index]
		option.add_item(DEFAULT_DEVICE_TEXT if value == "Default" else value)
		option.set_item_metadata(index, value)
	var target_index := 0
	if saved != "" and values.has(saved):
		target_index = values.find(saved)
	option.select(target_index)

func _selected_device_value(option: OptionButton) -> String:
	if option == null or option.item_count == 0 or option.selected < 0:
		return ""
	var metadata: Variant = option.get_item_metadata(option.selected)
	return str(metadata) if metadata != null else option.get_item_text(option.selected)

func _apply_selected_devices(activate_input: bool = true) -> void:
	var mic_value := _selected_device_value(_mic_option)
	if mic_value != "":
		AudioServer.set_input_device(mic_value)
		if activate_input:
			AudioServer.set_input_device_active(true)
	var speaker_value := _selected_device_value(_speaker_option)
	if speaker_value != "":
		AudioServer.set_output_device(speaker_value)

func _on_mic_device_selected(_index: int) -> void:
	if _recording:
		_recording = false
		_update_talk_button()
	_teardown_capture_pipeline()
	_apply_selected_devices(false)
	_create_capture_bus()
	_restart_microphone_stream()
	AudioServer.set_input_device_active(true)
	_save_audio_preferences()

func _on_speaker_device_selected(_index: int) -> void:
	_apply_selected_devices(false)
	_save_audio_preferences()

func _load_audio_preferences() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(AUDIO_CONFIG_PATH) != OK:
		return {}
	return {"microphone": str(config.get_value("audio", "microphone", "")), "speakers": str(config.get_value("audio", "speakers", ""))}

func _save_audio_preferences() -> void:
	if _suppress_audio_save:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://voice_spike"))
	var config := ConfigFile.new()
	var mic_value := _selected_device_value(_mic_option)
	if mic_value != "":
		config.set_value("audio", "microphone", mic_value)
	var speaker_value := _selected_device_value(_speaker_option)
	if speaker_value != "":
		config.set_value("audio", "speakers", speaker_value)
	config.save(AUDIO_CONFIG_PATH)

func _maybe_fallback_microphone() -> void:
	if not _recording or _fallback_attempted or _busy:
		return
	if Time.get_ticks_msec() - _recording_started_ms < 900:
		return
	if _max_observed_level >= 0.001:
		return
	var current_value := _selected_device_value(_mic_option)
	if current_value == "Default" or current_value == "":
		return
	_fallback_attempted = true
	var default_index := 0
	for index in range(_mic_option.item_count):
		if str(_mic_option.get_item_metadata(index)) == "Default":
			default_index = index
			break
	var original_started := _recording_started_ms
	_recording = false
	_teardown_capture_pipeline()
	_mic_option.select(default_index)
	_apply_selected_devices(false)
	_create_capture_bus()
	_restart_microphone_stream()
	AudioServer.set_input_device_active(true)
	_save_audio_preferences()
	_recording = true
	_recording_started_ms = original_started
	_fallback_attempted = true
	_max_observed_level = 0.0
	if _capture != null:
		_capture.clear_buffer()
	_recorder.set_recording_active(true)
	_append_system("El micrófono elegido no daba señal; cambiado a Predeterminado del sistema durante la grabación.")
	_write_session("microphone_fallback", {"from": current_value})

func _on_restart_pressed() -> void:
	if _busy:
		return
	_engine = VoiceLabEngine.new()
	_transcript_entries.clear()
	_provisional_entry = -1
	_last_prompt_preview = ""
	_select_context("marcelino", true)
	_refresh_dossier()
	_render_transcript()

func _on_report_pressed() -> void:
	if _busy:
		return
	var path := _save_report()
	_append_system("Informe guardado en: %s" % path)

func _save_report() -> String:
	var report_dir := OS.get_environment("RP_LAB_REPORT_DIR")
	if report_dir == "":
		report_dir = ProjectSettings.globalize_path("user://voice_lab")
	DirAccess.make_dir_recursive_absolute(report_dir)
	var path := report_dir.path_join("voice_lab_%s.json" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_"))
	var payload := {
		"generated_at": Time.get_datetime_string_from_system(),
		"model": _model_path,
		"llm_loaded": _llm_loaded,
		"active": _active_id,
		"world": _engine.report_data(),
		"transcript": _transcript_entries,
		"audio": {"stt_ms": _stt_ms_last, "tts": _tts_engine_last, "last_llm_ms": _last_llm_ms, "kv_reused": _last_reused_tokens},
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "  ") + "\n")
		file.close()
	print("VOICE_LAB_REPORT %s" % path)
	return path

func _open_session_log() -> void:
	var log_dir := ProjectSettings.globalize_path("user://voice_lab/sessions")
	DirAccess.make_dir_recursive_absolute(log_dir)
	_session_log_path = log_dir.path_join("session_%s.jsonl" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_"))
	_write_session("session_start", {"model": _model_path, "llm_loaded": _llm_loaded, "profile": "voice_lab"})
	print("VOICE_LAB_SESSION %s" % _session_log_path)

func _write_session(event: String, data: Dictionary) -> void:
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

func _wait_until_idle(timeout_ms: int) -> void:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while _busy and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

func _run_autoplay() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _llm_loaded:
		_autoplay_errors.append("llm_no_cargado")
	_report_autoplay()
	_submit_text("¿Me deja pasar?")
	await _wait_until_idle(40000)
	if _provisional_entry >= 0:
		_autoplay_errors.append("marcelino_no_respondio")
	_select_context("amo", true)
	_submit_text("¿Qué trama ves estancada y qué intervención propones? Sé breve.")
	await _wait_until_idle(40000)
	if _provisional_entry >= 0:
		_autoplay_errors.append("amo_no_respondio")
	_select_context("modelo", true)
	_submit_text("Resume en una frase qué es este laboratorio de voz.")
	await _wait_until_idle(40000)
	if _provisional_entry >= 0:
		_autoplay_errors.append("modelo_no_respondio")
	_select_context("marcelino", true)
	_on_autonomous_pressed()
	await _wait_until_idle(40000)
	if _tts_verified_count < 3:
		_autoplay_errors.append("tts_no_verificado_%d" % _tts_verified_count)
	if _autoplay_errors.is_empty():
		_append_system("VOICE_LAB_AUTOPLAY_COMPLETO")
		await _capture_if_needed()
		var state := _engine.state("marcelino")
		print("VOICE_LAB_UI_OK contexts=5 turns=4 llm=true autonomous=true tts_verified=%d model=%s location=%s activity=%s" % [_tts_verified_count, _model_path.get_file() if _model_path != "" else "none", str(state.get("location", "")), str(state.get("activity", ""))])
		get_tree().quit(0)
	else:
		push_error("VOICE_LAB_UI_FAIL " + ", ".join(_autoplay_errors))
		get_tree().quit(1)

func _report_autoplay() -> void:
	pass

func _capture_if_needed() -> void:
	if _screenshot_path == "":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_screenshot_path.get_base_dir())
	var image := get_viewport().get_texture().get_image()
	var save_error := image.save_png(_screenshot_path)
	if save_error != OK:
		_autoplay_errors.append("screenshot_%s" % error_string(save_error))

func _capture_and_quit() -> void:
	for _frame in range(20):
		await get_tree().process_frame
	await _capture_if_needed()
	print("VOICE_LAB_SCREENSHOT_OK path=%s" % _screenshot_path)
	get_tree().quit(0)
