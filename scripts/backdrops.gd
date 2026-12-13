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
]

static var _cache := {}
static var _last := -1

## A random backdrop (never the same one twice in a row). {} if none exist.
static func pick() -> Dictionary:
	var ok: Array = []
	for i in LIST.size():
		if ResourceLoader.exists(DIR % LIST[i]["id"]):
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
