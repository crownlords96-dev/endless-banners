class_name TrojanTraits
extends RefCounted
## One gift for every kind of fighter (Yahya, Jan 2 2027, approved: the spear stops a runner, the hammer
## breaks shields faster, the armoured one does not fall to the first blow). The gifts of the man on foot and
## of the shooter, and all numbers, are Claude's.

enum {FOOT, SPEAR, SHOOTER, ARMOURED, HAMMER}
const TELL := ["Foot: faster dodge", "Spear: stops runners", "Shooter: strong on towers", "Armour: first blow holds", "Hammer: breaks shields"]
const ROLL := 2.0             # seconds until the man on foot may dodge again (others TrojanMoves.ROLL_WAIT)
const RUNS := 4.4             # m/s: from here on he is a runner
const HALT := 1.3             # seconds a stopped runner only walks
const SLOW := 0.42
const HIGH := 1.2             # a shot from a tower
const FIRM := 25.0            # seconds until armour holds again


var host: Trojan3D
var t := 0.0
var said := {"halt": 0, "firm": 0}

func _init(h: Trojan3D) -> void:
	host = h

func kind(u: Dictionary) -> int:
	return -1 if u.is_empty() else host.kind_of(u)

func roll_wait(u: Dictionary) -> float:
	return ROLL if kind(u) == FOOT else TrojanMoves.ROLL_WAIT

func pace(u: Dictionary) -> float:
	return SLOW if t < float(u.get("halt", -1.0)) else 1.0

func shot(u: Dictionary) -> float:
	return HIGH if kind(u) == SHOOTER and float(u["y"]) > 3.0 else 1.0

## Would he fall now? The armoured one stands the first time.
func holds(u: Dictionary) -> bool:
	if kind(u) != ARMOURED or t < float(u.get("firm", -1.0)):
		return false
	u["firm"] = t + FIRM
	said["firm"] += 1
	var f: Fighter3D = u["f"]
	f.stun(0.35)
	if host.cam.global_position.distance_to(f.holder.global_position) < 40.0:
		Bits3D.sparks(host.world, f.chest(), Vector3.UP, Color("#ffe2a8"), 12, 4.5)
		Sfx.at(f.chest(), "block_mace")
	if u == host.me:
		host.say("YOUR ARMOUR HOLDS", 1.2)
	return true

func tick(dt: float) -> void:
	t += dt
	for u in host.units:
		var p := host.flat(u)
		u["speed"] = lerpf(float(u.get("speed", 0.0)), minf(9.0, p.distance_to(u.get("was_at", p)) / maxf(dt, 0.001)), minf(1.0, dt * 9.0))
		u["was_at"] = p
		if not host.alive(u):
			u["firm"] = -1.0
			u["halt"] = -1.0

func blow(a: Dictionary, v: Dictionary, blocked: bool, zone: String) -> void:
	if a.is_empty() or v.is_empty() or a["team"] == v["team"] or host.ult.hitting or blocked or not host.alive(v) or host.riding(v):
		return
	if kind(a) == SPEAR and float(v.get("speed", 0.0)) > RUNS:
		v["halt"] = t + HALT
		said["halt"] += 1
		(v["f"] as Fighter3D).stun(0.3)
		if v == host.me:
			host.say("A SPEAR STOPS YOU", 1.0)
