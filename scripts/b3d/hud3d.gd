extends Control
## Touch controls of the 3D battle test: a fixed stick on the left, camera drag on the
## rest of the screen, ATTACK / HEAVY / GUARD (hold), health bars, the result and EXIT. Multi-touch; the mouse works on a PC.

var host
var stick_c := Vector2.ZERO
var knob := Vector2.ZERO
var font: Font
var art := {}           # name -> Texture2D
var touched := false   # a real finger was seen: ignore every mouse event from then on

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = load("res://assets/fonts/cinzel_bold.tres")
	# Yahya's Gemini art (Dec 20); anything not drawn yet falls back to plain shapes
	for nm in ["attack", "heavy", "guard", "skill", "shoot", "power", "exit", "again", "stick_base", "stick_knob", "crosshair", "hp_frame", "hp_fill", "hp_fill_mid", "hp_fill_low", "name_plate", "energy_frame", "energy_fill", "run_lock", "run_lock_on"]:
		var path := "res://assets/art/b3d/%s.png" % nm
		if ResourceLoader.exists(path):
			art[nm] = load(path)
	# his own weapon on the attack button (tools/attack_button.py, from Yahya's weapon picture)
	for id in Char3D.BUILTIN:
		var wp := "res://assets/art/b3d/attack_%s.png" % id
		if ResourceLoader.exists(wp):
			art["attack_" + String(id)] = load(wp)
	# the online Arena's own pieces (Gemini art, Dec 24): SAY button, speech bubble,
	# the four faces in one row, the round clock's frame
	for nm in ["say_btn", "bubble", "emotes", "clock"]:
		var ap := "res://assets/art/b3d/%s.png" % nm
		if ResourceLoader.exists(ap):
			art[nm] = load(ap)
	# damage numbers and their words (Yahya's Gemini art, Dec 22)
	for nm in ["digits", "block", "critical", "headshot", "heavy", "miss"]:
		var pp := "res://assets/art/b3d/pop_%s.png" % nm
		if ResourceLoader.exists(pp):
			art["pop_" + nm] = load(pp)
	# the round's words (Gemini art, when it arrives): assets/art/b3d/say_<name>.png
	for nm in SAY_ART.values():
		var sp := "res://assets/art/b3d/say_%s.png" % nm
		if ResourceLoader.exists(sp):
			art["say_" + nm] = load(sp)
	if ResourceLoader.exists("res://assets/art/moves/jump.png"):
		art["jump"] = load("res://assets/art/moves/jump.png")
	if ResourceLoader.exists("res://assets/art/buttons/pad_dash.png"):
		art["dash"] = load("res://assets/art/buttons/pad_dash.png")
	if ResourceLoader.exists("res://assets/art/buttons/pad_potion.png"):
		art["potion"] = load("res://assets/art/buttons/pad_potion.png")
	resized.connect(queue_redraw)

func _r() -> float:
	return host.R_STICK * size.y / 540.0

func _stick_pos() -> Vector2:
	return Vector2(size.y * 0.27, size.y * 0.72)

const ATTACK := 0
const EXIT := 1
const HEAVY := 2
const GUARD := 3
const AGAIN := 4
const SKILL := 5
const POTION := 6
const MOVE2 := 7     # the second equipped move (the first sits on SKILL)
const JUMP := 8      # only for a character with a jump move
const DASH := 9      # only with the Vanish talent learnt
const ULT := 10      # a commander's ultimate
var emote_open := false   # online: the row of short lines is showing

var say_id := -99         # the finger holding the sticker button
var say_pick := -1        # the sticker that finger is over

## Online: the sticker button, on the left under the player's own bars. Held, it
## opens a half circle of his four stickers below it; the finger slides onto one
## and lets go. The half circle sits in the clear patch between the bars above,
## the run lock on its left and the fighters: it covers no bar and no button.
func _emote_btn() -> Rect2:
	var s := size.y / 540.0
	return Rect2(238 * s, 106 * s, 46 * s, 46 * s)

const SAY_R := 98.0       # the half circle's radius (at 540 high)
const SAY_AT := 64.0      # how far from the button the stickers sit

func _emote_chip(i: int) -> Rect2:
	var s := size.y / 540.0
	var n: int = host.emote_n()
	var w := 50.0 * s
	# spread evenly over the lower half: 0 = right, 90 = straight down, 180 = left
	var ang := deg_to_rad(180.0 - (float(i) + 0.5) * 180.0 / maxf(1.0, n))
	var c := _emote_btn().get_center() + Vector2(cos(ang), sin(ang)) * SAY_AT * s
	return Rect2(c - Vector2.ONE * w * 0.5, Vector2.ONE * w)

## The top of a fighter's head (his head bone, plus the helmet), where his sticker stands.
func _head_top(f: Fighter3D) -> Vector3:
	var sk: Skeleton3D = f.holder.get_meta("skel", null)
	if sk != null:
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).ends_with("Head"):
				return sk.global_transform * sk.get_bone_global_pose(i).origin + Vector3(0, 0.34, 0)
	return f.chest() + Vector3(0, 0.75, 0)

var emoji_tx := {}

## One frame of a commander's animated sticker (time t since it began).
func _sticker(who: String, i: int, t: float, r: Rect2, a := 1.0) -> void:
	var k := "%s/%s" % [who, host.EMOJI[who][i]]
	if not emoji_tx.has(k):
		var ep := "res://assets/art/b3d/emoji/%s.png" % k
		emoji_tx[k] = load(ep) if ResourceLoader.exists(ep) else null
	var tx: Texture2D = emoji_tx[k]
	if tx == null:
		return
	var f: int = int(t * host.EMOJI_FPS) % host.EMOJI_N
	var cw: float = float(tx.get_width()) / host.EMOJI_COLS
	draw_texture_rect_region(tx, r, Rect2(cw * (f % host.EMOJI_COLS), cw * (f / host.EMOJI_COLS), cw, cw), Color(1, 1, 1, a))

## One of the four faces out of the row picture.
func _face(i: int, r: Rect2, a := 1.0) -> void:
	var tx: Texture2D = art["emotes"]
	var cw := tx.get_width() / 4.0
	draw_texture_rect_region(tx, r, Rect2(cw * i, 0, cw, tx.get_height()), Color(1, 1, 1, a))
var guard_id := -99
var aim_id := -99      # the finger holding SHOOT / POWER as an aim stick (archers only)
var aim_btn := ATTACK
var aim_vec := Vector2.ZERO
var aim_at := Vector2.ZERO   # where the finger went down: the stick's middle

func _reach() -> float:
	return 64.0 * size.y / 540.0
var crit := false      # the blow being shown was a critical one (a passive)
var pops: Array = []   # floating damage numbers: {"t", "txt", "foe", "col"}

func _btn(i: int) -> Rect2:
	var s := size.y / 540.0
	match i:
		ATTACK:
			return Rect2(size.x - 150 * s, size.y - 170 * s, 110 * s, 110 * s)
		HEAVY:
			return Rect2(size.x - 286 * s, size.y - 104 * s, 84 * s, 84 * s)
		SKILL:
			return Rect2(size.x - 128 * s, size.y - 296 * s, 84 * s, 84 * s)
		GUARD:
			return Rect2(size.x - 262 * s, size.y - 252 * s, 84 * s, 84 * s)
		MOVE2:
			return Rect2(size.x - 226 * s, size.y - 388 * s, 84 * s, 84 * s)
		JUMP:
			return Rect2(size.x - 372 * s, size.y - 204 * s, 76 * s, 76 * s)
		POTION:
			return Rect2(size.x - 376 * s, size.y - 92 * s, 66 * s, 66 * s)
		DASH:
			return Rect2(size.x - 352 * s, size.y - 330 * s, 76 * s, 76 * s)
		ULT:
			return Rect2(size.x - 100 * s, size.y - 414 * s, 90 * s, 90 * s)
		AGAIN:
			if art.has("again"):
				return Rect2(size.x * 0.5 - 110 * s, size.y * 0.56, 96 * s, 96 * s)
			return Rect2(size.x * 0.5 - 170 * s, size.y * 0.62, 150 * s, 50 * s)
	if host.over != "" and host.over_t > 1.6 and not host.linked:
		if art.has("again") and art.has("exit"):
			return Rect2(size.x * 0.5 + 14 * s, size.y * 0.56, 96 * s, 96 * s)
		return Rect2(size.x * 0.5 + 20 * s, size.y * 0.62, 150 * s, 50 * s)
	return Rect2(size.x - 58 * s, 8 * s, 48 * s, 48 * s) if art.has("exit") else Rect2(size.x - 118 * s, 16 * s, 100 * s, 40 * s)   # EXIT

func _round(i: int, p: Vector2) -> bool:
	var r := _btn(i)
	return p.distance_to(r.get_center()) < r.size.x * 0.56

## A blow's number (Yahya, Dec 21): it comes out from behind the victim's back, rises
## a little, then tips over to the right or the left as it falls.
const POP_LIFE := 1.15
func blow(on_foe: bool, dmg: float, blocked: bool, zone := "", at := Vector3.INF) -> void:
	pops.append({"t": 0.0, "num": str(int(round(dmg))), "word": "BLOCK" if blocked else ("HEADSHOT" if zone == "head" else ("CRITICAL" if crit else ("HEAVY" if dmg >= 20.0 else ""))),
		"foe": on_foe, "at": at, "side": 1.0 if randf() < 0.5 else -1.0, "big": dmg >= 20.0 and not blocked,
		"col": Color("#9fd4ff") if blocked else (Color("#ffe27a") if on_foe else Color("#ff6a5a"))})

## A blow that passed under a jump.
func miss(on_foe: bool, at := Vector3.INF) -> void:
	pops.append({"t": 0.0, "num": "", "word": "MISS", "foe": on_foe, "at": at, "side": 1.0 if randf() < 0.5 else -1.0, "big": false, "col": Color("#d0d6e0")})

func _process(dt: float) -> void:
	for p in pops:
		p["t"] += dt
	pops = pops.filter(func(p): return p["t"] < POP_LIFE)
	if aim_id != -99:
		if host.over != "" or not host.hero.alive():
			_aim_end(false)
		else:
			host.aim_turn(aim_vec, dt)

## the character has a skill move (the Studio's "skill1" slot)
func _has_skill() -> bool:
	return host.hero.anim != null and host.hero.anim.has_animation("skill1")

func _aim_end(loose: bool) -> void:
	aim_id = -99
	aim_vec = Vector2.ZERO
	host.aiming = false
	if loose:
		host.act("strike" if aim_btn == ATTACK else "heavy")

func _down(id: int, p: Vector2) -> void:
	if host.linked and host.over != "":
		return   # the game's own result page comes next
	if _btn(EXIT).has_point(p):
		host.close()
		return
	if host.over != "":
		if host.over_t > 1.6 and _btn(AGAIN).has_point(p):
			host.restart()
		return
	if host.net and host.net_go:
		if say_id == -99 and host.emote_cd <= 0.0 and _emote_btn().grow(10.0).has_point(p):
			say_id = id
			say_pick = -1
			emote_open = true
			queue_redraw()
			return
	for b in [ATTACK, HEAVY]:
		if _round(b, p):
			if host.hero.style == "bow":
				# an archer holds the button: it becomes his aim stick, the camera comes
				# closer, and letting go looses the arrow
				if aim_id == -99 and host.hero.can_act():
					aim_id = id
					aim_btn = b
					aim_vec = Vector2.ZERO
					aim_at = p
					host.aiming = true
			else:
				host.act("strike" if b == ATTACK else "heavy")
			return
	if _has_ult() and _round(ULT, p):
		host.press_ult()
		return
	for mi in 2:
		if not host.move(mi).is_empty() and _round(SKILL if mi == 0 else MOVE2, p):
			host.act("m%d" % mi)
			return
	# no move equipped yet (a commander's first star): the character's own plain skill
	if host.moves.is_empty() and _has_skill() and _round(SKILL, p):
		host.act("skill1")
		return
	if host.linked and _round(POTION, p):
		host.drink()
		return
	if host.can_jump() and _round(JUMP, p):
		host.jump()
		return
	if host.can_dash() and _round(DASH, p):
		host.dash()
		return
	if _round(GUARD, p):
		guard_id = id
		host.set_guard(true)
		return
	# a tap on the lit lock lets go of the run
	if host.run_lock and p.distance_to(_lock_pos()) < _r() * 0.62:
		host.run_lock = false
		queue_redraw()
		return
	if host.stick_id == -99 and p.distance_to(_stick_pos()) < _r() * 1.7:
		host.stick_id = id
		host.run_lock = false   # taking the stick again ends a locked run
		_move(id, p, Vector2.ZERO)
	elif host.look_id == -99:
		host.look_id = id

## Running: pull the stick this far past its centre (1 = the ring), forward. The lock
## sits further up; sliding the finger onto it keeps the run on after letting go.
const RUN_PULL := 1.45

func _lock_pos() -> Vector2:
	return _stick_pos() + Vector2(0, -_r() * 2.75)

func _move(id: int, p: Vector2, rel: Vector2) -> void:
	if id == say_id:
		say_pick = -1
		for i in host.emote_n():
			if _emote_chip(i).get_center().distance_to(p) < 32.0 * size.y / 540.0:
				say_pick = i
		queue_redraw()
		return
	if id == aim_id:
		aim_vec = ((p - aim_at) / _reach()).limit_length(1.0)
		queue_redraw()
		return
	if id == host.stick_id:
		var d := (p - _stick_pos()) / _r()
		knob = d.limit_length(1.0)
		host.stick_vec = Vector2.ZERO if d.length() < 0.16 else knob
		# pulled past the ring, forward: he runs; on up to the lock: the run stays on
		host.run = d.y < -RUN_PULL and absf(d.x) < -d.y * 0.8
		if host.run and p.distance_to(_lock_pos()) < _r() * 0.62:
			host.run_lock = true
		if host.run:
			knob = Vector2(d.x, d.y).limit_length(1.35)
		queue_redraw()
	elif id == host.look_id:
		host.turn_cam(rel * 540.0 / size.y)

func _up(id: int) -> void:
	if id == say_id:
		# letting go on a sticker sends it; letting go anywhere else just closes
		if say_pick >= 0:
			host.emote(say_pick)
		say_id = -99
		say_pick = -1
		emote_open = false
		queue_redraw()
		return
	if id == aim_id:
		_aim_end(true)
		return
	if id == guard_id:
		guard_id = -99
		host.set_guard(false)
		return
	if id == host.stick_id:
		host.stick_id = -99
		host.stick_vec = Vector2.ZERO
		host.run = false
		knob = Vector2(0, -1.35) if host.run_lock else Vector2.ZERO
		queue_redraw()
	elif id == host.look_id:
		host.look_id = -99

## The run: an arrow above the stick while he runs, and the lock above it.
func _draw_run(c: Vector2, r: float, s: float) -> void:
	var on: bool = host.run or host.run_lock
	if host.stick_id == -99 and not host.run_lock:
		return
	var gold := Color("#ffd76a")
	# two chevrons pointing forward between the ring and the lock
	for i in 2:
		var y := c.y - r * (1.5 + i * 0.3)
		var col := Color(gold, 0.95 if on else 0.3)
		draw_polyline(PackedVector2Array([Vector2(c.x - r * 0.26, y), Vector2(c.x, y - r * 0.2), Vector2(c.x + r * 0.26, y)]), col, 3.5 * s, true)
	var lp := _lock_pos()
	var lr := r * 0.46
	var nm := "run_lock_on" if host.run_lock else "run_lock"
	if art.has(nm):
		draw_texture_rect(art[nm], Rect2(lp - Vector2.ONE * lr * 1.15, Vector2.ONE * lr * 2.3), false, Color(1, 1, 1, 1.0 if on else 0.55))
		return
	draw_circle(lp, lr, Color(0.5, 0.36, 0.1, 0.9) if host.run_lock else Color(0.16, 0.09, 0.03, 0.6 if on else 0.35))
	draw_arc(lp, lr, 0, TAU, 32, Color(gold, 1.0 if on else 0.45), 2.5 * s, true)
	# a small padlock
	var lc := Color("#fff3d0") if host.run_lock else Color(gold, 0.9 if on else 0.5)
	var bw := lr * 0.8
	draw_rect(Rect2(lp.x - bw * 0.5, lp.y - lr * 0.08, bw, lr * 0.62), lc)
	draw_arc(lp + Vector2(0, -lr * 0.08), bw * 0.32, PI, TAU, 16, lc, 3.0 * s, true)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		touched = true
	elif touched and e is InputEventMouse:
		accept_event()
		return
	if e is InputEventScreenTouch:
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position, e.relative)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.pressed: _down(-1, e.position)
		else: _up(-1)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_move(-1, e.position, e.relative)
	accept_event()

## the words the duel shows across the screen -> their picture's name
const SAY_ART := {"ROUND 1": "round1", "ROUND 2": "round2", "ROUND 3": "round3", "ROUND WON": "round_won",
	"ROUND LOST": "round_lost", "VICTORY": "victory", "DEFEATED": "defeated", "WAITING FOR OPPONENT": "waiting",
	# the opening count (Yahya's Gemini art, Jan 2)
	"1": "count1", "2": "count2", "3": "count3", "FIGHT!": "fight"}

func _draw() -> void:
	if size.y < 50.0:
		return
	_draw_screen_fx()
	var c := _stick_pos()
	var r := _r()
	if art.has("stick_base"):
		draw_texture_rect(art["stick_base"], Rect2(c - Vector2.ONE * r * 1.25, Vector2.ONE * r * 2.5), false, Color(1, 1, 1, 0.9))
	else:
		draw_circle(c, r, Color(0.16, 0.09, 0.03, 0.45))
		draw_arc(c, r, 0, TAU, 48, Color("#e8c877"), 3.0, true)
	if art.has("stick_knob"):
		draw_texture_rect(art["stick_knob"], Rect2(c + knob * r - Vector2.ONE * r * 0.52, Vector2.ONE * r * 1.04), false)
	else:
		draw_circle(c + knob * r, r * 0.42, Color("#e8c877cc"))
		draw_arc(c + knob * r, r * 0.42, 0, TAU, 32, Color("#5a3a12"), 2.0, true)
	var s := size.y / 540.0
	if not host.run_lock and host.stick_id == -99:
		knob = Vector2.ZERO
	_draw_run(c, r, s)
	var btns := [[ATTACK, ("THROW" if Disc3D.throws(host.hero) else "SHOOT") if host.hero.style == "bow" else "ATTACK", 17, false], [HEAVY, "POWER" if host.hero.style == "bow" else "HEAVY", 13, false], [GUARD, "GUARD", 13, guard_id != -99]]
	for mi in 2:
		if not host.move(mi).is_empty():
			btns.append([SKILL if mi == 0 else MOVE2, "SKILL", 13, false])
	if host.moves.is_empty() and _has_skill():
		btns.append([SKILL, "SKILL", 13, false])
	if aim_id != -99:
		btns.sort_custom(func(x, y): return x[0] != aim_btn and y[0] == aim_btn)   # the held one on top
	for it in btns:
		var b: Rect2 = _btn(it[0])
		var an: String = String(it[1]).to_lower()
		if an == "attack" and art.has("attack_" + host.hero.id):
			an = "attack_" + host.hero.id
		if aim_id != -99 and it[0] == aim_btn:
			# held: a ring shows the stick's reach and the button rides under the finger
			# the stick sits where the finger went down, the button rides under the finger
			var reach := _reach()
			draw_circle(aim_at, reach + b.size.x * 0.5, Color(0.1, 0.05, 0.02, 0.4))
			draw_arc(aim_at, reach + b.size.x * 0.5, 0, TAU, 64, Color("#e8c877cc"), 2.5 * s, true)
			b.position = aim_at + aim_vec * reach - b.size * 0.5
			it[3] = true
		elif aim_id != -99:
			# the other buttons step back while he aims, so nothing sits under the stick
			if art.has(an):
				draw_texture_rect(art[an], b.grow(b.size.x * 0.06), false, Color(1, 1, 1, 0.3))
			continue
		# the skill waits for energy: dark until there is enough, then it lights up
		var is_move: bool = it[0] == SKILL or it[0] == MOVE2
		var mv: Dictionary = host.move(0 if it[0] == SKILL else 1) if is_move else {}
		var cost: float = float(mv.get("cost", Fighter3D.SKILL_COST))
		# (a thrower's skill also waits for his second disc)
		var ready: bool = not is_move or (host.hero.energy >= cost and (host.hero.lone <= 0.0 or not mv.is_empty()))
		if is_move and mv.get("icon") is Texture2D:
			# the move's own picture in a round frame; a blue rim grows until it can be used
			var mc := b.get_center()
			var mr := b.size.x * 0.5
			draw_circle(mc, mr, Color(0.08, 0.06, 0.1, 0.85))
			draw_texture_rect(mv["icon"], Rect2(mc - Vector2.ONE * mr * 0.86, Vector2.ONE * mr * 1.72), false, Color.WHITE if ready else Color(0.4, 0.4, 0.46, 0.85))
			draw_arc(mc, mr, 0, TAU, 48, Color("#e8c877") if ready else Color("#7a6a4a"), 3.0 * s, true)
			if not ready:
				draw_arc(mc, mr, -PI * 0.5, -PI * 0.5 + TAU * clampf(host.hero.energy / cost, 0.0, 1.0), 48, Color("#6fc3ff"), 3.5 * s, true)
			_draw_cd(mc, mr, 0 if it[0] == SKILL else 1)
			continue
		if art.has(an):
			draw_texture_rect(art[an], b.grow(b.size.x * 0.06), false, (Color(1.25, 1.25, 1.1) if it[3] else Color.WHITE) if ready else Color(0.45, 0.45, 0.5, 0.8))
			if not ready:
				# how close the skill is: a blue rim that grows around the button
				draw_arc(b.get_center(), b.size.x * 0.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(host.hero.energy / cost, 0.0, 1.0), 48, Color("#6fc3ff"), 3.5 * s, true)
			if is_move and not host.moves.is_empty():
				_draw_cd(b.get_center(), b.size.x * 0.5, 0 if it[0] == SKILL else 1)
			continue
		if is_move:
			draw_circle(b.get_center(), b.size.x * 0.5, Color(0.12, 0.2, 0.45, 0.8) if ready else Color(0.1, 0.1, 0.14, 0.6))
			draw_arc(b.get_center(), b.size.x * 0.5, 0, TAU, 48, Color("#e8c877") if ready else Color("#7a6a4a"), 3.0, true)
			draw_arc(b.get_center(), b.size.x * 0.5 - 5.0 * s, -PI * 0.5, -PI * 0.5 + TAU * clampf(host.hero.energy / cost, 0.0, 1.0), 48, Color("#6fc3ff"), 4.0 * s, true)
			_label(it[1], b, it[2])
			continue
		draw_circle(b.get_center(), b.size.x * 0.5, Color(0.5, 0.36, 0.1, 0.75) if it[3] else Color(0.16, 0.09, 0.03, 0.55))
		draw_arc(b.get_center(), b.size.x * 0.5, 0, TAU, 48, Color("#e8c877"), 3.0, true)
		_label(it[1], b, it[2])
	if host.can_jump() and host.over == "":
		var jb := _btn(JUMP)
		var jc := jb.get_center()
		var jr := jb.size.x * 0.5
		var ja := 0.3 if aim_id != -99 else 1.0
		draw_circle(jc, jr, Color(0.08, 0.06, 0.1, 0.85 * ja))
		if art.has("jump"):
			draw_texture_rect(art["jump"], Rect2(jc - Vector2.ONE * jr * 0.86, Vector2.ONE * jr * 1.72), false, Color(1, 1, 1, ja))
		else:
			_label("JUMP", jb, 12)
		draw_arc(jc, jr, 0, TAU, 48, Color(0.91, 0.78, 0.47, ja), 3.0 * s, true)
		if host.hero.can_roll():
			# now: the quick way up
			draw_circle(jc, jr, Color(1.0, 0.85, 0.35, 0.28))
			draw_arc(jc, jr + 5.0 * s, 0, TAU, 48, Color(1.0, 0.92, 0.55), 6.0 * s, true)
	if host.can_dash() and host.over == "":
		_draw_dash(s)
	if _has_ult() and host.over == "":
		_draw_ult(s)
	# the potion (map battles): the flask, how many are left, and its wait
	if host.linked and host.over == "":
		var pb := _btn(POTION)
		var can: bool = host.potions > 0 and host.pot_cd <= 0.0 and host.hero.hp < host.hero.max_hp
		var dim := Color.WHITE if can else Color(0.5, 0.5, 0.55, 0.8)
		if aim_id != -99:
			dim.a = 0.3
		if art.has("potion"):
			draw_texture_rect(art["potion"], pb, false, dim)
		else:
			draw_circle(pb.get_center(), pb.size.x * 0.5, Color(0.1, 0.3, 0.14, 0.75 * dim.a))
			draw_arc(pb.get_center(), pb.size.x * 0.5, 0, TAU, 40, Color("#e8c877"), 3.0, true)
		if host.pot_cd > 0.0:
			draw_arc(pb.get_center(), pb.size.x * 0.5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - host.pot_cd / host.POT_WAIT), 40, Color("#8fe08a"), 3.5 * s, true)
		var pn := "x%d" % host.potions
		var pfs := int(15 * s)
		var pw := font.get_string_size(pn, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
		var pat := Vector2(pb.end.x - pw * 0.7, pb.end.y - 2 * s)
		draw_string_outline(font, pat, pn, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, pat, pn, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color("#d8ffd0") if host.potions > 0 else Color("#ff8a7a"))
	# an archer aims with the middle of the screen
	if host.hero.style == "bow" and host.over == "":
		var cc := size * 0.5
		var cr := 9.0 * s
		if art.has("crosshair"):
			draw_texture_rect(art["crosshair"], Rect2(cc - Vector2.ONE * 24.0 * s, Vector2.ONE * 48.0 * s), false)
		else:
			draw_arc(cc, cr, 0, TAU, 24, Color(0, 0, 0, 0.55), 4.0 * s, true)
			draw_arc(cc, cr, 0, TAU, 24, Color("#fff3d0"), 2.0 * s, true)
			draw_circle(cc, 2.0 * s, Color("#fff3d0"))
	# health: the commander on the left, the opponent on the right
	var bw := size.x * 0.3
	if art.has("hp_frame"):
		bw = size.x * 0.33
		_bar_art(Vector2(10 * s, 6 * s), bw, host.hero, false)
		if not host.range_on:
			_bar_art(Vector2(size.x - bw - 66 * s, 6 * s), bw, host.foe, true)
	else:
		_bar(Vector2(18 * s, 18 * s), bw, host.hero, false)
		if not host.range_on:
			_bar(Vector2(size.x - bw - 136 * s, 18 * s), bw, host.foe, true)
	for p in pops:
		var pt: float = p["t"]
		var base := Vector2(size.x * (0.62 if p["foe"] else 0.4), size.y * 0.42)
		var w3: Vector3 = p["at"]
		if w3 != Vector3.INF and host.cam != null:
			if host.cam.is_position_behind(w3):
				continue
			base = host.cam.unproject_position(w3) * (size / Vector2(host.cam.get_viewport().get_visible_rect().size))
		var side: float = p["side"]
		# thrown up, then gravity: up for the first third of its life, down after
		var up := (-250.0 * pt + 340.0 * pt * pt) * s
		var at := base + Vector2(side * 70.0 * pt * s, up)
		var fall := maxf(0.0, pt - 0.37)
		var rot := side * fall * fall * 1.7
		var grow := minf(1.0, pt / 0.1)
		var sc := (0.5 + 0.5 * grow) * (1.25 if p["big"] else 1.0)
		var pc: Color = p["col"]
		pc.a = clampf((POP_LIFE - pt) / 0.3, 0.0, 1.0)
		var fs := int(30 * s)
		draw_set_transform(at, rot, Vector2(sc, sc))
		var num: String = p["num"]
		var word: String = p["word"]
		if art.has("pop_digits"):
			# drawn digits: white on the opponent, tinted when the blow is on the player
			var dt: Texture2D = art["pop_digits"]
			var cw := dt.get_width() / 10.0
			var gh := 46.0 * s
			var adv := gh * (cw / dt.get_height()) * 0.74
			var tint := Color(1, 1, 1, pc.a) if p["foe"] else Color(1.0, 0.62, 0.55, pc.a)
			if word == "BLOCK":
				tint = Color(0.75, 0.88, 1.0, pc.a)
			var x0 := -adv * num.length() * 0.5
			for ci in num.length():
				var dg := num.unicode_at(ci) - 48
				if dg < 0 or dg > 9:
					continue
				var gw := gh * cw / dt.get_height()
				draw_texture_rect_region(dt, Rect2(x0 + adv * ci + (adv - gw) * 0.5, -gh, gw, gh), Rect2(cw * dg, 0, cw, dt.get_height()), tint)
			var wa: Texture2D = art.get("pop_" + word.to_lower())
			if word != "" and wa != null:
				var wh := 25.0 * s
				var wwd := wh * wa.get_width() / wa.get_height()
				draw_texture_rect(wa, Rect2(-wwd * 0.5, (-gh - wh * 1.05) if num != "" else -wh, wwd, wh), false, Color(1, 1, 1, pc.a))
		else:
			var nw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string_outline(font, Vector2(-nw * 0.5, 0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(7 * s), Color(0.1, 0.04, 0.0, pc.a * 0.85))
			draw_string(font, Vector2(-nw * 0.5, 0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, pc)
			if word != "":
				var ws := int(15 * s)
				var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws).x
				draw_string_outline(font, Vector2(-ww * 0.5, -fs * 0.95), word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws, int(5 * s), Color(0.1, 0.04, 0.0, pc.a * 0.85))
				draw_string(font, Vector2(-ww * 0.5, -fs * 0.95), word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws, pc)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if host.banner_t > 0.0 and host.banner != "":
		# online: the round's words across the middle
		var n_bfs := int(54 * s)
		var n_bw := font.get_string_size(host.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, n_bfs).x
		var n_ba := clampf(host.banner_t * 3.0, 0.0, 1.0)
		var n_key := "say_" + String(SAY_ART.get(host.banner, ""))
		if art.has(n_key):
			var n_tx: Texture2D = art[n_key]
			var n_h := (176.0 if host.banner == "FIGHT!" else 120.0) * s
			# the count punches in: each number lands big and settles
			if host.banner in ["1", "2", "3", "FIGHT!"]:
				n_h *= 1.0 + 0.9 * exp(-float(host.banner_age) * 11.0)
			var n_w := n_h * n_tx.get_width() / float(n_tx.get_height())
			draw_texture_rect(n_tx, Rect2(size.x * 0.5 - n_w * 0.5, size.y * 0.36 - n_h * 0.5, n_w, n_h), false, Color(1, 1, 1, n_ba))
		else:
			draw_string_outline(font, Vector2(size.x * 0.5 - n_bw * 0.5, size.y * 0.4), host.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, n_bfs, int(8 * s), Color(0.16, 0.09, 0.02, n_ba))
			draw_string(font, Vector2(size.x * 0.5 - n_bw * 0.5, size.y * 0.4), host.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, n_bfs, Color(1.0, 0.84, 0.42, n_ba))
	if host.boss or host.range_on:
		# World Boss: the damage dealt so far, and the fight's clock (the range: its score)
		var b_t := ("SCORE  %d" % host.range.score) if host.range_on else ("DAMAGE  %d" % host.boss_score())
		var b_fs := int(20 * s)
		var b_w := font.get_string_size(b_t, HORIZONTAL_ALIGNMENT_LEFT, -1, b_fs).x
		draw_string_outline(font, Vector2(size.x * 0.5 - b_w * 0.5, 30 * s), b_t, HORIZONTAL_ALIGNMENT_LEFT, -1, b_fs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, Vector2(size.x * 0.5 - b_w * 0.5, 30 * s), b_t, HORIZONTAL_ALIGNMENT_LEFT, -1, b_fs, Color("#fff3d0"))
		var b_left := int(ceil(host.boss_clock))
		var b_ct := "%d" % b_left
		var b_low: bool = b_left <= 10 and host.over == ""
		var b_ch := 66.0 * s
		if art.has("clock"):
			var b_tx: Texture2D = art["clock"]
			var b_cw := b_ch * b_tx.get_width() / float(b_tx.get_height())
			draw_texture_rect(b_tx, Rect2(size.x * 0.5 - b_cw * 0.5, 38 * s, b_cw, b_ch), false)
		var b_cfs := int((26 + (3.0 * absf(sin(Time.get_ticks_msec() * 0.008)) if b_low else 0.0)) * s)
		var b_cww := font.get_string_size(b_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, b_cfs).x
		var b_cp := Vector2(size.x * 0.5 - b_cww * 0.5, 38 * s + b_ch * 0.5 + b_cfs * 0.36)
		draw_string_outline(font, b_cp, b_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, b_cfs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, b_cp, b_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, b_cfs, Color("#ff5a4a") if b_low else Color("#ffd76a"))
	if host.team_on():
		# team battle: who still stands on each side (blue = mine, red = theirs), and the clock
		var t_mine: Array = [host.hero] + host.mates
		var t_r := 7.0 * s
		for t_side in 2:
			var t_list: Array = t_mine if t_side == 0 else host.rivals
			for t_i in t_list.size():
				var t_f = t_list[t_i]
				var t_x := size.x * 0.5 + (-1.0 if t_side == 0 else 1.0) * (46.0 * s + t_i * 20.0 * s)
				var t_c := Color("#4aa3ff") if t_side == 0 else Color("#ff5a4a")
				draw_circle(Vector2(t_x, 30 * s), t_r + 2.0 * s, Color(0.1, 0.05, 0.02, 0.9))
				if t_f.alive():
					draw_circle(Vector2(t_x, 30 * s), t_r, t_c)
					draw_circle(Vector2(t_x, 30 * s), t_r * clampf(1.0 - t_f.hp / t_f.max_hp, 0.0, 1.0), Color(0.1, 0.05, 0.02, 0.75))
		var t_left := int(ceil(host.team_clock))
		var t_ct := "%d:%02d" % [int(t_left / 60.0), t_left % 60]
		var t_fs := int(20 * s)
		var t_w := font.get_string_size(t_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs).x
		var t_low: bool = t_left <= 15 and host.over == ""
		draw_string_outline(font, Vector2(size.x * 0.5 - t_w * 0.5, 37 * s), t_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, Vector2(size.x * 0.5 - t_w * 0.5, 37 * s), t_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, Color("#ff5a4a") if t_low else Color("#ffd76a"))
	if host.net:
		var n_rt := "%d  -  %d" % [host.net_wins[0], host.net_wins[1]]
		var n_rfs := int(24 * s)
		var n_rw := font.get_string_size(n_rt, HORIZONTAL_ALIGNMENT_LEFT, -1, n_rfs).x
		draw_string_outline(font, Vector2(size.x * 0.5 - n_rw * 0.5, 34 * s), n_rt, HORIZONTAL_ALIGNMENT_LEFT, -1, n_rfs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, Vector2(size.x * 0.5 - n_rw * 0.5, 34 * s), n_rt, HORIZONTAL_ALIGNMENT_LEFT, -1, n_rfs, Color("#fff3d0"))
		# the round's clock in its frame: red and beating in its last ten seconds
		var n_left := int(ceil(host.net_clock))
		var n_ct := "%d" % n_left
		var n_low: bool = n_left <= 10 and host.net_go
		if art.has("clock"):
			var n_ch := 66.0 * s
			var n_ctx: Texture2D = art["clock"]
			var n_cww := n_ch * n_ctx.get_width() / float(n_ctx.get_height())
			draw_texture_rect(n_ctx, Rect2(size.x * 0.5 - n_cww * 0.5, 42 * s, n_cww, n_ch), false)
		var n_cfs := int((22 + (4.0 * absf(sin(Time.get_ticks_msec() / 160.0)) if n_low else 0.0)) * s)
		var n_cw := font.get_string_size(n_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, n_cfs).x
		draw_string_outline(font, Vector2(size.x * 0.5 - n_cw * 0.5, 83 * s), n_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, n_cfs, int(5 * s), Color(0.1, 0.04, 0.0, 0.9))
		draw_string(font, Vector2(size.x * 0.5 - n_cw * 0.5, 83 * s), n_ct, HORIZONTAL_ALIGNMENT_LEFT, -1, n_cfs, Color("#ff5a4a") if n_low else Color("#ffd76a"))
		if host.net_go and not host.net_decided and host.net_age > host.NET_WEAK:
			_plate(Rect2(size.x * 0.5 - 110 * s, 232 * s, 220 * s, 28 * s), "WEAK CONNECTION", Color(0.45, 0.08, 0.05, 0.85), 14)
		if host.net_go and host.over == "":
			var n_dim := 1.0 if host.emote_cd <= 0.0 else 0.4
			if art.has("say_btn"):
				draw_texture_rect(art["say_btn"], _emote_btn(), false, Color(1, 1, 1, n_dim))
			else:
				_plate(_emote_btn(), "SAY", Color(0.12, 0.07, 0.03, 0.55 * n_dim), 14)
			if emote_open:
				# the half circle the stickers sit on, hanging under the button
				var n_c := _emote_btn().get_center()
				var n_pts := PackedVector2Array()
				for n_j in 33:
					var n_an := PI * n_j / 32.0
					n_pts.append(n_c + Vector2(cos(n_an), sin(n_an)) * SAY_R * s)
				draw_colored_polygon(n_pts, Color(0.1, 0.06, 0.03, 0.72))
				n_pts.append(n_pts[0])
				draw_polyline(n_pts, Color("#ffd76a", 0.9), 2.5 * s, true)
				var n_keys: Array = host.emote_keys()
				for n_i in host.emote_n():
					var n_cr := _emote_chip(n_i)
					if n_i == say_pick:
						n_cr = n_cr.grow(7.0 * s)
						draw_circle(n_cr.get_center(), n_cr.size.x * 0.54, Color("#ffd76a", 0.55))
					if not n_keys.is_empty():
						var n_kp: PackedStringArray = String(n_keys[n_i]).split("/")
						_sticker(n_kp[0], (host.EMOJI[n_kp[0]] as Array).find(n_kp[1]), Time.get_ticks_msec() / 1000.0 + n_i * 0.37, n_cr)
					elif art.has("emotes"):
						_face(n_i, n_cr)
					else:
						_plate(n_cr, host.EMOTES[n_i].substr(0, 4), Color(0.12, 0.07, 0.03, 0.82), 11)
				# the button again on top of the half circle's flat edge
				if art.has("say_btn"):
					draw_texture_rect(art["say_btn"], _emote_btn(), false)
		# the words a player said, over his commander's head
		for n_k in 2:
			if host.emote_t[n_k] <= 0.0 or host.cam == null:
				continue
			var n_f: Fighter3D = host.hero if n_k == 0 else host.foe
			var n_at: Vector3 = n_f.chest() + Vector3(0, 0.9, 0)
			if host.cam.is_position_behind(n_at):
				continue
			var n_p: Vector2 = host.cam.unproject_position(n_at) * (size / Vector2(host.cam.get_viewport().get_visible_rect().size))
			var n_a := clampf(host.emote_t[n_k] / 0.3, 0.0, 1.0)
			var n_fs := int(15 * s)
			var n_ww := font.get_string_size(host.emote_say[n_k], HORIZONTAL_ALIGNMENT_LEFT, -1, n_fs).x
			var n_ei: int = host.EMOTES.find(host.emote_say[n_k])
			if host.emote_set[n_k] != "":
				# the sticker stands right on top of its own player's head, mine and his
				# alike; further away it is a little smaller, as he is
				var n_top: Vector3 = _head_top(n_f)
				if host.cam.is_position_behind(n_top):
					continue
				var n_hp: Vector2 = host.cam.unproject_position(n_top) * (size / Vector2(host.cam.get_viewport().get_visible_rect().size))
				var n_far: float = host.cam.global_position.distance_to(n_top)
				var n_life: float = host.EMOJI_T - host.emote_t[n_k]
				var n_base := lerpf(96.0, 62.0, clampf((n_far - 4.0) / 10.0, 0.0, 1.0)) * s
				var n_sw := n_base * (1.0 + 0.25 * maxf(0.0, 1.0 - n_life / 0.18))
				_sticker(host.emote_set[n_k], host.emote_id[n_k], n_life, Rect2(n_hp.x - n_sw * 0.5, maxf(2.0 * s, n_hp.y - n_base) - (n_sw - n_base) * 0.5, n_sw, n_sw), n_a)
			elif art.has("bubble") and art.has("emotes") and n_ei >= 0:
				# Yahya's bubble with the face beside the words; its tail points at the head
				var n_bh := 56.0 * s
				var n_fw := 40.0 * s
				var n_bw := n_ww + n_fw + 52 * s
				var n_r := Rect2(n_p.x - n_bw * 0.5, maxf((160 + 60 * (1 - n_k)) * s if absf(n_p.x - size.x * 0.5) < 190 * s else 0.0, n_p.y - (62 + 60 * n_k) * s), n_bw, n_bh)
				var n_sb := StyleBoxTexture.new()
				n_sb.texture = art["bubble"]
				n_sb.texture_margin_left = 70
				n_sb.texture_margin_right = 70
				n_sb.modulate_color = Color(1, 1, 1, n_a)
				draw_style_box(n_sb, n_r)
				_face(n_ei, Rect2(n_r.position.x + 20 * s, n_r.position.y + n_bh * 0.43 - n_fw * 0.5, n_fw, n_fw), n_a)
				draw_string(font, Vector2(n_r.position.x + 20 * s + n_fw + 8 * s, n_r.position.y + n_bh * 0.43 + n_fs * 0.36), host.emote_say[n_k], HORIZONTAL_ALIGNMENT_LEFT, -1, n_fs, Color(0.25, 0.13, 0.04, n_a))
			else:
				var n_tw := n_ww + 24 * s
				_plate(Rect2(n_p.x - n_tw * 0.5, n_p.y - (34 + 36 * n_k) * s, n_tw, 30 * s), host.emote_say[n_k], Color(1.0, 0.96, 0.85, 0.94 * n_a), 16, Color(0.2, 0.1, 0.03, n_a))
	if host.over != "" and host.over_t > 1.6 and not host.linked:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		var t := "VICTORY" if host.over == "win" else "DEFEATED"
		var fs := int(54 * s)
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, Vector2(size.x * 0.5 - w * 0.5, size.y * 0.46), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(8 * s), Color("#2a1606"))
		draw_string(font, Vector2(size.x * 0.5 - w * 0.5, size.y * 0.46), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffd76a") if host.over == "win" else Color("#ff6a5a"))
		for it in [[AGAIN, "AGAIN"], [EXIT, "EXIT"]]:
			var rb: Rect2 = _btn(it[0])
			if art.has("again") and art.has("exit"):
				draw_texture_rect(art[String(it[1]).to_lower()], rb, false)
				continue
			draw_rect(rb, Color(0.16, 0.09, 0.03, 0.9))
			draw_rect(rb, Color("#e8c877"), false, 2.0)
			_label(it[1], rb, 18)
	else:
		var x := _btn(EXIT)
		if art.has("exit"):
			draw_texture_rect(art["exit"], x, false)
		else:
			draw_rect(x, Color(0.16, 0.09, 0.03, 0.6))
			draw_rect(x, Color("#e8c877"), false, 2.0)
			_label("EXIT", x, 16)

## Health in Yahya's frame: the fill sits in the frame's slot (measured on the picture),
## the name on its plate under it. The opponent's is the same picture mirrored.
const HP_SLOT := Rect2(119.0 / 861.0, 41.0 / 120.0, 686.0 / 861.0, 44.0 / 120.0)

## The energy frame's slot, measured on the picture (640x60).
const EN_SLOT := Rect2(36.0 / 640.0, 15.0 / 60.0, 568.0 / 640.0, 30.0 / 60.0)

func _bar_art(at: Vector2, w: float, f, right: bool) -> void:
	var s := size.y / 540.0
	var frame: Texture2D = art["hp_frame"]
	var h := w * frame.get_height() / float(frame.get_width())
	var k: float = clampf(f.hp / f.max_hp, 0.0, 1.0)
	var fill: Texture2D = art.get("hp_fill" if k > 0.5 else ("hp_fill_mid" if k > 0.25 else "hp_fill_low"), art.get("hp_fill"))
	# drawn as if it were the left one; the right one is flipped around its middle
	draw_set_transform(Vector2(at.x + w, at.y) if right else at, 0.0, Vector2(-1, 1) if right else Vector2.ONE)
	draw_texture_rect(frame, Rect2(0, 0, w, h), false)
	var slot := Rect2(HP_SLOT.position.x * w, HP_SLOT.position.y * h, HP_SLOT.size.x * w, HP_SLOT.size.y * h)
	if fill != null and k > 0.0:
		draw_texture_rect_region(fill, Rect2(slot.position, Vector2(slot.size.x * k, slot.size.y)), Rect2(0, 0, fill.get_width() * k, fill.get_height()))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var nm: String = f.name().to_upper()
	var fs := int(12 * s)
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pw := maxf(w * 0.42, tw + 44 * s)
	var ph := pw * 80.0 / 581.0
	var px := at.x + w * 0.16 if not right else at.x + w * 0.84 - pw
	var plate := Rect2(px, at.y + h * 0.80, pw, ph)
	if art.has("name_plate"):
		draw_texture_rect(art["name_plate"], plate, false)
	# energy for the skill: a slim bar under the name
	var ek: float = clampf(f.energy / Fighter3D.MAX_ENERGY, 0.0, 1.0)
	var full: bool = f.energy >= Fighter3D.SKILL_COST
	var cost_k: float = Fighter3D.SKILL_COST / Fighter3D.MAX_ENERGY
	if art.has("energy_frame") and art.has("energy_fill"):
		var ef: Texture2D = art["energy_frame"]
		var ew := pw * 1.2
		var eh := ew * ef.get_height() / float(ef.get_width())
		var ex := plate.get_center().x - ew * 0.5
		var ey := plate.end.y - eh * 0.12
		draw_set_transform(Vector2(ex + ew, ey) if right else Vector2(ex, ey), 0.0, Vector2(-1, 1) if right else Vector2.ONE)
		var es := Rect2(EN_SLOT.position.x * ew, EN_SLOT.position.y * eh, EN_SLOT.size.x * ew, EN_SLOT.size.y * eh)
		draw_rect(es, Color(0.05, 0.06, 0.1, 0.8))
		var efl: Texture2D = art["energy_fill"]
		if ek > 0.0:
			draw_texture_rect_region(efl, Rect2(es.position, Vector2(es.size.x * ek, es.size.y)), Rect2(0, 0, efl.get_width() * ek, efl.get_height()), Color(1.3, 1.3, 1.3) if full else Color(0.78, 0.82, 0.95))
		var mx := es.position.x + es.size.x * cost_k
		draw_line(Vector2(mx, es.position.y), Vector2(mx, es.end.y), Color("#fff3d0"), 1.5 * s)
		draw_texture_rect(ef, Rect2(0, 0, ew, eh), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var eb := Rect2(plate.position.x + pw * 0.08, plate.end.y + 3.0 * s, pw * 0.84, 7.0 * s)
		draw_rect(eb, Color(0.08, 0.05, 0.03, 0.8))
		draw_rect(Rect2(eb.position + (Vector2(eb.size.x * (1.0 - ek), 0) if right else Vector2.ZERO), Vector2(eb.size.x * ek, eb.size.y)), Color("#8fd8ff") if full else Color("#3f8fd0"))
		var mark := eb.position.x + eb.size.x * ((1.0 - cost_k) if right else cost_k)
		draw_line(Vector2(mark, eb.position.y), Vector2(mark, eb.end.y), Color("#fff3d0"), 1.5 * s)
		draw_rect(eb, Color("#e8c877"), false, 1.5 * s)
	# rage for the ultimate: a thin gold line under it all, only for a commander who has one
	if host.has_ult(f.id):
		var rk: float = clampf(f.rage / Fighter3D.MAX_RAGE, 0.0, 1.0)
		var rb := Rect2(plate.position.x + pw * 0.06, plate.end.y + 17.0 * s, pw * 0.88, 5.0 * s)
		draw_rect(rb, Color(0.08, 0.05, 0.03, 0.85))
		var glow := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012) if rk > 0.8 else 0.0
		draw_rect(Rect2(rb.position + (Vector2(rb.size.x * (1.0 - rk), 0) if right else Vector2.ZERO), Vector2(rb.size.x * rk, rb.size.y)), Color("#ffb52e").lerp(Color("#fff3b0"), glow))
		draw_rect(rb, Color("#e8c877"), false, 1.2 * s)
	draw_string(font, Vector2(plate.get_center().x - tw * 0.5, plate.get_center().y + fs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff3d0"))

func _bar(at: Vector2, w: float, f, right: bool) -> void:
	var s := size.y / 540.0
	var h := 16.0 * s
	var k: float = clampf(f.hp / f.max_hp, 0.0, 1.0)
	draw_rect(Rect2(at, Vector2(w, h)), Color(0.1, 0.05, 0.02, 0.75))
	var fill := Rect2(at + (Vector2(w * (1.0 - k), 0) if right else Vector2.ZERO), Vector2(w * k, h))
	draw_rect(fill, Color("#58c84a") if k > 0.5 else (Color("#e8b53a") if k > 0.25 else Color("#d8432f")))
	draw_rect(Rect2(at, Vector2(w, h)), Color("#e8c877"), false, 2.0)
	var nm: String = f.name().to_upper()
	var fs := int(13 * s)
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, at + Vector2(w - tw if right else 0.0, h + 16 * s), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(4 * s), Color(0, 0, 0, 0.7))
	draw_string(font, at + Vector2(w - tw if right else 0.0, h + 16 * s), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff3d0"))

func _label(t: String, r: Rect2, px: int) -> void:
	var fs := int(px * size.y / 540.0)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.get_center().x - w * 0.5, r.get_center().y + fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff3d0"))

const RAGE_EDGE := "res://assets/art/events/rage_edge.png"
var _rage_tex: Texture2D = null

## Things laid over the whole picture: the red edges of a fighter close to
## death (they beat like his heart) and the white flash of the last blow.
func _draw_screen_fx() -> void:
	var h = host.hero
	if h != null and h.alive() and host.over == "" and h.hp < h.max_hp * 0.25:
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 0.95)
		var a: float = (0.28 + 0.22 * beat) * (1.0 - 0.75 * host.screen_k)   # his last tenth has a screen of its own
		var red := Color(0.75, 0.02, 0.02, a)
		var none := Color(0.75, 0.02, 0.02, 0.0)
		var w := size.x
		var hh := size.y
		var d := hh * 0.24
		# four bands, each fading from its edge of the screen inward
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)]), PackedColorArray([red, red, none, none]))
		draw_polygon(PackedVector2Array([Vector2(0, hh), Vector2(w, hh), Vector2(w, hh - d), Vector2(0, hh - d)]), PackedColorArray([red, red, none, none]))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(0, hh), Vector2(d, hh), Vector2(d, 0)]), PackedColorArray([red, red, none, none]))
		draw_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w, hh), Vector2(w - d, hh), Vector2(w - d, 0)]), PackedColorArray([red, red, none, none]))
	# the event boss in his last rage: Yahya's ring of fire burns around the screen
	if host.boss and host.boss_rage and host.over == "":
		if _rage_tex == null and ResourceLoader.exists(RAGE_EDGE):
			_rage_tex = load(RAGE_EDGE)
		if _rage_tex != null:
			var cell := _rage_tex.get_size() / Vector2(5, 3)
			var fi := int(Time.get_ticks_msec() / 1000.0 * 10.0) % 15
			draw_texture_rect_region(_rage_tex, Rect2(Vector2.ZERO, size), Rect2(Vector2(fi % 5, fi / 5) * cell, cell), Color(1, 1, 1, 0.9))
	if host.flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.7 * host.flash * host.flash))

## A rounded plate with a word in its middle (online clock notes, the short lines).
func _plate(r: Rect2, txt: String, bg: Color, px: int, ink := Color("#fff3d0")) -> void:
	var s := size.y / 540.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(sb, r)
	var fs := int(px * s)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)

## A move just used waits: a dark shade drains off its button with the seconds left.
func _draw_cd(mc: Vector2, mr: float, m_i: int) -> void:
	var s := size.y / 540.0
	var m_cd: float = host.move_cd[m_i]
	if m_cd <= 0.0:
		return
	var m_k := clampf(m_cd / maxf(0.1, host.move_cd_full[m_i]), 0.0, 1.0)
	var m_pts := PackedVector2Array([mc])
	for m_j in 25:
		var m_a := -PI * 0.5 + TAU * m_k * float(m_j) / 24.0
		m_pts.append(mc + Vector2(cos(m_a), sin(m_a)) * mr)
	if m_k > 0.02:
		draw_colored_polygon(m_pts, Color(0.02, 0.02, 0.05, 0.72))
	var m_t := "%d" % int(ceil(m_cd))
	var m_fs := int(24 * s)
	var m_w := font.get_string_size(m_t, HORIZONTAL_ALIGNMENT_LEFT, -1, m_fs).x
	draw_string_outline(font, mc + Vector2(-m_w * 0.5, m_fs * 0.36), m_t, HORIZONTAL_ALIGNMENT_LEFT, -1, m_fs, int(5 * s), Color(0, 0, 0, 0.9))
	draw_string(font, mc + Vector2(-m_w * 0.5, m_fs * 0.36), m_t, HORIZONTAL_ALIGNMENT_LEFT, -1, m_fs, Color("#fff3d0"))

## The Vanish dash button: three arrowheads in the commander's own light (a
## stand-in until Yahya's picture pad_dash.png), darkened with a count while it waits.
func _draw_dash(s: float) -> void:
	var b := _btn(DASH)
	var c := b.get_center()
	var r := b.size.x * 0.5
	var a := 0.3 if aim_id != -99 else 1.0
	var ready: bool = host.dash_cd <= 0.0
	var col: Color = Dash3D.colour_of(host.char_id)
	if art.has("dash"):
		# Yahya's picture has its own gold rim
		draw_texture_rect(art["dash"], Rect2(c - Vector2.ONE * r * 1.06, Vector2.ONE * r * 2.12), false, Color(1, 1, 1, a))
	else:
		draw_circle(c, r, Color(0.08, 0.06, 0.1, 0.85 * a))
		for i in 3:
			var x := c.x + (float(i) - 1.0) * r * 0.42
			var k := 0.45 + 0.27 * i
			var pts := PackedVector2Array([Vector2(x - r * 0.2, c.y - r * 0.36), Vector2(x + r * 0.18, c.y), Vector2(x - r * 0.2, c.y + r * 0.36)])
			draw_polyline(pts, Color(col.r, col.g, col.b, a * k), 5.0 * s, true)
	if not art.has("dash"):
		draw_arc(c, r, 0, TAU, 48, Color(col.r, col.g, col.b, a) if ready else Color(0.48, 0.42, 0.3, a), 3.0 * s, true)
	if ready:
		return
	var k2 := clampf(host.dash_cd / Dash3D.wait(host.dash_lvl), 0.0, 1.0)
	var pts2 := PackedVector2Array([c])
	for j in 25:
		var ang := -PI * 0.5 + TAU * k2 * float(j) / 24.0
		pts2.append(c + Vector2(cos(ang), sin(ang)) * r)
	if k2 > 0.02:
		draw_colored_polygon(pts2, Color(0.02, 0.02, 0.05, 0.72))
	var t := "%d" % int(ceil(host.dash_cd))
	var fs := int(24 * s)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(5 * s), Color(0, 0, 0, 0.9))
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff3d0"))

## The player fires his commander's ultimate himself (battle3d._ult_pick).
func _has_ult() -> bool:
	return host.hero != null and host.hero.ult_key != ""

## The button shows the one that comes next: grey while the rage fills its rim, alight when full.
func _draw_ult(s: float) -> void:
	var b := _btn(ULT)
	var c := b.get_center()
	var r := b.size.x * 0.5
	var a := 0.3 if aim_id != -99 else 1.0
	var u: Dictionary = host.ult_for(host.hero)
	var k: float = clampf(host.hero.rage / Fighter3D.MAX_RAGE, 0.0, 1.0)
	var ready := k >= 1.0
	var glow: Color = u.get("glow", Color("#ffb43c"))
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	if ready:
		for i in 3:
			draw_circle(c, r + (4.0 + i * 4.0 + beat * 4.0) * s, Color(glow.r, glow.g, glow.b, 0.2 * a))
	draw_circle(c, r, Color(0.08, 0.05, 0.07, 0.9 * a))
	var path := String(u.get("icon", "res://assets/art/commanders/skill_foe_%s_0.png" % host.hero.id.trim_prefix("foe_")))
	if path != "" and not ult_art.has(path):
		ult_art[path] = load(path) if ResourceLoader.exists(path) else null
	var pic: Texture2D = ult_art.get(path)
	if pic != null:
		var dim := Color(1, 1, 1, a) if ready else Color(0.5, 0.48, 0.52, 0.9 * a)
		draw_texture_rect(pic, Rect2(c - Vector2.ONE * r * 0.86, Vector2.ONE * r * 1.72), false, dim)
	else:
		_label("ULT", b, 14)
	if host.hero in host.ult_queue and host.ult_busy():
		draw_circle(c, r * 0.86, Color(0, 0, 0, 0.5 * a))
		_label("NEXT", b, 13)      # team battles: another one runs, his comes by itself
	draw_arc(c, r, 0, TAU, 56, Color(0.35, 0.28, 0.2, a), 4.0 * s, true)
	if k > 0.01:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * k, 56, Color(1.0, 0.86, 0.45, a) if ready else Color(0.95, 0.6, 0.2, a), (5.0 + (1.5 * beat if ready else 0.0)) * s, true)
var ult_art := {}
