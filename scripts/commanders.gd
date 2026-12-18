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
## Skill 0 = the commander's own special skill (active, always equipped).
const ACTIVE := [0, 1, 4]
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
		for c in Data.commanders(String(cv["id"])):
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
	return true

# ---------------- skills ----------------
## Skill slots 0..6 that are open (slot 0 = the commander's own special skill).
static func open_skills(id: String) -> int:
	return int(STAR_SKILLS[clampi(int(get_c(id)["st"]), 0, MAX_STARS)])

static func skill_open(id: String, i: int) -> bool:
	return i >= 0 and i < open_skills(id)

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

static func equipped(id: String) -> Array:
	return get_c(id)["eq"]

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

static func _auto_equip(c: Dictionary) -> void:
	var eq: Array = c["eq"]
	var open := int(STAR_SKILLS[clampi(int(c["st"]), 0, MAX_STARS)])
	for i in open:
		var act := ACTIVE.has(i)
		if eq.size() < EQUIP and not eq.has(i) and _count(eq, act) < (EQ_ACTIVE if act else EQ_PASSIVE):
			eq.append(i)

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
	if open_skills(id) != 3 or equipped(id).size() != 3:
		errs.append("3 stars should open and equip 3 skills, got %d/%d" % [open_skills(id), equipped(id).size()])
	add_shards(id, 160 + 200 + 260)
	for i in 3:
		star_up(id)
	if open_skills(id) != 7 or equipped(id).size() != EQUIP:
		errs.append("6 stars should open 7 skills with 5 equipped")
	if toggle_equip(id, 0):
		errs.append("special skill must stay equipped")
	add_book("l", 2000)
	use_books(id, "l", 2000)
	if int(get_c(id)["lvl"]) != MAX_LVL:
		errs.append("level should cap at %d, got %d" % [MAX_LVL, int(get_c(id)["lvl"])])
	add_res("normal", 17)
	merge_res("normal", 99)
	if int(res()["normal"]) != 1 or int(res()["bronze"]) < 4:
		errs.append("4 normal -> 1 bronze merge wrong")
	if _count(equipped(id), true) != EQ_ACTIVE or _count(equipped(id), false) != EQ_PASSIVE:
		errs.append("equipped should be 2 active + 3 passive")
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
	all().erase(id)
	return errs
