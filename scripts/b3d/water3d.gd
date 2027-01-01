class_name Water3D
extends Node3D
## Water that lies on the arena for a while (Tariq's sea, Cleopatra's Nile): the moving sheet,
## the ripples and splashes of whoever walks in it, drops and crowns. The ultimate that owns it
## keeps it in `water`; battle3d.sea_at finds it there and leaves out dust, prints and steps.

const LEVEL := 0.17

const WATER := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float front = -1.0;  // how far the sea has run in, -1..1 along `dir`
uniform vec2 dir = vec2(0.0, 1.0);
uniform float gone = 0.0;
uniform float wide = 18.0;
uniform vec2 mid = vec2(0.0);       // its middle
uniform float round = 0.0;           // 1: it wells up from the middle, 0: it runs in along `dir`
uniform vec3 deep = vec3(0.0, 0.29, 0.5);
uniform vec3 clear = vec3(0.0, 0.5, 0.7);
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
	w = VERTEX.xz * wide + mid;
	VERTEX.y += (sin(w.x * 0.9 + TIME * 1.7) + sin(w.y * 1.1 - TIME * 1.4)) * 0.035;
}
void fragment() {
	float t = TIME;
	vec2 p = w + vec2(n(w * 1.1 + t * 0.5), n(w * 1.1 - t * 0.4 + 5.0)) * 1.5;
	float swell = n(w * 0.35 + dir * t * 0.5);
	vec3 c = mix(deep, clear, smoothstep(0.38, 0.42, swell) * 0.5 + smoothstep(0.6, 0.64, swell) * 0.5);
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
	vec2 c0 = w - mid;
	run = mix(run, length(c0) / wide + (n(c0 * 0.55 + 3.0) - 0.5) * 0.24 + (n(c0 * 1.7 + t * 0.3) - 0.5) * 0.05, round);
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
	ALPHA = dry * step(0.0, edge) * mix(0.86, 0.97, foam) * (1.0 - gone) * step(length(w - mid), wide);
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
	ALPHA = (0.45 + 0.4 * edge) * smoothstep(1.0, 0.7, age) * smoothstep(1.8, 4.4, length(VERTEX));
	if (y > 1.02 - age * 0.35 * (0.6 + 0.5 * sin(UV.x * 57.0 + seed * 3.0))) discard;
}"

var f: Fighter3D
var world: Node3D
var covers := Callable()     # (place) -> is it under water now?
var sheet: MeshInstance3D
var m: ShaderMaterial
var ripples := PackedVector4Array()
var rip_n := 0
var feet := {}               # Fighter3D -> [skeleton, [bone, bone], [low, high, up?] for each]

static func lay(into: Node3D, on: Node3D, who: Fighter3D, wide: float, is_wet: Callable) -> Water3D:
	var s := Water3D.new()
	into.add_child(s)
	s.f = who
	s.world = on
	s.covers = is_wet
	s.m = Blaze3D.mat("water", WATER)
	s.m.set_shader_parameter("wide", wide)
	s.m.set_shader_parameter("front", -1.2)
	s.m.set_shader_parameter("gone", 0.0)
	s.m.render_priority = -1     # the closing ring lies on the water
	s.sheet = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	pm.subdivide_width = 47
	pm.subdivide_depth = 47
	s.sheet.mesh = pm
	s.sheet.material_override = s.m
	s.sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.sheet.scale = Vector3(wide, 1, wide)
	s.sheet.position.y = LEVEL
	s.add_child(s.sheet)
	return s

## Is this place under water now?
func wet(p: Vector3) -> bool:
	return covers.is_valid() and bool(covers.call(p))

func ripple(at: Vector3, power: float) -> void:
	if ripples.is_empty():
		ripples.resize(16)
	ripples[rip_n % 16] = Vector4(at.x, at.z, 0.0, power)
	rip_n += 1

## Both fighters' feet: each time one comes down it splashes; a leg standing in it wears foam.
func wade(dt: float) -> void:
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
	m.set_shader_parameter("drops", ripples)
	m.set_shader_parameter("legs", legs)

func _stepped(at: Vector3, who: Fighter3D, power: float) -> void:
	ripple(at, 0.55 + 0.45 * power)
	Sfx.play("water_step")
	crown(at, 0.42 + 0.36 * power)
	var fw := who.holder.global_basis.z.normalized()
	for i in (2 if Bits3D.lite else 3 + int(power * 5.0)):
		var a := randf() * TAU
		drop(Vector3(at.x, LEVEL + 0.02, at.z), Vector3(sin(a), 0, cos(a)) * randf_range(0.5, 1.5) + fw * power * 1.4 + Vector3(0, randf_range(1.4, 3.1) * (0.6 + 0.5 * power), 0), randf_range(0.025, 0.06))

## Something heavy comes down in it: a landing, a fallen body.
func plunge(at: Vector3, power := 1.0) -> void:
	Sfx.play("water_splash")
	for i in 3:
		ripple(at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)) * i, 1.0 + 0.4 * power - 0.25 * i)
	crown(at, 1.1 * power)
	for i in (6 if Bits3D.lite else 16):
		var a := i * TAU / 16.0 + randf() * 0.4
		drop(Vector3(at.x, LEVEL, at.z), Vector3(sin(a) * randf_range(0.9, 2.4), randf_range(2.4, 4.6), cos(a) * randf_range(0.9, 2.4)) * power, randf_range(0.03, 0.08))

static var _crown: ArrayMesh
func crown(at: Vector3, big: float) -> void:
	if _crown == null:
		_crown = Blaze3D.lathe([[0.5, 0.0], [0.52, 0.25], [0.58, 0.5], [0.67, 0.75], [0.8, 1.0]], 56)
	var m := Blaze3D.mat("crown", CROWN)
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

## Water thrown up all round.
func splash(at: Vector3, n: int) -> void:
	for i in (n / 2 if Bits3D.lite else n):
		var a := i * TAU / n + randf() * 0.4
		drop(at + Vector3(sin(a), LEVEL, cos(a)) * 0.8, Vector3(sin(a) * 3.4, randf_range(4.5, 8.0), cos(a) * 3.4), randf_range(0.07, 0.2))

static var _ball: SphereMesh
static var _drop_m: StandardMaterial3D
## One solid drop of water that flies and falls.
func drop(at: Vector3, v: Vector3, r: float) -> void:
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
	Blaze3D.throw(world, _ball, _drop_m, at, v, false, r)
