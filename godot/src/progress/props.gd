class_name Props
extends RefCounted
## Little cartoon objects made from data: a list of shapes like ["box", sx, sy, sz, x, y, z, "color", glow, rx, ry, rz] (sizes in metres),
## or ["kface", size, flat, x, y, z] for Kevin's face. No collisions: these are only to look at.


static func color(c: String) -> Color:
	return Color(c) if c.length() == 6 or c.length() == 8 else Color.WHITE


## Build the shapes under `parent`. Returns the meshes in order.
static func build(parent: Node3D, specs: Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for s: Array in specs:
		var shape := String(s[0])
		if shape == "kface":
			out.append(Kevin.face(parent, Vector3(float(s[3]), float(s[4]), float(s[5])), float(s[1]), float(s[2])))
			continue
		var m: PrimitiveMesh
		match shape:
			"sph":
				m = SphereMesh.new()
			"cyl":
				m = CylinderMesh.new()
			"cone":
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				m = c
			_:
				m = BoxMesh.new()
		if m is CylinderMesh:
			(m as CylinderMesh).height = 1.0
			(m as CylinderMesh).radial_segments = 16
			(m as CylinderMesh).bottom_radius = 0.5
			if shape == "cyl":
				(m as CylinderMesh).top_radius = 0.5
		elif m is SphereMesh:
			(m as SphereMesh).height = 1.0
			(m as SphereMesh).radius = 0.5
		var node := Toon.blob(parent, m, Vector3(float(s[1]), float(s[2]), float(s[3])), Vector3(float(s[4]), float(s[5]), float(s[6])), color(String(s[7])), float(s[8]) if s.size() > 8 else 0.0)
		if s.size() > 11:
			node.rotation_degrees = Vector3(float(s[9]), float(s[10]), float(s[11]))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(node)
	return out


## A static box that things can rest on.
static func solid(parent: Node3D, size: Vector3, at: Vector3, col: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Part.WORLD
	b.collision_mask = 0
	b.position = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	Toon.blob(b, BoxMesh.new(), size, Vector3.ZERO, col)
	parent.add_child(b)
	return b


## A sign of words in the room.
static func label(parent: Node3D, text: String, at: Vector3, size: int, col: Color, glow := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.BOLD
	l.font_size = size
	l.pixel_size = 0.0035
	l.modulate = col
	l.outline_size = 0
	l.shaded = not glow
	l.position = at
	l.width = 520
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
