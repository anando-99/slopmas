class_name MoonFlight
extends Node3D
## The way to the Moon as seen from a box: the North Pole launch yard and its tube, clouds, the Earth falling away, stars,
## absurd company, and a Moon that grows and opens its mouth. A film: `pose(t)` says where the box is, `update(t)` runs the set.

signal moment(id: StringName)

var duration := 0.0
var ending := Vector3.ZERO         ## where the box ends up, in flight space
var env: Environment
var _t: Dictionary
var gentle := false              ## reduced motion: no spinning, cuts instead
var _count := 3.5
var _tube := 1.3
var _fly := 14.0
var _path := PackedVector3Array()
var _dirs := PackedVector3Array()
var _step := 1.0 / 30.0
var _sky: ShaderMaterial
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _yard: Node3D
var _earth: Node3D
var _air: MeshInstance3D
var _moon: Node3D
var _moon_mouth: Node3D
var _kev_arm: Node3D
var _moon_at := Vector3.ZERO
var _aurora: Array[MeshInstance3D] = []
var _clouds: Node3D
var _comp: Array[Dictionary] = []
var _board: Label3D
var _fired := {}
var _mute := false
var _time := 0.0
var _waves: Array[Node3D] = []
var _wave_arms: Array[Node3D] = []
var _earth_c := Vector3.ZERO
var _rocket_flame: Node3D
var _cam := Vector3.ZERO

static var _cloud_mat: StandardMaterial3D


func build(tuning: Dictionary) -> void:
	_t = tuning
	_count = float(_t.count_time)
	_tube = float(_t.tube_time)
	_fly = float(_t.flight_time)
	duration = _count + _tube + _fly
	_make_path()
	_make_sky()
	_make_yard()
	_make_earth()
	_make_moon()
	_make_clouds()
	_make_company()
	_sun = DirectionalLight3D.new()
	_sun.light_energy = 1.35
	_sun.light_color = Color("fff0d8")
	_sun.rotation_degrees = Vector3(-38, 150, 0)
	_sun.shadow_enabled = false
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.light_energy = 0.35
	_fill.light_color = Color("6a8cff")
	_fill.rotation_degrees = Vector3(50, -30, 0)
	_fill.shadow_enabled = false
	add_child(_fill)
	update(0.0)


# ---------------------------------------------------------------- the path

func _make_path() -> void:
	var up := deg_to_rad(float(_t.tube_angle))
	var a0 := Vector3(0, sin(up), cos(up))
	var base := Vector3(0, 1.4, -1.6) + a0 * 1.1
	var muzzle := Vector3(0, 1.4, -1.6) + a0 * 14.4
	var toward_moon := Vector3(0, 0.95, 0.31).normalized()
	var n := int(duration / _step) + 2
	var p := base
	var v := float(_t.speed_start)
	for i in n:
		var ft := i * _step
		var d := a0
		if ft < _count:
			p = base
		elif ft < _count + _tube:
			var u := (ft - _count) / _tube
			p = base.lerp(muzzle, u * u)
		else:
			var tau := ft - _count - _tube
			d = a0.slerp(toward_moon, smoothstep(0.0, 6.0, tau)).normalized()
			if tau - _step < 0.0:
				p = muzzle
			v = float(_t.speed_start) * exp(float(_t.speed_growth) * tau)
			p += d * v * _step
		_path.append(p)
		_dirs.append(d)
	ending = _path[_path.size() - 1]
	_moon_at = ending + _dirs[_dirs.size() - 1] * (float(_t.moon_radius) + float(_t.moon_gap))
	_earth_c = Vector3(0, -float(_t.earth_radius) * 1.02, 0)


func position_at(ft: float) -> Vector3:
	var f := clampf(ft / _step, 0.0, _path.size() - 1.001)
	var i := int(f)
	return _path[i].lerp(_path[i + 1], f - i)


func _dir_at(ft: float) -> Vector3:
	return _dirs[clampi(int(ft / _step), 0, _dirs.size() - 1)]


## Where the box is and which way it faces at film time `ft`, in this node's space.
func pose(ft: float) -> Transform3D:
	var at := position_at(ft)
	var tau := ft - _count - _tube
	var fwd := _dir_at(ft)
	var back := (_earth_c - at).normalized()
	var moon := (_moon_at - at).normalized()
	var look := fwd
	var up := Vector3.UP
	if tau > float(_t.look_back_at) and tau < float(_t.look_forward_at) + float(_t.turn_time):
		# the box turns over to face the Earth, then turns back to face the Moon
		var k := smoothstep(float(_t.look_back_at), float(_t.look_back_at) + float(_t.turn_time), tau)
		var k2 := smoothstep(float(_t.look_forward_at), float(_t.look_forward_at) + float(_t.turn_time), tau)
		if gentle:
			k = 1.0 if tau > float(_t.look_back_at) + float(_t.turn_time) * 0.5 else 0.0
			k2 = 1.0 if tau > float(_t.look_forward_at) + float(_t.turn_time) * 0.5 else 0.0
		var a := Basis.looking_at(fwd, Vector3.UP)
		var b := Basis.looking_at(back, -a.y)
		var c := Basis.looking_at(moon, Vector3.UP)
		var mid := a.slerp(b, k)
		var bas := mid.slerp(c, k2)
		return Transform3D(bas.orthonormalized(), at)
	if tau >= float(_t.look_forward_at) + float(_t.turn_time):
		look = moon
	return Transform3D(Basis.looking_at(look, up), at)


## True at the moments the film cuts, when nobody wants the box to spin.
func cut_points() -> Array[float]:
	var out: Array[float] = []
	for k: String in ["look_back_at", "look_forward_at"]:
		out.append(_count + _tube + float(_t[k]) + float(_t.turn_time) * 0.5)
	return out


# ---------------------------------------------------------------- the set

func _make_sky() -> void:
	var sky := Sky.new()
	_sky = Toon.shader("""shader_type sky;
uniform float space = 0.0;
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.6);
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 night = mix(vec3(0.08, 0.1, 0.22), vec3(0.015, 0.02, 0.07), pow(h, 0.5));
	vec3 c = mix(night, vec3(0.0, 0.0, 0.015), space);
	float stars = 0.0;
	for (int k = 0; k < 2; k++) {
		float scale = k == 0 ? 130.0 : 55.0;
		vec3 g = d * scale;
		vec3 id = floor(g);
		float r = hash(id + float(k) * 7.0);
		vec3 off = vec3(hash(id + 1.0), hash(id + 2.0), hash(id + 3.0));
		float dist = length(fract(g) - off);
		float on = step(k == 0 ? 0.965 : 0.985, r);
		float sz = (k == 0 ? 0.11 : 0.2);
		stars += on * smoothstep(sz, 0.0, dist) * (0.55 + 0.45 * sin(TIME * (0.4 + r * 1.2) + r * 40.0));
	}
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	c += vec3(1.0, 0.95, 0.8) * (smoothstep(0.9993, 0.9997, sd) * 1.5 + pow(sd, 160.0) * 0.25);
	COLOR = c + vec3(stars) * mix(0.55, 1.0, space);
}""")
	sky.sky_material = _sky as Material
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7f8ccf")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2


func _make_yard() -> void:
	_yard = MoonKit.model("launch_yard")
	add_child(_yard)
	# a candy-striped tube: see from the inside
	var board := MoonKit.part(_yard, "glow_board")
	_board = MoonKit.text3d(_yard, "", Vector3(0, 10.6, 5.3), 150, Color("fff2c0"), 0.012)
	_board.rotation.y = PI
	var sign_at := Vector3(4.5, 2.6, 5.15)
	var sign := MoonKit.text3d(_yard, tr("MOON_SIGN_POLE"), sign_at, 48, Ui.INK, 0.0042, true)
	sign.outline_size = 0
	sign.rotation.y = PI
	var g := Gretchen.new()
	g.name = "YardGretchen"
	g.position = Vector3(-4.0, 3.1, 6.2)
	g.rotation.y = PI
	g.scale = Vector3.ONE * 1.5
	_yard.add_child(g)
	MoonKit.text3d(_yard, tr("MOON_SIGN_SEND"), Vector3(-4.0, 1.5, 6.3), 40, Color.WHITE, 0.0045).rotation.y = PI
	# the aurora: slow green curtains
	for i in 3:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(520, 220)
		m.mesh = q
		m.material_override = Toon.shader("""shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform float fade = 1.0;
uniform float seed = 0.0;
void fragment() {
	float w = sin(UV.x * 9.0 + TIME * 0.35 + seed) * 0.5 + sin(UV.x * 21.0 - TIME * 0.5 + seed * 2.0) * 0.25;
	float v = smoothstep(0.0, 0.3 + 0.15 * w, UV.y) * smoothstep(1.0, 0.35, UV.y);
	vec3 c = mix(vec3(0.15, 1.0, 0.55), vec3(0.65, 0.3, 1.0), UV.y);
	ALBEDO = c;
	ALPHA = v * 0.16 * fade * (0.6 + 0.4 * sin(UV.x * 5.0 + TIME * 0.2));
}""")
		m.material_override.set_shader_parameter(&"seed", float(i) * 1.7)
		m.position = Vector3((i - 1) * 220.0, 190.0 + i * 15.0, 340.0 + i * 70.0)
		m.rotation.y = PI + (i - 1) * 0.35
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_aurora.append(m)
	# everyone came to wave at the top of the tube
	var muzzle := Vector3(0, 1.4, -1.6) + Vector3(0, sin(deg_to_rad(float(_t.tube_angle))), cos(deg_to_rad(float(_t.tube_angle)))) * 15.2
	for i in 7:
		var e := _elf(i)
		var a := TAU * i / 7.0
		_yard.add_child(e)
		e.position = muzzle + Vector3(cos(a) * 3.4, 0.4, sin(a) * 3.4)
		e.look_at(_yard.to_global(muzzle + Vector3(0, -2.0, 0)), Vector3.UP)
		_waves.append(e)
		_wave_arms.append(e.get_node("arm") as Node3D)


## A little elf: green, hatted, sees you off.
func _elf(i: int) -> Node3D:
	var e := Node3D.new()
	var ball := SphereMesh.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	Toon.blob(e, ball, Vector3(0.45, 0.5, 0.4), Vector3(0, 0.45, 0), Color("3fae49") if i % 2 == 0 else Color("2f7fd0"))
	Toon.blob(e, ball, Vector3(0.36, 0.34, 0.34), Vector3(0, 0.95, 0), Color("f6c9a0"))
	Toon.blob(e, cone, Vector3(0.34, 0.45, 0.34), Vector3(0, 1.3, 0), Color("d0202a"))
	Toon.blob(e, ball, Vector3(0.1, 0.1, 0.1), Vector3(0, 1.55, 0), Color.WHITE)
	for s: float in [-1.0, 1.0]:
		Toon.blob(e, ball, Vector3(0.07, 0.07, 0.04), Vector3(s * 0.1, 0.98, 0.3), Color.WHITE)
	var arm := Node3D.new()
	arm.position = Vector3(0.3, 0.7, 0)
	arm.name = "arm"
	e.add_child(arm)
	Toon.blob(arm, ball, Vector3(0.09, 0.3, 0.09), Vector3(0.05, 0.25, 0), Color("3fae49"))
	Toon.blob(arm, ball, Vector3(0.11, 0.11, 0.11), Vector3(0.08, 0.5, 0), Color("f2c21a"))
	e.scale = Vector3.ONE * 1.6
	return e


func _make_earth() -> void:
	var r := float(_t.earth_radius)
	_earth = MoonKit.model("earth")
	_earth.position = _earth_c
	_earth.scale = Vector3.ONE * r
	_earth.rotation_degrees = Vector3(-90, 180, 0)
	add_child(_earth)
	_air = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 48
	s.rings = 24
	_air.mesh = s
	_air.material_override = Toon.shader("""shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;
void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); ALBEDO = vec3(0.35, 0.6, 1.0); ALPHA = f * 0.9; }""")
	_air.position = _earth_c
	_air.scale = Vector3.ONE * r * 1.06
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_air)


func _make_moon() -> void:
	_moon = MoonKit.model("moon_ball")
	var r := float(_t.moon_radius)
	_moon.scale = Vector3.ONE * r
	add_child(_moon)
	_moon.position = _moon_at
	_moon.look_at(to_global(_moon_at + _dirs[_dirs.size() - 1]), Vector3.UP)
	_moon_mouth = MoonKit.part(_moon, "mouth")


func _make_clouds() -> void:
	_clouds = Node3D.new()
	add_child(_clouds)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var sp := Toon.unit_sphere()
	if _cloud_mat == null:
		_cloud_mat = Toon.mat(Color("e4eaf8"), 0.25)
	for i in 46:
		var tau := rng.randf_range(0.5, 3.4)
		var at := position_at(_count + _tube + tau)
		var side := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
		at += side * rng.randf_range(70.0, 330.0)
		for k in 3:
			var m := MeshInstance3D.new()
			m.mesh = sp
			m.material_override = _cloud_mat
			var rad := rng.randf_range(40.0, 110.0)
			m.scale = Vector3(rad, rad * 0.55, rad)
			m.position = at + Vector3(rng.randf_range(-70, 70), rng.randf_range(-12, 12), rng.randf_range(-70, 70))
			_clouds.add_child(m)


## Things that come along for the ride: drift past in the box's frame at the given film times.
func _company(id: StringName, node: Node3D, t0: float, t1: float, from: Vector3, to: Vector3, spin := 0.0, yaw := 0.0) -> void:
	add_child(node)
	node.visible = false
	_comp.append({"id": id, "node": node, "t0": t0, "t1": t1, "from": from, "to": to, "spin": spin, "yaw": yaw})


func _make_company() -> void:
	var tau0 := _count + _tube
	var ducks := Node3D.new()
	for i in 7:
		var d := Node3D.new()
		var ball := SphereMesh.new()
		Toon.blob(d, ball, Vector3(0.5, 0.42, 0.55), Vector3.ZERO, Color("ffd21a"))
		Toon.blob(d, ball, Vector3(0.3, 0.3, 0.3), Vector3(0, 0.45, -0.3), Color("ffd21a"))
		Toon.blob(d, BoxMesh.new(), Vector3(0.22, 0.07, 0.2), Vector3(0, 0.42, -0.55), Color("ff7a00"))
		d.position = Vector3(i * 2.2 - 6.6, sin(i * 1.9) * 1.8, cos(i * 2.7) * 2.0)
		d.rotation = Vector3(i * 0.6, i * 1.1, i * 0.4)
		d.scale = Vector3.ONE * 1.5
		ducks.add_child(d)
	_company(&"ducks", ducks, tau0 + 3.2, tau0 + 6.2, Vector3(-30, -10, -50), Vector3(24, 8, -44), 0.6)
	var sleigh := MoonKit.model("sleigh")
	MoonKit.text3d(sleigh, tr("MOON_SLEIGH_GPS"), Vector3(0, 2.6, 0), 60, Color("7dffb0"), 0.01)
	MoonKit.text3d(sleigh, tr("MOON_SLEIGH_SIGN"), Vector3(0, 3.8, 0), 50, Color.WHITE, 0.009)
	sleigh.scale = Vector3.ONE * 2.2
	_company(&"sleigh", sleigh, tau0 + float(_t.look_back_at) + 0.6, tau0 + float(_t.look_back_at) + 4.2, Vector3(-34, 4, -38), Vector3(10, -3, -30), 0.35, 0.7)
	var sat := MoonKit.model("satellite")
	var ad_at := MoonKit.part(sat, "ad_at")
	var ad := MoonKit.text3d(sat, tr("MOON_AD_SAT"), (ad_at.position if ad_at != null else Vector3(0, 2.6, -0.9)) + Vector3(0, 0, 0.0), 66, Color("ffe14d"), 0.0075)
	ad.width = 560
	sat.scale = Vector3.ONE * 2.2
	_company(&"satellite", sat, tau0 + float(_t.look_back_at) + 3.4, tau0 + float(_t.look_back_at) + 7.2, Vector3(32, 8, -62), Vector3(-6, 4, -42), 0.2, -0.4)
	var kev := MoonKit.model("kevin_rocket")
	MoonKit.text3d(kev, tr("MOON_KEVIN_HI"), Vector3(0, 3.6, -0.4), 90, Color.WHITE, 0.012)
	kev.rotation_degrees = Vector3(0, 0, 0)
	kev.scale = Vector3.ONE * 2.2
	_kev_arm = MoonKit.part(kev, "arm")
	_company(&"kevin", kev, tau0 + float(_t.look_back_at) + 5.4, tau0 + float(_t.look_back_at) + 8.6, Vector3(40, -6, -30), Vector3(-24, 10, -20), 0.0)
	var gifts := Node3D.new()
	for i in 6:
		var g := MoonKit.model("giftie", {"paper": [Color("2a8b57"), Color("3d8bff"), Color("f2c21a"), Color("ff7ad1"), Color("d0202a"), Color("9a5be0")][i]})
		g.position = Vector3(i * 2.0 - 5.0, sin(i * 2.1) * 1.6, -abs(i - 2.5) * 0.8)
		g.rotation = Vector3(0, PI, sin(i) * 0.5)
		gifts.add_child(g)
	_company(&"gifts", gifts, tau0 + float(_t.look_forward_at) - 0.2, tau0 + float(_t.look_forward_at) + 4.2, Vector3(-4, 2, -50), Vector3(2, -1, -24), 0.15)


# ---------------------------------------------------------------- running it

## Set everything to film time `ft`. `cam` is the camera's world position, for things that look at it.
func update(ft: float, cam := Vector3.ZERO) -> void:
	_time = ft
	var at := position_at(ft)
	_cam = to_global(at)
	var tau := ft - _count - _tube
	_sky.set_shader_parameter(&"space", smoothstep(1500.0, 12000.0, at.y))
	_sky.set_shader_parameter(&"sun_dir", _sun.global_basis * Vector3.BACK if is_instance_valid(_sun) else Vector3(0.4, 0.5, 0.6))
	for m in _aurora:
		(m.material_override as ShaderMaterial).set_shader_parameter(&"fade", 1.0 - smoothstep(200.0, 2500.0, at.y))
	if _board != null:
		var left := ceili(_count - ft)
		_board.text = "T-%d" % left if ft < _count else (tr("MOON_BOARD_GO") if ft < _count + _tube + 1.0 else "")
	var basis := pose(ft).basis
	for c: Dictionary in _comp:
		var n: Node3D = c.node
		var live := ft >= float(c.t0) and ft <= float(c.t1)
		n.visible = live
		if live:
			var u := (ft - float(c.t0)) / (float(c.t1) - float(c.t0))
			var rel: Vector3 = (c.from as Vector3).lerp(c.to, smoothstep(0.0, 1.0, u)) * 0.62
			n.position = at + basis * rel
			# facing the box, a little turned, rocking gently
			n.basis = basis * Basis(Vector3.UP, float(c.yaw)) * Basis(Vector3.BACK, sin(ft * float(c.spin) * 2.0) * 0.3)
	# waving elves, a waving Kevin, eyes that follow the box
	for i in _waves.size():
		_wave_arms[i].rotation.z = -1.9 + sin(ft * 7.0 + _waves[i].position.x) * 0.5
	if _kev_arm != null:
		for c: Dictionary in _comp:
			if c.id == &"kevin" and (c.node as Node3D).visible:
				_kev_arm.rotation.z = sin(ft * 9.0) * 0.6
				break
	for c: Dictionary in _comp:
		if c.id == &"gifts" and (c.node as Node3D).visible:
			for g in (c.node as Node3D).get_children():
				MoonKit.look_eyes(g as Node3D, to_global(at))
	# the moon's face
	var near := clampf(inverse_lerp(float(_t.look_forward_at) + float(_t.turn_time), _fly, tau), 0.0, 1.0)
	MoonKit.look_eyes(_moon, to_global(at), 0.16)
	if _moon_mouth != null:
		var open := smoothstep(0.62, 0.95, near)
		_moon_mouth.scale = Vector3(1.0 + open * 0.5, 1.0 + open * 3.0, 1.0 + open * 1.5)
	# one-shot moments, for sound and captions
	for k: Array in [[&"count", 0.0], [&"count_2", 1.0], [&"count_1", 2.0], [&"count_0", _count - 0.5], [&"launch", _count], [&"exit_tube", _count + _tube], [&"sleigh", _count + _tube + float(_t.look_back_at) + 0.8],
			[&"satellite", _count + _tube + float(_t.look_back_at) + 3.8], [&"kevin", _count + _tube + float(_t.look_back_at) + 6.2],
			[&"gifts", _count + _tube + float(_t.look_forward_at) + 0.8], [&"moon", _count + _tube + float(_t.look_forward_at) + 3.0], [&"gulp", duration - 0.7]]:
		if ft >= float(k[1]) and not _fired.has(k[0]):
			_fired[k[0]] = true
			if not _mute:
				moment.emit(k[0])


func reset(silent := false) -> void:
	_fired.clear()
	_mute = silent
	update(0.0)
	_mute = false


## Return trip: from the Moon's face back towards the Earth. `u` runs 0 to 1.
func home_pose(u: float) -> Transform3D:
	var from := _moon_at - (_moon_at - ending).normalized() * (float(_t.moon_radius) * 1.15)
	var to := _earth_c + (ending - _earth_c).normalized() * float(_t.earth_radius) * 1.4
	var at := from.lerp(to, u * u)
	var toward := (to - from).normalized()
	var look_back := (_moon_at - at).normalized()
	var k := smoothstep(0.35, 0.65, u) if not gentle else (1.0 if u > 0.5 else 0.0)
	var a := Basis.looking_at(look_back, Vector3.UP)
	var b := Basis.looking_at((_earth_c - at).normalized(), Vector3.RIGHT)
	return Transform3D(a.slerp(b, k).orthonormalized(), at)


## Return trip bookkeeping: the Moon's mouth shuts and its eyes follow the box away.
func update_home(u: float) -> void:
	var at := home_pose(u).origin
	MoonKit.look_eyes(_moon, to_global(at), 0.16)
	if _moon_mouth != null:
		_moon_mouth.scale = Vector3.ONE
	_sky.set_shader_parameter(&"space", 1.0 - smoothstep(0.7, 1.0, u))
