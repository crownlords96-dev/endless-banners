## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x420 --script tools/rig_preview.gd -- out_dir [rig_id]
## Frames of a cut-out rig: walk, idle, attack and cheer side by side.
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var id := args[1] if args.size() > 1 else "hero_knight"
	var bg := ColorRect.new()
	bg.color = Color("#2b3a2a")
	bg.size = Vector2(960, 420)
	root.add_child(bg)
	var anims := ["walk", "idle", "attack", "cheer"]
	if args.has("speed"):
		anims = ["walk_old", "walk"]
	var rigs := []
	for i in anims.size():
		var r := Rig.new()
		r.build(id)
		var sc := 340.0 / r.height
		r.scale = Vector2(sc, sc)
		r.position = Vector2(130 + i * 230, 395)
		root.add_child(r)
		rigs.append(r)
	for f in 40:
		var t := f / 20.0
		for i in anims.size():
			var k := fmod(t, 1.0)
			if anims[i] == "walk_old":
				rigs[i].pose("walk", k, t * 9.0 / 10.5)
			else:
				rigs[i].pose(anims[i], k, t)
		for j in 2:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/rig_%02d.png" % [out, f])
	quit()
