class_name Chains3D
extends Ult3D
## Baybars' second ultimate, "Broken Chains": a boy sold in chains who became Sultan. The day
## darkens, chains as thick as a man break out of the sand round the closing ring and drag an
## iron ball down from the sky. It hangs over the ring while the chains strain and grow hot,
## then he strikes, they pull it down on the ring, and ball and chains burst into pieces.

const CATCH := 3.0
const PULL := 0.62      # the ball comes down out of the sky...
const HUSH := 0.42      # ...hangs, the chains straining...
const FALL := 0.2       # ...and is torn down
const HANG := 4.7       # how high it hangs
const BALL := 1.45
const LINK := 0.46      # from one link to the next
const MANY := 6
const EMBER := Color(1.0, 0.5, 0.16)
const NIGHT := {"back": Color(0.2, 0.17, 0.3), "amb": Color(0.6, 0.56, 0.78), "amb_e": 0.42,
	"fog": Color(0.38, 0.3, 0.42), "sun": Color(0.72, 0.68, 1.0), "sun_e": 0.5, "ring": Color(0.42, 0.36, 0.55)}

# forged iron that takes heat: dark and hammered when cold, orange to white where it is hot
const IRON := "shader_type spatial;
uniform float heat = 0.0;
uniform float gone = 0.0;
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float dents = n(p * 5.0);
	float rust = smoothstep(0.55, 0.75, n(p * 2.3 + 7.0));
	vec3 c = mix(vec3(0.17, 0.17, 0.2), vec3(0.34, 0.34, 0.39), dents);
	c = mix(c, vec3(0.32, 0.15, 0.08), rust * 0.6);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float hot = clamp(heat * 1.2 - n(p * 4.2 + 3.0) * 0.75, 0.0, 1.0);
	ALBEDO = mix(c, vec3(0.3, 0.05, 0.01), hot);
	METALLIC = 0.35;
	ROUGHNESS = 0.42;
	EMISSION = vec3(0.45, 0.42, 0.62) * rim * 0.6 + mix(vec3(0.75, 0.06, 0.0), vec3(1.0, 0.38, 0.06), hot) * hot * 1.05;
	// thins out before the eyes of the one who is hit
	float near = smoothstep(3.4, 1.6, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
	if (gone > 0.0 && n(p * 6.0) < gone) discard;
}"

var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var iron: ShaderMaterial        # the chains
var shot: ShaderMaterial        # the ball
var ball: Node3D
var strands: Array = []         # {from, way, mm, side}
var out_ := 0.0                 # how much of the chains is out of the sand
var struck := false
var torn := false
var toward := Vector3.FORWARD   # from the ring to him

static func break_out(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Chains3D:
	var s := Chains3D.new()
	s.tint = EMBER
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.iron = Ships3D._mat("chain_iron", IRON)
	s.shot = Ships3D._mat("chain_iron", IRON)
	who.cast(s.show_t + PULL + HUSH + FALL + 0.4)
	who.play("guard", 1.0, 0.18)
	Sfx.play("chains_rise")
	Sfx.play("quake")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "pull"]:
		unmark()
		go("leave")
	match phase:
		"come":
			_come(dt)
		"pull":
			_pull()
		"leave":
			iron.set_shader_parameter("gone", clampf(clock * 2.5, 0.0, 1.0))
			shot.set_shader_parameter("gone", clampf(clock * 2.5, 0.0, 1.0))
			if clock > 0.45:
				for s: Dictionary in strands:
					(s["mm"] as MultiMeshInstance3D).visible = false
				if ball != null:
					ball.visible = false
			if clock > 1.75:
				queue_free()
	# the night stays a moment longer than the ball
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.3)
	elif clock > 1.0:
		dark = move_toward(dark, 0.0, dt * 1.5)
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
				_anchor()
	mark(pt, CATCH, k)
	if fixed:
		out_ = clampf(out_ + dt / 0.5, 0.0, 1.0)
		_string(_loose())
	if k >= 1.0 and fixed and out_ >= 1.0:
		go("pull")
		ball.visible = true
		f.cur = ""
		f.play("heavy", 1.33 * 0.38 / (PULL + HUSH), 0.15)
		Sfx.play("draw")
		if not torn:
			# they whip shut over the ring
			torn = true
			war.shake = maxf(war.shake, 0.25)
			war._volley_hits(f, pt, CATCH, float(u["cut"]))

## Where the chains come out of the sand, and the ball they will pull.
func _anchor() -> void:
	var d := at_me() - pt
	toward = d.normalized() if d.length() > 0.3 else -f.forward()
	var link := _link()
	for i in MANY:
		# none on the straight line between the two, so nobody looks through a chain
		var a := TAU * (float(i) + 0.5) / MANY
		if not own:
			a = lerpf(-1.85, 1.85, float(i) / (MANY - 1))     # and none behind him, where his camera is
		a += atan2(toward.x, toward.z)
		var way := Vector3(sin(a), 0, cos(a))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = link
		mm.instance_count = 26
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = iron
		mi.custom_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 16, 16))
		add_child(mi)
		mi.global_position = pt
		strands.append({"from": way * (CATCH + 1.5), "way": way, "mm": mi, "side": randf_range(-0.7, 0.7)})
		Bits3D.dirt(world, pt + way * (CATCH + 1.5), 14, 1.3)
	ball = Node3D.new()
	add_child(ball)
	ball.global_position = pt + Vector3(0, 13.0, 0)
	ball.visible = false
	var r := BALL * (1.0 if own else 0.82)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	core.mesh = sm
	core.material_override = shot
	ball.add_child(core)
	# two riveted bands and a ring on top
	for i in 2:
		var b := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r * 0.93
		tm.outer_radius = r * 1.1
		tm.ring_segments = 6
		b.mesh = tm
		b.material_override = iron
		ball.add_child(b)
		b.rotation = Vector3(PI * 0.5 * i, 0, 0.35)
		for j in 10:
			var v := MeshInstance3D.new()
			var s2 := SphereMesh.new()
			s2.radius = r * 0.09
			s2.height = r * 0.18
			s2.radial_segments = 8
			s2.rings = 4
			v.mesh = s2
			v.material_override = iron
			b.add_child(v)
			v.position = Vector3(cos(TAU * j / 10.0), 0, sin(TAU * j / 10.0)) * r * 1.1

## One link of the chain: long along y, a flat oval ring.
static func _link() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nv := 7
	for i in nu + 1:
		var a := i * TAU / nu
		var c := Vector3(cos(a) * 0.17, sin(a) * 0.2 + signf(sin(a)) * 0.13 * minf(1.0, absf(sin(a)) * 3.0), 0)
		var out := Vector3(cos(a), sin(a), 0)
		for j in nv + 1:
			var b := j * TAU / nv
			st.add_vertex(c + (out * cos(b) + Vector3.BACK * sin(b)) * 0.085)
	for i in nu:
		for j in nv:
			var p := i * (nv + 1) + j
			var q := p + nv + 1
			for v: int in [p, p + 1, q, p + 1, q + 1, q]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

## Out of the sand and up in an arc, tips waving over the ring: the end point of each.
func _loose() -> Array:
	var ends: Array = []
	for i in strands.size():
		var s: Dictionary = strands[i]
		var w: Vector3 = s["way"]
		ends.append(w * (0.9 + 0.5 * sin(clock * 7.0 + i * 1.9)) + Vector3(0, 4.6 + 0.5 * sin(clock * 6.0 + i), 0))
	return ends

## Lays the links along each chain, from the sand to its end; `bow` lifts the middle.
func _string(ends: Array, bow := 1.6, shiver := 0.0) -> void:
	for i in strands.size():
		var s: Dictionary = strands[i]
		var a: Vector3 = s["from"] + Vector3(0, -0.5, 0)
		var b: Vector3 = ends[i]
		var side := Vector3(s["way"].z, 0, -s["way"].x) * float(s["side"])
		var mid: Vector3 = a.lerp(b, 0.5) + (s["way"] * 0.9 + Vector3(0, 0.8, 0) + side) * bow
		var mm := (s["mm"] as MultiMeshInstance3D).multimesh
		var length := a.distance_to(mid) * 0.5 + mid.distance_to(b) * 0.5 + a.distance_to(b) * 0.5
		var n := mini(mm.instance_count, int(ceil(length / LINK)))
		var shown := int(ceil(n * out_))
		mm.visible_instance_count = shown
		for j in shown:
			# the head leads while it comes out: the first links are the ones nearest the end
			var t := clampf(float(j) / maxf(1.0, n - 1), 0.0, 1.0)
			var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
			var d := (mid - a).lerp(b - mid, t).normalized()
			if shiver > 0.0:
				p += side.normalized() * sin(clock * 70.0 + j * 1.3 + i) * shiver * sin(t * PI)
			var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
			var bas := Basis(x, d, x.cross(d))
			if j % 2 == 1:
				bas = bas * Basis(Vector3.UP, PI * 0.5)
			mm.set_instance_transform(j, Transform3D(bas, p))

func _pull() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / PULL, 0.0, 1.0)
	var heat := clampf((clock - PULL * 0.6) / (HUSH + PULL * 0.4), 0.0, 1.0)
	var fall := clampf((clock - PULL - HUSH) / FALL, 0.0, 1.0)
	iron.set_shader_parameter("heat", heat)
	shot.set_shader_parameter("heat", maxf(0.0, heat - 0.35))
	var y := lerpf(13.0, HANG, 1.0 - pow(1.0 - k, 2.5))
	if fall > 0.0:
		if not struck:
			struck = true
			f.cur = ""
			f.play("heavy", 2.0, 0.05)
			f.anim.seek(0.42, true)
			Sfx.play("swing_heavy")
		y = lerpf(HANG, BALL * 0.5, fall * fall)
	else:
		y += 0.09 * sin(clock * 38.0) * k
	# for the one who is hit it lands before him, not on his eyes
	var off := Vector3.ZERO if own else toward * 1.3
	ball.global_position = pt + off + Vector3(0, y, 0)
	ball.rotation.y = clock * 0.8
	var ends: Array = []
	for s: Dictionary in strands:
		ends.append(off + Vector3(0, y, 0) + (s["way"] as Vector3) * BALL * 0.85)
	# until the ball is there the ends run up to it
	var loose := _loose()
	var got := smoothstep(0.0, 0.45, clock)
	for i in ends.size():
		ends[i] = (loose[i] as Vector3).lerp(ends[i], got)
	_string(ends, lerpf(1.6, 0.05, got), 0.05 * got)
	if fall >= 1.0:
		_blow(pt + off)
		phase = "leave"
		clock = 0.45     # the whole ones are gone at once: their pieces fly

func _blow(at: Vector3) -> void:
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("hit_heavy")
	Sfx.play("chains_snap")
	war.shake = maxf(war.shake, 0.85)
	Bits3D.flash(world, at + Vector3(0, 1.2, 0), EMBER, 6.0, 0.4)
	Bits3D.rocks(world, at, 2.3, 9 if own else 7)
	Bits3D.sparks(world, at + Vector3(0, 0.8, 0), Vector3.UP, EMBER, 22, 9.0)
	# the ball: a shell that comes apart
	var piece := _shard(BALL * (1.0 if own else 0.82))
	var cool := Ships3D._mat("chain_iron", IRON)
	cool.set_shader_parameter("heat", 1.0)
	create_tween().tween_property(cool, "shader_parameter/heat", 0.25, 1.1)
	var n := 6 if Bits3D.lite else 10
	var near_ := 1.0 if own else 0.72
	for i in n:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.6:
			continue
		_fling(piece, cool, at + o * 0.7 + Vector3(0, 0.9, 0), o * randf_range(3.0, 5.5) + Vector3(0, randf_range(4.0, 7.5), 0), randf_range(0.7, 1.1) * near_)
	# and every chain, link by link
	var link := _link()
	for s: Dictionary in strands:
		var w: Vector3 = s["way"]
		var c := 4 if Bits3D.lite else 8
		for i in c:
			var t := (i + 0.5) / c
			var p: Vector3 = pt + (s["from"] as Vector3).lerp(at - pt + Vector3(0, 1.4, 0), t)
			_fling(link, cool, p, w * randf_range(-1.0, 3.5) + Vector3(randf_range(-1.5, 1.5), randf_range(3.5, 8.0), randf_range(-1.5, 1.5)), randf_range(0.9, 1.25) * near_)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## A bent plate of the ball's shell, about a sixth of it, with some thickness.
static func _shard(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 4
	var way := func(i: int, j: int) -> Vector3:
		return Vector3((float(i) / n - 0.5) * 0.95 + 0.07 * sin(j * 2.3), 1.0, (float(j) / n - 0.5) * 0.95 + 0.07 * sin(i * 2.9)).normalized()
	for q: Array in [[r, 1.0], [r * 0.78, -1.0]]:
		for i in n:
			for j in n:
				var c: Array = [way.call(i, j), way.call(i + 1, j), way.call(i + 1, j + 1), way.call(i, j + 1)]
				var o: Array = [0, 1, 2, 0, 2, 3] if q[1] > 0.0 else [0, 2, 1, 0, 3, 2]
				for v: int in o:
					st.add_vertex((c[v] as Vector3) * float(q[0]) - Vector3(0, r * 0.88, 0))
	for i in n:
		for e: Array in [[way.call(i, 0), way.call(i + 1, 0)], [way.call(i + 1, n), way.call(i, n)], [way.call(0, i + 1), way.call(0, i)], [way.call(n, i), way.call(n, i + 1)]]:
			var p := [e[0] * r, e[1] * r, e[1] * r * 0.78, e[0] * r * 0.78]
			for v: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex((p[v] as Vector3) - Vector3(0, r * 0.88, 0))
	st.generate_normals()
	return st.commit()

## Up, down, one low bounce, and it lies on the sand a moment while it cools.
func _fling(mesh: Mesh, mat: Material, at: Vector3, v: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	world.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * size
	mi.rotation = Vector3(randf(), randf(), randf()) * TAU
	var spin := Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))
	var r0 := mi.rotation
	var t := (v.y + sqrt(v.y * v.y + 28.0 * maxf(at.y, 0.0))) / 14.0
	var tw := mi.create_tween()
	tw.tween_method(func(x: float):
		mi.global_position = at + v * x + Vector3(0, -7.0 * x * x + 0.08, 0)
		mi.rotation = r0 + spin * x, 0.0, t, t)
	tw.tween_interval(randf_range(0.5, 1.1))
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(mi.queue_free)

func _exit_tree() -> void:
	day(NIGHT, 0.0)
