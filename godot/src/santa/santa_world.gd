class_name SantaWorld
extends Node3D
## The night outside the workshop: a sky with a moon and the northern lights, snow, pines, the roof the workshop never admitted
## to having, and a giant candy-cane gate. Also the little builders (box, ball, bars) that the dungeon uses. Design: design/gdd/big-santa.md

const SKY := """shader_type sky;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(vec3(0.02, 0.03, 0.1), vec3(0.015, 0.025, 0.07), pow(clamp(up, 0.0, 1.0), 0.6));
	col += vec3(0.08, 0.14, 0.3) * exp(-abs(up) * 5.0) * 0.8;
	vec2 st = vec2(atan(d.x, d.z) * 70.0, asin(up) * 110.0);
	vec2 id = floor(st);
	float rnd = h(id);
	float twinkle = 0.7 + 0.3 * sin(TIME * 0.6 + rnd * 40.0);
	col += vec3(1.0) * step(0.982, rnd) * smoothstep(0.5, 0.05, length(fract(st) - 0.5)) * twinkle * step(0.0, up);
	vec3 md = normalize(vec3(-0.25, 0.42, 0.85));
	float m = dot(d, md);
	col += vec3(1.0, 0.96, 0.82) * smoothstep(0.9968, 0.9976, m) * 1.6 + vec3(0.5, 0.6, 0.9) * pow(max(m, 0.0), 60.0) * 0.35;
	float a = sin(atan(d.x, d.z) * 3.0 + TIME * 0.12 + sin(up * 7.0) * 1.4) * 0.5 + 0.5;
	float band = smoothstep(0.08, 0.3, up) * smoothstep(0.85, 0.35, up);
	col += vec3(0.1, 0.95, 0.5) * pow(a, 3.0) * band * 0.3 + vec3(0.55, 0.25, 0.95) * pow(1.0 - a, 5.0) * band * 0.12;
	COLOR = col * step(-0.02, up) + vec3(0.01, 0.015, 0.04) * (1.0 - step(-0.02, up));
}"""
const SNOW := """shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 g = wp.xz * 1.5;
	float lump = sin(wp.x * 0.35) * sin(wp.z * 0.3) * 0.5 + 0.5;
	vec3 c = mix(vec3(0.7, 0.78, 0.95), vec3(0.93, 0.96, 1.0), lump);
	float spark = step(0.992, h(floor(g))) * (0.5 + 0.5 * sin(TIME + h(floor(g)) * 30.0));
	ALBEDO = c + vec3(spark) * 0.6;
	ROUGHNESS = 0.8;
}"""
const CANDY := """shader_type spatial;
uniform vec3 a = vec3(0.82, 0.08, 0.12);
uniform float stripes = 6.0;
void fragment() {
	float s = step(0.5, fract(UV.y * stripes + UV.x * 0.5));
	ALBEDO = mix(a, vec3(0.97, 0.95, 0.92), s);
	ROUGHNESS = 0.4;
}"""
const STONE := """shader_type spatial;
uniform vec3 tint = vec3(0.34, 0.37, 0.45);
uniform vec2 tile = vec2(0.9, 0.45);
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = abs((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = (wn.x > wn.z && wn.x > wn.y) ? wp.zy : ((wn.y > wn.z) ? wp.xz : wp.xy);
	vec2 g = uv / tile;
	float row = floor(g.y);
	g.x += row * 0.5;
	vec2 f = fract(g);
	vec2 id = vec2(floor(g.x), row);
	float edge = min(min(f.x, 1.0 - f.x) * tile.x, min(f.y, 1.0 - f.y) * tile.y);
	float mortar = smoothstep(0.018, 0.05, edge);
	float shade = 0.7 + 0.4 * h(id) + 0.12 * (h(floor(uv * 14.0)) - 0.5);
	ALBEDO = tint * shade * mix(0.4, 1.0, mortar);
	ROUGHNESS = 0.95;
}"""

var outside: Node3D
var roof: Node3D
var gate_at := Vector3(2.2, 0.0, 60.0)
var _sky_env: Sky

static var _candy_mats := {}
static var _unit_box: BoxMesh
static var _unit_ball: SphereMesh
static var _unit_cyl: CylinderMesh
static var _unit_cone: CylinderMesh


## The sky for the workshop's own environment once there is a hole to see it through.
func sky() -> Sky:
	if _sky_env == null:
		_sky_env = Sky.new()
		_sky_env.sky_material = _shader_mat(SKY)
		_sky_env.process_mode = Sky.PROCESS_MODE_QUALITY
		_sky_env.radiance_size = Sky.RADIANCE_SIZE_32
	return _sky_env


func build_outside(rng: RandomNumberGenerator) -> void:
	outside = Node3D.new()
	outside.name = "Outside"
	outside.visible = false
	add_child(outside)
	var ground := StaticBody3D.new()
	ground.collision_layer = Part.WORLD
	ground.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	cs.shape = shape
	ground.add_child(cs)
	ground.position = Vector3(0, -0.53, 0)
	outside.add_child(ground)
	var snow := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	snow.mesh = pm
	snow.position.y = -0.03
	snow.material_override = _shader_mat(SNOW)
	outside.add_child(snow)
	for i in 16:                   # drifts
		var d := ball(outside, Vector3(rng.randf_range(2.0, 5.0), rng.randf_range(0.5, 1.4), rng.randf_range(1.5, 4.0)),
			Vector3(rng.randf_range(-30, 34), -0.1, rng.randf_range(6, 55)), Color("e8f0ff"))
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 46:                   # pines, kept off the road to the gate
		var x := rng.randf_range(-70, 74)
		var z := rng.randf_range(-40, 90)
		if absf(x - gate_at.x) < 9.0 and z > 3.0:
			continue
		if absf(x) < 8.0 and absf(z) < 7.0:
			continue
		_pine(outside, Vector3(x, 0, z), rng.randf_range(0.8, 1.7))
	_road(outside)
	_gate(outside)
	_pole(outside)
	_roof()


func _road(parent: Node3D) -> void:
	for i in 28:                   # a trodden path of giant footprints, because he is not subtle
		var f := ball(parent, Vector3(0.7, 0.04, 1.1), Vector3(gate_at.x + (-0.9 if i % 2 == 0 else 0.9), -0.02, 6.0 + i * 2.0), Color("aab6d4"))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pine(parent: Node3D, at: Vector3, s: float) -> void:
	var tree := Node3D.new()
	tree.position = at
	tree.scale = Vector3.ONE * s
	parent.add_child(tree)
	cyl(tree, 0.25, 1.2, Vector3(0, 0.6, 0), Color("5a3b22"))
	for k in 4:
		var c := cyl(tree, 1.6 - k * 0.32, 1.5, Vector3(0, 1.4 + k * 0.95, 0), Color("1f5a3a"), 0.0)
		ball(tree, Vector3(1.1 - k * 0.22, 0.28, 1.1 - k * 0.22), Vector3(0, 1.95 + k * 0.95, 0), Color("f4f8ff"))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A candy-cane arch the height of a block of flats, with a sign for the guests.
func _gate(parent: Node3D) -> void:
	var g := Node3D.new()
	g.position = gate_at
	parent.add_child(g)
	var r := 9.0
	var thick := 0.75
	var n := 18
	for i in n:                    # a half ring of striped pieces
		var a0 := PI * float(i) / n
		var a1 := PI * float(i + 1) / n
		var p0 := Vector3(cos(a0) * r, 13.0 + sin(a0) * 6.0, 0)
		var p1 := Vector3(cos(a1) * r, 13.0 + sin(a1) * 6.0, 0)
		_stick(g, p0, p1, thick)
	for sx in [-1.0, 1.0]:
		_stick(g, Vector3(sx * r, 0, 0), Vector3(sx * r, 13.0, 0), thick)
	var sign_ := box(g, Vector3(9.6, 2.0, 0.3), Vector3(0, 6.0, -0.2), Color("5a3b22"))
	var l := Label3D.new()
	l.text = tr("SANTA_SIGN_GATE")
	l.font = Ui.BOLD
	l.font_size = 120
	l.pixel_size = 0.012
	l.modulate = Color("ffe9a8")
	l.outline_size = 0
	l.position = Vector3(0, 0.2, -0.38)
	l.rotation.y = PI
	sign_.add_child(l)
	var l2 := Label3D.new()
	l2.text = tr("SANTA_SIGN_GATE_SMALL")
	l2.font = Ui.TEXT
	l2.font_size = 56
	l2.pixel_size = 0.012
	l2.modulate = Color("f5f0e0")
	l2.position = Vector3(0, -0.6, -0.38)
	l2.rotation.y = PI
	sign_.add_child(l2)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 8.0, -3.0)
	lamp.light_color = Color("ff8a5a")
	lamp.omni_range = 18.0
	lamp.light_energy = 1.2
	g.add_child(lamp)


func _stick(parent: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _get_unit_cyl()
	m.scale = Vector3(r * 2.0, a.distance_to(b) + 0.05, r * 2.0)
	m.material_override = candy()
	parent.add_child(m)
	m.position = (a + b) / 2.0
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pole(parent: Node3D) -> void:
	var p := Node3D.new()
	p.position = Vector3(-16.0, 0, 34.0)
	parent.add_child(p)
	_stick(p, Vector3.ZERO, Vector3(0, 22, 0), 0.8)
	ball(p, Vector3.ONE * 1.4, Vector3(0, 22.4, 0), Color("fafafa"))
	var s := box(p, Vector3(5.4, 1.4, 0.2), Vector3(0, 3.0, -0.9), Color("f5f0e0"))
	var l := Label3D.new()
	l.text = tr("SANTA_SIGN_POLE")
	l.font = Ui.BOLD
	l.font_size = 80
	l.pixel_size = 0.012
	l.modulate = Color("2b2b2b")
	l.position = Vector3(0, 0, -0.12)
	l.rotation.y = PI
	s.add_child(l)


## A roof, a chimney and a sign. Only seen from outside, which is the only way anybody has seen it.
func _roof() -> void:
	roof = Node3D.new()
	roof.visible = false
	add_child(roof)
	var rise := 2.4
	for z in [-1.0, 1.0]:
		var slab := box(roof, Vector3(13.8, 0.25, 5.6), Vector3(0.0, 3.42 + rise / 2.0 + 0.1, z * 2.45), Color("a8161f"))
		slab.rotation.x = -z * atan2(rise, 4.9)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := box_scaled(slab, Vector3(13.6, 0.18, 5.4), Vector3(0, 0.2, 0), Color("f4f8ff"))
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box_scaled(roof, Vector3(1.0, 3.2, 1.0), Vector3(-3.6, 5.2, -1.2), Color("8a3b2b"))
	box_scaled(roof, Vector3(1.2, 0.3, 1.2), Vector3(-3.6, 6.9, -1.2), Color("f4f8ff"))
	for i in 27:                   # the eaves have lights, because someone had a budget once
		var bulb := ball(roof, Vector3(0.12, 0.16, 0.12), Vector3(-6.4 + i * 0.5, 3.35, 4.85), Color("ffd91a") if i % 2 else Color("ff3b4a"), 2.0)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- builders (also the dungeon's)

static func _shader_mat(code: String) -> ShaderMaterial:
	return Toon.shader(code)


static func stone() -> ShaderMaterial:
	return Toon.shader(STONE)


static func _get_unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
	return _unit_box


static func _get_unit_ball() -> SphereMesh:
	if _unit_ball == null:
		_unit_ball = SphereMesh.new()
	return _unit_ball


static func _get_unit_cyl() -> CylinderMesh:
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 14
	return _unit_cyl


static func _get_unit_cone() -> CylinderMesh:
	if _unit_cone == null:
		_unit_cone = CylinderMesh.new()
		_unit_cone.top_radius = 0.0
		_unit_cone.bottom_radius = 0.5
		_unit_cone.height = 1.0
		_unit_cone.radial_segments = 14
	return _unit_cone


static func candy(color := Color(0.82, 0.08, 0.12), stripes := 6.0) -> ShaderMaterial:
	var key := "%x_%d" % [color.to_rgba32(), int(roundf(stripes * 10.0))]
	var m := _candy_mats.get(key) as ShaderMaterial
	if m == null:
		m = Toon.shader(CANDY)
		m.set_shader_parameter(&"a", Vector3(color.r, color.g, color.b))
		m.set_shader_parameter(&"stripes", stripes)
		_candy_mats[key] = m
	return m


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = Toon.mat(color, glow)
	m.position = at
	parent.add_child(m)
	return m


## Shared unit box scaled on the node; use only when no unscaled children will be attached.
static func box_scaled(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _get_unit_box()
	m.scale = size
	m.material_override = Toon.mat(color, glow)
	m.position = at
	parent.add_child(m)
	return m


static func ball(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	return Toon.blob(parent, _get_unit_ball(), size, at, color, glow)


static func cyl(parent: Node3D, radius: float, height: float, at: Vector3, color: Color, top := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if top < 0.0 or is_equal_approx(top, radius):
		m.mesh = _get_unit_cyl()
		m.scale = Vector3(radius * 2.0, height, radius * 2.0)
	elif top == 0.0:
		m.mesh = _get_unit_cone()
		m.scale = Vector3(radius * 2.0, height, radius * 2.0)
	else:
		var c := CylinderMesh.new()
		c.bottom_radius = radius
		c.top_radius = top
		c.height = height
		c.radial_segments = 14
		m.mesh = c
	m.material_override = Toon.mat(color)
	m.position = at
	parent.add_child(m)
	return m


static func label(parent: Node3D, text: String, at: Vector3, size := 48, color := Color("f5f0e0"), yaw := 0.0, bold := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.BOLD if bold else Ui.TEXT
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	l.width = 900
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
