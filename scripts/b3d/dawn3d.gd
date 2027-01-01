class_name Dawn3D
extends Ships3D
## Musashi's second ultimate, "Dawn at Ganryu": his most famous duel, on an island at sunrise,
## fought with a wooden sword cut from an oar. The sea runs in, the sun comes up behind the
## fight, an oar as long as a ship rises over him and comes down on the closed ring, and the
## sea is split in two: two walls of water stand up along the cut, lean over the ring, and fall
## shut on it as one giant wave (Yahya, Jan 1: the sea itself is the blow).
## The water, the splashes and the feet in it are Water3D's.

const CATCH := 3.0
const RAISE := 0.62     # the oar comes up out of the sea...
const HUSH := 0.34      # ...stands still over him...
const FALL := 0.24      # ...and comes down
const OPEN := 2.1       # half the width of the cut
const TALL := 6.4       # the walls of water, highest beside the ring
const LOOM := 0.95      # they stand and lean over him this long...
const SHUT := 0.24      # ...and fall shut
const RACE := 30.0       # how fast the cut runs, m/s
const SUN_R := 5.6
const GOLD := Color(1.0, 0.66, 0.3)
const DAWN := {"back": Color(1.0, 0.72, 0.6), "amb": Color(1.0, 0.86, 0.84), "amb_e": 0.5,
	"fog": Color(1.0, 0.8, 0.7), "sun": Color(1.0, 0.84, 0.66), "sun_e": 1.15, "ring": Color(1.0, 0.78, 0.7)}

# The sun is alive: its skin boils and runs, its edge is white hot, and `hot` (0..1) makes it
# flare when the wave falls. All of its parts are solid bodies round the same middle.
const SUN := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float hot = 0.0;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	p = VERTEX;
	VERTEX *= 1.0 + 0.018 * (n(VERTEX * 7.0 + vec3(0.0, -TIME * 0.9, TIME * 0.4)) - 0.5) * (1.0 + 2.0 * hot);
}
void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// slow currents bend the grains of the boiling skin
	vec3 q = p * 3.2 + 1.6 * vec3(n(p * 1.7 + TIME * 0.16), n(p * 1.7 - TIME * 0.13 + 4.0), n(p * 1.7 + 9.0));
	float flow = n(q + vec3(0.0, -TIME * 0.3, 0.0)) * 0.62 + n(q * 2.7 + vec3(TIME * 0.5, 0.0, -TIME * 0.3)) * 0.38;
	float vein = 1.0 - smoothstep(0.0, 0.07, abs(flow - 0.52));
	vec3 deep = vec3(0.45, 0.01, 0.02);
	vec3 mid = vec3(0.95, 0.13, 0.02);
	vec3 light = vec3(1.0, 0.42, 0.07);
	vec3 c = mix(deep, mid, smoothstep(0.26, 0.56, flow + p.y * 0.12));
	c = mix(c, light, smoothstep(0.5, 0.74, flow + p.y * 0.14 + hot * 0.16));
	c = mix(c, vec3(1.0, 0.5, 0.12), vein * (0.5 + 0.4 * hot));
	float rim = smoothstep(0.55, 0.06, face + (flow - 0.5) * 0.16);
	ALBEDO = mix(c, vec3(1.0, 0.66, 0.26) * 1.15, rim);
}"

# the glow round it: a bigger ball seen from the front, brightest beside the sun's edge, with
# soft uneven shafts of light that turn slowly
const HALO := "shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never;
uniform float hot = 0.0;
uniform float k = 1.0;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void fragment() {
	vec3 m = normalize(NORMAL);
	float face = clamp(dot(m, normalize(VIEW)), 0.0, 1.0);
	float far = length(m.xy) + 0.0001;
	vec2 a = m.xy / far;
	float shaft = smoothstep(0.42, 0.78, n(vec3(a * 2.6, TIME * 0.13))) * 0.7 + smoothstep(0.5, 0.8, n(vec3(a * 7.0 + 3.0, TIME * 0.21))) * 0.5;
	float soft = face * face * face;
	soft *= 0.1 + 0.9 * smoothstep(0.36, 0.5, far);     // the sun itself keeps its own colours
	float beat = 0.92 + 0.08 * sin(TIME * 2.1);
	vec3 c = mix(vec3(1.0, 0.3, 0.06), vec3(1.0, 0.68, 0.3), soft);
	ALBEDO = c * soft * (0.55 + shaft * (1.3 + 0.6 * hot)) * beat * (1.0 + 0.9 * hot) * k;
}"

# a tongue of fire on the edge: it licks up, bends and is eaten from the tip
const TONGUE := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float live = 0.0;
uniform float seed = 0.0;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	p = VERTEX;
	float up = clamp(p.y / 0.4, 0.0, 1.0);
	VERTEX.y *= 0.35 + live;
	VERTEX.x += up * up * 0.16 * sin(TIME * 1.7 + seed + p.y * 5.0);
}
void fragment() {
	float up = clamp(p.y / 0.4, 0.0, 1.0);
	float eat = n(p * vec3(13.0, 8.0, 13.0) + vec3(seed, -TIME * 2.4, 0.0));
	if (eat < up * 1.15 - 0.3) discard;
	float face = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = smoothstep(0.2, 1.0, face) * (1.0 - up);
	ALBEDO = mix(vec3(0.95, 0.14, 0.02), vec3(1.0, 0.62, 0.2), core + 0.25 * eat) * 1.05;
}"

const OAR := "shader_type spatial;
uniform float wet = 1.0;
varying vec3 p;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	float grain = n(vec2(p.x * 16.0 + p.z * 9.0 + n(p.xy * 0.8) * 3.0, p.y * 0.7));
	float cut = step(0.78, n(vec2(p.y * 1.7, p.x * 5.0 + p.z * 5.0)));      // the marks of his knife
	vec3 c = mix(vec3(0.26, 0.12, 0.05), vec3(0.5, 0.28, 0.13), smoothstep(0.3, 0.7, grain));
	c = mix(c, vec3(0.72, 0.47, 0.24), cut * 0.5);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.35, wet);
	EMISSION = vec3(1.0, 0.5, 0.18) * rim * 0.75 + c * 0.12;
}"

# a wall of water that stands up as the cut passes, leans over it and falls shut; UV = (metres
# along, height 0..1)
const WALL := "shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;
uniform float t = 0.0;        // seconds since the blow
uniform float run = 30.0;
uniform float tall = 5.2;
uniform float reach = 12.0;
uniform float peak = 6.0;     // how far along the ring is: there it stands highest
uniform float side = 1.0;
uniform float seed = 0.0;
uniform float shut = 0.0;     // 0 it stands, 1 it lies over the cut
uniform float sunk = 0.0;
varying float v;
varying float s;
varying float age;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1,0)), f.x), mix(h2(i + vec2(0,1)), h2(i + vec2(1,1)), f.x), f.y); }
vec3 at(float a, float b) {
	float up = smoothstep(0.0, 0.3, t - a / run);
	float ends = smoothstep(0.3, 4.2, a) * smoothstep(reach, reach - 2.6, a);
	float hill = 0.45 + 0.55 * exp(-(a - peak) * (a - peak) / 9.0);
	float lump = 0.86 + 0.2 * n(vec2(a * 0.6 + seed, t * 1.1)) + 0.12 * n(vec2(a * 1.9, seed + t * 2.0)) * b;
	float hh = tall * up * hill * lump * ends;
	float lean = 0.25 + 0.45 * smoothstep(0.25, 0.95, t);
	// a breaking wave: the foot stands, the crest hangs over the cut
	// and behind it the sea is heaped up in a long slope
	float in_ = b * b * (lean * 1.5 * ends + shut * 1.5) - (1.0 - b) * (1.0 - b) * 2.9 * up * hill * ends;
	float y = hh * (b - 0.3 * lean * b * b * b * b);
	y *= 1.0 - 0.62 * shut * shut * smoothstep(0.0, 0.8, b);
	return vec3(-side * in_ + side * 0.1 * sin(a * 1.7 + t * 5.0) * b, y * (1.0 - sunk), a);
}
void vertex() {
	s = UV.x; v = UV.y;
	age = t - s / run;
	VERTEX = at(s, v);
	vec3 da = at(s + 0.1, v) - VERTEX;
	vec3 db = at(s, v + 0.05) - at(s, v - 0.05);
	NORMAL = normalize(cross(db, da)) * side;
}
void fragment() {
	float ragged = v + (n(vec2(s * 2.6, t * 3.0 + seed)) - 0.5) * 0.3 + (n(vec2(s * 7.0, v * 3.0 - t * 5.0)) - 0.5) * 0.18;
	float streak = n(vec2(s * 4.0, v * 1.6 + t * 2.6));        // the water is drawn up the wall
	float fine = n(vec2(s * 11.0, v * 5.0 + t * 5.0));
	float foam = max(smoothstep(0.8, 0.88, ragged), smoothstep(0.7, 0.76, streak + 0.12 * fine) * 0.7);
	foam = max(foam, smoothstep(0.05, 0.02, v) * 0.6);
	foam = max(foam, shut * smoothstep(0.5, 0.62, n(vec2(s * 1.5 + seed, v * 2.6 - t * 2.0)) * 0.6 + v * 0.5));
	vec3 c = mix(vec3(0.0, 0.16, 0.36), vec3(0.03, 0.5, 0.62), smoothstep(0.05, 0.9, v + (streak - 0.5) * 0.35));
	ALBEDO = mix(c * 0.8, mix(vec3(0.42, 0.6, 0.68), vec3(0.72, 0.74, 0.74), fine), foam);
	// the low sun shines through where the water is thin
	EMISSION = c * 0.28 + vec3(1.0, 0.42, 0.16) * smoothstep(0.55, 1.0, v) * 0.3 * (1.0 - foam);
	ROUGHNESS = 0.2;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (age < 0.0 || ragged > 1.05 || (sunk > 0.6 && fine < (sunk - 0.6) * 2.6)) discard;
}"

var line := Vector3.FORWARD    # from him through the ring
var start := Vector3.ZERO
var length := 9.0
var sun_ball: MeshInstance3D
var sun_way := Vector3.FORWARD
var warm := 0.0
var oar: Node3D
var walls: Array = []
var struck := false
var waved := false
var fell := 0.0
var shut := false
var waving := false
var lean := 1.0      # which shoulder

static func rise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Dawn3D:
	var s := Dawn3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.line = who.forward()
	# the sun stands ahead of the one who watches; the sea comes from there
	s.sun_way = s.line if mine else -s.line
	s.dir = -s.sun_way
	s.water = Water3D.lay(s, into, who, SEA, s.wet)
	s.water.m.set_shader_parameter("dir", Vector2(s.dir.x, s.dir.z))
	s.day_find()
	s._sun_up()
	who.cast(s.show_t + RAISE + HUSH + FALL + 0.7)
	who.play("guard", 1.0, 0.18)
	Sfx.play("sea_in")
	Sfx.play("gong")
	return s

const TONGUES := 18
const CLOUD := Color(0.5, 0.17, 0.3)
var halo: MeshInstance3D
var flare := 0.0          # it blazes up when the wave falls
var arches: Array = []    # the tongues of fire: {m, rate, off}
var clouds: Array = []    # {n, way}

## What lives on and round the sun: the glow, the tongues of fire, two long clouds before it.
func _sun_dress() -> void:
	halo = MeshInstance3D.new()
	halo.mesh = sun_ball.mesh
	halo.material_override = _mat("dawn_halo", HALO)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.scale = Vector3.ONE * 2.1
	sun_ball.add_child(halo)
	var side := Vector3(sun_way.z, 0, -sun_way.x)
	var tongue := Blaze3D.lathe([[0.0, -0.06], [0.07, -0.03], [0.085, 0.05], [0.075, 0.13], [0.05, 0.23], [0.02, 0.34], [0.0, 0.4]], 10)
	var many := 9 if Bits3D.lite else TONGUES
	for i in many:
		# on the edge as it is seen, the upper half only
		var a := PI * (-0.04 + 1.08 * (i + randf_range(0.25, 0.75)) / many)
		var out := side * cos(a) + Vector3.UP * sin(a)
		var mi := MeshInstance3D.new()
		mi.mesh = tongue
		var m := _mat("dawn_tongue", TONGUE)
		m.set_shader_parameter("seed", randf() * 20.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sun_ball.add_child(mi)
		mi.transform = Transform3D(Basis(out.cross(sun_way), out, out.cross(sun_way).cross(out)).orthonormalized() * Basis.from_scale(Vector3(randf_range(1.0, 1.9), randf_range(0.55, 1.0), 1.0)), out * 0.96)
		arches.append({"m": m, "rate": randf_range(1.6, 3.2), "off": randf() * TAU})
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.disable_fog = true
	cm.albedo_color = CLOUD
	var lit := cm.duplicate() as StandardMaterial3D
	lit.albedo_color = Color(1.0, 0.56, 0.36)
	for i in 2:
		var c := Node3D.new()
		add_child(c)
		# flat below, round above: a row of balls pressed flat, a lighter row peeping out on top
		for j in 7:
			var t := j / 6.0 * 2.0 - 1.0
			var r := (1.0 - t * t) * 0.75 + 0.28 + 0.12 * sin(j * 2.7 + i)
			for top in 2:
				var b := MeshInstance3D.new()
				b.mesh = sun_ball.mesh
				b.material_override = lit if top == 1 else cm
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				c.add_child(b)
				b.position = Vector3(t * 2.7, 0.1 * top, -0.12 * top)
				b.scale = Vector3(0.85, 0.34 * r, 0.25)
		c.global_basis = Basis(side, Vector3.UP, -sun_way).orthonormalized()
		clouds.append({"n": c, "way": side * (1.0 if i == 0 else -1.0)})

func _sun_live(dt: float) -> void:
	flare = move_toward(flare, 0.0, dt * 1.1)
	(sun_ball.material_override as ShaderMaterial).set_shader_parameter("hot", flare)
	var hm := halo.material_override as ShaderMaterial
	hm.set_shader_parameter("hot", flare)
	hm.set_shader_parameter("k", warm)
	for a: Dictionary in arches:
		var l := 0.5 + 0.5 * sin(shine * float(a["rate"]) + float(a["off"]))
		(a["m"] as ShaderMaterial).set_shader_parameter("live", l * 0.75 + flare * 0.8)
	shine += dt
	for i in clouds.size():
		var c: Node3D = clouds[i]["n"]
		var s := smoothstep(0.15, 0.9, warm)
		c.global_position = sun_at - sun_way * (SUN_R + 0.4) + (clouds[i]["way"] as Vector3) * (3.6 - shine * 0.35) + Vector3(0, 4.9 if i == 0 else 3.3, 0)
		c.scale = Vector3(s, s, s).max(Vector3.ONE * 0.01) * (1.0 if i == 0 else 0.75)
	# its light lies on the water as a path of gold
	water.m.set_shader_parameter("sun", Vector4(sun_at.x, sun_at.z, warm * (1.0 + flare), 1.0))

var shine := 0.0
var sun_at := Vector3.ZERO     # where it stands on the sea

func _sun_up() -> void:
	sun_ball = MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = 1.0
	b.height = 2.0
	sun_ball.mesh = b
	sun_ball.material_override = _mat("dawn_sun", SUN)
	sun_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun_ball)
	sun_ball.scale = Vector3.ONE * SUN_R
	# out of the water at the far side, straight behind the fight for the one who watches
	var eye := at_me() if own else pt
	var b2 := eye.dot(sun_way)
	var far := -b2 + sqrt(maxf(1.0, b2 * b2 - eye.length_squared() + 17.0 * 17.0))
	sun_ball.position = eye + sun_way * far + Vector3(0, -SUN_R - 0.3, 0)
	sun_at = eye + sun_way * far
	_sun_dress()

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "raise"]:
		unmark()
		go("leave")
	match phase:
		"come":
			_in(dt)
		"raise":
			_raise()
		"split":
			_split()
		"leave":
			water.m.set_shader_parameter("gone", clampf(clock / 0.9, 0.0, 1.0))
			if oar != null:
				oar.scale = Vector3.ONE * maxf(0.01, 1.0 - clock * 3.0)
			if clock > 1.3:
				queue_free()
	warm = move_toward(warm, 0.0 if phase == "leave" else 1.0, dt * (1.0 if phase != "leave" else 0.9))
	day(DAWN, warm)
	sun_ball.position.y = lerpf(-SUN_R - 0.3, 1.9, smoothstep(0.0, 1.0, warm))
	_sun_live(dt)
	water.wade(dt)

func _in(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	water.m.set_shader_parameter("front", lerpf(-1.15, 1.25, k))
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.82:
			var to := settle(pt, clock - show_t * 0.82)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	if not waved and wet(pt):
		# the first wave runs over the ring
		waved = true
		water.plunge(pt, 1.2)
		if own:
			water.splash(pt, 14)
		war.shake = maxf(war.shake, 0.2)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))
	if k >= 1.0 and fixed:
		start = at_me()
		var d := pt - start
		line = d.normalized() if d.length() > 0.3 else f.forward()
		f.holder.rotation.y = atan2(line.x, line.z)
		# it never reaches the eyes of the one who is hit
		length = clampf(d.length() + (2.6 if own else 1.4), 6.5, 15.0)
		_carve()
		go("raise")
		f.cur = ""
		f.play("heavy", 1.33 * 0.38 / (RAISE + HUSH), 0.15)
		Sfx.play("sea_out")
		Sfx.play("draw")
		water.plunge(start + line * 0.9, 1.3)

## The oar: its grip in his hands, the blade away from him. Along its own +y.
func _carve() -> void:
	oar = Node3D.new()
	add_child(oar)
	oar.global_position = start + line * 0.35 + Vector3(0, 1.35, 0)
	var g := length / 9.0
	var m := _mat("oar", OAR)
	for part: Array in [
		# [profile (radius, height), flatness]
		[[[0.0, -0.55], [0.2, -0.5], [0.22, -0.3], [0.13, -0.18], [0.14, 2.6], [0.19, 4.6], [0.2, 5.2]], 1.0],
		[[[0.12, 4.4], [0.3, 4.9], [0.62, 5.6], [0.78, 6.6], [0.8, 7.9], [0.66, 8.6], [0.3, 8.95], [0.0, 9.0]], 0.24]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Blaze3D.lathe(part[0], 14)
		mi.material_override = m
		oar.add_child(mi)
		mi.scale = Vector3(float(part[1]), g, 1.0)     # flat: the edge falls first
	_lean(1.0, 0.02)

## k 0: along the sand toward the ring, its edge down; 1: up over his shoulder, its face to the eyes.
func _lean(k: float, grown: float) -> void:
	var a := lerpf(PI * 0.5 + 0.13, 0.16, k)
	oar.global_basis = Basis(Vector3.UP, atan2(line.x, line.z)) * Basis(Vector3.FORWARD, -0.85 * clampf(k, 0.0, 1.0) * lean) * Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, PI * 0.5 * clampf(k * 1.4 - 0.4, 0.0, 1.0)) * Basis.from_scale(Vector3(1, maxf(0.02, grown), 1))

func _raise() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / RAISE, 0.0, 1.0)
	var fall := clampf((clock - RAISE - HUSH) / FALL, 0.0, 1.0)
	_spray(start, get_process_delta_time(), 1.4)
	if fall <= 0.0:
		var e := 1.0 - pow(1.0 - k, 3.0)
		_lean(lerpf(0.72, 1.0, e) + 0.06 * clampf((clock - RAISE) / HUSH, 0.0, 1.0), e)
		return
	if fell == 0.0:
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("swing_heavy")
	fell = fall
	_lean(1.06 * (1.0 - fall * fall), 1.0)
	if fall >= 1.0:
		_blow()
		go("split")

func _blow() -> void:
	struck = true
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("hit_heavy")
	Sfx.play("water_splash")
	Sfx.play("sea_in")
	war.shake = maxf(war.shake, 0.8)
	Bits3D.flash(world, pt + Vector3(0, 1.2, 0), GOLD, 5.0, 0.4)
	water.m.set_shader_parameter("split", Vector4(start.x, start.z, line.x, line.z))
	# the walls end before the eyes of the one who is hit
	var out_there := (pt - start).dot(line)
	var far := length + 5.0 if own else out_there + 3.2
	for sd: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _sheet(far)
		var m := _mat("dawn_wall", WALL)
		m.set_shader_parameter("side", sd)
		m.set_shader_parameter("reach", far)
		m.set_shader_parameter("run", RACE)
		m.set_shader_parameter("tall", TALL if own else TALL * 0.85)
		m.set_shader_parameter("peak", out_there)
		m.set_shader_parameter("seed", randf() * 9.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-6, -1, -1), Vector3(12, 9, far + 2))
		add_child(mi)
		var right := Vector3(line.z, 0, -line.x)
		mi.global_position = start + right * sd * OPEN + Vector3(0, LEVEL - 0.05, 0)
		mi.global_basis = Basis(right, Vector3.UP, line)
		walls.append(m)
	# water thrown up all along the cut
	var n := 14 if Bits3D.lite else 34
	for i in n:
		var a := float(i) / n
		var sd := 1.0 if i % 2 == 0 else -1.0
		var out := Vector3(line.z, 0, -line.x) * sd
		water.drop(start + line * (1.0 + a * length) + out * 0.7 + Vector3(0, LEVEL, 0), out * randf_range(2.5, 6.0) + line * 1.5 + Vector3(0, randf_range(5.0, 9.5), 0), randf_range(0.05, 0.13) * (1.0 if own else 0.6))
	Bits3D.dirt(world, pt, 22, 1.8)
	war._volley_hits(f, pt, CATCH, float(u["oar"]))

func _split() -> void:
	var fall := clampf((clock - LOOM) / SHUT, 0.0, 1.0)
	var sunk := smoothstep(0.0, 0.5, clock - LOOM - SHUT)
	for m: ShaderMaterial in walls:
		m.set_shader_parameter("t", clock)
		m.set_shader_parameter("shut", fall * fall)
		m.set_shader_parameter("sunk", sunk)
	var wide := OPEN * smoothstep(0.0, 0.14, clock) * (1.0 - fall * fall)
	water.m.set_shader_parameter("open", Vector2(wide, clock * RACE))
	if not shut:
		# the ring says when they come down: time to run out of the cut
		mark(pt, CATCH, clock / (LOOM + SHUT))
		war.shake = maxf(war.shake, 0.12 + 0.2 * clock)
	if oar != null and clock > 0.35:
		# the wood gives way
		for i in 5:
			_planks(start + line * (length * (0.2 + 0.18 * i)) + Vector3(0, 0.9, 0), 3, 0.55)
		Sfx.play("ship_crash")
		oar.queue_free()
		oar = null
	if fall > 0.0 and not waving:
		waving = true
		Sfx.play("sea_in")
	if fall >= 1.0 and not shut:
		shut = true
		_shut()
	if clock > LOOM + SHUT + 0.75:
		Sfx.play("sea_out")
		go("leave")

## The two walls meet over the ring.
func _shut() -> void:
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("water_splash")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.0)
	flare = 1.0
	var size := 1.0 if own else 0.7
	Bits3D.flash(world, pt + Vector3(0, 1.4, 0), Color(0.75, 0.95, 1.0), 4.0, 0.35)
	water.crown(pt, 2.7 * size)
	water.crown(pt, 1.7 * size)
	water.plunge(pt, 1.6)
	for i in 2:
		water.plunge(pt + line * (2.2 if i == 0 else -2.2), 1.2)
	var n := 18 if Bits3D.lite else 60
	for i in n:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0, sin(a))
		water.drop(pt + o * randf_range(0.3, 1.6) + Vector3(0, 0.5, 0), o * randf_range(1.0, 4.5) + Vector3(0, randf_range(6.0, 12.0), 0), randf_range(0.08, 0.24) * size * (1.0 if own else 0.7))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func wet(p: Vector3) -> bool:
	if phase == "split" and not shut:
		var o := p - start
		var off := absf(o.x * line.z - o.z * line.x)
		if off < OPEN and o.dot(line) > 0.0 and o.dot(line) < length + 4.0:
			return false
	return super(p)

static func _sheet(far: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 24 if Bits3D.lite else 52
	var ny := 9
	for i in nx:
		for j in ny:
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2((i + q.x) * far / nx, (j + q.y) / ny))
				st.add_vertex(Vector3(0, j + q.y, i + q.x))
	return st.commit()

func _exit_tree() -> void:
	super()
	if warm > 0.0:
		day(DAWN, 0.0)
