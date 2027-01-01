class_name MailPage
extends RefCounted
## The Mail page (Yahya's reference, Dec 18): tabs on top (Reports, Updates, Rewards),
## the letters listed on the left, the open letter on parchment on the right, and
## Read & Claim All / Delete along the bottom. Built inside the shared PageShell
## (main.v_mail opens it). Art is optional: pictures in res://assets/art/mail/ replace
## the plain styles when they exist (see crown96-mail/MAIL_GEMINI_PROMPTS.md).

const ART := "res://assets/art/mail/"
const PAPER := Color("#ecdcb4")
const PAPER_INK := Color("#3a2412")
const PAPER_DIM := Color("#8a6a48")
const FROM_COL := Color("#2f8a2f")
const ROW_INK := Color("#fbe9c4")

static var tab := "update"
static var sel := ""

static func _pic(name: String) -> Texture2D:
	var p := ART + name + ".png"
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

## A picture stretched as a 9-slice panel, or the flat style when the picture is missing.
static func _panel(name: String, flat: StyleBox, m := 24) -> StyleBox:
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

static func _flat(bg: Color, rim: Color, bw := 2, r := 8, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s

## The round icon of a letter: its own picture (report win/loss, update, reward).
static func icon_of(m: Dictionary) -> String:
	var c := String(m.get("cat", "update"))
	var names := []
	if c == "report":
		names = ["icon_report_win" if bool(m.get("won", false)) else "icon_report_loss", "icon_report"]
	elif bool(m.get("seal", false)) and ResourceLoader.exists("res://assets/art/events/badge_seal.png"):
		# an event prize keeps the event page's wax seal
		return "res://assets/art/events/badge_seal.png"
	elif Mail.can_claim(m) or c == "reward":
		names = ["icon_reward"]
	else:
		names = ["icon_update"]
	for n in names:
		if ResourceLoader.exists(ART + n + ".png"):
			return ART + n + ".png"
	if c == "report":
		return "res://assets/icons/arena.png"
	if Mail.has_reward(m):
		return "res://assets/icons/daily.png"
	return "res://assets/icons/event.png"

## Builds the page into the window. main = the game's main node.
static func build(main: Node) -> void:
	var box: VBoxContainer = PageShell.open(main, "mail", "Mail")
	var win: PanelContainer = main.get("win")
	win.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.add_theme_constant_override("separation", 6)
	var list := Mail.of(tab)
	if sel != "" and (Mail.find(sel).is_empty() or Mail.tab_of(Mail.find(sel)) != tab):
		sel = ""
	if sel == "" and not list.is_empty():
		sel = String(list[0]["id"])
	if sel != "":
		Mail.mark_read(sel)
	var fh: Font = main.get("F_HEAD_B")
	var fb: Font = main.get("F_BODY")
	var vw: float = main.call("vw")
	var vh: float = main.call("vh")
	var body_h := maxf(180.0, vh - PageShell.BAR_H - 4.0 - 6.0 - 52.0 - 52.0 - 16.0)

	# ---- tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for c in Mail.CATS:
		tabs.add_child(_tab_btn(main, c, fh))
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_right", 14)  # room for the last tab's count badge
	tm.add_theme_constant_override("margin_top", 4)
	tm.add_child(tabs)
	box.add_child(tm)

	# ---- list + letter
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = body_h
	box.add_child(row)
	var lw := clampf((vw - 16.0) * 0.38, 220.0, 380.0)
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _panel("list_panel", _flat(Color("#2a1a0ce0"), Color("#c9973c"), 2, 10, 12), 28))
	lp.custom_minimum_size = Vector2(lw, body_h)
	row.add_child(lp)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.add_child(ls)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 6)
	ls.add_child(lv)
	if list.is_empty():
		var e: Label = main.call("lbl", {"report": "No reports yet. Fight in the Arena!", "update": "No news yet.", "reward": "No rewards waiting."}[tab], 14, ROW_INK, fb)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(e)
	for m in list:
		lv.add_child(_row(main, m, lw - 24.0, fh, fb))

	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _panel("letter_panel", _flat(PAPER, Color("#8a5a2b"), 3, 10, 26), 32))
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dp.custom_minimum_size.y = body_h
	row.add_child(dp)
	dp.add_child(_letter(main, Mail.find(sel), fh, fb))

	# ---- bottom bar
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	var all_b: Button = main.call("btn", "Read & Claim All", func(): _claim_all(main), "gold", Mail.unread(tab) == 0)
	bar.add_child(all_b)
	var del_read: Button = main.call("btn", "Delete Read", func(): _delete_read(main), "alt", list.filter(func(x): return bool(x.get("read", false)) and not Mail.can_claim(x)).is_empty())
	bar.add_child(del_read)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var cur := Mail.find(sel)
	var del_b: Button = main.call("btn", "Delete", func(): _delete(main), "alt", cur.is_empty() or Mail.can_claim(cur))
	bar.add_child(del_b)
	box.add_child(bar)

static func _tab_btn(main: Node, c: String, fh: Font) -> Button:
	var b := Button.new()
	b.text = String(Mail.TAB_NAMES[c]).to_upper()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48 if _pic("tab_on") != null else 40
	b.add_theme_font_override("font", fh)
	b.add_theme_font_size_override("font_size", 17)
	var on := c == tab
	var col := Color.WHITE if on else Color("#e8d6b0")
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	b.add_theme_color_override("font_outline_color", Color("#1e0f05"))
	b.add_theme_constant_override("outline_size", 5)
	var st := _panel("tab_on" if on else "tab_off", _flat(Color("#2d6fb8") if on else Color("#5a3a1ee0"), Color("#ffe9a8") if on else Color("#c9973c"), 2, 8, 4), 22)
	if st is StyleBoxTexture:
		st.content_margin_top = 4
		st.content_margin_bottom = 14  # the word sits above the tab's pointed bottom
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(Callable(main, "_on_btn").bind(func():
		tab = c
		sel = ""
		build(main)))
	var n := Mail.unread(c)
	if n > 0:
		main.call("_badge", b, str(mini(n, 99)))
	return b

static func _row(main: Node, m: Dictionary, w: float, fh: Font, fb: Font) -> Button:
	var on := String(m["id"]) == sel
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 64)
	b.clip_contents = true
	var st := _panel("row_on" if on else "row_off", _flat(Color("#efe2c0") if on else Color("#4a3420e8"), Color("#ffe9a8") if on else Color("#8a6a3c"), 2, 8, 6), 16)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(Callable(main, "_on_btn").bind(func():
		sel = String(m["id"])
		build(main)))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -6
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic: TextureRect = main.call("img", icon_of(m), 48)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var ink := PAPER_INK if on else ROW_INK
	var t: Label = main.call("lbl", String(m["title"]), 15, ink, fh, false)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var sub := String(m["from"])
	if String(m.get("cat", "")) == "report":
		sub = "Victory" if bool(m.get("won", false)) else "Defeat"
	var f: Label = main.call("lbl", sub, 12, FROM_COL if on else Color("#7fd67f"), fb, false)
	f.clip_text = true
	v.add_child(f)
	var d: Label = main.call("lbl", Mail.when(float(m["t"])), 11, PAPER_DIM if on else Color("#bfae8e"), fb, false)
	v.add_child(d)
	if not bool(m.get("read", false)) or Mail.can_claim(m):
		var dot := ColorRect.new()
		dot.color = Color("#e0243c") if not Mail.can_claim(m) else Color("#ffd24a")
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(dot)
	return b

static func _letter(main: Node, m: Dictionary, fh: Font, fb: Font) -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	if m.is_empty():
		var e: Label = main.call("lbl", "Select a letter.", 16, PAPER_DIM, fb)
		v.add_child(e)
		return sc
	v.add_child(main.call("lbl", String(m["title"]), 20, PAPER_INK, fh))
	v.add_child(main.call("lbl", String(m["from"]), 16, FROM_COL, fb, false))
	v.add_child(main.call("lbl", Mail.stamp(float(m["t"])), 12, PAPER_DIM, fb, false))
	var line := ColorRect.new()
	line.color = Color(0.54, 0.35, 0.17, 0.4)
	line.custom_minimum_size.y = 2
	v.add_child(line)
	v.add_child(main.call("lbl", String(m["body"]), 15, PAPER_INK, fb))
	if String(m.get("go", "")) != "":   # a button that opens a store tab ("go": "supply")
		var gb: Button = main.call("_tr_btn", String(m.get("go_text", "Open the Store")), func(): main.call("open_store_tab", String(m["go"])), "cash", 40.0)
		gb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		gb.custom_minimum_size.x = 200
		v.add_child(gb)
	if Mail.has_reward(m):
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		v.add_child(gap)
		v.add_child(main.call("lbl", "Rewards", 16, PAPER_INK, fh, false))
		var rr := HFlowContainer.new()
		rr.add_theme_constant_override("h_separation", 8)
		rr.add_theme_constant_override("v_separation", 6)
		for it in _reward_cells(m["rw"]):
			rr.add_child(_cell(main, it[0], it[1], fb))
		v.add_child(rr)
		var claimed := not Mail.can_claim(m)
		var cb: Button = main.call("btn", "Claimed" if claimed else "Claim", func(): _claim(main, String(m["id"])), "grn", claimed)
		cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cb.custom_minimum_size.x = 160
		v.add_child(cb)
	return sc

## [[icon path, "x500"], ...] for a reward.
static func _reward_cells(rw: Dictionary) -> Array:
	var out := []
	if int(rw.get("gold", 0)) > 0:
		out.append([Store.GOLD_ICON, "x%d" % int(rw["gold"])])
	if int(rw.get("gems", 0)) > 0:
		out.append([Store.GEM_ICON, "x%d" % int(rw["gems"])])
	var items: Dictionary = rw.get("items", {})
	for it in items:
		var ip := "res://assets/art/tavern/%s.png" % String(it)
		out.append([ip if ResourceLoader.exists(ip) else "res://assets/icons/bag.png", "%s x%d" % [Tavern.item_name(it), int(items[it])]])
	var ks: Dictionary = rw.get("keys", {})
	for k in ks:
		var kp := "res://assets/art/tavern/key_%s.png" % String(k)
		out.append([kp if ResourceLoader.exists(kp) else "res://assets/icons/bag.png", "%s Key x%d" % [String(k).capitalize(), int(ks[k])]])
	return out

static func _cell(main: Node, icon: String, text: String, fb: Font) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel("reward_slot", _flat(Color("#d9c393"), Color("#8a5a2b"), 2, 8, 10), 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	h.add_child(main.call("img", icon, 28))
	h.add_child(main.call("lbl", text, 14, PAPER_INK, fb, false))
	return p

static func _claim(main: Node, id: String) -> void:
	var t := Mail.claim(id)
	if t != "":
		Sfx.play("coin")
		main.call("toast", "Claimed: " + t)
	build(main)

static func _claim_all(main: Node) -> void:
	var t := Mail.claim_all(tab)
	if t != "":
		Sfx.play("coin")
		main.call("toast", "Claimed: " + t)
	build(main)

static func _delete(main: Node) -> void:
	if sel != "" and Mail.remove(sel):
		sel = ""
	build(main)

static func _delete_read(main: Node) -> void:
	var n := Mail.remove_read(tab)
	if n > 0:
		main.call("toast", "Deleted %d letter%s." % [n, "" if n == 1 else "s"])
	sel = ""
	build(main)
