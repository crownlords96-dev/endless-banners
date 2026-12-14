extends Node
## Long-term progress outside duels: skill trees, daily quests, the daily login
## reward and the packed save text. Autoloaded as "Meta". All state lives in Data.S.

# ---------------- skill points ----------------
# One point per level, spent in the skill web (scripts/skill_web.gd) and on
# special moves (scripts/moves.gd). Effects are added in Data.stats().
func points_total() -> int:
	return int(Data.S["lvl"]) - 1

func points_spent() -> int:
	var n := 0
	for k in Data.S.get("sk", {}):
		if not String(k).begins_with("w:"):
			n += int(Data.S["sk"][k])
	return n + SkillWeb.spent()

func points_free() -> int:
	return points_total() - points_spent()

## The first reset is free (try another build at no cost), later ones cost gold.
func free_reset() -> bool:
	return not bool(Data.S.get("reset_used", false))

func reset_cost() -> int:
	return 0 if free_reset() else 25 * int(Data.S["lvl"])

func reset_skills() -> void:
	Data.S["gold"] = int(Data.S["gold"]) - reset_cost()
	Data.S["reset_used"] = true
	Data.S["sk"] = {}
	Data.save_game()

## Skill effects as flat or percent bonuses, applied by Data.stats(). The
## skill web (scripts/skill_web.gd) replaced the old 3x3 grid.
func bonuses() -> Dictionary:
	return SkillWeb.bonuses()

# ---------------- daily quests and login reward ----------------
const QUESTS := [
	{"id": "win", "t": "Win %d duels", "n": [3, 5]},
	{"id": "boss", "t": "Defeat %d boss", "n": [1, 1]},
	{"id": "forge", "t": "Forge items %d times", "n": [2, 4]},
	{"id": "skill", "t": "Use your skill %d times", "n": [4, 8]},
	{"id": "crit", "t": "Land %d critical hits", "n": [5, 10]},
	{"id": "combo", "t": "Land %d combos", "n": [2, 4]},
	{"id": "sell", "t": "Sell %d items", "n": [3, 6]},
	{"id": "socket", "t": "Socket %d gem", "n": [1, 1]},
	{"id": "potion", "t": "Drink %d potions", "n": [2, 3]},
	{"id": "arena", "t": "Win %d Arena duels", "n": [1, 2]},
]
const LOGIN_DAYS := 7

func today() -> String:
	return Time.get_date_string_from_system()

func _days_between(a: String, b: String) -> int:
	var ta := Time.get_unix_time_from_datetime_string(a + "T00:00:00")
	var tb := Time.get_unix_time_from_datetime_string(b + "T00:00:00")
	return int(round((tb - ta) / 86400.0))

## Call when the hero enters the village. Rolls new quests on a new day and
## returns the login reward that is waiting (empty when already claimed).
func refresh_day() -> void:
	var d: Dictionary = Data.S.get("daily", {})
	var t := today()
	if String(d.get("day", "")) != t:
		var pool := QUESTS.filter(func(q): return q["id"] != "arena" or arena_open())
		pool.shuffle()
		var qs := []
		for q in pool.slice(0, 3):
			var hard := randf() < 0.4
			var need: int = q["n"][1 if hard else 0]
			qs.append({"id": q["id"], "t": String(q["t"]) % need, "need": need, "have": 0, "claimed": false})
		d["day"] = t
		d["q"] = qs
		d["ads"] = 0
		d["login_claimed"] = false
		var last := String(d.get("last_login", ""))
		if last == "" or _days_between(last, t) != 1:
			d["streak"] = 0
		Data.S["daily"] = d
		Data.save_game()

func daily() -> Dictionary:
	if Data.S == null:
		return {}
	if not Data.S.has("daily"):
		refresh_day()
	return Data.S["daily"]

func login_ready() -> bool:
	return not bool(daily().get("login_claimed", true))

func login_day() -> int:
	return int(daily().get("streak", 0)) % LOGIN_DAYS + 1

func login_reward(day: int) -> Dictionary:
	var st := int(Data.S["stage"])
	var r := {"gold": (30 + st * 6) * (1 + (day - 1) / 2)}
	if day == 3 or day == 5:
		r["potion"] = 1
	if day == 7:
		r["gem"] = Data.roll_gem(st + 10)
	return r

func claim_login() -> Dictionary:
	var d := daily()
	if bool(d.get("login_claimed", true)):
		return {}
	var day := login_day()
	var r := login_reward(day)
	Data.S["gold"] = int(Data.S["gold"]) + int(r["gold"])
	if r.has("potion"):
		Data.S["potions"] = mini(Data.POTMAX, int(Data.S["potions"]) + int(r["potion"]))
	if r.has("gem"):
		Data.add_gem(r["gem"])
	d["login_claimed"] = true
	d["streak"] = int(d.get("streak", 0)) + 1
	d["last_login"] = today()
	# a victory pose on streak days 3, 7, 14 and 21
	var em := Emotes.on_streak(int(d["streak"]))
	if em != "":
		r["emote"] = em
	Data.save_game()
	return r

func track(id: String, n := 1) -> void:
	if Data.S == null:
		return
	for q in daily().get("q", []):
		if q["id"] == id and int(q["have"]) < int(q["need"]):
			q["have"] = mini(int(q["need"]), int(q["have"]) + n)

func quest_reward(q: Dictionary) -> int:
	return 40 + int(Data.S["stage"]) * 8 * (2 if int(q["need"]) > 1 else 1)

func claim_quest(i: int) -> int:
	var q: Dictionary = daily()["q"][i]
	if bool(q["claimed"]) or int(q["have"]) < int(q["need"]):
		return 0
	q["claimed"] = true
	var g := quest_reward(q)
	Data.S["gold"] = int(Data.S["gold"]) + g
	var all := true
	for x in daily()["q"]:
		all = all and bool(x["claimed"])
	if all:
		Data.add_gem(Data.roll_gem(int(Data.S["stage"])))
	Data.save_game()
	return g

func quests_ready() -> int:
	var n := 0
	for q in daily().get("q", []):
		if not bool(q["claimed"]) and int(q["have"]) >= int(q["need"]):
			n += 1
	return n

# ---------------- rewarded ad limits ----------------
const AD_GOLD_PER_DAY := 5

func ad_gold_left() -> int:
	return AD_GOLD_PER_DAY - int(daily().get("ads", 0))

func ad_gold_amount() -> int:
	return 25 + int(Data.S["stage"]) * 5

func grant_ad_gold() -> int:
	var d := daily()
	d["ads"] = int(d.get("ads", 0)) + 1
	var g := ad_gold_amount()
	Data.S["gold"] = int(Data.S["gold"]) + g
	Data.save_game()
	return g

# ---------------- save as text ----------------
## The whole save packed as text. Not shown to players: progress moves between
## phones only through the player's Google account (cloud save). Kept for the
## cloud save upload format.
func export_code() -> String:
	var raw := JSON.stringify(Data.S).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return "C96-%d-%s" % [raw.size(), Marshalls.raw_to_base64(packed)]

func import_code(code: String) -> bool:
	var c := code.strip_edges()
	if not c.begins_with("C96-"):
		return false
	var parts := c.split("-", true, 2)
	if parts.size() != 3:
		return false
	var packed := Marshalls.base64_to_raw(parts[2])
	if packed.is_empty():
		return false
	var raw := packed.decompress(int(parts[1]), FileAccess.COMPRESSION_DEFLATE)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or not d.has("cls") or not d.has("eq"):
		return false
	Data.S = d
	Data.save_game()
	return true

# ---------------- arena ----------------
## The Arena is an offline ladder of 20 computer champions that resets every
## week. Beat the champion above you to take their rank. Online duels against
## real players need a game server and are not part of this version.
const ARENA_SIZE := 20
const ARENA_FREE := 5
const ARENA_UNLOCK := 6
const ARENA_TITLES := ["the Bold", "the Swift", "Ironhand", "the Red", "of the Gate", "Oathkeeper", "the Grey", "Stormborn", "the Quiet", "Ashblade"]

func week() -> String:
	var d := Time.get_date_dict_from_system()
	var t := Time.get_unix_time_from_datetime_dict(d)
	var monday := t - ((int(d["weekday"]) + 6) % 7) * 86400
	return Time.get_date_string_from_unix_time(monday)

func arena() -> Dictionary:
	var a: Dictionary = Data.S.get("arena", {})
	var w := week()
	if String(a.get("week", "")) != w:
		var last_best := int(a.get("best", 0))
		a = {"week": w, "rank": ARENA_SIZE + 1, "best": ARENA_SIZE + 1, "day": "", "used": 0, "prev_best": last_best, "claimed_prev": last_best == 0}
		Data.S["arena"] = a
	if String(a.get("day", "")) != today():
		a["day"] = today()
		a["used"] = 0
	return a

func arena_open() -> bool:
	return int(Data.S["best"]) >= ARENA_UNLOCK - 1

func arena_left() -> int:
	return ARENA_FREE - int(arena()["used"])

## The champion holding rank r (1 is the top). Same names all week.
func champion(r: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(week() + ":" + str(r))
	var cls: String = Data.ORDER[rng.randi() % Data.ORDER.size()]
	var nm: String = Data.NAMES[rng.randi() % Data.NAMES.size()] + " " + ARENA_TITLES[rng.randi() % ARENA_TITLES.size()]
	var base := maxi(3, int(Data.S["best"]))
	var st := maxi(2, int(round(base * (0.55 + (ARENA_SIZE - r) * 0.035))))
	var f := Data.mk_foe(st)
	var c: Dictionary = Data.CL[cls]
	var k := pow(1.03, st - 1) * (0.8 + 0.15 * (st - 1))
	f["cls"] = cls
	f["name"] = nm
	f["boss"] = false
	f["hp"] = int(round(c["hp"] * k * 1.1))
	f["atk"] = int(round(c["atk"] * k))
	f["arena"] = r
	return f

func arena_reward(r: int) -> int:
	return 30 + int(Data.S["stage"]) * 4 + (ARENA_SIZE - r) * 6

func arena_result(won: bool, r: int) -> Dictionary:
	var a := arena()
	a["used"] = int(a["used"]) + 1
	var out := {"won": won, "rank": int(a["rank"]), "gold": 0}
	if won:
		if r < int(a["rank"]):
			a["rank"] = r
			a["best"] = mini(int(a["best"]), r)
		var g := arena_reward(r)
		Data.S["gold"] = int(Data.S["gold"]) + g
		out["gold"] = g
		out["rank"] = int(a["rank"])
		track("arena")
	Data.save_game()
	return out

func week_reward(best: int) -> Dictionary:
	if best <= 0 or best > ARENA_SIZE:
		return {}
	var r := {"gold": 100 + (ARENA_SIZE - best) * 40}
	if best <= 3:
		r["gem"] = Data.roll_gem(int(Data.S["stage"]) + 30)
	elif best <= 10:
		r["gem"] = Data.roll_gem(int(Data.S["stage"]))
	return r

func claim_week_reward() -> Dictionary:
	var a := arena()
	if bool(a.get("claimed_prev", true)):
		return {}
	var r := week_reward(int(a.get("prev_best", 0)))
	a["claimed_prev"] = true
	if r.has("gold"):
		Data.S["gold"] = int(Data.S["gold"]) + int(r["gold"])
	if r.has("gem"):
		Data.add_gem(r["gem"])
	Data.save_game()
	return r

# ---------------- seasonal events ----------------
## Events follow the calendar. While one runs, every duel win gives Crown
## Shards (bosses give 3), which buy event rewards in the Daily panel.
const EVENTS := [
	{"id": "winter", "n": "Winter Crown", "months": [12, 1], "c": "#a8d8ff", "fx": "snow",
		"d": "Snow falls on the road. Win duels to collect Crown Shards."},
	{"id": "spring", "n": "Spring Tourney", "months": [4], "c": "#ffb3d1", "fx": "petals",
		"d": "Petals drift over the tourney grounds. Win duels to collect Crown Shards."},
	{"id": "summer", "n": "Sunfire Festival", "months": [7], "c": "#ffd36a", "fx": "embers",
		"d": "The festival fires burn all month. Win duels to collect Crown Shards."},
	{"id": "harvest", "n": "Harvest Moon", "months": [10], "c": "#ff9a4a", "fx": "leaves",
		"d": "Leaves fall under the harvest moon. Win duels to collect Crown Shards."},
]

func event() -> Dictionary:
	var m := int(Time.get_date_dict_from_system()["month"])
	for e in EVENTS:
		if m in e["months"]:
			return e
	return {}

func shards() -> int:
	return int(Data.S.get("shards", 0))

func add_shards(n: int) -> void:
	Data.S["shards"] = shards() + n

const SHARD_ITEM := 30
const SHARD_GEM := 12

func buy_event_item(slot: String) -> Dictionary:
	if shards() < SHARD_ITEM:
		return {}
	add_shards(-SHARD_ITEM)
	var it := Data.mk_item(slot, maxi(1, int(Data.S["best"])), 3, Data.S["cls"])
	it["name"] = String(event().get("n", "Event")) + " " + String(it["type"])
	if Data.S["inv"].size() >= Data.PACKMAX:
		var x = Data.S["inv"].pop_front()
		Data.S["gold"] = int(Data.S["gold"]) + Data.sell_val(x)
	Data.S["inv"].append(it)
	Data.save_game()
	return it

func buy_event_gem() -> String:
	if shards() < SHARD_GEM:
		return ""
	add_shards(-SHARD_GEM)
	var g := "%s:1" % Data.pick(Data.GEM_ORDER)
	Data.add_gem(g)
	Data.save_game()
	return g
