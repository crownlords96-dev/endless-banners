class_name Thunder3D
extends Ult3D
## Hwang Jin's ultimate, "Heaven-Shaking Thunder": the iron ball with a slow fuse that the
## Koreans threw from their walls. The besiegers came close to look at the thing that lay there
## and hissed. Here a huge one falls behind the opponent, lies there, its fuse runs down, the
## iron begins to glow and beat faster and faster, and it bursts into iron and fire.

const CATCH := 3.0
const FALL := 0.4       # down out of the sky...
const HISS := 0.72      # ...it lies and hisses...
const FIRE := 0.75      # ...and this long the fire stands
const SIZE := 1.1
const OFF := 2.0       # from his feet to the middle of the ball
const TURNS := 2.6      # of the fuse
const EMBER := Color(1.0, 0.5, 0.16)
const SMOKY := {"back": Color(0.07, 0.1, 0.14), "amb": Color(0.55, 0.64, 0.72), "amb_e": 0.44,
	"fog": Color(0.24, 0.27, 0.32), "sun": Color(0.86, 0.9, 1.0), "sun_e": 0.55, "ring": Color(0.25, 0.3, 0.37)}

# cast iron: pits, rust, the seam of the mould; the heat comes up through the cracks
const IRON := "shader_type spatial;
uniform float heat = 0.0;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; }
void fragment() {
	float pit = smoothstep(0.62, 0.72, n(p * 11.0));
	float rust = smoothstep(0.5, 0.72, n(p * 3.1 + 4.0));
	vec3 c = mix(vec3(0.17, 0.17, 0.19), vec3(0.36, 0.2, 0.12), rust * 0.75);
	c *= (1.0 - pit * 0.45) * (0.8 + 0.4 * n(p * 24.0));
	float line = abs(n(p * 2.4 + 2.0) - 0.5);
	float crack = smoothstep(0.05, 0.0, line);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	METALLIC = 0.25;
	ROUGHNESS = 0.5;
	EMISSION = vec3(0.5, 0.62, 0.8) * rim * 0.35
		+ vec3(1.0, 0.3, 0.04) * heat * (crack * 2.2 + smoothstep(0.22, 0.0, line) * 0.5 + 0.14);
	float near = smoothstep(1.9, 1.0, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

# the cord, UV.x from the ball to its end: what is burnt is gone, the end glows
const CORD := "shader_type spatial;
render_mode cull_disabled;
uniform float left = 1.0;
void fragment() {
	if (UV.x > left) discard;
	float twist = step(0.5, fract(UV.x * 46.0 + UV.y * 2.0));
	float end = smoothstep(0.09, 0.0, left - UV.x);
	ALBEDO = mix(vec3(0.72, 0.57, 0.36), vec3(0.5, 0.37, 0.21), twist);
	ROUGHNESS = 0.95;
	EMISSION = vec3(1.0, 0.45, 0.1) * end * 2.5;
}"

# a ball of fire that swells, boils, is eaten from inside and ends as smoke
const BLAST := "shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float k = 0.0;
varying vec3 q;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	vec3 w = VERTEX * 2.2 + MODEL_MATRIX[3].xyz;
	q = w;
	VERTEX *= 0.72 + 0.34 * n3(w - vec3(0.0, k * 2.5, 0.0)) + 0.34 * abs(n3(w * 2.1 + 9.0 - vec3(0.0, k * 3.5, 0.0)) * 2.0 - 1.0);
}
void fragment() {
	float a = n3(q * 1.3 - vec3(0.0, k * 3.0, 0.0)) * 0.6 + n3(q * 3.1 + 5.0 - vec3(0.0, k * 4.0, 0.0)) * 0.4;
	float hot = a * 1.2 + 0.55 - k * 1.25;
	if (a < (k - 0.42) * 1.5) discard;
	vec3 c = mix(vec3(0.1, 0.08, 0.08), vec3(0.3, 0.2, 0.17), smoothstep(0.1, 0.3, hot));
	c = mix(c, vec3(0.82, 0.14, 0.02), smoothstep(0.32, 0.4, hot));
	c = mix(c, vec3(1.0, 0.42, 0.04), smoothstep(0.5, 0.58, hot));
	c = mix(c, vec3(1.0, 0.76, 0.24), smoothstep(0.74, 0.82, hot));
	c = mix(c, vec3(1.0, 0.95, 0.72), smoothstep(1.0, 1.1, hot));
	ALBEDO = c;
}"

static var _ball: ArrayMesh
static var _cord: ArrayMesh
static var _shard: ArrayMesh
static var _spark: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var iron: ShaderMaterial
var cord: ShaderMaterial
var bomb: Node3D
var spark: MeshInstance3D
var fires: Array = []           # [the ball of fire, where from, where to, how big, when]
var big := 1.0
var spit := 0.0

static func throw_down(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Thunder3D:
	var s := Thunder3D.new()
	s.tint = EMBER
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.iron = Ships3D._mat("hwang_iron", IRON)
	s.cord = Ships3D._mat("hwang_cord", CORD)
	s._cast_iron()
	who.cast(s.show_t + FALL + HISS + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "fall", "hiss"]:
		unmark()
		bomb.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"fall":
			_fall()
		"hiss":
			_hiss(dt)
		"leave":
			_burn()
			if clock > 1.6:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.7:
		dark = move_toward(dark, 0.0, dt * 1.4)
	day(SMOKY, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
				# it lies on the far side of him for who looks: both see all of it
				var d := at_me() - pt
				var face := atan2(d.x, d.z) if d.length() > 0.3 else f.holder.global_rotation.y
				if not own:
					face += PI
				bomb.rotation.y = face
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("fall")
		bomb.visible = true
		f.cur = ""
		f.play("skill1", 1.2, 0.1)
		Sfx.play("thunder_fall")

func _lie() -> Vector3:
	return pt + Vector3(0.95, 0, -OFF).rotated(Vector3.UP, bomb.rotation.y)

func _cast_iron() -> void:
	big = SIZE * (1.45 if own else 1.1)
	if _ball == null:
		# a round belly, the seam round it, a neck with a square lid
		var prof: Array = [[0.0, 0.0]]
		for i in range(1, 15):
			var a := PI * i / 15.4
			var r := sin(a)
			if i in [7, 8]:
				r += 0.06
			prof.append([r, 0.93 - 0.93 * cos(a)])
		prof.append_array([[0.3, 1.84], [0.3, 1.98], [0.0, 1.98]])
		_ball = Ships3D._lathe(prof, 26)
		_cord = _rope()
		_shard = _plate()
		_spark = Crescent3D._star(6, 1.0, 0.36, 0.4)
	bomb = Node3D.new()
	add_child(bomb)
	bomb.visible = false
	var tilt := Node3D.new()
	bomb.add_child(tilt)
	tilt.scale = Vector3.ONE * big
	var b := MeshInstance3D.new()
	b.mesh = _ball
	b.material_override = iron
	tilt.add_child(b)
	var lid := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.52, 0.12, 0.52)
	lid.mesh = bx
	lid.material_override = iron
	lid.position.y = 1.96
	tilt.add_child(lid)
	var c := MeshInstance3D.new()
	c.mesh = _cord
	c.material_override = cord
	c.position.y = 2.0
	tilt.add_child(c)
	cord.set_shader_parameter("left", 1.0)
	iron.set_shader_parameter("heat", 0.0)
	spark = MeshInstance3D.new()
	spark.mesh = _spark
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.88, 0.55)
	spark.material_override = m
	tilt.add_child(spark)

## The fuse: wound up over the lid like a spring, wide below, its end standing up.
static func _wind(t: float) -> Vector3:
	var a := TAU * TURNS * t
	var r := lerpf(0.34, 0.16, t) * smoothstep(0.0, 0.1, t)
	return Vector3(cos(a) * r, t * 0.95, sin(a) * r)

static func _rope() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 54
	for i in n + 1:
		var t := float(i) / n
		var on := (_wind(minf(t + 0.01, 1.0)) - _wind(maxf(t - 0.01, 0.0))).normalized()
		var side := on.cross(Vector3.UP).normalized()
		var up := side.cross(on)
		for s in 7:
			var a := TAU * s / 6.0
			var o := side * cos(a) + up * sin(a)
			st.set_normal(o)
			st.set_uv(Vector2(t, s / 6.0))
			st.add_vertex(_wind(t) + o * 0.055)
	for i in n:
		for s in 6:
			var a := i * 7 + s
			for v: int in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
				st.add_index(v)
	return st.commit()

## A piece of the burst shell: bent, thick, with broken edges.
static func _plate() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rim := [[-0.5, -0.34], [-0.1, -0.52], [0.42, -0.3], [0.55, 0.16], [0.12, 0.5], [-0.38, 0.36]]
	var at := func(p: Array, r: float) -> Vector3:
		return Vector3(p[0], sqrt(maxf(0.0, 1.0 - p[0] * p[0] - p[1] * p[1])), p[1]) * r - Vector3(0, 0.85, 0)
	var n := rim.size()
	for i in n:
		var a: Array = rim[i]
		var b: Array = rim[(i + 1) % n]
		for v: Vector3 in [at.call([0.0, 0.0], 1.0), at.call(a, 1.0), at.call(b, 1.0), at.call([0.0, 0.0], 0.8), at.call(b, 0.8), at.call(a, 0.8),
				at.call(a, 1.0), at.call(a, 0.8), at.call(b, 0.8), at.call(a, 1.0), at.call(b, 0.8), at.call(b, 1.0)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	var tilt: Node3D = bomb.get_child(0)
	bomb.global_position = _lie() + Vector3(0, 12.0 * (1.0 - k * k), 0)
	tilt.rotation = Vector3(-1.1 * (1.0 - k), 0, 2.4 * (1.0 - k))
	spark.position = Vector3(0, 2.0, 0) + _wind(1.0)
	spark.scale = Vector3.ONE * 0.16
	if k >= 1.0:
		go("hiss")
		Sfx.play("thunder_land")
		Sfx.play("thunder_hiss")
		war.shake = maxf(war.shake, 0.65)
		for i in 7:
			var a := TAU * i / 7.0
			Bits3D.dirt(world, _lie() + Vector3(cos(a), 0, sin(a)) * big, 11, 1.7)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))

func _hiss(dt: float) -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / HISS, 0.0, 1.0)
	var tilt: Node3D = bomb.get_child(0)
	# it rocks to rest, then trembles
	var rest := 1.0 - smoothstep(0.0, 0.55, k)
	tilt.rotation = Vector3(0.1 * sin(clock * 15.0) * rest, 0, 0.17 * cos(clock * 13.0) * rest - 0.1)
	bomb.global_position = _lie() + Vector3(sin(clock * 97.0), 0.0, cos(clock * 83.0)) * 0.03 * k * k - Vector3(0, 0.12 * big, 0)
	var left := 1.0 - k
	cord.set_shader_parameter("left", left)
	spark.position = Vector3(0, 2.0, 0) + _wind(left)
	spark.rotation = Vector3(clock * 21.0, clock * 17.0, clock * 25.0)
	spark.scale = Vector3.ONE * (0.2 + 0.07 * sin(clock * 60.0))
	# the beat of it: three, four, faster and faster
	var beat := pow(0.5 + 0.5 * sin(TAU * (1.2 * k + 3.4 * k * k * k) - PI * 0.5), 2.0)
	iron.set_shader_parameter("heat", k * (0.35 + 0.65 * beat) + smoothstep(0.86, 1.0, k) * 1.4)
	tilt.scale = Vector3.ONE * big * (1.0 + 0.035 * beat * k + 0.1 * smoothstep(0.86, 1.0, k))
	spit -= dt
	if spit <= 0.0:
		spit = 0.07
		Bits3D.sparks(world, spark.global_position, Vector3.UP, Color(1.0, 0.75, 0.35), 5, 3.0)
	if k >= 1.0:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("thunder_burst")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.1)
	f.cur = ""
	f.play("heavy", 2.0, 0.05)
	f.anim.seek(0.42, true)
	var at := _lie()
	var mid := at + Vector3(0, big, 0)
	Bits3D.flash(world, mid + Vector3(0, 0.6, 0), EMBER, 9.0, 0.5)
	Bits3D.sparks(world, mid, Vector3.UP, Color(1.0, 0.8, 0.4), 28, 10.0)
	Bits3D.ring(world, at + Vector3(0, 0.08, 0), EMBER, CATCH * 1.5, 0.45)
	for i in 6:
		var a := TAU * i / 6.0
		Bits3D.dirt(world, at + Vector3(cos(a), 0.1, sin(a)) * big, 12, 2.6)
	# the fire: one great ball and smaller ones that roll out of it and climb
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24 if Bits3D.lite else 40
	sm.rings = 13 if Bits3D.lite else 22
	for i in (4 if Bits3D.lite else 7):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: ShaderMaterial = Ships3D._mat("hwang_blast", BLAST).duplicate()
		mi.material_override = m
		add_child(mi)
		mi.visible = false
		var a := TAU * i / 6.0 + 0.4
		var o := Vector3(cos(a), 0, sin(a))
		if i == 0:
			fires.append([mi, mid, mid + Vector3(0, 1.1, 0), 1.75 * big, 0.0])
		else:
			fires.append([mi, mid + o * 0.4, mid + o * randf_range(1.1, 1.6) * big + Vector3(0, randf_range(0.0, 1.9), 0), randf_range(0.7, 1.05) * big, 0.025 * i])
	var bits := Ships3D._mat("hwang_bits", IRON)
	bits.set_shader_parameter("heat", 1.3)
	create_tween().tween_property(bits, "shader_parameter/heat", 0.0, 1.1)
	for i in (9 if Bits3D.lite else 18):
		var a := TAU * i / 18.0 + randf() * 0.3
		var o := Vector3(cos(a), 0, sin(a))
		_fling(_shard, bits, mid + o * 0.7, o * randf_range(2.5, 7.0) + Vector3(0, randf_range(3.0, 8.0), 0), randf_range(0.35, 0.8))
	bomb.visible = false
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _burn() -> void:
	for g: Array in fires:
		var k := clampf((clock - float(g[4])) / FIRE, 0.0, 1.0)
		var mi: MeshInstance3D = g[0]
		mi.visible = k > 0.0 and k < 1.0
		var out := 1.0 - pow(1.0 - k, 3.0)
		mi.global_position = (g[1] as Vector3).lerp(g[2], out)
		mi.scale = Vector3.ONE * float(g[3]) * lerpf(0.35, 1.0, minf(1.0, out * 1.15))
		(mi.material_override as ShaderMaterial).set_shader_parameter("k", k)

func _exit_tree() -> void:
	day(SMOKY, 0.0)
