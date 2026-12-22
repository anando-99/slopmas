class_name PunishUi
extends CanvasLayer
## What Punish puts on the glass: the vet cone, the list of what is happening to you (with countdown rings), achievement
## certificates, the fake crash and big announcements as rubber stamps. Shows only; it has no opinions. Design: ui-style.md

const CONE_SHADER := "shader_type canvas_item;
uniform float radius = 0.3;
uniform float wobble = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float d = length(p);
	float r = radius + wobble;
	float m = smoothstep(r, r + 0.07, d);
	float seam = smoothstep(0.012, 0.0, abs(p.x * 0.4 + p.y * 0.05)) * step(p.y, 0.0) * 0.25;
	vec3 c = mix(vec3(0.97, 0.95, 0.88), vec3(0.74, 0.7, 0.62), clamp((d - r) * 2.0, 0.0, 1.0)) - seam;
	COLOR = vec4(c, m * 0.97);
}"

var _fx: Dictionary
var _cone: ColorRect
var lanes: Lanes
var _status: Control
var _status_rows: VBoxContainer
var _rows := {}                  ## label -> {row, ring, label}
var _spans := {}                 ## punishment -> the longest it has been seen to run, for the ring
var _toast: Control
var _toast_title: Label
var _toast_text: Label
var _toast_desc: Label
var _toast_left := 0.0
var _toasts: Array[Array] = []
var _crash: ColorRect
var _crash_lines: Label
var _big: PanelContainer
var _big_box: Control
var _edge: ColorRect
var _time := 0.0


func _init() -> void:
	layer = 5


func setup(data: GameData) -> void:
	_fx = data.tuning.fx
	_cone = ColorRect.new()
	_cone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cone.material = Toon.shader(CONE_SHADER)
	_cone.visible = false
	add_child(_cone)
	_edge = ColorRect.new()
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.material = Toon.shader("shader_type canvas_item; void fragment() { vec2 e = abs(UV - 0.5) * 2.0; COLOR = vec4(0.75, 0.9, 1.0, smoothstep(0.78, 1.0, max(e.x, e.y)) * 0.6); }")
	_edge.visible = false
	add_child(_edge)
	lanes = Lanes.ensure(self)
	var pun := Desk.sheet(Color("ffd9d2"), {"margin": 14, "border": 4.0, "shadow": 7.0, "width": 400.0})
	pun.name = "Punishments"
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override(&"separation", 4)
	pun.add_child(pv)
	pv.add_child(Desk.typed(tr("UI_PUN_HEAD"), 24, Desk.STAMP_RED))
	_status_rows = VBoxContainer.new()
	_status_rows.add_theme_constant_override(&"separation", 4)
	pv.add_child(_status_rows)
	pun.visible = false
	_status = pun
	lanes.add(pun, &"edge", self, 7)
	var toast := Desk.sheet(Color("fff0b0"), {"margin": 14, "border": 4.0, "shadow": 7.0, "width": 400.0, "fold": 18.0})
	toast.name = "Achievement"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	toast.add_child(v)
	_toast_title = Desk.typed("", 24, Desk.STAMP_RED)
	_toast_text = Ui.label("", 40, Ui.INK, Ui.BOLD)
	_toast_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_text.custom_minimum_size.x = 370.0
	_toast_desc = Desk.typed("", 24, Color("4a3a10"))
	_toast_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_desc.custom_minimum_size.x = 370.0
	v.add_child(_toast_title)
	v.add_child(_toast_text)
	v.add_child(_toast_desc)
	toast.visible = false
	_toast = toast
	lanes.add(toast, &"edge", self, 6)
	var pad := MarginContainer.new()
	pad.name = "Big"
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 36)
	_big = Desk.stamp("X", 96, Desk.STAMP_RED, -0.07)
	pad.add_child(_big)
	_big_box = pad
	pad.set_meta(&"rest_rot", 0.0)
	lanes.add(pad, &"centre", self, 7, {"on_show": func() -> void: Desk.slam(_big, _fx.reduced_motion)})
	_crash = ColorRect.new()
	_crash.color = Color("1aa3e8")
	_crash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crash.visible = false
	add_child(_crash)
	_crash_lines = Ui.label("", 50, Color.WHITE, Ui.BOLD)
	_crash_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crash_lines.custom_minimum_size.x = 1300
	_crash_lines.position = Vector2(240, 270)
	_crash.add_child(_crash_lines)
	var title := Ui.label(tr("CHAOS_bsod"), 150, Ui.GOLD, Ui.BOLD, 24)
	title.position = Vector2(240, 40)
	title.rotation = -0.02
	_crash.add_child(title)
	for i in 24:                   # candy stripes along the bottom: no computer has ever done that
		var bar := ColorRect.new()
		bar.color = Color("d0202a") if i % 2 == 0 else Color("fdf6e3")
		bar.position = Vector2(i * 84.0, 990)
		bar.size = Vector2(84, 90)
		_crash.add_child(bar)


## The vet cone: narrows the view to a hole. Reduced motion keeps the hole wider and still.
func cone(on: bool) -> void:
	_cone.visible = on
	(_cone.material as ShaderMaterial).set_shader_parameter(&"radius", 0.4 if _fx.reduced_motion else 0.3)


func is_cone() -> bool:
	return _cone.visible


## Cold air round the edges of the screen.
func chill(on: bool) -> void:
	_edge.visible = on


## What is happening to you, one line each, e.g. "CONE OF SHAME 14": a ring counts the seconds down.
func status(lines: Array[String]) -> void:
	_status.visible = not lines.is_empty()
	if lines.is_empty():
		for rec: Dictionary in _rows.values():
			(rec.row as Control).visible = false
		_spans.clear()
		return
	var seen := {}
	var order := 0
	for l in lines:
		var parts := l.rsplit(" ", true, 1)
		var secs := parts[1].to_int() if parts.size() == 2 and parts[1].is_valid_int() else -1
		var label := parts[0].strip_edges() if secs >= 0 else l
		seen[label] = true
		var rec: Dictionary
		if _rows.has(label):
			rec = _rows[label]
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override(&"separation", 10)
			var ring := Gauges.Ring.new()
			row.add_child(ring)
			var t := Ui.label(label, 32, Ui.INK, Ui.BOLD)
			t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(t)
			_status_rows.add_child(row)
			rec = {"row": row, "ring": ring, "label": t}
			_rows[label] = rec
		var row_node := rec.row as HBoxContainer
		row_node.visible = true
		_status_rows.move_child(row_node, order)
		order += 1
		var ring_node := rec.ring as Gauges.Ring
		if secs >= 0:
			_spans[label] = maxi(int(_spans.get(label, 0)), secs)
			ring_node.visible = true
			ring_node.set_state(secs, int(_spans[label]), Desk.STAMP_RED)
		else:
			ring_node.visible = false
		(rec.label as Label).text = label
	for k: String in _rows.keys():
		if not seen.has(k):
			var stale := _rows[k].row as Control
			stale.visible = false
	if not _spans.is_empty():
		for k: String in _spans.keys():
			if not seen.has(k):
				_spans.erase(k)


func toast(title: String, text: String, desc := "") -> void:
	_toasts.append([title, text, desc])
	if _toasts.size() > 4:
		_toasts.pop_front()


func toast_visible() -> bool:
	return _toast.visible


## Whatever is on the glass for the crash, 4 seconds of it: obviously not a real computer.
func crash(on: bool, lines := "") -> void:
	_crash.visible = on
	_crash_lines.text = lines


func crashed() -> bool:
	return _crash.visible


## Huge words in the middle, for `seconds`.
func big(text: String, color: Color, seconds := 2.0) -> void:
	Desk.restamp(_big, text, Desk.ink(color))
	lanes.announce(_big_box, seconds)


func unbig() -> void:
	lanes.cancel(_big_box)


func big_visible() -> bool:
	return lanes.is_live(_big_box)


## Put everything away.
func clear() -> void:
	_cone.visible = false
	_edge.visible = false
	_crash.visible = false
	lanes.cancel(_big_box)
	_toast.visible = false
	_toast_left = 0.0
	_toasts.clear()
	status([] as Array[String])


func tick(delta: float) -> void:
	_time += delta
	if _cone.visible and not _fx.reduced_motion:
		(_cone.material as ShaderMaterial).set_shader_parameter(&"wobble", 0.012 * sin(_time * 1.7))
	_toast_left -= delta
	if _toast_left <= 0.0:
		_toast.visible = false
		if not _toasts.is_empty():
			var t: Array = _toasts.pop_front()
			_toast_title.text = t[0]
			_toast_text.text = t[1]
			_toast_desc.text = t[2]
			_toast.visible = true
			_toast_left = 4.2
			Desk.slide(_toast, Vector2(460, 0), _fx.reduced_motion)


func _process(delta: float) -> void:
	tick(delta)
