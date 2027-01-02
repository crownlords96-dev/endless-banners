class_name Crescent3D
extends Ult3D
## Bali Bey's ultimate, "Crescent of Mohacs". At Mohacs the Ottoman line gave way in the middle,
## let the knights ride in, and shut its two wings on them. Here the wings are the horns of a
## steel crescent: it falls out of the night and stands round the opponent, a gleam runs up to
## its tips, then the horns shut on him like shears, a star flashes and the steel breaks.

const CATCH := 2.9
const FALL := 0.42      # down out of the sky...
const HUSH := 0.56      # ...it stands, the horns opening a little...
const SHUT := 0.2       # ...and shuts...
const HOLD := 0.1       # ...crossed for an instant
const R_OUT := 2.9      # the two circles that make a crescent
const R_IN := 2.35
const LIFT := 0.85      # how far the inner one is above the outer one
const MID := 1.6        # the middle of the outer circle over the sand
const PIVOT := -0.6     # the horns turn round a point under the sand
const CLOSE := 0.74     # how far each turns, radians
const PARTS := 6        # pieces of one horn
const MOON := Color(0.75, 0.86, 1.0)
const NIGHT := {"back": Color(0.05, 0.07, 0.19), "amb": Color(0.52, 0.62, 0.95), "amb_e": 0.5,
	"fog": Color(0.2, 0.26, 0.46), "sun": Color(0.72, 0.82, 1.0), "sun_e": 0.62, "ring": Color(0.2, 0.25, 0.48)}

# bright steel, flowing like watered silk, gold work along the back. UV.x runs from the foot to
# the tip, UV.y from the back (0) to the edge (1).
const STEEL := "shader_type spatial;
render_mode cull_disabled;
uniform float gleam = -1.0;   // where the light is on its way to the tip
uniform float hot = 0.0;
varying vec3 p;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	float flow = n(vec2(UV.x * 22.0, UV.y * 7.0)) * 2.2 + n(vec2(UV.x * 50.0, UV.y * 16.0)) * 0.9;
	float silk = 0.5 + 0.5 * sin(flow * 11.0);
	vec3 c = mix(vec3(0.74, 0.72, 0.68), vec3(0.98, 0.95, 0.88), silk * 0.5 + 0.3);
	// bright and dark sky in the polished steel
	float sky = normalize(NORMAL).y * 0.5 + abs(normalize(NORMAL).x) * 0.35 + 0.5;
	c *= 0.62 + 0.55 * smoothstep(0.35, 0.75, sky);
	// a gold band with a running wave cut into it
	float band = smoothstep(0.1, 0.13, UV.y) * smoothstep(0.34, 0.31, UV.y);
	float wave = abs(UV.y - 0.22 - 0.055 * sin(UV.x * 62.0));
	float gold = band * max(smoothstep(0.03, 0.018, wave), step(0.085, abs(UV.y - 0.22)));
	c = mix(c, vec3(0.95, 0.66, 0.22), gold);
	c = mix(c, vec3(0.2, 0.05, 0.08), band * (1.0 - gold) * 0.75);
	float edge = smoothstep(0.84, 0.97, UV.y);
	c = mix(c, vec3(0.93, 0.97, 1.0), edge);
	float run = smoothstep(0.16, 0.0, abs(UV.x - gleam));
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.5);
	ALBEDO = c;
	METALLIC = 0.3;
	ROUGHNESS = 0.3;
	EMISSION = vec3(0.8, 0.88, 1.0) * (rim * 0.35 + edge * 0.5) + c * 0.2 + vec3(0.9, 0.96, 1.0) * run * (0.5 + edge) + c * gold * 0.25 + vec3(0.7, 0.85, 1.0) * hot * 0.8;
	float near = smoothstep(3.0, 1.5, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

# the star: each face of it takes the light its own way, white gold at the heart
const STAR := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float side = 0.5 + 0.5 * dot(normalize(NORMAL), normalize(vec3(0.7, 0.6, 0.3)));
	float far = length(p.xy);
	vec3 c = mix(vec3(0.5, 0.62, 0.95), vec3(1.0, 0.97, 0.88), smoothstep(0.35, 0.8, side));
	ALBEDO = mix(vec3(1.0, 0.93, 0.72) * 1.3, c, smoothstep(0.1, 0.5, far));
}"

static var _mesh: Array = []    # the pieces of the right horn: [mesh, its middle]
static var _star_mesh: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var steel: ShaderMaterial
var moon: Node3D
var horns: Array = []           # right, left
var star: MeshInstance3D
var landed := false
var struck := false
var face := 0.0

static func call_down(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Crescent3D:
	var s := Crescent3D.new()
	s.tint = MOON
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.steel = Ships3D._mat("bali_steel", STEEL)
	s._forge()
	who.cast(s.show_t + FALL + HUSH + SHUT + HOLD + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "fall", "stand"]:
		unmark()
		moon.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"fall":
			_fall()
		"stand":
			_stand()
		"leave":
			if star.visible:
				# the star opens, holds its breath and is gone
				var k := clock / 0.5
				star.scale = Vector3.ONE * maxf(0.01, (1.5 if own else 0.85) * smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(0.45, 1.0, k)))
				star.rotation.z = clock * 1.6
				star.visible = k < 1.0
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.6:
		dark = move_toward(dark, 0.0, dt * 1.4)
	day(NIGHT, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
				var d := at_me() - pt
				face = atan2(d.x, d.z) if d.length() > 0.3 else f.holder.global_rotation.y
				if not own:
					face += PI     # he looks the other way: the same side to both
				face += 0.16
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("fall")
		moon.visible = true
		f.cur = ""
		f.play("skill1", 1.2, 0.1)
		Sfx.play("crescent_fall")

## The steel: two horns, each in pieces that lie together until it breaks.
func _forge() -> void:
	if _mesh.is_empty():
		for i in PARTS:
			_mesh.append(_piece(float(i) / PARTS, float(i + 1) / PARTS))
		_star_mesh = _star(8, 1.0, 0.4, 0.3)
	moon = Node3D.new()
	add_child(moon)
	moon.visible = false
	moon.scale = Vector3.ONE * (1.34 if own else 1.08)
	for side: float in [1.0, -1.0]:
		var h := Node3D.new()
		moon.add_child(h)
		h.position = Vector3(0, PIVOT, 0.06 * side)     # one passes before the other
		var turn := Node3D.new()
		h.add_child(turn)
		turn.scale = Vector3(side, 1, 1)
		for m: Array in _mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = m[0]
			mi.material_override = steel
			turn.add_child(mi)
			mi.position = (m[1] as Vector3) - Vector3(0, PIVOT, 0)
		horns.append(h)
	star = MeshInstance3D.new()
	star.mesh = _star_mesh
	star.material_override = Ships3D._mat("bali_star", STAR)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.visible = false
	add_child(star)

static func _at(t: float) -> Array:
	# the back and the edge of the right horn at t, foot to tip
	var ty := (R_OUT * R_OUT - R_IN * R_IN + LIFT * LIFT) / (2.0 * LIFT)
	var tx := sqrt(R_OUT * R_OUT - ty * ty)
	var a := lerpf(-PI * 0.5, atan2(ty, tx), t)
	var b := lerpf(-PI * 0.5, atan2(ty - LIFT, tx), t)
	return [Vector3(cos(a) * R_OUT, MID + sin(a) * R_OUT, 0), Vector3(cos(b) * R_IN, MID + LIFT + sin(b) * R_IN, 0)]

static func _piece(t0: float, t1: float) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var c0: Array = _at((t0 + t1) * 0.5)
	var mid: Vector3 = ((c0[0] as Vector3) + (c0[1] as Vector3)) * 0.5
	var n := 3
	# across: a thick back, a ridge, a thin edge
	var cross := [[0.0, 0.08], [0.1, 0.17], [0.36, 0.2], [1.0, 0.0]]
	var at := func(t: float, j: int, z: float) -> Vector3:
		var e: Array = _at(t)
		var w := (e[0] as Vector3).distance_to(e[1]) / 1.4
		var p: Vector3 = (e[0] as Vector3).lerp(e[1], cross[j][0])
		return Vector3(p.x, p.y, float(cross[j][1]) * (0.25 + 0.75 * w) * z) - mid
	var put := func(t: float, j: int, z: float) -> void:
		st.set_uv(Vector2(t, cross[j][0]))
		st.add_vertex(at.call(t, j, z))
	for i in n:
		var a := lerpf(t0, t1, float(i) / n)
		var b := lerpf(t0, t1, float(i + 1) / n)
		for z: float in [1.0, -1.0]:
			for j in 3:
				var q := [[a, j], [b, j], [b, j + 1], [a, j], [b, j + 1], [a, j + 1]]
				if z < 0.0:
					q.reverse()
				for v: Array in q:
					put.call(v[0], v[1], z)
		for v: Array in [[a, 1.0], [a, -1.0], [b, -1.0], [a, 1.0], [b, -1.0], [b, 1.0]]:
			put.call(v[0], 0, v[1])
	# the two ends, seen when it breaks
	for e: Array in [[t0, 1.0], [t1, -1.0]]:
		for j in 3:
			for v: Array in [[j, 1.0], [j, -1.0], [j + 1, -1.0], [j, 1.0], [j + 1, -1.0], [j + 1, 1.0]]:
				put.call(e[0], v[0], v[1])
	st.generate_normals()
	return [st.commit(), mid]

## A solid star: thick in the middle, sharp at its points.
static func _star(points: int, far: float, near: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := points * 2
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var ra := far if i % 2 == 0 else near
		var rb := near if i % 2 == 0 else far
		var p := Vector3(sin(a) * ra, cos(a) * ra, 0)
		var q := Vector3(sin(b) * rb, cos(b) * rb, 0)
		for v: Vector3 in [Vector3(0, 0, thick), p, q, Vector3(0, 0, -thick), q, p]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _open(a: float) -> void:
	# the right horn turns to the left, the left one to the right
	(horns[0] as Node3D).rotation.z = a
	(horns[1] as Node3D).rotation.z = -a

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	moon.global_position = pt + Vector3(0, 12.0 * (1.0 - k * k), 0)
	moon.rotation.y = face + TAU * 0.75 * (1.0 - k)
	_open(0.0)
	if k >= 1.0:
		go("stand")
		Sfx.play("crescent_land")
		war.shake = maxf(war.shake, 0.6)
		Bits3D.rocks(world, pt, 1.9, 7 if own else 3)
		for i in 6:
			var a := TAU * i / 6.0
			Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.3, 11, 1.5)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))

func _stand() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / HUSH, 0.0, 1.0)
	var shut := clampf((clock - HUSH) / SHUT, 0.0, 1.0)
	moon.global_position = pt
	moon.rotation.y = face + 0.03 * sin(clock * 50.0) * (1.0 - k) * (1.0 - k)
	steel.set_shader_parameter("gleam", lerpf(-0.1, 1.15, k))
	_open(lerpf(0.0, -0.17, smoothstep(0.1, 0.9, k)) if shut <= 0.0 else lerpf(-0.17, CLOSE, shut * shut))
	if shut > 0.0 and not struck:
		struck = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("crescent_shut")
		Sfx.play("swing_heavy")
	if clock >= HUSH + SHUT + HOLD:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.9)
	var mid := pt + Vector3(0, 1.9 if own else 2.3, 0)
	Bits3D.flash(world, mid, MOON, 6.0, 0.4)
	Bits3D.sparks(world, mid, Vector3.UP, Color(0.85, 0.93, 1.0), 26, 9.0)
	Bits3D.ring(world, pt + Vector3(0, 0.08, 0), MOON, CATCH * 1.25, 0.4)
	star.visible = true
	star.global_position = mid + (at_me() - pt).normalized() * (0.6 if own else -0.6)
	star.global_rotation = Vector3(0, face, 0)
	star.scale = Vector3.ONE * 0.01
	# the horns break where their pieces met
	var bits := Ships3D._mat("bali_steel", STEEL)
	bits.set_shader_parameter("hot", 1.0)
	create_tween().tween_property(bits, "shader_parameter/hot", 0.0, 0.8)
	var toward := at_me() - pt
	toward = toward.normalized() if toward.length() > 0.2 else Vector3.BACK
	for h: Node3D in horns:
		var i := 0
		for mi: MeshInstance3D in h.get_child(0).get_children():
			i += 1
			var at := mi.global_position
			if at.y < 0.1 or (Bits3D.lite and i % 2 == 0):
				continue
			var o := at - pt
			o.y = 0
			o = o.normalized() if o.length() > 0.2 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
			if not own and o.dot(-toward) > 0.5:
				o = -o          # not into the eyes of the one who is hit
			for two in 2:
				_fling(mi.mesh, bits, at, (o * randf_range(2.0, 5.0) + Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 6.5), randf_range(-1.5, 1.5))), randf_range(0.35, 0.75) * (1.0 if own else 0.75))
	moon.visible = false
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	day(NIGHT, 0.0)
