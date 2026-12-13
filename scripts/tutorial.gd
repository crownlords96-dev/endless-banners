extends CanvasLayer
## First-duel tutorial (Yahya, Dec 13). A guide knight, like the knight in the opening
## intro, talks the player through the controls during the very first battle:
## walk with the stick, Strike, Guard against a wind-up, drink a Potion, then win.
## Shown once (Data.S["tut"]), skippable at any time. It only reads and nudges the
## battle's state from outside (holds the foe, keeps both fighters standing until the
## lesson ends), so battle.gd itself is untouched.

const GUIDE_NAME := "Sir Alden"
const GUIDE_ART := "res://assets/art/tutorial/guide.png"   # Yahya's Gemini portrait goes here
const GUIDE_FALLBACK := "res://assets/art/units/foe_knight.png"
const KNIGHT_W := 150.0     # the guide on the right, overlapping the box
const CPS := 46.0            # typewriter letters per second
const HERO_FLOOR := 0.35     # share of max HP each fighter keeps until the last step
const FOE_FLOOR := 0.4

var main: Node
var battle: Node2D
var pad: Node2D
var step := -1
var sub := ""                # phase inside a step
var frozen := false          # the duel is paused while the guide talks
var count := 0
var last_cool := 0.0
var moved := 0.0
var last_pos := Vector2.ZERO
var timer := 0.0
var typing := 0.0
var target := ""             # pad control the arrow points at ("stick", "strike", ...)
var now := 0.0

var root: Control
var box: PanelContainer
var portrait: TextureRect
var ribbon: PanelContainer
var name_lbl: Label
var text_lbl: Label
var hint_lbl: Label
var skip_btn: Button
var arrow: Node2D

## Called by main.start_battle: adds the tutorial to the first duel of a new hero.
static func should_run(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--tutorial-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut", false)):
		return false
	if int(Data.S["stage"]) > 1 or int(Data.S.get("wins", 0)) > 0:
		# heroes from before the tutorial existed have already fought
		Data.S["tut"] = true
		return false
	return m.get("battle") != null

func _init(m: Node) -> void:
	main = m
	battle = m.get("battle")
	pad = battle.get("pad")
	layer = 7
	process_priority = -10   # before the battle each frame, so the HP floors hold

func _ready() -> void:
	_build()
	box.visible = false
	portrait.visible = false
	ribbon.visible = false
	# let the duel draw its first frames before the guide pauses it
	await get_tree().create_timer(0.7).timeout
	if not is_instance_valid(battle) or bool(battle.get("over")):
		return
	box.visible = true
	portrait.visible = true
	ribbon.visible = true
	_go(0)

# ---------------- UI ----------------
func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.gui_input.connect(_on_tap)
	add_child(root)
	arrow = Node2D.new()
	arrow.draw.connect(_draw_arrow)
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(arrow)

	# Yahya's layout (Dec 13, from his counselor reference): the dialog sits under the
	# health bars, Sir Alden stands big on the right overlapping it, his name on a ribbon tab
	box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#2a170aeb")
	st.border_color = Color("#e0a83a")
	st.set_border_width_all(3)
	st.set_corner_radius_all(10)
	st.content_margin_left = 14
	st.content_margin_right = KNIGHT_W - 2.0   # text ends before the knight
	st.content_margin_top = 18
	st.content_margin_bottom = 8
	st.shadow_color = Color(0.08, 0.04, 0.01, 0.6)
	st.shadow_size = 8
	st.shadow_offset = Vector2(0, 3)
	box.add_theme_stylebox_override("panel", st)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	text_lbl = _label("", 15, Color("#fbe9c4"), main.get("F_BODY"))
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.custom_minimum_size = Vector2(0, 44)
	col.add_child(text_lbl)
	var bot := HBoxContainer.new()
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bot)
	skip_btn = main.call("btn", "Skip", _skip, "gold")
	skip_btn.custom_minimum_size = Vector2(76, 32)
	skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip_btn.add_theme_font_size_override("font_size", 13)
	bot.add_child(skip_btn)
	hint_lbl = _label("Tap to continue", 12, Color("#e0a83a"), main.get("F_BODY"))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot.add_child(hint_lbl)

	portrait = TextureRect.new()
	portrait.texture = _guide_tex()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.flip_h = true   # he turns toward the words
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(portrait)

	ribbon = PanelContainer.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("#8e1f1a")
	rs.border_color = Color("#f2c14e")
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(6)
	rs.corner_radius_bottom_right = 14
	rs.content_margin_left = 14
	rs.content_margin_right = 16
	rs.content_margin_top = 2
	rs.content_margin_bottom = 3
	rs.shadow_color = Color(0.08, 0.04, 0.01, 0.6)
	rs.shadow_size = 4
	rs.shadow_offset = Vector2(0, 2)
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl = _label(GUIDE_NAME, 19, Color("#fff1c8"), main.get("F_HEAD_B"))
	ribbon.add_child(name_lbl)
	root.add_child(ribbon)
	_layout()

func _label(txt: String, fs: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = txt
	if f != null:
		# no ligatures: Pixelify joins "fi" into one odd glyph
		var fv := FontVariation.new()
		fv.base_font = f
		var ts := TextServerManager.get_primary_interface()
		fv.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0}
		l.add_theme_font_override("font", fv)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color("#1a0d04"))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## The guide's bust: Yahya's own portrait once it is in, else the knight art cropped
## to head and shoulders (silver helm and red cape, like the intro knight).
func _guide_tex() -> Texture2D:
	if ResourceLoader.exists(GUIDE_ART):
		return load(GUIDE_ART)
	var t: Texture2D = load(GUIDE_FALLBACK)
	var at := AtlasTexture.new()
	at.atlas = t
	var w := float(t.get_width())
	at.region = Rect2(w * 0.12, 0.0, w * 0.6, w * 0.6)
	return at

## Placed every frame from the box's real size, so the guide and his ribbon never drift.
func _layout() -> void:
	var vs := root.get_viewport_rect().size
	var w := minf(vs.x - 12.0, 440.0)
	box.size = Vector2(w, 0.0)
	box.reset_size()
	box.size.x = w
	# under the health bars, above the fighters, so the duel stays in sight
	box.position = Vector2((vs.x - w) * 0.5, 128.0)
	var kh := KNIGHT_W * 600.0 / 585.0
	portrait.size = Vector2(KNIGHT_W, kh)
	portrait.position = Vector2(box.position.x + w - KNIGHT_W + 6.0, box.position.y + box.size.y - kh)
	ribbon.reset_size()
	ribbon.position = Vector2(portrait.position.x - ribbon.size.x + 34.0, box.position.y - ribbon.size.y * 0.55)

# ---------------- steps ----------------
func _say(txt: String, tap: bool, tgt := "", vo := "") -> void:
	_show_only(tgt)
	_voice(txt, vo)
	text_lbl.text = txt
	text_lbl.visible_ratio = 0.0
	typing = 0.0
	target = tgt
	hint_lbl.visible = tap
	_freeze(tap)
	root.mouse_filter = Control.MOUSE_FILTER_STOP if tap else Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.6
	create_tween().tween_property(box, "modulate:a", 1.0, 0.15)
	Sfx.play("click")

func _go(s: int) -> void:
	step = s
	sub = ""
	count = 0
	timer = 0.0
	var p: Dictionary = battle.get("p")
	var e: Dictionary = battle.get("e")
	var hero := String(Data.S.get("name", "hero"))
	match s:
		0:
			_say("Well met, %s! I am %s, keeper of the Crown Banner. Before you ride on, let me show you how to fight." % [hero, GUIDE_NAME], true, "", "welcome")
		1:
			last_pos = Vector2(float(p["x"]), float(p["y"]))
			moved = 0.0
			_say("Drag the stick to walk. Step toward %s!" % String(e.get("name", "your foe")), false, "stick", "stick")
		2:
			last_cool = _cool("strike")
			_say("Tap STRIKE to swing your weapon. Hit him 3 times!  (0/3)", false, "strike")
		3:
			sub = "intro"
			_say("Careful! When a foe raises his weapon, a blow is coming. Guard just before it lands.", true)
		4:
			_say("Well blocked! A guarded blow only grazes you, and it fills your energy too.", true)
		5:
			Data.S["potions"] = maxi(1, int(Data.S["potions"]))
			if float(p["hp"]) > float(p["max"]) * 0.7:
				p["hp"] = int(ceil(float(p["max"]) * 0.55))
				battle.emit_signal("changed")
			last_cool = _cool("potion")
			_say("You took some cuts. Tap POTION to drink and heal. Here, the first one is on me!", false, "potion")
		6:
			# the lesson is learned: from here on it is a real fight
			Data.S["tut"] = true
			Data.save_game()
			_say("Now finish him! Strike, guard when he winds up, and win your first duel. For the Crown!", false)
			skip_btn.visible = false
			timer = 4.5

func _cool(a: String) -> float:
	var p: Dictionary = battle.get("p")
	return float(p.get("cool", {}).get(a, -1.0))

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	match step:
		0: _go(1)
		3:
			sub = "watch"
			_say("Watch him... When he winds up, tap GUARD to raise your shield!", false, "guard")
		4: _go(5)

func _skip() -> void:
	Data.S["tut"] = true
	Data.save_game()
	_end()

## Yahya: the health frames and portraits at the top hide while the guide talks, so they
## don't clash with him; they fade back for the real fight.
func _hud_fade(want: float, delta: float) -> void:
	var d = main.get("duel")
	if d is CanvasItem and is_instance_valid(d):
		d.modulate.a = move_toward(d.modulate.a, want, delta * 4.0)

func _hud_back() -> void:
	var d = main.get("duel")
	if d is CanvasItem and is_instance_valid(d):
		d.modulate.a = 1.0

## Sir Alden speaks the line (Higgsfield voice "Gideon", assets/voice/alden/<key>.ogg, made by
## tools/alden_voice.py). The key is the first 10 hex digits of the text's MD5, or vo for lines
## that hold a name. Lines without a recording stay silent.
func _voice(txt: String, vo: String) -> void:
	var key := vo if vo != "" else txt.md5_text().left(10)
	var path := "res://assets/voice/alden/%s.ogg" % key
	if ResourceLoader.exists(path):
		Sfx.voice(load(path))
	else:
		Sfx.voice(null)

func _end() -> void:
	_hud_back()
	_freeze(false)
	if pad != null and is_instance_valid(pad):
		pad.set("only", [])
	queue_free()

## Pause the duel while the guide talks (the pad sleeps with it).
func _freeze(on: bool) -> void:
	if on == frozen:
		return
	frozen = on
	if bool(main.get("battle_paused")):
		return
	battle.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

func _exit_tree() -> void:
	Sfx.voice(null)
	_hud_back()
	if pad != null and is_instance_valid(pad):
		pad.set("only", [])
	if frozen and not bool(main.get("battle_paused")):
		battle.process_mode = Node.PROCESS_MODE_INHERIT

func _process(delta: float) -> void:
	now += delta
	if not is_instance_valid(battle) or String(main.get("view")) != "battle" or not bool(battle.get("active")) or bool(battle.get("over")):
		_end()
		return
	# the pause menu (or any window) covers the battle: step aside
	var covered := String(main.get("panel")) != ""
	visible = not covered
	if covered:
		return
	if text_lbl.visible_ratio < 1.0:
		typing += delta
		text_lbl.visible_ratio = minf(1.0, typing * CPS / maxf(1.0, float(text_lbl.text.length())))
	hint_lbl.modulate.a = 0.55 + 0.45 * sin(now * 5.0)
	_layout()
	_hud_fade(1.0 if step >= 6 and timer < 0.4 else 0.0, delta)
	arrow.queue_redraw()
	if frozen:
		return
	_tick(delta)

func _tick(delta: float) -> void:
	var p: Dictionary = battle.get("p")
	var e: Dictionary = battle.get("e")
	if p.is_empty() or e.is_empty():
		return
	var bt := float(battle.get("t"))
	if step < 6:
		# nobody falls before the lesson is over
		p["hp"] = maxi(int(p["hp"]), int(ceil(float(p["max"]) * HERO_FLOOR)))
		e["hp"] = maxi(int(e["hp"]), int(ceil(float(e["max"]) * FOE_FLOOR)))
		e["save"] = FOE_FLOOR * 100.0
		e["saved"] = false
		var foe_free := step == 3 and sub != "intro"
		if not foe_free and String(e["st"]) != "wind" and String(e["st"]) != "strike":
			# the foe waits while the hero learns
			e["cd_until"] = maxf(float(e["cd_until"]), bt + 0.6)
	match step:
		1:
			var at := Vector2(float(p["x"]), float(p["y"]))
			moved += at.distance_to(last_pos)
			last_pos = at
			# pushing the stick counts too: the foe may already block the way
			if pad != null and (pad.get("vec") as Vector2).length() > 0.3:
				timer += delta
			if moved > 36.0 or timer > 0.7:
				_go(2)
		2:
			var c := _cool("strike")
			if c != last_cool:
				last_cool = c
				count += 1
				text_lbl.text = "Tap STRIKE to swing your weapon. Hit him 3 times!  (%d/3)" % count
				text_lbl.visible_ratio = 1.0
				if count >= 3:
					_go(3)
		3:
			if sub == "watch":
				e["intent"] = "strike"
				if String(e["st"]) == "wind":
					sub = "now"
					target = "guard"
					_show_only("guard")
					text_lbl.text = "NOW! Tap GUARD!"
					text_lbl.visible_ratio = 1.0
			if sub == "now":
				if bool(p["guard"]):
					sub = "block"
					target = ""
				else:
					# hold the foe in his wind-up until the shield is up
					e["st_t"] = bt
			elif sub == "block":
				var st := String(e["st"])
				if st != "wind" and st != "strike":
					timer += delta
					if timer > 0.5:
						_go(4)
		5:
			var c := _cool("potion")
			if c != last_cool:
				_go(6)
		6:
			timer -= delta
			if timer <= 0.0:
				_end()

## Yahya: while the guide explains a control, the pad shows only that control and the
## menu button, so it stands out. The last step brings every control back.
func _show_only(tgt: String) -> void:
	if pad == null:
		return
	pad.set("only", [] if step >= 6 else ([tgt] if tgt != "" else ["none"]))
	pad.queue_redraw()   # the pad sleeps while the duel is paused

# ---------------- pointer ----------------
func _target_spot() -> Dictionary:
	if target == "" or pad == null:
		return {}
	if target == "stick":
		return {"c": pad.call("stick_pos"), "r": 54.0}
	for b in pad.call("buttons"):
		if String(b["a"]) == target:
			return b
	return {}

## A gold pointer that taps the control the guide is talking about: it drops, squashes
## on contact and sends out a ripple, with a soft glow and sparkles circling the control.
## Yahya's painted pointer (assets/art/tutorial/pointer.png, tip at the bottom centre)
## replaces the drawn arrow once it is in.
const TAP_T := 0.9
var pointer_tex: Texture2D = null
var pointer_tried := false

func _draw_arrow() -> void:
	var sp := _target_spot()
	if sp.is_empty():
		return
	var c: Vector2 = sp["c"]
	var r := float(sp["r"])
	# a wide target (window buttons) gets a rounded box instead of a ring
	var rect: Rect2 = sp.get("rect", Rect2())
	# soft glow behind the control
	for i in 4:
		if rect.has_area():
			_rbox(rect.grow(4.0 + i * 4.0), Color(1.0, 0.8, 0.3, 0.07), true, 1.0)
		else:
			arrow.draw_circle(c, r + 4.0 + i * 5.0, Color(1.0, 0.8, 0.3, 0.07))
	# tap cycle: 0 high, 0.5 touching the control
	var k := fmod(now, TAP_T) / TAP_T
	var d := (1.0 - cos(k * TAU)) * 0.5
	d = d * d
	var bump := clampf((d - 0.8) / 0.2, 0.0, 1.0)
	# ripple from the last touch
	var age := fmod(now - TAP_T * 0.5 + TAP_T, TAP_T) / TAP_T
	if rect.has_area():
		_rbox(rect.grow(3.0 + age * 18.0), Color(1.0, 0.86, 0.4, (1.0 - age) * 0.9), false, 3.0 - age * 2.0)
		_rbox(rect.grow(2.0), Color(1.0, 0.95, 0.7, 0.55 + bump * 0.45), false, 2.0 + bump * 2.0)
		r = rect.size.y * 0.5
	else:
		arrow.draw_arc(c, r + 3.0 + age * 26.0, 0.0, TAU, 56, Color(1.0, 0.86, 0.4, (1.0 - age) * 0.9), 3.0 - age * 2.0, true)
		arrow.draw_arc(c, r + 2.0, 0.0, TAU, 56, Color(1.0, 0.95, 0.7, 0.55 + bump * 0.45), 2.0 + bump * 2.0, true)
		# sparkles circling the ring
		for i in 4:
			var ang := now * 1.6 + i * TAU / 4.0
			_spark(c + Vector2(cos(ang), sin(ang)) * (r + 9.0), 3.0 + 1.5 * sin(now * 7.0 + i))
	# the pointer
	# near the top edge the pointer comes from below, pointing up
	var up := c.y - r < 100.0
	var tip := c + (Vector2(0.0, r + 30.0 - d * 24.0) if up else Vector2(0.0, -r - 30.0 + d * 24.0))
	var rot := PI if up else 0.0
	# never lay the pointer over the dialog text: point from inside a big target,
	# or come from below for a small one
	var br := Rect2(box.position, box.size) if box.visible else Rect2()
	if not up and br.has_area() and br.intersects(Rect2(tip - Vector2(20.0, 80.0), Vector2(40.0, 80.0))):
		if rect.has_area() and rect.size.y > 110.0:
			tip = Vector2(c.x, rect.position.y + 84.0 + d * 24.0)
		else:
			up = true
			rot = PI
			tip = c + Vector2(0.0, r + 30.0 - d * 24.0)
	var sq := Vector2(1.0 + bump * 0.22, 1.0 - bump * 0.18)
	if not pointer_tried:
		pointer_tried = true
		if ResourceLoader.exists("res://assets/art/tutorial/pointer.png"):
			pointer_tex = load("res://assets/art/tutorial/pointer.png")
	if pointer_tex != null:
		var h := 74.0 if not rect.has_area() else 56.0
		var w := h * float(pointer_tex.get_width()) / float(pointer_tex.get_height())
		arrow.draw_set_transform(tip, rot, sq)
		arrow.draw_texture_rect(pointer_tex, Rect2(-w * 0.5, -h, w, h), false)
		arrow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	arrow.draw_set_transform(tip, rot, sq)
	var head := PackedVector2Array([Vector2.ZERO, Vector2(16, -20), Vector2(-16, -20)])
	var shaft := Rect2(Vector2(-6, -40), Vector2(12, 21))
	arrow.draw_rect(Rect2(shaft.position + Vector2(2, 3), shaft.size), Color(0.1, 0.05, 0.0, 0.5))
	arrow.draw_colored_polygon(PackedVector2Array([head[0] + Vector2(2, 3), head[1] + Vector2(2, 3), head[2] + Vector2(2, 3)]), Color(0.1, 0.05, 0.0, 0.5))
	arrow.draw_rect(shaft, Color("#f2c14e"))
	arrow.draw_colored_polygon(head, Color("#f2c14e"))
	# a light streak down the left side
	arrow.draw_rect(Rect2(Vector2(-4, -38), Vector2(3, 18)), Color(1.0, 0.95, 0.75, 0.8))
	arrow.draw_rect(shaft, Color("#5a3206"), false, 2.0)
	arrow.draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]), Color("#5a3206"), 2.0, true)
	arrow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _rbox(rc: Rect2, col: Color, filled: bool, w: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col if filled else Color(0, 0, 0, 0)
	sb.set_corner_radius_all(10)
	if not filled:
		sb.border_color = col
		sb.set_border_width_all(maxi(1, int(round(w))))
	arrow.draw_style_box(sb, rc)

func _spark(at: Vector2, s: float) -> void:
	var col := Color(1.0, 0.95, 0.7, 0.9)
	arrow.draw_line(at + Vector2(-s, 0), at + Vector2(s, 0), col, 1.5)
	arrow.draw_line(at + Vector2(0, -s), at + Vector2(0, s), col, 1.5)
