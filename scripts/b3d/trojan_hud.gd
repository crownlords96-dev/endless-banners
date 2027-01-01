class_name TrojanHud
extends Control
## What the player sees over the Trojan Horse field: the horse's way home at the top, the clock,
## the map with his team-mates on the right, the buttons, and the order signs for an Envoy.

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

const ICON := {"attack": "attack", "heavy": "heavy", "skill": "skill", "guard": "guard", "exit": "exit", "again": "again"}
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
			out["again"] = Rect2(w * 0.5 - 104 * k, h * 0.62, 88 * k, 88 * k)
			out["exit"] = Rect2(w * 0.5 + 16 * k, h * 0.62, 88 * k, 88 * k)
		return out
	if not host.alive(host.me):
		return out
	if host.riding(host.me):
		out["ride"] = Rect2(w - 150 * k, h - 110 * k, 120 * k, 52 * k)
	else:
		out["attack"] = Rect2(w - 142 * k, h - 142 * k, 108 * k, 108 * k)
		out["heavy"] = Rect2(w - 250 * k, h - 100 * k, 80 * k, 80 * k)
		out["skill"] = Rect2(w - 128 * k, h - 240 * k, 80 * k, 80 * k)
		out["guard"] = Rect2(w - 236 * k, h - 206 * k, 80 * k, 80 * k)
		if host.can_mount(host.me):
			out["ride"] = Rect2(w * 0.5 - 70 * k, h * 0.70, 140 * k, 52 * k)
		elif not host.rack_near(host.me).is_empty():
			out["spear"] = Rect2(w * 0.5 - 80 * k, h * 0.70, 160 * k, 52 * k)
	if host.me["rank"] == "Envoy":
		var i := 0
		for o in ["order_attack", "order_defend", "order_ride"]:
			out[o] = Rect2(14 * k, (150 + i * 46) * k, 104 * k, 38 * k)
			i += 1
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

func _process(dt: float) -> void:
	for p in pops:
		p[2] += dt
	pops = pops.filter(func(p): return p[2] < 0.9)

func words(t: String, at: Vector2, px: float, c: Color, mid := true, edge := 5) -> void:
	var fs := int(px * s())
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5 if mid else 0.0, 0)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(edge * s()), Color(0.1, 0.05, 0.02, 0.9 * c.a))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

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
	_tags()
	_strip()
	_map()
	_news()
	_mine()
	_keys()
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
		if seen <= 0.01:
			continue
		var z := clampf(14.0 / d, 0.45, 1.0)
		var w := 62 * k * z
		draw_rect(Rect2(q.x - w * 0.5 - 1, q.y - 1, w + 2, 6 * k * z + 2), Color(0.08, 0.04, 0.02, 0.8 * seen))
		draw_rect(Rect2(q.x - w * 0.5, q.y, w * clampf(f.hp / f.max_hp, 0, 1), 6 * k * z), Color(C_US if us else C_THEM, seen))
		if d < 26.0:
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

## The map on the right: his mates, the horse, the circles. The enemy is not on it.
func _map() -> void:
	var k := s()
	var w := 196 * k
	var h := w * 112.0 / 220.0
	var r := Rect2(size.x - w - 12 * k, 12 * k, w, h)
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
		var c: Vector2 = at.call(TrojanMap.TOWERS[i])
		draw_rect(Rect2(c - Vector2(3, 3) * k, Vector2(6, 6) * k), Color("#6e4528"))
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
	if host.rune_next > 0.0 and not host.rune_ready(TrojanMap.RUNES[0]):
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
	if float(host.order[2]) > 0.0:
		words("ORDER: " + String(host.order[host.me["team"]]).to_upper(), Vector2(size.x * 0.5, size.y * 0.34), 19, Color("#9df5dc"))

## His own health and skill, bottom centre; rank and its gift beside the name.
func _mine() -> void:
	var k := s()
	var f: Fighter3D = host.me["f"]
	var w := 250 * k
	var x := size.x * 0.5 - w * 0.5
	var y := size.y - 44 * k
	draw_rect(Rect2(x - 2 * k, y - 2 * k, w + 4 * k, 17 * k), Color(0.1, 0.05, 0.02, 0.85))
	draw_rect(Rect2(x, y, w * clampf(f.hp / f.max_hp, 0, 1), 13 * k), Color("#57b843") if f.hp > f.max_hp * 0.3 else Color("#d8402e"))
	draw_rect(Rect2(x - 2 * k, y + 17 * k, w + 4 * k, 9 * k), Color(0.1, 0.05, 0.02, 0.85))
	draw_rect(Rect2(x, y + 18 * k, w * f.energy / Fighter3D.MAX_ENERGY, 6 * k), Color("#8fd8ff") if f.energy >= Fighter3D.SKILL_COST else Color("#3f8fd0"))
	words("%s  %s" % [String(host.me["rank"]).to_upper(), Trojan3D.RANK_SAYS[host.me["rank"]]], Vector2(size.x * 0.5, y - 8 * k), 13, C_ME)
	if float(host.me["dead_t"]) > 0.0 and host.over == "":
		words("YOU RETURN INSIDE YOUR CASTLE IN %d" % ceili(host.me["dead_t"]), Vector2(size.x * 0.5, size.y * 0.5), 24, Color("#ffe9c8"), true, 8)
	for b in [[host.me["mount"], Trojan3D.MOUNT, "MOUNTING"], [host.me["rune"], Trojan3D.RUNE_HOLD, "SKILL RETURNS"]]:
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
			draw_texture_rect(art[pic], r, false, Color(0.5, 0.5, 0.55) if dim else Color.WHITE)
			continue
		var t: String = {"ride": "GET DOWN" if host.riding(host.me) else "HOLD: RIDE", "spear": "TAKE A SPEAR", "attack": "THROW", "order_attack": "ATTACK", "order_defend": "DEFEND", "order_ride": "RIDE"}.get(nm, nm.to_upper())
		plate(r, Color("#7a2a1c") if not on else Color("#a8452c"))
		words(t, r.get_center() + Vector2(0, 6 * k), 16, Color("#ffe9b8"))

func _end() -> void:
	var k := s()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.03, 0.02, clampf(host.over_t * 0.6, 0, 0.55)))
	words(host.over, Vector2(size.x * 0.5, size.y * 0.36), 62, C_ME if host.over == "VICTORY" else Color("#e0604a"), true, 12)
	words(host.over_why, Vector2(size.x * 0.5, size.y * 0.45), 18, Color("#ffe9c8"))
	words("TAKEDOWNS   %d : %d" % [host.kills[0], host.kills[1]], Vector2(size.x * 0.5, size.y * 0.53), 18, Color("#ffe9c8"))
	var b := buttons()
	for nm in ["again", "exit"]:
		if b.has("again") and art.has(nm):
			draw_texture_rect(art[nm], b[nm], false)
