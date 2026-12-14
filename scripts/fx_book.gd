class_name FxBook
## Battle effect sheets as the Effects Editor (tools/fx_editor.tscn) left them.
##
## battle.gd keeps its own built-in sheets (FX_SHEETS: clash, blood, bones,
## slash). FxBookData.B holds, per effect id, what the editor changed on those
## and every new effect added there:
##   file   res:// path of the strip (one row of n frames)
##   n fps  frames and frames per second
##   k      size (times the battle scale; a hero is 36 game px tall)
##   ax ay  the anchor in strip pixels (default: frame centre)
##   tint   "#rrggbb" multiplied in        off: true = never played
##   on     battle moments it plays on (EVENTS), for new effects
##   who    "any" | "hero" | "foe"  (the one who struck)
##   weapon "any" | sword | spear | bow | hammer (the striker's weapon)
##   at     "chest" | "feet" | "head" | "weapon" (where on the one hit)
##   chance 0-100, flip (random mirror), spin (random quarter turn)

## Moments in a duel a new effect can play on.
const EVENTS := ["hit", "crit", "block", "clash", "kill", "heavy"]
const EVENT_NAMES := {"hit": "Every hit", "crit": "Critical hit", "block": "Blocked hit",
	"clash": "Blades clash", "kill": "Killing blow", "heavy": "Heavy hit"}

static var _cache := {}

## The finished sheet for id: the built-in one (base) with the editor's changes
## on top, texture loaded, w/h worked out. Empty when nothing is known.
static func sheet(id: String, base: Dictionary) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var sh: Dictionary = (base.get(id, {}) as Dictionary).duplicate()
	var e: Dictionary = FxBookData.B.get(id, {})
	for key in e:
		sh[key] = e[key]
	if e.has("file") and ResourceLoader.exists(String(e["file"])):
		sh["tex"] = load(String(e["file"]))
		# a new picture: its own frame size unless the editor wrote one
		if not e.has("w"):
			sh.erase("w")
		if not e.has("h"):
			sh.erase("h")
	if sh.get("tex") == null:
		_cache[id] = {}
		return {}
	var tex: Texture2D = sh["tex"]
	var n := maxi(1, int(sh.get("n", 1)))
	sh["n"] = n
	if not sh.has("w"):
		sh["w"] = float(tex.get_width()) / float(n)
	if not sh.has("h"):
		sh["h"] = float(tex.get_height())
	sh["fps"] = maxf(1.0, float(sh.get("fps", 16.0)))
	sh["k"] = float(sh.get("k", 0.3))
	sh["c"] = Color(String(sh.get("tint", "#ffffff")))
	_cache[id] = sh
	return sh

## Ids of the editor's effects that play on event ev (sorted, so the order of
## drawing never changes between runs).
static func on_event(ev: String) -> Array:
	var out := []
	for id in FxBookData.B:
		var e: Dictionary = FxBookData.B[id]
		if not e.get("off", false) and ev in (e.get("on", []) as Array):
			out.append(id)
	out.sort()
	return out

## Should effect id play for this striker (side "p"/"e", weapon kind wk)?
static func allows(id: String, side: String, wk: String) -> bool:
	var e: Dictionary = FxBookData.B.get(id, {})
	var who := String(e.get("who", "any"))
	if (who == "hero" and side != "p") or (who == "foe" and side != "e"):
		return false
	var wpn := String(e.get("weapon", "any"))
	if wpn != "any" and wpn != wk:
		return false
	return randf() * 100.0 < float(e.get("chance", 100.0))
