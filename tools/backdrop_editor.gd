## Backgrounds: opened from the Rig Editor ("Backgrounds..." button).
## Battle and arena backgrounds made of layers (Yahya, Dec 15):
##   Setup    - name, where the game uses it (story battles / arena), ground line
##   Layers   - how many layers, a picture for each (Gemini art on flat green
##              #00FF00 is keyed out), how much each follows the camera, slides,
##              floats, its shift and see-through
##   Effects  - weather, birds, clouds, animated strips (banners, torches...) and
##              their anchor points: click the preview to place them
##   Gemini   - ready prompts for the whole scene, each layer, clouds and effects
## The live preview at the top is the game's own drawing (Backdrops.draw_world)
## at the phone's landscape size, so what you see is what the duel shows.
## Pictures are copied to assets/art/backdrops/<id>/; Save writes
## scripts/backdrop_edits.gd. Upload with "Save + upload to GitHub".
extends Window

const PICS := ["png", "jpg", "jpeg", "webp"]
const BASE := "res://assets/art/backdrops"
# the battle on a landscape phone (720x405 screen, 3 screen pixels per game pixel)
const VW := 240.0
const VH := 135.0
const GY := 84.0
const PS := 3.0
const W := VW + 1.0     # what battle.gd passes to draw_world as the view width
const PIC_H := 240          # layer pictures are this many pixels high in the game
const USES := ["", "off", "battle", "arena", "both"]
const USE_NAMES := ["Game default", "Not used yet (draft)", "Story battles", "Arena", "Story battles + Arena"]
const MATS := ["stone", "sand", "dirt", "grass", "snow"]
const WEATHER := ["pollen", "leaves", "dust", "snow", "embers", "fireflies", "stars", "confetti", "roses", "fireworks", "streamers"]
# layers back to front: name, camera follow, what it holds (for the Gemini prompt)
const LAYER_POOL := {
	"sky": [0.05, "only the sky: its colour gradient, the sun or the moon, a few stars at night; no clouds, no buildings"],
	"far": [0.15, "only the farthest things: mountains or hills on the horizon, as soft silhouettes"],
	"far2": [0.25, "only the distant skyline: far city walls, towers, domes or a castle"],
	"fog": [0.3, "only a soft band of mist or haze in front of the distant skyline"],
	"mid": [0.4, "only the middle distance: houses, trees, walls between the skyline and the street"],
	"mid2": [0.55, "only the closer middle buildings and trees, just behind the street"],
	"near": [0.8, "only the closest buildings, walls, arches and props right behind the duel"],
	"ground": [1.0, "only the ground the fighters stand on and the small props at its front edge"],
}
const PRESETS := {
	1: ["near"], 2: ["sky", "near"], 3: ["sky", "mid", "near"], 4: ["sky", "far", "mid", "near"],
	5: ["sky", "far", "mid", "near", "ground"], 6: ["sky", "far", "far2", "mid", "near", "ground"],
	7: ["sky", "far", "far2", "mid", "mid2", "near", "ground"],
	8: ["sky", "far", "far2", "fog", "mid", "mid2", "near", "ground"],
}
const FX_KINDS := ["anim", "glow", "moon", "falls", "fountain", "sparkle"]
const FX_NAMES := {"anim": "Animated strip", "glow": "Light glow", "moon": "Moon glow", "falls": "Waterfall",
	"fountain": "Fountain", "sparkle": "Sparkles"}
const STRIP_IDEAS := {
	"banner": "a cloth banner hanging from a pole, waving in the wind",
	"torch": "a wall torch flame flickering",
	"smoke": "a small puff of chimney smoke rising and fading",
	"brazier": "fire burning in a stone brazier",
	"water": "a small waterfall pouring down",
	"bird": "a small bird flapping its wings, side view",
}

var host: Node
var ed := {}            # all edits (Backdrops.edits() shape)
var dirty := false
var cur := ""           # background id being edited
var loading := false

var blist := ItemList.new()
var ids: Array = []
var tabs := TabContainer.new()
var note := Label.new()
var save_btn := Button.new()
var stage := Control.new()      # the preview (clips)
var world := Node2D.new()       # draws the backdrop in game pixels
var overlay := Control.new()    # anchor points, ground line, fighters
var pan := HSlider.new()
var auto_pan := CheckBox.new()
var show_pts := CheckBox.new()
var show_men := CheckBox.new()
var playing := true
var clock := 0.0
var scroll := 240.0
var sel_fx := -1                # selected anchor point (index in life.fx)
var dragging := false
var last_strip := {}            # name -> Image (keyed strip, to cut again with another frame count)
var prompt_box: TextEdit
var theme_box: TextEdit


func _ready() -> void:
	title = "Backgrounds (battle + arena)"
	size = Vector2i(1280, 880)
	wrap_controls = false
	close_requested.connect(_close)
	Backdrops.prefer_files = true
	ed = Backdrops.edits().duplicate(true)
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
	# ---- left: the backgrounds ----
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250
	root.add_child(left)
	_head(left, "Backgrounds")
	blist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	blist.item_selected.connect(func(i): _select(String(ids[i])))
	left.add_child(blist)
	_small(left, "[battle] story duels   [arena] arena duels   * changed here")
	var newb := Button.new()
	newb.text = "+ New background"
	newb.pressed.connect(_new_bg)
	left.add_child(newb)
	var delb := Button.new()
	delb.text = "Remove my changes / background"
	delb.pressed.connect(_remove_bg)
	left.add_child(delb)
	# ---- right: preview + tabs ----
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	stage.custom_minimum_size = Vector2(VW * PS, VH * PS)
	stage.clip_contents = true
	stage.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(stage)
	var sky := ColorRect.new()
	sky.color = Color(0.05, 0.05, 0.07)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(sky)
	world.scale = Vector2(PS, PS)
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.draw.connect(_draw_world)
	stage.add_child(world)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	overlay.gui_input.connect(_stage_input)
	stage.add_child(overlay)
	var prow := HBoxContainer.new()
	right.add_child(prow)
	var pb := Button.new()
	pb.text = "❚❚ Pause"
	pb.pressed.connect(func():
		playing = not playing
		pb.text = "❚❚ Pause" if playing else "▶ Play")
	prow.add_child(pb)
	auto_pan.text = "Camera moves"
	auto_pan.button_pressed = true
	prow.add_child(auto_pan)
	var pl := Label.new()
	pl.text = "  Camera:"
	prow.add_child(pl)
	pan.min_value = 0
	pan.max_value = VW * 2.0
	pan.value = scroll
	pan.custom_minimum_size.x = 220
	pan.value_changed.connect(func(v):
		auto_pan.button_pressed = false
		scroll = v)
	prow.add_child(pan)
	show_pts.text = "Points"
	show_pts.button_pressed = true
	show_pts.toggled.connect(func(_on): overlay.queue_redraw())
	prow.add_child(show_pts)
	show_men.text = "Fighters"
	show_men.button_pressed = true
	prow.add_child(show_men)
	var ab := Button.new()
	ab.text = "Crowd walks in"
	ab.pressed.connect(func():
		Backdrops.arena_start()
		Backdrops.set_crowd(1.0))
	prow.add_child(ab)
	var cb := Button.new()
	cb.text = "Cheer"
	cb.pressed.connect(func():
		Backdrops.cheer(1.0)
		Backdrops.celebrate())
	prow.add_child(cb)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(tabs)
	var bottom := HBoxContainer.new()
	outer.add_child(bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.text = "Pick a background or make a new one. The preview shows it as the duel will."
	bottom.add_child(note)
	save_btn.text = "Save backgrounds"
	save_btn.custom_minimum_size = Vector2(180, 40)
	save_btn.pressed.connect(_save)
	bottom.add_child(save_btn)
	var upb := Button.new()
	upb.text = "Save + upload to GitHub"
	upb.custom_minimum_size = Vector2(200, 40)
	upb.pressed.connect(func():
		_save()
		if host != null and host.has_method("_upload"):
			host.call("_upload")
			note.text = "Saved. Uploading (watch the Rig Editor's upload button)."
		else:
			note.text = "Saved. Upload with the Rig Editor's \"Save all + upload to GitHub\".")
	bottom.add_child(upb)
	_relist()
	var first := Backdrops.BATTLE_ID
	for id in ed:
		first = String(id)
	_select(first)


func _process(dt: float) -> void:
	if playing:
		clock += dt
	if auto_pan.button_pressed:
		scroll = VW + sin(clock * 0.35) * VW * 0.8
		pan.set_value_no_signal(scroll)
	world.position.x = -scroll * PS
	world.queue_redraw()
	overlay.queue_redraw()


# ---------------- the list ----------------
func _relist() -> void:
	ids.clear()
	blist.clear()
	for b in Backdrops.all():
		var id := String(b["id"])
		ids.append(id)
		var u := String(b.get("use", ""))
		var tag := ""
		if u == "battle" or u == "both" or (u == "" and id == Backdrops.BATTLE_ID):
			tag += " [battle]"
		if u == "arena" or u == "both" or (u == "" and b.get("arena", false)):
			tag += " [arena]"
		if ed.has(id):
			tag += " *"
		blist.add_item("%s  %s" % [String(b.get("name", id.capitalize())), tag])
	var i := ids.find(cur)
	if i >= 0:
		blist.select(i)


func _select(id: String) -> void:
	cur = id
	sel_fx = -1
	var i := ids.find(id)
	if i >= 0:
		blist.select(i)
	Backdrops.forget(id)
	_build()


## The editable settings of the current background (made on first change).
func _e() -> Dictionary:
	if not ed.has(cur):
		var b := Backdrops.entry(cur)
		var e := {"name": String(b.get("name", cur.capitalize())), "use": "",
			"floor": float(b.get("floor", 0.85)), "g": String(b.get("g", "#8a7a66")), "d": String(b.get("d", "#4d4438")),
			"mat": String(b.get("mat", "stone")), "wind": float(b.get("wind", 0.3))}
		var ls: Array = []
		for l in b.get("layers", Backdrops.LAYERS):
			ls.append([String(l[0]), float(l[1]), (l[2] if l.size() > 2 else {}).duplicate(true)])
		if not b.has("layers") and not _has_layer_files(cur, ls):
			ls = []   # one picture, no layers yet
		e["layers"] = ls
		e["life"] = Backdrops.life_of(cur).duplicate(true)
		ed[cur] = e
		Backdrops.use_edits(ed)
	return ed[cur]


## The layers of the current background as they are now (edited or the game's).
func _cur_layers() -> Array:
	if ed.has(cur):
		return _layers()
	var b := Backdrops.entry(cur)
	if b.has("layers"):
		return b["layers"]
	return Backdrops.LAYERS if _has_layer_files(cur, Backdrops.LAYERS) else []


func _has_layer_files(id: String, ls: Array) -> bool:
	for l in ls:
		if not FileAccess.file_exists("%s/%s/%s.png" % [BASE, id, l[0]]):
			return false
	return true


func _life() -> Dictionary:
	var e := _e()
	if not e.has("life"):
		e["life"] = {}
	return e["life"]


func _fxs() -> Array:
	var lf := _life()
	if not lf.has("fx"):
		lf["fx"] = []
	return lf["fx"]


func _layers() -> Array:
	var e := _e()
	if not e.has("layers"):
		e["layers"] = []
	return e["layers"]


func _new_bg() -> void:
	var d := AcceptDialog.new()
	d.title = "New background"
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = "Name (for example: Desert fortress)"
	v.add_child(l)
	var le := LineEdit.new()
	le.custom_minimum_size.x = 320
	v.add_child(le)
	d.add_child(v)
	d.confirmed.connect(func():
		var nm := le.text.strip_edges()
		if nm == "":
			return
		var id := nm.to_lower().replace(" ", "_")
		var clean := ""
		for ch in id:
			if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
				clean += ch
		id = clean if clean != "" else "bg"
		while ids.has(id):
			id += "_2"
		var ls: Array = []
		for n in PRESETS[4]:
			ls.append([n, float(LAYER_POOL[n][0]), {}])
		ed[id] = {"name": nm, "use": "off", "floor": 0.85, "g": "#8a7a66", "d": "#4d4438", "mat": "stone", "wind": 0.3,
			"layers": ls, "life": {"wx": [], "fx": []}, "theme": ""}
		Backdrops.use_edits(ed)
		_changed()
		_relist()
		_select(id)
		tabs.current_tab = 3
		note.text = "Made \"%s\". Write what it shows on the Gemini tab, copy the prompts, then add each layer's picture." % nm)
	add_child(d)
	d.popup_centered()
	le.grab_focus()


func _remove_bg() -> void:
	if not ed.has(cur):
		note.text = "Nothing changed here for this background."
		return
	var made := not Backdrops._in_list(cur)
	var d := ConfirmationDialog.new()
	d.dialog_text = ("Delete the background \"%s\" and its pictures?" if made else "Undo all my changes to \"%s\"?") % cur
	d.confirmed.connect(func():
		ed.erase(cur)
		if made:
			var dir := ProjectSettings.globalize_path("%s/%s" % [BASE, cur])
			for f in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir + "/" + f)
			DirAccess.remove_absolute(dir)
		Backdrops.use_edits(ed)
		_changed()
		_relist()
		_select(Backdrops.BATTLE_ID))
	add_child(d)
	d.popup_centered()


# ---------------- the tabs ----------------
func _build() -> void:
	loading = true
	var keep := tabs.current_tab
	for c in tabs.get_children():
		tabs.remove_child(c)
		c.queue_free()
	_tab_setup()
	_tab_layers()
	_tab_effects()
	_tab_gemini()
	tabs.current_tab = clampi(keep, 0, 3)
	loading = false


func _page(t: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = t
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	return v


func _tab_setup() -> void:
	var v := _page("Setup")
	var b := Backdrops.entry(cur)
	var r1 := HBoxContainer.new()
	v.add_child(r1)
	var nl := Label.new()
	nl.text = "Name"
	r1.add_child(nl)
	var ne := LineEdit.new()
	ne.text = String(b.get("name", cur.capitalize()))
	ne.custom_minimum_size.x = 260
	ne.text_changed.connect(func(tx):
		_e()["name"] = tx
		_changed())
	ne.text_submitted.connect(func(_tx): _relist())
	r1.add_child(ne)
	var ul := Label.new()
	ul.text = "   Used in"
	r1.add_child(ul)
	var up := OptionButton.new()
	for n in USE_NAMES:
		up.add_item(n)
	up.select(maxi(0, USES.find(String(b.get("use", "")))))
	up.item_selected.connect(func(i):
		_e()["use"] = USES[i]
		_changed()
		_relist())
	r1.add_child(up)
	_small(v, "Story battles / Arena: the game fights there instead of its own pick. Draft: only here, to try it first.")
	var r2 := HBoxContainer.new()
	v.add_child(r2)
	_num(r2, "Ground line (0-1 of the picture height)", float(b.get("floor", 0.85)), 0.4, 0.98, 0.005, func(x):
		_e()["floor"] = x
		_changed())
	_num(r2, "   Wind", float(b.get("wind", 0.3)), 0.0, 1.5, 0.05, func(x):
		_e()["wind"] = x
		_changed())
	_small(v, "The ground line is where the fighters' feet stand: the yellow line in the preview must sit on the painted floor.")
	var r3 := HBoxContainer.new()
	v.add_child(r3)
	var gl := Label.new()
	gl.text = "Ground colours (below the picture)"
	r3.add_child(gl)
	for k in ["g", "d"]:
		var cp := ColorPickerButton.new()
		cp.color = Color(String(b.get(k, "#808080")))
		cp.custom_minimum_size = Vector2(60, 28)
		cp.color_changed.connect(func(c):
			_e()[k] = "#" + c.to_html(false)
			_changed())
		r3.add_child(cp)
	var ml := Label.new()
	ml.text = "   Ground is made of"
	r3.add_child(ml)
	var mp := OptionButton.new()
	for m in MATS:
		mp.add_item(m)
	mp.select(maxi(0, MATS.find(String(b.get("mat", "stone")))))
	mp.item_selected.connect(func(i):
		_e()["mat"] = MATS[i]
		_changed())
	r3.add_child(mp)
	_small(v, "Ground material sets the dust and cracks when someone hits the ground.")


func _tab_layers() -> void:
	var v := _page("Layers")
	var ls: Array = _cur_layers()
	var r := HBoxContainer.new()
	v.add_child(r)
	var l := Label.new()
	l.text = "Number of layers"
	r.add_child(l)
	var n := SpinBox.new()
	n.min_value = 1
	n.max_value = 12
	n.value = maxi(1, ls.size())
	r.add_child(n)
	var apply := Button.new()
	apply.text = "Set"
	apply.pressed.connect(func(): _set_count(int(n.value)))
	r.add_child(apply)
	_small(r, "  Back (sky) to front (ground). Each layer is one Gemini picture; the camera moves far layers less, so the place has depth.")
	if ls.is_empty():
		_small(v, "This background is one flat picture (no layers yet). Set a number of layers to split it.")
		return
	for li in ls.size():
		_layer_row(v, li, ls[li])


func _set_count(n: int) -> void:
	var ls := _layers()
	var names: Array = PRESETS.get(n, PRESETS[8]).duplicate()
	var k := 1
	while names.size() < n:
		names.insert(names.size() - 1, "detail_%d" % k)
		k += 1
	var out: Array = []
	for nm in names:
		var found: Array = []
		for l in ls:
			if l[0] == nm:
				found = l
		if found.is_empty():
			var pool: Array = LAYER_POOL.get(nm, [0.9, "only the extra details of this layer"])
			var o := {}
			if nm == "fog":
				o = {"drift": 3.0, "alpha": 0.7}
			found = [nm, float(pool[0]), o]
		out.append(found)
	_e()["layers"] = out
	Backdrops.forget(cur)
	_changed()
	_build()
	note.text = "%d layers. Add a picture to each (the Gemini tab has a prompt for every layer)." % n


func _layer_row(v: VBoxContainer, li: int, l: Array) -> void:
	var nm := String(l[0])
	var o: Dictionary = l[2] if l.size() > 2 else {}
	var p := "%s/%s/%s.png" % [BASE, cur, nm]
	var box := PanelContainer.new()
	v.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	box.add_child(h)
	var th := TextureRect.new()
	th.custom_minimum_size = Vector2(150, 50)
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	th.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if FileAccess.file_exists(p):
		var im := Image.load_from_file(ProjectSettings.globalize_path(p))
		if im != null and not im.is_empty():
			th.texture = ImageTexture.create_from_image(im)
	h.add_child(th)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var r1 := HBoxContainer.new()
	col.add_child(r1)
	var lab := Label.new()
	lab.text = "%d." % (li + 1)
	r1.add_child(lab)
	var ne := LineEdit.new()
	ne.text = nm
	ne.custom_minimum_size.x = 110
	ne.text_submitted.connect(func(tx): _rename_layer(li, tx))
	ne.focus_exited.connect(func(): _rename_layer(li, ne.text))
	r1.add_child(ne)
	var st := Label.new()
	st.text = "✓ picture" if th.texture != null else "✗ no picture yet"
	st.add_theme_color_override("font_color", Color(0.5, 1, 0.5) if th.texture != null else Color(1, 0.55, 0.45))
	r1.add_child(st)
	var key := CheckBox.new()
	key.text = "Remove green"
	key.button_pressed = nm != "sky"
	key.tooltip_text = "Gemini draws the layer on flat green #00FF00: make it see-through."
	r1.add_child(key)
	var pick := Button.new()
	pick.text = "Pick picture..."
	pick.pressed.connect(func(): _file(func(src): _attach_layer(li, src, key.button_pressed)))
	r1.add_child(pick)
	var gp := Button.new()
	gp.text = "Copy Gemini prompt"
	gp.pressed.connect(func():
		var tx := _layer_prompt(nm, String(o.get("desc", "")))
		DisplayServer.clipboard_set(tx)
		prompt_box.text = tx
		note.text = "Copied the prompt for layer \"%s\". Paste it in Gemini with the full scene picture attached." % nm)
	r1.add_child(gp)
	var upb := Button.new()
	upb.text = "▲"
	upb.tooltip_text = "Move back"
	upb.pressed.connect(func(): _move_layer(li, -1))
	r1.add_child(upb)
	var dnb := Button.new()
	dnb.text = "▼"
	dnb.tooltip_text = "Move front"
	dnb.pressed.connect(func(): _move_layer(li, 1))
	r1.add_child(dnb)
	var r2 := HBoxContainer.new()
	col.add_child(r2)
	_num(r2, "Follows camera", float(l[1]), 0.0, 1.5, 0.01, func(x): _set_layer(li, -1, x))
	_num(r2, " Slides by itself", float(o.get("drift", 0.0)), -40.0, 40.0, 0.5, func(x): _set_layer(li, "drift", x))
	_num(r2, " Floats", float(o.get("bob", 0.0)), 0.0, 20.0, 0.5, func(x): _set_layer(li, "bob", x))
	var r2b := HBoxContainer.new()
	col.add_child(r2b)
	_num(r2b, "Shift x", float(o.get("x", 0.0)), -400.0, 400.0, 1.0, func(x): _set_layer(li, "x", x))
	_num(r2b, " y", float(o.get("y", 0.0)), -200.0, 200.0, 1.0, func(x): _set_layer(li, "y", x))
	_num(r2b, " See-through", float(o.get("alpha", 1.0)), 0.05, 1.0, 0.05, func(x): _set_layer(li, "alpha", x))
	var r3 := HBoxContainer.new()
	col.add_child(r3)
	var dl := Label.new()
	dl.text = "Holds (for the prompt):"
	r3.add_child(dl)
	var de := LineEdit.new()
	de.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	de.placeholder_text = String(LAYER_POOL.get(nm, [0, "only the things of this layer"])[1])
	de.text = String(o.get("desc", ""))
	de.text_changed.connect(func(tx): _set_layer(li, "desc", tx))
	r3.add_child(de)


func _set_layer(li: int, k, x) -> void:
	if loading:
		return
	var ls := _layers()
	if li >= ls.size():
		return
	if typeof(k) == TYPE_INT:
		ls[li][1] = float(x)
	else:
		if ls[li].size() < 3:
			ls[li].append({})
		var o: Dictionary = ls[li][2]
		if (k == "alpha" and float(x) >= 1.0) or (typeof(x) != TYPE_STRING and float(x) == 0.0 and k != "alpha") or (typeof(x) == TYPE_STRING and x == ""):
			o.erase(k)
		else:
			o[k] = x
	Backdrops.forget(cur)
	_changed()


func _rename_layer(li: int, tx: String) -> void:
	var ls := _layers()
	tx = tx.strip_edges().to_lower().replace(" ", "_")
	if tx == "" or li >= ls.size() or ls[li][0] == tx:
		return
	var old := "%s/%s/%s.png" % [BASE, cur, ls[li][0]]
	if FileAccess.file_exists(old):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(old), ProjectSettings.globalize_path("%s/%s/%s.png" % [BASE, cur, tx]))
	ls[li][0] = tx
	Backdrops.forget(cur)
	_changed()
	_build()


func _move_layer(li: int, dir: int) -> void:
	var ls := _layers()
	var j := li + dir
	if j < 0 or j >= ls.size():
		return
	var t = ls[li]
	ls[li] = ls[j]
	ls[j] = t
	# effect points move with their layer
	for fx in _fxs():
		if int(fx["l"]) == li:
			fx["l"] = j
		elif int(fx["l"]) == j:
			fx["l"] = li
	Backdrops.forget(cur)
	_changed()
	_build()


## A Gemini layer picture -> the game: green made see-through, shrunk to
## 240 pixels high (a wide panorama keeps its width).
func _attach_layer(li: int, src: String, key: bool) -> void:
	var im := _read(src)
	if im == null:
		return
	var ls := _layers()
	var nm := String(ls[li][0])
	var th := PIC_H
	var tw := int(round(im.get_width() * float(th) / im.get_height()))
	if im.get_width() <= im.get_height() * 1.5:
		tw = 320   # one screen picture: the game's 320x240
	if key:
		# key at double size, then shrink: clean edges without green fringes
		im.resize(tw * 2, th * 2, Image.INTERPOLATE_NEAREST)
		_key_green(im)
		im.fix_alpha_edges()
		im.resize(tw, th, Image.INTERPOLATE_BILINEAR)
		_crisp_alpha(im)
	else:
		im.resize(tw, th, Image.INTERPOLATE_BILINEAR)
	var dest := "%s/%s/%s.png" % [BASE, cur, nm]
	if not _write(im, dest):
		return
	Backdrops.forget(cur)
	_changed()
	_build()
	_reimport()
	note.text = "Layer \"%s\" added (%dx%d). Check the preview; set how much it follows the camera." % [nm, tw, th]


# ---------------- effects + anchor points ----------------
func _tab_effects() -> void:
	var v := _page("Effects + points")
	var lf: Dictionary = Backdrops.life_of(cur)
	if ed.has(cur):
		lf = _life()
	_head(v, "Weather")
	var wr := HFlowContainer.new()
	v.add_child(wr)
	var wx: Array = lf.get("wx", [])
	for k in WEATHER:
		var c := CheckBox.new()
		c.text = k
		c.button_pressed = wx.has(k)
		c.toggled.connect(func(on):
			var w: Array = _life().get("wx", [])
			w.erase(k)
			if on:
				w.append(k)
			_life()["wx"] = w
			_changed())
		wr.add_child(c)
	_small(v, "confetti, roses, fireworks and streamers play when the arena crowd cheers or the duel is won.")
	_head(v, "Birds and clouds")
	var br := HBoxContainer.new()
	v.add_child(br)
	var bd: Array = lf.get("birds", [Rect2(0, 10, 320, 50), "#3a3a48", 0])
	_num(br, "Birds", float(bd[2]), 0, 12, 1, func(x):
		var b2: Array = _life().get("birds", [Rect2(0, 10, 320, 50), "#3a3a48", 0]).duplicate()
		b2[2] = int(x)
		if int(x) == 0:
			_life().erase("birds")
		else:
			_life()["birds"] = b2
		_changed())
	var bc := ColorPickerButton.new()
	bc.color = Color(String(bd[1]))
	bc.custom_minimum_size = Vector2(50, 26)
	bc.color_changed.connect(func(c):
		var b2: Array = _life().get("birds", [Rect2(0, 10, 320, 50), "#3a3a48", 3]).duplicate()
		b2[1] = "#" + c.to_html(false)
		_life()["birds"] = b2
		_changed())
	br.add_child(bc)
	var clb := Button.new()
	clb.text = "Clouds sheet..."
	clb.tooltip_text = "Gemini clouds on flat green: each cloud becomes its own drifting cloud."
	clb.pressed.connect(func(): _file(_attach_clouds))
	br.add_child(clb)
	var nc := 0
	while FileAccess.file_exists("%s/%s/cloud_%d.png" % [BASE, cur, nc]):
		nc += 1
	_small(br, "  %d clouds" % nc)
	_head(v, "Animated strips")
	_small(v, "A strip = frames side by side on flat green (banner, torch, smoke...). Add it once, then place it on as many points as you like.")
	var sr := HBoxContainer.new()
	v.add_child(sr)
	var sn := LineEdit.new()
	sn.placeholder_text = "name, e.g. torch"
	sn.custom_minimum_size.x = 140
	sr.add_child(sn)
	var sf := SpinBox.new()
	sf.min_value = 0
	sf.max_value = 16
	sf.value = 0
	sf.tooltip_text = "Frames in the strip (0 = find them)"
	sr.add_child(sf)
	_small(sr, "frames (0 = find)")
	var sb := Button.new()
	sb.text = "Pick strip..."
	sb.pressed.connect(func():
		var nm := sn.text.strip_edges().to_lower().replace(" ", "_")
		if nm == "":
			note.text = "Give the strip a name first (torch, banner, smoke...)."
			return
		_file(func(src): _attach_strip(nm, src, int(sf.value))))
	sr.add_child(sb)
	var names := _strip_names()
	if not names.is_empty():
		var have := HFlowContainer.new()
		v.add_child(have)
		for nm in names:
			var hb := HBoxContainer.new()
			have.add_child(hb)
			var tl := Label.new()
			tl.text = "%s (%d)" % [nm, _frames_of(nm)]
			hb.add_child(tl)
			if last_strip.has(nm):
				var rs := SpinBox.new()
				rs.min_value = 1
				rs.max_value = 16
				rs.value = _frames_of(nm)
				hb.add_child(rs)
				var rb := Button.new()
				rb.text = "Cut again"
				rb.pressed.connect(func(): _cut_strip(nm, last_strip[nm], int(rs.value)))
				hb.add_child(rb)
	_head(v, "Anchor points")
	_small(v, "Where each effect sits, in its layer's own pixels. Select a point, then click or drag on the preview to move it there.")
	var ar := HBoxContainer.new()
	v.add_child(ar)
	var kp := OptionButton.new()
	for k in FX_KINDS:
		kp.add_item(FX_NAMES[k])
	ar.add_child(kp)
	var np := OptionButton.new()
	for nm in names:
		np.add_item(nm)
	ar.add_child(np)
	var addp := Button.new()
	addp.text = "+ Add point"
	addp.pressed.connect(func():
		var k: String = FX_KINDS[kp.selected]
		if k == "anim" and np.item_count == 0:
			note.text = "Add an animated strip first."
			return
		_add_point(k, np.get_item_text(np.selected) if np.item_count > 0 else ""))
	ar.add_child(addp)
	var fxs: Array = lf.get("fx", [])
	for i in fxs.size():
		_point_row(v, i, fxs[i])


func _point_row(v: VBoxContainer, i: int, fx: Dictionary) -> void:
	var h := HBoxContainer.new()
	v.add_child(h)
	var sel := Button.new()
	sel.toggle_mode = true
	sel.button_pressed = i == sel_fx
	sel.text = "#%d %s" % [i + 1, String(fx.get("name", FX_NAMES.get(fx["k"], fx["k"])))]
	sel.custom_minimum_size.x = 150
	sel.pressed.connect(func():
		sel_fx = i if sel_fx != i else -1
		_build())
	h.add_child(sel)
	var lp := OptionButton.new()
	var ls: Array = _cur_layers()
	if ls.is_empty():
		lp.add_item("picture")
	for l in ls:
		lp.add_item(String(l[0]))
	lp.select(clampi(int(fx.get("l", 0)), 0, lp.item_count - 1))
	lp.item_selected.connect(func(k): _set_fx(i, "l", k))
	h.add_child(lp)
	var pos := _fx_pos(fx)
	_num(h, "x", pos.x, -2000, 4000, 1, func(x): _set_fx_pos(i, Vector2(x, _fx_pos(_fxs()[i]).y)))
	_num(h, "y", pos.y, -500, 800, 1, func(y): _set_fx_pos(i, Vector2(_fx_pos(_fxs()[i]).x, y)))
	if fx.has("rect"):
		var rc: Rect2 = fx["rect"]
		_num(h, "w", rc.size.x, 1, 800, 1, func(x): _set_fx_size(i, Vector2(x, (_fxs()[i]["rect"] as Rect2).size.y)))
		_num(h, "h", rc.size.y, 1, 800, 1, func(y): _set_fx_size(i, Vector2((_fxs()[i]["rect"] as Rect2).size.x, y)))
	if fx.has("fps"):
		_num(h, "speed", float(fx["fps"]), 1, 30, 0.5, func(x): _set_fx(i, "fps", x))
	if fx.has("r"):
		_num(h, "size", float(fx["r"]), 1, 80, 0.5, func(x): _set_fx(i, "r", x))
	if fx.has("a"):
		_num(h, "light", float(fx["a"]), 0.05, 1.0, 0.05, func(x): _set_fx(i, "a", x))
	var dup := Button.new()
	dup.text = "Copy"
	dup.pressed.connect(func():
		var c: Dictionary = (_fxs()[i] as Dictionary).duplicate(true)
		_fxs().append(c)
		_set_fx_pos(_fxs().size() - 1, _fx_pos(c) + Vector2(20, 0))
		sel_fx = _fxs().size() - 1
		_build())
	h.add_child(dup)
	var rm := Button.new()
	rm.text = "✕"
	rm.pressed.connect(func():
		_fxs().remove_at(i)
		sel_fx = -1
		_changed()
		_build())
	h.add_child(rm)


func _add_point(k: String, nm: String) -> void:
	var ls: Array = _layers()
	var li := maxi(0, ls.size() - 1)
	# the middle of what is on screen, in the front layer's pixels
	var c := _screen_to_pic(Vector2(VW * 0.5 * PS, GY * 0.6 * PS), li).round()
	var fx := {"k": k, "l": li}
	match k:
		"anim":
			var sz := _strip_size(nm)
			fx["name"] = nm
			fx["rect"] = Rect2((c - sz * 0.5).round(), sz)
			fx["fps"] = 8.0
		"glow":
			fx["p"] = c
			fx["r"] = 9.0
			fx["a"] = 0.55
		"moon":
			fx["p"] = c
			fx["r"] = 10.0
		"fountain":
			fx["p"] = c
		"falls", "sparkle":
			fx["rect"] = Rect2(c - Vector2(10, 20), Vector2(20, 40))
	_fxs().append(fx)
	sel_fx = _fxs().size() - 1
	Backdrops.forget(cur)   # load the strip's frames for the new point
	_changed()
	_build()
	note.text = "Point added. Click or drag on the preview to put it in place."


func _fx_pos(fx: Dictionary) -> Vector2:
	if fx.has("rect"):
		return (fx["rect"] as Rect2).get_center()
	if fx.has("p"):
		return fx["p"]
	return Vector2.ZERO


func _set_fx_pos(i: int, c: Vector2) -> void:
	if loading or i < 0 or i >= _fxs().size():
		return
	var fx: Dictionary = _fxs()[i]
	c = c.round()
	if fx.has("rect"):
		var rc: Rect2 = fx["rect"]
		fx["rect"] = Rect2((c - rc.size * 0.5).round(), rc.size)
	else:
		fx["p"] = c
	_changed()


func _set_fx_size(i: int, sz: Vector2) -> void:
	if loading:
		return
	var fx: Dictionary = _fxs()[i]
	var c := _fx_pos(fx)
	fx["rect"] = Rect2((c - sz * 0.5).round(), sz)
	_changed()


func _set_fx(i: int, k: String, x) -> void:
	if loading:
		return
	_fxs()[i][k] = x
	_changed()


func _strip_names() -> Array:
	var out: Array = []
	var dir := ProjectSettings.globalize_path("%s/%s" % [BASE, cur])
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with("_0.png") and not f.begins_with("cloud_"):
			out.append(f.trim_suffix("_0.png"))
	out.sort()
	return out


func _frames_of(nm: String) -> int:
	var n := 0
	while FileAccess.file_exists("%s/%s/%s_%d.png" % [BASE, cur, nm, n]):
		n += 1
	return n


## A good first size for a strip's point: its frame at the front layer's scale.
func _strip_size(nm: String) -> Vector2:
	var p := "%s/%s/%s_0.png" % [BASE, cur, nm]
	if FileAccess.file_exists(p):
		var im := Image.load_from_file(ProjectSettings.globalize_path(p))
		if im != null and not im.is_empty():
			var s := 24.0 / maxf(1.0, float(im.get_height()))
			return (Vector2(im.get_size()) * s).round()
	return Vector2(16, 24)


func _attach_strip(nm: String, src: String, frames: int) -> void:
	var im := _read(src)
	if im == null:
		return
	# key first at a workable size (the frames stay sharp at 96 pixels high)
	var th := mini(im.get_height(), 192)
	im.resize(int(round(im.get_width() * float(th) / im.get_height())), th, Image.INTERPOLATE_BILINEAR)
	_key_green(im)
	last_strip[nm] = im
	if frames <= 0:
		frames = _guess_frames(im)
	_cut_strip(nm, im, frames)


func _cut_strip(nm: String, src: Image, frames: int) -> void:
	var dir := "%s/%s" % [BASE, cur]
	var old := 0
	while FileAccess.file_exists("%s/%s_%d.png" % [dir, nm, old]):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/%s_%d.png" % [dir, nm, old]))
		old += 1
	var fw := src.get_width() / float(frames)
	for k in frames:
		var fr := src.get_region(Rect2i(int(round(k * fw)), 0, int(round(fw)), src.get_height()))
		fr.fix_alpha_edges()
		var h := mini(fr.get_height(), 96)
		fr.resize(maxi(1, int(round(fr.get_width() * float(h) / fr.get_height()))), h, Image.INTERPOLATE_BILINEAR)
		_crisp_alpha(fr)
		if not _write(fr, "%s/%s_%d.png" % [dir, nm, k]):
			return
	Backdrops.forget(cur)
	_changed()
	_build()
	_reimport()
	note.text = "Strip \"%s\": %d frames. If that is wrong, change the number and press Cut again. Then + Add point." % [nm, frames]


## Frames are separated by empty (green) columns: count the runs of drawn columns.
func _guess_frames(im: Image) -> int:
	var w := im.get_width()
	var h := im.get_height()
	var runs := 0
	var inside := false
	for x in w:
		var any := false
		for y in range(0, h, maxi(1, h / 64)):
			if im.get_pixel(x, y).a > 0.3:
				any = true
				break
		if any and not inside:
			runs += 1
		inside = any
	return clampi(runs, 1, 16) if runs >= 2 else 8


func _attach_clouds(src: String) -> void:
	var im := _read(src)
	if im == null:
		return
	var tw := 320
	var th := int(round(im.get_height() * float(tw) / im.get_width()))
	im.resize(tw * 2, th * 2, Image.INTERPOLATE_NEAREST)
	_key_green(im)
	im.fix_alpha_edges()
	im.resize(tw, th, Image.INTERPOLATE_BILINEAR)
	_crisp_alpha(im)
	var dir := "%s/%s" % [BASE, cur]
	var old := 0
	while FileAccess.file_exists("%s/cloud_%d.png" % [dir, old]):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/cloud_%d.png" % [dir, old]))
		old += 1
	# each separate cloud (pixels that touch) becomes cloud_N.png
	var seen := PackedByteArray()
	seen.resize(tw * th)
	var n := 0
	for y in th:
		for x in tw:
			if n >= 12 or seen[y * tw + x] == 1 or im.get_pixel(x, y).a < 0.5:
				continue
			var stack := [Vector2i(x, y)]
			seen[y * tw + x] = 1
			var r := Rect2i(x, y, 1, 1)
			var count := 0
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				count += 1
				r = r.expand(q)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var m: Vector2i = q + d
					if m.x < 0 or m.y < 0 or m.x >= tw or m.y >= th or seen[m.y * tw + m.x] == 1:
						continue
					if im.get_pixel(m.x, m.y).a < 0.5:
						continue
					seen[m.y * tw + m.x] = 1
					stack.append(m)
			if count < 30:
				continue
			r.size += Vector2i(1, 1)
			if _write(im.get_region(r), "%s/cloud_%d.png" % [dir, n]):
				n += 1
	Backdrops.forget(cur)
	_changed()
	_build()
	_reimport()
	note.text = "%d clouds cut from the sheet; they drift across the sky." % n


# ---------------- Gemini prompts ----------------
func _tab_gemini() -> void:
	var v := _page("Gemini prompts")
	_small(v, "1) Write what the place is.  2) Copy the FULL SCENE prompt into a new Gemini chat and save the picture.  3) For each layer: a NEW Gemini chat, attach the full scene picture, paste that layer's prompt, save it, then Pick picture on the Layers tab.  4) Clouds and animated strips the same way (attach the full scene for the style).")
	var tl := Label.new()
	tl.text = "What the place is (English):"
	v.add_child(tl)
	theme_box = TextEdit.new()
	theme_box.custom_minimum_size = Vector2(0, 60)
	theme_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	theme_box.placeholder_text = "e.g. an old desert fortress city at sunset, sandstone walls, palm trees, a big gate behind the duel"
	theme_box.text = String(ed.get(cur, {}).get("theme", ""))
	theme_box.text_changed.connect(_theme_changed)
	v.add_child(theme_box)
	var r := HFlowContainer.new()
	v.add_child(r)
	_prompt_btn(r, "Full scene (step 1)", func(): return _scene_prompt())
	var ls: Array = _cur_layers()
	for l in ls:
		var nm := String(l[0])
		var desc := String((l[2] if l.size() > 2 else {}).get("desc", ""))
		_prompt_btn(r, "Layer: " + nm, func(): return _layer_prompt(nm, desc))
	_prompt_btn(r, "Clouds sheet", func(): return _clouds_prompt())
	var r2 := HBoxContainer.new()
	v.add_child(r2)
	var ep := OptionButton.new()
	for k in STRIP_IDEAS:
		ep.add_item(k)
	r2.add_child(ep)
	var fr := SpinBox.new()
	fr.min_value = 2
	fr.max_value = 16
	fr.value = 8
	r2.add_child(fr)
	_small(r2, "frames")
	var eb := Button.new()
	eb.text = "Copy strip prompt"
	eb.pressed.connect(func(): _show_prompt(_strip_prompt(STRIP_IDEAS[ep.get_item_text(ep.selected)], int(fr.value))))
	r2.add_child(eb)
	prompt_box = TextEdit.new()
	prompt_box.custom_minimum_size = Vector2(0, 170)
	prompt_box.editable = false
	prompt_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	v.add_child(prompt_box)


func _theme_changed() -> void:
	if loading:
		return
	_e()["theme"] = theme_box.text.replace("\n", " ")
	_changed()


func _prompt_btn(r: Control, t: String, make: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.pressed.connect(func(): _show_prompt(String(make.call())))
	r.add_child(b)


func _show_prompt(tx: String) -> void:
	prompt_box.text = tx
	DisplayServer.clipboard_set(tx)
	note.text = "Prompt copied. Paste it in Gemini (a new chat for each picture)."


func _theme() -> String:
	var t := String(ed.get(cur, {}).get("theme", "")).strip_edges()
	return t if t != "" else "a medieval castle town street"


func _floor_pct() -> int:
	return int(round(float(Backdrops.entry(cur).get("floor", 0.85)) * 100.0))


func _scene_prompt() -> String:
	var ls: Array = _cur_layers()
	var parts: Array = []
	for l in ls:
		var nm := String(l[0])
		var desc := String((l[2] if l.size() > 2 else {}).get("desc", ""))
		if desc == "":
			desc = String(LAYER_POOL.get(nm, [0, "details"])[1]).trim_prefix("only ")
		parts.append("%s (%s)" % [nm, desc])
	var depth := ", ".join(parts) if not parts.is_empty() else "sky, far, middle and near"
	return ("Create a 16-bit pixel-art background for a 2D side-view sword-fighting game: %s.\n" % _theme()) + \
		"Size: a very wide seamless panorama, 3072 x 1024 pixels (3:1). The left edge must continue exactly into the right edge so it can loop.\n" + \
		"Camera straight from the side, no tilt, no perspective floor.\n" + \
		("The ground where the fighters stand is a flat walkable floor; its top edge (the ground line) is at %d%% of the picture height, and below it is plain ground only.\n" % _floor_pct()) + \
		("Build it in clear depth layers, back to front: %s. Each layer must be clearly separate so it can be cut out later.\n" % depth) + \
		"Clean crisp pixel art, limited warm palette, strong readable shapes, NO dithering dots, no noise.\n" + \
		"No people, no characters, no animals, no text, no logo, no UI.\n" + \
		"Do NOT paint anything that moves: no flags or banners, no fire or torch flames, no smoke, no birds, no water falling, no clouds. Leave empty places on walls and poles where banners and torches will be added later."


func _layer_prompt(nm: String, desc: String) -> String:
	if desc == "":
		desc = String(LAYER_POOL.get(nm, [0, "only the things of the %s layer" % nm])[1])
	if not desc.begins_with("only"):
		desc = "only " + desc
	if nm == "sky":
		return "Use the attached picture. Keep the exact same size (3072 x 1024) and the same pixel-art style and colours.\n" + \
			"Draw %s, across the WHOLE picture from top to bottom, as if everything else were removed: extend the sky down behind all buildings and the ground.\n" % desc + \
			"Smooth clean colour bands, no dithering dots, no clouds, no birds, no buildings, no text."
	return "Use the attached picture. Keep the exact same size (3072 x 1024), the exact same position and size of everything, and the same pixel-art style.\n" + \
		"Keep %s.\n" % desc + \
		"Replace EVERYTHING else (sky, other layers, ground) with one flat pure green colour #00FF00: no shading, no gradient, no shadow on the green.\n" + \
		"Where other things covered parts of this layer, paint those hidden parts so the layer is complete and seamless (left edge continues into the right edge).\n" + \
		"Do not use any green colour inside the layer itself. No people, no text, nothing that moves (no flags, fire, smoke or birds)."


func _clouds_prompt() -> String:
	return "Use the attached picture only for its style and colours.\n" + \
		"Draw 8 separate pixel-art clouds that fit this sky, different sizes (small, medium, long), on one flat pure green background #00FF00.\n" + \
		"Spread them out: no cloud touches another or the picture edge. Clean crisp pixel art, no dithering dots, no shadow on the green, no text."


func _strip_prompt(what: String, n: int) -> String:
	return "Use the attached picture only for its style, colours and pixel size.\n" + \
		"Make a pixel-art animation strip for a 2D game: %s.\n" % what + \
		"%d frames side by side in ONE row, all cells the same width, the object the same size and in the same place in every frame, so it loops smoothly.\n" % n + \
		"Leave a clear empty gap between frames. Background: one flat pure green colour #00FF00, no shadow or glow on the green, and no green inside the object. No text."


# ---------------- the preview ----------------
func _draw_world() -> void:
	if cur == "":
		return
	var b := Backdrops.entry(cur)
	Backdrops.draw_world(world, b, W, VH + 1.0, GY, clock, scroll)
	if show_men.button_pressed:
		# two fighters for size, where the duel starts them
		for k in [0.26, 0.74]:
			var x: float = scroll + VW * k
			var feet := GY + 6.0
			var c := Color(0.08, 0.08, 0.1, 0.85)
			world.draw_rect(Rect2(x - 5, feet - 30, 10, 18), c)
			world.draw_rect(Rect2(x - 4, feet - 12, 3, 12), c)
			world.draw_rect(Rect2(x + 1, feet - 12, 3, 12), c)
			world.draw_circle(Vector2(x, feet - 34), 4.5, c)
			world.draw_rect(Rect2(x - 10, feet, 20, 2), Color(0, 0, 0, 0.25))


func _draw_overlay() -> void:
	overlay.draw_line(Vector2(0, GY * PS), Vector2(VW * PS, GY * PS), Color(1, 0.85, 0.2, 0.7), 1.0)
	if not show_pts.button_pressed or cur == "":
		return
	var fxs: Array = Backdrops.life_of(cur).get("fx", [])
	var font := ThemeDB.fallback_font
	for i in fxs.size():
		var fx: Dictionary = fxs[i]
		var li := int(fx.get("l", 0))
		var col := Color(0.3, 1, 1) if i == sel_fx else Color(1, 1, 1, 0.8)
		if fx.has("rect"):
			var rc: Rect2 = fx["rect"]
			var a := _pic_to_screen(rc.position, li)
			var z := _pic_to_screen(rc.end, li)
			overlay.draw_rect(Rect2(a, z - a), col, false, 2.0 if i == sel_fx else 1.0)
			overlay.draw_string(font, a + Vector2(2, -3), "#%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		else:
			var c := _pic_to_screen(_fx_pos(fx), li)
			overlay.draw_circle(c, 6.0 if i == sel_fx else 4.0, col, false, 2.0)
			overlay.draw_string(font, c + Vector2(6, -6), "#%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)


func _stage_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		dragging = ev.pressed
		if ev.pressed:
			# click a point to pick it; click anywhere else to move the picked one there
			var near := _nearest_point(ev.position)
			if near >= 0 and near != sel_fx:
				sel_fx = near
				dragging = true
				_build()
				return
			if sel_fx >= 0:
				_move_sel(ev.position)
		elif sel_fx >= 0:
			_build()   # show the new numbers
	elif ev is InputEventMouseMotion and dragging and sel_fx >= 0:
		_move_sel(ev.position)


func _move_sel(at: Vector2) -> void:
	var fxs := _fxs()
	if sel_fx >= fxs.size():
		return
	var li := int(fxs[sel_fx].get("l", 0))
	_set_fx_pos(sel_fx, _screen_to_pic(at, li))


func _nearest_point(at: Vector2) -> int:
	var best := -1
	var bd := 14.0
	var fxs: Array = Backdrops.life_of(cur).get("fx", [])
	for i in fxs.size():
		var d := at.distance_to(_pic_to_screen(_fx_pos(fxs[i]), int(fxs[i].get("l", 0))))
		if d < bd:
			bd = d
			best = i
	return best


## The draw_world placement of layer li this frame: [origin, scale, x of tile 0, tile width, pano, y shift].
func _place(li: int) -> Array:
	var b := Backdrops.entry(cur)
	var ls := Backdrops.layers(b)
	var tex: Texture2D
	var f := 1.0
	var o := {}
	if li < ls.size():
		tex = ls[li][0]
		f = ls[li][1]
		o = ls[li][2]
	else:
		tex = Backdrops.texture(b)
		if tex == null and not ls.is_empty():
			tex = ls[ls.size() - 1][0]
	if tex == null:
		return [Vector2.ZERO, 1.0, 0.0, W, false, 0.0]
	var w := W
	var ft := Backdrops._fit(b, tex, w, GY)
	var s: float = ft[1]
	var off := roundf(scroll * (1.0 - f) + clock * float(o.get("drift", 0.0)) + float(o.get("x", 0.0)) * s)
	var ty := roundf((float(o.get("y", 0.0)) + sin(clock * 0.8 + li * 1.3) * float(o.get("bob", 0.0))) * s)
	var pano := Backdrops._is_pano(tex)
	var per := roundf(tex.get_width() * s) if pano else w
	var x0 := roundf(1.5 * w - per * 0.5) if pano else 0.0
	return [ft[0], s, x0 + off, per, pano, ty]


## Screen pixel of the preview -> picture pixel of layer li (the tile under it).
func _screen_to_pic(at: Vector2, li: int) -> Vector2:
	var p := _place(li)
	var wx := at.x / PS + scroll
	var per: float = p[3]
	var i := floori((wx - float(p[2])) / per)
	var lx := wx - float(p[2]) - i * per
	if not p[4] and posmod(i, 2) == 1:
		lx = per - lx   # a mirrored copy
	var o: Vector2 = p[0]
	var s: float = p[1]
	return Vector2((lx - o.x) / s, (at.y / PS - float(p[5]) - o.y) / s)


## Picture pixel of layer li -> screen pixel, on the copy nearest the view centre.
func _pic_to_screen(q: Vector2, li: int) -> Vector2:
	var p := _place(li)
	var o: Vector2 = p[0]
	var s: float = p[1]
	var per: float = p[3]
	var lx := o.x + q.x * s
	var mid := scroll + VW * 0.5
	var i := floori((mid - float(p[2])) / per)
	var best := Vector2(INF, 0)
	for k in [i - 1, i, i + 1]:
		var x: float = float(p[2]) + k * per + (per - lx if not p[4] and posmod(k, 2) == 1 else lx)
		if absf(x - mid) < absf(best.x - mid):
			best = Vector2(x, 0)
	return Vector2((best.x - scroll) * PS, (o.y + q.y * s + float(p[5])) * PS)


# ---------------- pictures ----------------
func _read(src: String) -> Image:
	if not src.get_extension().to_lower() in PICS:
		note.text = "Pick a PNG, JPG or WEBP picture."
		return null
	var im := Image.load_from_file(src)
	if im == null or im.is_empty():
		note.text = "Could not read " + src
		return null
	im.convert(Image.FORMAT_RGBA8)
	return im


func _write(im: Image, dest: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest.get_base_dir()))
	if im.save_png(ProjectSettings.globalize_path(dest)) != OK:
		note.text = "Could not write " + dest
		return false
	return true


## Gemini's flat #00FF00 -> see-through. Strict, so bright grass and leaves
## stay; a green rim is pulled back to the colours around it.
func _key_green(im: Image) -> void:
	var data := im.get_data()
	for i in range(0, data.size(), 4):
		var r := data[i]
		var g := data[i + 1]
		var b := data[i + 2]
		var m := maxi(r, b)
		if g > 170 and g - m > 110:
			data[i + 3] = 0
		elif g > 120 and g - m > 50:
			data[i + 3] = 150
			data[i + 1] = mini(g, m + 20)
		elif g - m > 60:
			data[i + 1] = m + 20
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, data)


## Pixel-art edges: every pixel is either solid or see-through.
func _crisp_alpha(im: Image) -> void:
	var data := im.get_data()
	for i in range(3, data.size(), 4):
		data[i] = 255 if data[i] >= 128 else 0
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, data)


func _reimport() -> void:
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])


# ---------------- save ----------------
func _changed() -> void:
	Backdrops.use_edits(ed)
	if loading:
		return
	dirty = true
	save_btn.text = "Save backgrounds  *"


func _save() -> void:
	var txt := "## Written by the Rig Editor's Backgrounds page (tools/backdrop_editor.gd).\n"
	txt += "## Backdrops reads it: battle / arena backgrounds made or changed there.\n"
	txt += "## Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst B := " + var_to_str(ed) + "\n"
	var f := FileAccess.open(Backdrops.EDITS_PATH, FileAccess.WRITE)
	if f == null:
		note.text = "Could not write " + Backdrops.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	Backdrops.use_edits(ed)
	dirty = false
	save_btn.text = "Save backgrounds"
	note.text = "Saved. Duels use these backgrounds from the game's next run."


func _close() -> void:
	if dirty:
		_save()
	Backdrops.prefer_files = false
	Backdrops.forget(cur)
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
	d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
