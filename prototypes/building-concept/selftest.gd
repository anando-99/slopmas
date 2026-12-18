# PROTOTYPE - NOT FOR PRODUCTION
# Question: (self-test helper) do snapping, hinged wheels, glue and wind-up runs work without a player?
# Date: 2026-12-17
# Run: godot --headless --path . -s res://selftest.gd
extends SceneTree

var main: Node3D
var frame := 0
var failures := 0
var kit1: RigidBody3D
var kit2: RigidBody3D
var straight_veer := -1.0
var w4: RigidBody3D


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
			main._spawn_kit()
		540:
			for c in _chassis_bodies():
				if c != kit1:
					kit2 = c
			_build(kit2, 25.0, 3)
		550:
			_check("kit 2: 3 crooked wheels hinged", main._hinged_wheels(kit2).size() == 3)
			# glue the 4th wheel on, lying flat against the chassis side (too tilted to snap)
			w4 = _loose("wheel")[0]
			var sock: Marker3D = _free_sockets(kit2, "wheel")[0]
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
			print("[selftest] done, failures=%d" % failures)
			quit(1 if failures > 0 else 0)
	return false
