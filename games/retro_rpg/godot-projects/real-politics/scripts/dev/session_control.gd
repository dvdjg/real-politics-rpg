extends Node
## Autoload de desarrollo: expone un servidor TCP local (solo si RP_SESSION_CONTROL=1 o --session-control)
## para que scripts/tools reutilicen la instancia Godot visible en capturas/autotests y simulación del jugador
## sin abrir ni cerrar ventanas nuevas. No se activa en ejecuciones normales ni en CI headless.

const DEFAULT_PORT := 8766
const PHASE2_SCENE := "res://scenes/scn_town_phase2_smoke.tscn"
const AUTOTEST_TIMEOUT_MS := 45000

var _enabled := false
var _port := DEFAULT_PORT
var _server: TCPServer
var _clients: Array[Dictionary] = []
var _autotest_request: Dictionary = {}
var _autotest_result: Dictionary = {}
var _job: Dictionary = {}
var _busy := false
var _restoring := false
var _restore_started_ms := 0
var _restore_job: Dictionary = {}


func _ready() -> void:
	var env_enabled := OS.get_environment("RP_SESSION_CONTROL") == "1"
	var arg_enabled := OS.get_cmdline_user_args().has("--session-control")
	if not env_enabled and not arg_enabled:
		return
	_port = int(OS.get_environment("RP_SESSION_CONTROL_PORT")) if OS.get_environment("RP_SESSION_CONTROL_PORT") != "" else DEFAULT_PORT
	_server = TCPServer.new()
	var error := _server.listen(_port, "127.0.0.1")
	if error != OK:
		push_warning("[SessionControl] no se pudo escuchar en %d: %s" % [_port, error_string(error)])
		return
	_enabled = true
	print("[SessionControl] listening port=%d pid=%d" % [_port, OS.get_process_id()])


func is_autotest_requested() -> bool:
	return not _autotest_request.is_empty()


func get_screenshot_path() -> String:
	return str(_autotest_request.get("screenshot", ""))


func finish_autotest(exit_code: int, summary: String) -> bool:
	if _autotest_request.is_empty():
		return false
	_autotest_result = {
		"exit_code": exit_code,
		"summary": summary,
		"ok": exit_code == 0,
	}
	return true


func _current_scene_path() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path


func _process(_delta: float) -> void:
	if not _enabled:
		return
	_accept_clients()
	_poll_clients()
	if _job.is_empty() or _restoring:
		return
	if str(_job.get("kind", "")) == "autotest":
		if not _autotest_result.is_empty():
			var result := _autotest_result.duplicate(true)
			_autotest_result = {}
			_autotest_request = {}
			if not bool(result.get("ok", false)):
				_finish_job({"ok": false, "exit_code": int(result.get("exit_code", 1)), "error": str(result.get("summary", ""))})
			else:
				_finish_job({"ok": true, "exit_code": 0, "marker": str(result.get("summary", "")), "screenshot": str(_job.get("screenshot", "")), "pid": OS.get_process_id()})
		elif Time.get_ticks_msec() - int(_job.get("started_ms", 0)) > AUTOTEST_TIMEOUT_MS:
			_autotest_request = {}
			_autotest_result = {}
			_finish_job({"ok": false, "error": "timeout de autotest en la instancia reutilizada"})


func _accept_clients() -> void:
	if _server == null or not _server.is_listening():
		return
	while _server.is_connection_available():
		var peer := _server.take_connection()
		if peer == null:
			continue
		peer.set_no_delay(true)
		_clients.append({"peer": peer, "buffer": ""})


func _poll_clients() -> void:
	for entry in _clients.duplicate():
		var peer: StreamPeerTCP = entry["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clients.erase(entry)
			continue
		var available := peer.get_available_bytes()
		if available <= 0:
			continue
		var chunk := peer.get_utf8_string(available)
		entry["buffer"] = str(entry.get("buffer", "")) + chunk
		var buffer := str(entry["buffer"])
		while buffer.find("\n") >= 0:
			var line := buffer.substr(0, buffer.find("\n")).strip_edges()
			buffer = buffer.substr(buffer.find("\n") + 1)
			entry["buffer"] = buffer
			if line == "":
				continue
			_handle_line(peer, line)


func _handle_line(peer: StreamPeerTCP, line: String) -> void:
	var parsed = JSON.parse_string(line)
	if not (parsed is Dictionary):
		_send(peer, {"id": null, "ok": false, "error": "JSON inválido"})
		return
	var request: Dictionary = parsed
	var request_id = request.get("id")
	var command := str(request.get("command", ""))
	var params = request.get("params", {})
	if not (params is Dictionary):
		params = {}
	if _busy:
		_send(peer, {"id": request_id, "ok": false, "error": "instancia ocupada con otro trabajo"})
		return
	if command == "ping":
		_send(peer, {"id": request_id, "ok": true, "result": {"pong": true, "pid": OS.get_process_id(), "scene": _current_scene_path()}})
		return
	if command == "run_autotest":
		_start_autotest_job(peer, request_id, params)
		return
	if command == "run_player_sim":
		_start_player_sim_job(peer, request_id, params)
		return
	_send(peer, {"id": request_id, "ok": false, "error": "comando desconocido: " + command})


func _start_autotest_job(peer: StreamPeerTCP, request_id, request: Dictionary) -> void:
	var scene := str(request.get("scene", PHASE2_SCENE))
	var screenshot := str(request.get("screenshot", ""))
	var original := _current_scene_path()
	_busy = true
	_job = {"kind": "autotest", "peer": peer, "request_id": request_id, "original_scene": original, "screenshot": screenshot, "started_ms": Time.get_ticks_msec()}
	_autotest_request = {"scene": scene, "screenshot": screenshot}
	_autotest_result = {}
	_begin_autotest_after_reload.call_deferred(scene)


func _begin_autotest_after_reload(scene: String) -> void:
	var loaded := await _load_scene_fresh(scene)
	if _job.is_empty():
		return
	if not loaded:
		var job := _job.duplicate(true)
		_autotest_request = {}
		_busy = false
		_job = {}
		_send(job.get("peer"), {"id": job.get("request_id"), "ok": false, "error": "no se pudo cargar %s" % scene})


func _load_scene_fresh(scene_path: String) -> bool:
	var tree := get_tree()
	var old_scene := tree.current_scene
	var packed := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	if packed == null:
		return false
	var instance := packed.instantiate()
	if instance == null:
		return false
	var old_script := instance.get_script() as Script
	if old_script != null and old_script.resource_path != "":
		var fresh_script := ResourceLoader.load(old_script.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as Script
		if fresh_script != null:
			instance.set_script(fresh_script)
	if old_scene != null:
		tree.current_scene = null
		old_scene.queue_free()
		await tree.process_frame
		await tree.process_frame
	tree.root.add_child(instance)
	tree.current_scene = instance
	await tree.process_frame
	await tree.process_frame
	return true


func _start_player_sim_job(peer: StreamPeerTCP, request_id, _request: Dictionary) -> void:
	_busy = true
	_job = {"kind": "player_sim", "peer": peer, "request_id": request_id, "original_scene": _current_scene_path(), "started_ms": Time.get_ticks_msec()}
	_run_player_sim_job.call_deferred()


func _ensure_scene(scene_path: String) -> bool:
	if _current_scene_path() == scene_path and get_tree().current_scene != null:
		return true
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		return false
	await get_tree().process_frame
	await get_tree().process_frame
	return get_tree().current_scene != null


func _run_player_sim_job() -> void:
	var scene_path := PHASE2_SCENE
	var ready := await _load_scene_fresh(scene_path)
	if not ready or get_tree().current_scene == null:
		_finish_job({"ok": false, "error": "no se pudo cargar %s en la instancia" % scene_path})
		return
	var scene := get_tree().current_scene
	var simulator := PlayerInputSimulator.new(get_window())
	var simulation := Phase2PlayerSimulation.new()
	var result: Dictionary = await simulation.run(scene, simulator)
	_finish_job({
		"ok": bool(result.get("ok", false)),
		"marker": str(result.get("marker", "")),
		"errors": result.get("errors", []),
		"pid": OS.get_process_id(),
		"reused": true,
	})


func _finish_job(result: Dictionary) -> void:
	if _job.is_empty():
		return
	var job := _job.duplicate(true)
	_job = {}
	_restoring = true
	_restore_job = {"job": job, "result": result}
	var original := str(job.get("original_scene", ""))
	if original == "":
		original = PHASE2_SCENE
	_restore_original.call_deferred(original)


func _restore_original(original: String) -> void:
	await _load_scene_fresh(original)
	var restore: Dictionary = _restore_job
	_restore_job = {}
	_restoring = false
	_busy = false
	if restore.is_empty():
		return
	var job: Dictionary = restore.get("job", {})
	var result: Dictionary = restore.get("result", {})
	var peer: StreamPeerTCP = job.get("peer")
	_send(peer, {"id": job.get("request_id"), "ok": true, "result": result})


func _send(peer: StreamPeerTCP, payload: Dictionary) -> void:
	if peer == null:
		return
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	peer.put_data((JSON.stringify(payload) + "\n").to_utf8_buffer())
