class_name Bits3D
extends RefCounted
## Loose bits flying in the 3D arena: sparks off a blow, sand kicked up, torch
## flames, the winner's stars. Every bit is a small crossed shape standing in the
## arena itself (never a picture turned to the camera), drawn with the free
## Brackeys VFX Bundle particle textures (CC0), see assets/art/b3d/bits/CREDITS.md.

const DIR := "res://assets/art/b3d/bits/"
static var _mesh := {}
static var _mat := {}

## Two (or three) small pictures crossed, so the bit shows from every side.
static func _bit_mesh(w: float, h: float, three: bool) -> ArrayMesh:
	var key := "%s_%s_%s" % [w, h, three]
	if _mesh.has(key):
		return _mesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var planes := [[Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP]]
	if three:
		planes.append([Vector3.RIGHT, Vector3.BACK])
	for p in planes:
		var x: Vector3 = p[0] * w * 0.5
		var y: Vector3 = p[1] * h * 0.5
		for v in [[-x - y, Vector2(0, 1)], [-x + y, Vector2(0, 0)], [x + y, Vector2(1, 0)],
				[-x - y, Vector2(0, 1)], [x + y, Vector2(1, 0)], [x - y, Vector2(1, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var m: ArrayMesh = st.commit()
	_mesh[key] = m
	return m

static func _bit_mat(tex: String, glow: bool) -> StandardMaterial3D:
	var key := tex + ("+" if glow else "")
	if _mat.has(key):
		return _mat[key]
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(DIR + tex + ".png"):
		m.albedo_texture = load(DIR + tex + ".png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	_mat[key] = m
	return m

static func _fade(c0: Color, c1: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, Color(c1.r, c1.g, c1.b, 0.0))
	g.add_point(0.6, c0.lerp(c1, 0.6))
	return g

static func _make(into: Node3D, at: Vector3, tex: String, glow: bool, w: float, h: float, three := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _bit_mesh(w, h, three)
	p.material_override = _bit_mat(tex, glow)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(p)
	p.global_position = at
	return p

static func _once(p: CPUParticles3D) -> void:
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(p.lifetime + 0.4)

## Sparks thrown off a blow at `at`, flying on along `dir`.
static func sparks(into: Node3D, at: Vector3, dir: Vector3, col: Color, n := 12, speed := 5.0) -> void:
	if into == null:
		return
	var p := _make(into, at, "trace_01", true, 0.09, 0.42)
	p.amount = n
	p.lifetime = 0.45
	p.direction = dir.normalized() + Vector3(0, 0.35, 0)
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	p.color_ramp = _fade(col.lerp(Color.WHITE, 0.5), col)
	_once(p)

## Clods of sand kicked up from the ground at `at`.
static func dirt(into: Node3D, at: Vector3, n := 10, power := 1.0) -> void:
	if into == null:
		return
	var p := _make(into, at + Vector3(0, 0.05, 0), "dirt_01", false, 0.3, 0.3, true)
	p.amount = n
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 2.0 * power
	p.initial_velocity_max = 4.2 * power
	p.gravity = Vector3(0, -12.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * power
	p.color_ramp = _fade(Color(0.62, 0.5, 0.36), Color(0.5, 0.42, 0.32))
	_once(p)

## A torch's living flame with its smoke and flying embers; it burns on.
static func torch(into: Node3D, at: Vector3) -> void:
	if into == null:
		return
	var f := _make(into, at, "fire_01", true, 0.55, 0.55, true)
	f.amount = 10
	f.lifetime = 0.7
	f.direction = Vector3.UP
	f.spread = 12.0
	f.initial_velocity_min = 0.5
	f.initial_velocity_max = 1.0
	f.gravity = Vector3(0, 0.6, 0)
	f.scale_amount_min = 0.6
	f.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.15))
	f.scale_amount_curve = sc
	f.color_ramp = _fade(Color(1.0, 0.78, 0.3, 0.9), Color(0.9, 0.22, 0.05))
	var e := _make(into, at + Vector3(0, 0.2, 0), "circle_05", true, 0.07, 0.07, true)
	e.amount = 6
	e.lifetime = 1.6
	e.direction = Vector3.UP
	e.spread = 30.0
	e.initial_velocity_min = 0.6
	e.initial_velocity_max = 1.5
	e.gravity = Vector3(0.25, 0.3, 0)
	e.color_ramp = _fade(Color(1.0, 0.7, 0.25), Color(1.0, 0.3, 0.1))
	var s := _make(into, at + Vector3(0, 0.45, 0), "smoke_04", false, 0.7, 0.7, true)
	s.amount = 5
	s.lifetime = 2.2
	s.direction = Vector3.UP
	s.spread = 14.0
	s.initial_velocity_min = 0.5
	s.initial_velocity_max = 0.9
	s.gravity = Vector3(0.15, 0.2, 0)
	s.scale_amount_min = 0.5
	s.scale_amount_max = 0.9
	var gc := Curve.new()
	gc.add_point(Vector2(0, 0.4))
	gc.add_point(Vector2(1, 1.3))
	s.scale_amount_curve = gc
	s.color_ramp = _fade(Color(0.2, 0.18, 0.17, 0.32), Color(0.3, 0.28, 0.27))

## Fine sand hanging in the air over the whole fighting ground.
static func air(into: Node3D, rad: float) -> void:
	if into == null:
		return
	var p := _make(into, Vector3(0, 1.6, 0), "circle_05", false, 0.06, 0.06, true)
	p.amount = 70
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(rad, 1.5, rad)
	p.direction = Vector3(1, 0.1, 0.3)
	p.spread = 40.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.5
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.92, 0.75, 0.0))
	g.set_color(1, Color(1.0, 0.92, 0.75, 0.0))
	g.add_point(0.5, Color(1.0, 0.92, 0.75, 0.5))
	p.color_ramp = g

## Stars rising round the winner for a few seconds.
static func victory(into: Node3D, at: Vector3, col: Color) -> void:
	if into == null:
		return
	var p := _make(into, at + Vector3(0, 0.2, 0), "star_06", true, 0.28, 0.28, true)
	p.amount = 26
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.95
	p.emission_ring_inner_radius = 0.75
	p.emission_ring_height = 0.2
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.1
	p.color_ramp = _fade(col.lerp(Color.WHITE, 0.4), col)
	# a tween dies with its node, so nothing fires after the arena is closed
	var tw := p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(2.0)
	tw.tween_callback(p.queue_free)

## Grey smoke drifting up off the one who lost.
static func defeat(into: Node3D, at: Vector3) -> void:
	if into == null:
		return
	var p := _make(into, at + Vector3(0, 0.25, 0), "smoke_04", false, 0.9, 0.9, true)
	p.amount = 9
	p.lifetime = 2.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, 0.15, 0)
	var gc := Curve.new()
	gc.add_point(Vector2(0, 0.5))
	gc.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = gc
	p.color_ramp = _fade(Color(0.35, 0.33, 0.36, 0.4), Color(0.25, 0.24, 0.27))
	# a tween dies with its node, so nothing fires after the arena is closed
	var tw := p.create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(2.6)
	tw.tween_callback(p.queue_free)

## A column of small lights rising round a fighter: `col` gold-blue when his
## skill is charged, green when he heals. A ring opens on the sand under him.
static func rise(into: Node3D, at: Vector3, col: Color, n := 22, tall := 1.0) -> void:
	if into == null:
		return
	var p := _make(into, at + Vector3(0, 0.1, 0), "trace_01", true, 0.22, 0.9)
	p.amount = n * 2
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.85
	p.emission_ring_inner_radius = 0.7
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 4.0
	p.initial_velocity_min = 1.6 * tall
	p.initial_velocity_max = 3.0 * tall
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	p.color_ramp = _fade(col.lerp(Color.WHITE, 0.45), col)
	p.one_shot = true
	p.explosiveness = 0.35
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(p.lifetime + 0.4)
	# small stars climb with the lights
	var st := _make(into, at + Vector3(0, 0.2, 0), "star_06", true, 0.22, 0.22, true)
	st.amount = n
	st.lifetime = 1.1
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	st.emission_ring_axis = Vector3.UP
	st.emission_ring_radius = 0.95
	st.emission_ring_inner_radius = 0.6
	st.emission_ring_height = 0.3
	st.direction = Vector3.UP
	st.spread = 10.0
	st.initial_velocity_min = 1.0 * tall
	st.initial_velocity_max = 2.2 * tall
	st.gravity = Vector3.ZERO
	st.scale_amount_min = 0.5
	st.scale_amount_max = 1.2
	st.color_ramp = _fade(col.lerp(Color.WHITE, 0.3), col)
	st.one_shot = true
	st.explosiveness = 0.35
	st.emitting = true
	st.create_tween().tween_callback(st.queue_free).set_delay(st.lifetime + 0.4)
	# the ring lies flat on the sand and widens as it fades
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.orientation = PlaneMesh.FACE_Y
	ring.mesh = q
	var m: StandardMaterial3D = _bit_mat("circle_02", true).duplicate()
	m.albedo_color = col
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(ring)
	ring.global_position = at + Vector3(0, 0.06, 0)
	ring.scale = Vector3.ONE * 1.2
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 3.0, 0.7)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ring.queue_free)

## A thin line of light left in the air behind a flying arrow (a child of it).
static func arrow_trail(arrow: Node3D, heavy: bool) -> void:
	if arrow == null:
		return
	var p := CPUParticles3D.new()
	p.mesh = _bit_mesh(0.07, 0.07, true)
	p.material_override = _bit_mat("circle_05", true)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.local_coords = false
	p.amount = 28 if heavy else 18
	p.lifetime = 0.35
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.15
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.8 if heavy else 0.5
	p.scale_amount_max = 1.5 if heavy else 0.9
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1.0))
	sc.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = sc
	var col := Color(1.0, 0.6, 0.2) if heavy else Color(1.0, 0.93, 0.75)
	p.color_ramp = _fade(col, col)
	arrow.add_child(p)
	p.position = Vector3(0, 0, 0.4)

## A footprint pressed into the sand: it lies flat, turned the way he walks, and fades.
static func footprint(into: Node3D, at: Vector3, fwd: Vector3) -> void:
	if into == null:
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.38)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m: StandardMaterial3D = _bit_mat("circle_05", false).duplicate()
	m.albedo_color = Color(0.3, 0.2, 0.12, 0.5)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	mi.global_position = Vector3(at.x, 0.025, at.z)
	mi.rotation.y = atan2(fwd.x, fwd.z)
	var tw := mi.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 3.0)
	tw.tween_callback(mi.queue_free)

## A ring of force bursting off a guard: it stands facing the blow and widens.
static func wave(into: Node3D, at: Vector3, dir: Vector3, col: Color, big := 1.0) -> void:
	if into == null:
		return
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m: StandardMaterial3D = _bit_mat("circle_02", true).duplicate()
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	mi.global_position = at
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() > 0.01:
		mi.look_at(at + d, Vector3.UP)
	mi.scale = Vector3.ONE * 0.5 * big
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 2.6 * big, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(mi.queue_free)

## Feathers knocked loose where the eagle strikes: they burst out, then drift
## down turning (Yahya's golden feather, Dec 24; `col` only tints it lightly).
static func feathers(into: Node3D, at: Vector3, col: Color, n := 22) -> void:
	if into == null:
		return
	var p := _make(into, at, "feather", false, 0.2, 0.4)
	p.amount = n
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.damping_min = 2.0
	p.damping_max = 3.5
	p.gravity = Vector3(0.3, -1.6, 0)
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ROTATE_Y, true)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	p.color_ramp = _fade(Color.WHITE, col.lerp(Color.WHITE, 0.6))
	_once(p)

# ---- equipped moves: solid shapes built in the arena (no picture cards) ----

const EL_COL := {"lightning": Color(0.45, 0.78, 1.0), "fire": Color(1.0, 0.5, 0.12),
	"ice": Color(0.62, 0.92, 1.0), "": Color(1.0, 0.82, 0.35)}
const SHELL := "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never;\nuniform vec4 col : source_color = vec4(1.0);\nvoid fragment() {\n\tfloat f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);\n\tALBEDO = col.rgb;\n\tALPHA = col.a * (0.18 + f);\n}\n"
static var _shell: Shader

static func el_color(el: String) -> Color:
	return EL_COL.get(el, EL_COL[""])

static func _glow(col: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.disable_fog = true
	return m

static func _show(into: Node3D, at: Vector3, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	mi.global_position = at
	return mi

## A quick light that lights the sand and the fighters, then dies.
static func flash(into: Node3D, at: Vector3, col: Color, power := 5.0, t := 0.35) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = power
	l.omni_range = 9.0
	into.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, t)
	tw.tween_callback(l.queue_free)

## A solid ring lying on the sand that runs outward.
static func ring(into: Node3D, at: Vector3, col: Color, to := 3.0, t := 0.45) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 6
	var m := _glow(col.lerp(Color.WHITE, 0.25), false)
	var mi := _show(into, at + Vector3(0, 0.08, 0), tm, m)
	mi.scale = Vector3(0.25, 0.6, 0.25)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(to, 0.25, to), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## A round shell of light that swells and thins out (seen the same from any side).
static func shell(into: Node3D, at: Vector3, col: Color, to := 2.2, t := 0.4) -> void:
	if _shell == null:
		_shell = Shader.new()
		_shell.code = SHELL
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 7
	var m := ShaderMaterial.new()
	m.shader = _shell
	m.set_shader_parameter("col", col)
	var mi := _show(into, at, sm, m)
	mi.scale = Vector3.ONE * 0.2
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * to, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(a: float): m.set_shader_parameter("col", Color(col.r, col.g, col.b, a)), 1.0, 0.0, t)
	tw.chain().tween_callback(mi.queue_free)

## One jagged bolt as a solid three-sided bar from `a` down to `b`.
static func _bolt_mesh(a: Vector3, b: Vector3, kinks: int, wide: float, jag: float) -> ArrayMesh:
	var pts: Array[Vector3] = [a]
	for i in range(1, kinks):
		var k := float(i) / float(kinks)
		pts.append(a.lerp(b, k) + Vector3(randf_range(-jag, jag), 0, randf_range(-jag, jag)))
	pts.append(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var w0 := wide * (1.0 - 0.6 * float(i) / float(pts.size()))
		var w1 := wide * (1.0 - 0.6 * float(i + 1) / float(pts.size()))
		for s in 3:
			var a0 := TAU * float(s) / 3.0
			var a1 := TAU * float(s + 1) / 3.0
			var p0 := pts[i] + Vector3(cos(a0), 0, sin(a0)) * w0
			var p1 := pts[i] + Vector3(cos(a1), 0, sin(a1)) * w0
			var q0 := pts[i + 1] + Vector3(cos(a0), 0, sin(a0)) * w1
			var q1 := pts[i + 1] + Vector3(cos(a1), 0, sin(a1)) * w1
			for v in [p0, q0, q1, p0, q1, p1]:
				st.add_vertex(v)
	return st.commit()

## Lightning out of the sky onto one spot: a white-hot bar inside a coloured
## one, two side forks, flickering twice before it burns out.
static func bolt(into: Node3D, at: Vector3, col: Color, tall := 11.0) -> void:
	if into == null:
		return
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at
	var core := _glow(Color(1, 1, 1, 1))
	var skin := _glow(Color(col.r * 0.55, col.g * 0.8, col.b, 0.8), false)
	var parts: Array[MeshInstance3D] = []
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.material_override = core if i == 0 else skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		parts.append(mi)
	var top := Vector3(randf_range(-1.6, 1.6), tall, randf_range(-1.6, 1.6))
	var draw := func():
		var mid := top.lerp(Vector3.ZERO, randf_range(0.35, 0.6))
		parts[0].mesh = _bolt_mesh(top, Vector3.ZERO, 9, 0.07, 0.42)
		parts[1].mesh = _bolt_mesh(top, Vector3.ZERO, 9, 0.24, 0.42)
		for k in 2:
			var end := mid + Vector3(randf_range(-2.4, 2.4), -randf_range(1.8, 3.4), randf_range(-2.4, 2.4))
			parts[2 + k].mesh = _bolt_mesh(mid, end, 5, 0.11, 0.3)
	draw.call()
	var tw := root.create_tween()
	tw.tween_interval(0.07)
	tw.tween_callback(draw)
	tw.tween_interval(0.07)
	tw.tween_callback(draw)
	tw.tween_interval(0.06)
	tw.tween_property(skin, "albedo_color:a", 0.0, 0.16)
	tw.parallel().tween_property(core, "albedo_color:a", 0.0, 0.16)
	tw.tween_callback(root.queue_free)
	flash(into, at + Vector3(0, 1.2, 0), col.lerp(Color.WHITE, 0.4), 7.0, 0.4)
	ring(into, at, col, 3.2)
	shell(into, at + Vector3(0, 0.3, 0), col, 1.7, 0.3)
	sparks(into, at + Vector3(0, 0.3, 0), Vector3.UP, col.lerp(Color.WHITE, 0.5), 20, 7.0)
	dirt(into, at, 12, 1.3)

## Fire bursting up out of one spot: flames and smoke that stand in the arena.
static func blaze(into: Node3D, at: Vector3, col: Color, big := 1.0) -> void:
	if into == null:
		return
	var f := _make(into, at + Vector3(0, 0.2, 0), "fire_01", false, 1.3 * big, 1.3 * big, true)
	f.amount = 30
	f.lifetime = 0.7
	f.direction = Vector3.UP
	f.spread = 38.0
	f.initial_velocity_min = 1.6 * big
	f.initial_velocity_max = 4.6 * big
	f.gravity = Vector3(0, 1.5, 0)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.5 * big
	f.scale_amount_min = 0.6
	f.scale_amount_max = 1.5
	f.color_ramp = _fade(Color(1.0, 0.62, 0.1), Color(0.85, 0.12, 0.02))
	_once(f)
	var s := _make(into, at + Vector3(0, 0.6, 0), "smoke_04", false, 1.3 * big, 1.3 * big, true)
	s.amount = 6
	s.lifetime = 1.3
	s.direction = Vector3.UP
	s.spread = 30.0
	s.initial_velocity_min = 1.2
	s.initial_velocity_max = 2.6
	s.gravity = Vector3(0, 0.8, 0)
	s.color_ramp = _fade(Color(0.25, 0.2, 0.18, 0.55), Color(0.2, 0.2, 0.2))
	_once(s)
	flash(into, at + Vector3(0, 1.0, 0), col, 6.0, 0.5)
	ring(into, at, col, 3.0 * big)
	shell(into, at + Vector3(0, 0.5, 0), col, 2.0 * big, 0.35)
	sparks(into, at + Vector3(0, 0.4, 0), Vector3.UP, Color(1.0, 0.8, 0.4), 16, 6.0)
	dirt(into, at, 8, 1.0)

## Ice breaking up out of the sand: a ring of solid crystals round one spot.
static func spikes(into: Node3D, at: Vector3, col: Color, n := 8, big := 1.0) -> void:
	if into == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col * 0.45
	m.roughness = 0.25
	for i in n + 1:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = randf_range(0.16, 0.28) * big
		c.height = (randf_range(1.0, 1.7) if i < n else 2.3) * big
		c.radial_segments = 5
		c.rings = 1
		var a := TAU * float(i) / float(n)
		var out := Vector3(cos(a), 0, sin(a)) * (0.95 * big if i < n else 0.0)
		var mi := _show(into, at + out + Vector3(0, -c.height * 0.5, 0), c, m)
		if i < n:
			mi.rotation = Vector3(sin(a) * 0.45, randf() * TAU, -cos(a) * 0.45)
		var up := mi.position + Vector3(0, c.height * 0.92, 0)
		var down := mi.position
		var tw := mi.create_tween()
		tw.tween_interval(0.02 * i)
		tw.tween_property(mi, "position", up, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.55)
		tw.tween_property(mi, "position", down, 0.3).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
	flash(into, at + Vector3(0, 1.0, 0), col, 4.0, 0.5)
	ring(into, at, col, 2.8 * big)
	sparks(into, at + Vector3(0, 0.5, 0), Vector3.UP, Color(0.9, 0.98, 1.0), 16, 5.0)

## The World Boss's slam: solid sandstone teeth break out of the ground in a ring and
## chunks of rock fly up and fall back (no glow, no pictures: plain faceted stone).
static func rocks(into: Node3D, at: Vector3, rad := 2.4, n := 11) -> void:
	if into == null:
		return
	dust_ring(into, at, rad * 1.25, 10)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.56, 0.42, 0.27)
	m.roughness = 0.95
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.36, 0.26, 0.17)
	dark.roughness = 0.95
	for i in n:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = randf_range(0.28, 0.5)
		c.height = randf_range(1.1, 2.3)
		c.radial_segments = 5
		c.rings = 1
		var a := TAU * float(i) / float(n) + randf_range(-0.12, 0.12)
		var out := Vector3(cos(a), 0, sin(a)) * rad * randf_range(0.8, 1.05)
		var mi := _show(into, at + out + Vector3(0, -c.height * 0.5, 0), c, m if i % 3 != 0 else dark)
		# every tooth leans away from the middle
		mi.rotation = Vector3(sin(a) * 0.5, randf() * TAU, -cos(a) * 0.5)
		var up := mi.position + Vector3(0, c.height * 0.85, 0)
		var down := mi.position
		var tw := mi.create_tween()
		tw.tween_interval(0.015 * i)
		tw.tween_property(mi, "position", up, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.9)
		tw.tween_property(mi, "position", down, 0.45).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
	for i in 14:
		var b := BoxMesh.new()
		var sz := randf_range(0.12, 0.34)
		b.size = Vector3(sz, sz * randf_range(0.6, 1.0), sz * randf_range(0.7, 1.2))
		var a2 := randf() * TAU
		var from := at + Vector3(cos(a2), 0.1, sin(a2)) * randf_range(0.3, rad * 0.7)
		var far := from + Vector3(cos(a2), 0, sin(a2)) * randf_range(1.0, 3.2)
		var top := (from + far) * 0.5 + Vector3(0, randf_range(1.6, 3.4), 0)
		var ch := _show(into, from, b, dark if i % 2 == 0 else m)
		ch.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var t := randf_range(0.28, 0.42)
		var tw2 := ch.create_tween()
		tw2.tween_property(ch, "position", top, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw2.parallel().tween_property(ch, "rotation", ch.rotation + Vector3(4, 3, 2), t * 2.0)
		tw2.tween_property(ch, "position", Vector3(far.x, sz * 0.4, far.z), t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw2.tween_interval(0.7)
		tw2.tween_property(ch, "scale", Vector3.ONE * 0.01, 0.25)
		tw2.tween_callback(ch.queue_free)
	dirt(into, at, 26, 1.6)
	ring(into, at, Color(0.95, 0.8, 0.55), rad * 1.5, 0.55)

## The World Boss's roar: three shells of force leave his chest one after another and a
## ring runs over the sand.
static func roar(into: Node3D, at: Vector3, col: Color) -> void:
	if into == null:
		return
	for i in 3:
		into.get_tree().create_timer(0.14 * i).timeout.connect(func():
			if is_instance_valid(into):
				shell(into, at, col, 3.2 + 1.4 * i, 0.55))
	ring(into, Vector3(at.x, 0.05, at.z), col, 6.0, 0.8)
	dirt(into, Vector3(at.x, 0, at.z), 18, 1.2)

## A plain burst of force (no element): shell, ring and sparks.
static func burst(into: Node3D, at: Vector3, col: Color, big := 1.0, ground := true) -> void:
	if into == null:
		return
	flash(into, at + Vector3(0, 0.6, 0), col, 5.0, 0.35)
	shell(into, at, col, 1.6 * big, 0.3)
	shell(into, at, col.lerp(Color.WHITE, 0.6), 0.9 * big, 0.22)
	sparks(into, at, Vector3.UP, col.lerp(Color.WHITE, 0.4), 18, 6.5)
	if ground:
		ring(into, Vector3(at.x, 0, at.z), col, 2.8 * big)
		dirt(into, Vector3(at.x, 0, at.z), 8, 1.0)

## The effect of an equipped move, picked by what it is made of. `mode`:
## "spot" lands on a place on the sand, "front" bursts ahead of the fighter.
static func move_fx(into: Node3D, at: Vector3, el: String, mode: String) -> void:
	var col := el_color(el)
	if mode == "spot":
		match el:
			"lightning": bolt(into, at, col)
			"fire":
				blaze(into, at, col, 1.15)
				blast(into, at, 1.0)
			"ice": spikes(into, at, col, 8, 1.35)
			_: burst(into, at + Vector3(0, 0.7, 0), col, 1.3)
	else:
		match el:
			"lightning":
				bolt(into, Vector3(at.x, 0, at.z), col, 7.0)
			"fire": blaze(into, Vector3(at.x, 0, at.z), col, 0.8)
			"ice": spikes(into, Vector3(at.x, 0, at.z), col, 5, 0.7)
			_: burst(into, at, col, 1.0)


# ---------------------------------------------------------------- Dec 26 additions

## An effect of the REEBOO Stylized VFX pack (MIT, addons/reeboo_vfx: "hit_spark",
## "slash"), turned so that it flies along `dir`. Yahya picked this pack as it is.
const PACK := "res://addons/reeboo_vfx/effects/"
static var _pack := {}

static func pack(into: Node3D, nm: String, at: Vector3, dir := Vector3.ZERO, k := 1.0) -> void:
	if into == null:
		return
	if not _pack.has(nm):
		_pack[nm] = load(PACK + nm + ".tscn") if ResourceLoader.exists(PACK + nm + ".tscn") else null
	var ps: PackedScene = _pack[nm]
	if ps == null:
		return
	var b := Basis.IDENTITY
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length() > 0.01:
		b = Basis.looking_at(-d.normalized(), Vector3.UP)
	var fx := VFXEffect.spawn(ps, into, at, b.scaled(Vector3.ONE * k))
	if fx != null:
		for n in fx.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _puff: SphereMesh

## A chunky low-poly ball: the building block of our solid smoke, fire and dust.
static func _puff_mesh() -> SphereMesh:
	if _puff == null:
		_puff = SphereMesh.new()
		_puff.radius = 0.5
		_puff.height = 1.0
		_puff.radial_segments = 7
		_puff.rings = 4
	return _puff

static func _puff_mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.rim_enabled = true
	m.rim = 0.4
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

## A solid explosion (learnt from the packs we tried, built as real shapes): a white
## core, a cluster of fire balls that swell, cool to dark smoke and drift up, a
## shock ring on the sand, flying stones and a flash of light.
static func blast(into: Node3D, at: Vector3, big := 1.0) -> void:
	if into == null:
		return
	var c := Vector3(at.x, maxf(at.y, 0.0) + 0.55 * big, at.z)
	flash(into, c, Color(1.0, 0.72, 0.35), 7.0 * big, 0.45)
	ring(into, Vector3(at.x, 0, at.z), Color(1.0, 0.7, 0.35), 3.6 * big, 0.5)
	# white-hot core
	var cm := _puff_mat(Color(1.0, 0.9, 0.55), 2.2)
	var core := _show(into, c, _puff_mesh(), cm)
	core.scale = Vector3.ONE * 0.3 * big
	var ct := core.create_tween().set_parallel(true)
	ct.tween_property(core, "scale", Vector3.ONE * 2.0 * big, 0.16).set_ease(Tween.EASE_OUT)
	ct.tween_property(cm, "albedo_color:a", 0.0, 0.2)
	ct.chain().tween_callback(core.queue_free)
	# fire balls that turn to smoke
	for i in 9:
		var a := TAU * float(i) / 9.0 + randf() * 0.5
		var out := Vector3(cos(a), randf_range(0.1, 0.9), sin(a)).normalized()
		var hot := Color(1.0, randf_range(0.32, 0.58), 0.06)
		var m := _puff_mat(hot, 1.3)
		m.emission = Color(1.0, 0.28, 0.04)
		var b := _show(into, c + out * 0.2 * big, _puff_mesh(), m)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		b.scale = Vector3.ONE * 0.25 * big
		var size := randf_range(0.85, 1.35) * big
		var t := randf_range(0.75, 1.05)
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "scale", Vector3.ONE * size, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(b, "global_position", c + out * 1.15 * big + Vector3(0, 0.9 * big, 0), t).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "emission_energy_multiplier", 0.0, 0.35).set_delay(0.2)
		tw.tween_property(m, "albedo_color", Color(0.2, 0.17, 0.15, 0.9), 0.35).set_delay(0.22)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.35).set_delay(t - 0.35)
		tw.tween_property(b, "scale", Vector3.ONE * size * 1.3, t - 0.22).set_delay(0.22)
		tw.chain().tween_callback(b.queue_free)
	sparks(into, c, Vector3.UP, Color(1.0, 0.75, 0.3), 18, 7.0)
	rocks(into, Vector3(at.x, 0, at.z), 1.6 * big, 7)

## A ring of solid dust balls rolling outward over the sand and thinning away
## (a landing, a slam, the foot of an explosion).
static func dust_ring(into: Node3D, at: Vector3, rad := 2.0, n := 12, col := Color(0.78, 0.63, 0.44)) -> void:
	if into == null:
		return
	for i in n:
		var a := TAU * float(i) / float(n) + randf() * 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var m := _puff_mat(Color(col.r, col.g, col.b, 0.85).lerp(Color(1, 1, 1, 0.85), randf() * 0.15))
		var b := _show(into, at + out * rad * 0.22 + Vector3(0, 0.12, 0), _puff_mesh(), m)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		b.scale = Vector3.ONE * 0.15
		var size := randf_range(0.4, 0.7) * rad * 0.42
		var t := randf_range(0.55, 0.8)
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "global_position", at + out * rad + Vector3(0, 0.12 + size * 0.45, 0), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(b, "scale", Vector3(size, size * 0.8, size), t).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "rotation:x", b.rotation.x + 2.0, t)
		tw.tween_property(m, "albedo_color:a", 0.0, t * 0.6).set_delay(t * 0.4)
		tw.chain().tween_callback(b.queue_free)
