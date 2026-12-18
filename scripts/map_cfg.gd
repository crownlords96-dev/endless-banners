class_name MapCfg
extends RefCounted
## Layered world maps made in the Rig Editor's "World map..." page (tools/map_editor.gd),
## saved in scripts/map_edits.gd:
##   M = {"active": map id the game shows,
##        "maps": {id: {
##          "n": title, "civ": civilization id, "h": picture height (px), "zoom": 1.0,
##          "parts": [{"x": left edge in map px, "w": width,
##                     "layers": [{"name", "p": png, "depth": parallax (1 = moves with the map),
##                                 "fx": none|drift|shimmer|sway|glow, "speed", "a": opacity}]}],
##          "points": [{"id", "x", "y", "kind": stage|boss|town|castle|port, "n": name, "stage": 1..}],
##          "paths":  [[point id, point id], ...],
##          "anchors": [{"id", "x", "y", "kind": label (region name) | fx (moving picture) | focus (camera start),
##                       "n": name, "p": strip png, "fr": frames, "fps", "size", "motion": none|bob|drift|spin}]
##          "ui": {"compass": png, "ribbon": png}}}}
## A map grows by adding a part to its right (a new Gemini picture that continues the coast).
## Points, paths and anchors are in map pixels (y from the top, 0..h).

const EDITS_PATH := "res://scripts/map_edits.gd"
const DIR := "res://assets/art/map"
const POINT_KINDS := ["stage", "boss", "town", "castle", "port"]
const ANCHOR_KINDS := ["label", "fx", "focus"]
const LAYER_FX := ["none", "drift", "shimmer", "sway", "glow"]
const ANCHOR_MOTION := ["none", "bob", "drift", "spin"]

static var _m = null
static var _tex := {}

static func edits() -> Dictionary:
	if _m == null:
		_m = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				var c: Dictionary = sc.get_script_constant_map()
				if c.get("M") is Dictionary:
					_m = (c["M"] as Dictionary).duplicate(true)
	return _m

static func use(m: Dictionary) -> void:
	_m = m
	_tex.clear()

## The map the game shows ({} = none: the old drawn road map is used).
static func active() -> Dictionary:
	var e := edits()
	var maps = e.get("maps", {})
	if not maps is Dictionary:
		return {}
	var m = maps.get(String(e.get("active", "")), {})
	if not m is Dictionary or not has_art(m):
		return {}
	return m

static func has_art(m: Dictionary) -> bool:
	for p in m.get("parts", []):
		for l in p.get("layers", []):
			if String(l.get("p", "")) != "":
				return true
	return false

## Width of the whole map in map pixels.
static func width(m: Dictionary) -> float:
	var w := 0.0
	for p in m.get("parts", []):
		w = maxf(w, float(p.get("x", 0)) + float(p.get("w", 0)))
	return maxf(w, 1.0)

static func height(m: Dictionary) -> float:
	return maxf(1.0, float(m.get("h", 768)))

## Stage stops sorted by their stage number.
static func stops(m: Dictionary) -> Array:
	var a: Array = m.get("points", []).filter(func(p): return int(p.get("stage", 0)) > 0)
	a.sort_custom(func(x, y): return int(x["stage"]) < int(y["stage"]))
	return a

## How many stages one trip across this map holds.
static func span(m: Dictionary) -> int:
	var s := stops(m)
	return int(s[-1]["stage"]) if not s.is_empty() else 0

## A game stage as a stage on this map: journeys repeat the map.
static func local_stage(m: Dictionary, stage: int) -> int:
	var n := span(m)
	if n <= 0:
		return 0
	return ((stage - 1) % n) + 1

static func lap(m: Dictionary, stage: int) -> int:
	var n := span(m)
	return int((stage - 1) / n) if n > 0 else 0

static func point(m: Dictionary, id: String) -> Dictionary:
	for p in m.get("points", []):
		if String(p.get("id", "")) == id:
			return p
	return {}

static func point_of_stage(m: Dictionary, local: int) -> Dictionary:
	for p in m.get("points", []):
		if int(p.get("stage", 0)) == local:
			return p
	return {}

## A picture: the imported one, or straight from the file (just added in the editor).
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
	if t == null and FileAccess.file_exists(path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			t = ImageTexture.create_from_image(im)
	if t != null:
		_tex[path] = t
	return t

static func forget(path: String) -> void:
	_tex.erase(path)
