# PROTOTYPE - NOT FOR PRODUCTION
# Question: (self-test helper) do snapping, gluing and train completion work without a player?
# Date: 2026-12-17
# Run: godot --headless --path . -s res://selftest.gd
extends SceneTree

var main: Node3D
var frame := 0
var failures := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _check(label: String, ok: bool) -> void:
	print("[selftest] %s: %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _parts_of(kind: String) -> Array:
	var out := []
	for b in main.get_tree().get_nodes_in_group(&"part"):
		if b.get_meta("count") == 1 and b.get_meta("types").has(kind):
			out.append(b)
	return out


func _socket_for(kind: String) -> Marker3D:
	for s in main.get_tree().get_nodes_in_group(&"socket"):
		if s.get_meta("accepts") == kind and not s.get_meta("occupied"):
			return s
	return null


func _physics_process(_delta: float) -> bool:
	frame += 1
	match frame:
		30:
			_check("two sets spawned (6 parts)", main.get_tree().get_nodes_in_group(&"part").size() == 6)
			# drop a cab right onto its socket, upright
			var cab: RigidBody3D = _parts_of("cab")[0]
			var sock := _socket_for("cab")
			cab.global_transform = sock.global_transform
			cab.linear_velocity = Vector3.ZERO
		33:
			_check("cab snapped into chassis", main.stats.snaps == 1)
		40:
			# glue path: hold the chimney (simulated right hand) pressed against the snapped chassis
			var chim: RigidBody3D = _parts_of("chimney")[0]
			var sock2 := _socket_for("chimney")
			# lying sideways on the chassis top (too tilted to snap, but touching it)
			var t := sock2.global_transform.rotated_local(Vector3.FORWARD, PI / 2.0)
			t.origin -= sock2.global_basis.y * 0.11
			chim.global_transform = t
			main.hands[1].body = chim
			main.hands[1].local = Vector3.ZERO
		43:
			_check("sideways chimney did NOT snap", main.stats.snaps == 1)
			main._glue()
		46:
			_check("glue fused a part", main.stats.glue == 1)
			_check("train completed as bodged", main.stats.trains == 1 and main.stats.bodged == 1)
		200:
			_check("a new set respawned", main.get_tree().get_nodes_in_group(&"part").size() >= 3)
			print("[selftest] done, failures=%d" % failures)
			quit(1 if failures > 0 else 0)
	return false
