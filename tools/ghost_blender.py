"""The Bannerless Ghost, built in Blender from Yahya's Gemini parts sheet (Jan 2 2027).

A grey soldier of flat facets: helmet with a dark face and two cold eyes, chest plate
with a high collar, shoulder plates, bracers, a torn skirt, wrapped legs, and a plain
straight sword. Every part is a stiff piece that follows ONE bone of Saladin's skeleton,
so he moves with Saladin's clips as they are. Colours are stored on the corners of the
faces (no texture): the game's ghost shader reads them.

    python3 tools/ghost_blender.py assets/3d/chars/saladin.glb assets/3d/chars
        -> ghost_soldier.glb (body + skeleton + clips), ghost_soldier_sword.glb,
           ghost_warden.glb (the chapter's boss), ghost_warden_blade.glb
"""
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector

SRC, OUT = sys.argv[-2], sys.argv[-1]
R = random.Random(96)
B = "mixamorig:"

PAL = {
    "metal": ["#8b8e93", "#9b9ea3", "#7b7e84", "#a8abb0"],
    "metal_dark": ["#63666c", "#6e7177", "#585b61"],
    "body": ["#9a9c9f", "#8e9093", "#a5a7aa"],
    "cloth": ["#6c675f", "#767067", "#615c55"],
    "cloth_dark": ["#4f4c48", "#595651", "#46433f"],
    "wrap": ["#807a70", "#8a847a"],
    "leather": ["#5a544c", "#4e4942"],
    "void": ["#050608"],
    "eye": ["#58c8ff"],
    "blade": ["#a4a7ab", "#b4b7bb", "#93969b"],
}


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return out + [1.0]


class Build:
    """Collects faces as (points, colour key, bone weights of each point)."""

    def __init__(self):
        self.faces = []

    def face(self, pts, key, bones):
        """bones: one {bone: weight} for all points, or a list with one per point."""
        if isinstance(bones, (str, dict)):
            bones = [bones] * len(pts)
        self.faces.append(([Vector(p) for p in pts], key, bones))

    def ring(self, c, ax, r, sides, squash=(1.0, 1.0), turn=0.0):
        """A ring of points round centre c, square to the axis ax."""
        ax = Vector(ax).normalized()
        side = ax.cross(Vector((0, -1, 0)))
        if side.length < 0.2:
            side = ax.cross(Vector((1, 0, 0)))
        side.normalize()
        fwd = ax.cross(side).normalized()
        out = []
        for i in range(sides):
            a = turn + math.tau * i / sides
            out.append(Vector(c) + side * math.cos(a) * r * squash[0] + fwd * math.sin(a) * r * squash[1])
        return out

    def tube(self, rings, key, bones, cap0=True, cap1=True):
        """Skin between rings of equal count. bones: one for all, or one per ring."""
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            ba = bones[k] if isinstance(bones, list) else bones
            bb = bones[k + 1] if isinstance(bones, list) else bones
            n = len(a)
            for i in range(n):
                j = (i + 1) % n
                self.face([a[i], a[j], b[j], b[i]], key, [ba, ba, bb, bb])
        if cap0:
            self.face(list(reversed(rings[0])), key, bones[0] if isinstance(bones, list) else bones)
        if cap1:
            self.face(rings[-1], key, bones[-1] if isinstance(bones, list) else bones)

    def seg(self, p0, p1, r0, r1, sides, key, bone, squash=(1.0, 1.0), turn=0.0):
        ax = Vector(p1) - Vector(p0)
        self.tube([self.ring(p0, ax, r0, sides, squash, turn), self.ring(p1, ax, r1, sides, squash, turn)], key, bone)

    def box(self, c, size, key, bone, rot_z=0.0, tilt_x=0.0):
        c = Vector(c)
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        pts = []
        for sx, sy, sz in [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]:
            v = Vector((sx * hx, sy * hy, sz * hz))
            if tilt_x:
                v.rotate(__import__("mathutils").Euler((tilt_x, 0, 0)))
            if rot_z:
                v.rotate(__import__("mathutils").Euler((0, 0, rot_z)))
            pts.append(c + v)
        for q in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
            self.face([pts[i] for i in q], key, bone)

    def mesh(self, name, arm=None):
        me = bpy.data.meshes.new(name)
        inv = arm.matrix_world.inverted() if arm is not None else None
        bm = bmesh.new()
        col = bm.loops.layers.float_color.new("Col") if False else None
        verts = []
        groups = {}
        flist = []
        for pts, key, bones in self.faces:
            vs = []
            for p, bn in zip(pts, bones):
                # parts are laid out in the world; the mesh lives in the armature's own space
                v = bm.verts.new(inv @ p if inv is not None else p)
                vs.append(v)
                verts.append(v)
                groups[len(verts) - 1] = {bn: 1.0} if isinstance(bn, str) else bn
            try:
                f = bm.faces.new(vs)
            except ValueError:
                continue
            flist.append((f, key))
        bm.verts.index_update()
        bm.faces.index_update()
        keys = [k for _, k in flist]
        bmesh.ops.recalc_face_normals(bm, faces=[f for f, _ in flist if _ != "cloth" and _ != "cloth_dark"])
        bm.to_mesh(me)
        bm.free()
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for poly, key in zip(me.polygons, keys):
            c = lin(R.choice(PAL[key]))
            for li in poly.loop_indices:
                attr.data[li].color = c
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = 0
        mat = bpy.data.materials.new("ghost")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = 1.0
        vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mat.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if arm is not None:
            for vi, w in groups.items():
                for bn, wt in w.items():
                    g = ob.vertex_groups.get(B + bn) or ob.vertex_groups.new(name=B + bn)
                    g.add([vi], wt, "REPLACE")
            ob.parent = arm
            mod = ob.modifiers.new("Armature", "ARMATURE")
            mod.object = arm
        return ob


def body(arm, boss=False):
    mw = arm.matrix_world
    J = {b.name[len(B):]: (mw @ b.head_local, mw @ b.tail_local) for b in arm.data.bones}
    g = Build()
    F = Vector((0, -1, 0))   # his front

    # ---- hips, belt, torn skirt (its hem follows the thighs half-way)
    g.tube([g.ring((0, 0.005, 0.76), (0, 0, 1), 0.15, 8, (1.1, 0.8)), g.ring((0, 0.005, 0.95), (0, 0, 1), 0.155, 8, (1.1, 0.8))], "cloth_dark", "Hips")
    g.tube([g.ring((0, 0.005, 0.93), (0, 0, 1), 0.172, 10, (1.1, 0.82)), g.ring((0, 0.005, 0.985), (0, 0, 1), 0.172, 10, (1.1, 0.82))], "leather", "Hips")
    n = 14
    top = g.ring((0, 0.005, 0.94), (0, 0, 1), 0.168, n, (1.1, 0.85))
    mid = g.ring((0, 0.005, 0.72), (0, 0, 1), 0.23, n, (1.1, 0.9))
    hem = []
    for i, p in enumerate(g.ring((0, 0.005, 0.52), (0, 0, 1), 0.27, n, (1.08, 0.92))):
        hem.append(p + Vector((0, 0, R.choice([0.0, -0.1, 0.06, -0.16, 0.03]))))
    for i in range(n):
        j = (i + 1) % n
        leg_i = "LeftUpLeg" if mid[i].x > 0 else "RightUpLeg"
        leg_j = "LeftUpLeg" if mid[j].x > 0 else "RightUpLeg"
        wi = [{"Hips": 1.0}, {"Hips": 0.7, leg_i: 0.3}, {"Hips": 0.45, leg_i: 0.55}]
        wj = [{"Hips": 1.0}, {"Hips": 0.7, leg_j: 0.3}, {"Hips": 0.45, leg_j: 0.55}]
        g.face([top[i], top[j], mid[j], mid[i]], "cloth", [wi[0], wj[0], wj[1], wi[1]])
        # the hem: torn points, every other strip missing its lower corner
        tip = (hem[i] + hem[j]) * 0.5 + Vector((0, 0, -0.07))
        if i % 3 == 1:
            g.face([mid[i], mid[j], tip], "cloth", [wi[1], wj[1], wj[2]])
        else:
            g.face([mid[i], mid[j], hem[j], tip, hem[i]], "cloth", [wi[1], wj[1], wj[2], wj[2], wi[2]])

    # ---- legs: dark thighs, wraps, knee plates, shins, boots
    for s, side in ((1, "Left"), (-1, "Right")):
        h, k = J[side + "UpLeg"]
        k2, a = J[side + "Leg"]
        g.seg(h + Vector((0, 0, 0.03)), k, 0.092, 0.072, 6, "cloth_dark", side + "UpLeg", (1.0, 1.0))
        d = (k - h)
        for u in (0.45, 0.62):
            c = h + d * u
            g.seg(c - d.normalized() * 0.025, c + d.normalized() * 0.025, 0.09 - 0.02 * u, 0.088 - 0.02 * u, 6, "wrap", side + "UpLeg")
        g.seg(k2, a, 0.07, 0.052, 6, "metal_dark", side + "Leg")
        # knee plate: a pointed shield on the front of the knee
        kc = k2 + F * 0.07 + Vector((0, 0, -0.02))
        g.face([kc + Vector((-0.055, 0, 0.06)), kc + Vector((0.055, 0, 0.06)), kc + Vector((0.06, -0.01, -0.03)), kc + Vector((0, -0.03, -0.1)), kc + Vector((-0.06, -0.01, -0.03))], "metal", side + "Leg")
        g.face([kc + Vector((-0.055, 0, 0.06)), kc + Vector((-0.06, -0.01, -0.03)), k2 + Vector((-0.075, 0, -0.02))], "metal", side + "Leg")
        g.face([kc + Vector((0.055, 0, 0.06)), k2 + Vector((0.075, 0, -0.02)), kc + Vector((0.06, -0.01, -0.03))], "metal", side + "Leg")
        f0, f1 = J[side + "Foot"]
        t1 = J[side + "ToeBase"][1]
        g.seg(f0 + Vector((0, 0.03, -0.02)), Vector((t1.x, t1.y - 0.02, 0.03)), 0.058, 0.04, 5, "metal_dark", side + "Foot", (1.0, 0.75))

    # ---- chest plate: waist, ribs, chest, with a ridge down the front; back plate the same tube
    rings = [
        g.ring((0, 0.008, 0.97), (0, 0, 1), 0.158, 10, (1.1, 0.8)),
        g.ring((0, 0.012, 1.1), (0, 0, 1), 0.165, 10, (1.12, 0.84)),
        g.ring((0, 0.016, 1.24), (0, 0, 1), 0.195, 10, (1.12, 0.86)),
        g.ring((0, 0.022, 1.345), (0, 0, 1), 0.185, 10, (1.12, 0.8)),
        g.ring((0, 0.03, 1.395), (0, 0, 1), 0.105, 10, (1.1, 0.95)),
    ]
    g.tube(rings, "metal", ["Spine", "Spine1", "Spine2", "Spine2", "Spine2"], cap1=False)
    # the lower rim of the plate and the ridge
    g.tube([g.ring((0, 0.008, 0.965), (0, 0, 1), 0.172, 10, (1.1, 0.82)), g.ring((0, 0.008, 1.0), (0, 0, 1), 0.172, 10, (1.1, 0.82))], "metal", "Spine")
    g.face([(0, -0.155, 1.0), (0.05, -0.135, 1.1), (0, -0.19, 1.25), (-0.05, -0.135, 1.1)], "metal", "Spine1")
    g.face([(0, -0.19, 1.25), (0.09, -0.15, 1.3), (0, -0.165, 1.35), (-0.09, -0.15, 1.3)], "metal", "Spine2")
    # ---- the high collar round the neck
    g.tube([g.ring((0, 0.03, 1.375), (0, 0, 1), 0.112, 8, (1.1, 0.95)), g.ring((0, 0.032, 1.455), (0, 0, 1), 0.122, 8, (1.12, 1.0))], "metal", "Spine2", cap0=False, cap1=False)
    g.seg(J["Neck"][0] + Vector((0, 0, -0.03)), J["Head"][0] + Vector((0, 0, 0.05)), 0.06, 0.055, 6, "void", "Neck")

    # ---- shoulder plates: two layered plates over each shoulder
    for s, side in ((1, "Left"), (-1, "Right")):
        sh = J[side + "Arm"][0]
        for lay, (r, drop, key) in enumerate([(0.135, 0.0, "metal"), (0.12, -0.075, "metal")]):
            c = sh + Vector((s * (0.01 + 0.03 * lay), 0, 0.035 + drop))
            top_p = c + Vector((-s * 0.04, 0, 0.055))
            rim = []
            for i in range(7):
                a = -math.pi * 0.5 + math.pi * i / 6.0     # front round the outside to the back
                rim.append(c + Vector((s * (0.03 + r * math.cos(a) * 0.85), r * math.sin(a), -0.06 - 0.02 * abs(math.sin(a)))))
            inner_f = c + Vector((-s * 0.09, -r * 0.8, 0.0))
            inner_b = c + Vector((-s * 0.09, r * 0.8, 0.0))
            for i in range(6):
                g.face([top_p, rim[i], rim[i + 1]], key, side + "Shoulder")
            g.face([top_p, inner_f, rim[0]], key, side + "Shoulder")
            g.face([top_p, rim[6], inner_b], key, side + "Shoulder")
        # ---- arm: stone-grey upper arm with a torn sleeve, forearm, bracer, hand
        a0, a1 = J[side + "Arm"]
        e0, e1 = J[side + "ForeArm"]
        g.seg(a0, a1, 0.06, 0.05, 6, "body", side + "Arm")
        d = (a1 - a0).normalized()
        slee = g.ring(a0 + d * 0.02, d, 0.075, 7)
        for i in range(7):
            j = (i + 1) % 7
            g.face([slee[i], slee[j], (slee[i] + slee[j]) * 0.5 + d * R.uniform(0.07, 0.15)], "cloth", side + "Arm")
        g.seg(e0, e1, 0.05, 0.04, 6, "body", side + "ForeArm")
        fd = (e1 - e0)
        g.seg(e0 + fd * 0.3, e0 + fd * 0.92, 0.066, 0.056, 6, "metal", side + "ForeArm")
        g.seg(e0 + fd * 0.42, e0 + fd * 0.5, 0.071, 0.071, 6, "leather", side + "ForeArm")
        g.seg(e0 + fd * 0.72, e0 + fd * 0.8, 0.064, 0.064, 6, "leather", side + "ForeArm")
        # the bracer's fin on the outside of the arm
        out = Vector((s, 0, 0))
        g.face([e0 + fd * 0.2 + out * 0.075, e0 + fd * 0.55 + out * 0.085, e0 + fd * 0.9 + out * 0.06, e0 + fd * 0.55 + out * 0.055], "metal", side + "ForeArm")
        hd = fd.normalized()
        g.seg(e1 - hd * 0.01, e1 + hd * 0.1, 0.046, 0.04, 5, "body", side + "Hand", (0.75, 1.1))

    # ---- head: the helmet (his face is a dark hole with two cold eyes), its neck guard
    hc = Vector((0, 0.012, 0))
    prof = [(1.455, 0.128), (1.5, 0.122), (1.6, 0.125), (1.68, 0.117), (1.74, 0.085), (1.775, 0.035)]
    rings = [g.ring(hc + Vector((0, 0, z)), (0, 0, 1), r, 10, (1.0, 1.08), math.pi / 10) for z, r in prof]
    g.tube(rings, "metal", "Head", cap0=True, cap1=True)
    # the brim that flares out over the neck, behind and at the sides (part of the head piece)
    brim0 = g.ring(hc + Vector((0, 0, 1.475)), (0, 0, 1), 0.13, 10, (1.0, 1.08), math.pi / 10)
    brim1 = g.ring(hc + Vector((0, 0.01, 1.43)), (0, 0, 1), 0.165, 10, (1.0, 1.1), math.pi / 10)
    for i in range(10):
        j = (i + 1) % 10
        if (brim0[i].y + brim0[j].y) * 0.5 > -0.06:
            g.face([brim0[i], brim0[j], brim1[j], brim1[i]], "metal", "Head")
    # crest: a low ridge from brow to nape
    g.face([(0, -0.14, 1.66), (0.018, -0.1, 1.72), (0.018, 0.1, 1.74), (0, 0.15, 1.6), (-0.018, 0.1, 1.74), (-0.018, -0.1, 1.72)], "metal", "Head")
    g.box((0, 0.0, 1.785), (0.03, 0.2, 0.03), "metal", "Head")
    # the dark face opening and the cheek guards that frame it
    g.face([(-0.062, -0.128, 1.655), (0.062, -0.128, 1.655), (0.05, -0.128, 1.5), (0, -0.124, 1.47), (-0.05, -0.128, 1.5)], "void", "Head")
    g.face([(-0.016, -0.15, 1.66), (0.016, -0.15, 1.66), (0.012, -0.142, 1.52), (-0.012, -0.142, 1.52)], "void", "Head")
    for s in (1, -1):
        g.face([(s * 0.062, -0.134, 1.665), (s * 0.118, -0.075, 1.66), (s * 0.11, -0.07, 1.48), (s * 0.05, -0.134, 1.455)], "metal", "Head")
        g.face([(s * 0.03, -0.142, 1.69), (s * 0.13, -0.09, 1.665), (s * 0.12, -0.08, 1.64), (s * 0.03, -0.14, 1.655)], "metal", "Head")
        # an eye: a small slanted diamond of cold light
        ec = Vector((s * 0.034, -0.1335, 1.612))
        g.face([ec + Vector((-0.02 * s, 0, -0.004)), ec + Vector((0, 0, 0.011)), ec + Vector((0.022 * s, 0, 0.008)), ec + Vector((0, 0, -0.011))], "eye", "Head")
    g.face([(-0.03, -0.142, 1.69), (0.03, -0.142, 1.69), (0.03, -0.14, 1.655), (-0.03, -0.14, 1.655)], "metal", "Head")
    if boss:
        warden(g, J)
    return g.mesh("GhostWarden" if boss else "GhostSoldier", arm)


def warden(g, J):
    """What the Warden of the Eclipse wears over the soldier's shape (Yahya's Gemini sheet, Jan 2 2027):
    a broken spiked ring on his helmet like a black sun's rim, a third great plate on each shoulder with
    a torn fringe, and a long torn cloak."""
    # ---- the broken ring: stands on the helmet facing front, open at the top, thorns outward
    c = Vector((0, 0.02, 1.9))
    rad = 0.185
    gap = math.radians(24)
    n = 14
    pts = []
    for i in range(n + 1):
        a = math.pi * 0.5 + gap + (math.tau - 2 * gap) * i / n      # from just left of the top, round under, to just right of it
        pts.append(c + Vector((math.cos(a) * rad, 0, math.sin(a) * rad)))
    for i in range(n):
        g.seg(pts[i], pts[i + 1], 0.017, 0.017, 4, "metal", "Head", (1.0, 1.5))
    for i in (0, 2, 4, 10, 12, 14):
        d = (pts[i] - c).normalized()
        g.seg(pts[i], pts[i] + d * (0.1 if i in (0, 14) else 0.075), 0.024, 0.002, 4, "metal", "Head")
    # the broken ends turn in as two hooks
    for i, sx in ((0, -1), (n, 1)):
        g.seg(pts[i], pts[i] + Vector((sx * 0.02, 0, 0.07)), 0.018, 0.003, 4, "metal_dark", "Head")
    # ---- a third, great plate on each shoulder, its rim kicked up, and a torn fringe under it
    for s, side in ((1, "Left"), (-1, "Right")):
        sh = J[side + "Arm"][0]
        r = 0.2
        cc = sh + Vector((s * -0.005, 0, 0.1))
        top_p = cc + Vector((-s * 0.07, 0, 0.075))
        rim = []
        for i in range(7):
            a = -math.pi * 0.5 + math.pi * i / 6.0
            rim.append(cc + Vector((s * (0.03 + r * math.cos(a) * 0.9), r * math.sin(a), -0.05 - 0.03 * abs(math.sin(a)) + 0.04 * math.cos(a))))
        inner_f = cc + Vector((-s * 0.1, -r * 0.8, 0.0))
        inner_b = cc + Vector((-s * 0.1, r * 0.8, 0.0))
        for i in range(6):
            g.face([top_p, rim[i], rim[i + 1]], "metal", side + "Shoulder")
        g.face([top_p, inner_f, rim[0]], "metal", side + "Shoulder")
        g.face([top_p, rim[6], inner_b], "metal", side + "Shoulder")
        for i in range(6):
            tip = (rim[i] + rim[i + 1]) * 0.5 + Vector((s * 0.01, 0, -R.uniform(0.07, 0.16)))
            g.face([rim[i], rim[i + 1], tip], "cloth", side + "Shoulder")
    # ---- the cloak: from the shoulders down his back to his shins, torn at the hem
    cols, rows = 7, 6
    zs = [1.44, 1.25, 1.02, 0.8, 0.58, 0.36]
    half = [0.2, 0.27, 0.31, 0.34, 0.37, 0.4]
    back = [0.115, 0.17, 0.19, 0.22, 0.25, 0.28]
    wts = [{"Spine2": 1.0}, {"Spine2": 0.6, "Spine1": 0.4}, {"Spine1": 0.5, "Spine": 0.5}, {"Spine": 0.6, "Hips": 0.4}, {"Hips": 0.7, "Spine": 0.3}, {"Hips": 0.85, "Spine": 0.15}]
    grid = []
    for rI in range(rows):
        row = []
        for cI in range(cols):
            u = cI / (cols - 1) * 2.0 - 1.0
            bulge = back[rI] - 0.05 * u * u + (R.uniform(-0.015, 0.015) if rI else 0.0)
            z = zs[rI] + (R.choice([0.0, -0.09, 0.05, -0.15, 0.02]) if rI == rows - 1 else 0.0)
            row.append(Vector((u * half[rI], bulge, z)))
        grid.append(row)
    for rI in range(rows - 1):
        for cI in range(cols - 1):
            a, b, c2, d = grid[rI][cI], grid[rI][cI + 1], grid[rI + 1][cI + 1], grid[rI + 1][cI]
            wa, wb = wts[rI], wts[rI + 1]
            key = "cloth_dark" if (rI + cI) % 3 else "cloth"
            if rI == rows - 2 and cI % 3 == 1:
                g.face([a, b, (c2 + d) * 0.5 + Vector((0, 0, 0.1))], key, [wa, wa, wb])     # a strip torn short
            else:
                g.face([a, b, c2], key, [wa, wa, wb])
                g.face([a, c2, d], key, [wa, wb, wb])
    # the fold of the cloak round the neck
    fold = g.ring((0, 0.03, 1.45), (0, 0, 1), 0.2, 8, (1.15, 0.85))
    fold2 = g.ring((0, 0.04, 1.4), (0, 0, 1), 0.24, 8, (1.15, 0.9))
    for i in range(8):
        j = (i + 1) % 8
        if (fold[i].y + fold[j].y) * 0.5 > -0.02:
            g.face([fold[i], fold[j], fold2[j], fold2[i]], "cloth_dark", "Spine2")


def blade():
    """The Warden's long curved blade, along +Z like Saladin's: a two-handed grip from -0.5, guard at -0.18,
    the point at +0.95; flat in YZ, curving back toward +Y."""
    g = Build()
    g.seg((0, 0, -0.5), (0, 0, -0.46), 0.034, 0.038, 6, "metal_dark", "x")
    g.seg((0, 0, -0.46), (0, 0, -0.2), 0.022, 0.024, 6, "leather", "x")
    g.box((0, 0, -0.18), (0.045, 0.3, 0.04), "metal_dark", "x")
    t = 0.014
    st = []
    n = 7
    for i in range(n + 1):
        u = i / n
        z = -0.16 + 1.11 * u
        yc = 0.2 * u * u
        w = (0.055 + 0.035 * math.sin(math.pi * min(u * 1.25, 1.0))) * (1.0 if u < 0.8 else max(0.0, (1.0 - u) / 0.2))
        st.append((z, yc, w))
    for i in range(n):
        (z0, y0, w0), (z1, y1, w1) = st[i], st[i + 1]
        for sx in (1, -1):
            e0, e1 = Vector((0, y0 - w0, z0)), Vector((0, y1 - w1, z1))       # the edge
            b0, b1 = Vector((0, y0 + w0 * 0.6, z0)), Vector((0, y1 + w1 * 0.6, z1))   # the back
            m0, m1 = Vector((sx * t, y0, z0)), Vector((sx * t, y1, z1))
            if w1 <= 0.0001:
                g.face([e0, m0, m1] if sx > 0 else [e0, m1, m0], "blade", "x")
                g.face([b0, m1, m0] if sx > 0 else [b0, m0, m1], "blade", "x")
            else:
                g.face([e0, m0, m1, e1] if sx > 0 else [e1, m1, m0, e0], "blade", "x")
                g.face([b0, b1, m1, m0] if sx > 0 else [m0, m1, b1, b0], "metal_dark", "x")
    return g.mesh("WardenBlade")


def sword():
    """Along +Z like Saladin's: grip from -0.5, guard at -0.3, point at +0.5; blade flat in YZ."""
    g = Build()
    g.seg((0, 0, -0.5), (0, 0, -0.47), 0.03, 0.034, 6, "metal_dark", "x")
    g.seg((0, 0, -0.47), (0, 0, -0.31), 0.02, 0.022, 6, "leather", "x")
    g.box((0, 0, -0.295), (0.04, 0.26, 0.035), "metal_dark", "x")
    w, t = 0.05, 0.012
    z0, z1, z2 = -0.28, 0.38, 0.5
    for sx in (1, -1):
        g.face([(0, -w, z0), (sx * t, 0, z0), (sx * t, 0, z1), (0, -w * 0.8, z1)], "blade", "x")
        g.face([(0, w, z0), (0, w * 0.8, z1), (sx * t, 0, z1), (sx * t, 0, z0)], "blade", "x")
        g.face([(0, -w * 0.8, z1), (sx * t, 0, z1), (0, 0, z2)], "blade", "x")
        g.face([(0, w * 0.8, z1), (0, 0, z2), (sx * t, 0, z1)], "blade", "x")
    return g.mesh("GhostSword")


def export(path, anims):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=anims,
        export_animation_mode="NLA_TRACKS", export_yup=True, export_vertex_color="ACTIVE",
        export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True)


# ---- the body on Saladin's skeleton, with all his clips
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type == "MESH":
        bpy.data.objects.remove(o, do_unlink=True)
ob = body(arm)
print("BODY tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))
export(OUT + "/ghost_soldier.glb", True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sw = sword()
print("SWORD tris", sum(len(p.vertices) - 2 for p in sw.data.polygons))
export(OUT + "/ghost_soldier_sword.glb", False)

# ---- the Warden of the Eclipse: the same shape with his ring, great shoulders and cloak, and his long blade
R.seed(1996)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type == "MESH":
        bpy.data.objects.remove(o, do_unlink=True)
ob = body(arm, True)
print("WARDEN tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))
export(OUT + "/ghost_warden.glb", True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sw = blade()
print("BLADE tris", sum(len(p.vertices) - 2 for p in sw.data.polygons))
export(OUT + "/ghost_warden_blade.glb", False)
print("DONE")
