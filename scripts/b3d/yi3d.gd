class_name Yi3D
extends Ult3D
## Jing Ke's second ultimate, "Cold Wind of the Yi": "The wind howls, the water of the Yi is
## cold", he sang when he left. The river comes through the ring and freezes under the
## opponent, and the wind carries a stream of daggers round it ("cut"). Then they all turn
## their points inward, and ice and steel meet in the middle ("mult", "down").

const CATCH := 3.0
const BLOW := 1.15      # the stream circles, tighter and tighter
const HUSH := 0.32      # every point turns in
const DART := 0.16
const WIDE := 7.0       # the river's bed
const LONG := 17.0
const MANY := 42
const COLD := Color(0.55, 0.88, 1.0)
const DAWN := {"back": Color(0.16, 0.25, 0.36), "amb": Color(0.6, 0.78, 1.0), "amb_e": 0.5,
	"fog": Color(0.45, 0.6, 0.74), "sun": Color(0.78, 0.9, 1.0), "sun_e": 0.7, "ring": Color(0.42, 0.56, 0.7)}

# the river: dark running water that turns to cracked ice from the middle out
const RIVER := "shader_type spatial;
uniform float come = 0.0;      // the water runs in
uniform float ice = 0.0;       // metres of ice round the middle
uniform float gone = 0.0;
varying vec2 q;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec2 cell(vec2 v) { // distance to the nearest crack between plates of ice, and the plate's shade
	vec2 i = floor(v); float a = 9.0; float b = 9.0; float s = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = i + vec2(float(x), float(y));
		float d = length(c + vec2(h(c), h(c + 5.0)) - v);
		if (d < a) { b = a; a = d; s = h(c + 9.0); } else if (d < b) b = d; }
	return vec2(b - a, s); }
void vertex() { q = VERTEX.xz; }
void fragment() {
	float bank = 3.5 * (1.0 - 0.4 * n(vec2(q.x * 0.55, q.y > 0.0 ? 3.0 : 31.0)) - 0.14 * n(vec2(q.x * 2.3, 9.0)));
	float in_ = bank - abs(q.y);
	float run = (come * 2.2 - 1.1) * 8.5 + 1.2 * n(vec2(q.y * 1.4, TIME * 2.0));
	if (in_ < 0.0 || q.x > run || abs(q.x) > 8.1 - n(vec2(q.y * 1.5, 1.0))) discard;
	if (gone > 0.0 && n(q * 1.7) * 0.75 + n(q * 7.0) * 0.25 < gone) discard;
	float w = n(vec2(q.x * 1.1 - TIME * 4.2, q.y * 3.0)) * 0.6 + n(vec2(q.x * 2.6 - TIME * 6.0, q.y * 6.0)) * 0.4;
	vec3 water = mix(vec3(0.03, 0.1, 0.19), vec3(0.16, 0.36, 0.5), smoothstep(0.35, 0.75, w));
	water = mix(water, vec3(0.75, 0.9, 1.0), smoothstep(0.72, 0.8, w) * 0.8 + smoothstep(0.3, 0.05, in_) * 0.5);
	vec2 c = cell(q * 0.85);
	vec3 frozen = mix(vec3(0.5, 0.74, 0.88), vec3(0.84, 0.94, 1.0), c.y * 0.7 + 0.3 * n(q * 5.0));
	frozen = mix(vec3(0.16, 0.38, 0.55), frozen, smoothstep(0.02, 0.1, c.x));
	float edge = ice + 0.9 * n(q * 1.6) - 0.45 - length(q);
	float k = smoothstep(0.0, 0.12, edge) * step(0.01, ice);
	ALBEDO = mix(water, frozen * 0.72, k);
	ROUGHNESS = mix(0.15, 0.3, k);
	METALLIC = 0.1;
	EMISSION = ALBEDO * 0.16 + vec3(0.6, 0.9, 1.0) * smoothstep(0.45, 0.0, abs(edge)) * step(0.01, ice) * 0.7;
}"

# the wind itself: thin bands of white that run along a ribbon
const WIND := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float show = 0.0;
varying vec2 w;
void vertex() { w = UV; }
void fragment() {
	// three threads on every band, each with its own length and pace
	float row = floor(w.y * 3.0);
	float head = fract(w.x * 1.4 - TIME * (1.3 + 0.35 * row) + row * 0.37);
	float thin = abs(fract(w.y * 3.0) - 0.5) * 2.0;
	float run = smoothstep(0.35, 0.9, head) * smoothstep(1.0, 0.96, head) * 0.55;
	float dots = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	// not across the eyes of the one who stands in it
	float near = smoothstep(4.2, 2.6, length(VERTEX));
	if (thin > run * show || run * show * (1.0 - near) <= dots * 0.5) discard;
	ALBEDO = mix(vec3(0.5, 0.8, 0.96), vec3(0.95, 1.0, 1.0), run);
}"

const ICE := "shader_type spatial;
uniform float gone = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	float side = 0.5 + 0.5 * NORMAL.y;
	vec3 c = mix(vec3(0.22, 0.5, 0.72), vec3(0.86, 0.96, 1.0), clamp(side * 0.6 + p.y * 0.4, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.18;
	EMISSION = vec3(0.45, 0.8, 1.0) * (rim * 0.7 + 0.12);
	float near = smoothstep(3.0, 1.4, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

static var _ribbon: Array = []
static var _spike: ArrayMesh
var pt := Vector3.ZERO
var way := Vector3.FORWARD
var fixed := false
var dark := 0.0
var river: MeshInstance3D
var water: ShaderMaterial
var wind: ShaderMaterial
var bands: Array = []
var knives: MultiMeshInstance3D
var seat: Array = []          # every knife's own place in the stream: [lag, high, wide, size]
var spikes: Array = []
var nicked := false
var thrown := false

static func howl(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Yi3D:
	var s := Yi3D.new()
	s.tint = COLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + BLOW + HUSH + DART + 0.35)
	who.play("guard", 1.0, 0.18)
	Sfx.play("yi_wind")
	return s

func _make() -> void:
	water = Ships3D._mat("yi_river", RIVER)
	river = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(LONG, WIDE)
	river.mesh = pm
	river.material_override = water
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river.visible = false
	add_child(river)
	wind = Ships3D._mat("yi_wind", WIND)
	if _ribbon.is_empty():
		for i in 3:
			_ribbon.append(_band(1.1 + 0.25 * i, 0.16 + 0.05 * i, 0.5 + 0.3 * i))
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = _ribbon[i % 3]
		mi.material_override = wind
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		bands.append(mi)
	var n := MANY / 2 if Bits3D.lite else MANY
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var src := Scroll3D.big_blade(f, 1.0)
	var one: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	mm.mesh = one.mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	knives = MultiMeshInstance3D.new()
	knives.multimesh = mm
	knives.material_override = one.get_surface_override_material(0)
	(knives.material_override as BaseMaterial3D).emission_energy_multiplier = 0.7
	knives.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knives.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	add_child(knives)
	src.free()
	for i in n:
		seat.append([float(i) / n * 0.42, randf_range(0.5, 3.1), randf_range(-0.5, 0.6), randf_range(1.3, 1.9)])

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "stream"]:
		unmark()
		knives.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"stream":
			_stream()
		"leave":
			wind.set_shader_parameter("show", clampf(1.0 - clock * 3.0, 0.0, 1.0))
			water.set_shader_parameter("gone", clampf((clock - 0.7) * 1.3, 0.0, 1.0))
			for s: Node3D in spikes:
				if clock > 0.75 and s.visible:
					_shatter(s)
			if clock > 2.0:
				queue_free()
	for i in bands.size():
		(bands[i] as Node3D).rotation.y -= dt * (3.0 + 0.5 * i)
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.7:
		dark = move_toward(dark, 0.0, dt * 1.2)
	day(DAWN, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
				var d := pt - at_me()
				way = d.normalized() if d.length() > 0.3 else f.forward()
				# the river crosses the picture, from side to side
				river.global_transform = Transform3D(Basis(way.cross(Vector3.UP).normalized(), Vector3.UP, -way).orthonormalized(), pt + Vector3(0, 0.05, 0))
				river.visible = true
				Sfx.play("yi_river")
				for i in bands.size():
					var b: MeshInstance3D = bands[i]
					b.visible = true
					b.global_position = pt + Vector3(0, 0.35 + 0.5 * i, 0)
					b.rotation = Vector3(0.12 * sin(i * 2.0), TAU * i / 6.0, 0.12 * cos(i * 3.0))
					b.scale = Vector3.ONE * (2.0 + 0.28 * ((i * 2) % 5))
	if fixed:
		water.set_shader_parameter("come", clampf((clock / show_t - 0.55) / 0.45, 0.0, 1.0))
		wind.set_shader_parameter("show", clampf((k - 0.6) * 3.0, 0.0, 1.0))
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("stream")
		f.cur = ""
		f.play("skill1", 1.0, 0.1)
		Sfx.play("yi_freeze")

## Where a knife is in the stream at its own time k: in from behind the thrower, round and round.
func _path(k: float, s: Array) -> Vector3:
	var home := atan2(-way.z, -way.x)
	var a := home - TAU * 1.9 * maxf(0.0, k - 0.18) / 0.82
	var r := lerpf(3.9, 2.5, clampf(k, 0.0, 1.0)) + float(s[2])
	var p := pt + Vector3(cos(a) * r, float(s[1]), sin(a) * r)
	if k < 0.18:
		var x := k / 0.18
		var side := way.cross(Vector3.UP).normalized()
		p = p.lerp(pt - way * 9.0 + side * 5.0 + Vector3(0, 5.0, 0), (1.0 - x) * (1.0 - x))
	return p

func _stream() -> void:
	mark(pt, CATCH, 1.0)
	water.set_shader_parameter("come", 1.0)
	water.set_shader_parameter("ice", 6.5 * (1.0 - pow(1.0 - clampf(clock / 0.7, 0.0, 1.0), 2.0)))
	var mm := knives.multimesh
	mm.visible_instance_count = mm.instance_count
	var turn := smoothstep(0.0, 1.0, (clock - BLOW) / (HUSH * 0.6))
	var dart := clampf((clock - BLOW - HUSH) / DART, 0.0, 1.0)
	var heart := pt + Vector3(0, 1.1, 0)
	for i in mm.instance_count:
		var s: Array = seat[i]
		# the stream slows as the points turn in
		var t := minf(clock, BLOW + 0.12 * (1.0 - exp(-maxf(0.0, clock - BLOW) * 8.0)))
		var k := t / BLOW * 1.42 - float(s[0])
		if k <= 0.0:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), pt))
			continue
		k = minf(k, 1.0 + 0.1 * k)
		var p := _path(k, s)
		var fly := (_path(k + 0.01, s) - p).normalized()
		var aim := (heart - p).normalized()
		var to := fly.slerp(aim, turn) if fly.dot(aim) > -0.98 else aim
		if dart > 0.0:
			p = p.lerp(heart - aim * 0.25, dart * dart)
		else:
			p -= aim * 0.35 * turn
		var side := to.cross(Vector3.UP).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(side, to, side.cross(to)).scaled_local(Vector3.ONE * float(s[3])), p))
	if not nicked and clock >= BLOW * 0.62:
		nicked = true
		Bits3D.sparks(world, pt + Vector3(0, 1.2, 0), Vector3.UP, COLD, 16, 6.0)
		war.shake = maxf(war.shake, 0.3)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))
	if not thrown and clock >= BLOW + HUSH * 0.45:
		thrown = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("yi_knives")
	if dart >= 1.0:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	knives.visible = false
	Sfx.play("yi_burst")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.9)
	var mid := pt + Vector3(0, 1.1, 0)
	Bits3D.flash(world, mid, COLD, 6.0, 0.4)
	Bits3D.sparks(world, mid, Vector3.UP, Color(0.85, 0.96, 1.0), 28, 9.0)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), COLD, CATCH * 1.25, 0.4)
	# a crown of ice breaks out of the river, low on the side of the one who looks
	if _spike == null:
		_spike = _crystal()
	var m := Ships3D._mat("yi_ice", ICE)
	var toward := (at_me() - pt).normalized()
	for i in 13:
		var a := TAU * i / 13.0 + randf_range(-0.14, 0.14)
		var o := Vector3(cos(a), 0, sin(a))
		var front := o.dot(toward if own else -toward)
		var s := MeshInstance3D.new()
		s.mesh = _spike
		s.material_override = m
		add_child(s)
		var tall := randf_range(1.9, 3.3) * (0.42 if front > 0.35 else 1.0)
		var lean := Vector3(o.x * 0.55, 1.0, o.z * 0.55).normalized()
		var side := lean.cross(o).normalized()
		s.global_transform = Transform3D(Basis(side, lean, side.cross(lean)).orthonormalized(), pt + o * randf_range(1.1, 1.9) + Vector3(0, -0.1, 0))
		s.scale = Vector3.ONE * 0.01
		var w := randf_range(0.42, 0.62) * (0.7 if front > 0.35 else 1.0)
		s.create_tween().tween_property(s, "scale", Vector3(w, tall, w), randf_range(0.07, 0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		spikes.append(s)
	# some of the knives ring off the ice
	for i in (5 if Bits3D.lite else 10):
		var a := randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.4:
			o = -o
		_fling(knives.multimesh.mesh, knives.material_override, mid, o * randf_range(3.0, 6.0) + Vector3(0, randf_range(3.0, 6.0), 0), randf_range(0.7, 1.0))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _shatter(s: MeshInstance3D) -> void:
	s.visible = false
	if s == spikes[0]:
		Sfx.play("yi_freeze")
	var up := s.global_transform.basis.y
	for i in (1 if Bits3D.lite else 2):
		_fling(_spike, s.material_override, s.global_position + up * (0.3 + 0.4 * i), up * randf_range(1.0, 3.0) + Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.5), randf_range(-1.5, 1.5)), randf_range(0.25, 0.5))

## A band of wind, most of a turn, that climbs a little; unit radius.
static func _band(turns: float, high: float, climb: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 46
	for i in n:
		for v: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var x := float(i + v[0]) / n
			var a := -x * TAU * turns * 0.8
			var r := 1.0 + 0.16 * sin(x * 7.0)
			st.set_uv(Vector2(x, v[1]))
			st.add_vertex(Vector3(cos(a) * r, climb * x * 0.5 + (float(v[1]) - 0.5) * high, sin(a) * r))
	return st.commit()

## Six sides and a slanted point, one metre tall.
static func _crystal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tip := Vector3(0.16, 1.0, 0.08)
	var ring := func(i: int, r: float, y: float) -> Vector3:
		var a := TAU * i / 6.0
		return Vector3(cos(a) * r, y + (0.07 * sin((i % 6) * 2.4) if y > 0.1 else 0.0), sin(a) * r)
	for i in 6:
		var a: Vector3 = ring.call(i, 0.5, 0.0)
		var b: Vector3 = ring.call(i + 1, 0.5, 0.0)
		var c: Vector3 = ring.call(i, 0.4, 0.68)
		var d: Vector3 = ring.call((i + 1) % 6, 0.4, 0.68)
		for v: Vector3 in [a, c, b, b, c, d, c, tip, d]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _exit_tree() -> void:
	day(DAWN, 0.0)
