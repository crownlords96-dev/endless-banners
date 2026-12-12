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
	"TTT........YKKKKKKK........Y.TTT",
	"TT.FFFFFFFF.KKKKKKK.SSSSSSSS..TT",
	"TT.FFFFFFFF..WWWWW..SSSSSSSS..TT",
	"TT.FFFFFFFF..WWWWW..SSSSSSSS...T",
	"T..FFFFFFFF.Y.WWW...SSSSSSSS...T",
	"T..FFFFFFFF.........SSSSSSSS...T",
	"T.wFFFFFFFF,,,,,,,,,SSSSSSSS..TT",
	"T.w..,,,,,,,,,,,,,,,,,,,,,,...TT",
	"T....,,A,,r,,,,,,,,,,,,,,,,...RT",
	"TT...,,,,,,,,,,,,,,,,,,,,,,....T",
	"TT..c.,,,,,,,,,,,,,,,,.......Y.TT",
	"T........L,,,,,,,,,,L.PPPPPP..TT",
	"T..o......,,,,,,,,,...PPPPPP...T",
	"T....D.....,,,,,,.....PPPPPP.U.T",
	"TTY.........,,,,......PPPPPPY..T",
	"TTT.MM.MM...,,,,....MM.MM....TTT",
	"TTT...o......,,,,B.......o...TTT",
	"TTTT......R..,,,,....R.....TTTTT",
	"TTTTT.U.....L,,,,L......U.TTTTTT",
	"TTTTTT..Y....,,,,.....Y..TTTTTTT",
	"TTTTTTTT.....,,,,......TTTTTTTTT",
	"TTTTTTTTTT...,,,,....TTTTTTTTTTT",
	"TTTTTTTTTTTTT,,,,TTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTT,,,,TTTTTTTTTTTTTTT",
]
const NPCS := [
	{"id": "smith", "x": 6, "y": 10, "name": "Blacksmith Doran", "tex": "smith", "flip": true, "art": "npc_smith", "faces": 1},
	{"id": "shop", "x": 24, "y": 9, "name": "Merchant Pell", "tex": "shop", "flip": false, "art": "npc_merchant", "faces": -1},
	{"id": "board", "x": 17, "y": 18, "name": "Road Board", "tex": "", "flip": false},
	{"id": "dummy", "x": 5, "y": 15, "name": "Training Dummy", "tex": "", "flip": false},
]
const SOLID := "TFSPArwcoDBKWLMYRU"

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
var npc_spr := {}
var birds: Birds
var flies: Array = []
var glow: Node2D
var soft: GradientTexture2D
var fxdata := {}
var petals: Array = []
var dust: Array = []
var dust_t := 0.0

## Wind in the trees and moving water, painted into the still village.png:
## village_motion.png (from tools/paint_village.py) marks leaf pixels (R = how far,
## G = the tree's own phase) and water (B: 255 waterfall, 128 pond).
const MAP_SHADER := """
shader_type canvas_item;
uniform sampler2D motion : filter_nearest;
uniform vec2 size;
uniform vec4 fall;
float disp(vec4 m) {
	if (m.r <= 0.0) { return 0.0; }
	float ph = m.g * 6.2832;
	float s = sin(TIME * 1.5 + ph) * 0.7 + sin(TIME * 2.6 + ph * 2.0) * 0.35 + sin(TIME * 0.4) * 0.45;
	return clamp(round(s * m.r * 1.25), -1.0, 1.0);
}
void fragment() {
	vec2 px = floor(UV * size);
	vec4 c = texture(TEXTURE, UV);
	vec4 m = texture(motion, UV);
	if (m.b > 0.9) {
		float sy = px.y - mod(floor(TIME * 26.0), 21.0);
		if (sy < fall.y) { sy += 21.0; }
		c = texture(TEXTURE, (vec2(px.x, sy) + 0.5) / size);
	} else if (m.b > 0.4) {
		float d = round(sin(px.y * 0.55 + TIME * 2.2) * 0.7);
		vec2 suv = (px + vec2(d, 0.0) + 0.5) / size;
		float sb = texture(motion, suv).b;
		if (sb > 0.4 && sb < 0.9) { c = texture(TEXTURE, suv); }
		float band = sin(px.x * 0.35 + px.y * 0.8 - TIME * 2.4) + sin(px.x * 0.12 - TIME * 1.1);
		if (band > 1.7) { c.rgb = mix(c.rgb, vec3(0.85, 0.97, 1.0), 0.35); }
	} else {
		for (int i = 0; i < 2; i++) {
			float k = i == 0 ? -1.0 : 1.0;
			vec2 suv = (px + vec2(k, 0.0) + 0.5) / size;
			vec4 sm = texture(motion, suv);
			if (sm.r > 0.0 && disp(sm) == -k) { c = texture(TEXTURE, suv); }
		}
	}
	COLOR = c;
}
"""

func _ready() -> void:
	var map := Sprite2D.new()
	map.texture = load("res://assets/sprites/village.png")
	map.centered = false
	add_child(map)
	_setup_map_motion(map)
	fx = Node2D.new()
	fx.z_index = 1
	fx.draw.connect(_draw_fx)
	add_child(fx)
	actors = Node2D.new()
	actors.y_sort_enabled = true
	actors.z_index = 2
	add_child(actors)
	_add_front(map)
	for n in NPCS:
		if n["tex"] == "":
			continue
		# drawn NPC art, animated like the hero (Puppet art mode)
		var s := Puppet.new()
		s.set_texture(Look.unit_art(String(n["art"])))
		actors.add_child(_feet(s))
		npc_spr[n["id"]] = s
	hero_spr = Puppet.new()
	actors.add_child(_feet(hero_spr))
	soft = GradientTexture2D.new()
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = gr
	glow = Node2D.new()
	glow.z_index = 3   # over the front cut-outs, so windows and lanterns still shine
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	glow.draw.connect(_draw_glow)
	add_child(glow)
	top_node = Node2D.new()
	top_node.z_index = 3
	top_node.draw.connect(_draw_top)
	add_child(top_node)
	birds = Birds.new(Rect2(0, 0, MW * TS, MH * TS - 40), 1.0, 3)
	for i in 16:
		flies.append({"x": randf() * MW * TS, "y": 40.0 + randf() * (MH * TS - 80), "ph": randf() * TAU})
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
	_update_npcs()
	birds.update(delta)
	_update_petals(delta)
	_update_dust(delta)
	cam.position = Vector2(hero.x * TS, hero.y * TS - 8)
	if randf() < 0.08:
		smoke.append({"x": 3 * TS + 22.0, "y": 3 * TS - 18.0, "t": t})
	fx.queue_redraw()
	glow.queue_redraw()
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
		dust_t += delta * spd
		if dust_t > 0.05:
			dust_t = 0.0
			_kick_dust(v)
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

## Y-sorting (Yahya's top-down tricks sheet): every tall object of the
## painted village (trees, lanterns, houses, stalls, the gate arch...) is
## also a cut-out on village_front.png. Each cut-out is a node whose
## position is its ground line (the tile row it stands on), and the hero and
## NPCs sort by their feet, so the hero walks behind a tree or under the arch.
func _add_front(map: Sprite2D) -> void:
	var tex: Texture2D = load("res://assets/sprites/village_front.png")
	if tex == null:
		return
	for o in VillageFx.DATA.get("front", []):
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(o[0], o[1], o[2], o[3])
		sp.position = Vector2(o[0], o[4])          # sort by the ground line
		sp.offset = Vector2(0, o[1] - o[4])        # but draw where it was painted
		sp.material = map.material                 # same tree sway as the map
		actors.add_child(sp)

## A sort anchor at the feet; the puppet (drawn from its top-left) hangs from it.
func _feet(p: Puppet) -> Node2D:
	var a := Node2D.new()
	a.add_child(p)
	return a

## Place a puppet whose anchor stands at `feet` (world coordinates).
func _place_at(p: Puppet, feet: Vector2, left: float, top: float, sc: float, flip: bool) -> void:
	var a := p.get_parent() as Node2D
	a.position = feet
	p.place(left - feet.x, top - feet.y, sc, flip)

func _update_hero_sprite() -> void:
	if Data.S == null:
		hero_spr.set_texture(Look.unit_art("hero_knight"))
	else:
		hero_spr.set_texture(Look.hero_texture())
	var bob := 0.0
	if moving:
		bob = round(absf(sin(walk_t * 10.0)))
		hero_spr.pose("walk", 0.0, walk_t)
	else:
		hero_spr.pose("idle", 0.0, Time.get_ticks_msec() / 1000.0)
	# drawn heroes are taller, so the village shows them a little smaller
	var hs := 0.8
	_place_at(hero_spr, Vector2(round(hero.x * TS - 0.5), round(hero.y * TS) + 1.0), round(hero.x * TS - 0.5) - 7.0 * hs, round(hero.y * TS) - 2.0 - 24.0 * hs + bob, hs, dir < 0)

## NPCs breathe, and turn to face the hero when he comes close.
func _update_npcs() -> void:
	var sc := 0.82
	for n in NPCS:
		if not npc_spr.has(n["id"]):
			continue
		var s: Puppet = npc_spr[n["id"]]
		var fx_ := float(n["x"] * TS + 8)
		var fy_ := float(n["y"] * TS + 14)
		var want := 1 if hero.x * TS > fx_ else -1
		if near != n["id"]:
			want = int(n["faces"])
		# the art faces n["faces"]; flip it when the wanted side differs
		var flip: bool = want != int(n["faces"])
		s.pose("idle", 0.0, t + n["x"] * 0.37)
		_place_at(s, Vector2(fx_, n["y"] * TS + 9), fx_ - 7.0 * sc, fy_ - 24.0 * sc, sc, flip)

func _unhandled_input(e: InputEvent) -> void:
	if not active or demo:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		press_world = get_global_mouse_position()
		if not joy.press(e.position):
			_tap(press_world)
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
	fx.draw_rect(Rect2(-16, MH * TS, MW * TS + 32, 100), Color("#2b4a2a"))
	for i in 90:
		var gx := float((i * 53) % (MW * TS))
		var gy := float(MH * TS + 4 + (i * 29) % 90)
		fx.draw_rect(Rect2(gx, gy, 2 + i % 3, 2), Color("#3f7a2c") if i % 2 else Color("#22451f"))
	_draw_water()
	_draw_lights()
	birds.draw_shadows(fx)
	_draw_dust()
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

## Moving water: the waterfall pours down, the pond glints and ripples
## where the falling water lands. The still picture is in village.png.
func _draw_water() -> void:
	var fx0 := 14.0 * TS + 4.0
	var fw := 32.0
	var y0 := 2.0 * TS + 2.0
	var y1 := 4.0 * TS + 6.0
	for i in 9:
		var x := fx0 + 2.0 + float((i * 7) % int(fw - 4.0))
		var len := 6.0 + float(i % 3) * 3.0
		var y := y0 + fmod(t * (70.0 + i * 6.0) + i * 23.0, y1 - y0 + len) - len
		var a := maxf(y0, y)
		var b := minf(y1, y + len)
		if b > a:
			fx.draw_rect(Rect2(x, floorf(a), 1, floorf(b - a)), Color(0.86, 0.97, 1.0, 0.85))
	# splash rings at the foot of the fall
	for i in 3:
		var k := fmod(t * 0.9 + i / 3.0, 1.0)
		var r := 3.0 + k * 10.0
		fx.draw_arc(Vector2(fx0 + fw * 0.5, y1 + 3.0), r, PI * 0.05, PI * 0.95, 10, Color(0.86, 0.97, 1.0, 0.6 * (1.0 - k)), 1.0)
	# glints drifting on the pond
	for i in 7:
		var gx := 13.0 * TS + 6.0 + fmod(i * 13.0 + t * (3.0 + i % 3), 5.0 * TS - 14.0)
		var gy := 5.0 * TS + 2.0 + float((i * 11) % 22) + sin(t * 1.3 + i) * 1.5
		if tile(int(gx / TS), int(gy / TS)) != "W":
			continue
		var on := sin(t * 3.0 + i * 1.9) > 0.2
		if on:
			fx.draw_rect(Rect2(floorf(gx), floorf(gy), 3, 1), Color(0.95, 1.0, 1.0, 0.8))

## Lantern glow, the forge's warm window, and fireflies near the forest.
func _draw_lights() -> void:
	for y in MH:
		for x in MW:
			if tile(x, y) != "L":
				continue
			var c := Vector2(x * TS + 12.0, y * TS - 3.0)
			var fl := 1.0 + 0.08 * sin(t * 9.0 + x) + 0.05 * sin(t * 23.0 + y)
			fx.draw_circle(c, 14.0 * fl, Color(1.0, 0.78, 0.35, 0.08))
			fx.draw_circle(c, 8.0 * fl, Color(1.0, 0.82, 0.42, 0.12))
			fx.draw_circle(c, 3.5, Color(1.0, 0.9, 0.55, 0.35))
	for i in flies.size():
		var f: Dictionary = flies[i]
		var p := Vector2(f["x"] + sin(t * 0.7 + f["ph"]) * 10.0, f["y"] + sin(t * 1.1 + f["ph"] * 2.0) * 6.0)
		var glow := 0.5 + 0.5 * sin(t * 2.2 + f["ph"] * 3.0)
		if glow < 0.25:
			continue
		fx.draw_rect(Rect2(floorf(p.x), floorf(p.y), 1, 1), Color(0.95, 1.0, 0.55, glow))
		fx.draw_circle(p, 2.5, Color(0.9, 1.0, 0.4, 0.12 * glow))

func _draw_top() -> void:
	var top := top_node
	_draw_petals()
	birds.draw(top)
	# speech bubbles
	for n in NPCS:
		if n["tex"] == "":
			continue
		if near == n["id"] or sin(t * 4.0) > 0.0:
			var b := Vector2(n["x"] * TS + 4, n["y"] * TS - 32)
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

func _setup_map_motion(map: Sprite2D) -> void:
	fxdata = VillageFx.DATA
	var mot: Texture2D = load("res://assets/sprites/village_motion.png")
	if mot == null:
		return
	var sh := Shader.new()
	sh.code = MAP_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("motion", mot)
	mat.set_shader_parameter("size", Vector2(map.texture.get_size()))
	var fa: Array = fxdata.get("fall", [0, 0, 0, 0])
	mat.set_shader_parameter("fall", Vector4(fa[0], fa[1], fa[2], fa[3]))
	map.material = mat

## Soft light: warm windows that breathe, lantern halos and slow sun shafts.
func _draw_glow() -> void:
	for r in fxdata.get("lights", []):
		var c := Vector2(r[0] + r[2] * 0.5, r[1] + r[3] * 0.5)
		var k := 0.85 + 0.15 * sin(t * 2.3 + c.x * 0.1) + 0.05 * sin(t * 11.0 + c.y)
		_soft(c, (r[2] * 0.5 + 16.0) * k, Color(1.0, 0.6, 0.2, 0.28))
		glow.draw_rect(Rect2(r[0], r[1], r[2], r[3]), Color(1.0, 0.75, 0.35, 0.14 * k))
	for y in MH:
		for x in MW:
			if tile(x, y) == "L":
				var lc := Vector2(x * TS + 12.0, y * TS - 3.0)
				var fl := 1.0 + 0.1 * sin(t * 8.0 + x * 3.0)
				_soft(lc, 26.0 * fl, Color(1.0, 0.65, 0.25, 0.22))
	# sun shafts falling from the upper left, drifting and breathing
	var sun := Color(1.0, 0.92, 0.65, 0.0)
	for i in 5:
		var bx := fmod(i * 131.0 + t * 4.0, MW * TS + 220.0) - 120.0
		var wdt := 18.0 + (i % 3) * 10.0
		var a := 0.045 + 0.03 * sin(t * 0.6 + i * 1.7)
		var top_c := Color(sun, a)
		var bot_c := Color(sun, 0.0)
		var pts := PackedVector2Array([Vector2(bx, -10), Vector2(bx + wdt, -10), Vector2(bx + wdt + 150, MH * TS * 0.75), Vector2(bx + 150, MH * TS * 0.75)])
		glow.draw_polygon(pts, PackedColorArray([top_c, top_c, bot_c, bot_c]))

func _soft(c: Vector2, r: float, col: Color) -> void:
	glow.draw_texture_rect(soft, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## Petals and leaves drifting down from the blossom, flower and autumn trees.
func _update_petals(delta: float) -> void:
	for src in fxdata.get("petals", []):
		if randf() < delta * 1.6:
			var a := randf() * TAU
			var r := sqrt(randf()) * float(src[2])
			petals.append({"x": src[0] + cos(a) * r, "y": src[1] + sin(a) * r * 0.7, "c": Color(src[3]),
				"fall": 12.0 + randf() * 18.0, "d": 0.0, "ph": randf() * TAU, "land": -1.0})
	var keep := []
	for p in petals:
		if p["land"] < 0.0:
			var vy := 8.0 + sin(t * 3.0 + p["ph"]) * 3.0
			p["y"] += vy * delta
			p["d"] += vy * delta
			p["x"] += (5.0 + sin(t * 2.2 + p["ph"]) * 9.0) * delta
			if p["d"] >= p["fall"]:
				p["land"] = t
			keep.append(p)
		elif t - p["land"] < 2.5:
			keep.append(p)
	petals = keep

func _draw_petals() -> void:
	for p in petals:
		var c: Color = p["c"]
		var x := floorf(p["x"])
		var y := floorf(p["y"])
		if p["land"] >= 0.0:
			c.a = 1.0 - (t - p["land"]) / 2.5
			top_node.draw_rect(Rect2(x, y, 2, 1), c)
			continue
		var spin := sin(t * 6.0 + p["ph"])
		if spin > 0.3:
			top_node.draw_rect(Rect2(x, y, 2, 1), c)
		elif spin < -0.3:
			top_node.draw_rect(Rect2(x, y, 1, 2), c.darkened(0.2))
		else:
			top_node.draw_rect(Rect2(x, y, 1, 1), c.lightened(0.2))

## Little clouds of soil behind the hero's feet (grass bits on the lawn).
func _kick_dust(v: Vector2) -> void:
	var fx_ := hero.x * TS - v.x * 7.0 + randf_range(-2.0, 2.0)
	var fy := hero.y * TS - 3.0 - v.y * 4.0 + randf_range(-1.0, 1.5)
	var ch := tile(int(hero.x), int(hero.y))
	var c := Color("#ecd3a0") if randf() < 0.7 else Color("#c99a62")
	if ch == ".":
		c = Color("#e0d6a8") if randf() < 0.6 else Color("#8fd35a")
	dust.append({"x": fx_, "y": fy, "vx": -v.x * 10.0 + randf_range(-6.0, 6.0), "t": t, "c": c})

func _update_dust(delta: float) -> void:
	var keep := []
	for d in dust:
		if t - d["t"] < 0.6:
			d["x"] += d["vx"] * delta
			d["y"] -= 5.0 * delta
			keep.append(d)
	dust = keep

func _draw_dust() -> void:
	for d in dust:
		var k: float = (t - d["t"]) / 0.6
		var r := floorf(2.0 + k * 5.0)
		var c: Color = d["c"]
		c.a = minf(1.0, 1.4 * (1.0 - k))
		fx.draw_rect(Rect2(floorf(d["x"] - r * 0.5), floorf(d["y"] - r * 0.5), r, r), c)
