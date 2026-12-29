extends Control
## The Settings page from Yahya's Gemini mockup (Dec 27): a wooden top bar and four
## parchment panels (Sound and feel, Account, Battle controls, Game) on one screen,
## no scrolling. Art: assets/art/settings (tools/settings_art.py). The page only
## draws and reports taps through `pick`; main.gd owns what each tap does and
## hands the current state back with refresh().

signal pick(id: String)

const ART := "res://assets/art/settings/"
const SIZE := Vector2(2000, 1125)
const INK := Color("#3f2a17")
const SOFT := Color("#6b4a2a")
const CREAM := Color("#f6e3b4")
const OUT := Color("#2a1608")
const GOLD := Color("#f2cf7a")
const GREEN := Color("#2e9a46")
# the four panels on the 2000 x 1125 stage
const P_SOUND := Rect2(258, 232, 720, 336)
const P_CTRL := Rect2(258, 612, 720, 452)
const P_ACCT := Rect2(1022, 232, 722, 482)
const P_GAME := Rect2(1022, 758, 722, 306)

## What the page shows: sound, vib, stats, swap (bool), email (String, "" = signed
## out), hero (bool: a hero exists), paused (bool: opened from a paused battle),
## version, credit.
var st := {}
## civilization whose lobby scene stands behind the page ("" = the plain picture)
var civ := ""
var _stage: Control
var _body: Control
var _btns := {}

class _Film extends Control:
	## The background: one picture, or a 6 x 5 sheet of frames played there and back.
	var tex: Texture2D
	var t := 0.0
	func _process(dt: float) -> void:
		if tex != null and tex.get_width() > 3000:
			t += dt
			queue_redraw()
	func _draw() -> void:
		if tex == null:
			return
		var src := Rect2(Vector2.ZERO, tex.get_size())
		if tex.get_width() > 3000:
			var cell := tex.get_size() / Vector2(6, 5)
			var i := int(t * 10.0) % 58
			if i > 29:
				i = 58 - i
			src = Rect2(Vector2(i % 6, i / 6) * cell, cell)
		var k := maxf(size.x / src.size.x, size.y / src.size.y)
		var sz := src.size * k
		draw_texture_rect_region(tex, Rect2((size - sz) * 0.5, sz), src)

class _Pad extends Control:
	## The little joystick and attack buttons on the phone picture.
	var swap := false
	func _draw() -> void:
		var stick := Vector2(size.x * (0.74 if swap else 0.27), size.y * 0.56)
		var btn := Vector2(size.x * (0.27 if swap else 0.74), size.y * 0.56)
		var ink := Color("#8a6a48")
		var u := size.y / 106.0
		draw_arc(stick, 22 * u, 0, TAU, 40, ink, 3.0 * u, true)
		draw_circle(stick, 10 * u, ink)
		draw_circle(btn + Vector2(7, 8) * u, 15 * u, ink)
		for d in [Vector2(-22, 12), Vector2(-13, -15), Vector2(15, -20)]:
			draw_circle(btn + d * u, 8.5 * u, ink)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	# Yahya, Dec 27: the background is the lobby scene of the player's civilization
	if civ != "":
		var bg := LobbyBg.new()
		bg.civ = civ
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
		var shade := ColorRect.new()
		shade.color = Color(0.09, 0.05, 0.02, 0.28)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
	else:
		var film := _Film.new()
		film.tex = load(ART + "bg.jpg")
		film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(film)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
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
func _text(s: String, at: Vector2, w: float, px: int, col: Color, outline := false, font := "bold", align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	if font == "head":
		l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres"))
	else:
		l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_%s.ttf" % font))
	# long words shrink to stay inside their plate
	var f: Font = l.get_theme_font("font")
	var size_px := px
	while size_px > 16 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > w:
		size_px -= 2
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", maxi(5, size_px / 5))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.5)
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		l.position = at - Vector2(0, l.size.y * 0.5)
	else:
		l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _pic(nm: String, r: Rect2, into: Control = null) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + nm + ".png")
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(into if into != null else _body).add_child(t)
	return t

## A picture stretched in its middle only (its ends keep their shape).
func _nine(nm: String, r: Rect2, left: int, right: int, top := 0, bottom := 0) -> NinePatchRect:
	var tex: Texture2D = load(ART + nm + ".png")
	var n := NinePatchRect.new()
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.patch_margin_left = left
	n.patch_margin_right = right
	n.patch_margin_top = top
	n.patch_margin_bottom = bottom
	if top == 0 and bottom == 0:
		var k := r.size.y / float(tex.get_height())
		n.scale = Vector2(k, k)
		n.size = Vector2(r.size.x / k, tex.get_height())
	else:
		n.size = r.size
	n.position = r.position
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(n)
	return n

## A see-through button over a drawn one; it lights up while held. `word` is the
## button's (undrawn) text so tests can find it by name.
func _hit(id: String, r: Rect2, word: String, radius := 20) -> Button:
	var b := Button.new()
	b.name = "Set_" + id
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
	lit.set_corner_radius_all(radius)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func(): pick.emit(id))
	_btns[id] = b
	_body.add_child(b)
	return b

func _flat(r: Rect2, fill: Color, edge: Color, radius := 18, border := 2) -> Panel:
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

## A framed parchment panel with its header plate, icon and title.
func _panel(r: Rect2, title: String, icon: String) -> void:
	if ResourceLoader.exists(ART + "panel.png"):
		_nine("panel", r, 136, 136, 128, 128)
	else:
		# until his own empty panel arrives: wood frame, gold line, parchment
		var wood := _flat(r, Color("#7b4b24"), Color("#4a2a12"), 16, 4)
		(wood.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.35)
		(wood.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
		_flat(r.grow(-13), Color("#f1dfbd"), Color("#c9a35c"), 10, 4)
	var f: Font = load("res://assets/fonts/cinzel_bold.tres")
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var w := tw * 1.12 + 270.0
	var hr := Rect2(r.position.x + (r.size.x - w) * 0.5, r.position.y - 38, w, 76)
	_nine("header", hr, 120, 120)
	_pic("icon_" + icon, Rect2(hr.position.x + 62, hr.position.y + 16, 44, 44))
	_body.add_child(_text(title, hr.get_center() + Vector2(24, -2), w - 190.0, 36, GOLD, true, "head"))

func _wood(id: String, r: Rect2, word: String, art := "btn_wood", dim := false) -> void:
	var n := _nine(art, r, 80, 80)
	_body.add_child(_text(word, r.get_center() + Vector2(0, -2), r.size.x - 120, 34, CREAM, true))
	if dim:
		n.modulate = Color(1, 1, 1, 0.45)
	else:
		_hit(id, r, word)

const TOGGLE_GAP := 62.0   # four switches share the panel

func _toggle(id: String, y: float, word: String, icon: String, on: bool) -> void:
	var x := P_SOUND.position.x
	_pic("icon_" + icon, Rect2(x + 118, y - 26, 52, 52))
	_body.add_child(_text(word, Vector2(x + 194, y), 250, 36, CREAM, true, "medium", HORIZONTAL_ALIGNMENT_LEFT))
	var tr := Rect2(x + P_SOUND.size.x - 112 - 120, y - 28, 120, 56)
	_pic("toggle_on" if on else "toggle_off", tr)
	var wc := tr.get_center() + Vector2(-22 if on else 22, -2)
	_body.add_child(_text("ON" if on else "OFF", wc, 66, 23, Color.WHITE if on else Color("#efe6d6"), true))
	# the whole row answers a tap
	_hit(id, Rect2(x + 100, y - TOGGLE_GAP * 0.5, P_SOUND.size.x - 200, TOGGLE_GAP), "%s: %s" % [word, "On" if on else "Off"], 14)

## One sign-in row: a plain plate (Google white, Apple black, as the two companies'
## button rules ask), its mark and word, and "Linked" or a Link button.
func _link(id: String, r: Rect2, word: String, fill: Color, edge: Color, ink: Color, linked: bool) -> void:
	_flat(r, fill, edge, 12, 2)
	var mark := "res://assets/art/login/mark_%s.png" % id
	if id == "crown":
		_pic("icon_crown", Rect2(r.position.x + 16, r.position.y + 10, 44, r.size.y - 20))
	elif ResourceLoader.exists(mark):
		var m := TextureRect.new()
		m.texture = load(mark)
		m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m.position = r.position + Vector2(18, 9)
		m.size = Vector2(40, r.size.y - 18)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(m)
	_body.add_child(_text(word, Vector2(r.position.x + 76, r.get_center().y - 1), 330, 34, ink, false, "medium", HORIZONTAL_ALIGNMENT_LEFT))
	if linked:
		var cx := r.end.x - 150.0
		_body.add_child(_text("✓ Linked", Vector2(cx + 62, r.get_center().y - 1), 150, 30, GREEN if id != "apple" else Color("#6fe08a"), false, "bold"))
		return
	var br := Rect2(r.end.x - 134, r.position.y + 6, 124, r.size.y - 12)
	_nine("btn_link" if ResourceLoader.exists(ART + "btn_link.png") else "btn_small", br, 70, 70)
	_body.add_child(_text("Link", br.get_center() + Vector2(0, -2), 90, 28, CREAM, true))
	_hit(id, r, "Link " + word, 12)

func _footer() -> void:
	var y := 1096.0
	var f: Font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	var px := 24
	var parts := [["Terms of Service", "terms"], ["  •  ", ""], ["Privacy Policy", "privacy"], ["  •  ", ""],
		[String(st.get("credit", "")), ""], ["  •  ", ""], [String(st.get("version", "")), ""]]
	var total := 0.0
	for p in parts:
		total += f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := (SIZE.x - total) * 0.5
	for p in parts:
		var w := f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var l := _text(p[0], Vector2(x, y), w + 4, px, CREAM, true, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		_body.add_child(l)
		if p[1] != "":
			var line := ColorRect.new()
			line.color = CREAM
			line.position = Vector2(x, y + 15)
			line.size = Vector2(w, 2)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_body.add_child(line)
			_hit(p[1], Rect2(x - 10, y - 26, w + 20, 52), p[0], 8)
		x += w

func _build() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	# top bar: back button, title
	var bar: Texture2D = load(ART + "topbar.png")
	var bh := 150.0
	var bw := bar.get_width() * bh / bar.get_height()
	_pic("topbar", Rect2((SIZE.x - bw) * 0.5, 22, bw, bh))
	_pic("back", Rect2(28, 12, 170, 170))
	_hit("back", Rect2(28, 12, 170, 170), "Back", 85)
	_body.add_child(_text("SETTINGS", Vector2(1000, 84), 300, 52, GOLD, true, "head"))
	_body.add_child(_text("CROWN 96", Vector2(1000, 128), 220, 24, CREAM, true, "head"))

	# sound and feel
	_panel(P_SOUND, "SOUND AND FEEL", "horn")
	var y0 := P_SOUND.position.y + 82
	_toggle("sound", y0, "Sound", "horn", bool(st.get("sound", true)))
	_toggle("vib", y0 + TOGGLE_GAP, "Vibration", "drum", bool(st.get("vib", true)))
	_toggle("stats", y0 + TOGGLE_GAP * 2, "Usage stats", "scroll", bool(st.get("stats", true)))
	_toggle("lite", y0 + TOGGLE_GAP * 3, "Light effects", "shield", bool(st.get("lite", false)))
	for i in 3:
		var ln := ColorRect.new()
		ln.color = Color(0.45, 0.3, 0.15, 0.28)
		ln.position = Vector2(P_SOUND.position.x + 130, y0 + TOGGLE_GAP * 0.5 + i * TOGGLE_GAP)
		ln.size = Vector2(P_SOUND.size.x - 260, 2)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(ln)

	# account
	_panel(P_ACCT, "ACCOUNT", "key")
	var email := String(st.get("email", ""))
	var ax := P_ACCT.position.x + 118
	var aw := P_ACCT.size.x - 236
	var ay := P_ACCT.position.y + 72
	var who := "Signed in as " + email if email != "" else "Not signed in. Link an account to save your kingdom."
	_body.add_child(_text(who, Vector2(P_ACCT.get_center().x, ay), aw, 30, CREAM, true, "medium"))
	_link("google", Rect2(ax, ay + 26, aw, 54), "Google", Color.WHITE, Color("#c9c9c9"), Color("#1f1f1f"), false)
	_link("apple", Rect2(ax, ay + 88, aw, 54), "Apple", Color.BLACK, Color("#2a2a2a"), Color.WHITE, false)
	_link("crown", Rect2(ax, ay + 150, aw, 54), "Crown 96 account", Color("#e6d2a8"), Color("#b08a52"), INK, email != "")
	_wood("signout", Rect2(ax, ay + 216, aw, 58), "SIGN OUT", "btn_wood", email == "")
	_wood("delete", Rect2(ax, ay + 284, aw, 58), "DELETE ACCOUNT", "btn_red", email == "")

	# battle controls
	_panel(P_CTRL, "BATTLE CONTROLS", "shield")
	var cx := P_CTRL.get_center().x
	var ph := Rect2(cx - 113, P_CTRL.position.y + 54, 226, 118)
	_pic("phone", ph)
	var pad := _Pad.new()
	pad.swap = bool(st.get("swap", false))
	pad.position = ph.position + Vector2(22, 11)
	pad.size = ph.size - Vector2(36, 22)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(pad)
	var bx := P_CTRL.position.x + 118
	var bwid := P_CTRL.size.x - 236
	var by := P_CTRL.position.y + 186
	_wood("swap", Rect2(bx, by, bwid, 58), "SWAP LEFT AND RIGHT")
	_wood("move", Rect2(bx, by + 68, bwid, 58), "MOVE BUTTONS")
	_wood("reset", Rect2(bx, by + 136, bwid, 58), "RESET LAYOUT")

	# game
	_panel(P_GAME, "GAME", "book")
	var gy := P_GAME.position.y + 60
	var hero := bool(st.get("hero", true))
	var paused := bool(st.get("paused", false))
	_wood("stickers", Rect2(ax, gy, aw, 56), "EDIT STICKERS", "btn_wood", not hero)
	_wood("help", Rect2(ax, gy + 64, aw, 56), "HOW TO PLAY", "btn_wood", paused)
	_wood("newhero", Rect2(ax, gy + 128, aw, 56), "NEW HERO", "btn_wood", paused or not hero)
	_footer()

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
