class_name Room
extends Node3D
## The workshop: festive on the surface, office underneath. Builds the fixed things and says where they are.

const HALF := Vector2(6.5, 4.6)    ## half width (x) and depth (z)
const BENCH := Vector3(-0.9, 0.8, -1.1)      ## middle of the bench top
const BENCH_SIZE := Vector2(8.6, 1.3)
const STAND := Vector3(-4.3, 0.8, -1.1)
const TABLE := Vector3(3.0, 0.55, 2.0)       ## wrapping table, low so you can look down on it
const TABLE_SIZE := Vector2(2.6, 2.1)
const BELT := Vector3(-0.6, 0.0, -3.9)
const CHUTE := Vector3(6.5, 1.25, 0.2)
const START := Vector3(-2.6, 0.05, 1.9)
const START_YAW := 0.25           ## sees Gretchen and the punch clock at once

signal arrived(body: Part)

var roll: Machine
var punch_clock: Machine
var button: Machine                ## red, shiny, forbidden
var cocoa: Machine
var fish: Machine
var watched: Node3D                ## Santa's eyes follow this
var chute_mouth := CHUTE + Vector3(-0.35, 0, 0)

var _mood := &"normal"
var _time := 0.0
var _env: Environment
var _sun: DirectionalLight3D
var _lamps: Array[OmniLight3D] = []
var _tubes: StandardMaterial3D
var _bulbs: Array[StandardMaterial3D] = []
var _paper_mat: ShaderMaterial
var _window_mat: ShaderMaterial
var _ball: MeshInstance3D
var _shutter: StaticBody3D
var _pupils: Array[MeshInstance3D] = []
var _santa: Node3D
var _teeth: Array[MeshInstance3D] = []
var _chewing := 0.0
var _cap: MeshInstance3D
var _fish_body: Node3D
var _singing := 0.0


func build() -> void:
	_light()
	var beige := Color("cfc6ae")
	box(Vector3(HALF.x * 2, 0.2, HALF.y * 2), Vector3(0, -0.1, 0), Color("8f8a80"))
	var tiles := _decor(Vector3(HALF.x * 2, 0.01, HALF.y * 2), Vector3(0, 0.004, 0), Color.WHITE)
	tiles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tiles.material_override = Toon.shader("shader_type spatial; varying vec3 p; void vertex() { p = VERTEX; } void fragment() { vec2 g = floor(p.xz / 0.8); float c = mod(g.x + g.y, 2.0); vec2 e = abs(fract(p.xz / 0.8) - 0.5); ALBEDO = mix(vec3(0.5, 0.07, 0.09), vec3(0.78, 0.72, 0.6), c) * (max(e.x, e.y) > 0.485 ? 0.7 : 1.0); ROUGHNESS = 0.25; SPECULAR = 0.6; }")
	for z: float in [-HALF.y, HALF.y]:
		box(Vector3(HALF.x * 2, 3.4, 0.2), Vector3(0, 1.7, z + signf(z) * 0.1), beige)
		_paper(Vector3(HALF.x * 2, 3.4, 0.02), Vector3(0, 1.7, z - signf(z) * 0.005))
		var dado := _decor(Vector3(HALF.x * 2, 0.1, 0.05), Vector3(0, 1.1, z - signf(z) * 0.02), Color("f5f0e0"))
		dado.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(Vector3(0.2, 3.4, HALF.y * 2), Vector3(-HALF.x - 0.1, 1.7, 0), beige)
	_paper(Vector3(0.02, 3.4, HALF.y * 2), Vector3(-HALF.x + 0.005, 1.7, 0))
	# right wall, with a hole for the chute
	box(Vector3(0.2, 3.4, HALF.y + CHUTE.z - 0.85), Vector3(HALF.x + 0.1, 1.7, (-HALF.y + CHUTE.z - 0.85) / 2.0), beige)
	box(Vector3(0.2, 3.4, HALF.y - CHUTE.z - 0.85), Vector3(HALF.x + 0.1, 1.7, (HALF.y + CHUTE.z + 0.85) / 2.0), beige)
	box(Vector3(0.2, 0.55, 1.7), Vector3(HALF.x + 0.1, 0.275, CHUTE.z), beige)
	box(Vector3(0.2, 1.45, 1.7), Vector3(HALF.x + 0.1, 2.675, CHUTE.z), beige)
	for part: Array in [[HALF.y + CHUTE.z - 0.85, (-HALF.y + CHUTE.z - 0.85) / 2.0, 1.7, 3.4], [HALF.y - CHUTE.z - 0.85, (HALF.y + CHUTE.z + 0.85) / 2.0, 1.7, 3.4], [1.7, CHUTE.z, 0.275, 0.55], [1.7, CHUTE.z, 2.675, 1.45]]:
		_paper(Vector3(0.02, part[3], part[0]), Vector3(HALF.x - 0.005, part[2], part[1]))
	box(Vector3(BENCH_SIZE.x, 0.1, BENCH_SIZE.y), BENCH - Vector3(0, 0.05, 0), Color("a8693a"))
	for x: float in [-4.0, 0.0, 4.0]:
		_decor(Vector3(0.1, 0.7, 1.0), Vector3(BENCH.x + x, 0.35, BENCH.z), Color("6e6a63"))
	box(Vector3(0.9, 0.05, 0.3), STAND + Vector3(0, 0.025, 0), Color("e0d6ad"))
	for x: float in [-1.0, 1.0]:   # candy stripe along the bench edge
		for i in 22:
			var stripe := _decor(Vector3(0.2, 0.102, 0.02), Vector3(BENCH.x - 4.1 + i * 0.39, BENCH.y - 0.05, BENCH.z + x * (BENCH_SIZE.y / 2.0)), Color("f5f0e0") if i % 2 else Color("d0202a"))
			stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(Vector3(TABLE_SIZE.x, 0.55, TABLE_SIZE.y), TABLE - Vector3(0, 0.275, 0), Color("2e8b57"))
	var rib_x := _decor(Vector3(0.22, 0.004, TABLE_SIZE.y), TABLE + Vector3(0, 0.003, 0), Color("f2c21a"))
	rib_x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rib_z := _decor(Vector3(TABLE_SIZE.x, 0.004, 0.22), TABLE + Vector3(0, 0.004, 0), Color("f2c21a"))
	rib_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ceiling := box(Vector3(HALF.x * 2, 0.05, HALF.y * 2), Vector3(0, 3.42, 0), Color("b9b5a6"))
	(ceiling.get_child(1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the sun still has to get in
	_chute()
	_grinder()
	_hatch()
	roll = _paper_roll()
	punch_clock = _punch_clock()
	_clutter()
	_festive()
	button = _button()
	cocoa = _cocoa()
	fish = _fish()


## Wallpaper above, candy stripes below.
func _paper(size: Vector3, at: Vector3) -> void:
	if _paper_mat == null:
		_paper_mat = Toon.shader("shader_type spatial; varying vec3 p; void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { float u = p.x + p.z; vec3 c; if (p.y < 1.1) { c = mix(vec3(0.72, 0.13, 0.16), vec3(0.93, 0.89, 0.8), step(0.5, fract((u + p.y * 0.6) * 1.6))); } else { vec2 q = fract(vec2(u, p.y) * 1.7 + vec2(0.0, floor(mod(u * 1.7, 2.0)) * 0.5)) - 0.5; float a = atan(q.y, q.x); float flake = step(length(q), 0.17 * (0.45 + 0.55 * abs(cos(a * 3.0)))); c = mix(vec3(0.36, 0.55, 0.52), vec3(0.47, 0.66, 0.62), flake); } ALBEDO = c; ROUGHNESS = 0.9; }")
	var m := _decor(size, at, Color.WHITE)
	m.material_override = _paper_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func box(size: Vector3, at: Vector3, color: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Part.WORLD
	b.collision_mask = 0
	b.position = at
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.add_child(_mesh_box(size, color))
	add_child(b)
	return b


static func _mesh_box(size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = _mat(color)
	return m


static func _mat(color: Color, glows := 0.0) -> StandardMaterial3D:
	return Toon.mat(color, glows)


func _decor(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var m := _mesh_box(size, color)
	m.position = at
	add_child(m)
	return m


func _cylinder(radius: float, height: float, at: Vector3, color: Color, lying := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 14
	m.mesh = c
	m.material_override = _mat(color)
	m.position = at
	if lying:
		m.rotation.z = PI / 2.0
	add_child(m)
	return m


func sign_text(text_key: String, at: Vector3, yaw: float, size := 40, color := Color("2b2b2b")) -> Label3D:
	var l := Label3D.new()
	l.text = text_key
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 0
	l.font = Ui.TEXT
	l.position = at
	l.rotation.y = yaw
	l.width = 560
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l


func _light() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("1a2240")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 1.6
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.ssao_enabled = true
	_env.ssao_radius = 0.6
	_env.ssao_intensity = 1.6
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.18
	_env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-62, 28, 0)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.6
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 22.0
	add_child(_sun)
	_tubes = Toon.mat(Color("f4faff"), 1.6, true)
	for x: float in [-3.6, 0.0, 3.6]:   # fluorescent tubes
		var tube := _decor(Vector3(1.8, 0.06, 0.2), Vector3(x, 3.2, -0.6), Color.WHITE)
		tube.material_override = _tubes
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for a: Array in [[Vector3(-5.2, 2.6, 2.8), "ff9a3d"], [Vector3(5.2, 2.6, 2.6), "ff5a6e"], [Vector3(0, 2.7, -3.2), "5ad1ff"]]:
		var l := OmniLight3D.new()
		l.position = a[0]
		l.light_color = Color(a[1])
		l.omni_range = 5.5
		l.set_meta(&"color", l.light_color)
		add_child(l)
		_lamps.append(l)
	_ball = Toon.blob(self, SphereMesh.new(), Vector3.ONE * 0.5, Vector3(0.6, 3.9, 1.2), Color("e8eef7"))
	_ball.material_override = Toon.shader("shader_type spatial; void fragment() { vec2 g = fract(UV * vec2(22.0, 11.0)) - 0.5; vec2 c = floor(UV * vec2(22.0, 11.0)); float spark = step(0.8, fract(sin(dot(c, vec2(12.9, 78.2))) * 43758.5 + TIME * 0.4)); ALBEDO = vec3(0.75, 0.8, 0.9) * step(max(abs(g.x), abs(g.y)), 0.44); EMISSION = vec3(0.35) + vec3(1.4) * spark * step(max(abs(g.x), abs(g.y)), 0.44); ROUGHNESS = 0.2; }")
	mood(&"normal")


## normal, disco, blackout or mine.
func mood(m: StringName) -> void:
	_mood = m
	var dark := m != &"normal"
	_env.ambient_light_color = {&"normal": Color("dfe4f5"), &"disco": Color("7a4fd0"), &"blackout": Color("2a3a7a"), &"mine": Color("8a5a3a")}[m]
	_env.ambient_light_energy = {&"normal": 0.36, &"disco": 0.5, &"blackout": 0.3, &"mine": 0.3}[m]
	_sun.light_energy = 0.12 if dark else 0.62
	_sun.light_color = Color("ff9a5a") if m == &"mine" else Color("fff1d8")
	_tubes.emission_energy_multiplier = 0.0 if dark else 1.6
	_tubes.albedo_color = Color("3a3f45") if dark else Color("f4faff")
	for l in _lamps:
		l.light_color = Color("ff7a2a") if m == &"mine" else l.get_meta(&"color")
		l.light_energy = {&"normal": 0.75, &"disco": 1.7, &"blackout": 0.0, &"mine": 1.6}[m]


## Lunch is sacred. Nothing gets into the chute while the shutter is down.
func shut(closed: bool) -> void:
	_shutter.collision_layer = Part.WORLD if closed else 0
	_shutter.visible = true
	var tw := _shutter.create_tween()
	tw.tween_property(_shutter, "position:y", CHUTE.y if closed else CHUTE.y + 1.62, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if not closed:                 # rolled up, it is out of sight
		tw.tween_callback(_shutter.hide)


func chew() -> void:
	_chewing = 0.8


func press() -> void:
	_cap.position.y = 0.02
	_cap.create_tween().tween_property(_cap, "position:y", 0.07, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func sing() -> void:
	_singing = 3.2


func _process(delta: float) -> void:
	_time += delta
	for i in _bulbs.size():        # slow enough to be safe to look at
		var on := (int(_time * 1.2) + i) % 3 != 0 and _mood != &"blackout"
		_bulbs[i].emission_energy_multiplier = 2.6 if on else 0.1
	_ball.position.y = move_toward(_ball.position.y, 2.75 if _mood == &"disco" else 3.9, delta * 2.0)
	_ball.rotation.y = _time * 1.5
	if _mood == &"disco":
		for i in _lamps.size():
			_lamps[i].light_color = Color.from_hsv(fmod(_time * 0.22 + i / 3.0, 1.0), 0.85, 1.0)
			_lamps[i].position.x = [-5.2, 5.2, 0.0][i] + sin(_time * 1.6 + i * 2.0) * 1.5
	_chewing = maxf(0.0, _chewing - delta)
	for i in _teeth.size():
		_teeth[i].position.y = float(_teeth[i].get_meta(&"y")) + (sin(_time * 34.0 + i * PI) * 0.1 if _chewing > 0.0 else sin(_time * 2.0 + i * PI) * 0.015)
	if watched != null:
		var look := _santa.to_local(watched.global_position + Vector3.UP * 1.3).normalized()
		for e in _pupils:
			var rest: Vector3 = e.get_meta(&"rest")
			e.position = rest + Vector3(look.x, look.y, 0) * 0.035
	_singing = maxf(0.0, _singing - delta)
	_fish_body.rotation.y = sin(_time * 13.0) * 0.5 if _singing > 0.0 else 0.0


func _chute() -> void:
	var red := Color("c8232c")
	for z: float in [-0.85, 0.85]:
		_decor(Vector3(0.3, 1.6, 0.12), CHUTE + Vector3(-0.1, 0.0, z), red)
	_decor(Vector3(0.3, 0.12, 1.8), CHUTE + Vector3(-0.1, 0.75, 0), red)
	_decor(Vector3(0.3, 0.12, 1.8), CHUTE + Vector3(-0.1, -0.72, 0), red)
	var dark := _decor(Vector3(0.05, 1.5, 1.7), CHUTE + Vector3(0.9, 0, 0), Color("101014"))
	dark.material_override = _mat(Color("101014"))
	box(Vector3(1.0, 0.1, 1.7), CHUTE + Vector3(0.5, -0.78, 0), Color("3a3a40"))
	box(Vector3(0.1, 1.6, 1.7), CHUTE + Vector3(1.0, 0, 0), Color("101014"))
	for z: float in [-0.9, 0.9]:
		box(Vector3(1.0, 1.6, 0.1), CHUTE + Vector3(0.6, 0, z), Color("1c1c22"))
	box(Vector3(1.0, 0.1, 1.9), CHUTE + Vector3(0.6, 0.8, 0), Color("1c1c22"))
	sign_text(tr("SIGN_CHUTE"), CHUTE + Vector3(-0.1, 1.05, 0), -PI / 2.0, 76, Color("fff6d8")).font = Ui.BOLD
	_shutter = box(Vector3(0.08, 1.5, 1.7), CHUTE + Vector3(-0.02, 1.62, 0), Color("b8bec6"))
	_shutter.collision_layer = 0
	_shutter.visible = false
	for i in 6:
		var slat := _mesh_box(Vector3(0.1, 0.03, 1.7), Color("7c848e"))
		slat.position.y = -0.6 + i * 0.24
		_shutter.add_child(slat)
	var note := sign_text(tr("SIGN_LUNCH"), Vector3(-0.07, 0, 0), -PI / 2.0, 64, Color("d0202a"))
	note.reparent(_shutter, false)
	var mouth := Area3D.new()
	mouth.collision_layer = 0
	mouth.collision_mask = Part.LAYER
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.7, 1.4, 1.6)
	cs.shape = s
	mouth.add_child(cs)
	mouth.position = CHUTE + Vector3(0.45, 0, 0)
	mouth.body_entered.connect(func(b: Node3D) -> void:
		if b is Part:
			arrived.emit((b as Part).root()))
	add_child(mouth)


func _grinder() -> void:
	var at := BELT + Vector3(Conveyor.LENGTH / 2.0 + 0.55, 0, 0)
	box(Vector3(0.5, 1.5, 1.1), at + Vector3(0.3, 0.75, 0), Color("5a5f66"))
	for i in 5:                    # teeth
		var tooth := _cylinder(0.07, 0.22, at + Vector3(-0.02, 1.25 - (i % 2) * 0.28, -0.36 + i * 0.18), Color("f2f2e6"))
		(tooth.mesh as CylinderMesh).top_radius = 0.0
		tooth.rotation.z = PI if i % 2 == 0 else 0.0
		tooth.set_meta(&"y", tooth.position.y)
		_teeth.append(tooth)
	for z: float in [-0.22, 0.22]:
		var eye := _decor(Vector3(0.05, 0.2, 0.2), at + Vector3(0.03, 1.62, z), Color("f7f7f7"))
		eye.name = "GrinderEye"
		_decor(Vector3(0.06, 0.08, 0.08), at + Vector3(0.02, 1.6, z * 0.9), Color("111111"))
	sign_text(tr("SIGN_GRINDER"), at + Vector3(0.0, 2.1, 0), -PI / 2.0, 44, Color("fff6d8"))


func _hatch() -> void:
	var at := BELT + Vector3(-Conveyor.LENGTH / 2.0 + 0.2, 1.95, 0)
	_decor(Vector3(0.8, 0.5, 0.8), at + Vector3(0, 0.25, 0), Color("7d8591"))
	_decor(Vector3(0.7, 0.06, 0.7), at, Color("111111"))


func _paper_roll() -> Machine:
	var m := Machine.new("PROMPT_ROLL", Vector3(2.0, 0.5, 0.5))
	m.position = TABLE + Vector3(0, 1.3, TABLE_SIZE.y / 2.0 + 0.1)       # on the far side and up high: toys must not snag on it or hide it
	add_child(m)
	var r := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.2
	c.bottom_radius = 0.2
	c.height = 1.9
	r.mesh = c
	r.rotation.z = PI / 2.0
	r.material_override = Toon.shader("shader_type spatial; void fragment() { vec3 s = mix(vec3(0.82, 0.08, 0.12), vec3(0.96), step(0.5, fract(UV.y * 12.0 + UV.x * 2.0))); ALBEDO = s; ROUGHNESS = 0.85; }")
	m.add_child(r)
	for x: float in [-1.02, 1.02]:
		_decor(Vector3(0.08, m.position.y, 0.12), Vector3(m.position.x + x, m.position.y / 2.0, m.position.z), Color("6e6a63"))
	return m


func _punch_clock() -> Machine:
	var m := Machine.new("PROMPT_PUNCH", Vector3(0.25, 0.7, 0.5))
	m.position = Vector3(-HALF.x + 0.13, 1.45, -2.3)
	add_child(m)
	m.add_child(_mesh_box(Vector3(0.25, 0.7, 0.5), Color("6b7480")))
	var face := _mesh_box(Vector3(0.02, 0.3, 0.34), Color("fbfbf2"))
	face.position = Vector3(0.13, 0.13, 0)
	m.add_child(face)
	for a: Array in [[0.1, 0.5], [0.14, 2.6]]:
		var hand := _mesh_box(Vector3(0.015, a[0], 0.02), Color("111111"))
		hand.position = Vector3(0.145, 0.13, 0) + Vector3(0, cos(a[1]), sin(a[1])) * a[0] * 0.5
		hand.rotation.x = a[1]
		m.add_child(hand)
	var slot := _mesh_box(Vector3(0.03, 0.04, 0.3), Color("111111"))
	slot.position = Vector3(0.12, -0.16, 0)
	m.add_child(slot)
	sign_text(tr("SIGN_PUNCH"), m.position + Vector3(0.02, 0.62, 0), PI / 2.0, 40, Color("fff6d8"))
	return m


func _clutter() -> void:
	for i in 3:                    # filing cabinets next to candy canes: the whole art direction
		var at := Vector3(-5.9 + i * 0.75, 0.6, 4.2)
		box(Vector3(0.65, 1.2, 0.6), at, Color("8d949c"))
		for d in 3:
			_decor(Vector3(0.5, 0.04, 0.03), at + Vector3(0, -0.35 + d * 0.36, -0.32), Color("50565c"))
	for x: float in [-3.2, 0.6]:
		for s in 7:
			_cylinder(0.07, 0.25, Vector3(x, 0.125 + s * 0.25, 4.35), Color("f5f5f5") if s % 2 else Color("d0202a"))
	_cylinder(0.02, 0.6, Vector3(5.4, 0.5, 4.0), Color("6b4a2b"))   # the office tree, doing its best
	for s in 3:
		var cone := _cylinder(0.5 - s * 0.13, 0.5, Vector3(5.4, 0.75 + s * 0.32, 4.0), Color("3c7a45"))
		(cone.mesh as CylinderMesh).top_radius = 0.0
	sign_text(tr("SIGN_BENCH"), Vector3(-6.42, 1.95, 0.2), PI / 2.0, 34, Color("fff6d8"))


func _festive() -> void:
	for z: float in [-4.5, 4.5]:   # string lights
		for i in 25:
			_bulb(Vector3(-6.0 + i * 0.5, 3.05 - 0.16 * absf(sin(i * 0.62)), z), i)
	for i in 17:
		_bulb(Vector3(-6.4, 3.05 - 0.16 * absf(sin(i * 0.62)), -4.0 + i * 0.5), i)
	for x: float in [-0.2, 5.0]:   # windows on a night nobody here gets to enjoy
		_window(Vector3(x, 2.15, 4.56), 0.0)
	_window(Vector3(-6.46, 2.1, 2.9), PI / 2.0)
	_santa_portrait(Vector3(2.4, 2.3, 4.5))
	for i in 3:
		_kevin_of_the_month(Vector3(-5.85 + i * 0.9, 2.2, 4.53), i)
	_poster(tr("SIGN_DAYS"), Vector3(-2.35, 2.2, 4.53), PI, Vector2(1.1, 0.8), Color("ffe14d"), Color("1a1a1a"))
	_poster(tr("SIGN_MORALE"), Vector3(6.45, 2.15, 2.7), -PI / 2.0, Vector2(1.3, 0.8), Color("ff6f91"), Color.WHITE)
	_poster(tr("SIGN_AURA"), Vector3(6.45, 2.15, -2.2), -PI / 2.0, Vector2(1.4, 0.9), Color("6a3df0"), Color.WHITE)
	_poster(tr("SIGN_HANG"), Vector3(-4.6, 2.35, -4.53), 0.0, Vector2(1.2, 0.8), Color("2e9e4f"), Color.WHITE)
	for a: Array in [[-6.1, 3.5, 0.5], [6.0, 3.3, 0.6], [1.4, 4.35, 0.4], [-2.2, 4.4, 0.35], [6.1, -1.6, 0.45]]:   # snow drifts: the heating is a rumour
		var drift := Toon.blob(self, SphereMesh.new(), Vector3(a[2] * 2.6, a[2], a[2] * 2.0), Vector3(a[0], 0.0, a[1]), Color("f4f8ff"))
		drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bulb(at: Vector3, i: int) -> void:
	if _bulbs.size() < 5:
		_bulbs.append(Toon.mat([Color("ff3b4a"), Color("33e06a"), Color("ffd91a"), Color("3d9bff"), Color("ff7ad1")][_bulbs.size()], 2.0, true))
	var b := Toon.blob(self, SphereMesh.new(), Vector3(0.09, 0.13, 0.09), at, Color.WHITE)
	b.material_override = _bulbs[i % _bulbs.size()] if _bulbs.size() == 5 else _bulbs[-1]
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _window(at: Vector3, yaw: float) -> void:
	if _window_mat == null:
		_window_mat = Toon.shader("shader_type spatial; render_mode unshaded; float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); } void fragment() { vec2 u = fract(UV * vec2(3.0, 2.0)) * vec2(1.5, 1.1); vec3 c = mix(vec3(0.1, 0.14, 0.36), vec3(0.02, 0.03, 0.12), 1.0 - u.y); float w = sin(u.x * 5.0 + TIME * 0.4) * 0.12 + 0.42; c += vec3(0.1, 0.9, 0.5) * smoothstep(0.22, 0.0, abs(u.y - w)) * 0.45; c = mix(c, vec3(1.0, 0.96, 0.8), step(distance(u, vec2(1.15, 0.28)), 0.1)); c = mix(c, vec3(0.85, 0.9, 1.0), step(0.86 + 0.07 * sin(u.x * 4.0), u.y)); for (int i = 0; i < 3; i++) { float k = float(i + 1); vec2 q = vec2(u.x + sin(TIME * 0.5 + k) * 0.05, u.y - TIME * (0.07 + 0.04 * k)) * (5.0 + 2.0 * k); vec2 f = fract(q) - 0.5; float r = h(floor(q) + k * 17.0); c = mix(c, vec3(1.0), step(length(f - (r - 0.5) * 0.6), 0.07) * step(0.4, r)); } ALBEDO = c * 1.1; }")
	var turned := Basis(Vector3.UP, yaw)
	var glass := _decor(Vector3(1.5, 1.1, 0.03), at, Color.WHITE)
	glass.rotation.y = yaw
	glass.material_override = _window_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for b: Array in [[Vector3(1.66, 0.09, 0.08), Vector3(0, 0.58, 0)], [Vector3(1.8, 0.1, 0.16), Vector3(0, -0.59, 0)], [Vector3(0.09, 1.2, 0.08), Vector3(0.78, 0, 0)], [Vector3(0.09, 1.2, 0.08), Vector3(-0.78, 0, 0)], [Vector3(0.05, 1.1, 0.07), Vector3.ZERO], [Vector3(1.5, 0.05, 0.07), Vector3.ZERO]]:
		_decor(b[0], at + turned * (b[1] as Vector3), Color("f5f0e0")).rotation.y = yaw


func _poster(text: String, at: Vector3, yaw: float, size: Vector2, back: Color, ink: Color) -> void:
	var card := _decor(Vector3(size.x, size.y, 0.02), at, back)
	card.rotation.y = yaw
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := sign_text(text, at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.025), yaw, 44, ink)
	l.width = size.x / l.pixel_size * 0.92
	l.font = Ui.BOLD


func _santa_portrait(at: Vector3) -> void:
	_santa = Node3D.new()
	_santa.position = at
	_santa.rotation.y = PI
	add_child(_santa)
	var ball := SphereMesh.new()
	Toon.blob(_santa, BoxMesh.new(), Vector3(1.5, 1.6, 0.06), Vector3(0, 0, -0.02), Color("c9962e"))
	Toon.blob(_santa, BoxMesh.new(), Vector3(1.3, 1.4, 0.03), Vector3(0, 0, 0.01), Color("3b1f2b"))
	Toon.blob(_santa, ball, Vector3(0.95, 0.5, 0.1), Vector3(0, -0.5, 0.03), Color("c81e2a"))
	Toon.blob(_santa, ball, Vector3(0.85, 0.75, 0.12), Vector3(0, -0.17, 0.05), Color("fafafa"))
	Toon.blob(_santa, ball, Vector3(0.6, 0.6, 0.14), Vector3(0, 0.08, 0.06), Color("f2bd9c"))
	Toon.blob(_santa, ball, Vector3(0.72, 0.17, 0.15), Vector3(0, 0.3, 0.07), Color("fafafa"))
	Toon.blob(_santa, ball, Vector3(0.56, 0.42, 0.1), Vector3(0.04, 0.46, 0.04), Color("c81e2a"))
	Toon.blob(_santa, ball, Vector3(0.14, 0.12, 0.12), Vector3(0, 0.02, 0.14), Color("e07060"))
	Toon.blob(_santa, ball, Vector3(0.34, 0.1, 0.08), Vector3(0, -0.1, 0.13), Color("fafafa"))
	for x: float in [-0.13, 0.13]:
		Toon.blob(_santa, ball, Vector3(0.17, 0.17, 0.06), Vector3(x, 0.13, 0.13), Color.WHITE, 0.5)
		var p := Toon.blob(_santa, ball, Vector3(0.07, 0.07, 0.05), Vector3(x, 0.13, 0.16), Color("101010"))
		p.set_meta(&"rest", p.position)
		_pupils.append(p)
	sign_text(tr("SIGN_SANTA"), at + Vector3(0, -0.95, 0), PI, 34, Color("fff6d8"))


## Every month. Without fail.
func _kevin_of_the_month(at: Vector3, i: int) -> void:
	var f := Node3D.new()
	f.position = at
	f.rotation = Vector3(0, PI, [0.03, -0.05, 0.08][i])
	add_child(f)
	Toon.blob(f, BoxMesh.new(), Vector3(0.72, 0.9, 0.04), Vector3.ZERO, Color("7a4a22"))
	Toon.blob(f, BoxMesh.new(), Vector3(0.62, 0.6, 0.03), Vector3(0, 0.1, 0.02), [Color("8fd3ff"), Color("ffc6e0"), Color("c9f29b")][i])
	Kevin.face(f, Vector3(0, 0.08, 0.06), 0.42, 0.25)
	var l := sign_text(tr("SIGN_MONTH"), at + Vector3(0, -0.31, -0.03), PI, 22, Color("ffe9a8"))
	l.width = 190


func _button() -> Machine:
	var m := Machine.new("PROMPT_BUTTON", Vector3(0.5, 0.35, 0.5))
	m.position = Vector3(-5.6, 1.02, 2.95)
	box(Vector3(0.5, 0.9, 0.5), Vector3(-5.6, 0.45, 2.95), Color("ffd21a"))
	for i in 4:
		_decor(Vector3(0.51, 0.09, 0.51), Vector3(-5.6, 0.12 + i * 0.2, 2.95), Color("1a1a1a"))
	add_child(m)
	Toon.blob(m, CylinderMesh.new(), Vector3(0.42, 0.025, 0.42), Vector3(0, -0.09, 0), Color("6b7480"))
	_cap = Toon.blob(m, SphereMesh.new(), Vector3(0.32, 0.26, 0.32), Vector3(0, 0.07, 0), Color("ff1f2e"), 0.5)
	_cap.position.y = 0.07
	var l := sign_text(tr("SIGN_BUTTON"), Vector3(-5.6, 1.55, 2.95), PI / 4.0, 46, Color("ff3b4a"))
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.outline_size = 10
	l.font = Ui.BOLD
	return m


func _cocoa() -> Machine:
	var m := Machine.new("PROMPT_COCOA", Vector3(0.6, 0.9, 0.5))
	m.position = Vector3(-1.45, 1.25, 4.25)
	box(Vector3(0.8, 0.8, 0.6), Vector3(-1.45, 0.4, 4.25), Color("8d949c"))
	add_child(m)
	Toon.blob(m, BoxMesh.new(), Vector3(0.56, 0.8, 0.42), Vector3(0, -0.05, 0), Color("6b3a1f"))
	Toon.blob(m, BoxMesh.new(), Vector3(0.4, 0.28, 0.04), Vector3(0, -0.22, -0.21), Color("1d120c"))
	Toon.blob(m, CylinderMesh.new(), Vector3(0.14, 0.08, 0.14), Vector3(0, -0.3, -0.24), Color("fafafa"))
	Toon.blob(m, SphereMesh.new(), Vector3(0.07, 0.07, 0.07), Vector3(0.18, 0.1, -0.21), Color("33e06a"), 2.0)
	sign_text(tr("SIGN_COCOA"), m.position + Vector3(0, 0.15, -0.24), PI, 34, Color("fff1d8")).width = 130
	return m


func _fish() -> Machine:
	var m := Machine.new("PROMPT_FISH", Vector3(0.2, 0.5, 1.0))
	m.position = Vector3(6.4, 1.35, 2.7)
	add_child(m)
	Toon.blob(m, BoxMesh.new(), Vector3(0.06, 0.46, 1.0), Vector3(0.04, 0, 0), Color("7a4a22"))
	_fish_body = Node3D.new()
	_fish_body.position.x = -0.08
	m.add_child(_fish_body)
	Toon.blob(_fish_body, SphereMesh.new(), Vector3(0.14, 0.26, 0.62), Vector3.ZERO, Color("4fb3a6"))
	Toon.blob(_fish_body, BoxMesh.new(), Vector3(0.04, 0.26, 0.14), Vector3(0, 0, 0.34), Color("2f8378"))
	Toon.blob(_fish_body, SphereMesh.new(), Vector3(0.05, 0.1, 0.1), Vector3(-0.06, 0.04, -0.2), Color.WHITE)
	Toon.blob(_fish_body, SphereMesh.new(), Vector3(0.04, 0.045, 0.045), Vector3(-0.085, 0.03, -0.2), Color("111111"))
	Toon.blob(_fish_body, SphereMesh.new(), Vector3(0.08, 0.07, 0.07), Vector3(-0.01, -0.04, -0.31), Color("e2566a"))
	return m
