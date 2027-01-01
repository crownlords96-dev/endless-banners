class_name Kit3D
extends RefCounted
## The huge things Muster3D puts together, each as its parts: [mesh, where it sits, does it roll].
## -z is forward, the sand is y = 0. Alpha 1 in the paint = metal.

const WOOD := Color(0.5, 0.3, 0.17, 0.5)
const DARK := Color(0.36, 0.21, 0.12, 0.5)
const IRON := Color(0.56, 0.59, 0.64)
const DIM := Color(0.38, 0.41, 0.46)
const GOLD := Color(0.95, 0.72, 0.26)
const DEEP := Color(0.72, 0.47, 0.13)
const RED := Color(0.66, 0.13, 0.12, 0.5)

static func make(what: String) -> Dictionary:
	match what:
		"moons":
			return moons()
		"wall":
			return wall()
		"gates":
			return gates()
		"bow":
			return bow()
		_:
			return ram()

# ---- tools

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st

static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

static func _q(st: SurfaceTool, c: Color, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	Storm3D._quad(st, c, a, b, d, e)

static func _tri(st: SurfaceTool, c: Color, a: Vector3, b: Vector3, d: Vector3) -> void:
	st.set_color(c)
	for v: Vector3 in [a, b, d]:
		st.add_vertex(v)

## A beam between two points, w x h across, its corners a little cut; the ends can be thinner.
static func beam(st: SurfaceTool, c: Color, a: Vector3, b: Vector3, w: float, h: float, end := 1.0) -> void:
	var on := (b - a).normalized()
	var x := on.cross(Vector3.UP)
	x = Vector3.RIGHT if x.length() < 0.05 else x.normalized()
	var y := x.cross(on)
	var ring: Array = []
	for v: Vector2 in [Vector2(1, 0.7), Vector2(0.7, 1), Vector2(-0.7, 1), Vector2(-1, 0.7), Vector2(-1, -0.7), Vector2(-0.7, -1), Vector2(0.7, -1), Vector2(1, -0.7)]:
		ring.append(x * v.x * w * 0.5 + y * v.y * h * 0.5)
	for i in 8:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 8]
		_q(st, c, a + p, a + q, b + q * end, b + p * end)
		_tri(st, c.darkened(0.15), a, a + q, a + p)
		_tri(st, c.darkened(0.15), b, b + p * end, b + q * end)

## Round an axis: rows of [along, radius, colour].
static func lathe(st: SurfaceTool, at: Vector3, on: Vector3, rows: Array, n := 12) -> void:
	var x := on.cross(Vector3(0.13, 0.9, 0.31)).normalized()
	var y := x.cross(on)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for s in n:
			var p := x * cos(TAU * s / n) + y * sin(TAU * s / n)
			var q := x * cos(TAU * (s + 1) / n) + y * sin(TAU * (s + 1) / n)
			_q(st, a[2], at + on * float(a[0]) + p * float(a[1]), at + on * float(a[0]) + q * float(a[1]), at + on * float(b[0]) + q * float(b[1]), at + on * float(b[0]) + p * float(b[1]))

static func lump(st: SurfaceTool, c: Color, at: Vector3, s: Vector3, n := 8, b := Basis.IDENTITY) -> void:
	var m := n / 2
	for i in m:
		for j in n:
			var q: Array = []
			for v: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
				var la := PI * v.x / m
				var lo := TAU * v.y / n
				q.append(at + b * (Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo)) * s))
			_q(st, c, q[0], q[1], q[2], q[3])

## A lock of the mane: a long kite with a ridge.
static func lock(st: SurfaceTool, c: Color, root: Vector3, tip: Vector3, wide: float, thick: float, up: Vector3) -> void:
	var on := tip - root
	var x := on.normalized().cross(up).normalized()
	var y := x.cross(on.normalized())
	var mid := root + on * 0.42
	var p := [root + y * thick * 0.4, mid + x * wide, mid + y * thick, mid - x * wide, mid - y * thick * 0.6, root - y * thick * 0.4]
	_tri(st, c, p[0], p[1], p[2])
	_tri(st, c.darkened(0.12), p[0], p[2], p[3])
	_tri(st, c, p[1], tip, p[2])
	_tri(st, c.darkened(0.12), p[2], tip, p[3])
	_tri(st, c.darkened(0.3), p[5], p[4], p[1])
	_tri(st, c.darkened(0.3), p[5], p[3], p[4])
	_tri(st, c.darkened(0.3), p[1], p[4], tip)
	_tri(st, c.darkened(0.3), p[4], p[3], tip)

# ---- Philip II: the ram

static func ram() -> Dictionary:
	var all: Array = []
	var st := _st()
	# the bed
	for s: float in [-1.0, 1.0]:
		beam(st, WOOD, Vector3(0.52 * s, 0.56, 1.5), Vector3(0.52 * s, 0.56, -1.5), 0.17, 0.2)
		for z: float in [-1.5, 1.5]:
			beam(st, GOLD, Vector3(0.52 * s, 0.56, z - 0.05), Vector3(0.52 * s, 0.56, z + 0.05), 0.22, 0.25)
	for z: float in [-1.05, 0.0, 1.05]:
		beam(st, DARK, Vector3(-0.72, 0.52, z), Vector3(0.72, 0.52, z), 0.15, 0.15)
	all.append([_done(st), Transform3D.IDENTITY, false])
	# its four wheels
	st = _st()
	lathe(st, Vector3.ZERO, Vector3.RIGHT, [[-0.07, 0.33, DARK], [-0.08, 0.46, WOOD], [-0.06, 0.5, IRON], [0.06, 0.5, IRON], [0.08, 0.46, WOOD], [0.07, 0.33, DARK], [-0.07, 0.33, DARK]], 14)
	for i in 4:
		var d := Vector3(0, cos(PI * i / 4.0), sin(PI * i / 4.0))
		beam(st, WOOD, d * -0.37, d * 0.37, 0.075, 0.075)
	lathe(st, Vector3.ZERO, Vector3.RIGHT, [[-0.15, 0.0, GOLD], [-0.14, 0.08, GOLD], [-0.08, 0.13, DEEP], [0.08, 0.13, DEEP], [0.14, 0.08, GOLD], [0.15, 0.0, GOLD]], 8)
	var wheel := _done(st)
	for v: Vector2 in [Vector2(-0.8, -1.05), Vector2(0.8, -1.05), Vector2(-0.8, 1.05), Vector2(0.8, 1.05)]:
		all.append([wheel, Transform3D(Basis.IDENTITY, Vector3(v.x, 0.5, v.y)), true])
	# two frames that carry the roof
	st = _st()
	for s: float in [-1.0, 1.0]:
		beam(st, WOOD, Vector3(0.56 * s, -0.95, 0), Vector3(0.05 * s, 0.75, 0), 0.15, 0.15)
		lathe(st, Vector3(0.33 * s, -0.2, 0), Vector3(-0.28 * s, 1, 0).normalized(), [[-0.06, 0.09, GOLD], [-0.05, 0.12, GOLD], [0.05, 0.12, GOLD], [0.06, 0.09, GOLD]], 8)
	beam(st, DARK, Vector3(-0.3, 0.05, 0), Vector3(0.3, 0.05, 0), 0.12, 0.12)
	var frame := _done(st)
	for z: float in [-0.95, 0.95]:
		all.append([frame, Transform3D(Basis.IDENTITY, Vector3(0, 1.55, z)), false])
	# the ram itself, with its iron hoops
	st = _st()
	var rows: Array = [[-1.9, 0.0, DARK], [-1.9, 0.2, DARK]]
	for z: float in [-1.3, -0.5, 0.3, 1.1]:
		rows.append_array([[z, 0.23, WOOD], [z, 0.28, IRON], [z + 0.14, 0.28, IRON], [z + 0.14, 0.23, WOOD]])
	rows.append_array([[1.75, 0.23, WOOD], [1.75, 0.31, GOLD], [1.95, 0.31, GOLD], [2.0, 0.25, DEEP]])
	lathe(st, Vector3.ZERO, Vector3.FORWARD, rows, 10)
	for z: float in [-0.95, 0.95]:
		for s: float in [-1.0, 1.0]:
			beam(st, DIM, Vector3(0.22 * s, 0.1, z), Vector3(0.12 * s, 0.62, z), 0.05, 0.05)
	all.append([_done(st), Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -0.1)), false])
	# a roof of steel plates with golden edges, like his armour
	for s: float in [-1.0, 1.0]:
		st = _st()
		for i in 5:
			var z := -1.28 + 0.52 * i
			var c := IRON if i % 2 == 0 else IRON.darkened(0.14)
			var a := Vector3(0.0, 0.04, z)
			var b := Vector3(0.0, 0.04, z + 0.5)
			var out := Vector3(0.86 * s, -0.78, 0)
			_q(st, c, a, b, b + out * 0.55 + Vector3(0.05 * s, 0.05, 0), a + out * 0.55 + Vector3(0.05 * s, 0.05, 0))
			_q(st, c.darkened(0.1), a + out * 0.55 + Vector3(0.05 * s, 0.05, 0), b + out * 0.55 + Vector3(0.05 * s, 0.05, 0), b + out, a + out)
			_q(st, DIM, a - Vector3(0, 0.05, 0), b - Vector3(0, 0.05, 0), b + out - Vector3(0, 0.05, 0), a + out - Vector3(0, 0.05, 0))
			lathe(st, a + out * 0.55 + Vector3(0.05 * s, 0.05, 0.25), Vector3(0.67 * s, 0.74, 0), [[-0.02, 0.07, GOLD], [0.03, 0.05, GOLD], [0.05, 0.0, GOLD]], 6)
		beam(st, GOLD, Vector3(0.86 * s, -0.75, -1.32), Vector3(0.86 * s, -0.75, 1.32), 0.08, 0.1)
		for z: float in [-1.3, 1.3]:
			beam(st, GOLD, Vector3(0, 0.05, z), Vector3(0.88 * s, -0.75, z), 0.08, 0.08)
		# his red cloth under it
		for i in 5:
			var z := -1.2 + 0.52 * i
			_q(st, RED, Vector3(0.84 * s, -0.78, z), Vector3(0.84 * s, -0.78, z + 0.32), Vector3(0.88 * s, -1.05, z + 0.28), Vector3(0.88 * s, -1.05, z + 0.04))
			_tri(st, RED, Vector3(0.88 * s, -1.05, z + 0.04), Vector3(0.88 * s, -1.05, z + 0.28), Vector3(0.89 * s, -1.24, z + 0.16))
		all.append([_done(st), Transform3D(Basis.IDENTITY, Vector3(0, 2.38, 0)), false])
	# the ridge, a golden crest along it
	st = _st()
	beam(st, GOLD, Vector3(0, 0, -1.42), Vector3(0, 0, 1.42), 0.16, 0.16)
	for i in 6:
		var z := -1.2 + 0.46 * i
		lock(st, GOLD, Vector3(0, 0.05, z), Vector3(0, 0.4, z + 0.22), 0.1, 0.07, Vector3.RIGHT)
	all.append([_done(st), Transform3D(Basis.IDENTITY, Vector3(0, 2.44, 0)), false])
	all.append([lion(), Transform3D(Basis.from_scale(Vector3.ONE * 1.02), Vector3(0, 1.14, -2.28)), false])
	return {"reach": 2.95, "size": 0.92, "parts": all}

## The golden lion, its mouth open.
static func lion() -> ArrayMesh:
	var st := _st()
	lump(st, GOLD, Vector3(0, 0.02, 0), Vector3(0.44, 0.47, 0.42), 10)
	# the muzzle: wide at the cheeks, blunt in front
	var top := [Vector3(-0.2, 0.06, -0.34), Vector3(0.2, 0.06, -0.34), Vector3(0.13, 0.0, -0.72), Vector3(-0.13, 0.0, -0.72)]
	var low := [Vector3(-0.24, -0.16, -0.3), Vector3(0.24, -0.16, -0.3), Vector3(0.17, -0.18, -0.7), Vector3(-0.17, -0.18, -0.7)]
	_q(st, GOLD.lightened(0.12), top[0], top[1], top[2], top[3])
	_q(st, GOLD, top[1], low[1], low[2], top[2])
	_q(st, GOLD, top[0], top[3], low[3], low[0])
	_q(st, DEEP, top[3], top[2], low[2], low[3])
	_q(st, Color(0.3, 0.05, 0.03, 0.5), low[0], low[3], low[2], low[1])
	lump(st, DEEP.darkened(0.35), Vector3(0, 0.0, -0.73), Vector3(0.1, 0.06, 0.06), 6)
	for s: float in [-1.0, 1.0]:
		lump(st, GOLD.lightened(0.08), Vector3(0.1 * s, -0.13, -0.66), Vector3(0.12, 0.1, 0.13), 6)
		lump(st, GOLD, Vector3(0.27 * s, -0.08, -0.26), Vector3(0.16, 0.18, 0.17), 6)
		# the brow over the eye, and the eye
		lock(st, GOLD.lightened(0.1), Vector3(0.05 * s, 0.1, -0.47), Vector3(0.34 * s, 0.3, -0.24), 0.07, 0.07, Vector3(0, 0.4, -1))
		lump(st, Color(0.16, 0.05, 0.02, 0.5), Vector3(0.165 * s, 0.09, -0.385), Vector3(0.07, 0.045, 0.04), 6)
		lump(st, GOLD, Vector3(0.34 * s, 0.4, -0.08), Vector3(0.1, 0.13, 0.07), 6)
		# teeth
		for t: Array in [[0.12, -0.18, -0.64, -0.17], [0.13, -0.4, -0.56, 0.13], [0.16, -0.17, -0.48, -0.09]]:
			lathe(st, Vector3(float(t[0]) * s, t[1], t[2]), Vector3(0, signf(t[3]), 0), [[0.0, 0.03, Color(0.96, 0.92, 0.8, 0.5)], [absf(t[3]), 0.0, Color(0.96, 0.92, 0.8, 0.5)]], 5)
	lump(st, GOLD, Vector3(0, 0.3, -0.34), Vector3(0.17, 0.16, 0.12), 6)
	# the lower jaw hangs open
	beam(st, GOLD, Vector3(0, -0.34, -0.16), Vector3(0, -0.46, -0.6), 0.3, 0.13, 0.75)
	lump(st, Color(0.55, 0.1, 0.07, 0.5), Vector3(0, -0.33, -0.42), Vector3(0.09, 0.04, 0.17), 6)
	lock(st, DEEP, Vector3(0, -0.45, -0.5), Vector3(0, -0.8, -0.42), 0.13, 0.07, Vector3(0, 0, -1))
	# the mane lies back in broad locks, each wreath under the one before; a beard hangs under the jaw
	for w: Array in [[9, 0.3, -0.2, 0.68, 0.02, 0.17, GOLD.lightened(0.06)], [11, 0.4, -0.04, 0.84, 0.34, 0.2, DEEP.lightened(0.12)], [11, 0.44, 0.14, 0.84, 0.72, 0.22, GOLD.darkened(0.08)], [8, 0.34, 0.34, 0.5, 1.02, 0.22, DEEP]]:
		var n := int(w[0])
		for i in n:
			var a := TAU * (i + (0.5 if float(w[2]) > -0.1 else 0.0)) / n + PI * 0.5
			var d := Vector3(cos(a), sin(a), 0)
			var l := 1.0 + 0.08 * sin(i * 2.4)
			var root := d * float(w[1]) * Vector3(1.0, 1.05, 1.0) + Vector3(0, 0, w[2])
			lock(st, w[6], root, d * float(w[3]) * l + Vector3(0, -0.08, w[4]), w[5], 0.12, Vector3(d.x, d.y, -0.9))
	return _done(st)

# ---- Osman: the shield of crescents. Its face looks along -z, its middle is the origin.

## A piece of a round plate between two radii and two angles; f0, f1 = how far its face stands out.
static func slab(st: SurfaceTool, c: Color, r0: float, r1: float, f0: float, f1: float, a0: float, a1: float, n: int, thick: float) -> void:
	var at := func(r: float, a: float, z: float) -> Vector3: return Vector3(cos(a) * r, sin(a) * r, -z)
	for i in n:
		var a := lerpf(a0, a1, float(i) / n)
		var b := lerpf(a0, a1, float(i + 1) / n)
		var m := (a + b) * 0.5
		var rm := (r0 + r1) * 0.5
		var fm := (f0 + f1) * 0.5 + 0.015
		var mid: Vector3 = at.call(rm, m, fm)
		var p := [at.call(r0, a, f0), at.call(r0, b, f0), at.call(r1, b, f1), at.call(r1, a, f1)]
		for k in 4:      # cut like a stone
			_tri(st, c.lightened(0.07) if (k + i) % 2 == 0 else c.darkened(0.1), mid, p[k], p[(k + 1) % 4])
		_q(st, DARK, at.call(r0, a, f0 - thick), at.call(r0, b, f0 - thick), at.call(r1, b, f1 - thick), at.call(r1, a, f1 - thick))
		_q(st, c.darkened(0.2), p[3], p[2], at.call(r1, b, f1 - thick), at.call(r1, a, f1 - thick))
		_q(st, c.darkened(0.2), p[0], p[1], at.call(r0, b, f0 - thick), at.call(r0, a, f0 - thick))
	for a: float in [a0, a1]:
		_q(st, c.darkened(0.25), at.call(r0, a, f0), at.call(r1, a, f1), at.call(r1, a, f1 - thick), at.call(r0, a, f0 - thick))

static func moon(st: SurfaceTool, c: Color, at: Vector3, r: float, turn: float, high: float) -> void:
	var b := Basis(Vector3.BACK, turn)
	var n := 10
	var last: Array = []
	for i in n + 1:
		var a := lerpf(0.62, TAU - 0.62, float(i) / n)
		var out := Vector3(cos(a), sin(a), 0) * r
		var w := sin(PI * i / n) * r * 0.46
		var in_ := out - Vector3(cos(a), sin(a), 0) * w
		var now := [at + b * out, at + b * (out.lerp(in_, 0.5)) + Vector3(0, 0, -high), at + b * in_]
		if i > 0:
			_q(st, c, last[0], now[0], now[1], last[1])
			_q(st, c.darkened(0.15), last[1], now[1], now[2], last[2])
		last = now

static func moons() -> Dictionary:
	var all: Array = []
	var st: SurfaceTool
	var steel := Color(0.36, 0.38, 0.42)
	var gold := GOLD.darkened(0.04)
	for i in 3:
		st = _st()
		slab(st, gold, 1.34, 1.52, 0.1, 0.05, TAU * i / 3.0, TAU * (i + 1) / 3.0, 6, 0.14)
		all.append([_done(st), Transform3D.IDENTITY, false])
	for i in 4:
		st = _st()
		var a := TAU * i / 4.0
		slab(st, steel, 0.9, 1.35, 0.17, 0.1, a, a + TAU / 4.0, 4, 0.08)
		for k in 2:
			var d := a + TAU * (k + 0.5) / 8.0
			lump(st, gold, Vector3(cos(d) * 1.13, sin(d) * 1.13, -0.16), Vector3(0.055, 0.055, 0.04), 6)
		all.append([_done(st), Transform3D.IDENTITY, false])
	for i in 2:
		st = _st()
		slab(st, gold, 0.83, 0.92, 0.22, 0.2, PI * i, PI * (i + 1), 8, 0.1)
		all.append([_done(st), Transform3D.IDENTITY, false])
	for i in 4:
		st = _st()
		var a := TAU * i / 4.0
		slab(st, steel.lightened(0.05), 0.42, 0.84, 0.25, 0.2, a, a + TAU / 4.0, 4, 0.08)
		for k in 2:
			var d := a + TAU * (k + 0.5) / 8.0
			moon(st, gold, Vector3(cos(d) * 0.64, sin(d) * 0.64, -0.24), 0.13, d + PI, 0.06)
		all.append([_done(st), Transform3D.IDENTITY, false])
	st = _st()
	lathe(st, Vector3.ZERO, Vector3.FORWARD, [[0.14, 0.44, gold], [0.28, 0.44, gold], [0.38, 0.33, GOLD], [0.44, 0.16, gold], [0.46, 0.0, GOLD]], 10)
	lathe(st, Vector3.ZERO, Vector3.FORWARD, [[0.14, 0.44, DARK], [0.14, 0.0, DARK]], 10)
	moon(st, GOLD.lightened(0.25), Vector3(0, 0, -0.44), 0.2, PI * 0.5, 0.07)
	beam(st, RED, Vector3(0, -0.42, 0.03), Vector3(0, 0.42, 0.03), 0.16, 0.08)
	all.append([_done(st), Transform3D.IDENTITY, false])
	return {"reach": 1.5, "size": 1.12, "mode": "spin", "parts": all}

# ---- Pelias: a line of armour with nobody in it

static func wall() -> Dictionary:
	var all: Array = []
	var st := _st()
	var gold := Color(0.9, 0.66, 0.3)
	lathe(st, Vector3.ZERO, Vector3.FORWARD, [[0.0, 0.8, gold], [0.07, 0.8, gold], [0.09, 0.7, gold], [0.1, 0.68, RED], [0.15, 0.55, RED], [0.17, 0.53, gold], [0.25, 0.3, GOLD], [0.28, 0.0, GOLD]], 16)
	lathe(st, Vector3.ZERO, Vector3.FORWARD, [[0.0, 0.8, DEEP], [0.06, 0.6, DEEP.darkened(0.25)], [0.14, 0.0, DEEP.darkened(0.35)]], 16)
	beam(st, DARK, Vector3(-0.5, 0, -0.02), Vector3(0.5, 0, -0.02), 0.12, 0.05)
	var disc := _done(st)
	var head := lion()
	for i: int in [1, 0, 2]:
		var x: float = (int(i) - 1) * 1.16
		var tr := Transform3D(Basis(Vector3.UP, -0.16 * (i - 1)), Vector3(x, 0.92, -0.3 if i == 1 else -0.08))
		all.append([disc, tr, false])
		all.append([head, tr * Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 0.3)), Vector3(0, 0, -0.28)), false])
	# helmet, shoulders and a red cloak that hangs to the ground
	st = _st()
	lump(st, gold, Vector3(0, 0, 0), Vector3(0.24, 0.27, 0.28), 10)
	beam(st, gold, Vector3(0, -0.12, 0.05), Vector3(0, -0.34, 0.02), 0.38, 0.4, 1.1)
	for s: float in [-1.0, 1.0]:
		lock(st, GOLD, Vector3(0.17 * s, -0.02, -0.2), Vector3(0.1 * s, -0.42, -0.26), 0.1, 0.05, Vector3(0, 0, -1))
		lump(st, GOLD, Vector3(0.4 * s, -0.42, 0.02), Vector3(0.22, 0.14, 0.24), 8)
	lump(st, gold, Vector3(0, -0.72, -0.02), Vector3(0.36, 0.44, 0.24), 8)
	for i in 11:      # the crest, red and white
		var a := lerpf(-1.15, 2.1, i / 10.0)
		var d := Vector3(0, cos(a), sin(a))
		lock(st, Color(0.75, 0.12, 0.1, 0.5) if i % 3 != 1 else Color(0.93, 0.9, 0.84, 0.5), d * 0.22, d * (0.58 - 0.08 * absf(a - 0.4)), 0.1, 0.07, Vector3.RIGHT)
	for i in 4:
		var x0 := -0.4 + 0.2 * i
		var z0 := 0.24 + (0.05 if i % 2 == 0 else 0.0)
		var z1 := 0.24 + (0.05 if i % 2 == 1 else 0.0)
		var c := RED if i % 2 == 0 else RED.darkened(0.18)
		_q(st, c, Vector3(x0, -0.36, z0), Vector3(x0 + 0.2, -0.36, z1), Vector3((x0 + 0.2) * 1.35, -1.62, z1 + 0.28), Vector3(x0 * 1.35, -1.62, z0 + 0.28))
	var man := _done(st)
	for i in 3:
		all.append([man, Transform3D(Basis.IDENTITY, Vector3((i - 1) * 1.16 + 0.1, 1.78, 0.42 if i != 1 else 0.2)), false])
	st = _st()
	lathe(st, Vector3.ZERO, Vector3.FORWARD, [[-1.5, 0.0, GOLD], [-1.3, 0.06, GOLD], [-1.25, 0.04, DARK], [-0.2, 0.045, DARK], [-0.2, 0.06, RED], [0.25, 0.06, RED], [0.25, 0.045, DARK], [1.75, 0.04, DARK], [1.75, 0.07, GOLD], [1.9, 0.06, GOLD], [2.0, 0.13, GOLD], [2.2, 0.1, GOLD], [2.65, 0.0, GOLD.lightened(0.2)]], 8)
	var spear := _done(st)
	for i in 5:
		all.append([spear, Transform3D(Basis(Vector3.RIGHT, -0.03 + 0.05 * (i % 2)), Vector3(-1.72 + 0.86 * i, 1.28 + 0.5 * (i % 2), 0.55)), false])
	return {"reach": 2.0, "size": 1.0, "parts": all}

# ---- Wenwu: the gate. A leaf runs from its hinge (x = 0) outwards, its front looks along -z.

static func gates() -> Dictionary:
	var all: Array = []
	var wood := Color(0.42, 0.24, 0.14, 0.5)
	var top := func(x: float) -> float: return 3.35 - 0.42 * x
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var box := func(st: SurfaceTool, c: Color, x0: float, x1: float, z: float, y0: float, lift: float) -> void:
			var a := [Vector3(x0 * s, y0, -z), Vector3(x1 * s, y0, -z), Vector3(x1 * s, float(top.call(x1)) + lift, -z), Vector3(x0 * s, float(top.call(x0)) + lift, -z)]
			var b: Array = []
			for v: Vector3 in a:
				b.append(Vector3(v.x, v.y, z))
			_q(st, c, a[0], a[1], a[2], a[3])
			_q(st, c, b[0], b[1], b[2], b[3])
			for i in 4:
				_q(st, c.darkened(0.2), a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i])
		for i in 4:
			var st := _st()
			box.call(st, wood.darkened(0.12 * (i % 2)), 0.1 + 0.4 * i, 0.485 + 0.4 * i, 0.07, 0.12, 0.0)
			for y: float in [0.55, 2.2]:      # iron across the boards
				beam(st, DIM, Vector3((0.1 + 0.4 * i) * s, y, -0.08), Vector3((0.49 + 0.4 * i) * s, y, -0.08), 0.03, 0.14)
				beam(st, DIM, Vector3((0.1 + 0.4 * i) * s, y, 0.08), Vector3((0.49 + 0.4 * i) * s, y, 0.08), 0.03, 0.14)
				for z: float in [-0.1, 0.1]:
					lump(st, GOLD, Vector3((0.29 + 0.4 * i) * s, y, z), Vector3(0.045, 0.045, 0.04), 6)
			all.append([_done(st), Transform3D.IDENTITY, false, side])
		# the golden frame: foot and head, then the post at its outer edge
		var st := _st()
		beam(st, GOLD, Vector3(0.0, 0.09, 0), Vector3(1.78 * s, 0.09, 0), 0.24, 0.18)
		beam(st, GOLD, Vector3(0.0, top.call(0.0), 0), Vector3(1.78 * s, top.call(1.78), 0), 0.24, 0.2)
		all.append([_done(st), Transform3D.IDENTITY, false, side])
		st = _st()
		beam(st, GOLD, Vector3(1.76 * s, 0.0, 0), Vector3(1.76 * s, float(top.call(1.76)) + 0.12, 0), 0.2, 0.24)
		beam(st, GOLD, Vector3(0.05 * s, 0.0, 0), Vector3(0.05 * s, float(top.call(0.0)) + 0.16, 0), 0.14, 0.24)
		all.append([_done(st), Transform3D.IDENTITY, false, side])
		st = _st()
		for z: float in [-1.0, 1.0]:
			lathe(st, Vector3(0.9 * s, 1.4, 0.06 * z), Vector3(0, 0, z), [[0.0, 0.4, DEEP], [0.05, 0.4, GOLD], [0.07, 0.31, GOLD], [0.2, 0.22, GOLD], [0.27, 0.0, GOLD.lightened(0.1)]], 12)
		all.append([_done(st), Transform3D.IDENTITY, false, side])
		st = _st()
		for z: float in [-1.0, 1.0]:
			for y: float in [0.95, 2.62]:
				beam(st, GOLD, Vector3(1.35 * s, y + 0.12, 0.05 * z), Vector3(1.35 * s, y + 0.12, 0.17 * z), 0.16, 0.16)
				var mid := Vector3(1.35 * s, y - 0.02, 0.15 * z)
				Storm3D._rod(st, GOLD, func(t: float) -> Vector3: return mid + Vector3(cos(TAU * t) * 0.15, sin(TAU * t) * 0.15, 0), 0.032, 10, 5)
		all.append([_done(st), Transform3D.IDENTITY, false, side])
	return {"reach": 1.0, "size": 0.95, "mode": "gates", "parts": all}

# ---- Arslan: the bow and arrow of the Seljuks. The bow is leaf 0, the arrow leaf 1, the two
# ---- halves of the string come last and are stretched by Muster3D from "tip" to the arrow.

static func bow() -> Dictionary:
	var all: Array = []
	var st: SurfaceTool
	var horn := Color(0.46, 0.22, 0.14, 0.5)
	# along one limb: how far up, how far ahead (-z), how wide, how thick
	var limb := [[0.2, -0.62, 0.24, 0.2], [0.62, -0.7, 0.34, 0.16], [1.08, -0.52, 0.32, 0.15], [1.46, -0.14, 0.25, 0.13], [1.7, 0.16, 0.19, 0.13], [1.98, 0.14, 0.13, 0.12], [2.2, -0.08, 0.05, 0.06]]
	st = _st()
	beam(st, RED, Vector3(0, -0.24, -0.62), Vector3(0, 0.24, -0.62), 0.2, 0.22)
	for y: float in [-0.27, -0.09, 0.09, 0.27]:
		lathe(st, Vector3(0, y, -0.62), Vector3.UP, [[-0.035, 0.1, GOLD], [-0.02, 0.17, GOLD], [0.02, 0.17, GOLD], [0.035, 0.1, GOLD]], 10)
	all.append([_done(st), Transform3D.IDENTITY, false, 0])
	for side: float in [1.0, -1.0]:
		for i in limb.size() - 1:
			var a: Array = limb[i]
			var b: Array = limb[i + 1]
			var p := Vector3(0, float(a[0]) * side, a[1])
			var q := Vector3(0, float(b[0]) * side, b[1])
			st = _st()
			var tip := i >= 4
			beam(st, GOLD if tip else horn, p, q, a[2], a[3], float(b[2]) / float(a[2]))
			var on := (q - p).normalized()
			if not tip:      # a red belly, a gold back with a ridge, a gold ring at the joint
				var out := Vector3.RIGHT.cross(on) * side
				if out.z > 0.0:
					out = -out
				beam(st, GOLD, p + out * 0.07, q + out * 0.06, float(a[2]) * 0.5, 0.1, 0.8)
				beam(st, RED, p - out * 0.07, q - out * 0.06, float(a[2]) * 0.6, 0.06, 0.8)
			lathe(st, p, on, [[-0.05, 0.08, DEEP], [-0.04, float(a[2]) * 0.66, GOLD], [0.04, float(a[2]) * 0.66, GOLD], [0.05, 0.08, DEEP]], 8)
			all.append([_done(st), Transform3D.IDENTITY, false, 0])
	# the arrow: from its nock at z 0 to its point
	for i in 2:
		st = _st()
		var z := -1.25 * i
		beam(st, WOOD, Vector3(0, 0, z), Vector3(0, 0, z - 1.25), 0.13, 0.13)
		lathe(st, Vector3(0, 0, z), Vector3.FORWARD, [[0.0, 0.0, GOLD], [0.0, 0.11, GOLD], [0.12, 0.11, GOLD], [0.12, 0.05, GOLD]], 8)
		all.append([_done(st), Transform3D.IDENTITY, false, 1])
	for i in 3:
		st = _st()
		var d := Vector3(0, 1, 0).rotated(Vector3.BACK, TAU * i / 3.0)
		var w := Vector3.BACK.cross(d) * 0.025
		for k in 4:      # a feather in four cuts
			var z0 := -0.12 - 0.2 * k
			var c := RED if k % 2 == 0 else RED.darkened(0.25)
			var h0 := 0.36 - 0.055 * k
			for s: float in [1.0, -1.0]:
				_q(st, c, d * 0.05 + Vector3(0, 0, z0) + w * s, d * h0 + Vector3(0, 0, z0 + 0.16), d * (h0 - 0.07) + Vector3(0, 0, z0 - 0.06), d * 0.05 + Vector3(0, 0, z0 - 0.2) + w * s)
		all.append([_done(st), Transform3D.IDENTITY, false, 1])
	st = _st()
	var steel := Color(0.74, 0.78, 0.84)
	lathe(st, Vector3(0, 0, -2.42), Vector3.FORWARD, [[0.0, 0.07, GOLD], [0.03, 0.17, GOLD], [0.16, 0.14, DEEP], [0.2, 0.08, GOLD]], 8)
	for v: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		for u: Vector3 in [Vector3.UP, Vector3.DOWN]:      # a broad four-sided head with barbs
			var c := steel if u.y > 0.0 else steel.darkened(0.2)
			_tri(st, c, Vector3(0, 0, -3.5), v * 0.36 + Vector3(0, 0, -2.62), u * 0.13 + Vector3(0, 0, -2.75))
			_tri(st, c.darkened(0.12), v * 0.36 + Vector3(0, 0, -2.62), v * 0.3 + Vector3(0, 0, -2.42), u * 0.13 + Vector3(0, 0, -2.75))
			_tri(st, c.darkened(0.25), v * 0.3 + Vector3(0, 0, -2.42), u * 0.06 + Vector3(0, 0, -2.6), u * 0.13 + Vector3(0, 0, -2.75))
	all.append([_done(st), Transform3D.IDENTITY, false, 1])
	for i in 2:      # one metre of string, upright
		st = _st()
		lathe(st, Vector3.ZERO, Vector3.UP, [[0.0, 0.022, Color(0.95, 0.9, 0.75)], [1.0, 0.022, Color(0.95, 0.9, 0.75)]], 5)
		all.append([_done(st), Transform3D.IDENTITY, false, 0])
	return {"reach": 3.3, "size": 0.95, "mode": "bow", "tip": Vector3(0, 1.92, 0.2), "parts": all}
