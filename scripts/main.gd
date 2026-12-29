extends "res://scripts/outing_base.gd"
## Segment A & standalone single-outing demo: moving date with A, window bookmark, B sightings, and C message.

signal day_a_completed

const Suspicion = preload("res://scripts/suspicion.gd")
const Story = preload("res://scripts/scenario_story.gd")
const WindowDate = preload("res://scripts/window_date.gd")
const PlayerGuide = preload("res://scripts/player_guide.gd")

const ROUND_SECONDS := 75.0
const B_APPEAR_SECONDS := 8.0
const B_SPEED := 58.0
const DESTINATION := Rect2(1085, 330, 130, 130)
const PLAYER_START := Vector2(140, 390)
const A_START := Vector2(140, 426)
const B_ROUTE := [
	Vector2(800, 230), Vector2(350, 230), Vector2(350, 535),
	Vector2(1000, 535), Vector2(1000, 290), Vector2(800, 290),
]

var day_context: RefCounted
var day_menu_available := false
var _day_continue_sent := false

var suspicion: Suspicion = Suspicion.new()
var story: Story = Story.new()
var window_date: WindowDate = WindowDate.new()
var guide: PlayerGuide = PlayerGuide.new()

var practice_moved := false
var question_escape_distance := 220.0
var phone_open_seconds := 0.0
var last_a_reaction_count := 0
var b_active := false
var patrol_index := 1
var result_reason := ""
var player_seen := false
var a_seen := false
var near_pair := false
var goal_wait_seen := false
var _question_signature := ""


func _on_stage_ready() -> void:
	if day_context != null:
		hud.title_label.text = "第一段 · 陪 A 逛书店"
	reset_round(false)


func _on_ui_built() -> void:
	if day_menu_available and day_context == null:
		hud.menu_buttons.schedule = UIKit.make_button(
			hud.menu_panel, Rect2(20, 435, 410, 38), "返回排班…", func(): _on_action("request_schedule"))


func _is_world_active() -> bool:
	return round_state in ["running", "practice"]


func _can_enter_primary() -> bool:
	return round_state not in ["running", "practice"]


func _default_phone_contact() -> String:
	if not notification_contact.is_empty():
		return notification_contact
	return "B" if story.b_phase == "phone" else "C"


func _on_contact_selected(contact: String) -> void:
	story.mark_read(contact)


func _on_date_choice(index: int) -> void:
	_choose_a(index)


func _on_choice_selected(index: int) -> void:
	_choose_b(index, "face")


func _on_phone_reply(contact: String, index: int) -> void:
	_phone_reply(contact, index)


func _begin_practice() -> void:
	reset_round(false)
	round_state = "practice"
	hud.overlay.hide()
	guide.restart()
	_update_ui()


func _start_formal(with_hints: bool) -> void:
	reset_round(true)
	guide.begin_round(with_hints)
	_update_ui()


func _handle_action(action: String) -> void:
	match action:
		"primary":
			if round_state == "intro":
				_begin_practice()
			elif round_state in ["success", "timeout"]:
				if day_context == null:
					reset_round(true)
				elif not _day_continue_sent:
					_day_continue_sent = true
					day_a_completed.emit()
		"secondary":
			if round_state == "intro":
				_start_formal(false)
			elif day_context == null:
				_begin_practice()
		"practice":
			if day_context != null and round_state not in ["intro", "practice"]:
				return
			if round_state == "running":
				_open_menu("confirm_practice")
			else:
				_begin_practice()
		"confirm_practice":
			_begin_practice()
		"review_guide":
			guide.restart()
			hud.menu_panel.hide()
		"skip_guidance":
			if round_state == "practice":
				_start_formal(false)
			else:
				guide.skip()
		"notification":
			if round_state == "practice":
				_start_formal(true)
			elif not notification_contact.is_empty():
				_open_phone(notification_contact)
		"primary_action":
			if round_state == "running" and story.b_phase != "face" and not hud.menu_panel.visible:
				phone.set_mode("closed")
				a_dialog_collapsed = false
		"secondary_action":
			if round_state != "running" or hud.menu_panel.visible:
				return
			if story.b_phase in ["phone", "resolved", "await_message"]:
				_open_phone("B")
			else:
				phone.set_mode("closed")
				b_dialog_collapsed = false
				if story.b_phase != "face" and b_active and player.position.distance_to(observer.position) <= 105.0 and _line_clear(player.position, observer.position):
					_begin_question()


func _handle_restart_or_schedule(mode: String) -> void:
	if day_context != null or mode == "confirm_schedule":
		day_restart_requested.emit()
		return
	reset_round(true)


func _configure_menu(mode: String) -> void:
	var buttons: Dictionary = hud.menu_buttons
	var showing_help := mode == "help"
	for key in ["review_guide", "practice", "restart", "exit"]:
		buttons[key].visible = showing_help
	if buttons.has("schedule"):
		buttons.schedule.visible = showing_help
	buttons.confirm.visible = not showing_help
	buttons.back.text = "返回游戏" if showing_help else "取消，继续游戏"
	if day_context != null:
		buttons.practice.visible = showing_help and round_state in ["intro", "practice"]
		buttons.restart.text = "返回排班…"
	if showing_help:
		hud.menu_title.text = "帮助与菜单"
		hud.menu_body.text = "用 WASD / 方向键移动，其余动作直接点击。\n手机和交谈时，约会仍会继续。\n\n可选：E 牵手，Tab 手机，Shift 快走。\nEsc 只收起或返回。"
	elif mode == "confirm_exit":
		hud.menu_title.text = "退出游戏？"
		hud.menu_body.text = "本次约会不会保存。\n点击确认后退出；Esc 或取消可继续。"
		buttons.confirm.text = "确认退出"
	elif mode == "confirm_practice":
		hud.menu_title.text = "重新上手练习？"
		hud.menu_body.text = "这会重新开始本轮，进入不计时的移动练习。"
		buttons.confirm.text = "确认进入练习"
	elif day_context != null or mode == "confirm_schedule":
		hud.menu_title.text = "返回排班？"
		hud.menu_body.text = "返回后可重新选排班。当前约会的进度、消息和选择会清空。" if day_context == null else "返回后可重新选排班。今天已经发生的约会、消息和选择会清空。"
		buttons.confirm.text = "确认返回排班"
	else:
		hud.menu_title.text = "重新开始约会？"
		hud.menu_body.text = "角色、消息、选择和计时都会重新开始。\n熟悉后的重玩不再重复教学。"
		buttons.confirm.text = "确认重新开始"


func reset_round(start_immediately: bool = true) -> void:
	configure_actor(player, "P", Color("72c8f1"), PLAYER_START)
	configure_actor(companion, "A", UIKit.ACCENT_PINK, A_START)
	configure_actor(observer, "B", UIKit.ACCENT_AMBER, B_ROUTE[0], false)
	elapsed = 0.0
	holding = true
	b_active = false
	patrol_index = 1
	travel_direction = Vector2.RIGHT
	a_path.clear()
	suspicion.companion_name = "A"
	suspicion.reset()
	story.day_mode = day_context != null
	story.reset()
	window_date.reset()
	guide.begin_round(false)
	practice_moved = false
	hurry_toggled = false
	a_dialog_collapsed = false
	b_dialog_collapsed = false
	notification_contact = ""
	hud.menu_panel.hide()
	phone.set_mode("closed")
	phone.select_contact("C")
	phone_open_seconds = 0.0
	last_a_reaction_count = 0
	question_escape_distance = 220.0
	_question_signature = ""
	player_seen = false
	a_seen = false
	near_pair = false
	goal_wait_seen = false
	_day_continue_sent = false
	notice = ""
	notice_until = 0.0
	result_reason = ""
	round_state = "running" if start_immediately else "intro"
	hud.set_suspicion_visible(true)
	hud.set_welcome_layout(not start_immediately)
	hud.overlay.visible = not start_immediately
	if not start_immediately:
		hud.overlay_title.text = "陪 A 去喝杯咖啡"
		hud.overlay_body.text = "一起走到东侧亮绿色的咖啡店。\n\n用 WASD 或方向键移动，其他动作直接点击。\n可以先走几步熟悉操作：练习不计时。"
		hud.overlay_button.text = "先练习移动"
		hud.overlay_secondary.text = "跳过引导，直接约会"
		if day_context != null:
			hud.overlay_title.text = "第一段 · 书店与咖啡店"
			hud.overlay_body.text = "A 想和你一起逛书店，再去东侧的绿色咖啡店。\n\n用 WASD 或方向键移动，其余动作直接点击。\n可以先走几步熟悉操作，练习不计时。"
	hud.overlay_secondary.show()
	hud.overlay_exit.show()
	hud.overlay_scroll.scroll_vertical = 0
	_update_ui()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if round_state == "practice":
		_move_player()
		_move_companion()
		practice_moved = practice_moved or player.position.distance_to(PLAYER_START) >= 45.0
		_update_ui()
		queue_redraw()
		return
	if round_state != "running":
		return
	elapsed += delta
	story.advance(elapsed)
	_move_player()
	_move_companion()
	if elapsed >= B_APPEAR_SECONDS:
		b_active = true
		observer.visible = true
		if story.b_phase != "face":
			patrol_index = _move_patrol(observer, B_ROUTE, patrol_index, B_SPEED)
		else:
			observer.velocity = Vector2.ZERO
		player_seen = _can_see(observer, player.position)
		a_seen = _can_see(observer, companion.position)
		near_pair = player.position.distance_to(companion.position) <= PAIR_DISTANCE
		suspicion.advance(delta, player_seen, a_seen, near_pair, holding)
		story.record_sighting(player_seen, a_seen, near_pair, holding, elapsed)
		if suspicion.value >= 100.0 and story.b_phase == "none":
			_begin_question()
	if story.b_phase == "face":
		var gap := player.position.distance_to(observer.position)
		if gap > question_escape_distance or (gap > 120.0 and not _line_clear(player.position, observer.position)):
			story.leave_question(elapsed)
	if phone.mode != "closed":
		phone_open_seconds += delta
		if phone_open_seconds >= 2.0:
			story.note_phone_busy(elapsed)
	var can_invite: bool = phone.mode == "closed" and story.b_phase != "face" and not hud.menu_panel.visible
	window_date.advance(delta, elapsed, player.position, companion.position, _line_clear(player.position, companion.position), can_invite)
	_sync_date_lines()
	story.set_date_context(window_date.summary())
	if elapsed >= ROUND_SECONDS:
		_finish("timeout", "约定时间已到，两人没有一起抵达咖啡店。")
	elif DESTINATION.has_point(player.position):
		if DESTINATION.has_point(companion.position):
			_finish("success", "主角与 A 都已进入咖啡店，完成本次约会片段。")
		else:
			goal_wait_seen = true
	_update_ui()
	queue_redraw()


func _sync_date_lines() -> void:
	for line in window_date.drain_lines():
		story._react_a(line, elapsed)


func _choose_a(index: int) -> void:
	if round_state != "running" or phone.mode != "closed" or story.b_phase == "face" or hud.menu_panel.visible:
		return
	if window_date.options().is_empty():
		return
	window_date.choose(index, elapsed)
	_sync_date_lines()
	story.set_date_context(window_date.summary())
	_update_ui()


func _begin_question() -> bool:
	if not story.begin_question(elapsed):
		return false
	question_escape_distance = maxf(220.0, player.position.distance_to(observer.position) + 60.0)
	b_dialog_collapsed = false
	_notify("B 在等你解释。点击一条说辞，或选择先离开。时间仍在流逝。")
	return true


func _choose_b(index: int, channel: String) -> void:
	if round_state != "running" or hud.menu_panel.visible:
		return
	var response: Dictionary = story.choose_b(index, channel, elapsed)
	if response.has("suspicion"):
		suspicion.value = float(response["suspicion"])
		suspicion.retained_floor = float(response.get("floor", suspicion.retained_floor))
		suspicion.reason = story.b_feedback
		suspicion._update_stage()
	_notify(story.b_feedback if story.b_phase != "await_message" else "先离开现场。B 会发消息追问，怀疑与证据仍保留。")
	_update_ui()


func _phone_reply(contact: String, index: int) -> void:
	if round_state != "running" or hud.menu_panel.visible:
		return
	if contact == "C":
		story.choose_c(index, elapsed)
	elif contact == "B":
		_choose_b(index, "phone")
	story.mark_read(contact)
	_update_ui()


func _finish(outcome: String, reason: String) -> void:
	round_state = outcome
	result_reason = reason
	window_date.finish(outcome == "success")
	_sync_date_lines()
	story.set_date_context(window_date.summary(), window_date.closing_line(outcome == "success"))
	story.finish(outcome == "success", elapsed)
	phone.set_mode("closed")
	hud.menu_panel.hide()
	hud.choice_panel.hide()
	hud.date_panel.hide()
	for actor in [player, companion, observer]:
		actor.velocity = Vector2.ZERO
	hud.overlay.visible = true
	var titles := {"success": "一起到店了", "timeout": "错过约定时间"}
	hud.overlay_title.text = titles[outcome]
	if day_context == null:
		hud.overlay_body.text = "%s  用时 %.1f / %.0f 秒\n\n%s\n\nB 当前疑心 %.0f / 100，保留底值 %.0f。" % [
			reason, elapsed, ROUND_SECONDS, story.summary(elapsed), suspicion.value, suspicion.retained_floor]
		hud.overlay_button.text = "再来一次"
		hud.overlay_secondary.text = "重新上手练习"
		hud.overlay_secondary.show()
	else:
		_record_day_a(outcome == "success")
		var meeting := "你已和 C 约好，下一段可以直接去会合。" if day_context.c_confirmed_early() else "C 的会合地点还需确认。下一段可以联系她补确认。"
		hud.overlay_body.text = "%s\n\n%s\nA：%s\n\n%s" % [reason, window_date.summary(), story.a_reactions.back(), meeting]
		hud.overlay_button.text = "继续 · 与 C 会合"
		hud.overlay_secondary.hide()
	hud.overlay_scroll.scroll_vertical = 0


func _record_day_a(arrived: bool) -> void:
	var sighting := 0
	if story.seen_handholding:
		sighting = 3
	elif story.seen_nearby:
		sighting = 2
	elif story.seen_player:
		sighting = 1
	day_context.a = {
		"arrived": arrived,
		"window_state": window_date.state,
		"window_choice": window_date.response,
		"window_summary": window_date.summary(),
		"a_sighting": sighting,
		"b_floor": suspicion.retained_floor,
		"b_reply": story.b_reply,
		"b_phase": story.b_phase,
		"b_result": story.b_result,
		"c_reply": story.c_reply,
		"c_late": story.c_late,
		"elapsed": elapsed,
	}
	if window_date.state == "completed":
		day_context.bookmark = "pending"
	day_context.import_phone(story.phone_data(elapsed))


func _update_ui() -> void:
	var active: bool = _is_world_active()
	var menu_open: bool = hud.menu_panel.visible
	var data: Dictionary = story.phone_data(elapsed)
	if story.a_reactions.size() > last_a_reaction_count and round_state == "running":
		_notify("A：" + story.a_reactions.back())
	last_a_reaction_count = story.a_reactions.size()
	if phone.mode != "closed":
		story.mark_read(phone.selected_contact)
		data = story.phone_data(elapsed)
	phone.refresh(data)
	var unread := int(data.unread.A) + int(data.unread.B) + int(data.unread.C)
	hud.phone_button.text = "手机" + (" · %d 条未读" % unread if unread > 0 else "")
	hud.phone_button.disabled = not active or menu_open

	var gap := player.position.distance_to(companion.position)
	var can_hold := gap <= 62.0 and _line_clear(player.position, companion.position)
	hud.hand_button.text = "松手" if holding else ("牵手" if can_hold else "等 A 走近再牵手")
	hud.hand_button.disabled = not active or menu_open or (not holding and not can_hold)
	hud.hurry_button.disabled = not active or menu_open or holding
	hud.hurry_button.set_pressed_no_signal(hurry_toggled and not holding)
	hud.hurry_button.text = "快走中" if hurry_toggled and not holding else "快走"
	hud.hurry_button.tooltip_text = "松手后可选择快走"

	var date_options: Array = window_date.options()
	hud.primary_action_button.visible = not date_options.is_empty() or window_date.state == "watching"
	hud.primary_action_button.text = "A · 交谈后回应" if story.b_phase == "face" else ("回应 A" if not date_options.is_empty() else "A · 一起看橱窗")
	hud.primary_action_button.disabled = round_state != "running" or menu_open or story.b_phase == "face" or date_options.is_empty()

	var can_talk := b_active and player.position.distance_to(observer.position) <= 105.0 and _line_clear(player.position, observer.position)
	hud.secondary_action_button.visible = true
	hud.secondary_action_button.text = "和 B 说话"
	if story.b_phase == "face":
		hud.secondary_action_button.text = "继续和 B 交谈"
	elif story.b_phase in ["phone", "await_message"]:
		hud.secondary_action_button.text = "查看 B 的追问"
	elif story.b_phase == "resolved":
		hud.secondary_action_button.text = "B · 查看聊天"
	hud.secondary_action_button.disabled = round_state != "running" or menu_open or (story.b_phase == "none" and not can_talk)
	hud.secondary_action_button.tooltip_text = "靠近 B 且没有墙体遮挡时，可以主动说话"

	if story.b_phase == "face" and story.b_feedback != _question_signature:
		_question_signature = story.b_feedback
		hud.configure_choice_panel("B · 当面交涉", story.b_feedback,
			["她只是我碰巧遇到的同学。", "我在工作，今天约好陪这位客户去咖啡店。", "先离开，之后通过手机解释。"],
			"交涉时仍可移动，时间继续。", UIKit.ACCENT_AMBER)
	hud.choice_panel.visible = round_state == "running" and story.b_phase == "face" and phone.mode == "closed" and not menu_open and not b_dialog_collapsed
	for button in hud.choice_buttons:
		button.disabled = not hud.choice_panel.visible

	hud.date_panel.visible = round_state == "running" and phone.mode == "closed" and story.b_phase != "face" and not menu_open and not a_dialog_collapsed and not date_options.is_empty()
	hud.date_prompt.text = window_date.prompt_text()
	for i in hud.date_buttons.size():
		hud.date_buttons[i].text = str(date_options[i]) if i < date_options.size() else ""
		hud.date_buttons[i].disabled = not hud.date_panel.visible
	hud.status_label.text = "" if window_date.state == "unseen" else "A · " + window_date.status_text()

	if round_state == "practice":
		hud.timer_label.text = "练习 · 未计时"
	elif round_state == "intro":
		hud.timer_label.text = "尚未开始"
	else:
		hud.timer_label.text = "剩余 %02d 秒" % ceili(maxf(0.0, ROUND_SECONDS - elapsed))
	hud.objective_label.text = "先熟悉移动，准备好后点击「开始约会」" if round_state == "practice" else "陪 A 一起到东侧绿色咖啡店"
	if DESTINATION.has_point(player.position) and not DESTINATION.has_point(companion.position) and round_state == "running":
		hud.objective_label.text = "你已到咖啡店，等 A 也走进绿色区域"
	hud.pair_label.text = "你和 A · " + ("牵手中" if holding else "已松手，仍在同行")
	hud.stage_label.text = "B · %s  %.0f / 100" % [suspicion.stage if b_active else "尚未遇见", suspicion.value]
	hud.bar.value = suspicion.value
	var risk_text: String = story.b_feedback if story.b_phase in ["await_message", "phone", "resolved"] else (suspicion.reason if b_active else "")
	hud.reason_label.text = _status_or_notice(risk_text)
	hud.sub_status_label.text = _c_status_text()

	notification_contact = ""
	var notification_visible := false
	if round_state == "practice":
		hud.notification_button.text = "开始约会"
		notification_visible = true
	elif round_state == "running":
		if story.c_sent and story.c_reply == -1 and (story.b_phase != "phone" or (not story.c_late and story.c_deadline - elapsed <= 5.0)):
			notification_contact = "C"
			hud.notification_button.text = "C 的消息 · 查看并补回" if story.c_late else "C 等你回复 · 剩余 %d 秒 · 点击查看" % ceili(maxf(0.0, story.c_deadline - elapsed))
		elif story.b_phase == "phone" or int(data.unread.B) > 0:
			notification_contact = "B"
			hud.notification_button.text = "B 发来消息 · 点击查看"
		elif int(data.unread.C) > 0:
			notification_contact = "C"
			hud.notification_button.text = "C 发来消息 · 点击查看"
		notification_visible = not notification_contact.is_empty()
	# Keep visibility stable between mouse-down and mouse-up so GUI focus survives.
	hud.notification_button.visible = notification_visible
	hud.notification_button.disabled = menu_open

	var hint: Dictionary = guide.update({
		"phase": round_state, "practice_moved": practice_moved,
		"phone_mode": phone.mode, "selected_contact": phone.selected_contact,
		"c_sent": story.c_sent, "c_reply": story.c_reply, "c_late": story.c_late, "c_remaining": maxf(0.0, story.c_deadline - elapsed),
		"b_phase": story.b_phase, "suspicion": suspicion.value, "player_seen": player_seen, "a_seen": a_seen,
		"holding": holding, "near_pair": near_pair, "retained_floor": suspicion.retained_floor,
		"window_state": window_date.state, "window_response": window_date.response,
		"window_progress": window_date.progress, "window_together": window_date._together,
		"a_panel_visible": hud.date_panel.visible, "b_panel_visible": hud.choice_panel.visible,
	})
	hud.guide_panel.visible = active and not menu_open and not str(hint.text).is_empty()
	hud.guide_label.text = str(hint.text)
	hud.guide_dismiss_button.text = "直接开始" if round_state == "practice" else "关闭引导"
	hud.overlay_button.disabled = menu_open
	hud.overlay_secondary.disabled = menu_open
	hud.overlay_exit.disabled = menu_open


func _c_status_text() -> String:
	if not story.c_sent:
		return ""
	if story.c_reply != -1:
		if day_context != null:
			return "C · 已确认会合" if day_context.c_confirmed_early() else "C · 尚未确认会合"
		return "C · " + ("逾期补回" if story.c_late else "已准时回复")
	return "C · " + ("已过回复时限" if story.c_late else "回复剩余 %d 秒" % ceili(maxf(0.0, story.c_deadline - elapsed)))


func _draw_stage() -> void:
	draw_rect(DESTINATION, Color("234f4c"))
	draw_rect(DESTINATION, Color("83d3b1"), false, 2.0)
	_map_text(Vector2(1097, 362), "约会目的地", 17, Color("b4ead3"))
	_map_text(Vector2(1109, 389), "咖啡店", 21, Color("ddf8eb"))
	_map_text(Vector2(1098, 436), "等 A 一起到", 16, Color("b4ead3"))
	var window_tint := Color("a9c9e1") if window_date.state != "completed" else Color("83d3b1")
	draw_rect(WindowDate.WATCH_ZONE, Color(window_tint, 0.055))
	draw_rect(WindowDate.WATCH_ZONE, Color(window_tint, 0.35), false, 1.0)
	draw_line(Vector2(430, 338), Vector2(430, 454), window_tint, 5.0)
	draw_rect(Rect2(446, 351, 14, 55), Color("648ac4"))
	draw_rect(Rect2(468, 351, 14, 55), Color("e1bc71"))
	_map_text(Vector2(296, 317), "书店橱窗", 17, window_tint)
	_map_text(Vector2(75, 340), "起点", 16, Color("8da5bd"))
	_map_text(Vector2(470, 613), "南侧绕行通道 · 利用书店遮挡", 16, Color("8da5bd"))
	if b_active and is_instance_valid(observer):
		var status_color := Color("f18c81") if suspicion.retained_floor > 0.0 else UIKit.ACCENT_AMBER
		_map_text(observer.position + Vector2(-38, -25), suspicion.stage, 17, status_color)


func _debug_observers() -> Array:
	if not b_active:
		return []
	return [{
		"actor": observer,
		"route": B_ROUTE,
		"radius": SIGHT_RADIUS,
		"targets": [[player.position, player_seen], [companion.position, a_seen]],
	}]


func snapshot() -> Dictionary:
	return {
		"state": round_state, "elapsed": elapsed,
		"player": [player.position.x, player.position.y],
		"a": [companion.position.x, companion.position.y],
		"b": [observer.position.x, observer.position.y],
		"holding": holding, "b_active": b_active,
		"suspicion": suspicion.value, "floor": suspicion.retained_floor, "stage": suspicion.stage,
		"reason": suspicion.reason, "player_seen": player_seen, "a_seen": a_seen,
		"goal_wait_seen": goal_wait_seen, "b_phase": story.b_phase,
		"seen_handholding": story.seen_handholding, "seen_nearby": story.seen_nearby,
		"c_sent": story.c_sent, "c_reply": story.c_reply, "c_late": story.c_late,
		"phone_mode": phone.mode, "summary": story.summary(elapsed),
		"window_state": window_date.state, "window_choice": window_date.response,
		"window_progress": window_date.progress, "window_invitations": window_date.invitation_count,
	}
