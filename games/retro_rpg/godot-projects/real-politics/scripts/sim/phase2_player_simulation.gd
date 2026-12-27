class_name Phase2PlayerSimulation
extends RefCounted
## Para qué sirve: ejecuta la secuencia reutilizable de simulación de jugador de Fase 2 (toque, clic, UI, arrastre) sobre una escena ya cargada.
## Quién la usa: tests/phase2_player_sim.gd (driver CLI/headless) y scripts/dev/session_control.gd (instancia Godot visible reutilizada).
## Necesita: una escena scn_town_phase2_smoke instanciada y un PlayerInputSimulator con el Viewport de esa escena.
## Límites: solo prueba eventos sintéticos dentro de Godot; no mueve el cursor real, no cubre IME ni multitoque nativo.

var errors: Array[String] = []


func _fail(message: String) -> void:
	errors.append(message)


func _find_control(scene: Node, node_name: String) -> Control:
	return scene.find_child(node_name, true, false) as Control


func _find_node(scene: Node, node_name: String) -> Node:
	return scene.find_child(node_name, true, false) as Node


func _wait_physics_frames(scene: Node, count: int) -> void:
	var tree := scene.get_tree()
	for _index in range(count):
		await tree.physics_frame


func run(scene: Node, simulator: PlayerInputSimulator) -> Dictionary:
	errors.clear()
	if scene == null or simulator == null:
		_fail("escena o simulador ausentes")
		return _result()
	await scene.get_tree().process_frame
	var player := _find_node(scene, "Player") as Node3D
	var npc := _find_node(scene, "NPC_Marcelino") as Node3D
	var camera := _find_node(scene, "IsometricCamera") as Camera3D
	if player == null or npc == null or camera == null:
		_fail("faltan jugador, NPC o cámara")
		return _result()

	var viewport_size := scene.get_viewport().get_visible_rect().size
	var start_position := player.global_position
	var touch_screen := camera.unproject_position(Vector3(0.6, 0.0, 1.2))
	if touch_screen.x < 0.0 or touch_screen.y < 0.0 or touch_screen.x > viewport_size.x or touch_screen.y > viewport_size.y:
		_fail("objetivo táctil fuera de pantalla: %s (viewport %s)" % [str(touch_screen), str(viewport_size)])
	await simulator.tap_touch(touch_screen)
	await _wait_physics_frames(scene, 24)
	if player.global_position.distance_to(start_position) < 0.15:
		_fail("el toque sintético no movió al jugador")

	var npc_click_world := npc.global_position + Vector3(1.5, 0.0, 0.5)
	var npc_screen := camera.unproject_position(npc_click_world)
	await simulator.click_mouse(npc_screen)
	await _wait_physics_frames(scene, 110)
	var offset := player.global_position - npc.global_position
	offset.y = 0.0
	if offset.length() > 1.8:
		_fail("el clic sintético no acercó al jugador al NPC (distancia %.2f)" % offset.length())
	await _wait_physics_frames(scene, 2)

	var talk_button := _find_control(scene, "TalkButton") as Button
	if talk_button == null:
		_fail("falta TalkButton")
	elif talk_button.disabled:
		_fail("TalkButton sigue deshabilitado tras acercarse")
	else:
		await simulator.click_control(talk_button)
		await scene.get_tree().process_frame
		var panel := _find_control(scene, "InteractionPanel")
		if panel == null or not panel.visible:
			_fail("el clic sintético en TalkButton no abrió InteractionPanel")
		var ask_button := _find_control(scene, "AskButton") as Button
		if ask_button == null:
			_fail("falta AskButton")
		else:
			await simulator.click_control(ask_button)
			await scene.get_tree().process_frame
			await scene.get_tree().process_frame
			var status_label := _find_control(scene, "StatusLabel") as Label
			var status_text := status_label.text if status_label != null else ""
			if status_text.find("Favor: 1") < 0 or status_text.find("Puerta: abierta") < 0 or status_text.find("Dato: revelado") < 0:
				_fail("el clic en AskButton no actualizó el estado: %s" % status_text)
			var data_token := _find_node(scene, "DataToken") as Node3D
			if data_token == null or not data_token.visible:
				_fail("DataToken no se hizo visible tras pedir el favor")

		var close_button := _find_control(scene, "CloseButton") as Button
		if close_button != null:
			await simulator.click_control(close_button)
			await scene.get_tree().process_frame
			var panel_after_close := _find_control(scene, "InteractionPanel")
			if panel_after_close != null and panel_after_close.visible:
				_fail("CloseButton no cerró InteractionPanel")

	await simulator.click_control(talk_button)
	await scene.get_tree().process_frame
	var dialogue_button := _find_control(scene, "DialogueButton") as Button
	if dialogue_button == null:
		_fail("falta DialogueButton")
	else:
		await simulator.click_control(dialogue_button)
		await scene.get_tree().process_frame
		var dialogue_panel := _find_control(scene, "DialoguePanel")
		if dialogue_panel == null or not dialogue_panel.visible:
			_fail("DialogueButton no abrió DialoguePanel")
		else:
			var options_box := _find_node(scene, "DialogueOptions") as VBoxContainer
			if options_box == null or options_box.get_child_count() == 0:
				_fail("DialoguePanel sin opciones")
			else:
				var first_option := options_box.get_child(0) as Button
				if first_option != null:
					await simulator.click_control(first_option)
					await scene.get_tree().process_frame
				var transcript := _find_control(scene, "DialogueTranscript") as RichTextLabel
				if transcript == null or transcript.text.find("Tú:") < 0:
					_fail("el diálogo no registró la opción elegida")
			var dialogue_close := _find_control(scene, "DialogueCloseButton") as Button
			if dialogue_close != null:
				await simulator.click_control(dialogue_close)
				await scene.get_tree().process_frame
				if dialogue_panel.visible:
					_fail("DialogueCloseButton no cerró DialoguePanel")

	var before_drag := player.global_position
	var drag_from := camera.unproject_position(Vector3(0.0, 0.0, 1.8))
	var drag_to := camera.unproject_position(Vector3(2.4, 0.0, 3.4))
	await simulator.drag_touch(drag_from, drag_to)
	await _wait_physics_frames(scene, 40)
	if player.global_position.distance_to(before_drag) < 0.15:
		_fail("el arrastre táctil no movió al jugador")

	var blocking_target := Vector3(-4.4, 0.0, -1.3)
	await simulator.click_mouse(camera.unproject_position(blocking_target))
	await _wait_physics_frames(scene, 120)
	var blocked_position := player.global_position
	if blocked_position.x > -7.0 and blocked_position.x < -1.8 and blocked_position.z > -5.3 and blocked_position.z < -1.05:
		_fail("el clic dentro del edificio metió al jugador en su huella: %s" % str(blocked_position))

	var overlay := _find_node(scene, "NavDebugOverlay") as Node3D
	if overlay == null:
		_fail("falta NavDebugOverlay")
	else:
		if overlay.visible:
			_fail("NavDebugOverlay debe empezar oculto")
		await simulator.tap_key(KEY_F3)
		await scene.get_tree().process_frame
		if not overlay.visible:
			_fail("F3 no mostró NavDebugOverlay")
		await simulator.tap_key(KEY_F3)
		await scene.get_tree().process_frame
		if overlay.visible:
			_fail("F3 no ocultó NavDebugOverlay")
	return _result()


func _result() -> Dictionary:
	var marker := "PLAYER_SIM_OK actions=touch_move,mouse_move,click_talk,click_ask,click_close,drag_move,click_obstacle,f3_nav_overlay,dialogue_ui favor=1 door=open data=revelado"
	if not errors.is_empty():
		marker = "PLAYER_SIM_FAIL: " + "; ".join(errors)
	return {
		"ok": errors.is_empty(),
		"errors": errors.duplicate(),
		"marker": marker,
	}
