# Takes the string out of a bow model, so the game can draw one that the archer pulls.
#   python3 -I tools/b3d_bow_unstring.py BOW.glb OUT.glb [x_half=0.008] [y_from=0.084] [y_to=0.108] [z_half=0.31]
# The bow stands along Blender Z with the string on +Y (a Tripo bow as Yahya's come). A face goes
# when any of its corners lies on the string line. Prints STRING = the two ends in glTF
# coordinates (x, z, -y), for "string" in the character's attach entry.
import bpy, bmesh, sys
a = sys.argv[sys.argv.index(__file__) + 1:] if __file__ in sys.argv else sys.argv[1:]
src, out = a[0], a[1]
xh, y0, y1, zh = [float(a[i]) if len(a) > i else d for i, d in ((2, 0.008), (3, 0.084), (4, 0.108), (5, 0.31))]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
bm = bmesh.new(); bm.from_mesh(ob.data)
mw = ob.matrix_world
on = lambda v: (lambda p: abs(p.x) < xh and y0 < p.y < y1 and abs(p.z) < zh)(mw @ v.co)
gone = [f for f in bm.faces if any(on(v) for v in f.verts)]
zs = [(mw @ v.co) for f in gone for v in f.verts]
top = max(zs, key=lambda p: p.z); bot = min(zs, key=lambda p: p.z)
bmesh.ops.delete(bm, geom=gone, context='FACES')
bm.to_mesh(ob.data); bm.free()
gl = lambda p: [round(p.x, 4), round(p.z, 4), round(-p.y, 4)]
print("STRING faces removed", len(gone), "ends", gl(top), gl(bot))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
