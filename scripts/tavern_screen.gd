extends Control
## The Tavern page (Yahya's layout ref, Dec 16): full screen, back button top
## left, keys top right, four chests side by side on stands with their name,
## free count or timer and OPEN buttons under each. When the screen is too
## narrow for four, the row slides left/right with the finger.
## Art: assets/art/tavern/ (bg.png, stand.png, chest_<id>[_open].png, key_<id>.png);
## placeholders from tools/draw_tavern_placeholders.py until Yahya's Gemini art.

signal closed
signal opened(id: String, got: Dictionary)

const GOLD := Color("#f2b03a")
const INK := Color("#fbe9c4")
const DIM := Color("#cdbf9f")
const CARD_W := 210.0
const GAP := 16.0
const DEADZONE := 12.0

var make_btn: Callable           # (text, cb, kind) -> Button: the game's own buttons
var font: Font
var font_b: Font
var row: Control                 # holds the cards, slides on x
var cards := {}                  # id -> {status: Label, open: Button, key: Button, pic: TextureRect}
var key_lbls := {}
var slide := 0.0
var _press := Vector2.INF
var _drag := false
var _drag_end := -100000
var _tick := 0.0
var popup: Control = null
## true inside the shared full-page shell (PageShell): it already draws the backdrop,
## back button and title, so this page only adds the chests and the key counts.
var embedded := false

func _ready() -> void:
	if not embedded:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf") if ResourceLoader.exists("res://assets/fonts/alegreya_sans_medium.ttf") else null
	font_b = load("res://assets/fonts/cinzel_bold.tres") if ResourceLoader.exists("res://assets/fonts/cinzel_bold.tres") else null
	_build()
	resized.connect(_layout)
	_layout.call_deferred()

func _tex(p: String) -> Texture2D:
	return load(p) if ResourceLoader.exists(p) else null

func _lbl(t: String, size: int, col := INK, bold := true) -> Label:
	var l := Label.new()
	l.text = t
	var f := font_b if bold else font
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#120e18"))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _btn(t: String, cb: Callable, kind := "gold") -> Button:
	var b: Button
	if make_btn.is_valid():
		b = make_btn.call(t, cb, kind)
	else:
		b = Button.new()
		b.text = t.to_upper()
		b.pressed.connect(cb)
	return b

func _pic(p: String, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = _tex(p)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = sz
	# drawn 32 px placeholders stay crisp; Yahya's Gemini art is scaled smoothly
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if r.texture != null and r.texture.get_width() <= 200 and p.contains("/icons/") else CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _build() -> void:
	# backdrop: Yahya's tavern room, else a warm dark cellar
	var bgt := _tex(Tavern.ART + "bg.jpg")
	if embedded:
		pass
	elif bgt != null:
		var bg := TextureRect.new()
		bg.texture = bgt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	else:
		var bg := ColorRect.new()
		bg.color = Color("#2a170c")
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	row = Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for c in Tavern.CHESTS:
		row.add_child(_card(c))
	# top bar: back, title, keys (the page shell has its own back and title)
	_build_keys()
	if embedded:
		return
	var back := _btn("Back", func(): if not _dragged(): closed.emit(), "alt")
	back.position = Vector2(12, 10)
	back.custom_minimum_size = Vector2(110, 42)
	back.name = "Back"
	add_child(back)
	var title := _lbl("Tavern", 30, GOLD)
	title.name = "Title"
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -150
	title.offset_right = 150
	title.offset_top = 10
	add_child(title)

func _card(c: Dictionary) -> Control:
	var id := String(c["id"])
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(CARD_W, 0)
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_lbl(String(c["n"]), 22, Color(c["c"])))
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(CARD_W, 200)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _tex(Tavern.ART + "stand.png")
	if st != null:
		var sp := _pic(Tavern.ART + "stand.png", Vector2(CARD_W - 20, 120))
		sp.position = Vector2(10, 96)
		sp.size = Vector2(CARD_W - 20, 120)
		stage.add_child(sp)
	else:
		var ell := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#5a3a1e")
		sb.border_color = Color("#c89a3c")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(40)
		ell.add_theme_stylebox_override("panel", sb)
		ell.position = Vector2(20, 140)
		ell.size = Vector2(CARD_W - 40, 26)
		ell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(ell)
	var pic := _pic(Tavern.chest_tex(id), Vector2(150, 140))
	pic.position = Vector2((CARD_W - 150) / 2.0, 2)
	pic.size = Vector2(150, 140)
	pic.pivot_offset = Vector2(75, 130)
	stage.add_child(pic)
	v.add_child(stage)
	var status := _lbl("", 16, DIM, false)
	v.add_child(status)
	var ob := _btn("Open", func(): _open(id, false), "gold")
	ob.custom_minimum_size = Vector2(CARD_W - 20, 46)
	ob.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ob)
	var kb := _btn("Open with key", func(): _open(id, true), "alt")
	kb.custom_minimum_size = Vector2(CARD_W - 20, 42)
	kb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kb.icon = _tex(Tavern.key_tex(id))
	kb.expand_icon = true
	kb.add_theme_constant_override("icon_max_width", 26)
	v.add_child(kb)
	cards[id] = {"status": status, "open": ob, "key": kb, "pic": pic}
	_refresh_card(id)
	return v

func _refresh_card(id: String) -> void:
	var cd: Dictionary = cards[id]
	var left := Tavern.free_left(id)
	var wait := Tavern.free_in(id)
	var s := ""
	if wait == 0:
		s = "Free opens left: %d" % left if left >= 0 else "Free now"
	else:
		s = "Free in %s" % Tavern.fmt_time(wait)
	(cd["status"] as Label).text = s
	var ob: Button = cd["open"]
	ob.disabled = wait > 0
	ob.text = "OPEN" if wait == 0 else "WAIT"
	var kb: Button = cd["key"]
	var k := Tavern.keys(id)
	kb.text = "OPEN  ×%d" % k if k > 0 else "NO KEYS"
	kb.disabled = k <= 0
	if key_lbls.has(id):
		(key_lbls[id] as Label).text = str(k)
	# a ready chest bobs a little
	var pic: TextureRect = cd["pic"]
	pic.set_meta("ready", wait == 0 or k > 0)

func _build_keys() -> void:
	var keys := HBoxContainer.new()
	keys.name = "Keys"
	keys.add_theme_constant_override("separation", 10)
	keys.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	keys.offset_top = 4 if embedded else 14
	keys.offset_right = -14
	for c in Tavern.CHESTS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		h.add_child(_pic(Tavern.key_tex(c["id"]), Vector2(28, 28)))
		var l := _lbl(str(Tavern.keys(c["id"])), 18)
		key_lbls[c["id"]] = l
		h.add_child(l)
		keys.add_child(h)
	add_child(keys)

func refresh() -> void:
	for id in cards:
		_refresh_card(id)

func _layout() -> void:
	var n := Tavern.CHESTS.size()
	var total := n * CARD_W + (n - 1) * GAP
	var top := 40.0 if embedded else 70.0
	row.size = Vector2(total, size.y - top)
	var i := 0
	for v in row.get_children():
		(v as Control).position = Vector2(i * (CARD_W + GAP), 0)
		(v as Control).size = Vector2(CARD_W, 0)
		i += 1
	_clamp()
	row.position.y = maxf(top, (size.y - _card_h()) * 0.55)

func _card_h() -> float:
	if row.get_child_count() == 0:
		return 0.0
	return (row.get_child(0) as Control).get_combined_minimum_size().y

## Room left to slide (0 when all four fit).
func _span() -> float:
	return maxf(0.0, row.size.x - (size.x - 2 * GAP))

func _clamp() -> void:
	var sp := _span()
	if sp <= 0.0:
		slide = 0.0
		row.position.x = (size.x - row.size.x) / 2.0
	else:
		slide = clampf(slide, 0.0, sp)
		row.position.x = GAP - slide

func _dragged() -> bool:
	return _drag or Time.get_ticks_msec() - _drag_end < 150

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or popup != null:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_press = ev.position
			_drag = false
		else:
			if _drag:
				_drag_end = Time.get_ticks_msec()
			_press = Vector2.INF
			_drag = false
	elif ev is InputEventMouseMotion and _press != Vector2.INF and _span() > 0.0:
		if not _drag and absf(ev.position.x - _press.x) > DEADZONE:
			_drag = true
		if _drag:
			slide -= ev.relative.x
			_clamp()
			# the finger slides the chests, so the button under it must not fire
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		refresh()
	var t := Time.get_ticks_msec() / 1000.0
	for id in cards:
		var pic: TextureRect = cards[id]["pic"]
		if pic.get_meta("ready", false):
			pic.position.y = 2 - absf(sin(t * 2.4)) * 5.0
		else:
			pic.position.y = 2

func _open(id: String, with_key: bool) -> void:
	if _dragged() or popup != null:
		return
	var got := Tavern.open(id, with_key)
	if got.is_empty():
		refresh()
		return
	refresh()
	opened.emit(id, got)
	_show_rewards(id, got)

## Shake, burst open, then the rewards pop in one by one.
func _show_rewards(id: String, got: Dictionary) -> void:
	var pic: TextureRect = cards[id]["pic"]
	var tw := create_tween()
	for i in 6:
		tw.tween_property(pic, "rotation", 0.08 if i % 2 == 0 else -0.08, 0.06)
	tw.tween_property(pic, "rotation", 0.0, 0.05)
	tw.tween_callback(func(): pic.texture = _tex(Tavern.chest_tex(id, true)))
	tw.tween_interval(0.25)
	tw.tween_callback(func(): _popup(id, got))

func _popup(id: String, got: Dictionary) -> void:
	var p := ColorRect.new()
	p.color = Color(0, 0, 0, 0.6)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	popup = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.add_child(v)
	v.add_child(_lbl(String(Tavern.chest(id)["n"]), 28, Color(Tavern.chest(id)["c"])))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	var i := 0
	for k in got:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.add_child(_pic(Tavern.icon(k), Vector2(72, 72)))
		cell.add_child(_lbl("×%d" % int(got[k]), 22, GOLD))
		var nl := _lbl(Tavern.item_name(k), 14, Tavern.item_color(k), false)
		nl.custom_minimum_size = Vector2(96, 0)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(nl)
		cell.modulate.a = 0.0
		cell.scale = Vector2(0.4, 0.4)
		h.add_child(cell)
		var tw := create_tween()
		tw.tween_interval(0.15 + i * 0.2)
		tw.tween_property(cell, "modulate:a", 1.0, 0.12)
		tw.parallel().tween_property(cell, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1
	var ok := _btn("Collect", func(): _close_popup(id), "gold")
	ok.custom_minimum_size = Vector2(200, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)

func _close_popup(id: String) -> void:
	if popup != null:
		popup.queue_free()
		popup = null
	var pic: TextureRect = cards[id]["pic"]
	pic.texture = _tex(Tavern.chest_tex(id))
	refresh()
