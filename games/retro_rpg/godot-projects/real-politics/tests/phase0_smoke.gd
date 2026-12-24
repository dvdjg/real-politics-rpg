extends SceneTree

func _init() -> void:
	var required_classes := ["NativeCore", "NativeLogger"]
	for required_class in required_classes:
		if not ClassDB.class_exists(required_class):
			push_error("PHASE0_FAIL missing native class: %s" % required_class)
			quit(1)
			return

	var logger: Object = ClassDB.instantiate("NativeLogger")
	if logger == null:
		push_error("PHASE0_FAIL could not instantiate NativeLogger")
		quit(1)
		return

	var trace_path := "user://logs/phase0_smoke.jsonl"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://logs"))
	var initialized := bool(logger.call("initialize", trace_path, false))
	if not initialized:
		push_error("PHASE0_FAIL initialize: %s" % str(logger.call("get_last_error")))
		quit(1)
		return

	var written := bool(logger.call("log_event", "INFO", "phase0_smoke", "godot_native_trace", "Godot calls C++20 logger", 7))
	var resolved_path := str(logger.call("get_path"))
	var open_state := bool(logger.call("is_open"))
	logger.call("shutdown")
	if not written or not open_state:
		push_error("PHASE0_FAIL log write: %s" % str(logger.call("get_last_error")))
		quit(1)
		return

	var content := FileAccess.get_file_as_string(trace_path)
	if content.find("\"event_id\":\"godot_native_trace\"") < 0 or content.find("\"subsystem\":\"phase0_smoke\"") < 0:
		push_error("PHASE0_FAIL trace content missing expected fields")
		quit(1)
		return
	if content.find("\"ram_mb\":") < 0 or content.find("\"frame_ms\":7") < 0:
		push_error("PHASE0_FAIL trace metrics missing")
		quit(1)
		return

	print("PHASE0_SMOKE_OK path=%s bytes=%d" % [resolved_path, content.length()])
	quit(0)
