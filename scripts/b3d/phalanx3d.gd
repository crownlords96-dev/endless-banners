class_name Phalanx3D
extends Muster3D
## Pelias' ultimate (Yahya, Jan 2: his soldiers must move, legs and all). Soldiers step out of
## golden light and march in step while their shields and spears fly to their hands. They halt,
## lower the spears, run at the opponent as one wall, thrust once, raise their spears and go.

const HALT := 0.5
const RUN := 0.55
const HOLD := 0.5
const PLACES := [Vector2(0, 0), Vector2(-1.08, -0.1), Vector2(1.08, -0.1), Vector2(-0.56, -1.25), Vector2(0.56, -1.25)]

var men: Array = []
var back := 0.0               # how far behind their place they still are
var gone := 0.0
var beat := 0                 # steps heard
var let_go := false

static func form(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Phalanx3D:
	var s := Phalanx3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + HALT + RUN + 0.5)
	who.play("guard", 1.0, 0.18)
	Sfx.play("phalanx_march")
	return s

func _make() -> void:
	super()
	while parts.size() > 2 * (3 if Bits3D.lite else 5):
		(parts.pop_back()[0] as Node).queue_free()

## One in a frame, so that the picture never stops for them.
func _call_up() -> void:
	var i := men.size()
	if i * 2 >= parts.size() or clock < 0.05 * i:
		return
	var m := Soldier3D.make(self)
	if m == null:
		return
	m.shield = parts[i * 2][0]
	m.spear = parts[i * 2 + 1][0]
	m.act("walk", 1.0, 0.0, fposmod(clock / 1.1 + 0.02 * i, 1.0))
	men.append(m)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "aim"]:
		unmark()
		_part()
		go("leave")
		clock = 0.9
	match phase:
		"come":
			_march(dt)
		"aim":
			var k := clampf(clock / HALT, 0.0, 1.0)
			mark(pt, CATCH, 1.0)
			for i in men.size():
				men[i].level = smoothstep(0.1 + 0.05 * i, 0.55 + 0.05 * i, k)
			back = move_toward(back, 0.25 * smoothstep(0.5, 1.0, k), dt * 2.0)
			_heat(0.35 * k * k)
			if k >= 1.0:
				go("go")
				f.cur = ""
				f.play("heavy", 1.7, 0.05)
				Sfx.play("phalanx_run")
				for m: Soldier3D in men:
					m.act("run", clampf(here.distance_to(_end()) / RUN / 4.6, 0.9, 1.7), 0.1)
		"go":
			var k := clampf(clock / RUN, 0.0, 1.0)
			gone = pow(k, 1.45)
			for m: Soldier3D in men:
				m.thrust = smoothstep(0.72, 1.0, k) - 0.35 * sin(smoothstep(0.35, 0.75, k) * PI)
			_heat(0.35 * (1.0 - k) + 0.25 * k)
			if k >= 1.0:
				unmark()
				_crash()
				go("stop")
				for m: Soldier3D in men:
					m.act("guard", 0.8, 0.16)
		"stop":
			var k := clampf(clock / HOLD, 0.0, 1.0)
			gone = 1.0
			for m: Soldier3D in men:
				m.thrust = 1.0 - 0.7 * smoothstep(0.3, 1.0, k)
			_heat(0.25 * (1.0 - k))
			if k >= 1.0:
				go("leave")
				Sfx.play("phalanx_raise")
				for i in men.size():
					men[i].act("idle", 1.0, 0.25, 0.07 * i)
		"leave":
			var k := clock
			for i in men.size():
				men[i].cheer = smoothstep(0.03 * i, 0.26 + 0.03 * i, k)
				men[i].there(1.0 - smoothstep(1.0, 1.25, k), smoothstep(0.7, 1.0, k), true)
			if k >= 0.95 and not let_go:
				_part()
			if k > 2.0:
				queue_free()
	_stand()
	_glow(dt)
	dark = move_toward(dark, 1.0 if phase != "leave" else 0.0, dt * (1.8 if phase != "leave" else 1.0))
	day(DUSK, dark)

## Each on his place in the line, all looking the same way.
func _stand() -> void:
	var at := here.lerp(_end(), gone) - line * back
	var side := line.cross(Vector3.UP)
	for i in men.size():
		var p: Vector2 = PLACES[i]
		men[i].holder.global_transform = Transform3D(Basis.looking_at(-line, Vector3.UP) * Basis.from_scale(men[i].form), at + side * p.x * size + line * p.y * size)

func _march(dt: float) -> void:
	_call_up()
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.6:
			var to := settle(pt, clock - show_t * 0.6)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	var way := pt - at_me()
	way = way.normalized() if way.length() > 0.3 else f.forward()
	var left := Vector3.UP.cross(way).normalized()
	var base := at_me() + left * (2.9 if own else 2.7)
	line = (pt - base).normalized()
	here = pt - line * maxf(pt.distance_to(base) - (1.0 if own else 0.0), reach * size + 1.5)
	back = (1.7 if own else 2.1) * (1.0 - k)      # not under the thumb and the camera
	for i in men.size():
		var q := (clock - 0.05 * i) / 0.2
		men[i].there(smoothstep(0.0, 1.0, q), 1.0 - smoothstep(1.0, 2.8, q))
		for j in 2:
			var p: Array = parts[i * 2 + j]
			_to_hand(p, men[i].shield_at if j == 0 else men[i].spear_at, clampf((clock / show_t - 0.1 - 0.05 * i - 0.08 * j) / 0.5, 0.0, 1.0))
	if k >= 1.0 and fixed:
		for i in men.size():
			men[i].in_hand = 1.0
			men[i].there(1.0, 0.0)
			men[i].act("guard", 0.8, 0.14)
			parts[i * 2][0].visible = true
			parts[i * 2 + 1][0].visible = true
		go("aim")
		Sfx.play("phalanx_lower")
		Bits3D.flash(world, here + Vector3(0, 1.5, 0), GOLD, 3.0, 0.3)
		for i in men.size():
			Bits3D.dirt(world, men[i].holder.global_position, 5, 0.8)

## Round and round him, smaller and smaller, into his hand.
func _to_hand(p: Array, rest: Transform3D, q: float) -> void:
	var node: Node3D = p[0]
	node.visible = q > 0.0
	if q <= 0.0:
		return
	var e := 1.0 - pow(1.0 - q, 2.6)
	var a := float(p[2]) + (1.0 - e) * 5.2
	var far := (1.0 - e) * 2.6
	var at := rest.origin + Vector3(cos(a) * far, (1.0 - e) * (1.2 + sin(a * 1.3) * 0.8), sin(a) * far)
	var turn := Basis(Vector3(0.5, 0.8, 0.33).normalized(), (1.0 - e) * 7.0)
	node.global_transform = Transform3D(rest.basis * turn * Basis.from_scale(Vector3.ONE * lerpf(0.4, 1.0, e)), at)
	(p[4] as ShaderMaterial).set_shader_parameter("hot", 1.0 - smoothstep(0.6, 1.0, q))

## The soldiers go, their shields and spears fall where they stood.
func _part() -> void:
	let_go = true
	Sfx.play("muster_apart")
	for m: Soldier3D in men:
		m.in_hand = 0.0
	for p: Array in parts:
		var mi: MeshInstance3D = p[0]
		if not mi.visible:
			continue
		(p[4] as ShaderMaterial).set_shader_parameter("hot", 0.0)
		_fling(mi.mesh, p[4], mi.global_position, (line * (randf_range(0.2, 1.0) if own else randf_range(-1.0, -0.2)) + Vector3(randf_range(-0.9, 0.9), randf_range(0.8, 2.0), randf_range(-0.9, 0.9))), mi.global_basis.get_scale().x)
		mi.visible = false
	for m: Soldier3D in men:
		Bits3D.sparks(world, m.holder.global_position + Vector3(0, 1.1, 0), Vector3.UP, GOLD, 8, 2.5)
