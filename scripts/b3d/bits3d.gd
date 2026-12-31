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

static var _mist: Shader = null

## His breath in the cold: small soft clouds that drift from the mouth, swell and fade.
static func breath(into: Node3D, at: Vector3, dir: Vector3) -> void:
	if into == null:
		return
	if _mist == null:
		_mist = Shader.new()
		_mist.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled, depth_draw_never;\nuniform float a = 0.0;\nvoid fragment() {\n\tfloat d = clamp(dot(NORMAL, VIEW), 0.0, 1.0);\n\tALBEDO = vec3(0.93, 0.97, 1.0);\n\tALPHA = a * d * d * d;\n}"
	for i in 5:
		var m := ShaderMaterial.new()
		m.shader = _mist
		m.set_shader_parameter("a", 0.0)
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 12
		ball.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(mi)
		mi.global_position = at
		mi.scale = Vector3.ONE * 0.04
		var far := dir * (0.12 + 0.1 * i) + Vector3(randf_range(-0.05, 0.05), 0.03 + 0.05 * i, randf_range(-0.05, 0.05))
		var big := 0.13 + 0.05 * i
		var tw := mi.create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(m, "shader_parameter/a", 0.4, 0.12)
		tw.parallel().tween_property(mi, "scale", Vector3(big * 1.25, big * 0.85, big), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(mi, "position", into.to_local(at + far), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(m, "shader_parameter/a", 0.0, 0.6).set_delay(0.2)
		tw.tween_callback(mi.queue_free)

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
static func footprint(into: Node3D, at: Vector3, fwd: Vector3, deep := 1.0) -> void:
	if into == null:
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.38)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m: StandardMaterial3D = _bit_mat("circle_05", false).duplicate()
	m.albedo_color = Color(0.27, 0.17, 0.1, minf((0.5 if lite or Polish3D.off() else 0.66) * deep, 0.8))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	mi.global_position = Vector3(at.x, 0.025, at.z)
	mi.rotation.y = atan2(fwd.x, fwd.z)
	var tw := mi.create_tween()
	# the lip of sand the foot pushed up ahead of it: a pale crescent past the toe,
	# which is what makes the dark patch read as a dent and not a stain
	if not lite and not Polish3D.off():
		var lq := QuadMesh.new()
		lq.size = Vector2(0.26, 0.16)
		lq.orientation = PlaneMesh.FACE_Y
		var lip := MeshInstance3D.new()
		lip.mesh = lq
		var lm: StandardMaterial3D = _bit_mat("circle_05", false).duplicate()
		lm.albedo_color = Color(1.0, 0.93, 0.78, minf(0.46 * deep, 0.6))
		lip.material_override = lm
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(lip)
		lip.position = Vector3(0, -0.003, 0.2)
		tw.parallel().tween_property(lm, "albedo_color:a", 0.0, 3.0).set_delay(3.0)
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

## Fewer shapes in every self-made effect, for weak phones (Settings > Light effects).
static var lite := false

## How the hit star changes with the weapon: spike count, length and thickness, how many
## wide shards, ring size, chunk count, and how far it is thrown on through the body.
const SHAPES := {
	"sword": {"n": 1.0, "far": 1.0, "fat": 1.0, "shards": 5, "ring": 1.0, "chunks": 1.0, "thru": 0.0},
	"spear": {"n": 0.55, "far": 1.55, "fat": 0.8, "shards": 2, "ring": 0.55, "chunks": 0.7, "thru": 1.5},
	"heavy": {"n": 0.6, "far": 0.85, "fat": 1.9, "shards": 9, "ring": 1.35, "chunks": 1.8, "thru": 0.0},
	"arrow": {"n": 0.45, "far": 0.6, "fat": 0.7, "shards": 0, "ring": 0.45, "chunks": 0.5, "thru": 0.0},
}

## Shader for the solid hit shapes: a Fresnel rim light (the edges take the second colour),
## a white-hot root, extra brightness so it reads as burning, and a procedural-noise fade
## that eats the shape away with a glowing rim instead of shrinking or going see-through.
const HOT := "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform vec4 core : source_color = vec4(1.0);\nuniform vec4 edge : source_color = vec4(1.0);\nuniform float fade = 0.0;\nuniform float glow = 1.25;\nuniform float root = 1.0;\nvarying vec3 lp;\nfloat h3(vec3 p) {\n\tp = fract(p * 0.3183099 + 0.1);\n\tp *= 17.0;\n\treturn fract(p.x * p.y * p.z * (p.x + p.y + p.z));\n}\nfloat noise(vec3 x) {\n\tvec3 i = floor(x);\n\tvec3 f = fract(x);\n\tf = f * f * (3.0 - 2.0 * f);\n\treturn mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);\n}\nvoid vertex() {\n\tlp = VERTEX;\n}\nvoid fragment() {\n\tfloat n = noise(lp * 7.0) * 0.7 + noise(lp * 19.0) * 0.3;\n\tif (n < fade) {\n\t\tdiscard;\n\t}\n\tfloat rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.4);\n\tvec3 c = mix(core.rgb, edge.rgb, clamp(rim * 1.3, 0.0, 1.0));\n\tc = mix(vec3(1.0, 0.97, 0.88), c, mix(1.0, smoothstep(-0.5, 0.05, lp.y), root));\n\tc = mix(vec3(1.0, 0.95, 0.75), c, smoothstep(fade, fade + 0.1, n));\n\tALBEDO = c * glow;\n}\n"
static var _hot: Shader
static var _veil: Shader

static func _hot_mat(core: Color, edge: Color, root := 1.0) -> ShaderMaterial:
	if _hot == null:
		_hot = Shader.new()
		_hot.code = HOT
	var m := ShaderMaterial.new()
	m.shader = _hot
	m.set_shader_parameter("core", core)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("root", root)
	return m

## The dark colour of a palette: the same shape, but see-through like smoked glass in the
## middle (`see`), with its rim (`rim`) more solid. Plain black was too heavy (Yahya, Dec 30).
static func _veil_mat(core: Color, edge: Color, see := 0.38, rim := 0.85) -> ShaderMaterial:
	if _veil == null:
		_veil = Shader.new()
		_veil.code = HOT.replace("render_mode unshaded, cull_disabled;", "render_mode unshaded, cull_back, depth_draw_never;\nuniform float see = 0.4;\nuniform float see_rim = 0.85;") \
			.replace("\tALBEDO = c * glow;\n", "\tALBEDO = c * glow;\n\tALPHA = mix(see, see_rim, clamp(rim, 0.0, 1.0));\n")
	var m := ShaderMaterial.new()
	m.shader = _veil
	m.set_shader_parameter("core", core)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("root", 0.0)
	m.set_shader_parameter("see", see)
	m.set_shader_parameter("see_rim", rim)
	return m

static func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## A solid burst at the place a blow lands, in layers that are all shades of one colour:
## wide jagged shards (deep shade), thin spikes (hot shade), a ring that runs outward
## facing the blow (pale shade), small chunks that fly off and fall, a white core in a
## soft halo, and a quick light on the fighters. Built after studying Effekseer's "hit"
## sample, as real meshes with our own shader (rim light, glow, noise fade).
##
## `sweep` is the way the blade was moving: spikes and chunks are thrown along it. `lay`
## lays the whole burst in the plane facing the blow (on a shield, when it is blocked).
## From big 1.3 up (the killing blow) a second, wider ring follows the first.
##
## `shape` fits the weapon: "sword" (the default), "spear" (a narrow, long burst that goes
## on through the body the way of the thrust), "heavy" (axe, mace: fewer, fatter spikes,
## more shards and chunks, a wider ring) and "arrow" (a small splash back at the shooter).
##
## `pal` [main, dark, third] paints it in three colours instead of shades of one: dark
## shards and chunks rimmed with the main colour, main and dark spikes, a thin third ring.
## With Bits3D.lite on (weak phones) it keeps the spikes and ring and drops the rest.
static func star(into: Node3D, at: Vector3, dir: Vector3, col: Color, big := 1.0, sweep := Vector3.ZERO, lay := false, shape := "sword", pal: Array = []) -> void:
	var sh: Dictionary = SHAPES.get(shape, SHAPES["sword"])
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at
	var way := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var slash := sweep.normalized() if sweep.length() > 0.01 else Vector3.ZERO
	# every layer is a shade of the commander's own colour: hot (nearly white), the
	# colour itself, deep (darker and richer) and pale (a light tint for the ring)
	var hot_c := col.lerp(Color.WHITE, 0.5)
	var deep_c := Color.from_hsv(col.h, minf(1.0, col.s + 0.2), col.v * 0.55)
	var acc_c := col.lerp(Color.WHITE, 0.22)
	var m_spike := _hot_mat(hot_c, col)
	var m_shard := _hot_mat(col, deep_c)
	var m_ring := _hot_mat(Color.WHITE, acc_c, 0.0)
	var m_chunk := _hot_mat(deep_c, col, 0.0)
	var m_spike2 := m_spike
	var m_chunk2 := m_chunk
	if pal.size() == 3:
		m_spike = _hot_mat(col, col.darkened(0.25), 0.5)
		m_spike2 = _veil_mat(pal[1], pal[1], 0.45, 0.45)
		m_shard = _veil_mat(pal[1], col)
		m_ring = _hot_mat(pal[2], col, 0.0)
		m_chunk = _veil_mat(pal[1], col, 0.5)
		m_chunk2 = _hot_mat(pal[2], Color.WHITE, 0.0)
		for m in [m_spike, m_spike2, m_shard, m_chunk]:
			m.set_shader_parameter("glow", 1.0)   # brighter turns the gold into lemon
		hot_c = col.lerp(Color.WHITE, 0.2)
		acc_c = pal[1]
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.5
	spike.height = 1.0
	spike.radial_segments = 3
	spike.rings = 1
	spike.cap_top = false
	var n := int((13 + int(5.0 * big)) * float(sh["n"]) * (0.5 if lite else 1.0))
	var shards := int(float(sh["shards"]) * (0.4 if lite else 1.0))
	var thru: Vector3 = -way * float(sh["thru"])
	for i in n + shards:
		var wide := i >= n
		var v := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		if v.length() < 0.05:
			v = Vector3.UP
		if lay:
			v -= way * v.dot(way)
			v = v.normalized() if v.length() > 0.05 else way.cross(Vector3.RIGHT).normalized()
		else:
			v = (v.normalized() + way * (0.25 if wide else 0.45) + slash * (0.5 if wide else 0.9) + thru).normalized()
		var arm := Node3D.new()
		root.add_child(arm)
		arm.quaternion = Quaternion(Vector3.UP, v) if v.dot(Vector3.UP) > -0.995 else Quaternion(Vector3.RIGHT, PI)
		arm.rotate_object_local(Vector3.UP, randf() * TAU)
		_part(arm, spike, m_shard if wide else (m_spike if i % 5 < 3 else m_spike2)).position.y = 0.5
		var far := (randf_range(0.5, 0.85) if wide else randf_range(0.9, 1.7)) * big * float(sh["far"])
		var fat := (randf_range(0.28, 0.42) if wide else randf_range(0.06, 0.12)) * big * float(sh["fat"])
		var flat := 0.25 if wide else 1.0
		arm.scale = Vector3(fat, far * 0.2, fat * flat)
		var tw := arm.create_tween()
		tw.tween_property(arm, "scale", Vector3(fat, far, fat * flat), 0.05 if wide else 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(arm, "scale", Vector3(fat * 0.35, far * (1.05 if wide else 1.3), fat * flat * 0.35), 0.16)
	# the shards burn away first, the spikes a moment later
	var tf := root.create_tween().set_parallel(true)
	tf.tween_method(func(x: float) -> void: m_shard.set_shader_parameter("fade", x), 0.0, 1.0, 0.16).set_delay(0.04)
	tf.tween_method(func(x: float) -> void: 
		m_spike.set_shader_parameter("fade", x)
		m_spike2.set_shader_parameter("fade", x), 0.0, 1.0, 0.17).set_delay(0.08)
	# ring facing the blow
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 1.0
	tm.rings = 20
	tm.ring_segments = 4
	var hoop := Node3D.new()
	root.add_child(hoop)
	hoop.quaternion = Quaternion(Vector3.UP, way) if way.dot(Vector3.UP) > -0.995 else Quaternion(Vector3.RIGHT, PI)
	_part(hoop, tm, m_ring)
	var rk: float = sh["ring"]
	hoop.scale = Vector3(0.15, 0.5, 0.15) * big
	var tr := hoop.create_tween().set_parallel(true)
	tr.tween_property(hoop, "scale", Vector3(0.8 * rk, 0.14, 0.8 * rk) * big, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tr.tween_property(hoop, "position", way * 0.25 * big, 0.24)
	tr.tween_method(func(x: float) -> void: m_ring.set_shader_parameter("fade", x), 0.0, 1.0, 0.16).set_delay(0.09)
	if big >= 1.3:
		var m_ring2 := _hot_mat(acc_c, col, 0.0)
		var hoop2 := Node3D.new()
		root.add_child(hoop2)
		hoop2.quaternion = hoop.quaternion
		_part(hoop2, tm, m_ring2)
		hoop2.scale = Vector3(0.15, 0.4, 0.15) * big
		var t2 := hoop2.create_tween().set_parallel(true)
		t2.tween_property(hoop2, "scale", Vector3(1.15, 0.1, 1.15) * big, 0.34).set_delay(0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t2.tween_method(func(x: float) -> void: m_ring2.set_shader_parameter("fade", x), 0.0, 1.0, 0.2).set_delay(0.2)
	# chunks that fly off and fall
	var bit := CylinderMesh.new()
	bit.top_radius = 0.0
	bit.bottom_radius = 0.5
	bit.height = 1.0
	bit.radial_segments = 3
	bit.rings = 1
	for i in (0 if lite else int((5 + int(3.0 * big)) * float(sh["chunks"]))):
		var c := _part(root, bit, m_chunk2 if i % 3 == 2 else m_chunk)
		var sz := randf_range(0.07, 0.14) * big
		c.scale = Vector3(sz, sz * randf_range(1.0, 1.8), sz)
		c.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var v2 := (Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1)).normalized() + way * 0.7 + slash * 1.1 + thru).normalized() * randf_range(2.4, 4.6) * minf(big, 1.2)
		var spin := Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
		var r0 := c.rotation
		var life := randf_range(0.32, 0.46)
		var tc2 := c.create_tween()
		tc2.tween_method(func(t: float) -> void:
			c.position = v2 * t + Vector3(0, -6.5 * t * t, 0)
			c.rotation = r0 + spin * t, 0.0, life, life)
	tf.tween_method(func(x: float) -> void: 
		m_chunk.set_shader_parameter("fade", x)
		m_chunk2.set_shader_parameter("fade", x), 0.0, 1.0, 0.2).set_delay(0.26)
	# white core inside a soft halo
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var core := _part(root, ball, _glow(Color(1, 1, 1), false))
	core.scale = Vector3.ONE * 0.12 * big
	var tc := core.create_tween()
	tc.tween_property(core, "scale", Vector3.ONE * 0.4 * big, 0.05)
	tc.tween_property(core, "scale", Vector3.ONE * 0.001, 0.1)
	if not lite and shape != "arrow":
		if _shell == null:
			_shell = Shader.new()
			_shell.code = SHELL
		var hm := ShaderMaterial.new()
		hm.shader = _shell
		hm.set_shader_parameter("col", Color(hot_c.r, hot_c.g, hot_c.b, 0.55))
		var halo := _part(root, ball, hm)
		halo.scale = Vector3.ONE * 0.3 * big
		var th := halo.create_tween().set_parallel(true)
		th.tween_property(halo, "scale", Vector3.ONE * 1.5 * big, 0.2).set_ease(Tween.EASE_OUT)
		th.tween_method(func(x: float) -> void: hm.set_shader_parameter("col", Color(hot_c.r, hot_c.g, hot_c.b, x)), 0.55, 0.0, 0.2)
	if big >= 0.95 and not lite:
		flash(into, at, hot_c, 2.2, 0.16)
	var te := root.create_tween()
	te.tween_interval(0.55)
	te.tween_callback(root.queue_free)

## Sparks off armour: thin solid streaks of hot steel that fly out, turn the way they
## travel and fall, steel-white at the head and the commander's colour behind.
static func metal(into: Node3D, at: Vector3, dir: Vector3, col: Color, big := 1.0, pal: Array = []) -> void:
	var way := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at
	var streak := CylinderMesh.new()
	streak.top_radius = 0.0
	streak.bottom_radius = 0.5
	streak.height = 1.0
	streak.radial_segments = 3
	streak.rings = 1
	var m := _hot_mat(Color(1.0, 0.97, 0.9), col.lerp(Color.WHITE, 0.25), 0.0)
	if pal.size() == 3:
		m = _hot_mat(pal[2], col, 0.0)
	m.set_shader_parameter("glow", 1.5)
	for i in (6 if lite else 14 + int(6.0 * big)):
		var c := _part(root, streak, m)
		var v := (Vector3(randf_range(-1, 1), randf_range(-0.3, 1.1), randf_range(-1, 1)).normalized() + way * 0.9).normalized() * randf_range(3.5, 8.0)
		var long := randf_range(0.26, 0.5) * big
		var life := randf_range(0.22, 0.4)
		var tw := c.create_tween()
		tw.tween_method(func(t: float) -> void:
			var vel := v + Vector3(0, -13.0 * t, 0)
			c.position = v * t + Vector3(0, -6.5 * t * t, 0)
			var d := vel.normalized()
			# the streak's point leads, its tail trails behind
			c.quaternion = Quaternion(Vector3.UP, d) if d.dot(Vector3.UP) > -0.995 else Quaternion(Vector3.RIGHT, PI)
			var k := 1.0 - t / life
			c.scale = Vector3(0.06 * k + 0.012, long * (0.4 + 0.6 * k), 0.06 * k + 0.012), 0.0, life, life)
		tw.tween_callback(c.queue_free)
	var te := root.create_tween()
	te.tween_interval(0.5)
	te.tween_callback(root.queue_free)

static var _crescent: ArrayMesh

## A solid crescent: an arc that tapers to a point at both ends, with a ridge so it has
## thickness from every side. Radius 1 in its own XZ plane.
static func _crescent_mesh() -> ArrayMesh:
	if _crescent != null:
		return _crescent
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 16
	var span := deg_to_rad(210.0)
	var ring := []
	for i in seg + 1:
		var u := i / float(seg)
		var a := span * (u - 0.5)
		var w := sin(PI * u)
		var o := Vector3(cos(a), 0, sin(a))
		ring.append([o * (1.0 + 0.13 * w), o * (1.0 - 0.13 * w), o + Vector3(0, 0.09 * w, 0), o - Vector3(0, 0.05 * w, 0)])
	for i in seg:
		var p: Array = ring[i]
		var q: Array = ring[i + 1]
		for pair in [[0, 2], [2, 1], [1, 3], [3, 0]]:
			var a0: Vector3 = p[pair[0]]
			var a1: Vector3 = p[pair[1]]
			var b0: Vector3 = q[pair[0]]
			var b1: Vector3 = q[pair[1]]
			for v in [a0, b0, a1, a1, b0, b1]:
				st.add_vertex(v)
	st.generate_normals()
	_crescent = st.commit()
	return _crescent

## Wind as solid shapes: a few crescents that whirl round the line `dir`, widen and run
## forward along it, each a different shade of the one colour, then burn away. Built after
## studying Effekseer's "wind" sample (reference only).
static func gale(into: Node3D, at: Vector3, dir: Vector3, col: Color, big := 1.0, reach := 1.6, pal: Array = []) -> void:
	var way := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at
	root.quaternion = Quaternion(Vector3.UP, way) if way.dot(Vector3.UP) > -0.995 else Quaternion(Vector3.RIGHT, PI)
	var shades := [col.lerp(Color.WHITE, 0.55), col, Color.from_hsv(col.h, minf(1.0, col.s + 0.2), col.v * 0.6), col.lerp(Color.WHITE, 0.25)]
	if pal.size() == 3:
		shades = [col, pal[1], pal[2], pal[1]]
	var n := 2 if lite else 4
	for i in n:
		var m := _hot_mat(shades[i % 4], (shades[(i + 1) % 4] as Color), 0.0)
		m.set_shader_parameter("glow", 1.15)
		if pal.size() == 3:
			# only one of the four is of the third colour, the dark ones are rimmed with the main
			m = _hot_mat(shades[i], col.darkened(0.3) if i == 0 else (pal[1] if i == 2 else col), 0.0)
			if i % 2 == 1:
				m = _veil_mat(pal[1], col)
			m.set_shader_parameter("glow", 1.0)
		var spin := Node3D.new()
		root.add_child(spin)
		var c := _part(spin, _crescent_mesh(), m)
		c.rotation = Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		var r0 := randf_range(0.25, 0.4) * big
		var r1 := randf_range(0.7, 1.05) * big
		spin.rotation.y = TAU * i / n + randf() * 0.6
		spin.position.y = -0.2 * i / float(n)
		spin.scale = Vector3(r0, r0 * 1.4, r0)
		var life := randf_range(0.3, 0.4)
		var turn := randf_range(5.0, 7.5) * (1.0 if i % 2 == 0 else 0.8)
		var a0 := spin.rotation.y
		var y0 := spin.position.y
		var far := reach * randf_range(0.6, 1.0)
		var tw := spin.create_tween().set_parallel(true)
		tw.tween_method(func(u: float) -> void:
			var e := 1.0 - (1.0 - u) * (1.0 - u)
			spin.rotation.y = a0 + turn * e
			spin.position.y = y0 + far * e
			var r := lerpf(r0, r1, e)
			spin.scale = Vector3(r, r * 1.4, r), 0.0, 1.0, life)
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter("fade", x), 0.0, 1.0, life * 0.6).set_delay(life * 0.4)
	var te := root.create_tween()
	te.tween_interval(0.5)
	te.tween_callback(root.queue_free)

## A glowing cut left on a body where the blade passed: a thin solid sliver lying along
## the blade's way, which rides with `body` (the fighter) for a moment, then burns away.
static func cut(into: Node3D, body: Node3D, at: Vector3, along: Vector3, out: Vector3, col: Color, big := 1.0, pal: Array = []) -> void:
	if lite:
		return
	var a := along.normalized() if along.length() > 0.01 else Vector3.DOWN
	var o := out.normalized() if out.length() > 0.01 else Vector3.BACK
	a = (a - o * a.dot(o))
	a = a.normalized() if a.length() > 0.05 else Vector3.UP
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 1.0, 0.04)
	var m := _hot_mat(col.lerp(Color.WHITE, 0.6) if pal.is_empty() else col, col if pal.is_empty() else pal[1], 0.0)
	m.set_shader_parameter("glow", 1.5 if pal.is_empty() else 1.0)
	var mi := _part(into, bm, m)
	mi.global_position = at
	mi.global_basis = Basis(a.cross(o).normalized(), a, o).orthonormalized()
	var off := at - body.global_position
	var long := 0.7 * big
	mi.scale = Vector3(1.0, 0.05, 1.0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.0, long, 1.0), 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.16)
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter("fade", x), 0.0, 1.0, 0.22)
	tw.tween_callback(mi.queue_free)
	var tf := mi.create_tween()
	tf.tween_method(func(_x: float) -> void:
		if is_instance_valid(body):
			mi.global_position = body.global_position + off, 0.0, 1.0, 0.44)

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
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.56, 0.42, 0.27)
	m.roughness = 0.95
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.36, 0.26, 0.17)
	dark.roughness = 0.95
	# normal mapping: cracks cut into the rock teeth
	if not lite and not Polish3D.off():
		m = Polish3D.cracked(m, 1.6, 1.4)
		dark = Polish3D.cracked(dark, 1.6, 1.4)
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
			"fire": blaze(into, at, col, 1.15)
			"ice": spikes(into, at, col, 8, 1.35)
			_: burst(into, at + Vector3(0, 0.7, 0), col, 1.3)
	else:
		match el:
			"lightning":
				bolt(into, Vector3(at.x, 0, at.z), col, 7.0)
			"fire": blaze(into, Vector3(at.x, 0, at.z), col, 0.8)
			"ice": spikes(into, Vector3(at.x, 0, at.z), col, 5, 0.7)
			_: burst(into, at, col, 1.0)
