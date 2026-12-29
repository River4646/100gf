extends Node2D
## Shared mall world, physics/A* navigation, sight lines, chibi actors, HUD, phone, SFX, and input shell.

signal day_restart_requested

const Actor = preload("res://scripts/actor.gd")
const PhoneUI = preload("res://scripts/phone_ui.gd")
const PlayerHUD = preload("res://scripts/player_hud.gd")
const SFX = preload("res://scripts/sfx.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

const WALK_SPEED := 56.0
const HURRY_SPEED := 82.0
const COMPANION_SPEED := 66.0
const COMPANION_CATCHUP_SPEED := 94.0
const SIGHT_RADIUS := 235.0
const PAIR_DISTANCE := 112.0
const SIDE_DISTANCE := 36.0
const FIELD := Rect2(40, 152, 1200, 500)
const SHOPS := [Rect2(430, 300, 320, 200), Rect2(850, 152, 210, 120), Rect2(180, 560, 190, 92)]
const SHOP_NAMES := ["书店", "服饰店", "杂货店"]
const GRID_SIZE := 20

var walk_speed := WALK_SPEED
var hurry_speed := HURRY_SPEED
var companion_speed := COMPANION_SPEED
var companion_catchup_speed := COMPANION_CATCHUP_SPEED

var player: CharacterBody2D
var companion: CharacterBody2D
var observer: CharacterBody2D
var hud: PlayerHUD
var phone: PhoneUI
var sfx: SFX
var font: SystemFont

var art_chibis: Dictionary = {}
var art_portraits: Dictionary = {}
var art_avatars: Dictionary = {}
var art_tile_floor: Texture2D
var art_prop_bookstore: Texture2D
var art_prop_cafe: Texture2D
var art_prop_planter: Texture2D
var art_key_visual: Texture2D

var grid := AStarGrid2D.new()
var a_path := PackedVector2Array()
var extra_obstacles: Array[Rect2] = []
var _wall_nodes: Array[StaticBody2D] = []

var travel_direction := Vector2.RIGHT
var elapsed := 0.0
var holding := true
var hurry_toggled := false
var round_state := "intro"
var debug_view := false
var menu_mode := "help"
var notification_contact := ""
var quit_requested := false
var notice := ""
var notice_until := 0.0
var a_dialog_collapsed := false
var b_dialog_collapsed := false


func _ready() -> void:
	_register_inputs()
	font = UIKit.make_font()
	_load_art_assets()
	sfx = SFX.new()
	add_child(sfx)
	_rebuild_world([])
	player = _make_actor("Player", "P", Color("72c8f1"))
	companion = _make_actor("Companion", "A", Color("efb0c5"))
	observer = _make_actor("Observer", "B", Color("f1c56b"))
	_build_ui()
	_on_stage_ready()


func _process(_delta: float) -> void:
	var playing := not hud.overlay.visible and not hud.shade.visible
	for item in [hud.timer_label, hud.objective_label, hud.pair_label, hud.phone_button, hud.hand_button, hud.hurry_button]:
		item.visible = playing
	hud.status_label.visible = playing and (elapsed < notice_until or not hud.inventory.visible)
	hud.primary_action_button.visible = playing and not hud.primary_action_button.disabled
	hud.secondary_action_button.visible = playing and not hud.secondary_action_button.disabled
	if not playing or phone.mode != "closed":
		hud.notification_button.hide()
	queue_redraw()


func _load_art_assets() -> void:
	for key in ["p", "a", "b", "c"]:
		var upper: String = key.to_upper()
		art_chibis[upper] = _load_texture("res://assets/art/chibi_%s.png" % key)
		art_portraits[upper] = _load_texture("res://assets/art/portrait_%s.png" % key)
		art_avatars[upper] = _load_texture("res://assets/art/avatar_%s.png" % key)
	art_tile_floor = _load_texture("res://assets/art/tile_floor.png")
	art_prop_bookstore = _load_texture("res://assets/art/prop_bookstore.png")
	art_prop_cafe = _load_texture("res://assets/art/prop_cafe.png")
	art_prop_planter = _load_texture("res://assets/art/prop_planter.png")
	art_key_visual = _load_texture("res://assets/art/key_visual.png")


func _load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded = load(res_path)
		if loaded is Texture2D:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _register_inputs() -> void:
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"hurry": [KEY_SHIFT],
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _make_actor(node_name: String, marker: String, tint: Color) -> CharacterBody2D:
	var actor := Actor.new()
	actor.name = node_name
	actor.marker = marker
	actor.tint = tint
	if art_chibis.has(marker) and art_chibis[marker] != null:
		actor.set_sprite(art_chibis[marker])
	add_child(actor)
	return actor


func configure_actor(actor: CharacterBody2D, marker: String, tint: Color, pos: Vector2, visible_now: bool = true, display_label: String = "") -> void:
	actor.marker = marker
	actor.tint = tint
	actor.display_name = display_label
	actor.position = pos
	actor.velocity = Vector2.ZERO
	actor.facing = Vector2.RIGHT
	actor.visible = visible_now
	actor.clear_bubble()
	actor.wait_ratio = -1.0
	actor.wait_text = ""
	actor.fov_polygon = PackedVector2Array()
	actor.proximity_radius = 0.0
	if art_chibis.has(marker) and art_chibis[marker] != null:
		actor.set_sprite(art_chibis[marker])
	actor.queue_redraw()


func _rebuild_world(pillars: Array[Rect2]) -> void:
	extra_obstacles = pillars.duplicate()
	for node in _wall_nodes:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_wall_nodes.clear()
	_build_walls()
	_build_grid()


func _all_obstacles() -> Array:
	var all: Array = []
	for rect in SHOPS:
		all.append(rect)
	for rect in extra_obstacles:
		all.append(rect)
	return all


func _build_walls() -> void:
	var boundary := [
		Rect2(20, 132, 1240, 20),
		Rect2(20, 652, 1240, 20),
		Rect2(20, 152, 20, 500),
		Rect2(1240, 152, 20, 500),
	]
	for rect in _all_obstacles() + boundary:
		var wall := StaticBody2D.new()
		wall.collision_layer = 1
		wall.collision_mask = 2
		wall.position = rect.get_center()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		wall.add_child(collision)
		add_child(wall)
		_wall_nodes.append(wall)


func _build_grid() -> void:
	grid.region = Rect2i(0, 0, 64, 40)
	grid.cell_size = Vector2(GRID_SIZE, GRID_SIZE)
	grid.offset = Vector2(10, 10)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var obstacles := _all_obstacles()
	for x in 64:
		for y in 40:
			var point := Vector2(x * GRID_SIZE + 10, y * GRID_SIZE + 10)
			var blocked := not FIELD.grow(-16).has_point(point)
			for rect in obstacles:
				blocked = blocked or rect.grow(17).has_point(point)
			grid.set_point_solid(Vector2i(x, y), blocked)


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = PlayerHUD.new()
	canvas.add_child(hud)
	hud.setup(font)
	hud.action_requested.connect(_on_action)
	hud.date_choice.connect(_on_date_choice)
	hud.choice_selected.connect(_on_choice_selected)
	phone = PhoneUI.new()
	hud.add_child(phone)
	phone.setup(font)
	phone.set_avatars(art_avatars)
	phone.reply_requested.connect(_on_phone_reply)
	phone.contact_selected.connect(_on_contact_selected)
	_on_ui_built()


func _input(event: InputEvent) -> void:
	if not _accepts_input() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1:
			debug_view = not debug_view
		KEY_ESCAPE:
			if hud.menu_panel.visible:
				hud.menu_panel.hide()
			elif phone.mode != "closed":
				phone.set_mode("closed")
			elif hud.choice_panel.visible:
				b_dialog_collapsed = true
			elif hud.date_panel.visible:
				a_dialog_collapsed = true
			else:
				_open_menu("help")
		KEY_TAB:
			if _is_world_active() and not hud.menu_panel.visible:
				_on_action("phone")
		KEY_E:
			if not hud.hand_button.disabled:
				_on_action("hand")
		KEY_ENTER:
			if _can_enter_primary() and not hud.menu_panel.visible:
				_on_action("primary")
			else:
				return
		_:
			return
	_update_ui()
	get_viewport().set_input_as_handled()


func _on_action(action: String) -> void:
	match action:
		"menu":
			_open_menu("help")
		"menu_back":
			if menu_mode == "help":
				hud.menu_panel.hide()
			else:
				_open_menu("help")
		"request_restart":
			_open_menu("confirm_restart")
		"request_schedule":
			_open_menu("confirm_schedule")
		"request_exit":
			_open_menu("confirm_exit")
		"confirm_menu":
			_confirm_menu()
		"toggle_sound":
			var muted := sfx.toggle_mute()
			hud.sound_button.text = "音效 · 关" if muted else "音效 · 开"
		"hand":
			if _is_world_active() and not hud.menu_panel.visible and not hud.hand_button.disabled:
				_toggle_hand()
				if holding:
					hurry_toggled = false
		"hurry":
			hurry_toggled = hud.hurry_button.button_pressed and not holding
		"phone":
			if _is_world_active() and not hud.menu_panel.visible:
				if phone.mode == "closed":
					_open_phone(_default_phone_contact())
				else:
					phone.set_mode("closed")
		"collapse_date":
			a_dialog_collapsed = true
		"collapse_choice":
			b_dialog_collapsed = true
		_:
			_handle_action(action)
	_update_ui()


func _confirm_menu() -> void:
	if not hud.menu_panel.visible:
		return
	match menu_mode:
		"confirm_restart", "confirm_schedule":
			_handle_restart_or_schedule(menu_mode)
		"confirm_practice":
			_handle_action("confirm_practice")
		"confirm_exit":
			quit_requested = true
			get_tree().quit()


func _open_menu(mode: String) -> void:
	menu_mode = mode
	phone.set_mode("closed")
	hud.menu_panel.show()
	_configure_menu(mode)


func _open_phone(contact: String) -> void:
	if contact.is_empty():
		return
	phone.select_contact(contact)
	phone.set_mode("floating")
	_on_contact_selected(contact)


func _toggle_hand() -> void:
	if holding:
		holding = false
		sfx.play("release")
		queue_redraw()
		_notify("%s：已松手，仍会同行，靠近时仍可能被看出异常。" % companion.marker, 3.0)
	elif player.position.distance_to(companion.position) <= 62.0 and _line_clear(player.position, companion.position):
		holding = true
		sfx.play("hold")
		queue_redraw()
		_notify("已牵手：保持身侧同行。", 3.0)
	else:
		_notify("离 %s 太远或有遮挡，等靠近再牵手。" % companion.marker, 3.0)


func _notify(text: String, duration: float = 4.0) -> void:
	notice = text
	notice_until = elapsed + duration


func _status_or_notice(fallback: String) -> String:
	return notice if elapsed < notice_until else fallback


func _move_player() -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := walk_speed
	if (Input.is_action_pressed("hurry") or hurry_toggled) and not holding:
		speed = hurry_speed
	if direction.length() > 0.1:
		travel_direction = direction
		player.facing = direction
	var gap := player.position.distance_to(companion.position)
	if holding and gap > 62.0:
		speed *= 0.55
	if holding and gap > 102.0:
		holding = false
		sfx.play("release")
		_notify("拐角把两人拉开了，已松手；%s 正在追上。" % companion.marker, 3.0)
	player.velocity = direction * speed
	player.move_and_slide()
	player.queue_redraw()
	queue_redraw()


func _move_companion() -> void:
	var side := Vector2(-travel_direction.y, travel_direction.x)
	var desired := player.position + side * SIDE_DISTANCE
	# A blocked side position becomes a temporary single-file formation.
	if not _walkable(desired) or not _corridor_clear(player.position, desired):
		desired = player.position - travel_direction * 30.0
	if not _walkable(desired):
		desired = player.position
	a_path = _move_actor_toward(companion, desired, companion_catchup_speed if companion.position.distance_to(desired) > 85.0 else companion_speed)


func _move_actor_toward(actor: CharacterBody2D, desired: Vector2, speed: float) -> PackedVector2Array:
	var target := desired
	var path := PackedVector2Array()
	if not _corridor_clear(actor.position, desired):
		var from_cell := _nearest_cell(actor.position)
		var to_cell := _nearest_cell(desired)
		path = grid.get_point_path(from_cell, to_cell)
		if path.size() > 1:
			target = path[1]
			for i in range(1, path.size()):
				if _corridor_clear(actor.position, path[i]):
					target = path[i]
				else:
					break
	var offset := target - actor.position
	if offset.length() < 3.0:
		actor.velocity = Vector2.ZERO
	else:
		actor.velocity = offset.normalized() * minf(speed, offset.length() * 12.0)
		actor.facing = offset.normalized()
	actor.move_and_slide()
	actor.queue_redraw()
	return path


func _move_patrol(actor: CharacterBody2D, route: Array, index: int, speed: float) -> int:
	var offset: Vector2 = route[index] - actor.position
	if offset.length() < 5.0:
		return (index + 1) % route.size()
	actor.velocity = offset.normalized() * speed
	actor.facing = offset.normalized()
	actor.move_and_slide()
	actor.queue_redraw()
	return index


func _walkable(point: Vector2) -> bool:
	if not FIELD.grow(-15).has_point(point):
		return false
	for rect in _all_obstacles():
		if rect.grow(15).has_point(point):
			return false
	return true


func _nearest_cell(point: Vector2) -> Vector2i:
	var center := Vector2i(floori(point.x / GRID_SIZE), floori(point.y / GRID_SIZE))
	for radius in range(0, 7):
		for x in range(center.x - radius, center.x + radius + 1):
			for y in range(center.y - radius, center.y + radius + 1):
				var cell := Vector2i(x, y)
				if grid.region.has_point(cell) and not grid.is_point_solid(cell):
					return cell
	return Vector2i(7, 20)


func _line_clear(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _corridor_clear(from: Vector2, to: Vector2) -> bool:
	var side := (to - from).normalized().orthogonal() * 14.0
	return _line_clear(from, to) and _line_clear(from + side, to + side) and _line_clear(from - side, to - side)


func _can_see(from_actor: CharacterBody2D, point: Vector2, radius: float = SIGHT_RADIUS) -> bool:
	return from_actor.position.distance_to(point) <= radius and _line_clear(from_actor.position, point)


func _can_see_cone(from_actor: CharacterBody2D, point: Vector2, half_angle_rad: float, radius: float = SIGHT_RADIUS, close_radius: float = 48.0) -> bool:
	var dist := from_actor.position.distance_to(point)
	if dist > radius or not _line_clear(from_actor.position, point):
		return false
	if dist <= close_radius:
		return true
	var dir := (point - from_actor.position).normalized()
	return absf(from_actor.facing.normalized().angle_to(dir)) <= half_angle_rad


func _compute_fov_polygon(origin: Vector2, dir: Vector2, half_angle_rad: float, radius: float, steps: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2.ZERO])
	var base_angle := dir.angle()
	var space := get_world_2d().direct_space_state
	for i in steps + 1:
		var t := float(i) / float(steps)
		var angle := lerpf(base_angle - half_angle_rad, base_angle + half_angle_rad, t)
		var ray_dir := Vector2.from_angle(angle)
		var end := origin + ray_dir * radius
		var query := PhysicsRayQueryParameters2D.create(origin, end, 1)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			end = hit.position
		pts.append(end - origin)
	pts.append(Vector2.ZERO)
	return pts


func _at_site(rect: Rect2, with_companion: bool = false) -> bool:
	return rect.has_point(player.position) and (not with_companion or (
		companion.visible and rect.has_point(companion.position) and _line_clear(player.position, companion.position)))


func _draw() -> void:
	_draw_mall()
	_draw_stage()
	if not is_instance_valid(player):
		return
	if holding and companion.visible:
		var sway := sin(elapsed * 8.0) * 3.0
		var mid := (player.position + companion.position) * 0.5 + Vector2(0.0, -10.0 + sway)
		var p_hand := player.position + Vector2(0.0, -8.0)
		var c_hand := companion.position + Vector2(0.0, -8.0)
		draw_line(p_hand, mid, Color(companion.tint, 0.78), 4.5, true)
		draw_line(mid, c_hand, Color(companion.tint, 0.78), 4.5, true)
		_map_text(mid + Vector2(-6.0, -4.0), "♥", 14, Color("ff8fb5"))
	if debug_view:
		if a_path.size() > 1:
			draw_polyline(a_path, companion.tint, 1.0)
		for entry in _debug_observers():
			var actor: CharacterBody2D = entry.actor
			draw_arc(actor.position, float(entry.get("radius", SIGHT_RADIUS)), 0.0, TAU, 80, Color(1, 0.8, 0.3, 0.35), 1.0)
			for target in entry.get("targets", []):
				draw_line(actor.position, target[0], Color.GREEN if target[1] else Color(1, 0.3, 0.3, 0.5), 1.0)
			var route: Array = entry.get("route", [])
			for i in route.size():
				draw_dashed_line(route[i], route[(i + 1) % route.size()], Color(0.9, 0.75, 0.4, 0.4), 1.0, 8.0)


func _draw_mall() -> void:
	if art_tile_floor != null:
		draw_rect(FIELD, Color("495264"))
		draw_texture_rect(art_tile_floor, FIELD, true, Color(0.38, 0.43, 0.52, 1.0 if debug_view else 0.28))
		draw_rect(FIELD, Color("4b627b"), false, 2.0)
	else:
		draw_style_box(UIKit.style(Color("121e2d"), Color("415268"), 0, 2, 0, 0), FIELD)
		for x in range(60, 1240 if debug_view else 60, 40):
			draw_line(Vector2(x, 153), Vector2(x, 650), Color(0.5, 0.65, 0.8, 0.055))
		for y in range(172, 652 if debug_view else 172, 40):
			draw_line(Vector2(41, y), Vector2(1239, y), Color(0.5, 0.65, 0.8, 0.055))
	for i in SHOPS.size():
		var shop: Rect2 = SHOPS[i]
		draw_style_box(UIKit.style(Color("293348"), Color("536077"), 14), shop)
		if i == 0 and art_prop_bookstore != null:
			draw_texture_rect(art_prop_bookstore, Rect2(shop.position + Vector2(115, 35), Vector2(165, 125)), false)
		elif i == 1 and art_prop_cafe != null:
			draw_texture_rect(art_prop_cafe, Rect2(shop.position + Vector2(68, 18), Vector2(130, 88)), false)
		elif i == 2 and art_prop_planter != null:
			draw_texture_rect(art_prop_planter, Rect2(shop.position + Vector2(116, 10), Vector2(56, 78)), false)
		_map_text(shop.position + Vector2(16, 32), SHOP_NAMES[i], 16, Color("d4e4f7"))
	for pillar in extra_obstacles:
		draw_rect(pillar, Color("1b2a3c"))
		draw_rect(pillar, Color("5a7d6f"), false, 2.0)
		if art_prop_planter != null:
			draw_texture_rect(art_prop_planter, Rect2(pillar.position - Vector2(4, 18), pillar.size + Vector2(8, 22)), false)


func _draw_site(rect: Rect2, title: String, subtitle: String, tint: Color) -> void:
	var near := debug_view or rect.grow(42).has_point(player.position) or rect.has_point(get_local_mouse_position())
	if near:
		draw_style_box(UIKit.style(Color(tint, 0.14), Color(tint, 0.58), 12), rect)
		if not subtitle.is_empty():
			_map_text(rect.position + Vector2(8, rect.size.y - 10), subtitle, 13, Color.WHITE)
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var point := Vector2(rect.get_center().x, rect.position.y + 19)
	if rect.grow(10).has_point(player.position):
		point.y = rect.position.y - 16 if rect.position.y > 210 else rect.end.y + 16
	draw_style_box(UIKit.style(Color("202739ef"), Color(tint, 0.6), 14), Rect2(point - Vector2(w/2+20, 14), Vector2(w+40, 28)))
	draw_circle(point - Vector2(w/2+7, 0), 4, tint)
	_map_text(point + Vector2(2-w/2, 5), title, 15, tint.lightened(0.35))


func _map_text(at: Vector2, text: String, size: int, tint: Color) -> void:
	if font:
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)


# Hooks overridden by Segment A (`main.gd`), day segments (`day_c.gd`, `day_b.gd`), and `prologue.gd`.
func _on_stage_ready() -> void: pass
func _on_ui_built() -> void: pass
func _accepts_input() -> bool: return true
func _is_world_active() -> bool: return round_state == "running"
func _can_enter_primary() -> bool: return round_state not in ["running", "practice"]
func _default_phone_contact() -> String: return notification_contact
func _handle_action(_action: String) -> void: pass
func _handle_restart_or_schedule(_mode: String) -> void: pass
func _configure_menu(_mode: String) -> void: pass
func _on_date_choice(_index: int) -> void: pass
func _on_choice_selected(_index: int) -> void: pass
func _on_phone_reply(_contact: String, _index: int) -> void: pass
func _on_contact_selected(_contact: String) -> void: pass
func _update_ui() -> void: pass
func _draw_stage() -> void: pass
func _debug_observers() -> Array: return []
