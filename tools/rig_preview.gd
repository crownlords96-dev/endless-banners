## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x420 --script tools/rig_preview.gd -- out_dir [rig_id|all] [anim] [speed]
## Frames of cut-out rigs. One rig: walk, idle, attack and cheer side by side.
## "a,b,c": those rigs doing one animation.
## "swords": the infantry with each Armory sword.
## "all": every rig in RigData doing one animation (default walk).
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var id := args[1] if args.size() > 1 else "hero_knight"
	var vs := root.get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color("#2b3a2a")
	bg.size = vs
	root.add_child(bg)
	var ids := []
	var anims := []
	var blades := []
	if id == "swords":
		# hero_infantry holding each Armory sword
		var an2 := args[2] if args.size() > 2 else "idle"
		var i := 0
		while ResourceLoader.exists("res://assets/art/swords/sword_%02d.png" % (i + 1)):
			ids.append("hero_infantry")
			anims.append(an2)
			blades.append("res://assets/art/swords/sword_%02d.png" % (i + 1))
			i += 1
	elif id.contains(","):
		# a list of rig ids, all doing one animation
		var an3 := args[2] if args.size() > 2 else "walk"
		for r in id.split(",", false):
			ids.append(r)
			anims.append(an3)
	elif id == "all":
		var an := args[2] if args.size() > 2 else "walk"
		for r in RigData.RIGS.keys():
			ids.append(r)
			anims.append(an)
	elif args.has("speed"):
		ids = [id, id]
		anims = ["walk_old", "walk"]
	else:
		ids = [id, id, id, id]
		anims = ["walk", "idle", "attack", "cheer"]
	var cols := mini(ids.size(), 7)
	var rows := int(ceil(ids.size() / float(cols)))
	var cw := vs.x / cols
	var ch := vs.y / rows
	var rigs := []
	if OS.get_environment("WIND") != "":
		Rig.wind = float(OS.get_environment("WIND"))
	for i in ids.size():
		var r := Rig.new()
		r.dyn_dt = 0.05
		r.build(ids[i])
		if i < blades.size():
			r.set_weapon(load(blades[i]))
		var sc := ch * 0.8 / r.height
		r.scale = Vector2(sc, sc)
		r.position = Vector2(cw * (i % cols) + cw * 0.4, ch * (i / cols) + ch * 0.95)
		root.add_child(r)
		rigs.append(r)
	for f in 40:
		var t := f / 20.0
		for i in rigs.size():
			var k := fmod(t, 1.0)
			if anims[i] in ["die", "knock", "parry", "slide"]:
				k = minf(1.0, t / 1.8)
			if String(anims[i]).begins_with("m_"):
				rigs[i].move_pose(String(anims[i]).substr(2), k, t)
			elif anims[i] == "walk_old":
				rigs[i].pose("walk", k, t * 9.0 / 10.5)
			else:
				rigs[i].pose(anims[i], k, t)
		for j in 2:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/rig_%02d.png" % [out, f])
	quit()
