extends Control
## The Weekend Event page from Yahya's Gemini parts (Dec 27): the event's own scene
## behind, the boss (or the player's commander) standing on its stone podium at the
## left, the shared bar, the fights left as coins and FIGHT in the middle, RANKING
## and PRIZES as two tabs on the right. One screen, no scrolling.
## Art: assets/art/events (tools/events_art.py). The page only draws and reports
## taps through `pick`; main.gd owns the event and hands the state in with refresh().

signal pick(id: String)   # back, fight, claim, wheel, range, tasks

const ART := "res://assets/art/events/"
const STAGE := preload("res://scripts/lobby_stage.gd")
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#f6e3b4")
const DIM := Color("#cdb892")
const OUT := Color("#1a0d05")
const GOLD := Color("#f2cf7a")
const RED := Color("#ff6a4a")
# where the podium's top is in each scene picture (2000 x 1125): centre x, top y
const PODIUM := {"boss": Vector2(520, 800), "civ": Vector2(418, 604)}
# how tall the figure stands there (the war tent's dais is small and far)
const WHO_H := {"boss": 640.0, "civ": 440.0}
# the bar frame's empty slot, as parts of the frame picture
const SLOT := Rect2(0.362, 0.285, 0.535, 0.425)

## status "loading" | "off" (between events) | "on"; kind "boss" | "civ"; title,
## timer, about (String); stand (commander rig id), stand_3d (Char3D id, wins),
## stand_k (size); bar {name, hp, max, dead} (boss) ; me {tries, of, line};
## side {name, crest, pts} (civ); top [{place, name, crest, val, me}];
## civs [{place, name, color, pts, me}]; prizes [[name, text]];
## prize {name, text} or absent; fight (button word); can_fight (bool).
var st := {}
var tab := "rank"
var _bg: TextureRect
var _stage: Control
var _body: Control
var _who: Control
var _who_key := ""
var _btns := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bg)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.02, 0.22)
	shade.position = -SIZE
	shade.size = SIZE * 3.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(shade)
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	resized.connect(_fit)
	_fit()
	_build()

## how much bigger than the stage the scene is drawn, so it covers a wider screen
func _cover() -> float:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	if k <= 0.0:
		return 1.0
	return maxf(size.x / (SIZE.x * k), size.y / (SIZE.y * k))

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5
	var s := _cover()
	_bg.size = SIZE * s
	_bg.position = (SIZE - _bg.size) * 0.5
	_place_who()

func refresh(state: Dictionary) -> void:
	st = state
	if is_inside_tree():
		_build()

# ---------------------------------------------------------------- parts
func _text(s: String, at: Vector2, w: float, px: int, col: Color, font := "bold", align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	if font == "head":
		l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres"))
	else:
		l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_%s.ttf" % font))
	var f: Font = l.get_theme_font("font")
	var size_px := px
	while size_px > 16 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > w:
		size_px -= 2
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(5, size_px / 5))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.5)
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		l.position = at - Vector2(0, l.size.y * 0.5)
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		l.position = at - Vector2(w, l.size.y * 0.5)
	else:
		l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(l)
	return l

## Several lines of small words inside a box.
func _para(s: String, r: Rect2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", 5)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(l)
	return l

func _pic(path: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(t)
	return t

## A plate stretched in its middle only (its corners keep their shape).
func _plate(nm: String, r: Rect2, side := 34) -> NinePatchRect:
	var tex: Texture2D = load(ART + nm + ".png")
	var n := NinePatchRect.new()
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.patch_margin_left = side
	n.patch_margin_right = side
	n.patch_margin_top = side
	n.patch_margin_bottom = side
	n.position = r.position
	n.size = r.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(n)
	return n

func _flat(r: Rect2, fill: Color, edge: Color, radius := 14, border := 3) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(p)
	return p

## A see-through button over a drawn one; it lights up while held. `word` is the
## button's (undrawn) text so tests can find it by name.
func _hit(id: String, r: Rect2, word: String, cb := Callable()) -> Button:
	var b := Button.new()
	b.name = "Ev_" + id
	b.text = word
	b.position = r.position
	b.size = r.size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	var none := StyleBoxEmpty.new()
	for s in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.24)
	lit.set_corner_radius_all(16)
	b.add_theme_stylebox_override("pressed", lit)
	if cb.is_valid():
		b.pressed.connect(cb)
	else:
		b.pressed.connect(func(): pick.emit(id))
	_btns[id] = b
	_body.add_child(b)
	return b

## Who stands on the podium: built once per model, moved when the screen changes.
func _place_who() -> void:
	if not is_instance_valid(_who):
		return
	var kind := String(st.get("kind", "boss"))
	var p: Vector2 = PODIUM.get(kind, PODIUM["boss"])
	# the scene grows from the stage's middle on wider screens: the podium moves with it
	var at := SIZE * 0.5 + (p - SIZE * 0.5) * _cover()
	var h := float(WHO_H.get(kind, 640.0)) * float(st.get("stand_k", 1.0))
	_who.size = Vector2(h, h / 0.86)
	_who.position = Vector2(at.x - _who.size.x * 0.5, at.y - _who.size.y * 0.97)

func _stand() -> void:
	var key := "%s|%s|%s" % [String(st.get("kind", "")), String(st.get("stand", "")), String(st.get("stand_3d", ""))]
	if key == _who_key and is_instance_valid(_who):
		_place_who()
		return
	if is_instance_valid(_who):
		_who.queue_free()
	_who = null
	_who_key = key
	if String(st.get("stand", "")) == "" and String(st.get("stand_3d", "")) == "":
		return
	var s = STAGE.new()
	s.rig_id = String(st.get("stand", ""))
	s.id3d = String(st.get("stand_3d", ""))
	s.feet_y = 0.97
	s.glow = false
	_who = s
	_stage.add_child(s)
	_stage.move_child(s, 2)   # over the scene and its shade, under the words
	_place_who()

# ---------------------------------------------------------------- the page
func _build() -> void:
	for c in _body.get_children():
		c.queue_free()
	_btns.clear()
	var kind := String(st.get("kind", "boss"))
	var status := String(st.get("status", "loading"))
	_bg.texture = load(ART + ("civ_bg.jpg" if kind == "civ" else "boss_bg.jpg"))
	_stand()
	# back, title, time
	_pic("res://assets/art/settings/back.png", Rect2(40, 34, 128, 128))
	_hit("back", Rect2(30, 24, 148, 148), "Back")
	# the Lucky Wheel (Fridays) opens from here
	_plate("tab_on" if bool(st.get("wheel_open", false)) else "tab_off", Rect2(40, 1006, 400, 92))
	_text("LUCKY WHEEL", Vector2(240, 1050), 330, 30, Color.WHITE if bool(st.get("wheel_open", false)) else GOLD, "head")
	_hit("wheel", Rect2(40, 1006, 400, 92), "Lucky Wheel")
	# the Archery Range (Tuesday and Wednesday)
	_plate("tab_on" if bool(st.get("range_open", false)) else "tab_off", Rect2(460, 1006, 400, 92))
	_text("ARCHERY RANGE", Vector2(660, 1050), 330, 30, Color.WHITE if bool(st.get("range_open", false)) else GOLD, "head")
	_hit("range", Rect2(460, 1006, 400, 92), "Archery Range")
	# the daily tasks (Arena fights count): a red dot when a prize waits
	var t_ready := bool(st.get("tasks_ready", false))
	_plate("tab_on" if t_ready else "tab_off", Rect2(880, 1006, 400, 92))
	_text("DAILY TASKS %d/%d" % [int(st.get("tasks_done", 0)), int(st.get("tasks_of", 3))], Vector2(1080, 1050), 330, 30, Color.WHITE if t_ready else GOLD, "head")
	_hit("tasks", Rect2(880, 1006, 400, 92), "Daily Tasks")
	if t_ready:
		_flat(Rect2(1244, 996, 34, 34), Color("#e23a2e"), Color("#fff3c4"), 17, 4)
	_text(String(st.get("title", "WEEKEND EVENT")).to_upper(), Vector2(1000, 78), 900, 64, GOLD, "head")
	if status == "on":
		_pic(ART + "badge_star.png", Rect2(1480, 22, 150, 130))
		_text("LIVE", Vector2(1555, 76), 76, 28, Color.WHITE)
	_text(String(st.get("timer", "")), Vector2(1000, 142), 900, 32, CREAM, "medium")
	if status == "loading":
		_text("Reading the event...", Vector2(1000, 560), 800, 44, CREAM)
		return
	_middle(kind, status)
	_right(kind)

func _coins(y: float, cx: float, left: int, of: int) -> void:
	var w := 86.0
	var gap := 14.0
	var x := cx - (of * w + (of - 1) * gap) * 0.5
	for i in of:
		_pic(ART + ("coin_on.png" if i < left else "coin_off.png"), Rect2(x + i * (w + gap), y, w, w))

func _middle(kind: String, status: String) -> void:
	var cx := 1105.0
	var me: Dictionary = st.get("me", {})
	var y := 196.0
	if kind == "boss":
		var bar: Dictionary = st.get("bar", {})
		_text(String(bar.get("name", "")).to_upper(), Vector2(cx, y + 14), 560, 40, CREAM, "head")
		var fr := Rect2(cx - 290, y + 44, 580, 580 * 200.0 / 613.0)
		var slot := Rect2(fr.position + SLOT.position * fr.size, SLOT.size * fr.size)
		var mx := maxf(1.0, float(bar.get("max", 1)))
		var k := clampf(float(bar.get("hp", 0)) / mx, 0.0, 1.0)
		_pic(ART + "boss_bar.png", fr)   # its slot is solid, so the red goes over it
		if k > 0.0:
			var clip := Control.new()
			clip.clip_contents = true
			clip.position = slot.position
			clip.size = Vector2(slot.size.x * k, slot.size.y)
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_body.add_child(clip)
			var fill := TextureRect.new()
			fill.texture = load(ART + "boss_fill.png")
			fill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fill.stretch_mode = TextureRect.STRETCH_SCALE
			fill.size = slot.size
			fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.add_child(fill)
		var num := "DEFEATED" if bool(bar.get("dead", false)) else "%s / %s" % [_n(int(bar.get("hp", 0))), _n(int(mx))]
		CountUp.put(_text(num, slot.get_center() + Vector2(0, -2), slot.size.x - 20, 34, Color.WHITE), num, "boss_hp")
		y = fr.end.y + 18
	else:
		var side: Dictionary = st.get("side", {})
		_plate("tab_off", Rect2(cx - 290, y, 580, 190))
		var crest := String(side.get("crest", ""))
		if crest != "" and ResourceLoader.exists(crest):
			_pic(crest, Rect2(cx - 258, y + 35, 120, 120))
		_text("YOUR SIDE", Vector2(cx + 60, y + 48), 360, 28, DIM)
		_text(String(side.get("name", "")).to_upper(), Vector2(cx + 60, y + 94), 380, 46, GOLD, "head")
		var pts := "%s points" % _n(int(side.get("pts", 0)))
		CountUp.put(_text(pts, Vector2(cx + 60, y + 144), 360, 30, CREAM, "medium"), pts, "civ_pts")
		y += 208
	_para(String(st.get("about", "")), Rect2(cx - 300, y, 600, 104), 26, CREAM)
	y += 116
	if st.get("prize") is Dictionary:
		var pz: Dictionary = st["prize"]
		_pic(ART + "badge_seal.png", Rect2(cx - 300, y, 110, 110))
		_para("Your prize from the last event (%s): %s" % [String(pz.get("name", "")), String(pz.get("text", ""))], Rect2(cx - 180, y + 4, 480, 104), 24, GOLD)
		y += 118
		_plate("tab_on", Rect2(cx - 220, y, 440, 104))
		_text("CLAIM PRIZE", Vector2(cx, y + 50), 360, 46, Color.WHITE, "head")
		_hit("claim", Rect2(cx - 220, y, 440, 104), "Claim prize")
		y += 122
	if status != "on":
		_plate("tab_off", Rect2(cx - 220, y, 440, 110)).modulate = Color(1, 1, 1, 0.85)
		_text("LOCKED", Vector2(cx, y + 53), 360, 48, DIM, "head")
		return
	var of := int(me.get("of", 3))
	var left := int(me.get("tries", 0))
	_text("FIGHTS LEFT TODAY", Vector2(cx, y + 12), 500, 26, DIM)
	_coins(y + 32, cx, left, of)
	y += 134
	var can := bool(st.get("can_fight", false))
	var fb := _plate("tab_on" if can else "tab_off", Rect2(cx - 240, y, 480, 120))
	_text(String(st.get("fight", "FIGHT")).to_upper(), Vector2(cx, y + 58), 400, 54, Color.WHITE if can else DIM, "head")
	if can:
		_hit("fight", Rect2(cx - 240, y, 480, 120), String(st.get("fight", "Fight")))
	else:
		fb.modulate = Color(1, 1, 1, 0.8)
	y += 134
	_para(String(me.get("line", "")), Rect2(cx - 300, y, 600, 70), 26, CREAM)

func _right(kind: String) -> void:
	var px := 1440.0
	var pw := 520.0
	var ty := 196.0
	for i in 2:
		var id: String = ["rank", "prizes"][i]
		var word: String = ["RANKING", "PRIZES"][i]
		var r := Rect2(px + i * (pw * 0.5 + 4) - 2, ty, pw * 0.5, 84)
		var on := tab == id
		_plate("tab_on" if on else "tab_off", r)
		_text(word, r.get_center() + Vector2(0, -2), r.size.x - 50, 32, Color.WHITE if on else DIM, "head")
		_hit("tab_" + id, r, word, _tab.bind(id))
	var box := Rect2(px, ty + 96, pw, 770)
	_flat(box, Color(0.07, 0.05, 0.04, 0.78), Color("#8a6a3a"))
	var x := box.position.x + 22
	var w := box.size.x - 44
	var y := box.position.y + 44
	if tab == "prizes":
		for p in st.get("prizes", []):
			_text(String(p[0]), Vector2(x, y), w, 30, GOLD, "bold", HORIZONTAL_ALIGNMENT_LEFT)
			var body := _para(String(p[1]), Rect2(x, y + 22, w, 150), 25, CREAM)
			body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			y += 236
		return
	if kind == "civ":
		var rows: Array = st.get("civs", [])
		var best := 1.0
		for rr in rows:
			best = maxf(best, float(rr.get("pts", 0)))
		var step := minf(88.0, (box.size.y - 40) / maxf(1.0, rows.size()))
		for rr in rows:
			var mine := bool(rr.get("me", false))
			var col := GOLD if mine else CREAM
			_text("#%d  %s%s" % [int(rr.get("place", 0)), String(rr.get("name", "")), "  (you)" if mine else ""], Vector2(x, y - 8), w - 120, 28, col, "bold", HORIZONTAL_ALIGNMENT_LEFT)
			_text(_n(int(rr.get("pts", 0))), Vector2(x + w, y - 8), 120, 28, col, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
			_flat(Rect2(x, y + 16, w, 16), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 8, 0)
			var k := float(rr.get("pts", 0)) / best
			if k > 0.0:
				_flat(Rect2(x, y + 16, maxf(16.0, w * k), 16), Color(String(rr.get("color", "#c8a24a"))), Color(0, 0, 0, 0), 8, 0)
			y += step
		return
	var top: Array = st.get("top", [])
	if top.is_empty():
		_para("Nobody has fought yet.\nStrike first!", Rect2(x, y + 200, w, 120), 30, DIM)
		return
	var stp := minf(70.0, (box.size.y - 40) / maxf(1.0, top.size()))
	for rr in top:
		var mine2 := bool(rr.get("me", false))
		var c2 := GOLD if mine2 else CREAM
		if mine2:
			_flat(Rect2(x - 10, y - stp * 0.5 + 4, w + 20, stp - 8), Color(1.0, 0.82, 0.4, 0.14), Color(0, 0, 0, 0), 10, 0)
		_text("#%d" % int(rr.get("place", 0)), Vector2(x, y), 66, 28, c2, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		var crest := String(rr.get("crest", ""))
		if crest != "" and ResourceLoader.exists(crest):
			_pic(crest, Rect2(x + 70, y - 22, 44, 44))
		_text(String(rr.get("name", "")), Vector2(x + 124, y), w - 124 - 130, 28, c2, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		_text(_n(int(rr.get("val", 0))), Vector2(x + w, y), 130, 28, c2, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
		y += stp

func _tab(id: String) -> void:
	tab = id
	_build()

## 12345 -> "12,345"
static func _n(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
