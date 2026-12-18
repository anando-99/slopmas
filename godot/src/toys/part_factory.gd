class_name PartFactory
extends RefCounted
## Builds parts and see-through socket outlines from data/toys.json. Design: design/gdd/toy-data.md

var data: GameData
var events: Events
var home: Node3D                   ## parts are added here
var _ghost: StandardMaterial3D


func _init(d: GameData, ev: Events, parent: Node3D) -> void:
	data = d
	events = ev
	home = parent
	_ghost = StandardMaterial3D.new()
	_ghost.albedo_color = Color(1, 1, 1, 0.22)
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.no_depth_test = true    # far-side outlines show through the toy


func make(part_id: String, at: Vector3) -> Part:
	var d: Dictionary = data.parts[part_id]
	var p := Part.new()
	p.collision_layer = Part.LAYER
	p.collision_mask = Part.WORLD | Part.LAYER
	p.contact_monitor = true
	p.max_contacts_reported = 8
	p.mass = d.mass
	p.can_sleep = false            # a sleeping part would not ride the belt
	p.physics_material_override = PhysicsMaterial.new()
	p.physics_material_override.friction = d.get("friction", 0.8)
	p.physics_material_override.bounce = 0.15
	p.add_to_group(&"parts")
	var cs := CollisionShape3D.new()
	cs.shape = _shape(d.shape, d.size)
	p.add_child(cs)
	var look := looks(part_id)
	p.add_child(look)
	p.visuals = [look]
	if part_id == "clown_head":
		p.head = look
	p.setup(data, events, part_id)
	if p.toy != "":
		for s: Dictionary in data.toys[p.toy].sockets:
			p.add_child(_socket(s))
	home.add_child(p)
	p.global_position = at
	return p


## The visible meshes of a part, under one node so effects can squash it.
func looks(part_id: String, ghost := false) -> Node3D:
	var pivot := Node3D.new()
	var meshes: Array = data.parts[part_id].meshes
	for m: Dictionary in ([meshes[0]] if ghost else meshes):
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(m.shape, m.size)
		mi.position = GameData.vec(m.get("pos", [0, 0, 0]))
		if ghost:
			mi.material_override = _ghost
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(m.color)
			mat.roughness = 0.6
			mi.material_override = mat
		pivot.add_child(mi)
	return pivot


func _socket(s: Dictionary) -> Marker3D:
	var m := Marker3D.new()
	var r := GameData.vec(s.get("rot", [0, 0, 0]))
	m.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))), GameData.vec(s.pos))
	m.set_meta(&"part", s.part)
	m.set_meta(&"spins", s.get("spins", false))
	m.add_to_group(&"free_sockets")
	m.add_child(looks(s.part, true))
	return m


static func _shape(kind: String, size: Array) -> Shape3D:
	match kind:
		"box":
			var b := BoxShape3D.new()
			b.size = GameData.vec(size)
			return b
		"cylinder":
			var c := CylinderShape3D.new()
			c.radius = size[0]
			c.height = size[1]
			return c
	var s := SphereShape3D.new()
	s.radius = size[0]
	return s


static func _mesh(kind: String, size: Array) -> Mesh:
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = GameData.vec(size)
			return b
		"cylinder", "cone":
			var c := CylinderMesh.new()
			c.bottom_radius = size[0]
			c.top_radius = 0.0 if kind == "cone" else float(size[0])
			c.height = size[1]
			c.radial_segments = 12
			c.rings = 1
			return c
	var s := SphereMesh.new()
	s.radius = size[0]
	s.height = size[0] * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s
