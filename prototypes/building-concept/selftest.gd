# PROTOTYPE - NOT FOR PRODUCTION
# Question: (self-test helper) do snapping, hinged wheels, glue and wind-up runs work without a player?
# Date: 2026-12-17
# Run: godot --headless --fixed-fps 60 --path . -s res://selftest.gd
extends SceneTree

var main: Node3D
var frame := 0
var failures := 0
var kit1: RigidBody3D
var kit2: RigidBody3D
var straight_veer := -1.0
var w4: RigidBody3D
var sock: Marker3D


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(label: String, ok: bool) -> void:
	print("[selftest] %s: %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _loose(kind: String) -> Array:
	var out := []
	for b in main.get_tree().get_nodes_in_group(&"part"):
		if b.get_meta("count") == 1 and b.get_meta("types").has(kind) and (b.get_meta("hinged_to") if b.has_meta("hinged_to") else null) == null:
			out.append(b)
	return out


func _chassis_bodies() -> Array:
	var out := []
	for b in main.get_tree().get_nodes_in_group(&"part"):
		if b.get_meta("types").has("chassis"):
			out.append(b)
	return out


func _free_sockets(owner: RigidBody3D, kind: String) -> Array:
	var out := []
	for s in main.get_tree().get_nodes_in_group(&"socket"):
		if s.get_parent() == owner and s.get_meta("accepts") == kind and not s.get_meta("occupied"):
			out.append(s)
	return out


func _place(body: RigidBody3D, xf: Transform3D) -> void:
	body.global_transform = xf
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO


func _build(chassis: RigidBody3D, tilt_deg: float, wheels_to_snap: int) -> void:
	var cab: RigidBody3D = _loose("cab")[0]
	_place(cab, _free_sockets(chassis, "cab")[0].global_transform)
	var chim: RigidBody3D = _loose("chimney")[0]
	_place(chim, _free_sockets(chassis, "chimney")[0].global_transform)
	var socks := _free_sockets(chassis, "wheel")
	var wheels := _loose("wheel")
	for i in wheels_to_snap:
		var xf: Transform3D = socks[i].global_transform
		# tilt the axle around the chassis' up axis: makes the wheel point off-straight (steering error)
		xf.basis = Basis(Vector3.UP, deg_to_rad(tilt_deg)) * xf.basis
		_place(wheels[i], xf)


# float a loose, flat-lying wheel with the real elf magic, aimed `gap` metres in front of a near-side socket
func _float_wheel(gap: float) -> void:
	w4 = _loose("wheel")[0]
	sock = null
	for s in _free_sockets(_chassis_bodies()[0], "wheel"):
		if sock == null or s.global_position.z > sock.global_position.z:
			sock = s
	_place(w4, Transform3D(Basis(), sock.global_position + Vector3(0, 0.25, 0.7)))
	main.held = w4
	_aim(gap)
	main.held_rel = main.camera.global_basis.inverse() * w4.global_basis


func _aim(gap: float) -> void:
	var target := sock.global_position + Vector3(0, gap * 0.3, gap)
	main.camera.look_at(target)
	main.hold_dist = main.camera.global_position.distance_to(target)


func _lit(body: RigidBody3D) -> bool:
	for c in body.get_children():
		if c is MeshInstance3D and c.material_overlay != null:
			return true
	return false


func _check_floated(label: String, lo: float, hi: float) -> void:
	var on: bool = w4.has_meta("hinged_to")
	var tilt: float = w4.get_meta("axle_tilt_deg", -1.0)
	_check("%s floated wheel snapped on, tilt %.0f deg (want %.0f-%.0f)" % [label, tilt, lo, hi], on and tilt >= lo and tilt <= hi)


func _physics_process(_delta: float) -> bool:
	frame += 1
	match frame:
		20:
			_check("one kit spawned (7 parts)", main.get_tree().get_nodes_in_group(&"part").size() == 7)
			kit1 = _chassis_bodies()[0]
			_build(kit1, 0.0, 4)
		30:
			_check("cab + chimney snapped (2 snaps + 4 wheels = 6)", main.stats.snaps == 6)
			_check("4 wheels hinged to kit 1", main._hinged_wheels(kit1).size() == 4)
		40:
			main._wind(kit1)
			_check("wind-up started a run", main.stats.runs == 1)
		520:
			var d: float = kit1.get_meta("last_dist", -1.0)
			straight_veer = kit1.get_meta("last_veer", -1.0)
			_check("straight-built train drove more than 0.3 m (%.2f m)" % d, d > 0.3)
			_check("straight-built train finishes upright on the bench (x=%.1f)" % kit1.global_position.x,
					kit1.global_position.y > 0.9 and kit1.global_basis.y.y > 0.9)
			main._spawn_kit()
			_check("T clears the old kit (7 parts, no joints left)", main.get_tree().get_nodes_in_group(&"part").size() == 7
					and main.get_tree().get_nodes_in_group(&"wheel_joint").is_empty())
		540:
			for c in _chassis_bodies():
				if c != kit1:
					kit2 = c
			_build(kit2, 25.0, 3)
		550:
			_check("kit 2: 3 crooked wheels hinged", main._hinged_wheels(kit2).size() == 3)
			# glue the 4th wheel on, lying flat against the chassis side (too tilted to snap)
			w4 = _loose("wheel")[0]
			sock = _free_sockets(kit2, "wheel")[0]
			_place(w4, Transform3D(Basis(), sock.global_position))
		552:
			main._glue_body(w4)
			_check("glued 4th wheel fused into the chassis", main.stats.glue == 1 and kit2.get_meta("types").get("wheel", 0) == 1)
			_check("kit 2 is marked bodged", kit2.get_meta("bodged"))
		560:
			main._wind(kit2)
		1040:
			var d2: float = kit2.get_meta("last_dist", -1.0)
			var v2: float = kit2.get_meta("last_veer", -1.0)
			_check("crooked/glued train produced a run result", d2 >= 0.0)
			print("[selftest] INFO straight veer %.0f deg vs crooked+glued veer %.0f deg, dist %.2f m" % [straight_veer, v2, d2])
			main._spawn_kit()
		1060:
			_float_wheel(0.45)   # patient: wait outside the snap zone first
		1149:
			_check("floated wheel holds still (%.1f rad/s)" % w4.angular_velocity.length(), w4.angular_velocity.length() < 2.0)
		1150:
			_aim(0.0)
		1200:
			_check_floated("patient", 0.0, 8.0)
			main._spawn_kit()
		1220:
			_float_wheel(0.0)    # rushed: straight at the socket
		1300:
			_check_floated("rushed", 8.0, 31.0)
			main._spawn_kit()
		1320:
			kit1 = _chassis_bodies()[0]
			main.camera.look_at(kit1.global_position)
		1325:
			_check("looking at the chassis highlights it", main.target == kit1 and _lit(kit1))
			w4 = _loose("wheel")[0]
			main.camera.look_at(w4.global_position + Vector3(0, -0.2, 0))   # below it: the cab stands behind
		1330:
			_check("a near miss still highlights the wheel, and only it", main.target == w4 and _lit(w4) and not _lit(kit1))
			main._try_grab()
			_check("click lifts the highlighted part", main.held == w4)
		1335:
			_check("no highlight while holding", main.target == null and not _lit(w4))
			main.held = null
			main.camera.look_at(main.camera.global_position + Vector3(0, 1, 1))
		1340:
			_check("looking at nothing highlights nothing", main.target == null)
			print("[selftest] done, failures=%d" % failures)
			quit(1 if failures > 0 else 0)
	return false
