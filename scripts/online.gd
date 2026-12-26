extends Node
## Online Arena (autoload "Online"): talks to the Crown 96 Arena server
## (server/arena_server.js) over a WebSocket.
##
## The Arena is players only (Yahya, Dec 16): ranked matchmaking, friend
## challenges with a 4-digit code, a Rank for every account and the
## Competition that restarts every 6 days.
##
## Live duel model: each phone runs its own duel. The other player's hero is
## our "foe" and moves from the network. Each phone is the judge of its OWN
## hero's life: it sends its life and position ~15 times a second, and when its
## hero falls it reports "ko". The server decides each round (first report
## wins) and the match, then moves both ranks.
##
## ARENA_URL empty = the Arena shows "not connected yet". For local testing:
## CROWN96_ARENA_URL=ws://127.0.0.1:8096 (see server/README.md).

signal status_changed(status: String)
signal welcomed(rank: Dictionary)
signal queued
signal match_found(m: Dictionary)
signal match_go
signal net(d: Dictionary)          # live duel messages: st / act / round / emote
signal match_end(d: Dictionary)
signal leaderboard(d: Dictionary)
signal invite_code(code: String)
signal claimed(d: Dictionary)
signal failed(code: String)
signal rematch_asked(name: String)
signal event_info(d: Dictionary)      # weekend event: schedule, shared boss health, top table
signal boss_go(d: Dictionary)         # the server opened (or refused) one boss fight
signal boss_done(d: Dictionary)       # the damage of one boss fight was counted
signal civ_go(d: Dictionary)          # Civilization War: one battle opened (or refused)
signal civ_done(d: Dictionary)        # its result was scored for the player's side
signal event_claimed(d: Dictionary)   # the weekend event prize
signal team_wait(d: Dictionary)        # team battles: in the queue for a room
signal team_found(m: Dictionary)       # the room: slots, you, host, seed, time
signal team_go
signal team_net(d: Dictionary)         # tst / tact / temote / team_down / team_left
signal team_end(d: Dictionary)
signal tier_rewarded(text: String)   # first time reaching a rank tier

## The free test server (Yahya: free until bugs and design are done, then a paid
## server). Set it once the server is up, e.g. "wss://1-2-3-4.sslip.io".
const ARENA_URL := "wss://crown96-arena.onrender.com"
const PROTOCOL := 1
const SEND_HZ := 15.0

## Reward brackets of the Competition (server: BRACKETS). Yahya's prize table,
## Dec 18 2026 ("Design Arena competition rewards"). items = Tavern reward ids
## (xp_s/m/l books, reset_book), keys = Tavern chest keys, frame = profile frame
## worn for the next 6 days. "joined" needs at least MIN_GAMES duels (server).
const REWARDS := {
	"first": {"n": "1st place", "gems": 300, "gold": 15000, "items": {"xp_l": 3, "reset_book": 2},
		"keys": {"legend": 1, "gold": 2}, "frame": "gold"},
	"second": {"n": "2nd place", "gems": 200, "gold": 10000, "items": {"xp_l": 2, "reset_book": 1},
		"keys": {"legend": 1, "gold": 1}, "frame": "silver"},
	"third": {"n": "3rd place", "gems": 150, "gold": 8000, "items": {"xp_l": 1, "xp_m": 2, "reset_book": 1},
		"keys": {"legend": 1}, "frame": "bronze"},
	"top10": {"n": "Top 10", "gems": 100, "gold": 5000, "items": {"xp_m": 3, "reset_book": 1}, "keys": {"gold": 2}},
	"top50": {"n": "Top 50", "gems": 50, "gold": 3000, "items": {"xp_m": 2}, "keys": {"gold": 1}},
	"top100": {"n": "Top 100", "gems": 25, "gold": 1500, "items": {"xp_s": 3}, "keys": {"silver": 2}},
	"joined": {"n": "Took part (5+ duels)", "gems": 0, "gold": 500, "items": {"xp_s": 1}, "keys": {"silver": 1}},
}
## Weekend event prizes by bracket (the server names the bracket; draft amounts).
## "stickers" = Arena stickers only events give (battle3d sticker keys).
const EVENT_REWARDS := {
	"top": {"n": "Top 10 damage", "gems": 50, "gold": 5000, "keys": {"gold": 2},
		"items": {"head": 10, "xp_l": 3}, "stickers": ["saladin/shock"]},
	"kill": {"n": "Boss defeated", "gold": 2000, "keys": {"silver": 1}},
	"tried": {"n": "Took part", "gold": 300},
	"civ_win": {"n": "Winning civilization", "gems": 50, "gold": 5000, "keys": {"gold": 2}, "stickers": ["saladin/dizzy"]},
	"civ_top": {"n": "2nd or 3rd civilization", "gold": 2500, "keys": {"silver": 2}},
	"civ_fought": {"n": "Fought for your civilization", "gold": 800, "keys": {"silver": 1}},
}
const MIN_GAMES := 5
const FRAME_DAYS := 6
const FRAME_NAMES := {"gold": "Gold Champion Frame", "silver": "Silver Frame", "bronze": "Bronze Frame",
	"crown": "Crown Frame"}
## One-time rewards the first time an account reaches a rank tier (also given
## afterwards to players who were already there). Index = server tier_idx.
const TIER_REWARDS := [
	{},
	{"n": "Silver", "gems": 50, "gold": 2000},
	{"n": "Gold", "gems": 100, "gold": 5000},
	{"n": "Platinum", "gems": 150, "keys": {"legend": 1}},
	{"n": "Diamond", "gems": 250, "keys": {"legend": 2}},
	{"n": "Crown", "gems": 500, "frame": "crown", "frame_perm": true},
]
const TIER_COL := {"Bronze": "#c98a4b", "Silver": "#cfd6de", "Gold": "#f2c14e",
	"Platinum": "#9fe3d6", "Diamond": "#7cc4ff", "Crown": "#ff9a3c"}

var status := "off"        # off | connecting | online | error
var last_err := ""
var rank := {}             # from the server: points, tier, tier_idx, w, l, season {...}
var cur_match := {}            # current match: id, ranked, host, seed, opp {...}
var in_match := false
var going := false         # the duel has started (both phones ready)
var last_end := {}         # the last "end" message
var lb := {}               # last leaderboard
var invite := ""           # my open challenge code
var searching := false
var team_search := 0       # 2 or 4 while looking for a team room, else 0
var team_room := {}        # the team room being played
var in_team := false
var team_going := false
var team_last := {}        # the last "team_end"
var _team_at := {}         # place -> when its state may be sent again
var ping_ms := -1
var loopback := false      # test runs only: answer like the server, no network
var _lb_wins := [0, 0]     # loopback rounds won: [me, other]

var _ws: WebSocketPeer
var _url := ""
var _was_open := false
var _retry_at := 0.0
var _retries := 0
var _want := false         # stay connected
var _ping_at := 0.0
var _send_at := 0.0

func _ready() -> void:
	_url = OS.get_environment("CROWN96_ARENA_URL")
	if _url == "":
		_url = ARENA_URL
	var args := OS.get_cmdline_user_args()
	if ("--smoke" in args or "--shots" in args) and OS.get_environment("CROWN96_ARENA_URL") == "":
		_url = ""
	process_mode = Node.PROCESS_MODE_ALWAYS

func configured() -> bool:
	return _url != ""

## Open the connection (the Arena page calls this). Safe to call again.
func connect_arena() -> void:
	_want = true
	if not configured():
		_set_status("off")
		return
	if _ws != null and _ws.get_ready_state() in [WebSocketPeer.STATE_OPEN, WebSocketPeer.STATE_CONNECTING]:
		return
	_open()

## Close when leaving the Arena (never during a match).
func disconnect_arena() -> void:
	if in_match:
		return
	_want = false
	searching = false
	if _ws != null:
		_ws.close()
	_ws = null
	_set_status("off" if not configured() else "idle")

func _open() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 256 * 1024
	_ws.outbound_buffer_size = 256 * 1024
	var tls: TLSOptions = null
	var ca := OS.get_environment("CROWN96_CA")
	if _url.begins_with("wss") and ca != "":
		var cert := X509Certificate.new()
		if cert.load(ca) == OK:
			tls = TLSOptions.client(cert)
	_open_t = Time.get_ticks_msec() / 1000.0
	var err := _ws.connect_to_url(_url, tls)
	_was_open = false
	if err != OK:
		_fail("connect_" + str(err))
		return
	_set_status("connecting")

var _open_t := 0.0

## This phone's Firebase sign-in token (scripts/social.gd keeps it fresh).
func _token() -> String:
	return String(Social.st.get("token", ""))

func _set_status(s: String) -> void:
	if s == status:
		return
	status = s
	status_changed.emit(s)

func _fail(code: String) -> void:
	last_err = code
	_set_status("error")
	_retries += 1
	_retry_at = Time.get_ticks_msec() / 1000.0 + minf(30.0, 2.0 * _retries)

func _process(_delta: float) -> void:
	if _ws == null:
		if _want and configured() and status == "error" and Time.get_ticks_msec() / 1000.0 >= _retry_at:
			_open()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				# the server checks the Firebase sign-in: wait (a few seconds at
				# most) until the chat's anonymous account has its token
				if _token() == "" and Social.online_mode() and _open_t > 0.0 and Time.get_ticks_msec() / 1000.0 - _open_t < 8.0:
					return
				_was_open = true
				_retries = 0
				_hello()
			while _ws.get_available_packet_count() > 0:
				var raw := _ws.get_packet().get_string_from_utf8()
				var d = JSON.parse_string(raw)
				if typeof(d) == TYPE_DICTIONARY:
					_on(d)
			var now := Time.get_ticks_msec() / 1000.0
			if now >= _ping_at:
				_ping_at = now + 5.0
				send({"t": "ping", "c": Time.get_ticks_msec()})
		WebSocketPeer.STATE_CLOSED:
			var lost_match := in_match
			_ws = null
			searching = false
			team_search = 0
			if in_team:
				in_team = false
				team_going = false
				team_last = {"t": "team_end", "win": false, "reason": "lost_connection"}
				team_end.emit(team_last)
			if lost_match:
				# the server ends the match as a loss when a phone drops
				_end_local({"t": "end", "win": false, "reason": "lost_connection", "rank": rank})
			if _want:
				_fail("closed")
			else:
				_set_status("idle")

func send(d: Dictionary) -> void:
	if loopback:
		_loop(d)
		return
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _hello() -> void:
	var S = Data.S
	var s := Data.stats()
	send({"t": "hello", "v": PROTOCOL, "uid": _uid(), "token": _token(),
		"name": String(S["name"]), "cls": String(S["cls"]), "lvl": int(S["lvl"]), "power": Data.power(),
		"hero": {"hp": int(s["hp"]), "atk": int(s["atk"]), "def": int(s["def"]), "crit": int(s["crit"]),
			"cd": int(s["cd"]), "el": Data.weapon_el(), "look": S.get("look", {}), "gear": _gear(), "cmdr": String(S.get("cmdr", "")),
			"sig": Data.sig_id(String(S["cls"])), "wsk": Treasury.skin_of(String(S["cls"]))}})

## Rarity of each worn slot (-1 = empty), so the other phone can draw my hero.
func _gear() -> Dictionary:
	var g := {}
	var eq: Dictionary = Data.S["eq"]
	for sl in ["weapon", "armor", "helm", "charm"]:
		g[sl] = -1 if eq.get(sl) == null else int(eq[sl]["rar"])
	return g

func _uid() -> String:
	var id := Social.my_id()
	var forced := OS.get_environment("CROWN96_ARENA_UID")   # two test copies on one PC
	return forced if forced != "" else id

func _on(d: Dictionary) -> void:
	match String(d.get("t", "")):
		"welcome":
			rank = d.get("rank", {})
			_set_status("online")
			welcomed.emit(rank)
			_check_tiers()
		"pong":
			ping_ms = Time.get_ticks_msec() - int(d.get("c", 0))
		"queued":
			searching = true
			queued.emit()
		"unqueued":
			searching = false
		"invite":
			invite = String(d["code"])
			invite_code.emit(invite)
		"match":
			searching = false
			invite = ""
			cur_match = d
			in_match = true
			going = false
			last_end = {}
			match_found.emit(d)
		"go":
			going = true
			match_go.emit()
		"st", "act", "round", "emote", "fx":
			net.emit(d)
		"team_queued":
			team_search = int(d.get("n", 2))
			team_wait.emit(d)
		"team_unqueued":
			team_search = 0
		"team_match":
			team_search = 0
			searching = false
			team_room = d
			in_team = true
			team_going = false
			team_last = {}
			_team_at = {}
			team_found.emit(d)
		"team_go":
			team_going = true
			team_go.emit()
		"tst", "tact", "tfx", "temote", "team_down", "team_left":
			if in_team:
				if String(d["t"]) == "team_left":
					team_room["host"] = int(d.get("host", team_room.get("host", 0)))
				team_net.emit(d)
		"team_end":
			team_last = d
			in_team = false
			team_going = false
			team_end.emit(d)
		"end":
			if d.has("rank"):
				rank = d["rank"]
			_end_local(d)
			_check_tiers()
		"rank":
			rank = d["rank"]
			welcomed.emit(rank)
			_check_tiers()
		"lb":
			lb = d
			leaderboard.emit(d)
		"claim":
			claimed.emit(d)
		"event":
			event = d
			event_info.emit(d)
		"boss_go":
			boss_go.emit(d)
		"boss_done":
			if d.get("info") is Dictionary:
				event = d["info"]
			boss_done.emit(d)
		"civ_go":
			civ_go.emit(d)
		"civ_done":
			if d.get("info") is Dictionary:
				event = d["info"]
			civ_done.emit(d)
		"event_claim":
			event_claimed.emit(d)
		"rematch_ask":
			rematch_asked.emit(String(d.get("name", "")))
		"rematch_off":
			failed.emit("rematch_off")
		"error":
			last_err = String(d.get("code", "error"))
			if last_err == "bad_token" and Social.online_mode():
				# an old sign-in: get a fresh token, then the socket reopens by itself
				Social._refresh()
				if _ws != null:
					_ws.close()
			failed.emit(last_err)

func _end_local(d: Dictionary) -> void:
	last_end = d
	in_match = false
	going = false
	match_end.emit(d)

# ---------------- calls the pages use ----------------
func find_match() -> void:
	send({"t": "queue"})
	searching = true

func cancel_search() -> void:
	send({"t": "unqueue"})
	searching = false

func create_invite() -> void:
	send({"t": "invite_create"})

func join_invite(code: String) -> void:
	send({"t": "invite_join", "code": code.strip_edges()})

func cancel_invite() -> void:
	send({"t": "invite_cancel"})
	invite = ""

func ask_leaderboard(prev := false) -> void:
	send({"t": "lb", "which": "prev" if prev else "cur"})

func claim_reward() -> void:
	send({"t": "claim"})

## Weekend event (Friday + Saturday): the last schedule and boss state the server sent.
var event: Dictionary = {}

func event_ask() -> void:
	send({"t": "event"})

func boss_start() -> void:
	send({"t": "boss_start", "civ": String(Data.S.get("civ", ""))})

func boss_hit(dmg: int) -> void:
	send({"t": "boss_hit", "dmg": maxi(0, dmg)})

func civ_start(civ: String) -> void:
	send({"t": "civ_start", "civ": civ})

func civ_end(won: bool) -> void:
	send({"t": "civ_end", "won": won})

func event_claim(id: int) -> void:
	send({"t": "event_claim", "id": id})

## The battle is built and the fighters stand ready.
func ready_to_fight() -> void:
	send({"t": "ready"})

## Ask the last opponent for another duel (they must ask too).
func request_rematch() -> void:
	send({"t": "rematch"})

func forfeit() -> void:
	send({"t": "quit"})

# ---------------- team battles (2 v 2, 4 v 4) ----------------
func team_find(n: int) -> void:
	send({"t": "team_find", "n": n})
	team_search = n

func team_cancel() -> void:
	send({"t": "team_cancel"})
	team_search = 0

func team_ready() -> void:
	send({"t": "team_ready"})

## Leaving a team room: a computer fighter takes the place over.
func team_quit() -> void:
	if in_team:
		send({"t": "team_quit"})
	in_team = false
	team_going = false

## One fighter's state (mine, or a computer fighter's when this phone is the host),
## at most TEAM_HZ times a second each.
const TEAM_HZ := 10.0
func team_state(place: int, st: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_team_at.get(place, 0.0)):
		return
	_team_at[place] = now + 1.0 / TEAM_HZ
	st["t"] = "tst"
	st["s"] = place
	send(st)

func team_act(place: int, a: String, extra := {}) -> void:
	var d := {"t": "tact", "s": place, "a": a}
	d.merge(extra)
	send(d)

func team_fell(place: int) -> void:
	send({"t": "team_down", "s": place})

func team_time(hp: Array) -> void:
	send({"t": "team_time", "hp": hp})

# ---------------- the live duel (battle.gd calls these) ----------------
## My hero's state, sent ~15 times a second. x/y are 0..1 of the arena so
## phones with other screen sizes agree.
func send_state(st: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _send_at:
		return
	_send_at = now + 1.0 / SEND_HZ
	st["t"] = "st"
	send(st)

func send_act(a: String, extra := {}) -> void:
	var d := {"t": "act", "a": a}
	d.merge(extra)
	send(d)

## My hero fell in round r ("me"), or (host only) the clock gave it to me ("you").
func send_ko(loser: String, r: int) -> void:
	send({"t": "ko", "loser": loser, "r": r})

# ---------------- rank helpers for the pages ----------------
func tier_name(rk: Dictionary = {}) -> String:
	if rk.is_empty():
		rk = rank
	return String(rk.get("tier", "Unranked"))

func tier_color(rk: Dictionary = {}) -> Color:
	var nm := tier_name(rk).split(" ")[0]
	return Color(String(TIER_COL.get(nm, "#d8c7a0")))

## Seconds until this Competition ends (and a new one starts).
func season_left() -> int:
	var s: Dictionary = rank.get("season", {})
	var ends := float(s.get("ends_at", 0.0)) / 1000.0
	return maxi(0, int(ends - Time.get_unix_time_from_system()))

static func fmt_left(sec: int) -> String:
	var d := int(sec / 86400.0)
	var h := int((sec % 86400) / 3600.0)
	var m := int((sec % 3600) / 60.0)
	if d > 0:
		return "%dd %dh" % [d, h]
	if h > 0:
		return "%dh %dm" % [h, m]
	return "%dm" % m

# ---------------- test runs (--shots): no network ----------------
## A pretend match for automated test runs: the other hero just stands, and
## the rounds and the end come back as the server would send them.
func start_loopback() -> void:
	loopback = true
	_lb_wins = [0, 0]
	rank = {"points": 1000, "tier": "Bronze I", "tier_idx": 0, "w": 0, "l": 0, "season": {"id": 0, "pts": 0, "place": 0, "ends_at": (Time.get_unix_time_from_system() + 86400.0 * 3.0) * 1000.0}}
	_set_status("online")

func _loop(d: Dictionary) -> void:
	match String(d.get("t", "")):
		"ready":
			_on.call_deferred({"t": "go"})
		"ko":
			# "me" = my hero fell, "you" = the clock gave it to me, "opp" = the stand-in fell
			var i_lost := String(d["loser"]) == "me"
			_lb_wins[1 if i_lost else 0] += 1
			_on.call_deferred({"t": "round", "r": int(d["r"]), "loser": "me" if i_lost else "you"})
			if _lb_wins.max() >= 2:
				var won: bool = _lb_wins[0] >= 2
				var dl := 16 if won else -16
				var rk := rank.duplicate(true)
				rk["points"] = int(rk["points"]) + dl
				rk["delta"] = dl
				rk["season_delta"] = 10 if won else 2
				_on.call_deferred({"t": "end", "win": won, "reason": "ko", "ranked": true, "rank": rk})
		"quit":
			_on.call_deferred({"t": "end", "win": false, "reason": "quit", "ranked": true, "rank": rank})


# ---------------- prizes ----------------

## Short text of one reward: "300 gems, 15000 gold, 3 Large XP Book, ...".
static func reward_text(rw: Dictionary) -> String:
	var parts := []
	if int(rw.get("gems", 0)) > 0:
		parts.append("%d gems" % int(rw["gems"]))
	if int(rw.get("gold", 0)) > 0:
		parts.append("%d gold" % int(rw["gold"]))
	var items: Dictionary = rw.get("items", {})
	for it in items:
		parts.append("%d %s" % [int(items[it]), Tavern.item_name(it)])
	var ks: Dictionary = rw.get("keys", {})
	for k in ks:
		parts.append("%d %s Key" % [int(ks[k]), {"wood": "Wooden", "silver": "Silver", "gold": "Gold", "legend": "Legendary"}.get(k, k)])
	if String(rw.get("frame", "")) != "":
		parts.append(String(FRAME_NAMES.get(rw["frame"], "Frame")) + ("" if bool(rw.get("frame_perm", false)) else " (%d days)" % FRAME_DAYS))
	return ", ".join(parts)

## Gives one reward to the player (gold, gems, books, reset books, keys, frame).
func grant_reward(rw: Dictionary) -> void:
	Data.S["gold"] = int(Data.S["gold"]) + int(rw.get("gold", 0))
	if int(rw.get("gems", 0)) > 0:
		Store.add_gems(int(rw["gems"]))
	var items: Dictionary = rw.get("items", {})
	for it in items:
		Tavern.grant(it, int(items[it]))
	var ks: Dictionary = rw.get("keys", {})
	for k in ks:
		Tavern.add_key(k, int(ks[k]))
	# Arena stickers that only events give
	var own: Array = Data.S.get("stickers_own", [])
	for st in rw.get("stickers", []):
		if not own.has(st):
			own.append(st)
	Data.S["stickers_own"] = own
	var fr := String(rw.get("frame", ""))
	if fr != "":
		var prof: Dictionary = Data.S.get("profile", {})
		var worn := String(prof.get("frame", "wood"))
		var prev := worn if not worn.begins_with("arena_") else String(Data.S.get("arena_frame", {}).get("prev", "wood"))
		if bool(rw.get("frame_perm", false)):
			var perm: Array = Data.S.get("arena_frames", [])
			if not perm.has(fr):
				perm.append(fr)
			Data.S["arena_frames"] = perm
			var tf: Dictionary = Data.S.get("arena_frame", {})
			tf["prev"] = prev
			Data.S["arena_frame"] = tf
		else:
			Data.S["arena_frame"] = {"id": fr, "until": int(Time.get_unix_time_from_system()) + FRAME_DAYS * 86400, "prev": prev}
		# put the new prize frame on right away (Social frame "arena_<id>")
		prof["frame"] = "arena_" + fr
		Data.S["profile"] = prof
	Data.save_game()

## True while the player may wear this Arena frame ("gold", "silver", "bronze", "crown").
static func frame_owned(id: String) -> bool:
	var f: Dictionary = Data.S.get("arena_frame", {})
	if String(f.get("id", "")) == id and int(f.get("until", 0)) > int(Time.get_unix_time_from_system()):
		return true
	return (Data.S.get("arena_frames", []) as Array).has(id)

## The profile frame the player wears now ("" = none): a Competition podium
## frame while it lasts, otherwise the permanent Crown frame if earned.
static func frame_now() -> String:
	var f: Dictionary = Data.S.get("arena_frame", {})
	if not f.is_empty() and int(f.get("until", 0)) > int(Time.get_unix_time_from_system()):
		return String(f["id"])
	var perm: Array = Data.S.get("arena_frames", [])
	return String(perm[0]) if not perm.is_empty() else ""

## Grants every tier reward up to the player's tier that was not given yet.
func _check_tiers() -> void:
	if rank.is_empty() or not rank.has("tier_idx"):
		return
	var top := mini(int(rank["tier_idx"]), TIER_REWARDS.size() - 1)
	var done := int(Data.S.get("arena_tier_paid", 0))
	if top <= done:
		return
	var lines := []
	for i in range(done + 1, top + 1):
		var rw: Dictionary = TIER_REWARDS[i]
		grant_reward(rw)
		lines.append("%s rank reached: %s" % [String(rw["n"]), reward_text(rw)])
	Data.S["arena_tier_paid"] = top
	Data.save_game()
	tier_rewarded.emit("\n".join(lines))
