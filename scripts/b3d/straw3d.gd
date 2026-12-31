class_name Straw3D
extends Ult3D
## Kusunoki's ultimate, "Army of Straw": a whole army of straw soldiers stands up out of the
## sand all round the opponent. They shoot two volleys and close in, he cannot walk out between
## them; then every one of them takes fire at once and the ring blows up under him. He gets
## away by a jump: over them, or at the very moment of the blast.

const TALL := 1.72
const RINGS := [[9, 3.0], [14, 4.5]]    # how many stand how far from him
const WIDER := 1.0           # they start this much farther out
const MARCH := 1.9
const VOLLEYS := [0.35, 1.25]
const LIGHT := 2.05          # seconds after they stand: the fire
const FUSE := 1.25           # and from there to the blast
const BLAST := 5.0
const WALL := 0.55           # half the thickness of the ring he cannot walk through
const SPEED := 21.0
const STRAW := Color(0.95, 0.78, 0.42)
const FIRE := Color(1.0, 0.5, 0.15)
const TIP := Vector3(-0.12, 0.79, 0.56)

var mid := Vector3.ZERO      # the middle of the ring
var men: Array = []          # {"a": angle, "r": metres, "late", "seen", "kick", "up", "way"}
var crowd: MultiMeshInstance3D
var fit := Transform3D()     # the model's own place in its scene
var char_m: ShaderMaterial
var blaze: Blaze3D
var tongues: Array = []
var arrows: Array = []       # {"n", "v", "life", "hit"}
var shot := 0
var inside := true

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Straw3D:
	var s := Straw3D.new()
	s.tint = FIRE
	s.begin(battle, into, who, def, mine, far)
	s.mid = s.at_foe()
	if not far:
		s.mid = s.settle(s.mid, 0.0)
	s._army()
	Sfx.play("straw_rise")
	Sfx.play("war_drums")
	return s

func _army() -> void:
	men.clear()
	var me := at_me() - mid
	var home := atan2(me.x, me.z)
	for r in RINGS.size():
		var n: int = RINGS[r][0]
		if Bits3D.lite and r == 1:
			n = 9
		for i in n:
			var a := home + (i + 0.5) * TAU / n + randf_range(-0.07, 0.07)
			var far := float(RINGS[r][1]) + randf_range(-0.12, 0.12)
			var p := mid + Vector3(sin(a), 0, cos(a)) * far
			if Vector2(p.x, p.z).length() > float(war.ARENA_R) - 1.2 or p.distance_to(at_me()) < 1.1:
				continue
			men.append({"a": a, "r": far, "ring": r, "late": randf() * 0.35, "seen": 1.0, "kick": 0.0, "up": false, "step": randf() * TAU})
	if crowd == null:
		var scene := (load(String(u["model"])) as PackedScene).instantiate()
		var part: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
		var n := part as Node3D
		while n != null and n != scene:
			fit = n.transform * fit
			n = n.get_parent() as Node3D
		crowd = Blaze3D.many(self, part.mesh, part.get_active_material(0), men.size())
		crowd.top_level = true
		crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		scene.free()
		char_m = Blaze3D.mat("char", Blaze3D.CHAR)
		crowd.material_overlay = char_m
	else:
		crowd.multimesh.instance_count = men.size()
	crowd.global_transform = Transform3D()
	crowd.custom_aabb = AABB(mid - Vector3(7, 1, 7), Vector3(14, 5, 14))
	_set_men(0.0)

func _place(m: Dictionary) -> Vector3:
	var r := float(m["r"]) + WIDER * (1.0 - smoothstep(0.0, MARCH, clock if phase == "stand" else (0.0 if phase == "come" else MARCH)))
	return mid + Vector3(sin(m["a"]), 0, cos(m["a"])) * r

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "stand", "burn"]:
		unmark()
		go("leave")
	match phase:
		"come":
			if remote and not marks.is_empty():
				mid = marks.pop_front()
				_army()
			_set_men(dt)
			if clock >= show_t:
				go("stand")
		"stand":
			_set_men(dt)
			_hold()
			if shot < VOLLEYS.size() and clock >= float(VOLLEYS[shot]):
				_volley()
			if clock >= LIGHT:
				go("burn")
				_ignite()
		"burn":
			_set_men(dt)
			_hold()
			var k := clampf(clock / FUSE, 0.0, 1.0)
			blaze.warm(smoothstep(0.0, 0.25, k) * (1.0 + 0.35 * k))
			char_m.set_shader_parameter("k", 0.15 + 0.75 * k)
			_flames()
			mark(mid, BLAST, k)
			war.shake = maxf(war.shake, 0.35 * k * k)
			if k >= 1.0:
				_blow()
		"leave":
			if blaze != null:
				blaze.warm(maxf(0.0, blaze.heat - dt * 2.2))
			if clock > 1.2 and arrows.is_empty():
				queue_free()
			elif crowd.visible:
				# cut short: they fall apart into loose straw
				_set_men(dt)
				if clock > 0.5:
					crowd.visible = false
	_fly(dt)

## Every soldier in his place: he grows out of loose straw, hops inward, leans back as he
## shoots; and he sinks away while he stands between the camera and its fighter.
func _set_men(dt: float) -> void:
	var here: Fighter3D = f if own else f.foe
	var eye := Vector3.INF
	if war.cam != null:
		eye = war.cam.global_position
	var to: Vector3 = here.holder.global_position + Vector3(0, 1.0, 0)
	for i in men.size():
		var m: Dictionary = men[i]
		var p := _place(m)
		var k := 1.0
		if phase == "come":
			k = clampf((clock - float(m["late"])) / maxf(0.1, show_t - 0.4), 0.0, 1.0)
			if k > 0.0 and not m["up"]:
				m["up"] = true
				if i % 2 == 0:
					puff(p, 26, 2.8)
		elif phase == "leave":
			k = 1.0 - clampf(clock / 0.35, 0.0, 1.0)
		var tall := maxf(0.01, 1.0 + 0.16 * sin(k * PI) * (1.0 - k) - pow(1.0 - k, 3.0))
		var want := 1.0
		if eye != Vector3.INF:
			var mine := p + Vector3(0, 1.0, 0)
			var near := Geometry3D.get_closest_point_to_segment(mine, eye, to)
			if near.distance_to(mine) < 1.0 or eye.distance_to(mine) < 3.8:
				want = 0.0
		if p.distance_to(at_me()) < 0.8:
			want = 0.0
		m["seen"] = move_toward(float(m["seen"]), want, dt * 5.0)
		m["kick"] = move_toward(float(m["kick"]), 0.0, dt * 3.0)
		var hop := 0.0
		var lean := 0.0
		if phase == "stand" and clock < MARCH:
			var s := clock * 11.0 + float(m["step"])
			hop = absf(sin(s)) * 0.09
			lean = sin(s) * 0.09
		elif phase == "burn":
			lean = sin(clock * 38.0 + float(m["step"])) * 0.035 * clock      # they shake before they burst
		var yaw := atan2(at_foe().x - p.x, at_foe().z - p.z) if at_foe().distance_to(p) > 0.4 else float(m["a"]) + PI
		var wide := TALL * (1.3 - 0.3 * k)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.16 * float(m["kick"])) * Basis(Vector3.BACK, lean)
		b = b * Basis.from_scale(Vector3(wide, TALL * tall * maxf(0.01, float(m["seen"])), wide))
		crowd.multimesh.set_instance_transform(i, Transform3D(b, p + Vector3(0, hop, 0)) * fit)

## The fire of the ones that sank away before the camera goes with them.
func _flames() -> void:
	var each := 1 if Bits3D.lite else 2
	for i in tongues.size():
		var s: Array = tongues[i]
		var k := maxf(0.01, float(men[i / each]["seen"]))
		blaze.fires.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s[1], s[2], s[1]) * k), s[0]))

## He cannot walk out between them, nor in; in the air he goes over.
func _hold() -> void:
	var foe: Fighter3D = f.foe
	if not foe.alive():
		return
	var d := at_foe() - mid
	var far := d.length()
	var r := float(RINGS[0][1]) + WIDER * (1.0 - smoothstep(0.0, MARCH, clock if phase == "stand" else MARCH))
	if foe.airborne() or foe.downed():
		inside = far < r
		return
	if absf(far - r) < WALL + 0.6:
		var stop := r - WALL if inside else r + WALL
		if (inside and far > stop) or (not inside and far < stop):
			foe.holder.global_position += d.normalized() * (stop - far)

## All of the inner ring lets go at once.
func _volley() -> void:
	shot += 1
	Sfx.play("straw_volley")
	var first := true
	for m in men:
		if int(m["ring"]) > 0:
			continue
		m["kick"] = 1.0
		_loose(m, first)
		first = false

func _loose(m: Dictionary, bites: bool) -> void:
	var p := _place(m)
	var to: Vector3 = f.foe.chest() + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2))
	var yaw := atan2(to.x - p.x, to.z - p.z)
	var from: Vector3 = p + Basis(Vector3.UP, yaw) * (TIP * TALL)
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
	arrows.append({"n": a, "v": v, "life": 0.7, "hit": bites})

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
		if foe.alive() and a["v"] != Vector3.ZERO and Vector2(to.x, to.z).length() < 0.5 and absf(to.y) < 1.0:
			if foe.airborne():
				keep.append(a)
				continue
			n.queue_free()
			if a["hit"]:     # the volley strikes as one blow, a shield stops it
				var had := foe.hp
				var rage := f.rage
				foe.take(float(Fighter3D.DMG["strike"]) * float(u["shot"]), f)
				f.rage = rage
				Sfx.play("hit_arrow" if foe.hp < had else "block")
			continue
		if n.global_position.y < 0.03 and a["v"] != Vector3.ZERO:
			a["v"] = Vector3.ZERO
			a["life"] = 0.8
		keep.append(a)
	arrows = keep

## One breath, and the whole army burns.
func _ignite() -> void:
	Sfx.play("straw_fire")
	Sfx.play("fire_catch")
	Bits3D.flash(world, mid + Vector3(0, 1.5, 0), FIRE, 5.0, 0.35)
	var spots: Array = []
	for m in men:
		var p := _place(m) - mid
		# at his feet, and over his head: he is still seen burning between them
		spots.append([p, 1.0, 1.3 + randf() * 0.5])
		if not Bits3D.lite:
			spots.append([p + Vector3(0, 1.25, 0), 0.85, 1.7 + randf() * 0.7])
	tongues = spots
	blaze = Blaze3D.lit(self, mid, spots, Vector3(4.6, 1.6, 4.6), 14, 60, false)

func _blow() -> void:
	unmark()
	go("leave")
	crowd.visible = false
	Sfx.play("straw_blast")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.9)
	Bits3D.shell(world, mid + Vector3(0, 0.6, 0), FIRE, BLAST + 0.4, 0.45)
	Bits3D.shell(world, mid + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.4), 3.0, 0.3)
	Bits3D.ring(world, mid + Vector3(0, 0.1, 0), FIRE, BLAST + 3.0, 0.6)
	Bits3D.sparks(world, mid + Vector3(0, 1, 0), Vector3.UP, FIRE, 40, 10.0)
	Bits3D.flash(world, mid + Vector3(0, 1.6, 0), FIRE, 9.0, 0.5)
	Bits3D.dirt(world, mid, 30, 2.4)
	# each soldier bursts where he stood
	for i in men.size():
		var m: Dictionary = men[i]
		if float(m["seen"]) < 0.5:
			continue
		var p := _place(m)
		if i % 4 == 0 and (war.cam == null or war.cam.global_position.distance_to(p) > 5.0):
			Blaze3D.fireball(world, p + Vector3(0, 0.9, 0), 0.5)
		if i % 2 == 0:
			puff(p, 34, 7.0)
	Blaze3D.fireball(world, mid + Vector3(0, 0.8, 0), 0.8)
	war._volley_hits(f, mid, BLAST, float(u["mult"]), float(u["down"]))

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
