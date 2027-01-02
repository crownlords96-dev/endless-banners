class_name TrojanMap
## The field of the Trojan Horse mode, after Yahya's Gemini picture (Jan 1 2027): the plain of
## Troy at sunset, a blue castle in the west (-x), a red one in the east (+x), the horse on a
## stone plaza between them and three roads to each gate. North (-z) is the sea.
## Everything still comes from tools/trojan_blender.py in squares, so the camera skips what it does
## not see: 22 fighters need the rest. This file knows the rules of the ground and dresses the pieces.

const DIR := "res://assets/3d/map/trojan/"
const HALF := Vector2(104.0, 56.0)          # where feet may go
const GATE_X := 88.0                        # the castle's front wall
const CASTLE_W := 17.0                      # half its width
const GATE_W := 4.6                         # half the gate's opening
const FACE := 0.75                          # half a wall's thickness
const BACK_X := 110.0
const TOWERS := [Vector2(-43, -15), Vector2(-43, 15), Vector2(43, -15), Vector2(43, 15)]
const TOP := 5.0
const TOP_R := 2.9                          # half the platform
const RAMP_W := 1.3
const RAMP_L := 8.5
const RUNES := TrojanLayout.RUNES
const RACKS := TrojanLayout.RACKS
const BLUE := Color("#2f6fd6")
const RED := Color("#c8382c")
## The solid parts of a castle as plain boxes: middle and size, for the eastern one; z on both sides unless 0.
const WALLS := [
	[Vector3(88, 3.5, 11.4), Vector3(1.5, 6.8, 13.0)],
	[Vector3(99, 3.5, 18), Vector3(22, 6.8, 1.5)],
	[Vector3(110, 3.5, 0), Vector3(1.5, 6.8, 35)],
	[Vector3(87.1, 4.3, 6.9), Vector3(3.0, 8.4, 3.0)],
	[Vector3(88.6, 5.4, 18), Vector3(4.7, 10.6, 4.7)],
	[Vector3(110, 6.4, 18), Vector3(4.7, 12.6, 4.7)],
	[Vector3(88, 8.5, 0), Vector3(2.2, 1.9, 9.0)],
]
const CELL := 34.0                           # the squares the grass is cut in
const GRASS_FAR := 78.0
const WADE := -0.5                           # the river's bed

## Round things nobody walks through: [Vector2, radius].
static var fallen := [false, false]   # the western and the eastern bridge lie in the water (trojan_ruin.gd)
static var down := [false, false, false, false]      # archers' towers that lie
static var lost: Array[Vector2] = []                 # racks that are broken
static var blocks: Array = []
## Edges of the road: key "a>b" -> PackedVector2Array from node a to node b.
static var roads := {}

static func side_x(team: int) -> float:
	return -1.0 if team == 0 else 1.0

# ---------------------------------------------------------------- roads

## Nodes: C the plaza, N and S the outer bends, J0/J1 where the roads meet again, H0/H1 home.
static func make_roads() -> void:
	roads.clear()
	_road("C", "N", _half("C>N", 1.0))
	_road("C", "S", _half("C>S", 1.0))
	for t in 2:
		var m := side_x(t)
		for n in ["C", "N", "S"]:
			_road(n, "J%d" % t, _half(n + ">J", m))
		_road("J%d" % t, "H%d" % t, PackedVector2Array([Vector2(m * 74, 0), Vector2(m * 99, 0)]))

## The winding roads are drawn once, in tools/trojan_blender.py; the west is the mirror of the east.
static func _half(k: String, m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var l: Array = TrojanLayout.ROADS[k]
	var n := l.size()
	for i in n - 1:
		for j in 3:                      # rounder than the corners it was written with
			var p: Vector2 = (l[i] as Vector2).cubic_interpolate(l[i + 1], l[maxi(i - 1, 0)], l[mini(i + 2, n - 1)], j / 3.0)
			out.append(Vector2(p.x * m, p.y))
	out.append(Vector2(l[n - 1].x * m, l[n - 1].y))
	return out

static func _road(a: String, b: String, line: PackedVector2Array) -> void:
	roads[a + ">" + b] = line
	var back := line.duplicate()
	back.reverse()
	roads[b + ">" + a] = back

## Where a driver of this team may go from a node: toward his castle, or away from it.
static func ways(node: String, team: int, back: bool) -> Array:
	var t := 1 - team if back else team
	if node == "C":
		return ["J%d" % t] if back else ["J%d" % t, "N", "S"]
	if node in ["N", "S"]:
		return ["J%d" % t]
	if node == "H%d" % (1 - t):
		return ["J%d" % (1 - t)]
	if back:
		return []                    # never into the enemy's castle
	return ["H%d" % t] if node == "J%d" % t else (["C", "N", "S"] if node == "J%d" % (1 - t) else [])

static func length(line: PackedVector2Array) -> float:
	var s := 0.0
	for i in line.size() - 1:
		s += line[i].distance_to(line[i + 1])
	return s

static func at(line: PackedVector2Array, d: float) -> Vector2:
	for i in line.size() - 1:
		var l := line[i].distance_to(line[i + 1])
		if d <= l:
			return line[i].lerp(line[i + 1], d / maxf(l, 0.001))
		d -= l
	return line[line.size() - 1]

## How far the horse still has to go to a team's castle, by the shortest road.
static func to_home(key: String, d: float, team: int) -> float:
	var a := key.get_slice(">", 0)
	var b := key.get_slice(">", 1)
	return minf(d + _node_home(a, team), length(roads[key]) - d + _node_home(b, team))

static func _node_home(n: String, team: int) -> float:
	var gate := length(roads["J0>H0"])
	var middle := length(roads["C>J0"])
	if n == "H%d" % team:
		return 0.0
	if n == "J%d" % team:
		return gate
	if n == "C":
		return middle + gate
	if n in ["N", "S"]:
		return minf(length(roads["C>" + n]) + middle, length(roads[n + ">J0"])) + gate
	return middle * 2.0 + gate * (1.0 if n == "J%d" % (1 - team) else 2.0)

# ---------------------------------------------------------------- feet

## The ramp of a tower runs from its plaza side outward, away from the middle road.
static func ramp_dir(i: int) -> Vector2:
	return Vector2(-signf(TOWERS[i].x), 0)

static func ramp_foot(i: int) -> Vector2:
	return TOWERS[i] + ramp_dir(i) * (TOP_R + RAMP_L + 0.8)

static func height(p: Vector2) -> float:
	for i in TOWERS.size():
		if down[i]:
			continue
		var q: Vector2 = p - TOWERS[i]
		if absf(q.x) > 14.0 or absf(q.y) > 4.0:
			continue
		if absf(q.x) <= TOP_R and absf(q.y) <= TOP_R:
			return TOP
		var along := q.dot(ramp_dir(i)) - TOP_R
		if absf(q.y) <= RAMP_W and along >= 0.0 and along <= RAMP_L:
			return TOP * (1.0 - along / RAMP_L)
	return 0.0

static func in_castle(p: Vector2) -> int:
	if absf(p.y) < CASTLE_W and absf(p.x) > GATE_X:
		return 0 if p.x < 0 else 1
	return -1

static func in_river(p: Vector2) -> bool:
	if p.y < 9.0 or absf(p.x) > 62.0 or p.length() < 13.2:
		return false
	var line := TrojanLayout.RIVER
	var here := p
	p.x = absf(p.x)
	for i in line.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < 2.1:
			return not on_bridge(here)
	return false

static func on_bridge(p: Vector2) -> bool:
	return not fallen[int(p.x > 0.0)] and Vector2(absf(p.x), p.y).distance_to(TrojanLayout.BRIDGE) < 5.2

## A step from a to b for a fighter of this team: walls, towers, trees. His castle's gate opens
## for him; the enemy's never does (Yahya, Jan 1 2027).
static func step(a: Vector2, b: Vector2, y: float, team: int, r := 0.6) -> Vector2:
	b.x = clampf(b.x, -HALF.x, HALF.x)
	b.y = clampf(b.y, -HALF.y, HALF.y)
	for c: Array in blocks:
		var d: Vector2 = b - c[0]
		var need: float = c[1] + r
		if d.length_squared() < need * need:
			b = c[0] + (d.normalized() if d.length() > 0.01 else Vector2.RIGHT) * need
	b = b.clamp(-HALF, HALF)           # a tree at the edge does not send him over it
	# towers: only the ramp leads up
	if height(b) - y > 0.75:
		if height(Vector2(b.x, a.y)) - y <= 0.75:
			b = Vector2(b.x, a.y)
		elif height(Vector2(a.x, b.y)) - y <= 0.75:
			b = Vector2(a.x, b.y)
		else:
			b = a
	# the walls are FACE thick on both sides of their line, and he keeps his whole body (r) off them
	var front := GATE_X - FACE - r
	for t in 2:
		var m := side_x(t)
		var x := b.x * m
		var was := a.x * m
		if x < front:
			continue
		var wide := CASTLE_W + 1.0 + FACE + r
		if t != team:
			# outside: push him back out of the walls
			if absf(b.y) < wide:
				if was <= GATE_X - 0.9:
					x = minf(x, front)
				elif absf(a.y) >= CASTLE_W + 1.0:
					b.y = signf(a.y) * wide
				else:
					x = minf(x, front)
		else:
			var inside := was > GATE_X and absf(a.y) < CASTLE_W
			if inside:
				b.y = clampf(b.y, -CASTLE_W + 1.2, CASTLE_W - 1.2)
				if x < GATE_X + FACE + r and absf(b.y) > GATE_W - r:
					if absf(a.y) < GATE_W - 0.3:
						b.y = clampf(b.y, -GATE_W + r, GATE_W - r)
					else:
						x = GATE_X + FACE + r
			elif absf(b.y) < wide and absf(b.y) > GATE_W - r:
				if was <= GATE_X - 0.9:
					x = minf(x, front)
				elif absf(a.y) < GATE_W - 0.3:
					b.y = clampf(b.y, -GATE_W + r, GATE_W - r)
				else:
					b.y = signf(a.y) * wide
		b.x = x * m
	return b

## How far he may throw himself that way: to the first wall, rock or tree, the edge of the field or of a platform,
## the closed gate. His body needs more room then than on his feet.
static func room(p: Vector2, way: Vector2, y: float, team: int, most: float, open := 1.0, r := 1.25) -> float:
	var high := y > 0.6 and not in_river(p)
	if high and y < TOP - 0.3:
		return 0.0                     # on the stairs
	var at := p
	var got := 0.0
	while got < most:
		var s := minf(0.25, most - got)
		if s < 0.02:
			break
		var want := at + way * s
		if high and height(want + way * 0.35) < TOP - 0.1:
			break
		if open < 0.8 and absf(want.x) > GATE_X - 2.0 and absf(p.x) < GATE_X and absf(want.y) < CASTLE_W + 2.0:
			break
		var to := step(at, want, y, team, r)
		if (to - at).dot(way) < s * 0.6:
			break
		at = to
		got += s
	return got

## How much of the way from his shoulder to the camera is free of castle walls (1: all of it).
static func sight(from: Vector3, to: Vector3) -> float:
	if absf(to.x) < GATE_X - 4.0 and absf(from.x) < GATE_X - 4.0:
		return 1.0
	var best := 1.0
	var long := from.distance_to(to)
	for w: Array in WALLS:
		var mid: Vector3 = w[0]
		var half: Vector3 = (w[1] as Vector3) * 0.5 + Vector3.ONE * 0.25
		mid.x *= signf(from.x)
		for z in ([1.0, -1.0] if mid.z != 0.0 else [1.0]):
			var box := AABB(Vector3(mid.x, mid.y, mid.z * z) - half, half * 2.0)
			if box.has_point(from):
				continue
			var hit = box.intersects_segment(from, to)
			if hit != null:
				best = minf(best, from.distance_to(hit) / maxf(0.01, long))
	return best

# ---------------------------------------------------------------- building

## Many small shapes, one mesh: a surface for every material.
class Melt:
	var tools := {}
	var mats := {}
	func put(mat: Material, mesh: Mesh, pos: Vector3, size := Vector3.ONE, rot := Vector3.ZERO) -> void:
		var id := mat.get_instance_id()
		if not tools.has(id):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[id] = st
			mats[id] = mat
		(tools[id] as SurfaceTool).append_from(mesh, 0, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))
	func done(into: Node3D, shadow := true) -> MeshInstance3D:
		var out := ArrayMesh.new()
		for id in tools:
			(tools[id] as SurfaceTool).commit(out)
			out.surface_set_material(out.get_surface_count() - 1, mats[id])
		var mi := MeshInstance3D.new()
		mi.mesh = out
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(mi)
		return mi

static func build(world: Node3D) -> Dictionary:
	blocks.clear()
	fallen = [false, false]
	down = [false, false, false, false]
	lost.clear()
	make_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	_sky(world)
	_ground(world)
	var gates := []
	for t in 2:
		var at := Node3D.new()           # a door looks to the field; the game slides it up
		at.position.x = side_x(t) * GATE_X
		at.rotation.y = PI if t == 0 else 0.0
		world.add_child(at)
		var door := piece("door_blue" if t == 0 else "door_red")
		at.add_child(door)
		gates.append(door)
	var runes := []
	for p: Vector2 in RUNES:
		runes.append(_rune(world, p))
	var racks := []
	for p: Vector2 in RACKS:
		racks.append(_rack(world, p))
	_hide_behind(world)
	_scatter(world, rng, 1700, "green")
	_scatter(world, rng, 5200, "straw")
	_scatter(world, rng, 1500, "poppy")
	_scatter(world, rng, 620, "daisy")
	return {"gates": gates, "runes": runes, "racks": racks}

## What is solid enough to hide the rest: the walls of both castles, the gate left open
## (its grate is seen through). Plain
## boxes, a little thinner than the stone, so the phone's own check costs next to nothing.
static func _hide_behind(world: Node3D) -> void:
	fronts = []
	for t in 2:
		var m := side_x(t)
		for b: Array in WALLS:
			for z: float in ([1.0, -1.0] if (b[0] as Vector3).z != 0.0 else [1.0]):
				var o := OccluderInstance3D.new()
				var box := BoxOccluder3D.new()
				box.size = b[1]
				o.occluder = box
				o.position = Vector3(m * (b[0] as Vector3).x, (b[0] as Vector3).y, z * (b[0] as Vector3).z)
				world.add_child(o)
				if (b[0] as Vector3).x < GATE_X + 1.0:
					fronts.append(o)
static var fronts: Array[OccluderInstance3D] = []

## Many of one piece in one draw.
static func crowd_of(what: String, at: Array[Transform3D], into: Node3D) -> MultiMesh:
	var n := piece(what, true)
	var mm := MultiMesh.new()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m.mesh.duplicate()
		for i in mm.mesh.get_surface_count():
			mm.mesh.surface_set_material(i, m.get_active_material(i))
		var own := m.transform
		var p := m.get_parent()
		while p != null and p != n and p is Node3D:
			own = (p as Node3D).transform * own
			p = p.get_parent()
		mm.instance_count = at.size()
		for i in at.size():
			mm.set_instance_transform(i, at[i] * own)
		break
	n.free()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	into.add_child(mi)
	return mm

## Small things are not worth drawing from across the field.
static func far_off(n: Node, metres: float) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false) + ([n] if n is GeometryInstance3D else []):
		g.visibility_range_end = metres
		g.visibility_range_end_margin = 3.0

const EVENING := [0.45, 0.75]
static func _sky(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#f0b070")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b9b4bd")
	env.ambient_light_energy = 0.66
	env.fog_enabled = true
	env.fog_light_color = Color("#eeb678")
	env.fog_density = 0.0019
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	world.set_meta("env", env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, 152, 0)      # low over the sea
	sun.light_color = Color("#ffcf92")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.0
	world.add_child(sun)
	world.set_meta("sun", sun)
	# the sky's own gold on what turns from the sun: without it the western gate stands in the dark
	var glow := DirectionalLight3D.new()
	glow.rotation_degrees = Vector3(-22, -62, 0)
	glow.light_color = Color("#ffc890")
	glow.light_energy = 0.34
	world.add_child(glow)
	# each castle's own share of the evening: it falls on its front, as in Yahya's picture of the gate, and on
	# nothing else, for the two fronts look at each other and no one sun could light them both
	var faces := []
	for t in 2:
		var face := DirectionalLight3D.new()
		face.rotation_degrees = Vector3(-30, 68 if t == 0 else -68, 0)
		face.light_color = Color("#ffcf96")
		face.light_energy = EVENING[t]
		face.light_cull_mask = 2 << t
		world.add_child(face)
		faces.append(face)
	world.set_meta("faces", faces)
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 330.0
	ball.height = 660.0
	ball.radial_segments = 32
	ball.rings = 16
	dome.mesh = ball
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform sampler2D puff : source_color, repeat_enable, filter_linear_mipmap;
uniform float late = 0.0;    // 1: the last two minutes, the sun on the sea's edge
varying vec3 d;
void vertex() { d = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(d);
	float s = distance(n, normalize(vec3(0.16, mix(0.085, 0.030, late), -1.0)));
	// the evening of Yahya's two pictures (tools/trojan_art.py), half the round, laid twice; east and west
	// carry the field's own clouds
	float q = fract((2.46 - atan(n.x, n.z)) / 3.14159265);
	float up = clamp(degrees(asin(clamp(n.y, -1.0, 1.0))) / 36.0, 0.0, 0.995);
	vec3 art = textureLod(puff, vec2(q, 1.0 - up), 0.0).rgb;
	art = mix(art, vec3(0.10, 0.13, 0.24), smoothstep(0.55, 0.95, n.y));
	art *= mix(vec3(1.0), vec3(0.62, 0.43, 0.64), late);
	vec3 c = art + vec3(0.42, mix(0.25, 0.12, late), 0.06) * exp(-s * 5.0) * 0.4;
	c = mix(c, mix(vec3(1.0, 0.97, 0.82), vec3(1.0, 0.72, 0.42), late), smoothstep(0.062, 0.050, s));
	ALBEDO = c;
}"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("puff", load(DIR + "sky.jpg"))
	dome.material_override = sm
	world.set_meta("dome", sm)
	world.add_child(dome)

static var _painted := {}

## The surfaces of the Blender pieces, by the name they carry: colour is painted on their corners,
## a brush grain goes over it. `still` pieces take the grain from their place in the world.
## How many metres of wall one picture covers, wide and high.
const SHEET := {"wall": Vector2(12.1, 7.2), "plaster": Vector2(4.4, 3.5), "worn": Vector2(4.1, 3.4), "block": Vector2(2.7, 2.15), "foot": Vector2(3.0, 2.6),
	"boulder": Vector2(4.6, 3.5), "wet": Vector2(1.9, 1.6), "marble": Vector2(2.9, 2.3), "ruin": Vector2(3.6, 3.0), "carve": Vector2(3.4, 2.8), "split": Vector2(1.5, 1.5)}

static func paint(what: String, still: bool) -> Material:
	var k := what + str(still)
	if _painted.has(k):
		return _painted[k]
	if what in ["ground", "far"]:
		_painted[k] = _soil(what == "far")
		return _painted[k]
	if what == "stones":
		_painted[k] = _stones()
		return _painted[k]
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	match what:
		"wood":
			m.albedo_texture = load(DIR + "wood.jpg")
			m.albedo_color = Color(1.12, 1.12, 1.12)
		"tile", "tile_blue":
			m.albedo_texture = load(DIR + what + ".jpg")
			m.albedo_color = Color(1.12, 1.12, 1.12)
		"wall", "plaster", "worn", "block", "foot", "boulder", "wet", "marble", "ruin", "carve":      # his castle and stone sheets, laid on from three sides
			m.albedo_texture = load(DIR + what + ".jpg")
			m.albedo_color = Color(0.90, 0.92, 0.95) if what in ["boulder", "carve"] else Color(1.14, 1.14, 1.14)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = still
			var size: Vector2 = SHEET[what]      # "wall" runs once from the ground to the battlements
			m.uv1_scale = Vector3(1.0 / size.x, 1.0 / size.y, 1.0 / size.x)
			m.uv1_triplanar_sharpness = 8.0
		"plank":                            # his oak boards
			m.albedo_texture = load(DIR + "board.jpg")
			m.albedo_color = Color(1.05, 1.18, 1.34)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = still
			m.uv1_scale = Vector3.ONE * 0.42
			m.uv1_triplanar_sharpness = 8.0
		"paint":
			m.albedo_texture = load(DIR + "stone.jpg")
			m.albedo_color = Color(1.12, 1.12, 1.12)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = still
			m.uv1_scale = Vector3.ONE * 0.45
		"leaf":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(1.35, 1.35, 1.35)
			m.albedo_texture = load(DIR + "leaves.jpg")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = still
			m.uv1_scale = Vector3.ONE * 0.62
			if still:                # a crown between the lens and the hero is thinned out
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m.distance_fade_min_distance = 2.2
				m.distance_fade_max_distance = 4.6
	_painted[k] = m
	return m

## The stones out in the field, every sheet in one material: a face says by its u which one it wears
## (KINDS in tools/trojan_blender.py, the same order), so a stretch of field is one draw and not six.
const KINDS := ["stone", "boulder", "wet", "marble", "ruin", "carve", "split"]

static func _stones() -> ShaderMaterial:
	var all: Array[Image] = []
	for t: String in KINDS:
		var im := (load(DIR + t + ".jpg") as Texture2D).get_image()
		if im == null or im.is_empty():
			im = Image.create(512, 512, false, Image.FORMAT_RGB8)
		im.convert(Image.FORMAT_RGB8)
		im.clear_mipmaps()
		im.resize(512, 512)
		im.generate_mipmaps()
		all.append(im)
	var art := Texture2DArray.new()
	art.create_from_images(all)
	var size := PackedVector2Array([Vector2.ONE * 0.45])
	for t: String in KINDS.slice(1):
		size.append(Vector2.ONE / SHEET[t])
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode specular_disabled;
uniform sampler2DArray art : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 size[7];
const float TONE[7] = float[7](1.12, 0.92, 1.14, 1.14, 1.14, 0.92, 0.86);
varying vec3 w;
varying vec3 n;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	int k = clamp(int(UV.x * 8.0), 0, 6);
	float l = float(k);
	vec2 z = size[k];
	vec3 b = pow(abs(normalize(n)), vec3(k == 0 ? 2.0 : 8.0));
	b /= b.x + b.y + b.z;
	vec3 p = w * vec3(1.0, -1.0, 1.0);
	vec3 c = texture(art, vec3(p.zy * z, l)).rgb * b.x + texture(art, vec3(p.xz * z * vec2(1.0, -1.0), l)).rgb * b.y + texture(art, vec3(p.xy * z, l)).rgb * b.z;
	ALBEDO = c * COLOR.rgb * TONE[k];
	ROUGHNESS = 1.0;
}"
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("art", art)
	m.set_shader_parameter("size", size)
	return m

## The ground, laid with the materials of Yahya's sheet: meadow, straw and bare earth, each where
## ground_mask.png says (tools/trojan_ground.py), the edges between them broken up by their own light and
## dark. Every grass is laid twice, turned and larger the second time, so no tile is seen from a tower.
## The plaza's stones are reckoned here and stay sharp under the feet. `far`: the hills round the field.
static func _soil(far: bool) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D straw : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pave : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bed : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_disable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
const float JOINTS[4] = float[4](0.006, 0.264, 0.527, 0.795);
float wave(vec2 p) { return 0.5 + 0.25 * sin(p.x * 0.31 + 2.0 * sin(p.y * 0.17)) + 0.25 * sin(p.y * 0.27 + 2.0 * sin(p.x * 0.13 + 1.0)); }
float bright(vec3 c) { return dot(c, vec3(0.4, 0.5, 0.1)); }
void fragment() {
	vec2 p = w.xz;
	vec2 q = mat2(vec2(0.78, 0.62), vec2(-0.62, 0.78)) * p;
	float v = wave(p * 1.7);
	FARCODE
	ROUGHNESS = 1.0;
}".replace("FARCODE", "vec3 a = mix(texture(grass, q / 9.0).rgb, texture(grass, p / 21.0).rgb, 0.5);
	vec3 b = mix(texture(straw, q / 11.0).rgb, texture(straw, p / 27.0).rgb, 0.5);
	float k = smoothstep(0.15, 0.75, wave(p * 0.35) * 0.55 + wave(q * 0.9) * 0.3 + 0.12);
	ALBEDO = mix(a * vec3(1.15, 1.15, 1.0), b, k) * mix(vec3(1.0), COLOR.rgb * 1.7, 0.5) * vec3(0.53, 0.62, 0.74);" if far else "vec4 m = texture(mask, UV);
	vec3 a = mix(texture(grass, p / 3.4).rgb, texture(grass, q / 5.9).rgb, smoothstep(0.3, 0.7, v));
	vec3 b = mix(texture(straw, q / 3.7).rgb, texture(straw, p / 6.3).rgb, smoothstep(0.3, 0.7, 1.0 - v));
	vec3 d = texture(dirt, q / 4.3).rgb;
	float la = bright(a);
	float k = smoothstep(0.36, 0.64, m.r + (bright(b) - 0.30) * 0.9 - (la - 0.2) * 0.9);
	vec3 c = mix(a * vec3(1.26, 1.22, 0.95), b * vec3(1.20, 1.14, 1.0), k);
	float e = smoothstep(0.47, 0.64, m.g + (0.22 - la) * (1.0 - m.g) * 1.5);
	c = mix(c * mix(1.0, 0.88, smoothstep(0.1, 0.45, m.g)), d * vec3(1.44, 1.46, 1.32), e);
	vec2 px = dFdx(p), py = dFdy(p);
	if (m.b > 0.004) {
		vec2 o = p / 7.5 + vec2(0.05 * sin(p.y * 0.21), 0.0);
		vec3 shore = p.y < -42.0 ? textureGrad(sand, o, px / 7.5, py / 7.5).rgb : textureGrad(bed, q / 2.9, mat2(vec2(0.78, 0.62), vec2(-0.62, 0.78)) * px / 2.9, mat2(vec2(0.78, 0.62), vec2(-0.62, 0.78)) * py / 2.9).rgb * 1.5;
		c = mix(c, shore * (p.y < -42.0 ? vec3(1.12, 1.10, 0.98) : vec3(1.0)), smoothstep(0.25, 0.75, m.b + (bright(shore) - 0.35) * 0.5 * (1.0 - m.b)));
	}
	c *= m.a * vec3(0.68, 0.70, 0.80);
	float r = length(p);
	if (r < 13.3) {
		float ring = floor(r / 1.08);      // one course of his paving to a ring; the joints hide where the courses change
		float n = max(1.0, floor(6.2831853 * (ring + 0.5) * 1.08 / 7.2 + 0.5));
		float turn = (atan(p.y, p.x) / 6.2831853 + 0.5) * n + fract(sin(ring * 12.9) * 43.7);
		float row = mod(ring, 3.0);
		float y = r / 1.08 - ring;
		vec2 at = vec2(turn, mix(JOINTS[int(row)], JOINTS[int(row) + 1], y));
		vec2 out_ = p / max(r, 0.3), side = vec2(-out_.y, out_.x);
		mat2 to = mat2(vec2(side.x / 7.2, out_.x / 4.3), vec2(side.y / 7.2, out_.y / 4.3));
		vec3 st = textureGrad(pave, at, to * px, to * py).rgb * mix(0.92, 1.06, fract(sin(ring * 91.7) * 437.5)) * mix(vec3(1.0), vec3(1.05, 0.99, 0.90), v);
		c = mix(st * vec3(0.88, 0.86, 0.92) * mix(0.9, 1.0, m.a) * (1.0 - 0.35 * smoothstep(12.5, 12.96, r)), c, smoothstep(12.9, 13.1, r + (la - 0.2) * 0.3));
	}
	ALBEDO = c * COLOR.rgb;")
	var m := ShaderMaterial.new()
	m.shader = s
	for t in (["grass", "straw", "dirt"] if far else ["grass", "straw", "dirt", "pave", "bed", "sand"]):
		m.set_shader_parameter(t, load(DIR + t + ".jpg"))
	if not far:
		m.set_shader_parameter("mask", load(DIR + "ground_mask.png"))
	return m

## One piece from tools/trojan_blender.py, dressed.
static func piece(what: String, still := false) -> Node3D:
	# the field is its own in every match: what was broken in the last one stands again
	var n: Node3D = (ResourceLoader.load(DIR + "field.scn", "", ResourceLoader.CACHE_MODE_IGNORE) if what == "field" else load(DIR + what + ".glb")).instantiate()
	n.name = what
	for c: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in c.mesh.get_surface_count():
			c.set_surface_override_material(i, paint(c.mesh.surface_get_material(i).resource_name, still))
		if String(c.name).begins_with("land") or String(c.name).begins_with("sea"):
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif still and absf(c.get_aabb().get_center().x) > 83.0:
			c.layers = 1 | (2 if c.get_aabb().get_center().x < 0.0 else 4)
	return n

static func _ground(world: Node3D) -> void:
	world.add_child(piece("field", true))
	for b: Vector3 in TrojanLayout.BLOCKS:
		blocks.append([Vector2(b.x, b.y), b.z])

static func _scatter(world: Node3D, rng: RandomNumberGenerator, n: int, kind: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var poppy := kind == "poppy"
	if kind == "daisy":
		# a low cushion of leaves with small white and yellow heads
		for i in 9:
			var a := TAU * i / 9.0 + 0.3 * (i % 2)
			var o := Vector3(cos(a), 0, sin(a))
			var w := Vector3(-sin(a), 0, cos(a)) * 0.07
			var g := Color(0.20, 0.31, 0.07) if i % 2 else Color(0.30, 0.42, 0.11)
			st.set_normal(Vector3.UP)
			st.set_color(g * 0.5)
			st.add_vertex(o * 0.04)
			st.set_color(g)
			st.add_vertex(o * 0.2 + w + Vector3(0, 0.13, 0))
			st.add_vertex(o * 0.34 + Vector3(0, 0.07 + 0.06 * (i % 3), 0))
			st.set_color(g * 0.5)
			st.add_vertex(o * 0.04)
			st.set_color(g)
			st.add_vertex(o * 0.34 + Vector3(0, 0.07 + 0.06 * (i % 3), 0))
			st.add_vertex(o * 0.2 - w + Vector3(0, 0.13, 0))
		for i in 7:
			var a := i * 2.4
			var c := Vector3(cos(a) * 0.05 * (i + 1) * 0.8, 0.22 + 0.05 * (i % 3), sin(a) * 0.05 * (i + 1) * 0.8)
			var col := Color(0.86, 0.83, 0.70) if i % 3 else Color(0.90, 0.58, 0.10)
			for k in 4:
				var b := TAU * k / 4.0 + i
				st.set_color(Color(0.75, 0.42, 0.05))
				st.add_vertex(c)
				st.set_color(col)
				st.add_vertex(c + Vector3(cos(b - 0.6) * 0.05, 0.015, sin(b - 0.6) * 0.05))
				st.add_vertex(c + Vector3(cos(b + 0.6) * 0.05, 0.015, sin(b + 0.6) * 0.05))
	elif poppy:
		# a stalk, four cupped petals, a dark heart
		for f in 3:
			var turn := Vector3(cos(f * 2.1), 0, sin(f * 2.1))
			var o := Vector3(turn.x, 0, turn.z) * 0.13 * f
			var top := o + Vector3(turn.z * 0.06, 0.4 + 0.07 * f, 0)
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.2, 0.3, 0.08))
			for v in [o - turn * 0.012, o + turn * 0.012, top]:
				st.add_vertex(v)
			for i in 4:
				var a := TAU * i / 4.0 + f
				var l := top + Vector3(cos(a - 0.75) * 0.085, 0.05, sin(a - 0.75) * 0.085)
				var r := top + Vector3(cos(a + 0.75) * 0.085, 0.05, sin(a + 0.75) * 0.085)
				st.set_color(Color(0.06, 0.01, 0.02))
				st.add_vertex(top)
				st.set_color(Color(0.85, 0.05, 0.03) if i % 2 else Color(0.62, 0.03, 0.03))
				st.add_vertex(l)
				st.add_vertex(r)
	else:
		# blades that arch over: a broad foot in the shade, a lit tip
		var green := kind == "green"
		var blades := 10 if green else 7
		for i in blades:
			var a := TAU * i / blades + 0.5 * (i % 3)
			var o := Vector3(cos(a), 0, sin(a))
			var w := Vector3(-sin(a), 0, cos(a)) * (0.032 if green else 0.026)
			var tall := (0.42 + 0.16 * (i * 7 % 4)) if green else (0.26 + 0.09 * (i * 5 % 3))
			var out := (0.16 + 0.09 * (i % 3)) if green else 0.22
			var p0 := o * (0.05 if green else 0.14)
			var p1 := p0 + o * out * 0.4 + Vector3(0, tall * 0.62, 0)
			var p2 := p0 + o * out * 1.15 + Vector3(0, tall, 0)
			st.set_normal((Vector3.UP * 2.0 + o * 0.4).normalized())
			for v: Array in [[p0 - w, 0.38], [p0 + w, 0.38], [p1 + w * 0.8, 0.85], [p0 - w, 0.38], [p1 + w * 0.8, 0.85], [p1 - w * 0.8, 0.85], [p1 - w * 0.8, 0.85], [p1 + w * 0.8, 0.85], [p2, 1.25]]:
				st.set_color(Color(v[1], v[1], v[1]))
				st.add_vertex(v[0])
	var at: Array[Transform3D] = []
	var tries := 0
	var soil := (load(DIR + "ground_mask.png") as Texture2D).get_image()
	if soil.is_compressed():
		soil.decompress()
	while at.size() < n and tries < n * 12:
		tries += 1
		var p := Vector2(rng.randf_range(-100, 100), rng.randf_range(-50, 60))
		if absf(p.x) > GATE_X - 3 and absf(p.y) < CASTLE_W + 4:
			continue
		if p.length() < 15 or near_road(p) < 5.0 or in_river(p) or on_bridge(p):
			continue
		if blocks.any(func(b: Array) -> bool: return p.distance_to(b[0]) < float(b[1]) + 0.3) or RUNES.any(func(c: Vector2) -> bool: return p.distance_to(c) < 3.6):
			continue
		# nothing grows on trodden earth (the ground picture covers x -150..150, z -64..88)
		if soil.get_pixel(int((p.x + 150.0) / 300.0 * soil.get_width()), int((p.y + 64.0) / 152.0 * soil.get_height())).g > 0.4:
			continue
		if poppy and sin(p.x * 0.21) * sin(p.y * 0.27 + 1.0) < 0.42 or kind == "daisy" and sin(p.x * 0.33 + 2.0) * sin(p.y * 0.29) < 0.45:
			continue
		if kind == "straw" and sin(p.x * 0.17) + sin(p.y * 0.23 + 2.0) + rng.randf() < -0.1:
			continue
		at.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.5)), Vector3(p.x, 0, p.y)))
	var mesh := st.commit()
	# the wind walks over the field in waves and bends what grows
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 1.0;
varying vec3 hue;
void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	float gust = sin(TIME * 1.1 - at.x * 0.16 - at.y * 0.07) * 0.6 + sin(TIME * 2.9 + at.x * 0.9 + at.y * 1.3) * 0.3;
	hue = mix(vec3(0.80, 0.90, 0.8), vec3(1.20, 1.05, 1.0), fract(at.x * 3.7 + at.y * 5.3));
	vec3 w = sway * vec3(0.20, 0.0, 0.07) * (0.5 + gust) * VERTEX.y * VERTEX.y * 2.2;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * w;
}
void fragment() { ALBEDO = tint.rgb * COLOR.rgb * hue; ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(hue.r - 1.0, 1.0, 0.25, 0.0)).xyz); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", {"green": Color("#9aa443"), "straw": Color("#d9b35c")}.get(kind, Color.WHITE))
	m.set_shader_parameter("sway", 0.35 if kind == "daisy" else 1.0)
	# cut in squares: one behind the camera, or too far to be told from the ground, is not drawn
	var cells := {}
	for x in at:
		cells.get_or_add(Vector2i((Vector2(x.origin.x, x.origin.z) / CELL).floor()), []).append(x)
	for c: Vector2i in cells:
		var mid := Vector3((c.x + 0.5) * CELL, 0, (c.y + 0.5) * CELL)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = (cells[c] as Array).size()
		for i in mm.instance_count:
			var x: Transform3D = cells[c][i]
			x.origin -= mid
			mm.set_instance_transform(i, x)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = GRASS_FAR if kind == "green" else 52.0      # the small things are lost in the ground sooner
		mi.visibility_range_end_margin = 4.0
		world.add_child(mi)

static func near_road(p: Vector2) -> float:
	var best := 999.0
	for k in ["C>N", "C>S", "C>J0", "C>J1", "N>J0", "N>J1", "S>J0", "S>J1", "J0>H0", "J1>H1"]:
		var line: PackedVector2Array = roads[k]
		for i in range(0, line.size() - 1):
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return best

## A circle that gives the skill back: a ring of carved stone, a light that rises when it is ready.
static func _sign_look(glow: bool) -> ShaderMaterial:
	var k := "sign" + str(glow)
	if _painted.has(k):
		return _painted[k]
	var s := Shader.new()
	s.code = ("shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D sign : repeat_disable, filter_linear_mipmap_anisotropic;
void fragment() {
	float s = texture(sign, UV).r;
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float run = pow(0.5 + 0.5 * cos(atan(p.y, p.x) * 2.0 - TIME * 1.4), 6.0) * smoothstep(0.66, 0.74, r);
	float beat = 0.82 + 0.18 * sin(TIME * 2.2);
	ALBEDO = (vec3(0.0, 0.74, 0.60) * s * (beat + run) + vec3(0.22, 0.42, 0.40) * smoothstep(0.55, 1.0, s) * (0.55 * beat + run * 0.6)) * (1.0 - smoothstep(0.97, 1.0, r));
}" if glow else "shader_type spatial;
render_mode specular_disabled;
uniform sampler2D sign : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
float cut(vec2 uv) { return smoothstep(0.30, 0.80, texture(sign, uv).r); }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	if (r > 0.995) discard;
	float g = cut(UV);
	vec2 d = vec2(cut(UV + vec2(0.004, 0.0)) - cut(UV - vec2(0.004, 0.0)), cut(UV + vec2(0.0, 0.004)) - cut(UV - vec2(0.0, 0.004)));
	ALBEDO = texture(stone, UV * 1.9).rgb * vec3(0.60, 0.68, 0.74) * mix(1.0, 0.34, g) * (1.0 - 0.45 * dot(d, vec2(0.7, 0.7)));
	NORMAL = normalize((VIEW_MATRIX * vec4(d.x * 0.7, 1.0, d.y * 0.7, 0.0)).xyz);
	ROUGHNESS = 1.0;
}")
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("sign", load(DIR + "sign.jpg"))
	if not glow:
		m.set_shader_parameter("stone", load(DIR + "carve.jpg"))
	_painted[k] = m
	return m

static func _rune(world: Node3D, p: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.y)
	world.add_child(root)
	var lit := Node3D.new()
	root.add_child(lit)
	# Yahya's sign (Jan 2 2027): cut in the stone always, and filled with light when the circle is ready
	var face := PlaneMesh.new()
	face.size = Vector2(6.1, 6.1)
	for k in 2:
		var m := MeshInstance3D.new()
		m.mesh = face
		m.position.y = 0.112 + 0.012 * k
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = _sign_look(k == 1)
		(lit if k == 1 else root).add_child(m)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.35
	cm.bottom_radius = 2.35
	cm.height = 9.0
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	beam.position.y = 4.6
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bs := Shader.new()
	bs.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float k = 1.0 - UV.y * 2.0;
	float s = 0.6 + 0.4 * sin(UV.x * 62.8 + TIME * 1.5);
	ALBEDO = vec3(0.1, 0.9, 0.65) * s;
	ALPHA = clamp(pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.0) * 0.26, 0.0, 1.0);
}"
	var bm := ShaderMaterial.new()
	bm.shader = bs
	beam.material_override = bm
	lit.add_child(beam)
	lit.visible = false
	return {"at": p, "node": root, "lit": lit}

static func spear() -> Node3D:
	return piece("spear")

static func _rack(world: Node3D, p: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.y)
	world.add_child(root)
	blocks.append([p, 0.9])
	var at: Array[Transform3D] = []
	for i in 4:
		at.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), Vector3(-0.95 + i * 0.63, 1.45, 0.16)))
	var spears := crowd_of("spear", at, root)      # the four in one draw; the last is taken first
	far_off(root, 70.0)
	return {"at": p, "node": root, "spears": spears, "left": 4, "t": 0.0}
