class_name StoryScene
extends CanvasLayer
## A map stage's story scene (scripts/story_data.gd): Yahya's Gemini background with a
## slow camera move, our rigged characters standing on it (allies left, foes right),
## and the written dialogue in a box at the bottom. Tap = finish the line / next line;
## Skip ends the scene. Before the duel ("lines") and after a won duel ("win").
## Voices (later): the Rig Editor's Voice lines page records them under the speaker,
## key StoryData.voice_key(); a recorded line plays when it is shown.
##   var sc = StoryScene.make(main, stage, "lines"); add_child(sc); await sc.done

signal done

const CPS := 42.0             # typewriter letters per second
const FLOOR := 0.74           # the characters' feet, share of the screen height (= 70% of a layer picture)
const UNIT_H := 0.36          # a character's height, share of the screen height
const BARS := 0.07            # cinematic black bars, share of the screen height
const SEEN_KEY := "story_seen"
const NUMS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

var main: Node
var stage := 1
var part := "lines"
var sc: Dictionary = {}
var lines: Array = []
var idx := -1
var typing := 0.0
var t := 0.0
var ending := false
var title_t := 0.0             # the chapter card holds the first line back

var root: Control
var bg: StoryBg
var actors := {}               # cast id -> Puppet
var homes := {}                # cast id -> {x, side, back}
var fade: ColorRect
var bar_top: ColorRect
var bar_bot: ColorRect
var box: PanelContainer
var ribbon: PanelContainer
var name_lbl: Label
var text_lbl: Label
var hint_lbl: Label
var skip_btn: Button
var card: VBoxContainer
var stage_lbl: Label
var speaker := ""
var _old_modal: Control = null
var amb: AudioStreamPlayer      # the place's own ambience loop (wind, water...)
var _blip_n := 0                # characters typed since the last text blip
var _blip_at := 0.0

## Higgsfield sounds of the story scenes, all optional (res://assets/sfx/story/):
## amb_<place>.ogg loops under the scene; <name>_1..3.ogg are takes of one event sound.
const SND_DIR := "res://assets/sfx/story/"
const SND_DB := {"blip": -14.0, "page": -8.0, "card": -4.0, "win": -2.0}
const AMB_DB := -10.0

static func make(m: Node, st: int, which := "lines") -> Node:
	var s = load("res://scripts/story_scene.gd").new()
	s.main = m
	s.stage = st
	s.part = which
	return s

# ---------------- when a scene plays ----------------
static func _seen_id(st: int, which: String) -> String:
	return "%d%s" % [st, "w" if which == "win" else ""]

static func seen(st: int, which := "lines") -> bool:
	return Data.S != null and _seen_id(st, which) in Data.S.get(SEEN_KEY, [])

static func mark(st: int, which := "lines") -> void:
	if Data.S == null:
		return
	if not Data.S.has(SEEN_KEY) or not Data.S[SEEN_KEY] is Array:
		Data.S[SEEN_KEY] = []
	var k := _seen_id(st, which)
	if not k in Data.S[SEEN_KEY]:
		Data.S[SEEN_KEY].append(k)

## A story scene waits for this stage and has not been shown yet.
static func wants(st: int, which := "lines") -> bool:
	# test and screenshot runs never stop for a story (except --story-shots)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a != "--no-intro" and a != "--story-shots":
			return false
	return StoryData.has(st, which) and not seen(st, which)

## The stage's foe takes the story's name, class and character (kept for the duel).
static func apply_foe(foe) -> void:
	if not foe is Dictionary or Data.S == null:
		return
	var st := int(foe.get("stage", 0))
	var f: Dictionary = StoryData.scene(st).get("foe", {})
	if f.is_empty():
		return
	var cls := String(f.get("cls", foe.get("cls", "infantry")))
	if cls == "same":
		cls = String(Data.S["cls"])
	foe["cls"] = cls
	var nm := String(f.get("n", ""))
	var rig := String(f.get("rig", ""))
	if f.has("cast"):
		var c: Dictionary = StoryData.CAST.get(String(f["cast"]), {})
		nm = String(c.get("n", nm))
		rig = String(c.get("rig", rig))
	if nm != "":
		foe["name"] = fill(nm)
	if rig != "" and rig != "hero" and Rig.has_rig(rig):
		foe["rig"] = rig
	elif String(foe.get("rig", "")) == "":
		# a nameless soldier: one of the class's enemies, kept so the duel shows the same one
		var tex := Look.foe_art(cls)
		if tex != null and tex.has_meta("art_id"):
			foe["rig"] = String(tex.get_meta("art_id"))

static func fill(s: String) -> String:
	var nm := String(Data.S.get("name", "Hero")) if Data.S != null else "Hero"
	return s.replace("{hero}", nm if nm != "" else "Hero")

# ---------------- build ----------------
func _ready() -> void:
	layer = 60
	sc = StoryData.scene(stage)
	lines = sc.get(part, [])
	_build()
	# lobby/map button glows (ButtonFx layer) stay hidden behind the scene
	_old_modal = ButtonFx.modal
	ButtonFx.modal = root
	if lines.is_empty():
		_finish()
		return
	mark(stage, part)
	Data.save_game()
	if part == "win":
		_snd("win")

func _vs() -> Vector2:
	return root.get_viewport_rect().size

func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_tap)
	add_child(root)
	var bid := String(sc.get("bg", ""))
	# the place, alive: Gemini layers + effects (scripts/story_bg.gd)
	bg = StoryBg.new()
	bg.setup(bid)
	root.add_child(bg)
	_ambience(bid)
	# characters: the back row first so the front row stands over it
	var left: Array = sc.get("left", [])
	var right: Array = sc.get("right", [])
	var order := []
	for i in range(left.size() - 1, -1, -1):
		order.append([String(left[i]), "l", i])
	for i in range(right.size() - 1, -1, -1):
		order.append([String(right[i]), "r", i])
	for o in order:
		_add_actor(o[0], o[1], int(o[2]))
	# cinematic bars
	bar_top = _bar()
	bar_bot = _bar()
	# stage title in the top bar
	stage_lbl = _label("", 17, Color("#f2c14e"), main.get("F_HEAD_B"))
	stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_lbl.text = "Stage %d  ·  %s" % [stage, fill(String(sc.get("n", "")))]
	root.add_child(stage_lbl)
	_dialog()
	skip_btn = main.call("btn", "Skip", _finish, "gold")
	skip_btn.custom_minimum_size = Vector2(84, 32)
	skip_btn.add_theme_font_size_override("font_size", 13)
	root.add_child(skip_btn)
	# chapter card at the first stage of a chapter
	var ch := StoryData.chapter_of(stage)
	if part == "lines" and ch >= 0 and (stage - 1) % StoryData.CHAPTER_LEN == 0:
		_chapter_card(ch)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)
	_layout()

func _bar() -> ColorRect:
	var b := ColorRect.new()
	b.color = Color("#07040a")
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(b)
	return b

func _texture_of(who: String) -> Texture2D:
	if who == "hero":
		return Look.hero_texture()
	var rig := ""
	var cls := "infantry"
	if who == "foe":
		var foe = Data.S.get("foe")
		if part == "lines" and foe is Dictionary and int(foe.get("stage", 0)) == stage:
			apply_foe(foe)
			rig = String(foe.get("rig", ""))
			cls = String(foe.get("cls", cls))
		else:
			var f: Dictionary = sc.get("foe", {})
			cls = String(f.get("cls", cls))
			if cls == "same":
				cls = String(Data.S["cls"])
			if f.has("cast"):
				rig = String(StoryData.CAST.get(String(f["cast"]), {}).get("rig", ""))
	else:
		rig = String(StoryData.CAST.get(who, {}).get("rig", ""))
		var f2: Dictionary = sc.get("foe", {})
		if String(f2.get("cast", "")) == who:
			cls = String(f2.get("cls", cls))
	if rig != "" and Rig.has_rig(rig):
		return Look.char_art(rig)
	return Look.foe_art(cls)

func _add_actor(who: String, side: String, i: int) -> void:
	var tex := _texture_of(who)
	if tex == null:
		return
	var p := Puppet.new()
	p.set_texture(tex)
	p.pose("idle", 0.0, randf() * 3.0)
	root.add_child(p)
	actors[who] = p
	homes[who] = {"side": side, "i": i}

## The feet line for this scene's place (BGS[place].floor, else FLOOR).
func _floor() -> float:
	var sc := StoryData.scene(stage)
	var place := String(sc.get("bg", ""))
	return float(StoryData.BGS.get(place, {}).get("floor", FLOOR))

## Places everything for the current screen size.
func _layout() -> void:
	var vs := _vs()
	var bh := vs.y * BARS
	bar_top.position = Vector2.ZERO
	bar_top.size = Vector2(vs.x, bh)
	bar_bot.position = Vector2(0, vs.y - bh)
	bar_bot.size = Vector2(vs.x, bh)
	stage_lbl.position = Vector2(0, bh * 0.5 - 11.0)
	stage_lbl.size = Vector2(vs.x, 22)
	skip_btn.position = Vector2(vs.x - 96.0, 4.0)
	var u := vs.y * UNIT_H / 36.0     # drawn units are 36 game px tall
	for who in actors:
		var h: Dictionary = homes[who]
		var back := int(h["i"])
		var k := 1.0 - 0.08 * back
		var s := u * k
		var x: float
		if h["side"] == "l":
			x = vs.x * (0.30 - 0.11 * back)
		else:
			x = vs.x * (0.70 + 0.11 * back)
		# feet (about row 23.5 of the puppet) on the floor line, a back-row actor a little higher
		var top := vs.y * (_floor() - 0.015 * back) - 23.5 * s
		(actors[who] as Puppet).place(x - 11.0 * s, top, s, h["side"] == "r")
	var w := minf(vs.x - 40.0, 760.0)
	box.size = Vector2(w, 0)
	box.reset_size()
	box.size.x = w
	# the box sits over the sky so the characters stand free on the ground in front
	box.position = Vector2((vs.x - w) * 0.5, bh + 8.0)
	ribbon.reset_size()
	var right := String(homes.get(speaker, {}).get("side", "l")) == "r"
	var rx := box.position.x + w - ribbon.size.x - 26.0 if right else box.position.x + 26.0
	ribbon.position = Vector2(rx, box.position.y + box.size.y - ribbon.size.y * 0.4)

func _dialog() -> void:
	box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#2a170aeb")
	st.border_color = Color("#e0a83a")
	st.set_border_width_all(3)
	st.set_corner_radius_all(10)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 16
	st.content_margin_bottom = 8
	st.shadow_color = Color(0.08, 0.04, 0.01, 0.6)
	st.shadow_size = 8
	box.add_theme_stylebox_override("panel", st)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	text_lbl = _label("", 16, Color("#fbe9c4"), main.get("F_BODY"))
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.custom_minimum_size = Vector2(0, 46)
	col.add_child(text_lbl)
	hint_lbl = _label("Tap to continue", 12, Color("#e0a83a"), main.get("F_BODY"))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(hint_lbl)
	ribbon = PanelContainer.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("#8e1f1a")
	rs.border_color = Color("#f2c14e")
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(6)
	rs.content_margin_left = 14
	rs.content_margin_right = 16
	rs.content_margin_top = 2
	rs.content_margin_bottom = 3
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl = _label("", 19, Color("#fff1c8"), main.get("F_HEAD_B"))
	ribbon.add_child(name_lbl)
	root.add_child(ribbon)
	box.visible = false
	ribbon.visible = false

# ---------------- sounds ----------------
func _ambience(place: String) -> void:
	var path := SND_DIR + "amb_%s.ogg" % place
	if not Data.sound_on or not ResourceLoader.exists(path):
		return
	var st = load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	amb = AudioStreamPlayer.new()
	amb.stream = st
	amb.volume_db = -40.0
	add_child(amb)
	amb.play()
	create_tween().tween_property(amb, "volume_db", AMB_DB, 1.2)

## One take of a story event sound; false when there is none.
func _snd(name: String) -> bool:
	var arr: Array = []
	for v in 3:
		var path := SND_DIR + "%s_%d.ogg" % [name, v + 1]
		if ResourceLoader.exists(path):
			arr.append(path)
	if arr.is_empty():
		return false
	Sfx.play_stream(load(String(arr.pick_random())), float(SND_DB.get(name, 0.0)))
	return true

func _chapter_card(ch: int) -> void:
	_snd("card")
	var c: Dictionary = StoryData.CHAPTERS[ch]
	card = VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	root.add_child(card)
	var civ: Dictionary = Data.civ(String(c["civ"]))
	var a := _label("Chapter %s  ·  %s" % [NUMS[ch], String(civ.get("n", String(c["civ"]).capitalize()))], 22, Color("#f2c14e"), main.get("F_HEAD_B"))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(a)
	var b := _label(String(c["n"]), 40, Color("#fff1c8"), main.get("F_HEAD_B"))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(b)
	title_t = 2.6
	card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.6)
	tw.tween_interval(1.4)
	tw.tween_property(card, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(dim, "color:a", 0.0, 0.6)
	card.set_meta("dim", dim)

func _label(txt: String, fs: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = txt
	if f != null:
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

# ---------------- lines ----------------
func _next() -> void:
	idx += 1
	if idx >= lines.size():
		_finish()
		return
	var ln: Array = lines[idx]
	speaker = String(ln[0])
	var words := fill(String(ln[1]))
	box.visible = true
	var narr := speaker == "narrator"
	ribbon.visible = not narr
	if not narr:
		var nm := ""
		if speaker == "foe":
			var foe = Data.S.get("foe")
			if part == "lines" and foe is Dictionary and int(foe.get("stage", 0)) == stage:
				nm = String(foe.get("name", ""))
			else:
				var f: Dictionary = sc.get("foe", {})
				nm = String(StoryData.CAST.get(String(f.get("cast", "")), {}).get("n", f.get("n", "")))
		else:
			nm = String(StoryData.CAST.get(speaker, {}).get("n", speaker.capitalize()))
		name_lbl.text = fill(nm)
	text_lbl.add_theme_color_override("font_color", Color("#f2d88a") if narr else Color("#fbe9c4"))
	text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if narr else HORIZONTAL_ALIGNMENT_LEFT
	text_lbl.text = words
	text_lbl.visible_ratio = 0.0
	typing = 0.0
	# the speaker steps up a little; the others wait in the shade
	for who in actors:
		var p: Puppet = actors[who]
		var on: bool = who == speaker
		var night := 0.78 if bool(sc.get("night", false)) else 1.0
		var c := Color(night, night, night * 1.08 if night < 1.0 else 1.0) * (1.0 if on or narr else 0.62)
		c.a = 1.0
		p.modulate = c
	if actors.has(speaker):
		var p2: Puppet = actors[speaker]
		var y0 := p2.position.y
		var tw := create_tween()
		tw.tween_property(p2, "position:y", y0 - 6.0, 0.12)
		tw.tween_property(p2, "position:y", y0, 0.16)
	_voice()
	_layout()
	_blip_n = 0
	if not _snd("page"):
		Sfx.play("click")

func _voice() -> void:
	if Sfx.voice_player != null:
		Sfx.voice_player.stop()
	var vw := StoryData.voice_who(stage, speaker)
	if vw == "":
		return
	var l := VoiceLines.line(vw, StoryData.voice_key(stage, part, idx))
	var st := VoiceLines.stream(String(l.get("f", "")))
	if st != null:
		Sfx.voice(st, float(VoiceLines.cfg(vw).get("db", 0.0)))

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or ending:
		return
	if title_t > 0.0:
		title_t = 0.0
		return
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	_next()

func _process(delta: float) -> void:
	t += delta
	# slow camera drift over the background
	var z := 1.0 + 0.05 * clampf(t / 20.0, 0.0, 1.0)
	bg.zoom = z
	bg.cam = sin(t * 0.12) * 18.0
	for who in actors:
		var p: Puppet = actors[who]
		if part == "win" and homes[who]["side"] == "r":
			p.pose("stagger", 0.9, t)   # the beaten foe stays on one knee
		else:
			p.pose("idle", 0.0, t + float(homes[who]["i"]) * 0.7)
	if title_t > 0.0:
		title_t -= delta
		if title_t <= 0.0 and card != null:
			card.visible = false
			(card.get_meta("dim") as ColorRect).visible = false
	if idx < 0 and title_t <= 0.0 and not ending and t > 0.45:
		_next()
	if box.visible and text_lbl.visible_ratio < 1.0:
		typing += delta
		var n := maxi(1, text_lbl.get_total_character_count())
		var before := int(text_lbl.visible_ratio * n)
		text_lbl.visible_ratio = minf(1.0, typing * CPS / n)
		# a soft blip every few letters while the line types out
		_blip_n += maxi(0, int(text_lbl.visible_ratio * n) - before)
		if _blip_n >= 3 and t - _blip_at > 0.07:
			_blip_n = 0
			_blip_at = t
			_snd("blip")
	hint_lbl.modulate.a = 0.5 + 0.5 * sin(t * 4.0) if text_lbl.visible_ratio >= 1.0 else 0.0

func _finish() -> void:
	if ending:
		return
	ending = true
	if ButtonFx.modal == root:
		ButtonFx.modal = _old_modal
	if Sfx.voice_player != null:
		Sfx.voice_player.stop()
	if amb != null:
		create_tween().tween_property(amb, "volume_db", -40.0, 0.35)
	if fade == null:
		done.emit()
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	await tw.finished
	done.emit()
	queue_free()
