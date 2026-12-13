extends Control
## The Upgrade / Equip plate animation, from Yahya's Gemini GIF: every 3 s two
## slanted white bands sweep across the plate, then star glints flash on the
## two ends. Drawn over the button, never takes input, hidden while disabled.

const CYCLE := 3.0      # GIF loop: 30 frames at 100 ms
const SWEEP := 1.0      # frames 4..14: the bands cross
const GLINT := 0.5      # frames 15..20: stars on the ends

var tint := Color(1.0, 0.98, 0.85)
var _t := 0.0
var _clip: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip = Control.new()
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	_clip.draw.connect(_draw_bands)
	add_child(_clip)

func _process(delta: float) -> void:
	_t += delta
	var b := get_parent() as BaseButton
	visible = b == null or (not b.disabled and not b.button_pressed)
	var par := get_parent() as Control
	if par != null and size != par.size:
		position = Vector2.ZERO
		size = par.size
		# the bands stay inside the plate's rim (6 px of 2x art)
		_clip.position = Vector2(8, 6)
		_clip.size = par.size - Vector2(16, 12)
	if visible:
		queue_redraw()
		_clip.queue_redraw()

func _k() -> float:
	return fposmod(_t, CYCLE) - 0.4

func _draw_bands() -> void:
	var k := _k() / SWEEP
	if k < 0.0 or k >= 1.0:
		return
	var sz := _clip.size
	var bw := sz.y * 0.55
	var slant := sz.y * 0.9
	var x := lerpf(-slant - bw * 2.5, sz.x + bw, k)
	var a := sin(k * PI)
	for band in [[0.0, 1.0, 0.55], [1.5, 0.45, 0.4]]:
		var x0: float = x + bw * float(band[0])
		var w: float = bw * float(band[1])
		_clip.draw_colored_polygon(PackedVector2Array([Vector2(x0, sz.y), Vector2(x0 + slant, 0), Vector2(x0 + slant + w, 0), Vector2(x0 + w, sz.y)]),
			Color(tint.r, tint.g, tint.b, float(band[2]) * a))

func _star(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, -r * 0.22), c + Vector2(r, 0), c + Vector2(r * 0.22, r * 0.22),
		c + Vector2(0, r), c + Vector2(-r * 0.22, r * 0.22), c + Vector2(-r, 0), c + Vector2(-r * 0.22, -r * 0.22)]), col)

func _draw() -> void:
	var g := (_k() - SWEEP) / GLINT
	if g < 0.0 or g >= 1.0:
		return
	var a := sin(g * PI)
	var cy := size.y * 0.5
	_star(Vector2(4, cy - 2), 13.0 * a, Color(1, 1, 0.95, a))
	_star(Vector2(size.x - 6, cy + 2), 11.0 * a, Color(1, 1, 0.95, a))
	draw_circle(Vector2(4, cy - 2), 2.0 * a, Color(1, 1, 1, a))
