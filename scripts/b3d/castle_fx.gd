class_name CastleFx
## The effects of the castle Arena's walk-in (Yahya, Jan 2 2027: "approve them as a
## draft"). Every one is made of real small 3D shapes (boxes, prisms, extruded letters),
## never picture cards, and is coloured in shades of the commander's own colour:
##   steps    grains of sand kicked up at each footfall
##   gate     crumbs of stone fall from the arch, sparks fly where the grille runs up
##   shaft    evening light falls through the open gate onto the floor
##   flare    the fire bowls leap up as he passes between them, and at a heavy blow
##   petals   the crowd throws petals over its commander
##   name     his name stands up out of the floor in cut letters
##   birds    birds rise off the gatehouse when its gate opens
## (The banners' gust and the grille itself are in Castle3D.)

static var _mesh := {}
static var _live: Array = []     # what must go when the walk-in ends: shafts, names

static func _shape(kind: String) -> Mesh:
	if not _mesh.has(kind):
		var m: Mesh
		match kind:
			"grain":
				var b := BoxMesh.new()
				b.size = Vector3(0.05, 0.05, 0.05)
				m = b
			"crumb":
				var b2 := BoxMesh.new()
				b2.size = Vector3(0.11, 0.08, 0.09)
				m = b2
			"spark":
				var b3 := BoxMesh.new()
				b3.size = Vector3(0.025, 0.16, 0.025)
				m = b3
			"petal":
				var b4 := BoxMesh.new()
				b4.size = Vector3(0.11, 0.012, 0.07)
				m = b4
			"shard":
				var ps := PrismMesh.new()
				ps.size = Vector3(0.14, 0.12, 0.03)
				m = ps
			"plank":
				var bp := BoxMesh.new()
				bp.size = Vector3(0.34, 0.035, 0.09)
				m = bp
			"tongue":
				var p := PrismMesh.new()
				p.size = Vector3(0.16, 0.5, 0.05)
				m = p
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		if kind in ["spark", "tongue"]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if kind == "petal":
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.surface_set_material(0, mat)
		_mesh[kind] = m
	return _mesh[kind]

## A burst of small solid pieces; it frees itself when the last has fallen.
static func _burst(into: Node3D, at: Vector3, kind: String, n: int, life: float, cols: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _shape(kind)
	p.amount = maxi(1, n)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.position = at
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0]) if cols.size() >= 3 else PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray(cols.slice(0, 3)) if cols.size() >= 3 else PackedColorArray([cols[0], cols[-1]])
	p.color_initial_ramp = g
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.particle_flag_rotate_y = true
	into.add_child(p)
	p.emitting = true
	into.get_tree().create_timer(life + 0.6).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())
	return p

## Shades of one colour: light, itself, deep.
static func shades(c: Color) -> Array:
	return [c.lightened(0.45), c, c.darkened(0.3)]

# ---------------------------------------------------------------- steps
## One footfall on the sandy stone: a few grains fly back and aside. No two alike.
static func step(into: Node3D, at: Vector3, way: Vector3) -> void:
	if Bits3D.lite:
		return
	var p := _burst(into, at + Vector3(0, 0.04, 0), "grain", randi_range(4, 10), randf_range(0.35, 0.6), [Color("#e9c995"), Color("#cfa56c"), Color("#b08a5c")])
	p.direction = (-way + Vector3(randf_range(-0.5, 0.5), randf_range(0.7, 1.3), 0)).normalized()
	p.spread = randf_range(22.0, 48.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = randf_range(1.6, 2.6)
	p.gravity = Vector3(0, -7.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = randf_range(1.0, 1.7)

# ---------------------------------------------------------------- the gate opens
## a = the gate's angle in the ring. Stone crumbs fall from the arch as the leaves start
## to move; sparks fly from both sides of the grille while it runs up.
static func gate(into: Node3D, a: float, col: Color) -> void:
	if Bits3D.lite:
		return
	var face := Castle3D.R - 0.6
	for i in 5:
		var x := randf_range(-1.6, 1.6)
		var d := _burst(into, Castle3D._at(a, face - 0.2, 0.0) + Vector3(cos(a), 0, sin(a)) * x + Vector3(0, randf_range(3.6, 5.0), 0), "crumb", randi_range(3, 7), 1.1, [Color("#dcc094"), Color("#b8996c"), Color("#8f7350")])
		d.direction = Vector3.DOWN
		d.spread = 25.0
		d.initial_velocity_min = 0.0
		d.initial_velocity_max = 0.8
		d.gravity = Vector3(0, -8.0, 0)
		d.explosiveness = 0.55
		d.scale_amount_min = 0.4
		d.scale_amount_max = 1.1
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var at := Castle3D._at(a, face - 1.2, 0.0) + Vector3(cos(a), 0, sin(a)) * s * 1.7 + Vector3(0, 1.2 + k * 1.3, 0)
			var wait := 0.12 + k * 0.22 + randf() * 0.1
			into.get_tree().create_timer(wait).timeout.connect(func():
				if not is_instance_valid(into):
					return
				var sp := _burst(into, at, "spark", randi_range(5, 11), 0.45, [Color.WHITE.lerp(col, 0.25), col.lightened(0.35), col])
				sp.direction = Vector3(-sin(a), 0.5, cos(a)).normalized()
				sp.spread = 40.0
				sp.initial_velocity_min = 1.5
				sp.initial_velocity_max = 4.0
				sp.gravity = Vector3(0, -9.0, 0)
				sp.particle_flag_align_y = true)

# ---------------------------------------------------------------- the shaft of light
## Evening light through the open gate: a bright patch on the floor and a thin wedge of
## lit air over it, both in the commander's colour. Returns its material; alpha follows
## the gate (set "k" 0..1).
static func shaft(into: Node3D, a: float, col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.8, 0.5);
uniform float k = 0.0;
void fragment() {
	ALBEDO = col;
	ALPHA = COLOR.a * k;
}"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", col.lerp(Color("#ffd9a0"), 0.35))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w0 := 1.7          # half the doorway
	var w1 := 3.1          # half the patch's far end
	var far := 10.5
	var top := 4.4
	# in the gate's own metres: x along the wall, z out into the yard, y up
	var quad := func(p: Array, al: Array) -> void:
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 1, 1, al[i]))
			st.add_vertex(p[i])
	# the patch on the floor, brightest at the threshold
	quad.call([Vector3(-w0, 0.03, 0), Vector3(w0, 0.03, 0), Vector3(w1, 0.03, far), Vector3(-w1, 0.03, far)], [0.34, 0.34, 0.0, 0.0])
	# the lit air: two slanted sides and the slanted top of the wedge
	for s: float in [-1.0, 1.0]:
		quad.call([Vector3(s * w0, 0.03, 0), Vector3(s * w0, top, 0), Vector3(s * w1, 0.03, far), Vector3(s * (w0 + w1) * 0.5, 0.03, far * 0.5)], [0.05, 0.07, 0.0, 0.02])
	quad.call([Vector3(-w0, top, 0), Vector3(w0, top, 0), Vector3(w1, 0.03, far), Vector3(-w1, 0.03, far)], [0.05, 0.05, 0.0, 0.0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Castle3D._at(a, Castle3D.R - 0.9, 0.0)
	mi.rotation.y = -a
	into.add_child(mi)
	_live.append(mi)
	return m

# ---------------------------------------------------------------- the fire bowls leap
## fires: the flame nodes of the bowls (Castle3D keeps them). They swell and settle, and
## tongues of the commander's colour leap from each.
static func flare(into: Node3D, fires: Array, col: Color, power := 1.0) -> void:
	for f in fires:
		if not is_instance_valid(f):
			continue
		var n := f as Node3D
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * (1.0 + 1.1 * power), 0.12)
		tw.tween_property(n, "scale", Vector3.ONE, 0.55 + randf() * 0.25)
		if Bits3D.lite:
			continue
		var t := _burst(into, n.global_position + Vector3(0, 0.1, 0), "tongue", randi_range(6, 12), randf_range(0.45, 0.7), [Color.WHITE.lerp(col, 0.3), col.lightened(0.3), col])
		t.direction = Vector3.UP
		t.spread = randf_range(14.0, 30.0)
		t.initial_velocity_min = 1.6 * power
		t.initial_velocity_max = randf_range(3.0, 4.6) * power
		t.gravity = Vector3(0, -2.0, 0)
		t.angular_velocity_min = -40.0
		t.angular_velocity_max = 40.0
		t.particle_flag_align_y = true
		var sc := Curve.new()
		sc.add_point(Vector2(0, 1.0))
		sc.add_point(Vector2(1, 0.0))
		t.scale_amount_curve = sc

# ---------------------------------------------------------------- petals
## The crowd throws petals from the walls on both sides of the gate; they drift down
## over the commander's way in, turning, in shades of his colour.
static func petals(into: Node3D, a: float, col: Color) -> void:
	if Bits3D.lite:
		return
	for s: float in [-1.0, 0.0, 1.0]:
		var p := _burst(into, Castle3D._at(a, 12.5 + absf(s) * 3.5, 8.0) + Vector3(cos(a), 0, sin(a)) * s * 5.5, "petal", randi_range(45, 70), 5.5, shades(col))
		p.explosiveness = 0.25
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(3.2, 0.6, 3.6)
		p.direction = Vector3(-sin(a) * s * -0.4, -1, cos(a) * 0.1).normalized()
		p.spread = 50.0
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.4
		p.gravity = Vector3(0.25, -1.5, 0.1)
		p.damping_min = 0.6
		p.damping_max = 1.2
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.5
		p.particle_flag_rotate_y = false
		p.angular_velocity_min = -220.0
		p.angular_velocity_max = 220.0

## The commander has won: petals fall over him from every side of the yard, in shades
## of his colour, each cloud its own size.
static func petal_rain(into: Node3D, at: Vector3, col: Color) -> void:
	if Bits3D.lite:
		return
	for i in 5:
		var off := Vector3(randf_range(-5.0, 5.0), randf_range(6.0, 8.5), randf_range(-5.0, 5.0))
		var p := _burst(into, at + off, "petal", randi_range(35, 70), randf_range(4.5, 6.5), shades(col))
		p.explosiveness = randf_range(0.1, 0.4)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(randf_range(2.0, 3.5), 0.6, randf_range(2.0, 3.5))
		p.direction = Vector3.DOWN
		p.spread = 55.0
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.4
		p.gravity = Vector3(randf_range(-0.3, 0.3), -1.5, randf_range(-0.3, 0.3))
		p.damping_min = 0.6
		p.damping_max = 1.2
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.5
		p.particle_flag_rotate_y = false

## A fighter is thrown onto the jars or the crates at the edge of the paving: they
## break into real pieces that fly the way he was going. Each break is its own: the
## count, the speed and the spread are drawn anew.
static func smash(into: Node3D, at: Vector3, way: Vector3, kind: String) -> void:
	var cols: Array = [Color("#c98a5a"), Color("#a9683f"), Color("#7d4a2c")] if kind == "jar" else [Color("#b98a55"), Color("#8a5f36"), Color("#5e3f24")]
	var n := randi_range(7, 10) if Bits3D.lite else randi_range(14, 24)
	for i in n:
		var pc := Piece.new()
		var mi := MeshInstance3D.new()
		if kind == "jar":
			# a curved sherd: a thin wedge, each its own size
			var pm := PrismMesh.new()
			pm.size = Vector3(randf_range(0.12, 0.3), randf_range(0.1, 0.26), randf_range(0.025, 0.05))
			pm.left_to_right = randf_range(0.1, 0.9)
			mi.mesh = pm
		else:
			# a plank or a splinter of one
			var bm := BoxMesh.new()
			bm.size = Vector3(randf_range(0.18, 0.62), 0.04, randf_range(0.05, 0.14))
			mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = (cols[randi() % 3] as Color).lerp(cols[randi() % 3], randf())
		mat.roughness = 1.0
		mi.material_override = mat
		pc.add_child(mi)
		pc.position = at + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 1.0), randf_range(-0.5, 0.5))
		pc.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		pc.vel = (way + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))).normalized() * randf_range(1.0, 5.5) + Vector3(0, randf_range(1.5, 4.5), 0)
		pc.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		pc.flat_y = 0.03 if kind != "jar" else randf_range(0.02, 0.05)
		into.add_child(pc)
	Ghost3D.sound("castle_jar" if kind == "jar" else "castle_crate", -3.0)

## One broken piece: it flies, falls, skids a little and then lies where it stopped for
## the rest of the fight (Yahya: "their remains stay on the yard, they do not vanish").
class Piece extends Node3D:
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var flat_y := 0.03
	var hops := 0
	func _process(dt: float) -> void:
		vel.y -= 13.0 * dt
		position += vel * dt
		rotation += spin * dt
		# it never leaves the yard
		var flat := Vector2(position.x, position.z)
		if flat.length() > Castle3D.R - 1.2:
			flat = flat.limit_length(Castle3D.R - 1.2)
			position.x = flat.x
			position.z = flat.y
			vel.x *= -0.3
			vel.z *= -0.3
		if position.y <= flat_y and vel.y < 0.0:
			position.y = flat_y
			hops += 1
			if hops >= 2 or absf(vel.y) < 1.6:
				# at rest: lying flat, turned whichever way it came down
				rotation = Vector3(0.0 if randf() < 0.8 else randf_range(-0.3, 0.3), rotation.y, PI / 2 if get_child(0).mesh is PrismMesh else 0.0)
				if get_child(0).mesh is PrismMesh:
					rotation = Vector3(PI / 2, rotation.y, 0)
				set_process(false)
				return
			vel = Vector3(vel.x * 0.45, -vel.y * 0.3, vel.z * 0.45)
			spin *= 0.5

## A heavy blow shakes the walls: grit and small stones drop from the battlements at a
## few places nearest the blow, never the same places twice.
static func wall_grit(into: Node3D, near: Vector3) -> void:
	if Bits3D.lite:
		return
	var a0 := atan2(near.x, -near.z)
	for i in randi_range(3, 6):
		var a := a0 + randf_range(-1.3, 1.3)
		var d := _burst(into, Castle3D._at(a, Castle3D.R - randf_range(0.5, 0.9), randf_range(6.4, 7.2)), "crumb", randi_range(4, 10), 1.5, [Color("#dcc094"), Color("#b8996c"), Color("#8f7350")])
		d.direction = Vector3.DOWN
		d.spread = 20.0
		d.initial_velocity_min = 0.0
		d.initial_velocity_max = 0.9
		d.gravity = Vector3(0, -8.5, 0)
		d.explosiveness = randf_range(0.3, 0.7)
		d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		d.emission_box_extents = Vector3(randf_range(0.5, 1.6), 0.1, randf_range(0.5, 1.6))
		d.scale_amount_min = 0.35
		d.scale_amount_max = randf_range(0.8, 1.3)

# ---------------------------------------------------------------- the name
## His name in cut letters (real depth) rises out of the floor beside his way in.
static func name_up(into: Node3D, text: String, at: Vector3, yaw: float, col: Color) -> void:
	var tm := TextMesh.new()
	tm.text = text.to_upper()
	tm.font = load("res://assets/fonts/cinzel_bold.tres")
	tm.font_size = 64
	tm.pixel_size = 0.0115
	tm.depth = 0.16
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lerp(Color("#f3d28a"), 0.55)
	mat.roughness = 0.5
	mat.metallic = 0.3
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.35
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = mat
	mi.position = at + Vector3(0, -0.6, 0)
	mi.rotation.y = yaw
	mi.scale = Vector3(1, 0.05, 1)
	into.add_child(mi)
	_live.append(mi)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "position:y", at.y, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale:y", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# a line of the commander's colour under it
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(1.2, text.length() * 0.42), 0.05, 0.2)
	bar.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col
	bar.material_override = bmat
	bar.position = Vector3(0, -0.42, 0)
	mi.add_child(bar)

# ---------------------------------------------------------------- birds
## A small bird of three solid pieces: it beats its wings and flies up and away.
class Bird extends Node3D:
	var vel := Vector3.ZERO
	var t := 0.0
	var rate := 14.0
	var wl: Node3D
	var wr: Node3D
	func _process(dt: float) -> void:
		t += dt
		position += vel * dt
		vel.y = move_toward(vel.y, 1.2, dt * 2.0)
		var flap := sin(t * rate) * 0.9
		wl.rotation.z = flap
		wr.rotation.z = -flap
		if t > 6.0:
			queue_free()

static func birds(into: Node3D, a: float) -> void:
	if Bits3D.lite:
		return
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#3a2c33")
	for i in randi_range(5, 8):
		var b := Bird.new()
		var body := MeshInstance3D.new()
		var bm := PrismMesh.new()
		bm.size = Vector3(0.1, 0.3, 0.08)
		body.mesh = bm
		body.rotation.x = -PI / 2
		body.material_override = dark
		b.add_child(body)
		for s: float in [-1.0, 1.0]:
			var pivot := Node3D.new()
			var w := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.3, 0.015, 0.14)
			w.mesh = wm
			w.position.x = s * 0.15
			w.material_override = dark
			pivot.add_child(w)
			b.add_child(pivot)
			if s < 0.0:
				b.wl = pivot
			else:
				b.wr = pivot
		b.position = Castle3D._at(a, Castle3D.R + 0.6, 9.9) + Vector3(cos(a), 0, sin(a)) * randf_range(-4.0, 4.0)
		var out := Vector3(sin(a), 0, -cos(a)).rotated(Vector3.UP, randf_range(-1.1, 1.1))
		b.vel = out * randf_range(2.5, 5.0) + Vector3(0, randf_range(2.0, 4.0), 0)
		b.rotation.y = atan2(b.vel.x, b.vel.z)
		b.rate = randf_range(11.0, 17.0)
		b.t = randf() * 0.4
		b.scale = Vector3.ONE * randf_range(1.2, 1.9)
		into.add_child(b)

## The walk-in is over: the shafts fade with their gates, the names sink back.
static func clear() -> void:
	for n in _live:
		if not is_instance_valid(n):
			continue
		var node := n as Node3D
		var tw := node.create_tween()
		tw.tween_property(node, "scale:y", 0.02, 0.45)
		tw.tween_callback(node.queue_free)
	_live.clear()
