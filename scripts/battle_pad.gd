extends Node2D
## Touch controls for the real-time battle. A fixed joystick on the left for one thumb, round
## action buttons on the right for the other. Every finger is tracked on its own, so you can
## walk and attack at the same time. A mouse works too (desktop and tests).
## In edit mode (Settings > Move buttons) every control can be dragged to a new spot; the
## layout and the left/right swap are saved in Data.ctrl and used in every battle.

const R_BASE0 := 54.0   # joystick ring radius, screen pixels (at the 405 px tall base)
const R_KNOB0 := 22.0

## Landscape (960x540 UI base): the pad grows a little so thumbs still find it (Yahya, option B).
func _k() -> float:
	return clampf(get_viewport().get_visible_rect().size.y / 470.0, 1.0, 1.3)

var R_BASE: float:
	get: return R_BASE0 * _k() * opt("size", "stick")
var R_KNOB: float:
	get: return R_KNOB0 * _k() * opt("size", "stick")
const DEAD := 0.15

var battle: Node2D
var vec := Vector2.ZERO      # output: walk direction, length 0..1
var stick_id := -2           # touch index holding the stick, -2 = none
var knob := Vector2.ZERO
var pressed_t := {}          # action -> time of the last press, for the press bounce
var held := {}               # touch index -> action button still held down (charged shot)
var icons := {}
var font: Font
var editing := false         # layout editor: drag controls instead of using them
var drag_key := ""           # control being moved in the editor
var drag_id := -2
var only: Array = []         # tutorial: when set, only these controls (and the menu) are shown and work
var aim_from := {}           # touch index -> where the finger came down on Throw
var aim_dy := 0.0            # how far the finger holding Throw has been dragged (up < 0)

const DEMO := {"cls": "knight", "cls2": "spears", "en": 5, "moves": ["storm_lance", "thunder_fan"]}

signal picked              # layout editor: another button was tapped
var sel_key := ""           # the button whose size and opacity are being changed, "" = all

## Saved size (1 = normal) or opacity of one control; "all" is the base for every one.
func opt(kind: String, key: String) -> float:
	var d: Dictionary = Data.ctrl.get(kind, {})
	return float(d.get(key if key != "" else "all", d.get("all", 1.0)))

func set_opt(kind: String, v: float) -> void:
	var d: Dictionary = Data.ctrl.get(kind, {})
	if sel_key == "":
		d.clear()
		d["all"] = v
	else:
		d[sel_key] = v
	Data.ctrl[kind] = d

func ctl_name(key: String) -> String:
	return {"stick": "Joystick", "skill": "Skill", "skill2": "Skill 2", "m1": "Move 1", "m2": "Move 2"}.get(key, NAMES.get(key, key))

# archers' hold-to-aim (Yahya, Dec 18): hold Strike, slide up/down, let go
const AIM_HOLD_MS := 220     # held this long (or slid) = aiming, not a tap
const AIM_SLIDE := 10.0      # px of slide that starts aiming at once
const AIM_RANGE := 70.0      # px (x k) from the start to full head / full legs
var aim_id := -2             # touch holding Strike for an aim, -2 = none
var aim_y0 := 0.0
var aim_t0 := 0
var aiming := false
const NAMES := {"strike": "Strike", "heavy": "Heavy", "guard": "Guard", "potion": "Potion", "retreat": "Retreat", "slide": "Slide", "jump": "Jump", "throw": "Throw"}

func _ready() -> void:
	font = load("res://assets/fonts/pixelify.woff2")

## The hero's battle data, or a stand-in while editing the layout.
func _pd() -> Dictionary:
	if editing or battle == null:
		return DEMO
	return battle.get("p")

func _on() -> bool:
	if editing:
		return true
	if battle == null or not bool(battle.get("active")) or bool(battle.get("over")):
		return false
	var p: Dictionary = _pd()
	if p.is_empty():
		return false
	var h = battle.get("host")
	return h == null or str(h.get("panel")) == ""

func stick_pos() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	var k := _k()
	if vs.x > vs.y:
		# landscape: in from the corner, where the left thumb rests (Yahya)
		return _place("stick", Vector2(minf(124.0 * k, vs.x * 0.2), vs.y - 116.0 * k))
	return _place("stick", Vector2(minf(92.0 * k, vs.x * 0.23), vs.y - 104.0 * k))

## Default spot, moved by the player's saved layout and mirrored when sides are swapped.
## Saved spots are stored as [x / screen width, distance from the bottom] in the unswapped layout.
func _place(key: String, def: Vector2) -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	var q := def
	var pos: Dictionary = Data.ctrl.get("pos", {})
	if pos.has(key):
		var v: Array = pos[key]
		q = Vector2(float(v[0]) * vs.x, vs.y - float(v[1]))
	if bool(Data.ctrl.get("swap", false)):
		q.x = vs.x - q.x
	return Vector2(clampf(q.x, 20.0, vs.x - 20.0), clampf(q.y, vs.y * 0.45, vs.y - 20.0))

func _save_place(key: String, at: Vector2) -> void:
	var vs := get_viewport().get_visible_rect().size
	var q := at
	if bool(Data.ctrl.get("swap", false)):
		q.x = vs.x - q.x
	var pos: Dictionary = Data.ctrl.get("pos", {})
	pos[key] = [snappedf(q.x / vs.x, 0.001), roundf(vs.y - q.y)]
	Data.ctrl["pos"] = pos

## Buttons: action, centre, radius. The big Strike sits under the right thumb, the rest on an arc.
func buttons() -> Array:
	var vs := get_viewport().get_visible_rect().size
	var k := _k()
	# landscape spreads the arc out so every button has a clear gap (Yahya):
	# Strike a little further in, the ring and the outer arc wider
	var wide := vs.x > vs.y
	var c := Vector2(vs.x - (100.0 if wide else 78.0) * k, vs.y - (108.0 if wide else 104.0) * k)
	var list := [{"a": "strike", "c": _place("strike", c), "r": 44.0 * k}]
	var p: Dictionary = _pd()
	var ring := ["heavy", "guard", "skill"]
	if String(p.get("cls2", "")) != "":
		ring.append("skill2")
	var angs := [185.0, 225.0, 265.0, 305.0] if wide else [192.0, 230.0, 268.0, 306.0]
	var rr := 122.0 if wide else 106.0
	for i in ring.size():
		var ang := deg_to_rad(float(angs[i]))
		list.append({"a": ring[i], "c": _place(ring[i], c + Vector2(cos(ang), sin(ang)) * rr * k), "r": 29.0 * k})
	# special moves from the move tree (scripts/moves.gd): an outer arc above the ring
	var mvs: Array = p.get("moves", [])
	var mangs := [202.0, 236.0] if wide else [204.0, 242.0]
	var mr := 190.0 if wide else 184.0
	for i in mini(2, mvs.size()):
		if String(mvs[i]) == "":
			continue
		var key := "m%d" % (i + 1)
		var ma := deg_to_rad(float(mangs[i]))
		list.append({"a": key, "c": _place(key, c + Vector2(cos(ma), sin(ma)) * mr * k), "r": 27.0 * k})
	# the slide: low and left of Strike, near the thumb
	var sa := deg_to_rad(150.0 if wide else 146.0)
	list.append({"a": "slide", "c": _place("slide", c + Vector2(cos(sa), sin(sa)) * (112.0 if wide else 102.0) * k), "r": 24.0 * k})
	# the jump (Moves.JUMP): swords and bows, once learned; left of Slide and Heavy
	if _has_jump():
		var ja := deg_to_rad(165.0 if wide else 168.0)
		list.append({"a": "jump", "c": _place("jump", c + Vector2(cos(ja), sin(ja)) * (210.0 if wide else 172.0) * k), "r": 26.0 * k})
	# the spear throw (spearmen only): above the ring, between the moves and Skill.
	# The same button turns into Fetch / Pick Up while the spear is out.
	if String(p.get("cls", "")) == "spears" or (editing and Data.S != null and String(Data.S.get("cls", "")) == "spears"):
		var ta := deg_to_rad(283.0 if wide else 287.0)
		list.append({"a": "throw", "c": _place("throw", c + Vector2(cos(ta), sin(ta)) * (206.0 if wide else 196.0) * k), "r": 27.0 * k})
	var st := stick_pos() if not bool(Data.ctrl.get("swap", false)) else Vector2(vs.x - stick_pos().x, stick_pos().y)
	var pot := Vector2(st.x + 100.0 * k, vs.y - 38.0 * k) if wide else Vector2(minf(92.0 * k, vs.x * 0.23) + 74.0 * k, vs.y - 40.0 * k)
	list.append({"a": "potion", "c": _place("potion", pot), "r": 25.0 * k})
	# Yahya: the menu (pause) button sits at the top centre between the two
	# health frames; it pauses the duel (Resume, Settings, Retreat). Kept as action "retreat".
	for b in list:
		b["r"] = float(b["r"]) * opt("size", String(b["a"]))
	if editing:
		return list   # the pause coin stays where it is: here it only covered the title (Yahya)
	list.append({"a": "retreat", "c": Vector2(vs.x * 0.5, 40.0 if wide else 74.0), "r": 20.0 if wide else 18.0})
	if not only.is_empty() and not editing:
		return list.filter(func(b): return String(b["a"]) in only or String(b["a"]) == "retreat")
	return list

func _has_jump() -> bool:
	if editing or battle == null:
		return Moves.jump_cls(String(_pd().get("cls", "")))
	return Moves.has_jump()

func _stick_on() -> bool:
	return only.is_empty() or editing or "stick" in only

const SKILL_ICON := {"strike": "might", "heavy": "fury", "guard": "ironskin", "slide": "swift", "potion": "mend"}

func _icon_for(a: String) -> Texture2D:
	var p: Dictionary = _pd()
	var path := "res://assets/icons/%s.png" % a
	# Yahya: the action buttons wear his painted skill icons (assets/art/skills)
	if SKILL_ICON.has(a):
		path = "res://assets/art/skills/%s.png" % SKILL_ICON[a]
	if a == "strike" and String(p.get("cls", "")) == "shooters":
		# Yahya: archers shoot, so their Strike wears a bow, not the sword
		path = "res://assets/art/skills/strike_shooters.png"
		# while the bow is held drawn to aim, Strike wears the aiming picture
		var aim_pic := "res://assets/art/skills/strike_shooters_aim.png"
		if aiming and ResourceLoader.exists(aim_pic):
			path = aim_pic
		elif not ResourceLoader.exists(path):
			path = "res://assets/icons/bow_2.png"
	if a == "skill":
		path = "res://assets/art/skills/sig_%s.png" % String(p["cls"])
	elif a == "skill2":
		path = "res://assets/art/skills/sig_%s.png" % String(p.get("cls2", p["cls"]))
	elif a == "retreat":
		path = "res://assets/icons/pause.png"
	elif a == "jump":
		path = "res://assets/art/moves/jump.png"
	elif a == "throw":
		# Yahya's Gemini button pictures per state (drawn whole in _draw_button)
		path = "res://assets/art/buttons/pad_%s.png" % _throw_art()
	elif a == "m1" or a == "m2":
		path = "res://assets/art/moves/%s.png" % _move_id(a)
	if not icons.has(path):
		var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if t != null and t.get_width() > 48:
			# painted move icons are 96 px: shrink smoothly once, the pad draws without filtering
			var img := t.get_image()
			img.resize(48, 48, Image.INTERPOLATE_LANCZOS)
			t = ImageTexture.create_from_image(img)
		icons[path] = t
	return icons[path]

func _move_id(a: String) -> String:
	var mvs: Array = _pd().get("moves", [])
	var i := 0 if a == "m1" else 1
	return String(mvs[i]) if i < mvs.size() else ""

func _label(a: String) -> String:
	var p: Dictionary = _pd()
	if a == "m1" or a == "m2":
		return String(Moves.find(_move_id(a)).get("n", ""))
	if a == "strike" and not editing and battle != null and bool(battle.call("airborne")):
		return Moves.jump_attack_name(String(p["cls"]))
	if a == "skill":
		return Data.CL[String(p["cls"])]["sk"]
	if a == "skill2":
		return Data.CL[String(p.get("cls2", p["cls"]))]["sk"]
	if a == "potion":
		return "x%d" % int(Data.S["potions"])
	if a == "throw" and not editing and battle != null:
		return String(battle.get("spear").call("label"))
	return NAMES.get(a, a)

## Which picture the Throw button wears: throw, fetch or pickup.
func _throw_art() -> String:
	if editing or battle == null or battle.get("spear") == null:
		return "throw"
	var m := String(battle.get("spear").call("mode"))
	return "pickup" if m == "pick" else ("fetch" if m == "fetch" else "throw")

func _ready_to(a: String) -> bool:
	if editing:
		return true
	if a == "retreat":
		return not bool(battle.get("busy"))
	return bool(battle.call("can_act", a))

# ---------------- input ----------------
func _input(ev: InputEvent) -> void:
	if not visible or not _on():
		if stick_id != -2:
			_release()
		if aim_id != -2:
			_aim_end(false)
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
	if editing:
		_edit_touch(id, pos, down)
		return
	if not down:
		held.erase(id)
		if id == aim_id:
			_aim_end(true)
			get_viewport().set_input_as_handled()
			return
		if id == stick_id:
			_release()
			get_viewport().set_input_as_handled()
		return
	if stick_id == -2 and _stick_on() and pos.distance_to(stick_pos()) <= R_BASE * 1.5:
		stick_id = id
		_set_knob(pos)
		get_viewport().set_input_as_handled()
		return
	for b in buttons():
		if pos.distance_to(b["c"]) <= float(b["r"]) + 8.0:
			held[id] = String(b["a"])
			if String(b["a"]) == "throw":
				aim_from[id] = pos
				aim_dy = 0.0
			if String(b["a"]) == "strike" and _can_aim():
				# wait: a tap shoots at the chest, a hold or a slide aims
				aim_id = id
				aim_y0 = pos.y
				aim_t0 = Time.get_ticks_msec()
				aiming = false
				pressed_t["strike"] = aim_t0
				get_viewport().set_input_as_handled()
				return
			press(String(b["a"]))
			get_viewport().set_input_as_handled()
			return

func _drag(id: int, pos: Vector2) -> void:
	if editing:
		if id == drag_id and drag_key != "":
			_save_place(drag_key, pos)
			get_viewport().set_input_as_handled()
		return
	if id == stick_id:
		_set_knob(pos)
		get_viewport().set_input_as_handled()
	elif id == aim_id:
		var dy := aim_y0 - pos.y
		if not aiming and absf(dy) >= AIM_SLIDE:
			_aim_start()
		if aiming:
			battle.call("aim_move", dy / (AIM_RANGE * _k()))
		get_viewport().set_input_as_handled()
	elif String(held.get(id, "")) == "throw" and aim_from.has(id):
		# drag up or down on Throw to aim higher or lower
		aim_dy = pos.y - (aim_from[id] as Vector2).y
		get_viewport().set_input_as_handled()

## Hold-to-aim only for archers on the ground (in the air Strike is the air shot).
func _can_aim() -> bool:
	return not editing and battle != null and String(_pd().get("cls", "")) == "shooters" \
		and not bool(battle.call("airborne"))

func _aim_start() -> void:
	aiming = true
	battle.call("aim_hold", true)
	Sfx.play("bow")

## The finger left Strike: loose the aimed arrow, or a plain tap shot.
func _aim_end(shoot: bool) -> void:
	var was := aiming
	aim_id = -2
	aiming = false
	if not shoot:
		battle.call("aim_hold", false)
		return
	if was:
		battle.call("aim_release")
	else:
		battle.call("set_aim", "chest")
		press("strike")

## Editor: grab the control under the finger, move it while dragging, keep it on release.
func _edit_touch(id: int, pos: Vector2, down: bool) -> void:
	if not down:
		if id == drag_id:
			drag_key = ""
			drag_id = -2
			Data.save_game()
		return
	var best := ""
	var bd := 1e9
	var cands: Array = [{"a": "stick", "c": stick_pos(), "r": R_BASE}] + buttons()
	for b in cands:
		var d: float = pos.distance_to(b["c"])
		if d <= float(b["r"]) + 10.0 and d < bd:
			bd = d
			best = String(b["a"])
	if best != "":
		drag_key = best
		drag_id = id
		sel_key = best
		picked.emit()
		Sfx.play("click")
		get_viewport().set_input_as_handled()
	elif pos.y > get_viewport().get_visible_rect().size.y * 0.42:
		# a tap on empty ground: back to all of them at once
		sel_key = ""
		picked.emit()

func _set_knob(pos: Vector2) -> void:
	var d := pos - stick_pos()
	knob = stick_pos() + d.limit_length(R_BASE)
	var v := d / R_BASE
	vec = Vector2.ZERO if v.length() < DEAD else v.limit_length(1.0)

func _release() -> void:
	stick_id = -2
	vec = Vector2.ZERO

## Is an action button still held down (by a finger, the mouse or its key)?
func is_held(a: String) -> bool:
	if a in held.values():
		return true
	var keys := {"heavy": KEY_2, "guard": KEY_3, "throw": KEY_T}
	return keys.has(a) and Input.is_physical_key_pressed(keys[a])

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
	if aim_id != -2 and not aiming and Time.get_ticks_msec() - aim_t0 >= AIM_HOLD_MS:
		_aim_start()
	if visible:
		queue_redraw()

func _draw() -> void:
	if not editing and (battle == null or _pd().is_empty() or bool(battle.get("over"))):
		return
	var dim := 1.0 if _on() else 0.35
	if _stick_on():
		_draw_stick(dim * opt("alpha", "stick"))
	# energy gems under the Strike button
	var p: Dictionary = _pd()
	var en := int(p["en"])
	var bl: Array = buttons()
	if not bl.is_empty() and String(bl[0]["a"]) == "strike":
		var sc0: Vector2 = bl[0]["c"]
		for i in 5:
			var pc := sc0 + Vector2(-36.0 + i * 18.0, float(bl[0]["r"]) + 28.0)
			_gem(pc, 7.0, i < en, dim * opt("alpha", "strike"))
	_draw_rest(bl, dim)
	_draw_aim_gauge(bl, dim)

func _draw_stick(dim: float) -> void:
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

func _draw_rest(bl: Array, dim: float) -> void:
	# buttons
	for b in bl:
		_draw_button(String(b["a"]), b["c"], float(b["r"]), dim * (1.0 if String(b["a"]) == "retreat" else opt("alpha", String(b["a"]))))
	if editing:
		# every control is movable: a dashed gold ring around each, a bright one on the grabbed one
		var all: Array = [{"a": "stick", "c": stick_pos(), "r": R_BASE}] + bl
		for b in all:
			var on: bool = String(b["a"]) == drag_key or String(b["a"]) == sel_key
			var rr := float(b["r"]) + 7.0
			for i in 16:
				var a0 := TAU * i / 16.0 + Time.get_ticks_msec() / 900.0
				draw_arc(b["c"], rr, a0, a0 + TAU / 32.0, 4, Color(1.0, 0.85, 0.35, 1.0 if on else 0.6), 3.0 if on else 2.0)
	# names last, so a neighbour's frame never covers them
	for b in bl:
		var act := String(b["a"])
		if act == "retreat" or act == "potion":
			continue
		var fs := 13 if act == "strike" else 11
		_text(b["c"] + Vector2(-60.0, float(b["r"]) + fs + 2.0), _label(act), fs, Color("#fff1cf"), dim * opt("alpha", act) * (1.0 if _ready_to(act) else 0.6))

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
	if act != "retreat" and act != "potion" and act != "m1" and act != "m2" and ok:
		if not editing:
			combo = not (battle.call("combo_for", "skill" if act == "skill2" else act) as Dictionary).is_empty()
	var alpha := dim * (1.0 if ok else 0.6)
	var big := act == "strike"
	if act == "throw":
		_draw_throw(c, r, dim, ok)
		return
	if act == "retreat":
		# Yahya's gold pause coin is the whole button, no medallion around it
		var ptex := _icon_for(act)
		if ptex != null:
			var ps := r * 2.3
			draw_texture_rect(ptex, Rect2(c - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), false, Color(1, 1, 1, alpha))
			return
	draw_circle(c + Vector2(0, 4), r + 2.0, Color(0, 0, 0, 0.35 * alpha))
	if combo:
		# a combo is ready: a pulsing golden glow around the frame
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
		draw_circle(c, r + 6.0 + pulse * 2.0, Color(1.0, 0.82, 0.25, 0.28 + 0.2 * pulse))
	var art := _pad_art(act)
	if art != null:
		# Yahya's Gemini picture is the whole button (rim + icon); grey while not ready
		var ah := r * 2.2
		var aw := ah * art.get_width() / art.get_height()
		var tint := Color(1, 1, 1, alpha) if ok else Color(0.55, 0.52, 0.5, alpha)
		draw_texture_rect(art, Rect2(c - Vector2(aw, ah) * 0.5, Vector2(aw, ah)), false, tint)
	else:
		_draw_face(act, c, r, ok, alpha, big)
	_draw_after(act, c, r, ok, alpha, combo, dim)

## Yahya's Gemini button pictures for the pad (assets/art/buttons/pad_<action>.png).
var _arts := {}
func _pad_art(act: String) -> Texture2D:
	if not _arts.has(act):
		var path := "res://assets/art/buttons/pad_%s.png" % act
		_arts[act] = load(path) if ResourceLoader.exists(path) else null
	return _arts[act]

func _draw_face(act: String, c: Vector2, r: float, ok: bool, alpha: float, big: bool) -> void:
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
		"slide":
			edge = Color(0.26, 0.2, 0.08)
			mid = Color(0.66, 0.54, 0.26)
		"jump":
			edge = Color(0.12, 0.16, 0.3)
			mid = Color(0.36, 0.5, 0.82)
		"potion":
			edge = Color(0.1, 0.22, 0.08)
			mid = Color(0.32, 0.55, 0.2)
		"m1", "m2":
			var pc := Moves.pad_cols(_move_id(act))
			edge = pc[0]
			mid = pc[1]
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

func _draw_after(act: String, c: Vector2, r: float, ok: bool, alpha: float, combo: bool, dim: float) -> void:
	# cooldown sweep
	if act != "retreat" and not editing:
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
	if act == "m1" or act == "m2":
		cost = int(Moves.find(_move_id(act)).get("cost", 0))
	var en := int(_pd()["en"])
	for i in cost:
		_gem(c + Vector2((i - (cost - 1) * 0.5) * 9.0, -r + 1.0), 4.0, en > i, alpha)
	if combo:
		_text(c + Vector2(r * 0.35, -r * 0.45), "★", 18, Color("#ffd24a"), alpha, -1, HORIZONTAL_ALIGNMENT_LEFT)
	if not editing and battle != null and battle.get("spear") != null and bool(battle.get("spear").call("locked", act)):
		# the spear is out of the hand: spear moves are locked until it is back
		var ls := r * 1.05
		draw_circle(c, r - 5.0, Color(0.05, 0.03, 0.02, 0.45 * dim))
		draw_texture_rect(LOCK, Rect2(c - Vector2(ls, ls) * 0.5, Vector2(ls, ls)), false, Color(1, 1, 1, dim))
	if act == "retreat":
		return
	if act == "potion":
		# stack count in the corner, like the item slots
		var pn := 3 if editing or Data.S == null else int(Data.S["potions"])
		_text(c + Vector2(r * 0.05, r * 0.95), str(pn), 16, Color("#fff4d6"), alpha, 40, HORIZONTAL_ALIGNMENT_LEFT)
		return

const GAUGE_TRACK := Vector2(0.06, 0.95)   # inner track top / bottom, share of the gauge picture
var _gauge_tex: Texture2D
var _knob_tex: Texture2D

## While aiming: a small gauge beside Strike, head at the top, legs at the
## bottom, the knob where the line points (same colours as the aim line).
func _draw_aim_gauge(bl: Array, dim: float) -> void:
	if not aiming or bl.is_empty() or String(bl[0]["a"]) != "strike":
		return
	var k := _k()
	var sc0: Vector2 = bl[0]["c"]
	var side := -1.0 if bool(Data.ctrl.get("swap", false)) else 1.0
	var gx := sc0.x + side * 60.0 * k
	if _gauge_tex == null:
		_gauge_tex = _art("res://assets/art/hud/aim_gauge.png")
		_knob_tex = _art("res://assets/art/hud/aim_knob.png")
	if _gauge_tex != null and _knob_tex != null:
		# Yahya's Gemini gauge: head (red) at the top, chest (gold), legs at the bottom
		var gh := 104.0 * k
		var gw := gh * float(_gauge_tex.get_width()) / float(_gauge_tex.get_height())
		var top := sc0.y - gh * 0.5
		draw_texture_rect(_gauge_tex, Rect2(gx - gw * 0.5, top, gw, gh), false, Color(1, 1, 1, dim))
		var t0 := top + GAUGE_TRACK.x * gh
		var t1 := top + GAUGE_TRACK.y * gh
		var gv := float(battle.get("aim_v"))
		var ky0 := lerpf(t1, t0, (gv + 1.0) * 0.5)
		var ks := 19.0 * k
		draw_texture_rect(_knob_tex, Rect2(gx - ks * 0.5, ky0 - ks * 0.5, ks, ks), false, Color(1, 1, 1, dim))
		return
	var h := 44.0 * k
	var w := 7.0 * k
	var zc := [Color("#ff5a3a"), Color("#ffd27a"), Color("#e8c07a")]
	draw_rect(Rect2(gx - w * 0.5 - 2.0, sc0.y - h - 2.0, w + 4.0, h * 2.0 + 4.0), Color(0, 0, 0, 0.5 * dim))
	var cut := 0.34  # battle.AIM_ZONE_V
	var ys := [-1.0, -cut, cut, 1.0]
	for i in 3:
		var y0: float = sc0.y + float(ys[i]) * h
		var y1: float = sc0.y + float(ys[i + 1]) * h
		var cc: Color = zc[i]
		cc.a = 0.55 * dim
		draw_rect(Rect2(gx - w * 0.5, y0, w, y1 - y0), cc)
	var v := float(battle.get("aim_v"))
	var ky := sc0.y - v * h
	var zi := 0 if v > cut else (2 if v < -cut else 1)
	draw_circle(Vector2(gx, ky), w * 0.95 + 2.0, Color(0, 0, 0, 0.6 * dim))
	draw_circle(Vector2(gx, ky), w * 0.95, zc[zi])
	draw_circle(Vector2(gx, ky), w * 0.4, Color(1, 1, 1, 0.9 * dim))

const LOCK := preload("res://assets/art/ui/lock_closed.png")
var _big := {}

## A picture at its own size (Yahya's Gemini button art is drawn whole, not shrunk to an icon).
func _art(path: String) -> Texture2D:
	if not _big.has(path):
		_big[path] = load(path) if ResourceLoader.exists(path) else null
	return _big[path]

## The spear button (scripts/spear_throw.gd): Throw, then Fetch / Pick Up while
## the spear is out. Pick Up glows behind to catch the eye (Yahya); while Throw
## is held a ring round it fills with the power.
func _draw_throw(c: Vector2, r: float, dim: float, ok: bool) -> void:
	var sp = null if editing or battle == null else battle.get("spear")
	var m := "throw" if sp == null else String(sp.call("mode"))
	var alpha := dim * (1.0 if ok else 0.6)
	var tm := Time.get_ticks_msec() / 1000.0
	if m == "pick":
		var pulse := 0.5 + 0.5 * sin(tm * 7.0)
		var glow := _art("res://assets/art/fx/spear_throw/pickup_glow.png")
		if glow != null:
			var gs := r * (3.9 + 0.3 * pulse)
			draw_set_transform(c, tm * 0.8)
			draw_texture_rect(glow, Rect2(-gs * 0.5, -gs * 0.5, gs, gs), false, Color(1, 1, 1, 0.75 + 0.25 * pulse))
			draw_set_transform(Vector2.ZERO)
		else:
			# light rays turning behind the button
			for i in 12:
				var a := tm * 0.9 + TAU * i / 12.0
				var d := Vector2(cos(a), sin(a))
				var sd := d.orthogonal() * r * 0.16
				draw_colored_polygon(PackedVector2Array([c + d * r * 0.8 + sd, c + d * r * (1.55 + 0.2 * pulse), c + d * r * 0.8 - sd]), Color(1.0, 0.84, 0.3, 0.35 * dim))
			draw_circle(c, r + 5.0 + 3.0 * pulse, Color(1.0, 0.86, 0.35, (0.22 + 0.2 * pulse) * dim))
	var art := _art("res://assets/art/buttons/pad_%s.png" % _throw_art())
	if art != null:
		# the Pick Up picture has spikes around its ring, so it is drawn bigger to keep the same ring size
		var s2 := r * (2.75 if m == "pick" else 2.3)
		draw_texture_rect(art, Rect2(c - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false, Color(1, 1, 1, alpha))
	else:
		draw_circle(c + Vector2(0, 4), r + 2.0, Color(0, 0, 0, 0.35 * alpha))
		_rim(c, r, alpha)
		var edge := Color(0.3, 0.14, 0.04) if m != "pick" else Color(0.42, 0.26, 0.04)
		var mid := Color(0.78, 0.5, 0.16) if m != "pick" else Color(0.98, 0.78, 0.3)
		if m == "fetch":
			edge = Color(0.1, 0.2, 0.26)
			mid = Color(0.3, 0.6, 0.7)
		if not ok:
			edge = edge.lerp(Color(0.12, 0.1, 0.09), 0.6)
			mid = mid.lerp(Color(0.25, 0.22, 0.2), 0.6)
		_fill(c, r - 6.0, Color(edge, alpha), Color(mid, alpha))
		_spear_icon(c, r, m, alpha)
		draw_set_transform(c + Vector2(-r * 0.3, -r * 0.42), -0.5, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, r * 0.38, Color(1, 1, 1, 0.13 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if sp != null and bool(sp.get("aiming")):
		var pw := float(sp.get("aim_pow"))
		draw_arc(c, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * pw, 40, Color(0, 0, 0, 0.45 * dim), 7.0)
		draw_arc(c, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * pw, 40, Color(1.0, 0.85 - 0.45 * pw, 0.3, dim), 4.0)
		# the aim, as a small arrow over the button (drag up / down)
		var an := deg_to_rad(float(sp.get("aim_ang")))
		var f := float(battle.get("p").get("face", 1.0))
		var dv := Vector2(cos(an) * f, -sin(an))
		draw_line(c, c + dv * (r + 16.0), Color(1, 0.95, 0.7, 0.85 * dim), 2.0)
	if sp != null and bool(sp.get("fetching")):
		draw_arc(c, r + 4.0, tm * 4.0, tm * 4.0 + PI * 1.2, 24, Color(0.6, 0.95, 1.0, 0.8 * dim), 3.0)

## Drawn stand-in icons until Yahya's button pictures are in.
func _spear_icon(c: Vector2, r: float, m: String, a: float) -> void:
	var gold := Color(1.0, 0.92, 0.7, a)
	var dk := Color(0.2, 0.1, 0.03, a)
	var d := Vector2(1, -1).normalized()
	var p0 := c - d * r * 0.55
	var p1 := c + d * r * 0.55
	if m == "pick":
		d = Vector2(0, -1)
		p0 = c + Vector2(r * 0.15, r * 0.55)
		p1 = c + Vector2(r * 0.15, -r * 0.55)
	draw_line(p0 + Vector2(1, 1), p1 + Vector2(1, 1), dk, 4.0)
	draw_line(p0, p1, gold, 3.0)
	var sd := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([p1 + d * 6.0, p1 - d * 3.0 + sd * 5.0, p1 - d * 3.0 - sd * 5.0]), gold)
	if m == "throw":
		for i in 3:
			var o := -d * (6.0 + i * 5.0) + d.orthogonal() * 8.0
			draw_line(c + o, c + o - d * 6.0, Color(1, 1, 1, 0.5 * a), 1.5)
	elif m == "fetch":
		# an arrow under it: go to it
		var y := c.y + r * 0.42
		draw_line(Vector2(c.x - r * 0.45, y), Vector2(c.x + r * 0.35, y), gold, 2.5)
		draw_colored_polygon(PackedVector2Array([Vector2(c.x + r * 0.5, y), Vector2(c.x + r * 0.3, y - 5.0), Vector2(c.x + r * 0.3, y + 5.0)]), gold)
	elif m == "pick":
		# a hand-shaped cup closing on the shaft
		draw_arc(c + Vector2(-r * 0.05, r * 0.05), r * 0.3, PI * 0.5, PI * 1.5, 12, gold, 3.0)
