class_name ShopCfg
## Yahya's store changes, made in the Rig Editor's Shop page (tools/shop_editor.gd)
## and saved in scripts/shop_edits.gd. Everything falls back to the game's own
## values, so an empty file changes nothing.
##   hide    store ids not shown in the store (ldr_, pack_, wsk_, wfx_, gold_, mv_)
##   items   {store id: {n, t, d, price, tier, cls, civ}}: price in gems "300" (old "$2.99" = 300 gems; gold swords: gold coins)
##   cards   {card key: [frames, ms]}: animated cards made from a GIF (key = leader id, w_<weapon>)
##   leaders {id: leader}: new characters for the store, same fields as Treasury.LEADERS + rig
##   theme   {skin, text, labels {Details: ..}}: the store's buttons
##   tabs    {tab id: {n, hide}}: the categories down the store's left rail

const EDITS_PATH := "res://scripts/shop_edits.gd"
## Button skins: the gold victory-page plate tinted, and the text colour on it.
const SKINS := {
	"gold": ["Gold (victory page)", Color(1, 1, 1), Color("#3b1a05")],
	"jade": ["Jade", Color(0.55, 1.2, 0.8), Color("#06301c")],
	"crimson": ["Crimson", Color(1.25, 0.45, 0.4), Color("#fff2c8")],
	"azure": ["Azure", Color(0.5, 0.9, 1.45), Color("#08203f")],
	"violet": ["Violet", Color(0.95, 0.55, 1.4), Color("#fff2c8")],
	"silver": ["Silver", Color(0.82, 0.86, 1.25), Color("#1c2230")],
	"night": ["Night", Color(0.42, 0.42, 0.55), Color("#ffe6a0")],
}
## The words on the store's buttons that Yahya can change.
const LABELS := ["Details", "Buy", "Wear", "✓ In use", "Owned"]
## Signature strikes a new champion can use (the five built-in champions' own).
const SIGS := ["", "twin", "comet", "orb", "reap", "quake"]
## civilizations: Data.CIVS once the intro work is in, this list until then
const CIVS_FALLBACK := [{"id": "spain", "n": "Spain"}, {"id": "china", "n": "China"}, {"id": "japan", "n": "Japan"},
	{"id": "korea", "n": "Korea"}, {"id": "arabia", "n": "Arabia"}, {"id": "ottomans", "n": "Ottomans"},
	{"id": "byzantium", "n": "Byzantium"},
	{"id": "sparta", "n": "Sparta"}, {"id": "egypt", "n": "Egypt"}, {"id": "scotland", "n": "Scotland"}]

static var _e = null

## The edits in use. The Shop page passes its unsaved ones with use().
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

## Read scripts/shop_edits.gd again next time.
static func forget() -> void:
	_e = null

static func hidden(pid: String) -> bool:
	return pid in edits().get("hide", [])

static func item(pid: String) -> Dictionary:
	return edits().get("items", {}).get(pid, {})

static func val(pid: String, k: String, def):
	var v = item(pid).get(k, null)
	if v == null or (v is String and v == ""):
		return def
	return v

static func price(pid: String, def: String) -> String:
	return String(val(pid, "price", def))

## [frames, ms] of an animated card made in the Shop page, [] if none.
static func card(key: String) -> Array:
	return edits().get("cards", {}).get(key, [])

static func new_leaders() -> Dictionary:
	return edits().get("leaders", {})

static func skin() -> Array:
	var s := String(edits().get("theme", {}).get("skin", "gold"))
	var sk: Array = SKINS.get(s, SKINS["gold"])
	var tc := String(edits().get("theme", {}).get("text", ""))
	return [sk[1], Color(tc) if tc != "" else sk[2]]

## A store button's words: "Buy · $2.99" keeps its price after the new word.
static func label(t: String) -> String:
	var labels: Dictionary = edits().get("theme", {}).get("labels", {})
	for k in labels:
		var nw := String(labels[k])
		if nw == "":
			continue
		if t == k:
			return nw
		if t.begins_with(String(k) + " ·"):
			return nw + t.substr(String(k).length())
	return t

static func tab_name(id: String, def: String) -> String:
	var n := String(edits().get("tabs", {}).get(id, {}).get("n", ""))
	return n if n != "" else def

static func tab_hidden(id: String) -> bool:
	return bool(edits().get("tabs", {}).get(id, {}).get("hide", false))

static func civs() -> Array:
	var c = Data.get("CIVS")
	return c if c is Array and not (c as Array).is_empty() else CIVS_FALLBACK

static func civ_name(id: String) -> String:
	for c in civs():
		if String(c["id"]) == id:
			return String(c["n"])
	return id.capitalize()
