class_name TitleScene
extends Control
## The living title screen: the key art split into depth layers that move
## on their own, plus small animated details (clouds, birds, flags, smoke,
## waterfall, water sparkles, lantern glow, fireflies).
##
## Layers come from Yahya's Gemini art, cut from flat green by
## tools/title_layers_from_gemini.py into assets/art/title_layers/:
##   L1_sky.png  L3_mountains.png  L4_castle.png  L5_village.png  L6_hero.png
##   cloud_0.png .. cloud_N.png (separate clouds that drift)
## Every layer is the same size as the reference picture (REF), so they
## stack lined up. Until the layers exist, the single title_bg.jpg is drawn
## and only the procedural details move on top of it.

const REF := Vector2(752, 1344)          # size of the reference key art
const DIR := "res://assets/art/title_layers/"
# layer file, how far it sways (px in REF space), how much it breathes (zoom)
const LAYERS := [
	["L1_sky", 2.0, 0.000],
	["L3_mountains", 5.0, 0.002],
	["L4_castle", 9.0, 0.004],
	["L5_village", 13.0, 0.006],
	["L6_hero", 20.0, 0.010],
]
# where things are in the reference picture
const SUN := Vector2(620, 600)
const FLAGS := [Vector2(116, 448), Vector2(224, 532), Vector2(40, 536)]   # pole tops
const CHIMNEYS := [Vector2(712, 812), Vector2(512, 836), Vector2(566, 858), Vector2(362, 860)]
const FALLS := Rect2(92, 852, 38, 80)         # waterfall sheet
const FALLS_POOL := Vector2(112, 934)
const LAKE := Rect2(470, 776, 110, 14)
const RIVER := Rect2(20, 990, 190, 60)
const GLOWS := [   # lanterns and lit windows: centre, radius, strength
	[Vector2(685, 1022), 34.0, 0.55], [Vector2(512, 946), 16.0, 0.4],
	[Vector2(626, 922), 12.0, 0.3], [Vector2(656, 922), 12.0, 0.3],
	[Vector2(228, 708), 14.0, 0.3], [Vector2(262, 712), 10.0, 0.25],
]
const SKY_BAND := 700.0                  # clouds and birds stay above this line

var t := 0.0
var _base: Texture2D
var _layers: Array = []                  # [Texture2D, sway, breathe]
var _cloud_tex: Array = []
var _clouds: Array = []                  # {x, y, spd, tex | shape, s, a}
var _smoke: Array = []
var _flies: Array = []
var _birds: Birds
var _glow: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base = load("res://assets/art/title_bg.jpg")
	for l in LAYERS:
		var p: String = DIR + l[0] + ".png"
		if ResourceLoader.exists(p):
			_layers.append([load(p), l[1], l[2]])
	if _layers.size() < LAYERS.size():
		_layers.clear()                  # half a set would not line up: use the single picture
	for i in 12:
		var p := DIR + "cloud_%d.png" % i
		if ResourceLoader.exists(p):
			_cloud_tex.append(load(p))
	_glow = _make_glow()
	# drifting clouds only once Gemini's separate clouds exist: drawn ones
	# would sit badly on top of the clouds painted into the single picture
	for i in (6 if not _cloud_tex.is_empty() else 0):
		_clouds.append(_new_cloud(randf() * REF.x))
	_birds = Birds.new(Rect2(0, 330, REF.x, 260), 2.0, 4)
	for i in 26:
		_flies.append(_new_fly(true))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	for c in _clouds:
		c["x"] += c["spd"] * delta
		if c["x"] - c["w"] > REF.x + 20.0:
			var n := _new_cloud(-1.0)
			c.merge(n, true)
	_birds.update(delta)
	# smoke puffs rise, drift with the wind and fade
	for ch in CHIMNEYS.size():
		if randf() < delta * (3.0 if ch == 0 else 1.6):
			_smoke.append({"p": CHIMNEYS[ch] + Vector2(randf_range(-2, 2), 0), "age": 0.0,
				"life": randf_range(2.6, 3.8) * (1.3 if ch == 0 else 0.8), "s": 3.0 if ch == 0 else 2.0})
	for i in range(_smoke.size() - 1, -1, -1):
		var s: Dictionary = _smoke[i]
		s["age"] += delta
		s["p"] += Vector2(5.0 + s["age"] * 2.5, -11.0) * delta * s["s"] * 0.5
		if s["age"] > s["life"]:
			_smoke.remove_at(i)
	for f in _flies:
		f["ph"] += delta * f["rate"]
		f["p"] += Vector2(f["vx"] + sin(f["ph"] * 0.7) * 6.0, f["vy"] + cos(f["ph"] * 0.5) * 4.0) * delta
		if f["p"].y < 780 or f["p"].x < -10 or f["p"].x > REF.x + 10:
			f.merge(_new_fly(false), true)
	queue_redraw()

func _draw() -> void:
	var k := maxf(size.x / REF.x, size.y / REF.y)
	var off := (size - REF * k) * 0.5
	draw_set_transform(off, 0.0, Vector2(k, k))
	if _layers.is_empty():
		draw_texture_rect(_base, Rect2(Vector2.ZERO, REF), false)
		_draw_sun()
		_draw_clouds()
		_draw_birds()
		_draw_flags()
		_draw_falls()
		_draw_water()
		_draw_smoke()
		_draw_glows()
		_draw_flies()
	else:
		# back to front, each layer swaying a little more than the one behind
		_draw_layer(0)
		_draw_sun()
		_draw_clouds()
		_draw_birds()
		_draw_layer(1)
		_draw_water()
		_draw_layer(2)
		_draw_flags()
		_draw_falls()
		_draw_layer(3)
		_draw_smoke()
		_draw_glows()
		_draw_layer(4)
		_draw_flies()
	draw_set_transform(Vector2.ZERO)

# ---------- layers ----------
func _sway(i: int) -> Vector2:
	if _layers.is_empty():
		return Vector2.ZERO
	var a: float = _layers[i][1]
	return Vector2(sin(t * 0.25) * a, sin(t * 0.18 + 1.0) * a * 0.25)

func _draw_layer(i: int) -> void:
	var l: Array = _layers[i]
	var z: float = 1.0 + l[2] * (1.0 + sin(t * 0.3))
	var sz: Vector2 = REF * z
	draw_texture_rect(l[0], Rect2((REF - sz) * 0.5 + _sway(i), sz), false)

# ---------- sky ----------
func _draw_sun() -> void:
	var pulse := 0.5 + 0.5 * sin(t * 1.1)
	draw_texture_rect(_glow, Rect2(SUN - Vector2(150, 150), Vector2(300, 300)), false, Color(1.0, 0.82, 0.45, 0.22 + 0.08 * pulse))
	draw_texture_rect(_glow, Rect2(SUN - Vector2(62, 62), Vector2(124, 124)), false, Color(1.0, 0.95, 0.7, 0.25 + 0.1 * pulse))

func _new_cloud(x0: float) -> Dictionary:
	var c := {"y": randf_range(30, SKY_BAND - 200), "spd": randf_range(4.0, 9.0), "a": randf_range(0.75, 0.95)}
	if not _cloud_tex.is_empty():
		var tex: Texture2D = _cloud_tex[randi() % _cloud_tex.size()]
		c["tex"] = tex
		c["w"] = tex.get_width()
	else:
		# a pixel cloud: round clusters, biggest in the middle, flat bottom
		var n := randi_range(4, 7)
		var w := 0.0
		var blobs: Array = []
		for i in n:
			var mid := 1.0 - absf(float(i) / (n - 1) - 0.5) * 1.4
			var r := randf_range(9, 13) + mid * 14.0
			blobs.append(Vector2(w + r, r))
			w += r * randf_range(1.0, 1.35)
		c["tex"] = _pixel_cloud(blobs, w + 20.0)
		c["w"] = w + 20.0
		c["a"] = randf_range(0.5, 0.7)
		c["spd"] = randf_range(5.0, 10.0)
	c["x"] = x0 if x0 >= 0.0 else -c["w"] - randf() * 160.0
	return c

func _draw_clouds() -> void:
	for c in _clouds:
		var at := Vector2(floorf(c["x"]), floorf(c["y"])) + _sway(0) * 1.5
		draw_texture(c["tex"], at - Vector2(c["w"], 0), Color(1, 1, 1, c["a"]))

## Drawn once into a texture: round clusters, biggest in the middle, flat
## bottom. Dawn palette (light from the sun below): purple top, pink middle,
## gold rim along the bottom. Each cloud pixel is 4x4.
func _pixel_cloud(blobs: Array, w: float) -> Texture2D:
	var px := 4
	var base := 0.0
	for b in blobs:
		base = maxf(base, b.y * 2.0)
	var img := Image.create(int(w / px) + 2, int(base / px) + 2, false, Image.FORMAT_RGBA8)
	var top := Color("#c27ab0")
	var mid := Color("#f0909a")
	var rim := Color("#ffc46b")
	for gy in img.get_height():
		for gx in img.get_width():
			var p := Vector2(gx * px + px * 0.5, gy * px + px * 0.5)
			if p.y > base:
				continue
			for b in blobs:
				var c := Vector2(b.x, base - b.y)
				if p.distance_to(c) <= b.y:
					var f := p.y / base
					img.set_pixel(gx, gy, top if f < 0.45 else (mid if f < 0.82 else rim))
					break
	img.resize(img.get_width() * px, img.get_height() * px, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _draw_birds() -> void:
	var sil := [Color("#3b2440"), Color("#55304f"), Color("#6a3c5c"), Color("#3b2440")]
	for b in _birds.birds:
		var f := 3 if b["glide"] > 0.0 else int(b["ph"]) % 8
		Birds.draw_bird(self, Vector2(floorf(b["x"]), floorf(b["y"])), f, b["dir"], sil, 2.0)

# ---------- castle ----------
func _draw_flags() -> void:
	var sw := _sway(2)
	for i in FLAGS.size():
		var pole: Vector2 = FLAGS[i] + sw
		var px := 2.0
		var w := 14 if i == 0 else 11
		var h := 8 if i == 0 else 6
		for cx in w:
			var wave := sin(t * 6.0 - cx * 0.55 + i * 1.7) * (cx / float(w)) * 2.4
			for cy in h:
				var col := Color("#c4262e")
				if cy == 0 or cx == w - 1:
					col = Color("#e04a3c")
				if cy == h - 1:
					col = Color("#8a1a26")
				if absf(cx - w * 0.45) < 1.6 and absf(cy - h * 0.5) < 1.6:
					col = Color("#f2c14e")   # gold emblem
				draw_rect(Rect2(pole + Vector2(cx * px + 2.0, floorf(cy * px + wave)), Vector2(px, px)), col)
		draw_rect(Rect2(pole + Vector2(0, -2), Vector2(2, 22 if i == 0 else 18)), Color("#4a3428"))

func _draw_falls() -> void:
	var sw := _sway(2)
	# light streaks sliding down the water
	for i in 9:
		var x := FALLS.position.x + 3.0 + i * (FALLS.size.x - 6.0) / 8.0
		var len := 10.0 + (i % 3) * 5.0
		var y := fmod(t * (70.0 + (i % 4) * 12.0) + i * 23.0, FALLS.size.y + len) - len
		var r := Rect2(Vector2(x, FALLS.position.y + maxf(y, 0.0)) + sw, Vector2(2, minf(len, FALLS.size.y - y)))
		if r.size.y > 0:
			draw_rect(r, Color(1, 1, 1, 0.55))
	# foam at the bottom
	for i in 10:
		var a := t * 3.0 + i * 1.3
		var p := FALLS_POOL + sw + Vector2(sin(a) * 16.0 + (i - 5) * 3.0, -absf(sin(a * 1.7)) * 6.0)
		draw_rect(Rect2(p.snapped(Vector2(2, 2)), Vector2(3, 3)), Color(1, 1, 1, 0.6 * (0.5 + 0.5 * cos(a))))

# ---------- water ----------
func _draw_water() -> void:
	for rr in [[LAKE, 6, _sway(1)], [RIVER, 10, _sway(2)]]:
		var r: Rect2 = rr[0]
		for i in rr[1]:
			var ph: float = t * 1.6 + i * 2.39
			var a := maxf(sin(ph), 0.0)
			if a <= 0.05:
				continue
			var p: Vector2 = r.position + Vector2(fmod(i * 37.0 + floorf(ph / TAU) * 53.0, r.size.x), fmod(i * 11.0, r.size.y)) + rr[2]
			draw_rect(Rect2(p.snapped(Vector2(2, 2)), Vector2(6, 2)), Color(1.0, 0.93, 0.7, 0.7 * a))

# ---------- village ----------
func _draw_smoke() -> void:
	var sw := _sway(3)
	for s in _smoke:
		var f: float = s["age"] / s["life"]
		var r: float = (2.0 + f * 7.0) * s["s"] * 0.5
		var a := (1.0 - f) * 0.55 * minf(s["age"] * 3.0, 1.0)
		var c := Color("#e9dbe6").lerp(Color("#b79ab8"), f)
		var p: Vector2 = (s["p"] + sw).snapped(Vector2(2, 2))
		draw_rect(Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6)), Color(c, a))
		draw_rect(Rect2(p - Vector2(r * 0.6, r * 1.2), Vector2(r * 1.2, r * 2.4)), Color(c, a))

func _draw_glows() -> void:
	var sw := _sway(3)
	for i in GLOWS.size():
		var g: Array = GLOWS[i]
		var fl := 0.8 + 0.12 * sin(t * 7.0 + i * 2.1) + 0.08 * sin(t * 13.0 + i)
		var r: float = g[1] * (0.95 + 0.08 * sin(t * 3.0 + i))
		draw_texture_rect(_glow, Rect2(g[0] + sw - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.75, 0.35, g[2] * fl))

# ---------- foreground ----------
func _new_fly(anywhere: bool) -> Dictionary:
	var p := Vector2(randf() * REF.x, randf_range(840, REF.y) if anywhere else REF.y + 6.0)
	return {"p": p, "vx": randf_range(-6, 6), "vy": randf_range(-14, -6), "ph": randf() * TAU,
		"rate": randf_range(2.0, 4.0), "kind": randi() % 3}

func _draw_flies() -> void:
	for f in _flies:
		var a := 0.5 + 0.5 * sin(f["ph"] * 2.0)
		var p: Vector2 = f["p"].snapped(Vector2(2, 2))
		if f["kind"] == 0:
			# firefly: soft glow and a bright pixel
			draw_texture_rect(_glow, Rect2(p - Vector2(7, 7), Vector2(14, 14)), false, Color(1.0, 0.9, 0.4, 0.5 * a))
			draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 0.97, 0.7, 0.6 + 0.4 * a))
		else:
			# drifting pollen / petal
			var c := Color("#ffd9a0") if f["kind"] == 1 else Color("#f6a6c1")
			draw_rect(Rect2(p, Vector2(2 + (1 if sin(f["ph"]) > 0 else 0), 2)), Color(c, 0.75))

func _make_glow() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex
