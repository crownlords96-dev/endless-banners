class_name Backdrops
extends RefCounted
## Painted pixel-art backgrounds for duels, one picked at random per duel.
## Each picture (assets/art/backdrops/<id>.png, 320x240) has a flat ground
## strip at the bottom: its "floor" row (0..1 of the height, where the
## ground starts) is lined up with the battle's ground line, and the ground below the picture is filled with
## the picture's own ground colours. Boss dungeons keep their own drawing.

const DIR := "res://assets/art/backdrops/%s.png"
# id, floor line (fraction of the height), ground colour, darker ground colour,
# wind strength over that ground (hair, capes, thrown weapons); mat = what
# the ground is made of (battle.GROUND: dust, debris and cracks of a ground hit)
const LIST := [
	{"id": "dusk_ruins", "mat": "grass", "floor": 0.80, "g": "#2f4a58", "d": "#1d2d36", "wind": 0.5},
	{"id": "moon_city", "mat": "sand", "floor": 0.79, "g": "#c9764b", "d": "#7c492e", "wind": 0.35},
	{"id": "old_town", "mat": "grass", "floor": 0.77, "g": "#a48c85", "d": "#655652", "wind": 0.25},
	{"id": "golden_villa", "mat": "dirt", "floor": 0.80, "g": "#9f6a33", "d": "#62411f", "wind": 0.3},
	{"id": "night_market", "mat": "stone", "floor": 0.79, "g": "#64626c", "d": "#3e3c42", "wind": 0.15},
	{"id": "castle_gate", "mat": "stone", "floor": 0.82, "g": "#a9938b", "d": "#685b56", "wind": 0.55},
	{"id": "bazaar_day", "mat": "stone", "floor": 0.80, "g": "#dec4b8", "d": "#897972", "wind": 0.3},
	{"id": "frost_pass", "mat": "snow", "floor": 0.84, "g": "#a3b4d9", "d": "#656f86", "wind": 0.9},
	{"id": "castle_town", "mat": "stone", "floor": 0.85, "g": "#b3a07f", "d": "#7d6d55", "wind": 0.35},
	# the Arena's colosseum (Yahya, Dec 14: 10 Gemini layers + 20 effects).
	# Its own layer list, back to front: [file, camera follow, options];
	# "crowd" layers are people only (cut in strips that fill the empty
	# stands seat by seat as the duel goes on, and bob / jump when it cheers)
	{"id": "colosseum", "arena": true, "mat": "sand", "floor": 0.855, "g": "#d6a65e", "d": "#8a6234", "wind": 0.3,
		"layers": [["sky", 0.05], ["far", 0.15], ["ring", 0.3], ["stands", 0.45],
			["crowd_far", 0.45, {"crowd": 0}], ["crowd_mid", 0.45, {"crowd": 1}], ["crowd_near", 0.45, {"crowd": 2}],
			["gates", 0.75], ["near", 1.0]]},
]

# ---- life in the backdrops (Yahya, Dec 13: "alive" battle backgrounds) ----
# Per picture, in its own 320x240 pixels: lights that flicker (glow: centre,
# radius, strength, colour), waterfalls and fountains that flow, a moon that
# glows; plus the weather drifting over the whole view and birds in the sky.
# "l" = which layer the detail sits on once Gemini layers exist (0 sky,
# 1 far, 2 mid, 3 near); with the single picture everything sits on it.
const LIFE := {
	"dusk_ruins": {"wx": ["stars", "fireflies"], "birds": [Rect2(150, 20, 170, 40), "#2a2350", 2],
		"stars": Rect2(0, 0, 320, 70)},
	"moon_city": {"wx": ["embers"], "birds": [Rect2(40, 30, 280, 60), "#3a1c3c", 3],
		"fx": [{"k": "moon", "p": Vector2(232, 60), "r": 38.0, "l": 0},
			{"k": "glow", "p": Vector2(168, 150), "r": 7.0, "a": 0.5, "l": 1},
			{"k": "glow", "p": Vector2(254, 146), "r": 6.0, "a": 0.45, "l": 1},
			{"k": "glow", "p": Vector2(130, 132), "r": 6.0, "a": 0.4, "l": 1},
			{"k": "glow", "p": Vector2(200, 128), "r": 5.0, "a": 0.4, "l": 1}]},
	"old_town": {"wx": ["pollen"], "birds": [Rect2(80, 10, 240, 50), "#3a4660", 3]},
	"golden_villa": {"wx": ["leaves", "pollen"], "birds": [Rect2(160, 20, 160, 40), "#4a3a2a", 2]},
	"night_market": {"wx": ["stars", "fireflies"], "stars": Rect2(60, 0, 260, 40),
		"fx": [{"k": "moon", "p": Vector2(132, 22), "r": 10.0, "l": 0},
			{"k": "glow", "p": Vector2(45, 95), "r": 9.0, "a": 0.6, "l": 3},
			{"k": "glow", "p": Vector2(95, 112), "r": 8.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(118, 92), "r": 8.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(165, 102), "r": 8.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(215, 106), "r": 8.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(247, 96), "r": 8.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(280, 100), "r": 9.0, "a": 0.6, "l": 3},
			{"k": "glow", "p": Vector2(102, 166), "r": 10.0, "a": 0.5, "l": 3},
			{"k": "glow", "p": Vector2(252, 166), "r": 10.0, "a": 0.5, "l": 3}]},
	"castle_gate": {"wx": ["leaves"], "birds": [Rect2(180, 0, 140, 40), "#4a4a5a", 3],
		"fx": [{"k": "anim", "name": "banner", "rect": Rect2(170, 76, 37, 62), "fps": 7.0, "l": 3},
			{"k": "anim", "name": "torch", "rect": Rect2(14, 109, 14, 30), "fps": 9.0, "l": 3},
			{"k": "anim", "name": "torch", "rect": Rect2(132.6, 109, 14, 30), "fps": 9.0, "l": 3},
{"k": "glow", "p": Vector2(16, 116), "r": 9.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(138, 116), "r": 9.0, "a": 0.55, "l": 3}]},
	"bazaar_day": {"wx": ["pollen"], "birds": [Rect2(0, 0, 320, 35), "#3a4660", 3],
		"fx": [{"k": "fountain", "p": Vector2(215, 140), "l": 3}]},
	# Yahya's seamless Gemini panorama (Dec 14): positions in near-layer pixels (560 x 240)
	"castle_town": {"wx": ["pollen"], "birds": [Rect2(0, 10, 560, 40), "#4a4a5a", 3],
		"fx": [{"k": "anim", "name": "banner", "rect": Rect2(148, 115, 28, 42), "fps": 7.0, "l": 3},
			{"k": "anim", "name": "bannerR", "rect": Rect2(335, 117, 28, 38), "fps": 7.0, "l": 3},
			{"k": "anim", "name": "torch", "rect": Rect2(16.7, 145, 12, 21), "fps": 9.0, "l": 3},
			{"k": "anim", "name": "torch", "rect": Rect2(95.7, 146, 12, 21), "fps": 9.0, "l": 3},
			{"k": "anim", "name": "torch", "rect": Rect2(526.3, 144, 12, 21), "fps": 9.0, "l": 3},
			{"k": "anim", "name": "smoke", "rect": Rect2(250, 58, 16, 14), "fps": 5.0, "l": 3},
			{"k": "anim", "name": "smoke", "rect": Rect2(364, 52, 16, 14), "fps": 5.0, "l": 3},
			{"k": "glow", "p": Vector2(25, 154), "r": 9.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(104, 155), "r": 9.0, "a": 0.55, "l": 3},
			{"k": "glow", "p": Vector2(535, 153), "r": 9.0, "a": 0.55, "l": 3}]},
	# positions in near-layer pixels once Yahya's pictures are cut (240 high);
	# banner / brazier / cheer anims get placed on their painted twins then
	"colosseum": {"wx": ["dust", "confetti", "roses", "fireworks", "streamers", "embers"],
		# Yahya's Gemini layers (Dec 14), each in its own layer's pixels
		# (240 high; tools/build_colosseum.py): the layers are painted with
		# nothing moving, every banner, flame and torch below is his sheet
		"birds": [Rect2(0, 0, 720, 30), "#f4eee0", 4],
		"fx": [{"k": "rays", "n": 4, "w": 271.0, "l": 2},
			{"k": "walkers", "rect": Rect2(0, 92, 603, 60), "l": 3},
			{"k": "sparkle", "rect": Rect2(0, 112, 350, 55), "l": 6},
			# the popcorn seller pushing his cart along the front row
			{"k": "vendor", "rect": Rect2(0, 166, 350, 0), "l": 6},
			# fire in the empty bowls on the gate pillars
			{"k": "anim", "name": "brazier", "rect": Rect2(38.2, 94, 16, 21), "fps": 9.0, "l": 7},
			{"k": "anim", "name": "brazier", "rect": Rect2(111.5, 94, 16, 21), "fps": 9.0, "l": 7},
			{"k": "anim", "name": "brazier", "rect": Rect2(296.7, 94, 16, 21), "fps": 9.0, "l": 7},
			{"k": "anim", "name": "brazier", "rect": Rect2(355.5, 94, 16, 21), "fps": 9.0, "l": 7},
			{"k": "glow", "p": Vector2(46, 104), "r": 12.0, "a": 0.5, "l": 7},
			{"k": "glow", "p": Vector2(119.5, 104), "r": 12.0, "a": 0.5, "l": 7},
			{"k": "glow", "p": Vector2(304.7, 104), "r": 12.0, "a": 0.5, "l": 7},
			{"k": "glow", "p": Vector2(363.5, 104), "r": 12.0, "a": 0.5, "l": 7},
			# banners on the arena wall, torches on its bare pillars
			{"k": "anim", "name": "banner", "rect": Rect2(94, 165, 24, 24), "fps": 7.0, "l": 8},
			{"k": "anim", "name": "banner", "rect": Rect2(235, 165, 24, 24), "fps": 7.0, "l": 8},
			{"k": "anim", "name": "banner", "rect": Rect2(376, 165, 24, 24), "fps": 7.0, "l": 8},
			{"k": "anim", "name": "torch", "rect": Rect2(207, 167, 10, 20), "fps": 9.0, "l": 8},
			{"k": "anim", "name": "torch", "rect": Rect2(348, 167, 10, 20), "fps": 9.0, "l": 8},
			{"k": "glow", "p": Vector2(214, 170), "r": 9.0, "a": 0.5, "l": 8},
			{"k": "glow", "p": Vector2(355, 170), "r": 9.0, "a": 0.5, "l": 8},
			{"k": "cheerers", "xs": [50, 165, 300], "y": 167, "l": 8}]},
	"frost_pass": {"wx": ["snow"], "birds": [Rect2(40, 10, 200, 40), "#3a4660", 2],
		"fx": [{"k": "falls", "rect": Rect2(148, 150, 28, 46), "l": 2}]},
}
# layer files, back to front, and how much each one follows the camera
# (1 = moves with the ground, 0.1 = almost still far away)
const LAYERS := [["sky", 0.08], ["far", 0.3], ["mid", 0.6], ["near", 1.0]]

static var _cache := {}
static var _last := -1

# ---- backgrounds made or changed in the Rig Editor's Backgrounds page
# (tools/backdrop_editor.gd, Yahya Dec 15). scripts/backdrop_edits.gd holds
# const B {id: {name, use, floor, g, d, mat, wind, layers, life}}: a new id adds
# a background, a known id replaces that one's settings. "use": "battle" =
# story duels fight there, "arena" = arena duels, "both", "off" = draft only,
# "" = keep the game's own choice. Layer options (3rd item of a layer) may add
# "x"/"y" (shift in picture pixels), "drift" (pixels a second it slides by
# itself: clouds, fog), "bob" (pixels it floats up and down) and "alpha".
const EDITS_PATH := "res://scripts/backdrop_edits.gd"
static var _ed = null
static var prefer_files := false   # the editor: read pictures straight from disk (not yet imported)

static func edits() -> Dictionary:
	if _ed == null:
		_ed = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				var m: Dictionary = sc.get_script_constant_map()
				if m.get("B") is Dictionary:
					_ed = (m["B"] as Dictionary).duplicate(true)
	return _ed

## The editor's unsaved settings (preview) or the saved ones after Save.
static func use_edits(e: Dictionary) -> void:
	_ed = e

## Every background: the game's own LIST with the editor's changes and additions.
static func all() -> Array:
	var ed := edits()
	var out: Array = []
	for b in LIST:
		var id: String = b["id"]
		out.append(entry(id) if ed.has(id) else b)
	for id in ed:
		if not _in_list(String(id)):
			out.append(entry(String(id)))
	return out

static func _in_list(id: String) -> bool:
	for b in LIST:
		if b["id"] == id:
			return true
	return false

## One background as the game draws it (LIST entry + editor changes).
static func entry(id: String) -> Dictionary:
	var b := {"floor": 0.85, "g": "#8a7a66", "d": "#4d4438", "mat": "stone", "wind": 0.3}
	for l in LIST:
		if l["id"] == id:
			b = (l as Dictionary).duplicate(true)
	var e: Dictionary = edits().get(id, {})
	for k in e:
		if k != "life":
			b[k] = e[k]
	b["id"] = id
	return b

## The life (weather, birds, effects) of background id.
static func life_of(id: String) -> Dictionary:
	var e: Dictionary = edits().get(id, {})
	if e.has("life"):
		return e["life"]
	return LIFE.get(id, {})

## Forget the pictures of background id (the editor changed them).
static func forget(id: String) -> void:
	for k in _cache.keys():
		if String(k) == id or String(k).begins_with(id + "/"):
			_cache.erase(k)

static func _exists(p: String) -> bool:
	return EditIO.has_override(p) or ResourceLoader.exists(p) or FileAccess.file_exists(p)

## A picture: the imported one, or read from the file (just added in the editor).
## Free pixel (Yahya, Dec 18): when <folder>/hd/<file> exists (the same
## picture cut 3x bigger from Gemini's original), the screen shows that one
## while the game still measures the small one (scripts/hd_tex.gd).
static func _load_any(p: String) -> Texture2D:
	var t := _load_small(p)
	if t == null or EditIO.has_override(p):
		return t
	var hp := p.get_base_dir() + "/hd/" + p.get_file()
	if ResourceLoader.exists(hp) or FileAccess.file_exists(hp):
		var big := _load_small(hp)
		if big != null:
			return HD_TEX.make(t, big)
	return t

const HD_TEX := preload("res://scripts/hd_tex.gd")

## The small picture's pixels (an HD picture reads its small twin).
static func _img(tex: Texture2D) -> Image:
	return (tex.get_meta("lo") as Texture2D).get_image() if tex.has_meta("lo") else tex.get_image()

static func _load_small(p: String) -> Texture2D:
	if EditIO.has_override(p):  # saved in the iPad editor (web build)
		return EditIO.tex(p)
	if not prefer_files and ResourceLoader.exists(p):
		return load(p)
	if FileAccess.file_exists(p):
		var im := Image.load_from_file(ProjectSettings.globalize_path(p))
		if im != null and not im.is_empty():
			return ImageTexture.create_from_image(im)
	if ResourceLoader.exists(p):
		return load(p)
	return null

## Whether background b has its pictures (one picture or all its layers).
static func has_art(b: Dictionary) -> bool:
	var id: String = b["id"]
	if b.has("layers") and not (b["layers"] as Array).is_empty():
		for l in b["layers"]:
			if not _exists("res://assets/art/backdrops/%s/%s.png" % [id, l[0]]):
				return _exists(DIR % id)
		return true
	return _exists(DIR % id)

# ---- the arena crowd (Yahya, Dec 14: the crowd walks in and sits down as
# the duel starts; by round 2 the stands are half full) ----
static var crowd := 1.0        # how full the stands are now, 0..1
static var crowd_goal := 1.0   # where it is heading (battle sets it per round)
static var hype := 0.0         # 0..1: the crowd jumps and throws things
static var _ct := -1.0         # last draw time, to ease the values
static var _bursts: Array = [] # fireworks: [x on screen, y, start t, colour]
static var _roses: Array = []  # thrown roses: [x on screen, start t, side]
static var _party := 0         # fireworks still to launch after a win
static var outcome := 0        # 1 the hero won the duel, -1 the foe did (vendor reacts)
static var _won_t := -1.0      # when the win party started (streamers)
static var _vend_t := 0.0      # the popcorn seller's walk clock (stops when he reacts)

## A new arena duel: empty stands, people start walking in.
static func arena_start() -> void:
	crowd = 0.0
	crowd_goal = 0.15
	hype = 0.0
	_bursts.clear()
	_roses.clear()
	_party = 0
	outcome = 0
	_won_t = -1.0

static func set_crowd(goal: float) -> void:
	crowd_goal = clampf(goal, 0.0, 1.0)

## A big moment: the crowd jumps (k 0..1); a strong one throws roses.
static func cheer(k: float) -> void:
	hype = maxf(hype, clampf(k, 0.0, 1.0))
	if k >= 0.6 and _roses.size() < 30:
		for i in int(2 + k * 4):
			_roses.append([randf(), -1.0, 1.0 if randf() < 0.5 else -1.0])

## The duel is won: full stands, roses and fireworks.
static func celebrate() -> void:
	crowd_goal = 1.0
	cheer(1.0)
	_party = 14
	outcome = 1

## The foe took the duel: the crowd goes quiet, the vendor is upset.
static func foe_wins() -> void:
	outcome = -1
	hype = 0.0

static var _bid := ""
static var _alpha := 1.0       # see-through of the layer being drawn (editor option)          # backdrop being drawn (for its Gemini effect frames)

## Gemini frames of effect nm for the backdrop being drawn ([] = draw it in code).
static func _fr(nm: String) -> Array:
	return _cache.get(_bid + "/anim/" + nm, [])

static func _hash(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)

## Story duels always fight in the endless castle town (Yahya, Dec 14:
## "only this one in battle, not in the arena"); the arena keeps picking a
## random one of the older pictures (never the same one twice in a row).
## {} if none exist.
const BATTLE_ID := "castle_town"

static func pick(arena: bool = false) -> Dictionary:
	var lst := all()
	# a background Yahya set in the Rig Editor for this kind of duel wins
	var want := "arena" if arena else "battle"
	for i in range(lst.size() - 1, -1, -1):
		var u := String(lst[i].get("use", ""))
		if (u == want or u == "both") and has_art(lst[i]):
			return lst[i]
	var ok: Array = []
	for i in lst.size():
		var id: String = lst[i]["id"]
		var u := String(lst[i].get("use", ""))
		if u != "" or not _in_list(id) or not has_art(lst[i]):
			continue   # editor drafts and backgrounds set for the other kind
		if not arena and id == BATTLE_ID:
			return lst[i]
		if lst[i].get("arena", false):
			if arena:
				return lst[i]
			continue
		if arena and id != BATTLE_ID:
			ok.append(i)
	if ok.is_empty():
		return {}
	if ok.size() > 1:
		ok.erase(_last)
	var k: int = ok[randi() % ok.size()]
	_last = k
	return lst[k]

static func texture(b: Dictionary) -> Texture2D:
	var id: String = b["id"]
	if not _cache.has(id):
		_cache[id] = _load_any(DIR % id)
	return _cache[id]

## The picture that sets the scale of clouds and birds: the single picture,
## or the first layer when there is none (a background made in the editor).
static func _ref_tex(b: Dictionary) -> Texture2D:
	var tex := texture(b)
	if tex == null:
		var ls := layers(b)
		if not ls.is_empty():
			tex = ls[0][0]
	return tex

## Draw backdrop b on ci, filling w x h game pixels, its floor line at gy.
static func draw(ci: CanvasItem, b: Dictionary, w: float, h: float, gy: float, _t: float = 0.0) -> void:
	var tex := texture(b)
	if tex == null:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fl := float(b["floor"]) * th
	# cover: the part above the floor fills everything above the ground line
	var s := maxf(gy / fl, w / tw)
	var dw := tw * s
	var dh := th * s
	var x := roundf((w - dw) * 0.5)
	var y := roundf(gy - fl * s)
	ci.draw_texture_rect(tex, Rect2(x, y, dw, dh), false)
	# ground below the picture: its own colours, darker towards the bottom
	var bottom := y + dh
	if bottom < h:
		var g := Color(b["g"])
		var d := Color(b["d"])
		var rows := 5
		var step := ceilf((h - bottom) / rows)
		for i in rows:
			ci.draw_rect(Rect2(0, bottom + i * step, w, step + 1), g.lerp(d, i / float(rows - 1)))
		for i in int(w * (h - bottom) / 50.0):
			var px := int(absf(sin(i * 12.9898) * 43758.5453)) % maxi(1, int(w))
			var py := bottom + 2 + int(absf(sin(i * 78.233) * 12345.678)) % maxi(1, int(h - bottom - 2))
			ci.draw_rect(Rect2(px, py, 2, 1), Color(0, 0, 0, 0.12))
	# a thin shadow line where the picture meets the extra ground
	ci.draw_rect(Rect2(0, bottom - 1, w, 1), Color(0, 0, 0, 0.18))


## Gemini layers of backdrop b (assets/art/backdrops/<id>/sky|far|mid|near.png,
## cloud_N.png), or [] when it has none: then the single picture is used.
static func layers(b: Dictionary) -> Array:
	var id: String = b["id"]
	var key := id + "/layers"
	if not _cache.has(key):
		var out: Array = []
		for l in b.get("layers", LAYERS):
			var p := "res://assets/art/backdrops/%s/%s.png" % [id, l[0]]
			var lt := _load_any(p)
			if lt == null:
				out.clear()
				break
			out.append([lt, l[1], l[2] if l.size() > 2 else {}])
		var clouds: Array = []
		for i in 12:
			var p := "res://assets/art/backdrops/%s/cloud_%d.png" % [id, i]
			if _exists(p):
				clouds.append(_load_any(p))
		_cache[key] = out
		_cache[id + "/clouds"] = clouds
		# animated details cut from Gemini's details sheet: <name>_<n>.png
		var names := ["banner", "bannerR", "torch", "bird", "smoke", "water", "brazier", "cheer", "rose", "firework", "walker", "walkerL",
			"streamer", "vendor_walk", "vendor_walkL", "vendor_happy", "vendor_sad",
			"ray", "glint", "popcorn", "ember", "dust", "confetti"]
		for fx in life_of(id).get("fx", []):
			if fx["k"] == "anim" and not names.has(fx["name"]):
				names.append(fx["name"])
		for nm in names:
			var fr: Array = []
			for i in 16:
				var p := "res://assets/art/backdrops/%s/%s_%d.png" % [id, nm, i]
				if not _exists(p):
					break
				fr.append(_load_any(p))
			_cache[id + "/anim/" + nm] = fr
	return _cache[key]

## The whole living backdrop across the view, in world pixels: the arena is
## wider than the screen, so the picture repeats (every other copy mirrored so
## the seams match). Each layer scrolls at its own speed for depth; with the
## single picture it is one layer that moves with the ground.
static func draw_world(ci: CanvasItem, b: Dictionary, w: float, h: float, gy: float, t: float, scroll: float) -> void:
	var ls := layers(b)
	var life: Dictionary = life_of(b["id"])
	if ls.is_empty():
		if texture(b) == null:
			return
		ls = [[texture(b), 1.0, {}]]
	_bid = b["id"]
	var dt := clampf(t - _ct, 0.0, 0.1) if _ct >= 0.0 else 0.0
	_ct = t
	crowd = move_toward(crowd, crowd_goal, dt * 0.06)
	hype = maxf(0.0, hype - dt * 0.3)
	for li in ls.size():
		var f: float = ls[li][1]
		var tex: Texture2D = ls[li][0]
		var opts: Dictionary = ls[li][2]
		var ft := _fit(b, tex, w, gy)
		# editor options: slide by itself, shift, float up and down, see-through
		var off := roundf(scroll * (1.0 - f) + t * float(opts.get("drift", 0.0)) + float(opts.get("x", 0.0)) * float(ft[1]))
		var ty := roundf((float(opts.get("y", 0.0)) + sin(t * 0.8 + li * 1.3) * float(opts.get("bob", 0.0))) * float(ft[1]))
		_alpha = float(opts.get("alpha", 1.0))
		# one copy is a screen wide, or a long seamless panorama (wider than
		# 3:2) as wide as its own pixels: Yahya wants the place to go on
		var pano := _is_pano(tex)
		var per := roundf(tex.get_width() * float(ft[1])) if pano else w
		var x0 := roundf(1.5 * w - per * 0.5) if pano else 0.0
		var i0 := int(floor((scroll - off - x0) / per)) - 1
		for i in range(i0, i0 + 3 + int(w / per)):
			# a panorama is drawn as a seamless loop (its last column meets its
			# first); a one-screen picture is mirrored every other copy instead
			if pano or i % 2 == 0:
				ci.draw_set_transform(Vector2(x0 + i * per + off, ty))
			else:
				ci.draw_set_transform(Vector2(x0 + (i + 1) * per + off, ty), 0.0, Vector2(-1.0, 1.0))
			if opts.has("crowd"):
				_draw_crowd(ci, tex, per, ft, t, int(opts["crowd"]))
			else:
				if view_top < ty + float(ft[0].y) and _top_solid(tex):
					_sky_above(ci, tex, ft, per, view_top - ty)
				_draw_tex(ci, b, tex, per, h, gy, li == ls.size() - 1)
			for fx in life.get("fx", []):
				if ls.size() == 1 or int(fx["l"]) == li:
					_draw_fx(ci, b, fx, ft, t, i)
		if li == 0:
			ci.draw_set_transform(Vector2.ZERO)
			_draw_clouds(ci, b, w, gy, t, scroll)
			_draw_birds(ci, b, life, w, gy, t, scroll)
	ci.draw_set_transform(Vector2.ZERO)
	_alpha = 1.0
	_draw_weather(ci, life, w, h, gy, t, scroll)

## A crowd layer, cut in narrow strips of people: a strip shows once the
## stands are full enough for it (each strip has its own turn, so seats fill
## here and there, the way people arrive); a new strip steps down into its
## seat; seated people shuffle, and jump when the crowd cheers.
static func _draw_crowd(ci: CanvasItem, tex: Texture2D, w: float, ft: Array, t: float, row: int) -> void:
	var s: float = ft[1]
	var at: Vector2 = ft[0]
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var sx := w / tw if _is_pano(tex) else s
	var SW := 6.0
	for j in int(ceilf(tw / SW)):
		var r := _hash(j * 7 + row * 131) * 0.95
		var p := clampf((crowd - r) / 0.05, 0.0, 1.0)
		if p <= 0.0:
			continue
		var ph := float(j) * 1.3 + row * 2.1
		var amp := (0.6 if _hash(j * 3 + row) < 0.4 else 0.0) + hype * (2.5 + row)
		var bob := -floorf(maxf(0.0, sin(t * (2.5 + hype * 6.0) + ph)) * amp + 0.5)
		var y := at.y + roundf(bob * s - (1.0 - p) * 6.0 * s)
		var src := Rect2(j * SW, 0.0, minf(SW, tw - j * SW), th)
		var x := roundf(at.x + j * SW * sx)
		var x2 := roundf(at.x + (j * SW + src.size.x) * sx)
		ci.draw_texture_rect_region(tex, Rect2(x, y, x2 - x, th * s), src, Color(1, 1, 1, p))

## Where picture pixel (0,0) lands and how big one picture pixel is.
static func _fit(b: Dictionary, tex: Texture2D, w: float, gy: float) -> Array:
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fl := float(b["floor"]) * th
	if _is_pano(tex):
		var sp := gy / fl
		return [Vector2(0.0, roundf(gy - fl * sp)), sp]
	var s := maxf(gy / fl, w / tw)
	return [Vector2(roundf((w - tw * s) * 0.5), roundf(gy - fl * s)), s]

static func _is_pano(tex: Texture2D) -> bool:
	return tex.get_width() > tex.get_height() * 1.5

static func _draw_tex(ci: CanvasItem, b: Dictionary, tex: Texture2D, w: float, h: float, gy: float, ground: bool) -> void:
	var ft := _fit(b, tex, w, gy)
	var s: float = ft[1]
	var at: Vector2 = ft[0]
	var dh := tex.get_height() * s
	# a panorama copy is exactly one loop wide (w = its rounded width), so
	# neighbouring copies meet without a hairline gap
	var dw := w if _is_pano(tex) else tex.get_width() * s
	ci.draw_texture_rect(tex, Rect2(at, Vector2(dw, dh)), false, Color(1, 1, 1, _alpha))
	if not ground:
		return
	var bottom := at.y + dh
	if bottom < h and ground_fill(ci, b, tex, at, s, dw, h):
		return
	if bottom < h:
		var g := Color(b["g"])
		var d := Color(b["d"])
		var rows := 5
		var step := ceilf((h - bottom) / rows)
		for i in rows:
			ci.draw_rect(Rect2(0, bottom + i * step, w, step + 1), g.lerp(d, i / float(rows - 1)))
		for i in int(w * (h - bottom) / 50.0):
			var px := int(absf(sin(i * 12.9898) * 43758.5453)) % maxi(1, int(w))
			var py := bottom + 2 + int(absf(sin(i * 78.233) * 12345.678)) % maxi(1, int(h - bottom - 2))
			ci.draw_rect(Rect2(px, py, 2, 1), Color(0, 0, 0, 0.12))
	ci.draw_rect(Rect2(0, bottom - 1, w, 1), Color(0, 0, 0, 0.18))

## Yahya (Dec 17): no empty sand band under the picture. The street the
## fighters stand on goes on down to the bottom of the screen: the lower rows
## of the ground layer, laid again below it (mirrored, so the seam matches,
## and a little taller each time, as ground nearer the camera looks).
## False when the picture has no ground rows to repeat.
static func ground_fill(ci: CanvasItem, b: Dictionary, tex: Texture2D, at: Vector2, s: float, dw: float, h: float) -> bool:
	var th := float(tex.get_height())
	var fl := float(b["floor"]) * th
	var rows := roundf((th - fl) * 0.7)
	if rows < 4.0:
		return false
	# the picture's very last row is often a dark edge: leave it out
	var src := Rect2(0.0, th - 1.0 - rows, float(tex.get_width()), rows)
	var y := at.y + th * s
	var k := 1.0
	var flip := true
	var guard := 0
	while y < h and guard < 12:
		var sh := roundf(rows * s * k)
		var sw := dw
		var x := at.x
		if flip:
			# mirrored: one picture row at a time, bottom row first
			for r in int(rows):
				var y0 := roundf(y + sh * r / rows)
				var y1 := roundf(y + sh * (r + 1) / rows)
				ci.draw_texture_rect_region(tex, Rect2(x, y0, sw, y1 - y0),
					Rect2(0.0, th - 2.0 - r, src.size.x, 1.0), Color(1, 1, 1, _alpha))
		else:
			ci.draw_texture_rect_region(tex, Rect2(x, y, sw, sh), src, Color(1, 1, 1, _alpha))
		y += sh
		k *= 1.15
		flip = not flip
		guard += 1
	return true

## The colour at the very top of backdrop b's sky (the farthest layer), to
## fill the sky above the picture when the camera rises with a jump or stands
## back for the opening shot (Yahya, Dec 17).
static func sky_top(b: Dictionary) -> Color:
	var key := String(b.get("id", "")) + "/skytop"
	if _cache.has(key):
		return _cache[key]
	var c := Color("#8fc3e6")
	var ls := layers(b)
	var tex: Texture2D = ls[0][0] if not ls.is_empty() else texture(b)
	if tex != null:
		var img := _img(tex)
		if img != null:
			if img.is_compressed():
				img.decompress()
			var sum := Vector4.ZERO
			for y in mini(3, img.get_height()):
				for x in range(0, img.get_width(), maxi(1, img.get_width() / 64)):
					var px := img.get_pixel(x, y)
					if px.a > 0.5:
						sum += Vector4(px.r, px.g, px.b, 1.0)
			if sum.w > 0.0:
				c = Color(sum.x / sum.w, sum.y / sum.w, sum.z / sum.w)
	_cache[key] = c
	return c

## How high the camera sees right now (world y, 0 = top of the screen at
## rest). battle sets it each frame: above 0 while the camera rises with a
## jump or stands back for the opening shot.
static var view_top := 0.0

## True when the top rows of a layer picture are painted all across (a sky,
## not cut-out roofs on see-through), so it can be drawn on upward.
static func _top_solid(tex: Texture2D) -> bool:
	var key := "solid/" + str(tex.get_instance_id())
	if _cache.has(key):
		return _cache[key]
	var ok := false
	var img := _img(tex)
	if img != null:
		if img.is_compressed():
			img.decompress()
		var n := 0
		var hit := 0
		for x in range(0, img.get_width(), maxi(1, img.get_width() / 48)):
			n += 1
			if img.get_pixel(x, mini(1, img.get_height() - 1)).a > 0.9:
				hit += 1
		ok = n > 0 and hit >= n * 0.9
	_cache[key] = ok
	return ok

## The sky above the picture: its top rows drawn on up to the camera's top
## edge, growing a little deeper in colour the higher it goes.
static func _sky_above(ci: CanvasItem, tex: Texture2D, ft: Array, per: float, top: float) -> void:
	var at: Vector2 = ft[0]
	var src := Rect2(0.0, 1.0, float(tex.get_width()), 2.0)
	var span := at.y - top
	var bands := 8
	for i in bands:
		var y0 := roundf(at.y - span * (i + 1) / bands)
		var y1 := roundf(at.y - span * i / bands) + 1.0
		var d := 1.0 - 0.2 * (i + 0.5) / bands
		ci.draw_texture_rect_region(tex, Rect2(at.x, y0, per, y1 - y0), src, Color(d, d, minf(1.0, d + 0.04), _alpha))

static func _glow_tex() -> Texture2D:
	if not _cache.has("_glow"):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 48
		tex.height = 48
		_cache["_glow"] = tex
	return _cache["_glow"]

## ft = _fit of the layer the detail sits on (its pixels are the detail's).
static func _draw_fx(ci: CanvasItem, b: Dictionary, fx: Dictionary, ft: Array, t: float, tile: int) -> void:
	var s: float = ft[1]
	var o: Vector2 = ft[0]
	var ph := float(tile) * 1.7
	match fx["k"]:
		"anim":
			# a looping Gemini animation laid over its painted twin
			var fr: Array = _cache.get(b["id"] + "/anim/" + fx["name"], [])
			if fr.is_empty():
				return
			var rc: Rect2 = fx["rect"]
			var k := int(t * float(fx["fps"]) + rc.position.x * 0.13 + tile) % fr.size()
			ci.draw_texture_rect(fr[k], Rect2((o + rc.position * s).round(), (rc.size * s).round()), false)
		"rays":
			# warm sun shafts slanting down through the sun-shade, slowly breathing
			var n: int = fx["n"]
			for k in n:
				var a := 0.05 + 0.035 * sin(t * 0.7 + k * 1.9 + ph)
				var x := o.x + (k + 0.5) / n * float(fx.get("w", 720.0)) * s
				var top := o.y + 20.0 * s
				var bot := o.y + 200.0 * s
				var rf := _fr("ray")
				if rf.size() > 0:
					ci.draw_texture_rect(rf[k % rf.size()], Rect2(x, top, 52.0 * s, bot - top), false, Color(1, 1, 1, clampf(a * 4.0, 0.0, 1.0)))
					continue
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + 7.0 * s, top),
					Vector2(x + 52.0 * s, bot), Vector2(x + 26.0 * s, bot)]), Color(1.0, 0.86, 0.55, a))
		"walkers":
			# people still arriving walk along the aisles to their seats
			var rc: Rect2 = fx["rect"]
			var n := int(ceilf(clampf((crowd_goal - crowd) * 30.0 + (1.0 - crowd) * 4.0, 0.0, 8.0)))
			for i in n:
				var dir := 1.0 if i % 2 == 0 else -1.0
				# frames face right; walkerL = the same frames pre-flipped
				var fr: Array = _cache.get(b["id"] + "/anim/" + ("walker" if dir > 0.0 else "walkerL"), [])
				var lane := float(i % 3) / 3.0
				var x := fposmod(_hash(i + tile * 17) * rc.size.x + t * (9.0 + (i % 3) * 3.0) * dir, rc.size.x)
				var q := o + (rc.position + Vector2(x, rc.size.y * lane)) * s
				if fr.size() > 0:
					var ftex: Texture2D = fr[int(t * 8.0 + i) % fr.size()]
					var sz := Vector2(ftex.get_size()) * s
					ci.draw_texture_rect(ftex, Rect2(q.round() - Vector2(0, sz.y), sz), false)
				else:
					var tun: Color = [Color("#b5402e"), Color("#3a6aa8"), Color("#4f8a3c"), Color("#d9a63a")][i % 4]
					var leg := int(t * 8.0 + i) % 2
					var px := roundf(q.x)
					var py := roundf(q.y)
					ci.draw_rect(Rect2(px, py - 9, 3, 2), Color("#e0b088"))
					ci.draw_rect(Rect2(px - 1, py - 7, 5, 4), tun)
					ci.draw_rect(Rect2(px + leg, py - 3, 1, 3), Color("#4a3524"))
					ci.draw_rect(Rect2(px + 3 - leg, py - 3, 1, 3), Color("#4a3524"))
		"vendor":
			# walks his cart up and down a row; stops to react when the duel
			# ends: happy (popcorn in the air) when the foe loses, sad when it wins
			if tile % 2 != 0:
				return
			var rc: Rect2 = fx["rect"]
			var span := rc.size.x
			# he stops where he is to react once the duel is decided
			if outcome == 0:
				_vend_t = t
			var u := fposmod(_vend_t * 7.0, span * 2.0)
			var dir := 1.0 if u < span else -1.0
			var x := rc.position.x + (u if u < span else span * 2.0 - u)
			var q := (o + Vector2(x, rc.position.y) * s).round()
			var st := "walk" if outcome == 0 else ("happy" if outcome > 0 else "sad")
			var fr: Array = _cache.get(b["id"] + "/anim/vendor_" + st + ("L" if st == "walk" and dir < 0.0 else ""), [])
			if fr.size() > 0:
				var ftex: Texture2D = fr[int(t * 8.0) % fr.size()]
				var sz := Vector2(ftex.get_size()) * s
				ci.draw_texture_rect(ftex, Rect2(q - Vector2(sz.x * 0.5, sz.y), sz), false)
			else:
				var hop := -2.0 if st == "happy" and int(t * 6.0) % 2 == 0 else 0.0
				var cx := q.x + 6.0 * dir
				ci.draw_rect(Rect2(cx - 4, q.y - 7, 8, 5), Color("#c0392b"))
				ci.draw_rect(Rect2(cx - 4, q.y - 7, 8, 1), Color("#f4f0e0"))
				ci.draw_rect(Rect2(cx - 3, q.y - 10, 6, 3), Color("#fff3b0"))
				ci.draw_rect(Rect2(cx - 3, q.y - 2, 2, 2), Color("#3a2a1a"))
				ci.draw_rect(Rect2(cx + 1, q.y - 2, 2, 2), Color("#3a2a1a"))
				ci.draw_rect(Rect2(q.x - 1, q.y - 12 + hop, 3, 3), Color("#e0b088"))
				ci.draw_rect(Rect2(q.x - 2, q.y - 9 + hop, 5, 6), Color("#f2f2f2"))
				ci.draw_rect(Rect2(q.x - 2, q.y - 13 + hop, 5, 1), Color("#c0392b"))
				if st == "sad":
					ci.draw_rect(Rect2(q.x - 1, q.y - 9, 3, 2), Color("#e0b088"))
			if st == "happy" and fr.is_empty():
				for i in 10:
					var k := fposmod(t * 1.2 + i * 0.1, 1.0)
					var pp := q + Vector2(6.0 * dir + sin(i * 2.3) * 14.0 * k, -12.0 - sin(k * PI) * 16.0)
					var pf := _fr("popcorn")
					if pf.size() > 0:
						ci.draw_texture_rect(pf[i % pf.size()], Rect2(pp.round() - Vector2(1, 1), Vector2(3, 3)), false)
					else:
						ci.draw_rect(Rect2(pp.round(), Vector2(1, 1)), Color("#fff6c8"))
		"cheerers":
			# the hero won: groups of fans climb onto the arena wall and cheer
			if outcome <= 0:
				return
			var fr: Array = _cache.get(b["id"] + "/anim/cheer", [])
			for i in fx["xs"].size():
				var q := o + Vector2(float(fx["xs"][i]), float(fx["y"])) * s
				if fr.size() > 0:
					var ftex: Texture2D = fr[int(t * 7.0 + i * 2) % fr.size()]
					var sz := Vector2(ftex.get_size()) * s
					ci.draw_texture_rect(ftex, Rect2(q.round() - Vector2(sz.x * 0.5, sz.y), sz), false)
		"sparkle":
			# glints of helmets and coins in the stands, more when it cheers
			var rc: Rect2 = fx["rect"]
			for i in int(6 + hype * 20):
				var a := maxf(0.0, sin(t * (3.0 + (i % 4)) + i * 2.7 + ph))
				if a < 0.7 or _hash(i + 50) > crowd:
					continue
				var q := o + (rc.position + Vector2(_hash(i) * rc.size.x, _hash(i + 99) * rc.size.y)) * s
				var gf := _fr("glint")
				if gf.size() > 0:
					var gk := int((a - 0.7) / 0.3 * gf.size() * 0.999)
					ci.draw_texture_rect(gf[gk], Rect2(q.round() - Vector2(2, 2), Vector2(5, 5)), false)
					continue
				ci.draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(1, 1, 0.85, a))
				if a > 0.95:
					ci.draw_rect(Rect2(q.round() + Vector2(-1, 0), Vector2(3, 1)), Color(1, 1, 0.85, 0.5))
					ci.draw_rect(Rect2(q.round() + Vector2(0, -1), Vector2(1, 3)), Color(1, 1, 0.85, 0.5))
		"glow":
			var i := float(fx["p"].x) * 0.37 + ph
			var fl := 0.78 + 0.14 * sin(t * 7.0 + i) + 0.08 * sin(t * 13.0 + i * 2.0)
			var r: float = fx["r"] * s * (0.94 + 0.08 * sin(t * 2.6 + i))
			var c: Vector2 = o + fx["p"] * s
			ci.draw_texture_rect(_glow_tex(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.72, 0.32, fx["a"] * fl))
		"moon":
			var pulse := 0.5 + 0.5 * sin(t * 0.9)
			var c: Vector2 = o + fx["p"] * s
			var r: float = fx["r"] * s
			ci.draw_texture_rect(_glow_tex(), Rect2(c - Vector2(r, r) * 2.2, Vector2(r, r) * 4.4), false, Color(1.0, 0.85, 0.55, 0.16 + 0.07 * pulse))
		"falls":
			var rc: Rect2 = fx["rect"]
			for k in 8:
				var x := rc.position.x + 2.0 + k * (rc.size.x - 4.0) / 7.0
				var ln := 6.0 + (k % 3) * 3.0
				var y := fmod(t * (40.0 + (k % 4) * 8.0) + k * 17.0, rc.size.y + ln) - ln
				var y0 := maxf(y, 0.0)
				var hh := minf(y + ln, rc.size.y) - y0
				if hh > 0.0:
					ci.draw_rect(Rect2(o + Vector2(x, rc.position.y + y0) * s, Vector2(maxf(1.0, s), hh * s)), Color(1, 1, 1, 0.5))
			for k in 8:
				var a := t * 3.0 + k * 1.3
				var p := Vector2(rc.get_center().x + sin(a) * rc.size.x * 0.5, rc.end.y - absf(sin(a * 1.7)) * 4.0)
				ci.draw_rect(Rect2((o + p * s).floor(), Vector2(2, 2)), Color(1, 1, 1, 0.55 * (0.5 + 0.5 * cos(a))))
		"fountain":
			# droplets arcing up from the jet and falling into the basin
			var c: Vector2 = fx["p"]
			for k in 14:
				var u := fmod(t * 0.9 + k / 14.0, 1.0)
				var side := -1.0 if k % 2 == 0 else 1.0
				var dx := side * (4.0 + (k % 3) * 2.5) * u
				var dy := -10.0 * u + 26.0 * u * u
				ci.draw_rect(Rect2((o + (c + Vector2(dx, dy)) * s).floor(), Vector2(1, 1) * maxf(1.0, s)), Color(0.85, 0.95, 1.0, 0.8 * (1.0 - u * 0.6)))

static func _draw_clouds(ci: CanvasItem, b: Dictionary, w: float, gy: float, t: float, scroll: float) -> void:
	var cl: Array = _cache.get(b["id"] + "/clouds", [])
	if cl.is_empty():
		return
	var s: float = _fit(b, _ref_tex(b), w, gy)[1]
	var span := w + 160.0
	for i in cl.size():
		var tex: Texture2D = cl[i]
		var sp := 3.0 + (i % 3) * 1.6
		var x := scroll * 0.9 + fposmod(i * 97.0 + t * sp, span) - 80.0
		var y := 4.0 + fmod(i * 23.0, gy * 0.35)
		ci.draw_texture_rect(tex, Rect2(Vector2(roundf(x), y), tex.get_size() * s), false, Color(1, 1, 1, 0.92))

static func _draw_birds(ci: CanvasItem, b: Dictionary, life: Dictionary, w: float, gy: float, t: float, scroll: float) -> void:
	if not life.has("birds"):
		return
	var bd: Array = life["birds"]
	var ft := _fit(b, _ref_tex(b), w, gy)
	var s: float = ft[1]
	var area: Rect2 = bd[0]
	var col := Color(bd[1])
	var sil := [col, col.lightened(0.15), col.lightened(0.3), col]
	var span := w + 60.0
	var frames: Array = _cache.get(b["id"] + "/anim/bird", [])
	for i in int(bd[2]):
		var dir := 1.0 if i % 2 == 0 else -1.0
		var sp := 14.0 + i * 3.0
		var x := fposmod(i * 131.0 + t * sp, span) - 30.0
		if dir < 0.0:
			x = span - 60.0 - x
		var y: float = ft[0].y + (area.position.y + fmod(i * 17.0, area.size.y)) * s + sin(t * 1.3 + i) * 3.0
		var at := Vector2(roundf(scroll * 0.85 + x), roundf(y))
		if not frames.is_empty():
			# Gemini's bird, drawn facing the way it flies
			var tex: Texture2D = frames[int(t * 9.0 + i * 2.0) % frames.size()]
			var sz := tex.get_size() * minf(s, 1.0)
			ci.draw_set_transform(at + Vector2(sz.x * 0.5 * -dir, -sz.y * 0.5), 0.0, Vector2(dir, 1.0))
			ci.draw_texture_rect(tex, Rect2(Vector2.ZERO, sz), false)
			ci.draw_set_transform(Vector2.ZERO)
			continue
		var f := int(t * 11.0 + i * 3.0) % 8
		Birds.draw_bird(ci, at, f, dir, sil, 1.0)

## Weather over the whole view (screen-fixed, so it never runs out).
static func _draw_weather(ci: CanvasItem, life: Dictionary, w: float, h: float, gy: float, t: float, scroll: float) -> void:
	var x0 := floorf(scroll)
	for kind in life.get("wx", []):
		match kind:
			"snow":
				for i in 70:
					var sp := 14.0 + (i % 5) * 5.0
					var y := fposmod(i * 37.0 + t * sp, h + 10.0) - 5.0
					var x := fposmod(i * 53.0 - t * (8.0 + (i % 3) * 4.0) + sin(t * 1.2 + i) * 6.0, w)
					var big := i % 4 == 0
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 2 if big else 1, 2 if big else 1), Color(1, 1, 1, 0.9 if big else 0.7))
			"leaves":
				for i in 14:
					var y := fposmod(i * 41.0 + t * (16.0 + (i % 3) * 5.0), gy + 30.0) - 10.0
					var x := fposmod(i * 67.0 - t * 18.0 + sin(t * 1.6 + i) * 10.0, w)
					var c := Color("#d9902c") if i % 3 == 0 else (Color("#b5651d") if i % 3 == 1 else Color("#e6bf3a"))
					var flip := sin(t * 5.0 + i) > 0.0
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 2 if flip else 1, 1 if flip else 2), c)
			"embers":
				for i in 18:
					var u := fposmod(i * 0.137 + t * (0.08 + (i % 4) * 0.02), 1.0)
					var y := gy - u * gy * 0.9
					var x := fposmod(i * 47.0 + sin(t * 1.4 + i) * 8.0 + u * 20.0, w)
					var ef := _fr("ember")
					if ef.size() > 0:
						ci.draw_texture_rect(ef[int(t * 10.0 + i) % ef.size()], Rect2(x0 + floorf(x) - 1.0, floorf(y) - 1.0, 3, 3), false, Color(1, 1, 1, 1.0 - u))
						continue
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 1, 1), Color(1.0, 0.6 + 0.3 * (1.0 - u), 0.2, 0.9 * (1.0 - u)))
			"pollen":
				for i in 16:
					var y := fposmod(i * 29.0 - t * (3.0 + (i % 3)), gy) + sin(t + i) * 2.0
					var x := fposmod(i * 61.0 + t * 5.0 + sin(t * 0.8 + i * 2.0) * 6.0, w)
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 1, 1), Color(1.0, 0.97, 0.8, 0.35 + 0.35 * sin(t * 2.0 + i)))
			"fireflies":
				for i in 14:
					var y := gy * 0.55 + fposmod(i * 19.0 + sin(t * 0.7 + i) * 10.0, gy * 0.45)
					var x := fposmod(i * 71.0 + t * (2.0 + i % 3) + sin(t * 0.5 + i * 1.3) * 12.0, w)
					var a := maxf(0.0, sin(t * 2.2 + i * 1.9))
					if a > 0.05:
						ci.draw_texture_rect(_glow_tex(), Rect2(x0 + floorf(x) - 3.0, floorf(y) - 3.0, 7.0, 7.0), false, Color(0.9, 1.0, 0.5, 0.45 * a))
						ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 1, 1), Color(1.0, 1.0, 0.75, a))
			"dust":
				# sand blown low over the arena floor
				for i in 20:
					var x := fposmod(i * 43.0 + t * (14.0 + (i % 4) * 6.0), w + 20.0) - 10.0
					var y := gy - 2.0 - fposmod(i * 7.0, 14.0) + sin(t * 1.3 + i) * 1.5
					var a := 0.18 + 0.12 * sin(t * 0.9 + i * 1.7)
					var df := _fr("dust")
					if df.size() > 0:
						if i % 3 == 0:
							ci.draw_texture_rect(df[int(t * 6.0 + i) % df.size()], Rect2(x0 + floorf(x) - 5.0, floorf(y) - 4.0, 10, 5), false, Color(1, 1, 1, a * 2.5))
						continue
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 3 if i % 3 == 0 else 2, 1), Color(0.95, 0.82, 0.58, a))
			"confetti":
				# a few bits always drift; a cheer fills the air with them
				var cols := [Color("#e64a3a"), Color("#f2c440"), Color("#4aa3e6"), Color("#6ac45a"), Color("#f0f0f0")]
				for i in int(6 + hype * 60):
					var sp := 18.0 + (i % 5) * 6.0
					var y := fposmod(i * 31.0 + t * sp, gy + 10.0) - 5.0
					var x := fposmod(i * 57.0 + sin(t * 2.0 + i) * 8.0, w)
					var cf := _fr("confetti")
					if cf.size() > 0:
						ci.draw_texture_rect(cf[(i + int(t * 8.0)) % cf.size()], Rect2(x0 + floorf(x) - 1.0, floorf(y) - 1.0, 3, 3), false)
						continue
					var flip := sin(t * 9.0 + i) > 0.0
					ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 2 if flip else 1, 1 if flip else 2), cols[i % cols.size()])
			"roses":
				# thrown from the stands, they arc down and rest on the sand
				var fr: Array = _cache.get("colosseum/anim/rose", [])
				for rs in _roses:
					if rs[1] < 0.0:
						rs[1] = t
					var k: float = t - float(rs[1])
					var sx := float(rs[0]) * w
					var fall := clampf(k / 1.4, 0.0, 1.0)
					var x := sx + float(rs[2]) * 30.0 * fall
					var y := lerpf(gy * 0.4, gy + 6.0 + fposmod(sx, 10.0), fall) - sin(fall * PI) * 20.0
					var a := 1.0 if k < 4.0 else maxf(0.0, 1.0 - (k - 4.0))
					if fr.size() > 0 and fall < 1.0:
						var ftex: Texture2D = fr[int(t * 10.0) % fr.size()]
						ci.draw_texture_rect(ftex, Rect2(x0 + floorf(x) - 3.0, floorf(y) - 3.0, 7.0, 7.0), false, Color(1, 1, 1, a))
					else:
						ci.draw_rect(Rect2(x0 + floorf(x), floorf(y), 2, 2), Color(0.86, 0.12, 0.2, a))
						ci.draw_rect(Rect2(x0 + floorf(x) + (2 if fall >= 1.0 else 0), floorf(y) + (1 if fall >= 1.0 else 2), 2 if fall >= 1.0 else 1, 1), Color(0.25, 0.55, 0.2, a))
				_roses = _roses.filter(func(rs): return rs[1] < 0.0 or t - float(rs[1]) < 5.0)
			"fireworks":
				if _party > 0 and (_bursts.is_empty() or t - float(_bursts[-1][2]) > 0.35):
					_party -= 1
					var pal := [Color("#ffd24a"), Color("#ff5a4a"), Color("#6ad0ff"), Color("#c47aff"), Color("#7aff8a")]
					_bursts.append([randf_range(0.15, 0.85) * w, randf_range(0.08, 0.3) * gy, t, pal[randi() % pal.size()]])
				for bu in _bursts:
					var k: float = t - float(bu[2])
					var c: Color = bu[3]
					var rad := 4.0 + 26.0 * (1.0 - exp(-k * 3.0))
					var a := clampf(1.4 - k * 0.8, 0.0, 1.0)
					var wf := _fr("firework")
					if wf.size() > 0:
						var wk := mini(wf.size() - 1, int(k / 1.5 * wf.size()))
						ci.draw_texture_rect(wf[wk], Rect2(x0 + bu[0] - 24.0, bu[1] - 24.0, 48, 48), false)
						continue
					if k < 0.2:
						ci.draw_texture_rect(_glow_tex(), Rect2(x0 + bu[0] - 14.0, bu[1] - 14.0, 28.0, 28.0), false, Color(c, 0.8))
					for q in 18:
						var ang := q * TAU / 18.0
						var pp := Vector2(bu[0], bu[1]) + Vector2(cos(ang), sin(ang)) * rad + Vector2(0, k * k * 10.0)
						ci.draw_rect(Rect2(x0 + floorf(pp.x), floorf(pp.y), 1, 1), Color(c, a))
						if q % 3 == 0 and a > 0.4:
							ci.draw_rect(Rect2(x0 + floorf(pp.x * 0.85 + bu[0] * 0.15), floorf(pp.y * 0.85 + bu[1] * 0.15), 1, 1), Color(1, 1, 0.9, a * 0.6))
				_bursts = _bursts.filter(func(bu): return t - float(bu[2]) < 1.8)
			"streamers":
				# the hero won: long victory ribbons ripple down the sky
				if outcome <= 0:
					_won_t = -1.0
					continue
				if _won_t < 0.0:
					_won_t = t
				var k := t - _won_t
				var cols := [Color("#ffd24a"), Color("#e64a3a"), Color("#4aa3e6"), Color("#f0f0f0"), Color("#6ac45a")]
				var fr: Array = _cache.get("colosseum/anim/streamer", [])
				for i in 9:
					var sx := (i + 0.5) / 9.0 * w + sin(i * 4.1) * 10.0
					var drop := minf(gy * 0.55, k * (40.0 + (i % 3) * 12.0)) - 4.0
					if fr.size() > 0:
						var ftex: Texture2D = fr[int(t * 8.0 + i) % fr.size()]
						ci.draw_texture_rect(ftex, Rect2(x0 + sx - 6.0, drop - 30.0, 12.0, 30.0), false)
						continue
					var c: Color = cols[i % cols.size()]
					for y in range(0, int(maxf(0.0, drop)), 1):
						var xx := sx + sin(y * 0.18 - t * 5.0 + i) * 3.0
						ci.draw_rect(Rect2(x0 + floorf(xx), y, 2, 1), c if (y / 6) % 2 == 0 else c.darkened(0.25))
			"stars":
				var r: Rect2 = life.get("stars", Rect2(0, 0, 320, 60))
				for i in 22:
					var a := maxf(0.0, sin(t * (1.5 + (i % 4) * 0.5) + i * 2.3))
					if a < 0.4:
						continue
					var x := fposmod(i * 89.0, w)
					var y := fposmod(i * 23.0, r.size.y * gy / 240.0)
					ci.draw_rect(Rect2(x0 + x, y, 1, 1), Color(1, 1, 0.9, a))
