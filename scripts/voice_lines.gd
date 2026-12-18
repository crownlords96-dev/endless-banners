class_name VoiceLines
extends RefCounted
## Spoken battle lines of a character (Yahya's MP3 recordings): one when the
## character enters the battle, and one per move that is said from time to time
## when the move is used. Attached in the Rig Editor's "Voice lines..." page
## (tools/voice_editor.gd) and saved in scripts/voice_edits.gd:
##   V = {who: {"chance": 40, "cd": 10, "db": 0, "lines": {"entry": {"f": file, "t": words},
##              "entry_2": {...}, "entry_3": {...},   (more entry lines: one is picked at random)
##              <move id>: {"f": file, "t": words}}}}
## who  = a commander's rig id ("foe_saladin") or a champion id ("ashkar")
## f    = res://assets/voice/chars/<who>/<key>.mp3 ("" = not recorded yet)
## t    = the words (shown in the editor; the recording is what plays)
## chance = % that a move says its line, cd = seconds of quiet after any line,
## db   = loudness change for this character's recordings.
## The entry line always plays. A line never cuts the guide (Sir Alden) mid-sentence.

const EDITS_PATH := "res://scripts/voice_edits.gd"
const DIR := "res://assets/voice/chars"
const CHANCE := 40
const CD := 10.0

static var _v = null
static var _last := -1000.0   # seconds (ticks) when the last line was said

## The saved voice lines. The editor passes its unsaved ones with use().
static func edits() -> Dictionary:
	if _v == null:
		_v = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				var m: Dictionary = sc.get_script_constant_map()
				if m.get("V") is Dictionary:
					_v = (m["V"] as Dictionary).duplicate(true)
	return _v

static func use(v: Dictionary) -> void:
	_v = v

static func forget() -> void:
	_v = null

## Who is speaking for the hero now: the worn champion, else the account's commander.
static func who() -> String:
	if Data.S == null:
		return ""
	var ch := Treasury.champion()
	if ch != "":
		return ch
	return String(Data.S.get("cmdr", ""))

static func cfg(w: String) -> Dictionary:
	var c = edits().get(w, {})
	return c if c is Dictionary else {}

static func line(w: String, key: String) -> Dictionary:
	var l = cfg(w).get("lines", {}).get(key, {})
	return l if l is Dictionary else {}

## The recording as a sound: imported (the game) or read straight from the file
## (the Rig Editor, before Godot has imported a new MP3).
static func stream(path: String) -> AudioStream:
	if path == "":
		return null
	if EditIO.has_override(path):  # saved in the iPad editor (web build)
		return EditIO.sound(path)
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is AudioStream:
			return r
	if not FileAccess.file_exists(path):
		return null
	match path.get_extension().to_lower():
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null

## The character steps into the battle.
static func entry() -> bool:
	return say(who(), "entry", true)

## The hero uses a move: its line, now and then.
static func move(id: String) -> bool:
	return say(who(), id, false)

## One of the character's recorded entry lines (entry, entry_2, entry_3...), at random.
static func _random_entry(w: String) -> Dictionary:
	var pool: Array = []
	var ls = cfg(w).get("lines", {})
	if ls is Dictionary:
		for k in ls:
			var l = ls[k]
			if (String(k) == "entry" or String(k).begins_with("entry_")) and l is Dictionary and String(l.get("f", "")) != "":
				pool.append(l)
	return pool.pick_random() if not pool.is_empty() else {}

static func say(w: String, key: String, always: bool) -> bool:
	if w == "":
		return false
	var l := line(w, key)
	if key == "entry":
		l = _random_entry(w)
	if String(l.get("f", "")) == "":
		return false
	var c := cfg(w)
	var now := Time.get_ticks_msec() / 1000.0
	if not always:
		if now - _last < float(c.get("cd", CD)):
			return false
		if randf() * 100.0 >= float(c.get("chance", CHANCE)):
			return false
	if Sfx.voice_player != null and Sfx.voice_player.playing:
		return false
	var st := stream(String(l["f"]))
	if st == null:
		return false
	Sfx.voice(st, float(c.get("db", 0.0)))
	_last = now
	return true
