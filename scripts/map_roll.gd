class_name MapRoll
extends Control
## The rolled map of season four, drawn: a parchment that has come so far off its roll, with a
## river, hills, towns and the envoy's road in ink. Fully open it shows the dagger at its end.

const PAPER := Color("#e6cf9c")
const EDGE := Color("#b08a4e")
const INK := Color("#4a2f1c")
const SEAL := Color("#a8242f")

var open := 0.1      # 0..1 of its length
var dagger := false
var blade: Texture2D

static func put(on: Node, r: Rect2, how_far: float, with_dagger: bool) -> MapRoll:
	var m := MapRoll.new()
	m.position = r.position
	m.size = r.size
	m.open = how_far
	m.dagger = with_dagger
	m.blade = load("res://assets/art/pass/map_dagger.png")
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(m)
	return m

func _line(pts: PackedVector2Array, far: float, w: float) -> void:
	var out := PackedVector2Array()
	for p in pts:
		if p.x > far:
			break
		out.append(p)
	if out.size() > 1:
		draw_polyline(out, Color(INK, 0.85), w, true)

func _draw() -> void:
	var h := size.y
	var rod := h * 0.17
	var full := size.x - rod * 2.0
	var far := rod + full * clampf(open, 0.05, 1.0)
	var top := h * 0.10
	var low := h * 0.90
	draw_rect(Rect2(rod * 0.5 + 4, top + 7, far - rod * 0.5, low - top), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(rod * 0.5, top, far - rod * 0.5, low - top), PAPER)
	draw_rect(Rect2(rod * 0.5, top, far - rod * 0.5, 4), EDGE)
	draw_rect(Rect2(rod * 0.5, low - 4, far - rod * 0.5, 4), EDGE)
	# the river Yi
	for off in [0.0, h * 0.06]:
		var river := PackedVector2Array()
		for i in 90:
			var x := rod + full * i / 89.0
			river.append(Vector2(x, h * 0.62 + off + sin(i * 0.17) * h * 0.09 + sin(i * 0.41) * h * 0.02))
		_line(river, far - 2, 2.0)
	# hills, towns and the road, dashed
	for i in 8:
		var x := rod + full * (0.05 + i * 0.105)
		if i % 3 == 2:
			if x + h * 0.14 < far:
				draw_rect(Rect2(x, h * 0.24, h * 0.13, h * 0.13), INK, false, 2.0)
				_line(PackedVector2Array([Vector2(x - 3, h * 0.24), Vector2(x + h * 0.065, h * 0.15), Vector2(x + h * 0.13 + 3, h * 0.24)]), far, 2.0)
		else:
			_line(PackedVector2Array([Vector2(x, h * 0.38), Vector2(x + h * 0.10, h * 0.19), Vector2(x + h * 0.19, h * 0.38)]), far, 2.0)
			_line(PackedVector2Array([Vector2(x + h * 0.12, h * 0.38), Vector2(x + h * 0.20, h * 0.26), Vector2(x + h * 0.28, h * 0.38)]), far, 2.0)
	for i in 26:
		var x := rod + full * 0.80 * i / 26.0
		if x + 8 < far:
			draw_line(Vector2(x, h * 0.50 + sin(i * 0.6) * h * 0.03), Vector2(x + 8, h * 0.50 + sin(i * 0.6 + 0.3) * h * 0.03), SEAL, 2.5, true)
	if dagger and blade != null:
		var w := full * 0.44
		var b := w * blade.get_height() / blade.get_width()
		draw_texture_rect(blade, Rect2(far - w - h * 0.06, h * 0.5 - b * 0.5 + 4, w, b), false, Color(0, 0, 0, 0.35))
		draw_texture_rect(blade, Rect2(far - w - h * 0.06, h * 0.5 - b * 0.5, w, b), false)
	# the shade where the paper leaves the roll, the roll (thinner as it empties) and the two rods
	var thick := rod * (2.3 - 1.2 * open)
	for i in 6:
		draw_rect(Rect2(far - 16 + i * 3.0, top, 3, low - top), Color(0.25, 0.14, 0.06, 0.05 * i))
	for i in 12:
		var k := i / 11.0
		draw_rect(Rect2(far + thick * k, top - 3, thick / 11.0 + 1, low - top + 6), EDGE.lerp(PAPER.lightened(0.25), sin(k * PI)).darkened(0.25 * k))
	for x in [rod * 0.5, far + thick * 0.5]:
		for y in [0.0, h - h * 0.11]:
			draw_rect(Rect2(x - rod * 0.32, y, rod * 0.64, h * 0.11), Color("#5a2c1a"))
			draw_rect(Rect2(x - rod * 0.32, y, rod * 0.25, h * 0.11), Color("#8a4a2c"))
	draw_rect(Rect2(0, top - 3, rod, low - top + 6), Color("#6e3a22"))
	draw_rect(Rect2(rod * 0.18, top - 3, rod * 0.28, low - top + 6), Color("#a8643c"))
