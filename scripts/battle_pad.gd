extends Node2D
## Touch controls for the real-time battle. A fixed joystick on the left for one thumb, round
## action buttons on the right for the other. Every finger is tracked on its own, so you can
## walk and attack at the same time. A mouse works too (desktop and tests).

const R_BASE := 54.0   # joystick ring radius, screen pixels
const R_KNOB := 22.0
const DEAD := 0.15

var battle: Node2D
var vec := Vector2.ZERO      # output: walk direction, length 0..1
var stick_id := -2           # touch index holding the stick, -2 = none
var knob := Vector2.ZERO
var pressed_t := {}          # action -> time of the last press, for the press bounce
var icons := {}
var font: Font

const NAMES := {"strike": "Strike", "heavy": "Heavy", "guard": "Guard", "potion": "Potion", "retreat": "Retreat"}

func _ready() -> void:
	font = load("res://assets/fonts/pixelify.woff2")

func _on() -> bool:
	if battle == null or not bool(battle.get("active")) or bool(battle.get("over")):
		return false
	var p: Dictionary = battle.get("p")
	if p.is_empty():
		return false
	var h = battle.get("host")
	return h == null or str(h.get("panel")) == ""

func stick_pos() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(minf(92.0, vs.x * 0.23), vs.y - 104.0)

## Buttons: action, centre, radius. The big Strike sits under the right thumb, the rest on an arc.
func buttons() -> Array:
	var vs := get_viewport().get_visible_rect().size
	var c := Vector2(vs.x - 80.0, vs.y - 96.0)
	var list := [{"a": "strike", "c": c, "r": 44.0}]
	var p: Dictionary = battle.get("p")
	var ring := ["heavy", "guard", "skill"]
	if String(p.get("cls2", "")) != "":
		ring.append("skill2")
	var angs := [178.0, 218.0, 258.0, 298.0]
	for i in ring.size():
		var ang := deg_to_rad(float(angs[i]))
		list.append({"a": ring[i], "c": c + Vector2(cos(ang), sin(ang)) * 90.0, "r": 29.0})
	list.append({"a": "potion", "c": Vector2(stick_pos().x + 96.0, vs.y - 40.0), "r": 25.0})
	list.append({"a": "retreat", "c": Vector2(26.0, vs.y - 212.0), "r": 18.0})
	return list

func _icon_for(a: String) -> Texture2D:
	var p: Dictionary = battle.get("p")
	var path := "res://assets/icons/%s.png" % a
	if a == "skill":
		path = "res://assets/icons/%s.png" % String(p["cls"])
	elif a == "skill2":
		path = "res://assets/icons/%s.png" % String(p.get("cls2", p["cls"]))
	elif a == "retreat":
		path = "res://assets/icons/flee.png"
	if not icons.has(path):
		icons[path] = load(path) if ResourceLoader.exists(path) else null
	return icons[path]

func _label(a: String) -> String:
	var p: Dictionary = battle.get("p")
	if a == "skill":
		return Data.CL[String(p["cls"])]["sk"]
	if a == "skill2":
		return Data.CL[String(p.get("cls2", p["cls"]))]["sk"]
	if a == "potion":
		return "x%d" % int(Data.S["potions"])
	return NAMES.get(a, a)

func _ready_to(a: String) -> bool:
	if a == "retreat":
		return not bool(battle.get("busy"))
	return bool(battle.call("can_act", a))

# ---------------- input ----------------
func _input(ev: InputEvent) -> void:
	if not visible or not _on():
		if stick_id != -2:
			_release()
		return
	if ev is InputEventScreenTouch:
		_touch(ev.index, ev.position, ev.pressed)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, ev.position)
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT:
		_touch(99, ev.position, ev.pressed)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		_drag(99, ev.position)

func _touch(id: int, pos: Vector2, down: bool) -> void:
	if not down:
		if id == stick_id:
			_release()
			get_viewport().set_input_as_handled()
		return
	if stick_id == -2 and pos.distance_to(stick_pos()) <= R_BASE * 1.5:
		stick_id = id
		_set_knob(pos)
		get_viewport().set_input_as_handled()
		return
	for b in buttons():
		if pos.distance_to(b["c"]) <= float(b["r"]) + 8.0:
			press(String(b["a"]))
			get_viewport().set_input_as_handled()
			return

func _drag(id: int, pos: Vector2) -> void:
	if id == stick_id:
		_set_knob(pos)
		get_viewport().set_input_as_handled()

func _set_knob(pos: Vector2) -> void:
	var d := pos - stick_pos()
	knob = stick_pos() + d.limit_length(R_BASE)
	var v := d / R_BASE
	vec = Vector2.ZERO if v.length() < DEAD else v.limit_length(1.0)

func _release() -> void:
	stick_id = -2
	vec = Vector2.ZERO

func press(a: String) -> void:
	pressed_t[a] = Time.get_ticks_msec()
	if a == "retreat":
		if _ready_to(a):
			battle.emit_signal("retreat_pressed")
		return
	if _ready_to(a):
		battle.call("do_turn", a)
	else:
		Sfx.play("click")

# ---------------- drawing ----------------
func _process(_d: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if battle == null or (battle.get("p") as Dictionary).is_empty() or bool(battle.get("over")):
		return
	var dim := 1.0 if _on() else 0.35
	# joystick
	var c := stick_pos()
	var held := stick_id != -2
	var k := knob if held else c
	var a := dim * (0.6 if held else 0.92)
	# joystick: a big bronze medallion with a gold knob, like the button frames
	_rim(c, R_BASE, a)
	_fill(c, R_BASE - 7.0, Color(0.16, 0.09, 0.04, 0.55 * a), Color(0.29, 0.17, 0.08, 0.55 * a))
	draw_arc(c, R_BASE - 16.0, 0.0, TAU, 48, Color(1.0, 0.86, 0.55, 0.18 * a), 1.5)
	for i in 4:
		var ang := i * PI * 0.5
		var dv := Vector2(cos(ang), sin(ang))
		var tip := c + dv * (R_BASE - 13.0)
		var tri := PackedVector2Array([tip + dv * 6.0, tip + dv.orthogonal() * 5.0, tip - dv.orthogonal() * 5.0])
		draw_colored_polygon(tri, Color(1.0, 0.85, 0.45, 0.75 * a))
	draw_circle(k + Vector2(0, 4), R_KNOB, Color(0, 0, 0, 0.35 * a))
	_rim(k, R_KNOB, a)
	_fill(k, R_KNOB - 6.0, Color(0.55, 0.33, 0.12, a), Color(0.86, 0.6, 0.25, a))
	draw_circle(k + Vector2(-4, -5), 4.0, Color(1, 0.95, 0.8, 0.45 * a))
	# energy gems under the Strike button
	var p: Dictionary = battle.get("p")
	var en := int(p["en"])
	var bl: Array = buttons()
	var sc0: Vector2 = bl[0]["c"]
	for i in 5:
		var pc := sc0 + Vector2(-36.0 + i * 18.0, 72.0)
		_gem(pc, 7.0, i < en, dim)
	# buttons
	for b in bl:
		_draw_button(String(b["a"]), b["c"], float(b["r"]), dim)
	# names last, so a neighbour's frame never covers them
	for b in bl:
		var act := String(b["a"])
		if act == "retreat" or act == "potion":
			continue
		var fs := 13 if act == "strike" else 11
		_text(b["c"] + Vector2(-60.0, float(b["r"]) + fs + 2.0), _label(act), fs, Color("#fff1cf"), dim * (1.0 if _ready_to(act) else 0.6))

## Gold and bronze double rim of a round medallion button.
func _rim(c: Vector2, r: float, a: float) -> void:
	draw_circle(c, r + 2.0, Color(0.17, 0.09, 0.03, a))
	draw_circle(c, r, Color(0.69, 0.47, 0.18, a))
	# light on the top half, shade on the bottom half
	draw_arc(c, r - 2.0, PI * 1.05, PI * 1.95, 32, Color(0.98, 0.84, 0.48, a), 3.0)
	draw_arc(c, r - 2.0, PI * 0.1, PI * 0.9, 32, Color(0.43, 0.27, 0.09, a), 3.0)
	draw_circle(c, r - 5.0, Color(0.23, 0.12, 0.05, a))

## Inner fill: a soft radial blend from the edge colour to the centre colour.
func _fill(c: Vector2, r: float, edge: Color, mid: Color) -> void:
	var steps := 7
	for i in steps:
		var q := float(i) / float(steps - 1)
		draw_circle(c, r * (1.0 - q * 0.6), edge.lerp(mid, q))

func _gem(c: Vector2, r: float, lit: bool, a: float) -> void:
	var d := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)])
	var o := PackedVector2Array([c + Vector2(0, -r - 2), c + Vector2(r * 0.8 + 2, 0), c + Vector2(0, r + 2), c + Vector2(-r * 0.8 - 2, 0)])
	draw_colored_polygon(o, Color(0.17, 0.09, 0.03, a))
	draw_colored_polygon(d, Color(0.69, 0.47, 0.18, a) if lit else Color(0.25, 0.16, 0.08, 0.85 * a))
	if lit:
		var inner := PackedVector2Array([c + Vector2(0, -r + 3), c + Vector2(r * 0.8 - 3, 0), c + Vector2(0, r - 3), c + Vector2(-r * 0.8 + 3, 0)])
		draw_colored_polygon(inner, Color(1.0, 0.8, 0.25, a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r + 3), c + Vector2(r * 0.8 - 3, 0), c]), Color(1.0, 0.95, 0.7, 0.8 * a))

func _text(pos: Vector2, txt: String, fs: int, col: Color, a: float, w: float = 120.0, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string_outline(font, pos, txt, al, w, fs, 5, Color(0.17, 0.09, 0.03, a))
	draw_string(font, pos, txt, al, w, fs, Color(col, a))

func _draw_button(act: String, c: Vector2, r: float, dim: float) -> void:
	var ok := _ready_to(act)
	var since := (Time.get_ticks_msec() - int(pressed_t.get(act, -1000))) / 1000.0
	if since < 0.14:
		r *= 0.88 + 0.12 * since / 0.14
	var combo := false
	if act != "retreat" and act != "potion" and ok:
		combo = not (battle.call("combo_for", "skill" if act == "skill2" else act) as Dictionary).is_empty()
	var alpha := dim * (1.0 if ok else 0.6)
	var big := act == "strike"
	draw_circle(c + Vector2(0, 4), r + 2.0, Color(0, 0, 0, 0.35 * alpha))
	if combo:
		# a combo is ready: a pulsing golden glow around the frame
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
		draw_circle(c, r + 6.0 + pulse * 2.0, Color(1.0, 0.82, 0.25, 0.28 + 0.2 * pulse))
	_rim(c, r, alpha)
	# skills are glowing orbs, the rest dark leather like the item slots
	var edge := Color(0.24, 0.14, 0.06)
	var mid := Color(0.42, 0.27, 0.13)
	match act:
		"skill":
			edge = Color(0.2, 0.08, 0.36)
			mid = Color(0.62, 0.36, 0.95)
		"skill2":
			edge = Color(0.05, 0.16, 0.38)
			mid = Color(0.36, 0.7, 1.0)
		"strike":
			edge = Color(0.36, 0.1, 0.05)
			mid = Color(0.74, 0.3, 0.12)
		"guard":
			edge = Color(0.08, 0.2, 0.2)
			mid = Color(0.2, 0.5, 0.46)
		"potion":
			edge = Color(0.1, 0.22, 0.08)
			mid = Color(0.32, 0.55, 0.2)
	if not ok:
		edge = edge.lerp(Color(0.12, 0.1, 0.09), 0.6)
		mid = mid.lerp(Color(0.25, 0.22, 0.2), 0.6)
	_fill(c, r - 6.0, Color(edge, alpha), Color(mid, alpha))
	var tex := _icon_for(act)
	if tex != null:
		var s := r * (1.05 if big else 1.1)
		draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5 + Vector2(0, 1), Vector2(s, s)), false, Color(1, 1, 1, alpha))
	# glossy highlight at the top left
	draw_set_transform(c + Vector2(-r * 0.3, -r * 0.42), -0.5, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r * 0.38, Color(1, 1, 1, 0.13 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# cooldown sweep
	if act != "retreat":
		var cf := float(battle.call("cool_frac", act))
		if cf > 0.0:
			var pts := PackedVector2Array([c])
			var steps := 24
			for i in steps + 1:
				var ang := -PI * 0.5 + TAU * cf * i / steps
				pts.append(c + Vector2(cos(ang), sin(ang)) * (r - 5.0))
			draw_colored_polygon(pts, Color(0.08, 0.04, 0.02, 0.6))
	# energy cost as small gems on the top of the frame
	var cost := int({"heavy": 2, "skill": 4, "skill2": 5}.get(act, 0))
	var en := int((battle.get("p") as Dictionary)["en"])
	for i in cost:
		_gem(c + Vector2((i - (cost - 1) * 0.5) * 9.0, -r + 1.0), 4.0, en > i, alpha)
	if combo:
		_text(c + Vector2(r * 0.35, -r * 0.45), "★", 18, Color("#ffd24a"), alpha, -1, HORIZONTAL_ALIGNMENT_LEFT)
	if act == "retreat":
		return
	if act == "potion":
		# stack count in the corner, like the item slots
		_text(c + Vector2(r * 0.05, r * 0.95), str(int(Data.S["potions"])), 16, Color("#fff4d6"), alpha, 40, HORIZONTAL_ALIGNMENT_LEFT)
		return
