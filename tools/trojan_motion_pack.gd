extends SceneTree
## Packs what tools/trojan_motion.py wrote: godot --headless --path . --script tools/trojan_motion_pack.gd -- DIR

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/motion.json"))
	var r := Resource.new()
	r.set_meta("bones", PackedStringArray(j["bones"]))
	r.set_meta("clips", j["clips"])
	r.set_meta("data", FileAccess.get_file_as_bytes(dir + "/motion.bin"))
	print("saved ", ResourceSaver.save(r, "res://assets/3d/trojan/motion.res", ResourceSaver.FLAG_COMPRESS))
	quit()
