extends Control
## The skill web drawn as a glowing node graph (Yahya's tree sheet): one root
## at the bottom, three branches climbing out of it, red to the right, yellow
## up the middle, green to the left. Learned paths glow in their branch colour,
## open nodes pulse, locked ones stay grey. Tap a node to pick it.

signal picked(id: String)

var sel := ""
var _t := 0.0
var _icons := {}
const ROOT := Vector2(0.5, -0.06)
## Learn burst: the node that was just learned and when (msec). Static, so the
## burst keeps playing when the skills window is rebuilt after Learn.
static var burst_id := ""
static var burst_at := 0
const BURST_T := 1.1

## Start the learn burst on a node (called by the skills window on Learn).
static func burst(id: String) -> void:
	burst_id = id
	burst_at = Time.get_ticks_msec()
const BG := Color(0.07, 0.08, 0.1, 0.92)
const GREY := Color(0.36, 0.38, 0.44)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for nd in SkillWeb.all():
		var id := String(nd["id"])
		var path := SkillWeb.icon_path(id)
		if ResourceLoader.exists(path):
			_icons[id] = load(path)
	if ResourceLoader.exists("res://assets/art/skills/root.png"):
		_icons["root"] = load("res://assets/art/skills/root.png")

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _r() -> float:
	return clampf(minf(size.x, size.y) * 0.052, 16.0, 30.0)

func _pos(x: float, y: float) -> Vector2:
	var pad := _r() * 1.6
	return Vector2(pad + x * (size.x - pad * 2.0), size.y - pad - y * (size.y - pad * 2.0))

func _npos(nd: Dictionary) -> Vector2:
	return _pos(float(nd["x"]), float(nd["y"]))

func _root() -> Vector2:
	return _pos(ROOT.x, 0.0)

## A soft vertical S-curve from a to b.
func _curve(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c1 := a + Vector2(0, (b.y - a.y) * 0.55)
	var c2 := b - Vector2(0, (b.y - a.y) * 0.45)
	for i in 21:
		var u := float(i) / 20.0
		var v := 1.0 - u
		out.append(a * v * v * v + c1 * 3.0 * v * v * u + c2 * 3.0 * v * u * u + b * u * u * u)
	return out

func _link(a: Vector2, b: Vector2, col: Color, lit: bool) -> void:
	var pts := _curve(a, b)
	var r := _r()
	if lit:
		draw_polyline(pts, Color(col, 0.18), r * 0.55, true)
		draw_polyline(pts, Color(col, 0.35), r * 0.28, true)
		draw_polyline(pts, col.lightened(0.25), maxf(2.0, r * 0.12), true)
		# a spark running up the lit path
		var k := fposmod(_t * 0.6 + a.x * 0.003, 1.0)
		var sp := pts[int(k * float(pts.size() - 1))]
		draw_circle(sp, r * 0.14, Color(1, 1, 1, 0.8))
	else:
		draw_polyline(pts, Color(col, 0.22), maxf(1.5, r * 0.08), true)

func _draw() -> void:
	var r := _r()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	# faint grid like the reference
	for i in range(1, 8):
		var y := size.y * float(i) / 8.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.025), 1.0)
	var root := _root()
	# links: root to each branch's first node, then node to node
	for nd in SkillWeb.all():
		var id := String(nd["id"])
		var col: Color = SkillWeb.COL[nd["b"]]
		var lit := SkillWeb.rank(id) > 0
		var to := _npos(nd)
		var fr: Array = nd["from"]
		if fr.is_empty():
			_link(root, to, col if SkillWeb.is_open(id) else GREY, lit)
		for f in fr:
			var pn := SkillWeb.node(String(f))
			var on := SkillWeb.rank(String(f)) > 0
			_link(_npos(pn), to, col if on else GREY, lit and on)
	# the root
	var rt: Texture2D = _icons.get("root")
	if rt != null:
		# the talent core: crowned three-colour gem where every branch starts
		var rr := r
		var pu := 0.5 + 0.5 * sin(_t * 2.5)
		draw_circle(root, rr * (1.25 + 0.08 * pu), Color(1.0, 0.9, 0.6, 0.10 + 0.08 * pu))
		draw_circle(root, rr, Color(0.08, 0.09, 0.11))
		var s := rr * 1.9
		draw_texture_rect(rt, Rect2(root - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		draw_arc(root, rr, 0.0, TAU, 40, Color(0.91, 0.93, 0.96, 0.85), maxf(2.0, rr * 0.12), true)
	else:
		draw_circle(root, r * 0.9, Color(0.12, 0.13, 0.16))
		draw_arc(root, r * 0.9, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 2.0, true)
		draw_circle(root, r * 0.35, Color(1.0, 0.9, 0.6, 0.6 + 0.3 * sin(_t * 3.0)))
	# nodes
	for nd in SkillWeb.all():
		_node(nd, r)
	_burst(r)

## The learn burst: white flash, two rings, flying sparks, and a light running
## from the learned node down every link to the skills it opens.
func _burst(r: float) -> void:
	if burst_id == "":
		return
	var k := float(Time.get_ticks_msec() - burst_at) / 1000.0 / BURST_T
	if k >= 1.0:
		burst_id = ""
		return
	var nd := SkillWeb.node(burst_id)
	if nd.is_empty():
		return
	var c := _npos(nd)
	var col: Color = SkillWeb.COL[nd["b"]]
	var hot := col.lightened(0.55)
	var e := 1.0 - pow(1.0 - k, 3.0)   # ease out
	# flash on the node
	if k < 0.35:
		draw_circle(c, r * (1.0 + 0.4 * k), Color(1, 1, 1, 0.75 * (1.0 - k / 0.35)))
	# two shock rings
	draw_arc(c, r * (1.0 + 1.6 * e), 0.0, TAU, 48, Color(hot, 0.9 * (1.0 - k)), maxf(1.5, r * 0.16 * (1.0 - k)), true)
	var k2 := clampf((k - 0.15) / 0.85, 0.0, 1.0)
	if k2 > 0.0:
		var e2 := 1.0 - pow(1.0 - k2, 3.0)
		draw_arc(c, r * (1.0 + 2.4 * e2), 0.0, TAU, 48, Color(col, 0.6 * (1.0 - k2)), maxf(1.0, r * 0.1 * (1.0 - k2)), true)
	# sparks flying out
	var n := 14
	for i in n:
		var a := TAU * float(i) / float(n) + float(i % 3) * 0.21
		var sp := 1.0 + 0.45 * float((i * 7) % 5) / 4.0
		var p := c + Vector2(cos(a), sin(a)) * r * (1.1 + 2.2 * e * sp)
		var sz := maxf(1.0, r * 0.13 * (1.0 - k))
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(hot if i % 2 == 0 else Color.WHITE, 1.0 - k))
	# light running to the skills this one opens
	var kr := clampf((k - 0.1) / 0.7, 0.0, 1.0)
	if kr <= 0.0 or kr >= 1.0:
		return
	for ch in SkillWeb.all():
		var fr: Array = ch["from"]
		if not (burst_id in fr):
			continue
		var pts := _curve(c, _npos(ch))
		var idx := int(kr * float(pts.size() - 1))
		var head := pts[idx]
		var tail := pts[maxi(0, idx - 6)]
		draw_line(tail, head, Color(hot, 0.8), maxf(2.0, r * 0.16), true)
		draw_circle(head, r * 0.24, Color(1, 1, 1, 0.95))
		draw_circle(head, r * 0.45, Color(hot, 0.35))

func _node(nd: Dictionary, r: float) -> void:
	var id := String(nd["id"])
	var c := _npos(nd)
	var col: Color = SkillWeb.COL[nd["b"]]
	var rk := SkillWeb.rank(id)
	var mx := int(nd["max"])
	var open := SkillWeb.is_open(id)
	var can := SkillWeb.can_learn(id)
	var cap := bool(nd.get("cap", false))
	var big := id == "sig" or id == "sig2" or cap
	var rr := r * (1.25 if big else 1.0)
	if rk > 0:
		draw_circle(c, rr * 1.45, Color(col, 0.16))
	if can:
		var pu := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(c, rr * (1.18 + 0.12 * pu), 0.0, TAU, 40, Color(col, 0.35 + 0.4 * pu), 2.0, true)
	draw_circle(c, rr, Color(0.1, 0.11, 0.14))
	var ring := col if rk > 0 else (col.darkened(0.35) if open else GREY.darkened(0.2))
	draw_arc(c, rr, 0.0, TAU, 40, ring, maxf(2.0, rr * 0.13), true)
	if big:
		draw_arc(c, rr * 0.82, 0.0, TAU, 40, Color(ring, 0.6), 1.5, true)
	if cap and not ResourceLoader.exists("res://assets/art/skills/%s.png" % id):
		_crown(c + Vector2(0, -rr * 1.12), rr * 0.55, ring if rk > 0 or open else GREY)
	var tex: Texture2D = _icons.get(id)
	if tex != null:
		var s := rr * (1.9 if cap else 1.55)
		var m := Color(1, 1, 1, 1) if rk > 0 else (Color(0.8, 0.8, 0.8, 0.85) if open else Color(0.45, 0.45, 0.5, 0.6))
		draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, m)
	# rank pips round the bottom of the ring
	for i in mx:
		var a := PI * 0.5 + (float(i) - float(mx - 1) * 0.5) * 0.36
		var pp := c + Vector2(cos(a), sin(a)) * rr * 1.02
		draw_circle(pp, maxf(2.2, rr * 0.11), col.lightened(0.3) if i < rk else Color(0.2, 0.21, 0.25))
	if id == sel:
		draw_arc(c, rr * 1.32, 0.0, TAU, 48, Color(1, 1, 1, 0.9), 2.0, true)

## Small three-point crown over a capstone.
func _crown(c: Vector2, w: float, col: Color) -> void:
	var h := w * 0.6
	var pts := PackedVector2Array([c + Vector2(-w, h * 0.5), c + Vector2(-w, -h * 0.4), c + Vector2(-w * 0.5, h * 0.05),
		c + Vector2(0, -h * 0.75), c + Vector2(w * 0.5, h * 0.05), c + Vector2(w, -h * 0.4), c + Vector2(w, h * 0.5)])
	draw_colored_polygon(pts, Color(0.1, 0.11, 0.14))
	pts.append(pts[0])
	draw_polyline(pts, col, 1.6, true)
	for q in [Vector2(-w, -h * 0.4), Vector2(0, -h * 0.75), Vector2(w, -h * 0.4)]:
		draw_circle(c + q, maxf(1.6, w * 0.13), col.lightened(0.3))

func _gui_input(ev: InputEvent) -> void:
	var press: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not press:
		return
	var p: Vector2 = ev.position
	var best := ""
	var bd := _r() * 1.6
	for nd in SkillWeb.all():
		var d := p.distance_to(_npos(nd))
		if d < bd:
			bd = d
			best = String(nd["id"])
	if best != "":
		sel = best
		picked.emit(best)
		accept_event()
