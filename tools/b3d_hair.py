#!/usr/bin/env python3
"""Harald's growing hair and his crown (Battle Pass season three), after Yahya's pictures
04_hair_stages and 05_crown: solid low-poly locks laid over his real head.
	python3 -I tools/b3d_hair.py assets/3d/chars/harald.glb assets/3d/chars/harald_hair.glb
Makes the skinned meshes hair1 (long, week four), hair2 (longer, with braids, week seven) and
crown (the last week) on his own skeleton: the game (crown3d.gd) hangs one of them on him.
The hair follows the head at the top and the back lower down, so it does not cut into him."""
import math
import os
import random
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

src, out = sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
arm.data.pose_position = "REST"
bpy.context.view_layer.update()
tree = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [p.vertices[:] for p in body.data.polygons])
C = Vector((0, -0.012, 1.665))      # the middle of his skull
rnd = random.Random(96)

# one picture of colours for everything: hair light to dark, steel, crown gold, gem
PAL = ["#ebcf93", "#dab975", "#c19c5a", "#987745", "#8d929c", "#5d626c", "#f6cf58", "#d9a32e", "#a8741c", "#7fe0ff", "#3aa8e8", "#d8f8ff"]
tmp = tempfile.mkdtemp()
pal = Image.new("RGB", (len(PAL) * 8, 8))
for i, c in enumerate(PAL):
	pal.paste(c, (i * 8, 0, i * 8 + 8, 8))
pal.save(os.path.join(tmp, "hair_c.png"))


def outside(p, gap, most=0.21):
	"""p moved away from his axis until it lies `gap` over the skin (not further than `most`)."""
	d = Vector((p.x, p.y - C.y, 0))
	if d.length < 1e-4:
		return p
	n = d.normalized()
	hit = tree.ray_cast(Vector((C.x, C.y, p.z)) + n * 0.7, -n)
	r = min((hit[0] - Vector((C.x, C.y, p.z))).length + gap if hit[0] else d.length, most)
	return Vector((C.x, C.y, p.z)) + n * max(d.length, r)


def scalp(d, gap):
	"""The skin of the head in direction d from its middle, `gap` above it."""
	d = d.normalized()
	hit = tree.ray_cast(C + d * 0.5, -d)
	return (hit[0] if hit[0] else C + d * 0.13) + d * gap


class Shape:
	def __init__(self):
		self.v, self.f, self.c = [], [], []

	def face(self, ids, c):
		self.f.append(ids)
		self.c.append(c)

	def lock(self, path, wide, thick, tone=None, tip=0.0):
		"""A lock: a flat four-sided bar along the path, widest in the middle, ending in a point."""
		n = len(path)
		at = len(self.v)
		base = rnd.choice([0, 1, 1, 2]) if tone is None else tone
		for i, p in enumerate(path):
			t = i / (n - 1)
			fwd = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
			away = p - Vector((C.x, C.y, min(p.z, C.z + 0.05)))
			away = (away - fwd * away.dot(fwd)).normalized()
			side = fwd.cross(away)
			w = wide * (0.62 + 0.38 * math.sin(math.pi * min(1, t * 1.3))) * (1 if t < 0.72 else max(tip, (1 - t) / 0.28))
			h = thick * (1 if t < 0.8 else max(tip, (1 - t) / 0.2))
			root = min(1.0, 0.3 + t * 3.5)
			w, h = w * root, h * root
			self.v += [p + side * w, p + away * h, p - side * w, p - away * h * 0.6]
		for i in range(n - 1):
			for k in range(4):
				a, b = at + i * 4 + k, at + i * 4 + (k + 1) % 4
				dark = 1 if k == 1 else (2 if k > 1 else 0)
				if i >= n - 3:
					dark += 1
				self.face((a, b, b + 4, a + 4), min(3, base + dark))
		self.face((at, at + 3, at + 2, at + 1), 3)

	def ring(self, p, r, h, c=4):
		at = len(self.v)
		for z, k in ((h, 0.94), (h * 0.55, 1.1), (-h * 0.55, 1.1), (-h, 0.94)):
			for i in range(8):
				a = math.tau * i / 8
				self.v.append(p + Vector((math.cos(a) * r * k, math.sin(a) * r * k, z)))
		for j in range(3):
			for i in range(8):
				a, b = at + j * 8 + i, at + j * 8 + (i + 1) % 8
				self.face((a, a + 8, b + 8, b), c if j != 1 else c + (i % 2))
		self.face(tuple(at + i for i in range(8)), c + 1)
		self.face(tuple(at + 24 + 7 - i for i in range(8)), c + 1)

	def braid(self, path, r):
		"""Fat grains, left over right, down the path; then a ring and a tuft."""
		full = [Vector(p) for p in path]
		L = [0.0]
		for a, b in zip(full, full[1:]):
			L.append(L[-1] + (b - a).length)

		def at_len(s):
			for i in range(len(full) - 1):
				if s <= L[i + 1]:
					return full[i].lerp(full[i + 1], (s - L[i]) / max(1e-6, L[i + 1] - L[i]))
			return full[-1]
		n = max(4, int((L[-1] - 0.075) / (r * 1.05)))
		step = (L[-1] - 0.075) / n
		for i in range(n):
			p = at_len(i * step)
			k = 1.0 - 0.28 * i / n
			for s in (-1, 1):
				q = p + Vector((s * r * 0.42 * k, 0, -step * (0.5 if s > 0 else 0)))
				self.grain(q, r * k, s, (i + (s > 0)) % 2)
		e = at_len(L[-1] - 0.068)
		self.ring(e, r * 0.72, r * 0.42)
		end = at_len(L[-1])
		for dx in (-0.006, 0.006):
			self.lock([e + Vector((dx, 0, -0.004)), e.lerp(end, 0.35) + Vector((dx * 1.6, -0.003, 0)), e.lerp(end, 0.7) + Vector((dx * 1.2, 0, 0)), end + Vector((dx, 0, 0))], r * 0.62, r * 0.55)

	def grain(self, p, r, s, tone):
		"""One loop of a braid: a long eight-sided nut leaning inwards."""
		at = len(self.v)
		m = Matrix.Rotation(s * 0.62, 3, "Y")
		self.v.append(p + m @ Vector((0, 0, 1.2 * r)))
		for z, k in ((0.62, 0.62), (-0.1, 0.84), (-0.75, 0.55)):
			self.v += [p + m @ (Vector((math.sin(math.tau * i / 6) * k, -math.cos(math.tau * i / 6) * k, z)) * r) for i in range(6)]
		self.v.append(p + m @ Vector((0, 0, -1.2 * r)))
		for i in range(6):
			j = (i + 1) % 6
			lit = 0 if i in (0, 5) else 1 if i in (1, 4) else 2
			a, b, c = at + 1, at + 7, at + 13
			self.face((at, a + j, a + i), min(3, lit + tone))
			self.face((a + i, a + j, b + j, b + i), min(3, lit + tone))
			self.face((b + i, b + j, c + j, c + i), min(3, lit + tone + 1))
			self.face((c + i, c + j, at + 19), min(3, lit + 2))


def flow(path, end_z, gap, sway=0.0, most=0.21):
	"""From the last point of a scalp path down to end_z, over neck, fur and back."""
	p = path[-1].copy()
	n = max(3, int((p.z - end_z) / 0.045))
	z0 = p.z
	d = Vector((p.x, p.y - C.y, 0))
	for i in range(1, n + 1):
		t = i / n
		k = 1 + 0.10 * math.sin(math.pi * t) + sway * t
		q = Vector((C.x + d.x * k, C.y + d.y * k, z0 + (end_z - z0) * t))
		path.append(outside(q, gap, most))
	return path


def hair(stage):
	s = Shape()
	low = 1.42 if stage == 1 else 1.19
	# combed back over the crown, then down the back
	for k in range(8):
		x = -0.098 + 0.028 * k
		path = [scalp(Vector((x * 1.05, math.cos(a) * -0.13, math.sin(a) * 0.14)), 0.012 + 0.004 * (k % 2)) for a in np.radians([rnd.uniform(40, 50), 64, 86, 108, 134, 158, 178])]
		path[0] = scalp(path[0] - C, 0.001)       # it grows out of his own hair
		s.lock(flow(path, low + rnd.uniform(-0.05, 0.04) + abs(x) * 0.45, 0.018 + 0.009 * (k % 2), 0.0, 0.27), rnd.uniform(0.024, 0.032), 0.014)
	# the sides, layer over layer, behind the ears
	for layer, (first, lift, less) in enumerate(((78, 0.008, 0.0), (86, 0.016, 0.045), (94, 0.022, 0.10))):
		for sgn in (-1, 1):
			for k in range(5 - layer):
				az = math.radians(first + k * 21)
				h = Vector((math.sin(az) * sgn, -math.cos(az), 0))
				path = [scalp(h * math.cos(e) + Vector((0, 0, math.sin(e))), lift) for e in np.radians([66, 44, 22, 0])]
				s.lock(flow(path, low + less + rnd.uniform(-0.05, 0.05), 0.012 + lift, 0.10), rnd.uniform(0.024, 0.033), 0.014)
	# wild ends that stick out
	for sgn in (-1, 1):
		for z, d in ((1.70, 0.05), (1.64, 0.055), (1.58, 0.06), (1.53, 0.05)):
			a = Vector((sgn * 0.126, C.y + 0.03, z))
			s.lock([a, a + Vector((sgn * d * 0.4, 0.005, -0.018)), a + Vector((sgn * d * 0.75, 0.01, -0.035)), a + Vector((sgn * d, 0.012, -0.06))], 0.015, 0.009)
		# a strand that falls over the temple, in front of the ear
		az = math.radians(60)
		h = Vector((math.sin(az) * sgn, -math.cos(az), 0))
		path = [scalp(h * math.cos(e) + Vector((0, 0, math.sin(e))), 0.010) for e in np.radians([62, 42, 24, 8])]
		s.lock(flow(path, 1.555 if stage == 1 else 1.53, 0.010), 0.013, 0.009)
	# the beard: fuller and longer
	end = 1.375 if stage == 1 else 1.36
	for row, (z, dz) in enumerate(((1.488, 0.035), (1.462, 0.0))):
		for k in range(7 - row):
			az = math.radians((k - (6 - row) / 2) * 17)
			n = Vector((math.sin(az), -math.cos(az), 0))
			hit = tree.ray_cast(Vector((0, C.y, z + abs(az) * 0.05)) + n * 0.5, -n)[0] or Vector((0, C.y, z)) + n * 0.12
			a = hit + n * 0.006
			e = end + dz * 0.7 + abs(az) * 0.055
			b = Vector((a.x * 0.72, a.y + 0.012, e))
			s.lock([a + Vector((0, 0.008, 0.016)), a + n * 0.002 + Vector((0, 0, -0.012)), a.lerp(b, 0.55) + n * 0.006, b], 0.022, 0.012)
	if stage == 2:
		def front(x, z, gap):
			hit = tree.ray_cast(Vector((x, -0.7, z)), Vector((0, 1, 0)))[0]
			return Vector((x, (hit.y if hit else -0.1) - gap, z))
		for sgn in (-1, 1):
			s.braid([Vector((sgn * 0.118, -0.07, 1.56)), Vector((sgn * 0.124, -0.10, 1.49)), front(sgn * 0.118, 1.42, 0.026), front(sgn * 0.110, 1.35, 0.026), front(sgn * 0.104, 1.245, 0.024)], 0.025)
		s.braid([Vector((0, -0.150, 1.415)), Vector((0, -0.165, 1.385)), front(0, 1.34, 0.036), front(0, 1.27, 0.030), front(0, 1.17, 0.024)], 0.029)
	return s


def crown():
	s = Shape()
	N = 32
	rx, ry = 0.129, 0.140
	z0, z1 = 1.700, 1.742
	mid = Vector((0, C.y + 0.006, 0))

	def at(i, z, k=1.0):
		a = math.tau * i / N
		return mid + Vector((math.sin(a) * rx * k, -math.cos(a) * ry * k, z - (math.cos(a) * 0.004)))
	rows = [(z0, 1.0), (z0 - 0.001, 1.035), (z0 + 0.007, 1.035), (z0 + 0.009, 1.01), (z1 - 0.009, 1.015), (z1 - 0.007, 1.04), (z1 + 0.001, 1.04)]
	b = len(s.v)
	for z, k in rows:
		s.v += [at(i, z, k) for i in range(N)]
	tone = [8, 6, 8, 7, 8, 6]
	for j in range(len(rows) - 1):
		for i in range(N):
			q = b + j * N
			s.face((q + i, q + (i + 1) % N, q + N + (i + 1) % N, q + N + i), tone[j] - (1 if j == 3 and i % 4 < 2 else 0))
	# the eight points, outside, inside and the tops
	top_o = b + 6 * N
	ins = len(s.v)
	s.v += [at(i, z1 + 0.001, 0.985) for i in range(N)]
	s.v += [at(i, z0, 0.985) for i in range(N)]
	for i in range(N):
		j = (i + 1) % N
		s.face((ins + j, ins + i, ins + N + i, ins + N + j), 8)
		s.face((ins + N + i, b + i, b + j, ins + N + j), 8)
	for p in range(8):
		m = p * 4
		high = 0.052 if p % 2 == 0 else 0.038
		t = len(s.v)
		s.v += [at(m, z1 + high, 1.09), at(m, z1 + high, 1.05)]
		for d in (-2, -1, 0, 1):
			i, j = (m + d) % N, (m + d + 1) % N
			s.face((top_o + i, top_o + j, t), 7 if d < 0 else 6)
			s.face((ins + j, ins + i, t + 1), 8)
		i, j = (m - 2) % N, (m + 2) % N
		s.face((top_o + i, t, t + 1, ins + i), 6)
		s.face((t, top_o + j, ins + j, t + 1), 8)
	# the plaited band: small raised strokes, over and under
	for i in range(N * 2):
		a = i / 2 + 0.25
		if min(a, N - a) < 1.6:
			continue
		up = i % 2 == 0
		p, q = at(a - 0.42, z0 + (0.011 if up else 0.031), 1.03), at(a + 0.42, z0 + (0.031 if up else 0.011), 1.03)
		n = Vector((p.x, p.y - mid.y, 0)).normalized()
		w = Vector((0, 0, 0.0028))
		t = len(s.v)
		s.v += [p - w, q - w, q + w, p + w] + [x + n * 0.004 for x in (p - w, q - w, q + w, p + w)]
		s.face((t + 4, t + 5, t + 6, t + 7), 6)
		s.face((t, t + 1, t + 5, t + 4), 8)
		s.face((t + 7, t + 6, t + 2, t + 3), 7)
	# the ice blue stone on his brow
	g = at(0, (z0 + z1) / 2, 1.05)
	t = len(s.v)
	for k, y in ((1.0, 0.0), (0.72, -0.008)):
		s.v += [g + Vector((math.sin(math.tau * i / 6) * 0.0135 * k, y, math.cos(math.tau * i / 6) * 0.018 * k)) for i in range(6)]
	for i in range(6):
		j = (i + 1) % 6
		s.face((t + j, t + i, t + 6 + i, t + 6 + j), (9, 10, 10, 10, 9, 11)[i])
	s.face((t + 6, t + 11, t + 10, t + 9, t + 8, t + 7), 9)
	return s


mat = bpy.data.materials.new("hair")
mat.use_nodes = True
nt = mat.node_tree
ti = nt.nodes.new("ShaderNodeTexImage")
ti.image = bpy.data.images.load(os.path.join(tmp, "hair_c.png"))
ti.interpolation = "Closest"
bs = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"][0]
bs.inputs["Roughness"].default_value = 0.6
nt.links.new(ti.outputs[0], bs.inputs["Base Color"])
name = {b.name.split(":")[-1].replace("mixamorig_", ""): b.name for b in arm.data.bones}
inv = arm.matrix_world.inverted()
for nm, sh in (("hair1", hair(1)), ("hair2", hair(2)), ("crown", crown())):
	me = bpy.data.meshes.new(nm)
	me.from_pydata([tuple(inv @ v) for v in sh.v], [], [list(f) for f in sh.f])
	ul = me.uv_layers.new()
	for p in me.polygons:
		for li in p.loop_indices:
			ul.data[li].uv = ((sh.c[p.index] + 0.5) / len(PAL), 0.5)
	me.materials.append(mat)
	o = bpy.data.objects.new(nm, me)
	bpy.context.scene.collection.objects.link(o)
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.select_all(action="DESELECT")
	o.select_set(True)
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.mesh.normals_make_consistent(inside=False)
	bpy.ops.object.mode_set(mode="OBJECT")
	head, back = o.vertex_groups.new(name=name["Head"]), o.vertex_groups.new(name=name["Spine2"])
	for i, v in enumerate(sh.v):
		t = 1.0 if nm == "crown" else max(0.0, min(1.0, (v.z - 1.37) / 0.17))
		t = t * t * (3 - 2 * t)
		if t > 0:
			head.add([i], t, "REPLACE")
		if t < 1:
			back.add([i], 1 - t, "REPLACE")
	o.parent = arm
	o.modifiers.new("a", "ARMATURE").object = arm
	print(nm, len(sh.v), sum(len(f) - 2 for f in sh.f))
for a in list(bpy.data.actions):
	bpy.data.actions.remove(a)
bpy.data.objects.remove(body)
for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name not in ("hair1", "hair2", "crown")]:
	bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=False)
print(os.path.getsize(out))
