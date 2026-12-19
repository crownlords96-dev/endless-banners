class_name HospitalPage
extends RefCounted
## The Hospital page (Yahya, Dec 19): Arena duels hurt commanders (scripts/hospital.gd),
## and here they are healed with gold, or for free after a rewarded ad (3 a day).
## Left: the chosen commander's card (portrait, health bar, heal buttons).
## Right: every commander the player owns with its own small health bar.
## Built inside the shared PageShell (main.v_hospital opens it). Yahya's Gemini art
## in res://assets/art/hospital/ replaces the plain styles when it exists
## (prompts: crown96-hospital/HOSPITAL_GEMINI_PROMPTS.md):
##   card.png, list_panel.png, row_on.png, row_off.png (9-slice plates),
##   bar_frame.png + bar_fill.png (health bar), heart.png, heal_gold.png, heal_ad.png,
##   healer.png (picture on the card above the heal buttons).
## Backdrop: res://assets/art/pages/hospital_bg.jpg (PageShell finds it by itself).

const ART := "res://assets/art/hospital/"
const CS := preload("res://scripts/commander_screen.gd")
const INK := Color("#fbe9c4")
const DIM := Color("#c9b48a")
const GOLD := Color("#f2b03a")

static var sel := ""

static func _pic(name: String) -> Texture2D:
	var p := ART + name + ".png"
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func _flat(bg: Color, rim: Color, bw := 2, r := 8, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s

## A picture stretched as a 9-slice panel, or the flat style when the picture is missing.
static func _panel(name: String, flat: StyleBoxFlat, m := 24) -> StyleBox:
	var t := _pic(name)
	if t == null:
		return flat
	var s := StyleBoxTexture.new()
	s.texture = t
	s.texture_margin_left = m
	s.texture_margin_right = m
	s.texture_margin_top = m
	s.texture_margin_bottom = m
	s.content_margin_left = flat.content_margin_left
	s.content_margin_right = flat.content_margin_right
	s.content_margin_top = flat.content_margin_top
	s.content_margin_bottom = flat.content_margin_bottom
	return s

## Commanders shown: the one that fights in the Arena first, then every other owned one.
static func ids() -> Array:
	var me := Cmdrs.main_id()
	var out := [me]
	for id in Cmdrs.ids():
		if id != me and Cmdrs.owned(id):
			out.append(id)
	return out

static func build(main: Node) -> void:
	var box: VBoxContainer = PageShell.open(main, "hospital", "Hospital")
	var win: PanelContainer = main.get("win")
	win.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.add_theme_constant_override("separation", 6)
	var list := ids()
	if sel == "" or not list.has(sel):
		sel = String(list[0])
	var fh: Font = main.get("F_HEAD_B")
	var fb: Font = main.get("F_BODY")
	var vw: float = main.call("vw")
	var vh: float = main.call("vh")
	var body_h := maxf(200.0, vh - PageShell.BAR_H - 4.0 - 6.0 - 40.0 - 16.0)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = body_h
	box.add_child(row)

	# ---- left: the chosen commander
	var cw := clampf((vw - 16.0) * 0.46, 280.0, 420.0)
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", _panel("card", _flat(Color("#2a1a0ce6"), Color("#c9973c"), 2, 10, 12), 32))
	cp.custom_minimum_size = Vector2(cw, body_h)
	row.add_child(cp)
	cp.add_child(_card(main, sel, cw - 24.0, fh, fb))

	# ---- right: every owned commander
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _panel("list_panel", _flat(Color("#2a1a0ce0"), Color("#c9973c"), 2, 10, 10), 28))
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.custom_minimum_size.y = body_h
	row.add_child(lp)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.add_child(ls)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 6)
	ls.add_child(lv)
	for id in list:
		lv.add_child(_row(main, String(id), fh, fb))

	# ---- bottom: how injuries work
	var info: Label = main.call("lbl", "Arena duels hurt your commander: a win costs %d%% health, a loss %d%%. World map battles never hurt. Injuries don't weaken you, but an empty bar keeps you out of the Arena." % [Hospital.WIN_HURT, Hospital.LOSS_HURT], 13, DIM, fb)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_outline_color", Color("#1e0f05"))
	info.add_theme_constant_override("outline_size", 4)
	box.add_child(info)

static func _card(main: Node, id: String, w: float, fh: Font, fb: Font) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(_portrait(id, Vector2(96, 96)))
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_theme_constant_override("separation", 0)
	top.add_child(nv)
	var nl: Label = main.call("lbl", CS.cmdr_name(id), 20, INK, fh, false)
	nl.clip_text = true
	nv.add_child(nl)
	var lvl := int(Cmdrs.get_c(id).get("lvl", 1))
	nv.add_child(main.call("lbl", "Level %d" % lvl + ("  ·  Fights in the Arena" if id == Cmdrs.main_id() else ""), 13, DIM, fb, false))
	var v0 := Hospital.hp(id)
	var st: Label = main.call("lbl", Hospital.status_of(v0), 15, Hospital.color_of(v0), fh, false)
	nv.add_child(st)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var heart := _pic("heart")
	if heart != null:
		var hi := TextureRect.new()
		hi.texture = heart
		hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hi.custom_minimum_size = Vector2(34, 34)
		hb.add_child(hi)
	var bar := _bar(v0, Vector2(w - (40.0 if heart != null else 0.0), 30), fh, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(bar)
	v.add_child(hb)

	# Yahya's healer / sickbed picture fills the space above the buttons when it exists
	var hp_pic := _pic("healer")
	if hp_pic != null:
		var hr := TextureRect.new()
		hr.texture = hp_pic
		hr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hr)
	else:
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sp)

	var cost := Hospital.heal_cost(id)
	var full := cost <= 0
	var gold := int(Data.S["gold"])
	var gtxt := "Healthy" if full else ("Heal fully  ◆ %d" % cost)
	var gb: Button = main.call("btn", gtxt, func(): _heal_gold(main, id), "gold", full or gold < cost)
	_btn_icon(gb, "heal_gold")
	v.add_child(gb)
	if not full and gold < cost:
		v.add_child(main.call("lbl", "Not enough gold (you have %d)." % gold, 12, Color("#ff8a70"), fb, false))
	var left := Hospital.ads_left()
	var atxt := "Free heal: watch an ad  (%d/%d today)" % [left, Hospital.FREE_ADS]
	if left <= 0:
		atxt = "No free heals left today"
	var ab: Button = main.call("btn", atxt, func(): _heal_ad(main, id), "grn", full or left <= 0 or not Ads.ready_to_show())
	_btn_icon(ab, "heal_ad")
	v.add_child(ab)
	return v

static func _btn_icon(b: Button, name: String) -> void:
	var t := _pic(name)
	if t != null:
		b.icon = t
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_constant_override("h_separation", 6)

static func _row(main: Node, id: String, fh: Font, fb: Font) -> Button:
	var on := id == sel
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 62)
	b.clip_contents = true
	var st := _panel("row_on" if on else "row_off", _flat(Color("#5a4024f0") if on else Color("#3a2716e8"), Color("#ffe9a8") if on else Color("#8a6a3c"), 2, 8, 6), 16)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(Callable(main, "_on_btn").bind(func():
		sel = id
		build(main)))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -8
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var pr := _portrait(id, Vector2(50, 50))
	pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var nl: Label = main.call("lbl", "%s  ·  Lv %d" % [CS.cmdr_name(id), int(Cmdrs.get_c(id).get("lvl", 1))], 14, INK, fh, false)
	nl.clip_text = true
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var bar := _bar(Hospital.hp(id), Vector2(100, 18), fh, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(bar)
	return b

## A health bar with its percent on it: Yahya's frame + fill pictures, or flat colours.
static func _bar(v: int, sz: Vector2, fh: Font, fs: int) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = sz
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := _pic("bar_frame")
	var fl := _pic("bar_fill")
	var pb: Range
	if fr != null and fl != null:
		var tp := TextureProgressBar.new()
		tp.texture_under = fr
		tp.texture_progress = fl
		tp.nine_patch_stretch = true
		var m := int(fr.get_height() * 0.45)
		tp.stretch_margin_left = m
		tp.stretch_margin_right = m
		pb = tp
	else:
		var p := ProgressBar.new()
		p.show_percentage = false
		p.add_theme_stylebox_override("background", _flat(Color("#1a0f08"), Color("#8a6a3c"), 2, 6, 0))
		p.add_theme_stylebox_override("fill", _flat(Hospital.color_of(v), Hospital.color_of(v).darkened(0.35), 1, 6, 0))
		pb = p
	pb.min_value = 0
	pb.max_value = 100
	pb.value = v
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(pb)
	var l := Label.new()
	l.text = "%d%%" % v
	l.add_theme_font_override("font", fh)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("#1e0f05"))
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(l)
	return holder

## Head and chest of a commander: its profile picture, else the top of its full body art.
static func _portrait(id: String, sz: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _flat(Color("#1a0f08"), Color("#c9973c"), 2, 6, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clip := Control.new()
	clip.custom_minimum_size = sz
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(clip)
	var art := CS.rig_of(id)
	for suf in ["", "_pr", "_rb"]:
		var cand := "res://assets/portraits/custom/c_%s%s.png" % [art.trim_prefix("foe_"), suf]
		if ResourceLoader.exists(cand):
			var pr := TextureRect.new()
			pr.texture = load(cand)
			pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			clip.add_child(pr)
			return frame
	var t: Texture2D = Look.display_art(art)
	if t == null and Look.has_art(art):
		t = Look.unit_art(art)
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(-sz.x * 0.4, -sz.y * 0.05)
		r.size = Vector2(sz.x * 1.8, sz.y * 2.6)
		clip.add_child(r)
	return frame

static func _heal_gold(main: Node, id: String) -> void:
	if Hospital.heal_gold(id):
		Sfx.play("coin")
		main.call("toast", "%s is fully healed!" % CS.cmdr_name(id))
	else:
		main.call("toast", "Not enough gold.")
	main.call("render_all")
	build(main)

static func _heal_ad(main: Node, id: String) -> void:
	if Hospital.ads_left() <= 0:
		return
	Ads.show_rewarded(func(ok: bool):
		if ok:
			Hospital.heal_ad(id)
			main.call("toast", "%s is healed for free!" % CS.cmdr_name(id))
		if String(main.get("panel")) == "hospital":
			build(main))
