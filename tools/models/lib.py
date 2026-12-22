"""Tiny modelling kit for Blender: build in Godot's axes (Y up, front +Z), export one glb per part.
Run through gifts.py: blender -b -P tools/models/gifts.py -- <out dir> [part ids]"""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, Euler

_mats = {}


def reset():
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.object.delete()
	for blk in (bpy.data.meshes, bpy.data.curves, bpy.data.materials):
		for b in list(blk):
			blk.remove(b)
	_mats.clear()


def lin(v):
	return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def material(c):
	"""'rrggbb' or 'rrggbbaa' (alpha under ff means see-through)."""
	if c in _mats:
		return _mats[c]
	m = bpy.data.materials.new(c)
	m.use_nodes = True
	b = m.node_tree.nodes["Principled BSDF"]
	r, g, bl = [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	a = int(c[6:8], 16) / 255 if len(c) == 8 else 1.0
	b.inputs["Base Color"].default_value = (lin(r), lin(g), lin(bl), a)
	b.inputs["Roughness"].default_value = 0.6
	b.inputs["Alpha"].default_value = a
	if a < 1.0:
		m.blend_method = 'BLEND' if hasattr(m, 'blend_method') else None
	_mats[c] = m
	return m


def _axis(axis):
	return {'z': Matrix.Identity(3), 'y': Matrix.Rotation(math.radians(-90), 3, 'X'), 'x': Matrix.Rotation(math.radians(90), 3, 'Y')}[axis]


def _only(o):
	bpy.ops.object.select_all(action='DESELECT')
	bpy.context.view_layer.objects.active = o
	o.select_set(True)


class Builder:
	def __init__(self):
		self.objs = []

	def _fin(self, o, c, bevel=0.0, smooth=True, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), axis='z'):
		R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix() @ _axis(axis)
		o.rotation_euler = R.to_euler()
		o.scale = scale
		o.location = loc
		_only(o)
		bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
		if bevel > 0:
			md = o.modifiers.new('b', 'BEVEL')
			md.width = bevel
			md.segments = 3
			md.limit_method = 'ANGLE'
			md.angle_limit = math.radians(35)
			bpy.ops.object.modifier_apply(modifier=md.name)
		if smooth:
			try:
				bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
			except Exception:
				bpy.ops.object.shade_smooth()
		o.data.materials.append(material(c))
		self.objs.append(o)
		return o

	def ball(self, r, loc, c, s=(1, 1, 1), rot=(0, 0, 0), seg=None):
		seg = seg or (10 if r < 0.03 else 14 if r < 0.07 else 22)
		bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(5, seg // 2), radius=r)
		return self._fin(bpy.context.object, c, 0, True, loc, rot, s)

	def box(self, size, loc, c, bevel=0.012, rot=(0, 0, 0)):
		bpy.ops.mesh.primitive_cube_add(size=1)
		return self._fin(bpy.context.object, c, min(bevel, min(size) * 0.45), True, loc, rot, size)

	def cyl(self, r, h, loc, c, axis='y', r2=None, bevel=0.006, seg=None, rot=(0, 0, 0), smooth=True):
		seg = seg or (12 if r < 0.04 else 18 if r < 0.1 else 28)
		bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=(r if r2 is None else r2), depth=h)
		b = 0 if (r2 is not None and r2 < r * 0.2) else min(bevel, r * 0.4, h * 0.4)
		return self._fin(bpy.context.object, c, b, smooth, loc, rot, (1, 1, 1), axis)

	def torus(self, R, r, loc, c, axis='y', s=(1, 1, 1), rot=(0, 0, 0)):
		bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=28, minor_segments=10)
		return self._fin(bpy.context.object, c, 0, True, loc, rot, s, axis)

	def mesh(self, verts, faces, c, loc=(0, 0, 0), rot=(0, 0, 0), flat=False, bevel=0.0):
		me = bpy.data.meshes.new('m')
		me.from_pydata([tuple(v) for v in verts], [], faces)
		me.update()
		o = bpy.data.objects.new('m', me)
		bpy.context.collection.objects.link(o)
		return self._fin(o, c, bevel, not flat, loc, rot)

	def prism(self, pts, thick, loc, c, plane='xy', rot=(0, 0, 0), bevel=0.006):
		"""Flat shape from 2D points, extruded `thick` (centred)."""
		n = len(pts)
		h = thick / 2.0
		def p3(u, v, w):
			return {'xy': (u, v, w), 'xz': (u, w, v), 'yz': (w, u, v)}[plane]
		verts = [p3(u, v, -h) for u, v in pts] + [p3(u, v, h) for u, v in pts]
		faces = [list(range(n - 1, -1, -1)), list(range(n, 2 * n))]
		for i in range(n):
			j = (i + 1) % n
			faces.append([i, j, n + j, n + i])
		o = self.mesh(verts, faces, c, loc, rot, False, bevel)
		bpy.ops.object.select_all(action='DESELECT')
		_only(o)
		bpy.ops.object.mode_set(mode='EDIT')
		bpy.ops.mesh.select_all(action='SELECT')
		bpy.ops.mesh.normals_make_consistent(inside=False)
		bpy.ops.object.mode_set(mode='OBJECT')
		return o

	def tube(self, pts, radii, c, loc=(0, 0, 0), rot=(0, 0, 0), res=6, caps=True):
		"""A bent tube through points, with a radius at each point (banana, tail, helix)."""
		cu = bpy.data.curves.new('t', 'CURVE')
		cu.dimensions = '3D'
		cu.bevel_depth = 1.0
		cu.bevel_resolution = res // 2
		cu.use_fill_caps = caps
		cu.resolution_u = 6
		sp = cu.splines.new('POLY')
		sp.points.add(len(pts) - 1)
		for i, p in enumerate(pts):
			sp.points[i].co = (p[0], p[1], p[2], 1.0)
			sp.points[i].radius = radii[i] if isinstance(radii, (list, tuple)) else radii
		o = bpy.data.objects.new('t', cu)
		bpy.context.collection.objects.link(o)
		_only(o)
		bpy.ops.object.convert(target='MESH')
		o = bpy.context.object
		return self._fin(o, c, 0, True, loc, rot)

	def helix(self, R, r, h, turns, loc, c, axis='y', n=14):
		pts = []
		total = int(turns * n)
		for i in range(total + 1):
			a = i / n * math.tau
			pts.append((R * math.cos(a), (i / total - 0.5) * h, R * math.sin(a)))
		return self.tube(pts, r, c, loc, (0, 0, 0), 8)

	def jitter(self, o, amount, seed=1):
		random.seed(seed)
		me = o.data
		for v in me.vertices:
			v.co += Vector([random.uniform(-amount, amount) for _ in range(3)])
		me.update()

	def rock(self, r, loc, c, s=(1, 1, 1), jit=0.25, seed=1):
		bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r)
		o = bpy.context.object
		self.jitter(o, r * jit, seed)
		return self._fin(o, c, 0, False, loc, (0, 0, 0), s)

	def join(self, name, pivot=None):
		for o in self.objs:
			o.select_set(False)
		bpy.ops.object.select_all(action='DESELECT')
		for o in self.objs:
			o.select_set(True)
		bpy.context.view_layer.objects.active = self.objs[0]
		if len(self.objs) > 1:
			bpy.ops.object.join()
		o = bpy.context.object
		o.name = name
		o.data.name = name
		if pivot is not None:
			bpy.context.scene.cursor.location = pivot
			bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
			bpy.context.scene.cursor.location = (0, 0, 0)
		self.objs = []
		return o


def export(objs, path):
	bpy.ops.object.select_all(action='DESELECT')
	for o in objs:
		o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=False, export_cameras=False,
		export_lights=False, export_apply=False, export_materials='EXPORT', export_extras=False, export_animations=False)
