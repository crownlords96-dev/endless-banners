extends Control
## The Merchant page from Yahya's Gemini mockup (Dec 27): a bazaar tent, the merchant
## on the left (a moving drawing) with a speech bubble, BUY and SELL tabs, item
## cards, and the free-gold plaque. Art: assets/art/merchant (tools/merchant_art.py).
##
## Buying (Yahya's rule): the FIRST tap on a good lights its card gold and the
## merchant says a line about it; the SECOND tap on the same good buys it at once
## and "Confirmed" shows under it. Selling works the same way.
## The page only draws and reports through `pick`; main.gd owns the trade and
## hands the state back with refresh().

signal pick(id: String)   # back, ad, buy:<good>, sell:<item id>, sellall

const ART := "res://assets/art/merchant/"
const SET := "res://assets/art/settings/"
const SIZE := Vector2(2000, 1125)
const INK := Color("#3f2a17")
const CREAM := Color("#f6e3b4")
const OUT := Color("#2a1608")
const GOLD := Color("#f2cf7a")
const RED := Color("#a3271c")
const HELLO := "Welcome, traveler! Fine goods from every realm."
const COLS := 6
const ROWS := 4
const RAR_TILE := ["brown", "blue", "red", "gold", "gold"]

## What the page shows:
##   gold, gems (int)
##   goods: [{id, name, icon, tile, price, have, max, line}]
##   inv:   [{id, name, icon, rar, val}]   the pack, to sell
##   junk:  gold for all Common items (0 = none)
##   ad:    {left, amount, ready}
var st := {}
var tab := "buy"
var chosen := ""      # the lit good or pack item
var done := ""        # where "Confirmed" shows now
var say := HELLO
var sell_page := 0
var _stage: Control
var _body: Control
var _btns := {}
var _done_t := 0.0

class _Scene extends Control:
	## The tent (one picture or a 5 x 3 sheet of frames) drawn to cover the screen,
	## and the merchant standing behind his counter in the same picture space.
	var bg: Texture2D
	var man: Texture2D
	var t := 0.0
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _cell(tex: Texture2D, fps: float) -> Rect2:
		var c := tex.get_size() / Vector2(5, 3)
		var i := int(t * fps) % 28
		if i > 14:
			i = 28 - i
		return Rect2(Vector2(i % 5, i / 5) * c, c)
	func _draw() -> void:
		if bg == null:
			return
		var src := Rect2(Vector2.ZERO, bg.get_size())
		if bg.get_width() > 2400:
			src = _cell(bg, 6.0)
		var k := maxf(size.x / src.size.x, size.y / src.size.y)
		var sz := src.size * k
		var at := (size - sz) * 0.5
		draw_texture_rect_region(bg, Rect2(at, sz), src)
		if man == null:
			return
		# he stands behind the counter: his cut edge sits on the counter's far side
		var ms := _cell(man, 8.0)
		var h := sz.y * 0.5
		var w := h * ms.size.x / ms.size.y
		var foot := at + Vector2(sz.x * 0.17, sz.y * 0.672)
		draw_texture_rect_region(man, Rect2(foot.x - w * 0.5, foot.y - h, w, h), ms)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var sc := _Scene.new()
	sc.bg = load(ART + "bg.jpg")
	sc.man = load(ART + "man.png")
	sc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sc)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build()
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

func _process(dt: float) -> void:
	if done != "":
		_done_t -= dt
		if _done_t <= 0.0:
			done = ""
			_build()

func refresh(state: Dictionary) -> void:
	st = state
	if is_inside_tree():
		_build()

## main.gd calls this when a trade went through: "Confirmed" shows under `id`.
func confirmed(id: String, line := "") -> void:
	done = id
	_done_t = 1.6
	if line != "":
		say = line
	if tab == "sell":
		chosen = ""
	_build()

## main.gd calls this when a trade was refused (no gold, pack full).
func refused(line: String) -> void:
	say = line
	_build()

# ---------------------------------------------------------------- parts
func _text(s: String, at: Vector2, w: float, px: int, col: Color, outline := false, font := "bold") -> Label:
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
	if outline:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", maxi(5, size_px / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.5)
	l.position = at - l.size * 0.5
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

## A see-through button over a drawn one; it lights up while held. `word` is the
## button's (undrawn) text so tests can find it by name.
func _hit(id: String, r: Rect2, word: String, radius := 20) -> Button:
	var b := Button.new()
	b.name = "Mer_" + id.replace(":", "_")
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
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.2)
	lit.set_corner_radius_all(radius)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(_tap.bind(id))
	_btns[id] = b
	_body.add_child(b)
	return b

func _pill(r: Rect2, icon: String, n: int) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.09, 0.04, 0.86)
	sb.border_color = Color("#8a6534")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(r.size.y * 0.5))
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(p)
	_pic(icon, Rect2(r.position.x - 14, r.position.y - 8, r.size.y + 16, r.size.y + 16))
	CountUp.put(_text(_num(n), Vector2(r.position.x + r.size.x * 0.5 + 26, r.get_center().y - 1), r.size.x - 90, 36, CREAM, true), _num(n), "gems" if icon.contains("gem") else "gold")

static func _num(n: int) -> String:
	var s := str(n)
	var o := ""
	while s.length() > 3:
		o = "," + s.substr(s.length() - 3) + o
		s = s.substr(0, s.length() - 3)
	return s + o

## The first tap lights a thing and the merchant speaks; the second one trades.
func _tap(id: String) -> void:
	if id.begins_with("tab:"):
		tab = id.substr(4)
		chosen = ""
		done = ""
		say = HELLO if tab == "buy" else "Show me your spare loot. I pay in honest gold."
		_build()
		return
	if id == "page":
		sell_page += 1
		_build()
		return
	if id.begins_with("buy:") or id.begins_with("sell:") or id == "sellall":
		if chosen != id:
			chosen = id
			done = ""
			say = _line_for(id)
			_build()
			return
	pick.emit(id)

func _line_for(id: String) -> String:
	if id == "sellall":
		return "All your common loot for %s gold? Tap again and it is done." % _num(int(st.get("junk", 0)))
	if id.begins_with("buy:"):
		for g in st.get("goods", []):
			if "buy:" + String(g["id"]) == id:
				return String(g.get("line", ""))
	for it in st.get("inv", []):
		if "sell:" + String(it["id"]) == id:
			return "%s? I will give you %s gold. Tap again to sell." % [String(it["name"]), _num(int(it["val"]))]
	return HELLO

# ---------------------------------------------------------------- the page
func _build() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_btns = {}
	_body = Control.new()
	_body.size = SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_body)

	# top: back, title plaque, gold and gems
	_pic(SET + "back.png", Rect2(28, 22, 160, 160))
	_hit("back", Rect2(28, 22, 160, 160), "Back", 80)
	_text("BACK", Vector2(262, 104), 130, 40, CREAM, true, "head")
	_pic(ART + "title.png", Rect2(645, 14, 710, 190))
	_text("CROWN 96", Vector2(1000, 76), 170, 24, GOLD, true, "head")
	_text("MERCHANT", Vector2(1000, 132), 440, 56, GOLD, true, "head")
	_pill(Rect2(1540, 76, 190, 56), "res://assets/icons/gold.png", int(st.get("gold", 0)))
	_pill(Rect2(1770, 76, 170, 56), "res://assets/icons/gem_currency.png", int(st.get("gems", 0)))

	# the merchant's words
	var br := Rect2(470, 214, 318, 193)
	_pic(ART + "bubble.png", br, false)
	var l := Label.new()
	l.text = say
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
	var px := 28
	if say.length() > 60:
		px = 24
	if say.length() > 90:
		px = 21
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = br.position + Vector2(24, 12)
	l.size = Vector2(br.size.x - 48, br.size.y * 0.78 - 20)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(l)

	# tabs
	var tx := 880.0
	for tb in [["buy", "BUY"], ["sell", "SELL"]]:
		var on: bool = tab == tb[0]
		var tr := Rect2(tx, 204, 300, 112)
		_pic(ART + ("tab_on.png" if on else "tab_off.png"), tr.grow_individual(0, 14 if on else 0, 0, 14 if on else 0), false)
		_text(tb[1], tr.get_center() + Vector2(0, -2), 220, 46, Color.WHITE if on else GOLD, true)
		_hit("tab:" + String(tb[0]), tr, tb[1])
		tx += 330.0

	if tab == "buy":
		_buy()
	else:
		_sell()
	_ad()

func _buy() -> void:
	var goods: Array = st.get("goods", [])
	for i in mini(goods.size(), 6):
		var g: Dictionary = goods[i]
		var id := "buy:" + String(g["id"])
		var r := Rect2(870 + (i % 3) * 330, 346 + (i / 3) * 384, 296, 372)
		var lit := chosen == id
		_pic(ART + ("card_on.png" if lit else "card.png"), r, false)
		_text(String(g["name"]), Vector2(r.get_center().x, r.position.y + 50), 236, 28, INK, false, "bold")
		var tile := Rect2(r.get_center().x - 70, r.position.y + 74, 140, 140)
		_pic(ART + "tile_%s.png" % String(g.get("tile", "brown")), tile)
		_pic(String(g["icon"]), tile.grow(-22))
		_text("You carry %d/%d" % [int(g["have"]), int(g["max"])], Vector2(r.get_center().x, r.position.y + 232), 230, 22, Color("#6b4a2a"), false, "medium")
		var full := int(g["have"]) >= int(g["max"])
		var poor := int(st.get("gold", 0)) < int(g["price"])
		var cx := r.get_center().x
		_pic("res://assets/icons/gold.png", Rect2(cx - 62, r.position.y + 248, 40, 40))
		_text(_num(int(g["price"])), Vector2(cx + 22, r.position.y + 267), 110, 34, RED if poor else INK, false, "bold")
		var b := Rect2(cx - 124, r.position.y + 296, 248, 86)
		if done == id:
			_pic(ART + "seal.png", Rect2(cx - 112, b.position.y + 6, 52, 52))
			_text("Confirmed", Vector2(cx + 28, b.position.y + 31), 170, 34, Color("#1f7a34"), false, "bold")
		else:
			_pic(ART + ("btn_off.png" if full or poor else "btn_buy.png"), b, false)
			_text("FULL" if full else "BUY", b.get_center() + Vector2(0, -3), 170, 42, Color.WHITE, true)
		_hit(id, r.grow_individual(0, 0, 0, 14), "Buy " + String(g["name"]), 16)

func _sell() -> void:
	var inv: Array = st.get("inv", [])
	var per := COLS * ROWS
	var pages := maxi(1, int(ceil(inv.size() / float(per))))
	sell_page = sell_page % pages
	if inv.is_empty():
		_text("Your pack is empty.", Vector2(1350, 560), 600, 40, CREAM, true, "medium")
	for n in mini(per, inv.size() - sell_page * per):
		var it: Dictionary = inv[sell_page * per + n]
		var id := "sell:" + String(it["id"])
		var r := Rect2(872 + (n % COLS) * 160, 344 + (n / COLS) * 160, 148, 148)
		_pic(ART + "tile_%s.png" % RAR_TILE[clampi(int(it["rar"]), 0, 4)], r, false)
		_pic(String(it["icon"]), r.grow(-24))
		if chosen == id:
			var ring := ReferenceRect.new()
			ring.border_color = Color("#ffe07a")
			ring.border_width = 7.0
			ring.editor_only = false
			ring.position = r.position - Vector2(3, 3)
			ring.size = r.size + Vector2(6, 6)
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_body.add_child(ring)
			_text(_num(int(it["val"])), Vector2(r.get_center().x, r.end.y - 22), 130, 28, GOLD, true)
		_hit(id, r, "Sell " + String(it["name"]), 12)
	# under the grid: what just happened, sell all Common, next page
	var y := 1000.0
	if done.begins_with("sell"):
		_pic(ART + "seal.png", Rect2(880, y - 30, 60, 60))
		_text("Confirmed", Vector2(1040, y - 1), 190, 38, CREAM, true)
	var junk := int(st.get("junk", 0))
	if junk > 0:
		var jr := Rect2(1180, y - 48, 430, 96)
		_pic(ART + ("tab_on.png" if chosen == "sellall" else "tab_off.png"), jr, false)
		_text("SELL ALL COMMON  +%s" % _num(junk), jr.get_center() + Vector2(0, -2), 340, 32, Color.WHITE if chosen == "sellall" else GOLD, true)
		_hit("sellall", jr, "Sell all Common")
	if pages > 1:
		var pr := Rect2(1640, y - 44, 190, 88)
		_pic(ART + "btn_buy.png", pr, false)
		_text("MORE %d/%d" % [sell_page + 1, pages], pr.get_center() + Vector2(0, -3), 140, 30, Color.WHITE, true)
		_hit("page", pr, "More")

func _ad() -> void:
	var ad: Dictionary = st.get("ad", {})
	if not bool(ad.get("offered", true)):
		return
	var left := int(ad.get("left", 0))
	var r := Rect2(214, 884, 420, 170)
	var p := _pic(ART + "ad_plate.png", r, false)
	var open := left > 0 and bool(ad.get("ready", true))
	if not open:
		p.modulate = Color(0.72, 0.72, 0.72, 0.9)
	_text("FREE GOLD", Vector2(r.position.x + 262, r.position.y + 62), 220, 38, GOLD, true)
	var sub := "watch an ad: +%s" % _num(int(ad.get("amount", 0)))
	if left <= 0:
		sub = "come back tomorrow"
	elif not open:
		sub = "no ad ready now"
	_text(sub, Vector2(r.position.x + 262, r.position.y + 108), 220, 28, CREAM, true, "medium")
	if open:
		_hit("ad", r, "Free gold")

## Tests: press a button by its id (twice to trade).
func press(id: String) -> void:
	if id == "sell:first" and not st.get("inv", []).is_empty():
		id = "sell:" + String(st["inv"][0]["id"])
	if _btns.has(id):
		(_btns[id] as Button).pressed.emit()
