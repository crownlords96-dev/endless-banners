class_name Cavalry3D
extends Ult3D
## Cao Cao's ultimate, "Tiger-Leopard Cavalry": the guard horsemen he led himself. The sand
## shakes, a wall of dust rises at the side of the arena, a wedge of armoured riders bursts out
## of it, the lances come down, and they ride straight over the opponent. Step out of the ring
## or jump as they pass.
##
## One rider and horse is assets/3d/fx/cao_cao_ult_rider.glb (tools/b3d_cavalry.py); every joint
## turns about its own x axis, so the gallop is written here as angles, each horse in its own beat.

const CATCH := 3.0
const SIZE := 1.3
const SPEED := 15.5
const RUN := 11.5             # metres they come from
const PAST := 7.5             # and ride on behind him
const EDGE := 13.0
const AIM := 0.95             # radians between their way and the line of the two fighters
const SEAT := Vector3(0, 1.62, -0.04)
const WEDGE := [Vector2(0, 0), Vector2(1.45, 1.9), Vector2(-1.45, 2.1), Vector2(2.9, 4.0), Vector2(-2.9, 4.3)]   # aside, behind
const SAND := Color(0.95, 0.72, 0.42)
const STORM := {"back": Color(0.5, 0.42, 0.33), "amb": Color(0.72, 0.67, 0.6), "amb_e": 0.66, "fog": Color(0.66, 0.56, 0.44),
	"sun": Color(1.0, 0.9, 0.76), "sun_e": 0.95, "ring": Color(0.74, 0.66, 0.56)}

## Near the opponent's own eyes they thin out; "gone" 1 = still inside the dust.
const THIN := "uniform float gone = 0.0;
bool thin(vec2 px, float far) {
	return fract(52.98 * fract(dot(px, vec2(0.0671, 0.00584)))) >= min(smoothstep(1.2, 3.2, far), 1.0 - gone);
}"
const COAT := "shader_type spatial;
" + THIN + "
void fragment() {
	if (thin(FRAGCOORD.xy, length(VERTEX))) discard;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.55;
	EMISSION = vec3(0.55, 0.4, 0.25) * rim * 0.28;
}"
const STEEL := "shader_type spatial;
" + THIN + "
void fragment() {
	if (thin(FRAGCOORD.xy, length(VERTEX))) discard;
	vec3 c = COLOR.rgb;
	float gold = smoothstep(0.1, 0.25, c.r - c.b);
	float blade = smoothstep(0.55, 0.7, c.b);
	// small plates laced in rows, each row lies over the next
	vec2 p = UV * vec2(17.0, 13.0);
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 q = fract(p);
	float gap = smoothstep(0.0, 0.1, q.x) * smoothstep(1.0, 0.9, q.x);
	float lap = mix(0.3, 1.25, q.y) * mix(0.35, 1.0, gap);
	float lace = smoothstep(0.13, 0.08, length((q - vec2(0.5, 0.78)) * vec2(1.0, 1.25)));
	float plates = (1.0 - gold) * (1.0 - blade);
	vec3 a = mix(c, c * lap, plates);
	a = mix(a, vec3(0.5, 0.05, 0.04), lace * plates);
	vec3 n = normalize(NORMAL);
	// no mirror in the arena: a sky above and sand below are painted in
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW), n), 0.0)).xyz;
	vec3 sky = mix(vec3(0.34, 0.2, 0.1), vec3(0.85, 0.88, 0.95), smoothstep(-0.15, 0.55, r.y));
	ALBEDO = a;
	METALLIC = 0.35;
	ROUGHNESS = 0.34;
	EMISSION = a * sky * mix(1.35, 0.5, gold) * (1.0 - lace * plates);
}"
const CLOTH := "shader_type spatial;
render_mode cull_disabled;
" + THIN + "
uniform float beat = 0.0;
void vertex() {
	VERTEX += NORMAL * 0.05 * sin(TIME * 15.0 + beat + VERTEX.z * 7.0 + VERTEX.y * 5.0);
}
void fragment() {
	if (thin(FRAGCOORD.xy, length(VERTEX))) discard;
	ALBEDO = COLOR.rgb * 1.7;
	ROUGHNESS = 0.8;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = COLOR.rgb * 0.4;
}"
## A ball of dust: INSTANCE_CUSTOM is (its age 0..1, seed, -, -).
const DUST := "shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;
varying float age;
varying float seed;
varying vec3 p;
float h3(vec3 v) { v = fract(v * vec3(0.1031, 0.1130, 0.0973)); v += dot(v, v.yzx + 33.3); return fract((v.x + v.y) * v.z); }
float n3(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	age = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y * 50.0;
	p = VERTEX;
	VERTEX += NORMAL * (n3(VERTEX * 2.1 + seed) - 0.4) * 0.75;
}
void fragment() {
	float n = n3(p * 2.1 + seed) * 0.65 + n3(p * 5.5 + seed) * 0.35;
	float keep = (1.0 - smoothstep(0.35, 1.0, age)) * 0.9 * smoothstep(1.2, 4.0, length(VERTEX));
	float edge = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float g = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	if (g * 0.45 + n * 0.55 > keep * (0.45 + 0.75 * edge)) discard;
	ALBEDO = mix(vec3(0.43, 0.29, 0.17), vec3(0.8, 0.61, 0.4), n);
	ROUGHNESS = 1.0;
}"

var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var dir := Vector3.FORWARD
var from := Vector3.ZERO
var span := 0.0               # metres to the opponent's ring
var gone_at := 0.0            # metres they ride in all
var at := 0.0                 # how far the first one has come
var riders: Array = []
var cut_done := false
var struck := false
var dust: MultiMesh
var puffs: Array = []         # [place, speed, born, lives, size, seed]
var next := 0
var tick := 0.0
var now := 0.0

class Rider:
	var root: Node3D
	var sk: Skeleton3D
	var idx := {}
	var rest := {}
	var mats: Array = []
	var off := Vector2.ZERO
	var gait := 0.0
	var beat := 1.0
	var lance := 1.0          # 1 up, 0 levelled
	var pace := 1.0
	var steps := 0

	func bend(n: String, a: float) -> void:
		var r: Array = rest[n]
		sk.set_bone_pose_rotation(idx[n], (r[0] as Quaternion) * Quaternion(r[1] as Vector3, a))

static func ride_out(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Cavalry3D:
	var s := Cavalry3D.new()
	s.tint = SAND
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._muster(String(def["model"]))
	s._dust()
	who.cast(s.show_t + 1.5)
	who.play("guard", 1.0, 0.18)
	Sfx.play("cavalry_come")
	return s

func _muster(path: String) -> void:
	var ps := load(path) as PackedScene
	for i in 3 if Bits3D.lite else 5:
		var r := Rider.new()
		r.root = ps.instantiate()
		r.root.visible = false
		r.root.scale = Vector3.ONE * SIZE
		add_child(r.root)
		r.sk = r.root.find_children("*", "Skeleton3D", true, false)[0]
		for b in r.sk.get_bone_count():
			var n := r.sk.get_bone_name(b)
			r.idx[n] = b
			var g := r.sk.get_bone_global_rest(b).basis.orthonormalized()
			r.rest[n] = [r.sk.get_bone_rest(b).basis.get_rotation_quaternion(), (g.inverse() * Vector3.RIGHT).normalized()]
		for mi: MeshInstance3D in r.root.find_children("*", "MeshInstance3D", true, false):
			mi.custom_aabb = AABB(Vector3(-3, -2, -4), Vector3(6, 7, 9))
			for k in mi.mesh.get_surface_count():
				var nm := String(mi.mesh.surface_get_material(k).resource_name)
				var m := Ships3D._mat("cav_" + nm, {"steel": STEEL, "cloth": CLOTH}.get(nm, COAT)).duplicate() as ShaderMaterial
				if nm == "cloth":
					m.set_shader_parameter("beat", i * 1.7)
				mi.set_surface_override_material(k, m)
				r.mats.append(m)
		r.off = WEDGE[i]
		r.gait = fposmod(i * 0.37, 1.0)
		r.beat = 1.0 + 0.07 * (i % 3 - 1)
		riders.append(r)

func _dust() -> void:
	var sm := SphereMesh.new()
	sm.radial_segments = 14
	sm.rings = 8
	sm.radius = 1.0
	sm.height = 2.0
	dust = MultiMesh.new()
	dust.transform_format = MultiMesh.TRANSFORM_3D
	dust.use_custom_data = true
	dust.mesh = sm
	dust.instance_count = 34 if Bits3D.lite else 64
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = dust
	mi.material_override = Ships3D._mat("cav_dust", DUST)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 12, 32))
	add_child(mi)
	for i in dust.instance_count:
		puffs.append([Vector3.ZERO, Vector3.ZERO, -9.0, 1.0, 0.0, randf()])
		dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))

func _puff(p: Vector3, v: Vector3, lives: float, size: float) -> void:
	puffs[next] = [p, v, now, lives, size, randf()]
	next = (next + 1) % puffs.size()

func _blow_dust() -> void:
	for i in puffs.size():
		var q: Array = puffs[i]
		var a := (now - float(q[2])) / float(q[3])
		if a >= 1.0:
			if float(q[4]) > 0.0:
				q[4] = 0.0
				dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
			continue
		var w := float(q[4]) * (0.45 + 0.75 * sqrt(a))
		var p: Vector3 = (q[0] as Vector3) + (q[1] as Vector3) * (1.0 - exp(-a * 2.2)) * 0.5
		dust.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(q[5]) * TAU).scaled(Vector3(w, w * 0.8, w)), p + Vector3(0, w * 0.35, 0)))
		dust.set_instance_custom_data(i, Color(a, float(q[5]), 0, 0))

func _process(dt: float) -> void:
	clock += dt
	now += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase == "come":
		unmark()
		go("leave")
	match phase:
		"come":
			_come(dt)
		"ride":
			_ride(dt)
		"leave":
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.2:
		dark = move_toward(dark, 0.0, dt * 1.2)
	day(STORM, dark)
	_blow_dust()

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.45:
			var to := settle(pt, clock - show_t * 0.45)
			if to != Vector3.INF:
				pt = to
				fixed = true
				_line_up()
	else:
		# the wall of dust they come out of, and the first of them in it
		tick -= dt
		if tick <= 0.0:
			tick = 0.05
			var side := Vector3(dir.z, 0, -dir.x)
			for i in 2:
				_puff(from + side * randf_range(-3.6, 3.6) + dir * randf_range(-1.0, 1.6), Vector3(0, randf_range(0.6, 1.8), 0) + dir * 2.0, randf_range(0.9, 1.5), randf_range(1.2, 2.0))
		war.shake = maxf(war.shake, 0.16 * k)
		for r: Rider in riders:
			r.root.visible = true
			_place(r, lerpf(-2.6, 0.0, (k - 0.45) / 0.55), dt, 0.9)
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("ride")
		unmark()
		f.cur = ""
		f.play("skill1", 1.3, 0.1)
		Sfx.play("cavalry_charge")

## Where they come from: aslant over the opponent, from the side that has more room, so both
## players see the horses from the side and nobody has them in his back.
func _line_up() -> void:
	var line := pt - at_me()
	line.y = 0.0
	if line.length() < 0.3:
		line = f.forward()
	line = line.normalized()
	var best := -1.0
	for s in [-1.0, 1.0]:      # 1st: from the caster's left, where no button covers them
		var d := line.rotated(Vector3.UP, AIM * s)
		var room := minf(RUN, _room(pt, -d))
		if room > best + 2.5:
			best = room
			dir = d
	from = pt - dir * best
	span = best
	gone_at = span + minf(PAST, _room(pt, dir))
	# who would ride over Cao Cao himself keeps a lane beside him
	var side := Vector3(dir.z, 0, -dir.x)
	var me := (at_me() - pt).dot(side)
	for r: Rider in riders:
		if absf(r.off.x - me) < 1.5:
			r.off.x = me + 1.5 * (1.0 if r.off.x >= me and me < 2.0 or me < -2.0 else -1.0)

## Metres from here to the arena's wall.
func _room(p: Vector3, d: Vector3) -> float:
	var b := p.dot(d)
	return maxf(1.0, -b + sqrt(maxf(0.0, b * b - p.length_squared() + EDGE * EDGE)))

func _ride(dt: float) -> void:
	at += SPEED * minf(1.0, 0.55 + clock * 1.6) * dt
	var left := 0
	for r: Rider in riders:
		if at - r.off.y < gone_at:
			left += 1
			_place(r, at, dt, 1.0)
		elif r.root.visible:
			r.root.visible = false
			for i in 3:
				_puff(r.root.global_position + Vector3(randf_range(-1, 1), 0.4, randf_range(-1, 1)), dir * 4.0 + Vector3(0, 1.0, 0), 1.0, 1.7)
	# level the lances in the last metres
	for r: Rider in riders:
		r.lance = move_toward(r.lance, 0.0, dt * 3.4)
	war.shake = maxf(war.shake, 0.3)
	# the first lance reaches him ("cut"), then the whole wedge goes over him
	if not cut_done and at > span - 2.3 * SIZE:
		cut_done = true
		war._volley_hits(f, pt, CATCH, float(u["cut"]))
		Bits3D.sparks(world, pt + Vector3(0, 1.3, 0), -dir, Color(1.0, 0.85, 0.6), 16, 6.0)
	if not struck and at > span + 0.5:
		struck = true
		_blow()
	if left == 0:
		go("leave")

func _blow() -> void:
	Sfx.play("cavalry_trample")
	Sfx.play("hit_heavy")
	war.shake = 1.1
	Bits3D.ring(world, pt + Vector3(0, 0.12, 0), SAND, 4.2, 0.5)
	for i in 10:
		var a := TAU * i / 10.0
		var o := Vector3(cos(a), 0, sin(a))
		Bits3D.dirt(world, pt + o * 1.3, 12, 1.9)
		_puff(pt + o * 0.9, o * 5.0 + dir * 4.0 + Vector3(0, 1.2, 0), randf_range(0.9, 1.3), randf_range(0.9, 1.5))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## One horse at `run` metres of the way, in full gallop.
func _place(r: Rider, run: float, dt: float, pace: float) -> void:
	var go_on := run - r.off.y
	var gone := maxf(1.0 - smoothstep(-2.2, 1.2, go_on), smoothstep(gone_at - 2.6, gone_at - 0.3, go_on))
	for m: ShaderMaterial in r.mats:
		m.set_shader_parameter("gone", gone)
	var sk := r.sk
	r.gait += dt * 2.75 * r.beat
	var g := pace
	var t := now + r.off.x
	var th := fposmod(r.gait, 1.0) * TAU
	var rock := sin(th) * g
	r.bend("body", rock * 0.13)
	r.bend("chest", -rock * 0.1)
	r.bend("neck1", 0.28 * g - rock * 0.16)
	r.bend("neck2", 0.14 * g - rock * 0.08)
	r.bend("head", -0.3 * g + rock * 0.1)
	r.bend("tail1", g * 0.55 + sin(t * 9.0) * 0.1)
	r.bend("tail2", g * 0.3 + sin(t * 9.0 - 0.9) * 0.16)
	r.bend("tail3", g * 0.25 + sin(t * 9.0 - 1.8) * 0.2)
	for leg: Array in [["f", "L", 0.5], ["f", "R", 0.62], ["h", "L", 0.0], ["h", "R", 0.13]]:
		var a := th - float(leg[2]) * TAU
		var swing := cos(a)
		var fold := maxf(0.0, -sin(a)) * g
		var s := String(leg[1])
		if leg[0] == "f":
			r.bend("f1" + s, -0.52 * swing * g)
			r.bend("f2" + s, -0.3 * swing * g - 0.62 * fold)
			r.bend("f3" + s, 1.75 * fold)
			r.bend("f4" + s, 0.7 * fold)
		else:
			r.bend("h1" + s, (-0.62 * swing - 0.12) * g)
			r.bend("h2" + s, 0.55 * fold + 0.1 * swing * g)
			r.bend("h3" + s, -0.75 * fold)
			r.bend("h4" + s, 0.9 * fold)
	# he leans into the charge, the lance sinks from the sky to the opponent's chest
	var lean := lerpf(0.42, 0.1, r.lance)
	r.bend("torso", lean - rock * 0.1)
	r.bend("helm", -lean * 0.6 + rock * 0.06)
	r.bend("armR", -1.25 * smoothstep(0.0, 1.0, r.lance) - lean + 0.13 + rock * 0.03)
	r.bend("cape1", 0.5 * g + sin(t * 11.0) * 0.12)
	r.bend("cape2", 0.25 + sin(t * 11.0 - 1.1) * 0.2)
	var low := INF
	for n in ["f4L", "f4R", "h4L", "h4R"]:
		var gr := sk.get_bone_global_rest(r.idx[n])
		low = minf(low, (sk.transform * sk.get_bone_global_pose(r.idx[n]) * (gr.affine_inverse() * Vector3(gr.origin.x, 0.0, gr.origin.z))).y)
	var hop := maxf(0.0, sin(th + 0.6)) * 0.16 * g
	r.root.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)).scaled(Vector3.ONE * SIZE)
	var side := Vector3(dir.z, 0, -dir.x)
	var p := from + dir * go_on + side * r.off.x
	r.root.global_position = Vector3(p.x, (hop - low) * SIZE, p.z)
	# sand flies where the hooves strike, twice a stride
	var n2 := int(r.gait * 2.0)
	if n2 != r.steps and go_on > 0.0 and gone < 0.6:
		r.steps = n2
		Bits3D.dirt(world, Vector3(p.x, 0.05, p.z) - dir * 0.6, 7, 1.25)
		_puff(Vector3(p.x, 0.1, p.z) - dir * 1.1, -dir * 1.5 + Vector3(0, 0.9, 0), randf_range(0.7, 1.1), randf_range(0.6, 1.0))

func _exit_tree() -> void:
	day(STORM, 0.0)
