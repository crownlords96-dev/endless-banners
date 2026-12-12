## 9-slice and 3-slice frames for the glass UI (technique from Yahya's
## 9-slice tutorial sheet; the art is ours, drawn by tools/draw_frames.py).
##
##  * Nine: 4 detailed corners + edges TILED (never stretched) + a plain
##    middle that is stretched (it has almost no detail, so that is safe).
##  * Edge tiles come in variants picked at random per tile. The pick is
##    seeded by the box size, so a box looks the same on every redraw.
##  * Windows carry a header (crown crest) and a footer (mint gem) and can be
##    animated: a glint runs along the rim and the corner gems twinkle.
##  * Three: left cap + tiled middle + right cap, for title banners, bar
##    frames and dividers.
## Pixels are drawn at SCALE x so they stay crisp, chunky pixel art.
class_name Frames

const SCALE := 2.0
const TEX_PATH := "res://assets/art/ui/frames.png"

static var _tex: Texture2D

static func tex() -> Texture2D:
	if _tex == null:
		_tex = load(TEX_PATH)
	return _tex

## Variant pick for tile i: the plain tile most of the time, a detailed
## variant now and then (too many details make the edge noisy).
static func pick(seed: int, side: int, i: int, n: int) -> int:
	if n <= 1:
		return 0
	var h: int = abs(hash(Vector3i(seed, side, i)))
	if h % 100 < 58:
		return 0
	return 1 + (h / 100) % (n - 1)

static func blit(ci: RID, dst: Rect2, src: Rect2, mod := Color.WHITE) -> void:
	RenderingServer.canvas_item_add_texture_rect_region(ci, dst, tex().get_rid(), src, mod)


class Nine extends StyleBox:
	var key := "win"        # "win" or "card" (prefix in FrameData.R)
	var m := 10.0           # corner size / edge thickness, art pixels
	var t := 8.0            # edge tile length, art pixels
	var deco := false       # crest on top, gem at the bottom
	var anim := false       # rim glint + gem twinkle (owner must redraw)
	var tint := Color.WHITE

	func _draw(ci: RID, rect: Rect2) -> void:
		var s := Frames.SCALE
		var R: Dictionary = FrameData.R
		var p := rect.position.round()
		var w := roundf(rect.size.x)
		var h := roundf(rect.size.y)
		var mm := m * s
		if w < mm * 2.0 or h < mm * 2.0:
			return
		var seed := int(w) * 7919 + int(h) * 104729
		# middle: stretch the plain glass (low detail -> stretching is fine)
		var e0: Rect2 = R[key + ".t"][0]
		var fill_src := Rect2(e0.position.x, e0.position.y + m - 1.0, 1, 1)
		Frames.blit(ci, Rect2(p + Vector2(mm, mm), Vector2(w - mm * 2.0, h - mm * 2.0)), fill_src, tint)
		# edges: tiled, last tile cut to fit
		var ts := t * s
		var x := mm
		var i := 0
		while x < w - mm - 0.5:
			var ln := minf(ts, w - mm - x)
			var top: Rect2 = R[key + ".t"][Frames.pick(seed, 0, i, R[key + ".t"].size())]
			var bot: Rect2 = R[key + ".b"][Frames.pick(seed, 2, i, R[key + ".b"].size())]
			Frames.blit(ci, Rect2(p + Vector2(x, 0), Vector2(ln, mm)), Rect2(top.position, Vector2(ln / s, m)), tint)
			# bottom tiles were rotated 180 degrees: take the cut from the right
			Frames.blit(ci, Rect2(p + Vector2(x, h - mm), Vector2(ln, mm)), Rect2(bot.position + Vector2(t - ln / s, 0), Vector2(ln / s, m)), tint)
			x += ts
			i += 1
		var yy := mm
		i = 0
		while yy < h - mm - 0.5:
			var ln := minf(ts, h - mm - yy)
			var lf: Rect2 = R[key + ".l"][Frames.pick(seed, 3, i, R[key + ".l"].size())]
			var rg: Rect2 = R[key + ".r"][Frames.pick(seed, 1, i, R[key + ".r"].size())]
			Frames.blit(ci, Rect2(p + Vector2(0, yy), Vector2(mm, ln)), Rect2(lf.position + Vector2(0, t - ln / s), Vector2(m, ln / s)), tint)
			Frames.blit(ci, Rect2(p + Vector2(w - mm, yy), Vector2(mm, ln)), Rect2(rg.position, Vector2(m, ln / s)), tint)
			yy += ts
			i += 1
		# corners: tl, tr, br, bl
		var cs: Array = R[key + ".c"]
		var at := [p, p + Vector2(w - mm, 0), p + Vector2(w - mm, h - mm), p + Vector2(0, h - mm)]
		for k in 4:
			Frames.blit(ci, Rect2(at[k], Vector2(mm, mm)), cs[k], tint)
		if deco:
			var cr: Rect2 = R[key + ".crest"][0]
			var cw := cr.size.x * s
			if w > cw + mm * 3.0:
				Frames.blit(ci, Rect2(p + Vector2(roundf((w - cw) / 2.0 / s) * s, 0), cr.size * s), cr, tint)
			var ft: Rect2 = R[key + ".foot"][0]
			var fw := ft.size.x * s
			if w > fw + mm * 3.0:
				Frames.blit(ci, Rect2(p + Vector2(roundf((w - fw) / 2.0 / s) * s, h - mm), ft.size * s), ft, tint)
		if anim:
			_draw_anim(ci, p, w, h)

	## A soft glint sliding along the top rim, and a twinkle on one corner gem.
	func _draw_anim(ci: RID, p: Vector2, w: float, h: float) -> void:
		var s := Frames.SCALE
		var ms := Time.get_ticks_msec()
		var span := w + 80.0
		var gx := fmod(ms * 0.09, span * 2.2) - 40.0
		if gx < span:
			for k in 6:
				var a := 0.85 - absf(k - 2.5) * 0.25
				var px := roundf((gx + k * s) / s) * s
				if px > m * s and px < w - m * s:
					RenderingServer.canvas_item_add_rect(ci, Rect2(p + Vector2(px, s), Vector2(s, s)), Color(1, 1, 1, a))
					RenderingServer.canvas_item_add_rect(ci, Rect2(p + Vector2(w - px - s, h - s * 2.0), Vector2(s, s)), Color(1, 1, 1, a * 0.6))
		# twinkle: every 1.6 s another corner gem flashes for 0.5 s
		var cycle := ms % 1600
		if cycle < 500:
			var corner := int(ms / 1600) % 4
			var gc: Vector2 = [Vector2(4, 4), Vector2(m - 5, 4), Vector2(m - 5, m - 5), Vector2(4, m - 5)][corner]
			var base: Vector2 = [p, p + Vector2(w - m * s, 0), p + Vector2(w - m * s, h - m * s), p + Vector2(0, h - m * s)][corner]
			var c: Vector2 = base + gc * s
			var a2 := sin(cycle / 500.0 * PI)
			var col := Color(1, 1, 1, a2)
			RenderingServer.canvas_item_add_rect(ci, Rect2(c, Vector2(s, s)), col)
			var r := 1.0 + roundf(a2 * 2.0)
			for d in range(1, int(r) + 1):
				var fade := Color(1, 1, 1, a2 * (1.0 - d * 0.28))
				for v in [Vector2(d, 0), Vector2(-d, 0), Vector2(0, d), Vector2(0, -d)]:
					RenderingServer.canvas_item_add_rect(ci, Rect2(c + (v as Vector2) * s, Vector2(s, s)), fade)


class Three extends StyleBox:
	var key := "ban"        # "ban", "bar" or "div"
	var h := 14.0           # art pixels
	var t := 8.0
	var valign := 0.5       # 0 top, 0.5 centre, 1 bottom of the rect
	var stretch_y := false  # banners grow taller for two-line titles
	var tint := Color.WHITE

	func _draw(ci: RID, rect: Rect2) -> void:
		var s := Frames.SCALE
		var R: Dictionary = FrameData.R
		var hs := h * s
		if stretch_y and rect.size.y > hs + 10.0:
			hs = roundf(rect.size.y)   # wrapped titles: the ribbon grows with the text
		var p := Vector2(roundf(rect.position.x), roundf(rect.position.y + (rect.size.y - hs) * valign))
		var w := roundf(rect.size.x)
		var caps: Array = R[key + ".cap"]
		var cw: float = (caps[0] as Rect2).size.x * s
		if w < cw * 2.0:
			return
		var mids: Array = R[key + ".mid"]
		var seed := int(w) * 31 + int(hs)
		var x := cw
		var i := 0
		var ts := t * s
		while x < w - cw - 0.5:
			var ln := minf(ts, w - cw - x)
			var src: Rect2 = mids[Frames.pick(seed, 0, i, mids.size())]
			Frames.blit(ci, Rect2(p + Vector2(x, 0), Vector2(ln, hs)), Rect2(src.position, Vector2(ln / s, h)), tint)
			x += ts
			i += 1
		Frames.blit(ci, Rect2(p, Vector2(cw, hs)), caps[0], tint)
		Frames.blit(ci, Rect2(p + Vector2(w - cw, 0), Vector2(cw, hs)), caps[1], tint)
		if R.has(key + ".center"):
			var cr: Rect2 = R[key + ".center"][0]
			Frames.blit(ci, Rect2(p + Vector2(roundf((w - cr.size.x * s) / 2.0 / s) * s, 0), Vector2(cr.size.x * s, hs)), cr, tint)


# ---------- ready-made styles ----------

static var _cache := {}

## Big window frame: crown crest header, gem footer, animated rim.
static func window() -> StyleBox:
	if not _cache.has("win"):
		var n := Nine.new()
		n.deco = true
		n.anim = true
		n.set_content_margin_all(22)
		n.content_margin_top = 26
		_cache["win"] = n
	return _cache["win"]

## Small card / info box frame.
static func card(pad := 12.0) -> StyleBox:
	var k := "card%d" % int(pad)
	if not _cache.has(k):
		var n := Nine.new()
		n.key = "card"
		n.m = 6
		n.t = 6
		n.set_content_margin_all(maxf(pad, 12.0))
		_cache[k] = n
	return _cache[k]

## Title ribbon (3-slice) for window headings.
static func banner() -> StyleBox:
	if not _cache.has("ban"):
		var b := Three.new()
		b.stretch_y = true
		b.set_content_margin_all(0)
		b.content_margin_left = 24
		b.content_margin_right = 24
		b.content_margin_top = 2
		b.content_margin_bottom = 2
		_cache["ban"] = b
	return _cache["ban"]

## Sub-heading: text with a divider (3-slice with a centre gem) underneath.
static func underline() -> StyleBox:
	if not _cache.has("div"):
		var d := Three.new()
		d.key = "div"
		d.h = 7
		d.valign = 1.0
		d.set_content_margin_all(0)
		d.content_margin_bottom = 14
		_cache["div"] = d
	return _cache["div"]

## Silver bar frame (3-slice, hollow middle) to lay over a ProgressBar.
static func bar_frame() -> Panel:
	if not _cache.has("bar"):
		var b := Three.new()
		b.key = "bar"
		b.h = 10
		_cache["bar"] = b
	var pn := Panel.new()
	pn.add_theme_stylebox_override("panel", _cache["bar"])
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return pn

## A plain divider line with a centre gem, as its own control.
static func divider() -> Panel:
	var pn := Panel.new()
	pn.add_theme_stylebox_override("panel", underline())
	pn.custom_minimum_size = Vector2(0, 16)
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pn

## Keep an animated frame moving (about 15 fps; stops with the control).
static func animate(c: Control) -> void:
	var tm := Timer.new()
	tm.wait_time = 1.0 / 15.0
	tm.autostart = true
	tm.timeout.connect(func() -> void:
		if c.is_visible_in_tree():
			c.queue_redraw())
	c.add_child(tm)
