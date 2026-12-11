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
	var a := dim * (0.55 if held else 0.85)
	draw_circle(c, R_BASE, Color(0.05, 0.06, 0.12, 0.4 * a))
	draw_arc(c, R_BASE, 0.0, TAU, 48, Color(1, 1, 1, 0.55 * a), 3.0)
	draw_arc(c, R_BASE - 7.0, 0.0, TAU, 48, Color(1, 0.85, 0.3, 0.25 * a), 1.5)
	for i in 4:
		var ang := i * PI * 0.5
		var dv := Vector2(cos(ang), sin(ang))
		var tip := c + dv * (R_BASE - 11.0)
		draw_colored_polygon(PackedVector2Array([tip + dv * 5.0, tip + dv.orthogonal() * 4.0, tip - dv.orthogonal() * 4.0]), Color(1, 1, 1, 0.45 * a))
	draw_circle(k + Vector2(0, 3), R_KNOB, Color(0, 0, 0, 0.3 * a))
	draw_circle(k, R_KNOB, Color(1.0, 0.82, 0.28, 0.95 * a))
	draw_circle(k, R_KNOB - 5.0, Color(1.0, 0.93, 0.6, 0.95 * a))
	draw_arc(k, R_KNOB, 0.0, TAU, 32, Color(0.35, 0.2, 0.05, a), 2.0)
	# energy pips above the buttons
	var p: Dictionary = battle.get("p")
	var en := int(p["en"])
	var bl: Array = buttons()
	var sc0: Vector2 = bl[0]["c"]
	for i in 5:
		var pc := sc0 + Vector2(-34.0 + i * 17.0, 72.0)
		draw_circle(pc, 6.0, Color(0.05, 0.06, 0.12, 0.7 * dim))
		if i < en:
			draw_circle(pc, 4.5, Color(1.0, 0.78, 0.2, dim))
	# buttons
	for b in bl:
		_draw_button(String(b["a"]), b["c"], float(b["r"]), dim)

func _draw_button(act: String, c: Vector2, r: float, dim: float) -> void:
	var ok := _ready_to(act)
	var since := (Time.get_ticks_msec() - int(pressed_t.get(act, -1000))) / 1000.0
	if since < 0.14:
		r *= 0.88 + 0.12 * since / 0.14
	var combo := false
	if act != "retreat" and act != "potion" and ok:
		combo = not (battle.call("combo_for", "skill" if act == "skill2" else act) as Dictionary).is_empty()
	var alpha := dim * (1.0 if ok else 0.55)
	var big := act == "strike"
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35 * alpha))
	var base := Color("#7a2e1c") if big else (Color("#3b2a66") if act.begins_with("skill") else Color("#1b2233"))
	if act == "potion":
		base = Color("#1f3a2a")
	draw_circle(c, r, Color(base, 0.85 * alpha))
	draw_circle(c, r - 4.0, Color(base.lightened(0.12), 0.85 * alpha))
	var ring := Color("#ffd24a") if combo else Color(1, 1, 1, 0.75)
	draw_arc(c, r, 0.0, TAU, 40, Color(ring, alpha), 4.0 if combo else 2.5)
	var tex := _icon_for(act)
	if tex != null:
		var s := r * (1.15 if big else 1.2)
		draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, alpha))
	# cooldown sweep
	if act != "retreat":
		var cf := float(battle.call("cool_frac", act))
		if cf > 0.0:
			var pts := PackedVector2Array([c])
			var steps := 24
			for i in steps + 1:
				var ang := -PI * 0.5 + TAU * cf * i / steps
				pts.append(c + Vector2(cos(ang), sin(ang)) * (r - 1.0))
			draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	# energy cost
	var cost := int({"heavy": 2, "skill": 4, "skill2": 5}.get(act, 0))
	for i in cost:
		var pc := c + Vector2((i - (cost - 1) * 0.5) * 7.0, -r + 5.0)
		draw_circle(pc, 3.0, Color("#ffcf3a") if int((battle.get("p") as Dictionary)["en"]) > i else Color(0.2, 0.2, 0.25))
	if combo:
		draw_string_outline(font, c + Vector2(r * 0.45, -r * 0.55), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color("#2a1650"))
		draw_string(font, c + Vector2(r * 0.45, -r * 0.55), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffd24a"))
	var txt := _label(act)
	if act == "retreat":
		return
	var fs := 13 if big else 11
	var tp := c + Vector2(-60.0, r + fs + 1.0)
	if act == "potion":
		tp = c + Vector2(-60.0, r * 0.75)
	draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, 4, Color(0.04, 0.05, 0.08, alpha))
	draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, Color(1, 1, 1, alpha))
