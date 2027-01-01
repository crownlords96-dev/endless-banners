extends Control
## The Commander page, built from Yahya's Gemini mockup (approved Jan 1 2027) and his parts
## (tools/commanders_page_art.py -> assets/art/commanders/pg_*): the civilization's commanders
## on the left, the chosen one on the podium with name, stars, power and level, and on the
## right three tabs (Info, Equipment, Skills) over the Upgrade, Talents and Weapon buttons.
## A slot, a skill or Upgrade opens its panel over the centre; Talents is its own page.
## Logic: scripts/commanders.gd (Cmdrs). Other art: skill_<cmdr>_<0-6>.png, pas_*.png, talent_*.png.

signal closed
signal shop(kind: String)   # "gold" or "gems": the plus beside the purse
signal weapons              # the WEAPON button: the weapons page

const ART := "res://assets/art/commanders/"
const TAV := "res://assets/art/tavern/"
const GOLD := Color("#f2b03a")
const INK := Color("#fbe9c4")
const DIM := Color("#cdbf9f")
const DARK := Color("#120e18")
const LOCKED := Color(0.35, 0.33, 0.32)
const LOBBY_STAGE := preload("res://scripts/lobby_stage.gd")

## Slot 0: the commander's special (placeholder until Yahya's skills). Slots 1-6 are the
## weapon's old moves (Yahya, Dec 19); these names are only used where a weapon has none.
const SKILL_NAMES := ["Commander's Might", "War Cry", "Iron Will", "Battle Hardened", "Swift Strike", "Last Stand", "Veteran's Edge"]
const SKILL_INFO := [
	"This commander's own special move. Active: a button in battle.",
	"Active: a battle button.",
	"Passive: more Defense.",
	"Passive: more Health.",
	"Active: a battle button.",
	"Passive: heal a little when Health is low.",
	"Passive: more critical hits.",
]
## gear icon = a piece of the commander's rig: [part, top, bottom] as parts of the piece's height
const GEAR_CUT := {"helmet": ["head", 0.0, 1.0], "chest": ["torso", 0.0, 1.0], "sword": ["weapon", 0.0, 1.0],
	"gloves": ["farm_f", 0.5, 1.0], "knee": ["thigh_f", 0.55, 1.0], "boots": ["shin_f", 0.55, 1.0]}

var make_btn: Callable           # (text, cb, kind) -> Button: the game's own buttons
var font: Font
var font_b: Font
var font_s: Font                 # the sans bold of the plates
var sel := ""                    # the commander shown
var list_box: GridContainer
var stage: Control
var right: Control
var side: PanelContainer = null  # skill / gear / books panel
var toast: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf") if ResourceLoader.exists("res://assets/fonts/alegreya_sans_medium.ttf") else null
	font_b = load("res://assets/fonts/cinzel_bold.tres") if ResourceLoader.exists("res://assets/fonts/cinzel_bold.tres") else null
	font_s = _tex_font("res://assets/fonts/alegreya_sans_bold.ttf")
	Cmdrs.ensure_main()
	sel = Cmdrs.main_id()
	_build()
	refresh()

# ---------------- helpers ----------------
## Picture button from ART (null when the picture is missing, so the caller falls back to a text button).
func _tbtn(normal: String, pressed: String, cb: Callable, h: float) -> TextureButton:
	var t := _tex(ART + normal)
	if t == null:
		return null
	var b := TextureButton.new()
	b.texture_normal = t
	var pt := _tex(ART + pressed) if pressed != "" else null
	b.texture_pressed = pt if pt else t
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(h * t.get_width() / float(t.get_height()), h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	return b

func _tex_font(p: String) -> Font:
	return load(p) if ResourceLoader.exists(p) else null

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
	l.add_theme_color_override("font_outline_color", DARK)
	l.add_theme_constant_override("outline_size", 5)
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

func _box(bg: Color, border: Color, r := 8, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(6)
	return s

func _pic(t: Texture2D, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = sz
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _tap(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	# on release, and only where the finger went down: dragging a list picks nothing
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				c.set_meta("down", e.global_position)
			elif c.has_meta("down") and e.global_position.distance_to(c.get_meta("down")) < 14.0:
				c.remove_meta("down")
				cb.call())

func _say(t: String) -> void:
	move_child(toast, -1)
	toast.text = t
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)

static func cmdr_name(id: String) -> String:
	if id.begins_with("cls:"):
		var k := id.substr(4)
		return String(Data.CL[k]["n"]) if Data.CL.has(k) else k.capitalize()
	return Data.cmdr_name(id)

static func cmdr_cls(id: String) -> String:
	if id.begins_with("cls:"):
		return id.substr(4)
	return String(RigTweaks.T.get(id, {}).get("_game", {}).get("cls", ""))

static func rig_of(id: String) -> String:
	return ("hero_" + id.substr(4)) if id.begins_with("cls:") else id

## Commanders shown on the page: the player's civilization only (Yahya, Dec 17),
## plus the player's own commander if it is a classic class hero.
func ids() -> Array:
	var out := []
	for m in Data.commanders(String(Data.S.get("civ", "arabia"))):
		if String(m["id"]) != "":
			out.append(String(m["id"]))
	var me := Cmdrs.main_id()
	if not out.has(me):
		out.push_front(me)
	return out

# ---------------- layout ----------------
## Everything stands on a 960 x 540 page (the mockup x 0.48). On a wider screen the list
## keeps to the left edge, the details to the right, and the commander stays between them.
const PAGE := Vector2(960, 540)
const MID_X := 454.0                       # the commander's middle on that page
const FEET_Y := 462.0
var pod := Vector2(0.5, 0.822)             # where he stands in pg_hall.jpg
const TABS := ["info", "equipment", "skills"]
const ROOM := Rect2(20, 22, 236, 322)      # the right panel's inside, above the buttons
var tab := "equipment"
var gl: Control      # left group
var gc: Control      # centre group
var gr: Control      # right group
var bg: TextureRect
var title_pic: TextureRect
var head_l: Label
var tab_box: Control
var centre: Control  # name, stars, power: filled again with each commander
var gold_l: Label
var gems_l: Label

## The banners of the hall sway, and the light through the windows breathes.
const HALL := "shader_type canvas_item;
uniform sampler2D flags : filter_linear;
void fragment() {
	float f = texture(flags, UV).r;
	float low = smoothstep(0.0, 0.5, UV.y);
	vec2 o = vec2(sin(TIME * 1.1 + UV.y * 9.0 + step(0.5, UV.x) * 2.0), 0.35 * sin(TIME * 0.9 + UV.x * 30.0)) * 0.0045 * low * f;
	vec3 c = texture(TEXTURE, UV + o).rgb;
	float ray = smoothstep(0.42, 0.0, abs(UV.x - 0.5)) * smoothstep(0.72, 0.15, UV.y);
	COLOR = vec4(c * (1.0 + ray * 0.07 * sin(TIME * 0.7)), 1.0);
}"

func _build() -> void:
	bg = TextureRect.new()
	bg.texture = _tex(ART + "pg_hall.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = HALL
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("flags", _tex(ART + "pg_hall_flags.png"))
	bg.material = sm
	add_child(bg)
	gc = _group()
	gl = _group()
	gr = _group()
	# centre: the commander on the podium, his name and power round him
	stage = Control.new()
	stage.position = Vector2(MID_X - 158, 96)
	stage.size = Vector2(316, 436)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gc.add_child(stage)
	centre = _group(gc)
	# left: back, title, the list
	var back := _plate_btn(Rect2(16, 21, 44, 52), "", "pg_back.png", "pg_back.png", 0, func(): closed.emit())
	back.name = "Back"
	gl.add_child(back)
	title_pic = _img(gl, "pg_title.png", Rect2(68, 20, 186, 34))
	_plate(gl, Rect2(16, 92, 226, 438), "pg_left.png", 226.0 / 647.0, [110, 200, 110, 150])
	head_l = _put(gl, "", Rect2(36, 108, 186, 30), 16, GOLD)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.position = Vector2(29, 160)
	sc.size = Vector2(200, 352)
	gl.add_child(sc)
	list_box = GridContainer.new()
	list_box.columns = 2
	list_box.add_theme_constant_override("h_separation", 6)
	list_box.add_theme_constant_override("v_separation", 4)
	sc.add_child(list_box)
	# right: the purse, the tabs, the details
	gold_l = _purse(706, "gold")
	gems_l = _purse(832, "gems")
	_plate(gr, Rect2(667, 122, 276, 408), "pg_right.png", 276.0 / 630.0, [150, 150, 150, 150])
	tab_box = _group(gr)
	right = Control.new()
	right.position = Vector2(667, 122)
	right.size = Vector2(276, 408)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gr.add_child(right)
	toast = _lbl("", 18, GOLD)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -220
	toast.offset_right = 220
	toast.offset_top = -50
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	add_child(toast)
	resized.connect(_fit)
	_fit()

func _group(into: Control = null) -> Control:
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(self if into == null else into).add_child(g)
	return g

func _fit() -> void:
	var sz := size if size.x > 0.0 else get_viewport_rect().size
	var s := minf(sz.x / PAGE.x, sz.y / PAGE.y)
	var wide := sz.x - PAGE.x * s
	var oy := (sz.y - PAGE.y * s) * 0.5
	var i := 0
	for g: Control in [gl, gc, gr]:
		g.scale = Vector2(s, s)
		g.position = Vector2(wide * 0.5 * i, oy)
		i += 1
	# the hall covers the screen with its podium under his feet
	var at := gc.position + Vector2(MID_X, FEET_Y) * s
	var w := maxf(maxf(at.x / pod.x, (sz.x - at.x) / (1.0 - pod.x)), maxf(at.y / pod.y, (sz.y - at.y) / (1.0 - pod.y)) * 16.0 / 9.0)
	bg.size = Vector2(w, w * 9.0 / 16.0)
	bg.position = at - bg.size * pod
	if side != null and is_instance_valid(side):
		_place_side()

## A picture of his, kept in its own shape inside the box.
func _img(into: Control, pic: String, r: Rect2) -> TextureRect:
	var p := _pic(_tex(pic if pic.begins_with("res:") else ART + pic), Vector2.ZERO)
	p.position = r.position
	p.size = r.size
	into.add_child(p)
	return p

## A plate stretched only in its middle. k: page units per picture pixel; m: left, top,
## right, bottom margins in picture pixels.
func _skin(c: Control, pic: String, k: float, m: Array) -> void:
	_dress(c, pic)
	c.draw.connect(func():
		var sb := StyleBoxTexture.new()
		sb.texture = c.get_meta("pic")
		for i in 4:
			sb.set_texture_margin(i, float(m[i]))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		c.draw_style_box(sb, Rect2(Vector2.ZERO, c.size / k))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))

func _dress(c: Control, pic: String) -> void:
	c.set_meta("pic", _tex(ART + pic))    # held: a picture let go after the draw comes out white
	c.queue_redraw()

func _plate(into: Control, r: Rect2, pic: String, k: float, m: Array) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = r.position
	c.size = r.size
	_skin(c, pic, k, m)
	into.add_child(c)
	return c

## Live text in the middle of a box; it gets smaller until it fits.
func _put(into: Control, t: String, r: Rect2, px: int, col := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := _lbl(t, px, col, false)
	if font_s != null:
		l.add_theme_font_override("font", font_s)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_meta("px", px)
	l.clip_text = true      # before the size: else the text's own width wins
	l.position = r.position
	into.add_child(l)
	l.size = r.size
	_say_in(l, t)
	l.size = r.size
	return l

func _say_in(l: Label, t: String) -> void:
	l.text = t
	var px := int(l.get_meta("px"))
	var f := font_s if font_s != null else l.get_theme_default_font()
	while px > 8 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x - 4.0:
		px -= 1
	l.add_theme_font_size_override("font_size", px)

## A picture button with live text on it. side > 0: stretched between its ends.
func _plate_btn(r: Rect2, t: String, pic: String, down: String, side_px: int, cb: Callable, px := 15, col := INK) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var t0 := _tex(ART + pic)
	var face := Control.new()
	face.size = r.size
	face.pivot_offset = r.size * 0.5
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skin(face, pic, r.size.y / t0.get_height(), [side_px, 0, side_px, 0])
	b.add_child(face)
	if t != "":
		_put(face, t, Rect2(Vector2(r.size.y * 0.3, -1), r.size - Vector2(r.size.y * 0.6, 0)), px, col)
	b.button_down.connect(func():
		_dress(face, down)
		face.scale = Vector2(0.95, 0.95))
	b.button_up.connect(func():
		_dress(face, pic)
		face.scale = Vector2.ONE)
	b.pressed.connect(func():
		Sfx.play("plate_click")
		cb.call())
	return b

func _purse(x: float, kind: String) -> Label:
	_plate(gr, Rect2(x, 28, 112, 27), "pg_bar.png", 27.0 / 72.0, [34, 0, 34, 0])
	_img(gr, "res://assets/icons/gold.png" if kind == "gold" else Store.GEM_ICON, Rect2(x - 9, 25, 32, 32))
	var l := _put(gr, "", Rect2(x + 24, 28, 64, 27), 15)
	gr.add_child(_plate_btn(Rect2(x + 90, 26, 31, 31), "", "pg_plus.png", "pg_plus.png", 0, func(): shop.emit(kind)))
	return l

func refresh() -> void:
	_say_in(gold_l, _num(int(Data.S.get("gold", 0))))
	_say_in(gems_l, _num(Store.gems()))
	_fill_list()
	_fill_stage()
	_fill_right()

# ---------------- left list ----------------
func _fill_list() -> void:
	for c in list_box.get_children():
		c.queue_free()
	var all := ids()
	var have := 0
	# his own first, the locked ones after them
	for own in [true, false]:
		for id in all:
			if Cmdrs.owned(id) == own:
				have += 1 if own else 0
				list_box.add_child(_card(id))
	_say_in(head_l, "COMMANDERS (%d/%d)" % [have, all.size()])

func _portrait(id: String, sz: Vector2, profile := false) -> Control:
	var clip := Control.new()
	clip.custom_minimum_size = sz
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := rig_of(id)
	# Yahya, Dec 19: the profile portrait (new-character prompt #7, added with the Rig Editor's
	# "Add profile picture") fills the hexagon when there is one
	var pp := ""
	for suf in ["", "_pr", "_rb"]:  # Rig Editor names: c_<name>.png (some carry _pr / _rb)
		var cand := "res://assets/portraits/custom/c_%s%s.png" % [art.trim_prefix("foe_"), suf]
		if ResourceLoader.exists(cand):
			pp = BattlePass.pic(cand, id)
			break
	if profile and pp != "":
		var pr0 := TextureRect.new()
		pr0.texture = load(pp)
		pr0.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr0.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pr0.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pr0.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr0.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip.add_child(pr0)
		return clip
	# rig commanders: their own head piece (transparent); classic heroes: the display picture
	var hd0 := _gear_icon(id, "helmet") if not id.begins_with("cls:") and Rig.has_rig(art) else null
	if hd0 != null:
		var ph := _pic(hd0, sz)
		ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip.add_child(ph)
		return clip
	var t: Texture2D = Look.display_art(art)
	if t == null and Look.has_art(art):
		t = Look.unit_art(art)
	if t == null:
		t = Look.card_art(art)
	if t != null:
		# head and chest: the top of the full body picture, scaled up
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(-sz.x * 0.4, -sz.y * 0.05)
		r.size = Vector2(sz.x * 1.8, sz.y * 2.6)
		clip.add_child(r)
	else:
		var hd := _gear_icon(id, "helmet")
		if hd != null:
			var pr := _pic(hd, sz)
			pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			clip.add_child(pr)
	return clip

## A card of the list: his portrait in a square frame. Gold with laurels = shown now, wood =
## his, iron with a padlock = not yet (the bar counts his statues). The green tick leads the army.
const CARD := Vector2(97, 92)
func _card(id: String) -> Control:
	var owned := Cmdrs.owned(id)
	var c := Cmdrs.get_c(id)
	var on_sel := id == sel
	var card := Control.new()
	card.custom_minimum_size = CARD
	var at := Vector2(10, 5)
	var f := 78.0
	var hole := Rect2(at + Vector2(f, f) * 0.135, Vector2(f, f) * 0.73)
	var back := ColorRect.new()
	back.color = Color("#2a1d12") if owned else Color("#1b1b1d")
	back.position = hole.position
	back.size = hole.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(back)
	var p := _portrait(id, hole.size, true)
	p.position = hole.position
	p.size = hole.size
	if not owned:
		p.modulate = LOCKED
	card.add_child(p)
	if on_sel:
		# the frame inside the laurels is as big as the others
		_img(card, "pg_card_on.png", Rect2(at.x - 10.6, at.y - 3.4, 99.4, 88.7))
	else:
		_img(card, "pg_card.png" if owned else "pg_card_lock.png", Rect2(at, Vector2(f, f)))
	if owned:
		_put(card, "Lv %d" % int(c["lvl"]), Rect2(at.x + 12, at.y + 49, f - 24, 18), 13)
		if id == Cmdrs.main_id():
			_img(card, "pg_check.png", Rect2(at.x + f - 25, at.y + 1, 26, 23))
	else:
		_img(card, "pg_lock.png", Rect2(at.x + f * 0.5 - 13, at.y + 15, 26, 37))
		var need := int(Cmdrs.STAR_SHARDS[0])
		_bar(card, Rect2(at.x + 3, at.y + f - 21, f - 6, 19), float(Cmdrs.shards(id)) / need, "%d/%d" % [Cmdrs.shards(id), need], 12)
	_tap(card, func():
		sel = id
		_close_side()
		_close_talents()
		refresh())
	# a finger that drags the list must not be caught by the cards
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	return card

## The small dark bar with its golden filling.
func _bar(into: Control, r: Rect2, k: float, t := "", px := 12) -> void:
	_plate(into, r, "pg_bar_s.png", r.size.y / 50.0, [34, 0, 34, 0])
	var u := r.size.y / 50.0
	var full := r.size.x - 40.0 * u
	k = clampf(k, 0.0, 1.0)
	if k > 0.0:
		var w := maxf(full * k, 24.0 * u)
		_plate(into, Rect2(r.position + Vector2(20.0 * u, 13.0 * u), Vector2(w, 24.0 * u)), "pg_bar_s_fill.png", 24.0 * u / 26.0, [10, 0, 10, 0])
	if t != "":
		_put(into, t, Rect2(r.position - Vector2(0, 1), r.size), px)

func _stars(n: int, sz: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in Cmdrs.MAX_STARS:
		h.add_child(_pic(_tex(ART + ("pg_star.png" if i < n else "pg_star_off.png")), Vector2(sz, sz)))
	return h

# ---------------- centre ----------------
func _fill_stage() -> void:
	for c in stage.get_children() + centre.get_children():
		c.queue_free()
	var art := rig_of(sel)
	var owned := Cmdrs.owned(sel)
	if Char3D.for_commander(art) != "":
		var st := LOBBY_STAGE.new()
		st.rig_id = art
		st.page = "skills"
		st.look = Treasury.look_of(sel) if owned else ""
		st.glow = false
		st.feet_y = (FEET_Y - stage.position.y) / stage.size.y
		st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not owned:
			st.modulate = LOCKED
		stage.add_child(st)
	else:
		# no 3D model yet (the 2D characters are gone, Yahya Dec 21): his card picture
		var ct: Texture2D = Look.card_art(art)
		if ct != null:
			var tr := _pic(ct, Vector2.ZERO)
			tr.position = Vector2(48, 130)
			tr.size = Vector2(220, 270)
			stage.add_child(tr)
		_put(stage, "3D model coming", Rect2(8, 404, 300, 24), 14)
	var c := Cmdrs.get_c(sel)
	var cls := cmdr_cls(sel)
	var x := MID_X
	_plate(centre, Rect2(x - 31, 67, 62, 43), "pg_class.png", 43.0 / 128.0, [60, 0, 60, 0])
	_put(centre, (String(Data.CL[cls]["n"]) if Data.CL.has(cls) else "").to_upper(), Rect2(x - 25, 79, 50, 28), 11)
	_plate(centre, Rect2(x - 79, 22, 158, 51), "pg_name.png", 51.0 / 150.0, [60, 0, 60, 0])
	_put(centre, cmdr_name(sel).to_upper(), Rect2(x - 60, 35, 120, 33), 17, GOLD)
	var sr := _stars(int(c["st"]), 18)
	sr.position = Vector2(x - 75, 112)
	sr.size = Vector2(150, 18)
	centre.add_child(sr)
	# power and level
	var px := 556.0
	_img(centre, "pg_power.png", Rect2(px, 150, 110, 140))
	_put(centre, "POWER", Rect2(px + 15, 194, 80, 16), 13, DIM)
	_put(centre, _num(Cmdrs.power(sel)), Rect2(px + 14, 207, 82, 26), 24, GOLD)
	if owned:
		var need := Cmdrs.xp_need(int(c["lvl"]))
		var top := int(c["lvl"]) >= Cmdrs.MAX_LVL
		_put(centre, "LEVEL %d" % int(c["lvl"]), Rect2(px + 18, 231, 74, 16), 13)
		_bar(centre, Rect2(px + 23, 247, 64, 13), 1.0 if top else float(c["xp"]) / float(need))
		if not top:
			centre.add_child(_plate_btn(Rect2(px + 80, 237, 32, 32), "", "pg_add.png", "pg_add.png", 0, func(): _books_panel(sel)))
	else:
		_img(centre, "pg_lock.png", Rect2(px + 43, 233, 24, 32))

static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------- right panel ----------------
func _fill_right() -> void:
	for c in right.get_children() + tab_box.get_children():
		c.queue_free()
	var x := 668.0
	for t in TABS:
		var on: bool = t == tab
		var r := Rect2(x, 90, 102, 34) if on else Rect2(x, 97, 86, 26)
		x += r.size.x
		tab_box.add_child(_plate_btn(r, t.to_upper(), "pg_tab_on.png" if on else "pg_tab.png", "pg_tab_on.png", 40, func():
			tab = t
			_close_side()
			_fill_right(), 14, Color("#fff3cf") if on else DIM))
	var id := sel
	if not Cmdrs.owned(id):
		_fill_locked(id)
		return
	match tab:
		"info": _fill_info(id)
		"skills": _fill_skills(id)
		_: _fill_gear(id)
	# the three big doors
	var y := 349.0
	right.add_child(_plate_btn(Rect2(20, y, 98, 32), "UPGRADE", "pg_btn.png", "pg_btn_p.png", 50, func(): _up_panel(id), 16, Color("#fff3cf")))
	var free := Cmdrs.tal_free(id)
	right.add_child(_plate_btn(Rect2(120, y, 67, 32), "TALENTS", "pg_btn_s.png", "pg_btn_s_p.png", 36, func(): _talents(id), 14))
	if free > 0:
		var nb := _lbl(str(free), 11, Color.WHITE, false)
		var bx := _box(Color("#c0392b"), Color("#ffd27a"), 8, 1)
		bx.set_content_margin_all(1)
		bx.content_margin_left = 5
		bx.content_margin_right = 5
		nb.add_theme_stylebox_override("normal", bx)
		nb.position = Vector2(172, y - 7)
		right.add_child(nb)
	right.add_child(_plate_btn(Rect2(189, y, 67, 32), "WEAPON", "pg_btn_s.png", "pg_btn_s_p.png", 36, func(): weapons.emit(), 14))

## Not his yet: how many statues are missing, and the button that opens him.
func _fill_locked(id: String) -> void:
	var need := int(Cmdrs.STAR_SHARDS[0])
	_img(right, "pg_lock.png", Rect2(108, 60, 60, 86))
	_put(right, "LOCKED", Rect2(30, 152, 216, 26), 20, GOLD)
	_bar(right, Rect2(53, 184, 170, 30), float(Cmdrs.shards(id)) / need, "%d/%d statues" % [Cmdrs.shards(id), need], 15)
	var l := _lbl("Collect %d statues of this commander to unlock.\nStatues come from the Tavern chests." % need, 14, DIM, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(34, 226)
	l.size = Vector2(208, 80)
	right.add_child(l)
	var can := Cmdrs.can_star(id)
	var b := _plate_btn(Rect2(72, 330, 132, 36), "UNLOCK", "pg_btn.png", "pg_btn_p.png", 50, func(): _star_up(id), 18, Color("#fff3cf"))
	if not can:
		b.modulate = Color(0.6, 0.6, 0.6)
	right.add_child(b)

func _fill_info(id: String) -> void:
	var c := Cmdrs.get_c(id)
	var cost := Cmdrs.star_cost(id)
	var tot := Cmdrs.bonus(id)
	for g in Cmdrs.GEAR:
		var gs := Cmdrs.gear_stats(id, String(g["id"]))
		for k in gs:
			tot[k] = float(tot.get(k, 0.0)) + float(gs[k])
	var ts := Cmdrs.tal_stats(id)
	for k in ts:
		tot[k] = float(tot.get(k, 0.0)) + float(ts[k])
	# what he adds to the hero: a number, and a share of what the hero has
	var add := func(flat: String, part: String) -> String:
		var s := "+%d" % roundi(float(tot.get(flat, 0.0)))
		return s + ("  +%s%%" % str(snappedf(float(tot[part]), 0.1)) if float(tot.get(part, 0.0)) > 0.0 else "")
	var need := Cmdrs.xp_need(int(c["lvl"]))
	var rows := [["xp", "LEVEL", "%d / %d" % [int(c["lvl"]), Cmdrs.MAX_LVL]],
		["skill", "XP", "MAX" if int(c["lvl"]) >= Cmdrs.MAX_LVL else "%s / %s" % [_num(int(c["xp"])), _num(need)]],
		["start", "STATUES", "MAX" if cost <= 0 else "%d / %d" % [Cmdrs.shards(id), cost]],
		["hp", "HEALTH", add.call("hp", "hpp")], ["atk", "ATTACK", add.call("atk", "atkp")],
		["def", "DEFENSE", add.call("def", "defp")], ["crit", "CRITICAL", "+%s%%" % str(snappedf(float(tot.get("crit", 0.0)), 0.1))]]
	var y := 28.0
	for r in rows:
		_plate(right, Rect2(24, y, 228, 31), "pg_btn_s_p.png", 31.0 / 80.0, [36, 0, 36, 0])
		_img(right, "res://assets/art/hero/stat_%s.png" % r[0], Rect2(33, y + 4, 23, 23))
		_put(right, r[1], Rect2(62, y, 80, 30), 14, DIM, HORIZONTAL_ALIGNMENT_LEFT)
		_put(right, r[2], Rect2(138, y, 102, 30), 15, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 35.0
	# who leads, and the two looks of a commander with a secret (once it is out)
	var x := 24.0
	var two := not BattlePass.real(id).is_empty() and BattlePass.secret(id) != "map"
	var w := 112.0 if two else 228.0
	if id == Cmdrs.main_id():
		_put(right, "Leading your army", Rect2(x, 281, w, 32), 14, Color("#9be07a"))
	elif cmdr_cls(id) == String(Data.S.get("cls", "")):
		right.add_child(_plate_btn(Rect2(x + w * 0.5 - 56, 281, 112, 32), "LEAD", "pg_btn.png", "pg_btn_p.png", 50, func(): _lead(id), 16, Color("#fff3cf")))
	if two:
		var on := BattlePass.masked(id)
		var t := ("MASK OFF" if on else "WEAR MASK") if BattlePass.secret(id) == "mask" else ("WEAR CROWN" if on else "LONG HAIR")
		right.add_child(_plate_btn(Rect2(140, 281, 112, 32), t, "pg_btn_s.png", "pg_btn_s_p.png", 36, func():
			BattlePass.wear_old(id, not on)
			Data.save_game()
			refresh(), 14))

func _fill_gear(id: String) -> void:
	var at := {"helmet": Vector2(47, 17), "chest": Vector2(113, 17), "gloves": Vector2(179, 17),
		"knee": Vector2(18, 170), "boots": Vector2(81, 170), "relic": Vector2(144, 170), "book": Vector2(207, 170)}
	_img(right, "pg_scroll.png", Rect2(20, 114, 76, 24))
	_img(right, "pg_scroll.png", Rect2(180, 114, 76, 24))
	for g in Cmdrs.GEAR:
		var s := String(g["id"])
		if s == "sword":
			_slot(id, g, Rect2(98, 84, 80, 79))
		else:
			_slot(id, g, Rect2(at[s], Vector2(50, 50)))
	# his skills in small; a tap opens their own page
	_plate(right, Rect2(75, 236, 126, 27), "pg_head.png", 27.0 / 72.0, [90, 0, 90, 0])
	_put(right, "SKILLS", Rect2(96, 240, 84, 22), 14)
	var x := 15.0
	for i in Cmdrs.SKILLS:
		var d := 44.0 if i == 0 else 31.0
		var cell := _skill(id, i, d, false)
		cell.position = Vector2(x, 285 - d * 0.5)
		right.add_child(cell)
		x += d + (3.0 if i == 0 else 2.6)
	for i in Passives.SLOTS:
		var cell := _passive(id, i, 27.0, false)
		cell.position = Vector2(138 - 48 + i * 34, 309)
		right.add_child(cell)

func _fill_skills(id: String) -> void:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.position = ROOM.position
	sc.size = ROOM.size
	right.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	sc.add_child(v)
	var row := func(cells: Array) -> void:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 4)
		for c in cells:
			h.add_child(c)
		v.add_child(h)
	row.call([_skill(id, 0, 66.0, true)])
	row.call([_skill(id, 1, 50.0, true), _skill(id, 2, 50.0, true), _skill(id, 3, 50.0, true)])
	row.call([_skill(id, 4, 50.0, true), _skill(id, 5, 50.0, true), _skill(id, 6, 50.0, true)])
	var ps := []
	for i in Passives.SLOTS:
		ps.append(_passive(id, i, 44.0, true))
	row.call(ps)
	# store moves the player bought: extra circles, also for the battle buttons
	if id == Cmdrs.main_id():
		var more := []
		for m in Moves.shop_for(String(Data.S["cls"])):
			if Moves.owns(String(m["id"])):
				more.append(_shop_move(id, m))
		while not more.is_empty():
			row.call(more.slice(0, 3))
			more = more.slice(3)

## His real weapon, drawn once from its 3D model and kept.
static var _arms := {}
## His 3D weapon as a picture, leaning to the right, in the look he wears (or the one named).
## Drawn once for each weapon and look, then kept.
## Whose weapon is drawn for him (the Weapons page has its own answer).
func _arm_rig(id: String) -> String:
	return rig_of(id)

func _weapon_pic(id: String, look := "") -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := "%s|%s" % [Char3D.for_commander(_arm_rig(id)), look]
	var tr := _pic(_arms.get(key), Vector2.ZERO)
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _arms.has(key):
		box.add_child(tr)
		return box
	var vp := _room()
	var holder := Node3D.new()
	vp.add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var s := _hang(id, look, holder, turn)
	if s == Vector3.ZERO:
		tr.free()
		vp.free()
		return box
	box.add_child(tr)
	vp.size = Vector2i(224, 224)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	turn.basis = Basis(Vector3.BACK, -PI / 4.0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(0.01, (s.y + s.x * 0.6) * 0.74)
	cam.position = Vector3(0, 0, 3)
	cam.near = 0.01
	cam.far = 8.0
	vp.add_child(cam)
	tr.texture = vp.get_texture()
	get_tree().create_timer(0.25).timeout.connect(func():
		if not is_instance_valid(vp):
			return
		var im := vp.get_texture().get_image()
		if im != null and not im.is_empty() and not im.is_invisible():
			_arms[key] = ImageTexture.create_from_image(im)
			tr.texture = _arms[key]
			vp.queue_free())
	return box

## A see-through 3D room with a warm light, for a weapon alone.
func _room() -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#ffe9cc")
	we.environment.ambient_light_energy = 0.55
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 25, 0)
	sun.light_energy = 0.85
	vp.add_child(sun)
	return vp

## His weapon under `turn`, one unit long, standing on its pommel with its broad side to the
## eye, dressed in the look. Gives its size (zero = he has no 3D weapon).
func _hang(id: String, look: String, holder: Node3D, turn: Node3D) -> Vector3:
	var who := Char3D.for_commander(_arm_rig(id))
	var d := Char3D.def(who) if who != "" else {}
	var file := String(d.get("attach", {}).get("weapon", {}).get("file", ""))
	var m: Node3D = Char3D.scene_from(file if file.begins_with("res://") else Char3D.DIR + who + "/" + file) if file != "" else null
	if m == null:
		return Vector3.ZERO
	var flat := Node3D.new()
	turn.add_child(flat)
	flat.add_child(m)
	var bb := AABB()
	var first := true
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var b := Char3D._chain(mi, flat) * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var s := bb.size
	m.position -= bb.get_center()
	var long := s.max_axis_index()
	var thin := s.min_axis_index()
	var up := Vector3.ZERO
	up[long] = 1.0
	var eye := Vector3.ZERO
	eye[thin] = 1.0
	var k := 1.0 / maxf(0.0001, s[long])
	flat.basis = Basis(up.cross(eye), up, eye).inverse().scaled(Vector3.ONE * k)
	holder.set_meta("def", d)
	holder.set_meta("attach_weapon", flat)
	WeaponLook3D.wear(holder, look)
	return Vector3(s[3 - long - thin], s[long], s[thin]) * k

const GEAR_TEXT := {"helmet": "HELMET", "chest": "CHEST", "sword": "WEAPON", "gloves": "GLOVES",
	"knee": "KNEES", "boots": "BOOTS", "relic": "HORN", "book": "BOOK"}
func _slot(id: String, g: Dictionary, r: Rect2) -> void:
	var slot := String(g["id"])
	var gd := Cmdrs.gear(id, slot)
	var main := slot == "sword"
	var cell := Control.new()
	cell.position = r.position
	cell.size = r.size
	cell.tooltip_text = String(g["n"])
	right.add_child(cell)
	_img(cell, "pg_weapon.png" if main else "pg_slot.png", Rect2(Vector2.ZERO, r.size))
	if main:
		var w := _weapon_pic(id, Treasury.look_of(id))
		w.position = r.size * 0.13
		w.size = r.size * 0.74
		cell.add_child(w)
		if w.get_child_count() == 0:
			var old := _gear_icon(id, slot)
			if old != null:
				var o := _pic(old, Vector2.ZERO)
				o.position = r.size * 0.2
				o.size = r.size * 0.6
				cell.add_child(o)
		_plate(cell, Rect2(r.size.x * 0.5 - 30, r.size.y - 12, 60, 20), "pg_label.png", 20.0 / 50.0, [20, 0, 20, 0])
		_put(cell, GEAR_TEXT[slot], Rect2(r.size.x * 0.5 - 30, r.size.y - 13, 60, 20), 12)
	else:
		_img(cell, "pg_i_%s.png" % slot, Rect2(r.size * 0.16, r.size * 0.68))
		_put(cell, GEAR_TEXT[slot], Rect2(-8, r.size.y, r.size.x + 16, 15), 11)
	if int(gd["lvl"]) > 0:
		_put(cell, "+%d" % int(gd["lvl"]), Rect2(r.size.x - 30, 2 if main else r.size.y - 19, 27, 16), 13, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_tap(cell, func(): _gear_panel(id, slot))

## A round skill: picture, ring, padlock while closed, its level, and its name when it is big.
func _round(art: Texture2D, ring: String, d: float, open: bool, on: bool, low: String, nm: String) -> Control:
	var cell := Control.new()
	var w := (170.0 if d > 60.0 else maxf(d, 74.0)) if nm != "" else d
	cell.custom_minimum_size = Vector2(w, d + (18.0 if nm != "" else 0.0))
	cell.size = cell.custom_minimum_size
	var hole := 0.41 if ring == "pg_ring.png" else (0.37 if ring == "pg_ring_s.png" else 0.31)   # of the picture's height
	cell.draw.connect(func():
		var c := Vector2(w * 0.5, d * 0.5)
		if on:
			cell.draw_circle(c, d * 0.5 + 1.5, Color(1, 0.86, 0.4, 0.55))
		cell.draw_circle(c, d * hole, Color("#1b1712"))
		if art != null:
			var r := d * hole * 1.02
			cell.draw_texture_rect(art, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color.WHITE if open else Color(0.36, 0.34, 0.34)))
	_img(cell, ring, Rect2(w * 0.5 - d * 0.5, 0, d, d))
	if not open:
		_img(cell, "pg_lock.png", Rect2(w * 0.5 - d * 0.19, d * 0.23, d * 0.38, d * 0.54))
	if low != "" and d > 36.0:
		_put(cell, low, Rect2(w * 0.5 - 20, d - 16, 40, 16), 13, GOLD)
	if nm != "":
		_put(cell, nm, Rect2(0, d, w, 16), 12, INK if open else DIM)
	return cell

func _skill(id: String, i: int, d: float, big: bool) -> Control:
	var open := Cmdrs.skill_open(id, i)
	var on: bool = Cmdrs.equipped(id).has(i)
	var art := _tex(ART + "skill_%s_%d.png" % [id, i])
	var mv := Cmdrs.move_at(id, i)
	if art == null and not mv.is_empty():
		art = _tex("res://assets/art/moves/%s.png" % String(mv["id"]))
	if art == null:
		art = _tex(ART + "pg_star.png")
	var need := 0
	for st in Cmdrs.MAX_STARS + 1:
		if int(Cmdrs.STAR_SKILLS[st]) > i:
			need = st
			break
	var cell := _round(art, "pg_ring_big.png" if i == 0 else "pg_ring.png", d, open, on and i > 0,
		str(Cmdrs.rank(id, i)) if open else "%d★" % need, _skill_name(id, i) if big else "")
	cell.tooltip_text = _skill_name(id, i)
	_tap(cell, func(): _open_skill(big, func(): _skill_panel(id, i)))
	if big:
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
	return cell

## A small circle on the equipment page only leads to the skills page.
func _open_skill(big: bool, panel: Callable) -> void:
	if big:
		panel.call()
		return
	Sfx.play("plate_click")
	tab = "skills"
	_close_side()
	_fill_right()

## A gear piece's picture: Yahya's Gemini icon if present, else cut from the rig.
func _gear_icon(id: String, slot: String) -> Texture2D:
	var own := _tex(ART + "icon_%s_%s.png" % [id, slot])
	if own != null:
		return own
	if not GEAR_CUT.has(slot):
		return _tex(ART + "slot_%s.png" % slot)
	var art := rig_of(id)
	if not RigData.RIGS.has(art) or not ResourceLoader.exists("res://assets/art/rigs/%s.png" % art):
		return null
	var cut: Array = GEAR_CUT[slot]
	for p in RigData.RIGS[art]["parts"]:
		if String(p["n"]) == String(cut[0]):
			var r: Array = p["rect"]
			var at := AtlasTexture.new()
			at.atlas = load("res://assets/art/rigs/%s.png" % art)
			var h := float(r[3])
			at.region = Rect2(r[0], r[1] + h * float(cut[1]), r[2], h * (float(cut[2]) - float(cut[1])))
			return at
	return null

# ---------------- talent tree ----------------
var tal_view: Control = null
var tal_map: Control = null
var tal_sel := ""
const TALENT_MAP := preload("res://scripts/talent_map.gd")

func _close_talents() -> void:
	if tal_view != null and is_instance_valid(tal_view):
		tal_view.queue_free()
	tal_view = null
	tal_map = null

## Yahya, Dec 18 (his constellation ref): the talent tree is its OWN full page, not a popup.
## Left: the tree (pinch / wheel to zoom, drag to move). Right: points, Reset (Skill Reset
## Book, first reset free), the 3 save pages, the commander, and the chosen talent's card.
func _talents(id: String) -> void:
	_close_side()
	var keep_zoom := 1.3
	var keep_pan := Vector2.ZERO
	if tal_map != null and is_instance_valid(tal_map):
		keep_zoom = tal_map.zoom
		keep_pan = tal_map.pan
	_close_talents()
	tal_view = Control.new()
	tal_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tal_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tal_view)
	# backdrop: Yahya's picture if there is one, else a night sky
	var bgt := _tex(ART + "talent_bg.jpg")
	if bgt != null:
		var bg := TextureRect.new()
		bg.texture = bgt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tal_view.add_child(bg)
	else:
		var sky := Control.new()
		sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.draw.connect(func():
			var r := Rect2(Vector2.ZERO, sky.size)
			sky.draw_rect(r, Color("#0b1424"))
			for i in 10:
				sky.draw_circle(sky.size * Vector2(0.33, 0.5), sky.size.y * (0.75 - i * 0.07), Color(0.18, 0.36, 0.6, 0.05))
			var rng := RandomNumberGenerator.new()
			rng.seed = 96
			for i in 220:
				var p := Vector2(rng.randf() * sky.size.x, rng.randf() * sky.size.y)
				var b := rng.randf()
				sky.draw_circle(p, 0.6 + b * 1.1, Color(0.8, 0.88, 1.0, 0.25 + b * 0.6)))
		tal_view.add_child(sky)
	# the tree
	var map := TALENT_MAP.new()
	map.cmdr = id
	if tal_sel == "" or Cmdrs.talent(tal_sel).is_empty():
		tal_sel = String(Cmdrs.TALENTS[0]["id"])
	map.sel = tal_sel
	map.zoom = keep_zoom
	map.pan = keep_pan
	map.anchor_right = 0.64
	map.anchor_bottom = 1.0
	map.offset_top = 44
	map.picked.connect(func(tid: String):
		tal_sel = tid
		_talents(id))
	tal_view.add_child(map)
	tal_map = map
	var hint := _lbl("Pinch or scroll to zoom, drag to move", 12, Color(0.75, 0.82, 0.95, 0.7), false)
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 14
	hint.offset_top = -24
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tal_view.add_child(hint)
	# right side: the commander, standing behind the card
	var art := rig_of(id)
	if Char3D.for_commander(art) != "":
		var st := LOBBY_STAGE.new()
		st.rig_id = art
		st.page = "tree"
		st.anchor_left = 0.66
		st.anchor_right = 1.0
		st.anchor_bottom = 1.0
		st.offset_top = 70
		st.feet_y = 0.97
		st.modulate = Color(1, 1, 1, 0.9)
		tal_view.add_child(st)
	# top bar: back + title on the left, points + reset + pages on the right
	var back := _btn("Back", _close_talents, "alt")
	back.position = Vector2(10, 8)
	back.custom_minimum_size = Vector2(80, 30)
	tal_view.add_child(back)
	var title := _lbl("Talents", 22, GOLD)
	title.position = Vector2(100, 8)
	tal_view.add_child(title)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.alignment = BoxContainer.ALIGNMENT_END
	top.anchor_left = 0.5
	top.anchor_right = 1.0
	top.offset_top = 8
	top.offset_right = -10
	var pts := _lbl("Talent Points: %d" % Cmdrs.tal_free(id), 17, GOLD)
	pts.add_theme_stylebox_override("normal", _box(Color(0.05, 0.07, 0.12, 0.85), Color(0.5, 0.6, 0.8, 0.5), 6, 1))
	top.add_child(pts)
	var rs_t := "Reset (free)" if Cmdrs.tal_reset_free(id) else "Reset (book x%d)" % Cmdrs.reset_books()
	var rs := _btn(rs_t, func():
		if Cmdrs.tal_reset(id):
			Data.save_game()
			refresh()
			_talents(id)
			_say("Talents reset")
		else:
			_say("Nothing to reset" if Cmdrs.tal_spent(id) == 0 else "Need a Skill Reset Book"), "alt")
	rs.custom_minimum_size = Vector2(0, 30)
	top.add_child(rs)
	for pg in Cmdrs.TAL_PAGES:
		var pb := _btn("%d" % (pg + 1), func():
			Cmdrs.set_tal_page(id, pg)
			Data.save_game()
			refresh()
			_talents(id), "gold" if Cmdrs.tal_page(id) == pg else "alt")
		pb.custom_minimum_size = Vector2(34, 30)
		pb.tooltip_text = "Save page %d" % (pg + 1)
		top.add_child(pb)
	tal_view.add_child(top)
	# the chosen talent's card, bottom right over the commander
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", _box(Color(0.05, 0.06, 0.1, 0.9), GOLD, 10, 2))
	cp.anchor_left = 0.64
	cp.anchor_right = 1.0
	cp.anchor_top = 1.0
	cp.anchor_bottom = 1.0
	cp.offset_left = 8
	cp.offset_right = -10
	cp.offset_top = -236
	cp.offset_bottom = -10
	tal_view.add_child(cp)
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 4)
	cp.add_child(card)
	_tal_card(card, id, tal_sel)

func _tal_card(v: VBoxContainer, id: String, tid: String) -> void:
	var t := Cmdrs.talent(tid)
	var lv := Cmdrs.tal_lvl(id, tid)
	var mx := int(t["max"])
	var h := HBoxContainer.new()
	var nm := _lbl(Cmdrs.tal_name(tid), 17, GOLD)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD
	h.add_child(nm)
	h.add_child(_lbl("%d/%d" % [lv, mx], 16, INK))
	v.add_child(h)
	_text(v, "Buff", INK, 14)
	_text(v, Cmdrs.tal_text(tid, maxi(lv, 1)), DIM, 13)
	if lv > 0 and lv < mx:
		_text(v, "Next Level:", INK, 14)
		_text(v, Cmdrs.tal_text(tid, lv + 1), DIM, 13)
	if lv >= mx:
		_text(v, "Max level", GOLD, 13)
		return
	var need := Cmdrs.tal_need(tid)
	if not Cmdrs.tal_open(id, tid):
		var bn := ""
		for b in Cmdrs.TAL_BRANCHES:
			if String(b["id"]) == String(t["b"]):
				bn = String(b["n"])
		_text(v, "Spend %d points in %s to open (%d now)." % [need, bn, Cmdrs.tal_spent(id, String(t["b"]))], Color("#e07a5a"), 12)
	_text(v, "Talent Cost: 1   Talent Points: %d" % Cmdrs.tal_free(id), INK if Cmdrs.tal_free(id) > 0 else Color("#e07a5a"), 12)
	var up := _btn("Upgrade", func():
		if Cmdrs.tal_up(id, tid):
			Data.save_game()
			refresh()
			_talents(id)
		else:
			_say("No talent points left" if Cmdrs.tal_free(id) <= 0 else "Locked"), "upgrade" if Cmdrs.tal_open(id, tid) and Cmdrs.tal_free(id) > 0 else "alt")
	v.add_child(up)

# ---------------- side panels ----------------
func _close_side() -> void:
	if side != null and is_instance_valid(side):
		side.queue_free()
	side = null

## A panel over the centre, between the list and the details.
func _side(title: String) -> VBoxContainer:
	_close_side()
	side = PanelContainer.new()
	var pad := StyleBoxEmpty.new()
	pad.set_content_margin_all(24)
	side.add_theme_stylebox_override("panel", pad)
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	_skin(side, "pg_right.png", 0.4, [150, 150, 150, 150])
	side.size = Vector2(340, 150)
	add_child(side)
	side.resized.connect(_place_side)
	_place_side()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	side.add_child(v)
	var top := HBoxContainer.new()
	var t := _lbl(title, 20, GOLD, false)
	if font_s != null:
		t.add_theme_font_override("font", font_s)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	top.add_child(t)
	var x := _btn("X", _close_side, "red")  # Yahya, Dec 19: close / cancel is red
	x.custom_minimum_size = Vector2(56, 34)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(x)
	v.add_child(top)
	return v

func _place_side() -> void:
	# a wide panel (the XP books) is drawn a little smaller, so it stays off the lists
	var s := gc.scale.x * minf(1.0, 420.0 / maxf(side.size.x, 1.0))
	side.scale = Vector2(s, s)
	side.position = gc.position + Vector2(MID_X, 96) * gc.scale.x - Vector2(side.size.x * 0.5 * s, 0)

## The UPGRADE button: his level (XP books) and his stars (statues).
func _up_panel(id: String) -> void:
	var v := _side("Upgrade %s" % cmdr_name(id))
	var c := Cmdrs.get_c(id)
	var top := int(c["lvl"]) >= Cmdrs.MAX_LVL
	var need := Cmdrs.xp_need(int(c["lvl"]))
	_text(v, "Level %d / %d" % [int(c["lvl"]), Cmdrs.MAX_LVL], INK, 16)
	var h := Control.new()
	h.custom_minimum_size = Vector2(0, 28)
	v.add_child(h)
	_bar(h, Rect2(0, 0, 292, 28), 1.0 if top else float(c["xp"]) / float(need), "MAX" if top else "%s / %s XP" % [_num(int(c["xp"])), _num(need)], 14)
	if not top:
		v.add_child(_btn("Use XP books", func(): _books_panel(id), "grn"))
	var cost := Cmdrs.star_cost(id)
	v.add_child(_stars(int(c["st"]), 30))
	if cost <= 0:
		_text(v, "All stars reached", GOLD)
		return
	var h2 := Control.new()
	h2.custom_minimum_size = Vector2(0, 28)
	v.add_child(h2)
	_bar(h2, Rect2(0, 0, 292, 28), float(Cmdrs.shards(id)) / float(cost), "%d / %d statues" % [Cmdrs.shards(id), cost], 14)
	v.add_child(_btn("Star up", func():
		_star_up(id)
		_up_panel(id), "upgrade" if Cmdrs.can_star(id) else "alt"))

func _text(v: VBoxContainer, t: String, col := INK, size := 14) -> void:
	var l := _lbl(t, size, col, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 200
	v.add_child(l)

func _shop_move(id: String, m: Dictionary) -> Control:
	var mid := String(m["id"])
	var cell := _round(_tex("res://assets/art/moves/%s.png" % mid), "pg_ring.png", 50.0, true, Moves.equipped().has(mid), str(Moves.rank(mid)), String(m["n"]))
	_tap(cell, func(): _shop_panel(id, m))
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	return cell

func _shop_panel(id: String, m: Dictionary) -> void:
	var mid := String(m["id"])
	var v := _side(String(m["n"]))
	_text(v, "Store move · Active · battle button", GOLD)
	_text(v, Moves.desc(mid), DIM, 12)
	_text(v, "Level %d / %d" % [Moves.rank(mid), Moves.MAX_RANK])
	var cost := Moves.shop_rank_cost(mid)
	if cost > 0:
		v.add_child(_btn("Upgrade (%d heads)" % cost, func():
			if Moves.can_learn(mid):
				Moves.learn(mid)
				refresh()
				_shop_panel(id, m)
			else:
				_say("Need %d gold heads (you have %d)" % [cost, Cmdrs.heads()]), "upgrade"))
	var eq := Moves.equipped()
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	for b in 2:
		var here: bool = eq[b] == mid
		bh.add_child(_btn(("On button %d" % (b + 1)) if here else ("Button %d" % (b + 1)), func():
			Moves.equip(mid, b)
			refresh()
			_shop_panel(id, m), "grn" if here else "alt"))
	v.add_child(bh)

## One passive circle: its icon, its ring, a padlock with the level it opens at.
func _passive(id: String, i: int, d: float, big: bool) -> Control:
	var open := Passives.is_open(id, i)
	var cell := _round(Passives.tex(id, i), "pg_ring_s.png", d, open, false,
		str(Passives.rank(id, i)) if open else "Lv%d" % int(Passives.PAS_LVL[i]), Passives.pname(id, i) if big else "")
	cell.tooltip_text = Passives.pname(id, i)
	_tap(cell, func(): _open_skill(big, func(): _pas_panel(id, i)))
	if big:
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
	return cell

func _pas_panel(id: String, i: int) -> void:
	var v := _side(Passives.pname(id, i))
	_text(v, "Passive · %s · works by itself" % Passives.BRANCH[i], Color(Passives.BRANCH_C[i]))
	if not Passives.is_open(id, i):
		_text(v, Passives.desc(id, i, 1), DIM)
		_text(v, "Locked. Opens at commander level %d." % int(Passives.PAS_LVL[i]), Color("#e07a5a"))
		return
	var r := Passives.rank(id, i)
	_text(v, "Level %d / %d" % [r, Cmdrs.MAX_RANK])
	_text(v, Passives.desc(id, i), INK)
	if r < Cmdrs.MAX_RANK:
		_text(v, "Next level: " + Passives.desc(id, i, r + 1), DIM, 12)
		var cost := Passives.cost(id, i)
		v.add_child(_btn("Upgrade (%d heads)" % cost, func():
			if Passives.rank_up(id, i):
				Data.save_game()
				refresh()
				_pas_panel(id, i)
			else:
				_say("Need %d gold heads (you have %d)" % [cost, Cmdrs.heads()]), "upgrade"))
	if id != Cmdrs.main_id():
		_text(v, "Lead with this commander to use it in battle.", DIM, 12)
	_text(v, "Gold heads: %d" % Cmdrs.heads(), DIM, 12)

func _skill_name(id: String, i: int) -> String:
	var mv := Cmdrs.move_at(id, i)
	return String(mv["n"]) if not mv.is_empty() else String(SKILL_NAMES[i])

func _skill_panel(id: String, i: int) -> void:
	var v := _side(_skill_name(id, i))
	var mv := Cmdrs.move_at(id, i)
	var act := Cmdrs.is_active(i)
	_text(v, ("Special" if i == 0 else ("Active · battle button" if act else "Passive")), GOLD if act else Color("#9ccaf2"))
	if mv.is_empty():
		_text(v, SKILL_INFO[i], DIM)
	else:
		_text(v, String(mv["d"]), DIM)
	if not Cmdrs.skill_open(id, i):
		var need := 0
		for st in Cmdrs.MAX_STARS + 1:
			if int(Cmdrs.STAR_SKILLS[st]) > i:
				need = st
				break
		_text(v, "Locked. Opens at %d stars." % need, Color("#e07a5a"))
		return
	var r := Cmdrs.rank(id, i)
	_text(v, "Level %d / %d" % [r, Cmdrs.MAX_RANK])
	if not mv.is_empty() and id == Cmdrs.main_id():
		_text(v, Moves.desc(String(mv["id"])), INK, 12)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var cost := Cmdrs.rank_cost(id, i)
	if cost > 0:
		var up := _btn("Upgrade (%d heads)" % cost, func():
			if Cmdrs.rank_up(id, i):
				Data.save_game()
				refresh()
				_skill_panel(id, i)
			else:
				_say("Need %d gold heads (you have %d)" % [cost, Cmdrs.heads()]), "upgrade")
		h.add_child(up)
	v.add_child(h)
	# the two battle buttons (only the commander leading the army fights)
	if not mv.is_empty():
		if id != Cmdrs.main_id():
			_text(v, "Lead with this commander to use it in battle.", DIM, 12)
		else:
			var mid := String(mv["id"])
			var eq := Moves.equipped()
			var bh := HBoxContainer.new()
			bh.add_theme_constant_override("separation", 6)
			for b in 2:
				var here: bool = eq[b] == mid
				var bb := _btn(("On button %d" % (b + 1)) if here else ("Button %d" % (b + 1)), func():
					Moves.equip(mid, b)
					refresh()
					_skill_panel(id, i), "grn" if here else "alt")
				bh.add_child(bb)
			v.add_child(bh)
			var names := []
			for e in eq:
				names.append(String(Moves.find(String(e)).get("n", "empty")) if e != "" else "empty")
			_text(v, "Battle buttons: %s / %s" % names, DIM, 12)
	_text(v, "Gold heads: %d" % Cmdrs.heads(), DIM, 12)

func _books_panel(id: String) -> void:
	var v := _side("XP Books")
	_text(v, "XP books come from the Tavern chests.", DIM, 12)
	for bk in ["s", "m", "l"]:
		var b: Dictionary = Cmdrs.BOOKS[bk]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var ic := _tex(TAV + "item_xp_%s.png" % bk)
		if ic != null:
			h.add_child(_pic(ic, Vector2(34, 34)))
		var l := _lbl("%s  +%s XP   x%d" % [String(b["n"]), _num(int(b["xp"])), Cmdrs.book_count(bk)], 14, INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var have := Cmdrs.book_count(bk)
		var use := _btn("Use", func(): _use_books(id, bk, 1), "grn" if have > 0 else "alt")
		use.disabled = have <= 0
		h.add_child(use)
		var all := _btn("All", func(): _use_books(id, bk, Cmdrs.book_count(bk)), "alt")
		all.disabled = have <= 1
		h.add_child(all)
		v.add_child(h)

func _use_books(id: String, bk: String, n: int) -> void:
	var up := Cmdrs.use_books(id, bk, n)
	Data.save_game()
	refresh()
	_books_panel(id)
	if up > 0:
		_say("Level up! Lv %d" % int(Cmdrs.get_c(id)["lvl"]))

func _gear_panel(id: String, slot: String) -> void:
	var g := {}
	for x in Cmdrs.GEAR:
		if String(x["id"]) == slot:
			g = x
	var gd := Cmdrs.gear(id, slot)
	var v := _side("%s  +%d" % [String(g["n"]), int(gd["lvl"])])
	var stats := Cmdrs.gear_stats(id, slot)
	var parts := []
	for k in stats:
		parts.append("%s +%s" % [String(k).capitalize(), str(snappedf(float(stats[k]), 0.1))])
	_text(v, ", ".join(PackedStringArray(parts)))
	if int(gd["awk"]) > 0:
		_text(v, "Awakened %d / %d" % [int(gd["awk"]), Cmdrs.AWAKE_MAX], Color("#ffcf5a"))
	# upgrade
	var uc := Cmdrs.upgrade_cost(id, slot)
	if uc > 0:
		v.add_child(_btn("Upgrade (%s gold)" % _num(uc), func(): _gear_do(id, slot, Cmdrs.upgrade(id, slot), "Not enough gold"), "upgrade"))
	else:
		_text(v, "Max upgrade", GOLD)
	# refine / awaken / customize need 30 blueprints of this piece
	var bpn := Cmdrs.bp(slot)
	if Cmdrs.GEAR_STAT.has(slot) and not slot in ["relic", "book"]:
		_text(v, "Blueprints %d / %d" % [bpn, Cmdrs.BP_OPEN], INK if bpn >= Cmdrs.BP_OPEN else DIM, 13)
	if not Cmdrs.gear_open(slot):
		_text(v, "Collect %d blueprints to open Refine and Awakening.\nBlueprints come from the Legendary chest, events and the map." % Cmdrs.BP_OPEN, DIM, 12)
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(_btn("Refine (%s)" % _num(Cmdrs.REFINE_GOLD), func(): _gear_do(id, slot, Cmdrs.refine(id, slot), "Not enough gold"), "alt"))
	var tier := Cmdrs.awake_tier(id, slot)
	if tier != "":
		var ag := int(Cmdrs.AWAKE_GOLD[int(gd["awk"])])
		h.add_child(_btn("Awaken", func(): _gear_do(id, slot, Cmdrs.awaken(id, slot), "Need %d %s stones + %s gold" % [Cmdrs.AWAKE_STONES, tier, _num(ag)]), "gold"))
	v.add_child(h)
	if tier != "":
		_text(v, "Awakening: %d %s stones (have %d) + %s gold" % [Cmdrs.AWAKE_STONES, tier.capitalize(), int(Cmdrs.res().get(tier, 0)), _num(int(Cmdrs.AWAKE_GOLD[int(gd["awk"])]))], DIM, 12)
	_text(v, "Customize: choose the refine stat (%s gold + %d blueprints)" % [_num(Cmdrs.CUSTOM_GOLD), Cmdrs.CUSTOM_BP], DIM, 12)
	var cs := HFlowContainer.new()
	cs.add_theme_constant_override("h_separation", 4)
	for k in Cmdrs.REFINE_STATS:
		var b := _btn(String(k).capitalize(), func(): _gear_do(id, slot, Cmdrs.customize(id, slot, k), "Need %s gold + %d blueprints" % [_num(Cmdrs.CUSTOM_GOLD), Cmdrs.CUSTOM_BP]), "grn" if String(gd["cus"]) == k else "alt")
		b.custom_minimum_size = Vector2(60, 28)
		cs.add_child(b)
	v.add_child(cs)

func _gear_do(id: String, slot: String, ok: bool, why: String) -> void:
	if not ok:
		_say(why)
		return
	Data.save_game()
	refresh()
	_gear_panel(id, slot)

func _star_up(id: String) -> void:
	var was := Cmdrs.owned(id)
	if Cmdrs.star_up(id):
		Data.save_game()
		_say(("%s unlocked!" % cmdr_name(id)) if not was else "Star up!")
		refresh()
	else:
		_say("Need %d statues" % Cmdrs.star_cost(id))

## Lead the army with another owned commander of the same class (the hero's weapons stay).
func _lead(id: String) -> void:
	if not Cmdrs.owned(id) or id.begins_with("cls:"):
		return
	Data.S["cmdr"] = id
	Data.save_game()
	_say("%s leads your army" % cmdr_name(id))
	refresh()
