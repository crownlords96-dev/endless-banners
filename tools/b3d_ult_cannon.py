"""Selim's great cannon (ultimate "Grand Battery") made ready for the game.

    python3 -I tools/b3d_ult_cannon.py RAW.glb OUT.glb

RAW is the model made from Yahya's picture. Muzzle toward +z in the game, wheels on the
ground at y 0, the axle's middle at the origin, picture 1024 px.
"""
import sys, math, os
import bpy
from mathutils import Matrix
raw, out = sys.argv[1:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=raw)
ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
ob.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z") @ ob.matrix_world)
ob.parent = None; ob.matrix_world = Matrix.Identity(4)
lo = min(v.co.z for v in ob.data.vertices)
ob.data.transform(Matrix.Translation((0, -.25, -lo)))
for o in list(bpy.data.objects):
    if o is not ob: bpy.data.objects.remove(o)
ob.name = "Cannon"
for i in bpy.data.images:
    if i.size[0] > 1024: i.scale(1024, 1024); i.pack()
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="JPEG", export_image_quality=88)
c = [v.co for v in ob.data.vertices]
print("y", min(p.y for p in c), max(p.y for p in c), "z", min(p.z for p in c), max(p.z for p in c), os.path.getsize(out) // 1024, "KB")
