## Pixel-art fire (technique from Yahya's fire tutorial sheet, our own code).
##
##  * Fire is about flow: it is drawn as WAVES. Each wave starts bright, at
##    the bottom, and rises; a new wave starts every 2 or 3 frames, so the
##    animation loops by itself.
##  * A wave fades into a pointy top as it climbs, and its colours go from
##    white-yellow (bottom) to orange, red and dark red (top).
##  * The flame is fastest in the middle of its climb (smoothstep).
##  * A base is redrawn every frame with the same shape but "failing a little"
##    (a pixel wider or narrower) so it keeps its volume and wobbles.
##  * Embers detach from the base, flicker and drift slightly; sparks fly.
## Everything is drawn in rows (one rect per pixel row per layer), snapped to
## the pixel grid, and stepped at 12 frames per second like hand-drawn frames.
class_name Fire

const FPS := 12.0
const C_CORE := [Color("#fffbe0"), Color("#ffe27a"), Color("#ffb43a")]
const C_MID := [Color("#ffc44a"), Color("#ff8a2a"), Color("#e8591c")]
const C_OUT := [Color("#ff7a26"), Color("#d8401f"), Color("#7a1c1c")]

## Colour along a wave's life (a 0..1): bright when young, dark when old.
static func _ramp(pal: Array, a: float) -> Color:
	if a < 0.5:
		return (pal[0] as Color).lerp(pal[1], a * 2.0)
	return (pal[1] as Color).lerp(pal[2], (a - 0.5) * 2.0)

static func _h(n: int, salt: int) -> float:
	return float(abs(hash(Vector2i(n, salt))) % 10000) / 10000.0

## One drop/teardrop shape (round bottom, pointy top), row by row.
## c = centre in art pixels, r = radius, tip = tip height in radii.
static func _drop(ci: CanvasItem, o: Vector2, px: float, c: Vector2, r: float, tip: float, col: Color) -> void:
	if r < 0.5:
		return
	var top := -int(ceil(r * tip))
	var bot := int(ceil(r))
	for dy in range(top, bot + 1):
		var hw: float
		if dy >= 0:
			hw = sqrt(maxf(0.0, r * r - dy * dy))
		else:
			hw = r * (1.0 + dy / (r * tip))   # straight sides to the point
		if hw < 0.35:
			continue
		var x0 := roundf(c.x - hw)
		var x1 := roundf(c.x + hw)
		if x1 <= x0:
			x1 = x0 + 1.0
		var y := roundf(c.y) + dy
		ci.draw_rect(Rect2(o.x + x0 * px, o.y + y * px, (x1 - x0) * px, px), col)

## A flame standing on `o` (its base centre, in canvas units).
## size = radius of a new wave in art pixels (3 small torch .. 8 bonfire),
## px = canvas units per art pixel, t = seconds, seed = per-flame number,
## width = extra base width (a log fire), embers = ember count.
static func flame(ci: CanvasItem, o: Vector2, size: float, px: float, t: float, seed: int, width := 0.0, embers := 3, alpha := 1.0) -> void:
	var frame := floorf(t * FPS)
	var height := size * 2.8            # how far a wave climbs
	var life := 10.0 + size * 0.6       # frames a wave lives
	var every := 2.5                    # a new wave every 2 or 3 frames
	var cur := int(floor(frame / every))
	var waves := []
	for n in range(cur - int(ceil(life / every)) - 1, cur + 1):
		var born := n * every + floorf(_h(n, seed) * 2.0)
		var a := (frame - born) / life
		if a < 0.0 or a >= 1.0:
			continue
		waves.append([n, a])
	# older waves first (they are higher and darker), the young bright ones on top
	waves.sort_custom(func(p: Array, q: Array) -> bool: return float(p[1]) > float(q[1]))
	var tint := Color(1, 1, 1, alpha)
	# outer silhouettes, then middles, then cores: the layers read as one flame
	for layer in 3:
		for wv in waves:
			var n: int = wv[0]
			var a: float = wv[1]
			var climb := a * a * (3.0 - 2.0 * a)          # faster in the middle
			var side := (_h(n, seed + 7) - 0.5) * (width + size * 0.6)
			var sway := sin(a * 5.0 + _h(n, seed + 3) * TAU) * size * 0.25 * a
			var c := Vector2(side * (1.0 - a * 0.5) + sway, -size * 0.55 - climb * height)
			var r := size * (0.95 - a * 0.7)
			var tip := 1.2 + a * 2.2                      # the top gets pointy
			match layer:
				0:
					_drop(ci, o, px, c, r, tip, _ramp(C_OUT, a) * tint)
				1:
					if a < 0.8:
						_drop(ci, o, px, c + Vector2(0, r * 0.25), r * 0.66, tip, _ramp(C_MID, a) * tint)
				2:
					if a < 0.45:   # bright colours come from the bottom only
						_drop(ci, o, px, c + Vector2(0, r * 0.45), r * 0.36, tip, _ramp(C_CORE, a) * tint)
	# base: the same shape every frame, failing a little, so it keeps its volume
	var wob := (_h(int(frame), seed + 11) - 0.5) * 1.6
	var bw := size * 0.8 + wob
	var spots := [0.0] if width <= 0.0 else [-width * 0.5, 0.0, width * 0.5]
	for layer in 3:
		for sx in spots:
			var wb := bw * (0.85 if sx != 0.0 else 1.0)
			var sc: float = [1.0, 0.65, 0.35][layer]
			var col: Color = [C_MID[1], C_MID[0], C_CORE[0]][layer]
			_drop(ci, o, px, Vector2(sx, -wb * (0.5 - layer * 0.12)), wb * sc, 1.6 + layer * 0.2, col * tint)
	if embers > 0:
		_embers(ci, o, size, px, t, seed, width, embers, alpha)

## Embers detach from the base, flick on and off and drift slightly.
static func _embers(ci: CanvasItem, o: Vector2, size: float, px: float, t: float, seed: int, width: float, count: int, alpha := 1.0) -> void:
	var frame := floorf(t * FPS)
	var life := 14.0
	for i in count:
		var cyc := frame + _h(i, seed + 21) * life
		var n := int(floor(cyc / life))
		var a := fmod(cyc, life) / life
		if _h(n * 31 + int(cyc), seed + i) < 0.25:
			continue   # flick
		var x := (_h(n, seed + 40 + i) - 0.5) * (size * 1.6 + width) + sin(a * 6.0 + i) * 1.5
		var y := -size * 0.8 - a * size * 5.0
		var col := Color("#ffe27a").lerp(Color("#d8401f"), a)
		col.a = alpha * (1.0 - a * 0.6)
		ci.draw_rect(Rect2(o.x + roundf(x) * px, o.y + roundf(y) * px, px, px), col)

## Sparks for a hit: short streaks flying out and falling.
static func sparks(ci: CanvasItem, o: Vector2, px: float, k: float, seed: int, count := 8) -> void:
	for i in count:
		var ang := -PI * (0.1 + 0.8 * _h(i, seed))
		var sp := 10.0 + 10.0 * _h(i, seed + 1)
		var p := Vector2(cos(ang), sin(ang)) * sp * k + Vector2(0, 14.0 * k * k)
		var col := Color("#fff3c0").lerp(Color("#ff8a2a"), k)
		col.a = 1.0 - k
		ci.draw_rect(Rect2(o.x + roundf(p.x) * px, o.y + roundf(p.y) * px, px, px), col)
		var tail := p - Vector2(cos(ang), sin(ang)) * 1.5
		col.a *= 0.5
		ci.draw_rect(Rect2(o.x + roundf(tail.x) * px, o.y + roundf(tail.y) * px, px, px), col)
