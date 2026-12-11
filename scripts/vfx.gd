extends Node2D
## Pixel-art battle effects, drawn in code (original art, inspired by classic pixel FX packs).
## Every effect is made of square "pixels" the size of one sprite pixel (sc), so it matches the units.
## Call spawn(kind, pos, sc, opts) with a world position (usually a unit's chest or feet).
##
## kinds: slash, whirl, bolt, chain, flame, frost, ring, burst, heal, shield, arrows, dash, aura,
##        smoke, levelup, meteor

var fx: Array = []
var t := 0.0

const LIFE := {"slash": 0.34, "whirl": 0.5, "bolt": 0.38, "chain": 0.3, "flame": 0.7, "frost": 0.6, "ring": 0.45,
	"burst": 0.5, "heal": 0.9, "shield": 0.7, "arrows": 0.7, "dash": 0.3, "aura": 0.8, "smoke": 0.8,
	"levelup": 1.1, "meteor": 0.6}

func spawn(kind: String, pos: Vector2, sc: float, opts := {}) -> void:
	var e := {"k": kind, "p": pos, "sc": maxf(1.0, sc), "t0": t, "o": opts, "seed": randi() % 1000}
	# particles for effects that need them
	var parts := []
	match kind:
		"flame":
			for i in 22:
				parts.append([randf_range(-6, 6), randf_range(-2, 4), randf_range(0.0, 0.35), randf_range(10, 20)])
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
	e["parts"] = parts
	fx.append(e)

func _process(delta: float) -> void:
	t += delta
	fx = fx.filter(func(e): return t - e["t0"] < LIFE.get(e["k"], 0.5))
	queue_redraw()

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
	for e in fx:
		var k: float = (t - e["t0"]) / LIFE.get(e["k"], 0.5)
		var c: Vector2 = e["p"]
		var s: float = e["sc"]
		var dir: float = float(e["o"].get("dir", 1.0))
		var fade := clampf(1.0 - k, 0.0, 1.0)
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
				for pt in e["parts"]:
					var lk: float = (k - float(pt[2])) / (1.0 - float(pt[2]))
					if lk < 0.0 or lk > 1.0:
						continue
					var y: float = pt[1] - lk * pt[3]
					var x: float = pt[0] * (1.0 - lk * 0.6) + sin(lk * 9.0 + pt[3]) * 0.8
					var fc := Color("#fff2a0").lerp(Color("#ff8a3d"), lk * 1.6).lerp(Color("#c8343a"), maxf(0.0, lk - 0.5) * 2.0)
					fc.a = 1.0 - lk
					_px(c, x, y, s, fc, 2.0 if lk < 0.4 else 1.0)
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
