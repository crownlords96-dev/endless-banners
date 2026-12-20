extends CanvasLayer
## 3D Studio (phase 1 of the 3D remake, Yahya Dec 20): add a 3D character and its
## animations without code, like the Rig Editor does for 2D rigs.
##   1. New character -> name
##   2. Model file: the rigged model (Mixamo FBX "With Skin", or GLB)
##   3. For each slot (idle, walk, strike ...): pick the animation file, press Play
##   4. Speed / hit moment of the selected slot, height of the character
##   5. Save, then "Test in arena"
## Files are stored by Char3D through EditIO (res:// on a computer, the browser copy on
## the iPad, which "Send to Claude" uploads).

signal closed
signal test_requested(id: String)

const FILTERS := ["*.fbx, *.glb ; 3D model or animation"]

var d := {}                # the open character's definition
var sel := "idle"          # selected slot
var holder: Node3D
var anim: AnimationPlayer
var spin := 0.5
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var pick: OptionButton
var rows := {}             # slot -> {"file": Label, "row": Control}
var status: Label
var w_height: SpinBox
var w_speed: SpinBox
var w_hit: HSlider
var l_sel: Label
var l_model: Label
var busy_ui := false
var dragging := false

func _ready() -> void:
	layer = 121
	var bg := ColorRect.new()
	bg.color = Color("#20140c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var split := HBoxContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	add_child(split)
	# ---- left: the form ----
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.x = 400
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(sc)
	var mg := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + side, 10)
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mg)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	mg.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := Label.new()
	title.text = "3D STUDIO"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_btn("Close", close))
	col.add_child(_note("1. Character"))
	var r1 := HBoxContainer.new()
	col.add_child(r1)
	pick = OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.item_selected.connect(func(i): open_char(pick.get_item_metadata(i)))
	r1.add_child(pick)
	r1.add_child(_btn("New...", _ask_new))
	col.add_child(_note("2. Model (Mixamo FBX \"With Skin\", or GLB)"))
	var r2 := HBoxContainer.new()
	col.add_child(r2)
	l_model = Label.new()
	l_model.text = "-"
	l_model.clip_text = true
	l_model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(l_model)
	r2.add_child(_btn("Model file...", func(): _pick_file("")))
	var r3 := HBoxContainer.new()
	col.add_child(r3)
	r3.add_child(_lab("Height (m)", 110))
	w_height = SpinBox.new()
	w_height.min_value = 1.2
	w_height.max_value = 4.0
	w_height.step = 0.05
	w_height.value = 2.2
	w_height.value_changed.connect(func(v): if not busy_ui: d["height"] = v; _rebuild())
	r3.add_child(w_height)
	col.add_child(_note("3. Animations: one file per slot, then Play"))
	for slot in Char3D.SLOTS:
		var row := HBoxContainer.new()
		col.add_child(row)
		var nm := _lab(slot, 70)
		nm.tooltip_text = Char3D.SLOT_HINT[slot]
		row.add_child(nm)
		var fl := Label.new()
		fl.text = "-"
		fl.clip_text = true
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fl.modulate = Color(1, 1, 1, 0.7)
		row.add_child(fl)
		row.add_child(_btn("File...", _pick_file.bind(slot)))
		row.add_child(_btn("Play", select.bind(slot)))
		row.add_child(_btn("X", _clear.bind(slot)))
		rows[slot] = {"file": fl, "name": nm}
	col.add_child(_note("4. Selected animation"))
	l_sel = Label.new()
	col.add_child(l_sel)
	var r4 := HBoxContainer.new()
	col.add_child(r4)
	r4.add_child(_lab("Speed", 110))
	w_speed = SpinBox.new()
	w_speed.min_value = 0.2
	w_speed.max_value = 3.0
	w_speed.step = 0.05
	w_speed.value = 1.0
	w_speed.value_changed.connect(func(v): _set_slot("speed", v))
	r4.add_child(w_speed)
	var r5 := HBoxContainer.new()
	col.add_child(r5)
	var hl := _lab("Hit moment", 110)
	hl.tooltip_text = "Where in the animation the blow lands (used for damage later)"
	r5.add_child(hl)
	w_hit = HSlider.new()
	w_hit.min_value = 0.0
	w_hit.max_value = 1.0
	w_hit.step = 0.01
	w_hit.value = 0.5
	w_hit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_hit.value_changed.connect(func(v): _set_slot("hit", v); _show_hit(v))
	r5.add_child(w_hit)
	col.add_child(_note("5. Finish"))
	var r6 := HBoxContainer.new()
	col.add_child(r6)
	r6.add_child(_btn("Save", save))
	r6.add_child(_btn("Test in arena", _test))
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.modulate = Color("#ffe9a8")
	col.add_child(status)
	# ---- right: the preview ----
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.gui_input.connect(_on_preview_input)
	split.add_child(box)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	_build_stage()
	_fill_pick("")
	open_char(pick.get_item_metadata(0))

func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b

func _lab(t: String, w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = w
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l

func _note(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.modulate = Color("#e8c877")
	l.add_theme_font_size_override("font_size", 13)
	return l

func say(t: String) -> void:
	status.text = t

# ---------------- stage ----------------
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#3a2a1c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffe2b8")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.7
	cm.height = 0.12
	disc.mesh = cm
	disc.position.y = -0.06
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#b98a52")
	disc.material_override = m
	world.add_child(disc)
	cam = Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.position = Vector3(0, 1.5, 5.6)
	cam.look_at(Vector3(0, 1.1, 0))
	cam.make_current()

func _on_preview_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag:
		spin += e.relative.x * 0.01
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		spin += e.relative.x * 0.01
	if holder != null:
		holder.rotation.y = spin

# ---------------- character ----------------
func _fill_pick(want: String) -> void:
	pick.clear()
	var i := 0
	for id in Char3D.ids():
		var dd := Char3D.def(id)
		pick.add_item(String(dd.get("name", id)) + ("  (built in)" if Char3D.BUILTIN.has(id) else ""))
		pick.set_item_metadata(i, id)
		if id == want:
			pick.select(i)
		i += 1

func open_char(id: String) -> void:
	d = Char3D.def(id)
	if not d.has("anims"):
		d["anims"] = {}
	busy_ui = true
	w_height.value = float(d.get("height", 2.2))
	busy_ui = false
	_rebuild()
	select(sel)
	say("Built-in character: look only, it cannot be changed." if d.has("builtin") else "")

func _locked() -> bool:
	if d.has("builtin"):
		say("This one is built in. Press New... to add your own character.")
		return true
	return false

func _ask_new() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "New character"
	var le := LineEdit.new()
	le.placeholder_text = "Name, e.g. Saladin"
	le.custom_minimum_size.x = 260
	dlg.add_child(le)
	dlg.register_text_enter(le)
	add_child(dlg)
	dlg.confirmed.connect(func():
		new_char(le.text)
		dlg.queue_free())
	dlg.canceled.connect(dlg.queue_free)
	dlg.popup_centered()
	le.grab_focus()

func new_char(nm: String) -> void:
	nm = nm.strip_edges()
	var id := nm.to_lower().replace(" ", "_").validate_filename()
	if id == "" or Char3D.BUILTIN.has(id):
		say("Type a name first (not one that is already built in).")
		return
	d = Char3D.def(id)
	d["name"] = nm
	Char3D.save_def(d)
	_fill_pick(id)
	open_char(id)
	say("Created \"%s\". Now pick its model file." % nm)

func _pick_file(slot: String) -> void:
	if _locked():
		return
	var fd = EditIO.file_dialog()
	fd.file_mode = 0   # open one file
	fd.access = 2      # the whole device
	fd.filters = PackedStringArray(FILTERS)
	fd.use_native_dialog = true
	fd.title = "Model file" if slot == "" else "Animation for " + slot
	add_child(fd)
	fd.file_selected.connect(func(p): take_file(slot, p))
	fd.popup_centered(Vector2i(760, 460))

## A picked file becomes the character's model (slot "") or the animation of a slot.
func take_file(slot: String, path: String) -> void:
	if _locked():
		return
	var ext := path.get_extension().to_lower()
	if not ext in ["fbx", "glb"]:
		say("Only .fbx or .glb files work here.")
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		say("Could not read that file.")
		return
	var nm := ("model." if slot == "" else "anim_%s." % slot) + ext
	var dst := Char3D.DIR + String(d["id"]) + "/" + nm
	Char3D.ensure_dir(String(d["id"]))
	if not EditIO.save_bytes(dst, bytes):
		say("Could not store the file.")
		return
	# check that the file really holds what the slot needs
	var probe := Char3D.scene_from(dst)
	if probe == null:
		say("This file could not be opened as a 3D file.")
		return
	var has_mesh := not probe.find_children("*", "MeshInstance3D", true, false).is_empty()
	var has_anim := Char3D._clip(probe) != null
	probe.free()
	Char3D._clips.erase(dst)
	if slot == "":
		if not has_mesh:
			say("This file has no model in it. In Mixamo download with Skin = \"With Skin\".")
			return
		d["model"] = nm
		say("Model set (%d KB). Now add the animations." % (bytes.size() / 1024))
	else:
		if not has_anim:
			say("This file has no animation in it.")
			return
		var cur: Dictionary = d["anims"].get(slot, {})
		cur["file"] = nm
		if not cur.has("speed"): cur["speed"] = 1.0
		if not cur.has("hit"): cur["hit"] = 0.5
		d["anims"][slot] = cur
		sel = slot
		say("Animation for \"%s\" set (%d KB)." % [slot, bytes.size() / 1024])
	Char3D.save_def(d)
	_rebuild()
	select(sel)

func _clear(slot: String) -> void:
	if _locked() or not d["anims"].has(slot):
		return
	d["anims"].erase(slot)
	Char3D.save_def(d)
	_rebuild()
	select(sel)

func _rebuild() -> void:
	if holder != null:
		holder.queue_free()
	holder = Char3D.build(String(d["id"])) if d.has("builtin") else _build_live()
	holder.rotation.y = spin
	world.add_child(holder)
	anim = holder.get_meta("anim") if holder.has_meta("anim") else null
	l_model.text = String(d.get("builtin", d.get("model", "-"))).get_file() if (d.has("builtin") or String(d.get("model", "")) != "") else "- none yet -"
	for slot in rows:
		var has := anim != null and anim.has_animation(slot)
		var f := ""
		if d.has("builtin"):
			f = String(d["map"].get(slot, ""))
		else:
			f = String(d["anims"].get(slot, {}).get("file", ""))
		rows[slot]["file"].text = (f if f != "" else "-") + ("" if has or f == "" else "  (not loaded)")
		rows[slot]["name"].modulate = Color("#9be28a") if has else Color(1, 1, 1, 0.85)

## the open definition may be newer than the saved one: save, then build from disk
func _build_live() -> Node3D:
	Char3D.save_def(d)
	return Char3D.build(String(d["id"]))

func select(slot: String) -> void:
	sel = slot
	var a: Dictionary = d.get("anims", {}).get(slot, {})
	busy_ui = true
	w_speed.value = float(a.get("speed", 1.0))
	w_hit.value = float(a.get("hit", 0.5))
	busy_ui = false
	var has := anim != null and anim.has_animation(slot)
	l_sel.text = "%s  -  %s%s" % [slot, Char3D.SLOT_HINT[slot], "" if has else "   (no file yet)"]
	if has:
		anim.speed_scale = float(a.get("speed", 1.0))
		anim.play(slot, 0.15)
		anim.seek(0.0)

func _set_slot(key: String, v: float) -> void:
	if busy_ui or d.has("builtin") or not d["anims"].has(sel):
		return
	d["anims"][sel][key] = v
	if key == "speed" and anim != null:
		anim.speed_scale = v

## dragging "Hit moment" freezes the animation on that frame so the blow can be placed
func _show_hit(v: float) -> void:
	if busy_ui or anim == null or not anim.has_animation(sel):
		return
	anim.play(sel)
	anim.seek(anim.get_animation(sel).length * v, true)
	anim.pause()

func _process(_dt: float) -> void:
	# a one-shot animation plays again after a short rest, so it can be watched
	if anim != null and not anim.is_playing() and anim.has_animation(sel) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if anim.get_animation(sel).loop_mode == Animation.LOOP_NONE and anim.current_animation_position >= anim.get_animation(sel).length - 0.01:
			anim.play(sel)
			anim.seek(0.0)

func save() -> void:
	if _locked():
		return
	if Char3D.save_def(d):
		say("Saved." + ("  Press \"Send to Claude\" in the editor bar to send it." if EditIO.web() else ""))
	else:
		say("Could not save.")

func _test() -> void:
	if not d.has("builtin"):
		if String(d.get("model", "")) == "":
			say("Pick the model file first.")
			return
		Char3D.save_def(d)
	test_requested.emit(String(d["id"]))

func close() -> void:
	closed.emit()
	queue_free()

# ---------------- dev: godot -- --studio3d dir=/path [shot] ----------------
## Makes a character "studio_test" from Mixamo files in a folder (walk.fbx, idle.fbx,
## draw.fbx, react.fbx, death.fbx), saves pictures, then tries it in the arena.
func demo(dir: String, shot: bool) -> void:
	new_char("Studio Test")
	take_file("", dir + "/walk.fbx")
	for pair in [["idle", "idle"], ["walk", "walk"], ["strike", "draw"], ["hit", "react"], ["death", "death"]]:
		take_file(pair[0], dir + "/" + pair[1] + ".fbx")
	select("walk")
	await get_tree().create_timer(0.6).timeout
	await _snap("studio_walk", shot)
	select("strike")
	w_hit.value = 0.7
	await get_tree().create_timer(0.3).timeout
	await _snap("studio_hit_moment", shot)
	save()
	print("STUDIO OK slots=", anim.get_animation_list() if anim != null else [], " def=", JSON.stringify(d))
	_test()
	await get_tree().create_timer(0.5).timeout
	get_parent().b3d.demo_shots(shot)

func _snap(nm: String, shot: bool) -> void:
	if not shot:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % nm)
