## Cut-out character with bones (Spine/Rive style): head, torso, cape, two arms
## (upper + forearm), two legs (thigh + shin), the held item and an off-hand
## shield. The parts come from assets/art/rigs/<id>.png, laid out by
## tools/build_rig.py (RigData).
## Angles are radians relative to the parent bone, positive = clockwise.
## A held item is drawn with its business end pointing down from the grip, so
## its world angle w points that end along (-sin w, cos w): -PI/2 = forward.
## The rig faces right; its origin is the ground point between the feet.
class_name Rig
extends Node2D

const BACK := Color(0.74, 0.74, 0.82)
## A sword leaves the fist across the forearm (thumb side forward), so the
## hand closes round the handle: blade angle relative to the forearm.
const GRIP_REL := -PI / 2.0
const WRIST := 0.6
const ELBOW_BACK := 0.05
const BODY := ["head", "torso", "thigh_f", "thigh_b", "shin_f", "shin_b"]

var parts := {}      # name -> {spr, pivot, parent, at, size}
var order: Array = []  # parents before children
var ang := {}
var kind := "sword"
var size := 1.0
var sig := ""        # an Ascendant champion's signature strike (RigData "sig")
var height := 1.0    # rest height in atlas pixels (soles to top of head)
var ground := 0.0
var _wrist := 0.6     # how far the wrist bends this pose
var _wt := {}        # held items: wanted world angle

static func has_rig(id: String) -> bool:
	return RigData.RIGS.has(id) and ResourceLoader.exists("res://assets/art/rigs/%s.png" % id)

func build(id: String, tex: Texture2D = null) -> void:
	for c in get_children():
		c.queue_free()
	parts.clear()
	order.clear()
	if tex == null:
		tex = load("res://assets/art/rigs/%s.png" % id)
	var d: Dictionary = RigData.RIGS[id]
	kind = String(d.get("kind", "sword"))
	sig = String(d.get("sig", ""))
	size = float(d.get("size", 1.0))
	for p in d["parts"]:
		var s := Sprite2D.new()
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s.centered = false
		s.region_enabled = true
		var r: Array = p["rect"]
		s.region_rect = Rect2(r[0], r[1], r[2], r[3])
		var pv := Vector2(p["pivot"][0], p["pivot"][1])
		s.offset = -pv
		var n := String(p["n"])
		if n.ends_with("_b") or n == "shield":
			s.modulate = BACK if n != "shield" else Color(0.9, 0.9, 0.94)
		add_child(s)
		parts[n] = {"spr": s, "pivot": pv, "parent": String(p["parent"]), "at": Vector2(p["at"][0], p["at"][1]), "size": Vector2(r[2], r[3])}
	var left: Array = parts.keys()
	while not left.is_empty():
		for n in left.duplicate():
			var par: String = parts[n]["parent"]
			if par == "" or order.has(par):
				order.append(n)
				left.erase(n)
	ang.clear()
	for n in order:
		ang[n] = 0.0
	# rest pose: height from the body alone (a spear hanging down does not count)
	var w := _solve(Vector2.ZERO)
	var top := INF
	var bot := -INF
	for n in BODY:
		if not parts.has(n):
			continue
		var info: Dictionary = parts[n]
		var pos: Vector2 = w[n][0]
		top = minf(top, pos.y - info["pivot"].y)
		bot = maxf(bot, pos.y - info["pivot"].y + info["size"].y)
	ground = bot
	height = (bot - top) / size
	_str.clear()
	_layer = null
	_smoke = null
	_hands.clear()
	if kind == "bow" and parts.has("weapon"):
		_prep_bow(tex)
	elif kind == "spear" and parts.has("weapon"):
		_layer = Node2D.new()
		add_child(_layer)
		_layer.draw.connect(_draw_spear)
		# smoke under the feet sits behind the body
		_smoke = Node2D.new()
		add_child(_smoke)
		move_child(_smoke, 0)
		_smoke.draw.connect(_draw_smoke)
		_cut_hands(id, tex)

## Put another blade in the hand (an Armory sword icon drawn hilt up, blade
## down). It is sized to the drawn weapon and held at the middle of its handle.
func set_weapon(tex: Texture2D) -> void:
	if tex == null or not parts.has("weapon"):
		return
	var img := tex.get_image()
	if img == null:
		return
	img = img.duplicate()
	img.decompress()
	var key := tex.resource_path.get_file().get_basename()
	var known: Array = BLADE_GRIP.get(key, [])
	var down := (not known.is_empty() and bool(known[0])) or (known.is_empty() and not _hilt_up(img))
	if down:
		img.flip_y()
		tex = ImageTexture.create_from_image(img)
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var grip := sword_grip(img)
	if not known.is_empty():
		var gy: int = int(known[1])
		if down:
			gy = img.get_height() - 1 - gy
		grip = Vector2(_row_mid(img, gy), gy)
	var k: float = info["size"].y / float(img.get_height())
	spr.texture = tex
	spr.region_enabled = false
	spr.offset = -grip
	spr.scale = Vector2(k, k)
	info["pivot"] = grip * k
	info["size"] = Vector2(img.get_width(), img.get_height()) * k

## Armory sword icons, measured by hand: [hilt drawn at the bottom, row of
## the middle of the handle in the icon as drawn].
const BLADE_GRIP := {
	"sword_01": [false, 30], "sword_02": [true, 168], "sword_03": [false, 30],
	"sword_04": [true, 166], "sword_05": [false, 30], "sword_06": [false, 30],
	"sword_07": [false, 32], "sword_08": [true, 170], "sword_09": [true, 112],
	"sword_10": [false, 55], "sword_11": [true, 120], "sword_12": [true, 168],
	"sword_13": [false, 62], "sword_14": [true, 168],
	"sword_15": [false, 26],
}

## Centre of the opaque pixels on a row, or the nearest row that has any
## (wrapped handles are drawn dashed).
static func _row_mid(img: Image, y0: int) -> float:
	for d in 8:
		for y in [y0 - d, y0 + d]:
			if y < 0 or y >= img.get_height():
				continue
			var sx := 0.0
			var n := 0
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.4:
					sx += x
					n += 1
			if n > 0:
				return sx / n + 0.5
	return img.get_width() * 0.5

static func _row_widths(img: Image) -> PackedInt32Array:
	var widths := PackedInt32Array()
	widths.resize(img.get_height())
	for y in img.get_height():
		var c := 0
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.4:
				c += 1
		widths[y] = c
	return widths

## Icons are drawn point up or point down. The blade is the wide side of the
## cross-guard, the handle the thin one.
static func _hilt_up(img: Image) -> bool:
	var wd := _row_widths(img)
	var h := wd.size()
	var g := 0
	for y in h:
		if wd[y] > wd[g]:
			g = y
	var above := 0.0
	var below := 0.0
	var na := 0
	var nb := 0
	for y in h:
		if wd[y] == 0 or absi(y - g) < 6:
			continue
		if y < g:
			above += wd[y]
			na += 1
		else:
			below += wd[y]
			nb += 1
	# the blade is clearly the longer side; if not, the wider one
	if nb > na * 1.4:
		return true
	if na > nb * 1.4:
		return false
	return below / maxf(1.0, nb) >= above / maxf(1.0, na)

## Middle of a sword's handle: the narrow run between the pommel and the
## cross-guard (the widest row in the top part of the picture).
static func sword_grip(img: Image) -> Vector2:
	var w := img.get_width()
	var h := img.get_height()
	var widths := PackedInt32Array()
	widths.resize(h)
	var t0 := -1
	for y in h:
		var c := 0
		for x in w:
			if img.get_pixel(x, y).a > 0.4:
				c += 1
		widths[y] = c
		if c > 0 and t0 < 0:
			t0 = y
	if t0 < 0:
		return Vector2(w * 0.5, h * 0.15)
	var lim := t0 + int((h - t0) * 0.6)
	var guard := t0
	for y in range(t0, lim):
		if widths[y] > widths[guard]:
			guard = y
	# the guard is a band: take its top edge
	while guard > t0 and widths[guard - 1] >= widths[guard] * 0.7:
		guard -= 1
	var minw := 9999
	for y in range(t0, guard):
		if widths[y] > 0:
			minw = mini(minw, widths[y])
	var lo := guard - 1
	while lo > t0 and widths[lo] > minw * 1.8 + 1:
		lo -= 1
	var hi := lo
	while lo > t0 and widths[lo - 1] <= minw * 1.8 + 1:
		lo -= 1
	var gy := (lo + hi) * 0.5 if hi > t0 else (t0 + guard) * 0.5
	# a long two-hand hilt: hold it just under the guard
	gy = maxf(gy, hi - h * 0.08)
	var sx := 0.0
	var n := 0
	for x in w:
		if img.get_pixel(x, int(gy)).a > 0.4:
			sx += x
			n += 1
	return Vector2(sx / maxf(1.0, n) + 0.5, gy)

func _solve(root_pos: Vector2) -> Dictionary:
	var w := {}
	for n in order:
		var info: Dictionary = parts[n]
		var par: String = info["parent"]
		if par == "":
			w[n] = [root_pos, ang[n]]
		else:
			var pw: Array = w[par]
			var pinfo: Dictionary = parts[par]
			var rel: Vector2 = (info["at"] - pinfo["pivot"]).rotated(pw[1])
			var aa: float = ang[n]
			if _wt.has(n):
				aa = float(_wt[n]) - pw[1]
			elif n == "weapon" and kind == "sword":
				aa += GRIP_REL
			if kind == "sword":
				if n == "farm_f" and _wt.has("weapon"):
					# the wrist bends only so far: turn the forearm so the blade
					# leaves the fist across it, never along the arm
					var fw: float = pw[1] + aa
					var want: float = float(_wt["weapon"]) - GRIP_REL
					fw = want + clampf(wrapf(fw - want, -PI, PI), -_wrist, _wrist)
					aa = fw - pw[1]
				elif n == "weapon":
					aa = GRIP_REL + clampf(wrapf(aa - GRIP_REL, -PI, PI), -_wrist, _wrist)
			if n == "farm_f" or n == "farm_b":
				# an elbow only folds forward, never backward
				aa = clampf(wrapf(aa, -PI, PI), -2.7, ELBOW_BACK)
			w[n] = [pw[0] + rel, pw[1] + aa]
	return w

func _sole(w: Dictionary, n: String) -> float:
	if not w.has(n):
		return 0.0
	var info: Dictionary = parts[n]
	var sz: Vector2 = info["size"]
	var lo := -INF
	for c in [Vector2(0, sz.y), Vector2(sz.x, sz.y), Vector2(sz.x * 0.5, sz.y)]:
		var p: Vector2 = w[n][0] + (c - info["pivot"]).rotated(w[n][1])
		lo = maxf(lo, p.y)
	return lo

func _a(n: String, v: float) -> void:
	if ang.has(n):
		ang[n] = v

## The held item (or shield) at this world angle, whatever the arm does.
func _w(n: String, world: float) -> void:
	if ang.has(n):
		_wt[n] = world

## Arms and the held item for this kind of weapon. s = walk swing (-1..1),
## br = breathing.
func _arms_idle(s: float, br: float) -> void:
	match kind:
		"spear":
			_a("uarm_f", -0.15 + 0.08 * s + 0.03 * br)
			_a("farm_f", -1.25)
			_w("weapon", -1.42 + 0.03 * s)
			_a("uarm_b", -0.75 - 0.08 * s)
			_a("farm_b", -0.9)
		"hammer":
			_a("uarm_f", -0.25 + 0.15 * s + 0.03 * br)
			_a("farm_f", -1.15)
			_w("weapon", -2.75 + 0.06 * s)
			_a("uarm_b", 0.15 - 0.35 * s)
			_a("farm_b", -0.35 - 0.2 * maxf(0.0, s))
		"bow":
			_a("uarm_f", -0.25 + 0.3 * s + 0.03 * br)
			_a("farm_f", -0.55)
			_w("weapon", 0.2)
			_a("uarm_b", 0.1 - 0.4 * s)
			_a("farm_b", -0.4 - 0.25 * maxf(0.0, s))
		"potion":
			_a("uarm_f", -0.55 + 0.05 * br)
			_a("farm_f", -1.35 + 0.06 * sin(br * 2.0))
			_w("weapon", 0.0)
			_a("uarm_b", 0.12 - 0.3 * s)
			_a("farm_b", -0.3)
		_:
			_a("uarm_f", -0.3 + 0.2 * s + 0.04 * br)
			_a("farm_f", -1.0 - 0.15 * maxf(0.0, -s))
			_w("weapon", -2.1)
			_a("uarm_b", 0.18 - 0.45 * s - 0.03 * br)
			_a("farm_b", -0.4 - 0.3 * maxf(0.0, s))
	if parts.has("shield"):
		_a("uarm_b", -0.55 - 0.1 * s)
		_a("farm_b", -1.1)
		_w("shield", 0.0)
	match sig:
		"twin":
			# a sickle in each fist, blades hanging forward and down
			_w("weapon", -2.0 + 0.06 * s)
			_a("uarm_b", 0.1 - 0.3 * s)
			_a("farm_b", -0.9)
			_w("shield", -2.2 - 0.06 * s)
		"orb":
			# the eye-staff stands upright beside her
			_a("uarm_f", -0.35 + 0.1 * s + 0.03 * br)
			_a("farm_f", -1.25)
			_w("weapon", -3.05 + 0.04 * s)
			_a("uarm_b", 0.12 - 0.35 * s)
			_a("farm_b", -0.35 - 0.2 * maxf(0.0, s))
		"comet":
			# the glaive in one hand, the free arm hangs and swings
			_a("uarm_b", 0.12 - 0.35 * s - 0.03 * br)
			_a("farm_b", -0.4 - 0.25 * maxf(0.0, s))

## anim: idle | walk | attack | hit | cheer | die (same names as Puppet).
func pose(a: String, k: float, time: float) -> void:
	_hold = false
	_nocked = false
	_sk = -1.0
	_wk = -1.0
	_ck = -1.0
	_tk = -1.0
	_snap = 0.0
	_roll_hands(0.0, 0.0)
	_flex(0.0)
	for n in ang:
		ang[n] = 0.0
	_wt.clear()
	_wrist = WRIST
	var lean := 0.0
	var lift := 0.0
	var dx := 0.0
	match a:
		"idle":
			var br := sin(time * 2.4)
			_a("torso", -0.03 + 0.015 * br)
			_a("head", 0.02 - 0.02 * br)
			_a("thigh_f", -0.12)
			_a("shin_f", 0.12)
			_a("thigh_b", 0.14)
			_a("shin_b", 0.05)
			_arms_idle(0.0, br)
			_a("cape", 0.06 + 0.03 * sin(time * 1.7))
		"walk":
			# walk cycle keyed like a classic 8-pose cycle: contact, down,
			# passing, up for each leg; arms swing against the legs and the
			# head follows a beat late
			var u := fposmod(time * 10.5 / TAU, 1.0)
			var lf := _leg(u)
			var lb := _leg(fposmod(u + 0.5, 1.0))
			_a("thigh_f", lf.x)
			_a("shin_f", lf.y)
			_a("thigh_b", lb.x)
			_a("shin_b", lb.y)
			var sw := sin(u * TAU)
			_arms_idle(sw, 0.0)
			var bob := cos(u * TAU * 2.0)
			_a("torso", -0.06 + 0.015 * bob)
			_a("head", 0.03 + 0.025 * cos(u * TAU * 2.0 - 0.9))
			_a("cape", 0.2 + 0.08 * sin(u * TAU * 2.0 - 0.6))
			_a("quiver", 0.05 * sw)
			_a("pack", 0.04 * sw)
		"attack":
			_attack(k)
			lean = _lean
			dx = _dx
		"hit":
			var h := sin(k * PI)
			_arms_idle(0.0, 0.0)
			lean = 0.22 * h
			dx = -6.0 * h
			_a("head", 0.25 * h)
			_a("uarm_f", ang["uarm_f"] + 0.6 * h if ang.has("uarm_f") else 0.0)
			_a("thigh_f", -0.12 - 0.2 * h)
			_a("thigh_b", 0.14 + 0.1 * h)
			_a("shin_b", 0.05 + 0.3 * h)
		"cheer":
			var j := absf(sin(time * 6.0))
			lift = j * 14.0
			_a("uarm_f", -2.9 + 0.15 * sin(time * 12.0))
			_a("farm_f", -0.2)
			_w("weapon", -3.0 if kind != "bow" else -0.1)
			_a("uarm_b", -0.6)
			_a("farm_b", -1.2)
			if parts.has("shield"):
				_w("shield", 0.0)
			_a("thigh_f", -0.25 * j)
			_a("shin_f", 0.4 * j)
			_a("thigh_b", 0.2 * j)
			_a("shin_b", 0.5 * j)
			_a("head", -0.1)
			_a("cape", 0.15 + 0.2 * j)
		"die":
			var q := clampf(k, 0.0, 1.0)
			_arms_idle(0.0, 0.0)
			_a("uarm_f", 0.8 * q)
			_a("farm_f", -0.3)
			_a("uarm_b", 0.6 * q)
			_a("head", 0.3 * q)
			_a("thigh_f", -0.4 * q)
			_a("shin_f", 0.6 * q)
			_a("shin_b", 0.4 * q)
		_:
			_arms_idle(0.0, 0.0)
	_a("torso", ang.get("torso", 0.0) + lean)
	_place(dx, lift)

var _lean := 0.0
var _dx := 0.0

## The weapon's own strike: sword and hammer chop over the shoulder, the spear
## thrusts, the bow draws and looses.
func _attack(k: float) -> void:
	var wind := clampf(k / 0.35, 0.0, 1.0)
	var hit := clampf((k - 0.35) / 0.25, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	var st := hit * (1.0 - back)
	_arms_idle(0.0, 0.0)
	if sig == "twin":
		_twin_cut(k)
		return
	if sig == "orb":
		_orb_cast(k)
		return
	match kind:
		"spear":
			# the whole whirl: spin overhead, cock, deep lunge (Yahya's pick)
			var r := _whirl(k)
			_lean = r.x
			_dx = r.y
			return
		"bow":
			_bow_shot(k)
			return
		"sword":
			# overhead chop: the arm rises over the front, the blade cocked
			# back over the head, then cuts down and forward; the blade stays
			# across the fist all the way
			_a("uarm_f", lerpf(lerpf(-0.3, -2.25, wind), -0.4, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.05, wind), -0.05, hit))
			_w("weapon", lerpf(lerpf(-2.1, -3.75, wind), -1.3, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1, back))
			_a("uarm_b", lerpf(0.2, -0.6, st) if not parts.has("shield") else -0.55)
			_lean = lerpf(0.08 * wind, -0.2, hit) * (1.0 - back)
			_dx = lerpf(-4.0 * wind, 10.0, hit) * (1.0 - back)
		_:
			var heavy := 1.0 if kind == "hammer" else 0.0
			_a("uarm_f", lerpf(lerpf(-0.3, -3.4, wind), -1.25 + 0.4 * heavy, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.9, wind), -0.15, hit))
			_w("weapon", lerpf(lerpf(-2.1 - 0.65 * heavy, -3.75, wind), -1.1 + 0.5 * heavy, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1 if heavy == 0.0 else -2.75, back))
			_a("uarm_b", lerpf(0.2, -0.6, st) if not parts.has("shield") else -0.55)
			_lean = lerpf(0.08 * wind, -0.2 - 0.08 * heavy, hit) * (1.0 - back)
			_dx = lerpf(-4.0 * wind, 10.0, hit) * (1.0 - back)
	_a("thigh_f", -0.12 - 0.45 * st)
	_a("shin_f", 0.12 + 0.62 * st)  # knee over a planted front foot, not a kick
	_a("thigh_b", 0.14 + 0.35 * st)
	_a("shin_b", 0.05 + 0.06 * st)  # back leg stays long and pushes
	_a("cape", 0.1 + 0.3 * st)

## Ashkar: the front sickle cuts down, then the back one crosses it (an X).
func _twin_cut(k: float) -> void:
	var w1 := clampf(k / 0.25, 0.0, 1.0)
	var h1 := clampf((k - 0.25) / 0.2, 0.0, 1.0)
	var w2 := clampf((k - 0.2) / 0.25, 0.0, 1.0)
	var h2 := clampf((k - 0.45) / 0.2, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	_a("uarm_f", lerpf(lerpf(lerpf(-0.3, -2.4, w1), -0.35, h1), -0.3, back))
	_a("farm_f", lerpf(lerpf(-1.0, -0.2, w1), -0.1, h1) * (1.0 - back) - 1.0 * back)
	_w("weapon", lerpf(lerpf(lerpf(-2.0, -3.9, w1), -1.0, h1), -2.0, back))
	_a("uarm_b", lerpf(lerpf(lerpf(0.1, -2.2, w2), -0.7, h2), 0.1, back))
	_a("farm_b", lerpf(lerpf(-0.9, -0.3, w2), -0.2, h2) * (1.0 - back) - 0.9 * back)
	_w("shield", lerpf(lerpf(lerpf(-2.2, -3.8, w2), -0.9, h2), -2.2, back))
	var st := maxf(h1, h2) * (1.0 - back)
	_lean = lerpf(0.06 * w1, -0.18, st)
	_dx = lerpf(-3.0 * w1, 12.0, st)
	_a("thigh_f", -0.12 - 0.45 * st)
	_a("shin_f", 0.12 + 0.62 * st)
	_a("thigh_b", 0.14 + 0.35 * st)
	_a("shin_b", 0.05 + 0.06 * st)
	_a("cape", 0.1 + 0.3 * st)

## Sable: the staff lifts, the eye turns to the foe and looses its orb at k 0.6.
func _orb_cast(k: float) -> void:
	var lift := clampf(k / 0.4, 0.0, 1.0)
	var push := clampf((k - 0.45) / 0.15, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	var st := push * (1.0 - back)
	_a("uarm_f", lerpf(lerpf(-0.35, -1.9, lift), -1.45, st) * (1.0 - back) - 0.35 * back)
	_a("farm_f", lerpf(lerpf(-1.25, -0.5, lift), -0.15, st) * (1.0 - back) - 1.25 * back)
	_w("weapon", lerpf(lerpf(-3.05, -3.4, lift), -2.25, st) * (1.0 - back) - 3.05 * back)
	_a("uarm_b", lerpf(0.1, -1.3, maxf(lift * 0.5, st)))
	_a("farm_b", lerpf(-0.4, -0.1, st))
	_lean = lerpf(0.1 * lift, -0.12, st)
	_dx = lerpf(-2.0 * lift, 4.0, st)
	_a("thigh_f", -0.1 - 0.25 * st)
	_a("shin_f", 0.1 + 0.3 * st)
	_a("thigh_b", 0.1 + 0.2 * st)
	_a("cape", 0.15 + 0.25 * lift)

## Special moves (battle skills): spin, rise, thrust, slam, cast. k = 0..1.
func move_pose(m: String, k: float, time: float) -> void:
	_hold = false
	_nocked = false
	_sk = -1.0
	_wk = -1.0
	_ck = -1.0
	_tk = -1.0
	_snap = 0.0
	_roll_hands(0.0, 0.0)
	_flex(0.0)
	for n in ang:
		ang[n] = 0.0
	_wt.clear()
	_wrist = WRIST
	_arms_idle(0.0, 0.0)
	var s := sin(k * PI)
	var lean := 0.0
	var lift := 0.0
	var dx := 0.0
	match m:
		"charge" when kind == "spear":
			_ck = k
			var rc := _keyed(CHARGE, k, 3)
			lean = rc.x
			dx = rc.y
			# while it charges the body sinks and rises with the crackle
			var b := _charge_bob(k)
			_a("thigh_f", ang["thigh_f"] - 0.55 * b)
			_a("shin_f", ang["shin_f"] + 1.0 * b)
			_a("thigh_b", ang["thigh_b"] - 0.45 * b)
			_a("shin_b", ang["shin_b"] + 0.9 * b)
			lean += 0.1 * b
			_a("head", 0.08 * b)
		"whirl" when kind == "spear":
			var r := _whirl(k)
			lean = r.x
			dx = r.y
		"twirl" when kind == "spear":
			var rt := _twirl(k, TWIRL, 1)
			lean = rt.x
			dx = rt.y
		"twirl_win" when kind == "spear":
			# the victory loop: twirl, then plant the spear upright and hold
			var rw := _twirl(fposmod(k, 1.0), TWIRL_WIN, 1)
			lean = rw.x
			dx = rw.y
		"thrust" when kind == "sword":
			var r := _stab(k)
			lean = r.x
			dx = r.y
		"thrust":
			# hand drawn back at the hip, then the arm drives the point
			# straight forward (the wrist turns further for a stab)
			_wrist = 1.0
			_a("uarm_f", lerpf(0.4, -1.0, s))
			_a("farm_f", lerpf(-0.9, 0.0, s))
			_w("weapon", -1.6)
			lean = -0.25 * s
			dx = 20.0 * s
			_a("thigh_f", -0.6 * s)
			_a("shin_f", 0.75 * s)
			_a("thigh_b", 0.45 * s)
		"rise":
			_a("uarm_f", lerpf(0.4, -2.8, k))
			_a("farm_f", -0.3)
			_w("weapon", lerpf(-0.5, -3.1, k))
			lift = 24.0 * s
			lean = lerpf(0.1, -0.1, k)
			_a("thigh_f", -0.5 * s)
			_a("shin_f", 0.8 * s)
			_a("shin_b", 0.6 * s)
		"slam":
			var up := clampf(k / 0.45, 0.0, 1.0)
			var down := clampf((k - 0.45) / 0.2, 0.0, 1.0)
			_a("uarm_f", lerpf(lerpf(-0.3, -3.3, up), -1.0, down))
			_a("uarm_b", lerpf(lerpf(0.1, -3.0, up), -0.8, down))
			_a("farm_f", -0.3)
			_a("farm_b", -0.4)
			_w("weapon", lerpf(lerpf(-2.1, -4.0, up), -0.6, down))
			lift = 18.0 * sin(up * PI) * (1.0 - down)
			lean = -0.25 * down
			_a("thigh_f", -0.6 * down)
			_a("shin_f", 0.7 * down)
			_a("thigh_b", 0.4 * down)
			_a("shin_b", 0.15 * down)
		"cast":
			_a("uarm_f", lerpf(-0.3, -2.3, s))
			_a("farm_f", lerpf(-1.0, -0.4, s))
			_a("uarm_b", lerpf(0.1, -2.0, s))
			_a("farm_b", -0.6)
			_a("head", -0.15 * s)
			lift = 6.0 * s
			_a("cape", 0.4 * s)
		"spin":
			_attack(fmod(k * 1.4, 1.0))
			lean = _lean
			_a("cape", 0.6)
		_:
			pose("attack", k, time)
			return
	_a("torso", ang.get("torso", 0.0) + lean)
	_place(dx, lift)

## One leg through the walk cycle, u = 0..1 starting at its heel contact.
## Returns (thigh, shin) angles. The foot on the ground always moves back.
const LEG_KEYS := [
	# thigh, shin
	[-0.45, 0.05],  # contact: heel lands, leg straight
	[-0.33, 0.32],  # down: the knee takes the weight
	[-0.05, 0.14],  # passing: leg under the body
	[0.25, 0.05],   # up: pushes the body to its highest
	[0.45, 0.2],    # contact (back): toe-off
	[0.32, 0.75],   # down: heel lifts, knee bends
	[-0.12, 1.1],   # passing: knee forward, foot tucked
	[-0.45, 0.35],  # up: reaching forward
]

func _leg(u: float) -> Vector2:
	var n := LEG_KEYS.size()
	var f := u * n
	var i := int(f) % n
	var t := f - floorf(f)
	var p0: Array = LEG_KEYS[(i + n - 1) % n]
	var p1: Array = LEG_KEYS[i]
	var p2: Array = LEG_KEYS[(i + 1) % n]
	var p3: Array = LEG_KEYS[(i + 2) % n]
	var out := Vector2.ZERO
	for j in 2:
		var a := float(p0[j])
		var b := float(p1[j])
		var c := float(p2[j])
		var d := float(p3[j])
		# Catmull-Rom: smooth through every key
		out[j] = 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (-a + 3.0 * b - 3.0 * c + d) * t * t * t)
	return out

## Sword stab (from Yahya's reference): the blade points at the foe's chest
## the whole time; the arm bends to draw it straight back, then a deep lunge
## with the sword arm straight and the blade in line with it, the other arm
## flung back. Returns (lean, dx).
func _stab(k: float) -> Vector2:
	# thighs are world angles (the lean is taken off below), so both soles
	# stay on the ground: the knees bend down, never lift
	var keys := [
		# k,   uarm_f, farm_f, blade, uarm_b, farm_b, thigh_f, shin_f, thigh_b, shin_b, lean, dx
		[0.0,  -0.35, -1.15, -1.55, 0.15, -0.3, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
		[0.2,  0.95, -2.5, -1.55, -0.2, -0.6, -0.4, 0.8, 0.4, 0.0, -0.12, -4.0],
		[0.38, 1.0, -2.55, -1.55, -0.2, -0.6, -0.42, 0.84, 0.42, 0.0, -0.13, -5.0],
		[0.5,  -1.32, 0.0, -1.55, 1.45, 0.0, -0.75, 1.15, 0.6, 0.0, -0.2, 22.0],
		[0.72, -1.32, 0.0, -1.55, 1.45, 0.0, -0.75, 1.15, 0.6, 0.0, -0.2, 22.0],
		[1.0,  -0.35, -1.15, -1.55, 0.15, -0.3, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
	]
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var t := clampf((k - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var v := []
	for j in range(1, a.size()):
		var x0 := float(a[j])
		var x1 := float(b[j])
		v.append(lerpf(x0, x1, t))
	# the blade keeps its line on the chest: drawn straight back with the
	# arm bent, then driven out along the same line
	_wrist = PI
	_a("uarm_f", v[0])
	_a("farm_f", v[1])
	_w("weapon", v[2])
	# the other hand: a shield stays up in its guard, only easing forward a
	# little with the lunge; a free hand stays folded close to the chest
	var reach := clampf(-v[9] / 0.2, 0.0, 1.0)
	if parts.has("shield"):
		_a("uarm_b", ang["uarm_b"] - 0.12 * reach)
		_a("farm_b", ang["farm_b"] + 0.05 * reach)
	else:
		_a("uarm_b", -0.3 - 0.15 * reach)
		_a("farm_b", -1.8 + 0.1 * reach)
	_a("thigh_f", v[5] - v[9])
	_a("shin_f", v[6])
	_a("thigh_b", v[7] - v[9])
	_a("shin_b", v[8])
	_a("cape", 0.5 * maxf(0.0, -v[9]) / 0.22)
	# the neck reaches forward with the strike, eyes on the target
	_a("head", 0.9 * v[9])
	return Vector2(v[9], v[10])

## Put the root so the lower sole touches the ground (y = 0), then lay out.
func _place(dx: float, lift: float) -> void:
	var w := _solve(Vector2.ZERO)
	var low := maxf(_sole(w, "shin_f"), _sole(w, "shin_b"))
	if low == 0.0:
		low = ground
	w = _solve(Vector2(dx, -low - lift))
	for n in order:
		var s: Sprite2D = parts[n]["spr"]
		s.position = w[n][0]
		s.rotation = w[n][1]
	if _layer != null:
		_layer.queue_redraw()
	if _smoke != null:
		_smoke.queue_redraw()

# ---------------- the bow shot ----------------
## The painted bowstring is lifted off the bow picture and drawn live, so the
## back hand can pull it: reach to the quiver, nock, draw to the cheek, loose
## (the string snaps and shivers), then ease back.
var _str := {}        # top, bot (bow picture px), col, w
var _layer: Node2D
var _hold := false    # the back hand holds the string
var _nocked := false  # an arrow sits on the string
var _snap := 0.0      # string shiver after the loose
var _sk := -1.0       # where the shot is (k), -1 = not shooting
var _trail_h: Array = []  # back hand path while pulling an arrow from the quiver
var _trail_b: Array = []  # bow tip path while the bow swings up
var _last_k := -1.0

## Bow shot keys: [k, uarm_f, farm_f, bow, uarm_b, farm_b, lean, dx]
const SHOT := [
	[0.0, -0.25, -0.55, 0.2, 0.1, -0.4, 0.0, 0.0],
	[0.16, -0.75, -0.5, -0.45, -2.9, -2.5, 0.02, 0.0],
	[0.32, -1.5, -0.1, 0.05, -1.35, -0.55, 0.0, 0.0],
	[0.44, -1.6, -0.04, 0.0, -0.45, -1.8, 0.03, -0.5],
	[0.56, -1.62, -0.02, 0.0, 0.45, -2.9, 0.06, -1.0],
	[0.62, -1.56, -0.02, 0.0, 0.8, -2.95, 0.1, -3.0],
	[0.76, -1.48, -0.05, 0.0, 0.6, -2.6, 0.06, -2.0],
	[1.0, -0.25, -0.55, 0.2, 0.1, -0.4, 0.0, 0.0],
]
const LOOSE := 0.6

func _bow_shot(k: float) -> void:
	var i := 0
	while i < SHOT.size() - 2 and k > float(SHOT[i + 1][0]):
		i += 1
	var a: Array = SHOT[i]
	var b: Array = SHOT[i + 1]
	var u := smoothstep(float(a[0]), float(b[0]), k)
	_a("uarm_f", lerpf(a[1], b[1], u))
	_a("farm_f", lerpf(a[2], b[2], u))
	_w("weapon", lerpf(a[3], b[3], u))
	_a("uarm_b", lerpf(a[4], b[4], u))
	_a("farm_b", lerpf(a[5], b[5], u))
	_lean = lerpf(a[6], b[6], u)
	_dx = lerpf(a[7], b[7], u)
	_hold = k > 0.3 and k < LOOSE
	_nocked = k > 0.3 and k < LOOSE
	_sk = k
	if k >= LOOSE and k < LOOSE + 0.3:
		# the string shivers after the loose, the limbs shaking with it
		var q := (k - LOOSE) / 0.3
		_snap = sin(q * 30.0) * pow(1.0 - q, 1.6)
	else:
		_snap = 0.0
	# the limbs bend as the string is drawn, and spring back on the loose
	var draw := smoothstep(0.32, 0.56, k) if k < LOOSE else 0.0
	_flex(draw - 0.45 * _snap)
	# braced while aiming
	var e := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.8, 1.0, k))
	# feet planted straight under the body, only a slight lean
	_a("thigh_f", -0.12 - 0.1 * e)
	_a("shin_f", 0.12 + 0.06 * e)
	_a("thigh_b", 0.14 + 0.08 * e)
	_a("shin_b", 0.05 + 0.03 * e)
	_a("head", 0.06 * e)
	_a("cape", 0.1 + 0.15 * e)

## Lift the painted string off the bow: on each row, a thin run on the string
## side, set apart from the limb by a clear gap.
func _prep_bow(tex: Texture2D) -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var r := Rect2i(spr.region_rect)
	img = img.get_region(r)
	var pv: Vector2 = info["pivot"]
	var ys: Array = []
	var xs := 0.0
	var wsum := 0.0
	var col := Color(0, 0, 0, 0)
	var cn := 0.0
	for y in img.get_height():
		var x0 := -1
		var x1 := -1
		for x in int(pv.x) - 8:
			if img.get_pixel(x, y).a > 0.08:
				if x0 < 0:
					x0 = x
				x1 = x
			elif x0 >= 0:
				break
		if x0 < 0 or x1 - x0 > 5:
			continue
		# the limb must start after a gap, or this is the bow tip itself
		var gap := true
		for x in range(x1 + 1, mini(x1 + 3, img.get_width())):
			if img.get_pixel(x, y).a > 0.08:
				gap = false
		var far := false
		for x in range(x1 + 3, img.get_width()):
			if img.get_pixel(x, y).a > 0.08:
				far = true
				break
		if not gap or not far:
			continue
		ys.append(y)
		for x in range(x0, x1 + 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.9:
				col += c
				cn += 1.0
			img.set_pixel(x, y, Color(0, 0, 0, 0))
		xs += (x0 + x1) * 0.5
		wsum += 1.0
	if ys.size() < img.get_height() / 3:
		return
	var it := ImageTexture.create_from_image(img)
	spr.texture = it
	spr.region_enabled = false
	var sx := xs / wsum
	_str = {"top": Vector2(sx, float(ys[0]) - 2.0), "bot": Vector2(sx, float(ys[ys.size() - 1]) + 2.0),
		"col": (col / maxf(1.0, cn)) if cn > 0.0 else Color("#c9c0a8"), "len": float(img.get_height())}
	_str["col"].a = 1.0
	_layer = Node2D.new()
	add_child(_layer)
	# under the bow and the fist that holds it: the arrow rests behind the hand
	move_child(_layer, (parts["weapon"]["spr"] as Node).get_index())
	_layer.draw.connect(_draw_string)

## Bend the bow: drawn (1) it grows deeper and a little shorter, so its tips
## come in towards the string; below 0 it is flung the other way.
func _flex(f: float) -> void:
	if kind != "bow" or not parts.has("weapon"):
		return
	(parts["weapon"]["spr"] as Sprite2D).scale = Vector2(1.0 + 0.3 * f, 1.0 - 0.09 * f)

func _bow_pt(p: Vector2) -> Vector2:
	var spr: Sprite2D = parts["weapon"]["spr"]
	return spr.transform * (p + spr.offset)

## Where the back hand pinches the string: near the end of the forearm.
func _hand_pt() -> Vector2:
	var info: Dictionary = parts["farm_b"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	return spr.transform * (Vector2(sz.x * 0.5, sz.y * 0.86) + spr.offset)

func _draw_string() -> void:
	if _str.is_empty() or not parts.has("farm_b"):
		return
	var top := _bow_pt(_str["top"])
	var bot := _bow_pt(_str["bot"])
	var grip: Vector2 = (parts["weapon"]["spr"] as Sprite2D).position
	var ln: float = _str["len"]
	var mid := (top + bot) * 0.5
	var hand := _hand_pt()
	_trails(hand, top)
	var n := mid
	var w := maxf(1.2, ln / 150.0)
	if _hold:
		n = hand
		_layer.draw_polyline(PackedVector2Array([top, n, bot]), _str["col"], w, true)
	elif _snap != 0.0:
		# a shivering string bows in a curve, through and past the bow
		var nd := (mid - grip).normalized()
		var pts := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			pts.append(top.lerp(bot, t) + nd * _snap * ln * 0.11 * sin(t * PI))
		_layer.draw_polyline(pts, _str["col"], w, true)
		# a faint ghost of the string's last swing
		var gpts := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			gpts.append(top.lerp(bot, t) - nd * _snap * ln * 0.08 * sin(t * PI))
		_layer.draw_polyline(gpts, Color(_str["col"], 0.3 * absf(_snap)), w, true)
	else:
		_layer.draw_polyline(PackedVector2Array([top, n, bot]), _str["col"], w, true)
	if _sk > 0.1 and _sk <= 0.3:
		# the arrow just pulled from the quiver rides in the hand, point first
		var fa: Sprite2D = parts["farm_b"]["spr"]
		var dir := Vector2(-sin(fa.rotation), cos(fa.rotation))
		var t := smoothstep(0.1, 0.3, _sk)
		# out of the quiver the point trails back, then it swings to the bow
		var ad := (-dir).lerp((grip - hand).normalized(), t).normalized()
		_arrow(hand - ad * ln * 0.1, hand + ad * ln * 0.36, ln)
	if _nocked:
		var d := (grip - n).normalized()
		var tail := n
		if tail.distance_to(grip) < ln * 0.2:
			tail = grip - d * ln * 0.22
		_arrow(tail, grip + d * ln * 0.14, ln)
	if _sk >= LOOSE and _sk < LOOSE + 0.14:
		_loose_flash(mid, grip, ln, (_sk - LOOSE) / 0.14)

func _arrow(tail: Vector2, tip: Vector2, ln: float) -> void:
	var d := (tip - tail).normalized()
	var aw := maxf(1.5, ln / 105.0)
	_layer.draw_line(tail, tip, Color("#8a5a2b"), aw, true)
	var hs := ln * 0.045
	var side := Vector2(-d.y, d.x)
	_layer.draw_colored_polygon(PackedVector2Array([tip + d * hs, tip + side * hs * 0.5, tip - side * hs * 0.5]), Color("#c8ccd4"))
	for sgn in [-1.0, 1.0]:
		_layer.draw_line(tail + d * hs * 0.4, tail - d * hs * 0.6 + side * sgn * hs * 0.5, Color("#e8e2d0"), aw * 0.8, true)

## Motion smears: the hand's sweep out of the quiver and the bow tip swinging
## up, kept for a few frames and drawn as fading ribbons.
func _trails(hand: Vector2, tip: Vector2) -> void:
	if _sk < 0.0 or _sk < _last_k:
		_trail_h.clear()
		_trail_b.clear()
	_last_k = _sk
	if _sk >= 0.08 and _sk <= 0.3:
		_trail_h.append(hand)
	if _sk >= 0.12 and _sk <= 0.34:
		_trail_b.append(tip)
	var ln: float = _str["len"]
	var fade := 1.0 - smoothstep(0.32, 0.46, _sk)
	for tr in [_trail_h, _trail_b]:
		while tr.size() > 14:
			tr.pop_front()
		_streaks(_smooth(tr), ln, fade)

## Catmull-Rom through the recorded points, so a few frames still make a
## round, even sweep.
func _smooth(tr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if tr.size() < 2:
		return out
	for i in tr.size() - 1:
		var p0: Vector2 = tr[maxi(0, i - 1)]
		var p1: Vector2 = tr[i]
		var p2: Vector2 = tr[i + 1]
		var p3: Vector2 = tr[mini(tr.size() - 1, i + 2)]
		for j in 6:
			var t := float(j) / 6.0
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3))
	out.append(tr[tr.size() - 1])
	return out

## A bundle of thin parallel speed lines along the path: the middle ones run
## the whole way, the outer ones are shorter and fainter, all fading at the tail.
func _streaks(path: PackedVector2Array, ln: float, fade: float, col := Color(0.9, 0.93, 1.0)) -> void:
	var n := path.size()
	if n < 3 or fade <= 0.0:
		return
	var gap := ln * 0.011
	for s in range(-4, 5):
		var o := absf(float(s)) / 4.0
		var start := int(float(n) * (0.1 + 0.45 * o))
		var end := n - 1 - int(float(n) * 0.08 * o)
		for i in range(maxi(1, start), end):
			var tg := (path[i] - path[i - 1]).normalized()
			var nm := Vector2(-tg.y, tg.x)
			var q := float(i - start) / float(maxi(1, end - start))
			var al := (0.65 - 0.45 * o) * q * fade
			_layer.draw_line(path[i - 1] + nm * gap * float(s), path[i] + nm * gap * float(s), Color(col, al), maxf(1.0, ln / 260.0), true)

## The loose: the arrow leaves as fading echoes of itself, and rings of air
## burst off it and roll forward, with a soft puff at the string.
func _loose_flash(mid: Vector2, grip: Vector2, ln: float, q: float) -> void:
	var d := (grip - mid).normalized()
	var side := Vector2(-d.y, d.x)
	var a := 1.0 - q
	var aw := maxf(1.5, ln / 105.0)
	# arrow echoes running ahead of the bow
	var head := grip + d * ln * (0.14 + 0.9 * q)
	for i in 4:
		var t := head - d * ln * 0.26 * float(i)
		var al := (0.75 - 0.17 * float(i)) * a
		var body := ln * 0.34
		_layer.draw_line(t - d * body, t, Color(0.95, 0.97, 1.0, al), aw * (1.0 - 0.15 * float(i)), true)
		var hs := ln * 0.04
		_layer.draw_colored_polygon(PackedVector2Array([t + d * hs, t + side * hs * 0.45, t - side * hs * 0.45]), Color(1, 1, 1, al))
	# rings of air bursting off the arrow, rolling forward and opening up
	for i in 3:
		var rq := clampf(q * 1.4 - float(i) * 0.18, 0.0, 1.0)
		if rq <= 0.0 or rq >= 1.0:
			continue
		var c := grip + d * ln * (0.16 + 0.3 * rq + 0.16 * float(i))
		var ry := ln * (0.08 + 0.2 * rq)
		var rx := ry * 0.38
		var pts := PackedVector2Array()
		for j in 15:
			var ang := lerpf(-1.25, 1.25, float(j) / 14.0)
			pts.append(c - d * rx * cos(ang) * -1.0 + side * ry * sin(ang))
		_layer.draw_polyline(pts, Color(0.9, 0.95, 1.0, 0.7 * (1.0 - rq)), maxf(1.2, ln / 120.0) * (1.6 - rq), true)
	# soft puff of air at the string
	for i in 5:
		var ang := float(i) / 4.0 * 2.2 - 1.1
		var v := (-d).rotated(ang)
		var pc := mid + v * ln * (0.03 + 0.1 * q)
		_layer.draw_circle(pc, ln * (0.018 + 0.03 * q), Color(1, 1, 1, 0.35 * a), true, -1.0, true)

# ---------------- the spear whirl ----------------
## From Yahya's spear reference: from guard the spear goes up and spins twice
## over the head in a low crouch, is cocked above the shoulder, then driven
## forward in a deep lunge with the cape flying, held, and brought back.
## Keys: [k, uarm_f, farm_f, spear, uarm_b, farm_b, lean, dx, thigh_f, shin_f,
## thigh_b, shin_b, cape]. The spear angle is unwrapped so it can spin.
const WHIRL := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.1, -2.5, -0.5, -2.3, -0.3, -0.6, -0.03, 0.0, -0.4, 0.55, 0.35, 0.3, 0.3],
	[0.42, -2.9, -0.25, -2.3 - 4.0 * PI, 0.6, -0.8, -0.06, 0.0, -0.7, 0.95, 0.5, 0.45, 0.6],
	[0.5, -2.7, -1.1, -1.75 - 4.0 * PI, -0.9, -0.4, -0.18, -4.0, -0.5, 0.7, 0.4, 0.35, 0.4],
	[0.58, -1.6, -0.05, -1.57 - 4.0 * PI, 1.1, -0.2, 0.36, 24.0, -1.0, 1.0, 0.85, 0.1, 0.9],
	[0.8, -1.58, -0.05, -1.57 - 4.0 * PI, 1.0, -0.2, 0.32, 23.0, -0.95, 0.95, 0.8, 0.1, 0.7],
	[1.0, -0.15, -1.25, -1.42 - 4.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
var _wk := -1.0           # where the whirl is (k), -1 = not whirling
var _trail_s: Array = []  # spear tip path

func _whirl(k: float) -> Vector2:
	_wk = k
	var r := _keyed(WHIRL, k, 1)
	_a("head", 0.1 * sin(clampf(k / 0.45, 0.0, 1.0) * PI))
	return r

## Spear twirl (planned like Yahya's animation-planning sheet: still frame =
## the idle guard, rough timing, keyframes, then in-betweens and extra spin
## frames): both hands bring the shaft to the chest, the spear spins three
## times round its middle in front of the body, then snaps forward at the foe
## and comes back to guard. The back hand stays on the shaft by the front one.
## Keys: [k, uarm_f, farm_f, spear, uarm_b, farm_b, lean, dx, thigh_f, shin_f,
## thigh_b, shin_b, cape]; segment 1 is the even-speed spin.
const TWIRL := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.12, -0.55, -1.35, -1.0, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.25],
	[0.74, -0.55, -1.35, -1.0 - 6.0 * PI, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.45],
	[0.84, -1.45, -0.1, -1.57 - 6.0 * PI, 0.9, -0.3, 0.26, 14.0, -0.8, 0.9, 0.7, 0.15, 0.7],
	[0.9, -1.45, -0.1, -1.57 - 6.0 * PI, 0.9, -0.3, 0.24, 13.0, -0.75, 0.85, 0.65, 0.15, 0.6],
	[1.0, -0.15, -1.25, -1.42 - 6.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
## Victory: two spins, then the spear is planted upright at the side, held.
const TWIRL_WIN_T := 2.4
const TWIRL_WIN := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.08, -0.55, -1.35, -1.0, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.25],
	[0.48, -0.55, -1.35, -1.0 - 4.0 * PI, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.45],
	[0.58, -0.35, -0.6, -3.14 - 4.0 * PI, -0.5, -1.4, -0.06, 0.0, -0.1, 0.1, 0.12, 0.05, 0.2],
	[0.92, -0.35, -0.6, -3.14 - 4.0 * PI, -0.5, -1.4, -0.06, 0.0, -0.1, 0.1, 0.12, 0.05, 0.15],
	[1.0, -0.15, -1.25, -1.42 - 4.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
var _tk := -1.0           # spin speed blur 0..1 while twirling, -1 = not twirling
var _tk_tbl: Array = []

func _twirl(k: float, tbl: Array, spin: int) -> Vector2:
	var r := _keyed(tbl, k, spin)
	var a0 := float(tbl[spin][0])
	var a1 := float(tbl[spin + 1][0])
	# blur only while the spear really spins (in-between "extra spin frames")
	_tk = clampf(minf((k - a0) / 0.05, (a1 - k) / 0.05), 0.0, 1.0) if k > a0 and k < a1 else -1.0
	if k > a0 and k < a1:
		# a light bounce in the knees with every turn
		var b := absf(sin((k - a0) / (a1 - a0) * PI * 3.0))
		_a("thigh_f", ang["thigh_f"] - 0.12 * b)
		_a("shin_f", ang["shin_f"] + 0.22 * b)
		_a("thigh_b", ang["thigh_b"] - 0.1 * b)
		_a("shin_b", ang["shin_b"] + 0.2 * b)
		_a("head", 0.06 * b)
		# the hands roll over each other with the shaft: forearms circle a
		# little, wrists turn and the fingers loosen and close on every turn
		var ph := float(_wt.get("weapon", 0.0))
		_a("farm_f", ang["farm_f"] + 0.16 * sin(ph))
		_a("uarm_f", ang["uarm_f"] + 0.08 * cos(ph))
		_a("farm_b", ang["farm_b"] + 0.16 * sin(ph + PI))
		_a("uarm_b", ang["uarm_b"] + 0.08 * cos(ph + PI))
		_roll_hands(ph, maxf(_tk, 0.0))
	return r

## Spear hands cut off the forearm art: wrist (the fist) and fingers, so the
## twirl can turn them on their own. The forearm keeps the rest.
## Row where the cuff ends and the fist starts, per rig (atlas pixels from the
## top of the forearm); other spear rigs cut at HAND_AT of the forearm.
const HAND_CUT := {"hero_spears": 82.0, "foe_spears": 86.0}
const HAND_AT := 0.72
var _hands := {}   # forearm name -> {hand, fingers, full, cut}

func _cut_hands(id: String, tex: Texture2D) -> void:
	for fa in ["farm_f", "farm_b"]:
		if not parts.has(fa):
			continue
		var info: Dictionary = parts[fa]
		var spr: Sprite2D = info["spr"]
		var full := spr.region_rect
		var pv: Vector2 = info["pivot"]
		var cut := float(HAND_CUT.get(id, full.size.y * HAND_AT))
		var fcut := cut + (full.size.y - cut) * 0.48   # knuckles
		var hand := Sprite2D.new()
		hand.texture = tex
		hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hand.centered = false
		hand.region_enabled = true
		hand.region_rect = Rect2(full.position.x, full.position.y + cut, full.size.x, fcut - cut)
		hand.offset = Vector2(-pv.x, 0.0)
		hand.position = Vector2(0.0, cut - pv.y)
		hand.visible = false
		var fing := Sprite2D.new()
		fing.texture = tex
		fing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		fing.centered = false
		fing.region_enabled = true
		fing.region_rect = Rect2(full.position.x, full.position.y + fcut, full.size.x, full.size.y - fcut)
		fing.offset = Vector2(-pv.x, -1.0)   # one row of overlap at the knuckles
		fing.position = Vector2(0.0, fcut - cut)
		hand.add_child(fing)
		spr.add_child(hand)
		_hands[fa] = {"hand": hand, "fingers": fing, "full": full, "cut": cut}

## Turn the spear hands with the spin: ph = the shaft's world angle, a = how
## much (0 = the painted forearm as it is). The wrist rocks and rolls (the fist
## narrows edge-on and darkens on the palm side); the fingers open a little
## each time the shaft runs through them and close again.
func _roll_hands(ph: float, a: float) -> void:
	for fa in _hands:
		var h: Dictionary = _hands[fa]
		var spr: Sprite2D = parts[fa]["spr"]
		var hand: Sprite2D = h["hand"]
		var fing: Sprite2D = h["fingers"]
		var full: Rect2 = h["full"]
		if a <= 0.0:
			if hand.visible:
				hand.visible = false
				spr.region_rect = full
			continue
		if not hand.visible:
			hand.visible = true
			spr.region_rect = Rect2(full.position, Vector2(full.size.x, float(h["cut"]) + 1.0))
		var p := ph + (PI if fa == "farm_b" else 0.0)
		var c := cos(p)
		# the fist turns on the wrist: narrower edge-on, never flat
		hand.rotation = a * 0.22 * sin(p)
		hand.scale = Vector2(lerpf(1.0, 0.74 + 0.26 * absf(c), a), 1.0 + a * 0.05 * (1.0 - absf(c)))
		# palm side a shade darker
		var dk := lerpf(1.0, 0.82, a * clampf(-c * 3.0, 0.0, 1.0))
		hand.self_modulate = Color(dk, dk, dk)
		fing.self_modulate = Color(dk, dk, dk)
		# the fingers ease open as the shaft rolls through and grip again
		var op := maxf(0.0, sin(p * 2.0))
		fing.rotation = a * 0.16 * op
		fing.scale = Vector2(1.0, 1.0 - a * 0.12 * op)

## Interpolates a key table; segment `spin` turns the spear at an even speed.
func _keyed(keys: Array, k: float, spin: int) -> Vector2:
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var lin := clampf((k - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var u := smoothstep(float(a[0]), float(b[0]), k)
	var names := ["uarm_f", "farm_f", "", "uarm_b", "farm_b"]
	for j in names.size():
		if names[j] != "":
			_a(names[j], lerpf(a[j + 1], b[j + 1], u))
	_w("weapon", lerpf(a[3], b[3], lin if i == spin else u))
	# leg angles are kept in the world: the thighs take off the body's lean
	var ln := lerpf(a[6], b[6], u)
	var legs := ["thigh_f", "shin_f", "thigh_b", "shin_b", "cape"]
	for j in legs.size():
		_a(legs[j], lerpf(a[8 + j], b[8 + j], u) - (ln if legs[j].begins_with("thigh") else 0.0))
	return Vector2(ln, lerpf(a[7], b[7], u))

func _spear_tip() -> Vector2:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	return spr.transform * (Vector2(info["pivot"].x, sz.y - 2.0) + spr.offset)

## Speed lines behind the spear point while it spins and while it drives in.
func _draw_spear() -> void:
	if _ck >= 0.0:
		_draw_charge()
		return
	if _tk >= 0.0:
		_draw_twirl()
		return
	if _wk < 0.0 or _wk < _last_k:
		_trail_s.clear()
	_last_k = _wk
	if _wk < 0.0:
		return
	var tip := _spear_tip()
	if (_wk >= 0.08 and _wk <= 0.46) or (_wk >= 0.5 and _wk <= 0.6):
		_trail_s.append(tip)
	elif _wk > 0.46 and _wk < 0.5:
		_trail_s.clear()
	while _trail_s.size() > 10:
		_trail_s.pop_front()
	var ln: float = parts["weapon"]["size"].y
	var fade := 1.0 - smoothstep(0.62, 0.72, _wk) if _wk > 0.5 else 1.0 - smoothstep(0.44, 0.5, _wk)
	var path := _smooth(_trail_s)
	# a soft glow under the speed lines, then the lines themselves
	if path.size() > 2 and fade > 0.0:
		var n := path.size()
		for i in range(1, n):
			var q := float(i) / float(n)
			_layer.draw_line(path[i - 1], path[i], Color(0.75, 0.88, 1.0, 0.16 * q * fade), ln * 0.09 * q + 2.0, true)
	_streaks(path, ln * 1.5, fade)
	_streaks(path, ln * 0.7, fade * 0.8)
	if _wk >= 0.52 and _wk < 0.72:
		_thrust_fx(tip, ln, (_wk - 0.52) / 0.2)

## The twirl's spin blur: a pale disc where the shaft sweeps, and arcs of
## speed lines behind both ends.
func _draw_twirl() -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var hub := spr.position
	var tip := _spear_tip()
	var butt := spr.transform * (Vector2(info["pivot"].x, 2.0) + spr.offset)
	var rt := tip.distance_to(hub)
	var rb := butt.distance_to(hub)
	var a := _tk
	_layer.draw_circle(hub, maxf(rt, rb), Color(0.85, 0.92, 1.0, 0.07 * a))
	_layer.draw_arc(hub, rt * 0.98, 0.0, TAU, 48, Color(0.92, 0.96, 1.0, 0.22 * a), maxf(1.5, sz.y * 0.012), true)
	var at := (tip - hub).angle()
	var ab := (butt - hub).angle()
	# speed arcs trail behind each end (the spin turns the angle down)
	for i in 4:
		var w := maxf(1.2, sz.y * (0.018 - i * 0.003))
		var col := Color(1, 1, 1, (0.75 - i * 0.16) * a)
		_layer.draw_arc(hub, rt * (1.0 - i * 0.07), at, at + 1.1 - i * 0.18, 12, col, w, true)
		_layer.draw_arc(hub, rb * (1.0 - i * 0.07), ab, ab + 1.1 - i * 0.18, 12, col, w, true)

## The drive: long lines running on ahead of the point, rings of air bursting
## off it and a glint on the blade.
func _thrust_fx(tip: Vector2, ln: float, q: float, col := Color(0.92, 0.96, 1.0)) -> void:
	var spr: Sprite2D = parts["weapon"]["spr"]
	var d := (tip - spr.position).normalized()
	var side := Vector2(-d.y, d.x)
	var a := 1.0 - q
	var w := maxf(1.2, ln / 180.0)
	for i in 7:
		var o := float(i) - 3.0
		var off := side * o * ln * 0.022
		var st := tip + d * ln * (0.02 + 0.12 * q + 0.04 * absf(o)) + off
		var l := ln * (0.42 - 0.05 * absf(o))
		_layer.draw_line(st, st + d * l, Color(col, (0.85 - 0.18 * absf(o)) * a), w, true)
	for i in 3:
		var rq := clampf(q * 1.5 - float(i) * 0.2, 0.0, 1.0)
		if rq <= 0.0 or rq >= 1.0:
			continue
		var c := tip + d * ln * (0.05 + 0.3 * rq + 0.1 * float(i))
		var ry := ln * (0.05 + 0.13 * rq)
		var pts := PackedVector2Array()
		for j in 15:
			var ang := lerpf(-1.25, 1.25, float(j) / 14.0)
			pts.append(c + d * ry * 0.38 * cos(ang) + side * ry * sin(ang))
		_layer.draw_polyline(pts, Color(col, 0.75 * (1.0 - rq)), w * (1.8 - rq), true)
	# glint on the point
	var g := sin(clampf(q * 2.0, 0.0, 1.0) * PI)
	if g > 0.0:
		var r := ln * 0.06 * g
		_layer.draw_line(tip - d * r, tip + d * r, Color(1, 1, 1, g), w * 1.5, true)
		_layer.draw_line(tip - side * r * 0.6, tip + side * r * 0.6, Color(1, 1, 1, g), w * 1.5, true)

# ---------------- Sunbolt Sweep (spear move, tier 1) ----------------
## From Yahya's spear skill reference: the spear is raised up and back while
## golden lightning crackles round its head and butt, then it sweeps over the
## top in a great golden crescent, whirls once in front and is driven through
## the foe in a lunge, bolts running down the line. Same columns as WHIRL.
const CHARGE := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.08, -0.7, -1.5, -3.78, -2.3, -0.5, -0.08, -2.0, -0.5, 0.6, 0.55, 0.35, 0.3],
	[0.34, -0.75, -1.45, -3.82, -2.35, -0.5, -0.1, -2.0, -0.52, 0.62, 0.56, 0.36, 0.35],
	[0.48, -1.0, -0.3, -1.1, -0.6, -0.5, 0.25, 8.0, -0.7, 0.8, 0.6, 0.2, 0.7],
	[0.62, -1.4, -0.2, -1.1 + TAU, -0.4, -0.5, 0.1, 6.0, -0.7, 0.8, 0.6, 0.2, 0.6],
	[0.74, -1.6, -0.05, -1.57 + TAU, 1.1, -0.2, 0.36, 26.0, -1.0, 1.0, 0.85, 0.1, 0.9],
	[0.88, -1.58, -0.05, -1.57 + TAU, 1.0, -0.2, 0.32, 25.0, -0.95, 0.95, 0.8, 0.1, 0.7],
	[1.0, -0.15, -1.25, -1.42 + TAU, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const GOLD := Color(1.0, 0.86, 0.45)
const GOLD_HI := Color(1.0, 0.97, 0.82)
var _ck := -1.0               # where Sunbolt Sweep is (k), -1 = not playing
var _sweep_t: Array = []      # tip path of the sweep
var _sweep_m: Array = []      # a point down the shaft, for the crescent's inner edge

var _smoke: Node2D           # smoke at the feet (behind the body)
const BOBS := 3.0             # how many times the body sinks while charging

## 0 = standing, 1 = deepest crouch; three even sinks while the spear charges.
static func _charge_bob(k: float) -> float:
	if k < 0.08 or k > 0.4:
		return 0.0
	var env := smoothstep(0.08, 0.12, k) * (1.0 - smoothstep(0.34, 0.4, k))
	var ph := (k - 0.08) / 0.3 * BOBS
	return env * (0.5 - 0.5 * cos(ph * TAU))

## Dust and smoke rolling out from the feet while the spear charges: a puff
## each time the body sinks, plus a steady drift, tinted by the gold light.
func _draw_smoke() -> void:
	if _ck < 0.04 or _ck > 0.62 or not parts.has("weapon"):
		return
	var ln: float = parts["weapon"]["size"].y
	var fx := 0.0
	for n in ["shin_f", "shin_b"]:
		fx += (parts[n]["spr"] as Sprite2D).position.x * 0.5
	var life := 0.2
	for i in 26:
		# births: the first 3 x 6 come in bursts at the bottom of each sink
		var born: float
		var burst := i < 18
		if burst:
			var bi := floorf(float(i) / 6.0)
			born = 0.08 + (bi + 0.5) / BOBS * 0.3 - 0.01 + 0.02 * _rnd(float(i) * 1.3)
		else:
			born = 0.06 + 0.32 * float(i - 18) / 8.0
		var age := (_ck - born) / life
		if age < 0.0 or age > 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var r0 := _rnd(float(i) * 7.1)
		var spread := ln * (0.12 + 0.5 * age) * (1.0 if burst else 0.55) * (0.7 + 0.6 * r0)
		var p := Vector2(fx + side * spread, -ln * (0.01 + (0.08 if burst else 0.18) * age * (0.6 + 0.6 * _rnd(float(i) * 3.7))))
		var rad := ln * (0.035 + 0.08 * age) * (0.8 + 0.5 * r0)
		var al := (1.0 - age) * minf(1.0, age * 6.0) * (0.22 if burst else 0.14)
		var grey := 0.6 + 0.2 * r0
		# a soft, flat cloud of a few lobes
		for j in 4:
			var o := Vector2((float(j) - 1.5) * rad * 0.7, -absf(float(j) - 1.5) * rad * -0.15 - rad * 0.2 * _rnd(float(i * 4 + j)))
			var rr := rad * (0.75 + 0.35 * _rnd(float(i * 4 + j) + 0.5))
			_smoke.draw_circle(p + o, rr, Color(grey, grey * 0.95, grey * 0.88, al), true, -1.0, true)
		_smoke.draw_circle(p + Vector2(0, -rad * 0.35), rad * 0.5, Color(1.0, 0.93, 0.72, al * 0.6), true, -1.0, true)

static func _rnd(n: float) -> float:
	var v := sin(n * 12.9898) * 43758.5453
	return v - floorf(v)

## A jagged bolt from p, about len long, heading roughly along dir.
func _bolt(p: Vector2, dir: Vector2, len: float, seed: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array([p])
	var side := Vector2(-dir.y, dir.x)
	var q := p
	for i in 5:
		q += dir * len / 5.0 + side * (_rnd(seed + float(i) * 7.1) - 0.5) * len * 0.5
		pts.append(q)
	_layer.draw_polyline(pts, col, w, true)

func _crackle(c: Vector2, ln: float, k: float, a: float) -> void:
	var f := floorf(k * 60.0)
	var w := maxf(1.6, ln / 120.0)
	# a jagged ring of lightning round the point, redrawn every few frames
	var ring := PackedVector2Array()
	var r0 := ln * 0.2
	for i in 15:
		var ang := float(i) / 14.0 * TAU
		var rr := r0 * (0.65 + 0.7 * _rnd(f * 1.7 + float(i) * 3.3))
		ring.append(c + Vector2(cos(ang), sin(ang)) * rr)
	_layer.draw_polyline(ring, Color(1, 1, 1, 0.55 * a), w * 2.2, true)
	_layer.draw_polyline(ring, Color(GOLD_HI if int(f) % 2 == 0 else GOLD, a), w, true)
	# bolts flying out of it
	for i in 8:
		var sd := f * 3.1 + float(i) * 11.7
		var ang := _rnd(sd) * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var len := ln * (0.18 + 0.2 * _rnd(sd + 1.0))
		_bolt(c + dir * r0 * 0.5, dir, len, sd, Color(1, 1, 1, 0.45 * a), w * 2.0)
		_bolt(c + dir * r0 * 0.5, dir, len, sd, Color(GOLD_HI if int(f + float(i)) % 3 == 0 else GOLD, a), w)
	_layer.draw_circle(c, ln * 0.05, Color(GOLD_HI, 0.6 * a), true, -1.0, true)

func _draw_charge() -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var ln: float = info["size"].y
	var tip := _spear_tip()
	var butt := spr.transform * (Vector2(info["pivot"].x, 2.0) + spr.offset)
	var mid := spr.position.lerp(tip, 0.72)
	if _ck < _last_k:
		_sweep_t.clear()
		_sweep_m.clear()
		_trail_s.clear()
	_last_k = _ck
	# charge: lightning round the head and the butt
	if _ck >= 0.06 and _ck < 0.4:
		var a := smoothstep(0.06, 0.12, _ck) * (1.0 - smoothstep(0.36, 0.4, _ck))
		a *= 0.7 + 0.3 * _charge_bob(_ck) / maxf(0.01, smoothstep(0.08, 0.12, _ck) * (1.0 - smoothstep(0.34, 0.4, _ck)))
		_crackle(tip, ln, _ck, a)
		_crackle(butt, ln * 0.8, _ck + 0.5, a * 0.9)
		# bolts running along the shaft
		var sd2 := floorf(_ck * 60.0)
		var sh := (tip - butt)
		for i in 4:
			var p0 := butt + sh * (0.15 + 0.2 * float(i))
			var side := Vector2(-sh.y, sh.x).normalized() * (1.0 if i % 2 == 0 else -1.0)
			_bolt(p0, (sh.normalized() + side * 0.6).normalized(), ln * 0.22, sd2 + float(i) * 9.0, Color(GOLD, 0.85 * a), maxf(1.4, ln / 150.0))
	# the sweep: a filled golden crescent between the tip and the shaft
	if _ck >= 0.34 and _ck <= 0.5:
		_sweep_t.append(tip)
		_sweep_m.append(mid)
	if _sweep_t.size() > 2 and _ck < 0.6:
		var fade := 1.0 - smoothstep(0.5, 0.6, _ck)
		var outer := _smooth(_sweep_t)
		var inner := _smooth(_sweep_m)
		# brightest at the head of the swing, fading towards its tail
		var n := mini(outer.size(), inner.size())
		for i in range(1, n):
			var q := float(i) / float(n)
			var c := GOLD.lerp(GOLD_HI, q)
			_layer.draw_colored_polygon(PackedVector2Array([outer[i - 1], outer[i], inner[i], inner[i - 1]]), Color(c, 0.7 * q * q * fade))
		for i in range(1, outer.size()):
			var q2 := float(i) / float(outer.size())
			_layer.draw_line(outer[i - 1], outer[i], Color(1, 1, 1, 0.95 * q2 * fade), maxf(2.0, ln / 60.0) * q2 + 1.0, true)
		for i in range(2, outer.size(), 3):
			var od := (outer[i] - outer[i - 1]).normalized()
			for sgi in 2:
				var sgn := -1.0 if sgi == 0 else 1.0
				var sd3 := float(i) * 2.0 + sgn + floorf(_ck * 50.0)
				_bolt(outer[i], od.rotated(-1.2 * sgn + 0.4), ln * (0.12 + 0.12 * _rnd(sd3)), sd3, Color(1, 1, 1, 0.5 * fade), maxf(2.4, ln / 90.0))
				_bolt(outer[i], od.rotated(-1.2 * sgn + 0.4), ln * (0.12 + 0.12 * _rnd(sd3)), sd3, Color(GOLD, 0.95 * fade), maxf(1.4, ln / 150.0))
	# the whirl in front: golden speed lines
	if _ck >= 0.48 and _ck <= 0.66:
		_trail_s.append(tip)
		while _trail_s.size() > 12:
			_trail_s.pop_front()
	if _ck >= 0.48 and _ck < 0.74:
		var f2 := 1.0 - smoothstep(0.66, 0.74, _ck)
		var path := _smooth(_trail_s)
		_streaks(path, ln * 1.5, f2, GOLD)
		_streaks(path, ln * 0.7, f2 * 0.8, GOLD_HI)
		for i in range(4, path.size(), 8):
			var pd := (path[i] - path[i - 1]).normalized()
			var sd4 := float(i) + floorf(_ck * 50.0)
			_bolt(path[i], pd.rotated(1.3 if i % 16 == 4 else -1.3), ln * 0.2, sd4, Color(GOLD, 0.9 * f2), maxf(1.4, ln / 150.0))
		if _ck < 0.66:
			_crackle(tip, ln * 0.7, _ck, 0.8)
	# the drive: lines, rings and bolts down the line
	if _ck >= 0.68 and _ck < 0.9:
		var q := (_ck - 0.68) / 0.22
		_thrust_fx(tip, ln, q, GOLD_HI)
		var d := (tip - spr.position).normalized()
		for i in 7:
			var bd := d.rotated((float(i) - 3.0) * 0.28)
			var sd5 := floorf(_ck * 50.0) + float(i) * 5.0
			_bolt(tip + d * ln * 0.04 * float(i % 3), bd, ln * (0.3 + 0.3 * q), sd5, Color(1, 1, 1, 0.45 * (1.0 - q)), maxf(2.4, ln / 90.0))
			_bolt(tip + d * ln * 0.04 * float(i % 3), bd, ln * (0.3 + 0.3 * q), sd5, Color(GOLD_HI if i % 2 == 0 else GOLD, 0.95 * (1.0 - q)), maxf(1.4, ln / 150.0))
		if q < 0.6:
			_crackle(tip, ln * 0.8, _ck, 1.0 - q / 0.6)
