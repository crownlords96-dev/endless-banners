class_name Tide3D
extends Ult3D
## Wenwu's ultimate, "Unseen Tide". It makes no noise: the light goes, black water runs out from
## his feet over the sand and lies still like ink. Something pale cuts through it, the edge of a
## sword, draws its rings round the opponent, closer, and is gone. Then the whole sword stands
## up out of the water under him, as tall as a tower; the ink runs off it, and it sinks again.
## The sword is the one Yahya drew for him: long steel, golden cloud for a guard.

const CATCH := 2.9
const HUNT := 0.72       # the edge circles him...
const HUSH := 0.3        # ...is gone, and the water lies still...
const RISE := 0.12       # ...and it is there
const STAND := 1.0
const SINK := 0.45
const WIDE := 7.0        # the water
const LONG := 7.6
const OUT := 0.765       # how much of it comes out: to under the guard
const FAT := 1.75
const PALE := Color(0.66, 0.84, 1.0)
const DUSK := {"back": Color(0.02, 0.025, 0.04), "amb": Color(0.52, 0.6, 0.72), "amb_e": 0.34,
	"fog": Color(0.07, 0.09, 0.12), "sun": Color(0.74, 0.85, 1.0), "sun_e": 0.46, "ring": Color(0.1, 0.12, 0.17)}

const INK := "shader_type spatial;
render_mode cull_disabled;
uniform float spread = 0.0;     // how far it has run, metres
uniform vec2 from_at;
uniform vec3 stir;              // where something moves it, and how much
uniform float since = 9.0;      // seconds since the sword broke out
uniform vec2 broke;
varying vec3 w;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
float waves(vec2 p) {
	float a = 0.0;
	float d = distance(p, stir.xy);
	a += sin(d * 9.0 - TIME * 16.0) * stir.z * exp(-d * 1.1);
	float e = distance(p, broke);
	a += sin(e * 6.0 - since * 17.0) * exp(-since * 1.7) * smoothstep(since * 8.0 + 0.4, since * 8.0 - 0.8, e) * 1.6;
	a += (n(p * 1.1 + TIME * 0.12) - 0.5) * 0.35;
	return a;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float ang = atan(p.y - from_at.y, p.x - from_at.x);
	float rag = (n(vec2(ang * 2.2 + 9.0, 1.0)) - 0.5) * 1.3 + (n(p * 2.6) - 0.5) * 0.7;
	float d = distance(p, from_at) + rag;
	if (d > spread) discard;
	float a = waves(p);
	float ax = waves(p + vec2(0.06, 0.0)) - a;
	float ay = waves(p + vec2(0.0, 0.06)) - a;
	vec3 up = normalize(vec3(-ax * 2.2, 1.0, -ay * 2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	// what it mirrors: a pale band of sky low down, a cold light, and slow threads on its skin
	vec3 look = normalize(w - CAMERA_POSITION_WORLD);
	vec3 r = reflect(look, normalize(vec3(-ax * 3.5, 1.0, -ay * 3.5)));
	float sky = pow(1.0 - clamp(r.y, 0.0, 1.0), 3.5);
	float cold = pow(clamp(dot(r, normalize(vec3(0.25, 0.42, -0.87))), 0.0, 1.0), 26.0) + pow(clamp(dot(r, normalize(vec3(-0.3, 0.42, 0.85))), 0.0, 1.0), 26.0);
	vec2 q = p * 0.9 + vec2(n(p * 0.7 + TIME * 0.15), n(p * 0.7 + 7.0 - TIME * 0.13)) * 2.2;
	float thread = smoothstep(0.045, 0.0, abs(n(q) - 0.5)) * 0.6 + smoothstep(0.03, 0.0, abs(n(q * 1.9 + 3.0) - 0.5)) * 0.35;
	float crest = smoothstep(0.42, 0.75, a);
	float lip = smoothstep(0.3, 0.0, spread - d);
	ALBEDO = vec3(0.012, 0.018, 0.032);
	ROUGHNESS = 0.16;
	SPECULAR = 0.7;
	EMISSION = vec3(0.012, 0.02, 0.036) + vec3(0.2, 0.3, 0.42) * (sky * 0.34 + cold * 0.5 + thread * 0.3 + crest * 0.9 + lip * 0.5);
}"
# COLOR the paint; "ink" 1 = black from top to bottom, then it runs off
const STEEL := "shader_type spatial;
render_mode cull_disabled;
uniform float ink = 1.0;
varying vec3 p;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.86 + 0.28 * n(vec2(p.x * 9.0, p.y * 14.0)));
	float run = -p.y * 1.25 + (n(vec2(p.x * 60.0 + p.z * 40.0, p.y * 3.0)) - 0.5) * 0.45;   // it clings in streaks
	float black = smoothstep(0.02, 0.0, (1.0 - ink) * 1.5 - run);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float gleam = smoothstep(0.03, 0.0, abs(fract(-p.y * 0.9 + p.x * 1.6 - TIME * 0.8) - 0.5)) * (1.0 - black);
	ALBEDO = mix(c, vec3(0.01, 0.014, 0.024), black);
	METALLIC = 0.35 * (1.0 - black);
	ROUGHNESS = mix(0.3, 0.12, black);
	EMISSION = c * 0.34 * (1.0 - black) + vec3(0.72, 0.84, 1.0) * (rim * 0.4 + gleam * 0.5);
	float near = smoothstep(2.6, 1.3, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"
const DROP := "shader_type spatial;
uniform float up = 0.0;
void vertex() {
	float t = TIME * 3.0 + INSTANCE_CUSTOM.x * 30.0;
	VERTEX.x += sin(t + UV.y * 5.0) * 0.07 * UV.y;
	VERTEX.xz *= 0.8 + 0.25 * sin(UV.y * 9.0 + INSTANCE_CUSTOM.x * 20.0);
	VERTEX *= vec3(1.0, up, 1.0) * smoothstep(0.0, 0.15, up);
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = vec3(0.01, 0.014, 0.026);
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
	EMISSION = vec3(0.4, 0.56, 0.74) * (rim * 0.75 + 0.03);
}"

static var _sword: ArrayMesh
static var _bead: SphereMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var ink: ShaderMaterial
var steel: ShaderMaterial
var drop_m: ShaderMaterial
var sea: MeshInstance3D
var sword: Node3D
var crown: MultiMeshInstance3D
var away := Vector3.FORWARD
var spot := Vector3.ZERO
var lean := Basis.IDENTITY
var turn := 0.0
var spread := 0.0
var since := 9.0

static func flow(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Tide3D:
	var s := Tide3D.new()
	s.tint = PALE
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + HUNT + HUSH + RISE + 0.35)
	who.play("guard", 1.0, 0.18)
	Sfx.play("tide_flow")
	return s

func _process(dt: float) -> void:
	clock += dt
	since += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "hunt", "hush"]:
		unmark()
		sword.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"hunt":
			_hunt()
		"hush":
			mark(pt, CATCH, 1.0)
			ink.set_shader_parameter("stir", Vector3(pt.x, pt.z, 0.0))
			if clock >= HUSH:
				_break_out()
				go("rise")
		"rise":
			var k := clampf(clock / RISE, 0.0, 1.0)
			_up(lerpf(-0.02, OUT + 0.05, 1.0 - pow(1.0 - k, 2.0)))
			if k >= 1.0:
				go("stand")
		"stand":
			var k := clampf(clock / 0.18, 0.0, 1.0)
			_up(OUT + 0.05 * (1.0 - k))
			steel.set_shader_parameter("ink", 1.0 - smoothstep(0.05, 0.7, clock))
			if clock >= STAND:
				go("sink")
				Sfx.play("tide_sink")
		"sink":
			var k := clampf(clock / SINK, 0.0, 1.0)
			_up(OUT * (1.0 - k * k) - 0.03 * k)
			ink.set_shader_parameter("stir", Vector3(spot.x, spot.z, 0.7 * (1.0 - k)))
			if k >= 1.0:
				sword.visible = false
				go("leave")
		"leave":
			spread = maxf(0.0, spread - dt * 9.0)
			ink.set_shader_parameter("spread", spread - 0.9)
			if clock > 1.4:
				queue_free()
	if since < 2.0:
		drop_m.set_shader_parameter("up", sin(clampf(since / 0.62, 0.0, 1.0) * PI) if since < 0.62 else 0.0)
	ink.set_shader_parameter("since", since)
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	else:
		dark = move_toward(dark, 0.0, dt * 1.1)
	day(DUSK, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	var me := at_me()
	if clock <= dt * 1.5:
		sea.global_position = Vector3(me.x, 0.045, me.z)
		ink.set_shader_parameter("from_at", Vector2(me.x, me.z))
	var at := sea.global_position
	spread = (Vector2(pt.x - at.x, pt.z - at.z).length() + 4.2) * smoothstep(0.0, 1.0, k)
	ink.set_shader_parameter("spread", spread)
	ink.set_shader_parameter("stir", Vector3(at.x, at.z, 0.45 * (1.0 - k)))
	if k >= 1.0 and fixed:
		away = pt - at_me() if own else at_me() - pt
		away = away.normalized() if away.length() > 0.3 else f.forward()
		turn = atan2(-away.z, -away.x)
		sword.visible = true
		go("hunt")
		Sfx.play("tide_edge")

## Only its point is over the water; it runs round him and in, and goes under behind him.
func _hunt() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / HUNT, 0.0, 1.0)
	var a := turn + TAU * 1.05 * k + 0.4
	var r := lerpf(2.7, 1.3, k)
	var at := pt + Vector3(cos(a), 0, sin(a)) * r
	var on := Vector3(-sin(a), 0, cos(a))
	var high := 0.2 * smoothstep(0.0, 0.2, k) * smoothstep(1.0, 0.82, k)
	# the flat of the blade lies along its way, it leans back like a fin
	var y := (Vector3.UP - on * 0.35).normalized()
	var z := on.cross(y).normalized()
	sword.global_transform = Transform3D(Basis(y.cross(z), y, z) * Basis.from_scale(Vector3(FAT, 1, FAT) * LONG), at + y * high * LONG)
	steel.set_shader_parameter("ink", 0.0)
	ink.set_shader_parameter("stir", Vector3(at.x, at.z, smoothstep(0.0, 0.2, k) * 1.25 * smoothstep(1.0, 0.9, k)))
	if k >= 1.0:
		go("hush")
		sword.visible = false

func _break_out() -> void:
	unmark()
	spot = pt + away * (1.0 if own else minf(1.3, pt.distance_to(at_me()) * 0.4))
	if spot.length() > 10.5:
		spot = spot.normalized() * 10.5
	var side := away.cross(Vector3.UP)
	var y := (Vector3.UP + side * 0.14 - away * 0.06).normalized()
	var x := (side - y * side.dot(y)).normalized()      # its flat to who looks
	lean = Basis(x, y, x.cross(y))
	sword.visible = true
	steel.set_shader_parameter("ink", 1.0)
	_up(-0.02)
	crown.global_position = spot + Vector3(0, -0.1, 0)
	since = 0.0
	ink.set_shader_parameter("broke", Vector2(spot.x, spot.z))
	f.cur = ""
	f.play("heavy", 2.0, 0.05)
	Sfx.play("tide_rise")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.0)
	Bits3D.flash(world, spot + Vector3(0, 1.5, 0), PALE, 5.0, 0.4)
	Bits3D.ring(world, spot + Vector3(0, 0.1, 0), PALE, CATCH * 1.5, 0.5)
	var n := 12 if Bits3D.lite else 30
	for i in n:
		var a := TAU * i / n + randf() * 0.2
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-away) > 0.5:
			o = -o
		_fling(_bead, drop_m2(), spot + o * 0.6, o * randf_range(1.5, 5.0) + Vector3(0, randf_range(4.0, 9.5), 0), randf_range(0.07, 0.19))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _up(part: float) -> void:
	sword.global_transform = Transform3D(lean * Basis.from_scale(Vector3(FAT, 1, FAT) * LONG), spot + lean.y * part * LONG)

func _exit_tree() -> void:
	day(DUSK, 0.0)

# ---- what it is made of

static var _bead_m: StandardMaterial3D
static func drop_m2() -> StandardMaterial3D:
	if _bead_m == null:
		_bead_m = StandardMaterial3D.new()
		_bead_m.albedo_color = Color(0.05, 0.07, 0.11)
		_bead_m.roughness = 0.08
		_bead_m.metallic = 0.3
		_bead_m.emission_enabled = true
		_bead_m.emission = Color(0.03, 0.045, 0.07)
		_bead_m.rim_enabled = true
		_bead_m.rim = 0.8
	return _bead_m

func _make() -> void:
	if _sword == null:
		_sword = _forge()
		_bead = SphereMesh.new()
		_bead.radius = 1.0
		_bead.height = 2.4
		_bead.radial_segments = 10
		_bead.rings = 5
	ink = Ships3D._mat("wenwu_ink", INK)
	steel = Ships3D._mat("wenwu_steel", STEEL)
	drop_m = Ships3D._mat("wenwu_drop", DROP)
	sea = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(30, 30)
	sea.mesh = q
	sea.material_override = ink
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	sword = Node3D.new()
	sword.visible = false
	add_child(sword)
	var b := MeshInstance3D.new()
	b.mesh = _sword
	b.material_override = steel
	sword.add_child(b)
	# the crown of water it throws up
	var n := 12 if Bits3D.lite else 20
	crown = Blaze3D.many(self, Blaze3D.tongue(), drop_m, n)
	crown.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 7, 10))
	for i in n:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0, sin(a))
		var in_ := i % 2 == 0
		var up := (Vector3.UP + o * (0.3 if in_ else 0.85)).normalized()
		var x := up.cross(Vector3(-o.z, 0, o.x)).normalized()
		var w := randf_range(0.45, 0.7)
		crown.multimesh.set_instance_transform(i, Transform3D(Basis(x * w, up * (randf_range(2.2, 3.4) if in_ else randf_range(1.2, 2.0)), x.cross(up) * w), o * (0.55 if in_ else 1.0)))
		crown.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0))

## The sword, 1 long, its point at 0 and the rest under it.
static func _forge() -> ArrayMesh:
	var blade := Color(0.9, 0.89, 0.87)
	var dim := Color(0.66, 0.665, 0.68)
	var gold := Color(0.97, 0.78, 0.36)
	var dull := Color(0.82, 0.6, 0.24)
	var grip := Color(0.17, 0.17, 0.18)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# the blade: a ridge down its middle, edges ground thinner
	var rows := [[0.0, 0.0, 0.0], [0.072, 0.0275, 0.008], [0.4, 0.0315, 0.0095], [0.705, 0.0355, 0.011]]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for s: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var col := blade if s * z > 0.0 else dim
				var at := func(r: Array, x: float, t: float) -> Vector3: return Vector3(float(r[1]) * x * s, -float(r[0]), float(r[2]) * t * z)
				Storm3D._quad(st, Color(0.33, 0.35, 0.39), at.call(a, 0.0, 0.5), at.call(b, 0.0, 0.5), at.call(b, 0.17, 0.95), at.call(a, 0.17, 0.95))
				Storm3D._quad(st, col, at.call(a, 0.17, 0.95), at.call(b, 0.17, 0.95), at.call(b, 0.72, 0.62), at.call(a, 0.72, 0.62))
				Storm3D._quad(st, Color(1.0, 1.0, 1.0), at.call(a, 0.72, 0.62), at.call(b, 0.72, 0.62), at.call(b, 1.0, 0.0), at.call(a, 1.0, 0.0))
	# the cloud: round lumps side by side
	st.set_smooth_group(1)
	for l: Array in [[0.0, -0.725, 0.042, 0.04], [0.036, -0.728, 0.032, 0.03], [-0.036, -0.728, 0.032, 0.03], [0.062, -0.735, 0.0235, 0.022], [-0.062, -0.735, 0.0235, 0.022],
			[0.022, -0.752, 0.03, 0.022], [-0.022, -0.752, 0.03, 0.022]]:
		var mid := Vector3(l[0], l[1], 0)
		for i in 14:
			var a := TAU * i / 14.0
			var b := TAU * (i + 1) / 14.0
			for z: float in [-1.0, 1.0]:
				for k in 4:
					var at := func(t: float, e: float) -> Vector3: return mid + Vector3(cos(t) * float(l[2]) * cos(e), sin(t) * float(l[3]) * cos(e), 0.026 * sin(e) * z)
					var e := PI * 0.5 * k / 4.0
					var g := PI * 0.5 * (k + 1) / 4.0
					Storm3D._quad(st, dull if k == 0 else gold, at.call(a, e), at.call(b, e), at.call(b, g), at.call(a, g))
	Hammer3D._turned(st, [[-0.765, 0.026, 0, gold], [-0.78, 0.026, 0, grip], [-0.781, 0.022, 0, grip], [-0.915, 0.022, 0, gold], [-0.916, 0.026, 0, gold], [-0.93, 0.03, 0, gold],
		[-0.95, 0.037, 0, gold], [-0.975, 0.034, 0, gold], [-1.0, 0.0, 0, gold]], func(y: float, r: Vector2, _l: float) -> Vector3: return Vector3(r.x, y, r.y))
	st.generate_normals()
	return st.commit()
