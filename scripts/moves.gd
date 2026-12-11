class_name Moves
extends RefCounted
## Hero moves: every class has its own move tree of six special combat moves in
## three tiers. A move is learned (and ranked up to 3) with skill points, then put
## into one of the two move buttons of the battle pad ("m1", "m2").
## Ranks live in Data.S["sk"] as "m:<id>", so Meta.points_spent() and the skill
## reset already count them. The two equipped moves are Data.S["moves"].
##
## kind (how the move hits, see battle.gd _move_attack):
##   arc   wide crescent in front          fan   several quick cuts in a fan
##   dash  rush to the foe, sure hit        spin  hits all around the hero
##   wave  rolls along the ground lane      rise  rising cut that stuns
##   sky   bolt from the sky, sure hit      beam  piercing line along the lane
##   slam  overhead blow with a wide ring
## fx: "water" or "storm" (the look of the effect); el: element used by the hits.
## Original moves and art, inspired by the reference sheets Yahya sends.

const TIER_LVL := [3, 12, 25]
const MAX_RANK := 3
const RANK_BONUS := 0.2   # +20% power per rank after the first

const TREES := {
	"knight": [
		{"id": "storm_lance", "n": "Storm Lance", "tier": 0, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Charge through the foe on a streak of lightning."},
		{"id": "crescent_ride", "n": "Crescent Ride", "tier": 0, "kind": "arc", "fx": "water", "el": "ice", "mult": 1.15, "hits": 2, "cost": 3, "cd": 5.0, "d": "Two wide crescents of water from the saddle."},
		{"id": "thunder_fan", "n": "Thunder Fan", "tier": 1, "kind": "fan", "fx": "storm", "el": "lightning", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Four crackling cuts spread like a fan."},
		{"id": "tidal_trample", "n": "Tidal Trample", "tier": 1, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "A wave rolls down your lane and crashes into the foe."},
		{"id": "skyfall_charge", "n": "Skyfall Charge", "tier": 2, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 3.5, "hits": 1, "cost": 5, "cd": 9.0, "stun": 1.0, "sky": true, "d": "Charge in as lightning falls on the foe. Stuns."},
		{"id": "maelstrom_gallop", "n": "Maelstrom Gallop", "tier": 2, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.85, "hits": 5, "cost": 5, "cd": 9.0, "d": "Circle in a whirlpool that hits five times."},
	],
	"infantry": [
		{"id": "crescent_tide", "n": "Crescent Tide", "tier": 0, "kind": "arc", "fx": "water", "el": "ice", "mult": 1.15, "hits": 2, "cost": 3, "cd": 5.0, "d": "Two great crescents of water from your blade."},
		{"id": "rising_fang", "n": "Rising Fang", "tier": 0, "kind": "rise", "fx": "storm", "el": "lightning", "mult": 2.0, "hits": 1, "cost": 3, "cd": 6.0, "stun": 1.2, "d": "A rising cut wrapped in lightning. Stuns."},
		{"id": "riptide_spin", "n": "Riptide Spin", "tier": 1, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Spin inside a ring of water, hitting all around."},
		{"id": "static_edge", "n": "Static Edge", "tier": 1, "kind": "fan", "fx": "storm", "el": "lightning", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Four fast cuts that leave sparks in the air."},
		{"id": "maelstrom_blade", "n": "Maelstrom Blade", "tier": 2, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.75, "hits": 6, "cost": 5, "cd": 9.0, "heal": 0.12, "d": "A roaring whirlpool, six hits. Heals you a little."},
		{"id": "heaven_splitter", "n": "Heaven Splitter", "tier": 2, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Raise your sword and split the sky over the foe."},
	],
	"spears": [
		{"id": "lightning_lunge", "n": "Lightning Lunge", "tier": 0, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Leap forward spear first, trailing lightning."},
		{"id": "undertow_sweep", "n": "Undertow Sweep", "tier": 0, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.0, "hits": 1, "cost": 3, "cd": 5.0, "d": "A low sweep sends a wave along the ground."},
		{"id": "spiral_pike", "n": "Spiral Pike", "tier": 1, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Whirl the spear in a spiral of water."},
		{"id": "rising_spear", "n": "Rising Spear", "tier": 1, "kind": "rise", "fx": "storm", "el": "lightning", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "stun": 1.2, "d": "Flip the foe up with the spear tip. Stuns."},
		{"id": "thunder_piercer", "n": "Thunder Piercer", "tier": 2, "kind": "beam", "fx": "storm", "el": "lightning", "mult": 1.3, "hits": 3, "cost": 5, "cd": 9.0, "d": "A thrust so fast it throws lightning down the lane."},
		{"id": "whirlpool_fortress", "n": "Whirlpool Fortress", "tier": 2, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.8, "hits": 4, "cost": 5, "cd": 9.0, "brace": 2.0, "d": "Spin, then brace inside the whirlpool and counter."},
	],
	"shooters": [
		{"id": "storm_arrow", "n": "Storm Arrow", "tier": 0, "kind": "beam", "fx": "storm", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 5.0, "d": "An arrow that flies as a bolt of lightning."},
		{"id": "tide_shot", "n": "Tide Shot", "tier": 0, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.0, "hits": 1, "cost": 3, "cd": 5.0, "d": "An arrow into the ground raises a running wave."},
		{"id": "fan_of_sparks", "n": "Fan of Sparks", "tier": 1, "kind": "fan", "fx": "storm", "el": "lightning", "mult": 0.65, "hits": 5, "cost": 4, "cd": 7.0, "ranged": true, "d": "Five charged arrows loosed in a fan."},
		{"id": "rain_of_thunder", "n": "Rain of Thunder", "tier": 1, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 2.8, "hits": 1, "cost": 4, "cd": 7.0, "stun": 0.6, "d": "Shoot into the clouds. Lightning answers."},
		{"id": "leviathan_arrow", "n": "Leviathan Arrow", "tier": 2, "kind": "beam", "fx": "water", "el": "ice", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "d": "A huge arrow of water that pierces the lane."},
		{"id": "tempest_volley", "n": "Tempest Volley", "tier": 2, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 1.3, "hits": 3, "cost": 5, "cd": 9.0, "d": "Three bolts strike the foe one after another."},
	],
	"armored": [
		{"id": "breaker_wave", "n": "Breaker Wave", "tier": 0, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.0, "hits": 1, "cost": 3, "cd": 5.0, "d": "Strike the ground and send a breaker wave."},
		{"id": "iron_cyclone", "n": "Iron Cyclone", "tier": 0, "kind": "spin", "fx": "storm", "el": "lightning", "mult": 0.75, "hits": 3, "cost": 3, "cd": 6.0, "d": "Swing the hammer round in a crackling circle."},
		{"id": "thunder_bash", "n": "Thunder Bash", "tier": 1, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 2.4, "hits": 1, "cost": 4, "cd": 7.0, "stun": 1.2, "d": "Rush in shield first with a thunderclap. Stuns."},
		{"id": "tidal_slam", "n": "Tidal Slam", "tier": 1, "kind": "slam", "fx": "water", "el": "ice", "mult": 2.8, "hits": 1, "cost": 4, "cd": 7.0, "d": "An overhead slam that bursts into a wide ring."},
		{"id": "earthsplitter", "n": "Earthsplitter", "tier": 2, "kind": "wave", "fx": "water", "el": "ice", "mult": 1.9, "hits": 2, "cost": 5, "cd": 9.0, "d": "Two great waves split the ground in your lane."},
		{"id": "storm_bastion", "n": "Storm Bastion", "tier": 2, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 3.0, "hits": 1, "cost": 5, "cd": 9.0, "immune": 1.5, "d": "Call the storm down and stand untouchable in it."},
	],
}

static func tree(cls: String) -> Array:
	return TREES.get(cls, [])

static func in_tree(cls: String, id: String) -> bool:
	for m in tree(cls):
		if m["id"] == id:
			return true
	return false

static func find(id: String) -> Dictionary:
	for c in TREES:
		for m in TREES[c]:
			if m["id"] == id:
				return m
	return {}

static func rank(id: String) -> int:
	if Data.S == null:
		return 0
	return int(Data.S.get("sk", {}).get("m:" + id, 0))

static func tier_open(tier: int) -> bool:
	if int(Data.S["lvl"]) < int(TIER_LVL[tier]):
		return false
	if tier == 0:
		return true
	for m in tree(String(Data.S["cls"])):
		if int(m["tier"]) == tier - 1 and rank(m["id"]) > 0:
			return true
	return false

static func can_learn(id: String) -> bool:
	var m := find(id)
	if m.is_empty() or not in_tree(String(Data.S["cls"]), id) or Meta.points_free() <= 0 or rank(id) >= MAX_RANK:
		return false
	return tier_open(int(m["tier"]))

static func learn(id: String) -> void:
	if not can_learn(id):
		return
	var sk: Dictionary = Data.S.get("sk", {})
	sk["m:" + id] = rank(id) + 1
	Data.S["sk"] = sk
	# the first moves learned go straight into empty buttons
	var eq := equipped()
	if not eq.has(id):
		for i in eq.size():
			if eq[i] == "":
				eq[i] = id
				break
		Data.S["moves"] = eq
	Data.save_game()

## The two move buttons, "" when empty. Moves of another class or no longer learned are dropped.
static func equipped() -> Array:
	var out := ["", ""]
	if Data.S == null:
		return out
	var cur: Array = Data.S.get("moves", [])
	var cls := String(Data.S["cls"])
	for i in mini(2, cur.size()):
		var id := String(cur[i])
		if rank(id) > 0 and in_tree(cls, id):
			out[i] = id
	return out

## Put a move into button slot (0 or 1). A move already in the other slot swaps over.
static func equip(id: String, slot: int) -> void:
	var eq := equipped()
	var other := 1 - slot
	if eq[other] == id:
		eq[other] = eq[slot]
	eq[slot] = id
	Data.S["moves"] = eq
	Data.save_game()

static func power(id: String) -> float:
	var m := find(id)
	return float(m.get("mult", 1.0)) * (1.0 + RANK_BONUS * maxi(0, rank(id) - 1))

static func desc(id: String) -> String:
	var m := find(id)
	var r := maxi(1, rank(id))
	var dmg := roundi(float(m["mult"]) * float(m["hits"]) * (1.0 + RANK_BONUS * (r - 1)) * 100.0)
	var hits := "" if int(m["hits"]) == 1 else " over %d hits" % int(m["hits"])
	return "%s %d%% damage%s · %d energy · %ss" % [String(m["d"]), dmg, hits, int(m["cost"]), Data.fmt(float(m["cd"]))]
