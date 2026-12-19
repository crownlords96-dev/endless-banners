class_name RageBar
extends Control
## The commander's rage under his health frame (scripts/ultimate.gd): fills from
## blows landed and taken; when full the ultimate fires by itself. Drawn in code
## until Yahya's Gemini frame for it arrives.

var fill := 0.0
var flip := false
var font: Font

const H := 16.0

static func make(f: float, mirror: bool, w: float) -> RageBar:
	var r := RageBar.new()
	r.fill = clampf(f, 0.0, 1.0)
	r.flip = mirror
	r.custom_minimum_size = Vector2(w, H)
	return r

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")

func _process(_d: float) -> void:
	if fill >= 1.0:
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var bx := 72.0                    # lines up with the health bars of the frame
	var bw := (w - bx - 18.0) * 0.78
	var x := bx if not flip else w - bx - bw
	var y := 1.0
	var h := 8.0
	draw_rect(Rect2(x - 2, y - 2, bw + 4, h + 4), Color("#2a1606"))
	draw_rect(Rect2(x - 1, y - 1, bw + 2, h + 2), Color("#c9962e"))
	draw_rect(Rect2(x, y, bw, h), Color("#140c05"))
	var fw := roundf(bw * fill)
	if fw > 0.0:
		var fx := x if not flip else x + bw - fw
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012) if fill >= 1.0 else 0.0
		draw_rect(Rect2(fx, y, fw, h), Color("#e0a020").lerp(Color("#fff2b0"), glow * 0.6))
		draw_rect(Rect2(fx, y, fw, 3), Color("#ffe27a"))
	var tx := x + bw + 6.0 if not flip else x - 6.0 - font.get_string_size("RAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string_outline(font, Vector2(tx, y + 9), "RAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color("#2a1606"))
	draw_string(font, Vector2(tx, y + 9), "RAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffd86a"))
