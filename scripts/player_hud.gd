extends Control
## HUD layout, action slots, self-sizing portrait choice panels, and danger vignette.

signal action_requested(action: String)
signal date_choice(index: int)
signal choice_selected(index: int)

const UIKit = preload("res://scripts/ui_kit.gd")
const CHOICE_BOTTOM_Y := 658.0

var title_label: Label
var timer_label: Label
var objective_label: Label
var sub_status_label: Label
var status_label: Label
var notification_button: Button
var pair_label: Label
var stage_label: Label
var bar: ProgressBar
var reason_label: Label
var guide_panel: Panel
var guide_label: Label
var guide_dismiss_button: Button
var hand_button: Button
var hurry_button: Button
var primary_action_button: Button
var secondary_action_button: Button
var phone_button: Button
var sound_button: Button
var help_button: Button

var date_panel: Panel
var date_title: Label
var date_prompt: Label
var date_buttons: Array[Button] = []
var date_note: Label

var choice_panel: Panel
var choice_title: Label
var choice_body: Label
var choice_buttons: Array[Button] = []
var choice_note: Label
var choice_portrait_frame: Panel
var choice_portrait: TextureRect

var overlay: Panel
var overlay_splash: TextureRect
var overlay_title: Label
var overlay_body: Label
var overlay_scroll: ScrollContainer
var overlay_button: Button
var overlay_secondary: Button
var overlay_exit: Button
var menu_panel: Panel
var menu_title: Label
var menu_body: Label
var menu_buttons: Dictionary = {}

var _danger_alpha := 0.0
var _built := false
var _font: Font
var _hud_theme: Theme


var choice_collapse: Button
var inventory: Button
var details: Label
var shade: ColorRect


func setup(font: Font) -> void:
	_font = font if font != null else ThemeDB.fallback_font
	if _built:
		_hud_theme.default_font = _font
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_theme = UIKit.button_theme(_font, 16, 6)
	theme = _hud_theme

	title_label = UIKit.make_label(self, Rect2(40, 18, 850, 35), "同行与偶遇", 27, UIKit.TEXT_MAIN)
	timer_label = UIKit.make_label(self, Rect2(535, 18, 210, 38), "", 28, Color("9cdbce"))
	objective_label = UIKit.make_label(self, Rect2(40, 62, 790, 38), "", 17, Color("bac9df"))
	sub_status_label = UIKit.make_label(self, Rect2(855, 112, 385, 25), "", 16, UIKit.ACCENT_AMBER)
	status_label = UIKit.make_label(self, Rect2(40, 108, 790, 25), "", 15, UIKit.TEXT_MUTED)
	notification_button = _action_button(self, Rect2(850, 74, 390, 42), "查看新消息", "notification")
	notification_button.add_theme_stylebox_override("normal", UIKit.style(Color("315047"), Color("9cdbce"), 7, 2))
	notification_button.add_theme_stylebox_override("hover", UIKit.style(Color("3f6559"), Color("c8f7dd"), 7, 2))
	notification_button.add_theme_color_override("font_color", Color("ddf8eb"))
	notification_button.hide()

	pair_label = UIKit.make_label(self, Rect2(40, 24, 710, 25), "", 16, UIKit.ACCENT_PINK)
	stage_label = UIKit.make_label(self, Rect2(780, 670, 220, 27), "", 18, UIKit.ACCENT_AMBER)
	bar = ProgressBar.new()
	bar.position = Vector2(1010, 670)
	bar.size = Vector2(230, 27)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UIKit.style(Color("26364d"), UIKit.BORDER_SUBTLE, 4, 0))
	bar.add_theme_stylebox_override("fill", UIKit.style(Color("c99b50"), UIKit.ACCENT_AMBER, 4, 0))
	add_child(bar)
	reason_label = UIKit.make_label(self, Rect2(780, 706, 460, 50), "", 15, Color("d2dbe9"))

	guide_panel = UIKit.make_panel(self, Rect2(40, 680, 710, 56), Color("1c3635"), Color("7cb8a2"), 7)
	guide_label = UIKit.make_label(guide_panel, Rect2(12, 3, 550, 50), "", 15, Color("d2f1e1"))
	guide_dismiss_button = _action_button(guide_panel, Rect2(575, 10, 122, 32), "关闭引导", "skip_guidance")
	guide_dismiss_button.add_theme_font_size_override("font_size", 14)
	guide_panel.hide()

	hand_button = _action_button(self, Rect2(977, 748, 125, 40), "松手", "hand")
	hurry_button = _action_button(self, Rect2(1112, 748, 128, 40), "快走", "hurry")
	hurry_button.toggle_mode = true
	primary_action_button = _action_button(self, Rect2(368, 750, 218, 38), "回应 A", "primary_action")
	secondary_action_button = _action_button(self, Rect2(600, 750, 218, 38), "和 B 说话", "secondary_action")
	phone_button = _action_button(self, Rect2(968, 19, 160, 38), "手机", "phone")
	sound_button = _action_button(self, Rect2(890, 762, 135, 32), "音效 · 开", "toggle_sound")
	help_button = _action_button(self, Rect2(1140, 19, 100, 38), "菜单", "menu")

	title_label.hide()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_status_label.hide()
	inventory = UIKit.make_button(self, Rect2(40, 744, 144, 42), "背包", _toggle_details)
	inventory.hide()
	details = UIKit.make_label(self, Rect2(40, 670, 710, 66), "", 16, UIKit.TEXT_MAIN)
	details.hide()
	shade = ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.10, 0.52)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	shade.hide()
	_build_date_panel()
	_build_choice_panel()
	_build_overlay()
	_build_menu()
	sound_button.reparent(menu_panel, false)
	sound_button.position = Vector2(295, 14)


func _toggle_details() -> void:
	details.visible = not details.visible


func set_suspicion_visible(visible_bar: bool) -> void:
	bar.visible = visible_bar
	stage_label.size.x = 220.0 if visible_bar else 460.0


func set_danger_pulse(intensity: float) -> void:
	var clamped := clampf(intensity, 0.0, 1.0)
	if not is_equal_approx(_danger_alpha, clamped):
		_danger_alpha = clamped
		queue_redraw()


func _draw() -> void:
	if _danger_alpha <= 0.01:
		return
	var col := Color(0.95, 0.25, 0.28, _danger_alpha * 0.42)
	draw_rect(Rect2(0, 0, 1280, 800), col, false, 12.0)
	draw_rect(Rect2(40, 152, 1200, 500), Color(0.95, 0.28, 0.30, _danger_alpha * 0.32), false, 4.0)


func _build_date_panel() -> void:
	date_panel = UIKit.make_panel(self, Rect2(40, 482, 740, 176), Color("2c293a"), UIKit.ACCENT_PINK, 8, 2)
	date_title = UIKit.make_label(date_panel, Rect2(18, 8, 590, 28), "A · 书店橱窗", 20, UIKit.ACCENT_PINK)
	_action_button(date_panel, Rect2(634, 8, 88, 26), "收起", "collapse_date")
	date_prompt = UIKit.make_label(date_panel, Rect2(18, 40, 704, 36), "", 17, Color("eee1ee"))
	var defaults := ["愿意，一起看看。", "这次先去咖啡店吧。"]
	for index in defaults.size():
		date_buttons.append(UIKit.make_button(date_panel, Rect2(18, 80 + index * 36, 704, 32), defaults[index], _emit_date_choice.bind(index)))
	date_note = UIKit.make_label(date_panel, Rect2(18, 152, 704, 20), "选择后仍可移动，时间继续。", 13, Color("c4b9d4"))
	date_panel.hide()


func _build_choice_panel() -> void:
	choice_panel = UIKit.make_panel(self, Rect2(40, 432, 740, 226), Color("322b29"), Color("efbc79"), 8, 2)
	choice_portrait_frame = UIKit.make_panel(choice_panel, Rect2(16, 12, 230, 300), Color("192436"), Color("efbc79"), 8, 2)
	choice_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice_portrait = TextureRect.new()
	choice_portrait.position = Vector2(4, 4)
	choice_portrait.size = Vector2(222, 292)
	choice_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	choice_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	choice_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice_portrait_frame.add_child(choice_portrait)
	choice_portrait_frame.hide()

	choice_title = UIKit.make_label(choice_panel, Rect2(18, 8, 590, 28), "B · 当面交涉", 20, UIKit.ACCENT_AMBER)
	choice_collapse = _action_button(choice_panel, Rect2(634, 8, 88, 26), "收起", "collapse_choice")
	choice_body = UIKit.make_label(choice_panel, Rect2(18, 40, 704, 45), "", 16, Color("eee1d2"))
	var defaults := ["她只是我碰巧遇到的同学。", "我在工作，今天约好陪这位客户去咖啡店。", "先离开，之后通过手机解释。"]
	for index in defaults.size():
		choice_buttons.append(UIKit.make_button(choice_panel, Rect2(18, 88 + index * 37, 704, 32), defaults[index], _emit_choice.bind(index)))
	choice_note = UIKit.make_label(choice_panel, Rect2(18, 202, 704, 22), "选择后仍可移动，时间继续。", 13, Color("cfbfae"))
	choice_panel.hide()


func configure_choice_panel(
	title: String,
	prompt: String,
	options: Array,
	note: String = "选择后仍可移动，时间继续。",
	accent: Color = Color("efbc79"),
	portrait: Texture2D = null
) -> void:
	var count := mini(options.size(), choice_buttons.size())
	var has_portrait := portrait != null
	choice_portrait_frame.visible = has_portrait
	if has_portrait:
		choice_portrait.texture = portrait
		choice_portrait_frame.add_theme_stylebox_override("panel", UIKit.style(Color("192436"), accent, 8, 2))
	var left_x := 264.0 if has_portrait else 18.0
	var content_w := 700.0 if has_portrait else 704.0

	choice_title.position.x = left_x
	choice_collapse.visible = not has_portrait
	choice_title.text = title
	choice_title.add_theme_color_override("font_color", accent)
	choice_panel.add_theme_stylebox_override("panel", UIKit.style(Color("222736"), accent, 10, 2))
	choice_body.text = prompt
	choice_body.position = Vector2(left_x, 40.0)
	var body_size := _font.get_multiline_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, content_w, 16)
	var body_h := clampf(ceilf(body_size.y) + 6.0, 28.0, 130.0)
	choice_body.size = Vector2(content_w, body_h)
	var button_y := 40.0 + body_h + 8.0
	for index in choice_buttons.size():
		var button := choice_buttons[index]
		var active := index < count
		button.visible = active
		if active:
			var label := str(options[index])
			button.tooltip_text = label if has_portrait else ""
			button.text = label.get_slice("：", 0) if has_portrait and label.begins_with("★") else label
			button.position = Vector2(left_x, button_y + (30.0 + index * 54.0 if has_portrait else index * 37.0))
			button.size = Vector2(content_w, 44.0 if has_portrait else 32.0)
			var is_danger := "[高危" in label or "[已穿帮" in label
			var is_star := label.begins_with("★")
			button.add_theme_color_override("font_color", Color("ff9e92") if is_danger else (UIKit.ACCENT_AMBER if is_star else UIKit.TEXT_MAIN))
	var note_y := maxf(button_y + maxf(1, count) * 37.0 + 2.0, 300.0 if has_portrait else 0.0)
	choice_note.text = "" if has_portrait else note
	choice_note.position = Vector2(left_x, note_y)
	choice_note.size.x = content_w
	var total_h := note_y + 24.0
	choice_panel.size = Vector2(984.0 if has_portrait else 740.0, total_h)
	choice_panel.position = Vector2(148, 724 - total_h) if has_portrait else Vector2(40.0, CHOICE_BOTTOM_Y - total_h)


func _build_overlay() -> void:
	overlay = UIKit.make_panel(self, Rect2(180, 140, 920, 530), UIKit.BG_PANEL, UIKit.BORDER_PANEL, 12, 2)
	overlay_splash = TextureRect.new()
	overlay_splash.position = Vector2(30, 18)
	overlay_splash.size = Vector2(860, 238)
	overlay_splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay_splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	overlay_splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_splash.hide()
	overlay.add_child(overlay_splash)

	overlay_title = UIKit.make_label(overlay, Rect2(30, 20, 860, 42), "", 27, UIKit.TEXT_MAIN)
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.position = Vector2(30, 76)
	overlay_scroll.size = Vector2(860, 350)
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.focus_mode = Control.FOCUS_NONE
	overlay.add_child(overlay_scroll)
	overlay_body = UIKit.make_label(overlay_scroll, Rect2(0, 0, 835, 0), "", 18, UIKit.TEXT_SUB)
	overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_button = _action_button(overlay, Rect2(30, 435, 420, 40), "开始", "primary")
	overlay_secondary = _action_button(overlay, Rect2(470, 435, 420, 40), "返回", "secondary")
	overlay_exit = _action_button(overlay, Rect2(760, 488, 130, 28), "退出游戏", "request_exit")
	overlay_exit.add_theme_font_size_override("font_size", 14)
	overlay.hide()


func set_welcome_layout(welcome: bool) -> void:
	overlay_splash.hide()
	overlay.position = Vector2(240, 220) if welcome else Vector2(180, 140)
	overlay.size = Vector2(800, 350) if welcome else Vector2(920, 530)
	overlay_title.position = Vector2(30, 20)
	overlay_title.size.x = 740 if welcome else 860
	overlay_scroll.position = Vector2(30, 76)
	overlay_scroll.size = Vector2(740, 145) if welcome else Vector2(860, 350)
	overlay_body.add_theme_font_size_override("font_size", 18 if welcome else 17)
	overlay_body.custom_minimum_size.x = 715 if welcome else 835
	overlay_button.position = Vector2(30, 245) if welcome else Vector2(30, 435)
	overlay_button.size = Vector2(350, 40) if welcome else Vector2(420, 40)
	overlay_secondary.position = Vector2(420, 245) if welcome else Vector2(470, 435)
	overlay_secondary.size = Vector2(350, 40) if welcome else Vector2(420, 40)
	overlay_exit.position = Vector2(640, 305) if welcome else Vector2(760, 488)


func set_splash_layout(tex: Texture2D) -> void:
	overlay.position = Vector2(180, 100)
	overlay.size = Vector2(920, 595)
	overlay_splash.texture = tex
	overlay_splash.visible = tex != null
	overlay_title.position = Vector2(30, 268)
	overlay_title.size = Vector2(860, 40)
	overlay_scroll.position = Vector2(30, 314)
	overlay_scroll.size = Vector2(860, 162)
	overlay_body.add_theme_font_size_override("font_size", 18)
	overlay_body.custom_minimum_size.x = 835
	overlay_button.position = Vector2(30, 492)
	overlay_button.size = Vector2(480, 46)
	overlay_secondary.position = Vector2(530, 492)
	overlay_secondary.size = Vector2(360, 46)
	overlay_exit.position = Vector2(760, 550)


func _build_menu() -> void:
	menu_panel = UIKit.make_panel(self, Rect2(790, 155, 450, 505), UIKit.BG_PANEL, UIKit.BORDER_PANEL, 10, 2)
	menu_title = UIKit.make_label(menu_panel, Rect2(20, 15, 410, 35), "帮助 · 菜单", 24, UIKit.TEXT_MAIN)
	menu_body = UIKit.make_label(menu_panel, Rect2(20, 58, 410, 150), "", 17, UIKit.TEXT_SUB)
	var choices := [
		["back", "返回游戏", "menu_back"],
		["review_guide", "重新显示情境提示", "review_guide"],
		["practice", "重新上手练习", "practice"],
		["restart", "重新开始约会…", "request_restart"],
		["exit", "退出游戏…", "request_exit"],
	]
	for index in choices.size():
		var choice: Array = choices[index]
		menu_buttons[choice[0]] = _action_button(menu_panel, Rect2(20, 225 + index * 42, 410, 38), choice[1], choice[2])
	menu_buttons.confirm = _action_button(menu_panel, Rect2(20, 267, 410, 38), "确认", "confirm_menu")
	menu_buttons.confirm.hide()
	menu_panel.hide()


func _action_button(parent: Node, rect: Rect2, text: String, action: String) -> Button:
	return UIKit.make_button(parent, rect, text, _emit_action.bind(action))


func _emit_action(action: String) -> void:
	action_requested.emit(action)


func _emit_date_choice(index: int) -> void:
	date_choice.emit(index)


func _emit_choice(index: int) -> void:
	choice_selected.emit(index)
