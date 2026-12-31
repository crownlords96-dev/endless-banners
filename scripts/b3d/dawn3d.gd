class_name Dawn3D
extends Ships3D
## Musashi's second ultimate, "Dawn at Ganryu": his most famous duel, on an island at sunrise,
## fought with a wooden sword cut from an oar. The sea runs in, the sun comes up behind the
## fight, an oar as long as a ship rises over him and comes down on the closed ring, and the
## sea is split in two: two walls of water run along the cut and fall outward.
## The water, the splashes and the feet in it are Ships3D's.

const CATCH := 3.0
const RAISE := 0.62     # the oar comes up out of the sea...
const HUSH := 0.34      # ...stands still over him...
const FALL := 0.24      # ...and comes down
const OPEN := 2.1       # half the width of the cut
const TALL := 3.6       # the walls of water
const RACE := 30.0       # how fast the cut runs, m/s
const SUN_R := 5.6
const GOLD := Color(1.0, 0.66, 0.3)
const DAWN := {"back": Color(1.0, 0.72, 0.6), "amb": Color(1.0, 0.86, 0.84), "amb_e": 0.5,
	"fog": Color(1.0, 0.8, 0.7), "sun": Color(1.0, 0.84, 0.66), "sun_e": 1.15, "ring": Color(1.0, 0.78, 0.7)}

const SUN := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float k = 0.0;
varying float up;
void vertex() { up = VERTEX.y; }
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 c = mix(vec3(0.95, 0.1, 0.05), vec3(1.0, 0.42, 0.1), smoothstep(-0.9, 0.8, up));
	ALBEDO = mix(c * 1.25, vec3(1.0, 0.8, 0.45) * 1.5, smoothstep(0.7, 1.0, rim));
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

# a sheet of water that stands up as the cut passes and falls outward; UV = (metres along, height 0..1)
const WALL := "shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;
uniform float t = 0.0;        // seconds since the blow
uniform float run = 30.0;
uniform float tall = 3.6;
uniform float reach = 12.0;
uniform float side = 1.0;
uniform float seed = 0.0;
varying float v;
varying float s;
varying float age;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1,0)), f.x), mix(h2(i + vec2(0,1)), h2(i + vec2(1,1)), f.x), f.y); }
void vertex() {
	s = UV.x; v = UV.y;
	age = t - s / run;
	float up = smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.5, 1.15, age));
	float ends = smoothstep(0.0, 2.2, s) * smoothstep(reach, reach - 2.5, s);
	float lump = 0.72 + 0.4 * n(vec2(s * 0.55 + seed, age * 1.2)) + 0.22 * n(vec2(s * 1.9, seed + age * 2.0)) * v;
	float hh = tall * up * lump * mix(0.25, 1.0, ends);
	float out_ = 0.1 + v * v * (0.7 + age * 2.6) + max(0.0, age) * 0.7;
	VERTEX = vec3(side * out_ + side * 0.16 * sin(s * 1.7 + age * 5.0) * v, hh * (v - 0.25 * v * v * smoothstep(0.3, 1.1, age)), s);
	NORMAL = normalize(vec3(-side, 0.55 * v, 0.25 * cos(s * 1.7)));
}
void fragment() {
	float ragged = v + (n(vec2(s * 2.6, age * 4.0 + seed)) - 0.5) * 0.45 + (n(vec2(s * 7.0, v * 3.0 - age * 6.0)) - 0.5) * 0.2;
	float streak = n(vec2(s * 5.0, v * 2.2 - age * 5.0));
	float foam = max(smoothstep(0.7, 0.78, ragged), smoothstep(0.66, 0.72, streak) * 0.8);
	foam = max(foam, smoothstep(0.16, 0.06, v));
	vec3 c = mix(vec3(0.0, 0.26, 0.5), vec3(0.05, 0.6, 0.76), smoothstep(0.1, 0.8, v + streak * 0.25));
	ALBEDO = mix(c, vec3(1.0, 0.95, 0.9), foam) * 0.75;
	EMISSION = c * 0.25 + vec3(1.0, 0.45, 0.2) * smoothstep(0.5, 1.0, v) * 0.28;     // the low sun shines through the top
	ROUGHNESS = 0.25;
	if (age < 0.0 || age > 1.05 || ragged > 1.06 - 0.45 * smoothstep(0.55, 1.1, age)) discard;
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
	s._water()
	s.day_find()
	s._sun_up()
	who.cast(s.show_t + RAISE + HUSH + FALL + 0.45)
	who.play("guard", 1.0, 0.18)
	Sfx.play("sea_in")
	Sfx.play("gong")
	return s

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
			sea_m.set_shader_parameter("gone", clampf(clock / 0.9, 0.0, 1.0))
			if oar != null:
				oar.scale = Vector3.ONE * maxf(0.01, 1.0 - clock * 3.0)
			if clock > 1.3:
				queue_free()
	warm = move_toward(warm, 0.0 if phase == "leave" else 1.0, dt * (1.0 if phase != "leave" else 0.9))
	day(DAWN, warm)
	sun_ball.position.y = lerpf(-SUN_R - 0.3, 1.9, smoothstep(0.0, 1.0, warm))
	_wade(dt)

func _in(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	sea_m.set_shader_parameter("front", lerpf(-1.15, 1.25, k))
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
		plunge(pt, 1.2)
		if own:
			_splash(pt, 14)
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
		plunge(start + line * 0.9, 1.3)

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
		mi.mesh = _lathe(part[0], 14)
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
	sea_m.set_shader_parameter("split", Vector4(start.x, start.z, line.x, line.z))
	var far := length + 5.0
	for sd: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _sheet(far)
		var m := _mat("dawn_wall", WALL)
		m.set_shader_parameter("side", sd)
		m.set_shader_parameter("reach", far)
		m.set_shader_parameter("run", RACE)
		m.set_shader_parameter("tall", TALL if own else TALL * 0.8)
		m.set_shader_parameter("seed", randf() * 9.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-6, -1, -1), Vector3(12, 8, far + 2))
		add_child(mi)
		var right := Vector3(line.z, 0, -line.x)
		mi.global_position = start + right * sd * OPEN * 0.8 + Vector3(0, LEVEL - 0.05, 0)
		mi.global_basis = Basis(right, Vector3.UP, line)
		walls.append(m)
	# water thrown up all along the cut
	var n := 14 if Bits3D.lite else 34
	for i in n:
		var a := float(i) / n
		var sd := 1.0 if i % 2 == 0 else -1.0
		var out := Vector3(line.z, 0, -line.x) * sd
		_drop(start + line * (1.0 + a * length) + out * 0.7 + Vector3(0, LEVEL, 0), out * randf_range(2.5, 6.0) + line * 1.5 + Vector3(0, randf_range(5.0, 9.5), 0), randf_range(0.05, 0.13) * (1.0 if own else 0.6))
	Bits3D.dirt(world, pt, 22, 1.8)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _split() -> void:
	for m: ShaderMaterial in walls:
		m.set_shader_parameter("t", clock)
	var wide := OPEN * smoothstep(0.0, 0.14, clock) * (1.0 - smoothstep(1.1, 1.75, clock))
	sea_m.set_shader_parameter("open", Vector2(wide, clock * RACE))
	if oar != null and clock > 0.5:
		# the wood gives way
		for i in 5:
			_planks(start + line * (length * (0.2 + 0.18 * i)) + Vector3(0, 0.9, 0), 3, 0.55)
		Sfx.play("ship_crash")
		oar.queue_free()
		oar = null
	if wide <= 0.0 and clock > 1.7:
		plunge(pt + line * 1.2, 1.2)
		Sfx.play("sea_out")
		go("leave")

func wet(p: Vector3) -> bool:
	if phase == "split" and clock < 1.6:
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
