extends Control
## The Arena victory page (Yahya, Dec 16): a full screen of its own, not the
## road victory. A VICTORY ribbon over the arena, then the duel's numbers side
## by side (you / your opponent): damage dealt and taken, HP left, potions,
## critical hits and the duel time, a "Skills used" card with how many times
## each skill was used, the rewards, and the buttons.
## Pictures come from Yahya's Gemini art in assets/art/arena_win/ (prompts:
## /mnt/project-files/crown96-arena-victory/GEMINI_PROMPTS.md); every one that
## is missing is drawn in code, so the page works before the art arrives.
## Built for online PvP: the numbers come in as a plain Dictionary (battle.match_stats()
## now, the server's match record later).

signal back_arena
signal to_lobby
signal rematch

const ART := "res://assets/art/arena_win/"
const GOLD := Color("#f5c451")
const CREAM := Color("#f3e3c0")
const DIMC := Color("#c9b48a")
const OUT := Color("#3a1d10")
const FOE_C := Color("#ff9b8a")
const YOU_C := Color("#9fe0ff")
## Stat rows: [icon file, label, key]. Icon files are cut from the Gemini icon sheet.
const HERO_W := 140.0      # the hero's column on the left (design px)
const ROWS := [["damage", "Damage dealt", "dmg"], ["taken", "Damage taken", "taken"], ["heart", "Health left", "hp"],
	["potion", "Potions used", "potions"], ["crit", "Critical hits", "crits"], ["time", "Duel time", "secs"]]
const ACT_NAMES := {"strike": "Strike", "heavy": "Heavy Blow", "guard": "Guard", "slide": "Slide", "jump": "Jump"}
const ACT_ICONS := {"strike": "res://assets/art/skills/might.png", "heavy": "res://assets/art/skills/fury.png",
	"guard": "res://assets/art/skills/ironskin.png", "slide": "res://assets/art/skills/swift.png", "jump": "res://assets/art/moves/jump.png"}

var ms: Dictionary = {}      # battle.match_stats(): {p:{dmg,potions,crits,uses,hp,max,name,cls}, e:{...}, secs}
var reward: Dictionary = {}  # {gold, rank (int or {tier, points, delta}), opp {name, cls, lvl}}
var won := true              # false = the Arena DEFEAT page: same numbers, kneeling hero
var can_rematch := true      # the Rematch button (off when no challenge is left)
var cmdr3d := ""             # the player's commander (rig id): his 3D model stands on the left
var hero_tex: Texture2D      # Look.hero_texture(): the hero's rig, recoloured, with his weapon
var make_btn: Callable       # (text, cb, kind) -> Button: the game's own buttons
var font: Font
var font_b: Font
var k := 1.0                 # scale against the 720x405 design screen
var _t := 0.0
var _hp_fill := 0.0          # HP bars fill in once the page is up
## The winning blow (Battle3D.reel): played slowly behind the page, which then fades in
## over its last picture (Yahya, Jan 2). Empty = the usual background.
var reel: Array = []
const REEL_FPS := 7.0
var _reel_rect: TextureRect
var _reel_t := 0.0
var _reel_shown := false

func setup(match_stats: Dictionary, rew: Dictionary, is_win := true) -> void:
	ms = match_stats
	reward = rew
	won = is_win

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")
	font_b = load("res://assets/fonts/cinzel_bold.tres")
	resized.connect(_build)
	_build.call_deferred()
	_sounds()

## Higgsfield sounds (Dec 17): the stats card slams in, then a chime when the rank went up.
## The fanfare / defeat sting itself is the jingle main plays when the duel ends.
func _sounds() -> void:
	await get_tree().create_timer(0.35 + (reel.size() / REEL_FPS if won else 0.0)).timeout
	if not is_inside_tree():
		return
	Sfx.play("stat_reveal")
	var rk = reward.get("rank", 0)
	var up: bool = int(rk.get("delta", 0)) > 0 if rk is Dictionary else (won and int(rk) > 0)
	if not up:
		return
	await get_tree().create_timer(0.9).timeout
	if is_inside_tree():
		Sfx.play("rank_up")

func _process(delta: float) -> void:
	_t += delta
	if _reel_rect != null and not reel.is_empty():
		_reel_t += delta
		_reel_rect.texture = reel[mini(reel.size() - 1, int(_reel_t * REEL_FPS))]
		if not _reel_shown and _reel_t >= reel.size() / REEL_FPS + 0.35:
			# the blow has played: the results come up over its last picture
			_reel_shown = true
			for c in get_children():
				if c != _reel_rect:
					c.create_tween().tween_property(c, "modulate:a", 1.0, 0.6)
	_hp_fill = minf(1.0, _hp_fill + delta * 1.2)
	queue_redraw()
	for b in get_tree().get_nodes_in_group("aw_hpbar"):
		if is_ancestor_of(b):
			b.queue_redraw()

# ---------------- helpers ----------------
func _tex(name: String) -> Texture2D:
	for ext in [".png", ".jpg", ".webp"]:
		var p: String = ART + name + ext
		if ResourceLoader.exists(p):
			return load(p)
	return null

func _ptex(path: String) -> Texture2D:
	return load(path) if path != "" and ResourceLoader.exists(path) else null

func _lbl(text: String, size: float, col: Color, bold := false, outline := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_b if bold else font)
	l.add_theme_font_size_override("font_size", int(round(size * k)))
	l.add_theme_color_override("font_color", col)
	if outline > 0.0:
		l.add_theme_color_override("font_outline_color", OUT)
		l.add_theme_constant_override("outline_size", int(round(outline * k)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _icon(tx: Texture2D, s: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tx
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.custom_minimum_size = Vector2(s, s) * k
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## A card: Yahya's panel picture as a 9-slice, or a dark glass box with a gold rim.
func _card() -> PanelContainer:
	var pc := PanelContainer.new()
	var pt := _tex("panel")
	if pt != null:
		var sb := StyleBoxTexture.new()
		sb.texture = pt
		var m := pt.get_width() * 0.12
		sb.texture_margin_left = m
		sb.texture_margin_right = m
		sb.texture_margin_top = m
		sb.texture_margin_bottom = m
		# clear of the gold corner pieces (Yahya: names ran into the frame)
		sb.content_margin_left = 26.0 * k
		sb.content_margin_right = 30.0 * k
		sb.content_margin_top = 18.0 * k
		sb.content_margin_bottom = 14.0 * k
		pc.add_theme_stylebox_override("panel", sb)
	else:
		var sf := StyleBoxFlat.new()
		sf.bg_color = Color("#1a1210e0")
		sf.border_color = Color("#c99a3c")
		sf.set_border_width_all(maxi(2, int(round(2.0 * k))))
		sf.set_corner_radius_all(int(round(8.0 * k)))
		sf.set_content_margin_all(10.0 * k)
		sf.shadow_color = Color(0, 0, 0, 0.45)
		sf.shadow_size = int(round(6.0 * k))
		pc.add_theme_stylebox_override("panel", sf)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

func _stat_icon(name: String) -> Control:
	var tx := _tex("icon_" + name)
	if tx != null:
		return _icon(tx, 22)
	# code fallback: a small gold coin with the row's letter, until the icon sheet comes
	var c := Control.new()
	c.custom_minimum_size = Vector2(22, 22) * k
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = {"damage": Color("#e0623a"), "taken": Color("#8a9bb0"), "heart": Color("#e0465a"),
		"potion": Color("#d0405a"), "crit": Color("#ffd23f"), "time": Color("#c9a66b"), "gold": GOLD, "rank": Color("#e9c46a")}.get(name, GOLD)
	c.draw.connect(func():
		var r := c.size.x * 0.45
		c.draw_circle(c.size / 2.0, r, OUT)
		c.draw_circle(c.size / 2.0, r - 1.5 * k, col))
	return c

func _fmt(key: String, sd: Dictionary) -> String:
	match key:
		"hp":
			return "%d / %d" % [int(sd.get("hp", 0)), int(sd.get("max", 0))]
		"secs":
			var s := int(round(float(ms.get("secs", 0.0))))
			return "%d:%02d" % [s / 60, s % 60]
	return _num(int(sd.get(key, 0)))

func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ---------------- build ----------------
func _build() -> void:
	if size.x < 10.0:
		return
	k = minf(size.x / 720.0, size.y / 405.0)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var me: Dictionary = ms.get("p", {})
	var foe: Dictionary = ms.get("e", {})
	me["taken"] = int(foe.get("dmg", 0))
	foe["taken"] = int(me.get("dmg", 0))
	# background: Yahya's arena picture, else a dark gold gradient (drawn in _draw)
	var bg := _tex("bg")
	if bg != null:
		var br := TextureRect.new()
		br.texture = bg
		br.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		br.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		br.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		br.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not won:
			br.modulate = Color(0.5, 0.45, 0.5)   # the same arena, dimmed after a defeat
		add_child(br)
	# light rays + confetti behind the ribbon (a win only)
	if won:
		var rays: Control = load("res://scripts/victory_fx.gd").new()
		rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rays.center_k = Vector2(0.5, 0.1)
		add_child(rays)
	var fx := _tex("fx" if won else "fx_lose")
	if fx != null:
		var fr := _FxStrip.new()
		fr.sheet = fx
		fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fr)

	# the hero, big, in his victory pose (kneeling after a defeat), from under
	# the ribbon down to the bottom edge
	if cmdr3d != "" and Char3D.for_commander(cmdr3d) != "":
		# the commander's 3D model standing at ease on the left (Yahya, Dec 23)
		var st: Control = load("res://scripts/lobby_stage.gd").new()
		st.rig_id = cmdr3d
		st.face_right = true
		st.feet_y = 0.93
		st.position = Vector2(6.0 * k, 86.0 * k)
		st.size = Vector2((HERO_W + 22.0) * k, size.y - 86.0 * k)
		add_child(st)
	else:
		var hs := _HeroStage.new()
		hs.tex = hero_tex
		hs.won = won
		hs.cls = String(ms.get("p", {}).get("cls", "knight"))
		hs.position = Vector2(4.0 * k, 34.0 * k)
		hs.size = Vector2((HERO_W + 14.0) * k, size.y - 34.0 * k)
		add_child(hs)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + side, int(round(18.0 * k)))
	mc.add_theme_constant_override("margin_top", int(round(4.0 * k)))
	mc.add_theme_constant_override("margin_bottom", int(round(8.0 * k)))
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(round(6.0 * k)))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(col)

	# --- header: ribbon with VICTORY, then who was beaten ---
	var hdr := Control.new()
	hdr.custom_minimum_size = Vector2(0, 62.0 * k)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rib := _tex("ribbon" if won else "ribbon_lose")
	var own_rib := rib != null
	if rib == null and won:
		rib = _ptex("res://assets/art/victory/ribbon.png")
	if rib != null:
		var rr := _icon(rib, 0)
		rr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hdr.add_child(rr)
	if own_rib or rib == null:
		# Yahya's ribbon is empty: the word is the game's
		var vt := _lbl("VICTORY" if won else "DEFEAT", 34, Color("#fff3c4") if won or own_rib else Color("#ff8a72"), true, 8)
		vt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if own_rib:
			vt.offset_top = (12.0 if won else 8.0) * k   # under the crown, on the cloth
		hdr.add_child(vt)
	col.add_child(hdr)
	var opp := String(foe.get("name", reward.get("opp", {}).get("name", reward.get("name", "your opponent"))))
	var st := ("ARENA DUEL  ·  You defeated %s" if won else "ARENA DUEL  ·  %s won the duel") % opp
	var rds: Array = ms.get("rounds", [])
	if rds.size() == 2:
		st += "  ·  Rounds %d - %d" % [int(rds[0]), int(rds[1])]
	var sub := _lbl(st, 15, CREAM, false, 5)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	# --- body: stats (left) and skills used (right) ---
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(round(10.0 * k)))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(body)
	# room on the left for the hero (drawn big over the whole left side, below)
	var hole := Control.new()
	hole.custom_minimum_size = Vector2(HERO_W * k, 0)
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(hole)
	var sc := _card()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.4
	body.add_child(sc)
	var sv := VBoxContainer.new()
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.add_child(sv)
	var sg := _stats_grid(me, foe)
	sg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(sg)
	# the rewards sit at the bottom of the stats card
	var rw := HBoxContainer.new()
	rw.add_theme_constant_override("separation", int(round(8.0 * k)))
	rw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(rw)
	var kc := _card()
	kc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(kc)
	kc.add_child(_skills_box(me))

	# --- footer: rewards, then the buttons ---
	var ft := HBoxContainer.new()
	ft.add_theme_constant_override("separation", int(round(10.0 * k)))
	ft.alignment = BoxContainer.ALIGNMENT_CENTER
	ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ft)
	if int(reward.get("gold", 0)) > 0:
		rw.add_child(_reward_pill("gold", "+" + _num(int(reward.get("gold", 0))) + " gold"))
	if reward.has("health"):
		# Arena injuries (scripts/hospital.gd): the commander's health after this duel
		rw.add_child(_reward_pill("health", "Health %d%% (-%d%%)" % [int(reward["health"]), int(reward.get("hurt", 0))]))
	var rk = reward.get("rank", 0)
	if rk is Dictionary:
		# online rank (tier, points, change this duel)
		var d := int(rk.get("delta", 0))
		rw.add_child(_reward_pill("rank", "%s  %s (%s%d)" % [String(rk.get("tier", "")), _num(int(rk.get("points", 0))), "+" if d >= 0 else "", d]))
	elif int(rk) > 0:
		rw.add_child(_reward_pill("rank", "Rank #%d" % int(rk)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ft.add_child(sp)
	var rb := _button("Rematch", func(): rematch.emit(), "gold", "red", "rematch")
	rb.disabled = not can_rematch
	ft.add_child(rb)
	ft.add_child(_button("Arena", func(): back_arena.emit(), "alt", "gold", "arena"))
	ft.add_child(_button("Lobby", func(): to_lobby.emit(), "alt", "bronze", "lobby"))
	_reel_under()

## With a reel: its pictures cover the whole page behind everything, a little darkened so
## the numbers read, and the rest waits unseen until the blow has played.
func _reel_under() -> void:
	_reel_rect = null
	if not won or reel.is_empty():
		return
	_reel_rect = TextureRect.new()
	_reel_rect.texture = reel[mini(reel.size() - 1, int(_reel_t * REEL_FPS))]
	_reel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_reel_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_reel_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reel_rect)
	move_child(_reel_rect, 0)
	for c in get_children():
		if c == _reel_rect:
			continue
		if c is TextureRect and c.get_index() == 1 and _tex("bg") != null:
			c.visible = false            # the still arena picture gives way to the blow
			continue
		if not _reel_shown:
			c.modulate.a = 0.0

## Yahya's Gemini buttons (Dec 17): plate btn_<plate>.png / btn_<plate>_p.png (pressed)
## as 9-slices, icon bicon_<icon>.png on the left, the word written by the game.
const PLATE_INK := {"red": Color("#fff1cf"), "gold": Color("#3a1d10"), "bronze": Color("#f3e3c0")}
func _plate_sb(tx: Texture2D, grey := false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tx
	sb.texture_margin_left = 26
	sb.texture_margin_right = 26
	sb.texture_margin_top = 24
	sb.texture_margin_bottom = 24
	sb.content_margin_left = 10.0 * k
	sb.content_margin_right = 12.0 * k
	if grey:
		sb.modulate_color = Color(0.45, 0.42, 0.42)
	return sb

func _button(text: String, cb: Callable, kind: String, plate := "", icon := "") -> Button:
	var pt := _tex("btn_" + plate) if plate != "" else null
	if pt != null:
		var b := Button.new()
		b.text = text.to_upper()
		b.pressed.connect(func(): Sfx.play("plate_click"))
		b.pressed.connect(cb)
		var pp := _tex("btn_%s_p" % plate)
		b.add_theme_stylebox_override("normal", _plate_sb(pt))
		b.add_theme_stylebox_override("hover", _plate_sb(pt))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", _plate_sb(pp if pp != null else pt))
		b.add_theme_stylebox_override("disabled", _plate_sb(pt, true))
		b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", int(round(17.0 * k)))
		var ink: Color = PLATE_INK.get(plate, Color.WHITE)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, ink)
		b.add_theme_color_override("font_disabled_color", Color(0.75, 0.72, 0.7))
		var ic := _tex("bicon_" + icon) if icon != "" else null
		if ic != null:
			b.icon = ic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", int(round(28.0 * k)))
			b.add_theme_constant_override("h_separation", int(round(5.0 * k)))
		b.custom_minimum_size = Vector2(118.0 * k, 38.0 * k)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return b
	var b: Button
	if make_btn.is_valid():
		b = make_btn.call(text, cb, kind)
	else:
		b = Button.new()
		b.text = text
		b.pressed.connect(cb)
	b.custom_minimum_size = Vector2(112.0 * k, 40.0 * k)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _reward_pill(icon: String, text: String) -> Control:
	var pc := PanelContainer.new()
	var sf := StyleBoxFlat.new()
	sf.bg_color = Color("#2a1a0ee6")
	sf.border_color = Color("#c99a3c")
	sf.set_border_width_all(maxi(1, int(round(2.0 * k))))
	sf.set_corner_radius_all(int(round(14.0 * k)))
	sf.content_margin_left = 8.0 * k
	sf.content_margin_right = 12.0 * k
	sf.content_margin_top = 3.0 * k
	sf.content_margin_bottom = 3.0 * k
	pc.add_theme_stylebox_override("panel", sf)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(round(6.0 * k)))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var it := _tex("icon_" + icon)
	if it == null and icon == "gold":
		it = _ptex("res://assets/icons/gold.png")
	if it == null and icon == "health":
		it = _ptex("res://assets/art/hospital/heart.png")
	if it == null and icon == "rank":
		it = _ptex("res://assets/icons/arena.png")
	h.add_child(_icon(it, 22) if it != null else _stat_icon(icon))
	h.add_child(_lbl(text, 15, GOLD, true, 4))
	pc.add_child(h)
	return pc

func _stats_grid(me: Dictionary, foe: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(round(3.0 * k)))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", int(round(10.0 * k)))
	g.add_theme_constant_override("v_separation", int(round(4.0 * k)))
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)
	# column heads: the two fighters
	g.add_child(_lbl("Duel stats", 15, GOLD, true, 4))
	var yn := _lbl(String(me.get("name", "You")), 13, YOU_C, true, 4)
	yn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# a long name goes on two lines rather than being cut
	yn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	yn.max_lines_visible = 2
	yn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	yn.custom_minimum_size.x = 80.0 * k
	g.add_child(yn)
	var fn := _lbl(String(foe.get("name", "Foe")), 13, FOE_C, true, 4)
	fn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# a long name goes on two lines rather than being cut
	fn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fn.max_lines_visible = 2
	fn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	fn.custom_minimum_size.x = 80.0 * k
	g.add_child(fn)
	for rw in ROWS:
		var key := String(rw[2])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", int(round(6.0 * k)))
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_stat_icon(String(rw[0])))
		var nl := _lbl(String(rw[1]), 14, CREAM)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nl)
		g.add_child(h)
		if key == "secs":
			# one time for the duel: shown once, across both columns
			g.add_child(Control.new())
			var tl := _lbl(_fmt(key, me), 15, Color.WHITE, true, 4)
			if key != "secs":
				CountUp.put.call_deferred(tl, tl.text, "", true, 1.5)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			g.add_child(tl)
			continue
		for sd in [me, foe]:
			if key == "hp":
				g.add_child(_hp_cell(sd, sd == me))
				continue
			var vl := _lbl(_fmt(key, sd), 15, Color.WHITE, true, 4)
			if key != "secs":
				CountUp.put.call_deferred(vl, vl.text, "", true, 1.5)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			# the better number of the two shines gold
			if key in ["dmg", "crits"] and int(sd.get(key, 0)) > int((foe if sd == me else me).get(key, 0)):
				vl.add_theme_color_override("font_color", GOLD)
			g.add_child(vl)
	return v

## HP left: a small bar that fills in, the number over it.
func _hp_cell(sd: Dictionary, mine: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(68.0, 20.0) * k
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_to_group("aw_hpbar")
	var frac := float(sd.get("hp", 0)) / maxf(1.0, float(sd.get("max", 1)))
	var fill := Color("#5fd16a") if mine else Color("#e0563f")
	c.draw.connect(func():
		var r := Rect2(Vector2(0, c.size.y * 0.2), Vector2(c.size.x, c.size.y * 0.6))
		c.draw_rect(r.grow(1.5 * k), OUT)
		c.draw_rect(r, Color("#2a1712"))
		var f := r
		f.size.x *= clampf(frac * ease(_hp_fill, 0.4), 0.0, 1.0)
		c.draw_rect(f, fill)
		c.draw_rect(Rect2(f.position, Vector2(f.size.x, f.size.y * 0.35)), Color(1, 1, 1, 0.22)))
	var l := _lbl("%d%%" % int(round(frac * 100.0)), 12, Color.WHITE, true, 4)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c

## "Skills used": one chip per skill the hero used, with how many times. Strike
## and the other basic actions come after the skills; potions have their own row.
func _skills_box(me: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(round(5.0 * k)))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kt := _lbl("Skills used", 15, GOLD, true, 4)
	kt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kt)
	var uses: Dictionary = me.get("uses", {})
	var rows: Array = []
	for key in uses:
		var a := String(key)
		if a == "potion":
			continue
		var basic := ACT_NAMES.has(a)
		rows.append({"key": a, "n": int(uses[key]), "basic": basic, "name": _act_name(a, me), "icon": _act_icon(a, me)})
	rows.sort_custom(func(x, y):
		if x["basic"] != y["basic"]:
			return not x["basic"]
		return int(x["n"]) > int(y["n"]))
	if rows.is_empty():
		var nl := _lbl("No skills used.", 13, DIMC)
		v.add_child(nl)
		return v
	var g := GridContainer.new()
	g.columns = 1
	g.add_theme_constant_override("h_separation", int(round(8.0 * k)))
	g.add_theme_constant_override("v_separation", int(round(4.0 * k)))
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)
	for rw in rows.slice(0, 7):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", int(round(5.0 * k)))
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tx := _ptex(String(rw["icon"]))
		h.add_child(_icon(tx, 26) if tx != null else _stat_icon("crit"))
		var nl := _lbl(String(rw["name"]), 13, CREAM)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.custom_minimum_size.x = 50.0 * k
		h.add_child(nl)
		var cl := _lbl("x%d" % int(rw["n"]), 15, GOLD if not rw["basic"] else Color.WHITE, true, 4)
		cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cl)
		g.add_child(h)
	return v

func _act_name(a: String, sd: Dictionary) -> String:
	if ACT_NAMES.has(a):
		return ACT_NAMES[a]
	if a.begins_with("mv:"):
		return String(Moves.find(a.substr(3)).get("n", "Move"))
	var cls := String(sd.get("cls", Data.S.get("cls", "knight") if Data.S != null else "knight"))
	if a == "skill2":
		cls = String(Data.second_cls()) if Data.S != null and String(Data.second_cls()) != "" else cls
	if a == "skill" or a == "skill2":
		return String(Data.CL.get(cls, {}).get("sk", "Skill"))
	return a.capitalize()

func _act_icon(a: String, sd: Dictionary) -> String:
	if ACT_ICONS.has(a):
		return ACT_ICONS[a]
	if a.begins_with("mv:"):
		return "res://assets/art/moves/%s.png" % a.substr(3)
	var cls := String(sd.get("cls", Data.S.get("cls", "knight") if Data.S != null else "knight"))
	if a == "skill2" and Data.S != null and String(Data.second_cls()) != "":
		cls = String(Data.second_cls())
	return "res://assets/art/skills/sig_%s.png" % cls

func _draw() -> void:
	if _tex("bg") == null:
		# no picture yet: a warm arena-dusk gradient with a dark vignette
		var top := Color("#3a1d0e")
		var bot := Color("#120a08")
		var n := 24
		for i in n:
			var y0 := size.y * float(i) / n
			draw_rect(Rect2(0, y0, size.x, size.y / n + 1.0), top.lerp(bot, float(i) / n))

## Yahya's Gemini effect sheet: one row of 8 frames, played over the page.
class _FxStrip extends Control:
	var sheet: Texture2D
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		if sheet == null:
			return
		var fw := sheet.get_width() / 8.0
		var f := int(t * 10.0) % 8
		var src := Rect2(fw * f, 0, fw, sheet.get_height())
		# tiled across the top half: falling gold over the ribbon and the cards
		var h := size.y * 0.42
		var w := h * fw / float(sheet.get_height())
		var x := 0.0
		while x < size.x:
			draw_texture_rect_region(sheet, Rect2(x, 0, w, h), src, Color(1, 1, 1, 0.7))
			x += w


## The hero's own rig (recoloured, his weapon), big: the class victory pose played
## once then held, or the knee drop of the stagger pose after a defeat.
class _HeroStage extends Control:
	var tex: Texture2D
	var won := true
	var cls := "knight"
	var rig: Rig
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tex == null or not tex.has_meta("art_id"):
			return
		var rid := String(tex.get_meta("art_id"))
		if not Rig.has_rig(rid):
			return
		rig = Rig.new()
		rig.build(rid, tex.get_meta("rig_tex") if tex.has_meta("rig_tex") else null)
		if tex.has_meta("rig_weapon"):
			rig.set_weapon(tex.get_meta("rig_weapon"))
		add_child(rig)
	func _process(d: float) -> void:
		if rig == null or size.y <= 0.0:
			return
		t += d
		var sc := size.y * 0.86 / rig.height
		rig.scale = Vector2(sc, sc)
		rig.position = Vector2(size.x * (0.5 if won else 0.62), size.y * 0.98)
		if won:
			rig.move_pose("win_" + cls, t / Rig.WIN_T, t)
		else:
			rig.pose("stagger", 0.7, t)   # down on one knee
		queue_redraw()
	func _draw() -> void:
		# a warm glow behind him (cold after a defeat) and a soft shadow at his feet
		var c := Vector2(size.x * 0.5, size.y * 0.55)
		var gc := Color(1.0, 0.8, 0.4, 0.05) if won else Color(0.6, 0.6, 0.75, 0.035)
		for i in 8:
			draw_circle(c, size.y * 0.45 * (1.0 - i / 8.0), gc)
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.98), 0.0, Vector2(1.0, 0.2))
		for i in 5:
			draw_circle(Vector2.ZERO, size.x * 0.34 * (1.0 - i / 5.0), Color(0.08, 0.04, 0.01, 0.14))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
