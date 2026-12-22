class_name SantaRig
extends Node3D
## The Big Santa model, posed from code every frame. The glb (tools/models/santa.py) has a pivot at each joint; this sets their
## angles from a handful of numbers. He faces +Z. Left is +X. Design: design/gdd/big-santa.md

const MODEL := "res://assets/models/santa/big_santa.glb"
const FINGERS := ["f1", "f2", "f3", "f4"]

# What a pose is made of. Set what you need, then it is applied on the next frame.
var stride := 0.0                  ## 0 standing, 1 stomping
var stride_speed := 5.0            ## steps per second of the stomp, in radians per second
var crouch := 0.0                  ## 0 upright, 1 bent double to fit under a ceiling
var lean := 0.0                    ## extra forward tilt of the spine
var anger := 1.0                   ## eyebrows down, lids low
var talk := 0.0                    ## 0 to 1: how far the jaw is open right now, set by the voice
var open_jaw := 0.0                ## held open (roar, "open wide")
var look := Vector2.ZERO           ## head yaw and pitch, radians
var reduced := false               ## reduced motion: no shake and no jiggle
var arms := {"l": _arm(), "r": _arm()}   ## shoulder (euler), elbow (flex), roll (hand), fist (0 open, 1 closed), swing (walk weight)

var model: Node3D
var _j := {}
var _rest := {}
var _phase := 0.0
var _time := 0.0


static func _arm() -> Dictionary:
	return {"sh": Vector3.ZERO, "el": 0.0, "roll": Vector3.ZERO, "fist": 0.7, "swing": 1.0}


func load_model() -> bool:
	if model != null:
		return true
	var m := Models.load_scene(MODEL)
	if m.get_child_count() == 0:
		return false
	model = m
	add_child(model)
	for n in model.find_children("*", "Node3D", true, false):
		if not n is MeshInstance3D:
			_j[String(n.name)] = n
			_rest[String(n.name)] = (n as Node3D).transform
	return true


func joint(n: String) -> Node3D:
	return _j.get(n)


## How far the hips have moved from rest, so a camera fixed to him can bob with him.
func bob() -> Vector3:
	return (_j["hips"] as Node3D).position - (_rest["hips"] as Transform3D).origin


## Where the middle of a palm is, in the world.
func palm(side: String) -> Vector3:
	return (_j["hand_" + side] as Node3D).to_global(Vector3(0, -0.4, 0))


## The face, for a camera to be held up to.
func face() -> Vector3:
	return (_j["head"] as Node3D).to_global(Vector3(0, 0.55, 0.05))


func _process(delta: float) -> void:
	pose_now(delta)


## Apply the pose numbers to the joints. Runs every frame; call it first when you need to read where a joint is going to be.
func pose_now(delta := 0.0) -> void:
	if model == null or not visible:
		return
	_time += delta
	_phase += delta * stride_speed * (0.4 + 0.6 * stride)
	var s := sin(_phase)
	var st := stride
	var bob := 0.0 if reduced else 1.0
	_pose("hips", Vector3(0.0, -crouch * 0.5 + absf(cos(_phase)) * 0.1 * st * bob, 0.0), Vector3(0, 0, s * 0.04 * st * bob))
	var thigh := -crouch * 0.95
	_rot("leg_l", Vector3(thigh - s * 0.5 * st, 0, 0))
	_rot("leg_r", Vector3(thigh + s * 0.5 * st, 0, 0))
	_rot("shin_l", Vector3(crouch * 1.55 + maxf(0.0, s) * 0.7 * st, 0, 0))
	_rot("shin_r", Vector3(crouch * 1.55 + maxf(0.0, -s) * 0.7 * st, 0, 0))
	_rot("foot_l", Vector3(-(thigh - s * 0.5 * st) - (crouch * 1.55 + maxf(0.0, s) * 0.7 * st), 0, 0))
	_rot("foot_r", Vector3(-(thigh + s * 0.5 * st) - (crouch * 1.55 + maxf(0.0, -s) * 0.7 * st), 0, 0))
	var tilt := lean + crouch * 0.55
	_rot("spine", Vector3(tilt + sin(_phase * 2.0) * 0.025 * st * bob, s * 0.05 * st, 0))
	_rot("head", Vector3(-tilt * 0.75 + look.y, look.x, 0))
	var breathe := 1.0 + sin(_time * 1.6) * 0.025 * bob
	var belly := _j["belly"] as Node3D
	belly.scale = Vector3(breathe, breathe, breathe + sin(_phase * 2.0 + 1.0) * 0.05 * st * bob)
	for side: String in ["l", "r"]:
		_arm_pose(side, s, st)
	_face()


func _arm_pose(side: String, s: float, st: float) -> void:
	var a: Dictionary = arms[side]
	var sign_ := 1.0 if side == "l" else -1.0
	var walk := Vector3((-s if side == "l" else s) * 0.28 * st * float(a.swing), 0, sign_ * 0.07 * st)
	_rot("arm_" + side, (a.sh as Vector3) + walk)
	_rot("forearm_" + side, Vector3(float(a.el), 0, 0))
	_rot("hand_" + side, a.roll)
	var curl := float(a.fist) * 1.35
	for f: String in FINGERS:
		_rot("%s_%s" % [f, side], Vector3(0, 0, -sign_ * curl))
		_rot("%sb_%s" % [f, side], Vector3(0, 0, -sign_ * curl * 1.1))
	_rot("thumb_" + side, Vector3(0, 0, -sign_ * curl * 0.5))
	_rot("thumbb_" + side, Vector3(0, 0, -sign_ * curl * 0.7))


func _face() -> void:
	var talking := clampf(talk + open_jaw, 0.0, 1.0)
	_rot("jaw", Vector3(talking * 0.55, 0, 0))
	for t: String in ["l", "r"]:
		var s := 1.0 if t == "l" else -1.0
		_pose("brow_" + t, Vector3(0, -anger * 0.07, 0), Vector3(0, 0, s * (0.1 + anger * 0.5)))
		_pose("lid_" + t, Vector3(0, -anger * 0.04, 0), Vector3.ZERO)


## Rotation on top of the rest pose.
func _rot(n: String, euler: Vector3) -> void:
	_pose(n, Vector3.ZERO, euler)


func _pose(n: String, move: Vector3, euler: Vector3) -> void:
	var node := _j.get(n) as Node3D
	if node == null:
		return
	var rest: Transform3D = _rest[n]
	node.transform = Transform3D(rest.basis * Basis.from_euler(euler), rest.origin + move)
