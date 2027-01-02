class_name TrojanWater
extends Node3D
## The water of the Trojan Horse map (Yahya asked for it on Jan 2 2027): two streams that run between
## their stones, and the sea. Teal as in his picture of the field, foam where the water meets a stone or
## a bank, the evening sky on its face, rings and drops round whoever wades in it.

const WADERS := 6
const HALF := 3.0                 # half the width of a stream
const FACE := -0.2                # how high its surface lies
## What both waters share: their waves, the sky they show and the sun on them.
const COMMON := "
uniform sampler2D wave : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cell : repeat_enable, filter_linear_mipmap;
uniform float late = 0.0;         // 1: the last two minutes
uniform vec3 sunward = vec3(0.4, 0.45, -0.8);
vec3 sky(float up) {
	vec3 low = mix(vec3(1.0, 0.77, 0.50), vec3(0.95, 0.52, 0.34), late);
	vec3 high = mix(vec3(0.58, 0.63, 0.68), vec3(0.42, 0.38, 0.58), late);
	return mix(low, high, smoothstep(0.02, 0.55, up));
}
"
const STREAM := "shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
" + COMMON + "
uniform sampler2D raw : repeat_enable, filter_linear_mipmap;      // plain noise, nothing done to it
uniform vec4 feet[6];             // who wades: x, z, how fast, his lot
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// UV: metres across and along. COLOR: how near a stone is, how near the bank
	float t = TIME;
	float mid = 1.0 - COLOR.g;
	vec2 q = vec2(UV.x, UV.y);
	vec3 n1 = texture(wave, q * vec2(0.30, 0.13) - vec2(0.0, t * 0.16)).xyz - 0.5;
	vec3 n2 = texture(wave, q * vec2(0.62, 0.34) + vec2(0.37, -t * 0.30)).xyz - 0.5;
	vec2 slope = n1.xy * 0.45 + n2.xy * 0.35;
	float ring = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 d = wp.xz - feet[i].xy;
		float r = length(d);
		if (feet[i].w > 0.0 && r < 2.2) {
			float k = fract(t * 0.9 + feet[i].w);
			float a = smoothstep(0.13, 0.0, abs(r - 0.25 - k * 1.7)) * (1.0 - k);
			float b = smoothstep(0.12, 0.0, abs(r - 0.25 - fract(k + 0.5) * 1.7)) * (1.0 - fract(k + 0.5));
			float c = smoothstep(0.42, 0.24, r + n2.x * 0.3);
			ring = max(ring, max(max(a, b), c * 0.9) * (0.45 + 0.55 * feet[i].z));
		}
	}
	vec3 N = normalize(vec3(slope.x * 0.55, 1.0, slope.y * 0.55));
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 R = reflect(-V, N);
	float fres = pow(1.0 - max(dot(N, V), 0.0), 3.0);
	vec2 bent = q + slope * 0.55;
	// the body of the water: light and clear at the bank, deep teal in the middle
	vec3 c = mix(vec3(0.58, 0.82, 0.74), vec3(0.26, 0.66, 0.67), smoothstep(0.05, 0.75, mid));
	c *= 0.94 + 0.12 * smoothstep(-0.25, 0.3, n1.x + n1.y);
	float net = texture(cell, bent * vec2(0.34, 0.30) - vec2(0.0, t * 0.05)).r;      // the light's net on the bed
	c += vec3(0.30, 0.30, 0.18) * smoothstep(0.16, 0.02, net) * (1.0 - mid) * 0.75;
	c = mix(c, sky(max(R.y, 0.0)), clamp(0.10 + fres * 0.75, 0.0, 0.7));
	// foam: threads drawn out by the flow, a broken edge at the bank, collars round the stones
	float lace = texture(cell, q * vec2(0.55, 0.42) - vec2(0.0, t * 0.34) + slope * 0.16).r;
	// Yahya's way with the current (Jan 2 2027): raw noise, stretched downstream, and only its bright
	// streaks kept. Two sheets of it run at their own pace, so that streaks are born and die on the way;
	// the middle runs faster than the banks.
	float pace = t * 1.25;
	float bend = n1.x * 0.10;
	float far_ = texture(raw, vec2(UV.x * 0.34 + bend, (UV.y - pace) * 0.030)).r;
	float near_ = texture(raw, vec2(UV.x * 0.78 + 0.31 + bend, (UV.y - pace * 1.55) * 0.062)).r;
	float streak = smoothstep(0.585, 0.71, far_ * 0.55 + near_ * 0.45);
	float fine = smoothstep(0.69, 0.79, near_) * 0.5;
	float soft = smoothstep(0.42, 0.62, far_);
	c = mix(c, c * 1.18 + vec3(0.02, 0.05, 0.05), soft * 0.55);      // the body itself is drawn out with them
	float foam = max(streak * 0.85, fine) * smoothstep(0.03, 0.22, mid);
	float bank = COLOR.g + n1.x * 0.28 + sin(UV.y * 0.9 - t * 1.1) * 0.035;
	foam = max(foam, smoothstep(0.80, 0.90, bank) * smoothstep(0.24, 0.10, lace) * 0.8);
	foam = max(foam, smoothstep(0.03, 0.0, abs(bank - 0.80)) * 0.5);
	float stone = COLOR.r + n2.x * 0.22;
	foam = max(foam, smoothstep(0.80, 0.90, stone));
	foam = max(foam, smoothstep(0.40, 0.66, stone) * smoothstep(0.17, 0.06, lace) * 0.85);
	foam = max(foam, ring);
	c = mix(c, mix(vec3(0.99, 0.98, 0.93), vec3(1.0, 0.82, 0.70), late), clamp(foam, 0.0, 1.0));
	float glint = pow(max(dot(normalize(reflect(-V, normalize(vec3(slope.x * 0.9, 1.0, slope.y * 0.9)))), normalize(sunward)), 0.0), 90.0);
	c += vec3(1.0, 0.80, 0.48) * glint * (0.15 + 0.5 * soft);
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.82, late);
	ALPHA = clamp(mix(0.50, 0.88, smoothstep(0.0, 0.7, mid)) + fres * 0.25 + foam * 0.5, 0.0, 0.97) * smoothstep(1.0, 0.93, COLOR.g);
}"
## The water that bursts out of the split rock: streaks run along each arc, its edges torn.
const GUSH := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
" + COMMON + "
uniform sampler2D raw : repeat_enable, filter_linear_mipmap;
void vertex() {      // UV: round and along (metres). COLOR: how far of the way, its lot
	float beat = sin(TIME * 5.0 + COLOR.g * 40.0 - UV.y * 2.2) * 0.5 + sin(TIME * 8.3 + COLOR.g * 17.0 - UV.y * 3.7) * 0.5;
	VERTEX += NORMAL * beat * 0.075 * COLOR.r + vec3(0.0, 0.11 * beat * sin(COLOR.r * 3.14), 0.0);
}
void fragment() {
	float v = UV.y - TIME * 4.6;
	float a = texture(raw, vec2(UV.x * 1.0 + COLOR.g, v * 0.11)).r;
	float b = texture(raw, vec2(UV.x * 3.0 + COLOR.g * 3.0, v * 0.20)).r;
	float white = smoothstep(0.40, 0.68, a * 0.55 + b * 0.45 + COLOR.r * 0.12);
	float side = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 c = mix(vec3(0.36, 0.74, 0.77), vec3(0.66, 0.90, 0.88), side);
	c = mix(c, mix(vec3(0.99, 0.99, 0.95), vec3(1.0, 0.82, 0.70), late), clamp(white + smoothstep(0.55, 0.95, side) * 0.5, 0.0, 1.0));
	if (b < (COLOR.r - 0.62) * 1.25) discard;
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.82, late);
}"
const SPRING := Vector2(9.9, 10.7)      # as in tools/trojan_blender.py
const RUNS := Vector2(0.77, 0.64)
const SEA := "shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
" + COMMON + "
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = TIME;
	float out_ = -wp.z - 61.5;                      // metres from the beach
	float off = smoothstep(30.0, 190.0, out_);
	vec2 p = wp.xz;
	vec3 n1 = texture(wave, p * vec2(0.022, 0.050) + t * vec2(0.006, 0.016)).xyz - 0.5;
	vec3 n2 = texture(wave, p * vec2(0.075, 0.150) + t * vec2(-0.012, 0.030)).xyz - 0.5;
	vec3 n3 = texture(wave, p * vec2(0.24, 0.42) + t * vec2(0.03, 0.06)).xyz - 0.5;
	vec2 slope = n1.xy * 0.8 + n2.xy * 0.6 * (1.0 - off * 0.5) + n3.xy * 0.45 * (1.0 - off);
	vec3 N = normalize(vec3(slope.x * 0.42, 1.0, slope.y * 0.42));
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 R = reflect(-V, N);
	float fres = pow(1.0 - max(dot(N, V), 0.0), 4.0);
	// clear over the sand, turquoise, then the deep
	vec3 c = mix(vec3(0.60, 0.80, 0.68), vec3(0.22, 0.62, 0.64), smoothstep(1.0, 14.0, out_ + n1.x * 8.0));
	c = mix(c, vec3(0.10, 0.40, 0.52), smoothstep(12.0, 52.0, out_ + n1.y * 20.0));
	c *= 0.90 + 0.40 * smoothstep(-0.2, 0.35, slope.y);
	float net = texture(cell, p * 0.16 + slope * 0.10 + t * vec2(0.004, 0.012)).r;
	c += vec3(0.24, 0.26, 0.16) * smoothstep(0.14, 0.02, net) * smoothstep(20.0, 3.0, out_);
	c = mix(c, sky(max(R.y, 0.0)), clamp(0.06 + fres * 0.72, 0.0, 0.74));
	// the sun's road, and a spark here and there
	float road = pow(max(dot(normalize(-V.xz), normalize(sunward.xz)), 0.0), 70.0);
	float chop = smoothstep(0.10, 0.34, slope.y + slope.x * 0.3);
	c += vec3(1.0, 0.70, 0.36) * chop * (0.05 + road * 0.9) * smoothstep(6.0, 40.0, out_);
	// breakers: lines of foam that roll in, torn by their own lace, the last one running up the sand
	float lace = texture(cell, p * vec2(0.20, 0.26) + vec2(0.0, t * 0.03) + slope * 0.10).r;
	float roll = fract(out_ * 0.085 + t * 0.085 + n1.x * 0.55 + sin(wp.x * 0.05) * 0.25);
	float crest = smoothstep(0.0, 0.05, roll) * smoothstep(0.34, 0.06, roll);
	float foam = crest * smoothstep(0.34, 0.10, lace + roll * 0.5) * smoothstep(26.0, 6.0, out_);
	float swash = out_ + sin(t * 0.55 + wp.x * 0.06) * 1.5 + n2.x * 2.6;
	foam = max(foam, smoothstep(2.4, 1.2, swash) * smoothstep(0.46, 0.20, lace + max(swash, 0.0) * 0.05));
	foam = max(foam, smoothstep(0.55, 0.1, abs(swash - 2.5)) * 0.8);
	c = mix(c, mix(vec3(1.0, 0.97, 0.90), vec3(1.0, 0.80, 0.68), late), clamp(foam, 0.0, 1.0) * 0.92);
	c = mix(c, sky(0.06), smoothstep(120.0, 270.0, out_) * 0.75);      // the far edge melts into the evening
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.85, late);
}"

static var _stream: ShaderMaterial
static var _sea: ShaderMaterial
static var _gush: ShaderMaterial
var feet := PackedVector4Array()
var drops: Array[CPUParticles3D] = []

static func _material(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("wave", _noise(0.022, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, true))
	m.set_shader_parameter("raw", _noise(0.030, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, false))
	m.set_shader_parameter("cell", _noise(0.035, 1, FastNoiseLite.TYPE_CELLULAR, false))
	return m

static func _noise(f: float, octaves: int, kind: FastNoiseLite.NoiseType, bumps: bool) -> NoiseTexture2D:
	var nz := FastNoiseLite.new()
	nz.noise_type = kind
	nz.frequency = f
	nz.fractal_octaves = octaves
	if kind == FastNoiseLite.TYPE_CELLULAR:         # 0 on the line between two cells: the net of light and of foam
		nz.fractal_type = FastNoiseLite.FRACTAL_NONE
		nz.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		nz.domain_warp_enabled = true
		nz.domain_warp_amplitude = 14.0
		nz.domain_warp_frequency = 0.02
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 256
	t.height = 256
	t.generate_mipmaps = true
	t.as_normal_map = bumps
	t.bump_strength = 6.0
	t.noise = nz
	return t

func setup(world: Node3D) -> void:
	world.add_child(self)
	if _stream == null:
		_stream = _material(STREAM)
		_sea = _material(SEA)
		_gush = _material(GUSH)
	dusk(0.0)
	var sun: DirectionalLight3D = world.get_meta("sun")
	for m: ShaderMaterial in [_stream, _sea]:
		m.set_shader_parameter("sunward", sun.basis.z)
	var deep := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(900, 280)
	deep.mesh = sp
	deep.position = Vector3(0, -0.3, -56 - 140)
	deep.material_override = _sea
	deep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deep)
	for m in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _run(m)
		mi.material_override = _stream
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_spring(m)
	feet.resize(WADERS)
	_stream.set_shader_parameter("feet", feet)
	for i in 3:
		drops.append(_drops())

## One stream as a net of half metres; each corner knows how near the next stone and the bank are.
func _run(m: float) -> ArrayMesh:
	var line: Array[Vector2] = []
	var pts := TrojanLayout.RIVER
	for i in pts.size() - 1:
		var n := maxi(1, int(pts[i].distance_to(pts[i + 1]) / 0.55))
		for k in n:
			line.append((pts[i] as Vector2).lerp(pts[i + 1], float(k) / n))
	line.append(pts[pts.size() - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 12
	var far := 0.0
	for i in line.size():
		if i > 0:
			far += line[i].distance_to(line[i - 1])
		var d := (line[mini(i + 3, line.size() - 1)] - line[maxi(i - 3, 0)]).normalized().orthogonal()
		for j in across + 1:
			var s := (float(j) / across * 2.0 - 1.0) * HALF * sqrt(clampf((far - 0.3) / 2.6, 0.0, 1.0))      # it opens out of its spring
			var p := line[i] + d * s
			var near := 9.0
			for b: Vector3 in TrojanLayout.STONES:
				if signf(b.x) == m:
					near = minf(near, Vector2(absf(b.x), b.y).distance_to(p) - b.z)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s, far))
			near = minf(near, p.distance_to(SPRING + RUNS * 1.35) * 0.55 - 0.75)      # where the burst falls it is all foam
			st.set_color(Color(clampf(1.0 - near / 1.1, 0.0, 1.0), absf(float(j) / across * 2.0 - 1.0), 0))
			st.add_vertex(Vector3(p.x * m, FACE, p.y))
	var w := across + 1
	for i in line.size() - 1:
		for j in across:
			var a := i * w + j
			for v: int in ([a, a + 1, a + w, a + 1, a + w + 1, a + w] if m > 0 else [a, a + w, a + 1, a + 1, a + w, a + w + 1]):
				st.add_index(v)
	return st.commit()

## The burst itself: arcs of water out of the gap, one thick and the rest thin, and drops over them.
func _spring(m: float) -> void:
	var e := Vector3(RUNS.x * m, 0, RUNS.y)
	var w := Vector3(-e.z, 0, e.x)
	var from := Vector3(SPRING.x * m, 0.55, SPRING.y) - e * 1.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	# along the stream, up, aside (metres a second), thickness
	for arc: Array in [[1.9, 5.6, 0.0, 0.34], [2.5, 4.6, 0.45, 0.20], [2.4, 4.9, -0.5, 0.20], [1.2, 6.9, 0.25, 0.17], [0.9, 6.3, -0.4, 0.15], [3.2, 3.4, 0.9, 0.15], [3.1, 3.6, -0.95, 0.15], [0.2, 5.2, 1.3, 0.11], [0.3, 5.0, -1.35, 0.11]]:
		var go: Vector3 = e * float(arc[0]) + Vector3.UP * float(arc[1]) + w * float(arc[2])
		var g := 9.0
		var all: float = (go.y + sqrt(go.y * go.y + 2.0 * g * (from.y - FACE + 0.1))) / g
		var far := 0.0
		var last := from
		for i in 15:
			var t := all * i / 14.0
			var p := from + go * t + Vector3.DOWN * 0.5 * g * t * t
			far += p.distance_to(last)
			last = p
			var way := (go + Vector3.DOWN * g * t).normalized()
			var x := way.cross(w if absf(way.dot(w)) < 0.9 else e).normalized()
			var y := way.cross(x)
			var r: float = float(arc[3]) * (0.85 + 0.75 * t / all)
			for j in 9:
				var a := TAU * j / 8.0
				var o := x * cos(a) + y * sin(a)
				st.set_normal(o)
				st.set_uv(Vector2(j / 8.0, far))
				st.set_color(Color(t / all, fmod(n * 0.137, 1.0), 0))
				st.add_vertex(p + o * r)
			if i < 14:
				var k := n * 135 + i * 9
				for j in 8:
					for v: int in [k + j, k + j + 1, k + j + 9, k + j + 1, k + j + 10, k + j + 9]:
						st.add_index(v)
		n += 1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _gush
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 80.0
	add_child(mi)
	var d := _drops()
	d.amount = 26
	d.lifetime = 1.25
	d.position = from + Vector3.UP * 0.3
	d.direction = (e * 0.35 + Vector3.UP).normalized()
	d.spread = 24
	d.initial_velocity_min = 4.0
	d.initial_velocity_max = 7.2
	d.scale_amount_max = 1.2
	d.preprocess = 1.0
	d.emitting = true
	d.visibility_range_end = 55.0

## Drops that fly from running legs: little solid beads, a few at a time.
func _drops() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bead := SphereMesh.new()
	bead.radius = 0.035
	bead.height = 0.09
	bead.radial_segments = 6
	bead.rings = 3
	p.mesh = bead
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.93, 0.98, 0.96)
	p.material_override = m
	p.amount = 14
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 48
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.9
	p.gravity = Vector3(0, -9, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p

func dusk(e: float) -> void:
	_stream.set_shader_parameter("late", e)
	_sea.set_shader_parameter("late", e)
	_gush.set_shader_parameter("late", e)

## who: [where he stands, how fast he goes, his lot] of everyone in a stream, the nearest to the lens first.
func tick(who: Array) -> void:
	for i in WADERS:
		feet[i] = Vector4(who[i][0].x, who[i][0].y, clampf(float(who[i][1]) / 3.0, 0.0, 1.0), 0.05 + 0.9 * float(who[i][2])) if i < who.size() else Vector4()
	_stream.set_shader_parameter("feet", feet)
	for i in drops.size():
		var on: bool = i < who.size() and float(who[i][1]) > 1.2
		if on:
			drops[i].position = Vector3(who[i][0].x, FACE + 0.05, who[i][0].y)
		drops[i].emitting = on
