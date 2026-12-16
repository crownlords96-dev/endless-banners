## Voice lines: opened from the Rig Editor ("Voice lines..." button).
## Pick a character (a civilization commander such as Saladin, or a store
## champion), then attach an MP3 to its battle entry line and to each move of
## its skill tree. Set how often the move lines are said (chance and quiet time)
## and how loud they are. Save writes scripts/voice_edits.gd; the recordings are
## copied to assets/voice/chars/<character>/<line>.mp3. VoiceLines plays them in battle.
extends Window

const DIR := "res://assets/voice/chars"
const AUDIO := ["mp3", "ogg", "wav"]

var host: Node          # the Rig Editor (its current character is picked first)
var ed := {}            # working copy of voice_edits.gd V
var dirty := false
var who := ""           # selected character
var whos: Array = []    # [{id, n, cls}] in the list's order
var loading := false

var clist := ItemList.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn := Button.new()
var player := AudioStreamPlayer.new()

func _ready() -> void:
	title = "Voice lines"
	size = Vector2i(1100, 820)
	wrap_controls = false
	close_requested.connect(_close)
	ed = VoiceLines.edits().duplicate(true)
	add_child(player)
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
	_small(left, "♪ = has recordings")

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
	note.text = "Pick a character. Upload with the Rig Editor's \"Save all + upload to GitHub\"."
	bottom.add_child(note)
	save_btn.text = "Save voice lines"
	save_btn.custom_minimum_size = Vector2(200, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)

	_fill_list()
	var first := ""
	var cur_rig := String(host.get("rid")) if host != null and host.get("rid") != null else ""
	for c in whos:
		if String(c["id"]) == cur_rig or (cur_rig != "" and Treasury.rig_of(String(c["id"])) == cur_rig):
			first = String(c["id"])
	if first == "" and not whos.is_empty():
		first = "foe_saladin" if _index("foe_saladin") >= 0 else String(whos[0]["id"])
	if first != "":
		clist.select(_index(first))
		_select(first)

# ---------------- characters ----------------
## Commanders (Rig Editor characters with role "hero") first, then the store champions.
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
	# map story characters (scripts/story_data.gd): enemies with a rig, then voice-only ones
	var have := {}
	for c in whos:
		have[String(c["id"])] = true
	for id in StoryData.CAST:
		var r := String(StoryData.CAST[id].get("rig", ""))
		if r != "" and r != "hero" and not have.has(r) and not StoryData.lines_of(r).is_empty():
			whos.append({"id": r, "n": String(StoryData.CAST[id]["n"]), "cls": "story", "k": "story"})
			have[r] = true
	for c in StoryData.voice_only():
		if not StoryData.lines_of(String(c["id"])).is_empty():
			whos.append({"id": String(c["id"]), "n": String(c["n"]), "cls": "voice only", "k": "story"})
	_relist()

func _relist() -> void:
	var sel := clist.get_selected_items()
	clist.clear()
	for c in whos:
		var has := false
		for k in ed.get(String(c["id"]), {}).get("lines", {}):
			if String(ed[c["id"]]["lines"][k].get("f", "")) != "":
				has = true
		clist.add_item("%s%s  (%s, %s)" % ["♪ " if has else "", c["n"], c["k"], c["cls"]])
	if not sel.is_empty():
		clist.select(sel[0])

func _index(id: String) -> int:
	for i in whos.size():
		if String(whos[i]["id"]) == id:
			return i
	return -1

## The lines a character can say: entry, then every move of its skill tree.
func _keys(id: String) -> Array:
	var c: Dictionary = whos[_index(id)]
	var story := []
	for l in StoryData.lines_of(id):
		story.append([String(l[0]), "Story stage %d%s" % [int(l[1]), " (after win)" if "_w" in String(l[0]) else ""], String(l[2])])
	if String(c["k"]) == "story":
		return story
	# Yahya (Dec 15): a character can have several entry lines; one is picked at random
	var out := [["entry", "Battle entry 1", "One entry line is picked at random when the fight begins."]]
	for n in range(2, _entry_count() + 1):
		out.append(["entry_%d" % n, "Battle entry %d" % n, "Another entry line (picked at random)."])
	var moves: Array = []
	if String(c["k"]) == "champion" and Moves.CHAMP_TREES.has(id):
		moves = Moves.CHAMP_TREES[id]
	else:
		moves = Moves.tree(String(c["cls"])) + Moves.shop_for(String(c["cls"]))
	for m in moves:
		var tier := "Store move" if bool(m.get("shop", false)) else "Tier %s" % ["I", "II", "III"][clampi(int(m["tier"]), 0, 2)]
		out.append([String(m["id"]), String(m["n"]), "%s · %s" % [tier, String(m.get("d", ""))]])
	return out + story

# ---------------- form ----------------
func _cfg() -> Dictionary:
	if not ed.has(who) or not ed[who] is Dictionary:
		ed[who] = {}
	var c: Dictionary = ed[who]
	if not c.has("lines") or not c["lines"] is Dictionary:
		c["lines"] = {}
	return c

func _line(key: String) -> Dictionary:
	var ls: Dictionary = _cfg()["lines"]
	if not ls.has(key) or not ls[key] is Dictionary:
		ls[key] = {"f": "", "t": ""}
	return ls[key]

func _select(id: String) -> void:
	who = id
	_build()

func _build() -> void:
	for ch in form.get_children():
		ch.queue_free()
	if who == "":
		return
	loading = true
	var c: Dictionary = whos[_index(who)]
	_head(form, "%s  ·  %s" % [c["n"], who])
	var cfg := _cfg()
	var g := GridContainer.new()
	g.columns = 2
	form.add_child(g)
	_spin(g, "Chance a move says its line (%)", float(cfg.get("chance", VoiceLines.CHANCE)), 0, 100, 5, func(v): _put("chance", int(v)))
	_spin(g, "Quiet time after a line (seconds)", float(cfg.get("cd", VoiceLines.CD)), 0, 120, 1, func(v): _put("cd", v))
	_spin(g, "Loudness (dB, 0 = as recorded)", float(cfg.get("db", 0.0)), -20, 12, 1, func(v): _put("db", v))
	form.add_child(HSeparator.new())
	for k in _keys(who):
		_row(String(k[0]), String(k[1]), String(k[2]))
		if String(k[0]) == ("entry" if _entry_count() == 1 else "entry_%d" % _entry_count()):
			var add := Button.new()
			add.text = "+ Add another entry line"
			add.tooltip_text = "Each fight starts with one of the entry lines, picked at random."
			add.pressed.connect(_add_entry)
			form.add_child(add)
	loading = false

## How many entry lines the character has (entry, entry_2, entry_3...).
func _entry_count() -> int:
	var ls: Dictionary = _cfg()["lines"]
	var n := 1
	while ls.has("entry_%d" % (n + 1)):
		n += 1
	return n

func _add_entry() -> void:
	_line("entry_%d" % (_entry_count() + 1))
	_changed()
	_build()

func _row(key: String, name: String, hint: String) -> void:
	var l := _line(key)
	var box := VBoxContainer.new()
	form.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var nm := Label.new()
	nm.text = name
	nm.custom_minimum_size.x = 170
	nm.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	top.add_child(nm)
	var words := LineEdit.new()
	words.text = String(l.get("t", ""))
	if words.text == "" and key.begins_with("story_"):
		words.text = hint   # the story's own words (scripts/story_data.gd)
	words.placeholder_text = "The words (for you; the recording is what plays)"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.text_changed.connect(func(s):
		_line(key)["t"] = s
		_changed())
	top.add_child(words)
	var f := String(l.get("f", ""))
	var st := Label.new()
	st.text = f.get_file() if f != "" else "no recording"
	st.custom_minimum_size.x = 150
	st.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6) if f != "" else Color(0.6, 0.6, 0.6))
	top.add_child(st)
	var pick := Button.new()
	pick.text = "MP3..."
	pick.pressed.connect(func(): _file(func(src): _attach(key, src)))
	top.add_child(pick)
	var play := Button.new()
	play.text = "▶"
	play.disabled = f == ""
	play.pressed.connect(func(): _play(String(_line(key).get("f", ""))))
	top.add_child(play)
	var rm := Button.new()
	rm.text = "✕"
	rm.tooltip_text = "Remove the recording"
	rm.disabled = f == ""
	rm.pressed.connect(func(): _remove(key))
	top.add_child(rm)
	_small(box, hint)

func _put(k: String, v) -> void:
	if loading:
		return
	_cfg()[k] = v
	_changed()

# ---------------- recordings ----------------
func _attach(key: String, src: String) -> void:
	var ext := src.get_extension().to_lower()
	if not ext in AUDIO:
		note.text = "Pick an MP3 (or OGG / WAV) file."
		return
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		note.text = "Could not read " + src
		return
	var dir := "%s/%s" % [DIR, who]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for e in AUDIO:   # one file per line: drop the old one in another format
		var old := "%s/%s.%s" % [dir, key, e]
		if e != ext and FileAccess.file_exists(old):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(old))
	var dest := "%s/%s.%s" % [dir, key, ext]
	var f := FileAccess.open(dest, FileAccess.WRITE)
	if f == null:
		note.text = "Could not write " + dest
		return
	f.store_buffer(bytes)
	f.close()
	_line(key)["f"] = dest
	_changed()
	_build()
	_relist()
	_play(dest)
	# import in the background so the game can load it next run
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
	note.text = "Recording set. Press Save voice lines."

func _remove(key: String) -> void:
	var f := String(_line(key).get("f", ""))
	if f != "" and FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		if FileAccess.file_exists(f + ".import"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f + ".import"))
	_line(key)["f"] = ""
	_changed()
	_build()
	_relist()

func _play(path: String) -> void:
	var st := VoiceLines.stream(path)
	if st == null:
		note.text = "Could not play " + path
		return
	player.stop()
	player.stream = st
	player.volume_db = float(_cfg().get("db", 0.0))
	player.play()

# ---------------- save ----------------
func _changed() -> void:
	if loading:
		return
	dirty = true
	save_btn.text = "Save voice lines  *"

func _save() -> void:
	var out := {}
	for id in ed:   # keep only characters with something set
		var c: Dictionary = ed[id]
		var ls := {}
		for k in c.get("lines", {}):
			var l: Dictionary = c["lines"][k]
			if String(l.get("f", "")) != "" or String(l.get("t", "")).strip_edges() != "":
				ls[k] = {"f": String(l.get("f", "")), "t": String(l.get("t", ""))}
		if ls.is_empty():
			continue
		var o := {"chance": int(c.get("chance", VoiceLines.CHANCE)), "cd": _num(c.get("cd", VoiceLines.CD)),
			"db": _num(c.get("db", 0.0)), "lines": ls}
		out[id] = o
	var txt := "## Written by the Rig Editor's Voice lines page (tools/voice_editor.gd). VoiceLines\n"
	txt += "## reads it: each character's battle entry line and move lines (MP3 files).\n"
	txt += "## Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst V := " + JSON.stringify(out, "\t", false) + "\n"
	var f := FileAccess.open(VoiceLines.EDITS_PATH, FileAccess.WRITE)
	if f == null:
		note.text = "Could not write " + VoiceLines.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	VoiceLines.use(out)
	dirty = false
	save_btn.text = "Save voice lines"
	note.text = "Saved. Battles use these lines from the game's next run."

func _num(v):
	var x := float(v)
	return int(x) if is_equal_approx(x, roundf(x)) else x

func _close() -> void:
	if dirty:
		_save()
	player.stop()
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

func _spin(g: GridContainer, t: String, v: float, lo: float, hi: float, step: float, cb: Callable) -> void:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 280
	g.add_child(l)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.value_changed.connect(cb)
	g.add_child(s)

func _file(cb: Callable) -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.mp3, *.ogg, *.wav ; Voice recordings"])
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
