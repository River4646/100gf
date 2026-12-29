extends Node
## Default entry point. Orchestrates schedule selection, A/C/B segments, and the final receipt.

const Mall = preload("res://scenes/main.tscn")
const Prologue = preload("res://scripts/prologue.gd")
const Record = preload("res://scripts/day_record.gd")
const COuting = preload("res://scripts/day_c.gd")
const BOuting = preload("res://scripts/day_b.gd")
const UIKit = preload("res://scripts/ui_kit.gd")

var day: RefCounted
var stage := "prologue"
var segment: Node2D
var selected_schedule := ""
var plan_panel: Panel
var receipt_panel: Panel
var schedule_buttons: Dictionary = {}
var depart_button: Button
var single_button: Button
var prologue_button: Button
var replay_button: Button
var receipt_body: Label
var followup_title: Label
var followup_message: Label
var followup_feedback: Label
var followup_buttons: Array[Button] = []
var followup: Dictionary = {}
var answered := false


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_build_plan(layer)
	_build_receipt(layer)
	_start_prologue()


func _build_plan(layer: CanvasLayer) -> void:
	plan_panel = _screen(layer)
	UIKit.make_card(plan_panel, Rect2(135, 86, 1010, 628))
	UIKit.make_label(plan_panel, Rect2(185, 117, 910, 50), "商场里的三份约会", 37, UIKit.TEXT_MAIN)
	for index in 3:
		var avatar := TextureRect.new()
		avatar.texture = load("res://assets/art/avatar_%s.png" % ["a", "c", "b"][index])
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.position = Vector2(185 + index * 320, 198)
		avatar.size = Vector2(64, 64)
		plan_panel.add_child(avatar)
		UIKit.make_label(plan_panel, Rect2(264 + index * 320, 204, 190, 48),
			["01    A  逛书店    →", "02    C  取饮料    →", "03    B  合照"][index], 20, UIKit.TEXT_MAIN)
	schedule_buttons.tight = UIKit.make_button(plan_panel, Rect2(185, 294, 441, 226),
		"紧接 · 早点和 C 会合\n\n时间充裕，适合绕路\n走近路容易碰见 B", _select_schedule.bind("tight"), 21)
	schedule_buttons.staggered = UIKit.make_button(plan_panel, Rect2(654, 294, 441, 226),
		"错峰 · 稍晚和 C 会合\n\n近路更清静\nC 赶时间，记得尽早确认", _select_schedule.bind("staggered"), 21)
	for button in schedule_buttons.values():
		button.toggle_mode = true
	depart_button = UIKit.make_button(plan_panel, Rect2(185, 551, 910, 55), "选择今天的安排", _start_day, 22)
	single_button = UIKit.make_button(plan_panel, Rect2(185, 634, 280, 43), "原单场景 · 陪 A 去咖啡店", _start_single, 18)
	prologue_button = UIKit.make_button(plan_panel, Rect2(485, 634, 280, 43), "重温第47天 · 高潮序章", _start_prologue, 18)
	UIKit.make_button(plan_panel, Rect2(973, 634, 122, 43), "退出…", _confirm_exit, 18)


func _build_receipt(layer: CanvasLayer) -> void:
	receipt_panel = _screen(layer)
	UIKit.make_card(receipt_panel, Rect2(45, 61, 1190, 681))
	UIKit.make_label(receipt_panel, Rect2(82, 83, 1116, 56), "今日回顾   /   三份约会", 34, UIKit.TEXT_MAIN)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(82, 153)
	scroll.size = Vector2(692, 472)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	receipt_panel.add_child(scroll)
	receipt_body = UIKit.make_label(scroll, Rect2(0, 0, 665, 0), "", 20, UIKit.TEXT_SUB)
	receipt_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.make_card(receipt_panel, Rect2(805, 155, 393, 465))
	followup_title = UIKit.make_label(receipt_panel, Rect2(827, 174, 349, 43), "", 25, UIKit.ACCENT_MINT)
	followup_message = UIKit.make_label(receipt_panel, Rect2(827, 230, 349, 120), "", 19, UIKit.TEXT_MAIN)
	for index in 2:
		followup_buttons.append(UIKit.make_button(receipt_panel, Rect2(827, 355 + index * 53, 349, 44), "", _respond.bind(index), 18))
	followup_feedback = UIKit.make_label(receipt_panel, Rect2(827, 473, 349, 116), "", 19, UIKit.ACCENT_MINT)
	replay_button = UIKit.make_button(receipt_panel, Rect2(82, 654, 347, 49), "再玩一天 · 重新排班", _show_plan, 21)
	UIKit.make_button(receipt_panel, Rect2(449, 654, 300, 49), "回到原单场景", _start_single, 18)
	UIKit.make_button(receipt_panel, Rect2(1068, 654, 130, 49), "退出…", _confirm_exit, 18)


func _select_schedule(schedule: String) -> void:
	selected_schedule = schedule
	for key in schedule_buttons:
		schedule_buttons[key].set_pressed_no_signal(key == schedule)
	depart_button.disabled = schedule.is_empty()
	depart_button.text = "选择今天的安排" if schedule.is_empty() else ("按紧接排班出发" if schedule == "tight" else "按错峰排班出发")


func _start_day() -> void:
	if stage != "plan" or selected_schedule.is_empty():
		return
	day = Record.new()
	day.schedule = selected_schedule
	var scene := Mall.instantiate()
	scene.day_context = day
	scene.day_a_completed.connect(_next_from_a.call_deferred)
	scene.day_restart_requested.connect(_show_plan.call_deferred)
	_mount(scene, "a")


func _start_prologue() -> void:
	day = null
	var scene: Node2D = Prologue.new()
	scene.prologue_to_day_requested.connect(_show_plan.call_deferred)
	scene.day_restart_requested.connect(_start_prologue.call_deferred)
	_mount(scene, "prologue")


func _start_single() -> void:
	day = null
	var scene := Mall.instantiate()
	scene.day_menu_available = true
	scene.day_restart_requested.connect(_show_plan.call_deferred)
	_mount(scene, "single")


func _next_from_a() -> void:
	if stage != "a":
		return
	day.begin_next_segment(float(day.a.elapsed))
	_mount_day_segment(COuting, "c", _next_from_c)


func _next_from_c() -> void:
	if stage != "c":
		return
	day.begin_next_segment(float(day.c.elapsed))
	_mount_day_segment(BOuting, "b", _show_receipt)


func _mount_day_segment(segment_script: Script, phase: String, on_complete: Callable) -> void:
	var scene: Node2D = segment_script.new()
	scene.day = day
	scene.outing_completed.connect(on_complete.call_deferred)
	scene.day_restart_requested.connect(_show_plan.call_deferred)
	_mount(scene, phase)


func _mount(scene: Node2D, phase: String) -> void:
	_clear_segment()
	plan_panel.hide()
	receipt_panel.hide()
	stage = phase
	segment = scene
	add_child(segment)


func _clear_segment() -> void:
	if is_instance_valid(segment):
		remove_child(segment)
		segment.queue_free()
		segment = null


func _show_plan() -> void:
	_clear_segment()
	day = null
	followup = {}
	answered = false
	stage = "plan"
	receipt_panel.hide()
	plan_panel.show()
	_select_schedule("")


func _show_receipt() -> void:
	if stage != "b":
		return
	day.begin_next_segment(float(day.b.elapsed))
	_clear_segment()
	stage = "receipt"
	receipt_body.text = day.receipt()
	followup = day.followup()
	answered = false
	followup_title.text = "%s · 离场后的消息" % followup.contact
	followup_message.text = followup.message
	followup_feedback.text = ""
	for index in followup_buttons.size():
		followup_buttons[index].text = followup.replies[index]
		followup_buttons[index].disabled = false
	day.post(followup.contact, followup.message)
	receipt_panel.show()


func _respond(index: int) -> void:
	if answered or stage != "receipt":
		return
	answered = true
	day.post(followup.contact, followup.replies[index], true)
	day.post(followup.contact, followup.feedback[index])
	followup_feedback.text = "%s：%s" % [followup.contact, followup.feedback[index]]
	for button in followup_buttons:
		button.disabled = true


func _confirm_exit() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "退出游戏？"
	dialog.dialog_text = "本日安排不会保存。"
	dialog.ok_button_text = "确认退出"
	dialog.cancel_button_text = "继续游戏"
	dialog.confirmed.connect(get_tree().quit)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _screen(parent: Node) -> Panel:
	var screen := UIKit.make_panel(parent, Rect2(), UIKit.BG_DARK, UIKit.BG_DARK, 11, 2)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.theme = UIKit.button_theme(UIKit.make_font(), 18, 11)
	return screen
