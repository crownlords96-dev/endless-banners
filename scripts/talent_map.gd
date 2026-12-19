extends Control
## Yahya, Dec 18: the talent tree as a constellation (his ref: three branches out of a
## centre hexagon, talents as hexagon stones joined by lines and little stars).
## Pinch (or the mouse wheel) zooms in and out, one finger drags it around.
## The centre hexagon shows the three branches (Attack, Defense, Skill), no portrait.

signal picked(tid: String)

const ART := "res://assets/art/commanders/"
## branch -> direction (degrees, 0 = right, -90 = up) and the icon on its part of the hub
const DIRS := {"atk": -90.0, "def": 162.0, "skl": 18.0}
const HUB_ICON := {"atk": "a_relent", "def": "d_wall", "skl": "s_mastery"}
const HUB_R := 46.0
const ROW0 := 96.0
const ROW_STEP := 62.0
const SPREAD := 30.0
const NODE_R := 19.0
const ZOOM_MIN := 0.75
const ZOOM_MAX := 2.4

var cmdr := ""
var sel := ""
var font: Font
var zoom := 1.0   # times the "fit" zoom
var pan := Vector2.ZERO
var fit := 1.0
var nodes := {}   # tid -> world position
var joints := {}  # "b:r" -> world position of the star before row r
var tex := {}
var touches := {}
var pinch_d := 0.0
var press_at := Vector2.ZERO
var pressing := false
var dragged := false
var t := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = load("res://assets/fonts/cinzel_bold.tres") if ResourceLoader.exists("res://assets/fonts/cinzel_bold.tres") else get_theme_default_font()
	for tl in Cmdrs.TALENTS:
		var p := Cmdrs.tal_icon(String(tl["id"]))
		if ResourceLoader.exists(p):
			tex[String(tl["id"])] = load(p)
	_layout()

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

## world positions: each branch runs out from the hub, two talents per row, a star between rows
func _layout() -> void:
	nodes.clear()
	joints.clear()
	for b in DIRS:
		var a := deg_to_rad(float(DIRS[b]))
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		var row := 0
		for r in 6:
			var dist := ROW0 + r * ROW_STEP
			joints["%s:%d" % [b, r]] = d * (dist - ROW_STEP * 0.5)
			var ids: Array = []
			for tl in Cmdrs.TALENTS:
				if String(tl["b"]) == b and int(tl["r"]) == r:
					ids.append(String(tl["id"]))
			# a row fans out across the branch, a little wider further out (constellation look)
			var n := ids.size()
			var gap := SPREAD * 2.0 + r * 4.0 if n <= 2 else 44.0 + r * 2.0
			for i in n:
				var off := (float(i) - (n - 1) * 0.5) * gap
				var bend := 8.0 * absf(float(i) - (n - 1) * 0.5) / maxf(1.0, (n - 1) * 0.5) if n > 2 else (6.0 if i == 1 else 0.0)
				nodes[ids[i]] = d * (dist + bend) + p * -off
			row += 1
	# fit the whole tree in the box
	var lo := Vector2(-HUB_R, -HUB_R)
	var hi := Vector2(HUB_R, HUB_R)
	for k in nodes:
		lo = lo.min(nodes[k] - Vector2(NODE_R, NODE_R))
		hi = hi.max(nodes[k] + Vector2(NODE_R, NODE_R + 12))
	set_meta("bounds", Rect2(lo, hi - lo))

func _fit() -> float:
	var b: Rect2 = get_meta("bounds", Rect2(-300, -300, 600, 600))
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return minf((size.x - 20.0) / b.size.x, (size.y - 20.0) / b.size.y)

func _origin() -> Vector2:
	var b: Rect2 = get_meta("bounds", Rect2(-300, -300, 600, 600))
	var z := _fit() * zoom
	return size * 0.5 - (b.position + b.size * 0.5) * z + pan

func to_screen(w: Vector2) -> Vector2:
	return _origin() + w * _fit() * zoom

func to_world(s: Vector2) -> Vector2:
	return (s - _origin()) / (_fit() * zoom)

func _color(b: String) -> Color:
	for br in Cmdrs.TAL_BRANCHES:
		if String(br["id"]) == b:
			return Color(String(br["c"]))
	return Color.WHITE

# ---------------- input: drag, pinch, wheel, tap ----------------
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
		else:
			touches.erase(e.index)
		pinch_d = _touch_span()
		if touches.size() >= 2:
			dragged = true
		accept_event()
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2:
			var nd := _touch_span()
			if pinch_d > 0.0 and nd > 0.0:
				_zoom_at(_touch_mid(), nd / pinch_d)
			pinch_d = nd
			dragged = true
		accept_event()
	elif e is InputEventMagnifyGesture:
		_zoom_at(e.position, e.factor)
		accept_event()
	elif e is InputEventPanGesture:
		pan -= e.delta * 8.0
		_clamp()
		accept_event()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(e.position, 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(e.position, 1.0 / 1.12)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				pressing = true
				dragged = false
				press_at = e.position
			else:
				if pressing and not dragged:
					_tap(e.position)
				pressing = false
		accept_event()
	elif e is InputEventMouseMotion and pressing:
		if touches.size() >= 2:
			return
		if e.position.distance_to(press_at) > 8.0:
			dragged = true
		if dragged:
			pan += e.relative
			_clamp()
		accept_event()

func _touch_span() -> float:
	if touches.size() < 2:
		return 0.0
	var v := touches.values()
	return (v[0] as Vector2).distance_to(v[1])

func _touch_mid() -> Vector2:
	var v := touches.values()
	return ((v[0] as Vector2) + (v[1] as Vector2)) * 0.5

func _zoom_at(at: Vector2, f: float) -> void:
	var w := to_world(at)
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	pan += at - to_screen(w)
	_clamp()

## keep some of the tree on screen
func _clamp() -> void:
	var b: Rect2 = get_meta("bounds", Rect2(-300, -300, 600, 600))
	var lim := b.size * _fit() * zoom * 0.5
	pan = pan.clamp(-lim, lim)

func _tap(at: Vector2) -> void:
	var w := to_world(at)
	var best := ""
	var bd := NODE_R * 1.5
	for k in nodes:
		var dd: float = (nodes[k] as Vector2).distance_to(w)
		if dd < bd:
			bd = dd
			best = k
	if best != "":
		sel = best
		picked.emit(best)

# ---------------- drawing ----------------
func _hex_pts(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := -PI / 2.0 + TAU * i / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := -PI / 2.0 + TAU * i / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.38))
	draw_colored_polygon(pts, col)

func _link(a: Vector2, b: Vector2, col: Color, lit: bool, z: float) -> void:
	if lit:
		draw_line(a, b, Color(col, 0.28), 6.0 * z, true)
		draw_line(a, b, col.lightened(0.35), 2.0 * z, true)
	else:
		draw_line(a, b, Color(0.42, 0.44, 0.5, 0.55), 1.6 * z, true)

func _draw() -> void:
	var z := _fit() * zoom
	var o := to_screen(Vector2.ZERO)
	# faint rings behind, like the ref's sky chart
	for i in 4:
		draw_arc(o, (ROW0 + i * ROW_STEP * 1.6) * z, 0, TAU, 72, Color(0.6, 0.7, 1.0, 0.06), 1.0, true)
	# lines first
	for b in DIRS:
		var col := _color(b)
		var spent := Cmdrs.tal_spent(cmdr, b)
		var a := deg_to_rad(float(DIRS[b]))
		var hub_edge := o + Vector2(cos(a), sin(a)) * HUB_R * 0.9 * z
		var prev: Array = [hub_edge]
		for r in 6:
			var j := to_screen(joints["%s:%d" % [b, r]])
			var open := spent >= r * Cmdrs.TAL_ROW_NEED
			for p in prev:
				_link(p, j, col, open, z)
			var row_pts: Array = []
			for tl in Cmdrs.TALENTS:
				if String(tl["b"]) == b and int(tl["r"]) == r:
					var np := to_screen(nodes[String(tl["id"])])
					_link(j, np, col, open, z)
					row_pts.append(np)
			prev = row_pts
		# stars at the joints
		for r in 6:
			var open2 := spent >= r * Cmdrs.TAL_ROW_NEED
			var jp := to_screen(joints["%s:%d" % [b, r]])
			if open2:
				_star(jp, 7.0 * z * (1.0 + 0.08 * sin(t * 3.0 + r)), Color(col.lightened(0.6), 0.95))
			else:
				draw_colored_polygon(_hex_pts(jp, 4.0 * z), Color(0.32, 0.34, 0.4))
	# talents
	for tl in Cmdrs.TALENTS:
		var tid := String(tl["id"])
		var c := to_screen(nodes[tid])
		var col := _color(String(tl["b"]))
		var lv := Cmdrs.tal_lvl(cmdr, tid)
		var mx := int(tl["max"])
		var open := Cmdrs.tal_open(cmdr, tid)
		var r := NODE_R * z
		if tid == sel:
			draw_colored_polygon(_hex_pts(c, r * (1.32 + 0.05 * sin(t * 4.0))), Color(1, 0.85, 0.35, 0.35))
		var fill := col.darkened(0.5) if lv > 0 else (Color("#1d1b25") if open else Color("#17161b"))
		draw_colored_polygon(_hex_pts(c, r), fill)
		var tx: Texture2D = tex.get(tid)
		if tx != null:
			var s := r * 0.8
			draw_texture_rect(tx, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), false, Color.WHITE if open else Color(0.4, 0.4, 0.46, 0.85))
		var edge := col.lightened(0.2) if open else Color("#4a4850")
		if lv >= mx:
			edge = Color("#ffd54a")
		var ring := _hex_pts(c, r)
		ring.append(ring[0])
		draw_polyline(ring, edge, (3.0 if tid == sel else 2.0) * z, true)
		# level under the stone
		var txt := "%d/%d" % [lv, mx]
		var fs := int(round(11.0 * clampf(z, 0.8, 1.6)))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := c + Vector2(-tw * 0.5, r + fs * 0.95)
		draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.BLACK)
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#9be07a") if lv > 0 else (Color("#e8dcc0") if open else Color("#77737c")))
	_hub(o, z)

## the centre hexagon, cut in three: one part per branch with its icon and points spent
func _hub(o: Vector2, z: float) -> void:
	var R := HUB_R * z
	var outer := _hex_pts(o, R)
	# sector k covers the hexagon corners facing its branch direction
	for b in DIRS:
		var col := _color(b)
		var a := deg_to_rad(float(DIRS[b]))
		var pts := PackedVector2Array([o])
		for i in 3:
			var ca := a - PI / 3.0 + i * PI / 3.0
			pts.append(o + Vector2(cos(ca), sin(ca)) * R)
		draw_colored_polygon(pts, col.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([o, pts[1].lerp(o, 0.15), pts[2].lerp(o, 0.15), pts[3].lerp(o, 0.15)]), col.lightened(0.08))
		var ic := o + Vector2(cos(a), sin(a)) * R * 0.52
		var tx: Texture2D = tex.get(String(HUB_ICON[b]))
		var s := R * 0.27
		if tx != null:
			draw_texture_rect(tx, Rect2(ic - Vector2(s, s * 1.3), Vector2(s, s) * 2.0), false)
		var txt := str(Cmdrs.tal_spent(cmdr, b))
		var fs := int(round(12.0 * clampf(z, 0.8, 1.6)))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := ic + Vector2(-tw * 0.5, s * 1.25)
		draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.BLACK)
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# borders between the parts + outline
	for b in DIRS:
		var a := deg_to_rad(float(DIRS[b])) + PI / 3.0
		draw_line(o, o + Vector2(cos(a), sin(a)) * R, Color(0.1, 0.07, 0.04, 0.9), 2.0 * z, true)
	outer.append(outer[0])
	draw_polyline(outer, Color("#f3d98a"), 2.5 * z, true)
