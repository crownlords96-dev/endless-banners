class_name Ships3D
extends Ult3D
## Tariq's ultimate, "No Way Back": the sea runs into the arena, one huge ship of his fleet
## rises at its edge behind the opponent, rides a wave and rams the place the closing ring
## shows. There she strands and burns: her hull bars the way back, her fire burns who touches
## it, and Tariq's blows are harder (Fighter3D.fury). At last the wreck blows up.

const SIZE := 4.8            # the model is 2 long: almost 10 metres of ship
const G := SIZE / 4.1        # her fire and wave were laid out at that size
const HALF := Vector2(2.05, 4.7)   # the hull's half width and length
const RUN := 1.45            # from the edge to the blow
const LOCK := 0.72           # after this part of the run the place no longer follows him
const HIT := 2.0
const BURN := 5.6
const WARN := 1.1
const BLAST := 5.0
const BEAT := 0.5
const SEA := 18.6
const LEVEL := 0.17
const FIRE := Color(1.0, 0.45, 0.12)
const FOAM := Color(0.86, 0.96, 1.0)

const WATER := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float front = -1.0;  // how far the sea has run in, -1..1 along `dir`
uniform vec2 dir = vec2(0.0, 1.0);
uniform float gone = 0.0;
uniform float wide = 18.0;
uniform vec4 drops[16];      // ripples: place, age in seconds, strength
uniform vec4 legs[2];        // the four feet in it, metres from the middle
uniform vec4 ship = vec4(99.0, 99.0, 0.0, 1.0);  // place and heading
uniform float afire = 0.0;
uniform vec4 split = vec4(0.0, 0.0, 0.0, 1.0);   // Dawn3D: the sea cut open; its start and direction
uniform vec2 open = vec2(0.0);                    // ...how wide, how far along
uniform vec4 sun = vec4(0.0);                    // Dawn3D: where it stands on the sea, how bright
varying vec2 w;
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i).x, h2(i + vec2(1,0)).x, f.x), mix(h2(i + vec2(0,1)).x, h2(i + vec2(1,1)).x, f.x), f.y); }
// the net of light on moving water: distance between the two nearest drops
float net(vec2 p, float t) {
	vec2 g = floor(p); vec2 f = fract(p); float a = 8.0; float b = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 o = vec2(float(i), float(j)); vec2 k = h2(g + o);
		float d = length(o + 0.5 + 0.38 * sin(t + 6.2831 * k) - f);
		if (d < a) { b = a; a = d; } else { b = min(b, d); } }
	return b - a;
}
// one ripple: a bright crest with a dark trough behind it, running outward and thinning
vec2 ripple(vec2 p, vec4 d) {
	float r = length(p - d.xy);
	float at = 0.12 + d.z * (1.15 + d.w * 0.5);
	float live = min(1.0, d.w * 2.2 * max(0.0, 1.0 - d.z / (0.9 + d.w * 0.5)));
	float wob = (n(p * 5.0) - 0.5) * 0.07;
	float wd = 0.035 + 0.03 * d.z;
	float a = smoothstep(wd, wd * 0.3, abs(r - at + wob)) + 0.55 * smoothstep(wd, wd * 0.3, abs(r - at * 0.62 + wob));
	return vec2(a, smoothstep(wd * 2.6, 0.0, abs(r - at + wd * 2.6))) * live;
}
void vertex() {
	w = VERTEX.xz * wide;
	VERTEX.y += (sin(w.x * 0.9 + TIME * 1.7) + sin(w.y * 1.1 - TIME * 1.4)) * 0.035;
}
void fragment() {
	float t = TIME;
	vec2 p = w + vec2(n(w * 1.1 + t * 0.5), n(w * 1.1 - t * 0.4 + 5.0)) * 1.5;
	float swell = n(w * 0.35 + dir * t * 0.5);
	vec3 c = mix(vec3(0.0, 0.29, 0.5), vec3(0.0, 0.5, 0.7), smoothstep(0.38, 0.42, swell) * 0.5 + smoothstep(0.6, 0.64, swell) * 0.5);
	float line = 1.0 - smoothstep(0.02, 0.09, net(p * vec2(0.9, 0.6), t * 1.3));
	line *= smoothstep(0.42, 0.62, n(w * 0.4 + t * 0.12));
	float foam = line * 0.5;
	float dark = 0.0;
	for (int i = 0; i < 16; i++) {
		if (drops[i].w <= 0.0) continue;
		vec2 q = ripple(w, drops[i]);
		foam = max(foam, q.x); dark = max(dark, q.y);
	}
	// a ragged collar of foam round every leg that stands in it
	for (int i = 0; i < 2; i++) {
		float m = min(length(w - legs[i].xy), length(w - legs[i].zw));
		foam = max(foam, smoothstep(0.24, 0.13, m + (n(w * 9.0 + t * 2.0) - 0.5) * 0.12));
	}
	c *= 1.0 - 0.35 * clamp(dark, 0.0, 1.0);
	// white water along the hull and behind her
	vec2 d = w - ship.xy;
	vec2 l = vec2(d.x * ship.w - d.y * ship.z, d.x * ship.z + d.y * ship.w);
	float hull = length(vec2(l.x / 2.5, l.y / 5.1));
	foam = max(foam, smoothstep(1.45, 1.0, hull + n(w * 2.2 - t) * 0.45));
	float run = dot(w, dir) / wide + (n(vec2(dot(w, vec2(-dir.y, dir.x)) * 0.6, t * 0.6)) - 0.5) * 0.16;
	float edge = front - run;
	foam = max(foam, smoothstep(0.09, 0.02, edge + (n(w * 2.0 + t) - 0.5) * 0.05));
	float dry = 1.0;
	if (open.x > 0.001) {
		vec2 o = w - split.xy;
		float along = dot(o, split.zw);
		float off = abs(o.x * split.w - o.y * split.z) + (n(w * 2.4 + t) - 0.5) * 0.3;
		float half_w = open.x * smoothstep(-0.5, 0.8, along) * smoothstep(open.y + 0.6, open.y - 1.2, along);
		dry = step(half_w, off);
		foam = max(foam, smoothstep(half_w + 0.55, half_w + 0.1, off) * step(0.02, half_w));
	}
	foam = step(0.42, foam) * 0.55 + smoothstep(0.42, 0.9, foam) * 0.45;
	float glow = afire * smoothstep(9.0, 1.0, length(d)) * (0.75 + 0.25 * n(vec2(t * 5.0, 1.0)));
	ALBEDO = mix(c, vec3(0.75, 0.9, 1.0), foam) * 0.55;
	EMISSION = c * 0.38 + vec3(1.0, 0.36, 0.06) * glow * (0.2 + 0.7 * line);
	if (sun.z > 0.0) {
		// the path of light: short bars across it, wider and looser the nearer they come
		vec2 o = w - sun.xy;
		float along = dot(o, dir);
		float off = dot(o, vec2(-dir.y, dir.x));
		float half_w = 3.2 + along * 0.12;
		float bars = n(vec2(off * 0.9 + 7.0, along * 2.6 - t * 1.1)) * 0.6 + n(vec2(off * 2.1 - t * 0.4, along * 5.5 + t * 1.6)) * 0.4;
		float path = smoothstep(half_w, half_w * 0.25, abs(off)) * smoothstep(0.0, 1.5, along) * smoothstep(26.0, 8.0, along);
		float gold = smoothstep(0.52, 0.58, bars + path * 0.16) * path;
		EMISSION += (vec3(1.0, 0.5, 0.14) * gold * 1.1 + vec3(1.0, 0.3, 0.1) * path * 0.1) * sun.z;
	}
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	ALPHA = dry * step(0.0, edge) * mix(0.86, 0.97, foam) * (1.0 - gone) * step(length(w), wide);
}"

const BOW := "shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform float k = 0.0;       // how high it stands
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { VERTEX.y *= k * (1.0 + 0.22 * sin(UV.x * 34.0 + TIME * 9.0) * UV.y); }
void fragment() {
	float s = abs(UV.x - 0.5);
	float flow = n(vec2(s * 26.0 - TIME * 7.0, UV.y * 2.5));
	float crest = UV.y + (n(vec2(UV.x * 30.0, TIME * 5.0)) - 0.5) * 0.35;
	float foam = max(step(0.7, crest), step(0.68, flow) * step(0.2, UV.y));
	vec3 c = mix(vec3(0.0, 0.24, 0.52), vec3(0.03, 0.5, 0.76), step(0.4, UV.y + flow * 0.25));
	ALBEDO = mix(c, vec3(0.85, 0.96, 1.0), foam) * 0.7;
	EMISSION = c * 0.2;
	ROUGHNESS = 0.3;
	if (crest > 1.08 || k < 0.03) discard;
}"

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

## A step's splash: a crown of water that opens, thins to teeth and falls back.
const CROWN := "shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform float age = 0.0;
uniform float seed = 0.0;
varying float y;
void vertex() {
	y = UV.y;
	float a = UV.x * 6.2831;
	float tooth = 0.6 + 0.16 * sin(a * 4.0 + seed) + 0.24 * pow(abs(sin(a * 4.5 - seed * 2.0)), 3.0);
	float up = sin(min(1.0, age * 1.05) * 3.1416);
	VERTEX.xz *= (0.35 + age * 0.85) * (1.0 + y * 0.45);
	VERTEX.y *= up * tooth;
}
void fragment() {
	float edge = step(0.62, y + 0.16 * sin(UV.x * 44.0 + seed));
	ALBEDO = mix(vec3(0.05, 0.5, 0.72), vec3(0.8, 0.94, 1.0), edge) * 0.75;
	EMISSION = vec3(0.02, 0.12, 0.16);
	ROUGHNESS = 0.2;
	ALPHA = (0.45 + 0.4 * edge) * smoothstep(1.0, 0.7, age);
	if (y > 1.02 - age * 0.35 * (0.6 + 0.5 * sin(UV.x * 57.0 + seed * 3.0))) discard;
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

var dir := Vector3.FORWARD   # the way she sails
var from := Vector3.ZERO
var pt := Vector3.ZERO
var fixed := false
var ship: Node3D
var hull: MeshInstance3D
var wood: StandardMaterial3D
var sea: MeshInstance3D
var sea_m: ShaderMaterial
var bow: MeshInstance3D
var bow_m: ShaderMaterial
var fires: MultiMeshInstance3D
var fire_m: ShaderMaterial
var smoke: MultiMeshInstance3D
var smoke_m: ShaderMaterial
var embers: MultiMeshInstance3D
var ember_m: ShaderMaterial
var haze: MeshInstance3D
var haze_m: ShaderMaterial
var char_m: ShaderMaterial
var light: OmniLight3D
var ripples := PackedVector4Array()
var rip_n := 0
var feet := {}               # Fighter3D -> [skeleton, [bone, bone], [low, high, up?] for each]
var burn_snd: AudioStreamPlayer
var creak := 0.0
var see := 1.0
var heat := 0.0
var beat := 0.0
var spray := 0.0
var rest := Vector3.ZERO     # where she strands

static func _mat(name: String, code: String) -> ShaderMaterial:
	if not _shaders.has(name):
		var sh := Shader.new()
		sh.code = code
		_shaders[name] = sh
	var sm := ShaderMaterial.new()
	sm.shader = _shaders[name]
	return sm

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Ships3D:
	var s := Ships3D.new()
	s.tint = FIRE
	s.begin(battle, into, who, def, mine, far)
	s._course()
	s._water()
	s._ship(load(String(def["model"])) as PackedScene)
	Sfx.play("sea_in")
	Sfx.play("war_drums")
	battle.shake = maxf(battle.shake, 0.25)
	return s

## The player always sees her come: his own ship from behind the opponent, the opponent's from
## behind the opponent too (that is, from ahead). Online both phones need one and the same
## course, so there she comes from the side.
func _course() -> void:
	pt = at_foe()
	var to := at_me() - pt
	if to.length() < 0.3:
		to = -f.forward()
	to = to.normalized()
	var best := -1.0
	var ways := [0.6, -0.6, 1.0, -1.0] if own else [2.35, -2.35, 2.0, -2.0]
	if bool(war.net):
		ways = [1.5, -1.5]
	for a: float in ways:
		var d := to.rotated(Vector3.UP, a)
		# how far back from him the arena's edge is
		var b := -pt.dot(d)
		var room := minf(15.0, -b + sqrt(maxf(0.0, b * b + 14.6 * 14.6 - pt.length_squared()))) if pt.length() < 14.6 else 6.0
		room = maxf(room, 6.0) - absf(absf(a) - absf(ways[0])) * 4.0
		if room > best + 0.4:
			best = room
			dir = d
			from = pt - d * (room + absf(absf(a) - absf(ways[0])) * 4.0)

func _water() -> void:
	sea_m = _mat("water", WATER)
	sea_m.set_shader_parameter("wide", SEA)
	sea_m.set_shader_parameter("dir", Vector2(dir.x, dir.z))
	sea_m.set_shader_parameter("front", -1.2)
	sea_m.set_shader_parameter("gone", 0.0)
	sea_m.render_priority = -1     # the closing ring lies on the water
	sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	pm.subdivide_width = 47
	pm.subdivide_depth = 47
	sea.mesh = pm
	sea.material_override = sea_m
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.scale = Vector3(SEA, 1, SEA)
	sea.position.y = LEVEL
	add_child(sea)

func _ship(scene: PackedScene) -> void:
	ship = Node3D.new()
	add_child(ship)
	var body: Node3D = scene.instantiate()
	body.scale = Vector3.ONE * SIZE
	ship.add_child(body)
	hull = body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	wood = hull.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	hull.set_surface_override_material(0, wood)
	char_m = _mat("char", CHAR)
	char_m.set_shader_parameter("k", 0.0)
	hull.material_overlay = char_m
	bow_m = _mat("bow", BOW)
	bow_m.set_shader_parameter("k", 0.0)
	bow = MeshInstance3D.new()
	bow.mesh = _bow_mesh()
	bow.material_override = bow_m
	bow.scale = Vector3.ONE * G
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bow)
	fire_m = _mat("flame", FLAME)
	fire_m.set_shader_parameter("k", 0.0)
	# big fires on the deck, tongues along both rails, up the sail, burning oil on the water.
	# [place, width, height]
	var spots: Array = []
	for i in 3:
		spots.append([Vector3(randf_range(-0.2, 0.2), 1.3, lerpf(-2.3, 2.3, i / 2.0)), 1.9, 3.4 + 0.5 * randf()])
	for i in 6:
		var z := lerpf(-3.4, 3.3, i / 5.0)
		var y := 1.75 + absf(z) * 0.2
		for side: float in [1.0, -1.0]:
			spots.append([Vector3(side * (1.25 - absf(z) * 0.14), y, z + side * 0.25), 0.85, 1.5 + 0.8 * randf()])
	for at: Vector3 in [Vector3(0.0, 3.6, 0.2), Vector3(0.5, 4.6, 0.3), Vector3(-0.6, 5.0, 0.2), Vector3(0.0, 6.0, 0.1)]:
		spots.append([at, 0.7, 1.7])
	for i in 10:
		var a := i * TAU / 10.0 + 0.3
		spots.append([Vector3(sin(a) * 2.25, 0.35, cos(a) * 4.45), 0.7 + 0.3 * randf(), 0.8 + 0.7 * randf()])
	if Bits3D.lite:     # weak phones: every second tongue
		spots = spots.filter(func(x): return spots.find(x) % 2 == 0)
	fires = _many(_drop_mesh(), fire_m, spots.size())
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var w := float(spots[i][1])
		fires.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, float(spots[i][2]), w)), at))
		fires.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	smoke_m = _mat("smoke", SMOKE)
	smoke_m.set_shader_parameter("k", 0.0)
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 14
	ball.rings = 8
	smoke = _many(ball, smoke_m, 7 if Bits3D.lite else 14)
	for i in smoke.multimesh.instance_count:
		smoke.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(randf_range(-0.7, 0.7), 3.0, randf_range(-2.8, 2.8))))
		smoke.multimesh.set_instance_custom_data(i, Color(float(i) / smoke.multimesh.instance_count, 0, 0, 0))
	smoke.custom_aabb = AABB(Vector3(-5, 0, -6), Vector3(10, 14, 12))
	fires.custom_aabb = AABB(Vector3(-5, 0, -7), Vector3(10, 11, 14))
	ember_m = _mat("ember", EMBER)
	ember_m.set_shader_parameter("k", 0.0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.07, 0.11, 0.07)
	embers = _many(bit, ember_m, 24 if Bits3D.lite else 60)
	for i in embers.multimesh.instance_count:
		embers.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(randf_range(-1.2, 1.2), randf_range(1.5, 3.4), randf_range(-3.4, 3.4))))
		embers.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	embers.custom_aabb = AABB(Vector3(-5, 0, -7), Vector3(10, 14, 14))
	haze_m = _mat("haze", HAZE)
	haze_m.set_shader_parameter("k", 0.0)
	haze = MeshInstance3D.new()
	var glow := SphereMesh.new()
	glow.radius = 1.0
	glow.height = 2.0
	haze.mesh = glow
	haze.material_override = haze_m
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.scale = Vector3(4.2, 5.0, 6.4)
	haze.position = Vector3(0, 3.2, 0)
	ship.add_child(haze)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = 11.0
	light.light_energy = 0.0
	light.light_specular = 0.0
	light.position = Vector3(0, 3.6, 2.0)
	ship.add_child(light)
	_place(0.0, 0.0)

func _many(mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	mi.scale = Vector3.ONE * G
	ship.add_child(mi)
	return mi

## The body a tongue of fire is cut out of: 1 high, 1 wide, open below. UV.y runs up it.
static var _tongue: ArrayMesh
static func _drop_mesh() -> ArrayMesh:
	if _tongue == null:
		_tongue = _lathe([[0.4, 0.0], [0.5, 0.1], [0.5, 0.22], [0.45, 0.36], [0.37, 0.5], [0.28, 0.64], [0.19, 0.78], [0.1, 0.9], [0.0, 1.0]], 12)
	return _tongue

static func _lathe(prof: Array, seg: int) -> ArrayMesh:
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

## The wave she pushes: a wall of water bent round the bow, curling outward. +z is ahead.
static func _bow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 40
	var nv := 7
	for i in nu + 1:
		var u := i * 2.0 / nu - 1.0
		var mid := Vector3(u * 3.7, 0, 4.7 - pow(absf(u), 1.35) * 6.2)
		var out := Vector3(u * 1.1, 0, 1.0 - absf(u) * 0.35).normalized()
		var tall := 2.2 * pow(1.0 - absf(u), 0.55) + 0.05
		for j in nv + 1:
			var v := float(j) / nv
			st.set_uv(Vector2(i / float(nu), v))
			st.add_vertex(mid + out * (0.9 * (1.0 - v) * (1.0 - v) + 0.75 * v * v * v) * (0.4 + 0.6 * tall / 2.2) + Vector3(0, sin(v * 1.75) * tall, 0))
	for i in nu:
		for j in nv:
			var a := i * (nv + 1) + j
			var b := a + nv + 1
			for v: int in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

## Where she is: `up` out of the water (0..1), `k` along her run. Stranded, she leans over.
func _place(up: float, k: float, lean := 0.0) -> void:
	var stop := pt - dir * (HALF.y - 0.2)
	var at := from.lerp(stop, k * k * (1.6 - 0.6 * k))
	var ride := sin(minf(k, 1.0) * PI) * 0.9
	ship.global_position = at + Vector3(0, -9.0 * (1.0 - up) - 0.35 + ride * (1.0 - lean) - 0.25 * lean, 0)
	var yaw := atan2(dir.x, dir.z)
	var nose := lerpf(-0.75 * (1.0 - up) - 0.1 - 0.12 * ride, -0.07, lean)
	ship.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, 0.19 * lean + sin(clock * 5.0) * 0.03 * (1.0 - lean))
	bow.global_position = at + Vector3(0, LEVEL - 0.1, 0)
	bow.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * G)

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "sail", "burn"]:
		unmark()
		f.fury = 1.0
		go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			sea_m.set_shader_parameter("front", lerpf(-1.15, 1.25, k))
			var up := smoothstep(0.35, 1.0, k)
			_place(up, 0.0)
			bow_m.set_shader_parameter("k", up * 0.5)
			if up > 0.0:
				_spray(from, dt, 2.2)
			if k >= 1.0:
				go("sail")
				Sfx.play("horn")
				Sfx.play("ship_creak")
		"sail":
			var k := clampf(clock / RUN, 0.0, 1.0)
			if not fixed:
				pt = pt.lerp(at_foe(), minf(1.0, dt * 7.0))
				if k >= LOCK:
					var to := settle(pt, clock - RUN * LOCK)
					if to != Vector3.INF:
						pt = to
						fixed = true
			mark(pt + Vector3(0, LEVEL + 0.05, 0), HIT, k)
			_place(1.0, k)
			bow_m.set_shader_parameter("k", lerpf(0.5, 1.15, smoothstep(0.0, 0.5, k)))
			war.shake = maxf(war.shake, 0.3 * k)
			_spray(ship.global_position + dir * HALF.y, dt, 1.8)
			if k >= 1.0 and fixed:
				_rammed()
		"burn":
			_burn(dt)
		"leave":
			var k := clampf(clock / 1.1, 0.0, 1.0)
			heat = move_toward(heat, 0.0, dt * 1.6)
			if clock - dt < 0.35 and clock >= 0.35:
				Sfx.play("sea_out")
			sea.position.y = lerpf(LEVEL, 0.02, k)
			sea_m.set_shader_parameter("gone", k)
			bow_m.set_shader_parameter("k", 0.0)
			if hull.visible:
				ship.global_position.y -= dt * (3.0 + 8.0 * k)
			if k >= 1.0:
				queue_free()
	_look(dt)

func _rammed() -> void:
	unmark()
	go("burn")
	rest = Vector3(ship.global_position.x, 0, ship.global_position.z)
	Sfx.play("ship_crash")
	Sfx.play("water_splash")
	war.shake = maxf(war.shake, 0.8)
	var at := pt + Vector3(0, 0.3, 0)
	Bits3D.ring(world, at, FOAM, 6.5, 0.6)
	Bits3D.sparks(world, at + Vector3(0, 0.6, 0), Vector3.UP, FOAM, 30, 8.0)
	_planks(pt + Vector3(0, 1.4, 0) - dir * 0.6, 14, 1.0)
	_splash(pt, 22)
	crown(pt, 3.4)
	for i in 3:
		ripple(pt, 1.6 - 0.3 * i)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))
	f.fury = float(u["fury"])

func _burn(dt: float) -> void:
	_place(1.0, 1.0, smoothstep(0.0, 0.35, clock))
	bow_m.set_shader_parameter("k", 1.15 * (1.0 - smoothstep(0.0, 0.4, clock)))
	if clock > 0.25 and heat <= 0.0:
		Sfx.play("fire_catch")
		_burning()
	creak -= dt
	if creak <= 0.0:
		creak = randf_range(1.3, 2.1)
		if clock > 0.8 and clock < BURN - 0.6:
			Sfx.play("ship_creak")
	heat = move_toward(heat, 1.0 if clock > 0.25 else 0.0, dt * 1.8)
	wood.albedo_color = Color(1, 1, 1, wood.albedo_color.a).lerp(Color(0.62, 0.5, 0.44, wood.albedo_color.a), heat * clampf(clock / BURN, 0.0, 1.0))
	_bar(dt)
	var left := BURN - clock
	if left < WARN:
		mark(rest + dir * 1.0 + Vector3(0, LEVEL + 0.05, 0), BLAST, 1.0 - left / WARN)
		fire_m.set_shader_parameter("k", heat * (1.0 + 0.35 * (1.0 - left / WARN)))
	if left <= 0.0:
		_blown()

func _blown() -> void:
	unmark()
	f.fury = 1.0
	var at := rest + Vector3(0, 1.2, 0)
	Sfx.play("ship_blast")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.7)
	Bits3D.shell(world, at, FIRE, 5.2, 0.45)
	Bits3D.shell(world, at, Color(1.0, 0.85, 0.4), 3.4, 0.35)
	Bits3D.ring(world, rest + Vector3(0, LEVEL + 0.1, 0), FIRE, 8.0, 0.6)
	Bits3D.sparks(world, at, Vector3.UP, FIRE, 40, 10.0)
	Bits3D.flash(world, at, FIRE, 9.0, 0.5)
	_planks(at, 26, 1.5)
	_fireball(at)
	hull.visible = false
	war._volley_hits(f, rest + dir * 1.0, BLAST, float(u["blast"]), 0.0)
	go("leave")

## The hull bars the way; who leans on her fire burns (the opponent only).
func _bar(dt: float) -> void:
	beat -= dt
	var side := Vector3(dir.z, 0, -dir.x)
	for who: Fighter3D in [f, f.foe]:
		var p := who.holder.global_position
		var d := Vector3(p.x - rest.x, 0, p.z - rest.z)
		var x := d.dot(side)
		var z := d.dot(dir)
		var wide := HALF.x * sqrt(maxf(0.0, 1.0 - pow(z / (HALF.y + 0.35), 2.0))) + 0.35
		if absf(z) > HALF.y + 0.35 or absf(x) > wide + 0.5:
			continue
		if absf(x) < wide and not who.downed():
			# out by the nearer way: along the side, or past the bow
			var by := side * signf(x if x != 0.0 else 1.0) if absf(x) > 0.5 or z < HALF.y * 0.7 else dir
			who.holder.global_position += by * minf(dt * 6.0, wide - absf(x) + 0.05)
		if who == f.foe and beat <= 0.0 and heat > 0.5 and not who.downed():
			beat = BEAT
			Sfx.play("fire")
			war._volley_poison(f)

## What every picture needs: fighters' rings on the water, fire, light, and a ship that
## fades while she stands between the camera and the fighters.
func _look(dt: float) -> void:
	var a := at_me()
	var b := at_foe()
	_wade(dt)
	var s := ship.global_position
	var shown := ship.visible and hull.visible and s.y > -4.0
	sea_m.set_shader_parameter("ship", Vector4(s.x if shown else 99.0, s.z if shown else 99.0, dir.x, dir.z))
	sea_m.set_shader_parameter("afire", heat)
	var want := 1.0
	if war.cam != null:
		var eye: Vector3 = war.cam.global_position
		var side := Vector3(dir.z, 0, -dir.x)
		for i in 9:
			var q := eye.lerp((a if own else b) + Vector3(0, 1.0, 0), i / 9.0) - s
			if absf(q.dot(side)) < HALF.x + 0.7 and absf(q.dot(dir)) < HALF.y + 0.5 and q.y < 7.0:
				want = 0.16
				break
	see = move_toward(see, want, dt * 5.0)
	bow.visible = see > 0.6
	wood.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if see > 0.98 else BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	wood.albedo_color.a = see
	var open := heat * smoothstep(0.4, 1.0, see)
	fires.visible = open > 0.02
	smoke.visible = fires.visible
	embers.visible = fires.visible
	haze.visible = fires.visible
	ember_m.set_shader_parameter("k", open)
	haze_m.set_shader_parameter("k", open)
	char_m.set_shader_parameter("see", see)
	char_m.set_shader_parameter("k", clampf(clock / BURN, 0.0, 1.0) * 0.62 + 0.12 * heat if phase == "burn" else 0.0)
	if phase == "leave" and not hull.visible:
		# the last blaze leaps up, then dies
		fire_m.set_shader_parameter("k", (1.35 + 0.9 * smoothstep(0.0, 0.12, clock)) * (1.0 - smoothstep(0.12, 0.6, clock)))
	elif phase != "burn" or clock < BURN - WARN:
		fire_m.set_shader_parameter("k", open)
	smoke_m.set_shader_parameter("k", open)
	light.light_energy = heat * (2.6 + 0.5 * sin(clock * 17.0) + 0.3 * sin(clock * 29.0))

## The fire is heard as long as it burns.
func _burning() -> void:
	if not Data.sound_on or not Sfx.bank.has("fire_burn"):
		return
	var st := (Sfx.bank["fire_burn"][0] as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	st.loop = true
	burn_snd = AudioStreamPlayer.new()
	burn_snd.stream = st
	burn_snd.volume_db = -40.0
	add_child(burn_snd)
	burn_snd.play()

## Is this place under water now?
func wet(p: Vector3) -> bool:
	if phase == "leave" and clock > 0.7:
		return false
	var d := Vector2(p.x, p.z) - Vector2(global_position.x, global_position.z)
	var run := d.dot(Vector2(dir.x, dir.z)) / SEA
	return phase != "come" or run < lerpf(-1.15, 1.25, clampf(clock / show_t, 0.0, 1.0)) - 0.04

func ripple(at: Vector3, power: float) -> void:
	if ripples.is_empty():
		ripples.resize(16)
	ripples[rip_n % 16] = Vector4(at.x, at.z, 0.0, power)
	rip_n += 1

## Both fighters' feet: each time one comes down it splashes; a leg standing in it wears foam.
func _wade(dt: float) -> void:
	if ripples.is_empty():
		ripples.resize(16)
	for i in 16:
		var d := ripples[i]
		if d.w > 0.0:
			d.z += dt
			if d.z > 0.9 + d.w * 0.5:
				d.w = 0.0
			ripples[i] = d
	var legs := PackedVector4Array([Vector4(99, 99, 99, 99), Vector4(99, 99, 99, 99)])
	for w in 2:
		var who: Fighter3D = f if w == 0 else f.foe
		if not feet.has(who):
			var sk := who.holder.find_children("*", "Skeleton3D", true, false)
			if sk.is_empty():
				feet[who] = []
				continue
			feet[who] = [sk[0], [Char3D.bone(sk[0], "LeftFoot"), Char3D.bone(sk[0], "RightFoot")], [[0.1, 0.1, false], [0.1, 0.1, false]], who.holder.global_position]
		var d: Array = feet[who]
		if d.is_empty() or not is_instance_valid(d[0]):
			continue
		var skel: Skeleton3D = d[0]
		var speed := who.holder.global_position.distance_to(d[3]) / maxf(dt, 0.001)
		d[3] = who.holder.global_position
		for i in 2:
			var b: int = d[1][i]
			if b < 0:
				continue
			var at: Vector3 = skel.global_transform * skel.get_bone_global_pose(b).origin
			var st: Array = d[2][i]
			if at.y < 0.45 and wet(at):
				if i == 0:
					legs[w].x = at.x
					legs[w].y = at.z
				else:
					legs[w].z = at.x
					legs[w].w = at.z
			# up from its lowest place by a hand's breadth, then down again: a step
			st[0] = minf(float(st[0]) + dt * 0.05, at.y)
			if st[2]:
				st[1] = maxf(float(st[1]), at.y)
				if at.y < float(st[0]) + 0.035 or at.y < float(st[1]) - maxf(0.06, (float(st[1]) - float(st[0])) * 0.7):
					st[2] = false
					st[0] = at.y
					if speed > 0.5 and not who.airborne() and not who.downed() and wet(at):
						_stepped(at, who, clampf(speed / 5.0, 0.35, 1.0))
			elif at.y > float(st[0]) + 0.075:
				st[2] = true
				st[1] = at.y
	sea_m.set_shader_parameter("drops", ripples)
	sea_m.set_shader_parameter("legs", legs)
	if burn_snd != null:
		burn_snd.volume_db = lerpf(-40.0, -5.0, sqrt(clampf(heat, 0.0, 1.0)))

func _stepped(at: Vector3, who: Fighter3D, power: float) -> void:
	ripple(at, 0.55 + 0.45 * power)
	Sfx.play("water_step")
	crown(at, 0.42 + 0.36 * power)
	var fw := who.holder.global_basis.z.normalized()
	for i in (2 if Bits3D.lite else 3 + int(power * 5.0)):
		var a := randf() * TAU
		_drop(Vector3(at.x, LEVEL + 0.02, at.z), Vector3(sin(a), 0, cos(a)) * randf_range(0.5, 1.5) + fw * power * 1.4 + Vector3(0, randf_range(1.4, 3.1) * (0.6 + 0.5 * power), 0), randf_range(0.025, 0.06))

## Something heavy comes down in it: a landing, a fallen body.
func plunge(at: Vector3, power := 1.0) -> void:
	Sfx.play("water_splash")
	for i in 3:
		ripple(at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)) * i, 1.0 + 0.4 * power - 0.25 * i)
	crown(at, 1.1 * power)
	for i in (6 if Bits3D.lite else 16):
		var a := i * TAU / 16.0 + randf() * 0.4
		_drop(Vector3(at.x, LEVEL, at.z), Vector3(sin(a) * randf_range(0.9, 2.4), randf_range(2.4, 4.6), cos(a) * randf_range(0.9, 2.4)) * power, randf_range(0.03, 0.08))

static var _crown: ArrayMesh
func crown(at: Vector3, big: float) -> void:
	if _crown == null:
		_crown = _lathe([[0.5, 0.0], [0.52, 0.25], [0.58, 0.5], [0.67, 0.75], [0.8, 1.0]], 56)
	var m := _mat("crown", CROWN)
	m.set_shader_parameter("age", 0.0)
	m.set_shader_parameter("seed", randf() * 20.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _crown
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, LEVEL - 0.02, at.z)
	mi.scale = Vector3(big, big * 0.95, big)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/age", 1.0, 0.3 + big * 0.2)
	tw.tween_callback(mi.queue_free)

func _spray(at: Vector3, dt: float, wide: float) -> void:
	spray -= dt
	if spray > 0.0:
		return
	spray = 0.07
	var side := Vector3(dir.z, 0, -dir.x) * (1.0 if randf() < 0.5 else -1.0)
	_drop(Vector3(at.x, LEVEL, at.z) + side * randf() * wide, side * randf_range(1.0, 3.0) + Vector3(0, randf_range(3.0, 5.5), 0) + dir * 2.0, randf_range(0.06, 0.17))

func _splash(at: Vector3, n: int) -> void:
	for i in (n / 2 if Bits3D.lite else n):
		var a := i * TAU / n + randf() * 0.4
		_drop(at + Vector3(sin(a), LEVEL, cos(a)) * 0.8, Vector3(sin(a) * 3.4, randf_range(4.5, 8.0), cos(a) * 3.4), randf_range(0.07, 0.2))

static var _fire_m: ShaderMaterial
## Solid fire thrown out of the wreck: a cloud of drops that swell and burn out, and
## burning bits that fly far.
func _fireball(at: Vector3) -> void:
	if _fire_m == null:
		_fire_m = _mat("flame", FLAME)
		_fire_m.set_shader_parameter("k", 1.0)
	var drop := _drop_mesh()
	for i in (12 if Bits3D.lite else 24):
		var a := randf() * TAU
		var out := Vector3(sin(a), randf_range(0.1, 1.1), cos(a)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = drop
		mi.material_override = _fire_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		mi.global_position = at + out * 0.8
		mi.scale = Vector3.ONE * 0.4
		var big := randf_range(1.6, 3.0)
		var t := randf_range(0.45, 0.8)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "global_position", at + out * randf_range(2.4, 4.6) + Vector3(0, 1.0, 0), t).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3(big, big * 1.2, big), t * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(mi, "scale", Vector3.ONE * 0.02, t * 0.7).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)
	for i in 9:
		var a := i * TAU / 9.0
		_throw(drop, _fire_m, at, Vector3(sin(a) * randf_range(3, 7), randf_range(5, 9), cos(a) * randf_range(3, 7)), false)

static var _ball: SphereMesh
static var _drop_m: StandardMaterial3D
## One solid drop of water that flies and falls.
func _drop(at: Vector3, v: Vector3, r: float) -> void:
	if _drop_m == null:
		_drop_m = StandardMaterial3D.new()
		_drop_m.albedo_color = Color(0.5, 0.8, 0.94)
		_drop_m.roughness = 0.25
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 8
		_ball.rings = 5
	_throw(_ball, _drop_m, at, v, false, r)

static var _wood_m: StandardMaterial3D
func _planks(at: Vector3, n: int, power: float) -> void:
	if _wood_m == null:
		_wood_m = StandardMaterial3D.new()
		_wood_m.albedo_color = Color(0.36, 0.2, 0.1)
		_wood_m.roughness = 0.9
	for i in (n / 2 if Bits3D.lite else n):
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.14, 0.3), 0.07, randf_range(0.6, 1.5))
		var a := randf() * TAU
		var v := Vector3(sin(a), 0, cos(a)) * randf_range(2.0, 5.5) * power + Vector3(0, randf_range(4.0, 8.0) * power, 0)
		_throw(bm, _wood_m, at + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.8), randf_range(-0.8, 0.8)), v, true)

func _throw(mesh: Mesh, mat: Material, at: Vector3, v: Vector3, spin: bool, size := 1.0) -> void:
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

func _exit_tree() -> void:
	if f != null:
		f.fury = 1.0
