class_name Tavern
## The Tavern (Yahya, Dec 16): four timed free chests plus keys for extra opens.
## Wooden = weapon repair materials, Silver = stars and star shards,
## Gold = gold commander heads and XP books, Legendary = gear blueprints.
## Keys drop at random from map duels and the Arena; every boss win gives a
## Legendary key (rare in the Arena). XP books come ONLY from here.
## State lives in Data.S["tav"] = {free: {id: {day, used, last}}, keys: {id: n}, items: {id: n}}.

## id, name, free opens a day (0 = no daily cap), seconds between free opens.
const CHESTS := [
	{"id": "wood", "n": "Wooden Chest", "per_day": 5, "cd": 5 * 60, "c": "#c98d4e"},
	{"id": "silver", "n": "Silver Chest", "per_day": 5, "cd": 2 * 3600, "c": "#dfe7f2"},
	{"id": "gold", "n": "Gold Chest", "per_day": 1, "cd": 0, "c": "#f2c14e"},
	{"id": "legend", "n": "Legendary Chest", "per_day": 0, "cd": 6 * 86400, "c": "#c58bff"},
]

## Reward ids besides repair materials (those go to Data.S["mats"]):
## "xp_s"/"xp_m"/"xp_l" XP books, "head" gold commander head,
## "shard:<commander id>" star shards, "bp:<slot>" gear blueprint,
## "reset_book" Skill Reset Book (resets a commander's talent tree; Gold chest, ~1 in 5).
## Storage belongs to the commander system (autoload "Cmdrs"); until it exists
## they are kept in Data.S["tav"]["items"].
const BOOKS := {"xp_s": ["s", "Small XP Book", 500, "#7fb2ff"], "xp_m": ["m", "XP Book", 2500, "#c58bff"], "xp_l": ["l", "Large XP Book", 10000, "#f2c14e"]}
const BP_SLOTS := ["helmet", "chest", "sword", "gloves", "knee", "boots"]
const BP_NAMES := {"helmet": "Helmet", "chest": "Chest Armour", "sword": "Sword", "gloves": "Gauntlet", "knee": "Knee Guard", "boots": "Boots"}

## Key drops. Map duel win: KEY_MAP chance of a wooden/silver/gold key (weighted).
const KEY_MAP := 0.15
const KEY_WEIGHTS := {"wood": 60, "silver": 30, "gold": 10}
## Arena win: KEY_ARENA chance of a key; KEY_ARENA_LEGEND chance that it is Legendary.
const KEY_ARENA := 0.25
const KEY_ARENA_LEGEND := 0.03

# ---------------- state ----------------

static func _st() -> Dictionary:
	var S = Data.S
	if not S.has("tav") or typeof(S["tav"]) != TYPE_DICTIONARY:
		S["tav"] = {}
	var t: Dictionary = S["tav"]
	for k in ["free", "keys", "items"]:
		if not t.has(k) or typeof(t[k]) != TYPE_DICTIONARY:
			t[k] = {}
	return t

static func chest(id: String) -> Dictionary:
	for c in CHESTS:
		if c["id"] == id:
			return c
	return {}

static func now() -> int:
	return int(Time.get_unix_time_from_system())

static func _free(id: String) -> Dictionary:
	var f: Dictionary = _st()["free"]
	if not f.has(id):
		f[id] = {"day": "", "used": 0, "last": 0}
	var e: Dictionary = f[id]
	var today := Time.get_date_string_from_system()
	if String(e.get("day", "")) != today:
		e["day"] = today
		e["used"] = 0
	return e

## Free opens left today (-1 = no daily cap).
static func free_left(id: String) -> int:
	var c := chest(id)
	if int(c["per_day"]) <= 0:
		return -1
	return maxi(0, int(c["per_day"]) - int(_free(id)["used"]))

## Seconds until the next free open (0 = ready now).
static func free_in(id: String) -> int:
	var c := chest(id)
	var e := _free(id)
	if int(c["per_day"]) > 0 and int(e["used"]) >= int(c["per_day"]):
		return _to_midnight()
	return maxi(0, int(e["last"]) + int(c["cd"]) - now())

static func free_ready(id: String) -> bool:
	return free_in(id) == 0

static func _to_midnight() -> int:
	var t := Time.get_time_dict_from_system()
	return maxi(1, 86400 - (int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"])))

static func keys(id: String) -> int:
	return int(_st()["keys"].get(id, 0))

static func add_key(id: String, n := 1) -> void:
	_st()["keys"][id] = keys(id) + n

static func count(item: String) -> int:
	return int(_st()["items"].get(item, 0))

static func add_item(item: String, n := 1) -> void:
	_st()["items"][item] = count(item) + n

## Fallback store only (before the commander system lands).
static func use_item(item: String, n := 1) -> bool:
	if count(item) < n:
		return false
	_st()["items"][item] = count(item) - n
	Data.save_game()
	return true

## Chests that can be opened right now (free or with a key): the lobby badge.
static func ready_count() -> int:
	var n := 0
	for c in CHESTS:
		if free_ready(c["id"]) or keys(c["id"]) > 0:
			n += 1
	return n

static func item_name(item: String) -> String:
	if item == "gold":
		return "Gold"
	if BOOKS.has(item):
		return String(BOOKS[item][1])
	if item == "head":
		return "Gold Head"
	if item == "reset_book":
		return "Skill Reset Book"
	if item.begins_with("shard:"):
		return "Star Shards"
	if item.begins_with("bp:"):
		return "%s Blueprint" % BP_NAMES.get(item.substr(3), "Gear")
	if Data.MATS.has(item):
		return String(Data.MATS[item]["n"])
	return item

static func item_color(item: String) -> Color:
	if item == "gold":
		return Color("#f2b03a")
	if BOOKS.has(item):
		return Color(BOOKS[item][3])
	if item == "head" or item.begins_with("shard:"):
		return Color("#f2c14e")
	if item == "reset_book":
		return Color("#e0574a")
	if item.begins_with("bp:"):
		return Color("#9fc7ff")
	if Data.MATS.has(item):
		return Color(Data.MATS[item]["c"])
	return Color.WHITE

static func cmdrs() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Cmdrs") if ml != null else null

## Hands one reward to the commander system (or the fallback store).
static func grant(item: String, n: int) -> void:
	if item == "gold":
		Data.S["gold"] = int(Data.S["gold"]) + n
		return
	if Data.MATS.has(item):
		Data.add_mat(item, n)
		return
	var c := cmdrs()
	if c != null:
		if BOOKS.has(item) and c.has_method("add_book"):
			c.call("add_book", BOOKS[item][0], n)
			return
		if item == "head" and c.has_method("add_heads"):
			c.call("add_heads", n)
			return
		if item == "reset_book" and c.has_method("add_reset_book"):
			c.call("add_reset_book", n)
			return
		if item.begins_with("shard:") and c.has_method("add_shards"):
			c.call("add_shards", item.substr(6), n)
			return
		if item.begins_with("bp:") and c.has_method("add_bp"):
			c.call("add_bp", item.substr(3), n)
			return
	add_item(item, n)

## A commander for star shards: one the player owns most of the time.
static func shard_cmdr() -> String:
	var c := cmdrs()
	var all: Array = []
	var own: Array = []
	if c != null and c.has_method("ids"):
		all = (c.call("ids") as Array).filter(func(i): return not BattlePass.only(String(i)) or bool(c.call("owned", i)))
		if c.has_method("owned"):
			own = all.filter(func(i): return bool(c.call("owned", i)))
	var cur := String(Data.S.get("cmdr", ""))
	if cur == "":
		cur = "cls:" + String(Data.S.get("cls", "knight"))
	if c != null and c.has_method("main_id"):
		cur = String(c.call("main_id"))
	if own.is_empty() and cur != "":
		own = [cur]
	if all.is_empty():
		all = own
	if all.is_empty():
		return "any"
	if not own.is_empty() and randf() < 0.7:
		return String(own[randi() % own.size()])
	return String(all[randi() % all.size()])

# ---------------- opening ----------------

## Opens one chest: free when ready, else with a key. Returns {item: n} (empty = could not open).
static func open(id: String, with_key := false) -> Dictionary:
	if chest(id).is_empty():
		return {}
	if with_key:
		if keys(id) <= 0:
			return {}
		_st()["keys"][id] = keys(id) - 1
	else:
		if not free_ready(id):
			return {}
		var e := _free(id)
		e["used"] = int(e["used"]) + 1
		e["last"] = now()
	var got := roll(id)
	for k in got:
		grant(k, int(got[k]))
	Data.save_game()
	return got

## What one chest gives (no state change).
## Gold on top of every chest (Yahya: gold comes from battles and ALL chests).
const GOLD := {"wood": [40, 80], "silver": [80, 150], "gold": [200, 350], "legend": [800, 1200]}

static func roll(id: String) -> Dictionary:
	var g := {}
	if GOLD.has(id):
		g["gold"] = randi_range(int(GOLD[id][0]), int(GOLD[id][1]))
	match id:
		"wood":
			g["stone"] = randi_range(2, 4)
			g["wood"] = randi_range(2, 4)
			if randf() < 0.4:
				g["iron"] = randi_range(1, 2)
			if randf() < 0.1:
				g["silver"] = 1
		"silver":
			var sh := "shard:" + shard_cmdr()
			g[sh] = randi_range(3, 8)
			if randf() < 0.05:
				g[sh] = int(g[sh]) + 20  # a whole star's worth, now and then
		"gold":
			g["xp_s"] = randi_range(2, 3)
			if randf() < 0.5:
				g["xp_m"] = 1
			if randf() < 0.1:
				g["xp_l"] = 1
			if randf() < 0.35:
				g["head"] = 1
			if randf() < 0.2:
				g["reset_book"] = 1
		"legend":
			var bp: String = "bp:" + String(BP_SLOTS[randi() % BP_SLOTS.size()])
			g[bp] = 1
			if randf() < 0.2:
				var b2: String = "bp:" + String(BP_SLOTS[randi() % BP_SLOTS.size()])
				g[b2] = int(g.get(b2, 0)) + 1
	return g

# ---------------- key drops ----------------

static func _pick_key() -> String:
	var tot := 0
	for k in KEY_WEIGHTS:
		tot += int(KEY_WEIGHTS[k])
	var r := randi() % tot
	for k in KEY_WEIGHTS:
		r -= int(KEY_WEIGHTS[k])
		if r < 0:
			return k
	return "wood"

## After a map duel win. Returns {key_id: n} (empty = none).
static func keys_from_map(boss: bool) -> Dictionary:
	var got := {}
	if randf() < KEY_MAP:
		got[_pick_key()] = 1
	if boss:
		got["legend"] = int(got.get("legend", 0)) + 1
	for k in got:
		add_key(k, int(got[k]))
	return got

## After an Arena win.
static func keys_from_arena() -> Dictionary:
	var got := {}
	if randf() < KEY_ARENA:
		var k := "legend" if randf() < KEY_ARENA_LEGEND else _pick_key()
		got[k] = 1
		add_key(k)
	return got

static func fmt_time(s: int) -> String:
	if s >= 86400:
		return "%dd %02dh" % [s / 86400, (s % 86400) / 3600]
	return "%02d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]

const ART := "res://assets/art/tavern/"

static func icon(item: String) -> String:
	if item == "gold":
		return "res://assets/icons/gold.png"
	if Data.MATS.has(item):
		return "res://assets/icons/mat_%s.png" % item
	if BOOKS.has(item):
		return ART + "item_%s.png" % item
	if item == "head":
		return ART + "item_head.png"
	if item == "reset_book":
		var rp := ART + "item_reset_book.png"
		return rp if ResourceLoader.exists(rp) else ART + "item_xp_l.png"
	if item.begins_with("shard:"):
		return ART + "item_shard.png"
	if item.begins_with("bp:"):
		var p := ART + "item_bp_%s.png" % item.substr(3)
		return p if ResourceLoader.exists(p) else ART + "item_bp.png"
	return ART + "item_shard.png"

static func chest_tex(id: String, opened := false) -> String:
	return ART + "chest_%s%s.png" % [id, "_open" if opened else ""]

static func key_tex(id: String) -> String:
	return ART + "key_%s.png" % id
