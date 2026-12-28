extends Control
## The Lucky Wheel page (Yahya, Dec 27). Open on Fridays, one civilization a Friday.
## Left: the grand prize (that civilization's wheel commander) in 3D. Middle: the
## wheel. Right: tickets and the chance of every prize (shown before any spin).
## The wheel is Yahya's Gemini parts (tools/wheel_art.py); the plates are still drawn in code.
## The page only draws and reports through `pick`; main.gd spins (Wheel.spin) and
## answers with land(i, text, grand).

signal pick(id: String)   # back, spin

const EV := "res://assets/art/events/"
const SET := "res://assets/art/settings/"
const STAGE := preload("res://scripts/lobby_stage.gd")
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#f6e3b4")
const DIM := Color("#cdb892")
const OUT := Color("#1a0d05")
const GOLD := Color("#f2cf7a")
const CENTRE := Vector2(1010, 580)
const RADIUS := 330.0
## the opening of frame.png as a share of its side (printed by tools/wheel_art.py)
const FRAME_OPEN := 0.7848

## open (bool), days (to the next Friday), civ, civ_name, hero (rig id or ""),
## hero_name, owned (bool), wedges [{id, name, icon, w}], odds [{name, pct}],
## tickets, gems, pay ("free" | "ticket" | "gems" | ""), gem_cost, dry, pity
var st := {}
var busy := false
var won := ""
var win: Control   # the win page while it is up
var _stage: Control
var _body: Control
var _wheel: Control
var _who: Control
var _btns := {}

class _Disc extends Control:
	## The wheel: equal wedges clockwise from the top, each with its prize picture.
	var wedges: Array = []
	var turn := 0.0
	var lit := -1
	var disc: Texture2D = load("res://assets/art/wheel/disc.png")
	func _draw() -> void:
		var n := wedges.size()
		if n == 0:
			return
		var r := size.x * 0.5
		var c := size * 0.5
		var step := TAU / n
		# Yahya's wooden disc turns; its first wedge sits under the pointer at turn 0
		draw_set_transform(c, turn, Vector2.ONE)
		draw_texture_rect(disc, Rect2(-r, -r, r * 2.0, r * 2.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i in n:
			var a0 := -PI * 0.5 - step * 0.5 + i * step + turn
			if i == lit:
				var pts := PackedVector2Array([c])
				for k in 17:
					var a := a0 + step * k / 16.0
					pts.append(c + Vector2(cos(a), sin(a)) * r * 0.9)
				draw_colored_polygon(pts, Color(1.0, 0.86, 0.45, 0.32))
			var mid := a0 + step * 0.5
			var tex: Texture2D = wedges[i].get("tex")
			if tex != null:
				var s := r * (0.4 if i == 0 else 0.34)
				draw_set_transform(c + Vector2(cos(mid), sin(mid)) * r * 0.6, mid + PI * 0.5, Vector2.ONE)
				draw_texture_rect(tex, Rect2(-s * 0.5, -s * 0.5, s, s), false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	static func wheel_fill(i: int) -> String:
		var fills := ["#b9801f", "#f1dfbd", "#a8261c", "#f1dfbd", "#1f6b4a", "#f1dfbd", "#274f8f", "#f1dfbd", "#7a3aa0"]
		return fills[i % fills.size()]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	# behind: the lobby scene of this Friday's civilization
	var bg := LobbyBg.new()
	bg.civ = String(st.get("civ", "arabia"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.02, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	# the grand prize stands at the left
	if String(st.get("hero", "")) != "":
		var s = STAGE.new()
		s.rig_id = String(st["hero"])
		s.feet_y = 0.97
		s.glow = false
		s.size = Vector2(560, 650)
		s.position = Vector2(40, 330)
		_who = s
		_stage.add_child(s)
	_wheel = _Disc.new()
	_wheel.size = Vector2(RADIUS, RADIUS) * 2.0
	_wheel.position = CENTRE - Vector2(RADIUS, RADIUS)
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_wheel)
	# over the disc: the ring with its gears (it stays still), the hub and the pointer
	var fs := RADIUS * 2.0 * 0.985 / FRAME_OPEN
	for part in [["frame", Rect2(CENTRE - Vector2(fs, fs) * 0.5, Vector2(fs, fs))],
			["hub", Rect2(CENTRE - Vector2(70, 70), Vector2(140, 140))],
			["pointer", Rect2(CENTRE.x - 30, CENTRE.y - RADIUS - 78, 60, 170)]]:
		var t := TextureRect.new()
		t.texture = load("res://assets/art/wheel/%s.png" % part[0])
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = part[1].position
		t.size = part[1].size
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(t)
	_build()
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

func refresh(state: Dictionary) -> void:
	st = state
	if is_inside_tree():
		_build()

## main.gd answers a spin: the wheel turns until wedge `i` is under the pointer.
## key + icon = which win film (scripts/wheel_win.gd) and stand-in picture; "" = no win page.
func land(i: int, text: String, grand: bool, key := "", icon := "", sound := true) -> void:
	busy = true
	won = ""
	_build()
	var n: int = maxi(1, _wheel.wedges.size())
	var step := TAU / n
	var from: float = fposmod(_wheel.turn, TAU)
	var to := TAU * 5.0 - i * step
	_wheel.turn = from
	_wheel.lit = -1
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_wheel.turn = v
		_wheel.queue_redraw(), from, to, 3.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		busy = false
		won = ("GRAND PRIZE! " if grand else "You won: ") + text
		_wheel.lit = i
		_wheel.queue_redraw()
		_build()
		if key != "":
			# a short look at the wedge under the pointer, then the win page over it all
			await get_tree().create_timer(0.7).timeout
			if not is_inside_tree():
				return
			var w = load("res://scripts/wheel_win.gd").new()
			w.key = key
			w.prize = text
			w.grand = grand
			w.icon = icon
			w.sound = sound
			win = w
			add_child(w))

# ---------------------------------------------------------------- parts
func _text(s: String, at: Vector2, w: float, px: int, col: Color, font := "bold", align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	if font == "head":
		l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres"))
	else:
		l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_%s.ttf" % font))
	var f: Font = l.get_theme_font("font")
	var size_px := px
	while size_px > 16 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > w:
		size_px -= 2
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(5, size_px / 5))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.5)
	l.position = at - (Vector2(0, l.size.y * 0.5) if align == HORIZONTAL_ALIGNMENT_LEFT else l.size * 0.5)
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		l.position = at - Vector2(w, l.size.y * 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(l)
	return l

func _pic(path: String, r: Rect2, keep := true) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(t)
	return t

func _flat(r: Rect2, fill: Color, edge: Color, radius := 18) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(p)

func _hit(id: String, r: Rect2, word: String) -> void:
	var b := Button.new()
	b.name = "Wh_" + id
	b.text = word
	b.position = r.position
	b.size = r.size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	var none := StyleBoxEmpty.new()
	for s in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.22)
	lit.set_corner_radius_all(20)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func():
		if busy and id != "back":
			return
		pick.emit(id))
	_btns[id] = b
	_body.add_child(b)

# ---------------------------------------------------------------- the page
func _build() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	# the wheel's pictures
	var ws := []
	for d in st.get("wedges", []):
		var e: Dictionary = d.duplicate()
		var ic := String(d.get("icon", ""))
		e["tex"] = load(ic) if ic != "" and ResourceLoader.exists(ic) else null
		ws.append(e)
	_wheel.wedges = ws
	_wheel.queue_redraw()

	var open := bool(st.get("open", false))
	_pic(SET + "back.png", Rect2(28, 22, 160, 160))
	_hit("back", Rect2(28, 22, 160, 160), "Back")
	_text("LUCKY WHEEL", Vector2(1010, 62), 760, 70, GOLD, "head")
	var days := int(st.get("days", 0))
	var sub := "Friday of %s: everyone may spin today" % String(st.get("civ_name", ""))
	if not open:
		sub = "Opens on Friday (in %d day%s) for %s" % [days, "" if days == 1 else "s", String(st.get("civ_name", ""))]
	_text(sub, Vector2(1010, 124), 900, 32, CREAM, "medium")

	# the grand prize
	if String(st.get("hero", "")) != "":
		_flat(Rect2(70, 214, 500, 108), Color(0.1, 0.06, 0.03, 0.82), Color("#d9a441"))
		_text("GRAND PRIZE", Vector2(320, 244), 440, 28, DIM)
		_text(String(st.get("hero_name", "")).to_upper(), Vector2(320, 288), 440, 46, GOLD, "head")
		_text("You own him: winning again gives shards" if bool(st.get("owned", false)) else "Won only on this wheel", Vector2(320, 1010), 520, 28, CREAM, "medium")

	# the right side: what you hold, then every prize with its chance
	var px := 1470.0
	_flat(Rect2(px, 214, 470, 96), Color(0.1, 0.06, 0.03, 0.82), Color("#8a6534"))
	_pic(EV + "coin_on.png", Rect2(px + 22, 226, 72, 72))
	var tks := "%d ticket%s" % [int(st.get("tickets", 0)), "" if int(st.get("tickets", 0)) == 1 else "s"]
	CountUp.put(_text(tks, Vector2(px + 108, 262), 170, 34, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT), tks, "wheel_tickets")
	_pic("res://assets/icons/gem_currency.png", Rect2(px + 290, 234, 56, 56))
	CountUp.put(_text(str(int(st.get("gems", 0))), Vector2(px + 356, 262), 100, 34, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT), str(int(st.get("gems", 0))), "gems")
	var odds: Array = st.get("odds", [])
	var oy := 336.0
	var step := minf(62.0, (1100.0 - oy - 150.0) / maxf(1.0, odds.size()))
	var oh := step * odds.size() + 150.0
	_flat(Rect2(px, oy, 470, oh), Color(0.1, 0.06, 0.03, 0.82), Color("#8a6534"))
	_text("PRIZES AND CHANCES", Vector2(px + 235, oy + 36), 420, 30, GOLD, "head")
	for i in odds.size():
		var y := oy + 92.0 + i * step
		if ResourceLoader.exists(String(odds[i].get("icon", ""))):
			_pic(String(odds[i]["icon"]), Rect2(px + 14, y - 27, 54, 54))
		_text(String(odds[i]["name"]), Vector2(px + 72, y), 270, 28, CREAM, "medium", HORIZONTAL_ALIGNMENT_LEFT)
		var pct := float(odds[i]["pct"])
		_text(("%d%%" % int(pct)) if is_equal_approx(pct, roundf(pct)) else ("%.1f%%" % pct), Vector2(px + 446, y), 100, 28, GOLD, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	var left := maxi(0, int(st.get("pity", 60)) - int(st.get("dry", 0)))
	_text("Grand prize sure within %d spins" % left, Vector2(px + 235, oy + oh - 34), 430, 24, DIM, "medium")

	# under the wheel: the spin button, or why it is shut
	var br := Rect2(CENTRE.x - 250, 1010, 500, 100)
	var pay := String(st.get("pay", ""))
	var word := "SPIN"
	var can := open and pay != "" and not busy
	match pay:
		"free": word = "FREE SPIN"
		"ticket": word = "SPIN  (1 ticket)"
		"gems": word = "SPIN  (%d gems)" % int(st.get("gem_cost", 30))
	if not open:
		word = "OPENS ON FRIDAY"
	elif pay == "":
		word = "NO TICKETS LEFT"
	var plate := _pic("res://assets/art/buttons/" + ("main.png" if can else "main_off.png"), br, false)
	if busy:
		plate.modulate = Color(1, 1, 1, 0.6)
	_text(word, br.get_center() + Vector2(0, -2), 400, 44 if word.length() < 12 else 34, Color.WHITE if can else DIM, "head")
	if can:
		_hit("spin", br, "Spin")
	if won != "":
		# under the hub, so the winning wedge at the top stays in view
		_flat(Rect2(CENTRE.x - 330, CENTRE.y + 96, 660, 104), Color(0.08, 0.05, 0.02, 0.92), Color("#f2cf7a"), 24)
		_text(won, CENTRE + Vector2(0, 146), 600, 40, GOLD, "head")
	if open:
		_text("Win battles for tickets: up to 5 a day", Vector2(320, 1056), 520, 26, DIM, "medium")

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
