class_name PageCfg
## Yahya's page designs, made in the Rig Editor's "Pages" window (tools/page_editor.gd)
## and saved in scripts/page_edits.gd. Every page falls back to the game's own look,
## so an empty file changes nothing.
##   daily    the Daily rewards window (v_quests)
##   levelup  the new-level welcome page (v_levelup)
##   xpbar    the level (XP) bar on the lobby's profile card
## A page: {frame, frame_m, bg, bg_a, width, parts {key: part}, extra [button]}
## A part: {hide, x, y, k (size), text, col, pic, pic2, pic3, icon, snd, tap, idle}
## An extra button: a part plus {text, go (where it leads), after (part key), w, h}

const EDITS_PATH := "res://scripts/page_edits.gd"
const ART := "res://assets/art/pages/"

## The parts of each page that can be changed, in page order: [key, name, kind].
## kinds: pic (a picture), btn (a button), title (a section title), text (a line),
## row (a card row), tiles (the login day tiles), box (a block, move/size/hide only)
const PARTS := {
	"daily": [
		["header", "Crown title picture", "pic"],
		["close", "Close button (coin)", "btn"],
		["event", "Event card", "box"],
		["login_title", "\"Login Reward\" title", "title"],
		["days", "Login day tiles", "tiles"],
		["claim", "Claim day button", "btn"],
		["wait", "\"Come back tomorrow\" line", "text"],
		["quests_title", "\"Daily Quests\" title", "title"],
		["quest_rows", "Quest rows", "row"],
		["bonus", "Bonus rune line", "text"],
		["gold_title", "\"Free Gold\" title", "title"],
		["ad_row", "Watch-ad gold row", "row"],
		["watch", "Watch button", "btn"],
	],
	"levelup": [
		["rays", "Light rays behind the number", "pic"],
		["title", "\"LEVEL UP\" words", "title"],
		["number", "Big level number", "text"],
		["welcome", "Welcome line", "text"],
		["rows", "Reward rows", "row"],
		["continue", "Continue button", "btn"],
	],
	"xpbar": [],
}
const PAGE_NAMES := {"daily": "Daily rewards", "levelup": "Level-up page", "xpbar": "Level (XP) bar"}

## Where an extra button can lead: [name, main.gd function].
const GO := [["Close the page", "close_win"], ["Battle", "_pg_battle"], ["Hero", "v_hero"], ["Smith", "_open_smith"],
	["Shop", "_open_shop"], ["Skills", "v_skills"], ["Armory", "v_weapons"], ["Daily rewards", "v_quests"],
	["Map", "v_map"], ["Arena", "v_arena"], ["Store", "_open_treasury"],
	["Style", "v_wardrobe"], ["Chat", "v_chat"], ["Settings", "v_settings"]]

## Press effects (ButtonFx.TAP) and looping effects (ButtonFx.IDLE) a button can wear.
const TAPS := ["", "squash", "jelly", "pop", "sink", "shine", "ripple", "shake", "coins", "stars", "flash",
	"wiggle", "ring", "stamp", "flip", "slash", "lift", "roll", "spring", "dip"]
const IDLES := ["", "glow", "beat", "bob", "border", "flicker", "rainbow", "embers", "sparkle", "breathe"]

static var _e = null
static var _tex := {}

## The edits in use. The editor passes its unsaved ones with use().
static func edits() -> Dictionary:
	if _e == null:
		_e = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				_e = (sc.get_script_constant_map().get("E", {}) as Dictionary).duplicate(true)
	return _e

static func use(e: Dictionary) -> void:
	_e = e
	_tex.clear()

static func forget() -> void:
	_e = null
	_tex.clear()

static func page(p: String) -> Dictionary:
	return edits().get(p, {})

static func part(p: String, key: String) -> Dictionary:
	return page(p).get("parts", {}).get(key, {})

static func extras(p: String) -> Array:
	return page(p).get("extra", [])

## A part's text, or the game's own when Yahya left it empty.
static func text(p: String, key: String, def: String) -> String:
	var t := String(part(p, key).get("text", ""))
	return def if t == "" else t

## A picture by res:// path: imported when Godot has seen it, read straight from
## the file otherwise (a picture just added in the Rig Editor). null when missing.
static func tex(path: String) -> Texture2D:
	if EditIO.has_override(path):  # saved in the iPad editor (web build)
		return EditIO.tex(path)
	if path == "":
		return null
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	elif FileAccess.file_exists(path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null and not im.is_empty():
			t = ImageTexture.create_from_image(im)
	_tex[path] = t
	return t

## A sound by res:// path (mp3, ogg or wav), read the same way.
static func stream(path: String) -> AudioStream:
	if path == "":
		return null
	if EditIO.has_override(path):  # saved in the iPad editor (web build)
		return EditIO.sound(path)
	if ResourceLoader.exists(path):
		return load(path)
	if not FileAccess.file_exists(path):
		return null
	var ext := path.get_extension().to_lower()
	if ext == "mp3":
		var s := AudioStreamMP3.new()
		s.data = FileAccess.get_file_as_bytes(path)
		return s
	if ext == "ogg":
		return AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
	return null

## Play a page sound once (honours the game's sound switch).
static func play(path: String) -> void:
	if path == "" or not Data.sound_on:
		return
	var s := stream(path)
	if s == null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var pl := AudioStreamPlayer.new()
	pl.stream = s
	tree.root.add_child(pl)
	pl.finished.connect(pl.queue_free)
	pl.play()

## A 9-slice picture: the corners keep their size, the middle stretches.
static func plate(path: String, m: int, tile := false) -> StyleBoxTexture:
	var t := tex(path)
	if t == null:
		return null
	var st := StyleBoxTexture.new()
	st.texture = t
	if tile:
		# the edges repeat (whole pieces) instead of stretching, so studs keep their shape
		st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	var mm := clampi(m, 0, int(minf(t.get_width(), t.get_height()) / 2.0) - 1)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		st.set_texture_margin(side, mm)
		st.set_content_margin(side, maxf(8.0, mm * 0.6))
	return st
