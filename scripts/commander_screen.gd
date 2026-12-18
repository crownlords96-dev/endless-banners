extends Control
## The Commander page (Yahya's refs, Dec 16 + Dec 18): full screen. Left: the
## commanders of the player's civilization (portrait, level, stars; locked ones
## show their statue count x/10). Centre: the chosen commander on the podium.
## Right: name, 6 stars + star up, level bar + XP books, power, 8 gear slots
## (2 rows of 4) and 7 skills (special first). Tapping a slot or a skill opens
## its panel beside the list. Logic: scripts/commanders.gd (Cmdrs).
## Art (Yahya's Gemini, prompts crown96-commanders/COMMANDER_PAGE_GEMINI_PROMPTS.md):
## assets/art/commanders/ bg.jpg, card_<0-4>.png, slot_<slot>.png, skill_active.png,
## skill_passive.png, skill_special.png, skill_lock.png, xp_frame.png, xp_fill.png,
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

## Placeholder skill names until each commander's 7 skills come from Yahya.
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
	font = load("res://assets/fonts/pixelify.woff2") if ResourceLoader.exists("res://assets/fonts/pixelify.woff2") else null
	font_b = load("res://assets/fonts/jersey15.ttf") if ResourceLoader.exists("res://assets/fonts/jersey15.ttf") else null
	Cmdrs.ensure_main()
	sel = Cmdrs.main_id()
	_build()
	refresh()

# ---------------- helpers ----------------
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
	toast.text = t
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)

static func cmdr_name(id: String) -> String:
	if id.begins_with("cls:"):
		var k := id.substr(4)
		return String(Data.CL[k]["n"]) if Data.CL.has(k) else k.capitalize()
	return String(RigTweaks.T.get(id, {}).get("_game", {}).get("n", Data.cmdr_name(id)))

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
func _build() -> void:
	var bgt := _tex(ART + "bg.jpg")
	if bgt == null:
		bgt = _tex("res://assets/art/civs/city_%s.jpg" % String(Data.S.get("civ", "arabia")))
	var bg := TextureRect.new()
	bg.texture = bgt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if not ResourceLoader.exists(ART + "bg.jpg"):
		var dim := ColorRect.new()
		dim.color = Color(0.07, 0.04, 0.02, 0.45)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
	# centre: the commander on the podium
	stage = Control.new()
	stage.anchor_left = 0.27
	stage.anchor_right = 0.6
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
	list_box.add_theme_constant_override("h_separation", 8)
	list_box.add_theme_constant_override("v_separation", 8)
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

func _portrait(id: String, sz: Vector2) -> Control:
	var clip := Control.new()
	clip.custom_minimum_size = sz
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := rig_of(id)
	# rig commanders: their own head piece (transparent); classic heroes: the display picture
	var hd0 := _gear_icon(id, "helmet") if not id.begins_with("cls:") else null
	if hd0 != null:
		var ph := _pic(hd0, sz)
		ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip.add_child(ph)
		return clip
	var t: Texture2D = Look.display_art(art)
	if t == null and Look.has_art(art):
		t = Look.unit_art(art)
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

func _card(id: String) -> Control:
	var owned := Cmdrs.owned(id)
	var c := Cmdrs.get_c(id)
	var rar := clampi(int(c["st"]), 0, 4)
	var frame := PanelContainer.new()
	var ft := _tex(ART + "card_%d.png" % (4 if id == sel else rar))
	if ft != null:
		var sb := StyleBoxTexture.new()
		sb.texture = ft
		sb.set_content_margin_all(8)
		frame.add_theme_stylebox_override("panel", sb)
	else:
		var cols := [Color("#7d7a74"), Color("#4f8fd6"), Color("#a463d8"), Color("#e0a83a"), Color("#ffd54a")]
		frame.add_theme_stylebox_override("panel", _box(Color(0.14, 0.1, 0.07, 0.95), cols[4] if id == sel else cols[rar], 6, 3 if id == sel else 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(v)
	var p := _portrait(id, Vector2(72, 70))
	if not owned:
		p.modulate = LOCKED
	v.add_child(p)
	var low := _lbl(("Lv %d" % int(c["lvl"])) if owned else "%d/%d" % [Cmdrs.shards(id), Cmdrs.STAR_SHARDS[0]], 13, INK if owned else DIM)
	low.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(low)
	v.add_child(_stars(int(c["st"]), 10))
	_tap(frame, func():
		sel = id
		_close_side()
		refresh())
	return frame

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
	if Rig.has_rig(art):
		var st := LOBBY_STAGE.new()
		st.rig_id = art
		var pp := "res://assets/art/civs/platform_%s.png" % String(Data.S.get("civ", "arabia"))
		if ResourceLoader.exists(pp):
			st.platform = load(pp)
		st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not Cmdrs.owned(sel):
			st.modulate = LOCKED
		stage.add_child(st)
	else:
		var p := _portrait(sel, Vector2(200, 300))
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		stage.add_child(p)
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
	var nm := _lbl(cmdr_name(id), 28, GOLD)
	right.add_child(nm)
	# stars + star up (or unlock)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 6)
	sr.add_child(_stars(int(c["st"]), 18))
	var cost := Cmdrs.star_cost(id)
	if cost > 0:
		var up := _btn("Unlock" if not owned else "Star up", func(): _star_up(id), "gold" if Cmdrs.can_star(id) else "alt")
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
	var plus := _btn("+", func(): _books_panel(id), "grn")
	plus.custom_minimum_size = Vector2(36, 28)
	plus.disabled = int(c["lvl"]) >= Cmdrs.MAX_LVL
	br.add_child(plus)
	right.add_child(br)
	if id == Cmdrs.main_id():
		right.add_child(_lbl("Leading your army", 13, Color("#9be07a"), false))
	elif cls == String(Data.S.get("cls", "")):
		var lead := _btn("Lead", func(): _lead(id), "grn")
		lead.custom_minimum_size = Vector2(90, 30)
		right.add_child(lead)
	# gear: 2 rows of 4
	right.add_child(_lbl("Equipment", 17, GOLD))
	var gg := GridContainer.new()
	gg.columns = 4
	gg.add_theme_constant_override("h_separation", 6)
	gg.add_theme_constant_override("v_separation", 6)
	for g in Cmdrs.GEAR:
		gg.add_child(_slot(id, g))
	right.add_child(gg)
	# skills: 7 circles, the special one first
	right.add_child(_lbl("Skills  (%d active + %d passive)" % [Cmdrs.EQ_ACTIVE, Cmdrs.EQ_PASSIVE], 17, GOLD))
	var sk := HFlowContainer.new()
	sk.add_theme_constant_override("h_separation", 5)
	sk.add_theme_constant_override("v_separation", 5)
	for i in Cmdrs.SKILLS:
		sk.add_child(_skill(id, i))
	right.add_child(sk)

func _xp_bar(id: String) -> Control:
	var c := Cmdrs.get_c(id)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need := Cmdrs.xp_need(int(c["lvl"]))
	var k := 1.0 if int(c["lvl"]) >= Cmdrs.MAX_LVL else clampf(float(c["xp"]) / float(need), 0.0, 1.0)
	var fr := _tex(ART + "xp_frame.png")
	var fi := _tex(ART + "xp_fill.png")
	bar.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bar.size)
		if fr != null:
			bar.draw_texture_rect(fr, r, false)
		else:
			bar.draw_rect(r, Color("#1a1210"))
			bar.draw_rect(r, Color("#c98a1e"), false, 2.0)
		var inner := r.grow(-4)
		inner.size.x *= k
		if fi != null:
			bar.draw_texture_rect(fi, inner, false)
		else:
			bar.draw_rect(inner, Color("#f2a21e")))
	var t := _lbl("MAX" if int(c["lvl"]) >= Cmdrs.MAX_LVL else "%s / %s" % [_num(int(c["xp"])), _num(need)], 13, INK)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	if st != null and not GEAR_CUT.has(slot):
		cell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		cell.add_theme_stylebox_override("panel", _box(Color("#1d2a3d"), Color("#c9a24a"), 4, 2))
	cell.custom_minimum_size = Vector2(56, 56)
	cell.tooltip_text = String(g["n"])
	var ic := _gear_icon(id, slot)
	var o := Control.new()
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(o)
	if ic != null:
		var pr := _pic(ic, Vector2(48, 48))
		pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		o.add_child(pr)
	else:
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
	var frame := _tex(ART + ("skill_lock.png" if not open else ("skill_special.png" if i == 0 else ("skill_active.png" if act else "skill_passive.png"))))
	cell.draw.connect(func():
		var c := Vector2(sz * 0.5, sz * 0.5)
		var r := sz * 0.5 - 2.0
		if art != null and open:
			cell.draw_texture_rect(art, Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), false)
		if frame != null:
			cell.draw_texture_rect(frame, Rect2(Vector2.ZERO, Vector2(sz, sz)), false)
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
		var rk := _lbl("%d" % Cmdrs.rank(id, i), 12, INK)
		rk.position = Vector2(sz * 0.5 - 4, sz - 2)
		cell.add_child(rk)
	_tap(cell, func(): _skill_panel(id, i))
	return cell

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
	var x := _btn("X", _close_side, "alt")
	x.custom_minimum_size = Vector2(36, 32)
	top.add_child(x)
	v.add_child(top)
	return v

func _text(v: VBoxContainer, t: String, col := INK, size := 14) -> void:
	var l := _lbl(t, size, col, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 200
	v.add_child(l)

func _skill_panel(id: String, i: int) -> void:
	var v := _side(SKILL_NAMES[i])
	var act := Cmdrs.is_active(i)
	_text(v, ("Special · Active" if i == 0 else ("Active" if act else "Passive")), GOLD if act else Color("#9ccaf2"))
	_text(v, SKILL_INFO[i], DIM)
	if not Cmdrs.skill_open(id, i):
		var need := 0
		for s in Cmdrs.MAX_STARS + 1:
			if int(Cmdrs.STAR_SKILLS[s]) > i:
				need = s
				break
		_text(v, "Opens at %d stars." % need, DIM)
		return
	var r := Cmdrs.rank(id, i)
	_text(v, "Level %d / %d" % [r, Cmdrs.MAX_RANK])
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
				_say("Need %d gold heads (you have %d)" % [cost, Cmdrs.heads()]), "gold")
		h.add_child(up)
	if i != 0:
		var on: bool = Cmdrs.equipped(id).has(i)
		var eq := _btn("Remove" if on else "Equip", func():
			if Cmdrs.toggle_equip(id, i):
				Data.save_game()
				refresh()
				_skill_panel(id, i)
			else:
				_say("Only %d active and %d passive skills" % [Cmdrs.EQ_ACTIVE, Cmdrs.EQ_PASSIVE]), "alt" if on else "grn")
		h.add_child(eq)
	v.add_child(h)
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
		v.add_child(_btn("Upgrade (%s gold)" % _num(uc), func(): _gear_do(id, slot, Cmdrs.upgrade(id, slot), "Not enough gold"), "gold"))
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
