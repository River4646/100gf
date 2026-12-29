extends SceneTree
## Shared movement, input, click, wait, and frame-capture helpers for integration tests.

var demo: Node2D
var capture: bool = false
var failures: Array[String] = []
var records: Array[Dictionary] = []
var checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	pass


func _check(ok: bool, description: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + description)
	if not ok:
		failures.append(description)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _release() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down", "hurry"]:
		Input.action_release(action)


func _reset() -> void:
	_release()
	demo.reset_round(true)
	await _frames(2)


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	event = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(2)


func _click(button: Button, verify_rendered: bool = true) -> void:
	await _frames(3)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		_check(false, "click target is visible and enabled: " + (button.text if button != null else "missing button"))
		return
	if DisplayServer.get_name() == "headless":
		if button.toggle_mode:
			button.set_pressed_no_signal(not button.button_pressed)
		button.pressed.emit()
	else:
		var point: Vector2 = button.get_global_rect().get_center()
		var label := button.text
		var pressed_count: Array[int] = [0]
		var note_press: Callable = func(): pressed_count[0] += 1
		button.pressed.connect(note_press)
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		root.push_input(motion, true)
		await process_frame
		var press := InputEventMouseButton.new()
		press.position = point
		press.global_position = point
		press.button_index = MOUSE_BUTTON_LEFT
		press.button_mask = MOUSE_BUTTON_MASK_LEFT
		press.pressed = true
		root.push_input(press, true)
		await process_frame
		await _frames(1)
		var release := InputEventMouseButton.new()
		release.position = point
		release.global_position = point
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		root.push_input(release, true)
		await process_frame
		if is_instance_valid(button) and button.pressed.is_connected(note_press):
			button.pressed.disconnect(note_press)
		if verify_rendered:
			_check(pressed_count[0] == 1, "rendered click emits exactly one button press: " + label)
	await _frames(3)


func _collapse_button(panel: Control) -> Button:
	for child in panel.get_children():
		if child is Button and child.text == "收起":
			return child
	return null


func _to(target: Vector2) -> void:
	for tick in 1500:
		_release()
		if demo.round_state not in ["running", "practice"]:
			return
		var offset: Vector2 = target - demo.player.position
		if offset.length() < 4.0:
			return
		if absf(offset.x) > 2.0:
			Input.action_press("move_right" if offset.x > 0 else "move_left")
		if absf(offset.y) > 2.0:
			Input.action_press("move_down" if offset.y > 0 else "move_up")
		await _frames(1)
	_release()
	_check(false, "movement waypoint is reachable: " + str(target))


func _walk(points: Array) -> void:
	for point in points:
		await _to(point)
	_release()
	await _frames(12)


func _arrive() -> void:
	for target in [Vector2(390, 250), Vector2(800, 250), Vector2(800, 390), Vector2(1145, 390)]:
		await _to(target)
	_release()
	await _frames(80)


func _until_elapsed(target: float, budget: int = 900) -> bool:
	for tick in budget:
		if demo.elapsed >= target:
			return true
		if demo.round_state != "running":
			break
		await _frames(1)
	_check(false, "elapsed wait has a bounded running scene: target %.2f, actual %.2f, phase %s" % [target, demo.elapsed, demo.round_state])
	return false


func _capture_to(path_prefix: String, label: String) -> void:
	if not capture:
		return
	await _frames(4)
	# A covered window may skip normal draws during a fixed-rate test.
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	_check(frame != null and not frame.is_empty() and frame.save_png("res://artifacts/" + path_prefix + label + ".png") == OK,
		"captured rendered frame: " + label)


func _record_case(label: String, key_name: String = "case") -> void:
	var data: Dictionary = demo.snapshot()
	data[key_name] = label
	records.append(data)
	print(key_name.to_upper() + " " + JSON.stringify(data))
