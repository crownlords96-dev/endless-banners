class_name Straw3D
extends Ult3D
## Kusunoki's ultimate, "Army of Straw": four straw archers in his armour stand up round him,
## nock, lean back and draw together while the ring closes on the opponent. One release of all
## the bows: the arrows climb out of sight and come down as one rain, and his flower opens on
## the water under the man they fell on (Kiku3D.great). Then they are loose straw again.

const N := 4
const TALL := 1.72
const DRAW := 1.0            # they draw together
const CLIMB := 0.42          # the arrows are out of sight
const FALL := 0.2            # and back
const STAND := 1.3
const CATCH := 2.2
const HIGH := 15.0
const STRAW := Color(0.95, 0.78, 0.42)
const SPOTS := [Vector3(-2.0, 0, 1.5), Vector3(2.0, 0, 1.5), Vector3(-3.3, 0, -0.4), Vector3(3.3, 0, -0.4)]
const TIP := Vector3(-0.12, 0.79, 0.56)
const ARROW := "res://assets/3d/chars/kusunoki_arrow.glb"

var men: Array = []          # {"n", "body", "kick", "up", "nock"}
var rain: Array = []         # {"n", "at", "wait"}
var pt := Vector3.ZERO
var fixed := false
var hit := false
var hot: StandardMaterial3D

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Straw3D:
	var s := Straw3D.new()
	s.tint = Color(0.45, 0.95, 0.75)
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.hot = StandardMaterial3D.new()
	s.hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.hot.albedo_color = Color(0.6, 1.0, 0.82, 0.0)
	var scene := load(String(def["model"])) as PackedScene
	var b := Basis(Vector3.UP, who.holder.rotation.y)
	for i in N:
		var p: Vector3 = s.at_me() + b * SPOTS[i]
		var flat := Vector2(p.x, p.z).limit_length(battle.WALK_R)
		var n := Node3D.new()
		s.add_child(n)
		n.global_position = Vector3(flat.x, 0, flat.y)
		n.rotation.y = who.holder.rotation.y
		var body: Node3D = scene.instantiate()
		n.add_child(body)
		body.scale = Vector3(TALL * 1.3, 0.01, TALL * 1.3)
		var nock := s._arrow()
		body.add_child(nock)
		nock.position = TIP - Vector3(0, 0, 0.25)
		nock.rotation.y = PI          # his front is +z, the arrow's head -z
		nock.scale = Vector3.ONE * 0.01
		s.men.append({"n": n, "body": body, "kick": 0.0, "up": false, "nock": nock})
	Sfx.play("wind")
	return s

func _arrow(glow := true) -> Node3D:
	var a := Node3D.new()
	if ResourceLoader.exists(ARROW):
		var g: Node3D = (load(ARROW) as PackedScene).instantiate()
		a.add_child(g)
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if glow:
				mi.material_overlay = hot
	return a

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "draw"]:
		_fall_apart()
	match phase:
		"come":
			# one after another they are blown together out of loose straw
			for i in N:
				var k := clampf((clock - i * 0.1) / maxf(0.1, show_t - 0.35), 0.0, 1.0)
				var m: Dictionary = men[i]
				if k > 0.0 and not m["up"]:
					m["up"] = true
					stalks(world, (m["n"] as Node3D).global_position, 34, 2.6)
				var e := 1.0 + 0.16 * sin(k * PI) * (1.0 - k) - pow(1.0 - k, 3.0)
				(m["body"] as Node3D).scale = Vector3(TALL * (1.3 - 0.3 * k), maxf(0.01, TALL * e), TALL * (1.3 - 0.3 * k))
			_aim(dt, 0.0)
			if clock >= show_t:
				go("draw")
				Sfx.play("storm_wind")
		"draw":
			var k := clampf(clock / DRAW, 0.0, 1.0)
			if not fixed:
				pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 4.0, k)))
				if k >= 0.7:
					var to := settle(pt, clock - DRAW * 0.7)
					if to != Vector3.INF:
						pt = to
						fixed = true
			mark(pt, CATCH, k * 0.75)
			_aim(dt, k)
			if k >= 1.0 and fixed:
				_loose()
		"fly":
			mark(pt, CATCH, 0.75 + 0.25 * clock / (CLIMB + FALL))
			for m in men:
				m["kick"] = move_toward(float(m["kick"]), 0.0, dt * 2.2)
			_aim(dt, maxf(0.0, 1.0 - clock * 1.6))
			if clock >= CLIMB and rain.is_empty():
				_rain()
			if clock >= CLIMB + FALL and not hit:
				_land()
		"stand":
			if clock >= STAND - 0.35 and clock - dt < STAND - 0.35:
				_fall_apart()
		"leave":
			if clock > 1.3:
				queue_free()
	_drop(dt)

## They turn to him; `k` = how far they lean back and draw.
func _aim(dt: float, k: float) -> void:
	var e := smoothstep(0.0, 1.0, k)
	hot.albedo_color.a = 0.75 * e
	for m in men:
		var n: Node3D = m["n"]
		var to := pt - n.global_position
		if to.length() > 0.3:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 6.0))
		var body: Node3D = m["body"]
		body.rotation.x = -0.52 * e - 0.2 * float(m["kick"]) + 0.012 * e * sin(clock * 40.0)
		body.position.z = -0.14 * float(m["kick"])
		(m["nock"] as Node3D).scale = Vector3.ONE * maxf(0.01, 0.95 * smoothstep(0.0, 0.35, k))

## All the bows at once.
func _loose() -> void:
	go("fly")
	Sfx.play("storm_shot")
	Sfx.play("bow")
	war.shake = maxf(war.shake, 0.35)
	for m in men:
		m["kick"] = 1.0
		var nock: Node3D = m["nock"]
		nock.visible = false
		var from := nock.global_position
		Bits3D.flash(world, from, tint, 2.0, 0.2)
		stalks(world, (m["n"] as Node3D).global_position, 10, 2.0)
		for i in (3 if Bits3D.lite else 6):
			var a := _arrow()
			world.add_child(a)
			a.scale = Vector3.ONE * 1.1
			var up := (pt - from) * Vector3(0.35, 0, 0.35) + Vector3(randf_range(-1.6, 1.6), HIGH, randf_range(-1.6, 1.6))
			a.global_position = from
			a.look_at(from + up, Vector3.RIGHT)
			Kiku3D.tail(a, true)
			var tw := a.create_tween()
			tw.tween_interval(0.018 * i)
			tw.tween_property(a, "global_position", from + up, CLIMB)
			tw.tween_callback(a.queue_free)

## They come down together, a little aslant.
func _rain() -> void:
	Sfx.play("storm_fall")
	var n := 14 if Bits3D.lite else 28
	var way := (pt - at_me()).normalized()
	for i in n:
		var r := CATCH * sqrt((i + 0.5) / n) * 0.95
		var o := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * r
		var a := _arrow()
		world.add_child(a)
		a.scale = Vector3.ONE * randf_range(1.5, 1.9)
		var end := pt + o + Vector3(0, 0.45, 0)
		var start := end - way * 3.0 + Vector3(0, HIGH * 0.8, 0)
		a.global_position = start
		a.look_at(end + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), Vector3.RIGHT)
		Kiku3D.tail(a, false, 0.55)
		var late := randf_range(0.0, 0.1)
		var tw := a.create_tween()
		tw.tween_interval(late)
		tw.tween_property(a, "global_position", end, FALL + 0.02)
		rain.append({"n": a, "life": STAND + randf_range(0.1, 0.5)})

func _land() -> void:
	hit = true
	unmark()
	Sfx.play("storm_land")
	Sfx.play("water_splash")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.1)
	Bits3D.flash(world, pt + Vector3(0, 1.0, 0), Color(0.75, 1.0, 0.85), 6.0, 0.35)
	Kiku3D.great(world, pt, CATCH, not own)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.5, 8, 1.6)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))
	go("stand")

## The arrows in the sand sink away.
func _drop(dt: float) -> void:
	if not hit:
		return
	for a in rain:
		a["life"] -= dt
		if not is_instance_valid(a["n"]) or float(a["life"]) >= 0.4:
			continue
		(a["n"] as Node3D).global_position.y -= dt * 2.4
		if float(a["life"]) <= 0.0:
			a["n"].queue_free()

func _fall_apart() -> void:
	unmark()
	for m in men:
		stalks(world, (m["n"] as Node3D).global_position, 40, 3.0)
		var tw := (m["body"] as Node3D).create_tween()
		tw.tween_property(m["body"], "scale", Vector3(TALL * 1.4, 0.01, TALL * 1.4), 0.3).set_ease(Tween.EASE_IN)
		tw.tween_callback((m["n"] as Node3D).hide)
	Sfx.play("wind")
	go("leave")

## Loose straw thrown up: thin solid stalks that turn as they fall.
static func stalks(into: Node3D, at: Vector3, n: int, power: float) -> void:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.022, 0.3, 0.022)
	var m := StandardMaterial3D.new()
	m.albedo_color = STRAW
	m.vertex_color_use_as_albedo = true
	bm.material = m
	p.mesh = bm
	p.amount = n
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.92
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.4, 0.7, 0.4)
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = power * 0.4
	p.initial_velocity_max = power
	p.gravity = Vector3(0, -7.0, 0)
	p.particle_flag_rotate_y = false
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.color = Color(1, 1, 1)
	into.add_child(p)
	p.global_position = at + Vector3(0, 0.8, 0)
	p.emitting = true
	into.get_tree().create_timer(2.0).timeout.connect(p.queue_free)

func _exit_tree() -> void:
	for a in rain:
		if is_instance_valid(a["n"]):
			a["n"].queue_free()
