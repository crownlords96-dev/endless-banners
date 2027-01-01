class_name OffersShelf
## The store's Daily and Supplies pages (rules: scripts/offers.gd). "m" is main.gd.
## Yahya's Gemini art goes in assets/art/offers/ (daily_banner, supply_banner, ribbon,
## chest_1..3, card_<gems|shards|books|mats>, welcome_hall, welcome_chest); until a picture exists a stand-in is used.

const ART := "res://assets/art/offers/"
const DIMC := Color("#d8c8a8")
const CREAM := Color("#fff2c8")
const STAND_CHEST := ["wood", "silver", "gold"]
const STAND_CARD := {"sup_gems": "res://assets/art/store/gems_5.png", "sup_shards": "res://assets/art/tavern/item_shard.png",
	"sup_books": "res://assets/art/tavern/item_xp_m.png", "sup_mats": "res://assets/icons/mat_iron.png"}

static func _art(name: String, stand: String) -> String:
	for ext in [".png", ".jpg"]:
		if ResourceLoader.exists(ART + name + ext):
			return ART + name + ext
	return stand

static func _word(m, t: String, size: int, col: Color, wrap := false) -> Label:
	var l: Label = m.lbl(t, size, col, m.F_HEAD_B if size >= 13 else m.F_BODY, wrap)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	return l

static func _pic(m, path: String, size: float) -> Control:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p: TextureRect = m.img(path, size)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cc.add_child(p)
	return cc

## The wide banner on top: a painted picture behind two lines of words and the day's clock.
static func _banner(m, art: String, a: String, b: String, c1: Color) -> void:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(0, 78)
	pc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	pc.add_theme_stylebox_override("panel", m._tsb(c1, Color("#ffd979"), 12, 2, 2, 0))
	var path := _art(art, "")
	if path != "":
		var t := TextureRect.new()
		t.texture = m.tex(path)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(t)
		var sh := TextureRect.new()
		var gt := GradientTexture2D.new()
		gt.gradient = Gradient.new()
		gt.gradient.set_color(0, Color(0.05, 0.03, 0.05, 0.75))
		gt.gradient.set_color(1, Color(0.05, 0.03, 0.05, 0.0))
		gt.fill_to = Vector2(0.55, 0)
		sh.texture = gt
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(sh)
	var mc := MarginContainer.new()
	for s in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + s, 14)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	for w in [[a, 20, CREAM], [b, 12, Color("#ffe08a")]]:
		var l := _word(m, w[0], w[1], w[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	v.add_child(_clock(m))
	mc.add_child(v)
	pc.add_child(mc)
	m.add(pc)

## Yahya's moving picture: the still hall, and over its left end the chest's 30 frames
## (6 in a row), played forward and back so that the loop has no jump.
static func _welcome_pic(hall: Texture2D, chest: Texture2D) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var cell := Vector2(chest.get_width() / 6.0, chest.get_height() / 5.0)
	c.draw.connect(func():
		var h := c.size.y
		c.draw_texture_rect(hall, Rect2(0, 0, h * hall.get_width() / hall.get_height(), h), false)
		var k := int(Time.get_ticks_msec() / 100.0) % 58
		k = k if k < 30 else 58 - k
		c.draw_texture_rect_region(chest, Rect2(0, 0, h * cell.x / cell.y, h), Rect2(Vector2(k % 6, k / 6) * cell, cell)))
	var tm := Timer.new()
	tm.wait_time = 0.1
	tm.autostart = true
	tm.timeout.connect(c.queue_redraw)
	c.add_child(tm)
	return c

## The welcome chest of a new hero: a card over the daily chests with its own clock.
static func _welcome(m) -> void:
	var o := Offers.WELCOME
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(0, 96)
	pc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	pc.add_theme_stylebox_override("panel", m._tsb(Color("#4a1420"), Color("#ffd979"), 12, 2, 2, 0))
	var hall := _art("welcome_hall", "")
	if hall != "":
		pc.custom_minimum_size.y = 118
		pc.add_theme_stylebox_override("panel", m._tsb(Color("#1d1411"), Color("#ffd979"), 12, 2, 2, 0))
		pc.add_child(_welcome_pic(m.tex(hall), m.tex(_art("welcome_chest", ""))))
	var mc := MarginContainer.new()
	for s in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + s, 14)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	if hall != "":
		mc.add_theme_constant_override("margin_left", 176)  # past the painted chest
	else:
		h.add_child(_pic(m, _art("chest_3", Tavern.chest_tex("gold")), 82))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var a := _word(m, "WELCOME CHEST", 18, CREAM)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(a)
	var d := _word(m, "", 12, Color("#ffe08a"))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(d)
	var tick := func():
		var left := Offers.welcome_left()
		d.text = "For new heroes, once. Ends in %s" % ("%dd %s" % [left / 86400, Tavern.fmt_time(left % 86400)] if left >= 86400 else Tavern.fmt_time(left))
		if left <= 0 and m.panel == "treasury":
			m.v_treasury()
	tick.call()
	var tm := Timer.new()
	tm.wait_time = 1.0
	tm.autostart = true
	tm.timeout.connect(tick)
	d.add_child(tm)
	var ch := _chips(m, o) as HFlowContainer
	ch.alignment = FlowContainer.ALIGNMENT_BEGIN
	v.add_child(ch)
	h.add_child(v)
	var b := _btn(m, Store.pack_price(o["pid"]), _buy.bind(m, String(o["pid"])), "cash")
	b.custom_minimum_size = Vector2(150, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	mc.add_child(h)
	pc.add_child(mc)
	m.add(pc)

## "New day in 05:12:44", counting down; the page is drawn again when the day turns.
static func _clock(m) -> Label:
	var l := _word(m, "", 11, DIMC)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var day := Offers.today()
	var tick := func():
		l.text = "New day in %s" % Tavern.fmt_time(Offers.to_reset())
		if Offers.today() != day and m.panel == "treasury":
			m.v_treasury()
	tick.call()
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(tick)
	l.add_child(t)
	return l

## What is inside, as small pictures with a number.
static func _chips(m, rw: Dictionary) -> Control:
	var f := HFlowContainer.new()
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 0)
	var list := []
	if int(rw.get("gems", 0)) > 0:
		list.append([Store.GEM_ICON, int(rw["gems"]), "Gems"])
	for it in rw.get("items", {}):
		list.append([Tavern.icon(it), int(rw["items"][it]), Tavern.item_name(it)])
	for k in rw.get("keys", {}):
		list.append([Tavern.key_tex(k), int(rw["keys"][k]), "%s Key" % String(Tavern.chest(k)["n"]).trim_suffix(" Chest")])
	for e in list:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 1)
		h.tooltip_text = "%d %s" % [e[1], e[2]]
		h.add_child(_pic(m, e[0], 22))
		h.add_child(_word(m, "x%d" % e[1], 12, CREAM))
		f.add_child(h)
	return f

static func _card(m, col: Color) -> Array:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._tsb(Color(0.13, 0.07, 0.04, 0.92), Color(col, 0.85), 12, 2, 4, 6))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	return [pc, v]

static func _btn(m, text: String, cb: Callable, kind: String) -> Button:
	return BuyFx.attach(m._tr_btn(text, cb, kind, 40), true)

static func _gem_line(m, before: String, n: int, size: int) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.add_child(_word(m, before, size, CREAM))
	h.add_child(_word(m, m._commas(n), size, Color("#ffb53d")))
	h.add_child(_pic(m, Store.GEM_ICON, size + 4))
	return h

static func _test_note(m) -> void:
	if Store.test_mode():
		m.add(m.rt("[center][color=#ffd24a]Test mode: these offers are free until billing is connected.[/color][/center]", 11))

# ---------------- pages ----------------

static func daily(m) -> void:
	_banner(m, "daily_banner", "TODAY'S CHESTS", "Each chest can be bought once a day.", Color("#6b2a14"))
	if Offers.welcome_left() > 0:
		_welcome(m)
	# all three for less
	var bar := PanelContainer.new()
	var rb := _art("ribbon", "")
	var body := MarginContainer.new()
	if rb != "":
		bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var t2 := NinePatchRect.new()  # ends keep their shape, the cloth between them stretches
		t2.texture = m.tex(rb)
		t2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t2.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t2.patch_margin_left = 300
		t2.patch_margin_right = 140
		var hold := Control.new()
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.custom_minimum_size.y = 62
		hold.add_child(t2)
		hold.resized.connect(func():
			var k := hold.size.y / t2.texture.get_height()
			t2.scale = Vector2(k, k)
			t2.size = Vector2(hold.size.x / k, t2.texture.get_height()))
		bar.add_child(hold)
		body.add_theme_constant_override("margin_left", 80)
		body.add_theme_constant_override("margin_right", 40)
		body.add_theme_constant_override("margin_bottom", 13)
	else:
		bar.add_theme_stylebox_override("panel", m._tsb(Color("#8c1f2b"), Color("#ffd979"), 10, 2, 4, 6))
	bar.add_child(body)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var t := _word(m, "Take all three chests of today together!", 14, CREAM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var all := String(Offers.BUNDLE["pid"])
	if Offers.can_buy(all):
		var old: RichTextLabel = m.rt("[s]%s[/s]" % Offers.BUNDLE["old"], 13)
		old.autowrap_mode = TextServer.AUTOWRAP_OFF
		old.fit_content = true
		old.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(old)
	var ab := _btn(m, Store.pack_price(all) if Offers.can_buy(all) else "Tomorrow", _buy.bind(m, all), "cash" if Offers.can_buy(all) else "off")
	ab.custom_minimum_size = Vector2(136, 36)
	ab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ab)
	body.add_child(h)
	m.add(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for i in Offers.DAILY.size():
		var o: Dictionary = Offers.DAILY[i]
		var c := _card(m, Color(o["c"]))
		var v: VBoxContainer = c[1]
		var can := Offers.can_buy(o["pid"])
		v.add_child(_word(m, o["n"], 14, Color(o["c"]).lightened(0.3)))
		var p := _pic(m, _art("chest_%d" % (i + 1), Tavern.chest_tex(STAND_CHEST[i])), 92)
		p.modulate.a = 1.0 if can else 0.5
		v.add_child(p)
		v.add_child(_gem_line(m, "GET", int(o["gems"]), 16))
		var rest := o.duplicate()
		rest.erase("gems")
		v.add_child(_chips(m, rest))
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sp)
		v.add_child(_btn(m, Store.pack_price(o["pid"]) if can else "✓ Bought today", _buy.bind(m, o["pid"]), "cash" if can else "off"))
		row.add_child(c[0])
	m.add(row)
	_test_note(m)

static func supply(m) -> void:
	_banner(m, "supply_banner", "SUPPLIES", "Gems now, then a gift every day. A missed day is lost.", Color("#1f3350"))
	var g := GridContainer.new()
	g.columns = 4 if m.vw() >= 700.0 else 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for o in Offers.SUPPLY:
		g.add_child(_supply_card(m, o))
	m.add(g)
	_test_note(m)

## One supply: Yahya's satchel card (picture above, plain leather below) with the words
## and the button on the leather.
static func _supply_card(m, o: Dictionary) -> Control:
	var pid := String(o["pid"])
	var left := Offers.days_left(pid)
	var path := _art("card_" + pid.trim_prefix("sup_"), "")
	var pc: PanelContainer
	var v: VBoxContainer
	if path != "":
		pc = PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var t := TextureRect.new()
		t.texture = m.tex(path)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(t)
		var mc := MarginContainer.new()
		for sd in ["left", "right"]:
			mc.add_theme_constant_override("margin_" + sd, 14)
		mc.add_theme_constant_override("margin_bottom", 13)
		v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		# the picture's share of the card: the words start on the flap under it
		var top := Control.new()
		v.add_child(top)
		pc.resized.connect(func(): top.custom_minimum_size.y = roundf(pc.size.x * 0.83))
		mc.add_child(v)
		pc.add_child(mc)
	else:
		var c := _card(m, Color(o["c"]))
		pc = c[0]
		v = c[1]
		v.add_child(_pic(m, STAND_CARD[pid], 72))
	v.add_child(_word(m, "%d-Day %s" % [int(o["days"]), o["n"]], 13, CREAM))
	if left == 0:
		v.add_child(_gem_line(m, "NOW", int(o["gems"]), 15))
	else:
		v.add_child(_word(m, "%d %s left" % [left, "day" if left == 1 else "days"], 15, Color("#8ff0c0")))
	v.add_child(_word(m, "Every day:", 11, Color("#f0dcb4")))
	v.add_child(_chips(m, o["day"]))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var b: Button
	if Offers.can_claim(pid):
		b = _btn(m, "Claim", _claim.bind(m, pid), "gold")
	elif Offers.can_buy(pid):
		b = _btn(m, Store.pack_price(pid), _buy.bind(m, pid), "cash")
	else:
		b = _btn(m, "✓ Claimed", func(): pass, "off")
	b.custom_minimum_size.y = 34
	v.add_child(b)
	return pc

static func _buy(m, pid: String) -> void:
	Store.buy_offer(pid, func(txt: String):
		if txt != "":
			Sfx.play("coin")
			m.toast("You got %s!" % txt)
		else:
			m.toast("The purchase did not go through.")
		if m.panel == "treasury":
			m.v_treasury())

static func _claim(m, pid: String) -> void:
	var txt := Offers.claim(pid)
	if txt != "":
		Sfx.play("coin")
		m.toast("You got %s!" % txt)
	m.v_treasury()
