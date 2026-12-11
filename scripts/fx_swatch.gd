extends Control
## Crown Treasury: a looping preview of a weapon effect. A weapon picture swings
## through an arc and leaves the effect's trail behind its tip, with sparks in the
## effect's hit colour, drawn in square pixels like the battle effects (vfx.gd).

var pal: Array = []
var hit := Color.WHITE
var weapon: Texture2D  # unused for now: the trail alone reads better at card size
var t := 0.0
var px := 3.0
var _pts: Array = []    # [pos, time]
var _sparks: Array = [] # {p, v, l}
var _last := 0.0

func setup(fx_id: String, wtex: Texture2D = null) -> void:
	pal = Treasury.fx_pal(fx_id)
	hit = Treasury.fx_hit(fx_id)
	weapon = wtex
	t = randf() * 2.0  # each card swings at its own moment
	_pts.clear()
	_sparks.clear()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# real time, so game slow-mo / test speed-ups don't change the preview
	var now := Time.get_ticks_msec() / 1000.0
	delta = clampf(now - _last, 0.0, 0.1) if _last > 0.0 else 0.016
	_last = now
	t += delta
	var c := size * Vector2(0.5, 0.72)
	var r := minf(size.x * 0.44, size.y * 0.62)
	# the tip swings back and forth like a blade, fast in the middle, slow at the ends
	var k := (sin(t * 3.4) + 1.0) * 0.5
	var a := lerpf(-2.9, -0.25, k)
	var tip := c + Vector2(cos(a), sin(a)) * r
	_pts.append([tip, t])
	while not _pts.is_empty() and t - float(_pts[0][1]) > 0.32:
		_pts.pop_front()
	var turn := absf(cos(t * 3.4)) < 0.08
	if turn and _sparks.size() < 12:
		for i in 5:
			var d := Vector2.from_angle(randf() * TAU)
			_sparks.append({"p": tip, "v": d * randf_range(20.0, 60.0), "l": randf_range(0.25, 0.5)})
	for s in _sparks:
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["v"] = (s["v"] as Vector2) * 0.92 + Vector2(0, 50.0) * delta
		s["l"] = float(s["l"]) - delta
	_sparks = _sparks.filter(func(s): return float(s["l"]) > 0.0)
	px = maxf(2.0, roundf(size.y / 34.0))
	queue_redraw()

func _sq(p: Vector2, col: Color, n := 1.0) -> void:
	var s := px * n
	draw_rect(Rect2((p / px).floor() * px - Vector2(s, s) * 0.5 + Vector2(px, px) * 0.5, Vector2(s, s)), col)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.09, 0.55))
	if pal.size() < 5:
		return
	var c := size * Vector2(0.5, 0.72)
	# trail: newest points widest and brightest
	for i in range(1, _pts.size()):
		var a: Vector2 = _pts[i - 1][0]
		var b: Vector2 = _pts[i][0]
		var age := clampf((t - float(_pts[i][1])) / 0.32, 0.0, 1.0)
		var w := int(round(6.0 * (1.0 - age)))
		var nrm := (c - b).normalized()
		var steps := maxi(1, int((b - a).length() / px))
		for j in w + 1:
			var col: Color
			if j == 0:
				col = pal[0]
			elif j == 1:
				col = pal[1]
			else:
				col = (pal[2] as Color).lerp(pal[3], (j - 2) / maxf(1.0, w - 2.0))
			col.a = (1.0 - age) * (1.0 if j < w else 0.6)
			for st in steps + 1:
				_sq(a.lerp(b, st / float(steps)) + nrm * j * px, col)
		if i % 4 == 0 and age < 0.5:
			_sq(b - nrm * px * 2.0, Color(pal[4], 1.0 - age), 1.0)
	for s in _sparks:
		_sq(s["p"], Color(hit, clampf(float(s["l"]) * 2.0, 0.0, 1.0)))
	# the glowing weapon tip
	if not _pts.is_empty():
		var tp: Vector2 = _pts[-1][0]
		_sq(tp, Color(pal[2], 0.5), 3.0)
		_sq(tp, pal[1], 2.0)
		_sq(tp, pal[0], 1.0)
