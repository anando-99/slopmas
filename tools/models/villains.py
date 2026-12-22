"""The four visitors: Krampus, Humbug, the Yule Cat and Mari Lwyd, as animated-part glb models.
Run: blender -b -P tools/models/villains.py -- [name ...] [--preview dir]   (no name = all four)
Blender: z up, the character faces -y (that is +z in Godot). Character's left is +x. Pivots (empties) sit at the joints
and carry the names the game animates: head, jaw, tongue, arm_l, arm_r, leg_l, leg_r, tail ...
A material whose name ends in _glow becomes emissive in the game."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models", "villains")
V = Vector
_mats = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()


def mat(color, glow=False):
    key = (color, glow)
    if key in _mats:
        return _mats[key]
    c = [(int(color[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)]
    m = bpy.data.materials.new(("c_" + color) + ("_glow" if glow else ""))
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (c[0], c[1], c[2], 1)
    b.inputs["Roughness"].default_value = 0.6
    if glow:
        b.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1)
        b.inputs["Emission Strength"].default_value = 2.0
    m.diffuse_color = (c[0], c[1], c[2], 1)
    _mats[key] = m
    return m


def pivot(name, loc, parent=None):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bpy.context.view_layer.update()
    _attach(o, parent)
    bpy.context.view_layer.update()
    return o


def _attach(o, parent):
    if parent is not None:
        o.parent = parent
        o.matrix_parent_inverse = parent.matrix_world.inverted()


def _finish(name, bm, color, parent, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), glow=False, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    me.materials.append(mat(color, glow))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    o.scale = scale
    bpy.context.view_layer.update()
    _attach(o, parent)
    return o


def sph(name, loc, size, color, parent=None, rot=(0, 0, 0), glow=False, seg=11, ring=7):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=ring, radius=1.0)
    return _finish(name, bm, color, parent, loc, rot, size if hasattr(size, "__len__") else (size,) * 3, glow)


def cone(name, loc, r1, r2, h, color, parent=None, rot=(0, 0, 0), seg=10, scale=(1, 1, 1), smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h)
    return _finish(name, bm, color, parent, loc, rot, scale, False, smooth)


def box(name, loc, size, color, parent=None, rot=(0, 0, 0), bevel=0.0, glow=False):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES")
    return _finish(name, bm, color, parent, loc, rot, (1, 1, 1), glow, smooth=bevel > 0)


def torus(name, loc, big, small, color, parent=None, rot=(0, 0, 0), seg=12, tseg=6, scale=(1, 1, 1)):
    bm = bmesh.new()
    verts = []
    for i in range(seg):
        a = i / seg * math.tau
        ring = []
        for j in range(tseg):
            b = j / tseg * math.tau
            r = big + small * math.cos(b)
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), small * math.sin(b))))
        verts.append(ring)
    for i in range(seg):
        for j in range(tseg):
            bm.faces.new((verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % tseg], verts[i][(j + 1) % tseg]))
    return _finish(name, bm, color, parent, loc, rot, scale)


def tube(name, pts, radii, color, parent=None, seg=8, glow=False, flat=None):
    """A tapering tube through world points. `flat` squashes it into a ribbon: (width scale, thickness scale)."""
    pts = [V(p) for p in pts]
    bm = bmesh.new()
    rings = []
    up = V((0, 0, 1))
    prev = None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = up if abs(d.dot(up)) < 0.9 else V((1, 0, 0))
        x = d.cross(ref).normalized() if prev is None else (prev - d * prev.dot(d)).normalized()
        prev = x
        y = d.cross(x).normalized()
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        fx, fy = flat if flat else (1, 1)
        ring = []
        for k in range(seg):
            a = k / seg * math.tau
            ring.append(bm.verts.new(p + x * (math.cos(a) * r * fx) + y * (math.sin(a) * r * fy)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    for ring, end in ((rings[0], pts[0]), (rings[-1], pts[-1])):
        c = bm.verts.new(end)
        for k in range(seg):
            bm.faces.new((ring[k], ring[(k + 1) % seg], c) if ring is rings[-1] else (ring[(k + 1) % seg], ring[k], c))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    return _finish(name, bm, color, parent, glow=glow)


def arc(a, b, c, n=7):
    """Points along a quadratic curve a -> c bending towards b."""
    a, b, c = V(a), V(b), V(c)
    return [(1 - t) ** 2 * a + 2 * (1 - t) * t * b + t * t * c for t in [i / (n - 1) for i in range(n)]]


def cloth(name, profile, folds, color, parent=None, seg=24, hem=0.0, fold_amp=0.07, ring_wobble=0.0):
    """A draped sheet: profile = [(z, radius)] bottom to top, folds around it, a wavy hem."""
    bm = bmesh.new()
    rings = []
    for zi, (z, r) in enumerate(profile):
        ring = []
        for k in range(seg):
            a = k / seg * math.tau
            f = 1 + fold_amp * math.sin(a * folds + zi * 0.4) * (1 - zi / len(profile))
            zz = z + (hem * math.sin(a * folds * 0.5 + 1.0) if zi == 0 else 0)
            rr = r * f
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a) * 0.9, zz)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    c = bm.verts.new((0, 0, profile[-1][0] + 0.02))
    for k in range(seg):
        bm.faces.new((rings[-1][(k + 1) % seg], rings[-1][k], c))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    o = _finish(name, bm, color, parent, smooth=True)
    o.data.materials[0].use_backface_culling = False
    return o


def mirror(fn, **kw):
    """Call fn once for the character's left (+x) and once for the right (-x)."""
    for side, tag in ((1, "l"), (-1, "r")):
        fn(side, tag, **kw)


def count_tris():
    t = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            t += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return t


# ================================================================ krampus
def krampus():
    fur, fur2, face, bone = "3a2b22", "5b4234", "7b4f3d", "ece1c4"
    body = pivot("body", (0, 0.1, 1.0))
    sph("torso", (0, 0, 1.55), (0.72, 0.56, 0.82), fur, body)
    sph("chest", (0, -0.4, 1.72), (0.5, 0.3, 0.5), fur2, body)
    sph("belly", (0, -0.42, 1.18), (0.5, 0.3, 0.38), fur2, body)
    # shaggy fur: cones hanging off the shoulders, hips and back
    n = 0
    for (x, y, z, h) in [(-0.8, 0.1, 2.0, 0.6), (0.8, 0.1, 2.0, 0.6), (-0.65, 0.4, 1.9, 0.7), (0.65, 0.4, 1.9, 0.7), (0, 0.5, 2.2, 0.5),
                         (-0.4, 0.5, 1.2, 0.6), (0.4, 0.5, 1.2, 0.6), (-0.6, 0.1, 1.15, 0.5), (0.6, 0.1, 1.15, 0.5), (-0.35, -0.45, 1.0, 0.45), (0.35, -0.45, 1.0, 0.45), (0, -0.5, 0.95, 0.4)]:
        cone("shag%d" % n, (x, y, z - h / 2.0), 0.17, 0.0, h, fur2 if n % 2 else fur, body, rot=(math.pi, 0, 0), seg=5, smooth=False)
        n += 1
    for k in range(5):
        a = k / 5.0 * math.tau
        cone("mane%d" % k, (0.45 * math.cos(a), 0.35 + 0.3 * math.sin(a), 2.42), 0.14, 0.0, 0.34, fur2, body, rot=(-0.4 * math.sin(a), 0.4 * math.cos(a), 0), seg=5, smooth=False)
    # hips and the belt with its bells
    sph("hips", (0, 0, 1.02), (0.55, 0.42, 0.34), fur, body)
    box("belt", (0, -0.1, 1.28), (1.2, 0.9, 0.12), "7a2a20", body, bevel=0.03)
    box("buckle", (0, -0.58, 1.28), (0.24, 0.05, 0.2), "f2c21a", body, bevel=0.015)
    for i, x in enumerate((-0.45, -0.22, 0.22, 0.45)):
        sph("belt_bell%d" % i, (x, -0.55, 1.12), (0.09, 0.09, 0.1), "f2c21a", body)
        box("belt_slit%d" % i, (x, -0.63, 1.1), (0.012, 0.01, 0.07), "6b4a05", body)
    # bandolier of bells
    tube("strap", [(-0.5, -0.1, 2.15), (-0.3, -0.5, 1.75), (0.05, -0.62, 1.45), (0.5, -0.4, 1.12)], 0.045, "7a2a20", body, seg=6, flat=(2.0, 0.5))
    for i, (x, y, z) in enumerate([(-0.3, -0.52, 1.72), (-0.1, -0.6, 1.55), (0.12, -0.6, 1.4), (0.34, -0.5, 1.24)]):
        sph("bell%d" % i, (x, y, z - 0.08), (0.095, 0.095, 0.11), "f2c21a", body)
        box("bellslit%d" % i, (x, y - 0.09, z - 0.1), (0.014, 0.01, 0.075), "6b4a05", body)
    # a tie, a lanyard and a badge: he has a KPI
    box("tie_knot", (0, -0.66, 1.96), (0.1, 0.06, 0.09), "c8222a", body, bevel=0.01)
    box("tie", (0, -0.7, 1.74), (0.16, 0.03, 0.4), "c8222a", body, rot=(0.1, 0, 0), bevel=0.01)
    tube("lanyard", [(-0.35, -0.3, 2.2), (-0.25, -0.62, 1.9), (-0.12, -0.7, 1.5)], 0.02, "2e9e4f", body, seg=4, flat=(2.5, 0.6))
    tube("lanyard2", [(0.35, -0.3, 2.2), (0.25, -0.62, 1.9), (0.12, -0.7, 1.5)], 0.02, "2e9e4f", body, seg=4, flat=(2.5, 0.6))
    box("badge", (0, -0.72, 1.42), (0.28, 0.025, 0.2), "f6f6ee", body, bevel=0.01)
    box("badge_photo", (-0.06, -0.74, 1.44), (0.08, 0.01, 0.09), "7b4f3d", body)
    box("badge_stripe", (0.05, -0.74, 1.4), (0.12, 0.01, 0.025), "2b2b33", body)
    # sack on the back, on its own so the game can pick it up
    sack = pivot("sack", (0, 0.62, 1.2), body)
    sph("sack_belly", (0, 0.75, 1.45), (0.55, 0.42, 0.72), "b38d58", sack)
    cone("sack_neck", (0, 0.72, 2.1), 0.2, 0.1, 0.36, "b38d58", sack)
    torus("sack_rope", (0, 0.72, 2.0), 0.19, 0.035, "6b4a2b", sack, seg=10, tseg=5)
    cone("sack_ear_l", (0.1, 0.72, 2.38), 0.1, 0.0, 0.2, "b38d58", sack, rot=(0, 0.3, 0), seg=6)
    cone("sack_ear_r", (-0.1, 0.72, 2.38), 0.1, 0.0, 0.2, "b38d58", sack, rot=(0, -0.3, 0), seg=6)
    box("sack_patch", (0.2, 0.34, 1.5), (0.26, 0.02, 0.26), "7b3a3a", sack, rot=(0, 0, 0.2))
    box("sack_stitch", (0.2, 0.33, 1.5), (0.18, 0.01, 0.01), "e8d9b0", sack, rot=(0, 0, 0.2))
    # head
    head = pivot("head", (0, -0.35, 2.15), body)
    sph("skull", (0, -0.45, 2.3), (0.4, 0.44, 0.42), face, head)
    sph("snout", (0, -0.92, 2.15), (0.22, 0.4, 0.2), face, head, rot=(-0.12, 0, 0))
    sph("nose", (0, -1.28, 2.2), (0.12, 0.1, 0.1), "1d1512", head)
    for s, t in ((1, "l"), (-1, "r")):
        sph("nostril_" + t, (s * 0.05, -1.36, 2.2), (0.025, 0.02, 0.03), "000000", head)
    jaw = pivot("jaw", (0, -0.78, 2.0), head)
    sph("jaw_bone", (0, -0.98, 1.97), (0.17, 0.34, 0.09), face, jaw)
    box("mouth_in", (0, -1.0, 2.04), (0.28, 0.5, 0.03), "4a0f1a", jaw)
    for s in (1, -1):
        cone("tusk_%d" % s, (s * 0.12, -1.18, 2.1), 0.035, 0.0, 0.18, "fff6e0", jaw, seg=5)
        cone("fang_%d" % s, (s * 0.08, -1.3, 2.1), 0.025, 0.0, 0.1, "fff6e0", jaw, seg=5)
    beard = [(0.0, -1.12, 1.8, 0.1), (0.1, -1.0, 1.82, 0.08), (-0.1, -1.0, 1.82, 0.08), (0.0, -0.9, 1.78, 0.1)]
    for i, (x, y, z, r) in enumerate(beard):
        cone("beard%d" % i, (x, y, z), r, 0.0, 0.34, fur, jaw, rot=(math.pi, 0, 0), seg=5)
    tongue = pivot("tongue", (0, -1.05, 1.99), head)
    tube("tongue_body", arc((0, -1.05, 1.99), (0, -1.45, 1.8), (0.0, -1.55, 1.25), 8), [0.06, 0.07, 0.07, 0.065, 0.06, 0.05, 0.045, 0.04], "d6204a", tongue, seg=7, flat=(1.4, 0.55))
    sph("tongue_tip", (0, -1.55, 1.22), (0.07, 0.05, 0.09), "d6204a", tongue)
    for s, t in ((1, "l"), (-1, "r")):
        sph("eye_" + t, (s * 0.22, -0.78, 2.48), (0.1, 0.07, 0.1), "ffd21a", head, glow=True)
        box("pupil_" + t, (s * 0.22, -0.84, 2.48), (0.085, 0.015, 0.03), "120808", head)
        box("brow_" + t, (s * 0.2, -0.8, 2.64), (0.36, 0.1, 0.1), fur, head, rot=(0, -s * 0.6, 0), bevel=0.02)
        torus("glasses_" + t, (s * 0.22, -0.88, 2.48), 0.115, 0.012, "1c1c22", head, rot=(math.pi / 2, 0, 0), seg=14, tseg=4)
        cone("temple_" + t, (s * 0.35, -0.62, 2.48), 0.012, 0.012, 0.4, "1c1c22", head, rot=(math.pi / 2, 0, 0), seg=4)
        sph("ear_" + t, (s * 0.52, -0.34, 2.36), (0.17, 0.08, 0.07), face, head, rot=(0, 0, s * -0.4))
        sph("ear_in_" + t, (s * 0.52, -0.37, 2.36), (0.12, 0.05, 0.04), "d9a08a", head, rot=(0, 0, s * -0.4))
        tube("horn_" + t, arc((s * 0.24, -0.4, 2.6), (s * 0.95, -0.25, 2.7), (s * 0.7, -1.05, 3.25), 9), [0.15, 0.14, 0.125, 0.11, 0.095, 0.075, 0.055, 0.035, 0.01], bone, head, seg=6)
        for k in range(3):
            tt = 0.2 + k * 0.22
            p = arc((s * 0.24, -0.4, 2.6), (s * 0.95, -0.25, 2.7), (s * 0.7, -1.05, 3.25), 9)[int(tt * 8) + 1]
            torus("horn_ring%d_%s" % (k, t), tuple(p), 0.12 - k * 0.018, 0.02, "cdbf9a", head, rot=(0.3, s * 0.5, 0), seg=8, tseg=4)
    box("bridge", (0, -0.9, 2.5), (0.12, 0.012, 0.012), "1c1c22", head)
    box("pen", (0.47, -0.4, 2.52), (0.02, 0.02, 0.22), "2a5bd7", head, rot=(0.2, 0, -0.4))
    # arms
    def arm(s, t):
        a = pivot("arm_" + t, (s * 0.8, 0.0, 2.0), body)
        tube("upper_" + t, [(s * 0.8, 0, 2.0), (s * 0.95, -0.05, 1.5), (s * 1.0, -0.12, 1.0)], [0.22, 0.18, 0.15], fur, a, seg=6)
        sph("shoulder_" + t, (s * 0.8, 0, 2.0), (0.27, 0.26, 0.26), fur2, a)
        tube("fore_" + t, [(s * 1.0, -0.12, 1.0), (s * 1.0, -0.22, 0.6), (s * 0.98, -0.28, 0.32)], [0.15, 0.14, 0.12], fur, a, seg=6)
        sph("hand_" + t, (s * 0.98, -0.3, 0.2), (0.17, 0.16, 0.2), face, a)
        for k, dx in enumerate((-0.09, 0.0, 0.09)):
            cone("claw%d_%s" % (k, t), (s * 0.98 + dx, -0.4, 0.05), 0.035, 0.0, 0.2, bone, a, rot=(math.pi / 2 + 0.5, 0, 0), seg=5)
        for k, z in enumerate((0.38, 0.5)):
            torus("chain%d_%s" % (k, t), (s * 0.99, -0.27, z), 0.14, 0.03, "a0a6ae", a, rot=(0.15, 0, 0), seg=10, tseg=4)
        if s < 0:                       # the birch switch
            tube("switch", [(s * 0.98, -0.3, 0.25), (s * 1.0, -0.5, 0.85), (s * 1.05, -0.8, 1.6)], 0.04, "6b4a2b", a, seg=6)
            for k, (dx, dy) in enumerate(((0.0, 0), (0.18, -0.08), (-0.16, -0.06), (0.08, -0.2), (-0.06, 0.12))):
                tube("twig%d" % k, [(s * 1.05, -0.8, 1.55), (s * 1.05 + dx * 1.4, -0.85 + dy, 1.9), (s * 1.05 + dx * 2.0, -0.9 + dy * 1.5, 2.2)], [0.025, 0.018, 0.005], "8a6a3a", a, seg=4)
        else:                           # the coffee
            cone("mug", (s * 0.98, -0.44, 0.22), 0.1, 0.09, 0.2, "f5f5ee", a, seg=12)
            torus("mug_handle", (s * 0.98 + 0.1, -0.44, 0.22), 0.06, 0.016, "f5f5ee", a, rot=(math.pi / 2, 0, 0), seg=8, tseg=4)
            cone("mug_band", (s * 0.98, -0.44, 0.22), 0.103, 0.093, 0.05, "d0202a", a, seg=12)
            cone("coffee", (s * 0.98, -0.44, 0.32), 0.085, 0.085, 0.01, "2b1a10", a, seg=12)
    mirror(arm)

    def leg(s, t):
        l = pivot("leg_" + t, (s * 0.34, 0.05, 1.05), body)
        tube("thigh_" + t, [(s * 0.34, 0.05, 1.1), (s * 0.36, 0.22, 0.75), (s * 0.36, 0.3, 0.55)], [0.26, 0.22, 0.16], fur, l, seg=6)
        tube("shin_" + t, [(s * 0.36, 0.3, 0.55), (s * 0.36, 0.12, 0.3), (s * 0.36, 0.02, 0.1)], [0.13, 0.1, 0.07], fur, l, seg=6)
        sph("hoof_" + t, (s * 0.36, -0.07, 0.07), (0.12, 0.2, 0.08), "17110e", l)
        sph("fluff_" + t, (s * 0.36, 0.3, 0.55), (0.2, 0.2, 0.22), fur2, l)
    mirror(leg)
    cone("tail", (0, 0.62, 1.05), 0.12, 0.0, 0.35, fur, body, rot=(-2.2, 0, 0), seg=6)
    head.scale = (1.35, 1.35, 1.35)


# ================================================================ humbug
def humbug():
    grey, grey2, purple, suit, suit2 = "cbc8c0", "a9a69f", "8a55c8", "5a3f8f", "7a5cb8"
    body = pivot("body", (0, 0, 1.18))
    sph("torso", (0, 0, 1.6), (0.3, 0.2, 0.6), suit, body)
    box("jacket_front", (0, -0.12, 1.5), (0.34, 0.05, 0.85), suit2, body, bevel=0.015)
    for i, z in enumerate((1.75, 1.55, 1.35)):
        sph("button%d" % i, (0, -0.16, z), (0.045, 0.02, 0.045), "f2c21a", body)
        box("strain%d" % i, (0.06, -0.17, z), (0.1, 0.01, 0.012), "1b1830", body, rot=(0, 0, 0.5))
    for s in (1, -1):
        box("lapel_%d" % s, (s * 0.12, -0.15, 1.82), (0.1, 0.03, 0.35), suit2, body, rot=(0, s * 0.3, s * 0.25), bevel=0.01)
        sph("shoulder_%d" % s, (s * 0.32, 0, 2.05), (0.15, 0.14, 0.14), suit, body)
    box("shirt", (0, -0.14, 1.95), (0.14, 0.03, 0.2), "f5f1e2", body)
    box("tie", (0, -0.17, 1.8), (0.07, 0.025, 0.2), "f2c21a", body, bevel=0.008)
    box("tie_short", (0, -0.17, 1.7), (0.05, 0.02, 0.1), "f2c21a", body)
    box("badge", (-0.14, -0.17, 1.6), (0.12, 0.015, 0.08), "f2c21a", body)
    box("badge_text", (-0.14, -0.18, 1.6), (0.07, 0.01, 0.015), "2b2b33", body)
    sph("hips", (0, 0, 1.15), (0.26, 0.17, 0.2), suit, body)
    head = pivot("head", (0, 0, 2.2), body)
    tube("neck", [(0, 0, 2.0), (0.0, -0.02, 2.15), (0, -0.05, 2.32)], [0.09, 0.07, 0.07], grey, head, seg=8)
    box("collar", (0, -0.03, 2.03), (0.26, 0.2, 0.06), "f5f1e2", head, bevel=0.015)
    sph("face", (0, -0.08, 2.62), (0.25, 0.26, 0.4), grey, head)
    sph("cheek_l", (0.12, -0.2, 2.5), (0.12, 0.08, 0.17), grey2, head)
    sph("cheek_r", (-0.12, -0.2, 2.5), (0.12, 0.08, 0.17), grey2, head)
    cone("nose", (0, -0.36, 2.55), 0.08, 0.03, 0.34, purple, head, rot=(math.pi / 2 + 0.55, 0, 0), seg=8)
    sph("nose_tip", (0, -0.46, 2.4), (0.075, 0.07, 0.07), purple, head)
    box("mouth", (0, -0.27, 2.32), (0.2, 0.025, 0.03), "2a1a2e", head)
    for s in (1, -1):
        box("mouth_corner_%d" % s, (s * 0.115, -0.27, 2.29), (0.07, 0.025, 0.025), "2a1a2e", head, rot=(0, s * -0.7, 0))
        sph("eye_" + ("l" if s > 0 else "r"), (s * 0.11, -0.28, 2.66), (0.075, 0.04, 0.075), "f6f2e2", head)
        sph("pupil_" + ("l" if s > 0 else "r"), (s * 0.11, -0.315, 2.64), (0.03, 0.015, 0.035), "111111", head)
        sph("lid_" + ("l" if s > 0 else "r"), (s * 0.11, -0.285, 2.7), (0.088, 0.05, 0.05), grey2, head)
        sph("bag_" + ("l" if s > 0 else "r"), (s * 0.11, -0.28, 2.58), (0.085, 0.03, 0.025), purple, head)
        box("brow_" + ("l" if s > 0 else "r"), (s * 0.11, -0.28, 2.77), (0.15, 0.025, 0.025), "4a3a60", head, rot=(0, s * 0.35, 0))
        ear = sph("ear_" + ("l" if s > 0 else "r"), (s * 0.4, 0.0, 2.8), (0.22, 0.03, 0.34), purple, head, rot=(0.2, s * 0.5, s * 0.6))
        sph("ear_in_" + ("l" if s > 0 else "r"), (s * 0.4, -0.02, 2.8), (0.14, 0.02, 0.24), "b79ae0", head, rot=(0.2, s * 0.5, s * 0.6))
    sph("chin", (0, -0.2, 2.2), (0.13, 0.1, 0.12), grey, head)
    for i, (x, h) in enumerate(((-0.1, 0.22), (0.0, 0.32), (0.1, 0.2), (0.05, 0.26))):
        cone("hair%d" % i, (x, 0.02, 3.0 + h * 0.2), 0.05, 0.0, h, purple, head, rot=(0, x * 2.5, 0), seg=5)
    hat = pivot("hat", (0.04, -0.02, 3.0), head)       # a bowler, one size too small, riding up
    sph("hat_dome", (0.05, -0.02, 3.07), (0.19, 0.18, 0.15), "1c1a28", hat)
    cone("hat_brim", (0.05, -0.02, 3.01), 0.25, 0.25, 0.025, "1c1a28", hat, seg=14)
    cone("hat_band", (0.05, -0.02, 3.04), 0.195, 0.195, 0.04, "7a4fb0", hat, seg=14)
    moth = pivot("moth", (0.05, 0.0, 3.25), hat)
    sph("moth_body", (0.05, 0.0, 3.25), (0.025, 0.07, 0.025), "5a4a40", moth)
    for s in (1, -1):
        w = pivot("moth_wing_" + ("l" if s > 0 else "r"), (0.05, 0.0, 3.26), moth)
        sph("wing_" + ("l" if s > 0 else "r"), (0.05 + s * 0.08, 0.0, 3.27), (0.08, 0.05, 0.01), "e8dfc8", w, rot=(0, 0, s * -0.2))
        sph("wing_spot_" + ("l" if s > 0 else "r"), (0.05 + s * 0.09, -0.01, 3.275), (0.025, 0.02, 0.005), "7a4fb0", w)

    def arm(s, t):
        a = pivot("arm_" + t, (s * 0.38, 0, 2.05), body)
        tube("sleeve_" + t, [(s * 0.38, 0, 2.05), (s * 0.5, -0.02, 1.7), (s * 0.58, -0.08, 1.38)], [0.085, 0.075, 0.07], suit, a, seg=7)
        tube("wrist_" + t, [(s * 0.58, -0.08, 1.4), (s * 0.62, -0.15, 1.1), (s * 0.64, -0.2, 0.86)], [0.052, 0.05, 0.045], grey, a, seg=6)
        sph("cuff_" + t, (s * 0.58, -0.08, 1.37), (0.1, 0.09, 0.05), "f5f1e2", a)
        sph("hand_" + t, (s * 0.64, -0.21, 0.8), (0.07, 0.05, 0.1), grey, a)
        for k, dx in enumerate((-0.04, -0.013, 0.013, 0.04)):
            tube("finger%d_%s" % (k, t), [(s * 0.64 + dx, -0.21, 0.74), (s * 0.64 + dx, -0.22, 0.6), (s * 0.64 + dx, -0.24, 0.5)], [0.016, 0.014, 0.01], purple, a, seg=4)
        if s > 0:                       # the clipboard
            clip = pivot("clipboard", (0.64, -0.3, 0.8), a)
            box("board", (0.64, -0.3, 0.8), (0.32, 0.025, 0.42), "b88a4e", clip, rot=(0.2, 0, 0.1), bevel=0.01)
            box("paper", (0.64, -0.32, 0.8), (0.27, 0.01, 0.36), "f6f4ea", clip, rot=(0.2, 0, 0.1))
            box("clip", (0.64, -0.33, 1.0), (0.1, 0.03, 0.05), "9aa3ad", clip, rot=(0.2, 0, 0.1))
            for k in range(4):
                box("line%d" % k, (0.64, -0.325, 0.92 - k * 0.08), (0.2, 0.004, 0.012), "7a4fb0" if k else "d0202a", clip, rot=(0.2, 0, 0.1))
    mirror(arm)

    def leg(s, t):
        l = pivot("leg_" + t, (s * 0.14, 0, 1.12), body)
        tube("trouser_" + t, [(s * 0.14, 0, 1.12), (s * 0.15, 0, 0.8), (s * 0.15, -0.01, 0.5)], [0.1, 0.085, 0.08], suit, l, seg=7)
        tube("shin_" + t, [(s * 0.15, -0.01, 0.52), (s * 0.15, -0.01, 0.3), (s * 0.15, -0.02, 0.15)], [0.04, 0.04, 0.04], grey, l, seg=6)
        tube("sock_" + t, [(s * 0.15, -0.01, 0.3), (s * 0.15, -0.02, 0.15)], [0.052, 0.052], "d0202a" if s > 0 else "2e9e4f", l, seg=6)
        sph("shoe_" + t, (s * 0.15, -0.14, 0.07), (0.1, 0.24, 0.07), "15131c", l)
        sph("shoe_toe_" + t, (s * 0.15, -0.3, 0.07), (0.075, 0.1, 0.06), "1f1d2a", l)
    mirror(leg)


# ================================================================ yule cat
def yule_cat():
    fur, fur2, stripe, cream, pink = "f08a2c", "ffb35e", "b8561a", "fff0d6", "ff8aa0"
    body = pivot("body", (0, 0.1, 0.75))
    sph("torso", (0, 0.15, 0.95), (0.7, 0.9, 0.62), fur, body)
    sph("haunch", (0, 0.65, 0.8), (0.75, 0.55, 0.62), fur, body)
    sph("chest", (0, -0.45, 0.9), (0.55, 0.45, 0.6), cream, body)
    sph("belly", (0, 0.05, 0.55), (0.52, 0.8, 0.3), cream, body)
    for i, y in enumerate((0.9, 0.55, 0.2, -0.15)):
        for s in (1, -1):
            sph("stripe%d_%d" % (i, s), (s * 0.58, y, 1.15 - 0.03 * i), (0.07, 0.15, 0.3), stripe, body, rot=(0, s * 0.25, 0))
    head = pivot("head", (0, -0.62, 1.35), body)
    sph("skull", (0, -0.85, 1.55), (0.58, 0.46, 0.46), fur, head)
    sph("muzzle", (0, -1.22, 1.38), (0.3, 0.2, 0.2), cream, head)
    sph("nose", (0, -1.41, 1.5), (0.07, 0.04, 0.05), pink, head)
    sph("cheek_l", (0.38, -1.15, 1.4), (0.2, 0.14, 0.16), cream, head)
    sph("cheek_r", (-0.38, -1.15, 1.4), (0.2, 0.14, 0.16), cream, head)
    tube("smile_l", arc((0, -1.4, 1.38), (0.08, -1.43, 1.3), (0.2, -1.38, 1.36), 5), 0.014, "5a2a1a", head, seg=4)
    tube("smile_r", arc((0, -1.4, 1.38), (-0.08, -1.43, 1.3), (-0.2, -1.38, 1.36), 5), 0.014, "5a2a1a", head, seg=4)
    tube("smirk_up", arc((0.2, -1.38, 1.36), (0.28, -1.34, 1.38), (0.3, -1.3, 1.46), 4), 0.014, "5a2a1a", head, seg=4)
    jaw = pivot("jaw", (0, -1.15, 1.32), head)
    sph("jaw_bone", (0, -1.2, 1.28), (0.18, 0.14, 0.07), cream, jaw)
    sph("jaw_in", (0, -1.2, 1.31), (0.15, 0.12, 0.03), "7a1f33", jaw)
    for s in (1, -1):
        t = "l" if s > 0 else "r"
        sph("eye_" + t, (s * 0.25, -1.2, 1.7), (0.15, 0.08, 0.14), "d6f04a", head)
        sph("pupil_" + t, (s * 0.25, -1.275, 1.69), (0.025, 0.02, 0.12), "111111", head)
        lid = pivot("lid_" + t, (s * 0.25, -1.2, 1.7), head)
        sph("lid_mesh_" + t, (s * 0.25, -1.215, 1.75), (0.17, 0.095, 0.1), fur, lid)
        sph("lid_low_" + t, (s * 0.25, -1.215, 1.6), (0.16, 0.09, 0.05), fur2, lid)
        cone("ear_" + t, (s * 0.38, -0.78, 2.0), 0.2, 0.0, 0.4, fur, head, rot=(0.15, s * 0.45, 0), seg=4)
        cone("ear_in_" + t, (s * 0.38, -0.82, 1.98), 0.12, 0.0, 0.3, pink, head, rot=(0.15, s * 0.45, 0), seg=4)
        for k in range(3):
            tube("whisker%d_%s" % (k, t), arc((s * 0.18, -1.38, 1.4 - k * 0.025), (s * 0.5, -1.45, 1.46 - k * 0.07), (s * 0.78, -1.3, 1.46 - k * 0.14), 5), 0.007, "fffaf0", head, seg=3)
        for k in range(3):
            cone("brow_stripe%d_%s" % (k, t), (s * (0.1 + k * 0.1), -1.05 + k * 0.02, 1.95 - k * 0.02), 0.025, 0.0, 0.16, stripe, head, rot=(0.0, s * 0.25, 0), seg=4)
    box("forehead_m", (0, -1.2, 1.92), (0.05, 0.02, 0.17), stripe, head)
    # a lovely new scarf: the cat is dressed, you are not
    torus("scarf", (0, -0.62, 1.2), 0.52, 0.13, "d0202a", head, rot=(0.25, 0, 0), seg=16, tseg=5, scale=(1.05, 0.8, 1))
    torus("scarf_stripe1", (0, -0.62, 1.2), 0.52, 0.135, "f6f6ee", head, rot=(0.25, 0, 0), seg=16, tseg=5, scale=(1.05, 0.8, 0.35))
    box("scarf_tail", (0.3, -0.98, 0.95), (0.16, 0.04, 0.5), "d0202a", head, rot=(0.1, 0, 0.1), bevel=0.01)
    for k in range(3):
        box("scarf_fringe%d" % k, (0.3 - 0.05 + k * 0.05, -1.0, 0.68), (0.025, 0.02, 0.1), "f6f6ee", head)

    def leg(front, s):
        t = ("f" if front else "b") + ("l" if s > 0 else "r")
        y = -0.4 if front else 0.78
        if front:
            l = pivot("paw_" + ("l" if s > 0 else "r"), (s * 0.4, y, 0.75), body)
        else:
            l = pivot("leg_" + t, (s * 0.45, y, 0.7), body)
        tube("leg_" + t, [(s * 0.4, y, 0.75), (s * 0.4, y - 0.02, 0.4), (s * 0.4, y - 0.04, 0.12)], [0.17, 0.14, 0.13], fur, l, seg=8)
        sph("pad_" + t, (s * 0.4, y - 0.12, 0.08), (0.17, 0.26, 0.09), cream, l)
        for k, dx in enumerate((-0.07, 0.0, 0.07)):
            sph("toe%d_%s" % (k, t), (s * 0.4 + dx, y - 0.3, 0.05), (0.035, 0.04, 0.03), "e8c8a8", l)
    for front in (True, False):
        for s in (1, -1):
            leg(front, s)
    tail0 = pivot("tail", (0, 1.1, 0.85), body)
    tube("tail0", arc((0, 1.1, 0.85), (0, 1.5, 1.0), (0, 1.55, 1.5), 6), [0.15, 0.14, 0.13, 0.12, 0.11, 0.1], fur, tail0, seg=8)
    tail1 = pivot("tail_tip", (0, 1.55, 1.5), tail0)
    tube("tail1", arc((0, 1.55, 1.5), (0, 1.55, 1.9), (0.0, 1.35, 2.15), 6), [0.1, 0.095, 0.09, 0.085, 0.075, 0.06], fur, tail1, seg=8)
    sph("tail_end", (0, 1.34, 2.17), (0.075, 0.08, 0.09), stripe, tail1)
    for k in range(3):
        torus("tail_ring%d" % k, tuple(arc((0, 1.1, 0.85), (0, 1.5, 1.0), (0, 1.55, 1.5), 6)[2 + k] if k < 2 else (0, 1.55, 1.78)), 0.12, 0.025, stripe, tail0, rot=(0.9 if k < 2 else 0, 0, 0), seg=8, tseg=4)


# ================================================================ mari lwyd
def mari():
    bone, sheet = "ece3c8", "f6f6ee"
    body = pivot("body", (0, 0, 0))
    cloth("sheet", [(0.28, 0.62), (0.7, 0.55), (1.2, 0.46), (1.55, 0.36), (1.8, 0.24), (1.95, 0.14)], 9, sheet, body, hem=0.06, seg=26)
    box("pole", (0, 0.0, 2.2), (0.05, 0.05, 1.3), "6b4a2b", body)
    # the carrier's feet
    def foot(s, t):
        f = pivot("foot_" + t, (s * 0.2, -0.05, 0.28), body)
        sph("boot_" + t, (s * 0.2, -0.15, 0.12), (0.1, 0.2, 0.1), "4a3020", f)
        sph("boot_toe_" + t, (s * 0.2, -0.3, 0.1), (0.08, 0.1, 0.08), "5a3a26", f)
        tube("shin_" + t, [(s * 0.2, -0.05, 0.3), (s * 0.2, -0.08, 0.14)], 0.05, "6b5030", f, seg=6)
    mirror(foot)
    head = pivot("head", (0, -0.1, 1.95), body)
    sph("neck_wad", (0, -0.05, 1.98), (0.2, 0.2, 0.25), sheet, head)
    sph("cranium", (0, -0.35, 2.2), (0.24, 0.42, 0.26), bone, head, rot=(-0.15, 0, 0))
    sph("brow_ridge", (0, -0.5, 2.38), (0.27, 0.2, 0.08), bone, head)
    tube("nose_bridge", arc((0, -0.5, 2.38), (0, -0.85, 2.38), (0, -1.15, 2.2), 6), [0.12, 0.11, 0.1, 0.09, 0.085, 0.08], bone, head, seg=8)
    sph("muzzle", (0, -1.12, 2.18), (0.1, 0.12, 0.09), bone, head)
    for s in (1, -1):
        t = "l" if s > 0 else "r"
        sph("socket_" + t, (s * 0.2, -0.62, 2.3), (0.13, 0.1, 0.13), "1a1410", head)
        sph("eye_" + t, (s * 0.2, -0.68, 2.3), (0.085, 0.07, 0.085), "29e07a", head, glow=True)
        sph("nostril_" + t, (s * 0.04, -1.2, 2.2), (0.025, 0.02, 0.03), "1a1410", head)
        cone("ear_" + t, (s * 0.2, -0.2, 2.55), 0.1, 0.0, 0.34, bone, head, rot=(0.2, s * 0.35, 0), seg=6)
        tube("ribbon_ear_" + t, [(s * 0.22, -0.2, 2.5), (s * 0.25, -0.15, 2.3), (s * 0.3, -0.1, 2.0)], 0.03, ["d0202a", "2e9e4f"][s > 0], head, seg=4, flat=(2.5, 0.4))
        for k in range(5):
            box("tooth_%s%d" % (t, k), (s * 0.075, -0.95 + k * -0.045 * -1 - 0.0, 2.08), (0.03, 0.04, 0.06), bone, head)
    jaw = pivot("jaw", (0, -0.45, 2.02), head)
    tube("jaw_bone", arc((0, -0.45, 2.04), (0, -0.85, 1.95), (0, -1.12, 2.02), 5), [0.15, 0.12, 0.09, 0.075, 0.07], bone, jaw, seg=8, flat=(1.0, 0.7))
    for s in (1, -1):
        for k in range(5):
            box("jtooth_%d_%d" % (s, k), (s * 0.06, -0.72 - k * 0.09, 2.04), (0.03, 0.04, 0.06), bone, jaw)
    sph("jaw_in", (0, -0.8, 2.07), (0.08, 0.34, 0.02), "6a1a2a", jaw)
    # ribbons and bells on the bridle
    torus("bridle", (0, -0.9, 2.16), 0.11, 0.015, "d0202a", head, rot=(math.pi / 2, 0, 0), seg=10, tseg=4)
    cols = ["d0202a", "f2c21a", "2e9e4f", "3d8bff", "ff7ad1", "ffd91a"]
    for k in range(10):
        a = k / 10.0 * math.tau
        x, y = 0.36 * math.cos(a), 0.36 * math.sin(a)
        top = 1.85 if k % 2 else 1.78
        tube("ribbon%d" % k, [(x * 0.5, y * 0.5 - 0.02, 1.92), (x, y - 0.02, 1.6), (x * 1.15, y * 1.1, top - 0.8)], 0.032, cols[k % len(cols)], body, seg=4, flat=(2.0, 0.35))
    for k, (x, z) in enumerate(((0.12, 2.5), (-0.12, 2.5), (0.0, 2.6))):
        sph("bell%d" % k, (x, -0.1, z), (0.05, 0.05, 0.055), "f2c21a", head)
    tube("mane", arc((0, -0.15, 2.5), (0, 0.15, 2.4), (0, 0.1, 2.0), 6), 0.05, "2b2b33", head, seg=6, flat=(0.5, 1.5))


MODELS = {"krampus": krampus, "humbug": humbug, "yule_cat": yule_cat, "mari_lwyd": mari}


def shoot(path, target, eye, size=900):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.film_transparent = False
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_object_outline = True
    sc.display.shading.object_outline_color = (0, 0, 0)
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.55, 0.62, 0.78)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cam.location = V(eye)
    cam.rotation_euler = (V(target) - V(eye)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 55
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prev = None
    if "--preview" in args:
        i = args.index("--preview")
        prev = args[i + 1]
        args = args[:i] + args[i + 2:]
    names = args or list(MODELS)
    os.makedirs(OUT, exist_ok=True)
    for n in names:
        reset()
        MODELS[n]()
        bpy.context.view_layer.update()
        print("MODEL", n, "triangles", count_tris())
        if prev:
            os.makedirs(prev, exist_ok=True)
            hi = {"krampus": 1.7, "humbug": 1.5, "yule_cat": 1.0, "mari_lwyd": 1.3}[n]
            far = {"krampus": 7.5, "humbug": 7.0, "yule_cat": 6.5, "mari_lwyd": 6.0}[n]
            for tag, eye in (("front", (far * 0.55, -far, hi + 1.0)), ("side", (far, -far * 0.1, hi + 0.5)), ("back", (-far * 0.5, far, hi + 1.0))):
                shoot(os.path.join(prev, "%s_%s.png" % (n, tag)), (0, 0, hi), eye)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, n + ".glb"), export_format="GLB", export_yup=True, export_apply=False,
                                  export_materials="EXPORT", export_cameras=False, export_lights=False)


main()
