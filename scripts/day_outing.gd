extends "res://scripts/outing_base.gd"
## Base controller for post-A day segments (C and B), cleanly separated from Segment A rules.

signal outing_completed

var day: RefCounted
var round_limit := 60.0
var companion_label := ""
var guidance := ""
var preferred_contact := ""
var choice_id := ""
var can_link := true

var _ready_for_outing := false
var _show_guidance := true
var _continue_sent := false
var _action: Array = []
var _extra_action: Array = []
var _choice_count := 0


func _on_stage_ready() -> void:
	round_state = "running"
	_ready_for_outing = true
	holding = false
	hud.stage_label.text = ""
	hud.reason_label.text = ""
	hud.set_suspicion_visible(false)
	hud.set_welcome_layout(false)
	hud.overlay.hide()
	_setup_outing()
	_update_ui()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if round_state != "running":
		return
	elapsed += delta
	_move_player()
	_step_outing(delta)
	if round_state == "running" and elapsed >= round_limit:
		_outing_timeout()
	_update_ui()
	queue_redraw()


func _can_enter_primary() -> bool:
	return round_state == "success"


func _default_phone_contact() -> String:
	return notification_contact if not notification_contact.is_empty() else companion_label


func _on_contact_selected(contact: String) -> void:
	if phone.mode != "closed":
		day.mark_read(contact)


func _on_choice_selected(index: int) -> void:
	if not hud.choice_panel.visible or index < 0 or index >= _choice_count:
		return
	var id := choice_id
	close_choices()
	_outing_choice(id, index)
	_update_ui()


func _on_phone_reply(contact: String, index: int) -> void:
	if round_state == "running" and not hud.menu_panel.visible:
		_outing_reply(contact, index)
		day.mark_read(contact)
		_update_ui()


func _handle_action(action: String) -> void:
	match action:
		"primary":
			if round_state == "success" and not _continue_sent:
				_continue_sent = true
				outing_completed.emit()
		"review_guide":
			_show_guidance = true
			hud.menu_panel.hide()
		"skip_guidance":
			_show_guidance = false
		"notification":
			open_outing_phone(notification_contact)
		"primary_action", "secondary_action":
			var entry: Array = _action if action == "primary_action" else _extra_action
			if round_state == "running" and not hud.menu_panel.visible and not entry.is_empty() and entry[2]:
				phone.set_mode("closed")
				_outing_action(entry[1])


func _handle_restart_or_schedule(_mode: String) -> void:
	day_restart_requested.emit()


func _configure_menu(mode: String) -> void:
	var buttons: Dictionary = hud.menu_buttons
	var showing_help := mode == "help"
	for key in ["review_guide", "restart", "exit"]:
		buttons[key].visible = showing_help
	buttons.practice.hide()
	if buttons.has("schedule"):
		buttons.schedule.hide()
	buttons.confirm.visible = not showing_help
	buttons.back.text = "返回游戏" if showing_help else "取消，继续游戏"
	buttons.restart.text = "返回排班…"
	if showing_help:
		hud.menu_title.text = "帮助与菜单"
		hud.menu_body.text = "用 WASD / 方向键移动，其余动作直接点击。\n手机和交谈时，约会仍会继续。\n\n可选：E 牵手，Tab 手机，Shift 快走。\nEsc 只收起或返回。"
	elif mode == "confirm_exit":
		hud.menu_title.text = "退出游戏？"
		hud.menu_body.text = "本次约会不会保存。\n点击确认后退出；Esc 或取消可继续。"
		buttons.confirm.text = "确认退出"
	else:
		hud.menu_title.text = "返回排班？"
		hud.menu_body.text = "今天已经发生的约会与选择会清除。"
		buttons.confirm.text = "确认返回排班"


func open_outing_phone(contact: String) -> void:
	if round_state != "running" or contact.is_empty():
		return
	_open_phone(contact)


func set_action(label: String, id: String, enabled: bool = true) -> void:
	_action = [label, id, enabled]


func set_extra_action(label: String, id: String, enabled: bool = true) -> void:
	_extra_action = [label, id, enabled]


func show_choices(id: String, title: String, prompt: String, options: Array, accent: Color = Color("efbc79")) -> void:
	choice_id = id
	_choice_count = mini(options.size(), hud.choice_buttons.size())
	b_dialog_collapsed = false
	hud.configure_choice_panel(title, prompt, options, "选择后仍可移动，时间继续。", accent)


func close_choices() -> void:
	choice_id = ""
	_choice_count = 0
	b_dialog_collapsed = false


func finish_outing(title: String, body: String) -> void:
	if round_state != "running":
		return
	round_state = "success"
	phone.set_mode("closed")
	hud.menu_panel.hide()
	close_choices()
	for actor in [player, companion, observer]:
		actor.velocity = Vector2.ZERO
	hud.overlay_title.text = title
	hud.overlay_body.text = body
	hud.overlay_scroll.scroll_vertical = 0
	hud.overlay_button.text = "继续今天的安排"
	hud.overlay_secondary.hide()
	hud.overlay_exit.hide()
	hud.overlay.show()


func _update_ui() -> void:
	if not _ready_for_outing:
		return
	var active: bool = round_state == "running"
	var menu_open: bool = hud.menu_panel.visible
	var available: bool = active and not menu_open
	guidance = ""
	preferred_contact = ""
	_action = []
	_extra_action = []
	if active:
		_refresh_outing()
	hud.title_label.text = "第二段 · 和 C 取饮料" if companion_label == "C" else "第三段 · 和 B 合照"
	hud.timer_label.text = "剩余 %02d 秒" % ceili(maxf(0.0, round_limit - elapsed))
	var gap := player.position.distance_to(companion.position)
	var can_hold := can_link and companion.visible and gap <= 62.0 and _line_clear(player.position, companion.position)
	hud.pair_label.text = ("你和 %s · 牵手中" % companion_label) if holding else (("你和 %s · 同行中" % companion_label) if can_link and companion.visible else "")
	hud.hand_button.text = "松手" if holding else "牵手"
	hud.hand_button.disabled = not available or (not holding and not can_hold)
	hud.hurry_button.text = "快走中" if hurry_toggled and not holding else "快走"
	hud.hurry_button.disabled = not available or holding
	hud.hurry_button.set_pressed_no_signal(hurry_toggled and not holding)
	_set_action_button(hud.primary_action_button, _action, available)
	_set_action_button(hud.secondary_action_button, _extra_action, available)
	hud.phone_button.disabled = not available
	hud.phone_button.text = "手机 · 有未读" if day.total_unread() > 0 else "手机"
	var options: Dictionary = _outing_phone_options() if active else {}
	var status: Dictionary = _outing_phone_status() if active else {}
	phone.refresh(day.phone_data(options, status))
	notification_contact = ""
	for contact in [preferred_contact, "C", "B", "A"]:
		var actionable: bool = contact == preferred_contact or not options.get(contact, []).is_empty()
		if actionable and int(day.unread.get(contact, 0)) > 0:
			notification_contact = contact
			break
	hud.notification_button.text = "%s 发来消息 · 点击查看" % notification_contact
	hud.notification_button.visible = available and not notification_contact.is_empty()
	hud.notification_button.disabled = not available
	hud.choice_panel.visible = available and not choice_id.is_empty() and not b_dialog_collapsed and phone.mode == "closed"
	for index in hud.choice_buttons.size():
		hud.choice_buttons[index].disabled = not hud.choice_panel.visible
	hud.guide_panel.visible = available and _show_guidance and not guidance.is_empty()
	hud.guide_label.text = guidance
	hud.overlay_button.disabled = menu_open or _continue_sent


func _set_action_button(button: Button, entry: Array, available: bool) -> void:
	button.visible = not entry.is_empty()
	button.disabled = not available or entry.is_empty() or not entry[2]
	if not entry.is_empty():
		button.text = entry[0]


func _draw_stage() -> void:
	if _ready_for_outing:
		_draw_outing()


func _setup_outing() -> void: pass
func _step_outing(_delta: float) -> void: pass
func _refresh_outing() -> void: pass
func _draw_outing() -> void: pass
func _outing_action(_id: String) -> void: pass
func _outing_choice(_id: String, _index: int) -> void: pass
func _outing_reply(_contact: String, _index: int) -> void: pass
func _outing_phone_options() -> Dictionary: return {}
func _outing_phone_status() -> Dictionary: return {}
func _outing_timeout() -> void: pass
