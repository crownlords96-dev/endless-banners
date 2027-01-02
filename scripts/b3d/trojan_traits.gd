class_name TrojanTraits
extends RefCounted
## One gift for every kind of fighter (Yahya, Jan 2 2027, approved: the spear stops a runner, the hammer
## breaks shields faster, the armoured one does not fall to the first blow). The gifts of the man on foot and
## of the shooter, and all numbers, are Claude's.
##
## `joint` is a DRAFT for him to see and is off in the game: two mates who strike the same enemy together.

enum {FOOT, SPEAR, SHOOTER, ARMOURED, HAMMER}
const TELL := ["Foot: faster dodge", "Spear: stops runners", "Shooter: strong on towers", "Armour: first blow holds", "Hammer: breaks shields"]
const ROLL := 2.0             # seconds until the man on foot may dodge again (others TrojanMoves.ROLL_WAIT)
const RUNS := 4.4             # m/s: from here on he is a runner
const HALT := 1.3             # seconds a stopped runner only walks
const SLOW := 0.42
const HIGH := 1.2             # a shot from a tower
const FIRM := 25.0            # seconds until armour holds again

const PAIR := 0.5            # seconds between the two blows
const PAIR_REST := 5.0
const PAIR_DMG := 20.0
static var joint := false

var host: Trojan3D
var t := 0.0
var said := {"halt": 0, "firm": 0, "joint": 0}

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
	if joint and zone == "":
		_together(a, v)

# ---------------------------------------------------------------- draft: the joint blow

func _together(a: Dictionary, v: Dictionary) -> void:
	var was: Array = v.get("pair", [])
	v["pair"] = [a, t]
	if was.is_empty() or was[0] == a or was[0]["team"] != a["team"] or t - float(was[1]) > PAIR or t < float(v.get("pair_rest", -1.0)):
		return
	v["pair_rest"] = t + PAIR_REST
	said["joint"] += 1
	var f: Fighter3D = v["f"]
	var at := f.holder.global_position
	var mid := ((a["f"] as Fighter3D).holder.global_position + (was[0]["f"] as Fighter3D).holder.global_position) * 0.5
	var away := Vector2(at.x - mid.x, at.z - mid.z)
	away = away.normalized() if away.length() > 0.05 else Vector2.RIGHT
	f.hp = maxf(1.0, f.hp - PAIR_DMG)      # it throws him down; the kill stays a plain blow's
	host.bump.push(v, away * 5.5)
	if not holds(v):
		f.knock(1.7)
	if host.cam.global_position.distance_to(at) > 45.0:
		return
	Sfx.at(at, "hit_heavy")
	Sfx.at(at, "crit")
	for q: Dictionary in [a, was[0]]:       # two streaks of bronze sparks that cross in him
		var from := (q["f"] as Fighter3D).chest()
		Bits3D.sparks(host.world, f.chest(), (f.chest() - from).normalized(), Color("#ffd27a"), 16, 6.5)
	_crown(at)
	if a == host.me or was[0] == host.me:
		host.shake = maxf(host.shake, 0.45)
		host.say("JOINT BLOW", 1.1)
		host.hud.number(f.chest(), PAIR_DMG, true, false)

## Two rings of bronze blades that open from him, one from each side.
func _crown(at: Vector3) -> void:
	for side in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var pm := PrismMesh.new()
		pm.size = Vector3(0.16, 0.62, 0.05)
		mm.mesh = pm
		mm.instance_count = 11
		for i in 11:
			var b := i * TAU / 11.0 + side * 0.28
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -b + PI / 2) * Basis(Vector3.RIGHT, 1.15), Vector3(cos(b), 0, sin(b))))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#ffcf6b") if side == 0 else Color("#fff1cf")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.world.add_child(mi)
		mi.global_position = at + Vector3(0, 0.25 + side * 0.35, 0)
		mi.scale = Vector3.ONE * 0.4
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "scale", Vector3(2.5 - side * 0.7, 1.0, 2.5 - side * 0.7), 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
		tw.tween_property(mi, "rotation:y", 0.9 if side == 0 else -0.9, 0.55)
		tw.chain().tween_property(mi, "scale", Vector3(2.7, 0.01, 2.7), 0.18)
		tw.chain().tween_callback(mi.queue_free)
