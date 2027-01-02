class_name Raid3D
extends Ult3D
## Ta'abbata Sharran's first ultimate, "Night Raid": he outran horses, and he raided on foot and
## by night. It goes dark and he is gone. Something runs round the opponent, faster than the eye,
## and khanjars fly in from every side and stay in the sand ("cut"). Then it is still, and he
## goes through the ring once, home to where he stood ("mult", "down").

const CATCH := 3.0
const FAR := 4.6        # he runs this far out
const RAID := 1.3
const KNIVES := 10
const LAPS := 2.1
const FLY := 0.2        # a khanjar from side to side
const HUSH := 0.36
const PASS := 0.15
const GREEN := Color(0.32, 0.95, 0.5)
const NIGHT := {"back": Color(0.012, 0.02, 0.05), "amb": Color(0.36, 0.5, 0.75), "amb_e": 0.4,
	"fog": Color(0.05, 0.09, 0.15), "sun": Color(0.55, 0.72, 1.0), "sun_e": 0.5, "ring": Color(0.08, 0.12, 0.24)}

static var _blade_moon: ArrayMesh
static var _trail: ArrayMesh
var pt := Vector3.ZERO
var way := Vector3.FORWARD
var fixed := false
var dark := 0.0
var spin := 1.0
var turn := 0.0
var run: Array = []       # him, and what the eye keeps of him: {"n", "mats", "lag", "gone"}
var trail: MeshInstance3D
var trail_m: ShaderMaterial
var knives: Array = []    # {"n", "t", "a", "b", "roll", "in"}
var nicked := false
var away := false         # his own body is out of sight
var slash: Array = []

# what is left in the air where he ran: threads that end in nothing
const WAKE := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.32, 0.95, 0.5);
uniform float show = 0.0;
varying vec2 w;
void vertex() { w = UV; }
void fragment() {
	// torn threads, none as long, as thick or as high as the next
	float y = w.y * 9.0 + 0.5 * sin(w.x * 9.0 + w.y * 4.0) + 0.3 * sin(w.x * 23.0);
	float row = floor(y);
	float own = fract(sin(row * 12.99) * 437.5);
	float thin = abs(fract(y) - 0.5) * 2.0 / (0.35 + 0.65 * fract(own * 7.3));
	float k = smoothstep(0.15 + 0.6 * own, 1.0, w.x) * smoothstep(1.0, 0.93, w.x) * show;
	float dots = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	float near = smoothstep(3.2, 1.8, length(VERTEX));
	if (thin > k * 0.42 || k * (1.0 - near) <= dots * 0.6) discard;
	ALBEDO = mix(col * 0.55, vec3(0.75, 1.0, 0.85), k * k);
}"

const SLASH := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.32, 0.95, 0.5);
uniform float show = 0.0;     // it opens from one end to the other
uniform float fade = 0.0;
varying vec2 w;
void vertex() { w = UV; }
void fragment() {
	float dots = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	if (w.x > show || fade > dots * 0.99 + 0.005) discard;
	ALBEDO = mix(vec3(0.96, 1.0, 0.98), col * 0.8, smoothstep(0.25, 1.0, w.y));
}"

static func ride(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Raid3D:
	var s := Raid3D.new()
	s.tint = GREEN
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.spin = -1.0 if randf() < 0.5 else 1.0
	who.cast(s.show_t + RAID + HUSH + PASS + 0.4)
	who.play("guard", 1.0, 0.18)
	Sfx.play("raid_night")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "raid", "hush", "pass"]:
		unmark()
		_back()
		go("leave")
	match phase:
		"come":
			_come(dt)
		"raid":
			_raid()
		"hush":
			_hush()
		"pass":
			_pass()
		"leave":
			for s: Array in slash:
				(s[1] as ShaderMaterial).set_shader_parameter("fade", clampf((clock - 0.22) * 3.2, 0.0, 1.0))
			for k: Dictionary in knives:
				if clock > 0.9 and is_instance_valid(k["n"]):
					(k["n"] as Node3D).position.y -= dt * 1.6
			if clock > 1.5:
				queue_free()
	_runners(dt)
	_knives(dt)
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.8)
	elif clock > 0.35:
		dark = move_toward(dark, 0.0, dt * 1.3)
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
				var d := pt - at_me()
				way = d.normalized() if d.length() > 0.3 else f.forward()
				turn = atan2(-way.x, -way.z)
	if run.size() < 4 and k > 0.12 * run.size():
		_runner(run.size())
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("raid")
		_away()
		Sfx.play("raid_run")

func _away() -> void:
	away = true
	f.holder.visible = false
	Bits3D.dirt(world, at_me(), 14, 1.3)

func _back() -> void:
	if away and is_instance_valid(f.holder):
		f.holder.visible = true
	away = false

## The first is he himself, the others are what is still seen where he was.
func _runner(i: int) -> void:
	var n := Char3D.build(f.id)
	n.visible = false
	add_child(n)
	var ap: AnimationPlayer = n.get_meta("anim")
	ap.play("run")
	ap.speed_scale = 2.4
	ap.seek(0.06 * i, true)
	var mats: Array = []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := Ships3D._mat("raid_shade", Duels3D.SHADE)
		m.set_shader_parameter("ink", Vector3(0.03, 0.15, 0.1))
		m.set_shader_parameter("edge", Vector3(0.2, 0.75, 0.42))
		m.set_shader_parameter("glow", 0.5 - 0.06 * i)
		m.set_shader_parameter("gone", 0.18 * i)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mats.append(m)
	run.append({"n": n, "mats": mats, "lag": 0.46 * i, "gone": 0.18 * i, "ap": ap})
	if i == 0:
		if _trail == null:
			_trail = _wake()
		trail_m = Ships3D._mat("raid_wake", WAKE)
		trail = MeshInstance3D.new()
		trail.mesh = _trail
		trail.material_override = trail_m
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.visible = false
		add_child(trail)

func _round(a: float, r: float) -> Vector3:
	var p := pt + Vector3(sin(a), 0, cos(a)) * r
	var flat := Vector2(p.x, p.z).limit_length(13.4 if war.ARENA_R < 100.0 else 9999.0)     # an open field has no wall
	return Vector3(flat.x, 0, flat.y)

## Where he is on his way round, k 0..1 of the raid; he begins and ends behind the opponent's back.
func _angle(k: float) -> float:
	return turn + spin * TAU * LAPS * (1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 1.25))

func _runners(dt: float) -> void:
	var on := phase == "raid"
	var k := clock / RAID
	for s: Dictionary in run:
		var n: Node3D = s["n"]
		n.visible = on
		if on:
			var a := _angle(k) - spin * float(s["lag"])
			var r := FAR + 0.25 * sin(k * 21.0)
			n.global_position = _round(a, r)
			var ahead := _round(a + spin * 0.05, r) - n.global_position
			if ahead.length() > 0.001:
				n.rotation = Vector3(0, atan2(ahead.x, ahead.z), 0)
				n.rotate_object_local(Vector3.FORWARD, 0.36 * spin)     # he leans into the turn
	if is_instance_valid(trail):
		trail.visible = on or (phase == "hush" and clock < 0.25)
		# (written as one basis: a node with a mirrored scale cannot be turned by its rotation)
		trail.global_transform = Transform3D(Basis(Vector3.UP, _angle(k if on else 1.0)) * Basis.from_scale(Vector3(FAR * spin, 1.0, FAR)), pt)
		trail_m.set_shader_parameter("show", clampf(k * 5.0, 0.0, 1.0) if on else 1.0 - clock * 4.0)
	if on and Engine.get_process_frames() % (4 if Bits3D.lite else 2) == 0:
		Bits3D.dirt(world, _round(_angle(k), FAR), 4, 0.9)

func _raid() -> void:
	mark(pt, CATCH, 1.0)
	var next := RAID * (0.12 + 0.8 * float(knives.size()) / KNIVES)
	if knives.size() < KNIVES and clock >= next:
		_throw(_angle(clock / RAID))
	if clock >= RAID:
		go("hush")
		Sfx.play("raid_hush")

## From where he runs, past the opponent's ribs, into the sand on the other side.
func _throw(a: float) -> void:
	var n := Scroll3D.big_blade(f, randf_range(1.5, 1.85))
	add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_surface_override_material(0) as BaseMaterial3D
		if m != null:
			m.emission = Color(0.75, 1.0, 0.85)
			m.emission_energy_multiplier = 1.5
	var off := randf_range(-0.55, 0.55)
	var from := _round(a, FAR - 0.3) + Vector3(0, randf_range(1.0, 1.7), 0)
	var d := (pt - from)
	d.y = 0
	d = d.normalized()
	var to := pt + d * randf_range(2.1, 3.1) + d.cross(Vector3.UP) * off * 1.6
	knives.append({"n": n, "t": 0.0, "a": from, "b": Vector3(to.x, randf_range(0.38, 0.5), to.z), "d": d, "roll": randf_range(1.5, 2.6), "in": false, "lean": randf_range(0.5, 1.0)})
	n.global_position = from
	Sfx.play("raid_knife")

func _knives(dt: float) -> void:
	for k: Dictionary in knives:
		if k["in"] or not is_instance_valid(k["n"]):
			continue
		k["t"] = float(k["t"]) + dt
		var x := clampf(float(k["t"]) / FLY, 0.0, 1.0)
		var n: Node3D = k["n"]
		var d: Vector3 = k["d"]
		var side := d.cross(Vector3.UP).normalized()
		n.global_position = (k["a"] as Vector3).lerp(k["b"], x) + Vector3(0, 0.25 * sin(x * PI), 0)
		# its point ends down in the sand, the handle leans back to where it came from
		var last := Basis(side, PI - float(k["lean"]))
		n.global_basis = Basis(side, -TAU * float(k["roll"]) * (1.0 - x)) * last * Basis(Vector3.UP, atan2(side.x, side.z))
		if x >= 1.0:
			k["in"] = true
			Bits3D.dirt(world, Vector3(n.global_position.x, 0, n.global_position.z), 6, 0.9)
			Bits3D.sparks(world, n.global_position, Vector3.UP, GREEN, 5, 3.5)
			if knives.size() >= KNIVES / 2 and not nicked:
				nicked = true
				war.shake = maxf(war.shake, 0.3)
				war._volley_hits(f, pt, CATCH, float(u["cut"]))

func _hush() -> void:
	mark(pt, CATCH, 1.0)
	if clock >= HUSH:
		go("pass")
		_back()
		Sfx.play("raid_pass")
		f.cur = ""
		f.play("heavy", 2.0, 0.02)
		f.anim.seek(0.45, true)
		for i in 2:
			_slash(i)

## Two long cuts hang where he went through.
func _slash(i: int) -> void:
	if _blade_moon == null:
		_blade_moon = Duels3D._moon(2.5, 0.62)
	var m := Ships3D._mat("raid_slash", SLASH)
	var mi := MeshInstance3D.new()
	mi.mesh = _blade_moon
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# the arc stands across the picture, its hollow towards the ground on one side
	var side := way.cross(Vector3.UP).normalized()
	var roll := (0.62 if i == 0 else -0.62) + randf_range(-0.12, 0.12)
	var x := (side * cos(roll) + Vector3.UP * sin(roll)).normalized()
	var z := way.cross(x).normalized()
	mi.global_transform = Transform3D(Basis(x, way, x.cross(way)).orthonormalized(), pt + Vector3(0, 1.35, 0) - x.cross(way) * 1.7 + way * 0.25 * (i * 2 - 1))
	slash.append([mi, m])

func _pass() -> void:
	mark(pt, CATCH, 1.0)
	for i in slash.size():
		(slash[i][1] as ShaderMaterial).set_shader_parameter("show", clampf((clock - 0.05 * i) / (PASS - 0.05), 0.0, 1.0))
	if clock >= PASS:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("raid_cut")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.9)
	var mid := pt + Vector3(0, 1.3, 0)
	Bits3D.flash(world, mid, GREEN, 6.0, 0.4)
	Bits3D.sparks(world, mid, Vector3.UP, Color(0.8, 1.0, 0.88), 28, 9.0)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), GREEN, CATCH * 1.3, 0.4)
	for i in 6:
		var a := TAU * i / 6.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.3, 10, 1.5)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## A band that ends at angle 0 and begins two thirds of a turn behind it, unit radius.
static func _wake() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n:
		for v: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var x := float(i + v[0]) / n
			var a := -TAU * 0.62 * (1.0 - x)
			st.set_uv(Vector2(x, v[1]))
			st.add_vertex(Vector3(sin(a), 0.25 + 1.75 * float(v[1]), cos(a)))
	return st.commit()

func _exit_tree() -> void:
	_back()
	day(NIGHT, 0.0)
