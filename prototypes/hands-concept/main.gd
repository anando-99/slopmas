# PROTOTYPE - NOT FOR PRODUCTION
# Question: Are two independent springy physics hands funny AND controllable?
#   (first-time player: 3 train assemblies in 5 min, 3+ out-loud reactions, doesn't give up)
# Date: 2026-12-17
extends Node3D

# --- tuning: the F1 panel edits these live ---
var stiffness := 120.0     # spring force per metre between hand and grab point (N/m)
var damping := 8.0         # damping force per m/s at the grab point
var reach := 0.8           # how far in front of the camera the hands sit (m)
var weight_mult := 1.0     # multiplies every part's base mass

const GRAB_RANGE := 2.0    # max grab distance; must stay below BREAK_DIST + smallest reach
const MAX_FORCE := 400.0
const BREAK_DIST := 1.8    # grip is lost if the grab point lags this far behind the hand
const SNAP_DIST := 0.18
const SNAP_ALIGN := 0.7    # part-up · socket-up needed to snap (about 45 degrees)
const MOVE_SPEED := 3.5
const MOUSE_SENS := 0.0025
const TEST_SECONDS := 300.0

const WORLD_LAYER := 1
const PART_LAYER := 2
const PLAYER_LAYER := 4

var player: CharacterBody3D
var head: Node3D
var camera: Camera3D
var hands := [{}, {}]
var hud: Label
var banner: Label
var banner_until := 0.0
var panel: PanelContainer
var elapsed := 0.0
var time_up_reported := false
var stats := {"trains": 0, "proper": 0, "bodged": 0, "grabs": 0, "drops": 0,
		"lost_grip": 0, "glue": 0, "snaps": 0}
var bench_slots := [Vector3(-0.8, 1.06, -2.3), Vector3(0.8, 1.06, -2.3)]  # chassis spots (back row)


func _ready() -> void:
	_make_input()
	_make_world()
	_make_player()
	_make_hands()
	_make_ui()
	for slot in bench_slots:
		_spawn_set(slot)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("[proto] start physics_engine=", ProjectSettings.get_setting("physics/3d/physics_engine"))


# ---------------------------------------------------------------- input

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
	_add_key(&"tune", KEY_F1)
	_add_key(&"free_mouse", KEY_ESCAPE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * MOUSE_SENS, -1.4, 1.4)
	elif event is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.pressed and not panel.visible:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_hand_button(0, event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_hand_button(1, event.pressed)
	elif event.is_action_pressed(&"glue"):
		_glue()
	elif event.is_action_pressed(&"tune"):
		panel.visible = not panel.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"free_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- world

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _static_box(size: Vector3, pos: Vector3, color: Color) -> void:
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
	_static_box(Vector3(12, 0.2, 12), Vector3(0, -0.1, 0), Color(0.45, 0.42, 0.4))      # floor
	_static_box(Vector3(3.4, 0.9, 1.4), Vector3(0, 0.45, -2.0), Color(0.55, 0.35, 0.2))  # bench
	for w in [[Vector3(12, 1.5, 0.2), Vector3(0, 0.75, -6)], [Vector3(12, 1.5, 0.2), Vector3(0, 0.75, 6)],
			[Vector3(0.2, 1.5, 12), Vector3(-6, 0.75, 0)], [Vector3(0.2, 1.5, 12), Vector3(6, 0.75, 0)]]:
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
	player.position = Vector3(0, 0.05, 0)
	add_child(player)
	camera.current = true


func _move_player(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity += player.get_gravity() * delta
	var input_dir := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var dir := (player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	player.velocity.x = dir.x * MOVE_SPEED
	player.velocity.z = dir.z * MOVE_SPEED
	player.move_and_slide()


# ---------------------------------------------------------------- parts

func _part_mesh(kind: String) -> Mesh:
	match kind:
		"chassis":
			var m1 := BoxMesh.new()
			m1.size = Vector3(1.2, 0.3, 0.5)
			return m1
		"cab":
			var m2 := BoxMesh.new()
			m2.size = Vector3(0.45, 0.5, 0.5)
			return m2
		_:
			var m3 := CylinderMesh.new()
			m3.top_radius = 0.1
			m3.bottom_radius = 0.1
			m3.height = 0.4
			return m3


func _part_shape(kind: String) -> Shape3D:
	match kind:
		"chassis":
			var s1 := BoxShape3D.new()
			s1.size = Vector3(1.2, 0.3, 0.5)
			return s1
		"cab":
			var s2 := BoxShape3D.new()
			s2.size = Vector3(0.45, 0.5, 0.5)
			return s2
		_:
			var s3 := CylinderShape3D.new()
			s3.radius = 0.1
			s3.height = 0.4
			return s3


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
	body.set_meta("types", {kind: 1})
	body.set_meta("count", 1)
	body.set_meta("base_mass", base_mass)
	body.set_meta("bodged", false)
	body.mass = base_mass * weight_mult
	body.position = pos
	add_child(body)
	return body


func _add_socket(body: RigidBody3D, accepts: String, local_pos: Vector3) -> void:
	var m := Marker3D.new()
	m.position = local_pos
	m.set_meta("accepts", accepts)
	m.set_meta("occupied", false)
	m.add_to_group(&"socket")
	var ghost := MeshInstance3D.new()
	ghost.mesh = _part_mesh(accepts)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.25)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = mat
	m.add_child(ghost)
	body.add_child(m)


func _spawn_set(at: Vector3) -> void:
	var chassis := _make_part("chassis", Color(0.85, 0.15, 0.15), 1.5, at)
	_add_socket(chassis, "cab", Vector3(-0.3, 0.4, 0))
	_add_socket(chassis, "chimney", Vector3(0.35, 0.35, 0))
	_make_part("cab", Color(0.2, 0.4, 0.9), 1.0, at + Vector3(-0.35, 0.11, 0.65))       # front row
	_make_part("chimney", Color(0.95, 0.8, 0.1), 0.4, at + Vector3(0.35, 0.06, 0.65))  # front row, upright


# merge `from` into `into`: one rigid body afterwards, relative placement kept
func _merge(into: RigidBody3D, from: RigidBody3D, proper: bool) -> void:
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
	for h in hands:
		if h.body == from:
			var g: Vector3 = from.to_global(h.local)
			h.body = into
			h.local = into.to_local(g)
	from.remove_from_group(&"part")
	from.queue_free()


func _check_sockets() -> void:
	for s in get_tree().get_nodes_in_group(&"socket"):
		var sock := s as Marker3D
		if sock.get_meta("occupied"):
			continue
		var owner_body := sock.get_parent() as RigidBody3D
		var want: String = sock.get_meta("accepts")
		for b in get_tree().get_nodes_in_group(&"part"):
			var body := b as RigidBody3D
			if body == owner_body or body.is_queued_for_deletion():
				continue
			if body.get_meta("count") != 1 or not body.get_meta("types").has(want):
				continue
			if body.global_position.distance_to(sock.global_position) > SNAP_DIST:
				continue
			if body.global_basis.y.dot(sock.global_basis.y) < SNAP_ALIGN:
				continue
			body.global_transform = sock.global_transform
			sock.set_meta("occupied", true)
			sock.get_child(0).visible = false
			_merge(owner_body, body, true)
			stats.snaps += 1
			print("[proto] t=%.1f snap %s" % [elapsed, want])
			_flash("*click*", 0.6)
			break


func _check_trains() -> void:
	for b in get_tree().get_nodes_in_group(&"part"):
		var body := b as RigidBody3D
		var t: Dictionary = body.get_meta("types")
		if t.get("chassis", 0) >= 1 and t.get("cab", 0) >= 1 and t.get("chimney", 0) >= 1:
			_ship(body)


func _ship(body: RigidBody3D) -> void:
	body.remove_from_group(&"part")
	for h in hands:
		if h.body == body:
			h.body = null
	var bodged: bool = body.get_meta("bodged")
	stats.trains += 1
	if bodged:
		stats.bodged += 1
	else:
		stats.proper += 1
	print("[proto] t=%.1f TRAIN %d %s" % [elapsed, stats.trains, "bodged" if bodged else "proper"])
	_flash("TRAIN SHIPPED! (%s)" % ("technically compliant" if bodged else "by the book"), 2.0)
	body.apply_central_impulse(Vector3(0, 6, 0) * body.mass)
	body.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 10.0
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(body):
			body.queue_free()
	)
	var slot: Vector3 = bench_slots[stats.trains % bench_slots.size()]
	get_tree().create_timer(1.0).timeout.connect(func(): _spawn_set(slot))


func _glue() -> void:
	for h in hands:
		var body = h.body
		if body == null or not is_instance_valid(body):
			continue
		for other in body.get_colliding_bodies():
			if other is RigidBody3D and other.is_in_group(&"part") and other != body:
				_merge(body, other, false)
				stats.glue += 1
				print("[proto] t=%.1f glue" % elapsed)
				_flash("GLUED!", 0.8)
				return
	_flash("Nothing to glue: hold a part against another one", 1.2)


func _cleanup_fallen() -> void:
	for b in get_tree().get_nodes_in_group(&"part"):
		var body := b as RigidBody3D
		if body.global_position.y < -3.0:
			body.global_position = bench_slots[0] + Vector3(0, 0.6, 0)
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO


# ---------------------------------------------------------------- hands

func _make_hands() -> void:
	for i in 2:
		var v := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		v.mesh = sm
		v.material_override = _mat(Color(1.0, 0.8, 0.65) if i == 0 else Color(1.0, 0.7, 0.55))
		add_child(v)
		hands[i] = {"body": null, "local": Vector3.ZERO, "vis": v}


func _hand_target(i: int) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	return camera.global_transform * Vector3(0.28 * side, -0.22, -reach)


func _hand_button(i: int, pressed: bool) -> void:
	var h: Dictionary = hands[i]
	if pressed:
		var from := camera.global_position
		var to := from - camera.global_basis.z * GRAB_RANGE
		var q := PhysicsRayQueryParameters3D.create(from, to, PART_LAYER)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider is RigidBody3D:
			h.body = hit.collider
			h.local = h.body.to_local(hit.position)
			stats.grabs += 1
	else:
		if h.body != null:
			stats.drops += 1
		h.body = null


func _update_hand(i: int) -> void:
	var h: Dictionary = hands[i]
	var target := _hand_target(i)
	var vis: MeshInstance3D = h.vis
	if h.body == null or not is_instance_valid(h.body):
		h.body = null
		vis.global_position = target
		return
	var body: RigidBody3D = h.body
	var grab := body.to_global(h.local)
	var offset := grab - body.global_position
	var point_vel := body.linear_velocity + body.angular_velocity.cross(offset)
	var err := target - grab
	if err.length() > BREAK_DIST:
		h.body = null
		stats.lost_grip += 1
		print("[proto] t=%.1f lost grip" % elapsed)
		_flash("lost grip!", 0.8)
		return
	body.sleeping = false
	var force := (err * stiffness - point_vel * damping).limit_length(MAX_FORCE)
	body.apply_force(force, offset)
	vis.global_position = grab


# ---------------------------------------------------------------- loop + UI

func _physics_process(delta: float) -> void:
	elapsed += delta
	_move_player(delta)
	for i in 2:
		_update_hand(i)
	_check_sockets()
	_check_trains()
	_cleanup_fallen()
	_update_hud()


func _flash(text: String, secs: float) -> void:
	banner.text = text
	banner.visible = true
	banner_until = elapsed + secs


func _update_hud() -> void:
	var left := maxf(TEST_SECONDS - elapsed, 0.0)
	hud.text = "Time %d:%02d   Trains: %d  (by the book %d / bodged %d)\nLMB / RMB hold = left / right hand   G glue   F1 tuning   Esc free mouse" % [
		int(left) / 60, int(left) % 60, stats.trains, stats.proper, stats.bodged]
	if elapsed > banner_until:
		banner.visible = false
	if left <= 0.0 and not time_up_reported:
		time_up_reported = true
		print("[proto] TIME UP stats=", stats, " knobs=", {"stiffness": stiffness, "damping": damping,
				"reach": reach, "weight": weight_mult})
		_flash("TIME! %d trains in 5 minutes (keep playing if you like)" % stats.trains, 5.0)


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
	s.custom_minimum_size = Vector2(280, 20)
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
	var cross := Label.new()
	cross.text = "+"
	cross.position = vp / 2.0 - Vector2(4, 12)
	cl.add_child(cross)
	banner = Label.new()
	banner.size = Vector2(vp.x, 48)
	banner.position = Vector2(0, 90)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 32)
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
	_add_knob(box, "Spring stiffness", 20.0, 400.0, 5.0, stiffness, func(v: float): stiffness = v)
	_add_knob(box, "Damping", 0.0, 40.0, 0.5, damping, func(v: float): damping = v)
	_add_knob(box, "Hand reach", 0.4, 1.6, 0.05, reach, func(v: float): reach = v)
	_add_knob(box, "Weight multiplier", 0.3, 3.0, 0.1, weight_mult, _set_weight)
