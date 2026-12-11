extends SceneTree
## Contact sheet of the move effects (scripts/vfx.gd), water and storm, at four moments.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x720 -s tools/move_fx_preview.gd
## Frames go to user://move_fx/<kind>_<pal>_<i>.png

const KINDS := ["crescent", "rise", "fan", "vortex", "thrust", "wave", "beam", "skybolt"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var root2 := Node2D.new()
	root.add_child(root2)
	var bg := ColorRect.new()
	bg.color = Color("#7a5a3a")
	bg.size = Vector2(960, 720)
	root2.add_child(bg)
	var body := ColorRect.new()
	body.color = Color("#3a2f2a")
	body.size = Vector2(42, 72)
	body.position = Vector2(300 - 21, 360 - 60)
	root2.add_child(body)
	var foe := ColorRect.new()
	foe.color = Color("#5a2f2a")
	foe.size = Vector2(42, 72)
	foe.position = Vector2(560 - 21, 360 - 60)
	root2.add_child(foe)
	var vfx: Node2D = load("res://scripts/vfx.gd").new()
	root2.add_child(vfx)
	vfx.set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://move_fx"))
	var sc := 3.0
	for kind in KINDS:
		for pal in ["water", "storm"]:
			for i in 4:
				var k := [0.12, 0.3, 0.55, 0.8][i] as float
				vfx.fx.clear()
				var at := Vector2(300, 360 - 20 * sc)
				var opts := {"pal": pal, "dir": 1.0, "to": Vector2((560 - 300) / sc, 0), "len": 26.0}
				if kind == "vortex":
					at = Vector2(300, 360 + 10)
				if kind == "wave":
					at = Vector2(300, 360 + 10)
				if kind == "skybolt":
					at = Vector2(560, 360 + 10)
				vfx.spawn(kind, at, sc, opts)
				if kind == "fan":
					for n in 3:
						vfx.spawn(kind, at, sc, {"pal": pal, "dir": 1.0, "n": n + 1, "len": 26.0})
				var life: float = vfx._life(vfx.fx[0])
				for f in vfx.fx:
					f["t0"] = vfx.t - life * k
				vfx.queue_redraw()
				await process_frame
				await process_frame
				var img := root.get_texture().get_image()
				img.save_png("user://move_fx/%s_%s_%d.png" % [kind, pal, i])
	quit()
