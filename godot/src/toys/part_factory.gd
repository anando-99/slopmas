class_name PartFactory
extends RefCounted
## Builds parts and see-through socket outlines from data/toys.json. Design: design/gdd/toy-data.md

const MODELS := "res://assets/models/gifts/%s.glb"      ## one model per part id; without one the JSON meshes are used

static var _cache := {}            ## part id -> [{name, mesh, xform, mats}], built once
static var _toon := {}             ## colour -> shared Toon material
static var _phys_mats := {}        ## friction_bounce -> shared PhysicsMaterial
static var _shapes := {}           ## kind_size -> shared Shape3D
static var _meshes := {}           ## kind_size -> shared primitive Mesh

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
	_ghost.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # ...but not through the whole workshop
	_ghost.distance_fade_max_distance = 2.2
	_ghost.distance_fade_min_distance = 3.2


func make(part_id: String, at: Vector3) -> Part:
	var d: Dictionary = data.parts[part_id]
	var p := Part.new()
	p.collision_layer = Part.LAYER
	p.collision_mask = Part.WORLD | Part.LAYER
	p.contact_monitor = true
	p.max_contacts_reported = 8
	p.mass = d.mass
	p.can_sleep = false            # a sleeping part would not ride the belt, and would hang in the air when what it lies on goes
	p.physics_material_override = _phys_mat(float(d.get("friction", 0.8)), 0.15)
	p.add_to_group(&"parts")
	var cs := CollisionShape3D.new()
	cs.shape = _shape(d.shape, d.size)
	cs.set_meta(&"part", part_id)  # a part can be taken out of a toy again: see Part.eject
	p.add_child(cs)
	var look := looks(part_id)
	p.add_child(look)
	p.visuals = [look]
	if d.get("head", false):
		p.head = look
	if d.get("slippery", false):
		p.add_to_group(&"slippery")
	if part_id == "fish":
		p.add_to_group(&"fish")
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
	pivot.set_meta(&"part", part_id)
	var model := [] if ghost else _model(part_id)
	for e: Dictionary in model:
		var node := MeshInstance3D.new()
		node.name = e.name
		node.mesh = e.mesh
		node.transform = e.xform
		for i in (e.mats as Array).size():
			node.set_surface_override_material(i, e.mats[i])
		pivot.add_child(node)
	if not model.is_empty():
		return pivot
	var meshes: Array = data.parts[part_id].meshes
	for m: Dictionary in ([meshes[0]] if ghost else meshes):
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(m.shape, m.size)
		mi.position = GameData.vec(m.get("pos", [0, 0, 0]))
		mi.scale = GameData.vec(m.get("scale", [1, 1, 1]))
		if ghost:
			mi.material_override = _ghost
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = Toon.mat(Color(m.color))
		pivot.add_child(mi)
	return pivot


## The meshes of a part's glb as plain data, so a look is cheap to make: no scene is instanced twice.
static func _model(part_id: String) -> Array:
	if _cache.has(part_id):
		return _cache[part_id]
	var out := []
	if ResourceLoader.exists(MODELS % part_id):
		var root: Node = (load(MODELS % part_id) as PackedScene).instantiate()
		_collect(root, Transform3D.IDENTITY, out)
		root.free()
	_cache[part_id] = out
	return out


static func _collect(n: Node, up: Transform3D, out: Array) -> void:
	var here := up
	if n is Node3D:
		here = up * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		var mats := []
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			mats.append(_skin(src.albedo_color if src is BaseMaterial3D else Color.WHITE))
		out.append({"name": n.name, "mesh": mesh, "xform": here, "mats": mats})
	for c in n.get_children():
		_collect(c, here, out)


## Every model colour goes through the toon look, so it matches the rest of the room.
static func _skin(c: Color) -> StandardMaterial3D:
	if not _toon.has(c):
		var m := Toon.mat(c)
		if c.a < 0.99:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_toon[c] = m
	return _toon[c]


## Give a toy an empty socket again, outline and all.
func reopen(toy: Part, s: Dictionary) -> void:
	toy.add_child(_socket(s))


func _socket(s: Dictionary) -> Marker3D:
	var m := Marker3D.new()
	var r := GameData.vec(s.get("rot", [0, 0, 0]))
	m.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))), GameData.vec(s.pos))
	m.set_meta(&"part", s.part)
	m.set_meta(&"spins", s.get("spins", false))
	m.set_meta(&"socket", s)       # kept so a part that falls out can be given its place back
	m.add_to_group(&"free_sockets")
	m.add_child(looks(s.part, true))
	return m


static func _phys_mat(friction: float, bounce: float) -> PhysicsMaterial:
	var key := "%d_%d" % [int(roundf(friction * 1000.0)), int(roundf(bounce * 1000.0))]
	if _phys_mats.has(key):
		return _phys_mats[key] as PhysicsMaterial
	var pm := PhysicsMaterial.new()
	pm.friction = friction
	pm.bounce = bounce
	_phys_mats[key] = pm
	return pm


static func _shape(kind: String, size: Array) -> Shape3D:
	var key := "%s_%s" % [kind, str(size)]
	if _shapes.has(key):
		return _shapes[key] as Shape3D
	var sh: Shape3D
	match kind:
		"box":
			var b := BoxShape3D.new()
			b.size = GameData.vec(size)
			sh = b
		"cylinder":
			var c := CylinderShape3D.new()
			c.radius = size[0]
			c.height = size[1]
			sh = c
		_:
			var s := SphereShape3D.new()
			s.radius = size[0]
			sh = s
	_shapes[key] = sh
	return sh


static func _mesh(kind: String, size: Array) -> Mesh:
	var key := "%s_%s" % [kind, str(size)]
	if _meshes.has(key):
		return _meshes[key] as Mesh
	var m: Mesh
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = GameData.vec(size)
			m = b
		"cylinder", "cone":
			var c := CylinderMesh.new()
			c.bottom_radius = size[0]
			c.top_radius = 0.0 if kind == "cone" else float(size[0])
			c.height = size[1]
			c.radial_segments = 20
			c.rings = 1
			m = c
		_:
			var s := SphereMesh.new()
			s.radius = size[0]
			s.height = size[0] * 2.0
			s.radial_segments = 20
			s.rings = 10
			m = s
	_meshes[key] = m
	return m
