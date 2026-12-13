class_name Emotes
## Collectible victory poses (Rig "emote_<id>"), played after the class's own
## victory pose. Some are level rewards, some come with the daily login streak.
## Save: Data.S["emotes"] = [owned ids], Data.S["emote"] = equipped id ("" = none).

const LIST := [
	{"id": "shrug", "n": "Shrug of Kings", "d": "Palms up. Was that all?", "lvl": 5},
	{"id": "flex", "n": "Iron Flex", "d": "Show the arm that won it.", "lvl": 10},
	{"id": "dust", "n": "Dust Off", "d": "Brush the battle off your shoulders.", "lvl": 15},
	{"id": "herald", "n": "Herald's Point", "d": "Point at the fallen, then at the sky.", "lvl": 20},
	{"id": "banner", "n": "Banner Wave", "d": "Raise your colours over the field.", "lvl": 30},
	{"id": "drum", "n": "War Drum", "d": "Beat the drum of victory.", "lvl": 40},
	{"id": "dragon", "n": "Dragon Roar", "d": "Roar, and a dragon's shadow roars with you.", "lvl": 60},
	{"id": "coins", "n": "Coin Shower", "d": "Throw gold to the crowd.", "day": 7},
	{"id": "minstrel", "n": "Minstrel Step", "d": "A little dance on the battlefield.", "day": 14},
	{"id": "taunt", "n": "Arena Taunt", "d": "Wave the crowd on. Who's next?", "day": 21},
]

static func info(id: String) -> Dictionary:
	for e in LIST:
		if e["id"] == id:
			return e
	return {}

static func how(e: Dictionary) -> String:
	if e.has("lvl"):
		return "Reach level %d" % int(e["lvl"])
	return "Daily login streak: day %d" % int(e["day"])

static func owned() -> Array:
	if Data.S == null:
		return []
	return Data.S.get("emotes", [])

## Owned and still in the game (a removed pose in an old save counts as not owned).
static func has(id: String) -> bool:
	return owned().has(id) and not info(id).is_empty()

static func equipped() -> String:
	if Data.S == null:
		return ""
	var id := String(Data.S.get("emote", ""))
	return id if has(id) else ""

static func equip(id: String) -> void:
	Data.S["emote"] = id if id == "" or has(id) else ""
	Data.save_game()

static func _grant(id: String) -> bool:
	var o: Array = owned().duplicate()
	if o.has(id):
		return false
	o.append(id)
	Data.S["emotes"] = o
	# the first pose won is put on right away
	if String(Data.S.get("emote", "")) == "":
		Data.S["emote"] = id
	return true

## Grants every level pose the hero has reached; returns the new ones' names.
## Also called on load, so heroes past level 5 get theirs.
static func sync_level() -> Array:
	var got := []
	if Data.S == null:
		return got
	var lv := int(Data.S["lvl"])
	for e in LIST:
		if e.has("lvl") and lv >= int(e["lvl"]) and _grant(e["id"]):
			got.append(e["n"])
	return got

## Called after a login claim with the new streak length.
static func on_streak(streak: int) -> String:
	for e in LIST:
		if e.has("day") and streak >= int(e["day"]) and _grant(e["id"]):
			return e["n"]
	return ""

## The streak day of the next streak pose not owned yet (0 = all owned).
static func next_day() -> int:
	for e in LIST:
		if e.has("day") and not has(e["id"]):
			return int(e["day"])
	return 0

## Colours of the burst when the hero plants the weapon for a pose: the worn
## Crown Treasury weapon effect, else the weapon's element, else gold.
## [bright core, main, deep].
static func plant_pal(el := "") -> Array:
	var fx := Treasury.fx_id()
	if fx != "":
		var pal := Treasury.fx_pal(fx)
		var hit := Treasury.fx_hit(fx)
		return [pal[1] if pal.size() > 1 else Color.WHITE, hit, pal[3] if pal.size() > 3 else hit.darkened(0.3)]
	if Data.ELEM.has(el):
		var c := Color(String(Data.ELEM[el]["c"]))
		return [c.lightened(0.6), c, c.darkened(0.35)]
	return [Color("#fff6c8"), Color("#ffd24a"), Color("#f28a1e")]
