class_name Elf
extends CharacterBody3D
## The player: walks, looks, and waves two arms that hold nothing. Design: design/gdd/elf-movement.md

var camera: Camera3D
var reaching := false              ## arms up while magic is in use
var _head: Node3D
var _t: Dictionary
var _events: Events
var _arms: Array[Dictionary] = []
var _time := 0.0
var _walked := 0.0
var _panic := 0.0
var _shake := 0.0
var _fx: Dictionary


func setup(data: GameData, ev: Events) -> void:
	_t = data.tuning.elf
	_fx = data.tuning.fx
	_events = ev
	collision_layer = 4
	collision_mask = Part.WORLD
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.3
	cs.shape = cap
	cs.position.y = 0.65
	add_child(cs)
	_head = Node3D.new()
	_head.position.y = _t.eye_height
	add_child(_head)
	camera = Camera3D.new()
	camera.fov = 78.0
	_head.add_child(camera)
	for side: float in [-1.0, 1.0]:
		_arms.append(_make_arm(side))


func _make_arm(side: float) -> Dictionary:
	var sleeve := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.035
	tube.bottom_radius = 0.07
	tube.height = 1.0
	tube.radial_segments = 10
	sleeve.mesh = tube
	sleeve.material_override = _mat(Color(0.12, 0.6, 0.22))
	var cuff := MeshInstance3D.new()
	var ring := SphereMesh.new()
	ring.radius = 0.06
	ring.height = 0.08
	cuff.mesh = ring
	cuff.material_override = _mat(Color(0.97, 0.97, 0.97))
	var mitten := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	mitten.mesh = ball
	mitten.material_override = _mat(Color(0.9, 0.12, 0.15))
	var thumb := MeshInstance3D.new()
	var tip := SphereMesh.new()
	tip.radius = 0.028
	tip.height = 0.07
	thumb.mesh = tip
	thumb.position = Vector3(-side * 0.06, 0.03, 0)
	thumb.material_override = mitten.material_override
	mitten.add_child(thumb)
	for m: MeshInstance3D in [sleeve, cuff, mitten]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camera.add_child(m)
	return {"side": side, "sleeve": sleeve, "cuff": cuff, "mitten": mitten, "pos": Vector3(side * 0.22, -0.3, -0.5)}


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func look(by: Vector2) -> void:
	rotate_y(-by.x)
	_head.rotation.x = clampf(_head.rotation.x - by.y, -1.4, 1.4)


## Both arms go up. Used when something is rejected.
func throw_arms_up() -> void:
	_panic = 1.2


func shake() -> void:
	if not _fx.reduced_motion:
		_shake = _fx.shake_time


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	var d := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		d = Input.get_vector(&"left", &"right", &"forward", &"back")
		look(Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * float(_t.stick_speed) * delta)
	var dir := global_basis * Vector3(d.x, 0, d.y)
	velocity.x = dir.x * float(_t.walk_speed)
	velocity.z = dir.z * float(_t.walk_speed)
	move_and_slide()
	_walked += Vector2(velocity.x, velocity.z).length() * delta
	if _walked > 1.1:
		_walked = 0.0
		_events.tell(&"step", global_position)


func _process(delta: float) -> void:
	_time += delta
	_panic = maxf(0.0, _panic - delta)
	_shake = maxf(0.0, _shake - delta)
	camera.rotation.z = deg_to_rad(_fx.shake_degrees) * sin(_time * 90.0) if _shake > 0.0 else 0.0
	for a in _arms:
		var side: float = a.side
		var goal := Vector3(side * 0.24, -0.3, -0.5)
		var wild := 0.012
		if _panic > 0.0:
			goal = Vector3(side * 0.34, 0.16, -0.6)
			wild = 0.06
		elif reaching:
			goal = Vector3(side * 0.17, -0.17, -0.62)
			wild = 0.028
		goal += Vector3(sin(_time * 9.0 + side) * wild, cos(_time * 11.0 + side * 2.0) * wild, 0)
		a.pos = a.pos.lerp(goal, 1.0 - exp(-12.0 * delta))
		var shoulder := Vector3(side * 0.36, -0.5, 0.05)
		var along: Vector3 = a.pos - shoulder
		a.mitten.position = a.pos
		a.mitten.rotation = Vector3(0, 0, sin(_time * 10.0 + side * 2.0) * 0.4)
		a.cuff.position = a.pos - along.normalized() * 0.07
		var up := along.normalized()
		var x := up.cross(Vector3.BACK).normalized()
		a.sleeve.transform = Transform3D(Basis(x, up * along.length(), x.cross(up)), shoulder + along * 0.5)
