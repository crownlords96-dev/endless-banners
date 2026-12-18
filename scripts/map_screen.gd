extends Control
## The layered world map (Gemini pictures), full screen, in the style of Yahya's
## reference: a side menu on the left, a "WORLD MAP" bar with a close button, a
## compass, and a ribbon with the name of the region in view. Drag to look around,
## tap a stop to see it. Maps, stops, roads and anchors come from MapCfg
## (Rig Editor "World map..." page). Also used by that page's Preview.

signal picked(stage: int)
signal closed
signal road

const MENU_W := 150.0
const GOLD := Color("#f2b03a")
const INK := Color("#fbe9c4")
const BROWN := Color("#3d2412")

var m: Dictionary = {}
var cur := 1                 # the hero's stage (game numbering)
var cls := "knight"
var preview := false
var menu_items: Array = []   # [label, icon path, Callable]
var currencies: Array = []   # [icon path, text]
var make_btn: Callable       # optional (text, cb, kind) -> Button: the game's own buttons

var cam := Vector2.ZERO      # map px at the top-left of the map area
var zoom := 1.0
var t := 0.0
var font: Font
var font_b: Font
var _press := Vector2.INF
var _last := Vector2.ZERO
var _moved := false
var _vel := Vector2.ZERO
var _icons := {}
var map_rect := Rect2()      # where the map is seen (screen px)
var ribbon_lbl: Label
var title_lbl: Label
var road_btn: Button

func setup(map: Dictionary, stage: int, hero_cls: String, is_preview := false) -> void:
	m = map
	cur = stage
	cls = hero_cls
	preview = is_preview
	zoom = clampf(float(m.get("zoom", 1.0)), 1.0, 3.0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	font_b = load("res://assets/fonts/cinzel_bold.tres")
	_build_ui()
	resized.connect(_on_resized)
	_on_resized()

var _started := false

# ---------------- layout ----------------
func _sc() -> float:
	return map_rect.size.y / MapCfg.height(m) * zoom

func _on_resized() -> void:
	if size.y <= 1.0:
		return
	var mw := MENU_W if size.x > 520 else 0.0
	map_rect = Rect2(mw, 0, size.x - mw, size.y)
	if not _started:
		_started = true
		_focus_start()
	_clamp()

func _clamp() -> void:
	var sc := _sc()
	if sc <= 0.0:
		return
	var vw := map_rect.size.x / sc
	var vh := map_rect.size.y / sc
	cam.x = clampf(cam.x, 0.0, maxf(0.0, MapCfg.width(m) - vw))
	cam.y = clampf(cam.y, 0.0, maxf(0.0, MapCfg.height(m) - vh))
	if MapCfg.width(m) < vw:
		cam.x = -(vw - MapCfg.width(m)) * 0.5

## Start with the hero's stop (or the "focus" anchor) in the middle of the view.
func _focus_start() -> void:
	var p := Vector2(-1, -1)
	var ls := MapCfg.local_stage(m, cur)
	var sp := MapCfg.point_of_stage(m, ls)
	if not sp.is_empty():
		p = Vector2(float(sp["x"]), float(sp["y"]))
	else:
		for a in m.get("anchors", []):
			if String(a.get("kind", "")) == "focus":
				p = Vector2(float(a["x"]), float(a["y"]))
	if p.x < 0:
		p = Vector2(MapCfg.width(m), MapCfg.height(m)) * 0.5
	look_at_map(p)

func look_at_map(p: Vector2) -> void:
	var sc := _sc()
	cam = p - map_rect.size / sc * 0.5
	_clamp()

func to_screen(p: Vector2, depth := 1.0) -> Vector2:
	return map_rect.position + (p - cam * depth) * _sc()

## Screen position of a stage's stop (game numbering), for the map lesson.
func stop_pos(stage: int) -> Vector2:
	var sp := MapCfg.point_of_stage(m, MapCfg.local_stage(m, stage))
	if sp.is_empty():
		return map_rect.get_center()
	return to_screen(Vector2(float(sp["x"]), float(sp["y"])))

# ---------------- UI: side menu, title bar, ribbon, road button ----------------
func _btn(text: String, cb: Callable, kind := "alt") -> Button:
	if make_btn.is_valid():
		return make_btn.call(text, cb, kind)
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = Vector2(0, 40)
	var st := StyleBoxTexture.new()
	st.texture = load("res://assets/art/ui/%s.png" % ("btn_plate" if kind == "alt" else "btn_plate_lit"))
	st.texture_margin_left = 24
	st.texture_margin_right = 24
	st.texture_margin_top = 18
	st.texture_margin_bottom = 18
	st.content_margin_left = 10
	st.content_margin_right = 10
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_outline_color", Color("#2a1608"))
	b.add_theme_constant_override("outline_size", 4)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _frame_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#3d2412e6")
	sb.border_color = Color("#e0a83a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	sb.shadow_color = Color(0.08, 0.04, 0.01, 0.55)
	sb.shadow_size = 6
	return sb

func _build_ui() -> void:
	# side menu (the reference's TOWN / SHOP / ... column), game-themed
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _frame_box())
	side.position = Vector2(4, 4)
	side.size = Vector2(MENU_W - 8, size.y - 8)
	side.anchor_bottom = 1.0
	side.offset_left = 4
	side.offset_top = 4
	side.offset_right = MENU_W - 4
	side.offset_bottom = -4
	add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	side.add_child(col)
	var items := menu_items
	if items.is_empty():
		items = [["Lobby", "", Callable()], ["Hero", "", Callable()], ["Smith", "", Callable()],
			["Shop", "", Callable()], ["Armory", "", Callable()], ["Daily", "", Callable()]]
	for it in items:
		var b := _btn(String(it[0]), it[2], "alt")
		b.add_theme_font_size_override("font_size", 16)
		col.add_child(b)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	# currencies box (gold, gems) like the reference's bottom-left counters
	var cur_box := PanelContainer.new()
	var cb := _frame_box()
	cb.bg_color = Color("#2a170ae6")
	cur_box.add_theme_stylebox_override("panel", cb)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	cur_box.add_child(cv)
	var cs := currencies if not currencies.is_empty() else [["res://assets/icons/gold.png", "10000"], ["res://assets/icons/gem_currency.png", "100"]]
	for c in cs:
		var r := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = load(String(c[0])) if ResourceLoader.exists(String(c[0])) else null
		ic.custom_minimum_size = Vector2(18, 18)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.add_child(ic)
		var l := Label.new()
		l.text = "x" + String(c[1])
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", INK)
		r.add_child(l)
		cv.add_child(r)
	col.add_child(cur_box)
	# title bar: close + WORLD MAP (+ journey)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _frame_box())
	bar.position = Vector2(MENU_W + 10, 8)
	add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	bar.add_child(bh)
	var x := _btn("X", func(): closed.emit(), "alt")
	x.custom_minimum_size = Vector2(44, 40)
	bh.add_child(x)
	title_lbl = Label.new()
	var lp := MapCfg.lap(m, cur)
	title_lbl.text = String(m.get("n", "World map")).to_upper() + ("  ·  JOURNEY %d" % (lp + 1) if lp > 0 else "")
	title_lbl.add_theme_font_override("font", font_b)
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", Color("#ffe7a8"))
	title_lbl.add_theme_color_override("font_outline_color", Color("#2a170a"))
	title_lbl.add_theme_constant_override("outline_size", 4)
	title_lbl.custom_minimum_size.x = 150
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bh.add_child(title_lbl)
	# take the road (the lesson looks for this text)
	road_btn = _btn("Take the road", func(): road.emit(), "gold")
	road_btn.anchor_left = 1.0
	road_btn.anchor_right = 1.0
	road_btn.anchor_top = 0.0
	road_btn.offset_left = -200
	road_btn.offset_right = -10
	road_btn.offset_top = 10
	road_btn.offset_bottom = 58
	add_child(road_btn)
	# region ribbon at the bottom
	ribbon_lbl = Label.new()
	ribbon_lbl.add_theme_font_override("font", font_b)
	ribbon_lbl.add_theme_font_size_override("font_size", 22)
	ribbon_lbl.add_theme_color_override("font_color", Color("#3a1f0c"))
	ribbon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ribbon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ribbon_lbl)

# ---------------- input ----------------
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_press = ev.position
				_last = ev.position
				_moved = false
				_vel = Vector2.ZERO
			else:
				if not _moved and _press != Vector2.INF:
					_tap(ev.position)
				_press = Vector2.INF
			accept_event()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before: Vector2 = cam + (ev.position - map_rect.position) / _sc()
			zoom = clampf(zoom * (1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 1.0, 3.0)
			cam = before - (ev.position - map_rect.position) / _sc()
			_clamp()
			accept_event()
	elif ev is InputEventMouseMotion and _press != Vector2.INF:
		if ev.position.distance_to(_press) > 10.0:
			_moved = true
		if _moved:
			var d: Vector2 = ev.position - _last
			cam -= d / _sc()
			_vel = -d / _sc() / maxf(get_process_delta_time(), 0.001)
			_clamp()
		_last = ev.position
		accept_event()

func _tap(p: Vector2) -> void:
	var best: Dictionary = {}
	var bd := 28.0
	for sp in MapCfg.stops(m):
		var d := to_screen(Vector2(float(sp["x"]), float(sp["y"]))).distance_to(p)
		if d < bd:
			bd = d
			best = sp
	if best.is_empty():
		return
	var n := MapCfg.span(m)
	picked.emit(MapCfg.lap(m, cur) * n + int(best["stage"]))

func _process(delta: float) -> void:
	t += delta
	if _press == Vector2.INF and _vel.length() > 5.0:
		cam += _vel * delta
		_vel = _vel.lerp(Vector2.ZERO, minf(1.0, delta * 5.0))
		_clamp()
	_layout_ribbon()
	queue_redraw()

## The region name nearest to the middle of the view.
func region_name() -> String:
	var c := cam + map_rect.size / _sc() * 0.5
	var best := ""
	var bd := INF
	for a in m.get("anchors", []):
		if String(a.get("kind", "")) != "label":
			continue
		var d := c.distance_to(Vector2(float(a["x"]), float(a["y"])))
		if d < bd:
			bd = d
			best = String(a.get("n", ""))
	return best

func _layout_ribbon() -> void:
	if ribbon_lbl == null:
		return
	var n := region_name().to_upper()
	ribbon_lbl.text = n
	ribbon_lbl.visible = n != ""
	var w := maxf(220.0, font_b.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 70.0)
	ribbon_lbl.size = Vector2(w, 34)
	ribbon_lbl.position = Vector2(size.x - w - 40, size.y - 50)

# ---------------- drawing ----------------
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#173a3a"))
	if map_rect.size.y <= 1.0:
		return
	var sc := _sc()
	var h := MapCfg.height(m)
	# layers, part by part
	var nl := 0
	for p in m.get("parts", []):
		nl = maxi(nl, p.get("layers", []).size())
	for li in nl:
		for p in m.get("parts", []):
			var ls: Array = p.get("layers", [])
			if li < ls.size():
				_draw_layer(ls[li], float(p.get("x", 0)), float(p.get("w", 0)), h, sc)
	_draw_roads()
	_draw_anchor_fx(sc)
	_draw_stops()
	_draw_compass()
	if ribbon_lbl and ribbon_lbl.visible:
		_draw_ribbon(Rect2(ribbon_lbl.position, ribbon_lbl.size))

func _draw_layer(l: Dictionary, px: float, pw: float, h: float, sc: float) -> void:
	var tx := MapCfg.tex(String(l.get("p", "")))
	if tx == null:
		return
	var depth := float(l.get("depth", 1.0))
	var a := float(l.get("a", 1.0))
	var sp := float(l.get("speed", 1.0))
	var off := Vector2.ZERO
	var col := Color(1, 1, 1, a)
	match String(l.get("fx", "none")):
		"drift":
			off.x = fmod(t * 6.0 * sp, pw)
		"shimmer":
			col.a = a * (0.86 + 0.14 * sin(t * 1.6 * sp))
		"sway":
			off.y = sin(t * 1.2 * sp) * 3.0
		"glow":
			var g := 1.0 + 0.18 * (0.5 + 0.5 * sin(t * 2.0 * sp))
			col = Color(g, g, g * 0.95, a)
	var pos := to_screen(Vector2(px, 0) + off, depth)
	var r := Rect2(pos, Vector2(pw, h) * sc)
	draw_texture_rect(tx, r, false, col)
	if off.x != 0.0:
		draw_texture_rect(tx, Rect2(pos - Vector2(pw * sc, 0), r.size), false, col)

func _stage_state(local: int) -> int:
	# -1 cleared, 0 current, 1 ahead
	var cl := MapCfg.local_stage(m, cur)
	return -1 if local < cl else (0 if local == cl else 1)

func _draw_roads() -> void:
	var sc := _sc()
	for pr in m.get("paths", []):
		if not pr is Array or pr.size() < 2:
			continue
		var a := MapCfg.point(m, String(pr[0]))
		var b := MapCfg.point(m, String(pr[1]))
		if a.is_empty() or b.is_empty():
			continue
		var pa := to_screen(Vector2(float(a["x"]), float(a["y"])))
		var pb := to_screen(Vector2(float(b["x"]), float(b["y"])))
		var sa := int(a.get("stage", 0))
		var sb := int(b.get("stage", 0))
		var done := sa > 0 and sb > 0 and _stage_state(maxi(sa, sb)) <= 0
		var len := pa.distance_to(pb)
		var step := maxf(10.0, 16.0 * sc)
		var n := int(len / step)
		for k in n:
			if k % 2:
				continue
			var q0 := pa.lerp(pb, k / float(maxi(n, 1)))
			var q1 := pa.lerp(pb, minf(1.0, (k + 1) / float(maxi(n, 1))))
			draw_line(q0, q1, Color("#2a1608"), 6.0)
			draw_line(q0, q1, GOLD if done else Color("#f4e6c4"), 3.0)

func _icon(path: String) -> Texture2D:
	if not _icons.has(path):
		_icons[path] = load(path) if ResourceLoader.exists(path) else null
	return _icons[path]

func _draw_stops() -> void:
	for p in m.get("points", []):
		var pos := to_screen(Vector2(float(p["x"]), float(p["y"])))
		var kind := String(p.get("kind", "stage"))
		var st := int(p.get("stage", 0))
		var boss := kind == "boss" or (st > 0 and st % 5 == 0)
		var rad := 13.0 if boss else 9.0
		if st <= 0:
			# a named place without a duel: small diamond
			var dm := PackedVector2Array([pos + Vector2(0, -8), pos + Vector2(8, 0), pos + Vector2(0, 8), pos + Vector2(-8, 0)])
			draw_colored_polygon(dm, Color("#2a1608"))
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -5), pos + Vector2(5, 0), pos + Vector2(0, 5), pos + Vector2(-5, 0)]), INK)
			continue
		var s := _stage_state(st)
		var col := Color("#3a3f4e")
		var ring := Color("#11141b")
		if s < 0:
			col = GOLD
			ring = Color("#6a4a10")
		elif s == 0:
			col = Color.WHITE
			ring = Color("#a78bfa")
		draw_circle(pos + Vector2(0, 3), rad, Color(0, 0, 0, 0.4))
		draw_circle(pos, rad, ring)
		draw_circle(pos, rad - 3, col)
		if boss:
			var kc := Color("#8a2a2a") if s >= 0 else Color("#6a4a10")
			draw_rect(Rect2(pos.x - 6, pos.y - 3, 12, 8), kc)
			for b in 3:
				draw_rect(Rect2(pos.x - 6 + b * 4.5, pos.y - 7, 3, 4), kc)
		elif s < 0:
			draw_line(pos + Vector2(-4, 0), pos + Vector2(-1, 3), Color("#6a4a10"), 2.0)
			draw_line(pos + Vector2(-1, 3), pos + Vector2(4, -3), Color("#6a4a10"), 2.0)
		if s == 0:
			var pulse := 0.5 + 0.5 * sin(t * 5.0)
			draw_arc(pos, rad + 4 + pulse * 5, 0, TAU, 32, Color(1, 0.85, 0.3, 0.9 - pulse * 0.6), 3.0)
			var flag := pos + Vector2(0, -rad - 4)
			draw_line(flag, flag + Vector2(0, -32), Color("#2a1a10"), 3.0)
			draw_colored_polygon(PackedVector2Array([flag + Vector2(1, -32), flag + Vector2(28, -32), flag + Vector2(22, -24), flag + Vector2(28, -16), flag + Vector2(1, -16)]), Color("#c83a3a"))
			var ic := _icon("res://assets/icons/%s.png" % cls)
			if ic:
				draw_texture_rect(ic, Rect2(flag + Vector2(5, -31), Vector2(13, 13)), false)
		if boss or s == 0:
			var lab := str(MapCfg.lap(m, cur) * MapCfg.span(m) + st)
			draw_string_outline(font, pos + Vector2(rad + 3, 5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#1a0d05"))
			draw_string(font, pos + Vector2(rad + 3, 5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

## Moving pictures placed on anchors (ships, smoke, birds...): strips of frames side by side.
func _draw_anchor_fx(sc: float) -> void:
	for a in m.get("anchors", []):
		if String(a.get("kind", "")) != "fx":
			continue
		var tx := MapCfg.tex(String(a.get("p", "")))
		if tx == null:
			continue
		var n := maxi(1, int(a.get("fr", 1)))
		var fi := int(t * float(a.get("fps", 8))) % n
		var fw := tx.get_width() / float(n)
		var hgt := float(a.get("size", 48)) * sc
		var sz := Vector2(fw / tx.get_height() * hgt, hgt)
		var pos := to_screen(Vector2(float(a["x"]), float(a["y"])))
		var rot := 0.0
		match String(a.get("motion", "none")):
			"bob":
				pos.y += sin(t * 2.0) * 3.0
			"drift":
				pos.x += sin(t * 0.35) * 18.0 * sc
				pos.y += sin(t * 1.7) * 2.0
			"spin":
				rot = t * 1.5
		draw_set_transform(pos, rot, Vector2.ONE)
		draw_texture_rect_region(tx, Rect2(-sz * 0.5, sz), Rect2(fi * fw, 0, fw, tx.get_height()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_compass() -> void:
	var c := Vector2(map_rect.position.x + 70, size.y - 72)
	var tx := MapCfg.tex(String(m.get("ui", {}).get("compass", "")))
	if tx != null:
		var s := 120.0
		draw_texture_rect(tx, Rect2(c - Vector2(s, s * tx.get_height() / tx.get_width()) * 0.5, Vector2(s, s * tx.get_height() / tx.get_width())), false)
		return
	# drawn fallback: a gold four-point star with N E S W
	var r := 40.0
	var dark := Color("#5a3510")
	for k in 4:
		var ang := k * PI * 0.5
		var tip := c + Vector2.from_angle(ang - PI * 0.5) * r
		var l := c + Vector2.from_angle(ang - PI * 0.5 - PI * 0.25) * r * 0.28
		var rr := c + Vector2.from_angle(ang - PI * 0.5 + PI * 0.25) * r * 0.28
		draw_colored_polygon(PackedVector2Array([c, l, tip]), Color("#ffd36a"))
		draw_colored_polygon(PackedVector2Array([c, tip, rr]), Color("#b8741c"))
		draw_polyline(PackedVector2Array([l, tip, rr]), dark, 2.0)
	for k in 4:
		var ang2 := k * PI * 0.5 + PI * 0.25
		var tip2 := c + Vector2.from_angle(ang2 - PI * 0.5) * r * 0.55
		draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(ang2 - PI) * 6, tip2, c + Vector2.from_angle(ang2) * 6]), Color("#8a5a1c"))
	draw_circle(c, 6, Color("#ffe7a8"))
	draw_arc(c, 6, 0, TAU, 16, dark, 2.0)
	var lets := {"N": Vector2(0, -r - 10), "S": Vector2(0, r + 18), "W": Vector2(-r - 14, 5), "E": Vector2(r + 6, 5)}
	for k2 in lets:
		var p2: Vector2 = c + lets[k2] - Vector2(5, 0)
		draw_string_outline(font_b, p2, k2, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color("#2a1608"))
		draw_string(font_b, p2, k2, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#fbe9c4"))

func _draw_ribbon(r: Rect2) -> void:
	var tx := MapCfg.tex(String(m.get("ui", {}).get("ribbon", "")))
	if tx != null:
		draw_texture_rect(tx, r.grow_individual(30, 6, 30, 6), false)
		return
	var cream := Color("#efdcb2")
	var edge := Color("#5a3510")
	# notched tails
	for sgn in [-1.0, 1.0]:
		var x0: float = r.position.x if sgn < 0 else r.end.x
		var tail := PackedVector2Array([Vector2(x0, r.position.y + 6), Vector2(x0 + sgn * 24, r.position.y + 6),
			Vector2(x0 + sgn * 14, r.get_center().y + 3), Vector2(x0 + sgn * 24, r.end.y + 6), Vector2(x0, r.end.y + 6)])
		draw_colored_polygon(tail, cream.darkened(0.2))
		draw_polyline(tail, edge, 2.0)
	draw_rect(r, cream)
	draw_rect(r, edge, false, 3.0)
	draw_rect(r.grow(-4), Color(edge, 0.5), false, 1.0)
