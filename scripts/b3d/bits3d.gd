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
	p.get_tree().create_timer(p.lifetime + 0.4).timeout.connect(p.queue_free)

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
	p.get_tree().create_timer(3.2).timeout.connect(func(): p.emitting = false)
	p.get_tree().create_timer(5.2).timeout.connect(p.queue_free)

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
	p.get_tree().create_timer(3.0).timeout.connect(func(): p.emitting = false)
	p.get_tree().create_timer(5.6).timeout.connect(p.queue_free)
