class_name GiftBubble
extends Node3D
## A speech bubble that floats above whoever is talking and always faces you. It is kept to a readable size near and far,
## and nudged on screen so it never sits on the HUD, the aim point or another bubble. Design: design/gdd/living-gifts.md, ui-style.md

const SHADER := """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform vec4 fill : source_color;
uniform vec4 edge : source_color;
uniform vec2 size_px;
uniform float tail_px;
uniform float alpha = 1.0;
uniform float zoom = 1.0;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * zoom, INV_VIEW_MATRIX[1] * zoom, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * size_px;      // y up from the bottom of the quad
	float body = size_px.y - tail_px;
	vec2 q = p - vec2(size_px.x * 0.5, tail_px + body * 0.5);
	vec2 h = vec2(size_px.x * 0.5, body * 0.5) - vec2(3.0);
	float r = 22.0;
	vec2 d = abs(q) - h + r;
	float sdf = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
	float tx = abs(p.x - size_px.x * 0.5);
	float tail = step(p.y, tail_px + 2.0) * step(tx, p.y * 0.55 + 0.001);
	float inside = max(step(sdf, 0.0), tail);
	float rim = max(step(-5.0, sdf) * step(sdf, 0.0), tail * step(tx, p.y * 0.55 + 0.001) * step(p.y * 0.55 - 5.0, tx));
	ALBEDO = mix(fill.rgb, edge.rgb, rim);
	ALPHA = inside * alpha;
}"""

static var _shader: Shader

var follow: Node3D                 ## who is talking; the bubble stays where they last were if they go
var offset := Vector3.ZERO
var life := 3.0
var _age := 0.0
var _quad: MeshInstance3D
var _label: Label3D
var _mat: ShaderMaterial
var _top := 0.0
var _px := 0.003
var _tail := 34.0
var _cfg: Dictionary
var _zoom := 1.0
var _last_fade := -1.0
var _applied_zoom := -1.0
var _nudge := Vector2.ZERO          ## how far the screen kept it from the HUD, in pixels
var _rect := Rect2()                ## where it is on screen


## `cfg` is tuning.gifts.talk.
static func make(text: String, bg: Color, ink: Color, cfg: Dictionary) -> GiftBubble:
	var b := GiftBubble.new()
	var px := float(cfg.pixel)
	var size_px: Vector2 = Ui.TEXT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, float(cfg.width), int(cfg.font))
	size_px += Vector2(46, 30)
	var tail := 34.0
	b._quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size_px.x, size_px.y + tail) * px
	b._quad.mesh = q
	b._quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	b._mat = ShaderMaterial.new()
	b._mat.shader = _shader
	b._mat.set_shader_parameter(&"fill", bg)
	b._mat.set_shader_parameter(&"edge", ink)
	b._mat.set_shader_parameter(&"size_px", size_px + Vector2(0, tail))
	b._mat.set_shader_parameter(&"tail_px", tail)
	b._mat.render_priority = 10
	b._quad.material_override = b._mat
	b.add_child(b._quad)
	b._label = Label3D.new()
	b._label.text = text
	b._label.font = Ui.TEXT
	b._label.font_size = int(cfg.font)
	b._label.pixel_size = px
	b._label.width = float(cfg.width)
	b._label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b._label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b._label.no_depth_test = true
	b._label.render_priority = 11
	b._label.modulate = ink
	b._label.outline_size = 0
	b._label.position = Vector3(0, tail * px * 0.5, 0)
	b.add_child(b._label)
	b._top = (size_px.y + tail) * px / 2.0
	b._px = px
	b._tail = tail
	b._cfg = cfg
	b.life = float(cfg.life)
	return b


func _ready() -> void:
	add_to_group(&"gift_bubbles")


func text() -> String:
	return _label.text


## Where the bubble is on screen right now, canvas pixels. Empty when it is behind you.
func screen_rect() -> Rect2:
	return _rect


func _process(delta: float) -> void:
	_age += delta
	var base := global_position
	if follow != null and is_instance_valid(follow):
		base = follow.global_position + offset
	var cam := get_viewport().get_camera_3d()
	var lanes := Lanes.current
	if cam != null:
		_fit(cam, base, delta, lanes)
	else:
		global_position = base + Vector3(0, _top, 0)
	var fade := minf(_age / 0.15, 1.0) * clampf((life - _age) / 0.4, 0.0, 1.0)
	if not is_equal_approx(fade, _last_fade):
		_last_fade = fade
		_mat.set_shader_parameter(&"alpha", fade)
		_label.modulate.a = fade
	if _age >= life:
		queue_free()


## Size to a readable range for how far away it is, then keep it out of the HUD's way.
func _fit(cam: Camera3D, base: Vector3, delta: float, lanes: Lanes) -> void:
	var screen := get_viewport().get_visible_rect().size
	var depth := (base - cam.global_position).dot(-cam.global_basis.z)
	if depth < 0.15:
		_rect = Rect2()
		global_position = base + Vector3(0, _top * _zoom, 0)
		return
	var k := screen.y / (2.0 * depth * tan(deg_to_rad(cam.fov) / 2.0))     # pixels per metre at this depth
	var quad := ((_quad.mesh as QuadMesh).size)
	var h1 := quad.y * k
	var w1 := quad.x * k
	var font1 := float(_cfg.font) * _px * k
	var big := minf(float(_cfg.get("max_h", 180.0)) / h1, float(_cfg.get("max_w", 440.0)) / w1)
	var small := minf(float(_cfg.get("min_font", 26.0)) / font1, float(_cfg.get("max_zoom", 2.4)))
	var want := clampf(1.0, small, maxf(big, 0.05)) if small <= big else big
	_zoom = lerpf(_zoom, want, 1.0 - exp(-10.0 * delta)) if _age > 0.2 else want
	if absf(_zoom - _applied_zoom) > 0.0005:
		_applied_zoom = _zoom
		_mat.set_shader_parameter(&"zoom", _zoom)
		_label.pixel_size = _px * _zoom
		_label.position = Vector3(0, _tail * _px * 0.5 * _zoom, 0)
	var mid := base + Vector3(0, _top * _zoom, 0)
	var size := Vector2(w1, h1) * _zoom
	var at := cam.unproject_position(mid)
	var want_rect := Rect2(at - size / 2.0, size)
	if lanes != null:
		var r := lanes.place(self, want_rect)
		_nudge = _nudge.lerp(r.position - want_rect.position, 1.0 - exp(-12.0 * delta)) if _age > 0.2 else r.position - want_rect.position
	var shift := (cam.global_basis.x * _nudge.x - cam.global_basis.y * _nudge.y) / k
	global_position = mid + shift
	_rect = Rect2(want_rect.position + _nudge, size)
