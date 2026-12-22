class_name Gretchen
extends Node3D
## Gretchen from HR, on a wall screen. Her mouth moves while her voice plays. Design: funny-sound.md, performance-review.md

const CALM := Color("9fc2b4")
const GRETCHEN_LAYER := 1 << 18

var talking := false
var _mouth: MeshInstance3D
var _brows: Array[MeshInstance3D] = []
var _face: Node3D
var _time := 0.0
var _cross := 0.0
var _cool := 0.0
var _shades: Node3D
var _screen: StandardMaterial3D


func _ready() -> void:
	Toon.blob(self, BoxMesh.new(), Vector3(1.9, 1.35, 0.12), Vector3(0, 0, -0.08), Color("3a3d42"))
	var scr := Toon.blob(self, BoxMesh.new(), Vector3(1.7, 1.15, 0.02), Vector3(0, 0, -0.01), CALM, 0.35)
	_screen = Toon.mat(CALM, 0.35, true)
	scr.material_override = _screen
	for x: float in [-0.55, 0.55]:
		Toon.blob(self, BoxMesh.new(), Vector3(0.06, 1.0, 0.06), Vector3(x * 1.75, -0.1, -0.03), Color("d0202a"))
	_face = Node3D.new()
	_face.position = Vector3(0, -0.05, 0.06)
	add_child(_face)
	Toon.blob(_face, SphereMesh.new(), Vector3(0.95, 0.4, 0.2), Vector3(0, -0.5, 0), Color("7a2f4f"))   # shoulders
	Toon.blob(_face, SphereMesh.new(), Vector3(0.62, 0.72, 0.3), Vector3.ZERO, Color("f0c9a8"))
	Toon.blob(_face, SphereMesh.new(), Vector3(0.68, 0.36, 0.32), Vector3(0, 0.26, -0.02), Color("a9a9b3"))
	Toon.blob(_face, SphereMesh.new(), Vector3(0.3, 0.26, 0.26), Vector3(0, 0.47, 0), Color("a9a9b3"))  # the bun
	for x: float in [-0.14, 0.14]:
		Toon.blob(_face, SphereMesh.new(), Vector3(0.22, 0.2, 0.05), Vector3(x, 0.05, 0.14), Color("b01c2e"))
		Toon.blob(_face, SphereMesh.new(), Vector3(0.17, 0.15, 0.06), Vector3(x, 0.05, 0.15), Color("f7f7f7"))
		Toon.blob(_face, SphereMesh.new(), Vector3(0.06, 0.06, 0.06), Vector3(x, 0.035, 0.17), Color("1a1a1a"))
		var brow := Toon.blob(_face, BoxMesh.new(), Vector3(0.17, 0.028, 0.04), Vector3(x, 0.19, 0.17), Color("6e6e78"))
		brow.rotation.z = signf(x) * 0.25
		_brows.append(brow)
	Toon.blob(_face, SphereMesh.new(), Vector3(0.09, 0.13, 0.12), Vector3(0, -0.06, 0.16), Color("e0b08c"))
	_mouth = Toon.blob(_face, SphereMesh.new(), Vector3(0.2, 0.03, 0.05), Vector3(0, -0.21, 0.14), Color("8c1f33"))


	_shades = Node3D.new()         # issued by HR for approved moments of joy
	_face.add_child(_shades)
	for x: float in [-0.14, 0.14]:
		Toon.blob(_shades, BoxMesh.new(), Vector3(0.25, 0.14, 0.04), Vector3(x, 0.04, 0.21), Color("0c0c10"))
		Toon.blob(_shades, BoxMesh.new(), Vector3(0.06, 0.03, 0.01), Vector3(x - 0.05, 0.07, 0.232), Color.WHITE)
	Toon.blob(_shades, BoxMesh.new(), Vector3(0.6, 0.03, 0.04), Vector3(0, 0.1, 0.21), Color("0c0c10"))
	_shades.position.y = 1.5
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1 | GRETCHEN_LAYER


func cool() -> void:
	_cool = 3.5


## Eyebrows of disappointment.
func glare() -> void:
	_cross = 2.5


func _process(delta: float) -> void:
	_time += delta
	_cross = maxf(0.0, _cross - delta)
	_cool = maxf(0.0, _cool - delta)
	_shades.visible = _shades.position.y < 0.75
	_shades.position.y = move_toward(_shades.position.y, 0.0 if _cool > 0.0 else 1.5, delta * 1.6)
	var mood := Color("ff3030") if _cross > 0.0 else CALM
	_screen.albedo_color = _screen.albedo_color.lerp(mood, 1.0 - exp(-8.0 * delta))
	_screen.emission = _screen.albedo_color
	_face.scale = _face.scale.lerp(Vector3(1.35, 1.35, 1.0) if _cross > 1.2 else Vector3.ONE, 1.0 - exp(-18.0 * delta))
	_mouth.scale.y = 0.03 + (0.12 * absf(sin(_time * 17.0)) if talking else 0.0)
	_face.rotation.z = sin(_time * (5.0 if talking else 0.8)) * 0.04
	_face.position.y = -0.05 + (absf(sin(_time * 9.0)) * 0.025 if talking else 0.0)
	for b in _brows:
		b.rotation.z = signf(b.position.x) * (0.55 if _cross > 0.0 else 0.18)
		b.position.y = 0.16 if _cross > 0.0 else 0.2
