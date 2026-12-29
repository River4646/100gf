extends "res://scripts/outing_base.gd"
## GTA5-style climax prologue: "Day 47 — 4m15s at Century Mall".

signal prologue_to_day_requested

const Suspicion = preload("res://scripts/suspicion.gd")

const SURVIVAL_LIMIT := 88.0
const COLD_OPEN_PAUSE := 1.6
const B_SIGHT_RADIUS := 238.0
const B_CLOSE_RADIUS := 48.0
const B_HALF_ANGLE := deg_to_rad(55.0)
const C_SIGHT_RADIUS := 170.0
const C_CLOSE_RADIUS := 46.0
const C_HALF_ANGLE := deg_to_rad(65.0)

const PLANTERS: Array[Rect2] = [
	Rect2(300, 310, 52, 74),
	Rect2(835, 455, 52, 74),
]

const BLIND_BOX := Rect2(455, 182, 165, 88)
const LOCKER := Rect2(60, 175, 130, 105)
const DRINKS := Rect2(85, 420, 135, 110)
const QUIET_GALLERY := Rect2(1075, 165, 145, 130)
const CENTRAL_SPOT := Rect2(495, 540, 210, 92)

const B_ROUTE := [
	Vector2(975, 315),
	Vector2(805, 290),
	Vector2(960, 505),
	Vector2(1095, 345),
]
const C_ENTRANCE := Vector2(1115, 620)
const C_DRINK_SPOT := Vector2(160, 480)
const C_GALLERY_LOUNGE := Vector2(1095, 580)

var suspicion: RefCounted
var girl_c: CharacterBody2D
var _stage_built := false

var has_bag := true
var bag_hidden := false
var has_receipt := false
var has_bookmark := false
var has_drink := false
var b_reassured := false
var c_handled := false

var a_parked_until := -1.0
var a_parked_count := 0
var a_rejoin_warned := false
var _last_a_bubble := -10.0

var b_patrol_index := 1
var b_notice_timer := 0.0
var b_msg_sent := false
var b_msg_deadline := -1.0
var b_msg_replied := false
var b_hurry := false

var c_state := "hidden"
var c_step := 0
var message_duration := {}
var c_msg_deadline := -1.0
var c_msg_replied := false
var c_penalty := 0

var site_charge := 0.0
var site_charge_target := ""

var facts: Dictionary = {}
var threads: Dictionary = {}
var unread: Dictionary = {}
var phone_options: Dictionary = {}

var court_trigger := ""
var court_round := 0
var court_score := 0
var court_log: Array[String] = []
var ending_grade := ""
var door_excuse := false
var review_button: Button
var review_text := ""
var ending_title := ""
var ending_summary := ""


func _on_stage_ready() -> void:
	if _stage_built:
		return
	_stage_built = true
	walk_speed = 115.0
	hurry_speed = 185.0
	companion_speed = 132.0
	companion_catchup_speed = 190.0
	_rebuild_world(PLANTERS)

	suspicion = Suspicion.new()
	girl_c = _make_actor("GirlC", "C", Color("99d4bb"))
	phone.set_contact_labels({"A": "绵绵", "B": "金盏凛", "C": "苏叶青"})
	review_button = UIKit.make_button(hud.overlay, Rect2(30, 486, 150, 32), "本局记录")
	review_button.toggle_mode = true
	review_button.pressed.connect(_toggle_review)
	_reset_round("intro")


func _reset_round(target_state: String = "running") -> void:
	round_state = target_state
	door_excuse = false
	review_button.hide()
	review_button.set_pressed_no_signal(false)
	elapsed = 0.0
	holding = true
	hurry_toggled = false
	notification_contact = ""
	notice = ""
	notice_until = 0.0
	a_dialog_collapsed = false
	b_dialog_collapsed = false
	debug_view = false

	has_bag = true
	bag_hidden = false
	has_receipt = false
	has_bookmark = false
	has_drink = false
	b_reassured = false
	c_handled = false

	a_parked_until = -1.0
	a_parked_count = 0
	a_rejoin_warned = false
	_last_a_bubble = -10.0

	b_patrol_index = 1
	b_notice_timer = 0.0
	b_msg_sent = false
	b_msg_deadline = -1.0
	b_msg_replied = false
	b_hurry = false

	c_state = "hidden"
	c_step = 0
	c_msg_deadline = -1.0
	c_msg_replied = false
	c_penalty = 0

	site_charge = 0.0
	site_charge_target = ""

	court_trigger = ""
	court_round = 0
	court_score = 0
	court_log.clear()
	ending_grade = ""
	ending_title = ""
	ending_summary = ""

	facts = {
		"seen_holding": false,
		"seen_bag": false,
		"seen_a_near": false,
		"seen_c_near": false,
		"seen_phone_panic": false,
	}

	suspicion.companion_name = "绵绵 · 凛 · 叶青"
	suspicion.reset()
	configure_actor(player, "P", Color("72c8f1"), Vector2(768, 390), true, "阿迟")
	configure_actor(companion, "A", Color("efb0c5"), Vector2(768, 426), true, "绵绵")
	configure_actor(observer, "B", Color("f1c56b"), Vector2(975, 315), true, "金盏凛")
	observer.facing = Vector2(-0.55, -0.83).normalized()
	observer.proximity_radius = B_CLOSE_RADIUS
	observer.fov_fill = Color(0.95, 0.80, 0.35, 0.16)
	observer.fov_edge = Color(0.95, 0.80, 0.35, 0.62)
	configure_actor(girl_c, "C", Color("99d4bb"), C_ENTRANCE, false, "苏叶青")
	girl_c.proximity_radius = C_CLOSE_RADIUS
	girl_c.fov_fill = Color(0.60, 0.84, 0.74, 0.14)
	girl_c.fov_edge = Color(0.60, 0.84, 0.74, 0.56)
	a_path = PackedVector2Array()

	threads = {
		"A": [{"at": 0.0, "outgoing": false, "kind": "normal", "text": "说好了，盲盒一人拆一只。你不许偷捏。"}],
		"B": [{"at": 0.0, "outgoing": false, "kind": "normal", "text": "我带了新镜头。今天能借你当一回模特吗？"}],
		"C": [],
	}
	unread = {"A": 0, "B": 0, "C": 0}
	phone_options = {"A": [], "B": [], "C": []}
	phone.set_mode("closed")

	hud.choice_panel.hide()
	hud.date_panel.hide()
	hud.menu_panel.hide()
	hud.guide_panel.hide()
	hud.set_suspicion_visible(true)
	hud.set_danger_pulse(0.0)
	_refresh_observer_fov()

	if target_state == "intro":
		_show_intro_splash()
	else:
		hud.overlay.hide()

		observer.set_bubble("……阿迟？", 0.0, 2.5, Color("f1c56b"))
		_notify("WASD 或方向键移动，点击松手后可以急走。", 4.5)
	_update_ui()


func _show_intro_splash() -> void:
	hud.set_splash_layout(art_key_visual)
	hud.overlay_title.text = "第 47 天　你先别松手"
	hud.overlay_body.add_theme_font_size_override("font_size", 16)
	hud.overlay_body.text = "世纪商场三楼　16:15　绵绵把草莓袋挂在你右腕上，牵起你的左手。\n绵绵　「这下好啦。」\n阿迟　「哪里好了？我两只手都没了。」\n绵绵　「嗯。这样你就没手看手机了。」\n手机震了一下。走廊那头，凛举起相机。\n凛　　「穿蓝外套的那位，麻烦往左让一……阿迟？」"


	hud.overlay_button.text = "开始约会"
	hud.overlay_secondary.text = "跳到第 1 天"
	hud.overlay.show()


func _physics_process(delta: float) -> void:
	if round_state != "running" or hud.menu_panel.visible:
		player.velocity = Vector2.ZERO
		companion.velocity = Vector2.ZERO
		observer.velocity = Vector2.ZERO
		girl_c.velocity = Vector2.ZERO
		return

	elapsed += delta
	_expire_bubbles()

	# Player & companion
	_move_player()
	if elapsed < a_parked_until:
		companion.velocity = Vector2.ZERO
		companion.wait_ratio = clampf((a_parked_until - elapsed) / 22.0, 0.0, 1.0)
		companion.wait_text = "挑盲盒 %ds" % ceili(a_parked_until - elapsed)
		if elapsed - _last_a_bubble >= 7.0:
			_last_a_bubble = elapsed
			companion.set_bubble("不行，你挑的我都想要。", elapsed, 2.4, Color("efb0c5"))
		companion.queue_redraw()
	else:
		companion.wait_ratio = -1.0
		companion.wait_text = ""
		if a_parked_until > 0.0 and not a_rejoin_warned:
			a_rejoin_warned = true
			sfx.play("alert")
			companion.set_bubble("……另一只给谁拆呀？", elapsed, 3.0, Color("efb0c5"))
			_notify("绵绵来找你了", 3.5)
		if holding or player.position.distance_to(companion.position) > 66.0:
			var prev_speed := companion_speed
			if not holding and a_rejoin_warned:
				companion_speed = prev_speed * 0.72
			_move_companion()
			companion_speed = prev_speed
		else:
			companion.velocity = Vector2.ZERO
			companion.queue_redraw()

	_update_observer_b(delta)
	_update_girl_c(delta)
	_check_timed_events()
	_process_hotspots(delta)
	_refresh_observer_fov()

	# Tension pulse based on suspicion & direct sightline
	var pulse := 0.0
	if suspicion.value >= 80:
		pulse = 0.65 + 0.25 * sin(elapsed * TAU / 0.8)
		if fmod(elapsed, 0.8) < delta:
			sfx.play("heartbeat")
	if b_notice_timer > 0.05:
		pulse = maxf(pulse, 0.72)
	hud.set_danger_pulse(pulse)

	if suspicion.value >= Suspicion.CRISIS_THRESHOLD:
		_enter_courtroom("crisis")
		return
	if elapsed >= SURVIVAL_LIMIT:
		_enter_courtroom("timeout")
		return
	_update_ui()


func _expire_bubbles() -> void:
	for actor in [player, companion, observer, girl_c]:
		if is_instance_valid(actor) and actor.bubble_until >= 0.0 and elapsed > actor.bubble_until:
			actor.clear_bubble()


func _update_observer_b(delta: float) -> void:
	if elapsed < COLD_OPEN_PAUSE:
		# Cold open dramatic gaze sweep right onto (768, 390)
		var t := clampf(elapsed / COLD_OPEN_PAUSE, 0.0, 1.0)
		var start_dir := Vector2(-0.55, -0.83).normalized()
		var target_dir := (Vector2(768, 390) - observer.position).normalized()
		observer.facing = start_dir.slerp(target_dir, t)
		observer.velocity = Vector2.ZERO
		observer.queue_redraw()
	else:
		var spd := 88.0 if b_hurry else 64.0
		b_patrol_index = _move_patrol(observer, B_ROUTE, b_patrol_index, spd)
		var move_dir: Vector2 = Vector2(observer.facing).normalized()
		var sway := sin(elapsed * 1.45) * 0.42
		observer.facing = move_dir.rotated(sway).normalized()

	var sees_p := _can_see_cone(observer, player.position, B_HALF_ANGLE, B_SIGHT_RADIUS, B_CLOSE_RADIUS)
	if sees_p:
		b_notice_timer += delta
		var rate := 15.0
		var reason := "凛注意到了你"
		if holding and _can_see_cone(observer, companion.position, B_HALF_ANGLE, B_SIGHT_RADIUS + 18.0, B_CLOSE_RADIUS):
			rate = 44.0
			reason = "凛的镜头正对着你们的手"
			if b_notice_timer >= 0.45 and not bool(facts["seen_holding"]):
				facts["seen_holding"] = true
				sfx.play("shutter")
				observer.set_bubble("等一下。你们先别松手。", elapsed, 3.0, Color("ff8a80"))
		elif has_bag:
			rate = 26.0
			reason = "金盏凛盯上了粉色草莓手提袋"
			if b_notice_timer >= 0.50 and not bool(facts["seen_bag"]):
				facts["seen_bag"] = true
				sfx.play("shutter")
				observer.set_bubble("那颗草莓，我刚见过。", elapsed, 2.8, Color("f1c56b"))
		elif companion.visible and player.position.distance_to(companion.position) <= 95.0 and _line_clear(observer.position, companion.position):
			rate = 24.0
			reason = "金盏凛看见绵绵就在你身旁"
			if b_notice_timer >= 0.55 and not bool(facts["seen_a_near"]):
				facts["seen_a_near"] = true
				sfx.play("alert")
				observer.set_bubble("你旁边那位也要入镜吗？", elapsed, 2.8, Color("f1c56b"))
		elif phone.mode != "closed":
			rate = 18.0
			reason = "金盏凛看见你在匆忙按手机"
			if b_notice_timer >= 0.65:
				facts["seen_phone_panic"] = true
		if b_notice_timer >= 0.35:
			_bump_suspicion(rate * delta, 0.0, reason)
			if int(b_notice_timer * 2.0) > int((b_notice_timer - delta) * 2.0):
				sfx.play("alert")
	else:
		b_notice_timer = maxf(0.0, b_notice_timer - delta * 1.4)


func _update_girl_c(delta: float) -> void:
	if c_state == "hidden":
		return
	if c_state == "entering":
		var entry_target := Vector2(1040, 565)
		_move_actor_toward(girl_c, entry_target, 74.0)
	elif c_state == "waiting_drinks":
		_move_actor_toward(girl_c, C_DRINK_SPOT, 108.0)
		if girl_c.position.distance_to(C_DRINK_SPOT) < 22.0:
			girl_c.velocity = Vector2.ZERO
			girl_c.facing = Vector2.RIGHT
			if c_step < 2:
				girl_c.wait_ratio = clampf((44.0 - elapsed) / 28.0, 0.0, 1.0)
				girl_c.wait_text = "占座中"
			else:
				girl_c.wait_ratio = -1.0
				girl_c.wait_text = ""
	elif c_state == "placated":
		girl_c.wait_ratio = -1.0
		girl_c.wait_text = ""
		_move_actor_toward(girl_c, C_GALLERY_LOUNGE, 82.0)
	elif c_state == "hunting":
		girl_c.wait_ratio = -1.0
		girl_c.wait_text = ""
		_move_actor_toward(girl_c, player.position, 96.0)
		if _can_see_cone(girl_c, player.position, C_HALF_ANGLE, C_SIGHT_RADIUS, C_CLOSE_RADIUS):
			var c_rate := 36.0 if (holding or player.position.distance_to(companion.position) < 95.0) else 20.0
			_bump_suspicion(c_rate * delta, 0.0, "苏叶青追着找过来了")

	# Even while C is at DRINKS, if P walks right next to C WITH A, C spots them!
	if girl_c.visible and _can_see_cone(girl_c, player.position, C_HALF_ANGLE, 130.0, C_CLOSE_RADIUS):
		var a_near := companion.visible and player.position.distance_to(companion.position) <= 98.0
		if holding or a_near:
			if not bool(facts["seen_c_near"]):
				facts["seen_c_near"] = true
				sfx.play("alert")
				girl_c.set_bubble("……阿迟？她是谁呀", elapsed, 3.0, Color("ff8a80"))
			_bump_suspicion(34.0 * delta, 0.0, "苏叶青在中庭附近碰上了你和绵绵")


func _check_timed_events() -> void:
	# C Event #1 at t = 4.0s
	if c_step == 0 and elapsed >= 3.5:
		c_step = 1
		c_state = "entering"
		girl_c.visible = true
		girl_c.position = C_ENTRANCE
		girl_c.set_bubble("蓝外套，别回头。", elapsed, 3.0, Color("99d4bb"))
		sfx.play("msg")
		_push_msg("C", false, "timed", "蓝外套，别回头。猜猜我在哪儿？")
		message_duration["C"] = 16.0
		c_msg_deadline = elapsed + message_duration["C"]
		c_msg_replied = false
		notification_contact = "C"
		phone_options["C"] = [
			"★ 茶摊？那正好，帮我占个位置。",
			"我在帮社团搬东西，今天见不了。",
			_opt_first_c(),
		]
		_notify("叶青发来一条消息", 4.0)

	# C Event #1 Deadline Check
	if c_step == 1 and not c_msg_replied and c_msg_deadline > 0.0 and elapsed >= c_msg_deadline:
		c_msg_replied = true
		c_state = "hunting"
		c_penalty += 1
		phone_options["C"] = []
		_bump_suspicion(20.0, 12.0, "叶青没等到回复，来找你了")
		_push_msg("C", false, "deadline", "好，换我猜。你别动。")
		girl_c.set_bubble("换我猜。", elapsed, 3.2, Color("ff8a80"))
		sfx.play("alert")
		_notify("叶青来找你了", 4.0)

	# B Timed Check at t = 22.0s
	if not b_msg_sent and elapsed >= 22.0:
		b_msg_sent = true
		message_duration["B"] = (22.0 if has_bookmark else 17.0)
		b_msg_deadline = elapsed + message_duration["B"]
		b_msg_replied = false
		sfx.play("msg")
		var prompt := "刚才牵着你的那位，方便介绍一下吗？" if facts.seen_holding else ("蓝外套，粉袋子。你今天这身挺上镜。" if facts.seen_bag else "画廊这束光还能撑两分钟。借我个模特？")
		_push_msg("B", false, "timed", prompt)
		notification_contact = "B"
		var b_opt0 := _opt_rin()
		phone_options["B"] = [
			b_opt0,
			"我在西边连廊看展。",
			"[高危] 我有点累，先下楼了。",
		]
		_notify("凛发来一条消息", 4.0)

	if b_msg_sent and not b_msg_replied and b_msg_deadline > 0.0 and elapsed >= b_msg_deadline:
		b_msg_replied = true
		b_hurry = true
		phone_options["B"] = []
		_bump_suspicion(18.0, 10.0, "未及时回金盏凛，她加快速度绕场找人")
		_push_msg("B", false, "deadline", "模特不来，摄影师只好出外景了。")
		observer.set_bubble("我去找你。", elapsed, 3.0, Color("ff8a80"))
		sfx.play("alert")

	# C Event #2 at t = 44.0s
	if c_step == 1 and elapsed >= 44.0:
		c_step = 2
		c_msg_replied = false
		message_duration["C"] = (22.0 if has_bookmark else 16.0)
		c_msg_deadline = elapsed + message_duration["C"]
		sfx.play("msg")
		_push_msg("C", false, "timed", "我给你留了对面的位子。再不来，我就坐你对面去。" if c_state == "waiting_drinks" and girl_c.position.distance_to(C_DRINK_SPOT) < 25 else "我想了想，还是当面跟你打个招呼吧。你在哪儿？")
		notification_contact = "C"
		var c2_opt0 := _opt_second_c()
		var c2_opt2 := _opt_drink()
		phone_options["C"] = [
			c2_opt0,
			"[高危] 我让学弟过去找你，行吗？",
			c2_opt2,
		]
		_notify("叶青又发来一条消息", 4.0)

	if c_step == 2 and not c_msg_replied and c_msg_deadline > 0.0 and elapsed >= c_msg_deadline:
		c_msg_replied = true
		c_state = "hunting"
		c_penalty += 1
		phone_options["C"] = []
		_bump_suspicion(24.0, 15.0, "叶青来找你了")
		_push_msg("C", false, "deadline", "我过来了。等下看见我，别装没看见啊。")
		girl_c.set_bubble("我过来了。", elapsed, 3.0, Color("ff8a80"))
		sfx.play("alert")


func _process_hotspots(delta: float) -> void:
	var candidate := _available_site_action()
	if candidate.is_empty():
		site_charge = 0.0
		site_charge_target = ""
		player.wait_ratio = -1.0
		player.wait_text = ""
		player.queue_redraw()
		return

	if candidate != site_charge_target:
		site_charge = 0.0
		site_charge_target = candidate

	if candidate == "central":
		# Finale enters immediately on click/Enter or after 0.55s standing firmly inside!
		site_charge += delta
		player.wait_ratio = clampf(site_charge / 0.65, 0.0, 1.0)
		player.wait_text = "去中庭见她们"
		player.queue_redraw()
		if site_charge >= 0.65:
			_execute_site_action("central")
		return

	site_charge += delta
	var need := 0.42
	player.wait_ratio = clampf(site_charge / need, 0.0, 1.0)
	player.wait_text = {
		"locker": "藏起草莓袋",
		"blind_box": "陪绵绵挑盲盒",
		"drinks": "取半糖抹茶",
		"gallery": "去画廊见凛",
	}.get(candidate, "")
	player.queue_redraw()
	if site_charge >= need:
		_execute_site_action(candidate)


func _available_site_action() -> String:
	if round_state != "running":
		return ""
	if has_bag and _at_site(LOCKER, false):
		return "locker"
	if _at_site(BLIND_BOX, true) and elapsed >= a_parked_until:
		return "blind_box"
	if not b_reassured and not has_bag and not holding and _at_site(QUIET_GALLERY, false):
		return "gallery"
	if not has_drink and not holding and _at_site(DRINKS, false):
		return "drinks"
	if _ready_for_finale() and _at_site(CENTRAL_SPOT, false):
		return "central"
	return ""


func _execute_site_action(site_id: String) -> void:
	site_charge = 0.0
	site_charge_target = ""
	player.wait_ratio = -1.0
	player.wait_text = ""
	match site_id:
		"locker":
			has_bag = false
			bag_hidden = true
			has_receipt = true
			sfx.play("success")
			player.set_bubble("七号。上回我绕了三圈才找着。", elapsed, 2.5, Color("72c8f1"))
			_notify("7 号柜 · 收好取物票", 4.0)
		"blind_box":
			holding = false
			hurry_toggled = false
			a_parked_until = elapsed + 22.0
			a_parked_count += 1
			a_rejoin_warned = false
			has_bookmark = true
			sfx.play("success")
			companion.set_bubble("两只。你挑左边还是右边？", elapsed, 2.8, Color("efb0c5"))

			_notify("绵绵在挑盲盒 · 22 秒", 4.0)
		"gallery":
			b_reassured = true
			_bump_suspicion(-18.0, 0.0, "在静谧画廊陪金盏凛看展聊光影，疑心消减")
			sfx.play("success")
			observer.set_bubble("站这儿。嗯，这回眼睛是看我的。", elapsed, 2.8, Color("f1c56b"))

			_notify("凛放下了相机", 3.8)
		"drinks":
			has_drink = true
			sfx.play("success")
			player.set_bubble("去冰。她怕吸管响。", elapsed, 2.4, Color("99d4bb"))
			_notify("拿到了半糖抹茶", 3.8)
		"central":
			_enter_courtroom("central")


func _cover_score() -> int:
	var n := 0
	if a_parked_count > 0:
		n += 1
	if b_reassured or b_msg_replied:
		n += 1
	if c_handled or has_drink:
		n += 1
	return n


func _ready_for_finale() -> bool:
	return bag_hidden and _cover_score() >= 2


func _refresh_observer_fov() -> void:
	if round_state == "running":
		observer.fov_polygon = _compute_fov_polygon(observer.position, observer.facing, B_HALF_ANGLE, B_SIGHT_RADIUS, 26)
		var danger := b_notice_timer > 0.1
		observer.fov_fill = Color(1.0, 0.32, 0.32, 0.25) if danger else Color(0.95, 0.80, 0.35, 0.09)
		observer.fov_edge = Color(1.0, 0.42, 0.38, 0.85) if danger else Color(0.95, 0.80, 0.35, 0.58)
		if girl_c.visible and c_state == "hunting":
			girl_c.fov_polygon = _compute_fov_polygon(girl_c.position, girl_c.facing, C_HALF_ANGLE, C_SIGHT_RADIUS, 22)
		else:
			girl_c.fov_polygon = PackedVector2Array()
	else:
		observer.fov_polygon = PackedVector2Array()
		girl_c.fov_polygon = PackedVector2Array()


func _enter_courtroom(trigger_reason: String) -> void:
	round_state = "courtroom"
	court_trigger = trigger_reason
	court_round = 1
	court_log.clear()
	court_score = 0
	if bag_hidden:
		court_score += 1
	if not bool(facts["seen_bag"]):
		court_score += 1
	if not bool(facts["seen_c_near"]):
		court_score += 1
	if bool(facts["seen_holding"]):
		court_score -= 3
	if suspicion.value >= Suspicion.CRISIS_THRESHOLD:
		court_score -= 1

	phone.set_mode("closed")
	hud.set_danger_pulse(0.65 if trigger_reason == "crisis" else 0.28)
	_refresh_observer_fov()
	sfx.play("court")

	# Position trio dramatically in the clear East Atrium (fully visible alongside left Courtroom panel).
	holding = false
	configure_actor(player, "P", Color("72c8f1"), Vector2(895, 368), true, "阿迟")
	player.facing = Vector2.RIGHT
	configure_actor(observer, "B", Color("f1c56b"), Vector2(990, 322), true, "金盏凛")
	observer.facing = Vector2.LEFT
	configure_actor(companion, "A", Color("efb0c5"), Vector2(842, 345), true, "绵绵")
	companion.facing = Vector2.RIGHT
	configure_actor(girl_c, "C", Color("99d4bb"), Vector2(980, 412), true, "苏叶青")
	girl_c.facing = Vector2.LEFT
	observer.set_bubble("阿迟，等一下。", elapsed, 3.0, Color("f1c56b"))
	queue_redraw()

	_present_courtroom_round()
	_update_ui()


func _present_courtroom_round() -> void:
	if court_round == 1:
		var prompt := ""
		if bool(facts["seen_holding"]):
			prompt = "我可以删。删之前你得告诉我，她知道我吗？"
		elif bool(facts["seen_bag"]):
			prompt = "刚才你还拎着一袋草莓。给谁买的？"
		elif bool(facts["seen_a_near"]) or bool(facts["seen_c_near"]):
			prompt = "刚才跟你走在一起的，是哪位？"
		else:
			prompt = "我就借你拍张照。怎么，你还得赶下一场？"

		var opt0 := "[高危] 她刚才没站稳。我扶了一下。" if bool(facts["seen_holding"]) else (
			"★ 替人寄东西。你看，七号柜，刚办的。" if has_receipt else
			("★ 刚才在画廊，我等的就是你。" if b_reassured else "社团临时叫我来跑个腿。")
		)
		var opt1 := "★ 同学托我带杯抹茶。你看，冰都没加。" if (has_drink and not bool(facts["seen_holding"])) else (
			"★ 替朋友抽盲盒。就这一单，排了好久。" if (has_bookmark and not bool(facts["seen_holding"])) else
			"同校的，路上碰见了。"
		)
		var opt2 := "[高危] 我先回学校，路上给你发消息。"
		hud.configure_choice_panel(
			"金盏凛　·　中庭  1 / 2",
			"凛把相机背带从手腕上绕下来。\n「%s」" % prompt,
			[opt0, opt1, opt2],
			"",
			Color("f1c56b"),
			art_portraits.get("B", null)
		)
		hud.choice_panel.show()
	else:
		var prompt2 := ""
		if bool(facts["seen_holding"]):
			prompt2 = "她一动，你为什么先看我？"
		elif has_receipt and has_bookmark and has_drink:
			prompt2 = "一张取物票，一张盲盒票，还有杯抹茶。阿迟，你跑了几趟啊？"
		else:
			prompt2 = "我还想给你个惊喜呢。你先介绍一下吧。"

		var all_three_props := has_receipt and has_bookmark and has_drink and not bool(facts["seen_holding"])
		var r2_opt0 := "★ 我请晚饭。坐下来吧，一个一个认识。" if all_three_props else (
			"★ 叶青，先拿着。给你介绍两位朋友。" if (has_drink and not bool(facts["seen_holding"])) else
			"我总以为来得及。结果让你们都等了。"
		)
		var r2_opt1 := "[高危] 我今天约了你们三个。是我没说。" if bool(facts["seen_holding"]) else (
			"★ 想给你们挑点见面礼。还没挑齐。" if has_bookmark else
			"学生会让我来踩点，真是碰巧。"
		)
		var r2_opt2 := "[高危] ……我突然想起来，宿舍要关门了。"
		hud.configure_choice_panel(
			"苏叶青　·　中庭  2 / 2",
			"绵绵缩回了手。你下意识看向叶青。\n「%s」" % prompt2,
			[r2_opt0, r2_opt1, r2_opt2],
			"",
			Color("99d4bb"),
			art_portraits.get("C", null)
		)
		hud.choice_panel.show()


func _on_choice_selected(index: int) -> void:
	if round_state != "courtroom":
		return
	hud.choice_panel.hide()
	if court_round == 1:
		match index:
			0:
				if bool(facts["seen_holding"]):
					court_score -= 2
					court_log.append("凛看着照片里扣在一起的手指。")
					observer.set_bubble("你扶人，还要扣住人家手指啊？", elapsed, 2.5, Color("ff8a80"))
				elif has_receipt or b_reassured:
					court_score += 2
					court_log.append("凛把相机放低了一点。")
					observer.set_bubble("七号柜。那东西是谁的？" if has_receipt else "嗯，我听着呢。", elapsed, 2.4, Color("f1c56b"))
				else:
					court_score += 1
					court_log.append("凛没再追问。")
			1:
				if (has_drink or has_bookmark) and not bool(facts["seen_holding"]):
					court_score += 2
					court_log.append("凛听完了你代买的解释。")
					observer.set_bubble("替人买的？", elapsed, 2.4, Color("f1c56b"))
				else:
					court_log.append("你说只是碰巧遇见。")
			2:
				court_score -= 1
				court_log.append("你想先走，凛叫住了你。")
				observer.set_bubble("行。先把我这句话听完。", elapsed, 2.5, Color("ff8a80"))
		sfx.play("court")
		court_round = 2
		_present_courtroom_round()
	else:
		var ex_ready := has_receipt and has_bookmark and has_drink and not bool(facts["seen_holding"])
		if ex_ready and index == 0:
			_finish_prologue("EX")
			return
		match index:
			0:
				if has_drink and not bool(facts["seen_holding"]):
					court_score += 2
					court_log.append("你把半糖抹茶递给了叶青。")
				else:
					court_score += 1 if not bool(facts["seen_holding"]) else 0
					court_log.append("你承认让她们久等了。")
			1:
				if bool(facts["seen_holding"]):
					court_score -= 1
					court_log.append("你说出了另外两份约会。")
				elif has_bookmark:
					court_score += 1
					court_log.append("你拿出了盲盒票。")
			2:
				court_score -= 3
				court_log.append("你说宿舍快关门了。")
				door_excuse = true
		if bool(facts["seen_holding"]) or court_score <= 0:
			_finish_prologue("F")
		elif not bool(facts["seen_bag"]) and not bool(facts["seen_c_near"]) and bag_hidden and court_score >= 3:
			_finish_prologue("S")
		else:
			_finish_prologue("A")


func _finish_prologue(grade: String) -> void:
	round_state = "finished"
	ending_grade = grade
	hud.choice_panel.hide()
	hud.set_danger_pulse(0.0 if grade in ["S", "EX"] else (0.55 if grade == "F" else 0.18))
	sfx.play("fail" if grade == "F" else "success")

	match grade:
		"EX":
			ending_title = "EX　加一个人"
			ending_summary = "叶青　「四个人的桌子，我来订。群里发个定位吧。」\n阿迟　「好，我建个群。」\n凛　　「不用。绵绵，把阿迟拉进来。」\n手机一震。你已加入群聊「他到底约了几点」。\n叶青　「等等，你怎么也叫他阿迟？」"
		"S":
			ending_title = "S　这张不用删"
			ending_summary = "凛　　「都往中间站站。阿迟，你手放自然一点。」\n快门响了。照片里，阿迟两手笔直，贴着裤缝。\n绵绵　「你好像来拍证件照的哦。」"
		"A":
			ending_title = "A　暂时相信"
			ending_summary = "叶青　「好啦，今天先信你。」\n阿迟刚松了口气，叶青把手机递了过来。\n叶青　「那下次你挑个时间。我看着你填，免得你又忘了。」\n日历打开了。阿迟的手指悬在屏幕上。"
		_:
			ending_title = "F　空出来的手"
			var silence := "凛关掉了相机。" if facts.seen_holding else "叶青按灭了手机。"
			var gesture := "绵绵摊开手，等你把取物票还给她。" if bag_hidden else "绵绵把草莓袋的提绳从你腕上取下来。"
			ending_summary = "%s\n绵绵　「你刚才一直往那边看。我还以为那边也有卖盲盒的。」\n%s\n绵绵　「我自己拿吧。」" % [silence, gesture]
	if door_excuse:
		ending_summary = "绵绵看了一眼手机。「下午四点？」\n" + ending_summary

	var review: Array[String] = []
	review.append("牵手照片　%s" % ("拍到了" if facts.seen_holding else "没有拍到"))
	review.append("草莓袋　　%s" % ("已寄存" if bag_hidden else "还在手里"))
	review.append("随身物品　%s" % _items_text())
	review.append_array(court_log)
	review_text = "\n".join(review)
	hud.set_welcome_layout(false)
	_show_review(false)
	review_button.show()
	hud.overlay_button.text = "查看今天的安排"
	hud.overlay_secondary.text = "重试第 47 天"
	hud.overlay.show()
	_update_ui()


func _toggle_review() -> void:
	_show_review(review_button.button_pressed)


func _show_review(open: bool) -> void:
	hud.overlay_scroll.scroll_vertical = 0
	review_button.text = "返回结局" if open else "本局记录"
	hud.overlay_title.text = "第 47 天　约会记录" if open else ending_title
	hud.overlay_body.text = review_text if open else ending_summary + (
		"\n\n第 1 天　第一份兼职\n\n平台通知　签约成功。\n平台通知　签约成功。\n平台通知　另有 98 条同类消息。\n阿迟　　「……我刚才就点了一下吧？」"
	)


func _toggle_hand() -> void:
	var released := holding
	super._toggle_hand()
	if released:
		companion.set_bubble("哎？空出来那只也归我呀。", elapsed, 2.0, Color("efb0c5"))
		_notify("松手后按住 Shift 或点击急走。", 2.0)

func _items_text() -> String:
	var items: Array[String] = []
	if has_receipt:
		items.append("取物票")
	if has_bookmark:
		items.append("盲盒票")
	if has_drink:
		items.append("半糖抹茶")
	return "、".join(items) if items else "无"


func _opt_first_c() -> String:
	return "★ 刚存好给你的惊喜。茶摊等我？" if bag_hidden else "我还要去趟西门。你先找地方坐？"


func _opt_second_c() -> String:
	return "★ 刚抽了个小东西。休息区见，给你看。" if has_bookmark else "★ 去休息区坐会儿？这回我来找你。"


func _opt_drink() -> String:
	return "★ 半糖，去冰。我带到休息区给你。" if has_drink else "老师来电话了，你先别进中庭。"


func _opt_rin() -> String:
	return "★ 刚替社长买完盲盒。去画廊当面说？" if has_bookmark else "★ 画廊见？我过去找你。"


func _on_phone_reply(contact: String, index: int) -> void:
	var choices: Array = phone_options.get(contact, [])
	if round_state != "running" or index < 0 or index >= choices.size():
		return
	var text := str(choices[index])
	text = text.trim_prefix("★ ").trim_prefix("[高危] ")
	_push_msg(contact, true, "normal", text)
	phone_options[contact] = []
	unread[contact] = 0

	if contact == "C":
		c_msg_replied = true
		if c_step == 1:
			if index == 0 or (index == 2 and bag_hidden):
				c_state = "waiting_drinks"
				sfx.play("success")
				_push_msg("C", false, "normal", "行。你有两分钟想好怎么包装。" if index == 2 else "猜错。我正往茶摊走，你也来，算你半分。")
				girl_c.set_bubble("我去占座。", elapsed, 2.8, Color("99d4bb"))
				_notify("叶青去茶摊了", 3.8)
			elif index == 1:
				c_state = "entering"
				c_penalty += 1
				_bump_suspicion(20.0, 8.0, "敷衍打发苏叶青，引起小怀疑")
				_push_msg("C", false, "normal", "这么巧，我正好有两只手。真不用我帮忙？")
				girl_c.set_bubble("真不用帮忙？", elapsed, 2.8, Color("f1c56b"))
				sfx.play("alert")
			else:
				c_state = "waiting_drinks"
				_bump_suspicion(8.0, 0.0, "叶青还在等你确认地点")
				_push_msg("C", false, "normal", "那我去茶摊。西门离这儿可不远，别让我等太久。")
		elif c_step == 2:
			if index == 0 or (index == 2 and has_drink):
				c_state = "placated"
				c_handled = true
				sfx.play("success")
				_push_msg("C", false, "normal", "你还记得。那我等你，靠窗第二桌。" if index == 2 else "靠窗第二张桌子。你一抬头就能看见我。")
				girl_c.set_bubble("靠窗第二桌。", elapsed, 2.8, Color("99d4bb"))
				_notify("叶青在休息区等你", 3.8)
			else:
				c_state = "hunting"
				c_penalty += 1
				_bump_suspicion(22.0, 12.0, "第二波托词翻车，苏叶青亲自找过来了")
				_push_msg("C", false, "deadline", "我还没说我要去中庭呢。" if index == 2 else "我又不认识你学弟。还是我来找你吧。")
				girl_c.set_bubble("我自己过去。", elapsed, 3.0, Color("ff8a80"))
				sfx.play("alert")
	elif contact == "B":
		b_msg_replied = true
		if index == 0:
			var calm := -14.0 if has_bookmark else -8.0
			_bump_suspicion(calm, 0.0, "凛答应去画廊见面")
			sfx.play("success")
			_push_msg("B", false, "normal", "好。小票收好，我又不报销。" if has_bookmark else "行。那我把这束光留给你。")
			observer.set_bubble("那好，我在画廊等你", elapsed, 2.6, Color("f1c56b"))
		elif index == 1:
			_bump_suspicion(8.0, 0.0, "金盏凛半信半疑地继续在场内巡视")
			_push_msg("B", false, "normal", "这么巧。我下一张就拍那儿。")
		else:
			b_hurry = true
			_bump_suspicion(22.0, 10.0, "借口回家反而让金盏凛提高警惕")
			_push_msg("B", false, "deadline", "你每次想挂电话都用这句。咱俩在打字。")
			sfx.play("alert")
	_update_ui()


func _on_contact_selected(contact: String) -> void:
	if unread.has(contact) and phone.mode != "closed":
		unread[contact] = 0
		if notification_contact == contact and phone_options.get(contact, []).is_empty():
			notification_contact = ""
	_update_ui()


func _handle_action(action: String) -> void:
	match action:
		"primary":
			if round_state == "intro":
				_reset_round("running")
			elif round_state == "finished":
				prologue_to_day_requested.emit()
			else:
				var site_id := _available_site_action()
				if not site_id.is_empty():
					_execute_site_action(site_id)
		"secondary":
			if round_state == "intro":
				prologue_to_day_requested.emit()
			elif round_state == "finished":
				_reset_round("running")
		"primary_action":
			var site := _available_site_action()
			if not site.is_empty():
				_execute_site_action(site)
			else:
				_notify("靠近地点后点击互动。", 3.0)
		"secondary_action":
			if _ready_for_finale():
				_notify("去中庭见她们吧。", 3.5)
			else:
				_notify("寄好草莓袋，再完成任意两项目标。", 3.5)
		"notification":
			if not notification_contact.is_empty():
				_open_phone(notification_contact)
		"review_guide":
			hud.menu_panel.hide()
			_notify("松手后可以急走。寄好草莓袋，再完成背包中的任意两项。", 4.5)
		"practice":
			hud.menu_panel.hide()
			_reset_round("running")


func _handle_restart_or_schedule(mode: String) -> void:
	hud.menu_panel.hide()
	if mode == "confirm_restart":
		_reset_round("running")
	elif mode == "confirm_schedule":
		prologue_to_day_requested.emit()


func _configure_menu(mode: String) -> void:
	for key in hud.menu_buttons:
		hud.menu_buttons[key].visible = false
	match mode:
		"help":
			hud.menu_title.text = "第 47 天　怎么玩"
			hud.menu_body.text = (
				"WASD 或方向键移动，松手后按 Shift 急走。\n" +
				"躲开凛的镜头，按 Tab 看消息。时间会继续走。\n\n" +
				"去寄物柜放好草莓袋，再完成以下任意两项就能去中庭。\n" +
				"陪绵绵挑盲盒、回凛消息或见她、给叶青取茶或约好休息区。"


			)
			hud.menu_buttons.back.visible = true
			hud.menu_buttons.review_guide.visible = true
			hud.menu_buttons.restart.visible = true
			hud.menu_buttons.restart.text = "重试第 47 天…"
			hud.menu_buttons.exit.visible = true
		"confirm_restart":
			hud.menu_title.text = "重新开始约会？"
			hud.menu_body.text = "回到下午四点一刻，重新开始。"
			hud.menu_buttons.confirm.text = "确认重开"
			hud.menu_buttons.confirm.visible = true
			hud.menu_buttons.back.visible = true
		"confirm_exit":
			hud.menu_title.text = "确认退出游戏？"
			hud.menu_body.text = "退出整个演示程序。"
			hud.menu_buttons.confirm.text = "确认退出"
			hud.menu_buttons.confirm.visible = true
			hud.menu_buttons.back.visible = true


func _is_world_active() -> bool:
	return round_state == "running"


func _can_enter_primary() -> bool:
	if round_state in ["intro", "finished"]:
		return true
	return round_state == "running" and not _available_site_action().is_empty()


func _default_phone_contact() -> String:
	if int(unread.get("C", 0)) > 0 or not phone_options.get("C", []).is_empty():
		return "C"
	if int(unread.get("B", 0)) > 0 or not phone_options.get("B", []).is_empty():
		return "B"
	return "C"


func _push_msg(contact: String, outgoing: bool, kind: String, text: String) -> void:
	threads[contact].append({
		"at": elapsed,
		"outgoing": outgoing,
		"kind": kind,
		"text": text,
	})
	if not outgoing and (phone.mode == "closed" or phone.selected_contact != contact):
		unread[contact] = int(unread.get(contact, 0)) + 1


func _bump_suspicion(delta_val: float, new_floor: float, msg: String) -> void:
	suspicion.retained_floor = maxf(suspicion.retained_floor, new_floor)
	suspicion.value = clampf(suspicion.value + delta_val, suspicion.retained_floor, Suspicion.CRISIS_THRESHOLD)
	if not msg.is_empty():
		suspicion.reason = msg
	suspicion._update_stage()


func _clock_string() -> String:
	var sim_sec := int(elapsed * 2.89)
	var total_sec := 15 * 60 + mini(255, sim_sec)
	return "16:%02d:%02d · 第47天" % [total_sec / 60, total_sec % 60]


func _update_ui() -> void:
	hud.title_label.text = "第 47 天　你先别松手"
	var remain := maxf(0.0, SURVIVAL_LIMIT - elapsed)
	var sim_remain := ceili(remain * 2.89)
	hud.timer_label.text = "%02d:%02d" % [sim_remain / 60, sim_remain % 60]
	hud.timer_label.add_theme_color_override("font_color", Color("ff9e92") if remain <= 20.0 else Color("9cdbce"))

	if round_state == "running":
		var checklist: Array[String] = []
		checklist.append("[✓] 草莓袋已藏" if bag_hidden else "[ ] 藏草莓袋(寄物柜)")
		checklist.append("[✓] 陪绵绵挑盲盒" if a_parked_count > 0 else "[ ] 盲盒墙")
		checklist.append("[✓] 叶青" if c_handled or has_drink else "[ ] 叶青（抹茶或约见）")
		checklist.append("[✓] 凛" if b_reassured or b_msg_replied else "[ ] 凛（回信或画廊）")
		hud.objective_label.text = "◇  去寄物柜放好草莓袋"
		if elapsed < 2.5 and holding:
			hud.objective_label.text = "◇  松手，躲到书店后面。"
		elif _ready_for_finale():
			hud.objective_label.text = "◇  去中庭见她们，或再逛一会儿"
		elif bag_hidden:
			hud.objective_label.text = "◇  再完成 %d 项就能去中庭。点左下角查看目标。" % (2 - _cover_score())
		hud.details.text = "   ".join(checklist)
		if not holding and elapsed < 2.5 and has_bag:
			hud.objective_label.text = "◇  先腾一只手。去寄物柜放好草莓袋。"
		hud.status_label.text = _status_or_notice("")
		hud.status_label.modulate.a = clampf((notice_until - elapsed) * 3, 0, 1)
	else:
		hud.objective_label.text = ""
		hud.status_label.text = ""

	var bag_tag := "提着草莓袋" if has_bag else "袋已锁寄物柜"
	var prop_str := "｜随身物品：" + _items_text()
	var hand_str := "牵手中" if holding else ("挑盲盒 %ds" % maxi(0, ceili(a_parked_until - elapsed)) if elapsed < a_parked_until else "已松手同行")
	var playing := round_state == "running"
	hud.shade.visible = round_state == "courtroom"
	hud.inventory.visible = playing
	if playing:
		hud.details.text += "\n" + bag_tag + prop_str
	else:
		hud.details.hide()
	hud.inventory.text = ("收起" if hud.details.visible else "目标 / 背包  %d" % (int(has_receipt) + int(has_bookmark) + int(has_drink)))
	hud.pair_label.text = "♥  绵绵  ·  " + hand_str
	hud.set_suspicion_visible(playing and suspicion.value >= 50)
	hud.stage_label.visible = hud.bar.visible
	hud.reason_label.visible = hud.bar.visible

	hud.stage_label.text = "怀疑：%d%%" % roundi(suspicion.value)
	hud.bar.value = suspicion.value
	hud.reason_label.text = suspicion.reason

	var unread_total := int(unread.get("A", 0)) + int(unread.get("B", 0)) + int(unread.get("C", 0))
	# Items can change while a timed message is open.
	if round_state == "running" and not phone_options.C.is_empty():
		if c_step == 1:
			phone_options.C[2] = _opt_first_c()
		else:
			phone_options.C[0] = _opt_second_c()
			phone_options.C[2] = _opt_drink()
	if round_state == "running" and not phone_options.B.is_empty():
		phone_options.B[0] = _opt_rin()
	var active_c: bool = not (phone_options.get("C", []) as Array).is_empty()
	var active_b: bool = not (phone_options.get("B", []) as Array).is_empty()
	if round_state == "running" and (active_c or active_b):
		var urgency_parts: Array[String] = []
		if active_c and c_msg_deadline > elapsed:
			urgency_parts.append(("叶青　蓝外套，别回头。  %ds" if c_step == 1 else "叶青　%ds") % ceili(c_msg_deadline - elapsed))
		if active_b and b_msg_deadline > elapsed:
			urgency_parts.append("凛确认 %ds" % ceili(b_msg_deadline - elapsed))
		hud.notification_button.text = "" + " / ".join(urgency_parts)
		hud.notification_button.visible = true
		hud.sub_status_label.text = "未读消息 [%d] · 限时回复倒计时" % maxi(1, unread_total)
	else:
		hud.notification_button.visible = unread_total > 0 and round_state == "running"
		if unread_total > 0:
			hud.notification_button.text = "查看未读消息 [%d]（Tab）" % unread_total
		hud.sub_status_label.text = "手机待命中 · 按 Tab 随时查看" if round_state == "running" else ""

	# Action bar
	var can_act := round_state == "running"
	hud.hand_button.disabled = not can_act or (not holding and elapsed < a_parked_until)
	hud.hand_button.text = "松手 (E)" if holding else "牵手 (E)"
	hud.hurry_button.disabled = not can_act or holding
	if holding:
		hurry_toggled = false
		hud.hurry_button.set_pressed_no_signal(false)
	hud.hurry_button.text = "急走中" if (hurry_toggled and not holding) else "急走 (Shift)"

	var site := _available_site_action()
	var site_labels := {
		"locker": "寄存草莓袋 (Enter)",
		"blind_box": "陪绵绵挑盲盒 (Enter)",
		"drinks": "取半糖抹茶 (Enter)",
		"gallery": "去画廊见凛 (Enter)",
		"central": "去中庭见她们",
	}
	hud.primary_action_button.disabled = site.is_empty()
	hud.primary_action_button.text = site_labels.get(site, "靠近区域互动")
	hud.secondary_action_button.disabled = true
	hud.secondary_action_button.hide()
	hud.phone_button.text = ("手机·收起" if phone.mode != "closed" else "手机 (Tab)") + (" [%d]" % unread_total if unread_total > 0 else "")

	var c_status := "苏叶青"
	if active_c and c_msg_deadline > elapsed:
		c_status = "限时消息　还剩 %d 秒" % ceili(c_msg_deadline - elapsed)
	elif c_state == "hunting":
		c_status = "叶青正在找你"
	elif c_state == "waiting_drinks":
		c_status = "叶青去茶摊占座了"
	elif c_handled:
		c_status = "叶青在休息区等你"

	var b_status := "凛在大厅拍照"
	if active_b and b_msg_deadline > elapsed:
		b_status = "限时消息　还剩 %d 秒" % ceili(b_msg_deadline - elapsed)
	elif b_reassured:
		b_status = "已经在画廊见过凛"

	var a_status := "绵绵正在【盲盒墙】专心抽盒" if elapsed < a_parked_until else "绵绵和你一起逛商场"

	phone.refresh({
		"clock": _clock_string(),
		"duration": message_duration,
		"remaining": {"B": b_msg_deadline - elapsed if active_b else 0.0, "C": c_msg_deadline - elapsed if active_c else 0.0},
		"threads": threads,
		"unread": unread,
		"options": phone_options,
		"status": {
			"A": a_status,
			"B": b_status,
			"C": c_status,
		},
	})
	queue_redraw()


func _draw_stage() -> void:
	if round_state == "running" and suspicion.value >= 20:
		var pos := observer.position + Vector2(24, -40)
		var color := Color("ff6472") if suspicion.value >= 80 else Color("f4b860")
		draw_circle(pos, 13, color)
		_map_text(pos + Vector2(-5, 7), "!" if suspicion.value >= 50 else "?", 20, Color("222336"))
	_draw_site(LOCKER, "寄物柜", "寄存草莓袋" if has_bag else "已存入 7 号柜", Color("6bc2d9"))
	_draw_site(BLIND_BOX, "盲盒墙", "挑选中 %d 秒" % ceili(a_parked_until - elapsed) if elapsed < a_parked_until else "带绵绵一起来拆盒", Color("efb0c5"))
	_draw_site(DRINKS, "手摇茶摊", "抹茶已备" if has_drink else ("松手后取茶" if holding else "半糖去冰"), Color("80d4b0"))
	_draw_site(QUIET_GALLERY, "静谧画廊", "已见过凛" if b_reassured else ("先寄存草莓袋" if has_bag else "松手后见凛"), Color("f1c56b"))
	var ready := _ready_for_finale()
	var hint := "先寄存草莓袋" if not bag_hidden else "还差 %d 项" % (2 - _cover_score())
	_draw_site(CENTRAL_SPOT, "中庭", "进去见她们" if ready else hint, Color("7cf2b2") if ready else Color("7087a4"))

	if is_instance_valid(player) and has_bag and round_state == "running":
		var bag_pos := player.position + Vector2(14.0, -2.0)
		draw_rect(Rect2(bag_pos.x - 6, bag_pos.y - 6, 12, 14), Color("ff7ca8"))
		draw_rect(Rect2(bag_pos.x - 6, bag_pos.y - 6, 12, 14), Color("ffd8e6"), false, 1.5)


func _debug_observers() -> Array:
	var list: Array = [{
		"actor": observer,
		"radius": B_SIGHT_RADIUS,
		"route": B_ROUTE,
		"targets": [[player.position, _can_see_cone(observer, player.position, B_HALF_ANGLE, B_SIGHT_RADIUS, B_CLOSE_RADIUS)]],
	}]
	if is_instance_valid(girl_c) and girl_c.visible:
		list.append({
			"actor": girl_c,
			"radius": C_SIGHT_RADIUS,
			"route": [],
			"targets": [[player.position, _can_see_cone(girl_c, player.position, C_HALF_ANGLE, C_SIGHT_RADIUS, C_CLOSE_RADIUS)]],
		})
	return list
