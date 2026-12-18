class_name StoryBg
extends Control
## A story place drawn alive (Yahya, Dec 17): Gemini layers sky / clouds / far / mid /
## near cut by tools/story_bg_from_gemini.py into assets/art/story/<place>/, each
## sliding with the slow camera at its own depth, plus the place's Gemini effect
## sheet: waving flags and fires at fixed spots (StoryData.BGS[place].fx), birds
## crossing, drifting particles, twinkles and one slow "mover".
## A place without layers shows its single picture assets/art/story/<place>.png,
## or a coloured sky + ground until any art is in.

const PIC := Vector2(960, 540)     # layer picture size (game picture pixels)
const OVER := 1.12                 # layers are drawn larger so the camera can drift
const DEPTH := {"sky": 0.08, "clouds": 0.15, "far": 0.3, "mid": 0.6, "near": 1.0}
const FPS := {"flag": 9.0, "torch": 11.0, "bird": 10.0, "sparkle": 8.0, "mover": 8.0}

var place := ""
var info: Dictionary = {}          # StoryData.BGS[place]
var data: Dictionary = {}          # StoryBgData.D[place]
var dir := ""
var t := 0.0
var cam := 0.0                     # camera x drift in screen px (set by the scene)
var zoom := 1.0
var layers := {}                   # name -> TextureRect
var frames := {}                   # anim name -> [Texture2D]
var clouds: Array = []             # [{tex, x, y}]
var fx_c: Control                  # effects over the near layer
var parts: Array = []              # drifting particles {p, v, i, l}
var birds: Array = []              # {x, y, v, s, ph}
var bird_wait := 2.0
var mover := {}                    # {x, y, v}
var mover_wait := 3.0
var night := false

func setup(id: String) -> void:
	place = id
	info = StoryData.BGS.get(id, {})
	dir = "res://assets/art/story/%s/" % id
	var d = StoryBgData.D.get(id, {})
	data = d if d is Dictionary else {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.connect(_draw_plain)
	var names: Array = data.get("layers", [])
	if names.is_empty():
		var single := "res://assets/art/story/%s.png" % place
		if ResourceLoader.exists(single):
			_layer("far", load(single))   # one picture: a gentle drift only
	else:
		for n in ["sky", "clouds", "far", "mid", "near"]:
			if n == "clouds":
				_cloud_layer()
				continue
			if not n in names:
				continue
			var p: String = dir + n + (".jpg" if n == "sky" else ".png")
			if ResourceLoader.exists(p):
				_layer(n, load(p))
	for a in data.get("anims", {}):
		var list: Array = []
		for i in int(data["anims"][a]):
			var p2 := dir + "%s_%d.png" % [a, i]
			if ResourceLoader.exists(p2):
				list.append(load(p2))
		if not list.is_empty():
			frames[a] = list
	fx_c = Control.new()
	fx_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_c.draw.connect(_draw_fx)
	add_child(fx_c)
	var cfg: Dictionary = info.get("life", {})
	for i in int(cfg.get("particles", 0)):
		parts.append(_new_part(true))

func has_art() -> bool:
	return not layers.is_empty()

func _layer(n: String, tex: Texture2D) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_meta("depth", float(DEPTH.get(n, 1.0)))
	add_child(r)
	layers[n] = r

func _cloud_layer() -> void:
	var where: Array = data.get("clouds", [])
	# Gemini spreads the clouds over the whole sheet: bring them up into the sky band
	var band: Array = info.get("life", {}).get("cloud_y", [10, 200])
	for i in where.size():
		var p := dir + "cloud_%d.png" % i
		if ResourceLoader.exists(p):
			var y := float(band[0]) + float(where[i][1]) / PIC.y * (float(band[1]) - float(band[0]))
			clouds.append({"tex": load(p), "x": float(where[i][0]), "y": y, "v": 4.0 + 3.0 * randf()})
	if not clouds.is_empty():
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_meta("depth", DEPTH["clouds"])
		c.draw.connect(_draw_clouds.bind(c))
		add_child(c)
		layers["clouds"] = c

## Screen size and the scale of one layer picture pixel.
func _k() -> float:
	return size.x * OVER / PIC.x

func _process(delta: float) -> void:
	t += delta
	var vs := size
	for n in layers:
		var r: Control = layers[n]
		var dp := float(r.get_meta("depth"))
		r.size = vs * OVER
		r.pivot_offset = r.size * 0.5
		var z := 1.0 + (zoom - 1.0) * (0.4 + 0.6 * dp)
		r.scale = Vector2(z, z)
		r.position = Vector2(-vs.x * (OVER - 1.0) * 0.5 + cam * dp, -vs.y * (OVER - 1.0) * 0.5)
	for c in clouds:
		c["x"] = fposmod(float(c["x"]) + float(c["v"]) * delta, PIC.x + 300.0)
	if layers.has("clouds"):
		layers["clouds"].queue_redraw()
	_life(delta)
	fx_c.queue_redraw()
	if layers.is_empty():
		queue_redraw()

# ---------------- life ----------------
func _new_part(anywhere: bool) -> Dictionary:
	var cfg: Dictionary = info.get("life", {})
	var area: Array = cfg.get("p_area", [0, 300, 960, 240])
	var v: Array = cfg.get("p_vel", [40, 0])
	var p := Vector2(area[0] + randf() * area[2], area[1] + randf() * area[3])
	var vel := Vector2(float(v[0]), float(v[1])) * (0.6 + 0.8 * randf())
	if not anywhere:
		# enter from the side the wind comes from (or top/bottom when it falls/rises)
		if absf(vel.x) >= absf(vel.y):
			p.x = area[0] - 10.0 if vel.x > 0 else area[0] + area[2] + 10.0
		else:
			p.y = area[1] - 10.0 if vel.y > 0 else area[1] + area[3] + 10.0
	return {"p": p, "v": vel, "i": randi(), "l": 0.0, "w": randf() * TAU}

func _life(delta: float) -> void:
	var cfg: Dictionary = info.get("life", {})
	var area: Array = cfg.get("p_area", [0, 300, 960, 240])
	for i in parts.size():
		var q: Dictionary = parts[i]
		q["p"] = q["p"] + q["v"] * delta + Vector2(0, sin(t * 2.0 + q["w"]) * 6.0 * delta)
		q["l"] = q["l"] + delta
		var p: Vector2 = q["p"]
		if p.x < area[0] - 20 or p.x > area[0] + area[2] + 20 or p.y < area[1] - 20 or p.y > area[1] + area[3] + 20:
			parts[i] = _new_part(false)
	# birds: a small flock now and then
	if frames.has("bird") and bool(cfg.get("birds", true)):
		bird_wait -= delta
		if bird_wait <= 0.0 and birds.is_empty():
			bird_wait = 7.0 + randf() * 8.0
			var left := randf() < 0.5
			var y := float(cfg.get("bird_y", 120)) + randf() * 60.0
			for j in 2 + randi() % 3:
				birds.append({"x": (-40.0 - j * 34.0) if left else (PIC.x + 40.0 + j * 34.0), "y": y + randf() * 30.0,
					"v": (60.0 + randf() * 20.0) * (1.0 if left else -1.0), "s": 0.6 + randf() * 0.3, "ph": randf() * 3.0})
		for b in birds:
			b["x"] = float(b["x"]) + float(b["v"]) * delta
			b["y"] = float(b["y"]) + sin(t * 1.5 + float(b["ph"])) * 4.0 * delta
		birds = birds.filter(func(b): return float(b["x"]) > -200.0 and float(b["x"]) < PIC.x + 200.0)
	# one slow mover crossing (a falcon, a boat, a shooting star...)
	if frames.has("mover") and cfg.has("mover"):
		var m: Dictionary = cfg["mover"]
		if mover.is_empty():
			mover_wait -= delta
			if mover_wait <= 0.0:
				var dirx := float(m.get("dir", 1.0))
				mover = {"x": -80.0 if dirx > 0 else PIC.x + 80.0, "y": float(m.get("y", 150)), "v": float(m.get("speed", 30)) * dirx,
					"vy": float(m.get("fall", 0.0))}
		else:
			mover["x"] = float(mover["x"]) + float(mover["v"]) * delta
			mover["y"] = float(mover["y"]) + float(mover["vy"]) * delta
			if float(mover["x"]) < -120.0 or float(mover["x"]) > PIC.x + 120.0:
				mover = {}
				mover_wait = float(m.get("wait", 6.0)) + randf() * 4.0

# ---------------- drawing ----------------
## A point of a layer picture (0..960 x 0..540) on the screen, with that layer's drift.
func _at(p: Vector2, layer := "near") -> Vector2:
	var r: Control = layers.get(layer, layers.get("near", layers.get("far")))
	if r == null:
		return p * size.x / PIC.x
	return r.get_transform() * (p * r.size.x / PIC.x)

func _lscale(layer := "near") -> float:
	var r: Control = layers.get(layer, layers.get("near", layers.get("far")))
	return (r.size.x / PIC.x) * r.scale.x if r != null else size.x / PIC.x

func _blit(tex: Texture2D, center_bottom: Vector2, s: float, flip := false, mod := Color.WHITE) -> void:
	var sz := tex.get_size() * s
	var rc := Rect2(center_bottom - Vector2(sz.x * 0.5, sz.y), sz)
	if flip:
		rc = Rect2(rc.position + Vector2(sz.x, 0), Vector2(-sz.x, sz.y))
	fx_c.draw_texture_rect(tex, rc, false, mod)

func _frame(a: String, ph := 0.0) -> Texture2D:
	var list: Array = frames.get(a, [])
	if list.is_empty():
		return null
	return list[int((t + ph) * float(FPS.get(a, 9.0))) % list.size()]

func _draw_fx() -> void:
	if frames.is_empty():
		return
	var cfg: Dictionary = info.get("life", {})
	# twinkles (stars, glints on water) at fixed random spots
	if frames.has("sparkle"):
		var ar: Array = cfg.get("s_area", [0, 40, 960, 200])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(place)
		var lay := String(cfg.get("s_layer", "sky"))
		for i in int(cfg.get("sparkles", 10)):
			var p := Vector2(ar[0] + rng.randf() * ar[2], ar[1] + rng.randf() * ar[3])
			var ph := rng.randf() * 5.0
			var on := fposmod(t * 0.6 + ph, 3.0) < 1.0
			if on:
				var tx := _frame("sparkle", ph)
				_blit(tx, _at(p, lay), _lscale(lay) * float(cfg.get("s_scale", 0.6)))
	# fixed flags / fires: [kind, x, y, scale, layer, flip]
	for f in info.get("fx", []):
		var tx2 := _frame(String(f[0]), float(f[1]) * 0.013)
		if tx2 != null:
			var lay2 := String(f[4]) if f.size() > 4 else "near"
			var al := float(f[6]) if f.size() > 6 else 1.0
			_blit(tx2, _at(Vector2(f[1], f[2]), lay2), _lscale(lay2) * float(f[3]), f.size() > 5 and bool(f[5]), Color(1, 1, 1, al))
	# mover
	if not mover.is_empty() and frames.has("mover"):
		var m: Dictionary = cfg["mover"]
		var lay3 := String(m.get("layer", "far"))
		_blit(_frame("mover"), _at(Vector2(mover["x"], mover["y"]), lay3), _lscale(lay3) * float(m.get("s", 0.7)), float(mover["v"]) < 0.0)
	# birds
	for b in birds:
		_blit(_frame("bird", float(b["ph"])), _at(Vector2(b["x"], b["y"]), "mid"), _lscale("mid") * float(b["s"]) * 0.5, float(b["v"]) < 0.0)
	# drifting particles (front, over the near layer)
	var pl: Array = frames.get("particle", [])
	if not pl.is_empty():
		var a := float(cfg.get("p_alpha", 0.85))
		for q in parts:
			var tex: Texture2D = pl[int(q["i"]) % pl.size()]
			_blit(tex, _at(q["p"], "near"), _lscale("near") * float(cfg.get("p_scale", 0.6)), false, Color(1, 1, 1, a))

func _draw_clouds(c: Control) -> void:
	var r: Control = layers["clouds"]
	var k := r.size.x / PIC.x if r.size.x > 0 else size.x * OVER / PIC.x
	var cs := float(info.get("life", {}).get("cloud_s", 1.0))
	for cl in clouds:
		var tex: Texture2D = cl["tex"]
		c.draw_texture_rect(tex, Rect2(Vector2(float(cl["x"]) - 150.0, float(cl["y"])) * k, tex.get_size() * k * cs), false)

## No art yet: the place's colours as a sky gradient and a ground strip.
func _draw_plain() -> void:
	if not layers.is_empty():
		return
	var vs := size
	var fl := 0.74   # = the scene's floor line
	var cols: Array = info.get("sky", ["#6fa8dc", "#f6e2b4"])
	var a := Color(String(cols[0]))
	var b := Color(String(cols[1]))
	var n := 24
	for i in n:
		draw_rect(Rect2(0, vs.y * fl * i / n, vs.x, vs.y * fl / n + 1.0), a.lerp(b, float(i) / (n - 1)))
	draw_rect(Rect2(0, vs.y * fl, vs.x, vs.y * (1.0 - fl)), Color(String(info.get("ground", "#a08060"))))
	draw_rect(Rect2(0, vs.y * fl, vs.x, 3), Color(0, 0, 0, 0.18))
