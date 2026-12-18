class_name Wounds
extends RefCounted
## Wounds that build up through a duel (Yahya, Dec 14):
##   half health    - cuts on the face and body, the shoulder plate breaks off
##                    and a lock of hair is cut away
##   quarter health - more cuts and grime; a chest plate breaks off; a shield
##                    splits in two
##   1/8 health     - the back leg is cut off at the hip and falls (thigh, shin
##                    and foot together); the hip drips blood; the fighter hops,
##                    walks slower and strikes less often
## Yahya first chose no cut limbs (Play rating ~12+), then asked for the whole
## leg to come off (Dec 14): the game's content rating is Mature 17+ / PEGI 18.
## Everything that falls stays on the ground, with a pool of blood under it,
## until the duel ends. The rig shows the hurt parts (Rig.set_wound / cut_off).

const HALF := 0.5
const QUARTER := 0.25
const LAST := 0.12
const LIMP_SPEED := 0.55     # walk speed with one leg
const LIMP_SLOW := 1.35      # cooldowns / foe wind-ups with one leg
const ARM_SLOW := 1.15       # cooldowns with one arm
const G := 300.0             # how fast falling pieces drop (field px / s^2, before scale)

var b                        # the battle (scripts/battle.gd)
var st := {}                 # side -> {stage, arm, leg}
var pieces: Array = []       # fallen parts on the ground
var pools: Array = []        # blood pools under them
var drips: Array = []        # drops running off a stump
var _drip_t := {}

func _init(battle) -> void:
	b = battle

func reset() -> void:
	st.clear()
	pieces.clear()
	pools.clear()
	drips.clear()
	_drip_t.clear()
	for s in [b.spr_p, b.spr_e]:
		if s != null and s.rig != null:
			s.rig.heal_wounds()

func state(u: Dictionary) -> Dictionary:
	var sd := String(u["side"])
	if not st.has(sd):
		st[sd] = {"stage": 0, "arm": false, "leg": false}
	return st[sd]

## Walk speed factor (1 = unhurt).
func speed(u: Dictionary) -> float:
	return LIMP_SPEED if bool(state(u)["leg"]) else 1.0

## Cooldown factor (1 = unhurt): a hopping fighter strikes less often.
func slow(u: Dictionary) -> float:
	var s := state(u)
	return (LIMP_SLOW if bool(s["leg"]) else 1.0) * (ARM_SLOW if bool(s["arm"]) else 1.0)

## The bob of hopping on one leg (field px, up is negative).
func hop(u: Dictionary, t: float) -> float:
	if not bool(state(u)["leg"]) or not bool(u["moving"]):
		return 0.0
	return -absf(sin(t * 7.5)) * 2.2 * b._sc()

func _puppet(u: Dictionary):
	return b.spr_p if String(u["side"]) == "p" else b.spr_e

func _rig(u: Dictionary):
	var s = _puppet(u)
	if s == null or not s.has_rig() or s.view == null:
		return null
	if String(s.rig.view) != "side":
		return null
	return s.rig

func tick(delta: float) -> void:
	for u in [b.p, b.e]:
		if u.is_empty():
			continue
		var rig = _rig(u)
		if rig == null or bool(u.get("boss", false)):
			continue
		var s := state(u)
		var hp := float(u["hp"])
		var fr := hp / maxf(1.0, float(u["max"]))
		if hp <= 0.0:
			# an archer's bow snaps in two as they fall (when the damage sheet has it)
			if not bool(s.get("bow", false)) and String(rig.kind) == "bow":
				s["bow"] = true
				if _debris(u, rig, "weapon", "bow_a", 0.28):
					_debris(u, rig, "weapon", "bow_b", 0.72)
					rig.snap_bow()
			# a spearman's spear snaps in two as he falls (when the damage sheet has it)
			if not bool(s.get("spear", false)) and String(rig.kind) == "spear":
				s["spear"] = true
				if _debris(u, rig, "weapon", "spear_a", 0.3):
					_debris(u, rig, "weapon", "spear_b", 0.7)
					rig.cut_off("weapon")
			# a sword snaps in two as its owner falls (when the damage sheet has it)
			if not bool(s.get("blade", false)) and String(rig.kind) == "sword":
				s["blade"] = true
				if _debris(u, rig, "weapon", "blade_a", 0.75):
					_debris(u, rig, "weapon", "blade_b", 0.3)
					rig.snap_weapon()
			continue
		if fr <= HALF and int(s["stage"]) < 1:
			s["stage"] = 1
			rig.set_wound(1)
			if not _debris(u, rig, "uarm_f", "shoulder"):
				_break(u, rig, "uarm_f", Rect2(0.0, 0.0, 1.0, 0.4), 0.0)      # shoulder plate
			if not _debris(u, rig, "head", "hair"):
				_break(u, rig, "head", Rect2(0.0, 0.0, 0.42, 0.3), 0.0, false)  # a lock of hair
		if fr <= QUARTER and int(s["stage"]) < 2:
			s["stage"] = 2
			rig.set_wound(2)
			if rig.parts.has("shield"):
				# the two halves Yahya drew, else the shield's own picture cut in two
				if _debris(u, rig, "shield", "shield_a", 0.5, 0.3):
					_debris(u, rig, "shield", "shield_b", 0.5, 0.72)
				else:
					_break(u, rig, "shield", Rect2(0.0, 0.0, 1.0, 0.52), 0.0)
					_break(u, rig, "shield", Rect2(0.0, 0.48, 1.0, 0.52), 0.0)
				rig.cut_off("shield")
			# a face mask splits and falls (the quarter-health head is bare)
			if _debris(u, rig, "head", "mask_a", 0.55, 0.68):
				_debris(u, rig, "head", "mask_b", 0.55, 0.82)
			if not _debris(u, rig, "torso", "chest"):
				_break(u, rig, "torso", Rect2(0.3, 0.3, 0.45, 0.22), 0.0)  # chest plate
		if fr <= LAST and not bool(s["leg"]):
			s["leg"] = true
			rig.set_wound(3)
			_cut_leg(u, rig)
		_stump_drips(u, rig, s, delta)
	_snap_blades()
	_fall(delta)

## A sword drawn broken on the damage sheet (debris blade_a = tip, blade_b = hilt)
## snaps as its fighter falls; cut_off hides it until heal_wounds.
func _snap_blades() -> void:
	for u in [b.p, b.e]:
		if u.is_empty() or float(u["hp"]) > 0.0:
			continue
		var rig = _rig(u)
		if rig == null or bool(u.get("boss", false)) or not rig.parts.has("weapon"):
			continue
		var s := state(u)
		if bool(s.get("blade", false)):
			continue
		s["blade"] = true
		if _debris(u, rig, "weapon", "blade_a", 0.7):
			_debris(u, rig, "weapon", "blade_b", 0.2)
			rig.cut_off("weapon")

## Where a part (or its hidden joint) is on the field.
func _field_pt(u: Dictionary, rig, n: String) -> Vector2:
	var sp = _puppet(u)
	return b.to_local(sp.rig_point(rig.joint_global(n)))

## A broken piece Yahya drew (assets/art/rigs/<rig>_debris_<name>.png) falls from
## part n. False when this rig has no such picture.
func _debris(u: Dictionary, rig, n: String, name: String, at_y := 0.3, at_x := 0.5) -> bool:
	var path := "res://assets/art/rigs/%s_debris_%s.png" % [rig.rig_name, name]
	if not rig.parts.has(n) or not ResourceLoader.exists(path):
		return false
	var tex: Texture2D = load(path)
	var sz := Vector2(tex.get_width(), tex.get_height())
	var info: Dictionary = rig.parts[n]
	var spr: Sprite2D = info["spr"]
	var full: Rect2 = rig.part_rect(n)
	var pv: Vector2 = info["pivot"]
	# from the middle of the part's upper half
	var c := Vector2(full.size.x * at_x, full.size.y * at_y) - pv
	_spawn(u, spr, tex, Rect2(Vector2.ZERO, sz), Rect2(c - sz * 0.5, sz), 0.0, true, false)
	return true

## The back leg is cut off at the hip (Yahya, Dec 14: the whole leg, thigh with
## shin and foot, falls together and lies in a pool of blood until the duel ends).
func _cut_leg(u: Dictionary, rig) -> void:
	if not rig.parts.has("thigh_b") or not rig.parts.has("shin_b"):
		return
	var th: Sprite2D = rig.parts["thigh_b"]["spr"]
	var subs: Array = []
	for n in ["thigh_b", "shin_b"]:
		var spr: Sprite2D = rig.parts[n]["spr"]
		var full: Rect2 = rig.part_rect(n)
		var pv: Vector2 = rig.parts[n]["pivot"]
		var local := Rect2(-pv, full.size)
		if spr.flip_h:
			local.position.x = pv.x - full.size.x
		subs.append({"tex": spr.texture, "reg": full, "local": local, "flip": spr.flip_h,
			"rel": th.get_global_transform().affine_inverse() * spr.get_global_transform(), "mod": spr.modulate})
	var knee: Vector2 = (subs[1]["rel"] as Transform2D).origin
	var w: float = (rig.parts["thigh_b"]["size"] as Vector2).x
	_spawn(u, th, th.texture, Rect2(0, 0, w, knee.length() * 2.0), Rect2(knee - Vector2(w * 0.5, knee.y), Vector2(w, knee.y * 2.0)), 1.4, true, false)
	var pc: Dictionary = pieces[-1]
	pc["subs"] = subs
	pc["thick"] = w * (pc["basis"] as Transform2D).get_scale().y * 0.42
	rig.cut_off("thigh_b")
	Sfx.play("step")

## A piece of a part comes away (crop = part of its picture, 0..1) and falls.
## bleeds: how big a pool it leaves (0 = none, a plate or a lock of hair).
func _break(u: Dictionary, rig, n: String, crop: Rect2, bleeds: float, pool := true) -> void:
	if not rig.parts.has(n):
		return
	var info: Dictionary = rig.parts[n]
	var spr: Sprite2D = info["spr"]
	var full: Rect2 = rig.part_rect(n)
	var pv: Vector2 = info["pivot"]
	var c := Rect2(full.size * crop.position, full.size * crop.size)
	var local := Rect2(c.position - pv, c.size)
	if spr.flip_h:
		local.position.x = pv.x - c.position.x - c.size.x
	_spawn(u, spr, spr.texture, Rect2(full.position + c.position, c.size), local, bleeds, pool, spr.flip_h)

## A piece starts falling: reg = its picture in tex, local = where it sits in
## part spr's own space (so it starts exactly where it was drawn).
func _spawn(u: Dictionary, spr: Sprite2D, tex: Texture2D, reg: Rect2, local: Rect2, bleeds: float, pool: bool, flip: bool) -> void:
	var sp = _puppet(u)
	var xf: Transform2D = b.get_global_transform().affine_inverse() * sp.view.get_global_transform() \
		* Transform2D(0.0, sp.view.offset) * spr.get_global_transform()
	var mid := local.get_center()
	var pos := xf * mid
	var basis := Transform2D(xf.x, xf.y, Vector2.ZERO)
	# lying down: the piece's long side along the ground
	var long := basis.y if reg.size.y >= reg.size.x else basis.x
	var want := -long.angle()
	if randf() < 0.5:
		want += PI
	var f := float(u["face"])
	var foot := float(b._upos(u).y)
	pieces.append({"tex": tex, "reg": reg, "local": local, "mid": mid,
		"flip": flip, "basis": basis, "p": pos, "a": 0.0, "want": want,
		"vx": -f * randf_range(18.0, 40.0), "vy": -randf_range(40.0, 80.0), "vr": randf_range(-9.0, 9.0),
		"gy": foot + randf_range(-2.0, 4.0), "thick": minf(reg.size.x, reg.size.y) * basis.get_scale().y * 0.45,
		"land": -1.0, "bleeds": bleeds, "pool": pool, "mod": spr.modulate, "bounce": 0, "stones": _stones()})
	if bleeds > 0.0:
		b._anim("blood", pos, -f)

## The little heap of broken stone a fallen piece lies on (Yahya, Dec 16), kept
## until the duel ends: [x, y, size, shade] around the piece, back ones first.
## With his own picture in assets/art/fx/rubble.png (one heap, see-through
## background) that is drawn instead.
const RUBBLE := "res://assets/art/fx/rubble.png"
const STONE := [Color("#8d8a90"), Color("#6f6c74"), Color("#a5a2a6"), Color("#7d746a")]
var _rubble: Texture2D

func _stones() -> Array:
	var out := []
	for i in 13:
		var a := TAU * i / 13.0 + randf_range(-0.2, 0.2)
		var r := randf_range(0.55, 1.0)
		out.append([cos(a) * r, sin(a) * r, randf_range(0.7, 1.35), randi() % STONE.size()])
	out.sort_custom(func(x, y): return x[1] < y[1])
	return out

func _draw_stones(ci: CanvasItem, pc: Dictionary, front: bool) -> void:
	var z := maxf(1.0, b._sc() / 3.0)
	var pop := clampf((b.t - float(pc["land"])) / 0.16, 0.0, 1.0)
	var at := Vector2((pc["p"] as Vector2).x, float(pc["gy"]))
	var w := _half(pc) + 3.0 * z
	if _rubble == null and ResourceLoader.exists(RUBBLE):
		_rubble = load(RUBBLE)
	if _rubble != null:
		if not front:
			var tw := w * 2.5 * pop
			var th := tw * _rubble.get_height() / float(_rubble.get_width())
			ci.draw_texture_rect(_rubble, Rect2(at.x - tw * 0.5, at.y - th * 0.62, tw, th), false)
		return
	for s in pc["stones"]:
		if (float(s[1]) > 0.35) != front:
			continue
		var c := at + Vector2(float(s[0]) * w, float(s[1]) * w * 0.26 + z) * pop
		var r := float(s[2]) * 2.0 * z * pop
		var col: Color = STONE[int(s[3])]
		var pts := PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(-r * 0.8, -r * 0.35), c + Vector2(-r * 0.1, -r * 0.8),
			c + Vector2(r * 0.75, -r * 0.4), c + Vector2(r, r * 0.5)])
		if r > 0.4:
			ci.draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(-0.5, 0.5) * z, pts[1] + Vector2(-0.5, -0.4) * z, pts[2] + Vector2(0, -0.5) * z,
				pts[3] + Vector2(0.5, -0.4) * z, pts[4] + Vector2(0.5, 0.5) * z]), Color("#26222a"))
			ci.draw_colored_polygon(pts, col)
			ci.draw_line(pts[1], pts[2], col.lightened(0.3), 0.5 * z)

## half the width of a lying piece on the ground
func _half(pc: Dictionary) -> float:
	var sz: Vector2 = (pc["local"] as Rect2).size
	return maxf(sz.x, sz.y) * (pc["basis"] as Transform2D).get_scale().y * 0.5

func _fall(delta: float) -> void:
	var k: float = b._sc() / 3.0
	for pc in pieces:
		if float(pc["land"]) >= 0.0:
			continue
		pc["vy"] = float(pc["vy"]) + G * k * delta
		pc["p"] = (pc["p"] as Vector2) + Vector2(float(pc["vx"]), float(pc["vy"])) * k * delta
		pc["a"] = float(pc["a"]) + float(pc["vr"]) * delta
		var low := float(pc["gy"]) - float(pc["thick"])
		if (pc["p"] as Vector2).y >= low and float(pc["vy"]) > 0.0:
			pc["p"] = Vector2((pc["p"] as Vector2).x, low)
			if int(pc["bounce"]) < 1 and float(pc["vy"]) > 50.0:
				# one small bounce, then it lies still along the ground
				pc["bounce"] = 1
				pc["vy"] = -float(pc["vy"]) * 0.28
				pc["vx"] = float(pc["vx"]) * 0.5
				pc["vr"] = float(pc["vr"]) * 0.3
				Sfx.play("step")
				continue
			pc["land"] = b.t
			var a := float(pc["a"])
			var want := float(pc["want"])
			pc["a"] = want + roundf((a - want) / PI) * PI
			if float(pc["bleeds"]) > 0.0:
				pools.append({"p": Vector2((pc["p"] as Vector2).x, float(pc["gy"]) + 1.0), "t0": b.t,
					"k": float(pc["bleeds"]), "f": randi() % 6, "fl": -1.0 if randf() < 0.5 else 1.0})
	for d in drips:
		if bool(d["done"]):
			continue
		d["vy"] = float(d["vy"]) + G * k * delta
		d["p"] = (d["p"] as Vector2) + Vector2(0.0, float(d["vy"]) * k * delta)
		if (d["p"] as Vector2).y >= float(d["gy"]):
			d["done"] = true
			d["t0"] = b.t
	drips = drips.filter(func(x): return not bool(x["done"]) or b.t - float(x["t0"]) < 30.0)
	if drips.size() > 80:
		drips = drips.slice(drips.size() - 80)

## The wounded leg drips blood (from the knee).
func _stump_drips(u: Dictionary, rig, s: Dictionary, delta: float) -> void:
	var from: Array = []
	if bool(s["arm"]):
		from.append("farm_b")
	if bool(s["leg"]):
		from.append("thigh_b" if rig.lost.has("thigh_b") else "shin_b")
	if from.is_empty():
		return
	var sd := String(u["side"])
	_drip_t[sd] = float(_drip_t.get(sd, 0.0)) - delta
	if float(_drip_t[sd]) > 0.0:
		return
	_drip_t[sd] = randf_range(0.18, 0.4)
	var n: String = from.pick_random()
	var pt := _field_pt(u, rig, n)
	drips.append({"p": pt + Vector2(randf_range(-1.0, 1.0), 0.0), "vy": 0.0, "gy": float(b._upos(u).y) + randf_range(-1.0, 2.0),
		"done": false, "t0": 0.0})

## Under the fighters: pools, the drops on the ground, the fallen pieces.
func draw_ground(ci: CanvasItem) -> void:
	var k: float = b._sc() * 0.22
	for pl in pools:
		var g := clampf((b.t - float(pl["t0"])) / 2.2, 0.0, 1.0)
		var r := (0.45 + 0.75 * sqrt(g)) * float(pl["k"]) * 1.35
		ci.draw_set_transform(pl["p"], 0.0, Vector2(k * r * float(pl["fl"]), k * r * 0.8))
		ci.draw_texture_rect_region(b.SPLAT_TEX, Rect2(-33.0, -25.0, 66.0, 50.0), Rect2(float(pl["f"]) * 66.0, 0.0, 66.0, 50.0),
			Color(0.85, 0.85, 0.85, 0.95))
	ci.draw_set_transform(Vector2.ZERO)
	var z := maxf(1.0, roundf(b._sc() / 3.0))
	for d in drips:
		var p: Vector2 = d["p"]
		if bool(d["done"]):
			var a := clampf(1.0 - (b.t - float(d["t0"])) / 30.0, 0.0, 1.0)
			ci.draw_rect(Rect2(roundf(p.x) - z, roundf(p.y), 2.0 * z, z), Color(b.BLOOD_D, 0.9 * a))
			ci.draw_rect(Rect2(roundf(p.x) - z * 0.5, roundf(p.y), z, z), Color(b.BLOOD_M, 0.9 * a))
	for pc in pieces:
		var p: Vector2 = pc["p"]
		if float(pc["land"]) >= 0.0:
			# a soft shadow under the lying piece
			ci.draw_set_transform(Vector2(p.x, float(pc["gy"])), 0.0, Vector2(1.0, 0.3))
			ci.draw_circle(Vector2.ZERO, maxf(3.0, float(pc["thick"]) * 2.2), Color(0, 0, 0, 0.22))
			ci.draw_set_transform(Vector2.ZERO)
			_draw_stones(ci, pc, false)
			# the piece rests on top of the heap
			p.y -= 1.6 * maxf(1.0, b._sc() / 3.0)
		var bas: Transform2D = pc["basis"]
		var xf := Transform2D(float(pc["a"]), p) * bas * Transform2D(0.0, -(pc["mid"] as Vector2))
		if pc.has("subs"):
			for sb in pc["subs"]:
				ci.draw_set_transform_matrix(xf * (sb["rel"] as Transform2D))
				var sl: Rect2 = sb["local"]
				if bool(sb["flip"]):
					sl = Rect2(sl.position + Vector2(sl.size.x, 0.0), Vector2(-sl.size.x, sl.size.y))
				ci.draw_texture_rect_region(sb["tex"], sl, sb["reg"], sb["mod"])
			continue
		ci.draw_set_transform_matrix(xf)
		var loc: Rect2 = pc["local"]
		if bool(pc["flip"]):
			loc = Rect2(loc.position + Vector2(loc.size.x, 0.0), Vector2(-loc.size.x, loc.size.y))
		ci.draw_texture_rect_region(pc["tex"], loc, pc["reg"], pc["mod"])
		if float(pc["land"]) >= 0.0:
			ci.draw_set_transform(Vector2.ZERO)
			_draw_stones(ci, pc, true)
	ci.draw_set_transform(Vector2.ZERO)

## Falling drops (drawn over the fighters' feet).
func draw_front(ci: CanvasItem) -> void:
	var z := maxf(1.0, roundf(b._sc() / 3.0))
	for d in drips:
		if bool(d["done"]):
			continue
		var p: Vector2 = d["p"]
		ci.draw_rect(Rect2(roundf(p.x) - z * 0.5, roundf(p.y) - z, z, 2.0 * z), b.BLOOD_M)
