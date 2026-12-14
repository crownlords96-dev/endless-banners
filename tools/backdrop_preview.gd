## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 400x600 --script tools/backdrop_preview.gd -- out_dir [id] [frames]
## Frames of a living battle backdrop alone (Backdrops.draw_world), at the
## phone's game size (200 x 300 game pixels, 2x), the camera slowly panning.
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var only := args[1] if args.size() > 1 else ""
	var frames := int(args[2]) if args.size() > 2 else 1
	var vw := float(args[3]) if args.size() > 3 else 201.0   # view width in game pixels
	for b in Backdrops.LIST:
		if only != "" and only != "all" and b["id"] != only:
			continue
		var n := Node2D.new()
		n.scale = Vector2(2, 2)
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var st := {"t": 0.0}
		n.draw.connect(func() -> void:
			var sc := (200.0 + sin(st["t"] * 0.4) * 60.0) if vw < 300.0 else vw
			n.position.x = -sc * 2.0
			Backdrops.draw_world(n, b, vw, 301.0, 186.0, st["t"], sc))
		root.add_child(n)
		for f in frames:
			for i in 4:
				st["t"] += 1.0 / 15.0
				n.queue_redraw()
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [out, b["id"], f])
		n.queue_free()
		await process_frame
	quit()
