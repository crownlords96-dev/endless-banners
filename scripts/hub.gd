extends Node2D
## The village: tile map, hero movement (virtual joystick, tap an NPC, or arrow keys), NPCs.

signal npc_opened(id: String)
signal near_changed(id: String)

const TS := 16
const MW := 32
const MH := 26
const LAYOUT := [
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTT..........TTTTT...........TTT",
	"TT.FFFFFFFF.....TT..SSSSSSSS..TT",
	"TT.FFFFFFFF.........SSSSSSSS..TT",
	"TT.FFFFFFFF.........SSSSSSSS...T",
	"T..FFFFFFFF.........SSSSSSSS...T",
	"T..FFFFFFFF.........SSSSSSSS...T",
	"T.wFFFFFFFF,,,,,,,,,SSSSSSSS..TT",
	"T.w..,,,,,,,,,,,,,,,,,,,,,,...TT",
	"T....,,A,,r,,,,,,,,,,,,,,,,....T",
	"TT...,,,,,,,,,,,,,,,,,,,,,,....T",
	"TT..c.,,,,,,,,,,,,,,,,.........TT",
	"T.........,,,,,,,,,,..PPPPPP..TT",
	"T..o......,,,,,,,,,...PPPPPP...T",
	"T....D.....,,,,,,.....PPPPPP...T",
	"TT..........,,,,......PPPPPP...T",
	"TTT.........,,,,.............TTT",
	"TTT...o......,,,,B.......o...TTT",
	"TTTT.........,,,,..........TTTTT",
	"TTTTT........,,,,.........TTTTTT",
	"TTTTTT.......,,,,........TTTTTTT",
	"TTTTTTTT.....,,,,......TTTTTTTTT",
	"TTTTTTTTTT...,,,,....TTTTTTTTTTT",
	"TTTTTTTTTTTTT,,,,TTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTT,,,,TTTTTTTTTTTTTTT",
]
const NPCS := [
	{"id": "smith", "x": 6, "y": 10, "name": "Blacksmith Doran", "tex": "smith", "flip": true},
	{"id": "shop", "x": 24, "y": 9, "name": "Merchant Pell", "tex": "shop", "flip": false},
	{"id": "board", "x": 17, "y": 18, "name": "Road Board", "tex": "", "flip": false},
	{"id": "dummy", "x": 5, "y": 15, "name": "Training Dummy", "tex": "", "flip": false},
]
const SOLID := "TFSPArwcoDB"

var active := false
var demo := false
var hero := Vector2(15.5, 12.5)
var path: Array = []
var goal := ""
var dir := 1
var walk_t := 0.0
var moving := false
var near := ""
var step_t := 0.0
var t := 0.0
var smoke: Array = []

var cam: Camera2D
var hero_spr: Puppet
var actors: Node2D
var fx: Node2D
var top_node: Node2D
var tex_cache := {}
var joy: Node2D
var press_world := Vector2.ZERO

func _ready() -> void:
	var map := Sprite2D.new()
	map.texture = load("res://assets/sprites/village.png")
	map.centered = false
	add_child(map)
	fx = Node2D.new()
	fx.z_index = 1
	fx.draw.connect(_draw_fx)
	add_child(fx)
	actors = Node2D.new()
	actors.y_sort_enabled = true
	actors.z_index = 2
	add_child(actors)
	for n in NPCS:
		if n["tex"] == "":
			continue
		var s := Sprite2D.new()
		s.texture = load("res://assets/sprites/%s.png" % n["tex"])
		s.centered = false
		s.flip_h = n["flip"]
		s.offset = Vector2(-(25 if n["flip"] else 15), -23)
		s.position = Vector2(n["x"] * TS + 8, n["y"] * TS + 4)
		actors.add_child(s)
	hero_spr = Puppet.new()
	actors.add_child(hero_spr)
	top_node = Node2D.new()
	top_node.z_index = 3
	top_node.draw.connect(_draw_top)
	add_child(top_node)
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MW * TS
	# extra grass below the map so the hero near the south gate is not hidden under the bottom buttons
	cam.limit_bottom = MH * TS + 88
	add_child(cam)
	var jl := CanvasLayer.new()
	jl.layer = 4
	add_child(jl)
	joy = load("res://scripts/joystick.gd").new()
	jl.add_child(joy)

func tile(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= MW or y >= MH:
		return "T"
	return LAYOUT[y][x]

func walkable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= MW or y >= MH:
		return false
	if SOLID.contains(tile(x, y)):
		return false
	for n in NPCS:
		if n["x"] == x and n["y"] == y:
			return false
	return true

func free_at(p: Vector2) -> bool:
	var r := 0.28
	for d in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r * 0.4), Vector2(0, r * 0.4)]:
		var q: Vector2 = p + d
		if not walkable(int(floor(q.x)), int(floor(q.y))):
			return false
	return true

func bfs(goals: Array) -> Variant:
	var sx := int(floor(hero.x))
	var sy := int(floor(hero.y))
	var start := sy * MW + sx
	var prev := {start: -1}
	var q := [Vector2i(sx, sy)]
	var gs := {}
	for g in goals:
		gs[g.y * MW + g.x] = true
	while q.size() > 0:
		var c: Vector2i = q.pop_front()
		var key := c.y * MW + c.x
		if gs.has(key):
			var out := []
			var k = key
			while k != -1:
				out.push_front(Vector2(k % MW + 0.5, int(k / MW) + 0.5))
				k = prev[k]
			out.pop_front()
			return out
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			var nk := n.y * MW + n.x
			if not prev.has(nk) and walkable(n.x, n.y):
				prev[nk] = key
				q.append(n)
	return null

func go_to_road() -> void:
	var p = bfs([Vector2i(15, MH - 1)])
	if p != null:
		path = p
		goal = "board"

func place_at_gate() -> void:
	hero = Vector2(15.5, MH - 3.5)
	path = []
	goal = ""
	dir = 1

func _process(delta: float) -> void:
	t += delta
	var vis := get_viewport().get_visible_rect().size
	var z := clampf(minf(vis.x / 200.0, vis.y / 160.0), 2.0, 5.0)
	z = maxf(z, maxf(vis.x / (MW * TS), vis.y / (MH * TS)))
	cam.zoom = Vector2(z, z)
	if demo:
		hero = Vector2(15.5 + sin(t * 0.3) * 3.0, 12.5)
		moving = false
	elif active:
		_move(delta)
	var host = get_parent()
	joy.enabled = active and not demo and visible and Data.S != null and (host == null or str(host.get("panel")) == "")
	_update_hero_sprite()
	cam.position = Vector2(hero.x * TS, hero.y * TS - 8)
	if randf() < 0.08:
		smoke.append({"x": 3 * TS + 22.0, "y": 3 * TS - 18.0, "t": t})
	fx.queue_redraw()
	top_node.queue_redraw()

func _move(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): v.y += 1
	var spd := 1.0
	if v == Vector2.ZERO and joy.vec != Vector2.ZERO:
		v = joy.vec
		spd = clampf(joy.vec.length() * 1.25, 0.45, 1.0)
	if v != Vector2.ZERO:
		path = []
		goal = ""
	elif path.size() > 0:
		var target: Vector2 = path[0]
		var d := target - hero
		if d.length() < 0.12:
			path.pop_front()
			if path.is_empty():
				hero = target
		else:
			v = d.normalized()
	moving = v != Vector2.ZERO
	if moving:
		v = v.normalized()
		var sp := 4.6 * spd * delta
		var nx := Vector2(hero.x + v.x * sp, hero.y)
		if free_at(nx): hero.x = nx.x
		var ny := Vector2(hero.x, hero.y + v.y * sp)
		if free_at(ny): hero.y = ny.y
		if absf(v.x) > 0.2:
			dir = 1 if v.x > 0 else -1
		walk_t += delta
		step_t += delta
		if step_t > 0.28:
			step_t = 0.0
			Sfx.play("step")
	if path.is_empty() and goal != "":
		var g := goal
		goal = ""
		npc_opened.emit(g)
	if hero.y > MH - 0.7:
		hero.y = MH - 1.6
		path = []
		npc_opened.emit("board")
	var nn := ""
	for n in NPCS:
		if Vector2(n["x"] + 0.5, n["y"] + 0.5).distance_to(hero) < 1.7:
			nn = n["id"]
	if nn != near:
		near = nn
		near_changed.emit(near)

func _tex(p: String) -> Texture2D:
	if not tex_cache.has(p):
		tex_cache[p] = load(p)
	return tex_cache[p]

func _update_hero_sprite() -> void:
	if Data.S == null:
		hero_spr.set_texture(_tex("res://assets/sprites/hero_knight_h1_w0.png"))
	else:
		var helm := 1 if Data.S["eq"].get("helm") != null else 0
		hero_spr.set_texture(_tex("res://assets/sprites/hero_%s_h%d_w0.png" % [Data.S["cls"], helm]))
	var bob := 0.0
	if moving:
		bob = round(absf(sin(walk_t * 10.0)))
		hero_spr.pose("walk", 0.0, walk_t)
	else:
		hero_spr.pose("idle", 0.0, Time.get_ticks_msec() / 1000.0)
	hero_spr.place(round(hero.x * TS - 0.5) - 7.0, round(hero.y * TS) - 26.0 + bob, 1.0, dir < 0)

func _unhandled_input(e: InputEvent) -> void:
	if not active or demo:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		press_world = get_global_mouse_position()
		joy.press(e.position)
		get_viewport().set_input_as_handled()

## Drag and release are read here so that sliding a finger over a button keeps the stick.
func _input(e: InputEvent) -> void:
	if not joy.held:
		return
	if e is InputEventMouseMotion:
		joy.drag(e.position)
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if joy.lift() and active:
			_tap(press_world)
		get_viewport().set_input_as_handled()

## A quick tap on an NPC walks there and talks; a tap at the south gate opens the road.
func _tap(w: Vector2) -> void:
	var tx := int(floor(w.x / TS))
	var ty := int(floor(w.y / TS))
	for n in NPCS:
		if n["x"] == tx and (n["y"] == ty or n["y"] == ty + 1):
			if near == n["id"]:
				npc_opened.emit(n["id"])
				return
			var goals := []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var g: Vector2i = Vector2i(n["x"], n["y"]) + d
				if walkable(g.x, g.y):
					goals.append(g)
			var p = bfs(goals)
			if p != null:
				path = p
				goal = n["id"]
			return
	if ty >= MH - 2:
		go_to_road()

func _draw_fx() -> void:
	# grass margin below the map
	fx.draw_rect(Rect2(-16, MH * TS, MW * TS + 32, 100), Color8(85, 149, 64))
	for i in 90:
		var gx := float((i * 53) % (MW * TS))
		var gy := float(MH * TS + 4 + (i * 29) % 90)
		fx.draw_rect(Rect2(gx, gy, 2 + i % 3, 2), Color8(100, 168, 75) if i % 2 else Color8(76, 138, 58))
	# forge fire
	var fxp := Vector2(3 * TS + 11, 3 * TS + 70)
	for i in 14:
		var h := 6.0 + absf(sin(t * 12.0 + i * 1.7)) * 12.0
		fx.draw_rect(Rect2(fxp.x + 2 + floor(i * 1.7), fxp.y + 26 - floor(h), 2, floor(h)), Color("#f2862a") if i % 3 else Color("#ffd24a"))
	fx.draw_rect(Rect2(fxp.x - 8, fxp.y - 6, 42, 40), Color(1, 0.48, 0.16, 0.2))
	# chimney smoke
	var keep := []
	for s in smoke:
		var k: float = (t - s["t"]) / 2.6
		if k > 1.0:
			continue
		keep.append(s)
		var r := floorf(3 + k * 6)
		fx.draw_rect(Rect2(floor(s["x"] + sin(k * 5.0) * 4 - r / 2), floor(s["y"] - k * 40), r, r), Color(0.8, 0.8, 0.82, 0.55 * (1.0 - k)))
	smoke = keep

func _draw_top() -> void:
	var top := top_node
	# speech bubbles
	for n in NPCS:
		if n["tex"] == "":
			continue
		if near == n["id"] or sin(t * 4.0) > 0.0:
			var b := Vector2(n["x"] * TS + 4, n["y"] * TS - 26)
			top.draw_rect(Rect2(b, Vector2(10, 8)), Color.WHITE)
			top.draw_rect(Rect2(b + Vector2(2, 8), Vector2(2, 2)), Color.WHITE)
			top.draw_rect(Rect2(b + Vector2(2, 3), Vector2(2, 2)), Color("#1b2029"))
			top.draw_rect(Rect2(b + Vector2(6, 3), Vector2(2, 2)), Color("#1b2029"))
			if near == n["id"]:
				top.draw_rect(Rect2(b + Vector2(4, 3), Vector2(2, 2)), Color("#f2b03a"))
	if demo or not active:
		return
	# green marker above hero
	var hx := roundf(hero.x * TS - 7)
	var hy := roundf(hero.y * TS - 21)
	var ay: float = hy - 10 + roundf(sin(t * 6.0) * 1.5)
	var g := Color("#4ce06a")
	top.draw_rect(Rect2(hx + 5, ay, 5, 2), g)
	top.draw_rect(Rect2(hx + 6, ay + 2, 3, 1), g)
	top.draw_rect(Rect2(hx + 7, ay + 3, 1, 1), g)
	if path.size() > 0:
		var last: Vector2 = path[path.size() - 1]
		top.draw_rect(Rect2(floor(last.x - 0.5) * TS + 0.5, floor(last.y - 0.5) * TS + 0.5, TS - 1, TS - 1), Color(1, 1, 1, 0.6), false, 1.0)
