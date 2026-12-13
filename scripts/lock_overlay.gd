extends Control
## The locked-tier cover on the Moves list, from Yahya's Gemini padlock sheet and
## GIF: two iron chains cross the row, the gold-rimmed padlock sits in the middle
## with "Reach level N" under it. Every 3 s a shine sweeps the padlock and light
## runs along the chains. With unlocking = true it plays the opening instead: the
## padlock shakes and springs open, the chains snap and fall, then all of it fades.

const CHAIN := preload("res://assets/art/ui/chain.png")
const BROKEN := preload("res://assets/art/ui/chain_broken.png")
const CLOSED := preload("res://assets/art/ui/lock_closed.png")
const OPEN := preload("res://assets/art/ui/lock_open.png")
const LINK := Rect2(20, 0, 19, 12)   # one whole link of chain.png; it repeats every 19 px
const CYCLE := 3.0
const UNLOCK_T := 1.4

var why := ""
var left := 38.0            # chains start right of the tier pennant
var unlocking := false
var font: Font
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	_t += delta
	if unlocking and _t > UNLOCK_T:
		queue_free()
		return
	queue_redraw()

func _chain(a: Vector2, b: Vector2, from: float, to: float, off: Vector2, alpha: float) -> void:
	# links from fraction `from` to `to` of the way a -> b, moved by `off`
	var d := b - a
	var ang := d.angle()
	var step := LINK.size.x
	var n := int(d.length() / step)
	draw_set_transform(a + off, ang, Vector2.ONE)
	for i in n:
		var f := (float(i) + 0.5) / float(n)
		if f < from or f > to:
			continue
		draw_texture_rect_region(CHAIN, Rect2(i * step, -LINK.size.y * 0.5, step, LINK.size.y), LINK, Color(1, 1, 1, alpha))
	# a running glint along the chain
	if not unlocking:
		var g := fposmod(_t, CYCLE) / 1.2
		if g < 1.0:
			var gx := g * d.length()
			draw_rect(Rect2(gx - 6, -2, 12, 3), Color(1, 1, 1, 0.55 * sin(g * PI)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _star(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, -r * 0.22), c + Vector2(r, 0), c + Vector2(r * 0.22, r * 0.22),
		c + Vector2(0, r), c + Vector2(-r * 0.22, r * 0.22), c + Vector2(-r, 0), c + Vector2(-r * 0.22, -r * 0.22)]), col)

func _draw() -> void:
	var s := size
	var a1 := Vector2(left, 8)
	var b1 := Vector2(s.x - 6, s.y - 8)
	var a2 := Vector2(left, s.y - 8)
	var b2 := Vector2(s.x - 6, 8)
	var ctr := Vector2(left + (s.x - left - 6) * 0.5, s.y * 0.5 - 10)
	var lsz := Vector2(CLOSED.get_size()) * 0.72
	if not unlocking:
		_chain(a1, b1, 0.0, 1.0, Vector2.ZERO, 1.0)
		_chain(a2, b2, 0.0, 1.0, Vector2.ZERO, 1.0)
		var lr := Rect2(ctr - lsz * 0.5, lsz)
		draw_texture_rect(CLOSED, lr, false)
		# the shine crosses the padlock body (lower 60%), like the GIF
		var k := (fposmod(_t, CYCLE) - 0.3) / 0.9
		if k >= 0.0 and k < 1.0:
			var body := Rect2(lr.position + Vector2(3, lr.size.y * 0.42), Vector2(lr.size.x - 6, lr.size.y * 0.52))
			var x := lerpf(body.position.x - 14.0, body.end.x, k)
			var al := sin(k * PI) * 0.5
			var y0 := body.position.y
			var y1 := body.end.y
			var band := PackedVector2Array([Vector2(maxf(x, body.position.x), y1), Vector2(minf(x + 10, body.end.x), y0), Vector2(minf(x + 18, body.end.x), y0), Vector2(clampf(x + 8, body.position.x, body.end.x), y1)])
			if band[1].x > band[0].x - 20:
				draw_colored_polygon(band, Color(1, 1, 1, al))
		var g := (fposmod(_t, CYCLE) - 1.3) / 0.5
		if g >= 0.0 and g < 1.0:
			_star(lr.position + Vector2(lr.size.x * 0.5, lr.size.y * 0.47), 9.0 * sin(g * PI), Color(1, 0.95, 0.9, sin(g * PI)))
		if why != "" and font != null:
			var tw := font.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var tp := Vector2(ctr.x - tw * 0.5, lr.end.y + 18)
			draw_rect(Rect2(tp + Vector2(-8, -16), Vector2(tw + 16, 22)), Color(0.08, 0.05, 0.02, 0.85))
			draw_string(font, tp, why, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f5c451"))
		return
	# ---- unlocking ----
	var t := _t
	var fade := clampf(1.0 - (t - 0.9) / 0.5, 0.0, 1.0)
	if t < 0.45:
		# chains whole, padlock shakes harder and harder
		_chain(a1, b1, 0.0, 1.0, Vector2.ZERO, 1.0)
		_chain(a2, b2, 0.0, 1.0, Vector2.ZERO, 1.0)
		var sh := sin(t * 70.0) * 3.0 * (t / 0.45)
		draw_texture_rect(CLOSED, Rect2(ctr - lsz * 0.5 + Vector2(sh, 0), lsz), false)
		return
	# snapped: each chain splits in the middle, halves drop and slide apart
	var u := t - 0.45
	var drop := 260.0 * u * u
	for pair in [[a1, b1], [a2, b2]]:
		var pa: Vector2 = pair[0]
		var pb: Vector2 = pair[1]
		var dir := (pb - pa).normalized()
		_chain(pa, pb, 0.0, 0.46, -dir * u * 60.0 + Vector2(0, drop), fade)
		_chain(pa, pb, 0.54, 1.0, dir * u * 60.0 + Vector2(0, drop), fade)
		var mid := (pa + pb) * 0.5 + Vector2(0, drop)
		draw_texture_rect(BROKEN, Rect2(mid - dir * (20.0 + u * 60.0) - Vector2(21, 8), Vector2(42, 16)), false, Color(1, 1, 1, fade))
	# the padlock springs open, rises and fades
	var osz := Vector2(OPEN.get_size()) * 0.72
	var pop := 1.0 + 0.18 * sin(clampf(u / 0.25, 0.0, 1.0) * PI)
	draw_texture_rect(OPEN, Rect2(ctr - osz * pop * 0.5 - Vector2(0, u * 40.0 + 4.0), osz * pop), false, Color(1, 1, 1, fade))
	if u < 0.5:
		var sp := sin(u / 0.5 * PI)
		for i in 8:
			var ang := float(i) / 8.0 * TAU
			_star(ctr + Vector2(cos(ang), sin(ang)) * (20.0 + u * 90.0), 5.0 * sp, Color(1, 0.9, 0.5, sp))
