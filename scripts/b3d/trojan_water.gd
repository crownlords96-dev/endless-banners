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
	c += vec3(0.30, 0.30, 0.18) * smoothstep(0.16, 0.02, net) * (1.0 - mid) * 0.35 * (1.0 - COLOR.b);
	c = mix(c, sky(max(R.y, 0.0)), clamp(0.10 + fres * 0.75, 0.0, 0.7));
	// foam: threads drawn out by the flow, a broken edge at the bank, collars round the stones
	float lace = 0.34 - 0.5 * (texture(raw, vec2(q.x * 1.15 + n1.x * 0.2, (q.y - t * 0.9) * 0.24)).r - 0.42) * 2.0;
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
	// where it pours out of the pool: the same streaks, closer and brighter, until the bed has calmed them
	float pour = COLOR.a;
	float rush = texture(raw, vec2(UV.x * 0.95 + bend, (UV.y - t * 2.3) * 0.085)).r * 0.6 + texture(raw, vec2(UV.x * 2.1 + 0.4, (UV.y - t * 2.9) * 0.16)).r * 0.4;
	foam = max(foam, smoothstep(0.66 - pour * 0.22, 0.84 - pour * 0.20, rush) * smoothstep(0.0, 0.35, pour) * 0.95);
	c = mix(c, mix(vec3(0.99, 0.98, 0.93), vec3(1.0, 0.82, 0.70), late), clamp(foam, 0.0, 1.0));
	float glint = pow(max(dot(normalize(reflect(-V, normalize(vec3(slope.x * 0.9, 1.0, slope.y * 0.9)))), normalize(sunward)), 0.0), 90.0);
	c += vec3(1.0, 0.80, 0.48) * glint * (0.15 + 0.5 * soft);
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.82, late);
	ALPHA = clamp(mix(0.50, 0.88, smoothstep(0.0, 0.7, mid)) + fres * 0.25 + foam * 0.5, 0.0, 0.97) * smoothstep(1.0, 0.86, COLOR.g + n1.x * 0.08 * (1.0 - COLOR.b)) * smoothstep(0.0, 1.0, COLOR.b);
}"
## The water that bursts out of the split rock: clear teal, and raw noise stretched along each arc with only
## its bright streaks kept. No edge anywhere: its sides and its end melt away.
const GUSH := "shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
" + COMMON + "
uniform sampler2D raw : repeat_enable, filter_linear_mipmap;
void vertex() {      // UV: round and along (metres). COLOR: how far of the way, its lot, where it fades
	float beat = sin(TIME * 5.0 + COLOR.g * 40.0 - UV.y * 2.2) * 0.5 + sin(TIME * 8.3 + COLOR.g * 17.0 - UV.y * 3.7) * 0.5;
	VERTEX += NORMAL * beat * 0.022 + vec3(0.0, 0.05 * beat * sin(COLOR.r * 3.14), 0.0);
}
void fragment() {
	float v = UV.y - TIME * 4.2;
	float a = texture(raw, vec2(UV.x + COLOR.g, v * 0.085)).r;
	float b = texture(raw, vec2(UV.x * 2.0 + COLOR.g * 3.0, v * 0.17)).r;
	float n = a * 0.55 + b * 0.45;
	float white = smoothstep(0.50, 0.66, n + COLOR.r * 0.10);
	float face = abs(dot(normalize(NORMAL), VIEW));
	vec3 c = mix(vec3(0.72, 0.93, 0.90), vec3(0.34, 0.72, 0.75), smoothstep(0.15, 0.95, face));
	c = mix(c, mix(vec3(0.99, 0.99, 0.95), vec3(1.0, 0.82, 0.70), late), white * 0.9);
	float end = smoothstep(0.0, 0.5, COLOR.b + (n - 0.5) * 1.3 * (1.0 - COLOR.b) * smoothstep(0.0, 0.2, COLOR.b));
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.82, late);
	ALPHA = clamp((0.62 + white * 0.36) * smoothstep(0.05, 0.50, face + white * 0.15) * end, 0.0, 1.0);
}"
const SPRING := Vector2(9.9, 10.7)      # as in tools/trojan_blender.py
const RUNS := Vector2(0.77, 0.64)
const LIP := 2.9                   # its edge dives under the stones there
const POOL := 2.3                  # the round pool: how wide, and how high its water stands
const BRIM := 0.10
const MOUTH := 1.05                # half the stream's width where it leaves the pool

## How high the water stands, so many metres downstream of the spring: pool and stream are one face.
static func fall(out: float) -> float:
	return lerpf(BRIM, FACE, smoothstep(POOL - 0.15, POOL + 1.15, out))
## The pool is Yahya's own picture of it (spring_parts.jpg), moved by its waves; rings run out from where the
## jets come down and the foam in the middle boils.
const BASIN := "shader_type spatial;
render_mode unshaded, shadows_disabled;
" + COMMON + "
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform sampler2D raw : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = TIME;
	vec2 q = UV * 2.0 - 1.0;              // 1 = 2.3 m from its middle
	float r = length(q);
	vec3 n1 = texture(wave, wp.xz * 0.30 - vec2(t * 0.06, t * 0.10)).xyz - 0.5;
	vec3 n2 = texture(wave, wp.xz * 0.70 + vec2(t * 0.15, -t * 0.09)).xyz - 0.5;
	vec2 slope = n1.xy * 0.6 + n2.xy * 0.5;
	float fall = 9.0;                     // the jets come down here; COLOR.rg: the same plane, downstream and aside
	float ring = sin(r * 26.0 - t * 5.5 + n1.x * 5.0) * smoothstep(0.95, 0.25, r) * 0.6;
	for (int i = 0; i < 2; i++) {
		float d = length(UV2 - vec2(1.28, i == 0 ? 0.74 : -0.74));
		fall = min(fall, d);
		ring += sin(d * 15.0 - t * 7.5 + n1.y * 4.0) * smoothstep(1.3, 0.15, d) * 0.7;
	}
	vec2 at = (q * (1.0 + ring * 0.012) + slope * 0.07 * smoothstep(1.0, 0.7, r)) * 0.96;
	at *= min(1.0, 0.97 / max(length(at), 0.001));
	vec3 c = texture(art, at * 0.5 + 0.5).rgb;
	c = pow(c, vec3(0.4545));
	c = mix(vec3(dot(c, vec3(0.33))), c, 1.25) * 1.12 + vec3(-0.01, 0.02, 0.02);
	float gate = smoothstep(1.0, 2.25, UV2.x) * smoothstep(1.7, 1.0, abs(UV2.y));      // here it is already the stream
	c = mix(c, vec3(0.28, 0.66, 0.67), gate * 0.85);
	c += vec3(0.10, 0.13, 0.12) * smoothstep(0.35, 1.0, ring) * smoothstep(1.0, 0.5, r);
	vec2 way = normalize(q + 1e-4);
	float boil = texture(raw, vec2(atan(q.y, q.x) * 0.48, r * 0.5 - t * 0.42)).r * 0.6 + texture(raw, wp.xz * 0.22 + slope * 0.3 + vec2(0.0, t * 0.05)).r * 0.4;
	float rise = length(UV2 - vec2(0.05, 0.0));
	float froth = texture(raw, UV2 * 0.55 + slope * 0.25 - vec2(0.0, t * 0.10)).r * 0.55 + texture(raw, UV2 * 1.3 - slope * 0.3 + vec2(t * 0.16, 0.0)).r * 0.45;
	float foam = smoothstep(0.50, 0.66, boil * 0.5 + froth * 0.5 + max((0.42 - r) * 0.30, (r - 0.90) * 0.30 * (1.0 - gate)));
	foam = max(foam, smoothstep(0.40, 0.62, froth + 0.34 - min(fall * 0.55, rise * 0.45)) * smoothstep(0.9, 0.35, min(fall, rise * 0.8)));
	foam *= 1.0 - gate * 0.85;
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 N = normalize(vec3(slope.x * 0.6 + way.x * ring * 0.06, 1.0, slope.y * 0.6 + way.y * ring * 0.06));
	vec3 R = reflect(-V, N);
	c = mix(c, sky(max(R.y, 0.0)), clamp(pow(1.0 - max(dot(N, V), 0.0), 3.0) * 0.6, 0.0, 0.5));
	c = mix(c, mix(vec3(0.98, 0.99, 0.95), vec3(1.0, 0.82, 0.70), late), foam * 0.92);
	c += vec3(1.0, 0.80, 0.48) * pow(max(dot(R, normalize(sunward)), 0.0), 70.0) * 0.5;
	ALBEDO = pow(c, vec3(2.2)) * mix(1.0, 0.82, late);
}"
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
static var _basin: ShaderMaterial
static var _ring: TorusMesh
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
		_basin = _material(BASIN)
		_basin.set_shader_parameter("art", load(TrojanMap.DIR + "pool.jpg"))
	dusk(0.0)
	var sun: DirectionalLight3D = world.get_meta("sun")
	for m: ShaderMaterial in [_stream, _sea, _basin]:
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
		var out := (line[i] - SPRING).dot(RUNS) if far < 12.0 else 99.0
		var d := (line[mini(i + 3, line.size() - 1)] - line[maxi(i - 3, 0)]).normalized().orthogonal()
		for j in across + 1:
			var s := (float(j) / across * 2.0 - 1.0) * lerpf(MOUTH, HALF, smoothstep(POOL - 0.3, POOL + 3.6, out))      # it opens out of the gap in the pool's rim
			var p := line[i] + d * s
			var near := 9.0
			for b: Vector3 in TrojanLayout.STONES:
				if signf(b.x) == m:
					near = minf(near, Vector2(absf(b.x), b.y).distance_to(p) - b.z)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s, far))
			st.set_color(Color(clampf(1.0 - near / 1.1, 0.0, 1.0), absf(float(j) / across * 2.0 - 1.0),
				smoothstep(POOL - 1.1, POOL + 0.15, out), smoothstep(POOL - 0.9, POOL + 0.2, out) * (1.0 - smoothstep(POOL + 0.6, POOL + 4.2, out))))
			st.add_vertex(Vector3(p.x * m, fall(out) + 0.015 if out > POOL - 1.3 else -1.0, p.y))
	var w := across + 1
	for i in line.size() - 1:
		for j in across:
			var a := i * w + j
			for v: int in ([a, a + 1, a + w, a + 1, a + w + 1, a + w] if m > 0 else [a, a + w, a + 1, a + 1, a + w, a + w + 1]):
				st.add_index(v)
	return st.commit()

## The burst itself, as in his picture: a tall jet that breaks into a crown, two thin ones behind it, two thick
## ones that bend out over the pool, and the torn foam where they rise and fall.
func _spring(m: float) -> void:
	var e := Vector3(RUNS.x * m, 0, RUNS.y)
	var w := Vector3(-e.z, 0, e.x)
	var mid := Vector3(SPRING.x * m, BRIM, SPRING.y)
	var basin := MeshInstance3D.new()
	basin.mesh = _round(e, w * m)
	basin.position = mid
	basin.material_override = _basin
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basin.visibility_range_end = 110.0
	add_child(basin)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	# where it rises (along, aside), its way (along, up, aside: metres a second), thickness
	for arc: Array in [[-0.10, 0.0, 0.06, 6.7, 0.0, 0.15, 0.55], [-0.80, 0.17, -0.10, 4.9, 0.22, 0.085, 0.60], [-0.80, -0.17, -0.10, 4.9, -0.22, 0.085, 0.60], [0.22, 0.15, 1.15, 4.3, 0.66, 0.135, 1.0], [0.22, -0.15, 1.15, 4.3, -0.66, 0.135, 1.0]]:
		n = _jet(st, n, mid + e * float(arc[0]) + w * float(arc[1]), e * float(arc[2]) + Vector3.UP * float(arc[3]) + w * float(arc[4]), float(arc[5]), 20, float(arc[6]))
	for top: Array in [[-0.06, 0.0, 2.36, 11, 1.0], [-0.84, 0.28, 1.16, 6, 0.6], [-0.84, -0.28, 1.16, 6, 0.6]]:      # each column opens into a crown
		for k in int(top[3]):
			var a := TAU * k / float(top[3]) + 0.2
			var d := e * cos(a) + w * sin(a)
			var size := float(top[4]) * (0.8 + 0.2 * ((k * 5) % 3))
			n = _jet(st, n, mid + e * float(top[0]) + w * float(top[1]) + Vector3.UP * float(top[2]) + d * 0.05 * size, d * 0.85 * size + Vector3.UP * (1.3 + 0.35 * (k % 2)) * size, 0.075 * size, 9, 0.62)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _gush
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 80.0
	add_child(mi)
	var d := _drops()
	d.amount = 30
	d.lifetime = 1.3
	d.position = mid + Vector3.UP * 0.5
	d.direction = (e * 0.12 + Vector3.UP).normalized()
	d.spread = 15
	d.initial_velocity_min = 4.2
	d.initial_velocity_max = 6.6
	d.scale_amount_max = 1.2
	d.preprocess = 1.0
	d.emitting = true
	d.visibility_range_end = 55.0

## One jet as a round skin along its flight; returns how many corners there are now.
func _jet(st: SurfaceTool, from_n: int, from: Vector3, go: Vector3, thick: float, steps: int, part := 1.0) -> int:
	var g := 9.0
	var all: float = (go.y + sqrt(maxf(0.0, go.y * go.y + 2.0 * g * (from.y - BRIM + 0.05)))) / g * part
	var far := 0.0
	var last := from
	var hold := Vector3.RIGHT if absf(go.normalized().x) < 0.8 else Vector3.BACK
	var lot := fmod(from_n * 0.00137 + from.x * 0.71, 1.0)
	for i in steps:
		var t := all * i / float(steps - 1)
		var p := from + go * t + Vector3.DOWN * 0.5 * g * t * t
		far += p.distance_to(last)
		last = p
		var way := (go + Vector3.DOWN * g * t).normalized()
		# at the top of a steep jet the way turns round: there it only grows thicker and does not fold
		var x := hold.cross(way).normalized() if absf(hold.dot(way)) < 0.97 else Vector3.FORWARD
		var y := way.cross(x)
		var k := t / all
		var r := thick * (0.92 + 0.55 * k * k + 0.10 * sin(far * 5.0 + lot * 30.0))
		var left := smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.62 if part < 1.0 else 0.84, 1.0, k))
		for j in 9:
			var a := TAU * j / 8.0
			var o := x * cos(a) + y * sin(a)
			st.set_normal(o)
			st.set_uv(Vector2(j / 8.0, far))
			st.set_color(Color(k, lot, left))
			st.add_vertex(p + o * r)
		if i < steps - 1:
			var b := from_n + i * 9
			for j in 8:
				for v: int in [b + j, b + j + 1, b + j + 9, b + j + 1, b + j + 10, b + j + 9]:
					st.add_index(v)
	return from_n + steps * 9

## A round face; its picture's foot lies downstream.
## It lies level, sinks with the stream where that leaves it, and its edge dives under the stones, so no rim of it shows.
func _round(e: Vector3, side: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	var rings := [0.0, 0.9, 1.6, 2.0, 2.3, 2.5, 2.7, LIP]
	for r: float in rings:
		for k in n + 1:
			var a := TAU * k / n
			var d := Vector3(cos(a), 0, sin(a)) * r
			var at := Vector2(d.dot(e), d.dot(side))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, 0.5) + Vector2(at.y, at.x) * 0.5 / POOL)
			st.set_uv2(at)
			st.add_vertex(d + Vector3.UP * (fall(at.x) - BRIM - 0.42 * smoothstep(2.3, LIP, r)))
	for i in rings.size() - 1:
		for k in n:
			var b := i * (n + 1) + k
			for v: int in [b, b + n + 1, b + n + 2, b, b + n + 2, b + 1]:
				st.add_index(v)
	return st.commit()

## Something heavy falls in: a crown of drops and a ring of foam that runs out.
func splash(at: Vector3, big: float) -> void:
	var p := _drops()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 12 if Bits3D.lite else 22
	p.lifetime = 0.9
	p.position = at
	p.direction = Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = 2.0 * big
	p.initial_velocity_max = 5.2 * big
	p.scale_amount_max = 1.7
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	var ring := MeshInstance3D.new()
	if _ring == null:
		_ring = TorusMesh.new()
		_ring.inner_radius = 0.80
		_ring.outer_radius = 1.0
		_ring.rings = 20
		_ring.ring_segments = 4
	ring.mesh = _ring
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.97, 0.98, 0.94, 0.8)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3(0, 0.02, 0)
	ring.scale = Vector3(0.3, 0.12, 0.3)
	add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(1.7, 0.02, 1.7) * big, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.9)
	tw.chain().tween_callback(ring.queue_free)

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
	_basin.set_shader_parameter("late", e)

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
