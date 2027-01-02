class_name Hammer3D
extends Ult3D
## Zaid's ultimate, "Mountain Breaker". Under a sky of iron his hammer grows over him out of
## golden light, its handle as long as the way to the opponent. He draws it back, and it comes
## over in one great swing: its face lands on the opponent, the ground splits open far behind
## him, slab after slab, and the hammer breaks into the stones it was made of.
## The hammer is the one Yahya drew for him: grey head with a golden star, spike, brown handle.

const CATCH := 2.9
const LIFT := 0.42       # it is drawn back...
const SWING := 0.2       # ...and comes over
const STAND := 1.6
const HEAD := 1.55       # the head is heavier than in the picture: it must be seen on a phone
const MID := 0.84        # the middle of the head on a handle 1 long
const REST := 58.0       # degrees over the sand while it grows
const BACK := 92.0       # and drawn back
const GOLD := Color(1.0, 0.78, 0.34)
const DUSK := {"back": Color(0.1, 0.13, 0.18), "amb": Color(0.6, 0.68, 0.8), "amb_e": 0.44,
	"fog": Color(0.26, 0.31, 0.38), "sun": Color(0.94, 0.95, 1.0), "sun_e": 0.62, "ring": Color(0.3, 0.35, 0.42)}

# COLOR is the paint, alpha 1 = metal. "form" draws it from the butt to the head, its edge is light
const FORGE := "shader_type spatial;
render_mode cull_disabled;
uniform float form = 1.0;
uniform float heat = 0.0;
uniform float close = 2.6;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; }
void fragment() {
	float edge = form * 1.35 - p.y - n(p * 26.0) * 0.16;
	if (edge < 0.0) discard;
	float metal = step(0.9, COLOR.a);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float worn = n(p * 14.0) * 0.6 + n(p * 41.0) * 0.4;
	c *= mix(0.6 + 0.8 * n(vec3(p.x * 30.0, p.y * 6.0, p.z * 30.0)), 0.78 + 0.44 * worn, metal);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	ALBEDO = c;
	METALLIC = metal * 0.35;
	ROUGHNESS = mix(0.9, 0.42, metal);
	float line = smoothstep(0.05, 0.0, abs(n(p * 9.0) - 0.5)) * metal;
	EMISSION = c * 0.16 + vec3(1.0, 0.72, 0.3) * (smoothstep(0.1, 0.0, edge) * 2.2 * step(form, 0.999) + rim * (0.12 + 0.5 * heat) + line * heat * 1.1);
	float near = smoothstep(close, close * 0.5, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"
# the open ground: dark, with light deep in it
const RIFT := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float open = 0.0;
uniform float heat = 1.0;
void vertex() { VERTEX.x = mix(CUSTOM0.x, VERTEX.x, clamp(open * 1.6 - UV.y * 0.6, 0.0, 1.0)); }
void fragment() {
	float w = abs(UV.x * 2.0 - 1.0);
	vec3 c = mix(vec3(1.0, 0.86, 0.5), vec3(0.95, 0.45, 0.08), smoothstep(0.0, 0.45, w));
	c = mix(c, vec3(0.05, 0.03, 0.02), smoothstep(0.4, 0.62, w));
	ALBEDO = mix(vec3(0.05, 0.03, 0.02), c, heat);
}"

static var _head: ArrayMesh
static var _shaft: ArrayMesh
static var _rift: ArrayMesh
static var _slab: ArrayMesh
static var _rock: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var hammer: Node3D
var forge: ShaderMaterial
var rift_m: ShaderMaterial
var rift: MeshInstance3D
var long := 5.0
var hand := Vector3.ZERO
var line := Vector3.FORWARD     # from him to the opponent
var up := Vector3.UP            # the swing leans to his right, so that he sees it
var stone: StandardMaterial3D
var slabs: Array = []           # [node, when it comes up, its height]

static func swing(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Hammer3D:
	var s := Hammer3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + LIFT + SWING + 0.45)
	who.play("guard", 1.0, 0.18)
	Sfx.play("hammer_form")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "lift", "swing"]:
		unmark()
		hammer.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"lift":
			_lift()
		"swing":
			_over()
		"stand":
			_stand()
		"leave":
			if clock > 1.2:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.7)
	else:
		dark = move_toward(dark, 0.0, dt * 1.2)
	day(DUSK, dark)

func _way() -> void:
	line = pt - at_me()
	line.y = 0.0
	var d := line.length()
	line = line.normalized() if d > 0.3 else f.forward()
	var right := line.cross(Vector3.UP)
	up = (Vector3.UP + right * 0.62).normalized()
	hand = at_me() + Vector3(0, 1.0, 0) + right * 0.75 - line * 0.4
	long = clampf((d + 0.4) / MID, 4.2, 9.0)

## The hammer with its handle `deg` over the way to the opponent, turned about his hand.
func _hold(deg: float) -> void:
	var a := deg_to_rad(deg)
	var y := line * cos(a) + up * sin(a)
	var to := pt - line * 0.0
	if deg < 30.0:          # the last of the swing ends on the opponent, not beside him
		var on := to + Vector3(0, 0.1 * HEAD * long, 0) - hand
		y = y.slerp(on.normalized(), clampf(1.0 - deg / 30.0, 0.0, 1.0))
	var z := y.cross(up if absf(y.dot(up)) < 0.98 else -line).normalized()
	var x := y.cross(z).normalized() * -1.0
	if x.dot(up * cos(a) - line * sin(a)) < 0.0:
		x = -x
	z = x.cross(y)
	hammer.global_transform = Transform3D(Basis(x, y, z) * Basis.from_scale(Vector3.ONE * long), hand)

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
	_way()
	hammer.visible = true
	_hold((REST if own else 92.0) + sin(clock * 2.0) * 1.5)
	forge.set_shader_parameter("form", smoothstep(0.08, 0.95, k) * 0.998)
	if k >= 1.0 and fixed:
		forge.set_shader_parameter("form", 1.0)
		var at := hammer.to_global(Vector3(0, MID, 0))
		Bits3D.flash(world, at, GOLD, 5.0, 0.35)
		Bits3D.sparks(world, at, Vector3.UP, Color(1.0, 0.85, 0.5), 16, 5.0)
		go("lift")
		Sfx.play("hammer_lift")

## Who is hit looks at it from the front: further back, so that he sees the head.
func _back() -> float:
	return BACK if own else 128.0

func _lift() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / LIFT, 0.0, 1.0)
	_hold(lerpf(REST if own else 92.0, _back(), 1.0 - pow(1.0 - k, 2.5)))
	forge.set_shader_parameter("heat", k)
	war.shake = maxf(war.shake, 0.12 * k)
	if k >= 1.0:
		go("swing")
		f.cur = ""
		f.play("heavy", 1.9, 0.05)
		Sfx.play("hammer_swing")

func _over() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / SWING, 0.0, 1.0)
	_hold(lerpf(_back(), 0.0, k * k))
	if k >= 1.0:
		_slam()
		go("stand")

func _slam() -> void:
	unmark()
	Sfx.play("hammer_slam")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.25)
	Bits3D.flash(world, pt + Vector3(0, 1.0, 0), GOLD, 7.0, 0.4)
	Bits3D.ring(world, pt + Vector3(0, 0.08, 0), GOLD, CATCH * 1.6, 0.45)
	Bits3D.sparks(world, pt + Vector3(0, 0.3, 0), Vector3.UP, Color(1.0, 0.85, 0.5), 30, 9.0)
	for i in 8:
		var a := TAU * i / 8.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.3, 10, 2.6)
	stone = StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.44, 0.33)
	stone.roughness = 0.95
	if not Bits3D.lite and not Polish3D.off():
		stone = Polish3D.cracked(stone, 1.6, 1.4)
	rift.visible = true
	rift.global_transform = Transform3D(Basis(line.cross(Vector3.UP), Vector3.UP, -line), pt - line * 1.6 + Vector3(0, 0.05, 0))
	var side := line.cross(Vector3.UP)
	var n := 6 if Bits3D.lite else 9
	for i in n:                # both lips of the split, one after another, away from him
		for s: float in [-1.0, 1.0]:
			var far := -1.1 + 7.4 * i / n + randf_range(-0.15, 0.15)
			if (pt + line * far).length() > 12.0:
				continue
			_slab_up(pt + line * far + side * s * (_wide(float(i) / n) + randf_range(0.5, 0.7)), side * s, 0.035 * i, randf_range(1.0, 1.5) * (1.0 - 0.45 * i / n))
	for i in 7:                # and round the blow
		var a := TAU * i / 7.0 + 0.3
		var o := Vector3(cos(a), 0, sin(a))
		if absf(o.dot(side)) > 0.35:
			_slab_up(pt + o * 1.9, o, 0.03, randf_range(0.7, 1.0))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _slab_up(at: Vector3, out: Vector3, when: float, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _slab
	mi.material_override = stone
	add_child(mi)
	mi.global_position = at + Vector3(0, -1.0, 0)
	# its edge at the split stands up
	mi.basis = Basis(out.cross(Vector3.UP).normalized(), -randf_range(0.5, 0.95)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(size, 1.0, size))
	slabs.append([mi, when, 0.3 + 0.16 * size])

static func _wide(t: float) -> float:
	return 0.62 * (1.0 - t * 0.7) * smoothstep(-0.08, 0.1, t)

func _stand() -> void:
	var gone := smoothstep(STAND - 0.35, STAND, clock)
	rift_m.set_shader_parameter("open", clampf(clock / 0.3, 0.0, 1.0) * (1.0 - gone))
	rift_m.set_shader_parameter("heat", clampf(1.9 - clock * 0.9, 0.25, 1.0))
	forge.set_shader_parameter("heat", maxf(0.0, 1.0 - clock * 1.5))
	for s: Array in slabs:
		var k := clampf((clock - float(s[1])) / 0.1, 0.0, 1.0)
		if k > 0.0 and k < 1.0 and randf() < 0.3:
			Bits3D.dirt(world, (s[0] as Node3D).global_position * Vector3(1, 0, 1), 4, 1.6)
		(s[0] as Node3D).global_position.y = lerpf(-1.0, float(s[2]), 1.0 - pow(1.0 - k, 3.0)) + 0.12 * sin(k * PI) - 1.4 * gone
	if hammer.visible:
		_hold(2.5 * exp(-clock * 9.0) * absf(sin(clock * 26.0)))
		if clock > 0.5:
			_crumble()
	if clock >= STAND:
		rift.visible = false
		go("leave")

## It was made of stones, and is stones again.
func _crumble() -> void:
	hammer.visible = false
	Sfx.play("hammer_crumble")
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.6, 0.59, 0.57)
	grey.roughness = 0.8
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.36, 0.2, 0.12)
	brown.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.7, 0.28)
	gold.metallic = 0.4
	gold.roughness = 0.4
	var n := 12 if Bits3D.lite else 26
	for i in n:
		var at := hammer.to_global(Vector3(randf_range(-0.3, 0.16) * HEAD, MID + randf_range(-0.1, 0.1) * HEAD, randf_range(-0.1, 0.1) * HEAD))
		var o := at - pt
		o.y = 0.0
		_fling(_rock, gold if i % 6 == 0 else grey, at, o * 1.2 + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1)), randf_range(0.5, 1.1))
	for i in n / 2:
		_fling(_rock, brown, hammer.to_global(Vector3(0, 0.08 + 0.6 * i / (n / 2), 0)), Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 1.0), randf_range(-0.6, 0.6)), randf_range(0.35, 0.6))
	for i in 4:
		Bits3D.dirt(world, hammer.to_global(Vector3(0, 0.2 + 0.2 * i, 0)), 6, 1.0)

func _exit_tree() -> void:
	day(DUSK, 0.0)

# ---- what it is made of

func _make() -> void:
	if _head == null:
		_forge_it()
		_slab = Thunder3D._plate()
		_rock = Peaks3D._rock(0.42, 0.24, 0.17, 23, true)
		_rift = _tear()
	forge = Ships3D._mat("zaid_forge", FORGE)
	forge.set_shader_parameter("close", 2.6 if own else 5.2)
	rift_m = Ships3D._mat("zaid_rift", RIFT)
	hammer = Node3D.new()
	hammer.visible = false
	add_child(hammer)
	for m: ArrayMesh in [_head, _shaft]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = forge
		hammer.add_child(mi)
	rift = MeshInstance3D.new()
	rift.mesh = _rift
	rift.material_override = rift_m
	rift.visible = false
	rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rift)

## A body of eight flat sides along an axis: prof = [along, half across, shift across, colour].
## `box` bends the eight sides into a square with cut corners.
static func _turned(st: SurfaceTool, prof: Array, place: Callable, box := false) -> void:
	var rim: Array = []
	for s in 9:
		if box:
			rim.append([Vector2(1, -0.72), Vector2(1, 0.72), Vector2(0.72, 1), Vector2(-0.72, 1), Vector2(-1, 0.72), Vector2(-1, -0.72), Vector2(-0.72, -1), Vector2(0.72, -1), Vector2(1, -0.72)][s])
		else:
			rim.append(Vector2.from_angle(TAU * (s + 0.5) / 8.0) * 1.05)
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for s in 8:
			Storm3D._quad(st, a[3], place.call(a[0], rim[s] * float(a[1]), a[2]), place.call(a[0], rim[s + 1] * float(a[1]), a[2]),
				place.call(b[0], rim[s + 1] * float(b[1]), b[2]), place.call(b[0], rim[s] * float(b[1]), b[2]))

static func _forge_it() -> void:
	var iron := Color(0.84, 0.82, 0.78, 1.0)
	var gold := Color(1.0, 0.84, 0.48, 1.0)
	var wood := Color(0.52, 0.32, 0.2, 0.0)
	var hide := Color(0.48, 0.25, 0.16, 0.0)
	# the head lies along x: its face at -x, the spike at +x
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var flat := func(x: float, r: Vector2, lift: float) -> Vector3:
		return Vector3(x, r.x + lift, r.y) * HEAD + Vector3(0, MID, 0)
	_turned(st, [[-0.23, 0.0, 0, iron], [-0.23, 0.088, 0, iron], [-0.205, 0.117, 0, iron], [-0.137, 0.117, 0, iron], [-0.107, 0.078, 0, iron], [-0.085, 0.078, 0, iron]], flat)
	_turned(st, [[-0.088, 0.0, 0, iron], [-0.088, 0.085, 0, iron], [-0.074, 0.099, 0, iron], [0.074, 0.099, 0, iron], [0.088, 0.085, 0, gold],
		[0.088, 0.08, 0, gold], [0.108, 0.08, 0, gold], [0.108, 0.0, 0, gold]], flat, true)
	_turned(st, [[0.106, 0.064, 0, iron], [0.16, 0.058, 0.0, iron], [0.21, 0.044, -0.014, iron], [0.25, 0.027, -0.038, iron], [0.285, 0.0, -0.085, iron]], flat)
	var tall := func(y: float, r: Vector2, _l: float) -> Vector3:
		return Vector3(r.x, y, r.y) * HEAD + Vector3(0, MID, 0)
	_turned(st, [[0.098, 0.055, 0, gold], [0.114, 0.055, 0, gold], [0.115, 0.045, 0, iron], [0.13, 0.045, 0, iron], [0.14, 0.03, 0, iron], [0.14, 0.0, 0, iron]], tall)
	_turned(st, [[-0.13, 0.06, 0, gold], [-0.098, 0.06, 0, gold]], tall)
	for z: float in [-1.0, 1.0]:       # the star of eight points
		for i in 16:
			var a := TAU * i / 16.0
			var b := TAU * (i + 1) / 16.0
			var p := Vector3(cos(a), sin(a), 0) * (0.076 if i % 2 == 0 else 0.043) + Vector3(0, 0, 0.101 * z)
			var q := Vector3(cos(b), sin(b), 0) * (0.043 if i % 2 == 0 else 0.076) + Vector3(0, 0, 0.101 * z)
			st.set_color(gold if i % 2 == 0 else Color(0.85, 0.65, 0.3, 1.0))
			for v: Vector3 in [Vector3(0, 0, 0.122 * z), p, q]:
				st.add_vertex(v * HEAD + Vector3(0, MID, 0))
	st.generate_normals()
	_head = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var prof := [[0.0, 0.0, 0, gold], [0.005, 0.03, 0, gold], [0.03, 0.053, 0, gold], [0.06, 0.053, 0, gold], [0.085, 0.036, 0, iron], [0.086, 0.046, 0, iron], [0.115, 0.046, 0, hide]]
	for i in 7:
		prof.append_array([[0.117 + 0.035 * i, 0.041, 0, hide], [0.145 + 0.035 * i, 0.041, 0, hide], [0.148 + 0.035 * i, 0.035, 0, hide]])
	prof.append_array([[0.362, 0.046, 0, iron], [0.392, 0.046, 0, wood], [0.393, 0.037, 0, wood], [0.5, 0.037, 0, iron], [0.501, 0.046, 0, iron], [0.528, 0.046, 0, wood], [0.529, 0.037, 0, wood],
		[0.565, 0.037, 0, gold], [0.566, 0.05, 0, gold], [0.586, 0.05, 0, iron], [0.587, 0.045, 0, iron], [0.72, 0.047, 0, iron]])
	_turned(st, prof, func(y: float, r: Vector2, _l: float) -> Vector3: return Vector3(r.x, y, r.y) * Vector3(1.25, 1, 1.25))
	st.generate_normals()
	_shaft = st.commit()

## The split: a ragged band 7 long along -z, closed at both ends; CUSTOM0.x is its middle.
static func _tear() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedFloat32Array()
	var ix := PackedInt32Array()
	var n := 18
	for i in n + 1:
		var t := float(i) / n
		var mid := 0.16 * sin(i * 2.3) * sin(t * PI)
		var w := _wide(t) + (0.07 * absf(sin(i * 5.1)) if i < n else 0.0)
		if i == 0 or i == n:
			w = 0.0
		for s in 2:
			v.append(Vector3(mid + w * (s * 2.0 - 1.0), 0, -8.4 * t))
			uv.append(Vector2(s, t))
			c.append_array(PackedFloat32Array([mid, 0, 0, 0]))
		if i < n:
			ix.append_array(PackedInt32Array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
