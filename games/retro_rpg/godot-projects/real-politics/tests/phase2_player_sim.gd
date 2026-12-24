extends SceneTree

const SCENE_PATH := "res://scenes/scn_town_phase2_smoke.tscn"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("PLAYER_SIM_FAIL: no se pudo cargar %s" % SCENE_PATH)
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	await process_frame
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var simulator := PlayerInputSimulator.new(root)
	var simulation := Phase2PlayerSimulation.new()
	var result: Dictionary = await simulation.run(scene, simulator)
	if bool(result.get("ok", false)):
		print(str(result.get("marker", "PLAYER_SIM_OK")))
	else:
		push_error(str(result.get("marker", "PLAYER_SIM_FAIL")))
	quit(0 if bool(result.get("ok", false)) else 1)
