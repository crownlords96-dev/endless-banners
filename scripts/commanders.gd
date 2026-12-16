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

## Shards to reach each star: index 0 = unlock (1 star), 5 = the 6th star.
const STAR_SHARDS := [10, 20, 40, 80, 120, 160]
## Skills open at each star count (index = stars). 6 stars opens the last two.
const STAR_SKILLS := [0, 1, 2, 3, 4, 5, 7]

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
	return 0 if r <= 0 or r >= MAX_RANK else int(pow(2, r - 1))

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
	eq.append(i)
	return true

static func _auto_equip(c: Dictionary) -> void:
	var eq: Array = c["eq"]
	var open := int(STAR_SKILLS[clampi(int(c["st"]), 0, MAX_STARS)])
	for i in open:
		if eq.size() < EQUIP and not eq.has(i):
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

# ---------------- stats ----------------
## Bonus percents from level and stars, added on top of the hero's stats.
## Level: +1% hp/atk/def per level after 1. Stars: +5% each after the first.
static func bonus(id: String) -> Dictionary:
	var c := get_c(id)
	var p := float(int(c["lvl"]) - 1) * 1.0 + float(maxi(0, int(c["st"]) - 1)) * 5.0
	return {"hp%": p, "atk%": p, "def%": p}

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
	add_shards(id, 20 + 40)
	star_up(id)
	star_up(id)
	if open_skills(id) != 3 or equipped(id).size() != 3:
		errs.append("3 stars should open and equip 3 skills, got %d/%d" % [open_skills(id), equipped(id).size()])
	add_shards(id, 80 + 120 + 160)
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
	add_heads(1)
	if not rank_up(id, 0) or rank(id, 0) != 2:
		errs.append("rank up with a head failed")
	all().erase(id)
	return errs
