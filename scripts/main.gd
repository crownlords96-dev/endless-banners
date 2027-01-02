extends Node
## Main controller: builds the whole UI in code and switches between title, village and duel.

const INK := Color("#efe6d2")
const DIM := Color("#c6cbd4")
const GOLD := Color("#f2b03a")
const GOOD := Color("#8fe08a")
const BAD := Color("#ff7a66")
const PRI := Color("#c7aefc")

var F_BODY: Font
var F_HEAD: Font
var F_HEAD_B: Font
var F_HEAD_S: Font  # Alegreya Sans Bold: small button text, where Cinzel gets too thin

var hub: Node2D
# Yahya: the stage banner shows only when the game starts, then rolls up after 4 s
var _ban_until := 0  # msec; 0 = not shown yet this launch
var _ban_node: Control = null
var battle: Node2D
var ui: CanvasLayer
var root: Control
var hud: PanelContainer
var hud_box: HBoxContainer
var duel: HBoxContainer
var side_l: VBoxContainer
var side_r: VBoxContainer
var bottom_wrap: HBoxContainer
var bottom: VBoxContainer
var lobby: Control   # the lobby screen that replaced the walkable village (Yahya, Dec 15)
const LOBBY_STAGE := preload("res://scripts/lobby_stage.gd")
var overlay: ColorRect
const CLASS_HUD := preload("res://scripts/class_hud.gd")
const ARM_STAGE := preload("res://scripts/arm_stage.gd")
const TOUCH_SCROLL := preload("res://scripts/touch_scroll.gd")
var touch_scroll: TOUCH_SCROLL
const FX_SWATCH := preload("res://scripts/fx_swatch.gd")
const SKILL_WEB_VIEW := preload("res://scripts/skill_web_view.gd")
const GOLD_SHINE := preload("res://scripts/gold_shine.gd")
var ctrl_layer: CanvasLayer = null   # battle controls editor (Settings > Move buttons)
var ctrl_pad: Node2D = null
var win: PanelContainer
var win_x: Button        # top-right X that closes the window (Yahya: replaces "Leave")
var win_x_on := false    # set per window by _top_x(); begin_win clears it
var win_box: VBoxContainer
var scroll: ScrollContainer
# full-screen lobby pages (PageShell, Yahya Dec 16): backdrop, top bar, window margins
var win_margin: MarginContainer
var page_layer: Control = null
var page_bar: Control = null
var page_on := false
var overlay_mat: Material = null

var view := "title"
var panel := ""
var last_gold := -1
var fx_panel := ""
var sel := ""
var whet_qty := 0  # stones to use at once on the Repair tab / bag (0 = auto: what the weapon needs)
var smith_tab := "forge"   # Blacksmith window tab: forge | repair
var smith_slot := ""       # Smith page: the slot filter beside the item list ("" = all)
var sel_web := "sig"   # picked node of the skill web
var pick_cls := "knight"
var draft_name := ""
var draft_look := {}
var draft_sword := "dawn"
var draft_civ := "arabia"
var draft_cmdr := ""
var cr_step := 0  # hero creation page
var cr_note := ""  # landscape creation pages: a page's small note, shown beside the buttons
var result := {}
var sb_cache := {}
var title_bg: TitleScene
var title_ui: Control
var fx: Control
var fx_parts: Array = []
var fx_kind := ""
var social: RefCounted  # social_ui.gd: chat and profile screens
const SOCIAL_PANELS := ["chat", "dm", "player", "profile", "cloud"]

func _ready() -> void:
	F_BODY = load("res://assets/fonts/alegreya_sans_medium.ttf")
	F_HEAD = load("res://assets/fonts/cinzel_bold.tres")
	F_HEAD_B = load("res://assets/fonts/cinzel_bold.tres")
	F_HEAD_S = load("res://assets/fonts/alegreya_sans_bold.ttf")
	# free pixel (Yahya, Dec 18): Cinzel for titles and buttons, Alegreya Sans
	# for the rest; every control that uses F_HEAD_B gets its size fitted once
	get_tree().node_added.connect(_scale_head_font)
	hub = load("res://scripts/hub.gd").new()
	add_child(hub)
	battle = load("res://scripts/battle.gd").new()
	add_child(battle)
	battle.show_battle(false)
	hub.npc_opened.connect(open_npc)
	hub.near_changed.connect(func(_id): render_bottom())
	battle.changed.connect(_on_battle_changed)
	battle.finished.connect(_on_finished)
	battle.retreat_pressed.connect(_retreat)
	battle.host = self
	_build_ui()
	social = preload("res://scripts/social_ui.gd").new(self)
	PlayGames.cloud_found.connect(func(info: Dictionary): social.v_cloud.call_deferred(info))
	PlayGames.changed.connect(_on_play_games_changed)
	get_viewport().size_changed.connect(_on_resize)
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("maskday="):   # dev: season two is on its day N, in any other test
			BattlePass.test_season = 1
			BattlePass.test_day = int(a.substr(8))
	set_view("title")
	v_title()
	# Yahya (Dec 15): the title / sign-up screen is only for a first-time player
	# (name, civilization, commander, weapon). Once a hero exists every launch
	# opens straight on the lobby; test runs keep starting on the title.
	if _login_gate(args) and not Social.signed_in():
		# nobody plays before signing in
		v_login.call_deferred()
		return
	if Data.S != null and not _dev_run(args):
		_continue()
	if "--smoke" in args or "--shots" in args:
		_autotest("--shots" in args)
	elif "--toast-shots" in args:
		_toast_shots()
	elif "--acct-test" in args:
		_acct_test("shot" in args)
	elif "--pass-test" in args:
		_pass_test("shot" in args)
	elif "--tavern" in args:
		_tavern_test("shot" in args)
	elif "--ult-frames" in args:
		_ult_frames(args)
	elif "--moves" in args:
		_move_frames()
	elif "--jump-frames" in args:
		_jump_frames()
	elif "--throw-frames" in args:
		_throw_frames()
	elif "--cam-frames" in args:
		_cam_frames()
	elif "--win-frames" in args:
		_win_frames()
	elif "--pose-frames" in args:
		_pose_frames()
	elif "--fx-frames" in args:
		_fx_frames()
	elif "--drink-frames" in args:
		_drink_frames(args)
	elif "--wound-frames" in args:
		_wound_frames(args)
	elif "--ui-try" in args:
		_ui_try(args)
	elif "--c3d-shots" in args:
		_c3d_shots()
	elif "--event-test" in args:
		_event_test.call_deferred()
	elif "--b3d-entry" in args:
		_b3d_entry_test()
	elif "--offers-test" in args:
		_offers_test()
	elif "--store" in args:
		_store_shots()
	elif "--buttons" in args:
		_button_sheet()
	elif "--result-frames" in args:
		_result_frames()
	elif "--intro-shots" in args:
		_intro_shots()
	elif "--create-shots" in args:
		_create_shots()
	elif "--tutorial-shots" in args:
		_tutorial_shots()
	elif "--smith-shots" in args:
		_smith_shots()
	elif "--shop-shots" in args:
		_shop_shots()
	elif "--skills-shots" in args:
		_skills_shots()
	elif "--bag-shots" in args:
		_bag_shots()
	elif "--armory-shots" in args:
		_armory_shots()
	elif "--arena-shots" in args:
		_arena_shots()
	elif "--arena-duel" in args:
		_arena_duel_test()
	elif "--arena-win-shots" in args:
		_arena_win_shots()
	elif "--arena-page-shots" in args:
		_arena_page_shots()
	elif "--arena-prizes" in args:
		_arena_prize_test()
	elif "--hud-shots" in args:
		_hud_shots()
	elif "--map-shots" in args:
		_map_shots()
	elif "--story-shots" in args:
		_story_shots(args)
	elif "--daily-shots" in args:
		_daily_shots()
	elif "--event-shots" in args:
		_event_shots()
	elif "--chat-shots" in args:
		_chat_shots()
	elif "--style-shots" in args:
		_style_shots()
	elif "--replay-shots" in args:
		_replay_shots()
	elif "--repair-shots" in args:
		_repair_shots()
	elif "--poses-lesson-shots" in args:
		_poses_lesson_shots()
	elif "--gems-lesson-shots" in args:
		_gems_lesson_shots()
	elif "--rise-lesson-shots" in args:
		_rise_lesson_shots()
	elif "--moves-lesson-shots" in args:
		_moves_lesson_shots()
	elif "--page-preview" in args:
		_page_preview(args)
	elif not "--no-intro" in args:
		add_child(load("res://scripts/intro.gd").new())

## True when the game was started by a test or screenshot flag (anything but --no-intro).
func _dev_run(args: PackedStringArray) -> bool:
	for a in args:
		if a.begins_with("--") and a != "--no-intro":
			return true
	return false

# ================= styles =================
# Glass UI palette: older colours used across the screens map onto it here,
# so every window, button and card picks up the new look in one place.
const GLASS := {
	# windows and cards: translucent brown with gold rims (Yahya, Dec 12)
	"#1b2029": "#2a170a59", "#1b2029e6": "#2a170a55", "#1b2029cc": "#2a170a4d",
	"#141821": "#2a170a40", "#0b0e14": "#1a0d0466", "#0b0e14cc": "#1a0d0455",
	"#22283a": "#5a3a1e80", "#1c2230": "#2a170a33", "#0e1118": "#1a0d045c", "#101218": "#1a0d044d",
	"#2c3342": "#5a3a1ecc", "#38405a": "#6e4826dd", "#222838": "#3f2612cc", "#22262e": "#2a170a40",
	"#2a2018": "#2a170a40", "#2a1a14": "#2a170a40",
	"#46506a": "#c9973e99", "#3a3f4e": "#a8701e88", "#56607a": "#d9a84e", "#6a7490": "#f2c14e",
	"#2a2e38": "#2a170a40", "#6b4423": "#c9973e99", "#a8713a": "#f2c14e", "#3a4a40": "#a8701e88",
	# main buttons: sky blue
	"#c8432f": "#2e9bffe6", "#ff8a6a": "#a8dcff", "#d85540": "#47a9ff", "#ffa080": "#cdeaff",
	"#a8321f": "#1f7fe0", "#4a2a26": "#2a170a40", "#6a4a40": "#a8701e66",
	# confirm buttons: mint
	"#2f7a52": "#21b487e6", "#6fd09a": "#9ff2d6", "#3a8a60": "#2fc79a", "#8fe0aa": "#c2f8e6",
	"#256644": "#1a9673", "#22302a": "#2a170a40",
}
const BTN_INK := Color("#3a2306")
const GLOW_BORDERS := ["#a8dcff", "#cdeaff", "#9ff2d6", "#c2f8e6", "#f2b03a", "#bfe4ff"]

func sb(bg: String, border: String, bw := 3, pad := 8) -> StyleBoxFlat:
	var key := "%s%s%d%d" % [bg, border, bw, pad]
	if sb_cache.has(key):
		return sb_cache[key]
	var b2: String = GLASS.get(bg, bg)
	var r2: String = GLASS.get(border, border)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(b2)
	s.border_color = Color(r2)
	s.set_border_width_all(mini(bw, 2))
	s.set_content_margin_all(pad)
	var rad := 14 if pad >= 10 else (10 if pad >= 4 else 6)
	if bw == 0 and pad == 0:
		rad = 6
	s.set_corner_radius_all(rad)
	s.anti_aliasing = true
	if r2 in GLOW_BORDERS and bw > 0:
		var gc := Color(r2)
		s.shadow_color = Color(gc.r, gc.g, gc.b, 0.35)
		s.shadow_size = 8
	sb_cache[key] = s
	return s

## Frosted glass: the overlay behind every window shows the scene blurred and
## tinted grey, so the see-through windows never sit on sharp pixel art.
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float spread = 2.6;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * spread;
	vec3 c = vec3(0.0);
	float n = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y) * 0.25);
			c += textureLod(scr, SCREEN_UV + vec2(float(x), float(y)) * px, 2.0).rgb * w;
			n += w;
		}
	}
	c /= n;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(g), 0.45);
	COLOR = vec4(mix(c, COLOR.rgb, COLOR.a), 1.0);
}
"""

func _blur_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = BLUR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## Cinzel (titles, buttons) set at the old pixel font's sizes reads a little
## small: scale the font size of every Label / Button using F_HEAD_B, once.
const HEAD_K := 1.1

func _scale_head_font(n: Node) -> void:
	if not (n is Label or n is Button):
		return
	# now, so the first frame already shows the right size; and once more after
	# the frame, for controls that get their font only after being added
	_scale_head_now(n)
	_scale_head_now.call_deferred(n)

func _scale_head_now(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	var c := n as Control
	if c == null or c.has_meta("hs") or not c.is_inside_tree():
		return
	if c.get_theme_font("font") != F_HEAD_B:
		return
	c.set_meta("hs", true)
	var want := c.get_theme_font_size("font_size") * HEAD_K
	if want < 20.0:
		# small text in Alegreya Sans Bold: Cinzel's thin strokes fade out there
		c.add_theme_font_override("font", F_HEAD_S)
		c.add_theme_font_size_override("font_size", roundi(want * 1.1))
	else:
		c.add_theme_font_size_override("font_size", roundi(want))

func _theme() -> Theme:
	var th := Theme.new()
	th.default_font = F_BODY
	th.default_font_size = 16
	th.set_stylebox("panel", "PanelContainer", sb("#1b2029", "#46506a"))
	th.set_color("font_color", "Label", INK)
	# Yahya's gold button theme (Dec 12): gold plate, lit plate on hover, grey when locked
	th.set_stylebox("normal", "Button", _plate("btn_plate", 24, 18))
	th.set_stylebox("hover", "Button", _plate("btn_plate_lit", 24, 18))
	th.set_stylebox("pressed", "Button", _plate("btn_plate_pressed", 24, 18))
	th.set_stylebox("disabled", "Button", _plate("btn_plate_off", 24, 18))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_font("font", "Button", F_HEAD_B)
	th.set_font_size("font_size", "Button", 13)
	for fc in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(fc, "Button", BTN_INK)
	th.set_color("font_pressed_color", "Button", Color("#2a1904"))
	th.set_color("font_disabled_color", "Button", Color("#3e3a30"))
	th.set_stylebox("normal", "LineEdit", sb("#0b0e14", "#46506a", 2, 10))
	th.set_stylebox("focus", "LineEdit", sb("#0b0e14", "#f2b03a", 2, 10))
	th.set_font_size("font_size", "LineEdit", 18)
	th.set_stylebox("background", "ProgressBar", sb("#0b0e14", "#0b0e14", 2, 0))
	th.set_stylebox("fill", "ProgressBar", sb("#3c6fd0", "#3c6fd0", 0, 0))
	th.set_color("default_color", "RichTextLabel", INK)
	th.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	# thin, see-through scroll indicator (lists are scrolled by dragging, not by the bar)
	var bar_bg := StyleBoxEmpty.new()
	bar_bg.content_margin_left = 2
	bar_bg.content_margin_right = 2
	th.set_stylebox("scroll", "VScrollBar", bar_bg)
	th.set_stylebox("scroll_focus", "VScrollBar", bar_bg)
	for gk in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var gr := StyleBoxFlat.new()
		gr.bg_color = Color(1, 1, 1, 0.55 if gk == "grabber" else 0.8)
		gr.set_corner_radius_all(3)
		gr.content_margin_left = 2
		gr.content_margin_right = 2
		th.set_stylebox(gk, "VScrollBar", gr)
	return th

func vw() -> float:
	return get_viewport().get_visible_rect().size.x

func vh() -> float:
	return get_viewport().get_visible_rect().size.y

## Landscape screen (Yahya, Dec 14: the game is played sideways now).
func land() -> bool:
	return vw() > vh()

# ================= widgets =================
func lbl(text: String, size := 16, col := INK, font: Font = null, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font != null:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ---- two currencies: "◆" in a text means gold, "❖" means gems. Buttons and rich text
# swap the mark for the coin / gem picture (Store.GOLD_ICON / Store.GEM_ICON).
const GOLD_MARK := "◆"
const GEM_MARK := "❖"

## The currency picture a text names with its mark ("" if none).
func _money_icon(t: String) -> String:
	if t.contains(GEM_MARK):
		return Store.GEM_ICON
	if t.contains(GOLD_MARK):
		return Store.GOLD_ICON
	return ""

func _money_strip(t: String) -> String:
	for m in [GOLD_MARK, GEM_MARK]:
		t = t.replace(m + " ", "").replace(m, "")
	return t

## A button whose text has a currency mark shows the picture instead.
func _money_btn(b: Button, px := 20) -> Button:
	var ic := _money_icon(b.text)
	if ic != "":
		b.text = _money_strip(b.text)
		b.icon = tex(ic)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", px)
	return b

## Rich text: the marks become inline pictures as tall as the text.
func _money_bb(bb: String, size: int) -> String:
	if not (bb.contains(GOLD_MARK) or bb.contains(GEM_MARK)):
		return bb
	var px := int(size * 1.15)
	bb = bb.replace(GOLD_MARK, "[img=%dx%d]%s[/img]" % [px, px, Store.GOLD_ICON])
	return bb.replace(GEM_MARK, "[img=%dx%d]%s[/img]" % [px, px, Store.GEM_ICON])

## A one-line amount with its currency picture: icon + label.
func money(kind: String, text: String, size := 16, col := Color("#ffd979"), font: Font = null) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := img(Store.GEM_ICON if kind == "gems" else Store.GOLD_ICON, size * 1.25)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	var l := lbl(text, size, col, font, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h

## Window heading with a pixel icon on its left.
func head_icon(text: String, icon: String, size := 22) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var t := img(icon, 40)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	var l := head(text, size)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h

func head(text: String, size := 22, col := Color("#ffe7a8")) -> Label:
	var l := lbl(text.to_upper(), size, col, F_HEAD_B)
	# 3-slice: window titles sit on a ribbon, sub-headings on a gem divider
	if size >= 20:
		l.add_theme_stylebox_override("normal", Frames.banner())
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color("#2a170a"))
		l.add_theme_constant_override("outline_size", 4)
	else:
		l.add_theme_stylebox_override("normal", Frames.underline())
	return l

func rt(bb: String, size := 15, font: Font = null) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = _money_bb(bb, size)
	r.add_theme_font_size_override("normal_font_size", size)
	if font != null:
		r.add_theme_font_override("normal_font", font)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func hexs(c: Color) -> String:
	return "#" + c.to_html(false)

func btn(text: String, cb: Callable, kind := "red", disabled := false) -> Button:
	if kind == "upgrade":
		# Yahya's gold Upgrade plate (Moves list art) for every upgrade button
		return _mv_plate(text, cb, "upgrade", disabled, Color("#1a120a"))
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = Vector2(0, 46)
	b.disabled = disabled
	# every kind wears the gold plate; main actions (red / grn / gold) show the lit
	# plate, secondary ones (alt) the plain plate until hovered
	var lit := kind != "alt"
	b.add_theme_stylebox_override("normal", _plate("btn_plate_lit" if lit else "btn_plate", 24, 18))
	var wa := _win_art(kind, text)
	if wa != "":
		_win_skin(b, wa)
		if kind == "gold":
			b.custom_minimum_size = Vector2(112, 50)
	elif kind == "gold":
		b.custom_minimum_size = Vector2(112, 50)
		b.add_child(GOLD_SHINE.new())
	elif kind in ["repair", "whet", "buy", "watch"]:
		# Yahya's Gemini slate plates (tools/plate_from_gemini.py): the icon (hammer+wrench
		# or whetstone) and rim stay fixed, the slate middle stretches
		var pl := {"repair": "btn_repair", "whet": "btn_whet", "buy": "btn_buy", "watch": "btn_watch"}[kind] as String
		b.custom_minimum_size = Vector2(0, 50)
		var rn := _repair_plate("", pl)
		var rh := rn.duplicate() as StyleBoxTexture
		rh.modulate_color = Color(1.12, 1.08, 1.04)
		b.add_theme_stylebox_override("normal", rn)
		b.add_theme_stylebox_override("hover", rh)
		b.add_theme_stylebox_override("pressed", _repair_plate("_pressed", pl))
		b.add_theme_stylebox_override("disabled", _repair_plate("_off", pl))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, Color("#f6dfa8"))
		b.add_theme_color_override("font_disabled_color", Color("#c9c9c9"))
		b.add_theme_color_override("font_outline_color", Color("#14181e"))
		b.add_theme_constant_override("outline_size", 5)
	elif kind == "wood":
		# Yahya's gold-rimmed wooden plank (art 160x42, stored at 2x): rim and rivets stay, wood stretches
		b.custom_minimum_size = Vector2(0, 54)
		var wn := _plate("action_plate", 28, 22)
		wn.texture_margin_bottom = 26
		wn.content_margin_bottom = 8
		var wh := wn.duplicate() as StyleBoxTexture
		wh.modulate_color = Color(1.12, 1.08, 1.0)
		var wp := wn.duplicate() as StyleBoxTexture
		wp.modulate_color = Color(0.82, 0.78, 0.74)
		b.add_theme_stylebox_override("normal", wn)
		b.add_theme_stylebox_override("hover", wh)
		b.add_theme_stylebox_override("pressed", wp)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, Color("#fbe9c4"))
		b.add_theme_color_override("font_outline_color", Color("#3a1f0c"))
		b.add_theme_constant_override("outline_size", 5)
		b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(_on_btn.bind(cb))
	if text.to_lower() == "close":
		_btn_icon(b, "close", 18)
	_money_btn(b)
	BuyFx.attach(b)
	if kind != "alt" and not disabled and wa == "":
		ButtonFx.style(b, "", "glow")
	return b

func _repair_plate(suf: String, pl := "btn_repair") -> StyleBoxTexture:
	var st := _plate(pl + suf, 12, 12)
	st.texture_margin_left = 44
	st.content_margin_left = 46
	st.content_margin_right = 14
	return st

## Window buttons wearing Yahya's Gemini plates (assets/art/buttons): [picture, end-cap width].
const WIN_ART := {"main": ["win_main", 29], "second": ["win_second", 20], "buy": ["win_buy", 27]}
const WIN_BUY := ["BUY", "CLAIM", "COLLECT"]

func _win_art(kind: String, text: String) -> String:
	# wood and the Smith/Merchant slate plates (repair, whet, buy, watch) keep their own art
	if kind in ["wood", "repair", "whet", "buy", "watch"]:
		return ""
	var w := "second" if kind == "alt" else "main"
	if kind != "alt" and String(text.to_upper().get_slice(" ", 0)) in WIN_BUY:
		w = "buy"
	return w if UiCfg.art(WIN_ART[w][0]) != null else ""

## The plate's ends keep their shape, the plain middle stretches with the word.
func _win_skin(b: Button, w: String) -> void:
	var st := StyleBoxTexture.new()
	st.texture = UiCfg.art(WIN_ART[w][0])
	var cap: int = WIN_ART[w][1]
	st.texture_margin_left = cap
	st.texture_margin_right = cap
	st.texture_margin_top = 10
	st.texture_margin_bottom = 10
	st.content_margin_left = cap + 8
	st.content_margin_right = cap + 8
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	var hv := st.duplicate() as StyleBoxTexture
	hv.modulate_color = Color(1.12, 1.08, 1.0)
	var pr := st.duplicate() as StyleBoxTexture
	pr.modulate_color = Color(0.82, 0.78, 0.74)
	var off := st.duplicate() as StyleBoxTexture
	off.modulate_color = Color(0.5, 0.48, 0.46, 0.9)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, cap * 2 + 56)
	# light words with a dark outline read on every plate
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color("#fff4d6"))
	b.add_theme_color_override("font_disabled_color", Color("#b8ab98"))
	b.add_theme_color_override("font_outline_color", Color("#2a1406"))
	b.add_theme_constant_override("outline_size", 5)

## A 9-slice button plate from assets/art/ui/<name>.png (corners kept, middle stretches).
func _plate(name: String, mx: int, my: int) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = load("res://assets/art/ui/%s.png" % name)
	st.texture_margin_left = mx
	st.texture_margin_right = mx
	st.texture_margin_top = my
	st.texture_margin_bottom = my
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	return st

func row() -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	r.add_theme_constant_override("v_separation", 8)
	return r

func box(bb: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.add_child(rt(bb))
	return pc

func bar(v: float, mx: float, text: String, kind := "") -> Control:
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = maxf(1.0, mx)
	pb.value = clampf(v, 0, mx)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 20)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := "#5b6cf0"
	if kind == "hp": fill = "#e0445e"
	elif kind == "en": fill = "#f0a326"
	if kind == "xp" or kind == "":
		pb.add_theme_stylebox_override("fill", _grad_fill(Color("#38e1ff"), Color("#d66bff")))
	else:
		pb.add_theme_stylebox_override("fill", sb(fill, fill, 0, 0))
	var l := lbl(text.to_upper(), 11, Color.WHITE, F_HEAD_B, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if kind != "xp":   # the HUD xp strip is too thin for the frame
		pb.add_child(Frames.bar_frame())
	pb.add_child(l)
	return pb

## The level (XP) bar on the profile card. Yahya's Gemini pictures from the Rig
## Editor's Pages window (PageCfg "xpbar"): track (empty bar), fill (full bar,
## revealed from the left, not squeezed) and frame on top; else the game's own bar.
## Yahya's Gemini level bar (Dec 17): used while the Pages editor sets no other.
const XP_ART := {"frame": "res://assets/art/buttons/xp_frame.png", "fill": "res://assets/art/buttons/xp_fill.png",
	"w": 72, "h": 12, "pad": 3, "padx": 8, "capx": 16}

func _xp_bar(v: float, mx: float) -> Control:
	var e := PageCfg.page("xpbar")
	if e.is_empty() and PageCfg.tex(String(XP_ART["frame"])) != null:
		e = XP_ART
	var m := int(e.get("m", 6))
	var fill_t := PageCfg.tex(String(e.get("fill", "")))
	var fr := PageCfg.plate(String(e.get("frame", "")), m)
	if fr != null and e.has("capx"):
		# long thin frame: only its end caps keep their size
		fr.texture_margin_left = float(e["capx"])
		fr.texture_margin_right = float(e["capx"])
		fr.texture_margin_top = 0
		fr.texture_margin_bottom = 0
	var tr := PageCfg.plate(String(e.get("track", "")), m)
	if fill_t == null and fr == null and tr == null and not e.has("h"):
		var xb := bar(v, mx, "", "xp")
		xb.custom_minimum_size = Vector2(50, 10)
		return xb
	var c := Control.new()
	c.custom_minimum_size = Vector2(float(e.get("w", 50)), float(e.get("h", 14)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := clampf(v / maxf(1.0, mx), 0.0, 1.0)
	var pad := float(e.get("pad", 2))
	var c1 := Color(String(e.get("c1", "#38e1ff")))
	var c2 := Color(String(e.get("c2", "#d66bff")))
	var show_txt := bool(e.get("txt", false))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		if tr != null:
			c.draw_style_box(tr, r)
		elif fr == null or not e.has("capx"):
			c.draw_rect(r, Color("#1e1206"))
		else:
			# the frame's middle is see-through: dark behind the empty part only
			var px0 := float(e.get("padx", pad))
			c.draw_rect(Rect2(r.position + Vector2(px0 - 2, 2), r.size - Vector2(px0 * 2 - 4, 4)), Color("#1e1206"))
		var padx := float(e.get("padx", pad))
		var inner := Rect2(r.position + Vector2(padx, pad), r.size - Vector2(padx * 2.0, pad * 2.0))
		if k > 0.0 and inner.size.x > 0.0:
			var fw := inner.size.x * k
			if fill_t != null:
				var src := Rect2(0, 0, fill_t.get_width() * k, fill_t.get_height())
				c.draw_texture_rect_region(fill_t, Rect2(inner.position, Vector2(fw, inner.size.y)), src)
			else:
				var p0 := inner.position
				var cm := c1.lerp(c2, k)
				c.draw_polygon(PackedVector2Array([p0, p0 + Vector2(fw, 0), p0 + Vector2(fw, inner.size.y), p0 + Vector2(0, inner.size.y)]),
					PackedColorArray([c1, cm, cm, c1]))
		if fr != null:
			c.draw_style_box(fr, r)
		if show_txt:
			var txt := "%d/%d" % [int(v), int(mx)]
			var fs := int(clampf(c.size.y * 0.7, 8, 16))
			var tw := F_BODY.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pos := Vector2((c.size.x - tw) * 0.5, c.size.y * 0.5 + fs * 0.35)
			c.draw_string_outline(F_BODY, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.BLACK)
			c.draw_string(F_BODY, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE))
	return c

var grad_cache := {}
func _grad_fill(a: Color, b: Color) -> StyleBox:
	var k := a.to_html() + b.to_html()
	if grad_cache.has(k):
		return grad_cache[k]
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var st := StyleBoxTexture.new()
	st.texture = gt
	grad_cache[k] = st
	return st

func tex(path: String) -> Texture2D:
	return load(path)

func img(path: String, size: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func framed(path: String, size: float) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#2a2018", "#a8713a", 3, 0))
	pc.add_child(img(path, size))
	return pc

# ================= layout =================
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	root = Control.new()
	root.theme = _theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)
	# title key art (only on the title screen)
	# (Baybars before the desert city; scripts/title_scene.gd)
	title_bg = TitleScene.new()
	title_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_bg.visible = false
	root.add_child(title_bg)
	# the lobby (village view): backdrop, leader in the middle, tasks left, menu right
	lobby = Control.new()
	lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby.visible = false
	root.add_child(lobby)
	# seasonal event weather (snow, petals, embers, leaves)
	fx = Control.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.visible = false
	fx.draw.connect(_draw_fx)
	root.add_child(fx)
	# HUD
	var hm := MarginContainer.new()
	hm.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for s in ["left", "right", "top"]:
		hm.add_theme_constant_override("margin_" + s, 8)
	hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hm)
	hud_box = HBoxContainer.new()
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.add_theme_constant_override("separation", 8)
	hm.add_child(hud_box)
	duel = HBoxContainer.new()
	duel.add_theme_constant_override("separation", 8)
	duel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dm := MarginContainer.new()
	dm.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for s in ["left", "right", "top"]:
		dm.add_theme_constant_override("margin_" + s, 8)
	dm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dv := VBoxContainer.new()
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_theme_constant_override("separation", 2)
	dm.add_child(dv)
	dv.add_child(duel)
	# one duel tip at a time, typed out, the next one replacing it (Yahya)
	tick_box = Control.new()
	tick_box.custom_minimum_size = Vector2(0, 36 + TIP_DOWN)
	tick_box.clip_contents = true
	tick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(tick_box)
	tick_lbl = rt("", 12)
	tick_lbl.fit_content = false
	tick_lbl.add_theme_color_override("font_outline_color", Color("#0b0e14"))
	tick_lbl.add_theme_constant_override("outline_size", 5)
	tick_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick_box.add_child(tick_lbl)
	root.add_child(dm)
	# bottom bar
	var bm := MarginContainer.new()
	bm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bm.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for s in ["left", "right", "bottom"]:
		bm.add_theme_constant_override("margin_" + s, 8)
	bm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bm)
	bottom_wrap = HBoxContainer.new()
	bottom_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bm.add_child(bottom_wrap)
	bottom = VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.add_child(bottom)
	# home screen side shortcuts
	side_l = VBoxContainer.new()
	side_r = VBoxContainer.new()
	for sc in [[side_l, Control.PRESET_CENTER_LEFT], [side_r, Control.PRESET_CENTER_RIGHT]]:
		var c: VBoxContainer = sc[0]
		c.add_theme_constant_override("separation", 10)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(sc[1])
		c.grow_horizontal = Control.GROW_DIRECTION_END if sc[1] == Control.PRESET_CENTER_LEFT else Control.GROW_DIRECTION_BEGIN
		c.grow_vertical = Control.GROW_DIRECTION_BOTH
		c.position.x = 8.0 if sc[1] == Control.PRESET_CENTER_LEFT else -8.0
		root.add_child(c)
	# title screen layer (logo, glass menu, corner icons); windows cover it
	title_ui = Control.new()
	title_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_ui.visible = false
	root.add_child(title_ui)
	# window overlay
	overlay = ColorRect.new()
	overlay.color = Color(0.02, 0.02, 0.04, 0.8)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(_on_overlay_input)
	overlay.material = _blur_material()
	overlay_mat = overlay.material
	ButtonFx.modal = overlay
	root.add_child(overlay)
	var om := MarginContainer.new()
	om.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		om.add_theme_constant_override("margin_" + s, 12)
	om.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(om)
	win_margin = om
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	om.add_child(scroll)
	touch_scroll = TOUCH_SCROLL.new()
	touch_scroll.area = overlay
	touch_scroll.main_scroll = scroll
	overlay.add_child(touch_scroll)
	var center := HBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var vc := VBoxContainer.new()
	vc.alignment = BoxContainer.ALIGNMENT_CENTER
	vc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(vc)
	win = PanelContainer.new()
	win.add_theme_stylebox_override("panel", Frames.window())
	Frames.animate(win)
	vc.add_child(win)
	win_box = VBoxContainer.new()
	win_box.add_theme_constant_override("separation", 10)
	win.add_child(win_box)
	win_x = Button.new()
	win_x.custom_minimum_size = Vector2(40, 40)
	win_x.size = Vector2(40, 40)
	win_x.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	win_x.visible = false
	_x_style(win_x)
	win_x.pressed.connect(_on_btn.bind(close_win))
	overlay.add_child(win_x)

func _on_resize() -> void:
	bottom.custom_minimum_size.x = minf(560.0, vw() - 16.0)
	if panel != "":
		_refresh_panel()

func _on_overlay_input(ev: InputEvent) -> void:
	if page_on:
		return  # a full page closes with its back button, not a tap beside it
	if ev is InputEventMouseButton and ev.pressed and view == "hub" and panel in ["bag", "hero", "smith", "shop", "board", "dummy", "help", "skills", "quests", "arena", "map", "wardrobe", "style_shop", "treasury"] + SOCIAL_PANELS:
		close_win()

func set_view(v: String) -> void:
	var came := v == "hub" and view != "hub"
	view = v
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false
	# Yahya (Dec 15): no more walking in the village, the lobby screen takes its place;
	# the village map only stays as the moving picture behind the title
	hub.active = false
	hub.demo = v == "title"
	hub.visible = v == "title"
	title_bg.visible = v == "title"
	_update_fx()
	battle.show_battle(v == "battle")
	_view_music()
	if v == "hub":
		if Data.S != null:
			Meta.refresh_day()
			if Meta.login_ready() and panel == "":
				v_quests.call_deferred()
			_maybe_lessons()
	if v != "battle":
		hub.cam.make_current()
	render_all()
	if came:
		_side_entrance.call_deferred()

## After the first win, Sir Alden shows the Blacksmith once (scripts/smith_tutorial.gd).
func _maybe_smith_lesson() -> void:
	var st: GDScript = load("res://scripts/smith_tutorial.gd")
	if not st.should_run_smith(self):
		return
	for c in get_children():
		if c.get_script() == st:
			return
	add_child(st.new(self))

## Sir Alden's village lessons, in order: each starts only when its turn has come.
func _maybe_lessons() -> void:
	_maybe_smith_lesson()
	_maybe_shop_lesson()
	_maybe_skills_lesson()
	_maybe_bag_lesson()
	_maybe_armory_lesson()
	_maybe_arena_lesson()
	_maybe_map_lesson()
	_maybe_daily_lesson()
	_maybe_lesson("event_tutorial", "should_run_event")
	_maybe_lesson("chat_tutorial", "should_run_chat")
	_maybe_lesson("repair_tutorial", "should_run_repair")
	_maybe_lesson("gems_tutorial", "should_run_gems")
	_maybe_lesson("style_tutorial", "should_run_style")
	_maybe_lesson("moves_tutorial", "should_run_moves")
	_maybe_lesson("poses_tutorial", "should_run_poses")
	_maybe_lesson("rise_tutorial", "should_run_rise")

const LESSON_FLAGS := ["tut_smith", "tut_shop", "tut_skills", "tut_bag", "tut_armory", "tut_arena", "tut_map", "tut_daily", "tut_event", "tut_chat", "tut_style", "tut_moves", "tut_repair", "tut_poses", "tut_gems", "tut_second", "tut_rebirth"]

## How to play > Replay lessons: Sir Alden shows the village again, one lesson at a time.
func _replay_lessons() -> void:
	for f in LESSON_FLAGS:
		Data.S.erase(f)
	Data.save_game()
	close_win()
	toast("Sir Alden will show you around the village again.")
	_maybe_lessons()

## Adds scripts/<file>.gd as a lesson when its check passes and no other lesson is on.
func _maybe_lesson(file: String, check: String) -> void:
	var st: GDScript = load("res://scripts/%s.gd" % file)
	if not bool(st.call(check, self)):
		return
	for c in get_children():
		if c.has_method("_find_ctrl"):
			return   # another lesson goes first
	add_child(st.new(self))

## After the Shop lesson, the Daily lesson once, when no other lesson is on (scripts/daily_tutorial.gd).
func _maybe_daily_lesson() -> void:
	var st: GDScript = load("res://scripts/daily_tutorial.gd")
	if not st.should_run_daily(self):
		return
	for c in get_children():
		if c.has_method("_find_ctrl"):
			return   # another lesson goes first
	add_child(st.new(self))

## After the Shop lesson and a fourth win, the World Map lesson once, when no other lesson is on (scripts/map_tutorial.gd).
func _maybe_map_lesson() -> void:
	var st: GDScript = load("res://scripts/map_tutorial.gd")
	if not st.should_run_map(self):
		return
	for c in get_children():
		if c.has_method("_find_ctrl"):
			return   # another lesson goes first
	add_child(st.new(self))

## The first time the Arena is open, its lesson once, when no other lesson is on (scripts/arena_tutorial.gd).
func _maybe_arena_lesson() -> void:
	var st: GDScript = load("res://scripts/arena_tutorial.gd")
	if not st.should_run_arena(self):
		return
	for c in get_children():
		if c.has_method("_find_ctrl"):
			return   # another lesson goes first
	add_child(st.new(self))

## After the Shop lesson and a third win, the Armory lesson once, when no other lesson is on (scripts/armory_tutorial.gd).
func _maybe_armory_lesson() -> void:
	var st: GDScript = load("res://scripts/armory_tutorial.gd")
	if not st.should_run_armory(self):
		return
	for c in get_children():
		if c.has_method("_find_ctrl"):
			return   # the Skills or Gear lesson goes first
	add_child(st.new(self))

## The first wearable loot after the Shop (and Skills) lessons gets the Gear lesson once (scripts/bag_tutorial.gd).
func _maybe_bag_lesson() -> void:
	var st: GDScript = load("res://scripts/bag_tutorial.gd")
	if not st.should_run_bag(self):
		return
	for c in get_children():
		if c.get_script() == st:
			return
	add_child(st.new(self))

## After the Shop lesson, the first free talent point gets the Skills lesson once (scripts/skills_tutorial.gd).
func _maybe_skills_lesson() -> void:
	var st: GDScript = load("res://scripts/skills_tutorial.gd")
	if not st.should_run_skills(self):
		return
	for c in get_children():
		if c.get_script() == st:
			return
	add_child(st.new(self))

## After the Smith lesson and a second win, Sir Alden shows the Shop once (scripts/shop_tutorial.gd).
func _maybe_shop_lesson() -> void:
	var st: GDScript = load("res://scripts/shop_tutorial.gd")
	if not st.should_run_shop(self):
		return
	for c in get_children():
		if c.get_script() == st:
			return
	add_child(st.new(self))

## Background loop for the current screen (tracks made with Higgsfield, assets/music).
func _view_music() -> void:
	match view:
		"title": Sfx.music("title")
		"hub": Sfx.music("village")
		"battle": Sfx.music("boss" if battle.e.get("boss", false) else "duel")

func _side_entrance() -> void:
	await get_tree().process_frame
	if is_instance_valid(lobby_menu):
		ButtonFx.enter_all(lobby_menu, "slide_r", 0.04)

func render_all() -> void:
	if title_ui != null:
		title_ui.visible = view == "title" and not overlay.visible
	bottom.custom_minimum_size.x = minf(560.0, vw() - 16.0)
	render_hud()
	render_bottom()
	render_duel()
	render_side()
	render_lobby()

func clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()

# ================= Lobby (Yahya, Dec 15) =================
## The village view is a lobby now, laid out like Yahya's reference: the civilization's
## city behind, Saladin standing idle in the middle, the stage and daily tasks on the
## left, the gold menu buttons and the big Battle button on the right. Currencies, potions
## and the Bag sit in the top bar (render_hud).
var lobby_menu: Control = null
var lobby_stage: Control = null

## the lobby menu list lives in UiCfg (the Rig Editor's Buttons page previews it)
const LOBBY_MENU := UiCfg.LOBBY_MENU

func render_lobby() -> void:
	if lobby == null:
		return
	var on := view == "hub" and Data.S != null
	lobby.visible = on
	if not on:
		if lobby.get_child_count() > 0:
			clear(lobby)
			lobby_menu = null
			lobby_stage = null
		return
	# the leader keeps idling between refreshes: build the backdrop and stage once
	# the chosen commander stands there (Yahya, Dec 15: Osman picked, Saladin showed)
	var who := String(Data.S.get("cmdr", ""))
	if who == "" or Char3D.for_commander(who) == "":
		who = "foe_saladin"
	if lobby_stage != null and is_instance_valid(lobby_stage) and String(lobby_stage.get("rig_id")) != who:
		lobby_stage = null
	if lobby_stage == null or not is_instance_valid(lobby_stage):
		clear(lobby)
		var civ := String(Data.S.get("civ", "arabia"))
		# the civ's living layered scene (scripts/lobby_bg.gd); old city card until its art is in
		var bg := LobbyBg.new()
		bg.civ = civ
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lobby.add_child(bg)
		# darker edges so the panels read, light in the middle on the leader
		var shade := Control.new()
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.draw.connect(func():
			var w := shade.size.x
			var h := shade.size.y
			var dk := Color(0.09, 0.05, 0.02, 0.66)
			var cl := Color(0.09, 0.05, 0.02, 0.0)
			var sw := w * 0.36
			shade.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sw, 0), Vector2(sw, h), Vector2(0, h)]), PackedColorArray([dk, cl, cl, dk]))
			shade.draw_polygon(PackedVector2Array([Vector2(w - sw, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - sw, h)]), PackedColorArray([cl, dk, dk, cl]))
			var tk := Color(0.09, 0.05, 0.02, 0.5)
			shade.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 80), Vector2(0, 80)]), PackedColorArray([tk, tk, cl, cl]))
			shade.draw_polygon(PackedVector2Array([Vector2(0, h - 60), Vector2(w, h - 60), Vector2(w, h), Vector2(0, h)]), PackedColorArray([cl, cl, tk, tk])))
		lobby.add_child(shade)
		var st := LOBBY_STAGE.new()
		st.rig_id = who
		st.bg = bg
		var pp := "res://assets/art/civs/platform_%s.png" % civ
		if ResourceLoader.exists(pp):
			st.platform = tex(pp)
			st.plat_top = float(LobbyBgCfg.of(civ).get("plat_top", 0.2))
		st.anchor_left = 0.3
		st.anchor_right = 0.66
		st.anchor_top = 0.0
		st.anchor_bottom = 1.0
		st.offset_top = 58
		st.offset_bottom = -6
		lobby.add_child(st)
		lobby_stage = st
		# name tag beside the leader's head, like the player tag in the reference
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", _lobby_box(Color("#2a1608d8"), 1, 8))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		var lvp := PanelContainer.new()
		var lvs := StyleBoxFlat.new()
		lvs.bg_color = Color("#c98a1e")
		lvs.set_corner_radius_all(5)
		lvs.content_margin_left = 6
		lvs.content_margin_right = 6
		lvp.add_theme_stylebox_override("panel", lvs)
		var civ_n := civ.capitalize()
		for c in Data.CIVS:
			if String(c["id"]) == civ:
				civ_n = String(c["n"])
		lvp.add_child(lbl(civ_n, 11, Color("#2a1608"), F_BODY, false))
		th.add_child(lvp)
		th.add_child(lbl(Data.cmdr_name(who), 14, Color("#fff1d0"), F_HEAD_S, false))
		tag.add_child(th)
		tag.anchor_left = 0.33
		tag.anchor_right = 0.33
		tag.anchor_top = 0.2
		tag.anchor_bottom = 0.2
		lobby.add_child(tag)
	# refresh the panels (gold, quests and badges change)
	for c in lobby.get_children():
		if c.has_meta("lobby_panel"):
			lobby.remove_child(c)
			c.queue_free()
	# Mail: letters shipped with this version, then (every few minutes) the server's
	Mail.deliver_news()
	Offers.remind()  # a letter when a supply is about to end
	Mail.fetch(false, _on_mail_fetched)
	var left := _lobby_tasks()
	left.set_meta("lobby_panel", true)
	lobby.add_child(left)
	var right := _lobby_menu()
	right.set_meta("lobby_panel", true)
	lobby.add_child(right)
	lobby_menu = right
	var chat := _lobby_chat()
	if chat != null:
		chat.set_meta("lobby_panel", true)
		lobby.add_child(chat)
	var wk := _lobby_weekend()
	if wk != null:
		wk.set_meta("lobby_panel", true)
		lobby.add_child(wk)

## The Friday and Saturday banner at the top of the lobby: the running event's name,
## the time left and a GO button. Only while the event is on and the server told us so.
func _lobby_weekend() -> Control:
	var ev: Dictionary = Online.event
	if ev.is_empty() or not bool(ev.get("active", false)) or not Meta.arena_open():
		return null
	var left := float(ev.get("ends_at", 0)) / 1000.0 - Time.get_unix_time_from_system()
	if left <= 0.0:
		return null
	var p := PanelContainer.new()
	var sb := _lobby_box(Color("#3a0f0ce8"), 2, 10)
	sb.border_color = Color("#f2c14e")
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ip := ARENA_ART_DIR + "icon_event.png"
	if ResourceLoader.exists(ip):
		var ic := img(ip, 34)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.add_child(lbl("%s IS LIVE" % String(EVENT_NAMES.get(String(ev.get("kind", "boss")), "Weekend Event")).to_upper(), 14, Color("#ffe9a8"), F_HEAD_S, false))
	v.add_child(lbl("Ends in %s" % Online.fmt_left(int(left)), 11, Color("#f0d9b0"), F_BODY, false))
	h.add_child(v)
	var go := btn("GO", v_modes, "")
	go.custom_minimum_size = Vector2(56, 30)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)
	p.add_child(h)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.0
	p.anchor_bottom = 0.0
	p.offset_top = 58
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return p

## A brown panel with a gold rim (the game's window colours).
func _lobby_box(bg: Color, bw := 2, r := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color("#c9973c")
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(8)
	s.shadow_color = Color(0.05, 0.02, 0.0, 0.5)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	return s

## Left panel: stage and region like the reference's season block, then today's tasks.
func _lobby_tasks() -> Control:
	var S = Data.S
	var m := MarginContainer.new()
	m.anchor_top = 0.0
	m.anchor_bottom = 1.0
	m.offset_left = 10
	m.offset_top = 92
	m.offset_bottom = -10
	m.offset_right = 10 + 206
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	m.add_child(v)
	var reg: Dictionary = Data.region(S["stage"])
	var t1 := lbl("STAGE %d" % int(S["stage"]), 26, Color("#fff1d0"), F_HEAD_B, false)
	t1.add_theme_color_override("font_outline_color", Color("#2a1608"))
	t1.add_theme_constant_override("outline_size", 5)
	v.add_child(t1)
	var t2 := lbl(String(reg["n"]).to_upper(), 15, GOLD, F_HEAD_S, false)
	t2.add_theme_color_override("font_outline_color", Color("#2a1608"))
	t2.add_theme_constant_override("outline_size", 4)
	v.add_child(t2)
	var f: Dictionary = S["foe"]
	var in5 := (int(S["stage"]) - 1) % 5
	var pb := bar(in5 + 1, 5, "", "xp")
	pb.custom_minimum_size = Vector2(150, 8)
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(pb)
	var to_boss := 4 - in5
	var bl := lbl("Boss stage!" if f["boss"] else "Boss in %d stage%s" % [to_boss, "" if to_boss == 1 else "s"], 12, Color("#ff9a7a") if f["boss"] else Color("#e8d3a8"), F_BODY, false)
	bl.add_theme_color_override("font_outline_color", Color("#2a1608"))
	bl.add_theme_constant_override("outline_size", 3)
	v.add_child(bl)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	v.add_child(gap)
	# daily tasks, tap the block to open the Daily window
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", _lobby_box(Color("#3d2412c8")))
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 4)
	qp.add_child(qv)
	var hh := HBoxContainer.new()
	var ht := lbl("DAILY TASKS", 13, GOLD, F_HEAD_S, false)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	var ready := Meta.quests_ready()
	if ready > 0:
		hh.add_child(lbl("%d ready!" % ready, 12, GOOD, F_BODY, false))
	qv.add_child(hh)
	for q in Meta.daily().get("q", []):
		var claimed := bool(q["claimed"])
		var have := mini(int(q["have"]), int(q["need"]))
		var need := int(q["need"])
		var ql := lbl(String(q["t"]), 11, Color("#c9b48a") if claimed else Color("#f3e3c0"), F_BODY, false)
		ql.clip_text = true
		ql.custom_minimum_size.x = 180
		qv.add_child(ql)
		var qr := HBoxContainer.new()
		qr.add_theme_constant_override("separation", 6)
		var nl := lbl("Done" if claimed else "%d / %d" % [have, need], 13, GOOD if have >= need else Color.WHITE, F_BODY, false)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qr.add_child(nl)
		var chip := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color("#8a5a14") if not claimed else Color("#4b3115")
		cs.border_color = Color("#f2c45a")
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(4)
		cs.content_margin_left = 4
		cs.content_margin_right = 6
		chip.add_theme_stylebox_override("panel", cs)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 3)
		ch.add_child(img("res://assets/icons/gold.png", 14))
		ch.add_child(lbl(str(Meta.quest_reward(q)), 12, Color("#fff1d0"), F_BODY, false))
		chip.add_child(ch)
		qr.add_child(chip)
		qv.add_child(qr)
		var line := ColorRect.new()
		line.color = Color("#c9973c44")
		line.custom_minimum_size = Vector2(0, 1)
		qv.add_child(line)
	var dl := lbl(("Daily reward ready!" if Meta.login_ready() else "Login streak: day %d" % Meta.login_day()), 12, GOOD if Meta.login_ready() else Color("#e8d3a8"), F_BODY, false)
	qv.add_child(dl)
	qp.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_on_btn(v_quests))
	v.add_child(qp)
	return m

## Right side: gold menu buttons in two columns, the big gold Battle button under them.
func _lobby_menu() -> Control:
	var m := VBoxContainer.new()
	m.anchor_left = 1.0
	m.anchor_right = 1.0
	m.anchor_top = 1.0
	m.anchor_bottom = 1.0
	var pnl := UiCfg.panel("lobby")
	m.offset_left = -10 - int(pnl.get("w", 236)) + int(pnl.get("dx", 0))
	m.offset_right = -10 + int(pnl.get("dx", 0))
	m.offset_bottom = -10 + int(pnl.get("dy", 0))
	m.grow_vertical = Control.GROW_DIRECTION_BEGIN
	m.add_theme_constant_override("separation", 5)
	var g := GridContainer.new()
	g.columns = clampi(int(pnl.get("cols", 2)), 1, 4)
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 4)
	m.add_child(g)
	for it in LOBBY_MENU:
		var label := String(it[1])
		var badge := false
		match label:
			"Hero": badge = false
			"Smith": badge = _smith_alert()
			"Skills": badge = Meta.points_free() > 0
			"Armory": badge = Data.sig_id() == ""
			"Daily": badge = Meta.login_ready() or Meta.quests_ready() > 0 or ArenaTasks.ready() > 0
			"Tavern": badge = Tavern.ready_count() > 0
			"Store": badge = Offers.waiting() > 0
			"Weekend":
				continue  # the events are cards on the battle-mode page now (Yahya, Dec 26)
			"Arena":
				continue  # moved onto the battle-mode page behind BATTLE (Yahya, Dec 25)
			"Hospital":
				# Arena injuries (Yahya, Dec 19): only useful once the Arena is open
				if not Hospital.ENABLED or not Meta.arena_open():
					continue
				badge = Hospital.alert()
			"Pass":
				if not BattlePass.is_open():
					continue
				BattlePass.roll()
				badge = not BattlePass.waiting().is_empty()
			"Event":
				if Meta.event().is_empty():
					continue
				badge = Store.gems() >= Meta.EVENT_RUNE
			"Chat", "Mail":
				continue  # their own round buttons in the bottom-left corner (_lobby_chat)
		if UiCfg.hidden("lobby", label):
			continue
		g.add_child(UiCfg.apply(_lobby_btn(String(it[0]), label, Callable(self, String(it[2])), badge), "lobby", label))
	# the big gold Battle button (the reference's READY)
	var f: Dictionary = Data.S["foe"]
	var nx := lbl(("BOSS: " if f["boss"] else "Next: ") + String(f["name"]), 12, Color("#ffb08a") if f["boss"] else Color("#fbe9c4"), F_BODY, false)
	nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nx.add_theme_color_override("font_outline_color", Color("#2a1608"))
	nx.add_theme_constant_override("outline_size", 4)
	nx.clip_text = true
	m.add_child(nx)
	var start := Button.new()
	UiCfg.battle_look(start, F_HEAD_B)
	# Yahya's own BATTLE picture has its shape: no square shine or glow outline on it
	var own := UiCfg.art("Battle") != null
	if not own:
		start.add_child(GOLD_SHINE.new())
	ButtonFx.style(start, "stamp", "embers" if bool(f.get("boss", false)) else ("" if own else "glow"))
	start.pressed.connect(_on_btn.bind(v_modes))  # always the battle-mode page first (Yahya, Dec 25)
	# Battle can be restyled but never hidden: it is the way into the game
	m.add_child(UiCfg.apply(start, "lobby", "Battle"))
	return m

## Chat lives in the bottom-left corner of the lobby, out of the menu (Yahya, Dec 17).
func _lobby_chat() -> Control:
	if UiCfg.hidden("lobby", "Chat") and UiCfg.hidden("lobby", "Mail"):
		return null
	var icon := "res://assets/icons/chat_side.png"
	for it in LOBBY_MENU:
		if String(it[1]) == "Chat":
			icon = String(it[0])
	var b := Button.new()
	UiCfg.chat_look(b, icon, F_HEAD_S)
	var badge := Social.dm_unread() > 0
	ButtonFx.style(b, "wiggle", "bob" if badge else "")
	b.pressed.connect(_on_btn.bind(v_chat))
	if badge:
		_badge(b)
	var m := MarginContainer.new()
	m.anchor_top = 1.0
	m.anchor_bottom = 1.0
	m.offset_left = 10
	m.offset_bottom = -10
	m.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	m.add_child(row)
	if not UiCfg.hidden("lobby", "Chat"):
		row.add_child(UiCfg.apply(b, "lobby", "Chat"))
	# Mail sits beside Chat (Yahya, Dec 18): reports, update letters, rewards
	if not UiCfg.hidden("lobby", "Mail"):
		var mb := Button.new()
		UiCfg.round_look(mb, _menu_icon("Mail"), "Mail", F_HEAD_S)
		var mn := Mail.unread()
		ButtonFx.style(mb, "wiggle", "bob" if mn > 0 else "")
		mb.pressed.connect(_on_btn.bind(v_mail))
		if mn > 0:
			_badge(mb, str(mini(mn, 99)))
		row.add_child(UiCfg.apply(mb, "lobby", "Mail"))
	return m

func _menu_icon(label: String) -> String:
	for it in LOBBY_MENU:
		if String(it[1]) == label:
			return String(it[0])
	return "res://assets/icons/event.png"

## One gold menu button: icon on the left, its name beside it.
func _lobby_btn(icon: String, text: String, cb: Callable, badge := false) -> Button:
	var b := Button.new()
	UiCfg.lobby_look(b, icon, text, F_HEAD_S)
	ButtonFx.style(b, "wiggle", "bob" if badge else "")
	b.pressed.connect(_on_btn.bind(cb))
	if badge:
		_badge(b)
	return b

# ================= HUD / bottom / duel =================
func render_hud() -> void:
	clear(hud_box)
	if view != "hub" or Data.S == null:
		return
	var S = Data.S
	var top := VBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# profile card (Yahya: bigger portrait, clearer details): brown card, framed
	# portrait on the left, hero name, level with XP bar and power on the right
	var card := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("#3d2412c8")
	cs.border_color = Color("#a8743c")
	cs.set_border_width_all(2)
	cs.set_corner_radius_all(12)
	cs.content_margin_left = 4
	cs.content_margin_top = 4
	cs.content_margin_bottom = 4
	cs.content_margin_right = 10
	cs.shadow_color = Color(0.08, 0.04, 0.01, 0.55)
	cs.shadow_size = 6
	cs.shadow_offset = Vector2(0, 3)
	card.add_theme_stylebox_override("panel", cs)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var av := Button.new()
	var avs := StyleBoxFlat.new()
	avs.bg_color = Color("#24160c")
	avs.set_border_width_all(3)
	avs.set_corner_radius_all(10)
	avs.set_content_margin_all(3)
	var prof := Social.me()
	avs.border_color = Color(String(Social.frame_def(String(prof["frame"]))["c"]))
	for st in ["normal", "hover", "pressed", "focus"]:
		av.add_theme_stylebox_override(st, avs)
	av.icon = tex(Social.icon_path(String(prof["icon"])))
	av.expand_icon = true
	av.custom_minimum_size = Vector2(72, 72)
	var fpic := Social.frame_pic(String(prof["frame"]))
	if fpic != null:
		# Yahya's picture frame over the portrait (Dec 17)
		var fe := StyleBoxEmpty.new()
		fe.set_content_margin_all(72 * Social.frame_hole(String(prof["frame"])))
		for st in ["normal", "hover", "pressed", "focus"]:
			av.add_theme_stylebox_override(st, fe)
		var fo := TextureRect.new()
		fo.texture = fpic
		fo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fo.stretch_mode = TextureRect.STRETCH_SCALE
		fo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av.add_child(fo)
	av.pressed.connect(_on_btn.bind(v_hero))
	ButtonFx.style(av, "flash")
	ch.add_child(av)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.custom_minimum_size.x = 96
	var nm := lbl(String(S.get("name", "Hero")), 15, Color("#fff1d0"), F_BODY, false)
	nm.add_theme_color_override("font_outline_color", Color("#2a1608"))
	nm.add_theme_constant_override("outline_size", 3)
	nm.clip_text = true
	nm.custom_minimum_size.x = 96
	lv.add_child(nm)
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 5)
	var lvl_l := lbl("Lv %d" % int(S["lvl"]), 13, Color("#9cc4ff"), F_BODY, false)
	lvl_l.add_theme_color_override("font_outline_color", Color("#2a1608"))
	lvl_l.add_theme_constant_override("outline_size", 3)
	var lvw: Control = lvl_l
	var lvt := UiCfg.art("level")
	# own badges with a wider middle for levels 10-99 and 100+ (when Yahya's pictures exist)
	var lv_n := int(S["lvl"])
	var lv_wide: Texture2D = UiCfg.art("level_100") if lv_n >= 100 else (UiCfg.art("level_10") if lv_n >= 10 else null)
	if lv_wide != null:
		lvt = lv_wide
	if lvt != null:
		# Yahya's level badge (Dec 17): the number is written in its middle
		var lb := TextureRect.new()
		lb.texture = lvt
		lb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var lv_key := "level_100" if lv_n >= 100 and lv_wide != null else ("level_10" if lv_wide != null else "level")
		var lbh := 52.0 if lv_key == "level_100" else 32.0  # the max-level emblem is shown bigger
		lb.custom_minimum_size = Vector2(lbh * lvt.get_width() / lvt.get_height(), lbh)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lvl_l.text = str(lv_n)
		lvl_l.add_theme_color_override("font_color", Color.WHITE)
		lvl_l.set_meta("hs", true)
		lvl_l.add_theme_color_override("font_outline_color", Color("#0d1a3a"))
		lvl_l.add_theme_constant_override("outline_size", 1 if lv_key == "level" else 2)
		lvl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lvl_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# the number sits exactly on each badge's blue plate (measured from the pictures)
		var pr: Array = LV_PLATE[lv_key]
		lvl_l.anchor_left = pr[0]
		lvl_l.anchor_top = pr[1]
		lvl_l.anchor_right = pr[2]
		lvl_l.anchor_bottom = pr[3]
		lvl_l.offset_left = 0
		lvl_l.offset_top = 0
		lvl_l.offset_right = 0
		lvl_l.offset_bottom = 0
		lvl_l.clip_text = false
		var pw: float = lb.custom_minimum_size.x * (pr[2] - pr[0])
		var ph: float = lbh * (pr[3] - pr[1])
		var lf: Font = lvl_l.get_theme_font("font")
		var fs := 14
		while fs > 6:
			var ss := lf.get_string_size(lvl_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			if ss.x <= pw * 0.9 and fs <= ph * 1.05:
				break
			fs -= 1
		lvl_l.add_theme_font_size_override("font_size", fs)
		# the pixel font draws its digits low in the line box: lift them to the plate centre
		var nd: Array = LV_NUDGE[lv_key]
		lvl_l.offset_left = nd[0]
		lvl_l.offset_right = nd[0]
		lvl_l.offset_top = nd[1]
		lvl_l.offset_bottom = nd[1]
		lb.add_child(lvl_l)
		lvw = lb
	lr.add_child(lvw)
	var xb := _xp_bar(float(S["xp"]), float(Data.xp_need(S["lvl"])))
	xb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lr.add_child(xb)
	lv.add_child(lr)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 4)
	pr.add_child(img("res://assets/icons/power.png", 20))
	var pw := lbl(_short(Data.power()), 14, GOLD, F_BODY, false)
	pw.add_theme_color_override("font_outline_color", Color("#2a1608"))
	pw.add_theme_constant_override("outline_size", 3)
	pr.add_child(pw)
	var pt := lbl("Power", 11, Color("#d9b98a"), F_BODY, false)
	pt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr.add_child(pt)
	lv.add_child(pr)
	ch.add_child(lv)
	card.add_child(ch)
	r1.add_child(card)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r1.add_child(sp)
	var gp := ButtonFx.style(_res_pill("res://assets/icons/gold.png", _short(int(S["gold"])), GOLD, _open_shop, "top_gold"), "coins") as Button
	r1.add_child(gp)
	if last_gold >= 0 and int(S["gold"]) > last_gold:
		ButtonFx.roll_button.call_deferred(gp, last_gold, int(S["gold"]), _short)
	last_gold = int(S["gold"])
	r1.add_child(ButtonFx.style(_res_pill(Store.GEM_ICON, _short(Store.gems()), Color("#ffb3c4"), _open_gems, "top_gems"), "stars", "sparkle"))
	r1.add_child(_res_pill("res://assets/icons/potions.png", "x%d" % int(S["potions"]), Color("#ffb3a8"), _open_shop))
	var bag := _res_pill("res://assets/icons/bag_side.png", "Bag", Color("#fbe9c4"), _open_bag, "top_bag")
	if UiCfg.art("top_bag") == null:
		bag.add_theme_constant_override("icon_max_width", 24)
	ButtonFx.style(bag, "wiggle")
	if Data.S["inv"].size() >= Data.PACKMAX:
		_badge(bag)
	r1.add_child(bag)
	var gear := ButtonFx.style(btn("", v_settings, "alt"), "flip") as Button
	_bare(gear)  # Yahya's gear-and-scroll icon, no panel behind it
	gear.icon = UiCfg.art("top_settings") if UiCfg.art("top_settings") != null else tex("res://assets/icons/menu.png")
	gear.expand_icon = true
	gear.custom_minimum_size = Vector2(44, 44)
	gear.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	gear.tooltip_text = "Settings"
	r1.add_child(gear)
	top.add_child(r1)
	# stage banner: Yahya's crowned parchment plaque, text written on the parchment
	if true:  # Yahya (Dec 15): the lobby's tasks panel shows the stage, no banner
		hud_box.add_child(top)
		return
	var first := _ban_until == 0
	if first:
		_ban_until = Time.get_ticks_msec() + 4000
	var f: Dictionary = S["foe"]
	var ban := Control.new()
	ban.custom_minimum_size = Vector2(320, 84)  # art is 160x42, drawn at 2x
	ban.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ban.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bt := TextureRect.new()
	bt.texture = tex("res://assets/art/ui/stage_banner.png")
	bt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bt.stretch_mode = TextureRect.STRETCH_SCALE
	bt.set_anchors_preset(Control.PRESET_FULL_RECT)
	bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ban.add_child(bt)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.position = Vector2(40, 30)  # the parchment strip: x 40..280, y 32..64
	bv.size = Vector2(240, 34)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t1 := lbl("Stage %d · %s" % [int(S["stage"]), Data.region(S["stage"])["n"]], 15, Color("#4a2410"), F_BODY, false)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(t1)
	var to_boss := 5 - ((int(S["stage"]) - 1) % 5) - 1
	var t2 := lbl("Boss stage!" if f["boss"] else "Boss in %d stage%s" % [to_boss, "" if to_boss == 1 else "s"], 12, Color("#b0201a") if f["boss"] else Color("#7a4a26"), F_BODY, false)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(t2)
	ban.add_child(bv)
	top.add_child(ban)
	hud_box.add_child(top)
	_ban_node = ban
	if first:
		get_tree().create_timer(4.0).timeout.connect(func():
			if is_instance_valid(_ban_node):
				roll_up(_ban_node))

## Roll a parchment up like a page folding away (pivot on its top edge), then free it.
func roll_up(c: Control, dur := 0.45) -> void:
	c.pivot_offset = Vector2(c.size.x / 2.0, c.size.y * 0.3)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(1.04, 0.85), 0.08).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2(0.2, 0.0), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(c, "modulate:a", 0.0, dur * 0.5).set_delay(dur * 0.5)
	tw.tween_callback(c.queue_free)

func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%dK" % int(n / 1000)
	return str(n)

func _pill_icon(icon: String, text: String, col: Color) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#0b0e14cc", "#0b0e14cc", 0, 4))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.add_child(img(icon, 18))
	h.add_child(lbl(text, 15, col, F_BODY, false))
	pc.add_child(h)
	return pc

## Top-bar pills wearing Yahya's Gemini picture (icon + empty plate): [left, right] of the plate.
# blue plate of each level badge as [left, top, right, bottom] fractions of the picture
const LV_PLATE := {"level": [0.36, 0.37, 0.62, 0.61], "level_10": [0.28, 0.33, 0.72, 0.61], "level_100": [0.35, 0.5, 0.64, 0.65]}
# small [x, y] shift (measured in shots) so the pixel-font digits sit in the plate centre
const LV_NUDGE := {"level": [1.6, -1.4], "level_10": [0.6, -0.85], "level_100": [0.0, -0.85]}
const TOP_ART := {"top_gold": [0.28, 0.05], "top_gems": [0.28, 0.07], "top_bag": [0.37, 0.14]}
const TOP_H := 36.0

## The pill may be gone by the next frame (the page was rebuilt): count only if it is still there.
func _count_later(b: Node, text: String, key: String) -> void:
	(func():
		if is_instance_valid(b):
			CountUp.put(b, text, key)).call_deferred()

func _res_pill(icon: String, text: String, col: Color, cb: Callable, art := "") -> Button:
	var b := Button.new()
	b.icon = tex(icon)
	b.expand_icon = false
	b.text = text
	if art == "top_gold" or icon.ends_with("icons/gold.png"):
		_count_later(b, text, "gold")
	elif art == "top_gems" or icon == Store.GEM_ICON:
		_count_later(b, text, "gems")
	b.add_theme_font_override("font", F_BODY)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_constant_override("icon_max_width", 20)
	var st := sb("#3d2412d8", "#c9973c", 2, 8)  # brown with a gold rim (lobby, Dec 15)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.custom_minimum_size = Vector2(0, 40)
	var at: Texture2D = UiCfg.art(art) if art != "" else null
	if at != null:
		var w := TOP_H * at.get_width() / at.get_height()
		var pl: Array = TOP_ART.get(art, [0.3, 0.06])
		UiCfg.art_skin(b, at, w * float(pl[0]), 0, w * float(pl[1]), 2)
		UiCfg.hide_icon(b)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(w, TOP_H)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_outline_color", Color("#1e0f05"))
		b.add_theme_constant_override("outline_size", 4)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(_on_btn.bind(cb))
	return b

## A small red "!" dot in the top-right corner of a control.
func _badge(c: Control, text := "!") -> void:
	# Yahya's Gemini alert badge (Dec 17) replaces the plain red "!" dot
	var at := UiCfg.art("alert") if text == "!" else null
	if at != null:
		var ti := TextureRect.new()
		ti.texture = at
		ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ti.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		ti.size = Vector2(24, 24)
		ti.position = Vector2(-16, -8)
		c.add_child(ti)
		return
	var d := PanelContainer.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("#e0243c")
	ds.border_color = Color.WHITE
	ds.set_border_width_all(2)
	ds.set_corner_radius_all(11)
	ds.content_margin_left = 6
	ds.content_margin_right = 6
	d.add_theme_stylebox_override("panel", ds)
	var l := lbl(text, 12, Color.WHITE, F_HEAD_B, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_child(l)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	d.position = Vector2(-14, -6)
	d.custom_minimum_size = Vector2(22, 22)
	c.add_child(d)

func _side_btn(icon: String, text: String, cb: Callable, badge := false) -> Button:
	var b := Button.new()
	b.icon = tex(icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.text = text
	b.add_theme_font_override("font", F_BODY)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color("#1a1628"))
	b.add_theme_constant_override("outline_size", 4)
	b.custom_minimum_size = Vector2(66, 66)
	ButtonFx.style(b, "wiggle", "bob" if badge else "")
	_bare(b)  # Yahya: every side button is see-through, no panel or border
	b.pressed.connect(_on_btn.bind(cb))
	if badge:
		_badge(b)
	return b

## No panel and no border behind a side button: just the icon and its label.
func _bare(b: Button) -> Button:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	return b

## The old village side buttons are gone (Yahya, Dec 15): the lobby menu holds them.
func render_side() -> void:
	clear(side_l)
	clear(side_r)
	side_l.visible = false
	side_r.visible = false

func _open_shop() -> void:
	sel = ""
	v_shop()

func _open_smith() -> void:
	sel = ""
	# a broken or badly worn weapon opens straight on the Repair tab
	smith_tab = "repair" if Data.dur(Data.S["eq"].get("weapon")) <= 25 else "forge"
	v_smith()

func _smith_alert() -> bool:
	return Data.S != null and Data.dur(Data.S["eq"].get("weapon")) <= 25

func toggle_sound() -> void:
	Data.sound_on = not Data.sound_on
	Data.save_game()
	Sfx.music_toggle()
	render_hud()

func hot(icon: String, num: int, label: String, cb: Callable, disabled := false, skill := false) -> Button:
	var b := Button.new()
	b.icon = tex(icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.text = "%d %s" % [num, label]
	b.add_theme_font_override("font", F_BODY)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", DIM)
	b.custom_minimum_size = Vector2(0, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.disabled = disabled
	var border := "#f2b03a" if skill else "#3a3f4e"
	b.add_theme_color_override("font_color", Color("#cfc6ea"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", sb("#141821", border, 2, 6))
	b.add_theme_stylebox_override("hover", sb("#1c2230", "#a78bfa", 2, 6))
	b.add_theme_stylebox_override("pressed", sb("#0e1118", border, 2, 6))
	b.add_theme_stylebox_override("disabled", sb("#101218", "#2a2e38", 2, 6))
	b.pressed.connect(_tap_ok.bind(cb))
	return b

func render_bottom() -> void:
	clear(bottom)
	# the lobby (render_lobby) has the battle button and the whole menu now
	# battle: the joystick and the action buttons are drawn by battle_pad.gd, nothing down here

## Gold frame and a star on a hotbar move that would finish a combo.
func _combo_mark(b: Button, a: String) -> Button:
	var c: Dictionary = battle.combo_for(a)
	if c.is_empty() or b.disabled:
		return b
	b.text = "★" + b.text.substr(b.text.find(" ") + 1)
	b.tooltip_text = String(c["d"])
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_stylebox_override("normal", sb("#2a2310", "#ffd24a", 3, 6))
	return b

func _tab(icon: String, text: String, cb: Callable, badge := false, big := false) -> Button:
	var b := Button.new()
	b.icon = tex(icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.text = text
	b.add_theme_font_override("font", F_HEAD_B if big else F_BODY)
	b.add_theme_font_size_override("font_size", 14 if big else 12)
	b.add_theme_color_override("font_color", Color.WHITE if big else Color("#f3e3c3"))
	b.add_theme_color_override("font_outline_color", Color("#3a1f0c"))
	b.add_theme_constant_override("outline_size", 4 if big else 3)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.5 if big else 1.0
	b.custom_minimum_size = Vector2(0, 74 if big else 62)
	if big:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#7a4a26")  # Yahya: brown, to match the PVP fort icon
		bs.border_color = Color("#e8c27a")
		bs.set_border_width_all(3)
		bs.set_corner_radius_all(14)
		bs.shadow_color = Color(0.85, 0.55, 0.2, 0.5)
		bs.shadow_size = 10
		bs.set_content_margin_all(6)
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, bs)
	else:
		# Yahya: see-through brown, to sit with the brown PVP tab
		b.add_theme_stylebox_override("normal", sb("#6b4220a0", "#c8955580", 2, 6))
		b.add_theme_stylebox_override("hover", sb("#7a4a26c0", "#e8c27a", 2, 6))
		b.add_theme_stylebox_override("pressed", sb("#4a2c14c8", "#c8955580", 2, 6))
		b.add_theme_stylebox_override("focus", sb("#6b4220a0", "#c8955580", 2, 6))
	b.pressed.connect(_on_btn.bind(cb))
	ButtonFx.style(b, "sink" if big else "pop", "border" if big else "")
	if badge:
		_badge(b)
	return b

func _hfx(fx: String, b: Button) -> Button:
	return ButtonFx.style(b, fx) as Button

func _hotbar() -> HBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#1b2029e6", "#46506a", 2, 6))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	pc.add_child(hb)
	bottom.add_child(pc)
	return hb

func render_duel() -> void:
	clear(duel)
	if view != "battle" or battle.p.is_empty():
		_tick_set([])
		return
	var p: Dictionary = battle.p
	var e: Dictionary = battle.e
	var m := Data.matchup(p["cls"], e["cls"])
	# each side gets the health frame of its class (scripts/class_hud.gd)
	# landscape: each frame keeps a set width at its corner, with room for the
	# pause button between them, instead of stretching over half the screen (Yahya)
	var fw := clampf(vw() * 0.34, 300.0, 420.0) if land() else 0.0
	# Yahya: in landscape the tip line sits under the left health frame, not
	# across the middle of the field
	if tick_box != null:
		tick_box.custom_minimum_size.x = fw
		tip_fw = fw
		tick_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if land() else Control.SIZE_FILL
	var v1 := VBoxContainer.new()
	v1.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if land() else Control.SIZE_EXPAND_FILL
	v1.custom_minimum_size.x = fw
	v1.add_theme_constant_override("separation", 0)
	var h1 = CLASS_HUD.new()
	var f1 := _hud_face(battle.hero_tex)
	h1.setup(String(p["cls"]), f1 if f1 != null else battle.hero_tex, String(p["name"]), int(p["hp"]), int(p["max"]), int(p["en"]), false, false, f1 != null)
	v1.add_child(h1)
	var t1 := "%s%s · [color=%s]%s[/color]" % [Data.CL[p["cls"]]["n"], " · Rallied" if p["buff"] > 0 else "", "#8fe08a" if m["k"] == "good" else ("#ff7a6a" if m["k"] == "bad" else "#b8b0d0"), m["t"]]
	if String(p.get("el", "")) != "":
		t1 += "\nWeapon: %s%s" % [Data.el_bb(p["el"]), "  [color=#8fe08a]Weak spot![/color]" if Data.elem_mult(p["el"], e.get("el", "")) > 1.0 else ""]
	duel.add_child(v1)
	if land():
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		duel.add_child(gap)
	var v2 := VBoxContainer.new()
	v2.size_flags_horizontal = Control.SIZE_SHRINK_END if land() else Control.SIZE_EXPAND_FILL
	v2.custom_minimum_size.x = fw
	v2.add_theme_constant_override("separation", 0)
	var h2 = CLASS_HUD.new()
	var boss: bool = e.get("boss", false)
	var ptex: Texture2D = tex("res://assets/art/boss_%s.png" % e["cls"]) if boss else battle.foe_tex
	var f2: Texture2D = null if boss else _hud_face(ptex)
	h2.setup(String(e["cls"]), f2 if f2 != null else ptex, String(e["name"]), int(e["hp"]), int(e["max"]), int(e["en"]), true, boss, boss or f2 != null)
	v2.add_child(h2)
	duel.add_child(v2)
	# the tips under the frames: the foe's next move first, then the rest in turn
	var tips: Array = []
	if e["hp"] > 0 and not battle.over and not battle.net:   # a real player's next move is unknown
		tips.append("%s next: [color=#f2b03a]%s[/color] · %s" % [String(e["name"]), battle.act_name(e, e["intent"]), battle.intent_tip()])
	tips.append(t1.replace("\n", " · "))
	if String(e.get("el", "")) != "":
		tips.append("%s: %s · weak to %s" % [String(e["name"]), Data.el_bb(e["el"]), Data.el_bb(Data.weak_to(e["el"]))])
	_tick_set(tips)

## The duel tip ticker: one line at a time. Each tip rises in from below as it
## fades in, holds, then lifts away and fades out before the next one rises in.
## A new "next move" line jumps the queue.
var tick_lbl: RichTextLabel
var tick_box: Control
var tip_fw := 300.0   # width of the health frames (render_duel)
var _tips: Array = []
var _tip_i := 0
var _tip_t := 0.0
const TIP_IN := 0.32
const TIP_HOLD := 2.6
const TIP_OUT := 0.26
const TIP_DOWN := 16.0  # gap between the health frames and the tip line (Yahya)
const TIP_X := 0.10     # landscape: the tip starts under the left edge of the portrait (Yahya)...
const TIP_W := 0.66     # ...and is as wide as the bar

func _tick_set(tips: Array) -> void:
	var first_changed := _tips.is_empty() or tips.is_empty() or String(tips[0]) != String(_tips[0])
	_tips = tips
	if first_changed:
		_tip_i = 0
		_tip_t = 0.0
	_tip_i = mini(_tip_i, maxi(0, _tips.size() - 1))
	_tick_show()

func _tick_show() -> void:
	if tick_lbl == null:
		return
	tick_box.visible = view == "battle" and not _tips.is_empty()
	if not tick_box.visible:
		return
	var txt := String(_tips[_tip_i]) if land() else "[center]%s[/center]" % String(_tips[_tip_i])
	if tick_lbl.text != txt:
		tick_lbl.text = txt
	# landscape: small, as wide as the health bar and lined up under it (Yahya)
	tick_lbl.add_theme_font_size_override("normal_font_size", 8 if land() else 12)
	tick_lbl.size = Vector2(tip_fw * TIP_W, 34) if land() else Vector2(tick_box.size.x, 32)
	var y := 0.0
	var a := 1.0
	if _tip_t < TIP_IN:
		var k := _tip_t / TIP_IN
		var e := 1.0 - pow(1.0 - k, 3.0)          # ease out
		y = lerpf(14.0, 0.0, e) + sin(k * PI) * -2.0  # a small overshoot
		a = e
	elif _tip_t > TIP_IN + TIP_HOLD:
		var k2 := clampf((_tip_t - TIP_IN - TIP_HOLD) / TIP_OUT, 0.0, 1.0)
		y = -12.0 * k2 * k2
		a = 1.0 - k2
	tick_lbl.position = Vector2(tip_fw * TIP_X if land() else 0.0, TIP_DOWN + y)
	tick_lbl.modulate.a = a

func _tick_step(delta: float) -> void:
	if tick_lbl == null or _tips.is_empty():
		if tick_box != null:
			tick_box.visible = false
		return
	_tip_t += delta
	if _tip_t > TIP_IN + TIP_HOLD + TIP_OUT:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % _tips.size()
	_tick_show()

## Small outlined text under a class frame.
func _duel_note(bb: String, right := false) -> RichTextLabel:
	var r := rt(("[right]%s[/right]" % bb) if right else bb, 12)
	r.add_theme_color_override("font_outline_color", Color("#0b0e14"))
	r.add_theme_constant_override("outline_size", 5)
	return r

## Yahya (Dec 17): every banner stays 4-5 s so it can be read, and sits where
## nothing is behind it: lobby = the free strip at the top between the profile
## card and the currencies; window open = above (or under) the window; full
## pages (map, Tavern) = the free floor strip at the bottom.
const TOAST_MIN := 3.0
const TOAST_LOBBY_SIDE := 230.0   # profile card on the left, currencies on the right

func toast(text: String, hold := TOAST_MIN) -> void:
	hold = maxf(hold, TOAST_MIN)
	# Yahya's parchment scroll (art 200x34, stored at 2x): rods stay, paper stretches
	var pc := PanelContainer.new()
	var st := StyleBoxTexture.new()
	st.texture = tex("res://assets/art/ui/toast_scroll.png")
	st.texture_margin_left = 26
	st.texture_margin_right = 26
	st.texture_margin_top = 18
	st.texture_margin_bottom = 18
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 23
	st.content_margin_bottom = 23
	pc.add_theme_stylebox_override("panel", st)
	pc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tl := lbl(text, 13, Color("#4a2410"), null, false)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var maxw := _toast_max_w()
	if F_BODY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > maxw:
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size.x = maxw
	pc.add_child(tl)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.z_index = 10  # above the page frame crown (z 1)
	pc.set_meta("toast", true)
	for c in root.get_children():
		if c.has_meta("toast") or c.has_meta("toast_paper"):
			c.visible = false
	root.add_child(pc)
	pc.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(pc):
		return
	_place_toast(pc)
	# wrapped words get their height one frame later: place again, then measure
	await get_tree().process_frame
	if not is_instance_valid(pc):
		return
	_place_toast(pc)
	# Yahya (Dec 27): the banner opens like a scroll and leaves by rolling shut
	_toast_scroll(pc, st, true)
	get_tree().create_timer(hold).timeout.connect(func():
		if is_instance_valid(pc):
			_toast_scroll(pc, st, false))

## The banner's scroll opening (rods part from the middle, then the words show) or
## rolling shut (words go, rods meet, gone). A stand-in paper is drawn while it moves,
## because the banner itself cannot be narrower than its words.
func _toast_scroll(pc: Control, st: StyleBox, opening: bool) -> void:
	var tl: Control = pc.get_child(0) if pc.get_child_count() > 0 else null
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", st)
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.z_index = pc.z_index
	paper.set_meta("toast_paper", true)
	root.add_child(paper)
	# k = how far open (0 shut .. 1 open); measured against the banner as it is now
	var lay := func(k: float):
		if is_instance_valid(paper) and is_instance_valid(pc):
			var w := lerpf(minf(pc.size.x, 64.0), pc.size.x, k)
			paper.size = Vector2(w, pc.size.y)
			paper.position = Vector2(pc.position.x + (pc.size.x - w) * 0.5, pc.position.y)
	pc.self_modulate.a = 0.0
	pc.modulate.a = 1.0
	var tw := create_tween()
	if opening:
		if tl != null:
			tl.modulate.a = 0.0
		lay.call(0.0)
		paper.modulate.a = 0.0
		tw.tween_property(paper, "modulate:a", 1.0, 0.08)
		tw.tween_method(lay, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if tl != null:
			tw.parallel().tween_property(tl, "modulate:a", 1.0, 0.16).set_delay(0.16)
		tw.tween_callback(func():
			if is_instance_valid(pc):
				pc.self_modulate.a = 1.0
			if is_instance_valid(paper):
				paper.queue_free())
	else:
		lay.call(1.0)
		paper.visible = pc.visible
		if tl != null:
			tw.tween_property(tl, "modulate:a", 0.0, 0.10)
		tw.tween_method(lay, 1.0, 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(paper, "modulate:a", 0.0, 0.10)
		tw.tween_callback(func():
			if is_instance_valid(paper):
				paper.queue_free()
			if is_instance_valid(pc):
				pc.queue_free())

func _full_page_open() -> bool:
	return overlay.visible and not win.visible

## The free strip a banner may use: Rect2 (x range + top y), by screen.
## Lobby: between the profile card and the currencies. Map: between the region
## plate and Take the road. Other full pages (Tavern): the floor at the bottom.
func _toast_strip() -> Rect2:
	if _full_page_open():
		if is_instance_valid(map_screen):
			return Rect2(385.0, 6.0, maxf(260.0, vw() - 385.0 - 205.0), 0.0)
		return Rect2(20.0, -1.0, vw() - 40.0, 0.0)   # y -1 = sit on the bottom edge
	if view == "hub" and not overlay.visible:
		return Rect2(205.0, 6.0, maxf(260.0, vw() - 205.0 - 330.0), 0.0)
	return Rect2(50.0, 0.0, vw() - 100.0, 0.0)

## Text width that keeps the scroll inside its free strip.
func _toast_max_w() -> float:
	if page_on:
		return maxf(200.0, vw() - 560.0) - 68.0
	if overlay.visible and not _full_page_open():
		var gut := (vw() - win.get_global_rect().size.x) / 2.0
		if _win_fills_height() and gut >= 170.0:
			return gut - 80.0
	return _toast_strip().size.x - 68.0

func _win_fills_height() -> bool:
	var r := win.get_global_rect()
	return r.position.y < 60.0 and vh() - r.end.y < 60.0

## Wraps a banner's text only as much as its room (w, whole scroll) needs.
func _fit_toast(pc: Control, w: float) -> void:
	if pc.get_child_count() == 0 or not (pc.get_child(0) is Label):
		return
	var tl := pc.get_child(0) as Label
	var need := F_BODY.get_string_size(tl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	if need + 68.0 <= w:
		tl.autowrap_mode = TextServer.AUTOWRAP_OFF
		tl.custom_minimum_size.x = 0.0
	else:
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size.x = maxf(80.0, w - 68.0)
	pc.reset_size()

## Puts a banner where nothing sits behind it (called again when a page opens).
func _place_toast(pc: Control) -> void:
	var h := pc.size.y
	if page_on:
		# a full page (PageShell): the empty middle of its top bar, between the
		# back button + title and the gold/gem pills, so no page content is covered
		_fit_toast(pc, maxf(200.0, vw() - 560.0))
		pc.position.x = (vw() - pc.size.x) / 2.0
		pc.position.y = maxf(2.0, (PageShell.BAR_H - pc.size.y) / 2.0)
		return
	if is_instance_valid(events_pg) or is_instance_valid(wheel_pg) or is_instance_valid(range_pg) or is_instance_valid(pass_pg):
		# the event pages (and the pop-up over them): their one empty place is the top
		# left, between the back button and the title, so no button is ever covered
		# (Yahya, Dec 27). Places are in the pages' 2000 x 1125 stage.
		var k := minf(vw() / 2000.0, vh() / 1125.0)
		var o := (Vector2(vw(), vh()) - Vector2(2000, 1125) * k) * 0.5
		# the Battle Pass writes its title there: its empty place is the sky beside the ribbon
		var at := Vector2(1000, 400) if is_instance_valid(pass_pg) else Vector2(200, 430)
		_fit_toast(pc, at.y * k)
		pc.position.x = o.x + at.x * k + maxf(0.0, (at.y * k - pc.size.x) / 2.0)
		pc.position.y = o.y + 102.0 * k - pc.size.y / 2.0
		return
	if overlay.visible and not _full_page_open():
		var r := win.get_global_rect()
		_fit_toast(pc, vw() - 100.0)
		h = pc.size.y
		pc.position.x = (vw() - pc.size.x) / 2.0
		if r.position.y - 4.0 >= h + 4.0:
			pc.position.y = r.position.y - 4.0 - h
		elif vh() - r.end.y - 4.0 >= h + 4.0:
			pc.position.y = r.end.y + 4.0
		else:
			# a window as tall as the screen: the dark side margin beside it
			_fit_toast(pc, vw() - r.end.x - 8.0)
			h = pc.size.y
			pc.position.x = r.end.x + maxf(4.0, (vw() - r.end.x - pc.size.x) / 2.0)
			pc.position.y = (vh() - h) / 2.0
		return
	var st := _toast_strip()
	_fit_toast(pc, st.size.x)
	h = pc.size.y
	pc.position.x = st.position.x + maxf(0.0, (st.size.x - pc.size.x) / 2.0)
	pc.position.y = vh() - h - 4.0 if st.position.y < 0.0 else st.position.y

## A page opened or closed under a banner that is still up: move it.
func _replace_toasts() -> void:
	await get_tree().process_frame
	for c in root.get_children():
		if c.has_meta("toast") and c.visible and is_instance_valid(c):
			_place_toast(c)

# ================= windows =================
func begin_win(wide := false) -> void:
	add_to = null
	_map_screen_off()
	_arena_win_off()
	_modes_off()
	_arena_off()
	_hero_off()
	_login_off()
	_settings_off()
	_merchant_off()
	_wheel_off()
	_pass_off()
	_range_off()
	_events_off()
	_cmdr_off()
	if panel != "create":
		_cr_pick_bg_off()
	clear(win_box)
	win_x_on = false
	for nm in ["PageBg", "PageFrameTop"]:
		var old_bg := win.get_node_or_null(nm)
		if old_bg != null:
			win.remove_child(old_bg)
			old_bg.queue_free()
	Analytics.screen(panel)
	var on_title := panel in ["title", "help", "create", "confirm", "settings", "hero", "profile", "quests"] and view == "title"
	title_bg.visible = view == "title"
	overlay.color = Color(0.2, 0.21, 0.24, 0.32 if on_title else 0.5)
	win.add_theme_stylebox_override("panel", _brown_win() if panel == "create" else Frames.window())
	win.custom_minimum_size.x = minf(980.0 if wide else 640.0, vw() - 24.0)
	win.custom_minimum_size.y = 0
	_page_shell_apply()
	_arena_bg(panel if panel in ["arena", "competition"] else "")
	overlay.visible = true
	scroll.scroll_vertical = 0
	render_all()
	# a rebuilt window of the same height as the old one is not re-laid out by
	# its parent, and can keep a position from while it was empty: sort again
	_relayout_win.call_deferred()
	_replace_toasts.call_deferred()
	if panel != fx_panel:
		fx_panel = panel
		_win_entrance.call_deferred(panel)

## Yahya: hero creation window = see-through brown with a gold frame (window only, buttons unchanged).
var _brown_sb: StyleBoxFlat
func _brown_win() -> StyleBoxFlat:
	if _brown_sb == null:
		_brown_sb = StyleBoxFlat.new()
		_brown_sb.bg_color = Color("#3d2412a8")
		_brown_sb.border_color = Color("#e0a83a")
		_brown_sb.set_border_width_all(3)
		_brown_sb.set_corner_radius_all(12)
		_brown_sb.set_content_margin_all(22)
		_brown_sb.content_margin_top = 26
		_brown_sb.shadow_color = Color(0.08, 0.04, 0.01, 0.55)
		_brown_sb.shadow_size = 10
		_brown_sb.shadow_offset = Vector2(0, 4)
	return _brown_sb

# ---------- full-screen lobby pages (PageShell, Yahya Dec 16) ----------
## Lobby windows listed in PageShell.PAGES fill the whole screen: their own
## backdrop, a top bar (back, page name, gold and gems) and the window under it.
func _page_shell_apply() -> void:
	if not (view == "hub" and Data.S != null and PageShell.is_page(panel)):
		_page_shell_off()
		return
	page_on = true
	# the lobby's scroll messages stay behind: they would peek out over the top bar
	for t in root.get_children():
		if t.has_meta("toast"):
			t.visible = false
	overlay.material = null
	overlay.color = Color("#140b05")
	var top := PageShell.BAR_H + 4
	win_margin.add_theme_constant_override("margin_top", top)
	win_margin.add_theme_constant_override("margin_left", 8)
	win_margin.add_theme_constant_override("margin_right", 8)
	win_margin.add_theme_constant_override("margin_bottom", 6)
	win.custom_minimum_size = Vector2(vw() - 16.0, vh() - top - 6.0)
	# the backdrop (rebuilt only when the page or its picture changes)
	var bgp := PageShell.bg_of(panel)
	var key := bgp if bgp != "" else "city:" + String(Data.S.get("civ", "arabia"))
	if page_layer == null or String(page_layer.get_meta("key", "")) != key:
		if page_layer != null:
			page_layer.queue_free()
		page_layer = _page_backdrop(bgp)
		page_layer.set_meta("key", key)
		overlay.add_child(page_layer)
		overlay.move_child(page_layer, 0)
	# the top bar is rebuilt each time (gold and gems change)
	if page_bar != null:
		page_bar.queue_free()
	page_bar = _page_top_bar()
	overlay.add_child(page_bar)

func _page_shell_off() -> void:
	if not page_on:
		return
	page_on = false
	overlay.material = overlay_mat
	for s in ["left", "right", "top", "bottom"]:
		win_margin.add_theme_constant_override("margin_" + s, 12)
	win.custom_minimum_size.y = 0
	if page_layer != null:
		page_layer.queue_free()
		page_layer = null
	if page_bar != null:
		page_bar.queue_free()
		page_bar = null

## The page's picture filling the screen; without one, the lobby city darkened.
func _page_backdrop(path: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var own := path != ""
	if not own:
		path = "res://assets/art/civs/city_%s.jpg" % String(Data.S.get("civ", "arabia"))
		if not ResourceLoader.exists(path):
			path = "res://assets/art/civs/city_arabia.jpg"
	var bg := TextureRect.new()
	bg.texture = tex(path)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.045, 0.02, 0.25 if own else 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(shade)
	return c

## Back button on the left, the page name, gold and gems on the right.
func _page_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.name = "PageBar"
	bar.anchor_right = 1.0
	bar.offset_bottom = PageShell.BAR_H
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("#2a1608e0")
	bs.border_color = Color("#c9973c")
	bs.border_width_bottom = 2
	bs.content_margin_left = 6
	bs.content_margin_right = 8
	bs.content_margin_top = 3
	bs.content_margin_bottom = 3
	bs.shadow_color = Color(0.05, 0.02, 0.0, 0.5)
	bs.shadow_size = 6
	bar.add_theme_stylebox_override("panel", bs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	bar.add_child(h)
	var back := Button.new()
	back.name = "PageBack"
	back.icon = tex("res://assets/icons/ui_back.png")
	back.expand_icon = true
	back.custom_minimum_size = Vector2(40, 38)
	back.tooltip_text = "Back"
	var bst := sb("#3d2412", "#c9973c", 2, 8)
	for k in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(k, bst)
	ButtonFx.style(back, "squash")
	back.pressed.connect(_on_btn.bind(_page_back))
	h.add_child(back)
	var t := lbl(PageShell.title_of(panel), 24, Color("#ffe7a8"), F_HEAD_B, false)
	t.add_theme_color_override("font_outline_color", Color("#1e0f05"))
	t.add_theme_constant_override("outline_size", 5)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	var S = Data.S
	h.add_child(_res_pill("res://assets/icons/gold.png", _short(int(S["gold"])), GOLD, _open_shop))
	h.add_child(_res_pill(Store.GEM_ICON, _short(Store.gems()), Color("#ffb3c4"), _open_gems))
	return bar

func _page_back() -> void:
	var f := PageShell.back_of(panel)
	if f != "" and has_method(f):
		call(f)
	else:
		close_win()

func _relayout_win() -> void:
	var vc := win.get_parent() as Control
	var c := vc.get_parent() as Control
	c.reset_size()
	vc.reset_size()
	scroll.queue_sort()

## 20/21: a freshly opened window's buttons pop in one by one (the victory
## screen's rise in). Rebuilding the same window (forging, buying) doesn't replay it.
func _win_entrance(p: String) -> void:
	await get_tree().process_frame
	if panel == p:
		ButtonFx.enter_all(win_box, "rise" if p == "result" else "popin", 0.04)

## Keep the top-right X off a title: the title row ends before the X's corner
## (both sides when the title is centred across the window).
func _x_room(c: Control, both: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var room := 44.0
	if both:
		var l := Control.new()
		l.custom_minimum_size.x = room
		h.add_child(l)
	h.add_child(c)
	var r := Control.new()
	r.custom_minimum_size.x = room
	h.add_child(r)
	return h

## Show the top-right X on this window instead of a "Leave" button.
func _top_x() -> void:
	win_x_on = true

## X button look: Yahya's Gemini plate when it exists (assets/art/ui/btn_x{,_pressed}.png),
## else the gold plate with the red X icon.
func _x_style(b: Button) -> void:
	if ResourceLoader.exists("res://assets/art/ui/btn_x.png"):
		for pair in [["normal", ""], ["hover", ""], ["pressed", "_pressed"]]:
			var st := StyleBoxTexture.new()
			st.texture = load("res://assets/art/ui/btn_x%s.png" % pair[1])
			if pair[0] == "hover":
				st.modulate_color = Color(1.12, 1.08, 1.04)
			b.add_theme_stylebox_override(pair[0], st)
	else:
		var st := _plate("btn_plate_lit", 12, 12)
		st.content_margin_left = 4
		st.content_margin_right = 4
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", _plate("btn_plate_pressed", 12, 12))
		_btn_icon(b, "close", 22)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func close_win() -> void:
	_replace_toasts.call_deferred()
	_tr_pop_close()
	if battle_paused:
		# closed some other way (back key): the duel goes on
		battle_paused = false
		battle.process_mode = Node.PROCESS_MODE_INHERIT
	if panel == "map":
		_view_music()
	_map_screen_off()
	_modes_off()
	_arena_off()
	_hero_off()
	_login_off()
	_settings_off()
	_merchant_off()
	_wheel_off()
	_pass_off()
	_range_off()
	_events_off()
	_arena_bg("")
	_arena_win_off()
	_cmdr_off()
	overlay.visible = false
	_page_shell_off()
	if panel in SOCIAL_PANELS:
		social.closed()
	if view == "title":
		v_title()
		return
	panel = ""
	fx_panel = ""
	sel = ""
	render_all()

func _refresh_panel() -> void:
	match panel:
		"bag": v_bag()
		"smith": v_smith()
		"shop": v_shop()
		"hero": v_hero()
		"armory": v_armory()
		"arm_detail": v_arm_detail()
		"create": v_create()
		"title": v_title()
		"skills": v_skills()
		"arena": v_arena()
		"quests": v_quests()
		"chat": social.v_chat()
		"profile": social.v_edit()
		"player": social.v_player(social.view_id)
		"dm": social.open_dm(social.dm_with)
		"map": v_map()
		"wardrobe": v_wardrobe()
		"style_shop": v_style_shop()
		"treasury": v_treasury()

var add_to: Control = null  # a page column taking add() instead of win_box (Daily page)

func add(c: Control) -> void:
	(add_to if is_instance_valid(add_to) else win_box).add_child(c)

func v_title() -> void:
	panel = "title"
	fx_panel = "title"
	overlay.visible = false
	_cr_pick_bg_off()
	title_bg.pick()
	clear(title_ui)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		m.add_theme_constant_override("margin_" + k, 16)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	title_ui.add_child(m)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	m.add_child(col)
	# top corner: sound and profile
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 10)
	top.add_child(_round_icon("sound_on" if Data.sound_on else "sound_off", _title_sound))
	if Data.S != null:
		top.add_child(_round_icon("profile", _title_profile))
	col.add_child(top)
	var logo := img("res://assets/art/logo.png", 0)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.custom_minimum_size = Vector2(0, minf(minf(175.0, (vw() - 40.0) * 0.44), vh() * 0.3))
	col.add_child(logo)
	# landscape: logo and menu share a column on the calm left side of the
	# picture, so they never cover Baybars on the right
	# (a duel picture has a fighter on each side: a narrower column in the middle, menu low)
	var duel: bool = land() and title_bg.duel()
	var side := minf(420.0, vw() * 0.42) if duel else minf(500.0, vw() * 0.44)
	var tag := lbl("Forge your legend.%sDuel through endless stages." % ("\n" if duel else " "), 15, Color("#fff4e0"))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_outline_color", Color(0.18, 0.08, 0.04, 0.85))
	tag.add_theme_constant_override("outline_size", 5)
	col.add_child(tag)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.12
	col.add_child(gap)
	# the glass menu
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if duel:
		# on the bottom edge, between the version and the gift, so the armor shows
		var low := MarginContainer.new()
		low.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		low.mouse_filter = Control.MOUSE_FILTER_IGNORE
		low.add_theme_constant_override("margin_bottom", 10)
		cc.size_flags_vertical = Control.SIZE_SHRINK_END
		low.add_child(cc)
		title_ui.add_child(low)
	else:
		col.add_child(cc)
	if land():
		for k in ["left", "right"]:
			m.add_theme_constant_override("margin_" + k, int(maxf(16.0, vw() * 0.03)))
		for c: Control in [logo, tag, cc]:
			c.custom_minimum_size.x = side
			c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if duel else Control.SIZE_SHRINK_BEGIN
	var glass := _glass_card(Vector2(side if land() else minf(400.0, vw() - 48.0), 0))
	cc.add_child(glass)
	var box: VBoxContainer = glass.get_meta("box")
	if Data.S != null:
		box.add_child(_big_btn("Continue", "%s · Stage %d" % [Data.S["name"], int(Data.S["stage"])], _continue))
	else:
		box.add_child(_big_btn("Create your hero", "Pick a class and take the road", v_create.bind(0)))
	var g := GridContainer.new()
	g.columns = 3 if land() else 2  # landscape: one row so the menu fits the short screen
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var items := []
	if Data.S != null:
		items.append(["New hero", _ask_new])
	items.append(["How to play", v_help])
	items.append(["Settings", v_settings])
	for it in items:
		var b := btn(String(it[0]), it[1], "gold")
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		g.add_child(b)
	if land():
		g.columns = items.size()  # a new player has two buttons: they fill the row
	if items.size() % 2 == 1 and not land():
		# an odd last button takes the whole row
		var last := g.get_child(g.get_child_count() - 1) as Button
		g.remove_child(last)
		box.add_child(g)
		box.add_child(last)
	else:
		box.add_child(g)
	var gap2 := Control.new()
	gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap2)
	# bottom corners: version and daily gift
	var bot := HBoxContainer.new()
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ver := lbl("v" + String(ProjectSettings.get_setting("application/config/version", "0.1.0")), 13, Color(1, 1, 1, 0.6), null, false)
	ver.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	ver.add_theme_constant_override("outline_size", 4)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver.size_flags_vertical = Control.SIZE_SHRINK_END
	bot.add_child(ver)
	if Data.S != null:
		Meta.refresh_day()
		var gift := _round_icon("gift", _title_gift)
		gift.set_meta("dot", Meta.login_ready())
		bot.add_child(gift)
	col.add_child(bot)
	render_all()
	_title_entrance.call_deferred(glass)
	_title_motion(box, top, bot)

## Title menu motion: the main button breathes and a shine sweeps across it
## with a few sparkles, the other plates catch the light one after another,
## the gold coins sway, and the gift shakes while a reward is waiting.
const SPARKS := [Color("#fff6c8"), Color("#ffd75a"), Color("#ffb52e")]

func _title_motion(box: VBoxContainer, top: Control, bot: Control) -> void:
	var plates: Array = []
	for c in box.get_children():
		if c is GridContainer:
			plates.append_array(c.get_children())
		elif c is Button:
			plates.append(c)
	for i in plates.size():
		var b := plates[i] as Button
		if i == 0:
			ButtonFx.style(b, "stars", "beat")
			_title_loop(b, 3.2, 0.9, func(): _title_gleam(b, true))
		else:
			b.remove_meta("fx_idle")
			ButtonFx.idlers.erase(b)
			b.set_meta("fx", ["stamp", "pop", "ripple"][(i - 1) % 3])
			_title_loop(b, 5.0, 1.8 + 0.6 * i, func(): _title_gleam(b, false))
	var coins: Array = top.get_children() + bot.get_children().filter(func(n): return n is TextureButton)
	for i in coins.size():
		var c := coins[i] as Control
		c.set_meta("fx", "ring" if i == 0 else "jelly")
		_title_sway(c, 0.35 * i)
		if c.get_meta("dot", false):
			_title_loop(c, 2.4, 1.2, func(): ButtonFx.tap(c, "wiggle"))

func _title_gleam(b: Button, sparks: bool) -> void:
	if panel != "title" or not b.is_visible_in_tree():
		return
	ButtonFx.tap(b, "shine")
	if sparks:
		ButtonFx.burst(b, SPARKS, 7, "star")

## Calls cb every `every` seconds (first after `first`) while b lives.
func _title_loop(b: Control, every: float, first: float, cb: Callable) -> void:
	var tw := b.create_tween()
	tw.tween_interval(first)
	tw.tween_callback(cb)
	tw.tween_callback(func():
		var lp := b.create_tween().set_loops()
		lp.tween_interval(every)
		lp.tween_callback(cb))

## A slow sway and float for the round coin buttons.
func _title_sway(c: Control, delay: float) -> void:
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		c.pivot_offset = c.size * 0.5
		var lp := c.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lp.tween_property(c, "rotation", deg_to_rad(5.0), 1.1)
		lp.tween_property(c, "rotation", deg_to_rad(-5.0), 2.2)
		lp.tween_property(c, "rotation", 0.0, 1.1))

func _title_entrance(glass: Variant) -> void:
	if not is_instance_valid(glass):
		return
	var gc := glass as Control
	gc.pivot_offset = gc.size * 0.5
	gc.modulate.a = 0.0
	gc.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(gc, "modulate:a", 1.0, 0.35)
	tw.tween_property(gc, "scale", Vector2.ONE, 0.45)
	ButtonFx.enter_all(gc.get_meta("box"), "popin", 0.05)

## A frosted glass card: the scene behind it is blurred inside rounded corners.
const GLASS_CARD_SHADER := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform vec2 rect_size = vec2(300.0, 200.0);
uniform float radius = 22.0;
uniform vec4 tint : source_color = vec4(0.62, 0.64, 0.68, 0.38);
void fragment() {
	vec2 p = UV * rect_size;
	vec2 q = abs(p - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) - radius;
	float a = clamp(0.5 - d, 0.0, 1.0);
	vec2 px = SCREEN_PIXEL_SIZE * 3.0;
	vec3 c = vec3(0.0);
	float n = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y) * 0.25);
			c += textureLod(scr, SCREEN_UV + vec2(float(x), float(y)) * px, 2.5).rgb * w;
			n += w;
		}
	}
	c /= n;
	COLOR = vec4(mix(c, tint.rgb, tint.a), a);
}
"""

func _glass_card(min_size: Vector2) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = min_size
	var none := StyleBoxEmpty.new()
	card.add_theme_stylebox_override("panel", none)
	var blur := ColorRect.new()
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GLASS_CARD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	blur.material = mat
	blur.resized.connect(func(): mat.set_shader_parameter("rect_size", blur.size))
	card.add_child(blur)
	var mc := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + k, 18)
	card.add_child(mc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	mc.add_child(box)
	var rim := Panel.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(1, 1, 1, 0.04)
	rs.border_color = Color(1, 1, 1, 0.42)
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(22)
	rs.anti_aliasing = true
	rs.shadow_color = Color(0, 0, 0, 0.18)
	rs.shadow_size = 10
	rim.add_theme_stylebox_override("panel", rs)
	card.add_child(rim)
	card.move_child(rim, 0)
	card.set_meta("box", box)
	return card

## The big sky-blue button with a small line under its label.
func _big_btn(title: String, sub: String, cb: Callable) -> Button:
	var b := btn("", cb, "gold")
	b.custom_minimum_size = Vector2(0, 64)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := lbl(title.to_upper(), 20, Color("#3a2306"), F_HEAD_B, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var s := lbl(sub, 14, Color("#6b3d10"), null, false)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.clip_text = true
	v.add_child(s)
	b.add_child(v)
	return b

## A round gold coin button from Yahya's Gemini sheet (sound, profile, gift,
## gear): assets/icons/round_<kind>.png, and round_<kind>_p.png while held.
func _round_icon(kind: String, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.texture_normal = tex("res://assets/icons/round_%s.png" % kind)
	b.texture_pressed = tex("res://assets/icons/round_%s_p.png" % kind)
	b.draw.connect(_draw_dot.bind(b))
	b.pressed.connect(_on_btn.bind(cb))
	return b

## The red "something waiting" dot on a round button.
func _draw_dot(b: Control) -> void:
	if b.get_meta("dot", false):
		b.draw_circle(Vector2(b.size.x - 7, 7), 7.0, Color("#ff3b3b"))
		b.draw_arc(Vector2(b.size.x - 7, 7), 7.0, 0, TAU, 16, Color(1, 1, 1, 0.9), 1.5, true)

func _title_sound() -> void:
	toggle_sound()
	v_title()

func _title_profile() -> void:
	v_hero()

## The gift opens the daily rewards window (login calendar, quests, ad gold)
## over the title; closing it brings the menu back.
func _title_gift() -> void:
	v_quests()

func _help_done(back_to: String) -> void:
	if Data.S != null and view == "hub" and back_to != "title":
		close_win()
	else:
		v_title()

# ================= archery range =================
## The midweek event (Yahya, Dec 27): scripts/archery.gd holds the rules,
## scripts/range_page.gd draws, scripts/b3d/range3d.gd is the targets in the arena.
var range_pg: Control = null
var range_last := {}

func _range_state() -> Dictionary:
	var own: Array = Archery.shooters()
	var who := ""
	for id in own:
		if Char3D.for_commander(id) != "" and (who == "" or id == String(Data.S.get("cmdr", ""))):
			who = id
	if who == "" and not own.is_empty():
		who = own[0]
	var tiers := []
	for t in Archery.TIERS:
		var items := [{"k": "gold", "n": int(t["gold"])}]
		for k in t["mats"]:
			items.append({"k": String(k), "n": int(t["mats"][k])})
		if int(t["whet"]) > 0:
			items.append({"k": "whet", "n": int(t["whet"])})
		if int(t["bp"]) > 0:
			items.append({"k": "bp", "n": int(t["bp"])})
		tiers.append({"n": t["n"], "at": t["at"], "text": Archery.prize_text(t), "items": items})
	var out := {"open": Archery.is_open(), "days": Archery.days_to_open(), "secs": Archery.secs_to_turn(), "civ": String(Data.S.get("civ", "arabia")),
		"shooter": who, "shooter_name": Data.cmdr_name(who) if who != "" else "",
		"tries": Archery.tries_left(), "of": Archery.TRIES, "best": Archery.best(), "why": Archery.why_not(), "tiers": tiers}
	if not range_last.is_empty():
		out["last"] = range_last
	return out

func v_range() -> void:
	if is_instance_valid(range_pg):
		range_pg.refresh(_range_state())
		return
	panel = "range"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/range_page.gd").new()
	pg.st = _range_state()
	pg.pick.connect(_range_pick)
	overlay.add_child(pg)
	range_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _range_off() -> void:
	if is_instance_valid(range_pg):
		range_pg.queue_free()
		win.visible = true
	range_pg = null

func _range_pick(id: String) -> void:
	match id:
		"back": v_events()
		"start": _range_go()

## One try: the 3D arena with the targets, the player's shooter, 60 seconds.
func _range_go() -> void:
	if b3d != null and is_instance_valid(b3d):
		return
	var why := Archery.why_not()
	if why != "":
		toast(why)
		return
	Archery.use_try()
	var who := Archery.model()
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = who
	b3d.foe_id = "attila" if who != "attila" else "saladin"
	b3d.linked = true
	b3d.range_on = true
	b3d.foe_label = ""
	b3d.finished.connect(func(_won: bool):
		if b3d == null or not is_instance_valid(b3d):
			return
		var score := int(b3d.range.score)
		var t := Archery.pay(score)
		range_last = {"score": score, "n": t["n"], "text": Archery.prize_text(t)}
		Sfx.play("prize")
		b3d.close())
	b3d.closed.connect(func():
		b3d = null
		set_view("lobby")
		v_range())
	add_child(b3d)

# ================= lucky wheel =================
## Lucky Wheel (Yahya, Dec 27): scripts/wheel.gd holds the rules, scripts/wheel_page.gd
## draws. Fridays only, one civilization a Friday, everyone spins.
var wheel_pg: Control = null

func _wheel_state() -> Dictionary:
	var h := Wheel.hero()
	return {"open": Wheel.is_open(), "days": Wheel.days_to_open(), "civ": Wheel.civ(),
		"civ_name": String(Data.civ(Wheel.civ()).get("n", Wheel.civ().capitalize())),
		"hero": h, "hero_name": Data.cmdr_name(h) if h != "" else "", "owned": h != "" and Cmdrs.owned(h),
		"wedges": Wheel.wedges(), "odds": Wheel.odds(), "tickets": Wheel.tickets(), "gems": Store.gems(),
		"pay": Wheel.pay_with(), "gem_cost": Wheel.GEM_COST, "dry": int(Data.S.get("wheel", {}).get("dry", 0)), "pity": Wheel.PITY}

func v_wheel() -> void:
	if is_instance_valid(wheel_pg):
		wheel_pg.refresh(_wheel_state())
		return
	panel = "wheel"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/wheel_page.gd").new()
	pg.st = _wheel_state()
	pg.pick.connect(_wheel_pick)
	overlay.add_child(pg)
	wheel_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _wheel_off() -> void:
	if is_instance_valid(wheel_pg):
		wheel_pg.queue_free()
		win.visible = true
	wheel_pg = null

func _wheel_pick(id: String) -> void:
	match id:
		"back": v_events()
		"spin":
			var r := Wheel.spin()
			if r.is_empty():
				return
			Sfx.play("coin")
			wheel_pg.st = _wheel_state()
			wheel_pg.land(int(r["i"]), String(r["text"]), bool(r["grand"]), String(r["key"]), String(r["icon"]), Data.sound_on)
			if bool(r["grand"]):
				Sfx.play("prize")

# ================= battle pass =================
## Battle Pass (Yahya, Dec 29): scripts/battle_pass.gd holds the rules and prizes,
## scripts/pass_page.gd draws. The lobby button shows only while a season runs.
var pass_pg: Control = null

func v_pass() -> void:
	if BattlePass.roll():
		toast("Last season's prizes are in the Mail.", 4.0)
	if not BattlePass.is_open():
		toast("The next season is coming.")
		return
	if is_instance_valid(pass_pg):
		pass_pg.refresh()
		return
	panel = "pass"
	begin_win(false)
	win.visible = false
	pass_pg = load("res://scripts/pass_page.gd").new()
	pass_pg.pick.connect(_pass_pick)
	overlay.add_child(pass_pg)
	Sfx.music("pass")
	# the last week of a masked commander: everybody sees the mask break, once
	var hid := String(BattlePass.season()["hero"])
	if not BattlePass.real(hid).is_empty() and String(Data.S.get("mask_seen", "")) != hid:
		Data.S["mask_seen"] = hid
		Data.save_game()
		_mask_reveal()

func _mask_reveal() -> void:
	var s := BattlePass.season()
	var rv_id := String(s["hero"])
	var r := BattlePass.real(rv_id)
	var rv = load("res://scripts/%s_reveal.gd" % {"mask": "mask", "hair": "oath", "map": "map"}[BattlePass.secret(rv_id)]).new()
	rv.hero = String(s["hero"]).trim_prefix("foe_")
	rv.title = String(r["n"]).to_upper()
	rv.under = String(r["t"])
	rv.clue = "\u201c%s\u201d" % String(s["clues"][7])
	if s.has("hero2"):
		rv.hero2 = String(s["hero2"]).trim_prefix("foe_")
		rv.title2 = String(s["real2"]["n"]).to_upper()
		rv.under2 = String(s["real2"]["t"])
	pass_pg.add_child(rv)

## Season four's Duel of Blades: this land's Bladecaster waits in the arena. A win counts for
## the mission (and the throwers of all eight lands in the last week); nothing is lost by losing.
func _pass_duel(civ: String, of_eight: bool) -> void:
	if b3d != null and is_instance_valid(b3d):
		return
	close_win()
	Sfx.play("war_drums")
	var at := 0
	var land := ""
	for i in BattlePass.BLADES.size():
		if BattlePass.BLADES[i][0] == civ:
			at = i
			land = String(BattlePass.BLADES[i][1]).trim_prefix("the ")
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = _b3d_pair()[0]
	b3d.foe_id = "bc_" + civ
	b3d.linked = true
	b3d.foe_hp_k = 1.25 if of_eight else 1.0 + at * 0.04      # every week a little stronger
	b3d.foe_pow = 1.15 if of_eight else 1.0 + at * 0.025
	b3d.foe_label = ("%s Bladecaster" % land).to_upper()
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.hero_pas = Passives.battle()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	b3d.finished.connect(func(won: bool):
		if won:
			BattlePass.duel_won(civ, of_eight)
		Data.save_game()
		if b3d != null and is_instance_valid(b3d):
			b3d.close())
	b3d.closed.connect(func():
		b3d = null
		set_view("lobby")
		v_pass()
		if is_instance_valid(pass_pg):
			pass_pg.tab = "missions"
			pass_pg.list = "week"
			pass_pg.refresh())
	add_child(b3d)
	Sfx.music("duel")

func _pass_off() -> void:
	if is_instance_valid(pass_pg):
		pass_pg.queue_free()
		win.visible = true
		_view_music()
	pass_pg = null

func _pass_pick(id: String) -> void:
	pass_pg.note = ""
	if id == "back":
		close_win()
		return
	if not BattlePass.is_open():   # the season ended while the page was open
		close_win()
		v_pass()
		return
	var play := ""   # the page's button effect: press, claim or buy
	if id.begins_with("tab:"):
		pass_pg.tab = id.substr(4)
		Sfx.play("plate_click")
	elif id.begins_with("list:"):
		pass_pg.list = id.substr(5)
		Sfx.play("plate_click")
	elif id.begins_with("week:"):
		var w := int(id.substr(5))
		if w < BattlePass.weeks_open():
			pass_pg.week = w
			Sfx.play("plate_click")
		else:
			Sfx.play("warn")
			toast("Week %d opens in %d days." % [w + 1, w * 7 - BattlePass.day()])
	elif id == "clue":
		var open := BattlePass.weeks_open()
		pass_pg.clue = ((pass_pg.clue if pass_pg.clue >= 0 else open - 1) + 1) % open
		Sfx.play("plate_click")
	elif id == "reveal":
		_mask_reveal()
		return
	elif id.begins_with("duel:"):
		var du := id.split(":")
		_pass_duel(du[1], du[2] == "1")
		return
	elif id.begins_with("info:"):
		var f := id.split(":")
		var s := BattlePass.season()
		toast("Level %s: %s" % [f[1], BattlePass.text(BattlePass.prize(int(f[1]), f[2] == "1", s), s)])
	elif id.begins_with("take:"):
		var a := id.split(":")
		var got := BattlePass.take(int(a[1]), a[2] == "1")
		if got != "":
			Sfx.play("coin_toss")
			toast(got)
			play = "claim"
	elif id == "all":
		var n := BattlePass.take_all()
		if n > 0:
			Sfx.play("prize")
			toast("%d prizes taken." % n)
			play = "claim"
	elif id == "buy":
		if BattlePass.buy():
			Sfx.play("prize")
			toast("%s joins you!" % BattlePass.hero_name(BattlePass.season()), 4.0)
			play = "buy"
		else:
			Sfx.play("warn")
			pass_pg.note = "You need %d more gems (Store, Gems)" % (BattlePass.COST - Store.gems())
	elif id == "level":
		if not BattlePass.paid():
			Sfx.play("warn")
			pass_pg.note = "Buy the pass first, then you can buy levels"
		elif BattlePass.buy_level():
			Sfx.play("rank_up")
			play = "press"
		else:
			Sfx.play("warn")
			pass_pg.note = "You need %d more gems (Store, Gems)" % (BattlePass.LEVEL_COST - Store.gems())
	pass_pg.refresh()
	if play != "":
		pass_pg.fx(play, Vector2.INF, 700.0 if play == "buy" else 420.0)
	if id in ["buy", "level", "all"]:
		pass_pg.kick("level" if id == "buy" and BattlePass.paid() else id)

## godot --headless --path . -- --pass-test [shot]
func _pass_test(shots: bool) -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	await get_tree().create_timer(0.5).timeout
	close_win()
	var bad := BattlePass.self_test()
	for b in bad:
		print("PASS-TEST BAD: ", b)
	print("PASS-TEST %s" % ("ok" if bad.is_empty() else "FAILED"))
	if shots and ["season2", "season3", "season4"].any(func(a): return a in OS.get_cmdline_user_args()):
		await _pass_shots2()
	elif shots:
		BattlePass.test_day = 16
		Data.S.erase("pass")
		Data.S["cm"].erase(String(BattlePass.SEASONS[0]["hero"]))
		Data.S["gem_bal"] = 500
		BattlePass.roll()
		BattlePass._st()["pts"] = 1140
		Meta.track("win", 11)
		Meta.track("skill", 22)
		render_lobby()
		await get_tree().create_timer(0.8).timeout
		await _shot("pass_0_lobby", true)
		v_pass()
		await get_tree().create_timer(1.0).timeout
		await _shot("pass_1_prizes", true)
		pass_pg.press("buy")
		await get_tree().create_timer(0.6).timeout
		await _shot("pass_2_no_gems", true)
		Data.S["gem_bal"] = 1200
		pass_pg.press("buy")
		pass_pg.press("take:10:1")
		await get_tree().create_timer(3.0).timeout
		await _shot("pass_3_bought", true)
		pass_pg.press("tab:missions")
		pass_pg.press("week:0")
		await get_tree().create_timer(0.12).timeout
		await _shot("pass_4_missions_fx", true)
		await get_tree().create_timer(3.0).timeout
		await _shot("pass_5_missions", true)
		pass_pg.press("tab:prizes")
		await get_tree().create_timer(0.3).timeout
		pass_pg.press("take:12:1")
		await get_tree().create_timer(0.12).timeout
		await _shot("pass_6_claim_fx", true)
		BattlePass._st()["pts"] = 5870
		pass_pg.refresh()
		await get_tree().create_timer(0.5).timeout
		pass_pg._scroll.scroll_horizontal = 99999
		await get_tree().create_timer(3.0).timeout
		await _shot("pass_7_last", true)
		pass_pg._scroll.scroll_horizontal = 0
		await get_tree().create_timer(0.3).timeout
		await _shot("pass_8_first", true)
		pass_pg.press("all")
		pass_pg.press("back")
		print("PASS-TEST page closed=%s waiting=%d" % [not is_instance_valid(pass_pg) or pass_pg.is_queued_for_deletion(), BattlePass.waiting().size()])
	get_tree().quit(0 if bad.is_empty() else 1)

## ... -- --pass-test shot season2: the masked commander, week three and the last week.
func _pass_shots2() -> void:
	if "looks" in OS.get_cmdline_user_args():   # the pass's won looks and effects in the shop
		for w in ["wsk_north", "wsk_kingsgold", "wfx_aurora"]:
			Store._grant(w)
		Treasury.set_skin(String(Data.S["cls"]), "north")
		_open_treasury()
		for tb in ["weapons", "effects"]:
			_tr_tab(tb)
			await get_tree().create_timer(1.0).timeout
			await _shot("looks_%s" % tb, true)
		_tr_open("wsk_kingsgold")
		await get_tree().create_timer(1.0).timeout
		await _shot("looks_open", true)
		return
	var no := 4 if "season4" in OS.get_cmdline_user_args() else (3 if "season3" in OS.get_cmdline_user_args() else 2)
	BattlePass.test_season = no - 1
	var hid := String(BattlePass.SEASONS[no - 1]["hero"])
	for d in ([57] if "last" in OS.get_cmdline_user_args() else [16, 57]):
		BattlePass.test_day = d
		Data.S.erase("pass")
		Data.S["cm"].erase(hid)
		Data.S["gem_bal"] = 1200
		BattlePass.roll()
		BattlePass._st()["pts"] = 1140 if d == 16 else 4250
		Meta.track("win", 11)
		v_pass()
		if d == 57:
			var rv = pass_pg.get_child(-1)
			for at in {2: [0.9, 3.2, 3.65, 4.0, 4.5, 8.0], 3: [0.9, 2.45, 2.8, 3.2, 4.3, 5.2, 6.0, 8.5],
					4: [0.9, 1.8, 2.4, 2.6, 2.95, 3.3, 3.75, 3.95, 4.1, 4.6, 5.2, 8.5]}[no]:
				while rv.t < at:
					await get_tree().process_frame
				await _shot("%s_%d" % [{2: "mask", 3: "oath", 4: "map"}[no], int(at * 100)], true)
			rv.queue_free()
		await get_tree().create_timer(1.0).timeout
		await _shot("s%d_%d_prizes" % [no, d], true)
		pass_pg.press("tab:missions")
		await get_tree().create_timer(0.6).timeout
		await _shot("s%d_%d_missions" % [no, d], true)
		pass_pg.press("tab:prizes")
		pass_pg.press("buy")
		await get_tree().create_timer(3.0).timeout
		await _shot("s%d_%d_bought" % [no, d], true)
		if no == 4 and d == 57:      # the second commander's card, then the week's duel from its button
			pass_pg._scroll.scroll_horizontal = 30 * pass_pg.STEP
			await get_tree().create_timer(0.5).timeout
			await _shot("s4_57_second", true)
			pass_pg.press("tab:missions")
			pass_pg.press("duel:egypt:1")
			await get_tree().create_timer(9.0).timeout
			await _shot("s4_57_duel", true)
			b3d.finished.emit(true)
			await get_tree().create_timer(1.5).timeout
			await _shot("s4_57_duel_won", true)
		pass_pg.press("back")
		await get_tree().create_timer(0.4).timeout
		v_commanders()
		cmdr_screen.sel = hid
		cmdr_screen.refresh()
		await get_tree().create_timer(0.8).timeout
		await _shot("s%d_%d_commander" % [no, d], true)
		close_win()
		await get_tree().create_timer(0.3).timeout

# ================= settings =================
## Settings (Yahya's page, Dec 27): scripts/settings_page.gd, four panels on one
## screen. The old window stays below as _v_settings_old.
var settings_pg: Control = null
const SETTINGS_CREDIT := "Sword trail VFX by Rigmatik, rigmatik.com (CC BY 4.0)"

func _settings_state() -> Dictionary:
	return {"sound": Data.sound_on, "vib": Data.vib_on, "stats": Data.stats_on, "lite": Data.fx_lite_on(),
		"swap": bool(Data.ctrl.get("swap", false)), "email": Social.account_email(),
		"hero": Data.S != null, "paused": battle_paused or view != "hub",
		"version": "v" + String(ProjectSettings.get_setting("application/config/version", "0.1.0")),
		"credit": SETTINGS_CREDIT}

func v_settings() -> void:
	if is_instance_valid(settings_pg):
		settings_pg.refresh(_settings_state())
		return
	panel = "settings"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/settings_page.gd").new()
	pg.civ = String(Data.S.get("civ", "arabia"))
	pg.st = _settings_state()
	pg.pick.connect(_settings_pick)
	overlay.add_child(pg)
	settings_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _settings_off() -> void:
	if is_instance_valid(settings_pg):
		settings_pg.queue_free()
		win.visible = true
	settings_pg = null

func _settings_pick(id: String) -> void:
	match id:
		"back": _settings_done()
		"sound": _settings_sound()
		"vib": _settings_vib()
		"stats": _settings_stats()
		"lite": _settings_lite()
		"swap": _swap_ctrl()
		"move": v_ctrl_edit()
		"reset": _reset_ctrl()
		"stickers": v_stickers()
		"help": v_help()
		"newhero": _ask_new()
		"terms": OS.shell_open(LOGIN_TERMS)
		"privacy": OS.shell_open(LOGIN_PRIVACY)
		"google": toast("Google sign-in opens soon.")
		"apple": toast("Apple sign-in opens soon.")
		"crown": v_login()
		"signout": _acct_ask_out()
		"delete": _acct_ask_delete()

func _v_settings_old() -> void:
	panel = "settings"
	begin_win(false)
	add(head("Settings"))
	var r0 := row()
	_set_btn(r0, "sound", "Sound: " + ("On" if Data.sound_on else "Off"), _settings_sound, "alt")
	_set_btn(r0, "vib", "Vibration: " + ("On" if Data.vib_on else "Off"), _settings_vib, "alt")
	add(r0)
	var rs := row()
	_set_btn(rs, "stats", "Usage stats: " + ("On" if Data.stats_on else "Off"), _settings_stats, "alt")
	if Data.S != null:
		# the four Arena stickers the player chose
		rs.add_child(btn("Edit stickers", v_stickers, "alt"))
	add(rs)
	if not battle_paused:
		add(head("Account", 16))
		add(lbl(_acct_line(), 15, DIM))
		var ra := row()
		ra.add_child(btn("Account", v_account, "alt"))
		add(ra)
	add(head("Battle controls", 16))
	var sw := bool(Data.ctrl.get("swap", false))
	add(lbl("Joystick on the %s, attack buttons on the %s." % (["right", "left"] if sw else ["left", "right"]), 15, DIM))
	if not (Data.ctrl.get("pos", {}) as Dictionary).is_empty():
		add(lbl("You have moved some buttons.", 14, DIM))
	var r1 := row()
	_set_btn(r1, "swap", "Swap left and right", _swap_ctrl)
	_set_btn(r1, "move", "Move buttons", v_ctrl_edit, "alt")
	_set_btn(r1, "reset", "Reset layout", _reset_ctrl, "alt")
	add(r1)
	if Data.S != null and view == "hub" and not battle_paused:
		# the title is gone for returning players: its extras live here now
		add(head("Game", 16))
		var rg := row()
		var hp := btn("How to play", v_help, "alt")
		_set_icon(hp, "help")
		rg.add_child(hp)
		var nh := btn("New hero", _ask_new, "alt")
		_set_icon(nh, "newhero")
		rg.add_child(nh)
		add(rg)
	# the sword trail pack's licence (CC BY 4.0) asks for this line
	add(lbl("Sword trail VFX by Rigmatik, rigmatik.com (CC BY 4.0)", 11, DIM))
	var r2 := row()
	var dn := btn(UiCfg.text("settings", "done", "Done"), _settings_done)
	_set_icon(dn, "done")
	r2.add_child(UiCfg.apply(dn, "settings", "done", false))
	add(r2)

## Settings > Edit stickers: the four the sticker button offers in the Arena.
## Tap a place, then tap the sticker that goes there.
var sticker_slot := 0
const B3D_SCRIPT := preload("res://scripts/b3d/battle3d.gd")

## Stickers won in events + those his level opened.
func _stickers_own() -> Array:
	return Data.S.get("stickers_own", []) + B3D_SCRIPT.level_stickers(int(Data.S["lvl"]))

func _stickers() -> Array:
	return B3D_SCRIPT.clean_stickers(Data.S.get("stickers", []), _stickers_own())

func v_stickers() -> void:
	panel = "stickers"
	begin_win(false)
	add(head("Edit stickers"))
	add(lbl("Your four Arena stickers. Tap a place, then the sticker you want there.", 15, DIM))
	var mine := _stickers()
	var top := row()
	top.alignment = FlowContainer.ALIGNMENT_CENTER
	for i in mine.size():
		var sv: StickerView = StickerView.new().setup(mine[i], 92.0)
		sv.picked = i == sticker_slot
		sv.mark = str(i + 1)
		sv.tapped.connect(func():
			sticker_slot = i
			Sfx.play("drop")
			v_stickers())
		top.add_child(sv)
	add(top)
	add(head("Your collection", 16))
	var all := row()
	all.alignment = FlowContainer.ALIGNMENT_CENTER
	var have: Array = B3D_SCRIPT.sticker_keys(_stickers_own())
	var locked := 0
	var by_level := 0
	for k in B3D_SCRIPT.sticker_keys():
		var cv: StickerView = StickerView.new().setup(k, 72.0 if B3D_SCRIPT.sticker_keys().size() <= 14 else 58.0)
		var at: int = mine.find(k)
		if at >= 0:
			cv.mark = str(at + 1)
		if have.has(k):
			cv.tapped.connect(_sticker_put.bind(k))
		elif B3D_SCRIPT.sticker_level(k) > 0:
			# opens with the player's level: dark, with the level on it
			var need := B3D_SCRIPT.sticker_level(k)
			cv.lock = "LV %d" % need
			cv.tapped.connect(func(): toast("This sticker opens at level %d" % need))
			by_level += 1
		else:
			# an event or Battle Pass sticker not won yet: shown dark, cannot be placed
			cv.modulate = Color(0.25, 0.25, 0.28, 0.8)
			locked += 1
		all.add_child(cv)
	add(all)
	var how := []
	if by_level > 0:
		how.append("Stickers with a level open when you reach it.")
	if locked > 0:
		how.append("The other dark ones are won in the weekend events or the Battle Pass." if by_level > 0 else "Dark stickers are won in the weekend events or the Battle Pass.")
	if not how.is_empty():
		add(lbl(" ".join(how), 13, DIM))
	var rd := row()
	rd.add_child(btn("Done", v_settings))
	add(rd)

## Put a sticker in the chosen place; one already in use swaps places.
func _sticker_put(k: String) -> void:
	var mine := _stickers()
	var at: int = mine.find(k)
	if at >= 0:
		mine[at] = mine[sticker_slot]
	mine[sticker_slot] = k
	Data.S["stickers"] = mine
	Data.save_game()
	Sfx.play("drop")
	sticker_slot = (sticker_slot + 1) % mine.size()
	v_stickers()

## One Settings button with Yahya's changes from the Rig Editor's Buttons page.
func _set_btn(r: Control, key: String, text: String, cb: Callable, kind := "red") -> void:
	if UiCfg.hidden("settings", key):
		return
	var b := btn(UiCfg.text("settings", key, text), cb, kind)
	_set_icon(b, key)
	r.add_child(UiCfg.apply(b, "settings", key, false))

## Settings buttons show what they are with an icon beside the word (Yahya, Dec 17);
## On/Off switches are in colour while On, grey while Off. Pictures: assets/art/buttons/set_<key>.png.
const SET_ICON_FALLBACK := {"sound": "res://assets/icons/round_sound_on.png"}
var _grey_cache := {}

func _set_icon(b: Button, key: String) -> void:
	var t: Texture2D = UiCfg.art("set_" + key)
	if t == null and SET_ICON_FALLBACK.has(key):
		t = tex(SET_ICON_FALLBACK[key])
	if t == null:
		return
	var on: bool = {"sound": Data.sound_on, "vib": Data.vib_on, "stats": Data.stats_on}.get(key, true)
	b.icon = _small_tex(t if on else _grey_tex(t), 28, 40)
	b.expand_icon = false
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", 40)
	b.add_theme_constant_override("h_separation", 6)

## A picture shrunk smoothly to fit `wmax` x `px` (the button keeps room for it).
func _small_tex(t: Texture2D, px: int, wmax := 0) -> Texture2D:
	var k := [t, px, wmax]
	if not _grey_cache.has(k):
		var im := t.get_image()
		im.decompress()
		var sc := float(px) / im.get_height()
		if wmax > 0:
			sc = minf(sc, float(wmax) / im.get_width())
		if sc < 1.0:
			im.resize(maxi(1, roundi(im.get_width() * sc)), maxi(1, roundi(im.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
		_grey_cache[k] = ImageTexture.create_from_image(im)
	return _grey_cache[k]

## A grey copy of a picture (kept, so it is made once).
func _grey_tex(t: Texture2D) -> Texture2D:
	if not _grey_cache.has(t):
		var im := t.get_image()
		im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				var v := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
				v = 0.25 + v * 0.55
				im.set_pixel(x, y, Color(v, v, v, c.a))
		_grey_cache[t] = ImageTexture.create_from_image(im)
	return _grey_cache[t]

func _settings_sound() -> void:
	toggle_sound()
	v_settings()

## Light effects (fewer shapes in the 3D battle effects): the game turns them on by itself
## on a slow phone; from the first tap here the player's own choice stands.
func _settings_lite() -> void:
	Data.fx_lite = 0 if Data.fx_lite_on() else 1
	Data.save_game()
	Bits3D.lite = Data.fx_lite_on()
	v_settings()

func _settings_vib() -> void:
	Data.vib_on = not Data.vib_on
	Data.save_game()
	Data.buzz(60, 1.0)
	v_settings()

## Anonymous usage stats (Firebase Analytics): which stages and screens
## players reach. No names or chat.
func _settings_stats() -> void:
	Data.stats_on = not Data.stats_on
	Data.save_game()
	Analytics.set_enabled(Data.stats_on)
	v_settings()

func _swap_ctrl() -> void:
	Data.ctrl["swap"] = not bool(Data.ctrl.get("swap", false))
	Data.save_game()
	if panel != "ctrl":
		v_settings()

func _reset_ctrl() -> void:
	Data.ctrl = {"swap": false, "pos": {}}
	Data.save_game()
	toast("Battle controls reset.")
	if panel != "ctrl":
		v_settings()

func _settings_done() -> void:
	if battle_paused:
		v_pause()
		return
	if Data.S != null and view == "hub":
		close_win()
	else:
		v_title()

## Full-screen layout editor: drag the joystick and buttons where your thumbs like them.
func v_ctrl_edit() -> void:
	panel = "ctrl"
	overlay.visible = false
	if ctrl_layer != null:
		ctrl_layer.queue_free()
	ctrl_layer = CanvasLayer.new()
	ctrl_layer.layer = 30
	add_child(ctrl_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.07, 0.05, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl_layer.add_child(bg)
	# where the fighters walk, so you can see what the buttons cover
	var ground := ColorRect.new()
	ground.color = Color(0.36, 0.25, 0.15, 0.6)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.anchor_top = 0.62
	ground.offset_top = 0
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl_layer.add_child(ground)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for k in ["left", "right", "top"]:
		m.add_theme_constant_override("margin_" + k, 14)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(head("Move buttons", 20))
	v.add_child(lbl("Drag the joystick or any button to a new spot. Changes are saved at once.", 15, DIM))
	var r := row()
	r.add_child(btn("Swap left and right", _swap_ctrl, "alt"))
	r.add_child(btn("Reset", _reset_ctrl, "alt"))
	r.add_child(btn("Done", _ctrl_done))
	v.add_child(r)
	m.add_child(v)
	ctrl_layer.add_child(m)
	ctrl_pad = load("res://scripts/battle_pad.gd").new()
	ctrl_pad.set("editing", true)
	ctrl_layer.add_child(ctrl_pad)

func _ctrl_done() -> void:
	if ctrl_layer != null:
		ctrl_layer.queue_free()
		ctrl_layer = null
		ctrl_pad = null
	Data.save_game()
	v_settings()

## The battle menu button (top centre): pause the duel and offer Resume,
## Settings or Retreat.
var battle_paused := false
func _retreat() -> void:
	if battle.over:
		return
	if battle.net:
		v_pause_online()
		return
	if battle.busy:
		return
	battle_paused = true
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	v_pause()

func v_pause() -> void:
	panel = "pause"
	begin_win(false)
	add(head("Paused"))
	# one wide button per line, so every label sits well inside its plate
	for it in [["Resume", _resume_battle, "red"], ["Settings", v_settings, "alt"], ["Retreat", _retreat_now, "alt"]]:
		var b := btn(String(it[0]), it[1], String(it[2]))
		b.custom_minimum_size = Vector2(minf(260.0, vw() - 90.0), 50.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add(b)

## An online duel can't be paused: the other player is still fighting.
func v_pause_online() -> void:
	panel = "pause"
	begin_win(false)
	add(head("Online duel"))
	add(lbl("The duel goes on while this is open. Giving up counts as a loss.", 14, DIM))
	for it in [["Back to the duel", close_win, "red"], ["Give up", _give_up_online, "alt"]]:
		var b := btn(String(it[0]), it[1], String(it[2]))
		b.custom_minimum_size = Vector2(minf(260.0, vw() - 90.0), 50.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add(b)

func _give_up_online() -> void:
	close_win()
	Online.forfeit()

func _resume_battle() -> void:
	battle_paused = false
	battle.process_mode = Node.PROCESS_MODE_INHERIT
	close_win()

func _retreat_now() -> void:
	battle_paused = false
	battle.process_mode = Node.PROCESS_MODE_INHERIT
	close_win()
	to_village()

func _continue() -> void:
	if Data.S["loot"] != null:
		result = {"win": true, "n": int(Data.S["stage"]) - 1, "gold": 0, "xp": 0, "lv": 0}
		set_view("hub")
		v_result()
	else:
		to_village()
	if _ban_until == 0 or Time.get_ticks_msec() < _ban_until:
		toast("Welcome back, %s!" % Data.S["name"], 4.0)

func _ask_new() -> void:
	panel = "confirm"
	begin_win(false)
	add(head("Start over?"))
	add(lbl("This replaces %s and all progress." % Data.S["name"], 16, DIM))
	var r := row()
	r.add_child(btn("Yes, start over", _new_confirmed))
	r.add_child(btn("Cancel", v_settings if view == "hub" else v_title, "alt"))
	add(r)

const HELP_MORE := "[color=#ffffff]Gear sets.[/color] Items marked with a set name give a bonus when you wear 2 or 4 pieces of the same set.\n\n[color=#ffffff]Second class.[/color] At level 30 pick a second class in the Hero window to gain its skill.\n\n[color=#ffffff]Rebirth.[/color] After stage 100 you can be reborn: back to stage 1 with permanent crowns that boost every stat.\n\n[color=#ffffff]Combos.[/color] Some move orders, a few seconds apart at most, unleash a special blow, and the button glows gold when one is ready: Guard then Heavy (Riposte), Guard then Skill (Focus), Heavy then Strike (Follow-up), Strike, Strike, Heavy (Whirlwind).\n\n[color=#ffffff]Elements.[/color] Fire beats Ice, Ice beats Lightning, Lightning beats Fire. Foes show their element and weakness before the fight; a weapon of the right element deals 35% more. The Blacksmith can imbue weapons.\n\n[color=#ffffff]Weapon wear.[/color] Your weapon loses a little durability in every duel (more when you lose or fight a boss). At 0 it breaks and deals half damage until the Blacksmith repairs it with gold and materials: stone, wood, iron and silver, which drop from duels and bosses. Rarer weapons need rarer materials. Spare gear can be smelted into materials in the Smelt tab. A whetstone from the Merchant (bosses drop some too) sharpens a weapon anywhere for +25 durability: use it from the bag or the Repair tab."

func v_help() -> void:
	var back_to := panel
	panel = "help"
	begin_win(false)
	add(head("How to play"))
	add(box("[color=#ffffff]Lobby.[/color] Every place is one tap away in the gold menu on the right. The [color=#f2b03a]Smith[/color] forges your gear stronger. The [color=#f2b03a]Shop[/color] buys loot and sells potions. The [color=#f2b03a]Map[/color] shows your next foe, and [color=#f2b03a]BATTLE[/color] starts the duel. Today's tasks are on the left.\n\n[color=#ffffff]Battles.[/color] Battles are live. Move with the joystick (or WASD and the arrow keys) and fight with the round buttons, one thumb each. In Settings you can swap them left and right, or drag every button to the spot you like. Before every attack the foe [color=#ff6a5a]winds up[/color]: step away, or Guard. Strike gives +1 energy when it lands. Heavy Blow costs 2 for 190%. Guard takes 40% damage for a moment and a blocked hit gives +2 energy. Your skill costs 4. A Potion heals 40%. Each button has a short cooldown. Keys 1 to 5 and 7 work too, 6 retreats.\n\n[color=#ffffff]Class circle.[/color] Spears beat Knights, Knights beat Shooters, Shooters beat Infantry, Infantry beat Armored, Armored beat Spears. The winner deals 30% more damage.\n\n[color=#ffffff]Loot.[/color] Every win offers three items. Weapons show DPS: average damage times attack speed, which adds to your Attack. Rarer items carry more bonus stats. Every 5th stage is a boss."))
	var r := row()
	add(box(HELP_MORE))
	r.add_child(btn("Got it", _help_done.bind(back_to)))
	if Data.S != null and view == "hub" and back_to != "title":
		r.add_child(btn("Replay lessons", _replay_lessons, "alt"))
	add(r)

const CR_STEPS := ["Name", "Civilization", "Commander"]   # "Weapon" is out with Data.OLD_ARMS
## step medallion art per page (Civilization/Commander reuse look/class until Yahya's icons)
const CR_ICONS := {"Name": "name", "Civilization": "look", "Commander": "class", "Weapon": "weapon"}

## Account creation, one page per step: account name, civilization, commander, weapon.
func v_create(step := -1) -> void:
	if step >= 0:
		cr_step = step
	cr_step = clampi(cr_step, 0, CR_STEPS.size() - 1)
	panel = "create"
	cr_note = ""
	begin_win(true)
	# Yahya, Dec 18: civilization and commander are picked on full-screen pages of tall
	# arched cards over the civ's own background (his Genshin-style reference)
	if land() and cr_step in [1, 2]:
		_cr_pick_page()
		return
	_cr_pick_bg_off()
	_cr_title("Raise your banner")
	_cr_steps_bar()
	match cr_step:
		0: _cr_name()
		1: _cr_civ()
		2: _cr_cmdr()
		3: _cr_weapon()
	var r := row()
	if land():
		# Yahya, Dec 17: every page fits the screen; the buttons sit on one footer row
		r = HFlowContainer.new()
		r.add_theme_constant_override("h_separation", 8)
		r.alignment = FlowContainer.ALIGNMENT_BEGIN
	if cr_step == 0:
		r.add_child(_cr_btn("Next: " + String(CR_STEPS[1]), _cr_name_next))
	elif cr_step < CR_STEPS.size() - 1:
		r.add_child(_cr_btn("Next: " + String(CR_STEPS[cr_step + 1]), v_create.bind(cr_step + 1)))
	else:
		r.add_child(_cr_btn("Begin the journey", _start_game))
	var back0: Callable = v_settings if view == "hub" else v_title  # "New hero" from the lobby goes back there
	r.add_child(_cr_btn("Back", back0 if cr_step == 0 else v_create.bind(cr_step - 1)))
	if land() and cr_note != "":
		var nt := lbl(cr_note, 13, DIM, null, false)
		nt.custom_minimum_size = Vector2(0, 46)
		nt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(nt)
	add(r)

## Inner width of the creation window (its frame has 22 px margins).
func _cr_inner_w() -> float:
	return win.custom_minimum_size.x - 44.0

## Yahya's crowned red ribbon (Gemini art, assets/art/ui/title_ribbon.png) under the window title.
## Yahya, Dec 17: the ribbon is sized to the page (it was small on a wide page) and the
## words always sit on its red band (they ran past it).
func _cr_title(text: String) -> void:
	var rtex := tex("res://assets/art/ui/title_ribbon.png")
	var aspect := 600.0 / 217.0
	if rtex != null:
		aspect = float(rtex.get_width()) / float(rtex.get_height())
	var inner := _cr_inner_w()
	var w := clampf(inner * (0.34 if land() else 0.9), 260.0, 440.0)
	var h := w / aspect
	var st := Control.new()
	st.custom_minimum_size = Vector2(0, h)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rb := TextureRect.new()
	rb.texture = rtex
	rb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_child(rb)
	rb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# the red band of the art: about 66% of its width, 34% of its height, centred at 52%
	var band := Vector2(w * 0.66, h * 0.34)
	var word := text.to_upper()
	var font: Font = F_HEAD_S
	var fs := 20
	for opt in [[F_HEAD_B, 60], [F_HEAD_B, 45], [F_HEAD_B, 30], [F_HEAD_S, 20]]:
		var f: Font = opt[0]
		if f == null:
			continue
		var sz: Vector2 = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(opt[1]))
		if sz.x <= band.x and sz.y * 0.75 <= band.y:
			font = f
			fs = int(opt[1])
			break
	var t := lbl(word, fs, Color("#fff1c8"), font, false)
	t.set_meta("hs", true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", Color("#4a1206"))
	t.add_theme_constant_override("outline_size", 6)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_top = h * 0.04
	add(st)

## Yahya: creation buttons use his gold plate (same as the title menu) with its shine.
func _cr_btn(text: String, cb: Callable) -> Button:
	var b := btn(text, cb, "gold")
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.custom_minimum_size = Vector2(maxf(124.0, 30.0 + 11.0 * text.length()), 46)
	return b

## Step bar: one medallion per page (Yahya's Gemini icons), current one gold and lit,
## finished ones ticked green, later ones dimmed.
func _cr_steps_bar() -> void:
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 6)
	for i in CR_STEPS.size():
		if i > 0:
			var ln := ColorRect.new()
			ln.color = Color("#8fe08a") if i <= cr_step else Color("#4a5064")
			ln.custom_minimum_size = Vector2(14, 2)
			ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_child(ln)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := img("res://assets/icons/step_%s.png" % String(CR_ICONS[CR_STEPS[i]]), (42 if land() else 80) if i == cr_step else (26 if land() else 40))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if i > cr_step:
			ic.modulate = Color(0.55, 0.55, 0.6, 0.85)
		col.add_child(ic)
		var tc := GOLD if i == cr_step else (Color("#8fe08a") if i < cr_step else Color("#7d8396"))
		var t := lbl(("\u2713 " if i < cr_step else "") + String(CR_STEPS[i]).to_upper(), 12 if land() else 13, tc, null, false)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
		col.size_flags_vertical = Control.SIZE_SHRINK_END
		bar.add_child(col)
	add(bar)
	if not land():
		add(lbl("Step %d of %d" % [cr_step + 1, CR_STEPS.size()], 13, DIM))

## Leaving the name step (Yahya, Dec 26): the name is letters and numbers only and
## the server gives it to one player. An empty box gets a free name picked for it.
var _cr_name_busy := false
func _free_name() -> String:
	return Data.pick(Data.NAMES) + str(100 + randi() % 900)

func _cr_name_next() -> void:
	if _cr_name_busy:
		return
	var picked := draft_name.strip_edges() == ""
	if picked:
		draft_name = _free_name()
	var nm := draft_name.strip_edges()
	_cr_name_busy = true
	Social.claim_name(nm, func(err: String):
		_cr_name_busy = false
		if panel != "create" or cr_step != 0:
			return
		if err == "":
			v_create(1)
		elif picked and err == Social.NAME_TAKEN:
			draft_name = ""
			_cr_name_next()
		else:
			toast(err))

func _cr_name() -> void:
	add(lbl("Choose your account name", 16, GOLD))
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 8)
	var le := LineEdit.new()
	le.text = draft_name
	le.max_length = 16
	le.placeholder_text = "Account name"
	le.custom_minimum_size = Vector2(0, 46)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# letters and numbers only: anything else is dropped as it is typed
	le.text_changed.connect(func(tx: String):
		var ok := Social.clean_name(tx)
		if ok != tx:
			var at := le.caret_column - (tx.length() - ok.length())
			le.text = ok
			le.caret_column = maxi(0, at)
		draft_name = ok)
	le.text_submitted.connect(func(_tx): _cr_name_next())
	nr.add_child(le)
	nr.add_child(_cr_btn("Random", _random_name.bind(le)))
	add(nr)
	var nn := "Letters and numbers only. One player per name. Leave it empty and the banners will pick one."
	if land():
		cr_note = nn
	else:
		add(lbl(nn, 13, DIM))

## Civilization page (Yahya's Gemini mockup): commander on the left, the civilization's
## card on the right (crest, name, city picture), the seven crests in a row below.
func _cr_civ() -> void:
	var c: Dictionary = Data.civ(draft_civ)
	var own := Data.commanders(draft_civ).filter(func(m): return m["id"] != "")
	# the crests on a ledge: the chosen one bigger and lit
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10 if land() else 2)
	var big := 44.0 if land() else 46.0
	for cv in Data.CIVS:
		var on: bool = cv["id"] == draft_civ
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_vertical = Control.SIZE_SHRINK_END
		var tb := TextureButton.new()
		tb.texture_normal = tex("res://assets/art/civs/crest_%s%s.png" % [cv["id"], "_on" if on else ""])
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sz := big * (1.2 if on else 0.9)
		tb.custom_minimum_size = Vector2(sz, sz * 1.15)
		tb.pressed.connect(_tap_ok.bind(_pick_civ.bind(String(cv["id"]))))
		col.add_child(tb)
		var t := lbl(String(cv["n"]).to_upper(), 10 if land() else 9, GOLD if on else Color("#d8c9a4"), F_HEAD_B, false)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
		row.add_child(col)
	add(row)
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	var fig := _cmdr_figure(own[0] if not own.is_empty() else Data.commanders(draft_civ)[0], Vector2(100, 112) if land() else Vector2(130, 170))
	side.add_child(fig)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(img("res://assets/art/civs/crest_%s.png" % draft_civ, 46))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(lbl(String(c["n"]).to_upper(), 24, GOLD, F_HEAD_B, false))
	tv.add_child(lbl(("Commanders: %d" % own.size()) if not own.is_empty() else "Commanders: coming soon", 13, Color("#d8c9a4"), null, false))
	top.add_child(tv)
	v.add_child(top)
	var city := "res://assets/art/civs/city_%s.jpg" % draft_civ
	if ResourceLoader.exists(city):
		var ci := TextureRect.new()
		ci.texture = tex(city)
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ci.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ci.custom_minimum_size = Vector2(0, 52 if land() else 120)
		ci.clip_contents = true
		var fr := PanelContainer.new()
		fr.add_theme_stylebox_override("panel", sb("#00000000", "#c99a3a", 2, 2))
		fr.add_child(ci)
		v.add_child(fr)
	if land():
		cr_note = String(c["d"])
	else:
		v.add_child(lbl(String(c["d"]), 13, Color("#f3e6c4")))
	side.add_child(pc)
	add(side)

# ---------------- pick pages: tall arched cards (Yahya, Dec 18) ----------------
# Art (Yahya's Gemini, prompts in crown96-create-pages/PICK_PAGES_PROMPTS.md), each optional:
#   assets/art/civs/pickbg_<civ>.png|jpg  page background (else the civ's city card)
#   assets/art/civs/card_<civ>.png        tall civ card picture (else the city card)
#   assets/art/display/<id>_card.png      tall commander card picture (else the figure)
#   assets/art/ui/pick_card_frame(_on).png, pick_title.png, pick_next.png, pick_back.png,
#   star_on.png / star_off.png            frame, title plaque, buttons, stars
const PICK_DIR := "res://assets/art/ui/"
## the card's picture window and name plate, as fractions of the card (set from the frame art)
const PICK_WIN := Rect2(0.075, 0.04, 0.85, 0.672)
const PICK_PLATE := Rect2(0.1, 0.725, 0.8, 0.235)

const ARCH_SHADER := """
shader_type canvas_item;
uniform vec2 rect_size = vec2(100.0, 200.0);
uniform vec2 uv_off = vec2(0.0);
uniform vec2 uv_sc = vec2(1.0);
uniform float dim = 1.0;
void fragment() {
	vec2 p = UV * rect_size;
	float r = rect_size.x * 0.5;
	float a = 1.0;
	if (p.y < r) {
		a = clamp(0.5 - (length(p - vec2(r, r)) - r), 0.0, 1.0);
	}
	vec4 c = texture(TEXTURE, uv_off + UV * uv_sc);
	COLOR = vec4(c.rgb * dim, c.a * a);
}
"""
var _arch_sh: Shader

func _pick_art(name: String) -> Texture2D:
	var p := PICK_DIR + name + ".png"
	return tex(p) if ResourceLoader.exists(p) else null

func _cr_pick_bg_path(civ: String) -> String:
	for p in ["res://assets/art/civs/pickbg_%s.png" % civ, "res://assets/art/civs/pickbg_%s.jpg" % civ, "res://assets/art/civs/city_%s.jpg" % civ]:
		if ResourceLoader.exists(p):
			return p
	return "res://assets/art/civs/city_arabia.jpg"

func _cr_pick_bg_off() -> void:
	for nm in ["CrBg", "CrBbc"]:
		var n := overlay.get_node_or_null(nm)
		if n != null:
			overlay.remove_child(n)
			n.queue_free()

## The civ's background filling the screen; a new civ fades in over the old one.
func _cr_pick_bg(civ: String) -> void:
	var old := overlay.get_node_or_null("CrBg")
	if old != null and String(old.get_meta("civ", "")) == civ:
		return
	var bg := TextureRect.new()
	bg.name = "CrBg"
	bg.set_meta("civ", civ)
	bg.texture = tex(_cr_pick_bg_path(civ))
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.02, 0.28)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if old != null:
		old.name = "CrBgOld"
		var ot := create_tween()
		ot.tween_interval(0.4)
		ot.tween_callback(old.queue_free)
	overlay.add_child(bg)
	overlay.move_child(bg, 1 if old != null else 0)
	if old != null:
		bg.modulate.a = 0.0
		create_tween().tween_property(bg, "modulate:a", 1.0, 0.35)
	# the glass band blurs this background, not the scene under the overlay
	if overlay.get_node_or_null("CrBbc") == null:
		var bb := BackBufferCopy.new()
		bb.name = "CrBbc"
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		overlay.add_child(bb)
	overlay.move_child(overlay.get_node("CrBbc"), bg.get_index() + 1)

func _cr_pick_page() -> void:
	var is_civ := cr_step == 1
	win.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	win.custom_minimum_size.x = vw() - 24.0
	_cr_pick_bg(draft_civ)
	# the cards
	var cards: Array = []
	var note := ""
	if is_civ:
		for cv in Data.CIVS:
			cards.append({"civ": cv})
		note = String(Data.civ(draft_civ)["d"])
	else:
		var list: Array = Data.commanders(draft_civ).filter(func(m): return m["id"] != "")
		if list.is_empty():  # a civ without drawn commanders yet keeps the classic heroes
			list = Data.commanders(draft_civ)
		var cur: Dictionary = {}
		for m in list:
			if m["id"] == draft_cmdr and m["cls"] == pick_cls:
				cur = m
		if cur.is_empty():
			cur = list[0]
			draft_cmdr = cur["id"]
			pick_cls = cur["cls"]
		for m in list:
			cards.append({"cmdr": m, "on": m == cur})
		var ttl := Data.cmdr_title(String(cur["id"]))
		note = String(cur["n"]) + ("  ·  " + ttl if ttl != "" else "") + "  ·  Your commander stays with you until account level %d." % Data.CMDR_LVL
	_cr_pick_title("Choose your civilization" if is_civ else "Choose your commander")
	var n := cards.size()
	var gap := 12.0
	var avail := vw() - 24.0 - 36.0 - 40.0  # window margins, glass margins, breathing room
	var ch := clampf(vh() - 250.0, 200.0, 330.0)
	var fa := _pick_art("pick_card_frame")
	var ratio := float(fa.get_height()) / fa.get_width() if fa != null else 2.4
	var cw := maxf(84.0, minf(ch / ratio, (avail - gap * (n - 1)) / n))
	var csz := Vector2(roundf(cw), roundf(cw * ratio))
	var band := _glass_card(Vector2(0, csz.y + 36.0))
	band.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: VBoxContainer = band.get_meta("box")
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(minf(avail, n * csz.x + gap * (n - 1) + 8.0), csz.y + 8.0)
	box.add_child(sc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", int(gap))
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sc.add_child(hb)
	for c in cards:
		if c.has("civ"):
			var cv: Dictionary = c["civ"]
			var id := String(cv["id"])
			var own := Data.commanders(id).filter(func(m): return m["id"] != "").size()
			var pic: Texture2D = tex("res://assets/art/civs/card_%s.png" % id) if ResourceLoader.exists("res://assets/art/civs/card_%s.png" % id) else tex(_cr_pick_bg_path(id))
			hb.add_child(_pick_card(csz, pic, null, String(cv["n"]), id, "", ("%d commander%s" % [own, "" if own == 1 else "s"]) if own > 0 else "Soon", -1, id == draft_civ, _pick_civ.bind(id)))
		else:
			var m: Dictionary = c["cmdr"]
			var art := String(m["id"]) if m["id"] != "" else "hero_" + String(m["cls"])
			var pic := Look.card_art(art)
			var fig: Control = null if pic != null else _cmdr_figure(m, Vector2(csz.x * PICK_WIN.size.x, csz.y * PICK_WIN.size.y), false)
			# a new account's commander starts at 1 of 6 stars (Commanders star_up)
			hb.add_child(_pick_card(csz, pic, fig, String(m["n"]), draft_civ, String(m["cls"]), "", 1, bool(c["on"]), _pick_cmdr.bind(String(m["id"]), String(m["cls"]))))
	add(band)
	var nl := lbl(note, 13, Color("#f3e6c4"), null, false)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.add_theme_color_override("font_outline_color", Color("#1a0d05"))
	nl.add_theme_constant_override("outline_size", 4)
	nl.clip_text = true
	nl.custom_minimum_size.x = vw() - 80.0
	nl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add(nl)
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 16)
	r.add_child(_cr_pick_btn("Back", v_create.bind(cr_step - 1), false))
	if cr_step + 1 < CR_STEPS.size():
		r.add_child(_cr_pick_btn("Next: " + String(CR_STEPS[cr_step + 1]), v_create.bind(cr_step + 1), true))
	else:
		r.add_child(_cr_pick_btn("Begin the journey", func():
			_cr_pick_bg_off()
			_start_game(), true))
	add(r)

## One line title over the background (on Yahya's plaque once it exists).
func _cr_pick_title(text: String) -> void:
	var word := text.to_upper()
	var plaque := _pick_art("pick_title")
	var st := Control.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := 30
	var tw := F_HEAD_B.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if F_HEAD_B != null else 300.0
	var h := 52.0
	if plaque != null:
		# Yahya (Dec 19): the word must sit inside the red ribbon, not run over its
		# rolled ends. The ribbon grows with the word up to a cap; past that the
		# font shrinks until the word (and its outline) fits the flat red middle.
		var asp := float(plaque.get_width()) / plaque.get_height()
		var w := clampf((tw + 16.0) / 0.62, 300.0, 560.0)
		h = w / asp
		fs = mini(fs, int(h * 0.34))
		if F_HEAD_B != null:
			while fs > 12 and F_HEAD_B.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0 > w * 0.62:
				fs -= 1
		var pr := TextureRect.new()
		pr.texture = plaque
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(pr)
		pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.custom_minimum_size = Vector2(0, h)
	var t := lbl(("✦  %s  ✦" % word) if plaque == null and F_HEAD_B != null and F_HEAD_B.has_char(0x2726) else word, fs, Color("#ffe6a6"), F_HEAD_B, false)
	t.set_meta("hs", true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", Color("#3a1606"))
	t.add_theme_constant_override("outline_size", 8)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	t.add_theme_constant_override("shadow_offset_y", 3)
	st.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add(st)

## Next / Back on Yahya's plates once they exist, else the gold theme plate.
func _cr_pick_btn(text: String, cb: Callable, next: bool) -> Button:
	var art := _pick_art("pick_next" if next else "pick_back")
	if art == null:
		return _cr_btn(text, cb)
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	# the plate drawn whole at its own shape (its jewelled ends must not stretch)
	var h := 48.0
	b.custom_minimum_size = Vector2(roundf(h * art.get_width() / art.get_height()), h)
	var tr := TextureRect.new()
	tr.texture = art
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.show_behind_parent = true
	b.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.button_down.connect(func(): tr.modulate = Color(0.82, 0.82, 0.82))
	b.button_up.connect(func(): tr.modulate = Color.WHITE)
	var fs := 20
	var room := b.custom_minimum_size.x * 0.66
	while fs > 12 and F_HEAD_S != null and F_HEAD_S.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.add_theme_font_override("font", F_HEAD_S)
	b.add_theme_font_size_override("font_size", fs)
	b.set_meta("hs", true)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("#3a1606") if next else Color("#f3e6c4"))
	b.pressed.connect(_on_btn.bind(cb))
	return b

## One tall card: arched picture, name, crest and class (or a line), stars, lit when chosen.
func _pick_card(sz: Vector2, pic: Texture2D, fig: Control, name: String, civ: String, cls: String, line: String, stars: int, on: bool, cb: Callable) -> Button:
	var card := Button.new()
	card.custom_minimum_size = sz
	card.focus_mode = Control.FOCUS_NONE
	card.flat = true
	for k in ["normal", "hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	card.pressed.connect(_tap_ok.bind(cb))
	card.pivot_offset = sz * 0.5
	if on:
		card.scale = Vector2(1.06, 1.06)
		card.z_index = 1
	var frame_art := _pick_art("pick_card_frame_on" if on else "pick_card_frame")
	if frame_art == null and on:
		frame_art = _pick_art("pick_card_frame")
	var r := int(sz.x * 0.5)
	if frame_art != null and on:
		# a gold glow behind the chosen card (until a lit frame picture exists)
		var gl0 := Panel.new()
		gl0.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(1.0, 0.85, 0.4, 0.12)
		gs.corner_radius_top_left = r
		gs.corner_radius_top_right = r
		gs.corner_radius_bottom_left = 8
		gs.corner_radius_bottom_right = 8
		gs.shadow_color = Color(1.0, 0.8, 0.3, 0.7)
		gs.shadow_size = 16
		gs.anti_aliasing = true
		gl0.add_theme_stylebox_override("panel", gs)
		card.add_child(gl0)
		gl0.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if frame_art == null:
		# the card's dark body with its arch (the name plate shows through below the picture)
		var body := Panel.new()
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#2a1a0c")
		bs.corner_radius_top_left = r
		bs.corner_radius_top_right = r
		bs.corner_radius_bottom_left = 8
		bs.corner_radius_bottom_right = 8
		bs.anti_aliasing = true
		if on:
			bs.shadow_color = Color(1.0, 0.8, 0.3, 0.55)
			bs.shadow_size = 14
		else:
			bs.shadow_color = Color(0, 0, 0, 0.45)
			bs.shadow_size = 6
			bs.shadow_offset = Vector2(0, 3)
		body.add_theme_stylebox_override("panel", bs)
		card.add_child(body)
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wr := Rect2(sz * PICK_WIN.position, sz * PICK_WIN.size)
	if pic != null:
		if _arch_sh == null:
			_arch_sh = Shader.new()
			_arch_sh.code = ARCH_SHADER
		var tr := TextureRect.new()
		tr.texture = pic
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = _arch_sh
		# cover the window, the picture's top kept (heads stay in)
		var ta := float(pic.get_width()) / pic.get_height()
		var ra := wr.size.x / wr.size.y
		var usc := Vector2(1, 1)
		var uoff := Vector2.ZERO
		if ta > ra:
			usc.x = ra / ta
			uoff.x = (1.0 - usc.x) * 0.5
		else:
			usc.y = ta / ra
			uoff.y = (1.0 - usc.y) * 0.3
		mat.set_shader_parameter("rect_size", wr.size)
		mat.set_shader_parameter("uv_sc", usc)
		mat.set_shader_parameter("uv_off", uoff)
		mat.set_shader_parameter("dim", 1.0 if on else 0.82)
		tr.material = mat
		tr.position = wr.position
		tr.size = wr.size
		card.add_child(tr)
	elif fig != null:
		var holder := Control.new()
		holder.clip_contents = true
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = wr.position
		holder.size = wr.size
		holder.add_child(fig)
		if not on:
			holder.modulate = Color(0.82, 0.82, 0.82)
		card.add_child(holder)
	# the frame over the picture
	if frame_art != null:
		var fr := TextureRect.new()
		fr.texture = frame_art
		fr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_SCALE
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(fr)
		fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var rim := Panel.new()
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0, 0, 0, 0)
		rs.border_color = Color("#ffd86a") if on else Color("#b8862e")
		rs.set_border_width_all(3 if on else 2)
		rs.corner_radius_top_left = r
		rs.corner_radius_top_right = r
		rs.corner_radius_bottom_left = 8
		rs.corner_radius_bottom_right = 8
		rs.anti_aliasing = true
		rim.add_theme_stylebox_override("panel", rs)
		card.add_child(rim)
		rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var gl := ColorRect.new()  # a thin gold line on top of the name plate
		gl.color = rs.border_color
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.position = Vector2(sz.x * 0.08, sz.y * (PICK_WIN.end.y + 0.004))
		gl.size = Vector2(sz.x * 0.84, 2)
		card.add_child(gl)
	# the name plate
	var pr := Rect2(sz * PICK_PLATE.position, sz * PICK_PLATE.size)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.position = pr.position
	v.size = pr.size
	card.add_child(v)
	var word := name.to_upper()
	var fs := 20
	while fs > 11 and F_HEAD_S != null and F_HEAD_S.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > pr.size.x:
		fs -= 1
	# a long name (Antarah Ibn Shaddad) in capitals is too wide for the smooth
	# font: write it as it is spelled, which is narrower, a little smaller
	if F_HEAD_S != null and F_HEAD_S.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > pr.size.x:
		word = name
		while fs > 8 and F_HEAD_S.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > pr.size.x:
			fs -= 1
	var t := lbl(word, fs, GOLD if on else Color("#f3e6c4"), F_HEAD_S, false)
	t.set_meta("hs", true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.custom_minimum_size.x = pr.size.x
	v.add_child(t)
	var ic := HBoxContainer.new()
	ic.alignment = BoxContainer.ALIGNMENT_CENTER
	ic.add_theme_constant_override("separation", 3)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isz := clampf(sz.x * 0.15, 13.0, 20.0)
	ic.add_child(img("res://assets/art/civs/crest_%s.png" % civ, isz))
	var sub := line
	if cls != "":
		ic.add_child(img("res://assets/icons/%s.png" % cls, isz))
		sub = String(Data.CL[cls]["n"])
	var sfs := 13 if sz.x >= 110.0 else 10
	var sl := lbl(sub, sfs, Color("#d8c9a4"), null, false)
	sl.clip_text = true
	var sf: Font = F_BODY if F_BODY != null else ThemeDB.fallback_font
	sl.custom_minimum_size.x = minf(sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x + 2.0, pr.size.x - (isz + 3.0) * ic.get_child_count() - 2.0)
	if cls != "":
		ic.add_child(sl)
		v.add_child(ic)
	else:  # a civ card: its crest, then its line under it
		v.add_child(ic)
		sl.custom_minimum_size.x = pr.size.x
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
	if stars >= 0:
		v.add_child(_pick_stars(stars, clampf(sz.x * 0.085, 8.0, 12.0)))
	return card

## Six commander stars (Commanders: 1-6), the earned ones lit.
func _pick_stars(lit: int, s: float) -> Control:
	var on_t := _pick_art("star_on")
	var off_t := _pick_art("star_off")
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 1)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 6:
		var lit_i := i < lit
		var t: Texture2D = on_t if lit_i else off_t
		if t != null:
			var tr := TextureRect.new()
			tr.texture = t
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(s, s)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(tr)
			continue
		var c := Control.new()
		c.custom_minimum_size = Vector2(s, s)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Color("#ffd24a") if lit_i else Color("#5a4630")
		c.draw.connect(func():
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				var rr := s * (0.5 if k % 2 == 0 else 0.22)
				pts.append(Vector2(s * 0.5, s * 0.5) + Vector2(cos(a), sin(a)) * rr)
			c.draw_colored_polygon(pts, col)
			var ol := pts.duplicate()
			ol.append(pts[0])
			c.draw_polyline(ol, Color("#2a1406"), 1.0))
		hb.add_child(c)
	return hb

func _pick_civ(id: String) -> void:
	if id != draft_civ:
		draft_cmdr = ""
	draft_civ = id
	v_create(1)

var _face_cache := {}

## Health-frame portrait for a Rig Editor character: its drawn units are only a blank
## stand-in texture (the rig is drawn live), so the frame showed an empty black circle.
## Uses the head of its display picture instead, green backdrop keyed out. null = keep tex.
func _hud_face(t: Texture2D) -> Texture2D:
	if t == null or not t.has_meta("art_id"):
		return null
	var id := String(t.get_meta("art_id"))
	if Look.has_art(id) or not Rig.has_rig(id):
		return null
	if _face_cache.has(id):
		return _face_cache[id]
	var d := Look.display_art(id)
	var out: Texture2D = null
	if d != null:
		var im := d.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var w := im.get_width()
		var h := im.get_height()
		var side := int(minf(w, h) * 0.7)
		var cut := im.get_region(Rect2i((w - side) / 2, int(h * 0.02), side, side))
		cut.resize(160, 160, Image.INTERPOLATE_LANCZOS)
		for y in 160:
			for x in 160:
				var c := cut.get_pixel(x, y)
				var g := c.g - maxf(c.r, c.b)
				if g > 0.12:
					cut.set_pixel(x, y, Color(c.r, minf(c.g, maxf(c.r, c.b)), c.b, clampf(1.0 - (g - 0.12) * 6.0, 0.0, 1.0) * c.a))
		out = ImageTexture.create_from_image(cut)
	_face_cache[id] = out
	return out

## A commander standing on a lit stage: their portrait art, or their rig drawn live.
## Hall behind commanders and heroes on the account pages: the civ's own
## assets/art/civs/room_<civ>.png (Yahya's Gemini art), else the shared castle room.
func _civ_room(civ: String) -> Texture2D:
	var p := "res://assets/art/civs/room_%s.png" % civ
	if ResourceLoader.exists(p):
		return tex(p)
	return tex("res://assets/art/ui/create_room.png")

func _cmdr_figure(m: Dictionary, size: Vector2, framed := true) -> Control:
	var id := String(m["id"])
	var art := id if id != "" else "hero_" + String(m["cls"])
	var stage := Control.new()
	stage.custom_minimum_size = size
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_pic := Look.card_art(art)
	var glow := TextureRect.new()
	glow.texture = card_pic if card_pic != null else _civ_room(draft_civ)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shown := Look.display_art(art)
	if card_pic == null and shown == null and Look.has_art(art):
		shown = Look.unit_art(art)
	if card_pic != null:
		pass
	elif shown != null:
		var tr := TextureRect.new()
		tr.texture = shown
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(tr)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.offset_top = 8
		tr.offset_bottom = -4
	elif Rig.has_rig(art):
		var pp := Puppet.new()
		pp.set_texture(Look.rig_art(art))
		pp.pose("idle", 0.0, 0.3)
		# drawn units stand 36 game px tall, 22 wide, feet at row 24 of the puppet
		var sc := (size.y - 16.0) / 40.0
		pp.place((size.x - 22.0 * sc) * 0.5, size.y - 30.0 * sc, sc, false)
		stage.add_child(pp)
	if not framed:
		return stage
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(stage)
	return pc

## Commander page (Yahya's Gemini mockup): the chosen commander large on the left,
## gold-framed cards with name ribbons on the right. Kept until account level Data.CMDR_LVL.
func _cr_cmdr() -> void:
	var list: Array = Data.commanders(draft_civ)
	var cur: Dictionary = {}
	for m in list:
		if m["id"] == draft_cmdr and m["cls"] == pick_cls:
			cur = m
	if cur.is_empty():
		cur = list[0]
		draft_cmdr = cur["id"]
		pick_cls = cur["cls"]
	add(lbl("%s · Select commander" % String(Data.civ(draft_civ)["n"]).to_upper(), 15, GOLD, F_HEAD_B))
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	var fig_sz := Vector2(130, 160)
	if land():
		var av := _cr_inner_w() - 152.0
		var pr := mini(list.size(), maxi(4, int(floor((av + 6.0) / 102.0))))
		var ch := roundf(clampf((av - 6.0 * (pr - 1)) / pr, 88.0, 124.0) * 1.3) * ceilf(float(list.size()) / pr) + 6.0 * (ceilf(float(list.size()) / pr) - 1.0)
		fig_sz = Vector2(116, maxf(96.0, ch - 50.0))
	left.add_child(_cmdr_figure(cur, fig_sz))
	var nm := lbl(String(cur["n"]).to_upper(), 16, GOLD, F_HEAD_B, false)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(nm)
	# a drawn commander's title (RigTweaks "_game" "t"), e.g. "The Unseen Tide"
	var ttl := Data.cmdr_title(String(cur["id"]))
	if ttl != "":
		var tl := lbl(ttl, 11, DIM, F_BODY, false)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(tl)
	left.add_child(_stat_chip("skill", "Class: [color=#f2b03a]%s[/color]" % Data.CL[cur["cls"]]["n"]))
	side.add_child(left)
	var grid := GridContainer.new()
	grid.columns = 4 if land() else 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_sz := Vector2(88, 116) if land() else Vector2(80, 112)
	if land():
		# Yahya, Dec 17: the cards fill the page's width, on as few rows as fit
		var avail := _cr_inner_w() - 140.0 - 12.0
		var per_row := mini(list.size(), maxi(4, int(floor((avail + 6.0) / (96.0 + 6.0)))))
		grid.columns = per_row
		var cw := clampf((avail - 6.0 * (per_row - 1)) / per_row, 88.0, 124.0)
		card_sz = Vector2(cw, roundf(cw * 1.3))
	for m in list:
		var on: bool = m == cur
		var card := Button.new()
		card.custom_minimum_size = card_sz
		card.add_theme_stylebox_override("normal", sb("#3a2a14" if on else "#22180c", "#ffd24a" if on else "#8a6a2a", 3 if on else 2, 4))
		card.add_theme_stylebox_override("hover", sb("#3a2a14", "#ffd24a", 2, 4))
		card.add_theme_stylebox_override("pressed", sb("#4a3418", "#ffd24a", 3, 4))
		card.pressed.connect(_tap_ok.bind(_pick_cmdr.bind(String(m["id"]), String(m["cls"]))))
		# picture and name stay inside the card's border (Yahya, Dec 17: long names and
		# display pictures ran over the frame)
		card.clip_contents = true
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pad := 4.0
		cv.offset_left = pad
		cv.offset_top = pad
		cv.offset_right = -pad
		cv.offset_bottom = -pad
		var inner_w := card.custom_minimum_size.x - pad * 2.0
		var fig := _cmdr_figure(m, Vector2(inner_w, card.custom_minimum_size.y - 24 - pad), false)
		fig.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(fig)
		var nm_txt := String(m["n"]).to_upper()
		# the small heading font at its usual size (what _scale_head gives a size-9 heading),
		# smaller only when the name would not fit the card
		var fs := 20
		while fs > 10 and F_HEAD_S != null and F_HEAD_S.get_string_size(nm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > inner_w - 2.0:
			fs -= 1
		var t := lbl(nm_txt, fs, GOLD if on else Color("#f3e6c4"), F_HEAD_S, false)
		t.set_meta("hs", true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		t.custom_minimum_size.x = inner_w
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(t)
		grid.add_child(card)
	side.add_child(grid)
	add(side)
	var cn := "Your commander stays with you until account level %d." % Data.CMDR_LVL
	if land():
		cr_note = cn
	else:
		add(lbl(cn, 13, DIM))

func _pick_cmdr(id: String, cls: String) -> void:
	# Yahya, Dec 21: only commanders that have a 3D model can be chosen for now
	if _b3d_on() and Char3D.for_commander(id if id != "" else "hero_" + cls) == "":
		toast("This commander is being rebuilt in 3D.")
		return
	draft_cmdr = id
	pick_cls = cls
	v_create(2)

func _cr_class() -> void:
	var c: Dictionary = Data.CL[pick_cls]
	add(lbl("Choose your class", 16, GOLD))
	var grid := GridContainer.new()
	grid.columns = 2 if vw() < 700 else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for k in Data.ORDER:
		var b := Button.new()
		# Yahya's Gemini class medallions (same as the store chips, tools/cut_class_icons.py)
		b.icon = tex("res://assets/icons/%s.png" % k)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		b.text = Data.CL[k]["n"].to_upper()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var on: bool = k == pick_cls
		b.add_theme_stylebox_override("normal", sb("#22283a" if on else "#141821", "#f2b03a" if on else "#3a3f4e", 2, 6))
		b.add_theme_stylebox_override("hover", sb("#22283a", "#f2b03a" if on else "#56607a", 2, 6))
		b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(_tap_ok.bind(_pick_class.bind(k)))
		grid.add_child(b)
	add(grid)
	_cr_class_info(c)

## Class card with Yahya's stat icons (assets/icons/stat_*.png, tools/cut_look_icons.py).
func _cr_class_info(c: Dictionary) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	v.add_child(lbl(String(c["n"]).to_upper(), 18, GOLD, F_HEAD_B, false))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 14)
	for st in [["hp", "HP", c["hp"]], ["atk", "ATK", c["atk"]], ["def", "DEF", c["def"]]]:
		r1.add_child(_stat_chip(String(st[0]), "%s [b]%d[/b]" % [st[1], int(st[2])]))
	v.add_child(r1)
	v.add_child(_stat_chip("skill", "Skill: [color=#f2b03a]%s[/color]" % c["sk"]))
	var r2 := HFlowContainer.new()
	r2.add_theme_constant_override("h_separation", 14)
	r2.add_child(_stat_chip("beats", "Beats [color=#8fe08a]%s[/color]" % Data.CL[Data.BEATS[pick_cls]]["n"]))
	r2.add_child(_stat_chip("weak", "Weak to [color=#ff7a66]%s[/color]" % Data.CL[Data.LOSES[pick_cls]]["n"]))
	v.add_child(r2)
	add(pc)

func _stat_chip(icon: String, bb: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var ic := img("res://assets/icons/stat_%s.png" % icon, 24)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var t := rt(bb, 15)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	return h

func _cr_weapon() -> void:
	if Data.arm_cls(draft_sword) != pick_cls:
		draft_sword = String(Data.arm_list(pick_cls)[0]["id"])
	var head := "Your " + String(Data.ARM_KIND[pick_cls]).to_lower().trim_suffix("s") + (" (chosen once, kept for good)" if pick_cls in Data.ONE_PICK else "")
	if land():
		cr_note = head
	else:
		add(lbl(head, 16, GOLD))
	_weapon_carousel(_pick_sword_create)

## Yahya: weapon pick as a carousel: one big weapon in the middle, gold arrows and
## swipe to change, its card under it and a strip of small icons to jump.
func _weapon_carousel(cb: Callable) -> void:
	var list: Array = Data.arm_list(pick_cls)
	if list.is_empty():
		return
	var cur := 0
	for i in list.size():
		if String(list[i]["id"]) == draft_sword:
			cur = i
	var w: Dictionary = list[cur]
	var prev_id := String(list[(cur - 1 + list.size()) % list.size()]["id"])
	var next_id := String(list[(cur + 1) % list.size()]["id"])
	var square: bool = pick_cls == "shooters"
	# Yahya, Dec 17: in landscape the weapon sits on the left and its card + icon strip on
	# the right, so the page fits the screen
	var lcol := VBoxContainer.new()
	var rcol := VBoxContainer.new()
	var put := func(c: Control, right := false) -> void:
		if not land():
			add(c)
		elif right:
			rcol.add_child(c)
		else:
			lcol.add_child(c)
	# stage
	var row_c := HBoxContainer.new()
	row_c.alignment = BoxContainer.ALIGNMENT_CENTER
	row_c.add_theme_constant_override("separation", 8)
	var lb := _cr_btn("<", cb.bind(prev_id))
	lb.custom_minimum_size = Vector2(52, 52)
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_c.add_child(lb)
	var stage := PanelContainer.new()
	var col := Color(String(w["c"]))
	stage.add_theme_stylebox_override("panel", sb("#%s" % col.darkened(0.8).to_html(false), "#f2b03a", 2, 10))
	stage.custom_minimum_size = Vector2(150, 176) if land() else Vector2(180, 210)
	var ic := img(Data.arm_icon(w), 0)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if land():
		ic.custom_minimum_size = Vector2(140, 166) if not square else Vector2(140, 140)
	else:
		ic.custom_minimum_size = Vector2(170, 200) if not square else Vector2(170, 170)
	stage.add_child(ic)
	var drag := {"x": 0.0, "on": false}
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				drag["x"] = ev.position.x
				drag["on"] = true
			elif drag["on"]:
				drag["on"] = false
				var dx: float = ev.position.x - float(drag["x"])
				if dx < -40.0:
					cb.call(next_id)
				elif dx > 40.0:
					cb.call(prev_id))
	row_c.add_child(stage)
	var rb := _cr_btn(">", cb.bind(next_id))
	rb.custom_minimum_size = Vector2(52, 52)
	rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_c.add_child(rb)
	put.call(row_c)
	var nm := lbl(String(w["n"]), 18, Color("#fff1c8"), F_HEAD_B, false)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	put.call(nm, land())
	var cnt := lbl("%d / %d" % [cur + 1, list.size()], 13, DIM, null, false)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	put.call(cnt)
	put.call(_sword_card(w, 1, land()), true)
	# strip of small icons
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 70 if not square else 62)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 5)
	sc.add_child(strip)
	for i in list.size():
		var it: Dictionary = list[i]
		var on := i == cur
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 54) if square else Vector2(32, 62)
		b.tooltip_text = String(it["n"])
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb("#2a1a0e" if not on else "#5a3a14", "#f2b03a" if on else "#5a4028", 2, 4))
		var t := img(Data.arm_icon(it), 0)
		t.custom_minimum_size = Vector2.ZERO
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.offset_left = 3; t.offset_right = -3; t.offset_top = 3; t.offset_bottom = -3
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if not on:
			t.modulate = Color(0.75, 0.75, 0.8)
		b.add_child(t)
		b.pressed.connect(_tap_ok.bind(cb.bind(String(it["id"]))))
		strip.add_child(b)
	put.call(sc, true)
	if land():
		var two := HBoxContainer.new()
		two.add_theme_constant_override("separation", 16)
		lcol.add_theme_constant_override("separation", 4)
		rcol.add_theme_constant_override("separation", 8)
		rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcol.alignment = BoxContainer.ALIGNMENT_CENTER
		two.add_child(lcol)
		two.add_child(rcol)
		add(two)
	# keep the chosen icon in view
	var target := maxf(0.0, cur * ((54.0 if square else 32.0) + 5.0) - 120.0)
	(func() -> void: sc.scroll_horizontal = int(target)).call_deferred()

## New heroes pick their looks: face, beard (optional), hair and outfit colours.
func _create_looks() -> void:
	if draft_look.is_empty():
		draft_look = Look.default_look()
	add(lbl("Your hero's look", 16, GOLD))
	var none := {"weapon": -1, "armor": -1, "helm": -1, "charm": -1}
	var tr := TextureRect.new()
	tr.texture = Look.build(pick_cls, draft_look, none)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(300, 280)
	# The civ's own hall behind the hero (Yahya's Gemini art, see _civ_room).
	var bg := TextureRect.new()
	bg.texture = _civ_room(draft_civ)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(300, 300)
	stage.clip_contents = true
	stage.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.offset_top = 18
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.add_child(stage)
	# landscape: hero preview on the left, the choices beside it
	var opts: VBoxContainer = win_box
	if land():
		stage.custom_minimum_size = Vector2(230, 240)
		tr.custom_minimum_size = Vector2(230, 220)
		var side := HBoxContainer.new()
		side.add_theme_constant_override("separation", 14)
		pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		side.add_child(pc)
		opts = VBoxContainer.new()
		opts.add_theme_constant_override("separation", 8)
		opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_child(opts)
		add(side)
	else:
		add(pc)
	if pick_cls == "armored":
		opts.add_child(lbl("The Armored fight in a closed helm: face and beard show in the wardrobe after you pick another class.", 13, DIM))
	var groups := [["Face", "face", Look.FACE_ORDER, Look.FACES], ["Beard", "beard", Look.BEARDS.keys(), Look.BEARDS],
		["Hair colour", "hairc", Look.HAIR_COLORS.keys(), Look.HAIR_COLORS], ["Outfit colour", "outfit", Look.OUTFITS.keys(), Look.OUTFITS]]
	for gr in groups:
		opts.add_child(lbl(gr[0], 14, DIM))
		var r := row()
		var dict: Dictionary = gr[3]
		for id in gr[2]:
			var kind: String = gr[1]
			var iid: String = id
			if not Look.owned(kind, iid):
				continue
			var on: bool = String(draft_look.get(kind, "")) == iid
			var b := btn(String(dict[iid][0]), func(): _draft_look(kind, iid), "grn" if on else "alt")
			if kind == "hairc" or kind == "outfit":
				var swi := Image.create(12, 12, false, Image.FORMAT_RGBA8)
				swi.fill(Color(dict[iid][1]))
				b.icon = ImageTexture.create_from_image(swi)
			elif kind == "face" or kind == "beard":
				# medallion portrait above the name (Yahya's Gemini icons, tools/cut_look_icons.py)
				b.icon = tex("res://assets/icons/%s_%s.png" % [kind, iid])
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.custom_minimum_size = Vector2(104, 0)
			r.add_child(b)
		opts.add_child(r)

func _draft_look(kind: String, v: String) -> void:
	draft_look[kind] = v
	# a new face brings the hair colour of its people (still changeable)
	if kind == "face":
		draft_look["hairc"] = String(Look.FACES[v][1])
		draft_look["skin"] = "fair"
	Sfx.play("click")
	_keep_scroll(v_create)

func _start_game() -> void:
	var nm := draft_name.strip_edges()
	if nm == "":
		nm = _free_name()
	Data.new_hero(nm, pick_cls)
	Data.S["civ"] = draft_civ
	Data.S["cmdr"] = draft_cmdr
	Data.save_game()
	if Data.arm_cls(draft_sword) == pick_cls:
		Data.carry(draft_sword)
	elif not Data.OLD_ARMS:
		Data.give_arm()
	if not draft_look.is_empty():
		Data.S["look"] = draft_look.duplicate()
		draft_look = {}
	hub.hero = Vector2(15.5, 12.5)
	close_win()
	_ban_until = 0
	set_view("hub")
	# once, after the lobby has come in, and only if the lobby is still what is seen
	get_tree().create_timer(1.2).timeout.connect(func():
		if view == "hub" and not overlay.visible:
			toast("Welcome! Pick a menu on the right, or tap BATTLE.", 3.0))

# ---------- item tooltip ----------
func tip_card(it: Dictionary, cmp = null) -> PanelContainer:
	var rc := Data.rcol(it["rar"])
	var rh := hexs(rc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb(hexs(rc.darkened(0.86)), rh, 3, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	# header: icon, name, type, rarity, value and item power
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var fr := PanelContainer.new()
	fr.add_theme_stylebox_override("panel", sb(hexs(rc.darkened(0.6)), rh, 3, 2))
	fr.add_child(img(Data.icon_path(it), 52))
	fr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(fr)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 0)
	var nm := String(it["name"]) + (" +%d" % int(it["plus"]) if int(it["plus"]) > 0 else "")
	hv.add_child(lbl(nm, 19, rc, F_BODY))
	hv.add_child(lbl(String(it["type"]), 14, INK, F_BODY))
	hv.add_child(lbl(String(Data.RAR[int(it["rar"])]["n"]), 14, rc, F_BODY))
	hv.add_child(rt("[color=#f2b03a]◆[/color] %s   [color=#a9a293]Item Power[/color] %d" % [_num(Data.sell_val(it)), Data.item_power(it)], 14, F_BODY))
	top.add_child(hv)
	v.add_child(top)
	v.add_child(_sep(rc))
	# main stat with a percent comparison against the equipped item
	var main := ""
	if it["slot"] == "weapon":
		var dps := Data.val(it, "dps")
		var spd := float(it["spd"])
		var avg := dps / spd
		main = "[font_size=20][color=#ffffff]%s[/color][/font_size] Damage Per Second%s\n" % [_num(dps), _pct(it, cmp, "dps")]
		main += "[color=#a9a293]⊢[/color] [%s - %s] Damage per Hit\n" % [_num(round(avg * 0.75)), _num(round(avg * 1.25))]
		main += "[color=#ff7a66]✕[/color] %.2f Attacks per Second (%s)" % [spd, Data.speed_name(spd)]
		var du := Data.dur(it)
		var dc := "#ff7a66" if du <= 0 else ("#f2b03a" if du <= 25 else "#a9a293")
		main += "\n[color=%s]⚒ Durability %d/%d%s[/color]" % [dc, du, Data.DUR_MAX, " · BROKEN: half stats" if du <= 0 else ""]
	elif it["st"].has("def"):
		main = "[font_size=20][color=#ffffff]%s[/color][/font_size] Armor%s" % [Data.fmt(Data.val(it, "def")), _pct(it, cmp, "def")]
	else:
		main = "[font_size=20][color=#ffffff]%s%%[/color][/font_size] Critical Hit Chance%s" % [Data.fmt(Data.val(it, "cc")), _pct(it, cmp, "cc")]
	v.add_child(rt(main, 15, F_BODY))
	v.add_child(_sep(rc))
	# stat lines
	var lines := ""
	var glyph := {"p": ["✦", "#c7aefc"], "b": ["✚", "#8fe08a"], "s": ["❖", "#8fd4e0"]}
	for k in it["base"]:
		if k == "dps" or (k == "def" and it["slot"] != "weapon") or (k == "cc" and it["slot"] == "charm"):
			continue
		lines += "[color=#c7aefc]✦[/color] %s%s\n" % [Data.line_for(k, Data.val(it, k)), _diff(it, cmp, k)]
	for k in it["aff"]:
		var gl: Array = glyph[Data.AFF_GROUP[k]]
		lines += "[color=%s]%s[/color] [color=%s]%s[/color]%s\n" % [gl[1], gl[0], gl[1], Data.line_for(k, Data.val(it, k)), "" if k == "start" else _diff(it, cmp, k)]
	if lines != "":
		v.add_child(rt(lines.strip_edges(), 15, F_BODY))
	# gear set
	var gs := String(it.get("set", ""))
	if gs != "" and Data.SETS.has(gs):
		var sd: Dictionary = Data.SETS[gs]
		var have := Data.set_count(gs) if Data.S != null else 0
		var on2 := "#ffffff" if have >= 2 else "#6b6578"
		var on4 := "#ffffff" if have >= 4 else "#6b6578"
		v.add_child(_sep(rc))
		v.add_child(rt("[color=%s]❖ %s Set[/color] [color=#a9a293](%d/4 worn)[/color]\n[color=%s](2) %s[/color]\n[color=%s](4) %s[/color]" % [sd["c"], sd["n"], have, on2, sd["d2"], on4, sd["d4"]], 14, F_BODY))
	# element
	var iel := String(it.get("el", ""))
	if iel != "":
		v.add_child(rt("[color=%s]◈ %s weapon[/color] [color=#a9a293]· +35%% vs %s foes · %s[/color]" % [Data.ELEM[iel]["c"], Data.ELEM[iel]["n"], Data.ELEM[Data.ELEM[iel]["beats"]]["n"], Data.ELEM[iel]["fx"]], 14, F_BODY))
	# unique effect
	var uq := String(it.get("uq", ""))
	if uq != "" and Data.UQ.has(uq):
		v.add_child(_sep(rc))
		v.add_child(rt("[color=#6fc3ff]%s: %s[/color]" % [Data.UQ[uq]["n"], Data.UQ[uq]["d"]], 15, F_BODY))
	# sockets
	var socks: Array = it.get("sock", [])
	if socks.size() > 0:
		var sk := ""
		for g in socks:
			if String(g) == "":
				sk += "[color=#a9a293]◯ Empty Socket[/color]\n"
			else:
				sk += "[color=%s]• %s: %s[/color]\n" % [Data.GEMS[Data.gem_type(g)]["c"], Data.gem_name(g), Data.gem_line(g)]
		v.add_child(rt(sk.strip_edges(), 15, F_BODY))
	# requirements and value
	var req := Data.req_lvl(it)
	var ok := Data.S == null or Data.can_equip(it)
	var foot := rt("[right][color=%s]Requires Level %d[/color]\n[color=#a9a293]Forged +%d/10 · Item Level %d[/color][/right]" % ["#efe6d2" if ok else "#ff7a66", req, int(it["plus"]), int(it["lvl"])], 14, F_BODY)
	v.add_child(foot)
	v.add_child(_sep(rc))
	v.add_child(rt("[right][color=#f2b03a]Sell Value: %s ◆[/color][/right]" % _num(Data.sell_val(it)), 15, F_BODY))
	return pc

func _sep(c: Color) -> Control:
	var r := ColorRect.new()
	r.color = Color(c.r, c.g, c.b, 0.45)
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _num(x: float) -> String:
	var n := int(round(x))
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _pct(it: Dictionary, cmp, k: String) -> String:
	if cmp == null or cmp == it or not cmp["st"].has(k):
		return ""
	var o := Data.val(cmp, k)
	if o <= 0.0:
		return ""
	var d := (Data.val(it, k) - o) / o * 100.0
	if absf(d) < 0.5:
		return ""
	return " [color=%s](%s%d%%)[/color]" % ["#8fe08a" if d > 0 else "#ff7a66", "+" if d > 0 else "", int(round(d))]

func _list(a: Array, col: String) -> String:
	var s := ""
	for x in a:
		s += "[color=#6b7385]•[/color] [color=%s]%s[/color]\n" % [col, String(x).to_upper()]
	return s + "\n"

func _diff(it: Dictionary, cmp, k: String) -> String:
	if cmp == null or cmp == it:
		return ""
	var other := Data.val(cmp, k) if cmp["st"].has(k) else 0.0
	var d := Data.r1(Data.val(it, k) - other)
	if d == 0.0:
		return ""
	return " [color=%s](%s%s)[/color]" % ["#8fe08a" if d > 0 else "#ff7a66", "+" if d > 0 else "", Data.fmt(d)]

func cell(it: Dictionary, cb: Callable, tag := "") -> Button:
	var b := Button.new()
	b.icon = tex(Data.icon_path(it))
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(58, 58)
	b.tooltip_text = String(it["name"])
	var border := "#ffffff" if sel == str(it["id"]) else String(Data.RAR[int(it["rar"])]["c"])
	b.add_theme_stylebox_override("normal", sb("#141821", border, 2, 8))
	b.add_theme_stylebox_override("hover", sb("#1c2230", border, 2, 8))
	b.add_theme_stylebox_override("pressed", sb("#0e1118", border, 2, 8))
	b.text = tag
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(_tap_ok.bind(_on_cell.bind(str(it["id"]), cb)))
	return b

func _split(left: Control, right: Control) -> Control:
	if vw() >= 760:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.custom_minimum_size.x = 330
		h.add_child(left)
		h.add_child(right)
		return h
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(left)
	v.add_child(right)
	return v

func _npc_head(img_path: String, title: String, quote: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	# the portrait fills the whole frame, however tall the quote makes it
	var fr := framed(img_path, 72)
	var pic := fr.get_child(0) as TextureRect
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# gold frame around the portrait (border kept outside the picture)
	var gf := StyleBoxFlat.new()
	gf.bg_color = Color("#2a2018")
	gf.border_color = Color("#f2b03a")
	gf.set_border_width_all(3)
	gf.set_corner_radius_all(4)
	gf.set_content_margin_all(4)
	gf.shadow_color = Color(0, 0, 0, 0.5)
	gf.shadow_size = 3
	fr.add_theme_stylebox_override("panel", gf)
	var shine := ReferenceRect.new()   # thin light inner line, like the gold plates
	shine.border_color = Color("#ffe6a0")
	shine.border_width = 1.0
	shine.editor_only = false
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.add_child(shine)
	h.add_child(fr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ht := head(title, 20)
	ht.autowrap_mode = TextServer.AUTOWRAP_OFF   # one line; shrinks to fit beside the X
	ht.add_theme_font_size_override("font_size", 17 if title.length() <= 13 else 14)
	ht.clip_text = true   # never pushes the window wider than the screen
	v.add_child(_x_room(ht, false))
	v.add_child(lbl(quote, 15, DIM))
	h.add_child(v)
	return h

func _gold_line() -> Control:
	return money("gold", "%s gold" % _commas(int(Data.S["gold"])), 16, GOLD)

func v_bag() -> void:
	panel = "bag"
	var S = Data.S
	if sel != "" and Data.find_item(sel).is_empty():
		sel = ""
	var f := Data.find_item(sel) if sel != "" else {}
	begin_win(true)
	var left := VBoxContainer.new()
	left.add_child(head_icon("Bag", "res://assets/icons/bag_side.png"))
	left.add_child(lbl("Equipped", 14, DIM))
	# four equal slots, each with its name underneath; empty ones show a faint outline icon
	var eqr := HBoxContainer.new()
	eqr.add_theme_constant_override("separation", 8)
	var slot_icon := {"weapon": "sword_0", "armor": "body_armor_0", "helm": "helm_0", "charm": "accessory_0"}
	for k in Data.SLOT_ORDER:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		if S["eq"].get(k) != null:
			col.add_child(cell(S["eq"][k], v_bag, ""))
		else:
			var e := PanelContainer.new()
			e.custom_minimum_size = Vector2(58, 58)
			e.add_theme_stylebox_override("panel", sb("#141821", "#3a3f4e", 2, 8))
			var ic := img("res://assets/icons/%s.png" % slot_icon[k], 36)
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			ic.modulate = Color(1, 1, 1, 0.22)
			e.add_child(ic)
			col.add_child(e)
		var nl := lbl(Data.SLOTS[k], 11, DIM, null, false)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.custom_minimum_size.x = 58
		col.add_child(nl)
		eqr.add_child(col)
	left.add_child(eqr)
	left.add_child(lbl("Pack %d/%d" % [S["inv"].size(), Data.PACKMAX] + (" · empty, win duels for loot" if S["inv"].is_empty() else ""), 14, DIM))
	if S["inv"].size() > 0:
		var pr := HFlowContainer.new()
		for it in S["inv"]:
			pr.add_child(cell(it, v_bag))
		left.add_child(pr)
	left.add_child(_gem_pouch())
	left.add_child(lbl("Materials (the Blacksmith repairs weapons with them)", 14, DIM))
	left.add_child(_mat_row(S.get("mats", {})))
	if Data.whets() > 0:
		left.add_child(lbl("Whetstones ×%d: pick a weapon to sharpen it (+%d durability)" % [Data.whets(), Data.WHET_DUR], 14, DIM))
	left.add_child(lbl("Forge at the Smith · sell at the Shop", 13, DIM))
	var right := VBoxContainer.new()
	if not f.is_empty():
		right.add_child(tip_card(f["it"], null if f["eq"] else S["eq"].get(f["it"]["slot"])))
		if f["it"]["slot"] == "weapon" and Data.whets() > 0:
			right.add_child(_whet_btn(str(f["it"]["id"])))
		if not f["eq"]:
			var id := str(f["it"]["id"])
			var can := Data.can_equip(f["it"])
			right.add_child(btn("Equip" if can else "Needs level %d" % Data.req_lvl(f["it"]), _equip_from_bag.bind(id), "grn", not can))
	else:
		right.add_child(box("Tap an item to see its details."))
	add(_split(left, right))
	add(btn("Close", close_win, "alt"))

var hero_pg: Control = null

func v_hero() -> void:
	if is_instance_valid(hero_pg):
		hero_pg.refresh()
		return
	panel = "hero"
	begin_win(false)
	win.visible = false
	# Yahya's Hero page (Dec 26): built from his parts on one screen, over the
	# player's civilization scene
	var pg = load("res://scripts/hero_page.gd").new()
	var scene := LobbyBg.new()
	scene.civ = String(Data.S.get("civ", "arabia"))
	pg.bg = scene
	pg.state_cb = _hero_state
	pg.pick.connect(_hero_pick)
	overlay.add_child(pg)
	hero_pg = pg

## The sign-in screen (Yahya, Dec 26): Google, Apple or a Crown 96 account. For now
## it opens only from the dev switch (-- --ui-try page=v_login) and is not yet put in
## front of the game: that comes when Google and Apple can answer.
const LOGIN_TERMS := "https://crownbot.app/terms.html"
const LOGIN_PRIVACY := "https://crownbot.app/privacy.html"
var login_pg: Control = null

func v_login() -> void:
	if is_instance_valid(login_pg):
		return
	panel = "login"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/login_page.gd").new()
	pg.version = "v" + String(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	pg.apple_first = OS.get_name() == "iOS"
	pg.pick.connect(_login_pick)
	pg.account.connect(_login_account)
	overlay.add_child(pg)
	login_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _login_off() -> void:
	if is_instance_valid(login_pg):
		login_pg.queue_free()
		win.visible = true
	login_pg = null

func _login_pick(id: String) -> void:
	match id:
		"terms":
			OS.shell_open(LOGIN_TERMS)
		"privacy":
			OS.shell_open(LOGIN_PRIVACY)
		"google":
			login_pg.note("Google sign-in opens soon. Use a Crown 96 account for now.")
		"apple":
			login_pg.note("Apple sign-in opens soon. Use a Crown 96 account for now.")

func _login_account(what: String, email: String, pw: String) -> void:
	var done := func(err: String):
		if not is_instance_valid(login_pg):
			return
		if err != "":
			login_pg.note(err)
		elif what == "reset":
			login_pg.note("We sent a letter to your email to pick a new password.", true)
		else:
			login_pg.note("Welcome!", true)
			await get_tree().create_timer(0.6).timeout
			if is_instance_valid(login_pg):
				close_win()
			_acct_sync()
	match what:
		"register":
			Social.account_register(email, pw, done)
		"reset":
			Social.account_reset(email, done)
		_:
			Social.account_login(email, pw, done)

# ---------------------------------------------------------------- account (Dec 27)
## Sign-in is asked for before the game opens (Yahya, Dec 26: forced, no guest).
## Stays off until Email/Password is switched on in the Firebase console and
## Google / Apple sign-in work: with it on, nobody passes the login screen.
const LOGIN_GATE := false
const SAVE_BACKUP := "user://save_before_account.json"
var acct_busy := false
var acct_test := false
var _acct_pushed := ""
var _acct_next := 0.0

func _login_gate(args: PackedStringArray) -> bool:
	if "gate" in args:
		return true
	return LOGIN_GATE and not _dev_run(args)

func _acct_line() -> String:
	if Social.signed_in():
		return "Signed in as %s. Your kingdom is saved to this account." % Social.account_email()
	return "Not signed in. Your kingdom lives only on this phone."

func _save_text() -> String:
	if not FileAccess.file_exists(Data.SAVE_PATH):
		return ""
	return FileAccess.get_file_as_string(Data.SAVE_PATH)

## Settings > Account: who is signed in, link, sign out, delete.
func v_account() -> void:
	panel = "account"
	begin_win(false)
	add(head("Account"))
	add(lbl(_acct_line(), 15, DIM))
	if Social.signed_in():
		var r := row()
		r.add_child(btn("Sign out", _acct_ask_out, "alt"))
		r.add_child(btn("Delete account", _acct_ask_delete, "red"))
		add(r)
		add(lbl("Sign out keeps your kingdom on the server. Another player can then sign in on this phone.", 13, DIM))
	else:
		var r := row()
		r.add_child(btn("Sign in or create account", v_login))
		add(r)
		add(lbl("Google and Apple sign-in open soon.", 13, DIM))
	var rb := row()
	rb.add_child(btn("Back", v_settings, "alt"))
	add(rb)

func _acct_ask_out() -> void:
	panel = "confirm"
	begin_win(false)
	add(head("Sign out?"))
	add(lbl("Your kingdom is saved to %s first, then this phone goes back to the sign-in screen." % Social.account_email(), 15, DIM))
	var r := row()
	r.add_child(btn("Sign out", _acct_out))
	r.add_child(btn("Cancel", v_settings, "alt"))
	add(r)

func _acct_out() -> void:
	if acct_busy:
		return
	acct_busy = true
	toast("Saving your kingdom...")
	Data.save_game()
	var text := _save_text()
	var leave := func(ok: bool):
		acct_busy = false
		if not ok:
			# never drop a kingdom the server did not take
			toast("Could not reach the server. Connect to the internet to sign out.")
			v_settings()
			return
		Data.wipe()
		Social.account_sign_out()
		_acct_pushed = ""
		_acct_restart()
	if text == "":
		leave.call(true)
	else:
		Social.save_push(text, leave)

func _acct_ask_delete() -> void:
	panel = "confirm"
	begin_win(false)
	add(head("Delete account?", 20))
	add(lbl("This deletes the account %s, its saved kingdom, your profile, name and the messages you sent. It cannot be undone." % Social.account_email(), 14, Color("#ff8a80")))
	var r := row()
	r.add_child(btn("Delete forever", _acct_delete, "red"))
	r.add_child(btn("Cancel", v_settings, "alt"))
	add(r)

func _acct_delete() -> void:
	if acct_busy:
		return
	acct_busy = true
	toast("Deleting...")
	Social.delete_my_data(func(ok: bool):
		acct_busy = false
		if not ok:
			toast("Could not reach the server. Try again later.")
			v_settings()
			return
		Data.wipe()
		Social.account_sign_out()
		_acct_pushed = ""
		_acct_restart())

## Dev: two accounts on one phone, by numbers (offline pretend server).
## godot --path . -- --acct-test [shot]
func _acct_test(shot: bool) -> void:
	acct_test = true
	await get_tree().create_timer(0.5).timeout
	Social.reset()
	Data.wipe()
	Data.new_hero("Zara", "knight")
	Data.S["gold"] = 111
	Data.save_game()
	var out := []
	var step := func(): await get_tree().create_timer(3.5 if Social.online_mode() else 0.2).timeout
	Social.account_register("a@test.dev", "secret1", func(_e): pass)
	_acct_sync()
	await step.call()
	out.append("a_saved=%s" % str((Social.st.get("mock_saves", {}) as Dictionary).has("a@test.dev")))
	Data.S["gold"] = 222
	if shot:
		v_settings()
		await get_tree().create_timer(0.4).timeout
		await _shot("acct_settings", true)
		v_account()
		await get_tree().create_timer(0.4).timeout
		await _shot("acct_panel", true)
		_acct_ask_delete()
		await get_tree().create_timer(0.4).timeout
		await _shot("acct_delete", true)
	_acct_out()
	await step.call()
	out.append("out_hero=%s signed=%s" % [str(Data.S != null), str(Social.signed_in())])
	if shot:
		v_account()
		await get_tree().create_timer(0.4).timeout
		await _shot("acct_panel_out", true)
	Social.account_register("b@test.dev", "secret2", func(_e): pass)
	_acct_sync()
	await step.call()
	out.append("b_hero=%s" % str(Data.S != null))
	Data.new_hero("Bilal", "knight")
	Data.S["gold"] = 5
	_acct_out()
	await step.call()
	Social.account_login("a@test.dev", "secret1", func(_e): pass)
	_acct_sync()
	await step.call()
	out.append("a_back=%s gold=%s" % [String(Data.S["name"]) if Data.S != null else "none", str(Data.S["gold"]) if Data.S != null else "-"])
	_acct_out()
	await step.call()
	Social.account_login("b@test.dev", "secret2", func(_e): pass)
	_acct_sync()
	await step.call()
	out.append("b_back=%s gold=%s" % [String(Data.S["name"]) if Data.S != null else "none", str(Data.S["gold"]) if Data.S != null else "-"])
	_acct_delete()
	await step.call()
	out.append("deleted_hero=%s signed=%s" % [str(Data.S != null), str(Social.signed_in())])
	print("ACCT ", " ".join(out))
	get_tree().quit()

## Start the game again from its first screen (after the account changed).
func _acct_restart() -> void:
	if acct_test:
		return
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

## After a sign-in: bring this account's kingdom to the phone, or, for a new
## account, send the kingdom on the phone up to it.
func _acct_sync(first_try := true) -> void:
	Social.save_pull(_acct_pulled.bind(first_try))

func _acct_pulled(state: String, text: String, first_try: bool) -> void:
	if state == "none":
		_acct_push()
		return
	if state != "found":
		# the connection was not ready yet: one more try a little later
		if first_try:
			get_tree().create_timer(3.0).timeout.connect(_acct_sync.bind(false))
		return
	if text == "" or text == _save_text():
		_acct_pushed = text
		return
	if FileAccess.file_exists(Data.SAVE_PATH):
		# the phone's own kingdom is set aside, not thrown away
		DirAccess.copy_absolute(Data.SAVE_PATH, SAVE_BACKUP)
	var f := FileAccess.open(Data.SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()
	_acct_pushed = text
	Data.S = null
	Data.load_game()
	_acct_restart()

func _acct_push() -> void:
	if not Social.signed_in() or Data.S == null:
		return
	Data.save_game()
	var text := _save_text()
	if text == "" or text == _acct_pushed:
		return
	Social.save_push(text, func(ok: bool):
		if ok:
			_acct_pushed = text)

## Every 90 s a changed save goes up to the account.
func _acct_tick(delta: float) -> void:
	_acct_next -= delta
	if _acct_next > 0.0:
		return
	_acct_next = 90.0
	if not acct_busy and view == "hub":
		_acct_push()

func _hero_off() -> void:
	if is_instance_valid(hero_pg):
		hero_pg.queue_free()
		win.visible = true
	hero_pg = null

func _hero_state() -> Dictionary:
	var S = Data.S
	var p: Dictionary = Social.me()
	var cv: Dictionary = Data.civ(String(S.get("civ", "")))
	var rk: Dictionary = Online.rank
	if not rk.is_empty():
		S["arena_seen"] = {"w": int(rk.get("w", 0)), "tier": Online.tier_name(rk), "tier_idx": int(rk.get("tier_idx", 0))}
	var seen: Dictionary = S.get("arena_seen", {})
	var md: Dictionary = S.get("medals", {})
	var medals := []
	for kind in ["boss", "civ"]:
		var c1 := int(md.get(kind + "_1", 0))
		var c2 := int(md.get(kind + "_2", 0))
		var c3 := int(md.get(kind + "_3", 0))
		medals.append(["World Boss" if kind == "boss" else "Civilization War", "x%d" % (c1 + c2 + c3), "1st %d · 2nd %d · 3rd %d" % [c1, c2, c3]])
	medals.append(["Arena Rank", String(seen.get("tier", "Unranked")), "%d wins" % int(seen.get("w", 0))])
	var s := Data.stats()
	return {"gold": _short(int(S["gold"])), "gems": str(Store.gems()), "name": String(p["name"]),
		"face": Social.icon_path(String(p["icon"])), "cloth": Color(String(cv.get("c", "#8a6a3a"))).lightened(0.12),
		"facts": [["Name", String(p["name"])], ["Civilization", String(cv.get("n", "None"))], ["Power", _num(Data.power())],
			["Level", str(int(p["lvl"]))], ["Arena wins", str(int(seen.get("w", 0)))], ["Best boss damage", _num(int(S.get("boss_best", 0)))]],
		"medals": medals,
		"stats": [["Health", s["hp"]], ["Attack", s["atk"]], ["Defense", s["def"]], ["Crit chance", "%d%%" % s["crit"]],
			["Crit damage", "+%d%%" % s["cd"]], ["Gold find", "+%d%%" % s["gold"]], ["XP gain", "+%d%%" % s["xp"]],
			["Life steal", "%d%%" % s["leech"]], ["Skill damage", "+%d%%" % s["skill"]], ["Guard strength", "+%d%%" % s["guard"]],
			["Starting energy", 2 + s["start"]], ["Potions", "%d/%d" % [int(S["potions"]), Data.POTMAX]]]}

func _hero_pick(id: String) -> void:
	Sfx.play("click")
	match id:
		"back": close_win()
		"gold", "gems": _open_shop()
		"stats": v_hero_stats()
		"commander": v_cmdr()
		"stickers": v_stickers()
		"mail": v_mail()
		"chat": v_chat()
		"edit_profile": v_profile()
		"wardrobe": v_wardrobe()
		"victory_poses": v_poses()
		"settings": v_settings()
		"how_to_play": v_help()

## A page button drawn as an icon with its name under it. Own art, when Yahya
## sends it: assets/art/profile/btn_<name>.png (name in lower case, _ for spaces).
func _icon_tile(text: String, icon: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	var own := PROFILE_ART + "btn_%s.png" % text.to_lower().replace(" ", "_")
	b.icon = tex(own if ResourceLoader.exists(own) else icon)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 58)
	b.add_theme_font_override("font", F_BODY)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Color("#fbe9c4"))
	b.add_theme_color_override("font_outline_color", Color("#2a1608"))
	b.add_theme_constant_override("outline_size", 3)
	b.set_meta("hs", true)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 96
	b.focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.14)
	lit.set_corner_radius_all(10)
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(_on_btn.bind(cb))
	return b

## The hero's battle numbers in a grid.
func _stats_grid(cols: int, px: int) -> GridContainer:
	var S = Data.S
	var s := Data.stats()
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 7)
	var L := [["Health", s["hp"]], ["Attack", s["atk"]], ["Defense", s["def"]], ["Crit chance", "%d%%" % s["crit"]], ["Crit damage", "+%d%%" % s["cd"]],
		["Gold find", "+%d%%" % s["gold"]], ["XP gain", "+%d%%" % s["xp"]], ["Life steal", "%d%%" % s["leech"]], ["Skill damage", "+%d%%" % s["skill"]],
		["Guard strength", "+%d%%" % s["guard"]], ["Starting energy", 2 + s["start"]], ["Potions", "%d/%d" % [int(S["potions"]), Data.POTMAX]]]
	for pair in L:
		var hb := HBoxContainer.new()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := lbl(pair[0], px, DIM, null, false)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(a)
		hb.add_child(lbl(str(pair[1]), px, Color("#ffe7a8"), null, false))
		g.add_child(hb)
	return g

## Behind the profile's Stats button: the numbers in full, the class skill, the
## commander, second class and rebirth, the signature weapon and the cloud save.
func v_hero_stats() -> void:
	panel = "hero"
	var S = Data.S
	begin_win(false)
	add(head("Stats"))
	var sc := PanelContainer.new()
	sc.add_theme_stylebox_override("panel", Frames.card())
	sc.add_child(_stats_grid(2, 15))
	add(sc)
	add(box("Skill [color=#f2b03a]%s[/color]: %s\nStrong against [color=#8fe08a]%s[/color], weak to [color=#ff7a66]%s[/color]." % [Data.CL[S["cls"]]["sk"], Data.CL[S["cls"]]["skd"], Data.CL[Data.BEATS[S["cls"]]]["n"], Data.CL[Data.LOSES[S["cls"]]]["n"]]))
	_hero_commander()
	_hero_progression()
	_hero_sword()
	add(social.play_box())
	add(btn("Back", v_hero, "alt"))

## The profile board (Yahya, Dec 26): the civilization's banner with the avatar on
## the left, the facts in a grid, and three medal tiles with their counts: top-three
## finishes in the World Boss and the Civilization War (Data.S["medals"], counted
## when an event prize is claimed) and the Arena rank. `p` = Social.me() or the
## profile being edited. Shared by the Hero page and Edit profile.
## Yahya's profile art (tools/button_from_gemini.py; the banner split into cloth + gold trim).
const PROFILE_ART := "res://assets/art/profile/"

func profile_board(p: Dictionary, own: bool) -> Control:
	var S = Data.S
	var cv: Dictionary = Data.civ(String(S.get("civ", "")))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var plate := StyleBoxTexture.new()
	plate.texture = tex(PROFILE_ART + "cell.png")
	plate.set_texture_margin_all(14)
	plate.texture_margin_left = 18
	plate.texture_margin_right = 18
	plate.content_margin_left = 12
	plate.content_margin_right = 10
	plate.content_margin_top = 9
	plate.content_margin_bottom = 9
	# left: Yahya's hanging banner (cloth tinted with the civilization's colour), the
	# avatar in its round frame, the name on the cloth under it
	var ban := Control.new()
	ban.custom_minimum_size = Vector2(139, 210)
	ban.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for layer in ["cloth", "trim"]:
		var bt := TextureRect.new()
		bt.texture = tex(PROFILE_ART + "banner_%s.png" % layer)
		bt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bt.stretch_mode = TextureRect.STRETCH_SCALE
		bt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if layer == "cloth":
			bt.modulate = Color(String(cv.get("c", "#8a6a3a"))).lightened(0.12)
		ban.add_child(bt)
	# the portrait alone, cut round: the banner's own ring is its frame (no second frame on top)
	var av := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("#2a1f3a")
	rs.set_corner_radius_all(28)
	rs.anti_aliasing_size = 1.0
	av.add_theme_stylebox_override("panel", rs)
	av.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	av.size = Vector2(56, 56)
	av.position = Vector2(139 * 0.5 - 28, 210 * 0.39 - 28)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ap := TextureRect.new()
	ap.texture = tex(Social.icon_path(String(p["icon"])))
	ap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(ap)
	ban.add_child(av)
	ban.move_child(av, 1)  # under the gold ring, over the cloth
	var nm := lbl(String(p["name"]), 14, Color("#fff3d0"), F_HEAD_B, false)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.add_theme_color_override("font_outline_color", Color("#2a1608"))
	nm.add_theme_constant_override("outline_size", 4)
	nm.position = Vector2(22, 210 * 0.60)
	nm.size = Vector2(139 - 44, 22)
	ban.add_child(nm)
	h.add_child(ban)
	# right: facts grid, then the medals
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	var rk: Dictionary = Online.rank
	if not rk.is_empty():
		S["arena_seen"] = {"w": int(rk.get("w", 0)), "tier": Online.tier_name(rk), "tier_idx": int(rk.get("tier_idx", 0))}
	var seen: Dictionary = S.get("arena_seen", {})
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for f in [["Name", String(p["name"])], ["Civilization", String(cv.get("n", "None"))], ["Power", _num(Data.power())],
			["Level", str(int(p["lvl"]))], ["Arena wins", str(int(seen.get("w", 0)))], ["Best boss damage", _num(int(S.get("boss_best", 0)))]]:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cell.custom_minimum_size.y = 52
		cell.add_theme_stylebox_override("panel", plate)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 0)
		cvb.add_child(lbl(String(f[0]), 11, DIM, null, false))
		var val := lbl(String(f[1]), 15, Color("#ffe7a8"), null, false)
		val.clip_text = true
		cvb.add_child(val)
		cell.add_child(cvb)
		g.add_child(cell)
	right.add_child(g)
	var md: Dictionary = S.get("medals", {})
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 6)
	for t in [["World Boss", PROFILE_ART + "medal_boss.png", "boss"], ["Civilization War", PROFILE_ART + "medal_civ.png", "civ"], ["Arena Rank", PROFILE_ART + "medal_arena.png", "arena"]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tile.custom_minimum_size.y = 66
		tile.add_theme_stylebox_override("panel", plate)
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		if ResourceLoader.exists(String(t[1])):
			var ti := img(String(t[1]), 48)
			ti.custom_minimum_size = Vector2(42, 48)
			ti.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			ti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			th.add_child(ti)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		tv.add_child(lbl(String(t[0]), 12, DIM, null, false))
		var kind := String(t[2])
		if kind == "arena":
			tv.add_child(lbl(String(seen.get("tier", "Unranked")), 14, GOLD, F_HEAD_B, false))
			tv.add_child(lbl("%d wins" % int(seen.get("w", 0)), 11, INK, null, false))
		else:
			var c1 := int(md.get(kind + "_1", 0))
			var c2 := int(md.get(kind + "_2", 0))
			var c3 := int(md.get(kind + "_3", 0))
			tv.add_child(lbl("x%d" % (c1 + c2 + c3), 15, GOLD, F_HEAD_B, false))
			tv.add_child(lbl("1st %d · 2nd %d · 3rd %d" % [c1, c2, c3], 11, INK, null, false))
		th.add_child(tv)
		tile.add_child(th)
		tiles.add_child(tile)
	right.add_child(tiles)
	var bio := String(p.get("bio", ""))
	if bio != "":
		right.add_child(lbl("“%s”" % bio, 13, Color("#e6dcff")))
	elif own:
		right.add_child(lbl("No bio yet. Tap Edit profile to write one.", 12, DIM))
	h.add_child(right)
	return h

## Hero window: civilization + commander, changeable from account level Data.CMDR_LVL.
func _hero_commander() -> void:
	var S = Data.S
	var cv: Dictionary = Data.civ(String(S.get("civ", "")))
	if cv.is_empty():
		return
	var id := String(S.get("cmdr", ""))
	var nm := Data.cmdr_name(id) if id != "" else String(Data.CL[S["cls"]]["n"])
	add(box("Civilization [color=#f2b03a]%s[/color] · Commander [color=#f2b03a]%s[/color]" % [cv["n"], nm]))
	if Data.cmdr_can_change():
		var opts := Data.commanders(String(S["civ"])).filter(func(m): return m["cls"] == S["cls"] and m["id"] != id)
		if not opts.is_empty():
			add(btn("Change commander", v_cmdr, "alt"))
	else:
		add(lbl("You can change your commander at account level %d." % Data.CMDR_LVL, 13, DIM))

## Change commander (account level 10+): same civilization and class, so moves,
## weapons and skills stay as they are.
func v_cmdr() -> void:
	panel = "cmdr"
	begin_win(false)
	var S = Data.S
	add(head("Change commander", 18))
	for m in Data.commanders(String(S["civ"])):
		if m["cls"] != S["cls"]:
			continue
		var on: bool = String(m["id"]) == String(S.get("cmdr", ""))
		var b := btn(String(m["n"]) + ("  (current)" if on else ""), _set_cmdr.bind(String(m["id"])), "alt" if on else "gold")
		b.disabled = on
		b.custom_minimum_size.y = 46
		add(b)
	add(btn("Back", v_hero, "alt"))

func _set_cmdr(id: String) -> void:
	Data.S["cmdr"] = id
	Data.save_game()
	Look.clear_cache()
	toast("Your new commander takes the field.", 3.0)
	v_hero()

## Armory: signature weapons for every class ------------------------------
const SWORD_ST := {"atk": "Attack", "hp": "Health", "def": "Defense", "crit": "Critical chance", "cd": "Critical damage",
	"leech": "Life steal", "skill": "Skill damage", "guard": "Guard strength", "start": "Starting energy", "gold": "Gold find"}
var arm_cls := ""

## Tiles of a class's signature weapons, then the card of the selected one with < > arrows.
## lvl: hero level used for the numbers. cls: whose weapons (default: the class being created).
func _sword_picker(lvl: int, cb: Callable, cls := "", title := "") -> void:
	if cls == "":
		cls = pick_cls
	var list: Array = Data.arm_list(cls)
	if title != "":
		add(lbl(title, 16, GOLD))
	if cls in Data.ARM_HIDDEN:
		# being redrawn (Yahya, Dec 13): no tiles until the new art is in
		add(lbl("New %s are being forged. Coming soon." % Data.ARM_KIND[cls].to_lower(), 15, GOLD))
		return
	var g := GridContainer.new()
	var square: bool = cls == "shooters"   # bows are drawn diagonally in square tiles
	g.columns = 4 if square else (7 if list.size() > 8 else 8)
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var in_game: bool = Data.S != null and view != "title"
	var cur := 0
	for i in list.size():
		var w: Dictionary = list[i]
		var id := String(w["id"])
		var on := id == draft_sword
		if on:
			cur = i
		var owned: bool = not in_game or Data.arm_owned(id)
		var carried: bool = in_game and Data.sig_id(cls) == id
		var b := Button.new()
		b.custom_minimum_size = Vector2(76, 76) if square else Vector2(42 if g.columns == 7 else 38, 92)
		b.tooltip_text = String(w["n"])
		var col := Color(String(w["c"]))
		var bg := "#%s" % col.darkened(0.78).to_html(false) if on else "#11141c"
		var edge := "#f2b03a" if on else ("#6fd09a" if carried else "#2c3242")
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb(bg, edge, 2, 4))
		var ic := img(Data.arm_icon(w), 84)
		ic.custom_minimum_size = Vector2.ZERO
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 4; ic.offset_right = -4; ic.offset_top = 5; ic.offset_bottom = -5
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if not owned:
			ic.modulate = Color(0.3, 0.3, 0.36)
		elif not on:
			ic.modulate = Color(0.82, 0.82, 0.86)
		b.add_child(ic)
		if in_game and not owned:
			var lk := lbl("?", 16, DIM, null, false)
			lk.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			lk.position = Vector2(-4, -12)
			b.add_child(lk)
		elif carried:
			var dot := ColorRect.new()
			dot.color = GOOD
			dot.size = Vector2(8, 8)
			dot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			dot.position = Vector2(-12, -12)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(dot)
		b.pressed.connect(_tap_ok.bind(cb.bind(id)))
		g.add_child(b)
	add(g)
	if list.is_empty():
		return
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 14)
	var prev_id := String(list[(cur - 1 + list.size()) % list.size()]["id"])
	var next_id := String(list[(cur + 1) % list.size()]["id"])
	nav.add_child(btn("<", cb.bind(prev_id), "alt"))
	nav.add_child(lbl("%d / %d" % [cur + 1, list.size()], 14, DIM, null, false))
	nav.add_child(btn(">", cb.bind(next_id), "alt"))
	add(_sword_card(list[cur], lvl))
	add(nav)

func _sword_power(w: Dictionary, lvl: int) -> int:
	var p := 0.0
	for k in w["st"]:
		var wt: float = {"atk": 10.0, "hp": 1.0, "def": 5.0, "start": 30.0}.get(k, 2.0)
		p += Data.sword_stat(w, k, lvl) * wt
	return int(roundf(p + (25.0 if w.has("uq") or w.has("el") else 0.0)))

const STAT_SHORT := {"atk": "ATK", "hp": "HP", "def": "DEF", "crit": "CRIT", "cd": "CRIT DMG",
	"leech": "LIFESTEAL", "skill": "SKILL", "guard": "GUARD", "start": "ENERGY", "gold": "GOLD"}

## Small rounded label: "+5 ATK", "FIRE".
func _chip(text: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = col.darkened(0.72)
	st.border_color = col.darkened(0.2)
	st.set_border_width_all(1)
	st.set_corner_radius_all(9)
	st.content_margin_left = 8; st.content_margin_right = 8; st.content_margin_top = 2; st.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", st)
	pc.add_child(lbl(text, 12, col.lightened(0.25), null, false))
	return pc

## Card: big icon, name, civilisation, power bar, stat chips and the special effect.
func _sword_card(w: Dictionary, lvl: int, compact := false) -> Control:
	var col := Color(String(w["c"]))
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	if not compact:
		var ic := img(Data.arm_icon(w), 150)
		ic.custom_minimum_size = Vector2(52, 150)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hb.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	if not compact:
		v.add_child(lbl(String(w["n"]), 18, col.lightened(0.15)))
	var id := String(w["id"])
	var in_game: bool = Data.S != null and view != "title"
	var sub := String(w["civ"]).to_upper()
	if in_game and Data.arm_owned(id):
		var m := Data.mastery(id)
		sub += "   " + "★".repeat(m) + "☆".repeat(Data.MASTERY_MAX - m)
	if not compact:
		v.add_child(lbl(sub, 12, GOLD, null, false))
	# power bar
	var pw := _sword_power(w, lvl)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.max_value = 1.0
	pb.value = clampf(pw / (200.0 * (1.0 + (lvl - 1) * 0.06)), 0.08, 1.0)
	pb.custom_minimum_size = Vector2(0, 10)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color("#0a0c12")
	bgs.set_corner_radius_all(5)
	var fgs := StyleBoxFlat.new()
	fgs.bg_color = col
	fgs.set_corner_radius_all(5)
	pb.add_theme_stylebox_override("background", bgs)
	pb.add_theme_stylebox_override("fill", fgs)
	bar_row.add_child(pb)
	bar_row.add_child(lbl("%d" % pw, 15, Color.WHITE, null, false))
	v.add_child(bar_row)
	# stat chips
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	for k in w["st"]:
		var sv: float = Data.sword_stat(w, k, lvl)
		var pct: bool = k in ["crit", "cd", "leech", "skill", "guard", "gold"]
		chips.add_child(_chip("+%d%s %s" % [int(roundf(sv)), "%" if pct else "", STAT_SHORT.get(k, k)], GOOD))
	if w.has("el"):
		chips.add_child(_chip(String(Data.ELEM[w["el"]]["n"]).to_upper(), Color(String(Data.ELEM[w["el"]]["c"]))))
	v.add_child(chips)
	var fx := rt("[color=#7fb8ff][b]%s[/b][/color]  [color=#c9d6ee]%s[/color]" % [w["fx"], w["fd"]], 13)
	fx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(fx)
	hb.add_child(v)
	pc.add_child(hb)
	return pc

## Hero window box: the carried signature weapon, or a free first pick.
func _hero_sword() -> void:
	var cls := String(Data.S["cls"])
	var w := Data.sig()
	var kind: String = Data.ARM_KIND[cls]
	if not Data.OLD_ARMS:
		add(btn("Open the Armory", v_weapons, "alt"))
		return
	if w.is_empty():
		add(box("[color=#f2b03a]Signature weapon[/color]: %s can carry one of %d %s from the great civilisations. Your first pick is free." % [Data.CL[cls]["n"], Data.arm_list(cls).size(), kind.to_lower()]))
		add(btn("Open the Armory", v_weapons, "grn"))
		return
	add(head("Signature weapon", 14))
	add(_sword_card(w, int(Data.S["lvl"])))
	add(btn("Open the Armory", v_weapons, "alt"))

func _pick_sword_create(id: String) -> void:
	draft_sword = id
	Sfx.play("click")
	_keep_scroll(v_create)

func _pick_arm(id: String) -> void:
	draft_sword = id
	Sfx.play("click")
	_keep_scroll(v_armory)

## Rebuild a window without jumping back to its top.
func _keep_scroll(f: Callable) -> void:
	var y := scroll.scroll_vertical
	f.call()
	await get_tree().process_frame
	await get_tree().process_frame
	scroll.scroll_vertical = y

## Older code paths open the Armory.
func v_swords() -> void:
	v_armory()

## The Armory: weapon list on the left, the chosen weapon on a glowing stage in
## the middle (each weapon enters with its own motion), details on a second page.
var arm_tiles := {}
var arm_right: VBoxContainer
var arm_stage: Control

func _round_sb(bg: String, border: String, r := 24) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(bg)
	st.border_color = Color(border)
	st.set_border_width_all(2)
	st.set_corner_radius_all(r)
	st.anti_aliasing = true
	st.set_content_margin_all(4)
	return st

func v_armory() -> void:
	var S = Data.S
	if panel not in ["armory", "arm_detail"] or arm_cls == "":
		arm_cls = String(S["cls"])
		draft_sword = Data.sig_id(arm_cls)
	if Data.arm_cls(draft_sword) != arm_cls:
		draft_sword = Data.sig_id(arm_cls)
		if draft_sword == "":
			draft_sword = String(Data.arm_list(arm_cls)[0]["id"])
	panel = "armory"
	begin_win(true)
	# title + class tabs (icons only)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	add(head("Armory"))
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	for c in Data.ORDER:
		var on: bool = c == arm_cls
		var t := Button.new()
		t.custom_minimum_size = Vector2(42, 42)
		t.icon = tex("res://assets/icons/%s.png" % c)
		t.expand_icon = true
		t.tooltip_text = String(Data.ARM_KIND[c])
		for stn in ["normal", "hover", "pressed", "focus"]:
			t.add_theme_stylebox_override(stn, _round_sb("#ffffff40" if on else "#ffffff12", "#ffffffcc" if on else "#ffffff30", 21))
		t.pressed.connect(_tap_ok.bind(_arm_tab.bind(c)))
		top.add_child(t)
	add(top)
	var list: Array = Data.arm_shown(arm_cls)
	var own := 0
	for w in list:
		if Data.arm_owned(String(w["id"])):
			own += 1
	add(rt("[color=#d7dce6]%s[/color]  ·  [color=#ffffff]%d/%d[/color]  ·  [color=#f2b03a]◆ %d[/color]" % [String(Data.ARM_KIND[arm_cls]), own, list.size(), int(S["gold"])], 14))
	# body: list | stage
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.custom_minimum_size = Vector2(70, maxf(150.0, vh() - 150.0) if land() else minf(470.0, vh() - 210.0))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	ls.add_child(lv)
	arm_tiles = {}
	for w in list:
		var id := String(w["id"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(62, 84)
		b.tooltip_text = String(w["n"])
		var ic := img(Data.arm_icon(w), 70)
		ic.custom_minimum_size = Vector2.ZERO
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 6; ic.offset_right = -6; ic.offset_top = 5; ic.offset_bottom = -5
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var owned: bool = Data.arm_owned(id)
		if not owned:
			ic.modulate = Color(0.35, 0.36, 0.4, 0.8)
		b.add_child(ic)
		if owned:
			var m := lbl(str(Data.mastery(id)), 11, Color.WHITE, null, false)
			m.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
			m.add_theme_constant_override("outline_size", 4)
			m.position = Vector2(5, 62)
			b.add_child(m)
		else:
			var lk := lbl("?", 18, Color(1, 1, 1, 0.7), null, false)
			lk.position = Vector2(26, 28)
			b.add_child(lk)
		if Data.sig_id(arm_cls) == id:
			var dot := ColorRect.new()
			dot.color = Color("#5fe3b0")
			dot.size = Vector2(8, 8)
			dot.position = Vector2(48, 6)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(dot)
		b.pressed.connect(_tap_ok.bind(_arm_select.bind(id)))
		lv.add_child(b)
		arm_tiles[id] = b
	_arm_tile_styles()
	body.add_child(ls)
	arm_right = VBoxContainer.new()
	arm_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arm_right.add_theme_constant_override("separation", 6)
	body.add_child(arm_right)
	add(body)
	_arm_fill_right(false)
	var sel_b: Control = arm_tiles.get(draft_sword)
	if sel_b != null:
		_arm_scroll_to.call_deferred(ls, sel_b)

func _arm_scroll_to(ls: Variant, b: Variant) -> void:
	await get_tree().process_frame
	if is_instance_valid(ls) and is_instance_valid(b):
		(ls as ScrollContainer).scroll_vertical = int(maxf(0.0, (b as Control).position.y - 60.0))

func _arm_tile_styles() -> void:
	for id in arm_tiles:
		var b: Button = arm_tiles[id]
		if not is_instance_valid(b):
			continue
		var on: bool = id == draft_sword
		var c := Color(String(Data.arm_find(id)["c"]))
		var bg := Color(c, 0.35) if on else Color(1, 1, 1, 0.07)
		var bd := Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.18)
		for stn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(stn, _round_sb("#" + bg.to_html(true), "#" + bd.to_html(true), 14))
		b.scale = Vector2(1.06, 1.06) if on else Vector2.ONE

## Tap a weapon in the list: swap the stage without rebuilding the window.
func _arm_select(id: String) -> void:
	if id == draft_sword:
		v_arm_detail()
		return
	draft_sword = id
	Sfx.play("click")
	_arm_tile_styles()
	_arm_fill_right(true)

func _arm_fill_right(animate: bool) -> void:
	if arm_right == null or not is_instance_valid(arm_right):
		return
	clear(arm_right)
	var w := Data.arm_find(draft_sword)
	if w.is_empty():
		return
	var col := Color(String(w["c"]))
	var nm := lbl(String(w["n"]), 17, col.lightened(0.35), F_HEAD_B)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	nm.add_theme_constant_override("outline_size", 5)
	arm_right.add_child(nm)
	var cv := lbl(String(w["civ"]).to_upper(), 12, Color("#d7dce6"), null, false)
	cv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arm_right.add_child(cv)
	arm_stage = ARM_STAGE.new()
	arm_stage.custom_minimum_size = Vector2(0, maxf(140.0, vh() - 240.0) if land() else minf(300.0, vh() - 400.0))
	arm_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arm_stage.opened.connect(v_arm_detail)
	arm_right.add_child(arm_stage)
	_arm_stage_show.call_deferred(arm_stage, w, animate)
	var pw := lbl("POWER  %d" % _sword_power(w, int(Data.S["lvl"])), 18, Color.WHITE, F_HEAD_B, false)
	pw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arm_right.add_child(pw)
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 8)
	r.add_child(btn("Details", v_arm_detail, "alt"))
	var act := _arm_action(w)
	if act != null:
		r.add_child(act)
	arm_right.add_child(r)
	arm_right.add_child(btn("Back", close_win, "alt"))

func _arm_stage_show(st: Variant, w: Dictionary, animate: bool) -> void:
	await get_tree().process_frame
	if is_instance_valid(st):
		st.show_weapon(tex(Data.arm_icon(w)), w, animate)

## The main action for a weapon: take, buy, carry or train.
func _arm_action(w: Dictionary) -> Button:
	var S = Data.S
	if arm_cls != String(S["cls"]):
		return null
	var id := String(w["id"])
	if Data.one_pick(arm_cls) and Data.sig_id() != id:
		return btn("Chosen once", v_armory, "alt", true)
	if not Data.arm_owned(id):
		var cost := 0 if Data.sig().is_empty() else Data.arm_price(w)
		return btn("Take free" if cost == 0 else "Buy ◆ %d" % cost, _arm_buy.bind(id), "grn", int(S["gold"]) < cost)
	if Data.sig_id() != id:
		return btn("Carry", _arm_carry.bind(id), "grn")
	if Data.mastery(id) < Data.MASTERY_MAX:
		var mc := Data.mastery_cost(id)
		return btn("Train ◆ %d" % mc, _arm_train.bind(id), "red", int(S["gold"]) < mc)
	return btn("Mastered", v_armory, "alt", true)

## Second page: the weapon's story, numbers and every action.
func v_arm_detail() -> void:
	var S = Data.S
	var w := Data.arm_find(draft_sword)
	if w.is_empty():
		v_armory()
		return
	panel = "arm_detail"
	begin_win(true)
	var id := String(w["id"])
	var lvl := int(S["lvl"])
	var col := Color(String(w["c"]))
	var top := HBoxContainer.new()
	var bk := btn("<", v_armory, "alt")
	bk.custom_minimum_size = Vector2(46, 46)
	top.add_child(bk)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tn := lbl(String(w["n"]), 18, col.lightened(0.35), F_HEAD_B)
	tn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	tn.add_theme_constant_override("outline_size", 5)
	tv.add_child(tn)
	var sub := String(w["civ"]).to_upper()
	if Data.arm_owned(id):
		var m := Data.mastery(id)
		sub += "   " + "★".repeat(m) + "☆".repeat(Data.MASTERY_MAX - m)
	tv.add_child(lbl(sub, 12, GOLD, null, false))
	top.add_child(tv)
	add(top)
	var st: Control = ARM_STAGE.new()
	st.custom_minimum_size = Vector2(0, 230)
	add(st)
	_arm_stage_show.call_deferred(st, w, true)
	add(_sword_card(w, lvl, true))
	add(lbl(String(w["d"]), 13, Color("#e4e8ef")))
	var r := row()
	var act := _arm_action(w)
	if act != null:
		r.add_child(act)
	r.add_child(btn("Back", v_armory, "alt"))
	add(r)
	if arm_cls != String(S["cls"]):
		add(lbl("Only %s can carry these." % Data.CL[arm_cls]["n"], 13, DIM))
	elif arm_cls in Data.ONE_PICK:
		add(lbl("Shooters choose their bow once and keep it for good. Mastery: +12%% per level, up to %d." % Data.MASTERY_MAX, 13, DIM))
	else:
		add(lbl("Mastery: +12%% per level, up to %d. Bosses can drop weapons." % Data.MASTERY_MAX, 13, DIM))

func _arm_tab(c: String) -> void:
	arm_cls = c
	draft_sword = Data.sig_id(c)
	if draft_sword == "":
		draft_sword = String(Data.arm_list(c)[0]["id"])
	Sfx.play("click")
	v_armory()

func _arm_buy(id: String) -> void:
	if Data.arm_buy(id):
		Sfx.play("coin")
		toast("%s joins your Armory." % Data.arm_find(id)["n"])
		render_all()
	_arm_refresh()

func _arm_carry(id: String) -> void:
	Data.carry(id)
	Sfx.play("anvil")
	toast("You now carry the %s." % Data.arm_find(id)["n"])
	render_all()
	_arm_refresh()

func _arm_train(id: String) -> void:
	if Data.arm_upgrade(id):
		Sfx.play("anvil")
		toast("Mastery %d: %s" % [Data.mastery(id), Data.arm_find(id)["n"]])
		render_all()
	_arm_refresh()

func _arm_refresh() -> void:
	if panel == "arm_detail":
		_keep_scroll(v_arm_detail)
	else:
		_keep_scroll(v_armory)

## Crowns, active gear sets, second class and Rebirth, shown in the Hero window.
func _hero_progression() -> void:
	var S = Data.S
	var cr := Data.crowns()
	if cr > 0:
		add(box("[color=#ffd24a]♛ %s[/color] · %d crowns · reborn %d times\n[color=#a9a293]Each crown: +3%% Attack and Health, +2%% Defense, +5%% Gold find.[/color]" % [Data.crown_title(), cr, int(S.get("rebirths", 0))]))
	var sets := ""
	for k in Data.SET_ORDER:
		var n := Data.set_count(k)
		if n >= 2:
			sets += "[color=%s]%s %d/4[/color]: %s%s\n" % [Data.SETS[k]["c"], Data.SETS[k]["n"], n, Data.SETS[k]["d2"], (", " + Data.SETS[k]["d4"]) if n >= 4 else ""]
	if sets != "":
		add(box("Set bonuses\n" + sets.strip_edges()))
	var c2 := String(S.get("cls2", ""))
	if int(S["lvl"]) < Data.SECOND_LVL:
		add(lbl("Second class unlocks at level %d." % Data.SECOND_LVL, 14, DIM))
	elif c2 == "":
		add(box("[color=#ffd24a]Choose a second class.[/color] You gain 15% of its base Health, Attack and Defense, and its skill as a second skill (costs 5 energy, key 7). The choice is permanent."))
		var cr2 := row()
		for k in Data.ORDER:
			if k == S["cls"]:
				continue
			var kk: String = k
			var b := btn("%s · %s" % [Data.CL[k]["n"], Data.CL[k]["sk"]], func(): _pick_second(kk), "alt")
			b.icon = tex("res://assets/icons/%s.png" % k)
			cr2.add_child(b)
		add(cr2)
	else:
		add(box("Second class: [color=#f2b03a]%s[/color] · skill [color=#f2b03a]%s[/color] (5 energy, key 7)" % [Data.CL[c2]["n"], Data.CL[c2]["sk"]]))
	if Data.can_rebirth():
		add(box("[color=#ffd24a]♛ Rebirth[/color]: start again from stage 1 and level 1 and gain [color=#ffd24a]%d crowns[/color] that make every future run stronger. You keep your name, class, gems, runes, crowns and looks; gear, gold, skill points and stages reset." % Data.rebirth_crowns()))
		add(btn("Rebirth for %d crowns" % Data.rebirth_crowns(), _confirm_rebirth, "grn"))
	else:
		add(lbl("Rebirth unlocks after stage %d (best so far: %d)." % [Data.REBIRTH_STAGE, int(S["best"])], 14, DIM))

func _pick_second(k: String) -> void:
	if not Data.can_pick_second():
		return
	Data.S["cls2"] = k
	Data.save_game()
	Sfx.play("win")
	toast("You trained as %s. New skill: %s." % [Data.CL[k]["n"], Data.CL[k]["sk"]])
	v_hero()

var _rebirth_armed := false

func _confirm_rebirth() -> void:
	if not _rebirth_armed:
		_rebirth_armed = true
		toast("Tap Rebirth again to confirm. This resets your gear and stages.")
		get_tree().create_timer(4.0).timeout.connect(func(): _rebirth_armed = false)
		return
	_rebirth_armed = false
	# the level goes back to 1: stickers his levels opened stay his
	var kept: Array = Data.S.get("stickers_own", []).duplicate()
	for k in B3D_SCRIPT.level_stickers(int(Data.S["lvl"])):
		if not kept.has(k):
			kept.append(k)
	Data.S["stickers_own"] = kept
	var g := Data.rebirth()
	Sfx.play("win")
	toast("Reborn! +%d crowns. You are now %s." % [g, Data.crown_title()])
	close_win()
	render_all()

func v_smith() -> void:
	panel = "smith"
	if sel != "" and Data.find_item(sel).is_empty():
		sel = ""
	begin_win(true)
	if smith_tab == "repair":
		_smith_repair(Data.find_item(sel) if sel != "" else {})
		return
	if smith_tab == "smelt":
		_smith_smelt(Data.find_item(sel) if sel != "" else {})
		return
	var items: Array = Data.all_items()
	if sel == "" and not items.is_empty():
		var w = Data.S["eq"].get("weapon")
		sel = str((w if w != null else items[0])["id"])
	var f := Data.find_item(sel) if sel != "" else {}
	var cols := _smith_layout(items, "Your gear", "You have no gear to forge.", f)
	var center: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	if f.is_empty():
		center.add_child(_smith_hint("Pick an item to forge or to socket a rune."))
	else:
		var it: Dictionary = f["it"]
		var c := Data.forge_cost(it)
		var maxed := int(it["plus"]) >= 10
		var id := str(it["id"])
		center.add_child(_smith_need("Forge level %d/10" % int(it["plus"]), {}, 0 if maxed else c))
		var fb := btn("Fully forged" if maxed else "Forge +%d" % (int(it["plus"]) + 1), func(): _forge(id), "red", maxed or int(Data.S["gold"]) < c)
		_smith_big(fb)
		center.add_child(fb)
		center.add_child(_smith_note("Every hammer stroke adds 12% to the item's stats."))
		right.add_child(tip_card(it))
		if it["slot"] == "weapon":
			var ic := Data.imbue_cost()
			right.add_child(lbl("Imbue an element (+35%% against foes weak to it) · %d gold" % ic, 13, DIM))
			var ir := HFlowContainer.new()
			for el in Data.ELEM_ORDER:
				if el == String(it.get("el", "")):
					continue
				var ee: String = el
				var ib := btn("Imbue %s" % Data.ELEM[el]["n"], func(): _imbue(id, ee), "alt", int(Data.S["gold"]) < ic)
				ib.add_theme_color_override("font_color", Color(Data.ELEM[el]["c"]))
				ir.add_child(ib)
			right.add_child(ir)
		var socks: Array = it.get("sock", [])
		for i in socks.size():
			var gems := _owned_gems()
			if gems.is_empty():
				break
			right.add_child(lbl("Socket %d: %s" % [i + 1, "empty" if String(socks[i]) == "" else Data.gem_name(socks[i]) + " (replacing destroys it)"], 13, DIM))
			var gr := HFlowContainer.new()
			var sc := Data.socket_cost(it)
			for g in gems:
				var gg: String = g
				var si: int = i
				var gb := btn("%s · %d" % [Data.gem_name(gg), sc], func(): _socket(id, si, gg), "alt", int(Data.S["gold"]) < sc)
				gb.icon = tex(Data.gem_icon(gg))
				gr.add_child(gb)
			right.add_child(gr)
	var cr := HFlowContainer.new()
	for g in _owned_gems():
		if Data.gem_count(g) >= 3 and Data.gem_tier(g) < 2:
			var gg2: String = g
			var cc := Data.combine_cost(gg2)
			var cb := btn("Combine 3 %s · %d" % [Data.gem_name(gg2), cc], func(): _combine(gg2), "alt", int(Data.S["gold"]) < cc)
			cb.icon = tex(Data.gem_icon(gg2))
			cr.add_child(cb)
	if cr.get_child_count() > 0:
		right.add_child(lbl("Rune cutting: three runes of a kind become one of the next tier.", 13, DIM))
		right.add_child(cr)

# ---------- the Smith page layout (Yahya, Dec 18: like his forge references) ----------
## Tabs across the top; the item list on the left with a column of slot filters;
## the chosen item big in front of the glowing forge in the middle, with what it
## needs and one big button under it; the item's details on the right.
## Returns [center box, right box] for the tab to fill. Art from Yahya's Gemini
## sheets in assets/art/smith/ when it exists (prompts: SMITH_PAGE_PROMPTS.md).
const SMITH_ART := "res://assets/art/smith/"
func _smith_layout(items: Array, list_title: String, empty_msg: String, f: Dictionary, cell_extra := Callable()) -> Array:
	win.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add(_seg_tabs([["forge", "Forge", "res://assets/icons/ui_anvil.png"], ["repair", "Repair", "res://assets/icons/icon_repair.png"], ["smelt", "Smelt", "res://assets/icons/icon_smelt.png"]], smith_tab, _smith_set_tab, SMITH_ART + "tab_"))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	add(body)
	# --- left: slot filters + the item grid ---
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _smith_panel())
	lp.custom_minimum_size.x = 250
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lp.add_child(lv)
	var lt := lbl(list_title, 15, Color("#ffe7a8"), F_BODY, false)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(lt)
	var lh := HBoxContainer.new()
	lh.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lh.add_theme_constant_override("separation", 6)
	lv.add_child(lh)
	var fc := VBoxContainer.new()
	fc.add_theme_constant_override("separation", 0)
	for sk in ["", "weapon", "helm", "armor", "charm"]:
		fc.add_child(_smith_slot_btn(sk))
	lh.add_child(fc)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	ls.add_child(g)
	lh.add_child(ls)
	var shown := 0
	for it in items:
		if smith_slot != "" and String(it["slot"]) != smith_slot:
			continue
		var c := cell(it, v_smith, "ON" if Data.find_item(str(it["id"]))["eq"] else "")
		_smith_frame_cell(c, it)
		if cell_extra.is_valid():
			cell_extra.call(c, it)
		g.add_child(c)
		shown += 1
	if shown == 0:
		var el := lbl(empty_msg if smith_slot == "" else "None of this kind.", 13, DIM)
		el.custom_minimum_size.x = 150
		lh.add_child(el)
	body.add_child(lp)
	# --- centre: the item in front of the forge, then needs and the button ---
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 6)
	center.add_child(_smith_stage(f))
	body.add_child(center)
	# --- right: details ---
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", _smith_panel())
	rp.custom_minimum_size.x = 280
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rp.add_child(rs)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	rs.add_child(right)
	body.add_child(rp)
	return [center, right]

## Yahya's rarity frame picture behind a Smith grid cell (common, rare, epic, legendary).
const SMITH_RAR_FRAME := ["common", "rare", "epic", "legendary", "legendary"]
func _smith_frame_cell(c: Button, it: Dictionary) -> void:
	var rar := clampi(int(it["rar"]), 0, SMITH_RAR_FRAME.size() - 1)
	var fp := SMITH_ART + "frame_%s.png" % SMITH_RAR_FRAME[rar]
	if not ResourceLoader.exists(fp):
		return
	var st := StyleBoxTexture.new()
	st.texture = tex(fp)
	st.set_content_margin_all(9)
	if rar == 4:
		st.modulate_color = Color(1.0, 0.72, 0.6)   # Ancient Legendary: a redder gold
	for stn in ["normal", "hover", "pressed", "focus"]:
		c.add_theme_stylebox_override(stn, st)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if sel == str(it["id"]):
		var ring := Panel.new()
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_theme_stylebox_override("panel", sb("#00000000", "#fff4c8", 2, 8))
		c.add_child(ring)

func _smith_panel() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#1a0f08d0")
	st.border_color = Color("#8a5a2a")
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(8)
	return st

## A slot filter button: Yahya's icon (assets/art/smith/slot_<kind>.png) or its name.
## Slot filter as a diamond tile (like Yahya's ref): dark when off, glowing gold when chosen.
## Icon = assets/art/smith/slot_<all|weapon|helm|armor|charm>.png (Gemini), else a game icon for now.
const SMITH_SLOT_FALLBACK := {"all": "res://assets/icons/ui_anvil.png", "weapon": "res://assets/icons/sword_3.png",
	"helm": "res://assets/icons/helm_3.png", "armor": "res://assets/icons/body_armor_3.png"}
func _smith_slot_btn(sk: String) -> Button:
	var b := Button.new()
	var on := smith_slot == sk
	var key := sk if sk != "" else "all"
	b.tooltip_text = "All items" if sk == "" else String(Data.SLOTS.get(sk, sk))
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var tile := SMITH_ART + ("slot_tile_on.png" if on else "slot_tile_off.png")
	if ResourceLoader.exists(tile):
		# dark inside behind the hollow diamond frame picture
		b.draw.connect(func():
			var c := b.size * 0.5
			var rr := minf(b.size.x, b.size.y) * 0.36
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr, 0), c + Vector2(0, rr), c + Vector2(-rr, 0)]), Color("#3a2410") if on else Color("#1a110a")))
		var tr := TextureRect.new()
		tr.texture = tex(tile)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
	else:
		b.draw.connect(func():
			var c := b.size * 0.5
			var r := minf(b.size.x, b.size.y) * 0.5 - 3.0
			var dia := func(rr: float) -> PackedVector2Array:
				return PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr, 0), c + Vector2(0, rr), c + Vector2(-rr, 0)])
			if on:
				b.draw_colored_polygon(dia.call(r + 3.0), Color(1.0, 0.75, 0.25, 0.35))
				b.draw_colored_polygon(dia.call(r), Color("#c98a1e"))
				b.draw_colored_polygon(dia.call(r - 4.0), Color("#f2b03a"))
				var o: PackedVector2Array = dia.call(r)
				o.append(o[0])
				b.draw_polyline(o, Color("#ffe6a0"), 2.0)
			else:
				b.draw_colored_polygon(dia.call(r), Color("#1c120a"))
				b.draw_colored_polygon(dia.call(r - 3.0), Color("#2c1d10"))
				var o2: PackedVector2Array = dia.call(r)
				o2.append(o2[0])
				b.draw_polyline(o2, Color("#5a3d20"), 1.5))
	var ip := SMITH_ART + "slot_%s.png" % key
	if not ResourceLoader.exists(ip):
		ip = String(SMITH_SLOT_FALLBACK.get(key, ""))
	if ip != "" and ResourceLoader.exists(ip):
		var ic := TextureRect.new()
		ic.texture = tex(ip)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 14; ic.offset_top = 14; ic.offset_right = -14; ic.offset_bottom = -14
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.modulate = Color.WHITE if on else Color(0.78, 0.66, 0.48)
		b.add_child(ic)
	else:
		# accessory: a small gold amulet drawn in code until the icon arrives
		b.draw.connect(func():
			var c := b.size * 0.5
			var gc := Color("#3b2405") if on else Color("#d9a441")
			b.draw_arc(c + Vector2(0, -6), 8.0, PI * 0.1, PI * 0.9, 16, gc, 2.0)
			b.draw_circle(c + Vector2(0, 5), 7.0, gc)
			b.draw_circle(c + Vector2(0, 5), 4.0, Color("#d0342c")))
	b.pressed.connect(_tap_ok.bind(func():
		smith_slot = sk
		v_smith()))
	return b

## The chosen item big, floating in a glow in front of the forge.
func _smith_stage(f: Dictionary) -> Control:
	var st := Control.new()
	st.custom_minimum_size = Vector2(0, 190)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var halo := SMITH_ART + "halo.png"
	var furn := SMITH_ART + "furnace_sheet.png"
	if ResourceLoader.exists(furn):
		# the furnace mouth burning inside the halo ring (8 frames, looping)
		var sheet: Texture2D = tex(furn)
		var at := AtlasTexture.new()
		at.atlas = sheet
		var fw := sheet.get_width() / 8.0
		at.region = Rect2(0, 0, fw, sheet.get_height())
		var fr := TextureRect.new()
		fr.texture = at
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(fr)
		st.resized.connect(func():
			var d := minf(st.size.x, st.size.y) * 0.64
			fr.size = Vector2(d, d)
			fr.position = st.size * 0.5 - fr.size * 0.5)
		var ftw := fr.create_tween().set_loops()
		ftw.tween_method(func(t: float): at.region = Rect2(floorf(t) * fw, 0, fw, sheet.get_height()), 0.0, 7.999, 0.8)
	if ResourceLoader.exists(halo):
		var hr := TextureRect.new()
		hr.texture = tex(halo)
		hr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(hr)
	else:
		# a soft forge glow drawn in code until the art arrives
		st.draw.connect(func():
			var c := st.size * 0.5
			for i in 10:
				var r := 95.0 * (1.0 - i * 0.08)
				st.draw_circle(c, r, Color(1.0, 0.55 + i * 0.03, 0.15, 0.05 + i * 0.012))
			st.draw_arc(c, 88.0, 0, TAU, 64, Color("#f2b03a"), 2.0))
	if not f.is_empty():
		var it: Dictionary = f["it"]
		var ir := TextureRect.new()
		ir.texture = tex(Data.icon_path(it))
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ir.size = Vector2(130, 130)
		ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(ir)
		# centred on the glow, floating up and down a little
		var place := func(t: float) -> void:
			ir.position = st.size * 0.5 - ir.size * 0.5 + Vector2(0, sin(t) * 5.0)
		st.resized.connect(func(): place.call(0.0))
		var tw := ir.create_tween().set_loops()
		tw.tween_method(place, 0.0, TAU, 2.4)
	return st

## "Materials needed" strip: a title, the materials and the gold under the stage.
func _smith_need(title: String, mats: Dictionary, gold: int, plus := false) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var t := lbl(title, 14, Color("#f3e3c0"), F_BODY, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	if not mats.is_empty():
		h.add_child(_mat_row({}, false, mats) if not plus else _mat_row(mats, true))
	if gold > 0:
		var gh := HBoxContainer.new()
		gh.add_theme_constant_override("separation", 4)
		gh.add_child(img("res://assets/icons/gold.png", 22))
		gh.add_child(lbl(str(gold), 15, GOLD if int(Data.S["gold"]) >= gold else BAD, F_BODY, false))
		h.add_child(gh)
	v.add_child(h)
	var pc := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color("#140a05b8")
	ps.set_corner_radius_all(8)
	ps.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", ps)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.custom_minimum_size.x = 240
	pc.add_child(v)
	return pc

func _smith_big(b: Button) -> void:
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(220, 46)

func _smith_note(t: String) -> Label:
	var l := lbl(t, 12, DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _smith_hint(t: String) -> Control:
	var l := lbl(t, 14, Color("#f3e3c0"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _smith_set_tab(t: String) -> void:
	smith_tab = t
	smith_slot = ""
	if t == "smelt":
		sel = ""
	if t == "repair" and (sel == "" or Data.find_item(sel).is_empty() or Data.find_item(sel)["it"]["slot"] != "weapon"):
		sel = ""
	v_smith()

## Gold segmented tab bar (same look as the Crown Treasury tabs); cb gets the tab id.
func _seg_tabs(tabs_def: Array, cur: String, cb: Callable, art := "") -> Control:
	# art = picture prefix (e.g. SMITH_ART + "tab_") with <art>on.png / <art>off.png plates
	var use_art := art != "" and ResourceLoader.exists(art + "on.png") and ResourceLoader.exists(art + "off.png")
	var seg := PanelContainer.new()
	seg.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if use_art else _tsb(Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.16), 22, 1, -1, 3))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6 if use_art else 2)
	seg.add_child(tabs)
	for tb in tabs_def:
		var on: bool = cur == String(tb[0])
		var b := Button.new()
		b.text = String(tb[1]).to_upper()
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", F_HEAD_B)
		b.add_theme_font_size_override("font_size", 13)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, Color("#3b2405") if on else Color("#e6eaf2"))
		var st: StyleBox = _tsb(TR_GOLD, Color("#ffe6a0"), 19, 1, 3, 4) if on else _tsb(Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), 19, 0, 0, 4)
		if use_art:
			var tx := StyleBoxTexture.new()
			tx.texture = tex(art + ("on.png" if on else "off.png"))
			tx.texture_margin_left = 30
			tx.texture_margin_right = 30
			tx.texture_margin_top = 14
			tx.texture_margin_bottom = 14
			tx.set_content_margin_all(4)
			st = tx
			b.custom_minimum_size = Vector2(0, 44)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(fc, Color("#3b1d05") if on else Color("#f3e3c0"))
		for stn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(stn, st)
		if tb.size() > 2:
			b.icon = tex(String(tb[2]))
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 26)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if String(tb[0]) == "repair" and _smith_alert():
			_badge(b)
		b.pressed.connect(_tap_ok.bind(cb.bind(String(tb[0]))))
		tabs.add_child(b)
	return seg

## Repair tab: weapons with their durability, the materials pouch, and the repair price.
func _smith_repair(f: Dictionary) -> void:
	var weapons := []
	for it in Data.all_items():
		if it["slot"] == "weapon":
			weapons.append(it)
	if f.is_empty() or f["it"]["slot"] != "weapon":
		var w = Data.S["eq"].get("weapon")
		if w == null and not weapons.is_empty():
			w = weapons[0]
		if w != null:
			sel = str(w["id"])
			f = Data.find_item(sel)
	var cols := _smith_layout(weapons, "Your weapons", "You carry no weapon to repair.", f, _dur_strip)
	var center: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	if f.is_empty():
		center.add_child(_smith_hint("You carry no weapon to repair."))
	else:
		var it: Dictionary = f["it"]
		var du := Data.dur(it)
		var id := str(it["id"])
		var dbar := _dur_bar(du)
		dbar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dbar.custom_minimum_size.x = 260
		center.add_child(dbar)
		if du >= Data.DUR_MAX:
			center.add_child(_smith_hint("This weapon is in perfect shape."))
			var fb := btn("Fully repaired", func(): pass, "repair", true)
			_smith_big(fb)
			center.add_child(fb)
		else:
			var c := Data.repair_cost(it)
			center.add_child(_smith_need("Repair to %d/%d needs" % [Data.DUR_MAX, Data.DUR_MAX], c["mats"], int(c["gold"])))
			var b := btn("Repair", func(): _repair(id), "repair", not Data.can_repair(it))
			_smith_big(b)
			center.add_child(b)
			center.add_child(_whet_btn(id))
		right.add_child(tip_card(it))
	right.add_child(lbl("Your materials", 13, DIM))
	right.add_child(_mat_row(Data.S.get("mats", {})))
	right.add_child(lbl("Duels and bosses drop materials. Bosses always give iron and silver.", 12, DIM))

## A thin durability strip along the bottom of an item cell (Repair list).
func _dur_strip(c: Control, it: Dictionary) -> void:
	var du := Data.dur(it)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.anchor_right = 1.0
	bg.anchor_top = 1.0
	bg.anchor_bottom = 1.0
	bg.offset_left = 6
	bg.offset_right = -6
	bg.offset_top = -9
	bg.offset_bottom = -5
	c.add_child(bg)
	var fg := ColorRect.new()
	fg.color = Color("#7ed957") if du > 25 else (Color("#f2b03a") if du > 0 else Color("#ff5a4a"))
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fg.anchor_bottom = 1.0
	fg.anchor_right = maxf(0.08, float(du) / Data.DUR_MAX)
	bg.add_child(fg)

## "Use Whetstone" button for a weapon, or a hint where to get one.
func _whet_btn(id: String) -> Control:
	var f := Data.find_item(id)
	if f.is_empty() or Data.dur(f["it"]) >= Data.DUR_MAX:
		return Control.new()
	if Data.whets() <= 0:
		return lbl("No whetstones: the Merchant sells them (+%d durability each)." % Data.WHET_DUR, 13, DIM)
	var mx := mini(Data.whets(), Data.whet_need(f["it"]))
	var n := clampi(whet_qty if whet_qty > 0 else mx, 1, mx)
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var b := btn("Whetstone x%d · +%d" % [n, mini(n * Data.WHET_DUR, Data.DUR_MAX - Data.dur(f["it"]))], func(): _use_whet(id, n), "whet")
	b.custom_minimum_size.x = 180
	box.add_child(b)
	# quantity picker: how many stones to use in one tap (capped by stones owned and what the blade needs)
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 2)
	var minus := _qty_btn("minus", func(): _whet_set(n - 1), n <= 1)
	var plus := _qty_btn("plus", func(): _whet_set(n + 1), n >= mx)
	var cnt := PanelContainer.new()
	var cst := _plate("btn_qty_count", 10, 10)
	cst.content_margin_left = 8
	cst.content_margin_right = 8
	cst.content_margin_top = 0
	cst.content_margin_bottom = 2
	cnt.add_theme_stylebox_override("panel", cst)
	cnt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cnt.custom_minimum_size = Vector2(56, 44)
	var cl := lbl("%d/%d" % [n, Data.whets()], 15, Color("#f6dfa8"))
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_theme_color_override("font_outline_color", Color("#14181e"))
	cl.add_theme_constant_override("outline_size", 4)
	cnt.add_child(cl)
	q.add_child(minus)
	q.add_child(cnt)
	q.add_child(plus)
	box.add_child(q)
	return box

## Square quantity button from Yahya's Gemini sheet (btn_qty_<kind>{,_pressed,_off}.png).
func _qty_btn(kind: String, cb: Callable, disabled: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 44)
	b.disabled = disabled
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for pair in [["normal", ""], ["hover", ""], ["pressed", "_pressed"], ["disabled", "_off"]]:
		var st := _plate("btn_qty_%s%s" % [kind, pair[1]], 12, 12)
		if pair[0] == "hover":
			st.modulate_color = Color(1.12, 1.08, 1.04)
		b.add_theme_stylebox_override(pair[0], st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(_on_btn.bind(cb))
	return b

func _whet_set(n: int) -> void:
	whet_qty = maxi(1, n)
	if panel == "smith":
		v_smith()
	elif panel == "bag":
		v_bag()

## Smelt tab: spare bag items, what each gives, one-tap smelting (and all commons at once).
func _smith_smelt(f: Dictionary) -> void:
	var inv: Array = Data.S["inv"]
	var it_sel = null
	if not f.is_empty() and not f["eq"]:
		it_sel = f["it"]
	var cols := _smith_layout(inv, "Spare gear in your bag", "Your bag is empty. Worn gear can't be smelted.", {"it": it_sel} if it_sel != null else {})
	var center: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	if it_sel == null:
		center.add_child(_smith_hint("Pick a spare item to melt it down. Weapons give wood from the haft, rarer gear gives iron and silver, and runes set in it go back to your pouch."))
	else:
		var it: Dictionary = it_sel
		center.add_child(_smith_need("Smelting gives", Data.smelt_yield(it), 0, true))
		var id := str(it["id"])
		var b := btn("Smelt", func(): _smelt_many([id]), "gold")
		_smith_big(b)
		center.add_child(b)
		center.add_child(_smith_note("Or sell it to the Merchant for %d gold." % Data.sell_val(it)))
		right.add_child(tip_card(it))
	var commons := []
	var all_y := {}
	for it in inv:
		if int(it["rar"]) == 0:
			commons.append(str(it["id"]))
			var y := Data.smelt_yield(it)
			for k in y:
				all_y[k] = int(all_y.get(k, 0)) + int(y[k])
	if commons.size() >= 2:
		right.add_child(lbl("All %d Common items give:" % commons.size(), 13, DIM))
		right.add_child(_mat_row(all_y, true))
		right.add_child(btn("Smelt all %d Common" % commons.size(), func(): _smelt_many(commons), "alt"))
	right.add_child(lbl("Your materials", 13, DIM))
	right.add_child(_mat_row(Data.S.get("mats", {})))

func _smelt_many(ids: Array) -> void:
	var tot := {}
	for id in ids:
		var y := Data.smelt(String(id))
		for k in y:
			tot[k] = int(tot.get(k, 0)) + int(y[k])
	if tot.is_empty():
		return
	sel = ""
	var parts := []
	for k in Data.MAT_ORDER:
		if tot.has(k):
			parts.append("%d %s" % [int(tot[k]), Data.MATS[k]["n"]])
	Meta.track("smelt")
	Sfx.play("anvil")
	toast("Smelted into " + ", ".join(parts) + ".")
	Data.save_game()
	render_hud()
	v_smith()

## A durability bar: green when sound, gold when worn, red when broken.
func _dur_bar(du: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(lbl("⚒", 16, GOLD, null, false))
	var pb := ProgressBar.new()
	pb.max_value = Data.DUR_MAX
	pb.value = du
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 14)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := Color("#7ed957") if du > 25 else (Color("#f2b03a") if du > 0 else Color("#ff5a4a"))
	pb.add_theme_stylebox_override("background", _tsb(Color(0, 0, 0, 0.45), Color("#a8743c"), 6, 1, -1, 0))
	pb.add_theme_stylebox_override("fill", _tsb(col, col.lightened(0.3), 6, 0, -1, 0))
	h.add_child(pb)
	h.add_child(lbl("%d/%d" % [du, Data.DUR_MAX], 15, INK, F_HEAD_B, false))
	return h

func _repair(id: String) -> void:
	var f := Data.find_item(id)
	if f.is_empty():
		return
	var it: Dictionary = f["it"]
	if not Data.repair(it):
		return
	Meta.track("repair")
	Sfx.play("anvil")
	toast("%s is whole again." % it["name"])
	Data.save_game()
	render_hud()
	v_smith()

func _owned_gems() -> Array:
	var out := []
	for k in Data.S.get("gems", {}):
		if int(Data.S["gems"][k]) > 0:
			out.append(String(k))
	out.sort()
	return out

func _gem_pouch() -> Control:
	var v := VBoxContainer.new()
	var gems := _owned_gems()
	if gems.is_empty():
		v.add_child(lbl("Runes: none yet (bosses drop them)", 14, DIM))
		return v
	v.add_child(lbl("Runes", 14, DIM))
	var r := row()
	for g in gems:
		var h := HBoxContainer.new()
		h.add_child(img(Data.gem_icon(g), 22))
		h.add_child(lbl("%s ×%d" % [Data.gem_name(g), Data.gem_count(g)], 14, Color(Data.GEMS[Data.gem_type(g)]["c"]), null, false))
		r.add_child(h)
	v.add_child(r)
	return v

func _socket(id: String, i: int, g: String) -> void:
	var f := Data.find_item(id)
	if f.is_empty() or Data.gem_count(g) <= 0:
		return
	var it: Dictionary = f["it"]
	var c := Data.socket_cost(it)
	if int(Data.S["gold"]) < c:
		return
	Data.S["gold"] = int(Data.S["gold"]) - c
	Data.socket(it, i, g)
	Meta.track("socket")
	Sfx.play("gem")
	toast("%s set into %s." % [Data.gem_name(g), it["name"]])
	render_hud()
	v_smith()

func _combine(g: String) -> void:
	var c := Data.combine_cost(g)
	if Data.gem_count(g) < 3 or int(Data.S["gold"]) < c:
		return
	Data.S["gold"] = int(Data.S["gold"]) - c
	Data.combine(g)
	Sfx.play("gem")
	toast("Cut a %s." % Data.gem_name("%s:%d" % [Data.gem_type(g), Data.gem_tier(g) + 1]))
	render_hud()
	v_smith()

# ---------- skills ----------
## Yahya, Dec 19: the old skills page (skill web + moves list) is merged into the
## commander page: moves are its skill circles, the web is in its talent tree.
func v_skills() -> void:
	v_commanders()

## The old skills page, kept for reference only (no button opens it any more).
func _v_skills_old() -> void:
	panel = "skills"
	begin_win(true)
	add(_skills_banner())
	if SkillWeb.node(sel_web).is_empty():
		sel_web = "sig"
	var web = SKILL_WEB_VIEW.new()
	web.sel = sel_web
	web.custom_minimum_size = Vector2(0, clampf(vw() * 0.95, 330.0, 470.0))
	web.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web.picked.connect(func(id: String):
		sel_web = id
		Sfx.play("click")
		v_skills())
	add(web)
	add(_web_card(sel_web))
	_move_tree()
	var rr := row()
	rr.add_child(btn("Back", v_hero, "alt"))
	if Meta.points_spent() > 0:
		var c := Meta.reset_cost()
		var rl := "Reset skills · Free once" if Meta.free_reset() else "Reset skills · %d gold" % c
		rr.add_child(btn(rl, _reset_skills, "gold" if Meta.free_reset() else "alt", int(Data.S["gold"]) < c))
	add(rr)

## Top banner of the skills window: the class strike icon beside the title,
## on the same dark card as the picked-skill card below.
func _skills_banner() -> Control:
	var col: Color = SkillWeb.COL["yellow"]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#161a24", "#" + col.darkened(0.2).to_html(false), 2, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var path := "res://assets/art/skills/sig_%s.png" % SkillWeb.cls()
	if ResourceLoader.exists(path):
		var ic := TextureRect.new()
		ic.texture = load(path)
		ic.custom_minimum_size = Vector2(56, 56)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(head("Skills · %s" % Data.CL[Data.S["cls"]]["n"], 20))
	var r := rt("Points: [color=#f2b03a]%d[/color]  ·  +1 each level\n[color=#ff5a5a]●[/color] Power   [color=#ffd24a]●[/color] Strike   [color=#6fe07a]●[/color] Heal" % Meta.points_free(), 14)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(r)
	h.add_child(v)
	pc.add_child(h)
	return pc

## The picked node of the skill web: what it does now and next, and Learn.
func _web_card(id: String) -> Control:
	var nd := SkillWeb.node(id)
	var col: Color = SkillWeb.COL[nd["b"]]
	var r := SkillWeb.rank(id)
	var mx := int(nd["max"])
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#161a24", "#" + col.darkened(0.2).to_html(false), 2, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var path := SkillWeb.icon_path(id)
	if ResourceLoader.exists(path):
		var ic := TextureRect.new()
		ic.texture = load(path)
		ic.custom_minimum_size = Vector2(52, 52)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl("%s  %d/%d" % [SkillWeb.title(id), r, mx], 16, col.lightened(0.35), F_BODY))
	var sub := String(SkillWeb.BRANCH_NAME[nd["b"]])
	if id == "sig":
		sub = String(SkillWeb.SIG[SkillWeb.cls()]["btn"])
	sub += " · row %d" % SkillWeb.row_of(id)
	v.add_child(lbl(sub, 12, DIM, F_BODY))
	v.add_child(lbl(SkillWeb.desc(id, maxi(1, r)), 13, GOOD if r > 0 else INK, F_BODY))
	var pv := SkillWeb.preview(id)
	if not pv.is_empty():
		# what one more rank gives: now -> after
		v.add_child(rt("%s  [color=#c8ccd6]%s[/color] [color=#f2c44a]→ %s[/color]" % pv, 14, F_BODY))
	elif r > 0 and r < mx:
		v.add_child(lbl("Next: " + SkillWeb.desc(id, r + 1), 12, DIM, F_BODY))
	if not SkillWeb.is_open(id):
		v.add_child(lbl("Learn a skill it grows from first.", 12, BAD, F_BODY))
	h.add_child(v)
	var c := SkillWeb.cost(id)
	var lb := btn("Max" if r >= mx else "Learn · %d" % c, func(): _learn_web(id), "gold", not SkillWeb.can_learn(id))
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(lb)
	pc.add_child(h)
	return pc

## The class move tree: six special moves in three tiers. Learned moves go into the
## two move buttons of the battle pad (scripts/moves.gd).
func _move_tree() -> void:
	var cls := String(Data.S["cls"])
	Moves.prune()
	if Moves.champ() == "" and Moves.tree(cls).is_empty():
		return  # this weapon's moves are not drawn yet
	var ch := Moves.champ()
	if ch != "":
		# a worn champion brings their own tree and trait
		var tc := Treasury.fx_hit(String(Treasury.LEADERS[ch]["fx"]))
		add(head("Moves · %s" % String(Treasury.LEADERS[ch]["s"]), 18, tc))
		var tb := HBoxContainer.new()
		tb.add_theme_constant_override("separation", 10)
		tb.add_child(_champ_preview(ch, 72.0))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tr0: Dictionary = Moves.TRAITS[ch]
		tv.add_child(lbl("Champion trait · %s" % String(tr0["n"]), 15, tc.lightened(0.3), F_BODY))
		tv.add_child(lbl(String(tr0["d"]), 12, Color("#d7dce6"), F_BODY))
		tv.add_child(lbl("%s's own moves replace the %s moves while you wear them." % [String(Treasury.LEADERS[ch]["s"]), Data.CL[cls]["n"]], 12, DIM, F_BODY))
		tb.add_child(tv)
		add(tb)
	else:
		add(_dq_title("MOVES · %s" % String(Data.CL[cls]["n"]).to_upper()))
	var pts := HBoxContainer.new()
	pts.alignment = BoxContainer.ALIGNMENT_CENTER
	pts.add_child(_mv_points_pill())
	add(pts)
	var eq := Moves.equipped()
	add(_mv_equipped(eq))
	var n_open := 0
	for tier in 3:
		if Moves.tier_open(tier):
			n_open += 1
	var seen_key := ch if ch != "" else cls
	var seen: Dictionary = Data.S.get("mv_seen", {}) if typeof(Data.S.get("mv_seen", {})) == TYPE_DICTIONARY else {}
	_mv_seen_before = int(seen.get(seen_key, n_open))
	seen[seen_key] = n_open
	Data.S["mv_seen"] = seen
	for tier in 3:
		add(_mv_tier_row(tier, eq))
	# the jump: swords and bows only, its own pad button (Moves.JUMP)
	if Moves.jump_cls(cls):
		add(_dq_title("JUMP"))
		add(_mv_jump_card())
	# store moves (Moves.SHOP): bought in the Store, rank 1 comes with them
	var shop: Array = Moves.shop_for(cls) if ch == "" else []
	if not shop.is_empty():
		add(_dq_title("STORE MOVES"))
		for m in shop:
			add(_mv_store_card(m, eq))

const MV_CARD := "#2b1d10"
const MV_RIM := "#8a6328"
const ROMAN := ["I", "II", "III"]
const LOCK_OVERLAY := preload("res://scripts/lock_overlay.gd")
const LOCK_BADGE := preload("res://assets/art/ui/lock_badge.png")
var _mv_seen_before := 3   # open tiers when the list was last shown (Data.S "mv_seen")

## The "Skill points: N" gold pill above the slots.
func _mv_points_pill() -> Control:
	var pc := PanelContainer.new()
	var st := _dq_card("#3a2712", "#c9973c", 6)
	st.set_corner_radius_all(14)
	st.content_margin_left = 12
	st.content_margin_right = 12
	pc.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var gem := Control.new()
	gem.custom_minimum_size = Vector2(12, 16)
	gem.draw.connect(func():
		var c := gem.size * 0.5
		gem.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(6, -2), c + Vector2(0, 7), c + Vector2(-6, -2)]), Color("#f5c451"))
		gem.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(6, -2), c + Vector2(0, -1)]), Color("#fff1b8")))
	h.add_child(gem)
	h.add_child(lbl("Skill points: %d" % Meta.points_free(), 14, Color("#fbe9c4"), F_BODY, false))
	pc.add_child(h)
	return pc

## A round move medallion: the painted icon in a dark disc with a gold ring.
func _mv_medal(id: String, size: float, dim := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tx: Texture2D = null
	var ip := "res://assets/art/moves/%s.png" % id
	if id != "" and ResourceLoader.exists(ip):
		tx = load(ip)
	var col := Moves.color(id) if id != "" else Color("#6b5636")
	c.draw.connect(func():
		var r := size * 0.5
		var ctr := Vector2(r, r)
		c.draw_circle(ctr, r, Color(col.r, col.g, col.b, 0.25 if not dim else 0.08))
		c.draw_circle(ctr, r - 2.0, Color("#120c07"))
		if tx != null:
			c.draw_texture_rect(tx, Rect2(ctr - Vector2(r - 3.0, r - 3.0), Vector2(r - 3.0, r - 3.0) * 2.0), false, Color(1, 1, 1, 0.45) if dim else Color.WHITE)
		else:
			c.draw_line(ctr - Vector2(0, r * 0.3), ctr + Vector2(0, r * 0.3), Color("#8a6a3a"), 3.0)
			c.draw_line(ctr - Vector2(r * 0.3, 0), ctr + Vector2(r * 0.3, 0), Color("#8a6a3a"), 3.0)
		c.draw_arc(ctr, r - 1.5, 0.0, TAU, 48, Color("#7a5420") if dim else Color("#e9b74a"), 3.0, true)
		c.draw_arc(ctr, r - 4.0, PI * 1.1, PI * 1.6, 12, Color(1, 0.95, 0.75, 0.0 if dim else 0.5), 1.5, true))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return c

## Two slot medallions with the Swap button between them.
func _mv_equipped(eq: Array) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card(MV_CARD, MV_RIM, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var t := lbl("EQUIPPED", 16, DQ_GOLD, F_HEAD_B, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for slot in 2:
		var id := String(eq[slot])
		var sv := VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 4)
		var sl := lbl("Slot %d" % (slot + 1), 13, DQ_DIM, F_BODY, false)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(sl)
		var mc := CenterContainer.new()
		mc.add_child(_mv_medal(id, 64.0, id == ""))
		sv.add_child(mc)
		var nm := lbl(String(Moves.find(id)["n"]) if id != "" else "Empty", 14, Color.WHITE if id != "" else DQ_DIM, F_BODY)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(nm)
		h.add_child(sv)
		if slot == 0:
			var sw := btn("Swap", func():
				Moves._store([eq[1], eq[0]])
				Data.save_game()
				Sfx.play("coin")
				v_skills(), "alt", eq[0] == "" and eq[1] == "")
			sw.custom_minimum_size = Vector2(84, 40)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(sw)
	v.add_child(h)
	pc.add_child(v)
	return pc

## The vertical tier pennant on the left of a tier row.
func _mv_banner(tier: int, open: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(32, 112)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var need := int(Moves.TIER_LVL[tier])
	c.draw.connect(func():
		var w := c.size.x
		var hgt := 108.0
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, hgt - 12), Vector2(w * 0.5, hgt), Vector2(0, hgt - 12)])
		c.draw_colored_polygon(pts, Color("#5a3a16") if open else Color("#3a2a18"))
		var rim := pts.duplicate()
		rim.append(pts[0])
		c.draw_polyline(rim, DQ_GOLD if open else Color("#7a5a30"), 2.0, true)
		var f: Font = F_BODY
		var ink := Color("#fbe9c4") if open else Color("#a89070")
		c.draw_string(f, Vector2(0, 18), "TIER", HORIZONTAL_ALIGNMENT_CENTER, w, 10, ink)
		c.draw_string(F_HEAD_B, Vector2(0, 48), ROMAN[tier], HORIZONTAL_ALIGNMENT_CENTER, w, 28, DQ_GOLD if open else Color("#a08050"))
		c.draw_string(f, Vector2(0, 70), "LV %d" % need, HORIZONTAL_ALIGNMENT_CENTER, w, 10, ink)
		if not open:
			c.draw_texture_rect(LOCK_BADGE, Rect2(Vector2(w * 0.5 - 11, 76), Vector2(22, 22)), false))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return c

## One tier: the pennant, then its two move cards side by side.
func _mv_tier_row(tier: int, eq: Array) -> Control:
	var open := Moves.tier_open(tier)
	var need := int(Moves.TIER_LVL[tier])
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card("#22170c", "#6b4a1e" if open else "#4a3418", 6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(_mv_banner(tier, open))
	var cards := HBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	for m in Moves.active_tree():
		if int(m["tier"]) == tier:
			cards.add_child(_mv_card(m, eq, open))
	h.add_child(cards)
	pc.add_child(h)
	# newly opened since the list was last shown (level up, or a move of the tier
	# before just learned): play the padlock opening once
	if open:
		if tier >= _mv_seen_before:
			var un: Control = LOCK_OVERLAY.new()
			un.set("unlocking", true)
			un.set("left", 32.0)
			un.set("why", "Unlocked!")
			un.set("font", F_BODY)
			pc.add_child(un)
		return pc
	var why := "Unlocks at Level %d" % need if int(Data.S["lvl"]) < need else "Learn a Tier %s move first" % ROMAN[tier - 1]
	var ov: Control = LOCK_OVERLAY.new()
	ov.set("why", why)
	ov.set("left", 32.0)
	ov.set("font", F_BODY)
	pc.add_child(ov)
	return pc

## Rank pips: filled gold dots for learned ranks, hollow for the rest.
func _mv_pips(r: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(Moves.MAX_RANK * 13 + 34, 14)
	c.draw.connect(func():
		for i in Moves.MAX_RANK:
			var p := Vector2(6 + i * 13, 7)
			if i < r:
				c.draw_circle(p, 5.0, Color("#f5c451"))
				c.draw_circle(p + Vector2(-1.5, -1.5), 1.6, Color("#fff4c4"))
			else:
				c.draw_arc(p, 4.5, 0.0, TAU, 14, Color("#8a7a5a"), 1.5, true)
		c.draw_string(F_BODY, Vector2(Moves.MAX_RANK * 13 + 4, 12), "%d/%d" % [r, Moves.MAX_RANK], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f3e3c0")))
	return c

## A small stat chip ("3 energy", "6s").
func _mv_chip(text: String) -> Control:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0.25)
	st.border_color = Color("#6b5030")
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 5
	st.content_margin_right = 5
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", st)
	pc.add_child(lbl(text, 11, Color("#d8c8a4"), F_BODY, false))
	return pc

## The Upgrade / Equip plates from Yahya's Gemini sheet (assets/art/ui/btn_upgrade*,
## btn_equip*) with his shine animation (scripts/plate_shine.gd).
func _mv_plate(text: String, cb: Callable, kind: String, disabled := false, behind := Color("#2a1d10")) -> Button:
	var b := btn(text, cb, "alt", disabled)
	b.custom_minimum_size = Vector2(0, 44)
	for st in [["normal", ""], ["hover", ""], ["pressed", "_pressed"], ["disabled", "_off"]]:
		var t := StyleBoxTexture.new()
		t.texture = load("res://assets/art/ui/btn_%s%s.png" % [kind, st[1]])
		t.texture_margin_left = 30
		t.texture_margin_right = 14
		t.texture_margin_top = 12
		t.texture_margin_bottom = 12
		t.content_margin_left = 30
		t.content_margin_right = 12
		t.content_margin_top = 4
		t.content_margin_bottom = 6
		if st[0] == "hover":
			t.modulate_color = Color(1.08, 1.06, 1.02)
		b.add_theme_stylebox_override(String(st[0]), t)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# the label is "cut through" the plate (Yahya, Dec 13): it takes the card's
	# colour behind the button, with a lit lower lip like a hole in metal
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, behind)
	b.add_theme_color_override("font_disabled_color", behind.lightened(0.08))
	b.add_theme_color_override("font_shadow_color", Color("#fff0b8") if kind == "upgrade" else Color("#d8fff0"))
	b.add_theme_constant_override("shadow_offset_x", 0)
	b.add_theme_constant_override("shadow_offset_y", 1)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_font_size_override("font_size", 13)
	var sh: Control = load("res://scripts/plate_shine.gd").new()
	if kind == "equip":
		sh.set("tint", Color(0.9, 1.0, 0.97))
	b.add_child(sh)
	return b

## One move card: medallion, name, rank pips, line, chips, then Learn / Upgrade and Equip.
func _mv_card(m: Dictionary, eq: Array, open: bool) -> PanelContainer:
	var id := String(m["id"])
	var r := Moves.rank(id)
	var can := Moves.can_learn(id)
	var on: bool = eq.has(id)
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_stretch_ratio = 1.0
	var card_bg := "#3a2914" if r > 0 else "#2a1d10"
	var st := _dq_card(card_bg, "#e0b04a" if on else ("#a8803a" if r > 0 else "#5a4222"), 7)
	st.set_corner_radius_all(6)
	pc.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.add_child(_mv_medal(id, 34.0, not open))
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 2)
	nv.add_child(lbl(String(m["n"]), 13, Color.WHITE if open else DQ_DIM, F_BODY))
	nv.add_child(_mv_pips(r))
	top.add_child(nv)
	v.add_child(top)
	v.add_child(lbl(String(m["d"]), 11, Color("#e6d8b8") if open else Color("#8a7a5a"), F_BODY))
	var dmg := roundi(Moves.power(id) * float(m["hits"]) * 100.0) if r > 0 else roundi(float(m["mult"]) * float(m["hits"]) * 100.0)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(_mv_chip("%d%%%s" % [dmg, "" if int(m["hits"]) == 1 else " ×%d" % int(m["hits"])]))
	chips.add_child(_mv_chip("%d energy" % int(m["cost"])))
	chips.add_child(_mv_chip("%ss" % Data.fmt(float(m["cd"]))))
	v.add_child(chips)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	if open:
		if r < Moves.MAX_RANK:
			v.add_child(_mv_plate(("Upgrade" if r > 0 else "Learn"), func(): _learn_move(id), "upgrade", not can, Color(card_bg)))
		if r > 0 and not on:
			v.add_child(_mv_plate("Equip", func(): _equip_move(id, 0 if eq[0] == "" else 1), "equip", false, Color(card_bg)))
		elif r >= Moves.MAX_RANK and on:
			var mx := lbl("Max rank", 12, DQ_GOLD, F_BODY)
			mx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(mx)
	pc.add_child(v)
	if on:
		pc.add_child(_mv_ribbon())
	return pc

## The gold "EQUIPPED" corner ribbon on a card in a slot.
func _mv_ribbon() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(func():
		var a := Vector2(-6, 30)
		var b := Vector2(30, -6)
		var n := (b - a).orthogonal().normalized() * 7.0
		c.draw_colored_polygon(PackedVector2Array([a - n, b - n, b + n, a + n]), Color("#d9a33a"))
		c.draw_set_transform((a + b) * 0.5, -PI / 4.0, Vector2.ONE)
		c.draw_string(F_BODY, Vector2(-20, 3.5), "EQUIPPED", HORIZONTAL_ALIGNMENT_CENTER, 40, 9, Color("#3a2306"))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	c.clip_contents = false
	return c

## A store move: medallion, name and STORE tag, line, chips, and Equip / Upgrade or "Get it in the Store".
func _mv_store_card(m: Dictionary, eq: Array) -> Control:
	var id := String(m["id"])
	var owned := Moves.owns(id)
	var r := Moves.rank(id)
	var on: bool = eq.has(id)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card(MV_CARD, "#e0b04a" if on else MV_RIM, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_mv_medal(id, 64.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	nr.add_child(lbl(String(m["n"]), 15, Color.WHITE, F_BODY, false))
	var tag := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color("#e9b94a")
	ts.set_corner_radius_all(3)
	ts.content_margin_left = 4
	ts.content_margin_right = 4
	tag.add_theme_stylebox_override("panel", ts)
	tag.add_child(lbl("STORE", 10, Color("#3a2306"), F_BODY, false))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(tag)
	v.add_child(nr)
	if owned:
		v.add_child(_mv_pips(r))
	v.add_child(lbl(String(m["d"]), 11, Color("#e6d8b8"), F_BODY))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(_mv_chip("%d energy" % int(m["cost"])))
	chips.add_child(_mv_chip("%ss" % Data.fmt(float(m["cd"]))))
	v.add_child(chips)
	if not owned:
		var gb := btn("Get it in the Store", func(): v_treasury(), "gold")
		gb.custom_minimum_size = Vector2(0, 40)
		gb.add_theme_font_size_override("font_size", 13)
		v.add_child(gb)
	else:
		if r < Moves.MAX_RANK:
			v.add_child(_mv_plate("Upgrade", func(): _learn_move(id), "upgrade", not Moves.can_learn(id), Color(MV_CARD)))
		if not on:
			v.add_child(_mv_plate("Equip", func(): _equip_move(id, 0 if eq[0] == "" else 1), "equip", false, Color(MV_CARD)))
	h.add_child(v)
	pc.add_child(h)
	if on:
		pc.add_child(_mv_ribbon())
	return pc

## The Jump card under the tiers: learned with skill points, always on the
## pad once learned (it never takes one of the two move buttons).
func _mv_jump_card() -> Control:
	var cls := String(Data.S["cls"])
	var r := Moves.rank("jump")
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card(MV_CARD, "#e0b04a" if r > 0 else MV_RIM, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_mv_medal("jump", 64.0, r == 0 and int(Data.S["lvl"]) < Moves.JUMP_LVL))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	nr.add_child(lbl("Jump · %s" % Moves.jump_attack_name(cls), 15, Color.WHITE, F_BODY, false))
	v.add_child(nr)
	if r > 0:
		v.add_child(_mv_pips(r))
	v.add_child(lbl(Moves.jump_desc(cls), 11, Color("#e6d8b8"), F_BODY))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(_mv_chip("No energy"))
	chips.add_child(_mv_chip("%ss" % Data.fmt(float(Moves.JUMP["cd"]))))
	chips.add_child(_mv_chip("Own button"))
	v.add_child(chips)
	if int(Data.S["lvl"]) < Moves.JUMP_LVL:
		v.add_child(lbl("Reach level %d" % Moves.JUMP_LVL, 12, DIM, F_BODY))
	elif r < Moves.MAX_RANK:
		v.add_child(_mv_plate("Learn" if r == 0 else "Upgrade", func(): _learn_jump(), "upgrade", not Moves.can_learn_jump(), Color(MV_CARD)))
	h.add_child(v)
	pc.add_child(h)
	return pc

func _learn_jump() -> void:
	Moves.learn_jump()
	Sfx.play("anvil")
	render_hud()
	v_skills()

func _learn_move(id: String) -> void:
	Moves.learn(id)
	Sfx.play("anvil")
	render_hud()
	v_skills()

func _equip_move(id: String, slot: int) -> void:
	Moves.equip(id, slot)
	Sfx.play("coin")
	v_skills()

func _learn_web(id: String) -> void:
	if not SkillWeb.can_learn(id):
		return
	SkillWeb.learn(id)
	SKILL_WEB_VIEW.burst(id)
	Sfx.play("learn")
	render_hud()
	v_skills()

func _reset_skills() -> void:
	if int(Data.S["gold"]) < Meta.reset_cost():
		return
	var was_free := Meta.free_reset()
	Meta.reset_skills()
	Sfx.play("coin")
	toast("Skill points returned. Your free reset is used: the next one costs gold." if was_free else "Skill points returned.")
	render_hud()
	v_skills()

# ---------- daily quests, login reward, rewarded ads ----------
## Daily rewards window, from Yahya's Gemini design: brown parchment window in
## a gold frame with ruby corners, crown and ribbon title, event card, 7 login
## day tiles, quest rows with gold bars, and the opt-in ad row.
const DQ_GOLD := Color("#f5c451")
const DQ_CREAM := Color("#f3e3c0")
const DQ_DIM := Color("#c9b48a")
const DQ_ART := "res://assets/art/daily/"

func _dq_frame() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = tex(DQ_ART + "frame.png")
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		st.set_texture_margin(side, 20)
		st.set_content_margin(side, 18)
	return st

func _dq_card(bg := "#4b3115", border := "#c9973c", pad := 8) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = Color(bg)
	c.border_color = Color(border)
	c.set_border_width_all(2)
	c.set_corner_radius_all(4)
	c.set_content_margin_all(pad)
	c.shadow_color = Color(0, 0, 0, 0.35)
	c.shadow_size = 3
	c.shadow_offset = Vector2(0, 2)
	return c

## A section title: gold text between two thin gold lines with diamonds.
func _dq_title(text: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for side in [0, 1]:
		var ln := Control.new()
		ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ln.custom_minimum_size = Vector2(0, 26)
		var right: bool = side == 1
		ln.draw.connect(func():
			var y := ln.size.y * 0.5
			ln.draw_line(Vector2(0, y), Vector2(ln.size.x, y), Color(0.85, 0.62, 0.25, 0.7), 2.0)
			var dx := 4.0 if right else ln.size.x - 4.0
			ln.draw_colored_polygon(PackedVector2Array([Vector2(dx, y - 4), Vector2(dx + 4, y), Vector2(dx, y + 4), Vector2(dx - 4, y)]), DQ_GOLD))
		if side == 1:
			var t := lbl(text, 19, DQ_GOLD, F_HEAD_B, false)
			t.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02))
			t.add_theme_constant_override("outline_size", 4)
			h.add_child(t)
		h.add_child(ln)
	return h

func _dq_icon(path: String, size: float) -> TextureRect:
	var r := img(path, size)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return r

# ---------- page designs from the Rig Editor (Yahya, Dec 15) ----------
## The Rig Editor's Pages window (tools/page_editor.gd) saves scripts/page_edits.gd:
## pictures, words, sounds, button effects, places and sizes for the Daily rewards
## window, the level-up page and the level bar, plus extra buttons. PageCfg reads it;
## anything Yahya did not change keeps the game's own look.

## Frame, background picture, width and opening sound of a page window.
func _pg_page(p: String) -> void:
	var e := PageCfg.page(p)
	var fr := PageCfg.plate(String(e.get("frame", "")), int(e.get("frame_m", 24)), bool(e.get("frame_tile", false)))
	if fr != null:
		win.add_theme_stylebox_override("panel", fr)
	# an ornament on the frame's top edge (Yahya's crown): drawn at its own size and
	# never stretched, centred on the window; frame_top_y = how far it rises above
	var ft := PageCfg.tex(String(e.get("frame_top", "")))
	if ft != null:
		var hold := Control.new()
		hold.name = "PageFrameTop"
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cr := TextureRect.new()
		cr.texture = ft
		cr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.anchor_left = 0.5
		cr.anchor_right = 0.5
		var cm := fr.get_content_margin(SIDE_TOP) if fr != null else 0.0
		var tw := float(ft.get_width())
		cr.offset_left = -tw / 2.0
		cr.offset_right = tw / 2.0
		cr.offset_top = -cm - float(e.get("frame_top_y", 0))
		cr.offset_bottom = cr.offset_top + ft.get_height()
		hold.add_child(cr)
		hold.z_index = 1
		win.add_child(hold)
	# Yahya (Dec 19): a tall page zoomed the one bg picture; a tile repeats at its own size
	var tt := PageCfg.tex(String(e.get("bg_tile", "")))
	var bt := PageCfg.tex(String(e.get("bg", ""))) if tt == null else tt
	if bt != null:
		var bg := TextureRect.new()
		bg.name = "PageBg"
		bg.texture = bt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_TILE if tt != null else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg.modulate.a = clampf(float(e.get("bg_a", 1.0)), 0.0, 1.0)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.clip_contents = true
		win.add_child(bg)
		win.move_child(bg, 0)
	var w := float(e.get("width", 0))
	if w > 0.0:
		win.custom_minimum_size.x = minf(w, vw() - 24.0)
	PageCfg.play(String(e.get("snd", "")))

## Put a part where Yahya moved it (x, y) at his size (k); a hidden part stays out.
## The part sits in a plain holder so the page's list still makes room for it.
func _pg_place(c: Control, e: Dictionary) -> Control:
	if bool(e.get("hide", false)):
		c.visible = false
		return c
	var off := Vector2(float(e.get("x", 0)), float(e.get("y", 0)))
	var k := clampf(float(e.get("k", 1.0)), 0.2, 4.0)
	if c is BaseButton and not is_equal_approx(k, 1.0):
		# ButtonFx animates a button's own scale: size it by its box and words instead
		c.custom_minimum_size *= k
		c.add_theme_font_size_override("font_size", int(round(c.get_theme_font_size("font_size") * k)))
		k = 1.0
	if off == Vector2.ZERO and is_equal_approx(k, 1.0):
		return c
	var s := Control.new()
	s.size_flags_horizontal = c.size_flags_horizontal
	s.size_flags_vertical = c.size_flags_vertical
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := (c.size_flags_horizontal & Control.SIZE_FILL) != 0
	s.add_child(c)
	var fit := func():
		if not is_instance_valid(c) or not is_instance_valid(s):
			return
		var m := c.get_combined_minimum_size()
		var want := Vector2(0.0 if fill else m.x * k, m.y * k)
		if not s.custom_minimum_size.is_equal_approx(want):
			s.custom_minimum_size = want
		c.scale = Vector2(k, k)
		c.size = Vector2(maxf(m.x, s.size.x / k) if fill else m.x, m.y)
		c.position = off
	c.minimum_size_changed.connect(fit)
	s.resized.connect(fit)
	fit.call()
	return s

## Move and size a part that hangs on anchors (not in a list).
func _pg_nudge(c: Control, e: Dictionary) -> void:
	if bool(e.get("hide", false)):
		c.visible = false
		return
	var off := Vector2(float(e.get("x", 0)), float(e.get("y", 0)))
	c.offset_left += off.x
	c.offset_right += off.x
	c.offset_top += off.y
	c.offset_bottom += off.y
	var k := clampf(float(e.get("k", 1.0)), 0.2, 4.0)
	if not is_equal_approx(k, 1.0):
		c.scale = Vector2(k, k)
		c.resized.connect(func(): c.pivot_offset = c.size * 0.5)

## A button's picture, words, icon beside the words, colour, sound and effects.
func _pg_btn(b: BaseButton, e: Dictionary) -> void:
	if b is TextureButton:
		var tt := PageCfg.tex(String(e.get("pic", "")))
		if tt != null:
			(b as TextureButton).texture_normal = tt
	elif b is Button:
		var bb := b as Button
		var t := String(e.get("text", ""))
		if t != "":
			bb.text = t.to_upper()
		var it := PageCfg.tex(String(e.get("icon", "")))
		if it != null:
			bb.icon = it
			bb.expand_icon = true
			bb.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			bb.add_theme_constant_override("icon_max_width", int(e.get("icon_w", 30)))
		var st := PageCfg.plate(String(e.get("pic", "")), int(e.get("m", 16)))
		if st != null:
			# Yahya's own plate: the gold shine belongs to the gold plate only
			for ch in bb.get_children():
				if ch.get_script() == GOLD_SHINE:
					ch.queue_free()
			var hv := st.duplicate() as StyleBoxTexture
			hv.modulate_color = Color(1.12, 1.1, 1.05)
			var pr := st.duplicate() as StyleBoxTexture
			pr.modulate_color = Color(0.8, 0.78, 0.75)
			var ds := st.duplicate() as StyleBoxTexture
			ds.modulate_color = Color(0.55, 0.55, 0.55)
			bb.add_theme_stylebox_override("normal", st)
			bb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			bb.add_theme_stylebox_override("hover", hv)
			bb.add_theme_stylebox_override("pressed", pr)
			bb.add_theme_stylebox_override("disabled", ds)
		var col := String(e.get("col", ""))
		if col != "":
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				bb.add_theme_color_override(k, Color(col))
	var snd := String(e.get("snd", ""))
	if snd != "":
		b.pressed.connect(PageCfg.play.bind(snd))
	var tap := String(e.get("tap", ""))
	var idle := String(e.get("idle", ""))
	if tap == "none":
		b.set_meta("fx", "none")
	elif tap != "":
		b.set_meta("fx", tap)
	if idle == "none":
		if b.has_meta("fx_idle"):
			b.remove_meta("fx_idle")
		ButtonFx.idlers.erase(b)
	elif idle != "":
		ButtonFx.style(b, "", idle)

## A section title in Yahya's words and colour, or his title picture.
func _pg_title(p: String, key: String, def: String) -> Control:
	var e := PageCfg.part(p, key)
	var pt := PageCfg.tex(String(e.get("pic", "")))
	if pt != null:
		var r := TextureRect.new()
		r.texture = pt
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.custom_minimum_size = Vector2(0, float(e.get("h", 44)))
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return _pg_place(r, e)
	var t := _dq_title(PageCfg.text(p, key, def))
	var col := String(e.get("col", ""))
	if col != "":
		for ch in t.get_children():
			if ch is Label:
				ch.add_theme_color_override("font_color", Color(col))
	return _pg_place(t, e)

## A line of words: Yahya's words ({lv} = level, {name} = hero name) and colour.
func _pg_label(l: Label, p: String, key: String) -> Control:
	var e := PageCfg.part(p, key)
	var t := String(e.get("text", ""))
	if t != "" and Data.S != null:
		l.text = t.replace("{lv}", str(int(Data.S["lvl"]))).replace("{name}", String(Data.S["name"]))
	var col := String(e.get("col", ""))
	if col != "":
		l.add_theme_color_override("font_color", Color(col))
	return _pg_place(l, e)

## A card row's own picture in place of the brown card.
func _pg_row(pc: PanelContainer, e: Dictionary, key := "pic") -> void:
	var st := PageCfg.plate(String(e.get(key, "")), int(e.get("m", 16)))
	if st != null:
		pc.add_theme_stylebox_override("panel", st)

## Add a part to the page window, then the extra buttons Yahya put after it.
func _pg_add(p: String, key: String, c: Control) -> void:
	add(c)
	_pg_extras(p, key)

func _pg_extras(p: String, after: String) -> void:
	for e in PageCfg.extras(p):
		if String(e.get("after", "end")) == after and not bool(e.get("hide", false)):
			add(_pg_extra_btn(e))

func _pg_extra_btn(e: Dictionary) -> Control:
	var go := String(e.get("go", "close_win"))
	var b := btn(String(e.get("text", "Button")), func(): _pg_go(go), "gold")
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.custom_minimum_size = Vector2(float(e.get("w", 190)), float(e.get("h", 52)))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pg_btn(b, e)
	return _pg_place(b, e)

func _pg_go(fn: String) -> void:
	if fn == "_pg_battle":
		close_win()
		start_battle()
	elif has_method(fn):
		call(fn)

## Rig Editor "Preview in game": the game opens straight on one page with the saved
## designs (godot --path . -- --page-preview daily|levelup|xpbar). Nothing is saved.
func _page_preview(args: Array) -> void:
	var i := args.find("--page-preview")
	var p := String(args[i + 1]) if i + 1 < args.size() else "daily"
	Data.no_save = true
	if Data.S == null:
		Data.new_hero("Yahya", "knight")
		for f in LESSON_FLAGS:
			Data.S[f] = true
	await get_tree().process_frame
	to_village()
	await get_tree().create_timer(0.4).timeout
	match p:
		"levelup":
			result = {"win": true, "n": int(Data.S["stage"]), "gold": 40, "xp": 12, "lv": 1}
			v_levelup(maxi(int(Data.S["lvl"]), 5), 1)
		"xpbar":
			Data.S["xp"] = int(Data.xp_need(Data.S["lvl"]) * 0.6)
			close_win()
			render_all()
		_:
			v_quests()
	toast("Preview: nothing is saved", 3.0)
	if "--shot" in args:   # for checks: a picture of the page, then quit
		await get_tree().create_timer(1.5).timeout
		DirAccess.make_dir_recursive_absolute("user://shots")
		get_viewport().get_texture().get_image().save_png("user://shots/page_%s.png" % p)
		get_tree().quit()

const PD := "daily"

## Tavern keys found in this fight, on the result page.
func _keys_line(r: Dictionary) -> void:
	var ks: Dictionary = r.get("keys", {})
	if ks.is_empty():
		return
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for k in ks:
		var ic := img(Tavern.key_tex(k), 30)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		h.add_child(ic)
		var c := Tavern.chest(k)
		h.add_child(rt("[color=%s]+%d %s key[/color]" % [c["c"], int(ks[k]), String(c["n"]).split(" ")[0]], 15))
	add(h)

## The Tavern: four timed free chests + keys (scripts/tavern_screen.gd) over the window layer.
var tavern_screen: Control = null
func v_tavern() -> void:
	if Data.S == null:
		return
	# inside the shared full-page shell (PageShell): backdrop, back, title, gold/gems
	var box := PageShell.open(self, "tavern", "Tavern", Tavern.ART + "bg.jpg")
	var ts = load("res://scripts/tavern_screen.gd").new()
	ts.embedded = true
	ts.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	ts.closed.connect(close_win)
	ts.opened.connect(func(_id, _got): render_lobby())
	ts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts.custom_minimum_size = Vector2(0, vh() - PageShell.BAR_H - 24.0)
	box.add_child(ts)
	tavern_screen = ts

func v_quests() -> void:
	if Data.S == null:
		return
	panel = "quests"
	Meta.refresh_day()
	begin_win(false)
	win.add_theme_stylebox_override("panel", _dq_frame())
	_pg_page(PD)
	win_box.add_theme_constant_override("separation", 10)
	# crown and ribbon title, gold coin close button in the corner
	var he := PageCfg.part(PD, "header")
	var hk := clampf(float(he.get("k", 1.0)), 0.2, 4.0)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, maxf(46.0, 104.0 * hk + float(he.get("y", 0))))
	var hd := _dq_icon(DQ_ART + "header.png", 0)
	var hpic := PageCfg.tex(String(he.get("pic", "")))
	if hpic != null:
		hd.texture = hpic
	hd.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hd.offset_left = -126 * hk + float(he.get("x", 0))
	hd.offset_right = 126 * hk + float(he.get("x", 0))
	hd.offset_top = -6 + float(he.get("y", 0))
	hd.offset_bottom = -6 + 110 * hk + float(he.get("y", 0))
	hd.visible = not bool(he.get("hide", false))
	if land():
		# one screen, no scrolling: the frame crown + top bar title name the page,
		# so the ribbon steps aside and the row only holds the close button
		hd.visible = false
		top.custom_minimum_size.y = 52
	top.add_child(hd)
	var cl := TextureButton.new()
	cl.texture_normal = tex(DQ_ART + "close.png")
	cl.ignore_texture_size = true
	cl.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	cl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cl.offset_left = -40
	cl.offset_right = 0
	cl.offset_top = 0
	cl.offset_bottom = 40
	cl.pressed.connect(_on_btn.bind(close_win))
	ButtonFx.style(cl, "ripple")
	_pg_btn(cl, PageCfg.part(PD, "close"))
	_pg_nudge(cl, PageCfg.part(PD, "close"))
	top.add_child(cl)
	_pg_add(PD, "header", top)
	# Yahya (Dec 19): the whole page fits one screen, no scrolling: in landscape
	# the login days sit in a left column and the quests + free gold in a right one
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	var col_l := VBoxContainer.new()
	var col_r := VBoxContainer.new()
	for c in [col_l, col_r]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 4)
		cols.add_child(c)
	if land():
		win_box.add_theme_constant_override("separation", 4)
		add(cols)
		add_to = col_l
	var ev := _event_box()
	if ev.get_child_count() > 0:
		_pg_add(PD, "event", _pg_place(ev, PageCfg.part(PD, "event")))
	else:
		_pg_extras(PD, "event")
	# login days
	_pg_add(PD, "login_title", _pg_title(PD, "login_title", "Login Reward"))
	var days := HBoxContainer.new()
	days.add_theme_constant_override("separation", 4)
	var cur := Meta.login_day()
	var done_today := not Meta.login_ready()
	for d in range(1, Meta.LOGIN_DAYS + 1):
		days.add_child(_dq_day(d, cur, done_today))
	_pg_add(PD, "days", _pg_place(days, PageCfg.part(PD, "days")))
	if Meta.login_ready():
		var cb := btn("Claim day %d" % cur, _claim_login, "gold")
		cb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cb.custom_minimum_size = Vector2(190, 52)
		cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ButtonFx.style(cb, "coins", "beat")
		var ce := PageCfg.part(PD, "claim")
		_pg_btn(cb, ce)
		if String(ce.get("text", "")) != "":
			cb.text = String(ce["text"]).replace("{day}", str(cur)).to_upper()
		_pg_add(PD, "claim", _pg_place(cb, ce))
	else:
		var wl := lbl("Come back tomorrow for day %d. Miss a day and the streak starts again." % (cur % Meta.LOGIN_DAYS + 1), 14, DQ_DIM)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var we := PageCfg.part(PD, "wait")
		if String(we.get("text", "")) != "":
			wl.text = String(we["text"]).replace("{day}", str(cur % Meta.LOGIN_DAYS + 1))
		if String(we.get("col", "")) != "":
			wl.add_theme_color_override("font_color", Color(String(we["col"])))
		_pg_add(PD, "wait", _pg_place(wl, we))
	# quests
	if land():
		add_to = col_r
	_pg_add(PD, "quests_title", _pg_title(PD, "quests_title", "Daily Quests"))
	var qs: Array = Meta.daily().get("q", [])
	for i in qs.size():
		add(_pg_place(_dq_quest(i, qs[i]), PageCfg.part(PD, "quest_rows")))
	_pg_extras(PD, "quest_rows")
	var bonus := HBoxContainer.new()
	bonus.alignment = BoxContainer.ALIGNMENT_CENTER
	bonus.add_theme_constant_override("separation", 6)
	var bl := lbl("Finish all three for a bonus rune", 14, DQ_GOLD, null, false)
	bonus.add_child(bl)
	bonus.add_child(_dq_icon("res://assets/icons/gem_ruby.png", 18))
	var be := PageCfg.part(PD, "bonus")
	if String(be.get("text", "")) != "":
		bl.text = String(be["text"])
	if String(be.get("col", "")) != "":
		bl.add_theme_color_override("font_color", Color(String(be["col"])))
	_pg_add(PD, "bonus", _pg_place(bonus, be))
	# the three daily Arena tasks have their own window (Yahya, Jan 2)
	var at_ready := ArenaTasks.ready() > 0
	var atb := btn("Arena Tasks %d/%d" % [ArenaTasks.done(), ArenaTasks.TASKS.size()], _daily_tasks_open, "gold" if at_ready else "alt")
	atb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	atb.custom_minimum_size = Vector2(190, 44)
	atb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if land():
		col_l.add_child(atb)      # under the login reward, where the one-screen page has room
	else:
		add(atb)
	# opt-in ad gold
	if Ads.offered():
		_pg_add(PD, "gold_title", _pg_title(PD, "gold_title", "Free Gold"))
		_pg_add(PD, "ad_row", _pg_place(_ad_gold_row(), PageCfg.part(PD, "ad_row")))
	add_to = null
	_pg_extras(PD, "end")

## One login day tile: claimed (dim, green tick), today (glowing gold), or locked.
func _dq_day(d: int, cur: int, done_today: bool) -> Control:
	var got := d < cur or (d == cur and done_today)
	var today := d == cur and not done_today
	var rw := Meta.login_reward(d)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(0, 46)
	var st := _dq_card("#2e2a26" if got else ("#6b4a1a" if today else "#3c2a14"), "#ffd76a" if today else ("#7a6a58" if got else "#8a6a3a"), 3)
	if today:
		st.shadow_color = Color(1, 0.8, 0.3, 0.55)
		st.shadow_size = 8
		st.shadow_offset = Vector2.ZERO
	tile.add_theme_stylebox_override("panel", st)
	# Yahya's tile pictures: pic = locked day, pic2 = today, pic3 = claimed
	var ts := PageCfg.plate(String(PageCfg.part(PD, "days").get("pic3" if got else ("pic2" if today else "pic"), "")), int(PageCfg.part(PD, "days").get("m", 10)))
	if ts != null:
		tile.add_theme_stylebox_override("panel", ts)
	var ic := "res://assets/icons/gem_ruby.png" if rw.has("gem") else ("res://assets/icons/potion.png" if rw.has("potion") else DQ_ART + "r_gold.png")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 36)
	var icon := _dq_icon(ic, 0)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 2
	icon.offset_right = -2
	icon.offset_top = 2
	icon.offset_bottom = -2
	if got:
		icon.modulate = Color(0.6, 0.6, 0.6)
	elif not today:
		icon.modulate = Color(0.75, 0.7, 0.62)
	holder.add_child(icon)
	var mark := Control.new()
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func():
		var w := mark.size
		if got:
			var pts := PackedVector2Array([Vector2(w.x - 18, w.y - 10), Vector2(w.x - 12, w.y - 4), Vector2(w.x - 1, w.y - 17)])
			mark.draw_polyline(pts, Color("#1c3b10"), 6.0)
			mark.draw_polyline(pts, Color("#5fd34a"), 3.5))
	holder.add_child(mark)
	if not got and not today:
		var lk := _dq_icon(DQ_ART + "lock.png", 0)
		lk.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		lk.offset_left = -13
		lk.offset_top = -15
		lk.offset_right = 1
		lk.offset_bottom = 1
		holder.add_child(lk)
	tile.add_child(holder)
	col.add_child(tile)
	var dl := lbl("Day %d" % d, 12, DQ_CREAM if today else DQ_DIM, F_BODY, false)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(dl)
	var gl := lbl("%d" % int(rw["gold"]), 11, DQ_GOLD if not got else DQ_DIM, F_BODY, false)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(gl)
	return col

const DQ_QICON := {"win": "q_win", "arena": "q_win", "boss": "q_win", "crit": "q_win", "combo": "q_win", "skill": "q_win",
	"socket": "q_socket", "forge": "q_forge", "sell": "q_forge", "potion": "q_forge"}

## One quest row: icon, text, gold progress bar, reward box (tap to claim).
func _dq_quest(i: int, q: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card("#4b3115", "#9b7436", 6))
	var qe := PageCfg.part(PD, "quest_rows")
	_pg_row(pc, qe)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var qid := String(q.get("id", ""))
	var ic := _dq_icon(DQ_ART + String(DQ_QICON.get(qid, "q_win")) + ".png", 34)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	var claimed := bool(q["claimed"])
	v.add_child(lbl(String(q["t"]), 15, DQ_DIM if claimed else DQ_CREAM, F_BODY, false))
	var have := int(q["have"])
	var need := int(q["need"])
	var pb := Control.new()
	pb.custom_minimum_size = Vector2(0, 16)
	pb.draw.connect(func():
		var r := Rect2(Vector2.ZERO, pb.size)
		pb.draw_rect(r, Color("#1e1206"))
		var k := clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0)
		if k > 0.0:
			var fr := Rect2(Vector2(2, 2), Vector2((pb.size.x - 4) * k, pb.size.y - 4))
			pb.draw_rect(fr, Color("#e8a92e"))
			pb.draw_rect(Rect2(fr.position, Vector2(fr.size.x, 3)), Color("#ffe08a"))
		pb.draw_rect(r, Color("#c9973c"), false, 2.0)
		var txt := "%d/%d" % [mini(have, need), need]
		var f: Font = F_BODY
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		pb.draw_string_outline(f, Vector2((pb.size.x - tw) * 0.5, 12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color("#1e1206"))
		pb.draw_string(f, Vector2((pb.size.x - tw) * 0.5, 12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DQ_CREAM))
	v.add_child(pb)
	h.add_child(v)
	var ready: bool = have >= need and not claimed
	var rb := Button.new()
	rb.custom_minimum_size = Vector2(48, 48)
	rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rb.focus_mode = Control.FOCUS_NONE
	var rs := _dq_card("#6b4a1a" if ready else "#3c2a14", "#ffd76a" if ready else "#9b7436", 4)
	if ready:
		rs.shadow_color = Color(1, 0.8, 0.3, 0.6)
		rs.shadow_size = 7
		rs.shadow_offset = Vector2.ZERO
	for stn in ["normal", "hover", "pressed", "disabled", "focus"]:
		rb.add_theme_stylebox_override(stn, rs)
	# Yahya's reward box picture (pic2 of the quest rows)
	var rbs := PageCfg.plate(String(qe.get("pic2", "")), int(qe.get("m", 10)))
	if rbs != null:
		for stn in ["normal", "hover", "pressed", "disabled", "focus"]:
			rb.add_theme_stylebox_override(stn, rbs)
	rb.icon = tex(DQ_ART + "r_gold.png")
	rb.expand_icon = true
	rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rb.tooltip_text = "%d gold" % Meta.quest_reward(q)
	rb.disabled = not ready
	if claimed:
		rb.modulate = Color(0.55, 0.55, 0.55)
	var ii := i
	rb.pressed.connect(_on_btn.bind(func(): _claim_quest(ii)))
	if ready:
		ButtonFx.style(rb, "coins", "beat")
	h.add_child(rb)
	pc.add_child(h)
	return pc

func _claim_login() -> void:
	var r := Meta.claim_login()
	if r.is_empty():
		return
	var t := "+%d gold" % int(r["gold"])
	if r.has("potion"):
		t += ", +1 potion"
	if r.has("gem"):
		t += ", " + Data.gem_name(r["gem"])
	if r.has("emote"):
		t += ", victory pose " + String(r["emote"])
	Sfx.play("loot")
	toast("Day reward: " + t)
	render_all()
	v_quests()

func _claim_quest(i: int) -> void:
	var g := Meta.claim_quest(i)
	if g <= 0:
		return
	Sfx.play("coin")
	toast("Quest complete: +%d gold" % g)
	render_all()
	v_quests()

func _ad_gold_row() -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card("#4b3115", "#9b7436", 6))
	_pg_row(pc, PageCfg.part(PD, "ad_row"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var left := Meta.ad_gold_left()
	var ic := _dq_icon(DQ_ART + "coins_big.png", 34)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl("Watch a short ad for %d gold" % Meta.ad_gold_amount(), 15, DQ_CREAM))
	h.add_child(v)
	var wb := btn("Watch", _ad_gold, "watch", left <= 0 or not Ads.ready_to_show())
	wb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wb.custom_minimum_size = Vector2(136, 48)
	wb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var we := PageCfg.part(PD, "watch")
	_pg_btn(wb, we)
	h.add_child(_pg_place(wb, we))
	pc.add_child(h)
	return pc

func _ad_gold() -> void:
	if Meta.ad_gold_left() <= 0:
		return
	var back := panel
	Ads.show_rewarded(func(ok: bool):
		if ok:
			var g := Meta.grant_ad_gold()
			Sfx.play("coin")
			toast("+%d gold. Thanks for watching!" % g)
			render_all()
		_refresh_panel_named(back))

func _ad_revive() -> void:
	Ads.show_rewarded(func(ok: bool):
		if not ok:
			return
		overlay.visible = false
		panel = ""
		set_view("battle")
		battle.revive())

func _refresh_panel_named(p: String) -> void:
	match p:
		"shop": v_shop()
		"quests": v_quests()

func _forge(id: String) -> void:
	var f := Data.find_item(id)
	if f.is_empty():
		return
	var it: Dictionary = f["it"]
	var c := Data.forge_cost(it)
	if int(Data.S["gold"]) < c or int(it["plus"]) >= 10:
		return
	Data.S["gold"] = int(Data.S["gold"]) - c
	it["plus"] = int(it["plus"]) + 1
	Meta.track("forge")
	Data.save_game()
	Sfx.play("anvil")
	toast("%s is now +%d." % [it["name"], int(it["plus"])])
	v_smith()

func _imbue(id: String, el: String) -> void:
	var f := Data.find_item(id)
	if f.is_empty():
		return
	var c := Data.imbue_cost()
	if int(Data.S["gold"]) < c:
		return
	Data.S["gold"] = int(Data.S["gold"]) - c
	f["it"]["el"] = el
	Data.save_game()
	Sfx.play("anvil")
	toast("%s now carries %s." % [f["it"]["name"], Data.ELEM[el]["n"]])
	v_smith()

# ================= merchant =================
## Merchant (Yahya's page, Dec 27): scripts/merchant_page.gd. First tap on a good
## lights it and the merchant speaks, the second tap trades. The old window stays
## below as _v_shop_old.
var merchant_pg: Control = null

func _merchant_state() -> Dictionary:
	var S = Data.S
	var inv := []
	var junk := 0
	for x in S["inv"]:
		inv.append({"id": str(x["id"]), "name": String(x["name"]), "icon": Data.icon_path(x), "rar": int(x["rar"]), "val": Data.sell_val(x)})
		if int(x["rar"]) == 0:
			junk += Data.sell_val(x)
	return {"gold": int(S["gold"]), "gems": Store.gems(),
		"goods": [
			{"id": "potion", "name": "Health Potion", "icon": "res://assets/icons/potion.png", "tile": "red",
				"price": Data.pot_cost(), "have": int(S["potions"]), "max": Data.POTMAX,
				"line": "A health potion: heals 40% in a duel. Never march without one."},
			{"id": "whet", "name": "Whetstone", "icon": "res://assets/icons/whetstone.png", "tile": "blue",
				"price": Data.whet_cost(), "have": Data.whets(), "max": Data.WHET_MAX,
				"line": "A whetstone keeps your blade keen: +%d durability, anywhere." % Data.WHET_DUR}],
		"inv": inv, "junk": junk,
		"ad": {"left": Meta.ad_gold_left(), "amount": Meta.ad_gold_amount(), "ready": Ads.ready_to_show(), "offered": Ads.offered()}}

func v_shop() -> void:
	if is_instance_valid(merchant_pg):
		merchant_pg.refresh(_merchant_state())
		return
	panel = "shop"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/merchant_page.gd").new()
	pg.st = _merchant_state()
	pg.pick.connect(_merchant_pick)
	overlay.add_child(pg)
	merchant_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _merchant_off() -> void:
	if is_instance_valid(merchant_pg):
		merchant_pg.queue_free()
		win.visible = true
	merchant_pg = null

func _merchant_pick(id: String) -> void:
	var S = Data.S
	match id:
		"back":
			close_win()
			return
		"ad":
			_ad_gold()
			return
		"buy:potion":
			if int(S["potions"]) >= Data.POTMAX:
				merchant_pg.refused("Your belt is full, friend. Drink one first.")
			elif int(S["gold"]) < Data.pot_cost():
				merchant_pg.refused("Not enough gold for that one. Come back richer!")
			else:
				S["gold"] = int(S["gold"]) - Data.pot_cost()
				S["potions"] = int(S["potions"]) + 1
				Data.save_game()
				Sfx.play("coin")
				merchant_pg.st = _merchant_state()
				merchant_pg.confirmed(id, "A fine choice. May it keep you standing.")
				render_all()
			return
		"buy:whet":
			if Data.whets() >= Data.WHET_MAX:
				merchant_pg.refused("You carry all the whetstones you can hold.")
			elif not Data.buy_whet():
				merchant_pg.refused("Not enough gold for that one. Come back richer!")
			else:
				Data.save_game()
				Sfx.play("coin")
				merchant_pg.st = _merchant_state()
				merchant_pg.confirmed(id, "Sharp steel wins duels. Good buy.")
				render_all()
			return
		"sellall":
			var keep := []
			var g := 0
			for x in S["inv"]:
				if int(x["rar"]) == 0:
					g += Data.sell_val(x)
					Meta.track("sell")
				else:
					keep.append(x)
			S["inv"] = keep
			S["gold"] = int(S["gold"]) + g
			Data.save_game()
			Sfx.play("coin")
			merchant_pg.st = _merchant_state()
			merchant_pg.confirmed("sellall", "Done! %d gold for the lot." % g)
			render_all()
			return
	if id.begins_with("sell:"):
		var iid := id.substr(5)
		var val := 0
		for x in S["inv"]:
			if str(x["id"]) == iid:
				val = Data.sell_val(x)
		Data.sell(iid)
		Meta.track("sell")
		Sfx.play("coin")
		merchant_pg.st = _merchant_state()
		merchant_pg.confirmed(id, "Sold! %d gold in your purse." % val)
		render_all()

func _v_shop_old() -> void:
	panel = "shop"
	var S = Data.S
	var it = null
	for x in S["inv"]:
		if str(x["id"]) == sel:
			it = x
	if it == null:
		sel = ""
	var pc := Data.pot_cost()
	begin_win(true)
	add(_npc_head("res://assets/portraits/merchant.png", "Merchant Pell", "\"Potions for the road, coin for your spare loot. Fair prices, mostly.\""))
	var pot := HBoxContainer.new()
	pot.add_theme_constant_override("separation", 10)
	pot.add_child(img("res://assets/icons/potion.png", 32))
	var pl := lbl("Health Potion: heals 40%% in a duel. You carry %d/%d." % [int(S["potions"]), Data.POTMAX], 15)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pot.add_child(pl)
	var pb := btn("Buy · %d gold" % pc, _buy_potion, "buy", int(S["gold"]) < pc or int(S["potions"]) >= Data.POTMAX)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # keep the plate (and its coins) unstretched
	pot.add_child(pb)
	add(pot)
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 10)
	wh.add_child(img("res://assets/icons/whetstone.png", 32))
	var wc := Data.whet_cost()
	var wl := lbl("Whetstone: sharpens a weapon, +%d durability anywhere. You carry %d/%d." % [Data.WHET_DUR, Data.whets(), Data.WHET_MAX], 15)
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wh.add_child(wl)
	var wb := btn("Buy · %d gold" % wc, _buy_whet, "buy", int(S["gold"]) < wc or Data.whets() >= Data.WHET_MAX)
	wb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wh.add_child(wb)
	add(wh)
	if Ads.offered():
		add(_ad_gold_row())
	var left := VBoxContainer.new()
	left.add_child(lbl("Sell from your pack", 14, DIM))
	if S["inv"].size() > 0:
		var pr := HFlowContainer.new()
		for x in S["inv"]:
			pr.add_child(cell(x, v_shop))
		left.add_child(pr)
		var junk := 0
		for x in S["inv"]:
			if int(x["rar"]) == 0:
				junk += Data.sell_val(x)
		if junk > 0:
			left.add_child(btn("Sell all Common · %d gold" % junk, _sell_junk, "alt"))
	else:
		left.add_child(lbl("Your pack is empty.", 15, DIM))
	var right := VBoxContainer.new()
	if it != null:
		right.add_child(tip_card(it, S["eq"].get(it["slot"])))
		var id := str(it["id"])
		right.add_child(btn("Sell · %d gold" % Data.sell_val(it), _sell_from_shop.bind(id)))
	else:
		right.add_child(box("Pick an item to sell. Equipped items stay with you."))
	add(_split(left, right))
	var r := row()
	r.add_child(_gold_line())
	add(r)
	_top_x()

func _buy_whet() -> void:
	if not Data.buy_whet():
		return
	Data.save_game()
	Sfx.play("coin")
	v_shop()

## Sharpen a weapon with a whetstone, then refresh whichever window is open.
func _use_whet(id: String, n := 1) -> void:
	var f := Data.find_item(id)
	var used := 0
	while used < n and not f.is_empty() and Data.use_whet(f["it"]):
		used += 1
	whet_qty = 0
	if used == 0:
		return
	Data.save_game()
	Sfx.play("forge")
	toast("Sharpened: %s is at %d/%d." % [f["it"]["name"], Data.dur(f["it"]), Data.DUR_MAX])
	if panel == "smith":
		v_smith()
	elif panel == "bag":
		v_bag()

func _buy_potion() -> void:
	var c := Data.pot_cost()
	if int(Data.S["gold"]) < c or int(Data.S["potions"]) >= Data.POTMAX:
		return
	Data.S["gold"] = int(Data.S["gold"]) - c
	Data.S["potions"] = int(Data.S["potions"]) + 1
	Data.save_game()
	Sfx.play("coin")
	v_shop()

func _sell_junk() -> void:
	var keep := []
	var g := 0
	for x in Data.S["inv"]:
		if int(x["rar"]) == 0:
			g += Data.sell_val(x)
			Meta.track("sell")
		else:
			keep.append(x)
	Data.S["inv"] = keep
	Data.S["gold"] = int(Data.S["gold"]) + g
	Data.save_game()
	Sfx.play("coin")
	sel = ""
	toast("Sold for %d gold." % g)
	v_shop()

func v_board() -> void:
	panel = "board"
	var f: Dictionary = Data.S["foe"]
	var m := Data.matchup(Data.S["cls"], f["cls"])
	var s := Data.stats()
	var boss := bool(f["boss"])
	begin_win(false)
	add(head("The Road · Stage %d" % int(f["stage"])))
	var sub := HBoxContainer.new()
	sub.alignment = BoxContainer.ALIGNMENT_CENTER
	sub.add_theme_constant_override("separation", 6)
	sub.add_child(lbl(Data.region(f["stage"])["n"] + (" · Boss stage" if boss else ""), 15, GOLD if boss else DIM, null, false))
	if boss:
		sub.add_child(_ico("skull", 22))
	add(sub)
	# foe card: portrait with name plate + story
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 10)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	var bp := PanelContainer.new()
	var ps := sb("#2a1a14", "#e0453a" if boss else "#9fb4cc", 3, 0)
	ps = ps.duplicate()
	ps.shadow_color = Color("#ff3a2a80") if boss else Color(0, 0, 0, 0.25)
	ps.shadow_size = 6 if boss else 2
	bp.add_theme_stylebox_override("panel", ps)
	var bi := img("res://assets/art/boss_%s.png" % f["cls"] if boss else "res://assets/portraits/%s.png" % f["cls"], 104)
	bi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bp.add_child(bi)
	pv.add_child(bp)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", sb("#232a36", "#56607a", 2, 4))
	var nl := lbl(String(f["name"]), 13, Color.WHITE)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.custom_minimum_size.x = 104
	plate.add_child(nl)
	pv.add_child(plate)
	card.add_child(pv)
	var story := "%s rules %s. Bosses hit harder, and always drop a rune and rare spoils. Break through to open the road!" % [String(f["name"]), Data.region(f["stage"])["n"]] if boss \
		else "A %s blocks the road through %s. Beat them to move on." % [String(Data.CL[f["cls"]]["n"]).to_lower(), Data.region(f["stage"])["n"]]
	var sbox := box(story)
	sbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(sbox)
	add(card)
	# BOSS vs HERO stats
	var vs := PanelContainer.new()
	vs.add_theme_stylebox_override("panel", Frames.card())
	var vh2 := HBoxContainer.new()
	vh2.add_theme_constant_override("separation", 4)
	var fv := [int(f["hp"]), int(f["atk"]), int(f["def"]), 0]
	var hv := [int(s["hp"]), int(s["atk"]), int(s["def"]), int(Data.S["potions"])]
	vh2.add_child(_vs_col("BOSS" if boss else "FOE", Color("#ff8a7a"), fv, hv))
	var mid := CenterContainer.new()
	mid.add_child(_ico("vs", 40))
	vh2.add_child(mid)
	vh2.add_child(_vs_col("HERO", Color("#9fd0ff"), hv, fv))
	vs.add_child(vh2)
	add(vs)
	var mc := Color("#8fe08a") if m["k"] == "good" else (Color("#ff7a66") if m["k"] == "bad" else DIM)
	var ml := lbl(String(m["t"]), 13, mc)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add(ml)
	# element strip + tip
	var fel := String(f.get("el", ""))
	if fel != "":
		var wel := Data.weapon_el()
		var weak := Data.weak_to(fel)
		var strip := PanelContainer.new()
		strip.add_theme_stylebox_override("panel", sb("#17434a", "#3a8a8f", 2, 6))
		var eh := HBoxContainer.new()
		eh.alignment = BoxContainer.ALIGNMENT_CENTER
		eh.add_theme_constant_override("separation", 6)
		eh.add_child(_ico(_el_icon(fel), 20))
		eh.add_child(lbl(Data.el_name(fel), 15, Color(String(Data.ELEM[fel]["c"])), null, false))
		var gap := Control.new()
		gap.custom_minimum_size.x = 14
		eh.add_child(gap)
		eh.add_child(_ico(_el_icon(weak), 20))
		eh.add_child(lbl("Weak to " + Data.el_name(weak), 15, Color(String(Data.ELEM[weak]["c"])), null, false))
		strip.add_child(eh)
		add(strip)
		var adv := "Your %s weapon hits its weak spot for +35%%!" % Data.el_name(wel) if Data.elem_mult(wel, fel) > 1.0 else ("It resists your %s weapon (-25%%). Imbue another element at the Blacksmith." % Data.el_name(wel) if Data.elem_mult(wel, fel) < 1.0 else "Tip: the Blacksmith can imbue your weapon with %s." % Data.el_name(weak))
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		th.add_child(_ico("anvil", 24))
		var tl := lbl(adv, 13, GOLD)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		add(th)
	if not Meta.arena_open():
		var ab := PanelContainer.new()
		ab.add_theme_stylebox_override("panel", Frames.card())
		var ah := HBoxContainer.new()
		ah.alignment = BoxContainer.ALIGNMENT_CENTER
		ah.add_theme_constant_override("separation", 8)
		ah.add_child(_ico("arena", 24))
		ah.add_child(lbl("Arena opens after stage %d" % (Meta.ARENA_UNLOCK - 1), 14, DIM, null, false))
		ab.add_child(ah)
		add(ab)
	# buttons, stacked like the mockup
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	var go: Button = btn("Take the road", start_battle)
	_btn_icon(go, "atk", 26)
	go.custom_minimum_size = Vector2(minf(300.0, vw() - 90.0), 54)
	go.add_theme_font_size_override("font_size", 16)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bv.add_child(go)
	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_CENTER
	r2.add_theme_constant_override("separation", 8)
	var mp: Button = btn("World map", v_map, "alt")
	_btn_icon(mp, "map", 22)
	r2.add_child(mp)
	if Meta.arena_open():
		var ar: Button = btn("Arena", v_arena, "alt")
		_btn_icon(ar, "arena", 22)
		r2.add_child(ar)
	var no: Button = btn("Not yet", close_win, "alt")
	_btn_icon(no, "back", 20)
	r2.add_child(no)
	bv.add_child(r2)
	add(bv)

## A small pixel icon from assets/icons/ui_<n>.png.
func _ico(n: String, size: float) -> TextureRect:
	var t := img("res://assets/icons/ui_%s.png" % n, size)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t

func _el_icon(el: String) -> String:
	return {"fire": "fire", "lightning": "bolt", "ice": "ice"}.get(el, "vs")

func _btn_icon(b: Button, n: String, size: int) -> void:
	b.icon = tex("res://assets/icons/ui_%s.png" % n)
	b.add_theme_constant_override("icon_max_width", size)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

## One side of the stats comparison: icon, value and an up/down arrow against the other side.
func _vs_col(title: String, col: Color, mine: Array, other: Array) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var t := lbl(title, 15, col, F_HEAD_B, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.18)
	line.custom_minimum_size.y = 1
	v.add_child(line)
	var icons := ["heart", "atk", "def", "potion"]
	var units := [" HP", " ATK", " DEF", ""]
	for i in 4:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		h.add_child(_ico(icons[i], 20))
		var l := lbl(_num(int(mine[i])) + units[i], 14, Color.WHITE, null, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var a := int(mine[i])
		var b := int(other[i])
		# for potions only the hero's count matters; defense/attack/health: higher is better
		h.add_child(StatArrow.new(0 if a == b else (1 if a > b else -1)))
		v.add_child(h)
	return v

## Green up / red down pixel arrow (blank when equal).
class StatArrow extends Control:
	var dir := 0
	func _init(d: int) -> void:
		dir = d
		custom_minimum_size = Vector2(12, 14)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if dir == 0:
			return
		var c := Color("#4ed36a") if dir > 0 else Color("#ff5a4a")
		var up := dir > 0
		var tip := 1.0 if up else 13.0
		var base := 7.0 if up else 7.0
		var head := PackedVector2Array([Vector2(6, tip), Vector2(12, base), Vector2(0, base)])
		draw_colored_polygon(head, Color("#1a1a1a"))
		draw_colored_polygon(PackedVector2Array([Vector2(6, tip + (1.5 if up else -1.5)), Vector2(10.5, base - (0.0 if up else 0.0)), Vector2(1.5, base)]), c)
		var y0 := 7.0 if up else 1.0
		draw_rect(Rect2(3, y0, 6, 6), Color("#1a1a1a"))
		draw_rect(Rect2(4, y0, 4, 5 if up else 6), c)

## World map: the road through every region, with cleared, current and coming stages.
func v_map() -> void:
	# a layered Gemini map from the Rig Editor's World map page replaces the drawn road
	if not MapCfg.active().is_empty():
		_v_map_layered()
		return
	panel = "map"
	begin_win(false)
	var st := int(Data.S["stage"])
	var lap := int((st - 1) / float(Data.REG.size() * 10))
	add(head("World Map" + (" · Journey %d" % (lap + 1) if lap > 0 else "")))
	add(lbl("Stage %d · %s. Gold stops are cleared, castles are bosses. Tap a stop to see it." % [st, Data.region(st)["n"]], 14, DIM))
	Sfx.music("map")
	var mp = load("res://scripts/world_map.gd").new()
	mp.setup(st, String(Data.S["cls"]), minf(600.0, vw() - 64.0))
	mp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mp.picked.connect(_map_pick)
	add(mp)
	var r := row()
	r.add_child(btn("Take the road", start_battle))
	r.add_child(btn("Close", close_win, "alt"))
	add(r)
	# scroll so the hero's stop is in view
	await get_tree().process_frame
	await get_tree().process_frame
	if panel == "map" and is_instance_valid(mp):
		scroll.scroll_vertical = int(mp.position.y + mp.stop_pos(st).y - vh() * 0.4)

## The full-screen layered world map (scripts/map_screen.gd) over the window layer.
var map_screen: Control = null
func _v_map_layered() -> void:
	panel = "map"
	begin_win(false)
	win.visible = false
	Sfx.music("map")
	var ms = load("res://scripts/map_screen.gd").new()
	ms.setup(MapCfg.active(), int(Data.S["stage"]), String(Data.S["cls"]))
	ms.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	ms.menu_items = [["Lobby", "", close_win], ["Hero", "", v_hero], ["Smith", "", _open_smith],
		["Shop", "", _open_shop], ["Armory", "", v_weapons], ["Skills", "", v_skills], ["Daily", "", v_quests]]
	ms.currencies = [[Store.GOLD_ICON, _short(int(Data.S["gold"]))], [Store.GEM_ICON, _short(Store.gems())]]
	ms.picked.connect(_map_pick)
	ms.closed.connect(close_win)
	ms.road.connect(start_battle)
	overlay.add_child(ms)
	map_screen = ms
	_replace_toasts()

## The Commander page (scripts/commander_screen.gd): commanders of the player's
## civilization, level + XP books, stars, 8 gear slots, 7 skills. Opened by the
## lobby "Skills" button (the old skill web stays on the Hero page).
var cmdr_screen: Control = null

func v_commanders() -> void:
	if Data.S == null:
		return
	panel = "commanders"
	begin_win(false)
	win.visible = false
	var cs = load("res://scripts/commander_screen.gd").new()
	cs.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	cs.closed.connect(func():
		close_win()
		render_lobby())
	cs.shop.connect(func(kind: String):
		_cmdr_off()
		if kind == "gems":
			_open_gems()
		else:
			_open_shop())
	cs.weapons.connect(func():
		_cmdr_off()
		v_weapons())
	overlay.add_child(cs)
	cmdr_screen = cs

## The Weapons page (scripts/weapons_page.gd): the commanders' weapons, looks and effects.
func v_weapons() -> void:
	if Data.S == null:
		return
	panel = "weapons"
	Data.give_arm()
	begin_win(false)
	win.visible = false
	var ws = load("res://scripts/weapons_page.gd").new()
	ws.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	ws.power_of = func(w: Dictionary) -> int: return _sword_power(w, int(Data.S["lvl"]))
	ws.closed.connect(func():
		close_win()
		render_lobby())
	for way: Array in [[ws.smith, _open_smith], [ws.store, _open_treasury], [ws.season, v_pass]]:
		(way[0] as Signal).connect(func():
			_cmdr_off()
			(way[1] as Callable).call())
	ws.shop.connect(func(kind: String):
		_cmdr_off()
		if kind == "gems":
			_open_gems()
		else:
			_open_shop())
	overlay.add_child(ws)
	cmdr_screen = ws

func _cmdr_off() -> void:
	if is_instance_valid(cmdr_screen):
		cmdr_screen.queue_free()
		cmdr_screen = null
		win.visible = true

func _map_screen_off() -> void:
	if is_instance_valid(map_screen):
		map_screen.queue_free()
	map_screen = null
	if is_instance_valid(tavern_screen):
		tavern_screen.queue_free()
	tavern_screen = null
	win.visible = true

func _map_pick(stage: int) -> void:
	var cur := int(Data.S["stage"])
	var what := "Boss keep" if stage % 5 == 0 else "Road stop"
	if stage < cur:
		toast("Stage %d · %s · cleared" % [stage, what])
	elif stage == cur:
		var f: Dictionary = Data.S["foe"]
		toast("Stage %d · next: %s" % [stage, f["name"]])
	else:
		toast("Stage %d · %s · %d ahead" % [stage, what, stage - cur])

# ---------------- wardrobe and style shop ----------------
func _hero_preview(look: Dictionary, size: float, cls := "") -> Control:
	if cls == "":
		cls = String(Data.S["cls"])
	var eq: Dictionary = Data.S["eq"]
	var gear := {}
	for sl in ["weapon", "armor", "helm", "charm"]:
		gear[sl] = -1 if eq.get(sl) == null else int(eq[sl]["rar"])
	var tr := TextureRect.new()
	tr.texture = Look.build(cls, look, gear)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size * 0.95)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.add_child(tr)
	return pc

## Victory poses: collectible emotes played after the class's own victory pose.
## Level rewards and daily login streak rewards (scripts/emotes.gd).
var pose_sel := ""
func v_poses() -> void:
	panel = "poses"
	begin_win(false)
	add(head("Victory Poses"))
	add(lbl("After your class's victory pose, your hero plays the pose you pick here.", 14, DIM))
	if pose_sel == "":
		pose_sel = Emotes.equipped()
	var st: Control = load("res://scripts/emote_stage.gd").new()
	st.cls = String(Data.S["cls"])
	st.id = pose_sel
	st.custom_minimum_size = Vector2(260, 220)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.add_child(st)
	add(pc)
	var eq := Emotes.equipped()
	var none := btn("Class pose only", func(): Emotes.equip(""); pose_sel = ""; Sfx.play("click"); v_poses(), "grn" if eq == "" else "alt")
	none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add(none)
	for e in Emotes.LIST:
		var id := String(e["id"])
		var have := Emotes.has(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", Frames.card())
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		tv.add_child(lbl(String(e["n"]), 16, Color("#ffe7a8") if have else DIM, F_HEAD_B, false))
		tv.add_child(lbl(String(e["d"]) if have else Emotes.how(e), 13, DIM))
		h.add_child(tv)
		var pb := btn("View", func(): pose_sel = id; st.show_pose(id), "alt")
		pb.custom_minimum_size = Vector2(70, 40)
		h.add_child(pb)
		var b: Button
		if have:
			b = btn("Equipped" if eq == id else "Equip", func(): Emotes.equip(id); pose_sel = id; Sfx.play("click"); v_poses(), "grn" if eq == id else "red")
		else:
			b = btn("Locked", func(): pass, "alt", true)
		b.custom_minimum_size = Vector2(104, 40)
		h.add_child(b)
		card.add_child(h)
		if not have:
			card.modulate = Color(1, 1, 1, 0.75)
		add(card)
	var cb := btn("Close", v_hero, "alt")
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add(cb)

## Change the hero's looks. Free options and anything unlocked by a style bundle.
func v_wardrobe() -> void:
	panel = "wardrobe"
	var look := Look.get_look()
	begin_win(false)
	add(head("Wardrobe"))
	add(lbl("Your gear shows on your hero: rarer armour, helms and weapons shine in their rarity colour.", 14, DIM))
	var pv := _hero_preview(look, 280.0)
	pv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add(pv)
	var groups := [["Face", "face", Look.FACES], ["Beard", "beard", Look.BEARDS], ["Hair", "hair", Look.HAIR_STYLES], ["Hair colour", "hairc", Look.HAIR_COLORS], ["Skin", "skin", Look.SKINS],
		["Outfit", "outfit", Look.OUTFITS], ["Cloak", "cloak", Look.CLOAKS], ["Accessory", "acc", Look.ACCS]]
	for gr in groups:
		add(lbl(gr[0], 14, DIM))
		var r := row()
		for id in gr[2]:
			var kind: String = gr[1]
			var iid: String = id
			var nm: String = gr[2][id][0]
			var have := Look.owned(kind, iid)
			var on: bool = String(look.get(kind, "")) == iid
			var b: Button
			if have:
				b = btn(nm, func(): _set_look(kind, iid), "grn" if on else "alt")
			else:
				var bundle := Look.needs(kind, iid)
				b = btn(nm + " · " + Store.name_of(bundle).split(" ")[0], func(): _show_bundle(bundle), "alt")
				b.modulate = Color(1, 1, 1, 0.7)
			if kind in ["hairc", "skin"] or (kind in ["outfit", "cloak"] and String(gr[2][id][1]) != ""):
				var swi := Image.create(12, 12, false, Image.FORMAT_RGBA8)
				swi.fill(Color(gr[2][id][1]))
				b.icon = ImageTexture.create_from_image(swi)
			r.add_child(b)
		add(r)
	var hr := row()
	hr.add_child(btn("Helm: " + ("shown" if bool(look.get("helm", true)) else "hidden"), func(): _set_look("helm", not bool(look.get("helm", true))), "alt"))
	hr.add_child(btn("Crown Treasury", _open_treasury))
	hr.add_child(btn("Close", close_win, "alt"))
	add(hr)

func _set_look(kind: String, v) -> void:
	var look := Look.get_look()
	if typeof(v) == TYPE_STRING and not Look.owned(kind, v):
		return
	look[kind] = v
	if kind in ["outfit", "cloak", "acc"]:
		look["leader"] = ""
	Data.save_game()
	Sfx.play("click")
	v_wardrobe()

func _show_bundle(id: String) -> void:
	sel = id
	if Treasury.has_item(id):
		tr_tab = "leaders"
		v_treasury()
		return
	v_style_shop()

## Style bundles for real money. Cosmetic only: no power is sold.
func v_style_shop() -> void:
	panel = "style_shop"
	begin_win(false)
	add(head("Style Shop"))
	add(lbl("Special bundles of outfits, cloaks and accessories. Looks only: they never change your stats.", 14, DIM))
	if Store.test_mode():
		add(box("[color=#ffd24a]Test mode.[/color] Purchases are free while the game is in testing. Real prices apply after release on Google Play."))
	for id in Store.ORDER:
		var bd: Dictionary = Store.BUNDLES[id]
		var look := Look.get_look().duplicate()
		for k in bd["look"]:
			look[k] = bd["look"][k]
		look["helm"] = false
		var pc := PanelContainer.new()
		var gold := bool(bd.get("best", false))
		pc.add_theme_stylebox_override("panel", sb("#2a2310" if gold else "#1b2029", "#ffd24a" if (gold or sel == id) else "#46506a", 3, 10))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.add_child(_hero_preview(look, 120.0))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(lbl(String(bd["n"]) + ("  ★ Best value" if gold else ""), 17, GOLD if gold else Color.WHITE))
		v.add_child(lbl(String(bd["d"]), 14, DIM))
		var iid: String = id
		if Store.owns(id):
			v.add_child(btn("Owned · Wear it", func(): _wear_bundle(iid), "grn"))
		else:
			v.add_child(btn("Buy · %s" % Store.price(id), func(): _buy_bundle(iid)))
		hb.add_child(v)
		pc.add_child(hb)
		add(pc)
	var r := row()
	r.add_child(btn("Restore purchases", _restore_bundles, "alt"))
	r.add_child(btn("Crown Treasury", _open_treasury, "alt"))
	r.add_child(btn("Wardrobe", v_wardrobe, "alt"))
	r.add_child(btn("Close", close_win, "alt"))
	add(r)

func _buy_bundle(id: String) -> void:
	if Store.gems() < Store.cost(id):
		_need_gems(Store.cost(id))
		return
	Store.buy(id, func(ok: bool):
		if ok:
			Sfx.play("loot")
			_wear_bundle(id)
			toast("%s unlocked!" % Store.BUNDLES[id]["n"])
		else:
			toast("Purchase not completed.")
		if panel == "style_shop":
			v_style_shop())

func _wear_bundle(id: String) -> void:
	var look := Look.get_look()
	for k in Store.BUNDLES[id]["look"]:
		look[k] = Store.BUNDLES[id]["look"][k]
	look["leader"] = ""
	Data.save_game()
	if panel == "style_shop":
		v_style_shop()

func _restore_bundles() -> void:
	if Store.test_mode():
		toast("Restoring works after release on Google Play.")
		return
	Store.restore(func(n: int): toast("Restored %d bundles." % n))

# ---------------- Crown Treasury: the official store (scripts/treasury.gd) ----------------
var tr_tab := "daily"   # daily | supply | gems | chests | leaders | weapons | effects
var tr_cls := ""         # class filter, "" = all

## The store open on one of its tabs (a letter's button).
func open_store_tab(t: String) -> void:
	tr_tab = t
	_open_treasury()

func _open_treasury() -> void:
	sel = ""
	tr_cls = ""
	tr_item = ""
	v_treasury()

var tr_item := ""   # the item whose page is open; "" = the grid of tiles

const TR_TABS := [["daily", "Daily"], ["supply", "Supplies"], ["gems", "Gems"], ["chests", "Chests"], ["leaders", "Leaders"], ["weapons", "Weapons"], ["moves", "Moves"], ["effects", "Effects"]]
const TR_GOLD := Color("#f2b03a")

## The store's categories with Yahya's Shop page names, hidden ones left out.
func _tr_tabs() -> Array:
	var out := []
	for tb in TR_TABS:
		if not ShopCfg.tab_hidden(String(tb[0])):
			out.append([tb[0], ShopCfg.tab_name(String(tb[0]), String(tb[1]))])
	return out if not out.is_empty() else TR_TABS

## A flat style with its own colours (no glass mapping), a rounder corner and
## a thicker bottom edge for a pressable, raised look.
func _tsb(bg: Color, border: Color, r := 14, bw := 2, bottom := -1, pad := 6) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.border_width_bottom = bw if bottom < 0 else bottom
	st.set_corner_radius_all(r)
	st.anti_aliasing = true
	st.set_content_margin_all(pad)
	return st

## Store buttons on Yahya's three painted plates: cash = real money (blue), gold = in-game
## gold and claims (gold), own = already owned, still usable (grey), off = can't (dark grey).
const TR_PLATE := {
	"cash": ["store_buy", Color.WHITE, Color.WHITE],
	"gold": ["store_gold", Color.WHITE, Color("#3b2405")],
	"own": ["store_grey", Color.WHITE, Color("#fff2c8")],
	"off": ["store_grey", Color(0.62, 0.62, 0.66), Color(1, 1, 1, 0.6)],
}

func _tr_plate(kind: String, h: float, shade := 1.0) -> PlateBox:
	var p: Array = TR_PLATE.get(kind, TR_PLATE["cash"])
	var c: Color = p[1]
	return PlateBox.make(tex("res://assets/art/buttons/%s.png" % p[0]), Color(c.r * shade, c.g * shade, c.b * shade), h * 0.45)

func _tr_btn(text: String, cb: Callable, kind := "cash", h := 50.0) -> Button:
	var b := Button.new()
	b.text = ShopCfg.label(text).to_upper()
	b.custom_minimum_size = Vector2(0, h)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_font_override("font", F_HEAD_B)
	b.add_theme_font_size_override("font_size", 14)
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, _tr_plate(kind, h))
	b.add_theme_stylebox_override("pressed", _tr_plate(kind, h, 0.82))
	var fc: Color = TR_PLATE.get(kind, TR_PLATE["cash"])[2]
	for f in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(f, fc)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.0 if kind == "gold" else 0.45))
	b.add_theme_constant_override("outline_size", 3)
	b.disabled = kind == "off"
	b.pressed.connect(_on_btn.bind(cb))
	_money_btn(b, 22)
	if b.icon != null:   # the coin or gem stands on the plain middle, not on the carved end
		for st in ["normal", "hover", "focus", "disabled", "pressed"]:
			b.get_theme_stylebox(st).content_margin_left = h * 0.8
	BuyFx.attach(b)
	return b

## The little price tag at the bottom of a tile (the tile itself is the button).
func _tr_tag(text: String, kind: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var fc: Color = TR_PLATE.get(kind, TR_PLATE["cash"])[2]
	pc.add_theme_stylebox_override("panel", _tr_plate(kind, 32))
	pc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pc.custom_minimum_size = Vector2(0, 32)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := _money_icon(text)
	if ic != "":
		var cc2 := CenterContainer.new()
		cc2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc2.add_child(money("gems" if ic == Store.GEM_ICON else "gold", _money_strip(text).to_upper(), 12, fc, F_HEAD_B))
		pc.add_child(cc2)
		return pc
	var l := lbl(text.to_upper(), 12, fc, F_HEAD_B, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc

func v_treasury() -> void:
	panel = "treasury"
	begin_win(true)
	_tr_header()
	if tr_item != "":
		_tr_detail()
		return
	# Yahya's layout: categories down a rail on the left, the shelf on the right
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.add_child(_tr_rail())
	var shelf := VBoxContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.add_theme_constant_override("separation", 8)
	body.add_child(shelf)
	add(body)
	var wb := win_box
	win_box = shelf
	_tr_shelf()
	win_box = wb
	_tr_links()

## The shelf of the open category: wide offer cards for chests and leaders,
## a grid of tiles for the rest.
func _tr_shelf() -> void:
	if tr_tab == "gems":
		_tr_gems_shelf()
		return
	if tr_tab == "daily":
		OffersShelf.daily(self)
		return
	if tr_tab == "supply":
		OffersShelf.supply(self)
		return
	_tr_tabs_and_chips(false)
	if tr_tab in ["chests", "leaders"]:
		var any := false
		for tier in [3, 2, 1, 0]:
			var ids: Array = []
			for lid in Treasury.LEADER_ORDER:
				var l: Dictionary = Treasury.LEADERS[lid]
				if int(l["tier"]) != tier or (tr_cls != "" and String(l["cls"]) != tr_cls):
					continue
				# Yahya (Dec 13): only leaders whose card he has painted are shown
				if not ResourceLoader.exists("res://assets/art/store_cards/%s.png" % lid):
					continue
				var lpid: String = ("pack_" if tr_tab == "chests" else "ldr_") + lid
				if ShopCfg.hidden(lpid):
					continue
				ids.append(lpid)
			if ids.is_empty():
				continue
			any = true
			add(_tr_section(String(Treasury.TIERS[tier]["n"]) + " Heroes", Treasury.tier_col(tier), tier))
			var cg := _tr_card_grid()
			# Yahya (Dec 19): leaders two to a row, the rest three
			if tr_tab == "leaders":
				cg.columns = 2
			tr_cols = cg.columns
			for pid in ids:
				cg.add_child(_tr_offer(String(pid)))
			add(cg)
		if not any:
			add(lbl("Nothing for this class here yet.", 13, DIM))
		return
	var ids: Array = []
	if Data.OLD_ARMS and tr_tab == "weapons" and (tr_cls == "" or tr_cls == "infantry"):
		for w in Data.shop_swords():
			ids.append("gold_" + String(w["id"]))
	for lid in Treasury.LEADER_ORDER:
		var l: Dictionary = Treasury.LEADERS[lid]
		if tr_cls != "" and String(l["cls"]) != tr_cls:
			continue
		match tr_tab:
			"chests": ids.append("pack_" + lid)
			"leaders": ids.append("ldr_" + lid)
			"weapons": ids.append("wsk_" + String(l["w"]))
			"effects": ids.append("wfx_" + String(l["fx"]))
	# looks and effects won in a Battle Pass are not sold, but an owner wears them from here
	for w in (Treasury.WSKINS if tr_tab == "weapons" else Treasury.EFFECTS if tr_tab == "effects" else {}):
		var won := ("wsk_" if tr_tab == "weapons" else "wfx_") + String(w)
		if Store.owns(won) and not ids.has(won):
			ids.push_front(won)
	if tr_tab == "moves":
		for m in Moves.SHOP:
			if tr_cls == "" or tr_cls in m["cls"]:
				ids.append(String(m["pid"]))
	# Yahya's Shop page: cards he hid are not shown (a weapon or effect shared
	# by two leaders is shown once)
	var seen := {}
	ids = ids.filter(func(pid) -> bool:
		if ShopCfg.hidden(String(pid)) or seen.has(pid):
			return false
		seen[pid] = true
		return true)
	# Yahya (Dec 14): weapons he has painted a wide card for show as wide cards first
	# Dec 18: effects too, as "fx_<id>"
	if tr_tab in ["weapons", "effects"]:
		var rest: Array = []
		var cg := _tr_card_grid()
		for pid in ids:
			if ResourceLoader.exists("res://assets/art/store_cards/%s.png" % _tr_art_key(String(pid))):
				cg.add_child(_tr_art_offer(String(pid)))
			else:
				rest.append(pid)
		if cg.get_child_count() > 0:
			add(cg)
		ids = rest
	var grid := GridContainer.new()
	grid.columns = 3 if vw() >= 700.0 else 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for pid in ids:
		grid.add_child(_tr_tile(String(pid)))
	add(grid)
	if ids.is_empty() and tr_tab == "moves":
		add(lbl("No store moves for this class yet. More are coming.", 13, DIM))

## The Gems tab: gem packs for real money, then gold packs for gems.
func _tr_gems_shelf() -> void:
	add(_tr_section("Gem Packs", Color("#e0405a")))
	add(rt("[center][color=#d7dce6]Gems buy everything in the store.[/color] [color=#ffd24a]The first time you buy each pack, its gems are doubled.[/color][/center]", 12))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in Store.GEM_PACKS.size():
		var gp: Dictionary = Store.GEM_PACKS[i]
		grid.add_child(_tr_pack_tile("res://assets/art/store/gems_%d.png" % (i + 1), Store.GEM_ICON, i,
			String(gp["n"]), "%s gems" % _commas(int(gp["gems"])), int(gp.get("bonus", 0)), bool(gp.get("best", false)),
			BuyFx.attach(_tr_btn(Store.pack_price(String(gp["pid"])), _tr_buy_gems.bind(String(gp["pid"])), "cash", 40), true), Store.first_bonus(String(gp["pid"]))))
	add(grid)
	add(_tr_section("Gold", TR_GOLD))
	var g2 := GridContainer.new()
	g2.columns = 4 if vw() >= 700.0 else 2
	g2.add_theme_constant_override("h_separation", 6)
	g2.add_theme_constant_override("v_separation", 6)
	for i in Store.GOLD_PACKS.size():
		var gp: Dictionary = Store.GOLD_PACKS[i]
		var c := int(gp["cost"])
		g2.add_child(_tr_pack_tile("res://assets/art/store/gold_%d.png" % (i + 1), Store.GOLD_ICON, i,
			String(gp["n"]), "%s gold" % _commas(int(gp["gold"])), 0, false,
			BuyFx.attach(_tr_btn("%s %d" % [GEM_MARK, c], _tr_buy_gold.bind(String(gp["id"])), "gold" if Store.gems() >= c else "off", 40), true)))
	add(g2)
	if Store.test_mode():
		add(rt("[center][color=#ffd24a]Test mode: gem packs are free until Google Play billing is connected.[/color][/center]", 11))

## One pack: picture (Gemini art when it exists, else the currency icon, bigger
## for bigger packs), name, amount, a bonus ribbon and the buy button.
func _tr_pack_tile(art: String, icon: String, i: int, n: String, amount: String, bonus: int, best: bool, b: Button, twice := 0) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _tsb(Color(0.16, 0.08, 0.05, 0.85), Color("#ffd979") if best else Color(TR_GOLD, 0.45), 12, 2, 4, 6))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	var top := lbl("BEST VALUE" if best else ("+%d%% BONUS" % bonus if bonus > 0 else " "), 10, Color("#ffd24a") if best else Color("#8ff0c0"), F_HEAD_B, false)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(top)
	var cc := CenterContainer.new()
	cc.custom_minimum_size = Vector2(0, 64)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var has_art := ResourceLoader.exists(art)
	var pic := img(art if has_art else icon, 60.0 if has_art else 30.0 + i * 6.0)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cc.add_child(pic)
	v.add_child(cc)
	var am := lbl(amount.to_upper(), 15, Color("#fff2c8"), F_HEAD_B, false)
	am.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	am.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	am.add_theme_constant_override("outline_size", 3)
	v.add_child(am)
	var nl := lbl(n, 11, Color("#d8c8a8"), F_BODY, false)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	if twice > 0:   # the first purchase of this pack gives its gems twice
		nl.text = "First time: +%s more" % _commas(twice)
		nl.add_theme_color_override("font_color", Color("#ffd24a"))
		var x2 := lbl("x2", 17, Color("#fff2c8"), F_HEAD_B, false)
		x2.add_theme_stylebox_override("normal", _tsb(Color("#b3202f"), Color("#ffd979"), 15, 2, -1, 5))
		x2.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		x2.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		x2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(x2)
	v.add_child(b)
	return pc

func _tr_buy_gems(pid: String) -> void:
	var got := int(Store.gem_pack(pid)["gems"]) + Store.first_bonus(pid)
	Store.buy_gems(pid, func(ok: bool):
		if ok:
			Sfx.play("coin")
			toast("+%s gems!" % _commas(got))
		else:
			toast("The purchase did not go through.")
		if panel == "treasury":
			v_treasury())

func _tr_buy_gold(id: String) -> void:
	if Store.buy_gold(id):
		Sfx.play("coin")
		toast("Gold added to your purse!")
	else:
		toast("Not enough gems.")
	v_treasury()

## Not enough gems for something: say so and open the Gems tab.
func _need_gems(c: int) -> void:
	toast("You need %s gems. Get more here." % _commas(c - Store.gems()) if c > Store.gems() else "Not enough gems.")
	_open_gems()

func _open_gems() -> void:
	sel = ""
	tr_cls = ""
	tr_item = ""
	tr_tab = "gems"
	v_treasury()

## Small links under the store: restore, outfit bundles, wardrobe.
func _tr_links() -> void:
	var r := HFlowContainer.new()
	r.alignment = FlowContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("h_separation", 6)
	for it in [["Restore purchases", _restore_bundles], ["Outfit bundles", v_style_shop], ["Wardrobe", v_wardrobe]]:
		var lb := LinkButton.new()
		lb.text = String(it[0])
		lb.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
		lb.add_theme_font_size_override("font_size", 13)
		lb.add_theme_color_override("font_color", Color("#cfe6ff"))
		lb.pressed.connect(_on_btn.bind(it[1]))
		r.add_child(lb)
		if it[0] != "Wardrobe":
			r.add_child(lbl("·", 13, Color(1, 1, 1, 0.4), null, false))
	add(r)

func _tr_tabs_and_chips(top_tabs := true) -> void:
	if not top_tabs:
		_tr_chips()
		return
	# tabs: one segmented bar
	var seg := PanelContainer.new()
	seg.add_theme_stylebox_override("panel", _tsb(Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.16), 22, 1, -1, 3))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	seg.add_child(tabs)
	for tb in _tr_tabs():
		var on: bool = tr_tab == tb[0]
		var b := Button.new()
		b.text = String(tb[1]).to_upper()
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 2.0 + String(tb[1]).length()  # longer names get more room
		b.clip_text = true
		b.add_theme_font_override("font", F_HEAD_B)
		b.add_theme_font_size_override("font_size", 10)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, Color("#3b2405") if on else Color("#e6eaf2"))
		var st := _tsb(TR_GOLD, Color("#ffe6a0"), 19, 1, 3, 2) if on else _tsb(Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), 19, 0, 0, 2)
		for stn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(stn, st)
		b.pressed.connect(_tap_ok.bind(_tr_tab.bind(String(tb[0]))))
		tabs.add_child(b)
	add(seg)
	_tr_chips()

## Class filter chips: leaders and weapons belong to one type of hero.
func _tr_chips() -> void:
	if tr_tab != "effects":
		var fl := HBoxContainer.new()
		fl.alignment = BoxContainer.ALIGNMENT_CENTER
		fl.add_theme_constant_override("separation", 6)
		var opts: Array = [""]
		opts.append_array(Data.ORDER)
		for c in opts:
			var on: bool = c == tr_cls
			var t := Button.new()
			t.custom_minimum_size = Vector2(58 if c == "" else 46, 46)
			if c == "":
				t.text = "ALL"
				t.add_theme_font_override("font", F_HEAD_B)
				t.add_theme_font_size_override("font_size", 11)
				t.add_theme_color_override("font_color", Color("#3b2405") if on else Color("#e6eaf2"))
			else:
				t.icon = tex("res://assets/icons/%s.png" % c)
				t.expand_icon = true
				t.tooltip_text = String(Data.CL[c]["n"])
			# Yahya (Dec 17): solid chips, no see-through. His Gemini round frames
			# (assets/art/store/chip_on.png / chip_off.png) are used when they exist.
			var st2: StyleBox = _tr_chip_style(on)
			for stn in ["normal", "hover", "pressed", "focus"]:
				t.add_theme_stylebox_override(stn, st2)
			t.pressed.connect(_tap_ok.bind(_tr_cls.bind(String(c))))
			fl.add_child(t)
		add(fl)

func _tr_chip_style(on: bool) -> StyleBox:
	var art := "res://assets/art/store/chip_%s.png" % ("on" if on else "off")
	if ResourceLoader.exists(art):
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex(art)
		sbt.set_texture_margin_all(16)
		sbt.set_content_margin_all(6)
		return sbt
	if on:
		return _tsb(Color("#f5b53d"), Color("#ffe6a0"), 18, 2, 4, 5)
	return _tsb(Color("#3d2412"), Color("#c9973c"), 18, 2, 4, 5)

## Title, gold balance, close; one short line on what the store sells.
func _tr_header() -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	# Yahya (Dec 18): an icon beside the title (his own emblem when assets/art/store/title_icon.png exists)
	var ti_path := "res://assets/art/store/title_icon.png"
	var ti := img(ti_path if ResourceLoader.exists(ti_path) else "res://assets/art/store/rail_chests.png", 34)
	ti.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ti)
	var tl := head("Crown Treasury", 18)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hb.add_child(tl)
	var gp := PanelContainer.new()
	gp.add_theme_stylebox_override("panel", _tsb(Color(0, 0, 0, 0.3), Color(TR_GOLD, 0.8), 16, 2, -1, 6))
	gp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gp.add_child(money("gold", _commas(int(Data.S["gold"])), 14, Color("#ffd979"), F_HEAD_B))
	hb.add_child(gp)
	# gems: tap to buy more (the Gems tab)
	var gb := Button.new()
	gb.text = "%s  +" % _commas(Store.gems())
	gb.icon = tex(Store.GEM_ICON)
	gb.add_theme_constant_override("icon_max_width", 18)
	gb.add_theme_font_override("font", F_HEAD_B)
	gb.add_theme_font_size_override("font_size", 14)
	gb.add_theme_color_override("font_color", Color("#ffb3c4"))
	gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for stn in ["normal", "hover", "pressed", "focus"]:
		gb.add_theme_stylebox_override(stn, _tsb(Color(0, 0, 0, 0.3 if stn != "hover" else 0.45), Color("#e0405a", 0.8), 16, 2, -1, 6))
	gb.tooltip_text = "Gems: buy store items with them. Tap to get more."
	gb.pressed.connect(_on_btn.bind(_tr_tab.bind("gems")))
	hb.add_child(gb)
	var x := Button.new()
	x.text = "✕"
	x.custom_minimum_size = Vector2(36, 36)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.add_theme_font_size_override("font_size", 16)
	for stn in ["normal", "hover", "pressed", "focus"]:
		x.add_theme_stylebox_override(stn, _tsb(Color(1, 1, 1, 0.12 if stn != "hover" else 0.2), Color(1, 1, 1, 0.35), 18, 2, -1, 4))
	x.pressed.connect(_on_btn.bind(close_win))
	hb.add_child(x)
	add(hb)
	var line := "[color=#d7dce6]Leaders, finishes and effects are looks only. [color=#f2b03a]Gold swords[/color] and [color=#7fc8ff]moves[/color] are real power.[/color]"
	if Store.test_mode():
		line += "  [color=#ffd24a]· Test mode: purchases are free.[/color]"
	add(rt(line, 12))

## One item in the grid: picture, tier, name and price. Tap for its page.
func _tr_tile(pid: String) -> Control:
	var gold := pid.begins_with("gold_")
	var nm := ""
	var tc := TR_GOLD
	var tier_txt := "GOLD SWORD"
	var cls := ""
	var tag := ""
	var tag_kind := "cash"
	var badge := ""
	var art: Control
	var mv := Moves.by_pid(pid)
	if not mv.is_empty():
		tc = Treasury.tier_col(3)
		tier_txt = "COMBAT MOVE"
		nm = String(ShopCfg.val(pid, "n", mv["n"]))
		art = _tr_move_art(mv, 104.0)
		if Store.owns(pid):
			tag = "Owned"
			tag_kind = "own"
		else:
			tag = String(Store.price(pid))
	elif gold:
		var id := pid.trim_prefix("gold_")
		var w := Data.arm_find(id)
		nm = String(w["n"])
		cls = "infantry"
		var ic := img(Data.arm_icon(w), 118)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art = ic
		if Data.arm_owned(id):
			tag = "✓ Carried" if Data.sig_id("infantry") == id else "Owned"
			tag_kind = "own"
		elif String(Data.S["cls"]) != "infantry":
			tag = "Infantry only"
			tag_kind = "off"
		else:
			tag = "◆ " + _commas(int(w["gold"]))
			tag_kind = "gold" if int(Data.S["gold"]) >= int(w["gold"]) else "off"
	else:
		var it := Treasury.item(pid)
		var k := String(it["kind"])
		var key := Treasury.key_of(pid)
		var tier := int(it["tier"])
		tc = Treasury.tier_col(tier)
		tier_txt = String(Treasury.TIERS[tier]["n"]).to_upper()
		nm = String(it["n"])
		match k:
			"pack", "ldr":
				cls = String(Treasury.LEADERS[key]["cls"])
				art = _champ_art(key, 116.0) if Treasury.is_champ(key) else _hero_preview(_tr_look(key), 110.0, cls)
				if k == "pack":
					var full := Treasury.pack_full_price(key)
					var now := float(Store.cost(pid))
					badge = "-%d%%" % int(roundf((1.0 - now / maxf(0.01, full)) * 100.0))
			"wsk":
				cls = Treasury.cls_of(key)
				art = _tr_weapon_img(key, 110.0)
			"wfx":
				art = _tr_swatch(key, null, Vector2(112, 104))
		if Store.owns(pid):
			var worn := false
			match k:
				"ldr": worn = Treasury.worn_leader() == key
				"pack": worn = Treasury.worn_leader() == key and Treasury.fx_id() == String(Treasury.LEADERS[key]["fx"])
				"wsk": worn = Treasury.skin_of(cls) == key
				"wfx": worn = Treasury.fx_id() == key
			tag = "✓ In use" if worn else "Owned"
			tag_kind = "own"
		else:
			tag = String(Store.price(pid))
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 252)
	b.tooltip_text = nm
	var st := _tsb(Color(tc, 0.16), Color(tc, 0.75), 16, 2, 4, 0)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("focus", st)
	b.add_theme_stylebox_override("hover", _tsb(Color(tc, 0.26), Color(tc.lightened(0.2), 0.95), 16, 2, 4, 0))
	b.add_theme_stylebox_override("pressed", _tsb(Color(tc, 0.3), Color(tc, 0.95), 16, 2, 2, 0))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8; v.offset_right = -8; v.offset_top = 8; v.offset_bottom = -10
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	# picture on a dark well, tier ribbon and discount badge on top
	var cc := _tr_well(tc, 122.0)
	cc.add_child(art)
	v.add_child(cc.get_parent())
	var rib := lbl(tier_txt, 10, tc.lightened(0.25), F_HEAD_B, false)
	rib.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	rib.add_theme_constant_override("outline_size", 4)
	rib.position = Vector2(14, 12)
	b.add_child(rib)
	if badge != "":
		var bp := PanelContainer.new()
		bp.add_theme_stylebox_override("panel", _tsb(Color("#e8433a"), Color("#ffb0a0"), 10, 1, 2, 3))
		bp.add_child(lbl(badge, 11, Color.WHITE, F_HEAD_B, false))
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bp.position = Vector2(-52, 10)
		b.add_child(bp)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not mv.is_empty():
		for c in mv["cls"]:
			row2.add_child(img("res://assets/icons/%s.png" % c, 14))
		row2.add_child(lbl(" & ".join(mv["cls"].map(func(c): return String(Data.CL[c]["n"]))).to_upper(), 10, Color("#c9cfdb"), F_HEAD_B, false))
	elif cls != "" and not Treasury.for_all(pid.trim_prefix("wsk_")):
		row2.add_child(img("res://assets/icons/%s.png" % cls, 14))
		row2.add_child(lbl(String(Data.CL[cls]["n"]).to_upper() + (" ONLY" if gold else ""), 10, Color("#c9cfdb"), F_HEAD_B, false))
	else:
		row2.add_child(lbl("ALL WEAPONS", 10, Color("#c9cfdb"), F_HEAD_B, false))
	v.add_child(row2)
	var nl := lbl(nm, 13, tc.lightened(0.4), F_HEAD_B)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	nl.add_theme_constant_override("outline_size", 4)
	v.add_child(nl)
	v.add_child(_tr_tag(tag, tag_kind))
	_ignore_mouse(v)
	b.pressed.connect(_tap_ok.bind(_tr_open.bind(pid)))
	return b

const TR_RAIL := {"daily": "res://assets/art/store/rail_daily.png", "supply": "res://assets/art/store/rail_supply.png", "gems": "res://assets/icons/gem_currency.png", "chests": "res://assets/art/store/rail_chests.png",
	"leaders": "res://assets/art/store/rail_leaders.png", "weapons": "res://assets/art/store/rail_weapons.png",
	"moves": "res://assets/art/store/rail_moves.png", "effects": "res://assets/art/store/rail_effects.png"}

## The category rail on the left of the store (icon over name, the open one lit).
func _tr_rail() -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _tsb(Color(0.12, 0.07, 0.03, 0.55), Color(TR_GOLD, 0.35), 12, 1, -1, 3))
	pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	for tb in _tr_tabs():
		var on: bool = tr_tab == tb[0]
		var b := Button.new()
		b.custom_minimum_size = Vector2(66, 70)
		b.tooltip_text = String(tb[1])
		var st := _tsb(Color("#f5b53d") if on else Color(1, 1, 1, 0.0), Color("#ffe6a0") if on else Color(1, 1, 1, 0.0), 10, 2 if on else 0, 4 if on else 0, 2)
		if on:
			st.bg_color = Color("#8a4a12")
			st.border_color = Color("#ffd979")
		for stn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(stn, st)
		var bv := VBoxContainer.new()
		bv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 1)
		var cc := CenterContainer.new()
		var ic_path := String(TR_RAIL.get(tb[0], "res://assets/icons/store.png"))
		if not ResourceLoader.exists(ic_path):  # until Yahya's icon is in
			ic_path = Tavern.chest_tex("gold") if tb[0] == "daily" else "res://assets/art/store/gems_2.png"
		var ic := img(ic_path, 38)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if not on:
			ic.modulate = Color(1, 1, 1, 0.75)
		cc.add_child(ic)
		bv.add_child(cc)
		var nl := lbl(String(tb[1]), 11, Color("#fff2c8") if on else Color("#d8c8a8"), F_HEAD_B, false)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		nl.add_theme_constant_override("outline_size", 3)
		bv.add_child(nl)
		b.add_child(bv)
		if tb[0] == "supply" and Offers.waiting() > 0:  # a gift to claim today
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", _tsb(Color("#e8322f"), Color.WHITE, 6, 1, -1, 0))
			dot.position = Vector2(50, 4)
			dot.size = Vector2(12, 12)
			b.add_child(dot)
		_ignore_mouse(b)
		b.pressed.connect(_tap_ok.bind(_tr_tab.bind(String(tb[0]))))
		v.add_child(b)
	return pc

## A gold-edged title bar between groups of offers.
func _tr_section(text: String, tc: Color, tier := -1) -> Control:
	var pc := PanelContainer.new()
	var st: StyleBox = _tsb(Color("#5a2e0e").lerp(tc, 0.18), Color("#ffd979"), 10, 2, 4, 4)
	# Yahya's Gemini ribbon for this tier (assets/art/store/section_<tier>.png), when it exists
	var art := "res://assets/art/store/section_%d.png" % tier
	if tier >= 0 and ResourceLoader.exists(art):
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex(art)
		sbt.texture_margin_left = 56
		sbt.texture_margin_right = 56
		# the band is the lower 3/4 of the picture (the tails rise above it): centre the words on the band
		sbt.content_margin_top = 14
		sbt.content_margin_bottom = 2
		pc.custom_minimum_size = Vector2(0, 48)
		st = sbt
	elif ResourceLoader.exists("res://assets/art/offers/ribbon.png"):
		# the other headings wear his crimson ribbon; the words sit on the middle of the cloth
		var rb := PlateBox.make(tex("res://assets/art/offers/ribbon.png"))
		rb.cap_l = 1.14
		rb.cap_r = 0.53
		rb.content_margin_bottom = 10
		pc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pc.custom_minimum_size = Vector2(0, 50)
		st = rb
	pc.add_theme_stylebox_override("panel", st)
	var l := lbl(text.to_upper(), 16, Color("#ffd979"), F_HEAD_B, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color("#3b1a05"))
	l.add_theme_constant_override("outline_size", 5)
	pc.add_child(l)
	return pc

## A wide offer card (Yahya's reference): the leader on the left, his weapon
## with its effect in the middle, what is inside as small chips, a discount
## ribbon top right, the name along the bottom and the price button on the right.
func _tr_offer(pid: String) -> Control:
	var it := Treasury.item(pid)
	var key := Treasury.key_of(pid)
	if ResourceLoader.exists("res://assets/art/store_cards/%s.png" % key):
		return _tr_art_offer(pid)
	var l: Dictionary = Treasury.LEADERS[key]
	var tier := int(it["tier"])
	var tc := Treasury.tier_col(tier)
	var cls := String(l["cls"])
	var pack := String(it["kind"]) == "pack"
	var owned := Store.owns(pid)
	var card := Button.new()
	card.custom_minimum_size = Vector2(0, 168)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = String(it["n"])
	card.clip_contents = true
	var st := _tsb(tc.darkened(0.55), Color("#ffd979").lerp(tc, 0.3), 12, 2, 5, 0)
	for stn in ["normal", "hover", "focus"]:
		card.add_theme_stylebox_override(stn, st)
	card.add_theme_stylebox_override("pressed", _tsb(tc.darkened(0.62), Color("#ffd979"), 12, 2, 3, 0))
	# sun rays behind everything
	var rays := Control.new()
	rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rays.draw.connect(func():
		var sz := rays.size
		if sz.x < 10.0 or sz.y < 10.0:
			return
		var c := Vector2(sz.x * 0.62, sz.y * 0.42)
		for i in 14:
			var a0 := TAU * float(i) / 14.0
			var a1 := a0 + TAU / 28.0
			rays.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * 420.0, c + Vector2(cos(a1), sin(a1)) * 420.0]), Color(tc.lightened(0.3), 0.10))
		rays.draw_circle(c, 46.0, Color(tc.lightened(0.5), 0.12)))
	card.add_child(rays)
	# leader on the left, feet on the name band
	var art: Control = _champ_art(key, 150.0) if Treasury.is_champ(key) else _hero_preview(_tr_look(key), 128.0, cls)
	var lw := Control.new()
	lw.position = Vector2(-4, 2)
	lw.size = Vector2(120, 150)
	art.position = Vector2.ZERO
	art.size = Vector2(120, 150)
	if art is TextureRect:
		(art as TextureRect).custom_minimum_size = Vector2(120, 150)
	lw.add_child(art)
	card.add_child(lw)
	# weapon with its effect in the middle
	var wtex: Texture2D = null
	var wimg := _tr_weapon_img(String(l["w"]), 64.0)
	wtex = wimg.texture
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mid.position = Vector2(112, 26)
	mid.size = Vector2(110, 72)
	var sw := _tr_swatch(String(l["fx"]), wtex, Vector2(110, 72))
	sw.size = Vector2(110, 72)
	mid.add_child(sw)
	wimg.position = Vector2(23, 4)
	wimg.size = Vector2(64, 64)
	mid.add_child(wimg)
	card.add_child(mid)
	# what is inside: leader, finish, effect (a leader alone shows one chip)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 3)
	chips.position = Vector2(104, 88)
	var parts: Array = Treasury.pack_parts(key) if pack else [pid]
	for p in parts:
		var k := Treasury.kind_of(String(p))
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _tsb(Color(0.06, 0.04, 0.03, 0.75), Color(1, 1, 1, 0.35), 6, 1, -1, 2))
		chip.custom_minimum_size = Vector2(42, 32)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		var ccc := CenterContainer.new()
		var ci: Control
		match k:
			"ldr": ci = img("res://assets/icons/%s.png" % cls, 16)
			"wsk": ci = _tr_weapon_img(String(l["w"]), 16.0)
			_:
				var dot := ColorRect.new()
				dot.color = Treasury.fx_hit(String(l["fx"]))
				dot.custom_minimum_size = Vector2(12, 12)
				ci = dot
		ccc.add_child(ci)
		cv.add_child(ccc)
		var cl := lbl(String(Treasury.KINDS[k]).to_upper() if k != "wsk" else "FINISH", 8, Color("#fff2c8"), F_HEAD_B, false)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(cl)
		chip.add_child(cv)
		chips.add_child(chip)
	card.add_child(chips)
	# discount ribbon, top right
	if pack and not owned:
		var full := Treasury.pack_full_price(key)
		var now := float(Store.cost(pid))
		var save := int(roundf((1.0 - now / maxf(0.01, full)) * 100.0))
		if save > 0:
			var rb := _tr_save_ribbon(save)
			rb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			rb.position = Vector2(-96, 6)
			card.add_child(rb)
	# tier label, top left over the leader
	var tl := _tr_tier(tier)
	tl.position = Vector2(8, 6)
	card.add_child(tl)
	# name band along the bottom
	var band := ColorRect.new()
	band.color = Color(0.04, 0.02, 0.01, 0.78)
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -40
	band.offset_bottom = 0
	card.add_child(band)
	var nm := lbl(String(it["n"]), 11, Color("#fff2c8"), F_HEAD_B, false)
	nm.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	nm.position = Vector2(8, -29)
	nm.size = Vector2(160, 22)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	nm.add_theme_constant_override("outline_size", 3)
	card.add_child(nm)
	_ignore_mouse(card)
	# price (or owned) button, bottom right: buys straight away
	var worn := Treasury.worn_leader() == key
	var pb: Button
	if owned:
		pb = _tr_price_btn("✓ In use" if worn else "Wear", _tr_wear.bind(pid), not worn)
	else:
		pb = _tr_price_btn("Details", _tr_pop.bind(pid))
	_tr_corner(pb, 6.0, 4.0)
	card.add_child(pb)
	card.pressed.connect(_tap_ok.bind(_tr_pop.bind(pid)))
	return card

## Animated card art (Gemini GIF cut by tools/cut_store_cards.py): [frames, ms per frame].
## [frames, ms] of a card's GIF version: Yahya's Shop page ones first, then these.
func _card_anim(key: String) -> Array:
	var a := ShopCfg.card(key)
	if a.is_empty():
		a = CARD_ANIM.get(key, [])
	return a if a.size() >= 2 and int(a[0]) > 0 else []

const CARD_ANIM := {"ashkar": [30, 100], "nox": [30, 100], "sable": [30, 100], "morvane": [30, 100], "tharok": [30, 100], "aldric": [30, 100], "obsidian": [30, 100], "tariq": [30, 100], "ingrid": [30, 100], "rook": [30, 100], "bastion": [30, 100], "valka": [30, 100], "mei": [30, 100], "harun": [30, 100], "w_cenotaph": [30, 100], "w_prismbound": [30, 100]}
var tr_card_anim := true    # Yahya chose the GIF version of the card art (Dec 13)

## Offer card painted by Yahya (assets/art/store_cards/<leader>.png, 16:9, name
## drawn in): the game only adds the discount ribbon, the price button and a
## gold shine that sweeps across now and then.
## Picture file of an offer card: leaders by id, weapons as "w_<id>".
func _tr_art_key(pid: String) -> String:
	if pid.begins_with("gold_") or pid.begins_with("wsk_"):
		return "w_" + Treasury.key_of(pid)
	if pid.begins_with("wfx_"):
		return "fx_" + Treasury.key_of(pid)
	return Treasury.key_of(pid)

## Yahya (Dec 19): the wide painted cards sit three to a row (leaders two)
var tr_cols := 3

func _tr_card_grid() -> GridContainer:
	tr_cols = 3
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	return g

func _tr_art_offer(pid: String) -> Control:
	var weapon := pid.begins_with("gold_") or pid.begins_with("wsk_") or pid.begins_with("wfx_")
	var key := _tr_art_key(pid)
	var owned := Data.arm_owned(pid.trim_prefix("gold_")) if pid.begins_with("gold_") else Store.owns(pid)
	var card := Button.new()
	card.custom_minimum_size = Vector2(0, 100)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = String(Data.arm_find(pid.trim_prefix("gold_"))["n"]) if pid.begins_with("gold_") else String(Treasury.item(pid)["n"])
	card.clip_contents = true
	var flat := StyleBoxEmpty.new()
	for stn in ["normal", "hover", "focus", "pressed"]:
		card.add_theme_stylebox_override(stn, flat)
	# keep the picture's 16:9 shape whatever the card width
	card.resized.connect(func():
		var want := roundf(card.size.x * 9.0 / 16.0)
		if absf(card.custom_minimum_size.y - want) > 1.0:
			card.custom_minimum_size.y = want)
	var pic := TextureRect.new()
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.texture = load("res://assets/art/store_cards/%s.png" % key)
	if tr_card_anim and not _card_anim(key).is_empty() and ResourceLoader.exists("res://assets/art/store_cards/%s_anim.png" % key):
		pic.texture = _card_anim_tex(key)
	card.add_child(pic)
	if not (tr_card_anim and not _card_anim(key).is_empty()):
		var shine: Control = GOLD_SHINE.new()
		card.add_child(shine)
	# the discount badge is painted into Yahya's card art, so none is added here
	_ignore_mouse(card)
	var worn := Treasury.worn_leader() == key
	var pb: Button
	if weapon:
		# weapons open their item page, which holds buy / carry / use
		pb = _tr_price_btn("Owned" if owned else "Details", _tr_open.bind(pid), not owned, true)
	elif owned:
		pb = _tr_price_btn("✓ In use" if worn else "Wear", _tr_wear.bind(pid), not worn, true)
	else:
		pb = _tr_price_btn("Details", _tr_pop.bind(pid), true, true)
	# three cards to a row: a smaller button that still fits the empty corner
	var two := tr_cols <= 2
	pb.add_theme_font_size_override("font_size", 11 if two else 9)
	for stn in ["normal", "hover", "focus", "pressed"]:
		var sb := pb.get_theme_stylebox(stn)
		if sb is StyleBoxTexture:
			sb.content_margin_left = 20 if two else 14
			sb.content_margin_right = 20 if two else 14
	_tr_corner(pb, 10.0 if two else 6.0, 8.0 if two else 5.0)
	pb.custom_minimum_size.y = 28 if two else 22
	card.add_child(pb)
	card.pressed.connect(_tap_ok.bind(_tr_open.bind(pid) if weapon else _tr_pop.bind(pid)))
	return card

## Yahya (Dec 13): offer cards show a "Details" button; it pops up this window
## that explains the bundle (each part with its picture) and holds the buy button.
var tr_pop: Control

func _tr_pop(pid: String) -> void:
	_tr_pop_close()
	Sfx.play("click")
	var it := Treasury.item(pid)
	var key := Treasury.key_of(pid)
	var k := String(it["kind"])
	var owned := Store.owns(pid)
	var pop := Control.new()
	pop.name = "TreasuryPop"
	pop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(pop)
	tr_pop = pop
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			_tr_pop_close())
	pop.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_child(cc)
	var w := minf(380.0, vw() - 24.0)
	var pc := PanelContainer.new()
	pc.custom_minimum_size.x = w
	pc.add_theme_stylebox_override("panel", Frames.window())
	cc.add_child(pc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	pc.add_child(outer)
	# the middle scrolls on short screens; name and buy button always show
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# header: bundle name + close
	var top := HBoxContainer.new()
	var nm := lbl(String(it["n"]).to_upper(), 16, Color("#ffd977"), F_HEAD_B)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var cx := TextureButton.new()
	cx.texture_normal = load("res://assets/icons/ui_close.png")
	cx.ignore_texture_size = true
	cx.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	cx.custom_minimum_size = Vector2(30, 30)
	cx.pressed.connect(func():
		Sfx.play("click")
		_tr_pop_close())
	top.add_child(cx)
	outer.add_child(top)
	outer.add_child(sc)
	# the card picture (Yahya's art, animated when there is a GIF)
	var art_path := "res://assets/art/store_cards/%s.png" % key
	var iw := w - 40.0
	if k == "pack" and ResourceLoader.exists(art_path):
		var tr := TextureRect.new()
		tr.texture = _card_anim_tex(key) if (tr_card_anim and not _card_anim(key).is_empty() and ResourceLoader.exists("res://assets/art/store_cards/%s_anim.png" % key)) else load(art_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(iw, iw * 9.0 / 16.0)
		v.add_child(tr)
	var l: Dictionary = Treasury.LEADERS[key]
	var cls := String(l["cls"])
	var sub := "%s · %s" % [String(l["t"]), String(Data.CL[cls]["n"])]
	# Yahya's Shop page: the civilization a leader comes from
	if String(l.get("civ", "")) != "":
		sub += " · " + ShopCfg.civ_name(String(l["civ"]))
	v.add_child(lbl(sub, 12, Color("#ffe9b0")))
	v.add_child(lbl("WHAT'S INSIDE" if k == "pack" else "THE LEADER", 12, Color("#d7dce6"), F_HEAD_B))
	var parts: Array = Treasury.pack_parts(key) if k == "pack" else [pid]
	for part in parts:
		v.add_child(_tr_pop_row(String(part)))
	if Treasury.is_champ(key):
		v.add_child(lbl("A champion of their own, with a signature weapon and strike.", 12, Color("#7fe8ff")))
	else:
		v.add_child(lbl("Looks only: no extra power.", 11, Color("#9aa3b5")))
	if k == "pack" and not owned:
		var full := Treasury.pack_full_price(key)
		var now := float(Store.cost(pid))
		var off := int(roundf((1.0 - now / maxf(0.01, full)) * 100.0))
		if off > 0:
			v.add_child(rt("[center][color=#9aa3b5]Apart [s]❖ %d[/s][/color]   [color=#5fe3b0]Save %d%%[/color][/center]" % [int(full), off], 13))
	var act: Button
	if owned:
		act = _tr_use_btn(pid)
	else:
		act = _tr_price_btn("Buy · %s" % Store.price(pid), _tr_buy.bind(pid))
		act.custom_minimum_size = Vector2(0, 44)
		act.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	act.pressed.connect(_tr_pop_close)
	outer.add_child(act)
	pc.scale = Vector2(0.85, 0.85)
	pc.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(pop):
		return
	sc.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, pop.size.y - 200.0)
	await get_tree().process_frame
	if not is_instance_valid(pop):
		return
	pc.pivot_offset = pc.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pc, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pc, "modulate:a", 1.0, 0.14)

## One part of a bundle: its picture, name and what it does.
func _tr_pop_row(pid: String) -> Control:
	var it := Treasury.item(pid)
	var key := Treasury.key_of(pid)
	var k := String(it["kind"])
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", Frames.card(8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(64, 56)
	pic.clip_contents = true
	var tag := ""
	match k:
		"ldr":
			tag = "LEADER"
			var c: Control = _champ_art(key, 56.0) if Treasury.is_champ(key) else _hero_preview(_tr_look(key), 54.0, String(Treasury.LEADERS[key]["cls"]))
			pic.add_child(c)
		"wsk":
			tag = "WEAPON FINISH"
			var wi := _tr_weapon_img(key, 52.0)
			wi.position = Vector2(6, 2)
			pic.add_child(wi)
		"wfx":
			tag = "HIT EFFECT"
			var sw := _tr_swatch(key, null, Vector2(64, 56))
			sw.size = Vector2(64, 56)
			pic.add_child(sw)
	_ignore_mouse(pic)
	h.add_child(pic)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	info.add_child(lbl(tag, 10, Treasury.tier_col(int(it["tier"])).lightened(0.3), F_HEAD_B, false))
	info.add_child(lbl(String(it["n"]), 14, Color.WHITE, F_HEAD_B))
	var d := String(it["d"])
	if k == "wsk":
		d = "For every %s you carry. %s" % [Treasury.kind_word(key), d]
	elif k == "wfx":
		d += " Shows on Strike and Heavy hits."
	info.add_child(lbl(d, 11, Color("#d7dce6")))
	h.add_child(info)
	return row

func _tr_pop_close() -> void:
	if is_instance_valid(tr_pop):
		tr_pop.queue_free()
	tr_pop = null

## Price button on an offer card: the game's lit gold plate with dark price text
## (owned: the plain plate).
func _tr_price_btn(text: String, cb: Callable, lit := true, small := false) -> Button:
	var b := Button.new()
	b.text = ShopCfg.label(text).to_upper()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_font_override("font", F_HEAD_B)
	b.add_theme_font_size_override("font_size", 12 if small else 15)
	var kind := "off" if not lit else ("cash" if BuyFx.is_trade(text) else "gold")
	var h := 28.0 if small else 40.0
	var fc: Color = TR_PLATE[kind][2]
	# Yahya's Shop page: the gold plate's colour and its text colour
	var skin := ShopCfg.skin()
	if kind == "gold" and skin[0] != Color(1, 1, 1):
		fc = skin[1]
	for st in ["normal", "hover", "focus", "pressed"]:
		var p := _tr_plate(kind, h, 0.82 if st == "pressed" else 1.0)
		if kind == "gold":
			p.tint = p.tint * Color(skin[0])
		var side := h * (0.8 if _money_icon(b.text) != "" else 0.62)
		p.content_margin_left = side
		p.content_margin_right = h * 0.62
		p.content_margin_top = 2
		p.content_margin_bottom = 2
		b.add_theme_stylebox_override(st, p)
	for f in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(f, fc)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.0 if fc.get_luminance() < 0.5 else 0.45))
	b.add_theme_constant_override("outline_size", 2)
	b.pressed.connect(_on_btn.bind(cb))
	_money_btn(b, 16 if small else 20)
	BuyFx.attach(b)
	return b

## Pins a button to the bottom-right corner; it is as wide as its text needs
## and grows to the left.
func _tr_corner(b: Control, right: float, bottom: float) -> void:
	b.custom_minimum_size = Vector2(0, 36)
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -right
	b.offset_bottom = -bottom
	b.offset_left = -right
	b.offset_top = -bottom

## Discount ribbon: a red banner with a gold rim and a notched tail.
func _tr_save_ribbon(save: int) -> Control:
	var rb := Control.new()
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rb.custom_minimum_size = Vector2(96, 26)
	rb.size = Vector2(96, 26)
	rb.draw.connect(func():
		var w := rb.size.x
		var hh := rb.size.y
		if w < 24.0 or hh < 8.0:
			return
		var body := PackedVector2Array([Vector2(10, 0), Vector2(w, 0), Vector2(w, hh), Vector2(10, hh), Vector2(0, hh * 0.5)])
		rb.draw_colored_polygon(body, Color("#c8202e"))
		rb.draw_colored_polygon(PackedVector2Array([Vector2(12, 3), Vector2(w, 3), Vector2(w, hh * 0.45), Vector2(6, hh * 0.45)]), Color(1, 0.55, 0.5, 0.25))
		var rim := body.duplicate()
		rim.append(body[0])
		rb.draw_polyline(rim, Color("#ffd979"), 2.0)
		var f := F_HEAD_B
		var txt := "SAVE %d%%" % save
		var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var pos := Vector2(8 + (w - 8 - ts.x) * 0.5, hh * 0.5 + 5)
		rb.draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("#4a0a10"))
		rb.draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#fff2c8")))
	return rb

## The GIF version of a card: frames from a 6-column sheet, played in a loop.
func _card_anim_tex(key: String) -> AnimatedTexture:
	# frames are cut into their own textures (an AtlasTexture frame would show the whole sheet)
	var sheet: Image = (load("res://assets/art/store_cards/%s_anim.png" % key) as Texture2D).get_image()
	var ca := _card_anim(key)
	var n: int = mini(int(ca[0]), (sheet.get_width() / 400) * (sheet.get_height() / 225))
	var texs: Array[ImageTexture] = []
	for i in n:
		var fr := sheet.get_region(Rect2i((i % 6) * 400, (i / 6) * 225, 400, 225))
		texs.append(ImageTexture.create_from_image(fr))
	# Yahya (Dec 13): play forward, then backward, forever (ping-pong), so the
	# loop never jumps from the last frame back to the first
	var order: Array[int] = []
	for i in n:
		order.append(i)
	for i in range(n - 2, 0, -1):
		order.append(i)
	var at := AnimatedTexture.new()
	at.frames = order.size()
	for j in order.size():
		at.set_frame_texture(j, texs[order[j]])
		at.set_frame_duration(j, float(ca[1]) / 1000.0)
	return at

## A dark rounded showcase for an item's picture; returns its centre box.
func _tr_well(tc: Color, h: float) -> CenterContainer:
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", _tsb(Color(0.05, 0.06, 0.09, 0.55), Color(tc, 0.35), 12, 1, -1, 2))
	well.custom_minimum_size = Vector2(0, h)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(cc)
	return cc

## A champion's drawn picture without a frame (tiles and item pages have their own).
func _champ_art(lid: String, size: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = Look.unit_art(Treasury.rig_of(lid))
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	return tr

func _ignore_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)

func _tr_open(pid: String) -> void:
	tr_item = pid
	sel = pid
	Sfx.play("click")
	v_treasury()
	scroll.scroll_vertical = 0

func _tr_back() -> void:
	tr_item = ""
	Sfx.play("click")
	v_treasury()

## An item's own page: the full card with its story, stats and buy button.
func _tr_detail() -> void:
	_tr_back_btn()
	if tr_item.begins_with("gold_"):
		add(_tr_gold_card(tr_item.trim_prefix("gold_")))
	elif not Moves.by_pid(tr_item).is_empty():
		add(_tr_move_card(tr_item))
	else:
		add(_tr_card(tr_item))

func _tr_back_btn() -> void:
	var bk := Button.new()
	bk.text = "‹  BACK TO " + String(TR_TABS.filter(func(t): return t[0] == tr_tab)[0][1]).to_upper()
	bk.custom_minimum_size = Vector2(0, 34)
	bk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bk.add_theme_font_override("font", F_HEAD_B)
	bk.add_theme_font_size_override("font_size", 11)
	for stn in ["normal", "hover", "pressed", "focus"]:
		bk.add_theme_stylebox_override(stn, _tr_plate("own", 42, 0.82 if stn == "pressed" else 1.0))
	bk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for f in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bk.add_theme_color_override(f, Color("#fff2c8"))
	bk.pressed.connect(_tap_ok.bind(_tr_back))
	add(bk)

func _tr_tab(t: String) -> void:
	tr_tab = t
	tr_item = ""
	Sfx.play("click")
	v_treasury()

func _tr_cls(c: String) -> void:
	tr_cls = c
	Sfx.play("click")
	v_treasury()

## An Ascendant champion's own drawn picture, framed like a hero preview.
func _champ_preview(lid: String, size: float) -> Control:
	var tr := TextureRect.new()
	tr.texture = Look.unit_art(Treasury.rig_of(lid))
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size * 0.95)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#141821", "#3fe0ff", 2, 8))
	pc.add_child(tr)
	return pc

## A leader's look for a preview, with their weapon finish in hand.
func _tr_look(lid: String, with_weapon := true) -> Dictionary:
	var l: Dictionary = Treasury.LEADERS[lid]
	var look := Look.get_look().duplicate()
	for k in l["look"]:
		look[k] = l["look"][k]
	look["helm"] = false
	if with_weapon:
		look["wsk"] = String(l["w"])
	return look

func _tr_tier(t: int) -> Label:
	var tl := lbl(String(Treasury.TIERS[t]["n"]).to_upper(), 11, Treasury.tier_col(t), F_HEAD_B, false)
	tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	tl.add_theme_constant_override("outline_size", 4)
	return tl

## The weapon finish on the class's carried weapon (or its first one).
func _tr_weapon_img(wid: String, size: float) -> TextureRect:
	# a Battle Pass look for all weapons has a picture of its own
	var own := "res://assets/art/pass/p_look_%s.png" % wid
	if ResourceLoader.exists(own):
		var pic := img(own, size)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return pic
	var cls := Treasury.cls_of(wid)
	var ic := img(Treasury.weapon_icon(cls), size)
	ic.texture = Treasury.skin_texture(ic.texture, wid)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return ic

func _tr_swatch(fid: String, wtex: Texture2D, sz: Vector2) -> Control:
	var sw: Control = FX_SWATCH.new()
	sw.custom_minimum_size = sz
	sw.setup(fid, wtex)
	return sw

func _tr_card(pid: String) -> Control:
	var it := Treasury.item(pid)
	var k := String(it["kind"])
	var key := Treasury.key_of(pid)
	var tier := int(it["tier"])
	var tc := Treasury.tier_col(tier)
	var owned := Store.owns(pid)
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color(tc, 0.16) if not owned else Color(1, 1, 1, 0.08)
	pc.add_theme_stylebox_override("panel", sb("#" + bg.to_html(true), "#" + Color(tc, 0.9 if sel == pid else 0.55).to_html(true), 3 if sel == pid else 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var show := _tr_well(tc, 236.0)
	v.add_child(show.get_parent())
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	v.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	var cls := ""
	match k:
		"pack", "ldr":
			var l: Dictionary = Treasury.LEADERS[key]
			cls = String(l["cls"])
			if Treasury.is_champ(key):
				show.add_child(_champ_art(key, 224.0))
			else:
				show.add_child(_hero_preview(_tr_look(key), 220.0, cls))
		"wsk":
			cls = Treasury.cls_of(key)
			show.add_child(_tr_weapon_img(key, 210.0))
		"wfx":
			show.add_child(_tr_swatch(key, null, Vector2(320, 220)))
	hb.add_child(info)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	trow.add_child(_tr_tier(tier))
	if cls != "" and not (k == "wsk" and Treasury.for_all(key)):
		var ci := img("res://assets/icons/%s.png" % cls, 16)
		trow.add_child(ci)
		trow.add_child(lbl(String(Data.CL[cls]["n"]).to_upper(), 11, Color("#d7dce6"), F_HEAD_B, false))
	elif k in ["wfx", "wsk"]:
		trow.add_child(lbl("ALL WEAPONS", 11, Color("#d7dce6"), F_HEAD_B, false))
	info.add_child(trow)
	var nm := lbl(String(it["n"]), 17, tc.lightened(0.35), F_HEAD_B)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	nm.add_theme_constant_override("outline_size", 5)
	info.add_child(nm)
	match k:
		"pack":
			var l: Dictionary = Treasury.LEADERS[key]
			var parts := HBoxContainer.new()
			parts.add_theme_constant_override("separation", 6)
			parts.add_child(_tr_weapon_img(String(l["w"]), 40.0))
			parts.add_child(_tr_swatch(String(l["fx"]), null, Vector2(72, 40)))
			info.add_child(parts)
			info.add_child(rt("[color=#ffffff]%s[/color] · [color=#d7dce6]%s[/color] · [color=#d7dce6]%s[/color]" % [String(l["s"]) + (" (Champion)" if Treasury.is_champ(key) else " (Leader)"), Treasury.WSKINS[String(l["w"])]["n"], Treasury.EFFECTS[String(l["fx"])]["n"]], 12))
		"ldr":
			info.add_child(lbl(String(Treasury.LEADERS[key]["t"]), 13, Color("#ffe9b0")))
			info.add_child(lbl(String(it["d"]), 12, Color("#d7dce6")))
			if Treasury.is_champ(key):
				info.add_child(lbl("A champion of their own, with a signature weapon and strike.", 12, Color("#7fe8ff")))
		"wsk":
			info.add_child(lbl("A finish for every %s you carry." % Treasury.kind_word(key), 12, Color("#ffe9b0")))
			info.add_child(lbl(String(it["d"]), 12, Color("#d7dce6")))
		"wfx":
			info.add_child(lbl(String(it["d"]), 12, Color("#d7dce6")))
			info.add_child(lbl("Shows on your Strike and Heavy hits.", 12, Color("#ffe9b0")))
	# price and action
	if owned:
		v.add_child(_tr_use_btn(pid))
	else:
		if k == "pack":
			var full := Treasury.pack_full_price(key)
			var now := float(Store.cost(pid))
			var off := int(roundf((1.0 - now / maxf(0.01, full)) * 100.0))
			info.add_child(rt("[color=#9aa3b5]Apart [s]❖ %d[/s][/color]   [color=#5fe3b0]Save %d%%[/color]" % [int(full), off], 13))
		v.add_child(_tr_btn("Buy · %s" % Store.price(pid), _tr_buy.bind(pid), "cash"))
	return pc

## A store move's picture: its painted icon, or a glowing sword glyph until the art arrives.
func _tr_move_art(m: Dictionary, size: float) -> Control:
	var ip := "res://assets/art/moves/%s.png" % String(m["id"])
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	if ResourceLoader.exists(ip):
		t.texture = load(ip)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if t.texture.get_width() > 32 else CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		t.texture = tex("res://assets/icons/ui_atk.png")
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		t.modulate = Moves.color(String(m["id"])).lightened(0.2)
	return t

## A store move's own page: what it does, who can use it, buy or equip.
func _tr_move_card(pid: String) -> Control:
	var m := Moves.by_pid(pid)
	var id := String(m["id"])
	var tc := Treasury.tier_col(3)
	var owned := Store.owns(pid)
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", sb("#" + Color(tc, 0.16 if not owned else 0.08).to_html(true), "#" + Color(tc, 0.8).to_html(true), 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var show := _tr_well(tc, 220.0)
	show.add_child(_tr_move_art(m, 196.0))
	v.add_child(show.get_parent())
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	trow.add_child(lbl("COMBAT MOVE", 11, tc.lightened(0.25), F_HEAD_B, false))
	for c in m["cls"]:
		trow.add_child(img("res://assets/icons/%s.png" % c, 16))
		trow.add_child(lbl(String(Data.CL[c]["n"]).to_upper(), 11, Color("#d7dce6"), F_HEAD_B, false))
	v.add_child(trow)
	var nm := lbl(String(ShopCfg.val(pid, "n", m["n"])), 17, tc.lightened(0.35), F_HEAD_B)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	nm.add_theme_constant_override("outline_size", 5)
	v.add_child(nm)
	v.add_child(lbl(String(ShopCfg.val(pid, "d", m["d"])), 12, Color("#d7dce6")))
	v.add_child(lbl("%d hits · %s · %.0f s cooldown · %d energy" % [int(m["hits"]), String(m["el"]).capitalize(), float(m["cd"]), int(m["cost"])], 12, Color("#ffe9b0")))
	v.add_child(lbl("Starts at rank 1. Ranks 2 and 3 cost skill points.", 12, Color("#9aa3b5")))
	var mine: bool = String(Data.S["cls"]) in m["cls"]
	if owned:
		if not mine:
			v.add_child(_tr_btn("Owned · For %s heroes" % " & ".join(m["cls"].map(func(c): return String(Data.CL[c]["n"]))), v_treasury, "off"))
		elif Moves.equipped().has(id):
			v.add_child(_tr_btn("✓ On your move button", v_treasury, "off"))
		else:
			v.add_child(_tr_btn("Owned · Equip in Skills", v_skills, "own"))
	elif not mine:
		v.add_child(_tr_btn("For %s heroes" % " & ".join(m["cls"].map(func(c): return String(Data.CL[c]["n"]))), v_treasury, "off"))
	else:
		v.add_child(_tr_btn("Buy · %s" % Store.price(pid), _tr_buy.bind(pid), "cash"))
	return pc

## Wear / use / take off something already owned.
## A Store sword sold for gold: a real weapon with its own stats, Infantry only.
func _tr_gold_card(id: String) -> Control:
	var w := Data.arm_find(id)
	var gc := Color("#f2b03a")
	var col := Color(String(w["c"]))
	var owned := Data.arm_owned(id)
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", sb("#" + Color(gc, 0.14 if not owned else 0.07).to_html(true), "#" + Color(gc, 0.7).to_html(true), 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var show := _tr_well(gc, 236.0)
	v.add_child(show.get_parent())
	var ic := img(Data.arm_icon(w), 224)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	show.add_child(ic)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	v.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hb.add_child(info)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	var tl := lbl("GOLD SWORD", 11, gc, F_HEAD_B, false)
	tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	tl.add_theme_constant_override("outline_size", 4)
	trow.add_child(tl)
	trow.add_child(img("res://assets/icons/infantry.png", 16))
	trow.add_child(lbl("INFANTRY ONLY", 11, Color("#d7dce6"), F_HEAD_B, false))
	info.add_child(trow)
	var nm := lbl(String(w["n"]), 17, col.lightened(0.3), F_HEAD_B)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	nm.add_theme_constant_override("outline_size", 5)
	info.add_child(nm)
	var st: Dictionary = w["st"]
	var parts: Array = []
	for key in st:
		parts.append("+%d%s %s" % [int(st[key]), "" if key in ["atk", "hp", "def"] else "%", String(SWORD_ST.get(key, key))])
	info.add_child(rt("[color=#ffffff]%s[/color]  ·  [color=#ff9a6a]%s[/color]" % ["  ".join(parts), String(w.get("el", "")).capitalize()], 12))
	info.add_child(lbl("%s: %s" % [String(w["fx"]), String(w["fd"])], 12, Color("#ffe9b0")))
	info.add_child(lbl(String(w["d"]), 12, Color("#d7dce6")))
	var is_inf: bool = String(Data.S["cls"]) == "infantry"
	if owned:
		if Data.sig_id("infantry") == id:
			v.add_child(_tr_btn("✓ Carried", v_treasury, "off"))
		else:
			v.add_child(_tr_btn("Owned · Carry", _tr_gold_carry.bind(id), "own"))
	elif not is_inf:
		v.add_child(_tr_btn("Infantry heroes only", v_treasury, "off"))
	else:
		var cost := int(w["gold"])
		var b := _tr_btn("Buy · ◆ %s" % _commas(cost), _tr_gold_buy.bind(id), "gold" if int(Data.S["gold"]) >= cost else "off")
		v.add_child(b)
	return pc

func _commas(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return t + out

func _tr_gold_buy(id: String) -> void:
	var w := Data.arm_find(id)
	if String(Data.S["cls"]) != "infantry":
		toast("Only Infantry heroes can carry this sword.")
		return
	if int(Data.S["gold"]) < int(w["gold"]):
		toast("Not enough gold: you need %s gold." % _commas(int(w["gold"])))
		Sfx.play("click")
		return
	if Data.shop_buy(id):
		Sfx.play("loot")
		toast("%s is yours, and in your hand!" % String(w["n"]))
		Look.clear_cache()
		render_all()
	if panel == "treasury":
		v_treasury()

func _tr_gold_carry(id: String) -> void:
	Data.carry(id)
	Sfx.play("click")
	Look.clear_cache()
	render_all()
	v_treasury()

func _tr_use_btn(pid: String) -> Button:
	var k := Treasury.kind_of(pid)
	var key := Treasury.key_of(pid)
	match k:
		"ldr", "pack":
			var lc := String(Treasury.LEADERS[key]["cls"])
			if Treasury.is_champ(key) and lc != String(Data.S["cls"]):
				return _tr_btn("Owned · For %s heroes" % String(Data.CL[lc]["n"]), v_treasury, "off")
			if Treasury.worn_leader() == key and (k == "ldr" or (Treasury.skin_of(String(Treasury.LEADERS[key]["cls"])) == String(Treasury.LEADERS[key]["w"]) and Treasury.fx_id() == String(Treasury.LEADERS[key]["fx"]))):
				return _tr_btn("✓ Worn", v_treasury, "off")
			return _tr_btn("Owned · Wear", _tr_wear.bind(pid), "own")
		"wsk":
			var cls := Treasury.cls_of(key)
			if Treasury.skin_of(cls) == key:
				return _tr_btn("In use · Take off", _tr_skin.bind(cls, ""), "own")
			return _tr_btn("Owned · Use", _tr_skin.bind(cls, key), "own")
		"wfx":
			if Treasury.fx_id() == key:
				return _tr_btn("In use · Take off", _tr_fx.bind(""), "own")
			return _tr_btn("Owned · Use", _tr_fx.bind(key), "own")
	return _tr_btn("Owned", v_treasury, "off")

func _tr_buy(pid: String) -> void:
	sel = pid
	if Store.gems() < Store.cost(pid):
		_need_gems(Store.cost(pid))
		return
	Store.buy(pid, func(ok: bool):
		if ok:
			Sfx.play("loot")
			_tr_wear(pid, false)
			toast("%s unlocked!" % Store.name_of(pid))
		else:
			toast("Purchase not completed.")
		if panel == "treasury":
			v_treasury())

## Put on what was bought: a leader's look, a finish, an effect, or all three.
func _tr_wear(pid: String, refresh := true) -> void:
	var k := Treasury.kind_of(pid)
	var key := Treasury.key_of(pid)
	match k:
		"ldr":
			Treasury.wear_leader(key)
		"pack":
			var l: Dictionary = Treasury.LEADERS[key]
			Treasury.wear_leader(key)
			Treasury.set_skin(String(l["cls"]), String(l["w"]))
			Treasury.set_fx(String(l["fx"]))
		"wsk":
			Treasury.set_skin(Treasury.cls_of(key), key)
		"wfx":
			Treasury.set_fx(key)
	Look.clear_cache()
	render_all()
	if refresh and panel == "treasury":
		Sfx.play("click")
		v_treasury()

func _tr_skin(cls: String, id: String) -> void:
	Treasury.set_skin(cls, id)
	render_all()
	Sfx.play("click")
	v_treasury()

func _tr_fx(id: String) -> void:
	Treasury.set_fx(id)
	Sfx.play("click")
	v_treasury()

func v_dummy() -> void:
	panel = "dummy"
	begin_win(false)
	add(_x_room(head("Training Dummy"), true))
	add(lbl("A straw soldier covered in old cuts. A carved note reads:", 15, DIM))
	add(box("Watch the foe's [color=#f2b03a]Next[/color] move. Guard against Heavy Blows and skills, hit hard when they guard or strike, and save 4 energy for your own skill. Bosses wait at every 5th stage, and a new land begins every 10."))
	var r := row()
	r.add_child(btn("How to play", v_help, "alt"))
	_top_x()
	add(r)

func open_npc(id: String) -> void:
	if view != "hub":
		return
	sel = ""
	hub.path = []
	Sfx.play("click")
	match id:
		"smith": v_smith()
		"shop": v_shop()
		"board": v_board()
		"dummy": v_dummy()

# ---------- battle flow ----------
var _story_on := false
## Battles are 3D now (Yahya, Dec 20): Battle opens the 3D arena. The 2D duel below is
## kept only as the design reference and for the dev test flags (which all pass
## command-line arguments); players never reach it while B3D_BATTLE is on.
const B3D_BATTLE := true
var b3d: Node = null

func _b3d_on() -> bool:
	var args := OS.get_cmdline_user_args()
	return B3D_BATTLE and (args.is_empty() or "--b3d-entry" in args or "--arena3d" in args or "--event-test" in args)

## The player's commander if he has a 3D model yet, otherwise Saladin; the opponent is
## the other 3D character.
func _b3d_pair() -> Array:
	var c3: GDScript = load("res://scripts/b3d/char3d.gd")
	var ids: Array = c3.ids()
	var mine := String(Data.S.get("cmdr", ""))
	var hero := "saladin"
	for id in ids:
		if mine != "" and mine.contains(String(id)):
			hero = String(id)
	var foe := "attila" if hero != "attila" else "saladin"
	return [hero, foe]

## stage > 0: the map stage's duel. The foe carries the stage's strength measured
## against the player's own numbers (level and gear), exactly the 2D proportions, the
## potions are the player's, and the end pays out through _b3d_finished.
func open_battle3d(stage := 0) -> Node:
	if b3d != null and is_instance_valid(b3d):
		return b3d
	var pair := _b3d_pair()
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = pair[0]
	b3d.foe_id = pair[1]
	if stage > 0:
		var fo: Dictionary = Data.S["foe"]
		var st := Data.stats()
		b3d.linked = true
		# each side as a multiple of its own class at level 1, so a class's base
		# numbers (a knight's big health, an archer's big blows) do not skew the 3D duel
		var fc: Dictionary = Data.CL[String(fo["cls"])]
		var pc: Dictionary = Data.CL[String(Data.S["cls"])]
		b3d.foe_hp_k = clampf((float(fo["hp"]) / float(fc["hp"])) / maxf(0.1, float(st["hp"]) / float(pc["hp"])), 0.35, 5.0)
		b3d.foe_pow = clampf((float(fo["atk"]) / float(fc["atk"])) / maxf(0.1, float(st["atk"]) / float(pc["atk"])), 0.35, 4.0)
		b3d.foe_label = String(fo.get("name", ""))
		var thrower := StoryData.bladecaster(stage, String(fo["cls"]))
		if thrower != "":
			b3d.foe_id = thrower
			# he strikes from afar, and a headshot is 34: never near a whole life in one throw
			b3d.foe_pow = minf(b3d.foe_pow, 2.0)
		b3d.potions = int(Data.S["potions"])
		b3d.moves = _b3d_moves()
		b3d.hero_pas = Passives.battle()
		b3d.potion_used.connect(func():
			Meta.track("potion")
			Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
		b3d.finished.connect(_b3d_finished.bind(stage))
		if stage <= 10:
			# chapter 1 of the map: the Oasis of the Dry Well, held by black ghosts.
			# The boss of stage 10 falls and the well gives the place back its life.
			b3d.arena_id = "oasis_dark"
			b3d.ghosts = Ghost3D.count(stage)
			Oasis3D.mood = [0, 0, 0, 1, 1, 1, 2, 2, 2, 3][stage - 1]
			if stage == 10:
				b3d.ghost_boss = "Keeper of the Well"
				b3d.free_on_win = true
		elif stage <= 20:
			# chapter 2: the temple on the Nile under an eclipse that does not end. Its
			# boss has no design of his own yet: the stage's opponent as a bigger ghost.
			b3d.arena_id = "egypt_dark"
			b3d.ghosts = Ghost3D.count(stage)
			Egypt3D.mood = [0, 0, 0, 1, 1, 1, 2, 2, 2, 3][stage - 11]
			if stage == 20:
				b3d.ghost_boss = "Warden of the Eclipse"
				b3d.free_on_win = true
	add_child(b3d)
	Sfx.music("duel")
	b3d.closed.connect(func():
		b3d = null
		# after a map duel the result page comes first: the lobby's own pop-ups
		# (daily page, lessons) wait until the player leaves that page
		if panel != "result":
			set_view(view))
	return b3d

## The two moves on the player's battle buttons (Moves.equipped) as the 3D battle
## wants them: strength with its rank, energy in the 3D scale, its picture, and the
## 3D effect sheet drawn for it (Fx3D), or the nearest one by element until it exists.
const B3D_FX_PRE := {"infantry": "inf", "knight": "kni", "spears": "spe", "shooters": "sho", "armored": "arm"}
const B3D_FX_NAME := {"maelstrom_blade": "inf_maelstrom", "skyfall_charge": "kni_skyfall"}
const B3D_FX_EL := {"lightning": "lightning", "ice": "frost_burst", "fire": "fire_burst", "": "gold_bolt"}

func _b3d_moves() -> Array:
	var fx3: GDScript = load("res://scripts/b3d/fx3d.gd")
	var out: Array = []
	for id in Moves.equipped():
		var m: Dictionary = Moves.find(String(id))
		if m.is_empty():
			continue
		var fx := String(B3D_FX_NAME.get(id, ""))
		if fx == "":
			for cls in B3D_FX_PRE:
				for tm in Moves.tree(cls):
					if tm["id"] == id:
						fx = "%s_%s" % [B3D_FX_PRE[cls], id]
		if fx == "" or not fx3.has(fx):
			fx = String(B3D_FX_EL.get(String(m.get("el", "")), "gold_bolt"))
		var ip := "res://assets/art/moves/%s.png" % id
		out.append({"id": id, "n": String(m["n"]), "fx": fx, "kind": String(m.get("kind", "arc")), "el": String(m.get("el", "")),
			"mult": Moves.power(String(id)), "hits": int(m.get("hits", 1)), "cost": clampf(float(m.get("cost", 4)) * 15.0, 30.0, 90.0),
			"stun": float(m.get("stun", 0.0)), "heal": float(m.get("heal", 0.0)), "cd": float(m.get("cd", 5.0)),
			"icon": load(ip) if ResourceLoader.exists(ip) else null})
	return out

## A 3D map duel ended: the same pay-out as the 2D duel (gold, XP, level, spoils, the
## next stage), then the game's own victory / defeat page over the lobby.
func _b3d_finished(won: bool, n: int) -> void:
	if won and Wheel.win_ticket():
		toast("+1 Lucky Wheel ticket")
	var boss := n % 5 == 0
	var wr := Data.wear(won, boss)
	var lv0 := int(Data.S["lvl"])
	Analytics.battle_end(n, won, false)
	if won and boss:
		Analytics.event("boss_win", {"stage": n, "cls": Data.S["cls"]})
	var fname := String((Data.S["foe"] as Dictionary).get("name", "The foe"))
	_map_result(won, n, wr, lv0)
	if won and b3d != null and is_instance_valid(b3d):
		# how it was won: the oath missions of the Battle Pass
		if int(b3d.stats["p"]["potions"]) == 0:
			Meta.track("clean")
		if b3d.fight_t < 90.0:
			Meta.track("swift")
		if b3d.hero.hp >= b3d.hero.max_hp * 0.5:
			Meta.track("proud")
		if String(b3d.foe_id).begins_with("bc_"):      # a Bladecaster met on the map counts too
			BattlePass.duel_won(String(b3d.foe_id).trim_prefix("bc_"), false)
	result["b3d"] = true
	result["foe_name"] = fname
	panel = "result"
	if b3d != null and is_instance_valid(b3d):
		b3d.close()
	if won and StoryScene.wants(n, "win"):
		var ws := StoryScene.make(self, n, "win")
		add_child(ws)
		await ws.done
	Data.save_game()
	render_all()
	v_result()

func start_battle() -> void:
	if Data.S["loot"] != null and _b3d_on():
		toast("Choose your spoils first.")
		return
	if _b3d_on():
		var sn := int(Data.S["stage"])
		StoryScene.apply_foe(Data.S["foe"])
		if StoryScene.wants(sn) and not _story_on:
			_story_on = true
			var sc3 := StoryScene.make(self, sn)
			add_child(sc3)
			await sc3.done
			_story_on = false
		_map_screen_off()
		overlay.visible = false
		panel = ""
		_arena_win_off()
		open_battle3d(sn)
		Analytics.battle_start(sn, false)
		return
	if Data.S["loot"] != null:
		toast("Choose your spoils first.")
		return
	# map stories (scripts/story_data.gd): the stage's scene plays once before its duel
	var st_n := int(Data.S["stage"])
	StoryScene.apply_foe(Data.S["foe"])
	if StoryScene.wants(st_n) and not _story_on:
		_story_on = true
		var scn := StoryScene.make(self, st_n)
		add_child(scn)
		await scn.done
		_story_on = false
		start_battle()
		return
	_map_screen_off()
	overlay.visible = false
	panel = ""
	battle.start(Data.S["foe"])
	set_view("battle")
	Analytics.battle_start(int(battle.n), int(battle.e.get("arena", 0)) > 0)
	# a new hero's first duel: the guide knight teaches the controls (scripts/tutorial.gd)
	var tut: GDScript = load("res://scripts/tutorial.gd")
	if tut.should_run(self):
		add_child(tut.new(self))

func _update_fx() -> void:
	var ev := Meta.event()
	var on: bool = not ev.is_empty() and view in ["hub", "battle"]
	fx.visible = on
	fx_kind = String(ev.get("fx", "")) if on else ""
	if on and fx_parts.is_empty():
		for i in 60:
			fx_parts.append(Vector3(randf(), randf(), randf()))

## Village side buttons fade out while the hero walks, and come back once
## he has stood still for SIDE_BACK seconds.
const SIDE_FADE := 0.22
const SIDE_BACK := 5.0
var _still := 99.0

func _fade_sides(delta: float) -> void:
	if side_l == null or side_r == null:
		return
	var walking: bool = hub != null and is_instance_valid(hub) and hub.visible and bool(hub.get("moving"))
	_still = 0.0 if walking else _still + delta
	var want := SIDE_FADE if _still < SIDE_BACK else 1.0
	# quick fade out, slower fade back in
	var rate := 6.0 if want < side_l.modulate.a else 2.5
	var a := move_toward(side_l.modulate.a, want, rate * delta)
	side_l.modulate.a = a
	side_r.modulate.a = a

func _process(delta: float) -> void:
	_acct_tick(delta)
	_fade_sides(delta)
	_tick_step(delta)
	win_x.visible = win_x_on and overlay.visible
	if win_x.visible:
		win_x.global_position = win.global_position + Vector2(win.size.x - win_x.size.x - 10.0, 12.0)
	if fx == null or not fx.visible:
		return
	var up := fx_kind == "embers"
	for i in fx_parts.size():
		var q: Vector3 = fx_parts[i]
		var sp := (0.03 + q.z * 0.04) * delta
		q.y = fposmod(q.y + (-sp if up else sp), 1.0)
		q.x = fposmod(q.x + sin(q.y * 12.0 + q.z * 6.0) * 0.0008, 1.0)
		fx_parts[i] = q
	fx.queue_redraw()

func _draw_fx() -> void:
	var w := vw()
	var h := vh()
	var col := Color(1, 1, 1, 0.8)
	match fx_kind:
		"petals": col = Color("#ffc2dccc")
		"embers": col = Color("#ffb04acc")
		"leaves": col = Color("#d9822bcc")
	for q in fx_parts:
		var sz := 2.0 + floorf(q.z * 3.0)
		fx.draw_rect(Rect2(floorf(q.x * w), floorf(q.y * h), sz, sz if fx_kind != "leaves" else sz * 0.6), col)

# ---------- arena (online, players only) ----------
## Yahya (Dec 16): the Arena is player against player only, online. Ranked
## matches move the account's Rank; a friend challenge (4-digit code) never
## does. The Competition is a points table that restarts every 6 days with
## rewards by place. The computer ladder is gone; the World map is the only
## place to fight the computer. Server: server/arena_server.js, client:
## scripts/online.gd. The full-page look comes with the lobby page shell.
var _arena_hooked := false
var _arena_code_edit: LineEdit
var _search_t0 := 0.0

func _hook_online() -> void:
	if _arena_hooked:
		return
	_arena_hooked = true
	Online.status_changed.connect(_arena_redraw)
	Online.welcomed.connect(_arena_redraw)
	Online.queued.connect(_arena_redraw)
	Online.invite_code.connect(_arena_redraw)
	Online.leaderboard.connect(_arena_redraw)
	Online.match_found.connect(_start_online)
	Online.team_wait.connect(_arena_redraw_d)
	Online.team_found.connect(_team_net_go)
	Online.failed.connect(_arena_failed)
	Online.claimed.connect(_arena_claimed)
	Online.event_info.connect(_arena_redraw)
	Online.boss_go.connect(_boss_go)
	Online.boss_done.connect(_boss_done)
	Online.event_claimed.connect(_event_claimed)
	Online.civ_go.connect(_civ_go)
	Online.civ_done.connect(_civ_done)
	Online.tier_rewarded.connect(func(t: String):
		Sfx.play("loot")
		toast(t, 4.0)
		render_all())
	Online.rematch_asked.connect(func(nm: String): toast("%s wants a rematch! Tap Rematch on your result page." % nm, 3.0))

func _arena_redraw(_x = null) -> void:
	if overlay.visible and panel in ["arena", "competition", "events"] and not Online.in_match:
		if panel == "events":
			v_events()
		elif panel == "arena":
			v_arena()
		else:
			v_competition(String(Online.lb.get("which", "cur")) == "prev")

func _arena_failed(code: String) -> void:
	var msg := {"bad_code": "No open challenge with that code.", "update_game": "Update the game to play online.",
		"signed_in_elsewhere": "Your account was opened on another phone.", "bad_token": "Checking your sign-in... trying again.", "rematch_off": "Your opponent has left: no rematch."}
	toast(String(msg.get(code, "Arena error: " + code)))
	_arena_redraw()

var arena_pg: Control

## The Arena page: Yahya's own design (scripts/arena_page.gd), one screen. The page
## asks _arena_state for its words; v_arena on an open page only refreshes it.
func v_arena() -> void:
	_hook_online()
	if Online.configured():
		Online.connect_arena()
	if is_instance_valid(arena_pg):
		arena_pg.refresh()
		return
	panel = "arena"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/arena_page.gd").new()
	pg.state_cb = _arena_state
	pg.pick.connect(_arena_pick)
	overlay.add_child(pg)
	arena_pg = pg

func _arena_off() -> void:
	if is_instance_valid(arena_pg):
		arena_pg.queue_free()
		win.visible = true
	arena_pg = null

func _arena_state() -> Dictionary:
	var rk: Dictionary = Online.rank
	var online := Online.configured() and Online.status == "online"
	var d := {"gold": _short(int(Data.S["gold"])), "gems": str(Store.gems()), "on": online,
		"tier": Online.tier_name(rk) if online else "ARENA", "tier_idx": int(rk.get("tier_idx", 0)),
		"line": "", "comp": "COMPETITION", "team_note": "FREE PLAY · VS COMPUTER"}
	if "search_demo" in OS.get_cmdline_user_args():  # dev picture of the searching state
		d["sub1"] = "LOOKING FOR AN OPPONENT OF YOUR RANK... 12s"
		d["btn1"] = "CANCEL"
		d["searching"] = true
		return d
	if not Online.configured():
		d["sub1"] = "THE ONLINE ARENA OPENS SOON"
		d["line"] = "Team battles are open"
		return d
	if not online:
		d["sub1"] = "CAN'T REACH THE ARENA. TRYING AGAIN..." if Online.status == "error" else "CONNECTING TO THE ARENA..."
		d["line"] = "The first visit can take up to a minute"
		return d
	d["line"] = "%d rank points · %d wins · %d losses" % [int(rk.get("points", 0)), int(rk.get("w", 0)), int(rk.get("l", 0))]
	var se: Dictionary = rk.get("season", {})
	var place := int(se.get("place", 0))
	d["comp"] = "COMPETITION · %d points%s · ends in %s" % [int(se.get("pts", 0)), (" · #%d" % place) if place > 0 else "", Online.fmt_left(Online.season_left())]
	d["team_note"] = "FREE PLAY · REAL PLAYERS"
	if Online.team_search > 0:
		var tn := str(Online.team_search)
		d["sub" + tn] = "LOOKING FOR PLAYERS... %ds" % int(Time.get_ticks_msec() / 1000.0 - _team_t0)
		d["btn" + tn] = "CANCEL"
	if Online.searching:
		d["sub1"] = "LOOKING FOR AN OPPONENT OF YOUR RANK... %ds" % int(Time.get_ticks_msec() / 1000.0 - _search_t0)
		d["btn1"] = "CANCEL"
		d["searching"] = true
	elif Online.invite != "":
		d["sub1"] = "YOUR CODE: %s · GIVE IT TO YOUR FRIEND" % Online.invite
		d["btn1"] = "CANCEL"
	return d

func _arena_pick(id: String) -> void:
	UiCfg.click()
	match id:
		"back":
			_arena_close()
		"gold", "gems":
			_open_shop()
		"fight1":
			if not Online.configured():
				toast("The online Arena opens soon.")
			elif Online.status != "online":
				toast("Connecting to the Arena...")
			elif Online.searching:
				_arena_cancel_search()
			elif Online.invite != "":
				_arena_cancel_invite()
			else:
				_arena_find()
		"fight2":
			_team_pick(2)
		"fight4":
			_team_pick(4)
		"friend":
			if Online.configured() and Online.status == "online":
				v_arena_friend()
			else:
				toast("Connecting to the Arena...")
		"comp":
			if Online.configured() and Online.status == "online":
				v_competition(false)
			else:
				toast("Connecting to the Arena...")
		"event":
			_events_from = "arena"
			v_events()

## The page before Yahya's design (kept for reference; no longer opened).
func _v_arena_old() -> void:
	_hook_online()
	Online.connect_arena()
	_arena_page("arena", "Arena")
	add(lbl("Duel real players online. Win ranked matches to climb from Bronze to Crown. Fighting the computer is on the World map.", 14, DIM))
	if not Online.configured():
		add(lbl("The online Arena opens soon.", 16, GOLD))
		add(btn("Close", _arena_close, "alt"))
		return
	if Online.status != "online":
		var msg := "Connecting to the Arena...\nThe first visit can take up to a minute while the server wakes up."
		if Online.status == "error":
			msg = "Can't reach the Arena server. Trying again..."
		add(_icon_line("online", lbl(msg, 15, INK)))
		add(btn("Close", _arena_close, "alt"))
		return
	add(_rank_card(Online.rank))
	if Hospital.ENABLED:
		add(_arena_health_line())
	if Online.searching:
		var secs := int(Time.get_ticks_msec() / 1000.0 - _search_t0)
		add(_search_anim(96))
		var sl := lbl("Looking for an opponent of your rank... %ds" % secs, 16, GOLD)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add(sl)
		add(btn("Cancel", _arena_cancel_search, "alt"))
		get_tree().create_timer(1.0).timeout.connect(_arena_search_tick)
		return
	if Online.invite != "":
		add(rt("Your challenge code: [color=#f2b03a][b]%s[/b][/color]\nTell your friend to tap Challenge a friend and enter it. Friend duels don't change your Rank." % Online.invite, 16))
		add(btn("Cancel challenge", _arena_cancel_invite, "alt"))
		return
	if not Hospital.can_fight():
		# an empty health bar keeps the commander out of the Arena (Yahya, Dec 19)
		var hl := lbl("Your commander is too hurt to fight. Heal in the Hospital to duel again.", 15, BAD)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add(hl)
		var hb := btn("Go to the Hospital", v_hospital, "grn")
		hb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add(hb)
		add(btn("Close", _arena_close, "alt"))
		return
	_arena_team_row()
	var fm: Button = _art_btn("Find a match", _arena_find, "red", "find")
	fm.custom_minimum_size = Vector2(minf(300.0, vw() - 90.0), 54)
	fm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add(fm)
	var r := row()
	r.add_child(_art_btn("Challenge a friend", v_arena_friend, "alt", "friend"))
	r.add_child(_art_btn("Competition", v_competition.bind(false), "alt", "trophy"))
	r.add_child(_art_btn("Weekend Event", func():
		_events_from = "arena"
		v_events(), "alt", "event"))
	add(r)
	add(btn("Close", _arena_close, "alt"))

# ---------------- weekend events (Dec 25) ----------------
## Friday + Saturday events, one kind a week in turn: World Boss, then Civilization
## War. The arena server keeps the schedule and the boss's one shared health bar.
const EVENT_NAMES := {"boss": "World Boss", "civ": "Civilization War"}
const BOSS_NAME := "Jarl of the North"

var _event_horn_at := -100.0

var events_pg: Control = null
## dev pictures: a pretend event shown without the server (-- --ui-try events_demo=...)
var events_demo := false

## The Weekend Event page (Yahya's parts, Dec 27): scripts/events_page.gd. This
## function only gathers the event's state for it; the page reports taps back.
func v_events() -> void:
	# the war horn greets the player once when the page opens, not on every refresh
	var hn := Time.get_ticks_msec() / 1000.0
	if hn - _event_horn_at > 45.0:
		Sfx.play("event_horn")
	_event_horn_at = hn
	if not events_demo:
		_hook_online()
		Online.connect_arena()
	if is_instance_valid(events_pg):
		events_pg.refresh(_events_state())
		return
	panel = "events"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/events_page.gd").new()
	pg.st = _events_state()
	if events_demo and "prizes_tab" in OS.get_cmdline_user_args():
		pg.tab = "prizes"
	pg.pick.connect(_events_pick)
	overlay.add_child(pg)
	events_pg = pg
	for c in root.get_children():
		if c.has_meta("toast"):
			c.visible = false

func _events_off() -> void:
	if is_instance_valid(events_pg):
		events_pg.queue_free()
		win.visible = true
	events_pg = null

## The daily Arena tasks window, opened from the Daily page (Yahya, Jan 2).
func _daily_tasks_open() -> void:
	UiCfg.click()
	var bx = load("res://scripts/daily_tasks_box.gd").new()
	bx.claim.connect(func(i: int):
		var tg := ArenaTasks.claim(i)
		if tg > 0:
			Sfx.play("coin")
			toast("Daily task done! +%d gold." % tg, 3.0)
			bx.refresh()
			if panel == "quests":
				v_quests())
	# on its own layer: the Daily page's crown and glows draw above the overlay
	var ly := CanvasLayer.new()
	ly.layer = 95
	ly.name = "DailyTasksLayer"
	root.add_child(ly)
	ly.add_child(bx)
	bx.tree_exited.connect(ly.queue_free)

func _events_pick(id: String) -> void:
	match id:
		"back": _events_back()
		"wheel": v_wheel()
		"range":
			# no shooter commander: the button still shows, but it opens the "Archers only" pop-up
			if Archery.shooters().is_empty():
				overlay.add_child(load("res://scripts/range_gate.gd").new())
			else:
				v_range()
		"fight":
			if String(Online.event.get("kind", "boss")) == "civ":
				_civ_fight()
			else:
				_boss_fight()
		"claim":
			var pz = Online.event.get("prize")
			if pz is Dictionary:
				Online.event_claim(int(pz.get("id", 0)))

func _events_state() -> Dictionary:
	var ev: Dictionary = Online.event
	var out := {"status": "loading", "kind": "boss", "title": "Weekend Event", "timer": "", "wheel_open": Wheel.is_open(), "range_open": Archery.is_open()}
	if ev.is_empty() or (Online.status != "online" and not events_demo):
		if Online.status == "online":
			Online.event_ask()
		return out
	var now := Time.get_unix_time_from_system()
	var kind := String(ev.get("kind", "boss"))
	var on := bool(ev.get("active", false))
	var me: Dictionary = ev.get("me", {}) if ev.get("me") is Dictionary else {}
	out["kind"] = kind
	out["status"] = "on" if on else "off"
	out["title"] = String(EVENT_NAMES.get(kind, kind))
	out["about"] = _event_about(kind)
	if on:
		out["timer"] = "Ends in %s" % Online.fmt_left(maxi(0, int(float(ev.get("ends_at", 0)) / 1000.0 - now)))
	else:
		out["timer"] = "Opens on Friday, in %s. Open Friday and Saturday." % Online.fmt_left(maxi(0, int(float(ev.get("starts_at", 0)) / 1000.0 - now)))
	if ev.get("prize") is Dictionary:
		var rw: Dictionary = Online.EVENT_REWARDS.get(String((ev["prize"] as Dictionary).get("bracket", "")), {})
		if not rw.is_empty():
			out["prize"] = {"name": String(rw["n"]), "text": _event_reward_text(rw)}
	var pair := _b3d_pair()
	var prizes := []
	if kind == "civ":
		var sc: Dictionary = ev.get("score", {})
		var mine := String(me.get("civ", ""))
		if mine == "":
			mine = String(Data.S.get("civ", ""))
		out["about"] = _event_about("civ") + " A win scores %d, a defeat %d." % [int(sc.get("win", 10)), int(sc.get("loss", 2))]
		out["stand_3d"] = pair[0]
		out["side"] = {"name": String(_civ_def(mine).get("n", "your side")), "crest": "res://assets/art/civs/crest_%s.png" % mine, "pts": 0}
		var rows := []
		for rr in ev.get("civs", []):
			var cv := _civ_def(String(rr["id"]))
			var is_me := String(rr["id"]) == mine
			if is_me:
				out["side"]["pts"] = int(rr["pts"])
			rows.append({"place": int(rr["place"]), "name": String(cv.get("n", rr["id"])), "color": String(cv.get("c", "#c8a24a")), "pts": int(rr["pts"]), "me": is_me})
		out["civs"] = rows
		out["me"] = {"tries": int(me.get("tries", 0)), "of": int(me.get("of", 5)),
			"line": "You have scored %d for your civilization." % int(me["pts"]) if int(me.get("pts", 0)) > 0 else ""}
		out["fight"] = "Fight"
		out["can_fight"] = on and int(me.get("tries", 0)) > 0 and mine != ""
		for k in ["civ_win", "civ_top", "civ_fought"]:
			prizes.append([String(Online.EVENT_REWARDS[k]["n"]), _event_reward_text(Online.EVENT_REWARDS[k])])
	else:
		var bs: Dictionary = ev.get("boss", {}) if ev.get("boss") is Dictionary else {}
		var dead := bool(bs.get("dead", false))
		# the giant stands on the podium (until his own model is in: the rival commander, enlarged)
		out["stand_3d"] = BOSS_MODEL if Char3D.BUILTIN.has(BOSS_MODEL) else pair[1]
		out["stand_k"] = 1.18
		out["bar"] = {"name": BOSS_NAME, "hp": float(bs.get("hp", bs.get("max", 1))), "max": float(bs.get("max", 1)), "dead": dead}
		var line := ""
		if dead:
			line = "The boss has fallen! Prizes are ready for everyone who fought."
		elif int(me.get("dmg", 0)) > 0:
			line = "Your damage: %d  (place #%d of %d fighters)" % [int(me["dmg"]), int(me.get("place", 0)), int(bs.get("players", 0))]
		out["me"] = {"tries": int(me.get("tries", 0)), "of": int(me.get("of", 3)), "line": line}
		out["fight"] = "Fight"
		out["can_fight"] = on and not dead and int(me.get("tries", 0)) > 0
		var top := []
		for rr in ev.get("top", []):
			top.append({"place": int(rr["place"]), "name": String(rr["name"]), "crest": "res://assets/art/civs/crest_%s.png" % String(rr.get("civ", "")),
				"val": int(rr["dmg"]), "me": bool(rr.get("me", false))})
		out["top"] = top
		for k in ["top", "kill", "tried"]:
			prizes.append([String(Online.EVENT_REWARDS[k]["n"]), _event_reward_text(Online.EVENT_REWARDS[k])])
	out["prizes"] = prizes
	return out

func _civ_def(id: String) -> Dictionary:
	for c in Data.CIVS:
		if String(c["id"]) == id:
			return c
	return {}

var _events_from := "arena"

## The lobby's Weekend button: straight to the event page, and Back returns to the lobby.
func v_weekend() -> void:
	_events_from = "lobby"
	v_events()

## The red dot on the lobby button: a prize waits, or the event is on with fights left today.
func _weekend_badge() -> bool:
	var ev: Dictionary = Online.event
	if ev.is_empty():
		return false
	if ev.get("prize") is Dictionary:
		return true
	var me: Dictionary = ev.get("me", {}) if ev.get("me") is Dictionary else {}
	return bool(ev.get("active", false)) and int(me.get("tries", 0)) > 0

func _events_back() -> void:
	if _events_from == "modes":
		v_modes()
	elif _events_from == "lobby":
		_arena_from_modes = false
		_arena_close()
	else:
		v_arena()

## The SELECT BATTLE MODE page (scripts/battle_modes.gd): BATTLE in the lobby always
## opens it. Map Battle = the next stage's duel, Arena, and the two weekend events;
## an event that is not running is chained and counts down to its next battle.
var modes_page: Control = null
var _arena_from_modes := false

func v_modes() -> void:
	_hook_online()
	if Online.configured():
		Online.connect_arena()
		if Online.status == "online":
			Online.event_ask()
	panel = "modes"
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/battle_modes.gd").new()
	pg.state_cb = _modes_state
	pg.pick.connect(_modes_pick)
	overlay.add_child(pg)
	modes_page = pg

func _modes_off() -> void:
	if is_instance_valid(modes_page):
		modes_page.queue_free()
		win.visible = true
	modes_page = null

## What the page shows now. A kind that is not running: its next start is this
## event's start when it is the coming one, else one week after it (they alternate).
func _modes_state() -> Dictionary:
	var out := {"gold": _short(int(Data.S["gold"])), "gems": _short(Store.gems()), "arena": Meta.arena_open(),
		"arena_note": "Clear stage %d\nto open" % (Meta.ARENA_UNLOCK - 1)}
	var ev: Dictionary = Online.event
	var now := Time.get_unix_time_from_system()
	for kind in ["boss", "civ"]:
		var e := {"open": false, "wait": "NEXT BATTLE SOON"}
		if not ev.is_empty():
			var mine: bool = String(ev.get("kind", "")) == kind
			var live := bool(ev.get("active", false)) and float(ev.get("ends_at", 0)) / 1000.0 > now
			if mine and live:
				e["open"] = true
			else:
				var at := float(ev.get("starts_at", 0)) / 1000.0 + (0.0 if mine else 7.0 * 86400.0)
				if at > now:
					e["wait"] = "NEXT BATTLE IN " + Online.fmt_left(int(at - now))
		out[kind] = e
	return out

func _modes_pick(id: String) -> void:
	if touch_scroll != null and touch_scroll.just_dragged():
		return
	UiCfg.click()
	match id:
		"back":
			close_win()
		"settings":
			v_settings()
		"gold", "gems":
			_open_shop()
		"map":
			v_map()  # the world map: the player taps the current stage and starts it there (Yahya, Dec 26)
		"arena":
			if not Meta.arena_open():
				toast("The Arena opens after stage %d." % (Meta.ARENA_UNLOCK - 1))
				return
			_arena_from_modes = true
			v_arena()
		"boss", "civ":
			if not Meta.arena_open():
				toast("Weekend events open after stage %d." % (Meta.ARENA_UNLOCK - 1))
				return
			if not bool(_modes_state()[id]["open"]):
				toast(String(_modes_state()[id]["wait"]).capitalize() + ".")
				return
			_events_from = "modes"
			v_events()

func _civ_fight() -> void:
	if b3d != null and is_instance_valid(b3d):
		return
	Online.civ_start(String(Data.S.get("civ", "")))

## The server opened one battle: a champion of the rival civilization in the 3D arena,
## a little stronger than the player.
## Team battles (Yahya, Dec 26; stage 1): 2 against 2 or 4 against 4 on the arena sand,
## against the computer and with computer team-mates. Free play: a win pays gold only,
## no Rank. Real players join in a later stage.
const TEAM_GOLD := 40   # gold for a win, times the fighters a side

func _arena_team_row() -> void:
	add(lbl("Team battle: fight beside computer allies. A side loses when all its fighters fall. Free play, a win pays gold.", 13, DIM))
	var r := row()
	r.add_child(_art_btn("2 vs 2", _team_go.bind(2), "alt", "friend"))
	r.add_child(_art_btn("4 vs 4", _team_go.bind(4), "alt", "friend"))
	add(r)

func _team_go(n: int) -> void:
	if b3d != null and is_instance_valid(b3d):
		return
	Sfx.play("war_drums")
	var pair := _b3d_pair()
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = pair[0]
	b3d.foe_id = pair[1]
	b3d.team_n = n
	b3d.linked = true
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.hero_pas = Passives.battle()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	b3d.finished.connect(func(won: bool):
		if won:
			Data.S["gold"] = int(Data.S["gold"]) + TEAM_GOLD * n
			Sfx.play("coin")
			toast("Team victory! +%d gold." % (TEAM_GOLD * n), 4.0)
		else:
			toast("Your team fell. Try again.", 3.0)
		if b3d != null and is_instance_valid(b3d):
			ArenaTasks.note(b3d.match_stats(), won)
		Data.save_game()
		if b3d != null and is_instance_valid(b3d):
			b3d.close())
	b3d.closed.connect(func():
		b3d = null
		set_view("lobby")
		v_arena())
	add_child(b3d)
	Sfx.music("duel")

var _team_t0 := 0.0

func _arena_redraw_d(_d: Dictionary = {}) -> void:
	if is_instance_valid(arena_pg):
		arena_pg.refresh()

## 2 VS 2 / 4 VS 4 FIGHT: with the Arena online, look for real players in a server room
## (computers fill the empty places after a short wait); otherwise play the computer.
func _team_pick(n: int) -> void:
	if not Online.configured() or Online.status != "online":
		_team_go(n)
	elif Online.team_search == n:
		Online.team_cancel()
	elif Online.searching or Online.invite != "" or Online.in_match:
		toast("Finish your 1 VS 1 search first.")
	else:
		if Online.team_search > 0:
			Online.team_cancel()
		_team_t0 = Time.get_ticks_msec() / 1000.0
		Online.team_find(n)
	_arena_redraw_d()

## Which 3D model stands in each place of a team room: a player's own commander (or
## Attila for shooters, Saladin for the rest, while that commander has no model), and
## for the computer fighters one not yet on their side where the models allow.
func _team_models(m: Dictionary) -> Array:
	var c3: GDScript = load("res://scripts/b3d/char3d.gd")
	var pool: Array = c3.ids().filter(func(x): return c3.def(String(x)).get("style", "melee") != "" and not c3.def(String(x)).get("soldier", false) and String(x) != "boss_viking" and not BattlePass.coming(String(x)))
	var n := int(m.get("n", 2))
	var sl: Array = m.get("slots", [])
	var out := []
	out.resize(n * 2)
	for k in 2:
		var used := []
		for i in n:
			var place := k * n + i
			var card = sl[place].get("card") if place < sl.size() else null
			if card is Dictionary:
				var id := String(c3.for_commander(String((card.get("hero", {}) as Dictionary).get("cmdr", ""))))
				if id == "":
					id = "attila" if String(card.get("cls", "")) == "shooters" else "saladin"
				out[place] = id
				used.append(id)
		for i in n:
			var place := k * n + i
			if out[place] == null:
				var free: Array = pool.filter(func(x): return not (x in used))
				out[place] = String(free[0]) if not free.is_empty() else String(pool[place % pool.size()])
				used.append(out[place])
	return out

## The server found a team room: open the 3D arena with every place filled.
func _team_net_go(m: Dictionary) -> void:
	if b3d != null and is_instance_valid(b3d):
		b3d.close()
	Sfx.play("war_drums")
	var n := int(m.get("n", 2))
	var me := int(m.get("you", 0))
	var models := _team_models(m)
	var my_side := 0 if me < n else 1
	var mates := []
	var foes := []
	for place in n * 2:
		if place == me:
			continue
		if (0 if place < n else 1) == my_side:
			mates.append(models[place])
		else:
			foes.append(models[place])
	if battle_paused:
		_resume_battle()
	overlay.visible = false
	panel = ""
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = String(models[me])
	b3d.foe_id = String(foes[0])
	b3d.team_ids = mates
	b3d.rival_ids = foes
	b3d.team_n = n
	b3d.tnet = true
	b3d.t_room = m
	b3d.linked = true
	b3d.hero_label = String(Data.S.get("name", ""))
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.hero_pas = Passives.battle()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	b3d.finished.connect(func(won: bool):
		if won:
			Data.S["gold"] = int(Data.S["gold"]) + TEAM_GOLD * n
			Sfx.play("coin")
			toast("Team victory! +%d gold." % (TEAM_GOLD * n), 4.0)
		else:
			toast("Your team fell. Try again.", 3.0)
		if b3d != null and is_instance_valid(b3d):
			ArenaTasks.note(b3d.match_stats(), won)
		Data.save_game()
		if b3d != null and is_instance_valid(b3d):
			b3d.close())
	b3d.closed.connect(func():
		b3d = null
		# leaving in the middle: a computer fighter takes the place over
		Online.team_quit()
		set_view("lobby")
		v_arena())
	add_child(b3d)
	Sfx.music("duel")

func _civ_go(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast(String({"closed": "The event is closed.", "no_tries": "No battles left today. Come back tomorrow.", "bad_civ": "Choose a civilization first."}.get(String(d.get("why", "")), "Can't start the battle.")))
		Online.event_ask()
		return
	if b3d != null and is_instance_valid(b3d):
		return
	Sfx.play("war_drums")
	var pair := _b3d_pair()
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = pair[0]
	b3d.foe_id = pair[1]
	b3d.linked = true
	b3d.foe_hp_k = 1.25
	b3d.foe_pow = 1.15
	# the rival civilization sends its own Bladecaster
	if Char3D.BUILTIN.has("bc_" + String(d.get("foe", ""))):
		b3d.foe_id = "bc_" + String(d["foe"])
	b3d.foe_label = ("%s Champion" % String(_civ_def(String(d.get("foe", ""))).get("n", "Rival"))).to_upper()
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.hero_pas = Passives.battle()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	_boss_sent = false
	b3d.finished.connect(func(won: bool):
		_boss_sent = true
		Online.civ_end(won)
		Data.save_game()
		if b3d != null and is_instance_valid(b3d):
			b3d.close())
	b3d.closed.connect(func():
		# leaving early is a defeat (the battle is already spent)
		if not _boss_sent:
			_boss_sent = true
			Online.civ_end(false)
		b3d = null
		set_view("lobby")
		v_events())
	add_child(b3d)

func _civ_done(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast("The battle was not counted.")
	else:
		if bool(d.get("won", false)):
			Sfx.play("loot")
		toast("%s +%d for your civilization." % ["Victory!" if bool(d.get("won", false)) else "Defeat.", int(d.get("pts", 0))], 3.5)
	_arena_redraw()

func _event_about(kind: String) -> String:
	if kind == "boss":
		return "One giant, one health bar shared by every player. Each fight lasts 60 seconds and all your damage counts. Three fights a day."
	return "Every civilization fights for its banner: each win scores for your side."

func _event_reward_text(rw: Dictionary) -> String:
	var t := Online.reward_text(rw)
	var n := (rw.get("stickers", []) as Array).size()
	if n > 0:
		t += ("" if t == "" else ", ") + ("a rare Arena sticker" if n == 1 else "%d rare Arena stickers" % n)
	return t

func _boss_fight() -> void:
	if b3d != null and is_instance_valid(b3d):
		return
	Online.boss_start()

## The server opened one fight (or said why not): the 3D arena with the giant.
func _boss_go(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast(String({"closed": "The event is closed.", "dead": "The boss has already fallen.", "no_tries": "No fights left today. Come back tomorrow."}.get(String(d.get("why", "")), "Can't start the fight.")))
		Online.event_ask()
		return
	if b3d != null and is_instance_valid(b3d):
		return
	Sfx.play("war_drums")
	var pair := _b3d_pair()
	var st := Data.stats()
	var pc: Dictionary = Data.CL[String(Data.S["cls"])]
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = pair[0]
	b3d.foe_id = BOSS_MODEL if Char3D.BUILTIN.has(BOSS_MODEL) else pair[1]
	b3d.linked = true
	b3d.boss = true
	b3d.boss_max = float(d.get("max", 1))
	b3d.boss_hp0 = float(d.get("hp", 1))
	# a stronger account takes more off the shared bar with the same blow
	b3d.boss_k = BOSS_DMG_K * clampf(float(st["atk"]) / maxf(1.0, float(pc["atk"])), 1.0, 6.0)
	b3d.foe_pow = 1.6
	b3d.foe_label = BOSS_NAME.to_upper()
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.hero_pas = Passives.battle()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	_boss_sent = false
	b3d.finished.connect(_boss_finished)
	b3d.closed.connect(func():
		# leaving early still counts the damage dealt so far (the try is already spent)
		if not _boss_sent and b3d != null and is_instance_valid(b3d):
			_boss_sent = true
			Online.boss_hit(b3d.boss_score())
		b3d = null
		set_view("lobby")
		v_events())
	add_child(b3d)

var _boss_sent := false
const BOSS_MODEL := "boss_viking"
const BOSS_DMG_K := 4.0

func _boss_finished(_won: bool) -> void:
	if b3d == null or not is_instance_valid(b3d):
		return
	_boss_sent = true
	Data.S["boss_best"] = maxi(int(Data.S.get("boss_best", 0)), int(b3d.boss_score()))  # shown on the profile
	Online.boss_hit(b3d.boss_score())
	Data.save_game()
	b3d.close()

func _boss_done(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast("The fight was not counted.")
	elif bool(d.get("killed", false)):
		Sfx.play("loot")
		toast("You struck the final blow! %d damage." % int(d.get("dmg", 0)), 4.0)
	else:
		toast("%d damage dealt to the boss." % int(d.get("dmg", 0)), 3.0)
	_arena_redraw()

func _event_claimed(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast("No prize to claim.")
		return
	var rw: Dictionary = Online.EVENT_REWARDS.get(String(d.get("bracket", "")), {})
	if not rw.is_empty():
		# Yahya, Dec 27: the prize arrives as a sealed letter in the Mail and is taken there
		var civ := String(d.get("kind", "boss")) == "civ"
		var letter := {"id": "event_%s_%s" % ["civ" if civ else "boss", str(d.get("id", d.get("event", int(Time.get_unix_time_from_system() / 86400.0))))],
			"cat": "reward", "seal": true,
			"title": ("Civilization War" if civ else "World Boss") + " prize",
			"body": "%s. Your prize from the weekend event: %s." % [String(rw.get("n", "Well fought")), _event_reward_text(rw)],
			"rw": rw.duplicate(true)}
		if Mail.deliver(letter):
			Data.save_game()
		Sfx.play("prize")
		toast("Your prize is sealed in the Mail.", 4.0)
	# a top-three finish is kept on the profile for good: "boss_1", "civ_2"...
	var place := int(d.get("place", 0))
	if place >= 1 and place <= 3:
		var md: Dictionary = Data.S.get("medals", {})
		var mk := "%s_%d" % ["civ" if String(d.get("kind", "boss")) == "civ" else "boss", place]
		md[mk] = int(md.get(mk, 0)) + 1
		Data.S["medals"] = md
		Data.save_game()
	Online.event_ask()
	render_all()

## Yahya's Gemini Arena art (tools/cut_arena_art.py -> assets/art/arena/).
const ARENA_ART_DIR := "res://assets/art/arena/"
const RANK_ART := ["bronze", "silver", "gold", "platinum", "diamond", "crown"]

func _rank_emblem(rk: Dictionary, size: float) -> TextureRect:
	var i := clampi(int(rk.get("tier_idx", 0)), 0, RANK_ART.size() - 1)
	var path := ARENA_ART_DIR + "rank_%s.png" % RANK_ART[i]
	if not ResourceLoader.exists(path):
		return null
	var r := img(path, size)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return r

## The turning compass-shield while a match is searched (8 frames).
var _search_tex: AnimatedTexture
func _search_anim(size: float) -> Control:
	if _search_tex == null:
		_search_tex = AnimatedTexture.new()
		_search_tex.frames = 8
		for k in 8:
			_search_tex.set_frame_texture(k, tex(ARENA_ART_DIR + "search_%d.png" % k))
			_search_tex.set_frame_duration(k, 0.11)
	var r := TextureRect.new()
	r.texture = _search_tex
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return r

## The page picture behind the Arena windows (until the lobby page shell):
## "arena" = colosseum gate, "competition" = hall of champions with burning
## torches on its painted holders, "" = none.
## Torch flame spots on competition_bg.jpg: x, y of the cup top (0..1), size.
const COMP_TORCHES := [[0.117, 0.347, 0.030], [0.310, 0.404, 0.022], [0.432, 0.441, 0.018],
	[0.515, 0.466, 0.016], [0.945, 0.391, 0.026], [0.921, 0.445, 0.018]]
var _flame_tex: AnimatedTexture

## Opens an Arena page: a full page of the lobby page shell (PageShell, its top
## bar carries the title) with Yahya's picture as backdrop, or a window with a
## heading when the shell does not apply (not in the lobby).
func _arena_page(id: String, title: String) -> void:
	var bg := ARENA_ART_DIR + ("competition_bg.jpg" if id == "competition" else "arena_bg.jpg")
	# the Weekend Event page takes its own picture once Yahya's art is in
	if id == "events" and ResourceLoader.exists(ARENA_ART_DIR + "events_bg.jpg"):
		bg = ARENA_ART_DIR + "events_bg.jpg"
	PageShell.open(self, id, title, bg)
	if not page_on:
		add(head(title))

func _arena_bg(which: String) -> void:
	var old := overlay.get_node_or_null("ArenaBg")
	var want := which if not page_on else ""
	if old != null and (want == "" or String(old.get_meta("which", "")) != want):
		overlay.remove_child(old)
		old.queue_free()
		old = null
	if page_on:
		# the page shell shows the picture: only the torch flames go on it
		if which == "competition" and page_layer != null and page_layer.get_child_count() > 0:
			var pic := page_layer.get_child(0) as TextureRect
			if pic != null and not pic.has_meta("flames"):
				pic.set_meta("flames", true)
				_add_flames(pic)
		return
	if want == "" or old != null:
		return
	var r := TextureRect.new()
	r.name = "ArenaBg"
	r.set_meta("which", which)
	r.texture = tex(ARENA_ART_DIR + ("competition_bg.jpg" if which == "competition" else "arena_bg.jpg"))
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(r)
	overlay.move_child(r, 0)
	if which == "competition":
		_add_flames(r)

func _add_flames(r: TextureRect) -> void:
	if _flame_tex == null:
		_flame_tex = AnimatedTexture.new()
		_flame_tex.frames = 8
		for k in 8:
			_flame_tex.set_frame_texture(k, tex(ARENA_ART_DIR + "flame_%d.png" % k))
			_flame_tex.set_frame_duration(k, 0.09)
	for t in COMP_TORCHES:
		var f := TextureRect.new()
		f.texture = _flame_tex
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_SCALE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.set_meta("spot", t)
		r.add_child(f)
	r.resized.connect(_place_flames.bind(r))
	_place_flames.call_deferred(r)

## Keeps the flames on their holders whatever the screen shape (the picture is
## scaled to cover the screen, so part of it is cut off at the sides or top).
func _place_flames(r: TextureRect) -> void:
	if not is_instance_valid(r) or r.texture == null:
		return
	var ts := r.texture.get_size()
	var k := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var off := (r.size - ts * k) * 0.5
	for f in r.get_children():
		var t: Array = f.get_meta("spot")
		var w := float(t[2]) * ts.x * k * 1.15
		var h := w * 55.0 / 48.0
		var cup := off + Vector2(float(t[0]) * ts.x, float(t[1]) * ts.y) * k
		f.size = Vector2(w, h)
		f.position = cup - Vector2(w * 0.5, h * 0.92)

## Rematch the same player: both must press it (server "rematch"); the
## match then starts by itself. Meanwhile the Arena page waits.
## The commander's Arena health (scripts/hospital.gd) with a way to the Hospital.
func _arena_health_line() -> Control:
	var v := Hospital.hp()
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	h.add_child(lbl("Commander health:", 14, INK, null, false))
	var bar := HospitalPage._bar(v, Vector2(150, 22), F_HEAD_B, 13)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	if v < 100 and Hospital.can_fight():
		h.add_child(btn("Hospital", v_hospital, "alt"))
	return h

## Arena doors check the commander's health first (Yahya, Dec 19).
func _arena_hurt_block() -> bool:
	if Hospital.can_fight():
		return false
	toast("Your commander is too hurt for the Arena. Heal in the Hospital first.", 3.0)
	return true

func _arena_rematch(nm: String) -> void:
	if _arena_hurt_block():
		return
	Online.request_rematch()
	toast("Waiting for %s to accept the rematch..." % nm, 3.0)
	_back_to_arena()

func _arena_find() -> void:
	if _arena_hurt_block():
		return
	_search_t0 = Time.get_ticks_msec() / 1000.0
	Online.find_match()
	v_arena()

func _arena_search_tick() -> void:
	if overlay.visible and panel == "arena" and Online.searching:
		v_arena()

func _arena_cancel_search() -> void:
	Online.cancel_search()
	v_arena()

func _arena_cancel_invite() -> void:
	Online.cancel_invite()
	v_arena()

## The account's Rank: tier, points, wins and the Competition line.
func _rank_card(rk: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Frames.card())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var em := _rank_emblem(rk, 84)
	if em != null:
		em.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(em)
	var tl := lbl(Online.tier_name(rk), 22, Online.tier_color(rk), F_HEAD_B, false)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var pl := lbl("%d rank points · %d wins · %d losses" % [int(rk.get("points", 0)), int(rk.get("w", 0)), int(rk.get("l", 0))], 14, INK, null, false)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pl)
	var s: Dictionary = rk.get("season", {})
	var place := int(s.get("place", 0))
	var cl := lbl("Competition: %d points%s · ends in %s" % [int(s.get("pts", 0)), (" · #%d" % place) if place > 0 else "", Online.fmt_left(Online.season_left())], 13, DIM, null, false)
	var ch := _icon_line("hourglass", cl, 18)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(ch)
	pc.add_child(v)
	return pc

func v_arena_friend() -> void:
	_arena_page("arena", "Challenge a friend")
	add(lbl("Make a code and send it to your friend, or enter your friend's code. Friend duels don't change your Rank.", 14, DIM))
	add(_art_btn("Make a code", _arena_make_code, "red", "friend"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_arena_code_edit = LineEdit.new()
	_arena_code_edit.placeholder_text = "Friend's code"
	_arena_code_edit.max_length = 4
	_arena_code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_arena_code_edit.custom_minimum_size = Vector2(140, 40)
	h.add_child(_arena_code_edit)
	h.add_child(btn("Join", _arena_join_code))
	add(h)
	add(btn("Back", v_arena, "alt"))

func _arena_make_code() -> void:
	if _arena_hurt_block():
		return
	Online.create_invite()
	v_arena()

func _arena_join_code() -> void:
	if _arena_hurt_block():
		return
	if _arena_code_edit != null and _arena_code_edit.text.strip_edges().length() == 4:
		Online.join_invite(_arena_code_edit.text)

## The Competition: points table of the current 6 days (or the last ones),
## the time left, rewards by place and the reward of the last Competition.
func v_competition(prev := false) -> void:
	_hook_online()
	_arena_page("competition", "Last Competition" if prev else "Competition")
	var d: Dictionary = Online.lb
	var want := "prev" if prev else "cur"
	if d.is_empty() or String(d.get("which", "")) != want:
		add(lbl("Loading the table...", 15, INK))
		Online.ask_leaderboard(prev)
		add(btn("Back", v_arena, "alt"))
		return
	if not prev:
		var left := maxi(0, int(float(d.get("ends_at", 0)) / 1000.0 - Time.get_unix_time_from_system()))
		add(_icon_line("hourglass", lbl("Every ranked win scores 10 points (more against higher ranks), a loss 2. The table restarts every 6 days: ends in %s." % Online.fmt_left(left), 14, DIM)))
	var me: Dictionary = d.get("me", {})
	var rows: Array = d.get("rows", [])
	if rows.is_empty():
		add(lbl("No ranked matches yet. Be the first!", 15, INK))
	var top := rows.filter(func(x): return int(x["place"]) <= 3)
	if not top.is_empty():
		add(_comp_podium(top))
	for rr in rows.slice(0, 50):
		if int(rr["place"]) > 3:
			add(_comp_row(rr))
	if int(me.get("place", 0)) > 50:
		add(lbl("You: #%d with %d points" % [int(me["place"]), int(me["pts"])], 15, GOLD))
	# rewards by place (Yahya's prize table, Online.REWARDS)
	add(_icon_line("prize_trophy", lbl("Rewards", 15, GOLD), 26))
	for k in ["first", "second", "third", "top10", "top50", "top100", "joined"]:
		var rw: Dictionary = Online.REWARDS[k]
		var rl := lbl("%s: %s" % [String(rw["n"]), Online.reward_text(rw)], 13, DIM)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add(_icon_line("prize_medal" if k in ["first", "second", "third"] else "prize_chest", rl, 18))
	var r2 := row()
	if prev:
		if String(me.get("bracket", "")) != "" and not bool(me.get("claimed", false)):
			r2.add_child(_art_btn("Claim reward (#%d)" % int(me.get("place", 0)), Online.claim_reward, "grn", "chest"))
		r2.add_child(btn("This Competition", v_competition.bind(false), "alt"))
	else:
		r2.add_child(btn("Last Competition", v_competition.bind(true), "alt"))
	r2.add_child(btn("Back", v_arena, "alt"))
	add(r2)

## A plate button with one of Yahya's Arena icons (assets/art/arena/icon_*.png).
func _art_btn(text: String, cb: Callable, kind: String, icon: String) -> Button:
	var b := btn(text, cb, kind)
	var path := ARENA_ART_DIR + "icon_%s.png" % icon
	if ResourceLoader.exists(path):
		b.icon = tex(path)
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_constant_override("h_separation", 6)
	return b

## An Arena icon in front of a line of text.
func _icon_line(icon: String, l: Control, size := 22) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var path := ARENA_ART_DIR + ("%s.png" % icon if icon.begins_with("prize_") else "icon_%s.png" % icon)
	if ResourceLoader.exists(path):
		var ic := img(path, size)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	if l is Label:
		(l as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h

## The first three of the Competition: gold in the middle, silver left,
## bronze right, each class picture inside its laurel frame.
func _comp_podium(top: Array) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 18)
	for want in [2, 1, 3]:
		for rr in top:
			if int(rr["place"]) != want:
				continue
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 0)
			var sz := 78.0 if want == 1 else 62.0
			var fr := Control.new()
			fr.custom_minimum_size = Vector2(sz, sz)
			fr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var fi := img(ARENA_ART_DIR + "top_%s.png" % ["gold", "silver", "bronze"][want - 1], sz)
			fi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			fi.size = Vector2(sz, sz)
			fr.add_child(fi)
			var ic := "res://assets/icons/%s.png" % String(rr.get("cls", "knight"))
			if ResourceLoader.exists(ic):
				var ci := img(ic, sz * 0.42)
				ci.position = Vector2(sz * 0.29, sz * 0.31)
				ci.size = Vector2(sz * 0.42, sz * 0.42)
				fr.add_child(ci)
			v.add_child(fr)
			var col: Color = [GOLD, Color("#cfd6de"), Color("#c98a4b")][want - 1]
			var nl := lbl(String(rr["name"]), 14, GOLD if bool(rr.get("me", false)) else INK, F_HEAD_B, false)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(nl)
			var pl := lbl("#%d · %d pts" % [want, int(rr["pts"])], 13, col, F_BODY, false)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(pl)
			h.add_child(v)
	return h

## One Competition place on Yahya's wooden plate; the place number sits in
## the round socket at its left end.
var _row_plate_sb: StyleBoxTexture
func _comp_row(rr: Dictionary) -> Control:
	if _row_plate_sb == null:
		_row_plate_sb = StyleBoxTexture.new()
		_row_plate_sb.texture = tex(ARENA_ART_DIR + "row_plate.png")
		_row_plate_sb.texture_margin_left = 52
		_row_plate_sb.texture_margin_right = 12
		_row_plate_sb.texture_margin_top = 10
		_row_plate_sb.texture_margin_bottom = 10
		_row_plate_sb.content_margin_left = 4
		_row_plate_sb.content_margin_right = 14
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _row_plate_sb)
	pc.custom_minimum_size = Vector2(0, 33)
	if bool(rr.get("me", false)):
		pc.self_modulate = Color(1.2, 1.12, 0.95)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var pn := lbl("%d" % int(rr["place"]), 14 if int(rr["place"]) < 100 else 11, GOLD, F_HEAD_B, false)
	pn.custom_minimum_size = Vector2(36, 0)
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(pn)
	var ic := "res://assets/icons/%s.png" % String(rr.get("cls", "knight"))
	if ResourceLoader.exists(ic):
		var ci := img(ic, 20)
		ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ci)
	var nl := lbl("%s · %s" % [String(rr["name"]), String(rr.get("tier", ""))], 14, GOLD if bool(rr.get("me", false)) else INK, F_BODY, false)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nl)
	var pl := lbl("%d pts" % int(rr["pts"]), 14, INK, F_HEAD_B, false)
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(pl)
	pc.add_child(h)
	return pc

func _arena_claimed(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		toast("Nothing to claim.")
		return
	var rw: Dictionary = Online.REWARDS.get(String(d.get("bracket", "joined")), Online.REWARDS["joined"])
	Online.grant_reward(rw)
	Sfx.play("loot")
	toast("Competition reward (%s): %s" % [String(rw["n"]), Online.reward_text(rw)], 4.0)
	Online.lb = {}
	render_all()
	v_competition(true)

func _arena_close() -> void:
	if Online.searching:
		Online.cancel_search()
	if Online.invite != "":
		Online.cancel_invite()
	close_win()
	if _arena_from_modes:
		_arena_from_modes = false
		v_modes()

## A match was found: build the other player's hero as the foe and fight.
func _start_online(m: Dictionary) -> void:
	var opp: Dictionary = m.get("opp", {})
	var h: Dictionary = opp.get("hero", {})
	var foe := {"name": String(opp.get("name", "Rival")), "cls": String(opp.get("cls", "knight")),
		"hp": int(h.get("hp", 100)), "atk": int(h.get("atk", 10)), "def": int(h.get("def", 0)),
		"crit": int(h.get("crit", 5)), "cd": int(h.get("cd", 50)), "el": String(h.get("el", "")),
		"boss": false, "stage": int(opp.get("lvl", 1)), "arena": 1, "online": true,
		"net_host": bool(m.get("host", false)), "opp": opp}
	if not Data.CL.has(foe["cls"]):
		foe["cls"] = "knight"
	if battle_paused:
		_resume_battle()
	overlay.visible = false
	panel = ""
	if _b3d_on():
		_start_online3d(m, foe)
		return
	battle.start(foe)
	set_view("battle")

## The online duel in the 3D arena (Dec 23). Each phone plays its own commander's 3D
## model; the other player's commander comes with the match (a commander with no 3D
## model yet is played by Attila for shooters, Saladin for the rest). Strengths are the
## two heroes' real numbers measured against each other, as in the map duel.
func _start_online3d(m: Dictionary, foe: Dictionary) -> void:
	if b3d != null and is_instance_valid(b3d):
		b3d.close()
	var c3: GDScript = load("res://scripts/b3d/char3d.gd")
	var opp: Dictionary = foe["opp"]
	var oh: Dictionary = opp.get("hero", {})
	var theirs := String(c3.for_commander(String(oh.get("cmdr", ""))))
	if theirs == "":
		theirs = "attila" if String(foe["cls"]) == "shooters" else "saladin"
	var st := Data.stats()
	var fc: Dictionary = Data.CL[String(foe["cls"])]
	var pc: Dictionary = Data.CL[String(Data.S["cls"])]
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = _b3d_pair()[0]
	b3d.foe_id = theirs
	b3d.linked = true
	b3d.net = true
	b3d.net_host = bool(m.get("host", false))
	b3d.net_cls = [String(Data.S["cls"]), String(foe["cls"])]
	b3d.foe_hp_k = clampf((float(foe["hp"]) / float(fc["hp"])) / maxf(0.1, float(st["hp"]) / float(pc["hp"])), 0.5, 2.0)
	b3d.foe_pow = clampf((float(foe["atk"]) / float(fc["atk"])) / maxf(0.1, float(st["atk"]) / float(pc["atk"])), 0.5, 2.0)
	b3d.foe_label = String(foe["name"])
	b3d.foe_look = String(oh.get("wsk", ""))
	b3d.hero_label = String(Data.S.get("name", ""))
	b3d.hero_pas = Passives.battle()
	b3d.stickers = _stickers()
	b3d.potions = int(Data.S["potions"])
	b3d.moves = _b3d_moves()
	b3d.potion_used.connect(func():
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1))
	b3d.finished.connect(_b3d_online_finished.bind(foe))
	add_child(b3d)
	Sfx.music("duel")
	b3d.closed.connect(func():
		b3d = null
		# leaving in the middle of the duel gives it to the other player
		if Online.in_match:
			Online.forfeit()
		if panel != "result":
			set_view(view))

## The 3D online duel is over: the same pay-out, rank, mail and result page as before.
func _b3d_online_finished(won: bool, foe: Dictionary) -> void:
	if won and Wheel.win_ticket():
		toast("+1 Lucky Wheel ticket")
	var S = Data.S
	var wr := Data.wear(won, false)
	Analytics.battle_end(0, won, true)
	var ms: Dictionary = b3d.match_stats() if b3d != null and is_instance_valid(b3d) else {}
	kill_reel = (b3d.reel.duplicate() if won and b3d != null and is_instance_valid(b3d) else [])
	ArenaTasks.note(ms, won)
	var waited := 0.0
	while Online.last_end.is_empty() and waited < 6.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var end: Dictionary = Online.last_end
	var rk: Dictionary = end.get("rank", Online.rank)
	var g := _arena_gold(won)
	S["gold"] = int(S["gold"]) + g
	if won:
		Meta.track("arena")
	var opp: Dictionary = foe.get("opp", {})
	result = {"arena": true, "online": true, "win": won, "gold": g, "ranked": bool(end.get("ranked", true)),
		"rank": {"tier": Online.tier_name(rk), "points": int(rk.get("points", 0)), "delta": int(rk.get("delta", 0)),
			"season_pts": int((rk.get("season", {}) as Dictionary).get("pts", 0)), "season_delta": int(rk.get("season_delta", 0))},
		"name": foe["name"], "opp": {"name": String(opp.get("name", foe["name"])), "cls": String(opp.get("cls", foe["cls"])), "lvl": int(opp.get("lvl", 1))},
		"reason": String(end.get("reason", "")), "wear": wr, "ms": ms}
	if won:
		result["keys"] = Tavern.keys_from_arena()
	Mail.arena_report(result)
	Data.save_game()
	var aj := "arena_win" if won else "arena_lose"
	Sfx.jingle(aj if ResourceLoader.exists("res://assets/music/%s.ogg" % aj) else ("victory" if won else "defeat"))
	panel = "result"
	if b3d != null and is_instance_valid(b3d):
		b3d.close()
	render_all()
	v_result()

## dev: the 3D half of the two-copy Arena test (add --arena3d to the --arena-duel line).
func _arena_duel_test3d(nm: String) -> void:
	await get_tree().create_timer(3.0).timeout
	print("ARENA3D %s go=%s host=%s hero=%s foe=%s" % [nm, b3d.net_go, b3d.net_host, b3d.char_id, b3d.foe_id])
	await _shot("duel3d_%s_1" % nm, true)
	b3d.net_auto = true
	if "clocktest" in OS.get_cmdline_user_args():
		# dev: nobody fights and the clock is short, so the round ends on time
		b3d.net_auto = false
		b3d.net_clock = 6.0
	b3d.emote(0 if b3d.net_host else 1)
	await get_tree().create_timer(1.2).timeout
	print("ARENA3D %s said=%s heard=%s clock=%.0f" % [nm, b3d.emote_say[0], b3d.emote_say[1], b3d.net_clock])
	b3d.hud.emote_open = true
	b3d.hud.say_pick = 1
	await get_tree().process_frame
	await _shot("duel3d_%s_say" % nm, true)
	b3d.hud.emote_open = false
	b3d.hud.say_pick = -1
	# the real gesture: hold the button, slide onto the fourth sticker, let go
	await get_tree().create_timer(2.2).timeout
	b3d.hud._down(9, b3d.hud._emote_btn().get_center())
	b3d.hud._move(9, b3d.hud._emote_chip(3).get_center(), Vector2.ZERO)
	b3d.hud._up(9)
	print("ARENA3D %s slid=%s open=%s" % [nm, b3d.emote_say[0], b3d.hud.emote_open])
	var shot2 := false
	var shot3 := false
	var w := 0
	while panel != "result" and w < 40000:
		await get_tree().process_frame
		if b3d != null and is_instance_valid(b3d):
			if not shot2 and b3d.hits >= 3:
				shot2 = true
				await _shot("duel3d_%s_2" % nm, true)
			if not shot3 and b3d.net_round >= 2 and not b3d.net_decided:
				shot3 = true
				if "clocktest" in OS.get_cmdline_user_args():
					b3d.net_clock = 6.0
				print("ARENA3D %s round2 wins=%s hp=%.0f foe=%.0f clock=%.0f timed=%d" % [nm, str(b3d.net_wins), b3d.hero.hp, b3d.foe.hp, b3d.net_clock, b3d.net_time_sent])
				await _shot("duel3d_%s_3" % nm, true)
		w += 1
	print("ARENA3D %s done win=%s reason=%s rounds=%s gold=%s" % [nm, result.get("win"), str(result.get("reason")), str((result.get("ms", {}) as Dictionary).get("rounds")), str(result.get("gold"))])
	await get_tree().create_timer(1.0).timeout
	await _shot("duel3d_%s_4" % nm, true)
	get_tree().quit()

## The gold an online duel gives (gold comes from battle wins, Yahya).
func _arena_gold(won: bool) -> int:
	return (40 + int(Data.S["lvl"]) * 3) if won else 10

func _back_to_arena() -> void:
	set_view("hub")
	v_arena()

## Test runs only (--shots and friends): an online duel against a standing
## stand-in, with no server (Online.loopback answers like the server would).
func _arena_test_match() -> void:
	Online.start_loopback()
	_start_online({"t": "match", "id": "test", "ranked": true, "host": true, "seed": 1,
		"opp": {"uid": "test-rival", "name": "Rival", "cls": "spears", "lvl": int(Data.S["lvl"]), "power": Data.power(),
			"hero": {"hp": int(Data.stats()["hp"]), "atk": int(Data.stats()["atk"]), "def": int(Data.stats()["def"]), "crit": 5, "cd": 50}}})

# ---------- seasonal event ----------
func _event_box() -> Control:
	var ev := Meta.event()
	var v := VBoxContainer.new()
	if ev.is_empty():
		return v
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dq_card("#4b3115", "#c9973c", 8))
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 6)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var th := _dq_icon(DQ_ART + "event_winter.png", 0)
	th.custom_minimum_size = Vector2(70, 76)
	h.add_child(th)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	var nm := lbl(String(ev["n"]), 20, DQ_GOLD, F_HEAD_B, false)
	nm.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02))
	nm.add_theme_constant_override("outline_size", 4)
	tv.add_child(nm)
	tv.add_child(lbl(String(ev["d"]), 13, DQ_DIM))
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", _dq_card("#2a1a08", "#6b4d22", 3))
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 5)
	ph.add_child(_dq_icon(Store.GEM_ICON, 16))
	ph.add_child(lbl("%d" % Store.gems(), 16, DQ_CREAM, F_HEAD_B, false))
	pill.add_child(ph)
	tv.add_child(pill)
	h.add_child(tv)
	b.add_child(h)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in Data.SLOT_ORDER:
		var ss: String = slot
		var sample := Data.mk_item(ss, 1, 3, Data.S["cls"])
		r.add_child(_dq_shop_slot(Data.icon_path(sample), Data.RAR[3]["c"], Meta.EVENT_ITEM, func(): _buy_event_item(ss), "Legendary " + String(Data.SLOTS[ss])))
	r.add_child(_dq_shop_slot(DQ_ART + "r_gem.png", "#5fb4ff", Meta.EVENT_RUNE, _buy_event_gem, "Flawless rune"))
	b.add_child(r)
	pc.add_child(b)
	v.add_child(pc)
	return v

## An event reward slot: rarity-framed icon with a gem cost tag under it.
func _dq_shop_slot(icon: String, rc: String, cost: int, cb: Callable, tip: String) -> Control:
	var can := Store.gems() >= cost
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var b := Button.new()
	b.custom_minimum_size = Vector2(50, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var st := _dq_card("#2a1a08", rc, 4)
	st.set_border_width_all(3)
	for stn in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(stn, st)
	b.icon = tex(icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.disabled = not can
	b.pressed.connect(_on_btn.bind(cb))
	if not can:
		b.modulate = Color(0.8, 0.78, 0.74)
	col.add_child(b)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", _dq_card("#d9a43a" if can else "#6b5a40", "#ffe08a" if can else "#8a7a60", 1))
	var th := HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 2)
	th.add_child(_dq_icon(Store.GEM_ICON, 12))
	th.add_child(lbl("%d" % cost, 12, Color("#3a2306"), F_HEAD_B, false))
	tag.add_child(th)
	col.add_child(tag)
	return col

func _buy_event_item(slot: String) -> void:
	var it := Meta.buy_event_item(slot)
	if it.is_empty():
		return
	Sfx.play("loot")
	toast("%s added to your pack." % it["name"])
	v_quests()

func _buy_event_gem() -> void:
	var g := Meta.buy_event_gem()
	if g == "":
		return
	Sfx.play("gem")
	toast("Got a %s." % Data.gem_name(g))
	v_quests()

func _on_finished(won: bool) -> void:
	var S = Data.S
	# coins of Coin Shower lie on the ground until the reward page is up
	if battle != null and battle.spr_p != null and battle.spr_p.rig != null:
		battle.spr_p.rig.clear_coins()
	var n: int = battle.n
	var in_arena := int(battle.e.get("arena", 0)) > 0
	var wr := Data.wear(won, n % 5 == 0 and not in_arena)
	var lv0 := int(S["lvl"])
	Analytics.battle_end(n, won, int(battle.e.get("arena", 0)) > 0)
	if won and n % 5 == 0:
		Analytics.event("boss_win", {"stage": n, "cls": S["cls"]})
	if int(battle.e.get("arena", 0)) > 0:
		# online: wait (a few seconds at most) for the server's rank update
		var waited := 0.0
		while Online.last_end.is_empty() and waited < 6.0:
			await get_tree().create_timer(0.25).timeout
			waited += 0.25
		var end: Dictionary = Online.last_end
		var rk: Dictionary = end.get("rank", Online.rank)
		var g := _arena_gold(won)
		S["gold"] = int(S["gold"]) + g
		if won:
			Meta.track("arena")
		var opp: Dictionary = battle.e.get("opp", {})
		result = {"arena": true, "online": true, "win": won, "gold": g, "ranked": bool(end.get("ranked", true)),
			"rank": {"tier": Online.tier_name(rk), "points": int(rk.get("points", 0)), "delta": int(rk.get("delta", 0)),
				"season_pts": int((rk.get("season", {}) as Dictionary).get("pts", 0)), "season_delta": int(rk.get("season_delta", 0))},
			"name": battle.e["name"], "opp": {"name": String(opp.get("name", battle.e["name"])), "cls": String(opp.get("cls", battle.e["cls"])), "lvl": int(opp.get("lvl", 1))},
			"reason": String(end.get("reason", "")), "wear": wr, "ms": battle.match_stats()}
		# Arena injuries: a win costs 5% health, a loss 10% (Yahya, Dec 19)
		if Hospital.ENABLED:
			result["hurt"] = Hospital.hurt(won)
			result["health"] = Hospital.hp()
		if won:
			result["keys"] = Tavern.keys_from_arena()  # Tavern chest keys (PR 228)
		Mail.arena_report(result)  # a battle report in Mail (Yahya, Dec 18)
		Data.save_game()
		# Higgsfield arena stingers (crowd cheer / groan), the old ones if missing
		var aj := "arena_win" if won else "arena_lose"
		Sfx.jingle(aj if ResourceLoader.exists("res://assets/music/%s.ogg" % aj) else ("victory" if won else "defeat"))
		render_all()
		v_result()
		return
	var loot := _map_result(won, n, wr, lv0)
	if won:
		battle.show_beams(loot)
		await get_tree().create_timer(1.6).timeout
		# a story stage's ending (boss stages) plays before the rewards
		if StoryScene.wants(n, "win"):
			var ws := StoryScene.make(self, n, "win")
			add_child(ws)
			await ws.done
	Data.save_game()
	render_all()
	v_result()

## The pay-out of a map duel, 2D or 3D: fills `result`, moves the stage on, and returns
## the spoils to choose from (empty after a defeat).
func _map_result(won: bool, n: int, wr, lv0: int) -> Array:
	var S = Data.S
	if not won:
		result = {"win": false, "n": n, "wear": wr}
		Sfx.jingle("defeat")
		return []
	if true:
		var s := Data.stats()
		var boss := n % 5 == 0
		var gold := int(round((15 + n * 6) * (2.0 if boss else 1.0) * (1.0 + s["gold"] / 100.0)))
		var xp := int(round((20 + n * 8) * (1.5 if boss else 1.0) * (1.0 + s["xp"] / 100.0)))
		S["gold"] = int(S["gold"]) + gold
		S["xp"] = int(S["xp"]) + xp
		S["wins"] = int(S["wins"]) + 1
		var lv := 0
		while int(S["xp"]) >= Data.xp_need(S["lvl"]):
			S["xp"] = int(S["xp"]) - Data.xp_need(S["lvl"])
			S["lvl"] = int(S["lvl"]) + 1
			lv += 1
		var poses := Emotes.sync_level()
		S["stage"] = n + 1
		S["best"] = maxi(int(S["best"]), n)
		if int(S["lvl"]) > lv0:
			Analytics.event("level_up", {"level": int(S["lvl"]), "cls": S["cls"]})
		var slots := Data.SLOT_ORDER.duplicate()
		slots.shuffle()
		var loot := []
		for k in slots.slice(0, 3):
			loot.append(Data.mk_item(k, n, Data.roll_rar(boss), S["cls"]))
		S["loot"] = loot
		S["foe"] = Data.mk_foe(n + 1)
		StoryScene.apply_foe(S["foe"])
		var gem := ""
		if boss or randf() < 0.25:
			gem = Data.roll_gem(n)
			Data.add_gem(gem)
		var arm := ""
		if Data.OLD_ARMS and boss and randf() < 0.35:
			arm = Data.arm_drop()
		var mats := Data.roll_mats(n, boss)
		result = {"win": true, "n": n, "gold": gold, "xp": xp, "lv": lv, "gem": gem, "arm": arm, "mats": mats, "wear": wr, "poses": poses}
		result["keys"] = Tavern.keys_from_map(boss)
		# bosses sometimes leave a whetstone
		if boss and randf() < 0.4 and Data.whets() < Data.WHET_MAX:
			Data.S["whet"] = Data.whets() + 1
			result["whet"] = 1
		Meta.track("win")
		if boss:
			Meta.track("boss")
		if not Meta.event().is_empty():
			var sh := 3 if boss else 1
			Store.add_gems(sh)
			result["event_gems"] = sh
		Sfx.jingle("victory")
		Data.save_game()
		return loot
	return []

func v_result() -> void:
	panel = "result"
	var r := result
	if r.get("arena", false) and r.has("ms"):
		_v_arena_win(r)
		return
	if r.get("arena", false):
		begin_win(false)
		add(head("Arena victory" if r["win"] else "Arena defeat", 22, GOOD if r["win"] else BAD))
		var rk = r.get("rank", {})
		var rline := ""
		if typeof(rk) == TYPE_DICTIONARY and bool(r.get("ranked", true)):
			var dl := int(rk.get("delta", 0))
			rline = " · [color=#f2b03a]%s[/color] %d (%s%d) · Competition +%d" % [String(rk.get("tier", "")), int(rk.get("points", 0)), "+" if dl >= 0 else "", dl, int(rk.get("season_delta", 0))]
		if r["win"]:
			add(rt("You beat %s. [color=#f2b03a]+%d gold[/color]%s" % [r["name"], int(r["gold"]), rline], 16))
		else:
			add(rt("%s won this time. [color=#f2b03a]+%d gold[/color]%s" % [r["name"], int(r["gold"]), rline], 16))
		_wear_line(r)
		_keys_line(r)
		var ar := row()
		ar.add_child(_rfx(btn("Back to the Arena", _back_to_arena), "main"))
		ar.add_child(_rfx(btn("Return to village", to_village, "alt"), "alt"))
		add(ar)
		return
	# a milestone level was reached in this duel: the welcome page comes first
	if r["win"] and int(r.get("lv", 0)) > 0 and not r.get("lv_seen", false):
		r["lv_seen"] = true
		var mile := _lv_milestone(int(Data.S["lvl"]) - int(r["lv"]), int(Data.S["lvl"]))
		if mile > 0:
			v_levelup(mile, int(r["lv"]))
			return
	if not r["win"]:
		_v_defeat(r)
		return
	if vic_spoils and Data.S["loot"] != null:
		_v_spoils()
		return
	vic_spoils = false
	_v_victory(r)

## The Arena victory page (scripts/arena_win_page.gd): a full screen of its own with
## the duel's numbers (damage, HP left, potions, uses of each skill) over the window layer.
var arena_win_page: Control = null
var kill_reel: Array = []     # Battle3D.reel of the duel just won: the victory page's moving background
func _v_arena_win(r: Dictionary) -> void:
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/arena_win_page.gd").new()
	pg.setup(r.get("ms", {}), {"gold": int(r.get("gold", 0)), "rank": r.get("rank", 0), "name": String(r.get("name", "")), "opp": r.get("opp", {})}, bool(r.get("win", true)))
	pg.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	if bool(r.get("win", true)):
		pg.reel = kill_reel
	kill_reel = []
	if Data.S != null:
		pg.hero_tex = Look.hero_texture()
		pg.cmdr3d = String(Data.S.get("cmdr", ""))
		if pg.cmdr3d == "" or load("res://scripts/b3d/char3d.gd").for_commander(pg.cmdr3d) == "":
			pg.cmdr3d = "foe_" + String(_b3d_pair()[0])
	# Rematch: the same champion again (online: the same player, see the Arena PvP thread)
	pg.can_rematch = bool(r.get("online", false)) and Online.status == "online" and String(r.get("reason", "ko")) in ["ko", "time"]
	pg.rematch.connect(func(): _arena_win_off(); _arena_rematch(String(r.get("name", ""))))
	pg.back_arena.connect(func(): _arena_win_off(); _back_to_arena())
	pg.to_lobby.connect(func(): _arena_win_off(); to_village())
	overlay.add_child(pg)
	arena_win_page = pg
	# Tavern keys won in this duel (the full page has no reward list of its own)
	var ks: Dictionary = r.get("keys", {})
	if not ks.is_empty():
		var parts := []
		for k in ks:
			parts.append("+%d %s key" % [int(ks[k]), String(Tavern.chest(k)["n"]).split(" ")[0]])
		toast("Tavern: " + ", ".join(parts))

func _arena_win_off() -> void:
	if is_instance_valid(arena_win_page):
		arena_win_page.queue_free()
	arena_win_page = null
	win.visible = true

## The DEFEATED page (scripts/defeat_page.gd, Yahya's Gemini art, Dec 16): a full
## screen over the window layer, like the Arena result page. Road/map losses only.
func _v_defeat(r: Dictionary) -> void:
	begin_win(false)
	win.visible = false
	var pg = load("res://scripts/defeat_page.gd").new()
	pg.foe_name = String(r.get("foe_name", battle.e.get("name", "The foe")))
	pg.note = _wear_text(r)
	pg.tip = Data.pick(["Guard when the foe readies a Heavy Blow or a skill.", "The Blacksmith adds 12% to an item per forge level.", "Carry potions: the Merchant sells them in the lobby.", "Save 4 energy for your skill and use it when the foe guards."])
	pg.can_revive = not r.get("b3d", false) and not battle.revived and int(battle.e.get("arena", 0)) == 0 and Ads.ready_to_show()
	pg.make_btn = func(t: String, cb: Callable, k: String) -> Button: return btn(t, cb, k)
	pg.revive.connect(func(): _arena_win_off(); _ad_revive())
	pg.retry.connect(func(): _arena_win_off(); start_battle())
	pg.to_lobby.connect(func(): _arena_win_off(); to_village())
	overlay.add_child(pg)
	arena_win_page = pg

## Victory screen in the style of Yahya's mock-up: crown and VICTORY ribbon over
## turning light rays and confetti, a framed reward row, then the buttons.
func _v_victory(r: Dictionary) -> void:
	begin_win(false)
	win.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var w := minf(vw() - 24.0, 400.0)
	var hdr := Control.new()
	# Yahya (Dec 19): in landscape the whole page fits one screen, no scrolling
	hdr.custom_minimum_size = Vector2(0, minf(w, vh() * 0.44 if land() else w) * 432.0 / 1056.0 + (14.0 if land() else 26.0))
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rays: Control = load("res://scripts/victory_fx.gd").new()
	rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rays.center_k = Vector2(0.5, 0.5)
	hdr.add_child(rays)
	var rib := TextureRect.new()
	rib.texture = tex("res://assets/art/victory/ribbon.png")
	rib.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rib.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rib.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rib.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rib.offset_top = 14
	rib.offset_bottom = -6
	rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(rib)
	add(hdr)
	var st: Label = lbl(("Stage %d cleared" % int(r["n"])).to_upper(), 22, Color.WHITE, F_HEAD_B)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_color_override("font_outline_color", Color("#3a1d10"))
	st.add_theme_constant_override("outline_size", 6)
	add(st)
	if r["lv"] > 0:
		var lu: Label = lbl("Level up! Now level %d" % int(Data.S["lvl"]), 16, Color("#f2b03a"))
		lu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add(lu)
	for pn in r.get("poses", []):
		var pl: Label = lbl("New victory pose: %s" % pn, 15, Color("#ffe9a8"))
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add(pl)
	# reward panel
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb("#1d1b28ee", "#c99a3c", 3, 6))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pc.add_child(pv)
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 10)
	# the weapons and gear won come out of the chest too, one slot each
	var loot: Array = Data.S["loot"] if Data.S["loot"] != null else []
	var shown := mini(loot.size(), 3)
	var sz := clampf((w - 50.0 - 8.0 * (2 + shown)) / float(2 + shown), 56.0, 64.0 if land() else 110.0)
	slots.add_theme_constant_override("separation", 10 if shown == 0 else 6)
	slots.add_child(_vic_slot("coins", "+%d" % int(r["gold"]), Color("#ffd23f"), sz))
	slots.add_child(_vic_slot("gem", "+%d XP" % int(r["xp"]), Color("#7dd3fc"), sz))
	for i in shown:
		var more := loot.size() - shown if i == shown - 1 else 0
		slots.add_child(_vic_item_slot(loot[i], sz, more))
	# the rewards come out of a chest (played once per result; rebuilds skip it)
	var rc: Control = load("res://scripts/reward_chest.gd").new()
	rc.custom_minimum_size = Vector2(0, 78.0 if land() else clampf(w * 0.3, 90.0, 124.0))
	for i in slots.get_child_count():
		var sv := slots.get_child(i)
		var sl := sv.get_child(1) as Label
		var tx: Texture2D
		var n := 0
		if i == 0:
			tx = tex("res://assets/art/victory/coins.png")
			n = int(r["gold"])
		elif i == 1:
			tx = tex("res://assets/art/victory/gem.png")
			n = int(r["xp"])
		else:
			tx = tex(Data.icon_path(loot[i - 2]))
		rc.targets.append({"icon": sv.get_child(0), "lbl": sl, "txt": sl.text, "n": n, "tex": tx, "pix": i >= 2})
	rc.done = bool(r.get("chest_seen", false))
	r["chest_seen"] = true
	pv.add_child(rc)
	pv.add_child(slots)
	_vic_extras(r, pv)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 10)
	pm.add_theme_constant_override("margin_right", 10)
	pm.add_child(pc)
	# buttons: in landscape they stand beside the rewards (Yahya, Dec 19: the
	# player must not scroll down to reach them); upright they go underneath
	var bv := VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", 10 if land() else 12)
	var bw := 200.0 if land() else minf(w - 60.0, 300.0)
	var bh := 48.0 if land() else 54.0
	if Data.S["loot"] == null:
		var vb := _rfx(btn("To the village", to_village), "main")
		vb.custom_minimum_size = Vector2(bw, bh)
		bv.add_child(vb)
		var nb := _rfx(btn("Next stage", start_battle, "grn"), "main")
		nb.icon = tex("res://assets/icons/sword_0.png")
		nb.add_theme_constant_override("icon_max_width", 22 if land() else 26)
		nb.custom_minimum_size = Vector2(bw * (1.0 if land() else 0.8), bh - 6.0)
		bv.add_child(nb)
	else:
		var ob := _rfx(btn("Open the chest", func(): vic_spoils = true; v_result(), "grn"), "ad")
		ob.custom_minimum_size = Vector2(bw, bh)
		bv.add_child(ob)
		var g := 0
		for it in Data.S["loot"]:
			g += Data.sell_val(it)
		var sk := _skip_btn(g)
		sk.custom_minimum_size = Vector2(bw * (1.0 if land() else 0.9), bh - 10.0)
		bv.add_child(sk)
	for b in bv.get_children():
		(b as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var big := (b as Control).custom_minimum_size.y >= bh
		_fit_btn_text(b as Button, (b as Control).custom_minimum_size.x, 20 if big else 17)
	if land():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		pm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pm)
		row.add_child(bv)
		add(row)
	else:
		add(pm)
		add(bv)

## Yahya (Dec 19): a button's word sits inside its plate, clear of the jewelled
## ends; a long word gets a smaller font instead of running over the frame.
func _fit_btn_text(b: Button, width: float, max_fs: int) -> void:
	var f: Font = b.get_theme_font("font")
	var inner := width * 0.66
	if b.icon != null:
		inner -= float(b.get_theme_constant("icon_max_width") + 6)
	var fs := max_fs
	while f != null and fs > 10 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > inner:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	b.set_meta("hs", true)   # the size is final: _scale_head_font must not grow it past the plate

func _vic_slot(name: String, txt: String, col: Color, sz: float) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var i := img("res://assets/art/victory/%s.png" % name, sz)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	v.add_child(i)
	var l: Label = lbl(txt.to_upper(), 18, col, F_HEAD_B)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color("#120e18"))
	l.add_theme_constant_override("outline_size", 5)
	v.add_child(l)
	return v

## Materials as small icons with counts; plus=true writes "+N" (found), else "×N" (owned).
func _mat_row(mats: Dictionary, plus := false, need := {}) -> Control:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 14)
	for k in Data.MAT_ORDER:
		if not need.is_empty():
			if not need.has(k):
				continue
		elif not mats.has(k) or int(mats[k]) <= 0:
			if plus:
				continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		var ic := img("res://assets/icons/mat_%s.png" % k, 30)
		# drawn 32 px icons stay crisp; bigger art (Yahya's Gemini icons) is scaled smoothly
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if ic.texture != null and ic.texture.get_width() <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR
		ic.tooltip_text = String(Data.MATS[k]["n"])
		h.add_child(ic)
		var t := ""
		var col := Color(Data.MATS[k]["c"])
		if not need.is_empty():
			var have := Data.mat_count(k)
			t = "%d/%d" % [have, int(need[k])]
			col = GOOD if have >= int(need[k]) else BAD
		else:
			t = ("+%d" if plus else "×%d") % int(mats.get(k, 0))
		var l := lbl(t, 16, col, F_HEAD_B, false)
		l.add_theme_color_override("font_outline_color", Color("#120e18"))
		l.add_theme_constant_override("outline_size", 4)
		h.add_child(l)
		r.add_child(h)
	return r

## One line under a duel result: how worn the weapon is now, and a warning when it broke.
func _wear_line(r: Dictionary) -> void:
	if int(r.get("whet", 0)) > 0:
		add(rt("[center][color=#cfd8e3]+1 Whetstone[/color] (sharpens a weapon, +%d durability).[/center]" % Data.WHET_DUR, 15))
	var t := _wear_text(r)
	if t != "":
		add(rt("[center]" + t + "[/center]", 15))

## The weapon-health line after a duel (BBCode), "" when the weapon is fine.
func _wear_text(r: Dictionary) -> String:
	var w: Dictionary = r.get("wear", {})
	if w.is_empty():
		return ""
	var a := int(w["after"])
	if a <= 0 and int(w["before"]) > 0:
		return "[color=#ff7a66]Your weapon broke![/color] It deals half damage until the Blacksmith repairs it."
	elif a <= 0:
		return "[color=#ff7a66]Your weapon is broken[/color] (half damage). Repair it at the Blacksmith."
	elif a <= 25:
		return "[color=#f2b03a]Weapon durability %d/%d.[/color] Visit the Blacksmith soon." % [a, Data.DUR_MAX]
	return ""

## "Skip and take N [coin]": the gold coin icon stands in for the word gold.
func _skip_btn(g: int) -> Button:
	var sk := _rfx(btn("Skip and take %d" % int(round(g / 2.0)), _skip_loot, "alt"), "alt")
	sk.icon = tex("res://assets/icons/gold.png")
	sk.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sk.add_theme_constant_override("icon_max_width", 22)
	sk.add_theme_constant_override("h_separation", 4)
	# a Button's icon sits at its far edge: size the plate to the text so the
	# coin ends up right after the number
	sk.ready.connect(func():
		for n in ["normal", "hover", "pressed", "disabled", "focus"]:
			var st := sk.get_theme_stylebox(n)
			if st != null:
				st = st.duplicate()
				st.content_margin_left = st.get_margin(SIDE_LEFT) + 14.0
				st.content_margin_right = st.get_margin(SIDE_RIGHT) + 14.0
				sk.add_theme_stylebox_override(n, st)
		sk.custom_minimum_size.x = 0.0
		sk.custom_minimum_size.x = sk.get_minimum_size().x)
	return sk

## A won weapon or piece of gear: its icon on a card of its rarity colour,
## the rarity name under it ("+N" more on the last one when there are more).
func _vic_item_slot(it: Dictionary, sz: float, more: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var col := Data.rcol(it["rar"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(sz, sz)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", sb(Color(col.darkened(0.72), 0.95).to_html(), col.to_html(false), 3, 8))
	var i := img(Data.icon_path(it), sz * 0.7)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(i)
	v.add_child(card)
	var name := String(Data.RAR[int(it["rar"])]["n"]).split(" ")[-1]
	var l: Label = lbl((name + (" +%d" % more if more > 0 else "")).to_upper(), 12 if sz < 80.0 else 14, col, F_HEAD_B)
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color("#120e18"))
	l.add_theme_constant_override("outline_size", 5)
	v.add_child(l)
	return v

## Shards, gems and boss weapons found in this fight, under the reward row.
func _vic_extras(r: Dictionary, parent: VBoxContainer) -> void:
	var keep := win_box
	win_box = parent
	var mats: Dictionary = r.get("mats", {})
	if not mats.is_empty():
		add(_mat_row(mats, true))
	_wear_line(r)
	_keys_line(r)
	if int(r.get("event_gems", 0)) > 0:
		add(rt("[color=%s]+%d ❖ gems[/color] (%s)" % [Meta.event().get("c", "#ffffff"), int(r["event_gems"]), Meta.event().get("n", "Event")], 15))
	if String(r.get("gem", "")) != "":
		var gh := HBoxContainer.new()
		gh.add_theme_constant_override("separation", 8)
		gh.add_child(img(Data.gem_icon(r["gem"]), 28))
		var gt := rt("Found a [color=%s]%s[/color]. Socket it at the Blacksmith." % [Data.GEMS[Data.gem_type(r["gem"])]["c"], Data.gem_name(r["gem"])], 15)
		gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gh.add_child(gt)
		add(gh)
	if String(r.get("arm", "")) != "":
		var aw := Data.arm_find(String(r["arm"]))
		var ah := HBoxContainer.new()
		ah.add_theme_constant_override("separation", 8)
		var ai := img(Data.arm_icon(aw), 56)
		ai.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ah.add_child(ai)
		var at := rt("The boss dropped a signature weapon: [color=%s]%s[/color] (%s). See it in the Armory." % [aw["c"], aw["n"], aw["civ"]], 15)
		at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ah.add_child(at)
		add(ah)
	win_box = keep

## The chest's contents: pick what to equip or keep.
func _v_spoils() -> void:
	begin_win(true)
	add(head("Choose your spoils", 18))
	var full: bool = Data.S["inv"].size() >= Data.PACKMAX
	var grid := GridContainer.new()
	grid.columns = 3 if vw() >= 760 else 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for it in Data.S["loot"]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# every card as tall as the tallest, so the three button rows line up (Yahya, Dec 19)
		var card := tip_card(it, Data.S["eq"].get(it["slot"]))
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(card)
		# Equip and Keep side by side, the same size, centred under their card
		var br := HBoxContainer.new()
		br.alignment = BoxContainer.ALIGNMENT_CENTER
		br.add_theme_constant_override("separation", 10)
		var id := str(it["id"])
		var can := Data.can_equip(it)
		var eb := btn("Equip" if can else "Needs level %d" % Data.req_lvl(it), func(): _take_loot(id, true), "grn", not can)
		if int(it["rar"]) >= 3:
			ButtonFx.style(eb, "stars", "rainbow")
		elif can:
			eb.set_meta("fx", RESULT_FX["main"][0])
		var kb := btn("Keep", func(): _take_loot(id, false), "alt", full)
		# press effects only: the slide-in entrances moved the buttons out of their row
		kb.set_meta("fx", RESULT_FX["alt"][0])
		for bb in [eb, kb]:
			bb.custom_minimum_size = Vector2(maxf(132.0, bb.custom_minimum_size.x), maxf(48.0, bb.custom_minimum_size.y))
			bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			br.add_child(bb)
		col.add_child(br)
		grid.add_child(col)
	add(grid)
	add(lbl(("Your pack is full. " if full else "") + "Numbers in brackets compare with what you wear now. Swapped gear goes to your pack.", 14, DIM))
	var g := 0
	for it in Data.S["loot"]:
		g += Data.sell_val(it)
	add(_skip_btn(g))

## Button motion on the Victory / Defeated windows. Each entry is
## [tap, idle, entrance] by name; the numbers match the button-effects gallery
## (ButtonFx.TAP / IDLE / ENTER), so a pick like "use 13 on the ad button" is one edit here.
var vic_spoils := false

const RESULT_FX := {
	"ad": ["spring", "breathe", ""],    # 32 spring + 31 breathing with a shine sweep
	"main": ["spring", "", "bounce"],   # 32 spring press + 34 bounce-in
	"alt": ["dip", "", "rise"],             # 33 light press dip only
}

func _rfx(b: BaseButton, kind: String) -> BaseButton:
	var f: Array = RESULT_FX[kind]
	b.set_meta("fx", f[0])
	if f[1] != "":
		ButtonFx.style(b, "", f[1])
	if f[2] != "":
		b.set_meta("fx_in", f[2])
	return b

func _take_loot(id: String, equip: bool) -> void:
	var S = Data.S
	var it = null
	for x in S["loot"]:
		if str(x["id"]) == id:
			it = x
	if it == null:
		return
	if equip and not Data.can_equip(it):
		toast("You need level %d to wear this." % Data.req_lvl(it))
		return
	if equip:
		var old = S["eq"].get(it["slot"])
		if old != null:
			S["inv"].append(old)
		S["eq"][it["slot"]] = it
	else:
		if S["inv"].size() >= Data.PACKMAX:
			toast("Your pack is full.")
			return
		S["inv"].append(it)
	if S["inv"].size() > Data.PACKMAX:
		var x = S["inv"].pop_front()
		S["gold"] = int(S["gold"]) + Data.sell_val(x)
		toast("Pack full: sold %s." % x["name"])
	S["loot"] = null
	Data.save_game()
	Sfx.play("coin")
	to_village()

func _skip_loot() -> void:
	var g := 0
	for it in Data.S["loot"]:
		g += Data.sell_val(it)
	Data.S["gold"] = int(Data.S["gold"]) + int(round(g / 2.0))
	Data.S["loot"] = null
	Data.save_game()
	Sfx.play("coin")
	to_village()

func to_village() -> void:
	_arena_win_off()
	overlay.visible = false
	panel = ""
	hub.place_at_gate()
	set_view("hub")

# ================= keys =================
func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var k: int = ev.keycode
	if k == KEY_ESCAPE and panel == "ctrl":
		_ctrl_done()
		return
	if k == KEY_ESCAPE and panel in ["bag", "hero", "smith", "shop", "board", "dummy", "skills", "quests", "arena"] + SOCIAL_PANELS:
		close_win()
		return
	if panel != "":
		return
	if view == "battle":
		var acts := {KEY_1: "strike", KEY_2: "heavy", KEY_3: "guard", KEY_4: "skill", KEY_5: "potion", KEY_7: "skill2", KEY_8: "m1", KEY_9: "m2", KEY_0: "slide", KEY_SPACE: "jump", KEY_T: "throw"}
		if acts.has(k):
			battle.do_turn(acts[k])
		elif k == KEY_6 and not battle.busy:
			to_village()
	elif view == "hub":
		if k == KEY_ENTER or k == KEY_SPACE:
			start_battle()
		elif k == KEY_1:
			sel = ""
			v_bag()
		elif k == KEY_2:
			v_hero()
		elif k == KEY_4:
			v_board()
		elif k == KEY_5:
			v_quests()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if panel == "ctrl":
			_ctrl_done()
			return
		if panel in ["bag", "hero", "smith", "shop", "board", "dummy", "help"] + SOCIAL_PANELS and view == "hub":
			close_win()
		elif view == "battle" and not battle.busy:
			to_village()

# ================= small callbacks =================
func _on_battle_changed() -> void:
	render_duel()
	render_bottom()

## Tap handlers of list tiles: skip the release that ends a scrolling drag.
func _tap_ok(cb: Callable) -> void:
	if touch_scroll != null and touch_scroll.just_dragged():
		return
	cb.call()

func _on_btn(cb: Callable) -> void:
	if touch_scroll != null and touch_scroll.just_dragged():
		return
	UiCfg.click()  # the button's own sound from the Buttons page, else the click
	cb.call()

func _on_play_games_changed() -> void:
	if panel == "hero" and Data.S != null:
		v_hero()

func v_chat() -> void:
	social.v_chat()

func _on_mail_fetched(_n: int) -> void:
	if panel == "mail" and page_on:
		v_mail()
	elif view == "hub":
		render_lobby()

## The Hospital page: heal Arena injuries with gold or a free ad (scripts/hospital_page.gd).
func v_hospital() -> void:
	HospitalPage.build(self)

## The Mail page: Arena reports, update letters, rewards (scripts/mail_page.gd).
func v_mail() -> void:
	MailPage.build(self)

func v_profile() -> void:
	social.v_edit()

func _open_bag() -> void:
	sel = ""
	v_bag()

func _new_confirmed() -> void:
	draft_name = ""
	v_create(0)

func _random_name(le: LineEdit) -> void:
	draft_name = _free_name()
	le.text = draft_name

func _pick_class(k: String) -> void:
	pick_cls = k
	v_create()

func _on_cell(id: String, cb: Callable) -> void:
	sel = id
	UiCfg.click()  # the button's own sound from the Buttons page, else the click
	cb.call()

func _equip_from_bag(id: String) -> void:
	Data.equip(id)
	toast("Equipped.")
	v_bag()

func _sell_from_shop(id: String) -> void:
	Data.sell(id)
	Meta.track("sell")
	Sfx.play("coin")
	sel = ""
	v_shop()

# ================= automated test (used by CI) =================
## Store gold sword: Infantry only, priced in gold, never offered for free.
func _gold_sword_test(shots: bool) -> void:
	var gs := "cenotaph"
	for w in Data.arm_list("infantry"):
		if w.get("shop", false):
			push_error("store sword is in the free sword list")
	if Data.shop_swords().size() < 3:
		push_error("store swords missing")
	for w in Data.shop_swords():
		if not ResourceLoader.exists(Data.arm_icon(w)):
			push_error("store sword icon missing: " + String(w["id"]))
	if Data.arm_price(Data.arm_find(gs)) != 12000:
		push_error("store sword price is not 12000 gold")
	var keep := {"cls": Data.S["cls"], "gold": Data.S["gold"], "sword": Data.S.get("sword", ""),
		"arms": Data.S.get("arms", {}).duplicate()}
	Data.S["cls"] = "knight"
	Data.S["gold"] = 50000
	if Data.shop_buy(gs):
		push_error("a non-Infantry hero bought the Infantry store sword")
	tr_tab = "weapons"
	tr_cls = ""
	v_treasury()
	await get_tree().create_timer(0.4).timeout
	await _shot("40c_gold_sword_locked", shots)
	Data.S["cls"] = "infantry"
	Data.S["gold"] = 100
	if Data.shop_buy(gs):
		push_error("store sword bought without enough gold")
	Data.S["gold"] = 20000
	tr_cls = "infantry"
	v_treasury()
	await get_tree().create_timer(0.4).timeout
	await _shot("40d_gold_sword_buy", shots)
	_tr_gold_buy(gs)
	await get_tree().create_timer(0.3).timeout
	if String(Data.sword().get("id", "")) != gs or int(Data.S["gold"]) != 8000:
		push_error("store sword purchase failed")
	await _shot("40e_gold_sword_owned", shots)
	if shots:
		close_win()
		arm_cls = "infantry"
		draft_sword = gs
		v_arm_detail()
		await get_tree().create_timer(1.2).timeout
		await _shot("40f_gold_sword_stage", shots)
		close_win()
	for k in keep:
		Data.S[k] = keep[k]
	Look.clear_cache()
	render_all()
	_open_treasury()
	await get_tree().create_timer(0.2).timeout

## Frames of the Defeated and Victory windows' button motion (user://result_frames).
func _result_frames() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	_start_game()
	await get_tree().create_timer(0.5).timeout
	close_win()
	start_battle()
	await get_tree().create_timer(0.8).timeout
	battle.process_mode = Node.PROCESS_MODE_DISABLED  # keep the duel from ending mid-capture
	DirAccess.make_dir_recursive_absolute("user://result_frames")
	for kind in ["defeat", "victory", "victory_loot", "levelup"]:
		vic_spoils = false
		if kind == "levelup":
			Data.S["lvl"] = 12
			Data.S["loot"] = null
			result = {"win": true, "n": int(Data.S["stage"]), "gold": 40, "xp": 12, "lv": 1}
		elif kind == "defeat":
			result = {"win": false, "n": int(Data.S["stage"])}
		elif kind == "victory":
			Data.S["loot"] = null
			result = {"win": true, "n": int(Data.S["stage"]), "gold": 40, "xp": 12, "lv": 0}
		else:
			# the fullest page: three items, materials and a rune (Yahya's Dec 19 shot)
			Data.S["loot"] = [Data.mk_item("weapon", 1, 3, Data.S["cls"]), Data.mk_item("helm", 1, 1, Data.S["cls"]), Data.mk_item("armor", 1, 2, Data.S["cls"])]
			result = {"win": true, "n": int(Data.S["stage"]), "gold": 40, "xp": 12, "lv": 1, "mats": {"stone": 1}, "gem": "topaz:0"}
		close_win()
		v_result()
		for i in 48:
			await get_tree().create_timer(1.0 / 12.0).timeout
			get_viewport().get_texture().get_image().save_png("user://result_frames/%s_%02d.png" % [kind, i])
	get_tree().quit()

## Screenshots of the opening intro at a few moments (user://shots/intro_*.png).
func _intro_shots() -> void:
	var intro: Node = load("res://scripts/intro.gd").new()
	add_child(intro)
	intro.set_process(false)
	for sec in [1.0, 4.0, 6.3, 6.9, 8.0, 10.5, 11.2]:
		intro.seek(sec)
		await get_tree().process_frame
		await get_tree().process_frame
		await _shot("intro_%04.1f" % sec, true)
	get_tree().quit()

## Account creation pages (user://shots/create_*.png). godot --path . -- --create-shots [civ=egypt]
func _create_shots() -> void:
	draft_name = "Yahya"
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("civ="):
			draft_civ = String(a).substr(4)
	for st in [0, 1, 2, 3]:
		v_create(st)
		for _i in 4:
			await get_tree().process_frame
		await _shot("create_%d" % st, true)
	get_tree().quit()

## The first-duel tutorial, step by step (user://shots/tut_*.png). godot --path . -- --tutorial-shots
func _tutorial_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	start_battle()
	var tut: Node = null
	for c in get_children():
		if c.has_method("_go"):
			tut = c
	if tut == null:
		get_tree().quit(1)
		return
	# plays the lesson through like a player would, with a shot per step
	var pad: Node2D = battle.pad
	await get_tree().create_timer(2.5).timeout
	await _shot("tut_0", true)
	tut.call("_on_tap", _tap_ev())
	tut.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.2).timeout
	await _shot("tut_1", true)
	pad.set("vec", Vector2(1, 0))
	await get_tree().create_timer(1.2).timeout
	pad.set("vec", Vector2.ZERO)
	await _shot("tut_2", true)
	for i in 3:
		pad.call("press", "strike")
		await get_tree().create_timer(0.9).timeout
	await get_tree().create_timer(0.8).timeout
	await _shot("tut_3_intro", true)
	tut.call("_on_tap", _tap_ev())
	tut.call("_on_tap", _tap_ev())
	for i in 40:
		await get_tree().create_timer(0.25).timeout
		if String(tut.get("sub")) == "now":
			break
	await get_tree().create_timer(1.0).timeout
	await _shot("tut_3_now", true)
	pad.call("press", "guard")
	await get_tree().create_timer(2.5).timeout
	await _shot("tut_4", true)
	tut.call("_on_tap", _tap_ev())
	tut.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.2).timeout
	await _shot("tut_5", true)
	pad.call("press", "potion")
	await get_tree().create_timer(1.6).timeout
	await _shot("tut_6", true)
	print("TUT step=", tut.get("step") if is_instance_valid(tut) else "done", " tut=", Data.S.get("tut", false))
	get_tree().quit()

## The Smith lesson, played through (user://shots/smith_*.png). godot --path . -- --smith-shots
func _smith_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	Data.new_hero("Yahya", "knight")
	Data.S["tut"] = true
	Data.S["wins"] = 1
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_find_button"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("smith_0", true)
	_open_smith()
	await get_tree().create_timer(1.2).timeout
	await _shot("smith_1", true)
	var w: Button = st.call("_find", "weapon")
	if w != null:
		w.pressed.emit()
	await get_tree().create_timer(1.2).timeout
	await _shot("smith_2", true)
	var f: Button = st.call("_find", "forge")
	if f != null:
		f.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("smith_3", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("smith_5", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("SMITH step=", st.get("step") if is_instance_valid(st) else "done", " tut_smith=", Data.S.get("tut_smith", false), " plus=", Data.S["eq"]["weapon"]["plus"])
	get_tree().quit()

## The Shop lesson, played through (user://shots/shop_*.png). godot --path . -- --shop-shots
func _shop_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["potions"] = 1
	Data.S["inv"].append(Data.mk_item("armor", 1, 0, "knight"))
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_after_buy"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("shop_0", true)
	_open_shop()
	await get_tree().create_timer(1.2).timeout
	await _shot("shop_1", true)
	var b: Button = st.call("_find", "buy")
	if b != null:
		b.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("shop_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("shop_3", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("shop_4", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("SHOP step=", st.get("step") if is_instance_valid(st) else "done", " tut_shop=", Data.S.get("tut_shop", false), " potions=", Data.S["potions"])
	get_tree().quit()

## The Skills lesson, played through (user://shots/skills_*.png). godot --path . -- --skills-shots
func _skills_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["lvl"] = 3
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_find_ctrl"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("skills_0", true)
	v_skills()
	await get_tree().create_timer(1.6).timeout
	await _shot("skills_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("skills_2", true)
	var b: Button = st.call("_find", "learn")
	if b != null:
		b.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("skills_3", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("skills_4", true)
	var bk: Button = st.call("_find", "back")
	if bk != null:
		bk.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	print("SKILLS step=", st.get("step") if is_instance_valid(st) else "done", " tut_skills=", Data.S.get("tut_skills", false), " spent=", Meta.points_spent())
	get_tree().quit()

## The Gear lesson, played through (user://shots/bag_*.png). godot --path . -- --bag-shots
func _bag_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["inv"].append(Data.mk_item("armor", 1, 2, "knight"))
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_wearable"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("bag_0", true)
	_open_bag()
	await get_tree().create_timer(1.2).timeout
	await _shot("bag_1", true)
	var it: Button = st.call("_find", "item")
	if it != null:
		it.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("bag_2", true)
	var eb: Button = st.call("_find", "equip")
	if eb != null:
		eb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("bag_3", true)
	close_win()
	await get_tree().create_timer(1.2).timeout
	await _shot("bag_4", true)
	v_hero()
	await get_tree().create_timer(1.8).timeout
	await _shot("bag_5", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.0).timeout
	await _shot("bag_6", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("BAG step=", st.get("step") if is_instance_valid(st) else "done", " tut_bag=", Data.S.get("tut_bag", false), " eq_armor=", Data.S["eq"].get("armor") != null)
	get_tree().quit()

## The Armory lesson, played through (user://shots/armory_*.png). godot --path . -- --armory-shots
func _armory_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	draft_sword = String(Data.arm_list("knight")[0]["id"])
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_in_armory"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("armory_0", true)
	v_weapons()
	await get_tree().create_timer(1.6).timeout
	await _shot("armory_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("armory_2", true)
	var tb: Button = st.call("_find", "train")
	if tb != null:
		tb.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("armory_3", true)
	var ob: Control = st.call("_find", "other")
	if ob != null:
		cmdr_screen.pick["looks"] = String(ob.name).trim_prefix("Row_")
		cmdr_screen._again()
	await get_tree().create_timer(1.4).timeout
	await _shot("armory_4", true)
	cmdr_screen.closed.emit()
	await get_tree().create_timer(0.5).timeout
	print("ARMORY step=", st.get("step") if is_instance_valid(st) else "done", " tut_armory=", Data.S.get("tut_armory", false), " sig=", Data.sig_id(), " mastery=", Data.mastery(Data.sig_id()))
	get_tree().quit()

## The Arena victory page with made-up numbers (user://shots/arena_win_*.png).
## godot --path . -- --arena-win-shots
func _arena_win_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.no_save = true
	await get_tree().create_timer(1.8).timeout
	await _shot("arena_win_0_lobby_toast", true)
	var ms := {"secs": 83.4,
		"p": {"name": "Yahya", "cls": "knight", "dmg": 4820, "potions": 2, "crits": 7, "hits": 31, "hp": 912, "max": 2400,
			"uses": {"strike": 18, "heavy": 6, "guard": 9, "skill": 3, "slide": 4, "potion": 2, "jump": 2}},
		"e": {"name": "Saladin the Brave", "cls": "spears", "dmg": 1488, "potions": 1, "crits": 3, "hits": 19, "hp": 0, "max": 2650, "uses": {}}}
	if "reel" in OS.get_cmdline_user_args():
		# dev: the winning blow saved by the 3D Tools page's `wintest` plays behind the page
		var ri := 0
		while FileAccess.file_exists("user://reel_%02d.png" % ri):
			kill_reel.append(ImageTexture.create_from_image(Image.load_from_file("user://reel_%02d.png" % ri)))
			ri += 1
	_v_arena_win({"arena": true, "win": true, "gold": 340, "rank": 7, "name": "Saladin the Brave", "ms": ms, "arena_r": 7})
	await get_tree().create_timer(3.5 + kill_reel.size() / 7.0).timeout
	await _shot("arena_win_1", true)
	_arena_win_off()
	_v_arena_win({"arena": true, "win": false, "gold": 0, "rank": {"tier": "Silver II", "points": 1215, "delta": -18}, "name": "Foe", "ms": ms})
	await get_tree().create_timer(1.5).timeout
	await _shot("arena_win_2", true)
	get_tree().quit()

## The Arena and Competition pages against a local Arena server
## (CROWN96_ARENA_URL); shots arena_page_0..2 in user://shots.
func _arena_page_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.no_save = true
	await get_tree().create_timer(1.5).timeout
	v_arena()
	await get_tree().create_timer(2.5).timeout
	v_arena()
	await get_tree().create_timer(0.5).timeout
	await _shot("arena_page_0", true)
	v_competition(false)
	await get_tree().create_timer(2.0).timeout
	v_competition(false)
	await get_tree().create_timer(0.8).timeout
	await _shot("arena_page_1", true)
	if scroll != null:
		scroll.scroll_vertical = 400
	await get_tree().create_timer(0.5).timeout
	await _shot("arena_page_2", true)
	get_tree().quit()

## Two copies of the game play a ranked online duel against a local Arena
## server (server/README.md, "Test on one PC"): each copy makes a hero, finds a
## match and lets the bot fight. Prints ARENA_DUEL lines; --shots-dir style
## pictures go to user://shots/duel_*.png when a screen is available.
## CROWN96_ARENA_URL=ws://127.0.0.1:8096 CROWN96_ARENA_UID=<id> godot --path . -- --arena-duel <name> <class>
## Dev: `-- --arena-duel <name> <class> team=2` on two copies with a local server: both
## look for a team room, the computer plays each copy's commander, the result is printed.
func _team_net_test(nm: String, n: int) -> void:
	await get_tree().create_timer(0.5).timeout
	_team_pick(n)
	await get_tree().create_timer(0.8).timeout
	await _shot("team_%s_search" % nm, true)
	var w := 0
	while not Online.in_team and w < 400:
		await get_tree().create_timer(0.1).timeout
		w += 1
	var room: Dictionary = Online.team_room
	print("TEAMNET %s room=%s n=%s you=%s host=%s bots=%d" % [nm, Online.in_team, str(room.get("n")), str(room.get("you")), str(room.get("host")),
		(room.get("slots", []) as Array).filter(func(x): return bool(x.get("bot", false))).size()])
	if not Online.in_team or b3d == null:
		get_tree().quit(1)
		return
	await get_tree().create_timer(4.0).timeout
	print("TEAMNET %s go=%s hero=%s mates=%d rivals=%d own=%s" % [nm, b3d.t_go, b3d.char_id, b3d.mates.size(), b3d.rivals.size(),
		str(b3d.t_by.map(func(f): return 1 if b3d._t_own(f) else 0))])
	b3d.net_auto = true
	var shot := false
	var told := 0.0
	while b3d != null and is_instance_valid(b3d) and b3d.over == "" and w < 200000:
		await get_tree().process_frame
		w += 1
		if b3d != null and is_instance_valid(b3d):
			if not shot and b3d.hits >= 4:
				shot = true
				await _shot("team_%s_fight" % nm, true)
			if b3d.fight_t - told > 10.0:
				told = b3d.fight_t
				print("TEAMNET %s t=%.0f clock=%.0f hp=%s down=%s" % [nm, b3d.fight_t, b3d.team_clock,
					str(b3d.t_by.map(func(f): return int(f.hp))), str(b3d.t_down.keys())])
	if b3d != null and is_instance_valid(b3d):
		print("TEAMNET %s over=%s end=%s hp=%s hits=%d" % [nm, b3d.over, str(Online.team_last), str(b3d.t_by.map(func(f): return int(f.hp))), b3d.hits])
		await _shot("team_%s_end" % nm, true)
	get_tree().quit()

func _arena_duel_test() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--arena-duel")
	var nm := args[i + 1] if args.size() > i + 1 else "Tester"
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = args[i + 2] if args.size() > i + 2 else "knight"
	draft_name = nm
	draft_look = {}
	_start_game()
	for f in LESSON_FLAGS + ["tut"]:
		Data.S[f] = true
	Data.S["best"] = maxi(int(Data.S["best"]), 10)
	for a in args:   # "cmdr=foe_osman": this copy plays as that commander
		if a.begins_with("cmdr="):
			Data.S["cmdr"] = a.trim_prefix("cmdr=")
	Look.clear_cache()
	close_win()
	v_arena()
	var w := 0
	while Online.status != "online" and w < 200:
		await get_tree().create_timer(0.1).timeout
		w += 1
	print("ARENA_DUEL %s status=%s rank=%s err=%s url=%s" % [nm, Online.status, Online.tier_name(), Online.last_err, Online._url])
	if Online.status != "online":
		get_tree().quit(1)
		return
	for a in args:   # "team=2": a team room instead of a duel
		if a.begins_with("team="):
			await _team_net_test(nm, int(a.trim_prefix("team=")))
			return
	await get_tree().create_timer(0.5).timeout
	await _shot("duel_%s_0a" % nm, true)
	_arena_find()
	await get_tree().create_timer(0.4).timeout
	await _shot("duel_%s_0b" % nm, true)
	w = 0
	while not Online.in_match and w < 300:
		await get_tree().create_timer(0.1).timeout
		w += 1
	print("ARENA_DUEL %s matched=%s vs %s host=%s" % [nm, Online.in_match, String((Online.cur_match.get("opp", {}) as Dictionary).get("name", "")), Online.cur_match.get("host", false)])
	if not Online.in_match:
		get_tree().quit(1)
		return
	if _b3d_on():
		await _arena_duel_test3d(nm)
		return
	Engine.time_scale = 2.0
	battle.ts_base = 2.0
	await get_tree().create_timer(4.0).timeout
	print("ARENA_DUEL %s go=%s e.x=%.1f" % [nm, battle.net_go, float(battle.e.get("x", 0))])
	await _shot("duel_%s_1" % nm, true)
	battle.autopilot = true
	var shot2 := false
	w = 0
	while panel != "result" and w < 20000:
		await get_tree().process_frame
		if not shot2 and battle.round_no >= 2:
			shot2 = true
			await _shot("duel_%s_2" % nm, true)
		w += 1
	print("ARENA_DUEL %s done win=%s rounds=%d-%d rank=%s reason=%s e.x=%.1f" % [nm, result.get("win"), battle.wins_p, battle.wins_e, str(result.get("rank")), String(result.get("reason", "")), float(battle.e.get("x", 0))])
	await get_tree().create_timer(1.0).timeout
	await _shot("duel_%s_3" % nm, true)
	get_tree().quit()

## The Arena lesson, played through (user://shots/arena_*.png). godot --path . -- --arena-shots
func _arena_shots() -> void:
	# needs a local Arena server (CROWN96_ARENA_URL, see server/README.md)
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["best"] = Meta.ARENA_UNLOCK
	render_all()
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_find_ctrl") and c.get_script().resource_path.ends_with("arena_tutorial.gd"):
			st = c
	if st == null:
		print("ARENA no lesson")
		get_tree().quit(1)
		return
	await _shot("arena_0", true)
	v_arena()
	var w := 0
	while int(st.get("step")) != 1 and w < 100:
		await get_tree().create_timer(0.1).timeout
		w += 1
	await get_tree().create_timer(2.4).timeout
	await _shot("arena_1", true)
	for k in [2, 3, 4]:
		st.call("_on_tap", _tap_ev())
		st.call("_on_tap", _tap_ev())
		await get_tree().create_timer(2.4).timeout
		await _shot("arena_%d" % k, true)
	print("ARENA step=", st.get("step") if is_instance_valid(st) else "done", " seen=", Data.S.get("tut_arena_online", false))
	get_tree().quit()

## The landscape battle HUD: a road duel mid-fight and the Arena VS intro
## (user://shots/hud_*.png). godot --path . -- --hud-shots
func _hud_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	Data.S["tut_arena"] = true
	if not Data.S.has("sk"):
		Data.S["sk"] = {}
	Data.S["sk"]["m:jump"] = 1
	await get_tree().create_timer(1.0).timeout
	close_win()
	start_battle()
	await get_tree().create_timer(1.5).timeout
	battle.p["hp"] = int(battle.p["max"] * 0.6)
	battle._float(battle.e, "128", Color("#fff1cf"), false)
	battle._float(battle.e, "254!", Color("#f2b03a"), true)
	battle._float(battle.p, "Blocked", Color("#f2b03a"), false)
	render_all()
	await get_tree().create_timer(0.4).timeout
	await _shot("hud_1_battle", true)
	battle.over = true
	close_win()
	Data.S["best"] = maxi(int(Data.S["best"]), 10)
	_arena_test_match()
	await get_tree().create_timer(1.0).timeout
	await _shot("hud_2_gate", true)
	await get_tree().create_timer(2.4).timeout
	await _shot("hud_3_vs", true)
	await get_tree().create_timer(3.0).timeout
	await _shot("hud_4_round", true)
	await get_tree().create_timer(2.5).timeout
	await _shot("hud_5_arena_fight", true)
	get_tree().quit()

## The World Map lesson, played through (user://shots/map_*.png). godot --path . -- --map-shots
func _map_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.has_method("_map"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("map_0", true)
	v_map()
	await get_tree().create_timer(1.6).timeout
	await _shot("map_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.6).timeout
	await _shot("map_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.6).timeout
	await _shot("map_3", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("MAP step=", st.get("step") if is_instance_valid(st) else "done", " tut_map=", Data.S.get("tut_map", false))
	get_tree().quit()

## Map story scenes (scripts/story_scene.gd), shots user://shots/story_<stage>_<n>.png.
## godot --path . -- --story-shots [1,5,30] [win]
func _story_shots(args: PackedStringArray) -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(1.5).timeout
	for c in get_children():
		if c.has_method("_go"):
			c.queue_free()   # no lessons over the scenes
	var stages := [1, 5, 22, 30]
	var i := args.find("--story-shots")
	if i >= 0 and i + 1 < args.size() and args[i + 1].is_valid_int() or (i + 1 < args.size() and "," in args[i + 1]):
		stages = []
		for x in args[i + 1].split(","):
			stages.append(int(x))
	var parts := ["lines", "win"] if "win" in args else ["lines"]
	for st in stages:
		for pt in parts:
			if not StoryData.has(st, pt):
				continue
			Data.S["stage"] = st
			Data.S["foe"] = Data.mk_foe(st)
			StoryScene.apply_foe(Data.S["foe"])
			var scn := StoryScene.make(self, st, pt)
			add_child(scn)
			await get_tree().create_timer(3.4 if (st - 1) % 30 == 0 and pt == "lines" else 1.0).timeout
			var k := 0
			while is_instance_valid(scn) and not scn.ending:
				await get_tree().create_timer(2.6).timeout
				await _shot("story_%d%s_%d" % [st, "w" if pt == "win" else "", k], true)
				k += 1
				scn.call("_on_tap", _tap_ev())
				await get_tree().process_frame
				if is_instance_valid(scn) and scn.text_lbl.visible_ratio < 1.0:
					scn.call("_on_tap", _tap_ev())
				if k > 12:
					break
			await get_tree().create_timer(0.6).timeout
	print("STORY seen=", Data.S.get("story_seen", []))
	get_tree().quit()

## The Daily lesson, played through (user://shots/daily_*.png). godot --path . -- --daily-shots
func _daily_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st: Node = null
	for c in get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("daily_tutorial.gd"):
			st = c
	if st == null:
		get_tree().quit(1)
		return
	await _shot("daily_0", true)
	v_quests()
	await get_tree().create_timer(1.6).timeout
	await _shot("daily_1", true)
	var cb: Button = st.call("_find", "claim")
	if cb != null:
		cb.pressed.emit()
	else:
		st.call("_on_tap", _tap_ev())
		st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.6).timeout
	await _shot("daily_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("daily_3", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("DAILY step=", st.get("step") if is_instance_valid(st) else "done", " tut_daily=", Data.S.get("tut_daily", false), " login_ready=", Meta.login_ready())
	get_tree().quit()

## Finds the running lesson made from scripts/<file>.gd.
func _lesson_node(file: String) -> Node:
	for c in get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with(file + ".gd"):
			return c
	return null

## The Event lesson, played through (user://shots/event_*.png). godot --path . -- --event-shots
func _event_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("event_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("event_0", true)
	v_quests()
	await get_tree().create_timer(1.6).timeout
	await _shot("event_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.6).timeout
	await _shot("event_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.2).timeout
	await _shot("event_3", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("EVENT step=", st.get("step") if is_instance_valid(st) else "done", " tut_event=", Data.S.get("tut_event", false), " event=", not Meta.event().is_empty())
	get_tree().quit()

## The Chat lesson, played through (user://shots/chat_*.png). godot --path . -- --chat-shots
func _chat_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("chat_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("chat_0", true)
	v_chat()
	await get_tree().create_timer(1.6).timeout
	await _shot("chat_1", true)
	var ab: Button = st.call("_find", "agree")
	if ab != null:
		ab.pressed.emit()
	await get_tree().create_timer(1.8).timeout
	await _shot("chat_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.8).timeout
	await _shot("chat_3", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.0).timeout
	await _shot("chat_4", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("CHAT step=", st.get("step") if is_instance_valid(st) else "done", " tut_chat=", Data.S.get("tut_chat", false))
	get_tree().quit()

## The Style lesson, played through (user://shots/style_*.png). godot --path . -- --style-shots
func _style_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("style_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("style_0", true)
	v_wardrobe()
	await get_tree().create_timer(1.6).timeout
	await _shot("style_1", true)
	var tb: Button = st.call("_find", "try")
	if tb != null:
		tb.pressed.emit()
	else:
		st.call("_on_tap", _tap_ev())
		st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(2.0).timeout
	await _shot("style_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("style_3", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("STYLE step=", st.get("step") if is_instance_valid(st) else "done", " tut_style=", Data.S.get("tut_style", false), " look=", Look.get_look().get("hairc", ""))
	get_tree().quit()

## How to play > Replay lessons, played through (user://shots/replay_*.png). godot --path . -- --replay-shots
func _replay_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	Data.S["wins"] = 6
	for f in LESSON_FLAGS:
		Data.S[f] = true
	await get_tree().create_timer(1.5).timeout
	v_hero()
	v_help()
	await get_tree().create_timer(1.0).timeout
	await _shot("replay_0", true)
	var rb: Button = null
	for c in overlay.find_children("*", "Button", true, false):
		if (c as Button).text.to_upper() == "REPLAY LESSONS":
			rb = c
	if rb == null:
		print("REPLAY no button")
		get_tree().quit(1)
		return
	rb.pressed.emit()
	await get_tree().create_timer(5.5).timeout
	await _shot("replay_1", true)
	var st := _lesson_node("smith_tutorial")
	print("REPLAY smith_lesson=", st != null, " step=", st.get("step") if st != null else -1, " tut_smith=", Data.S.get("tut_smith", false))
	get_tree().quit()

## The Moves lesson, played through (user://shots/mvl_*.png). godot --path . -- --moves-lesson-shots
func _moves_lesson_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["lvl"] = 4
	Data.S["tut"] = true
	Data.S["tut_skills"] = true
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("moves_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("mvl_0", true)
	v_skills()
	await get_tree().create_timer(1.6).timeout
	await _shot("mvl_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.6).timeout
	await _shot("mvl_2", true)
	var lb: Button = st.call("_find", "learn")
	if lb != null:
		lb.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("mvl_3", true)
	var eb: Button = st.call("_find", "equip")
	if eb != null:
		eb.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("mvl_4", true)
	var bk: Button = st.call("_find", "back")
	if bk != null:
		bk.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	print("MOVES step=", st.get("step") if is_instance_valid(st) else "done", " tut_moves=", Data.S.get("tut_moves", false), " eq=", Moves.equipped())
	get_tree().quit()

## The Repair lesson, played through (user://shots/repair_*.png). Needs weapon wear (Data.dur).
## godot --path . -- --repair-shots
func _repair_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	var w = Data.S["eq"].get("weapon")
	if w is Dictionary:
		w["dur"] = 40
	Data.S["mats"] = {"stone": 9, "wood": 9, "iron": 9, "silver": 9}
	Data.S["gold"] = 500
	Data.S["inv"].append(Data.mk_item("armor", 1, 0, "knight"))
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("repair_tutorial")
	if st == null:
		print("REPAIR no lesson (no weapon wear in this build)")
		get_tree().quit(1)
		return
	await _shot("repair_0", true)
	call("_open_smith")
	await get_tree().create_timer(1.4).timeout
	await _shot("repair_1", true)
	var tb: Button = st.call("_find", "tab_repair")
	if tb != null:
		tb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("repair_2", true)
	var rb: Button = st.call("_find", "repair")
	if rb != null:
		rb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("repair_3", true)
	var sb: Button = st.call("_find", "tab_smelt")
	if sb != null:
		sb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("repair_4", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.2).timeout
	await _shot("repair_5", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("REPAIR step=", st.get("step") if is_instance_valid(st) else "done", " tut_repair=", Data.S.get("tut_repair", false), " dur=", (w as Dictionary).get("dur", -1) if w is Dictionary else -1)
	get_tree().quit()

## The Victory poses lesson, played through (user://shots/psl_*.png). Needs victory poses
## (main.v_poses). godot --path . -- --poses-lesson-shots
func _poses_lesson_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["lvl"] = 5
	Data.S["tut"] = true
	Data.S["emotes"] = ["shrug"]
	Data.S["emote"] = "shrug"
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("poses_tutorial")
	if st == null:
		print("POSES no lesson (no victory poses in this build)")
		get_tree().quit(1)
		return
	await _shot("psl_0", true)
	v_hero()
	await get_tree().create_timer(1.4).timeout
	await _shot("psl_1", true)
	var pb: Button = st.call("_find", "poses")
	if pb != null:
		pb.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	await _shot("psl_2", true)
	for i in 3:
		st.call("_on_tap", _tap_ev())
		st.call("_on_tap", _tap_ev())
		await get_tree().create_timer(1.4).timeout
		await _shot("psl_%d" % (i + 3), true)
	var cb: Button = st.call("_find", "close")
	if cb != null:
		cb.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	print("POSES step=", st.get("step") if is_instance_valid(st) else "done", " tut_poses=", Data.S.get("tut_poses", false))
	get_tree().quit()

## The Gems lesson, played through (user://shots/gml_*.png). godot --path . -- --gems-lesson-shots
func _gems_lesson_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	Data.S["gold"] = 800
	Data.add_gem("ruby:0", 4)
	Data.add_gem("sapphire:0", 1)
	var it := Data.mk_item("armor", 1, 2, "knight")
	Data.S["inv"].append(it)
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("gems_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("gml_0", true)
	call("_open_smith")
	await get_tree().create_timer(1.4).timeout
	await _shot("gml_1", true)
	var cb: Button = st.call("_find", "item")
	if cb != null:
		cb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("gml_2", true)
	var gb: Button = st.call("_find", "gem")
	if gb != null:
		gb.pressed.emit()
	await get_tree().create_timer(1.4).timeout
	await _shot("gml_3", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("gml_4", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("GEMS step=", st.get("step") if is_instance_valid(st) else "done", " tut_gems=", Data.S.get("tut_gems", false), " sock=", it.get("sock"))
	get_tree().quit()

## The second class lesson (or, with "rebirth", the Rebirth lesson), played through
## (user://shots/rsl_*.png). godot --path . -- --rise-lesson-shots [rebirth]
func _rise_lesson_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	var reb := "rebirth" in OS.get_cmdline_user_args()
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	Data.S["lvl"] = 30
	if reb:
		Data.S["cls2"] = "infantry"
		Data.S["best"] = Data.REBIRTH_STAGE
		Data.S["stage"] = Data.REBIRTH_STAGE
	await get_tree().create_timer(2.0).timeout
	var st := _lesson_node("rise_tutorial")
	if st == null:
		get_tree().quit(1)
		return
	await _shot("rsl_0", true)
	v_hero()
	await get_tree().create_timer(1.4).timeout
	await _shot("rsl_1", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("rsl_2", true)
	st.call("_on_tap", _tap_ev())
	st.call("_on_tap", _tap_ev())
	await get_tree().create_timer(1.4).timeout
	await _shot("rsl_3", true)
	close_win()
	await get_tree().create_timer(0.5).timeout
	print("RISE mode=", st.get("mode") if is_instance_valid(st) else "-", " step=", st.get("step") if is_instance_valid(st) else "done",
		" tut_second=", Data.S.get("tut_second", false), " tut_rebirth=", Data.S.get("tut_rebirth", false), " cls2=", Data.S.get("cls2", ""), " stage=", Data.S["stage"])
	get_tree().quit()

func _tap_ev() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev

func _shot(name: String, shots: bool) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not shots:
		return
	var im := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://shots")
	im.save_png("user://shots/%s.png" % name)
	print("SHOT ", ProjectSettings.globalize_path("user://shots/%s.png" % name))

## Where banners land: lobby, an open window, the full-screen map. -- --toast-shots
func _toast_shots() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	await get_tree().create_timer(0.5).timeout
	close_win()
	await get_tree().create_timer(0.5).timeout
	toast("Welcome! Pick a menu on the right, or tap BATTLE.")
	await get_tree().create_timer(0.6).timeout
	await _shot("toast_1_lobby", true)
	v_quests()
	await get_tree().create_timer(0.6).timeout
	await _shot("toast_2_window", true)
	v_map()
	await get_tree().create_timer(0.8).timeout
	await _shot("toast_3_map", true)
	get_tree().quit()

## Tavern check: a test hero with keys, the lobby, the Tavern page, one free open
## and one key open, then a narrow screen slide. godot --path . -- --tavern [shot]
## Dev check of the Competition prizes and rank-tier rewards:
## `-- --arena-prizes [shot]` prints what one 1st-place prize and every tier reward
## give (shot: lobby pictures wearing the prize frames, user://shots/arena_frame_*).
func _arena_prize_test() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().create_timer(0.3).timeout
	var ok := true
	var g0 := int(Data.S["gold"])
	var gem0 := Store.gems()
	var k0 := Tavern.keys("legend")
	_arena_claimed({"ok": true, "bracket": "first", "place": 1})
	print("PRIZE first: gold +%d gems +%d legend keys +%d frame %s" % [int(Data.S["gold"]) - g0, Store.gems() - gem0, Tavern.keys("legend") - k0, Online.frame_now()])
	ok = ok and int(Data.S["gold"]) - g0 == 15000 and Store.gems() - gem0 == 300 and Tavern.keys("legend") - k0 == 1 and Online.frame_now() == "gold"
	print("PROFILE frame worn: %s (hole %.3f)" % [String(Social.me()["frame"]), Social.frame_hole("arena_gold")])
	ok = ok and String(Social.me()["frame"]) == "arena_gold"
	# the 6 days run out: back to the frame worn before
	Data.S["arena_frame"]["until"] = 0
	print("PROFILE after 6 days: %s" % String(Social.me()["frame"]))
	ok = ok and String(Social.me()["frame"]) == "wood"
	for k in Online.REWARDS:
		print("PRIZE %s: %s" % [k, Online.reward_text(Online.REWARDS[k])])
	gem0 = Store.gems()
	Online.rank = {"tier_idx": 5}
	Online._check_tiers()
	Online._check_tiers()   # second call must give nothing
	print("TIERS gems +%d paid %d frames %s" % [Store.gems() - gem0, int(Data.S.get("arena_tier_paid", 0)), str(Data.S.get("arena_frames", []))])
	ok = ok and Store.gems() - gem0 == 1050 and int(Data.S["arena_tier_paid"]) == 5
	print("ARENA PRIZES OK" if ok else "ARENA PRIZES FAILED")
	if "shot" in OS.get_cmdline_user_args():
		# lobby profile card wearing the Crown frame, then the gold one
		close_win()
		render_all()
		await get_tree().create_timer(1.0).timeout
		await _shot("arena_frame_crown", true)
		Online.grant_reward({"frame": "gold"})
		render_all()
		await get_tree().create_timer(0.5).timeout
		await _shot("arena_frame_gold", true)
	get_tree().quit(0 if ok else 1)

func _tavern_test(shots: bool) -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	await get_tree().create_timer(0.5).timeout
	close_win()
	for k in ["wood", "silver", "gold", "legend"]:
		Tavern.add_key(k, 2)
	render_lobby()
	await get_tree().create_timer(0.6).timeout
	await _shot("tavern_0_lobby", shots)
	v_tavern()
	await get_tree().create_timer(0.8).timeout
	await _shot("tavern_1_page", shots)
	var ok := true
	for c in Tavern.CHESTS:
		var id := String(c["id"])
		var got := Tavern.open(id)
		print("TAVERN free ", id, " ", got)
		ok = ok and not got.is_empty()
		ok = ok and Tavern.open(id).is_empty() == (id != "wood" or true)
	tavern_screen.refresh()
	tavern_screen._open("gold", true)
	await get_tree().create_timer(1.6).timeout
	await _shot("tavern_2_rewards", shots)
	print("TAVERN keys gold ", Tavern.keys("gold"), " free_in wood ", Tavern.free_in("wood"), " legend ", Tavern.fmt_time(Tavern.free_in("legend")))
	ok = ok and Tavern.keys("gold") == 1 and Tavern.free_in("wood") > 0 and Tavern.free_in("legend") > 5 * 86400
	print("TAVERN map keys ", Tavern.keys_from_map(true), " arena ", Tavern.keys_from_arena())
	print("TAVERN ", "OK" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

## The Rig Editor's Buttons page "Try in the game": opens the saved hero's
## lobby (and the Settings window) with the new buttons. Without a hero it makes
## a test hero "Tester" with the lessons switched off. -- --ui-try [settings] [shot]
## Dev: -- --b3d-entry [stage=12] : a hero's lobby, Battle pressed, the 3D arena opens, EXIT, lobby again.
func _b3d_entry_test() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	await get_tree().create_timer(0.5).timeout
	close_win()
	await get_tree().create_timer(0.6).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	# two moves on the battle buttons, as a player with a starred commander has
	Data.S["cls"] = "infantry"
	_test_open_moves()
	Moves._store(["crescent_tide", "heaven_splitter"] if "moves2" in OS.get_cmdline_user_args() else ["rising_fang", "riptide_spin"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("stage="):
			Data.S["stage"] = int(a.trim_prefix("stage="))
			Data.S["foe"] = Data.mk_foe(int(Data.S["stage"]))
			StoryScene.apply_foe(Data.S["foe"])
			_story_on = true      # straight to the fight
	start_battle()
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_arena.png")
	print("B3D ENTRY open=", b3d != null, " foe=", b3d.foe_id, " label=", b3d.foe_label, " pair=", _b3d_pair(), " view=", view, " linked=", b3d.linked, " foe_hp_k=", snappedf(b3d.foe_hp_k, 0.01), " foe_pow=", snappedf(b3d.foe_pow, 0.01), " potions=", b3d.potions)
	print("B3D ENTRY moves=", b3d.moves.map(func(m): return "%s fx=%s cost=%d x%d*%.2f" % [m["id"], m["fx"], int(m["cost"]), int(m["hits"]), float(m["mult"])]))
	# an equipped move: enough energy, next to the foe, and its hits land
	if b3d.moves.size() > 0:
		b3d.ai_off = true
		for a in b3d.arrows:
			a["node"].queue_free()
		b3d.arrows.clear()
		await get_tree().create_timer(1.0).timeout
		b3d.hero.energy = 100.0
		var fh: float = b3d.foe.hp
		b3d.foe.holder.position = b3d.hero.holder.position + b3d.hero.forward() * 2.6
		b3d.act("m0")
		await get_tree().create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_move.png")
		await get_tree().create_timer(3.0).timeout
		print("B3D ENTRY move0 foe lost=", snappedf(fh - b3d.foe.hp, 0.1), " energy=", b3d.hero.energy)
		if b3d.moves.size() > 1:
			b3d.hero.energy = 100.0
			fh = b3d.foe.hp
			b3d.foe.holder.position = b3d.hero.holder.position + b3d.hero.forward() * 2.6
			b3d.act("m1")
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_move2.png")
			await get_tree().create_timer(3.0).timeout
			print("B3D ENTRY move1 foe lost=", snappedf(fh - b3d.foe.hp, 0.1), " energy=", b3d.hero.energy)

	# the potion: hurt the hero, drink, one flask less in the save
	b3d.ai_off = true
	b3d.hero.hp = 60.0
	b3d.drink()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_potion.png")
	print("B3D ENTRY potion hp=", b3d.hero.hp, " left=", b3d.potions, " save=", Data.S["potions"])
	# a win: the stage moves on, gold and XP arrive, the victory page opens over the lobby
	var g0 := int(Data.S["gold"])
	var s0 := int(Data.S["stage"])
	b3d.foe.take(9999.0, b3d.hero)
	await get_tree().create_timer(5.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_victory.png")
	print("B3D ENTRY won closed=", b3d == null, " panel=", panel, " stage=", s0, "->", Data.S["stage"], " gold+=", int(Data.S["gold"]) - g0, " result=", result.get("win"), " loot=", Data.S["loot"] != null)
	# a defeat on the next stage: the defeat page, the stage stays
	Data.S["loot"] = null
	_arena_win_off()
	start_battle()
	await get_tree().create_timer(2.0).timeout
	var s1 := int(Data.S["stage"])
	b3d.ai_off = true
	b3d.hero.take(9999.0, b3d.foe)
	await get_tree().create_timer(5.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_entry_defeat.png")
	print("B3D ENTRY lost closed=", b3d == null, " panel=", panel, " stage=", s1, "->", Data.S["stage"], " result=", result.get("win"))
	get_tree().quit()

## Dev: -- --c3d-shots [cmdr=foe_saladin] : the 3D commander on the lobby, the Skills
## page and beside the skill tree (user://shots/c3d_<cmdr>_*.png).
func _c3d_shots() -> void:
	var who := "foe_saladin"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cmdr="):
			who = a.get_slice("=", 1)
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	Data.S["cmdr"] = who
	if RigTweaks.T.has(who) and RigTweaks.T[who].has("_game"):
		Data.S["civ"] = String(RigTweaks.T[who]["_game"].get("civ", Data.S.get("civ", "arabia")))
	await get_tree().create_timer(0.5).timeout
	close_win()
	render_lobby()
	await get_tree().create_timer(1.2).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/c3d_%s_lobby.png" % who)
	print("C3D lobby 3d=", lobby_stage != null and String(lobby_stage.id3d))
	# "turns": his standing moves take turns on the page (a short turn for the test)
	if "turns" in OS.get_cmdline_user_args() and lobby_stage != null:
		lobby_stage.turn_every = 2.0
		print("C3D stands=", lobby_stage.stands)
		for i in lobby_stage.stands.size():
			await get_tree().create_timer(2.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://shots/c3d_%s_turn%d.png" % [who, i])
			print("C3D turn ", i, " now=", lobby_stage.stands[lobby_stage.stand_i])
	v_commanders()
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/c3d_%s_skills.png" % who)
	if is_instance_valid(cmdr_screen):
		cmdr_screen._talents(cmdr_screen.sel)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://shots/c3d_%s_tree.png" % who)
	get_tree().quit()

## Dev: the Weekend Event page against a local arena server, one boss fight, the page
## again (godot -- --event-test, with CROWN96_ARENA_URL and CROWN96_ARENA_UID set).
func _event_test() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Yahya"
	draft_look = {}
	_start_game()
	Data.no_save = true
	Data.S["tut"] = true
	for k in LESSON_FLAGS:
		Data.S[k] = true
	await get_tree().create_timer(0.8).timeout
	close_win()
	v_events()
	await get_tree().create_timer(4.0).timeout
	v_events()
	await get_tree().create_timer(0.6).timeout
	await _shot("event_page_0", true)
	if String(Online.event.get("kind", "")) == "civ":
		Data.S["civ"] = "arabia"
		_civ_fight()
		await get_tree().create_timer(3.0).timeout
		if b3d == null:
			print("EVENT TEST no civ battle")
			get_tree().quit()
			return
		var lab: String = "%s (%s)" % [b3d.foe_label, b3d.foe_id]
		b3d.foe.hp = 1.0
		b3d.hero.holder.position = Vector3(0, 0, 1.6)
		b3d.foe.holder.position = Vector3(0, 0, -1.6)
		b3d.ai_off = true
		for i in 3:
			b3d.act("strike")
			await get_tree().create_timer(0.9).timeout
		await get_tree().create_timer(9.0).timeout
		v_events()
		await get_tree().create_timer(0.6).timeout
		await _shot("event_civ_page", true)
		print("EVENT TEST civ foe=%s b3d_open=%s me=%s first=%s" % [lab, str(b3d != null), str(Online.event.get("me", {})), str((Online.event.get("civs", [{}]) as Array)[0])])
		get_tree().quit()
		return
	_boss_fight()
	await get_tree().create_timer(3.0).timeout
	if b3d == null:
		print("EVENT TEST no fight")
		get_tree().quit()
		return
	b3d.hero.holder.position = Vector3(0, 0, 1.6)
	b3d.foe.holder.position = Vector3(0, 0, -1.6)
	b3d.ai_off = true
	for i in 5:
		b3d.act("strike")
		await get_tree().create_timer(0.9).timeout
	await _shot("event_fight", true)
	var sc: int = b3d.boss_score()
	b3d.boss_clock = 0.3
	await get_tree().create_timer(5.0).timeout
	await _shot("event_page_1", true)
	var ev: Dictionary = Online.event
	print("EVENT TEST score=%d b3d_open=%s panel=%s me=%s boss=%s" % [sc, str(b3d != null), panel, str(ev.get("me", {})), str(ev.get("boss", {}))])
	get_tree().quit()

func _ui_try(args: PackedStringArray) -> void:
	await get_tree().create_timer(0.3).timeout
	if Data.S == null:
		Data.wipe()
		pick_cls = "knight"
		draft_name = "Tester"
		draft_look = {}
		_start_game()
		Data.S["tut"] = true
		for k in LESSON_FLAGS:
			Data.S[k] = true
		await get_tree().create_timer(0.5).timeout
		close_win()
	else:
		_continue()
	await get_tree().create_timer(0.6).timeout
	for a in args:
		if String(a).begins_with("lvl="):
			Data.S["lvl"] = int(String(a).substr(4))
		# the Commander page with one commander picked: page=v_commanders cmdr_demo=foe_saladin:info
		if String(a).begins_with("cmdr_demo="):
			Cmdrs.add_shards(String(a).substr(10).get_slice(":", 0), 64)
			Cmdrs.add_shards("foe_osman", 4)
			render_all()
		# a pretend running event, for the lobby banner picture: -- --ui-try best=5 weekend_demo shot
		if String(a) == "weekend_demo":
			Online.event = {"kind": "boss", "active": true, "starts_at": (Time.get_unix_time_from_system() - 82800.0) * 1000.0, "ends_at": (Time.get_unix_time_from_system() + 90000.0) * 1000.0, "me": {"tries": 3, "of": 3}}
			render_all()
		# pretend medals, for the profile picture: -- --ui-try best=5 medals_demo page=v_hero shot
		if String(a) == "medals_demo":
			Data.S["medals"] = {"boss_1": 1, "boss_3": 2, "civ_2": 1}
			Data.S["boss_best"] = 6840
			Data.S["arena_seen"] = {"w": 23, "tier": "Gold II", "tier_idx": 2}
		# the Weekend Event page without a server: -- --ui-try best=5 events_demo=boss|civ|off|prize page=v_events shot
		if String(a).begins_with("events_demo="):
			events_demo = true
			var tn := Time.get_unix_time_from_system()
			var which := String(a).substr(12)
			var names := ["Khalid", "Sakura", "Leonidas", "Mehmed", "Yi", "Isabella", "Wei", "Basil", "Zara"]
			var civs := ["arabia", "japan", "sparta", "ottomans", "korea", "spain", "china", "byzantium", "arabia"]
			var top := []
			for i in 9:
				top.append({"place": i + 1, "name": names[i], "civ": civs[i], "dmg": 9400 - i * 870, "me": i == 3})
			Online.event = {"kind": "boss", "active": true, "ends_at": (tn + 90000.0) * 1000.0,
				"boss": {"hp": 12640, "max": 20000, "players": 57}, "me": {"tries": 2, "of": 3, "dmg": 6790, "place": 4}, "top": top}
			if which == "civ":
				var rows := []
				var pts := [840, 790, 610, 560, 430, 380, 220, 140, 90, 60]
				var order := ["sparta", "arabia", "japan", "ottomans", "china", "spain", "korea", "byzantium", "egypt", "scotland"]
				for i in 10:
					rows.append({"place": i + 1, "id": order[i], "pts": pts[i]})
				Online.event = {"kind": "civ", "active": true, "ends_at": (tn + 90000.0) * 1000.0, "score": {"win": 10, "loss": 2},
					"civs": rows, "me": {"tries": 3, "of": 5, "pts": 42, "civ": "arabia"}}
			elif which == "off":
				Online.event = {"kind": "boss", "active": false, "starts_at": (tn + 351900.0) * 1000.0, "boss": {"hp": 20000, "max": 20000}}
			elif which == "prize":
				Online.event["prize"] = {"id": 1, "bracket": "top"}
		# no event running, for the chained cards: -- --ui-try best=5 event_off_demo page=v_modes shot
		if String(a) == "event_off_demo":
			Online.event = {"kind": "boss", "active": false, "starts_at": (Time.get_unix_time_from_system() + 51900.0) * 1000.0}
		# stages cleared, to open the Arena and Weekend buttons: -- --ui-try best=40 shot
		if String(a).begins_with("best="):
			Data.S["best"] = int(String(a).substr(5))
			render_all()
	if "off" in args:
		# test the switches turned off (-- --ui-try settings off shot)
		Data.sound_on = false
		Data.vib_on = false
		Data.stats_on = false
	for a3 in args:
		if String(a3).begins_with("civ="):
			Data.S["civ"] = String(a3).substr(4)
	if "signed" in args:
		# pretend a signed-in player with swapped controls (-- --ui-try settings off signed shot)
		Social.st["email"] = "player@email.com"
		Data.ctrl["swap"] = true
	if "settings" in args:
		v_settings()
		await get_tree().create_timer(0.6).timeout
		# tap buttons by id: -- --ui-try settings press=sound,swap shot
		for a2 in args:
			if String(a2).begins_with("press=") and is_instance_valid(settings_pg):
				for id in String(a2).substr(6).split(","):
					settings_pg.press(id)
					await get_tree().create_timer(1.5).timeout
				print("SET sound=%s vib=%s stats=%s swap=%s panel=%s page=%s" % [str(Data.sound_on), str(Data.vib_on), str(Data.stats_on), str(Data.ctrl.get("swap", false)), panel, str(is_instance_valid(settings_pg))])
	# sample letters for the Mail page: -- --ui-try mail_demo page=v_mail shot
	if "mail_demo" in args:
		var ms := {"secs": 74, "rounds": [2, 1], "p": {"dmg": 1840, "potions": 1, "crits": 3, "hp": 212, "max": 900}, "e": {"dmg": 688, "hp": 0, "max": 860}}
		Mail.arena_report({"win": true, "gold": 340, "opp": {"name": "Saladin the Brave", "cls": "knight", "lvl": 12}, "ms": ms,
			"rank": {"tier": "Silver II", "points": 1233, "delta": 18}, "reason": "ko"})
		Mail.arena_report({"win": false, "gold": 0, "opp": {"name": "Osman", "cls": "spears", "lvl": 14}, "ms": ms,
			"rank": {"tier": "Silver II", "points": 1215, "delta": -18}, "reason": "time"})
		Mail.deliver({"id": "demo_gift", "cat": "reward", "title": "Thanks for playing!", "body": "A gift from the Crown 96 Team.",
			"rw": {"gems": 100, "gold": 2000, "keys": {"silver": 1}}})
		Mail.deliver_news()
		if "tab=reward" in args:
			MailPage.tab = "reward"
		elif "tab=report" in args:
			MailPage.tab = "report"
		if "mail_claim" in args:
			var g0 := int(Data.S["gold"])
			print("MAIL claim_all: ", Mail.claim_all("reward"), " gold ", g0, " -> ", Data.S["gold"], " gems ", Store.gems(), " unread ", Mail.unread("reward"))
		close_win()
		render_all()
	# hurt commanders for the Hospital page: -- --ui-try hosp_demo page=v_hospital shot
	if "hosp_demo" in args:
		var hid := Cmdrs.main_id()
		Hospital.set_hp(hid, 35)
		for oid in Cmdrs.ids().slice(0, 3):
			if oid != hid:
				Cmdrs.get_c(oid)["st"] = 1
				Hospital.set_hp(oid, [0, 70, 100][randi() % 3])
		Data.S["gold"] = 5000
		Data.S["best"] = maxi(int(Data.S["best"]), Meta.ARENA_UNLOCK)
		if "empty" in args:
			Hospital.set_hp(hid, 0)
		if "hosp_test" in args:
			Hospital.set_hp(hid, 100)
			print("HOSP win -> ", Hospital.hurt(true), " hp ", Hospital.hp(), "; loss -> ", Hospital.hurt(false), " hp ", Hospital.hp())
			print("HOSP cost ", Hospital.heal_cost(hid), " heal ", Hospital.heal_gold(hid), " hp ", Hospital.hp(), " gold ", Data.S["gold"])
			Hospital.set_hp(hid, 5)
			Hospital.hurt(false)
			print("HOSP at 5% after loss ", Hospital.hp(), " can_fight ", Hospital.can_fight(), " ads_left ", Hospital.ads_left())
			Hospital.heal_ad(hid)
			print("HOSP after ad ", Hospital.hp(), " ads_left ", Hospital.ads_left())
		close_win()
		render_all()
	# an event prize arriving in the Mail: -- --ui-try best=5 prize_mail page=v_mail tab=reward shot
	if "prize_mail" in args:
		var g1 := int(Data.S["gold"])
		_event_claimed({"ok": true, "bracket": "civ_win", "kind": "civ", "id": 7, "place": 1})
		MailPage.tab = "reward"
		print("PRIZE in mail: gold %d -> %d unread=%d" % [g1, int(Data.S["gold"]), Mail.unread("reward")])
		if "mail_claim" in args:
			print("PRIZE claimed: ", Mail.claim_all("reward"), " gold now ", int(Data.S["gold"]))
	# the Archery Range: -- --ui-try best=5 wheel_day=20823 [range_own] [range_last] page=v_range shot  (20823 = a Tuesday)
	if "range_own" in args:
		Cmdrs.get_c("foe_yi_seong_gye")["st"] = 1
	for a in args:
		if String(a).begins_with("range_best="):   # a big score, to see it fit its box
			Archery._st()["best"] = int(String(a).substr(11))
	if "range_last" in args:
		range_last = {"score": 480, "n": "Sharpshooter", "text": Archery.prize_text(Archery.tier(480))}
	# the Lucky Wheel: -- --ui-try best=5 wheel_day=20819 [wtickets=3] [wspin=2] page=v_wheel shot  (20819 = Friday of Arabia)
	for a in args:
		if String(a).begins_with("wheel_day="):
			Wheel.day_override = int(String(a).substr(10))
		if String(a).begins_with("wtickets="):
			Wheel._st()["tickets"] = int(String(a).substr(9))
	# a full lobby page: -- --ui-try page=v_hero shot
	var pg := ""
	for a in args:
		if String(a).begins_with("page="):
			pg = String(a).substr(5)
		if String(a).begins_with("tab="):
			smith_tab = String(a).substr(4)
	if pg != "" and has_method(pg):
		call(pg)
		await get_tree().create_timer(0.8).timeout
	for a in args:
		if String(a).begins_with("cmdr_demo=") and is_instance_valid(cmdr_screen):
			var cd := String(a).substr(10).split(":")
			for i in 3:
				Cmdrs.star_up(cd[0])
			if Cmdrs.owned(cd[0]):
				Cmdrs.get_c(cd[0])["lvl"] = 24
				Cmdrs.get_c(cd[0])["xp"] = 3100
			cmdr_screen.sel = cd[0]
			if cd.size() > 1:
				cmdr_screen.tab = cd[1]
			cmdr_screen.refresh()
			if cd.size() > 2:
				cmdr_screen.call(cd[2], cd[0])
			await get_tree().create_timer(0.8).timeout
			for n: PanelContainer in find_children("*", "PanelContainer", true, false):
				if n.z_index == 10:
					n.hide()    # the toast about the test hero's name
	# tap the Merchant page by id: -- --ui-try best=5 page=v_shop mpress=buy:potion,buy:potion shot
	for a in args:
		if String(a).begins_with("mgold="):
			Data.S["gold"] = int(String(a).substr(6))
			v_shop()
		if String(a).begins_with("mloot="):
			# spare loot to sell: mloot=9
			for i in int(String(a).substr(6)):
				Data.S["inv"].append(Data.mk_item(["weapon", "helm", "armor", "charm"][i % 4], 3 + i, i % 4, "knight"))
			v_shop()
		if String(a).begins_with("mpress=") and is_instance_valid(merchant_pg):
			var g0 := int(Data.S["gold"])
			for id in String(a).substr(7).split(","):
				merchant_pg.press(id)
				await get_tree().create_timer(0.3).timeout
				if not is_instance_valid(merchant_pg):
					break
			if is_instance_valid(merchant_pg):
				print("MER gold %d -> %d potions=%d whets=%d inv=%d chosen=%s done=%s say=%s" % [g0, int(Data.S["gold"]), int(Data.S["potions"]), Data.whets(), Data.S["inv"].size(), merchant_pg.chosen, merchant_pg.done, merchant_pg.say])
			else:
				print("MER page closed, panel=%s" % panel)
	# the "Archers only" pop-up: ... wheel_day=20823 range_press page=v_events shot (no range_own)
	if "range_press" in args and is_instance_valid(events_pg):
		events_pg.press("range")
		toast("Checking your sign-in... trying again.")
		var t_anim0 := Time.get_ticks_msec()
		if "toast_anim" in args:   # the banner opening and rolling shut, frame by frame
			for k in 5:
				await get_tree().create_timer(0.07).timeout
				await _shot("toast_open_%d" % k, true)
			while Time.get_ticks_msec() - t_anim0 < 2900:
				await get_tree().process_frame
			for k in 14:
				await _shot("toast_shut_%d" % k, true)
		await get_tree().create_timer(0.6).timeout
	# one whole try at the range, cut short: ... range_own range_go page=v_range
	if "range_go" in args and is_instance_valid(range_pg):
		var g1 := int(Data.S["gold"])
		range_pg.press("start")
		await get_tree().create_timer(2.5).timeout
		if b3d != null and is_instance_valid(b3d):
			b3d.range.score = 480
			b3d.boss_clock = 0.5
		for k in 400:
			if b3d == null:
				break
			await get_tree().process_frame
		print("RANGE TRY: gold %d -> %d iron=%d whet=%d tries=%d best=%d page=%s last=%s" % [g1, int(Data.S["gold"]), Data.mat_count("iron"), Data.whets(), Archery.tries_left(), Archery.best(), str(is_instance_valid(range_pg)), str(range_last)])
		await get_tree().create_timer(0.6).timeout
	# the wheel's real shares over many spins: ... wheel_day=20819 wtally page=v_wheel
	if "wtally" in args:
		var rg := RandomNumberGenerator.new()
		rg.seed = 96
		var tally := {}
		for k in 20000:
			Wheel._st()["tickets"] = 1
			Wheel._st()["free"] = Wheel.today()
			Wheel._st()["dry"] = 0
			var r: Dictionary = Wheel.spin(rg)
			var key: String = "shooter" if String(r["text"]).ends_with("Shards x%d" % Wheel.SHOOTER_SHARDS) else String(Wheel.WEDGES[int(r["i"])]["id"])
			tally[key] = int(tally.get(key, 0)) + 1
		var sh := {}
		for id in Wheel.shooter_ids():
			sh[id] = Cmdrs.shards(id)
		print("WHEEL TALLY of 20000: %s | shooter shards: %s" % [str(tally), str(sh)])
	# the buy / sell icon motion: ... page=v_shop buyfx shot  (frames of both motions)
	if args.has("buyfx"):
		var bt: Button = null
		for n in find_children("*", "Button", true, false):
			if (n as Button).has_meta("buy_fx") and (n as Button).is_visible_in_tree() and (bt == null or (bt.icon == null and (n as Button).icon != null)):
				bt = n
		print("BUYFX button: ", bt.text if bt != null else "none")
		if bt != null:
			var sc := bt.get_parent()
			while sc != null and not (sc is ScrollContainer):
				sc = sc.get_parent()
			if sc != null:
				(sc as ScrollContainer).ensure_control_visible(bt)
				await get_tree().create_timer(0.3).timeout
			BuyFx.slow = 12.0
			for sell in [false, true]:
				BuyFx.kick(bt, sell)
				for k in 4:
					await get_tree().create_timer(0.75).timeout
					await _shot("buyfx_%s_%d" % ["sell" if sell else "buy", k], true)
				await get_tree().create_timer(0.3).timeout
			# a real press, which builds this page again: the motion moves to the new button
			BuyFx.slow = 6.0
			if is_instance_valid(bt) and not bt.disabled:
				var pg0 := int(Data.S["gold"])
				bt.button_down.emit()
				bt.pressed.emit()
				await get_tree().create_timer(0.7).timeout
				var moving := 0
				for n in find_children("*", "Button", true, false):
					if (n as Button).has_meta("buy_tw") and ((n as Button).scale != Vector2.ONE or (n as Button).rotation != 0.0):
						moving += 1
				print("BUYFX real press: gold %d -> %d, old button alive=%s, buttons in motion=%d" % [pg0, int(Data.S["gold"]), str(is_instance_valid(bt) and bt.is_inside_tree()), moving])
				BuyFx.slow = 1.0
				await get_tree().create_timer(0.5).timeout
	# counting numbers: ... countup shot  -> prints the frames of a few counts
	if args.has("countup"):
		var cl := Label.new()
		add_child(cl)
		for cs in [["1,250", "t1", false], ["3,750", "t1", false], ["48.2k", "t2", true], ["SALADIN 2: 480 POINTS", "t3", true]]:
			CountUp.put(cl, String(cs[0]), String(cs[1]), bool(cs[2]), 1.0, ":" if String(cs[1]) == "t3" else "")
			var seen := []
			for i in 7:
				seen.append(cl.text)
				await get_tree().create_timer(0.18).timeout
			print("COUNTUP ", " | ".join(seen))
		cl.queue_free()
	# the wheel's win page: ... wheel_day=20819 wwin=grand|gold_l [wwin_at=7.5] page=v_wheel shot
	for a in args:
		if String(a).begins_with("wwin=") and is_instance_valid(wheel_pg):
			var wk := String(a).substr(5)
			var at := 7.5
			for b in args:
				if String(b).begins_with("wwin_at="):
					at = float(String(b).substr(8))
			var wn: String = {"grand": "Saladin joins you!", "gold_s": "500 Gold", "gold_l": "1,500 Gold", "key_s": "Silver Key", "key_g": "Gold Key", "book": "XP Book", "gems": "20 Gems"}.get(wk, wk)
			wheel_pg.land(0 if wk == "grand" else 5, wn, wk == "grand", wk, "res://assets/art/wheel/icon_%s.png" % wk, false)
			await get_tree().create_timer(3.4 + 0.7 + at).timeout
			var ww: Control = wheel_pg.win
			print("WHEEL WIN: up=%s film=%s len=%.1f t=%.1f paused=%s words=%.2f" % [str(is_instance_valid(ww)), str(ww._film != null), ww._len, ww._t, str(ww._film.paused if ww._film != null else false), ww._words.modulate.a])
			await _shot("wheel_win_" + wk, true)
			ww.press()
			await get_tree().create_timer(0.5).timeout
			print("WHEEL WIN after tap: up=%s" % str(is_instance_valid(wheel_pg.win)))
	for a in args:
		if String(a).begins_with("wspin=") and is_instance_valid(wheel_pg):
			for k in int(String(a).substr(6)):
				var g0 := int(Data.S["gold"])
				wheel_pg.press("spin")
				await get_tree().create_timer(3.9).timeout
				print("WHEEL spin %d: %s | gold %d -> %d tickets=%d pay_next=%s" % [k + 1, wheel_pg.won, g0, int(Data.S["gold"]), Wheel.tickets(), Wheel.pay_with()])
	# the sign-in screen's account form: -- --ui-try page=v_login login=email|try shot
	for a in args:
		if String(a).begins_with("login=") and is_instance_valid(login_pg):
			login_pg.press("crown")
			await get_tree().create_timer(0.4).timeout
			if String(a) == "login=try":
				login_pg.fill("tester@example.com", "secret12")
				login_pg.press("register")
				await get_tree().create_timer(0.3).timeout
				print("LOGIN signed_in=%s email=%s" % [Social.signed_in(), Social.account_email()])
	# tap a card of the battle-mode page: -- --ui-try best=5 page=v_modes pick=arena shot
	for a in args:
		if String(a).begins_with("pick=") and is_instance_valid(modes_page):
			_modes_pick(String(a).substr(5))
			await get_tree().create_timer(1.5).timeout
	if "shot" in args:
		await _shot("ui_try_" + (pg if pg != "" else ("settings" if "settings" in args else "lobby")), true)
		if "tasks" in args and pg == "v_quests":
			# dev: the Daily page with the Arena tasks button, its window, then one prize claimed
			ArenaTasks.note({"p": {"blocked": 3}, "broke": 1}, true)
			v_quests()
			await get_tree().create_timer(0.4).timeout
			await _shot("daily_tasks_btn", true)
			_daily_tasks_open()
			await get_tree().create_timer(0.4).timeout
			await _shot("daily_tasks_0", true)
			var dl := root.get_node_or_null("DailyTasksLayer")
			if dl != null:
				dl.get_child(0).claim.emit(2)
			await get_tree().create_timer(0.4).timeout
			await _shot("daily_tasks_1", true)
			print("ARENA TASKS ", Data.S["arena_tasks"], " gold ", Data.S["gold"])
		get_tree().quit()

## Every store button and tag, numbered with its size, for art swaps
## (user://store_shots/buttons.png). godot --path . -- --buttons
func _button_sheet() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "infantry"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	Data.S["gold"] = 15000
	panel = "sheet"
	begin_win(true)
	add(head("Store buttons", 18))
	var noop := func(): pass
	var items: Array = [
		["1", "Buy with gems", _tr_btn("Buy · ❖ 800", noop, "cash"), "pill, 50 px tall"],
		["2", "Buy with gold", _tr_btn("Buy · ◆ 12,000", noop, "gold"), "pill, 50 px tall"],
		["3", "Owned: use / wear / take off", _tr_btn("Owned · Wear", noop, "own"), "pill, 50 px tall"],
		["4", "Can't: worn, locked, no gold", _tr_btn("Infantry heroes only", noop, "off"), "pill, 50 px tall"],
		["5", "Tile price: gems", _tr_tag("❖ 300", "cash"), "tag, 32 px tall"],
		["6", "Tile price: gold", _tr_tag("◆ 9,000", "gold"), "tag, 32 px tall"],
		["7", "Tile: owned / in use", _tr_tag("✓ In use", "own"), "tag, 32 px tall"],
		["8", "Tile: locked / not enough gold", _tr_tag("Infantry only", "off"), "tag, 32 px tall"],
	]
	for it in items:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		var n := lbl(String(it[0]), 18, TR_GOLD, F_HEAD_B, false)
		n.custom_minimum_size = Vector2(26, 0)
		r.add_child(n)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(lbl(String(it[1]) + "  ·  " + String(it[3]), 11, Color("#d7dce6"), null, false))
		var w: Control = it[2]
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(w)
		r.add_child(c)
		add(r)
	# tabs, chips, header bits
	add(lbl("9  Tabs: chosen (gold) and not chosen  ·  38 px tall", 11, Color("#d7dce6"), null, false))
	var keep_tab := tr_tab
	tr_tab = "leaders"
	var seg_holder := VBoxContainer.new()
	add(seg_holder)
	add(lbl("10  Class chips: All, chosen, not chosen  ·  36 px round", 11, Color("#d7dce6"), null, false))
	add(lbl("11  Gold balance   12  Close ✕ (36 px)   13  Back (34 px)   14  Discount badge", 11, Color("#d7dce6"), null, false))
	tr_tab = keep_tab
	await get_tree().process_frame
	# build tabs/chips by drawing the real store into a scratch box and moving them here
	var tmp := win_box
	var scratch := VBoxContainer.new()
	win_box = scratch
	tr_cls = "infantry"
	tr_tab = "leaders"
	tr_item = ""
	_tr_header()
	var hdr: Control = scratch.get_child(0)
	scratch.remove_child(hdr)
	win_box = tmp
	clear(scratch)
	seg_holder.get_parent().remove_child(seg_holder)
	var parts := VBoxContainer.new()
	parts.add_theme_constant_override("separation", 10)
	# re-run the tab/chip part of v_treasury into parts
	win_box = parts
	_tr_tabs_and_chips()
	win_box = tmp
	var idx := win_box.get_child_count() - 2
	win_box.add_child(parts)
	win_box.move_child(parts, idx)
	add(hdr)
	var bk := VBoxContainer.new()
	win_box = bk
	tr_item = "x"
	_tr_back_btn()
	win_box = tmp
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(bk)
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", _tsb(Color("#e8433a"), Color("#ffb0a0"), 10, 1, 2, 3))
	bp.add_child(lbl("-20%", 11, Color.WHITE, F_HEAD_B, false))
	bp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bp)
	add(row)
	await get_tree().create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute("user://store_shots")
	get_viewport().get_texture().get_image().save_png("user://store_shots/buttons.png")
	print("BUTTON SHEET ", ProjectSettings.globalize_path("user://store_shots/buttons.png"))
	get_tree().quit()

## Rules of the daily chests and supplies; with "shot" also pictures of both pages
## (user://offer_shots/). godot --headless --path . -- --offers-test
func _offers_test() -> void:
	await get_tree().create_timer(0.3).timeout
	Data.wipe()
	pick_cls = "infantry"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	var bad := Offers.self_test()
	for b in bad:
		print("OFFERS-TEST BAD: ", b)
	print("OFFERS-TEST %s" % ("ok" if bad.is_empty() else "FAILED"))
	if "shot" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("user://offer_shots")
		Data.S["tut"] = true
		for st in ["new", "bought"]:
			if st == "bought":
				Offers.grant("daily_2")
				Offers.grant("sup_gems")
				Offers.claim("sup_gems")
				Offers.grant("sup_books")
				Data.S["offers"]["sup"]["sup_books"]["end"] = Offers.today() + 2
				Store.first_taken(["gems_2"])
				Offers.remind()
			for tb in ["daily", "supply", "gems"]:
				tr_tab = tb
				_open_treasury()
				await get_tree().create_timer(0.9).timeout
				get_viewport().get_texture().get_image().save_png("user://offer_shots/%s_%s.png" % [tb, st])
		MailPage.tab = "update"
		MailPage.sel = "supend_sup_books_%d" % (Offers.today() + 2)
		v_mail()
		await get_tree().create_timer(0.9).timeout
		get_viewport().get_texture().get_image().save_png("user://offer_shots/mail_renew.png")
	get_tree().quit(0 if bad.is_empty() else 1)

## Store screens for design checks: every tab, top and scrolled
## (user://store_shots/*.png). godot --path . -- --store
func _store_shots() -> void:
	await get_tree().create_timer(0.5).timeout
	Data.wipe()
	pick_cls = "infantry"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	Data.S["gold"] = 15000
	Store.add_gems(420)
	DirAccess.make_dir_recursive_absolute("user://store_shots")
	_open_treasury()
	for tb in ["daily", "supply", "gems", "chests", "leaders", "weapons", "moves", "effects"]:
		tr_tab = tb
		v_treasury()
		await get_tree().create_timer(0.9).timeout
		get_viewport().get_texture().get_image().save_png("user://store_shots/%s_a.png" % tb)
		scroll.scroll_vertical = 420
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png("user://store_shots/%s_b.png" % tb)
	# painted card art: the GIF version, two moments apart
	tr_card_anim = true
	tr_tab = "chests"
	v_treasury()
	await get_tree().create_timer(0.9).timeout
	get_viewport().get_texture().get_image().save_png("user://store_shots/anim_1.png")
	await get_tree().create_timer(1.3).timeout
	get_viewport().get_texture().get_image().save_png("user://store_shots/anim_2.png")
	# the Details popup that explains a bundle (art card and a drawn card)
	for pp in ["pack_ashkar", "pack_" + String(Treasury.LEADER_ORDER[1]), "ldr_ashkar"]:
		_tr_pop(pp)
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("user://store_shots/pop_%s.png" % pp)
	_tr_pop_close()
	tr_card_anim = false
	for pid in ["pack_ashkar", "gold_cenotaph", "wfx_spirit"]:
		_tr_open(pid)
		await get_tree().create_timer(0.9).timeout
		get_viewport().get_texture().get_image().save_png("user://store_shots/item_%s.png" % pid)
	# a store move: its page, then bought (test mode) and put on a move button
	tr_tab = "moves"
	_tr_open("mv_azure_wrath")
	await get_tree().create_timer(0.9).timeout
	get_viewport().get_texture().get_image().save_png("user://store_shots/item_mv_azure_wrath.png")
	_tr_buy("mv_azure_wrath")
	await get_tree().create_timer(1.2).timeout
	get_viewport().get_texture().get_image().save_png("user://store_shots/item_mv_azure_wrath_owned.png")
	if not Moves.owns("azure_wrath") or not Moves.equipped().has("azure_wrath"):
		push_error("store move: bought Azure Wrath is not owned / not on a move button")
	print("STORE SHOTS ", ProjectSettings.globalize_path("user://store_shots"))
	get_tree().quit()

## Frame strips of every special move with the real hero art, to check that the
## effects follow the weapon (user://move_frames/<class>_<move>_<n>.png).
## godot --path . -- --moves [class]
func _move_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	var only := ""
	var only_mv := ""
	for a in OS.get_cmdline_user_args():
		if Data.CL.has(a) or Moves.CHAMP_TREES.has(a):
			only = a
		elif not Moves.find(a).is_empty():
			only_mv = a
	DirAccess.make_dir_recursive_absolute("user://move_frames")
	# classes, then the Ascendant champions (worn by a hero of their class)
	var runs: Array = ["knight", "infantry", "spears", "shooters", "armored"]
	runs.append_array(Moves.CHAMP_TREES.keys())
	for run in runs:
		if only != "" and run != only:
			continue
		var champ_id := String(run) if Moves.CHAMP_TREES.has(run) else ""
		var cls := String(Treasury.LEADERS[champ_id]["cls"]) if champ_id != "" else String(run)
		Data.wipe()
		pick_cls = cls
		draft_name = "Tester"
		draft_look = {}
		_start_game()
		await get_tree().process_frame
		Data.S["lvl"] = 60
		for a in OS.get_cmdline_user_args():   # "cmdr=foe_osman": play as that commander
			if a.begins_with("cmdr="):
				Data.S["cmdr"] = a.trim_prefix("cmdr=")
		if not Data.S.has("owned"):
			Data.S["owned"] = []
		for sm in Moves.shop_for(cls):
			Data.S["owned"].append(String(sm["pid"]))  # store moves too
		if champ_id != "":
			Data.S["owned"].append("ldr_" + champ_id)
			Treasury.wear_leader(champ_id)
			Look.clear_cache()
			render_all()
		_test_open_moves()
		close_win()
		for m in Moves.active_tree():
			if only_mv != "" and String(m["id"]) != only_mv:
				continue
			Moves._store([String(m["id"]), ""])
			start_battle()
			battle.e["hp"] = 99999
			battle.e["max"] = 99999
			battle.p["en"] = 5
			battle.p["y"] = battle.e["y"]
			battle.p["x"] = battle.e["x"] - (60.0 if cls == "shooters" else 24.0) * battle._sc() / 3.0
			battle.e["cd_until"] = battle.t + 60.0
			await get_tree().create_timer(0.25).timeout
			battle.do_turn("m1")
			var n := 0
			var t0 := Time.get_ticks_msec()
			while (battle.busy or n < 4) and n < 70:
				await get_tree().create_timer(0.05).timeout
				var im := get_viewport().get_texture().get_image()
				im.save_png("user://move_frames/%s_%s_%02d.png" % [run, String(m["id"]), n])
				n += 1
			print("MOVE ", run, " ", m["id"], " frames ", n, " ms ", Time.get_ticks_msec() - t0)
	get_tree().quit()

## Dev: a commander's ultimate (scripts/ultimate.gd), frames in user://ult_frames.
## godot --path . -- --ult-frames [cmdr=foe_saladin] [arena]   (arena = no pause, Arena look)
func _ult_frames(args: Array) -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://ult_frames")
	var who := "foe_saladin"
	for a in args:
		if String(a).begins_with("cmdr="):
			who = String(a).trim_prefix("cmdr=")
	var arena := "arena" in args
	Data.wipe()
	pick_cls = String(RigTweaks.T.get(who, {}).get("_game", {}).get("cls", "knight"))
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	for f in LESSON_FLAGS + ["tut"]:
		Data.S[f] = true
	Data.S["cmdr"] = who
	Look.clear_cache()
	close_win()
	start_battle()
	await get_tree().create_timer(0.3).timeout
	if arena:
		battle.arena_mode = true
	battle.e["hp"] = 99999
	battle.e["max"] = 99999
	battle.p["y"] = battle.e["y"]
	battle.p["x"] = battle.e["x"] - 40.0 * battle._sc() / 3.0
	battle.e["cd_until"] = battle.t + 60.0
	battle.fight_at = battle.t
	await get_tree().create_timer(2.5).timeout
	battle.p["en"] = battle._en_max(battle.p)
	var n := 0
	var seen := false
	var tail := -1   # the cut is over: 3.8 s more for the golden edge afterwards
	while n < 200:
		await get_tree().create_timer(0.05).timeout
		if battle.ult_node != null:
			seen = true
		get_viewport().get_texture().get_image().save_png("user://ult_frames/%s%s_%03d.png" % [who, "_arena" if arena else "", n])
		n += 1
		if seen and battle.ult_node == null and n > 10 and tail < 0:
			tail = n + 76
		if tail >= 0 and n >= tail:
			break
	print("ULT ", who, " arena=", arena, " fired=", seen, " frames ", n)
	get_tree().quit()

## Dev: the jump (Moves.JUMP) for each sword and bow class: the Moves card,
## then a jump with Strike in the air, frames in user://jump_frames.
func _jump_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://jump_frames")
	for cls in Moves.JUMP["cls"]:
		Data.wipe()
		pick_cls = String(cls)
		draft_name = "Tester"
		draft_look = {}
		_start_game()
		await get_tree().process_frame
		Data.S["tut"] = true
		Data.S["lvl"] = 12
		Moves.learn_jump()
		v_skills()
		await get_tree().create_timer(0.4).timeout
		# scroll the Skills window down to the Jump card
		for sv in find_children("*", "ScrollContainer", true, false):
			var sc := sv as ScrollContainer
			if sc.is_visible_in_tree():
				for lb in sc.find_children("*", "Label", true, false):
					if (lb as Label).text == "JUMP" or (lb as Label).text.begins_with("Jump ·"):
						sc.scroll_vertical = int((lb as Control).global_position.y - sc.global_position.y) + sc.scroll_vertical - 40
						break
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png("user://jump_frames/%s_card.png" % cls)
		close_win()
		start_battle()
		battle.e["hp"] = 99999
		battle.e["max"] = 99999
		battle.p["y"] = battle.e["y"]
		battle.p["x"] = battle.e["x"] - (70.0 if cls == "shooters" else 46.0) * battle._sc() / 3.0
		battle.e["cd_until"] = battle.t + 60.0
		await get_tree().create_timer(0.4).timeout
		var hp0 := int(battle.e["hp"])
		battle.do_turn("jump")
		var n := 0
		while (battle.busy or n < 4) and n < 40:
			if n == 5:
				print("JUMP ", cls, " airborne ", battle.airborne(), " can strike ", battle.can_act("strike"))
				battle.do_turn("strike")
			await get_tree().create_timer(0.04).timeout
			get_viewport().get_texture().get_image().save_png("user://jump_frames/%s_%02d.png" % [cls, n])
			n += 1
		print("JUMP ", cls, " frames ", n, " damage ", hp0 - int(battle.e["hp"]))
	get_tree().quit()

## Dev: the spear throw (scripts/spear_throw.gd) as a spearman: a full-power
## hit that sticks in the foe and is pulled out, a long miss fetched round the
## foe and picked up, the spear flying back by itself, a shield bash, and a foe
## spearman's throw. Frames in user://throw_frames. godot --path . -- --throw-frames
func _throw_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://throw_frames")
	Data.wipe()
	pick_cls = "spears"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	Data.S["tut"] = true
	Data.S["lvl"] = 12
	close_win()
	start_battle()
	var b = battle
	b.e["hp"] = 99999
	b.e["max"] = 99999
	var sc: float = b._sc()
	await get_tree().create_timer(2.6).timeout
	b.e["cd_until"] = b.t + 999.0
	b.p["y"] = b.e["y"]
	b.p["x"] = b.e["x"] - 60.0 * sc
	await get_tree().create_timer(0.3).timeout
	var n := [0]
	var shot := func(tag: String) -> void:
		get_viewport().get_texture().get_image().save_png("user://throw_frames/%02d_%s.png" % [n[0], tag])
		n[0] += 1
	# 1: hold for power, aimed at the foe, let go: it sticks in him
	var hp0 := int(b.e["hp"])
	b.pad.held[900] = "throw"
	b.do_turn("throw")
	await get_tree().create_timer(0.5).timeout
	b.spear.aim_base = b.spear.solve(b.p, b.e, 0.8)
	await get_tree().create_timer(0.3).timeout
	b.spear.aim_base = b.spear.solve(b.p, b.e, b.spear.aim_pow)
	await get_tree().process_frame
	shot.call("aim")
	b.pad.held.erase(900)
	for i in 14:
		await get_tree().create_timer(0.06).timeout
		shot.call("fly")
	print("THROW hit=", hp0 - int(b.e["hp"]), " state=", b.spear.s["p"].get("st", "hand"), " mode=", b.spear.mode(), " heavy_ok=", b.can_act("heavy"))
	shot.call("stuck")
	# shield bash while unarmed
	b.do_turn("strike")
	await get_tree().create_timer(0.2).timeout
	shot.call("bash")
	await get_tree().create_timer(0.5).timeout
	# fetch: walk to the foe and pull it out
	b.do_turn("throw")
	var w := 0
	while b.spear.mode() == "fetch" and w < 80:
		await get_tree().create_timer(0.05).timeout
		w += 1
		if w % 8 == 0:
			shot.call("fetch_body")
	print("FETCH body mode=", b.spear.mode(), " after ", w)
	shot.call("pick_glow")
	b.do_turn("throw")
	for i in 6:
		await get_tree().create_timer(0.08).timeout
		shot.call("pull")
	print("PULL armed=", b.spear.armed(b.p))
	await get_tree().create_timer(0.6).timeout
	# 2: a long throw over the foe, fetched round him
	b.p["x"] = b.e["x"] - 40.0 * sc
	b.p["y"] = b.e["y"]
	await get_tree().create_timer(0.2).timeout
	b.pad.held[900] = "throw"
	b.do_turn("throw")
	b.spear.aim_base = 45.0
	await get_tree().create_timer(1.05).timeout
	b.pad.held.erase(900)
	for i in 20:
		await get_tree().create_timer(0.06).timeout
		if i % 2 == 0:
			shot.call("long")
	print("LONG state=", b.spear.s["p"].get("st", "hand"), " mode=", b.spear.mode())
	await get_tree().create_timer(0.3).timeout
	b.do_turn("throw")
	w = 0
	var touched := false
	while b.spear.mode() == "fetch" and w < 160:
		await get_tree().create_timer(0.05).timeout
		w += 1
		if absf(float(b.p["x"]) - float(b.e["x"])) < 13.0 * sc and absf(float(b.p["y"]) - float(b.e["y"])) < 11.0:
			touched = true
		if w % 6 == 0:
			shot.call("around")
	print("AROUND mode=", b.spear.mode(), " steps=", w, " bumped=", touched)
	b.do_turn("throw")
	for i in 5:
		await get_tree().create_timer(0.12).timeout
		shot.call("pickup")
	print("PICKUP armed=", b.spear.armed(b.p))
	# 3: thrown and left: it comes back by itself
	await get_tree().create_timer(0.8).timeout
	b.pad.held[900] = "throw"
	b.do_turn("throw")
	b.spear.aim_base = 30.0
	await get_tree().create_timer(0.3).timeout
	b.pad.held.erase(900)
	print("RETURN thrown armed=", b.spear.armed(b.p))
	await get_tree().create_timer(SpearThrow.RETURN_T - 0.4).timeout
	for i in 18:
		await get_tree().create_timer(0.1).timeout
		shot.call("return")
	print("RETURN armed=", b.spear.armed(b.p))
	# 4: a foe spearman throws at the hero (a new duel until the foe is one)
	for tries in 12:
		if String(b.e["cls"]) == "spears":
			break
		start_battle()
		b = battle
		await get_tree().create_timer(2.8).timeout
	print("FOE class ", b.e["cls"], " ", b.e["name"])
	b.e["cls"] = "spears"
	b.e["hp"] = 99999
	b.e["max"] = 99999
	b.e["st"] = "idle"
	b.e["x"] = b.AW * 0.5
	b.p["x"] = b.e["x"] - 70.0 * sc
	b.p["y"] = b.e["y"]
	b.p["hp"] = 99999
	b.p["max"] = 99999
	var php := int(b.p["hp"])
	await get_tree().process_frame
	print("FOE setup px=", b.p["x"], " ex=", b.e["x"], " AW=", b.AW, " busy=", b.busy, " mv=", b.p["mv"])
	b.spear._foe_throw()
	for i in 22:
		await get_tree().create_timer(0.06).timeout
		if i % 2 == 0:
			shot.call("foe_throw")
	print("FOE throw hit=", php - int(b.p["hp"]), " foe state=", b.spear.s["e"].get("st", "hand"), " px=", b.p["x"], " ex=", b.e["x"])
	b.e["cd_until"] = 0.0
	for i in 40:
		await get_tree().create_timer(0.1).timeout
		if i % 5 == 0:
			shot.call("foe_fetch")
	print("FOE armed=", b.spear.armed(b.e))
	get_tree().quit()

## Dev: the duel's opening shot, then a high jump with the camera rising, a
## skill used up in the air and the head aiming at the foe, for each class
## that can jump. Frames in user://cam_frames. godot --path . -- --cam-frames
func _cam_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://cam_frames")
	var only := ""
	var ai := OS.get_cmdline_user_args().find("--cam-frames")
	if ai >= 0 and ai + 1 < OS.get_cmdline_user_args().size():
		only = OS.get_cmdline_user_args()[ai + 1]
	for cls in Moves.JUMP["cls"]:
		if only != "" and String(cls) != only:
			continue
		Data.wipe()
		pick_cls = String(cls)
		draft_name = "Tester"
		draft_look = {}
		_start_game()
		await get_tree().process_frame
		Data.S["tut"] = true
		Data.S["lvl"] = 12
		Moves.learn_jump()
		close_win()
		start_battle()
		battle.e["hp"] = 99999
		battle.e["max"] = 99999
		var n := 0
		# the opening shot: camera far back, moving in
		for i in 12:
			get_viewport().get_texture().get_image().save_png("user://cam_frames/%s_open_%02d.png" % [cls, i])
			await get_tree().create_timer(0.18).timeout
		battle.p["y"] = battle.e["y"]
		battle.p["x"] = battle.e["x"] - 60.0 * battle._sc() / 3.0
		battle.e["cd_until"] = battle.t + 60.0
		battle.p["en"] = 5
		await get_tree().create_timer(0.3).timeout
		battle.do_turn("jump")
		while n < 40:
			if n == 6:
				print("CAM ", cls, " airborne ", battle.airborne(), " skill ", battle.can_act("skill"))
				battle.do_turn("skill")
			await get_tree().create_timer(0.05).timeout
			get_viewport().get_texture().get_image().save_png("user://cam_frames/%s_jump_%02d.png" % [cls, n])
			n += 1
	get_tree().quit()

## Dev: each class's victory pose and camera, frames in user://win_frames.
## Dev: the Victory Poses window, then a win with an equipped pose
## (user://pose_frames).
func _pose_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://pose_frames")
	Data.wipe()
	pick_cls = "knight"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	await get_tree().process_frame
	Data.S["lvl"] = 32
	Emotes.sync_level()
	Emotes.on_streak(7)
	Emotes.equip("banner")
	v_poses()
	for n in 20:
		await get_tree().create_timer(1.0 / 10.0).timeout
	get_viewport().get_texture().get_image().save_png("user://pose_frames/window.png")
	close_win()
	start_battle()
	battle.p["y"] = battle.e["y"]
	battle.p["x"] = battle.e["x"] - 40.0 * battle._sc() / 3.0
	battle.e["cd_until"] = battle.t + 60.0
	await get_tree().create_timer(0.3).timeout
	battle.e["hp"] = 0
	battle.e["dead"] = battle.t
	battle._slowmo()
	battle._check_end()
	for n in 100:
		await get_tree().create_timer(1.0 / 15.0).timeout
		get_viewport().get_texture().get_image().save_png("user://pose_frames/win_%03d.png" % n)
	get_tree().quit()

func _win_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://win_frames")
	for cls in ["knight", "infantry", "spears", "shooters", "armored"]:
		Data.wipe()
		pick_cls = cls
		draft_name = "Tester"
		draft_look = {}
		_start_game()
		await get_tree().process_frame
		close_win()
		start_battle()
		battle.p["y"] = battle.e["y"]
		battle.p["x"] = battle.e["x"] - 40.0 * battle._sc() / 3.0
		battle.e["cd_until"] = battle.t + 60.0
		await get_tree().create_timer(0.3).timeout
		battle.e["hp"] = 0
		battle.e["dead"] = battle.t
		battle._slowmo()
		battle._check_end()
		for n in 66:
			await get_tree().create_timer(1.0 / 15.0).timeout
			get_viewport().get_texture().get_image().save_png("user://win_frames/%s_%02d.png" % [cls, n])
		print("WIN ", cls)
		await get_tree().create_timer(1.5).timeout
	get_tree().quit()

## Dev: wounds through a duel (scripts/wounds.gd): healthy, half, quarter,
## last 1/8 (hopping), for the hero and the foe. `-- --wound-frames [cls]`,
## frames in user://wound_frames/.
func _wound_frames(args: PackedStringArray) -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://wound_frames")
	var cls := "knight"
	for c in ["knight", "infantry", "spears", "shooters", "armored"]:
		if c in args:
			cls = c
	Data.wipe()
	pick_cls = cls
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	await get_tree().process_frame
	close_win()
	start_battle()
	var b = battle
	b.p["y"] = b.e["y"]
	b.p["x"] = b.e["x"] - 46.0 * b._sc() / 3.0
	b.e["cd_until"] = b.t + 600.0
	b.p["cd_until"] = b.t + 600.0
	var tag := cls
	var steps := [["0_full", 1.0], ["1_half", 0.45], ["2_quarter", 0.22], ["3_last", 0.1]]
	for st in steps:
		for u in [b.p, b.e]:
			u["hp"] = maxi(1, int(float(u["max"]) * float(st[1])))
			u["flash"] = b.t
		await get_tree().create_timer(1.6).timeout
		get_viewport().get_texture().get_image().save_png("user://wound_frames/%s_%s.png" % [tag, st[0]])
		print("WOUND ", st[0])
	# walking on one leg: the hero walks away and back
	for i in 40:
		b.p["x"] = float(b.p["x"]) - 0.6 * b._sc() * (1.0 if i < 20 else -1.0)
		b.p["moving"] = true
		b.p["face"] = -1.0 if i < 20 else 1.0
		await get_tree().create_timer(1.0 / 20.0).timeout
		if i % 4 == 0:
			get_viewport().get_texture().get_image().save_png("user://wound_frames/%s_4_hop_%02d.png" % [tag, i])
	get_tree().quit()

## Dev: every Gemini battle effect (battle.FX_SHEETS) played between two
## fighters, frames in user://fx_frames/<id>_NN.png.
## Dev: the potion drink (battle._drink, Rig "drink") for the hero, then a
## drink knocked away by a blow, then the foe drinking. `-- --drink-frames
## [cls]`, frames in user://drink_frames/.
func _drink_frames(args: PackedStringArray) -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://drink_frames")
	var cls := "infantry"
	for c in ["knight", "infantry", "spears", "shooters", "armored"]:
		if c in args:
			cls = c
	Data.wipe()
	pick_cls = cls
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	Data.S["potions"] = 3
	await get_tree().process_frame
	close_win()
	start_battle()
	battle.p["y"] = battle.e["y"]
	battle.p["x"] = battle.e["x"] - 46.0 * battle._sc() / 3.0
	battle.e["cd_until"] = battle.t + 600.0
	await get_tree().create_timer(0.3).timeout
	for run in ["drink", "spill", "foe"]:
		battle.p["hp"] = int(battle.p["max"] * 0.4)
		battle.p["cool"]["potion"] = 0.0
		battle.e["hp"] = int(battle.e["max"] * 0.3)
		if run == "foe":
			battle._drink(battle.e)
		else:
			battle.do_turn("potion")
		for n in 24:
			await get_tree().create_timer(1.0 / 15.0).timeout
			if run == "spill" and n == 4:
				battle._impact(battle.p, {"d": 3, "crit": false})
			get_viewport().get_texture().get_image().save_png("user://drink_frames/%s_%s_%02d.png" % [cls, run, n])
		print("DRINK ", run, " hp ", battle.p["hp"], "/", battle.p["max"], " potions ", Data.S["potions"], " foe ", battle.e["hp"])
		await get_tree().create_timer(1.2).timeout
	get_tree().quit()

func _fx_frames() -> void:
	await get_tree().create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://fx_frames")
	Data.wipe()
	pick_cls = "infantry"
	draft_name = "Tester"
	draft_look = {}
	_start_game()
	Data.S["tut"] = true
	await get_tree().process_frame
	close_win()
	start_battle()
	battle.p["y"] = battle.e["y"]
	battle.p["x"] = battle.e["x"] - 40.0 * battle._sc() / 3.0
	battle.e["cd_until"] = battle.t + 600.0
	battle.p["cd_until"] = battle.t + 600.0
	await get_tree().create_timer(0.3).timeout
	for id in battle.FX_SHEETS:
		var pt: Vector2 = battle._tip(battle.p)
		battle._anim(id, pt)
		var n := int(battle.FX_SHEETS[id]["n"])
		var fps := float(battle.FX_SHEETS[id]["fps"])
		for i in n + 2:
			await get_tree().create_timer(1.0 / fps).timeout
			get_viewport().get_texture().get_image().save_png("user://fx_frames/%s_%02d.png" % [id, i])
		print("FX ", id)
	# real fighting (the smoke-test bot plays the hero) so the arcs can be
	# checked against the swing: slash, blood, splats
	battle.autopilot = true
	battle.e["cd_until"] = battle.t
	for i in 240:
		battle.e["hp"] = battle.e["max"]
		battle.p["hp"] = battle.p["max"]
		await get_tree().create_timer(1.0 / 30.0).timeout
		get_viewport().get_texture().get_image().save_png("user://fx_frames/hit_%03d.png" % i)
		if battle.anims.any(func(a): return a["id"] == "slash" and battle.t - float(a["t0"]) < 0.034):
			print("SLASH_AT ", i)
	print("FX hits")
	get_tree().quit()

func _autotest(shots: bool) -> void:
	await get_tree().create_timer(0.5).timeout
	await _shot("01_title", shots)
	if Data.S != null:
		_title_profile()
		await _shot("01b_title_hero", shots)
		close_win()
		_title_gift()
		await _shot("01d_title_gift", shots)
		close_win()
		if panel != "title" or not title_ui.visible:
			push_error("closing a window on the title did not bring the menu back")
	Data.wipe()
	v_title()
	await _shot("01c_title_new", shots)
	v_create(0)
	await _shot("02_create", shots)
	pick_cls = "knight"
	v_create(1)
	await get_tree().create_timer(0.3).timeout
	await _shot("02a_create_class", shots)
	v_create(2)
	_draft_look("face", "arab")
	_draft_look("beard", "full")
	await get_tree().process_frame
	scroll.scroll_vertical = 440
	await _shot("02b_create_look_arab", shots)
	_draft_look("face", "somali")
	_draft_look("beard", "goatee")
	await get_tree().process_frame
	scroll.scroll_vertical = 440
	await _shot("02c_create_look_somali", shots)
	draft_look = {}
	pick_cls = "infantry"
	v_create(3)
	_pick_sword_create("damascus")
	await get_tree().create_timer(0.3).timeout
	scroll.scroll_vertical = 100000
	await _shot("34_sword_pick", shots)
	pick_cls = "knight"
	v_create(3)
	await get_tree().create_timer(0.3).timeout
	scroll.scroll_vertical = 100000
	await _shot("34b_lance_pick", shots)
	pick_cls = "shooters"
	v_create(3)
	_pick_sword_create("night")
	await get_tree().create_timer(0.3).timeout
	scroll.scroll_vertical = 100000
	await _shot("34c_bow_pick", shots)
	pick_cls = "spears"
	draft_name = "Tester"
	_start_game()
	await get_tree().create_timer(0.6).timeout
	await _shot("03_village", shots)
	# the lobby (Dec 15): no walking hero any more; check the menu is there
	close_win()
	for want_b in ["Hero", "Smith", "Shop", "Skills", "Daily", "Map", "BATTLE"]:
		var hit := false
		for b in lobby.find_children("*", "Button", true, false):
			if (b as Button).text == want_b:
				hit = true
		if not hit:
			push_error("lobby button missing: " + want_b)
	await _shot("03b_lobby", shots)
	sel = str(Data.S["eq"]["weapon"]["id"])
	v_smith()
	await _shot("04_smith", shots)
	v_shop()
	sel = str(Data.S["eq"]["weapon"]["id"])
	v_bag()
	await get_tree().create_timer(0.6, true, false, true).timeout  # let the pop-in finish
	await _shot("05_bag", shots)
	v_hero()
	close_win()
	Engine.time_scale = 8.0
	battle.ts_base = 8.0
	var wins := 0
	var losses := 0
	for f in 6:
		if f == 0 or f == 4:
			v_board()
			await get_tree().create_timer(0.7, true, false, true).timeout
			await _shot("05a_road" if f == 0 else "05b_road_boss", shots)
			close_win()
		start_battle()
		battle.autopilot = true
		var guard := 0
		var shot_done := f != 0 and f != 4
		while battle.p["hp"] > 0 and battle.e["hp"] > 0 and guard < 20000:
			guard += 1
			if not shot_done and battle.e.get("st", "") == "wind" and battle.t > 1.0:
				# freeze on a red warning zone for the screenshot
				shot_done = true
				Engine.time_scale = 1.0
				battle.ts_base = 1.0
				battle.autopilot = false
				if f == 0:
					battle.p["seq"] = ["guard"]
					battle.p["seq_t"] = battle.t
					if battle.combo_for("heavy").get("n", "") != "Riposte":
						push_error("combo check failed")
					render_all()
				await get_tree().create_timer(0.3).timeout
				await _shot("06_battle" if f == 0 else "09_boss_dungeon", shots)
				battle.autopilot = true
				Engine.time_scale = 8.0
				battle.ts_base = 8.0
			await get_tree().process_frame
		var w := 0
		while panel != "result" and w < 600:
			w += 1
			await get_tree().process_frame
		if result.get("win", false):
			wins += 1
			if f == 0:
				Engine.time_scale = 1.0
				battle.ts_base = 1.0
				await _shot("07_victory", shots)
				Engine.time_scale = 8.0
				battle.ts_base = 8.0
			if f == 4:
				Engine.time_scale = 1.0
				battle.ts_base = 1.0
				await _shot("11_boss_spoils", shots)
				Engine.time_scale = 8.0
				battle.ts_base = 8.0
			var pickit = Data.S["loot"][0]
			for li in Data.S["loot"]:
				if Data.can_equip(li):
					pickit = li
					break
			_take_loot(str(pickit["id"]), Data.can_equip(pickit))
		else:
			losses += 1
			to_village()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	battle.ts_base = 1.0
	sel = ""
	v_bag()
	await _shot("08_bag_after", shots)
	close_win()
	# boss room with loot beams
	var keep_foe = Data.S["foe"]
	Data.S["foe"] = Data.mk_foe(10)
	start_battle()
	battle.show_beams([Data.mk_item("weapon", 10, 4, Data.S["cls"]), Data.mk_item("armor", 10, 2, Data.S["cls"]), Data.mk_item("helm", 10, 1, Data.S["cls"])])
	await get_tree().create_timer(1.0).timeout
	await _shot("10_loot_beams", shots)
	Data.S["foe"] = keep_foe
	set_view("hub")
	# gems and sockets
	Data.add_gem("ruby:0", 3)
	Data.add_gem("sapphire:1")
	var wpn: Dictionary = Data.S["eq"]["weapon"]
	if wpn.get("sock", []).is_empty():
		wpn["sock"] = [""]
	Data.S["gold"] = int(Data.S["gold"]) + 2000
	_socket(str(wpn["id"]), 0, "sapphire:1")
	_combine("ruby:0")
	sel = str(wpn["id"])
	v_smith()
	await _shot("12_smith_gems", shots)
	# weapon wear and Smith repairs
	var ww: Dictionary = Data.S["eq"]["weapon"]
	ww["dur"] = 2
	var atk_ok: int = Data.stats()["atk"]
	Data.wear(false, true)
	if Data.dur(ww) != 0 or not Data.broken(ww) or Data.stats()["atk"] >= atk_ok:
		push_error("a broken weapon should be at 0 and weaken Attack")
	var mgot := Data.roll_mats(15, true)
	if not mgot.has("iron") or not mgot.has("silver") or Data.mat_count("stone") < 3:
		push_error("a boss should always drop stone, iron and silver")
	Data.add_mat("wood", 2)
	Data.add_mat("iron", 3)
	Data.add_mat("silver", 2)
	smith_tab = "repair"
	sel = str(ww["id"])
	v_smith()
	await get_tree().create_timer(1.2).timeout
	await _shot("12b_smith_repair", shots)
	var g0 := int(Data.S["gold"])
	_repair(str(ww["id"]))
	if Data.dur(ww) != Data.DUR_MAX or int(Data.S["gold"]) >= g0 or Data.stats()["atk"] != atk_ok:
		push_error("repair did not restore the weapon (dur %d)" % Data.dur(ww))
	await _shot("12c_smith_repaired", shots)
	# smelting spare gear into materials
	var spare_w := Data.mk_item("weapon", 12, 3, Data.S["cls"])
	spare_w["plus"] = 3
	Data.S["inv"].append(spare_w)
	Data.S["inv"].append(Data.mk_item("helm", 12, 0, Data.S["cls"]))
	Data.S["inv"].append(Data.mk_item("armor", 12, 0, Data.S["cls"]))
	smith_tab = "smelt"
	sel = str(spare_w["id"])
	v_smith()
	await get_tree().create_timer(1.2).timeout
	await _shot("12e_smith_smelt", shots)
	var iron0 := Data.mat_count("iron")
	var silver0 := Data.mat_count("silver")
	var inv0: int = Data.S["inv"].size()
	_smelt_many([str(spare_w["id"])])
	if Data.mat_count("iron") != iron0 + 5 or Data.mat_count("silver") != silver0 + 1 or Data.S["inv"].size() != inv0 - 1:
		push_error("smelting a Legendary +3 weapon should give 5 iron, 1 silver and leave the bag")
	# worn / broken / freshly repaired weapon in a duel
	close_win()
	var wk_foe = Data.S["foe"]
	var wk_cls = Data.S["cls"]
	var wk_sword = Data.S.get("sword", "")
	Data.S["cls"] = "infantry"   # a sword shows the wear best
	Data.S["sword"] = "glacier"  # it has drawn state pictures (Gemini art)
	for wv in [[0, false, "12f_weapon_broken", ""], [30, false, "12g_weapon_worn", ""], [100, true, "12h_weapon_gleam", ""],
			[100, false, "12i_weapon_blood", "blood"], [100, false, "12j_weapon_bones", "bones"]]:
		var ew: Dictionary = Data.S["eq"]["weapon"]
		ew["dur"] = int(wv[0])
		ew.erase("shine")
		ew.erase("fresh")
		if bool(wv[1]):
			ew["shine"] = true
			ew["fresh"] = true
		Data.S["foe"] = Data.mk_foe(12)
		close_win()
		start_battle()
		battle._live_stain = String(wv[3])
		await get_tree().create_timer(0.95 if bool(wv[1]) else 1.35).timeout
		close_win()
		await get_tree().process_frame
		await get_tree().process_frame
		if String(wv[3]) == "bones" and battle.bones.is_empty():
			push_error("a bone-crushing blade should shed bone shards")
		if String(wv[3]) == "blood" and battle.drops.is_empty():
			push_error("a bloody blade should drip")
		await _shot(String(wv[2]), shots)
		set_view("hub")
	Data.S["sword"] = wk_sword
	Data.S["foe"] = wk_foe
	Data.S["cls"] = wk_cls
	# whetstone: buy from the Merchant, sharpen in the Repair tab
	var whw: Dictionary = Data.S["eq"]["weapon"]
	whw["dur"] = 40
	Data.S["whet"] = 0
	Data.S["gold"] = int(Data.S["gold"]) + 500
	close_win()
	v_shop()
	_buy_whet()
	_buy_whet()
	if Data.whets() != 2:
		push_error("two whetstones should have been bought")
	await get_tree().create_timer(0.6).timeout
	close_win()
	v_shop()   # the daily popup can open over it first
	await get_tree().create_timer(1.2).timeout
	await _shot("12k_shop_whetstone", shots)
	close_win()
	smith_tab = "repair"
	sel = str(whw["id"])
	v_smith()
	await get_tree().create_timer(1.2).timeout
	await _shot("12l_smith_whetstone", shots)
	_use_whet(str(whw["id"]))
	if Data.dur(whw) != 65 or Data.whets() != 1:
		push_error("a whetstone should add 25 durability and be used up")
	close_win()
	smith_tab = "repair"
	ww["dur"] = 18
	var rw := {"win": true, "n": 15, "gold": 210, "xp": 160, "lv": 0, "gem": "", "mats": {"stone": 3, "wood": 2, "iron": 2, "silver": 1}, "wear": {"before": 23, "after": 18}}
	result = rw
	var keep_loot = Data.S["loot"]
	Data.S["loot"] = null
	v_result()
	await _shot("12d_victory_materials", shots)
	Data.S["loot"] = keep_loot
	ww["dur"] = Data.DUR_MAX
	smith_tab = "forge"
	close_win()
	var leg := Data.mk_item("weapon", 40, 4, Data.S["cls"])
	Data.S["loot"] = [leg, Data.mk_item("armor", 40, 3, Data.S["cls"]), Data.mk_item("charm", 40, 2, Data.S["cls"])]
	result = {"win": true, "n": 40, "gold": 500, "xp": 300, "lv": 0, "gem": "emerald:2"}
	v_result()
	await _shot("13_item_cards", shots)
	Data.S["loot"] = null
	close_win()
	# skills, daily quests, login reward
	var hp0: int = Data.stats()["hp"]
	var sk0: Dictionary = Data.S.get("sk", {})
	sk0["0_1"] = 1   # an old grid rank is dropped
	Data.S["sk"] = sk0
	SkillWeb.migrate()
	# the old skill web lives in the commander talent tree now (Yahya, Dec 19):
	# one commander-level point a rank, rows open by points spent in the branch
	var me := Cmdrs.main_id()
	var mcd := Cmdrs.get_c(me)
	var keep_cl := int(mcd["lvl"])
	mcd["lvl"] = Cmdrs.tal_spent(me) + 6
	var atk0: int = Data.stats()["atk"]
	for id in ["might", "might", "mend", "sig", "sig"]:
		SkillWeb.learn(id)
	if SkillWeb.rank("might") != 2 or SkillWeb.rank("sig") != 2 or Meta.points_free() != 0 or SkillWeb.can_learn("mend"):
		push_error("merged skill web talents wrong: might %d sig %d free %d" % [SkillWeb.rank("might"), SkillWeb.rank("sig"), Meta.points_free()])
	if Data.stats()["atk"] <= atk0:
		push_error("Might talent does not add Attack")
	if SkillWeb.is_open("warlord") or SkillWeb.is_open("phoenix"):
		push_error("web capstones must wait for their branch rows")
	var tlv: Dictionary = Cmdrs.tal_levels(me)
	var b0: Dictionary = SkillWeb.bonuses()
	var v0 := float(SkillWeb.strike()["v"])
	tlv["w_warlord"] = 1
	tlv["w_ascendant"] = 1
	var b1: Dictionary = SkillWeb.bonuses()
	if float(b1.get("defp", 0.0)) - float(b0.get("defp", 0.0)) != 8.0 or float(b1.get("hpp", 0.0)) - float(b0.get("hpp", 0.0)) != 8.0:
		push_error("Warlord bonuses wrong: %s" % str(b1))
	if SkillWeb.cls() != "knight" and float(SkillWeb.strike()["v"]) <= v0:
		push_error("Ascendant does not boost the class strike")
	tlv.erase("w_warlord")
	tlv.erase("w_ascendant")
	v_skills()
	await _shot("14_skills", shots)
	# the first talent reset is free (then a Skill Reset Book)
	var fr0: bool = Meta.free_reset()
	if fr0:
		Meta.reset_skills()
		if Meta.free_reset() or Meta.points_spent() != 0:
			push_error("free talent reset wrong")
		Cmdrs._tal(me)["free_reset"] = true
	mcd["lvl"] = keep_cl
	# a store move: owning it gives rank 1 free of skill points, a reset keeps it
	var sm_sp := Meta.points_spent()
	var sm_sword := String(Data.S["cls"]) in ["knight", "infantry"]
	if Moves.rank("azure_wrath") != 0 or Moves.in_active("azure_wrath"):
		push_error("store move active before it is bought")
	if not Data.S.has("owned"):
		Data.S["owned"] = []
	Data.S["owned"].append("mv_azure_wrath")
	if Moves.rank("azure_wrath") != 1 or Meta.points_spent() != sm_sp or Moves.in_active("azure_wrath") != (sm_sword and Moves.champ() == ""):
		push_error("store move rank/points wrong")
	Data.S["owned"].erase("mv_azure_wrath")
	Meta.track("win", 9)
	v_quests()
	await _shot("15_daily", shots)
	_claim_login()
	_claim_quest(0)
	close_win()
	# arena
	Data.S["best"] = maxi(int(Data.S["best"]), 10)
	v_arena()
	await _shot("16_arena", shots)
	_arena_test_match()
	# the hero's entrance clip, then the VS intro, the round banner and clock
	if battle.intro_on:
		await get_tree().create_timer(2.6).timeout
		await _shot("16a_arena_entrance", shots)
		var gi := 0
		while battle.intro_on and gi < 400:
			await get_tree().process_frame
			gi += 1
	await get_tree().create_timer(0.9).timeout
	await _shot("16b_arena_vs", shots)
	await get_tree().create_timer(2.4).timeout
	await _shot("16c_arena_round", shots)
	Engine.time_scale = 8.0
	battle.ts_base = 8.0
	battle.autopilot = true
	var g2 := 0
	# best of three rounds: wait for the whole duel, not the first knockout
	while not battle.over and g2 < 40000:
		g2 += 1
		await get_tree().process_frame
	var w2 := 0
	while panel != "result" and w2 < 600:
		w2 += 1
		await get_tree().process_frame
	Engine.time_scale = 1.0
	battle.ts_base = 1.0
	if not result.get("online", false) or typeof(result.get("rank")) != TYPE_DICTIONARY:
		push_error("arena result not recorded")
	if result.get("win", false):
		var ams: Dictionary = result.get("ms", {})
		if not is_instance_valid(arena_win_page) or ams.is_empty() or int(ams["p"]["dmg"]) <= 0 or int(ams["p"]["uses"].get("strike", 0)) <= 0:
			push_error("arena victory page/stats missing: %s" % str(ams))
		else:
			print("ARENA STATS ", ams)
	await _shot("17_arena_result", shots)
	# melee heroes must be able to hurt a boss (he is kept further away: Yahya's
	# Armored hero once could not touch Osric the Grim)
	close_win()
	var keep_c := String(Data.S["cls"])
	for bc in ["armored", "infantry"]:
		Data.S["cls"] = bc
		var bf := Data.mk_foe(5)
		bf["boss"] = true
		bf["hp"] = 99999
		battle.start(bf)
		set_view("battle")
		Engine.time_scale = 8.0
		battle.ts_base = 8.0
		battle.autopilot = true
		var gb := 0
		while battle.e["hp"] >= 99999 and battle.p["hp"] > 0 and gb < 6000:
			gb += 1
			await get_tree().process_frame
		if int(battle.e["hp"]) >= 99999:
			push_error("%s hero could not damage a boss" % bc)
		battle.active = false
		Engine.time_scale = 1.0
		battle.ts_base = 1.0
	Data.S["cls"] = keep_c
	set_view("hub")
	# world map
	v_map()
	await get_tree().create_timer(0.3).timeout
	await _shot("24_world_map", shots)
	_map_pick(int(Data.S["stage"]) + 3)
	close_win()
	# wardrobe and style shop
	v_wardrobe()
	await _shot("25_wardrobe", shots)
	_set_look("hair", "long")
	_set_look("outfit", "royal")
	if String(Look.get_look()["outfit"]) == "royal":
		push_error("locked outfit was applied")
	_set_look("outfit", "crimson")
	v_style_shop()
	await _shot("26_style_shop", shots)
	var bought := [false]
	Store.buy("royal", func(ok): bought[0] = ok)
	if bought[0] or Store.owns("royal"):
		push_error("bought with no gems")
	# gems: a pack in test mode, then the bundle for gems
	var gpk := [false]
	var gem0 := Store.gems()  # event wins may already have given a few
	Store.buy_gems("gems_3", func(ok): gpk[0] = ok)
	await get_tree().create_timer(0.8).timeout
	if not gpk[0] or Store.gems() != gem0 + 1200:
		push_error("gem pack failed: %d" % Store.gems())
	Store.buy("royal", func(ok): bought[0] = ok)
	if Store.gems() != gem0 + 1200 - Store.cost("royal"):
		push_error("bundle did not cost gems")
	var gold0 := int(Data.S["gold"])
	if not Store.buy_gold("goldp_1") or int(Data.S["gold"]) != gold0 + 5000:
		push_error("gold pack failed")
	_open_gems()
	await _shot("27b_store_gems", shots)
	await get_tree().create_timer(0.8).timeout
	if not bought[0] or not Store.owns("royal"):
		push_error("test purchase failed")
	_wear_bundle("royal")
	v_wardrobe()
	await _shot("27_wardrobe_royal", shots)
	close_win()
	# Crown Treasury: tabs, a War Chest for the hero's own type, wearing it
	_open_treasury()
	await get_tree().create_timer(0.4).timeout
	await _shot("40a_treasury_chests", shots)
	for tb in ["leaders", "weapons", "effects"]:
		_tr_tab(tb)
		await get_tree().create_timer(0.5).timeout
		await _shot("40b_treasury_%s" % tb, shots)
	await _gold_sword_test(shots)
	var my_l := ""
	for lid in Treasury.LEADER_ORDER:
		if String(Treasury.LEADERS[lid]["cls"]) == String(Data.S["cls"]) and not Treasury.is_champ(lid):
			my_l = lid
			break
	tr_tab = "chests"
	tr_cls = String(Data.S["cls"])
	v_treasury()
	var got := [false]
	Store.add_gems(Store.cost("pack_" + my_l))
	Store.buy("pack_" + my_l, func(ok): got[0] = ok)
	await get_tree().create_timer(0.8).timeout
	if not got[0] or not Store.owns("ldr_" + my_l) or not Store.owns("wfx_" + String(Treasury.LEADERS[my_l]["fx"])):
		push_error("war chest purchase failed")
	_tr_wear("pack_" + my_l)
	if Treasury.worn_leader() != my_l or Treasury.skin_of(String(Data.S["cls"])) == "" or Treasury.fx_id() == "":
		push_error("war chest was not worn")
	await get_tree().create_timer(0.4).timeout
	await _shot("40c_treasury_owned", shots)
	v_wardrobe()
	await _shot("40d_wardrobe_leader", shots)
	close_win()
	# progression: gear sets, second class, rebirth
	var it_w: Dictionary = Data.S["eq"]["weapon"]
	var keep_eq: Dictionary = Data.S["eq"].duplicate()
	for sl in ["weapon", "armor", "helm", "charm"]:
		var gi := Data.mk_item(sl, 10, 2, Data.S["cls"])
		gi["set"] = "lion"
		Data.S["eq"][sl] = gi
	if not Data.set_bonus().has("cd") or float(Data.set_bonus().get("atkp", 0)) != 8.0:
		push_error("set bonus wrong")
	sel = str(Data.S["eq"]["armor"]["id"])
	v_bag()
	await _shot("20b_gear_set", shots)
	Data.S["eq"] = keep_eq
	Data.S["eq"]["weapon"] = it_w
	var keep_lvl := int(Data.S["lvl"])
	Data.S["lvl"] = 30
	v_hero()
	await _shot("21_second_class_pick", shots)
	_pick_second("knight")
	if Data.second_cls() != "knight":
		push_error("second class not set")
	Data.S["loot"] = null
	start_battle()
	battle.p["en"] = 5
	render_all()
	await _shot("22_second_skill", shots)
	# move tree: learn, upgrade and equip special moves, then use them in battle
	# (sword moves only so far: test them on an Infantry hero, then switch back)
	var spear_ids: Array = Moves.tree("spears").map(func(m): return String(m["id"]))
	if spear_ids != ["sunbolt_sweep", "cyclone_twirl", "thunder_pike", "charging_thrust", "heavens_spear", "sky_plunge"] or Moves.can_learn("crescent_tide"):
		push_error("spear heroes must have only their own moves: %s" % str(spear_ids))
	var keep_cls := String(Data.S["cls"])
	Data.S["cls"] = "infantry"
	Moves._store(["", ""])
	var inf_c := Cmdrs.get_c(Cmdrs.main_id())
	inf_c["st"] = 1
	if Moves.rank("crescent_tide") != 0 or Moves.can_learn("crescent_tide"):
		push_error("moves must stay locked until the commander's stars open their slots")
	_test_open_moves()
	Moves.learn("heaven_splitter")
	if Moves.rank("heaven_splitter") != 2 or Moves.equipped() != ["crescent_tide", "rising_fang"]:
		push_error("move tree learn/auto-equip failed: %s" % str(Moves.equipped()))
	if Moves.can_learn("storm_lance"):
		push_error("a knight move is learnable by infantry")
	Moves.equip("heaven_splitter", 1)
	v_skills()
	await get_tree().process_frame
	await get_tree().process_frame
	scroll.scroll_vertical = 100000
	await get_tree().create_timer(0.9).timeout
	scroll.scroll_vertical = 100000
	await get_tree().process_frame
	await _shot("34_move_tree", shots)
	close_win()
	Engine.time_scale = 1.0
	battle.ts_base = 1.0
	Data.S["loot"] = null
	start_battle()
	if battle.move_of("m2").get("id", "") != "heaven_splitter":
		push_error("move button 2 not set")
	battle.p["en"] = 5
	battle.p["x"] = battle.e["x"] - 30.0
	battle.p["y"] = battle.e["y"]
	battle.e["cd_until"] = battle.t + 30.0
	battle.e["st"] = "recover"   # stand still: a Shooters foe would back out of reach
	render_all()
	await get_tree().create_timer(0.3).timeout
	await _shot("35_move_buttons", shots)
	var hp_before: int = battle.e["hp"]
	battle.do_turn("m2")
	await get_tree().create_timer(0.2).timeout
	await _shot("36_move_heaven_splitter", shots)
	while battle.busy:
		await get_tree().process_frame
	if int(battle.e["hp"]) >= hp_before:
		push_error("move did no damage")
	# the worn weapon effect trails a plain strike
	if Treasury.fx_id() != "":
		Data.S["loot"] = null
		start_battle()
		battle.p["x"] = battle.e["x"] - 22.0
		battle.p["y"] = battle.e["y"]
		battle.e["cd_until"] = battle.t + 30.0
		await get_tree().create_timer(0.4).timeout
		battle.do_turn("strike")
		for i in 4:
			await get_tree().create_timer(0.05).timeout
			await _shot("41_strike_weapon_fx_%d" % i, shots)
		while battle.busy:
			await get_tree().process_frame
	# every move effect, water and storm, frozen mid-way
	var mkinds := [["crescent", "fan", "rise", "vortex"], ["wave", "beam", "skybolt", "thrust"]]
	for gi in 2:
		for pal in ["water", "storm"]:
			battle.vfx.fx.clear()
			var ks: Array = mkinds[gi]
			battle._fx(ks[0], battle.p, {"pal": pal})
			battle._fx(ks[1], battle.p, {"pal": pal, "len": 26.0})
			battle._fx(ks[2], battle.e if ks[2] == "skybolt" else battle.p, {"pal": pal, "to": battle._rel(battle.p, battle.e)}, "feet" if ks[2] == "skybolt" or ks[2] == "vortex" else "chest")
			battle._fx(ks[3], battle.p if ks[3] != "vortex" else battle.e, {"pal": pal}, "feet" if ks[3] == "vortex" else "chest")
			if ks[1] == "beam":
				battle.vfx.fx[1]["o"]["to"] = battle._rel(battle.p, battle.e)
			if ks[0] == "wave":
				battle.vfx.fx[0]["o"]["to"] = battle._rel(battle.p, battle.e)
			for i in 9:
				await get_tree().process_frame
			await _shot("37_move_fx_%s_%s" % [ks[0], pal], shots)
	battle.vfx.fx.clear()
	# spear move: Sunbolt Sweep (charge, sweep, drive) on a Spears hero
	Data.S["cls"] = "spears"
	_test_open_moves()
	if Moves.rank("sunbolt_sweep") != 1 or not Moves.equipped().has("sunbolt_sweep"):
		push_error("Sunbolt Sweep not learned/equipped: %s" % str(Moves.equipped()))
	Data.S["loot"] = null   # spoils from the last test duel would block the new one
	start_battle()
	battle.p["en"] = 5
	battle.p["x"] = battle.e["x"] - 30.0
	battle.p["y"] = battle.e["y"]
	battle.e["cd_until"] = battle.t + 30.0
	battle.e["st"] = "recover"   # stand still: a Shooters foe would back out of reach
	render_all()
	await get_tree().create_timer(0.3).timeout
	var hp_sp: int = battle.e["hp"]
	battle.do_turn("m1" if battle.move_of("m1").get("id", "") == "sunbolt_sweep" else "m2")
	await get_tree().create_timer(0.75).timeout
	await _shot("38_move_sunbolt_sweep", shots)
	while battle.busy:
		await get_tree().process_frame
	if int(battle.e["hp"]) >= hp_sp:
		push_error("Sunbolt Sweep did no damage")
	# Cyclone Twirl: the spear spun in both hands, then the victory twirl
	if Moves.rank("cyclone_twirl") != 1 or not Moves.equipped().has("cyclone_twirl"):
		push_error("Cyclone Twirl not learned/equipped: %s" % str(Moves.equipped()))
	Data.S["loot"] = null   # spoils from the last test duel would block the new one
	start_battle()
	battle.p["en"] = 5
	battle.p["x"] = battle.e["x"] - 30.0
	battle.p["y"] = battle.e["y"]
	battle.e["cd_until"] = battle.t + 30.0
	battle.e["st"] = "recover"   # stand still: a Shooters foe would back out of reach
	render_all()
	await get_tree().create_timer(0.3).timeout
	battle.e["hp"] = int(battle.e["hp"]) * 20   # four hits must not end the fight before the check
	var hp_tw: int = battle.e["hp"]
	battle.do_turn("m1" if battle.move_of("m1").get("id", "") == "cyclone_twirl" else "m2")
	await get_tree().create_timer(0.6).timeout
	await _shot("39_move_cyclone_twirl", shots)
	while battle.busy:
		await get_tree().process_frame
	if int(battle.e["hp"]) >= hp_tw:
		push_error("Cyclone Twirl did no damage")
	Data.S["cls"] = keep_cls
	Data.S["loot"] = null
	start_battle()
	battle.p["en"] = 5
	render_all()
	# every class frame, hero on the left and foe on the right
	var gal := CanvasLayer.new()
	gal.layer = 40
	add_child(gal)
	var gbg := ColorRect.new()
	gbg.color = Color("#5d7aa0")
	gbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gal.add_child(gbg)
	var gv := VBoxContainer.new()
	gv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gv.add_theme_constant_override("separation", 14)
	gal.add_child(gv)
	for ck in ["knight", "infantry", "spears", "shooters", "armored"]:
		var gr := HBoxContainer.new()
		for side in [false, true]:
			var gh = CLASS_HUD.new()
			gh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gh.setup(ck, Look.unit_art(("foe_" if side else "hero_") + ck), Data.CL[ck]["n"], 70 if side else 100, 100, 3, side, side and ck == "armored")
			gr.add_child(gh)
		gv.add_child(gr)
	await _shot("33_class_frames", shots)
	gal.queue_free()
	# pixel effects gallery
	for grp in [["slash", "burst", "ring", "aura"], ["flame", "frost", "bolt", "shield"], ["whirl", "arrows", "heal", "smoke"], ["meteor", "chain", "dash", "levelup"]]:
		battle.vfx.fx.clear()
		battle._fx(grp[0], battle.e)
		battle._fx(grp[1], battle.e)
		battle._fx(grp[2], battle.p, {}, "feet" if grp[2] == "ring" else "chest")
		battle._fx(grp[3], battle.p)
		for i in 9:
			await get_tree().process_frame
		await _shot("28_fx_%s" % grp[0], shots)
	# two fingers at once: hold the joystick to the right with one, tap Guard with the other.
	# A fresh duel first, so no leftover window (result, spoils) takes the touches.
	panel = ""
	overlay.visible = false
	Data.S["loot"] = null
	start_battle()
	battle.p["en"] = 5
	battle.p["x"] = 40.0
	battle.e["cd_until"] = battle.t + 30.0
	battle.e["st"] = "recover"
	render_all()
	await get_tree().create_timer(0.3).timeout
	var px := float(battle.p["x"])
	var sp: Vector2 = battle.pad.stick_pos()
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.position = sp
	t0.pressed = true
	Input.parse_input_event(t0)
	var d0 := InputEventScreenDrag.new()
	d0.index = 0
	d0.position = sp + Vector2(45, 0)
	Input.parse_input_event(d0)
	var gb := Vector2.ZERO
	for b in battle.pad.buttons():
		if b["a"] == "guard":
			gb = b["c"]
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.position = gb
	t1.pressed = true
	Input.parse_input_event(t1)
	await get_tree().create_timer(0.4).timeout
	t1.pressed = false
	Input.parse_input_event(t1)
	t0.pressed = false
	Input.parse_input_event(t0)
	if float(battle.p["x"]) <= px + 5.0:
		push_error("battle joystick did not move the hero")
	if battle.cool_frac("guard") <= 0.0 and float(battle.p["cool"].get("guard", 0.0)) <= 0.0:
		push_error("guard button did not fire while the joystick was held")
	await get_tree().create_timer(0.5).timeout
	await battle.do_turn("skill2")
	if battle.p["cls"] != Data.S["cls"]:
		push_error("class not restored after second skill %s %s %s" % [battle.p["cls"], Data.S["cls"], battle.busy])
	battle.autopilot = true
	var bw := 0
	while panel != "result" and bw < 20000:
		bw += 1
		await get_tree().process_frame
	# settings: swap sides and move a button
	close_win()
	set_view("hub")
	v_settings()
	await get_tree().create_timer(0.8).timeout
	await _shot("29_settings", shots)
	v_ctrl_edit()
	await get_tree().process_frame
	var sb0: Vector2 = ctrl_pad.call("buttons")[0]["c"]
	var vsz := get_viewport().get_visible_rect().size
	var to := Vector2(vsz.x * 0.62, vsz.y - 170.0)
	for ev in [[true, sb0], [false, to]]:
		if ev[0]:
			var tt := InputEventScreenTouch.new()
			tt.index = 0
			tt.position = ev[1]
			tt.pressed = true
			Input.parse_input_event(tt)
		else:
			var dd := InputEventScreenDrag.new()
			dd.index = 0
			dd.position = ev[1]
			Input.parse_input_event(dd)
			var tu := InputEventScreenTouch.new()
			tu.index = 0
			tu.position = ev[1]
			tu.pressed = false
			Input.parse_input_event(tu)
		await get_tree().process_frame
	var moved: Vector2 = ctrl_pad.call("buttons")[0]["c"]
	if moved.distance_to(to) > 2.0 or not (Data.ctrl["pos"] as Dictionary).has("strike"):
		push_error("dragging a button in the editor did not move it")
	await _shot("30_ctrl_edit", shots)
	_swap_ctrl()
	await get_tree().process_frame
	var sw_c: Vector2 = ctrl_pad.call("buttons")[0]["c"]
	if absf(sw_c.x - (vsz.x - to.x)) > 2.0:
		push_error("swap did not mirror the buttons")
	await _shot("31_ctrl_swapped", shots)
	_ctrl_done()
	close_win()
	Data.S["loot"] = null
	start_battle()
	await get_tree().create_timer(0.4).timeout
	await _shot("32_battle_swapped", shots)
	to_village()
	_reset_ctrl()
	close_win()
	var save_copy: Dictionary = Data.S.duplicate(true)
	Data.S["best"] = 100
	var g := Data.rebirth()
	if Data.crowns() != g or int(Data.S["stage"]) != 1 or Data.crown_title() == "":
		push_error("rebirth failed")
	v_hero()
	await _shot("23_rebirth", shots)
	Data.S = save_copy
	Data.S["lvl"] = keep_lvl
	Data.save_game()
	to_village()
	await get_tree().process_frame
	close_win()
	await _shot("18_village_hud", shots)
	# social: profile, chat, moderation (offline preview mode in CI)
	if Social.clean("you are a fuck1ng idiot") == "you are a fuck1ng idiot" or not Social.has_bad("visit www.spam.com"):
		push_error("chat filter did not mask bad words or links")
	v_hero()
	await get_tree().create_timer(0.6, true, false, true).timeout
	await _shot("19_hero_profile", shots)
	Data.S["best"] = maxi(int(Data.S["best"]), 30)
	v_profile()
	social.draft["bio"] = "Spears forever. Arena at night."
	social._pick("frame", "silver")
	social._pick("icon", "boss_infantry")
	await _shot("20_edit_profile", shots)
	social._save_edit()
	if String(Data.S["profile"]["frame"]) != "silver" or String(Social.me()["bio"]) == "":
		push_error("profile not saved")
	close_win()
	v_chat()
	await _shot("21_chat_rules", shots)
	social._agree()
	social.input.text = "Hello world chat!"
	social._send("global")
	await get_tree().process_frame
	await _shot("22_chat_world", shots)
	var mine_ok := false
	for msg in Social.messages("global"):
		if String(msg["body"]) == "Hello world chat!":
			mine_ok = true
	if not mine_ok:
		push_error("chat message not sent")
	Social._sent.clear()
	social.open_dm("bot-aria")
	social.input.text = "hi Aria, any tips?"
	social._send(Social.dm_channel("bot-aria"))
	await get_tree().create_timer(3.0).timeout
	await _shot("23_chat_private", shots)
	if Social.messages(Social.dm_channel("bot-aria")).size() < 2:
		push_error("private chat reply missing")
	social.v_player("bot-borin")
	await _shot("24_player_card", shots)
	social._block("bot-borin")
	for msg in Social.messages("global"):
		if String(msg["from"]) == "bot-borin":
			push_error("blocked player still visible")
	social._set_tab("private")
	await get_tree().create_timer(0.7).timeout  # let the window pop-in finish
	await _shot("25_chat_inbox", shots)
	close_win()
	Social.reset()
	# Google Play Games (test mode): link, cloud upload, restore a cloud save with more progress
	PlayGames.link()
	await get_tree().process_frame
	if not PlayGames.linked or not FileAccess.file_exists(PlayGames.TEST_CLOUD):
		push_error("play games test link / upload failed")
	v_hero()
	await _shot("26_play_games_linked", shots)
	var cloud = JSON.parse_string(FileAccess.get_file_as_string(PlayGames.TEST_CLOUD))
	cloud["save"]["best"] = int(cloud["save"]["best"]) + 50
	cloud["save"]["lvl"] = int(cloud["save"]["lvl"]) + 9
	var cf := FileAccess.open(PlayGames.TEST_CLOUD, FileAccess.WRITE)
	cf.store_string(JSON.stringify(cloud))
	cf.close()
	PlayGames._download()
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("27_cloud_found", shots)
	if panel != "cloud":
		push_error("cloud save offer not shown")
	var want := int(cloud["save"]["best"])
	social._restore_cloud()
	if int(Data.S["best"]) != want:
		push_error("cloud restore failed")
	PlayGames.unlink()
	DirAccess.remove_absolute(PlayGames.TEST_CLOUD)
	DirAccess.remove_absolute(PlayGames.STATE_PATH)
	await _puppet_sheet(shots)
	# button animation library: tap effects on the home screen buttons
	var bs := root.find_children("*", "Button", true, false)
	var fxs := ["coins", "stars", "ring", "slash", "shine", "stamp"]
	var bi := 0
	for b in bs:
		if (b as Control).is_visible_in_tree() and bi < fxs.size():
			ButtonFx.tap(b as Control, fxs[bi])
			bi += 1
	for i in 5:
		await get_tree().process_frame
	await _shot("20_button_fx", shots)
	await _sword_test(shots)
	await _champ_test(shots)
	await _scroll_test(shots)
	for evn in ["battle_start", "battle_end", "screen_open"]:
		if not Analytics.has(evn):
			push_error("analytics event missing: " + evn)
	if Store.cost("mv_azure_wrath") != 300 or Store.price("mv_azure_wrath") != "❖ 300" or Store.name_of("mv_azure_wrath") != "Azure Wrath":
		push_error("store move: Azure Wrath has no Store listing")
	await _cmdr_page_test(shots)
	for e in Cmdrs.self_test():
		push_error("commanders: " + String(e))
	print("SMOKE OK wins=%d losses=%d stage=%d level=%d" % [wins, losses, int(Data.S["stage"]), int(Data.S["lvl"])])
	get_tree().quit(0)

## Commander page: open it with some books, statues, heads and blueprints, then the
## skill, books and gear panels (screenshots 31-34).
func _cmdr_page_test(shots: bool) -> void:
	var me := Cmdrs.main_id()
	Cmdrs.ensure_main()
	Cmdrs.add_book("m", 6)
	Cmdrs.add_book("l", 2)
	Cmdrs.add_heads(40)
	Cmdrs.add_shards(me, 130)
	Cmdrs.star_up(me)
	Cmdrs.star_up(me)
	Cmdrs.add_bp("sword", 30)
	Cmdrs.add_res("bronze", 12)
	Data.S["gold"] = int(Data.S["gold"]) + 60000
	v_commanders()
	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(cmdr_screen):
		push_error("commander page did not open")
		return
	await _shot("31_commanders", shots)
	cmdr_screen._use_books(me, "l", 2)
	cmdr_screen._skill_panel(me, 1)
	await get_tree().create_timer(0.3).timeout
	await _shot("32_cmdr_skill", shots)
	cmdr_screen._books_panel(me)
	await get_tree().create_timer(0.3).timeout
	await _shot("33_cmdr_books", shots)
	cmdr_screen._gear_panel(me, "sword")
	await get_tree().create_timer(0.3).timeout
	await _shot("34_cmdr_gear", shots)
	# passives: level 10 opens the first, heads rank it up, the battle reads it
	var lv0 := int(Cmdrs.get_c(me)["lvl"])
	Cmdrs.get_c(me)["lvl"] = maxi(lv0, 30)
	Cmdrs.add_heads(30)
	var pk := Passives.kind(me, 0)
	if not Passives.is_open(me, 0) or Passives.is_open(me, 2) or not Passives.rank_up(me, 0) or Passives.rank(me, 0) != 2:
		push_error("commander passives: level 30 should open 2 passives and rank the first to 2")
	if not is_equal_approx(float(Passives.battle().get(pk, 0.0)), Passives.value(pk, 2)):
		push_error("commander passives: battle should get %s = %s" % [pk, Passives.value(pk, 2)])
	# the Rig Editor's passive page cuts Yahya's 3-icon Gemini sheet (green background)
	var src := ProjectSettings.globalize_path("res://tools/icon_src/passives/foe_osman.jpg")
	if FileAccess.file_exists(src) and Passives.cut_sheet(Image.load_from_file(src)).size() != 3:
		push_error("commander passives: the 3-icon sheet should cut into 3 icons")
	cmdr_screen.refresh()
	cmdr_screen._pas_panel(me, 0)
	await get_tree().create_timer(0.3).timeout
	await _shot("36_cmdr_passive", shots)
	Cmdrs.get_c(me)["sk"].erase("p0")
	Cmdrs.get_c(me)["lvl"] = lv0
	cmdr_screen.refresh()
	var sp0 := Cmdrs.tal_spent(me)
	for tid in ["a_edge", "a_edge", "a_edge", "a_eye", "a_hand"]:
		Cmdrs.tal_up(me, tid)
	cmdr_screen.tal_sel = "a_hand"
	cmdr_screen.refresh()
	cmdr_screen._talents(me)
	await get_tree().create_timer(0.3).timeout
	await _shot("35_cmdr_talents", shots)
	if Cmdrs.tal_spent(me) != sp0 + 5:
		push_error("commander talents: 5 more points should be spent, got %d" % (Cmdrs.tal_spent(me) - sp0))
	if int(Cmdrs.get_c(me)["lvl"]) < 2:
		push_error("commander page: XP books did not level up")
	cmdr_screen.closed.emit()
	await get_tree().process_frame
	if is_instance_valid(cmdr_screen) and not cmdr_screen.is_queued_for_deletion():
		push_error("commander page did not close")

## Ascendant champions: each one worn by a hero of their class, striking with their signature.
func _champ_test(shots: bool) -> void:
	# every Ascendant champion's signature strike (worn by a hero of their class)
	var keep_cls := String(Data.S["cls"])
	var keep_look: Dictionary = Look.get_look().duplicate()
	var keep_fx := String(Data.S.get("wfx", ""))
	var keep_lvl := int(Data.S["lvl"])
	var keep_sk: Dictionary = Data.S.get("sk", {}).duplicate()
	var keep_moves: Array = Moves.equipped()
	Data.S["wfx"] = ""
	Data.S["lvl"] = 60
	for lid in Treasury.LEADER_ORDER:
		if not Treasury.is_champ(lid):
			continue
		if not Data.S.has("owned"):
			Data.S["owned"] = []
		if not ("ldr_" + lid) in Data.S["owned"]:
			Data.S["owned"].append("ldr_" + lid)
		Data.S["cls"] = String(Treasury.LEADERS[lid]["cls"])
		Treasury.wear_leader(lid)
		Look.clear_cache()
		if Treasury.champion() != lid:
			push_error("champion %s was not worn" % lid)
		# their own move tree: the first move learned goes into their own button
		var tree0: Array = Moves.active_tree()
		var first := String(tree0[0]["id"])
		if Moves.champ() != lid or not Moves.CHAMP_TREES[lid].has(tree0[0]):
			push_error("champion %s tree is not active" % lid)
		Moves._store(["", ""])
		_test_open_moves()
		if Moves.rank(first) != 1 or Moves.equipped()[0] != first:
			push_error("champion %s move not learned/equipped: %s" % [lid, str(Moves.equipped())])
		if lid == "ashkar":
			v_skills()
			await get_tree().process_frame
			await get_tree().process_frame
			for n in root.find_children("*", "Label", true, false):
				if (n as Label).text.begins_with("Champion trait"):
					var lc := n as Control
					scroll.scroll_vertical = int(lc.global_position.y - scroll.global_position.y) + scroll.scroll_vertical - 140
			await get_tree().create_timer(0.3).timeout
			await _shot("43_champ_tree_ashkar", shots)
			close_win()
		Data.S["loot"] = null  # a kill in the last round leaves spoils to pick
		start_battle()
		if String(battle.p.get("trait", "")) != lid:
			push_error("champion %s trait missing in battle" % lid)
		battle.e["hp"] = 99999  # the foe outlasts the strike, so the move can be seen too
		battle.e["max"] = 99999
		battle.p["x"] = battle.e["x"] - (60.0 if lid == "sable" else 22.0)
		battle.p["y"] = battle.e["y"]
		battle.e["cd_until"] = battle.t + 30.0
		await get_tree().create_timer(0.4).timeout
		battle.do_turn("strike")
		for i in 3:
			await get_tree().create_timer(0.07).timeout
			await _shot("42_champ_%s_%d" % [lid, i], shots)
		while battle.busy:
			await get_tree().process_frame
		# their first special move, in their colours
		battle.p["en"] = 5
		battle.e["cd_until"] = battle.t + 30.0
		var hp0 := int(battle.e["hp"])
		battle.do_turn("m1")
		await get_tree().create_timer(0.15).timeout
		await _shot("44_champ_move_%s" % lid, shots)
		while battle.busy:
			await get_tree().process_frame
		if int(battle.e["hp"]) >= hp0:
			push_error("champion %s move did no damage" % lid)
	Data.S["cls"] = keep_cls
	Data.S["look"] = keep_look
	Data.S["wfx"] = keep_fx
	Data.S["lvl"] = keep_lvl
	Data.S["sk"] = keep_sk
	Look.clear_cache()
	if Moves.equipped() != keep_moves:
		push_error("class moves changed by champions: %s" % str(Moves.equipped()))
	Data.S["loot"] = null
	start_battle()
	await get_tree().create_timer(0.4).timeout

## Touch scrolling: a drag that starts on a button scrolls the window and does
## not press the button.
func _scroll_test(shots: bool) -> void:
	v_hero()
	await get_tree().create_timer(0.9).timeout
	scroll.scroll_vertical = 0
	await get_tree().process_frame
	var target: Button = null
	for b in win_box.find_children("*", "Button", true, false):
		var bb: Button = b
		var r := bb.get_global_rect()
		var cy := r.get_center().y
		if bb.is_visible_in_tree() and cy > 260.0 and cy < vh() - 60.0:
			target = bb
	if target == null:
		push_error("scroll test: no button found (max %d)" % touch_scroll._max(scroll))
		close_win()
		return
	var p := target.get_global_rect().get_center()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = p
	ev.global_position = p
	Input.parse_input_event(ev)
	await get_tree().process_frame
	for i in 12:
		var mm := InputEventMouseMotion.new()
		mm.position = p + Vector2(0, -18.0 * (i + 1))
		mm.global_position = mm.position
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(mm)
		await get_tree().process_frame
	await _shot("40_touch_scroll", shots)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = p + Vector2(0, -216)
	up.global_position = up.position
	Input.parse_input_event(up)
	await get_tree().create_timer(0.6).timeout
	if scroll.scroll_vertical < 100:
		push_error("touch scroll did not move the window (%d)" % scroll.scroll_vertical)
	if panel != "hero":
		push_error("a scrolling drag pressed a button (now %s)" % panel)
	print("SCROLL OK ", scroll.scroll_vertical)
	close_win()

## Armory: signature weapons reach the hero's stats, buying, carrying, mastery and boss drops work.
## A weapon for the smoke test: the i-th one shown in the Armory, or the last one
## when the Rig Editor hid some, so hiding weapons never breaks the test.
func _test_arm(cls: String, i: int) -> Dictionary:
	var l := Data.arm_list(cls)
	if l.size() < 2:
		l = Data.arm_list(cls, true)
	return l[mini(i, l.size() - 1)]


func _sword_test(shots: bool) -> void:
	var S = Data.S
	var old_cls := String(S["cls"])
	var old_gold := int(S["gold"])
	var old_arm := {"sword": S.get("sword"), "sig": S.get("sig"), "arms": S.get("arms")}
	var base := Data.stats()
	S.erase("sig")
	S.erase("arms")
	S["cls"] = "infantry"
	S.erase("sword")
	var no_sw := Data.stats()
	v_hero()
	await _shot("35_hero_no_sword", shots)
	S["gold"] = 100000
	v_armory()
	_pick_arm("kilij")
	await get_tree().process_frame
	_arm_buy("kilij")
	var withs := Data.stats()
	if String(S.get("sword", "")) != "kilij" or not withs["uq"].has("giant") or float(withs["atk"]) <= float(no_sw["atk"]):
		push_error("sword bonus missing: %s vs %s" % [withs["atk"], no_sw["atk"]])
	S["sword"] = "frostfang"
	if Data.weapon_el() == "" :
		push_error("sword element missing")
	S["sword"] = "kilij"
	scroll.scroll_vertical = 0
	v_hero()
	await get_tree().create_timer(3.2).timeout
	scroll.scroll_vertical = 100000
	await get_tree().process_frame
	await _shot("36_hero_sword", shots)
	# other classes: first pick free, then buy, carry, train mastery
	for c in ["knight", "spears", "shooters", "armored"]:
		S["cls"] = c
		var before := Data.stats()
		var first: Dictionary = Data.arm_list(c)[0]
		var g0 := int(S["gold"])
		if not Data.arm_buy(String(first["id"])) or int(S["gold"]) != g0 or Data.sig_id() != String(first["id"]):
			push_error("armory first pick failed for " + c)
		var second: Dictionary = _test_arm(c, 3)
		if c in Data.ONE_PICK:
			# chosen once: no buying, no switching, no boss drops; mastery still trains
			Data.carry(String(second["id"]))
			if Data.arm_buy(String(second["id"])) or Data.sig_id() != String(first["id"]) or Data.arm_drop() != "":
				push_error("one-pick bow could be changed for " + c)
			second = first
		elif not Data.arm_buy(String(second["id"])) or int(S["gold"]) != g0 - Data.arm_price(second):
			push_error("armory buy failed for " + c)
		Data.carry(String(second["id"]))
		var a1 := float(Data.stats()["atk"])
		if a1 <= float(before["atk"]):
			push_error("armory weapon adds no attack for " + c)
		for i in 3:
			Data.arm_upgrade(String(second["id"]))
		if Data.mastery(String(second["id"])) != 4 or float(Data.stats()["atk"]) <= a1:
			push_error("armory mastery failed for " + c)
	S["cls"] = "armored"
	var got := Data.arm_drop()
	if got == "" or not Data.arm_owned(got):
		push_error("armory boss drop failed")
	arm_cls = ""
	v_armory()
	await get_tree().create_timer(1.2).timeout
	await _shot("37_armory_armored", shots)
	_arm_tab("shooters")
	S["cls"] = "shooters"
	draft_sword = String(Data.arm_list("shooters")[0]["id"])
	_arm_tile_styles()
	_arm_select("condor")
	await get_tree().create_timer(0.12).timeout
	await _shot("38a_armory_motion", shots)
	await get_tree().create_timer(1.2).timeout
	await _shot("38_armory_bows", shots)
	_arm_select("condor")
	await get_tree().create_timer(1.0).timeout
	if panel != "arm_detail":
		push_error("tapping the chosen weapon again should open its details")
	_arm_tab("knight")
	S["cls"] = "knight"
	draft_sword = String(_test_arm("knight", 3)["id"])
	v_arm_detail()
	await get_tree().create_timer(1.2).timeout
	await _shot("39_armory_detail", shots)
	scroll.scroll_vertical = 100000
	await get_tree().create_timer(0.2).timeout
	await _shot("39b_armory_detail_end", shots)
	close_win()
	S["cls"] = old_cls
	for k in old_arm:
		if old_arm[k] == null:
			S.erase(k)
		else:
			S[k] = old_arm[k]
	S["gold"] = old_gold
	if float(Data.stats()["atk"]) != float(base["atk"]):
		push_error("signature weapon stats leaked into another class")

## Test sheet: every puppet animation for every class, on a plain backdrop.
func _puppet_sheet(shots: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("#f1ead8")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var anims := [["idle", 0.0, 0.2], ["idle", 0.0, 0.9], ["attack", 0.2, 0.0], ["attack", 0.6, 0.0],
		["hit", 0.5, 0.0], ["walk", 0.0, 0.05], ["walk", 0.0, 0.3], ["cheer", 0.0, 0.25], ["die", 1.0, 0.0]]
	var vis := get_viewport().get_visible_rect().size
	var sc := maxf(1.0, floorf(minf(vis.x / (anims.size() * 34.0), vis.y / (5 * 40.0))))
	var classes := ["knight", "infantry", "spears", "shooters", "armored"]
	for r in classes.size():
		for c in anims.size():
			var pp := Puppet.new()
			pp.set_texture(Look.unit_art("hero_" + String(classes[r])))
			var a: Array = anims[c]
			pp.pose(a[0], a[1], a[2])
			# drawn art stands 36 px tall with its feet at row 24
			pp.place(8 * sc + c * 34.0 * sc, 14 * sc + r * 40.0 * sc, sc, false)
			layer.add_child(pp)
	await _shot("19_puppet_poses", shots)
	layer.queue_free()

func e_intent() -> String:
	return String(battle.e.get("intent", "strike"))



# ---------- level welcome page ----------
## Levels that get the welcome page (Yahya, Dec 13): every level that opens
## something, and round numbers. Other level ups stay a line on the victory page.
const LV_MILESTONES := [3, 5, 10, 12, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 100]

## The highest milestone in (from, to], 0 when none.
func _lv_milestone(from: int, to: int) -> int:
	var best := 0
	for m in LV_MILESTONES:
		if m > from and m <= to:
			best = m
	if best == 0 and to > 100 and int(to / 25) > int(from / 25):
		best = int(to / 25) * 25
	return best

## Tests: open every skill slot of the leading commander (6 stars) so its moves
## can be used, with heads for upgrades; empty battle buttons get the first moves.
func _test_open_moves() -> void:
	Cmdrs.get_c(Cmdrs.main_id())["st"] = Cmdrs.MAX_STARS
	Cmdrs.add_heads(500)
	Moves.fill_buttons()

## What opens at level lv, as [icon path, title, line].
func _lv_unlocks(lv: int) -> Array:
	var out := []
	# moves open with the commander's stars now (Yahya, Dec 19); the Jump comes with a level
	if lv == Moves.JUMP_LVL and Moves.jump_cls(String(Data.S["cls"])):
		out.append(["res://assets/art/moves/jump.png", "Jump", "The Jump button is yours: leap over blows and strike from the air."])
	if lv == Data.SECOND_LVL:
		out.append(["res://assets/art/skills/root.png", "Second class", "Choose a second class in the Hero window and wear its skills too."])
	var fresh: Array = B3D_SCRIPT.sticker_keys().filter(func(k): return B3D_SCRIPT.sticker_level(k) == lv and not Data.S.get("stickers_own", []).has(k))
	if not fresh.is_empty():
		# one row however many commanders have a sticker at this level
		out.append(["sticker:" + ",".join(fresh.slice(0, 4)), "New Arena sticker" if fresh.size() == 1 else "%d new Arena stickers" % fresh.size(),
			"Choose your four in Settings > Edit stickers."])
	return out

const PL := "levelup"

func v_levelup(lv: int, gained: int) -> void:
	panel = "levelup"
	begin_win(false)
	var pe := PageCfg.page(PL)
	if String(pe.get("snd", "")) == "":
		Sfx.jingle("victory")
	_pg_page(PL)
	var w := minf(vw() - 40.0, 520.0)
	if float(pe.get("width", 0)) > 0.0:
		w = minf(vw() - 40.0, float(pe["width"]) - 40.0)
	# rays behind a big gold level number (or Yahya's picture there)
	var hdr := Control.new()
	hdr.custom_minimum_size = Vector2(w, float(pe.get("hdr_h", 170)))
	var re := PageCfg.part(PL, "rays")
	var rpic := PageCfg.tex(String(re.get("pic", "")))
	var rays: Control
	if rpic != null:
		var rr := TextureRect.new()
		rr.texture = rpic
		rr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rays = rr
	else:
		rays = load("res://scripts/victory_fx.gd").new()
		rays.center_k = Vector2(0.5, 0.55)
	rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg_nudge(rays, re)
	hdr.add_child(rays)
	var cv := VBoxContainer.new()
	cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 0)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var te := PageCfg.part(PL, "title")
	var tpic := PageCfg.tex(String(te.get("pic", "")))
	if tpic != null:
		var tr := TextureRect.new()
		tr.texture = tpic
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.custom_minimum_size = Vector2(0, float(te.get("h", 56)))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(_pg_place(tr, te))
	else:
		var t1: Label = lbl(PageCfg.text(PL, "title", "LEVEL UP"), 24, Color("#fbe9c4"), F_HEAD_B, false)
		t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t1.add_theme_color_override("font_outline_color", Color("#3a1d10"))
		t1.add_theme_constant_override("outline_size", 6)
		if String(te.get("col", "")) != "":
			t1.add_theme_color_override("font_color", Color(String(te["col"])))
		cv.add_child(_pg_place(t1, te))
	var num: Label = lbl(str(lv), 84, Color("#f5c451"), F_HEAD_B, false)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.add_theme_color_override("font_outline_color", Color("#3a1d10"))
	num.add_theme_constant_override("outline_size", 10)
	num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	num.add_theme_constant_override("shadow_offset_y", 4)
	var ne := PageCfg.part(PL, "number")
	if String(ne.get("col", "")) != "":
		num.add_theme_color_override("font_color", Color(String(ne["col"])))
	if String(ne.get("text", "")) != "":
		num.text = String(ne["text"]).replace("{lv}", str(lv))
	cv.add_child(_pg_place(num, ne))
	hdr.add_child(cv)
	_pg_add(PL, "rays", hdr)
	var wl: Label = lbl("Welcome to level %d, %s!" % [lv, String(Data.S["name"])], 17, Color.WHITE, F_BODY)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var wle := PageCfg.part(PL, "welcome")
	if String(wle.get("text", "")) != "":
		wl.text = String(wle["text"]).replace("{lv}", str(lv)).replace("{name}", String(Data.S["name"]))
	if String(wle.get("col", "")) != "":
		wl.add_theme_color_override("font_color", Color(String(wle["col"])))
	_pg_add(PL, "welcome", _pg_place(wl, wle))
	# whatever opens at this level (talent points come from commander levels now, Yahya Dec 19)
	var rows := []
	rows.append_array(_lv_unlocks(lv))
	var rwe := PageCfg.part(PL, "rows")
	for rw in rows:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _dq_card("#3a2712", "#c9973c", 8))
		_pg_row(pc, rwe)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ip := String(rw[0])
		if ip.begins_with("sticker:"):
			for sn in ip.trim_prefix("sticker:").split(","):
				var sk: StickerView = StickerView.new().setup(sn, 60.0)
				sk.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h.add_child(sk)
		elif ip != "" and ResourceLoader.exists(ip):
			var ic := img(ip, 44)
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ic)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l1 := lbl(String(rw[1]), 16, DQ_GOLD, F_BODY)
		var l2 := lbl(String(rw[2]), 13, DQ_CREAM, F_BODY)
		if String(rwe.get("col", "")) != "":
			l1.add_theme_color_override("font_color", Color(String(rwe["col"])))
		v.add_child(l1)
		v.add_child(l2)
		h.add_child(v)
		pc.add_child(h)
		add(_pg_place(pc, rwe))
	_pg_extras(PL, "rows")
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	var bw := minf(w - 40.0, 300.0)
	# the chest still waits on the victory page, so Continue goes back there
	var cb := btn("Continue", v_result, "gold")
	cb.custom_minimum_size = Vector2(bw, 52)
	cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ce := PageCfg.part(PL, "continue")
	_pg_btn(cb, ce)
	bv.add_child(_pg_place(cb, ce))
	add(bv)
	_pg_extras(PL, "continue")
	_pg_extras(PL, "end")
