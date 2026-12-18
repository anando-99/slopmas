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
var chute_mouth := CHUTE + Vector3(-0.35, 0, 0)


func build() -> void:
	_light()
	var beige := Color("cfc6ae")
	box(Vector3(HALF.x * 2, 0.2, HALF.y * 2), Vector3(0, -0.1, 0), Color("8f8a80"))
	for i in 12:                   # carpet tiles, the saddest pattern there is
		_decor(Vector3(1.0, 0.01, 1.0), Vector3(-5.5 + (i * 3) % 12, 0.005, -3.5 + (i * 5) % 8), Color("857f74"))
	for z: float in [-HALF.y, HALF.y]:
		box(Vector3(HALF.x * 2, 3.4, 0.2), Vector3(0, 1.7, z + signf(z) * 0.1), beige)
		_decor(Vector3(HALF.x * 2, 0.25, 0.04), Vector3(0, 1.0, z - signf(z) * 0.02), Color("b3262b"))
	box(Vector3(0.2, 3.4, HALF.y * 2), Vector3(-HALF.x - 0.1, 1.7, 0), beige)
	# right wall, with a hole for the chute
	box(Vector3(0.2, 3.4, HALF.y + CHUTE.z - 0.85), Vector3(HALF.x + 0.1, 1.7, (-HALF.y + CHUTE.z - 0.85) / 2.0), beige)
	box(Vector3(0.2, 3.4, HALF.y - CHUTE.z - 0.85), Vector3(HALF.x + 0.1, 1.7, (HALF.y + CHUTE.z + 0.85) / 2.0), beige)
	box(Vector3(0.2, 0.55, 1.7), Vector3(HALF.x + 0.1, 0.275, CHUTE.z), beige)
	box(Vector3(0.2, 1.45, 1.7), Vector3(HALF.x + 0.1, 2.675, CHUTE.z), beige)
	box(Vector3(BENCH_SIZE.x, 0.1, BENCH_SIZE.y), BENCH - Vector3(0, 0.05, 0), Color("a8693a"))
	for x: float in [-4.0, 0.0, 4.0]:
		_decor(Vector3(0.1, 0.7, 1.0), Vector3(BENCH.x + x, 0.35, BENCH.z), Color("6e6a63"))
	box(Vector3(0.9, 0.05, 0.3), STAND + Vector3(0, 0.025, 0), Color("e0d6ad"))
	box(Vector3(TABLE_SIZE.x, 0.55, TABLE_SIZE.y), TABLE - Vector3(0, 0.275, 0), Color("2e8b57"))
	var ceiling := _decor(Vector3(HALF.x * 2, 0.05, HALF.y * 2), Vector3(0, 3.42, 0), Color("dedbd0"))
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the sun still has to get in
	_chute()
	_grinder()
	_hatch()
	roll = _paper_roll()
	punch_clock = _punch_clock()
	_clutter()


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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	if glows > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glows
	return mat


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
	l.position = at
	l.rotation.y = yaw
	l.width = 560
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a3247")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8ecf2")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 28, 0)
	sun.light_color = Color("fff4e0")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)
	for x: float in [-3.6, 0.0, 3.6]:   # fluorescent tubes
		var tube := _decor(Vector3(1.8, 0.06, 0.2), Vector3(x, 3.2, -0.6), Color.WHITE)
		tube.material_override = _mat(Color("f4faff"), 1.6)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	sign_text(tr("SIGN_CHUTE"), CHUTE + Vector3(-0.28, 1.1, 0), -PI / 2.0, 64, Color("c8232c"))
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
	for z: float in [-0.22, 0.22]:
		var eye := _decor(Vector3(0.05, 0.2, 0.2), at + Vector3(0.03, 1.62, z), Color("f7f7f7"))
		eye.name = "GrinderEye"
		_decor(Vector3(0.06, 0.08, 0.08), at + Vector3(0.02, 1.6, z * 0.9), Color("111111"))
	sign_text(tr("SIGN_GRINDER"), at + Vector3(0.0, 2.1, 0), -PI / 2.0, 44)


func _hatch() -> void:
	var at := BELT + Vector3(-Conveyor.LENGTH / 2.0 + 0.2, 1.95, 0)
	_decor(Vector3(0.8, 0.5, 0.8), at + Vector3(0, 0.25, 0), Color("7d8591"))
	_decor(Vector3(0.7, 0.06, 0.7), at, Color("111111"))


func _paper_roll() -> Machine:
	var m := Machine.new("PROMPT_ROLL", Vector3(2.0, 0.5, 0.5))
	m.position = TABLE + Vector3(0, 0.75, -TABLE_SIZE.y / 2.0 - 0.1)
	add_child(m)
	var r := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.2
	c.bottom_radius = 0.2
	c.height = 1.9
	r.mesh = c
	r.rotation.z = PI / 2.0
	var sh := Shader.new()
	sh.code = "shader_type spatial; void fragment() { vec3 s = mix(vec3(0.82, 0.08, 0.12), vec3(0.96), step(0.5, fract(UV.y * 12.0 + UV.x * 2.0))); ALBEDO = s; ROUGHNESS = 0.85; }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	r.material_override = mat
	m.add_child(r)
	for x: float in [-1.02, 1.02]:
		_decor(Vector3(0.08, 1.3, 0.12), Vector3(m.position.x + x, 0.65, m.position.z), Color("6e6a63"))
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
	sign_text(tr("SIGN_PUNCH"), m.position + Vector3(0.02, 0.62, 0), PI / 2.0, 40)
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
	sign_text(tr("SIGN_DAYS"), Vector3(-1.3, 2.2, 4.5), PI, 48)
	sign_text(tr("SIGN_MORALE"), Vector3(2.8, 2.2, 4.5), PI, 48)
	sign_text(tr("SIGN_BENCH"), Vector3(-6.42, 1.9, 0.2), PI / 2.0, 34)
	for i in 26:                   # paper chain of warning triangles
		var f := _decor(Vector3(0.3, 0.2, 0.02), Vector3(-6.2 + i * 0.5, 3.0 - 0.12 * absf(sin(i * 0.8)), -4.55), [Color("d0202a"), Color("2e8b57"), Color("f2c21a")][i % 3])
		f.rotation.z = sin(i * 1.7) * 0.2
