# PROTOTYPE - NOT FOR PRODUCTION
# Question: Can we wrap a toy in floppy paper using Jolt SoftBody3D at 60 fps without it glitching?
# Date: 2026-12-18
extends Node3D

const GRAVITY := Vector3(0, -9.8, 0)
const TABLE_TOP := 0.4
const SHEET := Vector2(2.4, 2.0)
const REACH := 3.5
const AIM_CONE_DEG := 10.0
const MOVE_SPEED := 3.0
const MOUSE_SENS := 0.0025
const DRAG_SPEED := 4.0         # a held point of paper never moves faster than this (m/s)
const TAPE_DIST := 0.25
const WORLD_LAYER := 1
const TOY_LAYER := 2
const PLAYER_LAYER := 4
const PAPER_LAYER := 8
const RESOLUTIONS := [12, 20, 30, 40]

var points_per_side := 20
var stiffness := 0.8
var precision := 5
var paper_mass := 0.4
var damping := 0.05
var box_collider := true        # true = the paper collides with a plain box around the train (the exact shape pokes through)

var player: CharacterBody3D
var head: Node3D
var camera: Camera3D
var train: RigidBody3D
var train_shapes := []          # [CollisionShape3D of the train, then the one box]
var paper: SoftBody3D
var held := -1                  # paper point in hand
var held_pos := Vector3.ZERO
var hold_dist := 1.2
var aimed := -1                 # highlighted paper point
var tape := {}                  # point index -> position in train space
var lifting := false
var marker: MeshInstance3D
var hud: Label
var elapsed := 0.0
var sheets := 0
var coverage := 0.0
var tick_ms := 0.0


func _ready() -> void:
	_make_world()
	_make_train()
	_make_player()
	_make_ui()
	new_sheet()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("[spike] start physics_engine=", ProjectSettings.get_setting("physics/3d/physics_engine"))


# ================================================================ scene

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _static_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = WORLD_LAYER
	b.position = pos
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.mesh.size = size
	mi.material_override = _mat(color)
	b.add_child(mi)
	add_child(b)


func _make_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.7)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_static_box(Vector3(14, 0.2, 14), Vector3(0, -0.1, 0), Color(0.45, 0.42, 0.4))
	_static_box(Vector3(3.6, TABLE_TOP, 2.6), Vector3(0, TABLE_TOP / 2.0, 0), Color(0.55, 0.35, 0.2))


func _train_part(mesh: Mesh, shape: Shape3D, xf: Transform3D, color: Color) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	train.add_child(cs)
	train_shapes.append(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.material_override = _mat(color)
	train.add_child(mi)


# the finished train from building-concept, as one solid body
func _make_train() -> void:
	train = RigidBody3D.new()
	train.collision_layer = TOY_LAYER
	train.collision_mask = WORLD_LAYER
	train.mass = 3.8
	train.freeze = true
	train.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	for p in [[Vector3(1.2, 0.25, 0.6), Vector3(0, 0.215, 0), Color(0.85, 0.15, 0.15)],
			[Vector3(0.45, 0.5, 0.5), Vector3(-0.3, 0.59, 0), Color(0.2, 0.4, 0.9)]]:
		var bm := BoxMesh.new()
		bm.size = p[0]
		var bs := BoxShape3D.new()
		bs.size = p[0]
		_train_part(bm, bs, Transform3D(Basis(), p[1]), p[2])
	_train_cylinder(0.08, 0.35, Transform3D(Basis(), Vector3(0.4, 0.515, 0)), Color(0.95, 0.8, 0.1))
	for x in [-0.4, 0.4]:
		for z in [-0.36, 0.36]:
			_train_cylinder(0.16, 0.1, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 0.165, z)), Color(0.15, 0.15, 0.15))
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(1.24, 0.85, 0.86)
	box.position.y = 0.43
	train.add_child(box)
	train_shapes.append(box)
	train.position = Vector3(0, TABLE_TOP + 0.005, 0)
	add_child(train)
	_apply_collider()


func _train_cylinder(r: float, h: float, xf: Transform3D, color: Color) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	_train_part(cm, s, xf, color)


func _apply_collider() -> void:
	for i in train_shapes.size():
		train_shapes[i].disabled = (i < train_shapes.size() - 1) == box_collider


func _make_player() -> void:
	player = CharacterBody3D.new()
	player.collision_layer = PLAYER_LAYER
	player.collision_mask = WORLD_LAYER
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	cs.shape.radius = 0.3
	cs.shape.height = 1.3
	cs.position.y = 0.65
	player.add_child(cs)
	head = Node3D.new()
	head.position.y = 1.45
	player.add_child(head)
	camera = Camera3D.new()
	head.add_child(camera)
	player.position = Vector3(0, 0.05, 2.3)
	head.rotation.x = -0.35
	add_child(player)
	camera.current = true


func _make_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	cl.add_child(hud)
	marker = MeshInstance3D.new()   # highlights the bit of paper you would grab
	marker.mesh = SphereMesh.new()
	marker.mesh.radius = 0.035
	marker.mesh.height = 0.07
	var m := _mat(Color(1.0, 0.85, 0.2))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	marker.material_override = m
	add_child(marker)


# ================================================================ paper

func new_sheet() -> void:
	if paper != null:
		remove_child(paper)
		paper.queue_free()
	held = -1
	aimed = -1
	tape.clear()
	sheets += 1
	var mesh := PlaneMesh.new()
	mesh.size = SHEET
	mesh.subdivide_width = points_per_side - 2
	mesh.subdivide_depth = points_per_side - 2
	paper = SoftBody3D.new()
	paper.mesh = mesh
	paper.collision_layer = PAPER_LAYER
	paper.collision_mask = WORLD_LAYER | TOY_LAYER
	paper.total_mass = paper_mass
	paper.linear_stiffness = stiffness
	paper.damping_coefficient = damping
	paper.simulation_precision = precision
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled; void fragment() { vec3 stripes = mix(vec3(0.8, 0.1, 0.12), vec3(0.95), step(0.5, fract((UV.x + UV.y) * 8.0))); ALBEDO = FRONT_FACING ? stripes : vec3(0.85, 0.8, 0.7); ROUGHNESS = 0.9; }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	paper.material_override = mat
	paper.position = train.position + Vector3(0, 1.1, 0)
	add_child(paper)
	print("[spike] t=%.1f sheet %d: %dx%d points, precision %d, stiffness %.2f, %s collider" % [elapsed, sheets,
			points_per_side, points_per_side, precision, stiffness, "box" if box_collider else "train"])


func point_count() -> int:
	return points_per_side * points_per_side


func point(i: int) -> Vector3:
	return paper.get_point_transform(i)


func _pin(i: int, on: bool) -> void:
	paper.set_point_pinned(i, on)


func _move(i: int, pos: Vector3) -> void:
	PhysicsServer3D.soft_body_move_point(paper.get_physics_rid(), i, pos)


func grab(i: int) -> void:
	tape.erase(i)
	held = i
	held_pos = point(i)
	hold_dist = clampf(camera.global_position.distance_to(held_pos), 0.6, REACH)
	_pin(i, true)


func release() -> void:
	if held >= 0:
		_pin(held, false)
	held = -1


# tape the held bit of paper to the train: it stays where it is, stuck to the toy
func tape_held() -> bool:
	if held < 0:
		return false
	var local := train.global_transform.affine_inverse() * held_pos
	var c := local.clamp(Vector3(-0.62, 0.0, -0.43), Vector3(0.62, 0.85, 0.43))
	if c.distance_to(local) > TAPE_DIST:
		return false
	tape[held] = local
	held = -1
	print("[spike] t=%.1f taped (%d bits), wrapped %d%%" % [elapsed, tape.size(), int(coverage * 100)])
	return true


func _update_paper(delta: float) -> void:
	for i in tape:
		_move(i, train.global_transform * tape[i])
	if held >= 0:
		var want := camera.global_position - camera.global_basis.z * hold_dist
		want.y = maxf(want.y, TABLE_TOP + 0.02 if absf(want.x) < 1.8 and absf(want.z) < 1.3 else 0.02)
		held_pos = held_pos.move_toward(want, DRAG_SPEED * delta)
		_move(held, held_pos)


func _find_point() -> int:
	var from := camera.global_position
	var fwd := -camera.global_basis.z
	var best := -1
	var best_score := INF
	for i in point_count():
		var to := point(i) - from
		var d := to.length()
		var a := fwd.angle_to(to)
		if d < REACH and a < deg_to_rad(AIM_CONE_DEG):
			var score := a * 4.0 + d * 0.5   # near the middle of the view, and on the near side
			if score < best_score:
				best_score = score
				best = i
	return best


# share of the train's bounding box (top and 4 sides) that has paper within 15 cm
func measure_coverage() -> float:
	var pts := PackedVector3Array()
	var inv := train.global_transform.affine_inverse()
	for i in point_count():
		pts.append(inv * point(i))
	var hit := 0
	var total := 0
	for face in [[Vector3(0, 0.85, 0), Vector3(0.55, 0, 0), Vector3(0, 0, 0.38)],
			[Vector3(0, 0.43, 0.43), Vector3(0.55, 0, 0), Vector3(0, 0.36, 0)], [Vector3(0, 0.43, -0.43), Vector3(0.55, 0, 0), Vector3(0, 0.36, 0)],
			[Vector3(0.62, 0.43, 0), Vector3(0, 0, 0.38), Vector3(0, 0.36, 0)], [Vector3(-0.62, 0.43, 0), Vector3(0, 0, 0.38), Vector3(0, 0.36, 0)]]:
		for u in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for v in [-1.0, 0.0, 1.0]:
				total += 1
				var s: Vector3 = face[0] + face[1] * u + face[2] * v
				for p in pts:
					if p.distance_squared_to(s) < 0.0225:
						hit += 1
						break
	return float(hit) / total


# ================================================================ input + loop

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * MOUSE_SENS, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if held >= 0:
					release()
				elif aimed >= 0:
					grab(aimed)
			MOUSE_BUTTON_WHEEL_UP:
				hold_dist = clampf(hold_dist + 0.1, 0.6, REACH)
			MOUSE_BUTTON_WHEEL_DOWN:
				hold_dist = clampf(hold_dist - 0.1, 0.6, REACH)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_G:
				tape_held()
			KEY_E:
				lifting = not lifting
				print("[spike] t=%.1f lift=%s" % [elapsed, lifting])
			KEY_T:
				new_sheet()
			KEY_1, KEY_2, KEY_3, KEY_4:
				points_per_side = RESOLUTIONS[event.physical_keycode - KEY_1]
				new_sheet()
			KEY_B:
				box_collider = not box_collider
				_apply_collider()
				new_sheet()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	elapsed += delta
	if not player.is_on_floor():
		player.velocity += GRAVITY * delta
	var d := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	d = (player.transform.basis * d).normalized() * MOVE_SPEED
	player.velocity.x = d.x
	player.velocity.z = d.z
	player.move_and_slide()
	# E lifts the whole present and turns it slowly, to see whether the paper keeps up
	var lift_y := TABLE_TOP + (0.7 if lifting else 0.005)
	train.position.y = move_toward(train.position.y, lift_y, 1.0 * delta)
	if lifting:
		train.rotation.y += 0.8 * delta
	_update_paper(delta)
	if Engine.get_physics_frames() % 15 == 0:
		coverage = measure_coverage()


func _process(delta: float) -> void:
	aimed = _find_point() if held < 0 else -1
	marker.visible = aimed >= 0 or held >= 0
	if marker.visible:
		marker.global_position = point(aimed if held < 0 else held)
	tick_ms = lerpf(tick_ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.05)
	hud.text = "%d fps   frame %.1f ms   physics %.1f ms   paper %dx%d   collides with: %s   taped: %d   WRAPPED: %d%%\n" % [
			Engine.get_frames_per_second(), delta * 1000.0, tick_ms, points_per_side, points_per_side,
			"box" if box_collider else "train", tape.size(), int(coverage * 100)] \
			+ "LMB grab/let go of paper   Scroll nearer/farther   G tape it down   E lift the present   T new sheet   1-4 paper detail   B collider"
