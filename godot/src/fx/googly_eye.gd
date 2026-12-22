class_name GooglyEye
extends Node3D
## A craft-shop googly eye: the pupil lags behind whatever the toy does. Design: comedy-effects.md

const R := 0.1

static var _white_mesh: SphereMesh
static var _pupil_mesh: SphereMesh
static var _white_mat: StandardMaterial3D
static var _pupil_mat: StandardMaterial3D

var _pupil: MeshInstance3D
var _off := Vector2(0, -0.4)
var _vel := Vector2.ZERO
var _last := Vector3.ZERO
var _last_v := Vector3.ZERO


func _ready() -> void:
	if _white_mesh == null:
		_white_mesh = SphereMesh.new()
		_white_mesh.radius = R
		_white_mesh.height = R * 2.0
		_pupil_mesh = SphereMesh.new()
		_pupil_mesh.radius = R * 0.5
		_pupil_mesh.height = R
		_white_mat = StandardMaterial3D.new()
		_white_mat.albedo_color = Color.WHITE
		_white_mat.roughness = 0.2
		_pupil_mat = StandardMaterial3D.new()
		_pupil_mat.albedo_color = Color(0.05, 0.05, 0.05)
		_pupil_mat.roughness = 0.2
	_ball(_white_mesh, _white_mat, 0.04 / R, 0.0)
	_pupil = _ball(_pupil_mesh, _pupil_mat, 0.04 / (R * 0.5), 0.012)
	_last = global_position
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ball(mesh: SphereMesh, mat: StandardMaterial3D, depth_scale: float, z: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale.z = depth_scale
	m.position.z = z
	m.material_override = mat
	add_child(m)
	return m


func _physics_process(delta: float) -> void:
	var v := (global_position - _last) / delta
	var pull := Vector3(0, -9.8, 0) - (v - _last_v) / delta * 0.5
	_last = global_position
	_last_v = v
	var side := Vector2(pull.dot(global_basis.x.normalized()), pull.dot(global_basis.y.normalized())).limit_length(40.0)
	_vel += (side * 3.0 - _off * 30.0 - _vel * 5.0) * delta
	_off += _vel * delta
	if _off.length() > 0.6:
		_off = _off.normalized() * 0.6
		_vel = -_vel * 0.4
	_pupil.position = Vector3(_off.x * R, _off.y * R, 0.012)
	_pupil.scale = Vector3(1, 1, 0.8) * (1.35 if v.y < -2.0 else 1.0)   # falling: wide-eyed
