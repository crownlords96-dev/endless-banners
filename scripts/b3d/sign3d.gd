class_name Sign3D
extends RefCounted
## A commander's own hit: the shape a blow of his takes, in place of the shared hit star
## (Bits3D.star). Chosen by the def key "fx_sign" (Yahya, Dec 30: a shape of his own for
## each commander), painted in his "fx_colors" [main, dark, third]:
##   "cleave" Robert the Bruce: a cleft of iron splinters, hot sparks, the ground splits
##   "sun"    Thutmose III: a sun disc that opens its rays, and golden sand
##   "tide"   Eulji Mundeok: a crown of water, and a river wave that runs through the foe
## Every part is a solid mesh in the arena, never a picture card. Bits3D.lite halves it.

const KINDS := ["cleave", "sun", "tide"]

const WATER := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_opaque;\nuniform vec4 deep : source_color = vec4(0.0, 0.1, 0.5, 1.0);\nuniform vec4 pale : source_color = vec4(0.4, 0.7, 1.0, 1.0);\nuniform float fade = 0.0;\nuniform float see = 0.72;\nuniform float wide = 1.0;\nuniform float vein = 0.0;\nvarying vec3 lp;\nfloat h2(vec2 p) {\n\treturn fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);\n}\nfloat noise(vec2 x) {\n\tvec2 i = floor(x);\n\tvec2 f = fract(x);\n\tf = f * f * (3.0 - 2.0 * f);\n\treturn mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);\n}\nvoid vertex() {\n\tlp = VERTEX;\n}\nvoid fragment() {\n\tfloat ux = UV.x * wide;\n\tfloat n = noise(vec2(ux * 13.0, UV.y * 5.0 - TIME * 5.0)) * 0.65 + noise(vec2(ux * 31.0, UV.y * 11.0 - TIME * 8.0)) * 0.35;\n\tif (n < fade) {\n\t\tdiscard;\n\t}\n\tfloat rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);\n\tvec3 c = mix(deep.rgb, pale.rgb, clamp(UV.y * 0.9 - 0.1 + rim * 0.4 + (n - 0.5) * 0.5, 0.0, 1.0));\n\tfloat foam = max(smoothstep(0.66, 0.86, UV.y + (n - 0.5) * 0.75), 0.6 * smoothstep(0.62, 0.74, noise(vec2(UV.x * 26.0 + UV.y * 2.0, UV.y * 3.0 - TIME * 3.0))) * smoothstep(0.1, 0.5, UV.y));\n\tif (vein > 0.0) {\n\t\t// a big wave: a ragged foam lip and thin foam veins that slide down its back\n\t\tfloat a = noise(vec2(ux * 9.0 + n * 1.5, UV.y * 7.0 + TIME * 2.2));\n\t\tfloat b = noise(vec2(ux * 21.0 - n, UV.y * 15.0 + TIME * 3.0));\n\t\tfloat web = max(1.0 - smoothstep(0.02, 0.07, abs(a - 0.5)), 0.7 * (1.0 - smoothstep(0.02, 0.08, abs(b - 0.5))));\n\t\tfoam = max(smoothstep(0.88, 0.98, UV.y + (noise(vec2(ux * 24.0, TIME * 2.0)) - 0.5) * 0.3 + (n - 0.5) * 0.25), web * vein * smoothstep(0.05, 0.75, UV.y));\n\t}\n\tc = mix(c, vec3(0.94, 0.98, 1.0), foam);\n\tALBEDO = c;\n\tALPHA = clamp(mix(see, 0.97, max(foam, rim * 0.6)), 0.0, 1.0);\n}\n"

static var _water: Shader
static var _wave: ArrayMesh
static var _crown: ArrayMesh
static var _surge: ArrayMesh

static func kind_of(f: Fighter3D) -> String:
	var k := String((f.holder.get_meta("def", {}) as Dictionary).get("fx_sign", ""))
	return k if k in KINDS else ""

## `at` the place the blow lands, `feet` the struck man's place on the sand, `dir` from him
## back to the attacker, `sweep` the way the blade moved, `lay` a blow stopped by a guard.
static func play(into: Node3D, kind: String, at: Vector3, feet: Vector3, dir: Vector3, sweep: Vector3, pal: Array, big: float, lay := false) -> void:
	if into == null or pal.size() != 3:
		return
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.BACK
	match kind:
		"cleave":
			_cleave(into, at, flat, sweep, pal, big, lay)
			if not lay:
				_split(into, feet, flat, pal, big)
		"sun":
			_sun(into, at, flat, pal, big, lay)
			if not lay and big >= 0.95:
				_dune(into, feet, pal, big)
		"tide":
			_splash(into, at, flat, pal, big, lay)
			if not lay and big >= 0.95:
				_tide(into, feet, flat, pal, big)
	if big >= 0.95 and not Bits3D.lite:
		Bits3D.flash(into, at, (pal[0] as Color).lerp(Color.WHITE, 0.4), 2.2, 0.18)

static func _root(into: Node3D, at: Vector3, life: float) -> Node3D:
	var r := Node3D.new()
	into.add_child(r)
	r.global_position = at
	var t := r.create_tween()
	t.tween_interval(life)
	t.tween_callback(r.queue_free)
	return r

## Turns a node so that its +y looks along `v`.
static func _aim(n: Node3D, v: Vector3) -> void:
	n.quaternion = Quaternion(Vector3.UP, v) if v.dot(Vector3.UP) > -0.995 else Quaternion(Vector3.RIGHT, PI)

static func _burn(host: Node, m: ShaderMaterial, wait: float, t: float) -> void:
	host.create_tween().tween_method(func(x: float) -> void: m.set_shader_parameter("fade", x), 0.0, 1.0, t).set_delay(wait)

static func _spike(sides := 3) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = 0.5
	c.height = 1.0
	c.radial_segments = sides
	c.rings = 1
	return c

static func _ball() -> SphereMesh:
	var b := SphereMesh.new()
	b.radius = 0.5
	b.height = 1.0
	b.radial_segments = 16
	b.rings = 7
	return b

## Small solid grains thrown out once: sparks, sand, drops.
static func _grains(into: Node3D, at: Vector3, dir: Vector3, cols: Array, n: int, speed: float, size: Vector3, life: float, spread: float, fall := 9.0, along := false, rad := 0.08) -> void:
	var p := CPUParticles3D.new()
	var mesh: PrimitiveMesh
	if along:
		var s := _spike(3)
		mesh = s
		s.bottom_radius = size.x
		s.height = size.y
	else:
		var b := SphereMesh.new()
		b.radius = size.x * 0.5
		b.height = size.y
		b.radial_segments = 5
		b.rings = 2
		mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = maxi(1, int(n * (0.5 if Bits3D.lite else 1.0)))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.lifetime_randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = rad
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -fall, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.particle_flag_align_y = along
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1))
	cu.add_point(Vector2(0.6, 0.85))
	cu.add_point(Vector2(1, 0))
	p.scale_amount_curve = cu
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / cols.size()))
	g.colors = PackedColorArray(cols)
	p.color_initial_ramp = g
	# placed before it wakes: a one-shot burst fires where it stands on entering the tree
	p.position = into.global_transform.affine_inverse() * at
	into.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

# ---------------------------------------------------------------- Robert the Bruce

## The axe bites: broad iron splinters open in a V about the line of the blow, thin hot
## ones between them, and a rain of sparks.
static func _cleave(into: Node3D, at: Vector3, dir: Vector3, sweep: Vector3, pal: Array, big: float, lay: bool) -> void:
	var r := _root(into, at, 0.6)
	var main: Color = pal[0]
	var gold: Color = pal[2]
	var cut := sweep - dir * sweep.dot(dir)
	cut = cut.normalized() if cut.length() > 0.2 else Vector3.DOWN
	var side := dir.cross(cut).normalized()
	var m_iron := Bits3D._hot_mat(main, (pal[1] as Color).lerp(main, 0.25), 0.0)
	var m_hot := Bits3D._hot_mat(gold.lerp(Color.WHITE, 0.35), gold, 0.6)
	m_iron.set_shader_parameter("glow", 1.05)
	var three := _spike(4)
	var per := 2 if Bits3D.lite else 4
	for s in [-1.0, 1.0]:
		for i in per * 2:
			var hot: bool = i >= per
			var u := (i % per) / float(per - 1)
			# spread from straight against the cut to well out at the side
			var a := deg_to_rad(lerpf(18.0, 78.0, u) + randf_range(-5, 5) + (9.0 if hot else 0.0))
			var v: Vector3 = (-cut * cos(a) + side * s * sin(a) + dir * (0.12 if lay else 0.35)).normalized()
			var arm := Node3D.new()
			r.add_child(arm)
			_aim(arm, v)
			Bits3D._part(arm, three, m_hot if hot else m_iron).position.y = 0.55
			var far := (lerpf(1.25, 0.6, u) if not hot else randf_range(1.0, 1.5)) * big
			var fat := (lerpf(0.3, 0.2, u) if not hot else 0.06) * big
			arm.scale = Vector3(fat, far * 0.15, fat * 0.5)
			var t := arm.create_tween()
			t.tween_property(arm, "scale", Vector3(fat, far, fat * 0.5), 0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			t.tween_property(arm, "scale", Vector3(fat * 0.5, far * 1.15, fat * 0.3), 0.24)
	# the bite itself glows
	var bite := Bits3D._part(r, _ball(), m_hot)
	bite.scale = Vector3.ONE * 0.12 * big
	var tb := bite.create_tween()
	tb.tween_property(bite, "scale", Vector3.ONE * 0.36 * big, 0.05)
	tb.tween_property(bite, "scale", Vector3.ONE * 0.01, 0.13)
	_burn(r, m_iron, 0.12, 0.2)
	_burn(r, m_hot, 0.07, 0.17)
	_grains(into, at, (dir * 0.8 - cut * 0.7).normalized(), [Color(1, 0.95, 0.75), gold, main.lerp(gold, 0.4), main], int(34 * big), 7.5 * minf(big, 1.2), Vector3(0.018, 0.2, 0), 0.55, 55.0, 12.0, true)

## A jagged strip on the sand, from the root out along +z, length 1, half width `w`.
static func _crack_mesh(path: Array, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	for i in n - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var wa := w * (1.0 - i / float(n - 1))
		var wb := w * (1.0 - (i + 1) / float(n - 1))
		for v in [a + Vector3(-wa, 0, 0), a + Vector3(wa, 0, 0), b + Vector3(wb, 0, 0), a + Vector3(-wa, 0, 0), b + Vector3(wb, 0, 0), b + Vector3(-wb, 0, 0)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

## The ground splits under the struck man: glowing cracks that run on past him, and on a
## heavy blow slabs of sandstone heave up along them.
static func _split(into: Node3D, feet: Vector3, dir: Vector3, pal: Array, big: float) -> void:
	var heavy := big >= 0.95
	var hold := 0.75 if heavy else 0.35
	var r := _root(into, Vector3(feet.x, 0.0, feet.z), hold + 0.75)
	var dark := Bits3D._glow(Color(0.1, 0.05, 0.03, 0.92), false)
	var hot := Bits3D._glow((pal[0] as Color).lerp(pal[2], 0.22), false)
	var n := (7 if heavy else 4) - (2 if Bits3D.lite else 0)
	for i in n:
		# all round, longest straight on behind him
		var a := PI + (i - (n - 1) * 0.5) * (TAU * 0.8 / n) + randf_range(-0.15, 0.15)
		var way := dir.rotated(Vector3.UP, a)
		var away := (1.0 - way.dot(dir)) * 0.5
		var far := (1.0 + 1.3 * away) * randf_range(0.85, 1.15) * big * (1.0 if heavy else 0.8)
		var path := []
		var kinks := 7
		var x := 0.0
		for k in kinks + 1:
			path.append(Vector3(x, 0, k / float(kinks)))
			x += randf_range(-0.13, 0.13)
		var arm := Node3D.new()
		r.add_child(arm)
		arm.rotation.y = atan2(way.x, way.z)
		Bits3D._part(arm, _crack_mesh(path, 0.17 * big), dark).position.y = 0.045
		Bits3D._part(arm, _crack_mesh(path, 0.085 * big), hot).position.y = 0.06
		arm.scale = Vector3(1, 1, 0.05)
		arm.create_tween().tween_property(arm, "scale:z", far, 0.13).set_delay(0.02 * (i % 3)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		if heavy and not Bits3D.lite:
			for k in 2:
				_slab(r, way * far * (0.45 + 0.35 * k), way, big, 0.05 + 0.04 * k, hold)
	var tf := r.create_tween().set_parallel(true)
	tf.tween_property(hot, "albedo_color:a", 0.0, 0.45).set_delay(hold * 0.6)
	tf.tween_property(dark, "albedo_color:a", 0.0, 0.5).set_delay(hold + 0.2)

static var _stone: Array = []

## A broken slab of ground with hard edges: five uneven sides, its top sheared off aslant.
static func _rock_mesh(w: float, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var low := []
	var top := []
	var lean := randf() * TAU
	for i in 5:
		var a := TAU * i / 5.0 + randf_range(-0.25, 0.25)
		var o := Vector3(cos(a), 0, sin(a) * 0.65) * w
		low.append(o + Vector3(0, -tall * 0.5, 0))
		top.append(o * randf_range(0.5, 0.75) + Vector3(0, tall * (0.28 + 0.24 * cos(a - lean)), 0))
	for i in 5:
		var k := (i + 1) % 5
		for v in [low[i], top[i], top[k], low[i], top[k], low[k]]:
			st.add_vertex(v)
	for i in range(1, 4):
		for v in [top[0], top[i + 1], top[i]]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

static func _slab(r: Node3D, at: Vector3, way: Vector3, big: float, wait: float, hold: float) -> void:
	if _stone.is_empty():
		for c in [Color(0.5, 0.34, 0.2), Color(0.34, 0.23, 0.14)]:
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.roughness = 0.95
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_stone.append(m)
	var tall := randf_range(0.38, 0.7) * minf(big, 1.25)
	var b := _rock_mesh(randf_range(0.17, 0.27) * minf(big, 1.25), tall)
	var mi := Bits3D._part(r, b, _stone[randi() % 2])
	var side := way.cross(Vector3.UP) * randf_range(-0.16, 0.16)
	mi.rotation = Vector3(randf_range(0.2, 0.55), atan2(way.x, way.z) + randf_range(-0.5, 0.5), randf_range(-0.25, 0.25))
	var up := at + side + Vector3(0, tall * 0.3, 0)
	var down := at + side - Vector3(0, tall, 0)
	mi.position = down
	var t := mi.create_tween()
	t.tween_interval(wait)
	t.tween_property(mi, "position", up, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_interval(hold)
	t.tween_property(mi, "position", down, 0.35).set_ease(Tween.EASE_IN)

# ------------------------------------------------------------------- Thutmose III

## A sun disc opens at the blow: a gold boss, a hoop, twelve long rays with short ones of
## the second colour between, turning as they grow. Sand bursts out of it.
static func _sun(into: Node3D, at: Vector3, dir: Vector3, pal: Array, big: float, lay: bool) -> void:
	var r := _root(into, at + dir * (0.03 if lay else 0.12), 0.75)
	var gold: Color = pal[2]
	var main: Color = pal[0]
	var k := big * (0.62 if lay else 0.72)
	# leaning back a little, so it is not a line from the side
	_aim(r, (dir + Vector3(0, 0.0 if lay else 0.22, 0)).normalized())
	var m_gold := Bits3D._hot_mat(gold.lerp(Color.WHITE, 0.3), gold, 0.0)
	var m_ray := Bits3D._hot_mat(gold, gold.darkened(0.25), 0.3)
	var m_blue := Bits3D._hot_mat(main, (pal[1] as Color).lerp(main, 0.4), 0.0)
	for m in [m_gold, m_ray, m_blue]:
		m.set_shader_parameter("glow", 1.05)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 20
	ball.rings = 8
	var disc := Bits3D._part(r, ball, m_gold)
	disc.scale = Vector3(0.1, 0.05, 0.1) * k
	var td := disc.create_tween()
	td.tween_property(disc, "scale", Vector3(0.62, 0.16, 0.62) * k, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	td.tween_property(disc, "scale", Vector3(0.5, 0.1, 0.5) * k, 0.3)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 5
	var hoop := Bits3D._part(r, tm, m_blue)
	hoop.scale = Vector3(0.1, 0.4, 0.1) * k
	hoop.create_tween().tween_property(hoop, "scale", Vector3(0.48, 0.4, 0.48) * k, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var wheel := Node3D.new()
	r.add_child(wheel)
	wheel.create_tween().tween_property(wheel, "rotation:y", 0.55, 0.5).set_ease(Tween.EASE_OUT)
	var ray := _spike(4)
	var n := 8 if Bits3D.lite else 12
	for i in n * 2:
		var long := i % 2 == 0
		var a := TAU * i / float(n * 2)
		var v := Vector3(cos(a), 0, sin(a))
		var arm := Node3D.new()
		wheel.add_child(arm)
		_aim(arm, v)
		arm.position = v * 0.5 * k
		Bits3D._part(arm, ray, m_ray if long else m_blue).position.y = 0.5
		var far := (0.95 if long else 0.42) * k
		var fat := (0.15 if long else 0.12) * k
		arm.scale = Vector3(fat, 0.02, fat)
		var t := arm.create_tween()
		t.tween_interval(0.03)
		t.tween_property(arm, "scale", Vector3(fat, far, fat), 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(arm, "scale", Vector3(fat * 0.6, far * 1.12, fat * 0.6), 0.3)
	_burn(r, m_ray, 0.2, 0.24)
	_burn(r, m_blue, 0.24, 0.24)
	_burn(r, m_gold, 0.3, 0.22)
	_grains(into, at, (dir + Vector3(0, 0.5, 0)).normalized(), [gold.lerp(Color.WHITE, 0.45), gold, gold.darkened(0.2), Color(0.86, 0.66, 0.34)], int(70 * big), 5.0 * minf(big, 1.2), Vector3(0.04, 0.04, 0), 0.8, 80.0, 8.0, false, 0.18)

## Golden sand spins up out of the ground round the struck man.
static func _dune(into: Node3D, feet: Vector3, pal: Array, big: float) -> void:
	var gold: Color = pal[2]
	var r := _root(into, Vector3(feet.x, 0.0, feet.z), 0.9)
	var n := 3 if Bits3D.lite else 6
	for i in n:
		var m := Bits3D._hot_mat(gold.lerp(Color(0.86, 0.66, 0.34), 0.5 * (i % 2)), gold.darkened(0.3), 0.0)
		m.set_shader_parameter("glow", 1.0)
		var c := Bits3D._part(r, Bits3D._crescent_mesh(), m)
		var h := 0.12 + 0.26 * i * minf(big, 1.2)
		var w := (1.05 - 0.09 * i) * minf(big, 1.25)
		c.rotation = Vector3(randf_range(-0.14, 0.14), TAU * i / 2.6, randf_range(-0.14, 0.14))
		c.position.y = 0.06
		c.scale = Vector3(0.35, 0.7, 0.35)
		var t := c.create_tween().set_parallel(true)
		t.tween_property(c, "scale", Vector3(w, 1.0, w), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(c, "position:y", h, 0.45).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "rotation:y", c.rotation.y + 4.2, 0.7)
		_burn(c, m, 0.22 + 0.03 * i, 0.4)
	_grains(into, Vector3(feet.x, 0.15, feet.z), Vector3.UP, [gold.lerp(Color.WHITE, 0.4), gold, Color(0.86, 0.66, 0.34)], 80, 5.0, Vector3(0.045, 0.045, 0), 0.95, 38.0, 8.5, false, 0.8)

# ------------------------------------------------------------------ Eulji Mundeok

static func _water_mat(pal: Array, see := 0.72) -> ShaderMaterial:
	if _water == null:
		_water = Shader.new()
		_water.code = WATER
	var m := ShaderMaterial.new()
	m.shader = _water
	var main: Color = pal[0]
	m.set_shader_parameter("deep", main.lerp(pal[1], 0.45))
	m.set_shader_parameter("pale", main.lerp(Color(0.6, 0.88, 1.0), 0.6))
	m.set_shader_parameter("see", see)
	return m

## A skin through rows of points: rows[i][j], u along j, v given per row in `vs`.
static func _skin(rows: Array, vs: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in rows.size() - 1:
		var w: int = rows[i].size()
		for j in w - 1:
			for p in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				st.set_uv(Vector2(p[1] / float(w - 1), vs[p[0]]))
				st.add_vertex(rows[p[0]][p[1]])
	st.generate_normals()
	return st.commit()

## The crown a stone throws up out of water: opens along +y, points on its rim. Radius 1.
static func _crown_mesh() -> ArrayMesh:
	if _crown == null:
		var rows := []
		var seg := 80
		for lv in [[0.22, 0.0, 0.0], [0.42, 0.22, 0.0], [0.58, 0.46, 0.15], [0.76, 0.66, 0.5], [0.98, 0.76, 1.0]]:
			var row := []
			for j in seg + 1:
				var a := TAU * (j % seg) / seg
				# ten soft fingers, every other one shorter
				var big := 1.0 if int(j % seg) / 8 % 2 == 0 else 0.6
				var tooth: float = pow(0.5 - 0.5 * cos(TAU * j / 8.0), 1.6) * lv[2]
				var rr: float = lv[0] + 0.2 * tooth * big
				row.append(Vector3(cos(a) * rr, lv[1] + 0.5 * tooth * big, sin(a) * rr))
			rows.append(row)
		_crown = _skin(rows, [0.1, 0.3, 0.5, 0.72, 1.0])
	return _crown

## A breaking wave: 2 wide along x, 1 high, runs along +z, its lip curling over ahead.
static func _wave_mesh() -> ArrayMesh:
	if _wave == null:
		var prof := [[-1.0, 0.0, 0.05], [-0.62, 0.3, 0.3], [-0.3, 0.66, 0.5], [0.0, 0.92, 0.72], [0.28, 1.0, 0.95], [0.52, 0.92, 1.05], [0.64, 0.74, 1.1], [0.5, 0.78, 0.8], [0.3, 0.72, 0.5], [0.17, 0.5, 0.35], [0.14, 0.24, 0.2], [0.24, 0.0, 0.3]]
		var rows := []
		var vs := []
		for p in prof:
			var row := []
			for j in 49:
				var x := j / 24.0 - 1.0
				var h := pow(maxf(0.0, 1.0 - x * x), 0.8) * (1.0 + 0.1 * sin(x * 7.0 + 0.6) + 0.05 * sin(x * 15.0 + 1.0)) + 0.02
				# the ends trail behind the middle
				row.append(Vector3(x, float(p[1]) * h, float(p[0]) * (0.35 + 0.65 * h) - 0.55 * x * x))
			rows.append(row)
			vs.append(p[2])
		_wave = _skin(rows, vs)
	return _wave

## The great wave of the flood: long, level along its crest, its lip hanging far over
## ahead. 2 wide along x, 1 high, runs along +z, the ends bent forward round its prey.
static func _surge_mesh() -> ArrayMesh:
	if _surge == null:
		# along its run, height, how foamy; drawn as a curve through these points
		var prof := [[-1.5, 0.0, 0.0], [-0.95, 0.13, 0.1], [-0.5, 0.42, 0.3], [-0.12, 0.8, 0.55], [0.2, 1.0, 0.86], [0.52, 1.0, 0.97], [0.8, 0.84, 1.05], [0.9, 0.58, 1.1], [0.74, 0.72, 0.8], [0.5, 0.78, 0.55], [0.26, 0.64, 0.4], [0.12, 0.38, 0.3], [0.1, 0.14, 0.25], [0.22, 0.0, 0.4]]
		var rows := []
		var vs := []
		var n := prof.size()
		for i in n - 1:
			for q in (4 if i < n - 2 else 5):
				var f := q / 4.0
				var o := []
				for k in 3:
					o.append(cubic_interpolate(prof[i][k], prof[i + 1][k], prof[maxi(0, i - 1)][k], prof[mini(n - 1, i + 2)][k], f))
				var row := []
				for j in 97:
					var x := j / 48.0 - 1.0
					var h := smoothstep(1.0, 0.55, absf(x)) * (0.93 + 0.08 * sin(x * 5.0 + 0.7) + 0.05 * sin(x * 13.0) + 0.025 * sin(x * 29.0))
					var over: float = float(o[0]) * (0.3 + 0.7 * h) + (0.1 * sin(x * 9.0 + 2.0) * h if float(o[0]) > 0.3 else 0.0)
					row.append(Vector3(x, maxf(0.0, float(o[1])) * h, over + 0.5 * x * x))
				rows.append(row)
				vs.append(o[2])
		_surge = _skin(rows, vs)
	return _surge

## Water bursts off the blow: a crown of it opening toward the attacker, and drops.
static func _splash(into: Node3D, at: Vector3, dir: Vector3, pal: Array, big: float, lay: bool) -> void:
	var r := _root(into, at, 0.75)
	_aim(r, (dir + Vector3(0, 0.0 if lay else 0.35, 0)).normalized())
	var main: Color = pal[0]
	for i in (1 if Bits3D.lite else 2):
		var m := _water_mat(pal, 0.8)
		var c := Bits3D._part(r, _crown_mesh(), m)
		c.rotation.y = randf() * TAU
		var w := (0.58 - 0.24 * i) * minf(big, 1.2)
		var h := ((0.45 if lay else 0.7) + 0.3 * i) * minf(big, 1.2) * 0.8
		c.scale = Vector3(w * 0.25, h * 0.2, w * 0.25)
		var t := c.create_tween().set_parallel(true)
		t.tween_property(c, "scale", Vector3(w, h, w), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.chain().tween_property(c, "scale", Vector3(w * 1.2, h * 0.75, w * 1.2), 0.3)
		_burn(c, m, 0.16 + 0.05 * i, 0.28)
	var foam := Color(0.92, 0.97, 1.0)
	_grains(into, at, (dir + Vector3(0, 0.7, 0)).normalized(), [foam, main.lerp(Color(0.6, 0.88, 1.0), 0.6), main, foam], int(46 * big), 5.4 * minf(big, 1.2), Vector3(0.045, 0.07, 0), 0.75, 60.0, 11.0, false, 0.15)

## The river comes: a wave rises before the struck man, runs through him and breaks.
static func _tide(into: Node3D, feet: Vector3, dir: Vector3, pal: Array, big: float) -> void:
	var way := -dir
	var from := Vector3(feet.x, 0.0, feet.z) + dir * 0.55
	var r := _root(into, from, 1.0)
	r.rotation.y = atan2(way.x, way.z)
	var m := _water_mat(pal, 0.66)
	var c := Bits3D._part(r, _wave_mesh(), m)
	var w := 1.45 * minf(big, 1.3)
	var h := 1.15 * minf(big, 1.35)
	c.scale = Vector3(w * 0.5, h * 0.08, 0.5)
	var t := c.create_tween().set_parallel(true)
	t.tween_property(c, "scale", Vector3(w, h, 0.95), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(c, "position:z", 2.3 * minf(big, 1.2), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(c, "scale", Vector3(w * 1.25, h * 0.35, 1.3), 0.34).set_delay(0.38).set_ease(Tween.EASE_IN)
	_burn(c, m, 0.42, 0.34)
	# a sheet of water left running over the sand
	Bits3D.ring(into, Vector3(feet.x, 0, feet.z), (pal[0] as Color).lerp(Color(0.6, 0.88, 1.0), 0.5), 2.0 * big, 0.6)
	var foam := Color(0.92, 0.97, 1.0)
	_grains(into, from + way * 0.7 + Vector3(0, 0.5, 0), (way + Vector3(0, 1.1, 0)).normalized(), [foam, foam, (pal[0] as Color).lerp(foam, 0.5)], 50, 4.8, Vector3(0.045, 0.065, 0), 0.8, 45.0, 10.0, false, 0.6)

# ---------------------------------------------------------------------- ultimates

## A summon built here (battle3d.ULTS "sign"), some with a beast's model in the lead.
## `far` the way to the opponent; u["hit"] seconds until the blow must land on him.
## `prey` = the opponent: a beast leaps at where he IS, not at where he stood when it was called.
static func ult(into: Node3D, u: Dictionary, at: Vector3, fwd: Vector3, far: float, pal: Array, prey: Node3D = null) -> void:
	if into == null or pal.size() != 3:
		return
	var hit := float(u["hit"])
	far = maxf(far, 1.5)
	match String(u["sign"]):
		"flood": _flood(into, at, fwd, far, hit, pal)
		"lion", "panther":
			var wait := 0.0
			if String(u["sign"]) == "panther":
				_fire_rain(into, at + fwd * far, hit - 0.5)
				wait = 0.45
			_pounce(into, u, at, fwd, far, hit, wait, pal, prey)
		"falcon": _swoop(into, u, at, fwd, far, hit, pal, prey)

static func ult_hit(into: Node3D, kind: String, at: Vector3, away: Vector3, pal: Array) -> void:
	if into == null or pal.size() != 3:
		return
	var main: Color = pal[0]
	var third: Color = pal[2]
	var flash := main.lerp(Color.WHITE, 0.5)
	match kind:
		"flood":
			_splash(into, at + Vector3(0, 1.1, 0), -away, pal, 1.9, false)
			var foam := Color(0.92, 0.97, 1.0)
			_grains(into, at + Vector3(0, 0.4, 0), (away * 0.6 + Vector3(0, 1.2, 0)).normalized(), [foam, foam, main.lerp(foam, 0.5), main], 130, 8.5, Vector3(0.07, 0.11, 0), 1.0, 50.0, 11.0, false, 0.9)
			Bits3D.ring(into, at, main.lerp(Color(0.6, 0.88, 1.0), 0.5), 4.2, 0.7)
		"lion":
			# the ground breaks under the weight of it
			_claws(into, at, away, pal)
			_split(into, at, -away, pal, 1.5)
			var stone := Color(0.8, 0.55, 0.3)
			_grains(into, at + Vector3(0, 0.3, 0), Vector3.UP, [stone, stone.lightened(0.2), stone.darkened(0.25)], 46, 8.0, Vector3(0.17, 0.14, 0), 1.0, 48.0, 14.0, false, 0.6)
			_grains(into, at + Vector3(0, 1.1, 0), (Vector3.UP - away * 0.3).normalized(), [Color(1, 0.95, 0.75), third, third.darkened(0.15)], 60, 8.0, Vector3(0.05, 0.05, 0), 0.7, 70.0, 10.0, false, 0.4)
			Bits3D.ring(into, at, third, 4.0, 0.6)
			Bits3D.dirt(into, at, 34, 2.0)
			flash = third
		"falcon":
			# a sun opens on the sand and the desert goes up round him
			_sun(into, at + Vector3(0, 0.14, 0), Vector3.UP, pal, 2.7, false)
			_dune(into, at, pal, 1.9)
			_geyser(into, at, [third, third.lerp(Color(0.86, 0.6, 0.3), 0.5)], 1.7, 3.6)
			_grains(into, at + Vector3(0, 0.1, 0), Vector3.UP, [third.lerp(Color.WHITE, 0.45), third, third.darkened(0.2), Color(0.86, 0.66, 0.34)], 200, 10.5, Vector3(0.09, 0.09, 0), 1.2, 17.0, 10.0, false, 0.7)
			flash = third
		"panther":
			_claws(into, at, away, pal, Color(1.0, 0.5, 0.05))
			Bits3D.ring(into, at, main, 4.0, 0.6)
			_geyser(into, at, [Color(1.0, 0.62, 0.12), Color(1.0, 0.3, 0.05)], 1.4, 2.6)
			_grains(into, at + Vector3(0, 0.8, 0), Vector3.UP, [Color(1, 0.95, 0.75), main, Color(1.0, 0.45, 0.1), third], 70, 9.0, Vector3(0.022, 0.24, 0), 0.8, 60.0, 11.0, true, 0.3)
			Bits3D.dirt(into, at, 26, 1.7)
	Bits3D.flash(into, at + Vector3(0, 1.4, 0), flash, 4.0, 0.35)

## Something solid thrown straight up in a crown, one inside another: sand, or fire.
static func _geyser(into: Node3D, at: Vector3, cols: Array, wide: float, tall: float) -> void:
	var r := _root(into, Vector3(at.x, 0.0, at.z), 1.0)
	for i in (1 if Bits3D.lite else 3):
		var col: Color = cols[i % cols.size()]
		var m := Bits3D._hot_mat(col, col.darkened(0.22), 0.0)
		m.set_shader_parameter("glow", 1.05)
		var c := Bits3D._part(r, _crown_mesh(), m)
		var w := wide * (1.0 - 0.27 * i)
		var h := tall * (0.55 + 0.3 * i)
		c.rotation.y = randf() * TAU
		c.scale = Vector3(w * 0.4, 0.1, w * 0.4)
		var t := c.create_tween()
		t.tween_property(c, "scale", Vector3(w * 0.8, h, w * 0.8), 0.2 + 0.04 * i).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.parallel().tween_property(c, "rotation:y", c.rotation.y + 0.9, 0.7)
		t.tween_property(c, "scale", Vector3(w * 1.25, h * 0.55, w * 1.25), 0.45).set_ease(Tween.EASE_IN)
		_burn(c, m, 0.2 + 0.05 * i, 0.42)

## The beast's model, `span` metres in its longest measure, middle at the origin, looking
## along +z of the node that is given back; it shines with its own colours.
static func _beast(u: Dictionary) -> Node3D:
	var pivot := Node3D.new()
	var g: Node3D = load(String(u["model"])).instantiate()
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var up := mi.get_parent()
		while up is Node3D and up != g:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var b := xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var glow: StandardMaterial3D = mat.duplicate()
				glow.metallic = 0.25   # cast gold: deep in the shade, bright on the edges
				glow.roughness = 0.42
				glow.albedo_color = Color(0.97, 0.87, 0.66)
				glow.emission_enabled = true
				glow.emission = Color(0.17, 0.13, 0.07)
				glow.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				glow.emission_texture = glow.albedo_texture
				mi.set_surface_override_material(i, glow)
	var k := float(u.get("span", 3.5)) / maxf(0.01, box.get_longest_axis_size())
	var turn := Node3D.new()
	turn.rotation.y = float(u.get("yaw", 0.0))
	pivot.add_child(turn)
	turn.add_child(g)
	g.scale *= k
	g.position = -box.get_center() * k
	return pivot

## A node that rides on a beast's head, at a place given on the still model.
static func _on_head(b: Node3D, at: Vector3) -> Node3D:
	for sk: Skeleton3D in b.find_children("*", "Skeleton3D", true, false):
		var i := sk.find_bone("head")
		if i >= 0:
			var on := BoneAttachment3D.new()
			sk.add_child(on)
			on.bone_name = "head"
			var n := Node3D.new()
			n.transform = sk.get_bone_global_rest(i).affine_inverse() * Transform3D(Basis(), at)
			on.add_child(n)
			return n
	return null

## Its eyes light up red as it roars.
static func _eyes(b: Node3D, u: Dictionary, wait: float) -> void:
	for at: Vector3 in u.get("eyes", []):
		var n := _on_head(b, at)
		if n == null:
			return
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.16, 0.05)
		var ball := SphereMesh.new()
		ball.radius = 0.02
		ball.height = 0.04
		ball.radial_segments = 8
		ball.rings = 4
		var e := Bits3D._part(n, ball, m)
		e.scale = Vector3.ONE * 0.01
		var t := e.create_tween()
		t.tween_interval(maxf(0.01, wait))
		t.tween_property(e, "scale", Vector3(1.7, 1.2, 1.2), 0.12)
		t.tween_property(e, "scale", Vector3(1.5, 1.15, 1.15), 0.25)

## The roar can be seen: it drives the sand before it in crescent waves, one after the other,
## that race over the ground at the opponent and sink away.
static func _roar(into: Node3D, b: Node3D, u: Dictionary, col: Color) -> void:
	var n := _on_head(b, u.get("mouth", Vector3(0, 0.05, 0.88)))
	if n == null:
		return
	var at := n.global_position
	n.get_parent().queue_free()
	var way := b.global_basis.z
	way = Vector3(way.x, 0, way.z).normalized()
	var r := _root(into, Vector3(at.x, 0.0, at.z), 1.3)
	r.rotation.y = atan2(way.x, way.z)
	var sand := Color(0.86, 0.6, 0.32)
	var wave := _crescent(deg_to_rad(44.0), 0.24, 0.12)
	for i in (2 if Bits3D.lite else 3):
		var m := _sand_mat(Color(0.97, 0.74, 0.46))
		var h := Bits3D._part(r, wave, m)
		h.scale = Vector3(0.4, 0.3, 0.4)
		h.visible = false
		var far := 4.3 - 0.7 * i
		var t := h.create_tween()
		t.tween_interval(0.01 + 0.1 * i)
		t.tween_callback(h.show)
		t.tween_property(h, "scale", Vector3(far, far * (0.95 - 0.15 * i), far), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(h, "position:y", -1.0, 0.34).set_ease(Tween.EASE_IN)
	var fore := Vector3(at.x, 0.12, at.z) + way * 0.5
	for i in [-1, 0, 1]:
		var out := way.rotated(Vector3.UP, i * 0.45)
		_grains(into, fore + out * 0.5, (out + Vector3(0, 0.4, 0)).normalized(), [sand, sand.lightened(0.25), sand.darkened(0.15)], 40, 7.5, Vector3(0.07, 0.07, 0), 0.8, 14.0, 8.0, false, 0.3)
	Bits3D.dirt(into, fore, 16, 1.2)

## Sand in the light of the arena, so that a shape of it shows its lit and its dark side.
static func _sand_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## A low wall of sand bent round the origin, at distance 1 along +z: `half` its half angle,
## `h` its height and `w` its depth in the middle; it thins out to both tips.
static func _crescent(half: float, h: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var rows := []
	for i in n + 1:
		var a := lerpf(-half, half, i / float(n))
		var k := sqrt(maxf(0.0, 1.0 - pow(a / half, 2.0)))
		var o := Vector3(sin(a), 0, cos(a))
		var top := h * k * (1.0 + 0.18 * sin(i * 2.3))
		# the back slope is long, the front one steep and curling over
		rows.append([o * (1.0 - w * k), o * (1.0 + 0.02 * k) + Vector3(0, top, 0), o * (1.0 - 0.03 * k)])
	# dark at the foot, pale along the crest
	var tone := [Color(0.36, 0.24, 0.17), Color(1.0, 1.0, 1.0), Color(0.36, 0.24, 0.17)]
	for i in n:
		for j in 2:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				st.set_color(tone[q[1]])
				st.add_vertex(rows[q[0]][q[1]])
	st.generate_normals()
	return st.commit()

## A soft burst of dust under one paw: rounded puffs that roll outward and thin away.
static func _puff(into: Node3D, at: Vector3, big := 1.0) -> void:
	var r := _root(into, Vector3(at.x, 0.05, at.z), 0.8)
	var n := 4 if Bits3D.lite else 7
	var m := _sand_mat(Color(0.68, 0.42, 0.24))
	for i in n:
		var o := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / n + randf_range(-0.3, 0.3))
		var p := Bits3D._part(r, _ball(), m)
		p.scale = Vector3.ONE * 0.08 * big
		var fat := randf_range(0.34, 0.56) * big
		var t := p.create_tween().set_parallel()
		t.tween_property(p, "position", o * randf_range(0.18, 0.42) * big + Vector3(0, randf_range(0.06, 0.3) * big, 0), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(p, "scale", Vector3(fat, fat * 0.75, fat), 0.22).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "scale", Vector3.ONE * 0.01, 0.4).set_delay(0.24).set_ease(Tween.EASE_IN)

## Three claws tear down through the opponent: long red crescents side by side, white-hot at
## first, and three furrows ripped into the sand behind him that glow and go dark.
static func _claws(into: Node3D, at: Vector3, away: Vector3, pal: Array, red := Color(0.95, 0.1, 0.06)) -> void:
	var gold: Color = pal[2]
	var r := _root(into, at, 1.0)
	r.rotation.y = atan2(-away.x, -away.z)     # its z looks back at the one who called the beast
	var m := Bits3D._hot_mat(red, red.lerp(gold, 0.75), 1.0)
	m.set_shader_parameter("glow", 1.35)
	for i in 3:
		var long: float = [2.7, 3.2, 2.6][i]
		var arm := Node3D.new()
		r.add_child(arm)
		arm.position = Vector3((i - 1) * 0.72 - 0.1, long * 0.5 + 0.35, 0.8)
		arm.rotation.z = -0.42
		var c := Bits3D._part(arm, _claw(), m)
		c.scale = Vector3(1.0, 0.02, 1.0)
		var t := c.create_tween()
		t.tween_interval(0.01 + 0.018 * i)
		t.tween_property(c, "scale", Vector3(1.0, long, 1.0), 0.07).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "scale", Vector3(0.75, long * 1.06, 0.8), 0.45)
	_burn(r, m, 0.45, 0.26)
	# the furrows
	var g := _root(into, Vector3(at.x, 0.0, at.z), 2.2)
	g.rotation.y = atan2(away.x, away.z)
	var dark := Bits3D._glow(Color(0.36, 0.17, 0.07, 0.95), false)
	var hot := Bits3D._glow(red.lerp(Color(1.0, 0.45, 0.1), 0.25), false)
	for i in 3:
		var path := []
		for k in 8:
			var x := k / 7.0
			path.append(Vector3(0.16 * sin(x * 2.4) * (i - 1), 0, x))
		var arm := Node3D.new()
		g.add_child(arm)
		arm.position = Vector3((i - 1) * 0.6, 0, -1.3)
		arm.rotation.y = (i - 1) * 0.1
		arm.scale = Vector3(1, 1, 0.05)
		Bits3D._part(arm, _furrow(path, 0.17), dark).position.y = 0.06
		Bits3D._part(arm, _furrow(path, 0.1), hot).position.y = 0.075
		arm.create_tween().tween_property(arm, "scale:z", [3.4, 4.1, 3.3][i], 0.14).set_ease(Tween.EASE_OUT)
	var f := g.create_tween()
	f.tween_interval(0.7)
	f.tween_property(hot, "albedo_color:a", 0.0, 0.5)
	f.tween_property(dark, "albedo_color:a", 0.0, 0.8)

## A strip on the sand along `path`, pointed at both ends.
static func _furrow(path: Array, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	for i in n - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var wa := Vector3(w * sin(PI * i / float(n - 1)), 0, 0)
		var wb := Vector3(w * sin(PI * (i + 1) / float(n - 1)), 0, 0)
		for v: Vector3 in [a - wa, a + wa, b + wb, a - wa, b + wb, b - wb]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

## One claw mark: a crescent blade standing along y (length 1), pointed at both ends, with a
## ridge down its middle.
static func _claw() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var rows := []
	for i in n + 1:
		var x := i / float(n)
		var k := pow(sin(PI * x), 0.8)
		var mid := Vector3(0.3 * sin(PI * x), x - 0.5, 0)
		rows.append([mid - Vector3(0.03 * k, 0, 0), mid + Vector3(0.07 * k, 0, 0.09 * k), mid + Vector3(0.17 * k, 0, 0)])
	for i in n:
		for j in 2:
			for v in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## A beast of the land: it bursts out of the sand beside its master, crouches, leaps in a
## high arc onto the opponent with the blow and bounds on, fading into gold dust.
static func _pounce(into: Node3D, u: Dictionary, at: Vector3, fwd: Vector3, far: float, hit: float, wait: float, pal: Array, prey: Node3D = null) -> void:
	var gold: Color = (pal[2] if String(u["sign"]) == "lion" else pal[0])
	var dust := [gold.lerp(Color.WHITE, 0.45), gold, gold.darkened(0.2)]
	var r := _root(into, Vector3(at.x, 0.0, at.z), hit + 1.2)
	r.rotation.y = atan2(fwd.x, fwd.z)
	var b := _beast(u)
	r.add_child(b)
	var high := float(u["span"]) * 0.3
	# on his left, clear of him and of the camera over his right shoulder
	var home := Vector3(1.9, high, 0.3)
	b.position = home - Vector3(0, high * 2.2, 0)
	b.scale = Vector3.ONE * 0.2
	var leap := 0.42
	var rise := 0.36
	var wind := maxf(0.05, hit - leap - rise - wait)
	# a beast with bones (tools/b3d_beast_rig.py) moves its own legs, jaws and tail
	var alive: AnimationPlayer = null
	for ap: AnimationPlayer in b.find_children("*", "AnimationPlayer", true, false):
		if ap.has_animation("gather"):
			alive = ap
	var act := func(clip: String, secs: float) -> void:
		if alive:
			alive.play(clip, 0.0, alive.get_animation(clip).length / secs)
	# dust under each paw: where it steps out, where it springs off and where it lands
	var paws := func(o: Vector3, big: float, front: bool, hind: bool) -> void:
		for sx in [-0.42, 0.42]:
			if front:
				_puff(into, r.to_global(Vector3(o.x + sx, 0, o.z + 1.25)), big)
			if hind:
				_puff(into, r.to_global(Vector3(o.x + sx, 0, o.z - 1.25)), big)
	act.call("gather", rise + wind)
	if alive:
		alive.pause()
	var t := b.create_tween()
	t.tween_interval(maxf(0.01, wait))
	t.tween_callback(func():
		var p := r.to_global(Vector3(home.x, 0.1, home.z))
		_grains(into, p, Vector3.UP, dust, 70, 6.5, Vector3(0.05, 0.05, 0), 0.9, 35.0, 9.0, false, 0.8)
		Bits3D.ring(into, p, gold, 2.4, 0.5)
		Bits3D.dirt(into, p, 14, 1.3)
		paws.call(home, 1.0, true, true)
		if alive:
			alive.play())
	t.tween_property(b, "scale", Vector3.ONE, rise).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(b, "position", home, rise).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if not alive:
		t.parallel().tween_property(b, "rotation:x", -0.45, rise)
	t.tween_callback(func(): Sfx.play("roar"))
	# gathers itself, low and wide, and springs out of it long and thin
	var from := home
	if alive:
		_eyes(b, u, wait + rise)
		t.tween_interval(wind * 0.36)
		t.tween_callback(func(): _roar(into, b, u, gold))
		t.tween_interval(wind * 0.64)
		t.tween_callback(act.bind("leap", leap))
		t.tween_callback(paws.bind(home, 1.25, false, true))
		t.tween_interval(0.01)
	else:
		from = home - Vector3(0, high * 0.25, 0.35)
		t.tween_property(b, "rotation:x", 0.12, wind).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(b, "position", from, wind)
		t.parallel().tween_property(b, "scale", Vector3(1.07, 0.88, 0.95), wind)
		t.tween_property(b, "scale", Vector3(0.95, 0.98, 1.08), 0.1)
	# [where it lands, the way it flies]: follows him to the end of the leap
	var goal := [Vector3(0, high + 0.25, far - 0.35), 0.0]
	var tip := Vector2(-0.6, 0.42) if alive else Vector2(-0.75, 0.6)
	t.parallel().tween_method(func(x: float) -> void:
		var p := _prey_at(r, prey, far)
		var way := Vector3(p.x - from.x, 0, p.z - from.z)
		goal[1] = atan2(way.x, way.z)
		goal[0] = p - way.normalized() * 0.35 + Vector3(0, high + 0.25, 0)
		b.position = from.lerp(goal[0], x) + Vector3(0, 4.0 * 1.9 * x * (1.0 - x), 0)
		b.rotation = Vector3(lerpf(tip.x, tip.y, x), float(goal[1]) * minf(1.0, x * 4.0), 0), 0.0, 1.0, leap)
	# on past him and away
	t.tween_callback(act.bind("bound", 0.42))
	t.tween_callback(func(): paws.call(goal[0], 1.5, true, false))
	var past := func() -> Vector3: return goal[0] + Vector3(sin(goal[1]), 0, cos(goal[1])) * 3.0 - Vector3(0, 0.1, 0)
	t.tween_method(func(x: float) -> void: b.position = (goal[0] as Vector3).lerp(past.call(), x), 0.0, 1.0, 0.4).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(b, "rotation:x", 0.0, 0.2)
	t.parallel().tween_property(b, "scale", Vector3.ONE * 0.02, 0.28).set_delay(0.16).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): _grains(into, r.to_global(past.call()), Vector3.UP, dust, 60, 5.0, Vector3(0.05, 0.05, 0), 0.8, 80.0, 6.0, false, 0.7))

## Where the prey stands now, on the ground, as seen from `r` (without one: `far` ahead).
static func _prey_at(r: Node3D, prey: Node3D, far: float) -> Vector3:
	if not is_instance_valid(prey) or not prey.is_inside_tree():
		return Vector3(0, 0, far)
	var p := r.to_local(prey.global_position)
	return Vector3(p.x, 0, p.z)

## A beast of the air: it climbs out of its master with a sun behind it, hangs over him,
## folds and dives down the line of the fight.
static func _swoop(into: Node3D, u: Dictionary, at: Vector3, fwd: Vector3, far: float, hit: float, pal: Array, prey: Node3D = null) -> void:
	var gold: Color = pal[2]
	var dust := [gold.lerp(Color.WHITE, 0.45), gold, gold.darkened(0.2)]
	var r := _root(into, Vector3(at.x, 0.0, at.z), hit + 1.1)
	r.rotation.y = atan2(fwd.x, fwd.z)
	var b := _beast(u)
	r.add_child(b)
	b.position = Vector3(0, 0.8, -0.6)
	b.scale = Vector3.ONE * 0.05
	var wings := _clips(b, "flap")
	var act := func(clip: String, secs: float) -> void:
		if wings:
			wings.play(clip, 0.06, wings.get_animation(clip).length / secs)
	var dive := 0.38
	var rise := 0.46
	var hang := Vector3(0, 4.0, 0.7)
	act.call("open", rise)
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector3.ONE, rise).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(b, "position", hang, rise).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(b, "rotation:x", 0.12, rise)
	t.parallel().tween_callback(func(): _sun(into, r.to_global(hang + Vector3(0, 0.3, 0.9)), fwd, pal, 3.2, false)).set_delay(rise * 0.55)
	# one great beat of the wings over his head: the body rises on it and the sand flees below
	var wait := maxf(0.05, hit - dive - rise)
	t.tween_callback(act.bind("flap", wait))
	t.tween_callback(func(): _gust(into, r.to_global(Vector3(0, 0, 0.6)), gold))
	t.tween_property(b, "position", hang + Vector3(0, 0.55, -0.35), wait).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	# the head goes down, the wings shut and it falls; at the last moment it throws them open
	# and the talons come forward
	t.tween_callback(act.bind("dive", dive))
	var top := hang + Vector3(0, 0.55, -0.35)
	var goal := [Vector3(0, 1.75, far - 0.35), 0.0]     # follows him to the end of the dive
	t.tween_method(func(x: float) -> void:
		var p := _prey_at(r, prey, far)
		var way := Vector3(p.x - top.x, 0, p.z - top.z)
		goal[1] = atan2(way.x, way.z)
		goal[0] = p - way.normalized() * 0.35 + Vector3(0, 1.75, 0)
		b.position = top.lerp(goal[0], x)
		b.rotation.y = float(goal[1]) * minf(1.0, x * 3.0), 0.0, 1.0, dive).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(b, "rotation:x", 1.75, dive * 0.42).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(b, "rotation:x", -0.12, dive * 0.34).set_delay(dive * 0.66)
	# and away over him
	t.tween_callback(act.bind("leave", 0.44))
	t.tween_method(func(x: float) -> void:
		b.position = (goal[0] as Vector3) + Vector3(sin(goal[1]) * 4.5, 3.85, cos(goal[1]) * 4.5) * x, 0.0, 1.0, 0.5).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(b, "rotation:x", 0.55, 0.3)
	t.parallel().tween_property(b, "scale", Vector3.ONE * 0.02, 0.3).set_delay(0.2).set_ease(Tween.EASE_IN)
	_grains(into, at + Vector3(0, 0.2, 0), Vector3.UP, dust, 60, 7.0, Vector3(0.05, 0.05, 0), 0.9, 30.0, 8.0, false, 0.7)

## The player of a beast's own clips, if it has bones.
static func _clips(b: Node3D, clip: String) -> AnimationPlayer:
	for ap: AnimationPlayer in b.find_children("*", "AnimationPlayer", true, false):
		if ap.has_animation(clip):
			return ap
	return null

## The wind under the wings: puffs of sand driven outward in a circle.
static func _gust(into: Node3D, at: Vector3, col: Color) -> void:
	Bits3D.ring(into, at + Vector3(0, 0.05, 0), col, 3.4, 0.5)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		_puff(into, at + Vector3(cos(a), 0, sin(a)) * 1.7, 1.0)

## The fight is won by its blow: the beast comes back to its master. One of the ground steps
## out of the sand beside him and roars; the falcon hangs over his shoulder on slow wings.
static func triumph(into: Node3D, u: Dictionary, at: Vector3, fwd: Vector3, side: Vector3, pal: Array) -> void:
	if into == null or pal.size() != 3:
		return
	var bird := String(u["sign"]) == "falcon"
	var gold: Color = pal[0] if String(u["sign"]) == "panther" else pal[2]
	var dust := [gold.lerp(Color.WHITE, 0.45), gold, gold.darkened(0.2)]
	var r := _root(into, Vector3(at.x, 0.0, at.z), 12.0)
	r.rotation.y = atan2(fwd.x, fwd.z)
	var b := _beast(u)
	r.add_child(b)
	var high := float(u["span"]) * 0.3
	var sx := 1.0 if r.global_transform.basis.x.dot(side) > 0.0 else -1.0
	var home := Vector3(1.55 * sx, 3.5, -1.5) if bird else Vector3(2.0 * sx, high, -0.9)
	b.position = home - Vector3(0, 2.6 if not bird else -2.5, 0)
	b.scale = Vector3.ONE * 0.05
	b.visible = false
	var alive := _clips(b, "flap" if bird else "proud")
	var big := 0.62 if bird else 0.9
	var t := b.create_tween()
	t.tween_interval(0.45)     # the one that struck has gone first
	t.tween_callback(func():
		b.visible = true
		var p := r.to_global(Vector3(home.x, 0.1, home.z))
		_grains(into, p, Vector3.UP, dust, 70, 6.5, Vector3(0.05, 0.05, 0), 0.9, 35.0, 9.0, false, 0.8)
		if not bird:
			Bits3D.ring(into, p, gold, 2.4, 0.5)
			for sz in [-1.1, 1.1]:
				for x in [-0.4, 0.4]:
					_puff(into, r.to_global(home + Vector3(x, -home.y, sz)), 1.0)
		if alive:
			alive.get_animation("flap" if bird else "proud").loop_mode = Animation.LOOP_LINEAR
			alive.play("flap" if bird else "proud", 0.0, 0.55 if bird else 1.0)
			if not bird:
				alive.seek(0.5, true))
	t.tween_property(b, "scale", Vector3.ONE * big, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(b, "position", home - Vector3(0, 0.0 if bird else high * (1.0 - big), 0), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if bird:
		t.tween_callback(func(): Sfx.play("wind"))
		return
	_eyes(b, u, 0.95)
	var loud := r.create_tween().set_loops(3)
	loud.tween_interval(0.45 + 0.65)
	loud.tween_callback(func():
		Sfx.play("roar")
		_roar(into, b, u, gold))
	loud.tween_interval(3.6 - 0.45 - 0.65)

## Burning arrows fall all round the opponent and stand in the sand for a moment.
static func _fire_rain(into: Node3D, at: Vector3, span: float) -> void:
	var r := _root(into, Vector3(at.x, 0.0, at.z), span + 1.6)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.13, 0.08)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.032
	shaft.bottom_radius = 0.032
	shaft.height = 1.25
	shaft.radial_segments = 5
	shaft.rings = 1
	var tongue := _spike(5)
	var fire := Bits3D._hot_mat(Color(1.0, 0.5, 0.08), Color(0.95, 0.2, 0.03), 0.35)
	var n := 9 if Bits3D.lite else 18
	for i in n:
		var a := TAU * i * 0.382
		var rad := 0.7 + 1.9 * sqrt(float(i) / n)
		var land := Vector3(cos(a) * rad, 0.3, sin(a) * rad)
		var lean := Vector3(randf_range(-0.16, 0.16), 1.0, randf_range(-0.16, 0.16)).normalized()
		var arm := Node3D.new()
		r.add_child(arm)
		_aim(arm, lean)
		Bits3D._part(arm, shaft, wood)
		var fl := Bits3D._part(arm, tongue, fire)
		fl.position.y = 1.3
		fl.scale = Vector3(0.2, 2.4, 0.2)   # a long tail while it falls
		arm.position = land + lean * 11.0
		arm.visible = false
		var t := arm.create_tween()
		t.tween_interval(0.12 + span * float(i) / n)
		t.tween_callback(arm.show)
		t.tween_property(arm, "position", land, 0.22)
		t.tween_callback(func():
			Bits3D.dirt(into, r.to_global(Vector3(land.x, 0.0, land.z)), 3, 0.5)
			fl.position.y = 0.8)
		t.tween_property(fl, "scale", Vector3(0.27, 0.75, 0.27), 0.08)
		t.tween_property(fl, "scale", Vector3(0.2, 0.95, 0.2), 0.14)
		t.tween_property(fl, "scale", Vector3(0.26, 0.7, 0.26), 0.14)
		t.tween_property(fl, "scale", Vector3(0.02, 0.05, 0.02), 0.5)
		t.parallel().tween_property(arm, "position", land - lean * 1.0, 0.5).set_ease(Tween.EASE_IN)

## The Salsu breaks its dam: at his call a long wave rears up out of the sand before him,
## its lip hanging over, holds for a breath, then runs over the opponent and breaks.
static func _flood(into: Node3D, at: Vector3, fwd: Vector3, far: float, hit: float, pal: Array) -> void:
	var r := _root(into, Vector3(at.x, 0.0, at.z), hit + 1.7)
	r.rotation.y = atan2(fwd.x, fwd.z)
	var main := Color("#2f9cc4")     # river water, the same as Flood3D lays behind it
	var foam := Color(0.92, 0.97, 1.0)
	var rush := 0.4
	var swell := maxf(0.3, hit - rush - 0.14)
	var near := minf(2.4, far * 0.45)
	var full := Vector3(7.4, 4.5, 2.7)
	var m := _water_mat(pal, 0.82)
	m.set_shader_parameter("deep", Color("#0f5e96"))
	m.set_shader_parameter("pale", Color("#74cfe4"))
	m.set_shader_parameter("wide", 2.4)
	m.set_shader_parameter("vein", 0.75)
	var c := Bits3D._part(r, _surge_mesh(), m)
	c.position = Vector3(0, -0.02, near - 0.5)
	c.scale = Vector3(full.x * 0.55, 0.05, full.z * 0.5)
	var t := c.create_tween()
	t.tween_property(c, "scale", full, swell).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(c, "position:z", near, swell).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.14)
	# over him with the blow, then on past him, falling as it goes
	t.tween_property(c, "position:z", far - 1.0, rush).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(c, "position:z", far + 7.0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(c, "scale", Vector3(full.x * 1.15, full.y * 0.1, full.z * 1.6), 1.0).set_ease(Tween.EASE_IN_OUT)
	_burn(c, m, hit + 0.5, 0.6)
	# spray where the water comes up, and off the crest as it runs
	var cols := [foam, foam, main.lerp(foam, 0.6), main]
	for side: float in [-1.0, 0.0, 1.0]:
		var p0 := at + fwd * near + fwd.cross(Vector3.UP) * side * 3.6
		_grains(into, Vector3(p0.x, 0.1, p0.z), Vector3.UP, cols, 36, 7.0, Vector3(0.055, 0.1, 0), 0.9, 28.0, 9.0, false, 1.0)
	var spray := r.create_tween()
	spray.tween_interval(maxf(0.05, hit - rush))
	for i in 4:
		var z := lerpf(near, far, i / 3.0) + 0.9
		for side: float in [-3.0, 0.0, 3.0]:
			var p := at + fwd * z + fwd.cross(Vector3.UP) * side + Vector3(0, 4.1, 0)
			spray.tween_callback(func(): _grains(into, p, (fwd + Vector3(0, 0.35, 0)).normalized(), cols, 16, 6.0, Vector3(0.05, 0.08, 0), 0.7, 32.0, 10.0, false, 0.7))
		spray.tween_interval(rush / 4.0)
