extends Control
## Health and energy frame for a fighter, drawn in code, with its own look for each class:
##   knight   - golden wings around a round medallion (the noble cavalry crest)
##   infantry - square bronze shield frame with a green campaign ribbon and laurel leaves
##   spears   - steel ring with a long spear shaft under the bars and a spearhead at the end
##   shooters - purple fletching fanned behind the portrait, bars ending in an arrowhead
##   armored  - riveted steel octagon with angular blue armour plates
## flip = true mirrors the frame for the foe on the right side of the screen.

var cls := "knight"
var flip := false
var portrait: Texture2D
var region := Rect2()        # part of the portrait texture to show (the head)
var title := ""
var hp := 1
var hp_max := 1
var en := 0
var boss := false
var font: Font

const H := 92.0   # frame art 0..70, the name plate under it

func _init() -> void:
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")

func setup(c: String, tex: Texture2D, name_text: String, hp_now: int, hp_full: int, energy: int, mirror: bool, is_boss := false, full_pic := false) -> void:
	cls = c
	portrait = tex
	title = name_text
	hp = hp_now
	hp_max = maxi(1, hp_full)
	en = energy
	flip = mirror
	boss = is_boss
	if tex != null:
		var s := tex.get_size()
		if full_pic:
			region = Rect2(Vector2.ZERO, s)
		else:
			# drawn unit art stands on its feet at the bottom centre: the head is near the top
			var side := s.y * 0.27
			region = Rect2(s.x * 0.5 - side * 0.5, s.y * 0.015, side, side)
	queue_redraw()

# ---------- helpers that mirror for the foe ----------
func _x(x: float) -> float:
	return size.x - x if flip else x

func _p(x: float, y: float) -> Vector2:
	return Vector2(_x(x), y)

func _poly(pts: Array, col: Color) -> void:
	var a := PackedVector2Array()
	for q in pts:
		a.append(_p(q.x, q.y))
	draw_colored_polygon(a, col)

func _line(pts: Array, col: Color, w := 2.0) -> void:
	var a := PackedVector2Array()
	for q in pts:
		a.append(_p(q.x, q.y))
	draw_polyline(a, col, w)

func _rect(x: float, y: float, w: float, h: float, col: Color) -> void:
	var x0 := _x(x + w) if flip else x
	draw_rect(Rect2(x0, y, w, h), col)

func _text(x: float, y: float, w: float, txt: String, fs: int, col: Color, center := false) -> void:
	var x0 := _x(x + w) if flip else x
	var al := HORIZONTAL_ALIGNMENT_CENTER if center else (HORIZONTAL_ALIGNMENT_RIGHT if flip else HORIZONTAL_ALIGNMENT_LEFT)
	draw_string_outline(font, Vector2(x0, y), txt, al, w, fs, 5, Color(0.08, 0.05, 0.03))
	draw_string(font, Vector2(x0, y), txt, al, w, fs, col)

# ---------- palette per class ----------
func _pal() -> Dictionary:
	match cls:
		"infantry": return {"a": Color("#b07a3a"), "b": Color("#f0c37a"), "d": Color("#4a2c12"), "x": Color("#3f8a3a"), "y": Color("#8fd16a")}
		"spears": return {"a": Color("#9aa6b8"), "b": Color("#e8eef6"), "d": Color("#2c3240"), "x": Color("#7a4a26"), "y": Color("#c0392b")}
		"shooters": return {"a": Color("#7b4bb8"), "b": Color("#c9a6ff"), "d": Color("#2a1846"), "x": Color("#4a2a7a"), "y": Color("#e8d9ff")}
		"armored": return {"a": Color("#4f6f9e"), "b": Color("#a9c6f0"), "d": Color("#1a2438"), "x": Color("#7f8ea6"), "y": Color("#d8e2f2")}
	return {"a": Color("#c8963a"), "b": Color("#ffe08a"), "d": Color("#4a2a0c"), "x": Color("#d9b25a"), "y": Color("#fff2c4")}

func _draw() -> void:
	if _art_draw():
		return
	var pal := _pal()
	var w := size.x
	var pc := Vector2(38, 40)     # portrait centre (unmirrored)
	var bx := 72.0                # bars start
	var bw := w - bx - 18.0       # bar width
	match cls:
		"knight": _deco_knight(pal, w)
		"infantry": _deco_infantry(pal, w)
		"spears": _deco_spears(pal, w)
		"shooters": _deco_shooters(pal, w)
		"armored": _deco_armored(pal, w)
	# bar plates
	_bars(pal, bx, bw)
	# portrait frame on top
	match cls:
		"infantry": _frame_square(pc, pal)
		"armored": _frame_octagon(pc, pal)
		_: _frame_round(pc, pal)
	# the name sits on its own dark plate under the bars, clear of the frame art
	# and big enough to read in landscape (Yahya)
	var nw := minf(bw, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22.0)
	_rect(bx - 2, 70, nw, 21, Color(0.08, 0.05, 0.03, 0.72))
	_rect(bx - 2, 70, nw, 1, pal["a"])
	_rect(bx - 2, 90, nw, 1, pal["a"])
	_text(bx + 8, 86, nw - 16, title, 16, Color("#fff1cf"))

# ---------- bars ----------
func _bars(pal: Dictionary, bx: float, bw: float) -> void:
	var d: Color = pal["d"]
	var a: Color = pal["a"]
	var b: Color = pal["b"]
	# HP
	var hy := 20.0
	var hh := 16.0
	_rect(bx - 2, hy - 2, bw + 4, hh + 4, d)
	_rect(bx - 1, hy - 1, bw + 2, hh + 2, a)
	_rect(bx, hy, bw, hh, Color("#2a0d0d"))
	var f := clampf(float(hp) / float(hp_max), 0.0, 1.0)
	if f > 0.0:
		_rect(bx, hy, roundf(bw * f), hh, Color("#c0392b"))
		_rect(bx, hy, roundf(bw * f), 5, Color("#e8604c"))
		_rect(bx, hy + hh - 3, roundf(bw * f), 3, Color("#8e2418"))
	_rect(bx, hy - 1, bw, 1, b)
	_text(bx, hy + 13, bw, "%d / %d" % [hp, hp_max], 13, Color.WHITE, true)
	# energy: five segments
	var ey := hy + hh + 6.0
	var eh := 9.0
	var seg := (bw * 0.78 - 8.0) / 5.0
	var sx := bx + 4.0
	_rect(bx - 2, ey - 2, bw * 0.78 + 4, eh + 4, d)
	_rect(bx - 1, ey - 1, bw * 0.78 + 2, eh + 2, a)
	_rect(bx, ey, bw * 0.78, eh, Color("#14100a"))
	for i in 5:
		var on := i < en
		var cx := sx + i * seg
		_rect(cx, ey + 1, seg - 3, eh - 2, Color("#f2b03a") if on else Color("#3a2c18"))
		if on:
			_rect(cx, ey + 1, seg - 3, 2, Color("#ffe08a"))

# ---------- portrait frames ----------
## The head picture, cut to the frame's opening: a circle, or an octagon (sides = 8).
func _portrait(c: Vector2, r: float, sides := 48) -> void:
	if portrait == null:
		return
	var q := _p(c.x, c.y)
	var ts := portrait.get_size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in sides:
		var ang := (PI / 8.0 if sides == 8 else 0.0) + TAU * i / sides
		var d := Vector2(cos(ang), sin(ang))
		pts.append(q + d * r)
		# the foe's face is mirrored so it looks towards the hero
		var u := (-d.x if flip else d.x) * 0.5 + 0.5
		var v := d.y * 0.5 + 0.5
		uvs.append((region.position + Vector2(u, v) * region.size) / ts)
	draw_colored_polygon(pts, Color.WHITE, uvs, portrait)

func _frame_round(c: Vector2, pal: Dictionary) -> void:
	var q := _p(c.x, c.y)
	draw_circle(q, 34, pal["d"])
	draw_circle(q, 32, pal["a"])
	draw_arc(q, 30, PI * 1.05, PI * 1.95, 24, pal["b"], 3.0)
	draw_circle(q, 27, Color("#1a1410"))
	draw_circle(q, 26, Color("#3a5a3a") if cls == "spears" else Color("#2e2a44"))
	_portrait(c, 25)
	draw_arc(q, 26.5, 0, TAU, 40, pal["d"], 2.0)
	# little gem under the medallion
	var g: Color = Color("#d33a2c") if cls == "knight" else (Color("#9d6bff") if cls == "shooters" else Color("#6fb3ff"))
	_poly([c + Vector2(0, 27), c + Vector2(7, 34), c + Vector2(0, 41), c + Vector2(-7, 34)], pal["d"])
	_poly([c + Vector2(0, 29), c + Vector2(5, 34), c + Vector2(0, 39), c + Vector2(-5, 34)], g)
	if boss:
		_crown(c + Vector2(0, -36), pal)

func _frame_square(c: Vector2, pal: Dictionary) -> void:
	var q := _p(c.x, c.y)
	draw_rect(Rect2(q - Vector2(33, 33), Vector2(66, 66)), pal["d"])
	draw_rect(Rect2(q - Vector2(31, 31), Vector2(62, 62)), pal["a"])
	draw_rect(Rect2(q - Vector2(31, 31), Vector2(62, 3)), pal["b"])
	draw_rect(Rect2(q - Vector2(26, 26), Vector2(52, 52)), Color("#2a3a22"))
	if portrait != null:
		var reg := region
		if flip:
			draw_set_transform(Vector2(q.x * 2.0, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(portrait, Rect2(q - Vector2(25, 25), Vector2(50, 50)), reg)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# corner studs
	for s in [Vector2(-29, -29), Vector2(29, -29), Vector2(-29, 29), Vector2(29, 29)]:
		draw_circle(q + s, 3.5, pal["d"])
		draw_circle(q + s, 2.5, pal["b"])
	# laurel leaves under the frame
	for i in 3:
		var lx := 10.0 + i * 9.0
		_poly([c + Vector2(-lx, 33), c + Vector2(-lx - 8, 30), c + Vector2(-lx - 4, 37)], pal["x"])
		_poly([c + Vector2(lx, 33), c + Vector2(lx + 8, 30), c + Vector2(lx + 4, 37)], pal["x"])
	if boss:
		_crown(c + Vector2(0, -37), pal)

func _frame_octagon(c: Vector2, pal: Dictionary) -> void:
	var oct := func(r: float) -> Array:
		var o: Array = []
		for i in 8:
			var ang := PI / 8.0 + i * PI / 4.0
			o.append(c + Vector2(cos(ang), sin(ang)) * r)
		return o
	_poly(oct.call(36.0), pal["d"])
	_poly(oct.call(34.0), pal["a"])
	_poly(oct.call(29.0), pal["d"])
	_poly(oct.call(27.0), Color("#26303e"))
	_portrait(c, 27.0, 8)
	# rivets on every corner
	for q in oct.call(31.5):
		var v: Vector2 = q
		draw_circle(_p(v.x, v.y), 2.2, pal["b"])
	if boss:
		_crown(c + Vector2(0, -38), pal)

func _crown(c: Vector2, pal: Dictionary) -> void:
	_poly([c + Vector2(-11, 6), c + Vector2(-11, -4), c + Vector2(-5, 1), c + Vector2(0, -7), c + Vector2(5, 1), c + Vector2(11, -4), c + Vector2(11, 6)], Color("#4a2a0c"))
	_poly([c + Vector2(-9, 4), c + Vector2(-9, -1), c + Vector2(-4, 3), c + Vector2(0, -4), c + Vector2(4, 3), c + Vector2(9, -1), c + Vector2(9, 4)], Color("#ffd24a"))

# ---------- class decorations behind the bars ----------
func _deco_knight(pal: Dictionary, w: float) -> void:
	# golden wings sweeping from the medallion along the bars
	var d: Color = pal["d"]
	var a: Color = pal["a"]
	var b: Color = pal["b"]
	_poly([Vector2(40, 10), Vector2(w - 4, 8), Vector2(w - 30, 18), Vector2(60, 20)], d)
	_poly([Vector2(42, 11), Vector2(w - 10, 9.5), Vector2(w - 32, 16), Vector2(60, 18)], a)
	_line([Vector2(46, 11), Vector2(w - 12, 9.5)], b, 1.5)
	_poly([Vector2(40, 66), Vector2(w - 40, 64), Vector2(w - 60, 58), Vector2(60, 56)], d)
	_poly([Vector2(42, 65), Vector2(w - 46, 63), Vector2(w - 62, 59), Vector2(60, 57)], a)
	# feathers on the upper wing
	for i in 5:
		var fx := 70.0 + i * (w - 110.0) / 5.0
		_poly([Vector2(fx, 9), Vector2(fx + 14, 3 - i * 0.3), Vector2(fx + 20, 9)], b)
		_poly([Vector2(fx + 2, 9), Vector2(fx + 14, 5), Vector2(fx + 17, 9)], a)

func _deco_infantry(pal: Dictionary, w: float) -> void:
	# green campaign ribbon behind the bars, with a notched tail
	var x0 := 56.0
	var x1 := w - 6.0
	_poly([Vector2(x0, 14), Vector2(x1, 14), Vector2(x1 - 8, 30), Vector2(x1, 46), Vector2(x0, 46)], pal["d"])
	_poly([Vector2(x0, 16), Vector2(x1 - 4, 16), Vector2(x1 - 11, 30), Vector2(x1 - 4, 44), Vector2(x0, 44)], pal["x"])
	_rect(x0, 16, x1 - x0 - 12, 2, pal["y"])
	# a small bronze shield emblem at the end
	var e := Vector2(w - 16, 58)
	_poly([e + Vector2(-8, -7), e + Vector2(8, -7), e + Vector2(8, 2), e + Vector2(0, 9), e + Vector2(-8, 2)], pal["d"])
	_poly([e + Vector2(-6, -5), e + Vector2(6, -5), e + Vector2(6, 1), e + Vector2(0, 7), e + Vector2(-6, 1)], pal["a"])
	_rect(e.x - 1 - (0.0), e.y - 5, 2, 11, pal["b"])

func _deco_spears(pal: Dictionary, w: float) -> void:
	# a long spear: wooden shaft under the bars, a steel head at the far end, a red tassel
	var y := 58.0
	_rect(50, y - 3, w - 80, 6, pal["d"])
	_rect(50, y - 2, w - 80, 4, pal["x"])
	_rect(50, y - 2, w - 80, 1, Color("#b07a4a"))
	var t := Vector2(w - 30, y)
	_poly([t + Vector2(0, -7), t + Vector2(26, 0), t + Vector2(0, 7)], pal["d"])
	_poly([t + Vector2(1, -5), t + Vector2(22, 0), t + Vector2(1, 5)], pal["a"])
	_poly([t + Vector2(1, -5), t + Vector2(22, 0), t + Vector2(1, 0)], pal["b"])
	_rect(t.x - 4, y - 5, 4, 10, pal["d"])
	_poly([t + Vector2(-6, 4), t + Vector2(-2, 4), t + Vector2(-1, 16), t + Vector2(-8, 14)], pal["y"])
	# steel cap behind the bars
	_poly([Vector2(56, 14), Vector2(w - 14, 14), Vector2(w - 6, 30), Vector2(w - 14, 46), Vector2(56, 46)], pal["d"])
	_poly([Vector2(56, 15), Vector2(w - 15, 15), Vector2(w - 8, 30), Vector2(w - 15, 45), Vector2(56, 45)], Color("#3a4252"))

func _deco_shooters(pal: Dictionary, w: float) -> void:
	# fletching fanned behind the portrait
	var c := Vector2(38, 40)
	for i in 6:
		var ang := PI * (0.62 + i * 0.13)
		var tip := c + Vector2(cos(ang), sin(ang)) * 48.0 + Vector2(-6, 0)
		var side := Vector2(cos(ang + 0.25), sin(ang + 0.25)) * 18.0
		_poly([c, tip, c + side], pal["d"])
		_poly([c, tip * 0.96 + c * 0.04, c + side * 0.8], pal["a"] if i % 2 == 0 else pal["x"])
	# bar plate ending in an arrowhead
	_poly([Vector2(56, 14), Vector2(w - 22, 14), Vector2(w - 4, 30), Vector2(w - 22, 46), Vector2(56, 46)], pal["d"])
	_poly([Vector2(56, 16), Vector2(w - 23, 16), Vector2(w - 7, 30), Vector2(w - 23, 44), Vector2(56, 44)], pal["x"])
	_line([Vector2(w - 23, 16), Vector2(w - 7, 30)], pal["b"], 1.5)

func _deco_armored(pal: Dictionary, w: float) -> void:
	# heavy angular plates with rivets
	_poly([Vector2(52, 12), Vector2(w - 14, 12), Vector2(w - 4, 22), Vector2(w - 4, 48), Vector2(w - 18, 52), Vector2(52, 52)], pal["d"])
	_poly([Vector2(52, 14), Vector2(w - 15, 14), Vector2(w - 6, 23), Vector2(w - 6, 47), Vector2(w - 19, 50), Vector2(52, 50)], pal["a"])
	_rect(52, 14, w - 70, 2, pal["b"])
	for x in [60.0, w * 0.5, w - 14.0]:
		draw_circle(_p(x, 47), 2.2, pal["d"])
		draw_circle(_p(x, 47), 1.4, pal["y"])
	# lower plate
	_poly([Vector2(60, 56), Vector2(w - 40, 56), Vector2(w - 48, 64), Vector2(60, 64)], pal["d"])
	_poly([Vector2(60, 57), Vector2(w - 42, 57), Vector2(w - 49, 63), Vector2(60, 63)], pal["x"])

# ---------- Yahya's Gemini frames (assets/art/hud, cut by tools/cut_hud_sheets.py) ----------
const ART_DIR := "res://assets/art/hud/"
static var _tex := {}

static func _piece(set_name: String, piece: String) -> Texture2D:
	var key := set_name + "_" + piece
	if not _tex.has(key):
		var path := ART_DIR + key + ".png"
		_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex[key]

## Which frame set this fighter wears: bosses get the laurel set, others their class.
func _set_name() -> String:
	return "generic" if boss else cls

## Draws a piece cut in three (caps keep their shape, the middle stretches).
func _three(t: Texture2D, r: Rect2, cap_l: float, cap_r: float) -> void:
	var ts := t.get_size()
	var k := r.size.y / ts.y
	var l := cap_l * k
	var rr := cap_r * k
	draw_texture_rect_region(t, Rect2(r.position, Vector2(l, r.size.y)), Rect2(0, 0, cap_l, ts.y))
	draw_texture_rect_region(t, Rect2(r.position + Vector2(l, 0), Vector2(maxf(0.0, r.size.x - l - rr), r.size.y)), Rect2(cap_l, 0, ts.x - cap_l - cap_r, ts.y))
	draw_texture_rect_region(t, Rect2(r.position + Vector2(r.size.x - rr, 0), Vector2(rr, r.size.y)), Rect2(ts.x - cap_r, 0, cap_r, ts.y))

func _art_draw() -> bool:
	var sn := _set_name()
	if not HudArt.META.has(sn) or _piece(sn, "bar") == null:
		return false
	var md: Dictionary = HudArt.META[sn]
	var w := size.x
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# everything below is laid out for the hero (left); the foe is mirrored whole
	if flip:
		draw_set_transform(Vector2(w, 0), 0.0, Vector2(-1, 1))
	# portrait: the face first, the frame (with a see-through opening) over it
	var pt := _piece(sn, "portrait")
	var ph := 74.0
	var pk := ph / pt.get_size().y
	var pw := pt.get_size().x * pk
	var hole: Array = md["portrait"]["hole"]
	var hc := Vector2(float(hole[0]) + float(hole[2]) * 0.5, float(hole[1]) + float(hole[3]) * 0.5) * pk
	var hr := minf(float(hole[2]), float(hole[3])) * 0.5 * pk
	draw_circle(hc, hr + 2.0, Color("#1a1410"))
	_face(hc, hr + 1.0)
	draw_texture_rect(pt, Rect2(0, 0, pw, ph), false)
	# health bar to the right of the portrait
	var bx := pw * 0.82
	var bt := _piece(sn, "bar")
	var bh := 30.0
	var bk := bh / bt.get_size().y
	var br := Rect2(bx, 6, w - bx - 2, bh)
	var inn: Array = md["bar"]["in"]
	var cap_l := float(inn[0]) + 10.0
	var cap_r := bt.get_size().x - float(inn[0]) - float(inn[2]) + 10.0
	# the spear runs behind the bars
	var sp := _piece(sn, "spear")
	if sp != null:
		var sh := 12.0
		draw_texture_rect(sp, Rect2(bx + 4, br.end.y - 2, w - bx - 8, sh), false)
	_three(bt, br, cap_l, cap_r)
	var ir := Rect2(br.position.x + float(inn[0]) * bk, br.position.y + float(inn[1]) * bk,
		br.size.x - (bt.get_size().x - float(inn[2])) * bk, float(inn[3]) * bk)
	var f := clampf(float(hp) / float(hp_max), 0.0, 1.0)
	var ft := _piece(sn, "fill")
	if f > 0.0 and ft != null:
		var fw := maxf(2.0, ir.size.x * f)
		var fts := ft.get_size()
		var fcap := minf(10.0, fts.x * 0.1)
		var fr := Rect2(ir.position, Vector2(fw, ir.size.y))
		if fw > fcap * 2.0 * ir.size.y / fts.y:
			_three(ft, fr, fcap, fcap)
		else:
			draw_texture_rect(ft, fr, false)
	# energy (streak) counter under the bar, a lit gem in each filled slot
	var et := _piece(sn, "energy")
	var eh := 22.0
	var ek := eh / et.get_size().y
	var ew := et.get_size().x * ek
	var ep := Vector2(bx + 6, br.end.y + (12.0 if sp != null else 2.0))
	draw_texture_rect(et, Rect2(ep, Vector2(ew, eh)), false)
	var lit := _piece(sn, "lit")
	var slots: Array = md["energy"]["slots"]
	for i in mini(en, slots.size()):
		var sr: Array = slots[i]
		var r := Rect2(ep + Vector2(float(sr[0]), float(sr[1])) * ek, Vector2(float(sr[2]), float(sr[3])) * ek).grow(1.0)
		draw_texture_rect(lit, r, false)
	# the name plate under it all
	var pl := _piece(sn, "plate")
	var nfs := 15
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	var plh := 22.0
	var plw := minf(w - bx, tw + 26.0)
	var pp := Vector2(bx + 2, ep.y + eh + 3)
	var pls := pl.get_size()
	_three(pl, Rect2(pp, Vector2(plw, plh)), pls.y * 0.5, pls.y * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# text is drawn unmirrored
	_text(ir.position.x, ir.position.y + ir.size.y * 0.5 + 5.0, ir.size.x, "%d / %d" % [hp, hp_max], 13, Color.WHITE, true)
	_text(pp.x + 13.0, pp.y + 16.0, plw - 26.0, title, nfs, Color("#fff1cf"), true)
	return true

## The face in a circle (the drawing may be mirrored by the caller's transform).
func _face(c: Vector2, r: float) -> void:
	if portrait == null:
		return
	var ts := portrait.get_size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2(cos(TAU * i / 40.0), sin(TAU * i / 40.0))
		pts.append(c + d * r)
		uvs.append((region.position + Vector2(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5) * region.size) / ts)
	draw_colored_polygon(pts, Color.WHITE, uvs, portrait)
