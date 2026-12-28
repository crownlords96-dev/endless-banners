extends Node
## Autoloaded as "Cmdrs".
## Commander progress (Yahya, Dec 16): each commander has its own level (1-100,
## separate from the player's level), raised only with XP books from the Tavern
## chests; stars (1-6) bought with that commander's shards; 7 skills unlocked by
## stars, 5 of them equipped; 8 gear slots; awakening resources in 5 tiers
## (4 of one tier merge into 1 of the next). All state lives in Data.S:
##   S["cm"][id]     = {"lvl", "xp", "sh" shards, "st" stars (0 = not owned), "sk" {skill: rank}, "eq" [skills], "gear" {slot: item}}
##   S["cm_books"]   = {"s": n, "m": n, "l": n}  commander XP books
##   S["cm_heads"]   = n   gold commander heads (skill upgrades)
##   S["cm_res"]     = {tier: n}  awakening resources
##   S["cm_bp"]      = {slot: n}  gear customization blueprints, per gear piece
## Commander ids are the rig ids from Data.commanders() ("" classic heroes use "cls:<class>").

const MAX_LVL := 100
const MAX_STARS := 6
const SKILLS := 7
const EQUIP := 5
const MAX_RANK := 5

## Shards ("statues", Yahya) to reach each star: index 0 = unlock (1 star), 5 = the 6th star.
## Yahya, Dec 17: 10 / 40 / 90 / 160 / 200 / 260.
const STAR_SHARDS := [10, 40, 90, 160, 200, 260]
## Skills open at each star count (index = stars). 6 stars opens the last two.
const STAR_SKILLS := [0, 1, 2, 3, 4, 5, 7]
## Of the 5 equipped skills, 2 are ACTIVE (battle buttons) and 3 PASSIVE (Yahya, Dec 17).
## Skill 0 = the commander's own special skill (always on).
## Yahya, Dec 19: skills 1-6 are the weapon's six old moves (Moves tree, tier order);
## the 2 actives are the moves on the two battle buttons (Moves.equipped()). The 3
## passive slots wait for the commanders' own new skills. Jump stays a fixed button.
const ACTIVE := [1, 2, 3, 4, 5, 6]
const EQ_ACTIVE := 2
const EQ_PASSIVE := 3
## Gold commander heads per rank up (rank 1->2, 2->3, 3->4, 4->5). All 7 skills
## to max = 6 x 100 + 60 = 660 heads (Yahya, Dec 17).
const RANK_COST := [10, 20, 30, 40]
const RANK_COST_SPECIAL := [10, 10, 15, 25]
## Gear blueprints: 5 of every piece when a commander reaches level 50; 30 of a
## piece open its Refine and Awakening (Yahya, Dec 17). Blueprints come only from
## the Legendary chest, events and the map.
const BP_LVL := 50
const BP_LVL_GIFT := 5
const BP_OPEN := 30
const GEAR_MAX := 20
const AWAKE_MAX := 4
## Awakening n (1..4) needs 10 stones of tier RES_TIERS[n] and gold.
const AWAKE_GOLD := [20000, 40000, 60000, 80000]
const AWAKE_STONES := 10
const CUSTOM_GOLD := 50000
const CUSTOM_BP := 10

const BOOKS := {"s": {"n": "Small XP Book", "xp": 500}, "m": {"n": "XP Book", "xp": 2500}, "l": {"n": "Great XP Book", "xp": 10000}}
const RES_TIERS := ["normal", "bronze", "silver", "gold", "mythic"]
const RES_MERGE := 4

## Gear slots in page order. "show" = drawn on the commander (icon cut from its rig);
## the rest only add stats (Yahya: book, boots, knee guard, ring/horn/medal stay hidden).
const GEAR := [
	{"id": "helmet", "n": "Helmet", "part": "head", "show": true},
	{"id": "chest", "n": "Chest Armor", "part": "torso", "show": true},
	{"id": "sword", "n": "Weapon", "part": "weapon", "show": true},
	{"id": "gloves", "n": "Gloves", "part": "hand", "show": true},
	{"id": "knee", "n": "Knee Guard", "part": "thigh", "show": false},
	{"id": "boots", "n": "Boots", "part": "foot", "show": false},
	{"id": "relic", "n": "Ring / Horn / Medal", "part": "", "show": false},
	{"id": "book", "n": "Book", "part": "", "show": false},
]

func _ready() -> void:
	ensure_main()

# ---------------- state ----------------
static func _s() -> Dictionary:
	return Data.S if Data.S != null else {}

static func all() -> Dictionary:
	var s := _s()
	if not s.has("cm"):
		s["cm"] = {}
	return s["cm"]

static func get_c(id: String) -> Dictionary:
	var a := all()
	if not a.has(id):
		a[id] = {"lvl": 1, "xp": 0, "sh": 0, "st": 0, "sk": {}, "eq": [], "gear": {}}
	return a[id]

## Every commander id in the game: rig commanders of all civilizations, then the
## classic class heroes as "cls:<class>".
static func ids() -> Array:
	var out := []
	for cv in Data.CIVS:
		for c in Data.commanders(String(cv["id"]), true):
			var id := String(c["id"]) if String(c["id"]) != "" else "cls:" + String(c["cls"])
			if not out.has(id):
				out.append(id)
	return out

static func owned(id: String) -> bool:
	return int(get_c(id)["st"]) > 0

## The player's chosen commander is always owned (1 star) so old saves keep working.
static func ensure_main() -> void:
	var s := _s()
	if s.is_empty():
		return
	var id := main_id()
	var c := get_c(id)
	if int(c["st"]) < 1:
		c["st"] = 1
		_auto_equip(c)

static func main_id() -> String:
	var s := _s()
	var id := String(s.get("cmdr", ""))
	return id if id != "" else "cls:" + String(s.get("cls", "knight"))

# ---------------- level and XP books ----------------
## XP to go from level l to l+1.
static func xp_need(l: int) -> int:
	return int(60.0 * pow(float(l), 1.5))

static func books() -> Dictionary:
	var s := _s()
	if not s.has("cm_books"):
		s["cm_books"] = {"s": 0, "m": 0, "l": 0}
	return s["cm_books"]

static func book_count(size: String) -> int:
	return int(books().get(size, 0))

static func add_book(size: String, n: int = 1) -> void:
	if BOOKS.has(size):
		books()[size] = int(books().get(size, 0)) + n

## Feed n books of a size to a commander. Returns levels gained. Stops at MAX_LVL
## and keeps unused books.
static func use_books(id: String, size: String, n: int = 1) -> int:
	var c := get_c(id)
	var have := int(books().get(size, 0))
	n = mini(n, have)
	var gained := 0
	for i in n:
		if int(c["lvl"]) >= MAX_LVL:
			break
		books()[size] = int(books()[size]) - 1
		gained += add_xp(id, int(BOOKS[size]["xp"]))
	return gained

static func add_xp(id: String, xp: int) -> int:
	var c := get_c(id)
	var start := int(c["lvl"])
	c["xp"] = int(c["xp"]) + xp
	while int(c["lvl"]) < MAX_LVL and int(c["xp"]) >= xp_need(int(c["lvl"])):
		c["xp"] = int(c["xp"]) - xp_need(int(c["lvl"]))
		c["lvl"] = int(c["lvl"]) + 1
	if int(c["lvl"]) >= MAX_LVL:
		c["xp"] = 0
	if int(c["lvl"]) >= BP_LVL and not bool(c.get("bp50", false)):
		c["bp50"] = true
		for g in GEAR:
			if String(g["part"]) != "":
				add_bp(String(g["id"]), BP_LVL_GIFT)
	return int(c["lvl"]) - start

# ---------------- shards and stars ----------------
static func shards(id: String) -> int:
	return int(get_c(id)["sh"])

static func add_shards(id: String, n: int) -> void:
	var c := get_c(id)
	c["sh"] = int(c["sh"]) + n

## Shards needed for the next star, or 0 at max.
static func star_cost(id: String) -> int:
	var st := int(get_c(id)["st"])
	return 0 if st >= MAX_STARS else int(STAR_SHARDS[st])

static func can_star(id: String) -> bool:
	var cost := star_cost(id)
	return cost > 0 and int(get_c(id)["sh"]) >= cost

## Spend shards for the next star (the first star unlocks the commander).
static func star_up(id: String) -> bool:
	if not can_star(id):
		return false
	var c := get_c(id)
	c["sh"] = int(c["sh"]) - star_cost(id)
	c["st"] = int(c["st"]) + 1
	_auto_equip(c)
	if id == main_id():
		Moves.fill_buttons()
	return true

# ---------------- skills ----------------
## Skill slots 0..6 that are open (slot 0 = the commander's own special skill).
static func open_skills(id: String) -> int:
	return int(STAR_SKILLS[clampi(int(get_c(id)["st"]), 0, MAX_STARS)])

static func skill_open(id: String, i: int) -> bool:
	if i < 0 or i >= SKILLS:
		return false
	return i < open_skills(id) or (get_c(id).get("keep", []) as Array).has(i)

## The move in skill slot i (1-6) of a commander: its weapon's tree, or the worn
## champion's for the leading commander. {} for slot 0 or a weapon without moves.
static func move_at(id: String, i: int) -> Dictionary:
	if i < 1:
		return {}
	var lead := id == main_id()
	var ms: Array = Moves.slot_moves(lead, String(_s().get("cls", "knight")) if lead else cmdr_cls(id))
	return ms[i - 1] if i - 1 < ms.size() else {}

static func cmdr_cls(id: String) -> String:
	if id.begins_with("cls:"):
		return id.substr(4)
	var g: Dictionary = RigTweaks.T.get(id, {}).get("_game", {}) if RigTweaks.T.has(id) else {}
	return String(g.get("cls", _s().get("cls", "knight")))

static func rank(id: String, i: int) -> int:
	var c := get_c(id)
	if not skill_open(id, i):
		return 0
	return maxi(1, int(c["sk"].get(str(i), 1)))

## Gold commander heads for the next rank: 1, 2, 4, 8.
static func rank_cost(id: String, i: int) -> int:
	var r := rank(id, i)
	if r <= 0 or r >= MAX_RANK:
		return 0
	return int((RANK_COST_SPECIAL if i == 0 else RANK_COST)[r - 1])

static func heads() -> int:
	return int(_s().get("cm_heads", 0))

static func add_heads(n: int) -> void:
	_s()["cm_heads"] = heads() + n

static func rank_up(id: String, i: int) -> bool:
	var cost := rank_cost(id, i)
	if cost <= 0 or heads() < cost:
		return false
	_s()["cm_heads"] = heads() - cost
	get_c(id)["sk"][str(i)] = rank(id, i) + 1
	return true

## Equipped skill slots: the special (0), then the slots of the moves on the two
## battle buttons (leading commander only). Passive slots: none yet.
static func equipped(id: String) -> Array:
	var out := [0] if skill_open(id, 0) else []
	if id != main_id() or Data.S == null:
		return out
	for mid in Moves.equipped():
		for i in range(1, SKILLS):
			if String(move_at(id, i).get("id", "")) == String(mid) and mid != "":
				out.append(i)
	return out

## Toggle a skill in the 5 equipped slots. The special skill (0) can't be removed.
static func toggle_equip(id: String, i: int) -> bool:
	var c := get_c(id)
	var eq: Array = c["eq"]
	if eq.has(i):
		if i == 0:
			return false
		eq.erase(i)
		return true
	if not skill_open(id, i) or eq.size() >= EQUIP:
		return false
	var act := ACTIVE.has(i)
	if _count(eq, act) >= (EQ_ACTIVE if act else EQ_PASSIVE):
		return false
	eq.append(i)
	return true

static func is_active(i: int) -> bool:
	return ACTIVE.has(i)

static func _count(eq: Array, active: bool) -> int:
	var n := 0
	for j in eq:
		if ACTIVE.has(int(j)) == active:
			n += 1
	return n

## The 2 active skills for the battle buttons, special first.
static func actives(id: String) -> Array:
	var out := []
	for j in equipped(id):
		if ACTIVE.has(int(j)):
			out.append(int(j))
	out.sort()
	return out

static func _auto_equip(_c: Dictionary) -> void:
	pass  # actives live on the battle buttons (Moves.equipped), passives come later

## Yahya, Dec 19 (old skills merged into the commander page), once per save:
## ranks of the old moves (Data.S.sk "m:<id>") move to the leading commander's skill
## slots and those slots stay open; the old skill web's points are given back
## (the web now lives in the talent tree, paid with commander level points).
static func merge_old_skills() -> void:
	var s := _s()
	if s.is_empty() or bool(s.get("cm_merged", false)):
		return
	s["cm_merged"] = true
	var sk: Dictionary = s.get("sk", {}) if s.get("sk") is Dictionary else {}
	var id := main_id()
	var c := get_c(id)
	var keep: Array = c.get("keep", [])
	var ms: Array = Moves.slot_moves(false, String(s.get("cls", "knight")))
	for i in ms.size():
		var k := "m:" + String(ms[i]["id"])
		var r := mini(int(sk.get(k, 0)), MAX_RANK)
		if r > 0:
			c["sk"][str(i + 1)] = maxi(r, int(c["sk"].get(str(i + 1), 1)))
			if not keep.has(i + 1):
				keep.append(i + 1)
			sk.erase(k)
	c["keep"] = keep
	s["sk"] = sk
	Moves.fill_buttons()
	for k in sk.keys():
		if String(k).begins_with("w:"):
			sk.erase(k)
	s["sk"] = sk

# ---------------- resources ----------------
static func res() -> Dictionary:
	var s := _s()
	if not s.has("cm_res"):
		s["cm_res"] = {}
	return s["cm_res"]

static func add_res(tier: String, n: int) -> void:
	if RES_TIERS.has(tier):
		res()[tier] = int(res().get(tier, 0)) + n

## Merge 4 of a tier into 1 of the next, `times` times. Returns merges done.
static func merge_res(tier: String, times: int = 1) -> int:
	var i := RES_TIERS.find(tier)
	if i < 0 or i >= RES_TIERS.size() - 1:
		return 0
	var done := mini(times, int(res().get(tier, 0)) / RES_MERGE)
	if done > 0:
		res()[tier] = int(res()[tier]) - done * RES_MERGE
		add_res(RES_TIERS[i + 1], done)
	return done

static func _bps() -> Dictionary:
	var s := _s()
	if not (s.get("cm_bp") is Dictionary):
		s["cm_bp"] = {}
	return s["cm_bp"]

## Blueprints for one gear piece ("helmet","chest","sword","gloves","knee","boots").
static func bp(slot: String) -> int:
	return int(_bps().get(slot, 0))

static func add_bp(slot: String, n: int) -> void:
	_bps()[slot] = bp(slot) + n

# ---------------- gear ----------------
## Gear is stats only for now (Yahya, Dec 17: the look stays; changing it is a future plan).
## Each piece: {"lvl" 0-20 upgrade, "ref" {stat: value} refine bonus, "awk" 0-4, "cus" stat chosen by customization}.
const GEAR_STAT := {"helmet": "hp", "chest": "def", "sword": "atk", "gloves": "crit", "knee": "def", "boots": "hp", "relic": "skill", "book": "atk"}
const GEAR_BASE := {"hp": 40.0, "def": 4.0, "atk": 5.0, "crit": 1.0, "skill": 2.0}
const REFINE_STATS := ["hp", "atk", "def", "crit", "leech", "guard"]
const REFINE_VAL := {"hp": 60.0, "atk": 8.0, "def": 6.0, "crit": 2.0, "leech": 1.0, "guard": 2.0}

static func gear(id: String, slot: String) -> Dictionary:
	var gs: Dictionary = get_c(id)["gear"]
	if not gs.has(slot):
		gs[slot] = {"lvl": 0, "ref": {}, "awk": 0, "cus": ""}
	return gs[slot]

static func upgrade_cost(id: String, slot: String) -> int:
	var l := int(gear(id, slot)["lvl"])
	return 0 if l >= GEAR_MAX else 500 * (l + 1) * (l + 1)

static func upgrade(id: String, slot: String) -> bool:
	var cost := upgrade_cost(id, slot)
	if cost <= 0 or int(Data.S["gold"]) < cost:
		return false
	Data.S["gold"] = int(Data.S["gold"]) - cost
	gear(id, slot)["lvl"] = int(gear(id, slot)["lvl"]) + 1
	return true

## Refine and Awakening open once 30 blueprints of that piece are collected.
static func gear_open(slot: String) -> bool:
	return bp(slot) >= BP_OPEN or not GEAR_STAT.has(slot) or slot in ["relic", "book"]

const REFINE_GOLD := 5000

## Refine: roll a new random bonus stat (replaces the old one, or the customized stat's value).
static func refine(id: String, slot: String) -> bool:
	if not gear_open(slot) or int(Data.S["gold"]) < REFINE_GOLD:
		return false
	Data.S["gold"] = int(Data.S["gold"]) - REFINE_GOLD
	var g := gear(id, slot)
	var k: String = String(g["cus"]) if String(g["cus"]) != "" else String(REFINE_STATS[randi() % REFINE_STATS.size()])
	g["ref"] = {k: snappedf(float(REFINE_VAL[k]) * randf_range(0.4, 1.0), 0.1)}
	return true

## Customization: choose the refine stat yourself (50k gold + 10 blueprints of the piece).
static func customize(id: String, slot: String, stat: String) -> bool:
	if not REFINE_STATS.has(stat) or bp(slot) < CUSTOM_BP or int(Data.S["gold"]) < CUSTOM_GOLD:
		return false
	Data.S["gold"] = int(Data.S["gold"]) - CUSTOM_GOLD
	_bps()[slot] = bp(slot) - CUSTOM_BP
	var g := gear(id, slot)
	g["cus"] = stat
	g["ref"] = {stat: float(REFINE_VAL[stat]) * 0.7}
	return true

## Next awakening's stone tier ("bronze".."mythic"), or "" at max.
static func awake_tier(id: String, slot: String) -> String:
	var a := int(gear(id, slot)["awk"])
	return "" if a >= AWAKE_MAX else String(RES_TIERS[a + 1])

static func can_awaken(id: String, slot: String) -> bool:
	var t := awake_tier(id, slot)
	if t == "" or not gear_open(slot):
		return false
	var a := int(gear(id, slot)["awk"])
	return int(res().get(t, 0)) >= AWAKE_STONES and int(Data.S["gold"]) >= int(AWAKE_GOLD[a])

static func awaken(id: String, slot: String) -> bool:
	if not can_awaken(id, slot):
		return false
	var g := gear(id, slot)
	var a := int(g["awk"])
	res()[awake_tier(id, slot)] = int(res()[awake_tier(id, slot)]) - AWAKE_STONES
	Data.S["gold"] = int(Data.S["gold"]) - int(AWAKE_GOLD[a])
	g["awk"] = a + 1
	return true

## Flat stats of one piece: base x (1 + 15% per upgrade) x (1 + 25% per awakening) + refine.
static func gear_stats(id: String, slot: String) -> Dictionary:
	var g := gear(id, slot)
	var k: String = GEAR_STAT.get(slot, "hp")
	var v := float(GEAR_BASE[k]) * (1.0 + 0.15 * int(g["lvl"])) * (1.0 + 0.25 * int(g["awk"]))
	var out := {k: v}
	for r in g["ref"]:
		out[r] = float(out.get(r, 0.0)) + float(g["ref"][r])
	return out

# ---------------- talent tree ----------------
## Yahya, Dec 18 (talent-tree refs): every commander has a talent tree with 3
## branches. Talent points: 1 per commander level (99 at level 100). Each talent
## has 1, 3 or 5 levels, 1 point a level; a deeper row needs more points spent in
## its branch. Reset needs a Skill Reset Book (the first reset of each commander is
## free). 3 save pages per commander; switching pages is free.
## S["cm"][id]["tal"] = {"pg": 0-2, "pages": [{talent id: level}, {}, {}], "free_reset": bool}
## S["cm_reset"] = Skill Reset Books.
const TAL_PAGES := 3
const TAL_ROW_NEED := 4      # points spent in the branch to open each next row
const TAL_BRANCHES := [
	{"id": "atk", "n": "Attack", "c": "#e0603a"},
	{"id": "def", "n": "Defense", "c": "#4f8fd6"},
	{"id": "skl", "n": "Skill", "c": "#b36ad8"},
]
## k = stat key in Data.stats (atkp/hpp/defp = %, crit, cd = crit damage %, leech,
## guard = block %, skill = skill damage %, start = energy at the start); v = per level.
const TALENTS := [
	{"id": "a_edge", "b": "atk", "r": 0, "n": "Sharp Edge", "max": 3, "k": "atkp", "v": 1.0},
	{"id": "a_eye", "b": "atk", "r": 0, "n": "Keen Eye", "max": 3, "k": "crit", "v": 1.0},
	{"id": "a_hand", "b": "atk", "r": 1, "n": "Heavy Hand", "max": 5, "k": "atkp", "v": 1.0},
	{"id": "a_blood", "b": "atk", "r": 1, "n": "Bloodthirst", "max": 3, "k": "leech", "v": 1.0},
	{"id": "a_fury", "b": "atk", "r": 2, "n": "Battle Fury", "max": 1, "k": "start", "v": 1.0},
	{"id": "a_pierce", "b": "atk", "r": 2, "n": "Piercing Blows", "max": 3, "k": "cd", "v": 5.0},
	{"id": "a_precise", "b": "atk", "r": 3, "n": "Deadly Precision", "max": 3, "k": "crit", "v": 2.0},
	{"id": "a_relent", "b": "atk", "r": 3, "n": "Relentless", "max": 5, "k": "atkp", "v": 1.5},
	{"id": "a_exec", "b": "atk", "r": 4, "n": "Executioner", "max": 3, "k": "cd", "v": 10.0},
	{"id": "a_wolf", "b": "atk", "r": 4, "n": "Wolf's Hunger", "max": 3, "k": "leech", "v": 1.5},
	{"id": "a_wrath", "b": "atk", "r": 5, "n": "Warlord's Wrath", "max": 1, "k": "atkp", "v": 6.0},
	{"id": "a_crimson", "b": "atk", "r": 5, "n": "Crimson Storm", "max": 1, "k": "crit", "v": 5.0},
	{"id": "d_skin", "b": "def", "r": 0, "n": "Thick Skin", "max": 3, "k": "hpp", "v": 1.0},
	{"id": "d_plate", "b": "def", "r": 0, "n": "Iron Plate", "max": 3, "k": "defp", "v": 1.0},
	{"id": "d_heart", "b": "def", "r": 1, "n": "Lion Heart", "max": 5, "k": "hpp", "v": 1.0},
	{"id": "d_wall", "b": "def", "r": 1, "n": "Shield Wall", "max": 3, "k": "guard", "v": 2.0},
	{"id": "d_stance", "b": "def", "r": 2, "n": "Steady Stance", "max": 1, "k": "guard", "v": 6.0},
	{"id": "d_forged", "b": "def", "r": 2, "n": "Battle Forged", "max": 3, "k": "defp", "v": 2.0},
	{"id": "d_eye", "b": "def", "r": 3, "n": "An Eye for an Eye", "max": 3, "k": "leech", "v": 1.0},
	{"id": "d_endure", "b": "def", "r": 3, "n": "Endurance", "max": 5, "k": "hpp", "v": 1.5},
	{"id": "d_bitter", "b": "def", "r": 4, "n": "To the Bitter End", "max": 3, "k": "defp", "v": 3.0},
	{"id": "d_bastion", "b": "def", "r": 4, "n": "Bastion", "max": 3, "k": "guard", "v": 3.0},
	{"id": "d_fortress", "b": "def", "r": 5, "n": "Living Fortress", "max": 1, "k": "hpp", "v": 6.0},
	{"id": "d_unbroken", "b": "def", "r": 5, "n": "Unbroken", "max": 1, "k": "defp", "v": 6.0},
	{"id": "s_focus", "b": "skl", "r": 0, "n": "Focus", "max": 3, "k": "skill", "v": 2.0},
	{"id": "s_spirit", "b": "skl", "r": 0, "n": "War Spirit", "max": 3, "k": "atkp", "v": 0.5},
	# Yahya, Dec 28: the Vanish dash is learnt here; each level shortens its wait (Dash3D.wait).
	{"id": "s_vanish", "b": "skl", "r": 0, "n": "Vanish", "max": 3, "k": "dash", "v": 1.0},
	{"id": "s_rage", "b": "skl", "r": 1, "n": "Rising Rage", "max": 1, "k": "start", "v": 1.0},
	{"id": "s_mastery", "b": "skl", "r": 1, "n": "Weapon Mastery", "max": 5, "k": "skill", "v": 2.0},
	{"id": "s_thunder", "b": "skl", "r": 2, "n": "Thunderous Smite", "max": 3, "k": "cd", "v": 5.0},
	{"id": "s_calm", "b": "skl", "r": 2, "n": "Calm Mind", "max": 3, "k": "hpp", "v": 1.0},
	{"id": "s_ambition", "b": "skl", "r": 3, "n": "Ambitious", "max": 3, "k": "skill", "v": 3.0},
	{"id": "s_flow", "b": "skl", "r": 3, "n": "Battle Flow", "max": 5, "k": "crit", "v": 1.0},
	{"id": "s_legend", "b": "skl", "r": 4, "n": "Living Legend", "max": 3, "k": "skill", "v": 4.0},
	{"id": "s_ward", "b": "skl", "r": 4, "n": "Ancestors' Ward", "max": 3, "k": "guard", "v": 2.0},
	{"id": "s_crown", "b": "skl", "r": 5, "n": "Crown's Chosen", "max": 1, "k": "skill", "v": 12.0},
	{"id": "s_second", "b": "skl", "r": 5, "n": "Second Wind", "max": 1, "k": "start", "v": 1.0},
	# Yahya, Dec 19: the old skill web merged in ("w_<web id>"; effects read by SkillWeb).
	# Power -> Attack, Class strike -> Skill, Healing -> Defense.
	{"id": "w_might", "b": "atk", "r": 0, "n": "Might", "max": 5, "web": true},
	{"id": "w_swift", "b": "atk", "r": 1, "n": "Swiftness", "max": 3, "web": true},
	{"id": "w_ironskin", "b": "atk", "r": 2, "n": "Iron Skin", "max": 5, "web": true},
	{"id": "w_focus", "b": "atk", "r": 3, "n": "Skill Power", "max": 5, "web": true},
	{"id": "w_vigor", "b": "atk", "r": 4, "n": "Vigor", "max": 5, "web": true},
	{"id": "w_fury", "b": "atk", "r": 5, "n": "Fury", "max": 3, "web": true},
	{"id": "w_warlord", "b": "atk", "r": 5, "n": "Warlord", "max": 1, "web": true},
	{"id": "w_mend", "b": "def", "r": 0, "n": "Mending", "max": 3, "web": true},
	{"id": "w_leech", "b": "def", "r": 1, "n": "Life Drain", "max": 3, "web": true},
	{"id": "w_regen", "b": "def", "r": 2, "n": "Second Breath", "max": 3, "web": true},
	{"id": "w_shieldheal", "b": "def", "r": 3, "n": "Guarded Recovery", "max": 3, "web": true},
	{"id": "w_lastrites", "b": "def", "r": 4, "n": "Last Stand", "max": 1, "web": true},
	{"id": "w_phoenix", "b": "def", "r": 5, "n": "Phoenix Heart", "max": 1, "web": true},
	{"id": "w_sig", "b": "skl", "r": 0, "n": "Class Strike", "max": 3, "web": true},
	{"id": "w_drill", "b": "skl", "r": 1, "n": "Heavy Drill", "max": 3, "web": true},
	{"id": "w_rhythm", "b": "skl", "r": 2, "n": "Battle Rhythm", "max": 1, "web": true},
	{"id": "w_sig2", "b": "skl", "r": 3, "n": "Strike Mastery", "max": 2, "web": true},
	{"id": "w_ascendant", "b": "skl", "r": 5, "n": "Ascendant Strike", "max": 1, "web": true},
]
const TAL_TEXT := {"atkp": "%s%% more Attack", "hpp": "%s%% more Health", "defp": "%s%% more Defense",
	"crit": "+%s%% critical hit chance", "cd": "+%s%% critical hit damage", "leech": "Heal %s%% of the damage you deal",
	"guard": "Guard blocks %s%% more damage", "skill": "Skills deal %s%% more damage", "start": "Start each duel with +%s energy"}

static func talent(tid: String) -> Dictionary:
	for t in TALENTS:
		if String(t["id"]) == tid:
			return t
	return {}

static func _tal(id: String) -> Dictionary:
	var c := get_c(id)
	if not (c.get("tal") is Dictionary):
		c["tal"] = {"pg": 0, "pages": [{}, {}, {}], "free_reset": true}
	return c["tal"]

static func tal_page(id: String) -> int:
	return int(_tal(id)["pg"])

static func set_tal_page(id: String, pg: int) -> void:
	_tal(id)["pg"] = clampi(pg, 0, TAL_PAGES - 1)

static func tal_levels(id: String) -> Dictionary:
	var t := _tal(id)
	return t["pages"][int(t["pg"])]

static func tal_lvl(id: String, tid: String) -> int:
	return int(tal_levels(id).get(tid, 0))

static func tal_points(id: String) -> int:
	return int(get_c(id)["lvl"]) - 1

static func tal_spent(id: String, branch := "") -> int:
	var n := 0
	var lv := tal_levels(id)
	for tid in lv:
		if branch == "" or String(talent(String(tid)).get("b", "")) == branch:
			n += int(lv[tid])
	return n

static func tal_free(id: String) -> int:
	return tal_points(id) - tal_spent(id)

## Points that must be spent in the branch before this talent's row opens.
static func tal_need(tid: String) -> int:
	return int(talent(tid).get("r", 0)) * TAL_ROW_NEED

static func tal_open(id: String, tid: String) -> bool:
	var t := talent(tid)
	return not t.is_empty() and tal_spent(id, String(t["b"])) >= tal_need(tid)

static func tal_up(id: String, tid: String) -> bool:
	var t := talent(tid)
	if t.is_empty() or tal_free(id) <= 0 or not tal_open(id, tid) or tal_lvl(id, tid) >= int(t["max"]):
		return false
	tal_levels(id)[tid] = tal_lvl(id, tid) + 1
	return true

static func reset_books() -> int:
	return int(_s().get("cm_reset", 0))

static func add_reset_book(n: int) -> void:
	_s()["cm_reset"] = reset_books() + n

static func tal_reset_free(id: String) -> bool:
	return bool(_tal(id).get("free_reset", true))

## Clear the talents of the open page. Costs a Skill Reset Book (first one free).
static func tal_reset(id: String) -> bool:
	if tal_spent(id) == 0:
		return false
	if tal_reset_free(id):
		_tal(id)["free_reset"] = false
	elif reset_books() > 0:
		_s()["cm_reset"] = reset_books() - 1
	else:
		return false
	_tal(id)["pages"][tal_page(id)] = {}
	return true

## A talent's name (the merged web talents use the web's own, per class).
static func tal_name(tid: String) -> String:
	if tid.begins_with("w_"):
		return SkillWeb.title(tid.substr(2))
	return String(talent(tid).get("n", tid))

## Icon of a talent: Yahya's talent_<id>.png, the old web art for merged ones.
static func tal_icon(tid: String) -> String:
	var p := "res://assets/art/commanders/talent_%s.png" % tid
	if not ResourceLoader.exists(p) and tid.begins_with("w_"):
		p = SkillWeb.icon_path(tid.substr(2))
	return p

## Text of a talent at a level ("" at level 0).
static func tal_text(tid: String, lvl: int) -> String:
	var t := talent(tid)
	if t.is_empty() or lvl <= 0:
		return ""
	if tid.begins_with("w_"):
		return SkillWeb.desc(tid.substr(2), lvl)
	if String(t["k"]) == "dash":
		return "Dash button: vanish 5 m the way you run. Ready again after %d s" % int(Dash3D.wait(lvl))
	var v := float(t["v"]) * lvl
	var vs := str(int(v)) if is_equal_approx(v, round(v)) else str(snappedf(v, 0.1))
	return String(TAL_TEXT.get(String(t["k"]), "+%s")) % vs

static func tal_stats(id: String) -> Dictionary:
	var out := {}
	var lv := tal_levels(id)
	for tid in lv:
		var t := talent(String(tid))
		if not t.is_empty() and not t.has("web") and String(t["k"]) != "dash":  # web talents: SkillWeb.bonuses()
			var k := String(t["k"])
			out[k] = float(out.get(k, 0.0)) + float(t["v"]) * int(lv[tid])
	return out

# ---------------- stats ----------------
## Bonus percents from level and stars, added on top of the hero's stats.
## Level: +1% hp/atk/def per level after 1. Stars: +5% each after the first.
static func bonus(id: String) -> Dictionary:
	var c := get_c(id)
	var p := float(int(c["lvl"]) - 1) * 1.0 + float(maxi(0, int(c["st"]) - 1)) * 5.0
	return {"hpp": p, "atkp": p, "defp": p}

## Everything the player's commander adds to Data.stats(): percents (hpp/atkp/defp)
## from level and stars, plus flat stats from its gear.
static func stat_bonus() -> Dictionary:
	if Data.S == null:
		return {}
	var id := main_id()
	var out := bonus(id)
	for g in GEAR:
		var gs := gear_stats(id, String(g["id"]))
		for k in gs:
			out[k] = float(out.get(k, 0.0)) + float(gs[k])
	var ts := tal_stats(id)
	for k in ts:
		out[k] = float(out.get(k, 0.0)) + float(ts[k])
	return out

## Commander power shown on the page.
static func power(id: String) -> int:
	var c := get_c(id)
	var p := int(c["lvl"]) * 60 + int(c["st"]) * 400
	for i in SKILLS:
		p += rank(id, i) * 120
	return p

# ---------------- self test (smoke run) ----------------
static func self_test() -> Array:
	var errs := []
	var id := "test:cmdr"
	all().erase(id)
	add_shards(id, 10)
	if not star_up(id) or not owned(id) or open_skills(id) != 1:
		errs.append("first star should unlock with 10 shards and open 1 skill")
	add_shards(id, 40 + 90)
	star_up(id)
	star_up(id)
	if open_skills(id) != 3 or not skill_open(id, 2) or skill_open(id, 3):
		errs.append("3 stars should open 3 skills, got %d" % open_skills(id))
	add_shards(id, 160 + 200 + 260)
	for i in 3:
		star_up(id)
	if open_skills(id) != 7:
		errs.append("6 stars should open 7 skills")
	if equipped(id) != [0]:
		errs.append("a commander who doesn't lead has only the special equipped")
	add_book("l", 2000)
	use_books(id, "l", 2000)
	if int(get_c(id)["lvl"]) != MAX_LVL:
		errs.append("level should cap at %d, got %d" % [MAX_LVL, int(get_c(id)["lvl"])])
	add_res("normal", 17)
	merge_res("normal", 99)
	if int(res()["normal"]) != 1 or int(res()["bronze"]) < 4:
		errs.append("4 normal -> 1 bronze merge wrong")
	var total := 0
	for i in SKILLS:
		for r in MAX_RANK - 1:
			total += int((RANK_COST_SPECIAL if i == 0 else RANK_COST)[r])
	if total != 660:
		errs.append("all skills to max should cost 660 heads, got %d" % total)
	add_heads(10)
	if not rank_up(id, 0) or rank(id, 0) != 2:
		errs.append("rank up with heads failed")
	if bp("helmet") < BP_LVL_GIFT:
		errs.append("level 50 should give 5 blueprints per piece")
	# talents: level 100 = 99 points, rows gated, reset free once then needs a book, 3 pages
	if tal_points(id) != 99:
		errs.append("talent points at level 100 should be 99")
	if tal_up(id, "a_wrath"):
		errs.append("a row-5 talent must stay locked with 0 points in its branch")
	for i in 3:
		tal_up(id, "a_edge")
	if tal_lvl(id, "a_edge") != 3 or tal_up(id, "a_edge"):
		errs.append("Sharp Edge should cap at 3")
	tal_up(id, "a_eye")
	if not tal_open(id, "a_hand"):
		errs.append("4 points in Attack should open row 1")
	set_tal_page(id, 1)
	if tal_spent(id) != 0:
		errs.append("page 2 should start empty")
	set_tal_page(id, 0)
	var rb := reset_books()
	if not tal_reset(id) or tal_spent(id) != 0 or reset_books() != rb:
		errs.append("first talent reset should be free")
	tal_up(id, "a_edge")
	_s()["cm_reset"] = 0
	if tal_reset(id):
		errs.append("second reset needs a Skill Reset Book")
	add_reset_book(1)
	if not tal_reset(id) or reset_books() != 0:
		errs.append("reset with a book failed")
	all().erase(id)
	return errs
