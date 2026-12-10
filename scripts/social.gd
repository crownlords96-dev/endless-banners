extends Node
## Player profiles and chat (world chat + private messages). Autoloaded as "Social".
##
## Backend: Supabase (free tier). Fill SUPABASE_URL and SUPABASE_ANON_KEY below
## after creating the project (see SOCIAL_SETUP.md). The anon key is a public
## key by design; the database is protected by row level security.
##
## While the two values are empty the game runs in OFFLINE PREVIEW mode: chat
## works locally with a few simulated players so the screens can be tested.

const SUPABASE_URL := ""
const SUPABASE_ANON_KEY := ""

signal changed(what: String)

const STATE_PATH := "user://social.json"
const MAX_MSG := 200
const MAX_BIO := 120
const MAX_NAME := 16
const POLL_SEC := 4.0
const KEEP := 80

## Avatar icons. "req" = unlock rule: {"lvl": n} hero level, {"best": n} best stage.
const ICONS := [
	{"id": "knight", "n": "Knight", "p": "res://assets/portraits/knight.png", "req": {}},
	{"id": "infantry", "n": "Infantry", "p": "res://assets/portraits/infantry.png", "req": {}},
	{"id": "spears", "n": "Spears", "p": "res://assets/portraits/spears.png", "req": {}},
	{"id": "shooters", "n": "Shooters", "p": "res://assets/portraits/shooters.png", "req": {}},
	{"id": "armored", "n": "Armored", "p": "res://assets/portraits/armored.png", "req": {}},
	{"id": "merchant", "n": "Merchant", "p": "res://assets/portraits/merchant.png", "req": {"lvl": 5}},
	{"id": "smith", "n": "Blacksmith", "p": "res://assets/portraits/smith.png", "req": {"lvl": 10}},
	{"id": "boss_infantry", "n": "Warlord", "p": "res://assets/art/boss_infantry.png", "req": {"best": 5}},
	{"id": "boss_spears", "n": "Pike Tyrant", "p": "res://assets/art/boss_spears.png", "req": {"best": 15}},
	{"id": "boss_shooters", "n": "Hawk Lord", "p": "res://assets/art/boss_shooters.png", "req": {"best": 25}},
	{"id": "boss_armored", "n": "Iron Colossus", "p": "res://assets/art/boss_armored.png", "req": {"best": 40}},
	{"id": "boss_knight", "n": "Dread Knight", "p": "res://assets/art/boss_knight.png", "req": {"best": 60}},
]

## Avatar frames: border colour, width and glow.
const FRAMES := [
	{"id": "wood", "n": "Wood", "c": "#8a6a44", "c2": "#5a4128", "glow": 0, "req": {}},
	{"id": "iron", "n": "Iron", "c": "#9aa4b5", "c2": "#5c6474", "glow": 0, "req": {"lvl": 5}},
	{"id": "bronze", "n": "Bronze", "c": "#d08a46", "c2": "#7a4a1e", "glow": 0, "req": {"best": 10}},
	{"id": "silver", "n": "Silver", "c": "#e4e9f2", "c2": "#8a94a8", "glow": 4, "req": {"best": 25}},
	{"id": "emerald", "n": "Emerald", "c": "#4ce06a", "c2": "#1d7a35", "glow": 6, "req": {"lvl": 20}},
	{"id": "gold", "n": "Gold", "c": "#f2b03a", "c2": "#a86a00", "glow": 8, "req": {"best": 50}},
	{"id": "amethyst", "n": "Amethyst", "c": "#c58cff", "c2": "#6a3aa8", "glow": 10, "req": {"lvl": 35}},
	{"id": "crown", "n": "Crown 96", "c": "#ff5a5a", "c2": "#f2b03a", "glow": 12, "req": {"best": 96}},
]

const REPORT_REASONS := ["Offensive", "Spam", "Cheating", "Other"]

## Words masked in chat, names and bios. Kept short on purpose; extend as needed.
const BAD_WORDS := [
	"fuck", "fucker", "fucking", "shit", "bitch", "bastard", "asshole", "dick", "cunt", "pussy",
	"whore", "slut", "nigger", "nigga", "faggot", "fag", "retard", "rape", "rapist", "nazi",
	"motherfucker", "wanker", "twat", "cock", "porn", "sex", "kys", "killyourself",
]
const LEET := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}

## Simulated players for the offline preview only.
const BOTS := [
	{"id": "bot-aria", "name": "Aria", "cls": "shooters", "icon": "shooters", "frame": "silver", "lvl": 24, "best": 31, "bio": "Arrows first, questions later."},
	{"id": "bot-borin", "name": "Borin", "cls": "armored", "icon": "boss_infantry", "frame": "bronze", "lvl": 15, "best": 18, "bio": "Shield up. Always."},
	{"id": "bot-kael", "name": "Kael", "cls": "knight", "icon": "knight", "frame": "gold", "lvl": 41, "best": 57, "bio": "Looking for a duel partner."},
	{"id": "bot-nyra", "name": "Nyra", "cls": "spears", "icon": "spears", "frame": "emerald", "lvl": 22, "best": 26, "bio": "Spears beat knights. Fact."},
]
const BOT_LINES := [
	"Anyone beat the stage 20 boss yet?", "Spears are so good against knights", "Just forged a +7 sword!",
	"Tip: guard when the enemy shows a heavy attack", "Which class is best for the arena?", "gg everyone",
	"The Hawk Lord hits hard, bring potions", "Looking for tips on gems", "Rubies on the weapon, emeralds on armor",
	"Finally got an Ancient Legendary drop!", "Daily quests are worth it for the gold",
]
const BOT_REPLIES := ["Hey! Good luck on your run.", "Nice to meet you!", "Sure, ask away.", "Haha same here.", "See you in the arena!"]

var st := {}            # persisted state
var msgs := {}          # channel -> Array of message dicts
var profiles := {}      # player id -> profile dict (cache)
var status := "offline" # offline | connecting | online | error
var active := ""        # channel the player is looking at ("" = chat closed)
var last_err := ""
var _last_id := {}      # channel -> highest message id seen (online)
var _dm_last := 0
var _timer: Timer
var _sent: Array = []   # timestamps of own messages (spam guard)
var _muted_until := 0.0
var _busy := 0
var _ticks := 0

func _ready() -> void:
	_load()
	_timer = Timer.new()
	_timer.wait_time = POLL_SEC
	_timer.autostart = true
	_timer.timeout.connect(_tick)
	add_child(_timer)
	if online_mode():
		_auth()
	else:
		_seed_mock()

func online_mode() -> bool:
	return SUPABASE_URL != "" and SUPABASE_ANON_KEY != ""

# ---------------------------------------------------------------- state
func _load() -> void:
	st = {"uid": "", "token": "", "refresh": "", "exp": 0, "blocked": [], "reported": [], "rules_ok": false,
		"last_read": {}, "mock": {}, "next_id": 1, "local_id": ""}
	if FileAccess.file_exists(STATE_PATH):
		var f := FileAccess.open(STATE_PATH, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				for k in d:
					st[k] = d[k]
	if String(st["local_id"]) == "":
		st["local_id"] = "local-%08x" % (randi() & 0x7fffffff)
	if not online_mode() and typeof(st["mock"]) == TYPE_DICTIONARY:
		for ch in st["mock"]:
			msgs[ch] = st["mock"][ch]

func _save() -> void:
	if not online_mode():
		st["mock"] = msgs
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st))

func reset() -> void:
	if FileAccess.file_exists(STATE_PATH):
		DirAccess.remove_absolute(STATE_PATH)
	msgs = {}
	profiles = {}
	_load()
	if not online_mode():
		_seed_mock()

func my_id() -> String:
	if online_mode() and String(st["uid"]) != "":
		return String(st["uid"])
	return String(st["local_id"])

# ---------------------------------------------------------------- profile
func _req_ok(req: Dictionary) -> bool:
	if Data.S == null:
		return req.is_empty()
	if req.has("lvl") and int(Data.S["lvl"]) < int(req["lvl"]):
		return false
	if req.has("best") and int(Data.S["best"]) < int(req["best"]):
		return false
	return true

func req_text(req: Dictionary) -> String:
	if req.has("lvl"):
		return "Reach level %d" % int(req["lvl"])
	if req.has("best"):
		return "Clear stage %d" % int(req["best"])
	return ""

func icon_def(id: String) -> Dictionary:
	for d in ICONS:
		if d["id"] == id:
			return d
	return ICONS[0]

func frame_def(id: String) -> Dictionary:
	for d in FRAMES:
		if d["id"] == id:
			return d
	return FRAMES[0]

func icon_unlocked(id: String) -> bool:
	return _req_ok(icon_def(id)["req"])

func frame_unlocked(id: String) -> bool:
	return _req_ok(frame_def(id)["req"])

func icon_path(id: String) -> String:
	return String(icon_def(id)["p"])

## The player's own profile, read from the save (defaults filled in).
func me() -> Dictionary:
	if Data.S == null:
		return {}
	var p: Dictionary = Data.S.get("profile", {})
	var icon := String(p.get("icon", Data.S["cls"]))
	var frame := String(p.get("frame", "wood"))
	if not icon_unlocked(icon):
		icon = String(Data.S["cls"])
	if not frame_unlocked(frame):
		frame = "wood"
	return {"id": my_id(), "name": String(Data.S["name"]), "cls": String(Data.S["cls"]), "lvl": int(Data.S["lvl"]),
		"best": int(Data.S["best"]), "icon": icon, "frame": frame, "bio": String(p.get("bio", ""))}

## Saves name, bio, icon and frame. Returns "" or an error to show.
func save_profile(name: String, bio: String, icon: String, frame: String) -> String:
	name = name.strip_edges()
	bio = bio.strip_edges().replace("\n", " ")
	if name.length() < 2:
		return "Name needs at least 2 letters."
	if name.length() > MAX_NAME:
		return "Name is too long."
	if has_bad(name):
		return "Please choose another name."
	if bio.length() > MAX_BIO:
		bio = bio.substr(0, MAX_BIO)
	bio = clean(bio)
	if not icon_unlocked(icon) or not frame_unlocked(frame):
		return "That item is still locked."
	Data.S["name"] = name
	Data.S["profile"] = {"icon": icon, "frame": frame, "bio": bio}
	Data.save_game()
	push_profile()
	changed.emit("profile")
	return ""

func profile_of(id: String) -> Dictionary:
	if id == my_id():
		return me()
	if profiles.has(id):
		return profiles[id]
	for b in BOTS:
		if b["id"] == id:
			return b
	return {"id": id, "name": "Player", "cls": "knight", "icon": "knight", "frame": "wood", "lvl": 1, "best": 0, "bio": ""}

func fetch_profile(id: String) -> void:
	if not online_mode() or status != "online" or id == my_id():
		return
	_rest("GET", "/rest/v1/profiles?id=eq.%s&select=*" % id.uri_encode(), null, func(code: int, data):
		if code == 200 and typeof(data) == TYPE_ARRAY and data.size() > 0:
			var p: Dictionary = data[0]
			profiles[id] = {"id": id, "name": String(p.get("name", "Player")), "cls": String(p.get("cls", "knight")),
				"icon": String(p.get("icon", "knight")), "frame": String(p.get("frame", "wood")), "lvl": int(p.get("lvl", 1)),
				"best": int(p.get("best", 0)), "bio": String(p.get("bio", ""))}
			changed.emit("profile"))

func push_profile() -> void:
	if not online_mode() or status != "online" or Data.S == null:
		return
	var p := me()
	p.erase("id")
	p["id"] = my_id()
	_rest("POST", "/rest/v1/profiles", p, func(_c: int, _d): pass, ["Prefer: resolution=merge-duplicates"])

# ---------------------------------------------------------------- moderation
func _norm(word: String) -> String:
	var out := ""
	for ch in word.to_lower():
		out += LEET.get(ch, ch)
	# collapse repeats: "fuuuck" -> "fuck"
	var c := ""
	for ch in out:
		if c.length() > 0 and c[c.length() - 1] == ch:
			continue
		c += ch
	return c

func _is_bad_word(w: String) -> bool:
	var raw := ""
	for ch in w.to_lower():
		var x: String = LEET.get(ch, ch)
		if (x >= "a" and x <= "z"):
			raw += x
	if raw == "":
		return false
	var col := _norm(raw)
	for b in BAD_WORDS:
		var bc := _norm(b)
		if raw == b or col == bc or (b.length() >= 5 and (raw.contains(b) or col.contains(bc))):
			return true
	return false

func has_bad(text: String) -> bool:
	for w in text.split(" ", false):
		if _is_bad_word(w):
			return true
	return _link_re().search(text) != null

var _re: RegEx
func _link_re() -> RegEx:
	if _re == null:
		_re = RegEx.new()
		_re.compile("(?i)(https?://\\S+|www\\.\\S+|\\b\\S+\\.(com|net|org|io|gg|me|ly|xyz|ru)\\b|\\S+@\\S+\\.\\S+|\\+?\\d[\\d\\s-]{7,}\\d)")
	return _re

## Masks bad words and removes links, emails and phone numbers.
func clean(text: String) -> String:
	text = _link_re().sub(text, "[removed]", true)
	var parts := text.split(" ", true)
	for i in parts.size():
		if _is_bad_word(parts[i]):
			parts[i] = "*".repeat(maxi(3, parts[i].length()))
	return " ".join(parts)

func is_blocked(id: String) -> bool:
	return id in st["blocked"]

func block(id: String) -> void:
	if not is_blocked(id) and id != my_id():
		st["blocked"].append(id)
		_save()
		changed.emit("block")

func unblock(id: String) -> void:
	st["blocked"].erase(id)
	_save()
	changed.emit("block")

func blocked_list() -> Array:
	return st["blocked"]

func report(player_id: String, msg: Dictionary, reason: String) -> void:
	var key := "%s:%s" % [player_id, str(msg.get("id", ""))]
	if not key in st["reported"]:
		st["reported"].append(key)
	_save()
	if online_mode() and status == "online":
		_rest("POST", "/rest/v1/reports", {"target": player_id, "message_id": msg.get("id", null), "body": String(msg.get("body", "")),
			"reason": reason}, func(_c: int, _d): pass)

func rules_ok() -> bool:
	return bool(st["rules_ok"])

func accept_rules() -> void:
	st["rules_ok"] = true
	_save()
	push_profile()

# ---------------------------------------------------------------- messages
func dm_channel(other: String) -> String:
	var a := [my_id(), other]
	a.sort()
	return "dm:%s:%s" % [a[0], a[1]]

func dm_other(ch: String) -> String:
	var p := ch.split(":")
	if p.size() < 3:
		return ""
	return p[2] if p[1] == my_id() else p[1]

func messages(ch: String) -> Array:
	var out: Array = []
	for m in msgs.get(ch, []):
		if not is_blocked(String(m["from"])):
			out.append(m)
	return out

func unread(ch: String) -> int:
	var lr := int(st["last_read"].get(ch, 0))
	var n := 0
	for m in messages(ch):
		if int(m["id"]) > lr and String(m["from"]) != my_id():
			n += 1
	return n

func mark_read(ch: String) -> void:
	var a: Array = msgs.get(ch, [])
	if a.size() > 0:
		st["last_read"][ch] = int(a[a.size() - 1]["id"])
		_save()

func dm_unread() -> int:
	var n := 0
	for ch in msgs:
		if String(ch).begins_with("dm:"):
			n += unread(ch)
	return n

## Private conversations, newest first.
func conversations() -> Array:
	var out: Array = []
	for ch in msgs:
		if not String(ch).begins_with("dm:"):
			continue
		var other := dm_other(ch)
		if other == "" or is_blocked(other):
			continue
		var a: Array = msgs[ch]
		if a.is_empty():
			continue
		var last: Dictionary = a[a.size() - 1]
		out.append({"ch": ch, "id": other, "last": last, "unread": unread(ch)})
	out.sort_custom(func(x, y): return float(x["last"]["t"]) > float(y["last"]["t"]))
	return out

## Returns "" when sent, otherwise a reason to show the player.
func send(ch: String, text: String) -> String:
	if Data.S == null:
		return "No hero yet."
	text = text.strip_edges().replace("\n", " ")
	if text == "":
		return "Type a message first."
	if text.length() > MAX_MSG:
		text = text.substr(0, MAX_MSG)
	if ch.begins_with("dm:") and is_blocked(dm_other(ch)):
		return "You blocked this player."
	var now := Time.get_unix_time_from_system()
	if now < _muted_until:
		return "Slow down. You can chat again in %ds." % int(ceil(_muted_until - now))
	_sent = _sent.filter(func(t): return now - float(t) < 10.0)
	if _sent.size() > 0 and now - float(_sent[_sent.size() - 1]) < 1.5:
		return "Slow down a little."
	if _sent.size() >= 5:
		_muted_until = now + 30.0
		return "Too many messages. Wait 30 seconds."
	for m in messages(ch).slice(-3):
		if String(m["from"]) == my_id() and String(m["body"]) == clean(text) and now - float(m["t"]) < 30.0:
			return "You already sent that."
	_sent.append(now)
	var body := clean(text)
	var p := me()
	if online_mode():
		if status != "online":
			return "Not connected yet."
		_rest("POST", "/rest/v1/messages", {"channel": ch, "body": body, "name": p["name"], "cls": p["cls"], "icon": p["icon"],
			"frame": p["frame"], "lvl": p["lvl"]}, _on_sent, ["Prefer: return=minimal"])
		return ""
	_add_local(ch, p, body)
	if ch.begins_with("dm:"):
		var other := dm_other(ch)
		if other.begins_with("bot-"):
			get_tree().create_timer(2.5).timeout.connect(func(): _add_local(ch, profile_of(other), BOT_REPLIES[randi() % BOT_REPLIES.size()]))
	return ""

func _on_sent(code: int, _d) -> void:
	if code >= 300:
		last_err = "Message not sent."
		changed.emit("error")
	else:
		_poll()

func _add_local(ch: String, p: Dictionary, body: String) -> void:
	var m := {"id": int(st["next_id"]), "ch": ch, "from": String(p["id"]), "name": String(p["name"]), "cls": String(p["cls"]),
		"icon": String(p["icon"]), "frame": String(p["frame"]), "lvl": int(p["lvl"]), "body": body, "t": Time.get_unix_time_from_system()}
	st["next_id"] = int(st["next_id"]) + 1
	_append(ch, m)
	_save()
	changed.emit(ch)

func _append(ch: String, m: Dictionary) -> void:
	if not msgs.has(ch):
		msgs[ch] = []
	var a: Array = msgs[ch]
	a.append(m)
	if a.size() > KEEP:
		msgs[ch] = a.slice(a.size() - KEEP)
	if String(m["from"]) != my_id() and not profiles.has(String(m["from"])) and not String(m["from"]).begins_with("bot-"):
		profiles[String(m["from"])] = {"id": m["from"], "name": m["name"], "cls": m["cls"], "icon": m["icon"], "frame": m["frame"],
			"lvl": m["lvl"], "best": 0, "bio": ""}

func ago(t: float) -> String:
	var d := int(Time.get_unix_time_from_system() - t)
	if d < 60:
		return "now"
	if d < 3600:
		return "%dm" % int(d / 60)
	if d < 86400:
		return "%dh" % int(d / 3600)
	return "%dd" % int(d / 86400)

# ---------------------------------------------------------------- offline preview
func _seed_mock() -> void:
	if msgs.has("global") and not (msgs["global"] as Array).is_empty():
		return
	var now := Time.get_unix_time_from_system()
	var lines := ["Welcome to Crown 96 world chat!", "Remember: spears beat knights", "Anyone farming gems?", "gg, just cleared a boss"]
	for i in lines.size():
		var b: Dictionary = BOTS[i % BOTS.size()]
		var m := {"id": int(st["next_id"]), "ch": "global", "from": b["id"], "name": b["name"], "cls": b["cls"], "icon": b["icon"],
			"frame": b["frame"], "lvl": b["lvl"], "body": lines[i], "t": now - (lines.size() - i) * 140.0}
		st["next_id"] = int(st["next_id"]) + 1
		_append("global", m)
	_save()

func _tick() -> void:
	if online_mode():
		_ticks += 1
		if status == "online" and (active != "" or _ticks % 4 == 0):
			_poll()
		return
	if active == "global" and randf() < 0.3:
		var b: Dictionary = BOTS[randi() % BOTS.size()]
		_add_local("global", b, BOT_LINES[randi() % BOT_LINES.size()])

# ---------------------------------------------------------------- Supabase
func _headers(extra: Array = []) -> PackedStringArray:
	var h := PackedStringArray(["apikey: " + SUPABASE_ANON_KEY, "Content-Type: application/json"])
	if String(st["token"]) != "":
		h.append("Authorization: Bearer " + String(st["token"]))
	for e in extra:
		h.append(String(e))
	return h

func _rest(method: String, path: String, body, cb: Callable, extra: Array = []) -> void:
	var hr := HTTPRequest.new()
	hr.timeout = 15.0
	add_child(hr)
	_busy += 1
	hr.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, raw: PackedByteArray):
		_busy -= 1
		hr.queue_free()
		var txt := raw.get_string_from_utf8()
		var data = JSON.parse_string(txt) if txt != "" else null
		if code == 401 and path.begins_with("/rest/") and String(st["refresh"]) != "":
			status = "connecting"
			_refresh()
			return
		cb.call(code, data))
	var m := HTTPClient.METHOD_GET
	if method == "POST":
		m = HTTPClient.METHOD_POST
	elif method == "PATCH":
		m = HTTPClient.METHOD_PATCH
	var err := hr.request(SUPABASE_URL + path, _headers(extra), m, "" if body == null else JSON.stringify(body))
	if err != OK:
		_busy -= 1
		hr.queue_free()
		cb.call(0, null)

func _auth() -> void:
	status = "connecting"
	if String(st["refresh"]) != "":
		_refresh()
		return
	# anonymous sign-in: one account per install, no email needed
	_rest("POST", "/auth/v1/signup", {}, _on_auth)

func _refresh() -> void:
	var rt := String(st["refresh"])
	st["token"] = ""
	_rest("POST", "/auth/v1/token?grant_type=refresh_token", {"refresh_token": rt}, func(code: int, data):
		if code == 200:
			_on_auth(code, data)
		else:
			st["refresh"] = ""
			_rest("POST", "/auth/v1/signup", {}, _on_auth))

func _on_auth(code: int, data) -> void:
	if code != 200 or typeof(data) != TYPE_DICTIONARY or not data.has("access_token"):
		status = "error"
		last_err = "Could not connect to chat."
		changed.emit("status")
		return
	st["token"] = String(data["access_token"])
	st["refresh"] = String(data.get("refresh_token", ""))
	st["exp"] = Time.get_unix_time_from_system() + float(data.get("expires_in", 3600))
	var u = data.get("user", {})
	if typeof(u) == TYPE_DICTIONARY and u.has("id"):
		st["uid"] = String(u["id"])
	_save()
	status = "online"
	push_profile()
	changed.emit("status")
	_poll()

func _iso_to_unix(s: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(s.substr(0, 19)))

func _from_row(r: Dictionary) -> Dictionary:
	return {"id": int(r["id"]), "ch": String(r["channel"]), "from": String(r["sender"]), "name": String(r.get("name", "Player")),
		"cls": String(r.get("cls", "knight")), "icon": String(r.get("icon", "knight")), "frame": String(r.get("frame", "wood")),
		"lvl": int(r.get("lvl", 1)), "body": String(r.get("body", "")), "t": _iso_to_unix(String(r.get("created_at", "")))}

func _poll() -> void:
	if Time.get_unix_time_from_system() > float(st["exp"]) - 120.0:
		status = "connecting"
		_refresh()
		return
	var g := int(_last_id.get("global", 0))
	var q := "/rest/v1/messages?channel=eq.global&order=id.desc&limit=50" if g == 0 else "/rest/v1/messages?channel=eq.global&id=gt.%d&order=id.asc&limit=100" % g
	_rest("GET", q, null, func(code: int, data): _on_rows(code, data, "global"))
	_rest("GET", "/rest/v1/messages?channel=like.dm:*&id=gt.%d&order=id.asc&limit=200" % _dm_last, null, func(code: int, data): _on_rows(code, data, "dm"))

func _on_rows(code: int, data, kind: String) -> void:
	if code != 200 or typeof(data) != TYPE_ARRAY or data.is_empty():
		return
	var rows: Array = data
	rows.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	var touched := {}
	for r in rows:
		var m := _from_row(r)
		var ch := String(m["ch"])
		var known := false
		for x in msgs.get(ch, []):
			if int(x["id"]) == int(m["id"]):
				known = true
		if known:
			continue
		_append(ch, m)
		touched[ch] = true
		if kind == "global":
			_last_id["global"] = maxi(int(_last_id.get("global", 0)), int(m["id"]))
		else:
			_dm_last = maxi(_dm_last, int(m["id"]))
	for ch in touched:
		changed.emit(ch)
