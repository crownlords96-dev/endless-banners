extends Control
## The world map: a winding road through the regions, one stop per stage.
## Cleared stops are gold, the current stop pulses with the hero's banner, later stops are dark.
## Every 5th stop is a boss keep. The map shows one journey of 60 stages at a time.

signal picked(stage: int)

const RH := 330.0   # height of one region band
const PER := 10     # stages per region

var cur := 1        # current stage
var cls := "knight"
var lap := 0
var font: Font
var t := 0.0
var icon_cache := {}
var birds: Birds

func setup(stage: int, hero_cls: String, w: float) -> void:
	cur = stage
	cls = hero_cls
	lap = int((stage - 1) / float(PER * Data.REG.size()))
	custom_minimum_size = Vector2(w, RH * Data.REG.size() + 40)
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	mouse_filter = Control.MOUSE_FILTER_STOP

func first_stage() -> int:
	return lap * PER * Data.REG.size() + 1

## Screen position of a stage stop inside this control (region 0 at the bottom).
func stop_pos(stage: int) -> Vector2:
	var i := stage - first_stage()
	var reg := int(i / float(PER))
	var j := i % PER
	var w := size.x if size.x > 0 else custom_minimum_size.x
	var h := custom_minimum_size.y
	var y := h - 20 - reg * RH - (j + 0.5) * RH / PER
	var x := w * 0.5 + sin(i * 0.75 + 0.6) * w * 0.3 + sin(i * 0.23) * w * 0.06
	return Vector2(round(x), round(y))

func _process(delta: float) -> void:
	t += delta
	if birds:
		birds.update(delta)
	queue_redraw()

func _icon(path: String) -> Texture2D:
	if not icon_cache.has(path):
		icon_cache[path] = load(path)
	return icon_cache[path]

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var best := -1
		var bd := 26.0
		for k in PER * Data.REG.size():
			var st := first_stage() + k
			var d := stop_pos(st).distance_to(ev.position)
			if d < bd:
				bd = d
				best = st
		if best > 0:
			picked.emit(best)
			accept_event()

func _draw() -> void:
	var w := size.x
	var h := custom_minimum_size.y
	var nreg := Data.REG.size()
	# region bands with a little scenery
	for r in nreg:
		var rg: Dictionary = Data.REG[r]
		var top := h - 20 - (r + 1) * RH
		var g := Color(rg["gr"])
		draw_rect(Rect2(0, top, w, RH), g.darkened(0.15))
		# soft stripes
		for s in 6:
			draw_rect(Rect2(0, top + s * RH / 6.0, w, RH / 12.0), g.darkened(0.08))
		# scenery: hills / trees / rocks in the region's colours
		var m1 := Color(rg["m"][0])
		var m2 := Color(rg["m"][1])
		for q in 9:
			var hx := fmod(q * 97.0 + r * 41.0, w)
			var hy := top + 30 + fmod(q * 61.0 + r * 13.0, RH - 60)
			var sz := 10.0 + fmod(q * 7.0, 14.0)
			var near_road := false
			for j in PER:
				if stop_pos(first_stage() + r * PER + j).distance_to(Vector2(hx, hy)) < 34:
					near_road = true
			if near_road:
				continue
			draw_colored_polygon(PackedVector2Array([Vector2(hx - sz, hy + sz * 0.6), Vector2(hx, hy - sz), Vector2(hx + sz, hy + sz * 0.6)]), m1 if q % 2 else m2)
			if r == 2:  # snow caps on Frostfang
				draw_colored_polygon(PackedVector2Array([Vector2(hx - sz * 0.35, hy - sz * 0.45), Vector2(hx, hy - sz), Vector2(hx + sz * 0.35, hy - sz * 0.45)]), Color("#f4f8ff"))
		# border line between regions
		draw_line(Vector2(0, top), Vector2(w, top), Color(0, 0, 0, 0.35), 2.0)
	# the road
	var pts := PackedVector2Array()
	pts.append(Vector2(stop_pos(first_stage()).x, h))
	for k in PER * nreg:
		pts.append(stop_pos(first_stage() + k))
	pts.append(Vector2(stop_pos(first_stage() + PER * nreg - 1).x, 0))
	draw_polyline(pts, Color("#3a2a1a"), 13.0)
	draw_polyline(pts, Color("#b08a5a"), 9.0)
	for k in pts.size() - 1:
		if k % 2 == 0:
			draw_line(pts[k].lerp(pts[k + 1], 0.35), pts[k].lerp(pts[k + 1], 0.65), Color("#e0c08a"), 2.0)
	# region banners
	for r in nreg:
		var rg2: Dictionary = Data.REG[r]
		var top2 := h - 20 - (r + 1) * RH
		var a := first_stage() + r * PER
		var txt := "%s  ·  %d-%d" % [rg2["n"], a, a + PER - 1]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var bx := 10.0
		draw_rect(Rect2(bx, top2 + 8, tw + 18, 26), Color("#1b2029e6"))
		draw_rect(Rect2(bx, top2 + 8, tw + 18, 26), Color(rg2["sky"][1]), false, 2.0)
		draw_string(font, Vector2(bx + 9, top2 + 27), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	# stops
	for k in PER * nreg:
		var st := first_stage() + k
		var p := stop_pos(st)
		var boss := st % 5 == 0
		var rad := 15.0 if boss else 9.0
		var col := Color("#3a3f4e")
		var ring := Color("#11141b")
		if st < cur:
			col = Color("#f2b03a")
			ring = Color("#6a4a10")
		elif st == cur:
			col = Color("#ffffff")
			ring = Color("#a78bfa")
		draw_circle(p + Vector2(0, 3), rad, Color(0, 0, 0, 0.35))
		draw_circle(p, rad, ring)
		draw_circle(p, rad - 3, col)
		if boss:
			# little keep: battlements
			var kc := Color("#8a2a2a") if st >= cur else Color("#6a4a10")
			draw_rect(Rect2(p.x - 7, p.y - 4, 14, 9), kc)
			for b in 3:
				draw_rect(Rect2(p.x - 7 + b * 5, p.y - 8, 4, 4), kc)
		elif st < cur:
			draw_line(p + Vector2(-4, 0), p + Vector2(-1, 3), Color("#6a4a10"), 2.0)
			draw_line(p + Vector2(-1, 3), p + Vector2(4, -3), Color("#6a4a10"), 2.0)
		if st == cur:
			var pulse := 0.5 + 0.5 * sin(t * 5.0)
			draw_arc(p, rad + 4 + pulse * 5, 0, TAU, 32, Color(1, 0.85, 0.3, 0.9 - pulse * 0.6), 3.0)
			# hero banner above the stop
			var flag := p + Vector2(0, -rad - 6)
			draw_line(flag, flag + Vector2(0, -34), Color("#2a1a10"), 3.0)
			draw_colored_polygon(PackedVector2Array([flag + Vector2(1, -34), flag + Vector2(30, -34), flag + Vector2(24, -26), flag + Vector2(30, -18), flag + Vector2(1, -18)]), Color("#c83a3a"))
			var ic := _icon("res://assets/icons/%s.png" % cls)
			if ic:
				draw_texture_rect(ic, Rect2(flag + Vector2(5, -33), Vector2(14, 14)), false)
		if boss or st == cur:
			var lab := str(st)
			draw_string(font, p + Vector2(rad + 4, 5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# birds flying over the road around the hero's stop
	if birds == null:
		var c := stop_pos(cur)
		birds = Birds.new(Rect2(0, c.y - 260, w, 460), 2.0, 4)
	birds.draw_shadows(self)
	birds.draw(self)
