class_name Desk
extends RefCounted
## Everything on screen is an object from Gretchen's desk: forms, sticky notes, folders, stamps, tape, coffee.
## One kit, so every screen looks like the same terrible office. Design: design/gdd/ui-style.md

const TYPE := preload("res://assets/fonts/CourierPrime-Bold.ttf")      ## what HR typed
const PAPER := Color("fbf4e0")
const MANILA := Color("e9c989")
const STICKY := Color("ffe95c")
const STICKIES := [Color("ffe95c"), Color("ff9fc6"), Color("9fe8ff"), Color("b6f29a")]
const RULE := Color("c9d7e8")
const STAMP_RED := Color("d3182b")
const STAMP_GREEN := Color("14924a")
const BIRO := Color("2440b8")

const SHEET_CODE := """shader_type canvas_item;
uniform vec4 paper : source_color = vec4(0.98, 0.96, 0.88, 1.0);
uniform vec4 rule : source_color = vec4(0.79, 0.84, 0.91, 1.0);
uniform float ruled = 0.0;      // line spacing in pixels, 0 for none
uniform float ring = 0.0;       // coffee ring radius in pixels, 0 for none
uniform vec2 ring_at = vec2(0.85, 0.2);
uniform float fold = 0.0;       // turned-up bottom right corner in pixels
uniform vec2 px = vec2(400.0, 300.0);
uniform vec4 ink : source_color = vec4(0.1, 0.06, 0.13, 1.0);
uniform float border = 5.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = UV * px;
	vec3 c = paper.rgb - (h(floor(p / 2.0)) - 0.5) * 0.025;
	if (ruled > 0.0) c = mix(c, rule.rgb, step(fract(p.y / ruled), 2.0 / ruled) * 0.8);
	if (ring > 0.0) {
		vec2 q = p - ring_at * px;
		float r = length(q) + sin(atan(q.y, q.x) * 5.0) * 1.5;
		float stain = smoothstep(6.0, 0.0, abs(r - ring)) * (0.55 + 0.45 * sin(atan(q.y, q.x) * 2.0 + 1.0)) + step(r, ring) * 0.08;
		c = mix(c, vec3(0.45, 0.27, 0.12), stain * 0.55);
	}
	float a = 1.0;
	vec2 e = min(p, px - p);
	float edge = min(e.x, e.y);
	if (fold > 0.0) {
		float d = (px.x - p.x) + (px.y - p.y) - fold;
		if (d < 0.0) a = 0.0;
		else if (px.x - p.x < fold && px.y - p.y < fold) { c = paper.rgb * 0.78; edge = min(edge, d * 0.7); }
	}
	c = mix(ink.rgb, c, smoothstep(border - 1.0, border, edge));
	COLOR = vec4(c, a);
}"""

static var _sheet_shader: Shader
static var _stamp_shader: Shader


## A piece of paper that fits its content. `style`: ruled, ring (coffee), fold, margin, width, border, shadow.
static func sheet(color := PAPER, style := {}) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size.x = float(style.get("width", 0.0))
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		box.add_theme_constant_override(side, int(style.get("margin", 24)))
	if _sheet_shader == null:
		_sheet_shader = Shader.new()
		_sheet_shader.code = SHEET_CODE
	var shadow := ColorRect.new()
	shadow.color = Color(Ui.INK, 0.45)
	var back := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = _sheet_shader
	m.set_shader_parameter(&"paper", color)
	for k: StringName in [&"ruled", &"ring", &"ring_at", &"fold", &"border"]:
		if style.has(String(k)):
			m.set_shader_parameter(k, style[String(k)])
	back.material = m
	# the paper is drawn behind the container, so its margins don't apply to it
	for r: ColorRect in [shadow, back]:
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.show_behind_parent = true
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(r)
		box.add_child(holder)
	var fit := func() -> void:
		var pad := Vector2.ONE * float(style.get("margin", 24))
		back.position = -pad
		back.size = box.size
		m.set_shader_parameter(&"px", box.size)
		shadow.position = -pad + Vector2.ONE * float(style.get("shadow", 8.0))
		shadow.size = box.size
	box.resized.connect(fit)
	box.ready.connect(fit)
	return box


## A sticky note with something on it, slightly crooked.
static func sticky(text: String, size := 30, color := STICKY, width := 260.0) -> MarginContainer:
	var s := sheet(color, {"margin": 18, "fold": 22.0, "width": width, "border": 3.0, "shadow": 6.0})
	var l := Ui.label(text, size, Ui.INK, Ui.BOLD)
	l.name = "Text"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width - 36.0
	s.add_child(l)
	s.rotation = 0.03
	return s


static func typed(text: String, size := 28, color := Ui.INK) -> Label:
	return Ui.label(text, size, color, TYPE)


## A rubber stamp: ink border, worn letters, never straight. Slam it with `slam()`.
static func stamp(text: String, size := 64, color := STAMP_RED, tilt := -0.12) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := StyleBoxFlat.new()
	b.draw_center = false
	b.border_color = color
	b.set_border_width_all(maxi(4, size / 11))
	b.set_corner_radius_all(10)
	b.content_margin_left = size * 0.35
	b.content_margin_right = size * 0.35
	b.content_margin_top = size * 0.05
	b.content_margin_bottom = size * 0.05
	p.add_theme_stylebox_override(&"panel", b)
	var l := Ui.label(text, size, color, Ui.BOLD)
	l.name = "Text"
	p.add_child(l)
	if _stamp_shader == null:
		_stamp_shader = Shader.new()
		_stamp_shader.code = "shader_type canvas_item; float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); } void fragment() { vec4 c = texture(TEXTURE, UV) * COLOR; vec2 s = floor(FRAGCOORD.xy / 3.0); c.a *= h(s) > 0.1 ? 0.95 : 0.35; COLOR = c; }"
	var worn := ShaderMaterial.new()
	worn.shader = _stamp_shader
	l.material = worn
	p.rotation = tilt
	return p


## A strip of tape to hold something on. Put it over an edge.
static func tape(length := 120.0, tilt := -0.5) -> ColorRect:
	var t := ColorRect.new()
	t.color = Color(1.0, 0.95, 0.65, 0.72)
	t.size = Vector2(length, 34)
	t.rotation = tilt
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Lands from above with a thud: big, then exactly the right size. Reduced motion: it is simply there.
static func slam(c: Control, still := false, secs := 0.16) -> void:
	c.pivot_offset = c.size / 2.0
	if still:
		return
	c.scale = Vector2.ONE * 2.6
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(c, "modulate:a", 1.0, secs * 0.6)


## Slides in from a side with a little overshoot. `from` is an offset in pixels.
static func slide(c: Control, from: Vector2, still := false, secs := 0.35) -> void:
	if still:
		return
	var rest := c.position
	c.position = rest + from
	c.create_tween().tween_property(c, "position", rest, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A button that is an object on the desk (folder, sticky, form): no chrome, a gold ring just outside the paper,
## and it straightens and grows a little under the mouse or the cursor. Put the paper inside it, anchored full size.
static func object(size: Vector2, tilt := 0.0, still := false, name := "") -> Button:
	var b := Button.new()
	b.text = name                      # not drawn: it is what a screen reader and a test read
	b.add_theme_font_size_override(&"font_size", 1)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(c, Color.TRANSPARENT)
	b.custom_minimum_size = size
	b.size = size
	b.pivot_offset = size / 2.0
	b.rotation = tilt
	var none := StyleBoxEmpty.new()
	for s: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		b.add_theme_stylebox_override(s, none)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Ui.GOLD
	ring.set_border_width_all(8)
	ring.set_expand_margin_all(12)
	ring.set_corner_radius_all(4)
	b.add_theme_stylebox_override(&"focus", ring)
	var lift := func() -> void:
		var up := b.is_hovered() or b.has_focus()
		if still:
			return
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2.ONE * (1.05 if up else 1.0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "rotation", tilt * (0.2 if up else 1.0), 0.14)
	for sig: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		sig.connect(lift)
	return b


## A button made of paper or card: ink border, square corners, hard shadow, ring when focused.
static func paper_button(text: String, color := STICKY, size := 36) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override(&"font", Ui.BOLD)
	b.add_theme_font_size_override(&"font_size", size)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(c, Ui.INK)
	for s: Array in [[&"normal", color], [&"hover", color.lightened(0.3)], [&"pressed", color.darkened(0.15)]]:
		var box := Ui.box(s[1], 12, 4, 3)
		box.shadow_offset = Vector2(5, 5) if s[0] != &"pressed" else Vector2(1, 1)
		b.add_theme_stylebox_override(s[0], box)
	var ring := Ui.box(Color.TRANSPARENT, 12, 7, 3)
	ring.border_color = Ui.GOLD
	ring.shadow_size = 0
	ring.shadow_color = Color.TRANSPARENT
	ring.set_expand_margin_all(8)
	b.add_theme_stylebox_override(&"focus", ring)
	return b


## Whatever is in `parts`, each lands from below one after another like paper dealt onto a desk. Reduced motion: it is there.
static func deal(parts: Array, still := false, gap := 0.07) -> void:
	if still:
		return
	for i in parts.size():
		var c: Control = parts[i]
		var rest := c.position
		var turn := c.rotation
		c.position = rest + Vector2(0, 1300)
		c.rotation = turn + (0.3 if i % 2 == 0 else -0.3)
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "position", rest, 0.5).set_delay(i * gap).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation", turn, 0.5).set_delay(i * gap).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A paper clip, drawn.
static func clip(tilt := 0.2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(34, 90)
	c.size = c.custom_minimum_size
	c.rotation = tilt
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var steel := Color("8c95a3")
		c.draw_arc(Vector2(17, 24), 13, PI, TAU, 14, steel, 4.0)
		c.draw_arc(Vector2(17, 62), 13, 0, PI, 14, steel, 4.0)
		c.draw_line(Vector2(4, 24), Vector2(4, 62), steel, 4.0)
		c.draw_line(Vector2(30, 24), Vector2(30, 50), steel, 4.0)
		c.draw_arc(Vector2(17, 24), 6, PI, TAU, 10, steel, 4.0)
		c.draw_line(Vector2(11, 24), Vector2(11, 56), steel, 4.0))
	return c


## Stick something (tape, a seal, a frame) onto a sheet, at a spot measured from the sheet's own corner.
## A sheet is a container, so the thing goes in through a spare holder or the sheet would stretch it over everything.
static func pin(sheet: Container, thing: Control, at: Vector2) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(holder)
	thing.position = at - Vector2(sheet.get_theme_constant(&"margin_left"), sheet.get_theme_constant(&"margin_top"))
	holder.add_child(thing)


## A dark rounded backing, so words read on any scene.
static func pill(alpha := 0.8, margin := 10, radius := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := StyleBoxFlat.new()
	b.bg_color = Color(Ui.INK, alpha)
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(margin)
	p.add_theme_stylebox_override(&"panel", b)
	return p


const PAD_COLORS := {"A": Color("3fbf5f"), "B": Color("e0475a"), "X": Color("4a8cff"), "Y": Color("f2c21a")}


## A little keyboard key. A gamepad button name (A, B, X, Y) makes it a round button in that button's colour.
static func keycap(text: String, size := 30) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad: bool = PAD_COLORS.has(text)
	var b := StyleBoxFlat.new()
	b.bg_color = PAD_COLORS[text] if pad else Color("eef0f4")
	b.border_color = Ui.INK
	b.set_border_width_all(4)
	b.border_width_bottom = 4 if pad else 9
	b.set_corner_radius_all(size if pad else 10)
	b.content_margin_left = 12.0
	b.content_margin_right = 12.0
	b.content_margin_top = 0.0
	b.content_margin_bottom = 0.0
	p.add_theme_stylebox_override(&"panel", b)
	p.custom_minimum_size = Vector2(size + 18.0, size + 12.0)
	var l := Ui.label(text, size, Color.WHITE if pad else Ui.INK, Ui.BOLD, 6 if pad else 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## A mouse seen from above. `button` 1 left, 2 right, 3 wheel.
static func mouse_glyph(button: int, size := 44.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(size * 0.72, size)
	c.draw.connect(func() -> void:
		var w := c.size.x
		var h := c.size.y
		c.draw_rect(Rect2(1, 1, w - 2, h - 2), Color("eef0f4"))
		if button == 1:
			c.draw_rect(Rect2(1, 1, w / 2.0 - 1, h * 0.45), STAMP_RED)
		elif button == 2:
			c.draw_rect(Rect2(w / 2.0, 1, w / 2.0 - 1, h * 0.45), STAMP_RED)
		else:
			c.draw_rect(Rect2(w / 2.0 - 3, h * 0.12, 6, h * 0.26), STAMP_RED)
		c.draw_rect(Rect2(1, 1, w - 2, h - 2), Ui.INK, false, 4.0)
		c.draw_line(Vector2(1, h * 0.45), Vector2(w - 1, h * 0.45), Ui.INK, 3.0)
		c.draw_line(Vector2(w / 2.0, 1), Vector2(w / 2.0, h * 0.45), Ui.INK, 3.0))
	return c


## A drawing pin, for holding a note to the glass.
static func drawing_pin(color := STAMP_RED, size := 30.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2.ONE * size
	c.draw.connect(func() -> void:
		c.draw_circle(Vector2(size * 0.55, size * 0.6), size * 0.42, Color(Ui.INK, 0.5))
		c.draw_circle(Vector2(size / 2.0, size / 2.0), size * 0.42, Ui.INK)
		c.draw_circle(Vector2(size / 2.0, size / 2.0), size * 0.3, color)
		c.draw_circle(Vector2(size * 0.4, size * 0.38), size * 0.09, Color(1, 1, 1, 0.7)))
	return c


## A bright candy colour, turned into ink for a stamp on paper.
static func ink(c: Color) -> Color:
	if c.s < 0.25:
		return Color("2a6fb0")
	return Color.from_hsv(c.h, clampf(c.s + 0.25, 0.7, 1.0), 0.66)


## A stamp that can say something else next time: new words, new ink.
static func restamp(p: PanelContainer, text: String, color: Color, size := 0) -> void:
	var b := p.get_theme_stylebox(&"panel") as StyleBoxFlat
	b.border_color = color
	var l := p.get_node("Text") as Label
	if size > 0:
		l.add_theme_font_size_override(&"font_size", size)
		b.content_margin_left = size * 0.35
		b.content_margin_right = size * 0.35
	l.text = text
	l.add_theme_color_override(&"font_color", color)
	p.reset_size()


## A comic speech bubble: fat ink outline, round corners, a hard shadow. Pair it with `bubble_tail`.
static func bubble(text: String, size := 34, fill := Color.WHITE, max_width := 430.0) -> PanelContainer:
	var p := Ui.panel(fill, 0, 12)
	var b := Ui.box(fill, 12, 5, 24)
	b.content_margin_left = 20.0
	b.content_margin_right = 20.0
	p.add_theme_stylebox_override(&"panel", b)
	var l := Ui.label(text, size, Ui.INK, Ui.TEXT)
	l.name = "Text"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = clampf(Ui.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 4.0, 100.0, max_width)
	p.add_child(l)
	return p


## The point of a speech bubble, to sit under it.
static func bubble_tail(fill := Color.WHITE) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(40, 34)
	c.draw.connect(func() -> void:
		var tri := PackedVector2Array([Vector2(2, 0), Vector2(38, 0), Vector2(14, 32)])
		c.draw_colored_polygon(tri, fill)
		c.draw_line(Vector2(2, 0), Vector2(14, 32), Ui.INK, 5.0)
		c.draw_line(Vector2(14, 32), Vector2(38, 0), Ui.INK, 5.0)
		c.draw_line(Vector2(7, 1), Vector2(33, 1), fill, 7.0))
	return c


## Change the colour of a `sheet` after it was made.
static func repaper(box: Control, color: Color) -> void:
	for c in box.find_children("*", "ColorRect", true, false):
		if (c as ColorRect).material is ShaderMaterial:
			((c as ColorRect).material as ShaderMaterial).set_shader_parameter(&"paper", color)


## Wrap a label's text by hand to at most `max_width` and size it exactly. (A wrapping label inside a sheet can get stuck tall.)
static func fit(l: Label, max_width: float) -> void:
	var f := l.get_theme_font(&"font")
	var fs := l.get_theme_font_size(&"font_size")
	var w := clampf(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0, 60.0, max_width)
	var tp := TextParagraph.new()
	tp.add_string(l.text, f, fs)
	tp.width = w
	var lines: Array[String] = []
	for i in tp.get_line_count():
		var r := tp.get_line_range(i)
		lines.append(l.text.substr(r.x, r.y - r.x).strip_edges())
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text = "\n".join(lines)
	l.custom_minimum_size = Vector2(w, f.get_height(fs) * lines.size())
