class_name TrojanProps
extends Node3D
## Loose things on the field with real weight (Yahya, Jan 2 2027): barrels, crates and clay jars beside the
## roads. Runners kick them over, the cart shoves them aside, arrows knock them, blades and ultimates
## break them. They block nobody and change no rule. What is broken stays broken.

const LAYER := 1 << 10         # the ground and what stands on it, for these things only
const LOOSE := 1 << 11
const SEEN := 46.0
const BACK := INF              # what is broken stays broken until the match ends (Yahya, Jan 2 2027)
const BITS := 26               # pieces and clods in the air at most
const KINDS := {
	"barrel": {"r": 0.40, "h": 1.02, "kg": 14.0, "life": 2, "snd": "tbarrel", "end": "tplank"},
	"crate": {"r": 0.46, "h": 0.80, "kg": 16.0, "life": 2, "snd": "tbarrel", "end": "tplank"},
	"jar": {"r": 0.30, "h": 0.92, "kg": 7.0, "life": 1, "snd": "tpot", "end": "tpot"}}

var host: Trojan3D
var all: Array[Dictionary] = []     # {body, kind, life, home, turn, gone, quiet}
var bits: Array[Dictionary] = []    # {body, mesh, left, size}
var bit_ix := 0
var cart: AnimatableBody3D
var stands: Array[CollisionShape3D] = []   # of TrojanMap.blocks, in their order
var rng := RandomNumberGenerator.new()
var said := {"kicked": 0, "broken": 0, "shot": 0}
static var _mesh := {}

func setup(h: Trojan3D) -> void:
	host = h
	rng.seed = 1204
	h.world.add_child(self)
	_ground()
	_cart()
	_stand()
	for i in BITS:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = LAYER
		b.mass = 0.4
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.07
		cs.shape = sp
		b.add_child(cs)
		var m := MeshInstance3D.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(m)
		b.freeze = true
		b.visible = false
		add_child(b)
		bits.append({"body": b, "mesh": m, "left": 0.0, "size": 1.0, "what": "clod"})

func _ground() -> void:
	var s := StaticBody3D.new()
	s.collision_layer = LAYER
	s.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.1
	s.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	s.add_child(cs)
	for c: Array in TrojanMap.blocks:
		var q := CollisionShape3D.new()
		stands.append(q)
		var cy := CylinderShape3D.new()
		cy.radius = c[1]
		cy.height = 4.0
		q.shape = cy
		q.position = Vector3(c[0].x, 2, c[0].y)
		s.add_child(q)
	for w: Array in TrojanMap.WALLS:
		for m in [-1.0, 1.0]:
			for z in ([1.0] if w[0].z == 0.0 else [-1.0, 1.0]):
				if w[0].y - w[1].y * 0.5 > 2.0:
					continue
				var q := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = w[1]
				q.shape = bx
				q.position = Vector3(w[0].x * m, w[0].y, w[0].z * z)
				s.add_child(q)
	add_child(s)

func free_block(i: int) -> void:
	stands[i].set_deferred("disabled", true)

## What stood here is broken: its own pieces must not be thrown about by the room it took.
func free_at(p: Vector2) -> void:
	for q in stands:
		if Vector2(q.position.x, q.position.z).distance_to(p) < 0.1:
			q.disabled = true

func _cart() -> void:
	cart = AnimatableBody3D.new()
	cart.sync_to_physics = false
	cart.collision_layer = LAYER
	cart.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.4, 2.0, TrojanCart.FRONT - TrojanCart.REAR + 2.0)
	cs.shape = bx
	cs.position = Vector3(0, 1.0, (TrojanCart.FRONT + TrojanCart.REAR) * 0.5)
	cart.add_child(cs)
	add_child(cart)

## Small groups beside the roads, the same on both halves of the field, and the same in every match.
func _stand() -> void:
	var spots: Array[Vector2] = []
	for k: String in TrojanMap.roads:
		var line: PackedVector2Array = TrojanMap.roads[k]
		if line.size() < 2 or (k.ends_with("0") or k.contains("0>")):
			continue                     # the east is drawn, the west is its mirror
		for i in range(1, line.size()):
			var d := (line[i] - line[i - 1])
			if d.length() < 0.5 or line[i].x < 2.0 or line[i].x > 84.0:
				continue
			spots.append(line[i] + d.normalized().orthogonal() * (3.9 if rng.randf() < 0.5 else -3.9))
	var taken: Array[Vector2] = []
	while taken.size() < 4 and not spots.is_empty():
		var p: Vector2 = spots.pop_at(rng.randi() % spots.size())
		if p.x < 12.0 or not _free(p, 1.3) or taken.any(func(q: Vector2): return q.distance_to(p) < 17.0):
			continue
		taken.append(p)
	# and always some before each gate
	taken.append(Vector2(79.0, 9.6))
	for c in taken:
		var n := rng.randi_range(2, 3)
		var turn := rng.randf() * TAU
		for i in n:
			var kind: String = ["barrel", "jar", "crate"][(i + taken.find(c)) % 3]
			var p := c + Vector2.from_angle(turn + i * TAU / n) * 0.72
			var yaw := rng.randf() * TAU
			for m in [1.0, -1.0]:
				_one(kind, Vector2(p.x * m, p.y), yaw)

func _free(p: Vector2, r: float) -> bool:
	if TrojanMap.in_river(p) or TrojanMap.on_bridge(p) or TrojanMap.height(p) > 0.0 or TrojanMap.in_castle(p) >= 0 or absf(p.y) > 48.0:
		return false
	for a in 8:
		var q := p + Vector2.from_angle(a * TAU / 8.0) * (r + 1.2)
		if TrojanMap.in_river(q) or TrojanMap.height(q) > 0.0:
			return false
	for k: String in TrojanMap.roads:
		var line: PackedVector2Array = TrojanMap.roads[k]
		for i in range(1, line.size()):
			if Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i]).distance_to(p) < 3.2:
				return false
	for c: Array in TrojanMap.blocks:
		if p.distance_to(c[0]) < float(c[1]) + r:
			return false
	return true

func _one(kind: String, p: Vector2, yaw: float) -> void:
	var d: Dictionary = KINDS[kind]
	var b := RigidBody3D.new()
	b.collision_layer = LOOSE
	b.collision_mask = LAYER | LOOSE | TrojanFall.LAYER
	b.mass = d["kg"]
	b.linear_damp = 0.8
	b.angular_damp = 1.6
	b.can_sleep = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.18
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	if kind == "crate":
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.8, 0.8, 0.8)
		cs.shape = bx
	else:
		var cy := CylinderShape3D.new()
		cy.radius = float(d["r"]) * (1.0 if kind == "barrel" else 0.86)
		cy.height = d["h"]
		cs.shape = cy
	b.add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = mesh(kind)
	m.visibility_range_end = SEEN
	m.visibility_range_end_margin = 3.0
	b.add_child(m)
	add_child(b)
	b.position = Vector3(p.x, float(d["h"]) * 0.5 + 0.01, p.y)
	b.rotation.y = yaw
	b.sleeping = true
	all.append({"body": b, "kind": kind, "life": int(d["life"]), "home": b.transform, "gone": 0.0, "quiet": 0.0})

# ---------------------------------------------------------------- shapes

## Turned on a wheel: a list of [height, radius, colour], smooth, `sides` round.
static func _turned(line: Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		for s in sides:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var l: Array = line[i + c.x]
				var a := (s + c.y) * TAU / sides
				st.set_color(line[i][2] if line[i].size() < 4 else l[2])
				st.set_uv(Vector2((s + c.y) * 3.0 / sides, l[0]))
				st.set_smooth_group(0)
				st.add_vertex(Vector3(cos(a) * l[1], l[0], sin(a) * l[1]))
	st.generate_normals()
	return st.commit()

static func mesh(kind: String) -> Mesh:
	if _mesh.has(kind):
		return _mesh[kind]
	var out: Mesh
	match kind:
		"barrel":
			var w := Color("#b98a5a")
			var iron := Color("#5b4630")
			var line := [[-0.51, 0.0, w.darkened(0.3)], [-0.47, 0.26, w.darkened(0.25)], [-0.51, 0.30, iron]]
			for y: float in [-0.44, -0.24, -0.17, 0.17, 0.24, 0.44]:
				var r := 0.40 - 0.085 * pow(absf(y) / 0.5, 2.0)
				var hoop: bool = y in [-0.24, 0.17] or y == 0.44
				line.append([y, r, iron if hoop else w])
				if hoop:
					line.append([y + 0.005, r + 0.018, iron])
					line.append([y + 0.065, r + 0.018, w])
			line.append_array([[0.51, 0.30, w.darkened(0.25)], [0.47, 0.26, w.darkened(0.12)], [0.47, 0.0, w]])
			out = _turned(line, 14)
			out.surface_set_material(0, TrojanMap.paint("wood", false))
		"jar":
			var clay := Color("#c4703c")
			var dark := Color("#3a2018")
			var line := [[-0.46, 0.0, clay], [-0.46, 0.12, clay], [-0.40, 0.12, clay], [-0.22, 0.235, dark], [-0.17, 0.255, clay],
				[0.02, 0.30, dark], [0.06, 0.298, clay], [0.09, 0.294, dark], [0.13, 0.285, clay], [0.24, 0.22, clay], [0.32, 0.11, dark], [0.40, 0.10, clay], [0.43, 0.155, dark], [0.46, 0.155, clay], [0.45, 0.11, Color("#1c100c")], [0.36, 0.0, Color("#1c100c")]]
			out = _turned(line, 14)
			out.surface_set_material(0, _clay())
		"crate":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_box(st, Vector3.ZERO, Vector3(0.74, 0.74, 0.74), Color("#a87a4c"))
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					_box(st, Vector3(a * 0.36, 0, b * 0.36), Vector3(0.09, 0.8, 0.09), Color("#7d5734"))
					_box(st, Vector3(0, a * 0.36, b * 0.36), Vector3(0.72, 0.09, 0.085), Color("#8a6038"))
					_box(st, Vector3(b * 0.36, a * 0.36, 0), Vector3(0.085, 0.09, 0.72), Color("#8a6038"))
			out = st.commit()
			out.surface_set_material(0, TrojanMap.paint("wood", false))
		"shard":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var p := [Vector3(-0.09, 0.01, -0.05), Vector3(0.08, 0.0, -0.08), Vector3(0.10, 0.03, 0.05), Vector3(-0.03, 0.04, 0.10)]
			var q := p.map(func(v: Vector3): return v - Vector3(0, 0.035, 0))
			for f: Array in [[p[0], p[1], p[2], Color("#c4703c")], [p[0], p[2], p[3], Color("#c4703c")], [q[0], q[2], q[1], Color("#5a3222")], [q[0], q[3], q[2], Color("#5a3222")]]:
				_tri(st, f[0], f[1], f[2], f[3])
			for i in 4:
				_tri(st, p[i], q[(i + 1) % 4], p[(i + 1) % 4], Color("#a05a32"))
				_tri(st, p[i], q[i], q[(i + 1) % 4], Color("#a05a32"))
			out = st.commit()
			out.surface_set_material(0, _clay())
		"splinter":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_box(st, Vector3.ZERO, Vector3(0.09, 0.03, 0.42), Color("#b98a5a"))
			out = st.commit()
			out.surface_set_material(0, TrojanMap.paint("wood", false))
		"clod":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var v := [Vector3(0.06, 0, 0.01), Vector3(-0.05, 0.01, 0.03), Vector3(0, 0.05, 0), Vector3(0.01, -0.04, 0.01), Vector3(0.01, 0.01, 0.06), Vector3(0, 0, -0.055)]
			for f: Array in [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [0, 4, 3], [4, 1, 3], [1, 5, 3], [5, 0, 3]]:
				_tri(st, v[f[0]], v[f[2]], v[f[1]], Color("#7a5a36") if f[0] % 2 == 0 else Color("#5f7036"))
			out = st.commit()
			out.surface_set_material(0, _clay())
	_mesh[kind] = out
	return out

static func _clay() -> StandardMaterial3D:
	if not _mesh.has("clay"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.75
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh["clay"] = m
	return _mesh["clay"]

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.y, v.z + v.y))
		st.add_vertex(v)

static func _box(st: SurfaceTool, at: Vector3, s: Vector3, col: Color) -> void:
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var w := n.cross(u)
			var q: Array = [n - u - w, n + u - w, n + u + w, n - u + w]
			for i: int in [0, 2, 1, 0, 3, 2]:
				var v: Vector3 = at + q[i] * s * 0.5
				st.set_color(col)
				st.set_normal(n)
				st.set_uv(Vector2(v.dot(u), v.dot(w)) * 1.3 + Vector2(0.3, 0.1))
				st.add_vertex(v)

# ---------------------------------------------------------------- what moves and breaks them

func _hit(p: Dictionary, v: Vector3, force: int) -> void:
	var b: RigidBody3D = p["body"]
	if float(p["gone"]) > 0.0:
		return
	p["life"] = int(p["life"]) - force
	if int(p["life"]) <= 0:
		_break(p, v)
		return
	b.sleeping = false
	b.linear_velocity = v
	b.angular_velocity = Vector3.UP.cross(v) / 0.45 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-2, 2), rng.randf_range(-1, 1))
	_knock(p)

func _knock(p: Dictionary) -> void:
	if float(p["quiet"]) > 0.0:
		return
	p["quiet"] = 0.35
	Sfx.at((p["body"] as Node3D).global_position, "tbarrel")

func _break(p: Dictionary, v: Vector3) -> void:
	var b: RigidBody3D = p["body"]
	var at := b.global_position
	said["broken"] += 1
	Sfx.at(at, KINDS[p["kind"]]["end"])
	p["gone"] = BACK
	b.freeze = true
	b.visible = false
	b.collision_layer = 0
	if host.cam.global_position.distance_to(at) < SEEN:
		_throw("shard" if p["kind"] == "jar" else "splinter", at, v, rng.randi_range(5, 8), 0.3)
		Bits3D.dirt(host.world, Vector3(at.x, 0.1, at.z), 5, 0.6)

func clods(at: Vector3, away: Vector3, n: int) -> void:
	_throw("clod", at, away * 1.6, n, 0.25, 1.7)

func _throw(what: String, at: Vector3, v: Vector3, n: int, wide: float, big := 1.0) -> void:
	for i in n:
		var d := bits[bit_ix]
		bit_ix = (bit_ix + 1) % BITS
		var b: RigidBody3D = d["body"]
		(d["mesh"] as MeshInstance3D).mesh = mesh(what)
		if float(d["left"]) > 0.0 and d["what"] != "clod":
			host.ruin.keep(d["what"], (d["mesh"] as Node3D).global_transform)
		d["what"] = what
		d["size"] = rng.randf_range(0.7, 1.5) * big
		(d["mesh"] as MeshInstance3D).scale = Vector3.ONE * float(d["size"])
		d["left"] = rng.randf_range(2.2, 3.8)
		b.freeze = false
		b.visible = true
		b.global_transform = Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU), at + Vector3(rng.randf_range(-wide, wide), rng.randf_range(0.05, wide * 2.0), rng.randf_range(-wide, wide)))
		b.linear_velocity = v * rng.randf_range(0.35, 0.8) + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(1.6, 3.6), rng.randf_range(-1.6, 1.6))
		b.angular_velocity = Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9))

## A blade swings at u's hands.
func swing(f: Fighter3D, heavy: bool) -> void:
	var at := f.holder.global_position
	var fw := f.forward()
	for p in all:
		var d := (p["body"] as Node3D).global_position - at
		d.y = 0
		if float(p["gone"]) <= 0.0 and d.length() < Fighter3D.REACH and (d.length() < 1.0 or d.normalized().dot(fw) > 0.45):
			_hit(p, (d.normalized() + fw) * (3.4 if heavy else 2.0) + Vector3.UP * (2.4 if heavy else 1.4), 2 if heavy else 1)

## Something great lands at `at`.
func burst(at: Vector3, r: float) -> void:
	for p in all:
		var d := (p["body"] as Node3D).global_position - at
		if float(p["gone"]) <= 0.0 and d.length() < r:
			d.y = 0
			_hit(p, d.normalized() * 6.0 + Vector3.UP * 4.5, 2 if d.length() < r * 0.5 else 1)

## An arrow on its way from a to b: does it meet one?
func shot(a: Vector3, b: Vector3) -> bool:
	for p in all:
		if float(p["gone"]) > 0.0:
			continue
		var c := (p["body"] as Node3D).global_position
		if c.distance_squared_to(b) > 16.0:
			continue
		if Geometry3D.get_closest_point_to_segment(c, a, b).distance_to(c) < float(KINDS[p["kind"]]["r"]) + 0.08:
			said["shot"] += 1
			_hit(p, (b - a).normalized() * 2.6 + Vector3.UP * 0.8, 1)
			return true
	return false

func tick(dt: float) -> void:
	cart.global_transform = host.horse.global_transform
	for p in all:
		p["quiet"] = maxf(0.0, float(p["quiet"]) - dt)
		var b: RigidBody3D = p["body"]
		if float(p["gone"]) > 0.0:
			p["gone"] = float(p["gone"]) - dt
			if float(p["gone"]) <= 0.0:
				_return(p)
			continue
		var c := b.position
		if c.y < -2.0 or c.y > 30.0:
			_return(p)
			continue
		var r := float(KINDS[p["kind"]]["r"]) + 0.42
		for u in host.units:
			if not host.alive(u) or float(u["y"]) > 1.2 or host.riding(u):
				continue
			var q: Vector2 = host.flat(u)
			var d := Vector2(c.x - q.x, c.z - q.y)
			if d.length_squared() > r * r:
				continue
			var was: Vector2 = u.get("trod", q)
			var v := (q - was) / maxf(dt, 0.001)
			var fast := v.limit_length(7.0).length()
			var n := d.normalized() if d.length() > 0.02 else Vector2.from_angle(rng.randf() * TAU)
			if p["kind"] == "jar" and fast > 5.2:
				_break(p, Vector3(v.x, 0, v.y).limit_length(5.0))
				break
			var want := maxf(1.3, fast * 0.85)
			var has := Vector2(b.linear_velocity.x, b.linear_velocity.z).dot(n)
			if has < want:
				var add := n * (want - maxf(0.0, has))
				b.sleeping = false
				b.linear_velocity += Vector3(add.x, clampf(fast * 0.16, 0.0, 1.0) if c.y < 0.7 else 0.0, add.y)
				b.angular_velocity += Vector3(n.y, 0, -n.x) * fast * 0.5
				if fast > 2.5:
					if float(p["quiet"]) <= 0.0:
						said["kicked"] += 1
					_knock(p)
	for d in bits:
		if float(d["left"]) > 0.0:
			d["left"] = float(d["left"]) - dt
			var m: MeshInstance3D = d["mesh"]
			var stays: bool = d["what"] != "clod"      # boards and potsherds lie until the match ends
			if not stays:
				m.scale = Vector3.ONE * maxf(0.01, float(d["size"]) * clampf(float(d["left"]) * 2.5, 0.0, 1.0))
			if float(d["left"]) <= 0.0:
				if stays:
					host.ruin.keep(d["what"], m.global_transform)
				(d["body"] as RigidBody3D).freeze = true
				(d["body"] as RigidBody3D).visible = false

## It stands in its place again, when nobody looks or stands there.
func _return(p: Dictionary) -> void:
	var home: Transform3D = p["home"]
	if host.cam.global_position.distance_to(home.origin) < 22.0 and host.cam.is_position_in_frustum(home.origin):
		p["gone"] = 3.0
		return
	for u in host.units:
		if host.flat(u).distance_to(Vector2(home.origin.x, home.origin.z)) < 3.0:
			p["gone"] = 3.0
			return
	var b: RigidBody3D = p["body"]
	b.freeze = false
	b.transform = home
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.visible = true
	b.collision_layer = LOOSE
	b.sleeping = true
	p["gone"] = 0.0
	p["life"] = int(KINDS[p["kind"]]["life"])
