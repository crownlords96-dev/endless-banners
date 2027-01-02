class_name Ghoul3D
extends Ult3D
## Ta'abbata Sharran's second ultimate, "Night of the Ghoul": his own poem tells how he met the
## ghoul of the desert by night and cut her in two with one blow. She rises out of the sand over
## the opponent and brings her hand down on the ring ("cut"). One cut goes through her, all is
## still, and the half of her that is cut off falls on the opponent ("mult", "down").

const CATCH := 3.1
const RISE := 0.75      # out of the sand, arms up
const SLAM := 0.17
const HOLD := 0.25      # she leans over him and roars
const CUT := 0.14
const HUSH := 0.42      # the cut opens; she does not know it yet
const FALL := 0.42
const HEIGHT := 3.3     # of the cut through her, in her own metres
const MOON := Color(0.75, 1.0, 0.85)
const NIGHT := {"back": Color(0.03, 0.05, 0.1), "amb": Color(0.5, 0.64, 0.9), "amb_e": 0.36,
	"fog": Color(0.16, 0.2, 0.28), "sun": Color(0.68, 0.84, 1.0), "sun_e": 0.55, "ring": Color(0.14, 0.2, 0.34)}

# packed sand that never stops running down; the cut is a plane in her own space
const SAND := "shader_type spatial;
render_mode cull_disabled;
uniform float gone = 0.0;
uniform float feet = 0.0;        // height of the ground, so that she comes out of it
uniform float rage = 1.0;
uniform bool flip = false;       // the right arm is the left one mirrored
uniform vec4 plane = vec4(0.0);  // xyz its normal, w its place; 0 = whole
uniform mat4 into;               // from the mesh to the body's space
varying vec3 p;
varying vec3 b;
varying vec3 world_p;
float h3(vec3 q) { q = fract(q * vec3(0.1031, 0.1130, 0.0973)); q += dot(q, q.yzx + 33.3); return fract((q.x + q.y) * q.z); }
float n3(vec3 q) { vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; b = (into * vec4(VERTEX, 1.0)).xyz; world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (world_p.y < feet) discard;
	float side = dot(b, plane.xyz) - plane.w;
	float grain = n3(p * 9.0);
	if (dot(plane.xyz, plane.xyz) > 0.1 && side < 0.05 * grain) discard;
	float crumble = n3(p * 2.2) * 0.7 + grain * 0.3;
	if (gone > 0.0 && crumble < gone) discard;
	float run = n3(vec3(p.x * 3.0, p.y * 1.1 + TIME * 2.4, p.z * 3.0)) * 0.6 + n3(vec3(p.x * 8.0, p.y * 2.0 + TIME * 4.0, p.z * 8.0)) * 0.4;
	vec3 c = mix(vec3(0.34, 0.22, 0.15), vec3(0.86, 0.66, 0.4), smoothstep(0.25, 0.75, run));
	c *= mix(1.0, 0.25, COLOR.r);
	c = mix(c, vec3(0.9, 0.86, 0.72), COLOR.b);
	vec3 glow = vec3(0.35, 1.0, 0.55) * COLOR.g * 1.7 * rage;
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	if (FRONT_FACING == flip) { c = vec3(0.1, 0.05, 0.03); glow = vec3(0.3, 0.95, 0.5) * 0.35 * grain; }
	ALBEDO = mix(c, vec3(0.1, 0.3, 0.15), COLOR.g);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = glow + c * 0.16 + vec3(0.4, 0.75, 0.9) * rim * 0.22
		+ vec3(0.5, 1.0, 0.65) * smoothstep(0.09, 0.0, side) * step(0.1, dot(plane.xyz, plane.xyz)) * 1.6
		+ vec3(1.0, 0.75, 0.4) * smoothstep(0.06, 0.0, crumble - gone) * step(0.001, gone) * 0.6;
	float near = smoothstep(3.6, 1.8, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

var pt := Vector3.ZERO
var way := Vector3.FORWARD
var fixed := false
var dark := 0.0
var size := 0.95
var stand := Vector3.ZERO
var halves: Array = []      # [root, body, arm l, arm r, [materials]]: below the cut, above it
var slash: MeshInstance3D
var slash_m: ShaderMaterial
var hit := false
var hinge := Vector3.ZERO
var tip := Vector3.FORWARD
var sand := 0.0

static func wake(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Ghoul3D:
	var s := Ghoul3D.new()
	s.tint = MOON
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + RISE + SLAM + HOLD + CUT + HUSH + FALL + 0.3)
	who.play("guard", 1.0, 0.18)
	Sfx.play("ghoul_wind")
	return s

static func _mesh(name: String) -> Mesh:
	var n: Node = load("res://assets/3d/fx/%s.glb" % name).instantiate()
	var mi: MeshInstance3D = n if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.mesh
	n.free()
	return m

func _make() -> void:
	var body := _mesh("ghoul_body")
	var limb := _mesh("ghoul_arm")
	for h in 2:
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		var mats: Array = []
		var parts: Array = [root]
		for i in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = body if i == 0 else limb
			var m := Ships3D._mat("ghoul_sand", SAND)
			m.set_shader_parameter("into", Projection(Transform3D.IDENTITY))
			mi.material_override = m
			mats.append(m)
			if i == 2:
				m.set_shader_parameter("flip", true)
			if i > 0:
				mi.position = Vector3(1.45 if i == 1 else -1.45, 4.72, 0.05)
			root.add_child(mi)
			parts.append(mi)
		parts.append(mats)
		halves.append(parts)
	slash = MeshInstance3D.new()
	slash.mesh = Duels3D._moon(4.3, 0.55)
	slash_m = Ships3D._mat("raid_slash", Raid3D.SLASH)
	slash_m.set_shader_parameter("col", Color(0.5, 1.0, 0.7))
	slash.material_override = slash_m
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash.visible = false
	add_child(slash)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "rise", "slam", "hold", "cut", "hush", "fall"]:
		unmark()
		go("leave")
	match phase:
		"come":
			_come(dt)
		"rise":
			var k := clampf(clock / RISE, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 2.4)
			_body(lerpf(-7.2, 0.0, e), lerpf(-0.25, -0.1, e))
			_arms(lerpf(0.3, -2.45, smoothstep(0.35, 1.0, k)), lerpf(0.0, -0.9, smoothstep(0.35, 1.0, k)))
			sand -= dt
			if sand <= 0.0:
				sand = 0.07
				for i in 3:
					var a := randf() * TAU
					Bits3D.dirt(world, stand + Vector3(cos(a), 0, sin(a)) * randf_range(1.2, 2.3), 9, 2.0)
			war.shake = maxf(war.shake, 0.22)
			mark(pt, CATCH, 1.0)
			if k >= 1.0:
				go("slam")
				Sfx.play("ghoul_roar")
		"slam":
			mark(pt, CATCH, 1.0)
			var k := clampf(clock / SLAM, 0.0, 1.0)
			_body(0.0, lerpf(-0.1, 0.3, k * k))
			_arms(lerpf(-2.45, -0.95, k * k), lerpf(-0.9, -0.7, k))
			if k >= 1.0:
				_slam()
				go("hold")
		"hold":
			mark(pt, CATCH, 1.0)
			var k := clampf(clock / HOLD, 0.0, 1.0)
			_body(0.03 * sin(clock * 60.0) * (1.0 - k), lerpf(0.3, 0.12, k))
			_arms(lerpf(-0.95, -1.5, k), -0.7)
			if k >= 1.0:
				go("cut")
				_cut()
		"cut":
			mark(pt, CATCH, 1.0)
			slash_m.set_shader_parameter("show", clampf(clock / CUT, 0.0, 1.0))
			if clock >= CUT:
				go("hush")
				_part()
		"hush":
			_hush()
		"fall":
			_fall()
		"leave":
			_leave()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.6)
	elif clock > 0.5:
		dark = move_toward(dark, 0.0, dt * 1.2)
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
				# over the opponent's shoulder for the one who calls her; in front, to one side,
				# for the one she comes for, who looks at his opponent
				var out := way.rotated(Vector3.UP, 0.34) if own else (-way).rotated(Vector3.UP, 0.5)
				size = 0.95 if own else 0.76     # so that her head stays in the picture of the one below her
				stand = pt + out * (4.1 if own else 5.3)
				var flat := Vector2(stand.x, stand.z).limit_length(13.0 if war.ARENA_R < 100.0 else 9999.0)     # an open field has no wall
				stand = Vector3(flat.x, 0, flat.y)
				tip = (pt - stand).normalized()
	if fixed and Engine.get_process_frames() % 4 == 0:
		var a := randf() * TAU
		Bits3D.dirt(world, stand + Vector3(cos(a), 0, sin(a)) * randf_range(0.3, 2.0), 5, 1.1)
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("rise")
		(halves[0][0] as Node3D).visible = true
		Sfx.play("ghoul_rise")

func _body(y: float, lean: float) -> void:
	for h: Array in halves:
		var n: Node3D = h[0]
		var side := Vector3.UP.cross(tip).normalized()
		n.global_transform = Transform3D((Basis(side, Vector3.UP, tip) * Basis(Vector3.RIGHT, lean)).scaled(Vector3.ONE * size), stand + Vector3(0, y * size, 0))

## The arms at the shoulders: swing forward and up (negative), and out.
func _arms(swing: float, out: float) -> void:
	for h: Array in halves:
		for i in 2:
			var a: MeshInstance3D = h[2 + i]
			var s := 1.0 if i == 0 else -1.0
			var b := Basis(Vector3.BACK, -out * 0.35 * s) * Basis(Vector3.RIGHT, swing + 0.12 * s)
			a.basis = b.scaled_local(Vector3(s, 1, 1))
			(h[4][1 + i] as ShaderMaterial).set_shader_parameter("into", Projection(a.transform))

func _slam() -> void:
	Sfx.play("ghoul_slam")
	war.shake = maxf(war.shake, 0.6)
	for i in 8:
		var a := TAU * i / 8.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.5, 12, 1.7)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), Color(0.95, 0.75, 0.45), CATCH * 1.2, 0.35)
	war._volley_hits(f, pt, CATCH, float(u["cut"]))

## One blow, from where he stands.
func _cut() -> void:
	f.cur = ""
	f.play("heavy", 2.2, 0.05)
	f.anim.seek(0.45, true)
	Sfx.play("ghoul_cut")
	var side := Vector3.UP.cross(tip).normalized()
	var n := _normal()
	var mid := stand + Vector3(0, HEIGHT * size, 0) + tip * 0.6
	# the arc lies in the plane of the cut, its belly towards the ring
	var x := n.cross(tip).normalized()
	slash.global_transform = Transform3D(Basis(x, n, x.cross(n)).orthonormalized(), mid - x.cross(n).normalized() * 2.0)
	if slash.global_transform.basis.z.dot(tip) < 0.0:
		slash.rotate(n, PI)
		slash.global_position = mid - slash.global_transform.basis.z.normalized() * 2.0
	slash.visible = true
	Bits3D.flash(world, mid + tip, MOON, 6.0, 0.3)

## The cut in the world: it falls from one shoulder to the other hip, and forward.
func _normal() -> Vector3:
	var side := Vector3.UP.cross(tip).normalized()
	return (Vector3.UP + side * 0.42 + tip * 0.3).normalized()

## From here on she is two.
func _part() -> void:
	var n := Vector3(0.42, 1.0, 0.3).normalized()
	var w := n.dot(Vector3(0, HEIGHT, 0))
	for h in 2:
		for m: ShaderMaterial in halves[h][4]:
			m.set_shader_parameter("plane", Vector4(n.x, n.y, n.z, w) if h == 1 else Vector4(-n.x, -n.y, -n.z, -w))
	_arms(-1.5, -0.7)
	(halves[1][0] as Node3D).visible = true
	hinge = (halves[1][0] as Node3D).global_position

func _hush() -> void:
	mark(pt, CATCH, 1.0)
	slash_m.set_shader_parameter("fade", clampf((clock - 0.12) / 0.28, 0.0, 1.0))
	var k := clampf(clock / HUSH, 0.0, 1.0)
	for m: ShaderMaterial in halves[1][4]:
		m.set_shader_parameter("rage", 1.0 - 0.75 * k)
	# the upper half slides along the cut
	var top: Node3D = halves[1][0]
	var n := _normal()
	var down := (tip - n * tip.dot(n)).normalized()
	top.global_position = hinge + down * 0.7 * k * k
	if k >= 1.0:
		hinge = top.global_position
		go("fall")
		Sfx.play("ghoul_fall")

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	var e := k * k
	var side := Vector3.UP.cross(tip).normalized()
	var top: Node3D = halves[1][0]
	var turn := Basis(side, 1.35 * e)
	var base := (Basis(side, Vector3.UP, tip) * Basis(Vector3.RIGHT, 0.12)).scaled(Vector3.ONE * size)
	# it turns over its own middle, and that comes down on the ring
	var heart := Vector3(0, 4.7, 0.4)
	var from := hinge + base * heart
	var at := from.lerp(pt + Vector3(0, 1.0, 0) - tip * 0.4, e)
	top.global_transform = Transform3D(turn * base, at - turn * (base * heart))
	for m: ShaderMaterial in halves[0][4]:
		m.set_shader_parameter("gone", e * 0.5)
	if k >= 1.0:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("ghoul_burst")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.0)
	Bits3D.flash(world, pt + Vector3(0, 1.3, 0), MOON, 5.0, 0.4)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), Color(0.95, 0.75, 0.45), CATCH * 1.4, 0.45)
	Bits3D.sparks(world, pt + Vector3(0, 1.0, 0), Vector3.UP, Color(1.0, 0.85, 0.55), 26, 8.0)
	for i in 10:
		var a := TAU * i / 10.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * randf_range(0.8, 2.4), 13, 2.0)
	# clods of her, thrown out
	var m := Ships3D._mat("ghoul_sand", SAND)
	m.set_shader_parameter("into", Projection(Transform3D.IDENTITY))
	var toward := (at_me() - pt).normalized()
	for i in (8 if Bits3D.lite else 18):
		var a := randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.4:
			o = -o
		_fling(_clod(), m, pt + o * 0.8 + Vector3(0, 0.6, 0), o * randf_range(2.0, 5.5) + Vector3(0, randf_range(3.0, 6.5), 0), randf_range(0.3, 0.75))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

static var _clods: Array = []

static func _clod() -> ArrayMesh:
	if _clods.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 540
		for s in 4:
			var b := SphereMesh.new()
			b.radius = 0.5
			b.height = 1.0
			b.radial_segments = 6
			b.rings = 3
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			st.set_color(Color(0, 0, 0))
			var a := b.get_mesh_arrays()
			var seen := {}
			for i: int in a[Mesh.ARRAY_INDEX]:
				var v: Vector3 = a[Mesh.ARRAY_VERTEX][i]
				var key := (v * 50.0).round()
				if not seen.has(key):
					seen[key] = rng.randf_range(0.6, 1.1)
				st.add_vertex(v * float(seen[key]))
			st.generate_normals()
			_clods.append(st.commit())
	return _clods[randi() % _clods.size()]

func _leave() -> void:
	slash.visible = false
	for h in 2:
		for m: ShaderMaterial in halves[h][4]:
			m.set_shader_parameter("gone", clampf((0.5 if h == 0 else 0.12) + clock * (0.9 if h == 0 else 1.5), 0.0, 1.0))
	(halves[1][0] as Node3D).global_position.y -= get_process_delta_time() * 1.2
	if clock > 1.5:
		queue_free()

func _exit_tree() -> void:
	day(NIGHT, 0.0)
