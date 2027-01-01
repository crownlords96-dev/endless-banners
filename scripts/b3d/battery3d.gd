class_name Battery3D
extends Node3D
## Selim's ultimate, "Grand Battery": a cannon taller than he is rises out of the sand at his
## side and fires three times where the opponent stands. A red ring closes on the sand before
## each ball comes down, so he can run out of it; every hole burns STAY seconds.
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
var face := Vector3.BACK
var beat := 0.0
var holes: Array = []        # {"n", "at", "life", "beat", "m"}

static func raise(battle: Node, into: Node3D, who: Fighter3D, u: Dictionary, mine: bool, far: bool) -> Battery3D:
	var s := Battery3D.new()
	s.war = battle
	s.world = into
	s.f = who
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
	battle.shake = maxf(battle.shake, 0.3)
	return s

func _foe_at() -> Vector3:
	var p: Vector3 = f.foe.holder.global_position
	return Vector3(p.x, 0.0, p.z)

func _stand(k: float) -> void:
	gun.global_position = home - face * kick + Vector3(0, -DEEP * (1.0 - k), 0)
	gun.rotation = Vector3(-0.22 * kick, atan2(face.x, face.z), 0)

func _turn(dt: float) -> void:
	var to := pt - home
	to.y = 0
	if to.length() > 0.5:
		var a := lerp_angle(atan2(face.x, face.z), atan2(to.x, to.z), minf(1.0, dt * 7.0))
		face = Vector3(sin(a), 0, cos(a))

func _process(dt: float) -> void:
	clock += dt
	kick = move_toward(kick, 0.0, dt * 1.3)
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
			var k := clampf(clock / AIM, 0.0, 1.0)
			pt = pt.lerp(_foe_at(), minf(1.0, dt * 6.0))
			_turn(dt)
			_stand(1.0)
			_rings(lerpf(1.7, 1.25, k), 0.35 + 0.4 * k)
			if k >= 1.0 and not (remote and marks.is_empty() and clock < AIM + 0.7):
				if not marks.is_empty():
					pt = marks.pop_front()
				elif own:
					war._volley_mark(f, pt)
				_fire()
		"fire":
			_turn(dt)
			_stand(1.0)
			_rings(lerpf(1.25, 1.0, clampf(clock / FLY, 0.0, 1.0)), 1.0)
			if clock >= FLY + 0.05:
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

## The outer ring closes on the inner one: when they meet, the ball is there.
func _rings(wide: float, a: float) -> void:
	for m: MeshInstance3D in [ring, core]:
		m.visible = true
		m.global_position = pt + Vector3(0, 0.05, 0)
	core.scale = Vector3(HIT, 0.5, HIT)
	ring.scale = Vector3(HIT * wide, 0.5, HIT * wide)
	ring_m.albedo_color.a = a

func _fire() -> void:
	_go("fire")
	shot += 1
	var from := gun.to_global(MUZZLE)
	var up := (gun.global_basis.z.normalized() + Vector3(0, 0.25, 0)).normalized()
	kick = 0.75
	Sfx.play("ult_boom")
	Sfx.play("fire")
	war.shake = maxf(war.shake, 0.45)
	Bits3D.flash(world, from, Color(1.0, 0.7, 0.3), 7.0, 0.3)
	Bits3D.star(world, from + up * 0.3, up, Color(1.0, 0.6, 0.2), 1.8)
	Bits3D.sparks(world, from, up, Color(1.0, 0.75, 0.35), 22, 9.0)
	Bits3D.dirt(world, home - face * 1.0, 12, 1.2)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	ball.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.13, 0.12)
	m.metallic = 0.6
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = Color(1.0, 0.35, 0.08)
	m.emission_energy_multiplier = 0.7
	ball.material_override = m
	world.add_child(ball)
	Bits3D.torch(ball, Vector3.ZERO)
	var to := pt
	var fly := func(k: float) -> void:
		ball.global_position = from.lerp(to, k) + Vector3(0, PEAK * 4.0 * k * (1.0 - k), 0)
	fly.call(0.0)
	var tw := ball.create_tween()
	tw.tween_method(fly, 0.0, 1.0, FLY)
	tw.tween_callback(func():
		ball.queue_free()
		_land(to))

func _land(at: Vector3) -> void:
	if not is_inside_tree():
		return
	Sfx.play("boss_slam")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.55)
	Bits3D.blaze(world, at, RED, 1.35)
	Bits3D.dirt(world, at, 24, 2.0)
	war._volley_hits(f, at, HIT)
	if _hole == null:
		_hole = Shader.new()
		_hole.code = HOLE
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
	disc.scale = Vector3(BURN, 1, BURN)
	for i in 5:
		var a := i * TAU / 4.0 + 0.4
		Bits3D.torch(n, at + Vector3(sin(a), 0, cos(a)) * (0.0 if i == 4 else BURN * 0.55) + Vector3(0, 0.12, 0))
	for c in n.get_children():
		if c is CPUParticles3D:
			c.scale = Vector3.ONE * 1.7
	holes.append({"n": n, "at": at, "life": STAY, "beat": BEAT, "m": m})

func _fires(dt: float) -> void:
	var keep: Array = []
	var bit := false
	for s in holes:
		s["life"] -= dt
		s["beat"] -= dt
		s["m"].set_shader_parameter("k", clampf(float(s["life"]) / 0.9, 0.0, 1.0))
		if s["life"] < 0.8:
			for c in s["n"].get_children():
				if c is CPUParticles3D:
					c.emitting = false
		if s["beat"] <= 0.0:
			s["beat"] += BEAT
			var d: Vector3 = _foe_at() - s["at"]
			if not bit and d.length() < BURN and s["life"] > 0.0:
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
