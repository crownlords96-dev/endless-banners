extends SceneTree
## Writes tools/website_3d.json: for each commander of the website his 3D file and the place of his
## weapon and shield in his hands, read from the commander the game itself builds.
## Run:  godot --headless --path . -s tools/website_3d_hands.gd   then  python3 tools/website_3d.py

func _flat(t: Transform3D) -> Array:
	var b := t.basis
	var out := []
	for v in [b.x.x, b.x.y, b.x.z, 0, b.y.x, b.y.y, b.y.z, 0, b.z.x, b.z.y, b.z.z, 0, t.origin.x, t.origin.y, t.origin.z, 1]:
		out.append(snappedf(v, 0.000001))
	return out

func _initialize() -> void:
	await process_frame
	var STRING = load("res://scripts/b3d/bow_string3d.gd")
	var C = load("res://scripts/b3d/char3d.gd")
	var all := {}
	for civ in JSON.parse_string(FileAccess.get_file_as_string("res://website/civs.json")):
		for m in civ["c"]:
			var who: String = C.for_commander("foe_" + m["id"])
			if who == "":
				who = C.for_commander(m["id"])
			var d: Dictionary = C.def(who if who != "" else m["id"])
			if not d.has("builtin"):
				continue
			var h = C.build(d["id"])
			root.add_child(h)
			await process_frame
			await process_frame
			var items := []
			for ba in (h.get_meta("skel") as Skeleton3D).get_children():
				if not ba is BoneAttachment3D:
					continue
				var at: Dictionary = d.get("attach", {}).get(String(ba.name).trim_prefix("Attach_"), {})
				for mi in ba.find_children("*", "MeshInstance3D", true, false):
					var own: bool = mi.get_script() == STRING
					if mi.get_parent().get_script() == STRING or mi.get_parent().get_parent().get_script() == STRING:
						continue   # the arrow on the string
					var t := Transform3D()
					var n: Node = mi
					while n != ba:
						if n is Node3D:
							t = n.transform * t
						n = n.get_parent()
					var e := {"bone": ba.bone_name, "m": _flat(t)}
					if own:
						e["string"] = [at["string"]["a"], at["string"]["b"]]
					else:
						e["file"] = String(at["file"]).get_file()
					items.append(e)
			all[m["id"]] = {"body": String(d["builtin"]).get_file(), "style": d["style"], "items": items}
			h.queue_free()
	var f := FileAccess.open("res://tools/website_3d.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(all, "\t"))
	f.close()
	print("wrote ", all.size())
	quit()
