class_name Treasury
## The Crown Treasury: the game's official store catalogue.
##
## Leaders   - legendary hero looks, one "type" per class (Knight, Infantry, ...).
## Weapons   - weapon finishes for a class's weapon kind (any lance, sword, ...).
## Effects   - weapon effects: the trail a swing leaves and the colour of the hit.
## War Chests- a leader + their weapon + their effect together, cheaper than apart.
##
## Everything here is cosmetic: no power is sold. Purchases go through the Store
## autoload (Google Play Billing, test mode until billing is live), and owned ids
## live in Data.S["owned"] as "ldr_<id>", "wsk_<id>", "wfx_<id>", "pack_<id>".
## Equipped: Data.S["look"]["leader"], Data.S["wskin"] {cls: id}, Data.S["wfx"] id.

const TIERS := [
	{"n": "Epic", "c": "#b07ae8"},
	{"n": "Legendary", "c": "#f2b03a"},
	{"n": "Mythic", "c": "#ff6a4a"},
	{"n": "Royal", "c": "#3fe0ff"},  # was "Ascendant" (Yahya, Dec 18)
]
const KINDS := {"ldr": "Leader", "wsk": "Weapon", "wfx": "Effect", "pack": "War Chest"}
# Prices in GEMS (Dec 17; they were $2.99 etc., $1 = 100 gems). Old "$" prices from the
# Shop page still work: Store.to_gems() turns them into gems.
const PRICES := {"ldr": ["300", "300", "400", "500"], "wsk": ["200", "200", "250", "250"],
	"wfx": ["150", "150", "200", "250"], "pack": ["500", "500", "600", "800"]}

# Leaders: look = Look keys put on the hero; w = weapon finish, fx = effect in their War Chest.
# Ascendant champions (champ): a whole drawn hero of their own with a cut-out
# rig (assets/art/units/ldr_<id>.png, assets/art/rigs/ldr_<id>.png) holding
# their signature weapon. Worn only by a hero of their class. sig = their
# signature strike (Rig pose + battle effect), fx = the effect always on them.
const BASE_LEADERS := {
	"ashkar": {"n": "Ashkar the Twin Reaper", "s": "Ashkar", "cls": "infantry", "tier": 3, "t": "Bearer of the Spirit Flame",
		"d": "He walked out of the burning shrine with two sickles and a fire that never went out. Every cut leaves a ghost-light behind.",
		"champ": true, "sig": "twin", "look": {}, "w": "soulreaper", "fx": "spirit", "pack": "Twin Reaper War Chest"},
	"nox": {"n": "Nox the Void Lancer", "s": "Nox", "cls": "spears", "tier": 3, "t": "Herald of the Falling Star",
		"d": "His glaive was forged from a star that fell into the sea. When he thrusts, a comet follows.",
		"champ": true, "sig": "comet", "look": {}, "w": "starpiercer", "fx": "comet", "pack": "Void Lancer War Chest"},
	"sable": {"n": "Sable the Crimson Eye", "s": "Sable", "cls": "shooters", "tier": 3, "t": "Witch of the Blood Moon",
		"d": "She needs no bow. The eye on her staff opens, and the moon's red light strikes for her.",
		"champ": true, "sig": "orb", "look": {}, "w": "eyeofruin", "fx": "bloodmoon", "pack": "Crimson Eye War Chest"},
	"morvane": {"n": "Morvane the Pale Reaper", "s": "Morvane", "cls": "knight", "tier": 3, "t": "Lord of the Grave Garden",
		"d": "Flowers of green poison grow wherever his scythe has passed. He tends them like a gardener.",
		"champ": true, "sig": "reap", "look": {}, "w": "gravebloom", "fx": "venom", "pack": "Pale Reaper War Chest"},
	"tharok": {"n": "Tharok Sunhide", "s": "Tharok", "cls": "armored", "tier": 3, "t": "Chieftain of the Burning Sands",
		"d": "He hunted the sand-wyrm with his bare hands and made a cleaver of its fang. The desert shakes when it lands.",
		"champ": true, "sig": "quake", "look": {}, "w": "bonefang", "fx": "dunefury", "pack": "Sunhide War Chest"},
	"aldric": {"n": "Aldric the Dawnbreaker", "s": "Aldric", "cls": "knight", "tier": 1, "t": "Lord of the First Light",
		"d": "He rode out at sunrise against a host ten times his number, and the dawn rode with him.",
		"look": {"outfit": "dawn", "cloak": "dawn", "acc": "sun_crown", "hairc": "blond", "hair": "short"},
		"w": "dawnbreaker", "fx": "solar", "pack": "Dawnbreaker War Chest"},
	"valka": {"n": "Valka Stormrider", "s": "Valka", "cls": "knight", "tier": 0, "t": "Captain of the Thunder Riders",
		"d": "Her riders charge only when the sky turns black. Nobody has ever heard them coming.",
		"look": {"outfit": "storm", "cloak": "storm", "acc": "storm_circlet", "hairc": "white", "hair": "long"},
		"w": "stormcaller", "fx": "thunder", "pack": "Stormrider War Chest"},
	"tariq": {"n": "Tariq Lionheart", "s": "Tariq", "cls": "infantry", "tier": 1, "t": "Shield of the Seven Gates",
		"d": "He held the city gate alone for a night and a day, and the lions of the old walls roared for him.",
		"look": {"outfit": "lion", "cloak": "lion", "acc": "lion_crown", "hairc": "black", "hair": "short"},
		"w": "lionheart", "fx": "ember", "pack": "Lionheart War Chest"},
	"mei": {"n": "Mei of the Jade Gate", "s": "Mei", "cls": "infantry", "tier": 0, "t": "Blade-Dancer of the East",
		"d": "Her sword sings like wind through bamboo. Those who hear it see only petals falling.",
		"look": {"outfit": "jade", "cloak": "jade", "acc": "jade_circlet", "hairc": "black", "hair": "long"},
		"w": "jadeleaf", "fx": "petals", "pack": "Jade Gate War Chest"},
	"harun": {"n": "Harun the Sandstorm", "s": "Harun", "cls": "spears", "tier": 0, "t": "Warden of the Great Dunes",
		"d": "His pikemen march behind a wall of sand. When it settles, the battle is already over.",
		"look": {"outfit": "dune", "cloak": "dune", "acc": "sand_circlet", "hairc": "black", "hair": "short"},
		"w": "sandstorm", "fx": "desert", "pack": "Sandstorm War Chest"},
	"ingrid": {"n": "Ingrid Frostspear", "s": "Ingrid", "cls": "spears", "tier": 1, "t": "Queen of the Northern Ice",
		"d": "She broke the siege of the white fjord with one throw. The spear is still frozen in the cliff.",
		"look": {"outfit": "glacier", "cloak": "glacier", "acc": "ice_crown", "hairc": "white", "hair": "long"},
		"w": "glacier", "fx": "frost", "pack": "Frostspear War Chest"},
	"saba": {"n": "Saba Falcon-Eye", "s": "Saba", "cls": "shooters", "tier": 0, "t": "Huntress of the High Cliffs",
		"d": "Raised among falcons, she can split an arrow already in flight from a hundred paces.",
		"look": {"outfit": "falcon", "cloak": "falcon", "acc": "feather_circlet", "hairc": "brown", "hair": "long"},
		"w": "falconwing", "fx": "feathers", "pack": "Falcon-Eye War Chest"},
	"rook": {"n": "Rook Nightshade", "s": "Rook", "cls": "shooters", "tier": 1, "t": "Master of the Silent Bow",
		"d": "No one has seen his face. Only the purple mist where his arrows have passed.",
		"look": {"outfit": "nightshade", "cloak": "nightshade", "acc": "night_circlet", "hairc": "black", "hair": "long"},
		"w": "nightshade", "fx": "mist", "pack": "Nightshade War Chest"},
	"bastion": {"n": "Bastion the Iron King", "s": "Bastion", "cls": "armored", "tier": 1, "t": "Forge-Lord of the Mountain Halls",
		"d": "He forged his own crown from the gates of the castle he could not be driven from.",
		"look": {"outfit": "ironking", "cloak": "ironking", "acc": "iron_crown", "hairc": "white", "hair": "short"},
		"w": "kingsforge", "fx": "molten", "pack": "Iron King War Chest"},
	"obsidian": {"n": "The Obsidian Warden", "s": "Obsidian Warden", "cls": "armored", "tier": 2, "t": "Keeper of the Void Gate",
		"d": "A guardian of black glass from beyond the last land. Where the maul falls, the world cracks open.",
		"look": {"outfit": "obsidian", "cloak": "void", "acc": "void_crown", "hairc": "black", "hair": "short"},
		"w": "voidrock", "fx": "void", "pack": "Void Gate War Chest"},
}
const BASE_ORDER := ["ashkar", "nox", "sable", "morvane", "tharok", "aldric", "valka", "tariq", "mei", "harun", "ingrid", "saba", "rook", "bastion", "obsidian"]

## The store's leaders: the built-in ones with Yahya's Shop page changes on top
## (name, title, tier, class, civilization ...) and the new characters he added.
static var LEADERS: Dictionary = _leaders()
static var LEADER_ORDER: Array = _order()

static func _leaders() -> Dictionary:
	var out: Dictionary = BASE_LEADERS.duplicate(true)
	var add: Dictionary = ShopCfg.new_leaders()
	for id in add:
		var l: Dictionary = add[id].duplicate(true)
		for k in ["n", "s", "cls", "t", "d", "w", "fx", "pack"]:
			if not l.has(k):
				l[k] = ""
		l["tier"] = int(l.get("tier", 3))
		if not l.has("look"):
			l["look"] = {}
		out[String(id)] = l
	for id in out:
		var it := ShopCfg.item("ldr_" + String(id))
		for k in ["n", "s", "t", "d", "tier", "cls", "civ", "sig"]:
			if it.has(k) and it[k] != null and str(it[k]) != "":
				out[id][k] = int(it[k]) if k == "tier" else it[k]
		var pk := ShopCfg.item("pack_" + String(id))
		if String(pk.get("n", "")) != "":
			out[id]["pack"] = pk["n"]
	return out

static func _order() -> Array:
	var out: Array = BASE_ORDER.duplicate()
	for id in ShopCfg.new_leaders():
		if not String(id) in out:
			out.append(String(id))
	return out

## Re-read the Shop page's changes (the Rig Editor calls this after editing).
static func reload() -> void:
	LEADERS = _leaders()
	LEADER_ORDER = _order()

## The cut-out rig of a champion: ldr_<id>, or the one a new character was made with.
static func rig_of(id: String) -> String:
	return String(LEADERS.get(id, {}).get("rig", "ldr_" + id))

# Weapon finishes. m = metal (light, mid, dark), a = colour that replaces wraps,
# gems and paint. Works on every weapon of the class's kind.
# cls "all": every weapon and shield of every commander (the Battle Pass looks, never sold;
# scripts/b3d/weapon_look3d.gd carves them).
const WSKINS := {
	"north": {"n": "Northern Steel", "cls": "all", "tier": 3, "m": ["#aabdd3", "#58718f", "#1c2a3f"], "a": "#62c8ff",
		"d": "Cold blue steel, knotwork carved down the blade, a medallion at the guard. Northern light runs in the carving."},
	"kingsgold": {"n": "King's Gold", "cls": "all", "tier": 3, "m": ["#cfcac6", "#7f7a80", "#2e2b34"], "a": "#eda52c",
		"d": "Dark steel written in gold, a royal grip and the king's medallion. The gold lights up with every blow."},
	"soulreaper": {"n": "Soulreaper Blade", "cls": "infantry", "tier": 3, "m": ["#e8fff8", "#7fd8c8", "#1e4a4a"], "a": "#5ff0d0",
		"d": "Pale steel with a teal spirit-flame burning along the edge."},
	"starpiercer": {"n": "Starpiercer Glaive", "cls": "spears", "tier": 3, "m": ["#e8f4ff", "#6a8ac8", "#141e3e"], "a": "#5fd8ff",
		"d": "Night-black shaft, a head of fallen-star crystal that glows cyan."},
	"eyeofruin": {"n": "Eye of Ruin Bow", "cls": "shooters", "tier": 3, "m": ["#ffd8d0", "#a83a3a", "#2a0a10"], "a": "#ff3a4a",
		"d": "Blood-red wood with a crimson eye set in the grip that never blinks."},
	"gravebloom": {"n": "Gravebloom Lance", "cls": "knight", "tier": 3, "m": ["#f0f0f8", "#8a8aa8", "#24243a"], "a": "#9aff4a",
		"d": "Grave-iron wound with thorny vines whose flowers drip green venom."},
	"bonefang": {"n": "Bonefang Hammer", "cls": "armored", "tier": 3, "m": ["#fff8e0", "#e8d0a0", "#6a4a2a"], "a": "#f28a1e",
		"d": "Wyrm bone bound with sun-dyed leather, warm as desert stone."},
	"dawnbreaker": {"n": "Dawnbreaker Lance", "cls": "knight", "tier": 1, "m": ["#fffbe8", "#f6d77a", "#b0801e"], "a": "#ffffff",
		"d": "White gold that glows like the first light over the hills."},
	"stormcaller": {"n": "Stormcaller Lance", "cls": "knight", "tier": 0, "m": ["#e8f4ff", "#8fb4e8", "#3a5a9a"], "a": "#fff27a",
		"d": "Blue steel with a lightning-yellow pennant that crackles before a charge."},
	"lionheart": {"n": "Lionheart Blade", "cls": "infantry", "tier": 1, "m": ["#fff2c8", "#e8a83a", "#8a4a10"], "a": "#c8343a",
		"d": "Red-gold steel with a lion's mane carved along the fuller."},
	"jadeleaf": {"n": "Jadeleaf Sword", "cls": "infantry", "tier": 0, "m": ["#e8fff0", "#7fdcaa", "#2a8a5a"], "a": "#ff9ac8",
		"d": "A blade of polished jade, light as a leaf, with a cherry-blossom tassel."},
	"sandstorm": {"n": "Sandstorm Pike", "cls": "spears", "tier": 0, "m": ["#fff2d0", "#d8b070", "#8a6230"], "a": "#3a8ad8",
		"d": "Sun-bleached bronze with a sky-blue banner of the dune tribes."},
	"glacier": {"n": "Glacier Spear", "cls": "spears", "tier": 1, "m": ["#ffffff", "#a8e4ff", "#4a8ac8"], "a": "#e8f8ff",
		"d": "Cut from ice that never melts. Frost creeps along the shaft."},
	"falconwing": {"n": "Falconwing Bow", "cls": "shooters", "tier": 0, "m": ["#f8f0d8", "#c8a26b", "#6a4a2a"], "a": "#5fd16a",
		"d": "Bent like a falcon's wing, strung with green silk from the cliff villages."},
	"nightshade": {"n": "Nightshade Bow", "cls": "shooters", "tier": 1, "m": ["#d8c8f0", "#7a5aa8", "#2a1a4a"], "a": "#c58cff",
		"d": "Black wood that drinks the light, with purple fletching that leaves a mist."},
	"kingsforge": {"n": "Kingsforge Hammer", "cls": "armored", "tier": 1, "m": ["#ffe8c0", "#f28a3a", "#8a2a10"], "a": "#ffd24a",
		"d": "Still glowing from the royal forge. Every blow throws out sparks."},
	"voidrock": {"n": "Voidrock Maul", "cls": "armored", "tier": 2, "m": ["#e8d0ff", "#6a3aa8", "#1a0e2e"], "a": "#ff5ad8",
		"d": "Black glass from beyond the last land, with a violet crack of the void inside."},
}

# Weapon effects. pal = trail colours (edge, bright, body, deep, spark), the same
# shape as the move palettes in vfx.gd. hit = colour of the hit slash and sparks.
const EFFECTS := {
	"spirit": {"n": "Spirit Flame", "tier": 3, "pal": ["#ffffff", "#d8fff6", "#5ff0d0", "#0e6a7a", "#aaffee"], "hit": "#5ff0d0",
		"d": "Teal ghost-fire follows every cut and flickers where it lands."},
	"comet": {"n": "Cyan Comet", "tier": 3, "pal": ["#ffffff", "#e0f8ff", "#5fd8ff", "#1a3ad8", "#ffffff"], "hit": "#7fe8ff",
		"d": "A streak of starlight with a burning comet tail."},
	"bloodmoon": {"n": "Blood Moon", "tier": 3, "pal": ["#ffe8e0", "#ff7a6a", "#d81e2a", "#4a0a14", "#ffb0a0"], "hit": "#ff3a4a",
		"d": "Crimson moonlight bleeds from every strike."},
	"venom": {"n": "Venom Wisp", "tier": 3, "pal": ["#f4ffe0", "#c8ff6a", "#6ad82a", "#1a5a1a", "#e8ff9a"], "hit": "#9aff4a",
		"d": "Green poison mist curls behind the blade like smoke."},
	"dunefury": {"n": "Dune Fury", "tier": 3, "pal": ["#fffbe0", "#ffd27a", "#f28a1e", "#8a3a10", "#fff27a"], "hit": "#ffb12a",
		"d": "Burning sand and sun-fire burst from every blow."},
	"solar": {"n": "Solar Flare", "tier": 1, "pal": ["#ffffff", "#fff6c8", "#ffd24a", "#f28a1e", "#ffffff"], "hit": "#ffd24a",
		"d": "Every swing leaves a golden streak of sunlight."},
	"thunder": {"n": "Thunder Arc", "tier": 0, "pal": ["#ffffff", "#eaf8ff", "#9fdcff", "#4c6aff", "#fff27a"], "hit": "#9fdcff",
		"d": "Blue-white lightning with yellow sparks."},
	"ember": {"n": "Ember Trail", "tier": 1, "pal": ["#fff2c8", "#ffb12a", "#f2642a", "#a8281e", "#ffd24a"], "hit": "#ff8a3a",
		"d": "A trail of flame and glowing embers."},
	"petals": {"n": "Jade Petals", "tier": 0, "pal": ["#ffffff", "#ffd8ec", "#ff9ac8", "#2fa86a", "#ffffff"], "hit": "#ff9ac8",
		"d": "Pink blossoms swirl behind the blade."},
	"blossom": {"n": "Black Blossom", "tier": 3, "pal": ["#ffe8ec", "#ff5a6e", "#b0122c", "#140810", "#ff9aa8"], "hit": "#e0243f",
		"d": "Black and crimson petals fall from every cut."},
	"desert": {"n": "Desert Wind", "tier": 0, "pal": ["#fffbe8", "#f2dca8", "#d8b070", "#8a6230", "#ffffff"], "hit": "#f2dca8",
		"d": "A sweep of golden sand."},
	"frost": {"n": "Frost Wake", "tier": 1, "pal": ["#ffffff", "#e8f8ff", "#a8e4ff", "#4a8ac8", "#ffffff"], "hit": "#bfe8ff",
		"d": "Icy mist and snow crystals."},
	"aurora": {"n": "Northern Lights", "tier": 3, "pal": ["#f0fff8", "#a8ffd8", "#38f090", "#5a48d8", "#7fe0ff"], "hit": "#5affb0",
		"d": "Green, blue and violet light drifts along the blade."},
	"coldriver": {"n": "Cold River", "tier": 3, "pal": ["#ffffff", "#d8ecff", "#8fb8e8", "#3a5a8a", "#e0485a"], "hit": "#a8d0ff",
		"d": "A howling wind and the ice of the Yi river follow the blade."},
	"desertnight": {"n": "Desert Night", "tier": 3, "pal": ["#fff6dc", "#f0cf90", "#c8904a", "#2a2458", "#ffe08a"], "hit": "#ffd27a",
		"d": "Dark sand and small stars rise from every cut."},
	"feathers": {"n": "Wind Feathers", "tier": 0, "pal": ["#ffffff", "#e8ffe0", "#8fe07a", "#3a8a3a", "#ffffff"], "hit": "#8fe07a",
		"d": "Green gusts and feathers ride every arrow."},
	"mist": {"n": "Shadow Mist", "tier": 1, "pal": ["#f0e0ff", "#c58cff", "#7a3ad8", "#2a1a4a", "#ff9aff"], "hit": "#c58cff",
		"d": "Purple shadow that lingers where you strike."},
	"molten": {"n": "Molten Sparks", "tier": 1, "pal": ["#ffffff", "#ffe27a", "#ff8a2a", "#c8341e", "#fff27a"], "hit": "#ffb12a",
		"d": "Showers of forge sparks on every blow."},
	"void": {"n": "Void Rift", "tier": 2, "pal": ["#ffffff", "#ffb0f0", "#d84ae8", "#3a0e6a", "#7fe8ff"], "hit": "#e85aff",
		"d": "The air itself cracks open in violet light."},
}

# ---------------- catalogue ----------------
static func kind_of(pid: String) -> String:
	var k := pid.get_slice("_", 0)
	return k if KINDS.has(k) else ""

static func key_of(pid: String) -> String:
	return pid.substr(pid.find("_") + 1)

static func has_item(pid: String) -> bool:
	var k := kind_of(pid)
	var id := key_of(pid)
	match k:
		"ldr", "pack": return LEADERS.has(id)
		"wsk": return WSKINS.has(id)
		"wfx": return EFFECTS.has(id)
	return false

## {pid (Play product id), n, price, tier, d} for any store id, {} if unknown.
static func item(pid: String) -> Dictionary:
	if not has_item(pid):
		return {}
	var k := kind_of(pid)
	var id := key_of(pid)
	var src: Dictionary
	match k:
		"ldr", "pack": src = LEADERS[id]
		"wsk": src = WSKINS[id]
		_: src = EFFECTS[id]
	var tier := int(src["tier"])
	var nm := String(src["pack"]) if k == "pack" else String(src["n"])
	var d := String(src["d"])
	if k in ["wsk", "wfx"]:
		# Yahya's Shop page: new name, words and tier for weapons and effects
		tier = clampi(int(ShopCfg.val(pid, "tier", tier)), 0, TIERS.size() - 1)
		nm = String(ShopCfg.val(pid, "n", nm))
		d = String(ShopCfg.val(pid, "d", d))
	elif k == "pack":
		d = String(ShopCfg.val(pid, "d", d))
	return {"pid": pid, "n": nm, "price": ShopCfg.price(pid, PRICES[k][tier]), "tier": tier, "d": d, "kind": k}

## Every product id in the Treasury, in shop order.
static func all_ids() -> Array:
	var out := []
	for id in LEADER_ORDER:
		out.append("pack_" + id)
		out.append("ldr_" + id)
		out.append("wsk_" + String(LEADERS[id]["w"]))
		out.append("wfx_" + String(LEADERS[id]["fx"]))
	return out

## What a War Chest holds.
static func pack_parts(id: String) -> Array:
	var l: Dictionary = LEADERS[id]
	return ["ldr_" + id, "wsk_" + String(l["w"]), "wfx_" + String(l["fx"])]

## Bought apart, what the War Chest's parts would cost (in gems).
static func pack_full_price(id: String) -> float:
	var sum := 0.0
	for p in pack_parts(id):
		sum += Store.to_gems(String(item(p)["price"]))
	return sum

static func owns(pid: String) -> bool:
	if Data.S == null:
		return false
	var owned: Array = Data.S.get("owned", [])
	if pid in owned:
		return true
	if kind_of(pid) == "pack":
		for p in pack_parts(key_of(pid)):
			if not p in owned:
				return false
		return true
	return false

static func tier_col(t: int) -> Color:
	return Color(String(TIERS[clampi(t, 0, TIERS.size() - 1)]["c"]))

# ---------------- equipping ----------------
static func worn_leader() -> String:
	if Data.S == null:
		return ""
	return String(Look.get_look().get("leader", ""))

## Put a leader's look on the hero (the hero keeps their own face and beard).
static func wear_leader(id: String) -> void:
	if Data.S == null or not LEADERS.has(id) or not owns("ldr_" + id):
		return
	if is_champ(id) and String(LEADERS[id]["cls"]) != String(Data.S.get("cls", "")):
		return  # a champion only takes the place of a hero of their class
	var look := Look.get_look()
	var l: Dictionary = LEADERS[id]["look"]
	for k in l:
		look[k] = l[k]
	look["leader"] = id
	Data.save_game()

## The look worn for a class. "leader" = what the army's leader carries, his own look first
## (asked that way by scripts/b3d, whose stand-alone page has a small stand-in for this class).
static func skin_of(cls: String) -> String:
	if cls == "leader":
		return my_look()
	if Data.S == null:
		return ""
	var m = Data.S.get("wskin", {})
	if typeof(m) != TYPE_DICTIONARY:
		return ""
	for c in ["all", cls]:
		var id := String(m.get(c, ""))
		if WSKINS.has(id) and owns("wsk_" + id):
			return id
	return ""

## The look a commander's weapon wears: his own choice (the Weapons page), else the one worn
## for his class or for all.
static func look_of(cmdr: String) -> String:
	if Data.S == null:
		return ""
	var m = Data.S.get("cskin", {})
	if typeof(m) == TYPE_DICTIONARY and m.has(cmdr):
		var id := String(m[cmdr])
		if id == "" or (WSKINS.has(id) and owns("wsk_" + id)):
			return id
	return skin_of(String(Data.S["cls"]) if cmdr == Cmdrs.main_id() else String(RigTweaks.T.get(cmdr, {}).get("_game", {}).get("cls", "")))

static func set_look(cmdr: String, id: String) -> void:
	if Data.S == null or (id != "" and not (WSKINS.has(id) and owns("wsk_" + id))):
		return
	if typeof(Data.S.get("cskin")) != TYPE_DICTIONARY:
		Data.S["cskin"] = {}
	Data.S["cskin"][cmdr] = id
	Look.clear_cache()
	Data.save_game()

## What the army's leader carries into battle.
static func my_look() -> String:
	return look_of(Cmdrs.main_id()) if Data.S != null and Data.S.has("cls") else ""

static func for_all(id: String) -> bool:
	return String(WSKINS.get(id, {}).get("cls", "")) == "all"

## The class a finish is shown for: one for all weapons is shown on the player's own.
static func cls_of(id: String) -> String:
	var c := String(WSKINS[id]["cls"])
	return c if c != "all" else (String(Data.S["cls"]) if Data.S != null else "infantry")

## "sword", "bow"... or "weapon and shield" for the looks that fit them all.
static func kind_word(id: String) -> String:
	return "weapon and shield" if String(WSKINS[id]["cls"]) == "all" else String(Data.ARM_KIND[cls_of(id)]).to_lower().trim_suffix("s")

static func set_skin(cls: String, id: String) -> void:
	if Data.S == null:
		return
	if not Data.S.has("wskin") or typeof(Data.S["wskin"]) != TYPE_DICTIONARY:
		Data.S["wskin"] = {}
	if id == "" or (WSKINS.has(id) and owns("wsk_" + id)):
		# one look at a time: a finish for one class takes the look for all weapons off, and back
		var all: bool = id != "" and String(WSKINS[id]["cls"]) == "all"
		Data.S["wskin"].erase("all")
		Data.S["wskin"]["all" if all else cls] = id
		Data.S.erase("cskin")   # worn from the shop or won in the pass: for every commander again
	Look.clear_cache()
	Data.save_game()

static func fx_id() -> String:
	if Data.S == null:
		return ""
	var id := String(Data.S.get("wfx", ""))
	if EFFECTS.has(id) and owns("wfx_" + id):
		return id
	# a worn champion always carries their own effect
	var ch := champion()
	return String(LEADERS[ch]["fx"]) if ch != "" else ""

static func is_champ(id: String) -> bool:
	return LEADERS.has(id) and bool(LEADERS[id].get("champ", false))

## The champion this look puts on a hero of class cls ("" when none: not a
## champion, not owned, or another class).
static func champ_for(look: Dictionary, cls: String) -> String:
	var id := String(look.get("leader", ""))
	if not is_champ(id) or String(LEADERS[id]["cls"]) != cls or not owns("ldr_" + id):
		return ""
	return id

## The champion the current hero is wearing, "" if none.
static func champion() -> String:
	if Data.S == null:
		return ""
	return champ_for(Look.get_look(), String(Data.S.get("cls", "")))

## Signature strike of a rig ("ldr_ashkar" -> "twin"), "" for everyone else.
static func sig_of_rig(rid: String) -> String:
	return String(RigData.RIGS.get(rid, {}).get("sig", ""))

static func set_fx(id: String) -> void:
	if Data.S == null:
		return
	if id == "" or (EFFECTS.has(id) and owns("wfx_" + id)):
		Data.S["wfx"] = id
	Data.save_game()

static func fx_pal(id: String) -> Array:
	var out := []
	for c in EFFECTS.get(id, EFFECTS["solar"])["pal"]:
		out.append(Color(String(c)))
	return out

static func fx_hit(id: String) -> Color:
	return Color(String(EFFECTS.get(id, EFFECTS["solar"])["hit"]))

# ---------------- weapon finish recolour ----------------
## Recolour weapon pixels: grey metal follows the finish's metal by brightness,
## coloured paint, wraps and gems take the finish's accent hue.
static func skin_pixel(c: Color, id: String) -> Color:
	if c.a < 0.05 or not WSKINS.has(id):
		return c
	var s: Dictionary = WSKINS[id]
	var nc: Color
	if c.s < 0.2:
		var m: Array = s["m"]
		var lo := Color(String(m[2]))
		var mid := Color(String(m[1]))
		var hi := Color(String(m[0]))
		nc = lo.lerp(mid, c.v / 0.6) if c.v < 0.6 else mid.lerp(hi, (c.v - 0.6) / 0.4)
	elif c.v < 0.25:
		return c
	else:
		var a := Color(String(s["a"]))
		nc = Color.from_hsv(a.h, clampf(a.s * (0.6 + c.s * 0.6), 0.0, 1.0), clampf(a.v * (0.5 + c.v * 0.6), 0.0, 1.0))
	nc.a = c.a
	return nc

static var _icons := {}

## A weapon picture (icon or rig blade) in a finish, cached.
static func skin_texture(tex: Texture2D, id: String) -> Texture2D:
	if tex == null or id == "" or not WSKINS.has(id):
		return tex
	var key := "%s|%s" % [tex.resource_path if tex.resource_path != "" else str(tex.get_rid()), id]
	if _icons.has(key):
		return _icons[key]
	var im := tex.get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a >= 0.05:
				im.set_pixel(x, y, skin_pixel(c, id))
	var out := ImageTexture.create_from_image(im)
	_icons[key] = out
	return out

## The class's own carried weapon icon path (signature weapon, else the first in its list).
static func weapon_icon(cls: String) -> String:
	var w: Dictionary = Data.sig(cls) if Data.S != null else {}
	if w.is_empty():
		w = Data.arm_list(cls)[0]
	return Data.arm_icon(w)
