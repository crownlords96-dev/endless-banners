class_name Blaze3D
extends Node3D
## Living fire, shared by the ultimates that burn (Tariq's ship, Kusunoki's straw, Selim's
## crater): tongues eaten out by noise, embers, smoke, the haze of heat, a light and the sound.
## `heat` 0..1 is how much of it burns now; `lit` builds one from a list of places.

## Living fire: a body whose surface is eaten by noise that runs upward, so tongues grow,
## split and tear off at the top. White-yellow at the root, orange, red, then nothing.
const FLAME := "shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float k = 0.0;
varying float y;
varying float seed;
varying vec3 q;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	seed = INSTANCE_CUSTOM.x * 37.0;
	y = UV.y;
	float t = TIME;
	// the whole tongue sways and stretches, more the higher
	float gust = sin(t * 2.1 + seed) * 0.6 + sin(t * 5.3 + seed * 2.0) * 0.4;
	VERTEX.x += (gust * 0.34 + (n3(vec3(seed, y * 2.4 - t * 2.6, 1.0)) - 0.5) * 0.9) * y * y;
	VERTEX.z += (n3(vec3(seed + 9.0, y * 2.4 - t * 2.4, 4.0)) - 0.5) * 0.9 * y;
	VERTEX.xz *= 0.82 + 0.45 * n3(vec3(VERTEX.xz * 2.0 + seed, y * 3.0 - t * 3.4));
	VERTEX.y *= 0.8 + 0.4 * n3(vec3(seed, t * 2.7, 2.0));
	q = vec3(VERTEX.x * 3.4, VERTEX.y * 2.5, VERTEX.z * 3.4) + seed;
	VERTEX *= k;
}
void fragment() {
	float t = TIME;
	float a = n3(vec3(q.x, q.y - t * 3.0, q.z)) * 0.62 + n3(vec3(q.x * 2.3, q.y * 2.0 - t * 5.2, q.z * 2.3) + 7.0) * 0.38;
	float hot = a * 1.45 + 0.27 - y * 1.05;      // what is left of the fire here
	hot -= 1.6 * smoothstep(4.6, 2.4, length(VERTEX));      // never a wall of fire before the eyes
	if (hot < 0.3) discard;
	vec3 c = mix(vec3(0.72, 0.07, 0.0), vec3(1.0, 0.27, 0.01), smoothstep(0.32, 0.4, hot));
	c = mix(c, vec3(1.0, 0.52, 0.03), smoothstep(0.5, 0.56, hot));
	c = mix(c, vec3(1.0, 0.76, 0.16), smoothstep(0.7, 0.77, hot));
	c = mix(c, vec3(1.0, 0.93, 0.58), smoothstep(0.94, 1.02, hot));
	ALBEDO = c * (1.0 + 0.35 * smoothstep(0.6, 1.0, hot));
}"

## Embers: small bits that climb, whirl and go out.
const EMBER := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float k = 0.0;
varying float age;
void vertex() {
	float s = INSTANCE_CUSTOM.x * 61.0;
	age = fract(TIME * (0.3 + 0.35 * fract(s * 1.7)) + INSTANCE_CUSTOM.x);
	VERTEX *= (1.0 - age) * k;
	VERTEX += vec3(sin(s + age * 7.0) * (0.3 + age * 1.3), age * (4.0 + 3.5 * fract(s * 3.1)), cos(s * 1.3 + age * 6.0) * (0.3 + age * 1.3));
}
void fragment() { ALBEDO = mix(vec3(1.0, 0.8, 0.3), vec3(1.0, 0.25, 0.02), age) * 1.5; }"

## The heat round it: a soft ball of light, brightest in the middle.
const HAZE := "shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_add;
uniform float k = 0.0;
void fragment() {
	float d = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.36, 0.06);
	ALPHA = pow(d, 3.0) * 0.3 * k * (0.86 + 0.14 * sin(TIME * 13.0) * sin(TIME * 7.7));
}"

## Her wood and sail as they burn: black patches spread from many spots, their rims glow.
const CHAR := "shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
uniform float k = 0.0;
uniform float see = 1.0;
varying vec3 q;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { q = VERTEX; }
void fragment() {
	float a = n3(q * 4.0 + 3.0) * 0.65 + n3(q * 11.0) * 0.35;
	float b = k * 0.95 - a;
	float rim = smoothstep(-0.02, 0.01, b) * smoothstep(0.07, 0.015, b);
	float pulse = 0.7 + 0.3 * sin(TIME * 6.0 + a * 40.0);
	ALBEDO = mix(vec3(0.035, 0.025, 0.02), vec3(1.0, 0.36, 0.04) * 1.3 * pulse, rim);
	ALPHA = max(rim, smoothstep(0.0, 0.05, b) * 0.86) * see;
}"

const SMOKE := "shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
uniform float k = 0.0;
varying float age;
void vertex() {
	age = fract(TIME * 0.32 + INSTANCE_CUSTOM.x);
	VERTEX *= 0.45 + age * 1.5;
	VERTEX += vec3(sin(INSTANCE_CUSTOM.x * 40.0 + age * 3.0) * 0.8 * age, age * 6.0, cos(INSTANCE_CUSTOM.x * 31.0) * 0.8 * age);
}
void fragment() {
	float rim = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.34, 0.13, 0.05), vec3(0.13, 0.12, 0.13), smoothstep(0.0, 0.3, age));
	ALPHA = pow(rim, 1.5) * 0.62 * k * smoothstep(0.0, 0.15, age) * (1.0 - age);
}"

static var _shaders := {}

var heat := 0.0
var glow := 2.6              # its light
var fire_m: ShaderMaterial
var ember_m: ShaderMaterial
var haze_m: ShaderMaterial
var smoke_m: ShaderMaterial
var fires: MultiMeshInstance3D
var light: OmniLight3D
var snd: AudioStreamPlayer
var _t := 0.0

## `spots`: [place, width, height] of each tongue; `size`: how far it reaches round its middle.
static func lit(into: Node3D, at: Vector3, spots: Array, size: Vector3, smoky := 8, bits := 30, thin := true) -> Blaze3D:
	var s := Blaze3D.new()
	into.add_child(s)
	s.global_position = at
	if thin and Bits3D.lite and spots.size() > 8:     # weak phones: every second tongue
		var few: Array = []
		for i in range(0, spots.size(), 2):
			few.append(spots[i])
		spots = few
	var box := AABB(Vector3(-size.x - 2, -1, -size.z - 2), Vector3(size.x * 2 + 4, size.y + 9, size.z * 2 + 4))
	s.fire_m = mat("flame", FLAME)
	s.fires = many(s, tongue(), s.fire_m, spots.size())
	for i in spots.size():
		var w := float(spots[i][1])
		s.fires.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, float(spots[i][2]), w)), spots[i][0]))
		s.fires.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	s.smoke_m = mat("smoke", SMOKE)
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 14
	ball.rings = 8
	s.ember_m = mat("ember", EMBER)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.07, 0.11, 0.07)
	for one: Array in [[ball, s.smoke_m, smoky, 0.7], [bit, s.ember_m, bits, 0.2]]:
		var n: int = maxi(1, int(one[2]) / (2 if Bits3D.lite else 1))
		var mi := many(s, one[0], one[1], n)
		mi.custom_aabb = box
		for i in n:
			var a := randf() * TAU
			var r := sqrt(randf()) * 0.8
			mi.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(sin(a) * r * size.x, size.y * float(one[3]), cos(a) * r * size.z)))
			mi.multimesh.set_instance_custom_data(i, Color(float(i) / n, 0, 0, 0))
	s.fires.custom_aabb = box
	s.haze_m = mat("haze", HAZE)
	var haze := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 1.0
	gm.height = 2.0
	haze.mesh = gm
	haze.material_override = s.haze_m
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.scale = size * 1.25
	haze.position.y = size.y * 0.5
	s.add_child(haze)
	s.light = OmniLight3D.new()
	s.light.light_color = Color(1.0, 0.55, 0.2)
	s.light.omni_range = 5.0 + size.x * 1.6
	s.light.light_specular = 0.0
	s.light.position.y = size.y * 0.8 + 0.6
	s.add_child(s.light)
	s.warm(0.0)
	return s

func warm(k: float) -> void:
	heat = k
	visible = k > 0.02
	for one: ShaderMaterial in [ember_m, haze_m, smoke_m]:
		one.set_shader_parameter("k", minf(k, 1.0))
	fire_m.set_shader_parameter("k", k)
	light.light_energy = minf(k, 1.3) * (glow + 0.5 * sin(_t * 17.0) + 0.3 * sin(_t * 29.0))
	if snd != null:
		snd.volume_db = lerpf(-40.0, -5.0, sqrt(clampf(k, 0.0, 1.0)))

func _process(dt: float) -> void:
	_t += dt

## The fire is heard as long as it burns.
static func hum(into: Node) -> AudioStreamPlayer:
	if not Data.sound_on or not Sfx.bank.has("fire_burn"):
		return null
	var st := (Sfx.bank["fire_burn"][0] as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	st.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = -40.0
	into.add_child(p)
	p.play()
	return p

static func mat(name: String, code: String) -> ShaderMaterial:
	if not _shaders.has(name):
		var sh := Shader.new()
		sh.code = code
		_shaders[name] = sh
	var sm := ShaderMaterial.new()
	sm.shader = _shaders[name]
	return sm

static func many(into: Node3D, mesh: Mesh, stuff: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = stuff
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	return mi

## The body a tongue of fire is cut out of: 1 high, 1 wide, rounded below. UV.y runs up it.
static var _tongue: ArrayMesh
static func tongue() -> ArrayMesh:
	if _tongue == null:
		_tongue = lathe([[0.0, -0.12], [0.24, -0.08], [0.4, 0.0], [0.5, 0.1], [0.5, 0.22], [0.45, 0.36], [0.37, 0.5], [0.28, 0.64], [0.19, 0.78], [0.1, 0.9], [0.0, 1.0]], 12)
	return _tongue

static func lathe(prof: Array, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in prof:
		for i in seg + 1:
			var a := i * TAU / seg
			st.set_uv(Vector2(float(i) / seg, p[1]))
			st.add_vertex(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
	for r in prof.size() - 1:
		for i in seg:
			var a := r * (seg + 1) + i
			var b := a + seg + 1
			for v: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

static var _fire_m: ShaderMaterial
## Solid fire thrown out of the wreck: a cloud of drops that swell and burn out, and
## burning bits that fly far.
static func fireball(world: Node3D, at: Vector3, k := 1.0) -> void:
	if _fire_m == null:
		_fire_m = mat("flame", FLAME)
		_fire_m.set_shader_parameter("k", 1.0)
	var drop := tongue()
	for i in int((12 if Bits3D.lite else 24) * minf(1.0, 0.25 + 0.75 * k)):
		var a := randf() * TAU
		var out := Vector3(sin(a), randf_range(0.1, 1.1), cos(a)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = drop
		mi.material_override = _fire_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		mi.global_position = at + out * 0.8 * k
		# its tip flies ahead
		mi.basis = Basis(Quaternion(Vector3.UP, out)) if out.y > -0.99 else Basis()
		mi.scale = Vector3.ONE * 0.4
		var big := randf_range(1.6, 3.0) * k
		var t := randf_range(0.45, 0.8)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "global_position", at + (out * randf_range(2.4, 4.6) + Vector3(0, 1.0, 0)) * k, t).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3(big, big * 1.2, big), t * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(mi, "scale", Vector3.ONE * 0.02, t * 0.7).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)
	for i in int(9.0 * minf(k, 1.5)):
		var a := i * TAU / 9.0
		throw(world, drop, _fire_m, at, Vector3(sin(a) * randf_range(3, 7), randf_range(5, 9), cos(a) * randf_range(3, 7)) * lerpf(0.6, 1.0, minf(k, 1.2)), false)

## A solid piece that flies up, falls back and is gone.
static func throw(world: Node3D, mesh: Mesh, mat: Material, at: Vector3, v: Vector3, spin: bool, size := 1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	world.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * size
	if spin:
		mi.rotation = Vector3(randf(), randf(), randf()) * TAU
	var turn := Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9)) if spin else Vector3.ZERO
	var r0 := mi.rotation
	# up and down again: 14 m/s2
	var t := (v.y + sqrt(v.y * v.y + 28.0 * maxf(at.y, 0.0))) / 14.0
	var tw := mi.create_tween()
	tw.tween_method(func(s: float):
		mi.global_position = at + v * s - Vector3(0, 7.0 * s * s, 0)
		mi.rotation = r0 + turn * s, 0.0, t, t)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.35 if spin else 0.1)
	tw.tween_callback(mi.queue_free)

## A burning ball: a dark core in tongues that stream back from the way it flies (+z).
static func comet(into: Node3D, r: float) -> Node3D:
	var n := Node3D.new()
	into.add_child(n)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	core.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.12, 0.1)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.42, 0.08)
	m.emission_energy_multiplier = 1.3
	core.material_override = m
	n.add_child(core)
	var fm := mat("flame", FLAME)
	fm.set_shader_parameter("k", 1.0)
	var k := 6 if Bits3D.lite else 11
	var mm := many(n, tongue(), fm, k)
	for i in k:
		var a := i * TAU / (k - 1)
		var side := Vector3(sin(a), cos(a), 0) * (0.0 if i == k - 1 else 0.75)
		var back := (Vector3(0, 0, -1) + side * 0.35).normalized()
		var w := r * randf_range(1.2, 1.7)
		var b := Basis(Quaternion(Vector3.UP, back)) * Basis.from_scale(Vector3(w, r * randf_range(2.6, 4.2), w))
		mm.multimesh.set_instance_transform(i, Transform3D(b, side * r + Vector3(0, 0, r * 0.7)))
		mm.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	mm.custom_aabb = AABB(Vector3.ONE * -r * 7.0, Vector3.ONE * r * 14.0)
	var hm := mat("haze", HAZE)
	hm.set_shader_parameter("k", 1.0)
	var haze := MeshInstance3D.new()
	haze.mesh = sm
	haze.scale = Vector3.ONE * 3.0
	haze.material_override = hm
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(haze)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.omni_range = 4.0 + r * 6.0
	l.light_energy = 2.0 + r
	l.light_specular = 0.0
	n.add_child(l)
	return n

## A tongue left behind on its way.
static func wisp(world: Node3D, at: Vector3, big: float, t := 0.35) -> void:
	if _fire_m == null:
		_fire_m = mat("flame", FLAME)
		_fire_m.set_shader_parameter("k", 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = tongue()
	mi.material_override = _fire_m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * big
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 0.02, t).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
