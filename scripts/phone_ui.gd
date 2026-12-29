extends Control
## Sleek smartphone chat UI view with avatars, bubble alignment, unread badges, and live timer status.

signal reply_requested(contact: String, index: int)
signal contact_selected(contact: String)
signal mode_changed(mode: String)

const UIKit = preload("res://scripts/ui_kit.gd")
const CONTACTS := ["A", "B", "C"]
const DEFAULT_CONTACT_NAMES := {"A": "约会", "B": "偶遇", "C": "消息"}
const CONTACT_ACCENTS := {
	"A": Color("efb0c5"),
	"B": Color("f1c56b"),
	"C": Color("99d4bb"),
}
const FLOATING_RECT := Rect2(835, 155, 405, 505)
const FULL_RECT := Rect2(60, 130, 1160, 535)

var mode: String = "closed"
var selected_contact: String = "C"

var _built: bool = false
var _font: Font
var _theme: Theme
var _panel: PanelContainer
var _margin: MarginContainer
var _layout: VBoxContainer
var _notch_bar: HBoxContainer
var _clock_label: Label
var _signal_label: Label
var _title: Label
var _full_button: Button
var _close_button: Button
var _contact_buttons: Dictionary = {}
var _countdown := ProgressBar.new()
var _status_panel: PanelContainer
var _status: Label
var _messages_scroll: ScrollContainer
var _messages: VBoxContainer
var _options_scroll: ScrollContainer
var _options_box: VBoxContainer
var _option_buttons: Array[Button] = []
var _hint: Label
var _data: Dictionary = {}
var _contact_labels: Dictionary = DEFAULT_CONTACT_NAMES.duplicate()
var _avatars: Dictionary = {}
var _message_signature: String = ""
var _options_signature: String = ""
var _rendered_contact: String = ""
var _options: Array[String] = []
var _meta_labels: Array[Label] = []
var _layout_revision: int = 0


func setup(font: Font) -> void:
	_font = font if font != null else ThemeDB.fallback_font
	if _built:
		_theme.default_font = _font
		_apply_layout()
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_theme = Theme.new()
	_theme.default_font = _font
	_theme.default_font_size = 15
	theme = _theme

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UIKit.style(Color("0e1726"), Color("4a6782"), 16, 2, 0, 0))
	add_child(_panel)
	_margin = MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]:
		_margin.add_theme_constant_override("margin_" + edge, 10)
	_panel.add_child(_margin)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 5)
	_margin.add_child(_layout)

	# Phone top carrier & notch bar
	_notch_bar = HBoxContainer.new()
	_notch_bar.add_theme_constant_override("separation", 6)
	_layout.add_child(_notch_bar)
	_clock_label = _label("16:15 · 心动派", UIKit.TEXT_MUTED)
	_clock_label.add_theme_font_size_override("font_size", 11)
	_clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notch_bar.add_child(_clock_label)
	var speaker := Panel.new()
	speaker.custom_minimum_size = Vector2(56, 6)
	speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker.add_theme_stylebox_override("panel", UIKit.style(Color("223247"), Color("3b536e"), 3, 1, 0, 0))
	_notch_bar.add_child(speaker)
	_signal_label = _label("5G ████", UIKit.ACCENT_MINT)
	_signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_signal_label.add_theme_font_size_override("font_size", 11)
	_signal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notch_bar.add_child(_signal_label)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	_layout.add_child(header)
	_title = _label("消息  ·  时间继续", UIKit.ACCENT_MINT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_full_button = _button("展开", UIKit.BTN_NORMAL)
	_full_button.custom_minimum_size = Vector2(56, 28)
	_full_button.pressed.connect(toggle_full)
	header.add_child(_full_button)
	_close_button = _button("收起", UIKit.BTN_NORMAL)
	_close_button.custom_minimum_size = Vector2(48, 28)
	_close_button.tooltip_text = "收起手机，继续约会。"
	_close_button.pressed.connect(func(): set_mode("closed"))
	header.add_child(_close_button)

	var contacts := HBoxContainer.new()
	contacts.add_theme_constant_override("separation", 5)
	_layout.add_child(contacts)
	for contact in CONTACTS:
		var button := _button(contact + " · " + str(_contact_labels[contact]), UIKit.BTN_NORMAL)
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 30
		button.pressed.connect(select_contact.bind(contact))
		contacts.add_child(button)
		_contact_buttons[contact] = button

	_status_panel = PanelContainer.new()
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", UIKit.style(Color("18263a"), Color("334b66"), 7, 1, 8, 4))
	_layout.add_child(_status_panel)
	_status = _label("", UIKit.ACCENT_AMBER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 26
	_status_panel.add_child(_status)
	_countdown.show_percentage = false
	_countdown.max_value = 22
	_countdown.custom_minimum_size.y = 4
	_countdown.add_theme_stylebox_override("fill", UIKit.style(Color("f58fa8"), Color.TRANSPARENT, 2, 0, 0, 0))
	_countdown.add_theme_stylebox_override("background", UIKit.style(Color("394259"), Color.TRANSPARENT, 2, 0, 0, 0))
	_layout.add_child(_countdown)
	_countdown.hide()

	_messages_scroll = ScrollContainer.new()
	_messages_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_messages_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_messages_scroll.custom_minimum_size.y = 65
	_layout.add_child(_messages_scroll)
	_messages = VBoxContainer.new()
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_messages.add_theme_constant_override("separation", 7)
	_messages_scroll.add_child(_messages)

	_options_scroll = ScrollContainer.new()
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_layout.add_child(_options_scroll)
	_options_box = VBoxContainer.new()
	_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_box.add_theme_constant_override("separation", 5)
	_options_scroll.add_child(_options_box)
	for index in 3:
		var option := _button("", Color("214742"))
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		option.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		option.clip_text = false
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.pressed.connect(choose_option.bind(index))
		_options_box.add_child(option)
		_option_buttons.append(option)

	_hint = _label("点击上方联系人查看聊天。手机打开时，移动和时间继续。", UIKit.TEXT_MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout.add_child(_hint)
	_hint.hide()
	_apply_layout()
	refresh(_data)
	visible = mode != "closed"


func set_contact_labels(labels: Dictionary) -> void:
	for contact in CONTACTS:
		if labels.has(contact):
			_contact_labels[contact] = str(labels[contact])
	_message_signature = ""
	if _built:
		refresh(_data)


func set_avatars(avatars: Dictionary) -> void:
	_avatars = avatars.duplicate()
	_message_signature = ""
	if _built:
		refresh(_data)


func set_mode(value: String) -> void:
	if value not in ["closed", "floating", "full"] or value == mode:
		return
	var was_closed := mode == "closed"
	mode = value
	visible = mode != "closed"
	if _built:
		_apply_layout()
	if was_closed and mode != "closed":
		_panel.position.x += 54
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(_panel, "position:x", _panel.position.x - 54, 0.14)
		contact_selected.emit(selected_contact)
	mode_changed.emit(mode)


func toggle() -> void:
	set_mode("floating" if mode == "closed" else "closed")


func toggle_full() -> void:
	set_mode("floating" if mode == "full" else "full")


func select_contact(contact: String) -> void:
	if contact not in CONTACTS:
		return
	selected_contact = contact
	if _built:
		refresh(_data)
	contact_selected.emit(contact)


func choose_option(index: int) -> void:
	if mode == "closed" or not _built or index < 0 or index >= _options.size():
		return
	if index >= _option_buttons.size() or not _option_buttons[index].is_visible_in_tree() or _option_buttons[index].disabled:
		return
	reply_requested.emit(selected_contact, index)


func refresh(data: Dictionary) -> void:
	_data = data
	if not _built:
		return
	var unread: Dictionary = data.get("unread", {})
	for contact in CONTACTS:
		var button: Button = _contact_buttons[contact]
		var count: int = int(unread.get(contact, 0))
		var label_text: String = str(_contact_labels.get(contact, contact))
		var show_prefix: bool = label_text in ["约会", "偶遇", "消息"]
		var prefix: String = (str(contact) + " · ") if show_prefix else ""
		button.icon = _avatars.get(contact)
		button.add_theme_constant_override("icon_max_width", 22)
		button.text = prefix + label_text + ("  [%d]" % count if count > 0 else "")
		button.set_pressed_no_signal(contact == selected_contact)
		var accent: Color = CONTACT_ACCENTS.get(contact, UIKit.ACCENT_MINT)
		button.modulate = accent if contact == selected_contact else (Color("ffd082") if count > 0 else Color.WHITE)
	var clock_text := str(data.get("clock", ""))
	if not clock_text.is_empty():
		_clock_label.text = clock_text
	var statuses: Dictionary = data.get("status", {})
	var status_text := str(statuses.get(selected_contact, "本轮聊天记录 · 阅读与回复都不暂停场景"))
	_status.text = status_text
	_countdown.max_value = data.get("duration", {}).get(selected_contact, 22.0)
	_countdown.value = data.get("remaining", {}).get(selected_contact, 0)
	_countdown.visible = _countdown.value > 0
	var urgent := "限时" in status_text or "逾期" in status_text or "追问" in status_text or "亲自" in status_text or "紧张" in status_text
	var critical := "逾期" in status_text or "亲自" in status_text or "追" in status_text
	_status.add_theme_color_override("font_color", Color("ff9e92") if critical else (UIKit.ACCENT_AMBER if urgent else UIKit.ACCENT_MINT))
	_status_panel.add_theme_stylebox_override("panel", UIKit.style(Color("271f27") if urgent else Color("18263a"), Color("d97c6c") if urgent else Color("334b66"), 7, 1, 8, 4))

	var threads: Dictionary = data.get("threads", {})
	var thread: Array = threads.get(selected_contact, [])
	var signature: String = selected_contact + JSON.stringify(thread)
	if signature != _message_signature:
		var switched: bool = _rendered_contact != selected_contact
		_message_signature = signature
		_rendered_contact = selected_contact
		_render_messages(thread, switched)
		if mode != "closed" and int(unread.get(selected_contact, 0)) > 0:
			# Newly displayed messages are read by the owner via this signal.
			contact_selected.emit(selected_contact)
	var choices: Dictionary = data.get("options", {})
	var available: Array = choices.get(selected_contact, [])
	var options_signature: String = selected_contact + JSON.stringify(available)
	if options_signature != _options_signature:
		_options_signature = options_signature
		_options.clear()
		for index in mini(3, available.size()):
			_options.append(str(available[index]))
		for index in 3:
			var option: Button = _option_buttons[index]
			option.visible = index < _options.size() and not _options[index].is_empty()
			option.disabled = not option.visible
			option.text = _options[index] if index < _options.size() else ""
		_options_scroll.visible = not _options.is_empty()
		_options_scroll.scroll_vertical = 0
		_size_options()
	_hint.text = "点击下面的一句话回复。手机打开时，移动和时间继续。" if not _options.is_empty() else "点击上方联系人查看聊天。手机打开时，移动和时间继续。"


func _render_messages(thread: Array, switched: bool) -> void:
	var scrollbar := _messages_scroll.get_v_scroll_bar()
	var old_scroll: int = _messages_scroll.scroll_vertical
	var at_bottom: bool = switched or scrollbar.value >= scrollbar.max_value - scrollbar.page - 10
	for child in _messages.get_children():
		_messages.remove_child(child)
		child.queue_free()
	_meta_labels.clear()
	if thread.is_empty():
		var empty := _label("暂无消息。有新来信时会显示未读提醒。", UIKit.TEXT_MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_messages.add_child(empty)
	var contact_accent: Color = CONTACT_ACCENTS.get(selected_contact, UIKit.ACCENT_MINT)
	var sender_name: String = str(_contact_labels.get(selected_contact, selected_contact))
	var contact_tex: Texture2D = _avatars.get(selected_contact, null)
	var player_tex: Texture2D = _avatars.get("P", null)
	for entry in thread:
		var message: Dictionary = entry
		var outgoing: bool = bool(message.get("outgoing", false))
		var kind: String = str(message.get("kind", "normal"))
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		_messages.add_child(row)

		if outgoing:
			var spacer := Control.new()
			spacer.custom_minimum_size.x = 28.0 if mode == "floating" else 160.0
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			spacer.size_flags_stretch_ratio = 0.16
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(spacer)
		elif contact_tex != null:
			row.add_child(_avatar_badge(contact_tex, contact_accent))

		var bubble := PanelContainer.new()
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color("1f4742") if outgoing else Color("203047")
		var border := Color("49a28d") if outgoing else (Color("e88e72") if kind in ["timed", "deadline"] else Color("3b526d"))
		bubble.add_theme_stylebox_override("panel", UIKit.style(bg, border, 10, 1, 9, 6))
		row.add_child(bubble)

		if not outgoing:
			var tail_pad := Control.new()
			tail_pad.custom_minimum_size.x = 18.0 if mode == "floating" else 140.0
			tail_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tail_pad.size_flags_stretch_ratio = 0.12
			tail_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tail_pad)
		elif player_tex != null:
			row.add_child(_avatar_badge(player_tex, Color("72c8f1")))

		var contents := VBoxContainer.new()
		contents.add_theme_constant_override("separation", 3)
		bubble.add_child(contents)
		var seconds: int = maxi(0, int(float(message.get("at", 0.0))))
		var sender: String = "我" if outgoing else sender_name
		var marker: String = " · 限时消息" if kind in ["timed", "deadline"] else (" · 提醒" if kind == "system" else "")
		var meta := _label("%s  %02d:%02d%s" % [sender, seconds / 60, seconds % 60, marker], Color("9cdbce") if outgoing else contact_accent)
		meta.add_theme_font_size_override("font_size", 14 if mode == "full" else 12)
		_meta_labels.append(meta)
		contents.add_child(meta)
		var body := _label(str(message.get("text", "")), UIKit.TEXT_MAIN)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contents.add_child(body)
	_restore_scroll.call_deferred(old_scroll, at_bottom)


func _avatar_badge(tex: Texture2D, accent: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(30, 30)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UIKit.style(Color("162235"), accent, 7, 1, 2, 2))
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.custom_minimum_size = Vector2(26, 26)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(icon)
	return frame


func _apply_layout() -> void:
	if not _built:
		return
	var area: Rect2 = FULL_RECT if mode == "full" else FLOATING_RECT
	_panel.position = area.position
	_panel.size = area.size
	_theme.default_font_size = 18 if mode == "full" else 15
	_title.add_theme_font_size_override("font_size", 20 if mode == "full" else 15)
	_full_button.text = "浮窗" if mode == "full" else "展开"
	_full_button.tooltip_text = "恢复为手机浮窗。" if mode == "full" else "展开手机，方便阅读聊天。"
	_hint.add_theme_font_size_override("font_size", 14 if mode == "full" else 12)
	for label in _meta_labels:
		label.add_theme_font_size_override("font_size", 14 if mode == "full" else 12)
	for button in _contact_buttons.values():
		button.add_theme_font_size_override("font_size", 16 if mode == "full" else 13)
	_size_options()
	_layout_revision += 1
	_fit_after_layout.call_deferred(_layout_revision)


func _fit_after_layout(revision: int) -> void:
	if not is_inside_tree():
		return
	# Wrapped Labels briefly report a tall minimum before Containers assign widths.
	for frame in 3:
		await get_tree().process_frame
		if revision != _layout_revision or not is_instance_valid(_panel):
			return
		_panel.size = FULL_RECT.size if mode == "full" else FLOATING_RECT.size


func _size_options() -> void:
	if not _built:
		return
	var width: float = (FULL_RECT.size.x if mode == "full" else FLOATING_RECT.size.x) - 24.0
	var font_size: int = 18 if mode == "full" else 15
	var total_height: float = 0.0
	for index in _option_buttons.size():
		var button: Button = _option_buttons[index]
		if not button.visible:
			continue
		var text_size: Vector2 = _font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, width - 42.0, font_size)
		button.custom_minimum_size.y = maxf(34.0, text_size.y + 14.0)
		total_height += button.custom_minimum_size.y + (5.0 if total_height > 0 else 0.0)
	_options_scroll.custom_minimum_size.y = minf(total_height, 162.0 if mode == "full" else 148.0)


func _restore_scroll(old_scroll: int, at_bottom: bool) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(_messages_scroll):
		return
	_messages_scroll.scroll_vertical = int(_messages_scroll.get_v_scroll_bar().max_value) if at_bottom else old_scroll


func _button(text: String, tint: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", UIKit.style(tint, UIKit.BORDER_SUBTLE, 8, 1, 8, 5))
	button.add_theme_stylebox_override("hover", UIKit.style(tint.lightened(0.12), UIKit.ACCENT_MINT_BORDER, 8, 1, 8, 5))
	button.add_theme_stylebox_override("pressed", UIKit.style(tint.lightened(0.04), UIKit.ACCENT_MINT, 8, 1, 8, 5))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_color", UIKit.TEXT_MAIN)
	return button


func _label(text: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
