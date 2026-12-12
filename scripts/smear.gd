## Motion smear for a rig's held weapon (classic smear frames): when the blade
## moves fast, the area it swept is filled with light that fades within a few
## hundredths of a second. Light colours spread over dark ones at the head of
## the smear and melt into the background at its tail; the blade itself flashes
## a little brighter while it moves. Reads the weapon sprite each frame, so the
## rig needs no other hook.
## When the rig's blade is on fire (Rig.set_fire), flames lick along the blade,
## the smear becomes a white-hot crescent with a crimson flame edge that lasts
## longer, and embers drift up from its path.
class_name Smear
extends Node2D

## Filled polygon drawn as a triangle fan with draw_primitive, which never
## runs Godot's triangulator: smear and trail shapes go flat or cross over
## when the blade stops, and draw_polygon then logs "triangulation failed".
static func fan(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var n := pts.size()
	if n < 3:
		return
	var one := cols.size() == 1
	for i in range(1, n - 1):
		var tri := PackedVector2Array([pts[0], pts[i], pts[i + 1]])
		if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) < 0.01:
			continue
		if one:
			ci.draw_primitive(tri, PackedColorArray([cols[0], cols[0], cols[0]]), PackedVector2Array())
		else:
			ci.draw_primitive(tri, PackedColorArray([cols[0], cols[i], cols[i + 1]]), PackedVector2Array())

const LIFE := 0.15          # seconds a swept slice stays visible
const FIRE_LIFE := 0.42
const MIN_SPEED := 2.2      # blade lengths per second before a smear shows
const CRIMSON := Color(0.86, 0.1, 0.27)
const FLAME := Color(1.0, 0.33, 0.36)
const HOT := Color(1.0, 0.86, 0.74)

var spr: Sprite2D
var base_k := 0.3           # where along the weapon the smear starts (0 grip end, 1 tip)
var tint := Color(0.86, 0.94, 1.0)
var _hist: Array = []       # [base, tip, age]
var _last_tip := Vector2.INF
var _fire := 0.0
var _arc := false           # the rig's big strike: a white-hot crescent
var _embers: Array = []     # [pos, vel, age, life, size]
var _t := 0.0
var _top: Node2D            # blade fire and embers, drawn over the hero

func setup(weapon: Sprite2D, kind: String) -> void:
	spr = weapon
	base_k = 0.62 if kind == "hammer" else (0.55 if kind == "spear" else 0.3)
	tint = Color(1.0, 0.9, 0.7) if kind == "hammer" else Color(0.86, 0.94, 1.0)
	_hist.clear()
	_embers.clear()
	_last_tip = Vector2.INF
	# the crescent sits behind the body; the fire and embers in front of it
	get_parent().move_child.call_deferred(self, 0)
	_top = Node2D.new()
	get_parent().add_child.call_deferred(_top)
	_top.draw.connect(_draw_top)

func _seg(at: float = -1.0) -> Array:
	var r := spr.region_rect.size if spr.region_enabled else spr.texture.get_size()
	var t := spr.get_transform()
	var b0 := base_k if at < 0.0 else at
	var base := t * (spr.offset + Vector2(r.x * 0.5, r.y * b0))
	var tip := t * (spr.offset + Vector2(r.x * 0.5, r.y * 0.98))
	return [base, tip]

## Add the new blade position, filling the gap since the last one with slices
## turned about the hand, so a fast swing draws a round crescent, not chords.
func _add_arc(base: Vector2, tip: Vector2) -> void:
	if _hist.is_empty():
		_hist.append([base, tip, 0.0])
		return
	var last: Array = _hist[-1]
	var lb: Vector2 = last[0]
	var lt: Vector2 = last[1]
	var hand := spr.position
	var a0 := (lt - hand).angle()
	var a1 := (tip - hand).angle()
	var da := wrapf(a1 - a0, -PI, PI)
	var steps := clampi(int(absf(da) / 0.12), 1, 24)
	var r0b := (lb - hand).length()
	var r1b := (base - hand).length()
	var r0t := (lt - hand).length()
	var r1t := (tip - hand).length()
	var b0 := (lb - hand).angle()
	var db := wrapf((base - hand).angle() - b0, -PI, PI)
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var pb := hand + Vector2.from_angle(b0 + db * u) * lerpf(r0b, r1b, u)
		var pt := hand + Vector2.from_angle(a0 + da * u) * lerpf(r0t, r1t, u)
		# older slices are a little older: spread the age across the gap
		_hist.append([pb, pt, (1.0 - u) * 0.016])

func _rig_fire() -> float:
	var rig := get_parent()
	var f = rig.get("fire")
	var ms = rig.get("fire_ms")
	if f == null or ms == null:
		return 0.0
	if Time.get_ticks_msec() - int(ms) > 150:
		return 0.0
	return float(f)

func _process(delta: float) -> void:
	if spr == null or spr.texture == null or not is_visible_in_tree():
		return
	_t += delta
	_fire = _rig_fire()
	var arc = get_parent().get("fire_arc")
	_arc = arc != null and bool(arc) and _fire > 0.0
	var life := lerpf(LIFE, FIRE_LIFE, _fire)
	for h in _hist:
		h[2] += delta
	while not _hist.is_empty() and float(_hist[0][2]) > life:
		_hist.pop_front()
	for e in _embers:
		e[2] += delta
		e[0] += e[1] * delta
		e[1] = e[1] * (1.0 - 1.5 * delta) + Vector2(0.0, -60.0) * delta
	while not _embers.is_empty() and float(_embers[0][2]) > float(_embers[0][3]):
		_embers.pop_front()
	# a move that draws its own trail (the spear whirl sets Rig._wk >= 0)
	var wk = get_parent().get("_wk")
	var ck = get_parent().get("_ck")   # Sunbolt Sweep draws its own gold trail
	var quiet = get_parent().get("_quiet")
	if (wk != null and float(wk) >= 0.0) or (ck != null and float(ck) >= 0.0) or (quiet != null and bool(quiet)):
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
		if jump > blade * 1.5 and _fire <= 0.0:
			_hist.clear()     # a cut or a reset, not a swing
		else:
			speed = jump / blade / delta
	if speed > MIN_SPEED:
		_add_arc(s[0], s[1])
		if _fire > 0.0 and _last_tip != Vector2.INF:
			# embers thrown off along the arc
			for j in 3:
				var p: Vector2 = _last_tip.lerp(tip, randf())
				var out: Vector2 = (tip - s[0]).normalized()
				_embers.append([p + out * randf_range(0.0, 14.0), out * randf_range(20.0, 70.0) + Vector2(randf_range(-20, 20), randf_range(-50, -10)), 0.0, randf_range(0.35, 0.8), randf_range(2.0, 4.5)])
	elif _fire > 0.3 and randf() < 0.5 * _fire:
		# a burning blade sheds a spark now and then
		var s2 := _seg(0.35)
		var p2: Vector2 = s2[0].lerp(s2[1], randf())
		_embers.append([p2, Vector2(randf_range(-12, 12), randf_range(-60, -25)), 0.0, randf_range(0.3, 0.6), randf_range(1.5, 3.0)])
	_last_tip = tip
	# the complementary flash: the blade glows while it is fast
	var glow := clampf((speed - MIN_SPEED) / 6.0, 0.0, 1.0)
	if _top != null:
		_top.queue_redraw()
	spr.self_modulate = Color(1.0 + 0.45 * glow, 1.0 + 0.45 * glow, 1.0 + 0.5 * glow).lerp(Color(1.25, 0.95, 0.95), _fire * 0.5)
	queue_redraw()

func _draw() -> void:
	var life := lerpf(LIFE, FIRE_LIFE, _fire)
	var n := _hist.size()
	if n >= 2:
		for i in range(n - 1):
			var a: Array = _hist[i]
			var b: Array = _hist[i + 1]
			var f := 1.0 - float(a[2]) / life
			if f <= 0.0:
				continue
			var c_tip := Color(tint.r, tint.g, tint.b, 0.92 * f)
			var c_base := Color(tint.r * 0.8, tint.g * 0.85, tint.b, 0.3 * f)
			if _fire > 0.0 and _arc:
				c_tip = Color(0.93, 0.91, 0.88, f)
				c_base = Color(0.93, 0.91, 0.88, 0.55 * f)
			elif _fire > 0.0:
				c_tip = Color(FLAME.r, FLAME.g, FLAME.b, 0.8 * f)
				c_base = Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.0)
			fan(self, PackedVector2Array([a[0], a[1], b[1], b[0]]),
				PackedColorArray([c_base, c_tip, c_tip, c_base]))
		if _fire > 0.0:
			# a ragged crimson flame edge outside the crescent
			for i in range(n - 1):
				var a2: Array = _hist[i]
				var b2: Array = _hist[i + 1]
				var f2 := 1.0 - float(a2[2]) / life
				if f2 <= 0.0:
					continue
				var out: Vector2 = (a2[1] - a2[0]).normalized()
				var h := (14.0 + 20.0 * absf(sin(_t * 23.0 + i * 1.7))) * f2
				var m: Vector2 = (a2[1] + b2[1]) * 0.5 + out * h
				fan(self, PackedVector2Array([a2[1], m, b2[1]]), PackedColorArray([Color(FLAME.r, FLAME.g, FLAME.b, 0.85 * f2)]))
				fan(self, PackedVector2Array([a2[1], (a2[1] + m) * 0.5 + out * 3.0, b2[1]]), PackedColorArray([Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.9 * f2)]))
		var pts := PackedVector2Array()
		for h2 in _hist:
			pts.append(h2[1])
		draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5, true)

func _draw_top() -> void:
	if _fire > 0.0:
		_draw_blade_fire()
	for e in _embers:
		var ef := 1.0 - float(e[2]) / float(e[3])
		var c := FLAME.lerp(CRIMSON, 1.0 - ef)
		c.a = ef
		var sz := float(e[4])
		_top.draw_rect(Rect2(e[0] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)

## Tongues of fire along the blade, rising (screen up) whatever its angle:
## crimson outside, rose-red inside, a hot core on the edge.
func _draw_blade_fire() -> void:
	var s := _seg(0.3)
	var a: Vector2 = s[0]
	var b: Vector2 = s[1]
	var tongues := 9
	var cols := [CRIMSON, FLAME, HOT]
	var hks := [1.0, 0.62, 0.3]
	for layer in 3:
		var col: Color = cols[layer]
		for i in tongues:
			var u := (float(i) + 0.5) / tongues
			var mid := a.lerp(b, u)
			var half := 9.0 - 2.5 * layer
			var flick := 0.72 + 0.28 * sin(_t * 15.0 + i * 2.3 + layer * 0.7)
			var h := (34.0 + 14.0 * sin(i * 1.9)) * flick * float(hks[layer]) * _fire * (0.55 + 0.45 * u)
			var sway := sin(_t * 8.0 + i * 1.3) * 4.0
			var poly := PackedVector2Array([
				mid + Vector2(-half, 3.0),
				mid + Vector2(-half * 0.55 + sway * 0.4, -h * 0.5),
				mid + Vector2(sway, -h),
				mid + Vector2(half * 0.45 + sway * 0.6, -h * 0.45),
				mid + Vector2(half, 3.0),
			])
			var c := col
			c.a = (0.92 if layer < 2 else 0.8) * _fire
			fan(_top, poly, PackedColorArray([c]))
	var hc := HOT
	hc.a = 0.7 * _fire
	_top.draw_line(a, b, hc, 3.0, true)
