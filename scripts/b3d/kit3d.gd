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

# ---- Arslan: the ram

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

## The golden lion of his shield, its mouth open.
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
