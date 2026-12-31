class_name Frost3D
extends Ult3D
## Gang Gam-chan's ultimate, "Frozen River": the sand turns to ice from his feet outward. He
## walks on it as ever; his opponent slides on after every step (Fighter3D.ice) and falls when
## he runs too long. At the end the ice breaks up under him.

const WIDE := 9.5
const HOLD := 8.0
const RUN := 1.5             # seconds of running until he falls
const LIE := 1.75
const HIT := 1.7
const WARN := 0.8
const ICE := Color(0.6, 0.88, 1.0)

const LAKE := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float open = 0.0;
uniform float gone = 0.0;
uniform float wide = 9.5;
varying vec2 q;
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i).x, h2(i + vec2(1,0)).x, f.x), mix(h2(i + vec2(0,1)).x, h2(i + vec2(1,1)).x, f.x), f.y); }
// distance to the nearest border between plates, and the plate's own number
vec2 plates(vec2 p) {
	vec2 g = floor(p); vec2 f = fract(p); vec2 mr; vec2 mg; float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 o = vec2(float(i), float(j)); vec2 r = o + h2(g + o) * 0.85 - f; float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = o; } }
	float e = 8.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 o = mg + vec2(float(i), float(j)); vec2 r = o + h2(g + o) * 0.85 - f;
		if (dot(mr - r, mr - r) > 0.00001) e = min(e, dot(0.5 * (mr + r), normalize(r - mr))); }
	return vec2(e, h2(g + mg + 3.0).x);
}
uniform vec4 hits[8];        // where he fell: place (metres from the middle), growth 0..1, seed
// shattered ice: straight cracks out from the blow, splinters between them, crushed in the middle
float burst(vec2 d, float grow, float seed) {
	float r = length(d);
	float far = 1.7 * grow;
	if (grow <= 0.0 || r > far) return 0.0;
	float a = atan(d.y, d.x) / 6.2831853 * 11.0 + seed * 9.0;
	float arm = floor(a + 0.5);
	vec2 rnd = h2(vec2(mod(arm + 220.0, 11.0) + 1.0, seed * 5.0));
	float jag = (abs(fract(r * 2.2 + rnd.x) - 0.5) - 0.25) * 0.16;
	float off = abs((a - arm - (rnd.y - 0.5) * 0.5) / 11.0 * 6.2831853 * r + jag);
	float len = far * (0.5 + 0.5 * rnd.x);
	float line = smoothstep(0.026, 0.008, off - 0.02 * (1.0 - r / len)) * step(r, len);
	vec2 cell = plates(d * 3.4 + seed * 13.0);
	float chips = smoothstep(0.07, 0.025, cell.x) * step(r, far * (0.3 + 0.4 * cell.y));
	float crush = smoothstep(0.3, 0.0, r) * (0.4 + 0.6 * n(d * 26.0));
	return max(max(line, chips * 0.8), crush);
}
void vertex() { q = VERTEX.xz; }
void fragment() {
	float r = length(q);
	vec2 w = q * wide;
	float a = atan(q.y, q.x);
	float rim = 0.93 + 0.07 * n(vec2(a * 5.0, 3.0)) - 0.05 * abs(fract(a * 3.5) - 0.5);
	vec2 c = plates(w * 0.55);
	vec2 fine = plates(w * 1.9 + 11.0);
	vec3 deep = mix(vec3(0.16, 0.5, 0.72), vec3(0.42, 0.78, 0.92), c.y * 0.6 + n(w * 0.8) * 0.4);
	float crack = smoothstep(0.05, 0.015, c.x);
	float hair = smoothstep(0.02, 0.0, fine.x) * step(0.55, n(w * 0.5 + 5.0));
	float snow = smoothstep(0.55, 0.75, n(w * 1.3 + 20.0) * 0.7 + r * 0.35);
	float broke = 0.0;
	for (int i = 0; i < 8; i++) broke = max(broke, burst(w - hits[i].xy, hits[i].z, hits[i].w));
	vec3 col = mix(deep, vec3(0.93, 0.98, 1.0), max(max(crack * 0.85, hair * 0.5), snow * 0.7));
	col = mix(col, vec3(1.0), broke) + vec3(0.25) * broke;
	float edge = smoothstep(0.05, 0.0, abs(r - open * rim));
	ALBEDO = mix(col, vec3(1.0), edge * 0.8) * 0.6;      // the arena's light is strong
	ROUGHNESS = mix(0.18, 0.6, max(snow, crack));
	SPECULAR = 0.8;
	EMISSION = col * 0.04 + vec3(0.5, 0.8, 1.0) * (edge * 0.5 + crack * gone * 1.6);
	ALPHA = step(r, open * rim) * mix(0.94, 0.0, gone);
}"
static var _lake: Shader = null

var disc: MeshInstance3D
var m: ShaderMaterial
var pt := Vector3.ZERO
var fixed := false
var run := 0.0
var spray := 0.0
var hits := PackedVector4Array()
var hit_n := 0

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Frost3D:
	var s := Frost3D.new()
	s.tint = ICE
	s.begin(battle, into, who, def, mine, far)
	s.global_position = s.at_me()
	if _lake == null:
		_lake = Shader.new()
		_lake.code = LAKE
	s.m = ShaderMaterial.new()
	s.m.shader = _lake
	s.m.set_shader_parameter("wide", WIDE)
	s.disc = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	s.disc.mesh = pm
	s.disc.material_override = s.m
	s.disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.disc.scale = Vector3(WIDE, 1, WIDE)
	s.disc.position.y = 0.035
	s.add_child(s.disc)
	Bits3D.spikes(into, s.at_me() - who.forward() * 0.2, ICE, 10, 0.9)
	Sfx.play("ice")
	Sfx.play("wind")
	return s

func on_it(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < WIDE * 0.93

func _process(dt: float) -> void:
	clock += dt
	var foe: Fighter3D = f.foe
	if ended() and phase in ["come", "stand"]:
		unmark()
		go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			m.set_shader_parameter("open", 1.0 - pow(1.0 - k, 2.0))
			if k >= 1.0:
				go("stand")
		"stand":
			foe.ice = on_it(at_foe())
			_slip(foe, dt)
			var left := HOLD - clock
			if left < WARN:
				if not fixed:
					pt = at_foe()
					if left < WARN * 0.45:
						var to := settle(pt, WARN * 0.45 - left)
						if to != Vector3.INF:
							pt = to
							fixed = true
				if on_it(pt):
					mark(pt, HIT, 1.0 - left / WARN)
				else:
					unmark()
			if clock >= HOLD:
				unmark()
				if on_it(pt):
					_break()
				go("leave")
		"leave":
			foe.ice = false
			var k := clampf(clock / 0.8, 0.0, 1.0)
			m.set_shader_parameter("gone", k)
			if clock < 0.05:
				Sfx.play("ice")
			if k >= 1.0:
				queue_free()

## He keeps running on it: his feet go from under him. His own phone decides that.
func _slip(foe: Fighter3D, dt: float) -> void:
	var v := foe.skate.length()
	if not foe.ice or foe.state != "free":
		run = maxf(0.0, run - dt)
		return
	if foe.slip != null:
		foe.slip.fear = clampf(run / RUN, 0.0, 1.0)
	run = run + dt if v > 1.5 else maxf(0.0, run - dt * 2.0)
	spray -= dt
	if v > 1.5 and spray <= 0.0:
		spray = 0.16
		Bits3D.sparks(world, at_foe() + Vector3(0, 0.05, 0), Vector3.UP, Color(0.9, 0.97, 1.0), 5, 2.4)
	if run >= RUN and not remote_foe():
		run = 0.0
		fell(foe)
		war._ice_fell(foe)

func remote_foe() -> bool:
	return bool(war.net) and own

func fell(foe: Fighter3D) -> void:
	Sfx.play("slide")
	Sfx.play("fall")
	Bits3D.sparks(world, at_foe() + Vector3(0, 0.1, 0), Vector3.UP, Color(0.9, 0.97, 1.0), 18, 4.0)
	# his feet shoot away: he goes on sliding on his back
	if foe.skate.length() > 0.3:
		foe.skate = foe.skate.normalized() * 3.0
	foe.knock(LIE, 0.7 if randf() < 0.5 else -0.7)
	# his back strikes the ice
	war._later(Fighter3D.DOWN_FALL * 0.75, func():
		if is_instance_valid(self) and foe.downed():
			Bits3D.sparks(world, at_foe() + Vector3(0, 0.08, 0), Vector3.UP, Color(0.9, 0.97, 1.0), 14, 3.2)
			Bits3D.sparks(world, at_foe() + Vector3(0, 0.08, 0), Vector3.UP, Color(0.75, 0.9, 1.0), 8, 1.6)
			Sfx.play("ice")
			war.shake = maxf(war.shake, 0.18)
			_crack(at_foe() - foe.forward() * 0.35)
			Rime3D.fell(foe))

## The ice cracks where he landed, and stays cracked till it goes.
func _crack(at: Vector3) -> void:
	if not on_it(at):
		return
	if hits.is_empty():
		hits.resize(8)
	var i := hit_n % hits.size()
	hit_n += 1
	hits[i] = Vector4(at.x - global_position.x, at.z - global_position.z, 0.0, float(hit_n) * 0.37)
	var grow := func(v: float) -> void:
		var h := hits[i]
		h.z = v
		hits[i] = h
		m.set_shader_parameter("hits", hits)
	create_tween().tween_method(grow, 0.05, 1.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _break() -> void:
	Sfx.play("ult_boom")
	Sfx.play("ice")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.55)
	Bits3D.spikes(world, pt, ICE, 14, 1.6)
	Bits3D.ring(world, pt, ICE, 4.6, 0.55)
	Bits3D.shell(world, pt + Vector3(0, 0.4, 0), ICE, 2.6, 0.4)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	if f != null and f.foe != null:
		f.foe.ice = false
