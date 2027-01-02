extends SceneTree
## Pictures of the shields on their owners, before and after: xvfb-run godot --path . --rendering-driver opengl3 --script
## tools/trojan_shield_shots.gd -- out.png clip,clip id,id : a row for every commander and move: as it was, front, side, back

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	root.size = Vector2i(320, 320)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#c9a77a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 36
	world.add_child(cam)
	var rows := []
	for id in a[2].split(","):
		for c in a[1].split(","):
			rows.append([id, c])
	var out := Image.create(1280, 320 * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		var f := Fighter3D.new(rows[r][0], world, Vector3.ZERO, 0.0)
		await process_frame
		var c: String = rows[r][1].get_slice("@", 0)
		if c.begins_with("t/"):
			TrojanMotion.of(f, c.trim_prefix("t/"))
		var at := float(rows[r][1].get_slice("@", 1)) if "@" in rows[r][1] else 0.5
		var fix: TrojanShield = null
		for k in 4:
			if k == 1:
				fix = TrojanShield.put(f.holder)
			cam.position = [Vector3(1.0, 1.7, 4.0), Vector3(1.0, 1.7, 4.0), Vector3(4.0, 1.6, 0.8), Vector3(1.6, 1.7, -3.8)][k]
			cam.look_at(Vector3(0, 1.1, 0))
			f.anim.stop(true)
			f.anim.play(c)
			f.anim.speed_scale = 0.0
			f.anim.seek(f.anim.get_animation(c).length * at, true)
			for q in 14:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			out.blit_rect(im, Rect2i(0, 0, 320, 320), Vector2i(320 * k, 320 * r))
		f.holder.queue_free()
		await process_frame
	out.save_jpg(a[0], 0.85)
	quit()
