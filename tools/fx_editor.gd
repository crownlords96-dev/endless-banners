## Effects Editor: see, change and add the battle's painted effects (sparks,
## blood, bones, slash arcs and any new Gemini sheet).
##
## Open from the Rig Editor ("Effects editor...") or run tools/fx_editor.tscn.
## Changes are saved to scripts/fx_book_data.gd; the game reads them through
## FxBook (scripts/fx_book.gd) on its next start. New pictures go to
## assets/art/fx/<id>.png (Gemini sheets are cut with tools/fx_sheet_from_gemini.py,
## the original kept in tools/icon_src/<id>_src.<ext>).
extends Node2D

const WIN := Vector2(1180, 940)
const BATTLE := preload("res://scripts/battle.gd")
const HERO_PX := 36.0   # a fighter is 36 game px tall (Puppet.ART_H)
const BACKS := ["Dark", "Arena sand", "Grass", "Night", "Light"]
const BACK_COL := [Color("#1b1d24"), Color("#b89a6a"), Color("#4c7a3a"), Color("#0e1630"), Color("#d8dde4")]
const WEAPONS := ["any", "sword", "spear", "bow", "hammer"]
const WHO := ["any", "hero", "foe"]
const WHO_NAMES := ["Anyone strikes", "Only the hero strikes", "Only foes strike"]
const AT := ["chest", "feet", "head", "weapon"]
const AT_NAMES := ["On the chest", "At the feet", "On the head", "At the weapon tip"]

var book := {}            # id -> the editor's entry (saved as FxBookData.B)
var ids: Array = []
var cur := ""
var dirty := false
var t := 0.0
var playing := true
var slow := false
var tex_cache := {}       # path -> ImageTexture (read straight from disk)
var loading := false      # true while the fields are being filled
var warned := false       # Back pressed once with unsaved changes

var rig: Rig
var stage := Node2D.new()
var bg := ColorRect.new()
var ground := Line2D.new()
var hero_box := CheckBox.new()
var list := ItemList.new()
var info := Label.new()
var note := Label.new()
var save_btn := Button.new()
var rpanel: PanelContainer
var f_pic := Label.new()
var f_n := SpinBox.new()
var f_fps := SpinBox.new()
var f_k := SpinBox.new()
var f_ax := SpinBox.new()
var f_ay := SpinBox.new()
var f_tint := ColorPickerButton.new()
var f_off := CheckBox.new()
var f_on := {}            # event -> CheckBox
var f_who := OptionButton.new()
var f_wpn := OptionButton.new()
var f_at := OptionButton.new()
var f_chance := SpinBox.new()
var f_flip := CheckBox.new()
var f_spin := CheckBox.new()
var new_box := ConfirmationDialog.new()
var nb_name := LineEdit.new()
var nb_n := SpinBox.new()
var nb_w := SpinBox.new()
var nb_tol := SpinBox.new()
var nb_ready := CheckBox.new()
var nb_file := ""
var pick := FileDialog.new()
var pick_for := "new"     # "new" or "replace"
var back_pick := OptionButton.new()
var frame_lbl := Label.new()

func _ready() -> void:
	book = FxBookData.B.duplicate(true)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(WIN)
	get_window().move_to_center()
	bg.color = BACK_COL[0]
	bg.size = WIN
	bg.z_index = -10
	add_child(bg)
	ground.width = 2
	ground.default_color = Color(1, 1, 1, 0.25)
	add_child(ground)
	add_child(stage)
	stage.z_index = 5
	stage.draw.connect(_draw_stage)
	get_viewport().size_changed.connect(_fit)

	var ui := CanvasLayer.new()
	add_child(ui)
	# ---- left: the effects
	var lp := PanelContainer.new()
	lp.position = Vector2(8, 8)
	lp.custom_minimum_size = Vector2(250, 0)
	ui.add_child(lp)
	var lb := VBoxContainer.new()
	lp.add_child(lb)
	var back := Button.new()
	back.text = "< Back to Rig Editor"
	back.pressed.connect(_back)
	lb.add_child(back)
	_lbl(lb, "Battle effects")
	list.custom_minimum_size = Vector2(240, 300)
	list.item_selected.connect(func(i: int): _open(String(ids[i])))
	lb.add_child(list)
	var add := Button.new()
	add.text = "+ New effect from a picture..."
	add.pressed.connect(func():
		pick_for = "new"
		pick.popup_centered(Vector2i(900, 600)))
	lb.add_child(add)
	var dup := Button.new()
	dup.text = "Copy this effect"
	dup.pressed.connect(_duplicate)
	lb.add_child(dup)
	var rep := Button.new()
	rep.text = "Change its picture..."
	rep.pressed.connect(func():
		if cur == "":
			return
		pick_for = "replace"
		pick.popup_centered(Vector2i(900, 600)))
	lb.add_child(rep)
	var del := Button.new()
	del.text = "Delete / reset to game default"
	del.pressed.connect(_delete)
	lb.add_child(del)
	_lbl(lb, "Background")
	for b in BACKS:
		back_pick.add_item(b)
	back_pick.item_selected.connect(func(i: int): bg.color = BACK_COL[i])
	lb.add_child(back_pick)
	hero_box.text = "Show a hero for size"
	hero_box.button_pressed = true
	hero_box.toggled.connect(func(on: bool):
		if rig != null:
			rig.visible = on)
	lb.add_child(hero_box)
	var play := Button.new()
	play.text = "Pause"
	play.pressed.connect(func():
		playing = not playing
		play.text = "Pause" if playing else "Play")
	lb.add_child(play)
	var sl := CheckBox.new()
	sl.text = "Slow motion (1/4)"
	sl.toggled.connect(func(on: bool): slow = on)
	lb.add_child(sl)
	lb.add_child(frame_lbl)
	_lbl(lb, "The effect plays where the cross is, at the size it has in battle.")

	# ---- right: settings of the chosen effect
	rpanel = PanelContainer.new()
	rpanel.custom_minimum_size = Vector2(290, 0)
	ui.add_child(rpanel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, WIN.y - 24)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rpanel.add_child(scroll)
	var rb := VBoxContainer.new()
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rb)
	save_btn.text = "Save"
	save_btn.custom_minimum_size = Vector2(0, 44)
	save_btn.pressed.connect(_save)
	rb.add_child(save_btn)
	var up := Button.new()
	up.text = "Save all + upload to GitHub"
	up.pressed.connect(_upload)
	rb.add_child(up)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(270, 0)
	rb.add_child(info)
	rb.add_child(f_pic)
	f_pic.autowrap_mode = TextServer.AUTOWRAP_WORD
	f_pic.custom_minimum_size = Vector2(270, 0)
	_num(rb, "Frames in the strip", f_n, 1, 64, 1, "n")
	_num(rb, "Speed (frames per second)", f_fps, 1, 60, 1, "fps")
	_num(rb, "Size", f_k, 0.02, 3.0, 0.01, "k")
	_num(rb, "Centre point X (strip pixels)", f_ax, -400, 800, 1, "ax")
	_num(rb, "Centre point Y (strip pixels)", f_ay, -400, 800, 1, "ay")
	var cbtn := Button.new()
	cbtn.text = "Centre point to the middle"
	cbtn.pressed.connect(func():
		_put("ax", null)
		_put("ay", null)
		_open(cur))
	rb.add_child(cbtn)
	_lbl(rb, "Colour (multiplied in, white = as painted)")
	f_tint.custom_minimum_size = Vector2(0, 30)
	f_tint.edit_alpha = false
	f_tint.color_changed.connect(func(c: Color): _put("tint", "#" + c.to_html(false)))
	rb.add_child(f_tint)
	f_off.text = "Turned off in the game"
	f_off.toggled.connect(func(on: bool): _put("off", true if on else null))
	rb.add_child(f_off)
	rb.add_child(HSeparator.new())
	_lbl(rb, "Plays in battle on:")
	for ev in FxBook.EVENTS:
		var c := CheckBox.new()
		c.text = FxBook.EVENT_NAMES[ev]
		c.toggled.connect(func(_on: bool): _events_changed())
		f_on[ev] = c
		rb.add_child(c)
	_opt(rb, f_who, WHO_NAMES, "who", WHO)
	_opt(rb, f_wpn, WEAPONS.map(func(w): return "Weapon: " + w), "weapon", WEAPONS)
	_opt(rb, f_at, AT_NAMES, "at", AT)
	_num(rb, "Chance to play (%)", f_chance, 1, 100, 1, "chance")
	f_flip.text = "Mirror it at random"
	f_flip.toggled.connect(func(on: bool): _put("flip", true if on else null))
	rb.add_child(f_flip)
	f_spin.text = "Turn it at random (quarter turns)"
	f_spin.toggled.connect(func(on: bool): _put("spin", true if on else null))
	rb.add_child(f_spin)
	_lbl(rb, "Game effects (clash, blood, bones, slash) already have their own moments; the boxes above are for new ones. Keys: Space pause, arrows move the centre point.")

	# ---- new effect dialog + file picker
	pick.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	pick.access = FileDialog.ACCESS_FILESYSTEM
	pick.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	pick.use_native_dialog = true
	pick.file_selected.connect(_picked)
	ui.add_child(pick)
	new_box.title = "New effect"
	var nv := VBoxContainer.new()
	new_box.add_child(nv)
	_lbl(nv, "Name (letters, numbers, _):")
	nv.add_child(nb_name)
	_lbl(nv, "Frames in one row:")
	nb_n.min_value = 1
	nb_n.max_value = 64
	nb_n.value = 8
	nv.add_child(nb_n)
	_lbl(nv, "Width of one frame in game pixels:")
	nb_w.min_value = 8
	nb_w.max_value = 256
	nb_w.value = 60
	nv.add_child(nb_w)
	_lbl(nv, "Green cut strength (35 normal, 12 for soft glow/dust):")
	nb_tol.min_value = 5
	nb_tol.max_value = 80
	nb_tol.value = 35
	nv.add_child(nb_tol)
	nb_ready.text = "Already a finished strip (no green to cut)"
	nv.add_child(nb_ready)
	new_box.confirmed.connect(_make_new)
	ui.add_child(new_box)

	_fill_list()
	_make_rig()
	_fit()
	if not ids.is_empty():
		list.select(0)
		_open(String(ids[0]))
	# dev: `-- --fx-editor-shot [id]` saves user://fx_editor.png and quits
	var args := OS.get_cmdline_user_args()
	if "--fx-editor-shot" in args:
		var i := args.find("--fx-editor-shot")
		if i + 1 < args.size() and ids.has(args[i + 1]):
			list.select(ids.find(args[i + 1]))
			_open(args[i + 1])
		await get_tree().create_timer(0.55).timeout
		get_viewport().get_texture().get_image().save_png("user://fx_editor.png")
		get_tree().quit()

func _lbl(box: Control, s: String) -> void:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(230, 0)
	box.add_child(l)

func _num(box: Control, s: String, sb: SpinBox, lo: float, hi: float, step: float, key: String) -> void:
	_lbl(box, s)
	sb.min_value = lo
	sb.max_value = hi
	sb.step = step
	sb.allow_greater = true
	sb.value_changed.connect(func(v: float):
		_put(key, int(v) if step >= 1.0 and key in ["n", "chance"] else v))
	box.add_child(sb)

func _opt(box: Control, ob: OptionButton, names: Array, key: String, vals: Array) -> void:
	for n in names:
		ob.add_item(String(n))
	ob.item_selected.connect(func(i: int): _put(key, null if i == 0 else vals[i]))
	box.add_child(ob)

func _make_rig() -> void:
	var id := "hero_knight" if RigData.RIGS.has("hero_knight") else String(RigData.RIGS.keys()[0])
	rig = Rig.new()
	add_child(rig)
	Rig.no_layers = true
	rig.build(id)
	rig.z_index = 1

## a fighter's height on screen, in pixels (36 game px)
func _hero_px() -> float:
	return get_viewport().get_visible_rect().size.y * 0.5

func _feet() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(260.0 + (vs.x - 260.0 - 300.0) * 0.5, vs.y * 0.86)

func _fit() -> void:
	var vs := get_viewport().get_visible_rect().size
	bg.size = vs
	var f := _feet()
	ground.points = PackedVector2Array([Vector2(262, f.y), Vector2(vs.x - 302, f.y)])
	if rig != null:
		var sc := _hero_px() / maxf(rig.height, 1.0)
		rig.scale = Vector2(sc, sc)
		rig.position = f
	if rpanel != null:
		rpanel.position = Vector2(vs.x - 298, 8)

# ---------------------------------------------------------------- data

func _base() -> Dictionary:
	return BATTLE.FX_SHEETS

func _fill_list() -> void:
	ids.clear()
	for id in _base():
		ids.append(id)
	var extra := []
	for id in book:
		if not ids.has(id):
			extra.append(id)
	extra.sort()
	ids.append_array(extra)
	list.clear()
	for id in ids:
		var tag := ""
		if _base().has(id):
			tag = "  (game" + (", changed)" if book.has(id) else ")")
		else:
			tag = "  (new)"
		if book.get(id, {}).get("off", false):
			tag += "  OFF"
		list.add_item(String(id) + tag)
	if cur != "" and ids.has(cur):
		list.select(ids.find(cur))

## the effect as the game will see it: built-in values with the editor's on top
func _sheet(id: String) -> Dictionary:
	var sh: Dictionary = (_base().get(id, {}) as Dictionary).duplicate()
	var e: Dictionary = book.get(id, {})
	for key in e:
		sh[key] = e[key]
	var tex: Texture2D = null
	if e.has("file"):
		tex = _tex(String(e["file"]))
		if not e.has("w"):
			sh.erase("w")
		if not e.has("h"):
			sh.erase("h")
	elif sh.get("tex") != null:
		tex = _tex((sh["tex"] as Texture2D).resource_path)
	if tex == null:
		return {}
	sh["tex"] = tex
	var n := maxi(1, int(sh.get("n", 1)))
	sh["n"] = n
	if not sh.has("w"):
		sh["w"] = float(tex.get_width()) / float(n)
	if not sh.has("h"):
		sh["h"] = float(tex.get_height())
	sh["fps"] = maxf(1.0, float(sh.get("fps", 16.0)))
	sh["k"] = float(sh.get("k", 0.3))
	return sh

## read the picture from disk (no import needed, so a fresh one shows at once)
func _tex(path: String) -> Texture2D:
	if tex_cache.has(path):
		return tex_cache[path]
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	var tx: Texture2D = ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null
	tex_cache[path] = tx
	return tx

func _put(key: String, v) -> void:
	if loading or cur == "":
		return
	var e: Dictionary = book.get(cur, {})
	if v == null:
		e.erase(key)
	else:
		e[key] = v
	if e.is_empty():
		book.erase(cur)
	else:
		book[cur] = e
	dirty = true
	_fill_list()
	_info()

func _events_changed() -> void:
	if loading:
		return
	var on := []
	for ev in FxBook.EVENTS:
		if (f_on[ev] as CheckBox).button_pressed:
			on.append(ev)
	_put("on", on if not on.is_empty() else null)

func _open(id: String) -> void:
	cur = id
	t = 0.0
	loading = true
	var sh := _sheet(id)
	var e: Dictionary = book.get(id, {})
	if sh.is_empty():
		f_pic.text = "Picture not found: " + String(e.get("file", "?"))
	else:
		var tex: Texture2D = sh["tex"]
		var path := String(e.get("file", (_base().get(id, {}).get("tex") as Texture2D).resource_path if _base().has(id) else ""))
		f_pic.text = "%s\n%d x %d, frame %d x %d" % [path.get_file(), tex.get_width(), tex.get_height(), int(sh["w"]), int(sh["h"])]
		f_n.value = int(sh["n"])
		f_fps.value = float(sh["fps"])
		f_k.value = float(sh["k"])
		f_ax.value = float(sh.get("ax", float(sh["w"]) * 0.5))
		f_ay.value = float(sh.get("ay", float(sh["h"]) * 0.5))
	f_tint.color = Color(String(e.get("tint", "#ffffff")))
	f_off.button_pressed = e.get("off", false)
	var on: Array = e.get("on", [])
	for ev in FxBook.EVENTS:
		(f_on[ev] as CheckBox).button_pressed = ev in on
		(f_on[ev] as CheckBox).disabled = _base().has(id)
	f_who.select(maxi(0, WHO.find(String(e.get("who", "any")))))
	f_wpn.select(maxi(0, WEAPONS.find(String(e.get("weapon", "any")))))
	f_at.select(maxi(0, AT.find(String(e.get("at", "chest")))))
	f_chance.value = float(e.get("chance", 100))
	f_flip.button_pressed = e.get("flip", false)
	f_spin.button_pressed = e.get("spin", false)
	loading = false
	_info()

func _info() -> void:
	var s := cur
	if _base().has(cur):
		s += "\nA game effect. Changes here replace its look; 'Delete' puts it back."
	else:
		var on: Array = book.get(cur, {}).get("on", [])
		s += "\nNew effect. " + ("Plays on: " + ", ".join(on.map(func(x): return FxBook.EVENT_NAMES[x])) if not on.is_empty() else "Tick a moment below so it plays in battle.")
	if dirty:
		s += "\n* Not saved yet"
	info.text = s

# ---------------------------------------------------------------- preview

func _process(dt: float) -> void:
	if playing:
		t += dt * (0.25 if slow else 1.0)
	if rig != null:
		rig.pose("idle", fmod(t, 1.0), t)
	stage.queue_redraw()

func _draw_stage() -> void:
	var f := _feet()
	var u := _hero_px() / HERO_PX            # screen px per game px
	var at := f + Vector2(0.0, -20.0 * u)
	if cur != "":
		var e: Dictionary = book.get(cur, {})
		match String(e.get("at", "chest")):
			"feet": at = f
			"head": at = f + Vector2(0.0, -31.0 * u)
			"weapon": at = f + Vector2(14.0 * u, -18.0 * u)
	# cross: where the game centres the effect
	stage.draw_line(at + Vector2(-10, 0), at + Vector2(10, 0), Color(1, 0.3, 0.3, 0.8), 2)
	stage.draw_line(at + Vector2(0, -10), at + Vector2(0, 10), Color(1, 0.3, 0.3, 0.8), 2)
	var sh := _sheet(cur) if cur != "" else {}
	if sh.is_empty():
		frame_lbl.text = ""
		return
	var n := int(sh["n"])
	var dur := float(n) / float(sh["fps"])
	var loop := dur + 0.35
	var lt := fmod(t, loop)
	var fr := int(lt * float(sh["fps"]))
	frame_lbl.text = "Frame %d / %d   (%.2f s long)" % [mini(fr, n - 1) + 1, n, dur]
	var w := float(sh["w"])
	var h := float(sh["h"])
	var ax := float(sh.get("ax", w * 0.5))
	var ay := float(sh.get("ay", h * 0.5))
	var col := Color(String(book.get(cur, {}).get("tint", "#ffffff")))
	if fr < n:
		var k := u * float(sh["k"])
		stage.draw_set_transform(at, 0.0, Vector2(k, k))
		stage.draw_texture_rect_region(sh["tex"], Rect2(-ax, -ay, w, h), Rect2(fr * w, 0.0, w, h), col)
		stage.draw_set_transform(Vector2.ZERO)
	# the whole strip along the bottom, current frame boxed
	var vs := get_viewport().get_visible_rect().size
	var avail := vs.x - 262.0 - 302.0
	var sk := minf(avail / (w * n), 70.0 / h)
	var x0 := 262.0 + (avail - w * n * sk) * 0.5
	var y0 := vs.y - 80.0
	stage.draw_rect(Rect2(x0 - 2, y0 - 2, w * n * sk + 4, h * sk + 4), Color(0, 0, 0, 0.35))
	stage.draw_texture_rect(sh["tex"], Rect2(x0, y0, w * n * sk, h * sk), false, col)
	if fr < n:
		stage.draw_rect(Rect2(x0 + fr * w * sk, y0, w * sk, h * sk), Color(1, 0.85, 0.2), false, 2.0)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		var d := Vector2.ZERO
		match ev.keycode:
			KEY_SPACE:
				playing = not playing
			KEY_LEFT: d = Vector2(1, 0)
			KEY_RIGHT: d = Vector2(-1, 0)
			KEY_UP: d = Vector2(0, 1)
			KEY_DOWN: d = Vector2(0, -1)
		if d != Vector2.ZERO and cur != "":
			# moving the centre point the other way moves the picture the way pressed
			var step := 4.0 if ev.shift_pressed else 1.0
			f_ax.value += d.x * step
			f_ay.value += d.y * step

# ---------------------------------------------------------------- add / remove

func _picked(path: String) -> void:
	nb_file = path
	var img := Image.load_from_file(path)
	nb_ready.button_pressed = img != null and not img.is_empty() and not _looks_green(img)
	if pick_for == "replace":
		new_box.title = "New picture for " + cur
		nb_name.text = cur
		nb_name.editable = false
		nb_n.value = f_n.value
	else:
		new_box.title = "New effect"
		nb_name.editable = true
		nb_name.text = path.get_file().get_basename().to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	new_box.popup_centered(Vector2i(380, 360))

func _make_new() -> void:
	if pick_for == "replace":
		_bring_in(cur, nb_file, int(nb_n.value))
		return
	var id := nb_name.text.strip_edges().to_lower().replace(" ", "_")
	var ok := id != "" and not _base().has(id)
	for ch in id:
		if not (ch in "abcdefghijklmnopqrstuvwxyz0123456789_"):
			ok = false
	if not ok:
		_note("Pick another name: letters, numbers and _ only, not a game effect's name.")
		return
	book[id] = {"fps": 16, "k": 0.3, "on": ["hit"]}
	cur = id
	_bring_in(id, nb_file, int(nb_n.value))

## cut (or copy) the picture into assets/art/fx/<id>.png and point the effect at it
func _bring_in(id: String, src: String, n: int) -> void:
	var dst := "res://assets/art/fx/%s.png" % id
	if _base().has(id):
		# never overwrite a game picture: a changed game effect gets its own file
		dst = "res://assets/art/fx/%s_edit.png" % id
	var gdst := ProjectSettings.globalize_path(dst)
	var img := Image.load_from_file(src)
	if img == null or img.is_empty():
		_note("Could not read that picture.")
		return
	if nb_ready.button_pressed:
		img.save_png(gdst)
	else:
		# keep the original next to the other Gemini sources
		var keep := "res://tools/icon_src/%s_src.%s" % [id, src.get_extension().to_lower()]
		DirAccess.copy_absolute(src, ProjectSettings.globalize_path(keep))
		var cw := int(nb_w.value)
		var ch := maxi(1, int(round(float(cw) * float(img.get_height()) / (float(img.get_width()) / float(n)))))
		var out := []
		_note("Cutting the sheet ...")
		var code := OS.execute(_python(), [ProjectSettings.globalize_path("res://tools/fx_sheet_from_gemini.py"),
			src, gdst, str(n), str(cw), str(ch), str(int(nb_tol.value))], out, true)
		if code != 0:
			_note("Cut failed (Python with numpy + Pillow needed): " + "\n".join(out).right(200))
			return
	tex_cache.erase(dst)
	var e: Dictionary = book.get(id, {})
	e["file"] = dst
	e["n"] = n
	e.erase("w")
	e.erase("h")
	e.erase("ax")
	e.erase("ay")
	book[id] = e
	dirty = true
	# import in the background so the game sees the new picture
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"], [], false)
	_fill_list()
	list.select(ids.find(id))
	_open(id)
	_note("Added " + dst.get_file() + ". Press Save.")

## a Gemini sheet still has its flat green background
func _looks_green(img: Image) -> bool:
	var c := img.get_pixel(1, 1)
	return c.g > 0.5 and c.g > c.r + 0.2 and c.g > c.b + 0.2

func _python() -> String:
	var py := OS.get_environment("LOCALAPPDATA").path_join("Programs/Python/Python312/python.exe")
	return py if FileAccess.file_exists(py) else ("python" if OS.get_name() == "Windows" else "python3")

func _duplicate() -> void:
	if cur == "":
		return
	var sh := _sheet(cur)
	var id := cur + "_2"
	while book.has(id) or _base().has(id):
		id += "_2"
	var e: Dictionary = (book.get(cur, {}) as Dictionary).duplicate(true)
	if not e.has("file") and not sh.is_empty():
		e["file"] = (_base()[cur]["tex"] as Texture2D).resource_path
	for key in ["n", "fps", "k", "ax", "ay"]:
		if not e.has(key) and _base().get(cur, {}).has(key):
			e[key] = _base()[cur][key]
	e.erase("off")
	if not e.has("on"):
		e["on"] = [cur] if cur in FxBook.EVENTS else ["hit"]
	book[id] = e
	dirty = true
	cur = id
	_fill_list()
	_open(id)

func _delete() -> void:
	if cur == "":
		return
	var was_game := _base().has(cur)
	book.erase(cur)
	dirty = true
	if not was_game:
		cur = String(ids[0]) if not ids.is_empty() else ""
	_fill_list()
	if cur != "":
		_open(cur)
	_note("Back to the game's own look." if was_game else "Deleted (its picture stays in assets/art/fx).")

func _note(s: String) -> void:
	note.text = s
	frame_lbl.text = s

# ---------------------------------------------------------------- save / upload

func _save() -> void:
	var f := FileAccess.open("res://scripts/fx_book_data.gd", FileAccess.WRITE)
	if f == null:
		_note("Could not write scripts/fx_book_data.gd")
		return
	f.store_string("## Written by the Effects Editor (tools/fx_editor.tscn): per effect id, changes\n"
		+ "## to the game's battle effects and the new effects added there. Read through\n"
		+ "## FxBook (scripts/fx_book.gd); edit with the editor, not by hand.\n"
		+ "class_name FxBookData\n\nconst B := " + JSON.stringify(book, "\t", true) + "\n")
	f.close()
	dirty = false
	_info()
	_note("Saved. The game uses it from its next start.")

## Save, then commit the effect files and push this branch (never main)
func _upload() -> void:
	if dirty:
		_save()
	var git := "C:/Program Files/Git/cmd/git.exe"
	if not FileAccess.file_exists(git):
		git = "git"
	var proj := ProjectSettings.globalize_path("res://")
	var out := []
	OS.execute(git, ["-C", proj, "rev-parse", "--abbrev-ref", "HEAD"], out, true)
	var br := "\n".join(out).strip_edges()
	if br == "main" or br == "" or br == "HEAD":
		_note("Not uploaded: on main. Ask Claude for a branch.")
		return
	_note("Uploading ...")
	await get_tree().process_frame
	await get_tree().process_frame
	OS.execute(git, ["-C", proj, "add", "scripts/fx_book_data.gd", "assets/art/fx/*.png", "tools/icon_src"], [], true)
	OS.execute(git, ["-C", proj, "-c", "user.name=Yahya", "-c", "user.email=dwtgraphics-sys@users.noreply.github.com",
		"commit", "-m", "Effects Editor: Yahya's edits"], [], true)
	out = []
	var code := OS.execute(git, ["-C", proj, "push", "-u", "origin", br], out, true)
	_note(("Uploaded to " + br) if code == 0 else ("Upload failed: " + "\n".join(out).right(160)))

func _back() -> void:
	if dirty and not warned:
		_note("Press Save first (right panel), or press Back again to leave without saving.")
		warned = true
		return
	get_tree().change_scene_to_file("res://tools/rig_editor.tscn")
