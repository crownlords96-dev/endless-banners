class_name Volley3D
extends Node3D
## Cleopatra's ultimate, "Three Arrows of the Nile": the river wells up under the opponent and
## he wades in it at half his pace, while a giant bow appears above her. She aims
## each of its three arrows herself: a green ring on the sand shows where it comes down (the
## opponent's own ring follows him a little late, so he can run out of it). An arrow strikes
## who stands there, stays in the sand STAY seconds and breathes poison round itself.
## The third arrow is a giant: a wider ring, a blow that throws him down.
## Online the shooter's phone says where each arrow goes ("mark").

const SHOTS := 3
const AIM := 0.95            # seconds she aims each one
const LOCK := 0.30           # the ring stands still before the arrow leaves
const FLY := 0.50            # up and over, then down onto the ring
const PEAK := 2.6
const HIT := 1.35            # metres: the arrow itself strikes
const CLOUD := 2.3           # metres of poison round it
const STAY := 5.0
const BEAT := 0.5
const BOW := 3.3            # metres of one unit of the bow
const ARROW := 0.78          # the arrow against the bow
const BIG := 1.75            # the third arrow against the others
const BIG_AIM := 1.25        # and how much longer she draws it
const BIG_HIT := 2.7
const FLOOD := 7.0           # metres of river round the place where he stood
const SLOW := 0.55
const REST := -0.27
const FULL := -0.98
const TIP := 0.80
const GREEN := Color(0.30, 0.95, 0.42)

const SMOKE := "shader_type spatial;
render_mode blend_mix, cull_back, unshaded, shadows_disabled, depth_draw_never;
uniform float k = 1.0;
uniform float seed = 0.0;
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
varying vec3 q;
void vertex() {
	q = VERTEX * 2.4 + vec3(seed, seed * 1.7 - TIME * 0.5, 0.0);
	VERTEX *= 0.82 + 0.4 * n(VERTEX * 2.0 + vec3(seed, TIME * 0.6, 0.0));
}
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float m = n(q) * 0.65 + n(q * 2.1) * 0.35;
	ALBEDO = mix(vec3(0.05, 0.26, 0.12), vec3(0.36, 0.86, 0.34), m);
	ALPHA = smoothstep(0.0, 0.75, face) * smoothstep(0.22, 0.7, m) * 0.62 * k;
}"
static var _smoke: Shader = null
static var _wood: BaseMaterial3D = null

var war: Node
var u := {}
var f: Fighter3D
var world: Node3D
var own := false
var remote := false          # the other phone aims: wait for its marks
var bow: Node3D
var arrow: Node3D
var strings: Array = []
var mark: Node3D
var mark_m: StandardMaterial3D
var pt := Vector3.ZERO
var marks: Array = []        # sent by the other phone
var shot := 0
var clock := 0.0
var phase := "come"          # come / aim / lock / loose / rest / leave
var show_t := 0.9
var draw := 0.0
var face := Vector3.BACK
var water: Water3D
var mid := Vector3.ZERO      # of the river
var tide := 0.0              # 0..1: how far it has come
var slowed := false
var last := false            # the giant one is on the string
var stuck: Array = []        # {"n", "at", "life", "beat", "smoke": []}

static func raise(battle: Node, into: Node3D, who: Fighter3D, u: Dictionary, mine: bool, far: bool) -> Volley3D:
	var s := Volley3D.new()
	s.war = battle
	s.world = into
	s.f = who
	s.u = u
	s.own = mine
	s.remote = far
	s.show_t = float(u["hit"])
	into.add_child(s)
	s.bow = Node3D.new()
	s.add_child(s.bow)
	s.bow.add_child((load(String(u["model"])) as PackedScene).instantiate())
	s.arrow = s._new_arrow(s.bow, ARROW)
	for i in 2:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.009
		cm.bottom_radius = 0.009
		cm.height = 1.0
		cm.radial_segments = 6
		c.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.88, 0.62)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.85, 0.45)
		m.emission_energy_multiplier = 0.6
		c.material_override = m
		s.bow.add_child(c)
		s.strings.append(c)
	s.mark = Node3D.new()
	s.add_child(s.mark)
	s.mark_m = StandardMaterial3D.new()
	s.mark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.mark_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.mark_m.albedo_color = battle.side_color(who) if battle.team_on() else GREEN
	for r: Array in [[HIT - 0.09, HIT], [0.16, 0.26]]:
		var tm := TorusMesh.new()
		tm.inner_radius = r[0]
		tm.outer_radius = r[1]
		tm.rings = 40
		tm.ring_segments = 5
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.scale.y = 0.35
		mi.material_override = s.mark_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.mark.add_child(mi)
	for i in 4:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.03, 0.42)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = s.mark_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.mark.add_child(mi)
		mi.position = Vector3(sin(i * PI * 0.5), 0, cos(i * PI * 0.5)) * (HIT + 0.12)
		mi.rotation.y = i * PI * 0.5
	s.mark.visible = false
	s.face = who.forward()
	s.pt = s._foe_at()
	s.mid = s.pt
	s.water = Water3D.lay(s, into, who, FLOOD, s._under)
	s.water.m.set_shader_parameter("round", 1.0)
	s.water.m.set_shader_parameter("mid", Vector2(s.mid.x, s.mid.z))
	s.water.m.set_shader_parameter("deep", Vector3(0.0, 0.36, 0.37))
	s.water.m.set_shader_parameter("clear", Vector3(0.04, 0.6, 0.5))
	s.water.sheet.position = Vector3(s.mid.x, Water3D.LEVEL, s.mid.z)
	Sfx.play("nile_rise")
	Sfx.play("bow_giant")
	s._hang(0.0)
	return s

func _new_arrow(into: Node3D, k: float) -> Node3D:
	var a: Node3D = (load("res://assets/3d/fx/cleopatra_ult_arrow.glb") as PackedScene).instantiate()
	a.scale = Vector3.ONE * k
	into.add_child(a)
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		if _wood == null:
			# a shaft that stands right before the camera thins out
			_wood = mi.get_active_material(0).duplicate()
			_wood.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			_wood.distance_fade_min_distance = 2.4
			_wood.distance_fade_max_distance = 5.0
		mi.material_override = _wood
	return a

func _foe_at() -> Vector3:
	var p: Vector3 = f.foe.holder.global_position
	return Vector3(p.x, 0.0, p.z)

## Where she points now.
func _aimed() -> Vector3:
	if own and not war.ai_off:
		var g: Vector3 = war._ground_under(war.aim_point())
		var off := g - f.holder.global_position
		off.y = 0
		return f.holder.global_position + off.limit_length(15.0)
	return _foe_at()

## Is this place under the river now?
func _under(p: Vector3) -> bool:
	return tide > 0.0 and Vector2(p.x - mid.x, p.z - mid.z).length() < FLOOD * (tide * 0.84 - 0.06)

## It wells up while the bow comes and runs off after the last arrow; he is slow in it.
func _river(dt: float) -> void:
	# it stays a moment longer, so that the giant one is seen to strike water
	var on := phase in ["come", "aim", "lock", "loose", "leave"] or phase == "done" and clock < 0.8
	if on:
		tide = minf(1.0, tide + dt / show_t)
	elif tide > 0.0:
		if tide >= 1.0:
			Sfx.play("sea_out")
		tide = maxf(0.0, tide - dt * 0.7)
	water.visible = tide > 0.0
	water.m.set_shader_parameter("front", lerpf(-0.2, 0.84, tide) if on else 0.84)
	water.m.set_shader_parameter("gone", 0.0 if on else 1.0 - tide)
	water.sheet.position.y = Water3D.LEVEL if on else lerpf(0.02, Water3D.LEVEL, tide)
	if water.visible:
		water.wade(dt)
	var foe: Fighter3D = f.foe
	var wades := on and foe.alive() and not foe.airborne() and _under(foe.holder.global_position)
	if wades != slowed:
		slowed = wades
		foe.pace(SLOW if wades else 1.0)

## The bow hangs over her, tilted so that she sees its limbs, its arrow toward the ring.
func _hang(k: float) -> void:
	var at := f.holder.global_position + Vector3(0, 4.5 + 1.6 * (1.0 - k), 0) + face * 1.6
	at.y += sin(Time.get_ticks_msec() * 0.0018) * 0.05
	# held flat like a pair of wings and pointing up: the arrow goes over in a high arc, and
	# from behind her the whole bow is seen, not its edge
	var to := pt - at
	to.y = 0
	to = (to.normalized() + Vector3(0, 0.62, 0)).normalized()
	bow.global_position = at
	bow.global_basis = Basis.looking_at(-to, Vector3.UP) * Basis(Vector3.BACK, -PI * 0.5) * Basis.from_scale(Vector3.ONE * BOW * maxf(0.02, k))
	var nock := Vector3(0, 0, lerpf(REST, FULL, draw))
	var size := ARROW * (lerpf(1.0, BIG, smoothstep(0.1, 0.7, draw)) if last else 1.0)
	arrow.scale = Vector3.ONE * size
	arrow.position = nock + Vector3(0, 0, 2.0 * size - 0.02)
	for i in 2:
		var tip := Vector3(0, TIP * (1.0 if i == 0 else -1.0), REST)
		var d := nock - tip
		var c: Node3D = strings[i]
		c.position = (nock + tip) * 0.5
		c.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1))

func _process(dt: float) -> void:
	clock += dt
	face = face.slerp(f.forward(), minf(1.0, dt * 6.0)).normalized() if face.dot(f.forward()) > -0.95 else f.forward()
	if phase != "leave" and phase != "done" and (not f.alive() or String(war.over) != ""):
		_go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			_hang(1.0 - pow(1.0 - k, 3.0))
			pt = _foe_at()
			if k >= 1.0:
				_go("aim")
		"aim":
			var k := clampf(clock / (BIG_AIM if last else AIM), 0.0, 1.0)
			draw = smoothstep(0.0, 0.8, k)
			pt = pt.lerp(_aimed(), minf(1.0, dt * (9.0 if own else 4.5)))
			mark.visible = true
			mark_m.albedo_color.a = 0.45 + 0.35 * k
			_hang(1.0)
			if remote and k >= 1.0 and marks.is_empty() and clock < (BIG_AIM if last else AIM) + 0.7:
				pass      # his phone has not said yet
			elif k >= 1.0:
				if not marks.is_empty():
					pt = marks.pop_front()
				elif own:
					war._volley_mark(f, pt)
				_go("lock")
		"lock":
			mark_m.albedo_color.a = 1.0
			_hang(1.0)
			if clock >= LOCK:
				_loose()
		"loose":
			draw = maxf(0.0, draw - dt * 14.0)
			_hang(1.0)
			if clock >= FLY + 0.12:
				if shot >= SHOTS:
					_go("leave")
				else:
					arrow.visible = true
					_go("aim")
		"leave":
			mark.visible = false
			_hang(maxf(0.0, 1.0 - clock / 0.45))
			if clock >= 0.45:
				bow.visible = false
				_go("done")
		"done":
			if stuck.is_empty() and tide <= 0.0:
				queue_free()
	mark.global_position = pt + Vector3(0, 0.05 + (Water3D.LEVEL if _under(pt) else 0.0), 0)
	mark.scale = mark.scale.lerp(Vector3.ONE * (BIG_HIT / HIT if last else 1.0), minf(1.0, dt * 8.0))
	mark.rotation.y += dt * 1.4
	_river(dt)
	_poison(dt)

func _go(p: String) -> void:
	phase = p
	clock = 0.0
	if p == "aim":
		last = shot == SHOTS - 1
		Sfx.play("bow_giant" if last else "bow_draw")

func _loose() -> void:
	_go("loose")
	shot += 1
	arrow.visible = false
	Sfx.play("arrow_giant" if last else "arrow_big")
	var size := ARROW * BOW * (BIG if last else 1.0)
	var a := _new_arrow(world, size)
	var from := arrow.global_position
	var to := pt
	# it leans back toward her where it stands
	var way := to - from
	way.y = 0
	var lie := (way.normalized() * 0.55 + Vector3(0, -1.0, 0)).normalized()
	var big := Basis.from_scale(Vector3.ONE * size)
	var end := to + lie * 0.2 * size
	var giant := last
	var fly := func(k: float) -> void:
		var p := from.lerp(end, k) + Vector3(0, PEAK * 4.0 * k * (1.0 - k), 0)
		var d := (end - from) + Vector3(0, PEAK * 4.0 * (1.0 - 2.0 * k), 0)
		a.global_position = p
		a.global_basis = Basis.looking_at(-d.normalized(), Vector3.UP) * big
	fly.call(0.0)
	Bits3D.flash(world, from, GREEN, 3.0, 0.25)
	var tw := a.create_tween()
	tw.tween_method(fly, 0.0, 1.0, FLY)
	tw.tween_callback(func():
		a.global_basis = Basis.looking_at(-lie, Vector3.UP) * big
		_land(a, to, giant))
	tw.tween_property(a, "rotation:z", a.rotation.z + 0.05, 0.05)
	tw.tween_property(a, "rotation:z", a.rotation.z, 0.12)

func _land(a: Node3D, at: Vector3, giant: bool) -> void:
	var k := 2.0 if giant else 1.0
	Sfx.play("quake")
	Sfx.play("nile_burst" if giant else "hit_heavy")
	war.shake = maxf(war.shake, 0.9 if giant else 0.4)
	if _under(at):
		water.plunge(at, 1.0 + 0.7 * k)
		water.splash(at, 14 * int(k))
		if giant:
			water.crown(at, 4.6)
			water.crown(at, 2.4)
			for i in 6:     # the whole river is struck: rings run out to its banks
				var b := i * TAU / 6.0
				water.ripple(at + Vector3(sin(b), 0, cos(b)) * 1.6, 2.4)
	else:
		Bits3D.dirt(world, at, 16 * int(k), 1.4 * k)
		if giant:
			Bits3D.rocks(world, at, 2.6, 12)
	Bits3D.ring(world, at + Vector3(0, 0.25, 0), GREEN, 6.5 if giant else CLOUD, 0.6 if giant else 0.45)
	Bits3D.flash(world, at + Vector3(0, 0.8, 0), GREEN, 3.0 * k, 0.4)
	if giant:
		Bits3D.shell(world, at, GREEN, 3.6, 0.4)
		war._volley_hits(f, at, BIG_HIT, float(u["last"]), float(u["down"]))
	else:
		war._volley_hits(f, at, HIT, float(u["mult"]))
	if _smoke == null:
		_smoke = Shader.new()
		_smoke.code = SMOKE
	var s := {"n": a, "at": at, "life": STAY, "beat": BEAT, "smoke": []}
	for i in 7:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 16
		sm.rings = 8
		var m := ShaderMaterial.new()
		m.shader = _smoke
		m.set_shader_parameter("seed", randf() * 20.0)
		m.set_shader_parameter("k", 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		var w := i * TAU / 6.0
		var r := 0.0 if i == 6 else CLOUD * 0.58
		mi.global_position = at + Vector3(sin(w) * r, 0.35, cos(w) * r)
		mi.scale = Vector3(0.95, 0.55, 0.95) * randf_range(0.85, 1.15)
		s["smoke"].append({"n": mi, "m": m, "w": w, "r": r, "y": randf_range(0.2, 0.45)})
	stuck.append(s)

func _poison(dt: float) -> void:
	var keep: Array = []
	var bit := false
	for s in stuck:
		s["life"] -= dt
		s["beat"] -= dt
		var k := minf(1.0, (STAY - float(s["life"])) / 0.5) * clampf(float(s["life"]) / 0.8, 0.0, 1.0)
		for c in s["smoke"]:
			c["w"] += dt * 0.35
			c["n"].global_position = s["at"] + Vector3(sin(c["w"]) * c["r"], c["y"] + 0.12 * sin(c["w"] * 3.0), cos(c["w"]) * c["r"])
			c["m"].set_shader_parameter("k", k)
		if s["beat"] <= 0.0:
			s["beat"] += BEAT
			var d: Vector3 = _foe_at() - s["at"]
			# standing in two clouds is no worse than in one
			if not bit and d.length() < CLOUD and s["life"] > 0.0:
				bit = true
				war._volley_poison(f)
		if s["life"] < 0.5:
			s["n"].global_position.y -= dt * 2.6
		if s["life"] > 0.0:
			keep.append(s)
		else:
			_clear(s)
	stuck = keep

func _clear(s: Dictionary) -> void:
	s["n"].queue_free()
	for c in s["smoke"]:
		c["n"].queue_free()

func _exit_tree() -> void:
	if slowed and f != null and is_instance_valid(f.foe):
		f.foe.pace(1.0)
	for s in stuck:
		if is_instance_valid(s["n"]):
			_clear(s)
