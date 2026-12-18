## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 405x720 --script tools/title_preview.gd -- out_dir [frames]
## Frames of the living title screen alone (no menu), to check the motion.
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var frames := int(args[1]) if args.size() > 1 else 60
	var ts: Control = load("res://scripts/title_scene.gd").new()
	ts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ts)
	for i in 30:
		await process_frame
	for f in frames:
		for i in 4:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/title_%03d.png" % [out, f])
	quit()
