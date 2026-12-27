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

func _ready() -> void:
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

# ---------------------------------------------------------------- the page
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
	_flat(Rect2(600, 14, 800, 164), Color(0.1, 0.06, 0.03, 0.88), Color("#d9a441"), 22)
	_text("ARCHERY RANGE", Vector2(1000, 72), 740, 70, GOLD, "head")
	var days := int(st.get("days", 0))
	_text("Open today: Tuesday and Wednesday" if open else "Opens on Tuesday (in %d day%s)" % [days, "" if days == 1 else "s"], Vector2(1000, 142), 900, 34, CREAM, "medium")
	if String(st.get("shooter", "")) != "":
		_flat(Rect2(70, 214, 500, 108), Color(0.1, 0.06, 0.03, 0.82), Color("#d9a441"))
		_text("YOUR SHOOTER", Vector2(320, 244), 440, 28, DIM)
		_text(String(st.get("shooter_name", "")).to_upper(), Vector2(320, 288), 440, 46, GOLD, "head")
	# the middle: how it goes
	var mx := 640.0
	_flat(Rect2(mx, 214, 720, 560), Color(0.1, 0.06, 0.03, 0.82), Color("#8a6534"))
	_text("HOW IT GOES", Vector2(mx + 360, 256), 640, 34, GOLD, "head")
	var lines := ["60 seconds. Hit the moving targets.", "Near targets 10, far targets 20, the gold one 50.", "The centre of a target counts double.", "Only owners of a shooter commander may enter."]
	for i in lines.size():
		_text(lines[i], Vector2(mx + 360, 330 + i * 56), 660, 32, CREAM, "medium")
	_text("TRIES TODAY", Vector2(mx + 190, 590), 300, 28, DIM)
	_text("%d / %d" % [int(st.get("tries", 0)), int(st.get("of", 3))], Vector2(mx + 190, 660), 300, 76, GOLD, "head")
	_text("BEST SCORE", Vector2(mx + 530, 590), 300, 28, DIM)
	_text(str(int(st.get("best", 0))), Vector2(mx + 530, 660), 300, 76, GOLD, "head")
	if st.get("last") is Dictionary:
		var l: Dictionary = st["last"]
		_flat(Rect2(mx, 794, 720, 150), Color(0.08, 0.05, 0.02, 0.92), Color("#f2cf7a"), 24)
		_text("%s: %d points" % [String(l.get("n", "")), int(l.get("score", 0))], Vector2(mx + 360, 836), 660, 36, GOLD, "head")
		_text("Prize: " + String(l.get("text", "")), Vector2(mx + 360, 900), 680, 30, CREAM, "medium")
	# the right: prizes by score
	var px := 1420.0
	var tiers: Array = st.get("tiers", [])
	_flat(Rect2(px, 214, 520, 100.0 + 164.0 * tiers.size()), Color(0.1, 0.06, 0.03, 0.82), Color("#8a6534"))
	_text("WEAPON PRIZES", Vector2(px + 260, 256), 470, 32, GOLD, "head")
	for i in tiers.size():
		var y := 330.0 + i * 164.0
		_text("%s  (%d+)" % [String(tiers[i]["n"]), int(tiers[i]["at"])], Vector2(px + 28, y), 470, 32, GOLD, "bold", HORIZONTAL_ALIGNMENT_LEFT)
		var p := Label.new()
		p.text = String(tiers[i]["text"])
		p.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
		p.add_theme_font_size_override("font_size", 26)
		p.add_theme_color_override("font_color", CREAM)
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.position = Vector2(px + 28, y + 24)
		p.size = Vector2(470, 100)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(p)
	# the button, or why it is shut
	var br := Rect2(750, 986, 500, 100)
	var why := String(st.get("why", ""))
	var can := why == ""
	_pic(EV + ("tab_on.png" if can else "tab_off.png"), br, false)
	_text("START" if can else ("CLOSED" if not open else "LOCKED"), br.get_center() + Vector2(0, -2), 420, 44, Color.WHITE if can else DIM, "head")
	if can:
		_hit("start", br, "Start")
	else:
		_text(why, Vector2(320, 1036), 540, 28, CREAM, "medium")

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
