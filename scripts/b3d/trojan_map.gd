class_name TrojanMap
## The field of the Trojan Horse mode, after Yahya's Gemini picture (Jan 1 2027): the plain of
## Troy at sunset, a blue castle in the west (-x), a red one in the east (+x), the horse on a
## stone plaza between them and three roads to each gate. North (-z) is the sea.
## Everything still is melted into a few meshes, one surface a colour: 22 fighters need the rest.

const DIR := "res://assets/3d/map/trojan/"
const HALF := Vector2(104.0, 56.0)          # where feet may go
const GATE_X := 88.0                        # the castle's front wall
const CASTLE_W := 17.0                      # half its width
const GATE_W := 4.6                         # half the gate's opening
const BACK_X := 110.0
const TOWERS := [Vector2(-43, -15), Vector2(-43, 15), Vector2(43, -15), Vector2(43, 15)]
const TOP := 5.0
const TOP_R := 2.9                          # half the platform
const RAMP_W := 1.3
const RAMP_L := 8.5
const RUNES := [Vector2(-25, -43), Vector2(25, -43), Vector2(-25, 45), Vector2(25, 45)]
const RACKS := [Vector2(-82, -11), Vector2(-82, 11), Vector2(82, -11), Vector2(82, 11), Vector2(13.5, 21), Vector2(-13.5, -21)]
const BLUE := Color("#2f6fd6")
const RED := Color("#c8382c")
const RIVER := [[Vector2(-9, 10), Vector2(-17, 17), Vector2(-24, 21), Vector2(-27, 28), Vector2(-33, 36), Vector2(-44, 44), Vector2(-56, 64)],
	[Vector2(9, 10), Vector2(17, 17), Vector2(24, 21), Vector2(27, 28), Vector2(33, 36), Vector2(44, 44), Vector2(56, 64)]]

## Round things nobody walks through: [Vector2, radius].
static var blocks: Array = []
## Edges of the road: key "a>b" -> PackedVector2Array from node a to node b.
static var roads := {}

static func side_x(team: int) -> float:
	return -1.0 if team == 0 else 1.0

# ---------------------------------------------------------------- roads

static func _bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 41:
		out.append(a.bezier_interpolate(b, c, d, i / 40.0))
	return out

## Nodes: C the plaza, N and S the outer bends, J0/J1 where the roads meet again, H0/H1 home.
static func make_roads() -> void:
	roads.clear()
	_road("C", "N", PackedVector2Array([Vector2.ZERO, Vector2(0, -36)]))
	_road("C", "S", PackedVector2Array([Vector2.ZERO, Vector2(0, 36)]))
	for t in 2:
		var m := side_x(t)
		_road("C", "J%d" % t, PackedVector2Array([Vector2.ZERO, Vector2(m * 74, 0)]))
		_road("N", "J%d" % t, _bez(Vector2(0, -36), Vector2(m * 58, -36), Vector2(m * 48, 0), Vector2(m * 74, 0)))
		_road("S", "J%d" % t, _bez(Vector2(0, 36), Vector2(m * 58, 36), Vector2(m * 48, 0), Vector2(m * 74, 0)))
		_road("J%d" % t, "H%d" % t, PackedVector2Array([Vector2(m * 74, 0), Vector2(m * 99, 0)]))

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
	var outer := length(roads["N>J0"])
	if n == "H%d" % team:
		return 0.0
	if n == "J%d" % team:
		return 25.0
	if n == "C":
		return 99.0
	if n in ["N", "S"]:
		return minf(36.0 + 99.0, outer + 25.0)
	if n == "J%d" % (1 - team):
		return 99.0 + 74.0
	return 99.0 + 99.0

# ---------------------------------------------------------------- feet

## The ramp of a tower runs from its plaza side outward, away from the middle road.
static func ramp_dir(i: int) -> Vector2:
	return Vector2(-signf(TOWERS[i].x), 0)

static func ramp_foot(i: int) -> Vector2:
	return TOWERS[i] + ramp_dir(i) * (TOP_R + RAMP_L + 0.8)

static func height(p: Vector2) -> float:
	for i in TOWERS.size():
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
	if p.y < 11.0 or absf(p.x) > 58.0 or p.length() < 13.4:
		return false
	var line: Array = RIVER[0 if p.x < 0 else 1]
	for i in line.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < 2.1:
			return not on_bridge(p)
	return false

static func on_bridge(p: Vector2) -> bool:
	for m in [-1.0, 1.0]:
		if p.distance_to(Vector2(m * 30.5, 31.5)) < 5.2:
			return true
	return false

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
	# towers: only the ramp leads up
	if height(b) - y > 0.75:
		if height(Vector2(b.x, a.y)) - y <= 0.75:
			b = Vector2(b.x, a.y)
		elif height(Vector2(a.x, b.y)) - y <= 0.75:
			b = Vector2(a.x, b.y)
		else:
			b = a
	for t in 2:
		var m := side_x(t)
		var x := b.x * m
		var was := a.x * m
		if x < GATE_X - 1.2:
			continue
		var wide := CASTLE_W + 1.0 + r
		if t != team:
			# outside: push him back out of the walls
			if absf(b.y) < wide:
				if was <= GATE_X - 1.0:
					x = GATE_X - 1.2
				elif absf(a.y) >= wide - 0.1:
					b.y = signf(a.y) * wide
				else:
					x = GATE_X - 1.2
		else:
			var inside := was > GATE_X and absf(a.y) < CASTLE_W
			if inside:
				b.y = clampf(b.y, -CASTLE_W + 1.2, CASTLE_W - 1.2)
				if x < GATE_X + 1.2 and absf(b.y) > GATE_W - r:
					if absf(a.y) <= GATE_W - r + 0.05:
						b.y = clampf(b.y, -GATE_W + r, GATE_W - r)
					else:
						x = GATE_X + 1.2
			elif absf(b.y) < wide and absf(b.y) > GATE_W - r:
				if was <= GATE_X - 1.0:
					x = GATE_X - 1.2
				elif absf(a.y) <= GATE_W - r + 0.05:
					b.y = clampf(b.y, -GATE_W + r, GATE_W - r)
				else:
					b.y = signf(a.y) * wide
		b.x = x * m
	return b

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

static var _mats := {}

## Stone ("brick") or planks ("wood") in any colour; the tile is laid by place, so no seams to plan.
static func skin(tile: String, c: Color, size := 2.0, local := false) -> StandardMaterial3D:
	var k := "%s%s%s%s" % [tile, c.to_html(), size, local]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		if tile != "":
			m.albedo_texture = load(DIR + tile + ".jpg")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = not local
			m.uv1_scale = Vector3.ONE / size
		_mats[k] = m
	return _mats[k]

static func box() -> Mesh:
	return Oasis3D._mesh("box")

static func build(world: Node3D) -> Dictionary:
	blocks.clear()
	make_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	_sky(world)
	_ground(world)
	_rivers(world)
	var gates := []
	for t in 2:
		gates.append(_castle(world, t))
	_towers(world)
	_plants(world, rng)
	_ruins(world, rng)
	_ships(world)
	var runes := []
	for p: Vector2 in RUNES:
		runes.append(_rune(world, p))
	var racks := []
	for p: Vector2 in RACKS:
		racks.append(_rack(world, p))
	return {"gates": gates, "runes": runes, "racks": racks}

static func _sky(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#f0b070")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfa9a0")
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color("#f2b680")
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, 152, 0)      # low over the sea
	sun.light_color = Color("#ffc98a")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.0
	world.add_child(sun)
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
varying vec3 d;
void vertex() { d = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(d);
	vec3 c = mix(vec3(1.0, 0.80, 0.52), vec3(0.97, 0.68, 0.50), smoothstep(0.0, 0.14, n.y));
	c = mix(c, vec3(0.74, 0.60, 0.68), smoothstep(0.10, 0.38, n.y));
	c = mix(c, vec3(0.44, 0.52, 0.74), smoothstep(0.32, 0.85, n.y));
	float s = distance(n, normalize(vec3(0.16, 0.085, -1.0)));
	c += vec3(0.9, 0.55, 0.15) * exp(-s * 5.0) * 0.35;
	c = mix(c, vec3(1.0, 0.96, 0.78), smoothstep(0.062, 0.054, s));
	float band = sin(n.x * 9.0 + sin(n.y * 40.0) * 0.8) * sin(n.z * 7.0 + n.y * 30.0);
	c = mix(c, vec3(1.0, 0.86, 0.70), smoothstep(0.35, 0.8, band) * smoothstep(0.04, 0.12, n.y) * smoothstep(0.42, 0.2, n.y) * 0.5);
	ALBEDO = pow(c, vec3(1.9));
}"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	dome.material_override = sm
	world.add_child(dome)

static func _ground(world: Node3D) -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(240, 128)
	g.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + "ground.jpg")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	# close to the feet the picture alone would look soft: a fine grain over it
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	nz.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.generate_mipmaps = true
	nt.noise = nz
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.72, 0.68, 0.62), Color(1, 1, 1)])
	ramp.offsets = PackedFloat32Array([0.25, 0.7])
	nt.color_ramp = ramp
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = nt
	m.uv2_triplanar = true
	m.uv2_scale = Vector3.ONE * 0.3
	g.material_override = m
	world.add_child(g)
	# the land goes on past the field, south, east and west
	var far := skin("", Color("#c79f52"))
	var melt := Melt.new()
	melt.put(far, box(), Vector3(0, -0.55, 150), Vector3(700, 1, 180))
	melt.put(far, box(), Vector3(-230, -0.55, 0), Vector3(222, 1, 126))
	melt.put(far, box(), Vector3(230, -0.55, 0), Vector3(222, 1, 126))
	var hill := skin("", Color("#a8813f"))
	for i in 14:
		var a := PI * (0.06 + 0.88 * i / 13.0)
		melt.put(hill, Oasis3D._mesh("dune"), Vector3(cos(a) * 190, -4, sin(a) * 150 + 10), Vector3(70 + (i * 37) % 40, 26 + (i * 23) % 22, 50), Vector3(0, a, 0))
	melt.done(world, false)
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(900, 280)
	sea.mesh = sp
	sea.position = Vector3(0, 0.03, -62 - 140)
	sea.material_override = _sea()
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sea)

static func _sea() -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(n, wp.xz * vec2(0.03, 0.07) + TIME * vec2(0.004, 0.012)).r;
	float b = texture(n, wp.xz * vec2(0.07, 0.16) - TIME * vec2(0.006, -0.015)).r;
	float k = a * 0.5 + b * 0.5;
	float far = smoothstep(-64.0, -250.0, wp.z);
	vec3 c = mix(vec3(0.20, 0.52, 0.58), vec3(0.95, 0.72, 0.50), far * 0.9);
	float path = exp(-abs(wp.x - 30.0 + wp.z * 0.0) * 0.022);
	c += vec3(1.0, 0.66, 0.32) * smoothstep(0.5, 0.66, k) * (0.18 + path * 0.75);
	float foam = smoothstep(-66.5, -62.4, wp.z + (k - 0.5) * 7.0 + sin(TIME * 0.7 + wp.x * 0.07) * 0.9);
	c = mix(c, vec3(1.0, 0.93, 0.82), foam * 0.85);
	ALBEDO = pow(c, vec3(2.2));
}"
	var nz := FastNoiseLite.new()
	nz.frequency = 0.03
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 256
	t.height = 256
	t.generate_mipmaps = true
	t.noise = nz
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("n", t)
	return m

static func _rivers(world: Node3D) -> void:
	for line: Array in RIVER:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var c := Curve2D.new()
		for q: Vector2 in line:
			c.add_point(q)
		var pts := c.get_baked_points()
		for i in range(0, pts.size(), 8):
			var d := (pts[mini(i + 8, pts.size() - 1)] - pts[maxi(i - 8, 0)]).normalized().orthogonal() * 2.3
			for s in [-1.0, 1.0]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(pts[i].x + d.x * s, 0.03, pts[i].y + d.y * s))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var wm := Oasis3D._water(Vector2(0.02 * signf(line[3].x), 0.07))
		mi.material_override = wm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
	# the bridges on the south road
	var wood := skin("wood", Color("#a5713f"), 1.6)
	var dark := skin("wood", Color("#70452a"), 1.2)
	for m in [-1.0, 1.0]:
		var melt := Melt.new()
		for i in 11:
			melt.put(wood, box(), Vector3(-4.5 + i * 0.9, 0.1 + 0.16 * (1.0 - absf(i - 5) / 5.0), 0), Vector3(0.84, 0.14, 7.6))
		for z in [-3.9, 3.9]:
			for x in [-4.6, 0.0, 4.6]:
				melt.put(dark, box(), Vector3(x, 0.6, z), Vector3(0.3, 1.5, 0.3))
			melt.put(dark, box(), Vector3(0, 1.1, z), Vector3(9.6, 0.16, 0.16))
			melt.put(dark, box(), Vector3(0, 0.66, z), Vector3(9.6, 0.1, 0.1))
		var b := melt.done(world)
		b.position = Vector3(m * 30.5, 0, 31.3)
		b.rotation.y = m * 0.42

static func _flag(melt: Melt, at: Vector3, c: Color, k := 1.0) -> void:
	melt.put(skin("", Color("#5a3a22")), Oasis3D._mesh("cyl6"), at + Vector3(0, 1.9 * k, 0), Vector3(0.16, 3.8 * k, 0.16))
	melt.put(skin("", c), Oasis3D._mesh("prism"), at + Vector3(0, 3.1 * k, 1.0 * k), Vector3(1.3 * k, 2.0 * k, 0.07), Vector3(PI * 0.5, 0, 0) + Vector3(0, PI * 0.5, 0))

## Yellow stone walls, square towers, a gate that looks to the field. Returns its moving door.
static func _castle(world: Node3D, team: int) -> Node3D:
	var root := Node3D.new()
	root.position.x = side_x(team) * GATE_X
	root.rotation.y = PI if team == 0 else 0.0        # its inside is +x
	world.add_child(root)
	var col := BLUE if team == 0 else RED
	var stone := skin("brick", Color("#e6c48c"), 3.2)
	var trim := skin("brick", Color("#c79c62"), 2.2)
	var roof := skin("wood", col.lerp(Color.BLACK, 0.12), 2.0)
	var cloth := skin("", col)
	var gold := skin("", Color("#f0c04a"))
	var W := CASTLE_W + 1.0
	var melt := Melt.new()
	var merlon := func(x0: float, z0: float, x1: float, z1: float, y: float):
		var n := int(Vector2(x0, z0).distance_to(Vector2(x1, z1)) / 1.9)
		for i in n + 1:
			melt.put(stone, box(), Vector3(lerpf(x0, x1, i / float(n)), y + 0.55, lerpf(z0, z1, i / float(n))), Vector3(1.0, 1.1, 1.0))
	# front wall on both sides of the gate, sides, back
	for s in [-1.0, 1.0]:
		var half := (W - GATE_W) * 0.5
		melt.put(stone, box(), Vector3(0, 4, s * (GATE_W + half)), Vector3(2.0, 8, half * 2.0))
		melt.put(trim, box(), Vector3(0, 7.9, s * (GATE_W + half)), Vector3(2.4, 0.5, half * 2.0))
		merlon.call(0.0, s * (GATE_W + 3.0), 0.0, s * W, 8.1)
		melt.put(stone, box(), Vector3(11, 4, s * W), Vector3(22, 8, 2.0))
		merlon.call(1.0, s * W, 21.0, s * W, 8.0)
		# gate towers
		melt.put(stone, box(), Vector3(-0.6, 5.6, s * (GATE_W + 2.0)), Vector3(4.2, 11.2, 4.0))
		melt.put(trim, box(), Vector3(-0.6, 11.2, s * (GATE_W + 2.0)), Vector3(4.8, 0.6, 4.6))
		merlon.call(-2.6, s * (GATE_W + 2.0) - 1.9, -2.6, s * (GATE_W + 2.0) + 1.9, 11.4)
		merlon.call(1.4, s * (GATE_W + 2.0) - 1.9, 1.4, s * (GATE_W + 2.0) + 1.9, 11.4)
		melt.put(cloth, box(), Vector3(-2.75, 6.6, s * (GATE_W + 2.0)), Vector3(0.1, 5.0, 2.0))
		melt.put(gold, box(), Vector3(-2.78, 9.2, s * (GATE_W + 2.0)), Vector3(0.14, 0.3, 2.3))
		melt.put(gold, Oasis3D._mesh("cyl12"), Vector3(-2.8, 7.0, s * (GATE_W + 2.0)), Vector3(1.2, 0.12, 1.2), Vector3(0, 0, PI * 0.5))
		_flag(melt, Vector3(-0.6, 11.4, s * (GATE_W + 2.0)), col, 1.2)
		# corner towers, round with pointed roofs
		for x in [0.0, 22.0]:
			melt.put(stone, Oasis3D._mesh("cyl12"), Vector3(x, 5.5, s * W), Vector3(6, 11, 6))
			melt.put(trim, Oasis3D._mesh("cyl12"), Vector3(x, 11.0, s * W), Vector3(6.8, 0.7, 6.8))
			melt.put(roof, Oasis3D._mesh("cone6"), Vector3(x, 13.6, s * W), Vector3(7.4, 4.6, 7.4))
			_flag(melt, Vector3(x, 15.6, s * W), col, 0.9)
	melt.put(stone, box(), Vector3(22, 4, 0), Vector3(2.0, 8, W * 2.0))
	# the arch over the gate
	melt.put(stone, box(), Vector3(0, 9.4, 0), Vector3(2.4, 2.6, GATE_W * 2.0))
	merlon.call(0.0, -GATE_W + 0.6, 0.0, GATE_W - 0.6, 10.6)
	for i in 9:
		var a := PI * i / 8.0
		melt.put(trim, box(), Vector3(-0.3, 4.4 + sin(a) * 3.9, cos(a) * (GATE_W - 0.2)), Vector3(2.5, 1.7, 1.0), Vector3(-a + PI * 0.5, 0, 0))
	# the keep behind
	melt.put(stone, box(), Vector3(17, 8, 0), Vector3(9, 16, 13))
	melt.put(trim, box(), Vector3(17, 16, 0), Vector3(10, 0.8, 14))
	merlon.call(12.4, -6.6, 12.4, 6.6, 16.2)
	melt.put(roof, Oasis3D._mesh("prism"), Vector3(17.5, 19.4, 0), Vector3(12, 6, 8), Vector3(0, PI * 0.5, 0))
	melt.put(cloth, box(), Vector3(12.4, 9.5, 0), Vector3(0.12, 8, 3.4))
	melt.put(gold, Oasis3D._mesh("cyl12"), Vector3(12.3, 10.4, 0), Vector3(2.2, 0.14, 2.2), Vector3(0, 0, PI * 0.5))
	melt.done(root)
	# the door: a grille of beams that slides up
	var door := Node3D.new()
	root.add_child(door)
	var dm := Melt.new()
	var beam := skin("wood", Color("#7a4d2b"), 1.2, true)
	var iron := skin("", Color("#3c3a40"))
	for i in 10:
		dm.put(beam, box(), Vector3(0, 3.9, -GATE_W + 0.46 + i * 0.92), Vector3(0.34, 7.8, 0.66))
	for y in [1.2, 3.6, 6.0]:
		dm.put(iron, box(), Vector3(-0.24, y, 0), Vector3(0.14, 0.4, GATE_W * 2.0))
	dm.put(gold, Oasis3D._mesh("cyl12"), Vector3(-0.34, 3.7, 0), Vector3(2.0, 0.16, 2.0), Vector3(0, 0, PI * 0.5))
	dm.put(cloth, Oasis3D._mesh("cyl12"), Vector3(-0.4, 3.7, 0), Vector3(1.5, 0.16, 1.5), Vector3(0, 0, PI * 0.5))
	dm.done(door)
	return door

static func _towers(world: Node3D) -> void:
	var wood := skin("wood", Color("#a8743f"), 1.8)
	var dark := skin("wood", Color("#6e4528"), 1.3)
	var melt := Melt.new()
	for i in TOWERS.size():
		var c := Vector3(TOWERS[i].x, 0, TOWERS[i].y)
		var d := ramp_dir(i).x
		var col := skin("", BLUE if c.x < 0 else RED)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				melt.put(dark, box(), c + Vector3(x * 2.6, 4.4, z * 2.6), Vector3(0.42, 8.8, 0.42))
			melt.put(dark, box(), c + Vector3(x * 2.6, 2.4, 0), Vector3(0.2, 0.3, 6.6), Vector3(0.72 * x, 0, 0))
			melt.put(dark, box(), c + Vector3(0, 2.4, x * 2.6), Vector3(6.6, 0.3, 0.2), Vector3(0, 0, 0.72 * x))
		melt.put(wood, box(), c + Vector3(0, TOP - 0.16, 0), Vector3(TOP_R * 2 + 0.3, 0.32, TOP_R * 2 + 0.3))
		# a low wall on three sides and by the stairs
		for z in [-1.0, 1.0]:
			melt.put(wood, box(), c + Vector3(0, TOP + 0.5, z * TOP_R), Vector3(TOP_R * 2, 1.0, 0.18))
			melt.put(dark, box(), c + Vector3(0, TOP + 1.05, z * TOP_R), Vector3(TOP_R * 2 + 0.3, 0.16, 0.3))
			melt.put(wood, box(), c + Vector3(d * TOP_R, TOP + 0.5, z * 2.15), Vector3(0.18, 1.0, 1.5))
		melt.put(wood, box(), c + Vector3(-d * TOP_R, TOP + 0.5, 0), Vector3(0.18, 1.0, TOP_R * 2))
		melt.put(dark, box(), c + Vector3(-d * TOP_R, TOP + 1.05, 0), Vector3(0.3, 0.16, TOP_R * 2 + 0.3))
		melt.put(col, Oasis3D._mesh("cone6"), c + Vector3(0, 9.9, 0), Vector3(8.6, 2.6, 8.6), Vector3(0, PI / 6, 0))
		_flag(melt, c + Vector3(0, 10.9, 0), BLUE if c.x < 0 else RED, 0.7)
		# the stairs
		var n := 15
		for s in n:
			var k := (s + 0.5) / n
			melt.put(wood, box(), c + Vector3(d * (TOP_R + RAMP_L * k), TOP * (1.0 - k) - 0.06, 0), Vector3(RAMP_L / n + 0.12, 0.14, RAMP_W * 2 + 0.2))
		var slope := atan2(TOP, RAMP_L)
		for z in [-1.0, 1.0]:
			melt.put(dark, box(), c + Vector3(d * (TOP_R + RAMP_L * 0.5), TOP * 0.5 - 0.3, z * (RAMP_W + 0.18)), Vector3(Vector2(TOP, RAMP_L).length(), 0.36, 0.18), Vector3(0, 0, -d * slope))
	melt.done(world)

static func _plants(world: Node3D, rng: RandomNumberGenerator) -> void:
	var olive := [skin("", Color("#8b9a4a")), skin("", Color("#74863e")), skin("", Color("#9fa858"))]
	var dark := [skin("", Color("#4c6a3a")), skin("", Color("#3d5933"))]
	var trunk := skin("", Color("#7c5a3c"))
	var ball := Oasis3D._mesh("dune")
	var melt := Melt.new()
	var spots: Array[Vector2] = []
	for side in [-1.0, 1.0]:
		for p: Vector2 in [Vector2(20, -24), Vector2(30, -18), Vector2(52, -18), Vector2(58, -28), Vector2(38, -46), Vector2(66, -36), Vector2(50, 20),
				Vector2(60, 30), Vector2(17, 27), Vector2(70, 22), Vector2(46, 50), Vector2(12, 48), Vector2(78, -30), Vector2(78, 34)]:
			spots.append(Vector2(p.x * side, p.y))
	for p in spots:
		var q := p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var o := Vector3(q.x, 0, q.y)
		blocks.append([q, 0.5])
		if rng.randf() < 0.68:
			var h := rng.randf_range(0.9, 1.25)
			melt.put(trunk, Oasis3D._mesh("cyl6"), o + Vector3(0, 1.1 * h, 0), Vector3(0.6, 2.4 * h, 0.6), Vector3(0.12, rng.randf() * 6, 0.1))
			for i in 5:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.5, 1.3) if i > 0 else 0.0
				melt.put(olive[i % 3], ball, o + Vector3(cos(a) * r, (2.9 + rng.randf_range(-0.3, 0.7)) * h, sin(a) * r), Vector3(2.5, 1.9, 2.5) * rng.randf_range(0.75, 1.1), Vector3(0, a, 0))
		else:
			var h := rng.randf_range(6.5, 9.0)
			melt.put(trunk, Oasis3D._mesh("cyl6"), o + Vector3(0, 0.6, 0), Vector3(0.4, 1.4, 0.4))
			melt.put(dark[0], ball, o + Vector3(0, h * 0.5, 0), Vector3(1.8, h, 1.8))
			melt.put(dark[1], Oasis3D._mesh("cone6"), o + Vector3(0, h * 0.8, 0), Vector3(1.2, h * 0.5, 1.2))
	melt.done(world)
	# dry grass and poppies: one mesh, many places
	_scatter(world, rng, 900, false)
	_scatter(world, rng, 260, true)

static func _scatter(world: Node3D, rng: RandomNumberGenerator, n: int, poppy: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if poppy:
		for i in 5:
			var a := TAU * i / 5.0
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(0, 0.42, 0))
			st.add_vertex(Vector3(cos(a) * 0.15, 0.5, sin(a) * 0.15))
			st.add_vertex(Vector3(cos(a + 1.2) * 0.15, 0.5, sin(a + 1.2) * 0.15))
	else:
		for i in 7:
			var a := TAU * i / 7.0
			var o := Vector3(cos(a), 0, sin(a)) * 0.12
			var s := Vector3(-sin(a), 0, cos(a)) * 0.035
			st.set_normal(Vector3.UP)
			st.add_vertex(o - s)
			st.add_vertex(o + s)
			st.add_vertex(o * 3.0 + Vector3(0, 0.55 + 0.12 * (i % 3), 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	var at: Array[Transform3D] = []
	var tries := 0
	while at.size() < n and tries < n * 12:
		tries += 1
		var p := Vector2(rng.randf_range(-100, 100), rng.randf_range(-50, 60))
		if absf(p.x) > GATE_X - 3 and absf(p.y) < CASTLE_W + 4:
			continue
		if p.length() < 15 or near_road(p) < 5.0 or in_river(p) or on_bridge(p):
			continue
		if poppy and sin(p.x * 0.21) * sin(p.y * 0.27 + 1.0) < 0.35:
			continue
		at.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.5)), Vector3(p.x, 0, p.y)))
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d8362a") if poppy else Color("#e0b356")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

static func near_road(p: Vector2) -> float:
	var best := 999.0
	for k in ["C>N", "C>S", "C>J0", "C>J1", "N>J0", "N>J1", "S>J0", "S>J1", "J0>H0", "J1>H1"]:
		var line: PackedVector2Array = roads[k]
		for i in range(0, line.size() - 1):
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return best

static func _ruins(world: Node3D, rng: RandomNumberGenerator) -> void:
	var marble := skin("brick", Color("#ecdcc0"), 2.6)
	var grey := skin("", Color("#9c9080"))
	var melt := Melt.new()
	for side in [-1.0, 1.0]:
		# columns along the roads, some broken
		for p: Vector2 in [Vector2(18, -7.5), Vector2(26, -7.5), Vector2(34, 7.5), Vector2(57, -7.5), Vector2(64, 8), Vector2(10, -29), Vector2(10, -44), Vector2(44, -31), Vector2(21, 7.5)]:
			var c := Vector3(p.x * side, 0, p.y)
			var h := 5.0 if rng.randf() < 0.45 else rng.randf_range(1.2, 3.2)
			blocks.append([Vector2(c.x, c.z), 0.7])
			melt.put(marble, box(), c + Vector3(0, 0.25, 0), Vector3(1.5, 0.5, 1.5))
			melt.put(marble, Oasis3D._mesh("cyl12"), c + Vector3(0, 0.5 + h * 0.5, 0), Vector3(1.0, h, 1.0))
			if h == 5.0:
				melt.put(marble, box(), c + Vector3(0, h + 0.7, 0), Vector3(1.5, 0.4, 1.5))
			else:
				melt.put(marble, Oasis3D._mesh("cyl12"), c + Vector3(1.6, 0.45, 0.8), Vector3(0.95, 1.7, 0.95), Vector3(PI * 0.5, rng.randf() * 3, 0))
		# broken walls: cover beside the middle road
		for w: Array in [[Vector2(25, -10.5), 0.1, 5.0], [Vector2(56, 11), -0.15, 5.5], [Vector2(22, 12.5), 0.5, 3.6], [Vector2(64, -13), 0.3, 4.5], [Vector2(36, -28), -0.6, 4.4]]:
			var q: Vector2 = Vector2(w[0].x * side, w[0].y)
			var yaw: float = float(w[1]) * side
			var n := int(float(w[2]) / 1.1)
			for i in n:
				var off: float = (i - (n - 1) * 0.5) * 1.1
				var at2 := q + Vector2(cos(-yaw), sin(-yaw)) * off
				var h := rng.randf_range(1.0, 2.5)
				melt.put(marble, box(), Vector3(at2.x, h * 0.5, at2.y), Vector3(1.12, h, 0.9), Vector3(0, yaw, 0))
				blocks.append([at2, 0.6])
		for i in 16:
			var p := Vector2(rng.randf_range(14, 84) * side, rng.randf_range(-50, 54))
			if near_road(p) < 5.5 or in_river(p):
				continue
			var s := rng.randf_range(0.6, 2.0)
			melt.put(grey, Oasis3D._mesh("dune"), Vector3(p.x, s * 0.15, p.y), Vector3(s * 1.3, s, s), Vector3(rng.randf(), rng.randf() * 6, rng.randf()))
			if s > 1.2:
				blocks.append([p, s * 0.45])
	melt.done(world)

static func _ships(world: Node3D) -> void:
	var hull := skin("wood", Color("#7b4a2c"), 2.4)
	var sail := skin("", Color("#f3dcb4"))
	var melt := Melt.new()
	for s: Array in [[-70.0, -96.0, 0.5], [-28.0, -118.0, -0.3], [34.0, -104.0, 0.35], [84.0, -92.0, -0.6]]:
		var b := Basis.from_euler(Vector3(0, s[2], 0))
		var o := Vector3(s[0], 0, s[1])
		for p: Array in [[hull, "box", Vector3(0, 1.0, 0), Vector3(12, 2.0, 3.6), 0.0], [hull, "prism", Vector3(7.3, 2.0, 0), Vector3(3.4, 4.0, 1.4), 0.0], [hull, "prism", Vector3(-7.0, 2.2, 0), Vector3(3.0, 4.6, 1.4), 0.0],
				[hull, "cyl6", Vector3(0, 6, 0), Vector3(0.4, 10, 0.4), 0.0], [sail, "box", Vector3(0.4, 7.4, 0), Vector3(0.2, 5.6, 7.4), 0.0], [hull, "box", Vector3(0.2, 10.3, 0), Vector3(0.3, 0.3, 8.4), 0.0]]:
			melt.put(p[0], Oasis3D._mesh(p[1]), o + b * (p[2] as Vector3), p[3], Vector3(0, s[2], 0))
	melt.done(world, false)

## A circle that gives the skill back: a ring of carved stone, a light that rises when it is ready.
static func _rune(world: Node3D, p: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.y)
	world.add_child(root)
	var melt := Melt.new()
	var stone := skin("brick", Color("#b9ad97"), 1.6)
	melt.put(stone, Oasis3D._mesh("cyl12"), Vector3(0, 0.07, 0), Vector3(6.0, 0.14, 6.0))
	for i in 12:
		var a := TAU * i / 12.0
		melt.put(stone, box(), Vector3(cos(a) * 3.0, 0.2, sin(a) * 3.0), Vector3(0.5, 0.4, 1.3), Vector3(0, -a, 0))
	melt.done(root)
	var lit := Node3D.new()
	root.add_child(lit)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("#39f0c0")
	var gl := Melt.new()
	for r in [1.0, 2.35]:
		var t := TorusMesh.new()
		t.inner_radius = r - 0.07
		t.outer_radius = r + 0.07
		t.rings = 32
		t.ring_segments = 4
		gl.put(gm, t, Vector3(0, 0.16, 0))
	for i in 8:
		var a := TAU * i / 8.0
		gl.put(gm, box(), Vector3(cos(a) * 1.7, 0.16, sin(a) * 1.7), Vector3(0.7 if i % 2 == 0 else 0.3, 0.06, 0.12), Vector3(0, -a + (0.0 if i % 2 == 0 else 0.7), 0))
	gl.done(lit, false)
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
	ALPHA = clamp(pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.0) * 0.4, 0.0, 1.0);
}"
	var bm := ShaderMaterial.new()
	bm.shader = bs
	beam.material_override = bm
	lit.add_child(beam)
	lit.visible = false
	return {"at": p, "node": root, "lit": lit}

static func spear() -> Node3D:
	var n := Node3D.new()
	var m := Melt.new()
	m.put(skin("", Color("#8a5a32")), Oasis3D._mesh("cyl6"), Vector3.ZERO, Vector3(0.07, 2.5, 0.07), Vector3(PI * 0.5, 0, 0))
	m.put(skin("", Color("#e2e0da")), Oasis3D._mesh("cone6"), Vector3(0, 0, 1.45), Vector3(0.16, 0.5, 0.06), Vector3(PI * 0.5, 0, 0))
	m.put(skin("", Color("#c9973a")), Oasis3D._mesh("cyl6"), Vector3(0, 0, 1.18), Vector3(0.12, 0.14, 0.12), Vector3(PI * 0.5, 0, 0))
	m.done(n)
	return n

static func _rack(world: Node3D, p: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.y)
	world.add_child(root)
	blocks.append([p, 0.9])
	var melt := Melt.new()
	var dark := skin("wood", Color("#6e4528"), 1.0)
	for x in [-1.3, 1.3]:
		melt.put(dark, box(), Vector3(x, 0.8, 0), Vector3(0.18, 1.6, 0.18))
		melt.put(dark, box(), Vector3(x, 0.1, 0), Vector3(0.2, 0.2, 1.2))
	melt.put(dark, box(), Vector3(0, 1.4, 0), Vector3(2.9, 0.16, 0.16))
	melt.put(dark, box(), Vector3(0, 0.5, 0), Vector3(2.9, 0.14, 0.3))
	melt.done(root)
	var spears := []
	for i in 4:
		var s := spear()
		s.position = Vector3(-0.95 + i * 0.63, 1.45, 0.1)
		s.rotation.x = -PI * 0.5 + 0.12
		root.add_child(s)
		spears.append(s)
	return {"at": p, "node": root, "spears": spears, "left": 4, "t": 0.0}
