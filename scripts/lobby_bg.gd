class_name LobbyBg
extends Control
## The living lobby background (Yahya, Dec 17): each civilization's scene from
## eye level, in layers from Yahya's Gemini art (assets/art/lobby/<civ>/, cut by
## tools/lobby_bg_from_gemini.py). Back to front: sky, sun glow, drifting
## clouds, far hills, birds, the city (with sparkling water and a slow ship,
## boat or camel), the foreground terrace the commander's podium stands on,
## then floating petals/leaves/sand. Every layer sways a little by its depth,
## so the scene breathes. Flags and torches from the fx sheet are placed in
## LobbyBgCfg. A civ without art keeps its old city card (still picture).

const PW := 960.0
const PH := 540.0
const OVER := 1.05            # a little bigger than the screen so the sway never shows an edge
const DEPTH := {"sky": 0.05, "clouds": 0.15, "far": 0.3, "mid": 0.55, "near": 1.0}
const DIR := "res://assets/art/lobby/%s/"

var civ := "arabia"
var cfg: Dictionary = {}
var layers := {}              # name -> Texture2D
var anims := {}               # name -> Array of Texture2D
var flat: Texture2D = null    # old city card when the civ has no layers yet
var t := 0.0
var clouds: Array = []        # {tex, x, y, v}
var birds: Array = []         # {x, y, v, ph, s}
var parts: Array = []         # {p, v, r, rv, tex, s, life}
var sparks: Array = []        # {x, y, age, dur}
var mover := {}               # {x, v, dir}
var rng := RandomNumberGenerator.new()
## tests/dev shots can stop time so pictures are the same each run
var frozen := false

## where the commander stands (feet, or the podium's base) in this control's
## coordinates, -1 when the civ has no layered scene (old card: stage decides)
func stand_y(podium: bool) -> float:
	if flat != null or size.y <= 0.0:
		return -1.0
	var s := maxf(size.x / PW, size.y / PH) * OVER
	var o := size * 0.5 - Vector2(PW, PH) * 0.5 * s
	var py := float(cfg["podium_y"] if podium else cfg["feet_y"])
	return o.y + (py + _sway(DEPTH["near"]).y) * s

static func has_art(c: String) -> bool:
	return LobbyBgData.D.has(c) and not (LobbyBgData.D[c]["layers"] as Array).is_empty()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	rng.seed = hash(civ)
	cfg = LobbyBgCfg.of(civ)
	if not has_art(civ):
		var bp := "res://assets/art/civs/city_%s.jpg" % civ
		if not ResourceLoader.exists(bp):
			bp = "res://assets/art/civs/city_arabia.jpg"
		flat = load(bp)
		return
	var info: Dictionary = LobbyBgData.D[civ]
	var dir := DIR % civ
	for n in info["layers"]:
		layers[n] = load(dir + String(n) + (".jpg" if n == "sky" else ".png"))
	var an: Dictionary = info["anims"]
	for nm in an:
		var arr: Array = []
		for i in int(an[nm]):
			var p := dir + "%s_%d.png" % [nm, i]
			if ResourceLoader.exists(p):
				arr.append(load(p))
		if not arr.is_empty():
			anims[nm] = arr
	var wind := float(cfg["wind"])
	var cl: Array = info["clouds"]
	for i in cl.size():
		var p := dir + "cloud_%d.png" % i
		if ResourceLoader.exists(p):
			# Gemini spreads the clouds over the whole sheet: squeeze them into the open sky band
			var band: Array = cfg["cloud_band"]
			var cy := lerpf(float(band[0]), float(band[1]), clampf(float(cl[i][1]) / (PH * 0.75), 0.0, 1.0))
			clouds.append({"tex": load(p), "x": float(cl[i][0]), "y": cy,
				"v": wind * rng.randf_range(2.5, 6.0)})
	if anims.has("mover") and not (cfg["mover"] as Dictionary).is_empty():
		mover = {"x": rng.randf_range(100.0, PW - 100.0), "dir": 1.0}
	# fill the sky and air at once, so the first frame is already alive
	for i in int(cfg["particles"]):
		_spawn_part(true)
	for i in int(cfg["birds"]):
		_spawn_bird(true)

func _process(delta: float) -> void:
	if frozen or size.y <= 0.0:
		return
	_step(delta)
	queue_redraw()

func _step(delta: float) -> void:
	t += delta
	if flat != null:
		return
	for c in clouds:
		c["x"] += float(c["v"]) * delta
		var w: float = (c["tex"] as Texture2D).get_width()
		if c["x"] < -w - 40.0:
			c["x"] = PW + 40.0
		elif c["x"] > PW + 40.0:
			c["x"] = -w - 40.0
	for b in birds:
		b["x"] += float(b["v"]) * delta
		b["y"] += sin(t * 0.8 + float(b["ph"])) * 3.0 * delta
	birds = birds.filter(func(b): return b["x"] > -60.0 and b["x"] < PW + 60.0)
	while birds.size() < int(cfg["birds"]) and anims.has("bird"):
		_spawn_bird(false)
	for p in parts:
		p["p"] += (p["v"] as Vector2) * delta + Vector2(sin(t * 1.3 + float(p["r"])) * 6.0 * delta, 0)
		p["r"] += float(p["rv"]) * delta
		p["life"] -= delta
	parts = parts.filter(func(p): return p["life"] > 0.0 and (p["p"] as Vector2).y < PH + 20.0)
	while parts.size() < int(cfg["particles"]) and anims.has("particle"):
		_spawn_part(false)
	var wr: Array = cfg["water"]
	if wr.size() == 4 and rng.randf() < delta * 4.0:
		sparks.append({"x": wr[0] + rng.randf() * wr[2], "y": wr[1] + rng.randf() * wr[3],
			"age": 0.0, "dur": rng.randf_range(0.5, 0.9)})
	for s in sparks:
		s["age"] += delta
	sparks = sparks.filter(func(s): return s["age"] < s["dur"])
	if not mover.is_empty():
		var m: Dictionary = cfg["mover"]
		mover["x"] += float(m["speed"]) * float(mover["dir"]) * delta
		if mover["x"] > PW + 80.0:
			mover["x"] = -80.0
		elif mover["x"] < -80.0:
			mover["x"] = PW + 80.0

func _spawn_bird(anywhere: bool) -> void:
	if not anims.has("bird"):
		return
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var x := rng.randf_range(0.0, PW) if anywhere else (-40.0 if dir > 0.0 else PW + 40.0)
	birds.append({"x": x, "y": rng.randf_range(40.0, 170.0), "v": dir * rng.randf_range(22.0, 38.0),
		"ph": rng.randf() * TAU, "s": rng.randf_range(0.35, 0.55)})

func _spawn_part(anywhere: bool) -> void:
	if not anims.has("particle"):
		return
	var wind := float(cfg["wind"])
	var arr: Array = anims["particle"]
	var p := Vector2(rng.randf_range(0.0, PW), rng.randf_range(-20.0, PH * 0.9) if anywhere else -20.0)
	if not anywhere and rng.randf() < 0.5:
		# half come in from the side the wind blows from
		p = Vector2(PW + 20.0 if wind < 0.0 else -20.0, rng.randf_range(0.0, PH * 0.6))
	parts.append({"p": p, "v": Vector2(wind * rng.randf_range(12.0, 30.0), rng.randf_range(10.0, 22.0)),
		"r": rng.randf() * TAU, "rv": rng.randf_range(-1.5, 1.5), "tex": arr[rng.randi() % arr.size()],
		"s": rng.randf_range(0.22, 0.4), "life": rng.randf_range(14.0, 24.0)})

# ---------- drawing ----------

var _s := 1.0
var _o := Vector2.ZERO

func _sway(d: float) -> Vector2:
	return Vector2(sin(t * 0.13) * 9.0, sin(t * 0.09 + 1.0) * 2.5) * d

## draw a texture at picture position p (top-left), scale sc, layer depth d
func _put(tex: Texture2D, p: Vector2, sc: float, d: float, flip := false, rot := 0.0, alpha := 1.0) -> void:
	var sz := tex.get_size() * sc * _s
	var at := _o + (p + _sway(d)) * _s
	var mod := Color(1, 1, 1, alpha)
	if flip or rot != 0.0:
		draw_set_transform(at + sz * 0.5, rot, Vector2(-1.0 if flip else 1.0, 1.0))
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect(tex, Rect2(at, sz), false, mod)

func _frame(nm: String, rate: float, ph: float) -> Texture2D:
	var arr: Array = anims[nm]
	return arr[int(floor(t * rate + ph)) % arr.size()]

func _draw() -> void:
	if flat != null:
		var s0 := maxf(size.x / flat.get_width(), size.y / flat.get_height())
		var sz := flat.get_size() * s0
		draw_texture_rect(flat, Rect2((size - sz) * 0.5, sz), false)
		return
	_s = maxf(size.x / PW, size.y / PH) * OVER
	_o = size * 0.5 - Vector2(PW, PH) * 0.5 * _s
	if layers.has("sky"):
		_put(layers["sky"], Vector2(0, float(cfg["sky_y"])), 1.0, DEPTH["sky"])
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#e8b070"))
	_sun()
	for c in clouds:
		_put(c["tex"], Vector2(c["x"], c["y"]), float(cfg["cloud_s"]), DEPTH["clouds"])
	_layer("far")
	for b in birds:
		var tex := _frame("bird", 9.0, float(b["ph"]))
		_put(tex, Vector2(b["x"], b["y"]), float(b["s"]), DEPTH["far"], float(b["v"]) < 0.0)
	_layer("mid")
	_sparkles()
	_layer("near")
	for p in parts:
		var fade := clampf(float(p["life"]) / 2.0, 0.0, 1.0)
		_put(p["tex"], p["p"], float(p["s"]), 1.2, false, float(p["r"]), fade)

func _layer(n: String) -> void:
	if layers.has(n):
		_put(layers[n], Vector2.ZERO, 1.0, DEPTH[n])
	# flags, torches... standing on this layer
	var i := 0
	for f in cfg["fx"]:
		i += 1
		if String(f.get("layer", "mid")) != n or not anims.has(String(f["a"])):
			continue
		var tex := _frame(String(f["a"]), float(f.get("fps", 8.0)), i * 1.7)
		var sc := float(f.get("s", 1.0))
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		_put(tex, Vector2(float(f["x"]) - w * 0.5, float(f["y"]) - h), sc, DEPTH[n], bool(f.get("flip", false)))
	var m: Dictionary = cfg["mover"]
	if not mover.is_empty() and String(m.get("layer", "mid")) == n:
		var tex := _frame("mover", float(m.get("fps", 2.0)), 0.0)
		var sc := float(m.get("s", 0.6))
		var bob := sin(t * 1.4) * 1.2
		_put(tex, Vector2(float(mover["x"]) - tex.get_width() * sc * 0.5, float(m["y"]) - tex.get_height() * sc + bob),
			sc, DEPTH[n], float(mover["dir"]) < 0.0)

func _sun() -> void:
	var sn: Array = cfg["sun"]
	if sn.size() < 3:
		return
	var c := _o + (Vector2(sn[0], sn[1]) + _sway(DEPTH["sky"])) * _s
	var r := float(sn[2]) * _s * (1.0 + 0.04 * sin(t * 0.7))
	for i in 7:
		var k := 1.0 - i / 7.0
		draw_circle(c, r * k, Color(1.0, 0.85, 0.55, 0.045))

func _sparkles() -> void:
	for s in sparks:
		var k := float(s["age"]) / float(s["dur"])
		var p := Vector2(s["x"], s["y"])
		if anims.has("sparkle"):
			var arr: Array = anims["sparkle"]
			var tex: Texture2D = arr[mini(int(k * arr.size()), arr.size() - 1)]
			_put(tex, p - tex.get_size() * 0.25, 0.5, DEPTH["mid"])
		else:
			# a tiny four-point star when the sheet has none
			var c := _o + (p + _sway(DEPTH["mid"])) * _s
			var r := sin(k * PI) * 4.0 * _s
			var col := Color(1.0, 0.95, 0.8, sin(k * PI))
			draw_line(c - Vector2(r, 0), c + Vector2(r, 0), col, maxf(1.0, _s * 0.8))
			draw_line(c - Vector2(0, r), c + Vector2(0, r), col, maxf(1.0, _s * 0.8))
