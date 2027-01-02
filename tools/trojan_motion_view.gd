extends Node
## Stills of the many movements, one row each: godot --path . tools/trojan_motion_view.tscn -- who=saladin out=DIR [clips=a,b]

func _ready() -> void:
	var o := {"who": "saladin", "out": "/tmp", "clips": ""}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			o[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var vp := SubViewport.new()
	vp.size = Vector2i(1800, 230)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.55, 0.6, 0.66)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.1
	cam.position = Vector3(0, 1.3, 20)
	vp.add_child(cam)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	(fl.mesh as PlaneMesh).size = Vector2(60, 8)
	fl.position.z = -2
	vp.add_child(fl)
	var ring := Node3D.new()
	vp.add_child(ring)
	var who: Array[Fighter3D] = []
	for i in 9:
		var f := Fighter3D.new(o["who"], ring, Vector3(-10.8 + i * 2.7, 0, 0), 1.0)
		who.append(f)
	var t0 := Time.get_ticks_usec()
	var n := 0
	var names := TrojanMotion.all() if o["clips"] == "" else Array(String(o["clips"]).split(","))
	for nm: String in names:
		TrojanMotion.of(who[0], nm)
	print("fitted ", names.size(), " in ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	for nm: String in names:
		for i in 9:
			var f := who[i]
			var s := TrojanMotion.of(f, nm) if TrojanMotion.all().has(nm) else f.slot(nm)
			f.anim.play(s, 0.0)
			f.anim.seek(f.anim.get_animation(s).length * i / 8.999, true)
			f.anim.pause()
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%02d_%s.png" % [o["out"], n, nm])
		n += 1
	get_tree().quit()
