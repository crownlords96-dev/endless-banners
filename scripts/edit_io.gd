## Where the editors save, so the Rig Editor also works in the web build (Yahya's
## iPad, Dec 18 2026). On a computer every save writes the res:// file as before.
## In the browser res:// is read-only, so a save goes to user://web_edits/<path>
## instead, the game reads that copy in place of its own, and "Send to Claude"
## (scripts/web_tools.gd) uploads the changed files to GitHub as a pull request.
class_name EditIO
extends RefCounted

const DIR := "user://web_edits/"
const LIST := "user://web_edits/_list.json"

## rel path ("scripts/rig_tweaks.gd") -> {"sent": bool, "pr": int, "t": unix time}
static var _list = null
static var _tweaks = null


static func web() -> bool:
	return OS.has_feature("web")


static func rel(path: String) -> String:
	return path.trim_prefix("res://")


static func override_path(path: String) -> String:
	return DIR + rel(path)


## a copy saved in the browser for this res:// file
static func has_override(path: String) -> bool:
	return web() and FileAccess.file_exists(override_path(path))


static func list() -> Dictionary:
	if _list == null:
		_list = {}
		if FileAccess.file_exists(LIST):
			var d = JSON.parse_string(FileAccess.get_file_as_string(LIST))
			if d is Dictionary:
				_list = d
	return _list


static func _save_list() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list()))


## files changed in the browser and not sent yet
static func unsent() -> Array:
	var out := []
	for k in list():
		if not bool(list()[k].get("sent", false)):
			out.append(k)
	out.sort()
	return out


## open a res:// file for writing: the file itself on a computer, its browser
## copy on the web (which is then waiting to be sent)
static func open_write(path: String) -> FileAccess:
	if not web():
		return FileAccess.open(path, FileAccess.WRITE)
	var p := override_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		list()[rel(path)] = {"sent": false, "t": int(Time.get_unix_time_from_system())}
		_save_list()
	return f


static func save_text(path: String, txt: String) -> bool:
	var f := open_write(path)
	if f == null:
		return false
	f.store_string(txt)
	f.close()
	return true


static func save_bytes(path: String, b: PackedByteArray) -> bool:
	var f := open_write(path)
	if f == null:
		return false
	f.store_buffer(b)
	f.close()
	return true


## the bytes to upload for a changed file
static func read_bytes(r: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(DIR + r)


## an *_edits.gd script: the browser copy when there is one, else the game's
static func load_script(path: String) -> Script:
	if has_override(path):
		var src := FileAccess.get_file_as_string(override_path(path))
		var lines := src.split("\n")
		for i in lines.size():
			# a second script may not take the same global class name
			if lines[i].begins_with("class_name "):
				lines[i] = ""
		var s := GDScript.new()
		s.source_code = "\n".join(lines)
		if s.reload() == OK:
			return s
		push_warning("EditIO: could not read the browser copy of " + path)
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Script


## RigTweaks.T, or the copy saved by the Rig Editor in the browser
static func tweaks() -> Dictionary:
	if _tweaks == null:
		_tweaks = RigTweaks.T
		if has_override("res://scripts/rig_tweaks.gd"):
			var s := load_script("res://scripts/rig_tweaks.gd")
			if s != null:
				_tweaks = s.get_script_constant_map().get("T", RigTweaks.T)
	return _tweaks


static func set_tweaks(t: Dictionary) -> void:
	_tweaks = t


## after a send: these files went up in pull request pr
static func mark_sent(files: Array, pr: int) -> void:
	for r in files:
		if list().has(r):
			list()[r]["sent"] = true
			list()[r]["pr"] = pr
	_save_list()


## drop browser copies (all, or only those sent in the given pull requests)
static func forget(files: Array) -> void:
	for r in files:
		DirAccess.remove_absolute(DIR + String(r))
		list().erase(r)
	_save_list()
	_tweaks = null


# ---------------------------------------------------------------- files (web)

## a res:// path as a file path to read: the browser copy when there is one
static func fs(path: String) -> String:
	if web():
		return ProjectSettings.globalize_path(override_path(path)) if has_override(path) else path
	return ProjectSettings.globalize_path(path)


## a res:// path as a file path to write: in the browser, its copy (then waiting to be sent)
static func fs_w(path: String) -> String:
	if not web():
		return ProjectSettings.globalize_path(path)
	var p := override_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	list()[rel(path)] = {"sent": false, "t": int(Time.get_unix_time_from_system())}
	_save_list()
	return ProjectSettings.globalize_path(p)


## a res:// file is there (the browser copy, or the game's own picture)
static func exists(path: String) -> bool:
	if web():
		return has_override(path) or ResourceLoader.exists(path) or FileAccess.file_exists(path)
	return FileAccess.file_exists(ProjectSettings.globalize_path(path))


## a picture file (res:// or a picked file): the browser copy, the file, or the
## game's imported texture (the web build has no source pictures)
static func image(path: String) -> Image:
	if has_override(path):
		return Image.load_from_file(ProjectSettings.globalize_path(override_path(path)))
	if web() and path.begins_with("res://"):
		var t = load(path) if ResourceLoader.exists(path) else null
		return (t as Texture2D).get_image() if t is Texture2D else null
	return Image.load_from_file(ProjectSettings.globalize_path(path))


## the browser copy of a picture as a texture (null when there is none)
static func tex(path: String) -> Texture2D:
	if not has_override(path):
		return null
	var im := Image.load_from_file(ProjectSettings.globalize_path(override_path(path)))
	return ImageTexture.create_from_image(im) if im != null else null


## the browser copy of a sound (null when there is none)
static func sound(path: String) -> AudioStream:
	if not has_override(path):
		return null
	var p := ProjectSettings.globalize_path(override_path(path))
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(p)
		"ogg": return AudioStreamOggVorbis.load_from_file(p)
		"wav": return AudioStreamWAV.load_from_file(p)
	return null


## FileDialog on a computer; in the browser a stand-in with the same fields that
## opens the iPad's own picker (Photos / Files) and hands back a local copy
static func file_dialog():
	if web():
		return load("res://scripts/web_pick.gd").new()
	return FileDialog.new()


## a step that needs Python (new character, replace part ...): run it on a
## computer; in the browser it is written down with its files for Claude to run
static func queue_tool(script: String, args: Array) -> String:
	var stamp := "%d" % int(Time.get_unix_time_from_system())
	var dir := "res://tools/web_requests/" + stamp
	var out := []
	for a in args:
		var s := String(a)
		if (s.begins_with("/") or s.begins_with("user://")) and FileAccess.file_exists(s):
			var dst := dir + "/" + s.get_file()
			save_bytes(dst, FileAccess.get_file_as_bytes(s))
			out.append(rel(dst))
		else:
			out.append(s)
	save_text(dir + "/request.json", JSON.stringify({"tool": script, "args": out}, "\t"))
	return stamp
