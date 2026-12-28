extends Control
## The Archery Range page (Yahya, Dec 27): the midweek event, Tuesday and Wednesday.
## Behind: Yahya's living training ground (tools: see ART). Left: the player's shooter commander in 3D on its podium. Middle: the rules, tries and best score.
## Right: the prizes by score. Plates are drawn in code until Yahya's Gemini parts
## arrive. The page only draws and reports through `pick`; main.gd starts the try.

signal pick(id: String)   # back, start

const EV := "res://assets/art/events/"
const SET := "res://assets/art/settings/"
const STAGE := preload("res://scripts/lobby_stage.gd")
const SIZE := Vector2(2000, 1125)
const ART := "res://assets/art/range/"
## where the feet stand on the film's podium, in stage points
const PODIUM := Vector2(397, 842)
const CREAM := Color("#f6e3b4")
const DIM := Color("#cdb892")
const OUT := Color("#1a0d05")
const GOLD := Color("#f2cf7a")

## open (bool), days (to Tuesday), civ, shooter (rig id or ""), shooter_name,
## tries, of, best, why ("" = may start), tiers [{n, at, text}], last {score, n, text} or absent
var st := {}
var busy := false
var _stage: Control
var _body: Control
var _btns := {}
var _arc_at: Control
var _arc_txt := ""
var _t0 := 0
const ARCHERY := preload("res://scripts/archery.gd")

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	# behind everything, for phones wider than 16:9: the still scene, dimmed
	var wide := TextureRect.new()
	wide.texture = load(ART + "bg.jpg")
	wide.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wide.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wide.modulate = Color(0.35, 0.3, 0.28)
	wide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wide)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	# Yahya's living training ground (a 5 second loop cut from his Gemini film); the
	# still picture stays under it until the film's first frame shows
	var still := TextureRect.new()
	still.texture = load(ART + "bg.jpg")
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.stretch_mode = TextureRect.STRETCH_SCALE
	still.size = SIZE
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(still)
	var film := VideoStreamPlayer.new()
	film.stream = load(ART + "bg.ogv")
	film.loop = true
	film.expand = true
	film.volume_db = -80.0
	film.size = SIZE
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(film)
	film.play()
	# the shooter stands on the scene's stone podium
	if String(st.get("shooter", "")) != "":
		var s = STAGE.new()
		s.rig_id = String(st["shooter"])
		s.feet_y = 0.97
		s.glow = false
		s.size = Vector2(480, 560)
		s.position = PODIUM - Vector2(240, 543)
		_stage.add_child(s)
	_build()
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

func refresh(state: Dictionary) -> void:
	st = state
	_t0 = Time.get_ticks_msec()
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
	l.position = at - (Vector2(0, l.size.y * 0.5) if align == HORIZONTAL_ALIGNMENT_LEFT else l.size * 0.5)
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		l.position = at - Vector2(w, l.size.y * 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(l)
	return l

func _pic(path: String, r: Rect2, keep := true) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(t)
	return t

func _flat(r: Rect2, fill: Color, edge: Color, radius := 18) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(p)

func _hit(id: String, r: Rect2, word: String) -> void:
	var b := Button.new()
	b.name = "Rg_" + id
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
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.22)
	lit.set_corner_radius_all(20)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func():
		if busy and id != "back":
			return
		pick.emit(id))
	_btns[id] = b
	_body.add_child(b)

# dark words written on parchment, no outline
func _ink(txt: String, at: Vector2, w: float, px: int, font := "bold", col := Color("#4a2c12")) -> Label:
	var l := _text(txt, at, w, px, col, font)
	l.add_theme_constant_override("outline_size", 0)
	return l

func _nine(nm: String, r: Rect2, m: int) -> void:
	var n := NinePatchRect.new()
	n.texture = load(ART + nm + ".png")
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		n.set_patch_margin(side, m)
	n.position = r.position
	n.size = r.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(n)

const TILE := {"gold": "yellow", "bp": "blue", "whet": "green"}

## Words along the ribbon's bend: every letter sits on the curve and leans with it.
## `sag` = how much lower the middle hangs than a point `half` to its side.
func _arc(txt: String, mid: Vector2, px: int, half: float, sag: float, col: Color) -> void:
	for c in _arc_at.get_children():
		c.queue_free()
	var f: Font = load("res://assets/fonts/alegreya_sans_bold.ttf")
	var total := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while px > 16 and total > half * 2.0:
		px -= 1
		total = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := -total * 0.5
	for i in txt.length():
		var ch := txt[i]
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if ch != " ":
			var cx := x + w * 0.5
			var l := Label.new()
			l.set_meta("hs", true)
			l.text = ch
			l.add_theme_font_override("font", f)
			l.add_theme_font_size_override("font_size", px)
			l.add_theme_color_override("font_color", col)
			l.size = Vector2(w, px * 1.4)
			l.pivot_offset = l.size * 0.5
			l.position = mid + Vector2(cx, -sag * (cx / half) * (cx / half)) - l.size * 0.5
			l.rotation = atan(-2.0 * sag * cx / (half * half))
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_arc_at.add_child(l)
		x += w

func _clock() -> void:
	if not is_instance_valid(_arc_at):
		return
	var secs := int(st.get("secs", 0)) - int((Time.get_ticks_msec() - _t0) / 1000)
	var t := ("Ends in " if bool(st.get("open", false)) else "Opens in ") + ARCHERY.clock_text(secs)
	if t != _arc_txt or _arc_at.get_child_count() == 0:
		_arc_txt = t
		_arc(t, Vector2(1000, 320), 30, 185, 9.0, Color("#4a2c12"))

func _process(_dt: float) -> void:
	_clock()

# ---------------------------------------------------------------- the page
## All plates are Yahya's Gemini parts (tools/range_art.py -> assets/art/range).
func _build() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	var open := bool(st.get("open", false))
	_pic(SET + "back.png", Rect2(28, 22, 160, 160))
	_hit("back", Rect2(28, 22, 160, 160), "Back")
	# the sign: crest plate, wooden board, ribbon under it
	_pic(ART + "title.png", Rect2(700, -6, 600, 294), false)
	_ink("CROWN 96", Vector2(1000, 78), 300, 30, "bold", Color("#3a2408"))
	_text("ARCHERY RANGE", Vector2(1000, 178), 520, 42, GOLD, "head")
	_pic(ART + "title_ribbon.png", Rect2(740, 268, 520, 93), false)
	# the ribbon: how long the two-day event still runs (or until it opens); the words
	# bend with the ribbon, which hangs lowest in its middle
	_arc_at = Control.new()
	_arc_at.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_arc_at)
	_clock()
	# the shooter's name over the podium
	if String(st.get("shooter", "")) != "":
		_pic(ART + "plaque.png", Rect2(PODIUM.x - 230, 206, 460, 126), false)
		_text("YOUR SHOOTER", Vector2(PODIUM.x, 246), 330, 22, DIM)
		_text(String(st.get("shooter_name", "")).to_upper(), Vector2(PODIUM.x, 280), 330, 34, GOLD, "head")
	# the middle: how it goes
	var mx := 690.0
	_pic(ART + "rules.png", Rect2(mx, 372, 620, 356), false)
	_text("HOW IT GOES", Vector2(mx + 310, 418), 300, 30, GOLD, "head")
	var lines := ["60 seconds. Hit the moving targets.", "Near 10, far 20, the gold one 50.", "The centre of a target counts double.", "Only owners of a shooter may enter."]
	for i in lines.size():
		_ink(lines[i], Vector2(mx + 310, 504 + i * 50), 520, 30, "medium")
	_nine("counter", Rect2(mx, 738, 300, 176), 70)
	_text("TRIES TODAY", Vector2(mx + 150, 782), 240, 26, DIM)
	_text("%d / %d" % [int(st.get("tries", 0)), int(st.get("of", 3))], Vector2(mx + 150, 846), 240, 64, GOLD, "head")
	_nine("counter", Rect2(mx + 320, 738, 300, 176), 70)
	_text("BEST SCORE", Vector2(mx + 470, 782), 240, 26, DIM)
	CountUp.put(_text(ARCHERY.short(int(st.get("best", 0))), Vector2(mx + 470, 846), 220, 64, GOLD, "head"), ARCHERY.short(int(st.get("best", 0))), "range_best")
	if st.get("last") is Dictionary:
		var l: Dictionary = st["last"]
		_pic(ART + "result.png", Rect2(mx + 30, 906, 560, 154), false)
		var pts := "%s: %s POINTS" % [String(l.get("n", "")).to_upper(), ARCHERY.short(int(l.get("score", 0)))]
		CountUp.put(_ink(pts, Vector2(mx + 310, 962), 400, 30), pts, "range_last", true, -1.0, ":")
		_ink("Prize: " + String(l.get("text", "")), Vector2(mx + 310, 998), 420, 22, "medium")
	# the right: prizes by score, each a row of tiles
	# The panel's board (inside its frame) holds four rows; every row is laid out on
	# one grid: badge | name ... score on the first line, tiles with counts on the second.
	var px := 1340.0
	var pw := 630.0
	var ph := pw * 673.0 / 640.0
	var py := 268.0
	_pic(ART + "panel.png", Rect2(px, py, pw, ph), false)
	_text("WEAPON PRIZES", Vector2(px + pw * 0.5, py + ph * 0.135), 350, 32, GOLD, "head")
	var tiers: Array = st.get("tiers", [])
	var best := int(st.get("best", 0))
	var lit := -1
	for i in tiers.size():
		if lit < 0 and best > 0 and best >= int(tiers[i]["at"]):
			lit = i
	var badges := ["badge_master", "badge_sharp", "badge_marks", "badge_recruit"]
	# rows stay well inside the board (the lit row's side spikes too); in a row nothing
	# touches an edge: badge in its own column, then the name over a line of cells, each
	# cell = a tile with its count centred right under it
	var rx := px + pw * 0.125
	var rw := pw * 0.75
	var top := py + ph * 0.258
	var rh := (ph * 0.93 - ph * 0.258) / 4.0
	var cell := 68.0
	for i in tiers.size():
		var y := top + i * rh
		_nine("tier_on" if i == lit else "tier", Rect2(rx, y + 2, rw, rh - 4), 34)
		_pic(ART + "icon_%s.png" % badges[mini(i, 3)], Rect2(rx + 26, y + rh * 0.5 - 30, 60, 60))
		var cx0 := rx + 104.0
		_text(String(tiers[i]["n"]), Vector2(cx0, y + 24), 230, 24, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		_text("%s+" % ARCHERY.short(int(tiers[i]["at"])), Vector2(rx + rw - 30, y + 24), 100, 24, GOLD, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
		var items: Array = tiers[i].get("items", [])
		for k in items.size():
			var tr := Rect2(cx0 + k * cell + (cell - 42.0) * 0.5 - 8.0, y + 38, 42, 42)
			_pic(ART + "tile_%s.png" % String(TILE.get(String(items[k]["k"]), "grey")), tr, false)
			_pic(ART + "icon_%s.png" % String(items[k]["k"]), tr.grow(-4))
			_text("x" + ARCHERY.short(int(items[k]["n"])), Vector2(tr.get_center().x, tr.end.y + 11), cell - 4, 18, Color.WHITE, "bold")
	# the button, or why it is shut
	var why := String(st.get("why", ""))
	var can := why == ""
	var br := Rect2(1375, 950, 560, 115) if st.get("last") is Dictionary else Rect2(720, 950, 560, 115)
	_pic("res://assets/art/buttons/" + ("main.png" if can else "main_off.png"), br, false)
	_text("START" if can else ("CLOSED" if not open else "LOCKED"), br.get_center() + Vector2(0, -2), 300, 46, Color.WHITE if can else DIM, "head")
	if can:
		_hit("start", Rect2(br.position + Vector2(90, 0), br.size - Vector2(180, 0)), "Start")
	else:
		_text(why, Vector2(PODIUM.x, 1040), 600, 28, CREAM, "medium")

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
