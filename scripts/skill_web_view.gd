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
const BG := Color(0.07, 0.08, 0.1, 0.92)
const GREY := Color(0.36, 0.38, 0.44)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for nd in SkillWeb.NODES:
		var id := String(nd["id"])
		var path := "res://assets/art/skills/%s.png" % (("sig_" + SkillWeb.cls()) if id == "sig" else ("mastery" if id == "sig2" else id))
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
	return _pos(ROOT.x, 0.0) + Vector2(0, _r() * 0.4)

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
	for nd in SkillWeb.NODES:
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
		var rr := r * 1.15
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
	for nd in SkillWeb.NODES:
		_node(nd, r)

func _node(nd: Dictionary, r: float) -> void:
	var id := String(nd["id"])
	var c := _npos(nd)
	var col: Color = SkillWeb.COL[nd["b"]]
	var rk := SkillWeb.rank(id)
	var mx := int(nd["max"])
	var open := SkillWeb.is_open(id)
	var can := SkillWeb.can_learn(id)
	var big := id == "sig" or id == "sig2"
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
	var tex: Texture2D = _icons.get(id)
	if tex != null:
		var s := rr * 1.55
		var m := Color(1, 1, 1, 1) if rk > 0 else (Color(0.8, 0.8, 0.8, 0.85) if open else Color(0.45, 0.45, 0.5, 0.6))
		draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, m)
	# rank pips round the bottom of the ring
	for i in mx:
		var a := PI * 0.5 + (float(i) - float(mx - 1) * 0.5) * 0.36
		var pp := c + Vector2(cos(a), sin(a)) * rr * 1.02
		draw_circle(pp, maxf(2.2, rr * 0.11), col.lightened(0.3) if i < rk else Color(0.2, 0.21, 0.25))
	if id == sel:
		draw_arc(c, rr * 1.32, 0.0, TAU, 48, Color(1, 1, 1, 0.9), 2.0, true)

func _gui_input(ev: InputEvent) -> void:
	var press: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not press:
		return
	var p: Vector2 = ev.position
	var best := ""
	var bd := _r() * 1.6
	for nd in SkillWeb.NODES:
		var d := p.distance_to(_npos(nd))
		if d < bd:
			bd = d
			best = String(nd["id"])
	if best != "":
		sel = best
		picked.emit(best)
		accept_event()
