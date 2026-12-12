class_name SkillWeb
## The skill web (Yahya's tree sheet): three branches grow from one root.
##   red    Power: attack, speed, defence, health and skill damage
##   yellow the class strike: an extra effect on the attack buttons, one per class
##   green  Healing
## A node opens once a node it hangs from has a rank. Ranks are kept in
## S.sk as "w:<id>". Each rank costs its row in points: row 1 (the roots) costs
## 1 point, row 2 costs 2, and so on (Meta.points_free()).

const COL := {"red": Color(1.0, 0.27, 0.27), "yellow": Color(1.0, 0.82, 0.25), "green": Color(0.35, 0.9, 0.45)}
const BRANCH_NAME := {"red": "Power", "yellow": "Class strike", "green": "Healing"}

## x, y: where the node sits on the web, 0..1 across and up (y 0 = root).
## from: the nodes it hangs from (any one with a rank opens it). k: the stat or
## effect key, v: amount per rank (d formats v * rank).
const NODES := [
	# ---- red: power ----
	{"id": "might", "b": "red", "x": 0.74, "y": 0.18, "from": [], "max": 5, "k": "atkp", "v": 4.0, "n": "Might", "d": "+%s%% Attack"},
	{"id": "swift", "b": "red", "x": 0.92, "y": 0.38, "from": ["might"], "max": 3, "k": "spd", "v": 6.0, "n": "Swiftness", "d": "+%s%% Movement speed"},
	{"id": "ironskin", "b": "red", "x": 0.73, "y": 0.46, "from": ["might"], "max": 5, "k": "defp", "v": 5.0, "n": "Iron Skin", "d": "+%s%% Defense"},
	{"id": "vigor", "b": "red", "x": 0.76, "y": 0.7, "from": ["ironskin"], "max": 5, "k": "hpp", "v": 5.0, "n": "Vigor", "d": "+%s%% Health"},
	{"id": "focus", "b": "red", "x": 0.94, "y": 0.62, "from": ["swift"], "max": 5, "k": "skill", "v": 8.0, "n": "Skill Power", "d": "+%s%% Skill damage"},
	{"id": "fury", "b": "red", "x": 0.86, "y": 0.9, "from": ["focus", "vigor"], "max": 3, "k": "atkp", "v": 5.0, "n": "Fury", "d": "+%s%% Attack"},
	# ---- yellow: the class strike ----
	{"id": "sig", "b": "yellow", "x": 0.5, "y": 0.32, "from": [], "max": 3, "k": "sig", "v": 1.0, "n": "", "d": ""},
	{"id": "drill", "b": "yellow", "x": 0.41, "y": 0.56, "from": ["sig"], "max": 3, "k": "hcd", "v": 8.0, "n": "Heavy Drill", "d": "Heavy Blow cooldown -%s%%"},
	{"id": "rhythm", "b": "yellow", "x": 0.59, "y": 0.56, "from": ["sig"], "max": 1, "k": "start", "v": 1.0, "n": "Battle Rhythm", "d": "Start duels with +%s energy"},
	{"id": "sig2", "b": "yellow", "x": 0.5, "y": 0.84, "from": ["drill", "rhythm"], "max": 2, "k": "sigp", "v": 25.0, "n": "", "d": ""},
	# ---- green: healing ----
	{"id": "mend", "b": "green", "x": 0.26, "y": 0.18, "from": [], "max": 3, "k": "heal", "v": 10.0, "n": "Mending", "d": "Potions heal +%s%% more"},
	{"id": "leech", "b": "green", "x": 0.08, "y": 0.38, "from": ["mend"], "max": 3, "k": "leech", "v": 2.0, "n": "Life Drain", "d": "Heal for %s%% of damage dealt"},
	{"id": "regen", "b": "green", "x": 0.27, "y": 0.46, "from": ["mend"], "max": 3, "k": "regen", "v": 1.0, "n": "Second Breath", "d": "Recover %s%% health every 2 seconds"},
	{"id": "shieldheal", "b": "green", "x": 0.18, "y": 0.68, "from": ["leech", "regen"], "max": 3, "k": "gheal", "v": 3.0, "n": "Guarded Recovery", "d": "Heal %s%% health when you guard a blow"},
	{"id": "lastrites", "b": "green", "x": 0.06, "y": 0.9, "from": ["shieldheal"], "max": 1, "k": "save", "v": 30.0, "n": "Last Stand", "d": "Once a duel, a killing blow leaves you at 1 health and heals %s%%"},
]

## The class strike: the yellow root changes one attack button per class.
const SIG := {
	"infantry": {"n": "Finishing Blow", "btn": "Heavy Blow", "d": "Heavy Blow deals +%s%% damage to foes below 35%% health"},
	"knight": {"n": "Group Strike", "btn": "Heavy Blow", "d": "Heavy Blow strikes %s more times in a quick group, at 45%% power"},
	"shooters": {"n": "Echo Volley", "btn": "Volley", "d": "Volley looses a second echo of arrows at %s%% power: double the arrows"},
	"spears": {"n": "Pain Strike", "btn": "Heavy Blow", "d": "Heavy Blow leaves the foe in pain: they take +%s%% damage for 2 seconds"},
	"armored": {"n": "Earthshaker", "btn": "Heavy Blow", "d": "Heavy Blow shakes the ground and stuns the foe for %s seconds"},
}
## Per rank of the class strike (x 1 + sig2 boost for the % ones).
const SIG_V := {"infantry": 25.0, "knight": 1.0, "shooters": 40.0, "spears": 10.0, "armored": 0.3}

static func node(id: String) -> Dictionary:
	for nd in NODES:
		if nd["id"] == id:
			return nd
	return {}

static func rank(id: String) -> int:
	if Data.S == null:
		return 0
	return int(Data.S.get("sk", {}).get("w:" + id, 0))

static func is_open(id: String) -> bool:
	var nd := node(id)
	if nd.is_empty():
		return false
	var fr: Array = nd["from"]
	if fr.is_empty():
		return true
	for f in fr:
		if rank(String(f)) > 0:
			return true
	return false

## Row of a node: 1 for the roots, then one more than its nearest parent.
static func row_of(id: String) -> int:
	var nd := node(id)
	if nd.is_empty():
		return 1
	var fr: Array = nd["from"]
	if fr.is_empty():
		return 1
	var best := 99
	for f in fr:
		best = mini(best, row_of(String(f)))
	return best + 1

## Points one rank of this node costs (its row).
static func cost(id: String) -> int:
	return row_of(id)

## Points spent on the web: every rank costs its row.
static func spent() -> int:
	var n := 0
	for nd in NODES:
		var id := String(nd["id"])
		n += rank(id) * cost(id)
	return n

static func can_learn(id: String) -> bool:
	var nd := node(id)
	if nd.is_empty() or Meta.points_free() < cost(id):
		return false
	return rank(id) < int(nd["max"]) and is_open(id)

static func learn(id: String) -> void:
	if not can_learn(id):
		return
	var sk: Dictionary = Data.S.get("sk", {})
	sk["w:" + id] = rank(id) + 1
	Data.S["sk"] = sk
	Data.save_game()

static func cls() -> String:
	return String(Data.S["cls"]) if Data.S != null else "knight"

static func title(id: String) -> String:
	var nd := node(id)
	if id == "sig":
		return String(SIG[cls()]["n"])
	if id == "sig2":
		return "%s Mastery" % String(SIG[cls()]["n"])
	return String(nd.get("n", id))

## What the node does at rank r (r 0 = what rank 1 would do).
static func desc(id: String, r := -1) -> String:
	var nd := node(id)
	var rr: int = maxi(1, r if r >= 0 else rank(id))
	var c := cls()
	if id == "sig":
		return String(SIG[c]["d"]) % Data.fmt(sig_amount(c, rr, rank("sig2")))
	if id == "sig2":
		return "%s is %s%% stronger" % [String(SIG[c]["n"]), Data.fmt(float(nd["v"]) * rr)]
	return String(nd["d"]) % Data.fmt(float(nd["v"]) * rr)

## Strength of the class strike for a class at these ranks.
static func sig_amount(c: String, r: int, r2: int) -> float:
	var v := float(SIG_V.get(c, 0.0)) * r
	if c == "knight":
		return float(r)    # extra hits: mastery makes them stronger instead
	return v * (1.0 + 0.25 * r2)

## Stat bonuses, merged into Data.stats() by Meta.bonuses().
static func bonuses() -> Dictionary:
	var out := {}
	if Data.S == null:
		return out
	for nd in NODES:
		var r := rank(String(nd["id"]))
		if r <= 0 or nd["k"] == "sig" or nd["k"] == "sigp":
			continue
		var k := String(nd["k"])
		out[k] = float(out.get(k, 0.0)) + float(nd["v"]) * r
	return out

## The class strike for battle: {} when not learned.
static func strike() -> Dictionary:
	var r := rank("sig")
	if r <= 0:
		return {}
	var c := cls()
	return {"cls": c, "r": r, "v": sig_amount(c, r, rank("sig2")), "boost": 1.0 + 0.25 * rank("sig2")}

## Old 3x3 skill ranks ("b_i" keys) go back as free points.
static func migrate() -> void:
	if Data.S == null:
		return
	var sk: Dictionary = Data.S.get("sk", {})
	for k in sk.keys():
		var ks := String(k)
		if ks.length() == 3 and ks[1] == "_":
			sk.erase(k)
	Data.S["sk"] = sk
	# ranks bought before rows had costs: if they no longer fit, refund the web
	if Meta.points_free() < 0:
		for k in sk.keys():
			if String(k).begins_with("w:"):
				sk.erase(k)
