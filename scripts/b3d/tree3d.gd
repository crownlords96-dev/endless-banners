class_name Tree3D
extends Ult3D
## Osman's ultimate, "Dream Tree". He dreamt that a moon sank into his chest and that a tree grew
## out of him whose shade covered the world, its leaves long like swords. Here the moon leaves his
## chest and sinks into the sand under the opponent, golden roots come up and hold him, the ground
## heaves, and the giant tree bursts out. It stands over the field a moment, its leaves fall, and
## it goes back into the sand.
##
## Every root and branch is a tube of one mesh; each place on it knows the middle of the tube
## and when it is reached (CUSTOM0), so one number, "grow", lets the whole tree come and go.

const CATCH := 2.9
const HOLD := 0.34       # the golden roots close on him...
const HEAVE := 0.42      # ...the sand heaves...
const BURST := 0.5       # ...the tree is there...
const STAY := 1.05       # ...and stands
const BACK := 0.7
const FULL := 1.36       # grow when the last leaf is open
const GOLD := Color(1.0, 0.76, 0.3)
const DUSK := {"back": Color(0.05, 0.05, 0.14), "amb": Color(0.52, 0.56, 0.86), "amb_e": 0.44,
	"fog": Color(0.14, 0.15, 0.31), "sun": Color(0.8, 0.84, 1.0), "sun_e": 0.55, "ring": Color(0.2, 0.2, 0.4)}

const BARK := "shader_type spatial;
render_mode cull_back;
uniform float grow = 0.0;
uniform float gold = 0.0;
uniform float heat = 1.0;
varying float age;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	float w = clamp((grow - CUSTOM0.w) / 0.16, 0.0, 1.0);
	w = w * (2.0 - w) * (1.0 + 0.3 * sin(w * 3.1416));
	VERTEX = mix(CUSTOM0.xyz, VERTEX, w);
	age = grow - CUSTOM0.w;
}
void fragment() {
	float ang = abs(UV.x * 2.0 - 1.0);           // the same on both sides of the seam
	float big = n(vec2(ang * 3.0, UV.y * 1.6));
	float ridge = abs(sin((ang * 3.0 + big * 0.9 + UV.y * 0.55) * 3.1416));
	float fine = n(vec2(ang * 16.0, UV.y * 7.0));
	vec3 wood = mix(vec3(0.25, 0.15, 0.1), vec3(0.66, 0.46, 0.29), ridge * 0.75 + fine * 0.25);
	vec3 au = mix(vec3(0.5, 0.24, 0.05), vec3(1.0, 0.72, 0.26), ridge * 0.7 + fine * 0.3);
	ALBEDO = mix(wood, au, gold);
	ROUGHNESS = mix(0.9, 0.38, gold);
	METALLIC = gold * 0.45;
	float vein = (1.0 - gold) * smoothstep(0.22, 0.02, ridge) * smoothstep(0.45, 0.85, n(vec2(ang * 2.0 + 3.0, UV.y * 1.1 - TIME * 0.5)) + 0.25 * heat);
	float young = smoothstep(0.5, 0.0, age);       // the end that grows is light
	EMISSION = vec3(1.0, 0.6, 0.16) * (vein * (0.9 + gold * 0.8) * heat + young * 0.8 + gold * (0.05 + 0.2 * ridge * ridge) * heat);
	float near = smoothstep(2.6, 1.3, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

# a leaf like the blade of a sword; CUSTOM = when it opens, its tone, its beat
const LEAF := "shader_type spatial;
render_mode cull_disabled;
uniform float grow = 0.0;
varying vec3 tone;
void vertex() {
	float w = clamp((grow - INSTANCE_CUSTOM.x) / 0.14, 0.0, 1.0);
	w = w * (2.0 - w) * (1.0 + 0.35 * sin(w * 3.1416));
	float s = sin(TIME * 2.6 + INSTANCE_CUSTOM.z * 6.28) * 0.12 * VERTEX.y;
	VERTEX = (VERTEX + vec3(s, 0.0, s * 0.6)) * w;
	tone = mix(vec3(0.2, 0.46, 0.13), vec3(1.0, 0.7, 0.2), INSTANCE_CUSTOM.y);
	tone *= 0.72 + 0.5 * UV.y;
}
void fragment() {
	float rib = smoothstep(0.1, 0.02, abs(UV.x - 0.5));
	ALBEDO = tone * (1.0 + rib * 0.5);
	ROUGHNESS = 0.55;
	EMISSION = tone * (0.2 + 0.5 * rib);
	float near = smoothstep(2.6, 1.3, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

# the dark heart of a bunch of leaves
const BUNCH := "shader_type spatial;
uniform float grow = 0.0;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
void vertex() {
	float w = clamp((grow - INSTANCE_CUSTOM.x) / 0.2, 0.0, 1.0);
	p = VERTEX;
	VERTEX *= w * (2.0 - w) * (0.7 + 0.5 * h(floor(VERTEX * 5.0) + INSTANCE_CUSTOM.y));
}
void fragment() {
	vec3 c = mix(vec3(0.1, 0.24, 0.06), vec3(0.46, 0.5, 0.13), clamp(p.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = c * (0.85 + 0.3 * h(floor(p * 7.0)));
	ROUGHNESS = 0.9;
	float near = smoothstep(2.6, 1.3, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"
const MOON := "shader_type spatial;
render_mode unshaded;
void fragment() {
	float rim = 1.0 - dot(NORMAL, VIEW);
	ALBEDO = mix(vec3(1.0, 0.97, 0.82), vec3(1.0, 0.68, 0.22), rim * rim);
}"

static var _wood: ArrayMesh
static var _grip: ArrayMesh
static var _blade: ArrayMesh
static var _tips: Array = []      # [where, when]
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var away := Vector3.FORWARD      # the far side of who looks: the tree stands there
var tree: Node3D
var grip: MeshInstance3D
var moon: MeshInstance3D
var moon_light: OmniLight3D
var wood_m: ShaderMaterial
var grip_m: ShaderMaterial
var leaf_m: ShaderMaterial
var bunch_m: ShaderMaterial
var leaves: MultiMeshInstance3D
var drops: Array = []            # a leaf that falls: [at, basis, when, drift, spin]
var puff := 0.0

static func grow_up(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Tree3D:
	var s := Tree3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._plant()
	who.cast(s.show_t + HOLD + HEAVE + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "hold", "heave"]:
		unmark()
		moon.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"hold":
			_keep(dt)
			grip_m.set_shader_parameter("grow", 1.2 * clampf(clock / HOLD, 0.0, 1.0))
			if clock >= HOLD:
				go("heave")
		"heave":
			_heave(dt)
		"tree":
			var k := clampf(clock / BURST, 0.0, 1.0)
			_grow(FULL * (1.0 - pow(1.0 - k, 2.2)))
			_fall(clock - BURST - 0.15)
			if clock >= BURST + STAY:
				go("back")
				Sfx.play("tree_back")
		"back":
			var k := clampf(clock / BACK, 0.0, 1.0)
			_grow(FULL * (1.0 - k * k) - 0.2 * k)
			_fall(clock + STAY - 0.15)
			if k >= 1.0:
				go("leave")
		"leave":
			grip_m.set_shader_parameter("grow", 1.2 * (1.0 - clampf(clock / 0.3, 0.0, 1.0)))
			_grow(-1.0)
			if clock > 1.5:
				queue_free()
	if phase != "leave" and phase != "back":
		dark = move_toward(dark, 1.0, dt * 1.7)
	else:
		dark = move_toward(dark, 0.0, dt * 1.0)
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
	# the moon: out of his chest, high over the sand, down into it
	var from := f.holder.global_position + Vector3(0, 1.25, 0) + f.forward() * 0.35
	var fly := clampf((k - 0.22) / 0.78, 0.0, 1.0)
	var on := smoothstep(0.0, 1.0, fly)
	var at := from.lerp(pt, on)
	at.y = lerpf(from.y, -0.25, on * on) + sin(on * PI) * 2.1
	moon.global_position = at
	moon.scale = Vector3.ONE * lerpf(0.05, 0.3, smoothstep(0.0, 0.3, k))
	moon_light.light_energy = 2.4 * smoothstep(0.0, 0.3, k)
	if k >= 1.0 and fixed:
		moon.visible = false
		go("hold")
		away = pt - at_me() if own else at_me() - pt
		away = away.normalized() if away.length() > 0.3 else f.forward()
		grip.global_position = pt
		grip.visible = true
		Sfx.play("tree_roots")
		Bits3D.flash(world, pt + Vector3(0, 0.5, 0), GOLD, 4.0, 0.5)
		Bits3D.ring(world, pt, GOLD, CATCH, 0.4)
		for i in 6:
			var a := TAU * i / 6.0
			Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.3, 7, 1.3)
		war.shake = maxf(war.shake, 0.45)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))

## He is pushed back by the first grip: what holds him goes along, as long as he is in it.
func _keep(dt: float) -> void:
	var to := at_foe()
	if to.distance_to(pt) < 1.3 and not f.foe.airborne():
		pt = pt.lerp(to, minf(1.0, dt * 16.0))
	grip.global_position = pt
	mark(pt, CATCH, 1.0)

## The sand heaves over what comes, the roots pull, and the light in them swells.
func _heave(dt: float) -> void:
	_keep(dt)
	var k := clampf(clock / HEAVE, 0.0, 1.0)
	war.shake = maxf(war.shake, 0.25 + 0.45 * k)
	grip_m.set_shader_parameter("heat", 1.0 + 1.0 * k)
	grip.global_position = pt + Vector3(sin(clock * 83.0), 0, cos(clock * 71.0)) * 0.03 * k
	grip.scale = Vector3(1.0 - 0.1 * k, 1.0, 1.0 - 0.1 * k)
	puff -= dt
	if puff <= 0.0:
		puff = 0.07
		var a := randf() * TAU
		Bits3D.dirt(world, pt + away * 0.9 + Vector3(cos(a), 0, sin(a)) * randf_range(0.3, 1.3), 6, 1.0 + k)
	if k >= 1.0:
		_blow()
		go("tree")

func _blow() -> void:
	unmark()
	var at := _foot()
	tree.global_position = at
	tree.rotation.y = atan2(-away.x, -away.z)
	tree.visible = true
	tree.scale = Vector3.ONE * (1.22 if own else 1.0)
	f.cur = ""
	f.play("skill1", 1.3, 0.08)
	Sfx.play("tree_burst")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.0)
	Bits3D.flash(world, at + Vector3(0, 1.8, 0), GOLD, 6.5, 0.5)
	Bits3D.ring(world, pt, GOLD, CATCH * 1.5, 0.5)
	for i in 8:
		var a := TAU * i / 8.0
		Bits3D.dirt(world, at + Vector3(cos(a), 0.1, sin(a)) * 1.1, 10, 2.6)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.5, 0.37, 0.25)
	sand.roughness = 1.0
	var clod := Peaks3D._rock(0.5, 0.26, 0.16, 11, true)
	for i in (8 if Bits3D.lite else 18):
		var a := TAU * i / 18.0 + randf() * 0.3
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-away) > 0.5:
			o = -o             # not into the eyes of the one who is hit
		_fling(clod, sand, at + o * 0.8 + Vector3(0, 0.2, 0), o * randf_range(2.0, 5.0) + Vector3(0, randf_range(4.0, 8.0), 0), randf_range(0.5, 1.2))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))
	var tw := create_tween()
	tw.tween_method(func(x: float): grip_m.set_shader_parameter("grow", x), 1.2, -0.2, 0.4).set_delay(0.25)

func _foot() -> Vector3:
	var far := 1.8 if own else minf(1.8, pt.distance_to(at_me()) * 0.45)
	var p := pt + away * far         # he lies before it, not behind
	return p if p.length() < 10.0 else p.normalized() * 10.0

func _grow(g: float) -> void:
	for m: ShaderMaterial in [wood_m, leaf_m, bunch_m]:
		m.set_shader_parameter("grow", g)

## The leaves let go one after another and turn on their way down.
func _fall(t: float) -> void:
	if t <= 0.0:
		return
	var mm := leaves.multimesh
	for i in drops.size():
		var d: Array = drops[i]
		var s := t - float(d[2])
		if s <= 0.0:
			continue
		var p: Vector3 = d[0]
		var drop := minf(p.y - 0.06, 0.55 * s + 2.0 * s * s)
		var down := p.y - drop < 0.08
		var way: Vector3 = d[3]
		var q := p - Vector3(0, drop, 0) + way * sqrt(maxf(drop, 0.0)) * 0.6
		var b: Basis = d[1]
		mm.set_instance_transform(i, Transform3D(Basis(way.normalized(), (1.4 if down else s * 4.0) * float(d[4])) * b, q))
		if down:           # those on the sand stay a little longer than the tree
			mm.set_instance_custom_data(i, Color(-9.0 if phase == "tree" else 0.0, 0.9, 0.0))

func _exit_tree() -> void:
	day(DUSK, 0.0)

# ---- what it is made of

func _plant() -> void:
	if _wood == null:
		_wood = _make_wood()
		_grip = _make_grip()
		_blade = _make_blade()
	wood_m = Ships3D._mat("osman_bark", BARK)
	grip_m = Ships3D._mat("osman_bark", BARK)
	grip_m.set_shader_parameter("gold", 1.0)
	leaf_m = Ships3D._mat("osman_leaf", LEAF)
	bunch_m = Ships3D._mat("osman_bunch", BUNCH)
	moon = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	moon.mesh = ball
	moon.material_override = Ships3D._mat("osman_moon", MOON)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.scale = Vector3.ONE * 0.01
	add_child(moon)
	moon_light = OmniLight3D.new()
	moon_light.light_color = GOLD
	moon_light.omni_range = 7.0
	moon_light.light_energy = 0.0
	moon.add_child(moon_light)
	grip = MeshInstance3D.new()
	grip.mesh = _grip
	grip.material_override = grip_m
	grip.visible = false
	add_child(grip)
	tree = Node3D.new()
	tree.visible = false
	add_child(tree)
	var w := MeshInstance3D.new()
	w.mesh = _wood
	w.material_override = wood_m
	w.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 9, 10))
	tree.add_child(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1299
	var heart := SphereMesh.new()
	heart.radius = 1.0
	heart.height = 2.0
	heart.radial_segments = 12
	heart.rings = 6
	var hearts := Blaze3D.many(tree, heart, bunch_m, _tips.size())
	hearts.custom_aabb = w.custom_aabb
	var per := 20 if Bits3D.lite else 46
	leaves = Blaze3D.many(tree, _blade, leaf_m, _tips.size() * per)
	leaves.custom_aabb = w.custom_aabb
	var n := 0
	for i in _tips.size():
		var at: Vector3 = _tips[i][0]
		var t := float(_tips[i][1])
		var big := rng.randf_range(0.62, 0.86)
		hearts.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * 6.0, 0)).scaled(Vector3(big, big * 0.72, big) * 0.72), at))
		hearts.multimesh.set_instance_custom_data(i, Color(t - 0.05, rng.randf() * 9.0, 0.0))
		for j in per:
			var o := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.1, rng.randfn()).normalized()
			var up := (o + Vector3(0, -0.45, 0)).normalized()          # they hang a little
			var x := up.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)).normalized()
			var long := rng.randf_range(0.5, 0.8)
			var b := Basis(x * long, up * long, x.cross(up) * long)
			var p := at + o * Vector3(big, big * 0.72, big) * rng.randf_range(0.5, 0.95)
			leaves.multimesh.set_instance_transform(n, Transform3D(b, p))
			leaves.multimesh.set_instance_custom_data(n, Color(t + rng.randf() * 0.12, clampf(0.5 + o.y * 0.35 + rng.randfn() * 0.25, 0.0, 1.0), rng.randf()))
			drops.append([p, b, rng.randf_range(0.0, 2.2), Vector3(rng.randfn(), 0, rng.randfn()) * 0.5 + Vector3(0.01, 0, 0), rng.randf_range(0.7, 1.4)])
			n += 1
	_grow(-1.0)

## Six stems wound round each other, each opening into a bough with three branches, and the
## roots that run out over the sand.
static func _make_wood() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1326
	var g := _begin()
	_tips.clear()
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.15, 0.15)
		var tall := rng.randf_range(2.1, 2.7)
		var out := rng.randf_range(2.0, 2.7)
		var way := Vector3(cos(a + 2.3), 0, sin(a + 2.3))
		var line := [Vector3(cos(a), 0, sin(a)) * 0.82 + Vector3(0, -0.7, 0), Vector3(cos(a + 0.35), 0, sin(a + 0.35)) * 0.55 + Vector3(0, 0.25, 0),
			Vector3(cos(a + 1.0), 0, sin(a + 1.0)) * 0.36 + Vector3(0, 1.05, 0), Vector3(cos(a + 1.7), 0, sin(a + 1.7)) * 0.38 + Vector3(0, 1.75, 0),
			way * 0.62 + Vector3(0, tall, 0), way * out * 0.62 + Vector3(0, tall + 0.85, 0), way * out + Vector3(0, tall + 1.35, 0)]
		_tube(g, line, [0.42, 0.4, 0.33, 0.3, 0.27, 0.19, 0.11], 0.0, 0.8, 9)
		_tips.append([line[6] + Vector3(0, 0.2, 0), 0.86])
		for j in 3:
			var s: Vector3 = (line[4] as Vector3).lerp(line[5], [0.1, 0.7, 1.0][j])
			var b: float = a + 2.3 + [0.75, -0.8, 0.45][j] + rng.randf_range(-0.2, 0.2)
			var e: Vector3 = s + Vector3(cos(b), 0, sin(b)) * rng.randf_range(0.9, 1.4) + Vector3(0, [1.75, 1.0, 1.35][j] + rng.randf_range(-0.2, 0.25), 0)
			if j == 0:
				e = Vector3(e.x * 0.55, e.y + 0.35, e.z * 0.55)        # the crown
			_tube(g, [s, s.lerp(e, 0.45) + Vector3(cos(b) * 0.25, -0.08, sin(b) * 0.25), e], [0.15, 0.1, 0.045], 0.55 + 0.05 * j, 0.95, 6)
			_tips.append([e, 0.95 + rng.randf() * 0.1])
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var long := rng.randf_range(1.7, 2.9)
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.5, 0.5)
		_tube(g, [d * 0.3 + Vector3(0, 0.75, 0), d * 0.75 + Vector3(0, 0.26, 0), d * long * 0.55 + s * 0.5 + Vector3(0, 0.12, 0), d * long * 0.8 + s + Vector3(0, 0.07, 0), d * long + s * 0.6 + Vector3(0, -0.14, 0)],
			[0.27, 0.22, 0.15, 0.1, 0.04], 0.02, 0.5, 7)
	return _done(g)

## The golden roots: up round him, over, and once about his body.
static func _make_grip() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	var g := _begin()
	for i in 7:
		var a := TAU * i / 7.0
		var turn := 1.0 if i % 2 == 0 else -1.0
		var top := rng.randf_range(1.15, 1.75)
		var line := [_at(a - 0.3 * turn, 1.5, -0.35), _at(a - 0.05 * turn, 1.5, 0.4), _at(a + 0.3 * turn, 1.15, top * 0.85), _at(a + 0.6 * turn, 0.7, top)]
		for s in 5:
			line.append(_at(a + (1.15 + 0.62 * s) * turn, 0.5 - 0.02 * s, top - 0.16 - 0.17 * s))
		_tube(g, line, [0.2, 0.17, 0.145, 0.13, 0.12, 0.11, 0.095, 0.07, 0.025], 0.0, 1.0, 7)
		for j in 2:       # a young one beside it
			var b := a + (0.22 + 0.2 * j) * turn
			_tube(g, [_at(b, 1.7 + 0.35 * j, -0.2), _at(b + 0.15, 1.5 + 0.3 * j, 0.35), _at(b + 0.5, 1.45 + 0.1 * j, 0.5 + 0.2 * j), _at(b + 0.75, 1.65, 0.3)], [0.09, 0.075, 0.05, 0.015], 0.25, 0.95, 5)
	return _done(g)

static func _at(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)

static func _make_blade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# half width and bend along it: a slender blade, a little bowed, folded at the rib
	var row := [[0.0, 0.0, 0.0], [0.14, 0.25, 0.03], [0.17, 0.5, 0.05], [0.12, 0.78, 0.03], [0.0, 1.0, -0.04]]
	for i in 4:
		for s: float in [-1.0, 1.0]:
			var a := Vector3(0, row[i][1], row[i][2])
			var b := Vector3(0, row[i + 1][1], row[i + 1][2])
			var c := Vector3(row[i + 1][0] * s, row[i + 1][1], row[i + 1][2] - 0.05)
			var d := Vector3(row[i][0] * s, row[i][1], row[i][2] - 0.05)
			for q: Array in [[a, b, c], [a, c, d]]:
				for v: Vector3 in q:
					st.set_uv(Vector2(0.5 + v.x * 2.9, v.y))
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()

static func _begin() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedFloat32Array(), "i": PackedInt32Array()}

static func _done(g: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = g["v"]
	a[Mesh.ARRAY_NORMAL] = g["n"]
	a[Mesh.ARRAY_TEX_UV] = g["uv"]
	a[Mesh.ARRAY_CUSTOM0] = g["c"]
	a[Mesh.ARRAY_INDEX] = g["i"]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

## A tube along `line` (a smooth curve through its places), thick as `fat` says, reached by
## "grow" from t0 at its foot to t1 at its end.
static func _tube(g: Dictionary, line: Array, fat: Array, t0: float, t1: float, sides: int) -> void:
	var cut := 4
	var steps := (line.size() - 1) * cut
	var mid: Array = []
	var wide: Array = []
	for s in steps + 1:
		var i := mini(s / cut, line.size() - 2)
		var x := float(s) / cut - i
		var p0: Vector3 = line[maxi(i - 1, 0)]
		var p3: Vector3 = line[mini(i + 2, line.size() - 1)]
		mid.append((line[i] as Vector3).cubic_interpolate(line[i + 1], p0, p3, x))
		wide.append(lerpf(fat[i], fat[i + 1], x))
	var first := (g["v"] as PackedVector3Array).size()
	var side := Vector3.ZERO
	var far := 0.0
	var v: PackedVector3Array = g["v"]
	var nn: PackedVector3Array = g["n"]
	var uv: PackedVector2Array = g["uv"]
	var c: PackedFloat32Array = g["c"]
	var ix: PackedInt32Array = g["i"]
	for s in steps + 1:
		var along: Vector3 = ((mid[mini(s + 1, steps)] as Vector3) - (mid[maxi(s - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		side = (side - along * side.dot(along)).normalized()
		var other := along.cross(side)
		if s > 0:
			far += (mid[s] as Vector3).distance_to(mid[s - 1])
		for k in sides + 1:
			var a := TAU * k / sides
			var o := side * cos(a) + other * sin(a)
			var knot := 1.0 + 0.1 * sin(a * 3.0 + far * 3.0)
			v.append((mid[s] as Vector3) + o * float(wide[s]) * knot)
			nn.append(o)
			uv.append(Vector2(float(k) / sides, far))
			c.append_array(PackedFloat32Array([mid[s].x, mid[s].y, mid[s].z, lerpf(t0, t1, float(s) / steps)]))
	for s in steps:
		for k: int in sides:
			var a: int = first + s * (sides + 1) + k
			var b := a + sides + 1
			ix.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	g["v"] = v
	g["n"] = nn
	g["uv"] = uv
	g["c"] = c
	g["i"] = ix
