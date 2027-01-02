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

const GLB := "res://assets/3d/map/oasis/"
const SPREAD := 22.0        # metres a second: how fast life runs out from the well when it is restored
static var _st := {}        # the place as built: host, world, env, sun, dome, the dark look's root

## Builds the whole place into the fight's world. host = the Battle3D (for its sand).
static var mood := 0        # the dark look's hour, set before build: 0 grey day, 1 late dusk, 2 night, 3 the boss's storm

static func build(host: Node, world: Node3D, dark: bool) -> void:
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
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	Polish3D.sun(sun)
	world.add_child(sun)
	# the sky: a wide dome the haze does not touch
	var dome := _put(world, "ball", Color.WHITE, Vector3.ZERO, Vector3(420, 300, 420), Vector3.ZERO, false)
	var dm := sky()
	dome.material_override = dm
	var air := _air(dark)
	if dark and mood > 0:
		# the same place at another hour: the stages of a chapter do not all look alike
		var m: Dictionary = [{}, {"tint": Color("#d9b8a0"), "k": 0.86, "yaw": -95.0, "pitch": -24.0},
			{"tint": Color("#8d9bd0"), "k": 0.66, "yaw": -160.0, "pitch": -58.0},
			{"tint": Color("#b79ad6"), "k": 0.74, "yaw": -128.0, "pitch": -36.0}][clampi(mood, 0, 3)]
		var tint: Color = m["tint"]
		for k2: String in ["background_color", "ambient_light_color", "fog_light_color", "sun_light_color", "dome"]:
			var c: Color = air[k2]
			air[k2] = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b) * float(m["k"]) * 1.25
			air[k2].a = 1.0
		air["sun_light_energy"] = float(air["sun_light_energy"]) * float(m["k"])
		sun.rotation_degrees = Vector3(float(m["pitch"]), float(m["yaw"]), 0)
	for k: String in air:
		if k == "dome":
			dm.set_shader_parameter("tint", air[k])
		elif k.begins_with("sun_"):
			sun.set(k.trim_prefix("sun_"), air[k])
		else:
			env.set(k, air[k])
	var root := _look(host, world, dark)
	_st = {"host": host, "world": world, "env": env, "sun": sun, "dome": dm, "dark": root if dark else null}

## Yahya, Jan 2 2027: every place of the map wears the colours of his two Troy pictures: the gold and
## orange evening with teal gaps, warm stone, red cloth with gold, olive green, straw grass.
const TROY := {"wood": Color("#6e4828"), "wood_light": Color("#8c6236"), "wood_dark": Color("#553a22"), "rope": Color("#d8c08a"),
	"rock": Color("#c18f57"), "rock_band": Color("#d0a066"), "rock_top": Color("#deb67a"),
	"wall": Color("#c9ab82"), "wall_light": Color("#dcc29a"), "wall_dark": Color("#a98b66"),
	"stone": Color("#c9ab82"), "stone_light": Color("#dcc29a"), "stone_dark": Color("#a98b66"),
	"cloth_a": Color("#c2452e"), "cloth_b": Color("#ecc264"), "cloth_wall": Color("#b5523a"), "rag": Color("#c2452e"),
	"clay": Color("#b8643c"), "clay_light": Color("#cc7a4c"), "clay_dark": Color("#96502f"),
	"trunk": Color("#8a6238"), "trunk_ring": Color("#a47848"), "leaf": Color("#6f7e34"), "leaf_light": Color("#8e9a40"),
	"dates": Color("#e0a04a"), "dates_ripe": Color("#c2452e"),
	"paint_blue": Color("#4f8f9c"), "paint_red": Color("#c2452e"), "paint_green": Color("#7d8a36"), "paint_gold": Color("#e9b94e"),
	"gold": Color("#f2c14a")}
const TROY_SAND := Color("#d6a468")
const TROY_GRASS := Color("#8f9a3e")
const TROY_STRAW := Color("#c9a64e")

## The same colours under the ghosts: worn and a little colder, never grey.
static func worn(k := 0.24) -> Dictionary:
	var out := {}
	for n: String in TROY:
		var c: Color = TROY[n]
		out[n] = c.lerp(Color("#7c6f78"), k).darkened(0.06)
	return out

## The evening sky of his Troy pictures on a dome (the Troy map's own sky picture), `tint` dims it.
static func sky() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform sampler2D puff : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 d;
void vertex() { d = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(d);
	float q = fract((2.46 - atan(n.x, n.z)) / 3.14159265);
	float up = clamp(degrees(asin(clamp(n.y, -1.0, 1.0))) / 36.0, 0.0, 0.995);
	vec3 art = textureLod(puff, vec2(q, 1.0 - up), 0.0).rgb;
	art = mix(art, vec3(0.10, 0.13, 0.24), smoothstep(0.55, 0.95, n.y));
	ALBEDO = art * tint;
}"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("puff", load("res://assets/3d/map/trojan/sky.jpg"))
	return sm

## The light and air of each look.
static func _air(dark: bool) -> Dictionary:
	if dark:
		return {"background_color": Color("#9c7c5e"), "ambient_light_color": Color("#cfc6b8"), "ambient_light_energy": 0.5,
			"adjustment_saturation": 0.95, "adjustment_contrast": 1.05, "fog_light_color": Color("#a88a66"), "fog_density": 0.006,
			"sun_light_energy": 0.7, "sun_light_color": Color("#f4d2a4"), "dome": Color("#b8aca8")}
	return {"background_color": Color("#f0b070"), "ambient_light_color": Color("#d8c6b4"), "ambient_light_energy": 0.5,
		"adjustment_saturation": 1.05, "adjustment_contrast": 1.08, "fog_light_color": Color("#eeb678"), "fog_density": 0.002,
		"sun_light_energy": 1.1, "sun_light_color": Color("#ffcf92"), "dome": Color("#ffffff")}

## The well is whole again: water, colour and life run out from it across the place
## (the end of the chapter's boss fight). Only from the dark look, once.
static func restore() -> void:
	if _st.is_empty() or _st.get("dark") == null:
		return
	var host: Node = _st["host"]
	var old: Node3D = _st["dark"]
	_st["dark"] = null
	var lit := _look(host, _st["world"], false)
	var air := _air(false)
	var tw := host.create_tween().set_parallel()
	for k: String in air:
		if k == "dome":
			tw.tween_property(_st["dome"], "shader_parameter/tint", air[k], 4.0)
		elif k.begins_with("sun_"):
			tw.tween_property(_st["sun"], k.trim_prefix("sun_"), air[k], 4.0)
		else:
			tw.tween_property(_st["env"], k, air[k], 4.0)
	var far := 0.0
	for u: Node3D in _units(lit):
		if u.has_meta("ground"):
			# the living sand spreads as a growing round sheet with the well at its middle
			var full := u.scale
			u.scale = Vector3(0.01, full.y, 0.01)
			host.create_tween().tween_property(u, "scale", full, full.x * 0.5 / SPREAD)
			continue
		var wait := Vector2(u.global_position.x - WELL_AT.x, u.global_position.z - WELL_AT.z).length() / SPREAD
		far = maxf(far, wait)
		var s := u.scale
		u.visible = false
		var t2 := host.create_tween()
		t2.tween_interval(wait)
		t2.tween_callback(func():
			u.visible = true
			u.scale = s * 0.55)
		t2.tween_property(u, "scale", s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for u: Node3D in _units(old):
		var wait2 := far + 0.5 if u.has_meta("ground") else Vector2(u.global_position.x - WELL_AT.x, u.global_position.z - WELL_AT.z).length() / SPREAD
		var t3 := host.create_tween()
		t3.tween_interval(wait2)
		t3.tween_callback(func(): u.visible = false)
	var t4 := host.create_tween()
	t4.tween_interval(far + 1.0)
	t4.tween_callback(old.queue_free)

## The pieces of a look that appear one by one: its children, and the stretches of the wall.
static func _units(root: Node3D) -> Array:
	var out: Array = []
	for c in root.get_children():
		if c.has_meta("split"):
			for d in c.get_children():
				if d is Node3D:
					out.append(d)
		elif c is Node3D:
			out.append(c)
	return out

## Everything of one look, under one node.
static func _look(host: Node, world: Node3D, dark: bool) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	var root := Node3D.new()
	root.name = "OasisDark" if dark else "OasisLit"
	world.add_child(root)
	var c_far := Color("#b08e68")
	var c_rock := Color("#a08a6c") if dark else Color("#c9ab82")
	var tint: Dictionary = worn() if dark else TROY.duplicate()
	if not dark:
		tint["water"] = _water(Vector2(0.0, 0.22))

	# the ground
	var fm := StandardMaterial3D.new()
	fm.roughness = 1.0
	if dark:
		# dried mud: wide cracks cut into the ground, plain dry sand beyond it
		var wide := _put(root, "cyl12", c_far, Vector3(0, -0.06, 0), Vector3(260, 0.1, 260), Vector3.ZERO, false)
		wide.set_meta("ground", true)
		fm.albedo_color = Color("#b8966c")
		fm = Polish3D.cracked(fm, 7.5, 1.5)
		var fl := _put(root, "cyl12", Color.WHITE, Vector3(0, -0.01, 0), Vector3(2.0 * (RING + 4.0), 0.02, 2.0 * (RING + 4.0)), Vector3.ZERO, false)
		fl.mesh = _round(48)
		fl.material_override = fm
		fl.set_meta("ground", true)
	else:
		# one sheet of sand from the well out to the dunes (it is what spreads when the well is restored)
		fm.albedo_color = TROY_SAND
		fm.uv1_triplanar = true
		fm.uv1_world_triplanar = true
		fm.uv1_scale = Vector3(0.11, 0.11, 0.11)
		host.call("_sand_noise", fm)
		fm.uv2_world_triplanar = true
		var sheet := _put(root, "cyl12", Color.WHITE, Vector3(WELL_AT.x, 0.0, WELL_AT.z), Vector3(340, 0.01, 340), Vector3.ZERO, false)
		sheet.mesh = _round(64)
		sheet.material_override = fm
		sheet.set_meta("ground", true)
		# dry cracked patches left from the drought, near the walls
		var dry := StandardMaterial3D.new()
		dry.albedo_color = Color("#c49a66")
		dry.roughness = 1.0
		var dry_m := Polish3D.cracked(dry, 4.0, 1.3)
		for q: Array in [[-70.0, 11.5, 2.6], [112.0, 12.2, 2.1], [-150.0, 10.8, 3.0], [165.0, 12.4, 1.8], [52.0, 12.0, 2.2], [-112.0, 12.6, 1.7]]:
			var patch := _put(root, "cyl12", Color.WHITE, _ring_at(deg_to_rad(q[0]), q[1]) + Vector3(0, 0.007, 0), Vector3(q[2] * 2.0, 0.004, q[2] * 1.5), Vector3(0, q[0], 0), false)
			patch.mesh = _round(9)
			patch.material_override = dry_m
	Combo3D.sand_mat = fm

	# the ring of broken walls (six stretches; the widest gap holds the well)
	var walls := _piece(root, "walls", Vector3.ZERO, 0.0, 1.0, tint)
	walls.set_meta("split", true)
	# banner poles at the ends of the stretches
	var n := 0
	for deg: float in [-20.0, 20.0, -58.0, 58.0, -112.0, 112.0, -172.0, 172.0]:
		var pole := _piece(root, "pole_torn" if dark else "pole", _ring_at(deg_to_rad(deg), RING - 0.5), -deg_to_rad(deg), 1.0, tint)
		if not dark:
			var mi := MeshInstance3D.new()
			mi.mesh = _banner(n % 2 == 0)
			mi.position = Vector3(0, 3.8, 0.09)
			var sm := ShaderMaterial.new()
			sm.shader = _cloth_code()
			sm.set_shader_parameter("ph", n * 1.7)
			mi.material_override = sm
			pole.add_child(mi)
		n += 1
	# the well on its step, with its jars and bucket
	var w := Node3D.new()
	w.position = WELL_AT
	root.add_child(w)
	_piece(w, "well_dry" if dark else "well", Vector3.ZERO, 0.0, 1.0, tint)
	_piece(w, "jars_broken" if dark else "jars", Vector3(-4.2, 0, 1.3), 0.5, 1.0, tint)
	var bucket := _piece(w, "bucket", Vector3(3.9, 0.3 if dark else 0.0, 1.6), 0.4, 1.0, tint)
	if dark:
		bucket.rotation.x = 1.35
		_smoke(w, Vector3(0, 1.4, 0))
	else:
		# the channel ends in a pool at the edge of the ring
		var pool := Node3D.new()
		pool.position = Vector3(-0.75, 0.0, 4.9)
		w.add_child(pool)
		for b: Array in [[0.0, 0.0, 3.4, 2.2], [1.2, 0.3, 2.2, 1.6], [-1.3, -0.2, 2.0, 1.5]]:
			var rim := _put(pool, "cyl12", Color("#a98a5c"), Vector3(b[0], 0.012, b[1]), Vector3(b[2] + 0.5, 0.02, b[3] + 0.45), Vector3.ZERO, false)
			rim.mesh = _round(14)
		for b: Array in [[0.0, 0.0, 3.4, 2.2], [1.2, 0.3, 2.2, 1.6], [-1.3, -0.2, 2.0, 1.5]]:
			var pw := _put(pool, "cyl12", Color.WHITE, Vector3(b[0], 0.022, b[1]), Vector3(b[2], 0.03, b[3]), Vector3.ZERO, false)
			pw.mesh = _round(14)
			pw.material_override = _water(Vector2(0.03, 0.05))
	# date palms outside the ring
	for p: Array in [[-28.0, 23.0, 7.2], [-21.0, 26.5, 5.4], [28.0, 23.5, 7.0], [35.0, 27.0, 5.2],
			[-72.0, 22.0, 6.6], [70.0, 24.0, 6.4], [-128.0, 20.5, 7.4], [126.0, 21.0, 7.0],
			[-168.0, 22.0, 6.2], [178.0, 25.0, 6.8]]:
		_piece(root, "palm_dead" if dark else "palm", _ring_at(deg_to_rad(p[0]), p[1]), rng.randf() * TAU, p[2] / 6.6, {} if dark else tint)
	# three tents behind the walls
	for q: Array in [[-50.0, 25.0, 40.0], [52.0, 24.0, -48.0], [96.0, 27.0, -95.0]]:
		_piece(root, "tent", _ring_at(deg_to_rad(q[0]), q[1]), deg_to_rad(q[2]), 1.0, tint)
	# loose stones and grass along the walls
	for i in 22:
		var a := rng.randf() * TAU
		var at := _ring_at(a, RING + rng.randf_range(1.8, 5.0))
		if at.distance_to(WELL_AT) < 4.5:
			continue
		var s := rng.randf_range(0.18, 0.5)
		_put(root, "ball", c_rock.darkened(rng.randf() * 0.15), at + Vector3(0, s * 0.2, 0), Vector3(s, s * 0.6, s * 0.8), Vector3(0, rng.randf() * TAU, 0))
	for i in 34:
		var a2 := rng.randf() * TAU
		var at2 := _ring_at(a2, RING + rng.randf_range(0.3, 9.0))
		if at2.distance_to(WELL_AT) < 3.6:
			continue
		_grass(root, at2, (Color("#9a8a52") if dark else TROY_GRASS) if i % 3 > 0 else (Color("#a89058") if dark else TROY_STRAW), rng)
	# far away: dunes all round, rocky hills left and right
	var dune_m := fm if not dark else _mat(c_far)
	for i in 22:
		var a3 := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r3 := rng.randf_range(52.0, 95.0)
		var wd := rng.randf_range(34.0, 62.0)
		var dn := _put(root, "dune", c_far, _ring_at(a3, r3) + Vector3(0, -1.0, 0), Vector3(wd, rng.randf_range(8.0, 15.0), wd * rng.randf_range(0.5, 0.8)), Vector3(0, rng.randf() * TAU, 0), false)
		dn.material_override = dune_m
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at3 := Vector3(side * rng.randf_range(58.0, 84.0), -0.5, rng.randf_range(-75.0, -15.0))
			var hill := _piece(root, "mesa_a" if i % 2 == 0 else "mesa_b", at3, rng.randf() * TAU, 1.0, tint)
			hill.scale = Vector3(rng.randf_range(15.0, 22.0), rng.randf_range(16.0, 28.0), rng.randf_range(13.0, 19.0))
	if dark:
		# the weak pale sun behind the haze
		var disc2 := _put(root, "ball", Color.WHITE, Vector3(60, 62, -150), Vector3(11, 11, 11), Vector3.ZERO, false)
		var sm2 := StandardMaterial3D.new()
		sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm2.albedo_color = Color("#ffd9a0")
		sm2.disable_fog = true
		disc2.material_override = sm2
		_motes(root)
		root.add_child(Mist.new())
	else:
		for i in 6:
			var at4 := Vector3(rng.randf_range(-120.0, 120.0), rng.randf_range(48.0, 70.0), rng.randf_range(-170.0, -110.0))
			var cloud := Node3D.new()
			cloud.position = at4
			root.add_child(cloud)
			for j in 4:
				var cl := _put(cloud, "ball", Color.WHITE, Vector3(j * 6.0 - 9.0, rng.randf_range(-1.0, 1.5), 0), Vector3(rng.randf_range(9.0, 15.0), rng.randf_range(4.0, 6.5), 6.0), Vector3.ZERO, false)
				var cm := StandardMaterial3D.new()
				cm.albedo_color = Color(1, 1, 1)
				cm.emission_enabled = true
				cm.emission = Color(0.75, 0.78, 0.82)
				cm.disable_fog = true
				cl.material_override = cm
		var airy := Node3D.new()
		root.add_child(airy)
		Bits3D.air(airy, 13.5)
		Polish3D.drift(airy, 13.5)
	return root

static func _round(sides: int) -> Mesh:
	var k := "round%d" % sides
	if not _unit.has(k):
		var c := CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = sides
		c.rings = 1
		_unit[k] = c
	return _unit[k]

## One of the Blender-made pieces (tools/oasis_blender.py). tint: material name -> a colour
## (the dark look of a piece that has no dark model of its own) or a whole material.
static func _piece(into: Node3D, file: String, at: Vector3, yaw: float, size := 1.0, tint := {}) -> Node3D:
	var ps: PackedScene = load(GLB + file + ".glb")
	var n: Node3D = ps.instantiate()
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * size
	into.add_child(n)
	if not tint.is_empty():
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if m == null or not tint.has(m.resource_name):
					continue
				if tint[m.resource_name] is Material:
					mi.set_surface_override_material(i, tint[m.resource_name])
				else:
					var d: BaseMaterial3D = m.duplicate()
					d.albedo_color = tint[m.resource_name]
					mi.set_surface_override_material(i, d)
	return n

static func _cloth_code() -> Shader:
	if _cloth == null:
		_cloth = Shader.new()
		_cloth.code = "shader_type spatial;
render_mode cull_disabled;
uniform float ph = 0.0;
uniform float gust = 0.0;   // a gust of wind: 1 throws the cloth about (the castle's gate banners)
uniform float wall = 0.0;   // 1 = it hangs before a wall on its -z side: it only ever swings away from it
void vertex() {
	float k = clamp(-VERTEX.y / 2.0, 0.0, 1.0);
	float sw = sin(TIME * (2.3 + gust * 4.0) + ph + VERTEX.y * 2.6);
	VERTEX.z += mix(sw, sw * 0.5 + 0.5, wall) * 0.17 * (1.0 + gust * 2.4) * k;
	VERTEX.x += sin(TIME * 1.4 + ph) * 0.05 * k;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}"
	return _cloth

## Living water: two layers of noise slide over each other along the flow, light ripples
## on a deep blue. flow = metres a second across the ground (x, z).
static var _water_code: Shader = null
static func _water(flow: Vector2) -> ShaderMaterial:
	var key := "water%s" % flow
	if _mats.has(key):
		return _mats[key]
	if _water_code == null:
		_water_code = Shader.new()
		_water_code.code = "shader_type spatial;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
uniform vec2 flow = vec2(0.0, 0.1);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(n, wp.xz * 0.23 - TIME * flow).r;
	float b = texture(n, wp.xz * 0.41 - TIME * flow * 1.7 + vec2(0.37, 0.11)).r;
	float k = a * 0.55 + b * 0.45;
	vec3 c = mix(vec3(0.05, 0.36, 0.72), vec3(0.2, 0.66, 0.92), smoothstep(0.38, 0.6, k));
	c = mix(c, vec3(0.82, 0.95, 1.0), smoothstep(0.64, 0.7, k));
	ALBEDO = c;
	ROUGHNESS = 0.12;
	METALLIC = 0.15;
	EMISSION = c * 0.22;
}"
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.035
	noise.fractal_octaves = 2
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	var m := ShaderMaterial.new()
	m.shader = _water_code
	m.set_shader_parameter("n", tex)
	m.set_shader_parameter("flow", flow)
	_mats[key] = m
	return m

## The black mist creeping low over the dead ground: flat dark sheets of solid shape that
## drift slowly round the place and thin out at their edges.
class Mist extends Node3D:
	var t := 0.0
	var veils: Array = []
	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 13
		var sh := Shader.new()
		sh.code = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float thick = 0.3;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float edge = 1.0 - smoothstep(0.12, 0.5, length(lp.xz));
	ALBEDO = vec3(0.045, 0.04, 0.06);
	ALPHA = thick * edge * smoothstep(0.0, 0.25, lp.y + 0.02);
}"
		for i in (8 if Bits3D.lite else 18):
			var mi := MeshInstance3D.new()
			mi.mesh = Oasis3D._mesh("dune")
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("thick", rng.randf_range(0.22, 0.4))
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.scale = Vector3(rng.randf_range(6.0, 11.0), rng.randf_range(0.5, 0.9), rng.randf_range(4.0, 7.0))
			add_child(mi)
			veils.append({"n": mi, "a": rng.randf() * TAU, "r": rng.randf_range(2.0, 16.0), "v": rng.randf_range(0.02, 0.06) * (1.0 if i % 2 == 0 else -1.0), "ph": rng.randf() * TAU})
	func _process(dt: float) -> void:
		t += dt
		for v: Dictionary in veils:
			var a: float = v["a"] + t * v["v"]
			var r: float = v["r"] + sin(t * 0.21 + v["ph"]) * 1.6
			var n: MeshInstance3D = v["n"]
			n.position = Vector3(sin(a) * r, -0.05, -cos(a) * r)
			n.rotation.y = -a + v["ph"]

## A long green banner with a gold border and a pointed foot; every second one carries
## gold chevrons. Plain design: no symbols, no writing.
static func _banner(chevrons: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green := Color("#c2452e")    # Troy's red cloth
	var gold := Color("#f2c14a")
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

static func _grass(into: Node3D, at: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var tuft := Node3D.new()
	tuft.position = at
	into.add_child(tuft)
	for k in 4:
		_put(tuft, "prism", c.darkened(rng.randf() * 0.2), Vector3(rng.randf_range(-0.15, 0.15), 0.22, rng.randf_range(-0.15, 0.15)),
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
	p.scale_amount_min = 0.008
	p.scale_amount_max = 0.018
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	world.add_child(p)
