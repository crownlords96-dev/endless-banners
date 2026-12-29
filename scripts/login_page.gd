extends Control
## The sign-in screen, built from Yahya's Gemini parts (Dec 26) after his approved
## mockup: the moving desert city behind, the wooden CROWN 96 panel in the middle
## with three ways in (Google, Apple, a Crown 96 account), the terms line and the
## version. The Crown 96 account way turns the parchment into a small form (email,
## password, SIGN IN / CREATE ACCOUNT). Everything sits on a 2000 x 1125 stage that
## is scaled to fit. The page only asks: main does the signing in and answers with
## note().

signal pick(id: String)                              # google, apple, terms, privacy
signal account(mode: String, email: String, pw: String)   # login, register, reset

const ART := "res://assets/art/login/"
const SIZE := Vector2(2000, 1125)
const PANEL := Vector2(888, 1100)
const PANEL_K := 0.9
const COLS := 6
const ROWS := 5
const FPS := 10.0
const INK := Color("#4a2c12")
const CREAM := Color("#f3dfb4")
const OUT := Color("#2a1608")

## The moving picture: a sheet of frames played there and back.
class _Film extends Control:
	var tex: Texture2D
	var t := 0.0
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
		var k := maxf(size.x / fs.x, size.y / fs.y)
		var vis := size / k
		src = Rect2(src.position + (fs - vis) * 0.5, vis).grow(-0.5)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), src)

var version := ""
var apple_first := false     # iPhone and iPad show Apple on top
var mode := "pick"           # pick | email
var busy := false
var _stage: Control
var _panel: Control
var _body: Control           # what sits on the parchment; rebuilt when the mode changes
var _note: Label
var _email: LineEdit
var _pw: LineEdit
var _btns := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var film := _Film.new()
	film.tex = load(ART + "bg.jpg")
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(film)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_panel = Control.new()
	_panel.size = PANEL
	_panel.scale = Vector2(PANEL_K, PANEL_K)
	_panel.position = Vector2((SIZE.x - PANEL.x * PANEL_K) * 0.5, (SIZE.y - PANEL.y * PANEL_K) * 0.5 + 6)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_panel)
	var wood := TextureRect.new()
	wood.texture = load(ART + "panel.png")
	wood.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wood.size = PANEL
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(wood)
	_terms()
	var v := _text(version, Vector2(SIZE.x - 110, SIZE.y - 50), 180, 30, CREAM, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stage.add_child(v)
	_build()
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

# ---------------------------------------------------------------- parts
func _text(s: String, at: Vector2, w: float, px: int, col: Color, outline := false, bold := true) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_%s.ttf" % ("bold" if bold else "medium")))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", maxi(5, px / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.4)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A see-through button over a drawn one; it lights up while held. `word` is carried
## as the button's text (not drawn) so tests can find it by name.
func _hit(id: String, r: Rect2, word: String, cb: Callable, radius := 22) -> Button:
	var b := Button.new()
	b.name = "Login_" + id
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
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.22)
	lit.set_corner_radius_all(radius)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func():
		if not busy:
			cb.call())
	_btns[id] = b
	return b

## A plain rounded plate: the Google (white) and Apple (black) buttons follow the
## two companies' button rules, so they are not painted in the game's style.
func _plate(r: Rect2, fill: Color, edge: Color) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _brand(id: String, r: Rect2, word: String, fill: Color, edge: Color, ink: Color) -> void:
	_body.add_child(_plate(r, fill, edge))
	var m := TextureRect.new()
	m.texture = load(ART + "mark_%s.png" % id)
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	m.size = Vector2(60, 60)
	m.position = r.position + Vector2(36, (r.size.y - 60) * 0.5)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(m)
	_body.add_child(_text(word, r.get_center() + Vector2(24, -2), r.size.x - 150, 44, ink, false, false))
	_body.add_child(_hit(id, r, word, func(): pick.emit(id)))

## The wooden plate with the crown badge, stretched in the middle only.
func _wood(r: Rect2, word: String, id: String, cb: Callable, px := 42, art := "crown", left := 230, right := 110, badge_w := 190.0) -> void:
	var tex: Texture2D = load(ART + "btn_%s.png" % art)
	var n := NinePatchRect.new()
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var k := r.size.y / float(tex.get_height())
	n.patch_margin_left = left
	n.patch_margin_right = right
	n.scale = Vector2(k, k)
	n.size = Vector2(r.size.x / k, tex.get_height())
	n.position = r.position
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(n)
	var badge := badge_w * k
	_body.add_child(_text(word, Vector2(r.position.x + badge + (r.size.x - badge - 40 * k) * 0.5, r.get_center().y - 2), r.size.x - badge - 50 * k, px, CREAM, true))
	_body.add_child(_hit(id, r, word, cb))

func _terms() -> void:
	var y := 1012.0
	var px := 27
	var f: Font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	var parts := [["By continuing you agree to the ", ""], ["Terms", "terms"], [" and ", ""], ["Privacy Policy", "privacy"]]
	var total := 0.0
	for p in parts:
		total += f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := (PANEL.x - total) * 0.5
	for p in parts:
		var w := f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var link: bool = p[1] != ""
		var l := _text(p[0], Vector2(x + w * 0.5, y), w + 8, px, Color("#ffe7a8") if link else CREAM, false, false)
		l.clip_text = false
		_panel.add_child(l)
		if link:
			var line := ColorRect.new()
			line.color = Color("#ffe7a8")
			line.position = Vector2(x, y + px * 0.55)
			line.size = Vector2(w, 2)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_panel.add_child(line)
			var id: String = p[1]
			_body_free_hit(id, Rect2(x - 10, y - 34, w + 20, 68), p[0])
		x += w

func _body_free_hit(id: String, r: Rect2, word: String) -> void:
	_panel.add_child(_hit(id, r, word, func(): pick.emit(id), 8))

# ---------------------------------------------------------------- the parchment
func _build() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_body = Control.new()
	_body.size = PANEL
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_body)
	_note = null
	_email = null
	_pw = null
	if mode == "email":
		_build_email()
	else:
		_build_pick()

func _build_pick() -> void:
	var x := 99.0
	var w := 690.0
	var ys := [526.0, 660.0]
	var g := Rect2(x, ys[1 if apple_first else 0], w, 104)
	var a := Rect2(x, ys[0 if apple_first else 1], w, 104)
	_brand("google", g, "Continue with Google", Color.WHITE, Color("#747775"), Color("#1f1f1f"))
	_brand("apple", a, "Continue with Apple", Color.BLACK, Color.BLACK, Color.WHITE)
	_wood(Rect2(x - 10, 790, w + 20, 122), "Continue with Crown 96 account", "crown", func(): show_mode("email"), 38)
	_note = _text("", Vector2(PANEL.x * 0.5, 936), 740, 28, Color("#8a2a1a"), false, true)
	_body.add_child(_note)

func _field(hint: String, y: float, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.secret = secret
	e.max_length = 80
	e.position = Vector2(109, y)
	e.size = Vector2(670, 86)
	e.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
	e.add_theme_font_size_override("font_size", 38)
	e.add_theme_color_override("font_color", Color("#2a1608"))
	e.add_theme_color_override("font_placeholder_color", Color(0.29, 0.17, 0.07, 0.5))
	e.add_theme_color_override("caret_color", Color("#2a1608"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fff6de")
	sb.border_color = Color("#8a5a2b")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	e.add_theme_stylebox_override("normal", sb)
	var on: StyleBoxFlat = sb.duplicate()
	on.border_color = Color("#c98a1e")
	e.add_theme_stylebox_override("focus", on)
	_body.add_child(e)
	return e

func _build_email() -> void:
	_body.add_child(_text("CROWN 96 ACCOUNT", Vector2(PANEL.x * 0.5, 532), 700, 34, INK))
	_email = _field("Email", 566, false)
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_pw = _field("Password (6 or more)", 664, true)
	_pw.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	_pw.text_submitted.connect(func(_s): _send("login"))
	# his own two plates: a key for SIGN IN, a green one with a quill for CREATE
	_wood(Rect2(95, 760, 344, 100), "SIGN IN", "login", func(): _send("login"), 34, "signin", 265, 90, 250.0)
	_wood(Rect2(449, 760, 344, 100), "CREATE", "register", func(): _send("register"), 34, "create", 265, 90, 250.0)
	var back := _text("< Back", Vector2(190, 896), 180, 32, INK)
	_body.add_child(back)
	_body.add_child(_hit("back", Rect2(100, 866, 180, 60), "Back", func(): show_mode("pick"), 8))
	var fg := _text("Forgot password?", Vector2(650, 896), 280, 32, INK)
	_body.add_child(fg)
	_body.add_child(_hit("forgot", Rect2(510, 866, 280, 60), "Forgot password?", func(): _send("reset"), 8))
	_note = _text("", Vector2(PANEL.x * 0.5, 942), 740, 28, Color("#8a2a1a"))
	_body.add_child(_note)

func _send(what: String) -> void:
	if busy or _email == null:
		return
	var em := _email.text.strip_edges()
	var pw := _pw.text
	if not ("@" in em) or not ("." in em.get_slice("@", 1)) or " " in em:
		note("Type your email address.", false)
		return
	if what != "reset" and pw.length() < 6:
		note("The password needs 6 letters or more.", false)
		return
	busy = true
	note("One moment...", true)
	account.emit(what, em, pw)

# ---------------------------------------------------------------- for main
func show_mode(m: String) -> void:
	mode = m
	busy = false
	_build()

## A line under the buttons; also frees the buttons again.
func note(s: String, good := false) -> void:
	if s != "One moment...":
		busy = false
	if is_instance_valid(_note):
		_note.text = s
		_note.add_theme_color_override("font_color", Color("#2f6b1f") if good else Color("#8a2a1a"))

func fill(email: String, pw: String) -> void:
	if _email != null:
		_email.text = email
		_pw.text = pw

func press(id: String) -> void:
	if _btns.has(id) and is_instance_valid(_btns[id]):
		_btns[id].pressed.emit()
