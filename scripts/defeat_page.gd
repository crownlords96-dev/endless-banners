extends Control
## The DEFEATED page after a lost road/map duel (Yahya, Dec 16): a full screen of
## its own, one family with the Arena result page (scripts/arena_win_page.gd).
## A lost battlefield at dusk with ash and embers falling, the torn crimson ribbon
## with DEFEATED, a cracked helmet, who holds the road, a tip, and the buttons
## (Watch an ad to revive / Try again / Return to lobby).
## Pictures: Yahya's Gemini art in assets/art/defeat/ (prompts:
## /mnt/project-files/crown96-lobby-pages/DEFEAT_PAGE_PROMPTS.md). Arena losses use
## the Arena result page instead.

signal revive
signal retry
signal to_lobby

const ART := "res://assets/art/defeat/"
const PLATES := "res://assets/art/arena_win/"
const CREAM := Color("#f3e3c0")
const DIMC := Color("#d6c29a")
const OUT := Color("#2a1208")
const RED := Color("#ff8a72")

var foe_name := "The foe"
var tip := ""
var note := ""          # BBCode line about the weapon's health ("" = none)
var can_revive := false
var make_btn: Callable  # (text, cb, kind) -> Button: the game's own buttons, if a plate is missing
var font: Font
var font_b: Font
var k := 1.0
var _t := 0.0
var _helm: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	font_b = load("res://assets/fonts/cinzel_bold.tres")
	resized.connect(_build)
	_build.call_deferred()

func _process(d: float) -> void:
	_t += d
	if is_instance_valid(_helm):
		_helm.position.y = _helm.get_meta("y0", 0.0) + sin(_t * 1.6) * 2.0 * k

func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null

func _lbl(text: String, size: float, col: Color, bold := false, outline := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_b if bold else font)
	l.add_theme_font_size_override("font_size", int(round(size * k)))
	l.add_theme_color_override("font_color", col)
	if outline > 0.0:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", int(round(outline * k)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build() -> void:
	for c in get_children():
		c.queue_free()
	if size.x < 2.0:
		return
	k = minf(size.x / 720.0, size.y / 405.0)
	# backdrop, darkened a little so the words read
	var bg := TextureRect.new()
	bg.texture = _tex(ART + "bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := _Shade.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	# falling ash and embers over everything
	var fx := _Ash.new()
	fx.bits = _tex(ART + "ash_bits.png")
	fx.k = k
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fx)
	# the centre column
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 10.0 * k
	col.offset_bottom = -12.0 * k
	col.offset_left = 70.0 * k
	col.offset_right = -70.0 * k
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", int(round(6.0 * k)))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	# ribbon with the word written by the game (the picture is empty)
	var rt := _tex(ART + "ribbon.png")
	var rw := 440.0 * k
	var rh := rw * (float(rt.get_height()) / rt.get_width() if rt != null else 0.17)
	var rib := Control.new()
	rib.custom_minimum_size = Vector2(rw, rh)
	rib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rt != null:
		var ri := TextureRect.new()
		ri.texture = rt
		ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ri.stretch_mode = TextureRect.STRETCH_SCALE
		ri.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ri.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rib.add_child(ri)
	var word := _lbl("DEFEATED", 40, Color("#ffe1c8"), true, 7)
	word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	word.offset_top = rh * 0.16  # the crown sits on the top edge
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rib.add_child(word)
	col.add_child(rib)
	# the cracked helmet, bobbing slowly
	var hb := Control.new()
	hb.custom_minimum_size = Vector2(0, 54.0 * k)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hi := TextureRect.new()
	hi.texture = _tex(ART + "icon_helmet.png")
	hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hi.size = Vector2(54.0 * k, 54.0 * k)
	hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(hi)
	hb.resized.connect(func():
		hi.position.x = (hb.size.x - hi.size.x) * 0.5)
	hi.set_meta("y0", 0.0)
	_helm = hi
	col.add_child(hb)
	var who := _lbl("%s holds the road." % foe_name, 20, RED, true, 5)
	col.add_child(who)
	var keep := _lbl("You keep all your gear and experience.", 13, CREAM, false, 4)
	col.add_child(keep)
	if note != "":
		var nl := RichTextLabel.new()
		nl.bbcode_enabled = true
		nl.fit_content = true
		nl.scroll_active = false
		nl.text = "[center]" + note + "[/center]"
		nl.add_theme_font_override("normal_font", font)
		nl.add_theme_font_size_override("normal_font_size", int(round(12.0 * k)))
		nl.add_theme_color_override("default_color", CREAM)
		nl.add_theme_color_override("font_outline_color", OUT)
		nl.add_theme_constant_override("outline_size", int(round(4.0 * k)))
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(nl)
	# the tip card
	if tip != "":
		var card := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color("#1c0f08d8")
		cs.border_color = Color("#c9973c")
		cs.set_border_width_all(maxi(1, int(round(2.0 * k))))
		cs.set_corner_radius_all(int(round(6.0 * k)))
		cs.content_margin_left = 12.0 * k
		cs.content_margin_right = 12.0 * k
		cs.content_margin_top = 5.0 * k
		cs.content_margin_bottom = 5.0 * k
		card.add_theme_stylebox_override("panel", cs)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tl := _lbl("Tip.  " + tip, 13, DIMC)
		card.add_child(tl)
		col.add_child(card)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4.0 * k)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	# the buttons
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(10.0 * k)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if can_revive:
		row.add_child(_button("Revive (ad)", func(): revive.emit(), "grn", "red", "revive"))
	row.add_child(_button("Try again", func(): retry.emit(), "main", "gold", "retry"))
	row.add_child(_button("Lobby", func(): to_lobby.emit(), "alt", "bronze", "lobby"))
	col.add_child(row)

## The Arena page's Gemini plates (btn_<plate>.png, pressed btn_<plate>_p.png) as
## 9-slices with this page's icon on the left; the word is the game's.
const PLATE_INK := {"red": Color("#fff1cf"), "gold": Color("#3a1d10"), "bronze": Color("#f3e3c0")}
func _plate_sb(tx: Texture2D) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tx
	sb.texture_margin_left = 26
	sb.texture_margin_right = 26
	sb.texture_margin_top = 24
	sb.texture_margin_bottom = 24
	# keep the word inside the plate's inner panel, clear of the corner rivets
	sb.content_margin_left = maxf(BTN_PAD, BTN_PAD * k)
	sb.content_margin_right = maxf(BTN_PAD, BTN_PAD * k)
	return sb

## Yahya (Dec 19): the three plates are one size and every word sits inside its
## plate with room to spare; a long word gets a smaller font, never a bigger plate.
const BTN_W := 150.0
const BTN_H := 44.0
const BTN_PAD := 20.0
const BTN_FS := 17.0
func _fit_button(b: Button) -> void:
	var f: Font = b.get_theme_font("font")
	if f == null:
		return
	var inner := BTN_W * k - 2.0 * maxf(BTN_PAD, BTN_PAD * k)
	if b.icon != null:
		inner -= float(b.get_theme_constant("icon_max_width") + b.get_theme_constant("h_separation"))
	var fs := int(round(BTN_FS * k))
	while fs > 9 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > inner:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	b.set_meta("hs", true)   # the size is final: the game's head-font scaler leaves it alone

func _button(text: String, cb: Callable, kind: String, plate: String, icon: String) -> Button:
	var pt := _tex(PLATES + "btn_%s.png" % plate)
	var b: Button
	if pt != null:
		b = Button.new()
		b.text = text.to_upper()
		b.pressed.connect(func(): Sfx.play("plate_click"))
		b.pressed.connect(cb)
		var pp := _tex(PLATES + "btn_%s_p.png" % plate)
		b.add_theme_stylebox_override("normal", _plate_sb(pt))
		b.add_theme_stylebox_override("hover", _plate_sb(pt))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", _plate_sb(pp if pp != null else pt))
		b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", int(round(17.0 * k)))
		var ink: Color = PLATE_INK.get(plate, Color.WHITE)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, ink)
	elif make_btn.is_valid():
		b = make_btn.call(text, cb, kind)
	else:
		b = Button.new()
		b.text = text
		b.pressed.connect(cb)
	var ic := _tex(ART + "icon_%s.png" % icon)
	if ic != null:
		b.icon = ic
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(round(24.0 * k)))
		b.add_theme_constant_override("h_separation", int(round(5.0 * k)))
	b.custom_minimum_size = Vector2(BTN_W * k, BTN_H * k)
	b.clip_text = true
	if pt != null:
		_fit_button(b)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

## Dark vignette: edges and the middle band a little darker so the words read.
class _Shade extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.03, 0.02, 0.28))
		var dk := Color(0.04, 0.02, 0.01, 0.55)
		var cl := Color(0.04, 0.02, 0.01, 0.0)
		var sw := w * 0.2
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sw, 0), Vector2(sw, h), Vector2(0, h)]), PackedColorArray([dk, cl, cl, dk]))
		draw_polygon(PackedVector2Array([Vector2(w - sw, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - sw, h)]), PackedColorArray([cl, dk, dk, cl]))
		# a soft dark band behind the centre column
		var mid := Color(0.05, 0.025, 0.01, 0.35)
		var cw := w * 0.3
		draw_polygon(PackedVector2Array([Vector2(w * 0.5 - cw, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Vector2(w * 0.5 - cw, h)]), PackedColorArray([cl, mid, mid, cl]))
		draw_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w * 0.5 + cw, 0), Vector2(w * 0.5 + cw, h), Vector2(w * 0.5, h)]), PackedColorArray([mid, cl, cl, mid]))

## Ash and embers cut from Yahya's Gemini sheet (ash_bits.png: one 24 px cell per
## piece). Yahya (Dec 18): fewer pieces, and each one falls the whole page, from
## above the top edge to below the bottom, then starts again at the top.
class _Ash extends Control:
	const COUNT := 22
	const CELL := 24.0
	var bits: Texture2D
	var k := 1.0
	var p: Array = []   # [x, y, speed, sway phase, sway size, cell, size, spin, angle]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _spawn(top: bool) -> Array:
		var n := maxi(1, int(bits.get_width() / CELL)) if bits != null else 1
		var y := -30.0 * k if top else randf() * size.y
		return [randf() * size.x, y, randf_range(26.0, 46.0) * k, randf() * TAU, randf_range(6.0, 16.0) * k,
			randi() % n, randf_range(1.2, 1.9) * k, randf_range(-1.2, 1.2), randf() * TAU]
	func _process(d: float) -> void:
		if size.y < 2.0:
			return
		if p.is_empty():
			for i in COUNT:
				p.append(_spawn(false))
		for q in p:
			q[1] += q[2] * d
			q[3] += d * 1.3
			q[8] += q[7] * d
			if q[1] > size.y + 30.0 * k:
				var nq := _spawn(true)
				for j in nq.size():
					q[j] = nq[j]
		queue_redraw()
	func _draw() -> void:
		if bits == null:
			return
		for q in p:
			var x: float = q[0] + sin(q[3]) * q[4]
			var s: float = CELL * q[6]
			draw_set_transform(Vector2(x, q[1]), q[8], Vector2.ONE)
			draw_texture_rect_region(bits, Rect2(-s * 0.5, -s * 0.5, s, s), Rect2(CELL * q[5], 0, CELL, CELL), Color(1, 1, 1, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
