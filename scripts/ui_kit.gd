extends RefCounted
## Shared visual theme, typography, and Control builders for mall scenes and shells.

const BG_DARK := Color("101926")
const BG_PANEL := Color("152235")
const BG_CARD := Color("20263a")
const BORDER_SUBTLE := Color("47516a")
const BORDER_PANEL := Color("57758e")
const BTN_NORMAL := Color("394259")
const BTN_HOVER := Color("525b75")
const BTN_PRESSED := Color("f58fa8")
const BTN_DISABLED := Color("202b3a")
const TEXT_MAIN := Color("fff9f5")
const TEXT_SUB := Color("c5d5e8")
const TEXT_MUTED := Color("9aacc4")
const TEXT_DISABLED := Color("7f8ea1")
const ACCENT_MINT := Color("b4ead3")
const ACCENT_MINT_BORDER := Color("f58fa8")
const ACCENT_PINK := Color("efb0c5")
const ACCENT_AMBER := Color("f1c56b")


static func make_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "Arial"])
	return font


static func style(
	bg: Color,
	border: Color,
	radius: int = 6,
	border_width: int = 1,
	pad_x: int = 8,
	pad_y: int = 3
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_corner_radius_all(radius + 4 if radius >= 6 else radius)
	box.set_border_width_all(border_width)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box


static func button_theme(font: Font, font_size: int = 16, radius: int = 6) -> Theme:
	var theme := Theme.new()
	theme.default_font = font if font != null else ThemeDB.fallback_font
	theme.default_font_size = font_size
	theme.set_stylebox("normal", "Button", style(BTN_NORMAL, BORDER_SUBTLE, radius))
	theme.set_stylebox("hover", "Button", style(BTN_HOVER, ACCENT_MINT_BORDER, radius))
	theme.set_stylebox("pressed", "Button", style(BTN_PRESSED, ACCENT_MINT, radius))
	theme.set_stylebox("disabled", "Button", style(BTN_DISABLED, Color("344052"), radius))
	theme.set_color("font_color", "Button", TEXT_MAIN)
	theme.set_color("font_hover_color", "Button", Color("f4fbff"))
	theme.set_color("font_pressed_color", "Button", Color("222536"))
	theme.set_color("font_disabled_color", "Button", TEXT_DISABLED)
	return theme


static func make_panel(
	parent: Node,
	rect: Rect2,
	bg: Color = BG_PANEL,
	border: Color = BORDER_PANEL,
	radius: int = 8,
	border_width: int = 1
) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", style(bg, border, radius, border_width))
	parent.add_child(panel)
	return panel


static func make_card(parent: Node, rect: Rect2) -> Panel:
	var card := make_panel(parent, rect, BG_CARD, Color("405b75"), 11, 2)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


static func make_label(
	parent: Node,
	rect: Rect2,
	text: String,
	font_size: int,
	tint: Color = TEXT_MAIN
) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


static func make_button(
	parent: Node,
	rect: Rect2,
	text: String,
	action: Callable = Callable(),
	font_size: int = 0
) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	if font_size > 0:
		button.add_theme_font_size_override("font_size", font_size)
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button
