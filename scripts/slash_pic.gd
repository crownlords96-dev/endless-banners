extends Control
## The Weapons page: a weapon effect as a smooth sweeping cut in its own colours, with a few
## bits of light flying off it. big = over the podium: it sweeps, fades and comes again.

var pal: Array = []
var hit := Color.WHITE
var big := false
var t := 0.0

func setup(fx_id: String) -> void:
	pal = Treasury.fx_pal(fx_id)
	hit = Treasury.fx_hit(fx_id)
	t = randf() * 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if is_visible_in_tree():
		t += dt
		queue_redraw()

## A crescent from angle a to b: thin at both ends, thickest near its leading end.
func _moon(c: Vector2, r: float, a: float, b: float, w: float, col: Color) -> void:
	if b - a < 0.05:
		return
	var out := PackedVector2Array()
	var inn := PackedVector2Array()
	for i in 25:
		var k := i / 24.0
		var d := Vector2.from_angle(lerpf(a, b, k))
		out.append(c + d * r)
		inn.append(c + d * (r - w * pow(k, 0.8) * sqrt(maxf(0.0, 1.0 - pow(k, 6.0)))))
	inn.reverse()
	# without its two needle ends, which are one point each
	draw_colored_polygon(out + inn.slice(1, 24), col)

func _draw() -> void:
	if pal.is_empty():
		return
	var s := minf(size.x, size.y)
	var c := size * 0.5 + Vector2(-0.04, 0.24) * s
	var r := s * 0.5
	var a := -2.75
	var full := 2.75
	var k := 1.0          # how far the cut has come
	var fade := 0.92 + 0.08 * sin(t * 3.0)
	if big:
		var u := fmod(t, 1.8) / 1.8
		k = smoothstep(0.0, 0.28, u)
		fade = 1.0 - smoothstep(0.35, 0.85, u)
	if fade <= 0.01:
		return
	var b := a + full * k
	# wide and dark outside, thin and bright at the edge
	var cols := [pal[3], pal[2], pal[1], pal[0]]
	for i in 4:
		var col: Color = cols[i]
		col.a = [0.35, 0.6, 0.85, 1.0][i] * fade
		_moon(c, r * (1.0 - 0.012 * i), a + 0.16 * i * k, b, s * [0.34, 0.24, 0.14, 0.055][i], col)
	for i in 7:
		var p := fmod(t * 0.55 + i * 0.37, 1.0)
		var d := Vector2.from_angle(a + full * k * fmod(i * 0.618, 1.0))
		var at := c + d * r * (0.86 + 0.24 * p)
		var h := s * 0.022 * (1.0 - p)
		var hc := hit
		hc.a = fade * (1.0 - p)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -h * 1.6), at + Vector2(h, 0), at + Vector2(0, h * 1.6), at + Vector2(-h, 0)]) if h > 0.3 else PackedVector2Array([at, at + Vector2(0.4, 0), at + Vector2(0, 0.4)]), hc)
