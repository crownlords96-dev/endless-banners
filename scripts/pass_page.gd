extends Control
## Battle Pass page, built like the design Yahya approved (Dec 29, 17:23). Rules and prizes:
## scripts/battle_pass.gd. The pieces are cut from his picture by tools/pass_art.py.
## First page: the season's commander over one row of cards that slides sideways, the paid
## prize big and the free one in a strip under it, the levels on a golden line.
## Second page: the missions, by day, week, season, and the finished ones.
## The page only draws; main.gd listens to `pick`:
## back | buy | level | all | tab:prizes | tab:missions | list:<name> | week:<0..8>
## take:<level>:<0 free, 1 paid> | info:<level>:<0/1>

## clue (an older clue of a masked commander) | reveal (the mask breaks, last week)

signal pick(id: String)

## Season two's pictures move (Yahya sent them as moving pictures too): he breathes, his
## hair and the tree sway, mist drifts over the yard, the red light on the table swells.
const LIVE := """
shader_type canvas_item;
uniform bool yard = true;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	if (yard) {
		float him = smoothstep(0.49, 0.60, UV.x) * (1.0 - smoothstep(0.90, 0.98, UV.x));
		uv.y += him * 0.0026 * sin(TIME * 1.5) * smoothstep(0.92, 0.35, UV.y);
		float knot = exp(-pow(length((UV - vec2(0.795, 0.12)) * vec2(1.7, 1.0)) * 13.0, 2.0));
		uv.x += knot * 0.0042 * sin(TIME * 1.9 + UV.y * 26.0);
		float tree = exp(-pow(length((UV - vec2(0.2, 0.17)) * vec2(1.2, 1.6)) * 3.2, 4.0));
		uv += tree * 0.0016 * vec2(sin(TIME * 1.1 + UV.y * 23.0 + UV.x * 9.0), cos(TIME * 1.4 + UV.x * 27.0));
		vec4 c = texture(TEXTURE, uv);
		float m = n(UV * vec2(5.0, 9.0) + vec2(-TIME * 0.11, TIME * 0.02)) * 0.6 + n(UV * vec2(11.0, 21.0) - vec2(TIME * 0.19, 0.0)) * 0.4;
		float low = smoothstep(0.50, 0.63, UV.y) * (1.0 - smoothstep(0.70, 0.86, UV.y)) * (1.0 - him);
		c.rgb += vec3(0.42, 0.33, 0.40) * low * smoothstep(0.42, 0.85, m) * 0.5;
		COLOR = c;
	} else {
		vec4 c = texture(TEXTURE, uv);
		float d = length((UV - vec2(0.36, 0.12)) * vec2(1.0, 0.75));
		COLOR = vec4(c.rgb * (1.0 + (0.32 + 0.30 * sin(TIME * 0.9)) * vec3(1.3, 0.55, 0.55) * exp(-d * d * 7.0)), 1.0);
	}
}
"""
var clue := -1             # the clue on show, -1 = this week's
var _live: ShaderMaterial
var _petals: Petals

const ART := "res://assets/art/pass/"
const SIZE := Vector2(2000, 1125)
const K := 1.131           # pixels of the pieces per stage point
const CREAM := Color("#fbe9c4")
const DIM := Color("#cdbf9f")
const OUT := Color("#2a1608")
const GOLD := Color("#f2c97a")
const INK := Color("#4a2a10")
const CARD := Vector2(150, 192)
const STEP := 166.0
const ROW_Y := 768.0       # top of the cards
const FX_ROWS := {"press": 0, "claim": 1, "buy": 2, "done": 3}
const LISTS := [["today", "TODAY"], ["week", "WEEK"], ["season", "WHOLE SEASON"], ["finished", "FINISHED"]]
## Prize pictures of his design; every other prize keeps the game's own icon.
const PICS := {"gold": "p_gold", "gems": "p_gem", "keys/gold": "p_key", "items/xp_m": "p_book"}

var tab := "prizes"
var list := "week"
var week := -1             # -1 = the newest open week
var note := ""             # one line over the wooden bar ("Not enough gems")
var _bg: TextureRect
var _purse: Control        # the gems at the top right
var _bg2: TextureRect      # its mirror, for wide phones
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
	_bg = _pic(self, ART + "bg_missions.jpg", Rect2(Vector2.ZERO, SIZE), false)
	_bg2 = _pic(self, ART + "bg_missions.jpg", Rect2(Vector2.ZERO, SIZE), false)
	_bg2.flip_h = true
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
	# the picture starts at the top, so the commander's head is never cut
	var big := maxf(size.x / SIZE.x, size.y / SIZE.y)
	if size.x / size.y > SIZE.x / SIZE.y and tab == "prizes":
		big = k   # a wide phone: the picture stands at the right edge, its mirror goes on to the left
	_bg.size = SIZE * big
	_bg.position = Vector2(size.x - _bg.size.x, 0)
	_bg2.size = _bg.size
	_bg2.position = _bg.position - Vector2(_bg.size.x, 0)
	if is_instance_valid(_purse):   # at the screen's edge, clear of the commander's helmet
		_purse.position.x = _stage.position.x / k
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
	var no := int(BattlePass.season().get("id", 1))
	_bg.texture = load(BattlePass.pic(ART + "bg_pass_%d.jpg" % no, String(BattlePass.season().get("hero", ""))) if tab == "prizes"
		else ART + ("bg_missions.jpg" if no == 1 else "bg_missions_%d.jpg" % no))
	_alive(no == 2 and not Data.fx_lite_on())
	_north(no == 3 and not Data.fx_lite_on())
	_bg2.texture = _bg.texture
	_build()
	_fit()

## The moving picture of season two (not on phones that save their strength).
func _alive(on: bool) -> void:
	if on and _live == null:
		var sh := Shader.new()
		sh.code = LIVE
		_live = ShaderMaterial.new()
		_live.shader = sh
		_petals = Petals.new()
		add_child(_petals)
		move_child(_petals, _wood.get_index())
	if _live != null:
		_live.set_shader_parameter("yard", tab == "prizes")
		_petals.visible = on
	_bg.material = _live if on else null
	_bg2.material = _bg.material

## Season three: snow, and the northern lights of his picture move. Both grow every three weeks.
const NORTH := """
shader_type canvas_item;
uniform float power = 0.6;
uniform bool open = true;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (open) {
		float cold = smoothstep(0.02, 0.22, c.g - c.r) * smoothstep(0.46, 0.18, UV.y);
		vec2 w = vec2(sin(UV.y * 17.0 + TIME * 0.7) * 0.006 + sin(UV.x * 9.0 - TIME * 0.45) * 0.005, sin(UV.x * 13.0 + TIME * 0.6) * 0.007);
		vec3 m = texture(TEXTURE, UV + w * cold).rgb;
		float ray = 0.5 + 0.5 * sin(UV.x * 46.0 + sin(UV.x * 11.0 + TIME * 0.5) * 3.0 + TIME * 0.8);
		float roll = 0.5 + 0.5 * sin(UV.x * 5.0 - TIME * 0.6);
		c.rgb = mix(c.rgb, m, cold) + mix(vec3(0.12, 0.75, 0.42), vec3(0.42, 0.25, 0.85), roll) * cold * ray * roll * power * 0.55;
		float sea = smoothstep(0.62, 0.66, UV.y) * smoothstep(0.84, 0.80, UV.y) * smoothstep(0.52, 0.44, UV.x);
		c.rgb += vec3(0.10, 0.45, 0.38) * sea * power * 0.5 * pow(0.5 + 0.5 * sin(UV.y * 260.0 + sin(UV.x * 40.0 + TIME) * 2.0 + TIME * 1.3), 6.0);
	}
	COLOR = c;
}
"""
var _sky: ShaderMaterial
var _snow: Snow

func _north(on: bool) -> void:
	if not on:
		if _snow != null:
			_snow.visible = false
		return
	var third := clampi(BattlePass.weeks_open() - 1, 0, 8) / 3
	if _sky == null:
		var sh := Shader.new()
		sh.code = NORTH
		_sky = ShaderMaterial.new()
		_sky.shader = sh
		_snow = Snow.new()
		_snow.count = [22, 46, 80][third]
		add_child(_snow)
		move_child(_snow, _wood.get_index())
	_sky.set_shader_parameter("open", tab == "prizes")
	_sky.set_shader_parameter("power", [0.55, 0.85, 1.2][third])
	_snow.visible = true
	_bg.material = _sky
	_bg2.material = _sky

# ---------------------------------------------------------------- pieces

static var _fonts := {}

## The game's face with figures of one height, like the numbers in his picture.
static func _font(n: String) -> Font:
	if not _fonts.has(n):
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/cinzel.ttf" if n == "head" else "res://assets/fonts/alegreya_sans_%s.ttf" % n)
		if n == "head":   # as heavy as the letters of his design
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}
			v.variation_embolden = 0.35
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

## A plate whose ends keep their shape while its middle stretches.
func _nine(on: Control, file: String, r: Rect2, l: int, rr: int) -> NinePatchRect:
	var t: Texture2D = load(ART + file)
	var k := r.size.y / t.get_size().y
	var n := NinePatchRect.new()
	n.texture = t
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.patch_margin_left = l
	n.patch_margin_right = rr
	n.position = r.position
	n.size = r.size / k
	n.scale = Vector2(k, k)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(n)
	return n

func _button(id: String, file: String, word: String, r: Rect2, col: Color, gems := 0, on_ := true, on: Control = null) -> void:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(on if on != null else _body).add_child(c)
	_plates[id] = c
	_nine(c, file, Rect2(Vector2.ZERO, r.size), 70, 70)
	if not on_:
		c.modulate = Color(0.78, 0.76, 0.76)
	var line := 0 if col == INK else 7
	var px := int(r.size.y * 0.35)
	var y := r.size.y * 0.48
	if gems <= 0:
		_text(c, word, Vector2(r.size.x * 0.5, y), r.size.x - 84, px, col, "head", HORIZONTAL_ALIGNMENT_CENTER, line)
	else:
		var f := _font("head")
		var a := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var b := f.get_string_size(str(gems), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var g := px * 1.15
		var x := (r.size.x - a - b - g - 18) * 0.5
		_text(c, word, Vector2(x, y), a + 10, px, col, "head", HORIZONTAL_ALIGNMENT_LEFT, line)
		_pic(c, ART + "p_gem.png", Rect2(x + a + 10, y - g * 0.5, g, g))
		_text(c, str(gems), Vector2(x + a + g + 18, y), b + 10, px, col, "head", HORIZONTAL_ALIGNMENT_LEFT, line)
	_hit(c, id, Rect2(Vector2.ZERO, r.size))

func _tab(id: String, word: String, x: float) -> void:
	var on_ := id == "tab:" + tab
	var c := _plate(id, "tab_on.png" if on_ else "tab_off.png", Rect2(x, 1014, 256, 110 if on_ else 94))
	_text(c, word, Vector2(128, 46), 190, 34, CREAM if on_ else Color("#c9a871"), "head")
	_hit(c, id, Rect2(0, 0, 256, 108))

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
	_pic(_body, ART + "back.png", Rect2(52, 40, 100, 100))
	_hit(_body, "back", Rect2(35, 24, 134, 134))
	_purse = Control.new()
	_purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_purse)
	_pic(_purse, ART + "gems.png", Rect2(1712, 46, 236, 82), false)
	CountUp.put(_text(_purse, _comma(str(Store.gems())), Vector2(1848, 86), 118, 38, CREAM, "head"), _comma(str(Store.gems())), "gems")
	if tab == "prizes":
		_prizes(s)
	else:
		_missions()
	_tab("tab:prizes", "PRIZES", 60)
	_tab("tab:missions", "MISSIONS", 326)
	var n := BattlePass.waiting().size()
	if n > 0:
		_button("all", "btn_red.png", "CLAIM ALL (%d)" % n, Rect2(1550, 1026, 390, 90), CREAM)
	if note != "":
		_flat(_body, Rect2(620, 1036, 880, 72), Color(0.35, 0.05, 0.03, 0.94), Color("#e0574a"), 12)
		_text(_body, note, Vector2(1060, 1071), 840, 34, CREAM, "bold")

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

func _level_words() -> String:
	if BattlePass.level() >= BattlePass.LEVELS:
		return "LEVEL %d, EVERY PRIZE OPEN" % BattlePass.LEVELS
	return "LEVEL %d   %d / %d" % [BattlePass.level(), BattlePass.in_level(), BattlePass.LEVEL_PTS]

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
	var left := BattlePass.days_left()
	_own(_body, "emblem.png" if int(s.get("id", 1)) == 1 else "emblem_%d.png" % int(s["id"]), Vector2(56, 176)).scale = Vector2(1.12, 1.12)
	_text(_body, "BATTLE PASS", Vector2(206, 218), 700, 82, GOLD, "head", HORIZONTAL_ALIGNMENT_LEFT, 12)
	_text(_body, "SEASON %d  |  %s" % [int(s.get("id", 1)), "LAST DAY" if left == 1 else "%d DAYS LEFT" % left], Vector2(208, 280), 620, 38, CREAM, "head", HORIZONTAL_ALIGNMENT_LEFT, 8)
	if paid:
		_button("level", "btn_gold.png", "BUY LEVEL", Rect2(56, 330, 440, 100), INK, BattlePass.LEVEL_COST, Store.gems() >= BattlePass.LEVEL_COST)
	else:
		_button("buy", "btn_gold.png", "BUY PASS", Rect2(56, 330, 440, 100), INK, BattlePass.COST)
		_button("level", "btn_dark.png", "BUY LEVEL", Rect2(510, 330, 420, 100), CREAM, BattlePass.LEVEL_COST)
	_text(_body, _level_words(), Vector2(70, 468), 900, 36, CREAM, "head", HORIZONTAL_ALIGNMENT_LEFT, 9)
	if s.has("clues"):
		_secret(s)
	# a shade under the row: the cards slide over it
	var g := Gradient.new()
	g.set_color(0, Color(0.10, 0.05, 0.03, 0.0))
	g.set_color(1, Color(0.10, 0.05, 0.03, 0.9))
	g.add_point(0.16, Color(0.10, 0.05, 0.03, 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	var sh := _pic(_body, ART + "wood.png", Rect2(-600, 742, 3200, 274), false)
	sh.texture = gt
	var side := maxf(0.0, _stage.position.x / _stage.scale.x)   # wide phones: the row reaches both edges
	var up := 90.0   # room for the helmet over the first card
	var c := _new_scroll(Rect2(-side, ROW_Y - up, 2000 + side * 2, 335), true)
	c.custom_minimum_size = Vector2(75 * 2 + STEP * BattlePass.LEVELS - 16, 335)
	# the golden line under the cards, as far as the points go
	var y := up + 222.0
	var x0 := 75 + CARD.x * 0.5
	var at := (BattlePass.level() - 1 + (BattlePass.in_level() / float(BattlePass.LEVEL_PTS) if BattlePass.level() < BattlePass.LEVELS else 0.0)) * STEP
	_flat(c, Rect2(x0, y - 4, STEP * (BattlePass.LEVELS - 1), 8), Color("#2a1a10"), Color("#7a5a30"), 4, 2)
	_flat(c, Rect2(x0, y - 6, at, 12), Color("#eeb84e"), Color("#ffe6a0"), 6, 2)
	for lv in range(1, BattlePass.LEVELS + 1):
		_card(c, lv, Vector2(75 + (lv - 1) * STEP, up), s, paid)
	# the player's level stands near the middle, unless he has already moved the row
	var to := _at if _at >= 0 else int(maxf(0.0, (BattlePass.level() - 5) * STEP))
	_set_scroll.call_deferred(to)

## Who is behind the mask? One clue a week; a press shows the earlier ones. In the last
## week the mask can be seen breaking again.
func _secret(s: Dictionary) -> void:
	var clues: Array = s["clues"]
	var open := BattlePass.weeks_open()
	var i := clampi(clue, 0, open - 1) if clue >= 0 else open - 1
	var known := not BattlePass.real(String(s["hero"])).is_empty()
	var r := Rect2(56, 516, 800, 146)
	var kind := BattlePass.secret(String(s["hero"]))
	var oath := kind == "hair"
	_flat(_body, r, Color(0.03, 0.05, 0.09, 0.86) if oath else Color(0.07, 0.03, 0.05, 0.84), Color("#4aa6d8") if oath else Color("#a8242f"), 14, 3)
	_text(_body, ("THE OATH IS KEPT" if known else "THE OATH") if oath else ("THE MAP IS OPEN" if known else "THE ENVOY'S MAP") if kind == "map" else ("THE MASK IS BROKEN" if known else "WHO IS BEHIND THE MASK?"), Vector2(82, 545), 480, 28, GOLD, "head", HORIZONTAL_ALIGNMENT_LEFT, 6)
	_text(_body, "CLUE %d OF %d" % [i + 1, clues.size()], Vector2(832, 545), 260, 24, DIM, "head", HORIZONTAL_ALIGNMENT_RIGHT, 5)
	var l := _text(_body, "\u201c%s\u201d" % String(clues[i]), Vector2(82, 588), 750, 33, CREAM, "bold", HORIZONTAL_ALIGNMENT_LEFT, 6)
	l.position.y = 566
	# a dot for every week, dark ones still to come
	for w in clues.size():
		_flat(_body, Rect2(84 + w * 30, 630, 18, 18), (Color("#5fd0ff") if w == i else (Color("#2b6288") if w < open else Color("#17202c"))) if oath else (Color("#e0334a") if w == i else (Color("#7d2430") if w < open else Color("#2a171b"))),
			(Color("#e4f6ff") if w == i else Color("#2f4a60")) if oath else (Color("#e8b9a0") if w == i else Color("#5a2a30")), 9, 2)
	if open > 1:
		_hit(_body, "clue", r)
	if kind == "map":
		# over the strip, clear of the two men in the picture
		MapRoll.put(_body, Rect2(440, 426, 416, 84), BattlePass.map_open(String(s["hero"])), known)
		if known:
			_button("reveal", "btn_red.png", "SEE IT OPEN", Rect2(600, 614, 252, 64), CREAM)
	elif known:
		_button("reveal", "btn_gold.png" if oath else "btn_red.png", "THE CROWNING" if oath else "SEE IT BREAK", Rect2(880, 540, 330, 92), CREAM)

func _set_scroll(to: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll) and tab == "prizes":
		_scroll.scroll_horizontal = to
		_scroll.set_meta("set", true)

func _card(on: Control, lv: int, at: Vector2, s: Dictionary, paid: bool) -> void:
	var got := lv <= BattlePass.level()
	var free := BattlePass.prize(lv, false, s)
	var p := BattlePass.prize(lv, true, s)
	var all_done := BattlePass.taken(lv, true) and (free.is_empty() or BattlePass.taken(lv, false))
	var c := Control.new()
	c.position = at
	c.size = CARD
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.modulate = Color.WHITE if got else Color(0.74, 0.72, 0.72)
	on.add_child(c)
	if p.has("hero"):
		# his own card, taller than the rest, the helmet over its edge
		_pic(c, _hero_card(s, String(p["hero"])), Rect2(-14, -65, 178, 262), false)
		_hit(c, "%s:%d:1" % ["take" if BattlePass.can_take(lv, true) else "info", lv], Rect2(Vector2.ZERO, CARD))
		if BattlePass.taken(lv, true):
			_pic(c, ART + "check.png", Rect2(100, -8, 56, 54))
		elif not paid:
			_pic(c, ART + "lock.png", Rect2(112, 0, 38, 40))
	else:
		var file := "card.png"
		if all_done:
			file = "card_done.png"
		elif p.has("gems"):
			file = "card_gem.png"
		elif p.has("items") and String(p["items"].keys()[0]).begins_with("xp"):
			file = "card_book.png"
		_pic(c, ART + file, Rect2(Vector2.ZERO, CARD), false)
		_half(c, lv, true, p, Rect2(0, 0, 150, 192 if free.is_empty() else 128), s, paid)
		if not free.is_empty():
			_half(c, lv, false, free, Rect2(9, 126, 132, 58), s, paid)
	_pic(on, ART + ("dot_done.png" if all_done else ("dot_on.png" if got else "dot_off.png")), Rect2(at + Vector2(75 - 23, 222 - 23), Vector2(46, 46)))
	_text(on, str(lv), at + Vector2(75, 221), 44, 28, CREAM if all_done else (INK if got else Color("#b08d5a")), "bold", HORIZONTAL_ALIGNMENT_CENTER, 0)

func _half(on: Control, lv: int, gold_row: bool, p: Dictionary, r: Rect2, s: Dictionary, paid: bool) -> void:
	var can := BattlePass.can_take(lv, gold_row)
	var done := BattlePass.taken(lv, gold_row)
	var all := _things(p, s)
	if gold_row:
		if can:
			_glow(on, r.grow(-2), 12)
		var side := 112.0 if r.size.y > 150 else 92.0
		var t := _pic(on, all[0][0], Rect2(75 - side * 0.5, (r.size.y - side) * 0.5 + (2 if r.size.y > 150 else 0), side, side))
		if done:
			t.modulate = Color(0.75, 0.75, 0.75)
		if String(all[0][1]) != "":
			_text(on, all[0][1], Vector2(138, r.size.y - 24), 128, 32, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_RIGHT, 9)
		for i in range(1, all.size()):   # what comes with it, small, down the left side
			_pic(on, all[i][0], Rect2(12, r.size.y - 46 - (i - 1) * 36, 34, 34))
		if done:
			_pic(on, ART + "check.png", Rect2(102, 4, 44, 42))
		elif not paid:
			_pic(on, ART + "lock.png", Rect2(110, 7, 34, 36))
	else:
		# the free prize: a strip of parchment under the paid one
		_flat(on, r, Color("#a9c79a") if done else Color("#ecdcb4"), Color("#5a8a4a") if done else Color("#8a6534"), 8, 3)
		if can:
			_glow(on, r, 8)
		_text(on, "FREE", r.position + Vector2(28, 14), 46, 17, INK, "bold", HORIZONTAL_ALIGNMENT_CENTER, 0)
		_pic(on, all[0][0], Rect2(r.position + Vector2(43, 10), Vector2(40, 40)))
		if done:
			_pic(on, ART + "check.png", Rect2(r.position + Vector2(90, 10), Vector2(38, 36)))
		else:
			_text(on, all[0][1], r.position + Vector2(r.size.x - 6, 34), 52, 26, INK, "bold", HORIZONTAL_ALIGNMENT_RIGHT, 0)
	_hit(on, "%s:%d:%d" % ["take" if can else "info", lv, 1 if gold_row else 0], r)

## The card of a season's commander; the second one's has a "b".
func _hero_card(s: Dictionary, id: String) -> String:
	var second := s.has("hero2") and String(s["hero2"]).trim_prefix("foe_") == id.trim_prefix("foe_")
	return BattlePass.pic(ART + "card_hero_%d%s.png" % [int(s["id"]), "b" if second else ""], id)

## Every part of a prize: [picture, count].
func _things(p: Dictionary, s: Dictionary) -> Array:
	var out := []
	if p.has("effect"):
		out.append([ART + "p_sword.png", ""])
	if p.has("look"):
		out.append([ART + "p_look_%s.png" % String(p["look"]), ""])
	if p.has("stickers"):
		for short in BattlePass.sets_of(p["stickers"]):
			var h := "res://assets/art/tavern/head_%s.png" % short
			out.append([h if ResourceLoader.exists(h) else _hero_card(s, short), ""])
		out[0][1] = "x%d" % (6 * out.size())
	if p.has("frame"):
		out.append([ART + "p_frame.png", ""])
	for one in ["items", "keys", "gems", "gold"]:
		if p.has(one):
			var ic := BattlePass.icon({one: p[one]})
			var key: String = one + ("/" + String(p[one].keys()[0]) if p[one] is Dictionary else "")
			if PICS.has(key):
				ic[0] = ART + String(PICS[key]) + ".png"
			elif key.begins_with("items/shard:"):
				ic[0] = ART + "p_star.png"
			out.append([ic[0], _comma(String(ic[1]))])
	for o in out:
		if String(o[0]) == "" or not ResourceLoader.exists(o[0]):
			o[0] = ART + "p_chest.png"
	return out

func _comma(t: String) -> String:
	return t.insert(t.length() - 3, ",") if t.is_valid_int() and t.length() > 3 else t

# ---------------------------------------------------------------- missions

func _missions() -> void:
	_text(_body, "MISSIONS", Vector2(176, 92), 560, 84, GOLD, "head", HORIZONTAL_ALIGNMENT_LEFT, 12)
	for i in LISTS.size():
		var id := String(LISTS[i][0])
		var r := Rect2(62, 247 + i * 189.0, 160, 160)
		var on_ := id == list
		if on_:
			_glow(_body, r.grow(-2), 10)
		var t := _pic(_body, ART + "list_%s.png" % id, r, false)
		if id == "today":
			t.modulate = Color.WHITE if on_ else Color(0.66, 0.62, 0.6)
		else:
			t.modulate = Color(1.45, 1.35, 1.15) if on_ else Color.WHITE
		_hit(_body, "list:" + id, r)
	var open := BattlePass.weeks_open()
	var now := clampi(week, 0, open - 1) if week >= 0 else open - 1
	var rows := []
	var x := 250.0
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
	if list == "week":
		for w in BattlePass.WEEKS.size():
			var here := w == now
			var shut := w >= open
			var r := Rect2(x, 158, 250 if here else 112, 72)
			var n := _nine(_body, "week.png", r, 60, 60)
			if not here:
				n.modulate = Color(0.42, 0.38, 0.36) if shut else Color(0.78, 0.62, 0.5)
			_text(_body, "WEEK %d" % (w + 1) if here else str(w + 1), r.get_center() - Vector2(12 if shut else 0, 1), r.size.x - 40, 34, CREAM if not shut else Color("#a8977a"), "head", HORIZONTAL_ALIGNMENT_CENTER, 7)
			if shut:
				_pic(_body, ART + "lock.png", Rect2(r.get_center() + Vector2(4, -16), Vector2(28, 30)))
			_hit(_body, "week:%d" % w, r)
			x += r.size.x + 10
	else:
		for l in LISTS:
			if l[0] == list:
				_nine(_body, "week.png", Rect2(x, 158, 360, 72), 60, 60)
				_text(_body, l[1], Vector2(x + 180, 193), 270, 34, CREAM, "head", HORIZONTAL_ALIGNMENT_CENTER, 7)
	_text(_body, _level_words(), Vector2(690, 100), 310, 32, CREAM, "head", HORIZONTAL_ALIGNMENT_LEFT, 8)
	# season two's table has a scroll and a sword on its right: the missions leave them free
	var wide := 1414.0 if int(BattlePass.season().get("id", 1)) == 1 else 960.0
	var full := Rect2(236, 241, wide + 30, 770)
	if rows.is_empty():
		_nine(_body, "plate.png", Rect2(250, 247, wide, 136), 40, 190)
		_text(_body, "NO FINISHED MISSIONS YET", Vector2(290, 315), 1000, 38, DIM, "head", HORIZONTAL_ALIGNMENT_LEFT, 8)
		return
	var c := _new_scroll(full, false)
	var seen: Array = BattlePass._st().get("seen", [])
	var fresh := []
	# the one closest to its end shines, as in his picture
	var near := -1
	var best := 0.0
	for i in rows.size():
		var k := float(rows[i]["have"]) / maxf(1.0, float(rows[i]["need"]))
		if k < 1.0 and k > best:
			best = k
			near = i
	for i in rows.size():
		var m: Dictionary = rows[i]
		var r := Rect2(14, 8 + i * 150.0, wide, 138)
		_mission(c, m, r, i == near)
		var key := "%s/%d/%s" % [list, now, m["t"]]
		if list != "finished" and list != "today" and int(m["have"]) >= int(m["need"]) and not seen.has(key):
			seen.append(key)
			fresh.append(full.position + Vector2(r.end.x - 74, r.get_center().y))
	c.custom_minimum_size = Vector2(wide + 26, rows.size() * 150.0 + 14)
	if not fresh.is_empty():   # finished since the last visit: his green ring, once
		BattlePass._st()["seen"] = seen
		Sfx.play("rank_up")
		for at in fresh:
			if at.y < 1010:
				fx("done", at, 330)

func _mission(on: Control, m: Dictionary, r: Rect2, shine: bool) -> void:
	var done := int(m["have"]) >= int(m["need"])
	if shine:
		_glow(on, r.grow(1), 6)
	_nine(on, "plate_done.png" if done else "plate.png", r, 40, 190)
	_text(on, String(m["t"]).to_upper(), r.position + Vector2(36, 34), r.size.x - 340, 38, GOLD.lightened(0.35), "head", HORIZONTAL_ALIGNMENT_LEFT, 7)
	_text(on, String(m.get("d", "")), r.position + Vector2(36, 70), r.size.x - 340, 28, Color("#dcc8a0"), "medium", HORIZONTAL_ALIGNMENT_LEFT, 5)
	var b := Rect2(r.position + Vector2(32, 92), Vector2(r.size.x - 340, 28))
	_nine(on, "bar.png", b, 24, 24)
	var k := float(m["have"]) / maxf(1.0, float(m["need"]))
	if k > 0.0:
		var cut := Control.new()
		cut.clip_contents = true
		cut.position = b.position
		cut.size = Vector2(maxf(18.0, b.size.x * k), b.size.y)
		cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		on.add_child(cut)
		_nine(cut, "bar_full.png", Rect2(Vector2.ZERO, b.size), 24, 24)
	_text(on, "%d / %d" % [int(m["have"]), int(m["need"])], b.get_center(), 300, 26, Color.WHITE)
	if done:
		_pic(on, ART + "check.png", Rect2(r.end - Vector2(284, 104), Vector2(74, 70)))
	elif String(m.get("duel", "")) != "":      # a Duel of Blades starts right here
		_button("duel:%s:%d" % [m["duel"], int(m["id"] == "blades")], "btn_red.png", "DUEL", Rect2(r.end - Vector2(300, 106), Vector2(186, 74)), CREAM, 0, true, on)
	_text(on, "+%d" % int(m["pts"]), Vector2(r.end.x - 74, r.position.y + 68), 84, 36, CREAM)

## Tests: press a button by its id.
func press(id: String) -> void:
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
