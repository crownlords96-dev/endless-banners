class_name TrojanHud
extends Control
## What the player sees over the Trojan Horse field: the horse's way home at the top, the clock,
## the map with his team-mates on the right (a touch opens it large, to put signs on it), the
## signals, the buttons and the commander's ultimate.

var host: Trojan3D
var font: Font
var art := {}
var stick := Vector2.ZERO
var stick_id := -1
var stick_from := Vector2.ZERO
var look_id := -1
var down := {}               # finger -> button
var pops: Array = []
var ground: Texture2D
var wide := false            # the large map is open
var spot := Vector2.INF      # the place touched on it
var offers: Array = []
var say_t := 0.0             # the quick signals stay open so long
var ult_art := {}
var stage: TrojanStage       # the best three, at the end

const ICON := {"attack": "attack", "heavy": "heavy", "skill": "skill", "guard": "guard", "exit": "exit", "again": "again"}
## (the stick, the blows, the skill, the guard and the ring of the ultimate stay as in the Arena: Yahya, Jan 2)
const OWN_ART := ["ride", "spear", "roll", "rescue", "mic_on", "mic_off",
	"signal", "map_close", "exit", "again", "say", "say_on", "map_frame", "win_title", "lose_title", "win_plate", "win_panel", "win_crown",
	"ic_sword", "ic_horse", "ic_shield", "ic_wheel", "ic_best"]
const C_ME := Color("#ffd76a")
const C_US := Color("#58aaff")
const C_THEM := Color("#ff5a48")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://assets/fonts/cinzel_bold.tres")
	ground = load(TrojanMap.DIR + "ground.jpg")
	for nm in ["attack", "heavy", "guard", "skill", "shoot", "exit", "again", "stick_base", "stick_knob", "crosshair", "attack_" + host.hero_id]:
		var p := "res://assets/art/b3d/%s.png" % nm
		if ResourceLoader.exists(p):
			art[nm] = load(p)
	# this mode's own buttons and end page, as soon as their pictures are there (assets/art/b3d/trojan/)
	for nm: String in OWN_ART:
		var p := "res://assets/art/b3d/trojan/%s.png" % nm
		if ResourceLoader.exists(p):
			art[nm] = load(p)

func s() -> float:
	return size.y / 540.0

## The buttons of this moment: name -> Rect2.
func buttons() -> Dictionary:
	var k := s()
	var w := size.x
	var h := size.y
	var out := {"exit": Rect2(12 * k, 10 * k, 42 * k, 42 * k)}
	if host.over != "":
		if host.over_t > 1.4:
			out["again"] = Rect2(w - 132 * k, h - 120 * k, 88 * k, 88 * k)
			out["exit"] = Rect2(44 * k, h - 120 * k, 88 * k, 88 * k)
		return out
	if wide:
		out.clear()
		var r := _wide()
		out["map_close"] = Rect2(r.end.x + 34 * k, r.position.y - 30 * k, 46 * k, 46 * k)
		for i in offers.size():
			out["offer%d" % i] = _offer_rect(i)
		return out
	out["map"] = _small()
	out["signal"] = Rect2(12 * k, 60 * k, 42 * k, 42 * k)
	out["mic"] = Rect2(10 * k, 108 * k, 48 * k, 52 * k)
	if say_t > 0.0:
		for i in TrojanSign.QUICK.size():
			out["say_" + TrojanSign.QUICK[i]] = Rect2(64 * k, (58 + i * 45) * k, 204 * k, 43 * k)
	if not host.alive(host.me):
		return out
	if host.riding(host.me):
		out["ride"] = Rect2(w - 196 * k, h - 122 * k, 180 * k, 96 * k)
	else:
		out["attack"] = Rect2(w - 142 * k, h - 142 * k, 108 * k, 108 * k)
		out["heavy"] = Rect2(w - 250 * k, h - 100 * k, 80 * k, 80 * k)
		out["skill"] = Rect2(w - 128 * k, h - 240 * k, 80 * k, 80 * k)
		out["guard"] = Rect2(w - 236 * k, h - 206 * k, 80 * k, 80 * k)
		out["roll"] = Rect2(w - 332 * k, h - 88 * k, 72 * k, 72 * k)
		if not (host.me["aid"] as Dictionary).is_empty() or not host.moves.fallen(host.me).is_empty():
			out["rescue"] = Rect2(w - 338 * k, h - 276 * k, 172 * k, 60 * k)      # by the thumb, so that the two bodies stay in sight
		elif int(host.me["push"]) >= 0:
			pass
		elif host.can_mount(host.me):
			out["ride"] = Rect2(w * 0.5 - 90 * k, h * 0.67, 180 * k, 96 * k)
		elif not host.rack_near(host.me).is_empty():
			out["spear"] = Rect2(w * 0.5 - 84 * k, h * 0.65, 168 * k, 112 * k)
		if TrojanUlt.has(host.hero_id):
			out["ult"] = Rect2(w - 348 * k, h - 184 * k, 84 * k, 84 * k)
	return out

func _input(e: InputEvent) -> void:
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenTouch:
		_finger(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position, e.relative)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_finger(99, e.position, e.pressed)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag(99, e.position, e.relative)

func _finger(id: int, p: Vector2, on: bool) -> void:
	if not on:
		if down.has(id):
			host.held.erase(down[id])
			down.erase(id)
		if id == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		if id == look_id:
			look_id = -1
		return
	var b := buttons()
	for nm: String in b:
		var r: Rect2 = b[nm]
		if r.grow(5 * s()).has_point(p):
			down[id] = nm
			host.held[nm] = true
			host._press(nm)
			if nm == "guard":
				Sfx.play("guard_up")
			elif not nm in ["attack", "heavy", "skill", "ult", "map", "map_close", "spear"]:
				TrojanSound.tap()
			return
	if wide:
		var r := _wide()
		if r.has_point(p):
			spot = Vector2((p.x - r.position.x) / r.size.x * 220.0 - 110.0, (p.y - r.position.y) / r.size.y * 112.0 - 56.0)
			offers = host.signs.offers(spot, host.me["team"])
			Sfx.play("plate_click")
		else:
			open_map(false)
		return
	if p.x < size.x * 0.42 and stick_id < 0:
		stick_id = id
		stick_from = p
	elif look_id < 0:
		look_id = id

func _drag(id: int, p: Vector2, rel: Vector2) -> void:
	if id == stick_id:
		stick = ((p - stick_from) / (62.0 * s())).limit_length(1.0)
	elif id == look_id or (down.get(id, "") in ["attack", "heavy", "skill"]):
		host.look(rel / s())

func number(at: Vector3, dmg: float, head: bool, blocked: bool) -> void:
	pops.append([at, "%d" % roundi(dmg), 0.0, head, blocked])

func open_map(on: bool) -> void:
	wide = on
	spot = Vector2.INF
	offers = []
	say_t = 0.0
	if on:                       # the thumbs leave the field
		stick_id = -1
		look_id = -1
		stick = Vector2.ZERO
		for id in down:
			if down[id] != "map":
				host.held.erase(down[id])
	TrojanSound.tap("tmap", -4.0)

func take_offer(i: int) -> void:
	if i < offers.size() and host.signs.send(host.me, offers[i][0], offers[i][1]):
		open_map(false)

func _process(dt: float) -> void:
	say_t = maxf(0.0, say_t - dt)
	if host.over != "" and wide:
		open_map(false)
	if host.over != "" and stage == null and host.over_t > 0.5:
		stage = TrojanStage.new()
		stage.setup(host, self)
	if host.over != "":
		_ring_end()
		var pg := "res://assets/art/b3d/trojan/%s.webp" % ("win_loop" if host.over == "VICTORY" else "lose_loop")
		if back == null and ResourceLoader.exists(pg):       # brought in beside the game, so nothing stops
			if not asked:
				asked = ResourceLoader.load_threaded_request(pg) == OK
			elif ResourceLoader.load_threaded_get_status(pg) == ResourceLoader.THREAD_LOAD_LOADED:
				back = ResourceLoader.load_threaded_get(pg)
	for p in pops:
		p[2] += dt
	pops = pops.filter(func(p): return p[2] < 0.9)

func words(t: String, at: Vector2, px: float, c: Color, mid := true, edge := 5) -> void:
	var fs := int(px * s())
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5 if mid else 0.0, 0)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(edge * s()), Color(0.1, 0.05, 0.02, 0.9 * c.a))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

## A picture as large as the rect allows, never squeezed.
func fit(nm: String, r: Rect2, c := Color.WHITE) -> void:
	var t: Texture2D = art[nm]
	var z := minf(r.size.x / t.get_width(), r.size.y / t.get_height())
	var q := t.get_size() * z
	draw_texture_rect(t, Rect2(r.get_center() - q * 0.5, q), false, c)

## The rope frame round a map: its opening lies exactly on the map.
func _frame(r: Rect2) -> void:
	if art.has("map_frame"):
		var w := r.size.x / 0.883
		var h := r.size.y / 0.787
		draw_texture_rect(art["map_frame"], Rect2(r.position - Vector2(w * 0.057, h * 0.101), Vector2(w, h)), false)

func plate(r: Rect2, c := Color(0.16, 0.09, 0.05, 0.82), e := Color("#d9a94e")) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = e
	b.set_border_width_all(int(maxf(1.0, 2 * s())))
	b.set_corner_radius_all(int(7 * s()))
	draw_style_box(b, r)

func _draw() -> void:
	if host == null or host.units.is_empty():
		return
	if host.over != "" and host.over_t > 0.35:      # the end page stands alone
		_end()
		return
	_tags()
	_signs()
	_strip()
	if not wide:
		_draw_map(_small(), s())
		_frame(_small())
		_news()
	_mine()
	_keys()
	if wide:
		_big_map()
	for p in pops:
		if not host.cam.is_position_behind(p[0]):
			var q: Vector2 = host.cam.unproject_position(p[0] + Vector3(0, 0.6 + p[2], 0)) * _ratio()
			words(p[1], q + Vector2(46 * s(), 0), 26 if p[3] else 20, Color("#ffcf4a") if p[3] else (Color("#b9c4d0") if p[4] else Color("#fff3e0")))
	if host.over != "":
		_end()

func _ratio() -> Vector2:
	return size / Vector2(host.vp.size)

## Names and health over heads: team-mates round him, and an enemy only once he is close to him.
const TAG_FOE := 8.5
const TAG_MATE := 20.0

func _tags() -> void:
	var k := s()
	_fallen()
	for u in host.units:
		if not host.alive(u) or (u["f"] == host.me["f"]):
			continue
		var f: Fighter3D = u["f"]
		var p := f.holder.global_position + Vector3(0, float(f.holder.get_meta("def", {}).get("height", 2.2)) + 0.45, 0)
		var d := host.cam.global_position.distance_to(p)
		if d > 46.0 or host.cam.is_position_behind(p):
			continue
		var q := host.cam.unproject_position(p) * _ratio()
		var us: bool = u["team"] == host.me["team"]
		# an enemy's bar opens only when the hero comes near him (Yahya, Jan 2 2027)
		var near := host.flat(u).distance_to(host.flat(host.me))
		var seen := smoothstep(TAG_FOE + 1.5, TAG_FOE - 1.0, near) if not us else smoothstep(TAG_MATE + 3.0, TAG_MATE, near)
		if seen <= 0.01 or not host.cover.sees(host.me, u):
			continue
		var z := clampf(14.0 / d, 0.45, 1.0)
		var w := 62 * k * z
		draw_rect(Rect2(q.x - w * 0.5 - 1, q.y - 1, w + 2, 6 * k * z + 2), Color(0.08, 0.04, 0.02, 0.8 * seen))
		_life_bar(f, Rect2(q.x - w * 0.5, q.y, w, 6 * k * z), C_US if us else C_THEM, seen)
		if d < 26.0:
			if us and host.voice.speaks(u["name"]):
				for i in 3:
					draw_arc(q + Vector2(w * 0.5 + 6 * k, 3 * k), (4 + i * 4) * k * z, -0.8, 0.8, 8, Color("#8dff9a"), 2 * k * z, true)
			words(u["name"], q - Vector2(0, 4 * k), 12 * maxf(z, 0.75), Color(Color("#dcecff") if us else Color("#ffd9d2"), seen), true, 4)

## The way home: the horse between the two castles, and the clock under it.
func _strip() -> void:
	var k := s()
	var w := 330 * k
	var x0 := size.x * 0.5 - w * 0.5
	var y := 30 * k
	var h := host.share()
	plate(Rect2(x0 - 30 * k, 10 * k, w + 60 * k, 40 * k))
	draw_rect(Rect2(x0, y - 4 * k, w * h, 8 * k), C_US.darkened(0.15))
	draw_rect(Rect2(x0 + w * h, y - 4 * k, w * (1 - h), 8 * k), C_THEM.darkened(0.15))
	draw_line(Vector2(size.x * 0.5, y - 7 * k), Vector2(size.x * 0.5, y + 7 * k), Color("#fff1cf"), 2 * k)
	# the two half-way lines; a shut one glows and counts
	for t in 2:
		var m := 0.25 if t == 0 else 0.75
		var c: Color = C_US if t == 0 else C_THEM
		var on: bool = host.hold.left[t] > 0.0
		draw_line(Vector2(x0 + w * m, y - 9 * k), Vector2(x0 + w * m, y + 9 * k), c.lightened(0.5) if on else Color("#fff1cf", 0.55), (4 if on else 2) * k)
		if on:
			words("SHUT %d" % ceili(host.hold.left[t]), Vector2(x0 + w * m, 66 * k), 13, c.lightened(0.45))
	if host.guards > 0:
		var gt: int = host.rider["team"] if not host.rider.is_empty() else 0
		var gx := x0 + w * h
		for i in mini(host.guards, 5):
			var ax := gx + (20 + i * 7) * k * (-1.0 if gt == 0 else 1.0)
			var dx := 4 * k * (-1.0 if gt == 0 else 1.0)
			draw_polyline(PackedVector2Array([Vector2(ax - dx, y - 5 * k), Vector2(ax + dx, y), Vector2(ax - dx, y + 5 * k)]), Color("#fff1cf"), 2.4 * k, true)
	for e in [[x0 - 14 * k, C_US], [x0 + w + 14 * k, C_THEM]]:
		_castle(Vector2(e[0], y), 11 * k, e[1])
	_horse(Vector2(x0 + w * h, y), 15 * k)
	var t := int(ceil(host.clock))
	words("%d:%02d" % [t / 60, t % 60], Vector2(size.x * 0.5, 74 * k), 21, Color("#ffe9b8") if t > 60 else Color("#ff8a6a"))

func _castle(c: Vector2, r: float, col: Color) -> void:
	draw_rect(Rect2(c - Vector2(r, r * 0.5), Vector2(r * 2, r * 1.5)), col)
	for i in 3:
		draw_rect(Rect2(c + Vector2(-r + i * r * 0.75, -r), Vector2(r * 0.5, r * 0.6)), col)
	draw_rect(Rect2(c + Vector2(-r * 0.3, r * 0.2), Vector2(r * 0.6, r * 0.8)), Color(0.1, 0.05, 0.03))

func _horse(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#5a3316"))
	draw_arc(c, r, 0, TAU, 28, C_ME, maxf(1.5, r * 0.14), true)
	var pts := PackedVector2Array()
	for p in [[-0.5, 0.6], [-0.42, -0.02], [-0.1, -0.5], [0.0, -0.78], [0.14, -0.52], [0.6, -0.02], [0.46, 0.2], [0.1, 0.02], [0.14, 0.6]]:
		pts.append(c + Vector2(p[0], p[1]) * r)
	draw_colored_polygon(pts, Color("#ffe2a0"))

func _small() -> Rect2:
	var w := 196 * s()
	return Rect2(size.x - w - 24 * s(), 20 * s(), w, w * 112.0 / 220.0)

func _wide() -> Rect2:
	var w := minf(size.x * 0.80, (size.y - 210 * s()) * 220.0 / 112.0)
	var h := w * 112.0 / 220.0
	return Rect2((size.x - w) * 0.5, 54 * s(), w, h)

## The signals offered for the place touched, in a row under the map.
func _offer_rect(i: int) -> Rect2:
	var k := s()
	var n := offers.size()
	var w := minf(268 * k, (size.x - 40 * k) / maxf(1.0, n) - 10 * k)
	var r := _wide()
	return Rect2(size.x * 0.5 + (i - n * 0.5) * (w + 10 * k) + 5 * k, r.end.y + 72 * k, w, 46 * k)

func _big_map() -> void:
	var k := s()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.02, 0.62))
	var r := _wide()
	_draw_map(r, k * r.size.x / (196 * k) * 0.55)
	_frame(r)
	words("TOUCH A PLACE, THEN CHOOSE A SIGNAL" if offers.is_empty() else "SEND TO YOUR TEAM", Vector2(size.x * 0.5, r.end.y + 62 * k), 15, C_ME)
	if spot != Vector2.INF:
		var c := _on_map(r, spot)
		for i in 2:
			draw_arc(c, (9 + i * 6 + 2.0 * sin(Time.get_ticks_msec() * 0.006)) * k, 0, TAU, 32, Color(1, 1, 1, 0.95 - i * 0.4), 2.2 * k, true)
	for i in offers.size():
		var b := _offer_rect(i)
		var on := down.values().has("offer%d" % i)
		if art.has("say"):
			draw_texture_rect(art["say_on" if on and art.has("say_on") else "say"], b, false)
			_says(offers[i][0], b, 16)
			continue
		plate(b.grow(-2 * k) if on else b, Color("#7a2a1c") if not on else Color("#a8452c"), TrojanSign.tint(offers[i][0]))
		_pin(b.position + Vector2(22 * k, 30 * k), 8 * k, TrojanSign.tint(offers[i][0]))
		words(TrojanSign.SAY[offers[i][0]], b.get_center() + Vector2(14 * k, 5 * k), 14 if String(TrojanSign.SAY[offers[i][0]]).length() > 20 else 16, Color("#ffe9b8"))
	var x: Rect2 = buttons()["map_close"]
	if art.has("map_close"):
		fit("map_close", x)
		return
	draw_circle(x.get_center(), 20 * k, Color("#7a2a1c"))
	draw_arc(x.get_center(), 20 * k, 0, TAU, 36, Color("#d9a94e"), 2.5 * k, true)
	for m in [1.0, -1.0]:
		draw_line(x.get_center() + Vector2(-7, -7 * m) * k, x.get_center() + Vector2(7, 7 * m) * k, Color("#ffe9b8"), 3.4 * k, true)

func _on_map(r: Rect2, p: Vector2) -> Vector2:
	return r.position + Vector2((p.x + 110.0) / 220.0 * r.size.x, (p.y + 56.0) / 112.0 * r.size.y)

func _pin(c: Vector2, r: float, col: Color) -> void:
	var tip := c
	var top := c - Vector2(0, r * 1.7)
	draw_colored_polygon(PackedVector2Array([tip, top + Vector2(-r * 0.86, r * 0.45), top + Vector2(r * 0.86, r * 0.45)]), col)
	draw_circle(top, r, col)
	draw_circle(top, r * 0.42, Color("#2a1408"))

## The signs of his team in the field: what is asked there, and how far it is.
func _signs() -> void:
	if host.over != "":
		return
	var k := s()
	for m in host.signs.marks:
		if m["u"]["team"] != host.me["team"]:
			continue
		var at: Vector2 = m["at"]
		var high: bool = m["kind"] in ["ride", "guard", "driver"]
		var p := Vector3(at.x, TrojanMap.height(at) + (10.6 if high else 4.9), at.y)
		if host.cam.is_position_behind(p):
			continue
		var q := host.cam.unproject_position(p) * _ratio()
		if q.x < 40 * k or q.x > size.x - 40 * k or q.y < 84 * k or q.y > size.y - 90 * k:
			continue
		var c := TrojanSign.tint(m["kind"])
		c.a = clampf(float(m["t"]), 0.0, 1.0)
		words(TrojanSign.SAY[m["kind"]], q, 14, c.lightened(0.25))
		words("%d m" % roundi(at.distance_to(host.flat(host.me))), q + Vector2(0, 14 * k), 11, Color(1, 0.95, 0.85, c.a))

## The map: his mates, the horse, the circles, his team's signs. The enemy is not on it.
func _draw_map(r: Rect2, k: float) -> void:
	plate(r.grow(4 * k))
	# the picture starts at (-150, -64) and is 300 m wide; the field shown is 220 x 112
	var px := ground.get_width() / 300.0
	draw_texture_rect_region(ground, r, Rect2(40 * px, 8 * px, 220 * px, 112 * px), Color(0.9, 0.86, 0.8))
	var at := func(p: Vector2) -> Vector2:
		return r.position + Vector2((p.x + 110.0) / 220.0 * r.size.x, (p.y + 56.0) / 112.0 * r.size.y)
	for t in 2:
		var c: Vector2 = at.call(Vector2(TrojanMap.side_x(t) * 99.0, 0))
		_castle(c, 9 * k, C_US if t == 0 else C_THEM)
	for i in TrojanMap.TOWERS.size():
		if TrojanMap.down[i]:
			continue
		var c: Vector2 = at.call(TrojanMap.TOWERS[i])
		draw_rect(Rect2(c - Vector2(3, 3) * k, Vector2(6, 6) * k), Color("#6e4528"))
	for p: Vector2 in TrojanLayout.BUSHES:
		if p in host.cover.torn:
			continue
		draw_circle(at.call(p), 2.6 * k, Color("#2f4a1e"))
		draw_circle(at.call(p), 1.9 * k, Color("#7fae48"))
	for p: Vector2 in TrojanMap.RUNES:
		var on := host.rune_ready(p)
		if on or host.rune_next < Trojan3D.RUNE_WARN:
			draw_circle(at.call(p), 4.5 * k, Color("#2ff0b8") if on else Color(0.2, 0.9, 0.7, 0.35 + 0.35 * sin(host.clock * 6.0)))
	_horse(at.call(host.horse.flat()), 7.5 * k)
	for u in host.units:
		if u["team"] != host.me["team"] or u["f"] == host.me["f"]:
			continue
		var c: Vector2 = at.call(host.flat(u))
		if host.alive(u):
			draw_circle(c, 4.2 * k, Color("#0b2a52"))
			draw_circle(c, 3.2 * k, C_US)
		else:
			draw_line(c - Vector2(3, 3) * k, c + Vector2(3, 3) * k, Color("#4a5a70"), 2 * k)
			draw_line(c - Vector2(-3, 3) * k, c + Vector2(-3, 3) * k, Color("#4a5a70"), 2 * k)
	var me: Vector2 = at.call(host.flat(host.me))
	var f := Vector2(sin(host.yaw), cos(host.yaw))
	draw_colored_polygon(PackedVector2Array([me + f * 8 * k, me - f * 4 * k + f.orthogonal() * 5 * k, me - f * 4 * k - f.orthogonal() * 5 * k]), C_ME)
	for m in host.signs.marks:
		if m["u"]["team"] == host.me["team"] and not m["kind"] in ["ride", "guard", "driver"] or m["u"]["team"] == host.me["team"] and wide:
			var mc := TrojanSign.tint(m["kind"])
			mc.a = clampf(float(m["t"]), 0.0, 1.0)
			_pin(at.call(m["at"]), 5.0 * k, mc)
	k = s()
	if not wide and host.rune_next > 0.0 and not host.rune_ready(TrojanMap.RUNES[0]):
		words("CIRCLES %d" % ceili(host.rune_next), Vector2(r.get_center().x, r.end.y + 20 * k), 12, Color("#9df5dc"))

func _news() -> void:
	var k := s()
	var y := 62 * k
	for l in host.feed:
		var c := Color("#ffe9c8") if l[1] < 0 else (C_US if l[1] == host.me["team"] else C_THEM)
		c.a = clampf(l[2], 0, 1)
		words(l[0], Vector2(66 * k, y - 30 * k), 13, c.lightened(0.25), false, 4)
		y += 18 * k
	if float(host.big[1]) > 0.0 and host.over == "":
		words(host.big[0], Vector2(size.x * 0.5, size.y * 0.27), 27, Color(1, 0.88, 0.55, clampf(host.big[1] * 2.0, 0, 1)), true, 8)

## His own health and skill, bottom centre; rank and its gift beside the name.
func _mine() -> void:
	var k := s()
	var f: Fighter3D = host.me["f"]
	var w := 250 * k
	var x := size.x * 0.5 - w * 0.5
	var y := size.y - 44 * k
	_stings()
	draw_rect(Rect2(x - 2 * k, y - 2 * k, w + 4 * k, 17 * k), Color(0.1, 0.05, 0.02, 0.85))
	var left := clampf(f.hp / f.max_hp, 0.0, 1.0)
	_life_bar(f, Rect2(x, y, w, 13 * k), Color("#57b843") if left > 0.5 else Color("#e0a02c") if left > TrojanHurt.LOW else Color("#d8402e"), 1.0, true)
	draw_rect(Rect2(x - 2 * k, y + 17 * k, w + 4 * k, 9 * k), Color(0.1, 0.05, 0.02, 0.85))
	draw_rect(Rect2(x, y + 18 * k, w * f.energy / Fighter3D.MAX_ENERGY, 6 * k), Color("#8fd8ff") if f.energy >= Fighter3D.SKILL_COST else Color("#3f8fd0"))
	words("%s  %s" % [String(host.me["rank"]).to_upper(), Trojan3D.RANK_SAYS[host.me["rank"]]], Vector2(size.x * 0.5, y - 8 * k), 13, C_ME)
	if float(host.me["dead_t"]) > 0.0 and host.over == "":
		words("YOU RETURN INSIDE YOUR CASTLE IN %d" % ceili(host.me["dead_t"]) if (host.me["by_aid"] as Dictionary).is_empty() else "%s IS SAVING YOU" % String(host.me["by_aid"]["name"]).to_upper(), Vector2(size.x * 0.5, size.y * 0.5), 24, Color("#ffe9c8"), true, 8)
	if host.cover.inside(host.me) >= 0 and host.alive(host.me) and not host.riding(host.me):
		_hiding(Vector2(size.x * 0.5, y - 40 * k), k)
	for b in [[host.me["mount"], Trojan3D.MOUNT, "MOUNTING"], [host.me["rune"], Trojan3D.RUNE_HOLD, "SKILL RETURNS"], [host.me["aid_t"], TrojanMoves.SAVE_T, "HE DRINKS" if float(host.me["aid_t"]) < TrojanMoves.DRINK_T else "YOU PRESS HIS CHEST"]]:
		if float(b[0]) > 0.0:
			var r := Rect2(size.x * 0.5 - 80 * k, size.y * 0.63, 160 * k, 12 * k)
			plate(r.grow(3 * k))
			draw_rect(Rect2(r.position, Vector2(r.size.x * float(b[0]) / float(b[1]), r.size.y)), C_ME)
			words(b[2], r.position + Vector2(r.size.x * 0.5, -8 * k), 14, C_ME)
	if (host.shooter(host.me) or host.me["spear"] != null) and host.alive(host.me) and not host.riding(host.me):
		var c := size * 0.5
		if art.has("crosshair"):
			draw_texture_rect(art["crosshair"], Rect2(c - Vector2(20, 20) * k, Vector2(40, 40) * k), false)
		else:
			draw_arc(c, 9 * k, 0, TAU, 24, Color.WHITE, 2 * k)
	if host.riding(host.me):
		_forks()

## In the leaves: does the enemy see him or not?
func _hiding(c: Vector2, k: float) -> void:
	var on := host.cover.hidden(host.me)
	var t := "HIDDEN" if on else "SEEN"
	var col := Color("#bfe58a") if on else Color("#ff8a5c")
	plate(Rect2(c - Vector2(52, 15) * k, Vector2(104, 22) * k))
	for a in [-0.5, 0.35]:       # two leaves on a stalk
		var d := Vector2.from_angle(a - PI * 0.5) * 12 * k
		var o := c + Vector2(-36, 3) * k
		var w := d.orthogonal() * 0.36
		draw_colored_polygon(PackedVector2Array([o, o + d * 0.5 + w, o + d, o + d * 0.5 - w]), col)
	words(t, c + Vector2(9, 2) * k, 13, col)

## A bar that feels the blow: it jolts, what was just lost stays white and then drains away, chips of it break
## off at the end of what is left, and close to death it beats with his heart. A gain runs over it in light.
func _life_bar(f: Fighter3D, r: Rect2, col: Color, seen: float, mine := false) -> void:
	var b: Dictionary = host.hurt.bar(f)
	var left := clampf(f.hp / f.max_hp, 0.0, 1.0)
	var kick := float(b["kick"])
	var tm := Time.get_ticks_msec() * 0.001
	if kick > 0.0:
		r.position += Vector2(sin(tm * 71.0), cos(tm * 53.0)) * kick * r.size.y * (0.3 if mine else 0.45)
	var x := r.position.x + r.size.x * left
	var lost := r.size.x * maxf(0.0, float(b["ghost"]) - left)
	if lost > 0.5:
		draw_rect(Rect2(x, r.position.y, lost, r.size.y), Color(Color("#fff2d8").lerp(Color("#ff7a4a"), 1.0 - kick), 0.95 * seen))
	var hurt: bool = left < TrojanHurt.LOW and f.alive()
	if hurt:
		var p: float = host.hurt.beat() if mine else absf(sin(tm * 5.0))
		col = col.lerp(Color("#ffb09a"), 0.55 * p)
		draw_rect(r.grow((1.5 + 2.5 * p) * r.size.y / 13.0), Color(1.0, 0.2, 0.1, 0.5 * p * seen), false, maxf(1.0, r.size.y * 0.16))
	draw_rect(Rect2(r.position, Vector2(r.size.x * left, r.size.y)), Color(col.lerp(Color.WHITE, kick * 0.55), seen))
	draw_rect(Rect2(r.position, Vector2(r.size.x * left, r.size.y * 0.35)), Color(1, 1, 1, 0.16 * seen))
	if float(b["gain"]) > 0.0:
		var g := 1.0 - float(b["gain"])
		var gx := r.size.x * left * g
		draw_rect(Rect2(r.position.x + gx, r.position.y, minf(r.size.x * 0.12, r.size.x * left - gx), r.size.y), Color(1, 1, 0.85, 0.7 * float(b["gain"]) * seen))
	if kick > 0.05 and r.size.y > 4.0:
		for i in 5 if mine else 3:
			var g := 1.0 - kick
			var a := -2.4 + i * 0.55 + sin(i * 7.3) * 0.2
			var q := Vector2(x, r.get_center().y) + Vector2(cos(a), sin(a) + g * 1.3) * g * r.size.y * (2.6 + (i % 3))
			var z := r.size.y * 0.32 * (1.0 - g * 0.7)
			var cc := Color(col.lightened(0.35), seen * kick)
			draw_primitive(PackedVector2Array([q + Vector2(-z, 0), q + Vector2(0, -z * 1.4), q + Vector2(z * 0.8, z * 0.4)]), PackedColorArray([cc, cc, cc]), PackedVector2Array())

## Where he was struck from: a red arc round the middle, gold if his shield took it.
func _stings() -> void:
	var k := s()
	for st in host.hurt.stings:
		var d: Vector3 = host.cam.global_basis.inverse() * (st[0] as Vector3)
		var a := atan2(d.z, d.x)
		var p := clampf(float(st[1]) / 0.9, 0.0, 1.0)
		var c := Color("#ffc75a") if st[2] else Color("#ff3322")
		var mid := Vector2(size.x * 0.5, size.y * 0.47)
		var r := (118 + 22 * (1.0 - p)) * k
		for i in 3:
			draw_arc(mid, r + i * 4 * k, a - 0.34 + i * 0.1, a + 0.34 - i * 0.1, 18, Color(c, p * (0.85 - i * 0.2)), (6 - i) * k, true)

## At a fork: an arrow on each road, gold on the one the stick leans to.
func _forks() -> void:
	var k := s()
	var back := host.stick.y > 0.25
	var fk := host.horse.fork(host.me["team"], back)
	if fk.is_empty():
		words("STICK UP: FORWARD    STICK DOWN: BACK", Vector2(size.x * 0.5, size.y * 0.84), 14, Color("#ffe9c8"))
		return
	words("LEAN THE STICK TO YOUR ROAD", Vector2(size.x * 0.5, size.y * 0.84), 17, C_ME)
	var line: PackedVector2Array = TrojanMap.roads["%s>%s" % [fk["node"], fk["ways"][0]]]
	var o := line[0]
	for w: String in fk["ways"]:
		var d := host.way_dir(fk["node"], w)
		var on: bool = host.horse.pick == w or (host.horse.pick == "" and w == fk["ways"][0])
		var pts := PackedVector2Array()
		var n := d.orthogonal()
		for q: Vector2 in [d * 10.5, d * 7.5 + n * 2.2, d * 7.5 + n * 0.9, d * 4.0 + n * 0.9, d * 4.0 - n * 0.9, d * 7.5 - n * 0.9, d * 7.5 - n * 2.2]:
			var p := Vector3(o.x + q.x, 0.3, o.y + q.y)
			if host.cam.is_position_behind(p):
				pts.clear()
				break
			pts.append(host.cam.unproject_position(p) * _ratio())
		if pts.size() == 7 and Geometry2D.triangulate_polygon(pts).size() > 0:
			draw_colored_polygon(pts, Color(1.0, 0.8, 0.25, 0.92) if on else Color(1, 1, 1, 0.45))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.25, 0.12, 0.04, 0.9), 2 * k, true)

func _keys() -> void:
	var k := s()
	var b := buttons()
	if host.over == "" and host.alive(host.me):
		var c := stick_from if stick_id >= 0 else Vector2(size.y * 0.25, size.y * 0.76)
		var r := 62 * k
		if art.has("stick_base"):
			draw_texture_rect(art["stick_base"], Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 1, 1, 0.85))
			draw_texture_rect(art["stick_knob"], Rect2(c + stick * r * 0.7 - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), false)
	for nm: String in b:
		if host.over != "":
			continue
		if nm == "map" or wide:
			continue
		if nm == "ult":
			_ult_button(b[nm])
			continue
		if nm == "roll":
			_roll_button(b[nm])
			continue
		if nm == "signal":
			if art.has("signal"):
				fit("signal", b[nm])
			else:
				_signal_button(b[nm])
			continue
		if nm == "mic":
			_mic_button(b[nm])
			continue
		var r: Rect2 = b[nm]
		var on := down.values().has(nm)
		if on:
			r = r.grow(-3 * k)
		var pic: String = ICON.get(nm, "")
		if nm == "attack":
			if host.me["spear"] != null:
				pic = ""
			elif art.has("attack_" + host.hero_id):
				pic = "attack_" + host.hero_id
			elif host.shooter(host.me) and art.has("shoot"):
				pic = "shoot"
		if pic != "" and art.has(pic):
			var dim: bool = nm == "skill" and (host.me["f"] as Fighter3D).energy < Fighter3D.SKILL_COST
			if nm == "guard" and host.me["bare"]:      # the shield is gone until he is home
				dim = true
			fit(pic, r, Color(0.5, 0.5, 0.55) if dim else Color.WHITE)
			if nm == "guard" and host.me["bare"]:
				var g := r.get_center()
				var z := r.size.x * 0.3
				var crack := PackedVector2Array([g + Vector2(-0.35, -1.0) * z, g + Vector2(0.15, -0.35) * z, g + Vector2(-0.2, 0.15) * z, g + Vector2(0.3, 1.0) * z])
				draw_polyline(crack, Color("#1a0d06"), 7 * k)
				draw_polyline(crack, Color("#ff6a3c"), 2.5 * k)
			continue
		if nm.begins_with("say_"):
			var kind := nm.trim_prefix("say_")
			if art.has("say"):
				draw_texture_rect(art["say_on" if on and art.has("say_on") else "say"], r, false)
			else:
				plate(r, Color(0.20, 0.10, 0.05, 0.9) if not on else Color("#a8452c"), TrojanSign.tint(kind))
			_says(kind, r, 15)
			continue
		var t: String = {"ride": "GET DOWN" if host.riding(host.me) else "HOLD: RIDE", "spear": "TAKE A SPEAR", "attack": "THROW", "rescue": "RESCUE" if (host.me["aid"] as Dictionary).is_empty() else "STOP"}.get(nm, nm.to_upper())
		if art.has(nm) and nm != "attack":
			fit(nm, r)
			var two: PackedStringArray = {"HOLD: RIDE": "HOLD|TO RIDE", "GET DOWN": "GET|DOWN", "TAKE A SPEAR": "TAKE|A SPEAR"}.get(t, t + "|").split("|")
			for j in 2:
				words(two[j], r.position + Vector2(r.size.x * 0.66, r.size.y * 0.56 + (-3 + j * 18) * k), 16, Color("#fff0c8"))
			continue
		plate(r, Color("#7a2a1c") if not on else Color("#a8452c"))
		words(t, r.get_center() + Vector2(0, 6 * k), 16, Color("#ffe9b8"))

## The dodge: an arrow that turns over, and its wait running round the rim.
func _roll_button(b: Rect2) -> void:
	var k := s()
	var c := b.get_center()
	var r := b.size.x * 0.5
	var wait := clampf(float(host.me["roll_cd"]) / TrojanMoves.ROLL_WAIT, 0.0, 1.0)
	var off := wait > 0.0 or host.moves.room(host.me, host.dodge_way()) < TrojanMoves.ROLL_LEAST      # no room that way: it goes out
	if art.has("roll"):
		fit("roll", b, Color(0.5, 0.5, 0.55) if off else Color.WHITE)
	else:
		draw_circle(c, r, Color("#2a1408"))
		draw_circle(c, r * 0.9, Color("#8a5a2a") if not off else Color("#4a3626"))
		draw_circle(c, r * 0.8, Color("#5a2418") if not off else Color("#2e2019"))
		var ink := Color("#ffe3a0") if not off else Color("#8d7c62")
		draw_arc(c, r * 0.42, -2.6, 1.5, 22, ink, 6 * k, true)
		var e := c + Vector2.from_angle(1.5) * r * 0.42
		draw_colored_polygon(PackedVector2Array([e + Vector2(-13, 0) * k, e + Vector2(4, -10) * k, e + Vector2(4, 10) * k]), ink)
	if off and wait <= 0.0:
		draw_line(c + Vector2(-0.62, 0.62) * r, c + Vector2(0.62, -0.62) * r, Color("#c9482e"), 5 * k, true)
	if wait > 0.0:
		draw_arc(c, r * 0.95, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - wait), 32, C_ME, 4 * k, true)

## Where a team-mate lies, how long he can still be saved.
func _fallen() -> void:
	var k := s()
	for u in host.units:
		if float(u["dead_t"]) <= 0.0 or u["team"] != host.me["team"] or u["f"] == host.me["f"] or u["pose"] == null:
			continue
		var p: Vector3 = (u["f"] as Fighter3D).holder.global_position + Vector3(0, 1.15, 0)
		var d := host.cam.global_position.distance_to(p)
		if d > 30.0 or host.cam.is_position_behind(p):
			continue
		var q := host.cam.unproject_position(p) * _ratio()
		var z := clampf(14.0 / d, 0.55, 1.0) * k
		var helped := not (u["by_aid"] as Dictionary).is_empty()
		var col := Color("#8dff9a") if helped else Color("#ffcf5a")
		draw_circle(q, 13 * z, Color(0.1, 0.05, 0.02, 0.8))
		draw_rect(Rect2(q - Vector2(7, 2.2) * z, Vector2(14, 4.4) * z), col)
		draw_rect(Rect2(q - Vector2(2.2, 7) * z, Vector2(4.4, 14) * z), col)
		var left: float = float(u["by_aid"]["aid_t"]) / TrojanMoves.SAVE_T if helped else clampf(float(u["dead_t"]) / host.wait_time(), 0.0, 1.0)
		draw_arc(q, 13 * z, -PI * 0.5, -PI * 0.5 + TAU * left, 24, col, 2.5 * z, true)
		words(u["name"], q - Vector2(0, 18 * z), 12 * maxf(z / k, 0.75), Color("#dcecff"), true, 4)

## The commander's ultimate: grey while the rage fills its rim, alight when it is full.
func _ult_button(b: Rect2) -> void:
	var k := s()
	var f: Fighter3D = host.me["f"]
	var c := b.get_center()
	var wreath := art.has("ult_ring")
	var r := b.size.x * (0.34 if wreath else 0.5)
	var u := host.ult.row(f)
	var full := clampf(f.rage / Fighter3D.MAX_RAGE, 0.0, 1.0)
	var ready := full >= 1.0 and not host.ult.busy(f)
	var glow: Color = u.get("glow", Color("#ffb43c"))
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	if ready:
		for i in 3:
			draw_circle(c, r + (4.0 + i * 4.0 + beat * 4.0) * k, Color(glow.r, glow.g, glow.b, 0.2))
	draw_circle(c, r, Color(0.08, 0.05, 0.07, 0.9))
	var path := String(u.get("icon", "res://assets/art/commanders/skill_foe_%s_0.png" % f.id.trim_prefix("foe_")))
	if not ult_art.has(path):
		ult_art[path] = load(path) if ResourceLoader.exists(path) else null
	if ult_art[path] != null:
		draw_texture_rect(ult_art[path], Rect2(c - Vector2.ONE * r * 0.86, Vector2.ONE * r * 1.72), false, Color.WHITE if ready else Color(0.5, 0.48, 0.52, 0.9))
	else:
		words("ULT", c + Vector2(0, 6 * k), 18, Color("#ffe9b8"))
	if wreath:                   # the laurel's flames burn only when it is full
		var t: Texture2D = art["ult_ring"]
		var q := Vector2(1.0, float(t.get_height()) / t.get_width()) * r * 3.42
		draw_texture_rect(t, Rect2(c - q * Vector2(0.502, 0.536), q), false, Color.WHITE if ready else Color(0.62, 0.58, 0.58))
	draw_arc(c, r, 0, TAU, 56, Color(0.35, 0.28, 0.2), 4.0 * k, true)
	if full > 0.01:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * full, 56, Color(1.0, 0.86, 0.45) if ready else Color(0.95, 0.6, 0.2), (5.0 + (1.5 * beat if ready else 0.0)) * k, true)

## A horn in a bronze ring: the quick signals.
func _signal_button(b: Rect2) -> void:
	var k := s()
	var c := b.get_center()
	draw_circle(c, 20 * k, Color("#7a2a1c") if say_t <= 0.0 else Color("#a8452c"))
	draw_arc(c, 20 * k, 0, TAU, 36, Color("#d9a94e"), 2.5 * k, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -2.5) * k, c + Vector2(-11, 2.5) * k, c + Vector2(1, 4.5) * k, c + Vector2(7, 9) * k, c + Vector2(7, -9) * k, c + Vector2(1, -4.5) * k]), Color("#ffe2a0"))
	for i in 2:
		draw_arc(c + Vector2(6, 0) * k, (5 + i * 4) * k, -0.7, 0.7, 10, Color("#ffe2a0"), 1.8 * k, true)

## What a signal plate says, its colour in the plate's socket.
func _says(kind: String, r: Rect2, px: float) -> void:
	var t: String = TrojanSign.SAY[kind]
	if art.has("say"):
		draw_circle(r.position + Vector2(r.size.x * 0.103, r.size.y * 0.5), r.size.y * 0.13, TrojanSign.tint(kind))
		var fs := px
		while fs > 9.0 and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * s())).x > r.size.x * 0.76:
			fs -= 1.0
		words(t, r.position + Vector2(r.size.x * 0.56, r.size.y * 0.5 + 5 * s()), fs, Color("#fff0c8"))
	else:
		words(t, r.get_center() + Vector2(0, 5 * s()), px, Color("#ffe9b8"))

## The team's microphone: a slash through it while it is shut, green and breathing with his voice when open.
func _mic_button(b: Rect2) -> void:
	var k := s()
	var c := b.get_center()
	var v := host.voice
	var on := v.on
	if on and v.talking:
		for i in 2:
			draw_arc(c, (23 + i * 5 + v.level * 7.0) * k, 0, TAU, 40, Color(0.55, 1.0, 0.6, 0.55 - i * 0.22), 2.5 * k, true)
	var nm := "mic_on" if on else "mic_off"
	if art.has(nm):
		fit(nm, b)
		return
	draw_circle(c, 20 * k, Color("#2f6b3a") if on else Color("#4a2a22"))
	draw_arc(c, 20 * k, 0, TAU, 36, Color("#d9a94e"), 2.5 * k, true)
	var ink := Color("#ffe2a0") if on else Color("#b89a78")
	draw_line(c + Vector2(0, -7) * k, c + Vector2(0, 1) * k, ink, 8 * k)
	draw_circle(c + Vector2(0, -7) * k, 4 * k, ink)
	draw_circle(c + Vector2(0, 1) * k, 4 * k, ink)
	draw_arc(c + Vector2(0, 0.5) * k, 8 * k, 0.15, PI - 0.15, 16, ink, 2 * k, true)
	draw_line(c + Vector2(0, 8.5) * k, c + Vector2(0, 12.5) * k, ink, 2 * k)
	draw_line(c + Vector2(-4, 12.5) * k, c + Vector2(4, 12.5) * k, ink, 2 * k)
	if not on:
		draw_line(c + Vector2(-11, -12) * k, c + Vector2(11, 12) * k, Color("#4a2a22"), 6 * k, true)
		draw_line(c + Vector2(-11, -12) * k, c + Vector2(11, 12) * k, Color("#e0604a"), 3 * k, true)

## The result and the three who did the most, both teams together (Yahya, Jan 2 2027).
func _end() -> void:
	var k := s()
	var won: bool = host.over == "VICTORY"
	var ot: float = host.over_t
	var come := clampf((ot - 0.35) * 2.2, 0.0, 1.0)
	# his painted courtyard fills the screen; a wide phone loses a little sky
	var z := maxf(size.x / 960.0, size.y / 540.0)
	var bg := Rect2(Vector2((size.x - 960.0 * z) * 0.5, (size.y - 540.0 * z) * 0.75), Vector2(960, 540) * z)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.03, 0.02, come))
	if back != null:
		var n := int(ot * 10.0) % 24
		var q := back.get_size() / Vector2(6, 4)
		draw_texture_rect_region(back, bg, Rect2(Vector2(n % 6, n / 6) * q + Vector2(0.5, 0.5), q - Vector2(1, 1)), Color(1, 1, 1, come))
	if stage != null:
		for i in 3:
			if not (stage.best[i]["u"] as Dictionary).is_empty():     # they stand on the stone, not over it
				var c: Vector2 = bg.position + TrojanStage.FEET[i] * z
				draw_set_transform(c, 0.0, Vector2(1.0, 0.24))
				for j in 4:
					draw_circle(Vector2.ZERO, (58 - j * 10) * z, Color(0.08, 0.04, 0.03, 0.13 * come))
				draw_set_transform(Vector2.ZERO)
		draw_texture_rect(stage.picture(), bg, false, Color(1, 1, 1, come))
		for i: int in [1, 2, 0]:
			_honour(i, bg.position + TrojanStage.FEET[i] * z, ot)
	# the title falls into its place and rings
	var fall := 1.0 + 0.9 * pow(1.0 - clampf((ot - 0.3) / 0.32, 0.0, 1.0), 2.0) + 0.05 * sin(minf(ot, 1.5) * 18.0) * exp(-ot * 4.0)
	var tn := "win_title" if won else "lose_title"
	if art.has(tn):
		var tw := 430 * k * fall
		var th: float = tw * (art[tn] as Texture2D).get_height() / (art[tn] as Texture2D).get_width()
		draw_texture_rect(art[tn], Rect2(size.x * 0.5 - tw * 0.5, 58 * k - th * 0.5, tw, th), false, Color(1, 1, 1, come))
	words(host.over, Vector2(size.x * 0.5, (58 + 15 * fall) * k), 42 * fall, Color(Color("#ffe08a") if won else Color("#c9d4e6"), come), true, 10)
	words(host.over_why, Vector2(size.x * 0.5, 124 * k), 16, Color(Color("#fff0d0"), clampf(ot * 3.0 - 2.0, 0.0, 1.0)), true, 7)
	_boards(ot)
	var b := buttons()
	for nm in ["again", "exit"]:
		if b.has("again") and art.has(nm):
			fit(nm, b[nm])

## One of the three: his plate under his feet, and a laurel over the best driver.
func _honour(i: int, at: Vector2, ot: float) -> void:
	var k := s()
	var go := clampf((ot - float(SHOWN[i])) / 0.3, 0.0, 1.0)
	if go <= 0.0:
		return
	var b: Dictionary = stage.best[i]
	var none: bool = (b["u"] as Dictionary).is_empty()
	var r := Rect2(at.x - 84 * k, at.y + (10 + (1.0 - go) * (1.0 - go) * 26) * k, 168 * k, 80 * k)
	if art.has("win_plate"):
		draw_texture_rect(art["win_plate"], r, false, Color(1, 1, 1, go))
	else:
		plate(r)
	var c := r.get_center()
	words(b["title"], c + Vector2(0, -12 * k), 15, Color(C_ME, go))
	if none:
		words("NOBODY", c + Vector2(0, 8 * k), 14, Color(Color("#e8d8c0"), go))
		return
	words(b["u"]["name"] + ("  (YOU)" if b["u"] == host.me and b["u"]["name"] != "You" else ""), c + Vector2(0, 5 * k), 15, Color((C_US if b["u"]["team"] == host.me["team"] else C_THEM).lightened(0.45), go))
	words(b["says"], c + Vector2(0, 20 * k), 10.5, Color(Color("#fff0d0"), go), true, 4)
	if i == 0 and art.has("win_crown"):
		var p := clampf((ot - float(SHOWN[0]) - 0.2) / 0.35, 0.0, 1.0)
		if p > 0.0:
			var w := 74 * k * (1.0 + 0.8 * (1.0 - p) * (1.0 - p))
			var y := at.y - (198 + 3 * sin(ot * 2.0) + 40 * (1.0 - p)) * k
			draw_texture_rect(art["win_crown"], Rect2(at.x - w * 0.5, y, w, w * 0.56), false, Color(1, 1, 1, p))

## Left: what he did himself. Right: how the two teams fared.
func _boards(ot: float) -> void:
	var k := s()
	var u: Dictionary = host.me
	var t := int(Trojan3D.MATCH - host.clock)
	var mine := [["ic_sword", "%d" % int(u["k"]), "TAKEDOWNS"], ["ic_wheel", "%d m" % roundi(maxf(0.0, float(u["drive"]))), "BROUGHT HOME"],
		["ic_horse", _clock(float(u["beside"])), "WITH THE HORSE"], ["ic_shield", "%d" % roundi(float(u["shot"])), "SHOT DAMAGE"]]
	var us := int(u["team"])
	var all := [["ic_best", "%d" % int(host.kills[us]), "WE FELLED"], ["ic_sword", "%d" % int(host.kills[1 - us]), "THEY FELLED"],
		["ic_horse", "%d%%" % roundi(100.0 * (1.0 - host.share() if us == 0 else host.share())), "TO OUR CASTLE"], ["ic_wheel", _clock(t), "TIME FOUGHT"]]
	for side in 2:
		var go := clampf((ot - 2.1 - side * 0.2) / 0.35, 0.0, 1.0)
		if go <= 0.0:
			continue
		var ease := 1.0 - (1.0 - go) * (1.0 - go)
		var w := 172 * k
		var h := 262 * k
		var x := lerpf(-w, 14 * k, ease) if side == 0 else lerpf(size.x, size.x - w - 14 * k, ease)
		var r := Rect2(x, 142 * k, w, h)
		if art.has("win_panel"):
			draw_texture_rect(art["win_panel"], r, false)
		else:
			plate(r)
		words("YOU" if side == 0 else "THE MATCH", r.position + Vector2(w * 0.5, 38 * k), 15, C_ME)
		var rows: Array = mine if side == 0 else all
		for i in 4:
			var q := clampf((ot - 2.4 - side * 0.2 - i * 0.12) / 0.2, 0.0, 1.0)
			var y := r.position.y + (47 + i * 49) * k
			if art.has(rows[i][0]):
				fit(rows[i][0], Rect2(x + 17 * k, y, 38 * k, 38 * k), Color(1, 1, 1, q))
			words(rows[i][1], Vector2(x + 109 * k, y + 20 * k), 20, Color(C_ME, q))
			words(rows[i][2], Vector2(x + 109 * k, y + 34 * k), 10, Color(Color("#ffe9c8"), q), true, 3)

var back: Texture2D          # the painted courtyard, 24 pictures on one sheet

const SHOWN := [1.9, 1.0, 1.45]      # the guard, the shooter, and the driver last
var rung := 0
var asked := false

static func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

## The end page is heard as it builds: one chime for each of the three, a deep one for the last.
func _ring_end() -> void:
	var at := [0.3, SHOWN[1], SHOWN[2], SHOWN[0]]
	while rung < 4 and host.over_t >= float(at[rung]):
		Sfx.play(["gong", "stat_reveal", "stat_reveal", "rank_up"][rung])
		rung += 1
