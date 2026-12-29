extends CanvasLayer
## Rig Editor > "New character": pick a Gemini parts sheet, click each piece,
## Build. tools/new_rig.py cuts the sheet and builds the rig, then the editor
## restarts with the new character loaded.

const PARTS := [
	["head", "the HEAD", false],
	["torso", "the TORSO (body)", false],
	["cape", "the CAPE  (Skip if none)", true],
	["uarm_f", "the FRONT upper arm", false],
	["farm_f", "the FRONT forearm + hand", false],
	["uarm_b", "the BACK upper arm", false],
	["farm_b", "the BACK forearm + hand", false],
	["thigh_f", "the FRONT thigh", false],
	["shin_f", "the FRONT lower leg + foot", false],
	["thigh_b", "the BACK thigh", false],
	["shin_b", "the BACK lower leg + foot", false],
	["weapon", "the WEAPON", false],
	["shield", "the SHIELD  (Skip if none)", true],
	["quiver", "the QUIVER  (Skip if none)", true],
]
const KINDS := ["sword", "spear", "hammer", "bow"]

var hurt_for := ""  # set: add a hurt look to this character instead of a new one
var path := ""
var tex: Texture2D
var pts := {}
var step := 0
## pieces cut by a dragged box (Yahya, Dec 16): part -> {"pic": picture path, "r": [x0, y0, x1, y1]} in that
## picture's pixels. A box may be drawn on another picture (a redrawn leg sheet): the piece then takes the
## size of the same part clicked on the main sheet.
var boxes := {}
var skipped := {}
var done_order: Array = []  # parts in the order they were marked, for Undo
var pics: Array = []  # [path]: 0 = the main sheet, then the other pictures
var pic_texs: Array = []
var cur := 0  # picture on screen
var drag_from := Vector2(-1, -1)
var drag_to := Vector2(-1, -1)
var pic_pick := OptionButton.new()
var part_pick := OptionButton.new()
var adding := false  # the file dialog adds another picture
var pic := TextureRect.new()
var marks := Control.new()
var name_edit := LineEdit.new()
var kind_pick := OptionButton.new()
var tip_up := CheckBox.new()
var civ_pick := OptionButton.new()
var prompt := Label.new()
var skip_btn := Button.new()
var build_btn := Button.new()
var dlg = EditIO.file_dialog()


func _ready() -> void:
	layer = 20
	name = "NewChar"
	var bg := ColorRect.new()
	bg.color = Color("#262a33")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 10
	col.offset_top = 10
	col.offset_right = -10
	col.offset_bottom = -10
	add_child(col)
	var row1 := HBoxContainer.new()
	col.add_child(row1)
	_btn(row1, "Choose picture...", func(): dlg.popup_centered(Vector2i(900, 600)))
	_lbl(row1, "Name:")
	name_edit.placeholder_text = "foe_rogue"
	name_edit.custom_minimum_size = Vector2(170, 0)
	row1.add_child(name_edit)
	_lbl(row1, "Weapon:")
	for k in KINDS:
		kind_pick.add_item(k)
	row1.add_child(kind_pick)
	tip_up.text = "Weapon tip points UP in the picture"
	row1.add_child(tip_up)
	_lbl(row1, "Civilization:")
	civ_pick.add_item("None")
	for c in civs():
		civ_pick.add_item(String(c.get("n", c["id"])))
	row1.add_child(civ_pick)
	_btn(row1, "Cancel", func(): queue_free())
	if hurt_for != "":
		for c in row1.get_children():
			if c != row1.get_child(0) and not (c is Button and c.text == "Cancel"):
				c.visible = false
		build_btn.text = "Build hurt look"
	var row2 := HBoxContainer.new()
	col.add_child(row2)
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.add_theme_font_size_override("font_size", 20)
	row2.add_child(prompt)
	skip_btn.text = "Skip"
	skip_btn.pressed.connect(_skip)
	row2.add_child(skip_btn)
	_btn(row2, "Undo", _undo)
	var row3 := HBoxContainer.new()
	col.add_child(row3)
	_lbl(row3, "Picture:")
	pic_pick.item_selected.connect(func(i): _show(i))
	row3.add_child(pic_pick)
	_btn(row3, "+ Other picture...", func():
		if tex == null:
			return
		adding = true
		dlg.popup_centered(Vector2i(900, 600)))
	_lbl(row3, "   Redo a part:")
	part_pick.add_item("-")
	for pp in PARTS:
		part_pick.add_item(String(pp[0]))
	part_pick.item_selected.connect(func(i):
		if i > 0 and tex != null:
			step = i - 1
			_refresh())
	row3.add_child(part_pick)
	_lbl(row3, "   Click = pick the piece, drag a box = cut exactly that box")
	build_btn.text = "Build character"
	build_btn.pressed.connect(_build)
	row2.add_child(build_btn)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.gui_input.connect(_click)
	col.add_child(pic)
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	pic.add_child(marks)
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	dlg.use_native_dialog = true
	dlg.file_selected.connect(_open)
	add_child(dlg)
	_refresh()


func _btn(p: Node, t: String, f: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.pressed.connect(f)
	p.add_child(b)


func _lbl(p: Node, t: String) -> void:
	var l := Label.new()
	l.text = t
	p.add_child(l)


func _open(p: String) -> void:
	var img := Image.load_from_file(p)
	if img == null:
		prompt.text = "Could not open that picture."
		return
	if adding and not pics.is_empty():
		adding = false
		pics.append(p)
		pic_texs.append(ImageTexture.create_from_image(img))
		pic_pick.add_item("%d. %s" % [pics.size(), p.get_file()])
		_show(pics.size() - 1)
		return
	adding = false
	path = p
	tex = ImageTexture.create_from_image(img)
	pics = [p]
	pic_texs = [tex]
	pic_pick.clear()
	pic_pick.add_item("1. %s (main)" % p.get_file())
	cur = 0
	pic.texture = tex
	pts.clear()
	boxes.clear()
	skipped.clear()
	done_order.clear()
	step = 0
	_refresh()


func _show(i: int) -> void:
	cur = clampi(i, 0, pics.size() - 1)
	pic_pick.select(cur)
	pic.texture = pic_texs[cur]
	drag_from = Vector2(-1, -1)
	_refresh()


func _fit() -> Array:
	var ts: Vector2 = pic_texs[cur].get_size() if cur < pic_texs.size() else tex.get_size()
	var s: float = minf(pic.size.x / ts.x, pic.size.y / ts.y)
	return [s, (pic.size - ts * s) * 0.5]


func _click(ev: InputEvent) -> void:
	if tex == null or step >= PARTS.size():
		return
	var f := _fit()
	var t: Texture2D = pic_texs[cur]
	if ev is InputEventMouseMotion and drag_from.x >= 0:
		drag_to = (ev.position - f[1]) / f[0]
		marks.queue_redraw()
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = ((ev.position - f[1]) / f[0]).clamp(Vector2.ZERO, t.get_size() - Vector2.ONE)
	if ev.pressed:
		drag_from = p
		drag_to = p
		return
	if drag_from.x < 0:
		return
	var a := drag_from
	drag_from = Vector2(-1, -1)
	var n := String(PARTS[step][0])
	if a.distance_to(p) * f[0] < 8:  # a click
		if cur != 0:
			prompt.text = "On another picture, drag a box around the piece."
			marks.queue_redraw()
			return
		pts[n] = [int(p.x), int(p.y)]
		boxes.erase(n)
	else:
		var r := Rect2(a, Vector2.ZERO).expand(p)
		boxes[n] = {"pic": pics[cur], "r": [int(r.position.x), int(r.position.y), int(r.end.x), int(r.end.y)]}
		if cur == 0:
			pts.erase(n)
	_mark(n)


func _mark(n: String) -> void:
	skipped.erase(n)
	done_order.erase(n)
	done_order.append(n)
	part_pick.select(0)
	_next()


func _skip() -> void:
	var n := String(PARTS[step][0])
	pts.erase(n)
	boxes.erase(n)
	skipped[n] = true
	done_order.erase(n)
	done_order.append(n)
	_next()


## the first part not yet marked or skipped, or the end
func _next() -> void:
	step = PARTS.size()
	for i in PARTS.size():
		var n := String(PARTS[i][0])
		if not (pts.has(n) or boxes.has(n) or skipped.has(n)):
			step = i
			break
	_refresh()


func _undo() -> void:
	if done_order.is_empty():
		return
	var n: String = done_order.pop_back()
	# a part redone from another picture keeps its main-sheet click (the size), so Undo drops the box first
	if boxes.has(n):
		boxes.erase(n)
	else:
		pts.erase(n)
		skipped.erase(n)
	_next()


func _refresh() -> void:
	if tex == null:
		prompt.text = "1. Press \"Choose picture...\" and pick the Gemini parts sheet." if hurt_for == "" else "Hurt look for %s: press \"Choose picture...\" and pick the wounded parts sheet." % hurt_for
	elif step < PARTS.size():
		prompt.text = ("Click on %s   (%d / %d)" if hurt_for == "" else "Click on the hurt %s, or Skip   (%d / %d)") % [PARTS[step][1].replace("  (Skip if none)", ""), step + 1, PARTS.size()]
	else:
		prompt.text = "All parts marked. Type a name, choose the weapon, then press Build character." if hurt_for == "" else "Done. Press Build hurt look."
	skip_btn.disabled = tex == null or step >= PARTS.size() or not (PARTS[step][2] or hurt_for != "")
	build_btn.disabled = step < PARTS.size()
	marks.queue_redraw()


func _draw_marks() -> void:
	if tex == null:
		return
	var f := _fit()
	var font := ThemeDB.fallback_font
	if cur == 0:
		for n in pts:
			var q: Vector2 = Vector2(pts[n][0], pts[n][1]) * f[0] + f[1]
			var dim := boxes.has(n)  # replaced by a box on another picture: only its size is used
			marks.draw_circle(q, 7, Color(1, 0.2, 0.2, 0.4 if dim else 1.0))
			marks.draw_string_outline(font, q + Vector2(10, 5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
			marks.draw_string(font, q + Vector2(10, 5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	for n in boxes:
		if boxes[n]["pic"] != pics[cur]:
			continue
		var b: Array = boxes[n]["r"]
		var rr := Rect2(Vector2(b[0], b[1]) * f[0] + f[1], Vector2(b[2] - b[0], b[3] - b[1]) * f[0])
		marks.draw_rect(rr, Color(0.2, 0.9, 1.0), false, 2.0)
		marks.draw_string_outline(font, rr.position + Vector2(4, 16), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
		marks.draw_string(font, rr.position + Vector2(4, 16), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	if drag_from.x >= 0:
		marks.draw_rect(Rect2(drag_from * f[0] + f[1], Vector2.ZERO).expand(drag_to * f[0] + f[1]), Color(1, 0.9, 0.2), false, 2.0)


func _python() -> String:
	var p := OS.get_environment("LOCALAPPDATA").path_join("Programs/Python/Python312/python.exe")
	return p if FileAccess.file_exists(p) else "python"


func _build() -> void:
	if hurt_for != "":
		_build_hurt()
		return
	var id := name_edit.text.strip_edges().to_lower()
	var ok := RegEx.create_from_string("^[a-z][a-z0-9_]{2,30}$").search(id) != null
	if not ok:
		prompt.text = "Name: small English letters, numbers and _ only, like foe_rogue."
		return
	var custom := ProjectSettings.globalize_path("res://tools/rig_specs_custom.json")
	var mine: Dictionary = {}
	if FileAccess.file_exists(custom):
		mine = JSON.parse_string(FileAccess.get_file_as_string(custom))
	if RigData.RIGS.has(id) and not mine.has(id):
		prompt.text = "\"%s\" is already a game character. Choose another name." % id
		return
	if EditIO.web():
		# no Python in the browser: the picture and the marks go to Claude to build
		EditIO.queue_tool("new_rig.py", [path, id, KINDS[kind_pick.selected], "1" if tip_up.button_pressed else "0", _pts_file()]
			+ (["civ=" + String(civs()[civ_pick.selected - 1]["id"])] if civ_pick.selected > 0 else []))
		prompt.text = "Saved for Claude to build \"%s\". Close this window and press Send to Claude." % id
		return
	prompt.text = "Building %s ... (a few seconds)" % id
	build_btn.disabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	var out := []
	var code := OS.execute(_python(), [ProjectSettings.globalize_path("res://tools/new_rig.py"), path, id,
		KINDS[kind_pick.selected], "1" if tip_up.button_pressed else "0", _pts_file()], out, true)
	if code != 0:
		prompt.text = "Build failed: " + "\n".join(out).strip_edges().right(300)
		build_btn.disabled = false
		return
	var proj := ProjectSettings.globalize_path("res://")
	OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], [], true)
	var f := FileAccess.open("user://start_rig.txt", FileAccess.WRITE)
	f.store_string(id)
	f.close()
	if civ_pick.selected > 0:  # the editor reopens and stores it in the character's "In the game"
		FileAccess.open("user://start_civ.txt", FileAccess.WRITE).store_string(civs()[civ_pick.selected - 1]["id"])
	OS.set_restart_on_exit(true, ["--path", proj, "res://tools/rig_editor.tscn"])
	get_tree().quit()


func _build_hurt() -> void:
	if pts.is_empty() and boxes.is_empty():
		prompt.text = "Mark at least one hurt part."
		return
	if EditIO.web():
		EditIO.queue_tool("new_rig.py", ["--hurt", path, hurt_for, _pts_file()])
		prompt.text = "Saved for Claude to build the hurt look. Close this window and press Send to Claude."
		return
	prompt.text = "Building the hurt look ..."
	build_btn.disabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	var out := []
	var code := OS.execute(_python(), [ProjectSettings.globalize_path("res://tools/new_rig.py"), "--hurt", path, hurt_for,
		_pts_file()], out, true)
	if code != 0:
		prompt.text = "Build failed: " + "\n".join(out).strip_edges().right(300)
		build_btn.disabled = false
		return
	FileAccess.open("user://start_hurt.txt", FileAccess.WRITE).store_string("1")
	_restart(hurt_for)


func _restart(id: String) -> void:
	var proj := ProjectSettings.globalize_path("res://")
	OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], [], true)
	var f := FileAccess.open("user://start_rig.txt", FileAccess.WRITE)
	f.store_string(id)
	f.close()
	OS.set_restart_on_exit(true, ["--path", proj, "res://tools/rig_editor.tscn"])
	get_tree().quit()


func _pts_file() -> String:
	var p := OS.get_user_data_dir().path_join("new_rig_points.json")
	var f := FileAccess.open(p, FileAccess.WRITE)
	var all := pts.duplicate()
	if not boxes.is_empty():
		all["_boxes"] = boxes
	f.store_string(JSON.stringify(all))
	f.close()
	return p


## civilizations: Data.CIVS (intro thread) once merged, this list until then
const CIVS_FALLBACK := [{"id": "spain", "n": "Spain"}, {"id": "china", "n": "China"}, {"id": "japan", "n": "Japan"},
	{"id": "korea", "n": "Korea"}, {"id": "arabia", "n": "Arabia"}, {"id": "ottomans", "n": "Ottomans"},
	{"id": "byzantium", "n": "Byzantium"}, {"id": "sparta", "n": "Sparta"},
	{"id": "egypt", "n": "Egypt"}, {"id": "scotland", "n": "Scotland"}]


static func civs() -> Array:
	var c = Data.get("CIVS")
	return c if c is Array and not (c as Array).is_empty() else CIVS_FALLBACK
