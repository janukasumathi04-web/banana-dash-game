class_name Ui
extends RefCounted

const INK := Color("12313A")
const PAPER := Color("EAF2E6")
const CREAM := Color("F4E8C4")
const BANANA := Color("FFC928")
const ZOMB := Color("86D66A")
const DANGER := Color("E34F4E")
const MUTE := Color("637A78")
const OKGREEN := Color("207B50")
const LINK := Color("267B80")
const BORDER := Color("D3E0D2")


static func box(bg: Color, radius: int = 12, shadow: bool = false, border_col: Color = BORDER) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(1)
	s.border_color = border_col
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if shadow:
		s.shadow_color = Color(0.04, 0.07, 0.12, 0.16)
		s.shadow_size = 8
		s.shadow_offset = Vector2(0, 4)
	return s


static func label(text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap_label(text: String, size: int = 16, color: Color = INK) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(10, 0)
	return l


static func button(text: String, bg: Color = BANANA, fg: Color = INK, min_w: float = 0.0, min_h: float = 52.0, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", box(bg, 12, true, bg.darkened(0.12)))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.10), 12, true, bg))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.08), 12, false, bg.darkened(0.2)))
	b.add_theme_stylebox_override("focus", box(bg, 12, true, LINK))
	b.add_theme_stylebox_override("disabled", box(Color("E6E8EE"), 12, false))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", MUTE)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func link_button(text: String, color: Color = LINK, size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, color)
	b.add_theme_color_override("font_disabled_color", MUTE)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func input(placeholder: String, secret: bool = false, max_len: int = 0, font_size: int = 18) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 50)
	if max_len > 0:
		e.max_length = max_len
	e.add_theme_font_size_override("font_size", font_size)
	e.add_theme_stylebox_override("normal", box(Color("F9FAFC"), 10, false, BORDER))
	e.add_theme_stylebox_override("focus", box(Color.WHITE, 10, false, LINK))
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_placeholder_color", Color("8A93A3"))
	e.add_theme_color_override("caret_color", INK)
	return e


static func tag(text: String, bg: Color = BANANA) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(bg, 7, false, bg.darkened(0.10))
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	p.add_child(label(text, 12, INK))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p
