"""SLOPMAS: every 3D prop of the moon trip. Run: blender -b -P tools/models/moon.py [-- name ...]
Writes godot/assets/models/moon/<name>.glb. Z is up, the FRONT of a thing is -Y (that becomes +Z in Godot).
Object names starting with glow_ are lit up by the game; material names like "paper" are recoloured by the game."""
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix, Euler

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models", "moon")
MATS = {}
EXTRA = {}


def mat(color):
    """color is 'rrggbb' or 'name:rrggbb' (the name lets the game recolour it)."""
    if color in MATS:
        return MATS[color]
    name, _, hexv = color.rpartition(":")
    m = bpy.data.materials.new(name or hexv)
    m.use_nodes = True
    r, g, b = (int(hexv[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    lin = lambda c: c ** 2.2
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (lin(r), lin(g), lin(b), 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    MATS[color] = m
    return m


def xf(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return Matrix.LocRotScale(Vector(loc), Euler([math.radians(a) for a in rot], "XYZ"), Vector(scale))


class Obj:
    """One named object made of primitives. Geometry is given in model space; `origin` is the pivot."""

    def __init__(self, name, origin=(0, 0, 0), parent=None, smooth_all=False):
        self.name, self.origin, self.parent = name, Vector(origin), parent
        self.bm = bmesh.new()
        self.slots = []
        self.smooth_all = smooth_all
        self.o = None

    def _add(self, geom, color, smooth):
        if color not in self.slots:
            self.slots.append(color)
        i = self.slots.index(color)
        for f in [g for g in geom if isinstance(g, bmesh.types.BMFace)]:
            f.material_index = i
            f.smooth = smooth
        return self

    def cube(self, size, loc=(0, 0, 0), color="ffffff", rot=(0, 0, 0), bevel=0.0):
        s = size if isinstance(size, (tuple, list)) else (size,) * 3
        old = set(self.bm.faces)
        r = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xf(loc, rot, s))
        if bevel > 0:
            edges = {e for v in r["verts"] for e in v.link_edges}
            bmesh.ops.bevel(self.bm, geom=list(r["verts"]) + list(edges), offset=bevel, segments=2, affect="EDGES")
        return self._add([f for f in self.bm.faces if f not in old], color, False)

    def ball(self, radii, loc=(0, 0, 0), color="ffffff", rot=(0, 0, 0), seg=14):
        s = radii if isinstance(radii, (tuple, list)) else (radii,) * 3
        old = set(self.bm.faces)
        bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=max(6, seg // 2 + 1), radius=1.0, matrix=xf(loc, rot, s))
        return self._add([f for f in self.bm.faces if f not in old], color, True)

    def cyl(self, radius, height, loc=(0, 0, 0), color="ffffff", rot=(0, 0, 0), r2=None, seg=16, caps=True):
        """Axis along local Z, centred. r2 makes it a cone (top radius)."""
        old = set(self.bm.faces)
        bmesh.ops.create_cone(self.bm, cap_ends=caps, cap_tris=False, segments=seg, radius1=radius, radius2=radius if r2 is None else r2,
                              depth=height, matrix=xf(loc, rot))
        faces = [f for f in self.bm.faces if f not in old]
        self._add(faces, color, True)
        for f in faces:
            if len(f.verts) == seg and abs(f.normal.dot(Vector((0, 0, 1)))) > 0.95:
                f.smooth = False
        return self

    def torus(self, major, minor, loc=(0, 0, 0), color="ffffff", rot=(0, 0, 0), seg=20, tube=8, arc=1.0):
        """A ring around local Z; arc < 1 keeps only part of it (angles from -x)."""
        import mathutils
        verts = []
        n = max(2, int(seg * arc)) + 1
        for i in range(n):
            a = math.pi + math.tau * arc * i / (n - 1) if arc < 1 else math.tau * i / seg
            ring = []
            for j in range(tube):
                b = math.tau * j / tube
                p = Vector(((major + minor * math.cos(b)) * math.cos(a), (major + minor * math.cos(b)) * math.sin(a), minor * math.sin(b)))
                ring.append(self.bm.verts.new(xf(loc, rot) @ p))
            verts.append(ring)
        faces = []
        for i in range(n - 1 if arc < 1 else n):
            for j in range(tube):
                a, b = verts[i], verts[(i + 1) % n]
                faces.append(self.bm.faces.new((a[j], a[(j + 1) % tube], b[(j + 1) % tube], b[j])))
        return self._add(faces, color, True)

    def quad(self, pts, color="ffffff"):
        f = self.bm.faces.new([self.bm.verts.new(Vector(p)) for p in pts])
        return self._add([f], color, False)

    def build(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001) if False else None
        bm.normal_update()
        for e in bm.edges:
            e.smooth = len(e.link_faces) > 0 and all(f.smooth for f in e.link_faces)
        for v in bm.verts:
            v.co -= self.origin
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for c in self.slots:
            me.materials.append(mat(c))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        o.location = self.origin
        if self.parent is not None:
            o.parent = self.parent.o
            o.matrix_parent_inverse = self.parent.o.matrix_world.inverted()
        self.o = o
        return self


def empty(name, loc):
    o = bpy.data.objects.new(name, None)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    return o


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def export(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_extras=False)
    n = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("MODEL", name, "faces", n)
    if os.environ.get("PREVIEW"):
        preview(name)


def preview(name):
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid, size = (lo + hi) / 2, (hi - lo).length
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.75, 1)
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-30))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 520, 400
    for tag, yaw in (("a", 30), ("b", 150)):
        d = Vector((math.sin(math.radians(yaw)) * math.cos(0.4), -math.cos(math.radians(yaw)) * math.cos(0.4), math.sin(0.4))) * size * 1.5
        cam.location = mid + d
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(os.environ["PREVIEW"], "%s_%s.png" % (name, tag))
        bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- shared bits

INK = "1a1022"
PAPER = "paper:d0202a"
RIBBON = "ribbon:f5f0e0"


def eye_pair(o, y, z, gap, size, white="ffffff", pupil="141414"):
    for s in (-1, 1):
        o.ball((size, size * 0.5, size * 1.1), (s * gap, y, z), white)


def giftie():
    """A present with a face, a bow and opinions. Parts: pupil_l/pupil_r (move them), brow_l/brow_r, mouth, lid."""
    b = Obj("body").cube((0.9, 0.9, 0.78), (0, 0, 0.39), PAPER, bevel=0.05)
    b.cube((0.96, 0.18, 0.8), (0, 0.36, 0.39), RIBBON, bevel=0.02)    # a ribbon round the back half, so the face stays clear
    b.build()
    lid = Obj("lid", (0, 0, 0.78), b).cube((0.98, 0.98, 0.16), (0, 0, 0.86), PAPER, bevel=0.05)
    lid.cube((0.22, 1.0, 0.18), (0, 0, 0.86), RIBBON, bevel=0.02)
    for s in (-1, 1):
        lid.ball((0.2, 0.12, 0.13), (s * 0.15, 0.0, 1.0), RIBBON, rot=(0, s * 25, 0))
    lid.ball((0.07, 0.07, 0.07), (0, 0, 0.98), RIBBON)
    lid.build()
    for s, n in ((-1, "l"), (1, "r")):
        e = Obj("eye_" + n, (s * 0.2, -0.46, 0.5), b).ball((0.15, 0.06, 0.17), (s * 0.2, -0.46, 0.5), "ffffff").build()
        Obj("pupil_" + n, (s * 0.2, -0.5, 0.5), b).ball((0.065, 0.04, 0.075), (s * 0.2, -0.5, 0.5), INK).build()
        Obj("brow_" + n, (s * 0.2, -0.47, 0.7), b).cube((0.22, 0.04, 0.05), (s * 0.2, -0.47, 0.7), INK, bevel=0.012).build()
    Obj("mouth", (0, -0.46, 0.2), b).ball((0.2, 0.05, 0.08), (0, -0.46, 0.2), "6b1020").cube((0.12, 0.02, 0.03), (0, -0.505, 0.255), "ffffff").build()
    Obj("cheek_l", (-0.34, -0.46, 0.3), b).ball((0.07, 0.03, 0.05), (-0.34, -0.46, 0.3), "ff8aa0").build()
    Obj("cheek_r", (0.34, -0.46, 0.3), b).ball((0.07, 0.03, 0.05), (0.34, -0.46, 0.3), "ff8aa0").build()
    for s in (-1, 1):
        Obj("foot_%s" % ("l" if s < 0 else "r"), (s * 0.25, 0, 0.0), b).ball((0.16, 0.2, 0.08), (s * 0.25, -0.05, 0.03), "3a2415").build()
    export("giftie")


def box_inside():
    """The inside of a gift box seen from the person in it. Front (the way you face) is +Y here. Lid hinged at the back."""
    W, D, H = 1.3, 1.3, 1.1
    wall = "4a3320"
    b = Obj("inside")
    t = 0.06
    b.cube((W, D, t), (0, 0, 0), "3a2814")                       # floor
    b.cube((W, t, H), (0, D / 2, H / 2), wall)                   # front (+y)
    b.cube((W, t, H), (0, -D / 2, H / 2), wall)                  # back
    for s in (-1, 1):
        b.cube((t, D, H), (s * W / 2, 0, H / 2), "54392a")
    b.cube((0.5, 0.01, 0.34), (0.2, D / 2 - 0.04, 0.55), "e8d9b0", rot=(0, 0, 0))   # THIS SIDE UP sticker backing
    b.build()
    # the lid hangs on the back edge; it lifts at the front. Origin is the hinge.
    lid = Obj("lid", (0, -D / 2, H)).cube((W + 0.08, D + 0.08, 0.07), (0, 0, H + 0.035), "5a4030", bevel=0.01)
    lid.cube((0.22, D + 0.1, 0.075), (0, 0, H + 0.04), "d8c8a0")
    lid.build()
    # light comes in along the front edge of the lid and through the air holes
    Obj("glow_slit", (0, D / 2, H - 0.02)).cube((W - 0.1, 0.04, 0.03), (0, D / 2 - 0.02, H - 0.02), "fff2c0").build()
    for i, (x, z) in enumerate([(-0.4, 0.8), (-0.25, 0.9), (-0.45, 0.6), (-0.3, 0.7), (0.0, 0.95)]):
        Obj("glow_hole_%d" % i, (-W / 2, 0, 0)).cyl(0.035, 0.03, (-W / 2 + 0.03, x * 0.7, z), "fff2c0", rot=(0, 90, 0), seg=8).build()
    empty("seat", (0, 0.1, 0.1))
    export("box_inside")


def moon_ball():
    """The Moon. Smug. Parts: eye_l/eye_r, lid_l/lid_r, pupil_l/pupil_r, mouth, jaw (opens)."""
    rnd = random.Random(7)
    craters = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized(), rnd.uniform(0.16, 0.34)) for _ in range(16)]
    face_dir = Vector((0, -1, 0))
    craters = [(c, r) for c, r in craters if (c - face_dir).length > 0.75]
    def lift(d):
        h = 0.0
        for c, r in craters:
            a = math.acos(max(-1, min(1, d.dot(c)))) / r
            if a < 1.0:
                h -= 0.1 * (1 - a * a)
            elif a < 1.3:
                h += 0.03 * (1 - (a - 1.0) / 0.3)
        return 1 + h
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = d * lift(d)
    floors = bm.copy()
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("moon")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat("cbc6d8"))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("moon", me))
    keep = [f for f in floors.faces if any(f.calc_center_median().normalized().dot(c) > math.cos(r * 0.72) for c, r in craters)]
    bmesh.ops.delete(floors, geom=[f for f in floors.faces if f not in keep], context="FACES")
    for v in floors.verts:
        v.co = v.co.normalized() * (v.co.length + 0.004)
    for f in floors.faces:
        f.smooth = True
    me2 = bpy.data.meshes.new("floors")
    floors.to_mesh(me2)
    floors.free()
    me2.materials.append(mat("9a94b0"))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("crater_floors", me2))
    # face: drawn on the -Y side
    for s, n in ((-1, "l"), (1, "r")):
        Obj("eye_" + n, (s * 0.3, -0.9, 0.22)).ball((0.2, 0.09, 0.2), (s * 0.3, -0.92, 0.22), "ffffff").build()
        Obj("pupil_" + n, (s * 0.3, -1.0, 0.22)).ball((0.09, 0.05, 0.1), (s * 0.3, -1.0, 0.22), INK).build()
        Obj("lid_" + n, (s * 0.3, -0.95, 0.3)).ball((0.24, 0.1, 0.13), (s * 0.3, -0.945, 0.34), "a29cb8", rot=(0, s * -12, 0)).build()
        Obj("cheek_" + n, (s * 0.52, -0.82, -0.12)).ball((0.15, 0.06, 0.1), (s * 0.52, -0.83, -0.12), "ff9bb0").build()
    Obj("nose", (0, -0.95, 0.0)).ball((0.1, 0.1, 0.12), (0, -0.98, -0.02), "a79fbe").build()
    Obj("mouth", (0, -0.9, -0.38)).ball((0.34, 0.07, 0.15), (0, -0.92, -0.4), "5a1020").cube((0.5, 0.03, 0.05), (0, -0.975, -0.31), "ffffff").build()
    Obj("brow_l", (-0.3, -0.97, 0.45)).cube((0.3, 0.05, 0.06), (-0.3, -0.97, 0.45), "6d6788", rot=(0, 18, 0), bevel=0.015).build()
    Obj("brow_r", (0.3, -0.97, 0.45)).cube((0.3, 0.05, 0.06), (0.3, -0.97, 0.45), "6d6788", rot=(0, -18, 0), bevel=0.015).build()
    export("moon_ball")


def earth():
    """The Earth with a very worried face on its north pole (+Z). Face looks along +Z... fixed in code."""
    rnd = random.Random(11)
    def shell(name, color, test, lift):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
        keep = [f for f in bm.faces if test(f.calc_center_median().normalized())]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
        for v in bm.verts:
            v.co = v.co.normalized() * lift
        for f in bm.faces:
            f.smooth = True
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat(color))
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
    ocean = Obj("ocean", smooth_all=True).ball(1.0, (0, 0, 0), "2f7be0", seg=48).build()
    def blob(c, r):
        return lambda d: d.dot(c.normalized()) > 1 - r
    lands = [(Vector((0.6, 0.5, 0.2)), 0.12), (Vector((0.6, 0.6, -0.1)), 0.06), (Vector((-0.6, 0.3, 0.3)), 0.14), (Vector((-0.5, 0.7, -0.3)), 0.1),
             (Vector((0.1, -0.8, 0.3)), 0.11), (Vector((-0.2, 0.9, 0.0)), 0.05), (Vector((0.7, -0.4, -0.3)), 0.08), (Vector((0.0, -0.4, -0.8)), 0.1)]
    shell("land", "4cb04a", lambda d: any(blob(c, r)(d) for c, r in lands) and abs(d.z) < 0.78, 1.012)
    shell("desert", "e0c068", lambda d: any(blob(c + Vector((0.1, 0.1, 0.0)), r * 0.35)(d) for c, r in lands[:4]) and abs(d.z) < 0.78, 1.016)
    shell("caps", "f4f8ff", lambda d: abs(d.z) > 0.86, 1.02)
    # clouds: little flat puffs
    clouds = Obj("clouds", smooth_all=True)
    for _ in range(14):
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.8, 0.8))).normalized()
        if d.z > 0.8:
            continue
        for k in range(3):
            p = (d + Vector((rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(-0.03, 0.03)))).normalized() * 1.045
            clouds.ball((0.05 + 0.02 * k, 0.05, 0.03), tuple(p), "ffffff", seg=8)
    clouds.build()
    # the face, on the north pole cap, upright when you look down from +Z with +Y up
    z = 1.045
    for s, n in ((-1, "l"), (1, "r")):
        Obj("eye_" + n, (s * 0.2, 0.08, z)).ball((0.1, 0.12, 0.04), (s * 0.2, 0.08, z), "ffffff").build()
        Obj("pupil_" + n, (s * 0.2, 0.06, z + 0.03)).ball((0.04, 0.045, 0.03), (s * 0.2 + s * -0.01, 0.07, z + 0.03), INK).build()
        Obj("brow_" + n, (s * 0.2, 0.28, z)).cube((0.17, 0.035, 0.03), (s * 0.2, 0.26, z), INK, rot=(0, 0, -s * 22), bevel=0.01).build()
    Obj("mouth", (0, -0.2, z)).ball((0.09, 0.07, 0.03), (0, -0.2, z), "5a1020").build()
    Obj("sweat", (0.42, 0.2, z)).ball((0.04, 0.07, 0.03), (0.4, 0.2, z), "9fdcff", rot=(0, 0, -20)).build()
    export("earth")


def kevin_head(o, at=(0, 0, 0), k=1.0, hat=True, y=0.0):
    """Kevin's face, the way the game draws it (peach, big loose eyes, one huge grin). Faces -Y."""
    x, yy, z = at
    P = lambda a, b, c: (x + a * k, yy + b * k, z + c * k)
    o.ball((0.5 * k, 0.44 * k, 0.46 * k), P(0, 0, 0), "f6c9a0")
    for s in (-1, 1):
        o.ball((0.26 * k, 0.1 * k, 0.1 * k), P(s * 0.5, 0, 0.0), "f6c9a0", rot=(0, s * 20, 0))
        o.ball((0.19 * k, 0.1 * k, 0.21 * k), P(s * 0.17, -0.38, 0.1), "ffffff")
        o.ball((0.07 * k, 0.05 * k, 0.075 * k), P(s * 0.17 + s * 0.05, -0.46, 0.17 if s > 0 else 0.05), INK)
    o.ball((0.11 * k, 0.12 * k, 0.1 * k), P(0, -0.43, -0.07), "ef9a86")
    o.ball((0.26 * k, 0.07 * k, 0.08 * k), P(0, -0.4, -0.22), "7a2230")
    for s in (-0.07, 0.07):
        o.cube((0.1 * k, 0.03 * k, 0.1 * k), P(s, -0.45, -0.2), "fdf6dc")
    if hat:
        o.cyl(0.46 * k, 0.1 * k, P(0, 0, 0.42), "fafafa", seg=14)
        o.cyl(0.4 * k, 0.5 * k, P(0, 0, 0.7), "d0202a", r2=0.02 * k, seg=14)
        o.ball((0.1 * k,) * 3, P(0.05, 0, 0.98), "fafafa")


def kevin_bits():
    """Kevin leaning over the box, and his two big gloved hands."""
    h = Obj("head", (0, 0, 0))
    kevin_head(h, (0, 0, 0), 1.6)
    h.build()
    for s, n in ((-1, "l"), (1, "r")):
        a = Obj("hand_" + n, (s * 0.8, 0, 0))
        a.ball((0.3, 0.3, 0.3), (s * 0.8, 0, 0), "f2c21a")
        a.ball((0.14, 0.14, 0.14), (s * 0.55, -0.12, 0.12), "f2c21a")
        a.cyl(0.18, 0.7, (s * 0.8, 0.55, 0.1), "3fae49", rot=(90, 0, 0))
        a.build()
    export("kevin_bits")


def goose():
    """The Moon's one guard. Hard hat, vest, no sense of humour. Parts: head (pivot at the neck), wing_l/wing_r, foot_l/foot_r, vest."""
    b = Obj("body")
    b.ball((0.42, 0.62, 0.4), (0, 0.1, 0.62), "fdfdfd")
    b.ball((0.26, 0.2, 0.22), (0, 0.66, 0.8), "fdfdfd", rot=(-25, 0, 0))                # tail
    b.cube((0.8, 0.5, 0.32), (0, 0.0, 0.66), "ff7a00", bevel=0.05)                       # hi-vis vest
    b.cube((0.14, 0.52, 0.34), (-0.18, 0.0, 0.66), "e8f06a", bevel=0.02)
    b.cube((0.14, 0.52, 0.34), (0.18, 0.0, 0.66), "e8f06a", bevel=0.02)
    b.build()
    for s, n in ((-1, "l"), (1, "r")):
        w = Obj("wing_" + n, (s * 0.4, 0.0, 0.74), b)
        w.ball((0.12, 0.42, 0.26), (s * 0.5, 0.15, 0.6), "ececf2", rot=(15, 0, s * 10))
        w.build()
        f = Obj("foot_" + n, (s * 0.17, -0.02, 0.32), b)
        f.cyl(0.05, 0.34, (s * 0.17, -0.02, 0.17), "ff9a1a")
        f.ball((0.17, 0.26, 0.05), (s * 0.17, -0.12, 0.03), "ff9a1a")
        f.build()
    hd = Obj("head", (0, -0.28, 0.85), b)
    hd.ball((0.12, 0.12, 0.34), (0, -0.34, 1.05), "fdfdfd", rot=(-12, 0, 0))
    hd.ball((0.17, 0.2, 0.17), (0, -0.42, 1.32), "fdfdfd")
    hd.cube((0.13, 0.3, 0.07), (0, -0.7, 1.28), "ff9a1a", bevel=0.02)
    hd.cube((0.1, 0.22, 0.04), (0, -0.7, 1.25), "e57600", bevel=0.01)
    for s in (-1, 1):
        hd.ball((0.06, 0.05, 0.07), (s * 0.13, -0.52, 1.37), "ffffff")
        hd.ball((0.028, 0.03, 0.04), (s * 0.14, -0.56, 1.36), INK)
        hd.cube((0.1, 0.03, 0.03), (s * 0.12, -0.54, 1.45), INK, rot=(0, s * -25, 0))
    hd.ball((0.24, 0.26, 0.12), (0, -0.4, 1.46), "ffd21a")                              # hard hat
    hd.cube((0.34, 0.3, 0.025), (0, -0.52, 1.4), "ffd21a")
    hd.build()
    export("goose")


def satellite():
    """A satellite that sells things. Parts: ad (flat panel facing -Y, text goes on it in the game)."""
    b = Obj("body")
    b.cube((1.2, 1.2, 1.2), (0, 0, 0), "c9ccd6", bevel=0.06)
    b.cube((1.24, 1.24, 0.4), (0, 0, 0.4), "e0b030", bevel=0.04)
    b.cyl(0.08, 1.2, (0, 0, -1.2), "8c909c")
    b.ball((0.6, 0.6, 0.3), (0, -0.4, -1.8), "e8e8f0", rot=(-60, 0, 0))
    for s in (-1, 1):
        b.cube((0.1, 0.1, 0.1), (s * 0.9, 0, 0), "8c909c")
        for i in range(3):
            b.cube((1.2, 0.04, 1.6), (s * (1.8 + 1.25 * i), 0, 0), "1f4fb8", bevel=0.01)
            b.cube((1.2, 0.06, 0.05), (s * (1.8 + 1.25 * i), 0, 0.2), "dfe8ff")
    b.build()
    ad = Obj("glow_ad", (0, -0.8, 2.6))
    ad.cube((4.6, 0.12, 2.3), (0, -0.8, 2.6), "1a1022", bevel=0.03)
    ad.build()
    Obj("mast").cyl(0.07, 1.6, (0, -0.1, 1.6), "8c909c").build()
    empty("ad_at", (0, -0.89, 2.6))
    export("satellite")


def sleigh():
    """A lost sleigh. Nobody is in it. Front is -Y."""
    b = Obj("body")
    b.cube((1.3, 2.6, 0.5), (0, 0, 0.5), "c8232c", bevel=0.08)
    b.cube((1.34, 0.5, 0.9), (0, -1.2, 0.75), "c8232c", rot=(-20, 0, 0), bevel=0.08)
    b.cube((1.34, 0.5, 1.0), (0, 1.3, 1.0), "c8232c", bevel=0.08)
    b.cube((1.0, 1.0, 0.25), (0, 0.3, 0.88), "6a2a1a", bevel=0.05)
    b.cube((1.38, 2.6, 0.08), (0, 0, 0.78), "f2c21a", bevel=0.02)
    for s in (-1, 1):
        b.cube((0.08, 3.0, 0.08), (s * 0.55, 0, 0.0), "f2c21a", bevel=0.02)
        b.cube((0.07, 0.07, 0.4), (s * 0.55, -0.7, 0.2), "f2c21a")
        b.cube((0.07, 0.07, 0.4), (s * 0.55, 0.7, 0.2), "f2c21a")
        b.torus(0.4, 0.045, (s * 0.55, -1.55, 0.4), "f2c21a", rot=(0, 90, 0), seg=10, tube=6, arc=0.5)
    b.ball((0.5, 0.6, 0.45), (0, 1.55, 1.7), "7a4a2a")        # a sack of other people's presents
    b.build()
    g = Obj("glow_gps", (0, -0.55, 1.1)).cube((0.3, 0.03, 0.2), (0, -0.7, 1.15), "7dffb0").build()
    Obj("sleighbell").ball((0.09, 0.09, 0.09), (0.6, -1.4, 1.0), "ffd21a").build()
    empty("gps_at", (0, -0.72, 1.15))
    export("sleigh")


def kevin_rocket():
    """Kevin in a rocket he built. Parts: arm (waves; pivot at the shoulder), glow_flame."""
    b = Obj("rocket")
    b.cyl(0.55, 2.2, (0, 0, 1.1), "e8e8ee", seg=18)
    b.cyl(0.55, 0.9, (0, 0, 2.65), "d0202a", r2=0.02, seg=18)
    b.torus(0.32, 0.05, (0, -0.5, 1.5), "ffd21a", rot=(90, 0, 0), seg=16, tube=6)
    b.ball((0.3, 0.1, 0.3), (0, -0.46, 1.5), "7fd2ff")
    for i in range(3):
        a = math.radians(i * 120 + 90)
        b.cube((0.08, 0.8, 0.9), (math.cos(a) * 0.6, math.sin(a) * 0.6, 0.35), "d0202a", rot=(0, 0, math.degrees(a) - 90), bevel=0.02)
    kevin_head(b, (0, -0.52, 1.52), 0.34, hat=True)
    b.build()
    Obj("glow_flame", (0, 0, 0)).cyl(0.35, 1.2, (0, 0, -0.5), "ffb02a", r2=0.02, rot=(180, 0, 0), seg=12).build()
    a = Obj("arm", (0.5, -0.4, 1.5))
    a.cyl(0.07, 0.6, (0.75, -0.45, 1.75), "3fae49", rot=(0, 40, 0))
    a.ball((0.12, 0.12, 0.12), (0.95, -0.45, 2.0), "f2c21a")
    a.build()
    export("kevin_rocket")


def bow():
    """The bow that goes on top. Front -Y, lies flat."""
    b = Obj("bow")
    for i in range(4):
        a = i * 90 + 45
        b.ball((0.5, 0.2, 0.16), (math.cos(math.radians(a)) * 0.45, math.sin(math.radians(a)) * 0.45, 0.1), "f2c21a", rot=(0, 0, a), seg=12)
    b.ball((0.2, 0.2, 0.15), (0, 0, 0.15), "e0a800")
    b.cube((0.25, 0.9, 0.04), (-0.18, -0.5, 0.0), "f2c21a", rot=(0, 0, 18))
    b.cube((0.25, 0.9, 0.04), (0.18, -0.5, 0.0), "f2c21a", rot=(0, 0, -18))
    b.build()
    export("bow")


def stamp():
    """RETURN TO SENDER stamp, big enough to find."""
    b = Obj("stamp")
    b.cyl(0.1, 0.5, (0, 0, 0.6), "b83a2a", r2=0.14, seg=12)
    b.ball((0.17, 0.17, 0.17), (0, 0, 0.9), "b83a2a")
    b.cube((0.6, 0.36, 0.12), (0, 0, 0.3), "8c5a2a", bevel=0.03)
    b.cube((0.58, 0.34, 0.05), (0, 0, 0.2), "e02030", bevel=0.01)
    b.build()
    export("stamp")


def desk():
    """The Moon Branch front desk. Empties: name_at, monitor_at."""
    d = Obj("desk")
    d.cube((2.4, 0.9, 0.1), (0, 0, 0.82), "a8693a", bevel=0.03)
    d.cube((2.3, 0.8, 0.8), (0, 0, 0.4), "8c5a2e", bevel=0.03)
    d.cube((0.9, 0.02, 0.5), (0.5, -0.41, 0.45), "6a4222")
    d.cube((0.1, 0.04, 0.04), (0.5, -0.44, 0.45), "f2c21a")
    d.build()
    m = Obj("monitor")
    m.cube((0.6, 0.06, 0.42), (-0.6, 0.15, 1.28), "2a2d33", bevel=0.02)
    m.cube((0.1, 0.1, 0.25), (-0.6, 0.15, 0.99), "2a2d33")
    m.build()
    Obj("glow_screen").cube((0.52, 0.02, 0.34), (-0.6, 0.11, 1.28), "9fe8b0").build()
    p = Obj("props")
    p.cube((0.5, 0.35, 0.18), (0.4, 0.1, 0.96), "f5f0e0", bevel=0.01)       # a stack of forms
    p.cube((0.5, 0.35, 0.05), (0.42, 0.08, 1.07), "ece0c0", rot=(0, 0, 6))
    p.cube((0.35, 0.25, 0.04), (0.95, -0.1, 0.89), "1a1022", bevel=0.01)       # ink pad
    p.cube((0.3, 0.12, 0.1), (-0.1, -0.3, 0.92), "f2c21a", bevel=0.02)         # name plate base
    p.cyl(0.1, 0.18, (-1.0, -0.15, 0.96), "7a3a1a")
    p.ball((0.18, 0.18, 0.16), (-1.0, -0.15, 1.12), "3a8a3a")
    p.build()
    c = Obj("chair", (0, 1.5, 0))
    c.cyl(0.35, 0.08, (0, 1.5, 0.5), "c8232c")
    c.cube((0.6, 0.1, 0.7), (0, 1.85, 0.95), "c8232c", bevel=0.03)
    c.cyl(0.05, 0.5, (0, 1.5, 0.25), "444850")
    c.cyl(0.35, 0.05, (0, 1.5, 0.03), "444850")
    c.build()
    empty("name_at", (-0.1, -0.37, 0.93))
    empty("monitor_at", (-0.6, 0.095, 1.28))
    export("desk")


def ticket_machine():
    """Take-a-number machine. Parts: ticket (slides out), glow_screen. Empties: screen_at, label_at."""
    m = Obj("machine")
    m.cyl(0.35, 0.08, (0, 0, 0.04), "444850")
    m.cyl(0.07, 0.9, (0, 0, 0.45), "8c909c")
    m.cube((0.6, 0.45, 0.6), (0, 0, 1.2), "d0202a", bevel=0.05)
    m.cube((0.5, 0.1, 0.18), (0, -0.25, 0.98), "1a1022", bevel=0.02)
    m.cube((0.2, 0.06, 0.12), (0, -0.2, 1.62), "ffd21a", bevel=0.02)
    m.ball((0.1, 0.1, 0.1), (0, -0.2, 1.74), "ff3b3b")
    m.build()
    Obj("glow_screen").cube((0.46, 0.03, 0.2), (0, -0.235, 1.35), "ff3030").build()
    Obj("ticket", (0, -0.28, 0.98)).cube((0.16, 0.012, 0.3), (0, -0.3, 0.86), "fdf6e3").build()
    empty("screen_at", (0, -0.253, 1.35))
    empty("label_at", (0, -0.253, 1.12))
    for s in (-1, 1):
        q = Obj("post_%d" % s).cyl(0.04, 0.9, (s * 1.3, -1.2, 0.45), "f2c21a").build()
        Obj("knob_%d" % s).ball((0.07, 0.07, 0.07), (s * 1.3, -1.2, 0.92), "f2c21a").build()
    Obj("rope").cube((2.6, 0.04, 0.04), (0, -1.2, 0.78), "d0202a").build()
    export("ticket_machine")


def flag():
    """The Moon Branch flag. Parts: cloth (wave it). Empty: top_at."""
    f = Obj("pole")
    f.cyl(0.06, 4.4, (0, 0, 2.2), "d8dae2", seg=10)
    f.ball((0.12, 0.12, 0.12), (0, 0, 4.45), "f2c21a")
    f.ball((1.0, 1.0, 0.4), (0, 0, 0.1), "9a94b0")
    f.build()
    c = Obj("cloth", (0, 0, 3.9))
    c.cube((1.7, 0.04, 1.05), (0.9, 0, 3.9), "2a46b8", bevel=0.01)
    c.cube((1.7, 0.045, 0.14), (0.9, 0, 3.55), "f5f0e0")
    c.cube((1.7, 0.045, 0.14), (0.9, 0, 4.25), "f5f0e0")
    c.torus(0.28, 0.035, (0.9, -0.03, 3.9), "f5f0e0", rot=(90, 0, 0), seg=16, tube=6)
    c.cube((0.04, 0.045, 0.22), (0.9, -0.03, 3.98), "f5f0e0")
    c.cube((0.18, 0.045, 0.04), (0.95, -0.03, 3.9), "f5f0e0")
    c.build()
    empty("top_at", (0, 0, 4.55))
    export("flag")


def catapult():
    """Lunar catapult. Parts: arm (pivot at the axle; rotate about X), weight. Front is -Y. Empties: seat_at, sign_at."""
    b = Obj("base")
    b.cube((4.4, 5.6, 0.3), (0, 0, 0.15), "5a5f6a", bevel=0.04)
    for i in range(11):
        b.cube((0.4, 0.34, 0.31), (-2.0 + i * 0.4, -2.6, 0.155), "ffd21a" if i % 2 else "1a1022")
    for s in (-1, 1):
        b.cube((0.24, 0.24, 2.6), (s * 0.95, 0.6, 1.6), "c8232c", rot=(-10, 0, 0), bevel=0.04)
        b.cube((0.24, 0.24, 2.6), (s * 0.95, -0.55, 1.6), "c8232c", rot=(10, 0, 0), bevel=0.04)
        b.cyl(0.2, 0.3, (s * 0.95, 0, 2.9), "f2c21a", rot=(0, 90, 0), seg=10)
    b.build()
    a = Obj("arm", (0, 0, 2.9), b)
    a.cube((0.3, 6.2, 0.3), (0, -0.6, 2.9), "a8693a", bevel=0.05)
    a.cyl(0.24, 1.9, (0, 0, 2.9), "5a5f6a", rot=(0, 90, 0), seg=10)
    a.build()
    spoon = Obj("spoon", (0, -3.7, 2.9), a)
    spoon.ball((1.0, 1.0, 0.45), (0, -3.7, 2.75), "d0202a")
    spoon.torus(0.95, 0.09, (0, -3.7, 2.95), "f5f0e0", seg=22, tube=6)
    spoon.build()
    w = Obj("weight", (0, 2.5, 2.9), a)
    w.cube((1.1, 1.1, 1.1), (0, 2.5, 2.2), "paper:2a8b57", bevel=0.05)
    w.cube((0.2, 1.14, 1.14), (0, 2.5, 2.2), "ribbon:f5f0e0")
    w.cube((1.14, 0.2, 1.14), (0, 2.5, 2.2), "ribbon:f5f0e0")
    w.build()
    empty("seat_at", (0, -3.7, 3.2))
    empty("sign_at", (0, -2.9, 0.9))
    Obj("signboard").cube((2.2, 0.08, 0.7), (0, -2.9, 0.9), "f5f0e0", bevel=0.02).cube((0.08, 0.08, 0.6), (-0.9, -2.9, 0.5), "6a4222").cube((0.08, 0.08, 0.6), (0.9, -2.9, 0.5), "6a4222").build()
    export("catapult")


def office():
    """Moon Branch. Open at the front (-Y). Empties: sign_at, desk_at, screen_at, queue_at, door_at."""
    W, D, H = 9.0, 6.0, 3.2
    o = Obj("building")
    o.cube((W, D, 0.3), (0, 0, 0.15), "8f8a80", bevel=0.03)
    o.cube((W, 0.3, H), (0, D / 2, H / 2), "d8d4e4", bevel=0.03)
    for s in (-1, 1):
        o.cube((0.3, D, H), (s * W / 2, 0, H / 2), "d8d4e4", bevel=0.03)
    o.cube((W + 0.6, D + 0.6, 0.35), (0, 0, H + 0.2), "9a94b0", bevel=0.05)
    o.cube((W + 0.8, 0.5, 0.7), (0, -D / 2 - 0.3, H - 0.1), "2a46b8", bevel=0.05)       # fascia the sign sits on
    for i in range(12):
        o.cube((0.5, 0.52, 0.02), (-W / 2 + 0.4 + i * 0.75, -D / 2 - 0.3, H - 0.38), "f5f0e0")
    for s in (-1, 1):
        o.cube((0.4, 0.4, H), (s * (W / 2 - 0.2), -D / 2, H / 2), "9a94b0", bevel=0.03)
    o.cyl(0.4, 1.0, (-W / 2 + 1.0, D / 2 - 1.0, 1.0), "3a8ad0", seg=12)                 # water cooler
    o.ball((0.34, 0.34, 0.34), (-W / 2 + 1.0, D / 2 - 1.0, 1.72), "bfe8ff")
    o.cube((1.8, 0.6, 1.5), (W / 2 - 1.2, D / 2 - 0.5, 0.9), "8c909c", bevel=0.03)      # filing cabinet, third drawer is a person
    o.cube((1.6, 0.02, 0.4), (W / 2 - 1.2, D / 2 - 0.2, 1.05), "6a6f7a")
    o.cube((1.6, 0.02, 0.4), (W / 2 - 1.2, D / 2 - 0.2, 0.55), "6a6f7a")
    for i in range(4):                                                              # waiting-room chairs
        o.cube((0.6, 0.55, 0.12), (-3.4 + i * 0.7, 1.5, 0.5), "3a8ad0", bevel=0.03)
        o.cube((0.6, 0.1, 0.5), (-3.4 + i * 0.7, 1.75, 0.8), "3a8ad0", bevel=0.03)
        o.cube((0.08, 0.08, 0.3), (-3.4 + i * 0.7, 1.5, 0.3), "444850")
    o.build()
    Obj("glow_screen").cube((2.0, 0.06, 1.2), (2.4, D / 2 - 0.2, 2.1), "9fe8b0").build()
    Obj("screen_frame").cube((2.2, 0.1, 1.4), (2.4, D / 2 - 0.22, 2.1), "2a2d33", bevel=0.04).build()
    for i, c in enumerate(("e0202e", "ffd21a", "2fb85a")):
        Obj("bulb_%d" % i).ball((0.14, 0.14, 0.14), (-0.5 + i * 0.5, -D / 2 - 0.3, H + 0.55), c).build()
    empty("sign_at", (0, -D / 2 - 0.58, H - 0.1))
    empty("desk_at", (0, -0.8, 0.3))
    empty("screen_at", (2.4, D / 2 - 0.27, 2.1))
    empty("queue_at", (-3.4, 0.2, 0.3))
    export("office")


def launch_yard():
    """North Pole launch yard. Z up, front -Y. The launcher tube leans toward -Y. Empties: bucket_at (where the box sits), board_at, sign_at, screen_at."""
    y = Obj("snow")
    y.cyl(60.0, 0.6, (0, 0, -0.3), "f4f8ff", seg=40)
    for r, c in ((9.0, "c8232c"), (6.5, "f5f0e0"), (4.0, "c8232c")):
        y.cyl(r, 0.04, (0, 0, 0.02 + (9 - r) * 0.002), c, seg=36)
    y.build()
    t = Obj("tube")
    ang = 62
    a = math.radians(ang)
    ax = Vector((0, -math.cos(a), math.sin(a)))
    base = Vector((0, 1.6, 1.4))
    for i in range(16):
        p = base + ax * (0.9 * i + 0.5)
        t.cyl(2.2, 0.95, tuple(p), "c8232c" if i % 2 else "f5f0e0", rot=(-(90 - ang), 0, 0), seg=20)
    mouth = base + ax * 15.0
    t.cyl(2.45, 0.4, tuple(mouth), "f2c21a", rot=(-(90 - ang), 0, 0), seg=20)
    t.build()
    Obj("bucket").cyl(2.0, 0.5, (0, 0.5, 0.25), "5a5f6a", seg=20).torus(2.0, 0.15, (0, 0.5, 0.55), "f2c21a", seg=22, tube=6).build()
    tw = Obj("tower")
    for s in (-1, 1):
        tw.cube((0.35, 0.35, 11.0), (s * 6.0, 7.0, 5.5), "9a94b0", bevel=0.04)
        tw.cube((0.35, 0.35, 11.0), (s * 6.0, 4.0, 5.5), "9a94b0", bevel=0.04)
    for z in (2.5, 5.5, 8.5):
        tw.cube((12.6, 0.3, 0.3), (0, 7.0, z), "ffd21a")
    tw.cube((13.0, 3.0, 2.4), (0, 7.0, 10.6), "2a2d33", bevel=0.06)
    tw.build()
    Obj("glow_board").cube((11.0, 0.2, 1.8), (0, 5.4, 10.6), "ff3030").build()
    ig = Obj("igloo")
    ig.ball((4.0, 4.0, 3.2), (-16, -9, 0.0), "eef4ff", seg=18)
    ig.cube((2.4, 3.0, 1.8), (-16, -12.4, 0.9), "eef4ff", bevel=0.2)
    ig.cube((1.4, 0.2, 1.4), (-16, -13.9, 0.7), "1a1022", bevel=0.1)
    ig.build()
    for k, (x, yy) in enumerate([(14, -6), (-9, -14), (22, 6), (-24, 3), (30, -16), (-30, -12)]):
        tr = Obj("tree_%d" % k)
        tr.cyl(0.35, 1.2, (x, yy, 0.6), "6a4222")
        for i in range(4):
            tr.cyl(2.2 - 0.45 * i, 2.4, (x, yy, 2.2 + 1.5 * i), "2f7a46", r2=0.1, seg=10)
        tr.build()
    for k, (x, yy) in enumerate([(-6, -7), (7, -9), (-4, -11)]):
        c = Obj("lamp_%d" % k)
        c.cyl(0.12, 3.4, (x, yy, 1.7), "d0202a")
        c.torus(0.45, 0.12, (x + 0.45, yy, 3.3), "f5f0e0", rot=(90, 0, 0), seg=14, tube=6, arc=0.5)
        c.build()
        Obj("glow_lamp_%d" % k).ball((0.2, 0.2, 0.2), (x + 0.9, yy, 3.0), "fff2c0").build()
    sg = Obj("signpost")
    sg.cyl(0.12, 3.0, (4.5, -5.0, 1.5), "6a4222")
    sg.cube((2.6, 0.12, 0.7), (4.5, -5.0, 2.6), "f5f0e0", bevel=0.03)
    sg.build()
    Obj("stand").cube((0.2, 0.2, 2.0), (-4.0, -6.0, 1.0), "444850").build()
    for k, (x, yy) in enumerate([(9, -3), (10.3, -3.2), (-8, -2), (-9.2, -2.4)]):
        Obj("crate_%d" % k).cube((1.2, 1.2, 1.2), (x, yy, 0.6), "paper:%s" % ["2a8b57", "d0202a", "3d8bff", "f2c21a"][k], bevel=0.05).cube((0.2, 1.24, 1.24), (x, yy, 0.6), "ribbon:f5f0e0").build()
    empty("bucket_at", (0, 0.5, 0.9))
    empty("board_at", (0, 5.28, 10.6))
    empty("sign_at", (4.5, -5.1, 2.6))
    empty("screen_at", (-4.0, -6.2, 2.4))
    export("launch_yard")


def moon_ground():
    """The walkable Moon, 90 m across, with its big craters, rim hills and a few rocks. Godot (x, z) is Blender (x, -y)."""
    N = 54
    half = 45.0
    flats = [(0, -10, 6.0), (16, -12, 6.0), (24, 4, 6.0), (12, 20, 6.0), (-8, 8, 8.0), (0, -22, 9.0)]     # Godot x, z of the things that stand
    craters = [(-22, -6, 9.0, 3.6), (-30, 24, 7.0, 2.4), (28, 22, 6.0, 1.8), (-10, 30, 5.0, 1.5), (30, -26, 7.0, 2.0), (-32, -22, 5.0, 1.4)]
    rnd = random.Random(5)
    rocks = []

    def height(x, z):
        h = 0.25 * math.sin(x * 0.27) * math.cos(z * 0.21) + 0.12 * math.sin(x * 0.7 + z * 0.5) + 0.1 * math.cos(z * 0.9 - x * 0.3)
        for cx, cz, r, d in craters:
            q = math.hypot(x - cx, z - cz) / r
            if q < 1.0:
                h -= d * (1 - q * q) ** 1.2
            elif q < 1.35:
                h += 0.35 * d * 0.4 * math.sin((q - 1.0) / 0.35 * math.pi)
        for fx, fz, r in flats:
            q = math.hypot(x - fx, z - fz) / r
            if q < 1.0:
                h *= q * q
        rr = math.hypot(x, z)
        if rr > 34:
            h += ((rr - 34) / 11.0) ** 2 * 3.2
        return h

    bm = bmesh.new()
    grid = [[bm.verts.new((-half + 2 * half * i / N, 0.0, 0.0)) for i in range(N + 1)] for _ in range(N + 1)]
    for j in range(N + 1):
        for i in range(N + 1):
            x, z = -half + 2 * half * i / N, -half + 2 * half * j / N
            grid[j][i].co = Vector((x, -z, height(x, z)))
    faces = []
    for j in range(N):
        for i in range(N):
            f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
            c = f.calc_center_median()
            f.smooth = True
            f.material_index = 0 if c.z < -0.9 else (1 if c.z < 0.4 else (2 if c.z < 3.0 else 3))
            faces.append(f)
    me = bpy.data.meshes.new("ground")
    bm.to_mesh(me)
    bm.free()
    for c in ("3f3c52", "5e5a78", "7e7a98", "a29eb8"):
        me.materials.append(mat(c))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("ground", me))
    r = Obj("rocks")
    for k in range(34):
        x, z = rnd.uniform(-34, 34), rnd.uniform(-34, 34)
        if any(math.hypot(x - fx, z - fz) < fr + 1 for fx, fz, fr in flats) or any(math.hypot(x - cx, z - cz) < cr for cx, cz, cr, _ in craters):
            continue
        s = rnd.uniform(0.4, 1.6)
        r.ball((s, s * rnd.uniform(0.7, 1.1), s * 0.7), (x, -z, height(x, z) + s * 0.25), "8a85a0", rot=(rnd.uniform(0, 30), rnd.uniform(0, 30), rnd.uniform(0, 180)), seg=8)
    r.build()
    export("moon_ground")


EXTRA.update({n.__name__: n for n in (kevin_bits, goose, satellite, sleigh, kevin_rocket, bow, stamp, desk, ticket_machine, flag, catapult, office, launch_yard, moon_ground)})



def build_all(which):
    table = {"giftie": giftie, "box_inside": box_inside, "moon_ball": moon_ball, "earth": earth}
    table.update(EXTRA)
    for n, fn in table.items():
        if which and n not in which:
            continue
        clear()
        fn()


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build_all(args)
