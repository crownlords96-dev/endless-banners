class_name TrojanKinds
extends RefCounted
## Several kinds of every movement in the Trojan Horse mode (Yahya, Jan 2 2027), from real people's movements
## (TrojanMotion) beside each commander's own:
##   his way    everyone gets his own walk, run and stance for the match; while nothing happens he looks round,
##              stretches, puts a hand on his hip; he creeps when an enemy is not far; he limps when badly hurt
##   tired      after TIRED seconds of running he runs bent and heavy, and pants when he stops (looks only)
##   healing    hurt, standing still and out of danger he drinks or binds his wound: slowly up to HEAL_TO of his health
##   blows      other cuts and a kick take turns with his own strikes, in the same time and with the same harm
##   struck     by where it came from: the chest, the head, the back
##   dodge      ahead a roll, a diving roll, a front flip or a leap; aside a cartwheel or a side flip; back a back flip
##   cart       three more ways to push; rising: three more ways to get up when he is saved
## All of it is a Fighter3D's `styles`; other modes leave that empty.

const WALKS := ["", "walk_strong", "walk_march", "walk_calm", "walk_macho"]
const RUNS := ["", "run_fast", "run_jog", "run_sprint", "run_long"]
const STANDS := ["", "idle_rest", "idle_strong"]
const BREAKS := ["idle_look", "idle_stretch", "idle_hip"]
const CUTS := {"cut_wide": 0.37, "cut_lunge": 0.42, "cut_chop": 0.5, "kick": 0.42}     # when the blow lands, 0..1
const SPEAR_CUTS := ["cut_chop", "kick", "cut_wide"]
## a dodge: [seconds, how much of the move is used]
const DODGES := {"roll": [0.72, 1.0], "roll_low": [0.95, 0.8], "flip_front": [1.05, 0.88], "leap": [0.9, 1.0],
	"flip_side": [0.9, 1.0], "wheel": [1.1, 0.86], "flip_back": [0.92, 1.0]}
const PUSHES := ["", "push_low", "push_arms", "push_steady"]
const RISES := ["", "rise_side", "rise_knee", "rise_hand"]
const RISE_T := 1.7
const TIRED := 12.0
const RESTED := 4.0
const HEAL_WAIT := 3.0          # he stands still so long first
const HEAL_BELOW := 0.55
const HEAL_TO := 0.6
const HEAL_RATE := 0.035        # of his health, a second
const HEAL_FAR := 14.0
const NEAR := 9.0

var host: Trojan3D
var said := {}                  # how often each kind was seen
var ahead: Array = []           # moves still to be fitted, one a frame, so that none comes as a jerk
var off := false                # tests: everybody moves his own way only
var pick := ""                  # tests and films: the next choice is this one

func _init(h: Trojan3D) -> void:
	host = h
	var seen := {}
	for u in host.units:
		var f: Fighter3D = u["f"]
		u.merge({"wind": 0.0, "spent": false, "calm": randf_range(3.0, 9.0), "brk": "", "brk_t": 0.0, "mend": "", "mend_t": 0.0, "mend_cd": randf_range(0.0, 6.0), "cup": null,
			"foe_d": 99.0, "look_t": randf() * 0.3, "sly": randf() < 0.35, "ready": randf() < 0.5,
			"walk": _one(WALKS), "run": _one(RUNS), "stand": _one(STANDS)})
		if f.anim == null or f.slot("idle") == "":
			u["walk"] = ""
			u["run"] = ""
			u["stand"] = ""
		elif not f.anim.has_animation("run") and u["run"] == "":
			u["run"] = "run_jog"           # a shooter has no run of his own: he only walked faster
		if f.anim != null:
			TrojanMotion.of(f, "hit_chest")        # the moves are hung on his player now, while he only stands
		# the blows need to know when they land, in the time his own take
		if f.style != "bow" and f.anim != null and f.anim.has_animation("strike"):
			var d := (f.holder.get_meta("def", {}) as Dictionary).duplicate()
			var an: Dictionary = (d.get("anims", {}) as Dictionary).duplicate()
			var own := f.anim.get_animation("strike").length / maxf(0.1, Char3D.speed_of(f.holder, "strike"))
			for nm: String in CUTS:
				an["t/" + nm] = {"hit": CUTS[nm], "speed": clampf(float(TrojanMotion.info(nm)["long"]) / own, 0.75, 1.9)}
			d["anims"] = an
			f.holder.set_meta("def", d)
		if not seen.has(f.id):
			seen[f.id] = true
			for nm: String in ["hit_chest", "hit_head", "hit_back", "flip_back", "roll_low", "wheel", "flip_side", "leap", "flip_front", "run_tired", "walk_tired", "idle_tired", "walk_hurt", "idle_ready"]:
				ahead.append([f, nm])
			if f.style != "bow":
				for nm: String in CUTS:
					ahead.append([f, nm])

func _one(l: Array) -> String:
	if pick != "" and l.has(pick):
		return pick
	return l[randi() % l.size()]

func _count(nm: String) -> void:
	said[nm] = int(said.get(nm, 0)) + 1

## This move of his is `nm` from now on ("" = his own). If he is in the middle of it he goes over softly.
func wear(u: Dictionary, slot: String, nm: String) -> void:
	var f: Fighter3D = u["f"]
	var full := "" if nm == "" else TrojanMotion.of(f, nm)
	if String(f.styles.get(slot, "")) == full:
		return
	if full == "":
		f.styles.erase(slot)
	else:
		f.styles[slot] = full
		_count(nm)
	if slot in ["walk", "run"]:
		if full == "":
			f.styles.erase(slot + "_pace")
		else:
			f.styles[slot + "_pace"] = maxf(0.3, TrojanMotion.pace(f, nm))
	if f.cur == slot and f.anim != null:
		var k := f.anim.speed_scale
		f.cur = ""
		f.play(slot, 1.0 if slot == "idle" else k, 0.35)

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if ahead.size() > 0:
		var a: Array = ahead.pop_front()
		TrojanMotion.of(a[0], a[1])
	for u in host.units:
		_man(u, dt)

func _man(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	u["mend_cd"] = maxf(0.0, float(u["mend_cd"]) - dt)
	if f.anim == null or off:
		if off and not f.styles.is_empty() and f.can_act():
			f.styles = {}
			f.cur = ""
			f.play("idle")
		return
	if not host.alive(u) or host.riding(u):
		stop_mend(u)
		u["wind"] = 0.0
		u["spent"] = false
		return
	u["look_t"] = float(u["look_t"]) - dt
	if float(u["look_t"]) <= 0.0:
		u["look_t"] = 0.3
		u["foe_d"] = 99.0
		for o in host.units:
			if o["team"] != u["team"] and host.alive(o):
				u["foe_d"] = minf(u["foe_d"], host.flat(o).distance_to(host.flat(u)))
	# his breath
	u["wind"] = clampf(float(u["wind"]) + (dt if f.cur == "run" else -dt * 2.0), 0.0, TIRED + 1.0)
	if float(u["wind"]) >= TIRED:
		u["spent"] = true
	elif float(u["wind"]) < RESTED:
		u["spent"] = false
	if int(u["push"]) >= 0 or not (u["aid"] as Dictionary).is_empty() or float(u["roll_t"]) >= 0.0:
		stop_mend(u)
		wear(u, "idle", "")          # the poses of TrojanPose are built on his own stance
		return
	_mend_tick(u, dt)
	if u["mend"] != "":
		return
	var d := float(u["foe_d"])
	var lame: bool = f.hp < f.max_hp * 0.3
	wear(u, "walk", "walk_hurt" if lame else "walk_tired" if u["spent"] else "walk_low" if u["sly"] and d > 7.0 and d < 16.0 else String(u["walk"]))
	wear(u, "run", "run_tired" if u["spent"] else String(u["run"]))
	if f.cur != "idle" or d < NEAR or u["spent"]:
		u["brk"] = ""
		u["calm"] = randf_range(4.0, 10.0)
	elif u["brk"] == "":
		u["calm"] = float(u["calm"]) - dt
		if float(u["calm"]) <= 0.0:
			u["brk"] = _one(BREAKS)
			u["brk_t"] = float(TrojanMotion.info(u["brk"])["long"]) - 0.3
	else:
		u["brk_t"] = float(u["brk_t"]) - dt
		if float(u["brk_t"]) <= 0.0:
			u["brk"] = ""
			u["calm"] = randf_range(5.0, 12.0)
	wear(u, "idle", "idle_tired" if u["spent"] else u["brk"] if u["brk"] != "" else ("idle_ready" if u["ready"] else "") if d < NEAR else String(u["stand"]))

# ---------------------------------------------------------------- blows given and taken

## Before he strikes: which cut it is this time.
func strike(u: Dictionary, nm: String) -> void:
	var f: Fighter3D = u["f"]
	stop_mend(u)
	f.styles.erase("strike")
	f.styles.erase("strike2")
	if off or nm != "strike" or f.style == "bow" or Disc3D.throws(f) or not f.anim.has_animation("strike"):
		return
	if pick == "" and randf() > 0.5:
		return
	var c := _one(SPEAR_CUTS if u["spearman"] else CUTS.keys())
	var full := TrojanMotion.of(f, c)
	if full != "":
		f.styles["strike"] = full
		f.styles["strike2"] = full
		_count(c)

## A blow has reached him (Fighter3D plays "hit" right after): how his body takes it.
func struck(v: Dictionary, a: Dictionary, blocked: bool, zone: String) -> void:
	stop_mend(v)
	if off or blocked or v.is_empty():
		return
	var f: Fighter3D = v["f"]
	var kind := _one(["", "", "hit_chest", "hit_head"])
	if zone == "head":
		kind = "hit_head"
	elif zone == "chest":
		kind = "hit_chest"
	if not a.is_empty():
		var to := (a["f"] as Fighter3D).holder.position - f.holder.position
		to.y = 0
		if to.normalized().dot(f.forward()) < -0.35:
			kind = "hit_back"
	react(v, kind)

func react(v: Dictionary, kind: String) -> void:
	var f: Fighter3D = v["f"]
	var full := "" if kind == "" else TrojanMotion.of(f, kind)
	if full == "":
		f.styles.erase("hit")
	else:
		f.styles["hit"] = full
		_count(kind)

# ---------------------------------------------------------------- the dodge, the cart, the rise

## Which dodge it is: `way` is where he goes, `front` where his eyes are.
func dodge(u: Dictionary, way: Vector2, front: Vector2) -> String:
	var f: Fighter3D = u["f"]
	if off or f.anim == null:
		return "roll"
	var k := way.normalized().dot(front.normalized())
	var l := ["roll", "roll_low", "flip_front", "leap"]
	if k < -0.6:
		l = ["flip_back", "flip_back", "roll"]
	elif k < 0.5:
		l = ["wheel", "flip_side", "roll"]
	# not the same one twice running
	if pick == "":
		l = l.filter(func(x): return x != u.get("dodged", "") or x == "flip_back")
	var nm: String = pick if DODGES.has(pick) else _one(l)
	if nm != "roll" and TrojanMotion.of(f, nm) == "":
		nm = "roll"
	u["dodged"] = nm
	_count(nm)
	return nm

func push(u: Dictionary) -> String:
	# no two at the cart alike
	var l := PUSHES.filter(func(x): return not host.units.any(func(o): return o["f"] != u["f"] and int(o["push"]) >= 0 and o.get("push_kind", "") == x))
	var nm := "" if off else _one(l)
	if nm != "" and TrojanMotion.of(u["f"], nm) == "":
		nm = ""
	u["push_kind"] = nm
	if nm != "":
		_count(nm)
	return nm

func rise(o: Dictionary) -> String:
	var nm := "" if off else _one(RISES)
	if nm != "" and TrojanMotion.of(o["f"], nm) == "":
		nm = ""
	_count(nm if nm != "" else "rise_own")
	return nm

# ---------------------------------------------------------------- healing

func can_mend(u: Dictionary) -> bool:
	var f: Fighter3D = u["f"]
	return not off and f.hp < f.max_hp * HEAL_BELOW and float(u["hit_t"]) > 3.0 and float(u["foe_d"]) > HEAL_FAR and float(u["mend_cd"]) <= 0.0 and u["spear"] == null and u["pose"] != null

func mending(u: Dictionary) -> bool:
	return u["mend"] != ""

func _mend_tick(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	if u["mend"] == "":
		u["mend_t"] = float(u["mend_t"]) + dt if f.cur == "idle" and can_mend(u) and not f.guard else 0.0
		if float(u["mend_t"]) > HEAL_WAIT:
			mend(u)
		return
	if f.cur != "idle" or f.guard or float(u["hit_t"]) < 0.3 or float(u["foe_d"]) < HEAL_FAR * 0.6:
		stop_mend(u)
		return
	var was := float(u["mend_t"])
	u["mend_t"] = was + dt
	var long := float(TrojanMotion.info(u["mend"])["long"])
	f.hp = minf(f.max_hp * HEAL_TO, f.hp + f.max_hp * HEAL_RATE * dt)
	if is_instance_valid(u["cup"]):
		var fl: Node3D = u["cup"]
		var sk: Skeleton3D = f.holder.get_meta("skel")
		var t := fmod(float(u["mend_t"]), long) / long
		var hand := sk.global_transform * sk.get_bone_global_pose(Char3D.bone(sk, "RightHand"))
		var on := sk.global_transform * sk.get_bone_global_pose(Char3D.bone(sk, "RightHandMiddle1")) if Char3D.bone(sk, "RightHandMiddle1") >= 0 else hand
		var mouth := (sk.global_transform * sk.get_bone_global_pose(Char3D.bone(sk, "Head"))).origin + f.forward() * 0.12
		var at := hand.origin.lerp(on.origin, 0.9)
		var tip := 1.0 - smoothstep(0.28, 0.5, at.distance_to(mouth))
		var up := Vector3.UP.slerp((mouth - at + Vector3(0, -0.12, 0)).normalized(), tip * 0.8).normalized()
		var x := up.cross(f.forward()).normalized()
		fl.visible = t < 0.95
		fl.global_transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * 1.5), at + up * 0.05)
		if tip > 0.6 and int(was / 0.55) != int(float(u["mend_t"]) / 0.55):
			Sfx.at(mouth, "tgulp")
	if f.hp >= f.max_hp * HEAL_TO and float(u["mend_t"]) >= long * 0.95 or float(u["mend_t"]) > long * 2.0:
		Bits3D.rise(host.world, f.holder.global_position, Color(0.4, 1.0, 0.5), 10, 0.6)
		stop_mend(u)

func mend(u: Dictionary) -> void:
	var f: Fighter3D = u["f"]
	u["mend"] = _one(["heal_drink", "heal_bind"])
	u["mend_t"] = 0.0
	u["brk"] = ""
	wear(u, "idle", u["mend"])
	host.moves.stow(u, "back" if u["mend"] == "heal_drink" else "ground")      # bent over, a shield on his back stands off him
	if u["mend"] == "heal_drink":
		u["cup"] = host.moves._flask()
	else:
		Sfx.at(f.holder.global_position, "tkneel")

func stop_mend(u: Dictionary) -> void:
	if u["mend"] == "":
		return
	u["mend"] = ""
	u["mend_t"] = 0.0
	u["mend_cd"] = 8.0
	if is_instance_valid(u["cup"]):
		(u["cup"] as Node3D).queue_free()
	u["cup"] = null
	if u["stow"] != "" and int(u["push"]) < 0:
		host.moves.stow(u, "")
	wear(u, "idle", String(u["stand"]))

## The computer's men look after themselves too, when nobody is about.
func bot(u: Dictionary, dt: float) -> bool:
	if mending(u) or (can_mend(u) and (u["foe"] as Dictionary).is_empty() and not u.get("mounting", false)):
		(u["f"] as Fighter3D).walk(Vector3.ZERO, dt, 0.0)
		return true
	return false

func clear(u: Dictionary) -> void:
	stop_mend(u)
	wear(u, "idle", "")
	u["wind"] = 0.0
	u["spent"] = false
	u["brk"] = ""
