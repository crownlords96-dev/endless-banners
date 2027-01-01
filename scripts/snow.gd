class_name Snow
extends Petals
## Snow over the pages of Battle Pass season three: small six-sided flakes, near ones larger
## and faster. The wind works as it does for the petals.

func _process(dt: float) -> void:
	_t += dt
	for p in _p:
		var s: float = p["s"]
		p["y"] += p["v"] * dt * (0.5 + s * 0.9) * (1.0 + gust * 2.0)
		p["x"] += (0.012 * sin(_t * p["w"] * 0.7 + p["a"]) + 0.012 * s) * dt * (1.0 + gust * 16.0)
		if p["y"] > 1.02:
			p["y"] = -0.02
		if p["x"] > 1.02:
			p["x"] = -0.02
	queue_redraw()

func _draw() -> void:
	var k := size.y / 1125.0
	for p in _p:
		var r: float = (2.0 + 4.6 * (p["s"] - 0.6)) * k * 1.25
		var at := Vector2(p["x"], p["y"]) * size
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(at + Vector2.from_angle(p["a"] + _t * 0.3 + i * TAU / 6.0) * r)
		draw_colored_polygon(pts, Color(0.93, 0.97, 1.0, 0.42 + 0.42 * (p["s"] - 0.6) / 0.65))
