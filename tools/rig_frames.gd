extends SceneTree
## Dev: contact sheets of every animation of one rig, frame by frame, to check
## that the parts stay joined (no gaps, no double knees). One PNG per move in
## user://rig_frames/<id>/ and an overview <id>_all.png.
##   xvfb-run godot --path . --rendering-driver opengl3 -s tools/rig_frames.gd -- <rig id> [wound 0-3]

const ANIMS := ["idle", "walk", "attack", "hit", "parry", "stagger", "shoved", "knock", "die", "jump", "slide", "cheer"]
const MOVES := ["thrust", "rise", "slam", "cast", "spin", "win_knight", "win_shooters", "throw", "pickup", "bash", "pull"]
const CELL := Vector2i(190, 250)
const COLS := 8
const SCALE := 0.75

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args.size() > 0 else "foe_antarah_ibn_shaddad"
	var wound := int(args[1]) if args.size() > 1 else 0
	var dir := "user://rig_frames/%s" % id
	DirAccess.make_dir_recursive_absolute(dir)
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL.x * COLS, CELL.y * 4)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#3c3c46")
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var rigs := []
	for i in COLS * 4:
		var r = load("res://scripts/rig.gd").new()
		vp.add_child(r)
		r.build(id)
		if wound > 0:
			r.set_wound(wound)
		# rigs cut from bigger sheets are drawn smaller, as the game sizes them by height
		r.scale = Vector2.ONE * SCALE * minf(1.0, 280.0 / maxf(r.height, 1.0))
		r.position = Vector2((i % COLS) * CELL.x + CELL.x * 0.5, (i / COLS) * CELL.y + CELL.y - 18)
		rigs.append(r)
	await process_frame
	var all := []
	for a in ANIMS + MOVES:
		var n: int = mini(COLS * 4, maxi(8, Rig.frames_of(a)))
		var step := 1
		while n / step > COLS * 4:
			step += 1
		for i in rigs.size():
			var r = rigs[i]
			r.visible = i < n
			if i >= n:
				continue
			var ph := float(i) / float(n - 1 if Rig.anim_secs(a) > 0 and not a in ["walk", "idle", "cheer"] and not a.begins_with("win_") else n)
			var kt := Rig.time_for(a, ph)
			if a in MOVES:
				r.move_pose(a, kt[0], kt[1])
			else:
				r.pose(a, kt[0], kt[1])
			r.queue_redraw()
		for f in 3:
			await process_frame
		var img := vp.get_texture().get_image()
		var rows := int(ceil(float(n) / COLS))
		img = img.get_region(Rect2i(0, 0, CELL.x * COLS, CELL.y * rows))
		img.save_png("%s/%s.png" % [dir, a])
		all.append([a, img])
		print("FRAMES ", a, " ", n)
	quit()
