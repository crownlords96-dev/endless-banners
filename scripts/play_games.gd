extends Node
## Google Play Games sign-in and cloud save. Autoloaded as "PlayGames".
##
## Uses the GodotPlayGameServices plugin (addons/GodotPlayGameServices) on Android.
## It is only built into the game when the "Android Play" export preset has a
## Game ID (see PLAY_GAMES_SETUP.md). Everywhere else, and in automated tests,
## a TEST MODE simulates a linked player and stores the "cloud" save locally.
##
## Data shown in the game: the Play Games display name only. No email, no photo.
##
## Progress lives in each player's own Google account: the game signs in by
## itself at launch (Play Games asks once on a new phone), uploads the hero
## automatically, and offers a restore when the account's cloud save is ahead.
## There is no save code to copy between players.

signal changed                       # link state or cloud status changed
signal cloud_found(info: Dictionary) # a cloud save with more progress than this phone

const SAVE_NAME := "crown96_save"
const UPLOAD_EVERY := 120.0          # seconds between automatic cloud uploads
const STATE_PATH := "user://play_games.json"
const TEST_CLOUD := "user://cloud_test_save.json"

var available := false   # real plugin present (Android build with Game ID)
var linked := false
var player_name := ""
var player_id := ""
var last_upload := 0.0
var busy := false
var cloud_info := {}     # summary of the last cloud save seen
var _dirty := false
var _sign_in: Node
var _players: Node
var _snapshots: Node
var _st := {}
var _asked := false      # sign-in prompt already shown this launch

func _ready() -> void:
	_load_state()
	if OS.get_name() == "Android" and Engine.has_singleton("GodotPlayGameServices"):
		var pgs := get_node_or_null("/root/GodotPlayGameServices")
		if pgs != null and int(pgs.call("initialize")) == 0:
			available = true
			_sign_in = _client("res://addons/GodotPlayGameServices/scripts/sign_in/sign_in_client.gd")
			_players = _client("res://addons/GodotPlayGameServices/scripts/players/players_client.gd")
			_snapshots = _client("res://addons/GodotPlayGameServices/scripts/snapshots/snapshots_client.gd")
			_sign_in.connect("user_authenticated", _on_authenticated)
			_players.connect("current_player_loaded", _on_player)
			_snapshots.connect("game_loaded", _on_game_loaded)
			_snapshots.connect("game_saved", _on_game_saved)
			_snapshots.connect("conflict_emitted", func(_c): _download())
			# Play Games v2 signs returning players in by itself; a new phone gets one prompt
			_sign_in.call("is_authenticated")
	elif not _is_ci():
		_test_link.call_deferred()
	var t := Timer.new()
	t.wait_time = 15.0
	t.autostart = true
	t.timeout.connect(_maybe_upload)
	add_child(t)

func _client(path: String) -> Node:
	var n: Node = load(path).new()
	add_child(n)
	return n

func _is_ci() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--smoke" in args or "--shots" in args

func test_mode() -> bool:
	return not available

func _load_state() -> void:
	if FileAccess.file_exists(STATE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(STATE_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			for k in d:
				_st[k] = d[k]

func _save_state() -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_st))

# ---------------------------------------------------------------- linking
## Called by the "Sign in with Google Play" button (if the launch prompt was dismissed).
func link() -> void:
	if available:
		busy = true
		changed.emit()
		_sign_in.call("sign_in")
	else:
		_test_link()

## Tests only: drop the simulated link.
func unlink() -> void:
	linked = false
	player_name = ""
	player_id = ""
	changed.emit()

func _test_link() -> void:
	linked = true
	player_name = "Test Player"
	player_id = "test-player"
	changed.emit()
	_download()

func _on_authenticated(ok: bool) -> void:
	busy = false
	if not ok and not _asked:
		# first launch on this phone: show the Play Games sign-in once
		_asked = true
		busy = true
		_sign_in.call("sign_in")
		changed.emit()
		return
	linked = ok
	if ok:
		_players.call("load_current_player", false)
		_download()
	changed.emit()

func _on_player(p) -> void:
	if p == null:
		return
	player_name = String(p.get("display_name"))
	player_id = String(p.get("player_id"))
	changed.emit()

# ---------------------------------------------------------------- cloud save
func _pack() -> Dictionary:
	return {"v": 1, "t": Time.get_unix_time_from_system(), "save": Data.S}

static func summary(save) -> Dictionary:
	if typeof(save) != TYPE_DICTIONARY:
		return {}
	return {"name": String(save.get("name", "?")), "cls": String(save.get("cls", "knight")), "lvl": int(save.get("lvl", 1)),
		"stage": int(save.get("stage", 1)), "best": int(save.get("best", 0))}

## True when save a has clearly more progress than save b.
static func ahead(a: Dictionary, b: Dictionary) -> bool:
	if b.is_empty():
		return not a.is_empty()
	if int(a["best"]) != int(b["best"]):
		return int(a["best"]) > int(b["best"])
	return int(a["lvl"]) > int(b["lvl"])

## Data.save_game() calls this; uploads are batched.
func on_local_saved() -> void:
	_dirty = true

func _maybe_upload() -> void:
	if _dirty and linked and Time.get_unix_time_from_system() - last_upload >= UPLOAD_EVERY:
		upload()

func upload() -> void:
	if not linked or Data.S == null:
		return
	# never overwrite a cloud save that has more progress (e.g. a fresh phone before restoring)
	if not cloud_info.is_empty() and ahead(cloud_info, summary(Data.S)):
		return
	_dirty = false
	last_upload = Time.get_unix_time_from_system()
	var pack := _pack()
	cloud_info = summary(Data.S)
	cloud_info["t"] = pack["t"]
	var bytes := JSON.stringify(pack).to_utf8_buffer()
	if available:
		var s := cloud_info
		_snapshots.call("save_game", SAVE_NAME, "%s · Level %d · Stage %d" % [s["name"], s["lvl"], s["best"]], bytes,
			0, int(s["best"]))
	else:
		var f := FileAccess.open(TEST_CLOUD, FileAccess.WRITE)
		if f:
			f.store_buffer(bytes)
	changed.emit()

func _on_game_saved(ok: bool, _n: String, _d: String) -> void:
	if not ok:
		_dirty = true
		last_upload = 0.0

func _download() -> void:
	if available:
		_snapshots.call("load_game", SAVE_NAME, false)
	elif FileAccess.file_exists(TEST_CLOUD):
		_got_cloud(FileAccess.get_file_as_bytes(TEST_CLOUD))
	else:
		_got_cloud(PackedByteArray())

func _on_game_loaded(snap) -> void:
	_got_cloud(PackedByteArray() if snap == null else snap.get("content"))

func _got_cloud(bytes: PackedByteArray) -> void:
	var d = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size() > 0 else null
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("save")) != TYPE_DICTIONARY:
		cloud_info = {}
		changed.emit()
		if Data.S != null:
			upload()
		return
	cloud_info = summary(d["save"])
	cloud_info["t"] = float(d.get("t", 0.0))
	_cloud_save = d["save"]
	changed.emit()
	if Data.S == null or ahead(cloud_info, summary(Data.S)):
		cloud_found.emit(cloud_info)

var _cloud_save = null

## Replaces this phone's progress with the cloud save.
func restore() -> bool:
	if typeof(_cloud_save) != TYPE_DICTIONARY:
		return false
	Data.S = _cloud_save.duplicate(true)
	Data.save_game()
	Data.load_game()  # runs the save upgrades
	_dirty = false
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _dirty and linked:
			upload()
