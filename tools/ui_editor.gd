## Buttons page: opened from the Rig Editor ("Buttons page..." button).
## Edit every button of the main page (lobby) and of the Settings window:
## show/hide, words, place (move), size, text size and colours, the plate
## (gold tints, your own picture, or a drawn style), the icon (replace it, or
## add one to a button without), its size and side, the press / idle / appear
## effects and the press sound (a game sound or your own MP3).
## Gemini: copy a ready prompt, paste Gemini's answer (a small JSON style) and
## the button changes. The preview on the right is the real game button code;
## "Try in the game" saves and opens the game itself, before uploading.
## Save writes scripts/ui_edits.gd; pictures go to assets/art/ui_custom and
## sounds to assets/sfx/ui_custom (both uploaded by "Save all + upload").
extends Window

const PIC_DIR := "res://assets/art/ui_custom"
const SND_DIR := "res://assets/sfx/ui_custom"
const PV_SIZE := Vector2i(720, 405)

var host: Node
var ed := {}
var dirty := false
var page := "lobby"
var key := ""
var keys: Array = []     # [[key, shown name]] of the page
var loading := false

var page_pick := OptionButton.new()
var blist := ItemList.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn := Button.new()
var pv_vp := SubViewport.new()
var pv_root: Control
var pv_btns := {}        # key -> preview Button
var f_head: Font
var f_body: Font
var f_btn: Font
var gem_paste := TextEdit.new()

func _ready() -> void:
	title = "Buttons page: main page and Settings"
	size = Vector2i(1500, 900)
	wrap_controls = false
	close_requested.connect(_close)
	ed = UiCfg.edits().duplicate(true)
	f_head = _pixel("res://assets/fonts/jersey15.ttf")
	f_btn = _pixel("res://assets/fonts/jersey10.ttf")
	f_body = load("res://assets/fonts/pixelify.woff2")
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.13, 0.15)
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

	# left: page + its buttons
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 210
	root.add_child(left)
	_head(left, "Page")
	for p in UiCfg.PAGES:
		page_pick.add_item(String(UiCfg.PAGES[p]))
	page_pick.item_selected.connect(func(i):
		page = String(UiCfg.PAGES.keys()[i])
		key = ""
		_fill_list()
		_preview()
		_form())
	left.add_child(page_pick)
	_head(left, "Buttons")
	blist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	blist.item_selected.connect(func(i): _select(String(keys[i][0])))
	left.add_child(blist)
	_small(left, "✎ = changed   ⦸ = hidden\nTip: tap a button in the preview to pick it.")

	# middle: the picked button's settings
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 500
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)

	# right: live preview
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	_head(right, "Preview (game size 720 x 405)")
	var pvc := SubViewportContainer.new()
	pvc.custom_minimum_size = Vector2(PV_SIZE)
	right.add_child(pvc)
	pv_vp.size = PV_SIZE
	pv_vp.disable_3d = true
	pv_vp.handle_input_locally = true
	pvc.add_child(pv_vp)
	var tr := HBoxContainer.new()
	right.add_child(tr)
	var tg := Button.new()
	tg.text = "▶ Try in the game (saves first)"
	tg.custom_minimum_size = Vector2(0, 40)
	tg.pressed.connect(_try_game)
	tr.add_child(tg)
	_small(right, "The preview shows every menu button (the game hides Arena and Event until they open, and adds red ! badges). " +
		"Press effects play here too; the sparkles and coins of some effects only show in the game.")

	var bottom := HBoxContainer.new()
	outer.add_child(bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.text = "Pick a button. Upload with the Rig Editor's \"Save all + upload to GitHub\"."
	bottom.add_child(note)
	save_btn.text = "Save buttons"
	save_btn.custom_minimum_size = Vector2(200, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)

	_fill_list()
	_preview()
	_form()

func _pixel(path: String) -> FontFile:
	var f := (load(path) as FontFile).duplicate() as FontFile
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f

# ---------------------------------------------------------------- data
func _keys_of(p: String) -> Array:
	var out: Array = []
	if p == "lobby":
		out.append(["_panel", "▣ Whole menu (place, width, columns)"])
		for it in UiCfg.LOBBY_MENU:
			out.append([String(it[1]), String(it[1])])
		out.append(["Battle", "BATTLE (big button)"])
	else:
		for it in UiCfg.SETTINGS:
			out.append([String(it[0]), String(it[1])])
	return out

func _sp() -> Dictionary:
	if not ed.has(page):
		ed[page] = {}
	if not ed[page].has(key):
		ed[page][key] = {}
	return ed[page][key]

func _cur(k: String, def):
	return ed.get(page, {}).get(key, {}).get(k, def)

## Change one field ("" / 0 / false = back to the game's own) and refresh.
func _put(k: String, v, refresh_form := false) -> void:
	if loading or key == "":
		return
	var s := _sp()
	if v == null or (v is String and v == "") or (v is bool and not v) or ((v is int or v is float) and v == 0 and k not in ["db"]):
		s.erase(k)
	else:
		s[k] = v
	if s.is_empty():
		ed[page].erase(key)
	_changed()
	if refresh_form:
		_form()

func _changed() -> void:
	dirty = true
	save_btn.text = "Save buttons *"
	_fill_list()
	_preview()

func _fill_list() -> void:
	keys = _keys_of(page)
	blist.clear()
	for k in keys:
		var s: Dictionary = ed.get(page, {}).get(String(k[0]), {})
		var mark := ""
		if bool(s.get("hide", false)):
			mark = "⦸ "
		elif not s.is_empty():
			mark = "✎ "
		blist.add_item(mark + String(k[1]))
		if String(k[0]) == key:
			blist.select(blist.item_count - 1)

func _select(k: String) -> void:
	key = k
	_fill_list()
	_form()

# ---------------------------------------------------------------- form
func _form() -> void:
	for c in form.get_children():
		c.queue_free()
	if key == "":
		_head(form, UiCfg.PAGES[page])
		_label(form, "Pick a button on the left or in the preview.\n\n" +
			"Every change shows in the preview at once. \"Try in the game\" saves and opens the game " +
			"on your saved hero's main page (or the Settings window), so you see it for real before uploading.")
		return
	loading = true
	if key == "_panel":
		_panel_form()
		loading = false
		return
	var nm := ""
	for k in keys:
		if String(k[0]) == key:
			nm = String(k[1])
	_head(form, nm)
	var locked := key in ["Battle", "done"]
	if not locked:
		var hb := CheckBox.new()
		hb.text = "Hide this button"
		hb.button_pressed = bool(_cur("hide", false))
		hb.toggled.connect(func(on): _put("hide", on))
		form.add_child(hb)
	else:
		_small(form, "This button can be restyled but not hidden (it is the way %s)." % ("into battle" if key == "Battle" else "out of Settings"))

	_sub("Words")
	var te := LineEdit.new()
	te.placeholder_text = "the game's own words"
	te.text = String(_cur("text", ""))
	te.text_changed.connect(func(t): _put("text", t.strip_edges()))
	form.add_child(te)
	if page == "settings" and key in UiCfg.SWITCHES:
		_small(form, "On/Off is added after your words: \"Music\" shows \"MUSIC: ON\".")
	if page == "lobby" and key != "Battle":
		_small(form, "The lessons still find it by its old name.")
	var r1 := _row()
	_spin(r1, "Text size", "fs", 0, 60)
	_color(r1, "Text colour", "tc")
	_color(r1, "Outline", "oc")

	_sub("Place and size (pixels on the 720 x 405 screen; 0 = the game's own)")
	var r2 := _row()
	_spin(r2, "Move →", "dx", -400, 400)
	_spin(r2, "Move ↓", "dy", -300, 300)
	var r3 := _row()
	_spin(r3, "Width", "w", 0, 600)
	_spin(r3, "Height", "h", 0, 300)

	_sub("Look of the button")
	var sk := OptionButton.new()
	var skins: Array = ["gold"]
	sk.add_item("Gold plate (victory page, the game's own)")
	for s in ShopCfg.SKINS:
		if s != "gold":
			skins.append(s)
			sk.add_item("Gold plate tinted: " + String(ShopCfg.SKINS[s][0]))
	skins.append("pic")
	sk.add_item("My own picture (PNG)")
	skins.append("flat")
	sk.add_item("Drawn style (colours, from Gemini)")
	var cur_sk := String(_cur("skin", "gold"))
	sk.select(maxi(skins.find(cur_sk), 0))
	sk.item_selected.connect(func(i): _put("skin", "" if skins[i] == "gold" else String(skins[i]), true))
	form.add_child(sk)
	if cur_sk == "pic":
		var rp := _row()
		_file_btn(rp, "Upload button picture…", ["*.png ; PNG"], "pic", "")
		_file_btn(rp, "Pressed picture…", ["*.png ; PNG"], "pic_p", "_p")
		_spin(rp, "Corners kept (px)", "pm", 0, 80)
		_small(form, "Corners keep their shape, the middle stretches to the button's size. " + _have("pic") + " " + _have("pic_p"))
	elif cur_sk == "flat":
		var f: Dictionary = _cur("flat", {})
		var rf := _row()
		for fk in [["bg", "Fill"], ["bg_p", "Pressed fill"], ["border", "Border"], ["shadow", "Shadow"]]:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(60, 28)
			cp.color = Color(String(f.get(fk[0], "#8a5a1c" if fk[0] == "bg" else "#f2c35a")))
			var fkey := String(fk[0])
			cp.popup_closed.connect(func():
				var ff: Dictionary = _cur("flat", {}).duplicate()
				ff[fkey] = "#" + cp.color.to_html(true)
				_put("flat", ff))
			var l := Label.new()
			l.text = String(fk[1])
			rf.add_child(l)
			rf.add_child(cp)
		var rf2 := _row()
		for fk in [["bw", "Border width", 0, 12], ["radius", "Round corners", 0, 40], ["ss", "Shadow size", 0, 20]]:
			var l := Label.new()
			l.text = String(fk[1])
			rf2.add_child(l)
			var sb := SpinBox.new()
			sb.min_value = fk[2]
			sb.max_value = fk[3]
			sb.value = int(f.get(fk[0], 2 if fk[0] == "bw" else (10 if fk[0] == "radius" else 4)))
			var fkey := String(fk[0])
			sb.value_changed.connect(func(v):
				var ff: Dictionary = _cur("flat", {}).duplicate()
				ff[fkey] = int(v)
				_put("flat", ff))
			rf2.add_child(sb)

	_sub("Icon")
	var ri := _row()
	_file_btn(ri, "Replace icon / add icon…", ["*.png ; PNG"], "icon", "_icon")
	var rm := Button.new()
	rm.text = "Game's own icon"
	rm.pressed.connect(func(): _put("icon", "", true))
	ri.add_child(rm)
	_small(form, _have("icon") + (" Settings buttons have no icon: an uploaded one is added beside the words." if page == "settings" else ""))
	var ri2 := _row()
	_spin(ri2, "Icon size", "is", 0, 120)
	_pick(ri2, "Icon side", "ip", ["", "left", "right", "top"], ["game's own", "left of the words", "right of the words", "above the words"])

	_sub("Effects")
	var re := _row()
	_pick(re, "On press", "tap", UiCfg.TAPS, [])
	_pick(re, "Always", "idle", UiCfg.IDLES, [])
	var re2 := _row()
	_pick(re2, "On appear", "enter", UiCfg.ENTERS, [])
	var tb := Button.new()
	tb.text = "▶ Try press"
	tb.pressed.connect(_try_press)
	re2.add_child(tb)

	_sub("Sound on press")
	var rs := _row()
	var snd := String(_cur("snd", ""))
	var own := snd.begins_with("res://")
	var names: Array = UiCfg.SOUNDS.duplicate()
	var so := OptionButton.new()
	for n in names:
		so.add_item("game's own (click)" if n == "" else String(n))
	so.add_item("my own sound file")
	so.select(names.size() if own else maxi(names.find(snd), 0))
	so.item_selected.connect(func(i):
		if i < names.size():
			_put("snd", String(names[i]), true)
			UiCfg.play(String(names[i]) if names[i] != "" else "click", float(_cur("db", 0)))
		else:
			_upload(["*.mp3, *.ogg, *.wav ; Sound"], "snd", ""))
	rs.add_child(so)
	_spin(rs, "Loudness (dB)", "db", -30, 10)
	var pb := Button.new()
	pb.text = "♪ Play"
	pb.pressed.connect(func():
		var s := String(_cur("snd", ""))
		UiCfg.play(s if s != "" else "click", float(_cur("db", 0))))
	rs.add_child(pb)
	if own:
		_small(form, "Own sound: " + snd.get_file())

	_gemini()

	_sub("")
	var rr := Button.new()
	rr.text = "↺ Reset this button to the game's own"
	rr.pressed.connect(func():
		ed.get(page, {}).erase(key)
		_changed()
		_form())
	form.add_child(rr)
	loading = false

func _panel_form() -> void:
	_head(form, "Whole menu")
	_label(form, "Moves or widens the gold menu on the right of the main page, with the BATTLE button.")
	var r := _row()
	_spin(r, "Move →", "dx", -500, 100)
	_spin(r, "Move ↓", "dy", -300, 20)
	var r2 := _row()
	_spin(r2, "Width (236)", "w", 0, 700)
	_spin(r2, "Columns (2)", "cols", 0, 4)
	var rr := Button.new()
	rr.text = "↺ Reset"
	rr.pressed.connect(func():
		ed.get(page, {}).erase(key)
		_changed()
		_form())
	form.add_child(rr)

func _have(k: String) -> String:
	var p := String(_cur(k, ""))
	return ("✓ " + p.get_file()) if p != "" else ""

# ---------------------------------------------------------------- Gemini
func _gemini() -> void:
	_sub("Edit with Gemini")
	_small(form, "1. Copy a prompt and send it to Gemini (add a picture of the look you want if you like).\n" +
		"2. Style: paste Gemini's whole answer below and press Apply. Picture prompts: save Gemini's PNG and upload it above.")
	var r := _row()
	var b1 := Button.new()
	b1.text = "Copy style prompt"
	b1.pressed.connect(func():
		DisplayServer.clipboard_set(_style_prompt())
		note.text = "Style prompt copied. Paste it in Gemini, then paste its answer here.")
	r.add_child(b1)
	var b2 := Button.new()
	b2.text = "Copy button picture prompt"
	b2.pressed.connect(func():
		DisplayServer.clipboard_set(_pic_prompt())
		note.text = "Picture prompt copied. Upload Gemini's PNG with \"My own picture\".")
	r.add_child(b2)
	var b3 := Button.new()
	b3.text = "Copy icon prompt"
	b3.pressed.connect(func():
		DisplayServer.clipboard_set(_icon_prompt())
		note.text = "Icon prompt copied. Upload Gemini's PNG with \"Replace icon\".")
	r.add_child(b3)
	gem_paste = TextEdit.new()
	gem_paste.custom_minimum_size = Vector2(0, 110)
	gem_paste.placeholder_text = "Paste Gemini's answer here, e.g. {\"skin\": \"flat\", \"flat\": {\"bg\": \"#7a1f12\", ...}, \"tap\": \"stamp\"}"
	gem_paste.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	form.add_child(gem_paste)
	var ap := Button.new()
	ap.text = "Apply Gemini style"
	ap.pressed.connect(func():
		var st := UiCfg.from_gemini(gem_paste.text)
		if st.has("_err"):
			note.text = String(st["_err"])
			return
		var s := _sp()
		for k in st:
			s[k] = st[k]
		note.text = "Gemini style applied: " + ", ".join(st.keys())
		_changed()
		_form())
	form.add_child(ap)

func _bname() -> String:
	for k in keys:
		if String(k[0]) == key:
			return String(k[1]).replace(": On/Off", "")
	return key

func _style_prompt() -> String:
	var where := "the main menu (lobby) of the game" if page == "lobby" else "the Settings window of the game"
	return """You are styling one button of "Crown 96", a medieval fantasy mobile game in landscape (screen 720 x 405 pixels).
The game's look: warm gold plates with dark brown wood and leather panels, white words with a dark brown outline, a pixel font. All buttons follow the gold victory-page buttons; no falling animations.
The button: "%s" in %s. It is now about %d x %d pixels.
Design a new look for this button that fits the game. Answer with ONE JSON object only, no other text, using only these fields (leave out any you don't change):
{
  "text": "new words (max 20 letters, English)",
  "w": width px, "h": height px,
  "fs": text size (12-36), "tc": "#rrggbb text colour", "oc": "#rrggbb outline colour",
  "skin": one of "gold", "jade", "crimson", "azure", "violet", "silver", "night", "flat",
  "flat": {"bg": "#rrggbb fill", "bg_p": "#rrggbb pressed fill", "border": "#rrggbb", "bw": border width 0-12, "radius": corner round 0-40, "shadow": "#rrggbbaa", "ss": shadow size 0-20},
  "is": icon size px, "ip": "left" | "right" | "top",
  "tap": one of %s,
  "idle": one of %s,
  "enter": one of %s,
  "snd": one of %s, "db": loudness -30 to 10
}
Use "skin": "flat" with "flat" for a fully new colour style, or a tint name to keep the gold plate in another colour.""" % [
		_bname(), where, _size_now().x, _size_now().y,
		JSON.stringify(UiCfg.TAPS.filter(func(x): return x != "")),
		JSON.stringify(UiCfg.IDLES.filter(func(x): return x != "")),
		JSON.stringify(UiCfg.ENTERS.filter(func(x): return x != "")),
		JSON.stringify(UiCfg.SOUNDS.filter(func(x): return x != ""))]

func _pic_prompt() -> String:
	var sz := _size_now()
	return """Draw an empty game button plate (no words, no icon) for "Crown 96", a medieval fantasy mobile game.
Style: like a gold victory-screen button: polished gold rim with small rivets, warm metal shine, dark brown or deep coloured inner panel, soft painted game-UI art (not photo, not 3D render).
Shape: a wide rounded rectangle, about %d x %d (draw it 4 times bigger for detail, same proportions). The 4 corners carry the decoration; the long edges and the middle must be plain so they can stretch.
Background: fully transparent PNG (no green, no checkerboard, no shadow outside the plate). Only one button, centred, filling the picture.
Button: "%s".""" % [maxi(sz.x, 120), maxi(sz.y, 32), _bname()]

func _icon_prompt() -> String:
	return """Draw one small game icon for the "%s" button of "Crown 96", a medieval fantasy mobile game.
Style: like the game's gold menu icons: bold simple shape, gold and warm colours with a dark brown outline, painted game-UI art, readable at 24 x 24 pixels.
Square picture, the icon centred and filling it, fully transparent background PNG (no green, no checkerboard), no words.""" % _bname()

func _size_now() -> Vector2i:
	var b: Button = pv_btns.get(key, null)
	if b != null and is_instance_valid(b):
		return Vector2i(b.size)
	return Vector2i(115, 31)

# ---------------------------------------------------------------- widgets
func _sub(t: String) -> void:
	form.add_child(HSeparator.new())
	if t != "":
		var l := Label.new()
		l.text = t
		l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.5))
		form.add_child(l)

func _row() -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	form.add_child(r)
	return r

func _spin(r: Control, label: String, k: String, lo: int, hi: int) -> void:
	var l := Label.new()
	l.text = label
	r.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.value = float(_cur(k, 0))
	sb.value_changed.connect(func(v): _put(k, int(v)))
	r.add_child(sb)

func _color(r: Control, label: String, k: String) -> void:
	var l := Label.new()
	l.text = label
	r.add_child(l)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(50, 28)
	var c := String(_cur(k, ""))
	cp.color = Color(c) if c != "" else Color.WHITE
	cp.popup_closed.connect(func(): _put(k, "#" + cp.color.to_html(false)))
	r.add_child(cp)
	var x := Button.new()
	x.text = "×"
	x.tooltip_text = "Back to the game's own colour"
	x.pressed.connect(func(): _put(k, "", true))
	r.add_child(x)

func _pick(r: Control, label: String, k: String, vals: Array, names: Array) -> void:
	var l := Label.new()
	l.text = label
	r.add_child(l)
	var ob := OptionButton.new()
	for i in vals.size():
		var n := String(names[i]) if i < names.size() else String(vals[i])
		ob.add_item("game's own" if n == "" else n)
	ob.select(maxi(vals.find(String(_cur(k, ""))), 0))
	ob.item_selected.connect(func(i):
		_put(k, String(vals[i]))
		if k == "tap":
			_try_press())
	r.add_child(ob)

func _file_btn(r: Control, label: String, filters: Array, k: String, suffix: String) -> void:
	var b := Button.new()
	b.text = label
	b.pressed.connect(func(): _upload(filters, k, suffix))
	r.add_child(b)

## Copy a picked file into the game and point the field at it.
func _upload(filters: Array, k: String, suffix: String) -> void:
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(filters)
	d.use_native_dialog = true
	d.file_selected.connect(func(path: String):
		var ext := path.get_extension().to_lower()
		var dir := SND_DIR if k == "snd" else PIC_DIR
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		var dst := "%s/%s_%s%s.%s" % [dir, page, key.to_lower().validate_filename().replace(" ", "_"), suffix, ext]
		var err := DirAccess.copy_absolute(path, EditIO.fs_w(dst))
		if err != OK:
			note.text = "Could not copy the file (%d)." % err
			return
		if k == "snd":
			_put("snd", dst, true)
			UiCfg.play(dst, float(_cur("db", 0)))
		else:
			if k == "pic" or k == "pic_p":
				_sp()["skin"] = "pic"
			_put(k, dst, true)
		note.text = "Added " + dst.get_file())
	add_child(d)
	d.popup_centered(Vector2i(900, 600))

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
	if t.strip_edges() == "":
		return
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	box.add_child(l)

# ---------------------------------------------------------------- preview
func _preview() -> void:
	UiCfg.use(ed)
	if pv_root != null:
		pv_root.queue_free()
	pv_btns = {}
	pv_root = Control.new()
	pv_root.size = Vector2(PV_SIZE)
	var th := Theme.new()
	th.default_font = f_body
	th.default_font_size = 16
	th.set_stylebox("normal", "Button", UiCfg.plate("btn_plate", 24, 18))
	th.set_stylebox("hover", "Button", UiCfg.plate("btn_plate_lit", 24, 18))
	th.set_stylebox("pressed", "Button", UiCfg.plate("btn_plate_pressed", 24, 18))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_font("font", "Button", f_btn)
	th.set_font_size("font_size", "Button", 20)
	for fc in ["font_color", "font_hover_color", "font_focus_color"]:
		th.set_color(fc, "Button", Color("#3a2306"))
	pv_root.theme = th
	pv_vp.add_child(pv_root)
	var civ := "arabia"
	if Data.S != null and String(Data.S.get("civ", "")) != "":
		civ = String(Data.S["civ"])
	var city := "res://assets/art/civs/city_%s.jpg" % civ
	if not ResourceLoader.exists(city):
		city = "res://assets/art/civs/city_arabia.jpg"
	var bg := TextureRect.new()
	bg.texture = UiCfg.tex(city)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(PV_SIZE)
	pv_root.add_child(bg)
	if page == "lobby":
		_pv_lobby()
	else:
		var dim := ColorRect.new()
		dim.color = Color(0.2, 0.21, 0.24, 0.5)
		dim.size = Vector2(PV_SIZE)
		pv_root.add_child(dim)
		_pv_settings()

func _pv_lobby() -> void:
	var pnl := UiCfg.panel("lobby")
	var m := VBoxContainer.new()
	m.anchor_left = 1.0
	m.anchor_right = 1.0
	m.anchor_top = 1.0
	m.anchor_bottom = 1.0
	m.offset_left = -10 - int(pnl.get("w", 236)) + int(pnl.get("dx", 0))
	m.offset_right = -10 + int(pnl.get("dx", 0))
	m.offset_bottom = -10 + int(pnl.get("dy", 0))
	m.grow_vertical = Control.GROW_DIRECTION_BEGIN
	m.add_theme_constant_override("separation", 5)
	pv_root.add_child(m)
	var g := GridContainer.new()
	g.columns = clampi(int(pnl.get("cols", 2)), 1, 4)
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 4)
	m.add_child(g)
	for it in UiCfg.LOBBY_MENU:
		var label := String(it[1])
		var b := Button.new()
		UiCfg.lobby_look(b, String(it[0]), label, f_btn)
		ButtonFx.style(b, "wiggle")
		if UiCfg.hidden("lobby", label):
			b.modulate = Color(1, 1, 1, 0.25)  # hidden: shown faint here only
		g.add_child(UiCfg.apply(b, "lobby", label))
		_pv_hook(b, label)
	var nx := Label.new()
	nx.text = "Next: Bandit Captain"
	nx.add_theme_font_override("font", f_body)
	nx.add_theme_font_size_override("font_size", 12)
	nx.add_theme_color_override("font_color", Color("#fbe9c4"))
	nx.add_theme_color_override("font_outline_color", Color("#2a1608"))
	nx.add_theme_constant_override("outline_size", 4)
	nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add_child(nx)
	var st := Button.new()
	UiCfg.battle_look(st, f_head)
	st.add_theme_font_size_override("font_size", 30)
	ButtonFx.style(st, "stamp", "glow")
	m.add_child(UiCfg.apply(st, "lobby", "Battle"))
	_pv_hook(st, "Battle")

func _pv_settings() -> void:
	var win := PanelContainer.new()
	win.add_theme_stylebox_override("panel", Frames.window())
	win.custom_minimum_size = Vector2(560, 0)
	win.position = Vector2(80, 30)
	pv_root.add_child(win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	win.add_child(v)
	var h := Label.new()
	h.text = "Settings"
	h.add_theme_font_override("font", f_head)
	h.add_theme_font_size_override("font_size", 30)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var rows := [["sound", "vib"], ["stats"], ["swap", "move", "reset"], ["done"]]
	var says := {"sound": "Sound: On", "vib": "Vibration: On", "stats": "Usage stats: On",
		"swap": "Swap left and right", "move": "Move buttons", "reset": "Reset layout", "done": "Done"}
	var alt := ["sound", "vib", "stats", "move", "reset"]
	for i in rows.size():
		if i == 2:
			var bh := Label.new()
			bh.text = "Battle controls"
			bh.add_theme_font_override("font", f_head)
			bh.add_theme_font_size_override("font_size", 20)
			v.add_child(bh)
		var r := HFlowContainer.new()
		r.add_theme_constant_override("h_separation", 8)
		v.add_child(r)
		for k in rows[i]:
			var b := Button.new()
			b.text = UiCfg.text("settings", k, String(says[k])).to_upper()
			b.custom_minimum_size = Vector2(0, 46)
			b.add_theme_stylebox_override("normal", UiCfg.plate("btn_plate" if k in alt else "btn_plate_lit", 24, 18))
			if UiCfg.hidden("settings", k):
				b.modulate = Color(1, 1, 1, 0.25)
			r.add_child(UiCfg.apply(b, "settings", k, false))
			_pv_hook(b, k)

func _pv_hook(b: Button, k: String) -> void:
	pv_btns[k] = b
	b.pressed.connect(func():
		UiCfg.click()
		if key != k:
			_select(k))

func _try_press() -> void:
	var b: Button = pv_btns.get(key, null)
	if b == null or not is_instance_valid(b):
		return
	var fx := String(b.get_meta("fx", ButtonFx.default_tap))
	if fx != "none":
		ButtonFx.tap(b, fx)
	var s := String(_cur("snd", ""))
	UiCfg.play(s if s != "" else "click", float(_cur("db", 0)))

func _try_game() -> void:
	_save()
	if EditIO.web():  # the browser: back to the game (it reads the saved buttons)
		WebTools.back_to_game()
		return
	var args := ["--path", ProjectSettings.globalize_path("res://"), "--", "--ui-try"]
	if page == "settings":
		args.append("settings")
	OS.create_process(OS.get_executable_path(), PackedStringArray(args))
	note.text = "Saved. The game is opening on your hero's %s." % ("Settings window" if page == "settings" else "main page")

# ---------------------------------------------------------------- save
func _save() -> void:
	var txt := "## Written by the Rig Editor's Buttons page (tools/ui_editor.gd). UiCfg reads\n"
	txt += "## it: Yahya's changes to the main page (lobby) and Settings buttons.\n"
	txt += "## Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst E := " + JSON.stringify(_clean(ed), "\t", false) + "\n"
	var f := EditIO.open_write(UiCfg.EDITS_PATH)
	if f == null:
		note.text = "Could not write " + UiCfg.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	dirty = false
	save_btn.text = "Save buttons"
	note.text = "Saved. The game uses these buttons from its next run."

func _clean(v):
	if v is Dictionary:
		var o := {}
		for k in v:
			if v[k] is Dictionary and (v[k] as Dictionary).is_empty():
				continue
			o[k] = _clean(v[k])
		return o
	if v is Array:
		return v.map(func(x): return _clean(x))
	if v is float and is_equal_approx(v, roundf(v)):
		return int(v)
	return v

func _close() -> void:
	if dirty:
		_save()
	UiCfg.forget()
	queue_free()
