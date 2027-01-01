"""Tariq's ship and Kusunoki's straw warrior (their ultimates) made ready for the game.

    python3 -I tools/b3d_ult_prop.py ship|straw RAW.glb OUT.glb

RAW is the model made from Yahya's picture. Both stand on y 0 with the origin in their middle:
the ship 2 units long, bow toward +z; the straw warrior 1 unit tall, his arrow toward +z.
Fewer triangles, because the arena holds several of each.
"""
import sys, math, os
import bpy
from mathutils import Matrix
kind, raw, out = sys.argv[1:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=raw)
ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
ob.data.transform(ob.matrix_world); ob.parent = None; ob.matrix_world = Matrix.Identity(4)
for o in list(bpy.data.objects):
    if o is not ob: bpy.data.objects.remove(o)
P = lambda: [v.co for v in ob.data.vertices]
lo, hi = min(p.z for p in P()), max(p.z for p in P())
if kind == "ship":
    k = 2 / (max(p.x for p in P()) - min(p.x for p in P()))
    ob.data.transform(Matrix.Scale(k, 4) @ Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Translation((0, 0, -lo)))
else:
    feet = [p for p in P() if p.z < lo + .12]
    mid = sum((p.copy() for p in feet), feet[0] * 0) / len(feet)
    tip = max(P(), key=lambda p: p.x)
    turn = -math.pi / 2 - math.atan2(tip.y - mid.y, tip.x - mid.x)
    # the bow stands higher than his helmet: measure the helmet
    head = max(p.z for p in P() if math.hypot(p.x - mid.x, p.y - mid.y) < .16)
    print("turn", round(math.degrees(turn)), "tip", tuple(round(v, 2) for v in tip))
    ob.data.transform(Matrix.Scale(1 / (head - lo), 4) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Translation((-mid.x, -mid.y, -lo)))
m = ob.modifiers.new("less", "DECIMATE"); m.ratio = .5
bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.modifier_apply(modifier="less")
ob.name = kind.capitalize()
for i in bpy.data.images:
    if i.size[0] > 1024: i.scale(1024, 1024); i.pack()
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="JPEG", export_image_quality=88)
c = P()
print(len(ob.data.polygons), "game box x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % (min(p.x for p in c), max(p.x for p in c), min(p.z for p in c), max(p.z for p in c), min(-p.y for p in c), max(-p.y for p in c)), os.path.getsize(out) // 1024, "KB")
