class_name Peaks3D
extends Ult3D
## Digenes Akritas' ultimate, "Five-Finger Mountain". The songs say he once took hold of a
## mountain and his hand stayed in it: the five peaks of Pentadaktylos. Here the peaks break out
## of the sand round the opponent one after another, stand like a hill, and are a hand: it
## closes into a fist on him and bursts.

const CATCH := 2.9
const BEAT := 0.1       # one peak after another...
const UP := 0.16        # ...each comes up this fast
const HUSH := 0.34      # the hill stands, the fingers spread...
const GRIP := 0.2       # ...they close...
const HOLD := 0.16      # ...and press
const FAR := 1.8        # from the middle of the palm to a finger
const GOLD := Color(1.0, 0.72, 0.28)
const DUSK := {"back": Color(0.13, 0.17, 0.25), "amb": Color(0.62, 0.7, 0.86), "amb_e": 0.5,
	"fog": Color(0.32, 0.38, 0.47), "sun": Color(1.0, 0.93, 0.8), "sun_e": 0.8, "ring": Color(0.36, 0.42, 0.52)}
# where a finger stands (degrees from the far side), how long, how thick; the thumb comes last
const FINGERS := [[-52.0, 0.86, 0.92], [-18.0, 1.02, 1.0], [16.0, 0.96, 1.0], [49.0, 0.76, 0.84], [-94.0, 0.76, 1.1]]
const BONES := [[2.0, 0.54, 0.46], [1.2, 0.48, 0.42], [0.95, 0.43, 0.26]]     # long, thick below, thick above
const SPREAD := [-0.3, 0.14, 0.14]
const FIST := [0.24, 1.12, 1.0]

# grey-gold limestone in layers, moss where it looks up, light in the cracks when it presses
const LIME := "shader_type spatial;
uniform float hot = 0.0;
varying vec3 p;
varying vec3 up;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	float big = n(p * 2.3);
	float lay = n(vec3(p.x * 1.5, p.y * 9.0 + big * 2.0, p.z * 1.5));
	vec3 c = mix(vec3(0.43, 0.38, 0.33), vec3(0.8, 0.73, 0.61), lay * 0.7 + big * 0.3);
	c *= 0.86 + 0.2 * n(p * 19.0);
	float moss = smoothstep(0.45, 0.8, normalize(up).y + (n(p * 5.0) - 0.5) * 0.6);
	c = mix(c, vec3(0.38, 0.42, 0.2), moss * 0.28);
	float line = abs(n(p * 2.6 + 7.0) - 0.5);
	float crack = smoothstep(0.045, 0.01, line);
	c *= 1.0 - crack * 0.55;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = vec3(1.0, 0.42, 0.09) * hot * (crack * 1.5 + smoothstep(0.16, 0.0, line) * 0.35);
	float near = smoothstep(3.0, 1.5, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

static var _bone: Array = []
static var _palm_mesh: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var lime: ShaderMaterial
var hand: Node3D
var palm: MeshInstance3D
var fingers: Array = []         # each: [root, [joint, joint, joint]]
var out := 0                    # how many are up
var struck := false
var face := 0.0

static func break_out(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Peaks3D:
	var s := Peaks3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.lime = Ships3D._mat("digenes_lime", LIME)
	s._carve()
	who.cast(s.show_t + BEAT * 5.0 + HUSH + GRIP + HOLD + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "rise", "stand"]:
		unmark()
		hand.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"rise":
			_rise()
		"stand":
			_stand()
		"leave":
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.6:
		dark = move_toward(dark, 0.0, dt * 1.4)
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
				var d := at_me() - pt
				face = atan2(d.x, d.z) if d.length() > 0.3 else f.holder.global_rotation.y
				if not own:
					face += PI     # the fingers always stand on the far side of who looks
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("rise")
		f.cur = ""
		f.play("skill1", 1.2, 0.1)
		Sfx.play("peaks_rise")
		war.shake = maxf(war.shake, 0.5)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))

## The hand, its palm under his feet: +z of it is the wrist, the fingers stand at -z.
func _carve() -> void:
	if _bone.is_empty():
		var i := 0
		for b: Array in BONES:
			i += 1
			_bone.append(_rock(b[0], b[1], b[2], i, i == 3))
		_palm_mesh = _dish()
	hand = Node3D.new()
	add_child(hand)
	hand.visible = false
	hand.scale = Vector3.ONE * (1.4 if own else 1.0)
	palm = MeshInstance3D.new()
	palm.mesh = _palm_mesh
	palm.material_override = lime
	hand.add_child(palm)
	for g: Array in FINGERS:
		var root := Node3D.new()
		hand.add_child(root)
		var a := deg_to_rad(float(g[0]))
		root.position = Vector3(sin(a), 0, -cos(a)) * FAR
		root.rotation.y = -a        # its +z looks at the middle
		var joints: Array = []
		var on: Node3D = root
		for i in 3:
			var j := Node3D.new()
			on.add_child(j)
			if i > 0:
				j.position.y = float(BONES[i - 1][0]) * float(g[1]) * 0.94
			var mi := MeshInstance3D.new()
			mi.mesh = _bone[i]
			mi.material_override = lime
			mi.scale = Vector3(g[2], g[1], g[2])
			mi.rotation.y = a * 3.0     # no two show the same face
			j.add_child(mi)
			joints.append(j)
			on = j
		root.visible = false
		fingers.append([root, joints])

## One bone of rough rock: eight sides, each ring of it a little off.
static func _rock(long: float, low: float, high: float, seed_: int, tip: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96 + seed_
	var rings := 6
	var at: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var w := lerpf(low, high, t) * (1.0 + 0.16 * (absf(t - 0.5) * 2.0 - 0.5))     # knuckles at both ends
		if tip:
			w = lerpf(low, high, t * t) * (1.0 if r < rings else 0.55)
		var row: Array = []
		for s in 8:
			var a := TAU * (s + 0.5 * (r % 2)) / 8.0
			var q := w * rng.randf_range(0.86, 1.12)
			row.append(Vector3(cos(a) * q, t * long + (rng.randf_range(-0.05, 0.05) if r > 0 and r < rings else 0.0), sin(a) * q))
		at.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for r in rings:
		for s in 8:
			var n := (s + 1) % 8
			for v: Vector3 in [at[r][s], at[r + 1][n], at[r + 1][s], at[r][s], at[r][n], at[r + 1][n]]:
				st.add_vertex(v)
	for s in 8:
		var n := (s + 1) % 8
		for v: Vector3 in [at[rings][n], Vector3(0, long * 1.04, 0), at[rings][s], at[0][s], Vector3(0, -0.06, 0), at[0][n]]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## The palm: a rim of broken rock round his feet, the sand stays in the middle.
static func _dish() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var prof := [[1.2, -0.05], [1.5, 0.2], [1.95, 0.42], [2.3, 0.25], [2.6, -0.1]]
	var n := 22
	var at: Array = []
	for i in n:
		var a := TAU * i / n
		var row: Array = []
		for p: Array in prof:
			var r := float(p[0]) * rng.randf_range(0.94, 1.06)
			row.append(Vector3(sin(a) * r, float(p[1]) * rng.randf_range(0.6, 1.35), cos(a) * r))
		at.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in n:
		var b := (i + 1) % n
		for j in prof.size() - 1:
			for v: Vector3 in [at[i][j], at[b][j + 1], at[i][j + 1], at[i][j], at[b][j], at[b][j + 1]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _bend(k: float) -> void:
	# 0: spread like peaks, 1: a fist
	for i in fingers.size():
		var late := clampf(k * 1.35 - 0.35 * (i / 4.0), 0.0, 1.0)     # the thumb closes last
		for j in 3:
			(fingers[i][1][j] as Node3D).rotation.x = lerpf(SPREAD[j], FIST[j], late)

func _rise() -> void:
	mark(pt, CATCH, 1.0)
	hand.visible = true
	hand.global_position = pt
	hand.rotation.y = face
	_bend(0.14)
	palm.position.y = lerpf(-0.6, 0.0, clampf(clock / 0.3, 0.0, 1.0))
	for i in fingers.size():
		var k := clampf((clock - BEAT * i) / UP, 0.0, 1.0)
		var root: Node3D = fingers[i][0]
		root.visible = k > 0.0
		var over := 1.0 - pow(1.0 - k, 3.0)
		root.position.y = -4.4 * (1.0 - over) + 0.3 * sin(k * PI)
		if k > 0.0 and out <= i:
			out = i + 1
			war.shake = maxf(war.shake, 0.35 + 0.06 * i)
			Bits3D.dirt(world, root.global_position * Vector3(1, 0, 1), 14, 2.2)
	if clock >= BEAT * 4.0 + UP:
		go("stand")

func _stand() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / HUSH, 0.0, 1.0)
	var shut := clampf((clock - HUSH) / GRIP, 0.0, 1.0)
	var press := clampf((clock - HUSH - GRIP) / HOLD, 0.0, 1.0)
	_bend(lerpf(0.14, 0.0, smoothstep(0.0, 1.0, k)) if shut <= 0.0 else shut * shut + 0.05 * press)
	lime.set_shader_parameter("hot", maxf(shut * 0.5, press))
	hand.global_position = pt + Vector3(sin(clock * 90.0), 0, cos(clock * 77.0)) * 0.035 * press
	if shut > 0.0 and not struck:
		struck = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("peaks_grip")
		Sfx.play("swing_heavy")
	if press >= 1.0:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.0)
	var mid := pt + Vector3(0, 1.6, 0)
	Bits3D.flash(world, mid, GOLD, 6.0, 0.4)
	Bits3D.sparks(world, mid, Vector3.UP, Color(1.0, 0.8, 0.45), 22, 8.0)
	Bits3D.ring(world, pt + Vector3(0, 0.08, 0), GOLD, CATCH * 1.35, 0.45)
	for i in 6:
		var a := TAU * i / 6.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0.2, sin(a)) * 1.2, 11, 2.4)
	var toward := at_me() - pt
	toward = toward.normalized() if toward.length() > 0.2 else Vector3.BACK
	var bits := Ships3D._mat("digenes_bits", LIME)
	bits.set_shader_parameter("hot", 0.55)
	create_tween().tween_property(bits, "shader_parameter/hot", 0.0, 1.0)
	for g: Array in fingers:
		for i in 3:
			var at := (g[1][i] as Node3D).to_global(Vector3(0, float(BONES[i][0]) * 0.5, 0))
			var o := at - pt
			o.y = 0
			o = o.normalized() if o.length() > 0.5 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
			if not own and o.dot(-toward) > 0.5:
				o = -o          # not into the eyes of the one who is hit
			for two in (1 if Bits3D.lite else 2):
				_fling(_bone[i], bits, at, o * randf_range(2.0, 5.5) + Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 7.0), randf_range(-1.5, 1.5)), randf_range(0.3, 0.55))
	hand.visible = false
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	day(DUSK, 0.0)
