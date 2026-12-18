# PROTOTYPE - NOT FOR PRODUCTION
# Question: Do imperfectly built wind-up toys come alive in ways that are funny AND understandable?
#   (first-time player: build + run 3 trains in 10 min, 2+ out-loud reactions,
#    can say why a bad run went wrong in 2 of 3)
# Date: 2026-12-17
extends Node3D

# --- tuning: the F1 panel edits these live ---
var float_stiffness := 150.0   # spring pulling the floated part to its hold point (N/m)
var float_damping := 12.0      # damping on that spring (N per m/s)
var rot_stiffness := 20.0      # how firmly the part keeps the orientation you gave it
var motor_torque := 0.6        # wind-up torque per wheel at full wind (N*m)
var top_spin := 15.0           # wheels stop gaining spin above this (rad/s)
var wind_time := 6.0           # seconds a full wind lasts (torque runs down linearly)
var crooked_keep := 1.0        # 1 = a wheel keeps all the tilt it had when it snapped, 0 = snaps straight
var weight_mult := 1.0
var assist_rate := 150.0       # how fast a wheel near its socket turns itself straight (deg/s), 0 = off

const GRAVITY := Vector3(0, -9.8, 0)
const GRAB_RANGE := 3.0
const AIM_CONE_DEG := 8.0       # no crosshair, so near misses still pick the closest part
const DROP_DIST := 2.5          # the magic slips if the part lags this far behind its hold point
const MAX_FORCE := 300.0
const SNAP_DIST := 0.2
const ASSIST_DIST := 0.6        # a floated wheel this close to a free socket starts lining itself up
const SNAP_ALIGN := 0.7         # cab/chimney: part-up . chassis-up needed (about 45 degrees)
const WHEEL_ALIGN := 0.87       # wheel: |wheel-axis . socket-axis| needed (30 degrees: rushed = crooked)
const STAND_HEIGHT := 0.05      # lifts a bare chassis so wheels fit; finished wheels lift it clear again
const THROW_SPEED := 7.0
const MOVE_SPEED := 3.5
const MOUSE_SENS := 0.0025
const ROT_SENS := 0.006
const SETTLE_TIME := 1.5

const BENCH_LEN := 20.0
const BENCH_X := 2.6            # bench centre: runs from x=-7.4 to x=12.6

const WORLD_LAYER := 1
const PART_LAYER := 2
const PLAYER_LAYER := 4

var player: CharacterBody3D
var head: Node3D
var camera: Camera3D
var held: RigidBody3D = null
var target: RigidBody3D = null  # the highlighted toy or part: exactly what click and E act on
var highlight_mat: ShaderMaterial
var held_rel := Basis()         # held part's orientation relative to the camera
var hold_dist := 1.2
var arms := []                  # [{shoulder, hand, arm_mesh, hand_mesh, sparkles, pos, vel, side}]
var arm_style := "wiggle"       # or "flail"
var hud: Label
var banner: Label
var banner_until := 0.0
var panel: PanelContainer
var elapsed := 0.0
var kit_slot := Vector3(-5.2, 0.0, -2.0)   # near the bench end, so you can walk round to the far side
var kits_spawned := 0
var stats := {"runs": 0, "snaps": 0, "glue": 0, "throws": 0, "slips": 0, "flips": 0, "fell_off": 0}


func _ready() -> void:
	_make_input()
	_make_world()
	_make_player()
	_make_arms()
	_make_ui()
	# outline: the mesh again, pushed out from its centre and inside out (pushing along normals splits at hard edges)
	var outline := Shader.new()
	outline.code = "shader_type spatial; render_mode unshaded, cull_front; void vertex() { VERTEX += normalize(VERTEX) * 0.035; } void fragment() { ALBEDO = vec3(1.0, 0.85, 0.2); }"
	highlight_mat = ShaderMaterial.new()
	highlight_mat.shader = outline
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.9, 0.4, 0.3)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	highlight_mat.next_pass = glow
	_spawn_kit()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("[proto] start physics_engine=", ProjectSettings.get_setting("physics/3d/physics_engine"))


# ================================================================ input

func _add_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _make_input() -> void:
	_add_key(&"move_forward", KEY_W)
	_add_key(&"move_back", KEY_S)
	_add_key(&"move_left", KEY_A)
	_add_key(&"move_right", KEY_D)
	_add_key(&"glue", KEY_G)
	_add_key(&"wind", KEY_E)
	_add_key(&"new_kit", KEY_T)
	_add_key(&"tune", KEY_F1)
	_add_key(&"arm_style", KEY_F2)
	_add_key(&"free_mouse", KEY_ESCAPE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if held != null and Input.is_physical_key_pressed(KEY_R):
			# R + mouse turns the floated part instead of the view
			held_rel = Basis(Vector3.UP, event.relative.x * ROT_SENS) \
					* Basis(Vector3.RIGHT, event.relative.y * ROT_SENS) * held_rel
		else:
			player.rotate_y(-event.relative.x * MOUSE_SENS)
			head.rotation.x = clampf(head.rotation.x - event.relative.y * MOUSE_SENS, -1.4, 1.4)
	elif event is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.pressed and not panel.visible:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if not event.pressed:
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if held == null:
					_try_grab()
				else:
					_release()
			MOUSE_BUTTON_RIGHT:
				_throw()
			MOUSE_BUTTON_WHEEL_UP:
				hold_dist = clampf(hold_dist + 0.1, 0.6, 2.5)
			MOUSE_BUTTON_WHEEL_DOWN:
				hold_dist = clampf(hold_dist - 0.1, 0.6, 2.5)
	elif event.is_action_pressed(&"glue"):
		_glue()
	elif event.is_action_pressed(&"wind"):
		_wind_target()
	elif event.is_action_pressed(&"new_kit"):
		_spawn_kit()
	elif event.is_action_pressed(&"arm_style"):
		arm_style = "flail" if arm_style == "wiggle" else "wiggle"
		_flash("Arms: %s" % arm_style, 1.0)
		print("[proto] arm_style=", arm_style)
	elif event.is_action_pressed(&"tune"):
		panel.visible = not panel.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"free_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ================================================================ world

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _static_box(size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = WORLD_LAYER
	b.collision_mask = 0
	b.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _mat(color)
	b.add_child(mi)
	add_child(b)
	return b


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
	_static_box(Vector3(BENCH_LEN + 4.0, 0.2, 14), Vector3(BENCH_X, -0.1, 0), Color(0.45, 0.42, 0.4))       # floor
	_static_box(Vector3(BENCH_LEN, 0.9, 1.4), Vector3(BENCH_X, 0.45, -2.0), Color(0.55, 0.35, 0.2))   # long bench (runway)
	# stand: narrower than the gap between the wheels
	_static_box(Vector3(0.9, STAND_HEIGHT, 0.3), kit_slot + Vector3(0, 0.9 + STAND_HEIGHT / 2.0, 0), Color(0.8, 0.75, 0.6))
	var half := BENCH_LEN / 2.0 + 2.0
	for w in [[Vector3(half * 2, 1.5, 0.2), Vector3(BENCH_X, 0.75, -7)], [Vector3(half * 2, 1.5, 0.2), Vector3(BENCH_X, 0.75, 7)],
			[Vector3(0.2, 1.5, 14), Vector3(BENCH_X - half, 0.75, 0)], [Vector3(0.2, 1.5, 14), Vector3(BENCH_X + half, 0.75, 0)]]:
		_static_box(w[0], w[1], Color(0.7, 0.7, 0.68))


func _make_player() -> void:
	player = CharacterBody3D.new()
	player.collision_layer = PLAYER_LAYER
	player.collision_mask = WORLD_LAYER
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.3
	cs.shape = cap
	cs.position.y = 0.65
	player.add_child(cs)
	head = Node3D.new()
	head.position.y = 1.2
	player.add_child(head)
	camera = Camera3D.new()
	camera.fov = 75.0
	head.add_child(camera)
	player.position = Vector3(kit_slot.x + 0.2, 0.05, 0.2)
	add_child(player)
	camera.current = true


func _move_player(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity += GRAVITY * delta
	var input_dir := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var dir := (player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	player.velocity.x = dir.x * MOVE_SPEED
	player.velocity.z = dir.z * MOVE_SPEED
	player.move_and_slide()


# ================================================================ parts

func _part_mesh(kind: String) -> Mesh:
	match kind:
		"chassis":
			var m1 := BoxMesh.new()
			m1.size = Vector3(1.2, 0.25, 0.6)
			return m1
		"cab":
			var m2 := BoxMesh.new()
			m2.size = Vector3(0.45, 0.5, 0.5)
			return m2
		"chimney":
			var m3 := CylinderMesh.new()
			m3.top_radius = 0.08
			m3.bottom_radius = 0.08
			m3.height = 0.35
			return m3
		_:
			var m4 := CylinderMesh.new()   # wheel: axis along local Y
			m4.top_radius = 0.16
			m4.bottom_radius = 0.16
			m4.height = 0.1
			m4.radial_segments = 10        # low-poly, and you can see it spin
			return m4


func _part_shape(kind: String) -> Shape3D:
	match kind:
		"chassis":
			var s1 := BoxShape3D.new()
			s1.size = Vector3(1.2, 0.25, 0.6)
			return s1
		"cab":
			var s2 := BoxShape3D.new()
			s2.size = Vector3(0.45, 0.5, 0.5)
			return s2
		"chimney":
			var s3 := CylinderShape3D.new()
			s3.radius = 0.08
			s3.height = 0.35
			return s3
		_:
			var s4 := CylinderShape3D.new()
			s4.radius = 0.16
			s4.height = 0.1
			return s4


func _make_part(kind: String, color: Color, base_mass: float, pos: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = PART_LAYER
	body.collision_mask = WORLD_LAYER | PART_LAYER
	body.contact_monitor = true
	body.max_contacts_reported = 8
	body.add_to_group(&"part")
	var cs := CollisionShape3D.new()
	cs.shape = _part_shape(kind)
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _part_mesh(kind)
	mi.material_override = _mat(color)
	body.add_child(mi)
	if kind == "wheel":
		var pm := PhysicsMaterial.new()
		pm.friction = 1.2
		body.physics_material_override = pm
		var stripe := MeshInstance3D.new()   # white stripe so spinning is visible
		var sb := BoxMesh.new()
		sb.size = Vector3(0.3, 0.104, 0.04)
		stripe.mesh = sb
		stripe.set_meta("no_highlight", true)
		stripe.material_override = _mat(Color(1, 1, 1))
		body.add_child(stripe)
	body.set_meta("types", {kind: 1})
	body.set_meta("count", 1)
	body.set_meta("base_mass", base_mass)
	body.set_meta("bodged", false)
	body.set_meta("hinged_to", null)
	body.set_meta("wind_left", 0.0)
	body.mass = base_mass * weight_mult
	body.position = pos
	add_child(body)
	return body


func _add_socket(body: RigidBody3D, accepts: String, local_pos: Vector3, local_basis: Basis) -> void:
	var m := Marker3D.new()
	m.transform = Transform3D(local_basis, local_pos)
	m.set_meta("accepts", accepts)
	m.set_meta("occupied", false)
	m.add_to_group(&"socket")
	var ghost := MeshInstance3D.new()
	ghost.mesh = _part_mesh(accepts)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.25)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true   # far-side outlines show through the chassis
	ghost.material_override = mat
	m.add_child(ghost)
	body.add_child(m)


func _clear_kit() -> void:
	held = null
	target = null
	for group in [&"wheel_joint", &"part"]:
		for n in get_tree().get_nodes_in_group(group):
			n.get_parent().remove_child(n)   # out of the world now, so the new kit does not spawn inside it
			n.queue_free()


func _spawn_kit() -> void:
	_clear_kit()
	var slot := kit_slot
	kits_spawned += 1
	var top := 0.9
	var chassis := _make_part("chassis", Color(0.85, 0.15, 0.15), 1.5, slot + Vector3(0, top + STAND_HEIGHT + 0.126, 0))
	_add_socket(chassis, "cab", Vector3(-0.3, 0.375, 0), Basis())
	_add_socket(chassis, "chimney", Vector3(0.4, 0.3, 0), Basis())
	# wheel sockets: socket local Y = wheel axle, pointing out of the chassis side
	for x in [-0.4, 0.4]:
		_add_socket(chassis, "wheel", Vector3(x, -0.05, 0.36), Basis(Vector3.RIGHT, PI / 2.0))
		_add_socket(chassis, "wheel", Vector3(x, -0.05, -0.36), Basis(Vector3.RIGHT, -PI / 2.0))
	# loose parts wait behind the chassis: clear of the wheel sockets and of the runway
	var pile := slot + Vector3(-1.05, top, 0)
	_make_part("cab", Color(0.2, 0.4, 0.9), 0.8, pile + Vector3(0, 0.26, -0.3))
	_make_part("chimney", Color(0.95, 0.8, 0.1), 0.3, pile + Vector3(-0.45, 0.18, -0.3))
	for i in 4:
		_make_part("wheel", Color(0.15, 0.15, 0.15), 0.3, pile + Vector3(0.1 - i * 0.36, 0.06, 0.35))
	print("[proto] t=%.1f new kit %d" % [elapsed, kits_spawned])


func _root_of(body: RigidBody3D) -> RigidBody3D:
	var h = (body.get_meta("hinged_to") if body.has_meta("hinged_to") else null)
	if h != null and is_instance_valid(h):
		return h
	return body


func _hinged_wheels(root: RigidBody3D) -> Array:
	var out := []
	for b in get_tree().get_nodes_in_group(&"part"):
		var h = (b.get_meta("hinged_to") if b.has_meta("hinged_to") else null)
		if h != null and is_instance_valid(h) and h == root:
			out.append(b)
	return out


# merge `from` into `into` (one rigid body afterwards, relative placement kept)
func _merge(into: RigidBody3D, from: RigidBody3D, proper: bool) -> void:
	# keep wheel joints valid: always merge INTO the body that has the chassis
	if from.get_meta("types").has("chassis") and not into.get_meta("types").has("chassis"):
		var tmp := into
		into = from
		from = tmp
	# a hinged wheel being merged becomes rigid: remove its joint
	for b in [into, from]:
		if (b.get_meta("hinged_to") if b.has_meta("hinged_to") else null) != null:
			var j = b.get_meta("joint")
			if j != null and is_instance_valid(j):
				j.queue_free()
			b.set_meta("hinged_to", null)
	for c in from.get_children():
		if c is Node3D:
			c.reparent(into, true)
	var ti: Dictionary = into.get_meta("types")
	var tf: Dictionary = from.get_meta("types")
	for k in tf:
		ti[k] = ti.get(k, 0) + tf[k]
	into.set_meta("count", into.get_meta("count") + from.get_meta("count"))
	if not proper or from.get_meta("bodged"):
		into.set_meta("bodged", true)
	into.set_meta("base_mass", into.get_meta("base_mass") + from.get_meta("base_mass"))
	into.mass = into.get_meta("base_mass") * weight_mult
	# wheels hinged to `from` (two chassis glued together) now hang off `into`
	for w in _hinged_wheels(from):
		w.set_meta("hinged_to", into)
		var j2: HingeJoint3D = w.get_meta("joint")
		j2.node_a = j2.get_path_to(into)
	if held == from:
		held = into
		held_rel = camera.global_basis.inverse() * into.global_basis
	from.remove_from_group(&"part")
	from.queue_free()


func _attach_wheel(chassis_body: RigidBody3D, wheel: RigidBody3D, sock: Marker3D) -> void:
	var sock_axis := sock.global_basis.y.normalized()
	var wheel_axis := wheel.global_basis.y.normalized()
	if wheel_axis.dot(sock_axis) < 0.0:
		wheel_axis = -wheel_axis
	# keep some or all of the tilt the wheel had when it arrived: crooked wheels make crooked trains
	var axis := sock_axis.lerp(wheel_axis, crooked_keep).normalized()
	var turn := Quaternion(wheel.global_basis.y.normalized(), axis if wheel.global_basis.y.dot(axis) >= 0.0 else -axis)
	wheel.global_transform = Transform3D(Basis(turn) * wheel.global_basis, sock.global_position)
	wheel.linear_velocity = chassis_body.linear_velocity
	wheel.angular_velocity = Vector3.ZERO
	wheel.angular_damp = 1.5   # axle drag: the toy rolls to a stop when the spring runs out
	# HingeJoint3D spins around its own local Z: build a frame whose Z is the axle
	var z := axis
	var x := z.cross(Vector3.UP)
	if x.length() < 0.1:
		x = z.cross(Vector3.FORWARD)
	x = x.normalized()
	var y := z.cross(x).normalized()
	var joint := HingeJoint3D.new()
	add_child(joint)
	joint.global_transform = Transform3D(Basis(x, y, z), sock.global_position)
	joint.node_a = joint.get_path_to(chassis_body)
	joint.node_b = joint.get_path_to(wheel)
	joint.add_to_group(&"wheel_joint")
	wheel.set_meta("hinged_to", chassis_body)
	wheel.set_meta("joint", joint)
	wheel.set_meta("axle_tilt_deg", rad_to_deg(sock_axis.angle_to(axis)))
	if held == wheel:
		held = null


# a floated wheel near a free socket turns itself towards the right way round. It snaps as soon as
# it is close enough, so waiting a beat gives a straight wheel and rushing gives a crooked one.
func _assist_wheel(delta: float) -> void:
	if held == null or assist_rate <= 0.0 or Input.is_physical_key_pressed(KEY_R):
		return
	if held.get_meta("count") != 1 or not held.get_meta("types").has("wheel"):
		return
	var best: Marker3D = null
	var best_d := ASSIST_DIST
	for s in get_tree().get_nodes_in_group(&"socket"):
		if s.get_meta("occupied") or s.get_meta("accepts") != "wheel":
			continue
		var d: float = held.global_position.distance_to(s.global_position)
		if d < best_d:
			best_d = d
			best = s
	if best == null:
		return
	var want := (camera.global_basis * held_rel).orthonormalized()
	var from := want.y
	var to := best.global_basis.y.normalized()
	if from.dot(to) < 0.0:
		to = -to
	var angle := from.angle_to(to)
	if angle < 0.001:
		return
	var turn := Basis(from.cross(to).normalized(), minf(angle, deg_to_rad(assist_rate) * delta))
	held_rel = (camera.global_basis.inverse() * turn * want).orthonormalized()


func _check_sockets() -> void:
	for s in get_tree().get_nodes_in_group(&"socket"):
		var sock := s as Marker3D
		if sock.get_meta("occupied"):
			continue
		var owner_body := sock.get_parent() as RigidBody3D
		var want: String = sock.get_meta("accepts")
		for b in get_tree().get_nodes_in_group(&"part"):
			var body := b as RigidBody3D
			if body == owner_body or body.is_queued_for_deletion() or (body.get_meta("hinged_to") if body.has_meta("hinged_to") else null) != null:
				continue
			if body.get_meta("count") != 1 or not body.get_meta("types").has(want):
				continue
			if body.global_position.distance_to(sock.global_position) > SNAP_DIST:
				continue
			if want == "wheel":
				if absf(body.global_basis.y.dot(sock.global_basis.y)) < WHEEL_ALIGN:
					continue
				sock.set_meta("occupied", true)
				sock.get_child(0).visible = false
				_attach_wheel(owner_body, body, sock)
				print("[proto] t=%.1f wheel on, axle tilt %.0f deg" % [elapsed, body.get_meta("axle_tilt_deg")])
				_flash("*clack* wheel on", 0.6)
			else:
				if body.global_basis.y.dot(sock.global_basis.y) < SNAP_ALIGN:
					continue
				body.global_transform = sock.global_transform
				sock.set_meta("occupied", true)
				sock.get_child(0).visible = false
				_merge(owner_body, body, true)
				print("[proto] t=%.1f snap %s" % [elapsed, want])
				_flash("*click*", 0.6)
			stats.snaps += 1
			break


func _glue() -> void:
	if held == null or not is_instance_valid(held):
		_flash("Hold a part against another one, then press G", 1.2)
		return
	_glue_body(held)


func _glue_body(body: RigidBody3D) -> void:
	for other in body.get_colliding_bodies():
		if other is RigidBody3D and other.is_in_group(&"part") and other != body:
			_merge(body, other, false)
			stats.glue += 1
			print("[proto] t=%.1f glue" % elapsed)
			_flash("GLUED! (it won't spin now)", 1.0)
			return
	_flash("Nothing touching to glue", 1.0)


func _cleanup_fallen() -> void:
	for b in get_tree().get_nodes_in_group(&"part"):
		var body := b as RigidBody3D
		if body.global_position.y < -3.0:
			body.global_position = Vector3(0, 2.0, -1.5)
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO


# ================================================================ elf-magic handling

# the part in the middle of the view, else the closest one within AIM_CONE_DEG of it
func _find_target() -> RigidBody3D:
	var from := camera.global_position
	var fwd := -camera.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * GRAB_RANGE, PART_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider is RigidBody3D:
		return _root_of(hit.collider)   # aiming at a hinged wheel means the whole toy
	var best: RigidBody3D = null
	var best_angle := deg_to_rad(AIM_CONE_DEG)
	for b in get_tree().get_nodes_in_group(&"part"):
		var to: Vector3 = b.global_position - from
		if to.length() < GRAB_RANGE and fwd.angle_to(to) < best_angle:
			best_angle = fwd.angle_to(to)
			best = _root_of(b)
	return best


func _update_target() -> void:
	var now := _find_target() if held == null else null   # a floating part already has the sparkles
	if now == target:
		return
	_set_highlight(target, false)
	target = now
	_set_highlight(target, true)


func _set_highlight(root_body, on: bool) -> void:
	if not is_instance_valid(root_body):
		return
	for body in [root_body] + _hinged_wheels(root_body):
		for c in body.get_children():
			if c is MeshInstance3D and not c.has_meta("no_highlight"):
				c.material_overlay = highlight_mat if on else null


func _try_grab() -> void:
	if is_instance_valid(target):
		held = target
		held_rel = camera.global_basis.inverse() * held.global_basis
		hold_dist = clampf(camera.global_position.distance_to(held.global_position), 0.8, 2.0)


func _release() -> void:
	held = null


func _throw() -> void:
	if held == null:
		return
	held.linear_velocity += -camera.global_basis.z * THROW_SPEED
	stats.throws += 1
	print("[proto] t=%.1f throw" % elapsed)
	held = null


func _update_hold(_delta: float) -> void:
	if held == null:
		return
	if not is_instance_valid(held):
		held = null
		return
	var target := camera.global_position - camera.global_basis.z * hold_dist
	var err := target - held.global_position
	if err.length() > DROP_DIST:
		held = null
		stats.slips += 1
		print("[proto] t=%.1f the magic slipped" % elapsed)
		_flash("the magic slipped!", 0.8)
		return
	held.sleeping = false
	var m := held.mass
	var force := (err * float_stiffness - held.linear_velocity * float_damping) * (m / 1.5) - GRAVITY * m
	held.apply_central_force(force.limit_length(MAX_FORCE))
	# orientation spring towards the camera-relative orientation the player set
	var target_q := Quaternion((camera.global_basis * held_rel).orthonormalized())
	var cur_q := Quaternion(held.global_basis.orthonormalized())
	var dq := target_q * cur_q.inverse()
	if dq.w < 0.0:
		dq = -dq
	var angle := dq.get_angle()
	var rot_err := Vector3.ZERO
	if angle > 0.0001:
		rot_err = dq.get_axis() * angle
	# steer the spin directly: a torque spring blows up on parts this light (wheels spun at 47 rad/s)
	held.angular_velocity = held.angular_velocity.lerp(rot_err * rot_stiffness, 0.3)


# ================================================================ wind-up toys

func _wind_target() -> void:
	var root := held if held != null else target
	if not is_instance_valid(root):
		_flash("Look at a toy and press E to wind it up", 1.2)
		return
	_wind(root)


func _wind(root: RigidBody3D) -> void:
	var wheels := _hinged_wheels(root)
	if wheels.is_empty():
		_flash("*whirr...* nothing happens (no spinning wheels)", 1.5)
		print("[proto] t=%.1f wound a toy with no spinning wheels" % elapsed)
		return
	root.set_meta("wind_left", wind_time)
	root.set_meta("run_start", root.global_position)
	root.set_meta("run_fwd", root.global_basis.x)
	root.set_meta("run_on_bench", root.global_position.y > 0.85)
	root.set_meta("settle_left", -1.0)
	stats.runs += 1
	print("[proto] t=%.1f WIND run %d: %d spinning wheels, tilts %s, bodged=%s" % [elapsed, stats.runs,
			wheels.size(), str(wheels.map(func(w): return int(w.get_meta("axle_tilt_deg")))), str(root.get_meta("bodged"))])
	_flash("*krrrk krrrk krrrk*", 1.0)


func _update_toys(delta: float) -> void:
	for b in get_tree().get_nodes_in_group(&"part"):
		var root := b as RigidBody3D
		var left: float = root.get_meta("wind_left")
		if left > 0.0:
			left -= delta
			root.set_meta("wind_left", left)
			var strength := motor_torque * maxf(left, 0.0) / wind_time
			var up := root.global_basis.y
			var fwd := root.global_basis.x
			for w in _hinged_wheels(root):
				var j: HingeJoint3D = w.get_meta("joint")
				var axis := j.global_basis.z.normalized()
				# spin direction that pushes the ground contact backwards, i.e. drives the toy forwards
				var s := signf(axis.cross(-up).dot(-fwd))
				if s == 0.0:
					s = 1.0
				if w.angular_velocity.dot(axis) * s < top_spin:
					w.apply_torque(axis * s * strength)
				w.sleeping = false
			if left <= 0.0:
				root.set_meta("settle_left", SETTLE_TIME)
		var settle = root.get_meta("settle_left", -1.0)
		if settle > 0.0:
			settle -= delta
			root.set_meta("settle_left", settle)
			if settle <= 0.0:
				_report_run(root)


func _report_run(root: RigidBody3D) -> void:
	var start: Vector3 = root.get_meta("run_start")
	var fwd: Vector3 = root.get_meta("run_fwd")
	var moved := root.global_position - start
	moved.y = 0.0
	var dist := moved.length()
	var veer := 0.0
	var f2 := Vector3(fwd.x, 0, fwd.z)
	if dist > 0.1 and f2.length() > 0.1:
		veer = rad_to_deg(f2.angle_to(moved))
		if veer > 90.0:
			veer = 180.0 - veer   # drove backwards: still report how straight it was
	var flipped := root.global_basis.y.dot(Vector3.UP) < 0.3
	var fell: bool = root.get_meta("run_on_bench") and root.global_position.y < 0.7
	if flipped:
		stats.flips += 1
	if fell:
		stats.fell_off += 1
	var verdict := "drove %.1f m, veered %d deg" % [dist, int(veer)]
	if dist < 0.15:
		verdict = "went nowhere (%.2f m)" % dist
	if flipped:
		verdict += ", FLIPPED"
	if fell:
		verdict += ", FELL OFF THE BENCH"
	print("[proto] t=%.1f RUN RESULT %s" % [elapsed, verdict])
	_flash(verdict, 3.0)
	root.set_meta("last_dist", dist)
	root.set_meta("last_veer", veer)


# ================================================================ goofy arms (hold nothing)

func _make_arms() -> void:
	for side in [-1.0, 1.0]:
		var arm_mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 1.0)
		arm_mesh.mesh = bm
		arm_mesh.material_override = _mat(Color(0.15, 0.55, 0.2))   # green elf sleeve
		add_child(arm_mesh)
		var hand_mesh := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.065
		hm.height = 0.13
		hm.radial_segments = 6
		hm.rings = 3
		hand_mesh.mesh = hm
		hand_mesh.material_override = _mat(Color(1.0, 0.78, 0.62))
		add_child(hand_mesh)
		var sp := CPUParticles3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.012
		pm.height = 0.024
		sp.mesh = pm
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.95, 0.4)
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material_override = smat
		sp.amount = 20
		sp.lifetime = 0.5
		sp.gravity = Vector3.ZERO
		sp.spread = 40.0
		sp.initial_velocity_min = 0.6
		sp.initial_velocity_max = 1.4
		sp.emitting = false
		add_child(sp)
		arms.append({"side": side, "arm": arm_mesh, "hand": hand_mesh, "sparkles": sp,
				"pos": Vector3.ZERO, "vel": Vector3.ZERO, "init": false})


func _update_arms(delta: float) -> void:
	var cam := camera.global_transform
	var t := elapsed
	for a in arms:
		var side: float = a.side
		var shoulder := cam * Vector3(side * 0.32, -0.42, 0.1)
		var rest := Vector3(side * 0.2, -0.24, -0.55)
		if held != null:
			rest = Vector3(side * 0.14, -0.14, -0.62)   # hands up, "casting" at the part
		var target := cam * rest
		var pos: Vector3
		if arm_style == "wiggle":
			var wob := Vector3(sin(t * 9.0 + side) * 0.012, cos(t * 11.0 + side * 2.0) * 0.012, 0)
			if held != null:
				wob *= 2.5
			pos = cam * (rest + wob)
			a.pos = pos
			a.vel = Vector3.ZERO
		else:
			if not a.init:
				a.pos = target
				a.init = true
			var acc: Vector3 = (target - a.pos) * 160.0 - a.vel * 4.0
			if held != null:
				acc += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 60.0
			a.vel += acc * delta
			a.pos += a.vel * delta
			var off: Vector3 = a.pos - shoulder
			if off.length() > 0.95:   # stretchy, but not infinitely
				a.pos = shoulder + off.normalized() * 0.95
			pos = a.pos
		var hand: MeshInstance3D = a.hand
		hand.global_position = pos
		var wiggle := 1.0 + (0.18 * sin(t * 22.0 + side) if held != null else 0.0)
		hand.scale = Vector3(wiggle, 1.0 / wiggle, wiggle)
		var arm: MeshInstance3D = a.arm
		var mid := (shoulder + pos) * 0.5
		var length := shoulder.distance_to(pos)
		arm.global_position = mid
		if length > 0.01:
			arm.look_at(pos, cam.basis.y)
		arm.scale = Vector3(1, 1, length)
		var sp: CPUParticles3D = a.sparkles
		sp.global_position = pos
		sp.emitting = held != null
		if held != null and is_instance_valid(held):
			sp.direction = (held.global_position - pos).normalized()


# ================================================================ loop + UI

func _physics_process(delta: float) -> void:
	elapsed += delta
	_move_player(delta)
	_assist_wheel(delta)
	_update_hold(delta)
	_check_sockets()
	_update_toys(delta)
	_cleanup_fallen()
	_update_target()


func _process(delta: float) -> void:
	_update_arms(delta)
	_update_hud()


func _flash(text: String, secs: float) -> void:
	banner.text = text
	banner.visible = true
	banner_until = elapsed + secs


func _update_hud() -> void:
	hud.text = ("Runs: %d   Snaps: %d   Glue: %d   Flips: %d   Fell off: %d   Arms: %s\n" % [
		stats.runs, stats.snaps, stats.glue, stats.flips, stats.fell_off, arm_style]
		+ "LMB lift/drop   Scroll nearer/farther   R+mouse rotate   RMB throw   G glue   E wind up   T new kit   F1 tuning   F2 arms")
	if elapsed > banner_until:
		banner.visible = false


func _add_knob(box: VBoxContainer, label: String, lo: float, hi: float, step: float,
		value: float, setter: Callable) -> void:
	var l := Label.new()
	l.text = "%s: %s" % [label, str(value)]
	box.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(280, 18)
	s.value_changed.connect(func(v: float):
		l.text = "%s: %s" % [label, str(snappedf(v, step))]
		setter.call(v)
		print("[proto] knob %s=%s" % [label, str(snappedf(v, step))])
	)
	box.add_child(s)


func _set_weight(v: float) -> void:
	weight_mult = v
	for b in get_tree().get_nodes_in_group(&"part"):
		b.mass = b.get_meta("base_mass") * weight_mult


func _make_ui() -> void:
	var vp := get_viewport().get_visible_rect().size
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	cl.add_child(hud)
	banner = Label.new()
	banner.size = Vector2(vp.x, 48)
	banner.position = Vector2(0, 90)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 30)
	banner.visible = false
	cl.add_child(banner)
	panel = PanelContainer.new()
	panel.position = Vector2(16, 70)
	panel.visible = false
	cl.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "TUNING (F1 to close)"
	box.add_child(title)
	_add_knob(box, "Float stiffness", 20.0, 400.0, 5.0, float_stiffness, func(v: float): float_stiffness = v)
	_add_knob(box, "Float damping", 0.0, 40.0, 0.5, float_damping, func(v: float): float_damping = v)
	_add_knob(box, "Rotation hold", 0.0, 60.0, 1.0, rot_stiffness, func(v: float): rot_stiffness = v)
	_add_knob(box, "Motor torque", 0.0, 3.0, 0.05, motor_torque, func(v: float): motor_torque = v)
	_add_knob(box, "Top spin", 2.0, 40.0, 1.0, top_spin, func(v: float): top_spin = v)
	_add_knob(box, "Wind time (s)", 1.0, 12.0, 0.5, wind_time, func(v: float): wind_time = v)
	_add_knob(box, "Crookedness kept", 0.0, 1.0, 0.05, crooked_keep, func(v: float): crooked_keep = v)
	_add_knob(box, "Wheel assist (deg/s)", 0.0, 400.0, 10.0, assist_rate, func(v: float): assist_rate = v)
	_add_knob(box, "Weight multiplier", 0.3, 3.0, 0.1, weight_mult, _set_weight)
