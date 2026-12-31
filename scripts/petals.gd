class_name Petals
extends Control
## Dark cherry petals carried over a page by a slow wind (Battle Pass season two, after the
## moving pictures Yahya sent). Drawn shapes, no picture: they stay sharp on every screen.

var count := 16
var gust := 0.0            # 0..1: a burst of wind (the reveal)
var _p := []
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var r := RandomNumberGenerator.new()
	r.seed = 96
	for i in count:
		_p.append({"x": r.randf(), "y": r.randf(), "v": r.randf_range(0.035, 0.075), "s": r.randf_range(0.6, 1.25),
			"a": r.randf_range(0, TAU), "w": r.randf_range(0.7, 1.9), "red": r.randf() < 0.55})

func _process(dt: float) -> void:
	_t += dt
	for p in _p:
		p["x"] += p["v"] * dt * (0.8 + gust * 7.0)
		p["y"] += p["v"] * dt * (0.75 + 0.35 * sin(_t * p["w"] + p["a"]))
		p["a"] += dt * p["w"] * (0.6 + gust * 3.0)
		if p["x"] > 1.03:
			p["x"] = -0.03
		if p["y"] > 1.03:
			p["y"] = -0.03
	queue_redraw()

func _draw() -> void:
	var k := size.y / 1125.0
	for p in _p:
		var turn := 0.35 + 0.65 * absf(sin(_t * p["w"] * 0.8 + p["a"]))   # it flips over as it falls
		var at := Vector2(p["x"], p["y"]) * size
		var s: float = 13.0 * k * p["s"]
		var pts := PackedVector2Array()
		for q in [Vector2(-1.0, 0), Vector2(-0.45, -0.52), Vector2(0.35, -0.58), Vector2(0.95, -0.2), Vector2(0.72, 0.02), Vector2(0.92, 0.26), Vector2(0.3, 0.55), Vector2(-0.45, 0.42)]:
			pts.append(at + Vector2(q.x, q.y * turn).rotated(p["a"]) * s)
		var c := Color("#7d1a2c") if p["red"] else Color("#1c1016")
		draw_colored_polygon(pts, c)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3]]), c.lightened(0.28), maxf(1.0, 1.6 * k), true)
