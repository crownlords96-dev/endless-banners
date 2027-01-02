class_name Castle3D
## The Arena: the round courtyard of an Arab castle at sunset, built from Yahya's three
## Gemini pictures (Jan 1 2027). Same size as the sand arena it replaces: the wall stands
## Battle3D.ARENA_R (19 m) from the centre, the fight keeps to WALK_R (13.5 m).
## 24 ring pieces made in Blender (tools/castle_blender.py): two gates that face each
## other (the far one is the opponent's, the near one the player's), four round towers,
## two storeys of arches, two square blocks with lattice balconies, walls with banners. Every piece is a real 3D shape.

const GLB := "res://assets/3d/arena/castle/"
const N := 24
const R := 19.0
const FLOOR_R := 13.9        # the paved round; sand lies between it and the wall
const SUN_YAW := -142.0
const SUN_PITCH := -24.0      # low evening sun: the fighters throw long shadows over the paving (was -30)

static var _st := {}         # the place as built: the two gates' door leaves
static var _sky: Shader = null
static var _floor: Shader = null
static var _stone: Shader = null
static var _stones := {}

## Cut stone: the flat colour of a Blender piece gets courses of blocks, each a little
## lighter or darker, with thin joints between them. Drawn by place in the world, so the
## courses run on from one piece into the next.
static func _stone_mat(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if _stones.has(key):
		return _stones[key]
	if _stone == null:
		_stone = Shader.new()
		_stone.code = "shader_type spatial;
uniform vec3 col : source_color = vec3(0.8, 0.68, 0.5);
varying vec3 wp;
varying vec3 wn;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 c = col;
	if (abs(n.y) < 0.6) {
		vec2 uv = vec2(dot(wp, normalize(vec3(-n.z, 0.0, n.x))), wp.y);
		float course = floor(uv.y / 0.5);
		uv.x += mod(course, 2.0) * 0.55;
		float cell = floor(uv.x / 1.1);
		vec2 f = vec2(fract(uv.x / 1.1) * 1.1, fract(uv.y / 0.5) * 0.5);
		float joint = min(min(f.x, 1.1 - f.x), min(f.y, 0.5 - f.y));
		float fade = clamp(0.02 / (fwidth(uv.y) + 0.0001), 0.0, 1.0);
		float line = (1.0 - smoothstep(0.012, 0.035, joint)) * fade;
		float tone = hash(vec2(cell, course));
		c *= 0.94 + 0.1 * tone;
		c *= mix(1.0, 0.88, step(0.9, hash(vec2(cell + 7.0, course * 3.0))) * fade);
		c = mix(c, col * 0.68, line * 0.55);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}"
	var m := ShaderMaterial.new()
	m.shader = _stone
	m.set_shader_parameter("col", c)
	_stones[key] = m
	return m

static func _at(a: float, r: float, y := 0.0) -> Vector3:
	return Vector3(sin(a) * r, y, -cos(a) * r)

## One Blender piece, standing at angle a (0 = the far side) and looking at the centre.
static func _piece(into: Node3D, file: String, a: float, r: float, y := 0.0, size := 1.0, turn := 0.0) -> Node3D:
	var ps: PackedScene = load(GLB + file + ".glb")
	var n: Node3D = ps.instantiate()
	n.position = _at(a, r, y)
	n.rotation.y = -a + turn
	n.scale = Vector3.ONE * size
	into.add_child(n)
	if file in ["wall", "arcade", "tower", "gate", "block", "keep"] and not Bits3D.lite:
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if m != null and m.resource_name.begins_with("stone"):
					mi.set_surface_override_material(i, _stone_mat(m.albedo_color))
	return n

## A point given in a ring piece's own metres: x along the wall (right, seen from the
## centre), out from the wall's face towards the centre, and up.
static func _on_wall(a: float, x: float, out: float, y: float) -> Vector3:
	var p := _at(a, R - out, y)
	return p + Vector3(cos(a), 0, sin(a)) * x

## The same castle by night (Yahya, Jan 2: "at random"): a moon for the sun, stars, and
## the fire bowls and lanterns lighting the yard. Set before build().
static var night := false

static func build(host: Node, world: Node3D) -> void:
	Oasis3D._mats.clear()
	Polish3D._torches.clear()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#e3a58c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a596c8")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color("#f0b48c")
	env.fog_density = 0.0028
	if night:
		env.background_color = Color("#141c38")
		env.ambient_light_color = Color("#6f82c8")
		env.ambient_light_energy = 0.62
		env.fog_light_color = Color("#1c2748")
		env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(SUN_PITCH, SUN_YAW, 0)
	sun.light_color = Color("#ffbb7c")
	sun.light_energy = 0.92
	if night:
		# the moon stands higher and cooler than the evening sun
		sun.rotation_degrees = Vector3(-38.0, SUN_YAW, 0)
		sun.light_color = Color("#a9bdff")
		sun.light_energy = 0.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 46.0
	Polish3D.sun(sun)
	world.add_child(sun)
	var root := Node3D.new()
	root.name = "Castle"
	world.add_child(root)
	_sky_dome(root, sun)
	_ground(host, root)
	_ring(root)
	_props(root)
	_beyond(root)
	_join(root)
	_hide_behind(root)
	# the people of the castle watch from the walls, the galleries and the gatehouses
	host.set("crowd_mat", Crowd3D.build(world, crowd_places(), 0.72))

# ---------------------------------------------------------------- sky
static func _sky_dome(root: Node3D, sun: DirectionalLight3D) -> void:
	if _sky == null:
		_sky = Shader.new()
		_sky.code = "shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform float night = 0.0;
varying vec3 dir;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { dir = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz * vec3(1.0, 1.4, 1.0)); }
void fragment() {
	vec3 d = normalize(dir);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 gold = vec3(0.97, 0.76, 0.5);
	vec3 rose = vec3(0.85, 0.56, 0.58);
	vec3 violet = vec3(0.45, 0.38, 0.7);
	vec3 c = mix(gold, rose, smoothstep(0.0, 0.2, h));
	c = mix(c, violet, smoothstep(0.12, 0.5, h));
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	c += vec3(0.5, 0.3, 0.1) * pow(s, 6.0) * 0.55;          // the warm air round the sun
	c = mix(c, vec3(1.0, 0.86, 0.6), smoothstep(0.9988, 0.9992, s));   // its disc
	if (night > 0.5) {
		c = mix(vec3(0.16, 0.2, 0.4), vec3(0.03, 0.045, 0.13), smoothstep(0.0, 0.55, h));
		// stars: one to a cell of the sky, each its own size and brightness, a slow twinkle
		vec2 cell = vec2(atan(d.x, d.z) * 38.0, h * 60.0);
		vec2 id = floor(cell);
		float r = hash(id);
		float star = smoothstep(0.16 * r, 0.0, length(fract(cell) - vec2(0.5) - (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.6));
		c += vec3(0.9, 0.93, 1.0) * star * step(0.72, r) * (0.55 + 0.45 * sin(TIME * (0.6 + r) + r * 40.0)) * smoothstep(0.04, 0.2, h);
		c += vec3(0.25, 0.3, 0.5) * pow(s, 10.0) * 0.5;                      // the glow round the moon
		c = mix(c, vec3(0.93, 0.95, 1.0), smoothstep(0.9975, 0.9982, s));    // the moon
	}
	ALBEDO = c;
}"
	var dome := Oasis3D._put(root, "ball", Color.WHITE, Vector3.ZERO, Vector3(420, 300, 420), Vector3.ZERO, false)
	var m := ShaderMaterial.new()
	m.shader = _sky
	# the disc sits low on the horizon, under the light's own height, as an evening sun does
	var low := sun.basis.z
	low.y = 0.0
	m.set_shader_parameter("sun_dir", (low.normalized() + Vector3(0, 0.38 if night else 0.11, 0)).normalized())
	m.set_shader_parameter("night", 1.0 if night else 0.0)
	dome.material_override = m
	# a few thin flat clouds, lit from below
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := rng.randf_range(-1.9, 1.9)
		var at := _at(a, rng.randf_range(150, 210), rng.randf_range(34, 70))
		var cl := Node3D.new()
		cl.position = at
		cl.rotation.y = -a
		root.add_child(cl)
		for k in 3:
			var p := Oasis3D._put(cl, "dune", Color("#f3b0a0"), Vector3(rng.randf_range(-9, 9), k * 0.9, 0), Vector3(rng.randf_range(16, 30), rng.randf_range(1.6, 2.6), 6), Vector3.ZERO, false)
			var cm := StandardMaterial3D.new()
			cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cm.albedo_color = Color("#f6b9a4") if k else Color("#d592a0")
			if night:
				cm.albedo_color = Color("#2b3760") if k else Color("#1d2748")
			cm.disable_fog = true
			p.material_override = cm

# ---------------------------------------------------------------- ground
static func _ground(host: Node, root: Node3D) -> void:
	if _floor == null:
		_floor = Shader.new()
		_floor.code = "shader_type spatial;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
uniform float edge = 13.9;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// distance to the outline of a square of half-size s
float sq(vec2 p, float s) { return abs(max(abs(p.x), abs(p.y)) - s); }
void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float big = texture(n, p * 0.021).r;
	float fine = texture(n, p * 0.13 + 3.7).r;
	// rings of tiles: where each ring ends, and how many tiles it has
	float r0 = 0.0; float r1 = 2.3; float cnt = 1.0; float id = 0.0;
	if (r > 2.3) { r0 = 2.3; r1 = 4.3; cnt = 10.0; id = 1.0; }
	if (r > 4.3) { r0 = 4.3; r1 = 6.5; cnt = 16.0; id = 2.0; }
	if (r > 6.5) { r0 = 6.5; r1 = 8.8; cnt = 22.0; id = 3.0; }
	if (r > 8.8) { r0 = 8.8; r1 = 11.1; cnt = 28.0; id = 4.0; }
	if (r > 11.1) { r0 = 11.1; r1 = 13.2; cnt = 34.0; id = 5.0; }
	if (r > 13.2) { r0 = 13.2; r1 = edge; cnt = 48.0; id = 6.0; }
	float t = (ang / 6.2831853 + 0.5) * cnt + mod(id, 2.0) * 0.5;
	float cell = floor(t);
	float joint = min(r - r0, r1 - r);
	if (id > 0.5) { joint = min(joint, min(fract(t), 1.0 - fract(t)) * 6.2831853 * r / cnt); }
	float tone = hash(vec2(cell, id * 7.0));
	vec3 tile = mix(vec3(0.53, 0.46, 0.39), vec3(0.65, 0.57, 0.47), tone);
	tile = mix(tile, tile * vec3(0.93, 0.9, 0.96), step(0.78, hash(vec2(cell + 3.0, id))));
	tile *= 0.92 + 0.16 * fine;
	if (id > 5.5) { tile *= 0.9; }
	// the star in the middle: two squares, one turned, cut into the stone
	vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.70710678;
	float star = min(sq(p, 1.25), sq(q, 1.25));
	star = min(star, abs(r - 0.82));
	float line = 1.0 - smoothstep(0.02, 0.05, joint);
	if (r < 2.3) { line = max(line, 1.0 - smoothstep(0.03, 0.065, star)); }
	vec3 c = mix(tile, vec3(0.33, 0.27, 0.23), line * 0.7);
	// sand: all of it outside the round, and blown in over its edge in places
	float drift = r + (big - 0.5) * 5.5 + (fine - 0.5) * 0.7;
	float sand = smoothstep(edge - 0.6, edge + 0.2, max(drift, r - 0.9));
	sand = max(sand, step(edge, r));
	vec3 sc = mix(vec3(0.76, 0.6, 0.41), vec3(0.85, 0.7, 0.49), big) * (0.94 + 0.12 * fine);
	ALBEDO = mix(c, sc, sand);
	ROUGHNESS = 1.0;
}"
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = noise
	var fm := ShaderMaterial.new()
	fm.shader = _floor
	fm.set_shader_parameter("n", nt)
	fm.set_shader_parameter("edge", FLOOR_R)
	var g := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(64, 64)
	g.mesh = pl
	g.material_override = fm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	# what a broken slab of this floor is made of (ground-slam moves lift pieces of it)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#b79c7c")
	sm.roughness = 1.0
	Combo3D.sand_mat = sm
	# the desert outside the walls
	var wide := Oasis3D._put(root, "cyl12", Color("#d9ad74"), Vector3(0, -0.08, 0), Vector3(520, 0.1, 520), Vector3.ZERO, false)
	wide.set_meta("ground", true)

# ---------------------------------------------------------------- the ring of walls
const TOWERS := [2, 10]
const ARCHES := [3, 4, 5]
const BANNER_COLS := ["#b5302c", "#1f8f8c", "#e0a22c"]
const GATE_COLS := ["#b5302c", "#1f8f8c"]      # the far gate flies red, the near one teal

static func _ring(root: Node3D) -> void:
	_st = {"doors": [], "grilles": [], "banners": [[], []], "fires": [[], []], "all_fires": [], "shafts": [null, null], "breaks": []}
	for k in N:
		var a := TAU * k / N
		var side: int = k if k <= N / 2 else N - k      # the same piece on both sides of the gate line
		var left := k > N / 2
		if k == 0 or k == N / 2:
			var g := _piece(root, "gate", a, R - 0.6)
			_st["doors"].append([g.find_child("door_l", true, false), g.find_child("door_r", true, false)])
			_st["grilles"].append(g.find_child("grille", true, false))
			for s: float in [-1.0, 1.0]:
				var bm := _banner(root, _on_wall(a, s * 3.05, 0.78, 6.35), a, Color(GATE_COLS[0 if k == 0 else 1]), float(k) + s)
				(_st["banners"][0 if k == 0 else 1] as Array).append(bm)
		elif side in TOWERS:
			_piece(root, "tower", a, R + 1.25)
		elif side in ARCHES:
			_piece(root, "arcade", a, R)
			if side != 4:
				_lantern(root, _on_wall(a, 0.0, 0.05, 6.55), a)
		elif side == 6:
			_piece(root, "block", a, R)
			(_piece(root, "balcony", a, R) as Node3D).position = _on_wall(a, 0.0, 0.86, 4.7)
			(_piece(root, "door_small", a, R) as Node3D).position = _on_wall(a, 0.0, 0.86, 0.0)
			for s: float in [-1.0, 1.0]:
				_lantern(root, _on_wall(a, s * 1.95, 0.86, 3.5), a)
		else:
			_piece(root, "wall", a, R)
			if side in [7, 8, 9]:
				_banner(root, _on_wall(a, 0.0, 0.16, 5.5), a, Color(BANNER_COLS[(side - 7 + (1 if left else 0)) % 3]), float(k))
			if side in [7, 9]:
				_lantern(root, _on_wall(a, 2.1 if side == 7 else -2.1, 0.0, 4.0), a)

static func _lantern(root: Node3D, at: Vector3, a: float) -> void:
	var n := _piece(root, "lantern", a, R)
	n.position = at
	var l := OmniLight3D.new()
	l.light_color = Color("#ffc36a")
	l.light_energy = 1.1
	l.omni_range = 5.5
	l.shadow_enabled = false
	l.position = at + Vector3(sin(a), 0, -cos(a)) * -0.8 + Vector3(0, -0.8, 0)
	if not Bits3D.lite:
		root.add_child(l)

## A long cloth banner on a bar: plain colour, a darker edge, a pointed foot. It sways.
static func _banner(root: Node3D, at: Vector3, a: float, col: Color, ph: float) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.62
	var long := 2.5
	var rows := 10
	var edge := col.darkened(0.32)
	for r in rows:
		for c in 4:
			var x0 := -w + 2.0 * w * c / 4.0
			var x1 := -w + 2.0 * w * (c + 1) / 4.0
			var y0 := -long * r / rows
			var y1 := -long * (r + 1) / rows
			var cc := edge if (c == 0 or c == 3 or r == 0) else col
			for v: Vector3 in [Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0)]:
				st.set_color(cc)
				st.add_vertex(v)
	for k in 3:
		st.set_color(edge)
		st.add_vertex([Vector3(-w, -long, 0), Vector3(w, -long, 0), Vector3(0, -long - 0.55, 0)][k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = Oasis3D._cloth_code()
	m.set_shader_parameter("ph", ph * 1.7)
	m.set_shader_parameter("wall", 1.0)      # never back into the stone behind it
	mi.material_override = m
	mi.position = at
	mi.rotation.y = -a
	root.add_child(mi)
	var bar := Oasis3D._put(root, "cyl6", Color("#4b3124"), at, Vector3(0.07, 1.6, 0.07), Vector3(0, -a, PI / 2))
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# ---------------------------------------------------------------- things at the foot of the wall
static func _props(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	var n := 0
	for side: float in [-1.0, 1.0]:
		# fire bowls: two at each gate, two more along each side
		for d: Array in [[10.5, 16.0], [74.0, 16.8], [106.0, 16.8], [169.5, 16.0]]:
			var a := deg_to_rad(d[0]) * side
			var bowl := _piece(root, "bowl", a, d[1])
			bowl.set_meta("fades", true)
			var top := _at(a, d[1], 1.64)
			var before := root.get_child_count()
			Bits3D.torch(root, top)
			# the flame itself, kept so it can leap (CastleFx.flare)
			if root.get_child_count() > before:
				var fl := root.get_child(before)
				(_st["all_fires"] as Array).append(fl)
				if float(d[0]) < 20.0:
					(_st["fires"][0] as Array).append(fl)
				elif float(d[0]) > 160.0:
					(_st["fires"][1] as Array).append(fl)
			Polish3D.halo(root, top, n)
			n += 1
			# a flame cannot be half seen through: it goes while its bowl is
			var fire: Array = []
			for c in root.get_children().slice(before):
				fire.append_array(c.find_children("*", "GeometryInstance3D", true, false))
				if c is GeometryInstance3D:
					fire.append(c)
			for m in bowl.find_children("*", "MeshInstance3D", true, false):
				m.set_meta("goes_along", fire)
			if night and not Bits3D.lite:
				# by night each bowl lights the stone and the paving round it
				var fl2 := OmniLight3D.new()
				fl2.position = top + Vector3(0, 0.5, 0)
				fl2.light_color = Color("#ff9a4a")
				fl2.light_energy = 2.2
				fl2.omni_range = 9.5
				fl2.omni_attenuation = 1.3
				fl2.shadow_enabled = false
				root.add_child(fl2)
		for d: Array in [[21.5, 16.9, 0.62], [158.5, 16.9, 0.62]]:
			var a := deg_to_rad(d[0]) * side
			_piece(root, "planter", a, d[1], 0.0, 1.0, rng.randf_range(-0.2, 0.2)).set_meta("fades", true)
			var palm: Node3D = (load(Oasis3D.GLB + "palm.glb") as PackedScene).instantiate()
			palm.position = _at(a, d[1], 0.6)
			palm.rotation.y = rng.randf() * TAU
			palm.scale = Vector3.ONE * float(d[2])
			palm.set_meta("fades", true)
			root.add_child(palm)
		for d: Array in [[66.0, 17.9], [127.0, 18.0]]:
			_small(_piece(root, "rack", deg_to_rad(d[0]) * side, d[1])).set_meta("fades", true)
		for d: Array in [[112.0, 17.9, 0.0], [114.4, 18.1, 0.0], [113.2, 18.0, 0.82], [136.0, 18.2, 0.0]]:
			var c := _piece(root, "crate", deg_to_rad(d[0]) * side, d[1], d[2], 0.9 if d[2] > 0.0 else 1.0, rng.randf_range(-0.5, 0.5))
			c.set_meta("prop", true)
			_small(c)
		for d: Array in [[60.0, 18.1], [142.0, 18.2]]:
			var j: Node3D = (load(Oasis3D.GLB + "jars.glb") as PackedScene).instantiate()
			var a := deg_to_rad(d[0]) * side
			j.position = _at(a, d[1])
			j.rotation.y = -a + PI
			root.add_child(_small(j))
	_small(_piece(root, "trough", deg_to_rad(120.0), 18.1, 0.0, 1.0, 0.0))
	# at the very edge of the paving, where a thrown fighter lands: jars and crates that
	# break under him (Yahya, Jan 2). Clear of the two ways in from the gates.
	for d: Array in [[52.0, "crate"], [-128.0, "crate"], [-56.0, "jar"], [124.0, "jar"]]:
		var a := deg_to_rad(d[0])
		var grp := Node3D.new()
		grp.position = _at(a, BREAK_R)
		grp.rotation.y = -a + rng.randf_range(-0.4, 0.4)
		root.add_child(grp)
		if String(d[1]) == "crate":
			for c: Array in [[-0.45, 0.0, 0.0, 1.0], [0.5, 0.0, 0.12, 0.9], [0.0, 0.82, -0.05, 0.8]]:
				var cr: Node3D = (load(GLB + "crate.glb") as PackedScene).instantiate()
				cr.position = Vector3(c[0], c[1], c[2])
				cr.rotation.y = rng.randf_range(-0.5, 0.5)
				cr.scale = Vector3.ONE * float(c[3])
				grp.add_child(cr)
		else:
			var j: Node3D = (load(Oasis3D.GLB + "jars.glb") as PackedScene).instantiate()
			j.scale = Vector3.ONE * 1.5
			grp.add_child(j)
		(_st["breaks"] as Array).append({"node": grp, "at": grp.position, "kind": String(d[1])})

# ---------------------------------------------------------------- beyond the walls
static func _beyond(root: Node3D) -> void:
	for d: Array in [[-24.0, 52.0, 1.0, 0.3], [31.0, 58.0, 1.15, -0.5], [-70.0, 64.0, 0.9, 1.0], [96.0, 70.0, 1.0, 2.2]]:
		_piece(root, "keep", deg_to_rad(d[0]), d[1], 0.0, d[2], d[3])
	for d: Array in [[-42.0, 34.0, 1.35], [44.0, 36.0, 1.3], [-8.0, 40.0, 1.2], [128.0, 38.0, 1.3], [-120.0, 37.0, 1.3]]:
		_piece(root, "tower", deg_to_rad(d[0]), d[1], 0.0, d[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var far := rng.randf_range(120, 215)
		var tall := rng.randf_range(10, 26)
		Oasis3D._put(root, "dune", Color("#dba572").lerp(Color("#c98a6e"), rng.randf()), _at(a, far, -tall * 0.25), Vector3(rng.randf_range(90, 150), tall, rng.randf_range(50, 80)), Vector3(0, -a + rng.randf_range(-0.4, 0.4), 0), false)

# ---------------------------------------------------------------- what need not be drawn
## The ring of walls hides what stands outside it: one box in the thickness of each piece (the
## solid back of the arches too), none at the two gates, which open. Only these big blocks.
static func _hide_behind(root: Node3D) -> void:
	for k in N:
		if k == 0 or k == N / 2:
			continue
		var box := BoxOccluder3D.new()
		box.size = Vector3(5.5, 6.8, 0.5)
		var o := OccluderInstance3D.new()
		o.occluder = box
		o.position = _at(TAU * k / N, R + 2.3, 3.4)
		o.rotation.y = -TAU * k / N
		root.add_child(o)

## Every stone of the ring was a draw of its own, several for each piece. What never moves is joined
## here: one mesh for each material in each quarter of the yard, so the quarters out of view are
## still left out. Gate leaves, grates, banners, flames and whatever fades stay as they are.
const JOINED := ["wall", "arcade", "tower", "block", "gate", "balcony", "door_small", "lantern", "keep"]
static func _join(root: Node3D) -> void:
	var tools := {}
	var mats := {}
	var used: Array = []
	for n in root.get_children():
		var file := n.scene_file_path.get_file().get_basename()
		if not file in JOINED:
			continue
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm.begins_with("door_l") or nm.begins_with("door_r") or nm.begins_with("grille") or not mi.visible or mi.mesh == null:
				continue
			var at := mi.transform
			var p := mi.get_parent()
			while p != root:
				at = (p as Node3D).transform * at
				p = p.get_parent()
			var far := (n as Node3D).position.length() > R + 5.0
			var q := 9 if far else int(fposmod(atan2(at.origin.x, -at.origin.z) + PI * 0.25, TAU) / (PI * 0.5))
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				var b := m as BaseMaterial3D
				var look := str(m.get_instance_id()) if b == null else "%s %s %s %.2f %.2f" % [b.resource_name, b.albedo_color.to_html(), b.emission if b.emission_enabled else "", b.roughness, b.metallic]
				var key := "%d %d %s" % [q, mi.cast_shadow, look]
				if not tools.has(key):
					tools[key] = SurfaceTool.new()
					mats[key] = [m, mi.cast_shadow, far]
				(tools[key] as SurfaceTool).append_from(mi.mesh, i, at)
			used.append(mi)
	for key: String in tools:
		var one := MeshInstance3D.new()
		one.mesh = (tools[key] as SurfaceTool).commit()
		one.material_override = mats[key][0]
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mats[key][2] else mats[key][1]
		root.add_child(one)
	for mi: MeshInstance3D in used:
		mi.mesh = null        # the node stays where others look for it

## Small furniture at the foot of the wall: not drawn from the other side of the yard.
static func _small(n: Node3D) -> Node3D:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 29.0
		g.visibility_range_end_margin = 2.0
	return n

## What can come between the camera and the fighter: the fire bowls, planters, palms and racks.
static func in_the_way(world: Node3D) -> Array:
	return world.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool:
		var p := m
		while p != null and p != world:
			if p.has_meta("fades"):
				return true
			p = p.get_parent()
		return false)

# ---------------------------------------------------------------- the crowd
## Where people stand to watch: behind the battlements of every wall, arcade, block and
## gatehouse (two rows, the back one a step higher) and at the rail of the upper gallery.
## Crowd3D draws each as a figure from the waist up, which is what shows over a parapet.
static func crowd_places() -> Array:
	var out: Array = []
	for k in N:
		var a := TAU * k / N
		var side: int = k if k <= N / 2 else N - k
		if side in TOWERS:
			continue
		var top := 7.22
		var back := 0.62           # metres behind the wall's face
		var half := 2.25
		if k == 0 or k == N / 2:
			top = 9.12
			back = 0.35
			half = 4.1
		elif side == 6:
			top = 9.22
			back = 0.1
			half = 2.4
		elif side == 1 or side == 11:
			half = 1.1                # most of this piece stands behind the gatehouse
		for row in 2:
			var n := int(half * 2.0 / 0.82)
			for i in n:
				var x := -half + (i + 0.5) * half * 2.0 / n + (0.2 if row == 1 else 0.0)
				if (side == 1 and ((k < N / 2) == (x < 0.0))) or (side == 11 and ((k < N / 2) == (x > 0.0))):
					x = -x            # keep to the half that is clear of the gatehouse
				out.append(_on_wall(a, x, -(back + row * 0.7), top + 0.78 + row * 0.3))   # standing: the waist clears the battlements
		if side in ARCHES:
			for cx: float in [-1.25, 1.25]:
				for i in 2:
					out.append(_on_wall(a, cx - 0.42 + i * 0.84, -0.75, 3.75 + 0.36))
	return out

# ---------------------------------------------------------------- the gates
## Swings a gate's two leaves: which 0 = the far gate (the opponent's), 1 = the near one
## (the player's); k 0 shut .. 1 wide open into the courtyard.
static func open(which: int, k: float) -> void:
	if _st.is_empty() or which >= (_st["doors"] as Array).size():
		return
	var d: Array = _st["doors"][which]
	if d[0] != null and is_instance_valid(d[0]):
		(d[0] as Node3D).rotation.y = -1.85 * k
	if d[1] != null and is_instance_valid(d[1]):
		(d[1] as Node3D).rotation.y = 1.85 * k
	# the iron grille behind the leaves runs up a little ahead of them
	var g: Variant = (_st["grilles"] as Array)[which]
	if g != null and is_instance_valid(g):
		(g as Node3D).position.y = 3.45 * smoothstep(0.0, 0.7, k)
	var sm: Variant = (_st["shafts"] as Array)[which]
	if sm != null:
		(sm as ShaderMaterial).set_shader_parameter("k", k)

## The gate's two banners in a gust (1) or at rest (0).
static func gust(which: int, k: float) -> void:
	if _st.is_empty():
		return
	for m in (_st["banners"] as Array)[which]:
		(m as ShaderMaterial).set_shader_parameter("gust", k)

## A fighter thrown back passes p going `way`: what stands there breaks, once.
const BREAK_R := 14.6
static func smash_near(into: Node3D, p: Vector3, way: Vector3) -> int:
	var n_broke := 0
	if _st.is_empty():
		return 0
	for b: Dictionary in _st["breaks"]:
		var n: Variant = b["node"]
		if n == null or not is_instance_valid(n) or not (n as Node3D).visible:
			continue
		var at: Vector3 = b["at"]
		if Vector2(p.x - at.x, p.z - at.z).length() < 2.2:
			(n as Node3D).visible = false
			CastleFx.smash(into, at, way, String(b["kind"]))
			n_broke += 1
	return n_broke

static func gate_angle(which: int) -> float:
	return 0.0 if which == 0 else PI

## The flames of one gate's two bowls (which 0 / 1), or of every bowl in the yard (-1).
static func fires(which: int) -> Array:
	if _st.is_empty():
		return []
	return _st["all_fires"] if which < 0 else (_st["fires"] as Array)[which]

## Evening light through a gate for the walk-in, in the commander's colour.
static func light(into: Node3D, which: int, col: Color) -> void:
	if _st.is_empty() or Bits3D.lite:
		return
	(_st["shafts"] as Array)[which] = CastleFx.shaft(into, gate_angle(which), col)

static func lights_off() -> void:
	if not _st.is_empty():
		_st["shafts"] = [null, null]

## Where a fighter stands inside a gate's passage before he walks in, and the way in.
static func gate_at(which: int, back := 3.0) -> Vector3:
	return _at(0.0 if which == 0 else PI, R + back)
