extends Node
## Player profiles and chat (world chat + private messages). Autoloaded as "Social".
##
## Backend: Firebase (Anonymous Authentication + Cloud Firestore), used through
## their REST APIs, so no Android/iOS plugin is needed. Fill FIREBASE_API_KEY and
## FIREBASE_PROJECT_ID after creating the project (see SOCIAL_SETUP.md). The web
## API key is public by design; data is protected by firestore.rules.
##
## While the two values are empty the game runs in OFFLINE PREVIEW mode: chat
## works locally with a few simulated players so the screens can be tested.

const FIREBASE_API_KEY := "AIzaSyC-TkZqr3jZEiDrOIgJZz32mDf4QyXx7PY"
const FIREBASE_PROJECT_ID := "crown96-88dc3"

signal changed(what: String)

const STATE_PATH := "user://social.json"
const MAX_MSG := 200
const MAX_BIO := 120
const MAX_NAME := 16
const MIN_NAME := 3
const TICK_SEC := 2.0
const POLL_OPEN := 6.0     # seconds between checks while a chat is open
const POLL_INBOX := 60.0   # seconds between private-inbox checks while chat is closed
const KEEP := 80
const KEEP_DAYS := 7       # messages expire after this (Firestore TTL on "exp")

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
	{"id": "sapphire", "n": "Sapphire", "c": "#4f8dff", "c2": "#1c3f8a", "glow": 10, "req": {"lvl": 50}},
	{"id": "dragon", "n": "Dragonfire", "c": "#ff6a2a", "c2": "#3a1a10", "glow": 12, "req": {"best": 75}},
	{"id": "crown", "n": "Crown 96", "c": "#ff5a5a", "c2": "#f2b03a", "glow": 12, "req": {"best": 96}},
	# Arena prizes (Dec 18): podium frames last 6 days, the Crown rank frame forever.
	# hole = band share measured by tools/cut_arena_prizes.py (crown/wings stick out)
	{"id": "arena_bronze", "n": "Arena Bronze", "c": "#d08a46", "c2": "#7a4a1e", "glow": 4, "req": {"arena": "bronze"}, "hole": 0.202},
	{"id": "arena_silver", "n": "Arena Silver", "c": "#e4e9f2", "c2": "#8a94a8", "glow": 6, "req": {"arena": "silver"}, "hole": 0.213},
	# Battle Pass prize of season 1, kept for good
	{"id": "arena_season1", "n": "Ain Jalut", "c": "#e0b040", "c2": "#7a1420", "glow": 10, "req": {"arena": "season1"}},
	{"id": "arena_season2", "n": "Sixty Duels", "c": "#b3202e", "c2": "#1c1016", "glow": 10, "req": {"arena": "season2"}},
	# season 3 moves: frame_arena_season3_anim.png = its pictures, 8 in a row ([how many, a second])
	{"id": "arena_season3", "n": "Oath of the North", "c": "#7fd8f0", "c2": "#2c4a78", "glow": 10, "req": {"arena": "season3"}, "anim": [32, 12.0]},
	{"id": "arena_season4", "n": "The Hidden Dagger", "c": "#e0485a", "c2": "#2a2438", "glow": 10, "req": {"arena": "season4"}},
	{"id": "arena_gold", "n": "Arena Champion", "c": "#f2b03a", "c2": "#a86a00", "glow": 10, "req": {"arena": "gold"}, "hole": 0.215},
	{"id": "arena_crown", "n": "Arena Crown", "c": "#ff5a5a", "c2": "#f2b03a", "glow": 12, "req": {"arena": "crown"}, "hole": 0.287},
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
	"The Hawk Lord hits hard, bring potions", "Looking for tips on runes", "Rubies on the weapon, emeralds on armor",
	"Finally got an Ancient Legendary drop!", "Daily quests are worth it for the gold",
]
const BOT_REPLIES := ["Hey! Good luck on your run.", "Nice to meet you!", "Sure, ask away.", "Haha same here.", "See you in the arena!"]

var st := {}            # persisted state
var msgs := {}          # channel -> Array of message dicts (sorted by t)
var profiles := {}      # player id -> profile dict (cache)
var status := "offline" # offline | connecting | online | error
var active := ""        # channel the player is looking at ("" = chat closed, "private" = inbox)
var last_err := ""
var _timer: Timer
var _sent: Array = []   # timestamps of own messages (spam guard)
var _muted_until := 0.0
var _next_poll := 0.0
var _next_inbox := 0.0
var _refreshing := false
var _key := FIREBASE_API_KEY
var _project := FIREBASE_PROJECT_ID
var _fs_host := "https://firestore.googleapis.com"
var _auth_host := "https://identitytoolkit.googleapis.com"
var _token_host := "https://securetoken.googleapis.com"
var _dm_seen := {}      # pair id -> "updated" time already fetched

func _ready() -> void:
	_setup_endpoints()
	_load()
	_timer = Timer.new()
	_timer.wait_time = TICK_SEC
	_timer.autostart = true
	_timer.timeout.connect(_tick)
	add_child(_timer)
	if online_mode():
		_auth()
	else:
		_seed_mock()

func online_mode() -> bool:
	return _key != "" and _project != ""

## Local testing against the Firebase emulator: set CROWN96_EMULATOR=127.0.0.1
func _setup_endpoints() -> void:
	var args := OS.get_cmdline_user_args()
	if "--smoke" in args or "--shots" in args or OS.get_environment("CROWN96_OFFLINE") != "":
		_key = ""  # automated tests never touch the real chat
		return
	var emu := OS.get_environment("CROWN96_EMULATOR")
	if emu != "":
		_key = "emulator-key"
		_project = "demo-crown96"
		_fs_host = "http://%s:8080" % emu
		_auth_host = "http://%s:9099/identitytoolkit.googleapis.com" % emu
		_token_host = "http://%s:9099/securetoken.googleapis.com" % emu

# ---------------------------------------------------------------- state
func _load() -> void:
	st = {"uid": "", "token": "", "refresh": "", "exp": 0, "blocked": [], "reported": [], "rules_ok": false,
		"last_read": {}, "mock": {}, "next_id": 1, "local_id": "", "email": "", "name_key": "", "name_fix": false}
	if FileAccess.file_exists(STATE_PATH):
		var f := FileAccess.open(STATE_PATH, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				for k in d:
					st[k] = d[k]
	if String(st["local_id"]) == "":
		st["local_id"] = "local%08x" % (randi() & 0x7fffffff)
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
	_dm_seen = {}
	_load()
	if not online_mode():
		_seed_mock()

## Google Play account deletion: removes the profile, the messages this player sent
## and the anonymous Firebase account, then forgets the local chat state. cb(ok).
func delete_my_data(cb: Callable) -> void:
	if not online_mode() or String(st["token"]) == "":
		if online_mode():
			cb.call(false)
			return
		reset()
		cb.call(true)
		return
	var uid := String(st["uid"])
	var q := {"from": [{"collectionId": "messages", "allDescendants": true}],
		"where": {"fieldFilter": {"field": {"fieldPath": "from"}, "op": "EQUAL", "value": {"stringValue": uid}}}}
	_fs("POST", ":runQuery", {"structuredQuery": q}, func(_c: int, data):
		var writes := []
		if typeof(data) == TYPE_ARRAY:
			for row in data:
				if typeof(row) == TYPE_DICTIONARY and row.has("document"):
					writes.append({"delete": String(row["document"]["name"])})
		var finish := func():
			if String(st.get("name_key", "")) != "":
				_fs("DELETE", "/names/" + String(st["name_key"]), null, func(_c0: int, _d0): pass)
			_fs("DELETE", "/saves/" + uid, null, func(_c1: int, _d1): pass)
			_fs("DELETE", "/profiles/" + uid, null, func(_c2: int, _d2):
				var url := _auth_host + "/v1/accounts:delete?key=" + _key
				_http(HTTPClient.METHOD_POST, url, PackedStringArray(["Content-Type: application/json"]),
					JSON.stringify({"idToken": String(st["token"])}), func(code: int, _d3):
						if code != 200:
							cb.call(false)
							return
						if Data.S != null:
							Data.S.erase("profile")
							Data.save_game()
						reset()
						status = "offline"
						changed.emit("status")
						cb.call(true)))
		if writes.is_empty():
			finish.call()
		else:
			_fs("POST", ":commit", {"writes": writes}, func(_c3: int, _d4): finish.call()))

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
	if req.has("arena") and not Online.frame_owned(String(req["arena"])):
		return false
	return true

func req_text(req: Dictionary) -> String:
	if req.has("lvl"):
		return "Reach level %d" % int(req["lvl"])
	if req.has("best"):
		return "Clear stage %d" % int(req["best"])
	if req.has("arena"):
		return "Reach the Crown rank" if String(req["arena"]) == "crown" else "Arena Competition prize"
	return ""

## the built-in pictures, then the ones Yahya added in the Rig Editor
func icons() -> Array:
	return ICONS + ProfileIcons.LIST.filter(func(i): return not BattlePass.coming(String(i["id"]).trim_prefix("c_")))


func icon_def(id: String) -> Dictionary:
	for d in icons():
		if d["id"] == id:
			return d
	return ICONS[0]

func frame_def(id: String) -> Dictionary:
	for d in FRAMES:
		if d["id"] == id:
			return d
	return FRAMES[0]

## Yahya's Gemini picture of a frame (Dec 17), or "" while it has none (then the
## frame is drawn in its colours). The middle 76% of the picture is the portrait.
const FRAME_ART := "res://assets/art/frames/frame_%s.png"
const FRAME_HOLE := 0.12

func frame_pic(id: String) -> Texture2D:
	var d := frame_def(id)
	return _frame_film(d) if d.has("anim") and not Data.fx_lite_on() else UiCfg.tex(FRAME_ART % d["id"])

var _films := {}
## A frame that moves: its pictures play on their own wherever the frame is drawn (chat,
## lobby, profile). Phones that save their strength, and a missing sheet, show the still one.
func _frame_film(d: Dictionary) -> Texture2D:
	var id := String(d["id"])
	if not _films.has(id):
		_films[id] = UiCfg.tex(FRAME_ART % id)
		var sheet: Texture2D = UiCfg.tex(FRAME_ART % (id + "_anim"))
		if sheet != null:
			var im := sheet.get_image()
			if im.is_compressed():
				im.decompress()
			var n := int(d["anim"][0])
			var w := im.get_width() / 8
			var film := AnimatedTexture.new()
			film.frames = n
			film.speed_scale = float(d["anim"][1])
			for i in n:
				film.set_frame_texture(i, ImageTexture.create_from_image(im.get_region(Rect2i(i % 8 * w, i / 8 * w, w, w))))
				film.set_frame_duration(i, 1.0)
			_films[id] = film
	return _films[id]

var _holes := {}
## How thick the picture frame's band is (share of its width), measured on the
## picture's middle row; FRAME_HOLE when it can't be read.
func frame_hole(id: String) -> float:
	if _holes.has(id):
		return _holes[id]
	if frame_def(id).has("hole"):
		return float(frame_def(id)["hole"])
	var k := FRAME_HOLE
	var t := UiCfg.tex(FRAME_ART % frame_def(id)["id"])   # the still one: a film has no single picture
	if t != null:
		var im := t.get_image()
		if im != null and not im.is_empty():
			if im.is_compressed():
				im.decompress()
			var y := im.get_height() / 2
			var x := 0
			while x < im.get_width() and im.get_pixel(x, y).a < 0.5:
				x += 1
			while x < im.get_width() and im.get_pixel(x, y).a >= 0.5:
				x += 1
			if x < im.get_width() / 2:
				k = float(x) / im.get_width()
	_holes[id] = k
	return k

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
		# an Arena podium frame ran out: back to the frame worn before it
		frame = String(Data.S.get("arena_frame", {}).get("prev", "wood"))
		if not frame_unlocked(frame):
			frame = "wood"
	return {"id": my_id(), "name": String(Data.S["name"]), "cls": String(Data.S["cls"]), "lvl": int(Data.S["lvl"]),
		"best": int(Data.S["best"]), "icon": icon, "frame": frame, "bio": String(p.get("bio", ""))}

# ---------------------------------------------------------------- account names
## Yahya, Dec 26: an account name is letters and numbers only (no spaces, no signs)
## and belongs to one player. Capital and small letters count as the same name. The
## server keeps one paper per name: names/<name in small letters> = {uid}.
const NAME_TAKEN := "This name is taken. Try another."

## What the player typed, with everything but letters and numbers dropped.
func clean_name(t: String) -> String:
	var out := ""
	for ch in t:
		var c := ch.unicode_at(0)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			out += ch
	return out.substr(0, MAX_NAME)

func name_error(name: String) -> String:
	if name != clean_name(name):
		return "Use letters and numbers only."
	if name.length() < MIN_NAME:
		return "The name needs %d letters or more." % MIN_NAME
	if name.length() > MAX_NAME:
		return "The name is too long."
	if has_bad(name):
		return "Please choose another name."
	return ""

func name_key(name: String) -> String:
	return name.to_lower()

## True while the player still has to pick a new name (an old name with signs, or
## one another player holds).
func name_fix() -> bool:
	return bool(st.get("name_fix", false))

func _name_ok(key: String, cb: Callable) -> void:
	st["name_key"] = key
	st["name_fix"] = false
	_save()
	cb.call("")

## Asks the server for the name. cb(error): "" when the name is this player's.
## With no connection the name is taken on trust and asked for again once online.
func claim_name(name: String, cb: Callable) -> void:
	var err := name_error(name)
	if err != "":
		cb.call(err)
		return
	var key := name_key(name)
	if key == String(st.get("name_key", "")):
		_name_ok(key, cb)
		return
	if not online_mode():
		for b in BOTS:
			if name_key(String(b["name"])) == key:
				cb.call(NAME_TAKEN)
				return
		_name_ok(key, cb)
		return
	if status != "online" or String(st["token"]) == "":
		cb.call("")
		return
	var uid := my_id()
	_fs("GET", "/names/" + key, null, func(code: int, data):
		if code == 200 and typeof(data) == TYPE_DICTIONARY:
			if String(_decode(data).get("uid", "")) == uid:
				_name_ok(key, cb)
			else:
				cb.call(NAME_TAKEN)
			return
		if code != 404:
			# no connection, or the server does not keep names yet: on trust
			cb.call("")
			return
		var writes := [_create_w("/names/" + key, {"uid": uid}, "")]
		var old := String(st.get("name_key", ""))
		if old != "":
			writes.append({"delete": _docs_root() + "/names/" + old})
		_commit(writes, func(code2: int, _d2):
			if code2 == 200:
				_name_ok(key, cb)
			elif code2 == 0:
				cb.call("")
			else:
				cb.call(NAME_TAKEN)))

## Once online: make sure the name this phone plays under is really ours.
func _sync_name() -> void:
	if Data.S == null or not online_mode():
		return
	var nm := String(Data.S.get("name", ""))
	if nm == "" or name_key(nm) == String(st.get("name_key", "")):
		return
	var flag := func():
		st["name_fix"] = true
		_save()
		changed.emit("name_fix")
	if name_error(nm) != "":
		flag.call()
		return
	claim_name(nm, func(err: String):
		if err == NAME_TAKEN:
			flag.call())

## Saves name, bio, icon and frame. Returns "" or an error to show.
func save_profile(name: String, bio: String, icon: String, frame: String) -> String:
	name = name.strip_edges()
	bio = bio.strip_edges().replace("\n", " ")
	var bad_name := name_error(name)
	if bad_name != "":
		return bad_name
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
	_fs("GET", "/profiles/" + id, null, func(code: int, data):
		if code == 200 and typeof(data) == TYPE_DICTIONARY:
			var p := _decode(data)
			p["id"] = id
			profiles[id] = p
			changed.emit("profile"))

func push_profile() -> void:
	if not online_mode() or status != "online" or Data.S == null:
		return
	var p := me()
	p.erase("id")
	_fs("PATCH", "/profiles/" + my_id(), {"fields": _encode(p)}, func(_c: int, _d): pass)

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
		var rep := {"reporter": my_id(), "target": player_id, "msg": String(msg.get("id", "")),
			"room": String(msg.get("ch", "")), "body": String(msg.get("body", "")), "reason": reason}
		_commit([_create_w("/reports/" + _rand_id(), rep)], func(_c: int, _d): pass)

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

func _pair(ch: String) -> String:
	return ch.substr(3).replace(":", "_")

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
	var lr := float(st["last_read"].get(ch, 0.0))
	var n := 0
	for m in messages(ch):
		if float(m["t"]) > lr and String(m["from"]) != my_id():
			n += 1
	return n

func mark_read(ch: String) -> void:
	var a: Array = msgs.get(ch, [])
	if a.size() > 0:
		st["last_read"][ch] = float(a[a.size() - 1]["t"])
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
	if _sent.size() > 0 and now - float(_sent[_sent.size() - 1]) < 1.6:
		return "Slow down a little."
	if _sent.size() >= 5:
		_muted_until = now + 30.0
		return "Too many messages. Wait 30 seconds."
	var body := clean(text)
	for m in messages(ch).slice(-3):
		if String(m["from"]) == my_id() and String(m["body"]) == body and now - float(m["t"]) < 30.0:
			return "You already sent that."
	_sent.append(now)
	var p := me()
	if online_mode():
		if status != "online":
			return "Not connected yet."
		_send_online(ch, p, body)
		return ""
	_add_local(ch, p, body)
	if ch.begins_with("dm:"):
		var other := dm_other(ch)
		if other.begins_with("bot-"):
			get_tree().create_timer(2.5).timeout.connect(func(): _add_local(ch, profile_of(other), BOT_REPLIES[randi() % BOT_REPLIES.size()]))
	return ""

func _add_local(ch: String, p: Dictionary, body: String) -> void:
	var m := {"id": "m%d" % int(st["next_id"]), "ch": ch, "from": String(p["id"]), "name": String(p["name"]), "cls": String(p["cls"]),
		"icon": String(p["icon"]), "frame": String(p["frame"]), "lvl": int(p["lvl"]), "body": body, "t": Time.get_unix_time_from_system()}
	st["next_id"] = int(st["next_id"]) + 1
	_append(ch, m)
	_save()
	changed.emit(ch)

## Adds a message if new. Returns true when it was added.
func _append(ch: String, m: Dictionary) -> bool:
	if not msgs.has(ch):
		msgs[ch] = []
	var a: Array = msgs[ch]
	for x in a:
		if String(x["id"]) == String(m["id"]):
			return false
	a.append(m)
	a.sort_custom(func(x, y): return float(x["t"]) < float(y["t"]))
	if a.size() > KEEP:
		msgs[ch] = a.slice(a.size() - KEEP)
	var from := String(m["from"])
	if from != my_id() and not from.begins_with("bot-"):
		var old: Dictionary = profiles.get(from, {})
		profiles[from] = {"id": from, "name": m["name"], "cls": m["cls"], "icon": m["icon"], "frame": m["frame"],
			"lvl": m["lvl"], "best": old.get("best", 0), "bio": old.get("bio", "")}
	return true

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
	var lines := ["Welcome to Crown 96 world chat!", "Remember: spears beat knights", "Anyone farming runes?", "gg, just cleared a boss"]
	for i in lines.size():
		var b: Dictionary = BOTS[i % BOTS.size()]
		var m := {"id": "m%d" % int(st["next_id"]), "ch": "global", "from": b["id"], "name": b["name"], "cls": b["cls"], "icon": b["icon"],
			"frame": b["frame"], "lvl": b["lvl"], "body": lines[i], "t": now - (lines.size() - i) * 140.0}
		st["next_id"] = int(st["next_id"]) + 1
		_append("global", m)
	_save()

func _tick() -> void:
	if not online_mode():
		if active == "global" and randf() < 0.15:
			var b: Dictionary = BOTS[randi() % BOTS.size()]
			_add_local("global", b, BOT_LINES[randi() % BOT_LINES.size()])
		return
	if status != "online":
		return
	var now := Time.get_unix_time_from_system()
	if now > float(st["exp"]) - 120.0:
		_refresh()
		return
	if active != "" and now >= _next_poll:
		_next_poll = now + POLL_OPEN
		if active == "global":
			_poll_room("global")
		elif active.begins_with("dm:"):
			_poll_dm(active)
		_poll_inbox()
	elif now >= _next_inbox:
		_next_inbox = now + POLL_INBOX
		_poll_inbox()

# ---------------------------------------------------------------- Firebase REST
func _docs_root() -> String:
	return "projects/%s/databases/(default)/documents" % _project

## Developer testing only: CROWN96_PROXY=host:port and CROWN96_CA=<pem file>.
func _dev_proxy(hr: HTTPRequest) -> void:
	var px := OS.get_environment("CROWN96_PROXY")
	if px == "":
		return
	var hp := px.rsplit(":", true, 1)
	hr.set_https_proxy(hp[0], int(hp[1]))
	var ca := OS.get_environment("CROWN96_CA")
	if ca != "":
		var cert := X509Certificate.new()
		if cert.load(ca) == OK:
			hr.set_tls_options(TLSOptions.client(cert))

func _http(method: int, url: String, headers: PackedStringArray, body: String, cb: Callable) -> void:
	var hr := HTTPRequest.new()
	hr.timeout = 15.0
	_dev_proxy(hr)
	add_child(hr)
	hr.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, raw: PackedByteArray):
		hr.queue_free()
		var txt := raw.get_string_from_utf8()
		var data = JSON.parse_string(txt) if txt != "" else null
		cb.call(code, data))
	if hr.request(url, headers, method, body) != OK:
		hr.queue_free()
		cb.call(0, null)

## Firestore call. path is relative to the documents root, e.g. "/profiles/abc" or ":commit".
func _fs(method: String, path: String, body, cb: Callable) -> void:
	var m := HTTPClient.METHOD_GET
	if method == "DELETE":
		m = HTTPClient.METHOD_DELETE
	elif method == "POST":
		m = HTTPClient.METHOD_POST
	elif method == "PATCH":
		m = HTTPClient.METHOD_PATCH
	var h := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + String(st["token"])])
	var url := _fs_host + "/v1/" + _docs_root() + path
	_http(m, url, h, "" if body == null else JSON.stringify(body), func(code: int, data):
		if code == 401:
			_refresh()
		elif code == 403 and path == ":commit":
			last_err = "Message not sent (you may be muted)."
			changed.emit("error")
		cb.call(code, data))

func _auth() -> void:
	status = "connecting"
	if String(st["refresh"]) != "":
		_refresh()
		return
	_signup()

## Anonymous sign-in: one account per install, no email needed.
func _signup() -> void:
	var url := _auth_host + "/v1/accounts:signUp?key=" + _key
	_http(HTTPClient.METHOD_POST, url, PackedStringArray(["Content-Type: application/json"]), JSON.stringify({"returnSecureToken": true}), func(code: int, data):
		if code == 200 and typeof(data) == TYPE_DICTIONARY and data.has("idToken"):
			_on_token(String(data["idToken"]), String(data.get("refreshToken", "")), float(data.get("expiresIn", "3600")), String(data.get("localId", "")))
		else:
			_auth_failed())

func _refresh() -> void:
	if _refreshing:
		return
	_refreshing = true
	status = "connecting"
	var rt := String(st["refresh"])
	st["token"] = ""
	var url := _token_host + "/v1/token?key=" + _key
	_http(HTTPClient.METHOD_POST, url, PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		"grant_type=refresh_token&refresh_token=" + rt.uri_encode(), func(code: int, data):
			_refreshing = false
			if code == 200 and typeof(data) == TYPE_DICTIONARY and data.has("id_token"):
				_on_token(String(data["id_token"]), String(data.get("refresh_token", rt)), float(data.get("expires_in", "3600")), String(data.get("user_id", st["uid"])))
			else:
				st["refresh"] = ""
				_signup())

# ---------------------------------------------------------------- Crown 96 account
## The Crown 96 account is a Firebase email + password account, the same one the
## website uses. Creating one from a phone that already plays keeps the same player
## id (the nameless account is turned into the email account), so nothing is lost.
## Every call answers cb(error): "" when it worked, else a line for the player.
const ACCOUNT_ERR := {
	"EMAIL_EXISTS": "This email already has an account. Press SIGN IN.",
	"EMAIL_NOT_FOUND": "Wrong email or password.",
	"INVALID_PASSWORD": "Wrong email or password.",
	"INVALID_LOGIN_CREDENTIALS": "Wrong email or password.",
	"INVALID_EMAIL": "This email address does not look right.",
	"WEAK_PASSWORD": "The password needs 6 letters or more.",
	"USER_DISABLED": "This account is closed.",
	"TOO_MANY_ATTEMPTS_TRY_LATER": "Too many tries. Wait a little and try again.",
	"OPERATION_NOT_ALLOWED": "Crown 96 accounts are not open yet.",
	"CREDENTIAL_TOO_OLD_LOGIN_AGAIN": "Please try again.",
	"TOKEN_EXPIRED": "Please try again.",
}

func account_email() -> String:
	return String(st.get("email", ""))

func signed_in() -> bool:
	return account_email() != ""

func _account_err(code: int, data) -> String:
	if code == 0:
		return "No connection. Check the internet and try again."
	var msg := ""
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("error")) == TYPE_DICTIONARY:
		msg = String(data["error"].get("message", ""))
	var key := msg.get_slice(" ", 0).get_slice(":", 0).strip_edges()
	return String(ACCOUNT_ERR.get(key, "Could not sign in (%s)." % (key if key != "" else str(code))))

func _account_call(what: String, body: Dictionary, email: String, cb: Callable) -> void:
	if not online_mode():
		# no server in tests: pretend it worked
		if what != "sendOobCode":
			st["email"] = email
			_save()
			changed.emit("account")
		cb.call("")
		return
	var url := _auth_host + "/v1/accounts:" + what + "?key=" + _key
	_http(HTTPClient.METHOD_POST, url, PackedStringArray(["Content-Type: application/json"]), JSON.stringify(body), func(code: int, data):
		if code != 200 or typeof(data) != TYPE_DICTIONARY:
			cb.call(_account_err(code, data))
			return
		if what != "sendOobCode":
			st["email"] = email
			if data.has("idToken"):
				status = "connecting"
				_on_token(String(data["idToken"]), String(data.get("refreshToken", st["refresh"])), float(data.get("expiresIn", "3600")), String(data.get("localId", st["uid"])))
			else:
				_save()
			changed.emit("account")
		cb.call(""))

func account_register(email: String, pw: String, cb: Callable) -> void:
	if online_mode() and String(st["token"]) != "" and not signed_in():
		# turn this phone's nameless account into the email account
		_account_call("update", {"idToken": st["token"], "email": email, "password": pw, "returnSecureToken": true}, email, cb)
	else:
		_account_call("signUp", {"email": email, "password": pw, "returnSecureToken": true}, email, cb)

func account_login(email: String, pw: String, cb: Callable) -> void:
	_account_call("signInWithPassword", {"email": email, "password": pw, "returnSecureToken": true}, email, cb)

func account_reset(email: String, cb: Callable) -> void:
	_account_call("sendOobCode", {"requestType": "PASSWORD_RESET", "email": email}, email, cb)

# ---------------------------------------------------------------- account save (Dec 27)
## The game's save kept on the server, one per account (saves/<uid>), so a player
## who signs out and another who signs in on the same phone each find their own
## kingdom. `text` is the save file as written on the phone.
const SAVE_MAX := 900000

## cb(ok). Offline tests keep one save per email in the local state.
func save_push(text: String, cb: Callable = Callable()) -> void:
	var done := func(ok: bool):
		if cb.is_valid():
			cb.call(ok)
	if not signed_in() or text.length() > SAVE_MAX:
		done.call(false)
		return
	if not online_mode():
		var all: Dictionary = st.get("mock_saves", {})
		all[account_email()] = text
		st["mock_saves"] = all
		_save()
		done.call(true)
		return
	if status != "online":
		done.call(false)
		return
	var body := {"fields": _encode({"data": text, "t": int(Time.get_unix_time_from_system())})}
	_fs("PATCH", "/saves/" + my_id(), body, func(code: int, _d): done.call(code == 200))

## cb(state, text): state "found" (text is the save), "none" (this account has no
## save yet) or "fail" (no answer: nothing must be replaced).
func save_pull(cb: Callable) -> void:
	if not signed_in():
		cb.call("fail", "")
		return
	if not online_mode():
		var all: Dictionary = st.get("mock_saves", {})
		if all.has(account_email()):
			cb.call("found", String(all[account_email()]))
		else:
			cb.call("none", "")
		return
	if status != "online":
		cb.call("fail", "")
		return
	_fs("GET", "/saves/" + my_id(), null, func(code: int, data):
		if code == 404:
			cb.call("none", "")
		elif code == 200 and typeof(data) == TYPE_DICTIONARY:
			var d := _decode(data)
			cb.call("found", String(d.get("data", "")))
		else:
			cb.call("fail", ""))

## Forget this phone's sign-in (the account itself stays on the server). The next
## start makes a fresh nameless connection until somebody signs in.
func account_sign_out() -> void:
	for k in ["uid", "token", "refresh", "email", "name_key"]:
		st[k] = ""
	st["exp"] = 0
	st["name_fix"] = false
	st["rules_ok"] = false
	profiles = {}
	status = "offline"
	_save()
	changed.emit("account")
	if online_mode():
		_auth.call_deferred()

func _auth_failed() -> void:
	status = "error"
	last_err = "Could not connect to chat."
	changed.emit("status")

func _on_token(token: String, refresh: String, expires: float, uid: String) -> void:
	st["token"] = token
	st["refresh"] = refresh
	st["exp"] = Time.get_unix_time_from_system() + expires
	if uid != "":
		st["uid"] = uid
	_save()
	var first := status != "online"
	status = "online"
	if first:
		_sync_name()
		push_profile()
		changed.emit("status")
		_next_inbox = 0.0
		_next_poll = 0.0

# --- value encoding (Firestore REST uses typed values)
func _enc(v) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {"booleanValue": v}
		TYPE_INT:
			return {"integerValue": str(v)}
		TYPE_FLOAT:
			return {"doubleValue": v}
		TYPE_ARRAY:
			var vals: Array = []
			for x in v:
				vals.append(_enc(x))
			return {"arrayValue": {"values": vals}}
		TYPE_DICTIONARY:
			return {"mapValue": {"fields": _encode(v)}}
		TYPE_NIL:
			return {"nullValue": null}
	return {"stringValue": str(v)}

func _encode(d: Dictionary) -> Dictionary:
	var f := {}
	for k in d:
		f[k] = _enc(d[k])
	return f

func _dec(v: Dictionary):
	if v.has("stringValue"):
		return String(v["stringValue"])
	if v.has("integerValue"):
		return int(String(v["integerValue"]))
	if v.has("doubleValue"):
		return float(v["doubleValue"])
	if v.has("booleanValue"):
		return bool(v["booleanValue"])
	if v.has("timestampValue"):
		return _ts(String(v["timestampValue"]))
	if v.has("arrayValue"):
		var out: Array = []
		for x in v["arrayValue"].get("values", []):
			out.append(_dec(x))
		return out
	if v.has("mapValue"):
		var o := {}
		var fs: Dictionary = v["mapValue"].get("fields", {})
		for k in fs:
			o[k] = _dec(fs[k])
		return o
	return null

## Decodes a Firestore document into a plain dictionary.
func _decode(doc: Dictionary) -> Dictionary:
	var out := {}
	var fs: Dictionary = doc.get("fields", {})
	for k in fs:
		out[k] = _dec(fs[k])
	return out

func _ts(s: String) -> float:
	var base := float(Time.get_unix_time_from_datetime_string(s.substr(0, 19)))
	var dot := s.find(".")
	if dot == 19:
		var frac := ""
		for i in range(20, s.length()):
			if s[i] >= "0" and s[i] <= "9":
				frac += s[i]
			else:
				break
		base += float("0." + frac) if frac != "" else 0.0
	return base

func _iso(t: float) -> String:
	var ms := int(roundf(fposmod(t, 1.0) * 1000.0))
	return Time.get_datetime_string_from_unix_time(int(t)) + ".%03dZ" % mini(ms, 999)

func _rand_id() -> String:
	const A := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	var s := ""
	for i in 20:
		s += A[randi() % A.length()]
	return s

func _create_w(path: String, fields: Dictionary, server_time := "t") -> Dictionary:
	var w := {"update": {"name": _docs_root() + path, "fields": _encode(fields)}, "currentDocument": {"exists": false}}
	if server_time != "":
		w["updateTransforms"] = [{"fieldPath": server_time, "setToServerValue": "REQUEST_TIME"}]
	return w

func _commit(writes: Array, cb: Callable) -> void:
	_fs("POST", ":commit", {"writes": writes}, cb)

func _send_online(ch: String, p: Dictionary, body: String) -> void:
	var exp_iso := _iso(Time.get_unix_time_from_system() + KEEP_DAYS * 86400.0)
	var fields := {"from": my_id(), "body": body, "name": p["name"], "cls": p["cls"], "icon": p["icon"], "frame": p["frame"], "lvl": p["lvl"]}
	var id := _rand_id()
	var writes: Array = []
	var path := ""
	if ch == "global":
		path = "/rooms/global/messages/" + id
	else:
		var pair := _pair(ch)
		var other := dm_other(ch)
		var members := [my_id(), other]
		members.sort()
		var head := {"members": members, "last": body.substr(0, 60), "lastFrom": my_id()}
		writes.append({"update": {"name": _docs_root() + "/dms/" + pair, "fields": _encode(head)},
			"updateTransforms": [{"fieldPath": "updated", "setToServerValue": "REQUEST_TIME"}]})
		path = "/dms/%s/messages/%s" % [pair, id]
	var w := _create_w(path, fields)
	w["update"]["fields"]["exp"] = {"timestampValue": exp_iso}
	writes.append(w)
	# server-side spam limit: the rules compare this with the previous send time
	writes.append({"update": {"name": _docs_root() + "/rate/" + my_id(), "fields": {}},
		"updateTransforms": [{"fieldPath": "last", "setToServerValue": "REQUEST_TIME"}]})
	# show it right away; the next poll brings the server copy with the same id
	var local := fields.duplicate()
	local["id"] = id
	local["ch"] = ch
	local["t"] = Time.get_unix_time_from_system()
	_append(ch, local)
	changed.emit(ch)
	_commit(writes, func(code: int, _d):
		if code != 200:
			_drop(ch, id)
			if code != 403:
				last_err = "Message not sent."
				changed.emit("error")
		else:
			_next_poll = 0.0)

func _drop(ch: String, id: String) -> void:
	var a: Array = msgs.get(ch, [])
	for i in a.size():
		if String(a[i]["id"]) == id:
			a.remove_at(i)
			changed.emit(ch)
			return

## Newest messages of a collection after the last one we have.
func _query_msgs(parent: String, ch: String) -> void:
	var a: Array = msgs.get(ch, [])
	var since := 0.0
	for m in a:
		since = maxf(since, float(m["t"]) - 5.0)  # small overlap; duplicates are ignored
	var q := {"from": [{"collectionId": "messages"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}], "limit": 50}
	if since > 0.0:
		q["where"] = {"fieldFilter": {"field": {"fieldPath": "t"}, "op": "GREATER_THAN", "value": {"timestampValue": _iso(since)}}}
	_fs("POST", parent + ":runQuery", {"structuredQuery": q}, func(code: int, data):
		if code != 200 or typeof(data) != TYPE_ARRAY:
			return
		var added := false
		for row in data:
			if typeof(row) != TYPE_DICTIONARY or not row.has("document"):
				continue
			var doc: Dictionary = row["document"]
			var d := _decode(doc)
			var m := {"id": String(doc["name"]).get_file(), "ch": ch, "from": String(d.get("from", "")), "name": String(d.get("name", "Player")),
				"cls": String(d.get("cls", "knight")), "icon": String(d.get("icon", "knight")), "frame": String(d.get("frame", "wood")),
				"lvl": int(d.get("lvl", 1)), "body": String(d.get("body", "")), "t": float(d.get("t", 0.0))}
			if _replace_or_append(ch, m):
				added = true
		if added:
			changed.emit(ch))

func _replace_or_append(ch: String, m: Dictionary) -> bool:
	for x in msgs.get(ch, []):
		if String(x["id"]) == String(m["id"]):
			x["t"] = m["t"]  # server time replaces the local guess
			return false
	return _append(ch, m)

func _poll_room(room: String) -> void:
	_query_msgs("/rooms/" + room, room)

func _poll_dm(ch: String) -> void:
	_query_msgs("/dms/" + _pair(ch), ch)

## Lists my private chats; fetches messages of the ones that changed.
func _poll_inbox() -> void:
	var q := {"from": [{"collectionId": "dms"}], "where": {"fieldFilter": {"field": {"fieldPath": "members"}, "op": "ARRAY_CONTAINS",
		"value": {"stringValue": my_id()}}}, "limit": 50}
	_fs("POST", ":runQuery", {"structuredQuery": q}, func(code: int, data):
		if code != 200 or typeof(data) != TYPE_ARRAY:
			return
		for row in data:
			if typeof(row) != TYPE_DICTIONARY or not row.has("document"):
				continue
			var doc: Dictionary = row["document"]
			var pair := String(doc["name"]).get_file()
			var d := _decode(doc)
			var upd := float(d.get("updated", 0.0))
			if float(_dm_seen.get(pair, -1.0)) >= upd:
				continue
			_dm_seen[pair] = upd
			var mem: Array = d.get("members", [])
			if mem.size() != 2:
				continue
			_poll_dm("dm:%s:%s" % [mem[0], mem[1]]))
