class_name SantaUi
extends CanvasLayer
## Everything the Big Santa sequence draws flat on the glass: the black between scenes, subtitles and sound captions,
## the panicking chat, a big stamp for each chapter, the dungeon tally, the soot creeping in from the edges, and the skip bar. Shows only.

const SOOT := """shader_type canvas_item;
uniform float level : hint_range(0.0, 1.0) = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv * vec2(1.0, 0.8)) * 1.45;
	float smudge = n(UV * 5.0) * 0.6 + n(UV * 17.0) * 0.4;
	float edge = smoothstep(0.2, 0.95, r + (smudge - 0.5) * 0.4);
	float a = clamp(edge * level * 1.25 + level * 0.2, 0.0, 0.96);
	COLOR = vec4(mix(vec3(0.02, 0.015, 0.015), vec3(0.1, 0.08, 0.07), smudge * 0.6), a);
}"""

var still := false                 ## reduced motion
var chat: Chat
var _dark: ColorRect
var _soot: ColorRect
var _sub: PanelContainer
var _sub_text: Label
var _cap: PanelContainer
var _cap_text: Label
var _tally: PanelContainer
var _tally_title: Label
var _tally_count: Label
var _marks: Control
var _skip: PanelContainer
var _skip_bar: ColorRect
var _skip_text: Label
var _fade: Tween
var _sub_left := 0.0
var _cap_left := 0.0
var _count := 0


func setup(line: Callable) -> void:
	layer = 6
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_soot = ColorRect.new()
	_soot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_soot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SOOT
	m.set_shader_parameter(&"level", 0.0)
	_soot.material = m
	root.add_child(_soot)
	chat = Chat.new()
	chat.line = line
	chat.on = false
	chat.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	chat.offset_left = 24.0
	chat.offset_bottom = -24.0
	chat.visible = false
	root.add_child(chat)
	_sub = _pill(root, 38, -52.0)
	_sub_text = _sub.get_child(0) as Label
	_cap = _pill(root, 30, 44.0, true)
	_cap_text = _cap.get_child(0) as Label
	_make_tally(root)
	_make_skip(root)
	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.color = Color(0, 0, 0, 0)
	root.add_child(_dark)


## A dark rounded pill with a line of text, centred at the bottom (or the top).
func _pill(root: Control, size: int, edge: float, top := false) -> PanelContainer:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size.y = 0
	root.add_child(holder)
	var p := Desk.pill(0.82, 14, 18)
	p.visible = false
	var l := Ui.label("", size, Color.WHITE, Ui.TEXT, 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1300
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(p)
	holder.add_child(c)
	holder.offset_top = edge if top else edge - 150.0
	holder.offset_bottom = edge + 150.0 if top else edge
	return p


func _make_tally(root: Control) -> void:
	_tally = Ui.panel(Color("2b2b33"), 460.0, 14)
	_tally.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tally.position = Vector2(40, 40)
	_tally.rotation = -0.015
	_tally.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	_tally.add_child(v)
	_tally_title = Desk.typed("", 26, Color("c9c9d4"))
	v.add_child(_tally_title)
	_tally_count = Ui.label("", 54, Color("f4f4f0"), Ui.BOLD)
	v.add_child(_tally_count)
	_marks = Control.new()
	_marks.custom_minimum_size = Vector2(420, 64)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	v.add_child(_marks)
	root.add_child(_tally)


## Chalk strokes in fives, the way a dungeon counts.
func _draw_marks() -> void:
	var chalk := Color("f1f1ea")
	for i in _count:
		var g := i / 5
		var k := i % 5
		var x := 8.0 + g * 86.0
		if k < 4:
			_marks.draw_line(Vector2(x + k * 16.0, 6), Vector2(x + k * 16.0 + 2.0, 56), chalk, 5.0)
		else:
			_marks.draw_line(Vector2(x - 6.0, 48), Vector2(x + 64.0, 12), chalk, 5.0)


func _make_skip(root: Control) -> void:
	_skip = Desk.pill(0.85, 10, 14)
	_skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -32.0
	_skip.offset_bottom = -32.0
	_skip.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 6)
	_skip.add_child(v)
	_skip_text = Ui.label("", 28, Color.WHITE, Ui.BOLD)
	v.add_child(_skip_text)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.25)
	track.custom_minimum_size = Vector2(300, 12)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(track)
	_skip_bar = ColorRect.new()
	_skip_bar.color = Ui.GOLD
	_skip_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_bar.size = Vector2(0, 12)
	track.add_child(_skip_bar)
	root.add_child(_skip)


# ---------------------------------------------------------------- showing

func black(alpha: float, secs := 0.5) -> void:
	if _fade != null:
		_fade.kill()
	if secs <= 0.0:
		_dark.color.a = alpha
		return
	_fade = create_tween()
	_fade.tween_property(_dark, "color:a", alpha, secs)


func is_black() -> bool:
	return _dark.color.a > 0.98


func say(text: String, secs: float) -> void:
	_sub_text.text = text
	_sub.visible = text != ""
	_sub_left = secs


func caption(text: String, secs := 2.2) -> void:
	_cap_text.text = text
	_cap.visible = text != ""
	_cap_left = secs


func tally(show_it: bool, title := "", count := 0, text := "") -> void:
	_tally.visible = show_it
	_tally_title.text = title
	_tally_count.text = text
	_count = count
	_marks.queue_redraw()


func soot(level: float, secs := 0.4) -> void:
	var m := _soot.material as ShaderMaterial
	var from: float = m.get_shader_parameter(&"level")
	create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter(&"level", v), from, level, 0.01 if still else secs)


func soot_level() -> float:
	return float((_soot.material as ShaderMaterial).get_shader_parameter(&"level"))


## A rubber stamp for the chapter, slammed on the middle of the glass.
func big(text: String, color: Color, secs := 2.0) -> void:
	var s := Desk.stamp(text, 120, color, -0.07)
	add_child(s)
	s.reset_size()
	s.position = (get_viewport().get_visible_rect().size - s.size) / 2.0 + Vector2(0, -120)
	Desk.slam(s, still, 0.16)
	var tw := s.create_tween()
	tw.tween_interval(secs)
	tw.tween_property(s, "modulate:a", 0.0, 0.4)
	tw.tween_callback(s.queue_free)


func skip(show_it: bool, ratio := 0.0, text := "") -> void:
	_skip.visible = show_it
	_skip_text.text = text
	_skip_bar.size.x = 300.0 * clampf(ratio, 0.0, 1.0)


## Hand the chat the panic.
func panic(on: bool, pool: String, n := 8) -> void:
	chat.visible = on
	chat.on = on
	if on:
		chat.clear()
		chat._idle = 1.0e9             # no small talk while it is happening
		chat._pin_next = 1.0e9
		chat.react(pool, n, 40000)


func clear() -> void:
	if _fade != null:
		_fade.kill()
	_dark.color.a = 0.0
	(_soot.material as ShaderMaterial).set_shader_parameter(&"level", 0.0)
	_sub.visible = false
	_cap.visible = false
	_tally.visible = false
	_skip.visible = false
	chat.clear()
	chat.on = false
	chat.visible = false
	for c in get_children():
		if c is PanelContainer:
			c.queue_free()
	_sub_left = 0.0
	_cap_left = 0.0


func _process(delta: float) -> void:
	if _sub_left > 0.0:
		_sub_left -= delta
		_sub.visible = _sub_left > 0.0
	if _cap_left > 0.0:
		_cap_left -= delta
		_cap.visible = _cap_left > 0.0
