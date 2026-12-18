## Pages: opened from the Rig Editor ("Pages (daily, level up, level bar)..." button).
## Change the Daily rewards window, the new-level page and the level (XP) bar:
## the page frame and background, every part's place, size, words, colour,
## picture, button sound and press/glow effects, and add extra buttons that open
## another page. Every picture slot has a ready Gemini prompt to copy. Gemini's
## white background is taken off and the picture is cut and sized for the game.
## "Preview in game" saves and opens the real game on that page (nothing is saved
## in the game there). Save writes scripts/page_edits.gd (read by PageCfg);
## pictures go to assets/art/pages/<page>/, sounds to assets/sfx/pages/<page>/.
extends Window

const ART := "res://assets/art/pages/"
const SND := "res://assets/sfx/pages/"
const PAGES := ["daily", "levelup", "xpbar"]

## One Gemini chat per page: paste STYLE_MSG first, then one part prompt per picture.
const STYLE := "Chunky 16-bit pixel art, gold, dark brown wood and warm parchment with small ruby gems (crimson / gold / cream palette), dark brown outline, light from the top-left, small yellow sparkles, crisp pixels, no blur."
const STYLE_MSG := "I am designing the UI of my 2D medieval mobile game \"Crown 96\" (landscape phone screen). In this chat I will ask for ONE part per image. Keep every image in exactly the same style: " + STYLE + " Every part is centered, nothing cut off, flat front view, on a flat pure white background (unless I say it fills the whole image), and has no text, letters or numbers unless I write the words. The game's buttons are glossy gold plates like a victory screen. Reply with the image only."

## Gemini prompts by "page/part/slot" (slot pic, pic2, pic3, icon, frame, bg, track, fill).
const PROMPTS := {
	"daily//frame": "A big EMPTY game window frame for a Daily Rewards window: ornate gold border with a ruby gem in each corner and small gold studs along the sides, thin dark brown inner line, the inside plain dark warm-brown parchment with nothing on it. Landscape rectangle about 4:3. The border is the same thickness all around.",
	"daily//bg": "Background texture for the inside of a game window: dark warm-brown parchment and leather, faint gold filigree only near the edges, calm and plain in the middle so text stays readable. It FILLS THE WHOLE IMAGE edge to edge, no white, no border, 4:3.",
	"daily/header/pic": "A title emblem for the top of a Daily Rewards window: a gold crown with red gems above a red ribbon banner with gold edges, and the words DAILY REWARDS on the ribbon in bold cream pixel letters with a dark outline. Wide image about 2.3 times wider than tall.",
	"daily/close/pic": "A small round gold coin button with a bold dark-red X in the middle and a thin dark brown outline. Square image.",
	"daily/login_title/pic": "A slim section title: the words LOGIN REWARD in bold gold pixel letters with a dark brown outline, between two thin gold lines with small diamond ends. Very wide and short, about 8 times wider than tall.",
	"daily/quests_title/pic": "A slim section title: the words DAILY QUESTS in bold gold pixel letters with a dark brown outline, between two thin gold lines with small diamond ends. Very wide and short, about 8 times wider than tall.",
	"daily/gold_title/pic": "A slim section title: the words FREE GOLD in bold gold pixel letters with a dark brown outline, between two thin gold lines with small diamond ends. Very wide and short, about 8 times wider than tall.",
	"daily/days/pic": "One square login-day reward tile, LOCKED (not reached yet): dark brown wood tile with a thin dull bronze border, EMPTY inside (the game puts the reward icon on it). Square image.",
	"daily/days/pic2": "One square login-day reward tile, TODAY (ready to claim): warm lighter wood inside, bright gold border with a soft yellow glow and tiny sparkles, EMPTY inside. Square image.",
	"daily/days/pic3": "One square login-day reward tile, ALREADY CLAIMED: faded grey-brown tile with a thin grey border, EMPTY inside. Square image.",
	"daily/claim/pic": "One wide EMPTY game button plate: glossy gold metal with a darker gold rim, dark brown outline, a small ruby at each end, slightly rounded corners, about 3.6 times wider than tall. No words (the game writes them).",
	"daily/watch/pic": "One EMPTY game button plate for a Watch-ad button: glossy gold metal with a darker gold rim, dark brown outline, slightly rounded corners, about 2.2 times wider than tall. No words.",
	"daily/quest_rows/pic": "One long EMPTY card row for a quest list: dark brown wood plank with a thin gold border and small gold corner studs, plain inside, about 7 times wider than tall.",
	"daily/quest_rows/pic2": "One small square EMPTY reward box: dark wood box with a gold border and gold corners, plain inside (the game puts a gold coin icon in it).",
	"daily/ad_row/pic": "One long EMPTY card row for a Watch-an-ad-for-gold offer: dark brown wood plank with a thin gold border, a few small gold coins only at the far left corner, plain inside, about 7 times wider than tall.",
	"levelup//frame": "A big EMPTY game window frame for a LEVEL UP celebration page: ornate gold border with laurel leaves on the sides, a crown and a ruby at the top middle, thin dark brown inner line, the inside plain dark warm-brown with nothing on it. Portrait-ish rectangle about 1:1.1. The border is the same thickness all around.",
	"levelup//bg": "Background for a LEVEL UP page: deep warm brown fading to dark night-blue at the edges, soft golden light glowing from the upper middle, a few tiny sparkles. It FILLS THE WHOLE IMAGE edge to edge, no white, no border, square.",
	"levelup/rays/pic": "A burst of golden light rays and small sparkles shining out from the center, with the very middle left clear and calm (the game puts a big level number there). Square image.",
	"levelup/title/pic": "The words LEVEL UP in big bold gold pixel letters with a thick dark brown outline, a small crown above them and a red ribbon behind them with gold edges. Wide image about 3.5 times wider than tall.",
	"levelup/rows/pic": "One long EMPTY reward card row: dark brown wood plank with a thin gold border and small gold corner studs, plain inside, about 6 times wider than tall.",
	"levelup/continue/pic": "One wide EMPTY game button plate: glossy gold metal with a darker gold rim, dark brown outline, a small ruby at each end, slightly rounded corners, about 5 times wider than tall. No words.",
	"xpbar//track": "A slim horizontal level (XP) bar, EMPTY: ornate thin gold frame with a small blue gem at the left end, the inside plain dark brown (no fill). About 8 times wider than tall.",
	"xpbar//fill": "Only the fill strip of a level (XP) bar: a glowing cyan-to-violet magic energy strip with a lighter highlight row on top and tiny sparkles, flat rectangle with square ends, filling its whole shape. About 8 times wider than tall.",
	"xpbar//frame": "Only the ornate thin gold frame of a slim level bar, the inside of the frame left pure white (it will be see-through), a small blue gem at the left end. About 8 times wider than tall.",
	"icon": "A small square game icon to put beside a button's word: ICON_HERE (for example: a treasure chest, a sword, a scroll). Bold and readable at small size. Square image.",
}

## How big each picture is kept for the game, [max width, max height]; and how
## its white background goes: 0 keep (fills the image), 1 from the edges, 2 every white.
const SIZE := {"frame": [720, 720], "bg": [1280, 1280], "header": [300, 130], "close": [56, 56], "title": [640, 56],
	"tile": [60, 60], "btn": [360, 64], "row": [720, 80], "box": [60, 60], "rays": [420, 420], "lutitle": [560, 110],
	"icon": [48, 48], "track": [480, 32], "fill": [480, 32]}

var host: Node
var ed := {}
var dirty := false
var pg := "daily"
var item := ""          # "" whole page, a part key, "extras", or "x<i>" an extra button
var rows: Array = []    # list row -> item
var loading := false
var imp: Thread = null
var imp_again := false
var preview_wait := ""  # page to open when the pictures are imported

var page_pick := OptionButton.new()
var plist := ItemList.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn := Button.new()
var player := AudioStreamPlayer.new()

func _ready() -> void:
	title = "Pages: daily rewards, level up, level bar"
	size = Vector2i(1180, 880)
	wrap_controls = false
	close_requested.connect(_close)
	ed = PageCfg.edits().duplicate(true)
	add_child(player)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.12, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := VBoxContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 10
	outer.offset_top = 10
	outer.offset_right = -10
	outer.offset_bottom = -10
	add_child(outer)
	var root := HBoxContainer.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	outer.add_child(root)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 280
	root.add_child(left)
	_head(left, "Page")
	for p in PAGES:
		page_pick.add_item(String(PageCfg.PAGE_NAMES[p]))
	page_pick.item_selected.connect(func(i): _set_page(PAGES[i]))
	left.add_child(page_pick)
	_head(left, "Parts")
	plist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plist.item_selected.connect(func(i): _select(String(rows[i])))
	left.add_child(plist)
	_small(left, "✎ = changed. Click a part, then change it on the right.")

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	outer.add_child(bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.text = "Pick a part. Preview in game, then upload with the Rig Editor's \"Save all + upload to GitHub\"."
	bottom.add_child(note)
	var gm := Button.new()
	gm.text = "Copy Gemini style message"
	gm.tooltip_text = "Paste this first in a new Gemini chat, then each part's own prompt."
	gm.pressed.connect(func():
		DisplayServer.clipboard_set(STYLE_MSG)
		note.text = "Style message copied. Paste it first in a new Gemini chat, then each part's \"Copy Gemini prompt\".")
	bottom.add_child(gm)
	var pv := Button.new()
	pv.text = "Preview in game"
	pv.custom_minimum_size = Vector2(160, 40)
	pv.pressed.connect(_preview)
	bottom.add_child(pv)
	save_btn.text = "Save pages"
	save_btn.custom_minimum_size = Vector2(160, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)
	_set_page("daily")

func _process(_dt: float) -> void:
	if imp != null and not imp.is_alive():
		imp.wait_to_finish()
		imp = null
		if imp_again:
			imp_again = false
			_import()
		elif preview_wait != "":
			var p := preview_wait
			preview_wait = ""
			_launch(p)

# ---------------- data ----------------
func _P() -> Dictionary:
	if not ed.has(pg) or not (ed[pg] is Dictionary):
		ed[pg] = {}
	return ed[pg]

func _part(key: String) -> Dictionary:
	var P := _P()
	if not P.has("parts") or not (P["parts"] is Dictionary):
		P["parts"] = {}
	if not P["parts"].has(key):
		P["parts"][key] = {}
	return P["parts"][key]

func _extras() -> Array:
	var P := _P()
	if not P.has("extra") or not (P["extra"] is Array):
		P["extra"] = []
	return P["extra"]

## What the form is changing now.
func _target() -> Dictionary:
	if item == "":
		return _P()
	if item.begins_with("x") and item != "extras":
		var i := int(item.substr(1))
		var xs := _extras()
		return xs[i] if i < xs.size() else {}
	return _part(item)

func _put(d: Dictionary, k: String, v) -> void:
	if loading:
		return
	if v == null or (v is String and v == ""):
		d.erase(k)
	else:
		d[k] = v
	_changed()

func _changed() -> void:
	dirty = true
	save_btn.text = "Save pages  *"
	_relist()

func _kind(key: String) -> String:
	for p in PageCfg.PARTS.get(pg, []):
		if String(p[0]) == key:
			return String(p[2])
	return ""

# ---------------- list ----------------
func _set_page(p: String) -> void:
	pg = p
	page_pick.select(PAGES.find(p))
	item = ""
	_relist()
	plist.select(0)
	_select("")

func _relist() -> void:
	var sel := plist.get_selected_items()
	plist.clear()
	rows.clear()
	var P: Dictionary = ed.get(pg, {})
	var page_changed := false
	for k in P:
		if k != "parts" and k != "extra":
			page_changed = true
	plist.add_item(("✎ " if page_changed else "") + ("The level bar" if pg == "xpbar" else "Whole page (frame, background, size, sound)"))
	rows.append("")
	for p in PageCfg.PARTS.get(pg, []):
		var has: bool = not P.get("parts", {}).get(String(p[0]), {}).is_empty()
		plist.add_item(("✎ " if has else "") + String(p[1]))
		rows.append(String(p[0]))
	if pg != "xpbar":
		var n: int = P.get("extra", []).size()
		plist.add_item("＋ Extra buttons (%d)" % n)
		rows.append("extras")
		for i in n:
			plist.add_item("      " + String(P["extra"][i].get("text", "Button")))
			rows.append("x%d" % i)
	if not sel.is_empty() and sel[0] < plist.item_count:
		plist.select(sel[0])

func _select(it: String) -> void:
	item = it
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()
	loading = true
	if it == "":
		_form_page()
	elif it == "extras":
		_form_extras()
	elif it.begins_with("x"):
		_form_extra(int(it.substr(1)))
	else:
		_form_part(it)
	loading = false

func _reselect() -> void:
	var r := rows.find(item)
	if r >= 0:
		plist.select(r)
	_select(item)

# ---------------- forms ----------------
func _form_page() -> void:
	var P := _P()
	if pg == "xpbar":
		_form_xp()
		return
	_head(form, "Whole page: " + String(PageCfg.PAGE_NAMES[pg]))
	_label(form, "The window's frame and background. Empty slots keep the game's own look. A full redesign: copy the style message (bottom) into a new Gemini chat, then each part's prompt, and put each picture in its slot.")
	_pic(P, "frame", "Page frame (border picture; the corners keep their size, the middle stretches)", "frame", "frame", 1, pg + "//frame")
	var g := _grid()
	_spin(g, "Frame corner size (px)", P, "frame_m", 24, 4, 200, 1)
	_pic(P, "bg", "Background picture (inside the frame)", "bg", "bg", 0, pg + "//bg")
	g = _grid()
	_spin(g, "Background see-through (1 = solid)", P, "bg_a", 1.0, 0.0, 1.0, 0.05)
	_spin(g, "Page width (0 = game's own)", P, "width", 0, 0, 1100, 10)
	if pg == "levelup":
		_spin(g, "Top part height (rays + number)", P, "hdr_h", 170, 60, 420, 5)
	_sound(P, "snd", "Sound when the page opens" + (" (in place of the victory tune)" if pg == "levelup" else ""), "open")

func _form_part(key: String) -> void:
	var e := _part(key)
	var kind := _kind(key)
	var nm := key
	for p in PageCfg.PARTS[pg]:
		if String(p[0]) == key:
			nm = String(p[1])
	_head(form, nm)
	_check(form, "Hide this part", bool(e.get("hide", false)), func(on): _put(e, "hide", true if on else null))
	var g := _grid()
	_spin(g, "Move right / left (px)", e, "x", 0, -600, 600, 1)
	_spin(g, "Move down / up (px)", e, "y", 0, -600, 600, 1)
	_spin(g, "Size (1 = normal)", e, "k", 1.0, 0.2, 4.0, 0.05)
	_btn(form, "Reset place and size", func():
		for k in ["x", "y", "k"]:
			e.erase(k)
		_changed()
		_reselect())
	if kind in ["title", "text", "btn"] and key != "close":
		var hint := "Leave empty for the game's own words."
		if key == "claim":
			hint += " {day} = the day number."
		elif key == "wait":
			hint += " {day} = tomorrow's day."
		elif pg == "levelup":
			hint += " {lv} = the level, {name} = the hero's name."
		g = _grid()
		_line(g, "Words (English)", String(e.get("text", "")), hint, func(t): _put(e, "text", t))
		_small(form, hint)
	if kind in ["title", "text", "btn", "row"] and key != "close":
		_color(e, "col", "Words colour" if kind != "row" else "Row title colour")
	match kind:
		"pic":
			if key == "header":
				_pic(e, "pic", "Title picture", key + "_pic", "header", 1, "daily/header/pic")
			else:
				_pic(e, "pic", "Picture (in place of the light rays)", key + "_pic", "rays", 1, "levelup/rays/pic")
		"title":
			_pic(e, "pic", "Title picture (in place of the words)", key + "_pic", "lutitle" if pg == "levelup" else "title", 1, "%s/%s/pic" % [pg, key])
			g = _grid()
			_spin(g, "Title picture height", e, "h", 56 if pg == "levelup" else 44, 16, 240, 2)
		"btn":
			_pic(e, "pic", "Button picture" if key != "close" else "Close button picture", key + "_pic", "close" if key == "close" else "btn", 1, "%s/%s/pic" % [pg, key])
			if key != "close":
				g = _grid()
				_spin(g, "Button picture corner size (px)", e, "m", 16, 2, 120, 1)
				_pic(e, "icon", "Icon beside the words", key + "_icon", "icon", 1, "icon")
				g = _grid()
				_spin(g, "Icon size", e, "icon_w", 30, 12, 96, 1)
			_fx(e)
			_sound(e, "snd", "Sound when pressed", key)
		"row":
			_pic(e, "pic", "Row picture (in place of the brown card)", key + "_pic", "row", 1, "%s/%s/pic" % [pg, key])
			if key == "quest_rows":
				_pic(e, "pic2", "Reward box picture", key + "_pic2", "box", 1, "daily/quest_rows/pic2")
			g = _grid()
			_spin(g, "Picture corner size (px)", e, "m", 16, 2, 120, 1)
		"tiles":
			_pic(e, "pic", "Day tile: locked (not reached)", "tile_locked", "tile", 1, "daily/days/pic")
			_pic(e, "pic2", "Day tile: today (ready to claim)", "tile_today", "tile", 1, "daily/days/pic2")
			_pic(e, "pic3", "Day tile: claimed", "tile_claimed", "tile", 1, "daily/days/pic3")
			g = _grid()
			_spin(g, "Tile picture corner size (px)", e, "m", 10, 2, 60, 1)

func _form_xp() -> void:
	var P := _P()
	_head(form, "Level (XP) bar on the profile card")
	_label(form, "Three pictures from Gemini: the empty bar (track), the full bar (fill, shown from the left as the hero earns XP) and, if you want, a frame drawn on top. Copy the style message first, then each prompt.")
	_pic(P, "track", "Empty bar (track)", "track", "track", 1, "xpbar//track")
	_pic(P, "fill", "Full bar (fill)", "fill", "fill", 1, "xpbar//fill")
	_pic(P, "frame", "Frame on top (optional, its inside goes see-through)", "frame", "track", 2, "xpbar//frame")
	var g := _grid()
	_spin(g, "Width", P, "w", 50, 30, 400, 1)
	_spin(g, "Height", P, "h", 14, 4, 60, 1)
	_spin(g, "Picture corner size (px)", P, "m", 6, 0, 60, 1)
	_spin(g, "Fill inset inside the bar (px)", P, "pad", 2, 0, 30, 1)
	_check(form, "Show the numbers (120/300) on the bar", bool(P.get("txt", false)), func(on): _put(P, "txt", true if on else null))
	_color(P, "c1", "Fill colour left (no fill picture)")
	_color(P, "c2", "Fill colour right (no fill picture)")

func _form_extras() -> void:
	_head(form, "Extra buttons")
	_label(form, "Add your own buttons to this page. Each one opens a page of the game (Shop, Map, Battle...) and can have its own picture, icon, sound and effects.")
	var xs := _extras()
	for i in xs.size():
		var ii := i
		_btn(form, "%d. %s" % [i + 1, String(xs[i].get("text", "Button"))], func():
			item = "x%d" % ii
			_reselect())
	_btn(form, "＋ Add a button", func():
		var n := 0
		for x in _extras():
			n = maxi(n, int(x.get("id", 0)))
		_extras().append({"id": n + 1, "text": "Shop", "go": "_open_shop", "after": "end"})
		item = "x%d" % (_extras().size() - 1)
		_changed()
		_reselect())

func _form_extra(i: int) -> void:
	var xs := _extras()
	if i >= xs.size():
		return
	var e: Dictionary = xs[i]
	var id := int(e.get("id", i + 1))
	_head(form, "Extra button %d" % (i + 1))
	var g := _grid()
	_line(g, "Words (English)", String(e.get("text", "")), "Shop", func(t): _put(e, "text", t))
	var gi := 0
	var names := []
	for k in PageCfg.GO.size():
		names.append(PageCfg.GO[k][0])
		if String(PageCfg.GO[k][1]) == String(e.get("go", "")):
			gi = k
	_pick(g, "Opens", names, gi, func(k): _put(e, "go", String(PageCfg.GO[k][1])))
	var after := [["end", "At the end of the page"]]
	for p in PageCfg.PARTS[pg]:
		if not String(p[0]) in ["close", "watch", "title", "number"]:
			after.append([String(p[0]), "After: " + String(p[1])])
	var ai := 0
	var anames := []
	for k in after.size():
		anames.append(after[k][1])
		if String(after[k][0]) == String(e.get("after", "end")):
			ai = k
	_pick(g, "Where", anames, ai, func(k): _put(e, "after", String(after[k][0])))
	_spin(g, "Width", e, "w", 190, 60, 600, 2)
	_spin(g, "Height", e, "h", 52, 24, 160, 1)
	_spin(g, "Move right / left (px)", e, "x", 0, -600, 600, 1)
	_spin(g, "Move down / up (px)", e, "y", 0, -600, 600, 1)
	_check(form, "Hide this button", bool(e.get("hide", false)), func(on): _put(e, "hide", true if on else null))
	_color(e, "col", "Words colour")
	_pic(e, "pic", "Button picture", "x%d_pic" % id, "btn", 1, "%s/claim/pic" % pg if pg == "daily" else "levelup/continue/pic")
	g = _grid()
	_spin(g, "Button picture corner size (px)", e, "m", 16, 2, 120, 1)
	_pic(e, "icon", "Icon beside the words", "x%d_icon" % id, "icon", 1, "icon")
	g = _grid()
	_spin(g, "Icon size", e, "icon_w", 30, 12, 96, 1)
	_fx(e)
	_sound(e, "snd", "Sound when pressed", "x%d" % id)
	var del := _btn(form, "Delete this button", func():
		_extras().remove_at(i)
		item = "extras"
		_changed()
		_reselect())
	del.modulate = Color(1, 0.6, 0.55)

## Press effect and looping effect pickers.
func _fx(e: Dictionary) -> void:
	var g := _grid()
	var taps := ["Game's own"] + PageCfg.TAPS.slice(1) + ["none"]
	var tv := String(e.get("tap", ""))
	_pick(g, "Effect when pressed", taps, 0 if tv == "" else maxi(0, taps.find(tv)), func(k): _put(e, "tap", "" if k == 0 else String(taps[k])))
	var idles := ["Game's own"] + PageCfg.IDLES.slice(1) + ["none"]
	var iv := String(e.get("idle", ""))
	_pick(g, "Looping effect", idles, 0 if iv == "" else maxi(0, idles.find(iv)), func(k): _put(e, "idle", "" if k == 0 else String(idles[k])))

# ---------------- pictures ----------------
## A picture slot: preview, choose, remove, Gemini prompt. white: 0 keep, 1 edges, 2 all.
func _pic(d: Dictionary, k: String, label: String, slot: String, sz: String, white: int, prompt_key: String) -> void:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.19, 0.17, 0.15)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	form.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	var th := TextureRect.new()
	th.custom_minimum_size = Vector2(150, 70)
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	th.texture = _thumb(String(d.get(k, "")))
	h.add_child(th)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var l := Label.new()
	l.text = label + ("" if d.has(k) else "   (game's own)")
	v.add_child(l)
	var r := HBoxContainer.new()
	v.add_child(r)
	var wb := CheckBox.new()
	wb.text = "Take off Gemini's white background"
	wb.button_pressed = white > 0
	_btn(r, "Choose picture...", func():
		_file(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"], func(f: String):
			var dst := ART + pg + "/" + slot + ".png"
			var err := _prep_pic(f, dst, sz, (white if white > 0 else 1) if wb.button_pressed else 0)
			if err != "":
				note.text = err
				return
			_put(d, k, dst)
			_import()
			note.text = "Picture saved in " + dst + ". Preview in game to see it."
			_reselect()))
	if d.has(k):
		_btn(r, "Remove (game's own)", func():
			_put(d, k, null)
			_reselect())
	if prompt_key != "":
		var pk := prompt_key
		_btn(r, "Copy Gemini prompt", func():
			DisplayServer.clipboard_set(String(PROMPTS.get(pk, "")))
			note.text = "Gemini prompt copied. Paste it in your Gemini chat (after the style message).")
	v.add_child(wb)

func _thumb(res: String) -> Texture2D:
	if res == "":
		return null
	var im := EditIO.image(res)
	if im == null or im.is_empty():
		return null
	return ImageTexture.create_from_image(im)

## Read Gemini's picture, take off its white background, cut away empty edges and
## make it the size it shows at in the game; saved as PNG at dst.
func _prep_pic(src: String, dst: String, sz: String, white: int) -> String:
	var im := Image.load_from_file(src)
	if im == null or im.is_empty():
		return "Could not read that picture."
	im.convert(Image.FORMAT_RGBA8)
	if maxi(im.get_width(), im.get_height()) > 1400:
		var f := 1400.0 / maxi(im.get_width(), im.get_height())
		im.resize(int(im.get_width() * f), int(im.get_height() * f), Image.INTERPOLATE_LANCZOS)
	if sz == "bg":
		# a background fills the window: white margins around it would show as white bars
		im = _trim_white(im)
	elif white > 0:
		_clear_white(im, white == 2)
		var used := im.get_used_rect()
		if used.size.x > 2 and used.size.y > 2:
			im = im.get_region(used)
	var mx: Array = SIZE.get(sz, [600, 600])
	var f2 := minf(1.0, minf(float(mx[0]) / im.get_width(), float(mx[1]) / im.get_height()))
	if f2 < 1.0:
		im.resize(maxi(1, int(im.get_width() * f2)), maxi(1, int(im.get_height() * f2)), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst.get_base_dir()))
	if im.save_png(EditIO.fs_w(dst)) != OK:
		return "Could not save " + dst
	return ""

## The picture without the plain white margins around it.
func _trim_white(im: Image) -> Image:
	var probe: Image = im.duplicate()
	_clear_white(probe, false)
	var w := probe.get_width()
	var h := probe.get_height()
	var r := Rect2i(0, 0, w, h)
	# a row or column belongs to the picture when a third of it is not white
	var solid := func(x0: int, y0: int, dx: int, dy: int, n: int) -> bool:
		var c := 0
		for i in range(0, n, 4):
			if probe.get_pixel(x0 + dx * i, y0 + dy * i).a > 0.5:
				c += 4
		return c * 3 > n
	while r.size.y > 8 and not solid.call(0, r.position.y, 1, 0, w):
		r.position.y += 1
		r.size.y -= 1
	while r.size.y > 8 and not solid.call(0, r.end.y - 1, 1, 0, w):
		r.size.y -= 1
	while r.size.x > 8 and not solid.call(r.position.x, 0, 0, 1, h):
		r.position.x += 1
		r.size.x -= 1
	while r.size.x > 8 and not solid.call(r.end.x - 1, 0, 0, 1, h):
		r.size.x -= 1
	return im.get_region(r) if r.size.x > 8 and r.size.y > 8 else im

## White and near-white pixels become see-through: the ones joined to the picture's
## edge (all = false), or every one (all = true, for frames with a white inside).
func _clear_white(im: Image, all: bool) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var px := im.get_data()
	var is_w := func(i: int) -> bool:
		var r := px[i * 4]
		var g := px[i * 4 + 1]
		var b := px[i * 4 + 2]
		return mini(r, mini(g, b)) >= 228 and maxi(r, maxi(g, b)) - mini(r, mini(g, b)) < 28
	if all:
		for i in w * h:
			if is_w.call(i):
				px[i * 4 + 3] = 0
	else:
		var seen := PackedByteArray()
		seen.resize(w * h)
		var stack := PackedInt32Array()
		for x in w:
			stack.append(x)
			stack.append((h - 1) * w + x)
		for y in h:
			stack.append(y * w)
			stack.append(y * w + w - 1)
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			if seen[i] == 1:
				continue
			seen[i] = 1
			if not is_w.call(i):
				continue
			px[i * 4 + 3] = 0
			var x := i % w
			var y := i / w
			if x > 0: stack.append(i - 1)
			if x < w - 1: stack.append(i + 1)
			if y > 0: stack.append(i - w)
			if y < h - 1: stack.append(i + w)
	im.set_data(w, h, false, Image.FORMAT_RGBA8, px)

# ---------------- sounds ----------------
func _sound(d: Dictionary, k: String, label: String, slot: String) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	form.add_child(r)
	var l := Label.new()
	l.text = label + ": " + (String(d[k]).get_file() if d.has(k) else "game's own")
	l.custom_minimum_size.x = 380
	r.add_child(l)
	_btn(r, "Choose MP3/OGG/WAV...", func():
		_file(["*.mp3, *.ogg, *.wav ; Sounds"], func(f: String):
			var ext := f.get_extension().to_lower()
			var dst := SND + pg + "/" + slot + "." + ext
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst.get_base_dir()))
			for old in ["mp3", "ogg", "wav"]:
				var op := ProjectSettings.globalize_path(SND + pg + "/" + slot + "." + old)
				if old != ext and FileAccess.file_exists(op):
					DirAccess.remove_absolute(op)
			if DirAccess.copy_absolute(f, EditIO.fs_w(dst)) != OK:
				note.text = "Could not copy the sound."
				return
			_put(d, k, dst)
			_import()
			_reselect()))
	if d.has(k):
		_btn(r, "▶ Play", func():
			player.stream = PageCfg.stream(String(d[k]))
			player.play())
		_btn(r, "Remove", func():
			_put(d, k, null)
			_reselect())

# ---------------- save, preview ----------------
func _save() -> void:
	var txt := "## Written by the Rig Editor's Pages window (tools/page_editor.gd). PageCfg reads it\n"
	txt += "## and the Daily rewards window, the level-up page and the level bar apply it.\n"
	txt += "## Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst E := " + JSON.stringify(_clean(ed), "\t", false) + "\n"
	var f := EditIO.open_write(PageCfg.EDITS_PATH)
	if f == null:
		note.text = "Could not write " + PageCfg.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	dirty = false
	save_btn.text = "Save pages"
	note.text = "Saved. Preview in game, then upload with \"Save all + upload to GitHub\"."

## Saves, waits for new pictures to be imported, then opens the game on this page.
func _preview() -> void:
	_save()
	if imp != null:
		preview_wait = pg
		note.text = "Getting the new pictures ready, the game opens in a moment..."
		return
	_launch(pg)

func _launch(p: String) -> void:
	if EditIO.web():  # the browser: back to the game (it reads the saved pages)
		WebTools.back_to_game()
		return
	var proj := ProjectSettings.globalize_path("res://")
	var pid := OS.create_process(OS.get_executable_path(), ["--path", proj, "--", "--page-preview", p])
	note.text = "Opening the game on the %s (nothing is saved there). Close it when done." % String(PageCfg.PAGE_NAMES[p]) if pid > 0 else "Could not open the game."

func _import() -> void:
	if EditIO.web():  # the browser reads new files straight away, nothing to import
		return
	if imp != null:
		imp_again = true
		return
	var proj := ProjectSettings.globalize_path("res://")
	imp = Thread.new()
	imp.start(func(): OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], [], true))

## JSON keeps whole numbers as whole numbers in the saved file.
func _clean(v):
	if v is Dictionary:
		var o := {}
		for k in v:
			var c = _clean(v[k])
			if c is Dictionary and c.is_empty() and k != "E":
				continue
			o[k] = c
		return o
	if v is Array:
		return v.map(func(x): return _clean(x))
	if v is float and is_equal_approx(v, roundf(v)):
		return int(v)
	return v

func _close() -> void:
	if dirty:
		_save()
	preview_wait = ""
	if imp != null:
		imp.wait_to_finish()
		imp = null
	PageCfg.forget()
	queue_free()

# ---------------- small UI helpers ----------------
func _head(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	box.add_child(l)

func _label(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	box.add_child(l)

func _small(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	box.add_child(l)

func _btn(box: Control, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	form.add_child(g)
	return g

func _field(g: GridContainer, t: String, c: Control) -> void:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 260
	g.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(c)

func _line(g: GridContainer, t: String, val: String, ph: String, cb: Callable) -> LineEdit:
	var le := LineEdit.new()
	le.text = val
	le.placeholder_text = ph
	le.text_changed.connect(cb)
	_field(g, t, le)
	return le

func _pick(g: GridContainer, t: String, items: Array, sel: int, cb: Callable) -> OptionButton:
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(String(it))
	ob.select(clampi(sel, 0, items.size() - 1))
	ob.item_selected.connect(cb)
	_field(g, t, ob)
	return ob

## A number field; the default value is not saved (the game's own stays).
func _spin(g: GridContainer, t: String, d: Dictionary, k: String, def: float, lo: float, hi: float, step: float) -> SpinBox:
	var sp := SpinBox.new()
	sp.min_value = lo
	sp.max_value = hi
	sp.step = step
	sp.value = float(d.get(k, def))
	sp.value_changed.connect(func(v): _put(d, k, null if is_equal_approx(v, def) else v))
	_field(g, t, sp)
	return sp

func _check(box: Control, t: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = t
	c.button_pressed = on
	c.toggled.connect(cb)
	box.add_child(c)
	return c

func _color(d: Dictionary, k: String, t: String) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	form.add_child(r)
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 260
	r.add_child(l)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(90, 28)
	cp.color = Color(String(d[k])) if d.has(k) else Color(1, 0.85, 0.45)
	cp.color_changed.connect(func(c): _put(d, k, "#" + c.to_html(false)))
	r.add_child(cp)
	var st := Label.new()
	st.text = "" if d.has(k) else "(game's own)"
	r.add_child(st)
	if d.has(k):
		_btn(r, "Game's own", func():
			_put(d, k, null)
			_reselect())

func _file(filters: Array, cb: Callable) -> void:
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(filters)
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
