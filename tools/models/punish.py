"""Models for Punish: the prize wheel, the gacha machine and its capsule.
Run: blender -b -P tools/models/punish.py -- <output dir> [<preview dir>]
Facing: the front of every model looks along Blender -Y, which is +Z in Godot."""
import bpy, bmesh, math, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "."
PREVIEW = argv[1] if len(argv) > 1 else None


def srgb(h):
    h = h.lstrip("#")
    return [(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)]


def lin(c):
    return c ** 2.2


def mat(name, hexcol, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = srgb(hexcol)
    b.inputs["Base Color"].default_value = (lin(c[0]), lin(c[1]), lin(c[2]), 1.0)
    if emit > 0:
        b.inputs["Emission Color"].default_value = (lin(c[0]), lin(c[1]), lin(c[2]), 1.0)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (c[0], c[1], c[2], 1.0)
    return m


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(o, bevel=0.0, smooth=True, segs=2):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = segs
        md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    if smooth:
        bpy.ops.object.shade_smooth()
    o.select_set(False)
    return o


def add(kind, name, mats, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, **kw):
    """One primitive with a single material, applied transforms, origin at `loc` (so it can be moved by its origin later)."""
    if kind == "box":
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=kw.get("v", 24), radius=kw.get("r", 0.5), depth=kw.get("d", 1.0))
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(vertices=kw.get("v", 24), radius1=kw.get("r", 0.5), radius2=kw.get("r2", 0.0), depth=kw.get("d", 1.0))
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=kw.get("v", 24), ring_count=kw.get("rings", 14), radius=kw.get("r", 0.5))
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_segments=kw.get("v", 40), minor_segments=kw.get("mv", 12), major_radius=kw.get("r", 0.5), minor_radius=kw.get("r2", 0.1))
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    o.location = loc
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(mats)
    return finish(o, bevel)


def join(objs, name, origin=(0, 0, 0)):
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.select_set(False)
    return o


def export(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True, export_materials="EXPORT")


def preview(name, cam_loc, target, ortho=0.0, lens=40):
    if not PREVIEW:
        return
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_cavity = True
    sc.display.shading.show_object_outline = True
    sc.display.shading.object_outline_color = (0.05, 0.03, 0.08)
    sc.render.resolution_x = 900
    sc.render.resolution_y = 900
    sc.render.film_transparent = False
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.55, 0.62, 0.7)
    cam = bpy.data.cameras.new("c")
    cam.lens = lens
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    co.location = cam_loc
    d = Vector(target) - Vector(cam_loc)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.filepath = f"{PREVIEW}/{name}.png"
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co)


# ------------------------------------------------------------------------------------ the wheel

SLICES = ["f5eed0", "ff7a1a", "3fb8ff", "8f3df0", "ffd21a", "e0202e", "2a3a8a", "8a8a94", "ff5ab0", "3a2a8a", "3fae49", "ffb81a"]
RAD = 0.95
HUB_Z = 1.55


def wedge(i, n, r, depth, m):
    a0 = i * 2 * math.pi / n
    a1 = (i + 1) * 2 * math.pi / n
    bm = bmesh.new()
    steps = 6
    ring_front = [bm.verts.new((r * math.cos(a0 + (a1 - a0) * k / steps), -depth / 2, r * math.sin(a0 + (a1 - a0) * k / steps))) for k in range(steps + 1)]
    ring_back = [bm.verts.new((v.co.x, depth / 2, v.co.z)) for v in ring_front]
    cf = bm.verts.new((0, -depth / 2, 0))
    cb = bm.verts.new((0, depth / 2, 0))
    for k in range(steps):
        bm.faces.new((cf, ring_front[k + 1], ring_front[k]))
        bm.faces.new((cb, ring_back[k], ring_back[k + 1]))
        bm.faces.new((ring_front[k], ring_front[k + 1], ring_back[k + 1], ring_back[k]))
    bm.faces.new((cf, ring_front[0], ring_back[0], cb))
    bm.faces.new((cf, cb, ring_back[steps], ring_front[steps]))
    me = bpy.data.meshes.new(f"w{i}")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(f"slice_{i}", me)
    bpy.context.collection.objects.link(o)
    me.materials.append(m)
    return o


def build_wheel():
    fresh()
    ink = mat("ink", "26202e")
    gold = mat("gold", "ffc61a")
    white = mat("white", "fdf6e3")
    red = mat("red", "d0202a")
    steel = mat("steel", "6b7480")
    wood = mat("wood", "a8693a")
    bulbm = mat("bulb_glow", "fff3a0", 3.0)
    parts = []
    # the disc: twelve coloured slices, a gold rim, pegs, a hub
    for i, c in enumerate(SLICES):
        parts.append(finish(wedge(i, 12, RAD, 0.12, mat(f"slice{i}", c)), 0.012, True, 1))
    rim = add("torus", "rim", gold, rot=(math.pi / 2, 0, 0), r=RAD + 0.03, r2=0.075, v=48, mv=12)
    parts.append(rim)
    for i in range(12):
        a = i * 2 * math.pi / 12
        parts.append(add("cyl", f"peg{i}", white, loc=(math.cos(a) * (RAD + 0.02), -0.07, math.sin(a) * (RAD + 0.02)), rot=(math.pi / 2, 0, 0), r=0.032, d=0.12, v=10, bevel=0.01))
    parts.append(add("cyl", "hub", gold, loc=(0, -0.09, 0), rot=(math.pi / 2, 0, 0), r=0.16, d=0.1, v=24, bevel=0.02))
    parts.append(add("sphere", "bolt", red, loc=(0, -0.15, 0), scale=(0.1, 0.07, 0.1), r=1.0, v=16, rings=8))
    parts.append(add("cyl", "axle_back", steel, loc=(0, 0.1, 0), rot=(math.pi / 2, 0, 0), r=0.06, d=0.16, v=12))
    disc = join(parts, "disc", (0, 0, 0))
    disc.location = (0, 0, HUB_Z)
    # the pointer: a fat red flapper, hinged above the rim
    tri = bmesh.new()
    pts = [(-0.09, -0.06, 0.0), (0.09, -0.06, 0.0), (0.0, -0.06, -0.3), (-0.09, 0.06, 0.0), (0.09, 0.06, 0.0), (0.0, 0.06, -0.3)]
    vs = [tri.verts.new(p) for p in pts]
    tri.faces.new((vs[0], vs[2], vs[1]))
    tri.faces.new((vs[3], vs[4], vs[5]))
    tri.faces.new((vs[0], vs[1], vs[4], vs[3]))
    tri.faces.new((vs[1], vs[2], vs[5], vs[4]))
    tri.faces.new((vs[2], vs[0], vs[3], vs[5]))
    me = bpy.data.meshes.new("ptr")
    tri.to_mesh(me)
    tri.free()
    pointer = bpy.data.objects.new("pointer", me)
    bpy.context.collection.objects.link(pointer)
    me.materials.append(red)
    pointer.location = (0, -0.16, HUB_Z + RAD + 0.2)
    finish(pointer, 0.015, True, 1)
    cap = add("sphere", "pointer_cap", gold, loc=(0, -0.16, HUB_Z + RAD + 0.2), r=0.075, v=12, rings=8)
    # a stand with castors: two legs up to the axle, a base, four wheels
    stand = []
    for x in (-0.55, 0.55):
        stand.append(add("box", f"leg{x}", wood, loc=(x * 0.62, 0.0, 0.78), rot=(0, math.copysign(0.27, -x), 0), scale=(0.1, 0.14, 1.65), bevel=0.02))
    stand.append(add("box", "base", wood, loc=(0, 0, 0.22), scale=(1.35, 0.8, 0.12), bevel=0.03))
    stand.append(add("box", "axle_bar", steel, loc=(0, 0.14, HUB_Z), scale=(0.34, 0.1, 0.14), bevel=0.02))
    stand.append(add("box", "foot_stripe", red, loc=(0, -0.405, 0.22), scale=(1.2, 0.02, 0.06)))
    st = join(stand, "stand", (0, 0, 0))
    for i, (x, y) in enumerate([(-0.55, -0.3), (0.55, -0.3), (-0.55, 0.3), (0.55, 0.3)]):
        w = add("cyl", f"castor_{i}", ink, loc=(x, y, 0.1), rot=(0, math.pi / 2, 0), r=0.1, d=0.1, v=14, bevel=0.01)
        hub = add("cyl", f"cast_hub_{i}", gold, loc=(x, y, 0.1), rot=(0, math.pi / 2, 0), r=0.05, d=0.12, v=10)
        w = join([w, hub], f"castor_{i}", (x, y, 0.1))
    # bulbs along the front rim (they chase, slowly)
    for i in range(12):
        a = (i + 0.5) * 2 * math.pi / 12
        b = add("sphere", f"bulb_{i}", bulbm, loc=(math.cos(a) * (RAD + 0.0), -0.12, HUB_Z + math.sin(a) * (RAD + 0.0)), r=0.04, v=10, rings=6)
        b.parent = disc
        b.matrix_parent_inverse = disc.matrix_world.inverted()
    # place bulbs at their final world spots (they were created in world space): fine because disc is not rotated
    export(f"{OUT}/wheel.glb")
    preview("wheel_front", (2.2, -4.2, 2.1), (0, 0, 1.0), lens=40)
    preview("wheel_side", (4.0, -1.0, 1.9), (0, 0, 0.9), lens=40)


# ------------------------------------------------------------------------------------ gacha

CAPS = ["ff3b4a", "3fb8ff", "ffd21a", "3fae49", "ff7a1a", "8f3df0", "ff5ab0"]


def build_capsule(only=False):
    if not only:
        return
    fresh()
    top = mat("cap_top_mat", "ff3b4a")
    low = mat("cap_bottom_mat", "fdf6e3")
    a = add("sphere", "cap_top", top, loc=(0, 0, 0), r=0.1, v=20, rings=12)
    b = add("sphere", "cap_bottom", low, loc=(0, 0, 0), r=0.1, v=20, rings=12)
    for o, sign in ((a, 1), (b, -1)):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=(sign > 0), clear_outer=(sign < 0))
        edges = [e for e in bm.edges if e.is_boundary]
        bmesh.ops.contextual_create(bm, geom=edges)
        bm.to_mesh(o.data)
        bm.free()
        finish(o, 0.0, True)
    # a flat band where the halves meet
    ring = add("torus", "cap_ring", mat("cap_ring_mat", "ffc61a"), r=0.1, r2=0.012, v=24, mv=6)
    export(f"{OUT}/capsule.glb")
    preview("capsule", (0.0, -0.55, 0.25), (0, 0, 0), lens=60)


def build_gacha():
    fresh()
    red = mat("red", "d0202a")
    dark = mat("dark", "26202e")
    gold = mat("gold", "ffc61a")
    cream = mat("cream", "fdf6e3")
    steel = mat("steel", "6b7480")
    glass = mat("glass_globe", "dfefff")
    bodyparts = []
    bodyparts.append(add("box", "cabinet", red, loc=(0, 0, 0.36), scale=(0.9, 0.7, 0.72), bevel=0.05))
    bodyparts.append(add("box", "plinth", dark, loc=(0, 0, 0.05), scale=(0.98, 0.78, 0.1), bevel=0.02))
    # a smug face on the front: eyes, brows, the knob for a nose, the tray for a mouth full of teeth
    white = mat("eyewhite", "ffffff")
    black = mat("pupil", "111111")
    for x in (-0.2, 0.2):
        bodyparts.append(add("sphere", f"eye{x}", white, loc=(x, -0.33, 0.6), scale=(1.0, 0.45, 1.15), r=0.105, v=18, rings=10))
        bodyparts.append(add("sphere", f"pupil{x}", black, loc=(x + 0.03, -0.37, 0.59), scale=(1.0, 0.5, 1.0), r=0.045, v=10, rings=6))
        bodyparts.append(add("box", f"brow{x}", dark, loc=(x, -0.355, 0.725), rot=(0, -0.28 * math.copysign(1, x), 0), scale=(0.2, 0.04, 0.05), bevel=0.012))
    bodyparts.append(add("box", "mouth", dark, loc=(0, -0.345, 0.2), scale=(0.62, 0.06, 0.2), bevel=0.02))
    bodyparts.append(add("box", "mouth_hole", mat("hole", "0c0a10"), loc=(0, -0.372, 0.19), scale=(0.54, 0.03, 0.13)))
    for i in range(6):
        bodyparts.append(add("box", f"tooth{i}", white, loc=(-0.22 + i * 0.088, -0.382, 0.245), scale=(0.058, 0.022, 0.06), bevel=0.01))
    bodyparts.append(add("cyl", "coin_plate", gold, loc=(0.3, -0.355, 0.43), rot=(math.pi / 2, 0, 0), r=0.065, d=0.03, v=18, bevel=0.006))
    bodyparts.append(add("box", "coin_slot", dark, loc=(0.3, -0.372, 0.43), scale=(0.012, 0.012, 0.07)))
    bodyparts.append(add("box", "collar", gold, loc=(0, 0, 0.77), scale=(0.7, 0.62, 0.1), bevel=0.03))
    bodyparts.append(add("box", "lid_collar", gold, loc=(0, 0, 1.58), scale=(0.52, 0.52, 0.09), bevel=0.03))
    bodyparts.append(add("sphere", "dome", red, loc=(0, 0, 1.64), scale=(0.28, 0.28, 0.2), r=1.0, v=20, rings=10))
    bodyparts.append(add("sphere", "dome_knob", gold, loc=(0, 0, 1.84), r=0.06, v=12, rings=8))
    for x in (-0.38, 0.38):
        for y in (-0.28, 0.28):
            bodyparts.append(add("cyl", f"foot{x}{y}", dark, loc=(x, y, 0.02), r=0.07, d=0.04, v=10))
    body = join(bodyparts, "body", (0, 0, 0))
    # the globe is a sphere with a base flat enough to sit on the collar
    g = add("sphere", "globe", glass, loc=(0, 0, 1.16), r=0.44, v=28, rings=16)
    # capsule balls inside, in the middle and bottom
    balls = []
    import random
    rnd = random.Random(7)
    k = 0
    pts = []
    for row, (z, n, rr) in enumerate([(0.86, 7, 0.22), (1.0, 6, 0.27), (1.14, 5, 0.3), (1.28, 4, 0.22), (1.4, 2, 0.1)]):
        for j in range(n):
            a = j * 2 * math.pi / n + row * 0.7 + rnd.random() * 0.3
            pts.append((math.cos(a) * rr, math.sin(a) * rr, z))
    ball_parts = []
    for i, p in enumerate(pts):
        c = CAPS[i % len(CAPS)]
        ball_parts.append(add("sphere", f"ballT{i}", mat(f"cap{i}top", c), loc=p, r=0.11, v=14, rings=8))
        ball_parts.append(add("torus", f"ballR{i}", mat("capband", "fdf6e3"), loc=p, r=0.11, r2=0.016, v=14, mv=5))
    balls_obj = join(ball_parts, "balls", (0, 0, 0))
    knob = add("cyl", "knob", gold, loc=(0.0, -0.4, 0.45), rot=(math.pi / 2, 0, 0), r=0.11, d=0.05, v=18, bevel=0.012)
    bar = add("box", "knob_bar", red, loc=(0.0, -0.44, 0.45), scale=(0.2, 0.04, 0.06), bevel=0.015)
    cap2 = add("sphere", "knob_cap", dark, loc=(0.0, -0.455, 0.45), r=0.035, v=10, rings=6)
    knob = join([knob, bar, cap2], "knob", (0, -0.42, 0.45))
    export(f"{OUT}/gacha.glb")
    preview("gacha_front", (1.1, -3.3, 1.7), (0, 0, 0.95), lens=40)
    preview("gacha_side", (3.2, -1.0, 1.5), (0, 0, 0.9), lens=40)


build_wheel()
build_gacha()
build_capsule(True)
