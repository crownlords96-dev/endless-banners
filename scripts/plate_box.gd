class_name PlateBox
extends StyleBox
## A painted button plate at any size: both ends keep their shape and only the plain
## middle stretches. (StyleBoxTexture keeps its ends at the picture's own pixels, so it
## needs a small blurry picture; this one scales the ends with the height.)

const CAP := 0.93   # one end's width, as a share of the plate's height

var tex: Texture2D
var tint := Color.WHITE

static func make(t: Texture2D, col := Color.WHITE, side := 16.0) -> PlateBox:
	var p := PlateBox.new()
	p.tex = t
	p.tint = col
	p.content_margin_left = side
	p.content_margin_right = side
	p.content_margin_top = 4
	p.content_margin_bottom = 4
	return p

func _draw(ci: RID, r: Rect2) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	var sc := ts.y * CAP
	var c := minf(r.size.y * CAP, r.size.x * 0.5)
	var t := tex.get_rid()
	var y := r.position.y
	var h := r.size.y
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position.x + c, y, r.size.x - c * 2.0, h), t, Rect2(sc, 0, ts.x - sc * 2.0, ts.y), tint)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position.x, y, c, h), t, Rect2(0, 0, sc, ts.y), tint)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.end.x - c, y, c, h), t, Rect2(ts.x - sc, 0, sc, ts.y), tint)
