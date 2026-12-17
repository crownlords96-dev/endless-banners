## Skill effects: opened from the Rig Editor ("Skill effects..." button).
## Pick a character, then give each move of its skill tree picture effects:
## a strip of frames side by side on a black background (like Yahya's Osman fire
## sheets). Three places per move:
##   Swing - at the weapon on each swing (can replace the move's drawn effect)
##   Hit   - on the foe when a hit lands
##   Aura  - under the hero's feet as the move starts
## The strip is copied to assets/art/fx/chars/<character>/<move>_<place>.png
## (shrunk to 256 px tall). Save writes scripts/skill_fx_edits.gd; SkillFx plays
## them in battle with additive blending, so the black background disappears.
extends Window

const PICS := ["png", "jpg", "jpeg", "webp"]
const SLOT_NAMES := {"cast": "Swing", "hit": "Hit", "aura": "Aura"}
const SLOT_HINT := {"cast": "At the weapon on each swing.", "hit": "On the foe when a hit lands.",
	"aura": "Under the hero's feet as the move starts."}

var host: Node
var ed := {}
var dirty := false
var who := ""
var whos: Array = []
var loading := false

var clist := ItemList.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn := Button.new()
var previews: Array = []   # [{rect, tex, n, fps}]
var clock := 0.0

func _ready() -> void:
	title = "Skill effects"
	size = Vector2i(1180, 840)
	wrap_controls = false
	close_requested.connect(_close)
	ed = SkillFx.edits().duplicate(true)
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
	_head(left, "Characters")
	clist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clist.item_selected.connect(func(i): _select(String(whos[i]["id"])))
	left.add_child(clist)
	_small(left, "✦ = has effects")
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	var bottom := HBoxContainer.new()
	outer.add_child(bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.text = "Pick a character, then a picture strip for a move. Upload with \"Save all + upload to GitHub\"."
	bottom.add_child(note)
	save_btn.text = "Save skill effects"
	save_btn.custom_minimum_size = Vector2(200, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)
	_fill_list()
	var first := ""
	var cur := String(host.get("rid")) if host != null and host.get("rid") != null else ""
	for c in whos:
		if String(c["id"]) == cur or (cur != "" and Treasury.rig_of(String(c["id"])) == cur):
			first = String(c["id"])
	if first == "" and not whos.is_empty():
		first = String(whos[0]["id"])
	if first != "":
		clist.select(_index(first))
		_select(first)

func _process(dt: float) -> void:
	clock += dt
	for p in previews:
		var r: TextureRect = p["rect"]
		if not is_instance_valid(r):
			continue
		var at: AtlasTexture = r.texture
		var n: int = p["n"]
		var fw := float(at.atlas.get_width()) / n
		at.region = Rect2(fw * (int(clock * float(p["fps"])) % n), 0, fw, at.atlas.get_height())

# ---------------- characters ----------------
func _fill_list() -> void:
	whos.clear()
	var cmd := []
	for id in RigTweaks.T:
		var g = RigTweaks.T[id].get("_game", {})
		if g is Dictionary and String(g.get("role", "")) == "hero" and String(g.get("cls", "")) != "":
			cmd.append({"id": String(id), "n": String(g.get("n", Data.cmdr_name(String(id)))), "cls": String(g["cls"]), "k": "commander"})
	cmd.sort_custom(func(a, b): return String(a["n"]) < String(b["n"]))
	whos.append_array(cmd)
	for id in Treasury.LEADER_ORDER:
		var l: Dictionary = Treasury.LEADERS.get(id, {})
		whos.append({"id": String(id), "n": String(l.get("n", String(id).capitalize())), "cls": String(l.get("cls", "")), "k": "champion"})
	_relist()

func _relist() -> void:
	var sel := clist.get_selected_items()
	clist.clear()
	for c in whos:
		var has: bool = ed.get(String(c["id"]), {}) is Dictionary and not (ed.get(String(c["id"]), {}) as Dictionary).is_empty()
		clist.add_item("%s%s  (%s, %s)" % ["✦ " if has else "", c["n"], c["k"], c["cls"]])
	if not sel.is_empty():
		clist.select(sel[0])

func _index(id: String) -> int:
	for i in whos.size():
		if String(whos[i]["id"]) == id:
			return i
	return -1

func _moves(id: String) -> Array:
	var c: Dictionary = whos[_index(id)]
	if String(c["k"]) == "champion" and Moves.CHAMP_TREES.has(id):
		return Moves.CHAMP_TREES[id]
	return Moves.tree(String(c["cls"])) + Moves.shop_for(String(c["cls"]))

func _select(id: String) -> void:
	who = id
	_build()

# ---------------- form ----------------
func _mv(move: String) -> Dictionary:
	if not ed.has(who) or not ed[who] is Dictionary:
		ed[who] = {}
	if not ed[who].has(move) or not ed[who][move] is Dictionary:
		ed[who][move] = {}
	return ed[who][move]

func _build() -> void:
	for ch in form.get_children():
		ch.queue_free()
	previews.clear()
	if who == "":
		return
	loading = true
	var c: Dictionary = whos[_index(who)]
	_head(form, "%s  ·  %s" % [c["n"], who])
	_small(form, "Strips: frames side by side on black, like the fire sheets. Black turns see-through in battle.")
	for m in _moves(who):
		form.add_child(HSeparator.new())
		var mid := String(m["id"])
		var tier := "Store move" if bool(m.get("shop", false)) else "Tier %s" % ["I", "II", "III"][clampi(int(m.get("tier", 0)), 0, 2)]
		var top := HBoxContainer.new()
		form.add_child(top)
		var nm := Label.new()
		nm.text = "%s   (%s, %s)" % [m["n"], tier, m.get("kind", "")]
		nm.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		var rep := CheckBox.new()
		rep.text = "Swing picture replaces the drawn effect"
		rep.button_pressed = bool(_peek(mid).get("rep", true))
		rep.toggled.connect(func(on):
			_mv(mid)["rep"] = on
			_changed())
		top.add_child(rep)
		for sl in SkillFx.SLOTS:
			_slot_row(mid, sl)
	loading = false

func _peek(mid: String) -> Dictionary:
	var c = ed.get(who, {})
	if c is Dictionary and c.get(mid) is Dictionary:
		return c[mid]
	return {}

func _slot_row(mid: String, sl: String) -> void:
	var d: Dictionary = _peek(mid).get(sl, {}) if _peek(mid).get(sl) is Dictionary else {}
	var has := String(d.get("p", "")) != ""
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	form.add_child(row)
	var nm := Label.new()
	nm.text = SLOT_NAMES[sl]
	nm.tooltip_text = SLOT_HINT[sl]
	nm.custom_minimum_size.x = 60
	row.add_child(nm)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.BLACK
	box.add_theme_stylebox_override("panel", sb)
	box.custom_minimum_size = Vector2(72, 72)
	row.add_child(box)
	if has:
		var t := SkillFx.tex(String(d["p"]))
		if t != null:
			var at := AtlasTexture.new()
			at.atlas = t
			at.region = Rect2(0, 0, float(t.get_width()) / maxi(1, int(d.get("n", 8))), t.get_height())
			var tr := TextureRect.new()
			tr.texture = at
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(72, 72)
			box.add_child(tr)
			previews.append({"rect": tr, "n": maxi(1, int(d.get("n", 8))), "fps": float(d.get("fps", 16.0))})
	var pick := Button.new()
	pick.text = "Picture..." if not has else "Change..."
	pick.pressed.connect(func(): _file(func(src): _attach(mid, sl, src)))
	row.add_child(pick)
	if has:
		var df: Dictionary = SkillFx.DEF[sl]
		_num(row, "Frames", float(d.get("n", 8)), 1, 32, 1, func(v): _put(mid, sl, "n", int(v), true))
		_num(row, "Speed", float(d.get("fps", 16)), 2, 60, 1, func(v): _put(mid, sl, "fps", v, true))
		_num(row, "Size", float(d.get("size", df["size"])), 8, 300, 2, func(v): _put(mid, sl, "size", v, false))
		_num(row, "Fwd", float(d.get("x", df["x"])), -120, 120, 1, func(v): _put(mid, sl, "x", v, false))
		_num(row, "Up", float(d.get("y", df["y"])), -120, 120, 1, func(v): _put(mid, sl, "y", v, false))
		var rm := Button.new()
		rm.text = "✕"
		rm.tooltip_text = "Remove this picture"
		rm.pressed.connect(func(): _remove(mid, sl))
		row.add_child(rm)
	else:
		_small(row, SLOT_HINT[sl])

func _put(mid: String, sl: String, k: String, v, rebuild: bool) -> void:
	if loading:
		return
	_mv(mid)[sl][k] = v
	_changed()
	if rebuild:
		_build.call_deferred()

# ---------------- pictures ----------------
## Copies the strip in (256 px tall at most) and guesses its frame count.
func _attach(mid: String, sl: String, src: String) -> void:
	if not src.get_extension().to_lower() in PICS:
		note.text = "Pick a PNG, JPG or WEBP picture."
		return
	var im := Image.load_from_file(src)
	if im == null or im.is_empty():
		note.text = "Could not read " + src
		return
	im.convert(Image.FORMAT_RGBA8)
	var n := _guess_frames(im)
	if im.get_height() > 256:
		im.resize(int(round(im.get_width() * 256.0 / im.get_height())), 256, Image.INTERPOLATE_LANCZOS)
	var dir := "%s/%s" % [SkillFx.DIR, who]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var dest := "%s/%s_%s.png" % [dir, mid, sl]
	if im.save_png(ProjectSettings.globalize_path(dest)) != OK:
		note.text = "Could not write " + dest
		return
	SkillFx.use(ed)   # forget cached textures
	var df: Dictionary = SkillFx.DEF[sl]
	_mv(mid)[sl] = {"p": dest, "n": n, "fps": 16, "size": df["size"], "x": df["x"], "y": df["y"]}
	_changed()
	_build()
	_relist()
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
	note.text = "Found %d frames. Fix \"Frames\" if that is wrong, then Save skill effects." % n

## Frames sit evenly across the strip with dark gaps between them: the frame count
## is the largest n (2-16) whose cell borders (most of them) fall on dark columns.
func _guess_frames(im: Image) -> int:
	var w := im.get_width()
	var h := im.get_height()
	var col := PackedFloat32Array()
	col.resize(w)
	for x in w:
		var m := 0.0
		for y in range(0, h, maxi(1, h / 120)):
			var c := im.get_pixel(x, y)
			m = maxf(m, maxf(c.r, maxf(c.g, c.b)))
		col[x] = m
	for n in range(16, 1, -1):
		var cell := float(w) / n
		var dark_n := 0
		for k in range(1, n):
			var bx := int(round(cell * k))
			var r := maxi(1, int(cell * 0.06))
			var dark := 1.0
			for x in range(maxi(0, bx - r), mini(w, bx + r + 1)):
				dark = minf(dark, col[x])
			if dark <= 0.1:
				dark_n += 1
		# sparks or rays may cross a few borders (a burst at its biggest)
		if dark_n >= int(ceil((n - 1) * 0.7)):
			return n
	return 8

func _remove(mid: String, sl: String) -> void:
	var d: Dictionary = _mv(mid).get(sl, {})
	var f := String(d.get("p", ""))
	if f != "" and FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		if FileAccess.file_exists(f + ".import"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f + ".import"))
	_mv(mid).erase(sl)
	_changed()
	_build()
	_relist()

# ---------------- save ----------------
func _changed() -> void:
	if loading:
		return
	dirty = true
	save_btn.text = "Save skill effects  *"

func _save() -> void:
	var out := {}
	for id in ed:
		if not ed[id] is Dictionary:
			continue
		var c := {}
		for mid in ed[id]:
			var m = ed[id][mid]
			if not m is Dictionary:
				continue
			var o := {}
			for sl in SkillFx.SLOTS:
				if m.get(sl) is Dictionary and String(m[sl].get("p", "")) != "":
					o[sl] = m[sl]
			if o.is_empty():
				continue
			if not bool(m.get("rep", true)):
				o["rep"] = false
			if m.get("trail") is Dictionary:
				o["trail"] = m["trail"]   # a set-by-hand arrow trail (Attila) survives a save
			c[mid] = o
		if not c.is_empty():
			out[id] = c
	var txt := "## Written by the Rig Editor's Skill effects page (tools/skill_fx_editor.gd). SkillFx\n"
	txt += "## reads it: picture effects of each character's moves. Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst F := " + JSON.stringify(out, "\t", false) + "\n"
	var f := FileAccess.open(SkillFx.EDITS_PATH, FileAccess.WRITE)
	if f == null:
		note.text = "Could not write " + SkillFx.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	SkillFx.use(out)
	ed = out.duplicate(true)
	dirty = false
	save_btn.text = "Save skill effects"
	note.text = "Saved. Battles show these effects from the game's next run."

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
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	box.add_child(l)

func _num(row: Control, t: String, v: float, lo: float, hi: float, step: float, cb: Callable) -> void:
	var l := Label.new()
	l.text = t
	row.add_child(l)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.custom_minimum_size.x = 76
	s.value_changed.connect(cb)
	row.add_child(s)

func _file(cb: Callable) -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Effect strips"])
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
