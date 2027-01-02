class_name Fighter3D
extends RefCounted
## One fighter of the 3D battle (phase 2): the player's commander and his opponent are
## both this. It owns the character built by Char3D, its health, and the rules of a
## blow: an attack lands at its "hit moment" (3D Studio) on whoever stands close and in
## front; a guard that faces the blow takes most of it away.

const MAX_HP := 160.0
const DMG := {"strike": 10.0, "heavy": 22.0, "skill1": 15.0}   # the skill lands several times
const MAX_ENERGY := 100.0
const SKILL_COST := 60.0
const GAIN_HIT := 14.0      # energy for a blow or arrow that lands
const GAIN_BLOCK := 9.0     # for a blow or arrow caught on the guard
const GAIN_HURT := 6.0      # for being hurt
const MAX_RAGE := 100.0     # the ultimate fires by itself when this is full (battle3d._ult_check)
const RAGE_HIT := 11.0      # rage for a blow that lands, a blow caught on the guard, a blow that hurts
const RAGE_BLOCK := 5.0
const RAGE_HURT := 9.0
const REACH := 3.0          # metres from attacker to victim
const CLOSE := 2.5          # this near, a blow lands whatever way he faces
const BODY := 1.9           # two fighters never stand closer than this (no bodies inside each other)
const BODY_BLOW := 2.4      # ...and this far while one of them swings: a blow leans the body well forward
const CONE := 0.35          # how much "in front" (dot of facing and direction)
const JUMP_FAR := 3.0        # metres a jump carries him the way the stick points
const JUMP_AIR := [0.22, 0.8] # the part of the jump move with both feet off the sand
const GUARD_KEEP := 0.15    # share of the damage that gets through a guard
## an arrow hurts by where it lands; a heavy shot is this much stronger
const ARROW := {"head": 34.0, "chest": 14.0, "legs": 9.0}
const HEAVY_SHOT := 1.7
const FALLBACK := {"run": "walk", "heavy": "strike", "guard": "idle", "jump": "idle", "victory": "idle", "skill1": "heavy",
	"walk_back": "walk", "walk_l": "walk", "walk_r": "walk"}
## Metres a second his feet cover in the steps back and aside, when nothing measured them
## (Steps3D leaves the holder's meta "step_pace").
const STEP_PACE := {"walk_back": 1.71, "walk_l": 1.64, "walk_r": 1.64}

var id := ""
var crowned := false
var holder: Node3D
var anim: AnimationPlayer
var foe: Fighter3D
var hp := MAX_HP
var max_hp := MAX_HP    # a map stage makes its foe tougher (battle3d.foe_hp_k)
var power := 1.0         # ...and his blows harder
var label := ""          # the name on the health bar, when it is not the model's own
var energy := 0.0
var ult_key := ""          # the ultimate that comes next, "" if he has none (battle3d._ult_pick)
var ult_past: Array = []
var ult_used := false
var rage := 0.0            # fills in the fight; full = his ultimate
var rage_k := 1.0              # how fast it fills (the Trojan Horse mode: 10% slower)
var cur := ""
var styles := {}           # move -> another kind of it, by its name on his player (TrojanKinds); empty = his own
var busy := 0.0            # seconds left of a one-shot move
var state := "free"        # free / attack / hurt / dead
var move_now := ""         # the attack being played ("strike" / "heavy")
var guard := false
var blunt_k := -1          # is his weapon blunt? -1 = not looked at yet
var alt := true            # the next "strike" is the first one
var drag := 1.0            # a dart in him: he walks at this part of his speed (Disc3D, set every frame)
var lone := 0.0            # a thrower's second disc is gone: seconds until he has a new one (Disc3D)
var opened := 0            # blows that got past his guard this round
var cheer := false         # he won: the win pose stays
var steady := 0.0         # after a stagger: seconds in which blows hurt but do not stagger again
var ev_slot := ""
var ev_p := 0.0
## The commander's passives (scripts/passives.gd), {kind: value}: they work by
## themselves in every blow given and taken. 1 energy gem of the 2D duel = EN_GEM here.
const EN_GEM := 14.0
const CRIT_K := 1.5
var pas := {}
var hits_n := 0            # blows landed this round (every third one, the first one)
var taken_n := 0           # blows taken this round
var last_crit := false     # the last blow he gave was a critical one (for the word over it)
var on_blow := Callable()  # (attacker, victim, damage, blocked, zone)
var on_shoot := Callable() # (shooter, heavy): the arrow leaves the bow now
var on_swing := Callable() # (attacker, move): the blade cuts the air now, hit or miss
var on_skill := Callable() # (attacker, spec): an equipped move goes off now (battle3d._on_skill)
var spec := {}             # the equipped move being played, {} for a plain blow
var spec_done := false
var atk_n := 0              # attacks begun so far (team rooms tell the other phones each one)
var atk_name := ""
var style := "melee"
var jump_dir := Vector3.ZERO   # the leap he is in: where it carries him
var jump_kind := "front"       # the leap he is in: front / side / back against his opponent
var hop_y := 0.0              # a code-made jump: how high it has him now
var jump_all := 0.0            # ...and how long its move is
var on_dodge := Callable()     # (who): a blow passed under his jump
var aegis := 0.0               # seconds the giant shield still stands before her (Aegis3D)
var slow := 1.0                # how fast time runs for him (Sejong's sundial): see pace()
var fury := 1.0                # his blows are this much harder for a while (Tariq's ring of ships)
var ice := false               # he stands on Gang Gam-chan's ice: every step carries him on...
var was_down := false
var skate := Vector3.ZERO      # ...this fast (metres a second)
var gaze: Gaze3D = null        # his face follows his opponent
var rime: Rime3D = null        # the frost on him (Gang Gam-chan's ice)
var slip: Slip3D = null        # and his body fights for balance on the ice
var soft := 0.0                # just up from the ground: he comes back into his stance softly
var fort := false              # ...or the castle round him (Fort3D): it stops everything, from every side
var on_aegis := Callable()     # (attacker, victim): a blow met it

func _init(char_id: String, into: Node3D, at: Vector3, face: float) -> void:
	id = char_id
	holder = Char3D.build(char_id)
	holder.position = at
	holder.rotation.y = face
	into.add_child(holder)
	anim = holder.get_meta("anim") if holder.has_meta("anim") else null
	style = String(holder.get_meta("def", {}).get("style", "melee"))
	gaze = Gaze3D.add(holder)
	slip = Slip3D.add(self)
	tumble = Tumble3D.add(holder)
	play("idle")
	Polish3D.shade(holder)

func name() -> String:
	if label != "":
		return label
	return String(holder.get_meta("def", {}).get("name", id))

## The animation a move really uses: its own, or a stand-in until the Studio has one.
func slot(nm: String) -> String:
	if anim == null:
		return ""
	if styles.has(nm) and anim.has_animation(styles[nm]):
		return styles[nm]
	# a stand-in may itself need one (a skill without its own move: heavy, then strike)
	for i in 3:
		if anim.has_animation(nm):
			return nm
		nm = String(FALLBACK.get(nm, ""))
		if nm == "":
			break
	return ""

## His sounds come from where he stands, in a mode that listens to places (Sfx.field).
func _sound(nm: String) -> void:
	Sfx.here = holder.global_position if holder.is_inside_tree() else Vector3.INF
	Sfx.play(nm)
	Sfx.here = Vector3.INF

func _own(key: String) -> bool:
	Sfx.here = holder.global_position if holder.is_inside_tree() else Vector3.INF
	var ok := Sfx.own(id, key)
	Sfx.here = Vector3.INF
	return ok

func play(nm: String, speed := 1.0, blend := 0.18) -> void:
	var s := slot(nm)
	if s == "":
		return
	if cur == nm:
		anim.speed_scale = speed * slow * Char3D.speed_of(holder, s)
		return
	cur = nm
	anim.speed_scale = speed * slow * Char3D.speed_of(holder, s)
	anim.play(s, maxf(blend, 0.4) if soft > 0.0 else blend)

var riding := false # in the saddle (RedHare3D): nobody blocks his way
var hold := false   # online opponent: his life comes from his own phone

## He falls now, whatever his life says (online: the server gave the round away).
func fall() -> void:
	if not alive():
		return
	hp = 0.0
	state = "dead"
	guard = false
	busy = 0.0
	cur = ""
	play("death", 1.0, 0.1)
	if not _own("death"):
		_sound("death")

func alive() -> bool:
	return state != "dead"

## Does the giant shield stop what comes from `from`? It covers the front only, and swings
## aside while she strikes.
func aegis_stops(from: Fighter3D) -> bool:
	if fort or (from != null and from.fort):
		return true      # nobody strikes through a wall, he neither
	if aegis <= 0.0 or from == null or state == "attack" or downed():
		return false
	var to := from.holder.position - holder.position
	to.y = 0
	return to.normalized().dot(forward()) > 0.2

func can_act() -> bool:
	return state == "free" and busy <= 0.0

func forward() -> Vector3:
	return holder.global_basis.z.normalized()

func reset(at: Vector3, face: float) -> void:
	crowned = false
	dodge_t = 0.0
	hp = max_hp
	down_t = 0.0
	energy = 0.0
	rage = 0.0
	state = "free"
	busy = 0.0
	guard = false
	steady = 0.0
	lone = 0.0
	drag = 1.0
	aegis = 0.0
	fort = false
	slow = 1.0
	fury = 1.0
	ice = false
	was_down = false
	skate = Vector3.ZERO
	if tumble != null:
		tumble.at = -1.0
		tumble.roll = -1.0
	cheer = false
	cur = ""
	holder.position = at
	holder.rotation.y = face
	play("idle", 1.0, 0.0)

## Start an attack ("strike" or "heavy"). False if he cannot right now.
func attack(nm: String, sp := {}) -> bool:
	var s := slot(nm)
	if not can_act() or s == "":
		return false
	if nm.begins_with("skill"):
		if sp.is_empty() and lone > 0.0:
			return false     # his second disc is in the enemy, or broken
		var cost := float(sp.get("cost", SKILL_COST))
		if energy < cost:
			return false
		energy -= cost
		if sp.is_empty() and Disc3D.two(self):
			steady = maxf(steady, 0.85)     # a blow hurts him but does not stop the throw
	spec = sp
	spec_done = false
	atk_n += 1
	atk_name = nm
	# a second normal attack takes turns with the first; with three or more they come in no
	# fixed order, never the same twice running (Yahya, Jan 2: "random" spear blows)
	if nm == "strike" and lone <= 0.0 and anim.has_animation("strike3"):
		nm = _any_strike()
		s = nm
	elif nm == "strike":
		alt = not alt
		if alt and lone <= 0.0 and anim.has_animation("strike2"):
			nm = "strike2"
			s = slot("strike2")
	guard = false
	state = "attack"
	move_now = nm
	busy = anim.get_animation(s).length / maxf(0.1, Char3D.speed_of(holder, s))
	cur = ""
	ev_slot = ""
	play(nm)
	if not _own("heavy" if nm == "heavy" else "swing"):
		_sound(("swing_sword" if Disc3D.throws(self) else "bow") if style == "bow" else ("swing_mace" if blunt() else "swing_axe" if axe() else ("swing_sword" if nm.begins_with("strike") else "swing_heavy")))
	return true

const STRIKES := ["strike", "strike2", "strike3", "strike4", "strike5"]
var strike_bag: Array[String] = []      # the blows still to come before they are mixed again
var last_strike := ""

func _any_strike() -> String:
	if strike_bag.is_empty():
		for k: String in STRIKES:
			if anim.has_animation(k):
				strike_bag.append(k)
		strike_bag.shuffle()
		if strike_bag.back() == last_strike:
			strike_bag.reverse()
	last_strike = strike_bag.pop_back()
	return last_strike

## The other phone says which of his normal blows came up, so both show the same one.
func next_strike(k: String) -> void:
	if k in STRIKES and anim != null and anim.has_animation(k) and anim.has_animation("strike3"):
		strike_bag.append(k)

## How far apart two fighters stand: BODY, or BODY_BLOW while one of them swings at the
## other. A bigger one (char.json / BUILTIN "swing_more", "front_more", metres) needs more
## room, or his weapon goes right through the other's body (Yahya, Dec 30).
static func gap(a: Fighter3D, b: Fighter3D) -> float:
	var big := maxf(a._more("swing_more") + b._more("front_more"), b._more("swing_more") + a._more("front_more"))
	var by: Fighter3D = null
	if a.state == "attack" and a.style != "bow":
		by = a
	elif b.state == "attack" and b.style != "bow":
		by = b
	if big <= 0.0:
		return BODY_BLOW if (a.state == "attack" or b.state == "attack") and a.style != "bow" and b.style != "bow" else BODY
	if by == null:
		return stand(a, b)
	var hk := by.hook()
	if not hk.is_empty() and not (b if by == a else a).rooted:
		return float(hk["dist"]) if by.hook_t < float(hk["pull"][0]) else BODY - 0.3
	var who := b if by == a else a
	# the raised shield stands further out than the chest
	return BODY_BLOW + by._more("swing_more") + who._more("front_more") + (0.35 if who.guard else 0.0)

## The same while nobody swings: this near, a swordsman begins his blow.
static func stand(a: Fighter3D, b: Fighter3D) -> float:
	return BODY + 0.9 * maxf(a._more("swing_more") + b._more("front_more"), b._more("swing_more") + a._more("front_more"))

## The pull of a hooked weapon (def "hook"), while he makes it with his heavy blow: the blade
## goes behind the enemy's neck past any raised guard, and he drags him along (Yahya, Dec 31).
##   dist: how far the enemy stands when the blade closes; pull: [from, to] seconds of the clip
##   far: metres the enemy comes; back: [from, to, metres] he himself steps back (the clip
##   leaves that out); near: from this far he still springs forward to reach him
## Empty = he is not pulling.
var hook_t := 0.0                # where in the clip he is
var hooked: Fighter3D = null     # who hangs on the blade
var rooted := false              # too big to be dragged (a boss)
var broke := false               # the last blow tore his raised guard open
const HOOK_OPEN := 1.0           # seconds he stands open after the pull
const HOOK_GUARD := 0.5          # the share of the blow that still counts through a guard

func hook() -> Dictionary:
	if state != "attack" or move_now != "heavy" or not spec.is_empty():
		return {}
	return (holder.get_meta("def", {}) as Dictionary).get("hook", {})

func _hook_tick(dt: float) -> void:
	var h := hook()
	if h.is_empty():
		hooked = null
		hook_t = 0.0
		return
	if anim == null or anim.current_animation != slot("heavy"):
		return
	var was := hook_t
	hook_t = anim.current_animation_position
	var ez := func(at: float, a: float, b: float) -> float: return smoothstep(a, b, at)
	var fwd := forward()
	if hook_t < float(h["pull"][0]):
		# he springs to the right distance while the blade swings round
		if foe != null and foe.alive() and not hold and hooked == null:
			var to := foe.holder.position - holder.position
			to.y = 0
			if to.length() < float(h["near"]) and to.length() > 0.1:
				face_to(foe.holder.position, dt, 14.0)
				var off := to.length() - float(h["dist"])
				holder.position += to.normalized() * clampf(off, -4.0 * dt, 6.5 * dt)
	if hooked != null:
		if not hooked.alive() or hooked.rooted or hooked.fort or hooked.airborne():
			hooked = null
		elif not hooked.hold:
			hooked.holder.position -= fwd * float(h["far"]) * (ez.call(hook_t, h["pull"][0], h["pull"][1]) - ez.call(was, h["pull"][0], h["pull"][1]))
	if not hold:
		holder.position -= fwd * float(h["back"][2]) * (ez.call(hook_t, h["back"][0], h["back"][1]) - ez.call(was, h["back"][0], h["back"][1]))

## Is somebody being dragged on his blade right now?
func dragging() -> bool:
	if hooked == null:
		return false
	var h := hook()
	return not h.is_empty() and hook_t > float(h["pull"][0]) and hook_t < float(h["pull"][1])

func _more(k: String) -> float:
	return float((holder.get_meta("def", {}) as Dictionary).get(k, 0.0))

## A mace, hammer or club in his hand (read off the weapon's file name, or char.json
## "weapon"): his blows thud where a blade rings.
func blunt() -> bool:
	return _weapon_sort() == 1

## An axe: a blade's cut with a mace's weight behind it.
func axe() -> bool:
	return _weapon_sort() == 2

func _weapon_sort() -> int:
	if blunt_k < 0:
		var d: Dictionary = holder.get_meta("def", {})
		var at = d.get("attach", {})
		var w = at.get("weapon", {}) if at is Dictionary else {}
		var nm := (String(d.get("weapon", "")) + " " + (String(w.get("file", "")).get_file() if w is Dictionary else "")).to_lower()
		blunt_k = 0
		if style != "bow":
			blunt_k = 1 if nm.contains("mace") or nm.contains("hammer") or nm.contains("club") else (2 if nm.contains("axe") else 0)
	return blunt_k

## His ultimate is near: the weapon takes light in his own colour, faint at three quarters of
## the rage, bright and beating when it is about to go off (Yahya, Dec 30).
const GLOW_FROM := 0.7
static var _glow_code: Shader = null
var glow_mat: ShaderMaterial = null
var glow_k := 0.0

func weapon_glow(dt: float) -> void:
	var to := clampf((rage / MAX_RAGE - GLOW_FROM) / (1.0 - GLOW_FROM), 0.0, 1.0) if alive() else 0.0
	if to > 0.0:
		to = 0.25 + 0.75 * to
	if state == "cast":
		to = 1.0
	if to == 0.0 and glow_k == 0.0:
		return
	glow_k = move_toward(glow_k, to, dt * 1.8)
	if glow_mat == null:
		if not holder.has_meta("attach_weapon"):
			return
		if _glow_code == null:
			_glow_code = Shader.new()
			_glow_code.code = "shader_type spatial;\nrender_mode unshaded, blend_add, shadows_disabled;\nuniform vec3 col : source_color = vec3(1.0, 0.7, 0.3);\nuniform float k = 0.0;\nvarying vec3 at;\nvoid vertex() { at = VERTEX; VERTEX += NORMAL * 0.004; }\nvoid fragment() {\n\tfloat rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);\n\tfloat run = 0.5 + 0.5 * sin((at.x + at.y + at.z) * 7.0 - TIME * 6.0);\n\tALBEDO = col * k * (0.16 + 1.5 * rim + 0.4 * run * run);\n}\n"
		glow_mat = ShaderMaterial.new()
		glow_mat.shader = _glow_code
		var pal: Array = holder.get_meta("fx_pal", [])
		var c: Color = holder.get_meta("trail_color", pal[0] if pal.size() > 0 else Color(1.0, 0.72, 0.35))
		glow_mat.set_shader_parameter("col", c)
		for hand in ["strike", "strike2"]:   # both swords of a fighter with two
			for mi: MeshInstance3D in Char3D.striker(holder, hand).find_children("*", "MeshInstance3D", true, false):
				mi.material_overlay = glow_mat
	var beat := 1.0 + (0.3 * sin(Time.get_ticks_msec() * 0.011) if glow_k > 0.8 else 0.0)
	glow_mat.set_shader_parameter("k", glow_k * glow_k * beat)

## Jump (only with a jump move of his own): blows on the ground pass under him
## while his feet are off the sand. dir = flat direction to leap in, or zero.
func jump(dir: Vector3, face := Vector3.ZERO) -> bool:
	if not can_act() or cheer or anim == null or not can_jump():
		return false
	var own := anim.has_animation("jump")
	guard = false
	state = "jump"
	jump_all = anim.get_animation("jump").length / maxf(0.1, Char3D.speed_of(holder, "jump")) if own else Flip3D.Hop.LEN
	busy = jump_all
	jump_dir = dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	# face = where he keeps looking in a side or back jump; without it he turns into the leap
	if face.length() > 0.2:
		holder.rotation.y = atan2(face.x, face.z)
	elif jump_dir != Vector3.ZERO:
		holder.rotation.y = atan2(jump_dir.x, jump_dir.z)
	cur = ""
	ev_slot = ""
	if own:
		play("jump", 1.0, 0.08)
	else:
		# no jump clip of his own: the jump is made in code over his standing pose
		play("idle", 1.0, 0.08)
		Flip3D.hop(self)
	_sound("dodge")
	return true

## A jump clip of his own, or a skeleton the code-made jump can bend.
func can_jump() -> bool:
	if anim == null:
		return false
	return anim.has_animation("jump") or holder.get_meta("skel", null) is Skeleton3D

func airborne() -> bool:
	if state != "jump" or jump_all <= 0.0:
		return false
	var p := 1.0 - busy / jump_all
	return p >= JUMP_AIR[0] and p <= JUMP_AIR[1]

## Has he steps of his own for going back and aside?
func side_steps() -> bool:
	return anim != null and anim.has_animation("walk_back") and anim.has_animation("walk_l") and anim.has_animation("walk_r")

## The walk that fits the way he goes and the way he faces.
func step_of(dir: Vector3) -> String:
	if not side_steps():
		return "walk"
	var f := forward()
	var d := f.dot(dir.normalized())
	# the walk he is in holds on a little, so the feet do not flicker between two
	if d > (0.4 if cur == "walk" else 0.6):
		return "walk"
	if d < (-0.5 if cur == "walk_back" else -0.7):
		return "walk_back"
	return "walk_l" if Vector3.UP.cross(f).dot(dir) > 0.0 else "walk_r"

## Walk this frame (dir = flat direction, length 0..1). Guarding slows him down.
## look = the way he keeps facing while he goes back or aside (zero = he turns to where he goes).
const WALK_PACE := 1.52   # metres a second the shared walking clip covers at speed 1 (measured on the foot)
func walk(dir: Vector3, dt: float, speed: float, turn := true, run := false, look := Vector3.ZERO) -> void:
	if not can_act() or cheer:
		return
	if dir.length() < 0.05:
		play("guard" if guard else "idle")
		return
	var k := 0.45 if guard else 1.0
	if ice:
		skate = skate.move_toward(dir * speed * k, 3.6 * dt)     # tick() moves him
	else:
		holder.position += dir * speed * k * slow * drag * dt
	if turn:
		var to := look if look != Vector3.ZERO else dir
		holder.rotation.y = lerp_angle(holder.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 10.0))
	# behind a real guard pose he shuffles with the shield up; without one he just walks slowly
	if guard and anim != null and anim.has_animation("guard"):
		play("guard")
	elif run and not guard:
		# his own run if the Studio has one, otherwise the walk played faster
		var pace := float(styles.get("run_pace", 0.0))
		play("run", clampf(speed * k * slow * drag / pace, 0.75, 1.7) if pace > 0.0 else 1.0 if anim != null and anim.has_animation("run") else 1.7)
	else:
		var st := step_of(dir)
		if st != "walk":
			play(st, clampf(dir.length() * speed * k / float((holder.get_meta("step_pace", STEP_PACE) as Dictionary)[st]), 0.5, 1.8) * (1.5 if ice else 1.0))
			return
		# on the ice his feet run in vain
		# His legs go as fast as his body really moves, so the planted foot holds on the
		# ground instead of sliding (the walking clip covers WALK_PACE at its own speed).
		var legs := clampf(dir.length() * speed * k * slow * drag / float(styles.get("walk_pace", holder.get_meta("walk_pace", WALK_PACE))), 0.5, 2.4)
		play("walk", legs * ((1.7 + (slip.fear if slip != null else 0.0)) if ice else 1.0))

func face_to(p: Vector3, dt: float, rate := 8.0) -> void:
	var d := p - holder.position
	if d.length() > 0.05:
		holder.rotation.y = lerp_angle(holder.rotation.y, atan2(d.x, d.z), minf(1.0, dt * rate))

## Time runs at `k` for him: his steps, his moves and what he waits for.
func pace(k: float) -> void:
	if anim != null and slow > 0.0:
		anim.speed_scale *= k / slow
	slow = k

func tick(dt: float) -> void:
	if gaze != null:
		gaze.want = alive() and not cheer and (not downed() or down_t < rise_t()) and foe != null and foe.alive()
		if gaze.want:
			gaze.at = foe.gaze.face() if foe.gaze != null else foe.chest() + Vector3(0, 0.4, 0)
	dt *= slow
	_hook_tick(dt)
	if ice or skate != Vector3.ZERO:
		skate = skate.move_toward(Vector3.ZERO, (1.3 if ice else 12.0) * dt)
		if not airborne() and alive():
			holder.position += skate * dt
	_events()
	# a clip with a "hold" point (the guard) stops there until another move starts
	var hs := slot(cur)
	if hs != "" and anim.current_animation == hs and anim.is_playing():
		var hold := Char3D.hold_of(holder, hs)
		if hold >= 0.0 and anim.current_animation_position >= hold * anim.get_animation(hs).length:
			anim.pause()
	steady = maxf(0.0, steady - dt)
	dodge_t = maxf(0.0, dodge_t - dt)
	_down_tick(dt)
	if airborne():
		holder.position += jump_dir * JUMP_FAR / ((JUMP_AIR[1] - JUMP_AIR[0]) * jump_all) * dt
	elif state == "jump" and jump_all > 0.0 and jump_dir != Vector3.ZERO:
		# back on the sand: he slides on a little, slowing down
		var jp := 1.0 - busy / jump_all
		if jp > JUMP_AIR[1]:
			var slow := 1.0 - (jp - JUMP_AIR[1]) / (1.0 - JUMP_AIR[1])
			holder.position += jump_dir * JUMP_FAR / ((JUMP_AIR[1] - JUMP_AIR[0]) * jump_all) * 1.5 * slow * slow * dt
	soft = maxf(0.0, soft - dt)
	if busy > 0.0:
		busy -= dt
		if busy <= 0.0 and state != "dead":
			soft = 0.3 if down_t > 0.0 or was_down else 0.0
			was_down = false
			state = "free"
			cur = ""
			play("idle")

func _events() -> void:
	var s := slot(cur)
	if anim == null or s == "" or anim.current_animation != s:
		ev_slot = ""
		return
	var p := anim.current_animation_position / maxf(0.01, anim.get_animation(s).length)
	if ev_slot != cur:
		ev_slot = cur
		ev_p = -0.0001
	for e in Char3D.events_in(holder, s, ev_p, p):
		match String(e.get("kind", "")):
			"sound":
				_sound(String(e.get("name", "")))
			"step":
				_sound(String(e.get("name", "step")) if String(e.get("name", "")) != "" else "step")
			"hit":
				if state == "attack" and not spec.is_empty():
					# an equipped move: the battle plays its effect and deals its hits
					if not spec_done:
						spec_done = true
						if on_skill.is_valid():
							on_skill.call(self, spec)
				elif state == "attack":
					if style == "bow":
						if on_shoot.is_valid():
							on_shoot.call(self, move_now == "heavy")
					else:
						if on_swing.is_valid():
							on_swing.call(self, move_now)
						_land()
	ev_p = p

## The blow lands now: it hurts the other fighter if he is close and in front.
func _land() -> void:
	if foe == null or not foe.alive():
		return
	var to := foe.holder.position - holder.position
	to.y = 0
	# chest to chest the blow cannot miss; further out he has to be in front
	if to.length() > maxf(REACH, gap(self, foe) + 0.3) or (to.length() > CLOSE and to.normalized().dot(forward()) < CONE):
		return
	if foe.airborne():
		if foe.on_dodge.is_valid():
			foe.on_dodge.call(foe)
		return
	var n := hits_n
	foe.take(float(DMG.get(move_now, 10.0)), self)
	var h := hook()
	if not h.is_empty() and hits_n > n and foe.alive() and not foe.rooted and not foe.fort:
		hooked = foe
		foe.stun(float(h["pull"][1]) - hook_t + HOOK_OPEN)

## Poison: it takes life without a blow, he keeps his feet.
func sap(dmg: float, from: Fighter3D) -> void:
	if not alive() or state == "cast" or fort:
		return
	dmg *= from.power * from.fury if from != null else 1.0
	if hp - dmg <= 0.0 and not hold:
		take(dmg + 1.0, from)     # it ends him: he falls as from any other blow
		return
	hp = maxf(1.0, hp - dmg)

func take(dmg: float, from: Fighter3D, zone := "") -> void:
	if dodge_t > 0.0:
		return   # he rolls under it (Trojan Horse)
	if from != null:
		dmg *= from.power * from.fury
	if not alive() or state == "cast" or downed():
		return   # nothing touches him while his ultimate rises, or while he lies on the ground
	if aegis_stops(from):
		from.last_crit = false
		if on_aegis.is_valid():
			on_aegis.call(from, self)
		return
	var to := from.holder.position - holder.position
	to.y = 0
	var blocked := guard and can_act() and to.normalized().dot(forward()) > 0.3
	# a hook goes round the shield: the guard is torn open and only softens the blow
	broke = blocked and not from.hook().is_empty() and not rooted
	if broke:
		blocked = false
		guard = false
	# his passive may let the blow slip past altogether
	if not blocked and pas.has("dodge") and randf() * 100.0 < float(pas["dodge"]):
		if on_dodge.is_valid():
			on_dodge.call(self)
		return
	from.last_crit = false
	dmg *= from._pas_give(self, blocked)
	if broke:
		dmg *= HOOK_GUARD
	if blocked:
		dmg *= GUARD_KEEP
	dmg *= _pas_take()
	from.hits_n += 1
	taken_n += 1
	# online: the other phone owns this fighter's life; here a blow never fells him
	hp = maxf(1.0 if hold else 0.0, hp - dmg)
	energy = minf(MAX_ENERGY, energy + (GAIN_BLOCK if blocked else GAIN_HURT))
	rage = minf(MAX_RAGE, rage + (RAGE_BLOCK if blocked else RAGE_HURT) * rage_k)
	if not blocked:
		opened += 1
		from.energy = minf(MAX_ENERGY, from.energy + GAIN_HIT)
		from.rage = minf(MAX_RAGE, from.rage + RAGE_HIT * from.rage_k)
		var fp: Dictionary = from.pas
		if fp.has("leech") and from.alive():
			from.hp = minf(from.max_hp, from.hp + dmg * float(fp["leech"]) / 100.0)
		if fp.has("drain") and randf() * 100.0 < float(fp["drain"]):
			energy = maxf(0.0, energy - EN_GEM)
		if fp.has("en_hit") and randf() * 100.0 < float(fp["en_hit"]):
			from.energy = minf(MAX_ENERGY, from.energy + EN_GEM)
		if pas.has("thorns") and from.alive():
			from.hp = maxf(1.0, from.hp - dmg * float(pas["thorns"]) / 100.0)
	if on_blow.is_valid():
		on_blow.call(from, self, dmg, blocked, zone)
	if hp <= 0.0:
		state = "dead"
		guard = false
		busy = 0.0
		cur = ""
		play("death", 1.0, 0.1)
		if not _own("death"):
			_sound("death")
		return
	if blocked:
		if not _own("block"):
			_sound("block_mace" if from.blunt() else "block_axe" if from.axe() else "block")
		return
	# (the sound of the blow itself comes from the battle, which knows what struck him)
	# no stun-lock: right after a stagger he keeps his feet and can answer
	if steady > 0.0:
		return
	steady = 1.6
	var s := slot("hit")
	state = "hurt"
	busy = minf(0.55, anim.get_animation(s).length) if s != "" else 0.3
	cur = ""
	play("hit", 1.0, 0.06)

## How much harder his blow lands through his attack passives.
func _pas_give(victim: Fighter3D, blocked: bool) -> float:
	if pas.is_empty():
		return 1.0
	var k := 1.0
	if pas.has("low_hp_dmg") and hp < max_hp * 0.5:
		k += float(pas["low_hp_dmg"]) / 100.0
	if pas.has("first_hit") and hits_n == 0:
		k += float(pas["first_hit"]) / 100.0
	if pas.has("execute") and victim.hp < victim.max_hp * 0.3:
		k += float(pas["execute"]) / 100.0
	if pas.has("every3") and hits_n % 3 == 2:
		k += float(pas["every3"]) / 100.0
	if pas.has("vs_guard") and blocked:
		k += float(pas["vs_guard"]) / 100.0
	if pas.has("crit") and not blocked and randf() * 100.0 < float(pas["crit"]):
		k *= CRIT_K
		last_crit = true
	return k

## How much of a blow gets through his defense passives.
func _pas_take() -> float:
	if pas.is_empty():
		return 1.0
	var k := 1.0
	if pas.has("first_taken") and taken_n == 0:
		k *= 1.0 - float(pas["first_taken"]) / 100.0
	if pas.has("low_hp_dr") and hp < max_hp * 0.5:
		k *= 1.0 - float(pas["low_hp_dr"]) / 100.0
	if pas.has("dr"):
		k *= 1.0 - float(pas["dr"]) / 100.0
	return k

## Where an arrow leaves him: chest height, a little in front. A body whose bow is held
## elsewhere says so: "muzzle": [to his left, up, ahead] in metres.
func muzzle() -> Vector3:
	var at = holder.get_meta("def", {}).get("muzzle")
	if at is Array:
		return holder.global_position + holder.global_basis.orthonormalized() * Char3D._v3(at)
	var h := float(holder.get_meta("def", {}).get("height", 2.2))
	return holder.global_position + Vector3(0, h * 0.68, 0) + forward() * 0.6

func chest() -> Vector3:
	var h := float(holder.get_meta("def", {}).get("height", 2.2))
	return holder.global_position + Vector3(0, h * 0.62, 0)

## The duel is won: his win pose, once, and he stays in it.
func win() -> void:
	if anim == null or not anim.has_animation("victory") or state == "dead":
		return
	cheer = true
	guard = false
	cur = ""
	play("victory")
	if not crowned:      # his own victory shout, once a fight
		crowned = true
		(Engine.get_main_loop() as SceneTree).create_timer(0.7).timeout.connect(func(): _own("win"))

## His ultimate rises: he stands in his casting pose for sec seconds, untouchable.
func cast(sec: float) -> void:
	if not alive():
		return
	guard = false
	state = "cast"
	busy = sec
	spec = {}
	cur = ""
	play("victory", 1.0, 0.1)

const DOWN_FALL := 0.5
const ROLL_T := 0.5             # the quick way up
const ROLL_FAR := 1.5           # ...and how far back it takes him
const ROLL_FROM := 0.8          # it can be asked for from here (his back is on the ground)...
const ROLL_TO := 1.2           # ...to here in Tumble3D.at, once in a fall
var rolled := false              # the quick way up is behind him, the last step is left
var roll_try := false           # he has asked already
var tumble: Tumble3D           # his fall and how he gets up
var dodge_t := 0.0              # seconds left of a dodge roll in which nothing finds him
var down_t := 0.0               # seconds left on the ground, getting up included

## Thrown on his back: he falls, lies there, and gets up again (`sec` in all). Nothing
## strikes him meanwhile.
func knock(sec: float, spin := 0.0) -> void:
	if dodge_t > 0.0:
		return
	if not alive() or tumble == null:
		stun(sec)
		return
	guard = false
	state = "hurt"
	roll_try = false
	rolled = false
	tumble.roll = -1.0
	busy = maxf(sec, DOWN_FALL + rise_t())
	down_t = busy
	was_down = true
	steady = busy + 0.8
	cur = ""
	play("idle", 1.0, 0.12)
	if tumble.at < 0.0:
		tumble.spin = spin
	# struck while he is down: from where he is back to the ground, not from standing
	tumble.at = maxf(0.0, tumble.at)

## How long he takes to get up: a heavy one is slow, a shooter quick.
func rise_t() -> float:
	return float(Tumble3D.RISE_T[tumble.build]) if tumble != null else 1.15

## May he still ask for the quick way up?
func can_roll() -> bool:
	return downed() and tumble != null and not roll_try and tumble.roll < 0.0 \
		and tumble.at >= ROLL_FROM and tumble.at <= ROLL_TO

## JUMP while he is down: at the right moment he rolls back onto his feet. One try in a fall.
func roll_up(sure := false) -> bool:
	if not downed() or tumble == null or tumble.roll >= 0.0:
		return false
	var ok := sure or can_roll()
	roll_try = true
	if not ok:
		return false
	tumble.roll = 0.0
	skate = Vector3.ZERO
	return true

func downed() -> bool:
	return down_t > 0.0 and state == "hurt"

func _down_tick(dt: float) -> void:
	if down_t <= 0.0:
		return
	down_t = maxf(0.0, down_t - dt)
	if state != "hurt":
		down_t = 0.0    # something else took him over (a round's end, a message online)
	if tumble == null:
		return
	if down_t <= 0.0:
		tumble.at = -1.0
		tumble.roll = -1.0
	elif tumble.roll >= 0.0:
		var was := tumble.roll
		tumble.roll = minf(1.0, was + dt / ROLL_T)
		holder.position -= forward() * ROLL_FAR * (smoothstep(0.0, 1.0, tumble.roll) - smoothstep(0.0, 1.0, was))
		down_t = 1.0
		busy = 1.0 + dt     # tick() takes this frame off again
		if tumble.roll >= 1.0:
			# on his feet: the last bit of the usual way up
			tumble.roll = -1.0
			tumble.at = 1.86
			down_t = 0.16
			busy = 0.16
			rolled = true
	elif rolled:
		tumble.at = 2.0 - down_t / 0.16 * 0.14
	elif down_t <= rise_t():
		tumble.at = 2.0 - down_t / rise_t()
	else:
		tumble.at = move_toward(tumble.at, 1.0, dt / DOWN_FALL)

## Held in place for a moment (a move that stuns).
func stun(sec: float) -> void:
	if not alive() or sec <= 0.0:
		return
	guard = false
	state = "hurt"
	busy = sec
	cur = ""
	play("hit", 1.0, 0.06)
