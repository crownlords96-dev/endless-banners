class_name TrojanTimber
extends Node3D
## How wood comes down on the Trojan Horse field (Yahya, Jan 2 2027: "change the fall of the trees and of the
## bridge; the archers' towers, all flags and all shapes get the same falling motions, with sounds").
##   tree    cracks over its stump; its trunk bends and springs, the crown drags behind, meets the ground
##           leaf by leaf, pushes back and sinks together under its own weight
##   bridge  groans, loses its middle first, then board after board toward both banks; the ends hang in the water
##   tower   the first great blow makes it lean, the second brings it down beam by beam
##   rack, brazier, flag, bush: each in its own way
## Beams are never cut like stone: what was nailed as one piece falls as one piece, long ones break across.

const G := TrojanFall.G

var host: Trojan3D
var ruin: TrojanRuin
var falls: TrojanFall
var trees: Array[Dictionary] = []
var flags: Array[Dictionary] = []
var rafts: Array[Dictionary] = []      # wood that floats
var bodies := {}               # RigidBody3D -> how fast it fell a moment ago (to hear it strike)
var hits := {}                 # tower -> great blows it has taken
var shaken: Array[Dictionary] = []
var loose_ones: Array[Dictionary] = []      # what the map's builders do not know: poles on the roads, fire bowls, bushes
var said := {"tree": 0, "pieces": 0, "splash": 0, "struck": 0}
var rng := RandomNumberGenerator.new()
var _sound_t := 0.0
static var _bend := {}

func setup(h: Trojan3D, r: TrojanRuin, f: TrojanFall) -> void:
	host = h
	ruin = r
	falls = f
	rng.randomize()
	r.add_child(self)
	for i in h.hold.poles.size():
		loose_ones.append({"kind": "pole", "at": h.hold.poles[i]["at"], "i": i, "r": 0.3})
	for i in h.dusk.spots.size():
		loose_ones.append({"kind": "brazier", "at": h.dusk.spots[i], "i": i, "r": 0.5})
	for i in TrojanLayout.BUSHES.size():
		loose_ones.append({"kind": "bush", "at": TrojanLayout.BUSHES[i], "i": i, "r": 1.4})

# ---------------------------------------------------------------- cutting

## The mesh taken apart into what was nailed as one: [polys, middle, long way, half length].
static func beams(m: ArrayMesh, longest := 3.0) -> Array:
	var all := TrojanFall.polys(m)
	var up: Array[int] = []
	var seen := {}
	for i in all.size():
		up.append(i)
	for i in all.size():
		for v: Vector3 in all[i][1]:
			var k := Vector3i((v * 400.0).round())
			if seen.has(k):
				var a := TrojanFall._root(up, i)
				var b := TrojanFall._root(up, seen[k])
				if a != b:
					up[a] = b
			else:
				seen[k] = i
	var per := {}
	for i in all.size():
		var k := TrojanFall._root(up, i)
		if not per.has(k):
			per[k] = []
		per[k].append(all[i])
	var out := []
	for k: int in per:
		var b := _measure(per[k])
		var n := ceili(float(b[3]) * 2.0 / longest)
		if n <= 1:
			out.append(b)
			continue
		var rest: Array = per[k]
		for j in n - 1:             # a long one breaks across, never quite square
			var d: Vector3 = ((b[2] as Vector3) + Vector3(sin(k + j * 2.1), cos(k * 1.7 + j), sin(k * 0.7 + j * 3.3)) * 0.22).normalized()
			var at: Vector3 = b[1] + b[2] * float(b[3]) * (2.0 * (j + 1.0) / n - 1.0)
			var part := TrojanFall.clip(rest, d, d.dot(at), Color("#dcb27a"))
			rest = TrojanFall.clip(rest, -d, -d.dot(at), Color("#dcb27a"))
			if part.size() > 3:
				out.append(_measure(part))
		if rest.size() > 3:
			out.append(_measure(rest))
	return out

static func _measure(list: Array) -> Array:
	var mid := Vector3.ZERO
	var n := 0
	for p: Array in list:
		for v: Vector3 in p[1]:
			mid += v
			n += 1
	mid /= maxi(n, 1)
	var far := 0.0
	var way := Vector3.UP
	for p: Array in list:
		for v: Vector3 in p[1]:
			if v.distance_squared_to(mid) > far:
				far = v.distance_squared_to(mid)
				way = v - mid
	return [list, mid, way.normalized(), sqrt(far)]

## These beams as one body, in the form TrojanFall._loose takes.
static func body(group: Array, like: ArrayMesh, tight := 0.97) -> Array:
	var all := []
	for b: Array in group:
		all.append_array(b[0])
	var box := AABB(all[0][1][0], Vector3.ZERO)
	for p: Array in all:
		for q: Vector3 in p[1]:
			box = box.expand(q)
	var mid := box.get_center()
	var hull := PackedVector3Array()
	for w in 16:
		var y := 1.0 - 2.0 * (w + 0.5) / 16.0
		var d := Vector3(cos(w * 2.39996) * sqrt(1.0 - y * y), y, sin(w * 2.39996) * sqrt(1.0 - y * y))
		var best := -INF
		var at := Vector3.ZERO
		for p: Array in all:
			for q: Vector3 in p[1]:
				if d.dot(q) > best:
					best = d.dot(q)
					at = q
		hull.append((at - mid) * tight + d * 0.025)        # a thin thing too has some body
	return [mid, TrojanFall.solid(all, like, mid), hull, box.size]

## Beams gathered round the nearest of `seeds`, a body each; one job each, so that no frame carries it all.
func _gather(m: ArrayMesh, seeds: PackedVector3Array, longest: float, into: Array) -> void:
	falls.jobs.append(func() -> void:
		var per := {}
		for b: Array in beams(m, longest):
			var best := 0
			for k in seeds.size():
				if seeds[k].distance_squared_to(b[1]) < seeds[best].distance_squared_to(b[1]):
					best = k
			if not per.has(best):
				per[best] = []
			per[best].append(b)
		for k: int in per:
			falls.jobs.push_front(func() -> void: into.append(body(per[k], m))))

# ---------------------------------------------------------------- trees

## Leaves and bark that bend, drag behind and lie down on the ground as a soft mass. Everything is worked out in the
## world: `foot` where it broke, `up` along the trunk, `way` where it falls to.
const SOFT := "shader_type spatial;
render_mode world_vertex_coords, %s specular_disabled;
uniform sampler2D art : source_color, repeat_enable, filter_linear_mipmap;
uniform float three = 0.0;        // 1: the picture is laid on from three sides
uniform vec3 tint = vec3(1.0);
uniform vec3 foot; uniform vec3 up = vec3(0.0, 1.0, 0.0); uniform vec3 way = vec3(1.0, 0.0, 0.0);
uniform float tall = 5.0;
uniform float bend = 0.0;         // how far the top hangs behind, in metres
uniform float sag = 0.0;          // 0: as it grew, 1: sunk together
uniform float stir = 0.0;
varying vec3 own; varying vec3 flatn;
void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	own = transpose(m) * (VERTEX - foot);
	flatn = transpose(m) * NORMAL;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.45 * (1.0 - up.y)));      // lying, its upper side has the light
	float h = clamp(dot(VERTEX - foot, up) / tall, 0.0, 1.3);
	VERTEX += way * bend * h * h;
	VERTEX += vec3(sin(TIME * 19.0 + own.y * 5.0 + own.x * 3.0), sin(TIME * 23.0 + own.z * 4.0), cos(TIME * 17.0 + own.y * 4.0)) * stir * 0.07 * h;
	// the ground gives no way: what would go under it is laid flat on it and pressed outward
	float y = VERTEX.y - mix(0.0, 0.30, sag) * smoothstep(0.3, 1.6, VERTEX.y);
	float s = 0.30;
	float soft = y > 3.0 ? y : s * log(1.0 + exp(y / s));
	float lift = soft - y;
	vec3 heart = foot + up * tall * 0.72;
	vec2 out_ = VERTEX.xz - heart.xz;
	VERTEX.xz += out_ / max(length(out_), 0.4) * lift * 0.75 * clamp(length(out_), 0.0, 1.0);
	VERTEX.y = (soft - 0.02) * mix(1.0, 0.80, sag);
}
void fragment() {
	vec3 c;
	if (three > 0.5) {
		vec3 w = pow(abs(normalize(flatn)), vec3(3.0)); w /= w.x + w.y + w.z;
		vec3 p = own * 0.62;
		c = texture(art, p.zy).rgb * w.x + texture(art, p.xz).rgb * w.y + texture(art, p.xy).rgb * w.z;
	} else c = texture(art, UV).rgb;
	ALBEDO = c * tint * COLOR.rgb;
	ROUGHNESS = 1.0;
}"

static func _soft(what: String) -> ShaderMaterial:
	if not TrojanMap.paint(what, false) is StandardMaterial3D:
		return null
	var leaf := what == "leaf"
	if not _bend.has(leaf):
		var s := Shader.new()
		s.code = SOFT % ("cull_disabled," if leaf else "")
		_bend[leaf] = s
	var m := ShaderMaterial.new()
	m.shader = _bend[leaf]
	var like: StandardMaterial3D = TrojanMap.paint(what, false)
	m.set_shader_parameter("art", like.albedo_texture)
	m.set_shader_parameter("tint", Vector3(like.albedo_color.r, like.albedo_color.g, like.albedo_color.b))
	m.set_shader_parameter("three", 1.0 if like.uv1_triplanar else 0.0)
	return m

func tree(m: ArrayMesh, at: Vector3, way: Vector3, tall: float) -> void:
	const CUT := 0.42
	said["tree"] += 1
	var wood := []
	var crown := []
	for p: Array in TrojanFall.polys(m):
		(crown if m.surface_get_name(p[0]) in ["leaf", "leaves"] else wood).append(p)
	var fresh := Color("#dcb27a")
	var slant := Vector3(way.x * 0.3, 1, way.z * 0.3).normalized()
	var stump := MeshInstance3D.new()
	stump.mesh = TrojanFall.solid(TrojanFall.clip(wood, slant, CUT, fresh), m, Vector3.ZERO)
	stump.position = at
	stump.visibility_range_end = 75.0
	add_child(stump)
	var up := Vector3(0, CUT, 0)
	var hinge := Node3D.new()
	hinge.position = at + up
	add_child(hinge)
	var coats := []
	for list: Array in [TrojanFall.clip(wood, -slant, -CUT, fresh), crown]:
		if list.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = TrojanFall.solid(list, m, up)
		for s in mi.mesh.get_surface_count():
			var coat := _soft(mi.mesh.surface_get_name(s))
			if coat == null:
				continue
			coat.set_shader_parameter("tall", tall - CUT)
			coat.set_shader_parameter("way", way)
			mi.set_surface_override_material(s, coat)
			coats.append(coat)
		mi.extra_cull_margin = 3.0
		mi.visibility_range_end = 85.0
		hinge.add_child(mi)
	var t := {"n": hinge, "at": at, "way": way, "axis": Vector3.UP.cross(way).normalized(), "L": maxf(tall, 3.5), "tall": tall - CUT, "a": 0.0, "w": 0.0, "hold": rng.randf_range(0.18, 0.30),
		"x": 0.0, "v": 0.0, "sag": 0.0, "stir": 1.0, "coats": coats, "crown": not crown.is_empty(), "down": false, "leaf_t": 0.0, "slim": m.get_aabb().size.x < 2.4, "rest": 0.0, "slip": 0.0}
	trees.append(t)
	_pose(t)
	Sfx.at(at, "twoodcrack")

func _pose(t: Dictionary) -> void:
	var n: Node3D = t["n"]
	n.basis = Basis(t["axis"], t["a"])
	var along: Vector3 = n.basis.y
	var side: Vector3 = (t["axis"] as Vector3).cross(along)
	n.position = t["at"] + Vector3(0, lerpf(0.42, 0.20, t["slip"]), 0) + t["way"] * 0.30 * float(t["slip"])
	for c: ShaderMaterial in t["coats"]:
		c.set_shader_parameter("foot", n.position)
		c.set_shader_parameter("up", along)
		c.set_shader_parameter("way", side)
		c.set_shader_parameter("bend", -float(t["x"]))
		c.set_shader_parameter("sag", t["sag"])
		c.set_shader_parameter("stir", t["stir"])

## A tree is a pendulum that the crown catches: it meets the ground long before the trunk does, pushes back, and gives in slowly.
func _grow_down(t: Dictionary, dt: float) -> void:
	var left := dt
	while left > 0.0:
		var h := minf(left, 0.016)
		left -= h
		var pull := 0.0
		if t["hold"] > 0.0:          # fibres tear one by one
			t["hold"] -= h
			t["w"] = 0.05
			pull = 2.0 * sin(float(t["hold"]) * 60.0)
		else:
			pull = 1.5 * G * sin(float(t["a"]) + 0.09) / float(t["L"])
			var touch := (1.34 if t["slim"] else 1.10) + 0.30 * float(t["sag"])
			var deep := float(t["a"]) - touch
			if deep > 0.0:
				pull -= (11.0 + 150.0 * deep * deep) * deep + 4.2 * float(t["w"])
				if not t["down"]:
					_landed(t)
			if t["down"]:
				t["sag"] = minf(1.0, float(t["sag"]) + h * 0.55)
			t["w"] += pull * h
			t["a"] = minf(float(t["a"]) + float(t["w"]) * h, 1.60)
			if t["a"] >= 1.60:
				t["w"] = minf(t["w"], 0.0)
			t["slip"] = smoothstep(0.9, 1.5, t["a"])
		# the top follows the trunk like a whip: it hangs behind, then swings through
		t["v"] += (pull * 0.55 - 62.0 * float(t["x"]) - 5.5 * float(t["v"])) * h
		t["x"] = clampf(float(t["x"]) + float(t["v"]) * h * 1.6, -0.5, 0.5)
	t["stir"] = move_toward(float(t["stir"]), clampf(absf(t["w"]) * 0.6, 0.0, 1.0), dt * 2.5)

func _landed(t: Dictionary) -> void:
	t["down"] = true
	var tall: float = t["tall"]
	var hit: Vector3 = t["at"] + t["way"] * tall * 0.7
	falls._shock(hit, 0.45 + tall * 0.05)
	host.props.burst(hit, 1.6)
	Sfx.at(hit, "ttreefall")
	Bits3D.dirt(host.world, hit + Vector3(0, 0.1, 0), 10, 1.4)
	ruin.twigs(hit, t["way"], tall)
	if t["crown"]:
		for k in 3:
			host.cover.leaves(t["at"] + t["way"] * tall * (0.5 + 0.22 * k) + Vector3(0, 0.6, 0), 14 if Bits3D.lite else 28, 1.1, true, true)
	var pts := PackedVector3Array()
	for k in 4:
		pts.append(t["at"] + t["way"] * tall * (0.2 + 0.25 * k))
	falls.wrecks.append({"n": t["n"], "pts": pts, "k": "plank"})

# ---------------------------------------------------------------- the bridge

## It groans and shivers, the middle goes, and the rest follows board by board toward both banks.
func bridge(m: ArrayMesh, at: Vector3, run: Vector3, push := Vector3.ZERO) -> void:
	var cells := []
	var ends := {-1: [], 1: []}
	var stand := MeshInstance3D.new()
	stand.mesh = m
	stand.position = at
	add_child(stand)
	shaken.append({"n": stand, "at": stand.position, "t": 0.0, "for": 9.0, "how": 0.018, "axis": run})
	Sfx.at(at, "tgroan")
	falls.jobs.append(func() -> void:
		var middle := []
		for b: Array in beams(m, 2.9):
			var u := (b[1] as Vector3).dot(run)
			var thick := 0.0
			for p: Array in b[0]:
				for q: Vector3 in p[1]:
					thick = maxf(thick, (q - (b[1] as Vector3)).slide(b[2]).length())
			if thick < 0.16 and float(b[3]) > 0.25 and (b[1] as Vector3).y > 0.3:
				continue            # the ropes snap and are gone
			if absf(u) > 3.3:
				ends[1 if u > 0.0 else -1].append(b)
			else:
				middle.append(b)
		for b: Array in middle:
			falls.jobs.append(func() -> void: cells.append(body([b], m)))
		falls.jobs.append(func() -> void:
			stand.queue_free()
			_bridge_goes(m, at, run, cells, ends, push)))

func _bridge_goes(m: ArrayMesh, at: Vector3, run: Vector3, cells: Array, ends: Dictionary, push := Vector3.ZERO) -> void:
	Sfx.at(at, "twoodcrack")
	for h: int in [-1, 1]:
		if (ends[h] as Array).is_empty():
			continue
		var c := body(ends[h], m)
		var end := Node3D.new()        # it hangs on its own bank
		end.position = at + run * h * 5.5
		add_child(end)
		var mi := MeshInstance3D.new()
		mi.mesh = c[1]
		mi.position = c[0] - run * h * 5.5
		mi.visibility_range_end = 95.0
		end.add_child(mi)
		var down := run.cross(Vector3.UP).normalized() * float(h)
		falls._lean(end, (down + run * rng.randf_range(-0.16, 0.16)).normalized(), 3.4, deg_to_rad(rng.randf_range(13.0, 17.0)), 0.55 + 0.16 * (h + 1) * rng.randf_range(0.7, 1.2), 0.1, func(l: Dictionary) -> void:
			if not l["hit"]:
				falls._shock(end.position, 0.6)
				Sfx.at(end.position, "tsplash"), 3)
	cells.sort_custom(func(p: Array, q: Array) -> bool: return absf((p[0] as Vector3).dot(run)) < absf((q[0] as Vector3).dot(run)))
	var k := 0
	for c: Array in cells:                 # from the middle outward, one after the other
		raft(c[1], Transform3D(Basis.IDENTITY, at + c[0]), c[3], push, 0.10 + k * 0.30 + rng.randf_range(0.0, 0.10))
		rafts.back()["lane"] = [0.0, -1.5, 1.5, -0.7, 0.8][k % 5] + rng.randf_range(-0.25, 0.25)
		k += 1
	falls._shock(at, 0.8)

# ---------------------------------------------------------------- towers, racks, bowls

## The first great blow: it groans, boards fly, and it stays leaning. The second brings it down.
func tower(i: int, at: Vector3, away: Vector3, near: bool) -> bool:
	hits[i] = int(hits.get(i, 0)) + 1
	var k := 0
	for q in TrojanMap.TOWERS.size():
		if TrojanMap.TOWERS[q].distance_to(Vector2(at.x, at.z)) < 1.0:
			k = q
	var f: MeshInstance3D = null
	for m: MeshInstance3D in host.world.find_children("tower_*", "MeshInstance3D", true, false):
		if m.get_aabb().has_point(Vector3(at.x, 2, at.z)):
			f = m
	if int(hits[i]) == 1:
		if near:
			Sfx.at(at, "tgroan")
			Sfx.at(at, "twoodcrack")
			for n in 7:
				ruin.rubble("plank", at + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(2.5, 5.5), rng.randf_range(-2.6, 2.6)), away * rng.randf_range(0.5, 3.0) + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)))
			falls._shock(at, 0.5)
		if f != null:
			shaken.append({"n": f, "at": at, "t": 0.0, "for": 1.6, "how": 0.030, "axis": Vector3.UP.cross(away).normalized(), "stay": 0.013, "about": true})
		host.tell("An archers' tower is cracking", -1)
		return false
	TrojanMap.down[k] = near          # those on it fall when it gives way; unseen it is simply gone
	if near:
		TrojanMap.down[k] = false
	else:
		TrojanMap.down[k] = true
	host.tell("An archers' tower has fallen", -1)
	if not near:
		for n in 26:
			ruin._throw("plank", at + Vector3(rng.randf_range(-3, 3), 0.3, rng.randf_range(-3, 3)) + away * rng.randf_range(0, 3), away, rng.randf_range(0.6, 1.5), false)
		return true
	var all: ArrayMesh = ruin._cut(i, at).mesh
	var out := Vector3(TrojanMap.ramp_dir(k).x, 0, 0)
	var high := []
	var low := []
	for p: Array in TrojanFall.polys(all):      # the stairs are only leant against it: they drop where they stand
		var c: Vector3 = (p[1][0] + p[1][1] + p[1][2]) / 3.0
		(low if c.dot(out) > 3.28 else high).append(p)
	var m := TrojanFall.solid(high, all, Vector3.ZERO)
	var steps := TrojanFall.solid(low, all, Vector3.ZERO)
	var treads := []
	var along := PackedVector3Array()
	for d: float in [1.2, 3.4, 5.6, 7.6]:
		along.append(out * (2.9 + d) + Vector3(0, 5.0 * (1.0 - d / 8.5), 0))
	_gather(steps, along, 3.4, treads)
	falls._ready_then(steps, at, func() -> void: falls._loose(treads, Transform3D(Basis.IDENTITY, at), func(c: Vector3) -> Array:
		return [0.12 + 0.05 * c.dot(out), Vector3.DOWN * 0.5 + out * rng.randf_range(-0.3, 0.6), Vector3(0, 0, out.x) * rng.randf_range(0.2, 0.9) + Vector3(rng.randf_range(-0.5, 0.5), 0, 0)], "plank"))
	var foot := away * 2.4
	var hinge := Node3D.new()
	hinge.position = at + foot
	add_child(hinge)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = -foot
	hinge.add_child(mi)
	var cells := []
	var seeds := PackedVector3Array()
	for x: float in [-2.5, 2.5]:
		for z: float in [-2.5, 2.5]:
			for y: float in [1.1, 3.6, 5.6]:
				seeds.append(Vector3(x, y, z))
	for x: float in [-2.2, -0.75, 0.75, 2.2]:          # the floor in four
		seeds.append(Vector3(x, 4.9, 0))
	for z: float in [-2.9, 2.9]:
		seeds.append(Vector3(0, 5.6, z))
		seeds.append(Vector3(0, 2.0, z))
	seeds.append(-out * 2.9 + Vector3(0, 5.6, 0))
	_gather(m, seeds, 3.4, cells)
	Sfx.at(at, "tgroan")
	falls._lean(hinge, Vector3.UP.cross(away).normalized(), 9.0, deg_to_rad(15.0), 0.35, 0.22, func(l: Dictionary) -> void:
		falls._rush()
		TrojanMap.down[k] = true
		var w: float = l["w"]
		var axis: Vector3 = l["axis"]
		var base := Transform3D(hinge.basis, hinge.position)
		falls._loose(cells, base * Transform3D(Basis.IDENTITY, -foot), func(c: Vector3) -> Array:
			var arm := base.basis * (c - foot)
			var burst := Vector3(c.x, 0, c.z) * rng.randf_range(0.0, 0.35)
			return [0.10 * clampf(c.y / 5.0, 0.0, 1.0) * rng.randf_range(0.2, 1.0), (axis * w).cross(arm) * 1.3 + burst, axis * w * rng.randf_range(0.6, 1.8) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8], "plank")
		hinge.queue_free()
		Sfx.at(at + Vector3(0, 2, 0), "twreck")
		falls._late(0.55, func() -> void:
			falls._shock(at, 1.5)
			host.props.burst(at + away * 2.0, 4.0)
			Bits3D.dirt(host.world, at + away * 2.0 + Vector3(0, 0.2, 0), 18, 2.4)
			for n in 10:
				ruin.rubble("plank", at + Vector3(rng.randf_range(-3, 3), 0.6, rng.randf_range(-3, 3)), away * rng.randf_range(0, 3) + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)))))
	return true

func rack(m: ArrayMesh, at: Vector3, away: Vector3) -> void:
	var cells := []
	_gather(m, PackedVector3Array([Vector3(-1.35, 0.7, -0.3), Vector3(-1.35, 0.7, 0.3), Vector3(1.35, 0.7, -0.3), Vector3(1.35, 0.7, 0.3), Vector3(-0.8, 1.38, 0), Vector3(0.8, 1.38, 0), Vector3(0, 0.36, 0)]), 2.0, cells)
	falls.jobs.append(func() -> void:
		for r: Dictionary in (host.map["racks"] as Array).duplicate():
			if (r["at"] as Vector2).distance_to(Vector2(at.x, at.z)) > 0.8:
				continue
			var mesh: ArrayMesh = (r["spears"] as MultiMesh).mesh
			for k in int(r["left"]):           # its spears roll away
				var c := body([[TrojanFall.polys(mesh), Vector3.ZERO]], mesh)
				c[0] = Vector3(-0.95 + k * 0.63, 1.5, 0.3)
				cells.append(c)
			_no_rack(r)
		falls._loose(cells, Transform3D(Basis.IDENTITY, at), func(_c: Vector3) -> Array:
			return [0.0, away * rng.randf_range(2.0, 4.2) + Vector3.UP * rng.randf_range(0.6, 2.0), Vector3.UP.cross(away) * rng.randf_range(1.5, 4.0) + Vector3.UP * rng.randf_range(-1.5, 1.5)], "plank"))
	Sfx.at(at, "twoodcrack")

func _no_rack(r: Dictionary) -> void:
	(host.map["racks"] as Array).erase(r)
	TrojanMap.lost.append(r["at"])
	TrojanMap.blocks.erase([r["at"], 0.9])
	host.props.free_at(r["at"])
	(r["node"] as Node3D).queue_free()

## The fire bowl goes over whole, its coals roll out of it and every stone of its foot slides off the next: nothing
## of it is lost (Yahya, Jan 2 2027: "some of its pieces vanish").
func brazier(at: Vector3, away: Vector3) -> void:
	var n := TrojanMap.piece("brazier", true)
	var cells := []
	for src: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var mesh := src.mesh.duplicate() as ArrayMesh
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, src.get_active_material(s))
		var bowl := []
		var foot := []
		var coals := {}
		for b: Array in beams(mesh, 99.0):
			var c: Vector3 = b[1]
			if c.y > 1.17 and Vector2(c.x, c.z).length() < 0.36 and float(b[3]) < 0.2:
				var k := Vector2i(roundi(c.x * 4.5), roundi(c.z * 4.5))
				if not coals.has(k):
					coals[k] = []
				coals[k].append(b)
			elif c.y > 0.96:
				bowl.append(b)
			else:
				foot.append_array(b[0])
		for k: Vector2i in coals:
			cells.append(body(coals[k], mesh))
		if not bowl.is_empty():
			cells.append(body(bowl, mesh))
		var under := 0.0
		for top: float in [0.165, 0.37, 0.568, 0.755, 2.0]:      # the foot comes apart between its stones
			var part := TrojanFall.clip(TrojanFall.clip(foot, Vector3.UP, top, Color("#d9cdb8")), Vector3.DOWN, -under, Color("#d9cdb8"))
			under = top
			if part.size() > 3:
				cells.append(body([[part]], mesh))
	n.free()
	var over := Vector3.UP.cross(away)
	falls._loose(cells, Transform3D(Basis.IDENTITY, at), func(c: Vector3) -> Array:
		return [0.0, away * (0.5 + 2.4 * c.y) * rng.randf_range(0.85, 1.15) + Vector3.UP * 0.9 * c.y, over * (0.4 + 2.6 * maxf(0.0, c.y - 0.5)) + Vector3.UP * rng.randf_range(-0.8, 0.8)], "iron")

# ---------------------------------------------------------------- what floats

## Wood in the river. It drops, goes under for a moment, comes up, turns its long side to the current and is
## carried along the river's bends, one behind the other. Some are caught by the banks and stay for the match.
func raft(mesh: ArrayMesh, place: Transform3D, size: Vector3, push := Vector3.ZERO, wait := 0.0, v := Vector3.ZERO) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.visibility_range_end = 95.0
	add_child(n)
	n.transform = place
	var long := Vector3.RIGHT if size.x >= size.y and size.x >= size.z else Vector3.BACK if size.z >= size.y else Vector3.UP
	var far := 0.0             # its true long way, which seldom is an axis
	for s in mesh.get_surface_count():
		for q: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if q.length_squared() > far:
				far = q.length_squared()
				long = q
	rafts.append({"n": n, "wait": wait, "v": v + push * rng.randf_range(0.5, 1.4), "spin": Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)) * 1.5,
		"long": long.normalized(), "half": clampf(sqrt(far), 0.2, 1.8), "wet": false, "s": 0.0, "off": 0.0, "m": signf(place.origin.x), "up": 0.0,
		"pace": rng.randf_range(0.93, 1.07), "lag": rng.randf() * TAU, "stop": INF, "t": 0.0, "side": 0.0})

static var _line := PackedVector2Array()
static var _reach := PackedFloat32Array()
## The river as one way: [place, direction] at s metres from its spring (east bank; the west is its mirror).
static func river(s: float) -> Array:
	if _line.is_empty():
		var far := 0.0
		for i in TrojanLayout.RIVER.size():
			_line.append(TrojanLayout.RIVER[i])
			if i > 0:
				far += _line[i].distance_to(_line[i - 1])
			_reach.append(far)
	var i := clampi(_reach.bsearch(s) - 1, 0, _line.size() - 2)
	var d := (_line[i + 1] - _line[i]).normalized()
	var k := clampf((s - _reach[i]) / (_reach[i + 1] - _reach[i]), 0.0, 1.0)
	var was := (_line[i] - _line[maxi(i - 1, 0)]).normalized() if i > 0 else d
	var next := (_line[mini(i + 2, _line.size() - 1)] - _line[i + 1]).normalized() if i < _line.size() - 2 else d
	var turn := (was + d).normalized().lerp((d + next).normalized(), k).normalized()
	return [_line[i].lerp(_line[i + 1], k), turn]

static func _on_river(p: Vector2) -> Vector2:          # [metres along it, metres beside it]
	river(0.0)
	var best := INF
	var out := Vector2.ZERO
	for i in _line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, _line[i], _line[i + 1])
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			out = Vector2(_reach[i] + q.distance_to(_line[i]), (p - _line[i]).dot((_line[i + 1] - _line[i]).normalized().orthogonal()))
	return out

func _float(r: Dictionary, dt: float) -> void:
	var n: Node3D = r["n"]
	if r["wait"] > 0.0:
		r["wait"] -= dt
		return
	if not r["wet"]:
		r["v"] += Vector3.DOWN * G * dt
		n.position += r["v"] * dt
		var w: Vector3 = r["spin"]
		n.basis = (Basis(w.normalized(), w.length() * dt) * n.basis).orthonormalized()
		if n.position.y > TrojanWater.FACE:
			return
		r["wet"] = true
		var at := _on_river(Vector2(absf(n.position.x), n.position.z))
		r["s"] = at.x
		r["off"] = at.y
		r["up"] = maxf(-3.0, (r["v"] as Vector3).y * 0.55)
		r["y"] = n.position.y
		if rng.randf() < 0.20:
			r["stop"] = at.x + rng.randf_range(9.0, 40.0)
			r["side"] = (1.0 if rng.randf() < 0.5 else -1.0) * (TrojanWater.HALF - 0.55)
		said["splash"] += 1
		host.water.splash(Vector3(n.position.x, TrojanWater.FACE, n.position.z), 1.0)
		if _sound_t <= 0.0:
			_sound_t = 0.10
			Sfx.at(n.position, "tsplash")
		return
	r["t"] += dt
	var half: float = r["half"]
	var caught: bool = r["s"] >= r["stop"]
	var pace := 0.0 if caught else 3.0 * float(r["pace"]) * (1.0 - 0.07 * float(r["off"]) * float(r["off"])) * smoothstep(0.0, 1.1, r["t"])
	r["s"] += pace * dt
	# room: the one behind waits for the one before it, both keep off the stones and the banks
	var room := maxf(0.3, TrojanWater.HALF - 0.75)
	var want := clampf(float(r.get("lane", r["off"])), -room, room)
	if r["side"] != 0.0 and float(r["stop"]) - float(r["s"]) < 5.0:
		want = r["side"]
	for o in rafts:
		if o == r or not o["wet"] or o["m"] != r["m"]:
			continue
		var gap: float = o["s"] - r["s"]
		var beside: float = o["off"] - r["off"]
		if absf(beside) < 0.55 and absf(gap) < (half + float(o["half"])) * 0.95:
			want -= (signf(beside) if absf(beside) > 0.02 else (1.0 if r["lag"] > o["lag"] else -1.0)) * 0.9
			if gap > 0.0:
				r["s"] -= pace * 0.6 * dt
	var here := river(r["s"])
	var p: Vector2 = here[0]
	var d: Vector2 = here[1]
	var q := p + d.orthogonal() * float(r["off"])
	for b: Vector3 in TrojanLayout.STONES:
		if signf(b.x) == r["m"]:
			var to := q - Vector2(absf(b.x), b.y)
			if to.length() < b.z + 0.75 and not caught:
				want += signf(to.dot(d.orthogonal()) + 0.01) * 1.6
	r["off"] = clampf(move_toward(float(r["off"]), want, dt * 0.9), -room - 0.25, room + 0.25)
	q = p + d.orthogonal() * float(r["off"])
	# up and down: it is pushed under, comes up and rides the small waves
	var rest := TrojanWater.FACE + 0.02 + 0.035 * sin(float(r["t"]) * 2.1 + float(r["lag"]))
	r["up"] += ((rest - float(r["y"])) * 26.0 - float(r["up"]) * 4.0) * dt
	r["y"] = maxf(float(r["y"]) + float(r["up"]) * dt, TrojanWater.FACE - 0.55)
	n.position = Vector3(q.x * float(r["m"]), r["y"], q.y) if r["t"] > 0.9 else n.position.lerp(Vector3(q.x * float(r["m"]), r["y"], q.y), minf(1.0, dt * 6.0))
	var way := Vector3(d.x * float(r["m"]), 0.05 * sin(float(r["t"]) * 1.7 + float(r["lag"]) * 2.0), d.y).rotated(Vector3.UP, 0.22 * sin(float(r["t"]) * 0.6 + float(r["lag"])) + (0.5 * signf(float(r["side"])) if caught else 0.0)).normalized()
	var now := (n.basis * (r["long"] as Vector3)).normalized()
	if now.dot(way) < 0.0:
		way = -way
	var axis := now.cross(way)
	if axis.length() > 0.001:
		n.basis = (Basis(axis.normalized(), now.angle_to(way) * minf(1.0, dt * 1.6)) * n.basis).orthonormalized()
	if r["s"] > _reach[_reach.size() - 1] - 1.0:       # out of the field with the river
		n.queue_free()
		rafts.erase(r)

## What the blow reaches of the things the builders of the map do not number.
func sweep(reach: Callable, from: Callable) -> void:
	for o in loose_ones.duplicate():
		if float(reach.call(o["at"])) - float(o["r"]) > 0.0:
			continue
		loose_ones.erase(o)
		host.props.free_at(o["at"])
		var at := Vector3(o["at"].x, 0, o["at"].y)
		var away := (at - (from.call(o["at"]) as Vector3)).normalized()
		ruin.said["broke"] += 1
		match String(o["kind"]):
			"pole":
				var p: Dictionary = host.hold.poles[o["i"]]
				TrojanMap.blocks.erase([o["at"], 0.45])
				var mi: MeshInstance3D = p["n"]
				var top: float = p["tall"]
				var stand := MeshInstance3D.new()
				stand.mesh = mi.mesh
				stand.material_override = mi.material_override
				stand.position = Vector3(0, top * 0.5, 0)
				mi.visible = false
				flag(stand, at + Vector3(0, 0.25, 0), away, top, int(p["team"]), host.hold.cloth, p["i"], 1.9)
			"brazier":
				TrojanMap.blocks.erase([o["at"], 0.5])
				host.dusk.out(o["i"])
				brazier(at, away)
				Bits3D.rise(host.world, at + Vector3(0, 1.0, 0), Color("#ff9a3c"), 14)
				Sfx.at(at, "tcrumble")
			"bush":
				host.cover.tear(o["i"])
				for k in 2:
					host.cover.leaves(at + Vector3(0, 0.8 + k * 0.8, 0), 18 if Bits3D.lite else 36, 1.2, true, true)
				ruin.twigs(at, away, 2.0)
				Sfx.at(at, "ttreefall")

# ---------------------------------------------------------------- flags

## The pole leans, tears out and falls; the cloth flies behind it and settles over the ground.
func flag(pole: Node3D, at: Vector3, away: Vector3, tall: float, team: int, cloth: MultiMesh, i: int, long: float) -> void:
	cloth.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -9, 0)))
	var n := Node3D.new()
	n.position = at
	add_child(n)
	n.add_child(pole)
	var mine := TrojanLife.flags(n, [Vector4(0, tall - 0.12, 0, team)], long)
	mine.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * long), Vector3(0, tall - 0.12, 0)))
	flags.append({"n": n, "cloth": mine.multimesh, "team": team, "away": away, "tall": tall, "a": 0.0, "w": 0.35, "hold": rng.randf_range(0.05, 0.25), "free": false, "v": Vector3.ZERO, "calm": 0.0, "turn": away.cross(Vector3.UP).normalized().signed_angle_to(Vector3(1, 0, 0).rotated(Vector3.UP, -0.45), Vector3.UP), "roll": 0.0, "done": false})
	Sfx.at(at, "twoodcrack")

func _flag(f: Dictionary, dt: float) -> void:
	var n: Node3D = f["n"]
	if f["hold"] > 0.0:
		f["hold"] -= dt
		n.rotation.z = sin(float(f["hold"]) * 60.0) * 0.02
		return
	var away: Vector3 = f["away"]
	var ground := TrojanMap.height(Vector2(n.position.x, n.position.z)) + 0.12
	if not f["free"]:
		f["w"] += 1.5 * G * sin(float(f["a"]) + 0.08) / float(f["tall"]) * dt
		f["a"] += float(f["w"]) * dt
		if n.position.y > 1.0 and f["a"] > 0.9:       # high on a roof: it slides off and comes down in the air
			f["free"] = true
			f["v"] = away * 5.0 + Vector3.UP * 2.2      # clear of the eaves
		elif f["a"] > PI * 0.5 - 0.02:
			f["free"] = true
			f["v"] = Vector3.ZERO
	else:
		f["v"] += Vector3.DOWN * G * dt
		f["v"] *= 1.0 - 0.25 * dt
		n.position += f["v"] * dt
		f["a"] = move_toward(float(f["a"]), PI * 0.5, absf(f["w"]) * dt)
		if n.position.y <= ground:
			n.position.y = ground
			if not f["done"]:
				Sfx.at(n.position, "tplank")
				Bits3D.dirt(host.world, n.position + away * float(f["tall"]) * 0.6, 5, 0.7)
				falls.wrecks.append({"n": n, "pts": PackedVector3Array([n.position, n.position + away * float(f["tall"]) * 0.5, n.position + away * float(f["tall"]) * 0.9]), "k": "plank"})
			f["done"] = true
			f["v"] = (f["v"] as Vector3).slide(Vector3.UP) * (1.0 - 6.0 * dt)
	# the cloth's own plane turns until it lies on the ground
	var lie := smoothstep(0.5, PI * 0.5, f["a"])
	f["roll"] = move_toward(float(f["roll"]), lie, dt * 1.8)
	f["calm"] = move_toward(float(f["calm"]), 1.0 if f["done"] else 0.0, dt * 0.9)
	var up := Vector3.UP.slerp(away, clampf(float(f["a"]) / (PI * 0.5), 0.0, 1.0)) if f["a"] < 1.5 else away
	var side := away.cross(Vector3.UP).normalized().rotated(up.normalized(), float(f["turn"]) * (1.0 - float(f["roll"])))
	n.basis = Basis(side, up.normalized(), side.cross(up.normalized())).orthonormalized()
	(f["cloth"] as MultiMesh).set_instance_custom_data(0, Color(f["team"], 0.3, f["calm"], 0))

# ---------------------------------------------------------------- time

func tick(dt: float) -> void:
	for t in trees.duplicate():
		if not is_instance_valid(t["n"]) or (t["n"] as Node).is_queued_for_deletion():
			trees.erase(t)
			continue
		_grow_down(t, dt)
		_pose(t)
		t["leaf_t"] -= dt
		if t["crown"] and not t["down"] and t["leaf_t"] <= 0.0 and t["a"] > 0.15:      # they come off in the wind of the fall
			t["leaf_t"] = 0.16
			host.cover.leaves((t["n"] as Node3D).position + (t["n"] as Node3D).basis.y * float(t["tall"]) * rng.randf_range(0.5, 0.95), 6, 0.9, false, true)
		t["rest"] = float(t["rest"]) + dt if t["sag"] >= 1.0 and absf(t["w"]) < 0.01 and absf(t["v"]) < 0.02 else 0.0
		if t["rest"] > 0.5 or float(t["sag"]) >= 1.0 and absf(t["w"]) < 0.002:
			for c: ShaderMaterial in t["coats"]:
				c.set_shader_parameter("stir", 0.0)
			trees.erase(t)
	for f in flags.duplicate():
		if not is_instance_valid(f["n"]) or (f["n"] as Node).is_queued_for_deletion():
			flags.erase(f)
			continue
		_flag(f, dt)
		if f["done"] and f["calm"] >= 1.0 and f["roll"] >= 0.97 and (f["v"] as Vector3).length() < 0.05:
			flags.erase(f)
	for s in shaken.duplicate():
		if not is_instance_valid(s["n"]):
			shaken.erase(s)
			continue
		s["t"] += dt
		var k := clampf(1.0 - float(s["t"]) / float(s["for"]), 0.0, 1.0)
		var b := Basis(s["axis"], sin(float(s["t"]) * 24.0) * float(s["how"]) * k * k + float(s.get("stay", 0.0)) * (1.0 - k))
		var n: Node3D = s["n"]
		if s.has("about"):         # a part of the field itself: it turns about the tower's foot
			n.transform = Transform3D(b, s["at"] - b * (s["at"] as Vector3))
		else:
			n.transform = Transform3D(b, s["at"] + Vector3(0, -0.05 * minf(1.0, s["t"]), 0))
		if k <= 0.0:
			shaken.erase(s)
	for r in rafts.duplicate():
		_float(r, dt)
	_strike(dt)

## Every heavy piece is heard where it strikes, and the water answers.
func _strike(dt: float) -> void:
	_sound_t -= dt
	var now := {}
	for h in falls.heaps:
		for p: Array in h["parts"]:
			var b: RigidBody3D = p[0]
			if b.freeze:
				continue
			var v := b.linear_velocity
			var was: Vector3 = bodies.get(b, v)
			now[b] = v
			if (v - was).length() > 2.6 and was.y < -1.5:
				said["struck"] += 1
				if _sound_t <= 0.0:
					_sound_t = 0.07
					Sfx.at(b.global_position, "tplank" if h["k"] == "plank" else ("tthud" if b.mass > 55.0 else "tcrumble"))
	bodies = now
