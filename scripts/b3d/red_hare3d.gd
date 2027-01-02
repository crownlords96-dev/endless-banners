class_name RedHare3D
extends Ult3D
## Lu Bu's ultimate, "Red Hare": his horse bursts out of the sand under him in fire, rears,
## and he rides it straight through the opponent; one sweep of the crescent halberd as they
## pass, and the hoof prints burn behind him. The ring shows where he aims: step out of the
## lane, or jump as he passes.
##
## The horse is assets/3d/fx/lu_bu_ult_horse.glb (tools/b3d_ult_horse.py): every joint turns
## about its own x axis, so gallop and rearing are written here as angles.

const SIZE := 1.42
const HIT := 1.9              # metres to each side of the lane that the blade reaches
const SPEED := 14.0
const PAST := 6.0             # metres he rides on behind the opponent
const EDGE := 13.2
const RISE := 0.42
const REAR := -0.72           # how far it stands up, radians
const BURN := 4.0             # seconds the prints burn
const FLAME := Color(1.0, 0.45, 0.12)
const RED := Color(1.0, 0.24, 0.08)
const SEAT := Vector3(0, 1.62, -0.04)      # in the horse's own metres

const COAT := "shader_type spatial;
render_mode cull_back;
uniform float hot = 0.0;
varying vec3 q;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { q = VERTEX; }
void fragment() {
	// it rides past the opponent's own eyes: near them it thins out to nothing
	ivec2 px = ivec2(FRAGCOORD.xy) % 4;
	float grid = float((px.x * 7 + px.y * 5 + px.x * px.y * 3) % 16) / 16.0;
	if (smoothstep(1.3, 3.4, length(VERTEX)) <= grid) discard;
	ALBEDO = COLOR.rgb * 1.5;
	ROUGHNESS = 0.55;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	// fire runs under the skin
	float v = abs(n3(q * 4.2 + vec3(0.0, -TIME * 0.35, TIME * 0.8)) - 0.5);
	float vein = smoothstep(0.045, 0.0, v) * smoothstep(0.45, 0.65, n3(q * 2.1 + 5.0));
	EMISSION = vec3(1.0, 0.2, 0.03) * (rim * 0.8 + vein * 1.5) * (0.7 + 0.3 * sin(TIME * 5.0)) + vec3(1.0, 0.5, 0.12) * hot;
}"
const MANE := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float hot = 0.0;
varying float d;
void vertex() {
	d = COLOR.g;
	VERTEX += NORMAL * 0.016 * sin(TIME * 13.0 + VERTEX.y * 11.0 + VERTEX.z * 9.0);
}
void fragment() {
	// it rides past the opponent's own eyes: near them it thins out to nothing
	ivec2 px = ivec2(FRAGCOORD.xy) % 4;
	float grid = float((px.x * 7 + px.y * 5 + px.x * px.y * 3) % 16) / 16.0;
	if (smoothstep(1.3, 3.4, length(VERTEX)) <= grid) discard;
	ALBEDO = COLOR.rgb * (1.15 + 0.2 * sin(TIME * 9.0 + d * 12.0)) + vec3(0.5, 0.3, 0.1) * hot; }"

var horse: Node3D
var sk: Skeleton3D
var ride: Seat
var drive := true             # this phone moves him
var coat_m: ShaderMaterial
var mane_m: ShaderMaterial
var fires: Array = []        # his burning mane, tail and hooves
var pyre: Blaze3D            # the fire he comes out of
var lane: Blaze3D
var snd: AudioStreamPlayer
var idx := {}
var rest := {}               # bone -> [its rest turn, the world's x axis in its own space]
var from := Vector3.ZERO
var pt := Vector3.ZERO
var end := Vector3.ZERO
var dir := Vector3.FORWARD
var fixed := false
var struck := false
var swung := false
var gait := 0.0
var pace := 0.0              # 0 standing, 1 full gallop
var rear := 0.0
var step_n := 0
var sap_t := 0.0
var sunk := 1.0              # 1: still under the sand
var burns: Array = []

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> RedHare3D:
	var s := RedHare3D.new()
	s.tint = RED
	s.begin(battle, into, who, def, mine, far)
	s.process_priority = 10          # after the battle has put everyone on the sand
	s.drive = not far and (not battle.tnet or battle._t_own(who))
	s.pt = s.at_foe()
	s.from = s.at_me()
	s.dir = who.forward()
	s._build(String(def["model"]))
	who.riding = true
	who.cast(4.0)
	who.play("idle", 1.0, 0.2)
	s.ride = Seat.add(who)
	s._pyre()
	return s

func _build(path: String) -> void:
	horse = (load(path) as PackedScene).instantiate()
	horse.scale = Vector3.ONE * SIZE
	horse.visible = false
	add_child(horse)
	sk = horse.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		idx[n] = i
		var g := sk.get_bone_global_rest(i).basis.orthonormalized()
		rest[n] = [sk.get_bone_rest(i).basis.get_rotation_quaternion(), (g.inverse() * Vector3.RIGHT).normalized()]
	coat_m = Blaze3D.mat("hare_coat", COAT)
	mane_m = Blaze3D.mat("hare_mane", MANE)
	for mi: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
		mi.custom_aabb = AABB(Vector3(-3, -2, -4), Vector3(6, 7, 8))
		for i in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(i).resource_name
			if nm == "fire":
				mi.set_surface_override_material(i, mane_m)
			elif nm == "coat":
				mi.set_surface_override_material(i, coat_m)
			else:
				var gm := StandardMaterial3D.new()
				gm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				gm.distance_fade_min_distance = 1.3
				gm.distance_fade_max_distance = 3.4
				gm.vertex_color_use_as_albedo = true
				gm.metallic = 0.55
				gm.roughness = 0.35
				gm.emission_enabled = true
				gm.emission = Color(0.9, 0.42, 0.08)
				gm.emission_energy_multiplier = 0.25
				mi.set_surface_override_material(i, gm)
	# living fire on the crest, the tail and round the hooves
	_burn("neck1", [[Vector3(0, 0.2, -0.05), 0.34, 0.7]])
	_burn("neck2", [[Vector3(0, 0.12, -0.14), 0.34, 0.75], [Vector3(0, 0.32, -0.06), 0.3, 0.6]])
	_burn("tail1", [[Vector3(0, -0.02, -0.12), 0.36, 0.7]])
	_burn("tail2", [[Vector3(0, -0.12, -0.1), 0.42, 0.85]])
	for n in ["f4L", "f4R", "h4L", "h4R"]:
		_burn(n, [[Vector3(0, -0.14, 0), 0.34, 0.45]])

func _burn(bone: String, spots: Array) -> void:
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	sk.add_child(at)
	var hold := Node3D.new()
	hold.basis = sk.get_bone_global_rest(idx[bone]).basis.orthonormalized().inverse()
	at.add_child(hold)
	var m := Blaze3D.mat("flame", Blaze3D.FLAME)
	m.set_shader_parameter("k", 1.0)
	var mm := Blaze3D.many(hold, Blaze3D.tongue(), m, spots.size())
	for i in spots.size():
		var w := float(spots[i][1])
		mm.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, float(spots[i][2]), w)), spots[i][0]))
		mm.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	mm.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	fires.append(m)

## A ring of fire on the sand round him; the horse comes up in the middle of it.
func _pyre() -> void:
	var spots: Array = []
	for i in 14:
		var a := i * TAU / 14.0
		var r := 2.0 + 0.35 * (i % 2)
		spots.append([Vector3(sin(a) * r, 0, cos(a) * r * 1.25), 0.75, 0.9 + 0.35 * (i % 3)])
	pyre = Blaze3D.lit(world, from, spots, Vector3(1.9, 1.2, 2.2), 5, 26)
	Sfx.play("fire_catch")

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder):
		queue_free()
		return
	if ended() and phase in ["come", "charge", "halt"]:
		unmark()
		_dismount()
		go("burn")
	match phase:
		"come":
			_come(dt)
		"charge":
			_charge(dt)
		"halt":
			_halt(dt)
		"burn":
			_burning(dt)
	if is_instance_valid(pyre):
		pyre.warm(move_toward(pyre.heat, 1.0 if phase == "come" and clock < 0.45 else 0.0, dt * (4.0 if phase == "come" else 2.4)))
		if phase != "come" and pyre.heat <= 0.02:
			pyre.queue_free()
	if horse != null and horse.visible:
		_pose(dt)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.8:
			var to := settle(pt, clock - show_t * 0.8)
			if to != Vector3.INF:
				pt = to
				fixed = true
				_plan()
	var to_him := pt - at_me()
	if to_him.length() > 0.3:
		dir = to_him.normalized()
	if drive:
		f.holder.rotation.y = lerp_angle(f.holder.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 12.0))
	mark(pt, HIT, k)
	# out of the sand
	if clock > 0.16 and not horse.visible:
		horse.visible = true
		Bits3D.dirt(world, at_me(), 30, 2.0)
		Bits3D.rocks(world, at_me(), 1.9, 9)
		Blaze3D.fireball(world, at_me() + Vector3(0, 0.4, 0), 0.34)
		Bits3D.ring(world, at_me(), FLAME, 5.0, 0.5)
		Sfx.play("quake")
		Sfx.play("hare_neigh")
		war.shake = maxf(war.shake, 0.35)
	var up := clampf((clock - 0.16) / RISE, 0.0, 1.0)
	sunk = pow(1.0 - up, 3.0)
	# it rears, paws the air, and comes down with the ring closed
	var r := smoothstep(0.2, 0.45, k) * (1.0 - smoothstep(0.86, 1.0, k) * (1.0 if fixed else 0.0))
	rear = r
	ride.w = up
	ride.lift = smoothstep(0.35, 0.6, k)
	if k >= 1.0 and fixed:
		go("charge")
		unmark()
		mark(pt, HIT, 1.0)
		rear = 0.0
		from = at_me()
		_plan()
		Bits3D.dirt(world, from + dir * 1.2, 26, 1.8)
		Bits3D.ring(world, from + dir * 1.0, FLAME, 4.0, 0.4)
		Sfx.play("boss_slam")
		snd = _loop("hare_gallop")
		war.shake = maxf(war.shake, 0.4)

func _plan() -> void:
	from = at_me()
	var d := pt - from
	if d.length() > 0.3:
		dir = d.normalized()
	var to := from + dir * (d.length() + PAST)
	var flat := Vector2(to.x, to.z).limit_length(EDGE)
	end = Vector3(flat.x, 0, flat.y)

func _charge(dt: float) -> void:
	pace = move_toward(pace, 1.0, dt * 6.0)
	ride.lift = move_toward(ride.lift, 0.0, dt * 5.0)
	var all := from.distance_to(end)
	var me := at_me()
	if drive:
		me = me.move_toward(end, SPEED * dt * lerpf(0.55, 1.0, pace))
		f.holder.position = Vector3(me.x, f.holder.position.y, me.z)
		f.holder.rotation.y = lerp_angle(f.holder.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 14.0))
	var gone := (me - from).dot(dir)
	_prints(gone)
	var prey := at_foe() - from
	var along := prey.dot(dir)
	# the sweep starts a little before he is there
	if not swung and gone > along - 3.6:
		swung = true
		_sweep()
	if not struck and gone > along - 0.9:
		struck = true
		_strike(along)
	if me.distance_to(end) < 0.05 or clock > all / SPEED + 1.2:
		if not struck:
			struck = true
			_strike(along)
		unmark()
		go("halt")
		if is_instance_valid(snd):
			snd.create_tween().tween_property(snd, "volume_db", -40.0, 0.3)
		Bits3D.dirt(world, me + dir * 1.4, 26, 1.8)
		Sfx.play("slide")

func _strike(along: float) -> void:
	unmark()
	var p := at_foe()
	var off := (p - from) - dir * along
	if off.length() > HIT or along < -0.5:
		return
	Sfx.play("ult_boom")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.7)
	Bits3D.sparks(world, p + Vector3(0, 1.4, 0), (dir + Vector3.UP * 0.5).normalized(), FLAME, 30, 10.0)
	Bits3D.dirt(world, p, 20, 1.6)
	Blaze3D.fireball(world, p + Vector3(0, 0.6, 0), 0.26)
	war._volley_hits(f, p, HIT, float(u["mult"]), float(u["down"]))
	if not (war.net or war.tnet) or f.foe == war.hero:
		# out of the horse's way
		var side := off.normalized() if off.length() > 0.1 else dir.cross(Vector3.UP)
		if not f.foe.airborne():
			war.push[f.foe] = {"v": (side * 1.4 + dir).normalized() * 6.0, "t": 0.32}

## One huge crescent of fire that goes round him with the halberd.
func _sweep() -> void:
	Sfx.play("hare_sweep")
	f.cur = ""
	f.play("heavy", 1.5, 0.08)
	var m := Bits3D._hot_mat(Color(1.0, 0.86, 0.5), RED)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _moon(3.1 - i * 0.55, 0.85 - i * 0.25)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		var a0 := atan2(dir.x, dir.z)
		var tw := mi.create_tween()
		tw.tween_method(func(k: float):
			var e := 1.0 - pow(1.0 - minf(k * 1.5, 1.0), 2.0)
			mi.global_position = at_me() + Vector3(0, 2.15 - i * 0.12, 0)
			mi.rotation = Vector3(0.0, a0 - 1.9 + 3.4 * e, 0.0)
			mi.rotate_object_local(Vector3.FORWARD, -0.16)
			var b := smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.62, 1.0, k))
			mi.scale = Vector3(lerpf(0.6, 1.0, e), maxf(b, 0.02), lerpf(0.6, 1.0, e)), 0.0, 1.0, 0.5 + i * 0.06)
		tw.tween_callback(mi.queue_free)

## A solid crescent lying flat: 200 degrees, thick in the middle, sharp at both ends.
static func _moon(r: float, wide: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n + 1:
		var k := float(i) / n
		var a := lerpf(-1.75, 1.75, k)
		var w := wide * pow(sin(PI * k), 0.7) + 0.004
		var h := 0.16 * sin(PI * k) + 0.003
		var out := Vector3(sin(a), 0, cos(a))
		for p: Array in [[r, 0.0, 0.0], [r - w * 0.4, h, 0.5], [r - w, 0.0, 1.0], [r - w * 0.4, -h, 0.5]]:
			st.set_uv(Vector2(k, p[2]))
			st.set_color(Color(1, 1, 1).lerp(Color(1.0, 0.5, 0.2), float(p[2])))
			st.add_vertex(out * float(p[0]) + Vector3(0, float(p[1]), 0))
	for i in n:
		for j in 4:
			var a := i * 4 + j
			var b := i * 4 + (j + 1) % 4
			for v: int in [a, b, a + 4, b, b + 4, a + 4]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

## Every hoof beat leaves a print that burns.
func _prints(gone: float) -> void:
	while step_n * 0.75 < gone:
		var side := dir.cross(Vector3.UP) * (0.26 if step_n % 2 == 0 else -0.26)
		var p := from + dir * (step_n * 0.75) + side
		burns.append(p)
		Bits3D.dirt(world, p, 4, 0.9)
		Blaze3D.wisp(world, p, randf_range(0.7, 1.2), 0.5)
		step_n += 1
	war.shake = maxf(war.shake, 0.12)

func _halt(_dt: float) -> void:
	# it slides to a stand, half rears and goes up in fire; he lands on his feet
	pace = move_toward(pace, 0.0, _dt * 4.0)
	rear = smoothstep(0.1, 0.4, clock) * 0.55
	if clock > 0.5:
		_dismount()
		go("burn")

func _dismount() -> void:
	if horse == null or not is_instance_valid(horse):
		return
	if horse.visible:
		var c := at_me() + Vector3(0, 1.2, 0)
		Blaze3D.fireball(world, c, 0.36)
		Bits3D.sparks(world, c, Vector3.UP, FLAME, 26, 7.0)
		Bits3D.ring(world, at_me(), FLAME, 4.5, 0.45)
		Sfx.play("fire_catch")
	horse.queue_free()
	horse = null
	if is_instance_valid(ride):
		ride.leave()
	f.riding = false
	if f.state == "cast":
		f.busy = 0.35
	if drive and f.alive():
		f.holder.rotation.y = atan2(at_foe().x - at_me().x, at_foe().z - at_me().z)
	if burns.size() > 2:
		var mid: Vector3 = (burns[0] + burns[-1]) * 0.5
		var spots: Array = []
		for p: Vector3 in burns:
			spots.append([p - mid, randf_range(0.7, 0.95), randf_range(0.8, 1.35)])
		var far: float = burns[0].distance_to(burns[-1]) * 0.5
		var span := Vector3(absf(dir.x) * far + 0.4, 0.7, absf(dir.z) * far + 0.4)
		lane = Blaze3D.lit(world, mid, spots, span, 6, 24)
		lane.warm(1.0)
		lane.snd = Blaze3D.hum(lane)

func _burning(dt: float) -> void:
	if not is_instance_valid(lane):
		queue_free()
		return
	var out := clock > BURN or ended()
	lane.warm(move_toward(lane.heat, 0.0 if out else 1.0, dt * 1.6))
	if out:
		if lane.heat <= 0.02:
			lane.queue_free()
			queue_free()
		return
	sap_t += dt
	if sap_t >= 0.5:
		sap_t = 0.0
		var p := at_foe() - from
		var along := p.dot(dir)
		if along > -0.3 and along < step_n * 0.75 and (p - dir * along).length() < 0.95 and not f.foe.downed():
			war._volley_poison(f)

func _exit_tree() -> void:
	if is_instance_valid(f):
		f.riding = false
	if is_instance_valid(ride):
		ride.leave()
	for n in [pyre, lane, snd]:
		if is_instance_valid(n):
			n.queue_free()

func _loop(key: String) -> AudioStreamPlayer:
	if not Data.sound_on or not Sfx.bank.has(key):
		return null
	var st := (Sfx.bank[key][0] as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	st.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = -1.0
	world.add_child(p)
	p.play()
	return p

# ---------------- the horse moves ----------------

func _bend(n: String, a: float) -> void:
	var r: Array = rest[n]
	sk.set_bone_pose_rotation(idx[n], (r[0] as Quaternion) * Quaternion(r[1] as Vector3, a))

func _pose(dt: float) -> void:
	gait = fposmod(gait + dt * lerpf(0.6, 2.7, pace), 1.0)
	var g := pace
	var t := Time.get_ticks_msec() * 0.001
	var th := gait * TAU
	var rock := sin(th) * g
	var up := REAR * rear
	_bend("body", up + rock * 0.13)
	_bend("chest", -rock * 0.1 + rear * -0.1)
	_bend("neck1", lerpf(0.0, 0.28, g) - rock * 0.16 + rear * 0.28)
	_bend("neck2", lerpf(0.0, 0.14, g) - rock * 0.08 + rear * 0.12 + sin(t * 2.0) * 0.03)
	_bend("head", lerpf(0.0, -0.3, g) + rock * 0.1 + rear * (0.25 + 0.12 * sin(t * 16.0)))
	_bend("tail1", g * 0.55 + sin(t * 9.0) * 0.1 + rear * 0.5)
	_bend("tail2", g * 0.3 + sin(t * 9.0 - 0.9) * 0.16)
	_bend("tail3", g * 0.25 + sin(t * 9.0 - 1.8) * 0.2)
	for leg: Array in [["f", "L", 0.5], ["f", "R", 0.62], ["h", "L", 0.0], ["h", "R", 0.13]]:
		var a := th - float(leg[2]) * TAU
		var swing := cos(a)
		var fold := maxf(0.0, -sin(a)) * g
		var s := String(leg[1])
		if leg[0] == "f":
			# in the air it paws, one after the other
			var paw := sin(t * 13.0 + (0.0 if s == "L" else PI)) * 0.3
			_bend("f1" + s, -0.52 * swing * g - rear * (0.62 + paw))
			_bend("f2" + s, -0.3 * swing * g - 0.62 * fold - rear * (0.75 + paw * 0.6))
			_bend("f3" + s, 1.75 * fold + rear * (1.75 + paw))
			_bend("f4" + s, 0.7 * fold + rear * 0.6)
		else:
			_bend("h1" + s, (-0.62 * swing - 0.12) * g + rear * 0.12)
			_bend("h2" + s, 0.55 * fold + 0.1 * swing * g + rear * 0.3)
			_bend("h3" + s, -0.75 * fold + rear * 0.02)
			_bend("h4" + s, 0.9 * fold + rear * 0.28)
	# the lowest hoof is on the sand (in the gallop it leaves the ground once a stride)
	var low := INF
	for n in ["f4L", "f4R", "h4L", "h4R"]:
		var gp := sk.get_bone_global_pose(idx[n])
		low = minf(low, (sk.transform * gp * (sk.get_bone_global_rest(idx[n]).affine_inverse() * Vector3(sk.get_bone_global_rest(idx[n]).origin.x, 0.0, sk.get_bone_global_rest(idx[n]).origin.z))).y)
	var hop := maxf(0.0, sin(th + 0.6)) * 0.16 * g
	var seat := sk.get_bone_global_pose(idx["chest"]) * (sk.get_bone_global_rest(idx["chest"]).affine_inverse() * SEAT)
	var yaw := atan2(dir.x, dir.z)
	var b := Basis(Vector3.UP, yaw)
	var me := at_me()
	horse.basis = b.scaled(Vector3.ONE * SIZE)
	var flat := b * Vector3(seat.x, 0, seat.z) * SIZE
	horse.global_position = Vector3(me.x - flat.x, (hop - low) * SIZE - sunk * 2.9, me.z - flat.z)
	coat_m.set_shader_parameter("hot", sunk * 0.8)
	mane_m.set_shader_parameter("hot", sunk)
	# he sits on it
	var y := horse.global_position.y + seat.y * SIZE
	f.holder.position.y = maxf(0.0, lerpf(0.0, y - ride.hips * f.holder.scale.y, ride.w))
	ride.tip = lerpf(0.0, 0.32, g) + rock * 0.06

## Him in the saddle: legs round the horse, back with its stride; the arms stay with the
## clip that plays, or lift the halberd while the horse rears.
class Seat extends SkeletonModifier3D:
	var f: Fighter3D
	var b := {}
	var w := 0.0
	var lift := 0.0
	var tip := 0.0
	var hips := 1.0          # how high his hips are over his feet
	var going := false
	var X: Transform3D
	var XB: Basis

	static func add(who: Fighter3D) -> Seat:
		var s := Seat.new()
		s.f = who
		var sks := who.holder.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty():
			return s
		for n in ["Hips", "Spine", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]:
			s.b[n] = Char3D.bone(sks[0], n)
		s.name = "Seat"
		sks[0].add_child(s)
		sks[0].move_child(s, 0)
		return s

	func leave() -> void:
		going = true
		if get_parent() == null:
			free()

	func _process(dt: float) -> void:
		if going:
			w = move_toward(w, 0.0, dt * 5.0)
			if f != null and is_instance_valid(f.holder) and w > 0.0:
				f.holder.position.y = maxf(f.holder.position.y, 0.0)
			if w <= 0.0:
				queue_free()

	func _turn(s: Skeleton3D, n: String, r: Basis) -> void:
		var g := s.get_bone_global_pose(b[n])
		var o := XB.inverse() * r * XB * g.basis.orthonormalized()
		s.set_bone_global_pose(b[n], Transform3D(o.scaled_local(g.basis.get_scale()), g.origin))

	func _aim(s: Skeleton3D, n: String, child: String, to: Vector3, k: float) -> void:
		var d := (X * s.get_bone_global_pose(b[child]).origin - X * s.get_bone_global_pose(b[n]).origin).normalized()
		_turn(s, n, Basis(Quaternion.IDENTITY.slerp(Quaternion(d, to.normalized()), k)))

	func _process_modification() -> void:
		var s := get_skeleton()
		if s == null or w <= 0.001 or not is_instance_valid(f.holder):
			return
		for n in b:
			if int(b[n]) < 0:
				return
		X = f.holder.global_transform.affine_inverse() * s.global_transform
		XB = X.basis.orthonormalized()
		hips = lerpf(hips, (X * s.get_bone_global_pose(b["Hips"]).origin).y, 0.5)
		_turn(s, "Spine", Basis(Vector3.RIGHT, tip * w))
		for side: Array in [["Left", 1.0], ["Right", -1.0]]:
			var x := float(side[1])
			_aim(s, side[0] + "UpLeg", side[0] + "Leg", Vector3(x * 0.78, -0.5, 0.52), w)
			_aim(s, side[0] + "Leg", side[0] + "Foot", Vector3(x * 0.02, -1.0, -0.28), w)
		if lift > 0.0:
			_aim(s, "RightArm", "RightForeArm", Vector3(-0.55, 0.85, 0.05), lift * w)
			_aim(s, "RightForeArm", "RightHand", Vector3(-0.1, 1.0, 0.15), lift * w)
			_turn(s, "RightHand", Basis(Vector3.RIGHT, 1.0 * lift * w))     # the blade to the sky
			_aim(s, "LeftArm", "LeftForeArm", Vector3(0.45, -0.55, 0.65), lift * w)
			_aim(s, "LeftForeArm", "LeftHand", Vector3(-0.25, 0.1, 0.9), lift * w)
