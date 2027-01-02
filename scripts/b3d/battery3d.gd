class_name Battery3D
extends Node3D
## Selim's ultimate, "Grand Battery": a cannon taller than he is rises out of the sand at his
## side and fires three times where the opponent stands. A red ring closes on the sand before
## each ball comes down, so he can run out of it; every hole burns STAY seconds.
## The third is one huge ball of fire: the gun is charged longer, the ring is twice as wide, the
## arena shakes and a burning crater stays.
## Online the shooter's phone says where each ball goes ("mark"), as for Volley3D.

const SHOTS := 3
const AIM := 0.85            # the barrel turns to him, the ring closes
const FLY := 0.75
const PEAK := 3.4
const HIT := 2.0             # metres round the hole
const BURN := 1.7
const STAY := 4.0
const BEAT := 0.5
const SIZE := 1.95           # metres of one unit of the model
const MUZZLE := Vector3(0, 1.09, 1.18)
const SIDE := 2.7
const DEEP := 3.0
const BIG_AIM := 1.5         # the last ball: charged, higher and longer in the air
const BIG_FLY := 1.15
const BIG_PEAK := 3.8
const BIG_HIT := 4.0
const BIG_BURN := 3.1
const BIG_STAY := 6.0
const RED := Color(1.0, 0.36, 0.12)

const HOLE := "shader_type spatial;
render_mode blend_mix, unshaded, shadows_disabled, depth_draw_never;
uniform float k = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
varying vec3 q;
void vertex() { q = VERTEX; }
void fragment() {
	float r = length(q.xz);
	float m = n(q.xz * 7.0) * 0.6 + n(q.xz * 15.0) * 0.4;
	float ember = smoothstep(0.55, 0.75, n(q.xz * 9.0 + TIME * 0.35) * 0.7 + m * 0.4) * smoothstep(0.95, 0.4, r);
	ALBEDO = mix(vec3(0.07, 0.045, 0.035), vec3(1.0, 0.42, 0.08), ember * k);
	ALPHA = smoothstep(1.0, 0.62, r + m * 0.3) * 0.92 * min(1.0, k * 2.0);
}"
static var _hole: Shader = null

var war: Node
var f: Fighter3D
var world: Node3D
var own := false
var remote := false
var gun: Node3D
var ring: MeshInstance3D
var core: MeshInstance3D
var ring_m: StandardMaterial3D
var home := Vector3.ZERO
var pt := Vector3.ZERO
var marks: Array = []
var shot := 0
var clock := 0.0
var phase := "come"          # come / aim / fire / leave / done
var show_t := 0.9
var kick := 0.0
var high := 0.0             # the barrel raised for the far, steep shot
var face := Vector3.BACK
var beat := 0.0
var last := false            # the huge one is in the barrel
var u := {}
var charge: Node3D
var charge_m: ShaderMaterial
var holes: Array = []        # {"n", "at", "life", "beat", "m"}

static func raise(battle: Node, into: Node3D, who: Fighter3D, u: Dictionary, mine: bool, far: bool) -> Battery3D:
	var s := Battery3D.new()
	s.war = battle
	s.world = into
	s.f = who
	s.u = u
	s.own = mine
	s.remote = far
	s.show_t = float(u["hit"])
	into.add_child(s)
	s.face = who.forward()
	# at his left side, away from the buttons; at the right one if a wall stands there
	var at := who.holder.global_position
	var left := Vector3(s.face.z, 0, -s.face.x)
	var spot := at + left * SIDE - s.face * 0.3
	if Vector2(spot.x, spot.z).length() > battle.ARENA_R - 3.0:
		spot = at - left * SIDE - s.face * 0.3
	s.home = Vector3(spot.x, 0, spot.z)
	s.gun = (load(String(u["model"])) as PackedScene).instantiate()
	s.gun.scale = Vector3.ONE * SIZE
	s.add_child(s.gun)
	s.pt = s._foe_at()
	s.ring_m = StandardMaterial3D.new()
	s.ring_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.ring_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.ring_m.albedo_color = battle.side_color(who) if battle.team_on() else RED
	for i in 2:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.93
		tm.outer_radius = 1.0
		tm.rings = 44
		tm.ring_segments = 5
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = s.ring_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		s.add_child(mi)
		if i == 0:
			s.ring = mi
		else:
			s.core = mi
	s._stand(0.0)
	Sfx.play("quake")
	Sfx.play("cannon_roll")
	battle.shake = maxf(battle.shake, 0.3)
	return s

func _foe_at() -> Vector3:
	var p: Vector3 = f.foe.holder.global_position
	return Vector3(p.x, 0.0, p.z)

func _stand(k: float) -> void:
	gun.global_position = home - face * kick + Vector3(0, -DEEP * (1.0 - k), 0)
	gun.rotation = Vector3(-0.22 * kick - 0.3 * high, atan2(face.x, face.z), 0)

func _turn(dt: float) -> void:
	var to := pt - home
	to.y = 0
	if to.length() > 0.5:
		var a := lerp_angle(atan2(face.x, face.z), atan2(to.x, to.z), minf(1.0, dt * 7.0))
		face = Vector3(sin(a), 0, cos(a))

func _process(dt: float) -> void:
	clock += dt
	kick = move_toward(kick, 0.0, dt * 1.3)
	high = move_toward(high, 1.0 if last and phase in ["aim", "fire"] else 0.0, dt * 1.6)
	if phase in ["come", "aim", "fire"] and (not f.alive() or String(war.over) != ""):
		_go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			_stand(1.0 - pow(1.0 - k, 3.0))
			beat -= dt
			if beat <= 0.0:
				beat = 0.12
				Bits3D.dirt(world, home + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.6, 1.6)), 8, 1.2)
			pt = _foe_at()
			if k >= 1.0:
				Bits3D.ring(world, home, Color(1.0, 0.8, 0.4), 3.2, 0.45)
				_go("aim")
		"aim":
			var k := clampf(clock / _aim(), 0.0, 1.0)
			pt = pt.lerp(_foe_at(), minf(1.0, dt * 6.0))
			_turn(dt)
			_stand(1.0)
			_rings(lerpf(1.7, 1.25, k), 0.35 + 0.4 * k)
			if last:
				_load(k, dt)
			if k >= 1.0 and not (remote and marks.is_empty() and clock < _aim() + 0.7):
				if not marks.is_empty():
					pt = marks.pop_front()
				elif own:
					war._volley_mark(f, pt)
				_fire()
		"fire":
			_turn(dt)
			_stand(1.0)
			_rings(lerpf(1.25, 1.0, clampf(clock / _fly(), 0.0, 1.0)), 1.0)
			if clock >= _fly() + 0.05:
				_go("aim" if shot < SHOTS else "leave")
		"leave":
			ring.visible = false
			core.visible = false
			_stand(1.0 - smoothstep(0.5, 1.6, clock))
			if clock > 1.6:
				gun.visible = false
				_go("done")
		"done":
			if holes.is_empty():
				queue_free()
	_fires(dt)

func _go(p: String) -> void:
	phase = p
	clock = 0.0
	if p == "aim":
		last = shot == SHOTS - 1
		if last:
			Sfx.play("cannon_charge")
	elif charge != null:
		charge.queue_free()
		charge = null

func _aim() -> float:
	return BIG_AIM if last else AIM

func _fly() -> float:
	return BIG_FLY if last else FLY

## Fire gathers in the mouth of the gun, and it trembles.
func _load(k: float, dt: float) -> void:
	if charge == null:
		charge = Node3D.new()
		add_child(charge)
		charge_m = Blaze3D.mat("haze", Blaze3D.HAZE)
		var sm := SphereMesh.new()
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = charge_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * 3.0
		charge.add_child(mi)
	var at := gun.to_global(MUZZLE)
	charge.global_position = at
	charge.scale = Vector3.ONE * lerpf(0.2, 1.5, k)
	charge_m.set_shader_parameter("k", 1.0 + 1.5 * k)
	gun.global_position += Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 0.035 * k
	war.shake = maxf(war.shake, 0.22 * k)
	beat -= dt
	if beat <= 0.0:
		beat = 0.07
		var a := randf() * TAU
		Blaze3D.wisp(world, at + (gun.global_basis.x.normalized() * sin(a) + Vector3(0, cos(a), 0)) * 0.3 * k, lerpf(0.3, 1.0, k), 0.3)

## The outer ring closes on the inner one: when they meet, the ball is there.
func _rings(wide: float, a: float) -> void:
	for m: MeshInstance3D in [ring, core]:
		m.visible = true
		m.global_position = pt + Vector3(0, 0.05, 0)
	var rad := BIG_HIT if last else HIT
	core.scale = Vector3(rad, 0.5, rad)
	ring.scale = Vector3(rad * wide, 0.5, rad * wide)
	ring_m.albedo_color.a = a

func _fire() -> void:
	_go("fire")
	shot += 1
	var from := gun.to_global(MUZZLE)
	var up := (gun.global_basis.z.normalized() + Vector3(0, 0.25, 0)).normalized()
	kick = 1.3 if last else 0.75
	var big := last
	Sfx.play("cannon_giant" if big else "cannon_fire")
	war.shake = maxf(war.shake, 0.8 if big else 0.45)
	Bits3D.flash(world, from, Color(1.0, 0.7, 0.3), 12.0 if big else 7.0, 0.3)
	Bits3D.star(world, from + up * 0.3, up, Color(1.0, 0.6, 0.2), 3.0 if big else 1.8)
	Bits3D.sparks(world, from, up, Color(1.0, 0.75, 0.35), 40 if big else 22, 9.0)
	Bits3D.dirt(world, home - face * 1.0, 26 if big else 12, 1.8 if big else 1.2)
	for i in 5 if big else 3:
		Blaze3D.wisp(world, from + up * (0.5 + 0.55 * i), (1.7 if big else 1.0) - 0.15 * i, 0.3 + 0.05 * i)
	var r := 0.95 if big else 0.36
	var ball := Blaze3D.comet(world, r)
	var to := pt
	var peak := BIG_PEAK if big else PEAK
	var last_k := [0.0]
	var fly := func(k: float) -> void:
		ball.global_position = from.lerp(to, k) + Vector3(0, peak * 4.0 * k * (1.0 - k), 0)
		var way := (to - from) + Vector3(0, peak * 4.0 * (1.0 - 2.0 * k), 0)
		ball.global_basis = Basis.looking_at(-way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.RIGHT)
		if k - float(last_k[0]) > (0.035 if big else 0.07):
			last_k[0] = k
			Blaze3D.wisp(world, ball.global_position - way.normalized() * r, r * randf_range(1.6, 2.3), 0.45)
	fly.call(0.0)
	var tw := ball.create_tween()
	tw.tween_method(fly, 0.0, 1.0, _fly())
	tw.tween_callback(func():
		ball.queue_free()
		_land(to, big))

func _land(at: Vector3, big: bool) -> void:
	if not is_inside_tree():
		return
	Sfx.play("cannon_quake" if big else "boss_slam")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 1.3 if big else 0.55)
	Blaze3D.fireball(world, at + Vector3(0, 0.6 if big else 0.3, 0), 1.35 if big else 0.6)
	Bits3D.dirt(world, at, 44 if big else 24, 3.0 if big else 2.0)
	Bits3D.ring(world, at + Vector3(0, 0.08, 0), RED, 9.0 if big else 3.6, 0.65 if big else 0.4)
	Bits3D.flash(world, at + Vector3(0, 1.0, 0), RED, 10.0 if big else 5.0, 0.4)
	if big:
		Bits3D.shell(world, at, RED, BIG_HIT + 1.0, 0.5)
		Bits3D.shell(world, at, Color(1.0, 0.85, 0.4), 3.0, 0.35)
		Bits3D.rocks(world, at, 3.6, 18)
		war._later(0.16, func(): war.shake = maxf(war.shake, 0.8))
		war._volley_hits(f, at, BIG_HIT, float(u["last"]), float(u["down"]))
	else:
		war._volley_hits(f, at, HIT, float(u["mult"]))
	if _hole == null:
		_hole = Shader.new()
		_hole.code = HOLE
	var wide := BIG_BURN if big else BURN
	var n := Node3D.new()
	world.add_child(n)
	n.global_position = at
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	disc.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = _hole
	disc.material_override = m
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(disc)
	disc.position.y = 0.03
	disc.scale = Vector3(wide, 1, wide) * (1.12 if big else 1.0)
	if big:
		var rim := MeshInstance3D.new()
		rim.mesh = _rim_mesh()
		var sand := StandardMaterial3D.new()
		sand.vertex_color_use_as_albedo = true
		sand.roughness = 1.0
		rim.material_override = sand
		rim.scale = Vector3(wide, wide * 0.02, wide)
		n.add_child(rim)
		rim.create_tween().tween_property(rim, "scale:y", wide, 0.18).set_ease(Tween.EASE_OUT)
	var spots: Array = []
	for i in 15 if big else 5:
		var a := i * 2.4
		var far := sqrt((i + 0.3) / (15.0 if big else 5.0)) * wide * 0.74
		var h := lerpf(3.0, 1.2, far / wide) if big else 1.3
		spots.append([Vector3(sin(a) * far, 0.0, cos(a) * far), (1.25 if big else 0.8) * randf_range(0.8, 1.1), h * randf_range(0.8, 1.2)])
	var fire := Blaze3D.lit(n, at, spots, Vector3(wide * 0.85, 1.7 if big else 0.8, wide * 0.85), 12 if big else 3, 40 if big else 10)
	if big:
		fire.snd = Blaze3D.hum(fire)
	holes.append({"n": n, "at": at, "life": BIG_STAY if big else STAY, "all": BIG_STAY if big else STAY, "wide": wide, "beat": BEAT, "m": m, "fire": fire})

## The lip of the crater: broken ground heaved up all round, dark and burnt inside.
static var _rim: ArrayMesh
static func _rim_mesh() -> ArrayMesh:
	if _rim != null:
		return _rim
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var seg := 30
	var prof := [[0.78, 0.0, Color(0.10, 0.06, 0.04)], [0.9, 0.085, Color(0.24, 0.14, 0.09)], [1.0, 0.1, Color(0.5, 0.33, 0.19)], [1.2, 0.0, Color(0.72, 0.47, 0.26)]]
	var pts: Array = []
	for i in seg:
		var a := i * TAU / seg
		var lump := 0.55 + 0.9 * absf(sin(i * 12.9898) * 43.7 - floorf(sin(i * 12.9898) * 43.7))
		var row: Array = []
		for p in prof:
			var r: float = float(p[0]) * (1.0 + 0.05 * sin(i * 7.3))
			row.append([Vector3(sin(a) * r, float(p[1]) * lump, cos(a) * r), p[2]])
		pts.append(row)
	for i in seg:
		var x: Array = pts[i]
		var y: Array = pts[(i + 1) % seg]
		for j in prof.size() - 1:
			for v: Array in [x[j], y[j], x[j + 1], y[j], y[j + 1], x[j + 1]]:
				st.set_color((v[1] as Color).srgb_to_linear())
				st.add_vertex(v[0])
	st.generate_normals()
	_rim = st.commit()
	return _rim

func _fires(dt: float) -> void:
	var keep: Array = []
	var bit := false
	for s in holes:
		s["life"] -= dt
		s["beat"] -= dt
		var k := clampf(float(s["life"]) / 0.9, 0.0, 1.0)
		s["m"].set_shader_parameter("k", k)
		(s["fire"] as Blaze3D).warm(k * smoothstep(0.0, 0.3, float(s["all"]) - float(s["life"])))
		if k < 1.0:
			s["n"].position.y -= dt * 0.12 * float(s["wide"])
		if s["beat"] <= 0.0:
			s["beat"] += BEAT
			var d: Vector3 = _foe_at() - s["at"]
			if not bit and d.length() < float(s["wide"]) and s["life"] > 0.0:
				bit = true
				war._volley_poison(f)
		if s["life"] > 0.0:
			keep.append(s)
		else:
			s["n"].queue_free()
	holes = keep

func _exit_tree() -> void:
	for s in holes:
		if is_instance_valid(s["n"]):
			s["n"].queue_free()
