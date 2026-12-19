extends Node2D
## The battle, in real time. The hero walks with the joystick on the left and fights with the
## round buttons on the right (battle_pad.gd), each thumb on its own. The foe walks in, marks a
## red warning zone on the ground before every attack and then strikes: step out of the zone,
## or guard. Gear, elements, class circle, combos and uniques all carry over from the duel rules.

signal changed
signal finished(win: bool)
signal retreat_pressed

## Length of the spear whirl strike (Rig WHIRL keys), seconds.
const SPEAR_T := 1.0
var backdrop := {}   # painted duel background (Backdrops), picked in start()
var active := false
var busy := false         # the hero is in the middle of an action
var over := false         # the fight is decided
# Arena duels (Yahya): a VS intro, best of 3 rounds, each on a clock
const ROUND_T := 60.0
const ROUNDS_TO_WIN := 2
var arena_mode := false
var round_no := 1
var wins_p := 0
var wins_e := 0
## Yahya (Dec 15): the portrait-made Arena pictures and the hero entrance
## clips are off until he redraws them for landscape. true brings them back.
const ARENA_ART := false
var intro_on := false    # the hero's Arena entrance clip is playing
var fight_at := 0.0       # the fighters may act from this time (intro / round banners)
var _entry_said := false  # the hero's character said its battle entry line (VoiceLines)
var round_break := false  # between rounds: nobody acts
var arena_ui: Control
var autopilot := false    # a simple bot plays the hero (smoke test)
var host: Node = null     # main.gd, to know when a window covers the battle
# Online Arena (scripts/online.gd): the foe is another player's hero, moved by
# the network. Each phone judges only its own hero's life; the server decides
# rounds ("round" messages) so both phones always agree.
var net := false          # this duel is online
var net_host := false     # this phone decides a round that runs out of time
var net_go := false       # both phones are ready: fight
var net_to := {}          # the other hero's last state (x/y 0..1, mirrored)
var net_acts: Array = []  # the other hero's actions waiting to be played
var net_decided := false  # the server has decided the current round
var net_ko_sent := -1     # the round my "ko" was sent for
var net_time_sent := -1   # (host) the round my timeout report was sent for
var n := 1
var turn_no := 1          # counts the hero's actions
var log_lines: Array = []
var p: Dictionary = {}
var e: Dictionary = {}

var cam: Camera2D
var spr_p: Puppet
var spr_e: Puppet
var float_layer: CanvasLayer
var pad: Node2D
var PS := 2.0
var VW := 200.0
var AW := 600.0          # arena width: three screens; the camera scrolls with the fighters (Yahya: no walls to be pinned on)
var scroll := 0.0        # world x of the screen's left edge
var cam_actor: Dictionary = {}  # who is doing a skill or move right now: the camera follows them
var VH := 300.0
var GY := 186.0           # ground line in game pixels
const VIEW_H := 180.0     # game pixels the screen is tall (more = the camera further back)
const GROUND_K := 0.68    # the ground line, as a share of the screen height
var BAND := 40.0          # walkable depth below the ground line
var t := 0.0
var arrows: Array = []
var sparks: Array = []
var clash_t := -100.0
var step_t := 0.0
var beat_t := 0.0
var side_sign := 0.0
const BODY_GAP := 22.0   # least distance between the two fighters' centres, in sprite pixels
const VIS_GAP := 21.0    # drawn bodies (shield or arm in front) may touch but not overlap
var hills: Array = []
var font: Font
var revived := false
## Match numbers for the Arena victory page (scripts/arena_win_page.gd), per side
## "p"/"e": dmg dealt, potions used, crits, uses {action: count}; t0 = start time.
var stats := {}
var beams: Array = []  # loot shown as rarity-coloured light beams after a win
var beam_t := 0.0
var icon_cache := {}
var vfx: Node2D           # pixel effects layer (scripts/vfx.gd)
var spear: SpearThrow     # spearmen's thrown spears (Yahya, Dec 17)
var cur_act := ""        # move being resolved, for effects
var shake := 0.0          # screen shake strength in world pixels, decays every frame
var cam_kick := 0.0       # extra camera zoom (0.06 = 6 % closer), decays every frame
var punch := Vector2.ZERO # camera nudge toward where the blow travels, decays every frame
var cam_focus := Vector2.ZERO  # world point the extra zoom closes in on
var win_beat := 0         # victory camera: next beat of the class's pose to fire
var kill_flash := -100.0  # time of the killing blow (white flash)
## Take-hit (Yahya's death / take-hit sheet): one impact frame then a slow
## recover (Rig.impact), so the reaction runs a little longer than before.
const SHOW_ZONES := false  # Yahya: no red warning zones on the ground (the foe's wind-up pose is the tell)
const HIT_T := 0.42
const STAG_T := 1.3      # heavy-hit reaction: flinch/skid/stagger in the first half, knee drop in the second
var ts_base := 1.0       # normal game speed (the smoke test runs faster)
var hero_tex: Texture2D   # portraits for the class frames at the top
var foe_tex: Texture2D
var combo_now := ""       # name of the combo being used, for the log and the UI

const SPEED := 62.0       # hero walk speed, game pixels per second
const FOE_SPEED := 34.0
const HERO_DMG := 0.5     # the hero hits far more often than a turn, so each hit is lighter
const DEPTH_HIT := 11.0   # how far apart in depth two fighters can be and still hit
## the Guard button: held up to GUARD_HOLD_MAX s, a tap still shows GUARD_MIN s
const GUARD_HOLD_MAX := 3.0
const GUARD_MIN := 0.3
const CD := {"strike": 0.45, "heavy": 1.3, "guard": 1.4, "skill": 3.0, "skill2": 4.0, "potion": 6.0, "slide": 1.2, "jump": 1.4}
const JUMP_T := 1.15      # the whole jump, crouch to stand (Rig.JUMP_UP = take-off, touch-down)
const JUMP_DIST := 40.0   # game pixels at scale 1 travelled through the air
## Yahya (Dec 17): the jump clears the rooftops. Height at the top of the arc
## in game pixels at scale 1; the fighter is lifted here (not inside the rig's
## own little canvas, which would cut the jump off) and the camera rises too.
const JUMP_WORLD := 38.0   # Yahya (Dec 17): a little lower than the first 48
const JUMP_CAM := 0.95    # how much of the jump's height the camera rises with
## Skills can be used in the air, one per jump: the fighter hangs up there
## while it plays (at most AIR_HANG seconds), then drops.
const AIR_SKILLS := ["heavy", "skill", "skill2", "m1", "m2"]
const AIR_HANG := 0.35   # Yahya (Dec 17): the hero hung too long at 0.9
## The opening shot (Yahya, Dec 17): the two fighters face each other, the
## camera starts further back and moves in to its place before the fight.
const OPEN_T := 1.8
const OPEN_PULL := 0.24   # how much further back it starts (0.24 = 24 % more ground in view)
var open_t := -100.0
var cam_rise := 0.0       # world pixels the camera has risen with the hero's jump
const AIR_ATK_T := 0.34   # an air attack's own animation (sword cut, or bow draw and loose)
const SLIDE_T := 0.55     # the slide pose; the body travels for most of it
const SLIDE_DIST := 64.0  # game pixels at scale 1
const COST := {"heavy": 2, "skill": 4, "skill2": 5}
const WIND := {"strike": 0.62, "heavy": 0.95, "skill": 1.0}
const COMBO_WINDOW := 2.5 # seconds between moves that still count as one combo

# Combos: the hero's last moves followed by this move. Longest first.
const COMBOS := [
	{"seq": ["strike", "strike", "heavy"], "n": "Whirlwind", "d": "Strike, Strike, then Heavy: the blow hits twice."},
	{"seq": ["guard", "heavy"], "n": "Riposte", "d": "Guard, then Heavy: +40% damage and it breaks guard."},
	{"seq": ["guard", "skill"], "n": "Focus", "d": "Guard, then your skill: skill +35% power."},
	{"seq": ["heavy", "strike"], "n": "Follow-up", "d": "Heavy, then Strike: +40% critical chance."},
]

func _ready() -> void:
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	spr_e = _mk_sprite()
	spr_p = _mk_sprite()
	vfx = load("res://scripts/vfx.gd").new()
	vfx.z_index = 3
	add_child(vfx)
	# thrown spears (scripts/spear_throw.gd), drawn over the fighters
	spear = SpearThrow.new()
	spear.b = self
	spear.z_index = 3
	add_child(spear)
	# painted ground bursts and waves play over the fighters (cracks stay under)
	gfx_front = Node2D.new()
	gfx_front.z_index = 4
	gfx_front.draw.connect(func():
		_draw_gfx(gfx_front, false)
		_draw_anims(gfx_front)
		_draw_jump_streaks(gfx_front)
		_draw_aim_line(gfx_front)
		wounds.draw_front(gfx_front))
	wounds = Wounds.new(self)
	add_child(gfx_front)
	float_layer = CanvasLayer.new()
	float_layer.layer = 5
	add_child(float_layer)
	var pl := CanvasLayer.new()
	pl.layer = 6
	add_child(pl)
	pad = load("res://scripts/battle_pad.gd").new()
	pad.set("battle", self)
	pl.add_child(pad)
	font = load("res://assets/fonts/alegreya_sans_medium.ttf")

## The hero's weapon shows its wear (dull, rusty, cracked when broken), and
## gleams once in the first duel after a repair.

var _shine_pending := false

## Every frame: keep the wear look on the hero's weapon sprite (the rig can
## rebuild its parts), and play the repair gleam once the rig is ready.
func _weapon_tick() -> void:
	if spr_p == null or spr_p.rig == null or not spr_p.rig.visible or Data.S == null or not spr_p.rig.parts.has("weapon"):
		return
	var w = Data.S["eq"].get("weapon")
	if w == null:
		return
	# the blade gets bloody once the foe is badly hurt (bone shards on bosses)
	if _live_stain == "" and not e.is_empty() and int(e["hp"]) < int(e["max"]) * 0.7:
		_live_stain = "bones" if bool(e.get("boss", false)) else "blood"
	var st := Data.weapon_state(w, _live_stain)
	var drawn: bool = spr_p.rig.set_weapon_state(st)
	_bloody = st == "blood"
	_bony = st == "bones"
	if _shine_pending:
		_shine_pending = false
		spr_p.rig.gleam_weapon(0.5)
		Sfx.play("gem")
		return
	if spr_p.rig._gleam_tw != null and spr_p.rig._gleam_tw.is_running():
		return
	if drawn and st in ["worn", "broken", "repaired"]:
		spr_p.rig.set_wear(1.0, false)   # the picture already shows it
	else:
		spr_p.rig.set_wear(float(Data.dur(w)) / Data.DUR_MAX, Data.broken(w) and not drawn)

## Blood on the hero's blade: it trickles down the edge, gathers at the tip as a
## swelling bead, falls as a teardrop, splashes in a little crown and leaves a
## puddle that soaks into the ground.
var _live_stain := ""
var _bloody := false
var drops: Array = []     # {s: run|hang|fall|land, k, p, vy, g, f0, side, t0}
var _drop_t := 0.0
const DRIP_RUN := 0.55    # seconds a trickle takes to reach the tip
const DRIP_HANG := 0.35   # the bead swells at the tip this long
const DRIP_G := 260.0     # fall gravity (game px/s², times the zoom)

## A point on the hero's blade: f 0 = the grip, 1 = the tip; side nudges it to an edge.
func _blade_pt(f: float, side := 0.0) -> Vector2:
	var rig = _rig_of(p)
	if rig == null:
		return _tip(p)
	var info: Dictionary = rig.parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var a0 := Vector2(sz.x * 0.5, 0.0) - pv
	var a1 := Vector2(sz.x * 0.5, sz.y) - pv
	var loc := a0 if a0.length() > a1.length() else a1
	var q := loc * f + Vector2(sz.x * 0.18 * side, 0.0)
	return to_local(spr_p.rig_point(spr.to_global(q)))

func _drip_tick(delta: float) -> void:
	_bone_tick(delta)
	if _bloody and not p.is_empty() and float(p["hp"]) > 0.0:
		_drop_t -= delta
		if _drop_t <= 0.0:
			_drop_t = randf_range(0.45, 0.9)
			drops.append({"s": "run", "k": 0.0, "f0": randf_range(0.35, 0.6), "side": [-1.0, 1.0].pick_random(),
				"p": Vector2.ZERO, "vy": 0.0, "g": 0.0, "t0": t})
	var z := maxf(1.0, roundf(_sc()))
	for d in drops:
		match String(d["s"]):
			"run":
				d["k"] = float(d["k"]) + delta / DRIP_RUN
				if float(d["k"]) >= 1.0:
					d["s"] = "hang"
					d["k"] = 0.0
			"hang":
				d["k"] = float(d["k"]) + delta / DRIP_HANG
				d["p"] = _tip(p)
				if float(d["k"]) >= 1.0:
					d["s"] = "fall"
					d["p"] = d["p"] + Vector2(0.0, 11.0 * z / 3.0)   # the bottom of the stretched bead
					d["g"] = _upos(p).y + randf_range(-3.0, 3.0) * z
					if d["p"].y >= float(d["g"]) - 2.0:
						d["dead"] = true
			"fall":
				d["vy"] = float(d["vy"]) + DRIP_G * z * delta
				d["p"] = d["p"] + Vector2(0.0, float(d["vy"]) * delta)
				if d["p"].y >= float(d["g"]):
					d["p"].y = float(d["g"])
					d["s"] = "land"
					d["t0"] = t
			"land":
				pass   # the puddle stays on the ground until the duel ends (Yahya)
	drops = drops.filter(func(x): return not x.has("dead"))
	# keep the newest puddles if a long duel leaves very many
	var landed := drops.filter(func(x): return String(x["s"]) == "land")
	if landed.size() > 80:
		var old: Dictionary = landed[0]
		drops.erase(old)

const BLOOD_D := Color("#4a050b")
const BLOOD_M := Color("#8e0e18")
const BLOOD_B := Color("#b81822")
const BLOOD_L := Color("#ff7468")

## A square game pixel at the current zoom.
func _bpx(ci: CanvasItem, q: Vector2, z: float, c: Color, w := 1.0, h := 1.0) -> void:
	ci.draw_rect(Rect2(q.x, q.y, z * w, z * h), c)

## Yahya's Gemini drop sheet: 12 frames of 14x21 (bead 0-3, fall 4-5, splash
## 6-8, puddle 9-11), drawn one sheet pixel per screen pixel.
const DRIP_TEX := preload("res://assets/art/fx/blood_drip.png")
const DRIP_FW := 14.0
const DRIP_FH := 21.0
const DRIP_GROUND := 18.0       # sheet row the splash and puddle sit on
const DRIP_FALL_BOT := [14.0, 17.0]

## Frame f with its sheet point (ax, ay) placed at q.
func _drip_frame(ci: CanvasItem, f: int, q: Vector2, ay: float, a := 1.0) -> void:
	var k := maxf(1.0, roundf(_sc())) / 3.0
	var pos := (q - Vector2(7.0, ay) * k).round()
	ci.draw_texture_rect_region(DRIP_TEX, Rect2(pos, Vector2(DRIP_FW, DRIP_FH) * k),
		Rect2(f * DRIP_FW, 0.0, DRIP_FW, DRIP_FH), Color(1, 1, 1, a))

func _paint_drops() -> void:
	var ci: CanvasItem = self
	var z := maxf(1.0, roundf(_sc()))
	for d in drops:
		# the splash plays on top; the puddle it leaves is drawn on the ground
		# under the fighters (_draw_puddles)
		if String(d["s"]) == "land" and t - float(d["t0"]) < 0.36:
			_drip_frame(ci, 6 + int((t - float(d["t0"])) / 0.12), d["p"], DRIP_GROUND)
	for d in drops:
		var st := String(d["s"])
		if st == "run":
			# a thin trickle growing along the blade edge toward the tip
			var f0 := float(d["f0"])
			var f1 := f0 + (1.0 - f0) * float(d["k"])
			var n := 10
			for i in n + 1:
				var f := lerpf(f0, f1, i / float(n))
				_bpx(ci, _blade_pt(f, float(d["side"])).round(), z, BLOOD_M if i < n else BLOOD_B)
		elif st == "hang":
			# the bead swells at the tip, then stretches before it lets go
			_drip_frame(ci, mini(3, int(float(d["k"]) * 4.0)), d["p"], 0.0)
		elif st == "fall":
			var fast := 1 if float(d["vy"]) > 90.0 * z else 0
			_drip_frame(ci, 4 + fast, d["p"], DRIP_FALL_BOT[fast])

## Puddles on the ground, under both fighters; they stay until the duel ends.
func _draw_puddles() -> void:
	for d in drops:
		if String(d["s"]) != "land":
			continue
		var lt := t - float(d["t0"])
		if lt >= 0.36:
			_drip_frame(self, 9 if lt < 0.6 else 10, d["p"], DRIP_GROUND)

## Bone shards (bone-crushing blade on bosses): they break off the blade with a
## puff of dust, tumble down, bounce on the ground and stay there until the duel
## ends. Yahya's Gemini sheet: 12 frames of 32x48 (break 0-1, tumble 2-5,
## bounce 6-8, resting pieces 9-11). Like the blood, drawn behind the fighters.
const BONE_TEX := preload("res://assets/art/fx/bone_shard.png")
const BONE_FW := 32.0
const BONE_FH := 48.0
const BONE_MID := [20.0, 25.0, 30.0, 34.0]   # centre row of tumble frames 2-5
const BONE_GROUND := 43.0
var _bony := false
var bones: Array = []      # {s: break|fall|land, p, vx, vy, g, t0, rest}
var _bone_t := 0.0

func _bone_tick(delta: float) -> void:
	if _bony and not p.is_empty() and float(p["hp"]) > 0.0:
		_bone_t -= delta
		if _bone_t <= 0.0:
			_bone_t = randf_range(0.7, 1.4)
			bones.append({"s": "break", "p": _blade_pt(randf_range(0.5, 0.95), [-1.0, 1.0].pick_random()),
				"vx": randf_range(-14.0, 14.0), "vy": randf_range(-30.0, -10.0), "g": 0.0, "t0": t,
				"rest": randi_range(9, 11), "flip": randf() < 0.5})
	var z := maxf(1.0, roundf(_sc()))
	for b in bones:
		match String(b["s"]):
			"break":
				if t - float(b["t0"]) > 0.2:
					b["s"] = "fall"
					b["t0"] = t
					b["g"] = _upos(p).y + randf_range(-3.0, 4.0) * z
			"fall":
				b["vy"] = float(b["vy"]) + DRIP_G * z * delta
				b["p"] = b["p"] + Vector2(float(b["vx"]) * z / 3.0, float(b["vy"])) * delta
				if b["p"].y >= float(b["g"]):
					b["p"].y = float(b["g"])
					b["s"] = "land"
					b["t0"] = t
	if bones.size() > 60:
		bones.remove_at(0)

func _bone_frame(f: int, q: Vector2, ay: float, flip := false) -> void:
	var k := maxf(1.0, roundf(_sc())) / 3.0
	var sz := Vector2(BONE_FW, BONE_FH) * k
	var pos := (q - Vector2(16.0, ay) * k).round()
	var dst := Rect2(pos, sz)
	if flip:
		dst = Rect2(pos + Vector2(sz.x, 0.0), Vector2(-sz.x, sz.y))
	draw_texture_rect_region(BONE_TEX, dst, Rect2(f * BONE_FW, 0.0, BONE_FW, BONE_FH))

func _draw_bones() -> void:
	for b in bones:
		var lt := t - float(b["t0"])
		var q: Vector2 = b["p"]
		var fl := bool(b["flip"])
		match String(b["s"]):
			"break":
				_bone_frame(0 if lt < 0.1 else 1, q, 8.0, fl)
			"fall":
				var f := int(lt / 0.07) % 4
				_bone_frame(2 + f, q, BONE_MID[f], fl)
			"land":
				if lt < 0.3:
					_bone_frame(6 + int(lt / 0.1), q, BONE_GROUND, fl)
				else:
					_bone_frame(int(b["rest"]), q, BONE_GROUND, fl)

func _weapon_look() -> void:
	var w = Data.S["eq"].get("weapon") if Data.S != null else null
	if w != null and bool(w.get("shine", false)):
		w.erase("shine")
		_shine_pending = true

func _mk_sprite() -> Puppet:
	var s := Puppet.new()
	s.z_index = 2
	add_child(s)
	return s

func show_battle(on: bool) -> void:
	active = on
	visible = on
	float_layer.visible = on
	pad.visible = on
	if on:
		cam.make_current()

# ---------------- setup ----------------
func start(foe: Dictionary) -> void:
	var s := Data.stats()
	var S = Data.S
	n = int(foe["stage"])
	turn_no = 1
	side_sign = 0.0
	clash_t = -100.0
	log_lines = ["Stage %d: %s blocks the road." % [n, foe["name"]]]
	p = _mk_unit({"name": S["name"], "cls": S["cls"], "hp": s["hp"], "atk": s["atk"], "def": s["def"], "crit": s["crit"],
		"cd": s["cd"], "leech": s["leech"], "skill": s["skill"], "guardB": s["guard"], "start": s["start"],
		"helm": S["eq"].get("helm") != null, "boss": false, "uq": s.get("uq", {}), "el": Data.weapon_el(), "cls2": Data.second_cls()}, "p")
	e = _mk_unit({"name": foe["name"], "cls": foe["cls"], "hp": foe["hp"], "atk": foe["atk"], "def": foe["def"],
		"crit": foe["crit"], "cd": 60, "leech": 0, "skill": 0, "guardB": 0, "start": 0, "helm": true, "boss": foe["boss"], "uq": {}, "arena": int(foe.get("arena", 0)), "el": String(foe.get("el", ""))}, "e")
	# the skill web (scripts/skill_web.gd): speed, healing and the class strike
	for k in ["spd", "hcd", "heal", "regen", "gheal", "save"]:
		p[k] = float(s.get(k, 0.0))
	p["sig"] = SkillWeb.strike()
	p["regen_t"] = 0.0
	p["saved"] = false
	Moves.prune()
	p["moves"] = Moves.equipped()
	# an Ascendant champion's trait (Moves.TRAITS)
	p["trait"] = Moves.champ()
	if p["trait"] == "sable":
		p["leech"] = float(p["leech"]) + 8.0
	# the leading commander's 3 passives (scripts/passives.gd): {kind: value}
	p["pas"] = Passives.battle()
	p["pas_hit"] = false
	p["pas_taken"] = false
	p["pas_rt"] = 0.0
	p["leech"] = float(p["leech"]) + float(p["pas"].get("leech", 0.0))
	p["heal"] = float(p.get("heal", 0.0)) + float(p["pas"].get("potion", 0.0))
	e["intent"] = ai_pick(e)
	# foes carry potions too (Yahya, Dec 18): one, two for a boss
	e["potions"] = 2 if e["boss"] else 1
	e["pot_t"] = 0.0
	stats = {"t0": t, "p": _stat0(), "e": _stat0()}
	busy = false
	over = false
	autopilot = false
	revived = false
	combo_now = ""
	vfx.fx.clear()
	shake = 0.0
	cam_kick = 0.0
	cam_actor = {}
	cam_rise = 0.0
	open_t = -100.0
	win_beat = 0
	Engine.time_scale = ts_base
	beams = []
	arrows.clear()
	spear.reset()
	sparks.clear()
	gfx.clear()
	anims.clear()
	for c in float_layer.get_children():
		c.queue_free()
	arena_ui = null
	hero_tex = Look.hero_texture()
	# online: the other player's own hero (look, gear, commander, weapon)
	var oh = foe.get("opp", {}).get("hero", {}) if bool(foe.get("online", false)) else {}
	# a story stage names its foe's character (StoryScene.apply_foe)
	var frig := String(e.get("rig", ""))
	if typeof(oh) == TYPE_DICTIONARY and not oh.is_empty():
		foe_tex = Look.opp_texture(String(e["cls"]), oh)
	elif frig != "" and Rig.has_rig(frig):
		foe_tex = Look.char_art(frig)
	else:
		foe_tex = Look.foe_art(String(e["cls"]))
	spr_p.set_texture(hero_tex)
	spr_e.set_texture(foe_tex)
	# commander ultimates (scripts/ultimate.gd): who fires one (2 red energy gems)
	var pw := VoiceLines.who()
	var ew := String(oh.get("cmdr", "")) if typeof(oh) == TYPE_DICTIONARY and not oh.is_empty() else frig
	p["ult"] = pw if Ultimate.has_ult(pw) else ""
	e["ult"] = ew if Ultimate.has_ult(ew) else ""
	for w in [p, e]:
		w["en_k"] = 1.0
		w["en_f"] = 0.0
	ult_freeze = false
	if ult_node != null and is_instance_valid(ult_node):
		ult_node.queue_free()
	ult_node = null
	pad.modulate.a = 1.0   # a cut that was cut short leaves the buttons see-through
	_weapon_look()
	_live_stain = ""
	_bloody = false
	_bony = false
	bones.clear()
	drops.clear()
	splats.clear()
	wounds.reset()
	var w0 = Data.S["eq"].get("weapon")
	if w0 != null:
		w0.erase("stain")   # a fresh duel starts with a wiped blade
	_layout()
	p["x"] = roundf(AW * 0.5 - VW * 0.24)
	p["y"] = GY + roundf(BAND * 0.45)
	e["x"] = roundf(AW * 0.5 + VW * 0.24)
	scroll = roundf(AW * 0.5 - VW * 0.5)
	e["y"] = p["y"]
	e["face"] = -1.0
	e["cd_until"] = t + 1.1 + float(p.get("pas", {}).get("foe_slow", 0.0))
	_build_hills()
	arena_mode = int(e.get("arena", 0)) > 0
	_net_start(foe)
	backdrop = Backdrops.pick(arena_mode)
	if backdrop.get("arena", false):
		Backdrops.arena_start()
	round_no = 1
	wins_p = 0
	wins_e = 0
	round_break = false
	fight_at = t
	_entry_said = false
	if arena_mode:
		var hc := String(p["cls"])
		if ARENA_ART and HeroIntro.has_intro(hc):
			# the hero's own entrance clip first, then the VS screen
			fight_at = t + 9999.0
			intro_on = true
			var lay := CanvasLayer.new()
			lay.layer = 20  # above the HUD (10), under settings and ads
			add_child(lay)
			var hi := HeroIntro.new()
			lay.add_child(hi)
			hi.setup(hc, String(p["name"]), font)
			hi.done.connect(func():
				lay.queue_free()
				intro_on = false
				fight_at = t + 2.6
				_arena_intro())
		else:
			fight_at = t + 2.6
			_arena_intro()
	else:
		_open_cam()
	# each duel ground has its own wind, blowing one way or the other
	Rig.wind = float(backdrop.get("wind", 0.2)) * (1.0 if randf() < 0.5 else -1.0)
	queue_redraw()
	changed.emit()

func _mk_unit(o: Dictionary, side: String) -> Dictionary:
	o["side"] = side
	o["max"] = int(o["hp"])
	o["hp"] = int(o["hp"])
	o["en"] = 2 + int(o["start"])
	o["guard"] = false
	o["immune"] = false
	o["brace"] = false
	o["buff"] = 0
	o["guard_t"] = 0.0
	o["immune_t"] = 0.0
	o["brace_t"] = 0.0
	o["buff_t"] = 0.0
	o["lunge"] = -100.0
	o["ld"] = 20.0
	o["flash"] = -100.0
	o["dead"] = -1.0
	o["kd"] = -100.0
	o["slide_t"] = -100.0
	o["jump_t"] = -100.0
	o["jatk"] = -100.0      # when Strike was pressed in the air (-100 = not yet)
	o["inv_until"] = -1.0
	o["kd_d"] = 1.0
	o["hits"] = 0
	o["warded"] = false
	o["second"] = false
	o["bleed"] = 0
	o["pain"] = 0.0
	o["pain_t"] = -1.0
	o["bleed_d"] = 0
	o["burn"] = 0
	o["burn_d"] = 0
	o["dot_t"] = 0.0
	o["en_t"] = 0.0
	o["critB"] = 0
	o["seq"] = []
	o["seq_t"] = -100.0
	o["cool"] = {}
	o["x"] = 0.0
	o["y"] = 0.0
	o["face"] = 1.0
	o["moving"] = false
	o["mv"] = {}
	o["mp"] = {}           # special move pose {"n", "t0", "d"} (scripts/moves.gd)
	o["dk"] = {}           # drinking a potion {"t0", "d", "hk", "healed", "net"} (_drink)
	o["trail"] = {}        # weapon tip trail during a move
	o["moves"] = []
	o["st"] = "move"       # foe only: move | wind | strike | recover
	o["st_t"] = 0.0
	o["act"] = ""
	o["wind"] = 0.6
	o["zones"] = []
	o["cd_until"] = 0.0
	if not o.has("el"):
		o["el"] = ""
	return o

## Screen size to game pixels, the ground line and how deep the walkable strip is.
func _layout() -> void:
	var vis := get_viewport().get_visible_rect().size
	# Yahya (Dec 17): the camera stands a little further back, so the
	# fighters are smaller next to the houses (180 game px tall, was 150)
	PS = clampf(round(minf(vis.x / 190.0, vis.y / VIEW_H)), 2.0, 5.0)
	VW = vis.x / PS
	AW = VW * 3.0
	VH = vis.y / PS
	GY = roundf(VH * GROUND_K)
	# the joystick and the buttons cover the bottom ~190 screen pixels
	BAND = clampf(VH - GY - 190.0 / PS - 2.0, 14.0, 60.0)

func _sc() -> float:
	return clampf(floor(minf(VH * 0.22 / 18.0, VW * 0.23 / 14.0)), 2.0, 6.0)

## The combo this move would finish for unit u ({} if none).
func combo_for(a: String, u: Dictionary = {}) -> Dictionary:
	if u.is_empty():
		u = p
	if u.is_empty():
		return {}
	var seq: Array = u.get("seq", [])
	for c in COMBOS:
		var need: Array = c["seq"]
		if need[need.size() - 1] != a or seq.size() < need.size() - 1:
			continue
		var ok := true
		for i in need.size() - 1:
			if seq[seq.size() - (need.size() - 1) + i] != need[i]:
				ok = false
				break
		if ok:
			return c
	return {}

func weakness_tip() -> String:
	var el: String = e.get("el", "")
	if el == "":
		return ""
	return "%s foe · weak to %s" % [Data.el_name(el), Data.el_name(Data.weak_to(el))]

func _build_hills() -> void:
	hills = []
	for x in 1200:
		hills.append([absf(sin(x * 0.035 + 0.0)) * 22.0 + sin(x * 0.11) * 3.0, absf(sin(x * 0.07 + 3.0)) * 10.0 + sin(x * 0.11 + 1.0) * 3.0])


# ---------------- AI and rules ----------------
func ai_pick(u: Dictionary) -> String:
	var r := randf()
	if u["en"] >= 4 and r < (0.6 if u["boss"] else 0.45):
		return "skill"
	if u["en"] >= 2 and r < 0.7:
		return "heavy" if randf() < 0.55 else "strike"
	if randf() < (0.35 if u["en"] < 2 else 0.15):
		return "guard"
	return "strike"

func _stat0() -> Dictionary:
	return {"dmg": 0, "potions": 0, "crits": 0, "hits": 0, "uses": {}}

## Count damage that side u dealt (u = the attacker's unit).
func _tally(u: Dictionary, d: int, crit := false) -> void:
	if d <= 0 or stats.is_empty():
		return
	var s: Dictionary = stats[String(u["side"])]
	s["dmg"] = int(s["dmg"]) + d
	if crit:
		s["crits"] = int(s["crits"]) + 1
	s["hits"] = int(s["hits"]) + 1

## Count one use of an action (strike, heavy, guard, skill, skill2, m1, m2, slide, jump, potion).
func _use(u: Dictionary, a: String) -> void:
	if stats.is_empty():
		return
	if not stats.has("t1"):
		stats["t1"] = t   # the duel time counts from the first action, not the intro
	var key := a
	if a == "m1" or a == "m2":
		key = "mv:" + String(move_of(a).get("id", a))
	var us: Dictionary = stats[String(u["side"])]["uses"]
	us[key] = int(us.get(key, 0)) + 1
	if a == "potion":
		stats[String(u["side"])]["potions"] = int(stats[String(u["side"])]["potions"]) + 1

## The duel's numbers for the result page: both sides, HP left and time.
func match_stats() -> Dictionary:
	var out := stats.duplicate(true)
	if out.is_empty():
		out = {"t0": t, "p": _stat0(), "e": _stat0()}
	out["secs"] = maxf(0.0, t - float(out.get("t1", out["t0"])))
	if arena_mode:
		out["rounds"] = [wins_p, wins_e]
	for sd in ["p", "e"]:
		var u: Dictionary = p if sd == "p" else e
		if not u.is_empty():
			out[sd]["hp"] = maxi(0, int(u["hp"]))
			out[sd]["max"] = int(u["max"])
			out[sd]["name"] = String(u["name"])
			out[sd]["cls"] = String(u["cls"])
	return out

func act_name(u: Dictionary, a: String) -> String:
	if a == "m1" or a == "m2":
		return String(move_of(a).get("n", "Move"))
	if a == "skill":
		return Data.CL[u["cls"]]["sk"]
	if a == "skill2":
		return Data.CL[String(u.get("cls2", u["cls"]))]["sk"] if String(u.get("cls2", "")) != "" else "Skill"
	return {"strike": "Strike", "heavy": "Heavy Blow", "guard": "Guard", "potion": "Potion"}[a]

func intent_tip() -> String:
	var a: String = e["intent"]
	if a == "heavy": return "A big hit is coming. Watch the wind-up and step away!"
	if a == "guard": return "They will guard. Build energy, then hit hard."
	if a == "strike": return "A quick attack. Watch the wind-up."
	return {"knight": "A long charge along the ground. Move up or down!", "infantry": "They will heal. Press the attack.",
		"spears": "A braced thrust, then they counter. Dodge, then wait.", "shooters": "Three arrows on your spot. Keep moving!",
		"armored": "A shield bash all around them. Back off!"}[e["cls"]]

func can_act(a: String) -> bool:
	if t < float(p.get("down_until", -1.0)):
		return false   # thrown on his back by a foe's ultimate
	if a == "throw":
		return spear.can_act()
	if spear.locked(a):
		return false   # the spear is out of the hand (Yahya): spear moves wait
	if a == "strike" and airborne() and not spear.armed(p):
		return false
	if a == "strike" and airborne():
		# Strike in the air: one air attack per jump
		return not over and p["hp"] > 0 and e["hp"] > 0 and float(p["jatk"]) < 0.0 and float(p.get("air_sk", -1.0)) < 0.0
	if a in AIR_SKILLS and airborne():
		# a skill in the air (Yahya): one per jump, not with an air strike
		if over or p["hp"] <= 0 or e["hp"] <= 0 or bool(p.get("jsk", false)) or float(p["jatk"]) >= 0.0:
			return false
		if float(p["cool"].get(a, 0.0)) > t:
			return false
		if a == "skill2" and String(p.get("cls2", "")) == "":
			return false
		if a == "m1" or a == "m2":
			var amv := move_of(a)
			return not amv.is_empty() and int(p["en"]) >= int(amv["cost"])
		return not COST.has(a) or int(p["en"]) >= int(COST[a])
	if busy or over or p.is_empty() or p["hp"] <= 0 or e["hp"] <= 0:
		return false
	if float(p["cool"].get(a, 0.0)) > t:
		return false
	if a == "jump" and not Moves.has_jump():
		return false
	if a == "skill2" and String(p.get("cls2", "")) == "":
		return false
	if a == "m1" or a == "m2":
		var mv := move_of(a)
		return not mv.is_empty() and int(p["en"]) >= int(mv["cost"])
	if COST.has(a) and int(p["en"]) < int(COST[a]):
		return false
	if a == "potion":
		return int(Data.S["potions"]) > 0 and p["hp"] < p["max"]
	return true

## How much of an action's cooldown is left, 1 = just used, 0 = ready.
func cool_frac(a: String) -> float:
	if p.is_empty():
		return 0.0
	var until := float(p["cool"].get(a, 0.0))
	if until <= t:
		return 0.0
	var cd := float(move_of(a).get("cd", 1.0)) if a == "m1" or a == "m2" else float(CD.get(a, 1.0))
	return clampf((until - t) / cd, 0.0, 1.0)

func _stance(u: Dictionary, a: String) -> void:
	match a:
		"heavy": u["en"] = int(u["en"]) - 2
		"guard":
			u["guard"] = true
			u["guard_t"] = t + 1.0
			u["gbtn"] = false
			if u["side"] == "p":
				# Yahya: the guard stays up while the button is held, and the
				# hero goes back to normal as soon as the finger lifts
				u["guard_t"] = t + GUARD_HOLD_MAX
				u["gbtn"] = true
				u["gstart"] = t
		"skill":
			if u["side"] == "p":
				Meta.track("skill")
			u["en"] = int(u["en"]) - 4
			if u["cls"] == "spears":
				u["guard"] = true
				u["gbtn"] = false
				u["brace"] = true
				u["guard_t"] = t + 1.8
				u["brace_t"] = t + 1.8
				_fx("shield", u)
			elif u["cls"] == "armored":
				u["immune"] = true
				u["immune_t"] = t + 1.8
				_fx("shield", u, {"c": "#f2b03a"})
			elif u["cls"] == "infantry":
				var h2 := mini(u["max"] - u["hp"], int(round(u["max"] * 0.3 * (1.0 + u["skill"] / 100.0))))
				u["hp"] += h2
				u["buff"] = 1
				u["buff_t"] = t + 6.0
				_float(u, "+%d" % h2, Color("#8fe08a"), true)
				_fx("heal", u)
				_fx("aura", u, {}, "chest")
				Sfx.play("heal")

func _offensive(u: Dictionary, a: String) -> bool:
	return a == "strike" or a == "heavy" or (a == "skill" and u["cls"] != "infantry")

## How far in front of itself a fighter can hit (game pixels).
func _reach(u: Dictionary) -> float:
	var sc := _sc()
	match String(u["cls"]):
		"shooters": return 999.0
		"spears": return 28.0 * sc
		"knight": return 25.0 * sc
	return 24.0 * sc  # just past BODY_GAP: fighters kept apart still hit

func _in_reach(a: Dictionary, tg: Dictionary, reach: float) -> bool:
	var dy := absf(float(tg["y"]) - float(a["y"]))
	if String(a["cls"]) == "shooters":
		return dy <= DEPTH_HIT + 4.0
	# a boss is bigger and is kept further away (see _separate): his blows and
	# the blows aimed at him reach that much further, or melee could never land
	if bool(a.get("boss", false)) or bool(tg.get("boss", false)):
		reach += BODY_GAP * 0.15 * _sc()
	return absf(float(tg["x"]) - float(a["x"])) <= reach + 2.0 * _sc() and dy <= DEPTH_HIT

func _gain(u: Dictionary, k: int) -> void:
	if k > 0 and String(u.get("ult", "")) != "":
		# each ultimate used fills the gems 10% slower (Yahya): carry the fraction
		var f := float(u.get("en_f", 0.0)) + float(k) * float(u.get("en_k", 1.0))
		k = int(floor(f))
		u["en_f"] = f - k
	u["en"] = clampi(int(u["en"]) + k, 0, _en_max(u))

## 5 energy gems; a commander with an ultimate has 2 red ones on top.
func _en_max(u: Dictionary) -> int:
	return 5 + (Ultimate.EN_RED if String(u.get("ult", "")) != "" else 0)

func _dmg(a: Dictionary, tg: Dictionary, mult: float, ignore_guard: bool) -> Dictionary:
	var d: float = a["atk"] * (1.3 if a["buff"] > 0 else 1.0) * mult * (HERO_DMG if a["side"] == "p" else 1.0) * 60.0 / (60.0 + tg["def"] * 1.5) * randf_range(0.9, 1.1)
	if Data.BEATS[a["cls"]] == tg["cls"]:
		d *= 1.3
	elif Data.BEATS[tg["cls"]] == a["cls"]:
		d *= 0.8
	var em := Data.elem_mult(String(a.get("el", "")), String(tg.get("el", "")))
	d *= em
	var crit: bool = randf() * 100.0 < a["crit"] + a.get("critB", 0)
	if crit:
		d *= 1.0 + a["cd"] / 100.0
	var au: Dictionary = a.get("uq", {})
	var tu: Dictionary = tg.get("uq", {})
	var note := ""
	if em > 1.0:
		note = "Weak!"
	elif em < 1.0:
		note = "Resist"
	a["hits"] += 1
	if au.has("overpower") and a["hits"] % 3 == 0:
		d *= 1.45
		note = "Overpower"
	if au.has("execute") and tg["hp"] < tg["max"] * 0.3:
		d *= 1.4
	if au.has("giant") and tg["boss"]:
		d *= 1.25
	if String(a.get("trait", "")) == "morvane" and tg["hp"] < tg["max"] * 0.5:
		d *= 1.25
	if String(tg.get("trait", "")) == "tharok":
		d *= 0.85
	# Pain Strike (spears' class strike): the foe takes more for 2 seconds
	if t < float(tg.get("pain_t", -1.0)):
		d *= 1.0 + float(tg["pain"]) / 100.0
	# commander passives (scripts/passives.gd)
	var ap: Dictionary = a.get("pas", {})
	var tp: Dictionary = tg.get("pas", {})
	if not ap.is_empty():
		if ap.has("low_hp_dmg") and a["hp"] < a["max"] * 0.5:
			d *= 1.0 + float(ap["low_hp_dmg"]) / 100.0
		if ap.has("first_hit") and not bool(a.get("pas_hit", true)):
			a["pas_hit"] = true
			d *= 1.0 + float(ap["first_hit"]) / 100.0
		if ap.has("execute") and tg["hp"] < tg["max"] * 0.3:
			d *= 1.0 + float(ap["execute"]) / 100.0
		if ap.has("every3") and a["hits"] % 3 == 0:
			d *= 1.0 + float(ap["every3"]) / 100.0
		if ap.has("vs_guard") and tg["guard"] and not ignore_guard:
			d *= 1.0 + float(ap["vs_guard"]) / 100.0
		if ap.has("crit") and not crit and randf() * 100.0 < float(ap["crit"]):
			crit = true
			d *= 1.0 + a["cd"] / 100.0
	if not tp.is_empty():
		if tp.has("first_taken") and not bool(tg.get("pas_taken", true)):
			tg["pas_taken"] = true
			d *= 1.0 - float(tp["first_taken"]) / 100.0
		if tp.has("low_hp_dr") and tg["hp"] < tg["max"] * 0.5:
			d *= 1.0 - float(tp["low_hp_dr"]) / 100.0
		if tp.has("dr"):
			d *= 1.0 - float(tp["dr"]) / 100.0
	var blocked: bool = tg["immune"]
	if tp.has("dodge") and not blocked and randf() * 100.0 < float(tp["dodge"]):
		blocked = true
		note = "Dodge"
	if tu.has("ward") and not tg["warded"]:
		tg["warded"] = true
		blocked = true
	if blocked:
		d = 0.0
	elif tg["guard"] and not ignore_guard:
		d *= maxf(0.12, 0.4 * (1.0 - tg["guardB"] / 100.0))
		_gain(tg, 2)
		note = "Guarded"
		if float(tg.get("gheal", 0.0)) > 0.0 and tg["hp"] > 0:
			var gh := mini(tg["max"] - tg["hp"], int(round(tg["max"] * float(tg["gheal"]) / 100.0)))
			if gh > 0:
				tg["hp"] += gh
				_float(tg, "+%d" % gh, Color("#8fe08a"), false)
	var di := 0 if blocked else maxi(1, int(round(d)))
	_tally(a, mini(di, maxi(0, int(tg["hp"]))), crit)
	tg["hp"] = maxi(0, tg["hp"] - di)
	if tg["hp"] <= 0 and float(tg.get("save", 0.0)) > 0.0 and not bool(tg.get("saved", true)):
		# Last Stand (skill web): once a duel, stay up and heal
		tg["saved"] = true
		tg["hp"] = 1 + int(round(tg["max"] * float(tg["save"]) / 100.0))
		_float(tg, "Last Stand", Color("#8fe08a"), true)
		_fx("heal", tg)
	if tg["hp"] <= 0 and tu.has("second") and not tg["second"]:
		tg["second"] = true
		tg["hp"] = 1
		_float(tg, "Second Wind", Color("#6fc3ff"), true)
	if a["leech"] > 0 and di > 0:
		var h := mini(a["max"] - a["hp"], int(round(di * a["leech"] / 100.0)))
		if h > 0:
			a["hp"] += h
	if di > 0 and crit and a["side"] == "p":
		Meta.track("crit")
	if di > 0 and crit:
		if au.has("fervor"):
			_gain(a, 1)
		if au.has("bleed"):
			tg["bleed"] = 3
			tg["bleed_d"] = maxi(1, int(round(di * 0.3)))
	# element effects (25% on any landed hit)
	var ael := String(a.get("el", ""))
	if di > 0 and ael != "" and tg["hp"] > 0 and randf() < 0.25:
		match ael:
			"fire":
				tg["burn"] = 3
				tg["burn_d"] = maxi(1, int(round(di * 0.15)))
				_float(tg, "Burn", Color(Data.ELEM["fire"]["c"]), false)
				_fx("flame", tg)
				if String(a["cls"]) == "shooters":
					# a fire arrow leaves flames on the ground: it burns longer
					tg["burn"] = 5
					_fx("flame", tg, {}, "feet")
			"ice":
				if tg["en"] > 0:
					tg["en"] -= 1
				_float(tg, "Chilled", Color(Data.ELEM["ice"]["c"]), false)
				_fx("frost", tg)
				if String(a["cls"]) == "shooters":
					# an ice arrow slows the foe: its next attack comes later
					tg["cd_until"] = maxf(float(tg.get("cd_until", 0.0)), t) + 0.8
					_float(tg, "Slowed", Color(Data.ELEM["ice"]["c"]), false)
			"lightning":
				var jolt := mini(tg["hp"], maxi(1, int(round(di * 0.3))))
				_tally(a, jolt)
				tg["hp"] -= jolt
				_float(tg, "Shock %d" % jolt, Color(Data.ELEM["lightning"]["c"]), false)
				_fx("bolt", tg)
				if String(a["cls"]) == "shooters" and tg["hp"] > 0:
					# a lightning arrow jumps: the bolt strikes a second time
					var j2 := mini(tg["hp"], maxi(1, int(round(di * 0.2))))
					_tally(a, j2)
					tg["hp"] -= j2
					_float(tg, "Chain %d" % j2, Color(Data.ELEM["lightning"]["c"]), false)
					_fx("bolt", tg, {}, "feet")
	if di > 0 and not ap.is_empty() and tg["hp"] > 0:
		if ap.has("drain") and int(tg["en"]) > 0 and randf() * 100.0 < float(ap["drain"]):
			tg["en"] = int(tg["en"]) - 1
		if ap.has("en_hit") and randf() * 100.0 < float(ap["en_hit"]):
			_gain(a, 1)
	if di > 0 and tp.has("thorns") and a["hp"] > 1:
		var pth := mini(a["hp"] - 1, maxi(1, int(round(di * float(tp["thorns"]) / 100.0))))
		_tally(tg, pth)
		a["hp"] -= pth
	if di > 0 and tu.has("thorns") and a["hp"] > 1:
		var th := mini(a["hp"] - 1, maxi(1, int(round(di * 0.2))))
		_tally(tg, th)
		a["hp"] -= th
		_float(a, "Thorns %d" % th, Color("#c58cff"), false)
	return {"d": di, "crit": crit, "note": note}

func _impact(tg: Dictionary, r: Dictionary, label := "") -> void:
	tg["flash"] = t
	if r["d"] == 0:
		_float(tg, "Blocked", Color("#f2b03a"), false)
		Sfx.play("block")
		var ba: Dictionary = p if tg["side"] == "e" else e
		if _clashes(ba, tg) and t - clash_t > 0.12:
			_clash_at(_tip(tg))
		_fx_on("block", ba, tg)
		return
	_spill(tg)
	if label == "" and String(r.get("note", "")) != "":
		label = String(r["note"])
	var txt := (label + " " if label != "" else "") + str(r["d"]) + ("!" if r["crit"] else "")
	# plain hits take a light tint of the attacker's element (fire/ice/lightning)
	var hcol := Color.WHITE
	var hit_by: Dictionary = p if tg["side"] == "e" else e
	var hel := String(hit_by.get("el", ""))
	if hel != "" and Data.ELEM.has(hel):
		hcol = Color.WHITE.lerp(Color(Data.ELEM[hel]["c"]), 0.55)
	# drawn digits: crit gold, else the attacker's element (fire/ice/lightning)
	var dstyle := "crit" if r["crit"] else (hel if hel in DigitData.ROWS else "normal")
	_float(tg, txt, Color("#f2b03a") if r["crit"] else hcol, r["crit"], dstyle)
	var pos := _upos(tg)
	var att: Dictionary = p if tg["side"] == "e" else e
	var wfx := _wfx(att)
	var spc := Treasury.fx_hit(wfx) if wfx != "" else Color("#ffe0c0")
	var ael := String(att.get("el", ""))
	var scol: String = Data.ELEM[ael]["c"] if ael != "" else ("#" + spc.to_html(false) if wfx != "" else "#ffffff")
	# Yahya's Gemini art: a slash arc across the target, then blood (bones on bosses)
	var face := float(att["face"])
	_slash_fx(att, tg, pos, Color(scol))
	_bleed(tg, pos, face, bool(r["crit"]))
	_fx_on("hit", att, tg)
	if r["crit"]:
		_fx_on("crit", att, tg)
	if r["crit"]:
		_fx("burst", tg, {"c": "#ffd24a"})
	if cur_act == "heavy" or (cur_act == "skill" and att["cls"] == "armored"):
		_fx("ring", tg, {}, "feet")
	Sfx.play("crit" if r["crit"] else "hit_" + _wkind(att))
	# an imbued weapon adds its element, and the one hit cries out now and then
	if ael != "":
		Sfx.play({"fire": "fire", "ice": "ice", "lightning": "thunder"}.get(ael, ""))
	if tg["hp"] > 0 and (r["crit"] or randf() < 0.35):
		_snd_at("grunt", 0.05)
	# weight scales with the blow: a share of the target's life decides the
	# freeze, the shove back, the camera punch and the reaction
	var frac := clampf(float(r["d"]) / maxf(1.0, float(tg["max"])), 0.0, 1.0)
	var heavy: bool = bool(r["crit"]) or frac > 0.12 or (att == p and (cur_act == "heavy" or combo_now != ""))
	if heavy:
		_fx_on("heavy", att, tg)
	shake = maxf(shake, (5.0 if r["crit"] else 2.5) + frac * 10.0)
	if r["crit"] or frac > 0.12:
		Backdrops.cheer(0.7 if r["crit"] else 0.4)
	var dir := _dir_to(att, tg)
	punch = Vector2(dir * (3.0 if heavy else 1.2), 0.0)
	# Yahya: a skill or move that lands drops the foe to one knee, then he stands
	var skill_hit: bool = att == p and cur_act in ["skill", "skill2", "move"]
	if heavy or skill_hit:
		var kneeling: bool = tg.get("hk", false) and t - float(tg.get("hh", -100.0)) < STAG_T * 0.8
		if not kneeling:
			# a multi-hit move keeps him down instead of restarting the fall
			tg["hh"] = t
			# a crushing blow drops the foe to one knee for a beat
			# Yahya: only a skill brings the body down; plain blows (even crits) just stagger
			tg["hk"] = tg["side"] == "e" and tg["hp"] > 0 and skill_hit
		cam_kick = maxf(cam_kick, 0.05 + (0.03 if r["crit"] else 0.0))
		cam_focus = Vector2(pos.x, pos.y - 12.0 * pos.z)
	# phone buzz on heavy blows only; a blow on the hero is felt harder
	if heavy and tg["hp"] > 0:
		var hurt_me: bool = tg == p
		Data.buzz(int(25.0 + frac * 90.0 + (20.0 if r["crit"] else 0.0) + (25.0 if hurt_me else 0.0)), 1.0 if hurt_me or r["crit"] else 0.6)
	if tg["hp"] > 0:
		if heavy or frac > 0.06:
			_hitstop(clampf(0.03 + frac * 0.35 + (0.03 if r["crit"] else 0.0), 0.03, 0.12))
		if skill_hit and (tg["mv"] as Dictionary).is_empty() and t - float(tg.get("kb_t", -9.0)) > 0.25:
			_skill_shove(tg, dir, frac)
		elif (tg["mv"] as Dictionary).is_empty() and not tg["boss"]:
			var push := 3.0 + frac * 40.0 + (9.0 if heavy else 0.0)
			_move_to(tg, Vector2(float(tg["x"]) + dir * push, float(tg["y"])), 0.26 if heavy else 0.14)
			if heavy:
				_dust(tg, -dir, 7)
		elif (tg["mv"] as Dictionary).is_empty():
			_move_to(tg, Vector2(float(tg["x"]) + dir * (2.0 + frac * 12.0), float(tg["y"])), 0.14)
	_net_hold(tg)
	if tg["hp"] <= 0 and tg["dead"] < 0.0:
		tg["dead"] = t
		Sfx.play("roar" if tg["boss"] else "death")
		# weapon clatters out of the hands, then the body hits the ground
		# (sword fighters kneel first, the others go straight down on their back)
		_snd_at("drop", 0.25)
		_snd_at("fall", 0.7 if _wkind(tg) == "sword" else 0.4)
		_fx("smoke", tg)
		_fx_on("kill", att, tg)
		_slowmo()
	changed.emit()
	_check_end()

## Yahya: a skill that lands shoves the foe back a little, his feet skidding
## through the floor and pushing its soil up (grass, sand, dirt, stone, snow).
## Multi-hit moves shove on the first blow only (kb_t), bosses half as far.
const SHOVE_SKILL := 24.0
const SHOVE_T := 0.9      # the crouched skid pose (rig "shoved")
func _skill_shove(tg: Dictionary, dir: float, frac: float) -> void:
	tg["kb_t"] = t
	tg["sk"] = t
	var push := (SHOVE_SKILL + frac * 30.0) * (0.5 if tg["boss"] else 1.0)
	_move_to(tg, Vector2(float(tg["x"]) + dir * push, float(tg["y"])), 0.42)
	_skid(tg, dir)

## The skid under sliding feet: Yahya's Gemini strip for this floor
## (assets/art/fx/skid_<floor>.png, 8 frames left to right, soil thrown the
## way the body slides, feet at the bottom middle) when it exists, plus
## clods of the floor's own colours.
const SKID_SIZE := 26.0
func _skid(tg: Dictionary, dir: float) -> void:
	var f3 := _upos(tg)
	var feet := Vector2(f3.x, f3.y)
	var path := "res://assets/art/fx/skid_%s.png" % _mat()
	if SkillFx.tex(path) != null:
		var d := {"p": path, "n": 8, "fps": 16, "size": SKID_SIZE, "x": 0.0, "y": SKID_SIZE * 0.5, "blend": "mix"}
		var spr := SkillFx.play(self, d, feet, _sc(), dir, 3)
		if spr != null:
			# the soil stays under the sliding feet
			var off := spr.position - feet
			spr.create_tween().tween_method(func(_v: float):
				if is_instance_valid(spr):
					var q := _upos(tg)
					spr.position = Vector2(q.x, q.y) + off, 0.0, 1.0, 0.44)
	var gd := _ground()
	var bits: Array = gd["bits"]
	for i in 10:
		sparks.append({"p": Vector2(feet.x + randf_range(-3, 3), feet.y - 1.0), "v": Vector2(dir * randf_range(0.6, 2.0), randf_range(-1.2, -0.3)), "l": randi_range(14, 26), "c": Color(gd["dust"][i % 2])})
	for i in 4:
		sparks.append({"p": Vector2(feet.x + randf_range(-2, 2), feet.y - 1.0), "v": Vector2(dir * randf_range(0.8, 2.2), randf_range(-2.2, -1.0)), "l": randi_range(18, 28), "c": Color(bits[i % bits.size()]), "s": 2})

## Which blow of a sword chain the unit's rig plays next (0 chop, 1 rising
## slash, 2 jump smash, 3 charged thrust). Returns it, or -1 without a sword rig.
func _set_swing(u: Dictionary, n: int) -> int:
	var s: Puppet = spr_p if u["side"] == "p" else spr_e
	if s == null or s.rig == null or not s.has_rig() or s.rig.kind != "sword" or s.rig.sig != "":
		return -1
	s.rig.swing = n
	return n

## The arena is wider than the screen: the camera pans to keep both
## fighters in view (the one doing a skill leads), so nobody is pinned
## against a wall at the screen's edge.
func _scroll_tick(delta: float, acting: bool) -> void:
	if p.is_empty():
		return
	var mid := (float(p["x"]) + float(e["x"])) * 0.5
	if acting:
		mid = lerpf(mid, float(cam_actor["x"]), 0.5)
	elif float(p.get("lift", 0.0)) > 1.0:
		# up in a jump: the camera goes with the hero
		mid = lerpf(mid, float(p["x"]), 0.5)
		acting = true
	var want := clampf(mid - VW * 0.5, 0.0, AW - VW)
	var k := 1.0 - exp(-delta * (5.0 if acting else 3.0))
	scroll = lerpf(scroll, want, k)

# ---------------- Arena rounds ----------------
## The round clock ran out: whoever has more of their life left takes it.
func _round_timeout() -> void:
	var fp := float(p["hp"]) / maxf(1.0, float(p["max"]))
	var fe := float(e["hp"]) / maxf(1.0, float(e["max"]))
	if net:
		if net_time_sent == round_no:
			return
		net_time_sent = round_no
		_banner("TIME!", Color("#ffd24a"), 0.9)
		if net_host:
			Online.send_ko("me" if fp < fe else "you", round_no)
		return
	if fp >= fe:
		e["hp"] = 0
	else:
		p["hp"] = 0
	_banner("TIME!", Color("#ffd24a"), 0.9)
	_check_end()

## A round is decided but not the duel: a pause, both fighters back to full
## life on their marks, then the next round's banner.
func _next_round(won: bool) -> void:
	round_break = true
	e["zones"] = []
	e["st"] = "recover"
	spear.reset()   # thrown spears are back in hand for the next round
	await _wait(0.5)
	_banner("ROUND WON" if won else "ROUND LOST", Color("#ffd24a") if won else Color("#ff6a5a"), 1.2)
	_arena_pips()
	await _wait(1.6)
	round_no += 1
	net_decided = false
	net_acts.clear()
	for u in [p, e]:
		u["hp"] = int(u["max"])
		u["dead"] = -1.0
		u["mv"] = {}
		u["bleed"] = 0
		u["burn"] = 0
		u["en"] = 2 + int(u["start"])
		u["cool"] = {}
		u["guard"] = false
		u["hh"] = -100.0
		u["hk"] = false
		u["sk"] = -100.0
	p["x"] = roundf(scroll + VW * 0.26)
	e["x"] = roundf(scroll + VW * 0.74)
	p["y"] = GY + roundf(BAND * 0.45)
	e["y"] = p["y"]
	p["face"] = 1.0
	e["face"] = -1.0
	e["st"] = "move"
	e["cd_until"] = t + 1.6
	kill_flash = -100.0
	Engine.time_scale = ts_base
	_banner("ROUND %d" % round_no, Color("#fff1cf"), 0.9)
	fight_at = t + 1.2
	round_break = false
	changed.emit()
	await _wait(1.0)
	_banner("FIGHT!", Color("#ffd24a"), 0.6)

## Screen-space arena overlay (round pips, clock, banners) on the float layer.
func _arena_layer() -> Control:
	if arena_ui == null or not is_instance_valid(arena_ui):
		arena_ui = Control.new()
		arena_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arena_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		float_layer.add_child(arena_ui)
		arena_ui.draw.connect(_draw_arena_ui)
	return arena_ui

## Yahya's landscape Arena entrance (Gemini art): the gate opens on the
## sand, the hero walks out of the light towards us, then the VS screen.
const GATE_ART := "res://assets/art/ui/arena_gate.jpg"
const GATE_T := 2.0
func _gate_intro(lay: CanvasLayer, then: Callable) -> void:
	var vs := get_viewport().get_visible_rect().size
	var g := Control.new()
	g.size = vs
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	lay.add_child(g)
	var tex: Texture2D = load(GATE_ART)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = vs
	bg.pivot_offset = vs * 0.5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(bg)
	var hero := TextureRect.new()
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero_tex != null:
		hero.texture = hero_tex
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_SCALE
		var h1 := vs.y * 0.86
		var w1 := h1 * float(hero_tex.get_width()) / float(hero_tex.get_height())
		hero.size = Vector2(w1, h1)
		hero.pivot_offset = Vector2(w1 * 0.5, h1)          # grow from the feet
		hero.position = Vector2(vs.x * 0.5 - w1 * 0.5, vs.y * 0.68 - h1)  # feet in the gate
		hero.scale = Vector2(0.28, 0.28)
		hero.modulate = Color(0.25, 0.2, 0.15, 0.0)          # a dark shape in the light first
	g.add_child(hero)
	var done := false
	var finish := func():
		if done or not is_instance_valid(g):
			return
		done = true
		var tf := create_tween()
		tf.tween_property(g, "modulate:a", 0.0, 0.25)
		tf.tween_callback(g.queue_free)
		then.call()
	g.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			finish.call())
	Sfx.play("horn")
	var tw := g.create_tween()
	tw.set_parallel(true)
	bg.scale = Vector2(1.08, 1.08)
	tw.tween_property(bg, "scale", Vector2.ONE, GATE_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero, "modulate:a", 1.0, 0.35)
	tw.tween_property(hero, "modulate", Color.WHITE, GATE_T * 0.7).set_delay(0.2)
	tw.tween_property(hero, "scale", Vector2.ONE, GATE_T * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(hero, "position:y", hero.position.y + vs.y * 0.3, GATE_T * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_interval(0.25)
	tw.chain().tween_callback(finish)

## What the VS screen shows for one fighter: picture, name, class, Power, Level.
func _vs_info(u: Dictionary, hero: bool) -> Dictionary:
	var pw: int
	var lv: int
	if hero and Data.S != null:
		pw = Data.power()
		lv = int(Data.S.get("lvl", 1))
	else:
		pw = int(u.get("max", u.get("hp", 0))) + int(u.get("atk", 0)) * 6 + int(u.get("def", 0)) * 4 + int(u.get("crit", 0)) * 5
		lv = maxi(1, int(u.get("stage", 1)))
	return {"name": String(u.get("name", "")), "cls": String(u.get("cls", "")),
		"cls_name": String(Data.CL.get(String(u.get("cls", "")), {}).get("n", "")),
		"tex": hero_tex if hero else foe_tex, "power": pw, "lvl": lv}

func _arena_pips() -> void:
	_arena_layer().queue_redraw()

## Yahya (Dec 17): the face always looks at the foe, the neck turning to aim
## (up at a foe in the air, down from a jump); no aim while the fighter has
## turned his back, is down, or the duel is over. The rig adds it on top of
## the pose within a small range, so the head never leaves the collar.
func _aim_head(u: Dictionary, other: Dictionary, s: Puppet, delta: float) -> void:
	var rg = s.get("rig")
	if rg == null:
		return
	var to := float(other["x"]) - float(u["x"])
	var facing := absf(to) < 2.0 or signf(to) == signf(float(u["face"]))
	var down := t - float(u.get("kd", -100.0)) < float(u.get("kd_d", 0.0))
	var on: bool = facing and not down and int(u["hp"]) > 0 and int(other["hp"]) > 0 and not over
	var sc := _sc()
	# head heights: the ground spot minus the jump, eyes ~30 game px up at scale 1
	var my := float(u["y"]) - float(u.get("lift", 0.0)) - 30.0 * sc
	var oy := float(other["y"]) - float(other.get("lift", 0.0)) - 30.0 * sc
	var want := atan2(oy - my, maxf(absf(to), 8.0 * sc))
	var k := 1.0 - exp(-minf(delta, 0.05) * 9.0)
	u["look"] = lerpf(float(u.get("look", 0.0)), want, k)
	u["look_w"] = move_toward(float(u.get("look_w", 0.0)), 1.0 if on else 0.0, minf(delta, 0.05) * 5.0)
	rg.set("look", float(u["look"]))
	rg.set("look_w", float(u["look_w"]))
	# a headshot snaps the head back, then it eases forward again
	var hs := t - float(u.get("hs_t", -100.0))
	rg.set("head_kick", -HEAD_KICK * pow(1.0 - hs / 0.55, 2.0) if hs >= 0.0 and hs < 0.55 else 0.0)
	_aim_pose(u, other, rg, delta)
	_sync_stuck(u, s)

## The opening shot: 1 - OPEN_PULL at its start, easing in to 1 (normal).
func open_zoom() -> float:
	var u := (t - open_t) / OPEN_T
	if u >= 1.0 or u < 0.0:
		return 1.0
	var e2 := 1.0 - pow(1.0 - u, 3.0)   # quick at first, settling softly
	return 1.0 - OPEN_PULL * (1.0 - e2)

## Start the opening shot; the fighters wait until the camera has settled.
func _open_cam() -> void:
	open_t = t
	cam_rise = 0.0
	if not p.is_empty():
		p["face"] = 1.0
		e["face"] = -1.0
	fight_at = maxf(fight_at, t + OPEN_T * 0.8)

## The VS intro: both names slide in from the sides, a big VS pops between.
func _arena_intro() -> void:
	var vsz := get_viewport().get_visible_rect().size
	if vsz.x > vsz.y:
		# landscape: the code-drawn VS screen with names, pictures, Power and
		# Level meters (scripts/vs_land.gd), until Yahya's landscape art is in
		fight_at = t + 9999.0
		var ll := CanvasLayer.new()
		ll.layer = 20
		add_child(ll)
		var vl2 := VsLand.new()
		ll.add_child(vl2)
		vl2.visible = false
		var show_vs := func():
			if is_instance_valid(vl2):
				vl2.visible = true
				vl2.setup(_vs_info(p, true), _vs_info(e, false), font)
		if ResourceLoader.exists(GATE_ART):
			_gate_intro(ll, show_vs)
		else:
			show_vs.call()
		vl2.done.connect(func():
			ll.queue_free()
			if not active or not arena_mode:
				return
			fight_at = t + 1.3
			_open_cam()
			_banner("ROUND 1", Color("#fff1cf"), 0.35)
			await get_tree().create_timer(0.5).timeout
			if active and arena_mode and round_no == 1:
				_banner("FIGHT!", Color("#ffd24a"), 0.5))
		return
	if ARENA_ART and VsScreen.has_art():
		# Yahya's drawn VS screen: halves slam in, fighters and names, then the rounds
		var vl := CanvasLayer.new()
		vl.layer = 20
		add_child(vl)
		var v := VsScreen.new()
		vl.add_child(v)
		var face := ""
		if Data.S != null and Data.S.get("look") is Dictionary:
			face = String((Data.S["look"] as Dictionary).get("face", ""))
		v.setup(String(p["name"]), String(p["cls"]), face, String(e["name"]), String(e["cls"]), font)
		v.done.connect(func():
			vl.queue_free()
			if not active or not arena_mode:
				return
			_banner("ROUND 1", Color("#fff1cf"), 0.35)
			await get_tree().create_timer(0.5).timeout
			if active and arena_mode and round_no == 1:
				_banner("FIGHT!", Color("#ffd24a"), 0.5))
		return
	var lay := _arena_layer()
	var vs := get_viewport().get_visible_rect().size
	var cy := vs.y * 0.3
	var mk := func(txt: String, col: Color, size: int) -> Label:
		var l := Label.new()
		l.text = txt
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_outline_color", Color("#0b0e14"))
		l.add_theme_constant_override("outline_size", 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(vs.x, 40)
		lay.add_child(l)
		return l
	var a: Label = mk.call(String(p["name"]), Color("#8fd0ff"), 26)
	var b: Label = mk.call(String(e["name"]), Color("#ff8a7a"), 26)
	var v: Label = mk.call("VS", Color("#ffd24a"), 54)
	a.position = Vector2(-vs.x, cy - 54)
	b.position = Vector2(vs.x, cy + 40)
	v.position = Vector2(0, cy - 12)
	v.pivot_offset = Vector2(vs.x * 0.5, 30)
	v.scale = Vector2(3, 3)
	v.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(a, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "scale", Vector2.ONE, 0.3).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "modulate:a", 1.0, 0.15).set_delay(0.3)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_callback(func():
		Sfx.play("crit")
		shake = maxf(shake, 4.0))
	tw.chain().set_parallel(true)
	for l in [a, b, v]:
		tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func():
		for l in [a, b, v]:
			l.queue_free()
		_banner("ROUND 1", Color("#fff1cf"), 0.6))
	await get_tree().create_timer(2.2).timeout
	if active and arena_mode and round_no == 1:
		_banner("FIGHT!", Color("#ffd24a"), 0.5)

## A big centred word that pops in and fades (ROUND 2, FIGHT!, TIME!).
func _banner(txt: String, col: Color, hold: float) -> void:
	# Yahya's drawn words take over ROUND n and FIGHT!
	if txt.begins_with("ROUND ") and txt.substr(6).is_valid_int() and ResourceLoader.exists("res://assets/art/ui/round_%s.png" % txt.substr(6)):
		_round_art(int(txt.substr(6)), hold)
		return
	if txt == "FIGHT!" and ResourceLoader.exists("res://assets/art/ui/fight.png"):
		_fight_art(hold)
		return
	var lay := _arena_layer()
	var vs := get_viewport().get_visible_rect().size
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 46)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#0b0e14"))
	l.add_theme_constant_override("outline_size", 9)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(vs.x, 60)
	l.position = Vector2(0, vs.y * 0.3)
	l.pivot_offset = Vector2(vs.x * 0.5, 30)
	l.scale = Vector2(2.2, 2.2)
	l.modulate.a = 0.0
	lay.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.12)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(l.queue_free)

func _art_rect(path: String, w: float) -> TextureRect:
	var tex: Texture2D = load(path)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(w, w * float(tex.get_height()) / float(tex.get_width()))
	r.pivot_offset = r.size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_layer().add_child(r)
	return r

## ROUND slides in from the left, its gold numeral slams down beside it.
func _round_art(n: int, hold: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var word := _art_rect("res://assets/art/ui/round_word.png", minf(vs.x * 0.58, 260.0))
	var num := _art_rect("res://assets/art/ui/round_%d.png" % n, 0.0)
	var nh := word.size.y * 1.5
	var nt: Texture2D = num.texture
	num.size = Vector2(nh * float(nt.get_width()) / float(nt.get_height()), nh)
	num.pivot_offset = num.size * 0.5
	var gap := 8.0
	var x0 := (vs.x - word.size.x - gap - num.size.x) * 0.5
	var cy := vs.y * 0.33
	word.position = Vector2(-word.size.x, cy - word.size.y * 0.5)
	num.position = Vector2(x0 + word.size.x + gap, cy - num.size.y * 0.5)
	num.scale = Vector2(3.0, 3.0)
	num.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(word, "position:x", x0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.chain().tween_property(num, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(num, "modulate:a", 1.0, 0.1)
	tw.chain().tween_callback(func():
		Sfx.play("block")
		shake = maxf(shake, 3.0))
	tw.chain().tween_interval(hold)
	tw.chain().set_parallel(true)
	tw.tween_property(word, "modulate:a", 0.0, 0.22)
	tw.tween_property(num, "modulate:a", 0.0, 0.22)
	tw.tween_property(word, "position:x", x0 - 30.0, 0.22)
	tw.chain().tween_callback(func():
		word.queue_free()
		num.queue_free())

## FIGHT! crashes onto the screen with a shake, then bursts outward and fades.
func _fight_art(hold: float) -> void:
	Sfx.play("horn")
	if not e.is_empty() and e["boss"]:
		_snd_at("roar", 0.6)
	var vs := get_viewport().get_visible_rect().size
	var f := _art_rect("res://assets/art/ui/fight.png", minf(vs.x * 0.86, 380.0))
	f.position = Vector2((vs.x - f.size.x) * 0.5, vs.y * 0.33 - f.size.y * 0.5)
	f.scale = Vector2(2.6, 2.6)
	f.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(f, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(f, "modulate:a", 1.0, 0.1)
	tw.chain().tween_callback(func():
		Sfx.play("crit")
		shake = maxf(shake, 7.0))
	tw.chain().tween_property(f, "scale", Vector2(1.06, 1.06), 0.08)
	tw.chain().tween_property(f, "scale", Vector2.ONE, 0.1)
	tw.chain().tween_interval(hold)
	tw.chain().set_parallel(true)
	tw.tween_property(f, "scale", Vector2(1.35, 1.35), 0.22)
	tw.tween_property(f, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(f.queue_free)

## Round pips under the menu button and the round clock.
func _draw_arena_ui() -> void:
	# a redraw queued on the old layer can still arrive after a new duel cleared it
	if not arena_mode or p.is_empty() or arena_ui == null or not is_instance_valid(arena_ui):
		return
	var vs := get_viewport().get_visible_rect().size
	var cx := vs.x * 0.5
	# landscape: right under the pause coin, clear of the tip line (Yahya)
	var y := 66.0 if vs.x > vs.y else 104.0
	var left := ROUND_T if t < fight_at else maxf(0.0, ROUND_T - (t - fight_at))
	var txt := "%d" % int(ceil(left))
	var col := Color("#ff6a5a") if left <= 10.0 else Color("#fff1cf")
	var tfs := 24 if vs.x > vs.y else 20
	arena_ui.draw_string_outline(font, Vector2(cx - 40, y + 18), txt, HORIZONTAL_ALIGNMENT_CENTER, 80, tfs, 6, Color("#0b0e14"))
	arena_ui.draw_string(font, Vector2(cx - 40, y + 18), txt, HORIZONTAL_ALIGNMENT_CENTER, 80, tfs, col)
	for i in ROUNDS_TO_WIN:
		var lp := Vector2(cx - 30 - i * 12, y + 10)
		var rp := Vector2(cx + 30 + i * 12, y + 10)
		arena_ui.draw_circle(lp, 4.5, Color("#0b0e14"))
		arena_ui.draw_circle(rp, 4.5, Color("#0b0e14"))
		arena_ui.draw_circle(lp, 3.2, Color("#ffd24a") if wins_p > i else Color("#4a3a2a"))
		arena_ui.draw_circle(rp, 3.2, Color("#ffd24a") if wins_e > i else Color("#4a3a2a"))

## What the ground of this duel is made of (Yahya: a hit on the ground looks
## like the ground it lands on). Backdrops.LIST "mat"; boss dungeons are stone.
const GROUND := {
	"grass": {"pal": "g_grass", "dust": ["#9a8a5c", "#6a5c3c"], "bits": ["#6fb444", "#3f7a2a", "#6b4a2a"], "crack": "#3b2a18", "glow": "#e9d48a", "puff": 1.0},
	"sand": {"pal": "g_sand", "dust": ["#e6b980", "#c48a58"], "bits": ["#f0c890", "#b5794a"], "crack": "#8a5a34", "glow": "#ffe2a8", "puff": 1.8},
	"dirt": {"pal": "g_dirt", "dust": ["#c9a878", "#8f7656"], "bits": ["#e0b24a", "#8f6a3a", "#5a3e22"], "crack": "#4a3018", "glow": "#ffd27a", "puff": 1.2},
	"stone": {"pal": "g_stone", "dust": ["#b4afb4", "#76727a"], "bits": ["#d2ced2", "#8a868c", "#5a565c"], "crack": "#26242a", "glow": "#fff2c0", "puff": 0.8, "sparks": true},
	"snow": {"pal": "g_snow", "dust": ["#f4f8ff", "#c8d6ee"], "bits": ["#ffffff", "#dce8ff", "#a8c4f0"], "crack": "#6f86b8", "glow": "#e8f4ff", "puff": 1.6},
}
func _mat() -> String:
	if bool(e.get("boss", false)) or backdrop.is_empty():
		return "stone"
	var m := String(backdrop.get("mat", "dirt"))
	return m if GROUND.has(m) else "dirt"

func _ground() -> Dictionary:
	return GROUND[_mat()]

## Ground FX strips painted by Yahya in Gemini (tools/cut_ground_fx.py), one per
## floor: 6 frames a row, row 0 impact burst, 1 ground wave rolling right,
## 2 crack. 2x art (GFX_CELL px a frame) drawn at half the game scale.
const GFX_CELL := Vector2(76, 56)
const GFX_CRACK_Y := 44.0
var gfx: Array = []

## Battle effects painted by Yahya in Gemini: one row of n frames of w x h art
## pixels (tools/fx_sheet_from_gemini.py), drawn in front of the fighters at
## k * _sc() screen px per art pixel.
const FX_SHEETS := {
	"clash": {"tex": preload("res://assets/art/fx/clash_sparks.png"), "n": 8, "w": 54.0, "h": 54.0, "fps": 20.0, "k": 0.5},
	# spurts to the right from (ax, ay); flipped for blows from the right
	"blood": {"tex": preload("res://assets/art/fx/blood_spray.png"), "n": 8, "w": 100.0, "h": 100.0, "fps": 18.0, "k": 0.28, "ax": 12.0, "ay": 47.0},
	"bones": {"tex": preload("res://assets/art/fx/bone_burst.png"), "n": 8, "w": 60.0, "h": 60.0, "fps": 16.0, "k": 0.35},
	# white-silver arc, tinted by the attacker's element or weapon effect
	"slash": {"tex": preload("res://assets/art/fx/slash_arc.png"), "n": 6, "w": 104.0, "h": 78.0, "fps": 20.0, "k": 0.26},
	# the jump (Yahya's Gemini sheets, Dec 17): take-off dust and wind lines
	# and the landing shockwave sit on the ground line (ay); the rising
	# streaks wrap the body (kx widens them so the body fits in their empty
	# middle). Yahya dropped the crosshair-like air-skill flash.
	"jump_up": {"tex": preload("res://assets/art/fx/jump_takeoff.png"), "n": 8, "w": 64.0, "h": 80.0, "fps": 16.0, "k": 0.5, "ay": 75.0},
	"jump_land": {"tex": preload("res://assets/art/fx/jump_land.png"), "n": 8, "w": 64.0, "h": 30.0, "fps": 15.0, "k": 0.66, "ay": 25.0},
	# the potion (Yahya's Gemini sheets, Dec 19): a green ring on the ground
	# rises into a pillar of light round the drinker, bubbles float up
	"heal_glow": {"tex": preload("res://assets/art/fx/heal_glow.png"), "n": 8, "w": 80.0, "h": 160.0, "fps": 7.0, "k": 0.44, "ay": 146.0, "fade": 2.5},
	"heal_bubbles": {"tex": preload("res://assets/art/fx/heal_bubbles.png"), "n": 8, "w": 80.0, "h": 160.0, "fps": 7.0, "k": 0.36, "ay": 150.0, "fade": 3.5},
	"jump_streaks": {"tex": preload("res://assets/art/fx/jump_streaks.png"), "n": 6, "w": 64.0, "h": 164.0, "fps": 18.0, "k": 0.28, "kx": 2.0},
}

## Blood splats left on the ground (6 painted variants, 66x50, ground line on
## row 25); they stay under the fighters until the duel ends.
const SPLAT_TEX := preload("res://assets/art/fx/blood_splats.png")
const SPLAT_MAX := 10
var splats: Array = []   # {p, f, fl, t0}
var anims: Array = []

## Play sheet id at pos; flip/rot give each burst its own look.
## Sheets come through FxBook, so the Effects Editor (tools/fx_editor.tscn) can
## change them, switch one off, or add new ones.
func _anim(id: String, pos: Vector2, flip := 1.0, rot := 0.0, col := Color.WHITE) -> void:
	var sh := _fx_sheet(id)
	if sh.is_empty() or sh.get("off", false):
		return
	anims.append({"id": id, "p": pos, "t0": t, "fl": flip, "rot": rot, "c": col * Color(sh["c"])})

func _fx_sheet(id: String) -> Dictionary:
	return FxBook.sheet(id, FX_SHEETS)

## Play the Effects Editor's new effects set to battle moment ev (FxBook.EVENTS)
## on tg, struck by att.
func _fx_on(ev: String, att: Dictionary, tg: Dictionary) -> void:
	var ids := FxBook.on_event(ev)
	if ids.is_empty():
		return
	var pos := _upos(tg)
	var sk := pos.z * (1.2 if tg.get("boss", false) else 1.0)
	var face := float(att.get("face", 1.0))
	for id in ids:
		if not FxBook.allows(id, String(att.get("side", "")), _wkind(att)):
			continue
		var e: Dictionary = FxBookData.B[id]
		var at := Vector2(pos.x, pos.y - 20.0 * sk)
		match String(e.get("at", "chest")):
			"feet": at = Vector2(pos.x, pos.y)
			"head": at = Vector2(pos.x, pos.y - 31.0 * sk)
			"weapon": at = _tip(att)
		var fl := face * (-1.0 if e.get("flip", false) and randf() < 0.5 else 1.0)
		var rot := (randi() % 4) * PI * 0.5 if e.get("spin", false) else 0.0
		_anim(id, at, fl, rot)

## The slash arc follows the real blade: it cuts across the target's chest,
## turned to the way the weapon tip travels just after the blow lands (the
## damage comes mid-swing, so the next beat of the tip is the cut itself:
## chop down, rising cut, jump smash, sideways thrust), bulging away from the
## attacker. Sheet base pose: the blade sweeps DOWN through the arc.
const SLASH_LOOK := 0.07
func _slash_fx(att: Dictionary, tg: Dictionary, pos: Vector3, col: Color) -> void:
	var rig = _rig_of(att)
	if rig != null and String(rig.kind) == "bow":
		return
	# a character with its own strike hit (skill_fx_edits) shows only that: two arcs at once tire the eye
	if rig != null and String(rig.rig_id) != "" and not SkillFx.slot(String(rig.rig_id), "strike", "hit").is_empty():
		return
	var face := float(att["face"])
	var sk := pos.z * (1.2 if tg["boss"] else 1.0)
	var at := Vector2(pos.x + randf_range(-2.0, 2.0) * sk, pos.y - randf_range(17.0, 22.0) * sk)
	var v := Vector2(0.0, 1.0)
	if rig != null:
		var a0 := _tip(att)
		await _wait(SLASH_LOOK)
		if not is_inside_tree() or _rig_of(att) == null:
			return
		var d := _tip(att) - a0
		if d.length() > 2.0:
			v = d.normalized()
		# the target may have been knocked back meanwhile
		var np := _upos(tg)
		at += Vector2(np.x - pos.x, np.y - pos.y)
	var rot := v.angle() - PI * 0.5
	var fl := face if absf(cos(rot)) < 0.2 else signf(cos(rot)) * face
	_anim("slash", at, fl, rot, col)

## A blow that draws blood: a spray away from the attacker (dir) and, now and
## then, a splat on the ground by the target's feet. Bosses spill bones instead.
func _bleed(tg: Dictionary, pos: Vector3, dir: float, crit: bool) -> void:
	var chest := Vector2(pos.x, pos.y - 20.0 * pos.z * (1.2 if tg["boss"] else 1.0))
	if tg["side"] == "e" and bool(tg["boss"]):
		_anim("bones", chest, -1.0 if randf() < 0.5 else 1.0)
		return
	_anim("blood", chest + Vector2(-dir * 2.0 * pos.z / 3.0, 0.0), dir, randf_range(-0.25, 0.25))
	if crit or randf() < 0.5:
		var g := Vector2(pos.x + dir * randf_range(4.0, 16.0) * pos.z / 3.0, pos.y + randf_range(-1.0, 2.0))
		splats.append({"p": g, "f": randi() % 6, "fl": -1.0 if randf() < 0.5 else 1.0, "t0": t})
		if splats.size() > SPLAT_MAX:
			splats.pop_front()

func _draw_splats() -> void:
	var k := _sc() * 0.22
	for sp in splats:
		var a := clampf((t - float(sp["t0"])) / 0.25, 0.0, 1.0)
		draw_set_transform(sp["p"], 0.0, Vector2(k * float(sp["fl"]), k))
		draw_texture_rect_region(SPLAT_TEX, Rect2(-33.0, -25.0, 66.0, 50.0), Rect2(float(sp["f"]) * 66.0, 0.0, 66.0, 50.0), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)

## Wind streaks rushing past the hero while he flies up in a jump (looping
## Gemini sheet), fading out at the top of the arc, then flipped on the way
## down so the air rushes up past him as he falls.
func _draw_jump_streaks(ci: CanvasItem) -> void:
	if p.is_empty():
		return
	var jk := (t - float(p.get("jump_t", -100.0))) / JUMP_T
	if jk <= Rig.JUMP_UP.x or jk >= Rig.JUMP_UP.y:
		return
	var u := (jk - Rig.JUMP_UP.x) / (Rig.JUMP_UP.y - Rig.JUMP_UP.x)
	# full on the way up, gone at the top; on the way down (Yahya) the same
	# streaks come back upside down, so the air rushes UP past the falling body
	var a := clampf((0.5 - u) / 0.2, 0.0, 1.0)
	var down := u > 0.5
	if down:
		a = clampf((u - 0.56) / 0.12, 0.0, 1.0) * clampf((1.0 - u) / 0.08, 0.0, 1.0)
	if a <= 0.0:
		return
	var sh: Dictionary = FX_SHEETS["jump_streaks"]
	var w := float(sh["w"])
	var h := float(sh["h"])
	var k := _sc() * float(sh["k"])
	var f := int(t * float(sh["fps"])) % int(sh["n"])
	var c := Vector2(float(p["x"]), float(p["y"]) - float(p.get("lift", 0.0)) - 26.0 * _sc())
	ci.draw_set_transform(c, 0.0, Vector2(k * float(sh["kx"]), -k if down else k))
	ci.draw_texture_rect_region(sh["tex"], Rect2(-w * 0.5, -h * 0.5, w, h), Rect2(f * w, 0.0, w, h), Color(1, 1, 1, 0.85 * a))
	ci.draw_set_transform(Vector2.ZERO)

func _draw_anims(ci: CanvasItem) -> void:
	for a in anims:
		var sh := _fx_sheet(a["id"])
		var ff := (t - float(a["t0"])) * float(sh["fps"])
		var f := int(ff)
		if f < 0 or f >= int(sh["n"]):
			continue
		var col: Color = a["c"]
		if sh.has("fade"):
			# fades out little by little from frame "fade" to the end (Yahya)
			col.a *= 1.0 - smoothstep(float(sh["fade"]), float(sh["n"]), ff)
		var w := float(sh["w"])
		var h := float(sh["h"])
		var k := _sc() * float(sh["k"])
		ci.draw_set_transform(a["p"], float(a["rot"]), Vector2(k * float(sh.get("kx", 1.0)) * float(a["fl"]), k))
		var ax := float(sh.get("ax", w * 0.5))
		var ay := float(sh.get("ay", h * 0.5))
		ci.draw_texture_rect_region(sh["tex"], Rect2(-ax, -ay, w, h), Rect2(f * w, 0.0, w, h), col)
	ci.draw_set_transform(Vector2.ZERO)
var gfx_front: Node2D
var wounds: Wounds    # cuts, broken plates, cut-off limbs (scripts/wounds.gd)
static var _gfx_cache := {}

func _gfx_tex() -> Texture2D:
	var m := _mat()
	if not _gfx_cache.has(m):
		var path := "res://assets/art/fx/ground_%s.png" % m
		_gfx_cache[m] = load(path) if ResourceLoader.exists(path) else null
	return _gfx_cache[m]

## Play row of this floor's strip at pos (on the ground line). travel: how far
## the wave rolls (field px, signed). False when this floor has no strip yet.
func _gfx(row: int, pos: Vector2, dir: float, fps := 12.0, travel := 0.0) -> bool:
	var tex := _gfx_tex()
	if tex == null:
		return false
	gfx.append({"tex": tex, "row": row, "t0": t, "p": pos, "dir": dir, "fps": fps, "travel": travel})
	return true

## cracks: true draws the crack row (under the fighters), false the rest.
func _draw_gfx(ci: CanvasItem, cracks: bool) -> void:
	var k := _sc() * 0.5
	for g in gfx:
		var row := int(g["row"])
		if (row == 2) != cracks:
			continue
		var f := int((t - float(g["t0"])) * float(g["fps"]))
		if f < 0 or f > 5:
			continue
		var p: Vector2 = g["p"]
		if row == 1:
			p.x += float(g["travel"]) * (float(f) + 0.5) / 6.0
		var ay := GFX_CRACK_Y if row == 2 else GFX_CELL.y
		ci.draw_set_transform(p, 0.0, Vector2(k * signf(float(g["dir"])), k))
		ci.draw_texture_rect_region(g["tex"], Rect2(-GFX_CELL.x * 0.5, -ay, GFX_CELL.x, GFX_CELL.y), Rect2(f * GFX_CELL.x, row * GFX_CELL.y, GFX_CELL.x, GFX_CELL.y))
	ci.draw_set_transform(Vector2.ZERO)

## A heavy blow into the ground at g: a puff of its dust, chunks of it
## thrown up (grass and clods, sand, straw, stone chips, snow), sparks off stone.
func _ground_burst(g: Vector2, power: float) -> void:
	var gd := _ground()
	var puff := float(gd["puff"])
	var bits: Array = gd["bits"]
	for side in [-1.0, 1.0]:
		for i in int(10.0 * power * puff):
			sparks.append({"p": Vector2(g.x + randf_range(-3, 3), g.y), "v": Vector2(side * randf_range(0.4, 2.2), randf_range(-1.4, -0.2) * (0.7 + 0.3 * puff)), "l": randi_range(16, 30), "c": Color(gd["dust"][i % 2])})
		for i in int(5.0 * power):
			sparks.append({"p": Vector2(g.x + randf_range(-2, 2), g.y - 1.0), "v": Vector2(side * randf_range(0.5, 1.8), randf_range(-3.2, -1.4)), "l": randi_range(22, 34), "c": Color(bits[i % bits.size()]), "s": 2})
	if bool(gd.get("sparks", false)):
		for i in int(10.0 * power):
			var a := randf_range(-PI * 0.95, -PI * 0.05)
			var sp := randf_range(1.5, 3.5)
			sparks.append({"p": g, "v": Vector2(cos(a), sin(a)) * sp, "l": randi_range(8, 16), "c": Color("#fff6c8") if i % 2 else Color("#ffc23a")})

## Small bursts of the ground running along the floor from g to x.
func _ground_ripple(g: Vector2, x: float) -> void:
	for j in range(1, 5):
		await _wait(0.05)
		_ground_burst(Vector2(lerpf(g.x, x, j / 4.0), g.y), 0.35)

## Dust puffs in the ground's colours kicked up at a unit's feet (skids, dashes).
func _dust(u: Dictionary, dir: float, n: int) -> void:
	var pos := _upos(u)
	var gd := _ground()
	for i in n:
		sparks.append({"p": Vector2(pos.x + randf_range(-4, 4), pos.y - 1.0), "v": Vector2(dir * randf_range(0.3, 1.4), randf_range(-0.9, -0.2)), "l": randi_range(14, 24), "c": Color(gd["dust"][0]) if i % 3 else Color(gd["dust"][1])})

## Spawn a pixel effect on a unit. at: "chest" or "feet".
func _fx(kind: String, u: Dictionary, opts := {}, at := "chest") -> void:
	var pos := _upos(u)
	var sc := pos.z * (1.2 if u["boss"] else 1.0)
	var y := pos.y - (20.0 * sc if at == "chest" else sc)
	if not opts.has("dir"):
		opts["dir"] = float(u.get("face", 1.0))
	vfx.spawn(kind, Vector2(pos.x, y), pos.z, opts)
	_fx_snd(kind, opts)

## The sound of a skill or move effect: lightning cracks, fire roars, ice shatters...
## (Sfx skips the same sound twice in a blink, so stacked effects don't double up).
func _fx_snd(kind: String, opts: Dictionary) -> void:
	var pal := String(opts.get("pal", ""))
	match kind:
		"skybolt", "bolt", "chain": Sfx.play("thunder")
		"flame", "meteor": Sfx.play("fire")
		"frost": Sfx.play("ice")
		"wave": Sfx.play("water" if pal == "water" else "skill")
		"beam": Sfx.play("beam")
		"crescent", "rise", "fan", "thrust": Sfx.play("thunder" if pal == "storm" else "skill")
		"vortex", "whirl": Sfx.play("wind")
		"shield": Sfx.play("shield")
		"aura": Sfx.play("power")

## Freeze the action for a blink so a big hit lands with weight.
func _hitstop(real_s: float) -> void:
	Engine.time_scale = ts_base * 0.05
	await get_tree().create_timer(real_s, true, false, true).timeout
	if Engine.time_scale < ts_base and t - kill_flash > 0.8:
		Engine.time_scale = ts_base

## Contrast frames on a hit: one black frame, then white, then normal; a
## dead unit fades out slowly (like the blood and effects in the sheet).
func _hit_tint(ft: float, dead: float) -> Color:
	if ft >= 0.0 and ft < 0.035:
		return Color(0, 0, 0, 1)
	if ft >= 0.0 and ft < 0.1:
		return Color(8, 8, 8, 1)
	return Color(1, 1, 1, 1.0 - dead * 0.6)

## Killing blow: white flash, heavy shake and a moment of slow motion.
func _slowmo() -> void:
	kill_flash = t
	Data.buzz(140, 1.0)
	shake = 9.0
	# close in on the fallen fighter while time crawls
	var dn: Dictionary = e if e["hp"] <= 0 else p
	var dp := _upos(dn)
	cam_focus = Vector2(dp.x, dp.y - 14.0 * dp.z)
	cam_kick = 0.16
	Engine.time_scale = ts_base * 0.25
	await get_tree().create_timer(0.75 / ts_base, true, false, true).timeout
	Engine.time_scale = ts_base

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

## Which weapon sound family a fighter uses: sword, spear, heavy (hammer) or arrow.
func _wkind(u: Dictionary) -> String:
	match String(u.get("cls", "")):
		"spears": return "spear"
		"armored": return "heavy"
		"shooters": return "arrow"
	return "sword"

## The whoosh of a fighter's basic swing.
func _swing(u: Dictionary) -> String:
	match _wkind(u):
		"spear": return "swing_spear"
		"heavy": return "swing_heavy"
	return "swing_sword"

## Play a sound a little later (fire and forget), e.g. a body landing after the fall starts.
func _snd_at(name: String, delay: float) -> void:
	await _wait(delay)
	if is_inside_tree():
		Sfx.play(name)

# ---------------- the hero's actions ----------------
## Slide a fighter to a new spot over dur seconds (dashes, charges, knock-back).
func _move_to(u: Dictionary, to: Vector2, dur: float) -> void:
	# a fast long dash kicks dust behind the runner
	var dist := to.x - float(u["x"])
	if absf(dist) > 16.0 and dur < 0.35:
		_dust(u, -signf(dist), 6)
	u["mv"] = {"a": Vector2(float(u["x"]), float(u["y"])), "b": _clamp_pos(to), "t0": t, "d": maxf(0.01, dur)}

func _clamp_pos(v: Vector2) -> Vector2:
	return Vector2(clampf(v.x, 10.0, AW - 10.0), clampf(v.y, GY + 2.0, GY + BAND))

func _dir_to(a: Dictionary, b: Dictionary) -> float:
	var d := signf(float(b["x"]) - float(a["x"]))
	return d if d != 0.0 else float(a["face"])

## Press of an action button. Runs the whole move (animation and damage) before it returns.
func do_turn(act: String) -> void:
	if ult_freeze or not can_act(act):
		return
	_use(p, "strike" if act == "strike" and airborne() else act)
	if net:
		Online.send_act(act)
	var air := act in AIR_SKILLS and airborne()
	if air:
		# hang in the air while the skill plays (_process holds the jump)
		p["jsk"] = true
		p["air_sk"] = t
	await _do_act(act)
	if air:
		p["air_sk"] = -1.0
		if t - float(p["jump_t"]) < JUMP_T:
			busy = true   # still coming down: _jump lets go on landing

func _do_act(act: String) -> void:
	if act == "throw":
		await spear.hero_press()
		return
	if act != "throw" and act != "potion" and act != "guard":
		spear.fetching = false   # any other move stops the walk to the spear
	if act == "strike" and not spear.armed(p):
		await spear.bash(p, e)   # no spear: a shield bash
		return
	if act == "m1" or act == "m2":
		await _do_move(act)
		return
	if act == "potion":
		await _drink(p)
		return
	if act == "slide":
		await _slide()
		return
	if act == "jump":
		await _jump()
		return
	if act == "strike" and airborne():
		_air_attack()
		return
	busy = true
	turn_no += 1
	p["cool"][act] = t + float(CD[act]) * ((1.0 - float(p.get("hcd", 0.0)) / 100.0) if act == "heavy" else 1.0) * wounds.slow(p)
	var main_cls: String = p["cls"]
	var a := act
	if act == "skill2":
		# second-class skill: 5 energy, resolved as that class's skill
		p["en"] = int(p["en"]) - 1
		p["cls"] = p["cls2"]
		a = "skill"
	if t - float(p["seq_t"]) > COMBO_WINDOW:
		p["seq"] = []
	var cb := combo_for(a)
	combo_now = String(cb.get("n", ""))
	_stance(p, a)
	if combo_now == "Focus" and p["cls"] == "infantry":
		var fh := mini(p["max"] - p["hp"], int(round(p["max"] * 0.1)))
		p["hp"] += fh
	log_lines.append("You use %s." % act_name(p, a))
	if combo_now != "":
		log_lines.append("Combo: %s!" % combo_now)
		Meta.track("combo")
		_float(p, combo_now + "!", Color("#ffd24a"), true)
	p["seq"].append(a if a != "potion" else "")
	if p["seq"].size() > 3:
		p["seq"].pop_front()
	if combo_now != "":
		p["seq"] = []
	p["seq_t"] = t
	changed.emit()
	if _offensive(p, a):
		await _attack(p, e, a)
	else:
		await _wait(0.18)
	p["cls"] = main_cls
	combo_now = ""
	busy = false
	changed.emit()

## A hero attack (or a braced counter by either side). Hits only what is in reach.
func _attack(a: Dictionary, tg: Dictionary, act: String) -> void:
	var c: String = a["cls"]
	var mult := 1.9 if act == "heavy" else 1.0
	var hits := 1
	var ig := false
	var dealt := 0
	var sure := false
	var sc := _sc()
	if act == "skill":
		if c == "knight":
			mult = 2.6
			ig = true
		elif c == "shooters":
			mult = 0.8
			hits = 3
		elif c == "armored":
			mult = 1.3
		mult *= 1.0 + a["skill"] / 100.0
	if a["side"] == "p":
		match combo_now:
			"Riposte":
				mult *= 1.4
				ig = true
			"Focus":
				mult *= 1.35
			"Whirlwind":
				hits = 2
				mult *= 0.8
			"Follow-up":
				a["critB"] = 40
	# the class strike from the skill web (scripts/skill_web.gd)
	var cs: Dictionary = a.get("sig", {}) if a["side"] == "p" else {}
	if not cs.is_empty() and String(cs["cls"]) != c:
		cs = {}   # a second-class skill is not changed
	var extra := 0
	if not cs.is_empty():
		match c:
			"knight":
				if act == "heavy":
					extra = int(cs["v"])
					hits += extra
			"shooters":
				if act == "skill":
					extra = hits
					hits *= 2
			"infantry":
				if act == "heavy" and tg["hp"] < tg["max"] * 0.35:
					mult *= 1.0 + float(cs["v"]) / 100.0
					_float(tg, "Finishing Blow", Color("#ffd24a"), true)
	var dir := _dir_to(a, tg)
	a["face"] = dir
	var reach := _reach(a)
	cur_act = act
	cam_actor = a if act == "skill" or act == "skill2" else {}
	if act == "skill":
		match c:
			"knight": _fx("dash", a)
			"shooters": _fx("arrows", tg, {"dir": dir})
	if a["side"] == "p":
		match combo_now:
			"Whirlwind": _fx("whirl", a)
			"Focus": _fx("aura", a)
			"Riposte": _fx("chain", tg, {"c": "#ffffff", "from": Vector2(-(float(tg["x"]) - float(a["x"])) / _sc(), 0)})
			"Follow-up": _fx("ring", a, {"c": "#ffd24a"}, "feet")
	if c == "knight" and act == "skill":
		# Charge: dash right up to the foe from anywhere
		sure = true
		_move_to(a, Vector2(float(tg["x"]) - dir * 14.0 * sc, float(tg["y"])), 0.16)
		Sfx.play("dodge")
		await _wait(0.16)
	elif c != "shooters":
		# step in a little, so a hit just out of reach still lands
		var gap := absf(float(tg["x"]) - float(a["x"]))
		var step := clampf(gap - reach * 0.85, 0.0, 8.0 * sc)
		if step > 0.0:
			_move_to(a, Vector2(float(a["x"]) + dir * step, float(a["y"])), 0.1)
	# archers aim (Yahya, Dec 17/18): head, chest or legs, picked by holding Strike
	var zone := "chest"
	var aimed: bool = c == "shooters" and (act == "strike" or act == "heavy")
	if aimed:
		zone = String(a.get("aim", "chest"))
	for i in hits:
		if tg["hp"] <= 0:
			break
		var pa := _upos(a)
		var pt := _upos(tg)
		if c == "shooters" and act == "heavy" and a["side"] == "p":
			# charged shot: draw and hold the bow while the button is held
			# (at least a short draw); the longer the draw, the harder and the
			# more it pierces
			var chg := await _charge_draw(a, tg)
			mult *= 1.0 + 0.8 * chg
			ig = ig or chg >= 0.6
			pa = _upos(a)
			pt = _upos(tg)
			var car := {"a": Vector2(pa.x + dir * 8 * pa.z, pa.y - 16 * pa.z), "b": _zone_pt(tg, zone), "t0": t, "d": 0.22 - 0.08 * chg, "glow": chg}
			arrows.append(_own_shot(a, car))
			Sfx.play("bow")
			if chg >= 0.6:
				_fx_at("beam", car["a"], {"pal": "jade", "dir": dir, "to": (car["b"] - car["a"]) / sc})
				shake = maxf(shake, 4.0)
				_float(a, "Full draw!", Color("#9ff0d4"), true)
			await _wait(float(car["d"]))
		elif c == "shooters":
			# draw and loose (Rig bow shot: the string leaves the hand at k 0.6)
			a["ld"] = 0.0
			a["ldur"] = 0.34
			if bool(a.get("drawn", false)):
				# hold-to-aim already holds the drawn bow: loose at once
				a.erase("drawn")
				a["lunge"] = t - 0.34 * 0.6
				a["aim_keep"] = t + 0.3
			else:
				a["lunge"] = t
				await _wait(0.34 * 0.6)
			pa = _upos(a)
			pt = _upos(tg)
			var ar := {"a": Vector2(pa.x + dir * 8 * pa.z, pa.y - 16 * pa.z), "b": _zone_pt(tg, zone) if act == "strike" else Vector2(pt.x, pt.y - 14 * pt.z), "t0": t, "d": 0.22}
			if _wfx(a) != "":
				ar["fx"] = _wfx(a)
			if _sig(a) == "orb":
				# Sable's eye-staff looses a blood-moon orb from its head
				var tp := _tip(a)
				ar["a"] = Vector2(tp.x, tp.y)
				ar["orb"] = true
				ar["d"] = 0.26
			arrows.append(_own_shot(a, ar))
			a["rc_t"] = t   # the recoil step back (rig aim_step)
			Sfx.play("bow")
			await _wait(0.22)
		elif c == "spears":
			# Rig spear whirl: spin overhead, cock, lunge (the point lands at
			# k 0.58); a second hit is the lunge alone
			a["ld"] = 0.0
			a["ldur"] = SPEAR_T
			if i == 0:
				a["lunge"] = t
				Sfx.play("whirl_spear")
				await _wait(SPEAR_T * 0.46)
			else:
				a["lunge"] = t - SPEAR_T * 0.46
			Sfx.play("swing_spear")
			await _wait(SPEAR_T * 0.12)
			if a["hp"] > 0:
				_own_fx(a, "strike", "cast", _tip(a), dir)
		else:
			a["ld"] = 5.0 * sc
			a["ldur"] = 0.34
			# sword chain (Yahya's combo sheet): chop, rising slash, jump
			# smash; a heavy is the charged thrust
			var sw := 3 if act == "heavy" else (int(a.get("chain", -1)) + 1) % 3
			if act != "heavy":
				if t - float(a.get("chain_t", -100.0)) > 1.4:
					sw = 0
				a["chain"] = sw
				a["chain_t"] = t
			sw = _set_swing(a, sw)
			a["lunge"] = t
			# Crown Treasury weapon effect: the swing leaves the effect's trail
			var wfx := _wfx(a)
			if wfx != "" and (a.get("mp", {}) as Dictionary).is_empty():
				a["trail"] = {"pal": "fx:" + wfx, "w": 5.0 if act == "heavy" else 4.0, "pts": [], "basic": true}
			Sfx.play(_swing(a))
			await _wait(0.17)
			if sw == 2 and a["hp"] > 0:
				# the smash lands: dust both ways and a shock ring
				_dust(a, 1.0, 6)
				_dust(a, -1.0, 6)
				_fx("ring", a, {}, "feet")
				shake = maxf(shake, 4.0)
			# the weapon effect flashes at the tip as the blow lands
			var sg := _sig(a)
			if sg != "" and wfx != "" and a["hp"] > 0:
				_sig_fx(a, tg, sg, wfx, dir, act == "heavy")
			elif wfx != "" and a["hp"] > 0:
				var wk := String(Data.CL[c]["wt"])
				if wk in ["Spear", "Lance"]:
					_fx_at("thrust", _tip(a), {"pal": "fx:" + wfx, "dir": dir})
				else:
					_fx_at("crescent", _tip(a) + Vector2(-dir * 10.0 * sc, 0.0), {"pal": "fx:" + wfx, "up": act == "heavy", "dir": dir, "faint": true})
			# a character's own swing effect (Kazenori's gale slash) at the blade
			if a["hp"] > 0:
				_own_swing(a, act, "cast", _tip(a), dir)
		if tg["hp"] <= 0 or a["hp"] <= 0:
			break
		if sure or _in_reach(a, tg, reach):
			var mi := mult
			if extra > 0 and i >= hits - extra:
				# the group strike's quick follow-ups, the volley's echo arrows
				mi *= (0.45 * float(cs["boost"])) if c == "knight" else float(cs["v"]) / 100.0
				if i == hits - extra:
					_float(tg, "Group Strike" if c == "knight" else "Echo", Color("#ffd24a"), true)
			if aimed:
				mi *= float(ZONE_MULT.get(zone, 1.0))
			var r := _dmg(a, tg, mi, ig)
			dealt += r["d"]
			if aimed and r["d"] > 0:
				_zone_hit(a, tg, zone)
			if r["d"] > 0:
				var hp3 := _upos(tg)
				# a character's own hit effect: Pelias' spear, Kazenori's gale ("heavy" slot first on a heavy)
				_own_swing(a, act, "hit", Vector2(hp3.x, hp3.y - 16.0 * hp3.z), dir)
			if not cs.is_empty() and act == "heavy" and r["d"] > 0 and i == 0:
				if c == "spears":
					tg["pain"] = float(cs["v"])
					tg["pain_t"] = t + 2.0
					_float(tg, "Pain", Color("#ff5a5a"), true)
					_fx("ring", tg, {"c": "#ff4a4a"}, "chest")
				elif c == "armored":
					_stun(tg, float(cs["v"]))
					_fx("ring", tg, {"c": "#ffd24a"}, "feet")
			if r["d"] > 0 and act == "strike":
				_gain(a, 1)
			_impact(tg, r, combo_now if (a["side"] == "p" and combo_now != "" and i == 0) else "")
			if c == "shooters" and a["side"] == "p" and act == "strike" and r["d"] > 0:
				await _stuck_arrow(a, tg)
			if act == "strike" and r["d"] > 0:
				var ex: int = await _trait_strike(a, tg, mult, ig, dir)
				dealt += ex
		else:
			_float(tg, "Miss", Color("#9aa3b5"), false)
		await _wait(0.12 if hits > 1 else 0.2)
	a["critB"] = 0
	cur_act = ""
	if tg["brace"] and tg["hp"] > 0 and a["hp"] > 0 and dealt > 0 and _in_reach(tg, a, _reach(tg) + 6.0):
		await _counter(tg, a)

# ---------------- special moves (scripts/moves.gd) ----------------
## The move in button "m1" or "m2" for the hero, {} if the slot is empty.
func move_of(act: String) -> Dictionary:
	if p.is_empty() or (act != "m1" and act != "m2"):
		return {}
	var eq: Array = p.get("moves", [])
	var i := 0 if act == "m1" else 1
	if i >= eq.size() or String(eq[i]) == "":
		return {}
	return Moves.find(String(eq[i]))

## Moves that reach the foe from anywhere (used by the bot to decide when to fire).
func _move_far(mv: Dictionary) -> bool:
	if mv.is_empty():
		return false
	return ["dash", "sky", "wave", "beam"].has(String(mv["kind"])) or bool(mv.get("ranged", false))

func _do_move(act: String) -> void:
	var mv := move_of(act)
	busy = true
	turn_no += 1
	p["cool"][act] = t + float(mv["cd"])
	p["en"] = int(p["en"]) - int(mv["cost"])
	Meta.track("skill")
	p["seq"] = []
	combo_now = ""
	log_lines.append("You use %s." % String(mv["n"]))
	_float(p, String(mv["n"]), Moves.color(String(mv["id"])), true)
	VoiceLines.move(String(mv["id"]))   # the character's line for this move, now and then
	changed.emit()
	await _move_attack(p, e, mv)
	busy = false
	changed.emit()

## Offset from unit a's chest to unit b's chest, in sprite pixels (what vfx.gd draws in).
func _rel(a: Dictionary, b: Dictionary) -> Vector2:
	var pa := _upos(a)
	var pb := _upos(b)
	return Vector2(pb.x - pa.x, pb.y - pa.y) / pa.z

## Does this hit of the move reach the target from where the attacker stands now?
func _move_hits(a: Dictionary, tg: Dictionary, mv: Dictionary) -> bool:
	var reach := _reach(a)
	var dxs := (float(tg["x"]) - float(a["x"])) * float(a["face"])
	var adx := absf(dxs)
	var dy := absf(float(tg["y"]) - float(a["y"]))
	match String(mv["kind"]):
		"dash", "sky":
			return true
		"arc":
			return adx <= reach * 1.7 and dxs > -4.0 and dy <= DEPTH_HIT * 1.3
		"fan":
			if bool(mv.get("ranged", false)):
				return dxs > -4.0 and dy <= DEPTH_HIT + 6.0
			return adx <= reach * 1.5 and dxs > -4.0 and dy <= DEPTH_HIT * 1.4
		"spin":
			return adx <= reach * 1.9 and dy <= DEPTH_HIT * 1.7
		"wave", "beam":
			return dxs > -4.0 and dy <= DEPTH_HIT + 5.0
		"rise":
			return adx <= reach * 1.3 and dxs > -4.0 and dy <= DEPTH_HIT
		"slam":
			return adx <= reach * 2.0 and dy <= DEPTH_HIT * 1.8
		"charge":
			return adx <= reach * 1.9 and dxs > -4.0 and dy <= DEPTH_HIT * 1.4
		"twirl":
			return adx <= reach * 1.6 and dy <= DEPTH_HIT * 1.5
		"rush":
			return adx <= reach * 1.7 and dxs > -6.0 and dy <= DEPTH_HIT * 1.5
		"leap":
			return adx <= reach * 2.0 and dy <= DEPTH_HIT * 1.8
		"combo":
			return adx <= reach * 1.8 and dxs > -4.0 and dy <= DEPTH_HIT * 1.5
	return _in_reach(a, tg, reach)

## Interrupt the foe: its wind-up is cancelled and it stands dazed for s seconds.
func _stun(u: Dictionary, s: float) -> void:
	if u["side"] != "e" or u["hp"] <= 0 or String(u["st"]) == "strike":
		return
	if u["boss"]:
		s *= 0.5
	u["zones"] = []
	u["st"] = "recover"
	u["moving"] = false
	u["cd_until"] = maxf(float(u["cd_until"]), t + s + 0.4)
	u["intent"] = ai_pick(u)
	# knocked flat by the skill, up again when the daze ends
	u["kd"] = t
	u["kd_d"] = maxf(1.1, s + 0.5)
	u["kd_ult"] = false
	_snd_at("drop", 0.12)
	_snd_at("fall", 0.3 * float(u["kd_d"]))
	Sfx.play("stun")
	_float(u, "Stunned", Color("#fff27a"), false)

func _move_attack(a: Dictionary, tg: Dictionary, mv: Dictionary) -> void:
	var kind := String(mv["kind"])
	var pal := String(mv["fx"])
	var sc := _sc()
	var dir := _dir_to(a, tg)
	a["face"] = dir
	var hits := int(mv["hits"])
	var mult: float = Moves.power(String(mv["id"])) * (1.0 + float(a["skill"]) / 100.0) * 0.9
	var ig := ["dash", "sky", "rise", "slam", "beam"].has(kind)
	var old_el := String(a.get("el", ""))
	a["el"] = String(mv.get("el", old_el))
	cur_act = "move"
	cam_actor = a
	var fx_who := _fx_who(a)
	var mid := String(mv["id"])
	var feet := _upos(a)
	_sheet("aura", fx_who, mid, Vector2(feet.x, feet.y), dir)
	if kind == "charge" or kind == "twirl" or kind == "combo" or kind == "rush" or kind == "leap":
		if kind == "charge":
			await _charge_move(a, tg, mv, mult)
		elif kind == "leap":
			await _leap_move(a, tg, mv, mult)
		elif kind == "rush":
			await _rush_move(a, tg, mv, mult)
		elif kind == "combo":
			await _combo_move(a, tg, mv, mult)
		else:
			await _twirl_move(a, tg, mv, mult)
		a["el"] = old_el
		a["mp"] = {}
		cur_act = ""
		return
	var pose_n: String = {"arc": "attack", "fan": "attack", "dash": "thrust", "spin": "spin", "wave": "slam",
		"rise": "rise", "sky": "cast", "beam": "thrust", "slam": "slam"}[kind]
	if String(a["cls"]) == "shooters" and pose_n == "thrust":
		pose_n = "attack"  # an archer shoots the beam from the drawn bow, not a lance thrust
	# the weapon tip leaves a trail in the move's colours for as long as the move lasts
	a["trail"] = {"pal": pal, "w": {"arc": 6.0, "rise": 5.0, "slam": 5.0, "spin": 4.0, "dash": 4.0, "thrust": 4.0}.get(kind, 3.0), "pts": []}
	Sfx.play(_swing(a))
	if kind == "dash":
		a["mp"] = {"n": "thrust", "t0": t, "d": 0.42}
		_fx("thrust", a, {"pal": pal})
		_move_to(a, Vector2(float(tg["x"]) - dir * 12.0 * sc, float(tg["y"])), 0.16)
		Sfx.play("dodge")
		await _wait(0.16)
		_fx_at("thrust", _tip(a), {"pal": pal, "short": true, "dir": dir})
		if bool(mv.get("sky", false)):
			_fx("skybolt", tg, {"pal": pal}, "feet")
			shake = maxf(shake, 6.0)
	elif kind != "sky" and not bool(mv.get("ranged", false)) and String(a["cls"]) != "shooters":
		# step in, so the move lands from just out of reach
		var gap := absf(float(tg["x"]) - float(a["x"]))
		var step := clampf(gap - _reach(a) * 0.85, 0.0, 12.0 * sc)
		if step > 0.0:
			_move_to(a, Vector2(float(a["x"]) + dir * step, float(a["y"])), 0.1)
			await _wait(0.1)
	if kind == "sky" and String(a["cls"]) == "shooters":
		# arrow rain: shoot up, a red zone marks where the arrows fall, then they land
		a["mp"] = {"n": "cast", "t0": t, "d": 0.4}
		Sfx.play("bow")
		for rz in 3:
			_fx("ring", tg, {"c": "#ff4a4a", "life": 0.3}, "feet")
			await _wait(0.2)
		if tg["hp"] <= 0 or a["hp"] <= 0:
			a["el"] = old_el
			a["mp"] = {}
			cur_act = ""
			return
	# one long pose for a spin, one swing per hit for the rest
	var swing := 0.38 if hits == 1 else 0.26
	if kind == "spin":
		swing = 0.2
		a["mp"] = {"n": "spin", "t0": t, "d": swing * hits + 0.1}
		_fx("vortex", a, {"pal": pal, "life": swing * hits + 0.25}, "feet")
	var dealt := 0
	for i in hits:
		if tg["hp"] <= 0 or a["hp"] <= 0:
			break
		if kind != "spin" and kind != "dash":
			a["mp"] = {"n": pose_n, "t0": t, "d": swing}
		if kind != "sky":
			Sfx.play(_swing(a) if i % 2 == 0 else "dodge")
		# wait for the weapon to come round to the front (the hit frames of the pose)
		await _wait(swing * (0.5 if kind != "slam" else 0.6) if kind != "dash" else 0.06)
		if tg["hp"] <= 0 or a["hp"] <= 0:
			break
		# effects start at the weapon tip, where the blade, spear or bow is right now
		var tip := _tip(a)
		var to := _rel_from(tip, tg)
		var travel := 0.06
		_sheet("cast", fx_who, mid, tip, dir)
		# Yahya's picture takes the place of the drawn swing (sky bolts and waves stay)
		var drawn := kind if not (SkillFx.replaces(fx_who, mid) and kind in ["arc", "fan", "rise", "slam", "beam"]) else ""
		match drawn:
			"arc":
				if _rig_of(a) != null:
					_fx_at("crescent", tip + Vector2(-dir * 18.0 * sc, 0.0), {"pal": pal, "up": i % 2 == 1, "dir": dir, "faint": true})
				else:
					_fx("crescent", a, {"pal": pal, "up": i % 2 == 1})
			"fan": _fx_at("fan", tip, {"pal": pal, "n": i, "dir": dir, "len": maxf(18.0, absf(to.x) + 2.0) if bool(mv.get("ranged", false)) else 18.0})
			"rise": _fx_at("rise", tip + Vector2(-dir * 4.0 * sc, 10.0 * sc), {"pal": pal, "dir": dir})
			"slam":
				_fx_at("ring", Vector2(tip.x, _upos(a).y - sc), {"c": "#" + Moves.color(String(mv["id"])).to_html(false)})
				shake = maxf(shake, 6.0)
			"sky":
				_fx("skybolt", tg, {"pal": pal}, "feet")
				shake = maxf(shake, 5.0)
			"wave":
				var g := Vector2(tip.x, _upos(a).y - sc)
				_fx_at("wave", g, {"pal": pal, "dir": dir, "to": Vector2(float(tg["x"]) - g.x, _upos(tg).y - sc - g.y) / sc})
				shake = maxf(shake, 3.0)
				travel = clampf(absf(to.x) / 140.0, 0.12, 0.3)
			"beam":
				_fx_at("beam", tip, {"pal": pal, "dir": dir, "to": to})
		await _wait(travel)
		if tg["hp"] <= 0 or a["hp"] <= 0:
			break
		if _move_hits(a, tg, mv):
			var r := _dmg(a, tg, mult, ig)
			dealt += r["d"]
			_impact(tg, r)
			var tp := _upos(tg)
			_sheet("hit", fx_who, mid, Vector2(tp.x, tp.y - 20.0 * tp.z), dir)
			if r["d"] > 0 and mv.has("stun") and i == hits - 1:
				_stun(tg, float(mv["stun"]))
		else:
			_float(tg, "Miss", Color("#9aa3b5"), false)
		var rest := swing - swing * 0.5 - travel
		await _wait(maxf(0.05, rest))
	if mv.has("heal") and a["hp"] > 0 and dealt > 0:
		var h := mini(a["max"] - a["hp"], int(round(a["max"] * float(mv["heal"]))))
		if h > 0:
			a["hp"] += h
			_float(a, "+%d" % h, Color("#8fe08a"), true)
			_fx("heal", a)
	if mv.has("brace") and a["hp"] > 0:
		a["guard"] = true
		a["gbtn"] = false
		a["brace"] = true
		a["guard_t"] = t + float(mv["brace"])
		a["brace_t"] = t + float(mv["brace"])
		_fx("shield", a, {"c": "#8fd8ff"})
	if mv.has("immune") and a["hp"] > 0:
		a["immune"] = true
		a["immune_t"] = t + float(mv["immune"])
		_fx("shield", a, {"c": "#fff27a"})
	a["el"] = old_el
	a["mp"] = {}
	cur_act = ""

## A posed move the rig draws itself (Rig.move_pose("charge")): charge up,
## a sweep that hits at k 0.46, then the drive through at k 0.74.
const CHARGE_T := 1.6
func _charge_move(a: Dictionary, tg: Dictionary, mv: Dictionary, mult: float) -> void:
	var sc := _sc()
	var dir := float(a["face"])
	var step := 0.0
	a["mp"] = {"n": "charge", "t0": t, "d": CHARGE_T}
	Sfx.play("dodge")
	var done := 0.0
	for hk in [0.46, 0.74]:
		await _wait(CHARGE_T * (hk - done))
		done = hk
		if tg["hp"] <= 0 or a["hp"] <= 0:
			return
		# turn to the foe and close in for each hit (a foe may have moved)
		dir = _dir_to(a, tg)
		a["face"] = dir
		step = clampf(absf(float(tg["x"]) - float(a["x"])) - _reach(a) * 0.85, 0.0, 14.0 * sc)
		if step > 0.0:
			a["x"] = _clamp_pos(Vector2(float(a["x"]) + dir * step, float(a["y"]))).x
		Sfx.play(_swing(a))
		shake = maxf(shake, 4.0 if hk < 0.5 else 6.0)
		if _move_hits(a, tg, mv):
			var r := _dmg(a, tg, mult, true)
			_impact(tg, r)
			if r["d"] > 0 and mv.has("stun") and hk > 0.5:
				_stun(tg, float(mv["stun"]))
		else:
			_float(tg, "Miss", Color("#9aa3b5"), false)
	await _wait(CHARGE_T * (1.0 - done))

## Charging Thrust (Rig.move_pose("rush")): crouch with the spear drawn back,
## sprint at the foe point first (k 0.33..0.62), pierce it at k 0.66 and drive
## it back across the field with a skid of dust. Yahya's spear idea 1.
const RUSH_T := 1.3
const RUSH_PUSH := 22.0
const RUSH_TIP := 32.0  # game px (/ _sc) from the feet to where the point should land
func _rush_move(a: Dictionary, tg: Dictionary, mv: Dictionary, mult: float) -> void:
	var sc := _sc()
	var pal := String(mv["fx"])
	var col := "#" + Moves.color(String(mv["id"])).to_html(false)
	var dir := _dir_to(a, tg)
	a["face"] = dir
	a["mp"] = {"n": "rush", "t0": t, "d": RUSH_T}
	Sfx.play("dodge")
	_dust(a, -dir, 4)
	# the point must meet the foe first: the hero ends the run a spear's
	# length away (tip at the hit pose ~RUSH_TIP game px ahead of the feet),
	# stepping back in the wind-up if it starts too close
	var keep := RUSH_TIP * sc
	if absf(float(tg["x"]) - float(a["x"])) < keep:
		_move_to(a, Vector2(float(tg["x"]) - dir * keep, float(a["y"])), RUSH_T * 0.2)
	await _wait(RUSH_T * 0.33)
	if tg["hp"] <= 0 or a["hp"] <= 0:
		return
	# the run: aim where the foe stands now
	dir = _dir_to(a, tg)
	a["face"] = dir
	var run := RUSH_T * (0.62 - 0.33)
	Sfx.play("dodge")
	for i in 4:
		# re-aim each stride: a foe walking in must not end up past the point
		var stop := Vector2(float(tg["x"]) - dir * keep, float(tg["y"]))
		_move_to(a, Vector2(lerpf(float(a["x"]), stop.x, 1.0 / float(4 - i)) if i < 3 else stop.x, stop.y), run / 4.0)
		_dust(a, -dir, 3)
		await _wait(run / 4.0)
	await _wait(RUSH_T * 0.04)
	if tg["hp"] <= 0 or a["hp"] <= 0:
		return
	Sfx.play(_swing(a))
	shake = maxf(shake, 7.0)
	if _move_hits(a, tg, mv):
		var r := _dmg(a, tg, mult, true)
		_impact(tg, r)
		_fx_at("thrust", _tip(a), {"pal": pal, "short": true, "dir": dir})
		_fx_at("burst", _tip(a), {"c": col})
		if r["d"] > 0 and tg["hp"] > 0:
			# run through: the foe is shoved back and skids
			_move_to(tg, Vector2(float(tg["x"]) + dir * RUSH_PUSH * sc, float(tg["y"])), 0.24)
			_dust(tg, dir, 10)
			if mv.has("stun"):
				_stun(tg, float(mv["stun"]))
	else:
		_float(tg, "Miss", Color("#9aa3b5"), false)
	await _wait(RUSH_T * (1.0 - 0.66))

## Sky Plunge (Rig.move_pose("leap")): crouch, leap high with the spear raised
## (k 0.16..0.58), land a spear's reach before the foe and drive the point
## into the ground: a dust wave rolls out, cracks, a heavy shake; the blast
## hits and stuns. Yahya's spear idea 2. The point lands in front of the foe,
## never the hero's body (Yahya: the point always meets the foe first).
const LEAP_T := 1.5
const LEAP_TIP := 30.0  # game px (/ _sc) from the feet to where the point lands
func _leap_move(a: Dictionary, tg: Dictionary, mv: Dictionary, mult: float) -> void:
	var sc := _sc()
	var col := "#" + Moves.color(String(mv["id"])).to_html(false)
	var dir := _dir_to(a, tg)
	a["face"] = dir
	a["mp"] = {"n": "leap", "t0": t, "d": LEAP_T}
	var rig = _rig_of(a)
	if rig != null:
		var gd := _ground()
		rig.crack = [] if _gfx_tex() != null else [Color(gd["crack"]), Color(gd["glow"])]
	Sfx.play("dodge")
	await _wait(LEAP_T * 0.16)
	if tg["hp"] <= 0 or a["hp"] <= 0:
		return
	_dust(a, 1.0, 6)
	_dust(a, -1.0, 6)
	Sfx.play("dodge")
	# through the air, re-aimed so the point comes down just before the foe
	var air := LEAP_T * (0.58 - 0.16)
	for i in 3:
		dir = _dir_to(a, tg)
		a["face"] = dir
		var stop := Vector2(float(tg["x"]) - dir * LEAP_TIP * sc, float(tg["y"]))
		_move_to(a, Vector2(lerpf(float(a["x"]), stop.x, 1.0 / float(3 - i)), lerpf(float(a["y"]), stop.y, 1.0 / float(3 - i))), air / 3.0)
		await _wait(air / 3.0)
	if a["hp"] <= 0:
		return
	# the point bites the ground
	Sfx.play("drop")
	Sfx.play(_swing(a))
	shake = maxf(shake, 10.0)
	var tip := _tip(a)
	var g := Vector2(tip.x, _upos(a).y - sc)
	_fx_at("ring", g, {"c": col})
	var painted := _gfx(2, g, dir, 6.0)
	if painted:
		_gfx(0, g, dir)
		_ground_burst(g, 0.35)
	else:
		_fx_at("burst", g, {"c": col})
		_ground_burst(g, 1.0)
	if tg["hp"] > 0:
		# the ground itself heaves and rolls to the foe, throwing up its own debris
		if painted:
			var gx := g.x + dir * 10.0 * sc
			_gfx(1, Vector2(gx, g.y), dir, 12.0, float(tg["x"]) - gx - dir * 6.0 * sc)
		else:
			_fx_at("wave", g, {"pal": String(_ground()["pal"]), "dir": dir, "to": Vector2(float(tg["x"]) - g.x, _upos(tg).y - sc - g.y) / sc})
			_ground_ripple(g, float(tg["x"]))
		if _move_hits(a, tg, mv):
			var r := _dmg(a, tg, mult, true)
			_impact(tg, r)
			if r["d"] > 0 and mv.has("stun"):
				_stun(tg, float(mv["stun"]))
		else:
			_float(tg, "Miss", Color("#9aa3b5"), false)
	await _wait(LEAP_T * (1.0 - 0.58))

## Cyclone Twirl (Rig.move_pose("twirl")): the spear spins three times (k
## 0.12..0.74), one hit per turn, then snaps forward at k 0.84 for the last.
const TWIRL_T := 1.5
func _twirl_move(a: Dictionary, tg: Dictionary, mv: Dictionary, mult: float) -> void:
	a["mp"] = {"n": "twirl", "t0": t, "d": TWIRL_T}
	Sfx.play("dodge")
	var done := 0.0
	for hk in [0.29, 0.5, 0.7, 0.84]:
		await _wait(TWIRL_T * (hk - done))
		done = hk
		if tg["hp"] <= 0 or a["hp"] <= 0:
			return
		a["face"] = _dir_to(a, tg)
		Sfx.play(_swing(a))
		var last: bool = hk > 0.8
		shake = maxf(shake, 5.0 if last else 2.5)
		if _move_hits(a, tg, mv):
			var r := _dmg(a, tg, mult * (1.6 if last else 1.0), true)
			_impact(tg, r)
		elif last:
			_float(tg, "Miss", Color("#9aa3b5"), false)
	await _wait(TWIRL_T * (1.0 - done))

## Azure Wrath (store move, Moves.SHOP): the sword chain in blue light - a
## crescent chop with a star burst, a rising cut, a leaping smash that stuns -
## then the sword is thrown, spins in a ring of light on the foe (three hits)
## and flies back to the hand. Original move, inspired by Yahya's reference GIF.
const THROW_OUT := 0.26
const THROW_HOLD := 0.66
const THROW_BACK := 0.26
func _combo_move(a: Dictionary, tg: Dictionary, mv: Dictionary, mult: float) -> void:
	var sc := _sc()
	var pal := String(mv["fx"])
	var col := "#" + Moves.color(String(mv["id"])).to_html(false)
	a["mp"] = {}
	a["trail"] = {"pal": pal, "w": 6.0, "pts": [], "basic": true}
	var dir := _dir_to(a, tg)
	var gap := absf(float(tg["x"]) - float(a["x"]))
	var step := clampf(gap - _reach(a) * 0.8, 0.0, 14.0 * sc)
	if step > 0.0:
		_move_to(a, Vector2(float(a["x"]) + dir * step, float(a["y"])), 0.1)
		await _wait(0.1)
	# 1-3: chop, rising cut, leaping smash (the rig's sword chain)
	for n in 3:
		if tg["hp"] <= 0 or a["hp"] <= 0:
			return
		dir = _dir_to(a, tg)
		a["face"] = dir
		a["ld"] = (8.0 if n == 2 else 5.0) * sc
		a["ldur"] = 0.34
		_set_swing(a, n)
		a["lunge"] = t
		a["trail"] = {"pal": pal, "w": 6.0, "pts": [], "basic": true}
		Sfx.play(_swing(a))
		await _wait(0.17)
		if tg["hp"] <= 0 or a["hp"] <= 0:
			return
		var tip := _tip(a)
		match n:
			0:
				_fx_at("crescent", tip + Vector2(-dir * 14.0 * sc, 0.0), {"pal": pal, "dir": dir})
				_fx("burst", tg, {"c": col})
			1:
				_fx_at("rise", tip + Vector2(-dir * 4.0 * sc, 10.0 * sc), {"pal": pal, "dir": dir})
			2:
				_dust(a, 1.0, 8)
				_dust(a, -1.0, 8)
				_fx("ring", a, {"c": col}, "feet")
				_fx_at("crescent", tip + Vector2(-dir * 10.0 * sc, -6.0 * sc), {"pal": pal, "up": true, "dir": dir})
				_fx("frost", tg)
				shake = maxf(shake, 6.0)
		if _move_hits(a, tg, mv):
			var r := _dmg(a, tg, mult * (1.3 if n == 2 else 1.0), n == 2)
			_impact(tg, r)
			if n == 2 and r["d"] > 0:
				_stun(tg, float(mv.get("stun", 0.8)))
		else:
			_float(tg, "Miss", Color("#9aa3b5"), false)
		await _wait(0.2)
	if tg["hp"] <= 0 or a["hp"] <= 0:
		return
	# 4: the throw - the sword leaves the hand, spins on the foe, comes back
	var rig = _rig_of(a)
	var spr: Sprite2D = null
	var tex: Texture2D = null
	var reg := Rect2()
	var ln := 24.0 * sc
	var from := _tip(a)
	if rig != null and String(rig.kind) == "sword":
		spr = rig.parts["weapon"]["spr"]
		tex = spr.texture
		if tex != null:
			reg = spr.region_rect if spr.region_enabled else Rect2(Vector2.ZERO, tex.get_size())
			var sp: Puppet = spr_p if a["side"] == "p" else spr_e
			var grip := to_local(sp.rig_point(spr.global_position))
			ln = clampf(grip.distance_to(from) * 1.25, 14.0 * sc, 40.0 * sc)
			from = grip.lerp(from, 0.5)
	dir = _dir_to(a, tg)
	a["face"] = dir
	a["mp"] = {"n": "cast", "t0": t, "d": 0.34}
	Sfx.play("dodge")
	await _wait(0.1)
	var tp := _upos(tg)
	var to := Vector2(tp.x, tp.y - 18.0 * tp.z)
	if spr != null:
		spr.visible = false
	vfx.spawn("throwblade", from, sc, {"pal": pal, "dir": dir, "tex": tex, "reg": reg, "len": ln, "a": from, "b": to,
		"g": tp.y - sc, "sc": sc, "out": THROW_OUT, "hold": THROW_HOLD, "back": THROW_BACK,
		"life": THROW_OUT + THROW_HOLD + THROW_BACK})
	var done := 0.0
	for hk in [THROW_OUT + 0.06, THROW_OUT + 0.3, THROW_OUT + 0.56]:
		await _wait(hk - done)
		done = hk
		if tg["hp"] > 0 and a["hp"] > 0:
			Sfx.play(_swing(a))
			shake = maxf(shake, 3.0)
			var r := _dmg(a, tg, mult * 0.8, true)
			_impact(tg, r)
	await _wait(THROW_OUT + THROW_HOLD + THROW_BACK - done)
	# caught again
	if spr != null and is_instance_valid(spr):
		spr.visible = true
	if a["hp"] > 0:
		_fx_at("burst", from, {"c": col})

## Spawn a pixel effect at a world position (game pixels), e.g. a weapon tip.
func _fx_at(kind: String, pos: Vector2, opts := {}) -> void:
	vfx.spawn(kind, pos, _sc(), opts)
	_fx_snd(kind, opts)

## Offset from a world point to unit b's chest, in sprite pixels.
func _rel_from(from: Vector2, b: Dictionary) -> Vector2:
	var pb := _upos(b)
	return (Vector2(pb.x, pb.y - 20.0 * pb.z) - from) / pb.z

## Where the far end of the unit's weapon is now (world game pixels): the blade or
## spear point from the bone rig (scripts/rig.gd), the middle of a bow, or a point in
## front of the chest for art without a rig.
func _rig_of(u: Dictionary):
	var s: Puppet = spr_p if u["side"] == "p" else spr_e
	var rig = s.get("rig")
	if rig != null and rig.visible and (rig.parts as Dictionary).has("weapon"):
		return rig
	return null

func _tip(u: Dictionary) -> Vector2:
	var rig = _rig_of(u)
	if rig != null:
		var info: Dictionary = rig.parts["weapon"]
		var spr: Sprite2D = info["spr"]
		var sz: Vector2 = info["size"]
		var pv: Vector2 = info["pivot"]
		var loc := sz * 0.5 - pv
		if String(rig.kind) != "bow":
			var a0 := Vector2(sz.x * 0.5, 0.0) - pv
			var a1 := Vector2(sz.x * 0.5, sz.y) - pv
			loc = a0 if a0.length() > a1.length() else a1
		var sp: Puppet = spr_p if u["side"] == "p" else spr_e
		return to_local(sp.rig_point(spr.to_global(loc)))
	var pos := _upos(u)
	return Vector2(pos.x + float(u["face"]) * 12.0 * pos.z, pos.y - 20.0 * pos.z)

## Both ends of a fighter's weapon as drawn: [grip end, tip], or [] without a rig.
func _blade(u: Dictionary) -> Array:
	var rig = _rig_of(u)
	if rig == null:
		return []
	var info: Dictionary = rig.parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var a0 := Vector2(sz.x * 0.5, 0.0) - pv
	var a1 := Vector2(sz.x * 0.5, sz.y) - pv
	var sp: Puppet = spr_p if u["side"] == "p" else spr_e
	var g := to_local(sp.rig_point(spr.to_global(a1 if a0.length() > a1.length() else a0)))
	return [g, _tip(u)]

## Metal on metal: only sword on sword, or sword on hammer, throws sparks (Yahya).
func _clashes(a: Dictionary, b: Dictionary) -> bool:
	var ra = _rig_of(a)
	var rb = _rig_of(b)
	if ra == null or rb == null:
		return false
	var ka := String(ra.kind)
	var kb := String(rb.kind)
	return (ka == "sword" and (kb == "sword" or kb == "hammer")) or (kb == "sword" and ka == "hammer")

## Is this fighter swinging right now (basic blow, move or wind-up)?
func _swinging(u: Dictionary) -> bool:
	var k: float = (t - float(u["lunge"])) / float(u.get("ldur", 0.34))
	if k >= 0.15 and k < 0.9:
		return true
	if not (u.get("mp", {}) as Dictionary).is_empty():
		return true
	return String(u.get("st", "")) == "wind"

## A burst of sparks where two blades meet, with a ring of steel.
func _clash_at(pt: Vector2) -> void:
	clash_t = t
	# Yahya's Gemini spark sheet, flipped/turned so no two clashes look alike
	_anim("clash", pt, -1.0 if randf() < 0.5 else 1.0, (randi() % 4) * PI * 0.5)
	for id in FxBook.on_event("clash"):
		if FxBook.allows(id, "p", _wkind(p)):
			_anim(id, pt, -1.0 if randf() < 0.5 else 1.0, (randi() % 4) * PI * 0.5 if FxBookData.B[id].get("spin", false) else 0.0)
	Sfx.play("block")
	shake = maxf(shake, 2.0)

## Watch both blades every frame: when they cross mid-swing, sparks fly.
func _clash_tick() -> void:
	if t - clash_t < 0.28 or p["hp"] <= 0 or e["hp"] <= 0 or not _clashes(p, e):
		return
	if not (_swinging(p) or _swinging(e)):
		return
	if absf(float(p["y"]) - float(e["y"])) > DEPTH_HIT * 1.5:
		return
	var bp := _blade(p)
	var be := _blade(e)
	if bp.is_empty() or be.is_empty():
		return
	var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(bp[0], bp[1], be[0], be[1])
	if q.size() == 2 and q[0].distance_to(q[1]) <= 2.5 * _sc():
		_clash_at((q[0] + q[1]) * 0.5)

## No part of one fighter's body may sink into the other's (Yahya): in the same
## depth lane they keep at least BODY_GAP apart and never pass through.
func _separate() -> void:
	if p.is_empty() or e.is_empty():
		return
	if spear.let_by():
		side_sign = 0.0   # walking past the other to a thrown spear: let him by
		return
	var dx := float(e["x"]) - float(p["x"])
	if absf(float(p["y"]) - float(e["y"])) >= DEPTH_HIT:
		if absf(dx) > 0.5:
			side_sign = signf(dx)
		return
	if side_sign == 0.0:
		side_sign = signf(dx) if absf(dx) > 0.5 else 1.0
	var gap := BODY_GAP * _sc() * (1.15 if e["boss"] else 1.0)
	var have := dx * side_sign
	if have >= gap:
		return
	var need := gap - have
	# whoever is rushing in is the one stopped; otherwise both give way
	var pm := not (p["mv"] as Dictionary).is_empty() and signf((p["mv"]["b"] as Vector2).x - float(p["x"])) == side_sign
	var em := not (e["mv"] as Dictionary).is_empty() and signf((e["mv"]["b"] as Vector2).x - float(e["x"])) == -side_sign
	var kp := 0.5
	if e["boss"] or (pm and not em):
		kp = 1.0
	elif em and not pm:
		kp = 0.0
	if pm:
		p["mv"] = {}
	if em:
		e["mv"] = {}
	var np := _clamp_pos(Vector2(float(p["x"]) - side_sign * need * kp, float(p["y"])))
	var ne := _clamp_pos(Vector2(float(e["x"]) + side_sign * need * (1.0 - kp), float(e["y"])))
	# a wall stops one: the other takes the rest
	var short := gap - (ne.x - np.x) * side_sign
	if short > 0.01:
		if absf(np.x - (float(p["x"]) - side_sign * need * kp)) > 0.01:
			ne = _clamp_pos(Vector2(ne.x + side_sign * short, ne.y))
		else:
			np = _clamp_pos(Vector2(np.x - side_sign * short, np.y))
	p["x"] = np.x
	e["x"] = ne.x

## The hero's worn Crown Treasury weapon effect ("" for none or for the foe).
func _wfx(u: Dictionary) -> String:
	if String(u.get("side", "")) != "p":
		return ""
	return Treasury.fx_id()

## The signature strike of the champion the hero wears ("twin", "orb"...), "" if none.
func _sig(u: Dictionary) -> String:
	if String(u.get("side", "")) != "p":
		return ""
	var ch := Treasury.champion()
	return String(Treasury.LEADERS[ch].get("sig", "")) if ch != "" else ""

## Champion traits that ride on a landed Strike: Ashkar's second sickle,
## Nox's falling star every fourth Strike. Returns the extra damage dealt.
func _trait_strike(a: Dictionary, tg: Dictionary, mult: float, ig: bool, dir: float) -> int:
	var tr := String(a.get("trait", ""))
	if tr == "" or tg["hp"] <= 0:
		return 0
	match tr:
		"ashkar":
			await _wait(0.08)
			if tg["hp"] <= 0 or a["hp"] <= 0:
				return 0
			_fx_at("crescent", _tip(a) + Vector2(-dir * 6.0 * _sc(), -2.0 * _sc()), {"pal": "fx:spirit", "up": true, "dir": dir})
			var r := _dmg(a, tg, mult * 0.5, ig)
			_impact(tg, r)
			return int(r["d"])
		"nox":
			a["stars"] = int(a.get("stars", 0)) + 1
			if int(a["stars"]) % 4 != 0:
				return 0
			_fx("skybolt", tg, {"pal": "fx:comet"}, "feet")
			shake = maxf(shake, 5.0)
			_float(tg, "Starfall", Treasury.fx_hit("comet"), true)
			await _wait(0.1)
			if tg["hp"] <= 0:
				return 0
			var r2 := _dmg(a, tg, 0.9, true)
			_impact(tg, r2)
			return int(r2["d"])
	return 0

## A champion's signature effect as their blow lands.
func _sig_fx(a: Dictionary, tg: Dictionary, sg: String, wfx: String, dir: float, heavy: bool) -> void:
	var sc := _sc()
	var pal := "fx:" + wfx
	var hit := Treasury.fx_hit(wfx)
	var tip := _tip(a)
	match sg:
		"twin":
			# two spirit-flame crescents crossing in an X
			_fx_at("crescent", tip + Vector2(-dir * 8.0 * sc, 0.0), {"pal": pal, "dir": dir})
			_fx_at("crescent", tip + Vector2(-dir * 4.0 * sc, -2.0 * sc), {"pal": pal, "up": true, "dir": dir})
		"comet":
			# the glaive drives a comet into the foe
			_fx_at("thrust", tip, {"pal": pal, "dir": dir})
			_fx("burst", tg, {"c": hit})
		"reap":
			# a wide green reaping arc and a puff of venom on the foe
			_fx_at("crescent", tip + Vector2(-dir * 10.0 * sc, 0.0), {"pal": pal, "down": true, "dir": dir})
			_fx("smoke", tg, {"c": hit})
		"quake":
			# the cleaver hits the sand and a wave of burning dust rolls on
			var pa := _upos(a)
			_fx_at("wave", Vector2(tip.x, pa.y - sc), {"pal": pal, "dir": dir, "to": Vector2(dir * 34.0, 0.0)})
			Sfx.play("quake")
			shake = maxf(shake, 4.0 if heavy else 3.0)

## Record the weapon tip every frame of a move, for the trail drawn by vfx.gd.
func _track_tip(u: Dictionary) -> void:
	var tr: Dictionary = u.get("trail", {})
	if tr.is_empty():
		return
	var pts: Array = tr["pts"]
	var rig = _rig_of(u)
	# only a real blade, spear or hammer leaves a trail (not a bow, not art without a rig)
	var mp: Dictionary = u.get("mp", {})
	var on := false
	var lk := (t - float(u["lunge"])) / 0.34
	var basic := bool(tr.get("basic", false)) and mp.is_empty() and lk >= 0.0 and lk < 1.0
	if basic and rig != null and String(rig.kind) != "bow":
		on = lk >= 0.25 and lk <= 0.75
	elif not mp.is_empty() and rig != null and String(rig.kind) != "bow":
		# only the striking part of the pose, not the wind-up or the pull back
		var mk := (t - float(mp["t0"])) / float(mp["d"])
		var win: Array = {"attack": [0.3, 0.7], "slam": [0.4, 0.75], "rise": [0.1, 0.85], "thrust": [0.0, 0.6], "spin": [0.0, 1.0]}.get(String(mp["n"]), [2.0, 2.0])
		on = mk >= float(win[0]) and mk <= float(win[1])
	if on:
		var tp := _tip(u)
		if not pts.is_empty() and (tp - (pts[-1][0] as Vector2)).length() > 12.0 * _sc():
			pts.clear()  # the pose jumped (a new swing): start a fresh trail
		pts.append([tp, t])
	while not pts.is_empty() and t - float(pts[0][1]) > 0.16:
		pts.pop_front()
	var pc := _upos(u)
	vfx.trails[u["side"]] = {"pts": pts, "pal": tr["pal"], "w": tr["w"], "sc": _sc(), "t": t, "c": Vector2(pc.x, pc.y - 18.0 * pc.z)}
	if pts.is_empty() and (u.get("mp", {}) as Dictionary).is_empty() and not basic:
		u["trail"] = {}
		vfx.trails.erase(u["side"])

## Body motion for a special move: the rig's own pose when the art has one, else a
## plain attack pose plus a hop or lunge. Returns the extra (dx forward, dy) offset.
func _move_pose(s: Puppet, n: String, k: float, sc: float) -> Vector2:
	if s.has_method("move_pose"):
		s.call("move_pose", n, k, t)
		var rig = s.get("rig")
		if rig != null and rig.visible:
			return Vector2.ZERO  # the rig moves the body itself
	elif n == "cast":
		s.pose("cheer", 0.0, t)
	else:
		s.pose("attack", k if n == "attack" else fmod(k * (3.0 if n == "spin" else 1.6), 1.0), t)
	match n:
		"rise": return Vector2(2.0 * sc * k, -sin(k * PI) * 9.0 * sc)
		"thrust": return Vector2(sin(minf(1.0, k * 1.5) * PI) * 6.0 * sc, 0.0)
		"slam": return Vector2(sin(k * PI) * 2.0 * sc, -sin(minf(1.0, k * 1.7) * PI) * 6.0 * sc)
		"cast": return Vector2(0.0, -sin(k * PI) * 3.0 * sc)
	return Vector2.ZERO

# ---------------- the potion ----------------
## Yahya (Dec 18): Potion plays the drink (Rig "drink": raise and sip with the
## free hand, a shield is planted first). The fighter stands still while
## drinking and heals ONCE at the gulp (Rig.drink_heal_k). A blow before that
## knocks the flask out of the hand and the potion is kept (_spill).
## net: the other player's drink in an online duel, only shown here (their
## own phone heals them and sends the HP).
const DRINK_T := 0.8   # fighters drawn without a rig
const POTION_HEAL := 0.4
func _drink(u: Dictionary, net_show := false) -> void:
	if u.is_empty() or u["hp"] <= 0 or not (u["dk"] as Dictionary).is_empty():
		return
	var hero: bool = u["side"] == "p"
	var s: Puppet = spr_p if hero else spr_e
	var rg = s.get("rig")
	var has: bool = rg != null and bool(rg.visible) and s.has_method("move_pose")
	var dur: float = float(rg.call("drink_secs")) if has else DRINK_T
	var hk: float = float(rg.call("drink_heal_k")) if has else 0.6
	var dk := {"t0": t, "d": dur, "hk": hk, "healed": false, "net": net_show}
	u["dk"] = dk
	u["moving"] = false
	u["mv"] = {}
	if hero:
		busy = true
		turn_no += 1
		p["cool"]["potion"] = t + float(CD["potion"])
		p["seq"] = []
		log_lines.append("You drink a potion.")
		changed.emit()
	else:
		e["st"] = "drink"
		e["zones"] = []
		log_lines.append("%s drinks a potion." % e["name"])
	Sfx.play("potion")
	# up to the gulp, unless a blow knocks the flask away first
	while u["dk"] == dk and t < float(dk["t0"]) + dur * hk and u["hp"] > 0 and not over:
		await get_tree().process_frame
	if u["dk"] == dk and u["hp"] > 0 and not over:
		dk["healed"] = true
		if not net_show:
			_heal_potion(u)
		else:
			_potion_fx(u)
			Sfx.play("potion_heal")
		while u["dk"] == dk and t < float(dk["t0"]) + dur and u["hp"] > 0 and not over:
			await get_tree().process_frame
	if u["dk"] == dk:
		u["dk"] = {}
	if hero:
		busy = false
		changed.emit()
	elif String(e["st"]) == "drink":
		e["st"] = "recover"
		e["cd_until"] = t + 0.4
		e["intent"] = ai_pick(e)

func _heal_potion(u: Dictionary) -> void:
	if u["side"] == "p":
		Meta.track("potion")
		Data.S["potions"] = maxi(0, int(Data.S["potions"]) - 1)
	else:
		u["potions"] = maxi(0, int(u.get("potions", 0)) - 1)
	var h := mini(u["max"] - u["hp"], int(round(u["max"] * POTION_HEAL * (1.0 + float(u.get("heal", 0.0)) / 100.0))))
	u["hp"] += h
	_float(u, "+%d" % h, Color("#8fe08a"), true)
	_potion_fx(u)
	Sfx.play("potion_heal")
	changed.emit()

## The green glow and bubbles round a fighter who drank (Gemini sheets).
func _potion_fx(u: Dictionary) -> void:
	var fx := _fx_sheet("heal_glow")
	if fx.is_empty() or fx.get("off", false):
		_fx("heal", u)
		return
	var sk := _upos(u).z * (1.2 if u.get("boss", false) else 1.0) / maxf(0.01, _sc())
	var feet := Vector2(float(u["x"]), float(u["y"]))
	_anim("heal_glow", feet, float(u["face"]))
	_anim("heal_bubbles", feet + Vector2(float(u["face"]) * 3.0, -8.0) * _sc() * sk, float(u["face"]))

## A blow lands on a drinker: before the gulp the flask flies out of the hand
## and the potion is not used (Yahya); the drink stops either way.
func _spill(u: Dictionary) -> void:
	var dk: Dictionary = u.get("dk", {})
	if dk.is_empty():
		return
	u["dk"] = {}
	if bool(dk["healed"]):
		return
	var s: Puppet = spr_p if u["side"] == "p" else spr_e
	var rg = s.get("rig")
	if rg != null and rg.has_method("knock_flask"):
		rg.call("knock_flask")
	Sfx.play("drop")
	_float(u, "Dropped!", Color("#8fe08a"), false)
	if u["side"] == "p":
		# the potion comes back: a short wait, not the whole cooldown
		p["cool"]["potion"] = t + 1.0
		log_lines.append("The blow knocks your potion away!")
	else:
		log_lines.append("%s drops the potion!" % u["name"])

## Should the foe drink now? Low on health, a potion left, not too often.
func _foe_wants_potion() -> bool:
	return int(e.get("potions", 0)) > 0 and e["hp"] > 0 and e["hp"] < e["max"] * 0.35 \
		and t >= float(e.get("pot_t", 0.0))

## A braced fighter hits back at once.
func _counter(u: Dictionary, tg: Dictionary) -> void:
	log_lines.append("%s counters from a braced stance!" % u["name"])
	u["face"] = _dir_to(u, tg)
	u["ld"] = 5.0 * _sc()
	u["lunge"] = t
	await _wait(0.17)
	if tg["hp"] > 0 and u["hp"] > 0:
		var r2 := _dmg(u, tg, 1.5, true)
		_impact(tg, r2, "Counter")
	await _wait(0.2)

# ---------------- the foe ----------------
## Warning zones for a foe attack: rectangles {"r": Rect2} or flat circles {"c": Vector2, "rad": float}.
func _zones_for(a: String) -> Array:
	var c := String(e["cls"])
	var sc := _sc()
	var dir := _dir_to(e, p)
	var ex := float(e["x"])
	var ey := float(e["y"])
	if c == "shooters":
		var hp := Vector2(float(p["x"]), float(p["y"]))
		if a == "skill":
			return [{"c": hp, "rad": 5.0 * sc}, {"c": _clamp_pos(hp + Vector2(-9.0 * sc, 4.0)), "rad": 5.0 * sc}, {"c": _clamp_pos(hp + Vector2(9.0 * sc, -4.0)), "rad": 5.0 * sc}]
		return [{"c": hp, "rad": (7.0 if a == "heavy" else 5.5) * sc}]
	if a == "skill" and c == "knight":
		var far := scroll + VW - 12.0 if dir > 0 else scroll + 12.0
		var x0 := minf(ex, far)
		return [{"r": Rect2(x0, ey - DEPTH_HIT, absf(far - ex), DEPTH_HIT * 2.0), "dash": far}]
	if a == "skill" and c == "armored":
		return [{"c": Vector2(ex, ey), "rad": _reach(e) + 4.0}]
	var ln := _reach(e) + (14.0 if a == "heavy" else 6.0)
	var dh := DEPTH_HIT * (1.3 if a == "heavy" else 1.0)
	var rx := ex if dir > 0 else ex - ln
	return [{"r": Rect2(rx, ey - dh, ln, dh * 2.0)}]

func _in_zone(u: Dictionary, z: Dictionary) -> bool:
	var q := Vector2(float(u["x"]), float(u["y"]))
	if z.has("r"):
		var r: Rect2 = z["r"]
		return r.grow(1.0).has_point(q)
	var c: Vector2 = z["c"]
	var d := q - c
	d.y /= 0.55   # zones are flat ellipses on the ground
	return d.length() <= float(z["rad"])

func _zone_centre(z: Dictionary) -> Vector2:
	if z.has("r"):
		var r: Rect2 = z["r"]
		return r.get_center()
	return z["c"]

func _foe_tick(delta: float) -> void:
	if not (e["dk"] as Dictionary).is_empty():
		e["moving"] = false   # standing still while drinking
		return
	var st := String(e["st"])
	if e.get("hk", false) and t - float(e.get("hh", -100.0)) < STAG_T and st != "wind" and st != "strike":
		# down on one knee: no walking or new attacks until he is up
		e["moving"] = false
		return
	if spear.foe_tick(delta):
		return   # a foe spearman aiming, throwing, or after his thrown spear
	if st == "wind":
		if t - float(e["st_t"]) >= float(e["wind"]):
			e["st"] = "strike"
			_foe_strike()
		return
	if st == "strike":
		return
	if st == "recover" and t < float(e["cd_until"]) - 0.4:
		e["moving"] = false
		return
	var c := String(e["cls"])
	var sc := _sc()
	var dir := _dir_to(e, p)
	var reach := _reach(e)
	var want_x := float(p["x"]) - dir * (minf(34.0 * sc, VW * 0.45) if c == "shooters" else maxf(reach * 0.8, 14.0 * sc))
	if want_x < 10.0 or want_x > AW - 10.0:
		# no room on this side: walk round to the other side of the hero
		want_x = float(p["x"]) + dir * maxf(reach * 0.8, 14.0 * sc)
	var v := Vector2(clampf(want_x, 10.0, AW - 10.0) - float(e["x"]), float(p["y"]) - float(e["y"]))
	var spd := FOE_SPEED * (1.15 if e["boss"] else 1.0) * wounds.speed(e) * _leg_slow(e)
	if v.length() > 2.0:
		var step := v.normalized() * minf(v.length(), spd * delta)
		e["x"] = float(e["x"]) + step.x
		e["y"] = float(e["y"]) + step.y * 0.8
		e["moving"] = true
	else:
		e["moving"] = false
	e["face"] = _dir_to(e, p)
	if t < float(e["cd_until"]):
		return
	if _foe_wants_potion():
		# not every chance: sometimes he fights on, and asks again a bit later
		e["pot_t"] = t + 2.5
		if randf() < 0.65:
			_use(e, "potion")
			_drink(e)
			return
	var intent := String(e["intent"])
	var close := absf(float(p["x"]) - float(e["x"])) <= reach + 4.0 and absf(float(p["y"]) - float(e["y"])) <= DEPTH_HIT
	if c == "shooters" or c == "knight" and intent == "skill":
		close = absf(float(p["x"]) - float(e["x"])) > 6.0 * sc
	if close or not _offensive(e, intent):
		_foe_begin(intent)

func _foe_begin(a: String) -> void:
	e["act"] = a
	e["st_t"] = t
	e["face"] = _dir_to(e, p)
	_use(e, a)
	_stance(e, a)
	log_lines.append("%s: %s." % [e["name"], act_name(e, a)])
	if _offensive(e, a):
		e["zones"] = _zones_for(a)
		e["wind"] = float(WIND[a]) * (0.85 if e["boss"] else 1.0)
		e["st"] = "wind"
		Sfx.play("warn")
	else:
		e["st"] = "recover"
		e["cd_until"] = t + 1.0
		e["intent"] = ai_pick(e)
	changed.emit()

func _foe_strike() -> void:
	var a := String(e["act"])
	var c := String(e["cls"])
	var sc := _sc()
	var mult := 1.9 if a == "heavy" else 1.0
	var ig := false
	if a == "skill":
		if c == "knight":
			mult = 2.6
			ig = true
		elif c == "shooters":
			mult = 0.8
		elif c == "armored":
			mult = 1.3
	var zones: Array = e["zones"]
	var dealt := 0
	var dodged := false
	cur_act = a
	cam_actor = e if a == "skill" else {}
	if a == "skill" and e["boss"]:
		_fx("meteor", p, {"dir": float(e["face"])})
	for i in zones.size():
		if p["hp"] <= 0 or e["hp"] <= 0 or over:
			break
		var z: Dictionary = zones[i]
		var hit := _in_zone(p, z)
		if c == "shooters":
			# from the held nock (wind-up pose) straight into the draw and loose
			e["ld"] = 0.0
			e["lunge"] = t - 0.34 * 0.35
			await _wait(0.34 * 0.25)
			var pe := _upos(e)
			var zc := _zone_centre(z)
			# foe archers aim too: now and then at your head or your legs
			var rr := randf()
			e["aim"] = "head" if rr < FOE_HEAD else ("legs" if rr < FOE_HEAD + FOE_LEGS else "chest")
			var eb := _zone_pt(p, String(e["aim"])) if hit else Vector2(zc.x, zc.y)
			arrows.append(_own_shot(e, {"a": Vector2(pe.x + float(e["face"]) * 8 * pe.z, pe.y - 16 * pe.z), "b": eb, "t0": t, "d": 0.18}))
			Sfx.play("bow")
			await _wait(0.18)
			hit = _in_zone(p, z)
		elif z.has("dash"):
			# the charge runs through the whole lane
			var stop := float(z["dash"])
			if hit:
				stop = float(p["x"]) - float(e["face"]) * 12.0 * sc
			_move_to(e, Vector2(stop, float(e["y"])), 0.2)
			Sfx.play("dodge")
			await _wait(0.2)
		elif c == "spears":
			# the spin was the wind-up; now cock and lunge
			e["ld"] = 0.0
			e["ldur"] = SPEAR_T
			e["lunge"] = t - SPEAR_T * 0.46
			Sfx.play("swing_spear")
			await _wait(SPEAR_T * 0.12)
		else:
			e["ld"] = 6.0 * sc
			e["ldur"] = 0.34
			_set_swing(e, randi() % 3)
			e["lunge"] = t
			Sfx.play(_swing(e))
			await _wait(0.15)
			hit = _in_zone(p, z)
			if e["hp"] > 0:
				_own_swing(e, a, "cast", _tip(e), float(e["face"]))
		if p["hp"] <= 0 or e["hp"] <= 0 or over:
			break
		if hit and t < float(p["inv_until"]):
			hit = false     # slid under the blow
		if hit:
			var ez := String(e.get("aim", "chest")) if c == "shooters" and a == "strike" else ""
			var r := _dmg(e, p, mult * (float(ZONE_MULT.get(ez, 1.0)) if ez != "" else 1.0), ig)
			dealt += r["d"]
			if r["d"] > 0 and a == "strike":
				_gain(e, 1)
			if ez != "" and r["d"] > 0:
				_zone_hit(e, p, ez)
			_impact(p, r)
			if r["d"] > 0:
				var pph := _upos(p)
				_own_swing(e, a, "hit", Vector2(pph.x, pph.y - 14 * pph.z), float(e["face"]))
		else:
			dodged = true
		await _wait(0.1)
	if dodged and dealt == 0 and p["hp"] > 0:
		_float(p, "Dodged", Color("#8fd3ff"), false)
		Meta.track("dodge")
	e["zones"] = []
	cur_act = ""
	if p["brace"] and p["hp"] > 0 and e["hp"] > 0 and dealt > 0 and _in_reach(p, e, _reach(p) + 6.0):
		await _counter(p, e)
	e["st"] = "recover"
	e["cd_until"] = t + randf_range(0.7, 1.3) * (0.75 if e["boss"] else 1.0) * wounds.slow(e)
	e["intent"] = ai_pick(e)
	changed.emit()

## Timed stances, damage over time and slow energy regen.
func _status_tick() -> void:
	for u in [p, e]:
		if u["guard"] and t >= float(u["guard_t"]):
			u["guard"] = false
		elif u["guard"] and bool(u.get("gbtn", false)) and t >= float(u.get("gstart", 0.0)) + GUARD_MIN \
				and not (pad != null and bool(pad.call("is_held", "guard"))):
			u["guard"] = false
		if u["immune"] and t >= float(u["immune_t"]):
			u["immune"] = false
		if u["brace"] and t >= float(u["brace_t"]):
			u["brace"] = false
		if int(u["buff"]) > 0 and t >= float(u["buff_t"]):
			u["buff"] = 0
			changed.emit()
		if u["hp"] <= 0:
			continue
		if float(u.get("regen", 0.0)) > 0.0 and t - float(u["regen_t"]) >= 2.0:
			u["regen_t"] = t
			var rh := mini(u["max"] - u["hp"], int(round(u["max"] * float(u["regen"]) / 100.0)))
			if rh > 0:
				u["hp"] += rh
				_float(u, "+%d" % rh, Color("#8fe08a"), false)
				changed.emit()
		var preg := float(u.get("pas", {}).get("regen", 0.0))
		if preg > 0.0 and t - float(u.get("pas_rt", 0.0)) >= 5.0:
			u["pas_rt"] = t
			var ph := mini(u["max"] - u["hp"], int(round(u["max"] * preg / 100.0)))
			if ph > 0:
				u["hp"] += ph
				_float(u, "+%d" % ph, Color("#8fe08a"), false)
				changed.emit()
		if t - float(u["en_t"]) >= 4.0:
			u["en_t"] = t
			if int(u["en"]) < _en_max(u):
				_gain(u, 1)
				changed.emit()
		if (int(u["bleed"]) > 0 or int(u["burn"]) > 0) and t - float(u["dot_t"]) >= 1.0:
			u["dot_t"] = t
			if int(u["bleed"]) > 0:
				u["bleed"] = int(u["bleed"]) - 1
				_tally(e if u["side"] == "p" else p, mini(int(u["bleed_d"]), maxi(0, int(u["hp"]))))
				u["hp"] = maxi(0, u["hp"] - u["bleed_d"])
				_float(u, "Bleed %d" % u["bleed_d"], Color("#ff5a5a"), false)
			if int(u["burn"]) > 0 and u["hp"] > 0:
				u["burn"] = int(u["burn"]) - 1
				_tally(e if u["side"] == "p" else p, mini(int(u["burn_d"]), maxi(0, int(u["hp"]))))
				u["hp"] = maxi(0, u["hp"] - u["burn_d"])
				_float(u, "Burn %d" % u["burn_d"], Color(Data.ELEM["fire"]["c"]), false)
			_net_hold(u)
			if u["hp"] <= 0 and u["dead"] < 0.0:
				u["dead"] = t
				_slowmo()
			changed.emit()
			_check_end()

func _check_end() -> void:
	if over or round_break or p.is_empty() or (e["hp"] > 0 and p["hp"] > 0):
		return
	if net and not net_decided:
		# my hero fell: report it and wait for the server's word on the round
		if p["hp"] <= 0 and net_ko_sent != round_no:
			net_ko_sent = round_no
			Online.send_ko("me", round_no)
		elif Online.loopback and e["hp"] <= 0 and net_ko_sent != round_no:
			net_ko_sent = round_no
			Online.send_ko("opp", round_no)   # test runs: the stand-in fell
		return
	if arena_mode:
		if e["hp"] <= 0:
			wins_p += 1
		else:
			wins_e += 1
		Backdrops.cheer(1.0)
		if wins_p < ROUNDS_TO_WIN and wins_e < ROUNDS_TO_WIN:
			_next_round(e["hp"] <= 0)
			return
		if e["hp"] <= 0:
			Backdrops.celebrate()
		else:
			Backdrops.foe_wins()
	over = true
	e["zones"] = []
	e["st"] = "recover"
	var win: bool = e["hp"] <= 0
	if win:
		_fx("levelup", p)
	log_lines.append("Victory!" if win else "%s falls." % p["name"])
	changed.emit()
	# a win holds on the hero's victory pose and its camera before the page
	var hold := 1.3
	if win and _win_cls() != "":
		hold = WIN_DELAY + Rig.WIN_T + 0.5
		if Emotes.equipped() != "":
			hold += float(Rig.EMOTE_T.get(Emotes.equipped(), 2.0))
	await _wait(hold)
	finished.emit(win)

# ---------------- moving the hero ----------------
func _hero_tick(delta: float) -> void:
	var v := Vector2.ZERO
	if autopilot:
		v = _bot()
	else:
		var pv = pad.get("vec")
		if pv is Vector2:
			v = pv
		if v == Vector2.ZERO and (host == null or str(host.get("panel")) == ""):
			var kx := int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
			var ky := int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
			v = Vector2(kx, ky).limit_length(1.0)
	if spear.fetching:
		# walking to the thrown spear by himself; the stick takes over at once
		if v.length() > 0.05 and not autopilot:
			spear.fetching = false
		else:
			v = spear.fetch_vec()
	p["moving"] = false
	p["mv_dx"] = v.x
	if absf(v.x) > 0.2:
		p["last_dx"] = signf(v.x)
	if not busy and (p["mv"] as Dictionary).is_empty() and v.length() > 0.05:
		var spd := SPEED * (1.0 + float(p.get("spd", 0.0)) / 100.0) * wounds.speed(p) * _leg_slow(p) * (AIM_WALK if _aiming() else 1.0)
		var np := Vector2(float(p["x"]) + v.x * spd * delta, float(p["y"]) + v.y * spd * (1.0 if spear.fetching else 0.75) * delta)
		# fighters can't walk through each other
		var sc := _sc()
		if absf(np.x - float(e["x"])) < 13.0 * sc and absf(np.y - float(e["y"])) < DEPTH_HIT and e["hp"] > 0 and not (spear.fetching and spear.passing):
			np.x = float(p["x"])
		np = _clamp_pos(np)
		p["moving"] = np.distance_to(Vector2(float(p["x"]), float(p["y"]))) > 0.05
		p["x"] = np.x
		p["y"] = np.y
	# footsteps while walking
	if p["moving"] and t >= step_t:
		step_t = t + 0.34 / (1.0 + float(p.get("spd", 0.0)) / 100.0) / wounds.speed(p)
		Sfx.play("step")
	if not busy:
		p["face"] = _dir_to(p, e)
		if spear.fetching and p["moving"] and absf(v.x) > 0.1:
			p["face"] = signf(v.x)   # face the way he walks to the spear

## The slide: a fast low dash along the ground (the way the stick points,
## else away from the foe) that passes under blows for most of its length.
func _slide() -> void:
	busy = true
	p["cool"]["slide"] = t + float(CD["slide"])
	# the way the stick points; with the stick let go, the way the hero last
	# walked (sliding used to always go away from the foe, i.e. left)
	var dir := float(p.get("last_dx", p["face"]))
	var pv = pad.get("vec") if pad != null else null
	if pv is Vector2 and absf((pv as Vector2).x) > 0.2:
		dir = signf((pv as Vector2).x)
	p["face"] = dir
	p["slide_t"] = t
	p["inv_until"] = t + SLIDE_T * 0.75
	Sfx.play("slide")
	await _wait(SLIDE_T * 0.12)
	_move_to(p, Vector2(float(p["x"]) + dir * SLIDE_DIST * _sc(), float(p["y"])), SLIDE_T * 0.6)
	await _wait(SLIDE_T * 0.88)
	if String(p["cls"]) == "shooters" and e["hp"] > 0 and p["hp"] > 0:
		await _slide_shot()
	busy = false

## Shooters: the slide ends with an arrow loosed back at the foe (leap away and shoot).
func _slide_shot() -> void:
	var dir := _dir_to(p, e)
	p["face"] = dir
	p["ld"] = 0.0
	p["ldur"] = 0.34
	p["lunge"] = t
	await _wait(0.34 * 0.6)
	var pa := _upos(p)
	var pt := _upos(e)
	arrows.append(_own_shot(p, {"a": Vector2(pa.x + dir * 8 * pa.z, pa.y - 16 * pa.z), "b": Vector2(pt.x, pt.y - 14 * pt.z), "t0": t, "d": 0.2}))
	Sfx.play("bow")
	await _wait(0.2)
	if e["hp"] > 0 and p["hp"] > 0 and absf(float(e["y"]) - float(p["y"])) <= DEPTH_HIT + 6.0:
		_impact(e, _dmg(p, e, 0.7, false))

## The jump (Moves.JUMP, swords and bows only): crouch, leap the way the
## stick points (else at the foe), blows along the ground pass under. Strike
## in the air = one air attack (_air_attack), resolved here as it plays.
func _jump() -> void:
	busy = true
	p["cool"]["jump"] = t + float(CD["jump"]) * wounds.slow(p)
	var sc := _sc()
	var dir := _dir_to(p, e)
	var go := dir
	var vy := 0.0
	var pv = pad.get("vec") if pad != null else null
	if pv is Vector2:
		if absf((pv as Vector2).x) > 0.2:
			go = signf((pv as Vector2).x)
		vy = (pv as Vector2).y
	p["face"] = go
	p["jump_t"] = t
	p["jatk"] = -100.0
	p["jsk"] = false
	p["air_sk"] = -1.0
	p["inv_until"] = t + JUMP_T * Rig.JUMP_UP.y
	Sfx.play("dodge")
	await _wait(JUMP_T * Rig.JUMP_UP.x)
	if p["hp"] <= 0:
		busy = false
		return
	_dust(p, 1.0, 5)
	_dust(p, -1.0, 5)
	_anim("jump_up", Vector2(float(p["x"]), float(p["y"])), go)
	# through the air; over the foe is allowed, landing inside him is not
	var ex := float(e["x"])
	var tx := float(p["x"]) + go * JUMP_DIST * sc
	if e["hp"] > 0 and absf(tx - ex) < 14.0 * sc:
		var side := signf(tx - ex)
		if side == 0.0:
			side = -go
		tx = ex + side * 14.0 * sc
	var to := _clamp_pos(Vector2(tx, float(p["y"]) + vy * 10.0))
	_move_to(p, to, JUMP_T * (Rig.JUMP_UP.y - Rig.JUMP_UP.x))
	var hit_done := false
	var landed := false
	while true:
		var jk := (t - float(p["jump_t"])) / JUMP_T
		var ja := float(p["jatk"])
		if not hit_done and ja >= 0.0 and t - ja >= AIR_ATK_T * (0.6 if Moves.jump_bow(String(p["cls"])) else 0.5):
			hit_done = true
			_air_hit()
		if not landed and jk >= Rig.JUMP_UP.y:
			landed = true
			_anim("jump_land", Vector2(float(p["x"]), float(p["y"])), 1.0 if randf() < 0.5 else -1.0)
			Sfx.play("drop")
			_dust(p, 1.0, 5)
			_dust(p, -1.0, 5)
			shake = maxf(shake, 2.0)
		if float(p.get("air_sk", -1.0)) >= 0.0:
			# a skill is playing up there: stay safe until it is done
			p["inv_until"] = maxf(float(p["inv_until"]), t + 0.1)
		elif jk >= 1.0 and (ja < 0.0 or hit_done):
			break
		if over or p["hp"] <= 0:
			break
		await get_tree().process_frame
	busy = false

## In the air, between take-off and touch-down.
func airborne() -> bool:
	if p.is_empty():
		return false
	var jk := (t - float(p.get("jump_t", -100.0))) / JUMP_T
	return jk > Rig.JUMP_UP.x and jk < Rig.JUMP_UP.y - 0.06

## Strike pressed in the air: the cut or the shot starts now, _jump lands it.
func _air_attack() -> void:
	p["jatk"] = t
	p["face"] = _dir_to(p, e)
	if not Moves.jump_bow(String(p["cls"])):
		Sfx.play(_swing(p))
	changed.emit()

## The air attack lands: a sword cuts what is in reach below, a bow looses an
## arrow from up high (it reaches a little deeper than one shot from the ground).
func _air_hit() -> void:
	if e["hp"] <= 0 or p["hp"] <= 0:
		return
	var cls := String(p["cls"])
	var mult := Moves.jump_mult(cls)
	var word := Moves.jump_attack_name(cls)
	if Moves.jump_bow(cls):
		var dir := _dir_to(p, e)
		p["face"] = dir
		var from := _tip(p)
		var pt := _upos(e)
		arrows.append(_own_shot(p, {"a": from, "b": Vector2(pt.x, pt.y - 14 * pt.z), "t0": t, "d": 0.2}))
		Sfx.play("bow")
		await _wait(0.2)
		if e["hp"] > 0 and p["hp"] > 0 and absf(float(e["y"]) - float(p["y"])) <= DEPTH_HIT + 8.0:
			_impact(e, _dmg(p, e, mult, false), word)
		return
	if _in_reach(p, e, _reach(p) * 1.2):
		_impact(e, _dmg(p, e, mult, false), word)
		shake = maxf(shake, 5.0)

## Shooters' charged shot: hold the drawn bow while Heavy is held (0.35 s at
## least, 1.2 s for a full draw). Returns the charge, 0..1.
const CHARGE_FULL := 1.2
func _charge_draw(a: Dictionary, tg: Dictionary) -> float:
	a["ld"] = 0.0
	a["ldur"] = 0.34
	a["lunge"] = t
	await _wait(0.34 * 0.5)
	var c0 := t
	var chg := 0.0
	while a["hp"] > 0 and tg["hp"] > 0 and t - c0 < CHARGE_FULL:
		var holding := pad != null and bool(pad.call("is_held", "heavy"))
		if t - c0 >= 0.35 and not holding:
			break
		a["lunge"] = t - 0.34 * 0.5  # hold the full draw
		chg = clampf((t - c0) / CHARGE_FULL, 0.0, 1.0)
		var tp := _tip(a)
		if randf() < 0.5:
			sparks.append({"p": tp + Vector2(randf_range(-3, 3), randf_range(-3, 3)), "v": Vector2(randf_range(-0.4, 0.4), randf_range(-0.8, -0.1)), "l": randi_range(8, 14), "c": Color("#9ff0d4") if randf() < 0.6 else Color("#ffffff")})
		await get_tree().process_frame
	a["lunge"] = t - 0.34 * 0.6  # loose
	return chg

# ---------------- archer aim (Yahya, Dec 17) ----------------
## Shooters pick head, chest or legs by holding Strike and sliding up or
## down (hold-to-aim below); Strike and the charged shot fly there. Head: more damage, the head snaps back and he staggers (HEADSHOT).
## Legs: less damage but he walks slower for a while. Foe archers aim too.
## Every arrow that lands stays stuck in the body (at most STUCK_MAX) and
## falls with him, until the duel ends.
const ZONE_MULT := {"head": 1.6, "chest": 1.0, "legs": 0.8}
const ZONES := ["head", "chest", "legs"]
const LEG_SLOW := 0.6      # walk speed while a leg is hit
const LEG_SLOW_T := 3.0
const HEAD_KICK := 0.75    # radians the head snaps back on a headshot
const FOE_HEAD := 0.15     # how often a foe archer goes for the head / the legs
const FOE_LEGS := 0.2
const ZONE_WORD_LIFT := -104.0 # HEADSHOT / leg words pop at mid-body, clear of the damage numbers and crits over the head
const STUCK_MAX := 10
const ZONE_PART := {"head": ["head", Vector2(0.5, 0.42)], "chest": ["torso", Vector2(0.5, 0.3)], "legs": ["thigh_f", Vector2(0.5, 0.55)]}

func set_aim(z: String) -> void:
	if z in ZONES and not p.is_empty():
		p["aim"] = z

func aim_of() -> String:
	return String(p.get("aim", "chest")) if not p.is_empty() else "chest"

# ---- hold-to-aim (Yahya, Dec 18) ----
## Hold Strike, slide the finger up or down: the archer keeps the bow drawn and
## raises or lowers it, a dashed line shows where the arrow lands on the foe
## (head, chest or legs); letting go looses it there. A short tap is a plain
## chest shot (battle_pad decides which).
const AIM_ZONE_V := 0.34   # past this up = head, past it down = legs (thirds, as on the gauge art)
const AIM_WALK := 0.45       # walk speed while holding the aim (Yahya: slow steps)
const AIM_STEP_RATE := 1.1   # leg cycles a second while walking with the bow drawn
const RECOIL_T := 0.36       # the step back after each loose
const AIM_TILT_MAX := 0.7
var aim_on := false
var aim_v := 0.0           # -1 legs .. 0 chest .. +1 head

func aim_hold(on: bool) -> void:
	if p.is_empty() or String(p["cls"]) != "shooters":
		return
	if on and not aim_on:
		aim_on = true
		aim_v = 0.0
	elif not on:
		aim_on = false

func aim_move(v: float) -> void:
	aim_v = clampf(v, -1.0, 1.0)

func aim_zone() -> String:
	return "head" if aim_v > AIM_ZONE_V else ("legs" if aim_v < -AIM_ZONE_V else "chest")

## Let go: loose at the zone the line points to (or just lower the bow).
func aim_release() -> void:
	if not aim_on:
		return
	aim_on = false
	set_aim(aim_zone())
	if can_act("strike") and not airborne():
		p["drawn"] = true
		do_turn("strike")
	else:
		Sfx.play("click")

func _aiming() -> bool:
	return aim_on and not p.is_empty() and int(p["hp"]) > 0 and not e.is_empty() and int(e["hp"]) > 0 and not over

## Where the aim line ends on tg: legs (v -1), chest (0), head (+1), in between.
func _aim_target(tg: Dictionary, v: float) -> Vector2:
	var pts := {}
	for z in ZONES:
		var pt := _upos(tg)
		var zp := _zone_part(tg, z, false)
		if zp.is_empty():
			var up := {"head": 26.0, "chest": 14.0, "legs": 5.0}
			pts[z] = Vector2(pt.x, pt.y - float(up[z]) * pt.z)
		else:
			pts[z] = _part_xf(tg, String(zp[0])) * (zp[1] as Vector2)
	if v >= 0.0:
		return (pts["chest"] as Vector2).lerp(pts["head"], v)
	return (pts["chest"] as Vector2).lerp(pts["legs"], -v)

## While aiming: hold the full draw and turn the bow arms toward the aim point.
func _aim_pose(u: Dictionary, other: Dictionary, rg, delta: float) -> void:
	if not ("bow_tilt" in rg):
		return
	var want := 0.0
	if u["side"] == "p":
		if _aiming():
			if not busy:
				u["ld"] = 0.0
				u["ldur"] = 0.34
				u["lunge"] = t - 0.34 * 0.5   # the full draw, held
			var from := _tip(u)
			var to := _aim_target(other, aim_v)
			want = clampf(atan2(to.y - from.y, maxf(absf(to.x - from.x), 8.0)), -AIM_TILT_MAX, AIM_TILT_MAX)
			u["tilt_w"] = want
		elif t < float(u.get("aim_keep", -100.0)):
			want = float(u.get("tilt_w", 0.0))   # stay on target through the loose
	var k := 1.0 - exp(-minf(delta, 0.05) * 14.0)
	rg.set("bow_tilt", lerpf(float(rg.get("bow_tilt")), want, k))
	# legs (Yahya): a slow walk while holding the aim, a recoil step after each loose
	var aw := -1.0
	if u["side"] == "p" and _aiming() and bool(u["moving"]):
		var back := float(u.get("mv_dx", 0.0)) * float(u["face"]) < -0.1
		u["aw_ph"] = float(u.get("aw_ph", 0.0)) + delta * AIM_STEP_RATE * (-1.0 if back else 1.0)
		aw = fposmod(float(u["aw_ph"]), 1.0)
	rg.set("aim_walk", aw)
	var rc := (t - float(u.get("rc_t", -100.0))) / RECOIL_T
	rg.set("aim_step", rc if rc >= 0.0 and rc < 1.0 else -1.0)

## The aim line, from the bow to where the arrow will land: Yahya's Gemini
## trail (assets/art/fx/aim_line.png, one tile repeated and crawling toward
## the foe) and his pulsing target mark (aim_mark.png, 6 frames) on the body.
const AIM_SEG := 30.0      # game px one line tile covers (x scale)
const AIM_MARK := 10.0     # game px the target mark covers (x scale)
const AIM_MARK_A := 0.7    # the mark is a little see-through (Yahya)
var _aim_line_tex: Texture2D
var _aim_mark_tex: Texture2D

func _draw_aim_line(cv: CanvasItem) -> void:
	if not _aiming():
		return
	if _aim_line_tex == null:
		_aim_line_tex = load("res://assets/art/fx/aim_line.png")
		_aim_mark_tex = load("res://assets/art/fx/aim_mark.png")
	var from := _tip(p)
	var to := _aim_target(e, aim_v)
	var sc := _upos(p).z
	var d := to - from
	var n := d.length()
	if n < 2.0 or _aim_line_tex == null:
		return
	var tw := float(_aim_line_tex.get_width())
	var th := float(_aim_line_tex.get_height())
	var seg := AIM_SEG * sc
	var h := seg * th / tw
	var stop := maxf(n - AIM_MARK * sc * 0.35, 0.0)   # the line ends at the mark's edge
	cv.draw_set_transform(from, d.angle())
	var x := fmod(t * 22.0 * sc, seg) - seg   # the tiles crawl toward the foe
	while x < stop:
		var x0 := maxf(x, 0.0)
		var x1 := minf(x + seg, stop)
		if x1 > x0:
			var u0 := (x0 - x) / seg * tw
			var u1 := (x1 - x) / seg * tw
			cv.draw_texture_rect_region(_aim_line_tex, Rect2(x0, -h * 0.5, x1 - x0, h), Rect2(u0, 0, u1 - u0, th))
		x += seg
	cv.draw_set_transform(Vector2.ZERO)
	if _aim_mark_tex != null:
		var fh := float(_aim_mark_tex.get_height())
		var fr := int(t * 10.0) % 6
		var ms := AIM_MARK * sc
		cv.draw_texture_rect_region(_aim_mark_tex, Rect2(to - Vector2(ms, ms) * 0.5, Vector2(ms, ms)), Rect2(fr * fh, 0, fh, fh), Color(1, 1, 1, AIM_MARK_A))

func _leg_slow(u: Dictionary) -> float:
	return LEG_SLOW if t < float(u.get("leg_t", -100.0)) else 1.0

func _puppet_of(u: Dictionary) -> Puppet:
	return spr_p if String(u["side"]) == "p" else spr_e

## The part of u's rig a zone hits, and the point in it ([name, local pt]), or [].
func _zone_part(u: Dictionary, zone: String, jit := true) -> Array:
	var s := _puppet_of(u)
	if s == null or not s.has_rig() or s.view == null:
		return []
	var rig = s.rig
	if rig == null or not rig.visible or String(rig.view) != "side":
		return []
	var zp: Array = ZONE_PART.get(zone, ZONE_PART["chest"])
	var n := String(zp[0])
	if jit and zone == "legs" and randf() < 0.5 and rig.parts.has("shin_f"):
		n = "shin_f"
	if not rig.parts.has(n):
		return []
	var full: Rect2 = rig.part_rect(n)
	var fr: Vector2 = zp[1] + (Vector2(randf_range(-0.18, 0.18), randf_range(-0.12, 0.12)) if jit else Vector2.ZERO)
	return [n, Vector2(full.size.x * fr.x, full.size.y * fr.y) - (rig.parts[n]["pivot"] as Vector2)]

## Field transform of a rig part's local space.
func _part_xf(u: Dictionary, n: String) -> Transform2D:
	var s := _puppet_of(u)
	var spr: Sprite2D = s.rig.parts[n]["spr"]
	return get_global_transform().affine_inverse() * s.view.get_global_transform() \
		* Transform2D(0.0, s.view.offset) * spr.get_global_transform()

## Where an arrow aimed at a zone of tg lands on the field.
func _zone_pt(tg: Dictionary, zone: String) -> Vector2:
	var pt := _upos(tg)
	var zp := _zone_part(tg, zone)
	if zp.is_empty():
		var up := {"head": 26.0, "chest": 14.0, "legs": 5.0}
		return Vector2(pt.x, pt.y - float(up.get(zone, 14.0)) * pt.z)
	tg["aim_pt"] = zp
	return _part_xf(tg, String(zp[0])) * (zp[1] as Vector2)

func _zone_hit(a: Dictionary, tg: Dictionary, zone: String) -> void:
	match zone:
		"head":
			tg["hs_t"] = t
			tg["hh"] = t
			tg["hk"] = tg["side"] == "e" and tg["hp"] > 0
			# raised over the damage number so the two never print on top of each other
			_word_pops(tg, "HEADSHOT!", Color("#ff5a3a"), true, ZONE_WORD_LIFT * _fk())
			shake = maxf(shake, 5.0)
			cam_kick = maxf(cam_kick, 0.06)
			Sfx.play("crit")
		"legs":
			tg["leg_t"] = t + LEG_SLOW_T
			_word_pops(tg, "SLOWED!", Color("#e8c07a"), true, ZONE_WORD_LIFT * _fk())   # one word: a multi-word pop overlapped itself
	_stick(a, tg, zone)

## An arrow stays in tg where it hit: a sprite on that rig part, so it moves,
## falls and lies with him. Kept in tg["arrows_in"] so a rebuilt rig gets them back.
func _stick(a: Dictionary, tg: Dictionary, zone: String) -> void:
	var zp: Array = tg.get("aim_pt", [])
	tg.erase("aim_pt")
	if zp.is_empty():
		zp = _zone_part(tg, zone)
	if zp.is_empty():
		return
	var lst: Array = tg.get("arrows_in", [])
	if lst.size() >= STUCK_MAX:
		var old: Dictionary = lst.pop_front()
		if is_instance_valid(old.get("node")):
			(old["node"] as Node).queue_free()
	var n := String(zp[0])
	var xf := _part_xf(tg, n)
	# flight direction on the field (from the archer), a little ragged
	var pa := _upos(a)
	var pt := _upos(tg)
	var v := Vector2(pt.x - pa.x, (pt.y - pa.y) * 0.3).normalized().rotated(randf_range(-0.35, 0.35))
	var lv := xf.basis_xform_inv(v)
	var tex := _stuck_tex(a)
	if tex == null:
		return
	var rig = _puppet_of(tg).rig
	var rel: Transform2D = (rig as Node2D).get_global_transform().affine_inverse() * (rig.parts[n]["spr"] as Sprite2D).get_global_transform()
	var m := rel.basis_xform(lv.normalized()).length()
	var vis := float(tex.get_width()) * 0.68
	var sc := 0.2 * float(rig.height) / maxf(1.0, vis * maxf(m, 0.01))
	var e := {"n": n, "p": zp[1], "rot": lv.angle(), "s": sc, "tex": tex, "node": null}
	lst.append(e)
	tg["arrows_in"] = lst
	_place_stuck(tg, e)

func _place_stuck(u: Dictionary, e: Dictionary) -> void:
	var s := _puppet_of(u)
	if s == null or not s.has_rig() or not s.rig.parts.has(String(e["n"])):
		return
	var tex: Texture2D = e["tex"]
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	# the head is in the body: only the back two thirds show, tip at the point
	sp.region_enabled = true
	sp.region_rect = Rect2(0.0, 0.0, w * 0.68, h)
	sp.offset = Vector2(-w * 0.68, -h * 0.5)
	sp.position = e["p"]
	sp.rotation = float(e["rot"])
	sp.scale = Vector2.ONE * float(e["s"])
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.set_meta("stuck_arrow", true)
	(s.rig.parts[String(e["n"])]["spr"] as Sprite2D).add_child(sp)
	e["node"] = sp

## Keeps u's stuck arrows on its rig: puts back any a rebuilt rig lost and
## clears ones left from an earlier duel.
func _sync_stuck(u: Dictionary, s: Puppet) -> void:
	if s == null or not s.has_rig():
		return
	var lst: Array = u.get("arrows_in", [])
	var keep := {}
	for e in lst:
		if not is_instance_valid(e.get("node")):
			_place_stuck(u, e)
		if is_instance_valid(e.get("node")):
			keep[(e["node"] as Node).get_instance_id()] = true
	if lst.size() == int(u.get("stuck_seen", -1)):
		return
	u["stuck_seen"] = lst.size()
	for n in s.rig.parts:
		var spr = s.rig.parts[n].get("spr")
		if spr == null or not is_instance_valid(spr):
			continue
		for c in (spr as Node).get_children():
			if c.has_meta("stuck_arrow") and not keep.has(c.get_instance_id()):
				c.queue_free()

var _stuck_texs := {}
## The tail of the archer's own arrow (assets/art/fx/chars/<id>/arrow.png), else the shared one.
func _stuck_tex(a: Dictionary) -> Texture2D:
	var rid := ""
	var s := _puppet_of(a)
	if s != null and s.get("rig") != null:
		rid = String(s.rig.rig_id)
	var path := "%s/%s/arrow.png" % [SkillFx.DIR, rid]
	if rid == "" or not ResourceLoader.exists(path):
		path = "res://assets/art/fx/arrow_stuck.png"
	if not _stuck_texs.has(path):
		_stuck_texs[path] = load(path) if ResourceLoader.exists(path) else null
	return _stuck_texs[path]

## Shooters' stuck arrows: each Strike arrow stays in the foe; the third bursts.
func _stuck_arrow(a: Dictionary, tg: Dictionary) -> void:
	tg["stuck"] = int(tg.get("stuck", 0)) + 1
	if int(tg["stuck"]) < 3 or tg["hp"] <= 0:
		return
	tg["stuck"] = 0
	await _wait(0.12)
	if tg["hp"] <= 0:
		return
	_fx("burst", tg, {"c": "#4fd6b0"})
	shake = maxf(shake, 4.0)
	_float(tg, "Burst!", Color("#9ff0d4"), true)
	_impact(tg, _dmg(a, tg, 0.9, true))

## Slides from _move_to.
func _move_tick() -> void:
	for u in [p, e]:
		var mv: Dictionary = u["mv"]
		if mv.is_empty():
			continue
		var k := clampf((t - float(mv["t0"])) / float(mv["d"]), 0.0, 1.0)
		var q: Vector2 = (mv["a"] as Vector2).lerp(mv["b"], 1.0 - (1.0 - k) * (1.0 - k))
		u["x"] = q.x
		u["y"] = q.y
		if k >= 1.0:
			u["mv"] = {}

## A simple bot for the smoke test: dodge red zones, keep in reach, use moves when ready.
func _bot() -> Vector2:
	var dir := _dir_to(p, e)
	var sc := _sc()
	if String(e["st"]) == "wind":
		for z in e["zones"]:
			if _in_zone(p, z):
				var zc := _zone_centre(z)
				var vy := signf(float(p["y"]) - zc.y)
				if vy == 0.0:
					vy = 1.0 if float(p["y"]) < GY + BAND * 0.5 else -1.0
				if (vy > 0.0 and float(p["y"]) >= GY + BAND - 1.0) or (vy < 0.0 and float(p["y"]) <= GY + 3.0):
					vy = -vy
				var prog := (t - float(e["st_t"])) / float(e["wind"])
				if prog > 0.7 and can_act("slide"):
					p["last_dx"] = -dir   # slide out, away from the foe
					do_turn("slide")
				elif prog > 0.6 and can_act("guard"):
					do_turn("guard")
				return Vector2(-dir * 0.5, vy).normalized()
		return Vector2.ZERO
	# the jump (Moves.JUMP): strike at the top of a jump; jump now and then
	if airborne() and can_act("strike") and t - float(p["jump_t"]) > JUMP_T * 0.3:
		do_turn("strike")
	if not busy:
		var inr := _in_reach(p, e, _reach(p))
		if can_act("jump") and (inr or String(p["cls"]) == "shooters") and randf() < 0.02:
			do_turn("jump")
			return Vector2.ZERO
		var bm := ""
		for ma in ["m2", "m1"]:
			if can_act(ma) and (inr or _move_far(move_of(ma))):
				bm = ma
				break
		if p["hp"] < p["max"] * 0.3 and can_act("potion"):
			do_turn("potion")
		elif bm != "":
			do_turn(bm)
		elif can_act("skill2") and inr:
			do_turn("skill2")
		elif can_act("skill") and (inr or String(p["cls"]) == "knight"):
			do_turn("skill")
		elif inr and can_act("heavy"):
			do_turn("heavy")
		elif inr and can_act("strike"):
			do_turn("strike")
	var want_x := float(e["x"]) - dir * (minf(30.0 * sc, VW * 0.4) if String(p["cls"]) == "shooters" else _reach(p) * 0.7)
	var v := Vector2(want_x - float(p["x"]), float(e["y"]) - float(p["y"]))
	if v.length() < 3.0:
		return Vector2.ZERO
	return v.normalized()


# ---------------- drawing ----------------
## A fighter's feet on the ground, z = pixel scale of the sprite.
func _upos(u: Dictionary) -> Vector3:
	return Vector3(roundf(float(u.get("x", VW * 0.5))), roundf(float(u.get("y", GY + 3.0))), _sc())

func _unit_pos(side: String) -> Vector3:
	return _upos(p if side == "p" else e)

func _float(u: Dictionary, txt: String, col: Color, big: bool, style := "") -> void:
	var pos := _upos(u)
	if not _digit_txt(txt) and _letters_ok(txt):
		_word_pops(u, txt, col, big)
		return
	var l: Control
	if _digit_txt(txt):
		# pure numbers use Yahya's drawn digit sprites (assets/art/fx/digits.png)
		if style == "":
			style = "crit" if big and txt.ends_with("!") else ("heal" if txt.begins_with("+") else "normal")
		l = _digits(txt, style, (3.0 if style == "crit" else (2.7 if big else 2.5)) * _fk())
	elif _letters_ok(txt):
		# words use Yahya's drawn letters (assets/art/fx/letters.png), tinted
		l = _letters(txt, col, (1.8 if big else 1.6) * _fk())
	else:
		var lb := Label.new()
		lb.text = txt
		lb.add_theme_font_override("font", font)
		lb.add_theme_font_size_override("font_size", int(((36 if big else 32) if _has_digit(txt) else (26 if big else 20)) * _fk()))
		lb.add_theme_color_override("font_color", col)
		lb.add_theme_color_override("font_outline_color", Color("#0b0e14"))
		lb.add_theme_constant_override("outline_size", 7)
		l = lb
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# each line lives in its own holder so older numbers can be pushed up
	var hold := Control.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_child(l)
	var words := not _has_digit(txt)
	var side := -float(u.get("face", 1.0))
	hold.position = Vector2((pos.x - scroll) * PS - 30 + randf_range(-6, 6), maxf((pos.y - 36 * pos.z) * PS, _float_top()))
	if words:
		# one line of words at a time over each fighter (Yahya): a new one clears the last
		var key := "fl_" + String(u["side"])
		var old = get_meta(key, null)
		if is_instance_valid(old):
			var ol: Control = old
			if ol.has_meta("tw"):
				(ol.get_meta("tw") as Tween).kill()
			var ow := create_tween()
			ow.set_parallel(true)
			ow.tween_property(ol, "modulate:a", 0.0, 0.16)
			ow.tween_property(ol, "position:y", ol.position.y - 18, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			ow.chain().tween_callback(ol.get_parent().queue_free)
		set_meta(key, l)
	else:
		# damage numbers stack: a new one pushes the ones still in the air
		# up a step, so fast hits never land on top of each other
		var sk := "fn_" + String(u["side"])
		var st: Array = get_meta(sk, [])
		st = st.filter(func(o): return is_instance_valid(o))
		for o in st:
			var oh: Control = o
			create_tween().tween_property(oh, "position:y", oh.position.y - 36.0, 0.09).set_ease(Tween.EASE_OUT)
		hold.position.x += side * 8.0 * (st.size() % 2)
		st.append(hold)
		set_meta(sk, st)
	float_layer.add_child(hold)
	# keep the whole line on screen near the edges
	var lw := l.get_minimum_size().x
	if l.has_meta("digits"):
		# drawn lines sit centred over the fighter instead of starting at it
		hold.position.x += 30.0 - lw * 0.5
	hold.position.x = clampf(hold.position.x, 4.0 + lw * 0.15, maxf(4.0, get_viewport_rect().size.x - lw * 1.15 - 4.0))
	l.pivot_offset = l.get_minimum_size() * 0.5 if l.has_meta("digits") else Vector2(30, 14)
	var tw := create_tween()
	l.set_meta("tw", tw)
	tw.set_parallel(true)
	if words:
		# words rise in from below as they fade in, hold, then lift away and fade
		var y0 := l.position.y
		l.position.y = y0 + 16
		l.modulate.a = 0.0
		l.scale = Vector2(1.25, 1.25) if big else Vector2(1.05, 1.05)
		tw.tween_property(l, "position:y", y0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 1.0, 0.22)
		tw.tween_property(l, "position:y", y0 - 18, 0.3).set_delay(1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(1.0)
	elif big and txt.ends_with("!"):
		# critical hits: slam in large, shake, then rise and fade
		if l is Label:
			l.add_theme_font_size_override("font_size", 42)
			l.add_theme_constant_override("outline_size", 8)
			l.add_theme_color_override("font_outline_color", Color("#3a1600"))
		l.scale = Vector2(2.2, 2.2)
		l.modulate = Color(1.6, 1.4, 1.0)
		var bx := l.position.x
		tw.tween_property(l, "scale", Vector2(1.2, 1.2), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate", Color.WHITE, 0.25)
		var sh := create_tween()
		for i in 4:
			sh.tween_property(l, "position:x", bx + (5.0 if i % 2 == 0 else -5.0) * (1.0 - i * 0.2), 0.04)
		sh.tween_property(l, "position:x", bx, 0.04)
		tw.tween_property(l, "position:y", l.position.y - 48, 1.2).set_delay(0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.9)
	else:
		# numbers pop in, arc up and drift sideways, then fade
		l.scale = Vector2(0.4, 0.4)
		tw.tween_property(l, "scale", Vector2(1.3, 1.3) if big else Vector2(1.1, 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "position:y", l.position.y - 56, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "position:x", l.position.x + side * randf_range(8, 22), 1.1)
		tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(hold.queue_free)

## Words (status lines, move names) pop out one word at a time from above
## the fighter's head and fly back in a small arc, away from the foe (Yahya).
func _word_pops(u: Dictionary, txt: String, col: Color, big: bool, lift := 0.0) -> void:
	var pos := _upos(u)
	var back := -float(u.get("face", 1.0))
	# one line at a time over each fighter: a new line clears the last one
	# lifted words (HEADSHOT, leg hit) keep their own line, so a "Burst!" from the same hit can't wipe them
	var key := "fw_" + String(u["side"]) + ("_z" if lift != 0.0 else "")
	var olds: Array = get_meta(key, [])
	for o in olds:
		if is_instance_valid(o):
			var oc: Control = o
			if oc.has_meta("tw"):
				(oc.get_meta("tw") as Tween).kill()
			var ow := create_tween()
			ow.tween_property(oc, "modulate:a", 0.0, 0.12)
			ow.tween_callback(oc.queue_free)
	var group: Array = []
	var head := Vector2((pos.x - scroll) * PS, maxf((pos.y - 36 * pos.z) * PS - 16.0 - lift, _float_top() + 14.0))
	var vw := get_viewport_rect().size.x
	var i := 0
	for w in txt.split(" ", false):
		var box := _letters(String(w), col, (1.55 if big else 1.35) * _fk())
		var bw := box.custom_minimum_size.x
		# later words start a step higher so they never run into the one before
		var y0 := head.y - 15.0 * _fk() * i
		var hold := Control.new()
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.add_child(box)
		float_layer.add_child(hold)
		hold.position = Vector2(clampf(head.x - bw * 0.5, 4.0, maxf(4.0, vw - bw - 4.0)), y0)
		box.pivot_offset = box.custom_minimum_size * 0.5
		box.scale = Vector2(0.3, 0.3)
		hold.modulate.a = 0.0
		var d := 0.35 * i
		var x1 := clampf(hold.position.x + back * 70.0, 4.0, maxf(4.0, vw - bw - 4.0))
		var tw := create_tween()
		hold.set_meta("tw", tw)
		tw.set_parallel(true)
		tw.tween_property(hold, "modulate:a", 1.0, 0.1).set_delay(d)
		tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# the arc: drift back the whole time, rise then settle a little
		tw.tween_property(hold, "position:x", x1, 1.0).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(hold, "position:y", y0 - 30.0, 0.45).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(hold, "position:y", y0 - 16.0, 0.5).set_delay(d + 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hold, "modulate:a", 0.0, 0.3).set_delay(d + 0.8)
		tw.chain().tween_callback(hold.queue_free)
		group.append(hold)
		i += 1
	set_meta(key, group)

## Floating words and numbers grow with the screen so they keep their size in
## landscape (Yahya): 1.0 at the 405 px tall base, up to 1.35.
func _fk() -> float:
	return clampf(get_viewport_rect().size.y / 405.0, 1.0, 1.35)

## The highest a floating line may start: under the health frames and the tip
## line, so nothing pops up hidden behind the HUD.
func _float_top() -> float:
	var vs := get_viewport_rect().size
	return 150.0 if vs.x > vs.y else 0.0

func _digit_txt(txt: String) -> bool:
	var body := txt.trim_prefix("+").trim_suffix("!")
	return body != "" and body.is_valid_int() and not body.begins_with("-")

static var _digit_tex: Texture2D

## A row of drawn digit sprites for txt ("123", "+45", "88!") in one style.
func _digits(txt: String, style: String, sc: float) -> Control:
	if _digit_tex == null:
		_digit_tex = load("res://assets/art/fx/digits.png")
	var row := maxi(0, DigitData.ROWS.find(style))
	var bounds: Array = DigitData.BOUNDS[DigitData.ROWS[row]]
	var c := DigitData.CELL
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("digits", true)
	var x := 0.0
	for ch in txt:
		var gi := DigitData.GLYPHS.find(ch)
		if gi < 0:
			continue
		var bd: Array = bounds[gi]
		var w := int(bd[1]) - int(bd[0])
		var at := AtlasTexture.new()
		at.atlas = _digit_tex
		at.region = Rect2(gi * c + int(bd[0]), row * c, w, c)
		var tr := TextureRect.new()
		tr.texture = at
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.position = Vector2(x, 0)
		tr.size = Vector2(w, c) * sc
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		box.add_child(tr)
		# glyphs overlap by one outline pixel so they read as one number
		x += (w - 1) * sc
	box.custom_minimum_size = Vector2(x + sc, c * sc)
	box.size = box.custom_minimum_size
	return box

static var _letter_tex: Texture2D

func _letters_ok(txt: String) -> bool:
	for ch in txt.to_upper():
		if ch != " " and not LetterData.RECTS.has(ch) and not (ch >= "0" and ch <= "9"):
			return false
	return true

## A line of drawn letters (white art tinted to col); digits inside words
## come from the plain digit row so "Shock 18" reads as one line.
func _letters(txt: String, col: Color, sc: float) -> Control:
	if _letter_tex == null:
		_letter_tex = load("res://assets/art/fx/letters.png")
	if _digit_tex == null:
		_digit_tex = load("res://assets/art/fx/digits.png")
	var h := LetterData.H
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("digits", true)
	box.modulate = Color(col.r, col.g, col.b).lerp(Color.WHITE, 0.15)
	var x := 0.0
	for ch in txt.to_upper():
		if ch == " ":
			x += 4 * sc
			continue
		var at := AtlasTexture.new()
		var w := 0
		if ch >= "0" and ch <= "9":
			var gi := DigitData.GLYPHS.find(ch)
			var bd: Array = DigitData.BOUNDS["normal"][gi]
			w = int(bd[1]) - int(bd[0])
			at.atlas = _digit_tex
			# digit ink starts 3 px down its 16 px cell; letters start at the top
			at.region = Rect2(gi * DigitData.CELL + int(bd[0]), 3, w, h)
		else:
			var rc: Array = LetterData.RECTS[ch]
			w = int(rc[1])
			at.atlas = _letter_tex
			at.region = Rect2(int(rc[0]), 0, w, h)
		var tr := TextureRect.new()
		tr.texture = at
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.position = Vector2(x, 0)
		tr.size = Vector2(w, h) * sc
		box.add_child(tr)
		x += (w - 1) * sc
	box.custom_minimum_size = Vector2(x + sc, h * sc)
	box.size = box.custom_minimum_size
	return box

func _has_digit(txt: String) -> bool:
	for ch in txt:
		if ch >= "0" and ch <= "9":
			return true
	return false

func _process(delta: float) -> void:
	if not active:
		return
	if ult_freeze:
		return   # the world-map ultimate cut: the duel stands still, Ultimate runs the camera
	t += delta
	_layout()
	if not p.is_empty() and float(p.get("air_sk", -1.0)) >= 0.0 and t - float(p["air_sk"]) < AIR_HANG:
		# a skill used in the air: the jump holds where it is while it plays
		p["jump_t"] = float(p["jump_t"]) + delta
	# low life: a heavy heartbeat
	if not over and not p.is_empty() and p["hp"] > 0 and float(p["hp"]) < float(p["max"]) * 0.25 and t >= beat_t:
		beat_t = t + 1.1
		Sfx.play("heartbeat")
	# the extra zoom closes in on cam_focus; the camera is anchored top-left so
	# shift it to keep that point still on screen
	var rd := minf(delta, 0.05) / maxf(0.05, Engine.time_scale / maxf(0.01, ts_base))
	cam_kick = maxf(0.0, cam_kick - rd * 0.22)
	punch = punch.move_toward(Vector2.ZERO, rd * 14.0)
	# the camera follows whoever is doing a skill or move (Yahya)
	var acting := not cam_actor.is_empty() and cur_act in ["skill", "skill2", "move"] and not over
	if not p.is_empty() and acting:
		var ap := _upos(cam_actor)
		var want := Vector2(ap.x + float(cam_actor["face"]) * 8.0 * ap.z, ap.y - 18.0 * ap.z)
		cam_focus = cam_focus.lerp(want, 0.15) if cam_kick > 0.03 else want
		cam_kick = maxf(cam_kick, 0.12)
	_scroll_tick(delta, acting)
	var oz := open_zoom()
	var z := (1.0 + cam_kick) * oz
	var focus := cam_focus
	if oz < 1.0 and not p.is_empty():
		# the opening shot stands back from the middle of the two fighters,
		# its top edge held so the sky never runs out
		focus = Vector2((float(p["x"]) + float(e["x"])) * 0.5, 0.0)
	cam.zoom = Vector2(PS, PS) * z
	# zoom about the focus with the top-left anchor at the scroll position
	var base := Vector2(scroll, 0.0)
	cam.position = base + (focus - base) * (1.0 - 1.0 / z)
	# the camera rises with the hero's jump (Yahya) and comes down with him
	var rise := float(p.get("lift", 0.0)) * JUMP_CAM if not p.is_empty() else 0.0
	cam_rise = lerpf(cam_rise, rise, 1.0 - exp(-minf(delta, 0.05) * 20.0))
	cam.position.y -= roundf(cam_rise)
	shake = maxf(0.0, shake - delta * 30.0)
	var sk := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.3 else Vector2.ZERO
	if p.is_empty():
		cam.offset = (sk + punch).round()
		return
	_win_cam()
	cam.offset = (sk + punch).round()
	if arena_mode and arena_ui != null and is_instance_valid(arena_ui):
		arena_ui.queue_redraw()
	if arena_mode and not over and not round_break and t >= fight_at and t - fight_at > ROUND_T:
		_round_timeout()
	if arena_mode and backdrop.get("arena", false) and not over:
		# the stands fill as the duel goes on (Yahya): people walk in at the
		# start, half full by round 2, packed for the deciding round
		var fr := clampf((t - fight_at) / ROUND_T, 0.0, 1.0)
		var r := clampi(round_no, 1, 3) - 1
		Backdrops.set_crowd(lerpf([0.15, 0.5, 0.85][r], [0.5, 0.85, 1.0][r], fr))
	if net and not over:
		_net_send()
	if not over and not round_break and t >= fight_at and p["hp"] > 0 and e["hp"] > 0 and (net_go or not net):
		if not _entry_said:
			_entry_said = true
			VoiceLines.entry()   # Saladin & co. speak as the fight begins
		_hero_tick(delta)
		if net:
			_net_foe_tick(delta)
		else:
			_foe_tick(delta)
		_status_tick()
		_ult_check()
	else:
		p["moving"] = false
		e["moving"] = false
	_move_tick()
	_separate()
	spear.tick(delta)
	for pair in [[p, spr_p], [e, spr_e]]:
		var u: Dictionary = pair[0]
		var s: Puppet = pair[1]
		var other: Dictionary = e if u["side"] == "p" else p
		var pos := _upos(u)
		var sc := pos.z * (1.2 if u["boss"] else 1.0)
		var f := float(u["face"])
		var dx := 0.0
		var k: float = (t - u["lunge"]) / float(u.get("ldur", 0.34))
		if u["side"] == "p" and _aiming() and not busy:
			# the held draw: pinned here, or a slow frame (big delta) carried k
			# past the loose (0.6) and the string showed let go while he walked
			k = 0.5
		if k >= 0.0 and k < 1.0:
			# draw back first (anticipation), drive in, then settle past the
			# start for a beat (follow-through)
			var ld := float(u["ld"])
			if k < 0.16:
				dx = -sin(k / 0.16 * PI) * ld * 0.16
			elif k < 0.86:
				dx = sin((k - 0.16) / 0.7 * PI) * ld
			else:
				dx = -sin((k - 0.86) / 0.14 * PI) * ld * 0.06
		var sh := 0.0
		var hh := t - float(u.get("hh", -100.0))
		if hh < 0.38:
			# heavy blows rattle harder and longer than light ones
			sh = round(sin(t * 110.0) * 3.0 * (1.0 - hh / 0.38))
		elif t - u["flash"] < 0.26:
			sh = round(sin(t * 120.0) * 2.0)
		var dead := 0.0
		if u["hp"] <= 0 and u["dead"] >= 0.0:
			dead = minf(1.0, (t - u["dead"]) / 1.0)
		var dy := 0.0
		var fl := f < 0.0
		var mp: Dictionary = u.get("mp", {})
		var mk := -1.0
		if not mp.is_empty():
			mk = (t - float(mp["t0"])) / float(mp["d"])
			if mk >= 1.0:
				mk = -1.0
		if u["side"] == "p":
			_weapon_tick()
		# the jump lifts the whole fighter (high over the roofs, Yahya)
		var jt := t - float(u.get("jump_t", -100.0))
		var jl := 0.0
		if jt >= 0.0 and jt < JUMP_T and u["hp"] > 0:
			jl = Rig.jump_lift(jt / JUMP_T) / Rig.JUMP_H * JUMP_WORLD * sc
		u["lift"] = jl
		dy -= jl
		_aim_head(u, other, s, delta)
		# puppet animation: what is this unit doing right now?
		var ft: float = t - u["flash"]
		if u["hp"] <= 0:
			s.pose("die", dead, t)
		elif not (u["dk"] as Dictionary).is_empty():
			# drinking a potion (_drink)
			var dkk := clampf((t - float(u["dk"]["t0"])) / float(u["dk"]["d"]), 0.0, 1.0)
			if s.has_rig() and s.has_method("move_pose"):
				s.move_pose("drink", dkk, t)
			else:
				s.pose("idle", 0.0, t)
		elif mk >= 0.0:
			var mo := _move_pose(s, String(mp["n"]), mk, sc)
			dx += mo.x
			dy += mo.y
			if String(mp["n"]) == "spin" and mo == Vector2.ZERO and not s.has_method("move_pose") and int(mk * 10.0) % 2 == 1:
				fl = not fl
		elif t - float(u.get("jump_t", -100.0)) < JUMP_T or (float(u.get("jatk", -100.0)) >= 0.0 and t - float(u["jatk"]) < AIR_ATK_T and t - float(u["jump_t"]) < JUMP_T + AIR_ATK_T):
			# the jump (Moves.JUMP), with its air attack when Strike was pressed up there
			var jk := minf(1.0, (t - float(u["jump_t"])) / JUMP_T)
			var ja := float(u.get("jatk", -100.0))
			var rg = s.get("rig")
			if rg != null:
				rg.set("jump_atk", (t - ja) / AIR_ATK_T if ja >= 0.0 and t - ja < AIR_ATK_T else -1.0)
				rg.set("jump_out", true)   # battle lifts the fighter itself (jl above)
			s.pose("jump", jk, t)
		elif t - float(u["slide_t"]) < SLIDE_T:
			s.pose("slide", (t - float(u["slide_t"])) / SLIDE_T, t)
		elif t - float(u["kd"]) < float(u["kd_d"]):
			# an ultimate's throw: battle moved him, so the rig stays on his spot and lies longer
			var ku := bool(u.get("kd_ult", false))
			_knock_still(s, ku)
			s.pose("knock", Ultimate.kn_k(t - float(u["kd"])) if ku else (t - float(u["kd"])) / float(u["kd_d"]), t)
		elif t - float(u.get("sk", -100.0)) < SHOVE_T:
			# a skill shove wins over his own wind-up or blow
			s.pose("shoved", (t - float(u["sk"])) / SHOVE_T, t)
		elif k >= 0.0 and k < 1.0:
			s.pose("attack", k, t)
		elif String(u["st"]) == "wind" and u["side"] == "e":
			# hold the weapon back while the warning zone fills up
			# a spear spins overhead while the zone fills (the whirl up to its cock)
			var wk := 0.46 if String(u["cls"]) == "spears" else 0.34
			s.pose("attack", wk * clampf((t - float(u["st_t"])) / float(u["wind"]) * 1.4, 0.0, 1.0), t)
		elif u["guard"]:
			# the parry: a blow taken on the guard flashes and skids back
			s.pose("parry", 0.15 + 0.35 * ft / 0.3 if ft >= 0.0 and ft < 0.3 else 0.5, t)
		elif hh >= 0.0 and hh < (STAG_T if u.get("hk", false) else STAG_T * 0.5) and t - float(u.get("sk", -100.0)) > STAG_T:
			s.pose("stagger", hh / STAG_T, t)
		elif ft >= 0.0 and ft < HIT_T:
			s.pose("hit", ft / HIT_T, t)
		elif other["hp"] <= 0:
			if u["side"] == "p" and Data.S != null and String(Data.S["cls"]) == "spears" and Moves.rank("cyclone_twirl") > 0 and s.rig != null and s.rig.visible:
				# Cyclone Twirl learned: the spear is twirled in victory
				s.move_pose("twirl_win", fposmod(maxf(0.0, t - float(other["dead"])) / Rig.TWIRL_WIN_T, 1.0), t)
			elif u["side"] == "p" and Data.S != null and s.rig != null and s.rig.visible:
				# each class's own victory (Rig.WIN): played once, then held
				var wk := maxf(0.0, t - float(other["dead"]) - WIN_DELAY) / Rig.WIN_T
				var em := Emotes.equipped()
				if wk >= 1.0 and em != "" and _win_cls() != "":
					if s.rig.plant_pal.is_empty():
						s.rig.plant_pal = Emotes.plant_pal(String(p.get("el", "")))
					# then the collectible victory pose, played once
					s.move_pose("emote_" + em, minf(0.999, (wk - 1.0) * Rig.WIN_T / float(Rig.EMOTE_T.get(em, 2.0))), t)
				else:
					s.move_pose("win_" + String(Data.S["cls"]), wk, t)
			else:
				s.pose("cheer", 0.0, t)
		elif u["moving"]:
			s.pose("walk", 0.0, t)
		else:
			s.pose("idle", 0.0, t + (0.5 if u["side"] == "e" else 0.0))
		# a lunge or move pose never pushes the body into the other fighter
		if other["hp"] > 0 and absf(float(other["y"]) - float(u["y"])) < DEPTH_HIT and dx * f != 0.0:
			var toward := signf(float(other["x"]) - float(u["x"]))
			if signf(dx * f) == toward:
				var room := maxf(0.0, absf(float(other["x"]) - float(u["x"])) - VIS_GAP * sc)
				dx = signf(dx) * minf(absf(dx), room)
		# body is 14 px wide, its left edge sits 7 px left of the unit's centre
		dy += wounds.hop(u, t)
		s.place(round(pos.x + dx * f - 7 * sc + sh), round(pos.y - 23 * sc + (0.0 if s.has_rig() else dead * 6 * sc) + dy), sc, fl)
		s.modulate = _hit_tint(t - float(u["flash"]), dead)
		# after his ultimate a commander glows gold round the edges for 3 s (Yahya), pulsing, then fades
		var gt := t - float(u.get("glow_t", -100.0))
		if gt >= 0.0 and gt < GLOW_T + 0.6:
			s.set_glow((0.75 + 0.25 * sin(gt * 9.0)) * (1.0 - clampf((gt - GLOW_T) / 0.6, 0.0, 1.0)))
		elif u.has("glow_t"):
			s.set_glow(0.0)
		# the one nearer the bottom of the screen stands in front
		s.z_index = 3 if pos.y > float(other["y"]) or (pos.y == float(other["y"]) and u["side"] == "p") else 2
		_track_tip(u)
		# how the weapon tip moved this frame (the slash arc follows it)
	if not over and not round_break:
		_clash_tick()
	for sp in sparks:
		sp["p"] = sp["p"] + sp["v"]
		sp["v"] = sp["v"] + Vector2(0, 0.15)
		sp["l"] -= 1
	sparks = sparks.filter(func(x): return x["l"] > 0)
	gfx = gfx.filter(func(x): return t - float(x["t0"]) < 6.0 / float(x["fps"]))
	anims = anims.filter(func(x): return t - float(x["t0"]) < float(_fx_sheet(x["id"])["n"]) / float(_fx_sheet(x["id"])["fps"]))
	gfx_front.queue_redraw()
	_drip_tick(minf(delta, 0.05))
	if not p.is_empty():
		wounds.tick(minf(delta, 0.05))
	arrows = arrows.filter(func(x): return t - x["t0"] < x["d"] + ARROW_STICK)
	queue_redraw()

func _draw() -> void:
	if p.is_empty():
		return
	var w := ceilf(VW) + 1
	var h := ceilf(VH) + 1
	var gy := GY
	# what the camera sees right now: more than one screen while it stands
	# back (opening shot) or rises with a jump
	var vz := maxf(0.01, cam.zoom.y / PS)
	var vtop := minf(0.0, floorf(cam.position.y) - 4.0) if cam.position.y < -0.5 else 0.0
	var vbot := maxf(h, ceilf(cam.position.y + VH / vz) + 4.0)
	Backdrops.view_top = vtop
	if vtop < 0.0:
		# above the picture: its sky colour, a little deeper higher up
		# (painted backdrops draw their own sky on up, Backdrops._sky_above)
		var sky: Color = Backdrops.sky_top(backdrop) if not backdrop.is_empty() and not e.get("boss", false) else Color("#1b1620")
		var x0 := floorf(cam.position.x) - 8.0
		var ww := VW / vz + 16.0
		draw_polygon(PackedVector2Array([Vector2(x0, vtop), Vector2(x0 + ww, vtop), Vector2(x0 + ww, 1.0), Vector2(x0, 1.0)]),
			PackedColorArray([sky.darkened(0.18), sky.darkened(0.18), sky, sky]))
	# a painted backdrop lives in world space: layers at their own depth,
	# flickering lights, weather and birds (Backdrops.draw_world)
	if not e.get("boss", false) and not backdrop.is_empty():
		Backdrops.draw_world(self, backdrop, w, vbot, gy, t, scroll)
		Backdrops.view_top = 0.0
	else:
		# the backdrop repeats across the wide arena, every other copy mirrored so
		# the seams match
		var i0 := int(floor(scroll / w)) - 1
		for i in range(i0, i0 + 3):
			if i % 2 == 0:
				draw_set_transform(Vector2(i * w, 0.0))
			else:
				draw_set_transform(Vector2((i + 1) * w, 0.0), 0.0, Vector2(-1.0, 1.0))
			if e.get("boss", false):
				_draw_dungeon(w, h, gy)
			else:
				_draw_field(w, h, gy)
	draw_set_transform(Vector2.ZERO)
	# blood is always behind the fighters and their effects (Yahya)
	_draw_splats()
	wounds.draw_ground(self)
	_draw_puddles()
	_paint_drops()
	_draw_bones()
	if SHOW_ZONES:
		_draw_zones()
	_draw_units()
	_draw_beams(w, gy)
	var kf := t - kill_flash
	if kf >= 0.0 and kf < 0.18:
		draw_rect(Rect2(scroll - 20, -20, w + 40, h + 40), Color(1, 1, 1, 0.55 * (1.0 - kf / 0.18)))

## The foe's red warning zones: they fill up as the attack winds up.
func _draw_zones() -> void:
	if String(e.get("st", "")) != "wind":
		return
	var prog := clampf((t - float(e["st_t"])) / float(e["wind"]), 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 18.0)
	var edge := Color(1.0, 0.32, 0.25, 0.7 + 0.3 * pulse)
	for z in e["zones"]:
		if z.has("r"):
			var r: Rect2 = z["r"]
			draw_rect(r, Color(0.85, 0.08, 0.06, 0.16 + 0.08 * pulse))
			var fr := r
			fr.size.x = roundf(r.size.x * prog)
			if float(e["face"]) < 0.0:
				fr.position.x = r.end.x - fr.size.x
			draw_rect(fr, Color(1.0, 0.18, 0.1, 0.32))
			draw_rect(r, edge, false, 1.0)
		else:
			var c: Vector2 = z["c"]
			var rad := float(z["rad"])
			draw_set_transform(c, 0.0, Vector2(1.0, 0.55))
			draw_circle(Vector2.ZERO, rad, Color(0.85, 0.08, 0.06, 0.16 + 0.08 * pulse))
			draw_circle(Vector2.ZERO, rad * prog, Color(1.0, 0.18, 0.1, 0.32))
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 36, edge, 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_field(w: float, h: float, gy: float) -> void:
	if not backdrop.is_empty():
		Backdrops.draw(self, backdrop, w, h, gy, t)
		return
	var rg := Data.region(n)
	var a := Color(rg["sky"][0])
	var b := Color(rg["sky"][1])
	for i in 6:
		draw_rect(Rect2(0, floor(gy * i / 6.0), w, ceil(gy / 6.0) + 1), a.lerp(b, i / 5.0))
	draw_rect(Rect2(round(w * 0.78), round(h * 0.12), 12, 12), Color("#fff6d0"))
	draw_rect(Rect2(round(w * 0.78) - 2, round(h * 0.12) + 2, 16, 8), Color("#fff6d0"))
	for i in 3:
		var cx := fposmod(t * 6.0 * (i + 1) + i * w * 0.4, w + 60) - 30
		var cy := roundf(h * (0.1 + i * 0.07))
		draw_rect(Rect2(round(cx), cy, 24, 4), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(round(cx) + 5, cy - 3, 14, 3), Color(1, 1, 1, 0.35))
	for L in 2:
		var col := Color(rg["m"][L])
		for x in int(w):
			var hv: float = hills[x % hills.size()][L]
			var y := roundf(gy - (14.0 if L == 1 else 34.0) - hv)
			draw_rect(Rect2(x, y, 1, gy - y), col)
	var tree_a := Color("#3f8a42")
	var tree_b := Color("#2a6a30")
	var x0 := -6
	while x0 < w:
		var r := 6
		draw_circle(Vector2(x0 + 5, gy - r + 1), r, tree_b)
		draw_circle(Vector2(x0 + 4, gy - r), r - 2, tree_a)
		x0 += 11
	draw_rect(Rect2(0, gy, w, h - gy), Color(rg["dt"]))
	draw_rect(Rect2(0, gy, w, 4), Color(rg["gr"]))
	for x in range(0, int(w), 3):
		draw_rect(Rect2(x, gy + 4, 1, 1 + (x * 7) % 3), Color(rg["gr"]))
	for i in int(w * (h - gy) / 40.0):
		draw_rect(Rect2(int(abs(sin(i * 12.9898) * 43758.5453)) % int(w), gy + 6 + int(abs(sin(i * 78.233) * 12345.678)) % maxi(1, int(h - gy - 6)), 2, 1), Color(0, 0, 0, 0.13))


## The fighter's own shape cast on the ground (Yahya, Dec 14): the rig's picture,
## black and see-through, laid back and to the right (light from the top left),
## so the shadow moves with every pose. A small dark spot stays under the feet.
const SHADOW_SKEW := Vector2(-0.85, 0.16)   # where the head's shadow goes, per px of height
const SHADOW_A := 0.42

func _draw_shadow(u: Dictionary, pos: Vector3) -> void:
	var sc := pos.z
	var s: Puppet = spr_p if u["side"] == "p" else spr_e
	var vw: Sprite2D = s.view if s != null else null
	if s != null and s.has_rig() and vw != null and vw.visible and s.visible:
		var xf: Transform2D = get_global_transform().affine_inverse() * vw.get_global_transform()
		var feet := Vector2(xf.origin.x, pos.y)
		var m := Transform2D(Vector2(1.0, 0.0), SHADOW_SKEW, feet) * Transform2D(0.0, -feet)
		var tex := vw.texture
		# drawn twice, a pixel apart, for a softer edge
		for o in [Vector2(-0.5, 0.0), Vector2(0.5, 0.0)]:
			draw_set_transform_matrix(Transform2D(0.0, o) * m * xf)
			draw_texture(tex, vw.offset, Color(0, 0, 0, SHADOW_A))
		draw_set_transform(Vector2(pos.x, pos.y), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 5.5 * sc, Color(0, 0, 0, 0.2))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_set_transform(Vector2(pos.x, pos.y), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 7.0 * sc, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const HERO_RING := false   # the gold ring under the hero in battle

func _draw_units() -> void:
	# shadows and guard rings
	for u in [p, e]:
		var pos := _upos(u)
		var sc := pos.z
		var f := float(u["face"])
		_draw_shadow(u, pos)
		if HERO_RING and u["side"] == "p" and u["hp"] > 0:
			# a small gold ring under the hero so you always find yourself (off: Yahya, Dec 17)
			draw_set_transform(Vector2(pos.x, pos.y), 0.0, Vector2(1.0, 0.35))
			draw_arc(Vector2.ZERO, 8.0 * sc, 0.0, TAU, 32, Color(1.0, 0.82, 0.3, 0.55), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if u["guard"] or u["immune"]:
			var gc := Color(0.95, 0.69, 0.23, 0.45) if u["immune"] else Color(0.56, 0.83, 1.0, 0.4)
			var gx := pos.x + f * 9 * sc
			for j in range(-8, 9):
				draw_rect(Rect2(gx + f * round(cos(j / 8.0) * 3 * sc) - sc, pos.y - 10 * sc + j * sc, sc, sc), gc)
		if u["buff"] > 0:
			draw_rect(Rect2(pos.x - 8 * sc, pos.y - 21 * sc, 16 * sc, 22 * sc), Color(0.95, 0.69, 0.23, 0.18))
	for ar in arrows:
		if ar.get("orb", false):
			# a glowing orb with a short tail, no arc; gone when it lands
			var k: float = (t - ar["t0"]) / ar["d"]
			if k > 1.0:
				continue
			var q: Vector2 = ar["a"].lerp(ar["b"], k)
			var op := Treasury.fx_pal(String(ar.get("fx", "bloodmoon")))
			for i in 5:
				var tq: Vector2 = ar["a"].lerp(ar["b"], maxf(0.0, k - i * 0.05))
				var rr := 4.0 - i * 0.6
				draw_circle(tq, rr + 2.0, Color(op[3], 0.25 * (1.0 - i / 5.0)))
				draw_circle(tq, rr, Color(op[2], 0.6 * (1.0 - i / 5.0)))
			draw_circle(q, 6.0, Color(op[3], 0.45))
			draw_circle(q, 4.0, op[2])
			draw_circle(q, 2.0, op[0])
			continue
		_draw_arrow(ar)
	_draw_gfx(self, true)
	for sp in sparks:
		var ss := float(sp.get("s", 1))
		draw_rect(Rect2(round(sp["p"].x), round(sp["p"].y), ss, ss), sp["c"])


## How long an arrow stays stuck where it landed, shaking, before it goes.
const ARROW_STICK := 0.4
const ARROW_ARC := 12.0

func _arrow_at(ar: Dictionary, k: float) -> Vector2:
	var q: Vector2 = ar["a"].lerp(ar["b"], k)
	q.y -= sin(k * PI) * ARROW_ARC
	return q

## An arrow in flight: almost one frame of travel, so it is drawn as a long
## smear along its arc, nose along the path. When it lands it sticks and
## shivers (the follow-through), then fades.
func _draw_arrow(ar: Dictionary) -> void:
	var age: float = t - ar["t0"]
	var dur: float = ar["d"]
	var k := minf(1.0, age / dur)
	var q := _arrow_at(ar, k)
	if float(ar.get("glow", 0.0)) > 0.0 and age <= dur:
		var gl := float(ar["glow"])
		draw_circle(q, 3.0 + gl * 5.0, Color(0.31, 0.84, 0.69, 0.35))
		draw_circle(q, 1.5 + gl * 2.5, Color(0.84, 1.0, 0.95, 0.85))
	var span: Vector2 = ar["b"] - ar["a"]
	var tg := (span + Vector2(0, -ARROW_ARC * PI * cos(k * PI))).normalized()
	var al := 1.0
	if age > dur:
		# stuck: the tail wags round the point, less and less
		var s := (age - dur) / ARROW_STICK
		tg = tg.rotated(sin(s * 34.0) * 0.45 * pow(1.0 - s, 1.5))
		al = 1.0 - smoothstep(0.7, 1.0, s)
	else:
		# the smear: the path just flown, fading back to the bow
		var k0 := maxf(0.0, k - 0.45)
		if ar.has("trail"):
			_ember_trail(ar, k)
		for i in 6:
			var u0 := lerpf(k0, k, float(i) / 6.0)
			var u1 := lerpf(k0, k, float(i + 1) / 6.0)
			var a0 := _arrow_at(ar, u0)
			var a1 := _arrow_at(ar, u1)
			if ar.has("trail"):
				break
			if ar.has("fx"):
				# the worn weapon effect tints the smear
				var fp := Treasury.fx_pal(String(ar["fx"]))
				draw_line(a0, a1, Color(fp[3], 0.1 + 0.08 * float(i)), 3.0)
				draw_line(a0, a1, Color(fp[1], 0.15 + 0.12 * float(i)), 1.0)
			else:
				draw_line(a0, a1, Color(1, 1, 1, 0.08 + 0.07 * float(i)), 1.0)
	# Yahya's arrow drawn in 8 directions: pick the nearest, so the pixels stay crisp
	var ang := tg.angle()
	var idx := posmod(int(roundf(ang / (PI / 4.0))), 8)
	var tx := _arrow_tex(idx, String(ar.get("own", "")))
	if tx != null:
		var c := q - tg * ARROW_LEN * 0.5
		var rest := 0.0
		if age > dur:
			rest = ang - float(idx) * PI / 4.0  # the wag turns the sprite a little
		draw_set_transform(c, wrapf(rest, -PI, PI))
		draw_texture_rect(tx, Rect2(-ARROW_BOX * 0.5, -ARROW_BOX * 0.5, ARROW_BOX, ARROW_BOX), false, Color(1, 1, 1, al))
		draw_set_transform(Vector2.ZERO)
		return
	var tail := q - tg * 9.0
	draw_line(tail, q - tg * 1.5, Color("#c9a26b", al), 1.0)
	draw_line(q - tg * 2.0, q, Color(1, 1, 1, al), 2.0)
	var sd := Vector2(-tg.y, tg.x)
	draw_line(tail, tail - tg * 2.0 + sd * 1.5, Color("#e8e2d0", al), 1.0)
	draw_line(tail, tail - tg * 2.0 - sd * 1.5, Color("#e8e2d0", al), 1.0)

## A character's own arrow trail (skill_fx_edits "shot" -> "trail", Tarkhan Attila):
## a long streak of fire from the bow, hot at the arrow, with ash flakes drifting
## up behind it. {"c": outer flame, "c2": hot core, "ash": flake colour}
func _ember_trail(ar: Dictionary, k: float) -> void:
	var tr: Dictionary = ar["trail"]
	var co := Color(String(tr.get("c", "#ff4a14")))
	var c2 := Color(String(tr.get("c2", "#ffd27a")))
	var ash := Color(String(tr.get("ash", "#4a4040")))
	var sc := _sc()
	var k0 := maxf(0.0, k - 0.6)
	var n := 9
	for i in n:
		var f0 := float(i) / n
		var f1 := float(i + 1) / n
		var a0 := _arrow_at(ar, lerpf(k0, k, f0))
		var a1 := _arrow_at(ar, lerpf(k0, k, f1))
		var w := 1.0 + 3.0 * f1
		draw_line(a0, a1, Color(co, 0.08 + 0.32 * f1), w * 1.6 * sc)
		draw_line(a0, a1, Color(c2, 0.05 + 0.55 * f1 * f1), maxf(1.0, w * 0.5 * sc))
	# ash and embers: fixed per arrow (seeded by its start), rising as they fall behind
	var seed := int(absf((ar["a"] as Vector2).x * 13.0 + (ar["a"] as Vector2).y * 7.0))
	for j in 8:
		var u := lerpf(k0, k, fmod(float(j) * 0.37 + float(seed % 97) * 0.01, 1.0))
		var p := _arrow_at(ar, u)
		var back := k - u
		var off := Vector2(sin(float(seed + j * 31)) * 3.0, -back * 26.0) * sc
		var a := clampf(1.0 - back * 1.6, 0.0, 1.0)
		var col := c2 if j % 3 == 0 else (co if j % 3 == 1 else ash)
		draw_circle(p + off, (0.9 if j % 3 == 2 else 0.7) * sc, Color(col, a * 0.9))

const ARROW_LEN := 11.0   # tip to nock, in field pixels
const ARROW_BOX := 13.2   # the 42 px sprite cell (arrow ~35 px of it) drawn this big
var _arrow_texs: Array = []
var _own_arrow_texs := {}   # rig id -> its own 8 arrows (assets/art/fx/chars/<id>/arrow_<k>.png)

func _arrow_tex(i: int, own := "") -> Texture2D:
	if own != "":
		if not _own_arrow_texs.has(own):
			var l := []
			for k in 8:
				var op := "%s/%s/arrow_%d.png" % [SkillFx.DIR, own, k]
				l.append(load(op) if ResourceLoader.exists(op) else null)
			_own_arrow_texs[own] = l
		if _own_arrow_texs[own][i] != null:
			return _own_arrow_texs[own][i]
	if _arrow_texs.is_empty():
		for k in 8:
			var path := "res://assets/art/fx/arrow_%d.png" % k
			_arrow_texs.append(load(path) if ResourceLoader.exists(path) else null)
	return _arrow_texs[i]

## A character with arrows of their own (Antarah, Dec 17): the arrow flies with
## their picture, and their "shot" effects (skill_fx_edits.gd) burst at the bow
## as it leaves and where it lands. Works for the hero and for a foe.
func _own_shot(u: Dictionary, ar: Dictionary) -> Dictionary:
	var sp: Puppet = spr_p if String(u.get("side", "")) == "p" else spr_e
	if sp == null or sp.get("rig") == null:
		return ar
	var rid := String(sp.rig.rig_id)
	if rid == "":
		return ar
	if ResourceLoader.exists("%s/%s/arrow_0.png" % [SkillFx.DIR, rid]):
		ar["own"] = rid
	var tr = SkillFx.move_cfg(rid, "shot").get("trail")
	if tr is Dictionary:
		ar["trail"] = tr
	var dir := signf(float((ar["b"] as Vector2).x - (ar["a"] as Vector2).x))
	var c := SkillFx.slot(rid, "shot", "cast")
	if not c.is_empty():
		SkillFx.play(self, c, ar["a"], _sc(), dir if dir != 0.0 else 1.0, 4)
	var h := SkillFx.slot(rid, "shot", "hit")
	if not h.is_empty():
		get_tree().create_timer(float(ar.get("d", 0.2))).timeout.connect(func():
			if is_inside_tree():
				SkillFx.play(self, h, ar["b"], _sc(), dir if dir != 0.0 else 1.0, 4))
	return ar

## A character's own effect for every plain blow (Pelias, Dec 17): the "strike" slot
## of skill_fx_edits.gd ("cast" at the weapon tip as the blow lands, "hit" on the foe).
## Keyed by the rig, so it works for the hero and for a foe.
func _own_fx(u: Dictionary, move: String, slot: String, pos: Vector2, dir: float) -> void:
	var sp: Puppet = spr_p if String(u.get("side", "")) == "p" else spr_e
	if sp == null or sp.get("rig") == null:
		return
	var d := SkillFx.slot(String(sp.rig.rig_id), move, slot)
## A character's own plain-swing effects (skill_fx_edits.gd, move "strike", or
## "heavy" for heavy blows, falling back to "strike"): "cast" at the blade as the
## blow lands, "hit" on the foe. Kazenori's gale slashes (Dec 17). Hero or foe.
func _own_swing(u: Dictionary, act: String, slot: String, pos: Vector2, dir: float) -> void:
	var sp: Puppet = spr_p if String(u.get("side", "")) == "p" else spr_e
	if sp == null or sp.get("rig") == null:
		return
	var rid := String(sp.rig.rig_id)
	if rid == "":
		return
	var d := SkillFx.slot(rid, "heavy", slot) if act == "heavy" else {}
	if d.is_empty() and act in ["strike", "heavy"]:
		d = SkillFx.slot(rid, "strike", slot)
	if not d.is_empty():
		SkillFx.play(self, d, pos, _sc(), dir if dir != 0.0 else 1.0, 4)

## Rewarded-ad revive after a defeat: back on your feet with half health.
func revive() -> void:
	revived = true
	over = false
	spear.reset()
	p["hp"] = int(round(p["max"] * 0.5))
	p["dead"] = -1.0
	p["en"] = maxi(int(p["en"]), 2)
	e["intent"] = ai_pick(e)
	e["zones"] = []
	e["st"] = "recover"
	e["cd_until"] = t + 1.6
	# the foe steps back to give you room
	var dir := _dir_to(p, e)
	_move_to(e, Vector2(float(p["x"]) + dir * 40.0 * _sc(), float(e["y"])), 0.3)
	log_lines.append("%s rises again!" % p["name"])
	_float(p, "Revived", Color("#8fe08a"), true)
	Sfx.play("heal")
	busy = false
	changed.emit()

# ---------------- boss dungeon ----------------
func _hash(i: int) -> float:
	return absf(sin(i * 12.9898) * 43758.5453) - floorf(absf(sin(i * 12.9898) * 43758.5453))

func _draw_dungeon(w: float, h: float, gy: float) -> void:
	# back wall of stone bricks
	draw_rect(Rect2(0, 0, w, gy), Color("#2b241f"))
	var bh := 8
	var row := 0
	var y := int(gy) - bh
	while y > -bh:
		var off := 0 if row % 2 == 0 else 8
		var x := -off
		while x < w:
			var shade := 0.85 + _hash(row * 97 + x) * 0.3
			draw_rect(Rect2(x + 1, y + 1, 14, bh - 1), Color("#3a312a") * Color(shade, shade, shade))
			draw_rect(Rect2(x + 1, y + 1, 14, 1), Color("#4a3f35"))
			x += 16
		y -= bh
		row += 1
	# arched doorway at the back
	var dx := roundf(w * 0.5)
	var dw := 34.0
	var dtop := gy - 62.0
	draw_rect(Rect2(dx - dw / 2 - 3, dtop, dw + 6, gy - dtop), Color("#4a3f35"))
	draw_circle(Vector2(dx, dtop), dw / 2 + 3, Color("#4a3f35"))
	draw_rect(Rect2(dx - dw / 2, dtop, dw, gy - dtop), Color("#0d0a0c"))
	draw_circle(Vector2(dx, dtop), dw / 2, Color("#0d0a0c"))
	# hanging crown banner
	var bx := dx - 9
	var by := 6.0
	draw_rect(Rect2(bx - 3, by - 2, 24, 2), Color("#6b4a2a"))
	draw_rect(Rect2(bx, by, 18, 30), Color("#7a1e28"))
	for i in 3:
		draw_rect(Rect2(bx + i * 6, by + 30, 6, 3 + (i % 2) * 3), Color("#7a1e28"))
	draw_rect(Rect2(bx + 1, by, 1, 30), Color("#c89a3a"))
	draw_rect(Rect2(bx + 16, by, 1, 30), Color("#c89a3a"))
	var cx := bx + 4
	var cy := by + 10
	draw_rect(Rect2(cx, cy + 4, 10, 4), Color("#f2b03a"))
	draw_rect(Rect2(cx, cy, 2, 4), Color("#f2b03a"))
	draw_rect(Rect2(cx + 4, cy - 1, 2, 5), Color("#f2b03a"))
	draw_rect(Rect2(cx + 8, cy, 2, 4), Color("#f2b03a"))
	# floor: stone tiles and a red carpet
	draw_rect(Rect2(0, gy, w, h - gy), Color("#3b342e"))
	var ty := gy
	var trow := 0
	while ty < h:
		var th := 6.0 + trow * 2.0
		draw_rect(Rect2(0, ty, w, 1), Color("#26201c"))
		var tx := float(trow % 2) * 10.0
		while tx < w:
			draw_rect(Rect2(tx, ty, 1, th), Color("#26201c"))
			tx += 20.0
		ty += th
		trow += 1
	draw_rect(Rect2(dx - 26, gy, 52, h - gy), Color("#6a1f24"))
	draw_rect(Rect2(dx - 26, gy, 2, h - gy), Color("#c89a3a"))
	draw_rect(Rect2(dx + 24, gy, 2, h - gy), Color("#c89a3a"))
	draw_rect(Rect2(0, gy, w, 2), Color("#1c1714"))
	# treasure chests by the walls
	_draw_chest(Vector2(roundf(w * 0.08), gy + 8))
	_draw_chest(Vector2(roundf(w * 0.92) - 14, gy + 8))
	# torches with flickering light
	for tx2 in [w * 0.16, w * 0.84, w * 0.36, w * 0.64]:
		_draw_torch(Vector2(roundf(tx2), gy - 44), tx2)
	# vignette
	for i in 6:
		var a := 0.07 * (6 - i)
		draw_rect(Rect2(0, 0, 3 + i * 3, h), Color(0, 0, 0, a * 0.5))
		draw_rect(Rect2(w - 3 - i * 3, 0, 3 + i * 3, h), Color(0, 0, 0, a * 0.5))

func _draw_torch(pos: Vector2, seed: float) -> void:
	var fl := sin(t * 11.0 + seed) * 0.5 + sin(t * 17.0 + seed * 2.0) * 0.5
	for i in 5:
		draw_circle(pos + Vector2(0, -3), 34.0 - i * 6.0 + fl * 2.0, Color(1.0, 0.55, 0.2, 0.05))
	draw_rect(Rect2(pos.x - 1, pos.y, 3, 9), Color("#5a3a22"))
	draw_rect(Rect2(pos.x - 3, pos.y, 7, 2), Color("#7a5a3a"))
	# wave fire from the fire tutorial (scripts/fire.gd)
	Fire.flame(self, pos + Vector2(1, 1), 3.0, 1.0, t, int(seed), 0.0, 2)

func _draw_chest(pos: Vector2) -> void:
	draw_rect(Rect2(pos.x, pos.y + 3, 14, 8), Color("#6b4423"))
	draw_rect(Rect2(pos.x, pos.y, 14, 4), Color("#8a5a2e"))
	draw_rect(Rect2(pos.x, pos.y + 3, 14, 1), Color("#c89a3a"))
	draw_rect(Rect2(pos.x + 6, pos.y + 3, 2, 3), Color("#f2d03a"))
	draw_rect(Rect2(pos.x - 1, pos.y + 11, 16, 1), Color(0, 0, 0, 0.35))

# ---------------- loot beams ----------------
func show_beams(items: Array) -> void:
	beams = items
	beam_t = t
	Sfx.play("loot")

func _icon(path: String) -> Texture2D:
	if not icon_cache.has(path):
		icon_cache[path] = load(path)
	return icon_cache[path]

func _draw_beams(w: float, gy: float) -> void:
	if beams.is_empty():
		return
	var k := clampf((t - beam_t) / 0.5, 0.0, 1.0)
	for i in beams.size():
		var it: Dictionary = beams[i]
		var c := Data.rcol(it["rar"])
		var x := roundf(scroll + w * (0.5 + (i - (beams.size() - 1) / 2.0) * 0.2))
		var y := gy + 14.0
		var pulse := 0.8 + sin(t * 5.0 + i) * 0.2
		var top := y - (y + 10.0) * k
		var ws := [14.0, 9.0, 5.0, 2.0]
		var al := [0.12, 0.18, 0.3, 0.7]
		for j in 4:
			var bw: float = ws[j] * (0.6 + 0.4 * float(it["rar"]) / 4.0)
			draw_rect(Rect2(x - bw / 2.0, top, bw, y - top), Color(c.r, c.g, c.b, al[j] * pulse * k))
		draw_circle(Vector2(x, y), 9.0 * k, Color(c.r, c.g, c.b, 0.35 * pulse))
		for s2 in 3:
			var sy := y - fposmod(t * 30.0 + s2 * 23.0 + i * 11.0, 60.0)
			draw_rect(Rect2(x - 4 + s2 * 3, sy, 1, 1), Color(1, 1, 1, 0.8 * k))
		if k >= 1.0:
			var tx := _icon(Data.icon_path(it))
			draw_texture_rect(tx, Rect2(x - 8, y - 18 + roundf(sin(t * 3.0 + i) * 1.5), 16, 16), false)


# ---------------- the victory camera ----------------
## Only after a win (Yahya, Dec 12): the camera closes in on the hero and
## moves with the class's victory pose (Rig.WIN); each beat of the pose
## shakes, punches, flashes or bursts. Beats are pose progress k (0..1).
const WIN_DELAY := 0.3    # the pose starts this long after the foe falls
const WIN_BEATS := {
	"knight": [[0.24, "glint"], [0.84, "plant"]],
	"infantry": [[0.18, "clang"], [0.36, "clang"], [0.58, "roar"], [0.76, "land"]],
	"spears": [[0.26, "pump"], [0.46, "pump"], [0.74, "plant"]],
	"shooters": [[0.375, "loose"], [0.56, "star"]],
	"armored": [[0.22, "heave"], [0.32, "quake"]],
}

## The class whose victory pose plays now, or "" (foe won, champion, twirl).
func _win_cls() -> String:
	if p.is_empty() or e.is_empty() or p["hp"] <= 0 or e["hp"] > 0 or Data.S == null:
		return ""
	var cls := String(Data.S["cls"])
	if not WIN_BEATS.has(cls) or spr_p == null or spr_p.rig == null or not spr_p.rig.visible:
		return ""
	if String(spr_p.rig.sig) != "" or (cls == "spears" and Moves.rank("cyclone_twirl") > 0):
		return ""
	return cls

func _win_cam() -> void:
	if not over or float(e.get("dead", -1.0)) < 0.0:
		return
	var cls := _win_cls()
	if cls == "":
		return
	var el := t - float(e["dead"]) - WIN_DELAY
	var k := el / Rig.WIN_T
	var hp := _upos(p)
	var sc := hp.z
	var f := float(p["face"])
	var chest := Vector2(hp.x, hp.y - 20.0 * sc)
	# close in on the hero, a little ahead of the face, with a slow drift
	var z := 0.3 * smoothstep(-0.25, 0.5, el)
	var fy := chest.y - 4.0 * sc
	match cls:
		"shooters":
			# follow the arrow up into the sky, then come back down
			var up := smoothstep(0.36, 0.5, k) * (1.0 - smoothstep(0.62, 0.8, k))
			fy -= 34.0 * sc * up
			z -= 0.08 * up
		"infantry":
			fy -= 6.0 * sc * smoothstep(0.5, 0.62, k) * (1.0 - smoothstep(0.62, 0.78, k))
		"knight":
			# a slow push in on the salute
			z += 0.06 * smoothstep(0.22, 0.55, k) * (1.0 - smoothstep(0.6, 0.8, k))
		"armored":
			# pulled back while the hammer goes up
			z -= 0.06 * smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.3, 0.34, k))
	var want := Vector2(hp.x + f * 6.0 * sc + 3.0 * sin(t * 0.7), fy)
	cam_focus = cam_focus.lerp(want, 0.12) if cam_kick > 0.02 else want
	cam_kick = maxf(cam_kick, z)
	var beats: Array = WIN_BEATS[cls]
	while win_beat < beats.size() and k >= float(beats[win_beat][0]):
		_win_hit(String(beats[win_beat][1]), z, hp, f)
		win_beat += 1

func _win_hit(b: String, z: float, hp: Vector3, f: float) -> void:
	var sc := hp.z
	var feet := Vector2(hp.x + f * 12.0 * sc, hp.y - sc)
	var gold := Color("#ffd75e")
	match b:
		"glint":
			_fx_at("burst", _tip(p), {"c": "#fff3c0"})
			_fx_at("ring", _tip(p), {"c": gold})
		"plant":
			shake = maxf(shake, 5.0)
			punch = Vector2(0.0, 3.0)
			cam_kick = z + 0.05
			_fx_at("smoke", feet)
			_fx_at("ring", feet, {"c": gold})
			_fx_at("burst", _tip(p), {"c": gold})
		"clang":
			shake = maxf(shake, 3.5)
			cam_kick = z + 0.04
			punch = Vector2(-f * 2.0, 0.0)
			_fx_at("burst", Vector2(hp.x + f * 8.0 * sc, hp.y - 20.0 * sc), {"c": "#fff3c0"})
		"roar":
			cam_kick = z + 0.06
			_fx("aura", p, {"c": gold})
		"land", "pump":
			shake = maxf(shake, 3.0)
			cam_kick = z + 0.035
			_fx_at("smoke", feet)
			if b == "pump":
				_fx_at("burst", _tip(p), {"c": gold})
		"loose":
			punch = Vector2(-f * 3.0, 0.0)
			shake = maxf(shake, 2.0)
		"star":
			kill_flash = t
			shake = maxf(shake, 3.0)
		"heave":
			_fx("aura", p, {"c": "#ffb347"})
		"quake":
			kill_flash = t
			shake = maxf(shake, 12.0)
			punch = Vector2(0.0, 5.0)
			cam_kick = z + 0.1
			_fx_at("smoke", feet)
			_fx_at("ring", feet, {"c": "#ffb347"})
			_fx_at("burst", feet, {"c": "#ffb347"})


## Picture effects (SkillFx): the player's character's strips for its moves.
func _fx_who(a: Dictionary) -> String:
	return VoiceLines.who() if String(a.get("side", "")) == "p" else ""

func _sheet(slot: String, who: String, move: String, pos: Vector2, dir: float) -> void:
	if who == "":
		return
	var d := SkillFx.slot(who, move, slot)
	if not d.is_empty():
		SkillFx.play(self, d, pos, _sc(), dir, 4)

# ---------------- online Arena (scripts/online.gd) ----------------
func _net_start(foe: Dictionary) -> void:
	net = bool(foe.get("online", false))
	net_host = bool(foe.get("net_host", false))
	net_go = false
	net_to = {}
	net_acts.clear()
	net_decided = false
	net_ko_sent = -1
	net_time_sent = -1
	if not net:
		return
	e["leech"] = 0
	e["cd"] = int(foe.get("cd", 60))
	if not Online.net.is_connected(_on_net):
		Online.net.connect(_on_net)
		Online.match_go.connect(_on_net_go)
		Online.match_end.connect(_on_net_end)
	# the server may already have said go if the other phone was quicker
	net_go = Online.going
	Online.ready_to_fight()

func _on_net_go() -> void:
	if net:
		net_go = true

## The guess of the online foe's life never fells it: only the server does.
func _net_hold(u: Dictionary) -> void:
	if net and not net_decided and u == e and int(u["hp"]) <= 0 and not Online.loopback:
		u["hp"] = 1

## My hero's state for the other phone (x/y as 0..1 of the arena).
func _net_send() -> void:
	if p.is_empty() or not net_go:
		return
	Online.send_state({"x": snappedf(float(p["x"]) / maxf(1.0, AW), 0.0001),
		"y": snappedf((float(p["y"]) - GY) / maxf(1.0, BAND), 0.001), "f": float(p["face"]),
		"mv": bool(p["moving"]), "hp": int(p["hp"]), "en": int(p["en"]), "g": bool(p["guard"]), "r": round_no})

func _on_net(d: Dictionary) -> void:
	if not net or p.is_empty():
		return
	match String(d.get("t", "")):
		"st":
			if int(d.get("r", round_no)) != round_no:
				return
			# the other phone sees itself on the left: mirror it to our right
			net_to = {"x": 1.0 - float(d.get("x", 0.5)), "y": float(d.get("y", 0.45)), "f": -float(d.get("f", 1.0)), "mv": bool(d.get("mv", false))}
			if not net_decided and not over and not round_break:
				e["hp"] = clampi(int(d.get("hp", e["hp"])), 1, int(e["max"]))
				e["en"] = int(d.get("en", e["en"]))
				changed.emit()
		"act":
			net_acts.append(String(d.get("a", "")))
		"round":
			_net_round(int(d.get("r", 0)), String(d.get("loser", "")))

## The server decided a round: "me" = my hero lost it, "you" = the other did.
func _net_round(r: int, loser: String) -> void:
	if r != round_no or net_decided or over:
		return
	net_decided = true
	var lose: Dictionary = p if loser == "me" else e
	var keep: Dictionary = e if loser == "me" else p
	# both fell at once on the two phones: the server's word stands
	if int(keep["hp"]) <= 0:
		keep["hp"] = 1
		keep["dead"] = -1.0
	if int(lose["hp"]) > 0 or float(lose["dead"]) < 0.0:
		lose["hp"] = 0
		lose["dead"] = t
		Sfx.play("death")
		_snd_at("fall", 0.4)
		_fx("smoke", lose)
		_slowmo()
	changed.emit()
	_check_end()

## The other hero follows its phone; its blows are played here as foe attacks
## (a short wind-up) and land only if they reach my hero on MY screen.
func _net_foe_tick(delta: float) -> void:
	var st := String(e["st"])
	if st == "wind":
		if t - float(e["st_t"]) >= float(e["wind"]):
			e["st"] = "strike"
			_foe_strike()
		return
	if st == "strike":
		return
	if not net_to.is_empty() and (e["mv"] as Dictionary).is_empty():
		var tx := clampf(float(net_to["x"]) * AW, 10.0, AW - 10.0)
		var ty := GY + clampf(float(net_to["y"]), 0.0, 1.0) * BAND
		var v := Vector2(tx - float(e["x"]), ty - float(e["y"]))
		if v.length() > VW * 0.6:
			e["x"] = tx
			e["y"] = ty
		else:
			var k := 1.0 - exp(-delta * 12.0)
			e["x"] = float(e["x"]) + v.x * k
			e["y"] = float(e["y"]) + v.y * k
		e["moving"] = bool(net_to["mv"]) or v.length() > 2.0
		e["face"] = float(net_to["f"]) if absf(float(net_to["f"])) > 0.5 else _dir_to(e, p)
	if not net_acts.is_empty():
		_net_foe_act(String(net_acts.pop_front()))

const NET_WIND := 0.14   # the other hero's blows: a short wind-up on this phone
func _net_foe_act(a: String) -> void:
	match a:
		"strike", "heavy", "skill", "skill2", "m1", "m2":
			var fa := a
			if a == "skill2":
				fa = "skill"
			elif a == "m1" or a == "m2":
				fa = "heavy"
			e["face"] = _dir_to(e, p)
			_foe_begin(fa)
			if String(e["st"]) == "wind":
				e["wind"] = NET_WIND
		"guard":
			_foe_begin("guard")
		"potion":
			_drink(e, true)
		"ult":
			_ult_cast(e)
		_:
			pass

## The server closed the match (the other player left or gave up, or the
## connection dropped). A normal two-round finish already ended the duel.
func _on_net_end(d: Dictionary) -> void:
	if not net or over or p.is_empty():
		return
	var reason := String(d.get("reason", ""))
	if reason == "ko":
		return
	var win := bool(d.get("win", false))
	over = true
	e["zones"] = []
	e["st"] = "recover"
	var txt := {"left": "OPPONENT LEFT", "quit": "OPPONENT GAVE UP", "lost_connection": "CONNECTION LOST", "no_show": "OPPONENT DID NOT COME"}
	_banner(String(txt.get(reason, "MATCH OVER")) if win else String(txt.get(reason, "MATCH OVER")), Color("#ffd24a") if win else Color("#ff6a5a"), 1.4)
	if win:
		e["hp"] = 0
		if float(e["dead"]) < 0.0:
			e["dead"] = t
	changed.emit()
	await _wait(1.8)
	finished.emit(win)

# ---------------- commander ultimates (scripts/ultimate.gd) ----------------
var ult_node: Node = null
var ult_freeze := false     # world map: the duel waits while the ultimate plays

## The 2 red gems filled fire the ultimate by itself (Yahya) once the fighter is free.
func _ult_ready(u: Dictionary) -> bool:
	return String(u.get("ult", "")) != "" and int(u["en"]) >= _en_max(u)

func _ult_check() -> void:
	if ult_node != null or over or round_break:
		return
	if _ult_ready(p) and not busy and p["hp"] > 0 and not airborne() \
			and (p["dk"] as Dictionary).is_empty():
		_ult_cast(p)
		if net:
			Online.send_act("ult")
	elif not net and _ult_ready(e) and e["hp"] > 0 \
			and String(e["st"]) not in ["wind", "strike"] and (e["dk"] as Dictionary).is_empty():
		_ult_cast(e)

func _ult_cast(u: Dictionary) -> void:
	if String(u.get("ult", "")) == "" or ult_node != null or over:
		return
	var tg: Dictionary = e if u["side"] == "p" else p
	# costs 4 gems (the 2 red + 2 gold); the gems fill 10% slower after each use
	u["en"] = maxi(0, int(u["en"]) - Ultimate.EN_COST)
	u["en_k"] = float(u.get("en_k", 1.0)) * Ultimate.EN_SLOW
	u["face"] = _dir_to(u, tg)
	_use(u, "ult")
	var un := Ultimate.new()
	add_child(un)
	# world map (vs bot) pauses for the cut; the online Arena keeps running (Yahya)
	var freeze := not arena_mode and not net
	un.setup(self, u, tg, freeze)
	ult_node = un
	ult_freeze = freeze
	changed.emit()

## The summoned blow lands (the ultimate's own timing, frozen duel or not).
func _ult_hit(u: Dictionary, tg: Dictionary) -> void:
	if over or tg["hp"] <= 0:
		return
	var who := String(u.get("ult", ""))
	var rank := Cmdrs.rank(who, 0) if u["side"] == "p" else 1
	var mult := Ultimate.ULT_MULT * (1.0 + float(u["skill"]) / 100.0) * (1.0 + 0.1 * float(maxi(0, rank - 1)))
	var r := _dmg(u, tg, mult, true)
	var t0 := t
	_impact(tg, r)   # the banner (map) / the art itself names the skill
	tg["hh"] = t0
	tg["hk"] = true
	shake = maxf(shake, 8.0)
	Data.buzz(120, 1.0)
	if net:
		_net_hold(tg)
	changed.emit()
	_check_end()

## The ultimate threw tg on his back: he can't act until he is up again (s seconds).
func _ult_down(tg: Dictionary, s: float) -> void:
	if tg["side"] == "e":
		tg["zones"] = []
		tg["st"] = "recover"
		tg["moving"] = false
		tg["cd_until"] = maxf(float(tg["cd_until"]), t + s + 0.3)
	else:
		tg["down_until"] = t + s

## The rig's knockdown without its own slide back (Rig.knock_still).
func _knock_still(s, on: bool) -> void:
	var rg = s.get("rig")
	if rg != null:
		rg.set("knock_still", on)

const GLOW_T := 3.0   # the golden edge after an ultimate, seconds

func _ult_end(un: Node) -> void:
	if un == ult_node:
		ult_node = null
		ult_freeze = false
		changed.emit()
