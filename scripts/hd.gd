## HD pass for the unit sprites: turns a 40x24 sprite into an 80x48 one
## with twice the pixels in each direction, and uses them for detail:
## smoothed outlines (Scale2x), thin outer outlines with a darker inner ring,
## light from the top left (highlight and two shadow tones), hair strands,
## shiny metal with glints and eyes with a white catch-light. Puppet.RES says how many texture pixels make one game pixel.
class_name Hd

const SCALE := 2

enum { NONE, OUTLINE, SKIN, HAIR, METAL, CLOTH, WOOD }

const SKIN_SRC := ["f2c29a", "d99a73", "e8b48c"]
const HAIR_SRC := ["e0782a", "a8501c"]

static var _cache := {}

## Material of one colour when nothing better is known.
static func guess(c: Color) -> int:
	if c.a < 0.5:
		return NONE
	var hx := c.to_html(false)
	if hx in SKIN_SRC:
		return SKIN
	if hx in HAIR_SRC:
		return HAIR
	var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	if lum < 0.17:
		return OUTLINE
	if c.s < 0.13 and c.v > 0.5:
		return METAL
	if c.h > 0.03 and c.h < 0.14 and c.s > 0.3 and c.v < 0.8:
		return WOOD
	return CLOTH

static func guess_map(im: Image) -> PackedByteArray:
	var w := im.get_width()
	var h := im.get_height()
	var m := PackedByteArray()
	m.resize(w * h)
	for y in h:
		for x in w:
			var g := guess(im.get_pixel(x, y))
			# brown on the head is hair, not wood
			if g == WOOD and y < 14 and x < 22:
				g = HAIR
			m[y * w + x] = g
	return m

## A plain unit sprite (foes, the class picker) in HD, cached by path.
static func texture(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var src: Texture2D = load(path)
	var im := src.get_image()
	im.convert(Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(upscale(im, guess_map(im)))
	_cache[path] = tex
	return tex

static func _same(a: Color, b: Color) -> bool:
	return a.is_equal_approx(b)

static func _lit(c: Color, amt: float) -> Color:
	if amt >= 0.0:
		return c.lerp(Color(1, 0.97, 0.9, c.a), amt)
	# shadows lean a little toward purple, like hand-shaded pixel art
	return c.lerp(Color(0.14, 0.08, 0.2, c.a), -amt)

## im: the small sprite; mat: one material id per small pixel.
static func upscale(im: Image, mat: PackedByteArray) -> Image:
	var w := im.get_width()
	var h := im.get_height()
	var W := w * SCALE
	var H := h * SCALE
	var src := []
	src.resize(w * h)
	for y in h:
		for x in w:
			src[y * w + x] = im.get_pixel(x, y)
	var col := []
	col.resize(W * H)
	var mt := PackedByteArray()
	mt.resize(W * H)
	# 1. Scale2x: every pixel becomes 2x2, corners follow diagonal edges
	for y in h:
		for x in w:
			var p: Color = src[y * w + x]
			var pm: int = mat[y * w + x]
			var a: Color = src[(y - 1) * w + x] if y > 0 else Color(0, 0, 0, 0)
			var b: Color = src[y * w + x + 1] if x < w - 1 else Color(0, 0, 0, 0)
			var c: Color = src[y * w + x - 1] if x > 0 else Color(0, 0, 0, 0)
			var d: Color = src[(y + 1) * w + x] if y < h - 1 else Color(0, 0, 0, 0)
			var am: int = mat[(y - 1) * w + x] if y > 0 else NONE
			var bm: int = mat[y * w + x + 1] if x < w - 1 else NONE
			var cm: int = mat[y * w + x - 1] if x > 0 else NONE
			var dm: int = mat[(y + 1) * w + x] if y < h - 1 else NONE
			var e := [p, p, p, p]
			var em := [pm, pm, pm, pm]
			# only round off silhouettes and outlines, keep inner art as drawn
			var edge := p.a < 0.5 or pm == OUTLINE
			if edge or a.a < 0.5 or b.a < 0.5 or c.a < 0.5 or d.a < 0.5:
				if _same(c, a) and not _same(c, d) and not _same(a, b):
					e[0] = a; em[0] = am
				if _same(a, b) and not _same(a, c) and not _same(b, d):
					e[1] = b; em[1] = bm
				if _same(d, c) and not _same(d, b) and not _same(c, a):
					e[2] = c; em[2] = cm
				if _same(b, d) and not _same(b, a) and not _same(d, c):
					e[3] = d; em[3] = dm
			var X := x * 2
			var Y := y * 2
			col[Y * W + X] = e[0]; mt[Y * W + X] = em[0]
			col[Y * W + X + 1] = e[1]; mt[Y * W + X + 1] = em[1]
			col[(Y + 1) * W + X] = e[2]; mt[(Y + 1) * W + X] = em[2]
			col[(Y + 1) * W + X + 1] = e[3]; mt[(Y + 1) * W + X + 1] = em[3]
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var base := col.duplicate()
	var bmt := mt.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]
	for Y in H:
		for X in W:
			var i := Y * W + X
			var c0: Color = base[i]
			var m0: int = bmt[i]
			if c0.a < 0.5:
				continue
			if m0 == OUTLINE:
				# 2. thin outer outlines: the inner half of a 2 px edge becomes
				# a dark tone of the colour it borders
				var outer := false
				for dv in dirs:
					var q: Vector2i = Vector2i(X, Y) + dv
					if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H or (base[q.y * W + q.x] as Color).a < 0.5:
						outer = true
				if not outer:
					for dv in dirs:
						var o: Vector2i = Vector2i(X, Y) - dv
						var f: Vector2i = Vector2i(X, Y) + dv
						var o2: Vector2i = Vector2i(X, Y) - dv * 2
						if f.x < 0 or f.y < 0 or f.x >= W or f.y >= H:
							continue
						if o.x < 0 or o.y < 0 or o.x >= W or o.y >= H:
							continue
						var fm: int = bmt[f.y * W + f.x]
						if fm == OUTLINE or fm == NONE:
							continue
						if bmt[o.y * W + o.x] != OUTLINE:
							continue
						var far_empty: bool = o2.x < 0 or o2.y < 0 or o2.x >= W or o2.y >= H or (base[o2.y * W + o2.x] as Color).a < 0.5
						if far_empty:
							col[i] = _lit(base[f.y * W + f.x], -0.62)
							break
				continue
			# 3. light from the top left
			var up := _edge(base, bmt, W, H, X, Y, 0, -1)
			var lf := _edge(base, bmt, W, H, X, Y, -1, 0)
			var dn := _edge(base, bmt, W, H, X, Y, 0, 1)
			var rt := _edge(base, bmt, W, H, X, Y, 1, 0)
			var dn2 := not dn and _edge(base, bmt, W, H, X, Y + 1, 0, 1)
			var amt := 0.0
			match m0:
				SKIN:
					if dn or rt:
						amt = -0.16
					elif up or lf:
						amt = 0.12
				HAIR:
					if dn:
						amt = -0.3
					elif up:
						amt = 0.22
					elif _edge(base, bmt, W, H, X, Y - 1, 0, -1):
						amt = 0.1
					elif (X + (Y >> 1)) % 4 == 0:
						amt = -0.2 # strands
				METAL:
					if up and lf:
						amt = 0.75 # glint
					elif dn:
						amt = -0.34
					elif rt:
						amt = -0.22
					elif up or lf:
						amt = 0.32
					elif dn2:
						amt = 0.55 if X % 4 == 1 and _big(bmt, W, H, X, Y - 2) else -0.12 # rivets along the rim
				WOOD:
					if dn:
						amt = -0.3
					elif up:
						amt = 0.18
					elif X % 7 == 3 or (X + Y) % 9 == 0:
						amt = -0.18 # grain and knots
				_:
					if dn:
						amt = -0.26
					elif rt:
						amt = -0.18
					elif up or lf:
						amt = 0.12
					elif dn2:
						amt = -0.1
					elif _ring(bmt, W, H, X, Y) and (X + Y) % 2 == 0:
						amt = 0.2 # stitched seam inside the border
			col[i] = _lit(c0, amt) if amt != 0.0 else c0
	# 4. eyes: a lone dark pixel in skin gets a white catch-light,
	# an eyebrow above it; a mouth sits under the pair of eyes
	var eyes: Array[Vector2i] = []
	for y in h:
		for x in w:
			if mat[y * w + x] != OUTLINE or x == 0 or y == 0 or x == w - 1 or y == h - 1:
				continue
			var n := 0
			for dv in dirs:
				if mat[(y + dv.y) * w + x + dv.x] == SKIN:
					n += 1
			if n >= 3:
				col[(y * 2) * W + x * 2 + 1] = Color(1, 1, 1)
				col[(y * 2 + 1) * W + x * 2 + 1] = (src[y * w + x] as Color).lerp(Color(0.2, 0.3, 0.6), 0.5)
				eyes.append(Vector2i(x * 2, y * 2))
				for bx in [x * 2, x * 2 + 1]:
					var bi: int = (y * 2 - 2) * W + bx
					if bi >= 0 and bmt[bi] == SKIN:
						col[bi] = _lit(base[bi], -0.55)
	if eyes.size() >= 2:
		var e1 := eyes[0]
		var e2 := eyes[1]
		var my := maxi(e1.y, e2.y) + 4
		var mx := (e1.x + e2.x) / 2 + 1
		for mxx in [mx, mx + 1]:
			var mi: int = my * W + mxx
			if my < H and bmt[mi] == SKIN:
				col[mi] = _lit(base[mi], -0.38)
		# a little nose shadow between eyes and mouth
		var ni: int = (my - 2) * W + mx + 2
		if my - 2 < H and bmt[ni] == SKIN:
			col[ni] = _lit(base[ni], -0.2)
	for Y in H:
		for X in W:
			var cc: Color = col[Y * W + X]
			if cc.a > 0.0:
				out.set_pixel(X, Y, cc)
	return out

## True when the neighbour (dx, dy) is outside this colour's area.
static func _edge(base: Array, bmt: PackedByteArray, W: int, H: int, X: int, Y: int, dx: int, dy: int) -> bool:
	var qx := X + dx
	var qy := Y + dy
	if X < 0 or Y < 0 or X >= W or Y >= H:
		return true
	if qx < 0 or qy < 0 or qx >= W or qy >= H:
		return true
	var q: Color = base[qy * W + qx]
	if q.a < 0.5:
		return true
	var qm: int = bmt[qy * W + qx]
	if qm == OUTLINE:
		return true
	return qm != bmt[Y * W + X]

## Deep inside an area of one material (2 px from any edge).
static func _deep(bmt: PackedByteArray, W: int, H: int, X: int, Y: int) -> bool:
	var m := bmt[Y * W + X]
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var qx := X + dx
			var qy := Y + dy
			if qx < 0 or qy < 0 or qx >= W or qy >= H or bmt[qy * W + qx] != m:
				return false
	return true

## One pixel inside the border of a big area of one material: where seams go.
static func _ring(bmt: PackedByteArray, W: int, H: int, X: int, Y: int) -> bool:
	if not _inside(bmt, W, H, X, Y, 1):
		return false
	return not _inside(bmt, W, H, X, Y, 2) and _big(bmt, W, H, X, Y)

static func _inside(bmt: PackedByteArray, W: int, H: int, X: int, Y: int, r: int) -> bool:
	var m := bmt[Y * W + X]
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var qx := X + dx
			var qy := Y + dy
			if qx < 0 or qy < 0 or qx >= W or qy >= H or bmt[qy * W + qx] != m:
				return false
	return true

## The area reaches at least 6 px deep somewhere near, so tiny bits stay plain.
static func _big(bmt: PackedByteArray, W: int, H: int, X: int, Y: int) -> bool:
	for d in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		var qx: int = X + d.x
		var qy: int = Y + d.y
		if qx >= 0 and qy >= 0 and qx < W and qy < H and _inside(bmt, W, H, qx, qy, 2):
			return true
	return false
