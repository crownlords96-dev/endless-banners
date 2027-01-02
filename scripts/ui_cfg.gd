class_name UiCfg
## Yahya's button changes for the main page (lobby) and the Settings window,
## made in the Rig Editor's "Buttons page..." (tools/ui_editor.gd) and saved in
## scripts/ui_edits.gd. Everything falls back to the game's own look, so an
## empty file changes nothing.
##
## E = {page: {key: spec}}   page "lobby" or "settings"
##   key "_panel" (lobby only): {dx, dy, w, cols}  move / widen the whole menu
##   any button key: {
##     hide      true = not shown
##     text      new words on the button ("" = the game's own)
##     dx, dy    move it by this many pixels (screen is 720 x 405)
##     w, h      its size (0 = the game's own)
##     fs        text size; tc text colour; oc outline colour
##     skin      gold plate tinted (ShopCfg.SKINS names) ; "pic" = own picture ; "flat" = drawn style
##     pic       res:// picture for skin "pic" (9-slice, corners pm px kept)
##     pic_p     picture while pressed (optional)
##     flat      {bg, bg_p, border, bw, radius, shadow, ss}  for skin "flat" (from Gemini)
##     icon      res:// picture that replaces the icon (or adds one to a button without)
##     is        icon size; ip icon place "left" | "right" | "top"
##     tap, idle, enter   ButtonFx effects ("none" = no tap effect)
##     snd       a game sound name (Sfx) or a res:// MP3/OGG/WAV ; db its loudness
##   }

const EDITS_PATH := "res://scripts/ui_edits.gd"
const PAGES := {"lobby": "Main page (lobby)", "settings": "Settings window"}
## The main page's menu: [icon, label, main.gd function]. Labels are what the
## lessons look for: a button renamed here still answers to its old name.
const LOBBY_MENU := [
	["res://assets/icons/hero_tab.png", "Hero", "v_hero"],
	["res://assets/icons/smith_tab.png", "Smith", "_open_smith"],
	["res://assets/icons/shop_tab.png", "Shop", "_open_shop"],
	["res://assets/icons/skill_tree.png", "Skills", "v_commanders"],
	["res://assets/icons/armory.png", "Armory", "v_weapons"],
	["res://assets/icons/daily.png", "Daily", "v_quests"],
	["res://assets/art/tavern/chest_gold.png", "Tavern", "v_tavern"],
	["res://assets/art/events/badge_star.png", "Pass", "v_pass"],
	["res://assets/icons/map.png", "Map", "v_map"],
	["res://assets/icons/arena.png", "Arena", "v_arena"],
	["res://assets/art/arena/icon_event.png", "Weekend", "v_weekend"],
	["res://assets/icons/event.png", "Event", "v_quests"],
	["res://assets/icons/daily.png", "Tasks", "_daily_tasks_open"],
	["res://assets/icons/store.png", "Store", "_open_treasury"],
	["res://assets/icons/style.png", "Style", "v_wardrobe"],
	["res://assets/icons/chat_side.png", "Chat", "v_chat"],
	["res://assets/icons/event.png", "Mail", "v_mail"],
]

## Settings window buttons: [key, what it says in the game].
const SETTINGS := [["sound", "Sound: On/Off"], ["vib", "Vibration: On/Off"], ["stats", "Usage stats: On/Off"],
	["swap", "Swap left and right"], ["move", "Move buttons"], ["reset", "Reset layout"], ["done", "Done"]]
## On/Off switches keep their state after new words ("Music: On").
const SWITCHES := ["sound", "vib", "stats"]
const TAPS := ["", "none", "squash", "jelly", "pop", "sink", "shine", "ripple", "shake", "coins", "stars",
	"flash", "wiggle", "ring", "stamp", "flip", "slash", "lift", "roll", "spring", "dip"]
## no falling buttons (Yahya, Dec 12): "drop" is left out
const IDLES := ["", "glow", "beat", "bob", "border", "flicker", "rainbow", "embers", "sparkle", "breathe"]
const ENTERS := ["", "slide", "popin", "bounce", "rise"]
const SOUNDS := ["", "click", "coin", "gem", "loot", "learn", "anvil", "heal", "block", "warn", "win", "swing", "dodge"]
## Fields a pasted Gemini style may set (anything else is ignored).
const STYLE_KEYS := ["text", "w", "h", "fs", "tc", "oc", "skin", "flat", "is", "ip", "tap", "idle", "enter", "snd", "db", "dx", "dy"]
const FLAT_KEYS := ["bg", "bg_p", "border", "bw", "radius", "shadow", "ss"]

static var _e = null
static var _snd := ""      # the custom sound of the button being pressed
static var _snd_db := 0.0
static var _snd_at := -9.0

static func edits() -> Dictionary:
	if _e == null:
		_e = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				_e = (sc.get_script_constant_map().get("E", {}) as Dictionary).duplicate(true)
	return _e

## The Buttons page passes its unsaved edits here for the preview.
static func use(e: Dictionary) -> void:
	_e = e

static func forget() -> void:
	_e = null

static func spec(page: String, key: String) -> Dictionary:
	return edits().get(page, {}).get(key, {})

static func hidden(page: String, key: String) -> bool:
	return bool(spec(page, key).get("hide", false))

static func panel(page: String) -> Dictionary:
	return spec(page, "_panel")

## The button's words: its own, or the new ones (On/Off switches keep their state).
static func text(page: String, key: String, def: String) -> String:
	var t := String(spec(page, key).get("text", ""))
	if t == "":
		return def
	if page == "settings" and key in SWITCHES and def.contains(":"):
		return t + ":" + def.get_slice(":", 1)
	return t

## A picture from the game or one the Rig Editor just copied in (not imported yet).
static func tex(path: String) -> Texture2D:
	if EditIO.has_override(path):  # saved in the iPad editor (web build)
		return EditIO.tex(path)
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Texture2D:
			return r
	if FileAccess.file_exists(path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null and not im.is_empty():
			return ImageTexture.create_from_image(im)
	return null

static func plate(name: String, mx: int, my: int) -> StyleBoxTexture:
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

## Yahya's own Gemini button pictures (Dec 17): frame and icon are one picture,
## the game writes the name on its empty name plate. A missing picture keeps the
## gold plate look. Files: assets/art/buttons/<name>.png (tools/button_from_gemini.py).
const ART_DIR := "res://assets/art/buttons/"
## Menu label -> picture name, where they differ.
const ART_NAME := {"Shop": "merchant"}
## Where the name plate starts on the wide menu pictures (share of the width).
const ART_TEXT_X := 0.34
## ... and how much of the right end is frame (ribbons, caps).
const ART_TEXT_R := 0.18
## Each picture's own name plate: [left, right] share of the width that is frame,
## then optionally [top, bottom] share of the height around the plate.
const ART_PLATE := {"Hero": [0.34, 0.18], "Smith": [0.27, 0.08], "Shop": [0.28, 0.04, 0.3],
	"Skills": [0.33, 0.07, 0.15], "Armory": [0.42, 0.11], "Daily": [0.37, 0.09], "Map": [0.31, 0.04, 0.06],
	"Arena": [0.36, 0.1], "Event": [0.41, 0.14, 0.0, 0.09], "Store": [0.31, 0.06, 0.15],
	"Tavern": [0.24, 0.085, 0.23], "Style": [0.6, 0.04], "Weekend": [0.31, 0.05, 0.25, 0.28]}

static func art(label: String) -> Texture2D:
	return tex(ART_DIR + String(ART_NAME.get(label, label.to_lower())) + ".png")

## A whole-picture skin: normal, and darker + 2 px lower while pressed.
static func art_skin(b: Button, t: Texture2D, ml: float, mt := 0.0, mr := 6.0, mb := 0.0) -> void:
	var n := StyleBoxTexture.new()
	n.texture = t
	n.content_margin_left = ml
	n.content_margin_top = mt
	n.content_margin_right = mr
	n.content_margin_bottom = mb
	var p := n.duplicate() as StyleBoxTexture
	p.modulate_color = Color(0.82, 0.78, 0.74)
	p.expand_margin_top = -2
	p.expand_margin_bottom = 2
	for k in ["normal", "focus", "hover"]:
		b.add_theme_stylebox_override(k, n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)

## The icon stays on the button (the lessons find buttons by name + icon) but the
## picture already shows it, so it is drawn invisible and 1 px wide.
static func hide_icon(b: Button) -> void:
	b.add_theme_constant_override("icon_max_width", 1)
	b.add_theme_constant_override("h_separation", 0)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color", "icon_disabled_color"]:
		b.add_theme_color_override(k, Color(1, 1, 1, 0))

## The gold lobby menu button's own look (icon left, white words on the lit plate).
static func lobby_look(b: Button, icon: String, label: String, font: Font) -> void:
	b.icon = tex(icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = label
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_constant_override("h_separation", 6)
	if font != null:
		b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 16)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color("#6a3c00"))
	b.add_theme_constant_override("outline_size", 5)
	var n := plate("btn_plate_lit", 24, 18)
	n.content_margin_left = 10
	n.content_margin_top = 2
	n.content_margin_bottom = 4
	var p := plate("btn_plate_pressed", 24, 18)
	p.content_margin_left = 10
	for k in ["normal", "focus", "hover"]:
		b.add_theme_stylebox_override(k, n)
	b.add_theme_stylebox_override("pressed", p)
	b.custom_minimum_size = Vector2(115, 31)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := art(label)
	if t != null:
		var h := clampf(115.0 * t.get_height() / maxf(1.0, t.get_width()), 20.0, 48.0)
		b.custom_minimum_size = Vector2(115, h)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # a taller neighbour must not stretch it
		var pl: Array = ART_PLATE.get(label, [ART_TEXT_X, ART_TEXT_R])
		var mt := h * float(pl[2]) if pl.size() > 2 else 0.0
		var mb := h * float(pl[3]) if pl.size() > 3 else 0.0
		art_skin(b, t, 115.0 * float(pl[0]), mt, 115.0 * float(pl[1]), mb)
		hide_icon(b)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 14)

## The big BATTLE button's own look.
static func battle_look(b: Button, font: Font) -> void:
	b.text = "BATTLE"
	if font != null:
		b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color("#7a4a00"))
	b.add_theme_constant_override("outline_size", 7)
	var ys := plate("btn_plate_lit", 24, 18)
	for k in ["normal", "focus", "hover"]:
		b.add_theme_stylebox_override(k, ys)
	b.add_theme_stylebox_override("pressed", plate("btn_plate_pressed", 24, 18))
	b.custom_minimum_size = Vector2(0, 52)
	var t := art("Battle")
	if t != null:
		# the word sits on the red plate, between the crossed swords, under the lion
		var bh := clampf(236.0 * t.get_height() / maxf(1.0, t.get_width()), 52.0, 80.0)
		art_skin(b, t, 236.0 * 0.16, bh * 0.12, 236.0 * 0.16, 0)
		b.custom_minimum_size = Vector2(0, bh)

## The round Chat button in the lobby's bottom-left corner (Yahya, Dec 17).
## With his picture: the word sits on the ribbon at the bottom. Without: a gold plate.
static func chat_look(b: Button, icon: String, font: Font) -> void:
	round_look(b, icon, "Chat", font)

## A round corner button (Chat, Mail): Yahya's picture with the name on its ribbon.
static func round_look(b: Button, icon: String, label: String, font: Font) -> void:
	lobby_look(b, icon, label, font)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var t := art(label)
	if t != null:
		art_skin(b, t, 4, 44, 4, 2)
		hide_icon(b)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size = Vector2(64, 64)
	else:
		b.custom_minimum_size = Vector2(92, 36)  # small gold plate until the round picture comes
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.add_theme_font_size_override("font_size", 14)

## Put Yahya's changes on a button the game just built. Returns what to add to
## the menu: the button itself, or a holder that moves it (dx, dy).
## The caller checks hidden() first. rename false: the caller already used text().
static func apply(b: Button, page: String, key: String, rename := true) -> Control:
	var s := spec(page, key)
	if s.is_empty():
		return b
	var t := String(s.get("text", ""))
	if t != "" and rename:
		# lessons find menu buttons by their old name
		b.set_meta("ui_name", b.text)
		b.text = text(page, key, b.text)
	if int(s.get("fs", 0)) > 0:
		b.add_theme_font_size_override("font_size", int(s["fs"]))
		b.set_meta("hs", true)  # main: don't rescale this size
	if String(s.get("tc", "")) != "":
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, Color(String(s["tc"])))
	if String(s.get("oc", "")) != "":
		b.add_theme_color_override("font_outline_color", Color(String(s["oc"])))
		if b.get_theme_constant("outline_size") <= 0:
			b.add_theme_constant_override("outline_size", 5)
	_skin(b, s)
	if String(s.get("icon", "")) != "":
		var it := tex(String(s["icon"]))
		if it != null:
			# a new icon on a button without one keeps its own width (icon_max_width)
			if b.icon == null:
				b.expand_icon = false
			b.icon = it
			if b.get_theme_constant("icon_max_width") <= 0:
				b.add_theme_constant_override("icon_max_width", 24)
			b.add_theme_constant_override("h_separation", 6)
	if b.icon != null:
		if int(s.get("is", 0)) > 0:
			b.add_theme_constant_override("icon_max_width", int(s["is"]))
		match String(s.get("ip", "")):
			"right":
				b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"top":
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			"left":
				b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var w := float(s.get("w", 0))
	var h := float(s.get("h", 0))
	if w > 0 or h > 0:
		b.custom_minimum_size = Vector2(w if w > 0 else b.custom_minimum_size.x, h if h > 0 else b.custom_minimum_size.y)
		if w > 0:
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tap := String(s.get("tap", ""))
	var idle := String(s.get("idle", ""))
	if tap != "" or idle != "" or String(s.get("enter", "")) != "":
		ButtonFx.style(b, tap, idle, String(s.get("enter", "")))
	var snd := String(s.get("snd", ""))
	if snd != "":
		var db := float(s.get("db", 0))
		b.button_down.connect(func():
			_snd = snd
			_snd_db = db
			_snd_at = Time.get_ticks_msec() / 1000.0)
	var dx := int(s.get("dx", 0))
	var dy := int(s.get("dy", 0))
	if dx == 0 and dy == 0:
		return b
	# a holder with negative margins moves the button without changing the menu
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", dx)
	m.add_theme_constant_override("margin_right", -dx)
	m.add_theme_constant_override("margin_top", dy)
	m.add_theme_constant_override("margin_bottom", -dy)
	m.size_flags_horizontal = b.size_flags_horizontal
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(b)
	return m

static func _skin(b: Button, s: Dictionary) -> void:
	var sk := String(s.get("skin", ""))
	if sk == "" or sk == "gold":
		return
	if sk == "pic":
		var pt := tex(String(s.get("pic", "")))
		if pt == null:
			return
		var mg := int(s.get("pm", 16))
		var n := StyleBoxTexture.new()
		n.texture = pt
		n.texture_margin_left = mg
		n.texture_margin_right = mg
		n.texture_margin_top = mg
		n.texture_margin_bottom = mg
		n.content_margin_left = 10
		n.content_margin_right = 10
		var p := n.duplicate() as StyleBoxTexture
		var pp := tex(String(s.get("pic_p", "")))
		if pp != null:
			p.texture = pp
		else:
			p.modulate_color = Color(0.8, 0.8, 0.8)
		for k in ["normal", "focus", "hover"]:
			b.add_theme_stylebox_override(k, n)
		b.add_theme_stylebox_override("pressed", p)
		_drop_shine(b)
		return
	if sk == "flat":
		var f: Dictionary = s.get("flat", {})
		var n := StyleBoxFlat.new()
		n.bg_color = Color(String(f.get("bg", "#8a5a1c")))
		n.border_color = Color(String(f.get("border", "#f2c35a")))
		n.set_border_width_all(int(f.get("bw", 2)))
		n.set_corner_radius_all(int(f.get("radius", 10)))
		if String(f.get("shadow", "")) != "":
			n.shadow_color = Color(String(f["shadow"]))
			n.shadow_size = int(f.get("ss", 4))
			n.shadow_offset = Vector2(0, 2)
		n.content_margin_left = 10
		n.content_margin_right = 10
		n.content_margin_top = 4
		n.content_margin_bottom = 4
		var p := n.duplicate() as StyleBoxFlat
		p.bg_color = Color(String(f["bg_p"])) if String(f.get("bg_p", "")) != "" else n.bg_color.darkened(0.2)
		for k in ["normal", "focus", "hover"]:
			b.add_theme_stylebox_override(k, n)
		b.add_theme_stylebox_override("pressed", p)
		_drop_shine(b)
		return
	# a tinted gold plate, like the store's button skins
	if not ShopCfg.SKINS.has(sk):
		return
	var tint: Color = ShopCfg.SKINS[sk][1]
	for k in ["normal", "focus", "hover", "pressed"]:
		var st = b.get_theme_stylebox(k)
		if st is StyleBoxTexture:
			var c := (st as StyleBoxTexture).duplicate() as StyleBoxTexture
			c.modulate_color = tint * (0.85 if k == "pressed" else 1.0)
			b.add_theme_stylebox_override(k, c)
	if String(s.get("tc", "")) == "":
		var ink: Color = ShopCfg.SKINS[sk][2]
		if ink.get_luminance() < 0.5:
			b.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.0))

static func _drop_shine(b: Button) -> void:
	for c in b.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("gold_shine.gd"):
			c.queue_free()

## The press sound: the pressed button's own (set on button_down), else the click.
static func click() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _snd != "" and now - _snd_at < 1.5:
		var s := _snd
		_snd = ""
		play(s, _snd_db)
		return
	_snd = ""
	Sfx.play("click")

static func play(snd: String, db := 0.0) -> void:
	if snd.begins_with("res://"):
		var st := VoiceLines.stream(snd)
		if st != null:
			Sfx.play_stream(st, db)
	else:
		Sfx.play(snd)

## Turn Gemini's reply into button settings: the JSON object inside it, only
## the fields a button understands. Returns {} and an error in "_err" if none.
static func from_gemini(reply: String) -> Dictionary:
	var a := reply.find("{")
	var z := reply.rfind("}")
	if a < 0 or z <= a:
		return {"_err": "No { ... } found. Paste Gemini's whole answer."}
	var j = JSON.parse_string(reply.substr(a, z - a + 1))
	if not (j is Dictionary):
		return {"_err": "That is not valid JSON. Ask Gemini to answer with the JSON only."}
	var out := {}
	for k in STYLE_KEYS:
		if not j.has(k):
			continue
		var v = j[k]
		match k:
			"flat":
				if v is Dictionary:
					var f := {}
					for fk in FLAT_KEYS:
						if v.has(fk):
							f[fk] = int(v[fk]) if fk in ["bw", "radius", "ss"] else _col(v[fk])
					out["flat"] = f
					out["skin"] = "flat"
			"w", "h", "fs", "is", "dx", "dy":
				out[k] = clampi(int(v), -400, 720)
			"db":
				out[k] = clampf(float(v), -30.0, 10.0)
			"tc", "oc":
				out[k] = _col(v)
			"tap":
				if String(v) in TAPS: out[k] = String(v)
			"idle":
				if String(v) in IDLES: out[k] = String(v)
			"enter":
				if String(v) in ENTERS: out[k] = String(v)
			"snd":
				if String(v) in SOUNDS: out[k] = String(v)
			"ip":
				if String(v) in ["left", "right", "top"]: out[k] = String(v)
			"skin":
				if String(v) in ["gold", "flat"] or ShopCfg.SKINS.has(String(v)): out[k] = String(v)
			_:
				out[k] = String(v).left(40)
	if out.is_empty():
		return {"_err": "Gemini's JSON has none of the button fields."}
	return out

static func _col(v) -> String:
	var s := String(v).strip_edges()
	if not s.begins_with("#"):
		s = "#" + s
	return s if Color.html_is_valid(s) else "#ffffff"
