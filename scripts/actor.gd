extends CharacterBody2D
## All characters collide with scenery; supports chibi sprites with procedural walk/hold motion & bubbles.

var tint := Color.WHITE
var marker := "P"
var facing := Vector2.RIGHT
var display_name := ""

var bubble_text := ""
var bubble_color := Color("182436")
var bubble_border := Color("b4ead3")
var bubble_until := -1.0

var wait_ratio := -1.0
var wait_text := ""

var fov_polygon := PackedVector2Array()
var fov_fill := Color(0.95, 0.8, 0.35, 0.14)
var fov_edge := Color(0.95, 0.8, 0.35, 0.55)
var proximity_radius := 0.0

var _sprite: Sprite2D
var _has_sprite := false
var _walk_phase := 0.0
var _idle_phase := 0.0
var _face_right := true
var _dust: Array[Dictionary] = []
var _dust_timer := 0.0
var _font: Font


func _init() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.visible = false
	add_child(_sprite)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "Arial"])


func set_sprite(texture: Texture2D, target_height: float = 52.0) -> void:
	if texture == null:
		_has_sprite = false
		_sprite.visible = false
		queue_redraw()
		return
	_sprite.texture = texture
	var tex_size := texture.get_size()
	var scale_factor := target_height / maxf(1.0, tex_size.y)
	_sprite.scale = Vector2.ONE * scale_factor
	_sprite.position = Vector2(0.0, -target_height * 0.36)
	_sprite.visible = true
	_has_sprite = true
	queue_redraw()


func set_bubble(text: String, now: float, duration: float = 2.6, border: Color = Color.TRANSPARENT) -> void:
	bubble_text = text
	bubble_until = now + duration
	bubble_border = border if border != Color.TRANSPARENT else tint
	queue_redraw()


func clear_bubble() -> void:
	bubble_text = ""
	bubble_until = -1.0


func _process(delta: float) -> void:
	var speed := velocity.length()
	_idle_phase += delta * 2.6
	if facing.x < -0.15:
		_face_right = false
	elif facing.x > 0.15:
		_face_right = true

	if _has_sprite:
		_sprite.flip_h = not _face_right
		var base_scale := _sprite.scale.x
		var tex_h := _sprite.texture.get_height() * base_scale
		var base_y := -tex_h * 0.36
		if speed > 8.0:
			var stride_rate := clampf(speed * 0.14, 9.0, 22.0)
			_walk_phase += delta * stride_rate
			var hop := absf(sin(_walk_phase)) * clampf(speed * 0.045, 2.5, 6.5)
			var tilt := sin(_walk_phase) * clampf(speed * 0.0008, 0.04, 0.11)
			_sprite.position = Vector2(0.0, base_y - hop)
			_sprite.rotation = tilt
			_dust_timer -= delta
			if _dust_timer <= 0.0 and speed >= 90.0:
				_dust_timer = 0.12
				_dust.append({"pos": Vector2(-facing.x * 8.0, 8.0), "r": 4.2, "life": 0.32})
		else:
			var breath := sin(_idle_phase) * 1.2
			_sprite.position = Vector2(0.0, base_y + breath)
			_sprite.rotation = lerpf(_sprite.rotation, 0.0, minf(1.0, delta * 14.0))

	for i in range(_dust.size() - 1, -1, -1):
		_dust[i].life -= delta
		_dust[i].r += delta * 9.0
		if _dust[i].life <= 0.0:
			_dust.remove_at(i)
	if not _dust.is_empty() or _has_sprite:
		queue_redraw()


func _draw() -> void:
	# Vision cone & proximity sense ring (drawn under character).
	if fov_polygon.size() >= 3:
		draw_colored_polygon(fov_polygon, fov_fill)
		draw_polyline(fov_polygon, fov_edge, 1.8)
		if proximity_radius > 0.0:
			draw_arc(Vector2.ZERO, proximity_radius, 0.0, TAU, 36, Color(fov_edge, 0.38), 1.2)

	for puff in _dust:
		var alpha := clampf(float(puff.life) / 0.32, 0.0, 1.0) * 0.38
		draw_circle(puff.pos, float(puff.r), Color(0.92, 0.96, 1.0, alpha))

	if _has_sprite:
		# Ground shadow & subtle color ring for instant gameplay readability.
		draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, 15.0, Color(0.02, 0.04, 0.08, 0.42))
		draw_arc(Vector2.ZERO, 15.5, 0.0, TAU, 28, Color(tint, 0.85), 2.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2(0, 5), 15, Color(0, 0, 0, 0.25))
		draw_circle(Vector2.ZERO, 12, tint)
		draw_arc(Vector2.ZERO, 13, 0, TAU, 32, Color(0.92, 0.96, 1), 1.5)
		draw_line(Vector2.ZERO, facing * 18, tint.lightened(0.4), 3)
		draw_string(ThemeDB.fallback_font, Vector2(-6, 6), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.08, 0.1, 0.14))

	if not display_name.is_empty() and (get_local_mouse_position().length() < 38 or not bubble_text.is_empty()):
		var name_w := _font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var ny := 24.0 if _has_sprite else 28.0
		draw_rect(Rect2(-name_w * 0.5 - 5.0, ny - 12.0, name_w + 10.0, 16.0), Color(0.06, 0.10, 0.16, 0.78), true)
		draw_string(_font, Vector2(-name_w * 0.5, ny), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint.lightened(0.18))

	if wait_ratio >= 0.0:
		var center := Vector2(21, -32)
		draw_circle(center, 12, Color("202739"))
		draw_arc(center, 9, -PI/2, TAU * clampf(wait_ratio, 0, 1) - PI/2, 32, tint, 3, true)


	if not bubble_text.is_empty():
		var size := _font.get_string_size(bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var bw := size.x + 16.0
		var bh := 24.0
		var by := (-78.0 if _has_sprite else -52.0) - (14.0 if wait_ratio >= 0.0 else 0.0)
		var rect := Rect2(-bw * 0.5, by, bw, bh)
		draw_rect(rect, Color(0.07, 0.11, 0.18, 0.94))
		draw_rect(rect, bubble_border, false, 1.6)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-4.0, by + bh), Vector2(4.0, by + bh), Vector2(0.0, by + bh + 6.0)
		]), bubble_border)
		draw_string(_font, Vector2(-size.x * 0.5, by + 16.5), bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("f3f7ff"))
