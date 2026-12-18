extends SceneTree
## Preview a civ's living lobby background with its commander on the podium:
## 4 pictures 0.75 s apart at the game's 960x540.
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/lobby_bg_preview.gd -- <civ> <rig id> <out prefix> [pictures] [frames between]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var civ := args[0] if args.size() > 0 else "ottomans"
	var who := args[1] if args.size() > 1 else "foe_saladin"
	var out := args[2] if args.size() > 2 else "/tmp/lobby"
	var count := int(args[3]) if args.size() > 3 else 4
	var gap := int(args[4]) if args.size() > 4 else 45
	var root_c := Control.new()
	root_c.size = Vector2(960, 540)
	root.add_child(root_c)
	var bg := LobbyBg.new()
	bg.civ = civ
	bg.size = Vector2(960, 540)
	root_c.add_child(bg)
	var st = load("res://scripts/lobby_stage.gd").new()
	st.rig_id = who
	st.bg = bg
	var pp := "res://assets/art/civs/platform_%s.png" % civ
	if ResourceLoader.exists(pp):
		st.platform = load(pp)
		st.plat_top = float(LobbyBgCfg.of(civ).get("plat_top", 0.2))
	st.position = Vector2(960 * 0.3, 58)
	st.size = Vector2(960 * 0.36, 540 - 64)
	root_c.add_child(st)
	for i in count:
		for k in gap:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [out, i])
	quit()
