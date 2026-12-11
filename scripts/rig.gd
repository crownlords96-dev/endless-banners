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
	_add_smear()

## The motion smear follows the held weapon (not bows or potions).
func _add_smear() -> void:
	if not parts.has("weapon") or kind == "bow" or kind == "potion":
		return
	var sm := Smear.new()
	add_child(sm)
	sm.setup(parts["weapon"]["spr"], kind)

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

## anim: idle | walk | attack | hit | cheer | die (same names as Puppet).
func pose(a: String, k: float, time: float) -> void:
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
	match kind:
		"spear":
			_a("uarm_f", lerpf(lerpf(-0.15, 0.35, wind), -1.25, st))
			_a("farm_f", lerpf(lerpf(-1.25, -1.6, wind), -0.25, st))
			_w("weapon", -1.5)
			_a("uarm_b", lerpf(-0.75, -1.2, st))
			_a("farm_b", lerpf(-0.9, -0.4, st))
			_lean = lerpf(0.06 * wind, -0.22, st)
			_dx = lerpf(-4.0 * wind, 16.0, st)
		"bow":
			var draw := clampf(k / 0.55, 0.0, 1.0) * (1.0 - back)
			_a("uarm_f", lerpf(-0.25, -1.5, minf(1.0, draw * 2.0)))
			_a("farm_f", lerpf(-0.55, -0.05, minf(1.0, draw * 2.0)))
			_w("weapon", lerpf(0.2, 0.0, minf(1.0, draw * 2.0)))
			_a("uarm_b", lerpf(0.1, -1.55, minf(1.0, draw * 2.0)))
			_a("farm_b", lerpf(-0.4, -1.5 - 0.8 * draw, minf(1.0, draw * 2.0)))
			if k > 0.6 and k < 0.8:
				_a("farm_b", -0.9)
			_lean = 0.05 * draw
			_dx = -2.0 * draw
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

## Special moves (battle skills): spin, rise, thrust, slam, cast. k = 0..1.
func move_pose(m: String, k: float, time: float) -> void:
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
