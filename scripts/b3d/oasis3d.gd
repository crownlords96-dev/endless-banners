class_name Oasis3D
## Map chapter 1 arena: Arabia's oasis, built in code from Yahya's three Gemini pictures
## (Dec 31): a round fighting ground inside a ring of broken sandstone walls, the well on
## its stone step at the far side, banner poles, date palms, tents, dunes.
## Two looks of the same place: dark (the well is dry, Morhan took its water: grey cracked
## mud, black palms, bare poles, smoke from the well) and restored (water, green palms,
## green and gold banners). Every piece is a real flat-shaded 3D shape, no picture cards.

const RING := 15.3          # the wall ring; the walk limit (13.5 m) stays inside it
const WELL_AT := Vector3(0, 0, -16.6)

static var _unit := {}
static var _mats := {}
static var _cloth: Shader = null

static func _flat(m: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.deindex()
	st.generate_normals()
	return st.commit()

static func _mesh(key: String) -> Mesh:
	if _unit.has(key):
		return _unit[key]
	var m: Mesh
	match key:
		"box":
			m = BoxMesh.new()
		"cyl6", "cyl8", "cyl12", "cone6", "cup8":
			var c := CylinderMesh.new()
			c.height = 1.0
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.rings = 1
			c.radial_segments = 6 if key.ends_with("6") else (12 if key == "cyl12" else 8)
			if key == "cone6":
				c.top_radius = 0.0
			if key == "cup8":
				c.bottom_radius = 0.36
			m = c
		"ball":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 8
			s.rings = 4
			m = s
		"dune":
			var s2 := SphereMesh.new()
			s2.radius = 0.5
			s2.height = 1.0
			s2.radial_segments = 11
			s2.rings = 7
			m = s2
		"prism":
			m = PrismMesh.new()
	_unit[key] = _flat(m)
	return _unit[key]

static func _mat(c: Color, rough := 1.0) -> StandardMaterial3D:
	var k := c.to_html() + str(rough)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[k] = m
	return _mats[k]

static func _put(into: Node3D, key: String, col: Color, pos: Vector3, size: Vector3, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(key)
	mi.material_override = _mat(col)
	mi.position = pos
	mi.scale = size
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	return mi

static func _ring_at(a: float, r: float) -> Vector3:
	return Vector3(sin(a) * r, 0.0, -cos(a) * r)

## Builds the whole place into the fight's world. host = the Battle3D (for its sand).
static func build(host: Node, world: Node3D, dark: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	_mats.clear()
	Polish3D._torches.clear()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.fog_enabled = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -128, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	if dark:
		env.background_color = Color("#a9a6b6")
		env.ambient_light_color = Color("#c9c6da")
		env.ambient_light_energy = 0.5
		env.adjustment_saturation = 0.8
		env.adjustment_contrast = 1.05
		env.fog_light_color = Color("#a5a2b3")
		env.fog_density = 0.007
		sun.light_energy = 0.62
		sun.light_color = Color("#e4e0f0")
	else:
		env.background_color = Color("#8cc4ee")
		env.ambient_light_color = Color("#f6ead8")
		env.ambient_light_energy = 0.4
		env.adjustment_saturation = 1.0
		env.adjustment_contrast = 1.1
		env.fog_light_color = Color("#f3d2a4")
		env.fog_density = 0.002
		sun.light_energy = 0.95
		sun.light_color = Color("#fff6e6")
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	Polish3D.sun(sun)
	world.add_child(sun)

	# the sky: a wide dome the haze does not touch
	var dome := _put(world, "ball", Color.WHITE, Vector3.ZERO, Vector3(420, 300, 420), Vector3.ZERO, false)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.cull_mode = BaseMaterial3D.CULL_FRONT
	dm.disable_fog = true
	dm.albedo_color = Color("#a9a6b6") if dark else Color("#7fbdea")
	dome.material_override = dm
	# colours of the two looks
	var c_sand := Color("#908d97") if dark else Color("#d8b680")
	var c_far := Color("#8a8793") if dark else Color("#b99560")
	var c_wall := Color("#9a8c84") if dark else Color("#c9a47c")
	var c_wall2 := Color("#8b7d76") if dark else Color("#b8926c")
	var c_stone := Color("#7f7c80") if dark else Color("#8f8b88")
	var c_wood := Color("#5a4a40") if dark else Color("#7a5232")
	var c_trunk := Color("#26242a") if dark else Color("#8a5a34")
	var c_leaf := Color("#1d1c22") if dark else Color("#3f8f3a")
	var c_leaf2 := Color("#2a2930") if dark else Color("#57a845")
	var c_rock := Color("#8d8a92") if dark else Color("#c08a5c")
	var c_jar := Color("#a06a50") if dark else Color("#c8683e")

	# the ground: wide sand to the dunes, and the round fighting floor on top of it
	var wide := _put(world, "cyl12", c_far, Vector3(0, -0.06, 0), Vector3(260, 0.1, 260), Vector3.ZERO, false)
	wide.name = "FarSand"
	var floor_m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RING + 4.0
	disc.bottom_radius = RING + 4.0
	disc.height = 0.02
	disc.radial_segments = 48
	floor_m.mesh = disc
	floor_m.position.y = -0.01
	var fm := StandardMaterial3D.new()
	fm.roughness = 1.0
	fm.albedo_color = c_sand
	if dark:
		# dried mud: wide cracks cut into the grey ground
		fm = Polish3D.cracked(fm, 7.5, 1.5)
	else:
		host.call("_sand_noise", fm)
		# a few dry patches left from the drought, near the edge only
	floor_m.material_override = fm
	floor_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(floor_m)
	Combo3D.sand_mat = fm

	# the ring of broken walls: six stretches with gaps, the widest gap holds the well
	# [middle angle in degrees (0 = far side, the well), length in degrees]
	for seg: Array in [[-38.0, 30.0], [38.0, 30.0], [-90.0, 36.0], [90.0, 36.0], [-148.0, 44.0], [148.0, 44.0]]:
		_wall(world, deg_to_rad(seg[0]), deg_to_rad(seg[1]), c_wall, c_wall2, rng)
	# banner poles stand at the ends of the stretches
	var n := 0
	for deg: float in [-20.0, 20.0, -58.0, 58.0, -112.0, 112.0, -172.0, 172.0]:
		_pole(world, _ring_at(deg_to_rad(deg), RING - 0.5), deg_to_rad(deg), dark, c_wood, n)
		n += 1
	_well(world, dark, c_stone, c_wood, c_jar)
	# date palms outside the ring
	for p: Array in [[-28.0, 23.0, 7.2], [-21.0, 26.5, 5.4], [28.0, 23.5, 7.0], [35.0, 27.0, 5.2],
			[-72.0, 22.0, 6.6], [70.0, 24.0, 6.4], [-128.0, 20.5, 7.4], [126.0, 21.0, 7.0],
			[-168.0, 22.0, 6.2], [178.0, 25.0, 6.8]]:
		_palm(world, _ring_at(deg_to_rad(p[0]), p[1]), p[2], dark, c_trunk, c_leaf, c_leaf2, rng)
	# three tents behind the walls
	_tent(world, _ring_at(deg_to_rad(-50.0), 25.0), deg_to_rad(40.0), dark)
	_tent(world, _ring_at(deg_to_rad(52.0), 24.0), deg_to_rad(-48.0), dark)
	_tent(world, _ring_at(deg_to_rad(96.0), 27.0), deg_to_rad(-95.0), dark)
	# loose stones and dry grass along the walls
	for i in 26:
		var a := rng.randf() * TAU
		var at := _ring_at(a, RING + rng.randf_range(-0.9, 2.6))
		if at.distance_to(WELL_AT) < 4.5:
			continue
		var s := rng.randf_range(0.18, 0.5)
		_put(world, "ball", c_rock.darkened(rng.randf() * 0.15), at + Vector3(0, s * 0.2, 0), Vector3(s, s * 0.6, s * 0.8), Vector3(0, rng.randf() * TAU, 0))
	for i in 34:
		var a2 := rng.randf() * TAU
		var at2 := _ring_at(a2, RING + rng.randf_range(0.3, 9.0))
		if at2.distance_to(WELL_AT) < 3.2:
			continue
		_grass(world, at2, Color("#6f6d76") if dark else Color("#6f9a3c"), rng)
	# far away: dunes all round, rocky hills left and right
	for i in 22:
		var a3 := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r3 := rng.randf_range(52.0, 95.0)
		var w := rng.randf_range(34.0, 62.0)
		_put(world, "dune", c_far.lightened(rng.randf() * 0.08), _ring_at(a3, r3) + Vector3(0, -1.0, 0), Vector3(w, rng.randf_range(8.0, 15.0), w * rng.randf_range(0.5, 0.8)), Vector3(0, rng.randf() * TAU, 0), false)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at3 := Vector3(side * rng.randf_range(58.0, 80.0), 0, rng.randf_range(-70.0, -20.0))
			var h := rng.randf_range(12.0, 22.0)
			_put(world, "cup8", c_rock.darkened(0.12 + rng.randf() * 0.1), at3 + Vector3(0, h * 0.5 - 1.0, 0), Vector3(rng.randf_range(22.0, 34.0), h, rng.randf_range(18.0, 28.0)), Vector3(0, rng.randf() * TAU, 0), false)
	if dark:
		# the weak pale sun behind the haze
		var disc2 := _put(world, "ball", Color.WHITE, Vector3(60, 62, -150), Vector3(11, 11, 11), Vector3.ZERO, false)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color("#e6e2ee")
		sm.disable_fog = true
		disc2.material_override = sm
		_motes(world)
	else:
		for i in 6:
			var at4 := Vector3(rng.randf_range(-120.0, 120.0), rng.randf_range(48.0, 70.0), rng.randf_range(-170.0, -110.0))
			for j in 4:
				var cl := _put(world, "ball", Color.WHITE, at4 + Vector3(j * 6.0 - 9.0, rng.randf_range(-1.0, 1.5), 0), Vector3(rng.randf_range(9.0, 15.0), rng.randf_range(4.0, 6.5), 6.0), Vector3.ZERO, false)
				var cm := StandardMaterial3D.new()
				cm.albedo_color = Color(1, 1, 1)
				cm.emission_enabled = true
				cm.emission = Color(0.75, 0.78, 0.82)
				cm.disable_fog = true
				cl.material_override = cm
		Bits3D.air(world, 13.5)
		Polish3D.drift(world, 13.5)

static func _wall(world: Node3D, mid: float, span: float, c1: Color, c2: Color, rng: RandomNumberGenerator) -> void:
	# stacked blocks: tall in the middle of the stretch, stepping down to rubble at its ends
	var bw := 1.15
	var cols := int(span * RING / bw)
	for i in cols:
		var t := (i + 0.5) / cols
		var a := mid + (t - 0.5) * span
		var edge := 1.0 - absf(t - 0.5) * 2.0
		var rows := clampi(int(1.0 + edge * 4.6 + rng.randf() * 0.9), 1, 4)
		for j in rows:
			var bh := 0.56
			var at := _ring_at(a, RING + rng.randf_range(-0.05, 0.05)) + Vector3(0, bh * (j + 0.5), 0)
			var b := _put(world, "box", (c1 if (i + j) % 2 == 0 else c2).darkened(rng.randf() * 0.07), at,
				Vector3(bw * rng.randf_range(0.93, 1.02), bh, rng.randf_range(0.72, 0.86)), Vector3(0, -a + rng.randf_range(-0.03, 0.03), 0))
			b.position += Vector3(sin(a + PI * 0.5), 0, -cos(a + PI * 0.5)) * (0.28 if j % 2 == 1 else 0.0)

static func _pole(world: Node3D, at: Vector3, a: float, dark: bool, c_wood: Color, n: int) -> void:
	var h := 4.3
	var p := Node3D.new()
	p.position = at
	p.rotation.y = -a
	world.add_child(p)
	_put(p, "cyl6", c_wood, Vector3(0, h * 0.5, 0), Vector3(0.16, h, 0.16), Vector3(0, 0, 0.02 * (n % 3 - 1)))
	_put(p, "cyl6", c_wood, Vector3(0, h - 0.45, 0), Vector3(0.11, 1.3, 0.11), Vector3(0, 0, PI * 0.5))
	_put(p, "box", c_wood.lightened(0.18), Vector3(0, h - 0.45, 0), Vector3(0.24, 0.2, 0.24))
	if dark:
		# only torn threads are left of the cloth
		for k in 3:
			var len := [0.9, 0.45, 1.25][(k + n) % 3] as float
			_put(p, "box", Color("#b9b4b0"), Vector3(-0.36 + k * 0.33, h - 0.5 - len * 0.5, 0.0), Vector3(0.17, len, 0.02), Vector3(0, 0, 0.06 * (k - 1)))
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _banner(n % 2 == 0)
	mi.position = Vector3(0, h - 0.52, -0.09)
	if _cloth == null:
		_cloth = Shader.new()
		_cloth.code = "shader_type spatial;
render_mode cull_disabled;
uniform float ph = 0.0;
void vertex() {
	float k = clamp(-VERTEX.y / 2.0, 0.0, 1.0);
	VERTEX.z += sin(TIME * 2.3 + ph + VERTEX.y * 2.6) * 0.17 * k;
	VERTEX.x += sin(TIME * 1.4 + ph) * 0.05 * k;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}"
	var sm := ShaderMaterial.new()
	sm.shader = _cloth
	sm.set_shader_parameter("ph", n * 1.7)
	mi.material_override = sm
	p.add_child(mi)

## A long green banner with a gold border and a pointed foot; every second one carries
## gold chevrons. Plain design: no symbols, no writing.
static func _banner(chevrons: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green := Color("#2f8f3c")
	var gold := Color("#e8b93a")
	var w := 0.5
	var rows := 10
	var colsn := 6
	var long := 1.7
	for r in rows:
		for c in colsn:
			var x0 := -w + 2.0 * w * c / colsn
			var x1 := -w + 2.0 * w * (c + 1) / colsn
			var y0 := -long * r / rows
			var y1 := -long * (r + 1) / rows
			var col := green
			if c == 0 or c == colsn - 1 or r == 0:
				col = gold
			elif chevrons and int(r + absf(c - 2.5) + 0.5) % 4 == 0:
				col = gold
			for v: Vector3 in [Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0)]:
				st.set_color(col)
				st.add_vertex(v)
	# the pointed foot
	for tri: Array in [[Vector3(-w, -long, 0), Vector3(w, -long, 0), Vector3(0, -long - 0.36, 0), gold],
			[Vector3(-w * 0.66, -long, 0.004), Vector3(w * 0.66, -long, 0.004), Vector3(0, -long - 0.24, 0.004), green]]:
		for k in 3:
			st.set_color(tri[3])
			st.add_vertex(tri[k])
	st.generate_normals()
	return st.commit()

static func _well(world: Node3D, dark: bool, c_stone: Color, c_wood: Color, c_jar: Color) -> void:
	var w := Node3D.new()
	w.position = WELL_AT
	world.add_child(w)
	_put(w, "cyl12", c_stone.darkened(0.08), Vector3(0, 0.13, 0), Vector3(6.4, 0.26, 6.4))
	_put(w, "cyl12", c_stone, Vector3(0, 0.39, 0), Vector3(5.0, 0.26, 5.0))
	# the round wall of the well: two courses of stones
	for course in 2:
		for i in 10:
			var a := TAU * (i + 0.5 * course) / 10.0
			_put(w, "box", c_stone.lightened(0.06 if (i + course) % 2 == 0 else -0.02), Vector3(sin(a) * 1.25, 0.52 + 0.24 + course * 0.46, cos(a) * 1.25),
				Vector3(0.84, 0.46, 0.5), Vector3(0, a, 0))
	_put(w, "cyl12", Color("#141318") if dark else Color("#2f9fe0"), Vector3(0, 1.28 if not dark else 0.7, 0), Vector3(2.2, 0.05, 2.2), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		_put(w, "box", c_wood, Vector3(side * 1.55, 1.9, 0), Vector3(0.2, 2.9, 0.2))
	_put(w, "box", c_wood.lightened(0.08), Vector3(0, 3.25, 0), Vector3(3.9, 0.2, 0.22))
	_put(w, "cyl6", Color("#b08a52") if not dark else Color("#7d7468"), Vector3(0, 3.27, 0), Vector3(0.36, 0.5, 0.36), Vector3(0, 0, PI * 0.5))
	# the crank
	_put(w, "box", c_wood, Vector3(2.1, 3.0, 0), Vector3(0.08, 0.6, 0.08))
	_put(w, "box", c_wood, Vector3(2.25, 2.72, 0), Vector3(0.36, 0.08, 0.08))
	if dark:
		# the rope hangs broken, nothing on it
		_put(w, "cyl6", Color("#8a8072"), Vector3(0.06, 2.6, 0), Vector3(0.05, 1.2, 0.05), Vector3(0, 0, 0.12))
		_smoke(w, Vector3(0, 1.4, 0))
	else:
		_put(w, "cyl6", Color("#c9a868"), Vector3(0, 2.55, 0), Vector3(0.05, 1.3, 0.05))
		_put(w, "cup8", c_wood.lightened(0.1), Vector3(0, 1.85, 0), Vector3(0.5, 0.5, 0.5))
		# water runs down a stone channel into the pool at the edge of the ring
		_put(w, "box", c_stone.lightened(0.05), Vector3(-0.9, 0.3, 2.6), Vector3(1.1, 0.5, 2.6), Vector3(0.2, -0.35, 0))
		var water := _put(w, "box", Color("#3fa9ea"), Vector3(-0.9, 0.36, 2.6), Vector3(0.62, 0.5, 2.7), Vector3(0.2, -0.35, 0), false)
		water.material_override = _water()
		var pool := Node3D.new()
		pool.position = Vector3(-2.2, 0.0, 4.4)
		w.add_child(pool)
		for b: Array in [[0.0, 0.0, 3.4, 2.2], [1.2, 0.3, 2.2, 1.6], [-1.3, -0.2, 2.0, 1.5]]:
			_put(pool, "cyl12", Color("#d9b06c"), Vector3(b[0], 0.012, b[1]), Vector3(b[2] + 0.5, 0.02, b[3] + 0.45), Vector3.ZERO, false)
		for b: Array in [[0.0, 0.0, 3.4, 2.2], [1.2, 0.3, 2.2, 1.6], [-1.3, -0.2, 2.0, 1.5]]:
			var pw := _put(pool, "cyl12", Color("#3fa9ea"), Vector3(b[0], 0.02, b[1]), Vector3(b[2], 0.03, b[3]), Vector3.ZERO, false)
			pw.material_override = _water()
	# jars and the bucket beside the step
	_jar(w, Vector3(-3.6, 0, 1.2), 0.9, c_jar, 0.0)
	_jar(w, Vector3(-4.5, 0, 1.9), 0.7, c_jar.darkened(0.1), 1.35 if dark else 0.0)
	_jar(w, Vector3(-4.3, 0, 0.6), 0.8, c_jar.lightened(0.06), 0.0)
	var bucket := _put(w, "cup8", c_wood.lightened(0.12), Vector3(3.5, 0.3, 1.5), Vector3(0.62, 0.6, 0.62), Vector3(1.3 if dark else 0.0, 0.4, 0))
	bucket.position.y = 0.3 if not dark else 0.31

static func _water() -> StandardMaterial3D:
	if not _mats.has("water"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#3fa9ea")
		m.roughness = 0.12
		m.metallic = 0.2
		m.emission_enabled = true
		m.emission = Color("#1b6fb0")
		m.emission_energy_multiplier = 0.5
		_mats["water"] = m
	return _mats["water"]

static func _jar(into: Node3D, at: Vector3, s: float, c: Color, tip: float) -> void:
	var j := Node3D.new()
	j.position = at + Vector3(0, 0.28 * s if tip > 0.0 else 0.0, 0)
	j.rotation = Vector3(tip, at.x, 0)
	j.scale = Vector3.ONE * s
	into.add_child(j)
	_put(j, "ball", c, Vector3(0, 0.42, 0), Vector3(0.7, 0.8, 0.7))
	_put(j, "cyl8", c.darkened(0.08), Vector3(0, 0.86, 0), Vector3(0.3, 0.2, 0.3))
	_put(j, "cyl8", c.lightened(0.08), Vector3(0, 0.97, 0), Vector3(0.4, 0.06, 0.4))

static func _palm(world: Node3D, at: Vector3, tall: float, dark: bool, c_trunk: Color, c1: Color, c2: Color, rng: RandomNumberGenerator) -> void:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = rng.randf() * TAU
	world.add_child(p)
	# the trunk: stacked rings leaning a little more with every ring
	var segs := 7
	var top := Vector3.ZERO
	var lean := rng.randf_range(0.03, 0.07)
	for i in segs:
		var sh := tall / segs
		var w := lerpf(0.8, 0.46, float(i) / segs)
		var off := Vector3(lean * i * i * 0.5, sh * (i + 0.5), 0)
		_put(p, "cup8", c_trunk.darkened(0.08 * (i % 2)), off, Vector3(w, sh * 1.04, w), Vector3(0, i * 0.5, -lean * i * 0.6))
		top = Vector3(lean * (i + 1) * (i + 1) * 0.5, sh * (i + 1), 0)
	var crown := Node3D.new()
	crown.position = top
	p.add_child(crown)
	var fronds := 11
	for i in fronds:
		var f := Node3D.new()
		f.rotation.y = TAU * i / fronds + rng.randf_range(-0.15, 0.15)
		crown.add_child(f)
		var droop := rng.randf_range(0.25, 0.5) + (0.3 if dark else 0.0)
		var col := c1 if i % 2 == 0 else c2
		# two bent halves: out, then down
		var a := Node3D.new()
		a.rotation.z = -droop * 0.5 + 0.35
		f.add_child(a)
		_put(a, "prism", col, Vector3(1.05, 0, 0), Vector3(1.5, 2.1, 0.12), Vector3(PI * 0.5, 0, -PI * 0.5))
		var b := Node3D.new()
		b.position = Vector3(2.05, 0, 0)
		b.rotation.z = -droop * 1.6
		a.add_child(b)
		_put(b, "prism", col.darkened(0.1), Vector3(0.95, 0, 0), Vector3(1.0, 2.0, 0.1), Vector3(PI * 0.5, 0, -PI * 0.5))
	_put(crown, "ball", c_trunk, Vector3(0, -0.05, 0), Vector3(0.9, 0.7, 0.9))
	if not dark:
		for k in 2:
			var d := Vector3(0.32 if k == 0 else -0.25, -0.75, 0.2 if k == 0 else -0.3)
			for j in 5:
				_put(crown, "ball", Color("#d9661f") if j % 2 == 0 else Color("#e89a2a"), d + Vector3((j % 2) * 0.16 - 0.08, -0.14 * j, (j % 3) * 0.1 - 0.1), Vector3(0.24, 0.24, 0.24))

static func _tent(world: Node3D, at: Vector3, yaw: float, dark: bool) -> void:
	var t := Node3D.new()
	t.position = at
	t.rotation.y = yaw
	world.add_child(t)
	var ca := Color("#8f8580") if dark else Color("#c9482f")
	var cb := Color("#a39a92") if dark else Color("#e2a243")
	# striped ridge tent: slices of the roof side by side, low walls under it
	var n := 7
	var long := 6.4
	for i in n:
		var z := -long * 0.5 + long * (i + 0.5) / n
		_put(t, "prism", ca if i % 2 == 0 else cb, Vector3(0, 2.25, z), Vector3(6.0, 1.7, long / n + 0.01))
		_put(t, "box", (ca if i % 2 == 0 else cb).darkened(0.12), Vector3(0, 0.7, z), Vector3(5.4, 1.4, long / n + 0.01))
	# the open door, dark inside
	_put(t, "box", Color("#2b2320"), Vector3(0, 0.62, long * 0.5), Vector3(1.9, 1.24, 0.06))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_put(t, "cyl6", Color("#6a4a30"), Vector3(sx * 3.7, 0.25, sz * 2.6), Vector3(0.1, 0.5, 0.1), Vector3(0, 0, sx * 0.3))
			_put(t, "cyl6", Color("#c8b48a"), Vector3(sx * 3.35, 0.88, sz * 2.6), Vector3(0.03, 1.5, 0.03), Vector3(0, 0, sx * 0.55))

static func _grass(world: Node3D, at: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	for k in 4:
		_put(world, "prism", c.darkened(rng.randf() * 0.2), at + Vector3(rng.randf_range(-0.15, 0.15), 0.22, rng.randf_range(-0.15, 0.15)),
			Vector3(0.09, rng.randf_range(0.35, 0.6), 0.03), Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)), false)

## Thin black smoke out of the dry well: small solid puffs rising and thinning.
static func _smoke(into: Node3D, at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = at
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.1, 0.09, 0.12, 0.5)
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.mesh = _mesh("ball")
	p.material_override = m
	p.amount = 14
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3(0.1, 1, 0)
	p.spread = 9.0
	p.gravity = Vector3(0.12, 0.2, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.6
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.5))
	cv.add_point(Vector2(0.5, 1.0))
	cv.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	into.add_child(p)

## Small dark motes hanging in the air of the dead oasis.
static func _motes(world: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 1.8, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.1, 0.16)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.mesh = _mesh("box")
	p.material_override = m
	p.amount = 20 if Bits3D.lite else 50
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(15, 1.8, 15)
	p.direction = Vector3(1, 0.15, 0.2)
	p.spread = 50.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.35
	p.scale_amount_min = 0.015
	p.scale_amount_max = 0.035
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	world.add_child(p)
