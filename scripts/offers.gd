class_name Offers
## Daily chests and supplies, bought with real money (Yahya, Jan 1 2027).
## Daily chests: each one can be bought once a day, or all three together for less.
## Supplies: gems at once, then one gift a day for 7 or 30 days. A missed day is lost.
## Every content is fixed (no luck), so what the card says is what the player gets.
## Days turn at 00:00 UTC. The web shop sells the same ids (server/shop.js OFFERS); its
## letter names the id and Mail.fetch_own hands it to Offers.web_order.
## State: Data.S["offers"] = {day, got: [daily ids bought on that day], sup: {id: {end, last}}}.

const DAILY := [
	{"pid": "daily_1", "n": "Soldier's Chest", "price": "$0.99", "gems": 120, "c": "#c98d4e",
		"items": {"stone": 10, "wood": 10, "iron": 5}, "keys": {"silver": 1}},
	{"pid": "daily_2", "n": "Commander's Chest", "price": "$1.99", "gems": 240, "c": "#7fb2ff",
		"items": {"xp_m": 2}, "keys": {"gold": 1}},
	{"pid": "daily_3", "n": "King's Chest", "price": "$2.99", "gems": 360, "c": "#ffcf5a",
		"items": {"shard:main": 5}, "keys": {"legend": 1}},
]
const BUNDLE := {"pid": "daily_all", "n": "All three chests", "price": "$3.99", "old": "$5.97"}

## "days" gifts, one a day, the first on the day it is bought.
const SUPPLY := [
	{"pid": "sup_gems", "n": "Gem Supply", "days": 30, "price": "$9.99", "gems": 1200, "c": "#e0405a", "day": {"gems": 100}},
	{"pid": "sup_shards", "n": "Shard Supply", "days": 30, "price": "$14.99", "gems": 1800, "c": "#b48bff", "day": {"items": {"shard:main": 3}}},
	{"pid": "sup_books", "n": "XP Book Supply", "days": 7, "price": "$4.99", "gems": 550, "c": "#7fb2ff", "day": {"items": {"xp_m": 1, "xp_s": 2}}},
	{"pid": "sup_mats", "n": "Repair Supply", "days": 7, "price": "$4.99", "gems": 550, "c": "#ff9d4a", "day": {"items": {"stone": 8, "wood": 8, "iron": 5, "silver": 1}}},
]
## A running supply can be bought again only in its last days (the new days are added on).
const RENEW := 3

## New players only: one offer in the first three days of a hero, bought once.
const WELCOME := {"pid": "welcome_1", "n": "Welcome Chest", "price": "$0.99", "gems": 300,
	"items": {"shard:main": 5}, "keys": {"gold": 1}, "c": "#ffd979"}
const WELCOME_SECS := 3 * 86400

static var test_day := -1  # tests only

static func today() -> int:
	var d := int(Time.get_unix_time_from_system() / 86400.0) if test_day < 0 else test_day
	# a phone clock set back does not bring a day back
	return maxi(d, int(_raw().get("day", 0)))

static func to_reset() -> int:
	return 86400 - int(Time.get_unix_time_from_system()) % 86400

static func _raw() -> Dictionary:
	var o = Data.S.get("offers", {}) if Data.S != null else {}
	return o if o is Dictionary else {}

static func _st() -> Dictionary:
	var o := _raw()
	if not o.has("sup"):
		o = {"day": 0, "got": [], "sup": {}}
	var d := today()
	if int(o["day"]) != d:
		o["day"] = d
		o["got"] = []
	Data.S["offers"] = o
	return o

static func find(pid: String) -> Dictionary:
	if pid == BUNDLE["pid"]:
		return BUNDLE
	if pid == WELCOME["pid"]:
		return WELCOME
	for o in DAILY + SUPPLY:
		if o["pid"] == pid:
			return o
	return {}

static func is_supply(pid: String) -> bool:
	return pid.begins_with("sup_")

# ---------------- the welcome chest ----------------

## Seconds left to buy it (0 = over, bought, or a hero from before heroes had a birth time).
static func welcome_left() -> int:
	if Data.S == null or bool(Data.S.get("welcome_got", false)) or not Data.S.has("born"):
		return 0
	var age := int(Time.get_unix_time_from_system() - float(Data.S["born"]))
	return 0 if age < -3600 else clampi(WELCOME_SECS - age, 0, WELCOME_SECS)

# ---------------- daily chests ----------------

static func bought(pid: String) -> bool:
	return (_st()["got"] as Array).has(pid)

## Days still to come for a supply, today included (0 = not running).
static func days_left(pid: String) -> int:
	var s: Dictionary = _st()["sup"].get(pid, {})
	return maxi(0, int(s.get("end", 0)) - today())

static func can_buy(pid: String) -> bool:
	if find(pid).is_empty():
		return false
	if is_supply(pid):
		return days_left(pid) <= RENEW
	if pid == WELCOME["pid"]:
		return welcome_left() > 0
	if pid == BUNDLE["pid"]:
		for o in DAILY:
			if bought(o["pid"]):
				return false
		return true
	return not bought(pid)

static func can_claim(pid: String) -> bool:
	return days_left(pid) > 0 and int(_st()["sup"][pid].get("last", 0)) < today()

## Gifts waiting now: the dot on the Store button and on the Supplies tab.
static func waiting() -> int:
	var n := 0
	for o in SUPPLY:
		if can_claim(o["pid"]):
			n += 1
	return n

## A letter on a supply's last two days, once for each run, with a button to renew it.
static func remind() -> int:
	if Data.S == null or _raw().is_empty():
		return 0
	var n := 0
	for o in SUPPLY:
		var pid := String(o["pid"])
		var left := days_left(pid)
		if left < 1 or left > 2:
			continue
		var end := int(_st()["sup"][pid]["end"])
		if Mail.deliver({"id": "supend_%s_%d" % [pid, end], "cat": "update", "title": "Your %s is ending" % o["n"],
			"body": "Your %d-Day %s ends %s. Renew it now and the new days are added to the ones you have left, so you do not miss a gift." % [
				int(o["days"]), o["n"], "today" if left == 1 else "tomorrow"],
			"go": "supply", "go_text": "Renew", "until": float(end) * 86400.0}):
			n += 1
	if n > 0:
		Data.save_game()
	return n

# ---------------- giving ----------------

## A gift with "shard:main" turned into the shards of the player's own commander.
static func _real(rw: Dictionary) -> Dictionary:
	var out := {"gems": int(rw.get("gems", 0)), "items": {}, "keys": (rw.get("keys", {}) as Dictionary).duplicate()}
	for it in rw.get("items", {}):
		out["items"]["shard:" + Cmdrs.main_id() if it == "shard:main" else it] = int(rw["items"][it])
	return out

static func sum(list: Array) -> Dictionary:
	var out := {"gems": 0, "items": {}, "keys": {}}
	for rw in list:
		out["gems"] += int(rw["gems"])
		for k in ["items", "keys"]:
			for it in rw[k]:
				out[k][it] = int(out[k].get(it, 0)) + int(rw[k][it])
	return out

## Books a paid order and returns what it gives now (the caller hands it over).
static func _book(pid: String) -> Dictionary:
	var o := find(pid)
	if o.is_empty():
		return {}
	var st := _st()
	if is_supply(pid):
		var s: Dictionary = st["sup"].get(pid, {"end": 0, "last": 0})
		s["end"] = maxi(int(s["end"]), today()) + int(o["days"])
		st["sup"][pid] = s
		return {"gems": int(o["gems"]), "items": {}, "keys": {}}
	if pid == WELCOME["pid"]:
		Data.S["welcome_got"] = true
		return _real(o)
	var parts: Array = DAILY if pid == BUNDLE["pid"] else [o]
	var list := []
	for p in parts:
		if not (st["got"] as Array).has(p["pid"]):
			st["got"].append(p["pid"])
		list.append(_real(p))
	return sum(list)

## A purchase made in the game went through. Returns the gift's words.
static func grant(pid: String) -> String:
	var rw := _book(pid)
	if rw.is_empty():
		return ""
	Online.grant_reward(rw)  # saves the game
	return Online.reward_text(rw)

## A purchase made on crownbot.app: books it and returns the reward for the Mail letter.
static func web_order(pid: String) -> Dictionary:
	return _book(pid)

## Today's gift of a running supply. Returns its words ("" = nothing to claim).
static func claim(pid: String) -> String:
	if not can_claim(pid):
		return ""
	_st()["sup"][pid]["last"] = today()
	var rw := _real(find(pid)["day"])
	Online.grant_reward(rw)
	return Online.reward_text(rw)

# ---------------- checks (godot --headless --path . -- --offers-test) ----------------

static func self_test() -> Array:
	var bad := []
	var ok := func(c: bool, t: String): if not c: bad.append(t)
	var d0 := 30000
	test_day = d0
	Data.S.erase("offers")
	var g0 := Store.gems()
	var k0 := Tavern.keys("silver")
	ok.call(can_buy("daily_1") and can_buy("daily_all"), "all chests open on a new day")
	grant("daily_1")
	ok.call(Store.gems() == g0 + 120, "chest 1 gives 120 gems")
	ok.call(Tavern.keys("silver") == k0 + 1, "chest 1 gives a silver key")
	ok.call(not can_buy("daily_1") and can_buy("daily_2"), "chest 1 once a day")
	ok.call(not can_buy("daily_all"), "no bundle after a single chest")
	test_day = d0 - 1
	ok.call(not can_buy("daily_1"), "clock set back does not reopen a chest")
	test_day = d0 + 1
	ok.call(can_buy("daily_1") and can_buy("daily_all"), "chests open again the next day")
	var sh := Cmdrs.shards(Cmdrs.main_id())
	g0 = Store.gems()
	grant("daily_all")
	ok.call(Store.gems() == g0 + 720 and Cmdrs.shards(Cmdrs.main_id()) == sh + 5, "bundle gives all three")
	ok.call(not can_buy("daily_2") and not can_buy("daily_all"), "bundle closes all three")
	# supplies
	ok.call(waiting() == 0 and not can_claim("sup_gems"), "nothing to claim before buying")
	g0 = Store.gems()
	grant("sup_gems")
	ok.call(Store.gems() == g0 + 1200 and days_left("sup_gems") == 30, "supply: 1200 now, 30 days")
	ok.call(not can_buy("sup_gems"), "a running supply is not sold twice")
	ok.call(claim("sup_gems") != "" and Store.gems() == g0 + 1300, "first gift on the first day")
	ok.call(claim("sup_gems") == "", "one gift a day")
	var n := 1
	for i in range(1, 40):
		test_day = d0 + 1 + i
		if i == 5:
			continue  # a missed day
		if claim("sup_gems") != "":
			n += 1
	ok.call(n == 29, "30 days less the missed one, got %d" % n)
	ok.call(days_left("sup_gems") == 0 and can_buy("sup_gems"), "over: can be bought again")
	# renewing in the last days adds to the end
	grant("sup_mats")
	test_day += 5
	ok.call(days_left("sup_mats") == 2 and can_buy("sup_mats"), "last days: renewable")
	grant("sup_mats")
	ok.call(days_left("sup_mats") == 9, "renewed days are added on")
	var w := web_order("daily_2")
	ok.call(int(w["gems"]) == 240 and int(w["keys"]["gold"]) == 1 and bought("daily_2"), "web order")
	ok.call(web_order("nope").is_empty(), "unknown web order")
	# a letter before a supply ends, once
	Data.S.erase("offers")
	ok.call(remind() == 0, "no supply, no letter")
	grant("sup_books")
	ok.call(remind() == 0, "no letter at the start of a supply")
	test_day += 5
	ok.call(days_left("sup_books") == 2 and remind() == 1 and remind() == 0, "one letter two days before the end")
	grant("sup_books")
	ok.call(remind() == 0, "renewed: no letter")
	test_day += 7
	ok.call(remind() == 1, "the renewed run has its own letter")
	var ml: Dictionary = Data.S["mail"]   # the test letters go away again
	for k in ["box", "got"]:
		ml[k] = (ml[k] as Array).filter(func(x): return not String(x["id"] if x is Dictionary else x).begins_with("supend_"))
	test_day = -1
	Data.S.erase("offers")
	# the welcome chest
	var born = Data.S.get("born")
	Data.S.erase("welcome_got")
	Data.S["born"] = Time.get_unix_time_from_system() - WELCOME_SECS - 5
	ok.call(not can_buy("welcome_1"), "welcome chest: closed after three days")
	Data.S.erase("born")
	ok.call(not can_buy("welcome_1"), "welcome chest: not for old heroes")
	Data.S["born"] = Time.get_unix_time_from_system()
	ok.call(can_buy("welcome_1"), "welcome chest: open for a new hero")
	g0 = Store.gems()
	k0 = Tavern.keys("gold")
	sh = Cmdrs.shards(Cmdrs.main_id())
	grant("welcome_1")
	ok.call(Store.gems() == g0 + 300 and Tavern.keys("gold") == k0 + 1 and Cmdrs.shards(Cmdrs.main_id()) == sh + 5, "welcome chest: contents")
	ok.call(not can_buy("welcome_1"), "welcome chest: once")
	Data.S.erase("welcome_got")
	Data.S["born"] = born if born != null else Time.get_unix_time_from_system()
	# first purchase of a gem pack
	Data.S.erase("gem_first")
	ok.call(Store.first_bonus("gems_3") == 1200, "first purchase doubles")
	ok.call(Store.first_taken(["gems_3", "gems_3", "daily_1"]) == 1200 and Store.first_bonus("gems_3") == 0, "only once for a pack")
	ok.call(Store.first_bonus("gems_1") == 100, "the other packs keep theirs")
	Data.S.erase("gem_first")
	return bad
