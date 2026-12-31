class_name Sky3D
extends Node3D
## The sky and the daylight of the arena while an ultimate changes them: a storm that turns
## over the field, night with its stars, or a blaze of noon. An ultimate says every frame how
## far it wants them (`ask`); the moment it stops, or is gone, the day comes back by itself,
## so nobody has to put anything back and two ultimates can overlap.

# what each look does to the picture of the sky, the background, the ambient light, the sun, the haze
const LOOKS := {
	"storm": {"ring": Color(0.2, 0.24, 0.34), "back": Color(0.05, 0.06, 0.1), "amb": Color(0.62, 0.72, 1.0), "amb_e": 0.4,
		"sun": Color(0.72, 0.82, 1.0), "sun_e": 0.5, "fog": Color(0.16, 0.2, 0.3)},
	"night": {"ring": Color(0.07, 0.1, 0.27), "back": Color(0.01, 0.015, 0.06), "amb": Color(0.45, 0.56, 1.0), "amb_e": 0.42,
		"sun": Color(0.6, 0.74, 1.0), "sun_e": 0.55, "fog": Color(0.05, 0.07, 0.2)},
	"noon": {"ring": Color(1.35, 1.2, 0.85), "back": Color(1.0, 0.86, 0.5), "amb": Color(1.0, 0.86, 0.55), "amb_e": 0.62,
		"sun": Color(1.0, 0.86, 0.5), "sun_e": 1.7, "fog": Color(1.0, 0.75, 0.35)},
}
const BACK := 1.6            # how fast the day returns, a second
const WIDE := 66.0

const NOISE := "
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1,0)), f.x), mix(h1(i + vec2(0,1)), h1(i + vec2(1,1)), f.x), f.y); }
"
# the clouds: one sheet over everything, wound up round its eye
const CLOUDS := "shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
uniform float t = 0.0;
uniform vec2 eye = vec2(0.0);
uniform float hole = 0.0;         // how wide the eye is open, metres
uniform float fade = 1000.0;       // the spout: its outer edge
uniform float finer = 1.0;
uniform vec3 light : source_color = vec3(1.0, 0.8, 0.4);
uniform vec4 bolt = vec4(0.0);    // where it lightens, and how much
varying vec3 w;
" + NOISE + "
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz - eye;
	float r = length(p);
	float a = 2.6 * log(r + 3.0) - t * (0.25 + 2.6 / (1.0 + r * 0.22));
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	vec2 s = q * 0.17 * finer / (1.0 + r * 0.022);
	float f = vn(s) * 0.5 + vn(s * 2.1 + 7.0) * 0.27 + vn(s * 4.3 + t * 0.15) * 0.15 + vn(s * 8.7) * 0.08;
	// the same a little nearer the eye: where it is higher, the edge is lit
	vec2 o = s * 0.93;
	float g = vn(o) * 0.5 + vn(o * 2.1 + 7.0) * 0.27 + vn(o * 4.3 + t * 0.15) * 0.15;
	float edge = clamp((f - 0.04 - g) * 4.0 + 0.45, 0.0, 1.0);
	vec3 c = mix(vec3(0.035, 0.045, 0.08), vec3(0.2, 0.24, 0.34), smoothstep(0.3, 0.72, f));
	c += vec3(0.16, 0.19, 0.26) * edge * smoothstep(0.42, 0.7, f);
	float rim = exp(-max(r - hole, 0.0) * 0.32 * finer * 1.25) * step(0.05, hole);
	c += light * rim * (0.35 + 0.9 * f) * 0.9;
	c *= mix(1.0, 0.85, step(1.5, finer));
	float z = exp(-distance(w.xz, bolt.xy) * 0.09) * bolt.z;
	c += vec3(0.62, 0.76, 1.0) * z * (0.25 + 1.3 * smoothstep(0.35, 0.75, f));
	float open = smoothstep(hole * 0.7, hole + 0.6, r + (f - 0.5) * 2.4);
	c = mix(light * 1.25, c, max(open, max(step(hole, 0.05), step(fade, 100.0))));
	ALBEDO = c;
	// it gathers in patches first
	ALPHA = smoothstep(1.0 - k * 1.35, 1.35 - k * 1.35, f + 0.25) * smoothstep(66.0, 52.0, length(w.xz))
		* smoothstep(fade, fade * 0.55, r + f * fade * 0.25) * smoothstep(hole * 0.8, hole, r + (f - 0.5) * hole * 0.5 + 0.02 * step(100.0, fade));
}"
# the stars turn round the pole, joined by the fine gold lines of the king's own star chart
const STARS := "shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, blend_add, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
uniform float turn = 0.0;
varying vec3 d;
" + NOISE + "
float star(vec2 p, float many, float big) {
	vec2 i = floor(p); vec2 f = fract(p) - 0.5;
	float on = step(1.0 - many, h1(i + 3.7));
	vec2 o = (vec2(h1(i + 11.0), h1(i + 23.0)) - 0.5) * 0.6;
	float l = length(f - o);
	return on * (smoothstep(big, big * 0.25, l) + 0.35 * exp(-l * l * 420.0)) * (0.7 + 0.3 * sin(TIME * (2.0 + 4.0 * h1(i)) + 40.0 * h1(i + 5.0)));
}
void vertex() { d = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(d);
	float a = atan(n.x, n.z) + turn;
	float up = asin(clamp(n.y, -1.0, 1.0));
	float thin = cos(up);
	vec3 c = vec3(0.75, 0.85, 1.0) * star(vec2(a * 9.0, up * 14.0), 0.34, 0.06);
	c += vec3(1.0, 0.86, 0.6) * star(vec2(a * 4.0 + 40.0, up * 7.0), 0.2, 0.05) * 1.5;
	c += vec3(0.7, 0.8, 1.0) * star(vec2(a * 22.0, up * 30.0), 0.4, 0.09) * 0.45;
	// the milky way, slanting across
	float way = up - 0.42 - 0.22 * sin(a * 1.0 + 0.6);
	c += vec3(0.16, 0.2, 0.42) * exp(-way * way * 34.0) * (0.35 + 0.9 * vn(vec2(a * 7.0, up * 9.0)));
	// the chart: 28 mansions and four circles
	float ray = abs(fract(a * 28.0 / TAU) - 0.5) * TAU / 28.0 * thin;
	float lines = smoothstep(0.004, 0.0015, ray);
	for (int i = 0; i < 4; i++) lines = max(lines, smoothstep(0.004, 0.0015, abs(up - 0.2 - 0.21 * float(i))));
	c += vec3(1.0, 0.72, 0.28) * lines * 0.34;
	ALBEDO = c * k * smoothstep(0.03, 0.2, up);
}"
static var _shaders := {}

var env: Environment
var sun: DirectionalLight3D
var ring: StandardMaterial3D
var day := {}
var want := {}               # look -> how far, asked for this frame
var have := {}
var clouds: MeshInstance3D
var cloud_m: ShaderMaterial
var spout: MeshInstance3D      # the clouds hanging down round the eye, low enough to be seen
var spout_m: ShaderMaterial
var spout_k := 0.0
var stars: MeshInstance3D
var star_m: ShaderMaterial
var t := 0.0
var lit := 0.0               # a flash of lightning, dying away
var lit_at := Vector2.ZERO

## The one sky of this battle; made when it is first asked for.
static func of(world: Node3D) -> Sky3D:
	var old := world.get_node_or_null("Sky3D")
	if old != null:
		return old
	var s := Sky3D.new()
	s.name = "Sky3D"
	s.process_priority = 50    # after the ultimates have asked
	world.add_child(s)
	s._find(world)
	return s

func _find(world: Node3D) -> void:
	for c in world.get_children():
		if c is WorldEnvironment:
			env = c.environment
		elif c is DirectionalLight3D and sun == null:
			sun = c
	ring = _ring_above(world)
	if env != null:
		day = {"back": env.background_color, "amb": env.ambient_light_color, "amb_e": env.ambient_light_energy, "fog": env.fog_light_color}
	if sun != null:
		day["sun"] = sun.light_color
		day["sun_e"] = sun.light_energy
	day["ring"] = ring.albedo_color if ring != null else Color.WHITE

func _ring_above(n: Node) -> StandardMaterial3D:
	while n != null:
		if n.get("sky_ring") is MeshInstance3D:
			return n.sky_ring.material_override as StandardMaterial3D
		n = n.get_parent()
	return null

## Said every frame by whoever wants it: `look` by `k` (0..1).
func ask(look: String, k: float) -> void:
	want[look] = maxf(float(want.get(look, 0.0)), clampf(k, 0.0, 1.0))

## The eye of the storm: over which place, how wide.
func eye(at: Vector3, hole: float, light: Color) -> void:
	_make_clouds()
	cloud_m.set_shader_parameter("eye", Vector2(at.x, at.z))
	cloud_m.set_shader_parameter("hole", hole)
	cloud_m.set_shader_parameter("light", light)
	spout_m.set_shader_parameter("eye", Vector2(at.x, at.z))
	spout_m.set_shader_parameter("light", light)
	spout_m.set_shader_parameter("hole", 1.3 + hole * 0.16)
	spout.position = Vector3(at.x, 0, at.z)
	spout_k = clampf(hole / 4.0, 0.0, 1.0)

func turn(k: float) -> void:
	_make_stars()
	star_m.set_shader_parameter("turn", k)

func lightning(at: Vector3, k := 1.0) -> void:
	lit = maxf(lit, k)
	lit_at = Vector2(at.x, at.z)

func _process(dt: float) -> void:
	t += dt
	lit = move_toward(lit, 0.0, dt * (4.5 if lit > 0.4 else 1.6))
	var now := day.duplicate()
	var any := false
	for look: String in LOOKS:
		var k := float(want.get(look, 0.0))
		k = maxf(k, float(have.get(look, 0.0)) - dt * BACK)
		have[look] = k
		if k <= 0.0:
			continue
		any = true
		for part: String in now:
			now[part] = lerp(now[part], LOOKS[look][part], k)
	want.clear()
	var storm := float(have.get("storm", 0.0))
	if storm > 0.0 and lit > 0.0:
		var blink := lit * storm
		now["amb_e"] = float(now["amb_e"]) + blink * 0.5
		now["ring"] = (now["ring"] as Color).lerp(Color(0.75, 0.85, 1.1), blink * 0.55)
	if env != null:
		env.background_color = now["back"]
		env.ambient_light_color = now["amb"]
		env.ambient_light_energy = now["amb_e"]
		env.fog_light_color = now["fog"]
	if sun != null:
		sun.light_color = now["sun"]
		sun.light_energy = now["sun_e"]
	if ring != null:
		ring.albedo_color = now["ring"]
	if clouds != null:
		clouds.visible = storm > 0.0
		cloud_m.set_shader_parameter("k", storm)
		cloud_m.set_shader_parameter("t", t)
		spout.visible = clouds.visible and spout_k > 0.0
		spout_m.set_shader_parameter("k", storm * spout_k)
		spout_m.set_shader_parameter("t", t * 1.6)
		spout_m.set_shader_parameter("bolt", Vector4(lit_at.x, lit_at.y, lit, 0.0))
		cloud_m.set_shader_parameter("bolt", Vector4(lit_at.x, lit_at.y, lit, 0.0))
	if stars != null:
		var night := float(have.get("night", 0.0))
		stars.visible = night > 0.0
		star_m.set_shader_parameter("k", night * night)
	if not any and lit <= 0.0:
		queue_free()     # the day is back to the last shade
		name = "SkyGone"

static func _mat(key: String, code: String) -> ShaderMaterial:
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = code
		_shaders[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[key]
	return m

func _make_clouds() -> void:
	if clouds != null:
		return
	cloud_m = _mat("clouds", CLOUDS)
	cloud_m.set_shader_parameter("k", 0.0)
	clouds = MeshInstance3D.new()
	var rows := []
	for r: float in [0.0, 6.0, 14.0, 24.0, 36.0, 50.0, WIDE]:
		rows.append(Vector2(r, 25.0 - 19.0 * pow(r / WIDE, 2.0)))
	clouds.mesh = _turned(rows)
	clouds.material_override = cloud_m
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(clouds)
	spout_m = _mat("clouds", CLOUDS)
	spout_m.set_shader_parameter("k", 0.0)
	spout_m.set_shader_parameter("fade", 11.0)
	spout_m.set_shader_parameter("finer", 2.4)
	spout_m.render_priority = 1
	spout = MeshInstance3D.new()
	spout.mesh = _turned([Vector2(0.8, 7.7), Vector2(1.6, 7.6), Vector2(2.6, 8.1), Vector2(4.0, 9.1), Vector2(6.0, 10.6), Vector2(8.5, 12.4), Vector2(11.0, 14.0)])
	spout.material_override = spout_m
	spout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spout)

## A sheet turned round its middle: `rows` are distance and height.
static func _turned(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	for j in rows.size() - 1:
		for i in seg:
			var q: Array[Vector3] = []
			for c: Array in [[j, i], [j + 1, i], [j + 1, i + 1], [j, i + 1]]:
				var r: Vector2 = rows[c[0]]
				var a := TAU * float(c[1]) / seg
				q.append(Vector3(sin(a) * r.x, r.y, cos(a) * r.x))
			for v in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[v])
	return st.commit()

func _make_stars() -> void:
	if stars != null:
		return
	star_m = _mat("stars", STARS)
	star_m.set_shader_parameter("k", 0.0)
	stars = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = WIDE
	sm.height = WIDE * 2.0
	sm.radial_segments = 40
	sm.rings = 20
	stars.mesh = sm
	stars.material_override = star_m
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)
