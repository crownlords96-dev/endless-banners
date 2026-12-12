extends Control
## Victory rewards come out of a chest (Yahya, Dec 13): the chest pops in,
## shakes harder and harder with light leaking from the seam, bursts open
## with a flash and turning rays, then each reward flies out of it in an arc
## to its slot, which pops in and counts up. A tap skips to the end.
## Drawn pixel art (no image), so the lid can open.

## Each target: {icon: Control, lbl: Label, txt: String, n: int, tex: Texture2D}
var targets: Array = []
var t := 0.0
var done := false
var coins: Array = []      # {p, v, r} burst sparks
var flying: Array = []     # index of target in flight, by target
var landed := {}

const POP := 0.3           # pop in
const SHAKE := 1.05        # shaking until this
const FLY0 := 1.25         # first reward leaves the chest
const GAP := 0.32          # between rewards
const FLY := 0.5           # flight time
const PX := 4.0            # chest pixel size (scaled by the control's height)

const OUT := Color("#1a1024")
const WOOD := Color("#6b3f8f")
const WOOD_D := Color("#4e2a6e")
const WOOD_L := Color("#8a58b0")
const GOLD := Color("#f2c14e")
const GOLD_D := Color("#b8862b")
const GOLD_L := Color("#fff1a8")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for g in targets:
		(g["icon"] as Control).modulate.a = 0.0
		(g["lbl"] as Control).modulate.a = 0.0
	if done:
		_finish()

func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		if not done:
			_finish()

func _end_t() -> float:
	return FLY0 + GAP * maxf(0.0, targets.size() - 1) + FLY + 0.1

func _finish() -> void:
	done = true
	t = maxf(t, _end_t())
	for i in targets.size():
		_land(i, true)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var was := t
	t += delta
	if was < SHAKE and t >= SHAKE:
		_burst()
	for i in targets.size():
		var t0 := FLY0 + GAP * i
		if t >= t0 + FLY and not landed.has(i):
			_land(i, false)
	for c in coins:
		c["p"] += c["v"] * delta
		c["v"].y += 520.0 * delta
		c["r"] += delta * 8.0
	coins = coins.filter(func(c): return c["p"].y < size.y + 200.0)
	if t > _end_t():
		done = true
	queue_redraw()

func _s() -> float:
	return clampf(size.y / 34.0, 2.0, PX)

func _mouth() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.92 - 14.0 * _s())

func _burst() -> void:
	if get_node_or_null("/root/Sfx") != null:
		get_node("/root/Sfx").play("loot")
	var m := _mouth()
	for i in 22:
		var a := -PI * 0.5 + randf_range(-1.1, 1.1)
		coins.append({"p": m, "v": Vector2(cos(a), sin(a)) * randf_range(160.0, 320.0), "r": randf() * TAU})

func _land(i: int, quiet: bool) -> void:
	if landed.has(i):
		return
	landed[i] = true
	var g: Dictionary = targets[i]
	var ic: Control = g["icon"]
	var lb: Label = g["lbl"]
	ic.modulate.a = 1.0
	lb.modulate.a = 1.0
	if quiet:
		lb.text = String(g["txt"])
		return
	if get_node_or_null("/root/Sfx") != null:
		get_node("/root/Sfx").play("coin")
	ic.pivot_offset = ic.size * 0.5
	ic.scale = Vector2(1.35, 1.35)
	var tw := ic.create_tween()
	tw.tween_property(ic, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# the number counts up
	var n := int(g.get("n", 0))
	if n > 0:
		var txt := String(g["txt"])
		var ct := lb.create_tween()
		ct.tween_method(func(v: float): lb.text = txt.replace(str(n), str(int(v))), 0.0, float(n), 0.45)

func _draw() -> void:
	var s := _s()
	var base := Vector2(size.x * 0.5, size.y * 0.92)
	var open := smoothstep(SHAKE, SHAKE + 0.18, t)
	# rays and glow behind once open
	if open > 0.0:
		var c := _mouth()
		var reach := size.y * 1.4
		for i in 12:
			var a0 := t * 0.5 + float(i) / 12.0 * TAU
			var a1 := a0 + TAU / 12.0 * 0.45
			draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * reach, c + Vector2.from_angle(a1) * reach]),
				PackedColorArray([Color(1, 0.88, 0.5, 0.45 * open), Color(1, 0.8, 0.35, 0.0), Color(1, 0.8, 0.35, 0.0)]))
		for k in 5:
			draw_circle(c, s * (20.0 - k * 3.5), Color(1, 0.9, 0.55, 0.08 * open))
	# pop in, then shake harder and harder
	var pop := clampf(t / POP, 0.0, 1.0)
	var sc := 1.0 + sin(pop * PI) * 0.18 if pop < 1.0 else 1.0
	sc *= lerpf(0.2, 1.0, smoothstep(0.0, 0.6, pop))
	var shk := smoothstep(POP, SHAKE, t) * (1.0 - open)
	var dx := sin(t * 46.0) * 2.4 * shk * s
	var rot := sin(t * 38.0) * 0.07 * shk
	if open > 0.0 and t < SHAKE + 0.25:
		sc *= 1.0 + 0.12 * sin(clampf((t - SHAKE) / 0.25, 0.0, 1.0) * PI)
	draw_set_transform(base + Vector2(dx, 0.0), rot, Vector2(sc, sc))
	_chest(s, open, shk)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# flash on the burst
	if t >= SHAKE and t < SHAKE + 0.2:
		var f := 1.0 - (t - SHAKE) / 0.2
		draw_circle(_mouth(), s * (10.0 + 30.0 * (1.0 - f)), Color(1, 1, 0.9, 0.7 * f))
	for cn in coins:
		var w := absf(cos(cn["r"])) * 2.0 * s + s
		draw_rect(Rect2(cn["p"] - Vector2(w, 2.0 * s) * 0.5, Vector2(w, 2.0 * s)), GOLD if int(cn["r"] * 3.0) % 2 == 0 else GOLD_L)
	# rewards in flight: out of the mouth, up in an arc, down onto the slot
	var inv := get_global_transform().affine_inverse()
	for i in targets.size():
		var t0 := FLY0 + GAP * i
		if t < t0 or landed.has(i):
			continue
		var q := clampf((t - t0) / FLY, 0.0, 1.0)
		var g: Dictionary = targets[i]
		var ic: Control = g["icon"]
		var a := _mouth()
		var b: Vector2 = inv * (ic.get_global_rect().get_center())
		var top := Vector2((a.x + b.x) * 0.5, minf(a.y, b.y) - size.y * 0.9)
		var u := 1.0 - q
		var p := a * u * u + top * 2.0 * u * q + b * q * q
		var isz := ic.size * lerpf(0.35, 1.0, q)
		draw_texture_rect(g["tex"], Rect2(p - isz * 0.5, isz), false)
		# a sparkle trail
		for k in 3:
			var qk := maxf(0.0, q - 0.06 * (k + 1))
			var uk := 1.0 - qk
			var pk := a * uk * uk + top * 2.0 * uk * qk + b * qk * qk
			draw_circle(pk, s * (1.6 - k * 0.4), Color(1, 0.92, 0.6, 0.7 - k * 0.2))

## The chest, origin at its bottom centre, one cell = s px. open 0..1 swings
## the lid back (it shortens, then shows its dark underside above).
func _chest(s: float, open: float, leak: float) -> void:
	var R := func(x: float, y: float, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(x * s, y * s, w * s, h * s), c)
	# shadow
	draw_rect(Rect2(-14.0 * s, -0.5 * s, 28.0 * s, 1.5 * s), Color(0, 0, 0, 0.3))
	# body
	R.call(-15, -14, 30, 14, OUT)
	R.call(-14, -13, 28, 12, WOOD)
	R.call(-14, -9, 28, 1, WOOD_D)
	R.call(-14, -5, 28, 1, WOOD_D)
	R.call(-14, -13, 28, 1, WOOD_L)
	R.call(-14, -2, 28, 1, GOLD_D)
	R.call(-14, -1, 28, 1, GOLD)
	for bx in [-12, 9]:
		R.call(bx, -13, 3, 12, GOLD)
		R.call(bx + 2, -13, 1, 12, GOLD_D)
		R.call(bx, -13, 1, 12, GOLD_L)
	# the inside, glowing once open
	if open > 0.0:
		R.call(-14, -15, 28, 2, OUT)
		R.call(-13, -15, 26, 2, Color(0.12, 0.05, 0.16).lerp(Color("#ffe08a"), 0.7 * open))
	# lid: closed it stands 10 cells over the body; it swings back and
	# shortens, then its underside shows above the back edge
	var lh := 10.0 * (1.0 - 1.6 * open)
	if lh > 0.0:
		var y0 := -14.0 - lh
		R.call(-15, y0, 30, lh + 1.0, OUT)
		R.call(-14, y0 + 1.0, 28, lh - 0.5, WOOD)
		if lh > 4.0:
			R.call(-13, y0 + 1.0, 26, 1, WOOD_L)
			R.call(-15, y0, 1, 1, Color(0, 0, 0, 0))
		R.call(-14, -15, 28, 1, GOLD)
		for bx2 in [-12, 9]:
			R.call(bx2, y0 + 1.0, 3, lh - 0.5, GOLD)
			R.call(bx2, y0 + 1.0, 1, lh - 0.5, GOLD_L)
		# light leaking from the seam while it shakes
		if leak > 0.05:
			draw_rect(Rect2(-13.0 * s, -14.6 * s, 26.0 * s, 0.6 * s), Color(1, 0.95, 0.7, leak))
			for k in 4:
				var lx := -10.0 + k * 6.5 + sin(t * 9.0 + k) * 1.5
				draw_line(Vector2(lx * s, -14.5 * s), Vector2((lx + sin(t * 5.0 + k) * 2.0) * s, (-14.5 - 6.0 * leak) * s), Color(1, 0.92, 0.6, 0.6 * leak), s * 0.7)
	else:
		# the lid thrown back: its dark inside, wider at the far edge
		var uh := minf(8.0, -lh)
		var y1 := -15.0 * s
		var y2 := (-15.0 - uh) * s
		draw_colored_polygon(PackedVector2Array([Vector2(-15.5 * s, y1), Vector2(15.5 * s, y1), Vector2(17.5 * s, y2 - s), Vector2(-17.5 * s, y2 - s)]), OUT)
		draw_colored_polygon(PackedVector2Array([Vector2(-14.0 * s, y1), Vector2(14.0 * s, y1), Vector2(16.0 * s, y2), Vector2(-16.0 * s, y2)]), Color("#2c1840"))
		draw_colored_polygon(PackedVector2Array([Vector2(-16.0 * s, y2), Vector2(16.0 * s, y2), Vector2(16.4 * s, y2 + s), Vector2(-16.4 * s, y2 + s)]), GOLD)
		# a column of light from the open chest, and sparkles rising in it
		draw_polygon(PackedVector2Array([Vector2(-13.0 * s, -14.0 * s), Vector2(13.0 * s, -14.0 * s), Vector2(9.0 * s, -46.0 * s), Vector2(-9.0 * s, -46.0 * s)]),
			PackedColorArray([Color(1, 0.93, 0.6, 0.65 * open), Color(1, 0.93, 0.6, 0.65 * open), Color(1, 0.9, 0.5, 0.0), Color(1, 0.9, 0.5, 0.0)]))
		for k in 7:
			var ph := fposmod(t * 0.6 + k * 0.143, 1.0)
			var sx := (-10.0 + k * 3.3 + sin(t * 3.0 + k) * 1.2) * s
			draw_rect(Rect2(sx, (-15.0 - 30.0 * ph) * s, s, s), Color(1, 1, 0.85, (1.0 - ph) * open))
		R.call(-13, -15, 26, 2, GOLD_L.lerp(Color.WHITE, 0.3))
	# lock plate (stays on the body)
	R.call(-3, -14, 6, 6, OUT)
	R.call(-2, -13, 4, 4, GOLD)
	R.call(-2, -13, 4, 1, GOLD_L)
	R.call(-0.5, -12, 1, 2, OUT)
