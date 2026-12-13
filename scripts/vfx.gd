extends Node2D
## Pixel-art battle effects, drawn in code (original art, inspired by classic pixel FX packs).
## Every effect is made of square "pixels" the size of one sprite pixel (sc), so it matches the units.
## Call spawn(kind, pos, sc, opts) with a world position (usually a unit's chest or feet).
##
## kinds: slash, whirl, bolt, chain, flame, frost, ring, burst, heal, shield, arrows, dash, aura,
##        smoke, levelup, meteor
## move kinds (opts "pal": "water" | "storm"): crescent, rise, fan, vortex, thrust, wave, beam, skybolt

var fx: Array = []
## Weapon-tip trails of moves in progress, by side: {pts: [[pos, time]], pal, w, sc, t, c}.
## Written every frame by battle.gd, so the swoosh follows the real blade or spear.
var trails := {}
const PAL_KINDS := ["crescent", "rise", "fan", "vortex", "thrust", "wave", "beam", "skybolt"]
var t := 0.0

const LIFE := {"slash": 0.34, "whirl": 0.5, "bolt": 0.38, "chain": 0.3, "flame": 0.9, "frost": 0.6, "ring": 0.45,
	"burst": 0.5, "heal": 0.9, "shield": 0.7, "arrows": 0.7, "dash": 0.3, "aura": 0.8, "smoke": 0.8,
	"levelup": 1.1, "meteor": 0.6,
	"throwblade": 1.2,
	"crescent": 0.46, "rise": 0.42, "fan": 0.34, "vortex": 0.9, "thrust": 0.3, "wave": 0.62, "beam": 0.4, "skybolt": 0.55}

func spawn(kind: String, pos: Vector2, sc: float, opts := {}) -> void:
	var e := {"k": kind, "p": pos, "sc": maxf(1.0, sc), "t0": t, "o": opts, "seed": randi() % 1000}
	# particles for effects that need them
	var parts := []
	match kind:
		"frost":
			for i in 10:
				var a := i * TAU / 10.0 + randf_range(-0.2, 0.2)
				parts.append([cos(a), sin(a), randf_range(5, 9)])
		"burst", "smoke":
			for i in 12:
				var a2 := randf() * TAU
				parts.append([cos(a2), sin(a2), randf_range(3, 9)])
		"heal", "levelup":
			for i in 14:
				parts.append([randf_range(-7, 7), randf_range(0.0, 0.5), randf_range(8, 16)])
		"arrows":
			for i in 14:
				parts.append([randf_range(-10, 10), randf_range(0.0, 0.4)])
		"crescent", "rise", "thrust", "vortex", "wave", "skybolt":
			for i in 14:
				parts.append([randf(), randf_range(3, 10), randf_range(2, 12)])
	e["parts"] = parts
	fx.append(e)

func _process(delta: float) -> void:
	t += delta
	fx = fx.filter(func(e): return t - e["t0"] < _life(e))
	queue_redraw()

func _life(e: Dictionary) -> float:
	return float(e["o"].get("life", LIFE.get(e["k"], 0.5)))

func _px(c: Vector2, x: float, y: float, s: float, col: Color, n := 1.0) -> void:
	# one sprite pixel (n pixels wide) snapped to the sprite grid around centre c
	draw_rect(Rect2(round(c.x + round(x) * s), round(c.y + round(y) * s), s * n, s), col)

func _line(c: Vector2, a: Vector2, b: Vector2, s: float, col: Color) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for i in n + 1:
		var q := a.lerp(b, i / maxf(1.0, float(n)))
		_px(c, q.x, q.y, s, col)

func _col(e: Dictionary, def: Color) -> Color:
	return Color(e["o"].get("c", def)) if e["o"].has("c") else def

func _draw() -> void:
	for side in trails:
		_draw_trail(trails[side])
	for e in fx:
		var k: float = (t - e["t0"]) / _life(e)
		var c: Vector2 = e["p"]
		var s: float = e["sc"]
		var dir: float = float(e["o"].get("dir", 1.0))
		var fade := clampf(1.0 - k, 0.0, 1.0)
		if PAL_KINDS.has(e["k"]):
			_draw_move(e, k, c, s, dir, minf(1.0, fade * 1.6))
			continue
		if e["k"] == "throwblade":
			_draw_throw(e)
			continue
		match e["k"]:
			"slash":
				# crescent sweeping top to bottom in front of the attacker
				var col := _col(e, Color("#ffffff"))
				var sweep := minf(1.0, k / 0.55)
				for i in 16:
					var q := i / 15.0
					if q > sweep:
						break
					var a := lerpf(-1.2, 1.1, q)
					var r := 13.0
					var th := 2 + int(sin(q * PI) * 3.0)
					for j in th:
						var col2 := Color.WHITE if j == 0 else col.lerp(col.darkened(0.3), j / float(th))
						col2.a = fade
						_px(c, dir * cos(a) * (r - j) - dir * 3.0, sin(a) * (r - j), s, col2)
					var glow := col
					glow.a = fade * 0.35
					_px(c, dir * cos(a) * (r + 1) - dir * 3.0, sin(a) * (r + 1), s, glow)
			"whirl":
				var col3 := _col(e, Color("#e6ecf0"))
				for ring in 2:
					var base := k * TAU * 2.2 + ring * PI
					for i in 16:
						var a3 := base + i * 0.14
						var r2 := 15.0 - ring * 4.0
						var cc := col3
						cc.a = fade * (1.0 - i / 18.0)
						_px(c, cos(a3) * r2, sin(a3) * r2 * 0.55, s, cc, 2.0)
			"bolt", "chain":
				if int(k * 14.0) % 3 == 2:
					continue  # flicker
				var col4 := _col(e, Color("#fff27a"))
				var from: Vector2 = Vector2(randf_range(-2, 2), -40) if e["k"] == "bolt" else (e["o"].get("from", Vector2(-30, 0)) as Vector2)
				var to := Vector2.ZERO
				var pts := [from]
				var segs := 7
				var rng := RandomNumberGenerator.new()
				rng.seed = int(e["seed"]) + int(k * 10.0)
				for i in range(1, segs):
					var q2 := from.lerp(to, i / float(segs))
					pts.append(q2 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-1.5, 1.5)))
				pts.append(to)
				for i in pts.size() - 1:
					_line(c, pts[i], pts[i + 1], s, Color(1, 1, 1, fade))
					_line(c, pts[i] + Vector2(1, 0), pts[i + 1] + Vector2(1, 0), s, Color(col4.r, col4.g, col4.b, fade * 0.8))
				# impact flash
				for a4 in 8:
					var dv := Vector2(cos(a4 * TAU / 8.0), sin(a4 * TAU / 8.0))
					_px(c, dv.x * 3, dv.y * 3, s, Color(col4.r, col4.g, col4.b, fade))
			"flame":
				# wave fire (scripts/fire.gd) licking up the target, plus hit sparks
				var fo := Vector2(roundf(c.x), roundf(c.y + 6.0 * s))
				Fire.flame(self, fo, 3.5, s, t - float(e["t0"]), int(e["seed"]), 1.0, 5, clampf((1.0 - k) * 2.2, 0.0, 1.0))
				if k < 0.6:
					Fire.sparks(self, Vector2(roundf(c.x), roundf(c.y)), s, k / 0.6, int(e["seed"]))
			"frost":
				for pt in e["parts"]:
					var d: float = pt[2] * minf(1.0, k * 3.0)
					var fc2 := Color("#dff6ff") if int(pt[2]) % 2 else Color("#7fd6ff")
					fc2.a = fade
					for j in 3:
						_px(c, pt[0] * (d - j), pt[1] * (d - j) * 0.8, s, fc2 if j > 0 else Color(1, 1, 1, fade))
				# crystals at the feet
				var g := c + Vector2(0, 10 * s)
				for i in [-5, -2, 2, 5]:
					var hgt: int = 3 + absi(i) % 3
					for j in hgt:
						_px(g, i, -j * minf(1.0, k * 4.0), s, Color(0.6, 0.88, 1.0, fade))
			"ring":
				var col5 := _col(e, Color("#ffe0a0"))
				var r3 := 3.0 + minf(1.0, k * 1.6) * 20.0
				for i in 40:
					var a5 := i * TAU / 40.0
					_px(c, cos(a5) * r3, sin(a5) * r3 * 0.3, s, Color(col5.r, col5.g, col5.b, fade), 2.0)
					_px(c, cos(a5) * (r3 - 2), sin(a5) * (r3 - 2) * 0.3, s, Color(1, 1, 1, fade * 0.5))
			"burst":
				var col6 := _col(e, Color("#ffd24a"))
				for i in 8:
					var a6 := i * TAU / 8.0 + 0.2
					var len := 3.0 + minf(1.0, k * 2.5) * 12.0
					for j in 5:
						var q3 := len - j * 1.5
						if q3 > 0:
							_px(c, cos(a6) * q3, sin(a6) * q3, s, Color(col6.r, col6.g, col6.b, fade * (1.0 - j * 0.3)))
				for pt in e["parts"]:
					_px(c, pt[0] * pt[2] * k * 2.2, pt[1] * pt[2] * k * 2.2 + k * k * 8, s, Color(1, 0.95, 0.7, fade), 2.0)
				if k < 0.15:
					for xx in range(-2, 3):
						for yy in range(-2, 3):
							if abs(xx) + abs(yy) <= 2:
								_px(c, xx, yy, s, Color(1, 1, 1, 1.0 - k / 0.15))
			"heal", "levelup":
				var col7 := Color("#8fe08a") if e["k"] == "heal" else Color("#ffd24a")
				if e["k"] == "levelup":
					for yy in 24:
						var pc := col7
						pc.a = fade * 0.35 * (1.0 - yy / 24.0)
						_px(c + Vector2(0, 10 * s), -3, -yy, s, pc, 7.0)
				for pt in e["parts"]:
					var lk2: float = (k - pt[1]) / (1.0 - pt[1])
					if lk2 < 0 or lk2 > 1:
						continue
					var py: float = 8.0 - lk2 * pt[2]
					var hc := col7
					hc.a = 1.0 - lk2
					# little plus sign
					_px(c, pt[0], py, s, hc)
					_px(c, pt[0] - 1, py, s, hc)
					_px(c, pt[0] + 1, py, s, hc)
					_px(c, pt[0], py - 1, s, hc)
					_px(c, pt[0], py + 1, s, hc)
			"shield", "aura":
				var col8 := _col(e, Color("#8fd4ff") if e["k"] == "shield" else Color("#ffd24a"))
				var pulse := 0.6 + 0.4 * sin(k * 18.0)
				var rr := 11.0 if e["k"] == "shield" else 9.0
				for i in 36:
					var a7 := i * TAU / 36.0
					if e["k"] == "shield" and sin(a7) > 0.55:
						continue
					var cc2 := col8
					cc2.a = minf(1.0, fade * 1.5) * pulse * (1.0 if i % 3 else 0.6)
					var yy2 := sin(a7) * rr * (1.0 if e["k"] == "shield" else 0.3)
					_px(c, cos(a7) * rr, yy2 + (0.0 if e["k"] == "shield" else 9.0), s, cc2, 2.0 if e["k"] == "aura" else 1.0)
					if e["k"] == "shield":
						var inner := cc2
						inner.a *= 0.25
						_px(c, cos(a7) * (rr - 1), yy2 * 0.95, s, inner)
			"arrows":
				for pt in e["parts"]:
					var lk3: float = (k - pt[1]) / 0.35
					if lk3 < 0 or lk3 > 1:
						continue
					var ax: float = pt[0] - (1.0 - lk3) * 6.0 * dir
					var ay: float = -34.0 + lk3 * 34.0
					for j in 7:
						_px(c, ax - j * 0.5 * dir, ay - j, s, Color("#c9a26b") if j > 0 else Color("#e6ecf0"))
					_px(c, ax + 0.5 * dir, ay + 1, s, Color.WHITE)
			"dash":
				for i in 6:
					var yy3 := -14 + i * 3
					var ln := 7 + (i * 7) % 6
					var cc3 := Color(1, 1, 1, fade * 0.8)
					_px(c, -dir * (6 + k * 10), yy3, s, cc3, ln)
			"smoke":
				for pt in e["parts"]:
					var d2: float = pt[2] * (0.4 + k * 1.4)
					var sc2 := Color("#a9a293").lerp(Color("#5a5468"), k)
					sc2.a = fade * 0.8
					_px(c, pt[0] * d2, pt[1] * d2 * 0.6 - k * 8, s, sc2, 3.0)
			"meteor":
				var fall := minf(1.0, k / 0.45)
				var mpos := Vector2(lerpf(-16 * dir, 0, fall), lerpf(-36, 0, fall))
				for j in 8:
					var tc := Color("#ff8a3d").lerp(Color("#c8343a"), j / 8.0)
					tc.a = (1.0 - j / 8.0) * (1.0 if fall < 1.0 else fade)
					var back := Vector2(-30 * dir, -45).normalized() * j
					_px(c, mpos.x + back.x, mpos.y + back.y, s, tc, 2.0)
				_px(c, mpos.x - 1, mpos.y - 1, s, Color("#fff2a0"), 3.0)

# ---------------- special move effects (scripts/moves.gd) ----------------
# Water: deep blue body, white leading edge, droplets. Storm: pale blue-white with
# jagged crackles and yellow sparks. Original drawings, inspired by Yahya's move sheets.
const PAL := {
	"water": [Color("#ffffff"), Color("#c8f0ff"), Color("#5fb8ff"), Color("#2a6fd6"), Color("#173f8f")],
	"storm": [Color("#ffffff"), Color("#eaf8ff"), Color("#9fdcff"), Color("#4c9bff"), Color("#fff6a8")],
	"gold": [Color("#ffffff"), Color("#fff4cf"), Color("#ffdb73"), Color("#d99a2b"), Color("#fff6a8")],
	# bow moves: teal-green arrow light
	"jade": [Color("#ffffff"), Color("#d6fff1"), Color("#4fd6b0"), Color("#1e8f78"), Color("#fff6a8")],
	# hammer moves: molten orange with stone-dust sparks
	"ember": [Color("#fff8e8"), Color("#ffd29a"), Color("#ff8a3a"), Color("#b8471c"), Color("#c9b79a")],
	# store greatsword combo (Azure Wrath): white-hot edge over bright sky blue, ice shards
	"azure": [Color("#ffffff"), Color("#dff4ff"), Color("#6cc4ff"), Color("#1f5fe0"), Color("#e8fbff")],
	# ground waves (battle.GROUND): the earth of the duel heaves up and rolls on
	"g_grass": [Color("#d8eca0"), Color("#9ccf5a"), Color("#6a9a3a"), Color("#4a3a22"), Color("#c9a878")],
	"g_sand": [Color("#fff0d0"), Color("#f0c890"), Color("#d9a066"), Color("#9a6a3e"), Color("#ffe2a8")],
	"g_dirt": [Color("#ffe6b0"), Color("#d6b07a"), Color("#a87a48"), Color("#5e4226"), Color("#e0b24a")],
	"g_stone": [Color("#f0eef0"), Color("#c8c4c8"), Color("#8e8a90"), Color("#4a474e"), Color("#fff2c0")],
	"g_snow": [Color("#ffffff"), Color("#f4f8ff"), Color("#d0def4"), Color("#8aa2cc"), Color("#e8f4ff")],
}

func _pal(e: Dictionary) -> Array:
	var pn := String(e["o"].get("pal", "water"))
	if pn.begins_with("fx:"):
		return Treasury.fx_pal(pn.substr(3))
	return PAL.get(pn, PAL["water"])

func _a(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0))

## A thick crescent along a circle (centre ctr, radius R) from angle a0 to a1.
## Only the part between tail and head (0..1 along the arc) is drawn. x is mirrored by dir.
func _arc(c: Vector2, s: float, dir: float, ctr: Vector2, R: float, a0: float, a1: float,
		head: float, tail: float, th_max: float, pal: Array, fade: float, storm: bool, seed: int) -> void:
	var n := int(absf(a1 - a0) * R * 1.1) + 8
	for i in n + 1:
		var q := i / float(n)
		if q > head or q < tail:
			continue
		var a := lerpf(a0, a1, q)
		# thick in the middle of what is visible, thin at both ends
		var span := maxf(0.001, head - tail)
		var local := (q - tail) / span
		var th := int(round(1.0 + (th_max - 1.0) * sin(local * PI) * (0.4 + 0.6 * local)))
		var dv := Vector2(dir * cos(a), sin(a))
		for j in th:
			var col: Color
			if j == 0:
				col = pal[0]
			elif j == 1:
				col = pal[1]
			else:
				col = (pal[2] as Color).lerp(pal[3], (j - 2) / maxf(1.0, th - 2.0))
			_px(c, ctr.x + dv.x * (R - j), ctr.y + dv.y * (R - j), s, _a(col, fade * (1.0 if j < th - 1 else 0.75)))
		# soft glow outside the bright edge
		_px(c, ctr.x + dv.x * (R + 1), ctr.y + dv.y * (R + 1), s, _a(pal[2], fade * 0.3))
		if storm and (i * 7 + seed) % 23 == 0:
			# a small crackle jumping off the arc
			var o := ctr + dv * (R + 1)
			var o2 := o + dv * 3.0 + Vector2(dv.y, -dv.x) * (2.0 if (i + seed) % 2 else -2.0)
			_line(c, o, o2, s, _a(pal[1], fade))
			_line(c, o2, o2 + dv * 2.0, s, _a(pal[4], fade))

func _jag(c: Vector2, a: Vector2, b: Vector2, s: float, col: Color, seed: int, amp: float, segs: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var prev := a
	var nrm := (b - a).normalized().orthogonal()
	for i in range(1, segs + 1):
		var q := a.lerp(b, i / float(segs))
		if i < segs:
			q += nrm * rng.randf_range(-amp, amp)
		_line(c, prev, q, s, col)
		prev = q

func _draw_move(e: Dictionary, k: float, c: Vector2, s: float, dir: float, fade: float) -> void:
	var pal := _pal(e)
	var storm := String(e["o"].get("pal", "water")) == "storm" or String(e["o"].get("pal", "")) == "fx:thunder"
	var sd: int = e["seed"]
	match e["k"]:
		"crescent":
			var head := minf(1.0, k / 0.32)
			var tail := clampf((k - 0.32) / 0.68, 0.0, 1.0)
			if bool(e["o"].get("faint", false)):
				_arc(c, s, dir, Vector2(dir * 2.0, 0.0), 16.0, -2.0 if not bool(e["o"].get("up", false)) else 1.6, 1.3 if not bool(e["o"].get("up", false)) else -1.9, head, tail, 4.0, pal, fade * 0.6, storm, sd)
			elif bool(e["o"].get("down", false)):
				_arc(c, s, dir, Vector2(dir * 5.0, 2.0), 19.0, -2.0, 1.0, head, tail, 7.0, pal, fade, storm, sd)
			elif bool(e["o"].get("up", false)):
				_arc(c, s, dir, Vector2(dir * 2.0, 1.0), 18.0, 1.9, -2.3, head, tail, 8.0, pal, fade, storm, sd)
			else:
				_arc(c, s, dir, Vector2(dir * 2.0, 0.0), 18.0, -2.4, 1.5, head, tail, 8.0, pal, fade, storm, sd)
			if not storm:
				for pt in e["parts"]:
					var a: float = lerpf(-2.4, 1.5, pt[0])
					var lk := clampf((k - float(pt[0]) * 0.38) / 0.6, 0.0, 1.0)
					if lk <= 0.0 or lk >= 1.0:
						continue
					var r: float = 18.0 + lk * float(pt[1])
					_px(c, dir * (cos(a) * r + 2.0), sin(a) * r + lk * lk * 6.0, s, _a(pal[1 + int(pt[1]) % 2], 1.0 - lk))
		"rise":
			var head2 := minf(1.0, k / 0.35)
			var tail2 := clampf((k - 0.2) / 0.7, 0.0, 1.0)
			_arc(c, s, dir, Vector2(dir * 3.0, -2.0), 17.0, 1.4, -1.75, head2, tail2, 5.0, pal, fade, storm, sd)
			_arc(c, s, dir, Vector2(dir * 6.0, -2.0), 12.0, 1.2, -1.5, head2, tail2, 3.0, pal, fade * 0.7, storm, sd + 5)
			if k > 0.25:
				for pt in e["parts"]:
					var lk2 := clampf((k - 0.25) / 0.75, 0.0, 1.0)
					_px(c, dir * (6.0 + float(pt[2]) * 0.6) + float(pt[0]) * 3.0, -20.0 - lk2 * float(pt[1]) * 1.4, s, _a(pal[4] if storm else pal[1], 1.0 - lk2))
		"fan":
			var idx := int(e["o"].get("n", 0))
			var ang := lerpf(-0.75, 0.55, fmod(idx * 0.618 + 0.15, 1.0))
			var ln := float(e["o"].get("len", 24.0))
			var dv := Vector2(dir * cos(ang), sin(ang))
			var o := Vector2(dir * 3.0, -1.0)
			var hd := minf(1.0, k / 0.28) * ln
			var tl := clampf((k - 0.12) / 0.6, 0.0, 1.0) * ln
			if storm:
				_jag(c, o + dv * tl, o + dv * hd, s, _a(pal[2], fade), sd + int(k * 12.0), 1.6, maxi(2, int((hd - tl) / 4.0)))
				_line(c, o + dv * tl, o + dv * hd, s, _a(pal[0], fade))
			else:
				for w in [-1, 0, 1]:
					var nn := dv.orthogonal() * float(w)
					_line(c, o + dv * tl + nn, o + dv * hd + nn, s, _a(pal[0] if w == 0 else pal[2], fade * (1.0 if w == 0 else 0.8)))
			# bright tip
			var tip := o + dv * hd
			for d4 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				_px(c, tip.x + d4.x, tip.y + d4.y, s, _a(pal[4] if storm else pal[1], fade))
		"vortex":
			for band in 3:
				var ry: float = 7.0 - band
				var rx: float = 22.0 - band * 3.0
				var yy: float = -2.0 - band * 9.0
				var rot: float = k * TAU * 2.6 * (1.0 if band % 2 == 0 else -1.0) + band * 2.1
				var steps := 46
				for i in steps:
					var q := i / float(steps)
					var a := rot + q * 2.6
					var front := sin(a) > 0.0
					var w := sin(q * PI)
					var col: Color = pal[0] if q > 0.8 else ((pal[1] as Color).lerp(pal[3], 1.0 - q))
					var al := fade * (1.0 if front else 0.45) * (0.4 + 0.6 * w)
					_px(c, cos(a) * rx, yy + sin(a) * ry, s, _a(col, al), 2.0 if w > 0.5 else 1.0)
					if w > 0.6:
						_px(c, cos(a) * (rx - 1.5), yy + sin(a) * ry - 1.0, s, _a(pal[2], al * 0.7))
			for pt in e["parts"]:
				var lk3 := fmod(k * 2.0 + float(pt[2]) * 0.1, 1.0)
				var a2: float = float(pt[0]) * TAU + k * 9.0
				var r2: float = 18.0 + lk3 * 10.0
				_px(c, cos(a2) * r2, -9.0 + sin(a2) * 7.0 - lk3 * 4.0, s, _a(pal[4] if storm else pal[1], fade * (1.0 - lk3)))
		"thrust":
			var short := bool(e["o"].get("short", false))
			var back := 14.0 if short else 38.0
			var fwd := 12.0 if short else 6.0
			for row in range(-2, 3):
				var yy2 := float(row) * 1.0
				var len2 := back * (1.0 - absf(row) * 0.22)
				for i in int(len2 + fwd):
					var x := fwd - i
					var q2 := i / (len2 + fwd)
					var col2: Color = pal[0] if absi(row) == 0 else (pal[1] if absi(row) == 1 else pal[2])
					_px(c, dir * x, yy2, s, _a(col2, fade * (1.0 - q2)))
			if storm:
				for b in 2:
					var yb := -4.0 if b == 0 else 4.0
					_jag(c, Vector2(dir * fwd, yb * 0.5), Vector2(-dir * back, yb), s, _a(pal[2], fade), sd + b * 7 + int(k * 10.0), 2.0, 6)
			else:
				for pt in e["parts"]:
					_px(c, -dir * float(pt[0]) * back / 10.0, float(pt[1]) * 0.5 + k * 6.0, s, _a(pal[1], fade))
		"wave":
			var to: Vector2 = e["o"].get("to", Vector2(dir * 40.0, 0.0))
			var travel := minf(1.0, k / 0.55)
			var crest := Vector2(lerpf(dir * 6.0, to.x, travel), to.y * travel)
			var hgt := 12.0 + 6.0 * sin(travel * PI * 0.5)
			if travel < 1.0:
				for xx in range(-24, 4):
					var u := (xx + 24) / 27.0
					var h := hgt * pow(u, 1.6)
					if xx > 0:
						h = hgt * (1.0 - xx / 4.0)
					for yy3 in int(h) + 1:
						var col3: Color
						if yy3 >= int(h) - 1:
							col3 = pal[0]
						elif yy3 >= int(h) - 3:
							col3 = pal[1]
						else:
							col3 = (pal[2] as Color).lerp(pal[3], 1.0 - yy3 / maxf(1.0, h))
						_px(c, crest.x + dir * xx, crest.y - yy3, s, _a(col3, fade * (0.5 + 0.5 * u)))
				# the curl at the top tips forward
				for i in 4:
					_px(c, crest.x + dir * (1 + i), crest.y - hgt - 1 + i * 0.6, s, _a(pal[0], fade))
				if storm:
					_jag(c, crest + Vector2(0, -hgt), crest + Vector2(-dir * 10.0, -2.0), s, _a(pal[4], fade), sd + int(k * 14.0), 2.0, 4)
			# foam trail along the ground
			var trail := crest.x - dir * 6.0
			var x0 := dir * 6.0
			var tn := int(absf(trail - x0) / 2.0)
			for i in tn:
				var xq := lerpf(x0, trail, i / maxf(1.0, float(tn)))
				var yq := to.y * (xq - x0) / maxf(1.0, absf(to.x - x0)) * dir
				_px(c, xq, yq + (i % 2), s, _a(pal[1 + i % 2], fade * 0.6 * (i / maxf(1.0, float(tn)))), 2.0)
			if travel >= 1.0:
				var sk := (k - 0.55) / 0.45
				for pt in e["parts"]:
					var a3: float = lerpf(-PI * 0.9, -PI * 0.1, float(pt[0]))
					var r3: float = sk * float(pt[2]) * 1.6
					_px(c, to.x + cos(a3) * r3, to.y + sin(a3) * r3 + sk * sk * 10.0, s, _a(pal[int(pt[2]) % 3], 1.0 - sk), 2.0)
		"beam":
			var to2: Vector2 = e["o"].get("to", Vector2(dir * 60.0, 0.0))
			var st := Vector2(dir * 8.0, -1.0)
			var en := to2
			var grow := minf(1.0, k / 0.3)
			var tip2 := st.lerp(en, grow)
			var thin := 1.0 - clampf((k - 0.5) / 0.5, 0.0, 1.0)
			var w2 := int(round(2.0 * thin))
			for row in range(-w2, w2 + 1):
				var col4: Color = pal[0] if row == 0 else (pal[1] if absi(row) == 1 else pal[2])
				var off := Vector2(0, row)
				if not storm:
					off.y += sin(k * 30.0 + row) * 0.6
				_line(c, st + off, tip2 + off, s, _a(col4, fade))
			if storm:
				for b in 2:
					_jag(c, st, tip2, s, _a(pal[2 + b], fade * 0.8), sd + b * 11 + int(k * 16.0), 2.0, 8)
			else:
				for i in 6:
					var bq := fmod(i / 6.0 + k * 2.0, 1.0)
					var bp := st.lerp(tip2, bq)
					_px(c, bp.x, bp.y + (2.0 if i % 2 else -2.0) * 2.0, s, _a(pal[1], fade))
			# flash where it hits
			if grow >= 1.0:
				for a4 in 8:
					var dv2 := Vector2(cos(a4 * TAU / 8.0), sin(a4 * TAU / 8.0))
					_line(c, en + dv2 * 2.0, en + dv2 * (3.0 + 5.0 * fade), s, _a(pal[0 if a4 % 2 else 2], fade))
		"skybolt":
			# c is the target's feet
			var strike := minf(1.0, k / 0.12)
			var top := Vector2(randf_range(-1, 1) + dir * -6.0, -95.0)
			var bot := Vector2(0, 0)
			if int(k * 20.0) % 4 != 3 or k < 0.3:
				var mid := top.lerp(bot, strike)
				for w in [-2, 2, -1, 1, 0]:
					var col5: Color = pal[0] if w == 0 else (pal[1] if absi(w) == 1 else pal[3])
					_jag(c, top + Vector2(w, 0), mid + Vector2(w, 0), s, _a(col5, fade), sd + int(k * 8.0), 4.0, 10)
				if strike >= 1.0:
					# side branches
					_jag(c, Vector2(0, -60), Vector2(dir * 14.0, -40), s, _a(pal[1], fade), sd + 3, 2.0, 5)
					_jag(c, Vector2(0, -38), Vector2(-dir * 12.0, -22), s, _a(pal[1], fade), sd + 9, 2.0, 4)
			if strike >= 1.0:
				var gk := clampf((k - 0.12) / 0.6, 0.0, 1.0)
				var rr := 4.0 + gk * 20.0
				for i in 36:
					var a5 := i * TAU / 36.0
					_px(c, cos(a5) * rr, sin(a5) * rr * 0.3, s, _a(pal[2], fade), 2.0)
					_px(c, cos(a5) * (rr - 2.0), sin(a5) * (rr - 2.0) * 0.3, s, _a(pal[0], fade * 0.6))
				for pt in e["parts"]:
					var a6: float = float(pt[0]) * PI + PI
					var r6: float = gk * float(pt[2]) * 2.0
					_px(c, cos(a6) * r6, sin(a6) * r6 * 1.3 + gk * gk * 12.0, s, _a(pal[4] if storm else pal[1], 1.0 - gk))
				if k < 0.2:
					for xx in range(-3, 4):
						for yy4 in range(-3, 1):
							_px(c, xx, yy4, s, _a(pal[0], 1.0 - k / 0.2))


## The swoosh behind a weapon tip: newest points thick and bright, fading to nothing.
## The bright edge runs along the tip's own path; the body of the trail lies on the
## side of the wielder, like the blade sweeping through the air.
func _draw_trail(tr: Dictionary) -> void:
	var pts: Array = tr["pts"]
	if pts.size() < 2:
		return
	var s: float = tr["sc"]
	var pn := String(tr["pal"])
	var pal: Array = Treasury.fx_pal(pn.substr(3)) if pn.begins_with("fx:") else PAL.get(pn, PAL["water"])
	var storm := pn == "storm" or pn == "fx:thunder"
	var body: Vector2 = tr["c"]
	var now: float = tr["t"]
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1][0]
		var b: Vector2 = pts[i][0]
		var age := clampf((now - float(pts[i][1])) / 0.16, 0.0, 1.0)
		var w := int(round(float(tr["w"]) * (1.0 - age)))
		var seg := (b - a) / s
		if seg.length() < 0.01:
			continue
		var nrm := seg.normalized().orthogonal()
		if nrm.dot(body - b) < 0.0:
			nrm = -nrm
		for j in w + 1:
			var col: Color
			if j == 0:
				col = pal[0]
			elif j == 1:
				col = pal[1]
			else:
				col = (pal[2] as Color).lerp(pal[3], (j - 2) / maxf(1.0, w - 2.0))
			_line(Vector2.ZERO, a / s + nrm * j, b / s + nrm * j, s, _a(col, (1.0 - age) * (1.0 if j < w else 0.6)))
		if storm and i % 3 == 0 and age < 0.5:
			var o := b / s - nrm * 1.0
			_line(Vector2.ZERO, o, o - nrm * 3.0 + seg.normalized() * 2.0, s, _a(pal[4], 1.0 - age))

# ---------------- thrown spinning sword (Azure Wrath, battle._combo_move) ----------------
## Where the thrown blade is at time el: flies out to b, hovers there spinning,
## then flies back to a. Returns [pos, phase 0 out / 1 hover / 2 back].
func _throw_pos(o: Dictionary, el: float) -> Array:
	var a: Vector2 = o["a"]
	var b: Vector2 = o["b"]
	var to_o := float(o["out"])
	var th := float(o["hold"])
	if el < to_o:
		var k := el / to_o
		# a little arc up on the way out
		return [a.lerp(b, 1.0 - pow(1.0 - k, 2.0)) + Vector2(0, -sin(k * PI) * 10.0 * float(o["sc"])), 0]
	if el < to_o + th:
		var h := (el - to_o) / th
		return [b + Vector2(sin(h * TAU * 2.0) * 2.0, cos(h * TAU * 2.0) * 1.5) * float(o["sc"]), 1]
	var k2 := clampf((el - to_o - th) / float(o["back"]), 0.0, 1.0)
	return [b.lerp(a, k2 * k2) + Vector2(0, -sin(k2 * PI) * 8.0 * float(o["sc"])), 2]

func _draw_throw(e: Dictionary) -> void:
	var o: Dictionary = e["o"]
	var el: float = t - float(e["t0"])
	var pal := _pal(e)
	var sc := float(o["sc"])
	var dir := float(o.get("dir", 1.0))
	var tex = o.get("tex")
	var reg: Rect2 = o["reg"]
	var ln := float(o["len"])
	var w := ln * reg.size.x / maxf(1.0, reg.size.y)
	var spin := TAU * 3.4 * dir
	# dust kicked up from the ground under the blade while it hovers and grinds
	var pg := _throw_pos(o, el)
	var gy := float(o["g"])
	if int(pg[1]) == 1:
		for i in 10:
			var r := fposmod(float(e["seed"]) * 0.37 + i * 0.618 + el * 2.2, 1.0)
			var dx := (float(i % 5) - 2.0) * 3.0 * sc + dir * r * 14.0 * sc
			var dy := -r * 9.0 * sc
			var dc := Color("#c9a878") if i % 3 else Color("#8f7656")
			dc.a = 1.0 - r
			draw_rect(Rect2(round((pg[0] as Vector2).x + dx), round(gy + dy), sc, sc), dc)
	# after-images along the path (the dust trail of the flight)
	for i in range(4, 0, -1):
		var q := _throw_pos(o, maxf(0.0, el - i * 0.03))
		var gc: Color = pal[2]
		gc.a = 0.32 * (1.0 - i / 5.0)
		draw_circle(q[0], ln * 0.42, gc)
	var p: Vector2 = pg[0]
	# the glowing ring the blade spins inside
	var pulse := 0.85 + 0.15 * sin(el * 30.0)
	var rr := ln * 0.5 * pulse
	var c3: Color = pal[3]
	c3.a = 0.18
	draw_circle(p, rr, c3)
	var cg: Color = pal[2]
	cg.a = 0.25
	draw_arc(p, rr + sc, 0.0, TAU, 40, cg, 3.0 * sc)
	draw_arc(p, rr, 0.0, TAU, 40, pal[2], sc)
	draw_arc(p, rr * 0.82, el * 9.0, el * 9.0 + PI * 1.3, 24, pal[1], sc)
	draw_arc(p, rr * 0.82, el * 9.0 + PI, el * 9.0 + PI * 2.3, 24, pal[0], sc)
	# white shards flying off the ring
	for i in 6:
		var an := float(e["seed"]) + i * TAU / 6.0 + el * 5.0
		var d := rr + fposmod(el * 40.0 + i * 7.0, 8.0) * sc
		draw_rect(Rect2(round(p.x + cos(an) * d), round(p.y + sin(an) * d), sc, sc), pal[4])
	# the sword itself, spinning round its middle
	if tex == null:
		return
	draw_set_transform(p, el * spin, Vector2.ONE)
	draw_texture_rect_region(tex, Rect2(-w * 0.5, -ln * 0.5, w, ln), reg, Color(1.15, 1.2, 1.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
