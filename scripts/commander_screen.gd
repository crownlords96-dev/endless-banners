extends Control
## The Commander page (Yahya's refs, Dec 16 + Dec 18): full screen. Left: the
## commanders of the player's civilization (portrait, level, stars; locked ones
## show their statue count x/10). Centre: the chosen commander on the podium.
## Right: name, 6 stars + star up, level bar + XP books, power, 8 gear slots
## (2 rows of 4) and 7 skills (special first). Tapping a slot or a skill opens
## its panel beside the list. Logic: scripts/commanders.gd (Cmdrs).
## Art (Yahya's Gemini, prompts crown96-commanders/COMMANDER_PAGE_GEMINI_PROMPTS.md):
## assets/art/commanders/ bg.jpg, card_<0-4>.png, slot_<slot>.png, skill_active.png,
## skill_passive.png, skill_special.png, skill_lock.png, skill_badge.png, xp_frame.png, xp_fill.png,
## btn_plus.png, btn_up.png, btn_up_off.png, btn_skills(_pressed).png, btn_gear.png,
## btn_plus.png, btn_up.png, icon_<cmdr>_<slot>.png, skill_<cmdr>_<0-6>.png.
## Missing art falls back to drawn frames; gear icons are cut from the commander's rig.

signal closed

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
var sel := ""                    # the commander shown
var list_box: GridContainer
var stage: Control
var right: VBoxContainer
var side: PanelContainer = null  # skill / gear / books panel
var toast: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf") if ResourceLoader.exists("res://assets/fonts/alegreya_sans_medium.ttf") else null
	font_b = load("res://assets/fonts/cinzel_bold.tres") if ResourceLoader.exists("res://assets/fonts/cinzel_bold.tres") else null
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
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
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
## bg.jpg: the podium's top centre (fraction of the picture), zoom and vertical shift
const BG_PODIUM := Vector2(0.5, 0.735)
const BG_ZOOM := 1.13
const BG_OY := -40.0
const STAGE_CX := 0.435
var pod_x := -1.0   # the podium's centre on screen, -1 = no hall picture
func _build() -> void:
	var bgt := _tex(ART + "bg.jpg")
	var hall := bgt != null
	if bgt == null:
		bgt = _tex("res://assets/art/civs/city_%s.jpg" % String(Data.S.get("civ", "arabia")))
	var bg := TextureRect.new()
	bg.texture = bgt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hall:
		# Yahya's hall has its own round podium: zoom the picture a little and slide it
		# so the podium sits under the commander (the stage is left of the screen centre)
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		var scr := Vector2(960, 540)
		var bs := scr * BG_ZOOM
		var pod := BG_PODIUM * bs
		var ox := clampf(scr.x * STAGE_CX - pod.x, scr.x - bs.x, 0.0)
		bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		bg.position = Vector2(ox, BG_OY)
		pod_x = ox + pod.x
		bg.size = bs
		bg.custom_minimum_size = bs
	add_child(bg)
	if not ResourceLoader.exists(ART + "bg.jpg"):
		var dim := ColorRect.new()
		dim.color = Color(0.07, 0.04, 0.02, 0.45)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
	# centre: the commander on the podium
	stage = Control.new()
	stage.anchor_left = STAGE_CX - 0.165
	stage.anchor_right = STAGE_CX + 0.165
	if pod_x >= 0.0:
		# centred on the hall's podium wherever the picture put it (a wide screen
		# moved the stage off it: Yahya, Dec 21)
		stage.anchor_left = 0.0
		stage.anchor_right = 0.0
		stage.offset_left = pod_x - 158.0
		stage.offset_right = pod_x + 158.0
	stage.anchor_bottom = 1.0
	stage.offset_top = 50
	stage.offset_bottom = -8
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	# left: commander list
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _box(Color(0.08, 0.05, 0.03, 0.78), Color("#8a6a3a"), 10))
	lp.anchor_bottom = 1.0
	lp.offset_left = 10
	lp.offset_top = 58
	lp.offset_right = 10 + 196
	lp.offset_bottom = -10
	add_child(lp)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(sc)
	list_box = GridContainer.new()
	list_box.columns = 2
	list_box.add_theme_constant_override("h_separation", 18)
	list_box.add_theme_constant_override("v_separation", 14)
	sc.add_child(list_box)
	# right: details
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", _box(Color(0.08, 0.05, 0.03, 0.72), Color("#8a6a3a"), 10))
	rp.anchor_left = 0.6
	rp.anchor_right = 1.0
	rp.anchor_bottom = 1.0
	rp.offset_left = 6
	rp.offset_right = -10
	rp.offset_top = 10
	rp.offset_bottom = -10
	add_child(rp)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(rs)
	right = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	rs.add_child(right)
	# top bar: back + title
	var back := _btn("Back", func(): closed.emit(), "alt")
	back.name = "Back"
	back.position = Vector2(12, 10)
	back.custom_minimum_size = Vector2(100, 40)
	add_child(back)
	var title := _lbl("Commanders", 26, GOLD)
	title.position = Vector2(124, 14)
	add_child(title)
	toast = _lbl("", 18, GOLD)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -220
	toast.offset_right = 220
	toast.offset_top = -50
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	add_child(toast)

func refresh() -> void:
	_fill_list()
	_fill_stage()
	_fill_right()

# ---------------- left list ----------------
func _fill_list() -> void:
	for c in list_box.get_children():
		c.queue_free()
	for id in ids():
		list_box.add_child(_card(id))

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

## Hexagon points (pointy top) inside a w x h box.
static func _hex(w: float, h: float, inset := 0.0) -> PackedVector2Array:
	var c := Vector2(w, h) * 0.5
	var rx := w * 0.5 - inset
	var ry := h * 0.5 - inset
	var pts := PackedVector2Array()
	for i in 6:
		var a := -PI / 2.0 + TAU * i / 6.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

## Yahya, Dec 18: the list cards are HEXAGONS (portrait clipped to the hexagon,
## level + stars on a plate under its bottom point). Frame art card_<0-4>.png
## (0 common .. 3 legendary, 4 selected) is drawn over the portrait when present.
const CARD_W := 78.0
const CARD_H := 103.0
## card_<n>.png canvas around the hexagon (wings/glow room), in hexagon widths/heights,
## and the little name plate inside the frame's bottom (fractions of the hexagon).
const CARD_PAD := [0.1463, 0.0926, 0.1463, 0.037]
const CARD_PLATE := Rect2(0.3, 0.79, 0.4, 0.09)

func _card(id: String) -> Control:
	var owned := Cmdrs.owned(id)
	var c := Cmdrs.get_c(id)
	var rar := clampi(int(c["st"]) - 1, 0, 3)
	var on_sel := id == sel
	var ft := _tex(ART + "card_%d.png" % (4 if on_sel else rar))
	var cols := [Color("#8a867e"), Color("#4f8fd6"), Color("#a463d8"), Color("#e0a83a"), Color("#ffd54a")]
	var edge: Color = cols[4] if on_sel else cols[rar]
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", -6)
	var ch := CARD_H if ft != null else 88.0
	var hexbox := Control.new()
	hexbox.custom_minimum_size = Vector2(CARD_W, ch)
	hexbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hexbox)
	# the portrait, clipped to the inner hexagon
	var mask := Control.new()
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.draw.connect(func(): mask.draw_colored_polygon(_hex(CARD_W, ch, 7.0 if ft != null else 4.0), Color("#2a1d12")))
	hexbox.add_child(mask)
	var p := _portrait(id, Vector2(CARD_W, ch), true)
	if not owned:
		p.modulate = LOCKED
	mask.add_child(p)
	# the frame: Yahya's art, else a drawn hexagon border
	var fr := Control.new()
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.draw.connect(func():
		if ft != null:
			var pl := Vector2(CARD_PAD[0] * CARD_W, CARD_PAD[1] * ch)
			var full := Vector2(CARD_W * (1.0 + CARD_PAD[0] + CARD_PAD[2]), ch * (1.0 + CARD_PAD[1] + CARD_PAD[3]))
			fr.draw_texture_rect(ft, Rect2(-pl, full), false)
			return
		var pts := _hex(CARD_W, ch, 2.0)
		pts.append(pts[0])
		if on_sel:
			fr.draw_polyline(pts, Color(1, 0.85, 0.3, 0.35), 7.0, true)
		fr.draw_polyline(pts, edge.darkened(0.45), 4.5, true)
		fr.draw_polyline(pts, edge, 2.5, true))
	hexbox.add_child(fr)
	var low := _lbl(("Lv %d" % int(c["lvl"])) if owned else "%d/%d" % [Cmdrs.shards(id), Cmdrs.STAR_SHARDS[0]], 12, INK if owned else DIM)
	low.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ft != null:
		# the frame art has its own name plate: level on it, stars under the bottom point
		low.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		low.add_theme_font_size_override("font_size", 11)
		low.add_theme_constant_override("outline_size", 3)
		low.add_theme_color_override("font_outline_color", Color.BLACK)
		low.position = Vector2(0, (CARD_PLATE.position.y - 0.02) * ch)
		low.size = Vector2(CARD_W, CARD_PLATE.size.y * ch + 4)
		hexbox.add_child(low)
		card.add_theme_constant_override("separation", 1)
		var stw := _stars(int(c["st"]), 9)
		stw.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(stw)
		_tap(card, func():
			sel = id
			_close_side()
			_close_talents()
			refresh())
		return card
	# plate under the bottom point: level (or statues) + stars
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", _box(Color(0.1, 0.07, 0.05, 0.92), edge.darkened(0.2), 5, 1))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", -2)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(low)
	pv.add_child(_stars(int(c["st"]), 9))
	plate.add_child(pv)
	card.add_child(plate)
	_tap(card, func():
		sel = id
		_close_side()
		_close_talents()
		refresh())
	return card

func _stars(n: int, sz: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 1)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var on := _tex(TAV + "star.png")
	var off := _tex(TAV + "star_empty.png")
	for i in Cmdrs.MAX_STARS:
		if on != null:
			var s := _pic(on if i < n else off, Vector2(sz, sz))
			if i >= n and off == null:
				s.modulate = Color(0.2, 0.2, 0.2)
			h.add_child(s)
		else:
			h.add_child(_lbl("★" if i < n else "☆", sz + 2, GOLD if i < n else Color("#55504a")))
	return h

# ---------------- centre ----------------
func _fill_stage() -> void:
	for c in stage.get_children():
		c.queue_free()
	var art := rig_of(sel)
	if Char3D.for_commander(art) != "":
		var st := LOBBY_STAGE.new()
		st.rig_id = art
		st.page = "skills"
		var pp := "res://assets/art/civs/platform_%s.png" % String(Data.S.get("civ", "arabia"))
		if ResourceLoader.exists(ART + "bg.jpg"):
			# stand on the hall's podium: its top centre on screen, in stage coordinates
			var feet := BG_OY + BG_PODIUM.y * 540.0 * BG_ZOOM
			st.feet_y = (feet - stage.position.y) / maxf(stage.size.y, 1.0) if stage.size.y > 0.0 else (feet - 50.0) / 482.0
		elif ResourceLoader.exists(pp):
			st.platform = load(pp)
		st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not Cmdrs.owned(sel):
			st.modulate = LOCKED
		stage.add_child(st)
	else:
		# no 3D model yet (the 2D characters are gone, Yahya Dec 21): his card picture
		var ct: Texture2D = Look.card_art(art)
		if ct != null:
			var tr := TextureRect.new()
			tr.texture = ct
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			tr.offset_left = -110
			tr.offset_right = 110
			tr.offset_top = -170
			tr.offset_bottom = 130
			stage.add_child(tr)
		var soon := _lbl("3D model coming", 14, INK)
		soon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		soon.offset_left = -150
		soon.offset_right = 150
		soon.offset_top = -52
		soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stage.add_child(soon)
	var pw := _lbl("Commander Power  %s" % _num(Cmdrs.power(sel)), 18, INK)
	pw.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pw.offset_left = -150
	pw.offset_right = 150
	pw.offset_top = -30
	pw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(pw)

static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------- right panel ----------------
func _fill_right() -> void:
	for c in right.get_children():
		c.queue_free()
	var id := sel
	var c := Cmdrs.get_c(id)
	var owned := Cmdrs.owned(id)
	var cls := cmdr_cls(id)
	var sub := _lbl(String(Data.CL[cls]["n"]) if Data.CL.has(cls) else "", 14, DIM, false)
	right.add_child(sub)
	var nm := _lbl(cmdr_name(id), 28 if cmdr_name(id).length() < 18 else 22, GOLD)
	right.add_child(nm)
	# a commander with a secret: once it is out, his owner chooses between his two looks
	if owned and not BattlePass.real(id).is_empty():
		var on := BattlePass.masked(id)
		var mb := _btn(("Take the mask off" if on else "Wear the mask") if BattlePass.secret(id) == "mask" else ("Wear the crown" if on else "Let the hair grow"), func():
			BattlePass.wear_old(id, not on)
			Data.save_game()
			Sfx.play("plate_click")
			refresh(), "alt")
		mb.custom_minimum_size = Vector2(150, 30)
		mb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		right.add_child(mb)
	# stars + star up (or unlock)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 6)
	sr.add_child(_stars(int(c["st"]), 18))
	var cost := Cmdrs.star_cost(id)
	if cost > 0:
		var can := Cmdrs.can_star(id)
		var upi: TextureButton = _tbtn("btn_up.png" if can else "btn_up_off.png", "", func(): _star_up(id), 30) if owned else null
		if upi:
			upi.tooltip_text = "Star up"
			sr.add_child(upi)
		else:
			var up := _btn("Unlock" if not owned else "Star up", func(): _star_up(id), "gold" if can else "alt")
			up.custom_minimum_size = Vector2(96, 32)
			sr.add_child(up)
	right.add_child(sr)
	if cost > 0:
		right.add_child(_lbl("Statues %d / %d" % [Cmdrs.shards(id), cost], 13, INK if Cmdrs.can_star(id) else DIM, false))
	if not owned:
		right.add_child(_lbl("Collect %d statues of this commander to unlock.\nStatues come from the Tavern chests." % Cmdrs.STAR_SHARDS[0], 13, DIM, false))
		return
	# level + XP bar + books
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 6)
	lr.add_child(_lbl("Level %d/%d" % [int(c["lvl"]), Cmdrs.MAX_LVL], 17, INK))
	right.add_child(lr)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 6)
	br.add_child(_xp_bar(id))
	var plus: BaseButton = _tbtn("btn_plus.png", "", func(): _books_panel(id), 30)
	if plus == null:
		plus = _btn("+", func(): _books_panel(id), "grn")
		plus.custom_minimum_size = Vector2(36, 28)
	plus.disabled = int(c["lvl"]) >= Cmdrs.MAX_LVL
	if plus.disabled:
		plus.modulate = Color(0.5, 0.5, 0.5)
	br.add_child(plus)
	right.add_child(br)
	if id == Cmdrs.main_id():
		right.add_child(_lbl("Leading your army", 13, Color("#9be07a"), false))
	elif cls == String(Data.S.get("cls", "")):
		var lead := _btn("Lead", func(): _lead(id), "grn")
		lead.custom_minimum_size = Vector2(90, 30)
		right.add_child(lead)
	# gear: 2 rows of 4
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 6)
	var gi := _tex(ART + "btn_gear.png")
	if gi:
		eh.add_child(_pic(gi, Vector2(26, 26)))
	eh.add_child(_lbl("Equipment", 17, GOLD))
	right.add_child(eh)
	var gg := GridContainer.new()
	gg.columns = 4
	gg.add_theme_constant_override("h_separation", 6)
	gg.add_theme_constant_override("v_separation", 6)
	for g in Cmdrs.GEAR:
		gg.add_child(_slot(id, g))
	right.add_child(gg)
	# skills: 7 circles, the special one first (no title row: the page is short)
	var sk := HFlowContainer.new()
	sk.add_theme_constant_override("h_separation", 5)
	sk.add_theme_constant_override("v_separation", 5)
	for i in Cmdrs.SKILLS:
		sk.add_child(_skill(id, i))
	# store moves the player bought: extra circles, also for the battle buttons
	if id == Cmdrs.main_id():
		for m in Moves.shop_for(String(Data.S["cls"])):
			if Moves.owns(String(m["id"])):
				sk.add_child(_shop_move(id, m))
	right.add_child(sk)
	# the 3 passives (scripts/passives.gd): attack, defense, tactic; open by commander level.
	# The talent tree button sits at the end of this row.
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 6)
	var pl := _lbl("Passives", 15, Color("#9ccaf2"), false)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(pl)
	for i in Passives.SLOTS:
		ph.add_child(_passive(id, i))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(gap)
	var free := Cmdrs.tal_free(id)
	var tm := _tbtn("btn_skills.png", "btn_skills_pressed.png", func(): _talents(id), 40)
	if tm:
		var tl := _lbl("Talents", 14, Color("#9be07a") if free > 0 else INK, false)
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(tl)
		if free > 0:
			var nb := _lbl(str(free), 12, Color.WHITE)
			nb.add_theme_stylebox_override("normal", _box(Color("#c0392b"), Color("#ffd27a"), 8, 1))
			nb.position = Vector2(26, -4)
			tm.add_child(nb)
		tm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(tm)
	else:
		var tb := _btn("Talents" + (" (%d)" % free if free > 0 else ""), func(): _talents(id), "grn" if free > 0 else "alt")
		tb.custom_minimum_size = Vector2(96, 30)
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(tb)
	right.add_child(ph)

## xp_frame.png measurements (fractions of the picture): caps for the 3-slice and the dark hole.
## Hole: x from 3.3% of the width in from the left, 4.2% in from the right; y 38%..75% of the height.
const XP_LCAP := 0.16
const XP_RCAP := 0.07
const XP_HOLE := Rect2(0.033, 0.38, 0.042, 0.37)

func _xp_bar(id: String) -> Control:
	var c := Cmdrs.get_c(id)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 34 if _tex(ART + "xp_frame.png") else 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need := Cmdrs.xp_need(int(c["lvl"]))
	var k := 1.0 if int(c["lvl"]) >= Cmdrs.MAX_LVL else clampf(float(c["xp"]) / float(need), 0.0, 1.0)
	var fr := _tex(ART + "xp_frame.png")
	var fi := _tex(ART + "xp_fill.png")
	bar.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bar.size)
		var inner := r.grow(-4)
		if fr != null:
			# 3-slice: the crowned left cap and the right cap keep their shape, the middle stretches
			var tw := float(fr.get_width())
			var th := float(fr.get_height())
			var s := r.size.y / th
			var lc := XP_LCAP * tw
			var rc := XP_RCAP * tw
			bar.draw_texture_rect_region(fr, Rect2(0, 0, lc * s, r.size.y), Rect2(0, 0, lc, th))
			bar.draw_texture_rect_region(fr, Rect2(lc * s, 0, r.size.x - (lc + rc) * s, r.size.y), Rect2(lc, 0, tw - lc - rc, th))
			bar.draw_texture_rect_region(fr, Rect2(r.size.x - rc * s, 0, rc * s, r.size.y), Rect2(tw - rc, 0, rc, th))
			inner = Rect2(XP_HOLE.position.x * tw * s, XP_HOLE.position.y * r.size.y,
				r.size.x - (XP_HOLE.position.x + XP_HOLE.size.x) * tw * s, XP_HOLE.size.y * r.size.y)
		else:
			bar.draw_rect(r, Color("#1a1210"))
			bar.draw_rect(r, Color("#c98a1e"), false, 2.0)
		inner.size.x *= k
		if fi != null:
			bar.draw_texture_rect_region(fi, inner, Rect2(0, 0, fi.get_width() * k, fi.get_height()))
		else:
			bar.draw_rect(inner, Color("#f2a21e")))
	var t := _lbl("MAX" if int(c["lvl"]) >= Cmdrs.MAX_LVL else "%s / %s" % [_num(int(c["xp"])), _num(need)], 13, INK)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if fr != null:
		t.offset_top = 6
		t.add_theme_constant_override("outline_size", 4)
		t.add_theme_color_override("font_outline_color", Color.BLACK)
	bar.add_child(t)
	return bar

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

func _slot(id: String, g: Dictionary) -> Control:
	var slot := String(g["id"])
	var gd := Cmdrs.gear(id, slot)
	var cell := PanelContainer.new()
	var st := _tex(ART + "slot_%s.png" % slot)
	if st != null:
		cell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		cell.add_theme_stylebox_override("panel", _box(Color("#1d2a3d"), Color("#c9a24a"), 4, 2))
	cell.custom_minimum_size = Vector2(56, 56)
	cell.tooltip_text = String(g["n"])
	var ic := _gear_icon(id, slot)
	var o := Control.new()
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(o)
	if st != null:
		var bgp := _pic(st, Vector2(56, 56))
		bgp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		o.add_child(bgp)
	if ic != null and ic != st:
		var pr := _pic(ic, Vector2(40, 40))
		pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pad := 9 if st != null else 4
		pr.offset_left = pad
		pr.offset_top = pad
		pr.offset_right = -pad
		pr.offset_bottom = -pad
		o.add_child(pr)
	elif ic == null:
		var t := _lbl(String(g["n"]).split(" ")[0], 11, DIM, false)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		o.add_child(t)
	if int(gd["lvl"]) > 0:
		var pl := _lbl("+%d" % int(gd["lvl"]), 13, GOLD)
		pl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		pl.offset_left = -28
		pl.offset_top = -18
		o.add_child(pl)
	_tap(cell, func(): _gear_panel(id, slot))
	return cell

func _skill(id: String, i: int) -> Control:
	var open := Cmdrs.skill_open(id, i)
	var on: bool = Cmdrs.equipped(id).has(i)
	var act := Cmdrs.is_active(i)
	var sz := 52.0 if i == 0 else 44.0
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(sz, sz + 14)
	var art := _tex(ART + "skill_%s_%d.png" % [id, i])
	var mv := Cmdrs.move_at(id, i)
	if art == null and not mv.is_empty():
		art = _tex("res://assets/art/moves/%s.png" % String(mv["id"]))
	if not mv.is_empty():
		cell.tooltip_text = String(mv["n"])
	var frame := _tex(ART + ("skill_lock.png" if not open else ("skill_special.png" if i == 0 else ("skill_active.png" if act else "skill_passive.png"))))
	cell.draw.connect(func():
		var c := Vector2(sz * 0.5, sz * 0.5)
		var r := sz * 0.5 - 2.0
		if frame != null and open:
			cell.draw_circle(c, r * 0.8, Color("#1b1712"))
		if art != null and open:
			cell.draw_texture_rect(art, Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), false)
		if frame != null:
			var fs := Vector2(frame.get_size()) * (sz / maxf(frame.get_width(), frame.get_height()))
			cell.draw_texture_rect(frame, Rect2(c - fs * 0.5, fs), false)
		else:
			cell.draw_circle(c, r, Color("#22180f") if open else Color("#2b2b2e"))
			var ring := (Color("#f2b03a") if act else Color("#7fb6e8")) if open else Color("#6d6d72")
			cell.draw_arc(c, r, 0, TAU, 40, ring, 3.0 if on else 1.5, true)
			if not open:
				# padlock
				cell.draw_rect(Rect2(c + Vector2(-7, -2), Vector2(14, 11)), Color("#b9bcc4"))
				cell.draw_arc(c + Vector2(0, -2), 5, PI, TAU, 12, Color("#b9bcc4"), 2.5)
		if on:
			cell.draw_arc(c, r + 1.5, 0, TAU, 40, Color(1, 0.92, 0.5, 0.9), 2.0, true))
	if open and art == null:
		var t := _lbl(("S" if i == 0 else ("A" if act else "P")), 18, GOLD if act else Color("#9ccaf2"))
		t.position = Vector2(sz * 0.5 - 6, sz * 0.5 - 13)
		cell.add_child(t)
	if open:
		var badge := _tex(ART + "skill_badge.png")
		var rk := _lbl("%d" % Cmdrs.rank(id, i), 12, INK)
		if badge != null:
			var bp := _pic(badge, Vector2(18, 18))
			bp.position = Vector2(sz * 0.5 - 9, sz - 6)
			bp.size = Vector2(18, 18)
			cell.add_child(bp)
		# Yahya, Dec 19: the number sits in the MIDDLE of the badge. The label (with its
		# outline) is taller than the 18 px badge, so centre a wider box on the badge centre.
		rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var bc := Vector2(sz * 0.5, sz + 3)
		rk.custom_minimum_size = Vector2(30, 30)
		rk.size = Vector2(30, 30)
		rk.position = bc - Vector2(15, 15)
		cell.add_child(rk)
	_tap(cell, func(): _skill_panel(id, i))
	return cell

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

## A panel over the centre, beside the right list (Yahya: the skill tree beside the skill button).
func _side(title: String) -> VBoxContainer:
	_close_side()
	side = PanelContainer.new()
	side.add_theme_stylebox_override("panel", _box(Color(0.1, 0.07, 0.04, 0.96), GOLD, 10, 3))
	side.anchor_left = 0.27
	side.anchor_right = 0.6
	side.anchor_top = 0.12
	side.offset_left = 6
	side.offset_right = -6
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	side.add_child(v)
	var top := HBoxContainer.new()
	var t := _lbl(title, 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	top.add_child(t)
	var x := _btn("X", _close_side, "red")  # Yahya, Dec 19: close / cancel is red
	x.custom_minimum_size = Vector2(64, 34)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(x)
	v.add_child(top)
	return v

func _text(v: VBoxContainer, t: String, col := INK, size := 14) -> void:
	var l := _lbl(t, size, col, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 200
	v.add_child(l)

func _shop_move(id: String, m: Dictionary) -> Control:
	var mid := String(m["id"])
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(44, 58)
	cell.tooltip_text = String(m["n"])
	var art := _tex("res://assets/art/moves/%s.png" % mid)
	var frame := _tex(ART + "skill_active.png")
	var on: bool = Moves.equipped().has(mid)
	cell.draw.connect(func():
		var c := Vector2(22, 22)
		cell.draw_circle(c, 16, Color("#1b1712"))
		if art != null:
			cell.draw_texture_rect(art, Rect2(c - Vector2(16, 16), Vector2(32, 32)), false)
		if frame != null:
			cell.draw_texture_rect(frame, Rect2(Vector2(1, 0), Vector2(42, 44)), false)
		else:
			cell.draw_arc(c, 20, 0, TAU, 40, Color("#f2b03a"), 1.5, true)
		if on:
			cell.draw_arc(c, 21.5, 0, TAU, 40, Color(1, 0.92, 0.5, 0.9), 2.0, true))
	var rk := _lbl("%d" % Moves.rank(mid), 12, INK)
	rk.position = Vector2(18, 40)
	cell.add_child(rk)
	_tap(cell, func(): _shop_panel(id, m))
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

## One passive circle: its icon, the passive frame, a lock with the level it opens at.
func _passive(id: String, i: int) -> Control:
	var sz := 40.0
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(sz, sz + 10)
	var open := Passives.is_open(id, i)
	cell.tooltip_text = Passives.pname(id, i)
	var art := Passives.tex(id, i)
	var frame := _tex(ART + ("skill_passive.png" if open else "skill_lock.png"))
	var bc := Color(Passives.BRANCH_C[i])
	cell.draw.connect(func():
		var c := Vector2(sz * 0.5, sz * 0.5)
		var r := sz * 0.5 - 2.0
		cell.draw_circle(c, r * 0.8, Color("#1b1712"))
		if art != null:
			cell.draw_texture_rect(art, Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), false,
				Color.WHITE if open else Color(0.4, 0.4, 0.42))
		if frame != null:
			var fs := Vector2(frame.get_size()) * (sz / maxf(frame.get_width(), frame.get_height()))
			cell.draw_texture_rect(frame, Rect2(c - fs * 0.5, fs), false)
		else:
			cell.draw_arc(c, r, 0, TAU, 40, bc if open else Color("#6d6d72"), 2.0, true))
	var rk := _lbl(("%d" % Passives.rank(id, i)) if open else ("Lv%d" % int(Passives.PAS_LVL[i])), 12 if open else 10, INK)
	rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var badge := _tex(ART + "skill_badge.png")
	if open and badge != null:
		var bp := _pic(badge, Vector2(18, 18))
		bp.position = Vector2(sz * 0.5 - 9, sz - 6)
		bp.size = Vector2(18, 18)
		cell.add_child(bp)
	rk.custom_minimum_size = Vector2(34, 30)
	rk.size = Vector2(34, 30)
	rk.position = Vector2(sz * 0.5, sz + 3) - Vector2(17, 15)
	cell.add_child(rk)
	_tap(cell, func(): _pas_panel(id, i))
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
