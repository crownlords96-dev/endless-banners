extends Control
## Battle Pass page (Yahya, Dec 29). Rules and prizes: scripts/battle_pass.gd.
## Left: the season's commander. Right: the level bar, then the two rows of prizes
## (free above, paid below) that slide sideways, or the missions.
## The frames are STAND-INS (event and settings art) until Yahya's Gemini parts arrive.
## The page only draws; main.gd listens to `pick`:
## back | buy | level | all | tab:prizes | tab:missions | take:<level>:<0 free, 1 paid>

signal pick(id: String)

const EV := "res://assets/art/events/"
const SET := "res://assets/art/settings/"
const STAGE := preload("res://scripts/lobby_stage.gd")
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#fbe9c4")
const DIM := Color("#cdbf9f")
const OUT := Color("#2a1608")
const GOLD := Color("#f2c14e")
const DARK := Color(0.1, 0.06, 0.03, 0.85)
const X0 := 610.0          # the right side starts here
const W0 := 1350.0
const CARD := Vector2(170, 214)
const STEP := 184.0

var tab := "prizes"
var note := ""             # one line under the buttons ("Not enough gems")
var _stage: Control
var _body: Control
var _scroll: ScrollContainer
var _at := -1              # where the rows were scrolled to, kept over a redraw
var _btns := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var s := BattlePass.season()
	var bg := LobbyBg.new()
	bg.civ = String(s.get("civ", "arabia"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.02, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var who = STAGE.new()
	# Saladin stands in until the season's commander has his own body
	who.rig_id = String(s.get("hero", "")) if BattlePass.ready_hero(s) else "foe_saladin"
	who.feet_y = 0.97
	who.glow = false
	who.size = Vector2(540, 660)
	who.position = Vector2(35, 230)
	_stage.add_child(who)
	resized.connect(_fit)
	_fit()
	refresh()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

func refresh() -> void:
	if is_instance_valid(_scroll) and _scroll.has_meta("set"):
		_at = _scroll.scroll_horizontal
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_scroll = null
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	_build()

# ---------------------------------------------------------------- pieces

func _text(on: Control, s: String, at: Vector2, w: float, px: int, col: Color, font := "bold", align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres" if font == "head" else "res://assets/fonts/alegreya_sans_%s.ttf" % font))
	var f: Font = l.get_theme_font("font")
	while px > 13 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 6:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(5, px / 5))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(w, px * 1.5)
	var dx := {HORIZONTAL_ALIGNMENT_LEFT: 0.0, HORIZONTAL_ALIGNMENT_RIGHT: w}.get(align, w * 0.5) as float
	l.position = at - Vector2(dx, l.size.y * 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(l)
	return l

func _pic(on: Control, path: String, r: Rect2, keep := true) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(t)
	return t

func _flat(on: Control, r: Rect2, fill: Color, edge: Color, radius := 18, line := 3) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(line)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(p)

func _hit(on: Control, id: String, r: Rect2) -> void:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag that starts on a card still slides the row
	for s in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.22)
	lit.set_corner_radius_all(18)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func(): pick.emit(id))
	_btns[id] = b
	on.add_child(b)

func _plate(id: String, word: String, r: Rect2, on_: bool, px := 34) -> void:
	_pic(_body, EV + ("tab_on.png" if on_ else "tab_off.png"), r, false)
	_text(_body, word, r.get_center() - Vector2(0, 2), r.size.x * 0.8, px, Color.WHITE if on_ else DIM, "head")
	_hit(_body, id, r)

# ---------------------------------------------------------------- the page

func _build() -> void:
	var s := BattlePass.season()
	_pic(_body, SET + "back.png", Rect2(28, 22, 160, 160))
	_hit(_body, "back", Rect2(28, 22, 160, 160))
	_text(_body, "BATTLE PASS", Vector2(1000, 60), 760, 68, GOLD, "head")
	var left := BattlePass.days_left()
	_text(_body, "Season %d: %s   |   %d day%s left" % [int(s.get("id", 1)), String(s.get("n", "")), left, "" if left == 1 else "s"],
		Vector2(1000, 122), 1000, 32, CREAM, "medium")
	_pic(_body, "res://assets/icons/gem_currency.png", Rect2(1740, 34, 60, 60))
	CountUp.put(_text(_body, str(Store.gems()), Vector2(1812, 64), 160, 38, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT), str(Store.gems()), "gems")

	# the commander's name plate and the pass itself
	var paid := BattlePass.paid()
	_flat(_body, Rect2(55, 905, 500, 90), DARK, Color("#d9a441"))
	_text(_body, String(s.get("hero_name", "")).to_upper(), Vector2(305, 934), 440, 42, GOLD, "head")
	_text(_body, "He fights for you" if paid else "Joins you when you buy the pass", Vector2(305, 973), 460, 26, CREAM, "medium")
	if paid:
		if BattlePass.level() < BattlePass.LEVELS:
			_plate("level", "BUY LEVEL  (%d gems)" % BattlePass.LEVEL_COST, Rect2(55, 1008, 500, 96), Store.gems() >= BattlePass.LEVEL_COST, 32)
	else:
		_plate("buy", "BUY PASS  (%d gems)" % BattlePass.COST, Rect2(55, 1008, 500, 96), true, 34)

	# level and points
	_flat(_body, Rect2(X0, 176, W0, 96), DARK, Color("#8a6534"))
	_text(_body, "LEVEL %d" % BattlePass.level(), Vector2(X0 + 26, 224), 240, 44, GOLD, "head", HORIZONTAL_ALIGNMENT_LEFT)
	var bar := Rect2(X0 + 290, 204, 760, 40)
	_flat(_body, bar, Color(0, 0, 0, 0.6), Color("#8a6534"), 20)
	var share := float(BattlePass.in_level()) / BattlePass.LEVEL_PTS
	if share > 0.0:
		_flat(_body, Rect2(bar.position, Vector2(maxf(40.0, bar.size.x * share), 40)), Color("#e0a030"), Color("#ffe39a"), 20)
	var top := BattlePass.level() >= BattlePass.LEVELS
	_text(_body, "Every level reached" if top else "%d / %d points" % [BattlePass.in_level(), BattlePass.LEVEL_PTS], bar.get_center(), 500, 28, Color.WHITE)
	_text(_body, "of %d" % BattlePass.LEVELS, Vector2(X0 + W0 - 26, 224), 200, 34, DIM, "bold", HORIZONTAL_ALIGNMENT_RIGHT)

	if tab == "prizes":
		_prizes(paid)
	else:
		_missions()

	_plate("tab:prizes", "PRIZES", Rect2(X0, 1008, 330, 96), tab == "prizes")
	_plate("tab:missions", "MISSIONS", Rect2(X0 + 350, 1008, 330, 96), tab == "missions")
	var n := BattlePass.waiting().size()
	if n > 0:
		_plate("all", "CLAIM ALL  (%d)" % n, Rect2(X0 + W0 - 430, 1008, 430, 96), true)
	if note != "":
		_flat(_body, Rect2(X0 + 700, 944, 650, 56), Color(0.35, 0.05, 0.03, 0.92), Color("#e0574a"), 14)
		_text(_body, note, Vector2(X0 + 1025, 971), 620, 28, CREAM, "medium")

func _new_scroll(r: Rect2, sideways: bool) -> Control:
	_scroll = ScrollContainer.new()
	_scroll.position = r.position
	_scroll.size = r.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if sideways else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if sideways else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.add_child(_scroll)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(c)
	return c

func _prizes(paid: bool) -> void:
	_flat(_body, Rect2(X0, 290, W0, 700), DARK, Color("#8a6534"))
	_text(_body, "FREE", Vector2(X0 + 60, 452), 100, 34, CREAM, "head")
	_text(_body, "PASS", Vector2(X0 + 60, 770), 100, 34, GOLD, "head")
	if not paid:
		_pic(_body, SET + "icon_key.png", Rect2(X0 + 34, 800, 52, 52))
	var c := _new_scroll(Rect2(X0 + 120, 306, W0 - 134, 668), true)
	c.custom_minimum_size = Vector2(STEP * BattlePass.LEVELS + 10, 668)
	for lv in range(1, BattlePass.LEVELS + 1):
		var x := (lv - 1) * STEP + 6.0
		var got := lv <= BattlePass.level()
		_card(c, lv, false, Rect2(Vector2(x, 34), CARD), got, paid)
		_flat(c, Rect2(x - 8, 313, STEP, 8), Color("#e0a030") if got else Color("#4a3a24"), Color(0, 0, 0, 0), 0, 0)
		_flat(c, Rect2(x + CARD.x * 0.5 - 36, 286, 72, 62), Color("#8a4a10") if got else Color("#2c2216"), GOLD if got else Color("#6a5534"), 31)
		_text(c, str(lv), Vector2(x + CARD.x * 0.5, 316), 66, 34, Color.WHITE if got else DIM)
		_card(c, lv, true, Rect2(Vector2(x, 386), CARD), got, paid)
	# the player's level stands in the middle, unless he has already moved the rows
	var to := _at if _at >= 0 else int(maxf(0.0, (BattlePass.level() - 1) * STEP - 460.0))
	_set_scroll.call_deferred(to)

func _set_scroll(to: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll) and tab == "prizes":
		_scroll.scroll_horizontal = to
		_scroll.set_meta("set", true)

func _card(on: Control, lv: int, gold_row: bool, r: Rect2, got: bool, paid: bool) -> void:
	var s := BattlePass.season()
	var p := BattlePass.prize(lv, gold_row, s)
	if p.is_empty():
		return
	var can := BattlePass.can_take(lv, gold_row)
	var done := BattlePass.taken(lv, gold_row)
	var big := gold_row and (lv == 1 or lv % 10 == 0)
	var edge := Color("#ffe39a") if can else (Color("#c9862a") if big else Color("#6a5534"))
	_flat(on, r, Color("#5a2412") if big else (Color("#3a2410") if gold_row else Color("#26303a")), edge, 16, 5 if can else 3)
	var ic := BattlePass.icon(p)
	var path := String(ic[0])
	if p.has("hero") or p.has("stickers"):
		path = "res://assets/art/tavern/head_%s.png" % String(s["stickers"])
	elif p.has("frame"):
		path = SET + "icon_shield.png"
	elif p.has("effect"):
		path = "res://assets/art/wheel/icon_effect.png"
	if path == "" or not ResourceLoader.exists(path):
		path = EV + "badge_star.png"
	_pic(on, path, Rect2(r.position + Vector2(35, 20), Vector2(100, 100)))
	var line := BattlePass.text(p, s)
	# two short lines at most: the first thing, and what comes with it
	var parts := line.split(", ")
	var cut := parts[0].rfind(" x")
	_text(on, parts[0].substr(0, cut) if cut > 0 else parts[0], r.position + Vector2(r.size.x * 0.5, 142), r.size.x - 8, 26, CREAM)
	if cut > 0:
		_text(on, parts[0].substr(cut + 1), r.position + Vector2(r.size.x * 0.5, 166), r.size.x - 8, 23, GOLD)
	elif parts.size() > 1:
		_text(on, "+ " + (parts[1] if parts.size() == 2 else "%d more" % (parts.size() - 1)), r.position + Vector2(r.size.x * 0.5, 168), r.size.x - 8, 21, DIM, "medium")
	if done:
		_flat(on, r, Color(0, 0, 0, 0.55), Color("#4c7a3a"), 16)
		_text(on, "TAKEN", r.get_center(), r.size.x - 10, 32, Color("#a8e08a"), "head")
	elif can:
		_text(on, "CLAIM", r.position + Vector2(r.size.x * 0.5, 194), r.size.x - 10, 27, GOLD, "head")
		_hit(on, "take:%d:%d" % [lv, 1 if gold_row else 0], r)
	elif not got:
		_text(on, "Level %d" % lv, r.position + Vector2(r.size.x * 0.5, 194), r.size.x - 10, 22, DIM, "medium")
	elif gold_row and not paid:
		_text(on, "Pass only", r.position + Vector2(r.size.x * 0.5, 194), r.size.x - 10, 22, GOLD, "medium")

func _missions() -> void:
	_flat(_body, Rect2(X0, 290, W0, 700), DARK, Color("#8a6534"))
	var c := _new_scroll(Rect2(X0 + 14, 304, W0 - 28, 672), false)
	var w := W0 - 28.0
	var y := 0.0
	var groups := [["TODAY", BattlePass.daily_list()]]
	# the newest week first
	for i in range(BattlePass.weeks_open() - 1, -1, -1):
		groups.append(["WEEK %d" % (i + 1), BattlePass.week_list(i)])
	groups.append(["WHOLE SEASON", BattlePass.season_list()])
	for g in groups:
		var fin := (g[1] as Array).filter(func(m): return int(m["have"]) >= int(m["need"])).size()
		_text(c, "%s   %d / %d" % [g[0], fin, g[1].size()], Vector2(20, y + 32), 700, 34, GOLD, "head", HORIZONTAL_ALIGNMENT_LEFT)
		y += 64.0
		for i in g[1].size():
			var m: Dictionary = g[1][i]
			var x := 0.0 if i % 2 == 0 else w * 0.5 + 6.0
			_mission(c, m, Rect2(x + 4, y, w * 0.5 - 14, 92))
			if i % 2 == 1 or i == g[1].size() - 1:
				y += 102.0
		y += 14.0
	if BattlePass.weeks_open() < BattlePass.WEEKS.size():
		_text(c, "Week %d opens in %d days. Old weeks stay open until the season ends." % [BattlePass.weeks_open() + 1, 7 - BattlePass.day() % 7],
			Vector2(w * 0.5, y + 20), w - 40, 26, DIM, "medium")
		y += 50.0
	c.custom_minimum_size = Vector2(w, y)

func _mission(on: Control, m: Dictionary, r: Rect2) -> void:
	var done := int(m["have"]) >= int(m["need"])
	_flat(on, r, Color("#24361e") if done else Color("#2c2216"), Color("#6aa04a") if done else Color("#6a5534"), 14)
	_text(on, String(m["t"]), r.position + Vector2(18, 28), r.size.x - 150, 28, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	_text(on, "+%d" % int(m["pts"]), r.position + Vector2(r.size.x - 16, 28), 100, 32, GOLD, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	var b := Rect2(r.position + Vector2(18, 56), Vector2(r.size.x - 190, 20))
	_flat(on, b, Color(0, 0, 0, 0.6), Color("#6a5534"), 10, 2)
	var k := float(m["have"]) / maxf(1.0, float(m["need"]))
	if k > 0.0:
		_flat(on, Rect2(b.position, Vector2(maxf(20.0, b.size.x * k), 20)), Color("#7ab84a") if done else Color("#e0a030"), Color(0, 0, 0, 0), 10, 0)
	_text(on, "Done" if done else "%d / %d" % [int(m["have"]), int(m["need"])], r.position + Vector2(r.size.x - 16, 66), 150, 26, Color("#a8e08a") if done else DIM, "medium", HORIZONTAL_ALIGNMENT_RIGHT)

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
