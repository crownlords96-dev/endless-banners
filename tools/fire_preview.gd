## Preview strip of Fire (scripts/fire.gd): 12 frames of a torch, a bonfire
## and a hit. Run: xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/fire_preview.gd -- out.png
extends SceneTree

class Strip extends Node2D:
	var k := 0
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1200, 300), Color("#1e1a20"))
		for i in 12:
			var t := i / 12.0
			var x := 50.0 + i * 95.0
			Fire.flame(self, Vector2(x, 70), 3.0, 3.0, t, 1)
			Fire.flame(self, Vector2(x, 180), 6.0, 2.0, t, 2, 8.0, 5)
			Fire.flame(self, Vector2(x, 280), 5.0, 2.0, t, 3, 0.0, 4)
			Fire.sparks(self, Vector2(x, 260), 2.0, t, 5)

var strip: Strip
var n := 0

func _initialize() -> void:
	root.size = Vector2i(1200, 300)
	root.content_scale_size = Vector2i(1200, 300)
	strip = Strip.new()
	root.add_child(strip)

func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		var img := root.get_texture().get_image()
		var args := OS.get_cmdline_user_args()
		img.save_png(args[0] if args.size() > 0 else "/tmp/fire.png")
		return true
	return false
