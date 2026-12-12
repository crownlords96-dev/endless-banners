## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 810x640 --script tools/village_preview.gd -- out_dir
## Screenshots of the village alone (no UI): the whole map, and close-ups of
## the Blacksmith, the Merchant and the waterfall, to check the art.
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var hub: Node2D = load("res://scripts/hub.gd").new()
	root.add_child(hub)
	hub.active = false
	var shots := [
		["village_smith", Vector2(8.6, 11.2), 3.0],
		["village_shop", Vector2(22.4, 10.2), 3.0],
		["village_falls", Vector2(15.5, 7.5), 3.0],
		["village_gate", Vector2(15.0, 19.5), 2.5],
		# y-sorting checks: hero behind the willow, behind / in front of the gate arch, behind a lantern
		["sort_willow", Vector2(12.4, 5.9), 4.0],
		["sort_gate_behind", Vector2(14.6, 21.4), 4.0],
		["sort_gate_front", Vector2(14.6, 23.2), 4.0],
		["sort_lantern", Vector2(9.7, 12.9), 4.0],
	]
	for s in shots:
		hub.hero = s[1]
		for i in 40:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
	# motion strip: wind in the trees, water, petals, and dust behind the hero
	if args.has("anim"):
		var data := root.get_node_or_null("/root/Data")
		if data != null and data.get("S") != null and args.has("knight"):
			data.S["cls"] = "knight"
			data.S["look"] = {}
		hub.hero = Vector2(19.5, 8.5)
		hub.active = true
		hub.path = [Vector2(11.5, 8.5)]
		for i in 20:
			await process_frame
		hub.hero = Vector2(19.5, 8.5)
		hub.path = [Vector2(11.5, 8.5)]
		for f in 48:
			for i in 3:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/anim_%02d.png" % [out, f])
			if f % 8 == 0: print("anim ", f, " hero ", hub.hero, " moving ", hub.moving, " dust ", hub.dust.size(), " petals ", hub.petals.size())
		hub.active = false
	# the 8-frame wing cycle, big
	hub.queue_free()
	var sheet := Node2D.new()
	sheet.draw.connect(func() -> void:
		sheet.draw_rect(Rect2(0, 0, 810, 640), Color("#231f2c"))
		for c in 3:
			for f in 8:
				Birds.draw_bird(sheet, Vector2(55 + f * 90, 110 + c * 170), f, 1.0, Birds.COLS[c], 5.0))
	var cam := Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	sheet.add_child(cam)
	root.add_child(sheet)
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/birds.png" % out)
	quit()
