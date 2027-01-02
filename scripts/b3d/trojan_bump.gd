class_name TrojanBump
extends RefCounted
## Bodies with weight (Yahya, Jan 2 2027): two who run into each other feel it. The faster one shoulders the
## other away, two at full run both reel and the lighter one goes down, a raised shield throws the runner
## back, team-mates only brush past. A hard blow leans and pushes him it lands on, the last one throws the body.

const CATCH := 3.0            # metres a second between the two: slower is only walking past each other
const HARD := 9.5             # both at a run: someone falls
const REST := 2.4             # the same man is not staggered by bodies again before this
const APART := 0.5            # the two must have parted for so long before they can bump again
const SLOW := 7.5             # how fast a push dies away
const WEIGHT := {"attila": 1.25, "baybars": 1.15, "harald": 1.2, "robert_bruce": 1.2, "bali_bey": 1.1, "gorgo": 0.85, "zir_salim": 0.95, "chakram": 0.85, "yi_seong_gye": 0.9, "musashi": 0.95}

var host: Trojan3D
var met := {}                 # pair -> when they last touched
var t := 0.0
var rng := RandomNumberGenerator.new()    # its own: the match rolls what it rolled before
var said := {"bump": 0, "fall": 0, "brush": 0, "shield": 0, "cart": 0, "thrown": 0}

func _init(h: Trojan3D) -> void:
	host = h
	rng.seed = 77

static func weight(f: Fighter3D) -> float:
	return float(WEIGHT.get(f.id, 1.0))

## His own pace this frame, before anything else moved him.
func _pace(u: Dictionary, dt: float) -> Vector2:
	var f: Fighter3D = u["f"]
	if f.state != "free" or dt <= 0.0:
		return Vector2.ZERO
	return ((host.flat(u) - (u["last"] as Vector2)) / dt).limit_length(9.0)

func push(u: Dictionary, v: Vector2) -> void:
	u["kick"] = ((u.get("kick", Vector2.ZERO) as Vector2) + v).limit_length(7.5)

## Lean him that way; a spring brings him back.
func lean(u: Dictionary, v: Vector2) -> void:
	u["tilt_v"] = ((u.get("tilt_v", Vector2.ZERO) as Vector2) + v).limit_length(6.0)

## Two touch; n looks from a to b.
func meet(a: Dictionary, b: Dictionary, n: Vector2, dt: float) -> void:
	var key := int(a["i"]) + int(a["team"]) * 20 + (int(b["i"]) + int(b["team"]) * 20) * 100
	var fresh: bool = t - float(met.get(key, -9.0)) > APART
	met[key] = t
	if not fresh:
		return
	var va := maxf(0.0, _pace(a, dt).dot(n))
	var vb := maxf(0.0, -_pace(b, dt).dot(n))
	var c := va + vb
	if c < CATCH:
		return
	var fa: Fighter3D = a["f"]
	var fb: Fighter3D = b["f"]
	var at := (fa.chest() + fb.chest()) * 0.5
	if a["team"] == b["team"]:
		lean(a, -n * 1.4)
		lean(b, n * 1.4)
		if c > 5.0:
			push(a, n.orthogonal() * 1.1)
			push(b, -n.orthogonal() * 1.1)
			said["brush"] += 1
			Sfx.at(at, "dodge")
		return
	# the one who ran is u, he who was run into is v; away is where v goes
	var u := a if va >= vb else b
	var v := b if va >= vb else a
	var away := n if va >= vb else -n
	var fu: Fighter3D = u["f"]
	var fv: Fighter3D = v["f"]
	var k := weight(fu) / weight(fv)
	_show(at, away, c)
	if u["f"] == host.me["f"] or v["f"] == host.me["f"]:
		host.shake = maxf(host.shake, 0.08 + c * 0.018)
	if fv.guard and fv.forward().dot(Vector3(away.x, 0, away.y)) < -0.2:
		said["shield"] += 1
		push(u, -away * (1.6 + c * 0.42))
		lean(u, -away * 4.0)
		lean(v, away * 1.2)
		_reel(u, 0.42)
		Sfx.at(at, "block")
		return
	said["bump"] += 1
	push(v, away * (1.2 + c * 0.42) * clampf(k, 0.7, 1.4))
	push(u, -away * (0.5 + c * 0.16) / clampf(k, 0.7, 1.4))
	lean(v, away * minf(5.0, 1.5 + c * 0.45))
	lean(u, -away * 1.8)
	if c >= HARD:
		var low := v if k > 1.04 or (k > 0.96 and rng.randf() < 0.5) else u
		var up := u if low == v else v
		_reel(up, 0.4)
		if t - float(low.get("reeled", -9.0)) > REST:
			low["reeled"] = t
			said["fall"] += 1
			if not host.traits.holds(low):
				(low["f"] as Fighter3D).knock(1.5)
			Sfx.at(at, "fall")
	elif c > 4.6:
		_reel(v, 0.34)

func _reel(u: Dictionary, sec: float) -> void:
	var f: Fighter3D = u["f"]
	if t - float(u.get("reeled", -9.0)) < REST or f.downed():
		return
	u["reeled"] = t
	f.stun(sec)

## Chips of bronze and clods of earth, never the same twice.
func _show(at: Vector3, away: Vector2, c: float) -> void:
	Sfx.at(at, "tbump")
	if host.cam.global_position.distance_to(at) > 40.0:
		return
	var d := Vector3(away.x, 0.35, away.y)
	if rng.randf() < 0.9:
		Bits3D.sparks(host.world, at + d * 0.1, d.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)), Color("#ffd896").lerp(Color("#ff9a4a"), rng.randf()), rng.randi_range(6, 9 + int(c)), rng.randf_range(3.0, 5.6))
	host.props.clods(Vector3(at.x, 0.1 + maxf(0.0, at.y - 1.6), at.z), Vector3(away.x, 0, away.y), rng.randi_range(4, 7))

## He ran into the ring of the cart.
func cart(u: Dictionary, out: Vector2, dt: float) -> void:
	var v := _pace(u, dt)
	var c := -v.dot(out)
	if c < 4.2 or t - float(u.get("carted", -9.0)) < 1.2:
		return
	u["carted"] = t
	said["cart"] += 1
	push(u, out * (1.3 + c * 0.25))
	lean(u, out * 2.6)
	var at: Vector3 = (u["f"] as Fighter3D).chest()
	Sfx.at(at, "tcart")
	if u["f"] == host.me["f"]:
		host.shake = maxf(host.shake, 0.1)

## A blow landed: he leans away from it, a hard one moves him, the last one throws him.
func blow(a: Dictionary, v: Dictionary, dmg: float, blocked: bool) -> void:
	if a.is_empty() or v.is_empty() or host.riding(v):
		return
	var d: Vector2 = host.flat(v) - host.flat(a)
	d = d.normalized() if d.length() > 0.05 else Vector2.RIGHT
	var f: Fighter3D = v["f"]
	if f.hp <= 0.0:
		said["thrown"] += 1
		push(v, d * clampf(3.2 + dmg * 0.07, 3.4, 6.8))
		return
	lean(v, d * clampf(dmg * 0.13, 0.8, 4.2) * (0.4 if blocked else 1.0))
	if dmg >= 18.0 and not blocked:
		push(v, d * clampf(dmg * 0.09, 1.6, 3.4))

func tick(dt: float) -> void:
	t += dt
	for u in host.units:
		var f: Fighter3D = u["f"]
		var h := f.holder
		var k: Vector2 = u.get("kick", Vector2.ZERO)
		if k != Vector2.ZERO:
			if host.riding(u):
				k = Vector2.ZERO
			elif host.alive(u):
				h.position += Vector3(k.x, 0, k.y) * dt       # _settle keeps him out of walls
			else:
				var to := TrojanMap.step(host.flat(u), host.flat(u) + k * dt, u["y"], u["team"])
				h.position = Vector3(to.x, h.position.y, to.y)
			k *= exp(-SLOW * dt)
			u["kick"] = k if k.length() > 0.15 else Vector2.ZERO
		var a: Vector2 = u.get("tilt", Vector2.ZERO)
		var w: Vector2 = u.get("tilt_v", Vector2.ZERO)
		if a == Vector2.ZERO and w == Vector2.ZERO:
			continue
		if not host.alive(u) or host.riding(u) or f.downed():
			a = Vector2.ZERO
			w = Vector2.ZERO
		else:
			var left := dt
			while left > 0.0:          # a slow phone must not blow the spring up
				var s := minf(left, 0.02)
				w += (-a * 95.0 - w * 11.0) * s
				a += w * s
				left -= s
			a = a.limit_length(0.42)
			if a.length() < 0.004 and w.length() < 0.04:
				a = Vector2.ZERO
				w = Vector2.ZERO
		u["tilt"] = a
		u["tilt_v"] = w
		var l := Vector3(a.x, 0, a.y).rotated(Vector3.UP, -h.rotation.y)
		h.rotation.x = l.z
		h.rotation.z = -l.x

## A new life begins upright.
func clear(u: Dictionary) -> void:
	for k in ["kick", "tilt", "tilt_v"]:
		u[k] = Vector2.ZERO
	var h: Node3D = (u["f"] as Fighter3D).holder
	h.rotation.x = 0.0
	h.rotation.z = 0.0
