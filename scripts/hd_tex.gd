extends Texture2D
## Free pixel (Yahya, Dec 18): a full-resolution picture that keeps the size
## of its small game picture, so every place that measures pictures in game
## pixels (Backdrops layer fits, life fx coordinates, the Backgrounds editor)
## keeps working, while the screen shows the full detail.
##   var t := HdTex.make(small, big)
## get_image() of the small picture: read it through `lo` (meta "lo" too).

var real: Texture2D
var lo: Texture2D

static func make(small: Texture2D, big: Texture2D) -> Texture2D:
	var t = load("res://scripts/hd_tex.gd").new()
	t.real = big
	t.lo = small
	t.set_meta("lo", small)
	return t

func _get_width() -> int:
	return lo.get_width()

func _get_height() -> int:
	return lo.get_height()

func _has_alpha() -> bool:
	return lo.has_alpha()

func _is_pixel_opaque(x: int, y: int) -> bool:
	return true

func _draw(ci: RID, pos: Vector2, mod: Color, tr: bool) -> void:
	_draw_rect(ci, Rect2(pos, Vector2(lo.get_width(), lo.get_height())), false, mod, tr)

func _draw_rect(ci: RID, rect: Rect2, tile: bool, mod: Color, tr: bool) -> void:
	RenderingServer.canvas_item_add_texture_rect(ci, rect, real.get_rid(), tile, mod, tr)

func _draw_rect_region(ci: RID, rect: Rect2, src: Rect2, mod: Color, tr: bool, clip: bool) -> void:
	var k := real.get_width() / float(lo.get_width())
	RenderingServer.canvas_item_add_texture_rect_region(ci, rect, real.get_rid(), Rect2(src.position * k, src.size * k), mod, tr, clip)
