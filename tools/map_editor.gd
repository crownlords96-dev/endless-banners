## World map: opened from the Rig Editor ("World map..." button).
## Build the game's world map from Yahya's Gemini pictures, layer by layer:
##  1. Type a country or civilization, copy the Gemini prompts (whole map, then each layer).
##  2. Choose how many layers the part has and attach each picture (sea, land, mountains...).
##     A flat green or magenta background is made see-through.
##  3. Draw the road: add stops (each new stop links to the one selected), roads, and anchor
##     points (region names, moving pictures such as ships or smoke, where the camera starts).
##  4. Preview it as the game shows it, then Save. Add a part to grow the map to the right.
## Pictures are copied to assets/art/map/<map>/; Save writes scripts/map_edits.gd (MapCfg).
extends Window

const PICS := ["png", "jpg", "jpeg", "webp"]
const KEYS := ["None", "Green #00FF00", "Magenta #FF00FF"]
const DEF_LAYERS := ["sea", "land", "relief", "landmarks", "clouds", "extra1", "extra2", "extra3", "extra4", "extra5"]
const DEF_FX := {"sea": "shimmer", "clouds": "drift"}
const DEF_DEPTH := {"clouds": 1.12}
const DEF_KEY := {"sea": 0, "land": 2, "relief": 2, "landmarks": 2, "clouds": 2}
const MODES := [["move", "Move / select"], ["stop", "Add stop"], ["road", "Add road"], ["anchor", "Add anchor"], ["delete", "Delete"]]

const MAP_H := 768
const MapPrompts = preload("res://tools/map_prompts.gd")

var host: Node
var ed := {}
var mid := ""            # selected map id
var part_i := 0
var sel := {}            # {"t": "point"|"anchor", "i": index}
var tool_mode := "move"
var dirty := false
var loading := false

var form := VBoxContainer.new()
var canvas := Control.new()
var note := Label.new()
var save_btn := Button.new()
var place_edit := LineEdit.new()
var link_box := CheckBox.new()
var prev_stage := SpinBox.new()
var mode_btns := {}

# canvas view
var vo := Vector2.ZERO   # map px at the canvas's top-left
var vz := 0.5            # canvas px per map px
var _drag := ""          # "", "pan", "item"
var _drag_last := Vector2.ZERO
var _road_from := ""

func _ready() -> void:
	title = "World map"
	size = Vector2i(1360, 880)
	wrap_controls = false
	close_requested.connect(_close)
	ed = MapCfg.edits().duplicate(true)
	if not ed.get("maps") is Dictionary:
		ed["maps"] = {}
	mid = String(ed.get("active", ""))
	if not ed["maps"].has(mid):
		mid = ed["maps"].keys()[0] if not ed["maps"].is_empty() else ""
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var split := HBoxContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 8)
	bg.add_child(split)
	var ls := ScrollContainer.new()
	ls.custom_minimum_size.x = 430
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(ls)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	ls.add_child(form)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var tools := HFlowContainer.new()
	right.add_child(tools)
	for md in MODES:
		var b := Button.new()
		b.text = md[1]
		b.toggle_mode = true
		b.pressed.connect(_set_mode.bind(String(md[0])))
		mode_btns[md[0]] = b
		tools.add_child(b)
	var sep := VSeparator.new()
	tools.add_child(sep)
	var pl := Label.new()
	pl.text = "Preview at stage"
	tools.add_child(pl)
	prev_stage.min_value = 1
	prev_stage.max_value = 9999
	prev_stage.value = 3
	tools.add_child(prev_stage)
	var pv := Button.new()
	pv.text = "Preview ▶"
	pv.pressed.connect(_preview)
	tools.add_child(pv)
	save_btn.text = "Save world map"
	save_btn.pressed.connect(_save)
	tools.add_child(save_btn)
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.draw.connect(_draw_canvas)
	canvas.gui_input.connect(_canvas_input)
	right.add_child(canvas)
	var help := Label.new()
	help.text = "Wheel: zoom · right-drag: move the view · Add stop: click on the map (links to the selected stop) · Add road: click two stops · Delete: click a stop, anchor or road."
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	right.add_child(help)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	right.add_child(note)
	_set_mode("move")
	_build()
	canvas.resized.connect(func():
		if not has_meta("fitted") and canvas.size.y > 0:
			set_meta("fitted", true)
			_fit())

func _process(_dt: float) -> void:
	canvas.queue_redraw()

# ---------------- data helpers ----------------
func _map() -> Dictionary:
	return ed["maps"].get(mid, {})

func _parts() -> Array:
	var m := _map()
	if not m.get("parts") is Array:
		m["parts"] = []
	return m["parts"]

func _part() -> Dictionary:
	var ps := _parts()
	if ps.is_empty():
		return {}
	part_i = clampi(part_i, 0, ps.size() - 1)
	return ps[part_i]

func _list(key: String) -> Array:
	var m := _map()
	if not m.get(key) is Array:
		m[key] = []
	return m[key]

func _new_map(name: String) -> void:
	var id := name.strip_edges().to_lower().replace(" ", "_")
	var keep := ""
	for ch in id:
		if ch in "abcdefghijklmnopqrstuvwxyz0123456789_":
			keep += ch
	id = keep if keep != "" else "map"
	var base := id
	var k := 2
	while ed["maps"].has(id):
		id = "%s_%d" % [base, k]
		k += 1
	ed["maps"][id] = {"n": name.strip_edges() if name.strip_edges() != "" else "World map", "civ": "", "h": MAP_H, "zoom": 1.0,
		"parts": [{"x": 0, "w": MAP_H * 21 / 9, "layers": []}], "points": [], "paths": [], "anchors": [], "ui": {}}
	mid = id
	part_i = 0
	if String(ed.get("active", "")) == "":
		ed["active"] = id
	sel = {}
	_changed()
	_build()
	_fit()

func _next_id(key: String, pre: String) -> String:
	var used := {}
	for it in _list(key):
		used[String(it.get("id", ""))] = true
	var n := _list(key).size() + 1
	while used.has("%s%d" % [pre, n]):
		n += 1
	return "%s%d" % [pre, n]

# ---------------- form ----------------
func _build() -> void:
	loading = true
	for keep in [place_edit, link_box]:
		if keep.get_parent() == form:
			form.remove_child(keep)
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()
	_head("1 · Gemini prompts")
	_small("Type a country or civilization (e.g. Andalusia, Ottoman Empire, Japan, Persia), then copy a prompt and paste it in Gemini. Start a new Gemini chat for every picture, attach the picture it asks for.")
	place_edit.placeholder_text = "Country or civilization"
	if place_edit.text == "" and not _map().is_empty():
		place_edit.text = String(_map().get("n", ""))
	form.add_child(place_edit)
	var pr := HFlowContainer.new()
	form.add_child(pr)
	var pick := OptionButton.new()
	for k in MapPrompts.ORDER:
		pick.add_item(String(MapPrompts.P[k]["t"]))
	pr.add_child(pick)
	var cp := Button.new()
	cp.text = "Copy prompt"
	cp.pressed.connect(func():
		var k2: String = MapPrompts.ORDER[pick.selected]
		DisplayServer.clipboard_set(MapPrompts.text(k2, place_edit.text))
		note.text = "Copied \"%s\". %s" % [MapPrompts.P[k2]["t"], MapPrompts.P[k2]["how"]])
	pr.add_child(cp)

	_head("2 · Map")
	var mr := HFlowContainer.new()
	form.add_child(mr)
	var mp := OptionButton.new()
	var ids: Array = ed["maps"].keys()
	for id in ids:
		mp.add_item("%s%s" % ["★ " if id == ed.get("active", "") else "", ed["maps"][id].get("n", id)])
	mp.select(ids.find(mid))
	mp.item_selected.connect(func(i):
		mid = ids[i]
		part_i = 0
		sel = {}
		_build()
		_fit())
	mr.add_child(mp)
	var nm := Button.new()
	nm.text = "New map"
	nm.pressed.connect(func(): _new_map(place_edit.text))
	mr.add_child(nm)
	if _map().is_empty():
		_small("No map yet: type a country above and press New map.")
		loading = false
		return
	var m := _map()
	var r1 := HBoxContainer.new()
	form.add_child(r1)
	_lbl(r1, "Title")
	var tn := LineEdit.new()
	tn.text = String(m.get("n", ""))
	tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tn.text_changed.connect(func(v): m["n"] = v; _changed())
	r1.add_child(tn)
	var r2 := HBoxContainer.new()
	form.add_child(r2)
	_lbl(r2, "Civilization")
	var cv := OptionButton.new()
	cv.add_item("(any)")
	var civs: Array = load("res://tools/rig_editor.gd").civs()
	for c in civs:
		cv.add_item(String(c["n"]))
	cv.select(civs.map(func(c): return c["id"]).find(String(m.get("civ", ""))) + 1)
	cv.item_selected.connect(func(i): m["civ"] = "" if i == 0 else String(civs[i - 1]["id"]); _changed())
	r2.add_child(cv)
	var act := CheckBox.new()
	act.text = "The game shows this map"
	act.button_pressed = String(ed.get("active", "")) == mid
	act.toggled.connect(func(on):
		ed["active"] = mid if on else ""
		_changed())
	form.add_child(act)
	var r3 := HBoxContainer.new()
	form.add_child(r3)
	_num(r3, "Zoom in game", float(m.get("zoom", 1.0)), 1.0, 3.0, 0.05, func(v): m["zoom"] = v; _changed())
	var dm := Button.new()
	dm.text = "Delete map"
	dm.pressed.connect(func():
		ed["maps"].erase(mid)
		if String(ed.get("active", "")) == mid:
			ed["active"] = ""
		mid = ed["maps"].keys()[0] if not ed["maps"].is_empty() else ""
		_changed()
		_build())
	r3.add_child(dm)

	_head("3 · Parts and layers")
	_small("A part is one Gemini picture (21:9). Add a part to grow the map to the right: copy the \"Next part\" prompt and attach the last part's full picture.")
	var r4 := HFlowContainer.new()
	form.add_child(r4)
	var pp := OptionButton.new()
	for i in _parts().size():
		pp.add_item("Part %d" % (i + 1))
	pp.select(part_i)
	pp.item_selected.connect(func(i): part_i = i; _build())
	r4.add_child(pp)
	var ap := Button.new()
	ap.text = "Add part to the right"
	ap.pressed.connect(func():
		var x := MapCfg.width(m) if MapCfg.has_art(m) else 0.0
		_parts().append({"x": int(x), "w": MAP_H * 21 / 9, "layers": []})
		part_i = _parts().size() - 1
		_changed()
		_build())
	r4.add_child(ap)
	if _parts().size() > 1:
		var rp := Button.new()
		rp.text = "Remove part"
		rp.pressed.connect(func():
			_parts().remove_at(part_i)
			part_i = 0
			_changed()
			_build())
		r4.add_child(rp)
	var part := _part()
	if not part.is_empty():
		var r5 := HBoxContainer.new()
		form.add_child(r5)
		_num(r5, "Left edge", float(part.get("x", 0)), -4000, 40000, 1, func(v): part["x"] = int(v); _changed())
		_num(r5, "Layers", float(part.get("layers", []).size()), 1, 10, 1, func(v): _set_layer_count(int(v)))
		var ly: Array = part.get("layers", [])
		for i in ly.size():
			_layer_row(ly, i)

	_head("4 · Game frame pictures (optional)")
	_small("Compass and region ribbon from Gemini (magenta background). Without them the game draws its own.")
	for k in ["compass", "ribbon"]:
		var rr := HBoxContainer.new()
		form.add_child(rr)
		_lbl(rr, k.capitalize())
		var ui: Dictionary = m.get("ui", {})
		m["ui"] = ui
		var b := Button.new()
		b.text = "Change..." if String(ui.get(k, "")) != "" else "Picture..."
		b.pressed.connect(func(): _file(func(path): _attach_ui(k, path)))
		rr.add_child(b)
		if String(ui.get(k, "")) != "":
			var x := Button.new()
			x.text = "✕"
			x.pressed.connect(func(): ui.erase(k); _changed(); _build())
			rr.add_child(x)

	_head("5 · Stops, roads and anchors")
	_small("Stops are the duels in order (1, 2, 3 ...); every 5th is a boss keep. Towns are places on the road without a duel. Anchors: Label = region name shown in the ribbon, Fx = a moving picture (ship, smoke, birds), Focus = where the view starts when there are no stops.")
	link_box.text = "A new stop links to the selected stop"
	if not link_box.has_meta("init"):
		link_box.button_pressed = true
		link_box.set_meta("init", true)
	form.add_child(link_box)
	var r6 := HFlowContainer.new()
	form.add_child(r6)
	var nb := Button.new()
	nb.text = "Number stages along the road"
	nb.pressed.connect(_auto_number)
	r6.add_child(nb)
	var lab := Label.new()
	lab.text = "%d stops · %d roads · %d anchors · %d stages per journey" % [_list("points").size(), _list("paths").size(), _list("anchors").size(), MapCfg.span(m)]
	form.add_child(lab)
	_sel_form()
	loading = false

func _set_layer_count(n: int) -> void:
	var ly: Array = _part().get("layers", [])
	_part()["layers"] = ly
	while ly.size() < n:
		var nm: String = DEF_LAYERS[mini(ly.size(), DEF_LAYERS.size() - 1)]
		ly.append({"name": nm, "p": "", "depth": DEF_DEPTH.get(nm, 1.0), "fx": DEF_FX.get(nm, "none"), "speed": 1.0, "a": 1.0, "key": DEF_KEY.get(nm, 2)})
	while ly.size() > n:
		ly.pop_back()
	_changed()
	_build.call_deferred()

func _layer_row(ly: Array, i: int) -> void:
	var l: Dictionary = ly[i]
	var box := VBoxContainer.new()
	var pnl := PanelContainer.new()
	pnl.add_child(box)
	form.add_child(pnl)
	var r := HBoxContainer.new()
	box.add_child(r)
	var nm := LineEdit.new()
	nm.text = String(l.get("name", ""))
	nm.custom_minimum_size.x = 96
	nm.text_changed.connect(func(v): l["name"] = v; _changed())
	r.add_child(nm)
	var kp := OptionButton.new()
	for k in KEYS:
		kp.add_item(k)
	kp.select(int(l.get("key", 2)))
	kp.tooltip_text = "Background colour made see-through when the picture is attached"
	kp.item_selected.connect(func(v): l["key"] = v; _changed())
	r.add_child(kp)
	var pb := Button.new()
	pb.text = "Change..." if String(l.get("p", "")) != "" else "Picture..."
	pb.pressed.connect(func(): _file(func(path): _attach_layer(i, path)))
	r.add_child(pb)
	var up := Button.new()
	up.text = "▲"
	up.disabled = i == 0
	up.pressed.connect(func():
		ly.remove_at(i)
		ly.insert(i - 1, l)
		_changed()
		_build())
	r.add_child(up)
	var r2 := HBoxContainer.new()
	box.add_child(r2)
	_num(r2, "Depth", float(l.get("depth", 1.0)), 0.5, 1.5, 0.01, func(v): l["depth"] = v; _changed())
	var fx := OptionButton.new()
	for f in MapCfg.LAYER_FX:
		fx.add_item(f)
	fx.select(maxi(0, MapCfg.LAYER_FX.find(String(l.get("fx", "none")))))
	fx.tooltip_text = "Background effect: drift = slides slowly (clouds), shimmer = sea glitter, sway = rocks gently, glow = pulses"
	fx.item_selected.connect(func(v): l["fx"] = MapCfg.LAYER_FX[v]; _changed())
	r2.add_child(fx)
	_num(r2, "Speed", float(l.get("speed", 1.0)), 0.1, 5.0, 0.1, func(v): l["speed"] = v; _changed())
	_num(r2, "Opacity", float(l.get("a", 1.0)), 0.1, 1.0, 0.05, func(v): l["a"] = v; _changed())

## the selected stop or anchor
func _sel_form() -> void:
	if sel.is_empty():
		return
	var arr := _list("points" if sel["t"] == "point" else "anchors")
	if int(sel["i"]) >= arr.size():
		sel = {}
		return
	var it: Dictionary = arr[int(sel["i"])]
	_head("Selected " + ("stop" if sel["t"] == "point" else "anchor") + " · " + String(it.get("id", "")))
	var r := HBoxContainer.new()
	form.add_child(r)
	_lbl(r, "Name")
	var nm := LineEdit.new()
	nm.text = String(it.get("n", ""))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_changed.connect(func(v): it["n"] = v; _changed())
	r.add_child(nm)
	var r2 := HBoxContainer.new()
	form.add_child(r2)
	_lbl(r2, "Kind")
	var kinds: Array = MapCfg.POINT_KINDS if sel["t"] == "point" else MapCfg.ANCHOR_KINDS
	var kp := OptionButton.new()
	for k in kinds:
		kp.add_item(k)
	kp.select(maxi(0, kinds.find(String(it.get("kind", kinds[0])))))
	kp.item_selected.connect(func(v):
		it["kind"] = kinds[v]
		if it["kind"] == "town":
			it["stage"] = 0
		_changed()
		_build.call_deferred())
	r2.add_child(kp)
	if sel["t"] == "point":
		_num(r2, "Stage", float(it.get("stage", 0)), 0, 999, 1, func(v): it["stage"] = int(v); _changed())
	elif String(it.get("kind", "")) == "fx":
		var r3 := HBoxContainer.new()
		form.add_child(r3)
		var pb := Button.new()
		pb.text = "Change strip..." if String(it.get("p", "")) != "" else "Picture strip..."
		pb.tooltip_text = "Frames side by side on a flat magenta (or green) background"
		pb.pressed.connect(func(): _file(func(path): _attach_fx(it, path)))
		r3.add_child(pb)
		var mo := OptionButton.new()
		for k in MapCfg.ANCHOR_MOTION:
			mo.add_item(k)
		mo.select(maxi(0, MapCfg.ANCHOR_MOTION.find(String(it.get("motion", "none")))))
		mo.item_selected.connect(func(v): it["motion"] = MapCfg.ANCHOR_MOTION[v]; _changed())
		r3.add_child(mo)
		var r4 := HBoxContainer.new()
		form.add_child(r4)
		_num(r4, "Frames", float(it.get("fr", 6)), 1, 32, 1, func(v): it["fr"] = int(v); _changed())
		_num(r4, "Speed", float(it.get("fps", 8)), 1, 30, 1, func(v): it["fps"] = v; _changed())
		_num(r4, "Size", float(it.get("size", 48)), 8, 400, 1, func(v): it["size"] = v; _changed())
	var del := Button.new()
	del.text = "Delete this"
	del.pressed.connect(func(): _delete_sel())
	form.add_child(del)

# ---------------- pictures ----------------
func _dir() -> String:
	return "%s/%s" % [MapCfg.DIR, mid]

func _load_pic(src: String, key: int, h := 0) -> Image:
	if not src.get_extension().to_lower() in PICS:
		note.text = "Pick a PNG, JPG or WEBP picture."
		return null
	var im := Image.load_from_file(src)
	if im == null or im.is_empty():
		note.text = "Could not read " + src
		return null
	im.convert(Image.FORMAT_RGBA8)
	if h > 0 and im.get_height() != h:
		im.resize(int(round(im.get_width() * float(h) / im.get_height())), h, Image.INTERPOLATE_LANCZOS)
	if key > 0:
		_key_out(im, key)
	return im

## Makes the flat key colour see-through (soft edge, and its tint taken off the edge pixels).
func _key_out(im: Image, key: int) -> void:
	var d := im.get_data()
	for i in range(0, d.size(), 4):
		var r := d[i]
		var g := d[i + 1]
		var b := d[i + 2]
		var k := 0
		if key == 1:
			k = g - maxi(r, b)
		else:
			k = mini(r, b) - g
		if k > 70:
			d[i + 3] = 0
		elif k > 25:
			d[i + 3] = int(d[i + 3] * (70 - k) / 45.0)
			if key == 1:
				d[i + 1] = maxi(r, b)
			else:
				d[i] = mini(r, g + 20)
				d[i + 2] = mini(b, g + 20)
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)

func _save_pic(im: Image, name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir()))
	var dest := "%s/%s.png" % [_dir(), name]
	if im.save_png(ProjectSettings.globalize_path(dest)) != OK:
		note.text = "Could not write " + dest
		return ""
	MapCfg.forget(dest)
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"])
	return dest

func _attach_layer(i: int, src: String) -> void:
	var l: Dictionary = _part()["layers"][i]
	note.text = "Reading the picture ..."
	var im := _load_pic(src, int(l.get("key", 0)), int(_map().get("h", MAP_H)))
	if im == null:
		return
	var nm := String(l.get("name", "layer%d" % i)).to_lower().replace(" ", "_")
	var dest := _save_pic(im, "part%d_%s" % [part_i + 1, nm])
	if dest == "":
		return
	l["p"] = dest
	if i == 0 or int(_part().get("w", 0)) <= 0 or _part()["layers"].filter(func(x): return String(x.get("p", "")) != "").size() == 1:
		_part()["w"] = im.get_width()
	_changed()
	_build()
	note.text = "Layer \"%s\" added (%d x %d)." % [nm, im.get_width(), im.get_height()]
	if _list("points").is_empty():
		_fit.call_deferred()

func _attach_ui(k: String, src: String) -> void:
	var im := _load_pic(src, 2, 256 if k == "compass" else 96)
	if im == null:
		return
	var dest := _save_pic(im, "ui_" + k)
	if dest != "":
		_map()["ui"][k] = dest
		_changed()
		_build()

func _attach_fx(it: Dictionary, src: String) -> void:
	var im := _load_pic(src, 2, 128)
	if im == null:
		return
	var dest := _save_pic(im, "fx_" + String(it.get("id", "a")))
	if dest != "":
		it["p"] = dest
		if not it.has("fr"):
			it["fr"] = maxi(1, int(round(im.get_width() / float(im.get_height()))))
		_changed()
		_build()

# ---------------- canvas ----------------
func _fit() -> void:
	if _map().is_empty() or canvas.size.y <= 0:
		return
	var w := MapCfg.width(_map())
	var h := MapCfg.height(_map())
	vz = minf(canvas.size.x / w, canvas.size.y / h)
	vo = Vector2(w, h) * 0.5 - canvas.size / vz * 0.5

func _to_c(p: Vector2) -> Vector2:
	return (p - vo) * vz

func _to_m(p: Vector2) -> Vector2:
	return p / vz + vo

func _draw_canvas() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color("#1b2029"))
	var m := _map()
	if m.is_empty():
		return
	var h := MapCfg.height(m)
	for pi in _parts().size():
		var p: Dictionary = _parts()[pi]
		var r := Rect2(_to_c(Vector2(float(p.get("x", 0)), 0)), Vector2(float(p.get("w", 0)), h) * vz)
		canvas.draw_rect(r, Color("#22303a"))
		for l in p.get("layers", []):
			var tx := MapCfg.tex(String(l.get("p", "")))
			if tx:
				canvas.draw_texture_rect(tx, Rect2(r.position, Vector2(tx.get_width(), tx.get_height()) * vz * h / tx.get_height()), false, Color(1, 1, 1, float(l.get("a", 1.0))))
		canvas.draw_rect(r, Color(1, 0.85, 0.45, 0.9) if pi == part_i else Color(1, 1, 1, 0.25), false, 2.0)
		canvas.draw_string(get_theme_default_font(), r.position + Vector2(6, 18), "Part %d" % (pi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.7))
	# roads
	for pr in _list("paths"):
		var a := MapCfg.point(m, String(pr[0]))
		var b := MapCfg.point(m, String(pr[1]))
		if a.is_empty() or b.is_empty():
			continue
		var pa := _to_c(Vector2(float(a["x"]), float(a["y"])))
		var pb := _to_c(Vector2(float(b["x"]), float(b["y"])))
		canvas.draw_line(pa, pb, Color("#2a1608"), 5.0)
		canvas.draw_line(pa, pb, Color("#f2b03a"), 2.5)
	# stops
	var pts := _list("points")
	for i in pts.size():
		var p2: Dictionary = pts[i]
		var c := _to_c(Vector2(float(p2["x"]), float(p2["y"])))
		var st := int(p2.get("stage", 0))
		var kind := String(p2.get("kind", "stage"))
		var col := Color("#f4e6c4") if st <= 0 else (Color("#c83a3a") if kind == "boss" or st % 5 == 0 else Color("#ffffff"))
		var on: bool = sel.get("t", "") == "point" and int(sel["i"]) == i
		var rad := 9.0 if on else 7.0
		canvas.draw_circle(c, rad + 2, Color("#11141b"))
		canvas.draw_circle(c, rad, Color(1, 0.85, 0.3) if on or String(p2.get("id", "")) == _road_from else col)
		var lab := (str(st) if st > 0 else "") + (" " + String(p2.get("n", "")) if String(p2.get("n", "")) != "" else "")
		if lab.strip_edges() != "":
			canvas.draw_string_outline(get_theme_default_font(), c + Vector2(10, 5), lab.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
			canvas.draw_string(get_theme_default_font(), c + Vector2(10, 5), lab.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# anchors
	var an := _list("anchors")
	for i in an.size():
		var a2: Dictionary = an[i]
		var c2 := _to_c(Vector2(float(a2["x"]), float(a2["y"])))
		var kind2 := String(a2.get("kind", "label"))
		var col2: Color = {"label": Color("#6ad1ff"), "fx": Color("#c38bff"), "focus": Color("#7dff8a")}.get(kind2, Color.WHITE)
		if kind2 == "fx":
			var tx2 := MapCfg.tex(String(a2.get("p", "")))
			if tx2:
				var n := maxi(1, int(a2.get("fr", 1)))
				var fw := tx2.get_width() / float(n)
				var hh := float(a2.get("size", 48)) * vz
				var sz := Vector2(fw / tx2.get_height() * hh, hh)
				canvas.draw_texture_rect_region(tx2, Rect2(c2 - sz * 0.5, sz), Rect2(0, 0, fw, tx2.get_height()))
		var on2: bool = sel.get("t", "") == "anchor" and int(sel["i"]) == i
		var s := 8.0 if on2 else 6.0
		var dm := PackedVector2Array([c2 + Vector2(0, -s), c2 + Vector2(s, 0), c2 + Vector2(0, s), c2 + Vector2(-s, 0)])
		canvas.draw_colored_polygon(dm, Color(1, 0.85, 0.3) if on2 else col2)
		canvas.draw_polyline(dm + PackedVector2Array([dm[0]]), Color.BLACK, 1.5)
		var t2 := kind2 + (": " + String(a2.get("n", "")) if String(a2.get("n", "")) != "" else "")
		canvas.draw_string_outline(get_theme_default_font(), c2 + Vector2(10, -6), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		canvas.draw_string(get_theme_default_font(), c2 + Vector2(10, -6), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col2)

func _hit(cp: Vector2) -> Dictionary:
	var best := {}
	var bd := 12.0
	for t in ["anchors", "points"]:
		var arr := _list(t)
		for i in arr.size():
			var d := _to_c(Vector2(float(arr[i]["x"]), float(arr[i]["y"]))).distance_to(cp)
			if d < bd:
				bd = d
				best = {"t": "point" if t == "points" else "anchor", "i": i}
	return best

func _canvas_input(ev: InputEvent) -> void:
	if _map().is_empty():
		return
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before := _to_m(ev.position)
			vz = clampf(vz * (1.15 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.05, 6.0)
			vo = before - ev.position / vz
			return
		if ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_drag = "pan" if ev.pressed else ""
			_drag_last = ev.position
			return
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if not ev.pressed:
				_drag = ""
				return
			_click(ev.position)
	elif ev is InputEventMouseMotion and _drag != "":
		if _drag == "pan":
			vo -= (ev.position - _drag_last) / vz
		elif _drag == "item" and not sel.is_empty():
			var arr := _list("points" if sel["t"] == "point" else "anchors")
			var mp := _to_m(ev.position)
			arr[int(sel["i"])]["x"] = int(mp.x)
			arr[int(sel["i"])]["y"] = int(mp.y)
			_changed()
		_drag_last = ev.position

func _click(cp: Vector2) -> void:
	var mp := _to_m(cp)
	var hit := _hit(cp)
	match tool_mode:
		"move":
			sel = hit
			_drag = "item" if not hit.is_empty() else "pan"
			_drag_last = cp
			_build()
		"stop":
			if not hit.is_empty() and hit["t"] == "point":
				sel = hit
				_build()
				return
			var prev := ""
			if link_box.button_pressed and sel.get("t", "") == "point":
				prev = String(_list("points")[int(sel["i"])]["id"])
			var top := 0
			for p in _list("points"):
				top = maxi(top, int(p.get("stage", 0)))
			var id := _next_id("points", "p")
			_list("points").append({"id": id, "x": int(mp.x), "y": int(mp.y), "kind": "stage", "n": "", "stage": top + 1})
			if prev != "":
				_list("paths").append([prev, id])
			sel = {"t": "point", "i": _list("points").size() - 1}
			_changed()
			_build()
		"road":
			if hit.is_empty() or hit["t"] != "point":
				_road_from = ""
				return
			var pid := String(_list("points")[int(hit["i"])]["id"])
			if _road_from == "" or _road_from == pid:
				_road_from = pid
				note.text = "Now click the stop the road goes to."
				return
			var paths := _list("paths")
			var found := -1
			for i in paths.size():
				if (paths[i][0] == _road_from and paths[i][1] == pid) or (paths[i][1] == _road_from and paths[i][0] == pid):
					found = i
			if found >= 0:
				paths.remove_at(found)
				note.text = "Road removed."
			else:
				paths.append([_road_from, pid])
				note.text = "Road added."
			_road_from = pid
			_changed()
			_build()
		"anchor":
			if not hit.is_empty() and hit["t"] == "anchor":
				sel = hit
				_drag = "item"
				_build()
				return
			var aid := _next_id("anchors", "a")
			_list("anchors").append({"id": aid, "x": int(mp.x), "y": int(mp.y), "kind": "label", "n": "Region name"})
			sel = {"t": "anchor", "i": _list("anchors").size() - 1}
			_changed()
			_build()
		"delete":
			if not hit.is_empty():
				sel = hit
				_delete_sel()
				return
			# a road near the click
			var m := _map()
			var paths2 := _list("paths")
			for i in paths2.size():
				var a := MapCfg.point(m, String(paths2[i][0]))
				var b := MapCfg.point(m, String(paths2[i][1]))
				if a.is_empty() or b.is_empty():
					continue
				var q := Geometry2D.get_closest_point_to_segment(cp, _to_c(Vector2(a["x"], a["y"])), _to_c(Vector2(b["x"], b["y"])))
				if q.distance_to(cp) < 8.0:
					paths2.remove_at(i)
					_changed()
					_build()
					return

func _delete_sel() -> void:
	if sel.is_empty():
		return
	if sel["t"] == "point":
		var id := String(_list("points")[int(sel["i"])]["id"])
		_list("points").remove_at(int(sel["i"]))
		var keep := _list("paths").filter(func(pr): return pr[0] != id and pr[1] != id)
		_map()["paths"] = keep
	else:
		_list("anchors").remove_at(int(sel["i"]))
	sel = {}
	_changed()
	_build()

func _set_mode(md: String) -> void:
	tool_mode = md
	_road_from = ""
	for k in mode_btns:
		mode_btns[k].button_pressed = k == md

## Numbers the duel stops 1, 2, 3 ... walking the roads from the lowest-numbered
## stop (or the leftmost one). Towns keep 0 (no duel).
func _auto_number() -> void:
	var pts := _list("points")
	if pts.is_empty():
		return
	var adj := {}
	for pr in _list("paths"):
		adj.get_or_add(String(pr[0]), []).append(String(pr[1]))
		adj.get_or_add(String(pr[1]), []).append(String(pr[0]))
	var start: Dictionary = pts[0]
	for p in pts:
		var s := int(p.get("stage", 0))
		if s > 0 and (int(start.get("stage", 0)) <= 0 or s < int(start["stage"])):
			start = p
	if int(start.get("stage", 0)) <= 0:
		for p in pts:
			if float(p["x"]) < float(start["x"]):
				start = p
	var seen := {}
	var order := []
	var stack := [String(start["id"])]
	while not stack.is_empty():
		var id: String = stack.pop_back()
		if seen.has(id):
			continue
		seen[id] = true
		order.append(id)
		var nb: Array = adj.get(id, []).filter(func(x): return not seen.has(x))
		var here := MapCfg.point(_map(), id)
		nb.sort_custom(func(a, b):
			var pa := MapCfg.point(_map(), a)
			var pb := MapCfg.point(_map(), b)
			return Vector2(pa["x"], pa["y"]).distance_to(Vector2(here["x"], here["y"])) > Vector2(pb["x"], pb["y"]).distance_to(Vector2(here["x"], here["y"])))
		stack.append_array(nb)
	# stops not reached by a road go last, left to right
	var rest := pts.filter(func(p): return not seen.has(String(p["id"])))
	rest.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
	for p in rest:
		order.append(String(p["id"]))
	var n := 0
	for id in order:
		var p := MapCfg.point(_map(), id)
		if String(p.get("kind", "stage")) == "town":
			p["stage"] = 0
		else:
			n += 1
			p["stage"] = n
	_changed()
	_build()
	note.text = "Numbered %d stages along the road." % n

# ---------------- preview / save ----------------
func _preview() -> void:
	if _map().is_empty() or not MapCfg.has_art(_map()):
		note.text = "Attach at least one layer picture first."
		return
	var w := Window.new()
	w.title = "Preview: the game's world map (960 x 540)"
	w.size = Vector2i(960, 540)
	w.close_requested.connect(w.queue_free)
	var ms = load("res://scripts/map_screen.gd").new()
	ms.setup(_map().duplicate(true), int(prev_stage.value), "knight", true)
	ms.closed.connect(w.queue_free)
	ms.picked.connect(func(st): note.text = "Preview: tapped stage %d" % st)
	w.add_child(ms)
	add_child(w)
	w.popup_centered()

func _changed() -> void:
	if loading:
		return
	dirty = true
	save_btn.text = "Save world map  *"

func _save() -> void:
	var txt := "## Written by the Rig Editor's World map page (tools/map_editor.gd). MapCfg reads it:\n"
	txt += "## the layered world maps (Gemini pictures), their stops, roads and anchor points.\n"
	txt += "## Edit it there, not by hand. Empty = the game keeps its old drawn road map.\n"
	txt += "extends RefCounted\n\nconst M := " + JSON.stringify(ed, "\t", false) + "\n"
	var f := FileAccess.open(MapCfg.EDITS_PATH, FileAccess.WRITE)
	if f == null:
		note.text = "Could not write " + MapCfg.EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	MapCfg.use(ed.duplicate(true))
	dirty = false
	save_btn.text = "Save world map"
	note.text = "Saved. The game's Map button shows the ★ map from its next run. Press Upload to send it."

func _close() -> void:
	if dirty:
		_save()
	queue_free()

# ---------------- small UI helpers ----------------
func _head(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	form.add_child(l)

func _small(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 380
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	form.add_child(l)

func _lbl(row: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	row.add_child(l)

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
