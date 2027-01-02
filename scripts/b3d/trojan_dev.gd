extends Node
## Dev tools of the Trojan Horse mode (-- --trojan ...):
##   rules    checks Yahya's rules one by one and quits (exit code 1 when one fails)
##   watch    the computer plays both sides to the end, prints what happened and quits
##   movie [sound]  a whole match with its sound (sound: nothing drawn, for a film made apart), to the end page (run with --write-movie out.avi --fixed-fps 15)
##   shots=DIR  takes the stills and quits
## Run headless and fast: godot --headless --fixed-fps 20 --path . res://tools/tools_3d.tscn -- --trojan auto watch

var t: Trojan3D
var opt := {}
var bad := 0
var said := 0.0

func _ready() -> void:
	if opt.has("movie") and opt.has("sound"):
		RenderingServer.render_loop_enabled = false     # only the sound is wanted; needs --fixed-fps
	if opt.has("rules"):
		_rules.call_deferred()
	elif opt.has("tour"):
		_tour.call_deferred()
	elif opt.has("film"):
		_film.call_deferred()
	elif opt.has("demo"):
		_demo.call_deferred()
	elif opt.has("hurt"):
		_hurt.call_deferred()
	elif opt.has("kinds"):
		_kinds.call_deferred()
	elif opt.has("ruins"):
		_ruins()
	elif opt.has("falls"):
		_falls.call_deferred()
	elif opt.has("edges"):
		_edges.call_deferred()
	elif opt.has("bushes"):
		_bushes.call_deferred()
	elif opt.has("moves"):
		_moves.call_deferred()
	elif opt.has("bumps"):
		_bumps.call_deferred()
	elif opt.has("rules3"):
		_rules3.call_deferred()
	elif opt.has("ults"):
		_ults.call_deferred()
	elif opt.has("parts"):
		_parts.call_deferred()
	elif opt.has("draws"):
		_draws.call_deferred()
	elif opt.has("shots"):
		_shots.call_deferred()

func _process(_dt: float) -> void:
	if opt.has("movie") and t.over_t > 5.0:
		print("END %s, %d s left, kills %s" % [t.over, t.clock, t.kills])
		get_tree().quit()
	if not opt.has("watch"):
		return
	if said - t.clock >= float(opt.get("every", "30")) or said == 0.0:
		said = t.clock
		var hp := []
		for u in t.units:
			hp.append("%s%d %dhp(%d,%d,%.0f)%s" % ["B" if u["team"] == 0 else "R", u["i"], (u["f"] as Fighter3D).hp, t.flat(u).x, t.flat(u).y, u["y"], "+" if not t.alive(u) else ("^" if t.riding(u) else "")])
		print("%4d s  horse %.0f,%.0f share %.2f rider %s  kills %s  | %s" % [t.clock, t.horse.position.x, t.horse.position.z, t.share(), t.rider.get("name", "-"), t.kills, " ".join(hp)])
	for u in t.units:
		var c := TrojanMap.in_castle(t.flat(u))
		if c >= 0 and c != int(u["team"]):
			print("BAD: an enemy inside the castle ", u["name"], t.flat(u))
			bad += 1
	if t.over != "":
		print("END %s: %s, %d s left, kills %s, bad %d" % [t.over, t.over_why, t.clock, t.kills, bad])
		get_tree().quit(1 if bad > 0 else 0)

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		bad += 1

func wait(sec: float) -> void:
	var left := sec
	while left > 0.0:
		await get_tree().process_frame
		left -= minf(get_process_delta_time(), 0.1)

func put(u: Dictionary, p: Vector2, y := 0.0) -> void:
	(u["f"] as Fighter3D).holder.position = Vector3(p.x, y, p.y)
	u["last"] = p
	u["y"] = y

## Everyone stands still; the test moves who it needs.
func quiet() -> void:
	for u in t.units:
		u["bot"] = false
	t.auto = true

func find(team: int, ok: Callable) -> Dictionary:
	for u in t.units:
		if u["team"] == team and ok.call(u):
			return u
	return {}

func _rules() -> void:
	quiet()
	await wait(0.5)
	var h := t.horse
	# the castle's gate
	var red := find(1, func(u): return not t.shooter(u) and not u["spearman"])
	var blue := t.me
	put(red, Vector2(-84, 0))
	for i in 60:
		(red["f"] as Fighter3D).walk(Vector3(-1, 0, 0), 0.05, 6.0)
		await get_tree().process_frame
	check("an enemy cannot walk through the castle's gate (x %.1f)" % t.flat(red).x, t.flat(red).x > -88.0)
	put(blue, Vector2(-84, 0))
	put(red, Vector2(-84, 3))
	await wait(1.0)
	check("the gate opens for its owner", t.gates[0] > 0.9)
	for i in 40:
		(red["f"] as Fighter3D).walk(Vector3(-1, 0, -0.2), 0.05, 6.0)
		await get_tree().process_frame
	check("an enemy cannot slip in by the open gate (x %.1f)" % t.flat(red).x, t.flat(red).x > -88.0)
	for i in 40:
		(blue["f"] as Fighter3D).walk(Vector3(-1, 0, 0), 0.05, 6.0)
		await get_tree().process_frame
	check("the owner walks in (x %.1f)" % t.flat(blue).x, t.flat(blue).x < -89.0)
	put(red, Vector2(-70, 30))
	put(blue, Vector2(-98, 5))
	await wait(1.5)
	check("the gate shuts behind him", t.gates[0] < 0.1)
	var all_out := true
	for i in 72:           # from every side
		var a := TAU * i / 72.0
		var p := TrojanMap.step(Vector2(-99, 0) + Vector2(cos(a), sin(a)) * 30.0, Vector2(-99, 0) + Vector2(cos(a), sin(a)) * 17.0, 0.0, 1)
		all_out = all_out and TrojanMap.in_castle(p) != 0
	check("no side of the castle lets an enemy in", all_out)
	# the horse
	h._place()
	check("nobody rides: the horse stands", h.flat().length() < 0.1 and t.rider.is_empty())
	put(red, Vector2(3.5, 0))
	for i in 70:
		t._mount_tick(red, 0.05)
		await get_tree().process_frame
	check("two seconds beside it and he rides", t.riding(red))
	var x0 := h.flat().x
	red["bot"] = true
	red["road"] = "J1"
	await wait(6.0)
	check("he drives toward his own castle (%.1f m)" % (h.flat().x - x0), h.flat().x > x0 + 3.0)
	# a sword cannot reach him, a spear can
	var hp0: float = (red["f"] as Fighter3D).hp
	put(blue, h.flat() + Vector2(0, 2.4))
	blue["spearman"] = false
	check("a sword finds no mark on the driver", t._mark(blue, 4.2).is_empty())
	(blue["f"] as Fighter3D).energy = 0
	t._strike(blue, "strike")
	await wait(1.4)
	check("and his blow takes nothing", (red["f"] as Fighter3D).hp == hp0)
	var spear := find(0, func(u): return u["spearman"])
	put(spear, h.flat() + Vector2(0, 2.4))
	check("a spearman can", not t._mark(spear, 4.2).is_empty())
	t._strike(spear, "strike")
	await wait(1.4)
	check("a spear blow hurts the driver (%.0f to %.0f)" % [hp0, (red["f"] as Fighter3D).hp], (red["f"] as Fighter3D).hp < hp0)
	var bow := find(0, func(u): return t.shooter(u))
	hp0 = (red["f"] as Fighter3D).hp
	put(bow, h.flat() + Vector2(-2, 14))
	bow["foe"] = red
	bow["bot"] = true
	bow["cd"] = 99.0
	bow["think"] = 99.0
	(bow["f"] as Fighter3D).holder.rotation.y = PI
	for i in 8:             # his hand shakes: some miss
		t._strike(bow, "strike")
		await wait(1.6)
		if (red["f"] as Fighter3D).hp < hp0:
			break
	check("arrows hurt the driver (%.0f to %.0f)" % [hp0, (red["f"] as Fighter3D).hp], (red["f"] as Fighter3D).hp < hp0)
	bow["bot"] = false
	(red["f"] as Fighter3D).take(999.0, spear["f"])
	await wait(0.2)
	var where := h.flat()
	check("the driver falls and the seat is free", t.rider.is_empty() and not t.alive(red))
	var body := t.flat(red)
	await wait(5.0)
	check("the horse stands where he fell", h.flat().distance_to(where) < 0.05)
	check("his body lies on the field", t.flat(red).distance_to(body) < 1.0 and (red["f"] as Fighter3D).holder.visible and not t.alive(red))
	await wait(5.5)
	check("he is back inside his castle", t.alive(red) and TrojanMap.in_castle(t.flat(red)) == 1)
	var hp1: float = (red["f"] as Fighter3D).hp
	check("with full health", hp1 == (red["f"] as Fighter3D).max_hp)
	# the fork
	for w: String in ["N", "S", "J0"]:
		h.key = "C>J0"
		h.d = 0.0
		h.pick = w
		for i in 100:
			h.drive(0, 1.0, 0.1)
		check("the fork: the %s road" % w, h.key == "C>" + w)
		var n := 0
		while n < 3000 and h.flat().x > -92.0:
			h.drive(0, 1.0, 0.1)
			n += 1
		check("and it ends at his castle after %d s" % (n / 10 + 10), h.flat().x <= -92.0)
		t.over = ""
	h.key = "C>J0"
	h.d = 20.0
	h._place()
	var b0 := h.flat().x
	for i in 50:
		h.drive(0, -1.0, 0.1)
	check("stick down: it goes back, slower (%.1f m in 5 s)" % (h.flat().x - b0), h.flat().x > b0 + 1.0 and h.flat().x < b0 + 2.6)
	# a captured horse on a side road still goes to the right castle, for both
	for team in 2:
		for k: String in ["N>J0", "S>J1", "C>N", "C>S", "J0>H0", "J1>H1", "N>J1", "S>J0"]:
			h.key = k
			h.d = 9.0
			h._place()
			var n := 0
			while n < 5000 and h.flat().x * TrojanMap.side_x(team) < 92.0:
				h.drive(team, 1.0, 0.1)
				n += 1
			if n >= 5000:
				check("from %s to castle %d" % [k, team], false)
	check("from every road, both sides get home", true)
	# the bends: no jerk in the turning, on any road, at 30 frames a second
	for w: String in ["N", "S", "J0"]:
		h.key = "C>J0"
		h.d = 0.0
		h._place()
		h.rotation.y = -PI * 0.5
		h.turn = 0.0
		var worst := 0.0
		var off := 0.0
		var steps := 0
		var v0 := 0.0
		while not (h.key == "J0>H0" and h.d > 20.0) and steps < 9000:
			h.pick = w
			var r0 := h.rotation.y
			h.drive(0, 1.0, 1.0 / 30.0)
			var v1 := wrapf(h.rotation.y - r0, -PI, PI) * 30.0
			worst = maxf(worst, absf(v1 - v0))
			v0 = v1
			off = maxf(off, h.flat().distance_to(TrojanMap.at(TrojanMap.roads[h.key], h.d)))
			steps += 1
		check("smooth bends by %s (turn changes %.3f a frame at most, %.2f m off the road, %.0f s)" % [w, worst, off, steps / 30.0], worst < 0.08 and off < 0.9 and steps < 9000)
	h.key = "C>J0"
	h.d = 0.0
	h._place()
	h.rotation.y = PI
	t.live = true
	await _new_rules(blue, red)
	# circles
	var f: Fighter3D = blue["f"]
	f.energy = 0
	put(blue, TrojanMap.RUNES[0])
	check("no circle before its time", not t.rune_ready(TrojanMap.RUNES[0]))
	t.rune_next = 0.05
	await wait(3.6)
	check("the circle fills the skill (%d)" % f.energy, f.energy > 95.0)
	check("and goes out", not t.rune_ready(TrojanMap.RUNES[0]) and t.rune_ready(TrojanMap.RUNES[1]))
	# spear rack
	put(blue, TrojanMap.RACKS[5] + Vector2(1.8, 0))
	t.take_spear(blue)
	check("he takes a spear", blue["spear"] != null)
	t._strike(blue, "strike")
	await wait(1.6)
	check("and throws it once", blue["spear"] == null and t.shots.size() >= 1)
	# towers
	check("a tower is climbed by its stairs only", TrojanMap.step(Vector2(-43, -11.6), Vector2(-43, -12.4), 0.0, 0) == Vector2(-43, -11.6))
	var c: Vector2 = TrojanMap.ramp_foot(0)
	put(blue, c)
	blue["y"] = 0.0
	for i in 90:
		t._go(blue, TrojanMap.TOWERS[0], 0.05)
		await get_tree().process_frame
	check("up the stairs (%.1f m)" % blue["y"], float(blue["y"]) > 4.6)
	# ranks
	check("King +10% attack for him alone", is_equal_approx(t.units[0]["power"], 1.1) and is_equal_approx(t.units[t.size - 1]["power"], 1.0))
	if t.size > 1:
		check("Queen +10% health", is_equal_approx((t.units[1]["f"] as Fighter3D).max_hp, Fighter3D.MAX_HP * 1.1))
	# the player's own fingers: hold RIDE, lean the stick, get down
	for u in t.units:
		put(u, Vector2(60, 50))
	t.auto = false
	t.hud.size = Vector2(960, 540)
	put(blue, Vector2(0, 3.4))
	h.key = "C>J0"
	h.d = 0.0
	h._place()
	await wait(0.2)
	check("the RIDE button shows beside the horse", t.hud.buttons().has("ride"))
	touch(0, (t.hud.buttons()["ride"] as Rect2).get_center(), true)
	await wait(2.4)
	touch(0, Vector2.ZERO, false)
	check("holding it two seconds seats him", t.riding(blue))
	for w: Array in [["N", Vector2(0, -36)], ["S", Vector2(0, 36)], ["J0", Vector2(-74, 0)]]:
		h.key = "C>J0"
		h.d = 0.0
		h.pick = ""
		h._place()
		h.rotation.y = -PI * 0.5
		t.yaw = -PI * 0.5
		await wait(0.1)
		# facing his castle in the west: north is on his right, south on his left
		var lean: Vector2 = {"N": Vector2(60, -8), "S": Vector2(-60, -8), "J0": Vector2(0, -60)}[w[0]]
		touch(1, Vector2(150, 400), true)
		drag(1, Vector2(150, 400) + lean, lean)
		await wait(1.0)
		touch(1, Vector2.ZERO, false)
		check("leaning the stick picks the %s road" % w[0], h.key == "C>" + w[0])
	touch(2, (t.hud.buttons()["ride"] as Rect2).get_center(), true)
	touch(2, Vector2.ZERO, false)
	await wait(0.1)
	check("GET DOWN frees the horse", t.rider.is_empty())
	t.auto = true
	# time
	h.key = "C>J1"
	h.d = 12.0
	h._place()
	t.clock = 0.05
	await wait(0.3)
	check("time out: the nearer castle wins", t.over == "DEFEAT")
	print("rules: %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## The rules of Jan 2 2027: the ring round the cart, the escort, the half-way lines, the bars.
func _new_rules(blue: Dictionary, red: Dictionary) -> void:
	var h := t.horse
	h.key = "C>J0"
	h.d = 0.0
	h._place()
	h.rotation.y = 0.4
	h.moving = 0.0
	var least := 9.0
	for i in 24:
		var a := i * TAU / 24
		var from := h.flat() + Vector2(cos(a), sin(a)) * 9.0
		put(blue, from)
		var f: Fighter3D = blue["f"]
		for k in 40:                       # he walks, leaps and lunges straight at it
			var go := (h.flat() - t.flat(blue)).normalized() * 0.45
			f.holder.position += Vector3(go.x, 0, go.y)
			if i % 3 == 0:
				blue["y"] = 1.6
			t._settle(blue, 0.02)
			f.holder.position += Vector3(go.x, 0, go.y)
			t._off_cart(blue)
			least = minf(least, TrojanCart.gap(t.flat(blue), h.flat(), h.rotation.y))
	check("nobody steps into the cart's ring (nearest %.2f m)" % least, least > TrojanCart.WIDE - 0.02)
	put(blue, h.flat() + Vector2(0.5, 0.2))
	(blue["f"] as Fighter3D).holder.position.y = 0.0
	await wait(0.2)
	check("put inside it he is set outside (%.2f m)" % TrojanCart.gap(t.flat(blue), h.flat(), h.rotation.y), TrojanCart.gap(t.flat(blue), h.flat(), h.rotation.y) > TrojanCart.WIDE - 0.1)
	# the escort
	h.rotation.y = -PI * 0.5
	for u in t.units:
		put(u, Vector2(-94 if u["team"] == 0 else 94, (u["i"] - 2) * 2.0))
	t.rider = blue
	blue["road"] = "J0"
	blue["bot"] = true
	await wait(4.0)
	var d0 := h.d
	await wait(4.0)
	var alone := h.d - d0
	var n := 0
	for u in t.units:
		if u["team"] == 0 and not t.riding(u) and n < 3:
			n += 1
			u["n_"] = n
	var go := 0.0
	while go < 8.0:
		for u in t.units:
			if u.has("n_"):
				put(u, h.flat() + Vector2(float(u["n_"]) * 2.0 - 4.0, 4.5))
		if go < 4.0:
			d0 = h.d
		await get_tree().process_frame
		go += get_process_delta_time()
	check("three beside the cart push it on (%.2f m in 4 s alone, %.2f m with them, %d counted)" % [alone, h.d - d0, t.guards], h.d - d0 > alone * 1.18 and h.d - d0 < alone * 1.3 and t.guards == 3)
	for u in t.units:
		if u.has("n_"):
			put(u, Vector2(-94, (u["i"] - 2) * 2.0))
			u.erase("n_")
	# the half-way line
	var hold := t.hold
	h.key = "C>J0"
	var l := TrojanMap.length(TrojanMap.roads[h.key])
	while TrojanMap.to_home(h.key, h.d, 0) > hold.half[0] + 1.5:
		h.d += 0.5
	h.d = minf(h.d, l)
	h._place()
	check("the line is open before the horse is through", hold.left[0] == 0.0)
	await wait(3.5)
	check("through the posts: the road shuts behind it (%.0f s)" % hold.left[0], hold.left[0] > 20.0)
	t._dismount()
	put(blue, Vector2(-94, 0))
	t.rider = red
	red["road"] = "J1"
	red["bot"] = true
	var far := 0.0
	while hold.left[0] > 0.2:
		await get_tree().process_frame
		far = maxf(far, TrojanMap.to_home(h.key, h.d, 0))
	check("the enemy cannot drive it back over the line (%.1f of %.1f m)" % [far, hold.half[0]], far < hold.half[0] + 0.2)
	await wait(4.0)
	check("and when the time is out he can (%.1f m)" % TrojanMap.to_home(h.key, h.d, 0), TrojanMap.to_home(h.key, h.d, 0) > hold.half[0] + 1.0)
	t._dismount()
	red["bot"] = false
	blue["bot"] = false
	h.key = "C>J0"
	h.d = 0.0
	h._place()
	h.rotation.y = PI
	h.moving = 0.0
	t.rune_next = Trojan3D.RUNE_FIRST
	for r: Dictionary in t.map["runes"]:
		(r["lit"] as Node3D).visible = false

func touch(id: int, p: Vector2, on: bool) -> void:
	t.hud._finger(id, p, on)

func drag(id: int, p: Vector2, rel: Vector2) -> void:
	t.hud._drag(id, p, rel)

func snap(nm: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opt["shots"], nm])
	print("shot ", nm)

func _shots() -> void:
	quiet()
	await wait(0.3)
	var only: String = opt.get("only", "")
	var h := t.horse
	if only == "moves":
		await _shots_moves()
		get_tree().quit()
		return
	if only == "hurt":
		await _shots_hurt()
		return
	if only == "weight":
		await _shots_weight()
		get_tree().quit()
		return
	if only in ["", "wide"]:
		t.hud.visible = false
		t.film = [Vector3(0, 34, 62), Vector3(0, 0, -6)]
		await snap("wide")
		t.film = [Vector3(0, 92, 44), Vector3(0, 0, 3)]
		await snap("top")
		t.film = [Vector3(0, 7, 62), Vector3(0, 0, 42)]
		await snap("south")
		t.film = [Vector3(-7.5, 3.0, 9.5), Vector3(0, 3.4, 0)]
		await snap("horse")
		t.film = [Vector3(-60, 7, 15), Vector3(-90, 5, 0)]
		await snap("castle")
		t.film = [Vector3(64, 7, 14), Vector3(92, 5.5, 0)]
		await snap("red")
		t.film = [Vector3(90.5, 5.5, 13), Vector3(103, 3.5, -4)]
		await snap("yard")
		t.film = [Vector3(0, 4.5, 21), Vector3(24, 0.5, 29)]
		await snap("stream")
		t.film = [Vector3(-28, 7, -2), Vector3(-43, 4.2, -15)]
		await snap("tower")
		t.film = []
		t.hud.visible = true
	if only in ["", "ride"]:
		put(t.me, Vector2(-3, 0))
		t.rider = t.me
		t._seat(t.me["f"], true)
		h.rotation.y = -PI * 0.5
		t.yaw = -PI * 0.5
		t.pitch = -0.22
		var i := 0
		for u in t.units:
			if u["f"] != t.me["f"]:
				put(u, Vector2(-7 - i * 2.2, (-1 if i % 2 == 0 else 1) * (4.5 + i % 3)))
				(u["f"] as Fighter3D).holder.rotation.y = PI * 0.5 * (-1 if u["team"] == 0 else 1)
				i += 1
		t.feed = [["Layla  >  Kenji", 0, 5.0], ["You ride the horse", 0, 5.0]]
		await wait(0.3)
		await snap("ride")
		t.hud.visible = false
		t.film = [h.position + Vector3(4.5, 6.6, 5.6), h.position + Vector3(-0.6, 4.6, 0)]
		await snap("seat")
		t.film = []
		t.hud.visible = true
		t.rider = {}
		t._seat(t.me["f"], false)
	if only in ["", "field"]:
		put(t.me, Vector2(-14, -4))
		t.yaw = PI * 0.5 - 0.15
		t.pitch = -0.12
		(t.me["f"] as Fighter3D).holder.rotation.y = PI * 0.5
		var i := 0
		for u in t.units:
			if u["f"] != t.me["f"]:
				put(u, Vector2(-10 + i * 1.6, (-1 if i % 2 == 0 else 1) * (2.5 + i * 0.5)))
				(u["f"] as Fighter3D).holder.rotation.y = PI * 0.5 * (1 if u["team"] == 0 else -1)
				i += 1
		for r: Dictionary in t.map["runes"]:
			(r["lit"] as Node3D).visible = true
		await wait(0.3)
		await snap("field")
		put(t.me, TrojanMap.RUNES[2] + Vector2(-4, 0))
		await wait(0.2)
		await snap("circle")
	if only == "new":
		await _new_shots(h)
	if only == "life":
		for u in t.units:
			if u["f"] != t.me["f"]:
				put(u, Vector2(-94 if u["team"] == 0 else 94, (u["i"] - 2) * 2.0))
		t.hud.visible = false
		put(t.me, Vector2(-94, 0))
		var l := t.life
		var s: Vector2 = l.sheep[0]["at"]
		t.film = [Vector3(s.x - 5.5, 2.2, s.y + 4.0), Vector3(s.x, 0.8, s.y - 1)]
		await wait(1.5)
		await snap("sheep")
		var b: Vector3 = l.birds[0]["at"]
		t.film = [b + Vector3(3.6, 1.4, 3.0), b + Vector3(0, 0.3, 0)]
		await wait(0.3)
		await snap("doves")
		l._scare(0)
		await wait(0.9)
		t.film = [b + Vector3(6, 1.6, 6), (l.birds[0]["at"] as Vector3) + Vector3(0, 0, 0)]
		await wait(0.1)
		await snap("fly")
		var q: Vector3 = (t.hold.rows[0][2] as Node3D).position
		t.hold.left[0] = 30.0
		t.film = [Vector3(q.x + 10, 4.4, q.z + 8), Vector3(q.x, 1.4, q.z)]
		await wait(1.5)
		await snap("posts")
		t.film = [Vector3(-70, 4.2, 9), Vector3(-88, 7.5, 1)]
		await wait(0.2)
		await snap("gate")
		t.film = [Vector3(-30, 9, -20), Vector3(-18, 9, -90)]
		await wait(0.2)
		await snap("sea")
		# the cart on its way, with people pressing round it
		h.key = "C>J0"
		h.d = 2.0
		h.rotation.y = -PI * 0.5
		t.rider = t.me
		t._seat(t.me["f"], true)
		t.me["bot"] = true
		t.me["road"] = "J0"
		t.film = [Vector3(-3, 3.4, 9.5), Vector3(-6, 1.4, 0)]
		await wait(7.0)
		for u in t.units:
			if u["f"] != t.me["f"]:
				put(u, h.flat() + Vector2(-3.0 + u["i"] * 1.9, 3.2 if u["team"] == 0 else -3.2))
				(u["f"] as Fighter3D).holder.rotation.y = PI if u["team"] == 0 else 0.0
		for k in 20:
			for u in t.units:
				if u["f"] != t.me["f"]:
					(u["f"] as Fighter3D).holder.position.z -= 0.05 * signf((u["f"] as Fighter3D).holder.position.z - h.position.z)
			t.film = [h.position + Vector3(6.5, 3.6, 7.5), h.position + Vector3(0, 1.0, 0)]
			await get_tree().process_frame
		await snap("ring")
		for u in t.units:
			if u["f"] != t.me["f"]:
				put(u, Vector2(-94 if u["team"] == 0 else 94, (u["i"] - 2) * 2.0))
		await wait(4.0)
		t.film = [h.position + Vector3(8.5, 2.6, 3.0), h.position + Vector3(2.5, 0.1, 0)]
		await wait(0.2)
		await snap("marks")
	get_tree().quit()

## film=DIR from=40 to=70: frames of a match the computer plays, 15 a second (run with --fixed-fps 15).
func _film() -> void:
	if opt.has("clock"):
		t.clock = float(opt["clock"])
	if opt.has("rage"):
		for u in t.units:
			(u["f"] as Fighter3D).rage = float(opt["rage"]) + 6.0 * int(u["i"])
	var a := float(opt.get("from", "20"))
	var b := float(opt.get("to", "45"))
	RenderingServer.render_loop_enabled = false     # needs --fixed-fps; nothing is drawn before the film
	while Trojan3D.MATCH - t.clock < a:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	var n := 0
	while (Trojan3D.MATCH - t.clock < b and t.over == "") or (b > Trojan3D.MATCH and t.over != "" and t.over_t < 5.0):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [opt["film"], n], 0.9)
		n += 1
		await get_tree().process_frame
	print("film ", n)
	get_tree().quit()


## tour=DIR road=S: the camera follows the horse home along one road, about five times as fast.
func _tour() -> void:
	quiet()
	await wait(0.3)
	t.hud.visible = false
	var h := t.horse
	for u in t.units:
		if u["f"] != t.me["f"]:
			put(u, Vector2(-98 + int(u["i"]) * 2, 12) * Vector2(1 if u["team"] == 0 else -1, 1))
	t.rider = t.me
	t._seat(t.me["f"], true)
	var n := 0
	var eye := Vector3(6, 11, 15)
	var road: String = opt.get("road", "S")
	while n < 900 and not h.key.ends_with("H0") or h.d < 22.0:
		h.pick = road
		if h.drive(0, 1.0, 0.22) == 0.0 and n > 5:
			break
		var want := h.position - h.basis.z * 13.0 + Vector3(0, 11.5, 0)
		eye = eye.lerp(want, 0.045)
		t.film = [eye, h.position + Vector3(0, 2.5, 0) + h.basis.z * 5.0]
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [opt["tour"], n], 0.9)
		n += 1
		await get_tree().process_frame
	print("tour ", n, " ", h.key)
	get_tree().quit()

## What the phone has to draw from eight places: draw calls, objects and triangles, the sun's shadow apart.
func _draws() -> void:
	quiet()
	t.live = false
	for i in t.units.size():
		var u := t.units[i]
		put(u, Vector2((i % 6) * 2.6 - 7.0, 9.0 + (i / 6) * 2.4))
	t.cart.visible = true
	var id := t.vp.get_viewport_rid()
	var views := {"gate": [Vector3(-80, 2.6, 0), Vector3(0, 1.5, 0)], "courtyard": [Vector3(-103, 3.0, 2), Vector3(-90, 1.5, 0)], "courtyard side": [Vector3(-95, 2.6, -12), Vector3(-92, 1.5, 12)], "middle": [Vector3(14, 3.0, 22), Vector3(0, 1.5, 0)],
		"tower": [Vector3(-45, 7.3, -16), Vector3(0, 1.0, 4)], "to the castle": [Vector3(60, 3.0, 4), Vector3(95, 3.0, 0)], "behind the castle": [Vector3(60, 3.0, -46), Vector3(100, 3, -12)], "long road": [Vector3(-46, 3.0, 42), Vector3(30, 1.0, 30)]}
	var sum := [0, 0, 0, 0]
	for nm: String in views:
		t.film = views[nm]
		for i in 6:
			await RenderingServer.frame_post_draw
		var g := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(id, kind, what)
		var r := [g.call(0, 2), g.call(1, 2), g.call(0, 0), g.call(0, 1)]
		for i in 4:
			sum[i] += r[i]
		print("DRAWS %-18s draw calls %4d + shadow %4d   objects %4d   triangles %7d" % [nm, r[0], r[1], r[2], r[3]])
	print("DRAWS %-18s draw calls %4d + shadow %4d   objects %4d   triangles %7d" % ["AVERAGE", sum[0] / 8, sum[1] / 8, sum[2] / 8, sum[3] / 8])
	get_tree().quit()

func _ticks(sec: float, each := Callable()) -> void:
	var left := sec
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		if each.is_valid():
			each.call()

## The third pass: stairs, signals, the last two minutes, what is looked through, the best three.
func _rules3() -> void:
	quiet()
	var blue := find(0, func(u): return not t.shooter(u) and not u["spearman"])
	var red := find(1, func(u): return not t.shooter(u) and not u["spearman"])
	var tower: Vector2 = TrojanMap.TOWERS[1]
	var dir := TrojanMap.ramp_dir(1)
	# one on the stairs, one beside them on the ground: no blow passes
	var on := tower + dir * (TrojanMap.TOP_R + 2.4)
	put(red, on, TrojanMap.height(on))
	put(blue, on + Vector2(0, 2.0), 0.0)
	await wait(0.3)
	check("from under the stairs there is no mark above (%.1f m higher)" % (float(red["y"]) - float(blue["y"])), t._mark(blue, 4.2).is_empty() and t._mark(red, 4.2).is_empty())
	var rf: Fighter3D = red["f"]
	var bf: Fighter3D = blue["f"]
	var air := [0]
	var hp := rf.hp
	blue["bot"] = true
	await _ticks(14.0, func():
		blue["think"] = 9.0
		blue["foe"] = red
		blue["goal"] = t.flat(red)
		red["f"].holder.position.x = on.x
		red["f"].holder.position.z = on.y
		red["last"] = on
		bf.rage = 0.0
		rf.hp = maxf(rf.hp, 80.0)         # he is needed alive for the next check
		if bf.state == "attack" and not t.level(blue, red):
			air[0] += 1)
	check("below him he strikes no blow at the air (%d frames)" % air[0], air[0] == 0)
	check("he goes round and up the stairs (%.1f m high) and reaches him (%.0f to %.0f)" % [blue["y"], hp, rf.hp], rf.hp < hp)
	blue["bot"] = false
	# two on the same stairs
	put(blue, on + dir * 2.6, TrojanMap.height(on + dir * 2.6))
	put(red, on, TrojanMap.height(on))
	check("on the same stairs they reach one another", t.level(blue, red) and not t._mark(blue, 7.0).is_empty())
	# looked through: the tower between the lens and the hero
	var tm: MeshInstance3D = null
	for m: MeshInstance3D in t.fader.get_parent().world.find_children("tower_*", "MeshInstance3D", true, false):
		if m.get_aabb().has_point(Vector3(tower.x, 2, tower.y)):
			tm = m
	check("the tower stands by itself", tm != null)
	put(t.me, tower + Vector2(-1.6, 6.6))
	t.yaw = 0.0
	(t.me["f"] as Fighter3D).holder.rotation.y = 0.0
	t.cam_to = (t.me["f"] as Fighter3D).holder.position
	var most := 0.0
	await _ticks(1.2)
	most = float(t.fader.clear.get(tm, 0.0))
	check("between the lens and him it is seen through (%.2f)" % most, absf(most - OcclusionFader.SEEN_THROUGH) < 0.01)
	t.yaw = PI
	(t.me["f"] as Fighter3D).holder.rotation.y = PI
	await _ticks(0.12)
	check("it does not come back at once (%.2f)" % float(t.fader.clear.get(tm, 0.0)), float(t.fader.clear.get(tm, 0.0)) > 0.7)
	await _ticks(1.0)
	check("and then it is whole again, in its own material", not t.fader.clear.has(tm) and (tm.get_active_material(0) as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	# signals
	for u in t.units:
		put(u, Vector2(-94 if u["team"] == 0 else 94, (u["i"] - 2) * 2.0))
	var kinds := func(p: Vector2) -> Array: return t.signs.offers(p, 0).map(func(o): return o[0])
	check("the map offers what suits the place", "tower" in kinds.call(tower + Vector2(2, 1)) and "circle" in kinds.call(TrojanMap.RUNES[0]) and "rack" in kinds.call(TrojanMap.RACKS[4]) and "ride" in kinds.call(t.horse.flat()) and "home" in kinds.call(Vector2(-84, 2)) and "gather" in kinds.call(Vector2(-30, 30)))
	check("a road too, by its name", "road" in kinds.call(TrojanMap.at(TrojanMap.roads["C>N"], 14.0)) and t.signs.way_at(TrojanMap.at(TrojanMap.roads["C>N"], 14.0)) == "N")
	for u in t.units:
		u["bot"] = u != t.me and u["team"] == 0
		u["foe"] = {}
	check("a signal is sent", t.signs.send(t.me, "gather", Vector2(-70, 8)))
	check("not two in one breath", not t.signs.send(t.me, "gather", Vector2(-70, 9)))
	var who: Array = t.signs.marks[0]["who"]
	await _ticks(9.0)
	check("those who were called come (%d)" % who.size(), who.size() > 0 and who.all(func(w): return t.flat(w).distance_to(Vector2(-70, 8)) < 6.0))
	await wait(1.3)
	t.signs.send(t.me, "ride")
	check("one sign at a time from each", (await _one_mark()) and t.signs.word(0) == "ride" and t.signs.word(1) == "")
	t.signs.roads[0] = "N"
	t.rider = {}
	var far := find(0, func(u): return u != t.me and not t.shooter(u))
	put(far, t.horse.flat() + Vector2(0, 4.0))
	await _ticks(5.0)
	check("the driver takes the road that was asked for (%s)" % (t.rider.get("road", "-")), not t.rider.is_empty() and t.rider["road"] == "N")
	# the large map by touch
	t._press("map")
	await wait(0.1)
	var r: Rect2 = t.hud._wide()
	var c: Vector2 = t.hud._on_map(r, tower)
	touch(5, c, true)
	touch(5, c, false)
	check("a touch on the large map offers signals (%s)" % str(t.hud.offers.map(func(o): return o[0])), t.hud.offers.size() > 0 and t.hud.offers[0][0] == "tower")
	await wait(1.3)
	var b: Rect2 = t.hud.buttons()["offer0"]
	touch(6, b.get_center(), true)
	touch(6, b.get_center(), false)
	check("choosing one sends it and shuts the map", not t.hud.wide and t.signs.marks.any(func(m): return m["kind"] == "tower" and m["u"] == t.me))
	# the last two minutes
	check("before them no drums", t.dusk.k == 0.0 and t.wait_time() < Trojan3D.RESPAWN_LAST)
	t.clock = 121.0
	await _ticks(TrojanDusk.FADE + 2.0)
	check("the dusk falls (%.2f), %d fires, the fallen wait %.0f s" % [t.dusk.k, t.dusk.spots.size(), t.wait_time()], t.dusk.k == 1.0 and t.wait_time() == Trojan3D.RESPAWN_LAST and t.dusk.spots.size() >= 12)
	check("no fire stands in a road", t.dusk.spots.all(func(p): return TrojanMap.near_road(p) > 4.3))
	# the best three
	t.units[1]["drive"] = 40.0
	t.units[2]["beside"] = 75.0
	t.units[6]["shot"] = 120.0
	for u in t.units:
		if u != t.units[6]:
			u["shot"] = 0.0
	t.finish(0, "test")
	await _ticks(1.5)
	var best: Array = t.hud.stage.best
	check("the best three: %s" % str(best.map(func(x): return [x["title"], x["u"].get("name", "-"), x["says"]])), best[1]["u"] == t.units[2] and best[2]["u"] == t.units[6])
	print("%d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

func _one_mark() -> bool:
	await _ticks(0.1)
	return t.signs.marks.size() == 1

## Every commander's ultimate in this field: it hurts those outside, never one in his castle, nor
## the driver unless a spearman or a shooter calls it. `ults=3/0`: only each third, from the first.
func _ults() -> void:
	quiet()
	var ids: Array = (load("res://scripts/b3d/battle3d.gd").ULTS as Dictionary).keys().filter(func(id): return TrojanUlt.has(id) and id in Char3D.ids())
	var part := String(opt["ults"]).split("/") if "/" in String(opt["ults"]) else PackedStringArray(["1", "0"])
	t.live = true
	var u := t.units[0]
	for n in ids.size():
		if n % int(part[0]) != int(part[1]):
			continue
		var id: String = ids[n]
		var old: Fighter3D = u["f"]
		t.ult.runs.clear()
		t.ult.spared.clear()
		t.ult.push.clear()
		old.holder.queue_free()
		var f := Fighter3D.new(id, t.world, Vector3(-20, 0, 2), PI * 0.5)
		f.rage_k = TrojanUlt.FILL
		f.on_blow = t._blow
		f.on_shoot = t._shoot.bind(u)
		f.on_swing = t._swing.bind(u)
		u["f"] = f
		u["spearman"] = id in Trojan3D.SPEARMEN
		t.rider = {}
		put(u, Vector2(-20, 2))
		var reds := t.units.filter(func(o): return o["team"] == 1)
		for i in reds.size():
			var o: Dictionary = reds[i]
			(o["f"] as Fighter3D).reset(Vector3.ZERO, -PI * 0.5)
			(o["f"] as Fighter3D).max_hp = 2000.0
			(o["f"] as Fighter3D).hp = 2000.0
			put(o, [Vector2(-14, 2), Vector2(-13.4, 3.6), Vector2(95, 4), Vector2(95, -4), Vector2(-9, 9)][i % 5])
		f.rage = Fighter3D.MAX_RAGE
		t.auto = true
		var was := t.ult.casts
		await _ticks(13.0, func():
			f.rage = 0.0 if t.ult.casts > was else 100.0
			for o in reds:          # sixteen arrows fill the struck man's rage too: here only the hero answers
				(o["f"] as Fighter3D).rage = 0.0)
		t.auto = false
		var hurt := reds.map(func(o): return 2000.0 - (o["f"] as Fighter3D).hp)
		check("%-20s cast %d, took %s" % [id, t.ult.casts - was, str(hurt.map(func(h): return roundi(h)))], t.ult.casts == was + 1 and hurt[0] > 1.0 and hurt[2] == 0.0 and hurt[3] == 0.0)
	print("%d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## Which things cost the draw calls: one fighter's parts, and the middle view without this and that.
func _parts() -> void:
	quiet()
	t.live = false
	for i in t.units.size():
		put(t.units[i], Vector2((i % 6) * 2.6 - 7.0, 9.0 + (i / 6) * 2.4))
	t.film = [Vector3(14, 3.0, 22), Vector3(0, 1.5, 0)]
	var id := t.vp.get_viewport_rid()
	var count := func() -> int:
		for i in 4:
			await RenderingServer.frame_post_draw
		return RenderingServer.viewport_get_render_info(id, 0, 2)
	var all: int = await count.call()
	print("PARTS all ", all)
	for u: Dictionary in t.units.slice(0, 11):
		var n := []
		for m: GeometryInstance3D in (u["f"] as Fighter3D).holder.find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree():
				n.append("%s%s" % [m.name, "" if m.cast_shadow == 0 else "*"])
		print("PARTS %s %d: %s" % [u["f"].id, n.size(), ", ".join(n).left(300)])
	var hide := func(nm: String, l: Array) -> void:
		for x: Node3D in l:
			x.visible = false
		print("PARTS without %-10s %d" % [nm, all - (await count.call())])
		for x: Node3D in l:
			x.visible = true
	await hide.call("fighters", t.units.map(func(u): return u["f"].holder))
	await hide.call("grass", t.world.find_children("*", "MultiMeshInstance3D", true, false).filter(func(x): return not t.life.is_ancestor_of(x)))
	await hide.call("life", [t.life])
	await hide.call("dusk", [t.dusk])
	await hide.call("hold", [t.hold])
	await hide.call("horse", [t.horse])
	await hide.call("runes", t.map["runes"].map(func(r): return r["node"]))
	await hide.call("racks", t.map["racks"].map(func(r): return r["node"]))
	var sun: DirectionalLight3D = t.world.get_meta("sun")
	sun.shadow_enabled = false
	print("PARTS without the shadows %d" % (all - (await count.call())))
	get_tree().quit()

## Stills of the third pass: dusk, the large map, signals, an ultimate, the tower seen through, the end.
func _new_shots(h: TrojanHorse) -> void:
	var i := 0
	for u in t.units:
		if u["f"] != t.me["f"]:
			put(u, Vector2(-9 + i * 2.0, (-1 if i % 2 == 0 else 1) * (3.5 + i * 0.5)))
			(u["f"] as Fighter3D).holder.rotation.y = PI * 0.5 * (1 if u["team"] == 0 else -1)
			i += 1
	put(t.me, Vector2(-14, 4))
	t.yaw = PI * 0.5
	t.pitch = -0.12
	(t.me["f"] as Fighter3D).holder.rotation.y = PI * 0.5
	var say := find(0, func(u): return u["f"] != t.me["f"])
	t.signs.send(say, "help", Vector2(-4, 6))
	await wait(0.5)
	t.hud.say_t = 5.0
	await snap("signal")
	t.hud.say_t = 0.0
	t.hud.open_map(true)
	touch(7, t.hud._on_map(t.hud._wide(), Vector2(0, 40)), true)
	await wait(0.3)
	await snap("bigmap")
	t.hud.open_map(false)
	t.live = true
	t.clock = 90.0
	(t.me["f"] as Fighter3D).rage = 100.0
	await wait(2.0)
	t.dusk.k = 0.93
	t.live = false
	await wait(1.5)
	await snap("dusk")
	t.hud.visible = false
	t.film = [Vector3(-34, 16, 40), Vector3(-8, 0, 8)]
	await wait(0.3)
	await snap("fires")
	t.film = [Vector3(-60, 7, 15), Vector3(-90, 5, 0)]
	await snap("duskgate")
	t.film = []
	t.hud.visible = true
	# behind a tower
	put(t.me, Vector2(-83.2, 9.0))
	(t.me["f"] as Fighter3D).holder.rotation.y = PI * 0.5
	t.yaw = PI * 0.5
	await wait(0.8)
	await snap("through")
	t.film = [Vector3(-30, 9, 22), Vector3(-43, 3.4, 15)]
	put(t.units[6], TrojanMap.TOWERS[1] + TrojanMap.ramp_dir(1) * (TrojanMap.TOP_R + 2.4))
	put(t.me, TrojanMap.TOWERS[1] + TrojanMap.ramp_dir(1) * (TrojanMap.TOP_R + 4.4))
	await wait(0.6)
	await snap("stairs")
	t.film = []
	t.finish(0, "THE HORSE IS IN YOUR CASTLE")
	for u in t.units:
		u["drive"] = 40.0 * randf()
		u["beside"] = 70.0 * randf()
		u["shot"] = 200.0 * randf()
	await wait(3.2)
	await snap("end")

## Bodies, loose things and the sounds of the field (Jan 2 2027).
func _bumps() -> void:
	quiet()
	await wait(0.5)
	var me := t.me
	var foe := find(1, func(u): return not t.shooter(u))
	var mate := find(0, func(u): return u != me)
	var run := func(u: Dictionary, d: Vector2, n: int, sp := 6.4) -> void:
		for i in n:
			(u["f"] as Fighter3D).walk(Vector3(d.x, 0, d.y), 0.05, sp, true, sp > 4.0)
			await get_tree().process_frame
	var y := -22.0
	for c: Array in TrojanMap.blocks:          # an open piece of grass
		if (c[0] as Vector2).distance_to(Vector2(0, y)) < 6.0:
			y -= 2.0
	put(me, Vector2(-5, y))
	put(foe, Vector2(0, y))
	var n0: int = t.bump.said["bump"]
	await run.call(me, Vector2(1, 0), 14)
	var lean: float = (foe.get("tilt", Vector2.ZERO) as Vector2).length()
	await wait(0.5)
	check("running into an enemy shoves him (%.2f m, leaned %.2f)" % [t.flat(foe).x, lean], t.bump.said["bump"] > n0 and t.flat(foe).x > 0.35)
	await wait(1.2)
	check("and he stands upright again", absf((foe["f"] as Fighter3D).holder.rotation.x) + absf((foe["f"] as Fighter3D).holder.rotation.z) < 0.01 and (foe["f"] as Fighter3D).state == "free")
	n0 = t.bump.said["bump"]
	put(me, Vector2(-4, y))
	put(foe, Vector2(0, y))
	await run.call(me, Vector2(1, 0), 30, 2.2)
	check("walking up to him does not", t.bump.said["bump"] == n0)
	await wait(2.5)
	put(me, Vector2(-5, y))
	put(foe, Vector2(0, y))
	(foe["f"] as Fighter3D).holder.rotation.y = -PI * 0.5
	(foe["f"] as Fighter3D).guard = true
	n0 = t.bump.said["shield"]
	await wait(0.6)
	await run.call(me, Vector2(1, 0), 14)
	await wait(0.4)
	check("a raised shield throws the runner back (%.2f m, the other %.2f)" % [t.flat(me).x, t.flat(foe).x], t.bump.said["shield"] > n0 and t.flat(me).x < -2.0)
	(foe["f"] as Fighter3D).guard = false
	await wait(2.6)
	put(me, Vector2(-5, y))
	put(foe, Vector2(5, y))
	n0 = t.bump.said["fall"]
	for i in 16:
		(me["f"] as Fighter3D).walk(Vector3(1, 0, 0), 0.05, 6.4, true, true)
		(foe["f"] as Fighter3D).walk(Vector3(-1, 0, 0), 0.05, 6.4, true, true)
		await get_tree().process_frame
	check("two at full run: one falls", t.bump.said["fall"] == n0 + 1 and ((me["f"] as Fighter3D).downed() != (foe["f"] as Fighter3D).downed()))
	await wait(3.5)
	check("and gets up", (me["f"] as Fighter3D).state == "free" and (foe["f"] as Fighter3D).state == "free")
	put(foe, Vector2(40, -45))
	put(me, Vector2(-5, y))
	put(mate, Vector2(0, y))
	await run.call(me, Vector2(1, 0), 14)
	check("a team-mate is only brushed", (mate["f"] as Fighter3D).state == "free" and (me["f"] as Fighter3D).state == "free" and t.bump.said["brush"] > 0)
	put(mate, Vector2(-40, -45))
	put(me, Vector2(-7.5, 0))
	await run.call(me, Vector2(1, 0), 16)
	check("he bounces off the cart", t.bump.said["cart"] > 0)
	await wait(1.0)
	# the last blow throws the body, never through a wall
	put(me, Vector2(-2, y))
	put(foe, Vector2(0, y))
	(foe["f"] as Fighter3D).hp = 5.0
	(foe["f"] as Fighter3D).take(22.0, me["f"])
	await wait(1.0)
	check("the last blow throws the body (%.2f m)" % t.flat(foe).x, t.flat(foe).x > 0.3 and not t.alive(foe))
	# the loose things
	var pr := t.props
	var still := 0
	for p in pr.all:
		if (p["body"] as Node3D).position.distance_to((p["home"] as Transform3D).origin) < 0.12 and (p["body"] as Node3D).global_basis.y.y > 0.95:
			still += 1
	check("barrels, crates and jars stand in their places (%d of %d)" % [still, pr.all.size()], still == pr.all.size() and still >= 16)
	for kind: String in ["barrel", "crate", "jar"]:
		var p: Dictionary = pr.all.filter(func(q): return q["kind"] == kind and float(q["gone"]) <= 0.0)[0]
		var b: Node3D = p["body"]
		var from := b.position
		var d := Vector2(1, 0)
		for a in 16:                # from a side where nothing stands
			d = Vector2.from_angle(a * TAU / 16.0)
			var s := Vector2(from.x, from.z) - d * 3.0
			if pr._free(s, 0.5) and not pr.all.any(func(q): return q != p and Vector2(q["body"].position.x, q["body"].position.z).distance_to(s + d * 1.5) < 1.5):
				break
		put(me, Vector2(from.x, from.z) - d * 3.0)
		await run.call(me, d, 12)
		await wait(1.2)
		if kind == "jar":
			check("a runner breaks a jar", float(p["gone"]) > 0.0)
		else:
			check("a runner kicks a %s over (%.2f m)" % [kind, b.position.distance_to(from)], b.position.distance_to(from) > 0.6 and b.position.y > 0.1 and b.position.y < 1.0)
	var left: Dictionary = pr.all.filter(func(q): return q["kind"] == "barrel" and float(q["gone"]) <= 0.0)[1]
	var c: Vector3 = (left["body"] as Node3D).position
	check("an arrow meets a barrel", pr.shot(c + Vector3(-2, 0, 0), c + Vector3(2, 0, 0)))
	pr.burst(c, 7.0)
	check("an ultimate breaks it", float(left["gone"]) > 0.0)
	check("and it stays broken", is_inf(float(left["gone"])))
	left["gone"] = 0.05
	put(me, Vector2(c.x + 40.0 if c.x < 0.0 else c.x - 40.0, -30))
	await wait(4.5)
	check("a lost one is set back in its place", float(left["gone"]) <= 0.0 and (left["body"] as Node3D).visible)
	check("the ground is heard: grass, stone, wood, water", TrojanSound.ground(Vector2(0, -30), 0.0) == "tstep_grass" and TrojanSound.ground(Vector2(5, 5), 0.0) == "tstep_stone" \
		and TrojanSound.ground(TrojanLayout.BRIDGE, 0.2) == "tstep_wood" and TrojanSound.ground(TrojanLayout.RIVER[TrojanLayout.RIVER.size() / 2], 0.0) in ["water_step", "tstep_wood"])
	# the team's voice: small, like what was said, and never trusted from the net
	var tone := PackedVector2Array()
	for i in 44100:
		var v := 0.4 * sin(i * TAU * 440.0 / 44100.0) * (0.6 + 0.4 * sin(i * TAU * 3.0 / 44100.0))
		tone.append(Vector2(v, v))
	var got: Array[PackedByteArray] = []
	t.voice.send = func(b: PackedByteArray): got.append(b)
	t.voice.take(tone, 44100.0)
	var bytes := 0
	var err := 0.0
	var all := 0.0
	var ix := 0
	for b in got:
		bytes += b.size()
		for v in TrojanVoice.unpack(b):
			var w := 0.4 * sin((ix + 0.5) * TAU * 440.0 / 16000.0 - 0.06) * (0.6 + 0.4 * sin(ix * TAU * 3.0 / 16000.0))
			err += (v.x - w) * (v.x - w)
			all += w * w
			ix += 1
	check("a voice goes small and comes back (%d bytes a second, %.0f dB clean)" % [bytes, 10.0 * log(all / maxf(err, 1e-9)) / log(10.0)], got.size() >= 24 and bytes < 9000 and err < all * 0.02)
	t.voice._open = 0.0
	got.clear()
	t.voice._rest.clear()
	var hush := PackedVector2Array()
	hush.resize(44100)
	t.voice.take(hush, 44100.0)
	check("silence sends nothing", got.is_empty())
	check("broken packets are thrown away", TrojanVoice.unpack(PackedByteArray([1, 2])).is_empty() and TrojanVoice.unpack(PackedByteArray([0, 0, 200, 1, 1])).is_empty())
	t.voice.hear(mate["name"], TrojanVoice.pack(PackedFloat32Array(Array(tone.slice(0, 640)).map(func(v): return v.x)), [0, 0]))
	check("a team-mate who speaks is marked", t.voice.speaks(mate["name"]))
	t.voice.send = Callable()
	t._press("mic")
	check("one tap opens the microphone", t.voice.on)
	t._press("mic")
	check("one tap shuts it", not t.voice.on)
	print("BUMPS ", t.bump.said, "  PROPS ", pr.said, "  STEPS ", t.sound.count)
	print("DONE, failed: ", bad)
	get_tree().quit(1 if bad else 0)

## The bodies, the loose things, the microphone and the end page.
func _shots_weight() -> void:
	var me := t.me
	var foe := find(1, func(u): return u["f"].id == "harald")
	var mate := find(0, func(u): return u != me)
	var run := func(u: Dictionary, d: Vector2, n: int) -> void:
		for i in n:
			(u["f"] as Fighter3D).walk(Vector3(d.x, 0, d.y), 1.0 / 30.0, 6.4, true, true)
			await get_tree().process_frame
	t.hud.visible = false
	var y := -22.0
	t.film = [Vector3(1.5, 2.3, y + 5.6), Vector3(0.4, 1.1, y)]
	put(me, Vector2(-3.0, y))
	put(foe, Vector2(0.4, y))
	(foe["f"] as Fighter3D).holder.rotation.y = PI * 0.5
	await run.call(me, Vector2(1, 0), 11)
	await snap("shove")
	await wait(3.0)
	put(me, Vector2(-2.6, y))
	put(foe, Vector2(2.6, y))
	await wait(0.6)
	for i in 30:
		(me["f"] as Fighter3D).walk(Vector3(1, 0, 0), 1.0 / 30.0, 6.4, true, true)
		(foe["f"] as Fighter3D).walk(Vector3(-1, 0, 0), 1.0 / 30.0, 6.4, true, true)
		await get_tree().process_frame
		if (foe["f"] as Fighter3D).downed() or (me["f"] as Fighter3D).downed():
			break
	await wait(0.22)
	await snap("fall")
	await wait(3.0)
	put(foe, Vector2(40, -45))
	var jar: Dictionary = t.props.all.filter(func(q): return q["kind"] == "jar" and (q["body"] as Node3D).position.x < 0.0)[0]
	var c: Vector3 = (jar["body"] as Node3D).position
	t.film = [c + Vector3(2.6, 1.9, 4.4), c + Vector3(-0.2, 0.3, 0)]
	put(me, Vector2(c.x - 30, -30))
	await wait(0.3)
	await snap("props")
	put(me, Vector2(c.x - 1.6, c.z - 1.6))
	await run.call(me, Vector2(1, 1).normalized(), 12)
	await snap("kick")
	t.film = []
	t.hud.visible = true
	t._press("mic")
	t.voice._open = 5.0
	t.voice.level = 0.8
	t.voice.hear(mate["name"], PackedByteArray([0, 0, 1, 0, 0]))
	put(me, Vector2(-14, y))
	put(mate, Vector2(-10, y))
	put(foe, Vector2(-9, y + 3))
	t.yaw = PI * 0.5
	await wait(0.15)
	await snap("mic")
	t.hud.say_t = 5.0
	f_full(me)
	put(me, Vector2(-3, 3))
	await wait(0.1)
	await snap("plates")
	put(me, TrojanMap.RACKS[5] + Vector2(-1.2, 0))
	t.hud.say_t = 0.0
	await wait(0.1)
	await snap("rack")
	t.hud.open_map(true)
	t.hud.spot = Vector2(20, 10)
	t.hud.offers = t.signs.offers(t.hud.spot, 0)
	await wait(0.1)
	await snap("bigmap")
	t.hud.open_map(false)
	me["k"] = 7
	me["drive"] = 83.0
	me["beside"] = 41.0
	t.units[2]["shot"] = 214.0
	t.units[3]["beside"] = 96.0
	t.kills = [23, 17]
	t.clock = 412.0
	t.finish(1 if opt.has("lose") else 0, "The horse is inside the castle")
	await wait(4.4)
	await snap("lose" if opt.has("lose") else "end2")

## A short played piece for a film with sound (--write-movie): bodies, loose things, a fight, the end page.
func _demo() -> void:
	quiet()
	if opt["demo"] == "moves":
		await _demo_moves()
		return
	if opt["demo"] == "kinds":
		await _demo_kinds()
		return
	if opt["demo"] == "hurt":
		await _demo_hurt()
		return
	var me := t.me
	var f: Fighter3D = me["f"]
	var foe := find(1, func(u): return u["f"].id == "harald")
	var go := func(d: Vector2, sec: float) -> void:
		var left := sec
		while left > 0.0:
			var dt := minf(get_process_delta_time(), 0.1)
			t.yaw = lerp_angle(t.yaw, atan2(d.x, d.y), minf(1.0, dt * 5.0))
			f.walk(Vector3(d.x, 0, d.y), dt, 6.4, true, true)
			await get_tree().process_frame
			left -= dt
	var y := -22.0
	t.yaw = PI * 0.5
	put(me, Vector2(-10, y))
	put(foe, Vector2(0, y))
	(foe["f"] as Fighter3D).holder.rotation.y = -PI * 0.5
	await wait(0.6)
	await go.call(Vector2(1, 0), 1.45)            # he shoulders him away
	await wait(1.6)
	put(foe, Vector2(t.flat(me).x + 9.0, y))
	await wait(0.6)
	for i in 30:                                  # both at a run
		f.walk(Vector3(1, 0, 0), get_process_delta_time(), 6.4, true, true)
		(foe["f"] as Fighter3D).walk(Vector3(-1, 0, 0), get_process_delta_time(), 6.4, true, true)
		await get_tree().process_frame
		if f.downed() or (foe["f"] as Fighter3D).downed():
			break
	await wait(2.6)
	put(foe, Vector2(40, -40))
	for p: Dictionary in t.props.all.filter(func(q): return q["kind"] == "jar" and (q["body"] as Node3D).position.x < 0.0).slice(0, 2):
		var c := Vector2((p["body"] as Node3D).position.x, (p["body"] as Node3D).position.z)
		var from := c + (Vector2(0, 7) if t.props._free(c + Vector2(0, 7), 0.5) else Vector2(7, 0))
		put(me, from)
		t.yaw = atan2((c - from).x, (c - from).y)
		await wait(0.3)
		await go.call((c - from).normalized(), 1.35)
		await wait(0.7)
	# a fight round the cart, played by the computer
	for u in t.units:
		put(u, Vector2((-9.0 if u["team"] == 0 else 9.0) + int(u["i"]) % 2, -5.0 + 2.6 * int(u["i"])))
		u["bot"] = true
	await wait(float(opt.get("fight", "11")))
	me["drive"] = 61.0
	t.finish(0, "The horse is inside the castle")
	await wait(5.5)
	get_tree().quit()

func f_full(u: Dictionary) -> void:
	(u["f"] as Fighter3D).rage = Fighter3D.MAX_RAGE
	(u["f"] as Fighter3D).energy = Fighter3D.MAX_ENERGY

# ---------------------------------------------------------------- health, sword and shield

func _hurt() -> void:
	quiet()
	t.live = true
	var me := t.me
	var f: Fighter3D = me["f"]
	var foe := find(1, func(u): return u["f"].id == "harald")
	var g: Fighter3D = foe["f"]
	put(me, Vector2(-12, -22))
	put(foe, Vector2(-10.2, -22))
	await wait(0.8)
	var w: TrojanWounds = t.hurt.wounds[f]
	var z: TrojanWounds = t.hurt.wounds[g]
	check("every fighter wears his wounds", t.hurt.wounds.values().all(func(q): return q != null))
	check("whole at first", not w.shown and w.gore == 0.0 and t.box.material == null)
	f.face_to(g.holder.position, 1.0, 99.0)
	g.face_to(f.holder.position, 1.0, 99.0)
	g.guard = true
	var hp := g.hp
	for i in 4:                # a fifth heavy one breaks it (see _moves)
		g.guard = true
		g.take(12.0, f)
	check("a guard takes the cracks, not the body", z.wear > 0.6 and z.blood == 0.0 and t.hurt.said["crack"] >= 2)
	check("the damage is what it was", absf(hp - g.hp - 48.0 * f.power * f.fury * Fighter3D.GUARD_KEEP) < 0.6)
	g.guard = false
	g.take(12.0, f)
	check("the blade is bloodied", w.blood > 0.1)
	check("the lost part is still white", float(t.hurt.bars[g]["ghost"]) > g.hp / g.max_hp + 0.01)
	f.hp = f.max_hp * 0.09
	f.take(1.0, g)
	check("the hero sees where it came from", t.hurt.stings.size() > 0)
	await wait(1.6)
	check("near death his body, back and screen show it", w.gore > 0.9 and w.k > 0.5 and t.hurt.screen_k > 0.5 and t.box.material != null)
	check("the bar has drained", absf(float(t.hurt.bars[f]["ghost"]) - f.hp / f.max_hp) < 0.02)
	f.take(999.0, g)
	await wait(0.6)
	check("the screen clears when he falls", t.hurt.screen_k < 0.9)
	me["dead_t"] = 0.05
	await wait(0.4)
	check("he comes back whole", w.gore == 0.0 and w.wear == 0.0 and f.hp >= f.max_hp - 0.1)
	await wait(1.5)
	check("and his screen is clear", t.box.material == null)
	print("DONE, failed: ", bad)
	get_tree().quit(1 if bad > 0 else 0)

func _pair(y := -22.0) -> Array:
	var me := t.me
	var foe := find(1, func(u): return u["f"].id == "harald")
	put(me, Vector2(-12, y))
	put(foe, Vector2(-10.3, y))
	(me["f"] as Fighter3D).face_to(Vector3(-10.3, 0, y), 1.0, 99.0)
	(foe["f"] as Fighter3D).face_to(Vector3(-12, 0, y), 1.0, 99.0)
	return [me["f"], foe["f"]]

func _shots_hurt() -> void:
	t.live = true
	t.hud.visible = false
	var p := _pair()
	var f: Fighter3D = p[0]
	var g: Fighter3D = p[1]
	t.film = [Vector3(-13.4, 2.1, -19.2), Vector3(-11.1, 1.25, -22)]
	await wait(0.5)
	f.guard = true
	f.play("guard", 1.0, 0.1)
	await wait(0.4)
	f.take(20.0, g)
	await wait(0.1)
	await snap("h_block")
	for i in 7:
		f.guard = true
		f.take(8.0, g)
	t.film = [Vector3(-10.6, 1.7, -20.3), Vector3(-12, 1.35, -22)]
	await wait(1.0)
	await snap("h_cracks")
	f.guard = false
	g.take(30.0, f)
	await wait(0.07)
	t.film = [Vector3(-11.4, 1.9, -19.0), Vector3(-10.8, 1.25, -22)]
	await snap("h_cut")
	for i in 3:
		g.take(12.0, f)
	g.hp = g.max_hp * 0.4
	await wait(1.4)
	t.film = [Vector3(-11.1, 1.8, -19.6), Vector3(-11.1, 1.25, -22)]
	await snap("h_wounds")
	t.film = []
	t.hud.visible = true
	t.yaw = PI * 0.5
	f.hp = f.max_hp * 0.6
	await wait(0.4)
	f.take(f.max_hp * 0.25, g)
	await wait(0.12)
	await snap("h_bar")
	f.hp = f.max_hp * 0.08
	await wait(1.6)
	f.take(1.0, g)
	await wait(0.1)
	await snap("h_low")

## The film of it: guard, blows both ways, close to death, the fall and the return.
func _demo_hurt() -> void:
	t.live = true
	var p := _pair()
	var f: Fighter3D = p[0]
	var g: Fighter3D = p[1]
	var foe := t._of(g)
	t.yaw = PI * 0.5
	var hit := func(a: Fighter3D, b: Fighter3D, mv: String) -> void:
		var d := (b.holder.position - a.holder.position)
		if d.length() > 2.0:
			put(t._of(a), Vector2(b.holder.position.x, b.holder.position.z) - Vector2(d.x, d.z).normalized() * 1.75)
		a.energy = Fighter3D.MAX_ENERGY
		a.face_to(b.holder.position, 1.0, 99.0)
		b.face_to(a.holder.position, 1.0, 99.0)
		a.foe = b
		b.foe = a
		t._strike(t._of(a), mv)
	f.hp = f.max_hp
	g.hp = g.max_hp
	t.film = [Vector3(-12.9, 1.9, -18.2), Vector3(-11.1, 1.15, -22)]
	await wait(1.0)
	for i in 4:                                   # his shield takes it
		var left := 1.15
		hit.call(g, f, "heavy" if i % 2 else "strike")
		while left > 0.0:
			f.guard = true
			if f.can_act():
				f.play("guard", 1.0, 0.1)
			left -= minf(get_process_delta_time(), 0.1)
			await get_tree().process_frame
	f.guard = false
	t.film = [Vector3(-10.0, 1.9, -18.0), Vector3(-11.1, 1.15, -22)]
	for i in 4:
		hit.call(f, g, "heavy" if i == 2 else "strike")
		await wait(1.05)
	t.film = []
	for i in 3:
		f.hp = minf(f.hp, f.max_hp * (0.62 - 0.2 * i))
		hit.call(g, f, "strike")
		await wait(1.2)
	f.hp = f.max_hp * 0.09
	await wait(3.2)
	hit.call(g, f, "heavy")
	await wait(1.6)
	if f.alive():
		f.take(999.0, g)
	await wait(1.6)
	t.me["dead_t"] = 0.05
	await wait(2.4)
	get_tree().quit()

# ---------------------------------------------------------------- saving, rolling, pushing, the broken shield

## A blue man flat on his back beside the hero, and the red one who felled him far away.
func _felled(y := -22.0) -> Dictionary:
	var o := find(0, func(u): return u["f"] != t.me["f"] and not t.shooter(u))
	put(t.me, Vector2(-12, y))
	put(o, Vector2(-10.6, y))
	(o["f"] as Fighter3D).holder.rotation.y = 0.0
	(o["f"] as Fighter3D).take(9999.0, find(1, func(_u): return true)["f"])
	return o

func _moves() -> void:
	t.live = true
	quiet()
	t.auto = false
	var me := t.me
	var f: Fighter3D = me["f"]
	var foe := find(1, func(u): return not t.shooter(u))
	var g: Fighter3D = foe["f"]
	# --- saved
	var o := _felled()
	var of: Fighter3D = o["f"]
	await wait(1.3)
	var p: TrojanPose = o["pose"]
	check("the fallen man lies flat on his back", p.mode == "down" and absf(p.spots["head"].y - p.spots["chest"].y) < 0.35 and p.spots["chest"].y < 0.6)
	check("the RESCUE button is there", t.hud.buttons().has("rescue"))
	var left: float = o["dead_t"]
	t._press("rescue")
	(me["pose"] as TrojanPose).one = opt.has("one")
	check("he kneels to save him", not me["aid"].is_empty() and o["by_aid"]["f"] == f)
	await wait(2.3)
	check("his return waits meanwhile", absf(float(o["dead_t"]) - left) < 0.1)
	check("he drinks lying: the flask is at his mouth", me["flask"].visible and me["flask"].global_position.distance_to(p.spots["mouth"]) < 0.3 * p.tall / 0.95)
	print("      flask to mouth %.2f, hands short by %.2f %.2f" % [me["flask"].global_position.distance_to(p.spots["mouth"]), me["pose"].short("al"), me["pose"].short("ar")])
	check("his things lie beside him", me["kit"].size() == 2 and me["kit"].all(func(n): return n.global_position.distance_to(f.holder.global_position) < 2.6 and n.global_position.y < 0.4))
	check("his sword is out of his hand", not f.holder.get_meta("attach_weapon").visible)
	await wait(1.8)
	var gap := 9.0                   # they rise and fall with the presses: the nearest of one whole beat
	for i in 10:
		gap = minf(gap, maxf(me["pose"].short("al"), me["pose"].short("ar")) if me["pose"].hands.size() == 2 else 9.0)
		await wait(TrojanMoves.BEAT / 10.0)
	print("      presses: hands short by %.2f" % gap)
	check("both hands are on his chest", gap < 0.12)
	await wait(2.2)
	check("he is up where he fell with half his health", t.alive(o) and absf(of.hp / of.max_hp - TrojanMoves.SAVED) < 0.02 and t.flat(o).distance_to(Vector2(-10.6, -22)) < 1.0)
	await wait(1.6)
	check("he can fight again, and the other too", of.can_act() and f.can_act() and f.holder.get_meta("attach_weapon").visible and of.holder.get_meta("attach_weapon").visible)
	check("the ground is clear of their things", me["kit"].is_empty() and o["kit"].is_empty())
	# --- a blow stops it
	of.take(9999.0, g)
	await wait(1.2)
	put(me, t.flat(o) + Vector2(1.2, 0))
	t._press("rescue")
	await wait(1.5)
	check("he works on him again", not me["aid"].is_empty())
	f.take(5.0, g)
	await wait(0.2)
	check("a blow stops him, and the other still lies there", me["aid"].is_empty() and not t.alive(o) and o["by_aid"].is_empty())
	await wait(1.0)
	t._press("rescue")
	await wait(0.8)
	t.hud.stick = Vector2(0, -1)
	await wait(0.4)
	t.hud.stick = Vector2.ZERO
	check("the stick takes him away from it", me["aid"].is_empty())
	check("nobody saves an enemy", not t.moves.can_save(foe, o))
	o["dead_t"] = 0.05
	await wait(0.3)
	check("not saved: he returns in his castle, on his feet", t.alive(o) and t.safe(o) and o["pose"].mode == "")
	# --- the roll
	f.hp = f.max_hp
	put(me, Vector2(-12, -22))
	put(foe, Vector2(-10.4, -22))
	t.hud.stick = Vector2(0, -1)
	var from := t.flat(me)
	t._press("roll")
	t.hud.stick = Vector2.ZERO
	await wait(0.2)
	f.take(50.0, g)
	check("nothing finds him while he rolls", f.hp == f.max_hp and float(me["roll_t"]) >= 0.0)
	await wait(0.8)
	var went := t.flat(me).distance_to(from)
	check("he rolled about %.1f m (%.1f) and stands" % [TrojanMoves.ROLL_FAR, went], went > 3.0 and went < 5.5 and f.can_act())
	t._press("roll")
	check("not again at once", float(me["roll_t"]) < 0.0)
	f.take(10.0, g)
	check("and then blows find him again", f.hp < f.max_hp)
	# --- the shield
	f.hp = f.max_hp
	put(me, Vector2(-12, -22))
	put(foe, Vector2(-10.4, -22))
	f.face_to(g.holder.position, 1.0, 99.0)
	await wait(1.0)
	var n := 0
	while not me["bare"] and n < 20:
		f.state = "free"
		f.busy = 0.0
		f.guard = true
		f.face_to(g.holder.position, 1.0, 99.0)
		f.take(8.0, g)
		n += 1
	check("his shield breaks after many blows (%d)" % n, me["bare"] and n >= (3 if t.kind_of(foe) == TrojanTraits.HAMMER else 5) and n <= (5 if t.kind_of(foe) == TrojanTraits.HAMMER else 10) and not f.holder.get_meta("attach_shield").visible)
	t.held["guard"] = true
	await wait(0.8)
	check("without it he cannot guard", not f.guard)
	t.held.erase("guard")
	put(me, t._bay(0, 0))
	await wait(0.3)
	check("a new one waits at home", not me["bare"] and f.holder.get_meta("attach_shield").visible)
	# --- hands on the cart
	var d := find(0, func(u): return u["f"] != f and not t.shooter(u) and u["f"] != of)
	put(foe, Vector2(60, 30))
	t.rider = d
	t._seat(d["f"], true)
	await wait(0.3)
	put(me, t.moves._on_cart(0.3, -4.5))
	me["hit_t"] = 9.0
	await wait(2.5)
	check("standing behind his cart he puts his hands on it", int(me["push"]) >= 0 and me["pose"].short("al") < 0.12 and me["pose"].short("ar") < 0.12)
	print("      hands short by %.2f %.2f, horse at %s, he at %s" % [me["pose"].short("al"), me["pose"].short("ar"), t.horse.flat(), t.flat(me)])
	t.hud.stick = Vector2(0, 1)
	await wait(0.9)
	t.hud.stick = Vector2.ZERO
	check("the stick takes him off it, and he stands outside the ring", int(me["push"]) < 0 and TrojanCart.gap(t.flat(me), t.horse.flat(), t.horse.rotation.y) >= TrojanCart.WIDE - 0.05)
	# --- the computer's men do it too
	t.auto = true
	for u in t.units:
		u["bot"] = true
	var c0: Dictionary = t.moves.said.duplicate()
	await wait(75.0)
	print("      the computer's men: %s, before %s" % [t.moves.said, c0])
	check("the computer's men push and roll", t.moves.said["push"] > c0["push"] and t.moves.said["roll"] > c0["roll"])
	print("moves: %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## Waits without drawing (needs --fixed-fps); snap() draws again.
func hush(sec: float) -> void:
	RenderingServer.render_loop_enabled = false
	await wait(sec)
	RenderingServer.render_loop_enabled = true

func _shots_moves() -> void:
	t.live = true
	t.hud.visible = false
	var o := _felled()
	var at := Vector3(-10.9, 0.5, -22.3)
	t.film = [at + Vector3(1.9, 1.35, 1.9), at]
	await hush(1.4)
	await snap("m_lie")
	t._press("rescue")
	await hush(2.0)
	var q: TrojanPose = o["pose"]
	var look: Vector3 = q.spots["chest"] + Vector3(0, 0.15, 0)
	var n := 0
	for nm in ["m_drink", "m_press"]:
		for v: Vector3 in [Vector3(1.5, 0.75, 0.5), Vector3(0.15, 1.1, 1.5), Vector3(0.3, 1.9, -0.9), Vector3(1.6, 0.35, -0.5)]:
			t.film = [look + v, look]
			await snap("%s%d" % [nm, n])
			n += 1
		await hush(1.3)
	await hush(2.6)
	await snap("m_up")
	t.film = []
	await hush(1.5)
	var f: Fighter3D = t.me["f"]
	put(t.me, Vector2(-14, -22))
	t.film = [Vector3(-11.9, 1.5, -18.6), Vector3(-11.9, 0.7, -22)]
	await hush(0.4)
	t.moves.roll(t.me, Vector2(1, 0))
	for i in 6:
		await hush(0.034)
		await snap("m_roll%d" % i)
	await hush(1.0)
	var d := find(0, func(u): return u["f"] != f and not t.shooter(u) and u["f"] != o["f"])
	t.rider = d
	t._seat(d["f"], true)
	put(o, t.moves._on_cart(-1.0, -4.5))
	put(t.me, t.moves._on_cart(0.1, -4.5))
	await hush(0.3)
	t.moves.lean(o, 1)
	t.moves.lean(t.me, 0)
	await hush(2.0)
	var h := t.horse.position
	var back := t.moves._on_cart(4.6, -5.0)
	t.film = [Vector3(back.x, 2.0, back.y), h + Vector3(0, 1.5, 0)]
	await snap("m_push")
	var s := t.moves._on_cart(2.6, -3.9)
	var c := t.moves._on_cart(0, -3.3)
	t.film = [Vector3(s.x, 1.7, s.y), Vector3(c.x, 1.0, c.y)]
	await snap("m_push2")
	t.film = []
	t.moves.leave(t.me)
	t.moves.leave(o)
	var p := _pair()
	t.film = [Vector3(-9.9, 1.9, -19.6), Vector3(-12, 1.2, -22)]
	await hush(0.5)
	t.hurt.wounds[f].wear = 0.95
	f.guard = true
	f.take(8.0, p[1])
	await hush(0.14)
	await snap("m_break")
	await hush(0.25)
	await snap("m_break2")
	t.film = []
	t.hud.visible = true
	t.yaw = PI * 0.5
	put(o, Vector2(-10.6, -22))
	(o["f"] as Fighter3D).take(9999.0, p[1])
	put(t._of(p[1]), Vector2(20, 20))
	await hush(1.5)
	await snap("m_hud")
	t._press("rescue")
	await hush(2.1)
	await snap("m_hud_drink")
	await hush(1.9)
	await snap("m_hud_press")

## The film of the four movements.
func _demo_moves() -> void:
	t.live = true
	quiet()
	var me := t.me
	var f: Fighter3D = me["f"]
	var p := _pair()
	var g: Fighter3D = p[1]
	var foe := t._of(g)
	t.yaw = PI * 0.5
	var mate := find(0, func(u): return u["f"] != f and not t.shooter(u))
	var m: Fighter3D = mate["f"]
	# 1: the shield holds, cracks, breaks
	t.film = [Vector3(-12.9, 1.9, -18.0), Vector3(-11.1, 1.15, -22)]
	t.hud.visible = false
	t.hurt.wounds[f].wear = 0.8
	await wait(0.6)
	for i in 4:
		f.hp = f.max_hp
		g.energy = Fighter3D.MAX_ENERGY
		put(foe, t.flat(me) + Vector2(1.75, 0))
		g.face_to(f.holder.position, 1.0, 99.0)
		g.foe = f
		t._strike(foe, "heavy" if i % 2 else "strike")
		var left := 1.15
		while left > 0.0:
			f.face_to(g.holder.position, 1.0, 99.0)
			f.guard = not me["bare"]
			if f.can_act() and f.guard:
				f.play("guard", 1.0, 0.1)
			left -= minf(get_process_delta_time(), 0.1)
			await get_tree().process_frame
		if me["bare"]:
			break
	await wait(0.5)
	# 2: without it he rolls away from the blows
	t.film = [Vector3(-13.4, 1.9, -16.4), Vector3(-12.9, 0.9, -22)]
	for way: Vector2 in [Vector2(-1, 0.25), Vector2(1, 0.3)]:
		me["roll_cd"] = 0.0
		g.face_to(f.holder.position, 1.0, 99.0)
		g.foe = f
		g.energy = Fighter3D.MAX_ENERGY
		t._strike(foe, "heavy")
		await wait(0.22)
		t.moves.roll(me, way)
		await wait(1.3)
	# 3: a mate falls and is saved
	put(foe, Vector2(40, 30))
	put(mate, Vector2(-10.6, -22))
	m.holder.rotation.y = 0.0
	put(me, Vector2(-14.5, -21.4))
	t.film = [Vector3(-8.5, 1.9, -19.6), Vector3(-10.9, 0.7, -22.2)]
	await wait(0.5)
	m.take(9999.0, g)
	await wait(1.3)
	while t.flat(me).distance_to(t.flat(mate)) > 1.5:
		t._go(me, t.flat(mate), minf(get_process_delta_time(), 0.1))
		await get_tree().process_frame
	t.moves.save(me, mate)
	await wait(1.1)
	var look: Vector3 = (mate["pose"] as TrojanPose).spots["chest"] + Vector3(0, 0.2, 0)
	t.film = [look + Vector3(1.7, 0.95, 0.75), look]
	await wait(2.1)
	t.film = [look + Vector3(1.9, 0.6, -0.5), look]
	await wait(2.5)
	t.film = [Vector3(-8.3, 1.9, -19.2), Vector3(-10.9, 0.9, -22.2)]
	await wait(2.6)
	# 4: to the cart
	var d := find(0, func(u): return u["f"] != f and u["f"] != m and not t.shooter(u))
	t.rider = d
	t._seat(d["f"], true)
	d["bot"] = true
	put(mate, t.moves._on_cart(-1.6, -6.0))
	put(me, t.moves._on_cart(0.6, -6.2))
	await wait(0.2)
	var t0 := 0.0
	while t0 < 7.0:
		for u: Dictionary in [me, mate]:
			var i: int = 0 if u["f"] == f else 1
			if int(u["push"]) < 0:
				if t.flat(u).distance_to(t.moves.spot(i)) < 1.4:
					t.moves.lean(u, i)
				else:
					t._go(u, t.moves.spot(i), minf(get_process_delta_time(), 0.1))
		var s := t.moves._on_cart(4.4 - t0 * 0.25, -6.4)
		var c := t.moves._on_cart(0, -2.6)
		t.film = [Vector3(s.x, 2.1, s.y), Vector3(c.x, 1.5, c.y)]
		t0 += minf(get_process_delta_time(), 0.1)
		await get_tree().process_frame
	get_tree().quit()

## The kinds of movement: every one on every commander, and what each may not change.
func _kinds() -> void:
	t.live = true
	quiet()
	var me := t.me
	var f: Fighter3D = me["f"]
	var k := t.kinds
	var miss := []
	for u in t.units:
		for nm: String in TrojanMotion.all():
			var full := TrojanMotion.of(u["f"], nm)
			if full == "" or not (u["f"] as Fighter3D).anim.has_animation(full):
				miss.append([u["f"].id, nm])
	check("all %d moves fit every one of them" % TrojanMotion.all().size(), miss.is_empty())
	check("they do not all walk alike", t.units.map(func(u): return u["walk"]).reduce(func(a, x): return a if a.has(x) else a + [x], []).size() > 2)
	# --- the dodges
	for nm: String in TrojanKinds.DODGES:
		k.pick = nm
		put(me, Vector2(-16, -22))
		me["roll_cd"] = 0.0
		f.hp = f.max_hp
		await wait(0.3)
		t.moves.roll(me, Vector2(1, 0) if nm != "flip_back" else Vector2(-1, 0), Vector2(1, 0))
		f.take(20.0, t.units[-1]["f"])
		var safe := f.hp == f.max_hp
		var right := absf(f.forward().x - 1.0) < 0.05
		await wait(float(TrojanKinds.DODGES[nm][0]) + 0.25)
		var far := t.flat(me).distance_to(Vector2(-16, -22))
		check("%s: %.1f m, nothing hits him, back on his feet" % [nm, far], safe and right and absf(far - TrojanMoves.ROLL_FAR) < 0.5 and f.can_act() and f.cur == "idle")
	# --- the cuts
	k.pick = ""
	var p := _pair()
	var g: Fighter3D = p[1]
	var foe := t._of(g)
	var own := f.anim.get_animation("strike").length / Char3D.speed_of(f.holder, "strike")
	for nm: String in TrojanKinds.CUTS:
		k.pick = nm
		_pair()
		g.hp = g.max_hp
		g.guard = false
		await wait(0.3)
		_pair()
		t._strike(me, "strike")
		var long := f.busy
		await wait(long + 0.2)
		var harm := g.max_hp - g.hp
		check("%s: harm %.1f in %.2f s (his own strike %.2f s)" % [nm, harm, long, own], harm > 5.0 and harm < 20.0 and absf(long - own) < 0.45)
	# --- struck from behind
	k.pick = ""
	f.face_to(Vector3(-14, 0, -22), 1.0, 99.0)
	f.steady = 0.0
	f.take(4.0, g)
	check("struck from behind he is thrown forward", String(f.styles.get("hit", "")) == "t/hit_back")
	await wait(1.0)
	put(foe, Vector2(40, 30))
	for u in t.units:
		if u["team"] != me["team"]:
			put(u, Vector2(60, 20))
	# --- out of breath
	me["wind"] = TrojanKinds.TIRED - 0.2
	f.hp = f.max_hp
	var left := 0.5
	while left > 0.0:
		f.walk(Vector3(-1, 0, 0), 0.05, Trojan3D.RUN, true, true)
		left -= 0.05
		await get_tree().process_frame
	check("after %d s of running he runs tired" % int(TrojanKinds.TIRED), me["spent"] and f.styles.get("run", "") == "t/run_tired")
	f.walk(Vector3.ZERO, 0.05, 0.0)
	await wait(0.4)
	check("he stops and pants", f.cur == "idle" and f.styles.get("idle", "") == "t/idle_tired")
	await wait(5.5)
	check("then he has his breath again", not me["spent"] and f.styles.get("idle", "") != "t/idle_tired")
	# --- healing
	for nm in ["heal_drink", "heal_bind"]:
		k.pick = nm
		put(me, Vector2(-16, -22))
		me["mend_cd"] = 0.0
		me["hit_t"] = 9.0
		f.hp = f.max_hp * 0.4
		await wait(TrojanKinds.HEAL_WAIT + 1.5)
		check("%s: his weapon is away and he heals" % nm, me["mend"] == nm and not f.holder.get_meta("attach_weapon").visible and f.hp > f.max_hp * 0.41)
		if nm == "heal_drink":
			f.take(3.0, g)
			await wait(0.1)
			check("a blow ends it, the sword is in his hand", me["mend"] == "" and f.holder.get_meta("attach_weapon").visible)
			await wait(1.0)
		else:
			await wait(9.5)
			check("not beyond %d%%" % int(TrojanKinds.HEAL_TO * 100), me["mend"] == "" and absf(f.hp / f.max_hp - TrojanKinds.HEAL_TO) < 0.02 and f.holder.get_meta("attach_weapon").visible)
	# --- rising
	for nm: String in ["rise_side", "rise_knee", "rise_hand"]:
		k.pick = ""
		var o := _felled()
		await wait(1.3)
		k.pick = nm
		t.moves.rise(o, me)
		await wait(0.5)
		var busy: bool = not o["f"].can_act()
		await wait(TrojanKinds.RISE_T)
		check("%s: he is up and can fight" % nm, busy and t.alive(o) and o["f"].can_act() and o["f"].cur == "idle" and o["pose"].mode == "")
	# --- the shield
	for i in 3:
		k.pick = ""
		t.moves.mend(me)
		me["bare"] = false
		t.moves._hands(me)
		t.moves.break_as = i
		t.moves.shatter(me, Vector3(1, 0, 0))
		await wait(1.0)
	check("the shield breaks in three ways", t.moves.broke_as[0] > 0 and t.moves.broke_as[1] > 0 and t.moves.broke_as[2] > 0 and me["bare"])
	# --- the cart
	var d := find(0, func(u): return u["f"] != f and not t.shooter(u))
	t.rider = d
	t._seat(d["f"], true)
	var l := [me] + t.units.filter(func(u): return u["team"] == 0 and u["f"] != f and u["f"] != d["f"]).slice(0, 2)
	for i in 3:
		put(l[i], t.moves.spot(i))
		t.moves.lean(l[i], i)
	await wait(0.5)
	var kinds := l.map(func(u): return u["push_kind"])
	check("three at the cart push in three ways: %s" % [kinds], kinds[0] != kinds[1] and kinds[1] != kinds[2] and kinds[0] != kinds[2])
	print("      hands off the beam by %s" % [l.map(func(u): return snappedf(maxf(u["pose"].short("al"), u["pose"].short("ar")), 0.01))])
	# --- and they live it
	for u in l:
		t.moves.leave(u)
	t._dismount(true)
	k.said = {}
	for u in t.units:
		u["bot"] = true
	await wait(45.0)
	print("      seen in 45 s: ", k.said)
	check("the computer's men show many kinds", k.said.size() > 14)
	print("kinds: %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## Films of them, in parts that can be made side by side: demo=kinds part=walk|stand|blows|dodge|heal|shield|cart
func _demo_kinds() -> void:
	t.live = true
	quiet()
	t.hud.visible = false
	t.yaw = PI * 0.5
	var me := t.me
	var f: Fighter3D = me["f"]
	var k := t.kinds
	var p := _pair()
	var g: Fighter3D = p[1]
	var foe := t._of(g)
	var men := t.units.filter(func(u): return u["team"] == 0)
	for u in t.units:
		if u["f"] != f:
			put(u, Vector2(60 + randf() * 6, 20 + randf() * 6))
		u["spent"] = false
	match String(opt.get("part", "walk")):
		"walk":
			for run in [false, true]:
				var l: Array = ["walk_strong", "walk_march", "walk_macho", "walk_low", "walk_hurt"] if not run else ["run_fast", "run_jog", "run_sprint", "run_long", "run_tired"]
				for i in 5:
					var u: Dictionary = men[i]
					put(u, Vector2(-7 - (i % 2) * 0.4, -18.6 + i * 1.5))
					(u["f"] as Fighter3D).holder.rotation.y = PI * 0.5
					u["walk"] = l[i]
					u["run"] = l[i]
					u["sly"] = false
				var left := 4.2
				while left > 0.0:
					var dt := minf(get_process_delta_time(), 0.1)
					for u in men:
						(u["f"] as Fighter3D).walk(Vector3(1, 0, 0) * (0.8 if not run else 1.0), dt, Trojan3D.RUN * 0.9 if run else Trojan3D.WALK, true, run)
					var x := t.flat(men[2]).x
					t.film = [Vector3(x + 5.6, 1.8, -17.0), Vector3(x, 0.95, -15.6)]
					left -= dt
					await get_tree().process_frame
		"stand":      # each his own way
			var s := ["idle_look", "idle_stretch", "idle_hip", "idle_tired", "idle_ready"]
			for i in 5:
				put(men[i], Vector2(-13 + i * 1.7, -21))
				(men[i]["f"] as Fighter3D).holder.rotation.y = PI - 0.3 + i * 0.15
			t.film = [Vector3(-9.6, 1.7, -26.4), Vector3(-9.6, 0.95, -21)]
			var left2 := 5.0
			while left2 > 0.0:
				for i in 5:
					(men[i]["f"] as Fighter3D).walk(Vector3.ZERO, 0.05, 0.0)
					men[i]["brk"] = s[i]
					men[i]["brk_t"] = 9.0
					men[i]["spent"] = s[i] == "idle_tired"
					men[i]["wind"] = 8.0 if s[i] == "idle_tired" else 0.0
				left2 -= minf(get_process_delta_time(), 0.1)
				await get_tree().process_frame
		"blows":
			t.film = [Vector3(-12.3, 1.7, -26.3), Vector3(-11.1, 1.05, -22)]
			for nm: String in TrojanKinds.CUTS:
				_pair()
				k.pick = nm
				g.hp = g.max_hp
				g.steady = 0.0
				await wait(0.3)
				t._strike(me, "strike")
				await wait(f.busy + 0.15)
			k.pick = ""
			for kind in ["hit_chest", "hit_head", "hit_back"]:
				_pair()
				k.pick = ""
				f.steady = 0.0
				f.hp = f.max_hp
				if kind == "hit_back":
					f.holder.rotation.y = -PI * 0.5
				g.foe = f
				await wait(0.2)
				k.pick = "hit_chest" if kind == "hit_chest" else "hit_head"
				f.take(6.0, g)
				await wait(1.1)
		"dodge":
			put(foe, Vector2(60, 20))
			for nm: String in ["roll_low", "flip_front", "leap", "wheel", "flip_side", "flip_back"]:
				put(me, Vector2(-13.4, -22) if nm != "flip_back" else Vector2(-9.2, -22))
				f.holder.rotation.y = PI * 0.5
				me["roll_cd"] = 0.0
				k.pick = nm
				var side := nm in ["wheel", "flip_side"]
				t.film = [Vector3(-11.3, 1.6, -26.3), Vector3(-11.3, 0.95, -22)]
				await wait(0.3)
				t.moves.roll(me, Vector2(-1, 0) if nm == "flip_back" else Vector2(1, 0), Vector2(0, 1) if side else Vector2(1, 0))
				await wait(float(TrojanKinds.DODGES[nm][0]) + 0.3)
		"heal":
			put(foe, Vector2(60, 20))
			me["hit_t"] = 9.0
			f.holder.rotation.y = PI - 0.5
			t.film = [Vector3(-11.2, 1.7, -25.6), Vector3(-12, 1.0, -22)]
			for nm in ["heal_drink", "heal_bind"]:
				f.hp = f.max_hp * 0.3
				k.pick = nm
				k.mend(me)
				await wait(4.2)
				k.stop_mend(me)
				await wait(0.3)
			# three get up, each his own way
			var l := men.filter(func(u): return u["f"] != f).slice(0, 3)
			put(me, Vector2(-20, -12))
			for i in 3:
				put(l[i], Vector2(-14.4 + i * 2.7, -22))
				(l[i]["f"] as Fighter3D).holder.rotation.y = PI - 0.5
				(l[i]["f"] as Fighter3D).take(9999.0, g)
			t.film = [Vector3(-11.6, 2.3, -27.6), Vector3(-11.6, 0.6, -21.8)]
			await wait(1.5)
			for i in 3:
				k.pick = ["rise_side", "rise_knee", "rise_hand"][i]
				t.moves.rise(l[i], me)
			k.pick = ""
			await wait(2.5)
		"shield":
			put(foe, Vector2(-10.2, -22))
			t.film = [Vector3(-11.9, 1.8, -26.0), Vector3(-11.4, 0.9, -22)]
			for i in 3:
				put(me, Vector2(-12, -22))
				t.moves.mend(me)
				me["bare"] = false
				t.moves._hands(me)
				f.holder.rotation.y = PI * 0.5
				await wait(0.3)
				f.guard = true
				f.play("guard", 1.0, 0.1)
				await wait(0.35)
				t.moves.break_as = i
				t.moves.shatter(me, Vector3(1, 0, 0))
				await wait(1.5)
		"hud":
			t.hud.visible = true
			put(foe, Vector2(-6, -20))
			put(men[1], Vector2(-10, -24))
			f.rage = Fighter3D.MAX_RAGE * 0.7
			f.energy = Fighter3D.MAX_ENERGY
			t.hud.stick = Vector2(0.3, -0.6)
			await wait(2.0)
		"wide":       # the field as it looks now, for the art's sake
			for i in 5:
				put(men[i], Vector2(-9 + i * 3.1, -11 - (i % 2) * 2.0))
			t.film = [Vector3(-26, 9.5, -27), Vector3(6, 2.0, 2)]
			await wait(0.6)
		"views":      # the gate, the trees, the grass and the ruins, each from close by
			for i in men.size():
				put(men[i], Vector2(76 + i * 1.6, -3 + i * 1.5))
			for v: Array in [[Vector3(66, 3.2, -6), Vector3(90, 5.6, 1.5)], [Vector3(77.5, 2.0, 2.6), Vector3(82.6, 1.7, 5.9)], [Vector3(74, 6.5, 1), Vector3(88, 9.5, 7)], [Vector3(-52, 11, 26), Vector3(-92, 4, 0)], [Vector3(79, 2.4, 10.5), Vector3(87.5, 5.5, 6)], [Vector3(-14, 1.9, -25), Vector3(-22, 1.6, -38)], [Vector3(22, 2.1, 24), Vector3(34, 1.5, 42)], [Vector3(-8, 2.2, 24), Vector3(-30, 1.6, 20)]]:
				t.film = v
				await wait(0.5)
			t.clock = 60.0
			t.live = true
			await wait(0.2)
			t.dusk.k = 0.93
			t.live = false
			t.film = [Vector3(-26, 9.5, -27), Vector3(6, 2.0, 2)]
			await wait(1.5)
		"water":      # the stream with men wading, the bridge, the sea
			me["bot"] = false
			for i in men.size():
				put(men[i], Vector2(19.5 + i * 2.0, 18.1 + i * 1.3))
			for v: Array in [[Vector3(14.0, 2.6, 23.0), Vector3(23.0, 0.0, 18.5)], [Vector3(24.5, 6.5, 14.0), Vector3(28.0, 0, 29.0)], [Vector3(36.5, 1.9, 32.5), Vector3(28.0, 0.2, 29.5)], [Vector3(-14, 9.5, 2), Vector3(-30, 0, 32)], [Vector3(12, 2.6, -44), Vector3(26, 1.0, -74)], [Vector3(-26, 9.0, -30), Vector3(-10, 0.0, -84)]]:
				t.film = v
				if v[0] == Vector3(14.0, 2.6, 23.0) and men.size() > 1:
					men[1]["y"] = TrojanMap.WADE
				await wait(0.5)
		"stones":     # the grounds, the stones and the circle of strength, each from close by
			for i in men.size():
				put(men[i], Vector2(-9.0 + i * 1.8, 8.5 + i * 0.6))
			men[0]["bot"] = false
			for r: Dictionary in t.map["runes"]:
				(r["lit"] as Node3D).visible = false
			for v: Array in [[Vector3(-13, 3.4, 14), Vector3(-2, 1.0, 0)], [Vector3(-13.6, 4.6, 31.4), Vector3(-13, 0.0, 26.0)], [Vector3(-14.5, 3.0, 31.0), Vector3(-13, 0.3, 25.0)], [Vector3(37.5, 3.6, -33.5), Vector3(45, 2.6, -42)], [Vector3(27.0, 3.2, 29.0), Vector3(34.5, 0.6, 20.0)], [Vector3(24.5, 1.7, 26.5), Vector3(27.5, 0.0, 21.0)], [Vector3(22, 7.5, 6), Vector3(40, 0, -6)], [Vector3(14, 3.0, -42), Vector3(26, 0.0, -56)]]:
				if v[0].y == 3.0 and v[0].x < 0.0:
					for r: Dictionary in t.map["runes"]:
						(r["lit"] as Node3D).visible = true
				t.film = v
				await wait(0.5)
		"spring":     # where the stream breaks out of the rock, and the marks under both sides' feet
			for i in men.size():
				put(men[i], Vector2(-9.5 + i * 2.4, 2.0))
				men[i]["yaw"] = 0.0
			men[0]["bot"] = false
			var foes := t.units.filter(func(u: Dictionary) -> bool: return u["team"] == 1)
			for i in foes.size():
				put(foes[i], Vector2(-9.5 + i * 2.4, 6.0))
			for v: Array in [[Vector3(15.8, 5.6, 16.6), Vector3(9.9, 0.5, 10.9)], [Vector3(18.5, 3.4, 13.5), Vector3(9.5, 0.6, 10.6)], [Vector3(14.0, 2.2, 17.5), Vector3(9.5, 0.8, 10.4)], [Vector3(3.0, 3.6, 13.0), Vector3(10.0, 0.4, 10.6)], [Vector3(9.5, 11.0, 19.5), Vector3(11.0, 0.0, 12.0)], [Vector3(-5.5, 5.0, 11.0), Vector3(-5.5, 0.3, 4.0)], [Vector3(-5.0, 9.5, 6.0), Vector3(-5.0, 0.0, 3.8)]]:
				t.film = v
				await wait(0.7)
		"ruin", "ruin2":       # the field breaks under great blows: each kind of thing once, and what stays
			t.hud.visible = false
			for i in men.size():
				put(men[i], Vector2(-84, -9 + i * 4))
			me["bot"] = false
			var near := func(kind: String, p: Vector2) -> Vector2:
				var best := Vector2.INF
				for q: Array in TrojanLayout.THINGS:
					if q[0] == kind and (q[1] as Vector2).distance_to(p) < best.distance_to(p):
						best = q[1]
				return best
			for v: Array in [["bridge", Vector2(30, 31), Vector3(9.5, 4.2, 6.5), Vector2(-1.0, -0.72)], ["column", Vector2(32, -3), Vector3(5.5, 3.0, 7.5), Vector2(-1.5, 1)], ["wall", Vector2(50, -27), Vector3(3.4, 2.6, 5.6), Vector2(0.5, -1.6)], ["olive", Vector2(54, 26), Vector3(-1.5, 2.8, 9.0), Vector2(-1.5, 0.3)], ["cypress", Vector2(56, -25), Vector3(5.5, 3.2, 8.5), Vector2(-1.2, 0.3)], ["rock", Vector2(32, 22), Vector3(4.0, 3.0, 6.5), Vector2(1, -1.5)], ["gateway", Vector2(44, -41), Vector3(6.0, 4.0, 12.0), Vector2(0, -1.8)], ["tower", Vector2(43, 15), Vector3(-9.5, 5.5, 13.0), Vector2(-1.5, 2.5)], ["rack", Vector2(9.5, 17.5), Vector3(3.0, 2.4, 5.0), Vector2(-0.6, 1.5)], ["flag", Vector2(87, 7), Vector3(-15.0, 9.0, 9.0), Vector2(-6.0, 0)], ["pole", Vector2(60, 0), Vector3(-3.0, 2.6, -6.5), Vector2(1.0, -0.5)], ["brazier", Vector2(18, 5), Vector3(2.6, 2.0, 4.2), Vector2(-0.9, 0.5)], ["bush", Vector2(13, -8), Vector3(4.0, 3.0, 6.5), Vector2(-0.8, 0.8)], ["", Vector2(-5, 7), Vector3(4.5, 3.6, 6.0), Vector2.ZERO]].slice(6 if opt["part"] == "ruin2" else 0):
				if opt.has("only") and opt["only"] != v[0]:
					continue
				var c: Vector2 = near.call(v[0], v[1]) if v[0] != "" else v[1]
				if v[0] in ["pole", "brazier", "bush"]:
					var far := INF
					for o: Dictionary in t.ruin.timber.loose_ones:
						if o["kind"] == v[0] and (o["at"] as Vector2).distance_to(v[1]) < far:
							far = (o["at"] as Vector2).distance_to(v[1])
							c = o["at"]
				var mid := Vector3(c.x, 2.4 if v[0] == "tower" else 9.0 if v[0] == "flag" else 0.9, c.y)
				t.film = [mid + (v[2] as Vector3) * (Vector3(-1, 1, -1) if opt.has("flip") else Vector3.ONE), mid]
				var hit: Vector2 = c + v[3]                 # he who strikes stands on that side, so that one sees which way it must fall
				var side: Vector2 = (v[3] as Vector2).normalized() if (v[3] as Vector2).length() > 0.1 else Vector2(0.6, 0.8)
				var stands := c + side * (6.2 if v[0] == "bridge" else 4.4 if v[0] == "tower" else 7.5 if v[0] == "flag" else 2.5)
				put(me, stands)
				(me["f"] as Fighter3D).holder.visible = true
				(me["f"] as Fighter3D).face_to(Vector3(c.x, 0, c.y), 1.0, 99.0)
				await wait(0.35)
				(me["f"] as Fighter3D).play("heavy")
				await wait(0.45)
				var from := Vector3(stands.x, 0, stands.y)
				t.ruin.burst(Vector3(hit.x, 0, hit.y), 3.0, from)
				if v[0] == "tower":
					await wait(1.4)
					(me["f"] as Fighter3D).play("heavy")
					await wait(0.45)
					t.ruin.burst(Vector3(hit.x, 0, hit.y), 3.0, from)
				await wait(float(opt.get("for", "4.0")) if opt.has("only") else 2.3)
			if opt["part"] == "ruin2":
				for i in 40:             # shots that hit nobody
					var n: Node3D = (load("res://assets/3d/chars/arrow.glb") as PackedScene).instantiate()
					t.world.add_child(n)
					var q := Vector2(-5, 7) + Vector2.from_angle(i * 2.4) * (1.0 + i * 0.14)
					n.global_position = Vector3(q.x, 0.0, q.y)
					n.look_at(n.global_position + Vector3(0.7 + i % 3 * 0.1, -1.0, 0.2 * (i % 5) - 0.4))
					t.ruin.arrow(n)
					n.queue_free()
				await wait(0.7)
				t.film = [Vector3(-3.2, 2.2, 10.4), Vector3(-5, 0.1, 7.0)]
				await wait(0.7)
				t.ruin.burst(Vector3(30.6, 0, 31.8), 3.0)        # the cart goes through the water
				t.horse.key = "S>J1"
				var line: PackedVector2Array = TrojanMap.roads["S>J1"]
				var best := 0.0
				for i in int(TrojanMap.length(line)):
					if TrojanMap.at(line, i).distance_to(TrojanLayout.BRIDGE) < TrojanMap.at(line, best).distance_to(TrojanLayout.BRIDGE):
						best = i
				t.horse.d = best
				t.horse._place()
				t.horse.position.y = -0.38
				t.film = [Vector3(38.5, 4.6, 41.0), Vector3(30.6, 1.0, 31.8)]
				await wait(1.5)
		"walk_spring":      # round the spring, then over the marks
			t.hud.visible = false
			for i in men.size():
				put(men[i], Vector2(-10.0 + i * 2.6, -4.6 if i > 2 else -3.0))
			men[0]["bot"] = false
			var foes := t.units.filter(func(u: Dictionary) -> bool: return u["team"] == 1)
			for i in foes.size():
				put(foes[i], Vector2(-10.5 + i * 2.6, 4.4))
			for leg: Array in [[Vector3(20, 4.6, 17), Vector3(10, 0.8, 10.6), Vector3(12.5, 2.0, 18.0), Vector3(9.4, 1.0, 10.4), 4.0], [Vector3(3.5, 2.6, 15.5), Vector3(10, 1.0, 10.4), Vector3(5.0, 3.6, 17.5), Vector3(11, 0.6, 11.0), 3.0], [Vector3(-10, 4.4, 9.6), Vector3(-9.5, 0.2, 4.0), Vector3(-1, 4.4, 9.6), Vector3(-1.5, 0.2, 4.0), 3.5], [Vector3(-10, 4.2, 1.2), Vector3(-9.5, 0.2, -3.6), Vector3(-3, 4.2, 1.2), Vector3(-3.5, 0.2, -3.6), 2.5]]:
				var at := 0.0
				while at < 1.0:
					t.film = [(leg[0] as Vector3).lerp(leg[2], at), (leg[1] as Vector3).lerp(leg[3], at)]
					await get_tree().process_frame
					at += get_process_delta_time() / float(leg[4])
		"walk_stones":      # a slow walk: the plaza, a circle that wakes, the stream's bank, the ruins
			for i in men.size():
				put(men[i], Vector2(-9.0 + i * 1.8, 8.5 + i * 0.6))
			men[0]["bot"] = false
			for r: Dictionary in t.map["runes"]:
				(r["lit"] as Node3D).visible = false
			for leg: Array in [[Vector3(-15, 4.6, 15), Vector3(-2, 0.4, 0), Vector3(-9, 2.6, 15), Vector3(2, 1.2, 0), 3.0], [Vector3(-16.5, 4.4, 31.4), Vector3(-13, 0.0, 26.0), Vector3(-11, 3.2, 31.6), Vector3(-13, 0.2, 25.6), 4.0], [Vector3(24.5, 2.2, 27.5), Vector3(28.5, 0.0, 21.0), Vector3(30.0, 2.6, 28.0), Vector3(34.5, 0.4, 20.5), 3.0], [Vector3(37.5, 3.0, -32.5), Vector3(44, 2.4, -42), Vector3(41.5, 2.6, -33.5), Vector3(46, 2.8, -42), 3.0]]:
				var at := 0.0
				while at < 1.0:
					t.film = [(leg[0] as Vector3).lerp(leg[2], at), (leg[1] as Vector3).lerp(leg[3], at)]
					if float(leg[4]) == 4.0 and at > 0.4:
						for r: Dictionary in t.map["runes"]:
							(r["lit"] as Node3D).visible = true
					await get_tree().process_frame
					at += get_process_delta_time() / float(leg[4])
		"wade":       # he runs up the stream, then the fire at the gate, then the sea
			me["bot"] = false
			t.auto = false
			t.hud.visible = false
			t.hud.stick = Vector2.ZERO
			put(me, Vector2(17.6, 16.9))
			me["y"] = TrojanMap.WADE
			f.holder.rotation.y = 0.95
			t.cam_to = f.holder.position
			t.pitch = -0.2
			for leg: Array in [[Vector3(25.5, 2.4, 15.0), Vector3(19.0, 0.2, 17.5), Vector3(28.0, 2.6, 17.5), Vector3(23.5, 0.2, 21.0), 3.6], [Vector3(77.0, 1.9, 2.4), Vector3(83.5, 2.0, 6.2), Vector3(78.2, 2.1, 3.2), Vector3(83.5, 2.2, 6.2), 3.0], [Vector3(64, 4.2, -5), Vector3(90, 6.2, 0), Vector3(70, 3.6, -2), Vector3(90, 6.4, 0), 3.0], [Vector3(-30, 7.0, -40), Vector3(-8, 0, -84), Vector3(-22, 6.0, -42), Vector3(0, 0, -84), 3.0]]:
				var at := 0.0
				while at < 1.0:
					t.hud.stick = Vector2(0, -1) if float(leg[4]) == 3.6 else Vector2.ZERO
					t.film = [(leg[0] as Vector3).lerp(leg[2], at), (leg[1] as Vector3).lerp(leg[3], at)]
					await get_tree().process_frame
					at += get_process_delta_time() / float(leg[4])
		"tour":       # a slow flight over the field and up to the gate
			for i in 5:
				put(men[i], Vector2(-9 + i * 3.1, -11 - (i % 2) * 2.0))
			for leg: Array in [[Vector3(-26, 9.5, -27), Vector3(6, 2, 2), Vector3(-16, 6.5, -24), Vector3(14, 2.5, 4), 4.0], [Vector3(50, 2.6, -8), Vector3(90, 6, 0), Vector3(68, 3.2, -5), Vector3(90, 6, 1), 4.0], [Vector3(20, 2.4, 22), Vector3(34, 1.6, 42), Vector3(25, 2.0, 25), Vector3(40, 1.6, 42), 3.0]]:
				var at := 0.0
				while at < 1.0:
					t.film = [(leg[0] as Vector3).lerp(leg[2], at), (leg[1] as Vector3).lerp(leg[3], at)]
					await get_tree().process_frame
					at += get_process_delta_time() / float(leg[4])
		"bush":       # he runs into a bush, the foe loses him, he comes out with a blow
			me["bot"] = false
			t.auto = false
			t.hud.visible = true
			t.hud.stick = Vector2.ZERO
			var b: Vector2 = TrojanLayout.BUSHES[1]
			put(me, b + Vector2(-7.0, 0.6))
			put(foe, b + Vector2(5.4, 0.5))
			var mate: Dictionary = men.filter(func(u): return u["f"] != f)[0]
			put(mate, b + Vector2(-6.0, 3.0))
			f.holder.rotation.y = PI * 0.5
			g.holder.rotation.y = -PI * 0.5
			t.cam_to = f.holder.position
			t.pitch = -0.16
			await wait(0.5)
			t.hud.stick = Vector2(0, -1)
			while f.holder.position.x < b.x - 0.4:
				await get_tree().process_frame
			t.hud.stick = Vector2.ZERO
			await wait(1.6)
			t.film = [Vector3(b.x + 7.5, 2.6, b.y + 4.5), Vector3(b.x, 1.2, b.y)]      # as the other side sees it
			t.me = foe
			await wait(1.6)
			t.me = me
			t.film = []
			t.yaw = PI * 0.5
			await wait(0.5)
			t.hud.stick = Vector2(0, -1)
			while f.holder.position.x < g.holder.position.x - 2.0:
				await get_tree().process_frame
			t.hud.stick = Vector2.ZERO
			t._press("strike")
			await wait(1.6)
		"steps":      # leaves fly up from under his feet: through a bush, and over one that is torn down
			me["bot"] = false
			t.auto = false
			t.hud.visible = false
			var b: Vector2 = TrojanLayout.BUSHES[1]
			for i in men.size():
				put(men[i], b + Vector2(-30, i * 2.0))
			for way: float in [1.0, -1.0]:
				put(me, b + Vector2(-3.6 * way, 0.5))
				f.holder.rotation.y = PI * 0.5 * way
				t.film = [Vector3(b.x + 0.6, 1.5, b.y + 5.0), Vector3(b.x, 0.75, b.y)]
				await wait(0.3)
				while (f.holder.position.x - b.x) * way < 3.4:
					f.walk(Vector3(way, 0, 0), get_process_delta_time(), 3.4, true, true)
					await get_tree().process_frame
				await wait(0.5)
				if way > 0.0:
					t.ruin.burst(Vector3(b.x + 1.2, 0, b.y), 1.2, Vector3(b.x + 3.0, 0, b.y))
					await wait(1.0)
		"bushes":     # the same field with them, and one from near
			for i in 5:
				put(men[i], Vector2(-9 + i * 3.1, -11 - (i % 2) * 2.0))
			t.film = [Vector3(-26, 9.5, -27), Vector3(6, 2.0, 2)]
			await wait(0.6)
			var c: Vector2 = TrojanLayout.BUSHES[3]
			put(men[0], c + Vector2(-3.0, -1.2))
			men[0]["f"].holder.rotation.y = -PI * 0.5
			t.film = [Vector3(c.x - 8.5, 2.4, c.y - 4.0), Vector3(c.x, 1.3, c.y)]
			await wait(0.6)
		"edge":       # up to the enemy's wall: the dodge button goes out, and comes back when he turns
			t.hud.visible = true
			t.film = []
			t.auto = false
			me["bot"] = false
			put(me, Vector2(66, 13.6))
			put(foe, Vector2(40, 40))
			f.holder.rotation.y = PI * 0.5
			t.yaw = PI * 0.5
			t.cam_to = f.holder.position
			for step in [[0.5, -1.0, false], [1.2, -1.0, true], [2.0, -1.0, false], [0.9, -0.3, true], [0.3, 1.0, false], [1.6, 1.0, true]]:
				t.hud.stick = Vector2(0, step[1])
				await wait(0.1)
				if step[2]:
					me["roll_cd"] = 0.0
					t._press("roll")
				await wait(step[0])
				me["roll_cd"] = 0.0
		"cart":
			var d: Dictionary = men.filter(func(u): return u["f"] != f and not t.shooter(u))[0]
			t.rider = d
			t._seat(d["f"], true)
			d["bot"] = true
			var l: Array = [me] + men.filter(func(u): return u["f"] != f and u["f"] != d["f"]).slice(0, 2)
			var way := ["push_low", "push_arms", "push_steady"]
			for i in 3:
				put(l[i], t.moves.spot(i))
				k.pick = way[i]
				t.moves.lean(l[i], i)
			var t0 := 0.0
			while t0 < 6.0:
				var s := t.moves._on_cart(4.0 - t0 * 1.2, -7.0)
				var c := t.moves._on_cart(0, -3.2)
				t.film = [Vector3(s.x, 2.0, s.y), Vector3(c.x, 1.2, c.y)]
				t0 += minf(get_process_delta_time(), 0.1)
				await get_tree().process_frame
	get_tree().quit()

## Nobody rolls or flips into a wall, an enemy castle or off the field (Yahya, Jan 2 2027): hundreds of dodges by
## walls, gates, corners, towers and the field's edge, both teams; where there is no room the button is out.
## The big bushes: who stands in one is not seen, and when he is.
func _bushes() -> void:
	t.live = true
	quiet()
	var me := t.me
	var f: Fighter3D = me["f"]
	var foe := find(1, func(u): return not t.shooter(u))
	var bow := find(1, func(u): return t.shooter(u))
	var mate := find(0, func(u): return u["f"] != f)
	var c := t.cover
	var all: Array = TrojanLayout.BUSHES
	var far := Vector2(0, 50)
	for u in t.units:
		put(u, far + Vector2(float(u["i"]) * 2.0, 3.0 if u["team"] == 0 else -3.0))
	check("as many bushes on both sides, each the mirror of another", all.size() >= 20 and all.all(func(p): return all.any(func(q): return q.distance_to(Vector2(-p.x, p.y)) < 0.02)))
	check("no bush on a road, in the river, in a castle or round a stone", all.all(func(p): return TrojanMap.in_castle(p) < 0 and not TrojanMap.in_river(p) \
		and not TrojanMap.blocks.any(func(b): return p.distance_to(Vector2(b[0].x, b[0].y)) < float(b[1]) + 1.6)))
	for p: Vector2 in all:
		for q: Array in TrojanMap.blocks:
			if p.distance_to(q[0]) < float(q[1]) + 1.6:
				print("      bush ", p, " stands in ", q)
	check("one can walk to the middle of every bush", all.all(func(p): return TrojanMap.step(p + Vector2(0, 0.2), p, 0.0, 0).distance_to(p) < 0.05))
	check("each is taller than a man and wider than he", c.bushes.all(func(b):
		var box := (b["parts"][0] as MeshInstance3D).mesh.get_aabb().size
		return box.y > 2.4 and box.x > 3.2))
	var b: Vector2 = all[5]
	put(me, b)
	put(mate, b + Vector2(5, 0))
	put(foe, b + Vector2(9, 0))
	put(bow, b + Vector2(0, 14))
	await wait(0.15)
	check("the leaves need a blink to close", not c.hidden(me))
	await wait(0.4)
	check("then he is hidden", c.hidden(me) and c.inside(me) == 5)
	check("the other side does not see him, his own does", not c.sees(foe, me) and not c.sees(bow, me) and c.sees(mate, me))
	check("he himself and his mates stay drawn", f.holder.visible and (mate["f"] as Fighter3D).holder.visible)
	check("the bush thins before his eyes, the others do not", float(c.bushes[5]["thin"]) < 0.9 and float(c.bushes[1]["thin"]) == 1.0)
	for u: Dictionary in [foe, bow]:
		u["foe"] = me
		u["bot"] = true
		t._foes(u)
	check("he is no foe to the computer's men", not t._foes(foe).any(func(o): return o["f"] == f) and not t._foes(bow).any(func(o): return o["f"] == f))
	t._bot(foe, 0.01)
	t._bot(bow, 0.01)
	check("who was after him loses him", (foe["foe"] as Dictionary).get("f") != f and (bow["foe"] as Dictionary).get("f") != f)
	quiet()
	put(foe, b + Vector2(3.6, 0))
	check("no blade finds him from outside", t._mark(foe, 4.2).get("f") != f)
	check("nor an ultimate", t.ult.target(foe).get("f") != f)
	put(foe, b + Vector2(2.2, 0))
	check("who comes right up to him finds him", c.sees(foe, me) and t._mark(foe, 4.2).get("f") == f)
	put(foe, b + Vector2(9, 0))
	f.hp = f.max_hp
	f.take(5.0, foe["f"])
	await wait(0.1)
	check("a blow he takes shows him", not c.hidden(me) and c.sees(foe, me))
	await wait(TrojanCover.SEEN_FOR + 0.2)
	check("and he is gone again", c.hidden(me))
	while not f.can_act():
		await wait(0.1)
	t._strike(me, "strike")
	await wait(1.1)          # the slowest of his cuts falls after 0.85 s
	check("a blow he gives shows him too", not c.hidden(me))
	# the other way round: what the hero sees
	put(me, b + Vector2(7, 0))
	put(foe, b)
	await wait(0.6)
	check("an enemy in a bush is not drawn", c.hidden(foe) and not (foe["f"] as Fighter3D).holder.visible)
	t.cam.look_at((foe["f"] as Fighter3D).chest())
	check("the sight does not catch on him", t.aim_point().distance_to((foe["f"] as Fighter3D).chest()) > 1.0)
	put(me, b + Vector2(1.0, 0))
	await wait(0.1)
	check("two in one bush see each other", c.sees(me, foe) and (foe["f"] as Fighter3D).holder.visible)
	put(me, b + Vector2(7, 0))
	await wait(0.5)
	(foe["f"] as Fighter3D).take(999.0, f)
	await wait(0.2)
	check("a fallen man is always seen", (foe["f"] as Fighter3D).holder.visible)
	await wait(0.5)
	c.heard.clear()
	put(mate, b + Vector2(-2.4, 0))
	await wait(0.1)
	for i in 30:
		(mate["f"] as Fighter3D).holder.position.x += 0.16
		await get_tree().process_frame
	check("leaves rustle as one goes in, moves and comes out", int(c.heard.get("tbush", 0)) == 2 and int(c.heard.get("tleaves", 0)) >= 2)
	print("BUSHES %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

func _edges() -> void:
	t.live = true
	quiet()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.get("seed", 1))
	var did := 0
	var none := 0
	var wrong := []
	var deep := 0.0
	var where := ""
	var short := 9.0
	for round in 70:
		for u in t.units:
			var f: Fighter3D = u["f"]
			var m := 1.0 if rng.randf() < 0.5 else -1.0
			var z := 1.0 if rng.randf() < 0.5 else -1.0
			var spots := [Vector2(rng.randf_range(83.5, 86.6), rng.randf_range(-18, 18)), Vector2(rng.randf_range(88, 103), rng.randf_range(19.4, 22)),
				Vector2(rng.randf_range(20, 103), rng.randf_range(52, 56)), Vector2(rng.randf_range(100, 104), rng.randf_range(22, 56)),
				Vector2(rng.randf_range(82, 86), rng.randf_range(-3.5, 3.5)), Vector2(43 + rng.randf_range(-6, 6), 15 + rng.randf_range(-5, 5)),
				Vector2(43 + rng.randf_range(-2.5, 2.5), 15 + rng.randf_range(-2.5, 2.5))]
			if u["team"] == (0 if m < 0 else 1):
				spots.append(Vector2(rng.randf_range(90, 103), rng.randf_range(-15, 15)))
				spots.append(Vector2(rng.randf_range(89.5, 92), rng.randf_range(-5, 5)))
			var p: Vector2 = spots[rng.randi() % spots.size()] * Vector2(m, z)
			var y := TrojanMap.height(p) if TrojanMap.height(p) >= TrojanMap.TOP else 0.0
			if y == 0.0 and TrojanMap.height(p) > 0.0:
				p.y += 9.0 * z
			p = TrojanMap.step(p, p, y, u["team"])
			put(u, p)
			u["y"] = y
			u["vy"] = 0.0
			f.holder.position.y = y
			f.hp = f.max_hp
			u["roll_cd"] = 0.0
			t.kinds.pick = TrojanKinds.DODGES.keys()[rng.randi() % TrojanKinds.DODGES.size()]
			u["from"] = [p, y]
			if t.moves.roll(u, Vector2.from_angle(rng.randf() * TAU), Vector2.from_angle(rng.randf() * TAU)):
				did += 1
				short = minf(short, u["roll_far"])
			else:
				none += 1
		var left := 1.25
		while left > 0.0:
			await get_tree().process_frame
			left -= 0.05
			for u in t.units:
				var f: Fighter3D = u["f"]
				var p := t.flat(u)
				var c := TrojanMap.in_castle(p)
				if absf(p.x) > 104.01 or absf(p.y) > 56.01 or (c >= 0 and c != int(u["team"])) or (float(u["from"][1]) > 4.0 and float(u["y"]) < 4.0 and float(u["roll_t"]) >= 0.0):
					if wrong.size() < 6:
						wrong.append([f.id, u["roll_kind"], u["from"], p, snappedf(u["y"], 0.1)])
				if float(u["roll_t"]) < 0.0:
					continue
				var sk: Skeleton3D = f.holder.get_meta("skel")
				var x := f.holder.global_transform * Char3D._chain(sk, f.holder)
				for n in ["Head", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "Hips"]:
					var v := x * sk.get_bone_global_pose(Char3D.bone(sk, n)).origin
					for w: Array in TrojanMap.WALLS:
						var mid: Vector3 = w[0]
						for zz in [1.0, -1.0]:
							var q := (v - Vector3(mid.x * signf(v.x), mid.y, mid.z * zz)).abs()
							var h: Vector3 = (w[1] as Vector3) * 0.5
							var in_ := minf(h.x - q.x, h.z - q.z)
							if q.y < h.y and in_ > deep:
								deep = in_
								where = "%s %s %s %s from %s" % [f.id, u["roll_kind"], n, v.snapped(Vector3.ONE * 0.1), u["from"][0]]
	check("%d dodges by the walls and edges (%d more refused, shortest %.1f m): nobody where he may not be %s" % [did, none, short, wrong], wrong.is_empty() and did > 100 and none > 50)
	check("no head, hand or foot in a castle wall: %.2f m %s" % [deep, where], deep < 0.25)
	# the button goes out before the wall and comes back when he turns away
	var me := t.me
	put(me, Vector2(-86.0, 13.6))
	(me["f"] as Fighter3D).holder.rotation.y = -PI * 0.5
	t.stick = Vector2.ZERO
	me["roll_cd"] = 0.0
	await wait(0.2)
	check("before the wall the button is out", t.moves.room(me, t.dodge_way()) < TrojanMoves.ROLL_LEAST and not t.moves.roll(me, t.dodge_way()))
	(me["f"] as Fighter3D).holder.rotation.y = PI * 0.5
	check("turned away it is back", t.moves.room(me, t.dodge_way()) > 4.0)
	print("edges: %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## What breaks stays broken, and what each kind of fighter can do.
func _ruins() -> void:
	t.live = true
	quiet()
	check("both bridges stand at the start", TrojanMap.fallen == [false, false])
	check("every thing on the field is whole", t.ruin.gone.count(0) == TrojanLayout.THINGS.size())
	# how long one thing takes to come apart, kind by kind
	for kind: String in ["rock", "column", "wall", "gateway", "olive", "cypress", "rack", "flag"]:
		for i in TrojanLayout.THINGS.size():
			if TrojanLayout.THINGS[i][0] == kind and t.ruin.gone[i] == 0:
				var c: Vector2 = TrojanLayout.THINGS[i][1]
				t.film = [Vector3(c.x + 6, 4, c.y + 6), Vector3(c.x, 1, c.y)]
				await wait(0.4)
				t.ruin.falls.said["slow"] = 0.0
				var was_ := Time.get_ticks_usec()
				t.ruin.fell(i, Vector3(c.x + 1, 0, c.y))
				var took := (Time.get_ticks_usec() - was_) / 1000.0
				await wait(1.5)
				print("   %s: %.1f ms at the blow, %.1f ms the longest cut after it" % [kind, took, t.ruin.falls.said["slow"]])
				break
	await wait(6.0)
	check("the pieces came to rest and are one mesh again", t.ruin.falls.heaps.is_empty() and t.ruin.falls.leans.is_empty() and t.ruin.falls.wrecks.size() >= 6)
	# an archers' tower takes two great blows, and then nobody stands on it any more
	var k_ := 3
	var c_: Vector2 = TrojanMap.TOWERS[k_]
	var up_: Dictionary = t.units.filter(func(u: Dictionary) -> bool: return u["team"] == 1)[1]
	t.film = [Vector3(c_.x + 9, 6, c_.y + 9), Vector3(c_.x, 3, c_.y)]
	put(up_, c_ + Vector2(0.4, 0.4))
	await wait(0.6)
	check("he stands on the tower (%.1f)" % up_["y"], float(up_["y"]) > TrojanMap.TOP - 0.3)
	t.ruin.burst(Vector3(c_.x - 2, 0, c_.y), 3.0)
	await wait(1.0)
	check("one blow does not bring a tower down", not TrojanMap.down[k_] and float(up_["y"]) > TrojanMap.TOP - 0.3)
	t.ruin.falls.said["slow"] = 0.0
	var was2 := Time.get_ticks_usec()
	t.ruin.burst(Vector3(c_.x - 2, 0, c_.y), 3.0)
	var took2 := (Time.get_ticks_usec() - was2) / 1000.0
	await wait(3.0)
	print("   tower: %.1f ms at the blow, %.1f ms the longest cut, %d pieces at most" % [took2, t.ruin.falls.said["slow"], t.ruin.falls.said["most"]])
	check("the second does, and he falls with it (%.1f)" % up_["y"], TrojanMap.down[k_] and TrojanMap.height(c_) == 0.0 and float(up_["y"]) < 0.3)
	check("no shooter wants to climb it now", t._perch({"f": up_["f"], "i": 2, "team": 1, "spear": null}, c_) != c_)
	check("its sign is gone", not t.signs.offers(c_ + Vector2(2, 1), 1).any(func(o: Array) -> bool: return o[0] == "tower"))
	await wait(4.0)
	# flags on the roads, fire bowls and bushes
	var had := t.ruin.timber.loose_ones.size()
	for what: String in ["pole", "brazier", "bush"]:
		for o: Dictionary in t.ruin.timber.loose_ones.duplicate():
			if o["kind"] == what:
				t.ruin.burst(Vector3(o["at"].x + 0.5, 0, o["at"].y), 1.0)
				break
	await wait(4.0)
	check("flags, bowls and bushes break too (%d of %d left)" % [t.ruin.timber.loose_ones.size(), had], t.ruin.timber.loose_ones.size() <= had - 3 and t.cover.torn.size() == 1)
	check("nothing is still falling (%d, %d, %d) %s" % [t.ruin.timber.trees.size(), t.ruin.timber.flags.size(), t.ruin.timber.shaken.size(), str(t.ruin.timber.trees.map(func(q): return [q["a"], q["w"], q["sag"], q["v"]]))], t.ruin.timber.trees.is_empty() and t.ruin.timber.flags.is_empty() and t.ruin.timber.shaken.is_empty())
	# feet push small stones
	var me := t.me
	var run := Vector2(-60, -6)
	for k in 14:
		t.ruin.rubble("brown", Vector3(run.x + k * 0.3, 0.3, run.y), Vector3.ZERO)
	await wait(2.5)
	t.ruin.said["kicked"] = 0
	for k in 20:
		put(me, run + Vector2(-0.6 + k * 0.3, 0))
		await wait(0.05)
	check("a runner pushes small stones on (%d)" % t.ruin.said["kicked"], t.ruin.said["kicked"] > 0)
	await wait(2.5)
	check("what flew has come to rest (%d still move)" % t.ruin.fly.size(), t.ruin.fly.size() == 0)
	# and the cart grinds what lies before it
	var w: Dictionary = t.ruin.falls.wrecks[0]
	var far := t.horse.global_position + t.horse.global_transform.basis.z * 1.0
	w["pts"] = PackedVector3Array([far])
	await wait(0.5)
	check("the cart grinds what lies in its way", t.ruin.falls.said["crushed"] == 1 and not t.ruin.falls.wrecks.has(w))
	t.ruin.rubble("plank", Vector3(28, 0.5, 30), Vector3.ZERO)
	var mid := TrojanLayout.BRIDGE
	var east := Vector2(mid.x, mid.y)
	check("dry on the bridge", not TrojanMap.in_river(east) and not TrojanMap.in_river(Vector2(-east.x, east.y)))
	var stood := TrojanMap.blocks.size()
	t.ruin.burst(Vector3(east.x, 0, east.y), 3.0)
	await wait(2.5)
	check("a skill blow breaks the eastern bridge only", TrojanMap.fallen == [false, true])
	check("there he wades now, and not on the other", TrojanMap.in_river(east) and not TrojanMap.in_river(Vector2(-east.x, east.y)))
	# all the rest, one of each after the other
	for i in TrojanLayout.THINGS.size():
		var c: Vector2 = TrojanLayout.THINGS[i][1]
		if String(TrojanLayout.THINGS[i][0]) != "bridge":
			t.ruin.burst(Vector3(c.x, 0, c.y), 1.5)
			if TrojanLayout.THINGS[i][0] == "tower" and t.ruin.gone[i] == 0:
				t.ruin.burst(Vector3(c.x, 0, c.y), 1.5)
			if i % 6 == 0:
				await wait(0.05)
	await wait(3.0)
	var left := []
	for i in TrojanLayout.THINGS.size():
		if t.ruin.gone[i] == 0:
			left.append([i, TrojanLayout.THINGS[i][0]])
	check("everything else breaks too, left: %s" % [left], left.size() == 1 and left[0][1] == "bridge")
	check("nothing that fell stands in the way (%d of %d stops left)" % [TrojanMap.blocks.size(), stood], TrojanMap.blocks.size() < stood)
	await wait(20.0)
	check("it does not come back", t.ruin.gone.count(0) == 1 and TrojanMap.fallen == [false, true])
	# the kinds
	var spear := find(0, func(u: Dictionary) -> bool: return t.kind_of(u) == TrojanTraits.SPEAR)
	var other := find(0, func(u: Dictionary) -> bool: return t.kind_of(u) == TrojanTraits.FOOT)
	var foe: Dictionary = t.units.filter(func(u: Dictionary) -> bool: return u["team"] == 1)[0]
	check("a spearman and a man on foot are here", not spear.is_empty() and not other.is_empty())
	put(foe, Vector2(20, -20))
	foe["speed"] = 6.0
	t.traits.blow(other, foe, false, "")
	check("a sword does not stop a runner", t.traits.pace(foe) == 1.0)
	foe["speed"] = 2.0
	t.traits.blow(spear, foe, false, "")
	check("a spear does not stop a walking man", t.traits.pace(foe) == 1.0)
	foe["speed"] = 6.0
	t.traits.blow(spear, foe, true, "")
	check("nor one behind his shield", t.traits.pace(foe) == 1.0)
	t.traits.blow(spear, foe, false, "")
	check("a spear stops a runner", t.traits.pace(foe) < 0.6)
	await wait(TrojanTraits.HALT + 0.3)
	check("and lets him go again", t.traits.pace(foe) == 1.0)
	check("a man on foot dodges again sooner", t.traits.roll_wait(other) < t.traits.roll_wait(spear))
	check("a man on foot has no armour to hold", not t.traits.holds(other))
	var was: String = other["f"].id
	other["f"].id = Trojan3D.ARMOURED[0]      # the same man as an armoured knight
	other["firm"] = -1.0
	check("armour holds the first blow, not the second", t.traits.holds(other) and not t.traits.holds(other))
	await wait(TrojanTraits.FIRM + 0.5)
	check("after its rest it holds again", t.traits.holds(other))
	other["f"].id = was
	# a new match has the whole map again
	var again := Node3D.new()
	add_child(again)
	TrojanMap.build(again)
	check("in the next match the bridges stand and every stop is back", TrojanMap.fallen == [false, false] and TrojanMap.blocks.size() >= TrojanLayout.BLOCKS.size())
	print("ruins: %d failed" % bad)
	get_tree().quit(1 if bad > 0 else 0)

## --trojan falls: every kind of thing falls away from the blow, lies on the ground and not in it, and loses nothing;
## the boards of a bridge go in one by one and float off with the river; steps in a bush throw leaves.
func _falls() -> void:
	t.live = true
	quiet()
	for u in t.units:
		u["bot"] = false
		put(u, Vector2(-97.0 if u["team"] == 0 else 97.0, -12 + t.units.find(u) % 5 * 5))
	var low := func(n: Node3D) -> float:
		var y := INF
		for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
			if m.mesh is ArrayMesh and m.visible:
				for s in m.mesh.get_surface_count():
					for q: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						y = minf(y, (m.global_transform * q).y)
		return y
	var falls := t.ruin.falls
	var near := func(kind: String) -> Vector2:
		for q: Array in TrojanLayout.THINGS:
			if q[0] == kind and absf((q[1] as Vector2).x) > 20.0 and not TrojanMap.in_river(q[1]) and t.ruin.gone[TrojanLayout.THINGS.find(q)] == 0 and TrojanLayout.THINGS.filter(func(o: Array) -> bool: return o[0] != "flag" and (o[1] as Vector2).distance_to(q[1]) < 5.0).size() == 1:
				return q[1]
		for o: Dictionary in t.ruin.timber.loose_ones:
			if o["kind"] == kind:
				return o["at"]
		return Vector2.INF
	for turn in 2:
		for kind: String in ["rack", "brazier", "column", "rock", "wall", "tower", "pole"]:
			var c: Vector2 = near.call(kind)
			var side := Vector2.from_angle(t.rng.randf() * TAU)
			if kind == "wall":
				for q: Array in TrojanLayout.THINGS:
					if q[1] == c:
						side = Vector2(sin(q[2]), cos(q[2])) * (1.0 if turn else -1.0)
			var from := c + side * 3.0
			t.film = [Vector3(c.x + 6, 4, c.y + 6), Vector3(c.x, 1, c.y)]
			await wait(0.3)
			var old := falls.wrecks.size()
			for blow in 2 if kind == "tower" else 1:
				t.ruin.burst(Vector3(c.x + side.x * 1.2, 0, c.y + side.y * 1.2), 1.6 if kind != "tower" else 3.0, Vector3(from.x, 0, from.y))
				await wait(1.5)
			await wait(7.0)
			var mid := Vector2.ZERO
			var n := 0
			var deep := 0.0
			for w: Dictionary in falls.wrecks.slice(old):
				if not is_instance_valid(w["n"]) or kind != "pole" and w["pts"].size() == 3:       # a castle's flag that fell with it
					continue
				deep = minf(deep, low.call(w["n"]))
				for q: Vector3 in w["pts"]:
					mid += Vector2(q.x, q.z)
					n += 1
			mid = mid / maxi(n, 1) - c
			print("   %s at %s, struck from %s, blocks near %s" % [kind, c, side, TrojanMap.blocks.filter(func(q: Array) -> bool: return (q[0] as Vector2).distance_to(c) < 4.0)])
			check("%s: falls away from the blow (%.2f m, %d pieces)" % [kind, mid.dot(-side), n], n > 0 and mid.dot(-side) > 0.1)
			check("%s: lies on the ground (%.2f)" % [kind, deep], deep > -0.25)
	# the bridge
	var east := TrojanLayout.BRIDGE
	t.film = [Vector3(east.x + 9, 4, east.y + 6), Vector3(east.x, 0, east.y)]
	await wait(0.3)
	t.ruin.burst(Vector3(east.x, 0, east.y), 3.0, Vector3(east.x - 5, 0, east.y - 4))
	var times := {}
	var clock := 0.0
	while clock < 12.0:
		await get_tree().process_frame
		clock += get_process_delta_time()
		for r: Dictionary in t.ruin.timber.rafts:
			if r["wet"] and not times.has(r["n"]):
				times[r["n"]] = clock
	var when := times.values()
	when.sort()
	check("the boards go in one after the other (%d boards in %.1f s)" % [when.size(), when.back() - when.front()], when.size() > 8 and when.back() - when.front() > 1.5)
	var on := 0
	var far := 0.0
	for r: Dictionary in t.ruin.timber.rafts:
		var p := Vector2((r["n"] as Node3D).position.x, (r["n"] as Node3D).position.z)
		far = maxf(far, r["s"])
		if absf(float(r["off"])) < TrojanWater.HALF - 0.2 and absf((r["n"] as Node3D).position.y - TrojanWater.FACE) < 0.35:
			on += 1
		else:
			print("   off: ", p, " y ", (r["n"] as Node3D).position.y, " wait ", r["wait"], " s ", r["s"], " off ", r["off"])
	check("they float on the river (%d of %d)" % [on, t.ruin.timber.rafts.size()], on >= t.ruin.timber.rafts.size() - 1)
	check("and go down it (%.0f m past the bridge)" % (far - TrojanTimber._on_river(east).x), far - TrojanTimber._on_river(east).x > 8.0)
	# leaves from under the feet
	var b: Vector2 = TrojanLayout.BUSHES[1]
	put(t.me, b + Vector2(-3, 0))
	t.film = []
	await wait(0.3)
	var steps := int(t.cover.heard.get("step", 0))
	for i in 40:
		put(t.me, b + Vector2(-3 + i * 0.15, 0))
		await get_tree().process_frame
	check("steps in a bush throw leaves (%d)" % (int(t.cover.heard.get("step", 0)) - steps), int(t.cover.heard.get("step", 0)) - steps >= 4)
	print("falls: %d failed" % bad)
	get_tree().quit(bad)
