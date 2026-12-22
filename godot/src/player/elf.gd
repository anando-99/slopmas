class_name Elf
extends CharacterBody3D
## The player: walks, looks, and waves two arms that hold nothing. Design: design/gdd/elf-movement.md

var camera: Camera3D
var reaching := false              ## arms up while magic is in use
var armed := false                 ## both mittens on a gun
var shift: Shift                   ## set by Main so Review freezes walking behind the sheet
var _head: Node3D
var _t: Dictionary
var _events: Events
var _arms: Array[Dictionary] = []
var _time := 0.0
var _walked := 0.0
var _panic := 0.0
var _shake := 0.0
var _fx: Dictionary
var _down := 0.0                   ## seconds left on the floor
var _roll := 0.0
var _tilted := false
# Other systems bend the player with these and must put them back. reset_body() undoes everything.
var robot := Vector2.INF           ## test robots steer with this; INF means a person is playing
var frozen := false                ## no walking, no looking
var flipped := false               ## every direction is the other one
var icy := false                   ## you keep going
var pace := 1.0                    ## walking speed multiplier
var pull := 1.0                    ## gravity multiplier, for the player only
var size := 1.0                    ## how tall you are, 1 is normal
var _shoved := 0.0
var _buzz := 0.0                   ## seconds of cocoa left
var fov := 78.0                    ## from Settings
var invert_y := false              ## from Settings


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
	camera.fov = fov
	_head.add_child(camera)
	Toon.ink(camera)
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
	mitten.material_override = Toon.mat(Color(0.9, 0.12, 0.15), 0.0, true)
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
	return Toon.mat(c)


func look(by: Vector2) -> void:
	rotate_y(-by.x)
	_head.rotation.x = clampf(_head.rotation.x - by.y * (-1.0 if invert_y else 1.0), -1.4, 1.4)


## Both arms go up. Used when something is rejected.
func throw_arms_up() -> void:
	_panic = 1.2


func shake() -> void:
	if not _fx.reduced_motion:
		_shake = _fx.shake_time


## Feet up, head down, ceiling.
func slip() -> void:
	if _down > 0.0:
		return
	_down = _t.slip_time
	_panic = _t.slip_time
	_roll = 0.5 if fmod(_walked, 0.2) < 0.1 else -0.5
	_events.tell(&"bananaslip", global_position)


func reset_body() -> void:
	frozen = false
	flipped = false
	icy = false
	pace = 1.0
	pull = 1.0
	size = 1.0


## Get hit: thrown this way, arms in the air.
func shove(by: Vector3) -> void:
	velocity += by
	_shoved = 0.35
	_panic = 0.8
	shake()


func is_down() -> bool:
	return _down > 0.0


func drink() -> void:
	_buzz = _t.cocoa_time


func _find_banana() -> void:
	if _down > 0.0 or Vector2(velocity.x, velocity.z).length() < 1.0:
		return
	for p: Part in get_tree().get_nodes_in_group(&"slippery"):
		var to := p.global_position - global_position
		if to.y < 0.3 and Vector2(to.x, to.z).length() < float(_t.slip_radius) and p.is_loose_part():
			p.linear_velocity = Vector3(velocity.x, 2.5, velocity.z) * 1.4
			slip()
			return


func _physics_process(delta: float) -> void:
	_down = maxf(0.0, _down - delta)
	_buzz = maxf(0.0, _buzz - delta)
	_shoved = maxf(0.0, _shoved - delta)
	_find_banana()
	if not is_on_floor():
		velocity += get_gravity() * pull * delta
	var d := Vector2.ZERO
	var locked := frozen or (shift != null and shift.state == Shift.State.REVIEW)
	if robot != Vector2.INF and not locked:
		d = robot
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not locked:
		d = Input.get_vector(&"left", &"right", &"forward", &"back")
		look(Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * float(_t.stick_speed) * delta)
	if flipped:
		d = -d
	var speed: float = pace *  float(_t.walk_speed) * (float(_t.cocoa_speed) if _buzz > 0.0 else 1.0)
	var dir := global_basis * Vector3(d.x, 0, d.y)
	var loose := _down > 0.0 or _shoved > 0.0
	velocity.x = velocity.x * 0.94 if loose else (lerpf(velocity.x, dir.x * speed, 0.025) if icy else dir.x * speed)
	velocity.z = velocity.z * 0.94 if loose else (lerpf(velocity.z, dir.z * speed, 0.025) if icy else dir.z * speed)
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
	if _buzz > 0.0 and not _fx.reduced_motion:
		camera.rotation.z += sin(_time * 47.0) * 0.004
	camera.fov = lerpf(camera.fov, fov + 18.0 if _buzz > 0.0 and not _fx.reduced_motion else fov, 1.0 - exp(-4.0 * delta))
	var lying := clampf(minf(_down * 4.0, (float(_t.slip_time) - _down) * 7.0), 0.0, 1.0) if _down > 0.0 and not _fx.reduced_motion else 0.0
	_head.position.y = lerpf(_head.position.y if lying == 0.0 else float(_t.eye_height), lerpf(float(_t.eye_height) * size, 0.3, lying), 0.2 if lying == 0.0 else 1.0)
	if lying > 0.0 or _tilted:     # otherwise the pitch is nobody's business but the neck's
		camera.rotation.x = lerpf(0.0, 1.15 - _head.rotation.x, lying)
		_tilted = lying > 0.0
	camera.rotation.z += lying * _roll
	for a in _arms:
		var side: float = a.side
		var goal := Vector3(side * 0.24, -0.3, -0.5)
		var wild := 0.012
		if _panic > 0.0:
			goal = Vector3(side * 0.34, 0.16, -0.6)
			wild = 0.06
		elif armed:                    # right on the grip, left under the barrel
			goal = Vector3(0.24, -0.36, -0.62) if side > 0.0 else Vector3(0.2, -0.3, -0.92)
			wild = 0.004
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
