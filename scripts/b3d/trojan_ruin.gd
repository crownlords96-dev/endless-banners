class_name TrojanRuin
extends Node3D
## The field is broken by the great blows and stays broken (Yahya, Jan 2 2027: "everything breaks under the
## skill blows, and the bridge does not come back"; "battle scars stay"). Walls, columns, the arch, rocks,
## trees and the two bridges fall where an ultimate lands. What they leave lies there until the match ends,
## and so do the hollows in the ground, the broken paving and the arrows that hit nobody.
## Since the same evening also the archers' towers (two blows each), the racks, the flags, the fire bowls and the
## bushes (trojan_timber.gd). The castles, the circles and the springs stand: the rules of the mode rest on them.
##
## The field stays as few draws as before: every corner of a thing carries the thing's number (the alpha of
## its colour, TrojanLayout.THINGS). When it breaks, its corners in the big mesh are drawn together into one
## point and a mesh of its own is cut out of the same corners, which can fall.

const NEAR := 70.0            # beyond this from the camera it breaks unseen: no flight, only what is left
const LUMPS := {"pale": 420, "brown": 200, "plank": 90, "shard": 60}
const HOLES := 44
const ARROWS := 150
const G := 14.0

var host: Trojan3D
var gone: PackedByteArray = []
var parts := {}               # number -> [[mesh, surface, its corners in the index list]]
var todo := []                # surfaces not read yet
var falls: TrojanFall          # how the great things come down
var timber: TrojanTimber       # and those of wood
var fly: Array[Dictionary] = []
var heap := {}                # look -> {mm, at}
var lying := {}               # square of the field -> the small pieces that lie in it, [look, number, size, place]
var lies := {}                # [look, number] -> its square
var holes: Array[Vector2] = []
var said := {"broke": 0, "scar": 0, "arrow": 0, "bridge": 0}
var rng := RandomNumberGenerator.new()
static var _mesh := {}

func setup(h: Trojan3D) -> void:
	host = h
	rng.randomize()
	h.world.add_child(self)
	falls = TrojanFall.new()
	falls.setup(h, self)
	timber = TrojanTimber.new()
	timber.setup(h, self, falls)
	gone.resize(TrojanLayout.THINGS.size())
	for m: MeshInstance3D in h.world.find_child("field", false, false).find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("f_") or String(m.name).begins_with("gateway_") or String(m.name).begins_with("tower_") or String(m.name).begins_with("front_"):
			for s in m.mesh.get_surface_count():
				todo.append([m.mesh, s])
	for k: String in LUMPS:
		_pile(k, LUMPS[k], mesh(k))
	_pile("hole", HOLES, mesh("hole"))

func _pile(k: String, n: int, of: Mesh) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = of
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-110, -2, -60), Vector3(220, 14, 120))
	if k in ["hole", "arrow"]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	heap[k] = {"mm": mm, "at": 0, "n": n}

## One more of them; when the pile is full the oldest goes.
func _add(k: String, at: Transform3D) -> int:
	var h: Dictionary = heap[k]
	var i: int = h["at"] % int(h["n"])
	h["at"] = int(h["at"]) + 1
	_lift(k, i)
	var mm: MultiMesh = h["mm"]
	mm.visible_instance_count = mini(int(h["n"]), int(h["at"]))
	mm.set_instance_transform(i, at)
	return i

# ---------------------------------------------------------------- shapes

static func mesh(k: String) -> Mesh:
	if _mesh.has(k):
		return _mesh[k]
	var out: Mesh
	match k:
		"pale", "brown":
			out = _lump(5 if k == "pale" else 8, (3.5 if k == "pale" else 1.5) / 8.0)
			out.surface_set_material(0, stones())
		"plank":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			TrojanProps._box(st, Vector3.ZERO, Vector3(0.26, 0.09, 1.0), Color("#7a5234"))
			out = st.commit()
			out.surface_set_material(0, TrojanMap.paint("wood", false))
		"shard":
			out = TrojanProps.mesh("shard")
		"hole":
			out = _hole()
	_mesh[k] = out
	return out

## The stone of the field on things that moved: the picture goes with them.
static func stones() -> ShaderMaterial:
	if not _mesh.has("stones"):
		var m: ShaderMaterial = TrojanMap.paint("stones", true).duplicate()
		var s := Shader.new()
		s.code = m.shader.code.replace("w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;", "w = VERTEX * length(MODEL_MATRIX[1].xyz) + NODE_POSITION_WORLD + vec3(float(INSTANCE_ID) * 1.37);").replace("n = MODEL_NORMAL_MATRIX * NORMAL;", "n = NORMAL;")
		m.shader = s
		_mesh["stones"] = m
	return _mesh["stones"]

## A cut stone with broken corners, about one metre.
static func _lump(fate: int, u: float) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = fate
	var pts := PackedVector3Array()
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				var c := Vector3(x, y, z) * 0.5
				for ax in 3:           # every corner is cut: three points instead of one
					var q := c
					q[ax] -= signf(c[ax]) * g.randf_range(0.06, 0.34)
					pts.append(q * Vector3(1.0, 0.72, 0.84))
	var f := _hull(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Array in f:
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		var light := clampf(0.66 + 0.16 * n.y + g.randf_range(-0.06, 0.06), 0.4, 0.9)
		for v: Vector3 in t:
			st.set_color(Color(light, light, light))
			st.set_uv(Vector2(u, 0.5))
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

## The faces of the smallest body round these few points (each triple that has all others on one side).
static func _hull(p: PackedVector3Array) -> Array:
	var out := []
	for i in p.size():
		for j in range(i + 1, p.size()):
			for k in range(j + 1, p.size()):
				var n := (p[j] - p[i]).cross(p[k] - p[i])
				if n.length() < 1e-5:
					continue
				n = n.normalized()
				var up := 0
				var down := 0
				for q in p:
					var d := (q - p[i]).dot(n)
					up += int(d > 1e-4)
					down += int(d < -1e-4)
				if up == 0:            # clockwise from outside
					out.append([p[i], p[k], p[j]])
				elif down == 0:
					out.append([p[i], p[j], p[k]])
	return out

## A hollow beaten into the ground: dark inside, a torn rim of earth, cracks running out. Real shape, no picture.
static func _hole() -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 44
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	var deep := Color("#160e08")
	var earth := Color("#5c4126")
	var pale := Color("#8f6c42")
	var rings := [[], [], [], []]
	for i in n:
		var a := i * TAU / n
		var d := Vector3(cos(a), 0, sin(a))
		var far := g.randf_range(0.86, 1.14)
		rings[0].append(d * 0.3 + Vector3(0, 0.005, 0))
		rings[1].append(d * 0.6 * g.randf_range(0.9, 1.1) + Vector3(0, 0.012, 0))
		rings[2].append(d * 0.76 * g.randf_range(0.94, 1.08) + Vector3(0, g.randf_range(0.04, 0.17), 0))
		rings[3].append(d * far * 1.12 + Vector3(0, -0.12, 0))
	var cols := [deep, deep.lerp(earth, 0.25), earth.lerp(pale, 0.3), earth]
	for i in n:
		var j := (i + 1) % n
		_tri(st, Vector3(0, 0.0, 0), rings[0][i], rings[0][j], deep, deep, deep)
		for r in 3:
			_tri(st, rings[r][i], rings[r + 1][i], rings[r + 1][j], cols[r], cols[r + 1], cols[r + 1])
			_tri(st, rings[r][i], rings[r + 1][j], rings[r][j], cols[r], cols[r + 1], cols[r])
	for i in 7:                    # cracks: long thin wedges
		var a := (i + g.randf_range(-0.3, 0.3)) * TAU / 7.0
		var at := Vector3(cos(a), 0, sin(a)) * 0.9
		var wide := 0.05
		for k in 3:
			var b := a + g.randf_range(-0.5, 0.5)
			var to := at + Vector3(cos(b), 0, sin(b)) * g.randf_range(0.18, 0.34)
			var side := Vector3(-sin(b), 0, cos(b))
			var w2 := wide * 0.55 if k < 2 else 0.0
			var y := Vector3(0, -0.02, 0)
			_tri(st, at - side * wide + y, to - side * w2 + y, to + side * w2 + y, deep, deep, deep)
			_tri(st, at - side * wide + y, to + side * w2 + y, at + side * wide + y, deep, deep, deep)
			at = to
			wide = w2
	st.index()
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, TrojanProps._clay())
	return out

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b - a).cross(c - a).y > 0.0:      # seen from above
		var q := b
		b = c
		c = q
		var w := cb
		cb = cc
		cc = w
	for v: Array in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(v[1])
		st.set_uv(Vector2(v[0].x, v[0].z))
		st.add_vertex(v[0])

# ---------------------------------------------------------------- taking a thing out of the field

func _read() -> void:
	var e: Array = todo.pop_back()
	var m: ArrayMesh = e[0]
	var a := m.surface_get_arrays(e[1])
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per := {}
	for i in range(0, ix.size(), 3):
		var k := int(col[ix[i]].a * 255.0 + 0.5)
		if k < 255:
			if not per.has(k):
				per[k] = []
			per[k].append(i)
	for k: int in per:
		if not parts.has(k):
			parts[k] = []
		parts[k].append([m, e[1], PackedInt32Array(per[k])])

## Cuts the thing out. `half`: -1 or 1 takes only the faces on that side of its middle along `way` (the bridge).
func _cut(i: int, pivot: Vector3, half := 0, way := Vector3.RIGHT) -> MeshInstance3D:
	var out := ArrayMesh.new()
	for e: Array in parts.get(i, []):
		var m: ArrayMesh = e[0]
		var a := m.surface_get_arrays(e[1])
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nc := PackedColorArray()
		var nu := PackedVector2Array()
		for t: int in e[2]:
			if half != 0:
				var mid := (v[ix[t]] + v[ix[t + 1]] + v[ix[t + 2]]) / 3.0 - pivot
				if signf(mid.dot(way) + 0.001) != float(half):
					continue
			for q in 3:
				var k := ix[t + q]
				nv.append(v[k] - pivot)
				nn.append(n[k])
				nc.append(Color(c[k], 1.0))
				nu.append(uv[k])
		if nv.is_empty():
			continue
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = nv
		b[Mesh.ARRAY_NORMAL] = nn
		b[Mesh.ARRAY_COLOR] = nc
		b[Mesh.ARRAY_TEX_UV] = nu
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		var what: String = m.surface_get_material(e[1]).resource_name
		out.surface_set_name(out.get_surface_count() - 1, what)
		out.surface_set_material(out.get_surface_count() - 1, stones() if what == "stones" else TrojanMap.paint(what, false))
	var mi := MeshInstance3D.new()
	mi.mesh = out
	return mi

func _hide(i: int) -> void:
	for e: Array in parts.get(i, []):
		var m: ArrayMesh = e[0]
		var ix: PackedInt32Array = m.surface_get_arrays(e[1])[Mesh.ARRAY_INDEX]
		var mine := PackedInt32Array()
		for t: int in e[2]:
			mine.append_array([ix[t], ix[t + 1], ix[t + 2]])
		mine.sort()
		var size := 8 if m.surface_get_format(e[1]) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES else 12
		m.shadow_mesh = null           # the light's copy knows nothing of it; from now on it takes the mesh itself
		var from := -1
		var last := -2
		for k in mine:
			if k > last + 1:
				if from >= 0:
					m.surface_update_vertex_region(e[1], from * size, _none((last - from + 1) * size))
				from = k
			last = k
		if from >= 0:
			m.surface_update_vertex_region(e[1], from * size, _none((last - from + 1) * size))

func _none(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	return b

# ---------------------------------------------------------------- the blows

## Something great lands at `at`: what stands within r falls away from `from`.
func burst(at: Vector3, r: float, from := Vector3.INF) -> void:
	host.props.burst(at, r + 1.5)
	scar(at, r)
	for i in TrojanLayout.THINGS.size():
		if gone[i] == 0 and _reach(i, Vector2(at.x, at.z)) < r:
			fell(i, struck(TrojanLayout.THINGS[i][1], at, from))
	timber.sweep(func(p: Vector2) -> float: return p.distance_to(Vector2(at.x, at.z)) - r, func(p: Vector2) -> Vector3: return struck(p, at, from))

## Where the blow comes from for a thing that stands at p: it must always fall away from it (Yahya, Jan 2 2027).
## A blow near him who strikes pushes away from him; one that comes down far from him pushes away from its own middle.
func struck(p: Vector2, at: Vector3, from: Vector3) -> Vector3:
	var c := Vector3(p.x, 0, p.y)
	at.y = 0
	var who := from
	if who == Vector3.INF:
		who = at
	who.y = 0
	var away := c - who
	if who.distance_to(at) > 5.0 and at.distance_to(c) > 0.8:
		away = c - at
	elif away.length() < 0.5:      # right under it: away from the man who sees it
		away = c - Vector3(host.cam.global_position.x, 0, host.cam.global_position.z)
	return c - away.normalized() * 3.0

## And along a line (the wall of shields that runs out).
func line(at: Vector3, dir: Vector3, far: float, wide: float) -> void:
	host.props.burst(at + dir * far * 0.5, far * 0.5)
	for i in TrojanLayout.THINGS.size():
		if gone[i] != 0:
			continue
		var c: Vector2 = TrojanLayout.THINGS[i][1]
		var q := Geometry2D.get_closest_point_to_segment(c, Vector2(at.x, at.z), Vector2(at.x + dir.x * far, at.z + dir.z * far))
		if _reach(i, q) < wide:
			fell(i, Vector3(c.x, 0, c.y) - ((Vector3(c.x - at.x, 0, c.y - at.z)).normalized() * 0.5 + dir).normalized() * 3.0)
	timber.sweep(func(p: Vector2) -> float: return Geometry2D.get_closest_point_to_segment(p, Vector2(at.x, at.z), Vector2(at.x + dir.x * far, at.z + dir.z * far)).distance_to(p) - wide, func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y) - ((Vector3(p.x - at.x, 0, p.y - at.z)).normalized() * 0.5 + dir).normalized() * 3.0)

## How far p is from the thing's edge.
func _reach(i: int, p: Vector2) -> float:
	var t: Array = TrojanLayout.THINGS[i]
	var c: Vector2 = t[1]
	var size: float = t[3]
	match String(t[0]):
		"wall", "gateway", "bridge":
			var d := Vector2(cos(t[2]), -sin(t[2])) * size * 0.5
			return Geometry2D.get_closest_point_to_segment(p, c - d, c + d).distance_to(p) - (3.6 if t[0] == "bridge" else 0.5)
		"flag":                  # it stands on a roof: the walls carry the blow up to it
			return p.distance_to(c) - 7.0
	return p.distance_to(c) - (size if t[0] in ["rock", "tower", "rack"] else 0.5)

func fell(i: int, from: Vector3) -> void:
	if gone[i] != 0:
		return
	gone[i] = 1
	while not todo.is_empty() and not parts.has(i):
		_read()
	while not todo.is_empty() and String(TrojanLayout.THINGS[i][0]) not in ["column", "wall", "rock"]:
		_read()                  # it may lie in two squares of the field
	said["broke"] += 1
	var t: Array = TrojanLayout.THINGS[i]
	var p: Vector2 = t[1]
	var at := Vector3(p.x, 0, p.y)
	var away := at - from
	away.y = 0
	away = away.normalized() if away.length() > 0.2 else Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	var near := host.cam.global_position.distance_to(at) < NEAR
	if t[0] == "tower" and not timber.tower(i, at, away, near):
		gone[i] = 0                # it still stands
		said["broke"] -= 1
		return
	for b: int in t[5]:            # nobody is stopped by it any more
		var q: Vector3 = TrojanLayout.BLOCKS[b]
		TrojanMap.blocks.erase([Vector2(q.x, q.y), q.z])
		host.props.free_block(b)
	match String(t[0]):
		"bridge":
			_bridge(i, t, at, near, away)
		"olive", "cypress":
			if near:
				timber.tree(_cut(i, at).mesh, at, away, t[4])
			else:
				_tree_down(t, at, away)
		"column":
			if near:
				falls.column(_cut(i, at).mesh, at, away, t[4])
			else:
				_along(at, away, t[4])
		"wall", "gateway":
			var side := Vector3(sin(t[2]), 0, cos(t[2]))
			side *= signf(side.dot(away) + 0.001)
			var run := Vector3(cos(t[2]), 0, -sin(t[2]))
			if not near:
				_heap_wall(t, at, side)
			elif t[0] == "wall":
				falls.wall(_cut(i, at).mesh, at, side, run, t[3], t[4], away)
			else:
				falls.gate(_cut(i, at).mesh, at, side, run, t[3], t[4], from)
		"rack":
			if near:
				timber.rack(_cut(i, at).mesh, at, away)
			else:
				for r: Dictionary in (host.map["racks"] as Array).duplicate():
					if (r["at"] as Vector2).distance_to(p) < 0.8:
						timber._no_rack(r)
				for k in 6:
					_throw("plank", at + Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)), away, rng.randf_range(0.6, 1.2), false)
		"flag":
			var n := host.life.flag_at(at)
			if n >= 0:
				var foot := at + Vector3(0, float(t[3]), 0)
				timber.flag(_cut(i, foot), foot, away, t[4], int(t[2]), host.life.cloth, n, 2.5)
		"rock":
			var big: float = t[3]
			if near:
				falls.rock(_cut(i, at).mesh, at, away, big)
			for k in int(4 + big * 4) if near else int(7 + big * 7):
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.9), rng.randf_range(-1, 1)) * big * 0.8
				_throw("brown", at + d, (Vector3(d.x, 0, d.z) * 0.5 + away * 1.6) * rng.randf_range(0.6, 2.0), _size(big * (0.28 if near else 0.5)), near)
	if near:
		if t[0] in ["column", "wall", "gateway", "rock"]:
			Sfx.at(at, "tstonecrack")
		if t[0] != "flag":
			Bits3D.dirt(host.world, at + Vector3(0, 0.2, 0), 12, 1.2)
	if t[0] != "bridge":
		_hide(i)

## Few large ones, many small.
func _size(most: float) -> float:
	return lerpf(0.14, minf(most, 0.72), pow(rng.randf(), 2.2))

## Far from every eye: only what is left.
func _tree_down(t: Array, at: Vector3, away: Vector3) -> void:
	var tall: float = t[4]
	_log(at + Vector3(0, 0.12, 0), away, tall * 0.62, 0.17 if t[0] == "olive" else 0.13)
	for k in 3:
		_throw("plank", at + away * tall * rng.randf_range(0.3, 0.8) + Vector3(0, 0.4, 0), away.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * 2.0, rng.randf_range(0.5, 0.9), false)

## Small stones and dust where something great struck the ground.
func grit(at: Vector3, way: Vector3, wide: float, n: int) -> void:
	var run := Vector3(way.z, 0, -way.x)
	for k in n:
		_throw("pale", at + run * rng.randf_range(-0.4, 0.4) * wide + way * rng.randf_range(-0.5, 0.8) + Vector3(0, 0.15, 0), way * rng.randf_range(0.4, 3.0) + run * rng.randf_range(-1.8, 1.8), _size(0.34), true)

func twigs(at: Vector3, way: Vector3, tall: float) -> void:
	for k in 4:
		_throw("plank", at + way * tall * rng.randf_range(-0.2, 0.25) + Vector3(0, 0.4, 0), way.rotated(Vector3.UP, rng.randf_range(-1.6, 1.6)) * rng.randf_range(1.4, 3.0), rng.randf_range(0.35, 0.8), true)

func rubble(k: String, at: Vector3, v: Vector3) -> void:
	_throw(k, at, v, rng.randf_range(0.5, 0.9) if k == "plank" else _size(0.34), true)

## The bare trunk that stays lying.
func _log(at: Vector3, way: Vector3, long: float, r: float) -> void:
	var mi := MeshInstance3D.new()
	var w := Color("#7f5c3e")
	var bent := []
	for k in 6:
		bent.append([long * k / 5.0, r * lerpf(1.25, 0.4, k / 5.0) * rng.randf_range(0.9, 1.1), w.lightened(rng.randf_range(0.0, 0.12))])
	bent.push_front([-0.02, 0.0, Color("#c99b64")])
	bent.append([long + 0.02, 0.0, w])
	mi.mesh = TrojanProps._turned(bent, 7)
	mi.mesh.surface_set_material(0, TrojanMap.paint("wood", false))
	mi.basis = Basis(Quaternion(Vector3.UP, (way + Vector3(0, 0.03, 0)).normalized()))
	mi.position = at
	mi.visibility_range_end = 75.0
	add_child(mi)

## A column breaks into its drums where it lies.
func _along(at: Vector3, way: Vector3, tall: float) -> void:
	for k in int(tall * 4.0) + 4:
		var d := way * rng.randf_range(0.2, tall) + Vector3(way.z, 0, -way.x) * rng.randf_range(-0.5, 0.5)
		_throw("pale", at + d + Vector3(0, rng.randf_range(0.2, 0.8), 0), way * rng.randf_range(0.2, 1.8) + Vector3(way.z, 0, -way.x) * rng.randf_range(-1.6, 1.6), _size(0.66), false)

func _heap_wall(t: Array, at: Vector3, side: Vector3) -> void:
	var run := Vector3(cos(t[2]), 0, -sin(t[2]))
	var size: float = t[3]
	for k in int(size * 4.5) + (26 if t[0] == "gateway" else 0):
		var d := run * rng.randf_range(-0.5, 0.5) * size + side * rng.randf_range(-0.3, float(t[4]) * 0.8)
		_throw("pale", at + d + Vector3(0, rng.randf_range(0.2, 0.9), 0), side * rng.randf_range(0.0, 2.2) + run * rng.randf_range(-1.0, 1.0), _size(0.7), false)

## It goes down into the water, and it is not built again.
func _bridge(i: int, t: Array, at: Vector3, near: bool, away: Vector3) -> void:
	var run := Vector3(cos(t[2]), 0, -sin(t[2]))
	TrojanMap.fallen[int(at.x > 0.0)] = true
	said["bridge"] += 1
	timber.bridge(_cut(i, at).mesh, at, run, away)      # far off too: what is left of it is seen all match long
	_hide(i)
	for k in 8:
		_throw("plank", at + run * rng.randf_range(-2.0, 2.0) + Vector3(run.z, 0, -run.x) * rng.randf_range(-3.2, 3.2) + Vector3(0, 0.4, 0), Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), rng.randf_range(0.6, 1.2), near)
	host.tell("The %s bridge has fallen" % ("east" if at.x > 0.0 else "west"), -1)

# ---------------------------------------------------------------- what stays

func _floor(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return TrojanMap.WADE - 0.1 if TrojanMap.in_river(q) else TrojanMap.height(q)

## A piece flies from `at` and stays where it lands.
func _throw(k: String, at: Vector3, v: Vector3, size: float, near: bool) -> void:
	var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * size)
	if k == "plank":
		b = Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * size)
	if not near:
		at += v * 0.5
		at.y = _floor(at) + size * 0.16
		_add(k, Transform3D(b, at))
		return
	v.y = rng.randf_range(1.8, 4.6)
	_fly(k, _add(k, Transform3D(b, at)), b, at, v, size)

func _fly(k: String, i: int, b: Basis, at: Vector3, v: Vector3, size: float) -> void:
	fly.append({"k": k, "i": i, "b": b, "at": at, "v": v, "size": size, "spin": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), "w": rng.randf_range(3.0, 11.0), "down": false, "wet": 0.0, "hop": 3})

static func _square(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / 0.8), floori(p.z / 0.8))

## It lies, and the next one that comes here lies on it.
func _rest(k: String, i: int, size: float, at: Vector3, b: Basis) -> void:
	var s := _square(at)
	if not lying.has(s):
		lying[s] = []
	lying[s].append([k, i, size, Transform3D(b, at)])
	lies[[k, i]] = s

func _lift(k: String, i: int) -> void:
	var s: Variant = lies.get([k, i])
	if s != null:
		lies.erase([k, i])
		lying[s] = (lying[s] as Array).filter(func(e: Array) -> bool: return e[0] != k or e[1] != i)

func _high(at: Vector3, size: float) -> float:
	var n := 0.0
	for e: Array in lying.get(_square(at), []):
		n += float(e[2])
	return minf(n * 0.10, 0.32) * clampf(1.2 - size, 0.3, 1.0)

## Feet and wheels push the small ones on.
func _shove() -> void:
	if lying.is_empty():
		return
	var n := 0
	for u in host.units:
		if not host.alive(u) or float(u["y"]) > 0.6 or host.riding(u):
			continue
		var q: Vector2 = host.flat(u)
		var was: Vector2 = u.get("shoved", q)
		u["shoved"] = q
		var go := q - was
		if go.length() < 0.16 or go.length() > 1.5:      # ten looks a second: slower than 1.6 m/s he steps over them
			continue
		var p := Vector3(q.x, 0, q.y) + Vector3(go.x, 0, go.y).normalized() * 0.25
		n += _push(p, 0.42, Vector3(go.x, 0, go.y) * 5.5, 0.34, 3)
		if n > 10:
			return
	var c := host.horse.global_transform
	var at: Vector2 = Vector2(c.origin.x, c.origin.z)
	if at.distance_to(_cart) > 0.05:
		_cart = at
		for z in range(floori(TrojanCart.REAR), ceili(TrojanCart.FRONT) + 2):
			for x: float in [-1.5, -0.7, 0.0, 0.7, 1.5]:
				_push(c * Vector3(x, 0, z), 0.5, c.basis.x.normalized() * (signf(x) if x != 0.0 else 1.0) * 2.2 + c.basis.z.normalized() * 0.6, 9.0, 6)
var _cart := Vector2.INF
var _look := 0.0

func _push(p: Vector3, r: float, v: Vector3, most: float, n: int) -> int:
	var done := 0
	for e: Array in (lying.get(_square(p), []) as Array).duplicate():
		if float(e[2]) > most or done >= n or e[0] == "shard":
			continue
		var at: Transform3D = e[3]
		if Vector2(at.origin.x - p.x, at.origin.z - p.z).length() > r:
			continue
		_lift(e[0], e[1])
		done += 1
		said["kicked"] = int(said.get("kicked", 0)) + 1
		var d := at.origin - p
		_fly(e[0], e[1], at.basis, at.origin, v * rng.randf_range(0.5, 1.0) + Vector3(d.x, 0, d.z) * 1.5 + Vector3.UP * rng.randf_range(0.5, 1.6), e[2])
	return done

## Which way the stream runs at p.
static func _flow(p: Vector3) -> Vector3:
	var line := TrojanLayout.RIVER
	var q := Vector2(absf(p.x), p.z)
	var best := INF
	var d := Vector2.ZERO
	for i in line.size() - 1:
		var far := Geometry2D.get_closest_point_to_segment(q, line[i], line[i + 1]).distance_to(q)
		if far < best:
			best = far
			d = (line[i + 1] - line[i]).normalized()
	return Vector3(d.x * signf(p.x), 0, d.y)

## The ground where something great came down: a hollow, and on paving the slabs round it stand up.
func scar(at: Vector3, r: float) -> void:
	var p := Vector2(at.x, at.z)
	if TrojanMap.height(p) > 0.05 or TrojanMap.in_river(p) or TrojanMap.on_bridge(p) or TrojanMap.in_castle(p) >= 0:
		return
	if holes.any(func(q: Vector2) -> bool: return q.distance_to(p) < 1.6) or TrojanMap.RUNES.any(func(q: Vector2) -> bool: return q.distance_to(p) < 4.6):
		return
	holes.append(p)
	said["scar"] += 1
	var big := clampf(r * 0.42, 0.9, 1.7) * rng.randf_range(0.9, 1.1)
	_add("hole", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(big, 1.0, big)), Vector3(p.x, 0.055 + 0.002 * (holes.size() % 9), p.y)))
	var near := host.cam.global_position.distance_to(at) < NEAR
	var paved := p.length() < 13.0
	for k in 9 if paved else 6:
		var a := (k + rng.randf_range(-0.3, 0.3)) * TAU / (9 if paved else 6)
		var d := Vector3(cos(a), 0, sin(a))
		if paved:             # a slab, its inner edge in the air
			var b := Basis(d.cross(Vector3.UP), rng.randf_range(0.25, 0.6)) * Basis(Vector3.UP, -a + rng.randf_range(-0.3, 0.3))
			_add("pale", Transform3D(b.scaled_local(Vector3(rng.randf_range(0.6, 0.9), 0.24, rng.randf_range(0.6, 0.95))), Vector3(p.x, 0.1, p.y) + d * big * rng.randf_range(0.92, 1.1)))
		_throw("pale" if paved else "brown", Vector3(p.x, 0.2, p.y) + d * big * 0.6, d * rng.randf_range(0.8, 3.0), rng.randf_range(0.12, 0.3), near)

## An arrow that hit nobody stays where it struck.
func arrow(n: Node3D) -> void:
	var at := n.global_position
	if TrojanMap.in_river(Vector2(at.x, at.z)):
		return
	var ms := n.find_children("*", "MeshInstance3D", true, false)
	if ms.is_empty():
		return
	var m: MeshInstance3D = ms[0]
	if not heap.has("arrow"):
		_pile("arrow", ARROWS, m.mesh)
	elif (heap["arrow"]["mm"] as MultiMesh).mesh != m.mesh:
		return
	said["arrow"] += 1
	_add("arrow", m.global_transform)

## What the loose things leave (trojan_props.gd): boards and potsherds.
func keep(k: String, at: Transform3D) -> void:
	_add("plank" if k == "splinter" else "shard", at.scaled_local(Vector3(0.4, 0.4, 0.42)) if k == "splinter" else at)

func tick(dt: float) -> void:
	if not todo.is_empty():
		_read()
	falls.tick(dt)
	timber.tick(dt)
	_look -= dt
	if _look <= 0.0:
		_look = 0.1
		_shove()
	var left: Array[Dictionary] = []
	for p in fly:
		var v: Vector3 = p["v"]
		var b: Basis = p["b"]
		var size: float = p["size"]
		var k: String = p["k"]
		var at: Vector3 = p["at"]
		var rest := false
		if float(p["wet"]) > 0.0:            # wood swims, turns slowly and goes with the stream until it catches somewhere
			p["wet"] = float(p["wet"]) - dt
			var run := _flow(at) * 1.05
			v = v.lerp(run, minf(1.0, dt * 1.6))
			var on := at + v * dt
			if TrojanMap.in_river(Vector2(on.x, on.z)) and p["wet"] > 0.0:
				at = on
			else:
				rest = true
			at.y = TrojanWater.FACE + 0.03 + sin(float(p["wet"]) * 2.6 + float(p["i"])) * 0.03
			b = Basis(Vector3.UP, sin(float(p["i"])) * 0.5 * dt) * b
		else:
			at += v * dt
			if not p["down"]:
				v.y -= G * dt
			var flat := size * (0.16 if k != "shard" else 0.02)
			var low := _floor(at) + flat
			if k != "plank":
				if p["down"]:                # it rolls: it turns as far as it goes
					var go := Vector3(v.x, 0, v.z)
					if go.length() > 0.05:
						b = Basis(Vector3.UP.cross(go).normalized(), go.length() * dt / maxf(0.09, size * 0.42)) * b
				else:
					b = Basis(p["spin"], float(p["w"]) * dt) * b
			if at.y <= low and v.y <= 0.0:
				at.y = low
				if k == "plank" and low < -0.15:
					p["wet"] = rng.randf_range(7.0, 16.0)
					at.y = TrojanWater.FACE + 0.03
					v.y = 0.0
				elif v.y < -1.5 and low > -0.15 and int(p["hop"]) > 0:          # every hop keeps a quarter of the fall, and the ground takes speed
					p["hop"] = int(p["hop"]) - 1
					v = Vector3(v.x * 0.62, -v.y * (0.27 if k != "plank" else 0.16), v.z * 0.62)
					p["spin"] = Vector3.UP.cross(Vector3(v.x, 0, v.z) + Vector3(0.01, 0, 0)).normalized()
					p["w"] = Vector2(v.x, v.z).length() / maxf(0.09, size * 0.42)
				else:
					p["down"] = true
					v.y = 0.0
			if p["down"]:
				v = v.move_toward(Vector3.ZERO, dt * (3.4 if k != "plank" else 7.0))
				at.y = move_toward(at.y, low + _high(at, size), dt * 1.5) if at.y > low - 0.01 else low
				rest = v.length() < 0.06
		p["v"] = v
		p["at"] = at
		p["b"] = b
		(heap[k]["mm"] as MultiMesh).set_instance_transform(p["i"], Transform3D(b, at))
		if rest:
			_rest(k, p["i"], size, at, b)
		else:
			left.append(p)
	fly = left
