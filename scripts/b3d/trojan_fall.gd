class_name TrojanFall
extends Node3D
## How the great things come down (Yahya, Jan 2 2027: better falls, better physics of the map).
## What stands on a foot is a pendulum on its head: it trembles, goes over slowly and then ever faster
## (1.5 g sin a / height). Stone comes apart on the way in pieces of its own shape: the mesh is cut by the
## planes half way between points strewn in it (Voronoi cells), the cuts are closed, and every piece is a rigid
## body with the speed it had in the fall. When they lie still they become one mesh again: one draw, no cost.
## Trees break over a stump, hit, spring back once and lie with a crushed crown.
## Everything here is written for this game; the way of doing it is the known one (see the PR for what was read).

const G := 14.0                # a little more than the earth's: falls read heavier
const MOST := 44               # rigid pieces at once; over it the oldest heap is set still at once
const LAYER := 1 << 12

var host: Trojan3D
var ruin: TrojanRuin
var leans: Array[Dictionary] = []
var heaps: Array[Dictionary] = []      # {parts: [[body, mesh, when, speed, turn]], t, near the end: quiet}
var wrecks: Array[Dictionary] = []     # what lies still: {n, pts, k}
var jobs: Array[Callable] = []         # cutting, one piece a frame
var look := 0.0
var said := {"pieces": 0, "crushed": 0, "most": 0, "slow": 0.0}
var rng := RandomNumberGenerator.new()
static var _pm: PhysicsMaterial

func setup(h: Trojan3D, r: TrojanRuin) -> void:
	host = h
	ruin = r
	rng.randomize()
	if _pm == null:
		_pm = PhysicsMaterial.new()
		_pm.friction = 0.85
		_pm.bounce = 0.12
	r.add_child(self)

# ---------------------------------------------------------------- cutting

## The part of `polys` on the near side of a plane; the cut is closed with a face of `col`.
## A poly: [surface, points, normals, colours, uvs].
static func clip(polys: Array, n: Vector3, d: float, col := Color(0, 0, 0, 0)) -> Array:
	var out := []
	var rim := PackedVector3Array()      # the cut's edges, two corners each
	var hue := Color(0, 0, 0)
	var like: Array = []
	for p: Array in polys:
		var v: PackedVector3Array = p[1]
		var inside := 0
		var c := v.size()
		for q in v:
			if n.dot(q) <= d:
				inside += 1
		if inside == c:
			out.append(p)
			continue
		if inside == 0:
			continue
		var nn: PackedVector3Array = p[2]
		var nc: PackedColorArray = p[3]
		var nu: PackedVector2Array = p[4]
		var a := [p[0], PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		var was := rim.size()
		for i in c:
			var j := (i + 1) % c
			var di := n.dot(v[i]) - d
			var dj := n.dot(v[j]) - d
			if di <= 0.0:
				a[1].append(v[i]); a[2].append(nn[i]); a[3].append(nc[i]); a[4].append(nu[i])
			if (di <= 0.0) != (dj <= 0.0):
				var k := di / (di - dj)
				var x := v[i].lerp(v[j], k)
				a[1].append(x); a[2].append(nn[i].lerp(nn[j], k)); a[3].append(nc[i].lerp(nc[j], k)); a[4].append(nu[i])
				rim.append(x)
				hue += nc[i]
		if rim.size() != was + 2:
			rim.resize(was)
		if a[1].size() > 2:
			out.append(a)
			if like.is_empty() or like[0] > p[0]:
				like = p
	if rim.size() < 6:
		return out
	# edges that touch belong to one face: a cut through two pillars gives two faces, not one between them
	var of := {}
	var up: Array[int] = []
	var key := PackedInt32Array()
	for q in rim:
		var w := Vector3i((q * 250.0).round())
		if not of.has(w):
			of[w] = up.size()
			up.append(up.size())
		key.append(of[w])
	for i in range(0, key.size(), 2):
		var r := _root(up, key[i])
		up[_root(up, key[i + 1])] = r
	var loops := {}
	for i in range(0, key.size(), 2):
		var r := _root(up, key[i])
		if not loops.has(r):
			loops[r] = PackedVector3Array()
		loops[r].append(rim[i])
		loops[r].append(rim[i + 1])
	var c2 := col
	if col.a == 0.0:
		c2 = hue / maxf(1.0, rim.size())
		c2 = c2.lightened(0.10) * (maxf(0.62, c2.v) / maxf(0.05, c2.v))
		c2.a = 1.0
	var u: Vector2 = (like[4] as PackedVector2Array)[0]
	for r: int in loops:
		var l: PackedVector3Array = loops[r]
		if l.size() < 6:
			continue
		var mid := Vector3.ZERO
		for q in l:
			mid += q / l.size()
		for i in range(0, l.size(), 2):
			var a := l[i]
			var b := l[i + 1]
			if a.distance_squared_to(b) < 1e-7:
				continue
			if (a - mid).cross(b - mid).dot(n) > 0.0:      # front faces run with the clock
				var w := a
				a = b
				b = w
			out.append([like[0], PackedVector3Array([mid, a, b]), PackedVector3Array([n, n, n]), PackedColorArray([c2, c2, c2]), PackedVector2Array([u, u, u])])
	return out

static func _root(up: Array[int], i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i

static func polys(m: ArrayMesh) -> Array:
	var out := []
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for t in range(0, v.size(), 3):
			out.append([s, v.slice(t, t + 3), n.slice(t, t + 3), c.slice(t, t + 3), u.slice(t, t + 3)])
	return out

## Back to a mesh round `mid`, with the materials of `like`.
static func solid(list: Array, like: ArrayMesh, mid: Vector3, big := 1.0) -> ArrayMesh:
	var per := {}
	for p: Array in list:
		if not per.has(p[0]):
			per[p[0]] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		var q: Array = per[p[0]]
		for i in range(1, p[1].size() - 1):
			for k: int in [0, i, i + 1]:
				q[0].append((p[1][k] - mid) * big); q[1].append(p[2][k]); q[2].append(p[3][k]); q[3].append(p[4][k])
	var out := ArrayMesh.new()
	for s: int in per:
		_surface(out, per[s], like.surface_get_material(s), like.surface_get_name(s))
	return out

static func _surface(out: ArrayMesh, q: Array, mat: Material, what: String) -> void:
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = q[0]
	b[Mesh.ARRAY_NORMAL] = q[1]
	b[Mesh.ARRAY_COLOR] = q[2]
	b[Mesh.ARRAY_TEX_UV] = q[3]
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	out.surface_set_material(out.get_surface_count() - 1, mat)
	out.surface_set_name(out.get_surface_count() - 1, what)

## Strews the work over the frames: one cell a frame. `into` fills with [middle, mesh, hull].
func _shatter(m: ArrayMesh, seeds: PackedVector3Array, into: Array, keep := 1.0) -> void:
	var all := clip(polys(m), Vector3.DOWN, -0.02)      # what is under the ground stays there
	for p: Array in all:            # the shade it had while it stood does not go with the pieces
		for i in p[3].size():
			var c: Color = p[3][i]
			if c.v < 0.58:
				p[3][i] = Color(c * (0.58 / maxf(0.05, c.v)), 1.0)
	for k in seeds.size():
		jobs.append(func() -> void:
			var mine := all
			for j in seeds.size():
				if j != k and not mine.is_empty():
					var n := (seeds[j] - seeds[k]).normalized()
					mine = clip(mine, n, n.dot((seeds[j] + seeds[k]) * 0.5))
			if mine.size() < 4:
				return
			var box := AABB(mine[0][1][0], Vector3.ZERO)
			for p: Array in mine:
				for q: Vector3 in p[1]:
					box = box.expand(q)
			if box.size.length() < 0.15:
				return
			var mid := box.get_center()
			var hull := PackedVector3Array()
			for w in 20:            # the farthest corner each way is enough of a hull
				var y := 1.0 - 2.0 * (w + 0.5) / 20.0
				var d := Vector3(cos(w * 2.39996) * sqrt(1.0 - y * y), y, sin(w * 2.39996) * sqrt(1.0 - y * y))
				var best := -INF
				var at := Vector3.ZERO
				for p: Array in mine:
					for q: Vector3 in p[1]:
						if d.dot(q) > best:
							best = d.dot(q)
							at = q
				hull.append((at - mid) * 0.95 * keep)
			into.append([mid, solid(mine, m, mid, keep), hull, box.size * keep]))

func _rush() -> void:
	while not jobs.is_empty():
		_one()

func _one() -> void:
	var t := Time.get_ticks_usec()
	(jobs.pop_front() as Callable).call()
	said["slow"] = maxf(said["slow"], (Time.get_ticks_usec() - t) / 1000.0)

## It stands a moment longer, until its pieces are cut.
func _ready_then(m: ArrayMesh, at: Vector3, what: Callable) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	add_child(mi)
	jobs.append(func() -> void:
		mi.queue_free()
		what.call())

# ---------------------------------------------------------------- pieces

## Every cell becomes a body. `how`: (middle of the piece) -> [seconds it still holds, speed, turning].
func _loose(cells: Array, place: Transform3D, how: Callable, k: String) -> void:
	var h := {"parts": [], "t": 0.0, "k": k}
	for c: Array in cells:
		var b := RigidBody3D.new()
		b.collision_layer = LAYER
		b.collision_mask = TrojanProps.LAYER | TrojanProps.LOOSE | LAYER
		b.gravity_scale = G / 9.8
		b.mass = clampf(c[3].x * c[3].y * c[3].z * 300.0, 4.0, 220.0)
		b.physics_material_override = _pm
		b.linear_damp = 0.15
		b.angular_damp = 0.9
		b.freeze = true
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = c[2]
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = c[1]
		b.add_child(mi)
		add_child(b)
		b.global_transform = place * Transform3D(Basis.IDENTITY, c[0])
		var w: Array = how.call(c[0])
		h["parts"].append([b, mi, w[0], w[1], w[2]])
	said["pieces"] += cells.size()
	heaps.append(h)
	var n := 0
	for q in heaps:
		n += q["parts"].size()
	said["most"] = maxi(said["most"], n)
	while n > MOST and heaps.size() > 1:
		n -= heaps[0]["parts"].size()
		_still(heaps.pop_front())

## They lie: one mesh of them all.
func _still(h: Dictionary) -> void:
	var per := {}
	var pts := PackedVector3Array()
	for p: Array in h["parts"]:
		var b: RigidBody3D = p[0]
		var at := b.global_transform
		if at.origin.y < -3.0 or absf(at.origin.x) > 130.0:
			b.queue_free()
			continue
		at.origin.y -= 0.03
		if TrojanMap.in_river(Vector2(at.origin.x, at.origin.z)):
			at.origin.y -= 0.45
		pts.append(at.origin)
		var m: ArrayMesh = (p[1] as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var what := m.surface_get_name(s)
			if not per.has(what):
				per[what] = [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()], m.surface_get_material(s)]
			var a := m.surface_get_arrays(s)
			per[what][0][0].append_array(at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			per[what][0][1].append_array(Transform3D(at.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			per[what][0][2].append_array(a[Mesh.ARRAY_COLOR])
			per[what][0][3].append_array(a[Mesh.ARRAY_TEX_UV])
		b.queue_free()
	if per.is_empty():
		return
	var out := ArrayMesh.new()
	for what: String in per:
		_surface(out, per[what][0], per[what][1], what)
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.visibility_range_end = 95.0
	add_child(mi)
	mi.create_tween().tween_property(mi, "position:y", -0.30 if h["k"] == "brown" else -0.10, 1.4).set_trans(Tween.TRANS_SINE)      # they press into the ground
	wrecks.append({"n": mi, "pts": pts, "k": h["k"]})

# ---------------------------------------------------------------- what falls

func _lean(node: Node3D, axis: Vector3, tall: float, stop: float, hold: float, kick: float, end: Callable, hops := 0) -> void:
	leans.append({"n": node, "axis": axis, "a": 0.0, "w": kick, "L": tall, "stop": stop, "hold": hold, "end": end, "hops": hops, "hit": false})

func _shock(at: Vector3, big: float) -> void:
	host.shake = maxf(host.shake, 0.34 * big * clampf(1.2 - host.cam.global_position.distance_to(at) / 24.0, 0.0, 1.0))

func _seeds(n: Vector3i, mid: Vector3, x: Vector3, y: Vector3, z: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for j in n.y:
		for i in n.x:
			for k in n.z:
				var q := Vector3((i + 0.5 + (0.25 if j % 2 else -0.25) * float(n.x > 1)) / n.x, (j + 0.5) / n.y, (k + 0.5) / n.z) - Vector3.ONE * 0.5
				out.append(mid + x * (q.x + rng.randf_range(-0.2, 0.2) / n.x) + y * (q.y + rng.randf_range(-0.24, 0.24) / n.y) + z * (q.z + rng.randf_range(-0.25, 0.25) / n.z))
	return out

## A column: it goes over whole and comes apart into its drums before it is down.
func column(m: ArrayMesh, at: Vector3, way: Vector3, tall: float) -> void:
	var foot := way * 0.34
	var cells := []
	var box := m.get_aabb()
	_shatter(m, _seeds(Vector3i(1, clampi(int(tall / 0.72), 2, 6), 1), box.get_center(), Vector3.RIGHT * 0.25, Vector3.UP * box.size.y, Vector3.BACK * 0.25), cells)
	_over(m, at, foot, way, tall, deg_to_rad(40.0 if tall > 2.6 else 28.0), cells, 0.9)

## A wall: it leans, its stones part where it was hit, and it comes down as blocks.
func wall(m: ArrayMesh, at: Vector3, side: Vector3, run: Vector3, size: float, tall: float) -> void:
	var box := m.get_aabb()
	var cells := []
	_shatter(m, _seeds(Vector3i(clampi(int(size / 1.15), 3, 5), 3 if tall > 1.7 else 2, 1), Vector3(0, box.get_center().y, 0), run * size, Vector3.UP * box.size.y, side * 0.2), cells)
	_over(m, at, side * 0.3, side, tall, deg_to_rad(20.0), cells, 1.0)

func _over(m: ArrayMesh, at: Vector3, foot: Vector3, way: Vector3, tall: float, part: float, cells: Array, big: float) -> void:
	var hinge := Node3D.new()
	add_child(hinge)
	hinge.position = at + foot
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = -foot
	hinge.add_child(mi)
	var axis := Vector3.UP.cross(way).normalized()
	_lean(hinge, axis, tall, part, rng.randf_range(0.10, 0.20), 0.55, func(l: Dictionary) -> void:
		_rush()
		var w: float = l["w"]
		var base := Transform3D(hinge.basis, hinge.position)
		_loose(cells, base * Transform3D(Basis.IDENTITY, -foot), func(c: Vector3) -> Array:
			var arm := base.basis * (c - foot)
			var turn := axis * w * rng.randf_range(0.8, 1.25)
			return [0.0, turn.cross(arm) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), turn + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.9], "pale")
		hinge.queue_free()
		_late(0.34, func() -> void:
			var hit := at + way * tall * 0.6
			_shock(hit, big)
			host.props.burst(hit, 1.3)
			Sfx.at(hit, "quake")
			Bits3D.dirt(host.world, hit + Vector3(0, 0.15, 0), 9, 1.3)
			ruin.grit(hit, way, tall, int(4 + tall * 2.0))))

## The great gate: the pillar that was hit goes first, the stone above loses its hold and drops, the other follows.
func gate(m: ArrayMesh, at: Vector3, side: Vector3, run: Vector3, size: float, tall: float, from: Vector3) -> void:
	var near := signf((from - at).dot(run) + 0.001)
	var box := m.get_aabb()
	var high := box.size.y
	var seeds := PackedVector3Array()
	var px := size * 0.5
	for s: float in [-1.0, 1.0]:
		for y: float in [0.1, 0.33, 0.56]:
			seeds.append(run * s * px + Vector3.UP * (y * high + rng.randf_range(-0.2, 0.2)) + side * rng.randf_range(-0.08, 0.08))
	for x: float in [-0.9, -0.28, 0.34, 0.92]:
		seeds.append(run * x * px + Vector3.UP * high * 0.88 + side * rng.randf_range(-0.05, 0.05))
	var cells := []
	_shatter(m, seeds, cells)
	_ready_then(m, at, func() -> void: _loose(cells, Transform3D(Basis.IDENTITY, at), func(c: Vector3) -> Array:
		var x := c.dot(run) / px
		var up := c.y / high
		var axis := Vector3.UP.cross(side)
		if up > 0.68:
			return [0.26 + 0.16 * (1.0 - x * near) * 0.5, side * rng.randf_range(0.2, 0.7), axis * rng.randf_range(0.2, 0.8) + side * near * rng.randf_range(0.2, 0.7)]
		var late := 0.10 if x * near > 0.0 else 0.62
		return [late + (1.0 - up) * 0.06, (side * 2.3 + run * near * -0.5) * (0.7 + up), axis * 1.7], "pale"))
	for late: float in [0.75, 1.15]:
		_late(late, func() -> void:
			_shock(at, 1.0)
			Sfx.at(at, "quake")
			Bits3D.dirt(host.world, at + side * 1.2 + Vector3(0, 0.15, 0), 12, 1.6)
			ruin.grit(at, side, tall * 0.6, 12))

## A rock bursts along its own cracks.
func rock(m: ArrayMesh, at: Vector3, away: Vector3, big: float) -> void:
	var box := m.get_aabb()
	box = box.intersection(AABB(Vector3(-9, 0, -9), Vector3(18, 9, 18)))
	var cells := []
	_shatter(m, _seeds(Vector3i(3 if big > 1.1 else 2, 2 if big > 0.9 else 1, 2), box.get_center(), Vector3.RIGHT * box.size.x, Vector3.UP * box.size.y, Vector3.BACK * box.size.z), cells, 0.80)
	var mid := box.get_center()
	_ready_then(m, at, func() -> void: _loose(cells, Transform3D(Basis.IDENTITY, at), func(c: Vector3) -> Array:
		var d := (c - mid)
		d.y = absf(d.y) * 0.5
		d = d.normalized()
		return [0.04, d * rng.randf_range(2.2, 4.0) + away * rng.randf_range(1.0, 2.6) + Vector3.UP * rng.randf_range(0.8, 2.4), Vector3(rng.randf_range(-3, 3), rng.randf_range(-3, 3), rng.randf_range(-3, 3))], "brown"))
	_shock(at, 0.5 + big * 0.2)

## A tree cracks over its stump, goes over, springs back once from its branches and lies with its crown crushed.
func tree(m: ArrayMesh, at: Vector3, way: Vector3, tall: float) -> void:
	const CUT := 0.42
	var wood := []
	var crown := []
	var all := polys(m)
	for p: Array in all:
		(crown if m.surface_get_name(p[0]) in ["leaf", "leaves"] else wood).append(p)
	var fresh := Color("#dcb27a")
	var foot := clip(wood, Vector3(way.x * 0.3, 1, way.z * 0.3).normalized(), CUT, fresh)
	var stem := clip(wood, -Vector3(way.x * 0.3, 1, way.z * 0.3).normalized(), -CUT, fresh)
	var stump := MeshInstance3D.new()
	stump.mesh = solid(foot, m, Vector3.ZERO)
	stump.position = at
	stump.visibility_range_end = 75.0
	add_child(stump)
	var hinge := Node3D.new()
	add_child(hinge)
	var up := Vector3(0, CUT, 0)
	hinge.position = at + up
	var bole := MeshInstance3D.new()
	bole.mesh = solid(stem, m, up)
	hinge.add_child(bole)
	var head := MeshInstance3D.new()
	head.mesh = solid(crown, m, up)
	hinge.add_child(head)
	Sfx.at(at, "tplank")
	_lean(hinge, Vector3.UP.cross(way).normalized(), tall * 0.92, deg_to_rad(91), rng.randf_range(0.14, 0.26), 0.20, func(l: Dictionary) -> void:
		if l["hit"]:
			hinge.queue_free()
			var tr := Transform3D(hinge.basis, hinge.position)
			_lie(bole, tr, way, at, tall, false)
			return
		# the crown is down
		var tr := Transform3D(hinge.basis, hinge.position)
		_lie(head, tr, way, at, tall, true)
		for k in 3:
			host.cover.leaves(at + way * tall * (0.45 + 0.22 * k) + Vector3(0, 0.5, 0), 14 if Bits3D.lite else 30, 1.2)
		var hit := at + way * tall * 0.65
		_shock(hit, 0.7)
		host.props.burst(hit, 1.6)
		Sfx.at(hit, "tbush")
		Sfx.at(hit, "quake")
		Bits3D.dirt(host.world, hit + Vector3(0, 0.1, 0), 10, 1.4)
		ruin.twigs(hit, way, tall), 1)

## What was turned with the tree is laid out flat in the field's own directions: the crown sinks together
## under its weight, the branches that would stand up or go into the ground are broken down.
func _lie(part: MeshInstance3D, tr: Transform3D, way: Vector3, at: Vector3, tall: float, crown: bool) -> void:
	var m: ArrayMesh = part.mesh
	var out := ArrayMesh.new()
	var low := 0.0
	var high := 0.0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = tr * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for i in v.size():
			v[i] -= at
			if not crown:
				if v[i].y > 0.5:
					v[i].y = 0.5 + (v[i].y - 0.5) * 0.18
				elif v[i].y < 0.0:
					v[i].y *= 0.2
			low = minf(low, v[i].y)
			high = maxf(high, v[i].y)
		_surface(out, [v, Transform3D(tr.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array), a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_TEX_UV]], m.surface_get_material(s), m.surface_get_name(s))
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.position = at
	mi.visibility_range_end = 75.0
	add_child(mi)
	part.visible = false
	var pts := PackedVector3Array()
	for k in 4:
		pts.append(at + way * tall * (0.2 + 0.25 * k))
	wrecks.append({"n": mi, "pts": pts, "k": "plank"})
	if crown:
		var flat := 0.62 / maxf(0.3, high - low)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "scale:y", flat, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "position:y", -low * flat - 0.06, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## One end of the bridge hangs from its bank, strikes the bed and rocks.
func span(end: Node3D, axis: Vector3, to: float, hold: float) -> void:
	_lean(end, axis, 7.0, to, hold, 0.05, func(l: Dictionary) -> void:
		if not l["hit"]:
			_shock(end.position, 0.8), 3)

var _waits: Array[Array] = []
func _late(sec: float, what: Callable) -> void:
	_waits.append([sec, what])

# ---------------------------------------------------------------- time

func tick(dt: float) -> void:
	var until := Time.get_ticks_usec() + 5000      # cutting takes what a frame can spare
	while not jobs.is_empty():
		_one()
		if Time.get_ticks_usec() > until:
			break
	for w in _waits.duplicate():
		w[0] -= dt
		if w[0] <= 0.0:
			_waits.erase(w)
			(w[1] as Callable).call()
	for l in leans.duplicate():
		var n: Node3D = l["n"]
		if l["hold"] > 0.0:          # it has been hit and does not know yet that it falls
			l["hold"] -= dt
			n.basis = Basis(l["axis"], sin(l["hold"] * 70.0) * 0.010)
			continue
		var left := dt
		while left > 0.0:
			var h := minf(left, 0.016)
			left -= h
			l["w"] += 1.5 * G * sin(float(l["a"]) + 0.07) / float(l["L"]) * h
			l["a"] += float(l["w"]) * h
			if l["a"] >= l["stop"]:
				break
		if l["a"] >= l["stop"]:
			l["a"] = l["stop"]
			n.basis = Basis(l["axis"], l["a"])
			if l["hops"] > 0 and absf(l["w"]) > 0.12:
				(l["end"] as Callable).call(l)
				l["hit"] = true
				l["hops"] -= 1
				l["w"] *= -0.20
			else:
				leans.erase(l)
				(l["end"] as Callable).call(l)
			continue
		n.basis = Basis(l["axis"], l["a"])
	for h in heaps.duplicate():
		h["t"] += dt
		var awake := false
		for p: Array in h["parts"]:
			var b: RigidBody3D = p[0]
			if b.freeze:
				awake = true
				if h["t"] >= p[2]:
					b.freeze = false
					b.linear_velocity = p[3]
					b.angular_velocity = p[4]
			elif not b.sleeping and (b.linear_velocity.length_squared() > 0.02 or b.angular_velocity.length_squared() > 0.03):
				awake = true
		h["rest"] = 0.0 if awake else float(h.get("rest", 0.0)) + dt
		if h["rest"] > 0.35 or h["t"] > 6.0:
			heaps.erase(h)
			_still(h)
	look -= dt
	if look <= 0.0 and not wrecks.is_empty():
		look = 0.15
		_crush()

## The cart does not drive through stones: what lies in its way is ground to small rubble and pushed aside.
func _crush() -> void:
	var c := host.horse.global_transform
	for w in wrecks.duplicate():
		for p: Vector3 in w["pts"]:
			var q := c.affine_inverse() * p
			if absf(q.x) < 2.1 and q.z < TrojanCart.FRONT + 1.4 and q.z > TrojanCart.REAR - 1.0:
				wrecks.erase(w)
				said["crushed"] += 1
				(w["n"] as Node3D).queue_free()
				for r: Vector3 in w["pts"]:
					var side := signf((c.affine_inverse() * r).x + 0.001) * c.basis.x.normalized()
					for k in 4:
						ruin.rubble(w["k"], r + Vector3(0, 0.25, 0), side * rng.randf_range(1.2, 3.2))
				Sfx.at(p, "quake")
				break
