class_name Trojan3D
extends CanvasLayer
## The Trojan Horse mode, trial against the computer (Yahya, Jan 1 2027). His rules:
## whoever drives the horse to HIS OWN castle wins; 15 minutes, then the nearer castle wins; the
## driver only drives and falls only to spears and shooters; with no driver the horse stands;
## the fallen come back inside their castle while the body lies on the field; the enemy never
## gets in; the gate opens for its owners only; circles give the skill back at set times.
## Dev: res://tools/tools_3d.tscn -- --trojan [hero=id] [size=5] [rank=King] [auto] [fast=4]

signal closed

const MATCH := 900.0
const RESPAWN := 10.0
const RESPAWN_LATE := 15.0
const RESPAWN_LAST := 20.0   # the last two minutes
const RUNE_FIRST := 60.0
const RUNE_EVERY := 90.0
const RUNE_WARN := 10.0
const RUNE_HOLD := 3.0
const MOUNT := 2.0
const SPEAR_DMG := 60.0
const RACK_BACK := 45.0
const WALK := 3.4
const RUN := 6.4
const SHOT := 34.0
const DROP := 3.0
const NEAR := 2.8            # a computer swordsman strikes from here
const LEVEL := 1.4           # a blade reaches one who stands this much higher or lower
const LEVEL_STAIRS := 2.4    # ...and more when both are on the same stairs
const SHADE := 26.0          # metres: beyond it a fighter throws no shadow
const SHADE_HELD := 13.0     # ...and what he holds
const ESCORT := 0.08         # each team-mate beside the cart makes it this much faster
const ESCORT_MOST := 0.4
const ESCORT_R := 6.0
const HORN_AT := 34.0        # metres from home where the castle's horn sounds
const FAR := 45.0
const FAR_TOP := 56.0
const RANKS := ["King", "Queen", "Advisor", "Envoy", "General", "Rank 2", "Rank 1"]
const RANK_SAYS := {"King": "+10% attack", "Queen": "+10% health", "Advisor": "+10% defence", "Envoy": "orders by signals", "General": "+2% skill damage", "Rank 2": "member", "Rank 1": "member"}
const SPEARMEN := ["philip_ii", "keeper_well", "sejong"]
const BLUES := ["saladin", "attila", "philip_ii", "gorgo", "chakram", "baybars", "yi_seong_gye", "sejong", "robert_bruce", "bc_sparta", "harald"]
const REDS := ["harald", "yi_seong_gye", "sejong", "musashi", "bc_sparta", "robert_bruce", "attila", "philip_ii", "zir_salim", "chakram", "bali_bey"]
const NAMES := ["You", "Omar", "Layla", "Zaid", "Noor", "Hadi", "Salma", "Faris", "Rami", "Dana", "Tariq"]
const FOES := ["Bjorn", "Min-jun", "Hana", "Kenji", "Leon", "Iain", "Etzel", "Nikos", "Aster", "Ravi", "Emre"]

var hero_id := "saladin"
var size := 5
var rank := "King"
var fate := 0
var auto := false            # dev: the computer plays the hero too

var box: SubViewportContainer
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var hud: TrojanHud
var map := {}
var horse: TrojanHorse
var units: Array[Dictionary] = []
var me: Dictionary
var rider := {}              # whoever sits on the horse
var clock := MATCH
var live := false
var over := ""               # "VICTORY" / "DEFEAT"
var over_why := ""
var over_t := 0.0
var shots: Array[Dictionary] = []
var gates := [0.0, 0.0]
var rune_next := RUNE_FIRST
var feed: Array = []         # [text, team, seconds]
var big := ["", 0.0]         # the large line in the middle
var kills := [0, 0]
var yaw := 0.0
var pitch := -0.12
var stick := Vector2.ZERO
var held := {}
var shake := 0.0
var cam_to := Vector3.ZERO
var tint := false
var ruin: TrojanRuin         # what the great blows break, and the marks of the battle
var traits: TrojanTraits     # the gift of each kind of fighter
var cart: TrojanCart         # the ring round the cart, its marks and sounds
var hold: TrojanHold         # the half-way lines
var life: TrojanLife
var water: TrojanWater
var signs: TrojanSign       # what the team tells one another
var dusk: TrojanDusk         # the last two minutes
var fader: OcclusionFader    # what stands between the camera and him is seen through
var sound: TrojanSound       # each sound from its own place
var bump: TrojanBump         # bodies that run into each other
var voice: TrojanVoice       # the team's microphone
var kinds: TrojanKinds       # several kinds of every movement
var moves: TrojanMoves       # saving a fallen mate, the dodge, hands on the cart, a shield that breaks
var cover: TrojanCover       # the big bushes: who stands in one is not seen
var hurt: TrojanHurt         # wounds, bloodied blades, cracked shields, bars that feel a blow
var props: TrojanProps       # barrels, crates and jars
var ult: TrojanUlt           # the commanders' ultimates
var guards := 0              # team-mates walking with the driver
var horn := [true, true]
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	layer = 5
	if fate != 0:                # dev: the same match twice
		seed(fate)
		rng.seed = fate
	else:
		rng.randomize()
	box = SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.use_occlusion_culling = true      # a viewport of its own does not take the project's setting
	vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	cam = Camera3D.new()
	cam.fov = 62
	cam.far = 420
	world.add_child(cam)
	cam.make_current()
	map = TrojanMap.build(world)
	horse = TrojanHorse.new()
	world.add_child(horse)
	horse.rotation.y = PI          # it looks to the sea until someone drives it
	cart = TrojanCart.new()
	cart.setup(horse, world)
	hold = TrojanHold.new()
	hold.setup(world)
	water = TrojanWater.new()
	water.setup(world)
	life = TrojanLife.new()
	life.setup(world, cam)
	dusk = TrojanDusk.new()
	dusk.setup(world)
	signs = TrojanSign.new()
	signs.setup(self)
	fader = OcclusionFader.new()
	add_child(fader)
	fader.setup(cam, _in_sight)
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("tower_") or String(m.name).begins_with("gateway_") or String(m.name).begins_with("front_"):
			fader.watch(m)
	props = TrojanProps.new()
	props.setup(self)
	traits = TrojanTraits.new(self)
	ruin = TrojanRuin.new()
	ruin.setup(self)
	bump = TrojanBump.new(self)
	sound = TrojanSound.new()
	sound.setup(self)
	voice = TrojanVoice.new()
	add_child(voice)
	ult = TrojanUlt.new()
	ult.setup(self)
	hud = TrojanHud.new()
	hud.host = self
	add_child(hud)
	_muster()
	hurt = TrojanHurt.new(self)
	moves = TrojanMoves.new(self)
	kinds = TrojanKinds.new(self)
	cover = TrojanCover.new()
	cover.setup(self)
	start()

func _muster() -> void:
	var mine := BLUES.duplicate()
	mine.erase(hero_id)
	mine.push_front(hero_id)
	var ranks := RANKS.duplicate()
	ranks.erase(rank)
	ranks.push_front(rank)
	for t in 2:
		for i in size:
			var id: String = (mine if t == 0 else REDS)[i]
			var at := _bay(t, i)
			var f := Fighter3D.new(id, world, Vector3(at.x, 0, at.y), -PI * 0.5 * TrojanMap.side_x(t))
			var u := {"f": f, "team": t, "i": i, "bot": not (t == 0 and i == 0) or auto, "name": (NAMES if t == 0 else FOES)[i],
				"rank": ranks[i] if t == 0 and i < ranks.size() else (RANKS[i] if i < RANKS.size() else "Rank 1"),
				"y": 0.0, "vy": 0.0, "dead_t": 0.0, "mount": 0.0, "rune": 0.0, "spear": null, "throwing": false, "hit_t": 9.0, "cd": 0.0,
				"think": rng.randf(), "goal": at, "foe": {}, "strafe": 1.0, "spearman": id in SPEARMEN, "stuck": 0.0, "last": at, "road": "", "flash": 0.0, "k": 0, "by": {}, "drive": 0.0, "beside": 0.0, "shot": 0.0}
			f.label = u["name"]
			f.rage_k = TrojanUlt.FILL
			_rank_gift(u)
			f.on_shoot = _shoot.bind(u)
			f.on_swing = _swing.bind(u)
			f.on_blow = _blow
			_ring(u, units.is_empty())
			units.append(u)
	me = units[0]
	yaw = PI * 0.5

## Ranks help only their owner, and only in this mode (Yahya, Jan 1 2027).
func _rank_gift(u: Dictionary) -> void:
	var f: Fighter3D = u["f"]
	match u["rank"]:
		"King":
			f.power *= 1.1
		"Queen":
			f.max_hp *= 1.1
		"Advisor":
			var p: Dictionary = f.pas.duplicate()
			p["dr"] = float(p.get("dr", 0.0)) + 10.0
			f.pas = p
	u["power"] = f.power

func _bay(team: int, i: int) -> Vector2:
	return Vector2(TrojanMap.side_x(team) * (94.0 + (i % 3) * 2.6), ((i / 3) - 1.5) * 3.2 + (i % 3) * 0.9)

## The marks under the fighters, from Yahya's Gemini sheet (Jan 2 2027): the shape says what kind of
## fighter stands there, the colour whose he is: gold you, blue your side, red the enemy. Its point shows
## the way he faces.
const ARMOURED := ["robert_bruce", "bali_bey"]
static var _marks := {}

func kind_of(u: Dictionary) -> int:
	var f: Fighter3D = u["f"]
	if shooter(u) or f.id == "chakram":
		return 2
	if u["spearman"]:
		return 1
	if f.blunt():
		return 4
	if f.id in ARMOURED:
		return 3
	return 4 if f.axe() else 0

func _ring(u: Dictionary, mine: bool) -> void:
	var row := 2 if int(u["team"]) == 1 else 0 if mine else 1
	var k := kind_of(u) * 3 + row
	if not _marks.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = load(TrojanMap.DIR + "marks.png")
		m.albedo_color = [Color(1.55, 1.38, 0.95), Color(1.15, 1.2, 1.3), Color(1.35, 1.1, 1.1)][row]
		m.uv1_scale = Vector3(1.0 / 5.0, 1.0 / 3.0, 1)
		m.uv1_offset = Vector3((k / 3) / 5.0, row / 3.0, 0)
		_marks[k] = m
	var face := PlaneMesh.new()
	face.size = Vector2(2.4, 2.4)
	var mi := MeshInstance3D.new()
	mi.mesh = face
	mi.position.y = 0.05
	mi.rotation.y = PI          # the point of the picture looks where he looks
	mi.material_override = _marks[k]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "team_ring"
	(u["f"] as Fighter3D).holder.add_child(mi)

func start() -> void:
	live = true
	say("BRING THE HORSE HOME", 3.0)
	tell(TrojanTraits.TELL[kind_of(me)], int(me["team"]))
	Sfx.play("horn")

func say(t: String, sec := 2.2) -> void:
	big = [t, sec]

func tell(t: String, team: int) -> void:
	feed.push_front([t, team, 6.0])
	if feed.size() > 4:
		feed.pop_back()

# ---------------------------------------------------------------- places

func flat(u: Dictionary) -> Vector2:
	var p: Vector3 = (u["f"] as Fighter3D).holder.position
	return Vector2(p.x, p.z)

func alive(u: Dictionary) -> bool:
	return not u.is_empty() and float(u["dead_t"]) <= 0.0 and (u["f"] as Fighter3D).alive()

func riding(u: Dictionary) -> bool:
	return not rider.is_empty() and rider["f"] == u["f"]

func safe(u: Dictionary) -> bool:
	return TrojanMap.in_castle(flat(u)) == int(u["team"])

func shooter(u: Dictionary) -> bool:
	return (u["f"] as Fighter3D).style == "bow"

func wait_time() -> float:
	if clock <= TrojanDusk.FROM:
		return RESPAWN_LAST
	return RESPAWN if clock > 300.0 else RESPAWN_LATE

## Blue's share of the way: 0 the horse is in the blue castle, 1 in the red one.
func share() -> float:
	var a := TrojanMap.to_home(horse.key, horse.d, 0)
	var b := TrojanMap.to_home(horse.key, horse.d, 1)
	return a / maxf(0.01, a + b)

# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if over != "":
		over_t += dt
	if live:
		clock = maxf(0.0, clock - dt)
		_runes(dt)
		_racks(dt)
	for u in units:
		_life(u, dt)
	if live:
		if not auto:
			_hero(dt)
		for u in units:
			if u["bot"] and alive(u):
				_bot(u, dt)
		_drive(dt)
	_apart(dt)
	bump.tick(dt)
	moves.tick(dt)
	kinds.tick(dt)
	ult.tick(dt)
	for u in units:
		_settle(u, dt)
		(u["f"] as Fighter3D).tick(dt)
		_off_cart(u)
	ult.settle()
	props.tick(dt)
	ruin.tick(dt)
	traits.tick(dt)
	sound.tick(dt)
	cart.tick(dt, int(rider["team"]) if not rider.is_empty() else -1, cam.global_position, Data.sound_on)
	var steps: Array = []
	for u in units:
		if alive(u) and not riding(u) and float(u["y"]) < 2.0:
			steps.append(flat(u))
	steps.append(horse.flat())
	life.tick(dt, steps)
	_wade(dt)
	if live:
		if clock <= TrojanDusk.FROM and clock + dt > TrojanDusk.FROM:
			say("THE LAST TWO MINUTES", 3.0)
			tell("The fallen now wait %d seconds" % int(RESPAWN_LAST), -1)
			Sfx.play("gong")
		signs.tick(dt)
	dusk.tick(dt, clock, live, Data.sound_on)
	water.dusk(dusk.k)
	_fly(dt)
	_gates(dt)
	_shades(dt)
	_camera(dt)
	cover.tick(dt)
	hurt.tick(dt)
	for l in feed:
		l[2] -= dt
	while feed.size() > 0 and feed[-1][2] <= 0:
		feed.pop_back()
	big[1] = float(big[1]) - dt
	hud.queue_redraw()
	if live:
		_judge()

func _judge() -> void:
	for t in 2:
		if horse.flat().x * TrojanMap.side_x(t) > TrojanMap.GATE_X + 4.0:
			finish(t, "The horse is inside the castle")
			return
	if clock <= 0.0:
		var s := share()
		if absf(s - 0.5) < 0.004:
			finish(0 if kills[0] >= kills[1] else 1, "The horse stands in the middle: more takedowns win")
		else:
			finish(0 if s < 0.5 else 1, "Time is up: the horse is nearer to the castle")

func finish(team: int, why: String) -> void:
	live = false
	voice.shut()
	over = "VICTORY" if team == int(me["team"]) else "DEFEAT"
	over_why = why
	over_t = 0.0
	Sfx.play_stream(load("res://assets/music/%s.ogg" % ("arena_win" if over == "VICTORY" else "arena_lose")), -2.0)
	for u in units:
		var f: Fighter3D = u["f"]
		f.move_now = ""
		if alive(u) and int(u["team"]) == team and not riding(u):
			f.win()

func _life(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	u["hit_t"] = float(u["hit_t"]) + dt
	u["cd"] = float(u["cd"]) - dt
	u["flash"] = maxf(0.0, float(u["flash"]) - dt)
	f.energy = minf(Fighter3D.MAX_ENERGY, f.energy + dt * 1.2)
	if float(u["dead_t"]) <= 0.0 and not f.alive():
		_down(u, u["by"])
	elif float(u["dead_t"]) > 0.0:
		if (u["by_aid"] as Dictionary).is_empty():      # while a team-mate works on him the time stands still
			u["dead_t"] = float(u["dead_t"]) - dt
		if float(u["dead_t"]) <= 0.0:
			_return(u)
	# a general's own skill hits a little harder
	f.power = float(u["power"]) * (1.02 if u["rank"] == "General" and f.move_now == "skill1" else 1.0)

func _return(u: Dictionary) -> void:
	var f: Fighter3D = u["f"]
	var at := _bay(u["team"], u["i"])
	var rage := f.rage           # what he gathered waits for him
	f.reset(Vector3(at.x, 0, at.y), -PI * 0.5 * TrojanMap.side_x(u["team"]))
	f.rage = rage
	u["dead_t"] = 0.0
	u["by"] = {}
	u["last"] = at
	u["y"] = 0.0
	u["vy"] = 0.0
	u["goal"] = at
	bump.clear(u)
	hurt.clear(u)
	moves.clear(u)
	kinds.clear(u)
	Bits3D.rise(world, f.holder.position, TrojanMap.BLUE if u["team"] == 0 else TrojanMap.RED, 14)
	if u["f"] == me["f"]:
		yaw = PI * 0.5 if me["team"] == 0 else -PI * 0.5
		pitch = -0.12

func _down(u: Dictionary, by: Dictionary) -> void:
	if float(u["dead_t"]) > 0.0:
		return
	u["dead_t"] = wait_time()
	_drop_spear(u)
	if riding(u):
		_dismount(true)
		tell("%s fell from the horse" % u["name"], u["team"])
		say("THE HORSE STANDS STILL", 1.8)
	if not by.is_empty():
		by["k"] = int(by["k"]) + 1
		kills[by["team"]] += 1
		tell("%s  >  %s" % [by["name"], u["name"]], by["team"])
	kinds.clear(u)
	moves.down(u)
	Sfx.at((u["f"] as Fighter3D).holder.global_position, "fall")

## Feet on the ground, on the ramp or on the platform; the driver in his saddle.
func _settle(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	if riding(u):
		f.holder.position = horse.seat() + Vector3(0, -_hip(f), 0)
		f.holder.rotation.y = horse.rotation.y
		u["y"] = f.holder.position.y
		u["last"] = horse.flat()
		return
	var was: Vector2 = u["last"]
	var now := flat(u)
	if was.distance_to(now) > 6.0:
		was = now
	if alive(u):
		# who throws himself along a wall is eased off it: his legs and his shield need the room
		var wide := 0.6 if float(u["roll_t"]) < 0.0 else lerpf(0.6, 1.25, minf(1.0, float(u["roll_t"]) * 4.0))
		var go := TrojanMap.step(was, now, u["y"], u["team"], wide)
		if int(u["push"]) >= 0:       # his hands are on the cart: he goes where it goes
			go = now
		elif float(u["y"]) < 4.0:       # the cart is solid, and its ring keeps everybody a step off it
			var out := TrojanCart.outside(go, horse.flat(), horse.rotation.y, -float(u["ease"]))
			if out != go:
				cart.touch(go)
				bump.cart(u, (out - go).normalized(), dt)
				go = out
		now = go
	u["last"] = now
	var floor_y := TrojanMap.height(now)
	if floor_y == 0.0 and TrojanMap.in_river(now):
		floor_y = TrojanMap.WADE
	elif floor_y == 0.0 and TrojanMap.on_bridge(now):
		floor_y = 0.2
	if float(u["y"]) > floor_y + 0.45:
		u["vy"] = float(u["vy"]) - 16.0 * dt
		u["y"] = maxf(floor_y, float(u["y"]) + float(u["vy"]) * dt)
	else:
		u["vy"] = 0.0
		u["y"] = lerpf(u["y"], floor_y, minf(1.0, dt * 14.0))
	f.holder.position = Vector3(now.x, u["y"], now.y)

## A lunge, a throw-back or a fallen body may have moved him since his feet were set: still outside.
func _off_cart(u: Dictionary) -> void:
	if riding(u) or float(u["y"]) > 4.0 or int(u["push"]) >= 0:
		return
	var h: Node3D = (u["f"] as Fighter3D).holder
	var p := Vector2(h.position.x, h.position.z)
	var out := TrojanCart.outside(p, horse.flat(), horse.rotation.y, -float(u["ease"]) if alive(u) else 0.9)
	if out != p:
		h.position.x = out.x
		h.position.z = out.y
		if not alive(u):
			u["last"] = out

func _hip(f: Fighter3D) -> float:
	return float(f.holder.get_meta("def", {}).get("height", 2.2)) * 0.5

func _apart(dt: float) -> void:
	for i in units.size():
		var a := units[i]
		if not alive(a) or riding(a):
			continue
		for j in range(i + 1, units.size()):
			var b := units[j]
			if not alive(b) or riding(b) or absf(float(a["y"]) - float(b["y"])) > 1.6:
				continue
			var fa: Fighter3D = a["f"]
			var fb: Fighter3D = b["f"]
			if float(a["roll_t"]) >= 0.0 or float(b["roll_t"]) >= 0.0 or (moves.fixed(a) and moves.fixed(b)):
				continue      # he rolls past them; those who work stay where they work
			var v := fb.holder.position - fa.holder.position
			v.y = 0
			var need := 1.5 if a["team"] == b["team"] else 1.8
			var l := v.length()
			if l < need:
				bump.meet(a, b, Vector2(v.x, v.z) / l if l > 0.01 else Vector2.RIGHT, dt)
				var push := (v / l if l > 0.01 else Vector3.RIGHT) * (need - l) * 0.5
				fa.holder.position -= push * (0.0 if moves.fixed(a) else 2.0 if moves.fixed(b) else 1.0)
				fb.holder.position += push * (0.0 if moves.fixed(b) else 2.0 if moves.fixed(a) else 1.0)

# ---------------------------------------------------------------- blows

## Do the two stand on the same ground, so that a blade may pass between them? Not from under the
## stairs to one who stands on them (Yahya, Jan 2 2027); two on the same stairs, yes.
func level(u: Dictionary, o: Dictionary) -> bool:
	var d := absf(float(o["y"]) - float(u["y"]))
	return d <= LEVEL or (d <= LEVEL_STAIRS and float(u["y"]) > 0.3 and float(o["y"]) > 0.3)

## Where to walk to stand before him: at the same level straight to him, else by the stairs.
func _way_to(u: Dictionary, o: Dictionary) -> Vector2:
	if level(u, o) or float(o["y"]) < 0.3:
		return flat(o)
	var best := flat(o)
	var bd := 15.0
	for i in TrojanMap.TOWERS.size():
		var c: Vector2 = TrojanMap.TOWERS[i]
		if not TrojanMap.down[i] and c.distance_to(flat(o)) < bd:
			bd = c.distance_to(flat(o))
			best = c
	return best

## The place the camera keeps in sight.
func _in_sight() -> Vector3:
	if me.is_empty() or film.size() == 2 or riding(me):
		return Vector3.INF
	return (me["f"] as Fighter3D).chest()

## Who a blade may reach from here. A sword never reaches the driver (Yahya's rule); a spear does.
func _mark(u: Dictionary, reach: float) -> Dictionary:
	var best := {}
	var bd := reach
	var f: Fighter3D = u["f"]
	for o in units:
		if o["team"] == u["team"] or not alive(o) or safe(o) or not cover.sees(u, o):
			continue
		if riding(o):
			if not u["spearman"]:
				continue
		elif not level(u, o):
			continue
		var v := flat(o) - flat(u)
		var l := v.length() - (1.4 if riding(o) else 0.0)
		if l > 1.8:
			l += (1.0 - v.normalized().dot(Vector2(f.forward().x, f.forward().z))) * 1.6
		if l < bd:
			bd = l
			best = o
	return best

## Who stands in a stream, and how fast he goes through it.
func _wade(dt: float) -> void:
	var who := []
	for i in units.size():
		var p := flat(units[i])
		if alive(units[i]) and not riding(units[i]) and float(units[i]["y"]) < -0.15 and TrojanMap.in_river(p):
			who.append([p, p.distance_to(units[i].get("wet_at", p)) / maxf(dt, 0.001), fposmod(i * 0.618, 1.0)])
		units[i]["wet_at"] = p
	var eye := Vector2(cam.global_position.x, cam.global_position.z)
	who.sort_custom(func(a, b): return eye.distance_squared_to(a[0]) < eye.distance_squared_to(b[0]))
	water.tick(who)

func _strike(u: Dictionary, nm: String) -> bool:
	var f: Fighter3D = u["f"]
	if not f.can_act():
		return false
	if u["spear"] != null:
		u["throwing"] = true
		f.foe = null
		if f.attack("heavy"):
			return true
		u["throwing"] = false
		return false
	if f.style != "bow":
		var o := _mark(u, 4.2)
		f.foe = o["f"] if not o.is_empty() else null
		if f.foe != null:
			var v := f.foe.holder.position - f.holder.position
			f.holder.rotation.y = atan2(v.x, v.z)
	kinds.strike(u, nm)
	return f.attack(nm)

func _swing(_f: Fighter3D, _mv: String, u: Dictionary) -> void:
	cover.reveal(u)
	if u["throwing"]:
		_throw_spear(u)
		return
	# he may have died, mounted or climbed since the blow began
	var f: Fighter3D = u["f"]
	props.swing(f, f.move_now != "strike")
	for o in units:
		if o["f"] == f.foe:
			if not alive(o) or safe(o) or (riding(o) and not u["spearman"]) or (not riding(o) and not level(u, o)):
				f.foe = null
			return

func _of(f: Fighter3D) -> Dictionary:
	for u in units:
		if u["f"] == f:
			return u
	return {}

func _blow(attacker: Fighter3D, victim: Fighter3D, dmg: float, blocked: bool, zone := "") -> void:
	var v := _of(victim)
	var a := _of(attacker)
	if v.is_empty():
		return
	v["hit_t"] = 0.0
	cover.reveal(v)
	v["flash"] = 0.15
	v["mount"] = 0.0
	v["rune"] = 0.0
	var at := victim.chest()
	if cam.global_position.distance_to(at) < 45.0:
		var dir := (at - attacker.holder.global_position).normalized() if attacker != null else Vector3.UP
		Bits3D.sparks(world, at, -dir, Color("#ffd27a") if blocked else Color("#c5281c"), 8, 4.0)
		Sfx.at(at, "block_mace" if blocked else ("hit_arrow" if zone != "" else "hit_sword"))
	bump.blow(a, v, dmg, blocked)
	traits.blow(a, v, blocked, zone)
	hurt.blow(a, v, dmg, blocked, zone)
	kinds.struck(v, a, blocked, zone)
	if v["f"] == me["f"]:
		shake = maxf(shake, 0.12)
	if a.get("f") == me["f"]:
		hud.number(at, dmg, zone == "head", blocked)
	v["by"] = a
	if zone != "" and not ult.hitting and not a.is_empty():
		a["shot"] = float(a["shot"]) + dmg

# ---------------------------------------------------------------- arrows, discs and spears

func aim_point() -> Vector3:
	var o := cam.global_position
	var d := -cam.global_basis.z
	var best := o + d * 50.0
	var bd := 60.0
	for u in units:
		if u["team"] == me["team"] or not alive(u) or not cover.sees(me, u):
			continue
		for z in Char3D.zones((u["f"] as Fighter3D).holder):
			var h := Geometry3D.segment_intersects_sphere(o, o + d * 60.0, z["pos"], float(z["r"]) * 1.25)
			if h.size() > 0 and o.distance_to(h[0]) < bd:
				bd = o.distance_to(h[0])
				best = h[0]
	if bd == 60.0 and d.y < -0.01:
		var g := o - d * (o.y / d.y)
		if o.distance_to(g) < 50.0:
			best = g
	return best

func _target_of(u: Dictionary) -> Vector3:
	var f: Fighter3D = u["f"]
	if not u["bot"]:
		return aim_point()
	var o: Dictionary = u["foe"]
	if o.is_empty():
		return f.muzzle() + f.forward() * 20.0
	var p: Vector3 = (o["f"] as Fighter3D).chest()
	if riding(o):         # the horse rolls on while the arrow flies
		p += Vector3(horse.pace.x, 0, horse.pace.y) * p.distance_to(f.muzzle()) / SHOT
	var miss := 0.25 + p.distance_to(f.muzzle()) * 0.028
	return p + Vector3(rng.randf_range(-miss, miss), rng.randf_range(-miss, miss) * 0.7, rng.randf_range(-miss, miss))

func _shoot(f: Fighter3D, heavy: bool, u: Dictionary) -> void:
	if u["throwing"]:
		_throw_spear(u)
		return
	var skill := f.move_now == "skill1"
	var to := _target_of(u)
	var n := 3 if skill else 1
	for k in n:
		var node: Node3D
		if Disc3D.throws(f):
			node = Disc3D.make(f, heavy or skill)
		else:
			node = Node3D.new()
			if ResourceLoader.exists("res://assets/3d/chars/arrow.glb"):
				node.add_child((load("res://assets/3d/chars/arrow.glb") as PackedScene).instantiate())
		var aim := to
		if n > 1:
			var side := (to - f.muzzle()).cross(Vector3.UP).normalized()
			aim += side * (k - 1) * f.muzzle().distance_to(to) * 0.09
		_loose(u, node, aim, 1.15 if heavy or skill else 1.0, heavy, 0.0, FAR_TOP if float(u["y"]) > 3.0 else FAR)

func _throw_spear(u: Dictionary) -> void:
	u["throwing"] = false
	if u["spear"] == null:
		return
	var to := _target_of(u)
	_drop_spear(u)
	_loose(u, TrojanMap.spear(), to, 0.8, false, SPEAR_DMG, 30.0)
	Sfx.at((u["f"] as Fighter3D).holder.global_position, "whirl_spear")

func _loose(u: Dictionary, node: Node3D, to: Vector3, k: float, heavy: bool, dmg: float, far: float) -> void:
	cover.reveal(u)
	var f: Fighter3D = u["f"]
	var from := f.muzzle()
	world.add_child(node)
	node.global_position = from
	var t := from.distance_to(to) / (SHOT * k)
	var v := (to - from).normalized() * SHOT * k
	v.y += DROP * t * 0.5
	shots.append({"node": node, "u": u, "v": v, "left": far, "heavy": heavy, "dmg": dmg, "disc": dmg == 0.0 and Disc3D.throws(f), "stuck": 0.0})

func _fly(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for s in shots:
		var node: Node3D = s["node"]
		if float(s["stuck"]) > 0.0:
			s["stuck"] = float(s["stuck"]) - dt
			if float(s["stuck"]) <= 0.0:
				if not s["disc"] and float(s["dmg"]) == 0.0:
					ruin.arrow(node)
				node.queue_free()
			else:
				keep.append(s)
			continue
		var a := node.global_position
		var v: Vector3 = s["v"]
		v.y -= DROP * dt
		s["v"] = v
		var b := a + v * dt
		s["left"] = float(s["left"]) - v.length() * dt
		var u: Dictionary = s["u"]
		var hit := false
		for o in units:
			if o["team"] == u["team"] or not alive(o) or safe(o):
				continue
			var f: Fighter3D = o["f"]
			if f.holder.global_position.distance_to(b) > 5.0:
				continue
			var zone := Char3D.zone_hit(f.holder, a, b)
			if zone == "":
				continue
			var dmg: float = s["dmg"]
			if dmg == 0.0:
				dmg = float(Fighter3D.ARROW.get(zone, 10.0)) * (Fighter3D.HEAVY_SHOT if s["heavy"] else 1.0) * traits.shot(u)
			f.take(dmg, u["f"], zone)
			hit = true
			break
		if hit:
			node.queue_free()
			continue
		if props.shot(a, b):
			node.queue_free()
			continue
		if _wall(a, b) or b.y < TrojanMap.height(Vector2(b.x, b.z)) - 0.15 or b.y < (TrojanMap.WADE if TrojanMap.in_river(Vector2(b.x, b.z)) else 0.0):
			s["stuck"] = 6.0
			if TrojanMap.in_river(Vector2(b.x, b.z)) and b.y < 0.3:
				Sfx.at(b, "water_step")
			else:
				Sfx.at(b, "tarrow_wood" if b.y > 0.4 else "tarrow_ground")
			node.global_position = b
			keep.append(s)
			continue
		if float(s["left"]) <= 0.0:
			node.queue_free()
			continue
		node.global_position = b
		if s["disc"]:
			(node.get_child(0) as Node3D).rotation.y += dt * 26.0
		else:
			# the arrow's head is at -z, the spear's at +z
			var w := v.normalized()
			node.look_at(b + (-w if float(s["dmg"]) > 0.0 else w), Vector3.UP if absf(w.y) < 0.98 else Vector3.RIGHT)
		keep.append(s)
	shots = keep

## No shot passes a castle's walls or its gate, in or out.
func _wall(a: Vector3, b: Vector3) -> bool:
	if TrojanMap.in_castle(Vector2(a.x, a.z)) != TrojanMap.in_castle(Vector2(b.x, b.z)):
		return b.y < 9.0
	for c: Array in TrojanMap.blocks:
		if b.y < 1.6 and Vector2(b.x, b.z).distance_squared_to(c[0]) < float(c[1]) * float(c[1]) * 0.6:
			return true
	return false

# ---------------------------------------------------------------- horse

func near_horse(u: Dictionary) -> bool:
	return TrojanCart.gap(flat(u), horse.flat(), horse.rotation.y) < TrojanCart.WIDE + 1.1 and float(u["y"]) < 1.5

func can_mount(u: Dictionary) -> bool:
	return rider.is_empty() and alive(u) and near_horse(u) and (u["f"] as Fighter3D).can_act()

func _mount_tick(u: Dictionary, dt: float) -> void:
	if not can_mount(u) or float(u["hit_t"]) < 0.3:
		u["mount"] = 0.0
		return
	u["mount"] = float(u["mount"]) + dt
	(u["f"] as Fighter3D).face_to(horse.position, dt, 8.0)
	(u["f"] as Fighter3D).walk(Vector3.ZERO, dt, 0.0)
	if float(u["mount"]) >= MOUNT:
		u["mount"] = 0.0
		_drop_spear(u)
		rider = u
		horse.pick = ""
		var f: Fighter3D = u["f"]
		f.guard = false
		_seat(f, true)
		tell("%s the horse" % ("You ride" if u["f"] == me["f"] else u["name"] + " rides"), u["team"])
		say("YOUR TEAM HAS THE HORSE" if u["team"] == me["team"] else "THE ENEMY HAS THE HORSE", 2.0)
		Sfx.play("horn")

func _dismount(fell := false) -> void:
	if rider.is_empty():
		return
	var u := rider
	var f: Fighter3D = u["f"]
	rider = {}
	horse.moving = 0.0
	_seat(f, false)
	var side := Vector2(cos(horse.rotation.y), -sin(horse.rotation.y)) * (TrojanCart.WIDE + 0.2)
	var at := horse.flat() + side
	f.holder.position = Vector3(at.x, f.holder.position.y, at.y)
	u["last"] = at
	u["vy"] = 0.0
	if not fell:
		tell("%s left the horse" % u["name"], u["team"])

func _seat(f: Fighter3D, on: bool) -> void:
	if f.holder.has_meta("seat"):
		(f.holder.get_meta("seat") as Node).queue_free()
		f.holder.remove_meta("seat")
	if on and f.holder.has_meta("skel"):
		var s := Seat.new()
		(f.holder.get_meta("skel") as Skeleton3D).add_child(s)
		f.holder.set_meta("seat", s)
	var ring := f.holder.get_node_or_null("team_ring")
	if ring != null:
		ring.visible = not on

## Thighs forward and apart, shins down the horse's sides, hands at the reins.
class Seat extends SkeletonModifier3D:
	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		var hips := Char3D.bone(sk, "Hips")
		if hips >= 0:
			var rest := sk.get_bone_rest(hips).origin
			sk.set_bone_pose_position(hips, rest)
		for s: Array in [["Left", 1.0], ["Right", -1.0]]:
			_point(sk, s[0] + "UpLeg", s[0] + "Leg", Vector3(0.62 * s[1], -0.42, 0.66))
			_point(sk, s[0] + "Leg", s[0] + "Foot", Vector3(0.16 * s[1], -1.0, -0.12))
			_point(sk, s[0] + "Arm", s[0] + "ForeArm", Vector3(0.38 * s[1], -0.8, 0.42))
			_point(sk, s[0] + "ForeArm", s[0] + "Hand", Vector3(-0.22 * s[1], 0.05, 0.95))
	func _point(sk: Skeleton3D, a: String, b: String, to: Vector3) -> void:
		var i := Char3D.bone(sk, a)
		var j := Char3D.bone(sk, b)
		if i < 0 or j < 0:
			return
		var g := sk.get_bone_global_pose(i)
		var now := (sk.get_bone_global_pose(j).origin - g.origin).normalized()
		# the skeleton may be turned inside the model: say "forward" in its own frame
		var holder := sk
		var want := (holder.global_basis.orthonormalized().inverse() * _body(sk) * to.normalized()).normalized()
		if now.length() < 0.5 or absf(now.dot(want)) > 0.9999:
			return
		var q := Quaternion(now, want)
		g.basis = Basis(q) * g.basis
		sk.set_bone_global_pose(i, g)
	func _body(sk: Skeleton3D) -> Basis:
		var n: Node = sk
		while n != null and not n.has_meta("skel"):
			n = n.get_parent()
		return (n as Node3D).global_basis.orthonormalized() if n is Node3D else Basis.IDENTITY

func _drive(dt: float) -> void:
	_escort(dt)
	var through := hold.tick(dt, horse, int(rider["team"]) if not rider.is_empty() else -1)
	if through >= 0:
		say("THE HORSE IS PAST YOUR POSTS" if through == int(me["team"]) else "THE HORSE IS PAST THEIR POSTS", 2.4)
		tell("The road is shut behind it for %d s" % int(TrojanHold.TIME), through)
		Sfx.play_stream(load("res://assets/sfx/trojan_hold.ogg"), 0.0)
	if rider.is_empty():
		horse.drive(0, 0.0, dt)
		return
	_horn(int(rider["team"]))
	var gas := 0.0
	var f: Fighter3D = rider["f"]
	var back := false
	if rider["bot"]:
		gas = 1.0
		if String(rider["road"]) == "":
			rider["road"] = ["J%d" % rider["team"], "J%d" % rider["team"], "N", "S"][rng.randi() % 4]
			if signs.road(rider["team"]) != "":
				rider["road"] = signs.road(rider["team"])
				signs.roads[rider["team"]] = ""
		horse.pick = rider["road"]
	else:
		gas = -stick.y if absf(stick.y) > 0.25 else 0.0
		back = gas < 0 and absf(stick.x) < stick.y
		if gas < 0 and not back:
			gas = 0.0
		var fk := horse.fork(rider["team"], back)
		if not fk.is_empty() and stick.length() > 0.35:
			# he leans the stick toward the road he wants, as the screen shows it
			var want := Vector2(stick.x, stick.y).rotated(-yaw + PI)
			var bd := -2.0
			for w: String in fk["ways"]:
				var k := way_dir(fk["node"], w).dot(want.normalized())
				if k > bd:
					bd = k
					horse.pick = w
			gas = 1.0 if stick.length() > 0.35 and not back else gas
	if gas > 0.0 and hold.shut(1 - int(rider["team"]), horse):
		gas = 0.0                    # the bollards stand in his way
	var far := TrojanMap.to_home(horse.key, horse.d, rider["team"])
	horse.drive(rider["team"], gas, dt)
	rider["drive"] = maxf(0.0, float(rider["drive"]) + clampf(far - TrojanMap.to_home(horse.key, horse.d, rider["team"]), -1.0, 1.0))
	f.move_now = ""

## Team-mates who walk beside the cart lend a shoulder (Yahya approved the idea on Jan 2 2027).
func _escort(dt: float) -> void:
	guards = 0
	if not rider.is_empty():
		for u in units:
			if u["team"] == rider["team"] and alive(u) and not riding(u) and float(u["y"]) < 1.5 and TrojanCart.gap(flat(u), horse.flat(), horse.rotation.y) < ESCORT_R:
				guards += 1
				u["beside"] = float(u["beside"]) + dt
	horse.push = move_toward(horse.push, 1.0 + minf(ESCORT_MOST, guards * ESCORT), dt * 0.4)

## The castle that sees the horse come home blows its horn, once for each coming.
func _horn(team: int) -> void:
	for t in 2:
		var d := TrojanMap.to_home(horse.key, horse.d, t)
		if t == team and horn[t] and d < HORN_AT:
			horn[t] = false
			say("THE HORSE NEARS YOUR CASTLE" if t == int(me["team"]) else "THE HORSE NEARS THEIR CASTLE", 2.4)
			Sfx.play_stream(load("res://assets/sfx/trojan_horn.ogg"), 0.0)
		elif d > HORN_AT + 12.0:
			horn[t] = true

## The way a road leaves a fork, as a flat direction.
func way_dir(node: String, to: String) -> Vector2:
	var line: PackedVector2Array = TrojanMap.roads["%s>%s" % [node, to]]
	return (TrojanMap.at(line, 9.0) - line[0]).normalized()

# ---------------------------------------------------------------- gates, circles, racks

func _gates(dt: float) -> void:
	for t in 2:
		var g := Vector2(TrojanMap.side_x(t) * TrojanMap.GATE_X, 0)
		var want := 0.0
		for u in units:
			if u["team"] == t and alive(u) and flat(u).distance_to(g) < (11.0 if riding(u) else 5.8):
				want = 1.0
				break
		var was: float = gates[t]
		gates[t] = move_toward(was, want, dt * 1.6)
		if was == 0.0 and gates[t] > 0.0 and cam.global_position.distance_to(Vector3(g.x, 2, 0)) < 40.0:
			Sfx.play("plate_click")
		(map["gates"][t] as Node3D).position.y = smoothstep(0.0, 1.0, gates[t]) * 7.0

## The sun's shadow is a second drawing of everybody: far fighters go without one, and what they hold
## has its own only near the camera.
func _shades(dt: float) -> void:
	shade_t -= dt
	if shade_t > 0.0:
		return
	shade_t = 0.25
	for u in units:
		var h: Node3D = (u["f"] as Fighter3D).holder
		var d := h.position.distance_to(cam.position)
		var far := 2 if d > SHADE else 1 if d > SHADE_HELD else 0
		if int(u.get("far", -1)) == far:
			continue
		u["far"] = far
		if not u.has("parts"):
			u["parts"] = h.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		for m in u["parts"]:
			if is_instance_valid(m):
				var body: bool = (m as MeshInstance3D).skin != null
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far == 0 or (far == 1 and body) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var shade_t := 0.0

func _runes(dt: float) -> void:
	rune_next -= dt
	if rune_next <= 0.0:
		rune_next = RUNE_EVERY
		for r: Dictionary in map["runes"]:
			(r["lit"] as Node3D).visible = true
		tell("The circles are ready", -1)
		Sfx.play("glow")
	for r: Dictionary in map["runes"]:
		if not (r["lit"] as Node3D).visible:
			continue
		for u in units:
			if not alive(u) or riding(u):
				continue
			if flat(u).distance_to(r["at"]) < 2.8:
				u["rune"] = float(u["rune"]) + dt
				if float(u["rune"]) >= RUNE_HOLD:
					u["rune"] = 0.0
					(u["f"] as Fighter3D).energy = Fighter3D.MAX_ENERGY
					(r["lit"] as Node3D).visible = false
					Bits3D.rise(world, Vector3(r["at"].x, 0.1, r["at"].y), Color("#39f0c0"), 24)
					Sfx.play("power")
					tell("%s took a circle" % u["name"], u["team"])
					break
			elif float(u["rune"]) > 0.0 and _far_from_runes(u):
				u["rune"] = 0.0

func _far_from_runes(u: Dictionary) -> bool:
	for p: Vector2 in TrojanMap.RUNES:
		if flat(u).distance_to(p) < 2.8:
			return false
	return true

func rune_ready(p: Vector2) -> bool:
	for r: Dictionary in map["runes"]:
		if r["at"] == p:
			return (r["lit"] as Node3D).visible
	return false

func _racks(dt: float) -> void:
	for r: Dictionary in map["racks"]:
		if int(r["left"]) < 4:
			r["t"] = float(r["t"]) + dt
			if float(r["t"]) > RACK_BACK:
				r["t"] = 0.0
				r["left"] = int(r["left"]) + 1
				(r["spears"] as MultiMesh).visible_instance_count = int(r["left"])

func rack_near(u: Dictionary) -> Dictionary:
	if u["spear"] != null or riding(u):
		return {}
	for r: Dictionary in map["racks"]:
		if int(r["left"]) > 0 and flat(u).distance_to(r["at"]) < 2.9:
			return r
	return {}

func take_spear(u: Dictionary) -> void:
	var r := rack_near(u)
	var f: Fighter3D = u["f"]
	if r.is_empty() or not f.can_act():
		return
	r["left"] = int(r["left"]) - 1
	r["t"] = 0.0
	(r["spears"] as MultiMesh).visible_instance_count = int(r["left"])
	var s := TrojanMap.spear()
	var skel: Skeleton3D = f.holder.get_meta("skel")
	var b := Char3D.bone(skel, "Spine2")
	if b < 0:
		b = Char3D.bone(skel, "Spine")
	var hold := Node3D.new()
	f.holder.add_child(hold)
	# slung across the back until it flies
	hold.position = Vector3(0, float(f.holder.get_meta("def", {}).get("height", 2.2)) * 0.68, -0.38)
	hold.rotation = Vector3(-1.05, 0.5, 0)
	hold.add_child(s)
	u["spear"] = hold
	Sfx.at(f.holder.global_position, "draw")

func _drop_spear(u: Dictionary) -> void:
	if u["spear"] != null:
		(u["spear"] as Node3D).queue_free()
		u["spear"] = null
	u["throwing"] = false

# ---------------------------------------------------------------- the player

func _hero(dt: float) -> void:
	stick = _keys() if _keys() != Vector2.ZERO else hud.stick
	if not alive(me) or riding(me):
		return
	var f: Fighter3D = me["f"]
	if moves.fixed(me) or float(me["roll_t"]) >= 0.0:
		# the stick, a blow or the shield takes him out of what he does
		if stick.length() > 0.3 or held.get("guard", false) or held.get("attack", false) or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_J):
			moves.stop_save(me)
			moves.leave(me)
		else:
			return
	f.guard = (bool(held.get("guard", false)) or Input.is_key_pressed(KEY_F)) and not me["bare"]
	if held.get("ride", false) or Input.is_key_pressed(KEY_E):
		if can_mount(me):
			_mount_tick(me, dt)
			return
	me["mount"] = 0.0
	if held.get("attack", false) or Input.is_key_pressed(KEY_J):
		_press("attack")
	var d := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw + PI)
	d.y = 0
	# standing still behind his team's cart he puts his hands on it
	me["still"] = float(me["still"]) + dt if stick.length() < 0.1 and f.can_act() and not f.guard and float(me["hit_t"]) > 1.0 else 0.0
	if float(me["still"]) > 0.35:
		var at := moves.free_spot(me, 1.5)
		if at >= 0:
			moves.lean(me, at)
			return
	var run := stick.length() > 0.75
	var wet := 0.62 if TrojanMap.in_river(flat(me)) else 1.0
	f.walk(d.limit_length(1.0), dt, (RUN if run else WALK) * wet * traits.pace(me), true, run)
	if f.style == "bow" and f.state == "attack":
		f.holder.rotation.y = lerp_angle(f.holder.rotation.y, yaw, minf(1.0, dt * 14.0))

func _keys() -> Vector2:
	return Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))).limit_length(1.0)

## Where the dodge button would throw him now: where the stick points, else ahead.
func dodge_way() -> Vector2:
	var d := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, yaw + PI)
	if stick.length() < 0.2:
		d = (me["f"] as Fighter3D).forward()
	return Vector2(d.x, d.z).normalized()

func _press(what: String) -> void:
	if what == "exit":
		TrojanMotion.drop.call_deferred()
		closed.emit()
		queue_free()
		return
	if what == "again":
		var n: Trojan3D = (load("res://scripts/b3d/trojan3d.gd") as GDScript).new()
		n.hero_id = hero_id
		n.size = size
		n.rank = rank
		for c in closed.get_connections():
			n.closed.connect(c["callable"])
		get_parent().add_child(n)
		queue_free()
		return
	if what == "map" or what == "map_close":
		hud.open_map(what == "map" and live)
		return
	if what == "mic":
		if voice.toggle() and not voice.send.is_valid():
			say("TEAM VOICE OPENS WITH ONLINE TEAMS", 2.2)
		return
	if what == "signal":
		hud.say_t = 0.0 if hud.say_t > 0.0 or not live else 5.0
		return
	if what.begins_with("say_"):
		signs.send(me, what.trim_prefix("say_"))
		hud.say_t = 0.0
		return
	if what.begins_with("offer"):
		hud.take_offer(int(what.trim_prefix("offer")))
		return
	if not live or not alive(me):
		return
	match what:
		"ride":
			if riding(me):
				_dismount()
		"spear":
			take_spear(me)
		"ult":
			ult.press()
		"roll":
			var see := Vector3.BACK.rotated(Vector3.UP, yaw)
			moves.roll(me, dodge_way(), Vector2(see.x, see.z))
		"rescue":
			if (me["aid"] as Dictionary).is_empty():
				moves.save(me, moves.fallen(me))
			else:
				moves.stop_save(me)
		"attack", "heavy", "skill":
			if riding(me):
				return
			moves.stop_save(me)
			moves.leave(me)
			var f: Fighter3D = me["f"]
			if f.style == "bow" or me["spear"] != null:
				f.holder.rotation.y = yaw
			_strike(me, {"attack": "strike", "heavy": "heavy", "skill": "skill1"}[what])

func look(rel: Vector2) -> void:
	yaw = wrapf(yaw - rel.x * 0.0052, -PI, PI)
	pitch = clampf(pitch - rel.y * 0.004, -0.75, 0.35)

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_K:
				_press("heavy")
			KEY_L:
				_press("skill")
			KEY_M:
				_press("map_close" if hud.wide else "map")
			KEY_G:
				_press("signal")
			KEY_U:
				_press("ult")
			KEY_E:
				_press("ride")
			KEY_R:
				_press("spear")
			KEY_SPACE:
				_press("roll")
			KEY_H:
				_press("rescue")
			KEY_ESCAPE:
				_press("exit")

func _camera(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 0.5)
	if film.size() == 2:
		cam.position = film[0]
		cam.look_at(film[1])
		return
	var f: Fighter3D = me["f"]
	var at := f.holder.position
	var back := 4.6
	var up := 2.3
	var side := 0.9
	if riding(me):
		at = horse.position
		back = 12.5
		up = 6.0
		side = 0.0
		yaw = lerp_angle(yaw, horse.rotation.y, minf(1.0, dt * 0.9))
	elif not alive(me):
		back = 7.0
		up = 1.6
	elif not (me["aid"] as Dictionary).is_empty():      # nearer, and past his shoulder: the man he saves is in sight
		back = 3.9
		up = 1.9
		side = 0.7
		if float(me["aid_t"]) < 1.1:      # the view turns to their side by itself, then it is his again
			yaw = lerp_angle(yaw, f.holder.rotation.y + (1.15 if wrapf(yaw - f.holder.rotation.y, -PI, PI) >= 0.0 else -1.15), minf(1.0, dt * 4.5))
	elif auto:
		yaw = lerp_angle(yaw, f.holder.rotation.y, minf(1.0, dt * 2.0))
	cam_to = cam_to.lerp(at, minf(1.0, dt * 14.0)) if cam_to.distance_to(at) < 12.0 else at
	var b := Basis.from_euler(Vector3(pitch, yaw + PI, 0))
	var eye := cam_to + Vector3(0, up, 0) + b.x * side + b.z * back
	eye.y = maxf(eye.y, TrojanMap.height(Vector2(eye.x, eye.z)) + 0.5 if cam_to.y > 3.0 else 0.5)
	# never outside the castle's wall while he stands in it
	if TrojanMap.in_castle(Vector2(at.x, at.z)) >= 0:
		eye.x = signf(at.x) * clampf(absf(eye.x), TrojanMap.GATE_X + 1.3, 104.5) if absf(at.x) > TrojanMap.GATE_X + 1.3 else eye.x
		eye.z = clampf(eye.z, -15.6, 15.6)
	# and never through its wall from outside: with his back to a castle the camera comes up behind his shoulder
	var eye0 := cam_to + Vector3(0, up, 0)
	var free := TrojanMap.sight(eye0, eye)
	near_wall = free if free < near_wall else move_toward(near_wall, free, dt * 1.5)
	eye = eye0.lerp(eye, near_wall)
	cam.position = eye + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * shake * 0.4
	cam.basis = b
	# with his back to a castle the camera stands in its front wall: that wall hides nothing then
	for o: OccluderInstance3D in TrojanMap.fronts:
		o.visible = absf(cam.position.x - o.position.x) > 5.0

var near_wall := 1.0
var film: Array = []         # dev: [eye, look at]

# ---------------------------------------------------------------- the computer

func _foes(u: Dictionary) -> Array:
	return units.filter(func(o): return o["team"] != u["team"] and alive(o) and not safe(o) and cover.sees(u, o))

func _nearest(list: Array, p: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for o: Dictionary in list:
		var l := flat(o).distance_to(p)
		if l < bd:
			bd = l
			best = o
	return best

func _bot(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	if riding(u):
		return
	u["think"] = float(u["think"]) - dt
	if float(u["think"]) <= 0.0:
		u["think"] = rng.randf_range(0.35, 0.6)
		_plan(u)
	if moves.bot(u, dt) or kinds.bot(u, dt):
		return
	if u.get("mounting", false) and can_mount(u):
		_mount_tick(u, dt)
		return
	u["mount"] = 0.0
	var foe: Dictionary = u["foe"]
	if not foe.is_empty() and (not alive(foe) or safe(foe) or not cover.sees(u, foe)):
		u["foe"] = {}
		foe = {}
	f.guard = false
	if not foe.is_empty() and not f.cheer:
		var d := flat(u).distance_to(flat(foe))
		if u["spear"] != null or shooter(u):
			if d < (22.0 if u["spear"] != null else FAR * 0.8):
				f.face_to((foe["f"] as Fighter3D).holder.position, dt, 9.0)
				if float(u["cd"]) <= 0.0 and f.can_act():
					var nm := "strike"
					if f.energy >= Fighter3D.SKILL_COST and f.slot("skill1") != "":
						nm = "skill1"
					elif rng.randf() < 0.25:
						nm = "heavy"
					_strike(u, nm)
					u["cd"] = rng.randf_range(1.5, 2.6)
				if d < 30.0 or u["spear"] != null:
					# he shoots from where he stands, and steps aside now and then
					if float(u["y"]) < 3.0:
						var v := (flat(foe) - flat(u)).normalized().orthogonal() * float(u["strafe"])
						if d < 7.0:
							v = (flat(u) - flat(foe)).normalized()
						f.walk(Vector3(v.x, 0, v.y) * 0.7, dt, WALK * 0.7, true, false, (foe["f"] as Fighter3D).holder.position - f.holder.position)
					return
		elif not riding(foe) and not level(u, foe) and d < 20.0:
			_go(u, _way_to(u, foe), dt)        # no blow at the air under the stairs: round and up them
			return
		elif d < 3.4 + (1.4 if riding(foe) else 0.0):
			f.face_to((foe["f"] as Fighter3D).holder.position, dt, 9.0)
			var ff: Fighter3D = foe["f"]
			f.guard = ff.state == "attack" and ff.foe == f and int(u["i"]) % 2 == 0 and not u["bare"]
			# near enough for the blade first: a blow begun too far off holds him where he stands
			if float(u["cd"]) <= 0.0 and not f.guard and d < NEAR + (1.4 if riding(foe) else 0.0):
				var nm := "strike"
				if f.energy >= Fighter3D.SKILL_COST and rng.randf() < 0.6:
					nm = "skill1"
				elif rng.randf() < 0.28:
					nm = "heavy"
				if _strike(u, nm):
					u["cd"] = rng.randf_range(0.9, 1.8)
			if d > 2.3:
				_go(u, flat(foe), dt)
			else:
				f.walk(Vector3.ZERO, dt, 0.0)
			return
		elif d < 13.0 and not u.get("mounting", false):
			_go(u, flat(foe), dt)
			return
	_go(u, u["goal"], dt)

## Everything a bot wants, decided a couple of times a second.
func _plan(u: Dictionary) -> void:
	var t: int = u["team"]
	var p := flat(u)
	var h := horse.flat()
	var foes := _foes(u)
	u["mounting"] = false
	if rng.randf() < 0.2:
		u["strafe"] = -float(u["strafe"])
	if signs.obey(u):
		return
	var word := signs.word(t)
	var near := _nearest(foes, p)
	var ours: bool = not rider.is_empty() and rider["team"] == t
	var theirs: bool = not rider.is_empty() and rider["team"] != t
	u["road"] = u["road"] if riding(u) else ""
	moves.plan(u, foes)
	# a ready circle close by, when the skill is empty
	if (u["f"] as Fighter3D).energy < 50.0 and (near.is_empty() or flat(near).distance_to(p) > 9.0):
		for r: Vector2 in TrojanMap.RUNES:
			if rune_ready(r) and p.distance_to(r) < 24.0:
				u["goal"] = r
				u["foe"] = {}
				return
	if u["spear"] != null and not theirs:
		u["foe"] = near if not near.is_empty() and flat(near).distance_to(p) < 24.0 else {}
		u["goal"] = h
		return
	if theirs:
		if shooter(u) or u["spearman"] or u["spear"] != null:
			u["foe"] = rider if p.distance_to(h) < 60.0 or near.is_empty() or flat(near).distance_to(p) > 8.0 else near
			u["goal"] = _perch(u, h)
			return
		# a swordsman cannot reach the driver: one of them fetches a spear, the others cut the guard
		if int(u["i"]) % 2 == 1 or near.is_empty() or word == "driver":
			for r: Dictionary in map["racks"]:
				if int(r["left"]) > 0 and p.distance_to(r["at"]) < 30.0 and (r["at"] as Vector2).distance_to(h) < 48.0:
					u["goal"] = r["at"]
					u["foe"] = near if not near.is_empty() and flat(near).distance_to(p) < 4.0 else {}
					if not rack_near(u).is_empty():
						take_spear(u)
					return
		var guard := _nearest(foes.filter(func(o): return not riding(o)), h)
		u["foe"] = near if not near.is_empty() and not riding(near) and flat(near).distance_to(p) < 9.0 else guard
		u["goal"] = h + Vector2(TrojanMap.side_x(1 - t) * 5.0, (int(u["i"]) % 3 - 1) * 4.0)
		return
	if ours:
		var close: bool = not near.is_empty() and (flat(near).distance_to(h) < 20.0 or flat(near).distance_to(p) < 7.0)
		if word == "guard":
			close = not near.is_empty() and flat(near).distance_to(h) < 12.0
		u["foe"] = near if close else {}
		if shooter(u):
			u["goal"] = _perch(u, h)
		else:
			var a := float(int(u["i"]) % 5) * TAU / 5.0
			u["goal"] = h + Vector2(cos(a), sin(a)) * 6.0
		return
	# nobody drives: the nearest free hand rides, the others clear the way
	var hands := units.filter(func(o): return o["team"] == t and alive(o) and o["bot"] and not shooter(o) and o["spear"] == null)
	var mine := _nearest(hands, h)
	var chosen: bool = not mine.is_empty() and mine["f"] == u["f"]
	if chosen and word != "guard":
		var crowd := foes.filter(func(o): return flat(o).distance_to(h) < 7.0)
		if crowd.is_empty() or word == "ride" or float(u["hit_t"]) > 3.0:
			u["foe"] = {}
			u["goal"] = h + (p - h).normalized() * 3.6
			u["mounting"] = near_horse(u)
			return
	u["foe"] = near if not near.is_empty() and flat(near).distance_to(h) < 32.0 else {}
	var a2 := float(int(u["i"])) * 1.3
	u["goal"] = _perch(u, h) if shooter(u) else h + Vector2(cos(a2), sin(a2)) * 6.5

## Where a shooter wants to stand: a tower that sees the horse, or a little way off from it.
func _perch(u: Dictionary, h: Vector2) -> Vector2:
	var p := flat(u)
	if shooter(u):
		for i in TrojanMap.TOWERS.size():
			var c: Vector2 = TrojanMap.TOWERS[i]
			if not TrojanMap.down[i] and c.distance_to(h) < 36.0 and (signf(c.y) == (1.0 if int(u["i"]) % 2 == 0 else -1.0)) and p.distance_to(c) < 50.0:
				return c
	return h + (p - h).normalized() * (17.0 if shooter(u) else 9.0 if u["spear"] != null else 2.5)

## Walk to a place: out by the castle's gate, up by the ramp, round what stands in the way.
func _go(u: Dictionary, to: Vector2, dt: float) -> void:
	var f: Fighter3D = u["f"]
	var p := flat(u)
	var m := TrojanMap.side_x(u["team"])
	if TrojanMap.in_castle(p) == int(u["team"]) and TrojanMap.in_castle(to) < 0:
		to = Vector2(m * (TrojanMap.GATE_X - 4.0), 0) if absf(p.y) < TrojanMap.GATE_W - 1.0 else Vector2(m * (TrojanMap.GATE_X + 3.0), 0)
	var high := float(u["y"]) > 0.6
	if high and TrojanMap.height(to) > 0.3 and p.distance_to(to) < 12.0 and (absf(p.y - to.y) < 1.2 or TrojanMap.height(p) >= TrojanMap.TOP):
		high = false                # the same stairs: straight to him
	for i in TrojanMap.TOWERS.size():
		if TrojanMap.down[i]:
			continue
		var c: Vector2 = TrojanMap.TOWERS[i]
		var d := TrojanMap.ramp_dir(i)
		if to.distance_to(c) < 2.5:
			# up: first the foot of the stairs, then straight along them
			if not high and (absf(p.y - c.y) > 0.9 or (p - c).dot(d) < TrojanMap.TOP_R):
				to = TrojanMap.ramp_foot(i)
			else:
				to = c
		elif high and p.distance_to(c) < 13.0:
			to = Vector2(TrojanMap.ramp_foot(i).x, c.y) if absf(p.y - c.y) < 0.7 else Vector2(p.x, c.y)
	var v := to - p
	var l := v.length()
	if l < 0.7:
		f.walk(Vector3.ZERO, dt, 0.0)
		return
	v /= l
	# stuck behind something: slide along it for a moment
	u["stuck"] = maxf(0.0, float(u["stuck"]) - dt)
	var was: Vector2 = u.get("mark", p)
	u["mark_t"] = float(u.get("mark_t", 0.0)) + dt
	if float(u["mark_t"]) > 0.5:
		if was.distance_to(p) < 0.7 and f.can_act() and l > 1.5:
			u["stuck"] = rng.randf_range(0.5, 0.9)
			u["slide"] = 1.0 if rng.randf() < 0.5 else -1.0
		u["mark"] = p
		u["mark_t"] = 0.0
	if float(u["stuck"]) > 0.0 and not high:
		v = (v * 0.3 + v.orthogonal() * float(u["slide"])).normalized()
	elif not high:
		for c: Array in TrojanMap.blocks:
			var o: Vector2 = c[0] - p
			var k := o.dot(v)
			if k > 0.0 and k < 3.0 and absf(o.dot(v.orthogonal())) < float(c[1]) + 0.7:
				v = (v - v.orthogonal() * signf(o.dot(v.orthogonal()) + 0.001) * 0.9).normalized()
				break
	var run := l > 3.0
	var wet := 0.62 if TrojanMap.in_river(p) else 1.0
	f.walk(Vector3(v.x, 0, v.y), dt, (RUN * 0.92 if run else WALK) * wet * traits.pace(u), true, run)
