class_name BattlePass
extends RefCounted
## Seasonal Battle Pass (Yahya, Dec 29): one payment a season (gems), 60 days, 60 levels,
## a free row and a paid row of prizes, points from missions (daily, weekly, season).
## The season's commander joins the moment the pass is bought, and is found nowhere else.
## State: Data.S["pass"] = {id, pts, paid, free: [levels taken], gold: [levels taken],
## w: {"week/i": have}, s: {"i": have}, day, dn}. The page is scripts/pass_page.gd.

const DAYS := 60
const LEVELS := 60
const LEVEL_PTS := 100
const COST := 900              # gems, once a season
const LEVEL_COST := 80         # gems for one level (owners of the pass only)
const DAILY_PTS := 20          # each of the three daily quests
const WEEK_PTS := 60
const SEASON_PTS := 100
const DUP_GEMS := 100          # instead of a prize the player already owns

## `start` = day the season opens (days since 1970, like Wheel.today()); -1 = not decided yet,
## the pass stays shut and its lobby button hidden.
const SEASONS := [
	{"id": 1, "n": "Panther of Ain Jalut", "hero": "foe_baybars", "hero_name": "Baybars", "civ": "arabia",
		"frame": "season1", "stickers": "baybars", "effects": ["dunefury", "solar"], "start": -1},
]

## Tests: the season opened this many days ago (-1 = use `start`).
static var test_day := -1

# ---------------------------------------------------------------- the season

static func season() -> Dictionary:
	if test_day >= 0:
		return SEASONS[0] if test_day < DAYS else {}
	for s in SEASONS:
		var d := Wheel.today() - int(s["start"])
		if int(s["start"]) >= 0 and d >= 0 and d < DAYS and ready_hero(s):
			return s
	return {}

## A season cannot open before its commander is in the game.
static func ready_hero(s: Dictionary) -> bool:
	return RigTweaks.T.has(String(s["hero"]))

static func is_open() -> bool:
	return not season().is_empty()

## Day of the season, 0..59.
static func day() -> int:
	if test_day >= 0:
		return test_day
	var s := season()
	return 0 if s.is_empty() else Wheel.today() - int(s["start"])

static func days_left() -> int:
	return maxi(0, DAYS - day())

## Weeks open one by one and stay open until the season ends, so a late player catches up.
static func weeks_open() -> int:
	return mini(WEEKS.size(), day() / 7 + 1)

## Commanders that only a Battle Pass gives: hidden from the commander choice and from
## chest shards until the player owns them.
static func only(id: String) -> bool:
	for s in SEASONS:
		if String(s["hero"]) == id:
			return true
	return false

static func _st() -> Dictionary:
	if Data.S == null:
		return {}
	if not Data.S.has("pass"):
		Data.S["pass"] = _new(0)
	return Data.S["pass"]

static func _new(id: int) -> Dictionary:
	return {"id": id, "pts": 0, "paid": false, "free": [], "gold": [], "w": {}, "s": {}, "day": "", "dn": []}

## Call when the lobby opens: closes a finished season (prizes reached but not taken go to
## the Mail) and starts the new one. Returns true when a season was closed.
static func roll() -> bool:
	if Data.S == null:
		return false
	var st := _st()
	var s := season()
	var now_id := int(s.get("id", 0))
	if int(st["id"]) == now_id:
		return false
	var closed := false
	if int(st["id"]) > 0:
		closed = _send_left(int(st["id"]))
	Data.S["pass"] = _new(now_id)
	Data.save_game()
	return closed

static func _def(id: int) -> Dictionary:
	for s in SEASONS:
		if int(s["id"]) == id:
			return s
	return {}

static func _send_left(id: int) -> bool:
	var s := _def(id)
	var sum := {}
	for r in waiting():
		sum = merge(sum, solid(prize(int(r[0]), bool(r[1]), s), s))
	if sum.is_empty():
		return false
	return Mail.deliver({"id": "pass_%d" % id, "cat": "reward", "seal": true, "title": "Battle Pass prizes",
		"body": "The season \"%s\" is over. These are the prizes you reached and did not take." % String(s.get("n", "")),
		"rw": sum})

static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k in b:
		if b[k] is Dictionary:
			var d: Dictionary = out.get(k, {})
			for i in b[k]:
				d[i] = int(d.get(i, 0)) + int(b[k][i])
			out[k] = d
		elif b[k] is Array:
			out[k] = (out.get(k, []) as Array) + b[k]
		elif b[k] is int:
			out[k] = int(out.get(k, 0)) + int(b[k])
		else:
			out[k] = b[k]
	return out

# ---------------------------------------------------------------- points and levels

static func points() -> int:
	return int(_st().get("pts", 0))

## Everyone starts on level 1.
static func level() -> int:
	return mini(LEVELS, 1 + points() / LEVEL_PTS)

## Points inside the level, 0..99 (full at the last level).
static func in_level() -> int:
	return LEVEL_PTS if level() >= LEVELS else points() % LEVEL_PTS

static func paid() -> bool:
	return bool(_st().get("paid", false))

static func _add(n: int) -> void:
	var st := _st()
	st["pts"] = mini((LEVELS - 1) * LEVEL_PTS, int(st["pts"]) + n)

# ---------------------------------------------------------------- buying

static func can_buy() -> bool:
	return is_open() and not paid() and Store.gems() >= COST

static func buy() -> bool:
	if not can_buy():
		return false
	roll()
	Store.add_gems(-COST)
	_st()["paid"] = true
	take(1, true)   # the commander joins at once
	Data.save_game()
	Analytics.event("pass_buy", {"season": int(season()["id"]), "day": day(), "level": level()})
	return true

static func can_buy_level() -> bool:
	return is_open() and paid() and level() < LEVELS and Store.gems() >= LEVEL_COST

static func buy_level() -> bool:
	if not can_buy_level():
		return false
	Store.add_gems(-LEVEL_COST)
	_add(LEVEL_PTS)
	Data.save_game()
	return true

# ---------------------------------------------------------------- prizes

## The prize of a level: {} when the free row has none. Kinds: hero, effect, stickers, frame,
## and what Online.grant_reward knows (gold, gems, items, keys).
static func prize(lv: int, gold_row: bool, s: Dictionary = {}) -> Dictionary:
	if s.is_empty():
		s = season()
	var ten := (lv - 1) / 10
	if not gold_row:
		match lv:
			10: return {"gems": 20}
			20, 40: return {"keys": {"gold": 1}}
			30: return {"gems": 30}
			50: return {"gems": 50}
			60: return {"keys": {"legend": 1}}
		match lv % 10:
			2: return {"gold": 500 + ten * 300}
			4: return {"keys": {"silver": 1}}
			6: return {"items": {["stone", "wood", "iron", "silver"][ten % 4]: 6}}
			8: return {"items": {"xp_s": 5}}
		return {}
	var sh := "shard:" + String(s.get("hero", ""))
	match lv:
		1: return {"hero": String(s.get("hero", ""))}
		10: return {"gems": 100, "keys": {"legend": 1}}
		20: return {"effect": String(s["effects"][0])}
		30: return {"frame": String(s["frame"])}
		40: return {"effect": String(s["effects"][1])}
		50: return {"stickers": String(s["stickers"])}
		60: return {"items": {sh: 70}, "keys": {"legend": 3}, "gems": 100}
	match lv % 10:
		1, 5: return {"items": {sh: 20}}
		2: return {"gold": 1500 + ten * 700}
		3: return {"items": {"xp_m": 3}}
		4: return {"gems": 50}
		6: return {"items": {"bp:" + String(Tavern.BP_SLOTS[ten % Tavern.BP_SLOTS.size()]): 5}}
		7: return {"items": {"head": 10}}
		8: return {"keys": {"gold": 1}}
	return {"items": {"xp_l": 2}}

## The prize as Online.grant_reward (and a letter) takes it: things owned already, or not in
## the game yet, become gems. The commander and effects are handed over by take().
static func solid(p: Dictionary, s: Dictionary) -> Dictionary:
	var out := p.duplicate(true)
	if out.has("hero"):
		out.erase("hero")   # joins on purchase, never waits
	if out.has("effect"):
		# a letter cannot carry an effect: hand it over now
		var pid := "wfx_" + String(out["effect"])
		out.erase("effect")
		if Store.owns(pid):
			out["gems"] = int(out.get("gems", 0)) + DUP_GEMS
		else:
			Store._grant(pid)
	if out.has("stickers"):
		var short := String(out["stickers"])
		out.erase("stickers")
		var set3d: Dictionary = load("res://scripts/b3d/battle3d.gd").EMOJI
		if set3d.has(short):
			out["stickers"] = (set3d[short] as Array).map(func(nm): return "%s/%s" % [short, nm])
		else:
			out["gems"] = int(out.get("gems", 0)) + DUP_GEMS
	if out.has("frame"):
		out["frame_perm"] = true
	return out

static func taken(lv: int, gold_row: bool) -> bool:
	# numbers come back from the save as floats
	for x in _st().get("gold" if gold_row else "free", []):
		if int(x) == lv:
			return true
	return false

static func can_take(lv: int, gold_row: bool) -> bool:
	return lv >= 1 and lv <= level() and not taken(lv, gold_row) and (paid() or not gold_row) \
		and not prize(lv, gold_row, _def(int(_st().get("id", 0)))).is_empty()

## Prizes reached and not taken yet: [[level, gold_row], ...].
static func waiting() -> Array:
	var out := []
	for lv in range(1, level() + 1):
		for g in [false, true]:
			if can_take(lv, g):
				out.append([lv, g])
	return out

## Takes one prize. Returns its words ("" = nothing to take).
static func take(lv: int, gold_row: bool) -> String:
	if not is_open() or not can_take(lv, gold_row):
		return ""
	var s := season()
	var p := prize(lv, gold_row, s)
	(_st()["gold" if gold_row else "free"] as Array).append(lv)
	var words := text(p, s)
	if p.has("hero"):
		var c := Cmdrs.get_c(String(p["hero"]))
		if int(c["st"]) < 1:
			c["st"] = 1
			Cmdrs._auto_equip(c)
	Online.grant_reward(solid(p, s))
	Data.save_game()
	return words

static func take_all() -> int:
	var n := 0
	for r in waiting():
		if take(int(r[0]), bool(r[1])) != "":
			n += 1
	return n

## What a prize is called: "Baybars joins you", "Gold x500"...
static func text(p: Dictionary, s: Dictionary) -> String:
	var out := PackedStringArray()
	if p.has("hero"):
		out.append(String(s.get("hero_name", "")))
	if p.has("effect"):
		out.append(String(Treasury.EFFECTS.get(p["effect"], {}).get("n", "Weapon effect")))
	if p.has("frame"):
		out.append("Season frame")
	if p.has("stickers"):
		out.append("%s stickers" % String(s.get("hero_name", "")))
	if p.has("gems"):
		out.append("%d gems" % int(p["gems"]))
	if p.has("gold"):
		out.append("%d gold" % int(p["gold"]))
	for k in p.get("keys", {}):
		out.append("%s key x%d" % [String(k).capitalize(), int(p["keys"][k])])
	for it in p.get("items", {}):
		var nm := Tavern.item_name(String(it))
		if String(it).begins_with("shard:"):
			nm = "%s shards" % String(s.get("hero_name", ""))
		out.append("%s x%d" % [nm, int(p["items"][it])])
	return ", ".join(out)

## The picture and the count of a prize's first thing.
static func icon(p: Dictionary) -> Array:
	if p.has("hero"):
		return ["", ""]
	if p.has("items"):
		var it := String(p["items"].keys()[0])
		return [Tavern.icon(it), "x%d" % int(p["items"][it])]
	if p.has("keys"):
		var k := String(p["keys"].keys()[0])
		return [Tavern.key_tex(k), "x%d" % int(p["keys"][k])]
	if p.has("gems"):
		return ["res://assets/icons/gem_currency.png", str(int(p["gems"]))]
	if p.has("gold"):
		return ["res://assets/icons/gold.png", str(int(p["gold"]))]
	return ["", ""]

# ---------------------------------------------------------------- missions
## [Meta.track id, text, how many]. Only things the 3D battles and the pages really count.
const T := {"win": "Win %d map battles", "boss": "Defeat %d bosses", "arena": "Win %d Arena duels",
	"skill": "Use skills %d times", "crit": "Land %d head hits", "potion": "Drink %d potions",
	"forge": "Forge %d items", "repair": "Repair weapons %d times", "sell": "Sell %d items",
	"socket": "Socket %d runes", "smelt": "Smelt %d items"}

## The small line under each mission.
const HINT := {"win": "Beat your enemies on the world map", "boss": "Bring down the boss of a chapter",
	"arena": "Win against real players", "skill": "Use any skill in battle", "crit": "Aim at the head",
	"potion": "Heal yourself in battle", "forge": "Make gear at the Smith", "repair": "Mend worn weapons at the Smith",
	"sell": "Sell gear you do not need", "socket": "Put runes into your gear", "smelt": "Melt old gear at the Smith"}

const WEEKS := [
	[["win", 10], ["skill", 20], ["crit", 15], ["forge", 5], ["boss", 2]],
	[["win", 12], ["repair", 3], ["potion", 8], ["sell", 10], ["boss", 2]],
	[["win", 14], ["skill", 30], ["arena", 3], ["smelt", 5], ["boss", 3]],
	[["win", 14], ["crit", 25], ["forge", 8], ["socket", 2], ["boss", 3]],
	[["win", 16], ["skill", 40], ["repair", 4], ["sell", 15], ["boss", 3]],
	[["win", 16], ["crit", 30], ["arena", 5], ["potion", 10], ["boss", 4]],
	[["win", 18], ["skill", 45], ["forge", 10], ["smelt", 8], ["boss", 4]],
	[["win", 18], ["crit", 40], ["repair", 5], ["socket", 3], ["boss", 4]],
	[["win", 20], ["skill", 50], ["arena", 6], ["sell", 20], ["boss", 5]],
]
const SEASON_M := [["win", 100], ["win", 200], ["boss", 20], ["boss", 40], ["skill", 400], ["crit", 300],
	["arena", 25], ["forge", 50], ["repair", 25], ["potion", 60]]

static func week_list(w: int) -> Array:
	var out := []
	for i in WEEKS[w].size():
		out.append(_row(WEEKS[w][i], int(_st().get("w", {}).get("%d/%d" % [w, i], 0)), WEEK_PTS))
	return out

static func season_list() -> Array:
	var out := []
	for i in SEASON_M.size():
		out.append(_row(SEASON_M[i], int(_st().get("s", {}).get(str(i), 0)), SEASON_PTS))
	return out

## Today's three daily quests of the Daily page.
static func daily_list() -> Array:
	var out := []
	for q in Meta.daily().get("q", []):
		out.append({"t": String(q["t"]), "have": int(q["have"]), "need": int(q["need"]), "pts": DAILY_PTS, "d": HINT.get(String(q["id"]), "")})
	return out

static func _row(m: Array, have: int, pts: int) -> Dictionary:
	return {"t": String(T[m[0]]) % int(m[1]), "have": mini(have, int(m[1])), "need": int(m[1]), "pts": pts, "d": HINT.get(m[0], "")}

## Meta.track tells the pass everything it counts. A finished mission pays its points at once.
static func track(id: String, n: int) -> void:
	if not is_open():
		return
	roll()
	var st := _st()
	for w in weeks_open():
		for i in WEEKS[w].size():
			_step(st["w"], "%d/%d" % [w, i], WEEKS[w][i], id, n, WEEK_PTS)
	for i in SEASON_M.size():
		_step(st["s"], str(i), SEASON_M[i], id, n, SEASON_PTS)
	# the daily quests, each pays once a day
	var d := Meta.daily()
	if String(st["day"]) != String(d.get("day", "")):
		st["day"] = String(d.get("day", ""))
		st["dn"] = []
	for q in d.get("q", []):
		if int(q["have"]) >= int(q["need"]) and not (st["dn"] as Array).has(String(q["id"])):
			(st["dn"] as Array).append(String(q["id"]))
			_add(DAILY_PTS)

static func _step(box: Dictionary, key: String, m: Array, id: String, n: int, pts: int) -> void:
	if String(m[0]) != id:
		return
	var have := int(box.get(key, 0))
	if have >= int(m[1]):
		return
	have = mini(int(m[1]), have + n)
	box[key] = have
	if have >= int(m[1]):
		_add(pts)

# ---------------------------------------------------------------- self test
## godot --headless --path . -- --pass-test : returns what is wrong (empty = all good).
static func self_test() -> Array:
	var bad := []
	var ok := func(what: String, yes: bool):
		if not yes:
			bad.append(what)
	test_day = -1
	Data.S.erase("pass")
	ok.call("shut before the season is dated", not is_open())
	ok.call("no buying while shut", not buy())
	test_day = 0
	roll()
	var hero := String(SEASONS[0]["hero"])
	Data.S["gem_bal"] = COST - 1
	ok.call("not enough gems", not buy() and Store.gems() == COST - 1)
	Data.S["gem_bal"] = COST + LEVEL_COST
	ok.call("hidden hero", not Cmdrs.owned(hero))
	ok.call("gold row shut without the pass", not can_take(1, true))
	ok.call("buys", buy() and Store.gems() == LEVEL_COST)
	ok.call("hero joins", Cmdrs.owned(hero))
	ok.call("not twice", not buy())
	ok.call("level bought", buy_level() and level() == 2 and Store.gems() == 0)
	ok.call("prize waits", can_take(2, false) and can_take(2, true) and not can_take(3, true))
	var g := int(Data.S["gold"])
	take(2, false)
	ok.call("free gold", int(Data.S["gold"]) == g + 500)
	ok.call("once only", take(2, false) == "")
	var p := points()
	track("win", 10)
	ok.call("week 1 mission pays", points() >= p + WEEK_PTS)
	ok.call("week 2 shut on day 0", int(_st()["w"].get("1/0", 0)) == 0)
	test_day = 58
	ok.call("nine weeks", weeks_open() == 9)
	# every mission of the season done: the last level must be within reach without paying
	var sum := WEEKS.size() * 5 * WEEK_PTS + SEASON_M.size() * SEASON_PTS + DAYS * 3 * DAILY_PTS
	ok.call("enough points in the season", sum >= (LEVELS - 1) * LEVEL_PTS)
	_st()["pts"] = 999999
	_st()["pts"] = mini(int(_st()["pts"]), (LEVELS - 1) * LEVEL_PTS)
	ok.call("top level", level() == LEVELS and not can_buy_level())
	# the save turns numbers into floats: nothing may be taken twice after a reload
	Data.S["pass"] = JSON.parse_string(JSON.stringify(Data.S["pass"]))
	ok.call("still taken after a reload", taken(2, false) and take(2, false) == "")
	take(20, true)
	ok.call("effect", Store.owns("wfx_" + String(SEASONS[0]["effects"][0])))
	take(30, true)
	ok.call("frame", (Data.S.get("arena_frames", []) as Array).has(String(SEASONS[0]["frame"])))
	for lv in range(1, LEVELS + 1):
		ok.call("paid prize at %d" % lv, text(prize(lv, true), season()) != "")
	# the season ends: what was reached waits in the Mail, and the pass starts clean
	var left := waiting().size()
	test_day = DAYS
	ok.call("season over", not is_open())
	ok.call("letter sent", left > 0 and roll())
	ok.call("letter in the box", not Mail.find("pass_1").is_empty() and Mail.has_reward(Mail.find("pass_1")))
	ok.call("clean", points() == 0 and not paid())
	ok.call("hero stays", Cmdrs.owned(hero))
	test_day = -1
	return bad
