class_name TrojanHurt
extends RefCounted
## What a blow does to health, sword and shield in the Trojan Horse (Yahya, Jan 2 2027). It only shows: no
## damage, speed or rule changes here. Each fighter's body, blade and shield is a TrojanWounds; the bars and
## the hero's own screen are fed from here (TrojanHud draws them).

const NEAR := 24.0
const TRAILS := 15.0          # metres from the camera within which blades leave their ribbon
const LOW := 0.25

var host: Trojan3D
var bars := {}                # fighter -> {"ghost": share, "wait": s, "kick": 0..1, "gain": 0..1, "last": share}
var wounds := {}              # fighter -> TrojanWounds or null
var trailed := {}
var stings: Array = []        # where the hero was hit from: [world direction, seconds, blocked]
var screen_k := 0.0
var screen_m: ShaderMaterial
var heart := 0.0
var heart_p := 9.0
var said := {"cut": 0, "stop": 0, "crack": 0, "clash": 0}

func _init(h: Trojan3D) -> void:
	host = h
	for u in h.units:
		bar(u["f"])
	var red := LastBreath3D._blood_mat()      # on open ground under the sky a wet one shines white
	red.roughness = 0.85
	red.metallic_specular = 0.1
	LastBreath3D.warm(h.world, h.cam.global_position - h.cam.global_basis.z * 3.0, h.box)

## His bar; the first call dresses him too.
func bar(f: Fighter3D) -> Dictionary:
	if not bars.has(f):
		bars[f] = {"ghost": 1.0, "wait": 0.0, "kick": 0.0, "gain": 0.0, "last": 1.0}
		wounds[f] = TrojanWounds.make(f, host.world)
	return bars[f]

func clear(u: Dictionary) -> void:
	var f: Fighter3D = u["f"]
	if wounds.get(f) != null:
		(wounds[f] as TrojanWounds).heal()
	bars[f] = {"ghost": 1.0, "wait": 0.0, "kick": 0.0, "gain": 1.0, "last": 1.0}

## After Trojan3D._blow. `a` may be empty.
func blow(a: Dictionary, v: Dictionary, dmg: float, blocked: bool, zone: String) -> void:
	var f: Fighter3D = v["f"]
	var b := bar(f)
	b["kick"] = 1.0 if dmg >= 18.0 else maxf(float(b["kick"]), 0.6)
	b["wait"] = 0.45
	var from := Vector3.ZERO if a.is_empty() else (f.holder.global_position - (a["f"] as Fighter3D).holder.global_position)
	from.y = 0.0
	from = from.normalized()
	if v == host.me and from != Vector3.ZERO:
		stings.append([-from, 0.9, blocked])
		if stings.size() > 4:
			stings.pop_front()
	var at := f.chest()
	var w: TrojanWounds = wounds.get(f)
	var near := host.cam.global_position.distance_to(at) < NEAR
	var big := not a.is_empty() and (a["f"] as Fighter3D).move_now != "strike"
	var hand: bool = zone == "" and not a.is_empty() and not host.ult.hitting and not a["throwing"]
	var few := 3 if Bits3D.lite else 8 if big else 5
	if blocked:
		said["stop"] += 1
		if w != null:
			if host.traits.kind(a) == TrojanTraits.HAMMER:      # his blows wear a shield out twice as fast
				w.stopped(big)
			var deeper := w.stopped(big)
			if near:
				w.splinter((1.7 if deeper else 0.6) if f.holder.has_meta("attach_shield") else 0.3)
				_iron(_guard_at(f), -from, big)
			if deeper:
				said["crack"] += 1
				if near:
					Sfx.at(at, "shield_crack")
			if w.wear >= 1.0:
				host.moves.shatter(v, -from)
		return
	if w != null:
		w.struck()
		if near:
			w.spray(at + Vector3(0, randf_range(-0.2, 0.25), 0), from, few)
			if f.holder.global_position.y < 0.05:
				w.stain(f.holder.global_position + from * randf_range(0.3, 0.9) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), randf_range(0.12, 0.26))
	if near:
		Sfx.at(at, "blood")
	if not hand:
		return
	said["cut"] += 1
	var mine: TrojanWounds = wounds.get(a["f"])
	if mine != null:
		mine.cut(big)
	# both were swinging and looking at each other: the blades met on the way
	if near and (v["f"] as Fighter3D).state == "attack" and f.forward().dot(-from) > 0.5 and f.style != "bow":
		said["clash"] += 1
		_iron((at + (a["f"] as Fighter3D).chest()) * 0.5 + Vector3(0, 0.25, 0), Vector3.UP, big)
		Sfx.at(at, "block")

func _guard_at(f: Fighter3D) -> Vector3:
	if f.holder.has_meta("attach_shield"):
		return (f.holder.get_meta("attach_shield") as Node3D).global_position + f.forward() * 0.15
	return f.chest() + f.forward() * 0.5

## Iron on iron: a fan of sparks, a blink of light.
func _iron(at: Vector3, way: Vector3, big: bool) -> void:
	Bits3D.sparks(host.world, at, (way + Vector3.UP * 0.6).normalized(), Color("#ffe2a0"), 18 if big else 11, 7.5 if big else 5.5)
	Bits3D.flash(host.world, at, Color("#ffcf80"), 3.2 if big else 2.0, 0.16)

func tick(dt: float) -> void:
	var eye := host.cam.global_position
	for u in host.units:
		var f: Fighter3D = u["f"]
		var b := bar(f)
		var now := clampf(f.hp / f.max_hp, 0.0, 1.0)
		if now > float(b["last"]) + 0.004:
			b["gain"] = 1.0
		b["last"] = now
		b["wait"] = float(b["wait"]) - dt
		if float(b["ghost"]) < now:
			b["ghost"] = now
		elif float(b["wait"]) <= 0.0:
			b["ghost"] = move_toward(float(b["ghost"]), now, dt * (0.25 + (float(b["ghost"]) - now) * 2.0))
		b["kick"] = maxf(0.0, float(b["kick"]) - dt * 3.5)
		b["gain"] = maxf(0.0, float(b["gain"]) - dt * 1.6)
		var far := eye.distance_to(f.holder.global_position)
		if wounds[f] != null:
			(wounds[f] as TrojanWounds).live(dt, far)
		if far < TRAILS and not host.riding(u):
			if not trailed.has(f):
				trailed[f] = true
				SwordTrail3D.setup(f)
		if trailed.has(f):
			SwordTrail3D.tick(f)
	for s in stings:
		s[1] -= dt
	while stings.size() > 0 and stings[0][1] <= 0.0:
		stings.pop_front()
	_own_screen(dt)

## The hero close to death: his heart is heard, colour leaves the picture, blood creeps in at its edges.
func _own_screen(dt: float) -> void:
	var f: Fighter3D = host.me["f"]
	var share := f.hp / f.max_hp
	var on := f.alive() and host.over == "" and share < LOW
	heart_p += dt
	if on:
		heart -= dt
		if heart <= 0.0:
			heart = lerpf(0.62, 1.0, clampf(share / LOW, 0.0, 1.0))
			heart_p = 0.0
			Sfx.play("heartbeat")
	screen_k = move_toward(screen_k, clampf((LOW - share) / (LOW - LastBreath3D.LINE), 0.25, 1.0) if on else 0.0, dt * 1.4)
	if screen_k <= 0.0:
		if screen_m != null and host.box.material == screen_m:
			host.box.material = null
		return
	if screen_m == null:
		screen_m = ShaderMaterial.new()
		screen_m.shader = LastBreath3D.shader(LastBreath3D.SCREEN)
	host.box.material = screen_m
	screen_m.set_shader_parameter("k", screen_k)
	screen_m.set_shader_parameter("beat", beat())

func beat() -> float:
	return maxf(exp(-heart_p * 6.0), 0.7 * exp(-absf(heart_p - 0.18) * 16.0))
