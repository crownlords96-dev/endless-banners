## Motion smear for a rig's held weapon (classic smear frames): when the blade
## moves fast, the area it swept is filled with light that fades within a few
## hundredths of a second. Light colours spread over dark ones at the head of
## the smear and melt into the background at its tail; the blade itself flashes
## a little brighter while it moves. Reads the weapon sprite each frame, so the
## rig needs no other hook.
class_name Smear
extends Node2D

const LIFE := 0.15          # seconds a swept slice stays visible
const MIN_SPEED := 2.2      # blade lengths per second before a smear shows

var spr: Sprite2D
var size := Vector2.ONE     # weapon picture size (texture pixels)
var base_k := 0.3           # where along the weapon the smear starts (0 grip end, 1 tip)
var tint := Color(0.86, 0.94, 1.0)
var _hist: Array = []       # [base, tip, age]
var _last_tip := Vector2.INF

func setup(weapon: Sprite2D, kind: String) -> void:
	spr = weapon
	base_k = 0.62 if kind == "hammer" else (0.55 if kind == "spear" else 0.3)
	tint = Color(1.0, 0.9, 0.7) if kind == "hammer" else Color(0.86, 0.94, 1.0)
	_hist.clear()
	_last_tip = Vector2.INF

func _seg() -> Array:
	var r := spr.region_rect.size if spr.region_enabled else spr.texture.get_size()
	var t := spr.get_transform()
	var base := t * (spr.offset + Vector2(r.x * 0.5, r.y * base_k))
	var tip := t * (spr.offset + Vector2(r.x * 0.5, r.y * 0.98))
	return [base, tip]

func _process(delta: float) -> void:
	if spr == null or spr.texture == null or not is_visible_in_tree():
		return
	for h in _hist:
		h[2] += delta
	while not _hist.is_empty() and float(_hist[0][2]) > LIFE:
		_hist.pop_front()
	# a move that draws its own trail (the spear whirl sets Rig._wk >= 0)
	var wk = get_parent().get("_wk")
	if wk != null and float(wk) >= 0.0:
		_hist.clear()
		_last_tip = Vector2.INF
		spr.self_modulate = Color.WHITE
		queue_redraw()
		return
	var s := _seg()
	var tip: Vector2 = s[1]
	var blade := maxf(1.0, (s[1] - s[0]).length() / (1.0 - base_k))
	var speed := 0.0
	if _last_tip != Vector2.INF and delta > 0.0:
		var jump := tip.distance_to(_last_tip)
		if jump > blade * 1.5:
			_hist.clear()     # a cut or a reset, not a swing
		else:
			speed = jump / blade / delta
	_last_tip = tip
	if speed > MIN_SPEED:
		_hist.append([s[0], s[1], 0.0])
	# the complementary flash: the blade glows while it is fast
	var glow := clampf((speed - MIN_SPEED) / 6.0, 0.0, 1.0)
	spr.self_modulate = Color(1.0 + 0.45 * glow, 1.0 + 0.45 * glow, 1.0 + 0.5 * glow)
	queue_redraw()

func _draw() -> void:
	var n := _hist.size()
	if n < 2:
		return
	for i in range(n - 1):
		var a: Array = _hist[i]
		var b: Array = _hist[i + 1]
		var f := 1.0 - float(a[2]) / LIFE
		if f <= 0.0:
			continue
		# light at the tip edge, thinning towards the hilt
		var c_tip := Color(tint.r, tint.g, tint.b, 0.92 * f)
		var c_base := Color(tint.r * 0.8, tint.g * 0.85, tint.b, 0.3 * f)
		draw_polygon(PackedVector2Array([a[0], a[1], b[1], b[0]]),
			PackedColorArray([c_base, c_tip, c_tip, c_base]))
	# a crisp bright rim along the path of the point
	var pts := PackedVector2Array()
	for h in _hist:
		pts.append(h[1])
	draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5, true)
