## Commander passives: opened from the Rig Editor ("Commander passives..." button).
## Yahya, Dec 19: add the 3 passive skills of a commander by hand. Pick a commander,
## then for each passive (attack, defense, tactic) set its name, what it does (one of
## Passives.KINDS) and its icon: one picture per passive, or the Gemini sheet of 3
## icons on green, cut automatically. Save writes scripts/passive_edits.gd; icons
## go to assets/art/passives/pas_<commander>_<0..2>.png (round, 128 px).
extends Window

var host: Node          # the Rig Editor (its current character is picked first)
var ed := {}            # working copy of passive_edits.gd E
var dirty := false
var who := ""
var whos: Array = []    # [{id, n, cls}]
var loading := false
var kinds: Array = []   # Passives.KINDS keys in a fixed order

var clist := ItemList.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn := Button.new()

func _ready() -> void:
	title = "Commander passives"
	size = Vector2i(1100, 760)
	wrap_controls = false
	close_requested.connect(_close)
	ed = Passives.edits().duplicate(true)
	kinds = Passives.KINDS.keys()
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
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 260
	root.add_child(left)
	_head(left, "Commanders")
	clist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clist.item_selected.connect(func(i): _select(String(whos[i]["id"])))
	left.add_child(clist)
	_small(left, "★ = has its own icons or edits")
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 8)
	scroll.add_child(form)
	var bottom := HBoxContainer.new()
	outer.add_child(bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.text = "Pick a commander. Upload with the Rig Editor's \"Save all + upload to GitHub\"."
	bottom.add_child(note)
	save_btn.text = "Save passives"
	save_btn.custom_minimum_size = Vector2(200, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)
	_fill_list()
	var first := ""
	var cur := String(host.get("rid")) if host != null and host.get("rid") != null else ""
	for c in whos:
		if String(c["id"]) == cur:
			first = cur
	if first == "" and not whos.is_empty():
		first = String(whos[0]["id"])
	if first != "":
		clist.select(_index(first))
		_select(first)

# ---------------- commanders ----------------
func _fill_list() -> void:
	whos.clear()
	var cmd := []
	for id in EditIO.tweaks():
		var g = EditIO.tweaks()[id].get("_game", {})
		if g is Dictionary and String(g.get("role", "")) == "hero" and String(g.get("cls", "")) != "":
			cmd.append({"id": String(id), "n": String(g.get("n", Data.cmdr_name(String(id)))), "cls": String(g["cls"])})
	cmd.sort_custom(func(a, b): return String(a["n"]) < String(b["n"]))
	whos.append_array(cmd)
	for k in Data.ORDER:
		whos.append({"id": "cls:" + String(k), "n": String(Data.CL[k]["n"]) + " (classic hero)", "cls": String(k)})
	_relist()

func _relist() -> void:
	var sel := clist.get_selected_items()
	clist.clear()
	for c in whos:
		var id := String(c["id"])
		var mark := ed.has(id)
		for i in Passives.SLOTS:
			if EditIO.exists(Passives.icon_file(id, i)) or ResourceLoader.exists("res://assets/art/commanders/pas_%s_%d.png" % [id.replace(":", "_"), i]):
				mark = true
		clist.add_item("%s%s  (%s)" % ["★ " if mark else "", c["n"], c["cls"]])
	if not sel.is_empty():
		clist.select(sel[0])

func _index(id: String) -> int:
	for i in whos.size():
		if String(whos[i]["id"]) == id:
			return i
	return -1

func _select(id: String) -> void:
	who = id
	_build()

# ---------------- form ----------------
func _slot(i: int) -> Dictionary:
	if not ed.has(who) or not ed[who] is Dictionary:
		ed[who] = {}
	var c: Dictionary = ed[who]
	if not c.has(str(i)) or not c[str(i)] is Dictionary:
		c[str(i)] = {}
	return c[str(i)]

func _build() -> void:
	for ch in form.get_children():
		ch.queue_free()
	if who == "":
		return
	loading = true
	Passives.use(ed)
	var c: Dictionary = whos[_index(who)]
	_head(form, "%s  ·  %s" % [c["n"], who])
	_small(form, "3 passives: ATTACK, DEFENSE, TACTIC. They open at commander level %d / %d / %d and rank up to 5 with gold heads. Only the commander leading the army uses them." % Passives.PAS_LVL)
	var sheet := Button.new()
	sheet.text = "Sheet of 3 icons (Gemini, green background)..."
	sheet.tooltip_text = "The picture from the passive icon prompt: 3 squares side by side on green. It is cut into the 3 round icons."
	sheet.pressed.connect(func(): _pick(func(src): _sheet(src)))
	form.add_child(sheet)
	form.add_child(HSeparator.new())
	var b := Passives.base(who)
	for i in Passives.SLOTS:
		_row(i, b[i])
		form.add_child(HSeparator.new())
	var reset := Button.new()
	reset.text = "Back to the game's own passives for this commander"
	reset.pressed.connect(func():
		ed.erase(who)
		_changed()
		_build()
		_relist())
	form.add_child(reset)
	loading = false

func _row(i: int, base: Array) -> void:
	var s := _slot(i)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	form.add_child(row)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(72, 72)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = Passives.tex(who, i)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var br := Label.new()
	br.text = Passives.BRANCH[i].to_upper()
	br.custom_minimum_size.x = 80
	br.add_theme_color_override("font_color", Color(Passives.BRANCH_C[i]))
	top.add_child(br)
	var nm := LineEdit.new()
	nm.text = String(s.get("n", ""))
	nm.placeholder_text = String(base[0])
	nm.tooltip_text = "Name shown in the game (English). Empty = " + String(base[0])
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_changed.connect(func(t):
		_slot(i)["n"] = t
		_changed())
	top.add_child(nm)
	var kh := HBoxContainer.new()
	col.add_child(kh)
	var kl := Label.new()
	kl.text = "What it does"
	kl.custom_minimum_size.x = 80
	kh.add_child(kl)
	var ob := OptionButton.new()
	var cur := String(s.get("k", ""))
	if not Passives.KINDS.has(cur):
		cur = String(base[1])
	for j in kinds.size():
		ob.add_item("%s: %s" % [kinds[j], Passives.desc_kind(String(kinds[j]), 1)], j)
		if String(kinds[j]) == cur:
			ob.select(j)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.item_selected.connect(func(j):
		_slot(i)["k"] = String(kinds[j])
		_changed()
		_build())
	kh.add_child(ob)
	_small(col, "Level 1: %s   Level 5: %s" % [Passives.desc_kind(cur, 1), Passives.desc_kind(cur, 5)])
	var ph := HBoxContainer.new()
	col.add_child(ph)
	var pk := Button.new()
	pk.text = "Icon picture..."
	pk.tooltip_text = "One square picture for this passive; it is made round."
	pk.pressed.connect(func(): _pick(func(src): _one(i, src)))
	ph.add_child(pk)
	var rm := Button.new()
	rm.text = "✕ Remove my icon"
	rm.disabled = not EditIO.exists(Passives.icon_file(who, i))
	rm.pressed.connect(func(): _remove_icon(i))
	ph.add_child(rm)

# ---------------- icons ----------------
func _pick(cb: Callable) -> void:
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))

func _load(src: String) -> Image:
	var im := Image.load_from_file(src)
	if im == null or im.is_empty():
		note.text = "Could not read " + src.get_file()
		return null
	return im

func _write(i: int, im: Image) -> bool:
	var path := Passives.icon_file(who, i)
	if not EditIO.exists(Passives.EDIT_DIR) and not EditIO.web():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Passives.EDIT_DIR))
	return EditIO.save_bytes(path, im.save_png_to_buffer())

func _sheet(src: String) -> void:
	var im := _load(src)
	if im == null:
		return
	var icons := Passives.cut_sheet(im)
	if icons.size() != Passives.SLOTS:
		note.text = "Could not find 3 squares on green in that picture. Use one icon picture per passive instead."
		return
	for i in Passives.SLOTS:
		if not _write(i, icons[i]):
			note.text = "Could not save the icons."
			return
	_after_icons("3 icons cut from the sheet.")

func _one(i: int, src: String) -> void:
	var im := _load(src)
	if im == null:
		return
	if not _write(i, Passives.round_icon(im)):
		note.text = "Could not save the icon."
		return
	_after_icons("Icon set.")

func _remove_icon(i: int) -> void:
	var path := Passives.icon_file(who, i)
	for p in [path, path + ".import"]:
		var f := EditIO.fs(p)
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	if EditIO.web():
		EditIO.forget([EditIO.rel(path)])
	PageCfg.forget()
	_after_icons("Icon removed.")

func _after_icons(msg: String) -> void:
	PageCfg.forget()
	if not EditIO.web():  # import in the background so the game can load it next run
		OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
	_build()
	_relist()
	note.text = msg + " Icons are saved already; Save passives keeps the names."

# ---------------- save ----------------
func _changed() -> void:
	if loading:
		return
	dirty = true
	save_btn.text = "Save passives  *"

func _save() -> void:
	var out := {}
	for id in ed:
		var c: Dictionary = ed[id]
		var o := {}
		for k in c:
			var sl: Dictionary = c[k]
			var e := {}
			if String(sl.get("n", "")).strip_edges() != "":
				e["n"] = String(sl["n"]).strip_edges()
			if Passives.KINDS.has(String(sl.get("k", ""))):
				e["k"] = String(sl["k"])
			if not e.is_empty():
				o[k] = e
		if not o.is_empty():
			out[id] = o
	var txt := "## Written by the Rig Editor's Commander passives page (tools/passive_editor.gd).\n"
	txt += "## Passives reads it: each commander's 3 passive names and kinds. Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst E := " + JSON.stringify(out, "\t", false) + "\n"
	if not EditIO.save_text(Passives.EDITS_PATH, txt):
		note.text = "Could not write " + Passives.EDITS_PATH
		return
	Passives.use(out)
	ed = out.duplicate(true)
	dirty = false
	save_btn.text = "Save passives"
	note.text = "Saved. The commander page uses these passives from now on."
	_relist()

func _close() -> void:
	if dirty:
		_save()
	queue_free()

# ---------------- small UI helpers ----------------
func _head(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	box.add_child(l)

func _small(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	box.add_child(l)
