class_name Ui
extends RefCounted
## Fonts, panels and buttons shared by every screen: fat ink outlines, hard shadows, candy colours.

const BOLD := preload("res://assets/fonts/BarlowCondensed-BlackItalic.ttf")
const TEXT := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const INK := Color("1a1022")
const PAPER := Color("fdf6e3")
const GOOD := Color("12a150")
const MEH := Color("f08a00")
const BAD := Color("e0202e")
const GOLD := Color("ffd21a")

static var _cached_theme: Theme


static func box(color: Color, margin := 18, border := 5, round_by := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = INK
	b.set_border_width_all(border)
	b.set_corner_radius_all(round_by)
	b.set_content_margin_all(margin)
	b.shadow_color = Color(INK, 0.55)
	b.shadow_size = 1
	b.shadow_offset = Vector2(7, 7)
	return b


static func panel(color: Color, width := 0.0, margin := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", box(color, margin))
	p.custom_minimum_size.x = width
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func label(text: String, size: int, color := INK, font: Font = TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	if outline > 0:
		l.add_theme_color_override(&"font_outline_color", INK)
		l.add_theme_constant_override(&"outline_size", outline)
	return l


static func button(text: String, color: Color, size := 40) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override(&"font", BOLD)
	b.add_theme_font_size_override(&"font_size", size)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override(&"font_outline_color", INK)
	b.add_theme_constant_override(&"outline_size", 10)
	b.add_theme_stylebox_override(&"normal", box(color, 14))
	b.add_theme_stylebox_override(&"hover", box(color.lightened(0.25), 14))
	b.add_theme_stylebox_override(&"pressed", box(color.darkened(0.2), 14))
	var ring := box(Color.TRANSPARENT, 14, 6)
	ring.border_color = GOLD
	ring.shadow_size = 0
	ring.shadow_color = Color.TRANSPARENT
	b.add_theme_stylebox_override(&"focus", ring)
	return b


## Grow, overshoot, settle.
static func pop(c: Control, from := 0.3, secs := 0.35) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2.ONE * from
	c.create_tween().tween_property(c, "scale", Vector2.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func middle(c: Control, offset := Vector2.ZERO) -> void:
	c.reset_size()
	c.position = (c.get_viewport_rect().size - c.size) / 2.0 + offset


## Form controls to match: white fields, fat borders, ticks you can see from a sofa.
static func theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font = TEXT
	t.default_font_size = 30
	for kind: StringName in [&"LineEdit", &"OptionButton"]:
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			t.set_stylebox(state, kind, box(Color.WHITE, 10, 4, 6))
		var ring := box(Color.TRANSPARENT, 10, 6, 6)
		ring.border_color = GOLD
		ring.shadow_size = 0
		ring.shadow_color = Color.TRANSPARENT
		t.set_stylebox(&"focus", kind, ring)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"caret_color"]:
		t.set_color(c, &"LineEdit", INK)
		t.set_color(c, &"OptionButton", INK)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(INK, 0.45))
	t.set_icon(&"unchecked", &"CheckBox", _tile(44, Color.WHITE, Color.WHITE))
	t.set_icon(&"checked", &"CheckBox", _tile(44, Color.WHITE, GOOD))
	t.set_icon(&"unchecked", &"CheckButton", _tile(44, Color.WHITE, Color.WHITE))
	t.set_icon(&"checked", &"CheckButton", _tile(44, Color.WHITE, GOOD))
	for state: StringName in [&"grabber", &"grabber_highlight"]:
		t.set_icon(state, &"HSlider", _tile(40, BAD, BAD))
	t.set_stylebox(&"slider", &"HSlider", box(Color.WHITE, 7, 4, 8))
	t.set_stylebox(&"grabber_area", &"HSlider", box(GOLD, 7, 4, 8))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", box(GOLD, 7, 4, 8))
	_cached_theme = t
	return t


static func _tile(size: int, fill: Color, inner: Color) -> ImageTexture:
	var i := Image.create(size, size, false, Image.FORMAT_RGBA8)
	i.fill(INK)
	i.fill_rect(Rect2i(5, 5, size - 10, size - 10), fill)
	i.fill_rect(Rect2i(10, 10, size - 20, size - 20), inner)
	return ImageTexture.create_from_image(i)
