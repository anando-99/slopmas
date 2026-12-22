class_name Plug
extends Node3D
## The wall socket of the string lights. Humbug pulls the plug; you can push it back in. Design: design/gdd/villains.md

signal replugged

const AT := Vector3(1.0, 0.62, 4.55)       ## on the back wall, left of the Santa portrait, clear of the wrapping table

var lit := true
var machine: Machine
var _room: Room
var _bulbs: Array[MeshInstance3D] = []
var _plug: Node3D
var _cord: MeshInstance3D


func build(room: Room) -> void:
	_room = room
	Toon.blob(self, BoxMesh.new(), Vector3(0.2, 0.3, 0.03), AT, Color("f2f0e8"))
	for z: float in [-0.05, 0.05]:
		Toon.blob(self, BoxMesh.new(), Vector3(0.12, 0.05, 0.02), AT + Vector3(0, z, -0.02), Color("2b2b33"))
	_plug = Node3D.new()
	add_child(_plug)
	Toon.blob(_plug, BoxMesh.new(), Vector3(0.12, 0.16, 0.1), Vector3.ZERO, Color("c8222a"))
	Toon.blob(_plug, BoxMesh.new(), Vector3(0.06, 0.04, 0.05), Vector3(0, 0.1, 0.04), Color("b0b0b8"))
	_cord = Toon.blob(self, CylinderMesh.new(), Vector3(0.02, 1.0, 0.02), Vector3.ZERO, Color("2e9e4f"))
	machine = Machine.new("PROMPT_VIL_PLUG", Vector3(0.4, 0.5, 0.4))
	machine.position = AT + Vector3(0, 0, -0.1)
	machine.used.connect(_clicked)
	add_child(machine)
	for c in room.get_children():          # the bulbs are the room's own: found by their shared materials
		if c is MeshInstance3D and room._bulbs.any(func(m: StandardMaterial3D) -> bool: return m == (c as MeshInstance3D).material_override):
			_bulbs.append(c)
	_place(true)


## The spot in front of the socket.
func stand() -> Vector3:
	return Vector3(AT.x, 0.05, AT.z - 1.0)


func set_lit(on: bool) -> void:
	if on == lit:
		return
	lit = on
	for b in _bulbs:
		b.visible = on
	_place(on)


func _clicked() -> void:
	if lit:
		(_room.get_parent() as Main).events.say("VIL_PLUGGED", 1.5)
		return
	set_lit(true)
	replugged.emit()


func _place(plugged: bool) -> void:
	_plug.position = AT + Vector3(0, 0, -0.07) if plugged else Vector3(AT.x + 0.35, 0.09, AT.z - 0.75)
	_plug.rotation = Vector3.ZERO if plugged else Vector3(0.4, 0.6, 1.2)
	var a := AT + Vector3(0, -0.12, -0.05)
	var b := _plug.position + Vector3(0, -0.08, 0)
	if plugged:
		b = a - Vector3(0, 0.3, 0)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var span := maxf(a.distance_to(b), 0.05)
	_cord.transform = Transform3D(Basis(x * 0.02, y * span / 2.0, x.cross(y) * 0.02), (a + b) / 2.0)
