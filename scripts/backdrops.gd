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
	"frost_pass": {"wx": ["snow"], "birds": [Rect2(40, 10, 200, 40), "#3a4660", 2],
		"fx": [{"k": "falls", "rect": Rect2(148, 150, 28, 46), "l": 2}]},
}
# layer files, back to front, and how much each one follows the camera
# (1 = moves with the ground, 0.1 = almost still far away)
const LAYERS := [["sky", 0.08], ["far", 0.3], ["mid", 0.6], ["near", 1.0]]

static var _cache := {}
static var _last := -1

## Story duels always fight in the endless castle town (Yahya, Dec 14:
## "only this one in battle, not in the arena"); the arena keeps picking a
## random one of the older pictures (never the same one twice in a row).
## {} if none exist.
const BATTLE_ID := "castle_town"

static func pick(arena: bool = false) -> Dictionary:
	var ok: Array = []
	for i in LIST.size():
		var id: String = LIST[i]["id"]
		if not ResourceLoader.exists(DIR % id):
			continue
		if not arena and id == BATTLE_ID:
			return LIST[i]
		if arena and id != BATTLE_ID:
			ok.append(i)
	if ok.is_empty():
		return {}
	if ok.size() > 1:
		ok.erase(_last)
	var k: int = ok[randi() % ok.size()]
	_last = k
	return LIST[k]

static func texture(b: Dictionary) -> Texture2D:
	var id: String = b["id"]
	if not _cache.has(id):
		_cache[id] = load(DIR % id)
	return _cache[id]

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
		for l in LAYERS:
			var p := "res://assets/art/backdrops/%s/%s.png" % [id, l[0]]
			if not ResourceLoader.exists(p):
				out.clear()
				break
			out.append([load(p), l[1]])
		var clouds: Array = []
		for i in 12:
			var p := "res://assets/art/backdrops/%s/cloud_%d.png" % [id, i]
			if ResourceLoader.exists(p):
				clouds.append(load(p))
		_cache[key] = out
		_cache[id + "/clouds"] = clouds
		# animated details cut from Gemini's details sheet: <name>_<n>.png
		for nm in ["banner", "bannerR", "torch", "bird", "smoke", "water"]:
			var fr: Array = []
			for i in 16:
				var p := "res://assets/art/backdrops/%s/%s_%d.png" % [id, nm, i]
				if not ResourceLoader.exists(p):
					break
				fr.append(load(p))
			_cache[id + "/anim/" + nm] = fr
	return _cache[key]

## The whole living backdrop across the view, in world pixels: the arena is
## wider than the screen, so the picture repeats (every other copy mirrored so
## the seams match). Each layer scrolls at its own speed for depth; with the
## single picture it is one layer that moves with the ground.
static func draw_world(ci: CanvasItem, b: Dictionary, w: float, h: float, gy: float, t: float, scroll: float) -> void:
	var ls := layers(b)
	var life: Dictionary = LIFE.get(b["id"], {})
	if ls.is_empty():
		ls = [[texture(b), 1.0]]
	for li in ls.size():
		var f: float = ls[li][1]
		var tex: Texture2D = ls[li][0]
		var off := roundf(scroll * (1.0 - f))
		# one copy is a screen wide, or a long seamless panorama (wider than
		# 3:2) as wide as its own pixels: Yahya wants the place to go on
		var ft := _fit(b, tex, w, gy)
		var pano := _is_pano(tex)
		var per := roundf(tex.get_width() * float(ft[1])) if pano else w
		var x0 := roundf(1.5 * w - per * 0.5) if pano else 0.0
		var i0 := int(floor((scroll - off - x0) / per)) - 1
		for i in range(i0, i0 + 3 + int(w / per)):
			# a panorama is drawn as a seamless loop (its last column meets its
			# first); a one-screen picture is mirrored every other copy instead
			if pano or i % 2 == 0:
				ci.draw_set_transform(Vector2(x0 + i * per + off, 0.0))
			else:
				ci.draw_set_transform(Vector2(x0 + (i + 1) * per + off, 0.0), 0.0, Vector2(-1.0, 1.0))
			_draw_tex(ci, b, tex, per, h, gy, li == ls.size() - 1)
			for fx in life.get("fx", []):
				if ls.size() == 1 or int(fx["l"]) == li:
					_draw_fx(ci, b, fx, ft, t, i)
		if li == 0:
			ci.draw_set_transform(Vector2.ZERO)
			_draw_clouds(ci, b, w, gy, t, scroll)
			_draw_birds(ci, b, life, w, gy, t, scroll)
	ci.draw_set_transform(Vector2.ZERO)
	_draw_weather(ci, life, w, h, gy, t, scroll)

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
	ci.draw_texture_rect(tex, Rect2(at, Vector2(dw, dh)), false)
	if not ground:
		return
	var bottom := at.y + dh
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
	var s: float = _fit(b, texture(b), w, gy)[1]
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
	var ft := _fit(b, texture(b), w, gy)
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
			"stars":
				var r: Rect2 = life.get("stars", Rect2(0, 0, 320, 60))
				for i in 22:
					var a := maxf(0.0, sin(t * (1.5 + (i % 4) * 0.5) + i * 2.3))
					if a < 0.4:
						continue
					var x := fposmod(i * 89.0, w)
					var y := fposmod(i * 23.0, r.size.y * gy / 240.0)
					ci.draw_rect(Rect2(x0 + x, y, 1, 1), Color(1, 1, 0.9, a))
