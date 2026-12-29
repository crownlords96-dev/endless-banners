extends Control
## Battle Pass page, built like Yahya's Gemini page (Dec 29). Rules and prizes:
## scripts/battle_pass.gd. The pieces are cut from his picture by tools/pass_art.py.
## Prizes: the season's commander over a row of cards that slides sideways (the paid prize
## above, the free one below). Missions: today, the weeks, the whole season, the finished.
## The page only draws; main.gd listens to `pick`:
## back | buy | level | all | tab:prizes | tab:missions | list:<name> | week:<0..8>
## take:<level>:<0 free, 1 paid> | info:<level>:<0/1>

signal pick(id: String)

const ART := "res://assets/art/pass/"
const SIZE := Vector2(2000, 1125)
const K := 1.288           # pixels of the pieces per stage point
const CREAM := Color("#fbe9c4")
const DIM := Color("#cdbf9f")
const OUT := Color("#2a1608")
const GOLD := Color("#f2c14e")
const INK := Color("#4a2a10")
const CARD := Vector2(205, 300)
const STEP := 238.0
const ROW_Y := 643.0       # top of the cards
const FX_ROWS := {"press": 0, "claim": 1, "buy": 2, "done": 3}
const LISTS := [["today", "Today", "res://assets/art/wheel/icon_shards.png"], ["week", "Week", "res://assets/icons/quests.png"],
	["season", "Season", "res://assets/art/wheel/icon_grand.png"], ["finished", "Finished", ART + "check.png"]]

var tab := "prizes"
var list := "week"
var week := -1             # -1 = the newest open week
var note := ""             # one line over the wooden bar ("Not enough gems")
var _bg: TextureRect
var _dark: ColorRect
var _wood: TextureRect
var _stage: Control
var _body: Control
var _fx: Control
var _scroll: ScrollContainer
var _at := -1              # where the row was scrolled to, kept over a redraw
var _btns := {}
var _plates := {}
var _hot := Vector2(1000, 560)   # middle of the last pressed button, on the stage

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_bg = _pic(self, ART + "bg.jpg", Rect2(Vector2.ZERO, SIZE), false)
	_dark = ColorRect.new()
	_dark.color = Color(0.13, 0.07, 0.03, 0.0)
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	_wood = _pic(self, ART + "wood.png", Rect2(0, 1014, 2000, 111), false)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_fx = Control.new()
	_fx.size = SIZE
	_fx.z_index = 5
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fx)
	resized.connect(_fit)
	_fit()
	refresh()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5
	# the picture fills the screen from its top, so the commander's head is never cut
	var big := maxf(size.x / SIZE.x, size.y / SIZE.y)
	_bg.size = SIZE * big
	_bg.position = Vector2((size.x - _bg.size.x) * 0.5, 0)
	_wood.position = Vector2(0, _stage.position.y + 1014 * k)
	_wood.size = Vector2(size.x, size.y - _wood.position.y)

func refresh() -> void:
	if is_instance_valid(_scroll) and _scroll.has_meta("set"):
		_at = _scroll.scroll_horizontal
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_plates = {}
	_scroll = null
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)
	_stage.move_child(_fx, -1)
	_dark.color.a = 0.0 if tab == "prizes" else 0.78
	_build()

# ---------------------------------------------------------------- pieces

static var _fonts := {}

## The game's face with figures of one height, like the numbers in his picture.
static func _font(n: String) -> Font:
	if not _fonts.has(n):
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/alegreya_sans_%s.ttf" % n)
		v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
		_fonts[n] = v
	return _fonts[n]

func _text(on: Control, s: String, at: Vector2, w: float, px: int, col: Color, font := "bold", align := HORIZONTAL_ALIGNMENT_CENTER, line := -1) -> Label:
	var l := Label.new()
	l.text = s
	var f := _font(font)
	l.add_theme_font_override("font", f)
	while px > 13 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 6:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if line != 0:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", line if line > 0 else maxi(5, px / 5))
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

## A piece at the size it has in his picture.
func _own(on: Control, file: String, at: Vector2) -> TextureRect:
	return _pic(on, ART + file, Rect2(at, load(ART + file).get_size() / K), false)

func _flat(on: Control, r: Rect2, fill: Color, edge: Color, radius := 18, line := 3) -> Panel:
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
	return p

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
	lit.set_corner_radius_all(14)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func():
		_hot = _stage.get_global_transform().affine_inverse() * (b.get_global_transform() * (b.size * 0.5))
		pick.emit(id))
	_btns[id] = b
	on.add_child(b)

## A whole button in one piece, so it can move as one (kick).
func _plate(id: String, file: String, r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(c)
	_pic(c, ART + file, Rect2(Vector2.ZERO, r.size), false)
	_plates[id] = c
	return c

func _gold_button(id: String, word: String, r: Rect2, on_: bool, gems := 0) -> void:
	var c := _plate(id, "btn.png", r)
	if not on_:
		c.modulate = Color(0.72, 0.68, 0.66)
	var px := int(r.size.y * 0.5)
	if gems <= 0:
		_text(c, word, r.size * Vector2(0.5, 0.48), r.size.x - 50, px, INK, "bold", HORIZONTAL_ALIGNMENT_CENTER, 0)
	else:
		var f := _font("bold")
		var a := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var b := f.get_string_size(str(gems), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var g := px * 1.05
		var x := (r.size.x - a - b - g - 28) * 0.5
		var y := r.size.y * 0.48
		_text(c, word, Vector2(x, y), a + 8, px, INK, "bold", HORIZONTAL_ALIGNMENT_LEFT, 0)
		_pic(c, "res://assets/icons/gem_currency.png", Rect2(x + a + 14, y - g * 0.5, g, g))
		_text(c, str(gems), Vector2(x + a + g + 28, y), b + 8, px, INK, "bold", HORIZONTAL_ALIGNMENT_LEFT, 0)
	_hit(c, id, Rect2(Vector2.ZERO, r.size))

func _tab(id: String, word: String, x: float) -> void:
	var on_ := id == "tab:" + tab
	var c := _plate(id, "tab_on.png" if on_ else "tab_off.png", Rect2(x, 1014, 292, 101 if on_ else 92))
	_text(c, word, Vector2(146, 44), 220, 40, CREAM if on_ else Color("#d2a964"), "bold")
	_hit(c, id, Rect2(0, 0, 292, 100))

# ---------------------------------------------------------------- effects

## Yahya's button effects (fx.png, light on black): press, claim, buy, done.
func fx(kind: String, at := Vector2.INF, w := 420.0) -> void:
	if at == Vector2.INF:
		at = _hot
	var t := TextureRect.new()
	var cell := 256.0
	var frames := []
	for i in 4:
		var a := AtlasTexture.new()
		a.atlas = load(ART + "fx.png")
		a.region = Rect2(i * cell, int(FX_ROWS[kind]) * cell, cell, cell)
		frames.append(a)
	t.texture = frames[0]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(w, w)
	t.pivot_offset = t.size * 0.5
	t.position = at - t.size * 0.5
	t.scale = Vector2(0.7, 0.7)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	t.material = m
	_fx.add_child(t)
	var tw := t.create_tween()
	tw.tween_property(t, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func(): t.texture = frames[1]).set_delay(0.07)
	tw.tween_interval(0.08)
	tw.tween_callback(func(): t.texture = frames[2])
	tw.tween_property(t, "scale", Vector2(1.12, 1.12), 0.14)
	tw.tween_callback(func(): t.texture = frames[3])
	tw.tween_property(t, "scale", Vector2(1.2, 1.2), 0.16)
	tw.parallel().tween_property(t, "modulate:a", 0.0, 0.16)
	tw.tween_callback(t.queue_free)

## The whole button dips and pops (the game's buy motion).
func kick(id: String) -> void:
	if _plates.has(id):
		BuyFx.kick.call_deferred(_plates[id])

# ---------------------------------------------------------------- the page

func _build() -> void:
	var s := BattlePass.season()
	_own(_body, "back.png", Vector2(47, 43))
	_hit(_body, "back", Rect2(35, 30, 125, 125))
	var head := "BATTLE PASS" if tab == "prizes" else "MISSIONS"
	_text(_body, head, Vector2(170, 76), 460, 80, GOLD, "bold", HORIZONTAL_ALIGNMENT_LEFT, 12)
	_text(_body, "SEASON %d: %s" % [int(s.get("id", 1)), String(s.get("n", "")).to_upper()], Vector2(170, 128), 620, 34, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	var left := BattlePass.days_left()
	_own(_body, "ribbon.png", Vector2(638, 50))
	_text(_body, "LAST DAY" if left == 1 else "%d DAYS LEFT" % left, Vector2(744, 75), 190, 32, CREAM, "bold")
	_own(_body, "gems.png", Vector2(1736, 45))
	CountUp.put(_text(_body, str(Store.gems()), Vector2(1862, 83), 130, 40, CREAM, "bold"), str(Store.gems()), "gems")
	if tab == "prizes":
		_prizes(s)
	else:
		_missions()
	_tab("tab:prizes", "PRIZES", 67)
	_tab("tab:missions", "MISSIONS", 375)
	var n := BattlePass.waiting().size()
	if n > 0:
		var r := Rect2(1560, 1036, 372, 78)
		_glow(_body, r.grow(-3), 12)
		_gold_button("all", "CLAIM ALL (%d)" % n, r, true)
	if note != "":
		_flat(_body, Rect2(720, 1036, 780, 74), Color(0.35, 0.05, 0.03, 0.94), Color("#e0574a"), 12)
		_text(_body, note, Vector2(1110, 1072), 740, 34, CREAM, "bold")

## A golden light that breathes around something that waits for a press.
func _glow(on: Control, r: Rect2, radius := 10) -> void:
	var p := _flat(on, r, Color(0, 0, 0, 0), Color("#ffe28a"), radius, 4)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.draw_center = false
	sb.shadow_color = Color(1.0, 0.78, 0.25, 0.55)
	sb.shadow_size = 16
	var tw := p.create_tween().set_loops()
	tw.tween_property(p, "modulate:a", 0.45, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(p, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)

func _level_bar(at: Vector2) -> void:
	var top := BattlePass.level() >= BattlePass.LEVELS
	var share := float(BattlePass.in_level()) / BattlePass.LEVEL_PTS
	var long := load(ART + "bar.png").get_size().x / K as float
	_own(_body, "bar.png", at + Vector2(80, 51))
	if share > 0.0:
		# the light keeps its tip: the strip is held at its right end and cut at the left
		var c := Control.new()
		c.clip_contents = true
		c.position = at + Vector2(86, 58)
		c.size = Vector2(maxf(34.0, (long - 14.0) * share), 27)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(c)
		var f := load(ART + "bar_fill.png").get_size() / K as Vector2
		_pic(c, ART + "bar_fill.png", Rect2(Vector2(c.size.x - f.x, 0), Vector2(f.x, 27)), false)
	_own(_body, "shield.png", at)
	_text(_body, "LEVEL", at + Vector2(50, 33), 82, 26, CREAM, "bold")
	_text(_body, str(BattlePass.level()), at + Vector2(50, 66), 82, 50, CREAM)
	_text(_body, "EVERY LEVEL REACHED" if top else "%d / %d" % [BattlePass.in_level(), BattlePass.LEVEL_PTS],
		at + Vector2(112, 28), 380, 34, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT)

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

func _prizes(s: Dictionary) -> void:
	var paid := BattlePass.paid()
	_text(_body, String(s.get("hero_name", "")).to_upper(), Vector2(75, 254), 420, 76, GOLD, "bold", HORIZONTAL_ALIGNMENT_LEFT, 12)
	_own(_body, "ribbon_paper.png", Vector2(70, 295))
	_text(_body, "FIGHTS FOR YOU" if paid else "SEASON COMMANDER", Vector2(231, 315), 280, 30, INK, "bold", HORIZONTAL_ALIGNMENT_CENTER, 0)
	_level_bar(Vector2(71, 356))
	var br := Rect2(73, 495, 408, 87)
	if not paid:
		_gold_button("buy", "BUY PASS", br, true, BattlePass.COST)
	elif BattlePass.level() < BattlePass.LEVELS:
		_gold_button("level", "BUY LEVEL", br, Store.gems() >= BattlePass.LEVEL_COST, BattlePass.LEVEL_COST)
	# a shade under the row: the cards slide over it
	var g := Gradient.new()
	g.set_color(0, Color(0.10, 0.05, 0.02, 0.0))
	g.set_color(1, Color(0.10, 0.05, 0.02, 0.82))
	g.add_point(0.12, Color(0.10, 0.05, 0.02, 0.66))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	var sh := TextureRect.new()
	sh.texture = gt
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.position = Vector2(-600, 600)
	sh.size = Vector2(3200, 414)
	_body.add_child(sh)
	var side := maxf(0.0, _stage.position.x / _stage.scale.x)   # wide phones: the row reaches both edges
	var c := _new_scroll(Rect2(-side, ROW_Y - 25, 2000 + side * 2, 390), true)
	c.custom_minimum_size = Vector2(75 * 2 + STEP * BattlePass.LEVELS - 33, 390)
	for lv in range(1, BattlePass.LEVELS + 1):
		_card(c, lv, Vector2(75 + (lv - 1) * STEP, 25), s, paid)
	# the player's level stands near the middle, unless he has already moved the row
	var to := _at if _at >= 0 else int(maxf(0.0, (BattlePass.level() - 4) * STEP))
	_set_scroll.call_deferred(to)

func _set_scroll(to: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll) and tab == "prizes":
		_scroll.scroll_horizontal = to
		_scroll.set_meta("set", true)

func _card(on: Control, lv: int, at: Vector2, s: Dictionary, paid: bool) -> void:
	var got := lv <= BattlePass.level()
	var free := BattlePass.prize(lv, false, s)
	_pic(on, ART + ("card_on" if got else "card_off") + ("" if free.is_empty() else "_free") + ".png", Rect2(at, CARD), false)
	_half(on, lv, true, Rect2(at + Vector2(14, 18), Vector2(176, 132)), s, got, paid)
	if not free.is_empty():
		_half(on, lv, false, Rect2(at + Vector2(16, 158), Vector2(174, 128)), s, got, paid)
	_text(on, str(lv), at + Vector2(102, 333), 120, 50, GOLD if got else Color("#a08a66"))

func _half(on: Control, lv: int, gold_row: bool, r: Rect2, s: Dictionary, got: bool, paid: bool) -> void:
	var p := BattlePass.prize(lv, gold_row, s)
	var can := BattlePass.can_take(lv, gold_row)
	var done := BattlePass.taken(lv, gold_row)
	if can:
		_glow(on, r)
	var all := _things(p, s)
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.modulate = Color.WHITE if got else Color(0.84, 0.82, 0.8)
	on.add_child(c)
	var hero := p.has("hero")
	_pic(c, all[0][0], Rect2(37, 20, 102, 100) if hero else Rect2(40, 22 if gold_row else 24, 96, 92))
	if String(all[0][1]) != "":
		_text(c, all[0][1], Vector2(r.size.x - 8, r.size.y - 24), 150, 36, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_RIGHT, 9)
	# what comes with it, small, down the left side
	for i in range(1, all.size()):
		var y := r.size.y - 26 - (i - 1) * 36
		_pic(c, all[i][0], Rect2(4, y - 16, 34, 34))
	if done:
		_pic(on, ART + "check.png", Rect2(r.position + Vector2(r.size.x - 50, 0), Vector2(48, 46)))
		if not hero:
			c.modulate = Color(0.62, 0.6, 0.58)
	elif gold_row and not paid:
		_pic(on, ART + "lock.png", Rect2(r.position + Vector2(r.size.x - 34, 0), Vector2(33, 41)))
	_hit(on, "%s:%d:%d" % ["take" if can else "info", lv, 1 if gold_row else 0], r)

## Every part of a prize: [picture, count].
func _things(p: Dictionary, s: Dictionary) -> Array:
	var out := []
	if p.has("hero"):
		out.append([ART + "hero_%d.png" % int(s["id"]), ""])
	if p.has("effect"):
		out.append(["res://assets/art/wheel/icon_effect.png", ""])
	if p.has("stickers"):
		var h := "res://assets/art/tavern/head_%s.png" % String(s["stickers"])
		out.append([h if ResourceLoader.exists(h) else ART + "hero_%d.png" % int(s["id"]), "x6"])
	if p.has("frame"):
		out.append(["res://assets/art/settings/icon_shield.png", ""])
	for one in ["items", "keys", "gems", "gold"]:
		if p.has(one):
			var ic := BattlePass.icon({one: p[one]})
			out.append([ic[0], _comma(String(ic[1]))])
	for o in out:
		if String(o[0]) == "" or not ResourceLoader.exists(o[0]):
			o[0] = "res://assets/art/events/badge_star.png"
	return out

func _comma(t: String) -> String:
	return t.insert(t.length() - 3, ",") if t.is_valid_int() and t.length() > 3 else t

# ---------------------------------------------------------------- missions

func _missions() -> void:
	_level_bar(Vector2(1180, 34))
	for i in LISTS.size():
		var r := Rect2(75, 196 + i * 196, 210, 180)
		var on_: bool = LISTS[i][0] == list
		if on_:
			_glow(_body, r, 14)
		_flat(_body, r, Color("#6d4420") if on_ else Color("#3a2413"), GOLD if on_ else Color("#8a6534"), 14, 4)
		_pic(_body, String(LISTS[i][2]),
			Rect2(r.position + Vector2(57, 20), Vector2(96, 90)))
		_text(_body, LISTS[i][1], r.position + Vector2(105, 142), 200, 36, GOLD if on_ else DIM)
		_hit(_body, "list:" + LISTS[i][0], r)
	var open := BattlePass.weeks_open()
	var now := week if week >= 0 else open - 1
	var rows := []
	var y := 196.0
	match list:
		"today": rows = BattlePass.daily_list()
		"season": rows = BattlePass.season_list()
		"finished":
			var lists := [BattlePass.daily_list(), BattlePass.season_list()]
			for w in open:
				lists.append(BattlePass.week_list(w))
			for l in lists:
				rows.append_array((l as Array).filter(func(m): return int(m["have"]) >= int(m["need"])))
		_:
			rows = BattlePass.week_list(now)
			_text(_body, "WEEK", Vector2(320, 236), 140, 42, GOLD, "bold", HORIZONTAL_ALIGNMENT_LEFT)
			for w in BattlePass.WEEKS.size():
				var r := Rect2(450 + w * 165, 200, 150, 72)
				var shut: bool = w >= open
				_flat(_body, r, Color("#8c1f27") if w == now else (Color("#241710") if shut else Color("#4a2e18")), GOLD if w == now else Color("#8a6534"), 10, 4)
				_text(_body, str(w + 1), r.get_center() - Vector2(18 if shut else 0, 0), 80, 44, CREAM if not shut else Color("#8a7a60"))
				if shut:
					_pic(_body, ART + "lock.png", Rect2(r.get_center() + Vector2(14, -19), Vector2(30, 38)))
				_hit(_body, "week:%d" % w, r)
			y = 296.0
	if rows.is_empty():
		_text(_body, "No finished missions yet.", Vector2(1125, 560), 900, 46, DIM, "bold")
		return
	var c := _new_scroll(Rect2(310, y, 1625, 990 - y), false)
	var seen: Array = BattlePass._st().get("seen", [])
	var fresh := []
	for i in rows.size():
		var m: Dictionary = rows[i]
		var r := Rect2(6, 6 + i * 138.0, 1612, 124)
		_mission(c, m, r)
		var key := "%s/%d/%s" % [list, now, m["t"]]
		if list != "finished" and list != "today" and int(m["have"]) >= int(m["need"]) and not seen.has(key):
			seen.append(key)
			fresh.append(Vector2(310 + r.end.x - 100, y + r.get_center().y))
	c.custom_minimum_size = Vector2(1620, rows.size() * 138.0 + 10)
	if not fresh.is_empty():   # finished since the last visit: his green ring, once
		BattlePass._st()["seen"] = seen
		Sfx.play("rank_up")
		for at in fresh:
			if at.y < 990:
				fx("done", at, 330)

func _mission(on: Control, m: Dictionary, r: Rect2) -> void:
	var done := int(m["have"]) >= int(m["need"])
	_flat(on, r, Color("#1f4a2a") if done else Color("#4a2d17"), Color("#7cc06a") if done else Color("#b98a45"), 10, 4)
	_flat(on, r.grow(-9), Color(0, 0, 0, 0), Color(1, 0.85, 0.5, 0.18), 6, 2)
	_text(on, String(m["t"]).to_upper(), r.position + Vector2(34, 40), r.size.x - 300, 42, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	var b := Rect2(r.position + Vector2(34, 74), Vector2(1180, 30))
	_flat(on, b, Color(0.1, 0.05, 0.02, 0.85), Color("#d9a441"), 15, 3)
	var k := float(m["have"]) / maxf(1.0, float(m["need"]))
	if k > 0.0:
		_flat(on, Rect2(b.position + Vector2(4, 4), Vector2(maxf(22.0, (b.size.x - 8) * k), 22)), Color("#6fc45a") if done else Color("#eda43a"), Color(1, 0.9, 0.6, 0.7), 11, 2)
	_text(on, "%d / %d" % [int(m["have"]), int(m["need"])], b.get_center(), 300, 30, Color.WHITE)
	if done:
		_pic(on, ART + "check.png", Rect2(r.position + Vector2(1262, 26), Vector2(80, 76)))
	# the points, in a gold hexagon
	var mid := r.position + Vector2(r.size.x - 118, r.size.y * 0.5)
	for q in [[54.0, Color("#f0c25a")], [47.0, Color("#1c3a22") if done else Color("#3a2110")]]:
		var h := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(mid + Vector2.from_angle(PI / 6 + i * PI / 3) * float(q[0]))
		h.polygon = pts
		h.color = q[1]
		h.antialiased = true
		on.add_child(h)
	_text(on, "+%d" % int(m["pts"]), mid, 90, 40, CREAM)

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
