class_name PlateBox
extends StyleBox
## A painted button plate at any size: both ends keep their shape and only the plain
## middle stretches. (StyleBoxTexture keeps its ends at the picture's own pixels, so it
## needs a small blurry picture; this one scales the ends with the height.)

const CAP := 0.93   # one end's width, as a share of the plate's height

var cap_l := CAP
var cap_r := CAP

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
	var sl := ts.y * cap_l
	var sr := ts.y * cap_r
	var fit := minf(1.0, r.size.x / maxf(1.0, r.size.y * (cap_l + cap_r)))
	var cl := r.size.y * cap_l * fit
	var cr := r.size.y * cap_r * fit
	var t := tex.get_rid()
	var y := r.position.y
	var h := r.size.y
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position.x + cl, y, r.size.x - cl - cr, h), t, Rect2(sl, 0, ts.x - sl - sr, ts.y), tint)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position.x, y, cl, h), t, Rect2(0, 0, sl, ts.y), tint)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.end.x - cr, y, cr, h), t, Rect2(ts.x - sr, 0, sr, ts.y), tint)
