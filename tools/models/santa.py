"""Big Santa: five and a half metres of woken-up Father Christmas, as one glb with animated parts.
Run: blender -b -P tools/models/santa.py -- [--preview dir]
Blender: z up, he faces -y (that is +z in Godot), his left is +x. Pivots (empties) sit at the joints and carry the names the
game animates: hips, spine, belly, head, jaw, brow_l, brow_r, lid_l, lid_r, arm_l, forearm_l, hand_l, f1_l..f4_l (+ f1b_l..), thumb_l,
leg_l, shin_l, foot_l and the same with _r. Everything is built in world coordinates and then parented."""
import bpy, bmesh, math, os, sys
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models", "santa")
def V(*a):
    return Vector(a[0] if len(a) == 1 else a)


_mats = {}

SKIN, SKIN2, RED, RED2, GREEN, GREEN2 = "f0a07f", "e48b6e", "d0202a", "a8161f", "3a8c5a", "f3f1e6"
WHITE, GREY, STORM, GOLD, GOLD2, LEATHER = "fbfbff", "dfe5f0", "a3afc6", "f2c21a", "c28f0e", "1c1a1e"
MASK, PINK, DARK, TEETH = "2b2f6b", "ff9fb8", "5a1424", "fff4dc"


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


def sph(name, loc, size, color, parent=None, rot=(0, 0, 0), glow=False, seg=18, ring=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=ring, radius=1.0)
    return _finish(name, bm, color, parent, loc, rot, size if hasattr(size, "__len__") else (size,) * 3, glow)


def cone(name, loc, r1, r2, h, color, parent=None, rot=(0, 0, 0), seg=16, scale=(1, 1, 1), smooth=True):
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


def limb(name, a, b, r1, r2, color, parent=None, seg=16):
    """A tapering cylinder from world point a (radius r1) to b (radius r2)."""
    a, b = V(a), V(b)
    d = b - a
    q = V((0, 0, 1)).rotation_difference(d.normalized())
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=d.length)
    o = _finish(name, bm, color, parent, (a + b) / 2.0)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = q
    bpy.context.view_layer.update()
    # the parent inverse was taken before the turn: redo it
    if parent is not None:
        o.matrix_parent_inverse = parent.matrix_world.inverted()
    return o


def torus(name, loc, big, small, color, parent=None, rot=(0, 0, 0), seg=20, tseg=8, scale=(1, 1, 1)):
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


def count_tris():
    t = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            t += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return t


# ================================================================ the model

def hand(side, tag, wrist, forearm):
    """A hand that hangs, fingers down (-z), thumb to the front (-y). Fist when the fingers curl towards the palm (medial)."""
    h = pivot("hand_" + tag, wrist, forearm)
    x0 = wrist[0]
    sph("palm_" + tag, (x0, wrist[1], wrist[2] - 0.4), (0.5, 0.34, 0.6), SKIN, h)
    sph("knuckles_" + tag, (x0, wrist[1], wrist[2] - 0.76), (0.54, 0.36, 0.24), SKIN, h)
    fingers = [(0.36, 0.44), (0.12, 0.52), (-0.12, 0.5), (-0.36, 0.4)]
    for i, (dx, ln) in enumerate(fingers):
        p = pivot("f%d_%s" % (i + 1, tag), (x0 + dx * side, wrist[1], wrist[2] - 0.8), h)
        limb("finger%d_%s" % (i + 1, tag), p.location + V((0, 0, 0)), p.location + V((0, 0, -ln)), 0.17, 0.15, SKIN, p, 12)
        sph("fknuckle%d_%s" % (i + 1, tag), p.location, 0.17, SKIN, p, seg=12, ring=8)
        pb = pivot("f%db_%s" % (i + 1, tag), p.location + V((0, 0, -ln)), p)
        limb("fingertip%d_%s" % (i + 1, tag), pb.location, pb.location + V((0, 0, -ln * 0.85)), 0.15, 0.13, SKIN, pb, 12)
        sph("ftip%d_%s" % (i + 1, tag), pb.location + V((0, 0, -ln * 0.85)), (0.13, 0.13, 0.14), SKIN, pb, seg=12, ring=8)
        sph("nail%d_%s" % (i + 1, tag), pb.location + V((0, -0.1, -ln * 0.8)), (0.09, 0.04, 0.11), "f7d8cc", pb, seg=8, ring=5)
    th = pivot("thumb_" + tag, (x0 - 0.3 * side, wrist[1] - 0.24, wrist[2] - 0.4), h)
    limb("thumbbase_" + tag, th.location, th.location + V((-0.06 * side, -0.14, -0.42)), 0.2, 0.16, SKIN, th, 12)
    tb = pivot("thumbb_" + tag, th.location + V((-0.06 * side, -0.14, -0.42)), th)
    limb("thumbtip_" + tag, tb.location, tb.location + V((0, -0.06, -0.34)), 0.16, 0.13, SKIN, tb, 12)
    sph("thumbnail_" + tag, tb.location + V((0, -0.13, -0.3)), (0.09, 0.05, 0.1), "f7d8cc", tb, seg=8, ring=5)
    return h


def arm(side, tag, hips_spine):
    sh = V((1.78 * side, 0.0, 3.55))
    a = pivot("arm_" + tag, sh, hips_spine)
    sph("delt_" + tag, sh, (0.68, 0.64, 0.66), SKIN, a)
    elbow = V((1.86 * side, 0.0, 2.45))
    limb("upperarm_" + tag, sh, elbow, 0.54, 0.46, SKIN, a)
    sph("bicep_" + tag, V((1.86 * side, -0.2, 3.0)), (0.5, 0.46, 0.55), SKIN2, a)
    sph("tricep_" + tag, V((1.88 * side, 0.22, 2.95)), (0.4, 0.34, 0.5), SKIN2, a)
    fa = pivot("forearm_" + tag, elbow, a)
    sph("elbow_" + tag, elbow, 0.5, SKIN, fa)
    wrist = V((1.86 * side, 0.0, 1.5))
    limb("forearm_mesh_" + tag, elbow, wrist, 0.54, 0.38, SKIN, fa)
    sph("wrist_" + tag, wrist, (0.4, 0.36, 0.3), SKIN, fa)
    sph("fbulge_" + tag, V((1.86 * side, -0.1, 2.0)), (0.56, 0.5, 0.5), SKIN2, fa)
    # a vein, because he is on a plan
    limb("vein_" + tag, V((1.86 * side, -0.46, 2.15)), V((1.9 * side, -0.4, 1.7)), 0.045, 0.03, "e0806a", fa, 6)
    hand(side, tag, wrist, fa)


def leg(side, tag, hips):
    hip = V(0.52 * side, 0.0, 1.55)
    t = pivot("leg_" + tag, hip, hips)
    knee = V(0.55 * side, -0.05, 0.95)
    limb("thigh_" + tag, hip, knee, 0.52, 0.42, GREEN, t)
    sk = pivot("shin_" + tag, knee, t)
    sph("kneecap_" + tag, knee, 0.43, GREEN, sk)
    ankle = V(0.55 * side, 0.0, 0.42)
    limb("shin_mesh_" + tag, knee, ankle, 0.42, 0.38, GREEN, sk)
    for i in range(5):                       # polka dots, PJs have a dress code
        sph("dot%d_%s" % (i, tag), V(0.55 * side + 0.34 * math.cos(1.2 + i * 1.3), -0.34 * math.sin(1.2 + i * 1.3) - 0.03, 1.2 - i * 0.18), (0.08, 0.03, 0.08), GREEN2, sk, rot=(0, 0, 0), seg=8, ring=5)
    ft = pivot("foot_" + tag, ankle, sk)
    # the bunny slipper
    sph("slipper_" + tag, V(0.55 * side, -0.25, 0.2), (0.36, 0.62, 0.24), "f6e8ee", ft)
    sph("slipper_heel_" + tag, V(0.55 * side, 0.12, 0.26), (0.34, 0.32, 0.26), "f6e8ee", ft)
    sph("bunny_nose_" + tag, V(0.55 * side, -0.82, 0.22), 0.09, "ff7a9a", ft, seg=10, ring=6)
    for s2 in (-1, 1):
        sph("bunny_eye_%s%d" % (tag, s2), V(0.55 * side + 0.14 * s2, -0.74, 0.33), (0.05, 0.04, 0.07), "151515", ft, seg=8, ring=5)
        sph("bunny_ear_%s%d" % (tag, s2), V(0.55 * side + 0.18 * s2, -0.42, 0.62), (0.1, 0.07, 0.34), "f6e8ee", ft, rot=(0.0, 0.22 * s2, 0.0), seg=12, ring=8)
        sph("bunny_ear_in_%s%d" % (tag, s2), V(0.55 * side + 0.18 * s2, -0.46, 0.62), (0.06, 0.03, 0.27), PINK, ft, rot=(0.0, 0.22 * s2, 0.0), seg=10, ring=6)


def build():
    root = pivot("santa", (0, 0, 0))
    hips = pivot("hips", (0, 0, 1.75), root)
    # pelvis, belt, the buckle
    sph("pelvis", (0, 0, 1.75), (1.0, 0.72, 0.62), GREEN, hips)
    belt = torus("belt", (0, 0, 2.08), 0.82, 0.17, LEATHER, hips, scale=(1.12, 0.84, 1.0), seg=28, tseg=8)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(1.0, 0.16, 1.15), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.07, segments=2, affect="EDGES")
    _finish("buckle", bm, GOLD, hips, (0, -0.72, 2.08), smooth=True)
    box("buckle_hole", (0, -0.815, 2.08), (0.66, 0.05, 0.86), GOLD2, hips, bevel=0.03)
    box("buckle_prong", (0, -0.86, 2.08), (0.1, 0.05, 0.84), GOLD, hips, bevel=0.02)
    for z in (1.78, 2.38):
        sph("buckle_stud_%d" % int(z * 10), (0, -0.82, z), (0.07, 0.04, 0.07), GOLD, hips, seg=8, ring=5)
    # legs
    leg(1, "l", hips)
    leg(-1, "r", hips)
    spine = pivot("spine", (0, 0, 2.15), hips)
    # the tank top: red below the neckline, skin above it
    sph("tank_waist", (0, 0.02, 2.5), (1.02, 0.78, 0.6), RED, spine)
    chest = sph("tank_chest", (0, 0, 3.12), (1.5, 1.1, 0.98), RED, spine)
    sph("chest_skin", (0, -0.08, 3.5), (1.36, 0.78, 0.78), SKIN, spine)
    for s2 in (-1, 1):
        sph("pec_%d" % s2, (0.66 * s2, -0.62, 3.3), (0.74, 0.5, 0.62), RED, spine)
        sph("pec_skin_%d" % s2, (0.66 * s2, -0.6, 3.64), (0.6, 0.4, 0.4), SKIN, spine)
        sph("trap_%d" % s2, (0.78 * s2, 0.05, 3.95), (0.6, 0.48, 0.42), SKIN, spine)
        sph("lat_%d" % s2, (1.15 * s2, 0.38, 3.0), (0.55, 0.42, 0.8), RED2, spine)
        box("strap_%d" % s2, (0.78 * s2, -0.52, 3.6), (0.2, 0.06, 0.62), RED, spine, rot=(0.35, 0, 0.15 * s2), bevel=0.02)
        box("strap_back_%d" % s2, (0.78 * s2, 0.5, 3.6), (0.2, 0.06, 0.62), RED, spine, rot=(-0.3, 0, 0.15 * s2), bevel=0.02)
    # the tank top has a slogan, for the one reader tall enough
    bt = pivot("belly", (0, -0.5, 2.55), spine)
    sph("belly_mesh", (0, -0.58, 2.58), (0.98, 0.78, 0.74), RED, bt)
    sph("belly_button", (0, -1.28, 2.46), (0.07, 0.03, 0.07), RED2, bt, seg=8, ring=5)
    # the neck and the head
    neck = pivot("neck", (0, 0, 4.0), spine)
    limb("neck_mesh", (0, 0, 3.85), (0, 0, 4.35), 0.5, 0.42, SKIN, neck)
    head = pivot("head", (0, 0.05, 4.4), neck)
    sph("skull", (0, 0.05, 4.86), (0.74, 0.7, 0.78), SKIN, head)
    sph("cheek_l", (0.4, -0.38, 4.5), (0.3, 0.26, 0.28), "ee8a84", head)
    sph("cheek_r", (-0.4, -0.38, 4.5), (0.3, 0.26, 0.28), "ee8a84", head)
    sph("nose", (0, -0.7, 4.62), (0.26, 0.28, 0.24), "f58aa0", head)
    sph("nose_shine", (0.06, -0.86, 4.7), (0.06, 0.03, 0.05), "ffd8d8", head, seg=8, ring=5)
    for s2 in (-1, 1):
        t = "l" if s2 > 0 else "r"
        sph("ear_" + t, (0.72 * s2, 0.08, 4.72), (0.12, 0.2, 0.26), SKIN, head)
        sph("sideburn_" + t, (0.62 * s2, -0.12, 4.52), (0.18, 0.3, 0.44), WHITE, head)
        sph("eye_" + t, (0.27 * s2, -0.6, 4.88), (0.17, 0.12, 0.17), "ffffff", head)
        sph("pupil_" + t, (0.27 * s2, -0.71, 4.86), (0.075, 0.04, 0.085), "111111", head, seg=10, ring=6)
        sph("bag_" + t, (0.27 * s2, -0.6, 4.7), (0.2, 0.1, 0.07), SKIN2, head)       # he was asleep
        # half closed, bored, furious
        lid = pivot("lid_" + t, (0.27 * s2, -0.6, 4.95), head)
        sph("lid_mesh_" + t, (0.27 * s2, -0.62, 4.97), (0.19, 0.13, 0.12), SKIN, lid)
        br = pivot("brow_" + t, (0.28 * s2, -0.62, 5.12), head)
        sph("brow_mesh_" + t, (0.28 * s2, -0.66, 5.12), (0.3, 0.1, 0.1), WHITE, br, rot=(0, -0.28 * s2, 0))
        sph("brow_tuft_" + t, (0.12 * s2, -0.68, 5.1), (0.14, 0.09, 0.09), GREY, br)
        sph("brow_tuft2_" + t, (0.44 * s2, -0.6, 5.16), (0.12, 0.08, 0.09), WHITE, br)
        sph("mustache_" + t, (0.3 * s2, -0.72, 4.42), (0.34, 0.2, 0.17), WHITE, head, rot=(0, 0.35 * s2, 0.3 * s2))
        sph("mustache_tip_" + t, (0.62 * s2, -0.6, 4.28), (0.16, 0.13, 0.14), GREY, head, rot=(0, 0, 0.4 * s2))
        # hair: a white storm round the sides and the back
        sph("hair_side_" + t, (0.66 * s2, 0.12, 5.02), (0.22, 0.36, 0.34), WHITE, head)
        sph("hair_back_" + t, (0.4 * s2, 0.5, 4.9), (0.4, 0.3, 0.42), GREY, head)
    sph("hair_top", (0, 0.2, 5.38), (0.58, 0.46, 0.22), WHITE, head)
    for i, (x, y, z, r) in enumerate([(-0.3, 0.1, 5.5, 0.22), (0.25, 0.0, 5.55, 0.24), (0.0, 0.34, 5.46, 0.26), (-0.5, 0.2, 5.28, 0.18)]):
        sph("tuft%d" % i, (x, y, z), (r, r * 0.9, r * 0.8), WHITE, head)
    # sleep mask pushed up: a navy band round the brow with two printed eyes, wide open
    torus("mask_strap", (0, 0.1, 5.2), 0.66, 0.045, MASK, head, scale=(1.04, 1.0, 1.0), seg=32, tseg=6)
    box("mask", (0, -0.62, 5.3), (0.92, 0.1, 0.34), MASK, head, rot=(0.55, 0, 0), bevel=0.06)
    for s2 in (-1, 1):
        sph("mask_eye_%d" % s2, (0.22 * s2, -0.67, 5.33), (0.15, 0.03, 0.1), "ffffff", head, rot=(0.55, 0, 0), seg=12, ring=6)
        sph("mask_pupil_%d" % s2, (0.22 * s2, -0.7, 5.34), (0.05, 0.02, 0.05), "111111", head, rot=(0.55, 0, 0), seg=8, ring=5)
    sph("mask_zzz", (0.0, -0.69, 5.46), (0.12, 0.02, 0.04), "9fb0ff", head, rot=(0.55, 0, 0.3), seg=8, ring=5)
    # the mouth, behind the moustache
    sph("mouth_in", (0, -0.52, 4.2), (0.3, 0.2, 0.17), DARK, head)
    for s2 in (-1, 1):
        box("tooth_up_%d" % s2, (0.07 * s2, -0.7, 4.3), (0.11, 0.05, 0.12), TEETH, head, bevel=0.02)
    # the jaw, with the beard on it
    jaw = pivot("jaw", (0, 0.0, 4.55), head)
    sph("jaw_mesh", (0, -0.36, 4.0), (0.52, 0.42, 0.3), SKIN, jaw)
    sph("tongue", (0, -0.48, 4.08), (0.18, 0.2, 0.06), "d04a5a", jaw)
    for s2 in (-1, 1):
        box("tooth_low_%d" % s2, (0.07 * s2, -0.72, 4.1), (0.11, 0.05, 0.1), TEETH, jaw, bevel=0.02)
    sph("lip_low", (0, -0.64, 4.0), (0.3, 0.13, 0.07), "d0626e", jaw)
    # a beard like a storm cloud: billows, a dark grey belly, and a small bolt in it
    cloud = [(0, -0.58, 3.72, 0.7, 0.5, 0.52, WHITE), (-0.5, -0.4, 3.9, 0.46, 0.4, 0.46, WHITE), (0.5, -0.4, 3.9, 0.46, 0.4, 0.46, WHITE),
             (-0.38, -0.7, 3.45, 0.48, 0.42, 0.42, GREY), (0.4, -0.72, 3.4, 0.5, 0.42, 0.44, GREY), (0, -0.82, 3.28, 0.55, 0.42, 0.42, STORM),
             (-0.72, -0.3, 3.55, 0.36, 0.32, 0.42, STORM), (0.74, -0.3, 3.5, 0.36, 0.32, 0.42, STORM), (0.0, -0.5, 3.05, 0.5, 0.36, 0.36, STORM),
             (-0.3, -0.85, 3.7, 0.3, 0.26, 0.3, WHITE), (0.34, -0.86, 3.74, 0.3, 0.26, 0.3, WHITE), (0, -0.28, 3.3, 0.6, 0.4, 0.4, STORM),
             (-0.2, -0.6, 3.0, 0.3, 0.26, 0.26, "6d7a94"), (0.24, -0.6, 2.98, 0.3, 0.26, 0.26, "6d7a94")]
    for i, (x, y, z, rx, ry, rz, c) in enumerate(cloud):
        sph("beard%d" % i, (x, y, z), (rx, ry, rz), c, jaw, seg=14, ring=8)
    pts = [(0.0, -1.22, 3.98), (0.34, -1.22, 3.98), (0.2, -1.22, 3.66), (0.4, -1.22, 3.66), (0.02, -1.22, 3.1), (0.12, -1.22, 3.5), (-0.14, -1.22, 3.5)]
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bolt = _finish("bolt", bm, "ffe14d", jaw, glow=True, smooth=False)
    bolt.data.materials[0].use_backface_culling = False
    # the arms
    arm(1, "l", spine)
    arm(-1, "r", spine)
    # ears hidden by hair: fine. Back details
    sph("back_tank_hem", (0, 0.1, 2.28), (1.0, 0.75, 0.16), RED2, spine)
    return root


def shoot(path, target, eye, size=900, lens=45):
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
    cam.data.lens = lens
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prev = args[args.index("--preview") + 1] if "--preview" in args else None
    os.makedirs(OUT, exist_ok=True)
    reset()
    build()
    bpy.context.view_layer.update()
    print("MODEL big_santa triangles", count_tris())
    if prev:
        os.makedirs(prev, exist_ok=True)
        shoot(os.path.join(prev, "santa_front.png"), (0, 0, 2.7), (4.0, -13.0, 4.0), lens=50)
        shoot(os.path.join(prev, "santa_side.png"), (0, 0, 2.7), (14.0, -2.0, 3.5), lens=50)
        shoot(os.path.join(prev, "santa_back.png"), (0, 0, 2.7), (-5.0, 13.0, 4.0), lens=50)
        shoot(os.path.join(prev, "santa_head.png"), (0, -0.4, 4.4), (1.8, -4.2, 4.7), lens=50)
        shoot(os.path.join(prev, "santa_hand.png"), (1.8, 0, 1.2), (4.0, -3.5, 2.0), lens=50)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "big_santa.glb"), export_format="GLB", export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_cameras=False, export_lights=False)


main()
