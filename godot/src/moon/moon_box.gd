class_name MoonBox
extends Node3D
## The inside of the box you are in: dark cardboard, light through a slit, air holes, a lid you lift by holding the use button.
## The camera lives here. Whoever flies the box sets this node's transform.

const LID_OPEN := 52.0             ## degrees at the front edge
const SPEED_UP := 4.5              ## lid lift per second
const SPEED_DOWN := 9.0
const PEEK_PITCH := 0.45
const EYE := Vector3(0, 0.74, 0.18)

var camera: Camera3D
var peek := 0.0                    ## 0 shut, 1 as far as it goes
var forced := false                ## lid held open (landing)
var want := false                  ## the player is holding the button
var shut_for := 0.0                ## seconds the lid is held down (taped)
var look := Vector2.ZERO           ## yaw and pitch of the head, radians, kept in a small range
var _lid: Node3D
var _mats: Array[ShaderMaterial] = []
var _shaft: ShaderMaterial
var _fx: Dictionary
var _t := 0.0
var _shake := 0.0
var _model: Node3D
var _visitors: Array = []


func build(fx: Dictionary) -> void:
	_fx = fx
	_model = MoonKit.model("box_inside")
	add_child(_model)
	_lid = MoonKit.part(_model, "lid")
	for n: String in ["inside", "lid"]:
		var mi := MoonKit.part(_model, n) as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var old := mi.get_surface_override_material(i) as BaseMaterial3D
			var m := Toon.shader("""shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 base = vec3(0.3, 0.2, 0.12);
uniform vec3 origin = vec3(0.0);
uniform float open = 0.0;
varying vec3 p;
void vertex() { p = VERTEX + origin; }
void fragment() {
	float front = exp(-abs(p.z + 0.65) * 1.8);
	float top = smoothstep(0.3, 1.1, p.y);
	float g = front * top + open * 0.5 * (0.35 + 0.65 * top);
	vec3 c = base * (0.05 + 0.9 * g) + vec3(1.0, 0.82, 0.45) * g * 0.05;
	c *= 0.93 + 0.07 * sin(p.y * 80.0 + p.x * 4.0);
	ALBEDO = c;
}""")
			m.set_shader_parameter(&"base", Vector3(old.albedo_color.srgb_to_linear().r, old.albedo_color.srgb_to_linear().g, old.albedo_color.srgb_to_linear().b))
			m.set_shader_parameter(&"origin", _lid.position if n == "lid" else Vector3.ZERO)
			mi.set_surface_override_material(i, m)
			_mats.append(m)
	# a wedge of light falling from the slit, and dust in it
	var wedge := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.5)
	wedge.mesh = q
	_shaft = Toon.shader("""shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform float amount = 0.3;
void fragment() { ALBEDO = vec3(1.0, 0.86, 0.5); ALPHA = pow(1.0 - UV.y, 1.6) * amount * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x); }""")
	wedge.material_override = _shaft
	wedge.position = Vector3(0, 0.55, -0.4)
	wedge.rotation_degrees = Vector3(-52, 0, 0)
	wedge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wedge)
	if not _fx.reduced_motion:
		var dust := CPUParticles3D.new()
		var dm := QuadMesh.new()
		dm.size = Vector2(0.012, 0.012)
		dm.material = MoonKit.flat(Color("ffe9a8"))
		dust.mesh = dm
		dust.amount = 26
		dust.lifetime = 5.0
		dust.preprocess = 4.0
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		dust.emission_box_extents = Vector3(0.5, 0.3, 0.25)
		dust.position = Vector3(0, 0.7, -0.35)
		dust.gravity = Vector3(0, -0.02, 0)
		dust.initial_velocity_max = 0.04
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dust)
	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.03
	camera.far = 60000.0
	camera.position = EYE
	add_child(camera)


## Put the box where the film says. It is tipped nose down so that the gap under the lid is centred on what you are meant to see.
func place(xf: Transform3D) -> void:
	global_transform = xf * Transform3D(Basis(Vector3.RIGHT, -PEEK_PITCH), Vector3.ZERO)


func bump(power: float) -> void:
	if not _fx.reduced_motion:
		_shake = maxf(_shake, power)


## The lid slams, whoever is looking.
func slam(seconds: float) -> void:
	shut_for = seconds
	peek = minf(peek, 0.5)


## Reset box state so a cached MoonBox can be reused cleanly across shifts.
func reset() -> void:
	peek = 0.0
	forced = false
	want = false
	shut_for = 0.0
	look = Vector2.ZERO
	_shake = 0.0
	for v: Variant in _visitors:
		if is_instance_valid(v):
			(v as Node).queue_free()
	_visitors.clear()
	for c in get_children():
		if c is Gretchen:
			c.queue_free()


func _process(delta: float) -> void:
	_t += delta
	shut_for = maxf(0.0, shut_for - delta)
	var goal := 1.0 if (want or forced) and shut_for <= 0.0 else 0.0
	peek = move_toward(peek, goal, (SPEED_UP if goal > peek else SPEED_DOWN) * delta)
	_shake = maxf(0.0, _shake - delta * 2.5)
	if _lid != null:
		_lid.rotation.x = deg_to_rad(LID_OPEN) * peek + (sin(_t * 31.0) * 0.012 * _shake if _shake > 0.0 else 0.0)
	var lift := 0.2 * peek
	var jolt := Vector3(sin(_t * 61.0), cos(_t * 53.0), 0.0) * 0.035 * _shake
	camera.position = EYE + Vector3(0, lift, 0) + jolt
	camera.rotation = Vector3(PEEK_PITCH * peek + look.y, look.x, 0.0)
	for m in _mats:
		m.set_shader_parameter(&"open", peek)
	_shaft.set_shader_parameter(&"amount", 0.16 + 0.3 * peek)
	for i in range(_visitors.size() - 1, -1, -1):
		if not is_instance_valid(_visitors[i]):
			_visitors.remove_at(i)


## Something outside, right at the gap: shows up for `seconds`, looking in. `file` is a model; `at` is in the box's space.
func visitor(file: String, at: Vector3, size: float, seconds: float, tint := {}) -> Node3D:
	var v := MoonKit.model(file, tint)
	add_child(v)
	v.position = at
	v.scale = Vector3.ONE * 0.01
	v.look_at(to_global(camera.position), Vector3.UP)
	v.rotate_object_local(Vector3.UP, PI if file == "kevin_bits" or file == "giftie" or file == "goose" else 0.0)
	_visitors.append(v)
	var tw := v.create_tween()
	tw.tween_property(v, "scale", Vector3.ONE * size, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(0.0, seconds - 0.5))
	tw.tween_property(v, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(v.queue_free)
	return v
