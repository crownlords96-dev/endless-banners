## Weapons list: opened from the Rig Editor ("Weapons list..." button).
## Shows every signature weapon (Data.SWORDS + Data.ARMORY) and the ones Yahya
## added. Pick one to change its name, type, picture, stats, element and
## special effect, add new weapons, hide weapons from the game, and try a
## weapon in the current character's hand. Save writes scripts/weapon_edits.gd,
## which Data.build_weapons applies on top of the built-in lists.
extends Window

const EDITS_PATH := "res://scripts/weapon_edits.gd"
const PIC_DIR := "res://assets/art/weapons_custom"
const CLASSES := ["knight", "infantry", "spears", "shooters", "armored"]
const STATS := [["atk", "Attack"], ["hp", "Health"], ["def", "Defense"], ["crit", "Crit chance %"],
	["cd", "Crit damage %"], ["skill", "Skill %"], ["guard", "Guard %"], ["leech", "Life steal %"],
	["gold", "Gold find %"], ["start", "Start energy"]]
const STATES := ["worn", "broken", "repaired", "blood", "bones"]

var host: Node          # the Rig Editor (for "Try in hand" and upload)
var ed := {}            # working copy of weapon_edits.gd W
var dirty := false
var cur := ""           # selected weapon id
var ids: Array = []     # ids shown in the list, in order
var loading := false    # filling the form: ignore change signals

var cls_filter := OptionButton.new()
var search := LineEdit.new()
var wlist := ItemList.new()
var pic := TextureRect.new()
var states_row := HBoxContainer.new()
var f_id := LineEdit.new()
var f_name := LineEdit.new()
var f_cls := OptionButton.new()
var f_civ := LineEdit.new()
var f_col := ColorPickerButton.new()
var f_el := OptionButton.new()
var f_uq := OptionButton.new()
var f_mo := OptionButton.new()
var f_fx := LineEdit.new()
var f_fd := TextEdit.new()
var f_d := TextEdit.new()
var f_st := {}          # stat key -> SpinBox
var f_price := SpinBox.new()
var f_shop := CheckBox.new()
var f_show := CheckBox.new()
var f_hand := CheckBox.new()
var note := Label.new()
var del_btn := Button.new()
var reset_btn := Button.new()
var save_btn := Button.new()

func _ready() -> void:
	title = "Weapons list"
	size = Vector2i(1120, 880)
	wrap_controls = false
	close_requested.connect(_close)
	ed = _read_edits()
	_clean_pictures()
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.14, 0.17)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 10
	root.offset_top = 10
	root.offset_right = -10
	root.offset_bottom = -10
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	# ---- left: the list ----
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 330
	root.add_child(left)
	cls_filter.add_item("All weapons")
	for c in CLASSES:
		cls_filter.add_item(_kind(c))
	cls_filter.item_selected.connect(func(_i): _fill())
	left.add_child(cls_filter)
	search.placeholder_text = "Search by name..."
	search.text_changed.connect(func(_t): _fill())
	left.add_child(search)
	wlist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wlist.fixed_icon_size = Vector2i(28, 28)
	wlist.item_selected.connect(func(i): _select(String(ids[i])))
	left.add_child(wlist)
	var row := HBoxContainer.new()
	left.add_child(row)
	_btn(row, "Add new", _add_new)
	_btn(row, "Copy", _copy)
	del_btn = _btn(row, "Delete", _delete)

	# ---- right: the form ----
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)

	var top := HBoxContainer.new()
	form.add_child(top)
	pic.custom_minimum_size = Vector2(150, 150)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(pic)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tcol)
	_btn(tcol, "Change picture...", _pick_picture)
	_btn(tcol, "Try in hand (current character)", _try_hand)
	f_hand.text = "Show in the hero's hand in the game"
	f_hand.toggled.connect(func(on): _put("hand", true if on else null))
	tcol.add_child(f_hand)
	f_show.text = "Show in the game"
	f_show.toggled.connect(_set_shown)
	tcol.add_child(f_show)
	var sl := Label.new()
	sl.text = "State pictures (worn, broken, repaired, blood, bones):"
	sl.add_theme_font_size_override("font_size", 12)
	tcol.add_child(sl)
	tcol.add_child(states_row)

	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	form.add_child(g)
	f_id.editable = false
	_field(g, "Id", f_id)
	f_name.text_changed.connect(func(t): _put("n", t))
	_field(g, "Name", f_name)
	for c in CLASSES:
		f_cls.add_item("%s (%s)" % [_kind(c), c.capitalize()])
	f_cls.item_selected.connect(func(i): _set_cls(CLASSES[i]))
	_field(g, "Type", f_cls)
	f_civ.text_changed.connect(func(t): _put("civ", t))
	_field(g, "Civilisation", f_civ)
	f_col.custom_minimum_size.y = 28
	f_col.color_changed.connect(func(c): _put("c", "#" + c.to_html(false)))
	_field(g, "Colour", f_col)
	f_el.add_item("None")
	for e in Data.ELEM_ORDER:
		f_el.add_item(String(Data.ELEM[e]["n"]) + "  -  " + String(Data.ELEM[e]["fx"]))
	f_el.item_selected.connect(func(i): _put("el", null if i == 0 else Data.ELEM_ORDER[i - 1]))
	_field(g, "Element", f_el)
	f_uq.add_item("None")
	for k in Data.UQ:
		f_uq.add_item(String(Data.UQ[k]["n"]) + "  -  " + String(Data.UQ[k]["d"]))
	f_uq.item_selected.connect(func(i): _put("uq", null if i == 0 else Data.UQ.keys()[i - 1]))
	_field(g, "Special effect", f_uq)
	f_mo.add_item("Automatic (from element / effect)")
	for m in _motions():
		f_mo.add_item(m.capitalize())
	f_mo.item_selected.connect(func(i): _put("mo", null if i == 0 else _motions()[i - 1]))
	_field(g, "Armory entrance", f_mo)
	f_fx.text_changed.connect(func(t): _put("fx", t))
	_field(g, "Effect name", f_fx)
	f_fd.custom_minimum_size.y = 60
	f_fd.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	f_fd.text_changed.connect(func(): _put("fd", f_fd.text))
	_field(g, "Effect text", f_fd)
	f_d.custom_minimum_size.y = 60
	f_d.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	f_d.text_changed.connect(func(): _put("d", f_d.text))
	_field(g, "Story", f_d)
	f_price.max_value = 1000000
	f_price.step = 50
	f_price.value_changed.connect(func(v): _put("gold", null if v <= 0 else int(v)))
	_field(g, "Price (gold, 0 = auto)", f_price)
	f_shop.text = "Store only (Crown Treasury, Infantry)"
	f_shop.toggled.connect(func(on): _put("shop", true if on else null))
	_field(g, "", f_shop)

	var stl := Label.new()
	stl.text = "Stats"
	stl.add_theme_font_size_override("font_size", 16)
	form.add_child(stl)
	var sg := GridContainer.new()
	sg.columns = 4
	form.add_child(sg)
	for s in STATS:
		var sb := SpinBox.new()
		sb.min_value = -100
		sb.max_value = 1000
		sb.step = 1
		sb.value_changed.connect(func(_v): _set_stats())
		f_st[s[0]] = sb
		_field(sg, s[1], sb)

	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	form.add_child(note)
	var brow := HBoxContainer.new()
	form.add_child(brow)
	reset_btn = _btn(brow, "Back to original", _reset)
	save_btn = _btn(brow, "Save weapons", _save)
	save_btn.custom_minimum_size = Vector2(150, 40)
	if host != null and host.has_method("_upload"):
		_btn(brow, "Save + upload to GitHub", func():
			_save()
			host._upload())
	_btn(brow, "Close", _close)

	Data.build_weapons(ed)
	_fill()
	if not ids.is_empty():
		wlist.select(0)
		_select(String(ids[0]))
	popup_centered()

# ---------------- data ----------------
func _read_edits() -> Dictionary:
	var w: Dictionary = Data.weapon_edits().duplicate(true)
	for k in ["edit", "add", "hide"]:
		if not w.has(k):
			w[k] = {} if k == "edit" else []
	return w

func _kind(c: String) -> String:
	return String(Data.ARM_KIND.get(c, c))

func _motions() -> Array:
	return load("res://scripts/arm_stage.gd").get_script_constant_map()["MOTIONS"]

## The built-in weapon (with "cls"), or {} for one added in the editor.
func _orig(id: String) -> Dictionary:
	for w in Data.SWORDS:
		if w["id"] == id:
			var o: Dictionary = w.duplicate(true)
			o["cls"] = "infantry"
			return o
	for c in Data.ARMORY:
		for w in Data.ARMORY[c]:
			if w["id"] == id:
				var o: Dictionary = w.duplicate(true)
				o["cls"] = c
				return o
	return {}

func _added(id: String) -> Dictionary:
	for w in ed["add"]:
		if String(w["id"]) == id:
			return w
	return {}

## The weapon as the game will see it (with "cls").
func _cur(id: String) -> Dictionary:
	var a := _added(id)
	if not a.is_empty():
		return a.duplicate(true)
	var o := _orig(id)
	var e: Dictionary = ed["edit"].get(id, {})
	for k in e:
		if e[k] == null:
			o.erase(k)
		else:
			o[k] = e[k]
	return o

func _all_ids() -> Array:
	var out := []
	for c in CLASSES:
		var src: Array = Data.SWORDS if c == "infantry" else Data.ARMORY.get(c, [])
		for w in src:
			out.append(String(w["id"]))
		for w in ed["add"]:
			if String(w.get("cls", "")) == c:
				out.append(String(w["id"]))
	return out

func _put(k: String, v) -> void:
	if loading or cur == "":
		return
	if v is String and v == "" and k != "n":
		v = null
	var a := _added(cur)
	if not a.is_empty():
		if v == null:
			a.erase(k)
		else:
			a[k] = v
	else:
		var o := _orig(cur)
		var e: Dictionary = ed["edit"].get(cur, {})
		if (v == null and not o.has(k)) or (v != null and o.has(k) and str(o[k]) == str(v)):
			e.erase(k)
		else:
			e[k] = v
		if e.is_empty():
			ed["edit"].erase(cur)
		else:
			ed["edit"][cur] = e
	_changed()
	if k in ["n", "hand", "shop"]:
		_refresh_row()

func _set_stats() -> void:
	if loading:
		return
	var st := {}
	for k in f_st:
		var v := (f_st[k] as SpinBox).value
		if v != 0:
			st[k] = int(v)
	_put("st", st)

func _set_shown(on: bool) -> void:
	if loading or cur == "":
		return
	if on:
		ed["hide"].erase(cur)
	elif not ed["hide"].has(cur):
		ed["hide"].append(cur)
	_changed()
	_refresh_row()

func _set_cls(c: String) -> void:
	if loading or cur == "":
		return
	var a := _added(cur)
	if a.is_empty():
		note.text = "Built-in weapons keep their type. Use Copy to make one of another type."
		_fill_form()
		return
	a["cls"] = c
	_changed()
	_fill()

func _changed() -> void:
	dirty = true
	save_btn.text = "Save weapons *"
	Data.build_weapons(ed)

func _new_id(base: String) -> String:
	var b := base.to_lower().strip_edges().replace(" ", "_")
	var re := RegEx.create_from_string("[^a-z0-9_]")
	b = re.sub(b, "", true)
	if b == "":
		b = "weapon"
	var id := b
	var n := 2
	while id in _all_ids():
		id = "%s_%d" % [b, n]
		n += 1
	return id

# ---------------- list ----------------
func _fill() -> void:
	wlist.clear()
	ids.clear()
	var want := "" if cls_filter.selected <= 0 else String(CLASSES[cls_filter.selected - 1])
	var q := search.text.strip_edges().to_lower()
	for id in _all_ids():
		var w := _cur(id)
		if want != "" and String(w["cls"]) != want:
			continue
		if q != "" and not String(w.get("n", "")).to_lower().contains(q) and not id.contains(q):
			continue
		ids.append(id)
		wlist.add_item(_row_text(id, w), _tex(id, w))
		_row_col(wlist.item_count - 1, id)
	var i := ids.find(cur)
	if i >= 0:
		wlist.select(i)
		wlist.ensure_current_is_visible()

func _row_text(id: String, w: Dictionary) -> String:
	var t := String(w.get("n", id))
	if not _added(id).is_empty():
		t = "+ " + t
	if w.get("shop", false):
		t += "  [Store]"
	return "%s  (%s)" % [t, _kind(String(w["cls"]))]

func _row_col(i: int, id: String) -> void:
	wlist.set_item_custom_fg_color(i, Color(0.55, 0.55, 0.58) if id in ed["hide"] else Color(0.95, 0.95, 0.95))

func _refresh_row() -> void:
	var i := ids.find(cur)
	if i < 0:
		return
	var w := _cur(cur)
	wlist.set_item_text(i, _row_text(cur, w))
	wlist.set_item_icon(i, _tex(cur, w))
	_row_col(i, cur)

func _select(id: String) -> void:
	cur = id
	note.text = ""
	_fill_form()

func _fill_form() -> void:
	if cur == "":
		return
	loading = true
	var w := _cur(cur)
	var added := not _added(cur).is_empty()
	f_id.text = cur
	f_name.text = String(w.get("n", ""))
	f_cls.select(CLASSES.find(String(w["cls"])))
	f_cls.disabled = not added
	f_civ.text = String(w.get("civ", ""))
	f_col.color = Color(String(w.get("c", "#ffffff")))
	f_el.select(0 if not w.has("el") else Data.ELEM_ORDER.find(String(w["el"])) + 1)
	f_uq.select(0 if not w.has("uq") else Data.UQ.keys().find(String(w["uq"])) + 1)
	f_mo.select(0 if not w.has("mo") else _motions().find(String(w["mo"])) + 1)
	f_fx.text = String(w.get("fx", ""))
	f_fd.text = String(w.get("fd", ""))
	f_d.text = String(w.get("d", ""))
	f_price.value = int(w.get("gold", 0))
	f_shop.button_pressed = bool(w.get("shop", false))
	f_shop.disabled = String(w["cls"]) != "infantry"
	f_show.button_pressed = not (cur in ed["hide"])
	f_hand.button_pressed = bool(w.get("hand", false)) or String(w["cls"]) == "infantry"
	f_hand.disabled = String(w["cls"]) == "infantry"
	var st: Dictionary = w.get("st", {})
	for k in f_st:
		(f_st[k] as SpinBox).value = float(st.get(k, 0))
	pic.texture = _tex(cur, w)
	_fill_states(w)
	del_btn.disabled = not added
	reset_btn.disabled = added or not ed["edit"].has(cur)
	loading = false

func _fill_states(w: Dictionary) -> void:
	for c in states_row.get_children():
		c.queue_free()
	var icon := _icon_path(cur, w)
	var key := icon.get_file().get_basename()
	var dir := icon.get_base_dir() + "/states/"
	var any := false
	for s in STATES:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(44, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.tooltip_text = s
		tr.texture = _load_tex(dir + "%s_%s.png" % [key, s])
		any = any or tr.texture != null
		states_row.add_child(tr)
	if not any:
		for c in states_row.get_children():
			c.queue_free()
		var l := Label.new()
		l.text = "none yet"
		l.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		states_row.add_child(l)

func _icon_path(id: String, w: Dictionary) -> String:
	if w.has("icon"):
		return String(w["icon"])
	if String(w["cls"]) == "infantry":
		var i := 0
		for x in Data.SWORDS:
			i += 1
			if x["id"] == id:
				return "res://assets/art/swords/sword_%02d.png" % i
	return "res://assets/art/armory/%s.png" % id

func _tex(id: String, w: Dictionary) -> Texture2D:
	return _load_tex(_icon_path(id, w))

## Loads imported pictures, and new ones straight from disk before Godot imports them.
func _load_tex(p: String) -> Texture2D:
	var o := EditIO.tex(p)
	if o != null:
		return o
	if ResourceLoader.exists(p):
		return load(p)
	var g := ProjectSettings.globalize_path(p)
	if not FileAccess.file_exists(g):
		return null
	var img := Image.load_from_file(g)
	return null if img == null else ImageTexture.create_from_image(img)

# ---------------- buttons ----------------
func _add_new() -> void:
	var c := "infantry" if cls_filter.selected <= 0 else String(CLASSES[cls_filter.selected - 1])
	var id := _new_id("new_" + _kind(c).to_lower().trim_suffix("s"))
	ed["add"].append({"id": id, "cls": c, "n": "New " + _kind(c).trim_suffix("s"), "civ": "", "c": "#d0d0d8",
		"st": {"atk": 4}, "fx": "", "fd": "", "d": ""})
	_after_add(id)
	note.text = "New weapon added. Give it a name, a picture and its effects, then Save."

func _copy() -> void:
	if cur == "":
		return
	var w := _cur(cur)
	var id := _new_id(cur + "_copy")
	w["id"] = id
	w["n"] = String(w.get("n", "")) + " (copy)"
	if not w.has("icon"):
		w["icon"] = _icon_path(cur, _cur(cur))
	ed["add"].append(w)
	_after_add(id)
	note.text = "Copied. You can change its type too."

func _after_add(id: String) -> void:
	cur = id
	_changed()
	_fill()
	_fill_form()

func _delete() -> void:
	var a := _added(cur)
	if a.is_empty():
		note.text = "Built-in weapons can't be deleted: untick \"Show in the game\" to hide one."
		return
	ed["add"].erase(a)
	ed["hide"].erase(cur)
	cur = ""
	_changed()
	_fill()
	if not ids.is_empty():
		wlist.select(0)
		_select(String(ids[0]))

func _reset() -> void:
	ed["edit"].erase(cur)
	_changed()
	_fill_form()
	_refresh_row()

func _pick_picture() -> void:
	if cur == "":
		return
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	d.use_native_dialog = true
	d.file_selected.connect(_use_picture)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))

## Copies the picture into assets/art/weapons_custom/<id>.png (at most 256 px)
## and imports it so the game can load it.
func _use_picture(f: String) -> void:
	var img := Image.load_from_file(f)
	if img == null:
		note.text = "Could not open that picture."
		return
	var keyed := _green_key(img)
	if keyed != null:
		img = keyed
	var big := maxi(img.get_width(), img.get_height())
	if big > 256:
		var k := 256.0 / big
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PIC_DIR))
	var p := "%s/%s.png" % [PIC_DIR, cur]
	if img.save_png(EditIO.fs_w(p)) != OK:
		note.text = "Could not save the picture."
		return
	_put("icon", p)
	pic.texture = ImageTexture.create_from_image(img)
	_refresh_row()
	# import in the background so the game finds it next run
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
	note.text = ("Green background removed. " if keyed != null else "") + "Picture set. Press Save weapons."

## Pictures added before the green screen was removed automatically: clean
## them once (same file, so the weapon keeps its picture).
func _clean_pictures() -> void:
	var dir := ProjectSettings.globalize_path(PIC_DIR)
	if not DirAccess.dir_exists_absolute(dir):
		return
	var n := 0
	for f in DirAccess.get_files_at(dir):
		if not f.to_lower().ends_with(".png"):
			continue
		var img := Image.load_from_file(dir + "/" + f)
		if img == null:
			continue
		var k := _green_key(img)
		if k != null and k.save_png(dir + "/" + f) == OK:
			n += 1
	if n > 0:
		OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
		note.text = "Green background removed from %d weapon picture(s)." % n

## Gemini pictures come on a green screen: if the corners are green, make the
## green see-through (soft edge), take the green tint off the edges and crop
## to the weapon. Returns null when the picture has no green background.
static func _green_key(src: Image) -> Image:
	var img := src.duplicate() as Image
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var green := 0
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1),
			Vector2i(w / 2, 0), Vector2i(0, h / 2), Vector2i(w - 1, h / 2), Vector2i(w / 2, h - 1)]:
		var p := img.get_pixelv(c)
		if p.a > 0.5 and p.g - maxf(p.r, p.b) > 0.25:
			green += 1
	if green < 5:
		return null
	for y in h:
		for x in w:
			var p := img.get_pixel(x, y)
			var gr := p.g - maxf(p.r, p.b)   # how much greener than the rest
			if gr <= 0.02:
				continue
			if gr >= 0.22:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# edge pixel: part see-through, green taken out
			var a := p.a * clampf(1.0 - (gr - 0.06) / 0.16, 0.0, 1.0)
			img.set_pixel(x, y, Color(p.r, maxf(p.r, p.b), p.b, a))
	var r := img.get_used_rect()
	if r.size.x < 2 or r.size.y < 2:
		return null
	r = r.grow(2).intersection(Rect2i(0, 0, w, h))
	return img.get_region(r)

func _try_hand() -> void:
	if host == null or host.get("rig") == null:
		return
	var t := _tex(cur, _cur(cur))
	if t == null:
		note.text = "This weapon has no picture yet."
		return
	if not host.rig.parts.has("weapon"):
		note.text = "This character has no weapon hand. Pick a side-view hero in the Rig Editor."
		return
	host.rig.set_weapon(t)
	note.text = "In the hand now. Play an animation in the Rig Editor to see it move."

func _save() -> void:
	var txt := "## Written by the Rig Editor's Weapons list (tools/weapon_editor.gd). Data.build_weapons\n"
	txt += "## applies it on top of Data.SWORDS and Data.ARMORY. Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst W := " + JSON.stringify(ed, "\t", false) + "\n"
	var f := EditIO.open_write(EDITS_PATH)
	if f == null:
		note.text = "Could not write " + EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	dirty = false
	save_btn.text = "Save weapons"
	note.text = "Saved. The game uses these weapons from its next run."

func _close() -> void:
	if dirty:
		note.text = "You have unsaved changes: press Save weapons (or Close again to drop them)."
		dirty = false
		return
	Data.build_weapons()
	queue_free()

# ---------------- ui helpers ----------------
func _btn(box: Control, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func _field(g: Control, t: String, c: Control) -> void:
	var l := Label.new()
	l.text = t
	g.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(c)
