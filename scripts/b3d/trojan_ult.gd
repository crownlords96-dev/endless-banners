class_name TrojanUlt
extends Node
## The commanders' ultimates on the Trojan Horse field (Yahya, Jan 2 2027: without limit, and the
## rage fills 10% slower than in the Arena duel). It stands in for Battle3D before the ultimates
## written for the Arena (they call it `war`), and deals their blows to everybody who is there.
## His rules hold here too: nobody is hurt inside his own castle, and a driver is hurt only by the
## ultimate of a spearman or a shooter.

const Battle := preload("res://scripts/b3d/battle3d.gd")
const FILL := 0.9              # of the Arena's rage
const REACH := 15.0            # how far the one he calls it on may stand
const REACH_BOW := 24.0
const SEEN := 48.0             # a far ultimate is fought without being drawn
const PAUSE := 5.0             # the computer: one at a time in each team, and a breath between
const ARENA_R := 9999.0        # no wall round this field
const WALK_R := 9999.0
const NEAR := 2.6
const REST := 3.0              # who was hit by one is spared by the next

var host: Trojan3D
var stage: Node3D              # their own place: none of them finds the sun and darkens the day for all
var runs := {}                 # Fighter3D -> {"n": what stays on the field or null, "t": seconds, "prey": Fighter3D, "u": his row, "far": bool}
var push := {}
var spared := {}               # Fighter3D -> [who hit him, until]
var wait := [0.0, 0.0]
var now := 0.0
var asked := 0.0
var casts := 0
var blows := 0
var hitting := false           # a blow of an ultimate is being dealt

# what the ultimates ask of a battle
var net := false
var tnet := false
var ai_off := false
var dev_cam := Vector3.ZERO
var shake := 0.0
var cam: Camera3D:
	get: return host.cam
var over: String:
	get: return host.over

func setup(t: Trojan3D) -> void:
	host = t
	stage = Node3D.new()
	host.world.add_child(stage)
	host.add_child(self)

static func has(id: String) -> bool:
	return Battle.has_ult(id)

func row(f: Fighter3D) -> Dictionary:
	return Battle.ult_for(f)

## Which of his ultimates comes next (a commander may have two).
func pick(f: Fighter3D) -> void:
	if not has(f.id) or (f.ult_key != "" and not f.ult_used):
		return
	f.ult_used = false
	var keys := Battle.ult_keys(f.id)
	f.ult_key = keys[host.rng.randi() % keys.size()]

func full(f: Fighter3D) -> bool:
	return has(f.id) and f.rage >= Fighter3D.MAX_RAGE

func busy(f: Fighter3D) -> bool:
	return runs.has(f)

func press() -> void:
	if host.alive(host.me) and full(host.me["f"]) and not busy(host.me["f"]):
		asked = 0.7

## Before the feet are set: throw-backs, and who calls his ultimate now.
func tick(dt: float) -> void:
	now += dt
	asked -= dt
	for t in 2:
		wait[t] = maxf(0.0, float(wait[t]) - dt)
	for f: Fighter3D in push.keys():
		var p: Dictionary = push[f]
		p["t"] = float(p["t"]) - dt
		if float(p["t"]) <= 0.0 or not f.alive():
			push.erase(f)
		else:
			f.holder.position += (p["v"] as Vector3) * dt
	for f: Fighter3D in runs.keys():
		var r: Dictionary = runs[f]
		r["t"] = float(r["t"]) - dt
		if float(r["t"]) <= 0.0 and not is_instance_valid(r["n"]):
			runs.erase(f)
	if not host.live:
		return
	for u in host.units:
		var f: Fighter3D = u["f"]
		pick(f)
		if not full(f) or busy(f) or not host.alive(u) or not f.can_act() or host.riding(u) or host.safe(u):
			continue
		if u == host.me and not host.auto:
			if asked <= 0.0:
				continue
			var o := target(u)
			if o.is_empty():
				host.say("NO ENEMY IN REACH", 1.0)
				asked = 0.0
				continue
			asked = 0.0
			cast(u, o)
		elif float(wait[u["team"]]) <= 0.0 and not _team_busy(u["team"]):
			var o := target(u)
			if not o.is_empty():
				cast(u, o)

func _team_busy(team: int) -> bool:
	for f: Fighter3D in runs:
		if int(host._of(f)["team"]) == team and not (f == host.me["f"] and not host.auto):
			return true
	return false

## After everything else: an ultimate that lives looks at the one it was called on, so he is never nobody.
func settle() -> void:
	for f: Fighter3D in runs:
		var r: Dictionary = runs[f]
		var prey: Fighter3D = r["prey"]
		var o := host._of(prey)
		if not host.alive(o) or host.safe(o):
			var n := target(host._of(f))
			if not n.is_empty():
				r["prey"] = n["f"]
				prey = n["f"]
		if f.foe == null or not f.foe.alive():
			f.foe = prey
	if shake > 0.0:
		var near := 99.0
		for f: Fighter3D in runs:
			near = minf(near, (runs[f]["prey"] as Fighter3D).holder.position.distance_to(host.cam.position))
		host.shake = maxf(host.shake, shake * clampf(1.4 - near / 28.0, 0.0, 1.0) * 0.6)
		shake = 0.0

## May this one's ultimate hurt that one?
func can_hurt(u: Dictionary, o: Dictionary) -> bool:
	if o.is_empty() or u["team"] == o["team"] or not host.alive(o) or host.safe(o):
		return false
	return not host.riding(o) or u["spearman"] or host.shooter(u)

func target(u: Dictionary) -> Dictionary:
	var best := {}
	var bd := REACH_BOW if host.shooter(u) else REACH
	var look := Vector2(sin(host.yaw), cos(host.yaw))
	for o in host.units:
		if not can_hurt(u, o) or not host.cover.sees(u, o):
			continue
		var v := host.flat(o) - host.flat(u)
		var l := v.length()
		if l > bd and best.is_empty():
			continue
		if u == host.me and not host.auto:
			l += (1.0 - v.normalized().dot(look)) * 5.0       # the one he looks at
		if l < bd or (best.is_empty() and v.length() < bd):
			bd = l
			best = o
	return best

func cast(u: Dictionary, o: Dictionary) -> void:
	host.cover.reveal(u)
	var f: Fighter3D = u["f"]
	var victim: Fighter3D = o["f"]
	var d := row(f)
	f.ult_used = true
	f.rage = 0.0
	casts += 1
	f.foe = victim
	u["throwing"] = false
	var to := victim.holder.global_position - f.holder.global_position
	to.y = 0
	if to.length() > 0.1:
		f.holder.rotation.y = atan2(to.x, to.z)
	f.cast(float(d["t"]))
	var far: bool = f.holder.global_position.distance_to(cam.global_position) > SEEN
	var r := {"n": null, "t": maxf(float(d["t"]), float(d["hit"])) + 0.6, "prey": victim, "u": d, "far": far}
	runs[f] = r
	wait[u["team"]] = PAUSE + float(d["hit"])
	host.tell("%s:  %s" % [u["name"], String(d["n"])], u["team"])
	if far:
		_later(float(d["hit"]) + 0.3, func(): _volley_hits(f, (r["prey"] as Fighter3D).holder.global_position, NEAR, float(d["mult"]), float(d.get("down", 0.0)), d))
		return
	var at := f.holder.global_position
	var mine: bool = u == host.me
	if mine:
		host.say(String(d["n"]).to_upper(), 1.8)
	Sfx.play("ult_rise")
	_later(maxf(0.0, float(d["hit"]) - 1.37), func(): Sfx.own(f.id, "ult"))
	var sign := String(d.get("sign", ""))
	match sign:
		"aegis":
			r["n"] = Aegis3D.raise(self, stage, f, d, mine)
			f.on_aegis = _on_aegis
			return
		"fort":
			r["n"] = Fort3D.raise(self, stage, f, d, mine)
			f.on_aegis = _on_aegis
			return
		"volley":
			r["n"] = Volley3D.raise(self, stage, f, d, mine, false)
			return
		"battery":
			r["n"] = Battery3D.raise(self, stage, f, d, mine, false)
			return
	var stays := Battle.stay_kinds()
	if stays.has(sign):
		r["n"] = (stays[sign] as Callable).call(self, stage, f, d, mine, false)
		return
	if sign != "":
		Sign3D.ult(stage, d, at, f.forward(), to.length(), f.holder.get_meta("fx_pal", []), victim.holder)
	else:
		Battle.ult_model(stage, f, d, to)
	Bits3D.rise(stage, at, Color(0.55, 0.8, 1.0) if sign == "flood" else Color(1.0, 0.8, 0.3), 30, 1.3)
	_ring(u, victim, float(d["hit"]))
	_later(float(d["hit"]), func(): _beast(f, r["prey"], d))

## What was summoned comes down on him, and half of it on those round him.
func _beast(f: Fighter3D, victim: Fighter3D, d: Dictionary) -> void:
	if over != "" or not f.alive() or not can_hurt(host._of(f), host._of(victim)):
		return
	var at := victim.holder.global_position
	Sfx.play("ult_boom")
	shake = maxf(shake, 0.45)
	var away := at - f.holder.global_position
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else f.forward()
	var sign := String(d.get("sign", ""))
	if sign != "":
		Sfx.play({"flood": "water", "lion": "quake", "falcon": "wind", "panther": "fire"}.get(sign, "power"))
		Sign3D.ult_hit(stage, sign, at, away, f.holder.get_meta("fx_pal", []))
		push[victim] = {"v": away * (2.6 if d.has("down") else 7.0 if sign == "flood" else 5.0), "t": 0.35}
	else:
		Sfx.play("thunder")
		Fx3D.play(stage, "shock_ring", at + Vector3(0, 0.04, 0), victim.forward(), "", 0.0, 1.6)
		Fx3D.play(stage, "ground_crack", at + Vector3(0, 0.03, 0), victim.forward(), "", 0.0, 1.4)
		Bits3D.feathers(stage, at + Vector3(0, 1.5, 0), Color(1.0, 0.82, 0.3))
	_volley_hits(f, at, NEAR, float(d["mult"]), float(d.get("down", 0.0)), d)

# ---------------------------------------------------------------- what the ultimates call

func team_on() -> bool:
	return true

func side_color(f: Fighter3D) -> Color:
	return TrojanMap.BLUE if int(host._of(f)["team"]) == 0 else TrojanMap.RED

func aim_point() -> Vector3:
	return host.aim_point()

func _ground_under(p: Vector3) -> Vector3:
	if host.auto:
		p = (runs.values()[0]["prey"] as Fighter3D).holder.global_position if not runs.is_empty() else p
		return Vector3(p.x, 0, p.z)
	var a := cam.global_position
	var d := p - a
	var g := a + d * (a.y / -d.y) if d.y < -0.001 else p
	return Vector3(g.x, 0, g.z)

func _later(sec: float, cb: Callable) -> void:
	var tm := Timer.new()        # his own timer: it dies with the match
	tm.one_shot = true
	tm.wait_time = maxf(0.01, sec)
	tm.timeout.connect(func():
		tm.queue_free()
		cb.call())
	add_child(tm)
	tm.start()

func _volley_mark(_f: Fighter3D, _at: Vector3) -> void:
	pass

func _ice_fell(_who: Fighter3D) -> void:
	pass

func _spared(f: Fighter3D, o: Fighter3D) -> bool:
	var r: Array = spared.get(o, [])
	return not r.is_empty() and r[0] != f and now < float(r[1])

func _hurt(f: Fighter3D, o: Fighter3D, dmg: float, down: float) -> bool:
	if o.downed() or o.state == "cast" or _spared(f, o):
		return false
	if o.aegis_stops(f):
		_on_aegis(f, o)
		var r: Dictionary = runs.get(o, {})
		if is_instance_valid(r.get("n")) and r["n"] is Aegis3D:
			r["n"].shatter()
		return false
	o.guard = false
	hitting = true
	o.take(dmg, f)
	hitting = false
	blows += 1
	spared[o] = [f, now + REST]
	if down > 0.0 and o.alive() and not o.fort and not host.riding(host._of(o)) and not host.traits.holds(host._of(o)):
		o.knock(down)
	return true

## Everybody within `rad` metres of `at`: the one it was called on takes it whole, the others half.
func _volley_hits(f: Fighter3D, at: Vector3, rad: float, mult := 0.0, down := 0.0, d := {}) -> void:
	if over != "" or not is_instance_valid(f.holder):
		return
	var u := host._of(f)
	var r: Dictionary = runs.get(f, {})
	if d.is_empty():
		d = r.get("u", row(f))
	if mult <= 0.0:
		mult = float(d["mult"])
	var prey: Fighter3D = r.get("prey")
	host.ruin.burst(at, minf(rad, 4.5), f.holder.global_position)
	for o in host.units:
		if not can_hurt(u, o):
			continue
		var v: Fighter3D = o["f"]
		var to := v.holder.global_position - at
		to.y = 0
		if to.length() > rad:
			continue
		var whole: bool = v == prey or v == f.foe
		if _hurt(f, v, float(Fighter3D.DMG["strike"]) * mult * (1.0 if whole else 0.5), down if whole else 0.0) and whole and down <= 0.0 and v.alive() and d.has("stun") and not host.riding(o):
			v.stun(float(d["stun"]))

func _volley_poison(f: Fighter3D) -> void:
	var r: Dictionary = runs.get(f, {})
	if over != "" or r.is_empty() or not can_hurt(host._of(f), host._of(r["prey"])):
		return
	var v: Fighter3D = r["prey"]
	var had := v.hp
	v.sap(float(r["u"]["sap"]), f)
	if v.hp < had:
		Bits3D.rise(stage, v.holder.global_position, r["u"].get("glow", Volley3D.GREEN), 6, 0.7)

func _aegis_hits(f: Fighter3D, at: Vector3, dir: Vector3, far: float) -> bool:
	var any := false
	var r: Dictionary = runs.get(f, {})
	host.ruin.line(at, dir, far, Aegis3D.WIDE)
	for o in host.units:
		if r.is_empty() or not can_hurt(host._of(f), o) or o["f"].downed():
			continue
		var v: Fighter3D = o["f"]
		var to := v.holder.global_position - at
		to.y = 0
		var along := to.dot(dir)
		if along < -0.6 or along > far + 0.7 or (to - dir * along).length() > Aegis3D.WIDE:
			continue
		if _hurt(f, v, float(Fighter3D.DMG["strike"]) * float(r["u"]["mult"]), float(r["u"].get("down", 0.0))):
			push[v] = {"v": dir * 6.0, "t": 0.4}
		any = true
	if any:
		Sfx.play("ult_boom")
		Sfx.play("block_mace")
		shake = maxf(shake, 0.5)
	return any

func _on_aegis(from: Fighter3D, victim: Fighter3D) -> void:
	var r: Dictionary = runs.get(victim, {})
	if from != null and is_instance_valid(r.get("n")) and r["n"].has_method("ring"):
		r["n"].ring(from.chest())
	Sfx.play("block")

func _fort_heal(f: Fighter3D, part: float) -> void:
	Bits3D.rise(stage, f.holder.global_position, Color(0.4, 1.0, 0.5), 9, 0.9)
	f.hp = minf(f.max_hp, f.hp + f.max_hp * part)

func _fort_hits(f: Fighter3D, at: Vector3) -> void:
	var d := row(f)
	_volley_hits(f, at, Fort3D.REACH, float(d["mult"]), float(d.get("down", 0.0)))

## The ring under the one it comes for, in the colour of the side that called it.
func _ring(u: Dictionary, victim: Fighter3D, sec: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 44
	tm.ring_segments = 5
	var ring := MeshInstance3D.new()
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = side_color(u["f"])
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_method(func(k: float):
		if is_instance_valid(victim.holder):
			ring.global_position = victim.holder.global_position + Vector3(0, 0.06, 0)
			ring.scale = Vector3(1, 0.5, 1) * NEAR * lerpf(1.7, 1.0, k), 0.0, 1.0, sec)
	tw.tween_callback(ring.queue_free)
