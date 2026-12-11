## Cut-out character with bones (Spine/Rive style): head, torso, cape, two arms
## (upper + forearm), two legs (thigh + shin), weapon. The parts come from
## assets/art/rigs/<id>.png, laid out by tools/build_rig.py (RigData).
## Angles are radians relative to the parent bone, positive = clockwise.
## The rig faces right; its origin is the ground point between the feet.
class_name Rig
extends Node2D

const BACK := Color(0.74, 0.74, 0.82)

var parts := {}      # name -> {spr, pivot, parent, at}
var order: Array = []  # parents before children
var ang := {}
var height := 1.0    # rest height in atlas pixels (feet to top of head)
var ground := 0.0    # rest y of the soles below the root pivot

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
		if n.ends_with("_b"):
			s.modulate = BACK
		add_child(s)
		parts[n] = {"spr": s, "pivot": pv, "parent": String(p["parent"]), "at": Vector2(p["at"][0], p["at"][1]), "size": Vector2(r[2], r[3])}
	# parents first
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
	# rest pose: measure the height and where the soles are
	var w := _solve(Vector2.ZERO, 0.0)
	var top := INF
	var bot := -INF
	for n in order:
		var info: Dictionary = parts[n]
		var pos: Vector2 = w[n][0]
		var sz: Vector2 = info["size"]
		top = minf(top, pos.y - info["pivot"].y)
		bot = maxf(bot, pos.y - info["pivot"].y + sz.y)
	ground = bot
	height = bot - top

## Forward kinematics: world pivot position and angle of every part.
func _solve(root_pos: Vector2, root_ang: float) -> Dictionary:
	var w := {}
	for n in order:
		var info: Dictionary = parts[n]
		var par: String = info["parent"]
		if par == "":
			w[n] = [root_pos, root_ang + ang[n]]
		else:
			var pw: Array = w[par]
			var pinfo: Dictionary = parts[par]
			var rel: Vector2 = (info["at"] - pinfo["pivot"]).rotated(pw[1])
			w[n] = [pw[0] + rel, pw[1] + ang[n]]
	return w

## The lowest point of a shin (sole) for the current angles.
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

## anim: idle | walk | attack | hit | cheer | die (same names as Puppet).
func pose(a: String, k: float, time: float) -> void:
	for n in ang:
		ang[n] = 0.0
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
			_a("uarm_f", -0.35 + 0.04 * br)
			_a("farm_f", -1.0)
			_a("weapon", -0.75)
			_a("uarm_b", 0.18 - 0.03 * br)
			_a("farm_b", -0.35)
			_a("cape", 0.06 + 0.03 * sin(time * 1.7))
		"walk":
			var p := time * 10.5
			var s := sin(p)
			var c := cos(p)
			_a("thigh_f", -0.5 * s)
			_a("thigh_b", 0.5 * s)
			_a("shin_f", 0.12 + 0.75 * maxf(0.0, c))
			_a("shin_b", 0.12 + 0.75 * maxf(0.0, -c))
			_a("uarm_f", -0.3 + 0.2 * s)
			_a("farm_f", -0.95 - 0.15 * maxf(0.0, -s))
			_a("weapon", -0.75)
			_a("uarm_b", -0.45 * s)
			_a("farm_b", -0.35 - 0.3 * maxf(0.0, s))
			_a("torso", -0.06)
			_a("head", 0.03)
			_a("cape", 0.2 + 0.08 * sin(p * 2.0))
		"attack":
			# wind up over the shoulder, then cut down and through
			var wind := clampf(k / 0.35, 0.0, 1.0)
			var cut := clampf((k - 0.35) / 0.25, 0.0, 1.0)
			var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
			var u := lerpf(lerpf(-0.35, 2.7, wind), -1.25, cut)
			var f := lerpf(lerpf(-1.0, -0.9, wind), -0.15, cut)
			var wv := lerpf(lerpf(-0.75, -0.2, wind), -1.35, cut)
			lean = lerpf(lerpf(0.0, 0.08, wind), -0.2, cut)
			dx = lerpf(lerpf(0.0, -4.0, wind), 10.0, cut)
			u = lerpf(u, -0.35, back)
			f = lerpf(f, -1.0, back)
			wv = lerpf(wv, -0.75, back)
			lean = lerpf(lean, 0.0, back)
			dx = lerpf(dx, 0.0, back)
			_a("uarm_f", u)
			_a("farm_f", f)
			_a("weapon", wv)
			_a("uarm_b", lerpf(0.2, -0.6, cut))
			_a("farm_b", -0.5)
			var st := cut * (1.0 - back)
			_a("thigh_f", -0.12 - 0.45 * st)
			_a("shin_f", 0.12 + 0.3 * st)
			_a("thigh_b", 0.14 + 0.35 * st)
			_a("shin_b", 0.05 + 0.25 * st)
			_a("cape", 0.1 + 0.3 * cut * (1.0 - back))
		"hit":
			var h := sin(k * PI)
			lean = 0.22 * h
			dx = -6.0 * h
			_a("head", 0.25 * h)
			_a("uarm_f", -0.35 + 0.8 * h)
			_a("farm_f", -1.0)
			_a("weapon", -0.75)
			_a("uarm_b", 0.5 * h)
			_a("thigh_f", -0.12 - 0.2 * h)
			_a("thigh_b", 0.14 + 0.1 * h)
			_a("shin_b", 0.05 + 0.3 * h)
		"cheer":
			var j := absf(sin(time * 6.0))
			lift = j * 14.0
			_a("uarm_f", -2.9 + 0.15 * sin(time * 12.0))
			_a("farm_f", -0.2)
			_a("weapon", -0.1)
			_a("uarm_b", -0.6)
			_a("farm_b", -1.2)
			_a("thigh_f", -0.25 * j)
			_a("shin_f", 0.4 * j)
			_a("thigh_b", 0.2 * j)
			_a("shin_b", 0.5 * j)
			_a("head", -0.1)
			_a("cape", 0.15 + 0.2 * j)
		"die":
			var q := clampf(k, 0.0, 1.0)
			_a("uarm_f", 0.8 * q)
			_a("farm_f", -0.3)
			_a("weapon", -0.75 + 1.4 * q)
			_a("uarm_b", 0.6 * q)
			_a("head", 0.3 * q)
			_a("thigh_f", -0.4 * q)
			_a("shin_f", 0.6 * q)
			_a("shin_b", 0.4 * q)
		_:
			pass
	_a("torso", ang.get("torso", 0.0) + lean)
	# put the root so the lower sole touches the ground (y = 0)
	var w := _solve(Vector2.ZERO, 0.0)
	var low := maxf(_sole(w, "shin_f"), _sole(w, "shin_b"))
	if low == 0.0:
		low = ground
	var root := Vector2(dx, -low - lift)
	w = _solve(root, 0.0)
	for n in order:
		var s: Sprite2D = parts[n]["spr"]
		s.position = w[n][0]
		s.rotation = w[n][1]
