class_name VillainDoor
extends Node3D
## The Management closet in the left wall. Everyone who should not be here steps out of it. Design: design/gdd/villains.md

const OUT := Vector3(-4.85, 0.05, 1.2)      ## where visitors step out
const IN := Vector3(-6.15, 0.05, 1.2)       ## inside the closet, out of sight
const DEPTH := 0.9
const HIGH := 3.3

var _door: Node3D
var _peek: Node3D
var _tween: Tween


func build() -> void:
	var steel := Color("5d6b7c")
	var dark := Color("08080d")
	var wall := -6.5
	_block(Vector3(DEPTH, 0.42, 1.8), Vector3(wall + DEPTH / 2.0, HIGH - 0.21, 1.2), steel)
	for z: float in [0.3, 2.1]:
		_block(Vector3(DEPTH, HIGH, 0.1), Vector3(wall + DEPTH / 2.0, HIGH / 2.0, z), steel)
	_block(Vector3(0.05, HIGH, 1.6), Vector3(wall + 0.03, HIGH / 2.0, 1.2), dark, false)
	_block(Vector3(DEPTH, 0.05, 1.6), Vector3(wall + DEPTH / 2.0, 0.03, 1.2), dark, false)
	var stop := StaticBody3D.new()            # nobody walks into Management
	stop.collision_layer = Part.WORLD
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.1, HIGH, 1.6)
	cs.shape = b
	stop.add_child(cs)
	stop.position = Vector3(wall + DEPTH - 0.1, HIGH / 2.0, 1.2)
	add_child(stop)
	_door = Node3D.new()
	_door.position = Vector3(wall + DEPTH - 0.06, 0.0, 0.42)
	add_child(_door)
	Toon.blob(_door, BoxMesh.new(), Vector3(0.07, HIGH - 0.32, 1.66), Vector3(0, (HIGH - 0.32) / 2.0 + 0.02, 0.83), Color("b8323a"))
	Toon.blob(_door, BoxMesh.new(), Vector3(0.09, 0.5, 1.2), Vector3(0.0, 2.4, 0.83), Color("9c2830"))
	Toon.blob(_door, SphereMesh.new(), Vector3(0.07, 0.07, 0.07), Vector3(-0.06, 1.5, 1.5), Color("f2c21a"))
	var name_tag := Label3D.new()
	name_tag.text = tr("VIL_DOOR")
	name_tag.font = Ui.BOLD
	name_tag.font_size = 120
	name_tag.pixel_size = 0.0035
	name_tag.modulate = Color("fff6d8")
	name_tag.outline_size = 14
	name_tag.rotation_degrees.y = 90.0
	name_tag.position = Vector3(wall + DEPTH + 0.02, HIGH - 0.21, 1.2)
	add_child(name_tag)
	var note := Label3D.new()
	note.text = tr("VIL_DOOR_NOTE")
	note.font = Ui.TEXT
	note.font_size = 64
	note.pixel_size = 0.0014
	note.width = 240.0
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.modulate = Color("1a1022")
	note.outline_size = 0
	note.rotation_degrees.y = 90.0
	note.position = Vector3(wall + DEPTH + 0.02, 1.6, 0.52)
	add_child(note)
	Toon.blob(self, BoxMesh.new(), Vector3(0.015, 0.5, 0.36), Vector3(wall + DEPTH + 0.0, 1.6, 0.52), Color("fff27a"))
	_peek = Node3D.new()
	_peek.position = Vector3(wall + 0.55, 0, 1.2)
	_peek.visible = false
	add_child(_peek)
	for s: float in [-1.0, 1.0]:
		Toon.blob(_peek, SphereMesh.new(), Vector3(0.09, 0.07, 0.07), Vector3(0.0, 2.0, 0.5 + s * 0.16), Color("ffd21a"), 2.0)
		Toon.blob(_peek, SphereMesh.new(), Vector3(0.025, 0.05, 0.02), Vector3(0.07, 2.0, 0.5 + s * 0.16), Color("120808"))
		var horn := Toon.blob(_peek, CylinderMesh.new(), Vector3(0.05, 0.3, 0.05), Vector3(0.0, 2.45, 0.5 + s * 0.34), Color("ece1c4"))
		horn.rotation.x = s * -0.35
		var cone := horn.mesh as CylinderMesh
		cone.top_radius = 0.0


func _block(size: Vector3, at: Vector3, color: Color, shadow := true) -> void:
	var m := Toon.blob(self, BoxMesh.new(), size, at, color)
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Swing the door (0 shut, about 1.5 wide open) in `secs`.
func open(angle: float, secs := 0.6, bounce := false) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	var t := _tween.tween_property(_door, "rotation:y", angle, secs)
	if bounce:
		t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.set_trans(Tween.TRANS_SINE)


func is_open() -> bool:
	return _door.rotation.y > 0.05


## Kicked open.
func bang() -> void:
	open(1.55, 0.18, true)


func shut(secs := 0.5) -> void:
	open(0.0, secs, true)
	peek(false)


## Eyes in the dark gap.
func peek(on: bool) -> void:
	_peek.visible = on


## Three polite knocks on the inside of the door: it shudders.
func knock() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	for i in 3:
		_tween.tween_property(_door, "rotation:y", 0.05, 0.06)
		_tween.tween_property(_door, "rotation:y", 0.0, 0.1)
		_tween.tween_interval(0.25)
