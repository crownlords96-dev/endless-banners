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
