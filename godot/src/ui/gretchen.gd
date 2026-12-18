class_name Gretchen
extends Node3D
## Gretchen from HR, on a wall screen. Her mouth moves while her voice plays. Design: funny-sound.md, performance-review.md

var talking := false
var _mouth: MeshInstance3D
var _brows: Array[MeshInstance3D] = []
var _face: Node3D
var _time := 0.0
var _cross := 0.0


func _ready() -> void:
	_add(self, BoxMesh.new(), Vector3(1.9, 1.35, 0.12), Vector3(0, 0, -0.08), Color("3a3d42"))
	_add(self, BoxMesh.new(), Vector3(1.7, 1.15, 0.02), Vector3(0, 0, -0.01), Color("9fc2b4"))
	_face = Node3D.new()
	_face.position = Vector3(0, -0.05, 0.06)
	add_child(_face)
	_add(_face, SphereMesh.new(), Vector3(0.95, 0.4, 0.2), Vector3(0, -0.5, 0), Color("7a2f4f"))   # shoulders
	_add(_face, SphereMesh.new(), Vector3(0.62, 0.72, 0.3), Vector3.ZERO, Color("f0c9a8"))
	_add(_face, SphereMesh.new(), Vector3(0.68, 0.36, 0.32), Vector3(0, 0.26, -0.02), Color("a9a9b3"))
	_add(_face, SphereMesh.new(), Vector3(0.3, 0.26, 0.26), Vector3(0, 0.47, 0), Color("a9a9b3"))  # the bun
	for x: float in [-0.14, 0.14]:
		_add(_face, SphereMesh.new(), Vector3(0.22, 0.2, 0.05), Vector3(x, 0.05, 0.14), Color("b01c2e"))
		_add(_face, SphereMesh.new(), Vector3(0.17, 0.15, 0.06), Vector3(x, 0.05, 0.15), Color("f7f7f7"))
		_add(_face, SphereMesh.new(), Vector3(0.06, 0.06, 0.06), Vector3(x, 0.035, 0.17), Color("1a1a1a"))
		var brow := _add(_face, BoxMesh.new(), Vector3(0.17, 0.028, 0.04), Vector3(x, 0.19, 0.17), Color("6e6e78"))
		brow.rotation.z = signf(x) * 0.25
		_brows.append(brow)
	_add(_face, SphereMesh.new(), Vector3(0.09, 0.13, 0.12), Vector3(0, -0.06, 0.16), Color("e0b08c"))
	_mouth = _add(_face, SphereMesh.new(), Vector3(0.2, 0.03, 0.05), Vector3(0, -0.21, 0.14), Color("8c1f33"))


static func _add(to: Node3D, mesh: PrimitiveMesh, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh                  # unit box or unit sphere, scaled
	m.scale = size
	m.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	to.add_child(m)
	return m


## Eyebrows of disappointment.
func glare() -> void:
	_cross = 2.5


func _process(delta: float) -> void:
	_time += delta
	_cross = maxf(0.0, _cross - delta)
	_mouth.scale.y = 0.03 + (0.12 * absf(sin(_time * 17.0)) if talking else 0.0)
	_face.rotation.z = sin(_time * (5.0 if talking else 0.8)) * 0.04
	_face.position.y = -0.05 + (absf(sin(_time * 9.0)) * 0.025 if talking else 0.0)
	for b in _brows:
		b.rotation.z = signf(b.position.x) * (0.55 if _cross > 0.0 else 0.18)
		b.position.y = 0.16 if _cross > 0.0 else 0.2
