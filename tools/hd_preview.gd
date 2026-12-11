## godot --headless --path . --script tools/hd_preview.gd -- out.png
## Side-by-side preview of the unit sprites before / after the HD pass.
extends SceneTree

func _init() -> void:
	var names := ["hero_knight_h0_w0", "hero_spears_h1_w0", "hero_shooters_h0_w0", "hero_armored_h1_w0", "hero_infantry_h0_w0", "foe_knight", "foe_armored", "foe_infantry", "foe_spears", "foe_shooters"]
	var Z := 6
	var sheet := Image.create(80 * Z * 2 + 20, 48 * Z * names.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.24, 0.36, 0.25))
	for i in names.size():
		var im: Image = (load("res://assets/sprites/%s.png" % names[i]) as Texture2D).get_image()
		im.convert(Image.FORMAT_RGBA8)
		var hd: Image = Hd.upscale(im, Hd.guess_map(im))
		var a := im.duplicate() as Image
		a.resize(80 * Z, 48 * Z, Image.INTERPOLATE_NEAREST)
		var b := hd.duplicate() as Image
		b.resize(80 * Z, 48 * Z, Image.INTERPOLATE_NEAREST)
		sheet.blend_rect(a, Rect2i(0, 0, 80 * Z, 48 * Z), Vector2i(0, i * 48 * Z))
		sheet.blend_rect(b, Rect2i(0, 0, 80 * Z, 48 * Z), Vector2i(80 * Z + 20, i * 48 * Z))
	var args := OS.get_cmdline_user_args()
	sheet.save_png(args[0] if args.size() > 0 else "/tmp/hd_preview.png")
	quit()

