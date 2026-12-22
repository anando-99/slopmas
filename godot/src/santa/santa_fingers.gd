class_name SantaFingers
extends Node3D
## A giant hand closing round the camera: a palm below, four fingers and a thumb coming in from the sides and curling over. It is
## fixed to the camera, so however the real hand moves you are always inside it. `closed` goes 0 (wide open, out of sight) to 1
## (round you, with gaps to see through). Design: design/gdd/big-santa.md

const LAYER := 1 << 2                              ## drawn by the camera, ignored by the camera's own lamp
const SKIN := Color("e99677")
const SKIN2 := Color("d9785a")
const NAIL := Color("f7d8cc")
const FINGER_X := [-1.1, -0.6, 0.6, 1.1]         ## where the fingers end up, left to right
const LENGTHS := [0.6, 0.68, 0.68, 0.56]

var closed := 0.0:
	set(v):
		closed = v
		visible = v > 0.001
		_apply()
var tremble := 0.0                                  ## a little shake in the grip, 0 for none
var _fingers: Array[Node3D] = []
var _joints: Array[Array] = []
var _palm: Node3D
var _thumb: Node3D
var _thumb_joint: Node3D
var _time := 0.0


func _init() -> void:
	visible = false
	child_entered_tree.connect(_unlit)
	_palm = Node3D.new()
	add_child(_palm)
	Toon.blob(_palm, SphereMesh.new(), Vector3(1.9, 0.55, 1.2), Vector3(0, 0, 0), SKIN)
	Toon.blob(_palm, SphereMesh.new(), Vector3(0.5, 0.3, 0.5), Vector3(-0.95, 0.12, 0.25), SKIN2)
	Toon.blob(_palm, SphereMesh.new(), Vector3(0.5, 0.3, 0.5), Vector3(0.95, 0.12, 0.25), SKIN2)
	for i in 4:
		var side := -1.0 if i < 2 else 1.0
		var f := Node3D.new()
		add_child(f)
		_fingers.append(f)
		var chain: Array[Node3D] = []
		var parent: Node3D = f
		for j in 3:
			var seg := Node3D.new()
			parent.add_child(seg)
			var len_: float = float(LENGTHS[i]) * (1.0 - 0.12 * j)
			var m := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.2 - 0.025 * j
			cm.height = len_ + 0.2
			m.mesh = cm
			m.material_override = Toon.mat(SKIN if j != 1 else SKIN2)
			m.position = Vector3(0, len_ / 2.0, 0)
			seg.add_child(m)
			chain.append(seg)
			if j == 2:
				var nail := Toon.blob(seg, SphereMesh.new(), Vector3(0.1, 0.07, 0.05), Vector3(0, len_ + 0.06, 0.12), NAIL)
				nail.rotation.x = -0.3
			var next := Node3D.new()
			next.position = Vector3(0, len_ * 0.92, 0)
			seg.add_child(next)
			parent = next
		_joints.append(chain)
		f.set_meta(&"side", side)
	_thumb = Node3D.new()
	add_child(_thumb)
	var tseg := Node3D.new()
	_thumb.add_child(tseg)
	var tm := MeshInstance3D.new()
	var tc := CapsuleMesh.new()
	tc.radius = 0.26
	tc.height = 1.3
	tm.mesh = tc
	tm.material_override = Toon.mat(SKIN)
	tm.position = Vector3(0, 0.4, 0)
	tseg.add_child(tm)
	_thumb_joint = tseg
	Toon.blob(tseg, SphereMesh.new(), Vector3(0.13, 0.08, 0.06), Vector3(0, 0.88, 0.14), NAIL)
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).layers = LAYER
	_apply()


## The light on the camera must not blow the hand out: everything of the hand is on its own layer.
func _unlit(_n: Node) -> void:
	pass


func _apply() -> void:
	if _palm == null:
		return
	var c := closed
	var ease_ := c * c * (3.0 - 2.0 * c)
	var shiver := tremble * sin(_time * 31.0) * 0.012
	_palm.position = Vector3(0.0, lerpf(-1.9, -0.92, ease_), -0.62)
	for i in _fingers.size():
		var x: float = FINGER_X[i]
		var side := -1.0 if x < 0.0 else 1.0
		var f := _fingers[i]
		f.position = Vector3(lerpf(side * 3.2, x, ease_) + shiver, lerpf(-2.0, -0.95, ease_), -0.72 - 0.04 * i * (1 if i < 2 else -1))
		var chain: Array = _joints[i]
		var bend := ease_ * (1.0 if i == 0 or i == 3 else 0.35)
		(chain[0] as Node3D).rotation = Vector3(0.1 * bend, 0.0, side * (0.05 + 0.06 * bend))
		(chain[1] as Node3D).rotation = Vector3(0.3 * bend, 0.0, side * 0.3 * bend)
		(chain[2] as Node3D).rotation = Vector3(0.35 * bend, 0.0, side * 0.42 * bend)
	_thumb.position = Vector3(lerpf(-3.6, -1.35, ease_) + shiver, lerpf(-2.0, -0.85, ease_), -0.3)
	_thumb_joint.rotation = Vector3(0.25 * ease_, 0.2, -0.75 * ease_)


func _process(delta: float) -> void:
	_time += delta
	if visible and tremble > 0.0:
		_apply()
