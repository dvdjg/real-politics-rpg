class_name PlayerInputSimulator
extends RefCounted
## Para qué sirve: genera eventos sintéticos de ratón, táctil y teclado en el Viewport para simular a un jugador en tests automatizados.
## Quién la usa: tests de simulación de jugador (p. ej. tests/phase2_player_sim.gd) y scripts/tools/player_simulate.py.
## Necesita: un Viewport válido (normalmente Window/root) y que el árbol procese frames entre pulsación y soltado.
## Límites: no mueve el cursor real del sistema ni prueba eventos del SO, IME, multitoque avanzado o permisos de dispositivo.

var _viewport: Viewport
var last_error: String = ""


func _init(viewport: Viewport = null) -> void:
	_viewport = viewport


func _require_viewport() -> bool:
	if _viewport == null or not is_instance_valid(_viewport):
		last_error = "viewport no válido"
		return false
	var tree := _viewport.get_tree()
	if tree == null:
		last_error = "el viewport no está en el árbol"
		return false
	return true


func _send_mouse_motion(screen_position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = screen_position
	motion.global_position = screen_position
	motion.relative = Vector2.ZERO
	motion.button_mask = 0
	Input.parse_input_event(motion)


func _send_mouse_button(screen_position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = screen_position
	event.global_position = screen_position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)


func click_mouse(screen_position: Vector2) -> bool:
	if not _require_viewport():
		return false
	var tree := _viewport.get_tree()
	_send_mouse_motion(screen_position)
	await tree.process_frame
	_send_mouse_button(screen_position, true)
	await tree.process_frame
	_send_mouse_button(screen_position, false)
	await tree.process_frame
	return true


func tap_touch(screen_position: Vector2) -> bool:
	if not _require_viewport():
		return false
	var tree := _viewport.get_tree()
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.position = screen_position
	press.pressed = true
	Input.parse_input_event(press)
	await tree.process_frame
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.position = screen_position
	release.pressed = false
	Input.parse_input_event(release)
	await tree.process_frame
	return true


func drag_touch(from_position: Vector2, to_position: Vector2, steps: int = 8) -> bool:
	if not _require_viewport():
		return false
	var tree := _viewport.get_tree()
	var safe_steps := maxi(2, steps)
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.position = from_position
	press.pressed = true
	Input.parse_input_event(press)
	await tree.process_frame
	var previous := from_position
	for step in range(1, safe_steps + 1):
		var weight := float(step) / float(safe_steps)
		var current := from_position.lerp(to_position, weight)
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = current
		drag.relative = current - previous
		Input.parse_input_event(drag)
		previous = current
		await tree.process_frame
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.position = to_position
	release.pressed = false
	Input.parse_input_event(release)
	await tree.process_frame
	return true


func press_key(keycode: Key, pressed: bool) -> bool:
	if not _require_viewport():
		return false
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	return true


func tap_key(keycode: Key) -> bool:
	if not _require_viewport():
		return false
	var tree := _viewport.get_tree()
	press_key(keycode, true)
	await tree.process_frame
	press_key(keycode, false)
	await tree.process_frame
	return true


func click_control(control: Control) -> bool:
	if not _require_viewport():
		return false
	if control == null or not is_instance_valid(control):
		last_error = "control no válido"
		return false
	if not control.is_visible_in_tree():
		last_error = "el control no es visible"
		return false
	var center := control.get_global_rect().get_center()
	return await click_mouse(center)
