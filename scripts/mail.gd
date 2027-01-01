class_name Mail
extends RefCounted
## The Mail inbox (Yahya, Dec 18): Arena battle reports, game update letters and
## rewards with a Claim button. Opened from the round Mail button beside Chat.
##
## Where letters come from:
##   * Reports  - every Arena duel writes one (main._on_finished calls arena_report()).
##   * Updates  - letters that ship inside the game (scripts/mail_news.gd, one per
##                version, plus "coming soon" notes), and letters Yahya writes on the
##                Firebase server (Firestore collection "mail", see MAIL_GUIDE.md).
##                Server letters reach players without a new version of the game.
##   * Rewards  - any letter can carry gold, gems, items or Tavern keys; the player
##                presses Claim (no time limit) or "Read & Claim All".
## A letter can delete itself some days after it arrived ("del_days"); reports do.
##
## Saved in Data.S["mail"] = {"box": [letters], "got": [ids already delivered],
## "fetched": unix time of the last server check}.
## A letter: {id, cat ("report" | "update" | "reward"), title, from, body, t (unix),
## read, claimed, rw ({gold, gems, items: {id: n}, keys: {kind: n}}), del_days}.

const CATS := ["report", "update", "reward"]
const TAB_NAMES := {"report": "Reports", "update": "Updates", "reward": "Rewards"}
const TEAM := "Crown 96 Team"
const REPORT_DAYS := 7      # an Arena report deletes itself after a week
const MAX_REPORTS := 50     # and only the newest 50 are kept
const FETCH_EVERY := 300.0  # seconds between server checks

static func _st() -> Dictionary:
	if Data.S == null:
		return {"box": [], "got": [], "fetched": 0.0}
	var m = Data.S.get("mail")
	if typeof(m) != TYPE_DICTIONARY:
		m = {}
		Data.S["mail"] = m
	if not m.has("box"):
		m["box"] = []
	if not m.has("got"):
		m["got"] = []
	if not m.has("fetched"):
		m["fetched"] = 0.0
	return m

static func now() -> float:
	return Time.get_unix_time_from_system()

## All letters, newest first (expired ones are dropped first).
static func box() -> Array:
	prune()
	var a: Array = _st()["box"]
	a.sort_custom(func(x, y): return float(x.get("t", 0)) > float(y.get("t", 0)))
	return a

## The letters of one tab.
static func of(cat: String) -> Array:
	return box().filter(func(m): return tab_of(m) == cat)

## Which tab a letter shows in: a letter whose reward waits is under Rewards
## until claimed, then it goes back to its own tab.
static func tab_of(m: Dictionary) -> String:
	if has_reward(m) and not bool(m.get("claimed", false)):
		return "reward"
	var c := String(m.get("cat", "update"))
	return "update" if c == "reward" else c

static func has_reward(m: Dictionary) -> bool:
	var rw: Dictionary = m.get("rw", {})
	return int(rw.get("gold", 0)) > 0 or int(rw.get("gems", 0)) > 0 \
		or not (rw.get("items", {}) as Dictionary).is_empty() or not (rw.get("keys", {}) as Dictionary).is_empty()

static func can_claim(m: Dictionary) -> bool:
	return has_reward(m) and not bool(m.get("claimed", false))

## Letters not opened yet (all tabs, or one), plus unclaimed rewards.
static func unread(cat := "") -> int:
	var n := 0
	for m in box():
		if cat != "" and tab_of(m) != cat:
			continue
		if not bool(m.get("read", false)) or can_claim(m):
			n += 1
	return n

static func find(id: String) -> Dictionary:
	for m in _st()["box"]:
		if String(m.get("id", "")) == id:
			return m
	return {}

## Adds a letter once (a letter whose id was delivered before never comes back,
## even after the player deleted it). Returns true when it was new.
static func deliver(m: Dictionary) -> bool:
	var st := _st()
	var id := String(m.get("id", ""))
	if id == "":
		id = "m%d_%d" % [int(now() * 1000.0), randi() % 10000]
		m["id"] = id
	if (st["got"] as Array).has(id):
		return false
	(st["got"] as Array).append(id)
	if (st["got"] as Array).size() > 400:
		st["got"] = (st["got"] as Array).slice(-400)
	m["cat"] = String(m.get("cat", "update"))
	m["title"] = String(m.get("title", "Letter"))
	m["from"] = String(m.get("from", TEAM))
	m["body"] = String(m.get("body", ""))
	m["t"] = float(m.get("t", now()))
	m["read"] = bool(m.get("read", false))
	m["claimed"] = bool(m.get("claimed", false))
	if not m.has("rw"):
		m["rw"] = {}
	(st["box"] as Array).append(m)
	return true

static func mark_read(id: String) -> void:
	var m := find(id)
	if not m.is_empty() and not bool(m.get("read", false)):
		m["read"] = true
		Data.save_game()

## Gives a letter's reward. Returns its text ("" when nothing was given).
static func claim(id: String) -> String:
	var m := find(id)
	if m.is_empty() or not can_claim(m):
		return ""
	m["claimed"] = true
	m["read"] = true
	var rw: Dictionary = m["rw"]
	Online.grant_reward(rw)  # gold, gems, items, keys; saves the game
	return Online.reward_text(rw)

## Opens every letter of a tab and claims every reward in it. Returns the reward text.
static func claim_all(cat := "") -> String:
	var tot := {"gold": 0, "gems": 0, "items": {}, "keys": {}}
	var any := false
	for m in box():
		if cat != "" and tab_of(m) != cat:
			continue
		m["read"] = true
		if can_claim(m):
			any = true
			m["claimed"] = true
			var rw: Dictionary = m["rw"]
			tot["gold"] += int(rw.get("gold", 0))
			tot["gems"] += int(rw.get("gems", 0))
			for k in ["items", "keys"]:
				var d: Dictionary = rw.get(k, {})
				for it in d:
					tot[k][it] = int(tot[k].get(it, 0)) + int(d[it])
	if any:
		Online.grant_reward(tot)
	else:
		Data.save_game()
	return Online.reward_text(tot) if any else ""

## Deletes one letter (a letter with an unclaimed reward cannot be deleted).
static func remove(id: String) -> bool:
	var st := _st()
	var a: Array = st["box"]
	for i in a.size():
		if String(a[i].get("id", "")) == id:
			if can_claim(a[i]):
				return false
			a.remove_at(i)
			Data.save_game()
			return true
	return false

## Deletes the read letters of a tab whose rewards (if any) were claimed.
static func remove_read(cat := "") -> int:
	var st := _st()
	var keep: Array = []
	var n := 0
	for m in st["box"]:
		if (cat == "" or tab_of(m) == cat) and bool(m.get("read", false)) and not can_claim(m):
			n += 1
		else:
			keep.append(m)
	st["box"] = keep
	if n > 0:
		Data.save_game()
	return n

## Drops letters past their "del_days", and old Arena reports.
static func prune() -> void:
	var st := _st()
	var t := now()
	var keep: Array = []
	var reps := 0
	var a: Array = st["box"]
	a.sort_custom(func(x, y): return float(x.get("t", 0)) > float(y.get("t", 0)))
	for m in a:
		var dd := float(m.get("del_days", 0))
		if dd > 0.0 and t - float(m.get("t", t)) > dd * 86400.0 and not can_claim(m):
			continue
		if float(m.get("until", 0)) > 0.0 and t > float(m["until"]) and not can_claim(m):
			continue
		if String(m.get("cat", "")) == "report":
			reps += 1
			if reps > MAX_REPORTS:
				continue
		keep.append(m)
	st["box"] = keep

# ---------------- where letters come from ----------------

## The letters that ship with the game (scripts/mail_news.gd), each once.
static func deliver_news() -> int:
	if Data.S == null:
		return 0
	var n := 0
	var ver := String(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	for l in MailNews.LETTERS:
		var m: Dictionary = (l as Dictionary).duplicate(true)
		var need := String(m.get("ver", ""))
		if need != "" and _ver_less(ver, need):
			continue  # a letter for a later version waits for that version
		if not m.has("t"):
			m["t"] = now()
		elif typeof(m["t"]) == TYPE_STRING:
			m["t"] = float(Time.get_unix_time_from_datetime_string(String(m["t"])))
		if deliver(m):
			n += 1
	if n > 0:
		Data.save_game()
	return n

static func _ver_less(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p < q
	return false

## One Arena duel's report (called when the duel ends).
static func arena_report(r: Dictionary) -> void:
	if Data.S == null:
		return
	var won := bool(r.get("win", false))
	var opp: Dictionary = r.get("opp", {})
	var foe := String(opp.get("name", r.get("name", "a rival")))
	var ms: Dictionary = r.get("ms", {})
	var p: Dictionary = ms.get("p", {})
	var e: Dictionary = ms.get("e", {})
	var rk = r.get("rank", {})
	var lines: Array = []
	lines.append(("You defeated %s in the Arena." if won else "You lost to %s in the Arena.") % foe)
	if not opp.is_empty():
		lines.append("Opponent: %s, level %d %s" % [foe, int(opp.get("lvl", 1)), String(opp.get("cls", "")).capitalize()])
	var reason := String(r.get("reason", ""))
	if reason != "" and reason != "ko":
		lines.append("Ended by: " + {"time": "time ran out", "quit": "a player left", "left": "a player left"}.get(reason, reason))
	if ms.has("rounds"):
		var rd: Array = ms["rounds"]
		if rd.size() >= 2:
			lines.append("Rounds: %d - %d" % [int(rd[0]), int(rd[1])])
	lines.append("")
	lines.append("Damage dealt: %d" % int(p.get("dmg", 0)))
	lines.append("Damage taken: %d" % int(e.get("dmg", 0)))
	if p.has("hp"):
		lines.append("HP left: %d / %d" % [int(p["hp"]), int(p.get("max", p["hp"]))])
	lines.append("Potions used: %d" % int(p.get("potions", 0)))
	if int(p.get("crits", 0)) > 0:
		lines.append("Critical hits: %d" % int(p["crits"]))
	if int(ms.get("secs", 0)) > 0:
		lines.append("Duel time: %ds" % int(ms["secs"]))
	if rk is Dictionary and not (rk as Dictionary).is_empty():
		lines.append("")
		var d := int(rk.get("delta", 0))
		lines.append("Rank: %s, %d points (%s%d)" % [String(rk.get("tier", "")), int(rk.get("points", 0)), "+" if d >= 0 else "", d])
	if int(r.get("gold", 0)) > 0:
		lines.append("Gold won: %d" % int(r["gold"]))
	deliver({"cat": "report", "title": ("Victory over " if won else "Defeat by ") + foe, "from": "Arena",
		"body": "\n".join(lines), "won": won, "del_days": REPORT_DAYS})
	prune()

## Letters Yahya writes on the server (Firestore "mail"), checked every few minutes
## while the player is in the lobby. Needs the chat sign-in (Social online).
static func fetch(force := false, done := Callable()) -> void:
	var st := _st()
	var soc := _social()
	if Data.S == null or soc == null or String(soc.get("status")) != "online":
		return
	if not force and now() - float(st["fetched"]) < FETCH_EVERY:
		return
	st["fetched"] = now()
	var q := {"from": [{"collectionId": "mail"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}], "limit": 30}
	soc.call("_fs", "POST", ":runQuery", {"structuredQuery": q}, func(code: int, data):
		if code != 200 or typeof(data) != TYPE_ARRAY:
			return
		var n := 0
		var made := float(Data.S.get("born", 0.0))
		for row in data:
			if typeof(row) != TYPE_DICTIONARY or not row.has("document"):
				continue
			var doc: Dictionary = row["document"]
			var d: Dictionary = soc.call("_decode", doc)
			if bool(d.get("off", false)):
				continue
			if float(d.get("until", 0.0)) > 0.0 and now() > float(d["until"]):
				continue
			# "old_only": only heroes made before the letter was sent get it (e.g. an apology gift)
			if bool(d.get("old_only", false)) and made > 0.0 and made > float(d.get("t", 0.0)):
				continue
			var rw := {}
			for k in ["gold", "gems"]:
				if int(d.get(k, 0)) > 0:
					rw[k] = int(d[k])
			for k in ["items", "keys"]:
				if typeof(d.get(k)) == TYPE_DICTIONARY and not (d[k] as Dictionary).is_empty():
					rw[k] = d[k]
			var m := {"id": "s_" + String(doc["name"]).get_file(), "cat": String(d.get("cat", "update")),
				"title": String(d.get("title", "News")), "from": String(d.get("from", TEAM)),
				"body": String(d.get("body", "")).replace("\\n", "\n"), "t": float(d.get("t", now())), "rw": rw,
				"del_days": float(d.get("del_days", 0)), "until": float(d.get("until", 0))}
			if deliver(m):
				n += 1
		if n > 0:
			Data.save_game()
			if done.is_valid():
				done.call(n))
	fetch_own(done)

## The player's own letters (Firestore inbox/<uid>/items): gems bought on the web shop
## (crownbot.app/shop.html). The game server writes one letter per paid order (server/shop.js);
## once it is in the Mail box the game marks it got = true, so it never arrives twice, not even
## on another phone with the same account.
static func fetch_own(done := Callable(), page := "") -> void:
	var soc := _social()
	if Data.S == null or soc == null or String(soc.get("status")) != "online":
		return
	var uid := String(soc.call("my_id"))
	if uid == "":
		return
	soc.call("_fs", "GET", "/inbox/%s/items?pageSize=100%s" % [uid, "" if page == "" else "&pageToken=" + page.uri_encode()], null, func(code: int, data):
		if code != 200 or typeof(data) != TYPE_DICTIONARY:
			return
		var n := 0
		for doc in data.get("documents", []):
			if typeof(doc) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = soc.call("_decode", doc)
			var key := String(doc.get("name", "")).get_file()
			if key == "" or bool(d.get("got", false)):
				continue
			var gems := int(d.get("gems", 0))
			var rw := {"gems": gems} if gems > 0 else {}
			var got: Array = _st()["got"]
			# a daily chest or a supply bought on the site: booked once, its gift is in the letter
			if String(d.get("offer", "")) != "" and not got.has("p_" + key):
				var list: Array = [{"gems": gems, "items": {}, "keys": {}}]
				for pid in String(d["offer"]).split(",", false):
					var part := Offers.web_order(pid)
					if not part.is_empty():
						list.append(part)
				rw = Offers.sum(list)
			# gem packs from the site: the first purchase of each pack is doubled here, so the
			# game and the site share one first time
			var extra := ""
			if not got.has("p_" + key):
				var x2 := Store.first_taken(Array(String(d.get("packs", "")).split(",", false)))
				if x2 > 0:
					rw["gems"] = int(rw.get("gems", 0)) + x2
					extra = "\n\nFirst purchase of this pack: %d more gems are inside." % x2
			var m := {"id": "p_" + key, "cat": "reward", "title": String(d.get("title", "Thank you for your purchase")),
				"from": TEAM, "body": String(d.get("body", "")) + extra, "t": float(d.get("t", now())),
				"rw": rw}
			if deliver(m):
				n += 1
			# delivered (now or before): tell the server so the letter is not sent again
			soc.call("_fs", "PATCH", "/inbox/%s/items/%s?updateMask.fieldPaths=got" % [uid, key],
				{"fields": {"got": {"booleanValue": true}}}, func(_c: int, _d): pass)
		if n > 0:
			Data.save_game()
			if done.is_valid():
				done.call(n)
		# more than one page of letters: old ones stay on the server, new ones may be on the last page
		var more := String(data.get("nextPageToken", ""))
		if more != "":
			fetch_own(done, more))

static func _social() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Social") if ml != null else null

## "Today 13:49", "Yesterday", "3d ago" or "12/14".
static func when(t: float) -> String:
	var dt := now() - t
	if dt < 60.0:
		return "Just now"
	if dt < 3600.0:
		return "%dm ago" % int(dt / 60.0)
	if dt < 86400.0:
		return "%dh ago" % int(dt / 3600.0)
	if dt < 7.0 * 86400.0:
		return "%dd ago" % int(dt / 86400.0)
	var d := Time.get_datetime_dict_from_unix_time(int(t))
	return "%d/%d" % [int(d["month"]), int(d["day"])]

static func stamp(t: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(t))
	return "%04d/%02d/%02d %02d:%02d" % [int(d["year"]), int(d["month"]), int(d["day"]), int(d["hour"]), int(d["minute"])]
