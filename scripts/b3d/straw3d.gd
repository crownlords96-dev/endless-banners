class_name Straw3D
extends Ult3D
## Kusunoki's ultimate, "Army of Straw": four straw archers in his armour stand up round him
## and shoot in turn. Whoever comes close to strike one finds the powder inside it: it blows
## up under him. After HOLD seconds the ones still standing fall apart.

const N := 4
const HOLD := 8.0
const TALL := 1.72
const EVERY := 0.5           # one arrow of the four
const SPEED := 21.0
const NEAR := 1.35           # so close he sets it off
const BLAST := 2.1
const STRAW := Color(0.95, 0.78, 0.42)
const SPOTS := [Vector3(-2.0, 0, 1.5), Vector3(2.0, 0, 1.5), Vector3(-3.3, 0, -0.4), Vector3(3.3, 0, -0.4)]
const TIP := Vector3(-0.12, 0.79, 0.56)

var men: Array = []          # {"n", "body", "kick", "live"}
var arrows: Array = []       # {"n", "v", "life"}
var turn := 0
var next := 0.6

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Straw3D:
	var s := Straw3D.new()
	s.tint = STRAW
	s.begin(battle, into, who, def, mine, far)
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
		s.men.append({"n": n, "body": body, "kick": 0.0, "live": true, "up": false})
	Sfx.play("wind")
	return s

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "stand"]:
		go("leave")
	match phase:
		"come":
			# one after another they are blown together out of loose straw
			for i in N:
				var k := clampf((clock - i * 0.1) / maxf(0.1, show_t - 0.35), 0.0, 1.0)
				var m: Dictionary = men[i]
				if k > 0.0 and not m["up"]:
					m["up"] = true
					puff((m["n"] as Node3D).global_position, 34, 2.6)
				var e := 1.0 + 0.16 * sin(k * PI) * (1.0 - k) - pow(1.0 - k, 3.0)
				(m["body"] as Node3D).scale = Vector3(TALL * (1.3 - 0.3 * k), maxf(0.01, TALL * e), TALL * (1.3 - 0.3 * k))
			if clock >= show_t:
				go("stand")
		"stand":
			_men(dt)
			next -= dt
			if next <= 0.0:
				next = EVERY
				_loose()
			if clock >= HOLD or not men.any(func(m): return m["live"]):
				go("leave")
		"leave":
			if clock < 0.05:
				for m in men:
					if m["live"]:
						m["live"] = false
						puff((m["n"] as Node3D).global_position, 40, 3.0)
						var tw := (m["body"] as Node3D).create_tween()
						tw.tween_property(m["body"], "scale", Vector3(TALL * 1.4, 0.01, TALL * 1.4), 0.3).set_ease(Tween.EASE_IN)
						tw.tween_property(m["n"], "visible", false, 0.0)
				Sfx.play("wind")
			if clock > 1.2 and arrows.is_empty():
				queue_free()
	_fly(dt)

func _men(dt: float) -> void:
	for m in men:
		if not m["live"]:
			continue
		var n: Node3D = m["n"]
		var to := at_foe() - n.global_position
		if to.length() > 0.3:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 6.0))
		m["kick"] = move_toward(float(m["kick"]), 0.0, dt * 3.0)
		(m["body"] as Node3D).rotation.x = -0.16 * float(m["kick"])
		(m["body"] as Node3D).position.z = -0.12 * float(m["kick"])
		if to.length() < NEAR and f.foe.alive() and not f.foe.downed() and f.foe.state != "cast" and not f.foe.airborne():
			_blow(m)

func _blow(m: Dictionary) -> void:
	m["live"] = false
	var n: Node3D = m["n"]
	var at := n.global_position
	n.visible = false
	puff(at, 60, 5.0)
	Bits3D.blaze(world, at, Color(1.0, 0.5, 0.15), 1.4)
	Sfx.play("ult_boom")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.5)
	war._volley_hits(f, at, BLAST, float(u["mult"]), float(u["down"]))

func _loose() -> void:
	for i in N:
		turn = (turn + 1) % N
		if men[turn]["live"]:
			break
	var m: Dictionary = men[turn]
	if not m["live"]:
		return
	m["kick"] = 1.0
	var from: Vector3 = (m["n"] as Node3D).global_transform * (TIP * TALL)
	var to: Vector3 = f.foe.chest()
	var a := Node3D.new()
	world.add_child(a)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.016
	cm.bottom_radius = 0.016
	cm.height = 0.85
	cm.radial_segments = 5
	shaft.mesh = cm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.28, 0.16)
	shaft.material_override = wood
	shaft.rotation.x = PI * 0.5
	a.add_child(shaft)
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.09, 0.16, 0.03)
	tip.mesh = pm
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.5, 0.52, 0.55)
	iron.metallic = 0.6
	tip.material_override = iron
	tip.rotation.x = PI * 0.5
	tip.position.z = 0.48
	a.add_child(tip)
	Bits3D.arrow_trail(a, false)
	a.global_position = from
	var v := (to - from).normalized() * SPEED
	a.look_at(from - v, Vector3.UP)     # its tip is at +z
	arrows.append({"n": a, "v": v, "life": 1.1})
	Sfx.play("bow")

func _fly(dt: float) -> void:
	var keep: Array = []
	for a in arrows:
		var n: Node3D = a["n"]
		a["life"] -= dt
		if a["life"] <= 0.0:
			n.queue_free()
			continue
		n.global_position += (a["v"] as Vector3) * dt
		var foe: Fighter3D = f.foe
		var to: Vector3 = foe.chest() - n.global_position
		if foe.alive() and Vector2(to.x, to.z).length() < 0.5 and absf(to.y) < 1.0:
			n.queue_free()
			if foe.airborne():
				continue
			var had := foe.hp
			var rage := f.rage
			foe.take(float(Fighter3D.DMG["strike"]) * float(u["shot"]), f)
			f.rage = rage      # sixteen arrows would pay for the next ultimate
			Sfx.play("hit_arrow" if foe.hp < had else "block")
			continue
		if n.global_position.y < 0.03 or Vector2(n.global_position.x, n.global_position.z).length() > war.ARENA_R - 0.4:
			a["v"] = Vector3.ZERO
			a["life"] = minf(float(a["life"]), 0.8)
		keep.append(a)
	arrows = keep

## Loose straw thrown up: thin solid stalks that turn as they fall.
func puff(at: Vector3, n: int, power: float) -> void:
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
	world.add_child(p)
	p.global_position = at + Vector3(0, 0.8, 0)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)

func _exit_tree() -> void:
	for a in arrows:
		if is_instance_valid(a["n"]):
			a["n"].queue_free()
