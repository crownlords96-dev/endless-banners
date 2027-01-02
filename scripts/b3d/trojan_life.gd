class_name TrojanLife
extends Node3D
## The living things of the Trojan Horse map (Yahya, Jan 2 2027): flags in the sea wind, gulls, doves that
## fly up when someone comes near, butterflies, grazing sheep that run from a fight, fish that
## leap, a sail on the horizon, fires at the gates and leaves in the air. Nothing here touches the rules.

const DOVES := 30
const SHEEP := [Vector2(62, -45), Vector2(-62, -45), Vector2(66, 50), Vector2(-66, 50)]

var cam: Camera3D
var rng := RandomNumberGenerator.new()
var t := 0.0
var gulls: MultiMesh
var flock := []               # [centre, radius, height, speed, phase]
var doves: MultiMesh
var birds := []               # {at, from, to, k, long, yaw, peck}
var spots: Array[Vector2] = []
var sheep := []
var fish: Node3D
var fish_t := 3.0
var fish_k := 2.0
var fish_a := Vector3.ZERO
var fish_b := Vector3.ZERO
var splash: MeshInstance3D
var sail: Node3D
var cloth: MultiMesh             # the flags of both castles
var leaves: CPUParticles3D

func setup(world: Node3D, c: Camera3D) -> void:
	cam = c
	rng.seed = 1184
	world.add_child(self)
	cloth = flags(self, TrojanLayout.FLAGS, 2.5).multimesh
	_gulls()
	_doves()
	_butterflies()
	_sheep()
	_fish()
	_fires()
	_leaves()
	sail = TrojanMap.piece("ship")
	add_child(sail)

# ---------------------------------------------------------------- cloth

## Flags from a list of pole tops (x, y, z, team): cloth that runs in the wind, never two in step.
static func flags(into: Node3D, tops: Array, long: float) -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 12
	for i in N:
		for j in 3:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var u := (i + c.x) / N
				var v := (j + c.y) / 3.0
				var notch := 0.14 * (1.0 - absf(v * 2.0 - 1.0)) if i == N - 1 and c.x > 0.5 else 0.0
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(u - notch, (0.5 - v) * 0.5 * (1.0 - 0.25 * u) - 0.25, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = tops.size()
	for i in tops.size():
		var q: Vector4 = tops[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, -0.45 + sin(i * 2.7) * 0.25, 0)) * Basis.from_scale(Vector3.ONE * long), Vector3(q.x, q.y, q.z)))
		mm.set_instance_custom_data(i, Color(q.w, fposmod(i * 0.377, 1.0), 0, 0))
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec4 d;
varying float fold;
void vertex() {
	d = INSTANCE_CUSTOM;
	float u = UV.x; float p = d.y * 6.28; float w = 7.0 + d.y * 2.0;
	float gust = 0.75 + 0.35 * sin(TIME * 0.7 + p) + 0.15 * sin(TIME * 1.9 + p * 3.0);
	float a = u * 7.5 - TIME * w + p;
	float calm = 1.0 - 0.86 * d.z;          // d.z: it lies on the ground
	VERTEX.z += (sin(a * mix(1.0, 0.45, d.z)) * 0.10 + sin(a * 0.53 + UV.y * 1.7) * 0.07) * u * gust * calm + 0.016 * d.z;
	VERTEX.y += (sin(a * 0.8 + 1.0) * 0.03 - (1.0 - gust) * 0.22 * u) * u * calm;
	VERTEX.x *= 0.93 + 0.05 * gust;
	fold = cos(a) * u * gust;
}
void fragment() {
	vec3 c = d.x < 0.5 ? vec3(0.13, 0.33, 0.78) : vec3(0.74, 0.13, 0.09);
	float rim = step(0.12, UV.y) * step(UV.y, 0.88);
	// a horse's head would be lost at this size: a sun disc and a gold hem read from afar
	float sun = smoothstep(0.17, 0.14, length((UV - vec2(0.42, 0.5)) * vec2(1.0, 0.55)));
	c = mix(vec3(0.93, 0.70, 0.27), c, rim); c = mix(c, vec3(0.97, 0.82, 0.45), sun);
	ALBEDO = pow(c * (0.86 + 0.24 * fold), vec3(1.7));
	ROUGHNESS = 1.0;
}"
	var m := ShaderMaterial.new()
	m.shader = s
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.extra_cull_margin = 3.0
	into.add_child(mi)
	return mi

## Which cloth flies from the pole that stands here.
static func flag_at(at: Vector3) -> int:
	for i in TrojanLayout.FLAGS.size():
		var q: Vector4 = TrojanLayout.FLAGS[i]
		if Vector2(q.x - at.x, q.z - at.z).length() < 0.3:
			return i
	return -1

# ---------------------------------------------------------------- wings

## A bird of few faces. UV.x is how far out on the wing a corner lies (signed), UV.y 1 on the wing.
func _bird(body: Color, wing: Color, tip: Color, span: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[-0.34, 0.02, 0.01], [-0.16, 0.07, 0.06], [0.06, 0.1, 0.09], [0.22, 0.06, 0.07], [0.32, 0.055, 0.06], [0.4, 0.015, 0.015], [0.47, 0.004, 0.004]]
	var lift := [0.02, 0.0, 0.0, 0.05, 0.09, 0.07, 0.05]
	for i in rings.size() - 1:
		for j in 6:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var r: Array = rings[i + c.x]
				var a := TAU * (j + c.y) / 6.0
				st.set_color(Color("#e8912c") if i >= 5 else body * (0.8 + 0.2 * sin(a)))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(Vector3(cos(a) * r[1], sin(a) * r[2] + lift[i + c.x], r[0]))
	for m in [-1.0, 1.0]:
		var w := [[0.05, 0.16, -0.1], [0.5, 0.17, -0.08], [1.0, -0.06, -0.12]]
		for i in 2:
			for c: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 1), Vector2i(1, 2), Vector2i(0, 2)]:
				var r: Array = w[i + c.x]
				st.set_color(wing if i + c.x < 2 else tip)
				st.set_uv(Vector2(m * float(r[0]), 1))
				st.add_vertex(Vector3(m * float(r[0]) * span, 0.05, r[c.y]))
	for c in [Vector3(0, 0.02, -0.28), Vector3(-0.1, 0.02, -0.52), Vector3(0.1, 0.02, -0.52)]:
		st.set_color(tip)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(c)
	return st.commit()

func _wings(mesh: ArrayMesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true          # without it the birds come out black on phones
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_color(i, Color.WHITE * randf_range(0.82, 1.0))
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	// custom: phase, beats a second / 10, how folded, how wide the beat
	float out_ = abs(UV.x);
	if (UV.y > 0.5) {
		float a = TIME * INSTANCE_CUSTOM.y * 62.8 + INSTANCE_CUSTOM.x * 6.28;
		float f = sin(a) * INSTANCE_CUSTOM.w;
		float tip = sin(a - 0.9) * INSTANCE_CUSTOM.w;
		VERTEX.y += (f * out_ * 0.55 + tip * out_ * out_ * 0.3) * (1.0 - INSTANCE_CUSTOM.z) + out_ * 0.06;
		VERTEX.x *= mix(1.0, 0.18, INSTANCE_CUSTOM.z);
		VERTEX.z -= out_ * 0.3 * INSTANCE_CUSTOM.z;
	}
}
void fragment() { ALBEDO = COLOR.rgb; }"
	var m := ShaderMaterial.new()
	m.shader = s
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-160, -2, -170), Vector3(320, 60, 260))
	add_child(mi)
	return mm

func _gulls() -> void:
	gulls = _wings(_bird(Color(0.9, 0.86, 0.78), Color(0.82, 0.8, 0.76), Color(0.13, 0.12, 0.13), 0.95), 26)
	for i in 26:
		var g := i / 7
		var c: Vector3 = [Vector3(-24, 15, -58), Vector3(38, 19, -66), Vector3(-66, 24, -20), Vector3(60, 22, 34)][g]
		flock.append([c + Vector3(rng.randf_range(-5, 5), rng.randf_range(-3, 4), rng.randf_range(-4, 4)), rng.randf_range(9, 21), rng.randf_range(0.12, 0.24) * (1 if g % 2 == 0 else -1), rng.randf() * TAU, rng.randf_range(1.5, 2.3)])
		gulls.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(0.14, 0.24), 0, rng.randf_range(0.5, 1.0)))

func _free(p: Vector2, r: float) -> bool:
	if absf(p.x) > 84 or absf(p.y) > 54 or TrojanMap.in_river(p) or TrojanMap.height(p) > 0.0:
		return false
	for c: Vector2 in TrojanMap.TOWERS:
		if p.distance_to(c) < 7.0:
			return false
	return not TrojanMap.blocks.any(func(b: Array) -> bool: return p.distance_to(b[0]) < float(b[1]) + r)

func _doves() -> void:
	# groups of five or six wherever there is room, on the roads too
	while spots.size() < 16:
		var p := Vector2(rng.randf_range(-78, 78), rng.randf_range(-46, 48))
		if _free(p, 2.4) and not spots.any(func(o: Vector2) -> bool: return o.distance_to(p) < 14.0):
			spots.append(p)
	doves = _wings(_bird(Color(0.72, 0.72, 0.78), Color(0.84, 0.84, 0.88), Color(0.34, 0.34, 0.42), 0.55), DOVES)
	for i in DOVES:
		var at := _near(spots[i / 6])
		birds.append({"g": i / 6, "at": at, "from": at, "to": at, "k": 1.0, "long": 5.0, "yaw": rng.randf() * TAU, "peck": rng.randf() * 4.0, "up": 8.0, "wait": 0.0})

func _near(s: Vector2) -> Vector3:
	var a := rng.randf() * TAU
	var p := s + Vector2(cos(a), sin(a)) * rng.randf_range(0.3, 2.3)
	return Vector3(p.x, 0.0, p.y)

func _butterflies() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in [-1.0, 1.0]:
		for v in [[Vector3(0, 0, 0.02), 0.0], [Vector3(m * 0.16, 0, 0.14), 1.0], [Vector3(m * 0.15, 0, 0.0), 0.7], [Vector3(0, 0, 0.0), 0.0], [Vector3(m * 0.15, 0, 0.0), 0.5], [Vector3(m * 0.09, 0, -0.14), 1.0]]:
			st.set_uv(Vector2(absf((v[0] as Vector3).x) / 0.16, v[1]))
			st.add_vertex(v[0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = 46
	for i in 46:
		var p := Vector2.ZERO
		for k in 40:
			p = Vector2(rng.randf_range(-84, 84), rng.randf_range(-48, 52))
			if sin(p.x * 0.21) * sin(p.y * 0.27 + 1.0) > 0.35 and not TrojanMap.in_river(p):
				break
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.9, 1.7)), Vector3(p.x, rng.randf_range(0.6, 1.5), p.y)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 c;
void vertex() {
	// it strays round its flowers on a path of its own and beats unevenly
	float p = INSTANCE_CUSTOM.x * 40.0; float t = TIME * (0.5 + INSTANCE_CUSTOM.y * 0.4) + p;
	VERTEX.y += UV.x * 0.15 * sin(TIME * 17.0 + p * 7.0) * (0.55 + 0.45 * sin(t * 2.3));
	vec3 go = vec3(sin(t) * 1.5 + sin(t * 2.7) * 0.5, sin(t * 1.9) * 0.3 + sin(t * 5.3) * 0.1, cos(t * 0.8) * 1.4 + sin(t * 3.1) * 0.4);
	float a = atan(cos(t) * 1.5 + cos(t * 2.7) * 1.35, -sin(t * 0.8) * 1.12 + cos(t * 3.1) * 1.24);
	VERTEX.xz = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * VERTEX.xz;
	VERTEX += go;
	c = INSTANCE_CUSTOM.z < 0.4 ? vec3(1.0, 0.93, 0.78) : (INSTANCE_CUSTOM.z < 0.7 ? vec3(0.98, 0.55, 0.08) : vec3(0.25, 0.5, 0.95));
}
void fragment() { ALBEDO = pow(mix(c, c * 0.18, smoothstep(0.72, 0.9, max(UV.x, UV.y * 0.9))), vec3(2.0)); }"
	var m := ShaderMaterial.new()
	m.shader = s
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.extra_cull_margin = 4.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------------------------------------------------------- sheep

func _sheep() -> void:
	for h in SHEEP.size():
		var n := rng.randi_range(3, 4)
		var tries := 0
		while n > 0 and tries < 200:
			tries += 1
			var p: Vector2 = SHEEP[h] + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 4))
			if not _free(p, 1.0) or TrojanMap.near_road(p) < 5.0 or sheep.any(func(o: Dictionary) -> bool: return p.distance_to(o["at"]) < 1.5):
				continue
			n -= 1
			var b := TrojanMap.piece("sheep")
			var head := TrojanMap.piece("sheep_head")
			head.position = Vector3(0, 0.84, 0.48)
			b.add_child(head)
			TrojanMap.far_off(b, 75.0)
			b.scale = Vector3.ONE * rng.randf_range(1.0, 1.3)
			add_child(b)
			sheep.append({"n": b, "head": head, "at": p, "home": SHEEP[h], "yaw": rng.randf() * TAU, "go": 0.0, "fear": 0.0, "t": rng.randf_range(0, 5), "graze": 1.0, "hop": rng.randf() * TAU})

func _flock(dt: float, who: Array) -> void:
	for s: Dictionary in sheep:
		var p: Vector2 = s["at"]
		var flee := Vector2.ZERO
		for w: Vector2 in who:
			if w.distance_to(p) < 7.5:
				flee += (p - w).normalized()
		if flee != Vector2.ZERO:
			s["fear"] = 1.6
			s["yaw"] = lerp_angle(s["yaw"], atan2(flee.x, flee.y), minf(1.0, dt * 7.0))
		s["fear"] = maxf(0.0, float(s["fear"]) - dt)
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:          # graze a while, then a few steps
			s["t"] = rng.randf_range(2.0, 7.0)
			s["walk"] = rng.randf() < 0.45
			s["turn"] = rng.randf_range(-0.9, 0.9)
			if p.distance_to(s["home"]) > 8.0:
				var v: Vector2 = (s["home"] as Vector2) - p
				s["walk"] = true
				s["turn"] = wrapf(atan2(v.x, v.y) - float(s["yaw"]), -PI, PI) / 2.0
		var want := 4.6 if float(s["fear"]) > 0.0 else (0.55 if s.get("walk", false) else 0.0)
		s["go"] = move_toward(float(s["go"]), want, dt * 7.0)
		if want > 0.0 and want < 1.0:
			s["yaw"] = float(s["yaw"]) + float(s["turn"]) * dt * 0.6
		var y: float = s["yaw"]
		var to := p + Vector2(sin(y), cos(y)) * float(s["go"]) * dt
		if _free(to, 0.9) and (TrojanMap.near_road(to) > 4.8 or TrojanMap.near_road(to) > TrojanMap.near_road(p)):
			s["at"] = to
		else:
			s["yaw"] = y + dt * 4.0
		var go: float = s["go"]
		s["hop"] = float(s["hop"]) + dt * (5.0 + go * 2.2)
		s["graze"] = move_toward(float(s["graze"]), 1.0 if go < 0.1 else 0.0, dt * 2.2)
		var n: Node3D = s["n"]
		var hop := sin(float(s["hop"]))
		n.position = Vector3(to.x if s["at"] == to else p.x, absf(hop) * 0.05 * minf(go, 4.0), to.y if s["at"] == to else p.y)
		n.rotation = Vector3(hop * 0.035 * minf(go, 4.0), s["yaw"], 0)
		(s["head"] as Node3D).rotation = Vector3(float(s["graze"]) * (1.15 + 0.1 * sin(t * 5.0 + float(s["hop"]))) - 0.1, 0.25 * sin(t * 0.7 + p.x) * (1.0 - float(s["graze"])), 0)

# ---------------------------------------------------------------- water, fire, air

func _fish() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := [[0.34, 0.01, 0.01], [0.2, 0.05, 0.085], [0.0, 0.06, 0.11], [-0.2, 0.03, 0.05], [-0.28, 0.012, 0.03], [-0.42, 0.01, 0.13]]
	for i in r.size() - 1:
		for j in 6:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var q: Array = r[i + c.x]
				var a := TAU * (j + c.y) / 6.0
				st.set_color(Color(0.16, 0.3, 0.4).lerp(Color(0.95, 0.9, 0.8), 0.5 - 0.5 * sin(a)))
				st.add_vertex(Vector3(cos(a) * q[1], sin(a) * q[2], q[0]))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.scale = Vector3.ONE * 1.5
	fish = Node3D.new()
	fish.add_child(mi)
	fish.visible = false
	add_child(fish)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.82
	ring.outer_radius = 1.0
	ring.rings = 20
	ring.ring_segments = 4
	splash = MeshInstance3D.new()
	splash.mesh = ring
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.95, 0.98, 0.95, 0.0)
	splash.material_override = sm
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(splash)

func _splash(at: Vector3) -> void:
	splash.position = at
	splash.scale = Vector3(0.15, 0.3, 0.15)
	var m: StandardMaterial3D = splash.material_override
	m.albedo_color.a = 0.75
	var tw := splash.create_tween().set_parallel()
	tw.tween_property(splash, "scale", Vector3(0.95, 0.2, 0.95), 0.75).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.75)

func _leap(dt: float) -> void:
	fish_t -= dt
	if fish_t <= 0.0:
		fish_t = rng.randf_range(2.5, 7.0)
		var l: Array = TrojanLayout.RIVER
		var best := -1
		for k in 12:             # somewhere the player may see it
			var i := rng.randi_range(2, l.size() - 2)
			var m := -1.0 if rng.randf() < 0.5 else 1.0
			var p := Vector2(l[i].x * m, l[i].y)
			if absf(p.y) < 54 and not TrojanMap.on_bridge(p) and Vector2(cam.global_position.x, cam.global_position.z).distance_to(p) < 42.0:
				var d: Vector2 = (l[i + 1] - l[i]).normalized() * rng.randf_range(0.7, 1.2)
				fish_a = Vector3(p.x, -0.14, p.y)
				fish_b = fish_a + Vector3(d.x * m, 0, d.y)
				best = i
				break
		if best < 0:
			return
		fish_k = 0.0
		fish.visible = true
		_splash(fish_a)
	if fish_k < 1.0:
		fish_k += dt / 0.72
		var p := fish_a.lerp(fish_b, fish_k)
		p.y += sin(fish_k * PI) * 0.95
		var v := (fish_b - fish_a) + Vector3(0, cos(fish_k * PI) * 3.0, 0)
		fish.look_at_from_position(p, p - v, Vector3.UP)
		if fish_k >= 1.0:
			fish.visible = false
			_splash(fish_b)

func _fires() -> void:
	var fire := TrojanDusk.many(self, TrojanDusk.flame(), TrojanDusk.FLAME, 4)      # the gates' own bowls, larger, always burning
	var n := 0
	for m in [-1.0, 1.0]:
		for z in [-5.9, 5.9]:
			var b := TrojanMap.piece("brazier")
			b.position = Vector3(m * 82.6, 0, z)
			add_child(b)
			TrojanMap.far_off(b, 90.0)
			TrojanMap.blocks.append([Vector2(m * 82.6, z), 0.5])
			b.scale = Vector3.ONE * 1.3
			fire.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * 1.35), b.position + Vector3(0, 1.56, 0)))
			fire.set_instance_custom_data(n, Color(n * 0.27, 1, 0, 0))
			n += 1
			_sparks(b.position + Vector3(0, 2.3, 0))
			var glow := OmniLight3D.new()           # its light leaps on the tower behind it and on the ground
			glow.light_color = Color("#ff8a34")
			glow.omni_range = 8.5
			glow.omni_attenuation = 1.3
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 48.0
			glow.distance_fade_length = 12.0
			add_child(glow)
			glow.position = b.position + Vector3(-m * 0.1, 2.35, 0)
			glows.append(glow)

## The fire never stands still: three slow and quick waves that never meet, its light moving with them.
func _flicker() -> void:
	for i in glows.size():
		var s := i * 2.7
		var f := 0.5 * sin(t * 7.1 + s) + 0.3 * sin(t * 13.7 + s * 2.0) + 0.2 * sin(t * 23.3 + s * 3.0)
		glows[i].light_energy = GLOW * (1.0 + 0.30 * f)
		glows[i].position.y = 2.35 + 0.10 * f
		glows[i].position.z = (-5.9 if i % 2 == 0 else 5.9) + 0.09 * sin(t * 9.0 + s)
const GLOW := 5.0
var glows: Array[OmniLight3D] = []

func _sparks(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.025, 0.09, 0.025)
	p.mesh = bit
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.66, 0.2)
	p.material_override = m
	p.amount = 7
	p.lifetime = 1.5
	p.direction = Vector3.UP
	p.spread = 16
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0.3, 0.35, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.scale_amount_min = 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 40.0
	p.position = at
	add_child(p)

func _leaves() -> void:
	leaves = CPUParticles3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-0.09, 0, 0), Vector3(0, 0.012, 0.03), Vector3(0.09, 0, 0), Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), Vector3(0, 0.012, -0.03)]:
		st.add_vertex(v)
	leaves.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.material_override = m
	leaves.amount = 46
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	leaves.local_coords = false
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(20, 4, 20)
	leaves.direction = Vector3(1, -0.15, 0.35)
	leaves.spread = 25
	leaves.initial_velocity_min = 0.7
	leaves.initial_velocity_max = 2.0
	leaves.gravity = Vector3(0.05, -0.16, 0)
	leaves.particle_flag_rotate_y = true
	leaves.angle_max = 360
	leaves.angular_velocity_min = -160
	leaves.angular_velocity_max = 160
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(0.42, 0.46, 0.2))
	g.set_color(1, Color(0.85, 0.62, 0.24))
	leaves.color_initial_ramp = g
	leaves.visibility_aabb = AABB(Vector3(-50, -20, -50), Vector3(100, 40, 100))
	add_child(leaves)

# ---------------------------------------------------------------- every frame

func tick(dt: float, who: Array) -> void:
	t += dt
	_flicker()
	for i in flock.size():
		var f: Array = flock[i]
		var a := t * float(f[2]) + float(f[3])
		var r: float = f[1]
		var p: Vector3 = f[0] + Vector3(cos(a) * r, sin(a * 2.1 + i) * 1.6, sin(a) * r * 0.8)
		var w := signf(float(f[2]))
		var b := Basis.looking_at(-Vector3(-sin(a) * w, 0.04 * cos(a * 2.1 + i), cos(a) * 0.8 * w), Vector3.UP) * Basis(Vector3.BACK, 0.42 * w)
		gulls.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * float(f[4])), p))
	_dove_tick(dt, who)
	_flock(dt, who)
	_leap(dt)
	sail.position = Vector3(fposmod(t * 0.9 + 60.0, 260.0) - 130.0, -0.3 + sin(t * 0.8) * 0.18, -104)
	sail.rotation = Vector3(sin(t * 0.7) * 0.035, 0, sin(t * 0.55) * 0.03)
	leaves.global_position = cam.global_position + Vector3(-5, 2, 0)

func _dove_tick(dt: float, who: Array) -> void:
	for i in birds.size():
		var b: Dictionary = birds[i]
		var p: Vector3 = b["at"]
		if float(b["k"]) >= 1.0:
			# on the ground: peck, hop, look round; away when a step comes near
			b["peck"] = float(b["peck"]) - dt
			b["wait"] = float(b["wait"]) - dt
			if float(b["peck"]) < -0.9:
				b["peck"] = rng.randf_range(0.5, 4.0)
				b["yaw"] = float(b["yaw"]) + rng.randf_range(-1.1, 1.1)
			for w: Vector2 in who:
				if w.distance_to(Vector2(p.x, p.z)) < 6.5:
					_scare(int(b["g"]))
					break
			var nod := sin(clampf(-float(b["peck"]), 0, 0.9) / 0.9 * PI * 3.0)
			doves.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(absf(nod) * 0.6, b["yaw"], 0)), p + Vector3(0, 0.11, 0)))
			doves.set_instance_custom_data(i, Color(i * 0.13, 0.5, 1.0, 0.0))
			continue
		b["wait"] = float(b["wait"]) - dt
		if float(b["wait"]) > 0.0:
			continue
		b["k"] = minf(1.0, float(b["k"]) + dt / float(b["long"]))
		var k: float = b["k"]
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		var side := Vector3(from.z - to.z, 0, to.x - from.x).normalized() * sin(k * PI) * float(b["bend"])
		# steeply up, then a long glide down
		var q := from.lerp(to, smoothstep(0.0, 1.0, k)) + side + Vector3(0, sin(pow(k, 0.62) * PI) * float(b["up"]), 0)
		var v := q - p
		b["at"] = q
		if v.length() > 0.001:
			b["yaw"] = atan2(v.x, v.z)
			doves.set_instance_transform(i, Transform3D(Basis.looking_at(-v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * 1.1), q + Vector3(0, 0.11, 0)))
		doves.set_instance_custom_data(i, Color(i * 0.13, 0.62, smoothstep(0.97, 1.0, k), 1.0 if k < 0.55 else 0.55))
		if k >= 1.0:
			b["at"] = to

## The whole group goes up, a beat after one another, and comes down somewhere quiet.
func _scare(g: int) -> void:
	var here := Vector2.ZERO
	for b in birds:
		if b["g"] == g:
			here = Vector2(b["at"].x, b["at"].z)
	var open := spots.filter(func(s: Vector2) -> bool: return s.distance_to(here) > 15.0 and s.distance_to(here) < 70.0)
	if open.is_empty():
		return
	var to: Vector2 = open[rng.randi() % open.size()]
	for b in birds:
		if b["g"] != g or float(b["k"]) < 1.0:
			continue
		b["from"] = b["at"]
		b["to"] = _near(to)
		b["k"] = 0.0
		b["wait"] = rng.randf() * 0.35
		b["long"] = here.distance_to(to) / rng.randf_range(6.0, 8.0) + 1.2
		b["up"] = rng.randf_range(6.0, 11.0)
		b["bend"] = rng.randf_range(-9.0, 9.0)
