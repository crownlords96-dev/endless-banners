extends Control
## The Hero page, built from Yahya's Gemini parts (Dec 26) after his approved mockup:
## wooden top bar, a thin gold frame, the civilization's banner with the portrait,
## six fact plates with icons, three medal plates, the battle numbers with an icon
## each, and the row of ten round icons along the bottom. The page behind it is the
## player's civilization scene (main puts it in `bg`). Everything sits on a
## 2000 x 1125 stage that is scaled to fit, so it is one screen with no scrolling.
## Texts are live: main gives them through `state_cb`.

signal pick(id: String)   # back, gold, gems, or one of BTNS' ids

const ART := "res://assets/art/hero/"
const OLD := "res://assets/art/profile/"
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#f3dfb4")
const VALUE := Color("#ffe7a8")
const OUT := Color("#2a1608")
const FACTS := ["name", "civ", "power", "level", "wins", "boss"]
const STATS := ["hp", "atk", "def", "crit", "cd", "gold", "xp", "leech", "skill", "guard", "start", "potions"]
const BTNS := [["stats", "STATS"], ["commander", "COMMANDER"], ["stickers", "STICKERS"], ["mail", "MAIL"], ["chat", "CHAT"],
	["edit_profile", "EDIT PROFILE"], ["wardrobe", "WARDROBE"], ["victory_poses", "VICTORY POSES"], ["settings", "SETTINGS"],
	["how_to_play", "HOW TO PLAY"]]
const COLS_X := [520.0, 996.0, 1472.0]
const COL_W := 456.0

var state_cb: Callable
var bg: Control              # the civilization scene, set before the page enters the tree
var _stage: Control
var _t := 0.0
var _gold: Label
var _gems: Label
var _name: Label
var _cloth: TextureRect
var _face: TextureRect
var _fact := []              # [label, value] Labels
var _medal := []             # [title, value, note] Labels
var _stat := []              # [label, value] Labels
var _btns := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var back := ColorRect.new()
	back.color = Color("#1a120a")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	if bg != null:
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	# top bar: back, title, gold and gems
	var bar: Texture2D = load(ART + "topbar.png")
	var bh := SIZE.x * bar.get_height() / bar.get_width()
	_stage.add_child(_pic(bar, Rect2(0, 0, SIZE.x, bh)))
	var title := _text("HERO", Vector2(230, bh * 0.47), 260, 58, Color("#f5d9a0"), HORIZONTAL_ALIGNMENT_LEFT)
	_stage.add_child(title)
	_gold = _text("", Vector2(1704, bh * 0.47), 120, 38, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
	_stage.add_child(_gold)
	_gems = _text("", Vector2(1918, bh * 0.47), 110, 38, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
	_stage.add_child(_gems)
	_stage.add_child(_hit("back", Rect2(8, 4, 92, bh - 12), 0.2, ""))
	_stage.add_child(_hit("gold", Rect2(1560, 8, 212, bh - 20), 0.3, ""))
	_stage.add_child(_hit("gems", Rect2(1788, 8, 200, bh - 20), 0.3, ""))
	# the thin gold frame round the page
	_stage.add_child(_pic(load(ART + "frame.png"), Rect2(8, bh + 6, 1984, SIZE.y - bh - 12)))
	# the hanging banner: cloth in the civilization's colour, portrait in its ring, the name
	var br := Rect2(66, 168, 430, 649)
	_cloth = _pic(load(OLD + "banner_cloth.png"), br)
	_stage.add_child(_cloth)
	var ring := 176.0
	var face_box := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("#2a1f3a")
	rs.set_corner_radius_all(int(ring * 0.5))
	face_box.add_theme_stylebox_override("panel", rs)
	face_box.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	face_box.size = Vector2(ring, ring)
	face_box.position = Vector2(br.position.x + br.size.x * 0.5 - ring * 0.5, br.position.y + br.size.y * 0.39 - ring * 0.5)
	face_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face = _pic(null, Rect2(Vector2.ZERO, Vector2(ring, ring)))
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face_box.add_child(_face)
	_stage.add_child(face_box)
	_stage.add_child(_pic(load(OLD + "banner_trim.png"), br))
	_name = _text("", Vector2(br.position.x + br.size.x * 0.5, br.position.y + br.size.y * 0.615), br.size.x * 0.62, 46, Color("#fff3d0"))
	_stage.add_child(_name)
	# six fact plates: icon, small label, big value
	var plate: Texture2D = load(ART + "plate.png")
	for i in 6:
		var r := Rect2(COLS_X[i % 3], 176.0 + 153.0 * float(i / 3), COL_W, 136)
		_stage.add_child(_nine(plate, r, 70))
		_stage.add_child(_pic(load(ART + "fact_%s.png" % FACTS[i]), Rect2(r.position + Vector2(30, 23), Vector2(90, 90))))
		var a := _text("", r.position + Vector2(134 + 150, 42), 300, 31, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		var b := _text("", r.position + Vector2(134 + 150, 88), 300, 44, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
		_stage.add_child(a)
		_stage.add_child(b)
		_fact.append([a, b])
	# three medal plates
	var medals := ["medal_boss", "medal_civ", "medal_arena"]
	for i in 3:
		var r := Rect2(COLS_X[i], 486, COL_W, 182)
		_stage.add_child(_nine(plate, r, 70))
		_stage.add_child(_pic(load(OLD + medals[i] + ".png"), Rect2(r.position + Vector2(34, 22), Vector2(116, 138))))
		var a := _text("", r.position + Vector2(168 + 135, 50), 270, 31, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		var b := _text("", r.position + Vector2(168 + 135, 94), 270, 44, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
		var c := _text("", r.position + Vector2(168 + 135, 136), 270, 24, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		for l in [a, b, c]:
			_stage.add_child(l)
		_medal.append([a, b, c])
	# the battle numbers: one panel, twelve rows with an icon each
	var pr := Rect2(520, 690, 1408, 214)
	_stage.add_child(_nine(load(ART + "stats_panel.png"), pr, 80))
	var row: Texture2D = load(ART + "stat_row.png")
	for i in 12:
		var r := Rect2(pr.position.x + 26 + 341.0 * float(i % 4), pr.position.y + 25 + 56.0 * float(i / 4), 333, 51)
		_stage.add_child(_nine(row, r, 40))
		_stage.add_child(_pic(load(ART + "stat_%s.png" % STATS[i]), Rect2(r.position + Vector2(13, 6), Vector2(39, 39))))
		var a := _text("", r.position + Vector2(60 + 95, 25), 190, 28, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		var b := _text("", r.position + Vector2(r.size.x - 16 - 60, 25), 120, 29, VALUE, HORIZONTAL_ALIGNMENT_RIGHT)
		_stage.add_child(a)
		_stage.add_child(b)
		_stat.append([a, b])
	# the ten round icons along the bottom, each with its name under it
	for i in BTNS.size():
		var id := String(BTNS[i][0])
		var cx := 155.0 + 187.7 * float(i)
		var b := _hit(id, Rect2(cx - 90, 926, 180, 168), 0.25, String(BTNS[i][1]))
		var ic := _pic(load(OLD + "btn_%s.png" % id), Rect2(90 - 62, 2, 124, 124))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b.add_child(ic)
		b.add_child(_text(String(BTNS[i][1]), Vector2(90, 146), 200, 24, Color("#fbe9c4")))
		b.pivot_offset = Vector2(90, 84)
		b.button_down.connect(func(): b.scale = Vector2(0.94, 0.94))
		b.button_up.connect(func(): b.scale = Vector2.ONE)
		_stage.add_child(b)
	resized.connect(_fit)
	_fit()
	refresh()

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

## A plate stretched only in its middle: drawn at the picture's own height and scaled
## down, so the corners keep their shape at any width.
func _nine(tex: Texture2D, r: Rect2, side: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var k := r.size.y / float(tex.get_height())
	n.patch_margin_left = side
	n.patch_margin_right = side
	n.scale = Vector2(k, k)
	n.size = Vector2(r.size.x / k, tex.get_height())
	n.position = r.position
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n

## A line of text; `at` is its middle.
func _text(s: String, at: Vector2, w: float, px: int, col: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_bold.ttf"))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(5, px / 5))
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.4)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A see-through button; it lights up while held. `word` is carried as the button's
## text (not drawn) so the lessons can find it by name.
func _hit(id: String, r: Rect2, round_k: float, word: String) -> Button:
	var b := Button.new()
	b.name = "Hero_" + id
	b.text = word
	b.position = r.position
	b.size = r.size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.16)
	lit.set_corner_radius_all(int(minf(r.size.x, r.size.y) * round_k))
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func(): pick.emit(id))
	_btns[id] = b
	return b

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = ((size - SIZE * k) * 0.5).round()

func _process(dt: float) -> void:
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		refresh()

func refresh() -> void:
	if not state_cb.is_valid():
		return
	var d: Dictionary = state_cb.call()
	CountUp.put(_gold, String(d.get("gold", "")), "gold")
	CountUp.put(_gems, String(d.get("gems", "")), "gems")
	_name.text = String(d.get("name", ""))
	_cloth.modulate = d.get("cloth", Color.WHITE)
	var face := String(d.get("face", ""))
	if face != "" and (_face.texture == null or _face.texture.resource_path != face) and ResourceLoader.exists(face):
		_face.texture = load(face)
	var rows: Array = d.get("facts", [])
	for i in mini(rows.size(), _fact.size()):
		_fact[i][0].text = String(rows[i][0])
		CountUp.put(_fact[i][1], String(rows[i][1]), "hero_fact:" + String(rows[i][0]))
	rows = d.get("medals", [])
	for i in mini(rows.size(), _medal.size()):
		for j in 3:
			CountUp.put(_medal[i][j], String(rows[i][j]), "hero_medal:%d:%d" % [i, j])
	rows = d.get("stats", [])
	for i in mini(rows.size(), _stat.size()):
		_stat[i][0].text = String(rows[i][0])
		CountUp.put(_stat[i][1], str(rows[i][1]), "hero_stat:" + String(rows[i][0]))

## The button a lesson points at.
func spot(id: String) -> Control:
	return _btns.get(id)
