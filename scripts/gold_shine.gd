extends Control
## Living gold on the gold plate button (from Yahya's Gemini animation): every
## few seconds a slanted shine sweeps across, a star glints at its end, and gold
## sparkles keep rising round the plate. Drawn over the button, never takes input.

const CYCLE := 3.2      # seconds between shines
const SWEEP := 0.9      # how long one shine takes to cross
const SPARKS := 16

var _t := 0.0
var _clip: Control
var _seed := randf() * 10.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# the shine stays inside the plate's rim
	_clip = Control.new()
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clip.offset_left = 5
	_clip.offset_right = -5
	_clip.offset_top = 4
	_clip.offset_bottom = -4
	_clip.draw.connect(_draw_shine)
	add_child(_clip)

func _process(delta: float) -> void:
	_t += delta
	var b := get_parent() as BaseButton
	visible = b == null or not b.disabled
	# follow the button's size by hand (anchors alone left this at 0 x 0)
	var par := get_parent() as Control
	if par != null and size != par.size:
		position = Vector2.ZERO
		size = par.size
		_clip.position = Vector2(5, 4)
		_clip.size = par.size - Vector2(10, 8)
	if visible:
		queue_redraw()
		_clip.queue_redraw()

func _phase() -> float:
	return fposmod(_t + _seed, CYCLE) / SWEEP   # 0..1 while sweeping

func _draw_shine() -> void:
	var k := _phase()
	if k >= 1.0:
		return
	var sz := _clip.size
	var bw := sz.x * 0.16
	var x := lerpf(-bw - sz.y, sz.x + bw, k)
	var slant := sz.y * 0.7
	var a := sin(k * PI)
	var band := PackedVector2Array([Vector2(x, sz.y), Vector2(x + slant, 0), Vector2(x + slant + bw, 0), Vector2(x + bw, sz.y)])
	_clip.draw_colored_polygon(band, Color(1.0, 0.98, 0.82, 0.6 * a))
	var thin := PackedVector2Array([Vector2(x + bw * 1.4, sz.y), Vector2(x + slant + bw * 1.4, 0), Vector2(x + slant + bw * 1.7, 0), Vector2(x + bw * 1.7, sz.y)])
	_clip.draw_colored_polygon(thin, Color(1.0, 1.0, 0.92, 0.45 * a))

func _star(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.18, -r * 0.18), c + Vector2(r, 0), c + Vector2(r * 0.18, r * 0.18),
		c + Vector2(0, r), c + Vector2(-r * 0.18, r * 0.18), c + Vector2(-r, 0), c + Vector2(-r * 0.18, -r * 0.18)]), col)

func _draw() -> void:
	var sz := size
	# star glint where the shine leaves the top edge
	var k := _phase()
	if k > 0.55 and k < 1.25:
		var g := clampf(1.0 - absf(k - 0.85) / 0.3, 0.0, 1.0)
		var c := Vector2(sz.x * lerpf(0.55, 0.95, (k - 0.55) / 0.7), 6.0)
		_star(c, 9.0 * g, Color(1, 1, 0.92, g))
		draw_circle(c, 2.0 * g, Color(1, 1, 1, g))
	# gold sparkles rising round the plate
	for i in SPARKS:
		var life := 1.6 + 0.5 * float(i % 3)
		var p := fposmod(_t * (0.8 + 0.07 * float(i % 4)) + float(i) * 0.37 + _seed, life) / life
		var hx := fposmod(float(i) * 0.618 + _seed * 0.1, 1.0)
		var side := i % 2 == 0
		var x0 := sz.x * hx
		var y0 := sz.y + 2.0 if side else sz.y * 0.5
		if not side:
			x0 = -3.0 if i % 4 == 1 else sz.x + 3.0
		var pos := Vector2(x0 + sin(p * 6.0 + float(i)) * 3.0, y0 - p * (sz.y * 0.9 + 14.0))
		var al := sin(p * PI)
		var col := Color(1.0, 0.86, 0.35, al) if i % 3 else Color(1.0, 0.97, 0.75, al)
		if i % 5 == 0:
			_star(pos, 5.0 * al, col)
		else:
			var s := 3.0
			draw_rect(Rect2(pos - Vector2(s, s) * 0.5, Vector2(s, s)), col)
