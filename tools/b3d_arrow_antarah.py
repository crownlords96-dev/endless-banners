# Antarah's arrow as Yahya drew it: steel leaf head, brown shaft, rope, torn red feathers.
# 1 m long on z, its head at -z (as arrow.glb). python3 -I tools/b3d_arrow_antarah.py OUT.glb
import bpy, sys, math
from mathutils import Vector as V
bpy.ops.wm.read_factory_settings(use_empty=True)
COL = {"steel": (.50, .54, .61), "edge": (.78, .82, .88), "wood": (.23, .10, .05), "rope": (.55, .36, .12), "red": (.72, .02, .02), "deep": (.42, .01, .015)}
verts, faces, mats, names = [], [], [], list(COL)
FAT = 1.5
def face(m, *ps):
    i = len(verts); verts.extend((p[0] * FAT, .5 - p[1], p[2] * FAT) for p in ps); faces.append(tuple(range(i, i + len(ps)))); mats.append(names.index(m))
def ring(r, y, n, a0=0): return [(math.cos(a0 + 2 * math.pi * i / n) * r, y, math.sin(a0 + 2 * math.pi * i / n) * r) for i in range(n)]
def tube(m, rs, n=6):
    for (r, y), (q, z) in zip(rs, rs[1:]):
        a, b = ring(r, y, n), ring(q, z, n)
        for i in range(n): face(m, a[i], b[i], b[(i + 1) % n], a[(i + 1) % n])
for i in range(4):          # the head: y counts from its point back to the nock
    a = math.pi / 2 * i; o = V((math.cos(a), 0, math.sin(a))); o2 = V((-math.sin(a), 0, math.cos(a))); d = (o + o2).normalized()
    w, w2 = (.05, .02) if i % 2 == 0 else (.02, .05)
    tip, wide, neck = V((0, 0, 0)), V((0, .125, 0)), V((0, .165, 0))
    face("steel", tip, wide + o * w, wide + d * .019); face("edge", tip, wide + d * .019, wide + o2 * w2)
    face("edge", wide + o * w, neck + o * .014, neck + d * .014, wide + d * .019); face("steel", wide + d * .019, neck + d * .014, neck + o2 * .014, wide + o2 * w2)
tube("steel", [(.015, .16), (.016, .19)]); tube("wood", [(.011, .18), (.011, 1.0)], 8)
for y, n in ((.195, 4), (.765, 3), (.955, 2)):
    for k in range(n): tube("rope", [(.011, y + k * .011), (.0155, y + k * .011 + .002), (.0155, y + k * .011 + .007), (.011, y + k * .011 + .009)])
for i in range(4):          # the feathers, five torn barbs each
    a = math.pi / 2 * i + math.pi / 4; o = V((math.cos(a), 0, math.sin(a))); s = V((-math.sin(a), 0, math.cos(a))) * .0022
    for j, out in enumerate((.036, .046, .051, .054, .057)):
        y = .80 + .03 * j; p = [o * .008 + V((0, y, 0)), o * out * .9 + V((0, y + .018, 0)), o * out + V((0, y + .055, 0)), o * .008 + V((0, y + .028, 0))]
        for t in (1, -1):
            q = [p[0] + s * t, p[1] + s * t * .3, p[2] + s * t * .3, p[3] + s * t]
            face("red" if (j + (t > 0)) % 2 else "deep", *(q if t > 0 else q[::-1]))
me = bpy.data.meshes.new("arrow"); me.from_pydata(verts, [], faces)
for n in names:
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*COL[n], 1); b.inputs["Roughness"].default_value = .35 if n in ("steel", "edge") else .85; b.inputs["Metallic"].default_value = .3 if n in ("steel", "edge") else 0
    m.use_backface_culling = False; me.materials.append(m)
for f, m in zip(me.polygons, mats): f.material_index = m
ob = bpy.data.objects.new("arrow", me); bpy.context.scene.collection.objects.link(ob)
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB')
print("DONE", len(faces))
