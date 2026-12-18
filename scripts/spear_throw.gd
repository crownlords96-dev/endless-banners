class_name SpearThrow
extends Node2D
## The spear throw (Yahya, Dec 17 2026). Every spearman, hero or foe, can throw
## the spear:
##  - Hold Throw to build power (the ring round the button fills), drag up or
##    down on the button (or W / S, or the stick) to raise or lower the aim; a
##    dotted line shows the path. Let go and the spear flies in an arc at that
##    angle, nose along its path. Full power reaches about 60 % of a shooter's.
##  - A hit sticks the spear in the foe's body (damage grows with the power);
##    a miss sticks it in the ground where it lands. The foe can't take it or
##    break it.
##  - With no spear in hand, Heavy, skills and moves are locked and Strike is a
##    shield bash (35 % of a strike).
##  - Getting it back: far away the button reads "Fetch" and the hero walks to
##    it by himself (round the foe, never into him; straight to the foe when it
##    is stuck in him); close by it reads "Pick Up", glowing, and a press picks
##    it up from the ground or pulls it out of the foe. After RETURN_T seconds
##    the spear flies back to the hand on its own.
## Pictures from Yahya's Gemini sheets, all optional (drawn in code until they
## exist): assets/art/fx/spear_throw/<name>.png, 8-frame strips on black played
## additively (tools/fx_strip_from_black.py): impact_ground, impact_body,
## pickup, return_start, catch; plus pickup_glow.png (a still glow behind the
## Pick Up button) and assets/art/buttons/pad_throw|pad_fetch|pad_pickup.png.

const FX_DIR := "res://assets/art/fx/spear_throw"
const CHARGE_T := 1.0      # seconds of holding for a full-power throw
const MIN_HOLD := 0.18     # a tap still throws, weakly
const RANGE_MAX := 92.0    # game px at scale 1 that a full throw at 45 degrees covers
const RANGE_MIN := 0.32    # the weakest throw's speed, as a share of the full one
const G := 230.0           # gravity, game px / s / s at scale 1
const ANG_MIN := -8.0      # aim, degrees above the ground (a little down for a close foe)
const ANG_MAX := 62.0
const ANG_DEF := 22.0
const AIM_DRAG := 0.3      # degrees per screen pixel of drag on the button
const DMG_MIN := 0.9       # damage multiplier of a weak hit ...
const DMG_MAX := 2.4       # ... and of a full-power one
const BASH_MULT := 0.35    # Yahya: the shield hits far softer than the spear
const BASH_CD := 0.7
const PULL_MULT := 0.25    # pulling the spear out of the foe hurts him a little
const RETURN_T := 8.0      # Yahya: the spear comes back by itself after a while
const BACK_T := 0.55       # its flight back to the hand
const PICK_R := 15.0       # game px at scale 1: close enough to pick it up
const FETCH_SPEED := 1.15  # walking to the spear, a little faster than a walk
const THROW_POSE := 0.6    # Rig.MOVE_SECS["throw"]
const PICK_POSE := 0.7
const BASH_POSE := 0.42
const PULL_POSE := 0.5
const FOE_THROW_CD := 7.0  # a foe spearman throws at most this often
const DEPTH := 11.0        # battle.DEPTH_HIT: how far apart in depth a hit still lands
const GAP := 22.0          # battle.BODY_GAP: the fighters are never closer than this

var b: Node2D              # the battle (scripts/battle.gd)
var s := {"p": {}, "e": {}}  # each side's spear when out of the hand ({} = in hand)
var aiming := false        # the hero holds Throw
var aim_pow := 0.0
var aim_ang := ANG_DEF
var aim_base := ANG_DEF    # the aim before this hold's drag (kept for the next throw)
var fetching := false      # the hero walks to his spear by himself
var passing := false       # ... and is walking past the foe right now (no bumping)
var passing_e := false     # the foe walking past the hero to his own spear

func _set_pass(side: String, on: bool) -> void:
	if side == "p":
		passing = on
	else:
		passing_e = on

## Fighters may overlap while one walks past the other to a thrown spear.
func let_by() -> bool:
	return (fetching and passing) or (passing_e and not armed(b.e))
var foe_next := 0.0        # when the foe may throw again
var _tex := {}

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func reset() -> void:
	for side in ["p", "e"]:
		_show_weapon(side, true)
	s = {"p": {}, "e": {}}
	aiming = false
	fetching = false
	aim_ang = ANG_DEF
	aim_base = ANG_DEF
	foe_next = 0.0

# ---------------- rules ----------------
func thrower(u: Dictionary) -> bool:
	return not u.is_empty() and String(u.get("cls", "")) == "spears"

## The spear is in this fighter's hand (always true for other classes).
func armed(u: Dictionary) -> bool:
	return not thrower(u) or (s[String(u["side"])] as Dictionary).is_empty()

## What the hero's Throw button does now: throw, fetch, pick, wait.
func mode() -> String:
	var p: Dictionary = b.p
	if p.is_empty() or armed(p):
		return "throw"
	var sp: Dictionary = s["p"]
	var st := String(sp["st"])
	if st == "fly" or st == "back":
		return "wait"
	return "pick" if near(p) else "fetch"

func label() -> String:
	match mode():
		"fetch": return "Fetch"
		"pick": return "Pick Up"
		"wait": return "Spear"
	return "Throw"

## Spear moves that need the spear in hand (Yahya: locked while it is out).
func locked(a: String) -> bool:
	return a in ["heavy", "skill", "skill2", "m1", "m2"] and not b.p.is_empty() and not armed(b.p)

func can_act() -> bool:
	var p: Dictionary = b.p
	if not thrower(p) or b.over or p["hp"] <= 0 or b.e["hp"] <= 0 or b.airborne():
		return false
	match mode():
		"throw":
			return not b.busy and float(p["cool"].get("throw", 0.0)) <= b.t
		"fetch":
			return true
		"pick":
			return not b.busy
	return false

## Where the spear can be taken: its butt on the ground, or the foe it is in.
func spot(side: String) -> Vector2:
	var sp: Dictionary = s[side]
	if sp.is_empty():
		return Vector2.ZERO
	if String(sp["st"]) == "body":
		var tg: Dictionary = b.e if side == "p" else b.p
		return Vector2(float(tg["x"]), float(tg["y"]))
	return Vector2((sp["pos"] as Vector2).x, float(sp["gy"]))

## Close enough to pick up (or pull out) this fighter's spear.
func near(u: Dictionary) -> bool:
	var side := String(u["side"])
	var sp: Dictionary = s[side]
	if sp.is_empty() or not String(sp["st"]) in ["ground", "body"]:
		return false
	var sc: float = b._sc()
	var at := spot(side)
	if String(sp["st"]) == "body":
		return absf(at.x - float(u["x"])) <= (GAP + 7.0) * sc and absf(at.y - float(u["y"])) <= DEPTH
	return absf(at.x - float(u["x"])) <= PICK_R * sc and absf(at.y - float(u["y"])) <= DEPTH + 2.0

# ---------------- the hero's button ----------------
func hero_press() -> void:
	match mode():
		"throw":
			await _hero_throw()
		"fetch":
			fetching = not fetching   # a second press stops the walk
			b.changed.emit()
		"pick":
			fetching = false
			await take(b.p)

func _hero_throw() -> void:
	var p: Dictionary = b.p
	b.busy = true
	fetching = false
	aiming = true
	aim_pow = 0.0
	if b.pad != null:
		b.pad.set("aim_dy", 0.0)
	var c0: float = b.t
	p["face"] = b._dir_to(p, b.e)
	p["mp"] = {"n": "throw", "t0": b.t, "d": THROW_POSE}
	Sfx.play("dodge")
	while p["hp"] > 0 and not b.over:
		var held: bool = b.pad != null and bool(b.pad.call("is_held", "throw"))
		if b.autopilot:
			held = b.t - c0 < 0.55
			aim_base = solve(p, b.e, 0.55 / CHARGE_T)
		if b.t - c0 >= MIN_HOLD and not held:
			break
		aim_pow = clampf((b.t - c0) / CHARGE_T, 0.0, 1.0)
		# drag on the button (up = higher), or W / S and the stick
		var dy := float(b.pad.get("aim_dy")) if b.pad != null and b.pad.get("aim_dy") != null else 0.0
		var kv := int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
		var pv = b.pad.get("vec") if b.pad != null else null
		if pv is Vector2 and absf((pv as Vector2).y) > 0.3:
			kv = int(signf((pv as Vector2).y))
		aim_base = clampf(aim_base - kv * 70.0 * get_process_delta_time(), ANG_MIN, ANG_MAX)
		aim_ang = clampf(aim_base - dy * AIM_DRAG, ANG_MIN, ANG_MAX)
		if not b.autopilot and b.pad != null and b.pad.get("vec") is Vector2 and absf((b.pad.get("vec") as Vector2).x) > 0.4:
			p["face"] = signf((b.pad.get("vec") as Vector2).x)   # turn round to throw the other way
		# hold the cocked pose while the power builds
		p["mp"] = {"n": "throw", "t0": b.t - Rig.THROW_LET * 0.84 * THROW_POSE, "d": THROW_POSE}
		if randf() < 0.35 and aim_pow > 0.3:
			var tp: Vector2 = b._tip(p)
			b.sparks.append({"p": tp + Vector2(randf_range(-2, 2), randf_range(-2, 2)), "v": Vector2(randf_range(-0.3, 0.3), randf_range(-0.7, -0.1)), "l": randi_range(8, 14), "c": _pal(p)[1]})
		await get_tree().process_frame
	aiming = false
	aim_base = aim_ang
	# whip it over and let go
	p["mp"] = {"n": "throw", "t0": b.t - Rig.THROW_LET * 0.84 * THROW_POSE, "d": THROW_POSE}
	await b._wait(THROW_POSE * Rig.THROW_LET * 0.16)
	if p["hp"] > 0 and not b.over:
		launch(p, aim_pow, aim_ang)
	p["cool"]["throw"] = b.t + 0.6
	await b._wait(THROW_POSE * (1.0 - Rig.THROW_LET))
	b.busy = false
	b.changed.emit()

## The angle (degrees) that sends a throw of this power into the target's
## chest (the low arc), or the longest throw (45) when it can't reach.
func solve(a: Dictionary, tg: Dictionary, pw: float) -> float:
	var sc: float = b._sc()
	var v := _speed(pw, sc)
	var from: Vector2 = _look(a)["mid"]
	var x := absf(float(tg["x"]) - from.x)
	var y := from.y - (float(tg["y"]) - 18.0 * sc)   # target height over the hand (up > 0)
	var g := G * sc
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0 or x < 1.0:
		return 45.0
	return clampf(rad_to_deg(atan((v * v - sqrt(disc)) / (g * x))), ANG_MIN, ANG_MAX)

func _speed(pw: float, sc: float) -> float:
	return sqrt(RANGE_MAX * G) * sc * lerpf(RANGE_MIN, 1.0, clampf(pw, 0.0, 1.0))

# ---------------- flight ----------------
## The spear leaves u's hand with power pw (0..1) at ang degrees.
func launch(u: Dictionary, pw: float, ang: float) -> void:
	var side := String(u["side"])
	var sc: float = b._sc()
	var dir := float(u["face"])
	var look := _look(u)
	var from: Vector2 = look["mid"]
	var a := deg_to_rad(ang)
	var v := Vector2(dir * cos(a), -sin(a)) * _speed(pw, sc)
	s[side] = {"st": "fly", "pos": from, "v": v, "gy": float(u["y"]), "t0": b.t, "pow": pw, "sc": sc,
		"tex": look["tex"], "reg": look["reg"], "len": look["len"], "top": look["top"], "pal": _pal(u),
		"trail": [], "dir": v.normalized(), "last": look["grip"]}
	_show_weapon(side, false)
	Sfx.play("dodge")
	b.log_lines.append("%s throws the spear." % ("You" if side == "p" else String(u["name"])))
	b.changed.emit()

## What the thrown spear looks like: the rig's own weapon picture.
func _look(u: Dictionary) -> Dictionary:
	var sc: float = b._sc()
	var out := {"tex": null, "reg": Rect2(), "len": 34.0 * sc, "top": true,
		"mid": Vector2(float(u["x"]) + float(u["face"]) * 4.0 * sc, float(u["y"]) - 22.0 * sc)}
	out["grip"] = Vector2(float(u["x"]), float(u["y"]) - 22.0 * sc)
	var rig = b._rig_of(u)
	var bl: Array = b._blade(u)
	if rig == null or bl.is_empty():
		return out
	var info: Dictionary = rig.parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var a0 := Vector2(sz.x * 0.5, 0.0) - pv
	var a1 := Vector2(sz.x * 0.5, sz.y) - pv
	out["top"] = a0.length() > a1.length()   # the point is at the top of the picture
	out["len"] = clampf((bl[0] as Vector2).distance_to(bl[1]), 16.0 * sc, 60.0 * sc)
	out["mid"] = (bl[0] as Vector2).lerp(bl[1], 0.5)
	out["grip"] = Vector2(float(u["x"]), (out["mid"] as Vector2).y)   # the hand, about
	if spr.texture != null:
		out["tex"] = spr.texture
		out["reg"] = spr.region_rect if spr.region_enabled else Rect2(Vector2.ZERO, spr.texture.get_size())
	return out

func _pal(u: Dictionary) -> Array:
	# the worn weapon effect tints the trail (gold when there is none)
	var pal := Treasury.fx_pal(String(b._wfx(u)))
	if pal.size() >= 5:
		return pal
	return [Color("#ffffff"), Color("#ffe7a0"), Color("#f2b03a"), Color("#a8641c"), Color("#fff6c8")]

func _show_weapon(side: String, on: bool) -> void:
	if b == null:
		return
	var u: Dictionary = b.p if side == "p" else b.e
	if u.is_empty():
		return
	var rig = b._rig_of(u)
	if rig != null:
		var spr: Sprite2D = rig.parts["weapon"]["spr"]
		if is_instance_valid(spr):
			spr.visible = on

func tick(delta: float) -> void:
	if b.p.is_empty():
		return
	for side in ["p", "e"]:
		var sp: Dictionary = s[side]
		if sp.is_empty():
			continue
		var u: Dictionary = b.p if side == "p" else b.e
		var tg: Dictionary = b.e if side == "p" else b.p
		_show_weapon(side, false)   # the rig can rebuild its parts: keep the hand empty
		match String(sp["st"]):
			"fly":
				_fly(u, tg, sp, minf(delta, 0.05))
			"ground", "body":
				# fight over: it comes back at once (for the victory pose)
				if (b.t - float(sp["t_land"]) >= RETURN_T or (b.over and b.t - float(sp["t_land"]) > 0.6)) and u["hp"] > 0:
					_come_back(u, sp)
			"back":
				var k: float = (b.t - float(sp["t0"])) / BACK_T
				if k >= 1.0:
					_caught(u)
	if fetching and (armed(b.p) or mode() != "fetch"):
		fetching = false
	queue_redraw()

func _fly(u: Dictionary, tg: Dictionary, sp: Dictionary, dt: float) -> void:
	var sc := float(sp["sc"])
	var v: Vector2 = sp["v"]
	v.y += G * sc * dt
	var pos: Vector2 = sp["pos"] + v * dt
	sp["v"] = v
	sp["dir"] = v.normalized()
	var tip := pos + (sp["dir"] as Vector2) * float(sp["len"]) * 0.5
	var tr: Array = sp["trail"]
	tr.append(tip)
	if tr.size() > 9:
		tr.pop_front()
	sp["pos"] = pos
	# the foe: in the same lane, the point passing through his body this frame
	# (from the hand on the first frame: thrown point-blank it still goes in)
	var last: Vector2 = sp.get("last", tip)
	sp["last"] = tip
	if tg["hp"] > 0 and absf(float(tg["y"]) - float(sp["gy"])) <= DEPTH and b.t >= float(tg.get("inv_until", -1.0)):
		for i in 7:
			var q := last.lerp(tip, float(i) / 6.0)
			if _in_body(tg, q, sc):
				_hit(u, tg, sp, q)
				return
	var gy := float(sp["gy"])
	if tip.y >= gy - 1.0 or pos.x < 4.0 or pos.x > float(b.AW) - 4.0:
		_land(sp, Vector2(clampf(tip.x, 6.0, float(b.AW) - 6.0), minf(tip.y, gy)))

## Is point q inside the fighter's body (chest to shins)?
func _in_body(tg: Dictionary, q: Vector2, sc: float) -> bool:
	var bsc := sc * (1.2 if tg.get("boss", false) else 1.0)
	var foot := float(tg["y"]) - float(tg.get("lift", 0.0))
	return absf(q.x - float(tg["x"])) <= 7.0 * bsc and q.y >= foot - 34.0 * bsc and q.y <= foot - 2.0 * bsc

func _hit(u: Dictionary, tg: Dictionary, sp: Dictionary, tip: Vector2) -> void:
	var pw := float(sp["pow"])
	var r: Dictionary = b._dmg(u, tg, lerpf(DMG_MIN, DMG_MAX, pw), false)
	b._impact(tg, r, "Spear Throw!" if pw > 0.85 else "")
	var dir := signf((sp["v"] as Vector2).x)
	b.shake = maxf(float(b.shake), 3.0 + 4.0 * pw)
	Sfx.play("hit_spear")
	_strip("impact_body", tip, dir)
	if int(r["d"]) > 0:
		b._bleed(tg, b._upos(tg), dir, bool(r["crit"]))
	if bool(tg["guard"]) or int(r["d"]) == 0:
		# turned aside by the guard: it drops just in front of him
		Sfx.play("block")
		var g := Vector2(float(tg["x"]) - dir * 9.0 * float(sp["sc"]), float(sp["gy"]))
		sp["dir"] = Vector2(dir * 0.5, 1.0).normalized()
		_land(sp, g)
		return
	sp["st"] = "body"
	sp["t_land"] = b.t
	var tp: Vector3 = b._upos(tg)
	# where it went in, kept on his body (mirrored when he turns round)
	sp["off"] = Vector2(tip.x - tp.x, tip.y - tp.y)
	sp["face0"] = float(tg["face"])
	sp["dir"] = (sp["dir"] as Vector2).lerp(Vector2(dir, 0.0), 0.5).normalized()
	sp["trail"] = []
	b.changed.emit()

func _land(sp: Dictionary, g: Vector2) -> void:
	var d: Vector2 = sp["dir"]
	# it sticks in point first, at least a little steep
	if absf(d.y) < 0.45:
		d = Vector2(signf(d.x) if d.x != 0.0 else 1.0, 0.45).normalized()
	sp["dir"] = d
	sp["st"] = "ground"
	sp["t_land"] = b.t
	sp["gy"] = g.y
	var dig := float(sp["len"]) * 0.16   # the point sinks into the ground
	sp["pos"] = g - d * (float(sp["len"]) * 0.5 - dig)
	sp["trail"] = []
	Sfx.play("drop")
	b._ground_burst(g, 0.45 + 0.4 * float(sp["pow"]))
	_strip("impact_ground", g, signf(d.x))
	b.changed.emit()

## Where the spear's middle is drawn this frame.
func _mid(side: String, sp: Dictionary) -> Vector2:
	if String(sp["st"]) == "body":
		var tg: Dictionary = b.e if side == "p" else b.p
		var tp: Vector3 = b._upos(tg)
		var off: Vector2 = sp["off"]
		var fk := float(tg["face"]) * float(sp["face0"])
		var tip := Vector2(tp.x + off.x * fk, tp.y + off.y - float(tg.get("lift", 0.0)))
		var d: Vector2 = sp["dir"]
		d.x *= fk
		return tip - d * float(sp["len"]) * 0.32   # about a third of it is in him
	return sp["pos"]

func _dir_now(side: String, sp: Dictionary) -> Vector2:
	var d: Vector2 = sp["dir"]
	if String(sp["st"]) == "body":
		var tg: Dictionary = b.e if side == "p" else b.p
		d.x *= float(tg["face"]) * float(sp["face0"])
	return d

## Time's up: the spear tears free and flies back to the hand by itself.
func _come_back(u: Dictionary, sp: Dictionary) -> void:
	var side := String(u["side"])
	var from := _mid(side, sp)
	if String(sp["st"]) == "body":
		var tg: Dictionary = b.e if side == "p" else b.p
		if tg["hp"] > 0:
			b._bleed(tg, b._upos(tg), float(u["face"]), false)
	else:
		b._ground_burst(Vector2(from.x, float(sp["gy"])), 0.35)
	sp["st"] = "back"
	sp["t0"] = b.t
	sp["from"] = from
	sp["trail"] = []
	Sfx.play("dodge")
	_strip("return_start", from, float(u["face"]))
	if side == "p":
		b._float(u, "Spear returns", Color("#ffe7a0"), false)
	b.changed.emit()

func _back_at(u: Dictionary, sp: Dictionary, k: float) -> Vector2:
	var hand: Vector2 = _look(u)["mid"]
	var q: Vector2 = (sp["from"] as Vector2).lerp(hand, k * k * (3.0 - 2.0 * k))
	q.y -= sin(k * PI) * 18.0 * float(sp["sc"])
	return q

func _caught(u: Dictionary) -> void:
	var side := String(u["side"])
	s[side] = {}
	_show_weapon(side, true)
	_strip("catch", b._tip(u), float(u["face"]))
	Sfx.play("hit_spear")
	b.changed.emit()

# ---------------- picking it up ----------------
## u picks up the spear (or pulls it out of the foe): the pose, then it is in hand.
func take(u: Dictionary) -> void:
	var side := String(u["side"])
	var sp: Dictionary = s[side]
	if sp.is_empty() or not near(u):
		return
	var is_p := side == "p"
	var tg: Dictionary = b.e if is_p else b.p
	var body := String(sp["st"]) == "body"
	if is_p:
		b.busy = true
	var at := spot(side)
	u["face"] = signf(at.x - float(u["x"])) if absf(at.x - float(u["x"])) > 1.0 else float(u["face"])
	if body:
		u["face"] = b._dir_to(u, tg)
	var dur := PULL_POSE if body else PICK_POSE
	u["mp"] = {"n": "pull" if body else "pickup", "t0": b.t, "d": dur}
	await b._wait(dur * Rig.PICKUP_GRAB)
	if not s[side].is_empty() and String(s[side]["st"]) in ["ground", "body"] and u["hp"] > 0:
		var g := _mid(side, sp)
		s[side] = {}
		_show_weapon(side, true)
		_strip("pickup", g, float(u["face"]))
		if body and tg["hp"] > 0:
			# torn out of him: it hurts
			var r: Dictionary = b._dmg(u, tg, PULL_MULT, true)
			b._impact(tg, r)
			b._bleed(tg, b._upos(tg), float(u["face"]), false)
			Sfx.play("hit_spear")
		else:
			Sfx.play("drop")
		b.changed.emit()
	await b._wait(dur * (1.0 - Rig.PICKUP_GRAB))
	if is_p:
		b.busy = false
		b.changed.emit()

## Strike with no spear: a shove with the shield (or the fist), far weaker.
func bash(a: Dictionary, tg: Dictionary) -> void:
	var is_p := String(a["side"]) == "p"
	if is_p:
		b.busy = true
		a["cool"]["strike"] = b.t + BASH_CD
	a["face"] = b._dir_to(a, tg)
	a["mp"] = {"n": "bash", "t0": b.t, "d": BASH_POSE}
	Sfx.play("dodge")
	await b._wait(BASH_POSE * 0.45)
	if a["hp"] > 0 and tg["hp"] > 0 and b._in_reach(a, tg, 22.0 * b._sc()):
		var r: Dictionary = b._dmg(a, tg, BASH_MULT, false)
		b._impact(tg, r, "Shield Bash" if is_p else "")
		Sfx.play("block")
		b.shake = maxf(float(b.shake), 2.0)
	await b._wait(BASH_POSE * 0.55)
	if is_p:
		b.busy = false
		b.changed.emit()

# ---------------- walking to it ----------------
## The hero's walk while fetching: a stick vector (length 1) toward the spear,
## round the foe when he stands in the way; straight to him when the spear is in him.
func fetch_vec() -> Vector2:
	return walk_to(b.p, b.e, "p")

func walk_to(u: Dictionary, other: Dictionary, side: String) -> Vector2:
	var sp: Dictionary = s[side]
	_set_pass(side, false)
	if sp.is_empty() or near(u):
		return Vector2.ZERO
	var sc: float = b._sc()
	var me := Vector2(float(u["x"]), float(u["y"]))
	var goal := spot(side)
	if String(sp["st"]) == "body":
		# go to the foe and stand at arm's length on this side of him
		var sd := signf(me.x - goal.x) if absf(me.x - goal.x) > 1.0 else -float(other["face"])
		goal = Vector2(goal.x + sd * (GAP + 2.0) * sc, goal.y)
	elif other["hp"] > 0:
		var ox := float(other["x"])
		var oy := float(other["y"])
		var between := (ox - me.x) * (goal.x - ox) > 0.0 and absf(goal.x - ox) > 2.0
		if between and absf(ox - me.x) < 34.0 * sc:
			# he stands between: walk past beside him, on the far edge of the
			# ground from him (Yahya: never into him). The landscape ground is
			# shallow, so the two may overlap on screen: the one lower down is
			# drawn in front, and battle.gd lets the hero by (passing).
			var lo: float = b.GY + 2.0
			var hi: float = b.GY + b.BAND
			var want := hi if absf(hi - oy) >= absf(oy - lo) else lo
			goal = Vector2(ox + signf(goal.x - ox) * (GAP * 0.6) * sc, want)
			_set_pass(side, true)
	var d := goal - me
	if d.length() < 1.0:
		return Vector2.ZERO
	return d.normalized() * FETCH_SPEED

# ---------------- the foe ----------------
## The foe spearman's own spear play. True while it decides what he does
## (aiming, throwing, walking to his spear, bashing): _foe_tick does nothing else.
func foe_tick(delta: float) -> bool:
	var e: Dictionary = b.e
	var p: Dictionary = b.p
	if not thrower(e):
		return false
	var st := String(e["st"])
	if st == "throw":
		return true
	if st == "wind" or st == "strike":
		return false
	var sc: float = b._sc()
	if armed(e):
		# throw when the hero keeps out of reach
		var dx := absf(float(p["x"]) - float(e["x"]))
		if b.t >= foe_next and b.t >= float(e["cd_until"]) and dx > b._reach(e) * 1.7 and dx < RANGE_MAX * sc * 1.1 \
				and absf(float(p["y"]) - float(e["y"])) <= DEPTH and randf() < delta * 0.6:
			_foe_throw()
			return true
		return false
	# no spear: pull it out of the hero or walk to it; a shove when close
	var sp: Dictionary = s["e"]
	e["face"] = b._dir_to(e, p)
	if String(sp["st"]) in ["ground", "body"]:
		if near(e):
			if b.t >= float(e["cd_until"]):
				e["st"] = "throw"   # busy picking up
				e["cd_until"] = b.t + 1.0
				_foe_take()
			e["moving"] = false
			return true
		if b.t >= float(e["cd_until"]) and b._in_reach(e, p, 22.0 * sc) and randf() < delta * 1.5:
			e["st"] = "throw"
			e["cd_until"] = b.t + 1.4
			_foe_bash()
			return true
		var v := walk_to(e, p, "e")
		if v.length() > 0.05:
			var spd: float = 34.0 * 1.1 * b.wounds.speed(e)   # battle FOE_SPEED
			e["x"] = float(e["x"]) + v.x * spd * delta
			e["y"] = float(e["y"]) + v.y * spd * 0.8 * delta
			e["face"] = signf(v.x) if absf(v.x) > 0.1 else float(e["face"])
			e["moving"] = true
		else:
			e["moving"] = false
		return true
	e["moving"] = false   # it is flying (out or back)
	return true

func _foe_throw() -> void:
	var e: Dictionary = b.e
	var p: Dictionary = b.p
	e["st"] = "throw"
	foe_next = b.t + FOE_THROW_CD
	e["face"] = b._dir_to(e, p)
	e["moving"] = false
	var pw := randf_range(0.55, 1.0)
	e["mp"] = {"n": "throw", "t0": b.t, "d": THROW_POSE + 0.35}
	Sfx.play("warn")
	b._float(e, "Throw!", Color("#ffb14a"), false)
	await b._wait((THROW_POSE + 0.35) * Rig.THROW_LET)
	if e["hp"] > 0 and not b.over:
		var ang := solve(e, p, pw) + randf_range(-3.0, 3.0)
		launch(e, pw, ang)
	await b._wait((THROW_POSE + 0.35) * (1.0 - Rig.THROW_LET))
	if String(e["st"]) == "throw":
		e["st"] = "recover"
		e["cd_until"] = b.t + 0.6

func _foe_take() -> void:
	await take(b.e)
	if String(b.e["st"]) == "throw":
		b.e["st"] = "recover"
		b.e["cd_until"] = b.t + 0.4

func _foe_bash() -> void:
	await bash(b.e, b.p)
	if String(b.e["st"]) == "throw":
		b.e["st"] = "recover"

# ---------------- pictures ----------------
func _strip(name: String, pos: Vector2, dir: float) -> void:
	var path := "%s/%s.png" % [FX_DIR, name]
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		_burst(pos, name)
		return
	# the dust of the ground hit sits low in its frame: lift it so it bursts out of the ground
	var lift := {"impact_ground": 13.0, "pickup": 6.0}
	var size := {"impact_ground": 40.0, "impact_body": 34.0, "pickup": 44.0, "return_start": 40.0, "catch": 36.0}
	SkillFx.play(b, {"p": path, "n": 8, "fps": 18, "size": float(size.get(name, 40.0)), "x": 0.0, "y": float(lift.get(name, 0.0))}, pos, b._sc(), dir if dir != 0.0 else 1.0, 4)

## Until Yahya's pictures are in: a burst of sparks in the spear's colours.
func _burst(pos: Vector2, name: String) -> void:
	var pal := [Color("#fff6c8"), Color("#ffd24a"), Color("#f2b03a")]
	var n := 14 if name in ["pickup", "catch", "return_start"] else 8
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(0.6, 2.2)
		b.sparks.append({"p": pos, "v": Vector2(cos(a), sin(a) - 0.6) * sp, "l": randi_range(10, 20), "c": pal[i % 3]})

func _draw() -> void:
	if b == null or b.p.is_empty():
		return
	if aiming:
		_draw_aim()
	for side in ["p", "e"]:
		var sp: Dictionary = s[side]
		if sp.is_empty():
			continue
		var u: Dictionary = b.p if side == "p" else b.e
		var pal: Array = sp["pal"]
		match String(sp["st"]):
			"fly":
				_draw_trail(sp["trail"], pal)
				_draw_spear(sp, sp["pos"], sp["dir"], 1.0)
			"ground", "body":
				var mid := _mid(side, sp)
				var d := _dir_now(side, sp)
				if side == "p" and String(sp["st"]) == "ground":
					_draw_marker(sp, mid, d)
				# blinks for the last two seconds before it flies back
				var left: float = RETURN_T - (b.t - float(sp["t_land"]))
				var al := 1.0
				if left < 2.0:
					al = 0.55 + 0.45 * absf(cos(left * 6.0))
				_draw_spear(sp, mid, d, al)
			"back":
				var k: float = clampf((b.t - float(sp["t0"])) / BACK_T, 0.0, 1.0)
				var q := _back_at(u, sp, k)
				var q0 := _back_at(u, sp, maxf(0.0, k - 0.06))
				var d2 := (q - q0).normalized() if q.distance_to(q0) > 0.01 else Vector2(float(u["face"]), 0.0)
				var tr: Array = sp["trail"]
				tr.append(q + d2 * float(sp["len"]) * 0.5)
				if tr.size() > 9:
					tr.pop_front()
				_draw_trail(tr, pal)
				# it flies back point first, turning to lie in the hand
				_draw_spear(sp, q, d2.lerp(Vector2(float(u["face"]), 0.0), k * k).normalized(), 1.0)

func _draw_spear(sp: Dictionary, mid: Vector2, d: Vector2, al: float) -> void:
	var ln := float(sp["len"])
	var tex = sp["tex"]
	if tex is Texture2D:
		var reg: Rect2 = sp["reg"]
		var w := ln * reg.size.x / maxf(1.0, reg.size.y)
		var rot := d.angle() + (PI * 0.5 if bool(sp["top"]) else -PI * 0.5)
		draw_set_transform(mid, rot)
		draw_texture_rect_region(tex, Rect2(-w * 0.5, -ln * 0.5, w, ln), reg, Color(1, 1, 1, al))
		draw_set_transform(Vector2.ZERO)
		return
	var sc := float(sp["sc"])
	var tip := mid + d * ln * 0.5
	var butt := mid - d * ln * 0.5
	draw_line(butt, tip - d * 4.0 * sc, Color("#7a4a26", al), maxf(1.0, sc * 0.8))
	var sd := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - d * 5.0 * sc + sd * 1.5 * sc, tip - d * 5.0 * sc - sd * 1.5 * sc]), Color("#dfe6ee", al))

func _draw_trail(tr: Array, pal: Array) -> void:
	for i in range(1, tr.size()):
		var k := float(i) / float(tr.size())
		draw_line(tr[i - 1], tr[i], Color(pal[3], 0.15 * k), 4.0)
		draw_line(tr[i - 1], tr[i], Color(pal[1], 0.45 * k), 1.5)

## A soft ring on the ground under the hero's spear, so he always finds it.
func _draw_marker(sp: Dictionary, mid: Vector2, d: Vector2) -> void:
	var sc := float(sp["sc"])
	var g := Vector2(mid.x + d.x * float(sp["len"]) * 0.34, float(sp["gy"]))
	var pulse: float = 0.5 + 0.5 * sin(b.t * 5.0)
	var c: Color = Color("#ffd24a") if near(b.p) else Color("#fff6c8")
	draw_set_transform(g, 0.0, Vector2(1.0, 0.35))
	draw_arc(Vector2.ZERO, (6.0 + 2.0 * pulse) * sc, 0.0, TAU, 28, Color(c, 0.35 + 0.35 * pulse), 1.5)
	draw_set_transform(Vector2.ZERO)

## While Throw is held: the dotted path the spear will take, and where it lands.
func _draw_aim() -> void:
	var p: Dictionary = b.p
	var sc: float = b._sc()
	var lk := _look(p)
	var pos: Vector2 = lk["mid"]
	var ln := float(lk["len"])
	var a := deg_to_rad(aim_ang)
	var v := Vector2(float(p["face"]) * cos(a), -sin(a)) * _speed(aim_pow, sc)
	var gy := float(p["y"])
	var dt := 1.0 / 60.0
	var e: Dictionary = b.e
	var hits := false
	for i in 240:
		v.y += G * sc * dt
		pos += v * dt
		if i % 4 == 0:
			draw_circle(pos, maxf(1.0, sc * 0.55), Color(1.0, 0.95, 0.75, 0.75 - 0.002 * i))
		if e["hp"] > 0 and absf(float(e["y"]) - gy) <= DEPTH and _in_body(e, pos + v.normalized() * ln * 0.5, sc):
			hits = true
			break
		if pos.y >= gy:
			break
	var c := Color("#ff6a4a") if hits else Color("#fff1c0")
	draw_set_transform(Vector2(pos.x, minf(pos.y, gy)), 0.0, Vector2(1.0, 0.4))
	draw_arc(Vector2.ZERO, 4.0 * sc, 0.0, TAU, 20, c, 1.5)
	draw_set_transform(Vector2.ZERO)
