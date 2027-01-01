extends Control
## The Arena page (Yahya's Gemini design, Dec 26): a moving arena behind, the top
## bar, the player's rank, the Competition strip, three battle cards (1 VS 1 ranked,
## 2 VS 2 and 4 VS 4 team battles) each with a FIGHT button, and three wooden buttons.
## Every picture is one of his parts (tools/arena_page_art.py); words and numbers are
## live text. Places are in the mock-up's own 2000 x 1125 pixels and the whole stage
## is scaled to the screen. The page shows; main.gd decides (signal pick).

signal pick(id: String)   # back, gold, gems, fight1, fight2, fight4, friend, comp, event

const ART := "res://assets/art/arena2/"
const SIZE := Vector2(2000, 1125)
const COLS := 6
const ROWS := 5
const FPS := 10.0
const GOLD := Color("#f5c542")
const CREAM := Color("#fbe9c4")
const OUT := Color("#2a1608")
const TIERS := ["bronze", "silver", "gold", "platinum", "diamond", "crown"]
const CARDS := {
	"fight1": {"r": Rect2(130, 450, 850, 470), "art": "art_1v1", "frame": "card_big", "t": "1 VS 1", "s": "RANKED DUEL AGAINST A REAL PLAYER", "bw": 380.0},
	"fight2": {"r": Rect2(1020, 450, 405, 470), "art": "art_2v2", "frame": "card_small", "t": "2 VS 2", "s": "TEAM BATTLE", "bw": 290.0},
	"fight4": {"r": Rect2(1465, 450, 405, 470), "art": "art_4v4", "frame": "card_small", "t": "4 VS 4", "s": "TEAM BATTLE", "bw": 290.0},
}
const WOOD := {"friend": ["CHALLENGE A FRIEND", 165.0], "comp": ["COMPETITION", 592.0], "event": ["WEEKEND EVENT", 1019.0], "tasks": ["DAILY TASKS", 1446.0]}

## Asked every half second: {"gold", "gems", "tier" (name), "tier_idx", "line" (points,
## wins, losses), "comp" (the strip's words), "sub1" (words under 1 VS 1), "btn1" (the
## big button's word), "sub2" / "btn2" / "sub4" / "btn4" (the team cards while looking for players), "searching" (bool: the emblem turns), "on" (bool: the big button works), "team_note"}.
var state_cb: Callable
var _stage: Control
var _bg: _Film
var _t := 0.0
var _gold: Label
var _gems: Label
var _badge: TextureRect
var _tier: Label
var _line: Label
var _comp: Label
var _subs := {}
var _btns := {}
var _btn_lbl := {}
var _rank_box: Control
var _comp_box: Control
var _tier_was := -1
var _search: TextureRect
# the daily tasks (Yahya, Jan 2): the fourth wooden button opens this small window
var _tasks_box: Control
var _task_rows := []      # per task: {"t": Label, "n": Label, "bar": ColorRect, "btn": Button, "word": Label}
var _tasks_dot: Control

## One of his moving pictures: a sheet of COLS x ROWS frames, played there and back
## (so the loop never jumps), filling its box.
class _Film extends Control:
	var tex: Texture2D
	var t := 0.0
	var shade := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		var was := int(t * FPS)
		t += dt
		if int(t * FPS) != was:
			queue_redraw()
	func _draw() -> void:
		if tex == null:
			return
		var n := COLS * ROWS
		var i := int(t * FPS) % (n * 2 - 2)
		if i >= n:
			i = n * 2 - 2 - i
		var fs := tex.get_size() / Vector2(COLS, ROWS)
		var src := Rect2(Vector2(i % COLS, i / COLS) * fs, fs)
		# fill the box: cut the frame's sides or top and bottom
		var k := maxf(size.x / fs.x, size.y / fs.y)
		var vis := size / k
		src = Rect2(src.position + (fs - vis) * 0.5, vis).grow(-0.5)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), src)
		if shade > 0.0:
			# darker at the top, behind the card's title
			var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, size.y * 0.42), Vector2(0, size.y * 0.42)])
			var c := Color(0.08, 0.05, 0.03, shade)
			draw_polygon(pts, PackedColorArray([c, c, Color(c, 0.0), Color(c, 0.0)]))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_bg = _Film.new()
	_bg.tex = load(ART + "bg.jpg")
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	# top bar: back button, title plate, gold and gems
	var bar: Texture2D = load(ART + "topbar.png")
	var bh := SIZE.x * bar.get_height() / bar.get_width()
	_stage.add_child(_pic(bar, Rect2(0, 22, SIZE.x, bh)))
	var mid := 22 + bh * 0.5
	_stage.add_child(_text("ARENA", Vector2(1000, mid - 2), 420, 66, GOLD))
	_gold = _text("", Vector2(1620, mid), 150, 40, CREAM)
	_stage.add_child(_gold)
	_gems = _text("", Vector2(1870, mid), 130, 40, CREAM)
	_stage.add_child(_gems)
	_stage.add_child(_hit("back", Rect2(40, mid - 70, 140, 140), 0.5))
	_stage.add_child(_hit("gold", Rect2(1480, mid - 45, 230, 90), 0.3))
	_stage.add_child(_hit("gems", Rect2(1730, mid - 45, 230, 90), 0.3))
	# rank: badge, name and the points line on the golden strip
	_rank_box = Control.new()
	_rank_box.position = Vector2(120, 215)
	_rank_box.size = Vector2(800, 210)
	_rank_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_rank_box)
	var plate: Texture2D = load(ART + "rank_plate.png")
	# the badge stands clear of the strip, left of its tip; name and points sit inside
	# the strip's golden field (it starts after the tip, 16% in)
	var ph := 150.0
	var pw := ph * plate.get_width() / plate.get_height()
	_rank_box.add_child(_pic(plate, Rect2(178, 30, pw, ph)))
	_badge = _pic(null, Rect2(0, 12, 186, 186))
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rank_box.add_child(_badge)
	var tx := 178 + pw * 0.17
	_tier = _text("", Vector2(0, 0), 520, 50, Color("#fff6d8"), HORIZONTAL_ALIGNMENT_LEFT)
	_tier.add_theme_color_override("font_outline_color", Color("#5a3206"))
	_tier.position = Vector2(tx, 30 + ph * 0.36 - _tier.size.y * 0.5)
	_rank_box.add_child(_tier)
	_line = _text("", Vector2(0, 0), 600, 27, Color("#fff6d8"), HORIZONTAL_ALIGNMENT_LEFT)
	_line.add_theme_color_override("font_outline_color", Color("#5a3206"))
	_line.position = Vector2(tx + 2, 30 + ph * 0.67 - _line.size.y * 0.5)
	_rank_box.add_child(_line)
	# Competition strip
	var cp: Texture2D = load(ART + "comp_plate.png")
	_comp_box = _pic(cp, Rect2(1140, 276, 730, 730.0 * cp.get_height() / cp.get_width()))
	_stage.add_child(_comp_box)
	_comp = _text("", Vector2(0, 0), 600, 31, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_comp.position = Vector2(1140 + 104, 276 + _comp_box.size.y * 0.5 - _comp.size.y * 0.5)
	_stage.add_child(_comp)
	_stage.add_child(_hit("comp", Rect2(_comp_box.position, _comp_box.size), 0.2))
	# three battle cards
	var fight: Texture2D = load(ART + "btn_fight.png")
	for id in CARDS:
		var c: Dictionary = CARDS[id]
		var r: Rect2 = c["r"]
		var film := _Film.new()
		var art := ART + String(c["art"]) + ".jpg"
		film.tex = load(art if ResourceLoader.exists(art) else ART + "art_1v1.jpg")
		film.shade = 0.78
		film.position = r.position + Vector2(18, 18)
		film.size = r.size - Vector2(36, 36)
		_stage.add_child(film)
		var fr := NinePatchRect.new()
		fr.texture = load(ART + String(c["frame"]) + ".png")
		fr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var m := int(fr.texture.get_height() * 0.16)
		fr.patch_margin_left = m
		fr.patch_margin_right = m
		fr.patch_margin_top = m
		fr.patch_margin_bottom = m
		fr.position = r.position
		fr.size = r.size
		# the part is drawn at twice the size it is shown at
		fr.scale = Vector2(0.5, 0.5)
		fr.size = r.size * 2.0
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(fr)
		_stage.add_child(_text(String(c["t"]), Vector2(r.get_center().x, r.position.y + 68), r.size.x - 40, 82, GOLD))
		var sub := _text(String(c["s"]), Vector2(r.get_center().x, r.position.y + 126), r.size.x - 44, 30, CREAM)
		_stage.add_child(sub)
		_subs[id] = sub
		var bw: float = c["bw"]
		var bhh := bw * fight.get_height() / fight.get_width()
		var b := _plate_btn(id, fight, Rect2(r.get_center().x - bw * 0.5, r.end.y - bhh * 0.62, bw, bhh), "FIGHT", int(bhh * 0.46), Color("#fff3c4"), Color("#6b3a05"))
		_stage.add_child(b)
	# the turning emblem while an opponent is searched, in the middle of the big card
	var sr: Rect2 = CARDS["fight1"]["r"]
	_search = _pic(load(ART + "search.png") if ResourceLoader.exists(ART + "search.png") else null, Rect2(sr.get_center() + Vector2(-95, -50), Vector2(190, 190)))
	_search.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_search.pivot_offset = Vector2(95, 95)
	_search.visible = false
	_stage.add_child(_search)
	# three wooden buttons
	var wood: Texture2D = load(ART + "btn_wood.png")
	for id in WOOD:
		var w: Array = WOOD[id]
		_stage.add_child(_plate_btn(id, wood, Rect2(float(w[1]), 998, 390, 390.0 * wood.get_height() / wood.get_width()), String(w[0]), 32, CREAM, OUT))
	_tasks_build(wood)
	resized.connect(_fit)
	_fit()
	refresh()

## The daily tasks window: three lines, each with its count, a bar and a Claim button.
## Hidden until the DAILY TASKS button is pressed; a tap outside closes it.
func _tasks_build(wood: Texture2D) -> void:
	var tb: Button = _btns["tasks"]
	_tasks_dot = Panel.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("#e23a2e")
	ds.set_corner_radius_all(17)
	ds.set_border_width_all(4)
	ds.border_color = Color("#fff3c4")
	_tasks_dot.add_theme_stylebox_override("panel", ds)
	_tasks_dot.size = Vector2(34, 34)
	_tasks_dot.position = Vector2(tb.size.x - 40, -6)
	_tasks_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tasks_dot.visible = false
	tb.add_child(_tasks_dot)
	tb.pressed.connect(func():
		refresh()
		_tasks_box.visible = true)
	_tasks_box = Control.new()
	_tasks_box.size = SIZE
	_tasks_box.visible = false
	_stage.add_child(_tasks_box)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.0, 0.62)
	dim.size = SIZE
	_tasks_box.add_child(dim)
	var shut := Button.new()
	shut.flat = true
	shut.size = SIZE
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(func(): _tasks_box.visible = false)
	_tasks_box.add_child(shut)
	var box := Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("#3a2110")
	bs.set_corner_radius_all(28)
	bs.set_border_width_all(8)
	bs.border_color = Color("#c98a2b")
	bs.shadow_color = Color(0, 0, 0, 0.5)
	bs.shadow_size = 24
	box.add_theme_stylebox_override("panel", bs)
	box.position = Vector2(430, 250)
	box.size = Vector2(1140, 640)
	_tasks_box.add_child(box)
	box.add_child(_text("DAILY TASKS", Vector2(570, 70), 800, 58, GOLD))
	box.add_child(_text("New tasks every day", Vector2(570, 128), 800, 28, CREAM))
	var bh := 300.0 * wood.get_height() / wood.get_width()
	for i in 3:
		var y := 215.0 + i * 140.0
		var t := _text("", Vector2(0, 0), 560, 40, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		t.position = Vector2(60, y - 52)
		box.add_child(t)
		var back := ColorRect.new()
		back.color = Color("#1c0f06")
		back.position = Vector2(60, y + 12)
		back.size = Vector2(430, 22)
		box.add_child(back)
		var bar := ColorRect.new()
		bar.color = GOLD
		bar.position = back.position
		bar.size = Vector2(0, 22)
		box.add_child(bar)
		var n := _text("", Vector2(0, 0), 110, 30, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		n.position = Vector2(505, y + 2)
		box.add_child(n)
		var g := _text("", Vector2(700, y), 170, 38, GOLD)
		box.add_child(g)
		var b := _plate_btn("task%d" % i, wood, Rect2(790, y - bh * 0.5, 300, bh), "CLAIM", 30, CREAM, OUT)
		box.add_child(b)
		_task_rows.append({"t": t, "n": n, "bar": bar, "gold": g, "btn": b, "word": _btn_lbl["task%d" % i]})

func _pic(tex: Texture2D, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## A line of text centred on `at` (or placed by hand when aligned left).
func _text(s: String, at: Vector2, w: float, px: int, col: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_bold.ttf"))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(6, px / 5))
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.4)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A see-through button over a drawn thing; it lights up while held.
func _hit(id: String, r: Rect2, round_k: float) -> Button:
	var b := Button.new()
	b.name = "Arena_" + id
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.18)
	lit.set_corner_radius_all(int(minf(r.size.x, r.size.y) * round_k))
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func(): pick.emit(id))
	_btns[id] = b
	return b

## One of his button plates with a live word on it. The Button carries the word as
## its text too (see-through), so the lessons can find it.
func _plate_btn(id: String, tex: Texture2D, r: Rect2, word: String, px: int, col: Color, out: Color) -> Button:
	var b := _hit(id, r, 0.3)
	var p := _pic(tex, Rect2(Vector2.ZERO, r.size))
	p.show_behind_parent = true
	b.add_child(p)
	var l := _text(word, r.size * 0.5 - Vector2(0, 2), r.size.x * 0.8, px, col)
	l.add_theme_color_override("font_outline_color", out)
	b.add_child(l)
	_btn_lbl[id] = l
	b.pivot_offset = r.size * 0.5
	b.button_down.connect(func(): b.scale = Vector2(0.96, 0.96))
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	return b

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = ((size - SIZE * k) * 0.5).round()

func _process(dt: float) -> void:
	if _search.visible:
		_search.rotation += dt * 1.6
	_t += dt
	if _t >= 0.5:
		_t = 0.0
		refresh()

func refresh() -> void:
	if not state_cb.is_valid():
		return
	var s: Dictionary = state_cb.call()
	CountUp.put(_gold, String(s.get("gold", "")), "gold")
	CountUp.put(_gems, String(s.get("gems", "")), "gems")
	var ti := clampi(int(s.get("tier_idx", 0)), 0, TIERS.size() - 1)
	if ti != _tier_was:
		_tier_was = ti
		_badge.texture = load(ART + "rank_%s.png" % TIERS[ti])
	_tier.text = String(s.get("tier", "")).to_upper()
	_line.text = String(s.get("line", ""))
	_comp.text = String(s.get("comp", ""))
	(_subs["fight1"] as Label).text = String(s.get("sub1", CARDS["fight1"]["s"]))
	(_btn_lbl["fight1"] as Label).text = String(s.get("btn1", "FIGHT"))
	_search.visible = bool(s.get("searching", false))
	var on := bool(s.get("on", true))
	(_btns["fight1"] as Button).modulate = Color.WHITE if on else Color(0.62, 0.62, 0.62)
	var note := String(s.get("team_note", ""))
	var tasks: Array = s.get("tasks", [])
	var done := 0
	var ready := false
	for i in mini(tasks.size(), _task_rows.size()):
		var tk: Dictionary = tasks[i]
		var row: Dictionary = _task_rows[i]
		var have := int(tk["have"])
		var need := maxi(1, int(tk["need"]))
		var full := have >= need
		var paid := bool(tk["claimed"])
		done += 1 if full else 0
		ready = ready or (full and not paid)
		(row["t"] as Label).text = String(tk["t"])
		(row["n"] as Label).text = "%d/%d" % [have, need]
		(row["bar"] as ColorRect).size.x = 430.0 * have / need
		(row["gold"] as Label).text = "+%d GOLD" % int(tk["gold"])
		(row["word"] as Label).text = "DONE" if paid else "CLAIM"
		var tbn: Button = row["btn"]
		tbn.disabled = paid or not full
		tbn.modulate = Color.WHITE if (full and not paid) else Color(0.55, 0.55, 0.55)
	if _btn_lbl.has("tasks"):
		(_btn_lbl["tasks"] as Label).text = "DAILY TASKS %d/%d" % [done, maxi(1, tasks.size())]
		_tasks_dot.visible = ready
	for n in ["2", "4"]:
		var id: String = "fight" + n
		(_subs[id] as Label).text = String(s.get("sub" + n, note if note != "" else String(CARDS[id]["s"])))
		(_btn_lbl[id] as Label).text = String(s.get("btn" + n, "FIGHT"))

## Where a lesson points: "rank", "comp", "friend", "find".
func spot(key: String) -> Control:
	match key:
		"rank": return _rank_box
		"comp": return _comp_box
		"friend": return _btns.get("friend")
		"find": return _btns.get("fight1")
	return null
