class_name Egypt3D
## The arena of map chapter 2 (Egypt), from Yahya's three Gemini pictures (Jan 2 2027): a
## round paved court on an island of the Nile, before the two towers of a temple gate, with
## painted columns, two needles of stone, two seated kings, low block walls and market
## shades. Two looks from one builder: dark (an endless eclipse: grey stone, no paint, torn
## cloth, dead palms, slate water) and restored (noon sun, paint, blue river). restore()
## runs the life back from the gate. Pieces: tools/egypt_blender.py; palms and jars are
## the oasis's. Same size as every arena: the fight keeps its 13.5 m walk limit.

const GLB := "res://assets/3d/map/egypt/"
const OASIS := "res://assets/3d/map/oasis/"
const GATE_AT := Vector3(0, 0, -25.0)
const COURT := 14.4         # the paved round
const SPREAD := 22.0
static var _st := {}
static var mood := 0        # the dark look's hour: 0 the eclipse at noon, 1 rust dusk, 2 deep night, 3 the boss's storm
static var _court_code: Shader = null
static var _water_code: Shader = null
static var _glow_code: Shader = null

static func build(host: Node, world: Node3D, dark: bool) -> void:
	Oasis3D._mats.clear()
	Polish3D._torches.clear()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.fog_enabled = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -136, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 44.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	Polish3D.sun(sun)
	world.add_child(sun)
	var dome := Oasis3D._put(world, "ball", Color.WHITE, Vector3.ZERO, Vector3(420, 300, 420), Vector3.ZERO, false)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.cull_mode = BaseMaterial3D.CULL_FRONT
	dm.disable_fog = true
	dome.material_override = dm
	var air := _air(dark)
	if dark and mood > 0:
		var m: Dictionary = [{}, {"tint": Color("#e0b49a"), "k": 0.92, "yaw": -100.0, "pitch": -26.0},
			{"tint": Color("#8a9ad6"), "k": 0.7, "yaw": -160.0, "pitch": -58.0},
			{"tint": Color("#b898d8"), "k": 0.8, "yaw": -136.0, "pitch": -38.0}][clampi(mood, 0, 3)]
		var tint: Color = m["tint"]
		for k2: String in ["background_color", "ambient_light_color", "fog_light_color", "sun_light_color", "dome"]:
			var c: Color = air[k2]
			air[k2] = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b) * float(m["k"]) * 1.25
			air[k2].a = 1.0
		air["sun_light_energy"] = float(air["sun_light_energy"]) * float(m["k"])
		sun.rotation_degrees = Vector3(float(m["pitch"]), float(m["yaw"]), 0)
	for k: String in air:
		if k == "dome":
			dm.albedo_color = air[k]
		elif k.begins_with("sun_"):
			sun.set(k.trim_prefix("sun_"), air[k])
		else:
			env.set(k, air[k])
	var root := _look(host, world, dark)
	_st = {"host": host, "world": world, "env": env, "sun": sun, "dome": dm, "dark": root if dark else null}

static func _air(dark: bool) -> Dictionary:
	if dark:
		return {"background_color": Color("#2c3f66"), "ambient_light_color": Color("#c4c8dc"), "ambient_light_energy": 0.4,
			"adjustment_saturation": 1.0, "adjustment_contrast": 1.08, "fog_light_color": Color("#5a6a8c"), "fog_density": 0.0035,
			"sun_light_energy": 0.42, "sun_light_color": Color("#e4e6f6"), "dome": Color("#2a3c62")}
	return {"background_color": Color("#3c4a60"), "ambient_light_color": Color("#8f9cba"), "ambient_light_energy": 0.5,
			"adjustment_saturation": 0.78, "adjustment_contrast": 1.06, "fog_light_color": Color("#55647a"), "fog_density": 0.0055,
			"sun_light_energy": 0.55, "sun_light_color": Color("#cfd9f2"), "dome": Color("#3c4a60")}
	return {"background_color": Color("#79bdf0"), "ambient_light_color": Color("#e8e4e0"), "ambient_light_energy": 0.34,
		"adjustment_saturation": 1.0, "adjustment_contrast": 1.1, "fog_light_color": Color("#f0dcb4"), "fog_density": 0.0016,
		"sun_light_energy": 0.8, "sun_light_color": Color("#fff6e4"), "dome": Color("#6fb6ee")}

## The eclipse ends: light, paint and water come back, running out from the temple gate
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
			tw.tween_property(_st["dome"], "albedo_color", air[k], 4.0)
		elif k.begins_with("sun_"):
			tw.tween_property(_st["sun"], k.trim_prefix("sun_"), air[k], 4.0)
		else:
			tw.tween_property(_st["env"], k, air[k], 4.0)
	var far := 0.0
	for u: Node3D in Oasis3D._units(lit):
		if u.has_meta("ground"):
			continue
		var wait := minf(3.2, Vector2(u.global_position.x - GATE_AT.x, u.global_position.z - GATE_AT.z).length() / SPREAD)
		far = maxf(far, wait)
		var s := u.scale
		u.visible = false
		var t2 := host.create_tween()
		t2.tween_interval(wait)
		t2.tween_callback(func():
			u.visible = true
			u.scale = s * 0.55)
		t2.tween_property(u, "scale", s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for u: Node3D in Oasis3D._units(old):
		var wait2 := far + 0.5 if u.has_meta("ground") else minf(3.2, Vector2(u.global_position.x - GATE_AT.x, u.global_position.z - GATE_AT.z).length() / SPREAD)
		var t3 := host.create_tween()
		t3.tween_interval(wait2)
		t3.tween_callback(func(): u.visible = false)
	var t4 := host.create_tween()
	t4.tween_interval(far + 1.0)
	t4.tween_callback(old.queue_free)

## One Blender piece. front = the way its face (+Z of the piece) looks; tint: material name
## -> colour (the dark look) or a whole material.
static func _piece(into: Node3D, path: String, at: Vector3, yaw: float, size := 1.0, tint := {}) -> Node3D:
	var ps: PackedScene = load(path + ".glb")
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

## The yaw that turns a piece's face from `at` towards the middle of the court.
static func _to_mid(at: Vector3) -> float:
	return atan2(-at.x, -at.z)

static func _look(host: Node, world: Node3D, dark: bool) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var root := Node3D.new()
	root.name = "EgyptDark" if dark else "EgyptLit"
	world.add_child(root)
	var grey := {"stone": Color("#8b919c"), "stone_light": Color("#9ba1ac"), "stone_dark": Color("#727883"), "dark": Color("#3b4250"),
		"paint_blue": Color("#7a808c"), "paint_red": Color("#858a94"), "paint_green": Color("#7e8590"), "paint_gold": Color("#9096a0"),
		"gold": Color("#8f95a0"), "cloth_a": Color("#b5ab96"), "cloth_b": Color("#a59c88"), "wood": Color("#5b4c40"),
		"wood_dark": Color("#463a31"), "rope": Color("#8d8576"), "clay": Color("#8a6c5e"), "clay_light": Color("#98796a"),
		"clay_dark": Color("#6e564b"), "trunk": Color("#5a5048"), "trunk_ring": Color("#4a423c"), "leaf": Color("#5f6b68"),
		"leaf_light": Color("#70807a"), "dates": Color("#5a5048"), "dates_ripe": Color("#5a5048")}
	# Yahya, Jan 2 2027: the place does NOT turn grey; only the monster is grey. The eclipse
	# dims the light, cloth is torn and walls broken, but every colour stays.
	var tone := false
	var tint := grey if tone else {}
	var c_sand := Color("#8e939c") if tone else Color("#c09a64")
	var c_far := Color("#8a8e98") if tone else Color("#e2c48e")

	# ---- the river: one wide sheet of moving water under everything
	var water := Oasis3D._put(root, "box", Color.WHITE, Vector3(0, -0.5, 0), Vector3(520, 0.02, 520), Vector3.ZERO, false)
	water.material_override = _water(tone)
	water.set_meta("ground", true)
	# ---- the island: sand, long towards the temple
	var island := Oasis3D._put(root, "cyl12", c_sand, Vector3(0, -0.61, -7.0), Vector3(64, 1.2, 84), Vector3.ZERO, false)
	island.mesh = Oasis3D._round(40)
	var sand := StandardMaterial3D.new()
	sand.roughness = 1.0
	sand.albedo_color = c_sand
	if not dark:
		sand.uv1_triplanar = true
		sand.uv1_world_triplanar = true
		sand.uv1_scale = Vector3(0.11, 0.11, 0.11)
		host.call("_sand_noise", sand)
		sand.uv2_world_triplanar = true
	island.material_override = sand
	island.set_meta("ground", true)
	Combo3D.sand_mat = sand
	# the soft wet rim of the island
	var rim := Oasis3D._put(root, "cyl12", c_sand.darkened(0.16), Vector3(0, -0.66, -7.0), Vector3(68, 1.2, 88), Vector3.ZERO, false)
	rim.mesh = Oasis3D._round(40)
	rim.set_meta("ground", true)
	# ---- the paved court: rings of slabs round a plain middle
	var court := Oasis3D._put(root, "cyl12", Color.WHITE, Vector3(0, 0.0, 0), Vector3(2.0 * COURT + 0.9, 0.03, 2.0 * COURT + 0.9), Vector3.ZERO, false)
	court.mesh = Oasis3D._round(48)
	court.material_override = _court(tone)
	court.set_meta("ground", true)
	# the way from the court to the gate
	var way := Oasis3D._put(root, "box", Color("#848a95") if tone else Color("#bf9a64"), Vector3(0, 0.005, -19.0), Vector3(5.2, 0.03, 9.6), Vector3.ZERO, false)
	way.set_meta("ground", true)

	# ---- the temple gate and the two needles
	_piece(root, GLB + "pylon", GATE_AT, 0.0, 1.0, tint)
	for sx: float in [-1.0, 1.0]:
		_piece(root, GLB + "obelisk", Vector3(sx * 10.8, 0, -17.6), 0.0, 1.0, tint)

	# ---- the ring of painted columns, and the two kings at the sides
	for deg: float in [24.0, 47.0, 68.0, 112.0, 138.0]:
		for sx: float in [-1.0, 1.0]:
			var at := Oasis3D._ring_at(deg_to_rad(deg * sx), 16.1)
			_piece(root, GLB + "column", at, rng.randf() * TAU, 1.0, tint)
	for sx: float in [-1.0, 1.0]:
		var at2 := Vector3(sx * 18.6, 0, 0)
		_piece(root, GLB + "statue", at2, _to_mid(at2), 1.0, tint)

	# ---- low block walls round the court, open towards the gate and behind the player
	for q: Array in [[40.0, 20.6, false], [58.0, 20.8, true], [121.0, 20.8, false], [141.0, 20.6, true], [160.0, 20.4, false]]:
		for sx: float in [-1.0, 1.0]:
			var broken: bool = q[2] and (dark or sx < 0.0)
			var at3 := Oasis3D._ring_at(deg_to_rad(q[0] * sx), q[1])
			var w := _piece(root, GLB + ("wall_broken" if broken else "wall"), at3, _to_mid(at3), 1.0, tint)
			if sx < 0.0:
				w.scale.x = -1.0     # mirrored, so the broken end is not on the same side twice

	# ---- market shades with jars and crates, in the four corners behind the columns
	for q2: Array in [[35.0, 18.9], [126.0, 18.7]]:
		for sx: float in [-1.0, 1.0]:
			var at4 := Oasis3D._ring_at(deg_to_rad(q2[0] * sx), q2[1])
			_piece(root, GLB + ("awning_torn" if dark else "awning"), at4, _to_mid(at4), 1.0, tint)
			_piece(root, GLB + "crate", at4 + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.6, 0.6)), rng.randf() * TAU, 0.8, tint)
			var side := Vector3(-at4.z, 0, at4.x).normalized()
			_piece(root, OASIS + ("jars_broken" if dark else "jars"), at4 * 0.93 + side * 2.6 * sx, rng.randf() * TAU, 1.0, tint)
	for q3: Array in [[172.0, 17.2], [-168.0, 17.6], [78.0, 16.9], [-100.0, 16.9]]:
		_piece(root, OASIS + ("jars_broken" if dark and rng.randf() < 0.6 else "jars"), Oasis3D._ring_at(deg_to_rad(q3[0]), q3[1]), rng.randf() * TAU, 0.9, tint)

	# ---- palms along the shore, boats on the sand, reeds at the water
	for p: Array in [[-62.0, 27.0, 7.4], [-70.0, 30.0, 5.8], [64.0, 27.5, 7.0], [74.0, 30.5, 6.0], [-118.0, 27.0, 7.2],
			[-127.0, 29.5, 5.6], [116.0, 27.5, 6.8], [131.0, 29.0, 6.0], [-20.0, 33.5, 6.4], [21.0, 34.0, 6.6],
			[-158.0, 27.5, 6.2], [163.0, 28.0, 6.6]]:
		_piece(root, OASIS + ("palm_dead" if dark and rng.randf() < 0.55 else "palm"), Oasis3D._ring_at(deg_to_rad(p[0]), p[1]), rng.randf() * TAU, p[2] / 6.6, tint)
	for b: Array in [[-86.0, 31.4, 20.0], [96.0, 31.2, -160.0], [104.0, 32.0, -140.0]]:
		_piece(root, GLB + "boat", Oasis3D._ring_at(deg_to_rad(b[0]), b[1]) + Vector3(0, -0.12, 0), deg_to_rad(b[2]), 1.0, tint)
	var c_reed := Color("#69727a") if tone else Color("#5fa03a")
	for i in 46:
		var a := rng.randf() * TAU
		var e := Vector3(sin(a) * 31.2, 0, -cos(a) * 41.2 - 7.0)
		if absf(e.x) < 6.0 and e.z < -30.0:
			continue
		var reed := Node3D.new()
		reed.position = e
		root.add_child(reed)
		for k in 5:
			Oasis3D._put(reed, "prism", c_reed.darkened(rng.randf() * 0.25), Vector3(rng.randf_range(-0.5, 0.5), 0.55, rng.randf_range(-0.5, 0.5)),
				Vector3(0.13, rng.randf_range(0.9, 1.7), 0.04), Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)), false)
	# loose stones and dry tufts on the sand
	for i in 26:
		var at5 := Oasis3D._ring_at(rng.randf() * TAU, rng.randf_range(COURT + 1.2, 27.0))
		var s := rng.randf_range(0.2, 0.55)
		Oasis3D._put(root, "box", (Color("#858b96") if tone else Color("#cfae7c")).darkened(rng.randf() * 0.15), at5 + Vector3(0, s * 0.18, 0), Vector3(s, s * 0.45, s * 0.8), Vector3(0, rng.randf() * TAU, 0))
	for i in 18:
		Oasis3D._grass(root, Oasis3D._ring_at(rng.randf() * TAU, rng.randf_range(COURT + 2.0, 29.0)), Color("#6b727b") if tone else Color("#7fae48"), rng)

	# ---- the far banks: a green strip with palms, and the dunes of the desert behind
	var far_m := Oasis3D._mat(c_far)
	for i in 30:
		var a2 := TAU * i / 30.0 + rng.randf_range(-0.06, 0.06)
		var r2 := rng.randf_range(84.0, 100.0)
		var bank := Oasis3D._put(root, "dune", c_far, Oasis3D._ring_at(a2, r2) + Vector3(0, -0.9, 0), Vector3(rng.randf_range(34.0, 50.0), 2.6, rng.randf_range(20.0, 30.0)), Vector3(0, -a2, 0), false)
		bank.material_override = Oasis3D._mat(Color("#6a737b") if tone else Color("#6fae46"))
		if i % 2 == 0:
			_piece(root, OASIS + ("palm_dead" if dark and i % 4 == 0 else "palm"), Oasis3D._ring_at(a2, r2 - 6.0) + Vector3(0, 0.2, 0), rng.randf() * TAU, rng.randf_range(1.0, 1.5), tint)
	for i in 26:
		var a3 := TAU * i / 26.0 + rng.randf_range(-0.1, 0.1)
		var r3 := rng.randf_range(118.0, 170.0)
		var wd := rng.randf_range(50.0, 86.0)
		var dn := Oasis3D._put(root, "dune", c_far, Oasis3D._ring_at(a3, r3) + Vector3(0, -1.0, 0), Vector3(wd, rng.randf_range(12.0, 24.0), wd * rng.randf_range(0.5, 0.8)), Vector3(0, rng.randf() * TAU, 0), false)
		dn.material_override = far_m

	# ---- the sky
	var sun_at := Vector3(-104, 33, -143)   # left of the gate, where the fight's camera has open sky
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	glow.mesh = qm
	glow.position = sun_at
	glow.scale = Vector3.ONE * (66.0 if dark else 88.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.material_override = _glow(dark)
	root.add_child(glow)
	glow.look_at_from_position(sun_at, Vector3(0, 2, 0), Vector3.UP, true)
	# the eclipse's black disc lies BEHIND his picture of the crown, so the bright ring draws over its edge
	var disc := Oasis3D._put(root, "ball", Color.WHITE, sun_at + (Vector3(0, 2, 0) - sun_at).normalized() * (-2.0 if dark else 2.0), Vector3(23, 23, 2) if dark else Vector3(19, 19, 3), Vector3.ZERO, false)
	disc.look_at_from_position(disc.position, Vector3(0, 2, 0), Vector3.UP, true)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color("#04060a") if dark else Color("#fffbe8")
	sm.disable_fog = true
	disc.material_override = sm
	if dark:
		Oasis3D._motes(root)
		root.add_child(Dust.new())
	else:
		var airy := Node3D.new()
		root.add_child(airy)
		Bits3D.air(airy, 13.5)
		Polish3D.drift(airy, 13.5)
	return root

## The court's paving, drawn by where each point lies: a plain middle, a curb, three rings
## of slabs with joints, each slab a shade of its own.
static func _court(dark: bool) -> ShaderMaterial:
	if _court_code == null:
		_court_code = Shader.new()
		_court_code.code = "shader_type spatial;
uniform vec3 base : source_color = vec3(0.86, 0.73, 0.52);
uniform vec3 joint : source_color = vec3(0.66, 0.52, 0.34);
uniform vec3 curb : source_color = vec3(0.92, 0.8, 0.6);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(wp.xz);
	float a = atan(wp.x, wp.z) / 6.2831853 + 0.5;
	vec3 c = base;
	float line = 0.0;
	// ring edges (metres) and slabs per ring
	float e0 = 4.7; float e1 = 5.3; float e2 = 8.3; float e3 = 11.4; float e4 = 14.4;
	if (r < e0) {
		c = base * (0.97 + 0.05 * hash(floor(wp.xz * 0.45)));
	} else if (r < e1) {
		c = curb;
		line = max(line, 1.0 - smoothstep(0.0, 0.05, min(r - e0, e1 - r)));
		float s = fract(a * 16.0);
		line = max(line, 1.0 - smoothstep(0.0, 0.05, min(s, 1.0 - s) * 6.2831853 * r / 16.0));
	} else if (r < e4) {
		float n = r < e2 ? 14.0 : (r < e3 ? 20.0 : 26.0);
		float lo = r < e2 ? e1 : (r < e3 ? e2 : e3);
		float hi = r < e2 ? e2 : (r < e3 ? e3 : e4);
		float off = r < e2 ? 0.0 : (r < e3 ? 0.5 : 0.25);
		float s = a * n + off;
		float id = floor(s);
		c = base * (0.9 + 0.16 * hash(vec2(id, n)));
		line = max(line, 1.0 - smoothstep(0.0, 0.06, min(r - lo, hi - r)));
		float f = fract(s);
		line = max(line, 1.0 - smoothstep(0.0, 0.06, min(f, 1.0 - f) * 6.2831853 * r / n));
	} else {
		c = curb * 0.96;
		line = max(line, 1.0 - smoothstep(0.0, 0.05, r - e4));
	}
	ALBEDO = mix(c, joint, line * 0.85);
	ROUGHNESS = 1.0;
}"
	var m := ShaderMaterial.new()
	m.shader = _court_code
	if dark:
		m.set_shader_parameter("base", Color("#8d939e"))
		m.set_shader_parameter("joint", Color("#646a76"))
		m.set_shader_parameter("curb", Color("#9ea4af"))
	else:
		m.set_shader_parameter("base", Color("#b89664"))
		m.set_shader_parameter("joint", Color("#785834"))
		m.set_shader_parameter("curb", Color("#cfae78"))
	return m

## The Nile: two layers of noise sliding over each other; blue and bright by day, slate
## under the eclipse.
static func _water(dark: bool) -> ShaderMaterial:
	if _water_code == null:
		_water_code = Shader.new()
		_water_code.code = "shader_type spatial;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
uniform vec2 flow = vec2(0.03, 0.09);
uniform vec3 deep : source_color = vec3(0.1, 0.38, 0.74);
uniform vec3 mid : source_color = vec3(0.24, 0.6, 0.9);
uniform vec3 crest : source_color = vec3(0.86, 0.95, 1.0);
uniform float glow = 0.2;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(n, wp.xz * 0.05 - TIME * flow).r;
	float b = texture(n, wp.xz * 0.11 - TIME * flow * 1.7 + vec2(0.37, 0.11)).r;
	float k = a * 0.55 + b * 0.45;
	vec3 c = mix(deep, mid, smoothstep(0.36, 0.6, k));
	c = mix(c, crest, smoothstep(0.66, 0.72, k));
	ALBEDO = c;
	ROUGHNESS = 0.14;
	METALLIC = 0.12;
	EMISSION = c * glow;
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
	if dark:
		m.set_shader_parameter("deep", Color("#34404f"))
		m.set_shader_parameter("mid", Color("#4a5768"))
		m.set_shader_parameter("crest", Color("#8896a8"))
		m.set_shader_parameter("glow", 0.1)
	return m

## The light round the sun: a wide soft glow by day, a thin pale crown round the black
## disc of the eclipse.
static func _glow(dark: bool) -> ShaderMaterial:
	if _glow_code == null:
		_glow_code = Shader.new()
		_glow_code.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.8);
uniform float inner = 0.1;
uniform float power = 2.2;
uniform float rays = 0.0;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	float g = pow(clamp(1.0 - (r - inner) / (1.0 - inner), 0.0, 1.0), power);
	float an = atan(p.y, p.x);
	g *= 1.0 + rays * (0.5 + 0.5 * sin(an * 9.0)) * (0.5 + 0.5 * sin(an * 5.0 + 1.3));
	ALBEDO = tint * g;
	ALPHA = clamp(g, 0.0, 1.0);
}"
	var m := ShaderMaterial.new()
	if dark:
		# Yahya's Gemini picture of the eclipse (Jan 2 2027): black is empty sky, the rest is light
		var em := ShaderMaterial.new()
		em.shader = Shader.new()
		em.shader.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D pic : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(pic, UV).rgb;
	float edge = 1.0 - smoothstep(0.42, 0.5, length(UV - vec2(0.5)));
	ALBEDO = c * edge * (1.0 + 0.06 * sin(TIME * 0.9));
	ALPHA = 1.0;
}"
		em.set_shader_parameter("pic", load("res://assets/art/b3d/sky/eclipse_sun.jpg"))
		return em
	m.shader = _glow_code
	m.set_shader_parameter("tint", Color("#fff2c4"))
	m.set_shader_parameter("inner", 0.12)
	m.set_shader_parameter("power", 2.4)
	return m


## The dust of the eclipse, from Yahya's Gemini sheet (Jan 2 2027): pale ash in six solid
## shapes of flat facets: long veils, low banks, curling wisps, flat sheets on the ground,
## rising threads and loose flecks. Each is built once with its own random line, drifts
## slowly round the court and sways; none is like the next.
class Dust extends Node3D:
	var t := 0.0
	var bits: Array = []
	var code: Shader

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 2027
		code = Shader.new()
		code.code = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float thick = 0.4;
uniform float ph = 0.0;
void vertex() {
	VERTEX.y += sin(TIME * 0.55 + VERTEX.x * 0.7 + ph) * 0.07;
	VERTEX.z += sin(TIME * 0.4 + VERTEX.x * 0.45 + ph * 1.7) * 0.09;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * thick;
}"
		var n := 12 if Bits3D.lite else 26
		for i in n:
			var kind: String = ["veil", "bank", "sheet", "veil", "wisp", "thread", "sheet"][rng.randi() % 7]
			var mi := MeshInstance3D.new()
			mi.mesh = _shape(kind, rng)
			var m := ShaderMaterial.new()
			m.shader = code
			m.set_shader_parameter("thick", rng.randf_range(0.3, 0.55))
			m.set_shader_parameter("ph", rng.randf() * TAU)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var tall := kind == "wisp" or kind == "thread"
			bits.append({"n": mi, "a": rng.randf() * TAU, "r": rng.randf_range(6.0, 19.0) if tall else rng.randf_range(2.5, 17.0),
				"v": rng.randf_range(0.012, 0.045) * (1.0 if rng.randf() < 0.5 else -1.0), "ph": rng.randf() * TAU,
				"y": 0.0 if tall else (0.06 if kind == "sheet" else rng.randf_range(0.25, 0.8)), "turn": rng.randf() * TAU, "tall": tall})
		# loose flecks of ash turning in the air
		var p := CPUParticles3D.new()
		p.amount = 26 if Bits3D.lite else 60
		p.lifetime = 7.0
		p.preprocess = 7.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(15, 1.2, 15)
		p.position = Vector3(0, 1.4, 0)
		p.gravity = Vector3(0.12, -0.05, 0.05)
		p.initial_velocity_min = 0.05
		p.initial_velocity_max = 0.3
		p.spread = 180.0
		p.angular_velocity_min = -90.0
		p.angular_velocity_max = 90.0
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		var pm := PrismMesh.new()
		pm.size = Vector3(0.09, 0.08, 0.012)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(0.86, 0.84, 0.8, 0.8)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.material = fm
		p.mesh = pm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)

	## One dust shape: a ribbon of flat facets along a wandering line, thin at both ends.
	func _shape(kind: String, rng: RandomNumberGenerator) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var layers := 3 if kind == "bank" else 2
		for l in layers:
			var segs := rng.randi_range(9, 14)
			var length := rng.randf_range(4.0, 8.5)
			var wave := rng.randf_range(0.7, 1.6)
			var amp := rng.randf_range(0.15, 0.5)
			var wide := rng.randf_range(0.3, 0.6)
			var off := Vector3(rng.randf_range(-0.6, 0.6), 0.22 * float(l), rng.randf_range(-0.35, 0.35))
			var p0 := rng.randf() * TAU
			var a_pts: Array = []
			var b_pts: Array = []
			for k in segs + 1:
				var u := float(k) / float(segs)
				var mid: Vector3
				var w: Vector3
				var full := sin(PI * u)
				match kind:
					"sheet":
						mid = Vector3((u - 0.5) * length, 0.0, sin(u * TAU * wave + p0) * amp) + off * Vector3(1, 0.25, 2.5)
						w = Vector3(0, 0, 0.5 + 1.1 * full * wide * 2.0)
					"wisp":
						mid = Vector3(sin(u * 5.2 + p0) * (0.25 + 0.5 * u), u * (1.6 + 0.5 * float(l)), cos(u * 4.1 + p0) * 0.3 * u) + off * 0.3
						w = Vector3(0.1 + 0.38 * full, 0, 0.05)
					"thread":
						mid = Vector3(sin(u * 7.0 + p0) * 0.22 * (0.4 + u), u * (2.6 + 0.8 * float(l)), cos(u * 5.5 + p0) * 0.2 * u) + off * 0.25
						w = Vector3(0.05 + 0.2 * full, 0, 0.03)
					"bank":
						mid = Vector3((u - 0.5) * length, 0.1 + absf(sin(u * PI * (2.0 + float(l)) + p0)) * (0.3 + amp) * full, 0.0) + off
						w = Vector3(0, 0.25 + 0.5 * full, 0)
					_:
						mid = Vector3((u - 0.5) * length, sin(u * TAU * wave + p0) * amp, sin(u * 4.0 + p0) * 0.3) + off
						w = Vector3(0, 0.1 + wide * full, 0)
				var jig := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.06, 0.06), rng.randf_range(-0.08, 0.08))
				a_pts.append(mid - w * 0.5 + jig)
				b_pts.append(mid + w * 0.5 - jig)
			for k in segs:
				var u0 := float(k) / float(segs)
				var u1 := float(k + 1) / float(segs)
				var al0 := pow(sin(PI * u0), 0.8)
				var al1 := pow(sin(PI * u1), 0.8)
				for tri: Array in [[a_pts[k], b_pts[k], b_pts[k + 1], al0, al0, al1], [a_pts[k], b_pts[k + 1], a_pts[k + 1], al0, al1, al1]]:
					# every facet its own shade of pale ash, as on his sheet
					var sh := rng.randf_range(0.72, 0.9)
					var c := Color(sh, sh * 0.975, sh * 0.93)
					for q in 3:
						c.a = tri[3 + q]
						st.set_color(c)
						st.add_vertex(tri[q])
		return st.commit()

	func _process(dt: float) -> void:
		t += dt
		for b: Dictionary in bits:
			var a: float = b["a"] + t * b["v"]
			var r: float = b["r"] + sin(t * 0.17 + b["ph"]) * 1.4
			var n: MeshInstance3D = b["n"]
			n.position = Vector3(sin(a) * r, b["y"] + (0.0 if b["tall"] else sin(t * 0.3 + b["ph"]) * 0.08), -cos(a) * r)
			n.rotation.y = b["turn"] + (t * 0.12 if b["tall"] else -a)
