extends Control
## Victory screen backdrop: slowly turning light rays from behind the crown and
## gold confetti drifting down. Drawn inside this control's rect only.

var t := 0.0
var bits: Array = []   # {p: Vector2, v: Vector2, r: float, s: float, c: Color}
var center_k := Vector2(0.5, 0.38)   # rays origin, as a fraction of the size

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for i in 26:
		bits.append(_bit(true))

func _bit(anywhere: bool) -> Dictionary:
	var cols := [Color("#ffd23f"), Color("#f2b03a"), Color("#fff1a8")]
	return {"p": Vector2(randf() * maxf(size.x, 300.0), (randf() * size.y) if anywhere else -6.0),
		"v": Vector2(randf_range(-8, 8), randf_range(18, 40)), "r": randf() * TAU,
		"s": randf_range(2.0, 4.0), "c": cols.pick_random()}

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	for b in bits:
		b["p"] += b["v"] * delta
		b["r"] += delta * 3.0
		if b["p"].y > size.y + 6:
			var nb := _bit(false)
			b.merge(nb, true)
	queue_redraw()

func _draw() -> void:
	var c := size * center_k
	var reach := minf(size.x * 0.75, c.y * 0.95)
	var n := 14
	for i in n:
		var a0 := t * 0.12 + float(i) / n * TAU
		var a1 := a0 + TAU / n * 0.45
		var pts := PackedVector2Array([c, c + Vector2.from_angle(a0) * reach, c + Vector2.from_angle(a1) * reach])
		var cols := PackedColorArray([Color(1, 0.86, 0.45, 0.42), Color(1, 0.8, 0.35, 0.0), Color(1, 0.8, 0.35, 0.0)])
		draw_polygon(pts, cols)
	# soft glow behind the crown
	for k in 6:
		draw_circle(c, size.x * (0.32 - k * 0.045), Color(1, 0.85, 0.5, 0.05))
	for b in bits:
		var s: float = b["s"]
		var w := absf(cos(b["r"])) * s + 1.0
		draw_rect(Rect2(b["p"] - Vector2(w, s * 0.6) * 0.5, Vector2(w, s * 0.6)), b["c"])
