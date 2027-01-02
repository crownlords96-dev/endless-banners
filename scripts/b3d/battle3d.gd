extends CanvasLayer
## 3D battle, phase 0 (Yahya, Dec 20): the base of the 3D remake.
## A real 3D arena, an over-the-shoulder camera and one commander who walks freely.
##   left stick  = walk (relative to the camera), the commander turns to where he walks
##   drag on the rest of the screen = turn the camera
## Phase 2: a real duel. ATTACK / HEAVY / GUARD (hold), health for both, an opponent
## who fights by himself (Fighter3D), and a result with AGAIN.
## Everything lives in its own SubViewport on a high CanvasLayer, so the 2D game below
## is untouched; EXIT frees it.

signal closed
signal finished(won: bool)   # a map battle is over: the game pays out and shows its result page
signal potion_used

## A battle of the game itself (map stage), not the free test: no AGAIN / EXIT at the
## end, the stage's strength on the foe, and the player's potions on a button.
var linked := false
var foe_hp_k := 1.0
var foe_pow := 1.0
var foe_look := ""   # online: the weapon look the other player wears
var foe_label := ""
## Weekend event, World Boss: a 60 second fight against one giant whose health is
## shared by every player (the arena server keeps it). The fight never "loses":
## its result is the damage dealt, which main sends to the server.
var boss := false
var boss_hp0 := 0.0     # the shared health when this fight began
var boss_max := 1.0     # the boss's whole health
var boss_k := 1.0       # one point of arena damage = this many points on the shared bar
var boss_size := 1.7    # how much bigger than a commander he stands
var boss_clock := BOSS_T
const BOSS_T := 60.0
var hero_label := ""   # online: the player's own name over his bar
var potions := 0
var pot_cd := 0.0
var fin_sent := false
const POT_WAIT := 6.0
const POT_HEAL := 0.4      # share of full health, as in the 2D duel

## The player's two equipped moves (Yahya, Dec 22: the effects go with the real skills).
## Each: {"id", "n" name, "fx" Fx3D sheet, "kind", "mult" one hit against a normal blow,
## "hits", "cost" energy, "stun" s, "heal" share of health, "icon" Texture2D}.
## The game fills it (main.open_battle3d); the free test uses the class defaults below.
var moves: Array = []
const TEST_MOVES := {
	"melee": [{"id": "crescent_tide", "n": "Crescent Tide", "fx": "inf_crescent_tide", "kind": "arc", "el": "ice", "mult": 1.15, "hits": 2, "cost": 45.0},
		{"id": "heaven_splitter", "n": "Heaven Splitter", "fx": "inf_heaven_splitter", "kind": "sky", "el": "lightning", "mult": 3.7, "hits": 1, "cost": 75.0, "stun": 0.8}],
	"bow": [{"id": "fire_rain", "n": "Fire Rain", "fx": "sho_fire_rain", "kind": "sky", "el": "fire", "mult": 1.0, "hits": 3, "cost": 60.0},
		{"id": "eagle_shot", "n": "Eagle Shot", "fx": "sho_eagle_shot", "kind": "beam", "mult": 3.4, "hits": 1, "cost": 75.0}]}
const KIND_SELF := ["spin", "twirl", "slam"]            # all round the fighter
const KIND_FAR := ["sky", "leap"]                       # comes down on the opponent
const KIND_LONG := ["beam", "dash", "rush", "wave", "charge"]   # a long reach ahead
var voice_who := ""
var voice_said := false    # dev: the entry line was found and played
var heart := 0.0           # the heartbeat of a commander close to death
var ticks: Array = []      # hits still to land: {"t", "who", "dmg", "mode", "at", "r", "stun", "last"}

## A commander's ULTIMATE in the arena: when his rage is full the player fires it
## with the ULT button (every commander since Jan 1, Yahya); the computer fires at once. By 3D character id: "n" its name (small gold letters at the top as it begins: Yahya, Dec 30), "summon" / "shield" Fx3D
## sheets, "voice" key of his voice line, "mult" one blow against a normal strike,
## "model" a real 3D summon (GLB facing +x, wings across z; it replaces the flat "summon" sheet) with
## "span" its wing span in metres, "stun" seconds the opponent is held, "t" seconds of the cast, "hit" when it lands.
const ULTS := {
	"saladin": {"icon": "res://assets/art/commanders/ult_saladin.png", "n": "Eagle of Hattin", "summon": "saladin_ult_summon",
		"model": "res://assets/3d/fx/saladin_ult_eagle.glb", "span": 4.6, "shield": "saladin_ult_shield", "voice": "ult",
		"mult": 5.5, "stun": 1.4, "t": 2.0, "hit": 1.3},
	# "sign" a summon built in code (Sign3D.ult) in place of a sheet or a model
	"eulji_mundeok": {"n": "Flood of the Salsu", "sign": "flood", "voice": "ult",
		"mult": 5.5, "stun": 1.4, "t": 2.0, "hit": 1.3},
	# "down" s: the opponent is thrown on his back; "slow": the blow runs in slow motion.
	# with a "model" as well, the sign is played by that beast: "span" its length (or wing
	# span) in metres, "yaw" the turn that makes the model look along +z. No model, no ultimate.
	"robert_bruce": {"n": "Lion of Bannockburn", "sign": "lion", "voice": "ult",
		"model": "res://assets/3d/fx/bruce_ult_lion.glb", "span": 4.4, "yaw": 0.0, "down": 1.75, "slow": true,
		"eyes": [Vector3(-0.155, 0.2, 0.735), Vector3(-0.005, 0.205, 0.745)], "mouth": Vector3(-0.09, 0.03, 0.88),
		"mult": 5.5, "stun": 1.4, "t": 2.0, "hit": 1.3},
	"thutmose_iii": {"n": "Fall of Megiddo", "sign": "falcon", "voice": "ult",
		"model": "res://assets/3d/fx/thutmose_ult_falcon.glb", "span": 5.4, "yaw": 0.0, "slow": true,
		"mult": 5.5, "stun": 1.4, "t": 2.0, "hit": 1.3},
	"baybars": {"also": ["baybars_chains"], "icon": "res://assets/art/commanders/skill_foe_baybars_0.png", "n": "Trap of Ain Jalut", "sign": "panther", "voice": "ult",
		"model": "res://assets/3d/fx/baybars_ult_panther.glb", "span": 4.1, "yaw": 0.0, "down": 1.75, "slow": true,
		"eyes": [Vector3(-0.035, 0.195, 0.83), Vector3(0.12, 0.195, 0.83)], "mouth": Vector3(0.05, 0.0, 0.88),
		"mult": 5.5, "stun": 1.4, "t": 2.3, "hit": 1.6},
	# his second: a boy sold in chains; they drag an iron ball out of the sky and it bursts them
	"baybars_chains": {"icon": "res://assets/art/commanders/ult_baybars_chains.png", "n": "Broken Chains", "sign": "chains", "voice": "ult",
		"cut": 1.2, "mult": 4.3, "down": 1.7, "glow": Color(1.0, 0.5, 0.16), "t": 1.0, "hit": 1.0},
	# from here on (Yahya, Dec 31) an ultimate shows what the commander is known for, no animals.
	# "aegis": a giant shield stands before her for Aegis3D.HOLD seconds, then she hurls it ("mult")
	"gorgo": {"n": "Shield of Sparta", "sign": "aegis", "voice": "ult",
		"model": "res://assets/3d/fx/gorgo_ult_shield.glb", "span": 3.1, "down": 1.75,
		"mult": 4.5, "stun": 1.4, "t": 1.15, "hit": 0.75},
	# "fort": a castle round him for Fort3D.HOLD seconds; its walls fall on who stands near ("mult")
	"constantine": {"n": "Walls of the New Rome", "sign": "fort", "voice": "ult",
		"model": "res://assets/3d/fx/constantine_ult_wall.glb", "down": 1.75, "mult": 4.5, "t": 1.2, "hit": 1.0},
	# "volley": a giant bow, three arrows she aims ("mult" each), then poison ("sap" twice a second)
	"cleopatra": {"n": "Three Arrows of the Nile", "sign": "volley", "voice": "ult",
		"model": "res://assets/3d/fx/cleopatra_ult_bow.glb", "mult": 1.4, "sap": 1.5, "t": 1.0, "hit": 0.9},
	# "battery": a giant cannon at his side, three balls at the opponent ("mult" each), the holes burn ("sap")
	"selim": {"n": "Grand Battery", "sign": "battery", "voice": "ult",
		"model": "res://assets/3d/fx/selim_ult_cannon.glb", "mult": 1.6, "sap": 1.5, "glow": Color(1.0, 0.36, 0.12), "t": 1.0, "hit": 0.9},
	# "sword": it falls from the sky on him ("mult", "down"), then four bolts go down it ("zap" each)
	"liu_che": {"n": "Sword of Heaven", "sign": "sword", "voice": "ult",
		"model": "res://assets/3d/fx/liu_che_ult_sword.glb", "mult": 2.6, "zap": 0.9, "down": 1.3, "t": 1.1, "hit": 1.0},
	# "dial": the sundial on the sand, the opponent at half speed on it, then the sun ("mult", "down")
	"sejong": {"n": "The King's Hour", "sign": "dial", "voice": "ult",
		"model": "res://assets/3d/fx/sejong_ult_dial.jpg", "mult": 3.4, "down": 1.5, "t": 1.0, "hit": 0.8},
	# "frost": the arena freezes, only the opponent slides and falls, then it breaks under him ("mult", "down")
	"gang_gamchan": {"n": "Frozen River", "sign": "frost", "voice": "ult", "mult": 3.0, "down": 1.4, "t": 1.0, "hit": 0.8},
	# "ships": the sea floods in and a huge ship rams him ("mult"), strands and burns ("sap" at her
	# fire, his blows times "fury"), then blows up ("blast")
	"foe_tariq": {"n": "No Way Back", "sign": "ships", "voice": "ult",
		"model": "res://assets/3d/fx/tariq_ult_ship.glb", "mult": 2.6, "blast": 0.8, "sap": 2.5, "fury": 1.2, "down": 1.4,
		"glow": Color(1.0, 0.45, 0.12), "t": 1.2, "hit": 1.0},
	# "duels": the shades of his sixty duels cross the marked place ("cut" each), then his own
	# two swords, crossed ("mult", "down")
	"musashi": {"also": ["musashi_dawn"], "icon": "res://assets/art/commanders/skill_foe_musashi_0.png", "n": "Two Heavens", "sign": "duels", "voice": "ult",
		"cut": 0.45, "mult": 2.7, "down": 1.4, "glow": Color(0.95, 0.12, 0.22), "t": 1.0, "hit": 0.95},
	# his second: the sea comes in at sunrise, and an oar as long as a ship splits it
	# in two ("oar"), and its two walls fall shut on him ("mult")
	"musashi_dawn": {"icon": "res://assets/art/commanders/ult_musashi_dawn.png", "n": "Dawn at Ganryu", "sign": "dawn", "voice": "ult",
		"cut": 0.6, "oar": 0.9, "mult": 3.9, "down": 1.7, "glow": Color(1.0, 0.7, 0.35), "t": 1.0, "hit": 1.1},
	# "horse": Lu Bu's horse comes out of the sand under him and he rides through the opponent
	# ("mult", "down"); the hoof prints burn ("sap")
	"lu_bu": {"n": "Red Hare", "sign": "horse", "voice": "ult",
		"model": "res://assets/3d/fx/lu_bu_ult_horse.glb", "mult": 4.6, "sap": 1.5, "down": 1.6,
		"glow": Color(1.0, 0.45, 0.12), "t": 4.0, "hit": 1.7},
	# "stone": the stone his brother wrote on with his blood rises, his two swords cut it crosswise
	# ("cut" each) and it falls on the opponent ("mult", "down")
	"zir_salim": {"n": "No Peace", "sign": "stone", "voice": "ult",
		"cut": 0.5, "mult": 4.2, "down": 1.7, "glow": Color(1.0, 0.2, 0.12), "t": 1.0, "hit": 0.95},
	# "fjord": two longships and their chains shut the opponent in ("cut"), Harald's blows times
	# "fury", then the chains come down on the marked ring ("mult", "down")
	"harald": {"also": ["harald_second"], "icon": "res://assets/art/commanders/skill_foe_harald_0.png", "n": "Chains of the Fjord", "sign": "fjord", "voice": "ult",
		"model": "res://assets/3d/fx/harald_ult_longship.glb", "cut": 0.9, "fury": 1.25, "mult": 3.5, "down": 1.7, "glow": Color(0.5, 0.85, 1.0), "t": 1.0, "hit": 1.0},
	# his second: an axe made of the northern lights wheels through the ring ("cut"), climbs, and falls
	"harald_second": {"icon": "res://assets/art/commanders/ult_harald_second.png", "n": "Axe of the Northern Lights", "sign": "aurora", "voice": "ult",
		"cut": 1.2, "mult": 4.2, "down": 1.7, "glow": Color(0.3, 1.0, 0.62), "t": 1.0, "hit": 1.1},
	# "crescent": a steel crescent falls round the opponent ("cut") and its horns shut on him ("mult", "down")
	"bali_bey": {"n": "Crescent of Mohacs", "sign": "crescent", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(0.75, 0.86, 1.0), "t": 1.0, "hit": 1.0},
	# "peaks": five peaks break out round the opponent ("cut"), a hand, and close on him ("mult", "down")
	"digenes": {"n": "Five-Finger Mountain", "sign": "peaks", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(1.0, 0.72, 0.28), "t": 1.0, "hit": 1.0},
	# "thunder": an iron ball with a fuse falls behind the opponent ("cut") and bursts ("mult", "down")
	"hwang_jin": {"n": "Heaven-Shaking Thunder", "sign": "thunder", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(1.0, 0.5, 0.16), "t": 1.0, "hit": 1.0},
	# "arrows": three great arrows wheel over the opponent, wind into one, and it comes down ("mult", "down")
	"antarah_ibn_shaddad": {"n": "Arrow Storm", "sign": "arrows", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.2, 0.14), "t": 1.0, "hit": 1.0},
	# "cavalry": his guard horsemen ride out of a wall of dust ("model"), the first lance ("cut"),
	# then the whole wedge over the opponent ("mult", "down")
	"cao_cao": {"n": "Tiger-Leopard Cavalry", "sign": "cavalry", "voice": "ult",
		"model": "res://assets/3d/fx/cao_cao_ult_rider.glb",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(0.95, 0.72, 0.42), "t": 1.0, "hit": 1.0},
	# "great_hammer": his hammer grows over him and comes over in one swing, the ground splits ("mult", "down")
	"zaid_ibn_tariq": {"n": "Mountain Breaker", "sign": "great_hammer", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.78, 0.34), "t": 1.0, "hit": 1.0},
	# "muster": something huge comes together beside him and goes at the opponent ("make" in kit3d, "mult", "down")
	"philip_ii": {"n": "Lion of Chaeronea", "sign": "muster", "make": "ram", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.76, 0.3), "t": 1.0, "hit": 1.05},
	"arslan": {"n": "Arrow of Manzikert", "sign": "muster", "make": "bow", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.76, 0.3), "t": 1.0, "hit": 1.05},
	"osman": {"n": "Shield of the Founder", "sign": "muster", "make": "moons", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.76, 0.3), "t": 1.0, "hit": 1.05},
	# "phalanx": soldiers with lion shields march up, lower their spears and run him down together
	"pelias": {"n": "Wall of Lions", "sign": "phalanx", "make": "wall", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.76, 0.3), "t": 1.0, "hit": 1.25},
	"master_wenwu": {"n": "The Gates Close", "sign": "muster", "make": "gates", "voice": "ult",
		"mult": 5.3, "down": 1.7, "glow": Color(1.0, 0.76, 0.3), "t": 1.0, "hit": 1.05},
	# "scroll": a map as wide as a road unrolls under the opponent ("cut"), and the dagger out of
	# its last turn nails it to the ground ("mult", "down")
	"jing_ke": {"also": ["jing_ke_second"], "icon": "res://assets/art/commanders/skill_foe_jing_ke_0.png", "n": "The Map Unrolls", "sign": "scroll", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(1.0, 0.36, 0.18), "t": 1.0, "hit": 1.0},
	# his second: a river freezes under the opponent, the wind drives a stream of daggers round him
	# ("cut"), and they all turn inward ("mult", "down")
	"jing_ke_second": {"icon": "res://assets/art/commanders/ult_jing_ke_second.png", "n": "Cold Wind of the Yi", "sign": "yi", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(0.55, 0.88, 1.0), "t": 1.0, "hit": 1.0},
	# "raid": he runs round the opponent unseen and khanjars fly in from every side ("cut"); then he
	# goes through the ring once ("mult", "down")
	"taabbata": {"also": ["taabbata_second"], "icon": "res://assets/art/commanders/skill_foe_taabbata_0.png", "n": "Night Raid", "sign": "raid", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(0.32, 0.95, 0.5), "t": 1.0, "hit": 1.0},
	# his second: a khanjar as tall as a gate breaks up through the floor ("cut"), turns over in
	# the air and comes down on the opponent ("mult", "down")
	"taabbata_second": {"icon": "res://assets/art/commanders/ult_taabbata_second.png", "n": "The Hidden Khanjar", "sign": "khanjar", "voice": "ult",
		"cut": 1.1, "mult": 4.2, "down": 1.7, "glow": Color(1.0, 0.74, 0.3), "t": 1.0, "hit": 1.0},
	# "straw": four straw archers draw together, one rain of arrows comes down ("mult", "down")
	"kusunoki": {"n": "Army of Straw", "sign": "straw", "voice": "ult",
		"model": "res://assets/3d/fx/kusunoki_ult_straw.glb", "mult": 5.3, "down": 1.7, "t": 1.0, "hit": 0.9},
}
static var ult_as := {}   # dev: this commander plays that one's ultimate ("ult=" on the command line)
var aegis := {}        # Fighter3D -> Aegis3D standing before her, or the Fort3D round him
var volley := {}       # Fighter3D -> his ultimate that stays on the field (Volley3D, Battery3D, an Ult3D)
var ult_t := 0.0       # an ultimate is going off for this long still (one at a time)
var cast_k := 0.0
var win_k := 0.0   # the winner celebrates: the camera centres on him
var ult_count := 0     # ultimates cast so far (dev checks)

static func ult_of(id: String) -> Dictionary:
	return ULTS.get(ult_as.get(id, id), {})

## The ultimate this fighter has now: his own, or the one of his two that came up.
static func ult_for(f: Fighter3D) -> Dictionary:
	if f.ult_key != "" and not ult_as.has(f.id):
		return ULTS.get(f.ult_key, {})
	return ult_of(f.id)

## The ultimates of a commander, none if he has none. A Battle Pass commander has two ("also" in
## his row; both rows have an "icon"): the game picks the next one by chance, never the same three
## times running, and the button on the player's screen shows which it is (Yahya, Jan 1).
static func ult_keys(id: String) -> Array:
	if not has_ult(id):
		return []
	return [id] + (ULTS[id].get("also", []) if ULTS.has(id) and not ult_as.has(id) else [])

func _ult_pick(f: Fighter3D) -> void:
	if ult_t > 0.0 or is_instance_valid(volley.get(f)) or (f.ult_key != "" and not f.ult_used):
		return
	var keys := ult_keys(f.id)
	if keys.is_empty():
		return
	f.ult_used = false
	var k: String = keys.pick_random()
	if keys.size() > 1 and f.ult_past.size() >= 2 and f.ult_past[-1] == k and f.ult_past[-2] == k:
		keys.erase(k)
		k = keys.pick_random()
	f.ult_past.append(k)
	f.ult_key = k

var ult_ask := 0.0     # the player pressed his ultimate; it goes off as soon as he can act
var ult_auto := false  # dev duels: nobody is at the button

func press_ult() -> void:
	if hero != null and over == "" and hero.rage >= Fighter3D.MAX_RAGE:
		ult_ask = 0.6

static func has_ult(id: String) -> bool:
	var u := ult_of(id)
	if u.is_empty():
		return false
	if u.has("sign"):
		return not u.has("model") or ResourceLoader.exists(String(u["model"]))
	return Fx3D.has(String(u["summon"]))

func _ult_check() -> void:
	ult_ask -= get_process_delta_time()
	if over != "":
		return
	if team_on():
		_ult_line(get_process_delta_time())
		return
	for f: Fighter3D in [hero, foe]:
		_ult_pick(f)
	if ult_t > 0.6:
		return
	for f: Fighter3D in [hero, foe]:
		if f == hero and f.ult_key != "" and ult_ask <= 0.0 and not ult_auto:
			continue
		if net and (f == foe or net_decided or not net_go):
			continue   # online: the other phone says when its ultimate fires
		if tnet and not _t_own(f):
			continue
		if has_ult(f.id) and f.rage >= Fighter3D.MAX_RAGE and f.can_act() and not f.airborne() and f.foe.alive() and f.aegis <= 0.0 and not is_instance_valid(volley.get(f)):
			_ult_cast(f)
			if net:
				Online.send_act("ult", {"u": f.ult_past[-1]} if not ult_keys(f.id).is_empty() else {})
			elif tnet:
				Online.team_act(int(t_slot.get(f, t_me)), "ult", {"u": f.ult_past[-1]} if not ult_keys(f.id).is_empty() else {})
			return

var ult_won: Fighter3D = null   # his ultimate ended the fight: the beast comes back to him

## The fight ended under the beast: it steps out of the sand at its master's side while he
## celebrates, and roars.
func _ult_triumph() -> void:
	if ult_won == null or not ult_won.cheer:
		return
	var f := ult_won
	ult_won = null
	var u := ult_for(f)
	if not u.has("sign") or not u.has("model"):
		return
	var at := f.holder.global_position
	var fwd := f.forward()
	var left := Vector3(fwd.z, 0, -fwd.x)
	# on the side away from the wall
	var side := 1.0 if (at + left).length() < (at - left).length() else -1.0
	Sign3D.triumph(world, u, at, fwd, left * side, f.holder.get_meta("fx_pal", []))

## The other phone says which of the two it is.
func _ult_told(f: Fighter3D, d: Dictionary) -> void:
	var k := String(d.get("u", ""))
	if k in ult_keys(f.id):
		f.ult_key = k

## The ultimates that stay on the field for some seconds: sign -> what makes them.
static func stay_kinds() -> Dictionary:
	return {"sword": Heaven3D.raise, "dial": Dial3D.raise, "ships": Ships3D.raise, "straw": Straw3D.raise, "frost": Frost3D.raise, "duels": Duels3D.raise, "dawn": Dawn3D.rise, "chains": Chains3D.break_out, "fjord": Fjord3D.sail_in, "aurora": AuroraAxe3D.call_down, "stone": Stone3D.raise, "crescent": Crescent3D.call_down, "peaks": Peaks3D.break_out, "thunder": Thunder3D.throw_down, "arrows": Storm3D.loose, "cavalry": Cavalry3D.ride_out, "muster": Muster3D.build, "great_hammer": Hammer3D.swing, "phalanx": Phalanx3D.form, "horse": RedHare3D.raise, "scroll": Scroll3D.unroll, "yi": Yi3D.howl, "raid": Raid3D.ride, "khanjar": Khanjar3D.rise}

func _ult_cast(f: Fighter3D) -> void:
	var u := ult_for(f)
	f.ult_used = true     # the next one is picked once this is over
	ult_ask = 0.0 if f == hero else ult_ask
	var victim: Fighter3D = f.foe
	ult_who = f
	ult_from = ult_clock
	f.rage = 0.0
	ult_count += 1
	ult_won = null
	ult_t = float(u["t"]) + 0.5
	var to := victim.holder.global_position - f.holder.global_position
	to.y = 0
	if to.length() > 0.1:
		f.holder.rotation.y = atan2(to.x, to.z)
	f.cast(float(u["t"]))
	var at := f.holder.global_position
	Sfx.play("ult_rise")
	Polish3D.flare(world)
	# his own ultimate sound: its big blow comes 1.37 s in, on the moment of the hit
	_later(maxf(0.0, float(u["hit"]) - 1.37), func(): Sfx.own(f.id, "ult"))
	if f == hero:
		high_t = float(u["hit"]) + 1.1 if u.has("model") and String(u.get("sign", "")) != "aegis" else 0.0
		VoiceLines.say(voice_who, String(u["voice"]), true)
	if String(u.get("sign", "")) == "aegis":
		aegis[f] = Aegis3D.raise(self, world, f, u, f == hero)
		f.on_aegis = _on_aegis
		return
	if String(u.get("sign", "")) == "fort":
		aegis[f] = Fort3D.raise(self, world, f, u, f == hero)
		f.on_aegis = _on_aegis
		if f == hero:
			high_t = Fort3D.HOLD + float(u["hit"]) + 1.6
		return
	if String(u.get("sign", "")) == "volley":
		volley[f] = Volley3D.raise(self, world, f, u, f == hero, net and f == foe)
		Bits3D.rise(world, at, Volley3D.GREEN, 30, 1.3)
		if f == hero:
			high_t = float(u["hit"]) + 5.4
		return
	if String(u.get("sign", "")) == "battery":
		volley[f] = Battery3D.raise(self, world, f, u, f == hero, net and f == foe)
		if f == hero:
			high_t = float(u["hit"]) + 5.4
		return
	var stays := stay_kinds()
	var long := {"sword": 6.5, "dial": 6.5, "ships": 9.5, "straw": 3.4, "frost": 8.5, "duels": 2.6, "dawn": 4.1, "chains": 2.6, "fjord": 9.5, "aurora": 3.6, "stone": 3.3, "crescent": 2.6, "peaks": 2.9, "thunder": 2.6, "arrows": 2.8, "cavalry": 2.0, "scroll": 2.6, "yi": 2.6, "raid": 2.9, "khanjar": 2.6, "great_hammer": 2.9, "muster": 2.6, "phalanx": 3.3, "horse": -1.7}   # on the horse he is high enough himself
	if stays.has(String(u.get("sign", ""))):
		var kind := String(u["sign"])
		volley[f] = stays[kind].call(self, world, f, u, f == hero, net and f == foe)
		if f == hero:
			high_t = float(u["hit"]) + float(long[kind])
		return
	if u.has("sign"):
		Sign3D.ult(world, u, at, f.forward(), to.length(), f.holder.get_meta("fx_pal", []), victim.holder)
	elif ResourceLoader.exists(String(u.get("model", ""))):
		ult_model(world, f, u, to)
	else:
		var bird := Fx3D.play(world, String(u["summon"]), at + Vector3(0, 0.03, 0), f.forward())
		if bird != null and to.length() > 1.0:
			# the summoned spirit swoops at the opponent and lands on him with the blow
			var fly := bird.create_tween()
			fly.tween_interval(maxf(0.05, float(u["hit"]) - 0.38))
			fly.tween_property(bird, "global_position", bird.global_position + to * 0.9, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Bits3D.rise(world, at, Color(0.55, 0.8, 1.0) if String(u.get("sign", "")) == "flood" else Color(1.0, 0.8, 0.3), 34, 1.3)
	if team_on():
		_ult_ring(f, victim, float(u["hit"]))
	_later(float(u["hit"]), func(): _ult_hit(f, u))
	_later(float(u["t"]) - 0.35, func():
		if f.alive() and Fx3D.has(String(u.get("shield", ""))):
			Sfx.play("ult_shield")
			Fx3D.play(world, String(u["shield"]), f.holder.global_position + Vector3(0, 0.03, 0), f.forward()))

## A summoned 3D creature: it rises behind and above its caster, wings spread, facing the
## opponent, hangs there glowing, then dives onto him with the blow and fades away.
static func ult_model(world: Node3D, f: Fighter3D, u: Dictionary, to: Vector3) -> void:
	var pivot := Node3D.new()
	world.add_child(pivot)
	var g: Node3D = load(String(u["model"])).instantiate()
	g.rotation.y = -PI * 0.5
	g.scale = Vector3.ONE * float(u.get("span", 4.0))
	pivot.add_child(g)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var glow: StandardMaterial3D = mat.duplicate()
				glow.albedo_color = Color(1.0, 0.74, 0.34)   # the back of the model is pale: keep it gold from behind
				glow.emission_enabled = true
				glow.emission = Color("#ff9a1a")
				glow.emission_energy_multiplier = 0.3
				m.set_surface_override_material(i, glow)
	var light := OmniLight3D.new()
	light.light_color = Color("#ffcf6a")
	light.light_energy = 0.9
	light.omni_range = 7.0
	pivot.add_child(light)
	var fwd := f.forward()
	var home := f.holder.global_position
	var hang := home - fwd * 1.3 + Vector3(0, 3.9, 0)
	pivot.global_position = home - fwd * 1.6 + Vector3(0, 0.6, 0)
	pivot.rotation.y = f.holder.rotation.y
	pivot.scale = Vector3.ONE * 0.05
	var hit := float(u["hit"])
	var dive := 0.38
	var rise := minf(0.5, hit - dive - 0.1)
	var target: Vector3 = home + to + Vector3(0, 1.3, 0) if to.length() > 1.0 else home + fwd * 2.2 + Vector3(0, 1.3, 0)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "scale", Vector3.ONE, rise).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pivot, "global_position", hang, rise).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(pivot, "global_position", hang + Vector3(0, 0.25, 0), maxf(0.05, hit - dive - rise))
	# onto the opponent wherever he has run to
	var prey := f.foe.holder
	var top := hang + Vector3(0, 0.25, 0)
	tw.chain().tween_method(func(x: float) -> void:
		var end: Vector3 = prey.global_position + Vector3(0, 1.3, 0) if is_instance_valid(prey) else target
		pivot.global_position = top.lerp(end, x)
		var way := end - top
		if Vector2(way.x, way.z).length() > 0.5:
			pivot.rotation.y = lerp_angle(f.holder.rotation.y, atan2(way.x, way.z), minf(1.0, x * 3.0)), 0.0, 1.0, dive).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(g, "rotation:z", -0.6, dive)
	tw.chain().tween_property(pivot, "scale", Vector3.ONE * 0.02, 0.22)
	tw.chain().tween_callback(pivot.queue_free)

# his own beast is out: the camera keeps its place behind him and only rises, so that his
# back does not hide the blow and the fall
var high_t := 0.0
var high_k := 0.0

# this blow is the beast's: no axe or sword mark on top of its own
var beast_blow := false

## The summoned blow comes down on the opponent wherever he stands; a jump at the
## right moment lets it pass.
func _ult_hit(f: Fighter3D, u: Dictionary) -> void:
	var victim: Fighter3D = f.foe
	if over != "" or not f.alive() or not victim.alive():
		return
	var at := victim.holder.global_position
	Sfx.play("ult_boom")
	if u.has("sign"):
		Sfx.play({"flood": "water", "lion": "quake", "falcon": "wind", "panther": "fire"}.get(String(u["sign"]), "power"))
		var away := at - f.holder.global_position
		away.y = 0
		away = away.normalized() if away.length() > 0.1 else f.forward()
		Sign3D.ult_hit(world, String(u["sign"]), at, away, f.holder.get_meta("fx_pal", []))
		if not (net or tnet) or victim == hero:
			# the water carries him off; a beast throws him less far
			push[victim] = {"v": away * (7.0 if String(u["sign"]) == "flood" else 5.0), "t": 0.4}
			if u.has("down"):
				push[victim] = {"v": away * 2.6, "t": 0.35}
	else:
		Sfx.play("thunder")
		Fx3D.play(world, "light_pillar", at + Vector3(0, 0.05, 0), victim.forward(), "", 0.0, 1.5)
		Fx3D.play(world, "shock_ring", at + Vector3(0, 0.04, 0), victim.forward(), "", 0.0, 1.6)
		Fx3D.play(world, "ground_crack", at + Vector3(0, 0.03, 0), victim.forward(), "", 0.0, 1.4)
	shake = maxf(shake, 0.45)
	crowd_cheer = 1.0
	_cheer("crowd")
	if not u.has("sign") and ResourceLoader.exists(String(u.get("model", ""))):
		Bits3D.feathers(world, at + Vector3(0, 1.5, 0), Color(1.0, 0.82, 0.3))
	if team_on():
		ult_splash(f, Vector3(at.x, 0, at.z), ULT_NEAR, float(u["mult"]))
		if _ult_spared(f, victim):
			return
	if victim.airborne():
		_on_dodge(victim)
		return
	if victim.state == "cast":
		return
	if victim.aegis_stops(f):
		# only the giant shield stops it, and breaks with it
		_on_aegis(f, victim)
		if is_instance_valid(aegis.get(victim)):
			aegis[victim].shatter()
		return
	victim.guard = false   # no shield stops it
	if u.has("slow") and not (net or tnet):
		# the teeth close: time drags for a moment (two phones must keep the same clock)
		slow_t = 0.42
		Engine.time_scale = 0.16
		shake = maxf(shake, 0.7)
	beast_blow = u.has("sign") and u.has("model")
	victim.take(float(Fighter3D.DMG["strike"]) * float(u["mult"]), f)
	_ult_spare(f, victim)
	beast_blow = false
	if not victim.alive():
		ult_won = f
	if victim.alive() and u.has("down"):
		victim.knock(float(u["down"]))
		_later(Fighter3D.DOWN_FALL, func():
			var body := _body_at(victim)
			Bits3D.dirt(world, Vector3(body.x, 0.0, body.z), 14, 1.0)
			Sfx.play("fall"))
	elif victim.alive():
		victim.stun(float(u["stun"]))
		Fx3D.play(world, "stun", at + Vector3(0, 0.04, 0), victim.forward())

## A blow met the giant shield: iron rings, nobody is hurt.
func _on_aegis(from: Fighter3D, victim: Fighter3D) -> void:
	if is_instance_valid(aegis.get(victim)):
		aegis[victim].ring(from.chest())
	Sfx.play("block_mace" if from.blunt() else "block_axe" if from.axe() else "block")
	if victim == hero or from == hero:
		shake = maxf(shake, 0.12)

## A second inside the walls: his health comes back a little.
func _fort_heal(f: Fighter3D, part: float) -> void:
	Bits3D.rise(world, f.holder.global_position, Color(0.4, 1.0, 0.5), 9, 0.9)
	if not (net or tnet) or f == hero:
		f.hp = minf(f.max_hp, f.hp + f.max_hp * part)

## The walls came down around `at`.
func _fort_hits(f: Fighter3D, at: Vector3) -> void:
	var victim: Fighter3D = f.foe
	if over != "" or victim == null or not victim.alive() or victim.downed() or victim.state == "cast":
		return
	var to := victim.holder.global_position - at
	to.y = 0
	if to.length() > Fort3D.REACH:
		return
	crowd_cheer = 1.0
	_cheer("crowd")
	if victim.aegis_stops(f):
		_on_aegis(f, victim)
		if is_instance_valid(aegis.get(victim)):
			aegis[victim].shatter()
		return
	var u := ult_for(f)
	victim.guard = false
	if not (net or tnet) or victim == hero:
		push[victim] = {"v": to.normalized() * 6.0, "t": 0.4}
	beast_blow = true
	victim.take(float(Fighter3D.DMG["strike"]) * float(u["mult"]), f)
	beast_blow = false
	if victim.alive():
		victim.knock(float(u["down"]))

## Her arrow goes there: the other phone must send it to the same place.
func _volley_mark(f: Fighter3D, at: Vector3) -> void:
	if net and f == hero:
		Online.send_act("mark", {"to": [snappedf(at.x, 0.01), snappedf(at.z, 0.01)]})

## What came down at `at` catches the opponent within `rad` metres; `down` also throws him.
func _volley_hits(f: Fighter3D, at: Vector3, rad: float, mult := 0.0, down := 0.0) -> void:
	if team_on() and over == "":
		ult_splash(f, at, rad, mult if mult > 0.0 else float(ult_for(f)["mult"]))
	var victim: Fighter3D = f.foe
	if over != "" or victim == null or not victim.alive() or _ult_spared(f, victim):
		return
	var to := victim.holder.global_position - at
	to.y = 0
	if to.length() > rad or victim.downed() or victim.state == "cast":
		return
	if victim.airborne():
		_on_dodge(victim)
		return
	if mult <= 0.0:
		mult = float(ult_for(f)["mult"])
	victim.guard = false     # it comes from above the shield
	beast_blow = true
	victim.take(float(Fighter3D.DMG["strike"]) * mult, f)
	_ult_spare(f, victim)
	beast_blow = false
	if down > 0.0 and victim.alive() and not victim.fort:
		crowd_cheer = 1.0
		_cheer("crowd")
		victim.knock(down)

## The sea of Tariq's ultimate, where it covers this place now; else null.
func sea_at(p: Vector3) -> Ships3D:
	for who in volley:
		var v = volley[who]
		if is_instance_valid(v) and v is Ships3D and (v as Ships3D).wet(p):
			return v
	return null

## He fell on the ice: the other phone shows it too.
func _ice_fell(who: Fighter3D) -> void:
	if net and who == hero:
		Online.send_act("slip")

func _volley_poison(f: Fighter3D) -> void:
	var victim: Fighter3D = f.foe
	if over != "" or victim == null:
		return
	var had := victim.hp
	victim.sap(float(ult_for(f)["sap"]), f)
	if victim.hp < had:
		Bits3D.rise(world, victim.holder.global_position, ult_for(f).get("glow", Volley3D.GREEN), 6, 0.7)

## The hurled shield has come `far` metres from `at` along `dir`: does it catch the opponent?
func _aegis_hits(f: Fighter3D, at: Vector3, dir: Vector3, far: float) -> bool:
	var victim: Fighter3D = f.foe
	if over != "" or victim == null or not victim.alive() or victim.downed():
		return false
	var to := victim.holder.global_position - at
	to.y = 0
	var along := to.dot(dir)
	if along < -0.6 or along > far + 0.7 or (to - dir * along).length() > Aegis3D.WIDE:
		return false
	var u := ult_for(f)
	Sfx.play("ult_boom")
	Sfx.play("block_mace")
	shake = maxf(shake, 0.5)
	crowd_cheer = 1.0
	_cheer("crowd")
	if victim.aegis_stops(f):
		_on_aegis(f, victim)
		if is_instance_valid(aegis.get(victim)):
			aegis[victim].shatter()
		return true
	if victim.state == "cast":
		return true
	victim.guard = false
	if not (net or tnet) or victim == hero:
		push[victim] = {"v": dir * 6.0, "t": 0.4}
	if not (net or tnet):
		slow_t = 0.34
		Engine.time_scale = 0.18
	beast_blow = true
	victim.take(float(Fighter3D.DMG["strike"]) * float(u["mult"]), f)
	beast_blow = false
	if victim.alive():
		victim.knock(float(u["down"]))
		_later(Fighter3D.DOWN_FALL, func():
			var body := _body_at(victim)
			Bits3D.dirt(world, Vector3(body.x, 0.0, body.z), 14, 1.0)
			Sfx.play("fall"))
	return true

func move(i: int) -> Dictionary:
	return moves[i] if i >= 0 and i < moves.size() else {}

## An equipped move goes off (the hit moment of its animation): its effect in the
## arena, then its hits one after another on whoever is still in the way.
func _on_skill(who: Fighter3D, sp: Dictionary) -> void:
	var victim: Fighter3D = foe if who == hero else hero
	var fwd := who.forward()
	var kind := String(sp.get("kind", "arc"))
	var fx := String(sp.get("fx", ""))
	var dmg := float(Fighter3D.DMG["strike"]) * float(sp.get("mult", 1.0))
	var n := maxi(1, int(sp.get("hits", 1)))
	var bow := who.style == "bow"
	Sfx.play("skill")
	# what the move is made of, then how it moves
	var snd := String({"lightning": "thunder", "ice": "water", "fire": "fire"}.get(String(sp.get("el", "")), ""))
	if snd == "":
		snd = String({"spin": "wind", "twirl": "whirl_spear", "slam": "quake", "leap": "quake", "wave": "quake", "beam": "beam", "sky": "power"}.get(kind, "power"))
	Sfx.play(snd)
	if float(sp.get("heal", 0.0)) > 0.0:
		who.hp = minf(who.max_hp, who.hp + who.max_hp * float(sp["heal"]))
		Bits3D.rise(world, who.holder.global_position, Color(0.4, 1.0, 0.5), 26, 0.8)
	if bow and kind in ["beam", "fan"]:
		# arrows that carry the move: one great arrow, or a fan of them
		var target := aim_point() if who == hero else victim.chest()
		var count := n if kind == "fan" else 1
		for i in count:
			var off := (float(i) - float(count - 1) * 0.5) * 0.09
			_loose(who, target, true, dmg, off)
		if fx != "":
			Fx3D.play(world, fx, who.muzzle() + fwd * 1.2, fwd)
		return
	var mode := "front"
	var at := who.holder.global_position
	var r := Fighter3D.REACH + (2.0 if kind in KIND_LONG else 0.6)
	var wait := 0.0
	if kind in KIND_SELF:
		mode = "round"
		r = 3.6
	elif kind in KIND_FAR or bow:
		# it falls where the opponent stands now: he can still step out of it
		mode = "spot"
		at = victim.holder.global_position if who != hero or not bow else _ground_under(aim_point())
		r = 2.4
		wait = 0.35
	# solid shapes built in the arena for the blow itself (never a picture card);
	# only a move all round the fighter keeps its film, lying flat on the sand
	var el := String(sp.get("el", ""))
	match mode:
		"front": Bits3D.move_fx(world, who.chest() + fwd * 1.5, el, "front")
		"round":
			fx = _move_fx(sp, mode, fx)
			if fx != "":
				Fx3D.play(world, fx, at + Vector3(0, 0.05, 0), fwd)
			Bits3D.ring(world, at, Bits3D.el_color(el), 3.8, 0.55)
		"spot": _later(wait * 0.5, func(): Bits3D.move_fx(world, at, el, "spot"))
	for i in n:
		ticks.append({"t": wait + 0.12 * i, "who": who, "dmg": dmg, "mode": mode, "at": at, "r": r,
			"stun": float(sp.get("stun", 0.0)) if i == n - 1 else 0.0})

## Where an aimed move comes down: under the opponent when the crosshair is on him,
## otherwise where the line of sight meets the sand.
func _ground_under(p: Vector3) -> Vector3:
	if foe.alive() and p.distance_to(foe.chest()) < 1.6:
		return foe.holder.global_position
	var a := cam.global_position
	var d := p - a
	var g := p
	if d.y < -0.001:
		g = a + d * (a.y / -d.y)
	var flat := Vector2(g.x, g.z).limit_length(WALK_R + 3.0)
	return Vector3(flat.x, 0.0, flat.y)

## The film an equipped move plays: a ready one from the Brackeys bundle, picked
## by where the move lands and by its element (Yahya, Dec 24: these take the
## place of the Gemini sheets). The old sheet plays only if the film is missing.
func _move_fx(sp: Dictionary, mode: String, old: String) -> String:
	var el := String(sp.get("el", ""))
	var nm := ""
	if mode == "round":
		nm = {"fire": "flip_fire_ring", "lightning": "flip_electric_ring"}.get(el, "flip_vortex")
	return nm if Fx3D.has(nm) else old

func _later(sec: float, cb: Callable) -> void:
	get_tree().create_timer(maxf(0.01, sec)).timeout.connect(cb)

func _ticks(dt: float) -> void:
	var keep: Array = []
	for k in ticks:
		k["t"] -= dt
		if k["t"] > 0.0:
			keep.append(k)
			continue
		var who: Fighter3D = k["who"]
		var victim: Fighter3D = foe if who == hero else hero
		if not victim.alive() or over != "":
			continue
		var to := victim.holder.global_position - who.holder.global_position
		to.y = 0
		var hit := false
		match String(k["mode"]):
			"front": hit = to.length() <= float(k["r"]) and (to.length() <= Fighter3D.CLOSE or to.normalized().dot(who.forward()) > Fighter3D.CONE)
			"round": hit = to.length() <= float(k["r"])
			"spot": hit = victim.holder.global_position.distance_to(k["at"]) <= float(k["r"])
		if not hit:
			continue
		if victim.airborne():
			_on_dodge(victim)
			continue
		var stopped := victim.aegis_stops(who)
		victim.take(float(k["dmg"]), who)
		if not stopped and float(k["stun"]) > 0.0 and victim.alive():
			victim.stun(float(k["stun"]))
			Sfx.play("stun")
			Fx3D.play(world, "stun", victim.holder.global_position + Vector3(0, 0.04, 0), victim.forward())
	ticks = keep

func drink() -> void:
	if potions <= 0 or pot_cd > 0.0 or over != "" or not hero.alive() or hero.hp >= hero.max_hp or _net_wait():
		return
	potions -= 1
	pot_cd = POT_WAIT
	var h := minf(hero.max_hp - hero.hp, hero.max_hp * POT_HEAL * (1.0 + float(hero.pas.get("potion", 0.0)) / 100.0))
	hero.hp += h
	Sfx.play("potion_heal")
	Bits3D.rise(world, hero.holder.global_position, Color(0.4, 1.0, 0.5), 26, 0.8)
	hud.pops.append({"t": 0.0, "num": "+%d" % int(round(h)), "word": "", "foe": false, "at": hero.chest(), "side": 1.0, "big": false, "col": Color("#8fe08a")})
	potion_used.emit()
	stats["p"]["potions"] = int(stats["p"]["potions"]) + 1
	if net:
		Online.send_act("potion")
	elif tnet:
		Online.team_act(t_me, "potion")
	hud.queue_redraw()

const ARENA_R := 19.0      # wall radius in metres
const WALK_R := 13.5       # how far from the centre the commander may walk
const SPEED := 3.4         # walk speed, m/s
const RUN_SPEED := 6.4     # stick pulled past its ring, forward
var run := false           # the finger holds the stick past its ring, forward
var run_lock := false      # running stays on after the finger lets go (the lock above the stick)
const CAM_OFF := Vector3(0.6, 0.3, 3.2)   # right, up, back from the shoulder pivot
const R_STICK := 62.0

var vp: SubViewport
var box: SubViewportContainer
var world: Node3D
var swings := 0
var crowd_mat: ShaderMaterial   # the people on the seats; its "cheer" makes them jump
var crowd_cheer := 0.0
var push := {}            # a fighter thrown back by a blow: Fighter3D -> {"v": metres a second, "t": seconds left}
var flash := 0.0          # the screen whitens for a moment (the last blow); the hud draws it
var slow_t := 0.0         # real seconds of slow motion left
var feet_side := {}
var sky_ring: MeshInstance3D
var fx_was := {}
var bits_over := false
var fx_fall := {}   # dying fighters whose body has not reached the sand yet
var demo_mv := 0
var dev_look := Vector3.INF
var dev_aim := Vector3.ZERO   # with dev_cam: where a shooter aims, since the camera no longer says it
var dev_cam := Vector3.ZERO   # dev demos: a fixed camera place (looks at the two fighters)
var ai_walks := false   # ...and walk him too (or his steps would freeze: two walks in one frame)
var ai_off := false     # dev demos move the opponent themselves
var cam: Camera3D
var hero: Fighter3D
var foe: Fighter3D
var yaw := 0.0             # camera yaw; 0 looks toward -z
var pitch := 0.12
var yaw_t := 0.0           # where the finger asked the camera to be; yaw eases to it
var pitch_t := 0.12
var piv := Vector3.ZERO
var stick_id := -99
var stick_vec := Vector2.ZERO
var look_id := -99
var aiming := false        # an archer holds SHOOT: the camera comes closer, the button is his aim stick
var aim_k := 0.0           # 0 normal view .. 1 fully zoomed in
const FOV := 58.0
const AIM_FOV := 40.0      # narrower lens while aiming
const AIM_SIDE := 1.05     # camera to the right of the shoulder while aiming (CAM_OFF.x normally)
const AIM_BACK := 2.1      # camera distance behind the shoulder while aiming (CAM_OFF.z normally)
const AIM_TURN := Vector2(1.9, 1.3)   # rad/s at full stick: sideways, up/down
## Sword, shield and spear fighters (not archers): when the finger leaves the camera alone
## the camera turns by itself to keep the opponent in view (Yahya, Dec 20).
const LOCK_WAIT := 0.8     # seconds without a camera drag before it takes over
const LOCK_RATE := 3.2     # how fast it swings to the opponent
var look_idle := 9.0
## A skill pressed near the opponent goes for him by itself: he turns to him and closes in.
const SKILL_NEAR := 5.0    # metres: closer than this the skill hunts the opponent
const SKILL_STOP := 2.4    # he stops closing in at this distance
const BLOW_NEAR := 3.6     # the same for a plain or heavy blow, from closer
const BLOW_STOP := 2.4
var skill_hunt := false
var hunt_stop := 2.4
var hud: Control
var char_id := "attila"   # set before the node enters the tree (3D Studio test)
var foe_id := "attila"

func _ready() -> void:
	Bits3D.lite = Data.fx_lite_on()
	layer = 120
	box = SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.use_occlusion_culling = true      # the project's setting reaches only the main screen
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	_build_arena()
	_start_fight()
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 420.0   # the castle and the oasis have a sky dome and far dunes
	world.add_child(cam)
	cam.make_current()
	if castle:
		var fader := OcclusionFader.new()
		add_child(fader)
		fader.setup(cam, func() -> Vector3: return _cam_who().holder.position + Vector3(0, 1.1, 0))
		for m: MeshInstance3D in Castle3D.in_the_way(world):
			fader.watch(m)
	piv = hero.holder.position
	_place_cam(1.0)
	hud = load("res://scripts/b3d/hud3d.gd").new()
	hud.host = self
	add_child(hud)
	LastBreath3D.warm(world, hero.chest(), box)
	if _intro_ok():
		_intro_begin()

# ---------------- the walk in ----------------
## A duel in the castle opens with both fighters coming in (Yahya, Jan 1 2027): the
## player's gate swings open and his commander walks in, then the gate across the yard
## opens and the opponent walks in; then the gates shut and the fight begins. Its
## effects are CastleFx (approved by him as a draft, Jan 2). A touch
## skips it. Not in online, team, boss, range and ghost fights (their starts are their own).
var intro_on := true
var intro_t := -1.0         # seconds into the walk in; below zero when there is none
var intro_b := -1.0         # when the opponent's part began
var intro_c := -1.0         # when the last shot began
var intro_end := -1.0
var gate_k := [0.0, 0.0]    # how far each gate stands open (0 the far one, 1 the player's)
var gate_to := [0.0, 0.0]

func _intro_ok() -> bool:
	if not intro_on or not castle or net or boss or range_on or team_n > 1 or ghosts > 0:
		return false
	for a: String in ["--smoke", "--shots"]:
		if a in OS.get_cmdline_args() or a in OS.get_cmdline_user_args():
			return false
	return true

func _intro_begin() -> void:
	intro_t = 0.0
	intro_b = -1.0
	intro_c = -1.0
	intro_end = -1.0
	ai_off = true
	hud.visible = false
	hero.holder.position = Castle3D.gate_at(1, 1.0)
	hero.holder.rotation.y = PI
	foe.holder.position = Castle3D.gate_at(0, 1.0)
	foe.holder.rotation.y = 0.0
	_intro_gate(1, hero)

func _intro_col(f: Fighter3D) -> Color:
	return f.holder.get_meta("trail_color", Color(1.0, 0.82, 0.55))

func _intro_name(f: Fighter3D) -> String:
	return f.label if f.label != "" else f.id.replace("_", " ")

## A gate opens for the one who comes in: its sound, crumbs and sparks, the banners in
## a gust, birds off the gatehouse, the evening light through the doorway, his name.
func _intro_gate(which: int, f: Fighter3D) -> void:
	gate_to[which] = 1.0
	Ghost3D.sound("castle_gate", -4.0)
	var col := _intro_col(f)
	var a := Castle3D.gate_angle(which)
	CastleFx.gate(world, a, col)
	CastleFx.birds(world, a)
	Castle3D.gust(which, 1.0)
	Castle3D.light(world, which, col)
	var side := 1.0 if which == 1 else -1.0
	CastleFx.name_up(world, _intro_name(f), Vector3(-4.1 * side, 1.0, 14.4 * side), atan2(0.5 * side, -side), col)
	intro_step[f] = 0.0
	intro_flared[f] = false

## One of them comes in at a walk (Yahya: the run was too fast, and he must not slide):
## the pace is what his walking clip really covers on the ground, so his feet hold.
const INTRO_PACE := 2.3      # metres a second (the fight's walk is 3.4, a run 6.4)
var intro_step := {}
var intro_flared := {}
func _intro_run(f: Fighter3D, to: Vector3, dt: float) -> bool:
	var left := to - f.holder.position
	left.y = 0.0
	if left.length() < 0.12:
		f.holder.position = to
		f.walk(Vector3.ZERO, dt, 0.0)
		return true
	var way := left.normalized()
	var pace := minf(INTRO_PACE, left.length() / maxf(dt, 0.001))
	f.walk(way, dt, pace, true, false)
	# a footfall every half stride: grains of sand fly
	intro_step[f] = float(intro_step.get(f, 0.0)) + pace * dt
	if float(intro_step[f]) > 0.75:
		intro_step[f] = 0.0
		CastleFx.step(world, f.holder.position, way)
	# between the two fire bowls: they leap up in his colour
	if not bool(intro_flared.get(f, true)) and Vector2(f.holder.position.x, f.holder.position.z).length() < 16.2:
		intro_flared[f] = true
		CastleFx.flare(world, Castle3D.fires(1 if f == hero else 0), _intro_col(f))
	return false

## The walk-in in three shots, so it stays short at a true walking pace: the commander
## leaves his gate; the opponent leaves his; then, over the commander's shoulder, the
## opponent walks his last steps and the fight opens.
const INTRO_SHOT := 3.3
const COUNT_BEAT := 0.7      # seconds each number of the count stands
func _intro_tick(dt: float) -> void:
	intro_t += dt
	hero.guard = false      # nobody raises a shield on the way in
	foe.guard = false
	var hp := hero.holder.position
	if intro_b < 0.0:
		# shot 1: his gate opens, he comes towards the camera, which backs away before him
		if intro_t < 0.75:
			hero.walk(Vector3.ZERO, dt, 0.0)
		else:
			if intro_t - dt < 0.75:
				crowd_cheer = 1.0
				_cheer("crowd")
				CastleFx.petals(world, Castle3D.gate_angle(1), _intro_col(hero))
			_intro_run(hero, HERO_AT, dt)
		foe.walk(Vector3.ZERO, dt, 0.0)
		dev_cam = Vector3(2.5, 1.75, clampf(hp.z - 6.5, HERO_AT.z - 4.4, 11.5))
		dev_look = hp + Vector3(0, 1.3, 0)
		if intro_t >= 0.75 + INTRO_SHOT:
			intro_b = intro_t
			# the cut: unseen, he is already in his place
			hero.holder.position = HERO_AT
			hero.holder.rotation.y = PI
			gate_to[1] = 0.0
			Castle3D.gust(1, 0.0)
			_intro_gate(0, foe)
	elif intro_c < 0.0:
		# shot 2: the same at the other gate
		hero.walk(Vector3.ZERO, dt, 0.0)
		if intro_t < intro_b + 0.75:
			foe.walk(Vector3.ZERO, dt, 0.0)
		else:
			_intro_run(foe, FOE_AT, dt)
		var fp := foe.holder.position
		dev_cam = Vector3(-2.5, 1.75, clampf(fp.z + 6.5, -11.5, FOE_AT.z + 4.4))
		dev_look = fp + Vector3(0, 1.3, 0)
		if intro_t >= intro_b + 0.75 + INTRO_SHOT:
			intro_c = intro_t
			# the cut: he is a few steps short of his place, and the fight's own camera takes over
			foe.holder.position = FOE_AT + Vector3(0, 0, -3.4)
			gate_to[0] = 0.0
			Castle3D.gust(0, 0.0)
			dev_cam = Vector3.ZERO
			dev_look = Vector3.INF
			piv = hero.holder.position
	else:
		# shot 3: over the commander's shoulder
		hero.walk(Vector3.ZERO, dt, 0.0)
		if _intro_run(foe, FOE_AT, dt) and intro_end < 0.0:
			intro_end = intro_t + 0.3
			hud.visible = true
		# both stand in their places: the count (Yahya: "after the scene a count 1 2 3 fight")
		if intro_end >= 0.0 and intro_t >= intro_end:
			var n := int((intro_t - intro_end) / COUNT_BEAT)
			if n >= 3:
				_intro_done()
				say("FIGHT!", 1.2)
				# the bell, the crowd on its feet, and every fire bowl leaps in his colour
				Sfx.play("gong")
				_cheer("crowd")
				crowd_cheer = 1.0
				CastleFx.flare(world, Castle3D.fires(-1), _intro_col(hero), 1.0)
				return
			if banner != str(n + 1):
				say(str(n + 1), COUNT_BEAT + 0.3)
				Ghost3D.sound("count_drum", -2.0)
			hud.queue_redraw()
	hero.tick(dt)
	foe.tick(dt)

## The walk in is over (or was skipped): both stand in their places and the fight opens.
func _intro_done() -> void:
	if intro_t < 0.0:
		return
	intro_t = -1.0
	hero.holder.position = HERO_AT
	hero.holder.rotation.y = PI
	foe.holder.position = FOE_AT
	foe.holder.rotation.y = 0.0
	gate_to = [0.0, 0.0]
	Castle3D.gust(0, 0.0)
	Castle3D.gust(1, 0.0)
	Castle3D.lights_off()
	CastleFx.clear()
	dev_cam = Vector3.ZERO
	dev_look = Vector3.INF
	piv = hero.holder.position
	ai_off = false
	ai_cd = maxf(ai_cd, 1.2)
	hud.visible = true
	_open_sounds()

## A warning before the opponent's heavy blow (Yahya, Jan 2): as he winds up, a small
## solid mark in his own colour springs up over his head, so a block is a matter of
## skill. Real 3D pieces (a tapering bar and a stud), never a picture card.
var tell_n := -1
func _tell_tick() -> void:
	if foe == null or foe.atk_n == tell_n:
		return
	tell_n = foe.atk_n
	if foe.atk_name != "heavy" or over != "" or intro_t >= 0.0:
		return
	var col: Color = foe.holder.get_meta("trail_color", Color(1.0, 0.45, 0.3))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lightened(0.25)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var edge := StandardMaterial3D.new()
	edge.albedo_color = col.darkened(0.55)
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := Node3D.new()
	for d: Array in [[1.0, mat], [1.22, edge]]:
		var bar := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.16, 0.42, 0.1) * float(d[0])
		bar.mesh = pm
		bar.rotation.z = PI            # the point down, like the stroke of "!"
		bar.position = Vector3(0, 0.36, -0.03 if d[1] == edge else 0.0)
		bar.material_override = d[1]
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.add_child(bar)
		var dot := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.11, 0.1) * float(d[0])
		dot.mesh = bm
		dot.rotation.z = PI / 4
		dot.position = Vector3(0, 0.0, -0.03 if d[1] == edge else 0.0)
		dot.material_override = d[1]
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.add_child(dot)
	var tall := float(foe.holder.get_meta("def", {}).get("height", 2.2))
	foe.holder.add_child(mark)
	mark.top_level = true
	mark.global_position = foe.holder.global_position + Vector3(0, tall * 0.96, 0)
	mark.look_at(cam.global_position, Vector3.UP, true)
	mark.rotation.z = randf_range(-0.18, 0.18)
	mark.scale = Vector3.ONE * 0.1
	var big := randf_range(1.25, 1.55)
	var tw := mark.create_tween()
	tw.tween_property(mark, "scale", Vector3.ONE * big, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.32)
	tw.tween_property(mark, "scale", Vector3.ONE * 0.05, 0.1)
	tw.tween_callback(mark.queue_free)

## The castle answers the fight: its gate banners shake after a heavy blow, and the
## crowd throws petals over the commander who has won (Yahya, Jan 2).
var shake_banners := 0.0
var win_petals := false
func _castle_life(dt: float) -> void:
	if intro_t < 0.0:
		var was := shake_banners
		shake_banners = maxf(0.0, shake_banners - dt)
		if was > 0.0 or shake_banners > 0.0:
			var k := clampf(shake_banners / 0.5, 0.0, 1.0)
			Castle3D.gust(0, k)
			Castle3D.gust(1, k)
	if over == "win" and not win_petals and crowd_mat != null:
		win_petals = true
		CastleFx.petal_rain(world, hero.holder.position, hero.holder.get_meta("trail_color", Color(1.0, 0.82, 0.55)))
	elif over == "":
		win_petals = false

func _gates(dt: float) -> void:
	for i in 2:
		if gate_k[i] != gate_to[i]:
			gate_k[i] = move_toward(gate_k[i], gate_to[i], dt / 0.9)
			Castle3D.open(i, smoothstep(0.0, 1.0, gate_k[i]))

func _input(e: InputEvent) -> void:
	if intro_t > 0.5 and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		_intro_done()
## The last tenth of a life (LastBreath3D): on every fighter, and on the player's screen.
var screen_k := 0.0
var screen_m: ShaderMaterial = null

func _breath_of(f: Fighter3D) -> LastBreath3D:
	var b = f.holder.get_meta("breath") if f.holder.has_meta("breath") else null
	return b if b is LastBreath3D else null

func _breath_tick(dt: float) -> void:
	for f: Fighter3D in ([hero] + mates + rivals if team_on() else [hero, foe]):
		if boss and f == foe:
			continue      # the giant has a rage of his own
		if not f.holder.has_meta("breath"):
			if not LastBreath3D.low(f):
				continue
			var made := LastBreath3D.add(f, world)
			f.holder.set_meta("breath", made if made != null else false)   # false = a stand-in without bones
		var b := _breath_of(f)
		if b != null:
			b.f = f
			b.step(dt)
	screen_k = move_toward(screen_k, 1.0 if LastBreath3D.low(hero) and over == "" else 0.0, dt * 1.4)
	if screen_k <= 0.0:
		if screen_m != null and box.material == screen_m:
			box.material = null
		return
	if screen_m == null:
		screen_m = ShaderMaterial.new()
		screen_m.shader = LastBreath3D.shader(LastBreath3D.SCREEN)
	box.material = screen_m
	var mine := _breath_of(hero)
	screen_m.set_shader_parameter("k", screen_k)
	screen_m.set_shader_parameter("beat", mine.beat if mine != null else 0.0)

# ---------------- arena ----------------
## Which place the fight stands in: "" = the Arena (the castle courtyard), "oasis" /
## "oasis_dark" = map chapter 1, "egypt" / "egypt_dark" = chapter 2 (the temple on the
## Nile), "sand" = the old sand arena with its crowd (dev only).
var arena_id := ""
var castle := false         # the fight stands in the castle courtyard
## The map's ghost stages: this many black ghosts stand in the fight (0 = an ordinary
## opponent). One fights at a time; the next comes up out of the mist when he falls.
var ghosts := 0
var ghost_boss := ""        # the last of them is the chapter's boss, under this name
var free_on_win := false    # ...and beating him gives the place back its life (Oasis3D.restore)
var ghosts_left := 0
var ghost_wait := 0.0
const GHOST_BOSS_SIZE := 1.32
## The Keeper's own attack: he rears, a lane of shadow shows where he will ride, and he
## gallops down it with the spear low. Stepping or jumping out of the lane avoids it.
const CHARGE_EVERY := 10.0
const CHARGE_WARN := 1.0
const CHARGE_SPEED := 15.0
const CHARGE_W := 2.4
const CHARGE_DMG := 20.0
const STOMP_R := 3.2
const STOMP_DMG := 9.0
var charge_cd := 6.0
var charge_t := -1.0
var charge_dir := Vector3.ZERO
var charge_len := 0.0
var charge_run := 0.0
var charge_hit := false
var charge_mark: MeshInstance3D = null
var charge_fill: Node3D = null
var charge_puff := 0.0
var charge_side := 1.0
var kp_blink_cd := 0.6       # the Keeper's ride through the mist: he is gone here and comes out at the player's flank
var kp_blink := -1.0
var kp_blink_to := Vector3.ZERO
const KP_BLINK_T := 0.7
## The chapter's boss is down: the place the fight stands in gets its life back.
func _place_restore() -> void:
	if arena_id.begins_with("egypt"):
		Egypt3D.restore()
	else:
		Oasis3D.restore()

func _build_arena() -> void:
	if arena_id.begins_with("oasis"):
		Oasis3D.build(self, world, arena_id == "oasis_dark")
		return
	if arena_id.begins_with("egypt"):
		Egypt3D.build(self, world, arena_id == "egypt_dark")
		return
	if arena_id == "":
		castle = true
		# one fight in three is by night (Yahya: "at random"); dev words force either
		var words := OS.get_cmdline_user_args()
		Castle3D.night = ("night" in words) or (randi() % 3 == 0 and not ("day" in words) and not ("--battle3d" in words))
		Castle3D.build(self, world)
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd4f5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffe2b8")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.12
	# warm desert haze: far walls and seats soften into the evening light
	env.fog_enabled = true
	env.fog_light_color = Color("#f2b98a")
	env.fog_density = 0.007
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.15
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	Polish3D.sun(sun)
	world.add_child(sun)
	# sand floor
	var floor_m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = ARENA_R + 1.0
	disc.bottom_radius = ARENA_R + 1.0
	disc.height = 0.02
	disc.radial_segments = 48
	floor_m.mesh = disc
	floor_m.position.y = -0.01
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/3d/arena/sand_tile.jpg")
	fm.uv1_triplanar = true
	fm.uv1_scale = Vector3(0.22, 0.22, 0.22)
	fm.roughness = 1.0
	fm.albedo_color = Color(0.8, 0.66, 0.5)
	if ResourceLoader.exists(SAND_ART):
		# Yahya's low-poly sand (Dec 21): one tile every 9 m, its own colours
		fm.albedo_texture = load(SAND_ART)
		fm.uv1_scale = Vector3(0.11, 0.11, 0.11)
		fm.albedo_color = Color(0.5, 0.45, 0.4)
	_sand_noise(fm)
	floor_m.material_override = fm
	Combo3D.sand_mat = fm
	floor_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(floor_m)
	_build_wall_ring()

## Procedural noise turns the flat sand colour into sand (Yahya, Dec 31). Three noises,
## all made in code, none of them a picture file:
##   grain   fine bumps the sun catches (normal map, 3 cm grains)
##   ripples long wind ripples and soft dunes (second normal, its own scale)
##   tone    wide lighter and darker patches so the 9 m tile no longer repeats
## The tone stays between 84% and 100% (darker noise made the sand look dirty).
## Skipped with light effects on, and with the dev word "sandoff" (the look before).
static var _sand_tex := {}
func _sand_noise(fm: StandardMaterial3D) -> void:
	if Bits3D.lite or "sandoff" in OS.get_cmdline_user_args():
		return
	if _sand_tex.is_empty():
		var grain := FastNoiseLite.new()
		grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		grain.frequency = 0.1
		grain.fractal_octaves = 3
		grain.fractal_gain = 0.6
		var gt := NoiseTexture2D.new()
		gt.width = 512
		gt.height = 512
		gt.seamless = true
		gt.as_normal_map = true
		gt.bump_strength = 9.0
		gt.generate_mipmaps = true
		gt.noise = grain
		var wind := FastNoiseLite.new()
		wind.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		wind.frequency = 0.012
		wind.fractal_octaves = 2
		wind.domain_warp_enabled = true
		wind.domain_warp_amplitude = 38.0
		wind.domain_warp_frequency = 0.01
		var wt := NoiseTexture2D.new()
		wt.width = 512
		wt.height = 512
		wt.seamless = true
		wt.as_normal_map = true
		wt.bump_strength = 16.0
		wt.generate_mipmaps = true
		wt.noise = wind
		var tone := FastNoiseLite.new()
		tone.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		tone.frequency = 0.006
		tone.fractal_octaves = 7
		tone.fractal_lacunarity = 2.6
		tone.fractal_gain = 0.62
		tone.seed = 7
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.84, 0.74, 0.6))
		ramp.set_color(1, Color(1.0, 0.99, 0.95))
		var tt := NoiseTexture2D.new()
		tt.width = 512
		tt.height = 512
		tt.seamless = true
		tt.generate_mipmaps = true
		tt.color_ramp = ramp
		tt.noise = tone
		_sand_tex = {"grain": gt, "wind": wt, "tone": tt}
	fm.normal_enabled = true
	fm.normal_texture = _sand_tex["grain"]
	fm.normal_scale = 1.0
	fm.detail_enabled = true
	fm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	fm.uv2_triplanar = true
	fm.uv2_scale = Vector3(0.037, 0.037, 0.037)
	fm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	fm.detail_albedo = _sand_tex["tone"]
	fm.detail_normal = _sand_tex["wind"]

## Yahya's 3D wall piece (assets/3d/arena/arena_wall.glb, Dec 21) set side by side
## all round the sand, with his gates, stands, towers, torches, palms and sky.
const WALL_GLB := "res://assets/3d/arena/arena_wall.glb"
const WALL_H := 5.0        # metres tall
const WALL_FACE := 1.0     # which side of the piece looks into the arena (+x or -x)
const GATE_GLB := "res://assets/3d/arena/arena_gate.glb"
const STANDS_GLB := "res://assets/3d/arena/arena_stands.glb"
const STANDS_W := 13.0     # metres wide, one block of seats
const TORCH_FIRE_Y := 1.82
const TORCH_GLB := "res://assets/3d/arena/arena_torch.glb"
const TOWER_GLB := "res://assets/3d/arena/arena_tower.glb"
const PALM_GLB := "res://assets/3d/arena/arena_palm.glb"
const SAND_ART := "res://assets/3d/arena/arena_sand.jpg"
const SKY_ART := "res://assets/3d/arena/arena_sky.jpg"
const SKY_BASE := -3.0                # where the sky picture's bottom edge sits
const SKY_TOP := Color("#4a82b8")     # the picture's top colour, carried on above it
const STANDS_FACE := 1.0   # which side of the seats looks into the arena (+z or -z)

func _build_wall_ring() -> void:
	if not ResourceLoader.exists(WALL_GLB):
		return
	var ps: PackedScene = load(WALL_GLB)
	if ps == null:
		return
	var probe: Node3D = ps.instantiate()
	var box := _bounds(probe)
	probe.free()
	if box.size.y <= 0.0:
		return
	var k := WALL_H / box.size.y
	var length := box.size.z * k
	var r := ARENA_R + box.size.x * k * 0.5
	var n := int(ceil(TAU * r / (length * 0.985)))
	n += (4 - n % 4) % 4      # a gate on each of the four sides
	var slot := TAU * r / n
	var gate: PackedScene = load(GATE_GLB) if ResourceLoader.exists(GATE_GLB) else null
	var gbox := AABB()
	if gate != null:
		var gp: Node3D = gate.instantiate()
		gbox = _bounds(gp)
		gp.free()
	for i in n:
		var a := TAU * i / n
		var at := Vector3(sin(a) * r, 0, -cos(a) * r)
		var inw := -at.normalized() * WALL_FACE
		var is_gate := gate != null and gbox.size.z > 0.0 and i % (n / 4) == 0
		var piece: Node3D = gate.instantiate() if is_gate else ps.instantiate()
		var b := gbox if is_gate else box
		# every piece fills its slot along the ring; a gate keeps its own proportions
		var kz := slot / b.size.z * 1.01
		# the gate's wall stands as tall as the wall beside it (Yahya, Dec 24)
		var kg := WALL_H / b.size.y
		piece.scale = Vector3(kg, kg, kz) if is_gate else Vector3(k, k, kz)
		piece.rotation.y = atan2(-inw.z, inw.x)
		piece.position = at - Vector3(0, b.position.y * piece.scale.y, 0)
		world.add_child(piece)
		Polish3D.stone(piece)
		Polish3D.cloth(piece)
	var top := WALL_H
	# the seats with the crowd: a second ring behind the wall, starting at its top
	if ResourceLoader.exists(STANDS_GLB):
		var ss: PackedScene = load(STANDS_GLB)
		var sp: Node3D = ss.instantiate()
		var sb := _bounds(sp)
		sp.free()
		if sb.size.x > 0.0:
			var ks := STANDS_W / sb.size.x
			var depth := sb.size.z * ks
			var rs := r + box.size.x * k * 0.5 + depth * 0.5 - 0.4
			var inner := rs - depth * 0.5
			var m := int(ceil(TAU * inner / (STANDS_W * 0.99)))
			m += (4 - m % 4) % 4      # a whole block stands over each gate
			var stand_xf: Array = []
			for i in m:
				var a := TAU * i / m
				var at := Vector3(sin(a) * rs, 0, -cos(a) * rs)
				var piece: Node3D = ss.instantiate()
				piece.scale = Vector3(TAU * inner / m / sb.size.x * 1.02, ks, ks)
				# its long side lies along the ring, its front (STANDS_FACE on z) looks in
				piece.rotation.y = atan2(at.x, at.z) + (PI if STANDS_FACE > 0.0 else 0.0)
				piece.position = at + Vector3(0, WALL_H * 0.82 - sb.position.y * ks, 0)
				world.add_child(piece)
				Polish3D.stone(piece, 5.0, 0.6)
				stand_xf.append(piece.transform)
			top = WALL_H * 0.82 + sb.size.y * ks
			# the crowd: every spectator sits on a real step of a seats block (read
			# off the model), so nobody hangs in the air between blocks or over a gate
			var probe2: Node3D = ss.instantiate()
			var kx := TAU * inner / m / sb.size.x * 1.02
			var local: Array = Crowd3D.seats(probe2, 0.95 / kx, [0.25, 0.15, 0.05, -0.05, -0.15, -0.25].map(func(z): return sb.get_center().z + z * sb.size.z / 0.82 * STANDS_FACE), sb.position.y + sb.size.y * 0.7)
			probe2.free()
			var places: Array = []
			for xf in stand_xf:
				for q in local:
					places.append(xf * q)
			crowd_mat = Crowd3D.build(world, places)
	# torches stand inside along the wall, towers rise between the gates, palms
	# show over the stands from outside
	var n8 := 8
	for i in n8:
		var a := TAU * (i + 0.5) / n8
		_prop(TORCH_GLB, a, ARENA_R - 0.55, 1.9, 0.0)
		if ResourceLoader.exists(TORCH_GLB):
			Bits3D.torch(world, Vector3(sin(a) * (ARENA_R - 0.55), TORCH_FIRE_Y, -cos(a) * (ARENA_R - 0.55)))
			Polish3D.halo(world, Vector3(sin(a) * (ARENA_R - 0.55), TORCH_FIRE_Y, -cos(a) * (ARENA_R - 0.55)), i)
	Bits3D.air(world, WALK_R)
	Polish3D.drift(world, WALK_R)
	Polish3D.shimmer(world, ARENA_R - 0.35)
	for i in 4:
		var a := TAU * (i + 0.5) / 4
		_prop(TOWER_GLB, a, r + 2.2, maxf(top, WALL_H) + 6.0, 0.0)
	for i in 12:
		var a := TAU * (i + 0.37) / 12
		_prop(PALM_GLB, a, 40.0 + 3.0 * (i % 3), top + 7.0 + 2.0 * (i % 2), 0.0)
		if world.get_child_count() > 0 and ResourceLoader.exists(PALM_GLB):
			_sway(world.get_child(world.get_child_count() - 1), float(i))
	if ResourceLoader.exists(SKY_ART):
		# Yahya's sky all round: it runs once and mirrors back, so the ring closes
		var tex: Texture2D = load(SKY_ART)
		var sr := 70.0
		var sh := PI * sr * float(tex.get_height()) / float(tex.get_width())
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 64
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var u0 := _mirror_u(float(i) / seg)
			var u1 := _mirror_u(float(i + 1) / seg)
			var p0 := Vector3(sin(a0) * sr, SKY_BASE, -cos(a0) * sr)
			var p1 := Vector3(sin(a1) * sr, SKY_BASE, -cos(a1) * sr)
			var up := Vector3(0, sh, 0)
			for v in [[p0, Vector2(u0, 1)], [p0 + up, Vector2(u0, 0)], [p1 + up, Vector2(u1, 0)],
					[p0, Vector2(u0, 1)], [p1 + up, Vector2(u1, 0)], [p1, Vector2(u1, 1)]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
		var sky := MeshInstance3D.new()
		sky.mesh = st.commit()
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = tex
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.disable_fog = true
		sky.material_override = sm
		sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(sky)
		sky_ring = sky
		for c in world.get_children():
			if c is WorldEnvironment:
				c.environment.background_color = SKY_TOP

## A palm moves in the wind: its top leans to and fro, its foot stays put. The
## model keeps its own picture; only where its points stand changes.
const SWAY := "
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float phase = 0.0;
uniform float base_y = 0.0;
uniform float tall = 1.0;
void vertex() {
	float k = clamp((VERTEX.y - base_y) / tall, 0.0, 1.0);
	k = k * k;
	VERTEX.x += sin(TIME * 0.9 + phase) * 0.035 * tall * k;
	VERTEX.z += cos(TIME * 0.7 + phase * 1.7) * 0.025 * tall * k;
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
}
"
static var _sway_sh: Shader

func _sway(piece: Node, phase: float) -> void:
	if piece == null:
		return
	if _sway_sh == null:
		_sway_sh = Shader.new()
		_sway_sh.code = SWAY
	for mi in piece.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = mi.mesh.get_aabb()
		for si in mi.mesh.get_surface_count():
			var old: Material = mi.get_active_material(si)
			if not (old is BaseMaterial3D) or (old as BaseMaterial3D).albedo_texture == null:
				continue
			var m := ShaderMaterial.new()
			m.shader = _sway_sh
			m.set_shader_parameter("tex", (old as BaseMaterial3D).albedo_texture)
			m.set_shader_parameter("phase", phase)
			m.set_shader_parameter("base_y", bb.position.y)
			m.set_shader_parameter("tall", maxf(0.01, bb.size.y))
			mi.set_surface_override_material(si, m)

## One piece of the arena's furniture standing on the sand: at angle a round the
## centre, rad metres out, tall metres high, turned to look at the centre.
func _prop(path: String, a: float, rad: float, tall: float, y: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var ps: PackedScene = load(path)
	if ps == null:
		return
	var piece: Node3D = ps.instantiate()
	var b := _bounds(piece)
	if b.size.y <= 0.0:
		piece.free()
		return
	var k := tall / b.size.y
	piece.scale = Vector3(k, k, k)
	var at := Vector3(sin(a) * rad, 0, -cos(a) * rad)
	var inw := -at.normalized()
	piece.rotation.y = atan2(-inw.z, inw.x)
	piece.position = at + Vector3(0, y - b.position.y * k, 0)
	world.add_child(piece)
	if path == TOWER_GLB:
		Polish3D.stone(piece)
		Polish3D.cloth(piece)

func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mi: MeshInstance3D = c
		var b: AABB = mi.transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## 0..1 round the ring -> picture u: 0..1 on the first half, back 1..0 on the second.
## The picture's middle (the big gate) faces the hero at the start.
func _mirror_u(t: float) -> float:
	var x := fposmod(t + 0.25, 1.0) * 2.0
	return x if x <= 1.0 else 2.0 - x

# ---------------- the fight ----------------
const HERO_AT := Vector3(0, 0, 5.0)
const FOE_AT := Vector3(0, 0, -4.0)
const FOE_SPEED := 2.5

var ai_cd := 1.2           # seconds until the opponent's next decision
var ai_guard := 0.0        # seconds the opponent still holds his guard
var ai_side := 1.0
var over := ""             # "" while fighting, then "win" / "lose"
var over_t := 0.0
var shake := 0.0
var hits := 0

func _start_fight() -> void:
	hero = Fighter3D.new(char_id, world, HERO_AT, PI)
	foe = Fighter3D.new(_ghost_id() if ghosts > 0 else foe_id, world, FOE_AT, 0.0)
	if net:
		_net_place()
	foe.max_hp = Fighter3D.MAX_HP * foe_hp_k
	foe.hp = foe.max_hp
	if boss:
		# his bar is the shared one: a blow here moves it by boss_k points there
		boss_k = maxf(0.01, boss_k)
		foe.max_hp = maxf(1.0, boss_max / boss_k)
		foe.hp = clampf(boss_hp0 / boss_k, 1.0, foe.max_hp)
		foe.holder.scale = Vector3.ONE * boss_size
		boss_clock = BOSS_T
	foe.power = foe_pow
	if ghosts > 0:
		ghosts_left = ghosts - 1
		_ghost_dress(foe)
		Ghost3D.rise(self, world, foe.holder, FOE_AT)
		ai_cd = maxf(ai_cd, Ghost3D.RISE_T + 0.6)
	if range_on:
		_range_begin()
	hero.pas = clean_pas(hero_pas)
	if dash_lvl < 0:
		dash_lvl = Cmdrs.tal_lvl(Cmdrs.main_id(), Dash3D.TALENT)
	# Lion's Roar and the like: the opponent's first attack comes later
	ai_cd += float(hero.pas.get("foe_slow", 0.0))
	if ghosts == 0:
		foe.label = foe_label
	if hero_label != "":
		hero.label = hero_label
	hero.foe = foe
	foe.foe = hero
	foe.rooted = boss
	hero.on_blow = _on_blow
	foe.on_blow = _on_blow
	hero.on_shoot = _shoot
	foe.on_shoot = _shoot
	Wfx3D.wear(hero, Wfx3D.mine())
	SwordTrail3D.setup(hero)
	SwordTrail3D.setup(foe)
	# after the trails: they read the blade's own picture for their colour
	WeaponLook3D.wear(hero.holder, WeaponLook3D.mine())
	WeaponLook3D.wear(foe.holder, foe_look)
	Polish3D.rim(hero.holder, hero.holder.get_meta("trail_color", Color(1.0, 0.82, 0.55)))
	if ghosts == 0:
		Polish3D.rim(foe.holder, foe.holder.get_meta("trail_color", Color(1.0, 0.82, 0.55)))
	hero.on_swing = _on_swing
	foe.on_swing = _on_swing
	hero.on_skill = _on_skill
	hero.on_dodge = _on_dodge
	foe.on_dodge = _on_dodge
	foe.on_skill = _on_skill
	if team_n > 1 and not net and not boss:
		_team_start()
		if tnet:
			_tnet_begin()
	if moves.is_empty() and not linked:
		moves = TEST_MOVES.get(hero.style, TEST_MOVES["melee"]).duplicate(true)
	if Disc3D.two(hero):
		moves = []      # his skill button is his own: the disc that stays in the enemy
	# the fight opens with the horn, then the commander's own entry line (his recordings)
	voice_who = _voice_who()
	_ambience()
	if not _intro_ok():
		_open_sounds()
	if net:
		_net_begin()

## The horn, the blades drawn and the commander's entry line: when the fight opens.
func _open_sounds() -> void:
	_later(0.4, func(): Sfx.play("horn"))
	for f: Fighter3D in [hero, foe]:   # both draw, a moment apart
		if f.style != "bow" and not f.blunt() and not (boss and f == foe):
			_later(0.75 if f == hero else 1.0, func(): Sfx.play("draw"))
	_later(1.3, func(): voice_said = VoiceLines.say(voice_who, "entry", true))

## Who the ghosts of a stage are: the grey soldier of Yahya's design (the stage's own
## opponent only lends him his strength).
func _ghost_id() -> String:
	# the temple on the Nile ends on its own boss, the Warden of the Eclipse
	if ghosts_left == 0 and ghost_boss != "" and arena_id.begins_with("egypt") and Char3D.BUILTIN.has(Ghost3D.WARDEN_ID):
		return Ghost3D.WARDEN_ID
	# the oasis ends on the Keeper of the Well, the rider on his ghost horse
	if ghosts_left == 0 and ghost_boss != "" and arena_id.begins_with("oasis") and Char3D.BUILTIN.has(Ghost3D.BOSS_ID):
		return Ghost3D.BOSS_ID
	return Ghost3D.SOLDIER_ID if Char3D.BUILTIN.has(Ghost3D.SOLDIER_ID) else foe_id

## What a ghost fighter is in the fight: the look, his share of the stage's strength,
## and the boss's size and name on the last one of a boss stage.
func _ghost_dress(f: Fighter3D) -> void:
	var last := ghosts_left == 0 and ghost_boss != ""
	if f.id == Ghost3D.BOSS_ID:
		Ghost3D.mount(f.holder, f)
		if f.holder.has_meta("horse"):
			f.holder.get_meta("horse").stomped.connect(_keeper_stomp.bind(f))
	elif f.id == Ghost3D.WARDEN_ID:
		Ghost3D.dress_grey(f.holder, 1.5, f)
	elif f.id == Ghost3D.SOLDIER_ID:
		Ghost3D.dress_grey(f.holder, GHOST_BOSS_SIZE if last else 1.0, f)
	else:
		Ghost3D.dress(f.holder, GHOST_BOSS_SIZE if last else 1.0)
	# the stage's opponent, shared out: together they are a little more than he was
	var share := (1.25 / float(ghosts)) if not last else (1.9 / float(ghosts))
	f.max_hp = maxf(20.0, Fighter3D.MAX_HP * foe_hp_k * share)
	f.hp = f.max_hp
	f.power = foe_pow * (1.15 if last else 0.9)
	f.label = ghost_boss if last else "Bannerless Ghost  %d/%d" % [ghosts - ghosts_left, ghosts]

## Dev (-- --battle3d arena=oasis_dark ghosts=3 ghostboss ghosttest): the player's fighter
## stands, and every few seconds the ghost in front of him is felled, to film the stage.
func demo_ghosts() -> void:
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	if "bossview" in OS.get_cmdline_user_args():
		_demo_ghost_cam()
	for i in ghosts:
		await get_tree().create_timer(4.2 if i < ghosts - 1 else 10.0).timeout
		var g := foe
		g.hp = 1.0
		g.guard = false
		g.take(60.0, hero)
		if g.alive():
			g.hp = 0.0
		await get_tree().create_timer(1.6).timeout

## Dev (-- --battle3d foe=keeper_well arena=oasis_dark ghosts=1 ghostboss horsetest): the
## Keeper's horse shows every way it moves, one after another, facing the player's fighter:
## forwards, to its right, to its left, backwards, then up on its hind legs.
func demo_horse() -> void:
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	hud.visible = false
	ai_cd = 999.0
	await get_tree().create_timer(3.2).timeout
	ai_off = true
	hero.holder.position = Vector3(0, 0, 13.0)
	foe.holder.position = Vector3(0, 0, -2.5)
	var steps := [[Vector3(0, 0, 1), 2.0, "FORWARD"], [Vector3(-1, 0, 0), 2.0, "TO ITS RIGHT"], [Vector3(1, 0, 0), 2.0, "TO ITS LEFT"],
		[Vector3(0, 0, -1), 2.0, "BACKWARDS"], [Vector3.ZERO, 2.6, "REARING"]]
	for st: Array in steps:
		print("B3D HORSE ", st[2], " frame ", Engine.get_frames_drawn(), " at ", foe.holder.position)
		if String(st[2]) == "REARING" and foe.holder.has_meta("horse"):
			foe.holder.get_meta("horse").rear(2.0)
		var t := 0.0
		while t < float(st[1]):
			var dt := get_process_delta_time()
			ai_cd = 999.0
			hero.holder.position = Vector3(0, 0, 13.0)
			foe.walk(st[0], dt, 2.3, true, false, Vector3(0, 0, 1))
			var at := foe.holder.position
			dev_cam = at + Vector3(5.2, 2.6, 5.4)
			dev_look = at + Vector3(0, 1.4, 0)
			t += dt
			await get_tree().process_frame

## Dev: the rider's seat: trot, turn left and right, backing, rearing, prance, shy, charge.
func demo_seat() -> void:
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	hud.visible = false
	ai_off = true
	await get_tree().create_timer(3.2).timeout
	hero.holder.position = Vector3(0, 0, 13.0)
	foe.holder.position = Vector3(0, 0, -3.0)
	var h = foe.holder.get_meta("horse")
	h.next_act = 999.0
	var steps := [["TROT", Vector3(0, 0, 1), 2.3, 2.2], ["TURN", Vector3(-1, 0, 0.3), 2.3, 2.0], ["TURN BACK", Vector3(1, 0, 0.3), 2.3, 2.0],
		["BACKING", Vector3(0, 0, -1), 2.0, 2.0], ["REARING", Vector3.ZERO, 0.0, 2.4], ["PRANCE", Vector3(0, 0, 1), 1.9, 2.4],
		["SHIES", Vector3.ZERO, 0.0, 1.3], ["GALLOP", Vector3(0, 0, 1), 9.0, 1.3]]
	for st: Array in steps:
		print("B3D SEAT ", st[0], " frame ", Engine.get_frames_drawn())
		match String(st[0]):
			"REARING": h.rear(2.0)
			"PRANCE": h.do_act("prance")
			"SHIES": h.flinch()
			"GALLOP": foe.holder.position = Vector3(0, 0, -8.0)
		var t := 0.0
		while t < float(st[3]):
			var dt := get_process_delta_time()
			hero.holder.position = Vector3(0, 0, 13.0)
			h.next_act = 999.0
			if float(st[2]) > 0.0:
				foe.walk(st[1], dt, float(st[2]), true, false, Vector3(0, 0, 1))
			var at := foe.holder.position
			dev_cam = at + Vector3(4.6, 2.2, 3.4)
			dev_look = at + Vector3(0, 1.7, 0)
			t += dt
			await get_tree().process_frame
	print("B3D SEAT END frame ", Engine.get_frames_drawn())

## Dev: the horse walks a circle and shows each of its walking habits in turn.
func demo_head() -> void:
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	hud.visible = false
	ai_off = true
	await get_tree().create_timer(3.2).timeout
	hero.holder.position = Vector3(0, 0, 13.0)
	foe.holder.position = Vector3(-3.0, 0, 0.0)
	var h = foe.holder.get_meta("horse")
	var ang := 0.0
	for n: String in h.ACTS:
		print("B3D HEAD ", n, " frame ", Engine.get_frames_drawn())
		h.next_act = 99.0
		var t := 0.0
		var done := false
		while t < 2.7:
			var dt := get_process_delta_time()
			hero.holder.position = Vector3(0, 0, 13.0)
			ang += dt * 0.5
			var dir := Vector3(sin(ang), 0, cos(ang))
			foe.walk(dir, dt, 1.9, true, false, dir)
			if t > 0.3 and not done:
				done = true
				h.do_act(n)
			var at := foe.holder.position
			dev_cam = at + dir * 4.2 + dir.cross(Vector3.UP) * 2.6 + Vector3(0, 2.1, 0)
			dev_look = at + Vector3(0, 1.6, 0)
			t += dt
			await get_tree().process_frame
	print("B3D HEAD END frame ", Engine.get_frames_drawn())

## Dev: the Keeper's charge, his horse's stomp, and its flinch, one after the other.
func demo_keeper() -> void:
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	hud.visible = false
	ai_off = true
	await get_tree().create_timer(3.4).timeout
	hero.holder.position = Vector3(0, 0, 6.0)
	foe.holder.position = Vector3(0, 0, -7.0)
	dev_cam = Vector3(10.5, 4.2, 1.5)
	dev_look = Vector3(0, 1.0, 0.5)
	charge_cd = 0.0
	ai_off = false
	print("B3D KEEPER CHARGE frame ", Engine.get_frames_drawn())
	await get_tree().process_frame
	while charge_t >= 0.0 or charge_cd <= 0.0:
		await get_tree().process_frame
	ai_off = true
	charge_cd = 999.0
	print("B3D KEEPER hero hp ", hero.hp, " of ", hero.max_hp)
	await get_tree().create_timer(0.8).timeout
	hero.holder.position = Vector3(0, 0, 3.0)
	foe.holder.position = Vector3(0, 0, 0.2)
	foe.holder.rotation.y = 0.0
	dev_cam = Vector3(6.0, 2.8, 5.5)
	dev_look = Vector3(0, 1.2, 1.5)
	await get_tree().create_timer(0.6).timeout
	print("B3D KEEPER STOMP frame ", Engine.get_frames_drawn())
	var before := hero.hp
	foe.attack("heavy")
	await get_tree().create_timer(2.6).timeout
	print("B3D KEEPER stomp+blow took ", before - hero.hp)
	print("B3D KEEPER FLINCH frame ", Engine.get_frames_drawn())
	_on_blow(hero, foe, 20.0, false, "chest")
	await get_tree().create_timer(1.5).timeout
	print("B3D KEEPER END frame ", Engine.get_frames_drawn())

## ...with "bossview": no buttons, and the camera walks round the ghost in the fight.
func _demo_ghost_cam() -> void:
	hud.visible = false
	var t := 0.0
	while true:
		var at := foe.holder.position
		var ang := 0.9 + t * 0.35
		dev_cam = at + Vector3(sin(ang) * 5.2, 2.3, cos(ang) * 5.2)
		dev_look = at + Vector3(0, 1.5, 0)
		t += get_process_delta_time()
		await get_tree().process_frame

func _keeper_stomp(at: Vector3, f: Fighter3D) -> void:
	Ghost3D.ring(self, world, at, STOMP_R)
	shake = maxf(shake, 0.25)
	if over != "" or not f.alive() or not hero.alive():
		return
	var d := hero.holder.position - at
	d.y = 0
	if d.length() <= STOMP_R and not hero.airborne():
		hero.take(STOMP_DMG, f)

func _charge_end() -> void:
	if kp_blink >= 0.0:
		kp_blink = -1.0
		ai_off = false
		if foe != null and foe.holder.has_meta("ways"):
			foe.holder.get_meta("ways").veil = 0.0
	if charge_mark != null:
		charge_mark.queue_free()
		charge_mark = null
		charge_fill = null
	if charge_t >= 0.0:
		ai_off = false
	charge_t = -1.0

func _keeper_tick(dt: float) -> void:
	if over != "" or not foe.alive() or not hero.alive() or ghost_wait > 0.0:
		_charge_end()
		return
	var ways = foe.holder.get_meta("ways", null)
	if ways != null:
		ways.look_at_node = hero.holder
	# ---- the ride through the mist: far from the player he fades where he stands and comes out at his flank
	if kp_blink >= 0.0:
		kp_blink += dt
		var half := KP_BLINK_T * 0.5
		if kp_blink - dt < half and kp_blink >= half:
			Ghost3D.shed(self, world, foe.holder.position + Vector3(0, 1.0, 0), 10, 1.4, 1.2)
			foe.holder.position = kp_blink_to
			var face := hero.holder.position - kp_blink_to
			foe.holder.rotation.y = atan2(face.x, face.z)
			Ghost3D.shed(self, world, kp_blink_to + Vector3(0, 1.0, 0), 10, 1.4, 1.2)
		if ways != null:
			ways.veil = clampf(1.0 - absf(kp_blink - half) / half, 0.0, 1.0) * 0.97
		if kp_blink >= KP_BLINK_T:
			kp_blink = -1.0
			ai_off = false
			if ways != null:
				ways.veil = 0.0
			charge_cd = maxf(charge_cd, 1.2)
		return
	if charge_t < 0.0 and not ai_off and foe.can_act():
		kp_blink_cd -= dt
		var away := hero.holder.position - foe.holder.position
		away.y = 0
		if kp_blink_cd <= 0.0 and away.length() > 5.0:
			kp_blink_cd = randf_range(9.0, 13.0)
			var side := Vector3(away.z, 0, -away.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
			kp_blink_to = hero.holder.position + side * 4.6
			kp_blink_to.y = foe.holder.position.y
			if Vector2(kp_blink_to.x, kp_blink_to.z).length() > WALK_R - 1.0:
				var fl := Vector2(kp_blink_to.x, kp_blink_to.z).normalized() * (WALK_R - 1.0)
				kp_blink_to.x = fl.x
				kp_blink_to.z = fl.y
			kp_blink = 0.0
			ai_off = true
			foe.guard = false
			Ghost3D.sound("ghost_blink", -2.0)
			return
	if charge_t < 0.0:
		charge_cd -= dt
		if charge_cd > 0.0 or not foe.can_act() or ai_off:
			return
		var to := hero.holder.position - foe.holder.position
		to.y = 0
		if to.length() < 4.0:
			charge_cd = 1.5     # too close to ride him down: later
			return
		charge_cd = CHARGE_EVERY
		charge_t = 0.0
		charge_hit = false
		charge_run = 0.0
		charge_dir = to.normalized()
		charge_len = minf(to.length() + 6.0, 20.0)
		ai_off = true
		foe.guard = false
		if foe.holder.has_meta("horse"):
			foe.holder.get_meta("horse").rear(CHARGE_WARN, false)
		say("HE CHARGES!", 1.2)
		Sfx.play("boss_warn")
		charge_mark = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(CHARGE_W, 0.02, charge_len)
		charge_mark.mesh = bm
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(Ghost3D.HIT.r, Ghost3D.HIT.g, Ghost3D.HIT.b, 0.15)
		charge_mark.material_override = mt
		world.add_child(charge_mark)
		charge_mark.position = foe.holder.position + charge_dir * charge_len * 0.5 + Vector3(0, 0.04, 0)
		charge_mark.rotation.y = atan2(charge_dir.x, charge_dir.z)
		# the lane fills from his end to the far end: when it is full, he rides
		charge_fill = Node3D.new()
		charge_mark.add_child(charge_fill)
		charge_fill.position = Vector3(0, 0.015, -charge_len * 0.5)
		var fm := BoxMesh.new()
		fm.size = Vector3(CHARGE_W * 0.86, 0.02, charge_len)
		var fi := MeshInstance3D.new()
		fi.mesh = fm
		var ft := mt.duplicate() as StandardMaterial3D
		ft.albedo_color.a = 0.5
		fi.material_override = ft
		fi.position = Vector3(0, 0, charge_len * 0.5)
		charge_fill.add_child(fi)
		charge_fill.scale = Vector3(1, 1, 0.001)
		# two dark edges, so the lane reads on any sand
		for sx: float in [-1.0, 1.0]:
			var em := BoxMesh.new()
			em.size = Vector3(0.1, 0.03, charge_len)
			var ei := MeshInstance3D.new()
			ei.mesh = em
			var et := mt.duplicate() as StandardMaterial3D
			et.albedo_color = Color(0.03, 0.03, 0.05, 0.75)
			ei.material_override = et
			ei.position = Vector3(sx * CHARGE_W * 0.5, 0.01, 0)
			charge_mark.add_child(ei)
		return
	charge_t += dt
	foe.holder.rotation.y = lerp_angle(foe.holder.rotation.y, atan2(charge_dir.x, charge_dir.z), minf(1.0, dt * 10.0))
	if charge_t < CHARGE_WARN:
		var fk := charge_t / CHARGE_WARN
		(charge_mark.material_override as StandardMaterial3D).albedo_color.a = 0.15 + 0.15 * fk
		charge_fill.scale.z = maxf(0.001, fk * fk)
		return
	# he rides: straight down the lane, whatever stands in it
	var step := CHARGE_SPEED * dt
	foe.holder.position += charge_dir * step
	charge_run += step
	# the gallop brands the lane: a line of burning hoof prints behind him
	charge_puff -= dt
	if charge_puff <= 0.0:
		charge_puff = 0.045
		charge_side = -charge_side
		var bp := foe.holder.position - charge_dir * randf_range(0.5, 1.2) + charge_dir.cross(Vector3.UP) * 0.3 * charge_side
		Ghost3D.hoofprint(self, world, Vector3(bp.x, 0.0, bp.z), atan2(charge_dir.x, charge_dir.z), 1.5)
	if foe.can_act():
		foe.play("run", 1.5)
	var d := hero.holder.position - foe.holder.position
	d.y = 0
	var along := d.dot(charge_dir)
	var side := (d - charge_dir * along).length()
	if not charge_hit and along < 1.4 and along > -1.0 and side < CHARGE_W * 0.5 + 0.3 and not hero.airborne():
		charge_hit = true
		hero.take(CHARGE_DMG, foe)
		shake = maxf(shake, 0.3)
	var p := foe.holder.position
	if charge_run >= charge_len or Vector2(p.x, p.z).length() > WALK_R:
		if Vector2(p.x, p.z).length() > WALK_R:
			var c := Vector2(p.x, p.z).normalized() * WALK_R
			foe.holder.position = Vector3(c.x, p.y, c.y)
		_charge_end()

# ---------------------------------------------------------------- the ghosts' own skills
## The grey ghosts' skills (Yahya, Jan 2 2027). The soldier: Ash Grip (hands of ash hold the player's feet
## and he is behind him with a blow; jump or leave the hoop in time) and Shadow Split (three of him come
## from three sides, one true, with the brighter eyes; the false ones fall to ash at a touch). The Warden:
## Eclipse (the place goes dark, only his eyes show, then a slam whose wave must be jumped) and the Call of
## the Stolen Banner (once, at half his health: two soldiers stand up out of the ash and fight beside him).
## Every skill has a sign the player can read, and a blow that lands on him in its wind-up breaks it.
var gs := ""               # the skill that is running
var gs_t := 0.0
var gs_cd := 5.0           # seconds until his next skill
var gs_at := Vector3.ZERO
var gs_done := false
var gs_called := false     # the Warden called his soldiers already
var gx: Array = []         # the other ghosts on the field: {"f": Fighter3D, "kind": "copy"/"soldier", "cd": float}
var gs_dim := 1.0          # the place's light in the Eclipse

func _wraith(f: Fighter3D):
	return f.holder.get_meta("wraith") if f != null and is_instance_valid(f.holder) and f.holder.has_meta("wraith") else null

func _ghost_skill_end() -> void:
	var w = _wraith(foe)
	if w != null:
		w.pose = ""
		w.dark = 0.0
	gs = ""
	gs_cd = randf_range(7.0, 11.0)
	_ghost_light(1.0, 0.6)

## The place's light in the Eclipse: the sun and the air's own light go down to a quarter and the picture
## is darkened a little on top, so his eyes (his own light) are the brightest thing left.
var gs_lights := {}
func _ghost_light(to: float, sec: float) -> void:
	var k := clampf((1.0 - to) / 0.78, 0.0, 1.0)      # 0 = as it was, 1 = full dark
	for we: WorldEnvironment in world.find_children("*", "WorldEnvironment", true, false):
		if we.environment != null:
			if not gs_lights.has(we):
				gs_lights[we] = we.environment.ambient_light_energy
			we.environment.adjustment_enabled = true
			var tw := create_tween().set_parallel(true)
			tw.tween_property(we.environment, "adjustment_brightness", lerpf(1.0, 0.5, k), sec)
			tw.tween_property(we.environment, "ambient_light_energy", float(gs_lights[we]) * lerpf(1.0, 0.2, k), sec)
	for l: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
		if not gs_lights.has(l):
			gs_lights[l] = l.light_energy
		create_tween().tween_property(l, "light_energy", float(gs_lights[l]) * lerpf(1.0, 0.15, k), sec)

## true = a skill holds him this frame (the plain fight logic is skipped).
func _ghost_skill(dt: float, to: Vector3, dist: float) -> bool:
	var w = _wraith(foe)
	var warden := foe.id == Ghost3D.WARDEN_ID
	# the others on the field live their own short lives
	_ghost_extras(dt)
	if gs == "":
		if foe.state != "free" or over != "" or ghost_wait > 0.0:
			return false
		var forced := ""
		if gs_cd < 4.0 and not gs_dev:
			for a in OS.get_cmdline_user_args():      # dev: -- --battle3d ... gskill=grip|split|eclipse|call
				if a.begins_with("gskill="):
					forced = a.get_slice("=", 1)
					gs_dev = true
		if forced != "":
			gs = forced
		elif warden and not gs_called and foe.hp < foe.max_hp * 0.5:
			gs = "call"
		else:
			gs_cd -= dt
			if gs_cd > 0.0 or dist < 2.2 or dist > 10.0:
				return false
			if warden:
				gs = "eclipse"
			else:
				gs = "grip" if (randf() < 0.5 and not hero.airborne()) or not gx.is_empty() else "split"
		gs_t = 0.0
		gs_done = false
		match gs:
			"grip":
				gs_at = hero.holder.position
				gs_at.y = 0.0
				Ghost3D.mark(self, world, gs_at, 1.15, 0.85)
				Ghost3D.sound("ghost_rise", -8.0)
				w.pose = "reach"
			"split":
				w.blink = 0.32
				w.blinked = false
				var a0 := randf() * TAU
				var spots: Array = []
				for i in 3:
					var sp := hero.holder.position + Vector3(cos(a0 + TAU * i / 3.0), 0.0, sin(a0 + TAU * i / 3.0)) * 5.2
					sp.y = 0.0
					if Vector2(sp.x, sp.z).length() > WALK_R - 0.5:
						var fl := Vector2(sp.x, sp.z).normalized() * (WALK_R - 0.5)
						sp = Vector3(fl.x, 0.0, fl.y)
					spots.append(sp)
				spots.shuffle()
				w.blink_to = spots[0]
				w.eye_base = 1.7
				for i in [1, 2]:
					_ghost_extra(spots[i], "copy")
				say("WHICH ONE IS TRUE?", 1.4)
			"eclipse":
				w.pose = "raise"
				say("ECLIPSE", 1.4)
				Ghost3D.sound("ghost_rise", -2.0)
				_ghost_light(0.22, 0.9)
			"call":
				gs_called = true
				w.pose = "plant"
				say("RISE, BANNERLESS", 1.6)
				Ghost3D.sound("ghost_rise", -2.0)
		return true
	gs_t += dt
	foe.guard = false
	# a blow that lands on him in the wind-up breaks the skill
	if foe.state == "hurt" and gs in ["grip", "eclipse"] and not gs_done:
		_ghost_skill_end()
		return false
	if not foe.alive():
		_ghost_skill_end()
		return false
	match gs:
		"grip":
			foe.walk(Vector3.ZERO, dt, 0.0)
			foe.face_to(hero.holder.position, dt, 10.0)
			if gs_t >= 0.8 and not gs_done:
				gs_done = true
				w.pose = ""
				var hd := hero.holder.position - gs_at
				hd.y = 0.0
				var caught := hd.length() < 1.2 and not hero.airborne() and hero.alive()
				Ghost3D.hands(self, world, hero.holder.position if caught else gs_at, 1.0 if caught else 0.35)
				Ghost3D.sound("ghost_ash", -5.0)
				if caught:
					hero.stun(1.0)
					say("HELD!", 0.9)
					# he is out, and behind the one he holds
					var back := -hero.forward() * 2.3
					w.blink = 0.32
					w.blinked = false
					w.blink_to = hero.holder.position + back
					w.blink_to.y = foe.holder.position.y
			if gs_done and gs_t >= 1.25:
				foe.face_to(hero.holder.position, 1.0, 60.0)
				if hero.state == "hurt":
					foe.attack("heavy")
				_ghost_skill_end()
			return true
		"split":
			# he comes on like his copies; the skill is over when they are gone, or at his first blow
			if gs_t < 0.4:
				return true
			var copies := 0
			for e: Dictionary in gx:
				if e["kind"] == "copy":
					copies += 1
			if copies == 0 or gs_t > 6.0 or foe.state == "attack":
				w.eye_base = 1.0
				_ghost_skill_end()
			return false
		"eclipse":
			if gs_t < 1.3:
				foe.walk(Vector3.ZERO, dt, 0.0)
				w.dark = minf(1.0, gs_t / 0.8)
				return true
			if not gs_done:
				gs_done = true
				# out of the dark he is beside the player, and the blade comes down on the ground
				w.pose = ""
				var off := (foe.holder.position - hero.holder.position)
				off.y = 0.0
				off = off.normalized() * 3.0 if off.length() > 0.1 else Vector3(0, 0, -3)
				w.blink = 0.32
				w.blinked = false
				w.blink_to = hero.holder.position + off
				w.blink_to.y = foe.holder.position.y
				gs_at = hero.holder.position + off
				gs_at.y = 0.0
				Ghost3D.mark(self, world, gs_at, 1.0, 0.7)
			if gs_t >= 2.0 and gs_t - dt < 2.0:
				foe.face_to(hero.holder.position, 1.0, 60.0)
				foe.attack("heavy")
			if gs_t >= 2.45 and gs_t - dt < 2.45:
				Ghost3D.ring(self, world, gs_at, 8.0)
				Ghost3D.shed(self, world, gs_at, 16, 3.0, 1.4)
				Ghost3D.sound("ghost_ash", 0.0)
				shake = maxf(shake, 0.3)
				_ghost_light(1.0, 1.2)
			# the wave runs out: it takes the player when it reaches him, unless he is in the air
			if gs_t >= 2.45 and gs_t < 3.05:
				var reach := 8.0 * (gs_t - 2.45) / 0.55
				var hd2 := hero.holder.position - gs_at
				hd2.y = 0.0
				if not gs_hit and hd2.length() <= reach and hd2.length() > reach - 8.0 * dt / 0.55 - 0.6 and hero.alive():
					gs_hit = true
					if not hero.airborne():
						hero.take(ECLIPSE_DMG, foe)
					else:
						say("OVER THE WAVE!", 0.9)
			w.dark = maxf(0.0, w.dark - dt * 1.2) if gs_t > 2.45 else 1.0
			if gs_t >= 3.2:
				gs_hit = false
				_ghost_skill_end()
			return gs_t < 2.0 or foe.state == "attack"
		"call":
			foe.walk(Vector3.ZERO, dt, 0.0)
			if gs_t >= 0.9 and not gs_done:
				gs_done = true
				for sgn: float in [-1.0, 1.0]:
					var side: Vector3 = foe.forward().cross(Vector3.UP) * sgn * 3.0 + foe.forward() * 1.2
					var sp2: Vector3 = foe.holder.position + side
					sp2.y = 0.0
					if Vector2(sp2.x, sp2.z).length() > WALK_R - 0.5:
						var fl2 := Vector2(sp2.x, sp2.z).normalized() * (WALK_R - 0.5)
						sp2 = Vector3(fl2.x, 0.0, fl2.y)
					_ghost_extra(sp2, "soldier")
			if gs_t >= 1.9:
				_ghost_skill_end()
			return true
	return false

const ECLIPSE_DMG := 16.0
var gs_dev := false
var gs_hit := false

## Another ghost stands up at `at`: a false copy of the soldier, or one of the Warden's soldiers.
func _ghost_extra(at: Vector3, kind: String) -> void:
	var to := hero.holder.position - at
	var f := Fighter3D.new(Ghost3D.SOLDIER_ID, world, at, atan2(to.x, to.z))
	var keep := Ghost3D.ash
	Ghost3D.dress_grey(f.holder, 1.0, f)
	Ghost3D.ash = keep
	f.foe = hero
	f.label = ""
	f.max_hp = 1.0
	f.hp = 1.0
	if kind == "soldier":
		f.power = foe.power * 0.55
		f.on_blow = _on_blow
		f.on_swing = _on_swing
		Ghost3D.rise(self, world, f.holder, at)
	else:
		f.power = 0.0
		var w = _wraith(f)
		if w != null:
			w.eye_base = 0.45
		Ghost3D.shed(self, world, at, 6, 0.9)
	gx.append({"f": f, "kind": kind, "cd": Ghost3D.RISE_T + randf_range(0.3, 0.9) if kind == "soldier" else 0.3, "t": 0.0})

func _ghost_extra_end(e: Dictionary) -> void:
	var f: Fighter3D = e["f"]
	gx.erase(e)
	if not is_instance_valid(f.holder):
		return
	f.hp = 0.0
	f.state = "dead"
	Ghost3D.sink(self, world, f.holder)
	var h := f.holder
	_later(1.0, func():
		if is_instance_valid(h):
			h.queue_free())

func _ghost_extras_clear() -> void:
	for e: Dictionary in gx.duplicate():
		_ghost_extra_end(e)

## The player's blade cuts the air: any other ghost it reaches comes apart.
func _ghost_extras_cut(fwd: Vector3) -> void:
	for e: Dictionary in gx.duplicate():
		var d: Vector3 = e["f"].holder.position - hero.holder.position
		d.y = 0.0
		if d.length() < Fighter3D.REACH + 0.5 and (d.length() < 1.0 or d.normalized().dot(fwd) > 0.25):
			_ghost_extra_end(e)

func _ghost_extras(dt: float) -> void:
	if gx.is_empty():
		return
	if not foe.alive() or not hero.alive() or over != "":
		_ghost_extras_clear()
		return
	for e: Dictionary in gx.duplicate():
		var f: Fighter3D = e["f"]
		f.tick(dt)
		e["t"] = float(e["t"]) + dt
		e["cd"] = float(e["cd"]) - dt
		var to := hero.holder.position - f.holder.position
		to.y = 0.0
		var dist := to.length()
		if e["kind"] == "copy":
			# a false one: it comes on, lifts its blade, and is ash the moment it would touch
			if float(e["cd"]) > 0.0:
				continue
			if dist > 2.1 and f.state == "free":
				f.walk(to.normalized(), dt, FOE_SPEED, false)
			elif f.state == "free" and not e.has("struck"):
				e["struck"] = float(e["t"])
				f.face_to(hero.holder.position, 1.0, 60.0)
				f.attack("strike")
			if (e.has("struck") and float(e["t"]) - float(e["struck"]) > 0.3) or float(e["t"]) > 7.0:
				_ghost_extra_end(e)
			continue
		if float(e["t"]) < Ghost3D.RISE_T or not f.can_act():
			continue
		f.face_to(hero.holder.position, dt)
		if dist > Fighter3D.stand(hero, f) + 0.2:
			f.walk(to.normalized(), dt, FOE_SPEED * 0.9, false)
		elif float(e["cd"]) <= 0.0:
			e["cd"] = randf_range(1.6, 2.8)
			f.attack("strike")
		else:
			f.walk(Vector3.ZERO, dt, 0.0)

## The next ghost comes up out of the mist, away from the player and inside the ring.
func _ghost_next() -> void:
	_ghost_extras_clear()
	gs = ""
	gs_cd = 5.0
	gs_called = false
	ghosts_left -= 1
	var hp0 := hero.holder.position
	var dir := Vector3(-hp0.x, 0.0, -hp0.z)
	dir = dir.normalized() if dir.length() > 1.0 else Vector3(0, 0, -1)
	var best := hp0 + dir.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * 7.0
	best.y = 0.0
	if best.length() > WALK_R - 3.0:
		best = best.normalized() * (WALK_R - 3.0)
	var to := hp0 - best
	var boss_now := ghosts_left == 0 and ghost_boss != "" and arena_id.begins_with("oasis") and Char3D.BUILTIN.has(Ghost3D.BOSS_ID)
	var g := Fighter3D.new(Ghost3D.BOSS_ID if boss_now else _ghost_id(), world, best, atan2(to.x, to.z))
	foe = g
	_ghost_dress(g)
	g.foe = hero
	hero.foe = g
	g.on_blow = _on_blow
	g.on_shoot = _shoot
	g.on_swing = _on_swing
	g.on_dodge = _on_dodge
	g.on_skill = _on_skill
	SwordTrail3D.setup(g)
	Ghost3D.rise(self, world, g.holder, best)
	ai_cd = Ghost3D.RISE_T + 0.5
	ai_guard = 0.0
	Sfx.play("draw")
	say("%s RISES" % ghost_boss.to_upper() if ghosts_left == 0 and ghost_boss != "" else "ANOTHER RISES", 1.6)

## The arena itself is heard under the fight: the crowd's murmur, dry wind, torches, flags.
var amb: AudioStreamPlayer
const AMB_DB := -17.0

## The crowd's voice: only where a crowd watches.
func _cheer(sound: String) -> void:
	if not castle or crowd_mat != null:
		Sfx.play(sound)

## The place's own air: the temple on the Nile has its own, dark and freed.
func _place_amb(dark: bool) -> String:
	var n := ("egypt" if arena_id.begins_with("egypt") else "oasis") + ("_dark_amb" if dark else "_lit_amb")
	return n if ResourceLoader.exists("res://assets/sfx/%s.ogg" % n) else ("oasis_dark_amb" if dark else "oasis_lit_amb")

func _ambience() -> void:
	if amb != null:
		return
	var st = load("res://assets/sfx/%s.ogg" % ("castle_amb" if castle else "arena_amb" if arena_id == "sand" else _place_amb(arena_id.ends_with("_dark"))))
	if not st is AudioStreamOggVorbis:
		return
	st.loop = true
	amb = AudioStreamPlayer.new()
	amb.stream = st
	amb.volume_db = -50.0
	add_child(amb)
	amb.play(randf() * st.get_length())
	amb.stream_paused = not Data.sound_on
	create_tween().tween_property(amb, "volume_db", AMB_DB, 1.5)

## The place changes under the fight: its sound fades over to another.
func _amb_swap(file: String, t: float) -> void:
	var st = load("res://assets/sfx/%s.ogg" % file)
	if amb == null or not st is AudioStreamOggVorbis:
		return
	st.loop = true
	var old := amb
	var tw := create_tween()
	tw.tween_property(old, "volume_db", -50.0, t)
	tw.tween_callback(old.queue_free)
	amb = AudioStreamPlayer.new()
	amb.stream = st
	amb.volume_db = -50.0
	add_child(amb)
	amb.play()
	amb.stream_paused = not Data.sound_on
	create_tween().tween_property(amb, "volume_db", AMB_DB, t)

## Whose recorded lines the player's fighter says: the account's commander in a map
## duel, otherwise the character with this model's name.
func _voice_who() -> String:
	if linked:
		return VoiceLines.who()
	for w in VoiceLines.edits():
		if String(w).contains(hero.id):
			return String(w)
	return ""

func restart() -> void:
	fx_was = {}
	fx_fall = {}
	hero.reset(HERO_AT, PI)
	foe.reset(FOE_AT, 0.0)
	if team_on():
		for f in mates + rivals:
			if f.has_meta("at"):
				f.reset(f.get_meta("at"), float(f.get_meta("face")))
			f.foe = null
		foe.foe = hero
		team_clock = TEAM_T
	_clear_arrows()
	over = ""
	over_t = 0.0
	ticks.clear()
	fin_sent = false
	pot_cd = 0.0
	ai_cd = 1.2
	ai_guard = 0.0
	yaw_t = 0.0
	yaw = wrapf(yaw, -PI, PI)
	look_idle = 9.0
	skill_hunt = false
	run = false
	run_lock = false
	hud.queue_redraw()

## The blade cuts the air: the slash arc lies in the plane of the sweep, in
## front of the attacker, hit or miss.
func _on_swing(who: Fighter3D, move: String) -> void:
	swings += 1
	var fwd := who.forward()
	if who == hero and not gx.is_empty():
		_ghost_extras_cut(fwd)
	if move.begins_with("skill"):
		# the plain class move draws no picture of its own any more
		return
	var big := not move.begins_with("strike")
	WeaponLook3D.flare(who.holder, 0.75 if big else 0.4)
	if big and who.style != "bow":
		# a heavy swing drives a gust ahead of the blade
		Bits3D.gale(world, who.chest() + fwd * 0.5, fwd, who.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35)), 0.8, 1.3, who.holder.get_meta("fx_pal", []))
	# a blade with a live trail of its own needs no painted arc in front of him
	if who.holder.has_meta("trails"):
		return
	Fx3D.play(world, "heavy_slash" if big else "slash", who.chest() + fwd * (1.0 if big else 0.9), fwd, "blade", deg_to_rad(-58.0 if big else 32.0))

## Things that go with the fight but not with one blow: dust under running
## feet, the sign that a skill is ready, the dust of a fall.
## The blow that ends it: the screen flashes and time drags for a moment.
## The blow that wins, kept as a short run of small pictures of the 3D view (no HUD in
## it): the Arena victory page plays them slowly as its background and rests on the
## last. Only the winner's side keeps them; a loss keeps none.
var reel: Array = []
var reel_left := 0
var reel_n := 0
func _reel_begin() -> void:
	reel.clear()
	reel_left = 9 if Bits3D.lite else 16
	reel_n = 0

func _reel_tick() -> void:
	if reel_left <= 0:
		return
	reel_n += 1
	if reel_n % 2 == 1:
		return            # every second frame is enough for a slow replay
	var im := vp.get_texture().get_image()
	if im == null or im.is_empty():
		reel_left = 0
		return
	var w := 512 if Bits3D.lite else 640
	im.resize(w, maxi(1, int(round(w * im.get_height() / float(im.get_width())))), Image.INTERPOLATE_BILINEAR)
	reel.append(ImageTexture.create_from_image(im))
	reel_left -= 1

func _last_blow() -> void:
	flash = 1.0
	if net:
		return   # two phones must keep the same clock
	slow_t = 0.55
	Engine.time_scale = 0.28

func _fx_tick(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.01)
	_blade_tick()
	_scythe_tick(dt)
	_lite_tick(real)
	flash = maxf(0.0, flash - real * 2.2)
	if slow_t > 0.0:
		slow_t -= real
		if slow_t <= 0.0:
			Engine.time_scale = 1.0
	for f in push.keys():
		var pd: Dictionary = push[f]
		pd["t"] = float(pd["t"]) - dt
		var np: Vector3 = f.holder.position + pd["v"] * dt
		var flat := Vector2(np.x, np.z).limit_length(WALK_R)
		f.holder.position = Vector3(flat.x, f.holder.position.y, flat.y)
		if castle:
			broke += Castle3D.smash_near(world, f.holder.position, (pd["v"] as Vector3).normalized())
		if randf() < dt * 30.0 and sea_at(f.holder.global_position) == null:
			Bits3D.dirt(world, f.holder.global_position, 3, 0.45)
		if float(pd["t"]) <= 0.0:
			push.erase(f)
	# the clouds drift round, and the crowd settles after each cheer (it stays
	# on its feet once the duel is over)
	if sky_ring != null:
		sky_ring.rotation.y += dt * 0.006
	# (in the castle they fall still when the player's commander has fallen)
	crowd_cheer = maxf(1.0 if over != "" and not (castle and over == "lose") else 0.0, crowd_cheer - dt * (2.5 if castle and over == "lose" else 0.55))
	if crowd_mat != null:
		crowd_mat.set_shader_parameter("cheer", crowd_cheer)
	if over == "":
		bits_over = false
	if amb != null and amb.stream_paused == Data.sound_on:
		amb.stream_paused = not Data.sound_on
	for f in [hero, foe]:
		var key := "hero" if f == hero else "foe"
		var was: Dictionary = fx_was.get(key, {"en": 0.0, "alive": true, "step": 0.0, "at": f.holder.position})
		if f.energy >= Fighter3D.SKILL_COST and float(was["en"]) < Fighter3D.SKILL_COST and f.alive():
			Bits3D.rise(world, f.holder.global_position, f.holder.get_meta("trail_color", Color(0.45, 0.75, 1.0)))
			if f == hero:
				Sfx.play("power")
		# the shield goes up; and the weapon takes light when his ultimate is near
		if f.guard and not was.get("guard", false):
			Sfx.play("guard_up")
		var near: bool = f.alive() and f.rage >= Fighter3D.MAX_RAGE * Fighter3D.GLOW_FROM
		if near and not was.get("near", true) and has_ult(f.id):
			Sfx.play("glow")
		if was["alive"] and not f.alive():
			fx_fall[key] = 0.0
		# the dust rises where the body lands and when it lands: the death move carries
		# him away from his feet, so the chest is watched until it is down on the sand
		if fx_fall.has(key):
			fx_fall[key] = float(fx_fall[key]) + dt
			var body := _body_at(f)
			if body.y < 0.42 or float(fx_fall[key]) > 3.0:
				fx_fall.erase(key)
				var pool := sea_at(body)
				if pool != null:
					pool.plunge(body, 1.2)
				else:
					Fx3D.play(world, "death_dust", Vector3(body.x, 0.02, body.z), f.forward())
					Bits3D.dirt(world, Vector3(body.x, 0.0, body.z), 12, 0.9)
				Sfx.play("fall")
				if f.style != "bow" and not (boss and f == foe):
					_later(0.16, func(): Sfx.play("clatter"))
		var sea := sea_at(f.holder.global_position)
		var sp: float = f.holder.position.distance_to(was["at"]) / maxf(dt, 0.001)
		var st := float(was["step"]) + dt
		# the giant's walk is heard: one heavy step every half second while he moves
		if boss and f == foe and sp > SPEED * 0.4 and sp <= SPEED * 1.4 and f.can_act() and st > 0.55:
			st = 0.0
			Sfx.play("jump_land")
		if sp > SPEED * 1.4 and f.can_act() and st > 0.26 and sea == null:     # in water the sea makes the steps
			st = 0.0
			Fx3D.play(world, "step_dust", f.holder.global_position - f.forward() * 0.35, f.forward())
			Sfx.play("boss_step" if boss and f == foe else "step")
			# each step leaves its print, left then right
			feet_side[key] = -float(feet_side.get(key, 1.0))
			var fw: Vector3 = f.forward()
			Bits3D.footprint(world, f.holder.global_position + fw.cross(Vector3.UP) * 0.17 * float(feet_side[key]), fw)
		# a walk leaves prints too, fainter and further apart in time, with no dust
		elif sp > SPEED * 0.35 and f.can_act() and not f.airborne() and st > 0.36 and not Polish3D.off():
			st = 0.0
			feet_side[key] = -float(feet_side.get(key, 1.0))
			var fw2: Vector3 = f.forward()
			Bits3D.footprint(world, f.holder.global_position + fw2.cross(Vector3.UP) * 0.17 * float(feet_side[key]), fw2, 0.85)
		# a jump: dust kicked up where he leaves the sand, a wider cloud where he lands
		var up: bool = f.airborne()
		if sea != null and up != bool(was.get("air", false)):
			if f.alive():
				sea.plunge(f.holder.global_position, 0.6 if up else 1.0)
		elif up and not was.get("air", false):
			Fx3D.play(world, "step_dust", f.holder.global_position, f.forward(), "", 0.0, 1.5)
		elif not up and was.get("air", false) and f.alive():
			Fx3D.play(world, "land_dust", f.holder.global_position, f.forward())
			# both feet stamp their print where he comes down
			if not Polish3D.off():
				var fw3: Vector3 = f.forward()
				for sd in [-1.0, 1.0]:
					Bits3D.footprint(world, f.holder.global_position + fw3.cross(Vector3.UP) * 0.2 * sd, fw3, 1.25)
			Bits3D.dirt(world, f.holder.global_position, 8, 0.7)
			Fx3D.play(world, "shock_ring", f.holder.global_position + Vector3(0, 0.05, 0), f.forward(), "", 0.0, 0.6)
			Sfx.play("drop")
		if over != "" and not bits_over:
			# the end: stars rise round the winner, smoke drifts off the loser
			var won: bool = (over == "win") == (f == hero)
			if won:
				Bits3D.victory(world, f.holder.global_position, f.holder.get_meta("trail_color", Color(1.0, 0.82, 0.35)))
			else:
				var b := _body_at(f)
				Bits3D.defeat(world, Vector3(b.x, 0.0, b.z))
		fx_was[key] = {"en": f.energy, "alive": f.alive(), "step": st, "at": f.holder.position, "air": up,
			"guard": f.guard, "near": near}
	if over != "":
		if not bits_over:
			_cheer("crowd")
		bits_over = true

## Where his chest is now (bones), or a point above his feet without a skeleton.
func _body_at(f: Fighter3D) -> Vector3:
	var sk: Skeleton3D = f.holder.get_meta("skel", null)
	if sk != null:
		for i in sk.get_bone_count():
			var bn := sk.get_bone_name(i)
			if bn.ends_with("Spine2") or bn.ends_with("Spine1"):
				return sk.global_transform * sk.get_bone_global_pose(i).origin
	return f.holder.global_position + Vector3(0, 1.0, 0)

## Where a blow shows on the victim: on his body, on the side the blow came from.
func _blow_at(from: Fighter3D, victim: Fighter3D, zone: String, out: float) -> Vector3:
	var h := float(victim.holder.get_meta("def", {}).get("height", 2.2))
	var up: float = {"head": 0.9, "legs": 0.28}.get(zone, 0.62)
	return victim.holder.global_position + Vector3(0, h * up, 0) + _blow_dir(from, victim) * out

## Where the blade meets the body: on the victim's side facing the attacker, at the height
## of the middle of the attacker's weapon at this moment (the zone's height without one).
func _blade_at(from: Fighter3D, victim: Fighter3D, zone: String) -> Vector3:
	var at := _blow_at(from, victim, zone, 0.42)
	var pivot := Char3D.striker(from.holder, from.move_now)
	if pivot != null:
		for mi in pivot.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh != null:
				var mid: Vector3 = mi.global_transform * mi.get_aabb().get_center()
				var h := float(victim.holder.get_meta("def", {}).get("height", 2.2))
				var base := victim.holder.global_position.y
				at.y = clampf(mid.y, base + 0.25, base + h * 0.95)
				break
	return at

## The face of the shield that stopped a blow: [a point just in front of it, the way it
## looks]. Its height on the shield follows the weapon. Without a shield: in front of the
## guard, facing the blow.
func _shield_face(from: Fighter3D, victim: Fighter3D) -> Array:
	var dir := _blow_dir(from, victim)
	if not victim.holder.has_meta("attach_shield") or bool(victim.holder.get_meta("def", {}).get("two_swords", false)):
		return [_blade_at(from, victim, "") + dir * 0.35, dir]
	var pivot: Node3D = victim.holder.get_meta("attach_shield")
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var box: AABB = mi.get_aabb()
		var half := [mi.global_basis.x * box.size.x * 0.5, mi.global_basis.y * box.size.y * 0.5, mi.global_basis.z * box.size.z * 0.5]
		# a shield is thin one way: that way is where its face looks
		half.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
		var thin: Vector3 = half[0]
		if thin.dot(dir) < 0.0:
			thin = -thin
		var out := thin.normalized()
		var mid: Vector3 = mi.global_transform * box.get_center()
		if out.dot(dir) < 0.35:
			# seen edge on: the burst faces the blow, beyond the shield's rim
			var far := 0.0
			for h in half:
				far += absf((h as Vector3).dot(dir))
			return [mid + dir * (far + 0.05), dir]
		var r := (half[1] as Vector3).length()
		var lift := Vector3.UP - out * out.y
		var up := clampf(_blade_at(from, victim, "").y - mid.y, -r * 0.4, r * 0.4)
		return [mid + thin + out * 0.07 + lift * up, out]
	return [_blade_at(from, victim, "") + dir * 0.35, dir]

## The weapon in his hand, for the shape of the hit: char.json "weapon" ("sword", "spear",
## "heavy" for an axe or a mace), or read off the name of his weapon's model file.
func _weapon_kind(f: Fighter3D) -> String:
	var d: Dictionary = f.holder.get_meta("def", {})
	var w := String(d.get("weapon", ""))
	if w == "":
		var at = d.get("attach", {})
		w = String(((at as Dictionary).get("weapon", {}) as Dictionary).get("file", "")).to_lower() if at is Dictionary and (at as Dictionary).get("weapon") is Dictionary else ""
	for k in ["spear", "lance", "pike", "halberd"]:
		if w.contains(k):
			return "spear"
	for k in ["heavy", "axe", "mace", "hammer", "club"]:
		if w.contains(k):
			return "heavy"
	return "sword"

## Is this part of him under armour? char.json "armor" lists the parts ("head", "body",
## "legs"); without it the body is armoured and the head and legs are not.
func _armoured(f: Fighter3D, zone: String) -> bool:
	var a = (f.holder.get_meta("def", {}) as Dictionary).get("armor", ["body"])
	return a is Array and (a as Array).has(zone if zone != "" else "body")

## Weak phones: when the fight runs under LITE_FPS for LITE_SECS in a row and the player
## never chose for himself, the light effects switch on (Settings > Light effects).
const LITE_FPS := 38.0
const LITE_SECS := 4.0
var lite_t := 0.0

func _lite_tick(real: float) -> void:
	if Data.fx_lite != -1 or Data.fx_auto or OS.has_feature("movie") or Engine.time_scale < 0.9:
		return
	lite_t = lite_t + real if Engine.get_frames_per_second() < LITE_FPS else 0.0
	if lite_t >= LITE_SECS:
		Data.fx_auto = true
		Data.save_game()
		Bits3D.lite = true

const HIT_STOP := 0.07     # real seconds the fight freezes on a heavy sword blow
var blade_trk := {}        # Fighter3D -> [where the middle of his weapon was last frame, now]

func _blade_mid(f: Fighter3D) -> Variant:
	var pivot := Char3D.striker(f.holder, f.move_now)
	if pivot == null:
		return null
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			return mi.global_transform * mi.get_aabb().get_center()
	return null

## Called every frame: remembers where each blade was, so a blow knows which way it came.
func _blade_tick() -> void:
	var all: Array = [hero, foe]
	all.append_array(bot.keys())
	for f in all:
		if f == null or not is_instance_valid(f.holder):
			continue
		var m = _blade_mid(f)
		if m == null:
			continue
		# the first sighting has to be kept too: without it there is never a "last
		# frame" to compare with, nothing is ever stored and every blow reads as "down"
		if not blade_trk.has(f):
			blade_trk[f] = [m, m]
			continue
		var was: Array = blade_trk[f]
		if (m as Vector3).distance_to(was[1]) > 0.004:
			blade_trk[f] = [was[1], m]

## The weight of a scythe: its point ploughs the sand and throws sparks where a swing comes
## low, and the one who hangs on the hook leaves a trail of dust.
const SCRAPE_Y := 0.35
var scrape_t := {}          # Fighter3D -> seconds until its next puff
var scrape_at := {}         # Fighter3D -> where that lowest point was last frame
var scrape_n := {}          # Fighter3D -> the blow (atk_n) that already bit the sand

func _scythe_tick(dt: float) -> void:
	var all: Array = [hero, foe]
	all.append_array(bot.keys())
	for f in all:
		if f == null or not is_instance_valid(f.holder) or f.state != "attack":
			continue
		if String((f.holder.get_meta("def", {}) as Dictionary).get("weapon", "")) != "scythe":
			continue
		scrape_t[f] = float(scrape_t.get(f, 0.0)) - dt
		if f.dragging():
			if scrape_t[f] > 0.0:
				continue
			scrape_t[f] = 0.035
			Bits3D.dirt(world, f.hooked.holder.global_position + f.forward() * 0.2, 9, 0.9)
			continue
		var low = _blade_low(f)
		if low == null:
			continue
		var way: Vector3 = low - scrape_at.get(f, low)
		scrape_at[f] = low
		if low.y > SCRAPE_Y or way.length() < 0.012 or scrape_t[f] > 0.0:
			continue
		scrape_t[f] = 0.05
		var at := Vector3(low.x, 0.05, low.z)
		var spray := (way.normalized() * Vector3(1, 0, 1) + Vector3.UP).normalized()
		if scrape_n.get(f, -1) != f.atk_n:
			# the first touch: the point bites into the sand
			scrape_n[f] = f.atk_n
			Bits3D.dirt(world, at, 22, 1.5)
			Bits3D.sparks(world, at + Vector3(0, 0.08, 0), spray, Color(1.0, 0.75, 0.35), 16, 5.5)
			shake = maxf(shake, 0.1)
			if dev_cam != Vector3.ZERO:
				print("SCRAPE ", f.move_now, " ", at)
		else:
			Bits3D.dirt(world, at, 6, 0.8)
			Bits3D.sparks(world, at + Vector3(0, 0.05, 0), spray, Color(1.0, 0.75, 0.35), 5, 4.0)

## The lowest point of his weapon in the world (of its outermost points, found once).
func _blade_low(f: Fighter3D) -> Variant:
	var pivot := Char3D.striker(f.holder, f.move_now)
	if pivot == null:
		return null
	if not pivot.has_meta("ends"):
		var ends := []
		for mi in pivot.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			var pts: PackedVector3Array = mi.mesh.get_faces()
			for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
				var top := Vector3.ZERO
				var far := -INF
				for v in pts:
					if v.dot(way) > far:
						far = v.dot(way)
						top = v
				if far > -INF:
					ends.append([mi, top])
		pivot.set_meta("ends", ends)
	var best = null
	for e in pivot.get_meta("ends"):
		var c: Vector3 = (e[0] as Node3D).global_transform * (e[1] as Vector3)
		if best == null or c.y < best.y:
			best = c
	return best

## The way the attacker's blade is moving right now (downward when nothing is known).
func _blade_way(f: Fighter3D) -> Vector3:
	if blade_trk.has(f):
		var d: Vector3 = blade_trk[f][1] - blade_trk[f][0]
		if d.length() > 0.004:
			return d.normalized()
	return Vector3.DOWN

func _blow_dir(from: Fighter3D, victim: Fighter3D) -> Vector3:
	var to := from.holder.global_position - victim.holder.global_position
	to.y = 0
	return to.normalized() if to.length() > 0.01 else Vector3.BACK

func _on_blow(from: Fighter3D, victim: Fighter3D, dmg: float, blocked: bool, zone: String) -> void:
	hits += 1
	if victim.holder.has_meta("horse") and not blocked and dmg >= 16.0 and charge_t < 0.0:
		# a hard blow on the rider: his horse shies and gives a step of ground
		victim.holder.get_meta("horse").flinch()
		var bk := -victim.forward() * 0.6
		create_tween().tween_property(victim.holder, "position", victim.holder.position + Vector3(bk.x, 0, bk.z), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var sd: Dictionary = stats["p" if from == hero else "e"]
	sd["dmg"] = int(sd["dmg"]) + int(round(dmg))
	sd["hits"] = int(sd["hits"]) + 1
	if zone == "head":
		sd["crits"] = int(sd["crits"]) + 1
		if from == hero:
			Meta.track("crit")
	var dir := _blow_dir(from, victim)
	var feet := victim.holder.global_position
	if blocked:
		if from.style != "bow" and not from.blunt() and randf() < 0.5:
			Sfx.play("shield")
	elif victim.hp > 0.0:
		if zone == "head" or dmg >= 20.0 or not Sfx.own(from.id, "hit"):
			Sfx.play("crit" if zone == "head" else (("hit_sword" if Disc3D.throws(from) else "hit_arrow") if from.style == "bow" else (("hit_mace_heavy" if dmg >= 20.0 else "hit_mace") if from.blunt() else ("hit_axe_heavy" if dmg >= 20.0 else "hit_axe") if from.axe() else ("hit_heavy" if dmg >= 20.0 else "hit_sword"))))
		if boss and victim == foe:
			if dmg >= 14.0 or randf() < 0.25:
				Sfx.play("boss_hurt")
		elif randf() < 0.35 and not Sfx.own(victim.id, "hurt"):
			Sfx.play("grunt")
	if victim.broke:
		# the hook tears the guard open: steel shrieks, sparks fly off the shield
		var bf := _shield_face(from, victim)
		Sfx.play("shield")
		Fx3D.play(world, "clash", bf[0] + bf[1] * 0.08, bf[1], "burst", 0.0, 0.9)
		Bits3D.sparks(world, bf[0], bf[1], Color(1.0, 0.8, 0.4), 18, 6.0)
	if blocked:
		# the ring spreads flat on the shield, facing the blow; the sparks fly every way
		# all of it stands just in front of the shield, lying along its face (Yahya, Dec 30)
		var sf := _shield_face(from, victim)
		var g_at: Vector3 = sf[0]
		var g_out: Vector3 = sf[1]
		Fx3D.play(world, "block", g_at, g_out, "plane")
		if from.style != "bow":
			Fx3D.play(world, "clash", g_at + g_out * 0.08, g_out, "burst", 0.0, 0.8)
		# steel on steel: sparks spring back off the guard
		Bits3D.sparks(world, g_at, g_out, Color(1.0, 0.8, 0.4), 14, 5.5)
		if from.style != "bow":
			Bits3D.wave(world, g_at + g_out * 0.05, g_out, Color(1.0, 0.86, 0.55), 1.2 if dmg >= 20.0 else 0.85)
			# a flat star on the guard, in the defender's own colour; an attacker with a
			# palette of his own paints it himself
			var who := from if from.holder.has_meta("fx_pal") else victim
			var g_sign := Sign3D.kind_of(who)
			if g_sign != "":
				Sign3D.play(world, g_sign, g_at, feet, g_out, _blade_way(from), who.holder.get_meta("fx_pal", []), 0.8 if dmg >= 20.0 else 0.6, true)
			else:
				Bits3D.star(world, g_at, g_out, who.holder.get_meta("trail_color", Color(1.0, 0.86, 0.55)), 0.8 if dmg >= 20.0 else 0.6, Vector3.ZERO, true, "sword", who.holder.get_meta("fx_pal", []))
	else:
		var big := dmg >= 20.0
		Fx3D.play(world, "hit", _blow_at(from, victim, zone, 0.42), dir, "burst", 0.0, 1.25 if big else 1.0)
		Bits3D.sparks(world, _blow_at(from, victim, zone, 0.42), dir, from.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35)), 12 if big else 7, 4.5)
		if from.style == "bow":
			# an arrow: a small splash back at the shooter, where it went in
			var ac: Color = from.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))
			var aat := _blow_at(from, victim, zone, 0.42)
			if Kiku3D.of(from) and not beast_blow:
				Kiku3D.bloom(world, aat, dir, 1.25 if big else (1.1 if zone == "head" else 0.9))
			else:
				Bits3D.star(world, aat, dir, ac, 0.75 if zone == "head" else 0.6, Vector3.ZERO, false, "sword" if Disc3D.throws(from) else "arrow")
			Wfx3D.burst(world, from, aat, -dir, 0.8)
			WeaponLook3D.flare(from.holder, 0.8)
			if _armoured(victim, zone):
				Bits3D.metal(world, aat, dir, ac, 0.6)
		if from.style != "bow" and not beast_blow:
			# sword blows only, at the height the blade really is when it lands, thrown the
			# way the blade was moving: small on a light blow, bigger on a heavy one, biggest
			# (with a second ring) on the blow that ends it
			var kill := victim.hp <= 0.0
			var tc: Color = from.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))
			var at := _blade_at(from, victim, zone)
			var sweep := _blade_way(from)
			var kind := _weapon_kind(from)
			var pal: Array = from.holder.get_meta("fx_pal", [])
			var sig := Sign3D.kind_of(from)
			if sig != "":
				# his own shape in place of the shared star
				Sign3D.play(world, sig, at, feet, dir, sweep, pal, 1.45 if kill else (1.0 if big else 0.7))
			else:
				Bits3D.star(world, at, dir, tc, 1.45 if kill else (1.0 if big else 0.7), sweep, false, kind, pal)
			Wfx3D.burst(world, from, at, sweep, 1.3 if kill else (1.0 if big else 0.75))
			WeaponLook3D.flare(from.holder, 1.3 if kill else (1.1 if big else 0.8))
			# steel on steel: a blow on an armoured part throws sparks
			if _armoured(victim, zone):
				Bits3D.metal(world, at, dir, tc, 1.0 if big or kill else 0.7, pal)
			Bits3D.cut(world, victim.holder, at - dir * 0.12, sweep, dir, tc, 1.3 if kill else (1.0 if big else 0.75), pal)
			if kill and from.blunt():
				Sfx.play("hit_mace_heavy")
			elif kill and from.axe():
				Sfx.play("hit_axe_heavy")
			elif (big or kill) and not from.blunt():
				Sfx.play("hit_star")
			# the fight holds its breath for a moment on a heavy blow
			# (a scythe bites a little on every blow)
			var bite := String((from.holder.get_meta("def", {}) as Dictionary).get("weapon", "")) == "scythe"
			if (big or bite) and not kill and not net and slow_t <= 0.0:
				slow_t = HIT_STOP if big else HIT_STOP * 0.6
				Engine.time_scale = 0.05
		# blood flies on, away from the blow, and leaves a stain on the sand
		Sfx.play("blood")
		Fx3D.play(world, "blood", _blow_at(from, victim, zone, -0.25), -dir, "beam", 0.0, 0.8 if not big else 1.0)
		Fx3D.play(world, "blood_ground", feet - dir * randf_range(0.5, 1.1) + Vector3(randf_range(-0.4, 0.4), 0.03 + randf() * 0.01, 0), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), "floor", 0.0, randf_range(0.7, 1.1), randi() % Fx3D.N, 9.0)
		if big and from.style != "bow":
			# a heavy blow shakes the ground under him and leaves him seeing stars
			if Sign3D.kind_of(from) != "tide":   # his wave has a ring of water of its own
				Fx3D.play(world, "shock_ring", feet + Vector3(0, 0.05, 0), dir)
			if Sign3D.kind_of(from) == "" and from.hook().is_empty():
				Fx3D.play(world, "ground_crack", feet + Vector3(0, 0.04, 0), dir, "floor", 0.0, 0.8)
			Bits3D.dirt(world, feet, 12, 1.1)
			crowd_cheer = 1.0
			# the crowd roars for the player's blow and gasps at one he takes
			_cheer("crowd" if victim != hero else "crowd_gasp")
			if castle:
				# the fire bowls round the yard leap with the blow, in the striker's colour
				CastleFx.flare(world, Castle3D.fires(-1), (hero if victim != hero else foe).holder.get_meta("trail_color", Color(1.0, 0.82, 0.55)), 0.7)
				# the walls feel it: grit falls from the battlements and the gate banners shake
				CastleFx.wall_grit(world, feet)
				shake_banners = 0.9
		# a heavy blow or a skill throws him back, his heels ploughing the sand
		# (but the hook pulls him the other way)
		if (big or not from.spec.is_empty()) and from.hook().is_empty() and from.style != "bow" and (not net or victim == hero):
			push[victim] = {"v": -dir * 6.5, "t": 0.26}
		if victim.hp <= 0.0:
			_last_blow()
			if victim == foe and team_n <= 1:
				_reel_begin()      # the victory page plays this blow back, slowly (Yahya, Jan 2)
			Sfx.play("quake")
			Fx3D.play(world, "stun", feet + Vector3(0, float(victim.holder.get_meta("def", {}).get("height", 2.2)) * 1.02, 0), dir)
	if blocked:
		var br := _breath_of(victim)
		if br != null and LastBreath3D.low(victim):
			br.splinter()
			Sfx.play("shield_crack")
		blocks += 1
		if victim == hero:
			stats["p"]["blocked"] = int(stats["p"].get("blocked", 0)) + 1   # the daily Arena task
	if victim == hero and not blocked:
		shake = 0.18
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(40)
	# the number comes out from behind his back, at shoulder height
	hud.crit = from.last_crit
	hud.blow(victim == foe, dmg, blocked, zone, victim.holder.global_position + Vector3(0, float(victim.holder.get_meta("def", {}).get("height", 2.2)) * 0.8, 0) - victim.forward() * 0.45)
	if zone != "":
		seen_zones[("foe_" if victim == foe else "hero_") + zone + ("_blocked" if blocked else "")] = int(seen_zones.get(("foe_" if victim == foe else "hero_") + zone + ("_blocked" if blocked else ""), 0)) + 1
	if victim == foe:
		ai_cd = minf(ai_cd, 0.35)   # he answers a blow quickly

## The commander's passives (main sets them from Passives.battle()), and the wait
## of each equipped move after it is used (the move's own "cd", seconds).
var hero_pas := {}
var move_cd := [0.0, 0.0]
var move_cd_full := [1.0, 1.0]
var regen_t := 0.0
var pas_tell := 0.0
const MOVE_CD := 5.0

## Only passives the game knows, never stronger than their top rank (the other
## phone sends its own: nothing it sends may go past the rules).
static func clean_pas(p) -> Dictionary:
	var out := {}
	if not (p is Dictionary):
		return out
	for k in p:
		if Passives.KINDS.has(String(k)) and (p[k] is float or p[k] is int):
			var top: Array = Passives.KINDS[String(k)]["v"]
			out[String(k)] = clampf(float(p[k]), 0.0, float(top[top.size() - 1]))
	return out

func _pas_tick(dt: float) -> void:
	for i in 2:
		move_cd[i] = maxf(0.0, move_cd[i] - dt)
	if over != "" or _net_wait() or not hero.pas.has("regen"):
		return
	regen_t += dt
	if regen_t >= 5.0:
		regen_t = 0.0
		if hero.alive() and hero.hp < hero.max_hp:
			var h := hero.max_hp * float(hero.pas["regen"]) / 100.0
			hero.hp = minf(hero.max_hp, hero.hp + h)
			hud.pops.append({"t": 0.0, "num": "+%d" % int(ceil(h)), "word": "", "foe": false, "at": hero.chest(), "side": 1.0, "big": false, "col": Color("#8fe08a")})

## The player's buttons.
func act(nm: String) -> void:
	if over != "" or _net_wait():
		return
	if nm.begins_with("m") and nm.substr(1).is_valid_int() and move_cd[clampi(int(nm.substr(1)), 0, 1)] > 0.0:
		return
	var asked := nm
	var dist: float = hero.holder.position.distance_to(foe.holder.position)
	# "m0" / "m1": the equipped moves, played with the character's skill animation
	var sp := {}
	if nm.begins_with("m"):
		sp = move(int(nm.substr(1)))
		if sp.is_empty():
			return
		nm = "skill1"
	if hero.attack(nm, sp):
		_used("p", nm, sp)
		if not sp.is_empty():
			var mi := clampi(int(asked.substr(1)), 0, 1)
			move_cd_full[mi] = maxf(0.5, float(sp.get("cd", MOVE_CD)))
			move_cd[mi] = move_cd_full[mi]
		if net:
			Online.send_act(asked if sp.is_empty() else "move", {"sp": sp} if not sp.is_empty() else ({"k": hero.move_now} if nm == "strike" else {}))
		if not sp.is_empty():
			VoiceLines.say(voice_who, String(sp.get("id", "")), false)
		# near the opponent every sword blow goes for him: he turns to him and steps in
		var skill := nm.begins_with("skill")
		var far: bool = String(sp.get("kind", "")) in KIND_FAR
		skill_hunt = hero.style != "bow" and not far and foe.alive() and dist <= (SKILL_NEAR if skill else BLOW_NEAR)
		hunt_stop = SKILL_STOP if skill else BLOW_STOP
		if far and hero.style != "bow" and foe.alive():
			hero.holder.rotation.y = atan2(foe.holder.position.x - hero.holder.position.x, foe.holder.position.z - hero.holder.position.z)

## JUMP: a leap the way the stick points (straight up without it).
func jump() -> void:
	if over != "" or _net_wait():
		return
	var mv := stick_vec
	var jd := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw) if mv.length() > 0.2 else Vector3.ZERO
	# pressed on the ground at the right moment: he rolls back onto his feet
	if hero.downed():
		if hero.roll_up():
			_rolled(hero)
			if net:
				Online.send_act("roll")
			elif tnet:
				Online.team_act(t_me, "roll", {})
		return
	# pressed again in the air: the second jump with its somersault
	if hero.state == "jump":
		if hero.airborne():
			var fd := jd if jd != Vector3.ZERO else hero.jump_dir
			var d2 := {"d": [snappedf(fd.x, 0.01), snappedf(fd.z, 0.01)]}
			_jump2(hero, char_id, d2)
			if net:
				Online.send_act("jump2", d2)
			elif tnet:
				Online.team_act(t_me, "jump2", d2)
		return
	if not _jump_go(hero, char_id, jd):
		return
	if net:
		Online.send_act("jump", {"d": [snappedf(jd.x, 0.01), snappedf(jd.z, 0.01)]})
	elif tnet:
		Online.team_act(t_me, "jump", {"d": [snappedf(jd.x, 0.01), snappedf(jd.z, 0.01)]})

## The quick way up: its sound and dust.
func _rolled(who: Fighter3D) -> void:
	Sfx.play("jump")
	Bits3D.sparks(world, who.holder.global_position + Vector3(0, 0.1, 0), Vector3.UP, Color(0.9, 0.97, 1.0) if who.ice else Color(0.95, 0.8, 0.55), 10, 2.6)
	bot_used["roll"] = int(bot_used.get("roll", 0)) + 1

## Which jump a direction gives against his opponent: ["front" | "side" | "back", where he
## keeps looking]. Forward he turns into the leap; to a side or backwards he keeps his
## face to the opponent.
func _jump_way(f: Fighter3D, dir: Vector3) -> Array:
	var mark: Fighter3D = f.foe if f.foe != null and f.foe.alive() else ((foe if (f == hero or mates.has(f)) else hero))
	if dir.length() < 0.2 or mark == null or mark == f or not mark.alive() or not mark.holder.visible:
		return ["front", Vector3.ZERO]
	var to := mark.holder.position - f.holder.position
	to.y = 0
	if to.length() < 0.3:
		return ["front", Vector3.ZERO]
	to = to.normalized()
	var along := dir.normalized().dot(to)
	if along > 0.5:
		return ["front", Vector3.ZERO]
	return ["back" if along < -0.5 else "side", to]

## The first jump for any fighter, with its wind and leg lines.
func _jump_go(f: Fighter3D, id: String, dir: Vector3) -> bool:
	var w := _jump_way(f, dir)
	if not f.jump(dir, w[1]):
		return false
	f.jump_kind = w[0]
	_jump_fx(f, id)
	return true

## How far a leap or a dash may go along dir so that he neither leaves the walking
## ground nor comes down inside another fighter: it is cut short until the spot is free.
func _free_far(f: Fighter3D, dir: Vector3, far: float) -> float:
	var at := Vector2(f.holder.position.x, f.holder.position.z)
	var d := Vector2(dir.x, dir.z)
	var others: Array = []
	for o in [hero, foe] + mates + rivals:
		if o != null and o != f and o.alive() and is_instance_valid(o.holder) and o.holder.visible and not others.has(o):
			others.append(o)
	while far > 0.0:
		var to := (at + d * far).limit_length(WALK_R)
		var ok := true
		for o in others:
			if Vector2(o.holder.position.x, o.holder.position.z).distance_to(to) < Fighter3D.BODY + 0.1:
				ok = false
				break
		if ok:
			return at.distance_to(to)
		far -= 0.25
	return 0.0

## Wind and leg lines for a jump that has just left the sand.
func _jump_fx(f: Fighter3D, id: String) -> void:
	Sfx.play("jump_wind")
	Flip3D.gust(world, Vector3(f.holder.position.x, 0, f.holder.position.z))
	Flip3D.trails(f, world, Dash3D.colour_of(id))
	Bits3D.dirt(world, f.holder.position, 10, 0.9)

## The second jump, for any fighter (d = what a phone sends: the flat direction).
func _jump2(f: Fighter3D, id: String, d: Dictionary) -> void:
	if f == null or not f.alive() or f.state != "jump":
		return
	var dv: Array = d.get("d", [])
	var dir := Vector3(float(dv[0]), 0, float(dv[1])) if dv.size() == 2 else Vector3.ZERO
	var far := 0.0
	if dir.length() > 0.2:
		dir = dir.normalized()
		far = _free_far(f, dir, Flip3D.FAR)
	var w := _jump_way(f, dir)
	# still going the way the first jump went: the same kind of leap (drifting sideways
	# changes where the opponent stands against him, it must not turn a side leap into a back one)
	if dir.length() > 0.2 and f.jump_dir != Vector3.ZERO and dir.dot(f.jump_dir) > 0.7 and (w[0] == "front") == (f.jump_kind == "front"):
		w[0] = f.jump_kind
	var fl := Flip3D.start(f, world, dir, far, Dash3D.colour_of(id), w[0], w[1])
	# the chop comes down on the front and side leaps; a back leap is a way out
	fl.on_land = _flip_down.bind(f, w[0] != "back")
	if w[0] != "front":
		var seen: Fighter3D = f.foe if f.foe != null and f.foe.alive() else (foe if (f == hero or mates.has(f)) else hero)
		if seen != null and seen != f:
			fl.aim_at = seen.holder.position
	if f.style == "bow":
		# a shooter looses a power arrow from the air at whoever he is fighting
		var mark: Fighter3D = f.foe if f.foe != null else (foe if f == hero else hero)
		if mark != null and mark.alive():
			fl.aim_at = mark.holder.position
		fl.on_shot = _shoot.bind(f, true)
	if f == hero:
		hero_move = "flip"
		hero_flip = fl
	Sfx.play("jump_ring")
	if f.style != "bow":
		Sfx.play("swing_mace" if f.blunt() else "swing_axe" if f.axe() else "flip_blade")

const FLIP_REACH := 2.7    # metres round the landing that the chop and the shock reach
const FLIP_DMG := 22.0     # a heavy blow's worth

var hero_move := ""        # "dash" / "flip" while the player's own such move plays (the camera reads it)
var hero_flip: Flip3D
var hero_slam: Slam3D
var air_y := 0.0

const GSLAM_REACH := 2.4          # metres round each blow that it hurts
const GSLAM_DMG := [26.0, 18.0]   # the first blow, the second

## The leap and two ground slams (Slam3D), with everything a heavy blow gets: his colour's
## star where the blade goes in, a held breath, shake, buzz, sound, and whoever stands
## near is hurt and thrown back.
func slam(f: Fighter3D, dir := Vector3.ZERO) -> Slam3D:
	var col: Color = f.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))
	var sl := Slam3D.start(f, world, dir, col)
	sl.on_slam = _slam_down.bind(f, col)
	if f == hero:
		hero_move = "slam"
		hero_slam = sl
	Sfx.play("jump_ring")
	Sfx.play("swing_mace" if f.blunt() else "flip_blade")
	return sl

func _slam_down(at: Vector3, i: int, f: Fighter3D, col: Color) -> void:
	Sfx.play("boss_slam")
	Sfx.play("boss_rocks")
	Bits3D.star(world, at + Vector3(0, 0.12, 0), Vector3.UP, col, 1.45 if i == 0 else 1.1, Vector3.ZERO, true)
	if f == hero:
		shake = maxf(shake, 0.6 if i == 0 else 0.45)
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(60 if i == 0 else 40)
	elif hero.alive() and hero.holder.position.distance_to(at) < 6.0:
		shake = maxf(shake, 0.25)
	if not net and slow_t <= 0.0:
		slow_t = HIT_STOP * 1.4
		Engine.time_scale = 0.05
	if over != "":
		return
	var mine: bool = f == hero or mates.has(f)
	for o in (([foe] + rivals) if mine else ([hero] + mates)):
		if o == null or o == f or not o.alive() or not o.holder.visible:
			continue
		var to: Vector3 = o.holder.position - at
		to.y = 0
		if to.length() > GSLAM_REACH or o.airborne():
			continue
		o.take(GSLAM_DMG[i], f)
		push[o] = {"v": (to.normalized() if to.length() > 0.05 else Vector3.BACK) * 7.5, "t": 0.3}

## The second jump is down: the chop is a real blow on every opponent near the spot
## (a guard still blocks it, a jump still clears it), the ground shakes.
func _flip_down(at: Vector3, f: Fighter3D, chop := true) -> void:
	Sfx.play("jump_land")
	if f == hero:
		shake = maxf(shake, 0.32)
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(45)
	elif hero.alive() and hero.holder.position.distance_to(at) < 6.0:
		shake = maxf(shake, 0.16)
	if over != "" or f.style == "bow" or not chop:
		return     # a shooter's blow was his arrow
	var mine: bool = f == hero or mates.has(f)
	var them: Array = []
	for o in (([foe] + rivals) if mine else ([hero] + mates)):
		if o != null and o != f and not them.has(o) and o.alive() and o.holder.visible:
			them.append(o)
	for o in them:
		var to: Vector3 = o.holder.position - at
		to.y = 0
		if to.length() > FLIP_REACH:
			continue
		if o.airborne():
			if o.on_dodge.is_valid():
				o.on_dodge.call(o)
			continue
		o.take(FLIP_DMG, f)

## DASH (the Vanish talent): one press, 5 m the way the stick points (straight
## ahead without it), then a wait that the talent's level shortens.
var dash_lvl := -1     # the talent's level; -1 = read it from the player's commander
var dash_cd := 0.0

func can_dash() -> bool:
	return dash_lvl > 0 and not range_on

func dash() -> void:
	if not can_dash() or dash_cd > 0.0 or over != "" or _net_wait() or not hero.can_act() or hero.cheer:
		return
	var mv := stick_vec
	var dd := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw).normalized() if mv.length() > 0.2 else hero.forward()
	var far := _dash_go(hero, char_id, dd, Dash3D.FAR)
	dash_cd = Dash3D.wait(dash_lvl)
	var d := {"d": [snappedf(dd.x, 0.01), snappedf(dd.z, 0.01)], "f": snappedf(far, 0.1)}
	if net:
		Online.send_act("dash", d)
	elif tnet:
		Online.team_act(t_me, "dash", d)

## The dash itself, for any fighter: it stops at the edge of the walking ground.
func _dash_go(f: Fighter3D, id: String, dir: Vector3, far: float) -> float:
	far = _free_far(f, dir, far)
	if far < 0.3:
		return 0.0
	f.guard = false
	Dash3D.start(f, world, far, dir, Dash3D.colour_of(id))
	Bits3D.gale(world, f.chest(), -dir, Dash3D.colour_of(id), 1.0, 1.8)
	if f == hero:
		hero_move = "dash"
	Sfx.play("dodge")
	return far

## What another phone says about a dash: a flat direction and at most the dash's length.
func _dash_from(f: Fighter3D, id: String, d: Dictionary) -> void:
	var dv: Array = d.get("d", [])
	if dv.size() != 2 or f == null or not f.alive():
		return
	var dir := Vector3(float(dv[0]), 0, float(dv[1]))
	if dir.length() < 0.2:
		return
	f.state = "free"
	f.busy = 0.0
	_dash_go(f, id, dir.normalized(), clampf(float(d.get("f", Dash3D.FAR)), 0.3, Dash3D.FAR))

func can_jump() -> bool:
	return hero.can_jump()

func _on_dodge(who: Fighter3D) -> void:
	Sfx.play("dodge")
	if Kiku3D.of(who) and not who.airborne():     # the blow met a man of straw
		Kiku3D.double(world, who.holder.global_position + who.forward() * 0.55, who.holder.rotation.y)
	if hud != null:
		hud.miss(who == foe, who.holder.global_position + Vector3(0, float(who.holder.get_meta("def", {}).get("height", 2.2)) * 0.8, 0))

func set_guard(on: bool) -> void:
	hero.guard = on and hero.alive()

## The opponent: walks up, circles a little, strikes when close, sometimes guards.
func _ai(dt: float) -> void:
	if (gs != "" or not gx.is_empty()) and (not foe.alive() or not hero.alive()):
		_ghost_extras_clear()
		if gs != "":
			_ghost_skill_end()
	if not foe.alive():
		return
	if not hero.alive():
		foe.guard = false
		foe.walk(Vector3.ZERO, dt, 0.0)
		return
	var to := hero.holder.position - foe.holder.position
	to.y = 0
	var dist := to.length()
	ai_guard = maxf(0.0, ai_guard - dt)
	foe.guard = ai_guard > 0.0
	if foe.state == "attack" and foe.style == "bow":
		foe.face_to(hero.holder.position, dt, 14.0)
	ai_mv["side"] = ai_side
	if not boss and not range_on and _bot_moves(foe, foe_id, ai_mv, hero, dt):
		return
	if foe.holder.has_meta("wraith") and _ghost_skill(dt, to, dist):
		return
	if not foe.can_act():
		return
	foe.face_to(hero.holder.position, dt)
	if foe.style == "bow":
		_ai_bow(dt, to, dist)
		return
	# he sees the blow coming: one time in three he raises his guard
	if hero.state == "attack" and hero.ev_p < 0.15 and dist < Fighter3D.REACH + 0.4 and ai_guard <= 0.0 and randf() < 0.33 * dt * 20.0:
		ai_guard = 0.8
	# an archer draws on him: sometimes he lifts his guard against the arrow
	if hero.style == "bow" and (aiming or (hero.state == "attack" and hero.ev_p < 0.2)) and ai_guard <= 0.0 and randf() < 0.3 * dt * 4.0:
		ai_guard = 1.1
	# a scythe catches him from further off
	if dist < 3.8 and dist > 2.4 and not hero.airborne() and foe.holder.get_meta("def", {}).has("hook") and randf() < dt * 0.7 and foe.attack("heavy"):
		return
	if dist > Fighter3D.stand(hero, foe) + 0.1:
		foe.walk(to.normalized(), dt, FOE_SPEED, false)
		return
	ai_cd -= dt
	if ai_cd <= 0.0:
		ai_cd = randf_range(0.9, 1.9)
		var r := randf()
		if foe.energy >= Fighter3D.SKILL_COST and r < 0.7 and foe.attack("skill1"):
			pass
		elif r < 0.6:
			foe.attack("strike")
		elif r < 0.8:
			foe.attack("heavy")
		elif r < 0.9:
			ai_guard = 0.9
		else:
			ai_side = -ai_side
		return
	# between blows he circles
	var side := to.normalized().cross(Vector3.UP) * ai_side
	foe.walk(side * 0.5, dt, FOE_SPEED, false)

var bot_used := {"dash": 0, "jump": 0, "flip": 0}   # dev checks: moves the computer fighters used
var ai_mv := {"dash": 7.0, "jump": 10.0, "flip": false}   # the opponent's dash / jump waits

## A computer fighter's dash and second jump (the duel's opponent and team bots).
## st keeps his waits: "dash", "jump" (seconds) and "flip" (a second press is owed).
## Swordsmen: a dash to close a long gap, a leap with the chop from the middle distance.
## Shooters: a dash away when someone is on top of them, a leap with the air shot.
## true = he used one this frame.
func _bot_moves(f: Fighter3D, id: String, st: Dictionary, t: Fighter3D, dt: float) -> bool:
	if not st.has("dash"):
		st["dash"] = randf_range(4.0, 10.0)
		st["jump"] = randf_range(5.0, 12.0)
		st["flip"] = false
	st["dash"] = maxf(0.0, float(st["dash"]) - dt)
	st["jump"] = maxf(0.0, float(st["jump"]) - dt)
	# down: now and then he finds the moment for the quick way up
	if f.can_roll():
		if randf() < dt * 1.2 and f.roll_up():
			_rolled(f)
			return true
		return false
	if t == null or not t.alive():
		return false
	var to := t.holder.position - f.holder.position
	to.y = 0
	var dist := to.length()
	var n := to.normalized() if dist > 0.1 else f.forward()
	var shooter := f.style == "bow"
	# in the air after his own leap: he presses again for the second jump
	if st["flip"]:
		if f.state != "jump":
			st["flip"] = false
		elif f.airborne() and 1.0 - f.busy / maxf(0.01, f.jump_all) >= 0.45:
			st["flip"] = false
			_jump2(f, id, {"d": [0, 0] if shooter else [n.x, n.z]})
			bot_used["flip"] += 1
			return true
	if not f.can_act():
		return false
	if float(st["dash"]) <= 0.0:
		var go := Vector3.ZERO
		var far := Dash3D.FAR
		if shooter and dist < 3.2:
			go = (-n).rotated(Vector3.UP, float(st.get("side", 1.0)) * 0.7)
		elif not shooter and dist > 7.5:
			go = n
			far = minf(Dash3D.FAR, dist - 2.6)
		if go != Vector3.ZERO and randf() < dt * 2.0:
			st["dash"] = randf_range(9.0, 13.0)
			if _dash_go(f, id, go, far) > 0.0:
				bot_used["dash"] += 1
				return true
	if float(st["jump"]) <= 0.0 and f.can_jump():
		var fits: bool = (dist > 6.0 and dist < 12.0) if shooter else (dist > 4.2 and dist < 6.6)
		if fits and randf() < dt * 0.9:
			st["jump"] = randf_range(11.0, 16.0)
			if _jump_go(f, id, Vector3.ZERO if shooter else n):
				st["flip"] = true
				bot_used["jump"] += 1
				return true
	return false

## The archer opponent: keeps his distance, steps sideways, shoots.
func _ai_bow(dt: float, to: Vector3, dist: float) -> void:
	var n := to.normalized()
	var side := n.cross(Vector3.UP) * ai_side
	ai_cd -= dt
	if ai_cd <= 0.0:
		ai_cd = randf_range(1.3, 2.4)
		if randf() < 0.85:
			if Disc3D.throws(foe) and foe.lone <= 0.0 and foe.energy >= Fighter3D.SKILL_COST and randf() < 0.6 and foe.attack("skill1"):
				return
			foe.attack("heavy" if randf() < 0.2 else "strike")
		else:
			ai_side = -ai_side
		return
	if dist < 6.0:
		foe.walk(-n * 0.8 + side * 0.4, dt, FOE_SPEED, false)
	elif dist > 12.0:
		foe.walk(n, dt, FOE_SPEED, false)
	else:
		foe.walk(side * 0.6, dt, FOE_SPEED, false)

# ---------------- arrows ----------------
const ARROW_SPEED := 34.0
const ARROW_DROP := 3.0
var arrows: Array = []     # {"node", "pos", "vel", "from", "heavy", "life"}
## The Archery Range (midweek event): no opponent, moving targets, a clock; the
## score is range.score. boss_clock is the clock.
var range_on := false
var range: Range3D

## Where the player aims: the first thing under the crosshair (a hit zone of the
## opponent), or a point far along the camera's look.
func aim_point() -> Vector3:
	if dev_cam != Vector3.ZERO and dev_aim != Vector3.ZERO:
		return dev_aim
	if dev_auto:
		return foe.chest() + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)) * 0.4
	var a := cam.global_position
	var b := a - cam.global_basis.z * 60.0
	if range_on and range != null:
		return range.aim(a, b)
	var best := b
	var best_d := INF
	if foe.alive():
		for z in Char3D.zones(foe.holder):
			var hit := Geometry3D.segment_intersects_sphere(a, b, z["pos"], z["r"])
			if hit.size() > 0 and a.distance_to(hit[0]) < best_d:
				best_d = a.distance_to(hit[0])
				best = hit[0]
	return best

func _shoot(who: Fighter3D, heavy: bool) -> void:
	if net and who == foe:
		return   # online: his arrows come from his own phone, aimed there
	var from := who.muzzle()
	var target: Vector3
	if who == hero:
		target = aim_point()
	else:
		# the opponent aims at the chest and is never perfect
		target = hero.chest() + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)) * 0.55
	# a thrower's own skill: the disc stays in the enemy
	_loose(who, target, heavy, 0.0, 0.0, Disc3D.throws(who) and who.move_now == "skill1" and who.lone <= 0.0)

## One arrow on its way. dmg > 0: a move's arrow, it hurts that much wherever it lands;
## side turns it a little (radians), for a fan of arrows.
func _loose(who: Fighter3D, target: Vector3, heavy: bool, dmg := 0.0, side := 0.0, stays := false) -> void:
	if net and who == foe and not net_arrow:
		return
	if net and who == hero:
		Online.send_act("arrow", {"to": [snappedf(target.x, 0.01), snappedf(target.y, 0.01), snappedf(target.z, 0.01)], "h": heavy, "dmg": dmg, "side": side, "st": stays})
	if Disc3D.throws(who):
		_throw(who, target, heavy, dmg, side, stays)
		if stays:
			for i in int(Disc3D.own(who, "stars")) - 1:      # the others right behind it, a little aside
				_throw(who, target, heavy, dmg, side + (0.035 if i % 2 == 0 else -0.035), stays, 0.08 * (i + 1))
		return
	var from := who.muzzle()
	var dir := (target - from).normalized().rotated(Vector3.UP, side)
	# lift the shot a little so the drop on the way does not make it fall short
	var t := from.distance_to(target) / ARROW_SPEED
	var vel := dir * ARROW_SPEED + Vector3(0, 0.5 * ARROW_DROP * t, 0)
	var node := _arrow_mesh(heavy, String(who.holder.get_meta("def", {}).get("arrow", ARROW_GLB)))
	world.add_child(node)
	node.global_position = from
	if Kiku3D.of(who):
		Kiku3D.tail(node, heavy)
	else:
		Bits3D.arrow_trail(node, heavy)
	arrows.append({"node": node, "pos": from, "vel": vel, "from": who, "heavy": heavy, "life": 3.0, "dmg": dmg})
	Sfx.play("bow")

## A thrower's disc on its way (Disc3D). One of a fan (side) is only for show on its way back.
func _throw(who: Fighter3D, target: Vector3, heavy: bool, dmg: float, side: float, stays := false, wait := 0.0) -> void:
	var slot := Disc3D.slot_of(who)
	var from := Disc3D.hand(who, slot)
	var node := Disc3D.make(who, heavy or stays, slot)
	world.add_child(node)
	node.global_position = from
	Bits3D.arrow_trail(node, heavy or stays)
	arrows.append({"node": node, "pos": from, "vel": (target - from).normalized().rotated(Vector3.UP, side) * Disc3D.SPEED,
		"from": who, "heavy": heavy, "life": 5.0, "dmg": dmg, "disc": true, "age": 0.0, "slot": slot, "stays": stays, "wait": wait})
	node.visible = wait <= 0.0
	Disc3D.in_hand(who, false, slot)
	Sfx.play("whirl_spear")

## One frame of a disc's flight. False when it is over.
func _disc(a: Dictionary, dt: float) -> bool:
	var who: Fighter3D = a["from"]
	var node: Node3D = a["node"]
	if float(a["wait"]) > 0.0:
		a["wait"] -= dt
		node.visible = float(a["wait"]) <= 0.0
		return true
	a["age"] += dt
	if a.has("new"):                 # it stayed out there: he draws another
		if float(a["age"]) < Disc3D.AIR:
			return true
		node.queue_free()
		Disc3D.in_hand(who, true, a["slot"])
		Sfx.play("draw")
		return false
	Disc3D.turn(a, dt)
	if a.has("back"):
		var was_at: Vector3 = a["pos"]
		var there := Disc3D.home(a, dt)
		if int(a.get("cuts", 0)) == 1 and not range_on:      # the throwing stick, from behind
			var v: Fighter3D = foe if who == hero else hero
			var z := Char3D.zone_hit(v.holder, was_at, a["pos"]) if v.alive() else ""
			if z != "":
				a["cuts"] = 2
				v.take(float(Disc3D.own(who, "bite")), who, z)
		if there:
			node.queue_free()
			Disc3D.in_hand(who, true, a["slot"])
			Sfx.play("plate_click")
			return false
		node.global_position = a["pos"]
		return true
	var p0: Vector3 = a["pos"]
	var p1: Vector3 = p0 + a["vel"] * dt
	a["pos"] = p1
	node.global_position = p1
	if range_on:
		if over == "" and range.hit(p0, p1) > 0:
			Sfx.play("hit_sword")
			say(range.last, 0.7)
			_disc_done(a, false)
	else:
		var victim: Fighter3D = foe if who == hero else hero
		# a disc is as wide as it looks: its middle, then its two edges
		var zone := ""
		var wide: Vector3 = (a["vel"] as Vector3).cross(Vector3.UP).normalized() * Disc3D.HALF
		for o in [Vector3.ZERO, wide, -wide]:
			if zone == "" and victim.alive():
				zone = Char3D.zone_hit(victim.holder, p0 + o, p1 + o)
		if zone != "" and not a.has("cuts"):
			var ad := float(Disc3D.own(who, "bite")) if a["stays"] else float(a["dmg"])
			var was := victim.opened
			victim.take(ad if ad > 0.0 else float(Fighter3D.ARROW[zone]) * (Fighter3D.HEAVY_SHOT if a["heavy"] else 1.0), who, zone)
			if a["stays"] and victim.opened > was and Disc3D.own(who, "twice"):
				a["cuts"] = 1
				a["cut_at"] = float(a["age"])
				bot_used["stick"] = int(bot_used.get("stick", 0)) + 1
				return true
			if a["stays"] and (victim.opened > was or Disc3D.own(who, "pierce")) and victim.alive():
				var s := Disc3D.stick(node, who, victim, zone, a["vel"])
				if not s.is_empty():
					who.lone = 1000.0       # counted down once it is broken
					stuck.append(s)
					bot_used["stick"] = int(bot_used.get("stick", 0)) + 1
					return false
			_disc_done(a, true)
	if not a.has("back") and not a.has("new"):
		if p1.y <= 0.05 or Vector2(p1.x, p1.z).length() > ARENA_R - 0.4:
			Bits3D.sparks(world, p1, -a["vel"].normalized(), Color(1.0, 0.8, 0.45), 9, 4.0)
			Sfx.play("shield")
			_disc_done(a, false)
		elif a.has("cuts") and (float(a["age"]) - float(a["cut_at"])) * Disc3D.SPEED > Disc3D.THROUGH:
			a["back"] = true
		elif Disc3D.flight(who) == "disc" and float(a["age"]) * Disc3D.SPEED > Disc3D.FAR:
			a["back"] = true
	return true

## It has met something: a disc turns back, a knife, dart or star stays there.
func _disc_done(a: Dictionary, body: bool) -> void:
	if Disc3D.flight(a["from"]) == "disc":
		a["back"] = true
	else:
		Disc3D.spent(a, world, body)

## Every arrow gone at once, and a thrown disc back in its hand.
func _clear_arrows() -> void:
	for a in arrows:
		a["node"].queue_free()
		if a.has("disc"):
			a["from"].lone = 0.0
			Disc3D.in_hand(a["from"], true, a["slot"])
	arrows.clear()
	for s in stuck:
		if is_instance_valid(s["node"]):
			s["node"].queue_free()
	stuck.clear()
	for f in _all_throwers():
		f.lone = 0.0
		Disc3D.in_hand(f, true, "shield")

## Discs left in the enemy by the thrower's skill (Disc3D.stick).
var stuck: Array = []

func _all_throwers() -> Array:
	return ([hero, foe] + mates + rivals).filter(func(f): return f != null and Disc3D.throws(f))

## They bleed him, then break; the thrower has a new one a while later.
func _stuck(dt: float) -> void:
	var keep := []
	for f in [hero, foe] + mates + rivals:
		if f != null:
			f.drag = 1.0
	for s in stuck:
		var victim: Fighter3D = s["victim"]
		var who: Fighter3D = s["from"]
		var node: Node3D = s["node"]
		if not is_instance_valid(victim.holder) or not is_instance_valid(node):
			continue
		if victim.alive() and over == "":
			s["t"] += dt
			var bled := float(Disc3D.own(who, "bleed")) * dt
			victim.sap(bled, who)
			who.hp = minf(who.max_hp, who.hp + bled * float(Disc3D.own(who, "leech"))) if who.alive() else who.hp
			victim.energy = maxf(0.0, victim.energy - float(Disc3D.own(who, "drain")) * dt)
			victim.drag = minf(victim.drag, float(Disc3D.own(who, "drag")))
			s["drip"] -= dt
			if float(s["drip"]) <= 0.0:
				s["drip"] = 0.75
				var out: Vector3 = node.global_basis.z.normalized()
				Fx3D.play(world, "blood", node.global_position - out * 0.2, out, "beam", 0.0, 0.7)
				var g := victim.holder.global_position
				Fx3D.play(world, "blood_ground", Vector3(g.x + randf_range(-0.4, 0.4), 0.03 + randf() * 0.01, g.z + randf_range(-0.4, 0.4)), Vector3.FORWARD, "floor", 0.0, 0.5)
		Disc3D.follow(s)
		if float(s["t"]) < float(Disc3D.own(who, "hold")):
			keep.append(s)
			continue
		var col: Color = who.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))
		Disc3D.shatter(world, node, col, Disc3D.size(who, "shield") if Disc3D.flight(who) in ["knife", "dart"] else 0.0)
		Bits3D.metal(world, node.global_position, node.global_basis.z, col, 1.0)
		Bits3D.sparks(world, node.global_position, node.global_basis.z, col, 14, 5.0)
		Sfx.play("clatter")
		Sfx.play("hit_sword")
		node.queue_free()
		victim.sap(float(Disc3D.own(who, "burst")), who)
		who.lone = float(Disc3D.own(who, "mend"))
	stuck = keep
	for f in _all_throwers():
		if f.lone > 0.0 and f.lone < 900.0:
			f.lone -= dt
			if f.lone <= 0.0:
				f.lone = 0.0
				Disc3D.in_hand(f, true, "shield")
				Bits3D.sparks(world, Disc3D.hand(f, "shield"), Vector3.UP, f.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35)), 10, 2.5)
				Sfx.play("draw")

const ARROW_GLB := "res://assets/3d/chars/arrow.glb"   # Yahya's arrow (Dec 22): 1 m long on z, head at -z
const ARROW_LEN := 0.95

## file: a character's own arrow ("arrow" in his Char3D entry), made like the shared one
func _arrow_mesh(heavy: bool, file := ARROW_GLB) -> Node3D:
	var n := Node3D.new()
	if ResourceLoader.exists(file):
		var g: Node3D = load(file).instantiate()
		g.scale = Vector3.ONE * ARROW_LEN * (1.15 if heavy else 1.0)
		n.add_child(g)
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if heavy:
			# a power shot glows as it flies
			var gl := OmniLight3D.new()
			gl.light_color = Color("#ff9a3a")
			gl.light_energy = 1.6
			gl.omni_range = 2.2
			n.add_child(gl)
		return n
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014
	cm.bottom_radius = 0.014
	cm.height = 0.85
	cm.radial_segments = 6
	shaft.mesh = cm
	shaft.rotation.x = PI * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#ffb347") if heavy else Color("#6b4a2a")
	if heavy:
		m.emission_enabled = true
		m.emission = Color("#ff8a2a")
	shaft.material_override = m
	n.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.035
	tm.height = 0.12
	tm.radial_segments = 6
	tip.mesh = tm
	tip.rotation.x = -PI * 0.5
	tip.position.z = -0.48
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color("#d8d8de")
	tip.material_override = m2
	n.add_child(tip)
	return n

func _arrows(dt: float) -> void:
	var keep := []
	for a in arrows:
		var node: Node3D = a["node"]
		if a["life"] <= 0.0:
			node.queue_free()
			if a.has("disc"):
				Disc3D.in_hand(a["from"], true, a["slot"])
			continue
		a["life"] -= dt
		if a.has("disc"):
			if _disc(a, dt):
				keep.append(a)
			continue
		if a.has("stuck"):
			keep.append(a)
			continue
		var p0: Vector3 = a["pos"]
		a["vel"].y -= ARROW_DROP * dt
		var p1: Vector3 = p0 + a["vel"] * dt
		var victim: Fighter3D = foe if a["from"] == hero else hero
		if range_on:
			if over == "" and range.hit(p0, p1) > 0:
				Fx3D.play(world, "sho_arrow_hit", p1, a["vel"])
				Sfx.play("hit_arrow")
				say(range.last, 0.7)
				node.queue_free()
				continue
		if victim.fort and is_instance_valid(aegis.get(victim)):
			var fort: Fort3D = aegis[victim]
			if fort.inside(p1):
				fort.ring(p1)
				Sfx.play("hit_arrow")
				a["stuck"] = true      # it stays in the stone for a moment
				a["life"] = 1.5
				keep.append(a)
				continue
		elif victim.aegis_stops(a["from"]) and p1.y < 3.0:
			# the giant shield catches it well before her
			var off := p1 - victim.holder.global_position
			if absf(off.dot(victim.forward()) - Aegis3D.AHEAD) < 0.9 and absf(off.dot(victim.holder.global_basis.x)) < Aegis3D.WIDE:
				_on_aegis(a["from"], victim)
				Fx3D.play(world, "sho_arrow_hit", p1, a["vel"])
				node.queue_free()
				continue
		var zone := Char3D.zone_hit(victim.holder, p0, p1) if victim.alive() and not range_on else ""
		if zone != "":
			var ad := float(a.get("dmg", 0.0))
			victim.take(ad if ad > 0.0 else float(Fighter3D.ARROW[zone]) * (Fighter3D.HEAVY_SHOT if a["heavy"] else 1.0), a["from"], zone)
			Fx3D.play(world, "sho_arrow_hit", p1, a["vel"])
			node.queue_free()
			continue
		a["pos"] = p1
		node.global_position = p1
		if a["vel"].length() > 0.1:
			node.look_at(p1 + a["vel"], Vector3.UP)
		# into the sand or the wall: it stays there for a moment
		if p1.y <= 0.02 or Vector2(p1.x, p1.z).length() > ARENA_R - 0.3:
			a["stuck"] = true
			for c in node.get_children():
				if c is CPUParticles3D:
					c.emitting = false
			if p1.y <= 0.02:
				Bits3D.dirt(world, Vector3(p1.x, 0.0, p1.z), 5, 0.5)
			a["life"] = minf(a["life"], 1.5)
		keep.append(a)
	arrows = keep

func _keep_apart() -> void:
	if range_on:
		# the shooting line: he does not walk in among the targets
		hero.holder.position.z = maxf(hero.holder.position.z, 1.0)
	for f in [hero, foe]:
		var flat := Vector2(f.holder.position.x, f.holder.position.z).limit_length(WALK_R)
		f.holder.position = Vector3(flat.x, 0, flat.y)
	var away: Vector3 = hero.holder.position - foe.holder.position
	away.y = 0
	# bodies are solid: never inside each other, whatever move is playing. The one who
	# is not in the middle of a move gives way, so an attacker cannot be shoved off his blow.
	for f in [hero, foe]:
		if is_instance_valid(aegis.get(f)) and aegis[f] is Fort3D:
			aegis[f].fence(f, get_process_delta_time())
			aegis[f].fence(f.foe, get_process_delta_time())
	away = hero.holder.position - foe.holder.position
	away.y = 0
	var need := Fighter3D.gap(hero, foe)
	if (hero.aegis_stops(foe) or foe.aegis_stops(hero)) and not (hero.fort or foe.fort):
		need = maxf(need, Fighter3D.BODY_BLOW)   # nobody walks into the giant shield
	if away.length() < need and not (hero.riding or foe.riding) and hero.alive() and foe.alive() and charge_t < CHARGE_WARN:   # a charging horse rides through
		var n := away.normalized() if away.length() > 0.01 else Vector3.BACK
		var push := need - away.length()
		# the extra room for a blow opens quickly but not in one jump
		if away.length() >= Fighter3D.BODY:
			push *= 0.3
		var hk := 0.5
		if hero.state == "attack" and foe.state != "attack":
			hk = 0.15
		elif foe.state == "attack" and hero.state != "attack":
			hk = 0.85
		hero.holder.position += n * push * hk
		foe.holder.position -= n * push * (1.0 - hk)
		for f in [hero, foe]:
			var flat2 := Vector2(f.holder.position.x, f.holder.position.z).limit_length(WALK_R)
			f.holder.position = Vector3(flat2.x, 0, flat2.y)

# ---------------- every frame ----------------
func _process(dt: float) -> void:
	banner_age += dt
	_tell_tick()
	_reel_tick()
	if banner in ["1", "2", "3", "FIGHT!"] and not net:
		banner_t = maxf(0.0, banner_t - dt)     # the count's words leave by themselves
	if castle:
		_gates(dt)
		_castle_life(dt)
	if intro_t >= 0.0:
		_intro_tick(dt)
		_fx_tick(dt)
		_place_cam(1.0 - exp(-dt * 12.0))
		return
	# finger moves arrive in uneven bursts: ease to them so the turn is even
	var ek := 1.0 - exp(-dt * 22.0)
	yaw = lerp(yaw, yaw_t, ek)
	pitch = lerp(pitch, pitch_t, ek)
	var mv := stick_vec
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb.length() > 0.1:
		mv = kb
	# behind the shield he stands his ground: the stick does not move him
	if hero.guard or _net_wait():
		mv = Vector2.ZERO
	var running := false
	if run_lock and stick_id == -99 and kb.length() <= 0.1 and not hero.guard:
		mv = Vector2(0, -1)   # locked: he keeps running where the camera looks
		running = true
	elif (run or Input.is_key_pressed(KEY_SHIFT)) and mv.y < -0.5:
		running = true
	if over != "" or not hero.alive():
		run_lock = false
		running = false
	_lock_cam(dt)
	_skill_hunt(dt)
	_ticks(dt)
	_ult_check()
	ult_t = maxf(0.0, ult_t - dt)
	_ult_triumph()
	for f: Fighter3D in ([hero] + mates + rivals if team_on() else [hero, foe]):
		if has_ult(f.id):
			f.weapon_glow(dt)
		WeaponLook3D.tick(f.holder, world, dt)
	_breath_tick(dt)
	if hero.alive() and net_auto:
		hero.walk(_net_auto(dt), dt, SPEED, true, false)
	elif hero.alive():
		# stick up = away from the camera
		var way := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw) if mv.length() > 0.05 else Vector3.ZERO
		var look := _step_look(mv) if not running else Vector3.ZERO
		hero.walk(way, dt, RUN_SPEED if running else (SPEED * STEP_SLOW if look != Vector3.ZERO else SPEED), true, running, look)
	# an archer aims with the camera: while he draws he faces where it looks
	if over != "" or not hero.alive():
		aiming = false
	aim_k = move_toward(aim_k, 1.0 if aiming else 0.0, dt * 5.0)
	if hero.style == "bow" and (hero.state == "attack" or aiming) and dev_cam == Vector3.ZERO:
		var cf := -cam.global_basis.z
		hero.holder.rotation.y = lerp_angle(hero.holder.rotation.y, atan2(cf.x, cf.z), minf(1.0, dt * 16.0))
	if team_on():
		_team_aim()
	if net:
		_net_foe(dt)
	elif tnet and not _t_own(foe):
		_tnet_puppet(foe, dt)
	elif ai_walks:
		pass
	elif ai_off or (tnet and not t_go):
		foe.walk(Vector3.ZERO, dt, 0.0)
	else:
		_ai(dt)
	_arrows(dt)
	_stuck(dt)
	hero.tick(dt)
	foe.tick(dt)
	SwordTrail3D.tick(hero)
	SwordTrail3D.tick(foe)
	_keep_apart()
	if team_on():
		_team_tick(dt)
	_fx_tick(dt)
	if over == "" and hero.alive() and hero.hp < hero.max_hp * 0.25:
		heart -= dt
		if heart <= 0.0:
			heart = LastBreath3D.BEAT if LastBreath3D.low(hero) else 0.95
			Sfx.play("heartbeat")
	_pas_tick(dt)
	if boss:
		_boss_slam_tick(dt)
	if ghosts > 0 and foe != null and foe.id == Ghost3D.BOSS_ID:
		_keeper_tick(dt)
	if range_on and range != null:
		range.tick(dt)
		if over == "":
			boss_clock = maxf(0.0, boss_clock - dt)
			if boss_clock <= 0.0:
				over = "time"
				over_t = 0.0
				aiming = false
				Sfx.play("gong")
				say("TIME!  %d" % range.score, 2.4)
	if boss and over == "" and hero.alive() and foe.alive():
		boss_clock = maxf(0.0, boss_clock - dt)
		if boss_clock <= 0.0:
			# time is up: the damage counts, nobody falls
			over = "time"
			over_t = 0.0
			hero.guard = false
			Sfx.play("gong")
			say("TIME!", 2.0)
	if ghosts > 0:
		banner_t = maxf(0.0, banner_t - dt)
	if net:
		_net_tick(dt)
	elif tnet:
		_tnet_tick(dt)
	elif team_on():
		_team_end(dt)
	elif over == "" and ghost_wait > 0.0:
		ghost_wait -= dt
		if ghost_wait <= 0.0:
			_ghost_next()
	elif over == "" and hero.alive() and not foe.alive() and ghosts_left > 0:
		ghost_wait = 1.1
		Ghost3D.sink(self, world, foe.holder)
	elif over == "" and (not hero.alive() or not foe.alive()):
		over = "win" if hero.alive() else "lose"
		over_t = 0.0
		if ghosts > 0 and over == "win":
			Ghost3D.sink(self, world, foe.holder)
			if free_on_win:
				_later(1.2, _place_restore)
				_amb_swap(_place_amb(false), 3.0)
				if Ghost3D.ash:
					_later(0.6, func(): Ghost3D.ascend(self, world, Vector3(-52, 17, -72) if arena_id.begins_with("egypt") else Vector3(0, 30, -60)))
		hero.guard = false
		(hero if over == "win" else foe).win()
		if over == "win":
			_later(0.5, func(): Sfx.play("roar"))
		Sfx.play("win" if over == "win" else "lose")
	if over != "":
		over_t += dt
		if over == "win" and hero.cheer:
			# the camera comes round to his face while he celebrates
			var hf := hero.forward()
			yaw_t = lerp_angle(yaw_t, atan2(hf.x, hf.z), 1.0 - exp(-dt * 2.2))
			yaw = yaw_t + wrapf(yaw - yaw_t, -PI, PI)
		if linked and not fin_sent and over_t > _end_wait():
			fin_sent = true
			finished.emit(over == "win")
	pot_cd = maxf(0.0, pot_cd - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	shake = maxf(0.0, shake - dt)
	_place_cam(1.0 - exp(-dt * 18.0))
	hud.queue_redraw()

## World Boss's own attack: every few seconds a red circle grows on the sand where the
## player stands, then the giant brings the ground down on it. Walking or jumping out
## of the circle avoids it; a raised guard takes most of it.
const SLAM_EVERY := 7.0
const SLAM_WARN := 1.4
const SLAM_R := 3.0
const SLAM_DMG := 24.0
var slam_cd := 4.5
var slam_t := -1.0
var slam_at := Vector3.ZERO
var slam_mark: MeshInstance3D

func _boss_slam_tick(dt: float) -> void:
	if over != "" or not foe.alive() or not hero.alive():
		if slam_mark != null:
			slam_mark.queue_free()
			slam_mark = null
		slam_t = -1.0
		return
	# he roars when the fight opens, and again when rage takes him for the last 20 seconds
	if not boss_roared and boss_clock < BOSS_T - 1.6:
		boss_roared = true
		_boss_roar()
	if not boss_rage and boss_clock <= BOSS_RAGE_T:
		boss_rage = true
		_boss_roar()
		say("ENRAGED!", 1.6)
		var rl := OmniLight3D.new()
		rl.light_color = Color(1.0, 0.25, 0.12)
		rl.light_energy = 3.0
		rl.omni_range = 5.0
		rl.position = Vector3(0, 1.2, 0)
		foe.holder.add_child(rl)
	if slam_t < 0.0:
		slam_cd -= dt
		if slam_cd <= 0.0 and foe.can_act():
			slam_cd = SLAM_EVERY * (0.6 if boss_rage else 1.0)
			slam_t = 0.0
			slam_at = Vector3(hero.holder.position.x, 0.03, hero.holder.position.z)
			slam_mark = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = SLAM_R
			cm.bottom_radius = SLAM_R
			cm.height = 0.02
			cm.radial_segments = 40
			slam_mark.mesh = cm
			var mt := StandardMaterial3D.new()
			mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mt.albedo_color = Color(0.95, 0.12, 0.08, 0.2)
			slam_mark.material_override = mt
			slam_mark.position = slam_at
			world.add_child(slam_mark)
			Sfx.play("boss_warn")
			foe.attack("heavy")
		return
	slam_t += dt
	var k := clampf(slam_t / SLAM_WARN, 0.0, 1.0)
	if slam_mark != null:
		slam_mark.scale = Vector3(0.15 + 0.85 * k, 1.0, 0.15 + 0.85 * k)
		(slam_mark.material_override as StandardMaterial3D).albedo_color.a = 0.16 + 0.3 * k
	if slam_t >= SLAM_WARN:
		slam_t = -1.0
		if slam_mark != null:
			slam_mark.queue_free()
			slam_mark = null
		Bits3D.rocks(world, slam_at, SLAM_R * 0.8)
		Bits3D.flash(world, slam_at + Vector3(0, 0.8, 0), Color(1.0, 0.6, 0.3), 5.0, 0.3)
		Sfx.play("boss_slam")
		_later(0.12, func(): Sfx.play("boss_rocks"))
		shake = 0.35
		var d := hero.holder.position - slam_at
		d.y = 0
		slam_hit = d.length() <= SLAM_R and not hero.airborne()
		if OS.is_debug_build() and "bosstest" in OS.get_cmdline_user_args():
			print("B3D slam lands dist=%.2f hit=%s" % [d.length(), str(slam_hit)])
		if slam_hit:
			hero.take(SLAM_DMG, foe)

const BOSS_RAGE_T := 20.0
var boss_roared := false
var boss_rage := false

func _boss_roar() -> void:
	Sfx.play("boss_rage" if boss_rage else "boss_roar")
	shake = maxf(shake, 0.3)
	Bits3D.roar(world, foe.holder.position + Vector3(0, 1.3 * boss_size, 0), Color(1.0, 0.55, 0.25) if boss_rage else Color(1.0, 0.9, 0.7))

var slam_hit := false   # dev: whether the last slam caught the player

## World Boss: the damage this fight took off the shared bar.
func boss_score() -> int:
	if not boss or foe == null:
		return 0
	return int(round(maxf(0.0, boss_hp0 - maxf(0.0, foe.hp) * boss_k)))

## How long the arena stays after the end: the winner's whole win move plays
## before the result page comes (Yahya, Dec 24); a defeat keeps the short wait.
func _end_wait() -> float:
	if free_on_win and over == "win":
		return 7.5   # the place comes back to life before the result page
	if over != "win" or not hero.cheer or hero.anim == null:
		return 2.6
	var s := hero.slot("victory")
	if s == "" or not hero.anim.has_animation(s):
		return 2.6
	var sp := maxf(0.2, Char3D.speed_of(hero.holder, s))
	return clampf(hero.anim.get_animation(s).length / sp + 0.5, 2.6, 8.0)

func _place_cam(k: float) -> void:
	# The camera is rigid to a smoothed pivot: it stands and looks from the same
	# point, so walking while turning the camera cannot make the picture shake.
	piv = piv.lerp(_cam_who().holder.position, k)
	# the second jump: the camera rises with him (a part of the way, so the sand stays in view)
	if hero.state != "cast":
		hero_move = ""
	var up := hero_flip.height * 0.6 if hero_move == "flip" and is_instance_valid(hero_flip) and _cam_who() == hero else 0.0
	if hero_move == "slam" and is_instance_valid(hero_slam) and _cam_who() == hero:
		up = hero_slam.height * 0.55
	air_y = lerpf(air_y, up, minf(1.0, k * 1.6))
	if hero_move == "flip" or hero_move == "slam":
		piv.y = 0.0     # his height comes in through air_y alone
	var pivot := piv + Vector3(0, 1.75 + air_y, 0)
	var b := Basis.from_euler(Vector3(-pitch, yaw, 0))
	var ak := smoothstep(0.0, 1.0, aim_k)
	cam.fov = lerpf(FOV, AIM_FOV, ak)
	var side := lerpf(CAM_OFF.x, AIM_SIDE, ak)   # further over the shoulder, so he does not hide the target
	# his ultimate rises: the camera steps back to take the whole of it in
	var cheering: bool = over == "win" and hero.cheer
	win_k = move_toward(win_k, 1.0 if cheering else 0.0, get_process_delta_time() * 1.2)
	side = lerpf(side, 0.0, smoothstep(0.0, 1.0, win_k))
	# his ultimate: a long step back. The second jump: a short one. The dash: none, the view holds.
	var back := 0.0
	if hero.state == "cast":
		back = 0.0 if hero_move == "dash" else (0.38 if hero_move == "flip" else (0.6 if hero_move == "slam" else 1.0))
	elif cheering:
		back = 0.42
	cast_k = move_toward(cast_k, back, get_process_delta_time() * 2.6)
	var ck := smoothstep(0.0, 1.0, cast_k)
	high_t = maxf(0.0, high_t - get_process_delta_time())
	high_k = move_toward(high_k, 1.0 if high_t > 0.0 and over != "lose" else 0.0, get_process_delta_time() * 1.6)
	var hk := smoothstep(0.0, 1.0, high_k)
	ck = maxf(ck, hk)
	var want := pivot + b * Vector3(side, CAM_OFF.y + 1.1 * ck + 2.0 * hk, lerpf(CAM_OFF.z, AIM_BACK, ak) + 4.2 * ck)
	want.y = maxf(want.y, 0.35)
	var flat := Vector2(want.x, want.z).limit_length(ARENA_R - 0.6)
	want = Vector3(flat.x, want.y, flat.y)
	cam.position = want + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.35
	cam.look_at(pivot + b * Vector3(side, 0, -6.0), Vector3.UP)
	if dev_cam != Vector3.ZERO:
		cam.position = dev_cam
		cam.look_at(dev_look if dev_look != Vector3.INF else (hero.holder.position + foe.holder.position) * 0.5 + Vector3(0, 1.2, 0), Vector3.UP)

## Stick pulled back or aside, (Steps3D makes the steps): he keeps facing his
## enemy (or where the camera looks, when the enemy is far or behind) and steps back or aside.
const STEP_SLOW := 0.75
func _step_look(mv: Vector2) -> Vector3:
	if mv.length() < 0.05 or mv.y < -0.5 * mv.length() or over != "" or not hero.side_steps():
		return Vector3.ZERO
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	if hero.style != "bow" and foe != null and foe.alive():
		var d := foe.holder.position - hero.holder.position
		d.y = 0.0
		if d.length() < 9.0 and d.length() > 0.3 and d.normalized().dot(f) > 0.4:
			return d.normalized()
	return f

func _lock_cam(dt: float) -> void:
	look_idle = 0.0 if look_id != -99 else look_idle + dt
	if hero.style == "bow" or over != "" or look_idle < LOCK_WAIT or not hero.alive() or not foe.alive():
		return
	var d := foe.holder.position - hero.holder.position
	if Vector2(d.x, d.z).length() < 0.8:
		return
	# the camera looks along (-sin yaw, -cos yaw); ease in so it does not jerk when it starts
	var k := (1.0 - exp(-dt * LOCK_RATE)) * clampf((look_idle - LOCK_WAIT) / 0.5, 0.0, 1.0)
	yaw_t = lerp_angle(yaw_t, atan2(-d.x, -d.z), k)
	yaw = yaw_t + wrapf(yaw - yaw_t, -PI, PI)
	pitch_t = lerpf(pitch_t, 0.12, k * 0.5)

func _skill_hunt(dt: float) -> void:
	if not skill_hunt:
		return
	if hero.state != "attack" or not foe.alive():
		skill_hunt = false
		return
	var to := foe.holder.position - hero.holder.position
	to.y = 0.0
	hero.face_to(foe.holder.position, dt, 14.0)
	var stop := maxf(hunt_stop, Fighter3D.gap(hero, foe))
	if to.length() > stop:
		hero.holder.position += to.normalized() * minf(SPEED * 1.6 * dt, to.length() - stop)

func turn_cam(rel: Vector2) -> void:
	look_idle = 0.0
	yaw_t -= rel.x * 0.0052
	pitch_t = clampf(pitch_t + rel.y * 0.004, -0.15, 0.7)

## The aim stick (SHOOT held by an archer): v is the stick, -1..1 each way. Small pushes
## turn slowly so a head can be picked, a full push sweeps.
func aim_turn(v: Vector2, dt: float) -> void:
	var k := v.length()
	if k < 0.12:
		return
	var w := v.normalized() * pow((k - 0.12) / 0.88, 1.6)
	yaw_t -= w.x * AIM_TURN.x * dt
	pitch_t = clampf(pitch_t + w.y * AIM_TURN.y * dt, -0.15, 0.7)

func close() -> void:
	Engine.time_scale = 1.0
	closed.emit()
	queue_free()

# ---------------- dev: godot -- --battle3d [shot] ----------------
## Turns the camera until the crosshair is on a zone of the opponent (what a player
## does with his finger).
func _demo_aim(zone: String) -> bool:
	var to: Vector3 = foe.holder.position - hero.holder.position
	var base := atan2(-to.x, -to.z)
	for yi in 61:
		for pi in 41:
			yaw = base + (yi - 30) * 0.008
			pitch = -0.15 + pi * 0.012
			_place_cam(1.0)
			var a := cam.global_position
			if Char3D.zone_hit(foe.holder, a, a - cam.global_basis.z * 60.0) == zone:
				yaw_t = yaw
				pitch_t = pitch
				return true
	return false

## Real touch events through the engine, the way a finger sends them.
func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 7
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)

func _drag(at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 7
	e.position = at
	Input.parse_input_event(e)

## dev: -- --battle3d hero=saladin locktest [shot] : the camera finds the opponent by itself,
## the guard stops the stick, a skill pressed nearby goes for the opponent.
func demo_lock(save: bool) -> void:
	await get_tree().create_timer(0.6).timeout
	yaw_t = 2.2   # looking away from him
	yaw = 2.2
	look_idle = 0.0
	await get_tree().create_timer(0.5).timeout
	var cf0 := -cam.global_basis.z
	var d0 := (foe.holder.position - hero.holder.position).normalized()
	await get_tree().create_timer(2.6).timeout
	var cf := -cam.global_basis.z
	var d := (foe.holder.position - hero.holder.position).normalized()
	print("B3D LOCK before=", snappedf(Vector2(cf0.x, cf0.z).normalized().dot(Vector2(d0.x, d0.z).normalized()), 0.01), " after=", snappedf(Vector2(cf.x, cf.z).normalized().dot(Vector2(d.x, d.z).normalized()), 0.01))
	await _snap("lock", save)
	set_guard(true)
	stick_vec = Vector2(1, 0)
	var p0 := hero.holder.position
	await get_tree().create_timer(0.8).timeout
	print("B3D GUARD moved=", snappedf(hero.holder.position.distance_to(p0), 0.01))
	set_guard(false)
	await get_tree().create_timer(0.6).timeout
	print("B3D WALK moved=", snappedf(hero.holder.position.distance_to(p0), 0.01))
	stick_vec = Vector2.ZERO
	for far in [false, true]:
		foe.hp = Fighter3D.MAX_HP
		hero.hp = Fighter3D.MAX_HP
		hero.energy = Fighter3D.MAX_ENERGY
		var fp := foe.holder.position
		hero.holder.position = fp + Vector3(8.0 if far else 3.6, 0, 0)
		hero.holder.rotation.y = 0.0   # not facing him
		while not hero.can_act():
			await get_tree().process_frame
		hero.holder.position = foe.holder.position + Vector3(8.0 if far else 3.6, 0, 0)
		var h0 := foe.hp
		var q0 := hero.holder.position
		act("m0")
		await get_tree().create_timer(0.9).timeout
		if not far:
			await _snap("skill_hunt", save)
		await get_tree().create_timer(1.6).timeout
		print("B3D SKILL far=", far, " hunt_moved=", snappedf(hero.holder.position.distance_to(q0), 0.01), " foe_lost=", snappedf(h0 - foe.hp, 0.1))
	get_tree().quit()

## dev: -- --battle3d hero=saladin runtest [shot] : stick pulled past its ring = run, slid
## onto the lock = the run stays on, the stick touched again = walking.
func demo_run(save: bool) -> void:
	await get_tree().create_timer(0.8).timeout
	foe.holder.position = Vector3(11, 0, -11)   # out of the way
	ai_cd = 99.0
	var sp: Vector2 = hud._stick_pos()
	var r: float = hud._r()
	_touch(sp, true)
	_drag(sp + Vector2(0, -r * 0.9))
	var p0 := hero.holder.position
	await get_tree().create_timer(1.0).timeout
	print("B3D RUN walk m/s=", snappedf(hero.holder.position.distance_to(p0), 0.01), " run=", run, " clip=", hero.cur)
	_drag(sp + Vector2(0, -r * 1.7))
	p0 = hero.holder.position
	await get_tree().create_timer(0.5).timeout
	await _snap("run", save)
	await get_tree().create_timer(0.5).timeout
	print("B3D RUN run m/s~", snappedf(hero.holder.position.distance_to(p0), 0.01), " run=", run, " clip=", hero.cur)
	_drag(hud._lock_pos())
	await get_tree().process_frame
	_touch(hud._lock_pos(), false)
	hero.holder.position = Vector3(0, 0, 6)
	p0 = hero.holder.position
	await get_tree().create_timer(0.6).timeout
	await _snap("run_lock", save)
	print("B3D RUN locked=", run_lock, " moved=", snappedf(hero.holder.position.distance_to(p0), 0.01), " clip=", hero.cur)
	_touch(sp, true)
	await get_tree().process_frame
	_touch(sp, false)
	p0 = hero.holder.position
	await get_tree().create_timer(0.5).timeout
	print("B3D RUN after touch locked=", run_lock, " moved=", snappedf(hero.holder.position.distance_to(p0), 0.01))
	get_tree().quit()

## dev: -- --battle3d hero=saladin polishtest [polishoff] : he walks, runs and jumps
## past a torch and along the wall, to see the prints, his shade, his rim and the stone.
## Dev: the whole place from above the near wall, then a walk round it (arena=... arenaview).
func demo_arena() -> void:
	await get_tree().create_timer(0.5).timeout
	hud.visible = false
	ai_cd = 99.0
	foe.holder.position = Vector3(2.5, 0, -3.0)
	hero.holder.position = Vector3(-2.0, 0, 1.0)
	var t := 0.0
	while true:
		var ang := 0.5 * maxf(t - 2.0, 0.0)
		dev_cam = Vector3(sin(ang) * 27.0, 12.5 - minf(maxf(t - 2.0, 0.0), 4.0) * 2.4, cos(ang) * 27.0)
		dev_look = Vector3(0, 1.0, -3.0)
		if castle:
			# higher walls: first from above the near gate, then from inside, turning round
			if t < 2.5:
				dev_cam = Vector3(0, 27.0, 37.0)
			else:
				dev_cam = Vector3(sin(ang) * 14.5, 5.2, cos(ang) * 14.5)
				dev_look = Vector3(-sin(ang) * 12.0, 3.4, -cos(ang) * 12.0)
		if t > 2.5 and "restoretest" in OS.get_cmdline_user_args():
			_place_restore()
			if not has_meta("rose"):
				set_meta("rose", true)
				Ghost3D.ascend(self, world, Vector3(-52, 17, -72) if arena_id.begins_with("egypt") else Vector3(0, 30, -60))
		t += get_process_delta_time()
		await get_tree().process_frame

func demo_polish() -> void:
	await get_tree().create_timer(0.6).timeout
	hud.visible = false
	foe.holder.position = Vector3(7.5, 0, 1.5)
	foe.holder.rotation.y = -PI * 0.5
	ai_cd = 99.0
	hero.holder.position = Vector3(-4.0, 0, 3.0)
	hero.holder.rotation.y = PI * 0.5
	var t := 0.0
	while t < 5.0:
		var dt := get_process_delta_time()
		if t < 2.4:
			hero.walk(Vector3(1, 0, 0), dt, SPEED * (0.6 if t < 1.5 else 1.75), true, t >= 1.5)
		elif t < 2.4 + dt * 1.5:
			hero.jump(Vector3(1, 0, 0))
		# the camera walks beside him, low enough to see the sand at his feet
		dev_cam = hero.holder.position + Vector3(-1.6, 1.5, 3.4)
		dev_look = hero.holder.position + Vector3(-0.9, 0.55, 0)
		t += dt
		await get_tree().process_frame
	# his shadow on the sand from close by, standing and then striking
	dev_cam = hero.holder.position + Vector3(1.9, 1.3, 2.6)
	dev_look = hero.holder.position + Vector3(0.9, 0.35, -0.5)
	await get_tree().create_timer(1.2).timeout
	hero.attack("strike")
	await get_tree().create_timer(1.4).timeout
	# the wall, a gate tower and a torch from close by
	dev_cam = Vector3(-3.0, 2.4, -6.5)
	dev_look = Vector3(-6.5, 2.2, -13.5)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()

## dev: -- --battle3d hero=saladin hittest : every blow from several distances and facings.
func demo_hits(_save: bool) -> void:
	await get_tree().create_timer(0.6).timeout
	ai_cd = 999.0
	for mv in ["strike", "heavy", "skill1"]:
		for d in [0.4, 2.2, 3.2]:
			for face in [0.0, PI]:
				while not hero.can_act() or not foe.can_act():
					await get_tree().process_frame
				foe.hp = Fighter3D.MAX_HP
				foe.steady = 0.0
				hero.energy = Fighter3D.MAX_ENERGY
				foe.holder.position = Vector3(0, 0, -2)
				hero.holder.position = Vector3(0, 0, -2 + d)
				hero.holder.rotation.y = PI + face   # PI = facing him
				ai_cd = 999.0
				act(mv)
				var near := 9.0
				await get_tree().process_frame
				while hero.state == "attack":
					await get_tree().process_frame
					near = minf(near, hero.holder.position.distance_to(foe.holder.position))
				print("B3D HIT ", mv, " dist=", d, " turned=", snappedf(face, 0.1), " lost=", snappedf(Fighter3D.MAX_HP - foe.hp, 0.1), " nearest=", snappedf(near, 0.01))
	get_tree().quit()

## dev `telltest`: the opponent winds up heavy blows; the warning mark shows each time.
func demo_tell() -> void:
	await get_tree().create_timer(1.0).timeout
	ai_off = true
	for i in 3:
		foe.holder.position = Vector3(0, 0, -2.2)
		hero.holder.position = Vector3(0, 0, 0.6)
		hero.hp = Fighter3D.MAX_HP
		foe.holder.rotation.y = 0.0
		foe.attack("heavy")
		await get_tree().create_timer(2.2).timeout

## dev `smashtest`: the opponent is thrown onto the crates, then onto the jars.
func demo_smash() -> void:
	await get_tree().create_timer(1.0).timeout
	ai_off = true
	for deg: float in [52.0, -56.0]:
		var at := Castle3D._at(deg_to_rad(deg), Castle3D.BREAK_R)
		var inw := -at.normalized()
		hud.visible = false
		foe.holder.position = at + inw * 2.6
		hero.holder.position = at + inw * 4.0
		hero.holder.rotation.y = atan2(-inw.x, -inw.z)
		dev_cam = at + inw * 7.5 + Vector3(-inw.z, 0, inw.x) * 3.5 + Vector3(0, 2.4, 0)
		dev_look = at + Vector3(0, 0.8, 0)
		hero.energy = Fighter3D.MAX_ENERGY
		foe.hp = Fighter3D.MAX_HP
		await get_tree().create_timer(0.8).timeout
		act("heavy")
		await get_tree().create_timer(2.6).timeout

## dev `wintest`: a heavy blow (the walls answer), then the blow that wins: the crowd's
## petals and the winner's pose. Film with --write-movie.
func demo_win() -> void:
	while intro_t >= 0.0:
		await get_tree().process_frame
	await get_tree().create_timer(1.6).timeout
	ai_cd = 999.0
	for mv in ["heavy", "strike"]:
		while not hero.can_act() or not foe.can_act():
			await get_tree().process_frame
		hero.energy = Fighter3D.MAX_ENERGY
		foe.holder.position = Vector3(0, 0, -2)
		hero.holder.position = Vector3(0, 0, -0.4)
		hero.holder.rotation.y = PI
		if mv == "strike":
			foe.hp = 1.0
		act(mv)
		await get_tree().create_timer(1.6).timeout
	# the reel of the winning blow, saved for a look and for `--arena-win-shots reel`
	print("B3D REEL ", reel.size())
	for i in reel.size():
		(reel[i] as ImageTexture).get_image().save_png("user://reel_%02d.png" % i)

## dev: every effect in turn (slash, heavy slash, hit, block + clash); for a
## video run it with --write-movie.
func demo_fx(save: bool, view := "") -> void:
	await get_tree().create_timer(0.8).timeout
	dev_cam = {"side": Vector3(5.2, 1.7, -0.95), "top": Vector3(0.6, 6.5, -0.9), "front": Vector3(-2.6, 1.9, -6.0)}.get(view, Vector3.ZERO)
	foe.holder.position = Vector3(0, 0, -2)
	hero.holder.position = Vector3(0, 0, 0.1)
	var before := Fx3D.count
	var gap_min := 9.0
	ai_off = true
	for step in [["strike", false], ["heavy", false], ["strike", true], ["heavy", true], ["skill1", false], ["kill", false]]:
		while not hero.can_act() or not foe.can_act():
			ai_cd = 999.0
			await get_tree().process_frame
		foe.hp = Fighter3D.MAX_HP
		foe.steady = 0.0
		if String(step[0]).begins_with("skill"):
			hero.energy = 0.0
			await get_tree().create_timer(0.3).timeout
		hero.energy = Fighter3D.MAX_ENERGY
		ai_cd = 999.0
		foe.guard = step[1]
		if step[0] == "kill":
			foe.hp = 5.0
			step[0] = "strike"
		await get_tree().create_timer(0.35).timeout
		var c0 := Fx3D.count
		act(step[0])
		var snapped := false
		while hero.state == "attack":
			ai_cd = 999.0
			await get_tree().process_frame
			gap_min = minf(gap_min, hero.holder.position.distance_to(foe.holder.position))
			if not snapped and Fx3D.count > c0 + 1:
				snapped = true
				await get_tree().create_timer(0.09).timeout
				await _snap("fx_%s%s%s" % [step[0], "_blocked" if step[1] else "", "_" + view if view != "" else ""], save)
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.6).timeout
	print("B3D FX played=", Fx3D.count - before, " swings=", swings, " hits=", hits, " blocks=", blocks, " nearest=", snappedf(gap_min, 0.01))
	get_tree().quit()

## dev: every effect sheet in the game side by side in the arena, played over
## and over while the camera walks round them (to judge them from all sides).
func demo_fx_show(_save: bool) -> void:
	set_process(false)
	hud.visible = false
	hero.holder.visible = false
	foe.holder.visible = false
	var names: Array = Fx3D.SHEETS.keys().filter(func(k: String) -> bool: return Fx3D.has(k))
	var cols := 9
	var t := 0.0
	var next := 0.0
	Fx3D.slow = 2.6
	while t < 16.0:
		if t >= next:
			next += 2.0
			for i in names.size():
				var at: Vector3 = Vector3((i % cols - (cols - 1) * 0.5) * 2.7, 0.05, (int(i / float(cols)) - 1.5) * 3.6)
				var d: Dictionary = Fx3D.SHEETS[names[i]]
				if not d.get("base", false) and String(d["shape"]) != "floor":
					at.y = 1.3
				if float(d["t"]) <= 0.0:
					Fx3D.play(world, names[i], at, Vector3.FORWARD, "", 0.0, 1.0, int(t / 2.0) % Fx3D.N, 1.9)
				else:
					Fx3D.play(world, names[i], at, Vector3.FORWARD, "", deg_to_rad(25.0))
		var ang := t * 0.32 - 0.6
		cam.fov = 62.0
		cam.position = Vector3(sin(ang) * 14.5, 9.0, cos(ang) * 14.5)
		cam.look_at(Vector3(0, 0.8, 0), Vector3.UP)
		await get_tree().process_frame
		t += get_process_delta_time()
	print("B3D FXSHOW sheets=", names.size())
	get_tree().quit()

## The Archery Range: nobody to fight, the opponent's place is empty and the targets
## stand there.
func _range_begin() -> void:
	range_on = true
	foe.holder.visible = false
	foe.holder.position = Vector3(0, 0, -ARENA_R + 1.5)
	foe.label = ""
	ai_off = true
	range = Range3D.new(world)
	boss_clock = Archery.TIME

## Dev: `-- --battle3d hero=yi_seong_gye rangetest [shot]`: the range, the archer looses
## at the targets for a while; prints the score and what the crosshair finds.
func demo_range(save: bool) -> void:
	_range_begin()
	await get_tree().create_timer(1.0).timeout
	var t := 0.0
	var next := 0.2
	var i := 0
	var shots := 0
	var aimed := 0
	while t < 14.0:
		if t >= next:
			next = t + 0.45
			var g: Dictionary = range.targets[i % range.targets.size()]
			i += 1
			if float(g["down"]) <= 0.0:
				_loose(hero, g["pos"], false)
				shots += 1
			# the crosshair: a line from the camera through a target finds it
			var a := cam.global_position
			var far: Vector3 = a + (g["pos"] - a).normalized() * 60.0
			if float(g["down"]) <= 0.0 and range.aim(a, far).distance_to(g["pos"]) < 1.0:
				aimed += 1
		if save and absf(t - 6.0) < 0.02:
			_snap("range", true)
		await get_tree().process_frame
		t += get_process_delta_time()
	print("RANGE shots=%d hits=%d bulls=%d score=%d aimed=%d clock=%.1f foe_seen=%s" % [shots, range.hits, range.bulls, range.score, aimed, boss_clock, str(foe.holder.visible)])
	get_tree().quit()

## Dev: `-- --battle3d hero=yi_seong_gye bowshow`: an archer shoots again and again while
## the camera goes once round him (record with --write-movie).
func demo_bow_show() -> void:
	await get_tree().create_timer(0.6).timeout
	ai_off = true
	hero.holder.position = Vector3(0, 0, 2.0)
	foe.holder.position = Vector3(0, 0, -9.0)
	hero.holder.rotation.y = PI   # facing the opponent (models look along +z)
	dev_look = hero.holder.position + Vector3(0, 1.45, 0)
	var t := 0.0
	var next := 0.4
	while t < 15.0:
		var ang := t / 15.0 * TAU + 2.5
		dev_cam = hero.holder.position + Vector3(sin(ang) * 2.9, 1.8, cos(ang) * 2.9)
		if t >= next and hero.state == "free":
			next = t + 0.5
			hero.attack("strike")
		foe.hp = foe.max_hp
		await get_tree().process_frame
		t += get_process_delta_time()
	get_tree().quit()

## Dev: `-- --battle3d hero=philip_ii foe=saladin spearshow [late]`: the spear moves one by one, from the side.
func demo_spear() -> void:
	ai_off = true
	hud.visible = false
	hero.holder.position = Vector3(0, 0, 1.1)
	foe.holder.position = Vector3(0, 0, -1.3)
	hero.holder.rotation.y = PI
	foe.holder.rotation.y = 0.0
	dev_cam = Vector3(3.4, 1.6, 0.7)
	dev_look = Vector3(0, 1.15, 0.2)
	await get_tree().create_timer(1.4).timeout
	var late := "late" in OS.get_cmdline_user_args()      # the blows as they come in a fight, then the big ones
	hero.guard = not late
	await get_tree().create_timer(0.8).timeout
	hero.guard = false
	await get_tree().create_timer(0.3).timeout
	for m: String in ["strike", "strike2", "strike3", "strike4", "strike5", "heavy", "skill1"]:
		if late and m == "strike5":
			continue
		foe.hp = foe.max_hp
		hero.energy = 100.0
		hero.holder.position = Vector3(0, 0, 1.1)
		foe.holder.position = Vector3(0, 0, -1.3)
		if late and m.begins_with("strike"):
			hero.attack("strike")
			print("SPEAR ", hero.move_now)
		elif m.begins_with("strike"):
			hero.next_strike(m)
			hero.attack("strike")
		else:
			hero.attack(m)
		await get_tree().create_timer(3.0 if m == "skill1" else 1.9).timeout
	get_tree().quit()

## Dev: `-- --battle3d hero=kusunoki foe=attila kiku`: his arrows go in, a blow meets the man of
## straw, and he dashes away from one (Kiku3D).
func demo_kiku() -> void:
	ai_off = true
	hero.holder.position = Vector3(0, 0, 3.0)
	foe.holder.position = Vector3(0, 0, -2.6)
	hero.holder.rotation.y = PI
	foe.holder.rotation.y = 0.0
	dev_cam = Vector3(5.6, 2.0, 0.6)
	dev_look = Vector3(-0.2, 1.35, 0.1)
	await get_tree().create_timer(0.9).timeout
	for i in 4:
		foe.hp = foe.max_hp
		hero.cast(1.2)
		hero.play("strike", 1.0, 0.08)
		await get_tree().create_timer(0.55).timeout
		_loose(hero, foe.chest(), i == 2)
		await get_tree().create_timer(0.75).timeout
	foe.holder.position = Vector3(0, 0, 1.2)
	dev_cam = Vector3(3.6, 1.8, 0.4)
	dev_look = Vector3(0, 1.2, 2.3)
	for i in 2:
		foe.cast(1.2)
		foe.play("strike", 1.0, 0.08)
		await get_tree().create_timer(0.55).timeout
		_on_dodge(hero)
		await get_tree().create_timer(0.95).timeout
	dev_cam = Vector3.ZERO
	dev_look = Vector3.INF
	Dash3D.start(hero, world, 5.0, Vector3(1, 0, 0.3), Dash3D.colour_of(hero.id))
	await get_tree().create_timer(1.6).timeout
	get_tree().quit()

## dev: the commander seen from the front, standing and guarding (to fit held things)
func demo_front(save: bool) -> void:
	set_process(false)
	for pair in [["front_idle", false, 2.6], ["front_guard", true, 2.6], ["side_guard", true, 1.2], ["back_idle", false, 0.0]]:
		hero.guard = pair[1]
		hero.walk(Vector3.ZERO, 0.016, 0.0)
		yaw = pair[2]
		pitch = 0.1
		for i in 40:
			hero.tick(0.016)
			_place_cam(1.0)
			await get_tree().process_frame
		await _snap(pair[0], save)
	if hero.style == "bow" and hero.anim != null:
		# the bow in his hand at full draw, to fit the grip
		hero.play("strike", 1.0, 0.0)
		hero.anim.seek(hero.anim.current_animation_length * 0.55, true)
		hero.anim.pause()
		for pair in [["front_draw", 2.6], ["side_draw", 1.2], ["back_draw", 0.0]]:
			yaw = pair[1]
			_place_cam(1.0)
			for i in 20:   # the string needs a moment to reach the hand
				await get_tree().process_frame
			await _snap(pair[0], save)
	get_tree().quit()

## Plays a fight by itself and saves pictures to user://shots/b3d_*.png.
func demo_shots(save: bool) -> void:
	await get_tree().create_timer(0.6).timeout
	if hero.style == "bow":
		hero.energy = 100.0   # the demo shows his moves early
	var t := 0.0
	var n := 0
	var zones_hit := {}
	var shot_a := false
	while over == "" and t < 110.0:
		if hero.style == "bow":
			stick_vec = Vector2(0.6 if int(t / 1.5) % 2 == 0 else -0.6, 0) if not hero.can_act() or t < 1.0 else Vector2.ZERO
			if hero.can_act() and t >= 1.0:
				var want: String = ["head", "chest", "legs"][n % 3]
				# his equipped moves, as soon as there is energy for one
				var mi := demo_mv % 2
				if not move(mi).is_empty() and hero.energy >= float(move(mi)["cost"]) and _demo_aim("chest"):
					act("m%d" % mi)
					demo_mv += 1
					# the effect comes at the move's hit moment; catch it a little after
					var seen := ticks.size()
					for w in 90:
						await get_tree().process_frame
						if ticks.size() != seen or arrows.size() > 0 and hero.spec_done:
							break
					await get_tree().create_timer(0.3).timeout
					await _snap("bow_move%d" % mi, save)
					hero.energy = 100.0 if demo_mv < 2 else hero.energy   # show the second one too
					continue
				if _demo_aim(want):
					n += 1
					# the way a player does it: hold the button, steer with it, let go
					var bt: int = hud.HEAVY if n % 4 == 0 else hud.ATTACK
					var bc: Vector2 = hud._btn(bt).get_center()
					bc += Vector2(14, -10)   # a finger never lands on the exact middle
					_touch(bc, true)
					await get_tree().process_frame
					if not shot_a and n >= 2:
						shot_a = true
						var y0 := yaw_t
						_drag(bc + Vector2(-40, -25) * hud.size.y / 540.0)
						await get_tree().create_timer(0.5).timeout
						print("B3D AIM stick turned yaw by ", yaw_t - y0, " aim_k=", aim_k, " fov=", cam.fov)
						await _snap("aim_stick", save)
						_drag(bc)
						_demo_aim(want)
						await get_tree().create_timer(0.3).timeout
						await _snap("aim", save)
					else:
						await get_tree().create_timer(0.35).timeout
						_demo_aim(want)
					_touch(bc, false)
					await get_tree().process_frame
			if arrows.size() > 0 and not zones_hit.has("flight"):
				zones_hit["flight"] = true
				_snap("arrow", save)
				# and the arrow itself from close by, almost frozen in the air
				Engine.time_scale = 0.01
				var ap: Vector3 = arrows[0]["pos"]
				dev_cam = ap + Vector3(1.1, 0.25, 0.5)
				dev_look = ap
				await get_tree().process_frame
				await get_tree().process_frame
				await _snap("arrow_close", save)
				dev_cam = Vector3.ZERO
				dev_look = Vector3.INF
				Engine.time_scale = 1.0
		else:
			if t < 0.05:
				await get_tree().create_timer(0.5).timeout
				await _snap("start", save)
			var to: Vector3 = foe.holder.position - hero.holder.position
			yaw_t = atan2(-to.x, -to.z)
			stick_vec = Vector2(0, -1) if to.length() > 2.0 else Vector2.ZERO
			# against an archer he walks in behind his guard half of the time
			set_guard(foe.style == "bow" and to.length() > 2.3 and int(t / 1.2) % 2 == 0)
			if hero.guard and not seen_zones.has("guard_shot") and t > 1.2:
				seen_zones["guard_shot"] = 1
				yaw_t += 2.4   # look at him from the front side
				await get_tree().create_timer(0.7).timeout
				await _snap("guard", save)
			if to.length() <= 2.3:
				hero.face_to(foe.holder.position, 0.2)
				if hero.energy >= Fighter3D.SKILL_COST and hero.can_act():
					act("m1" if randf() < 0.5 else "m0")
					skills += 1
					if skills == 1:
						await get_tree().create_timer(0.45).timeout
						await _snap("skill", save)
				act("heavy" if randf() < 0.3 else "strike")
				if not shot_a:
					shot_a = true
					await get_tree().create_timer(0.25).timeout
					await _snap("fight", save)
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	stick_vec = Vector2.ZERO
	await get_tree().create_timer(2.2).timeout
	_snap("result", save)
	await get_tree().create_timer(0.3).timeout
	print("B3D skills=", skills, " blocks=", blocks, " energy=", hero.energy, "/", foe.energy)
	print("B3D OK over=", over, " hits=", hits, " shots=", n, " zones=", seen_zones, " hp=", hero.hp, "/", foe.hp, " t=", t)
	get_tree().quit()

## dev: -- --battle3d hero=saladin foe=saladin newtest [shot] : the skill-ready ring,
## the drawn damage numbers and words, and a jump over a blow (MISS).
## Dev: `-- --battle3d hero=saladin ulttest [view=side] [shot]`: the rage fills, the
## ultimate fires by itself, lands on the opponent, the shield closes.
## The giant shield at work: the opponent strikes it, she walks, strikes past it, hurls it.
func _demo_aegis(view: String) -> void:
	var life := hero.hp
	foe.holder.position = hero.holder.position + hero.forward() * 2.5
	for i in 5:
		if i == 3:
			hero.attack("strike")
		else:
			foe.attack("heavy" if i == 1 else "strike")
		await get_tree().create_timer(0.95).timeout
	print("B3D AEGIS lost=%d left=%.1f" % [int(life - hero.hp), hero.aegis])
	if view == "behind":
		foe.holder.position = hero.holder.position - hero.forward() * 2.2
		foe.holder.rotation.y = hero.holder.rotation.y
		foe.attack("strike")
		await get_tree().create_timer(0.9).timeout
		print("B3D AEGIS from behind lost=%d" % int(life - hero.hp))
	while hero.aegis > 0.0:
		await get_tree().process_frame
	await get_tree().create_timer(1.6).timeout

## The castle: he is hurt a little first, the opponent strikes the stone and shoots at it.
func _demo_fort() -> void:
	hero.hp = hero.max_hp * 0.6
	var life := hero.hp
	for i in 6:
		foe.attack("heavy" if i % 2 == 1 else "strike")
		if i == 3:
			_loose(foe, hero.chest(), false)
		await get_tree().create_timer(1.1).timeout
	print("B3D FORT healed=%.1f left=%.1f apart=%.1f" % [hero.hp - life, hero.aegis, hero.holder.position.distance_to(foe.holder.position)])
	while hero.fort:
		await get_tree().process_frame
	await get_tree().create_timer(2.8).timeout
	print("B3D FORT end healed=%.1f foe=%s" % [hero.hp - life, foe.state])

## The three arrows: he is struck by the first, runs from the second, stands in the third's smoke.
func _demo_volley() -> void:
	var tw := create_tween()
	tw.tween_property(foe.holder, "position", Vector3(4.2, 0, -5.5), 1.3)
	await get_tree().create_timer(6.0).timeout
	print("B3D VOLLEY foe hp=%.1f" % foe.hp)

## The ones that stay: the opponent walks about, comes at him and strikes.
func _demo_stays(view := "") -> void:
	var life := foe.hp
	var t := 0.0
	ai_walks = true
	while is_instance_valid(volley.get(hero)) and t < 12.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var to := hero.holder.position - foe.holder.position
		to.y = 0
		var way := to.normalized().rotated(Vector3.UP, 1.2 if t < 3.2 else 0.0)
		if to.length() < 1.9 and t > 3.2:
			foe.attack("strike")
		else:
			foe.walk(way, dt, 2.6, false)
			foe.face_to(hero.holder.position, dt)
		if view.begins_with("near"):
			# close by: the opponent, or the hero's face
			var who: Fighter3D = hero if view == "nearhero" else foe
			var ot := (who.foe.holder.position - who.holder.position).normalized()
			dev_cam = who.holder.position + ot * (2.6 if view == "nearhero" else 3.0) + ot.cross(Vector3.UP) * 1.6 + Vector3(0, 1.6, 0)
			dev_look = who.holder.position + Vector3(0, 1.3 if view == "nearhero" else 0.9, 0)
	ai_walks = false
	dev_cam = Vector3.ZERO
	dev_look = Vector3.INF
	print("B3D STAYS %.1f s, foe lost %.1f, pace %.1f, fury %.1f" % [t, life - foe.hp, foe.slow, hero.fury])

func demo_ult(save: bool, view := "") -> void:
	await get_tree().create_timer(0.8).timeout
	ai_off = true
	foe.holder.position = Vector3(0, 0, -4.5)
	hero.holder.position = Vector3(0, 0, 0.1)
	if view == "side":
		dev_cam = Vector3(9.5, 3.0, -2.2)
	if view == "ride":
		dev_cam = Vector3(5.2, 1.6, -3.4)     # near, from the front
		dev_look = Vector3(0, 1.75, -0.6)
	if view == "face":
		dev_cam = Vector3(3.4, 2.4, -7.6)     # from the opponent's side
	if view != "taken":
		hero.rage = Fighter3D.MAX_RAGE * 0.9
	await get_tree().create_timer(0.9).timeout
	await _snap("ult_bar", save)
	var hp0 := foe.hp
	if view == "kill":
		hp0 = 20.0     # the ultimate ends it: the beast comes back for the celebration
		foe.hp = hp0
		linked = true     # as in the real game: no words over the celebration
		fin_sent = true
	(foe if view == "taken" else hero).rage = Fighter3D.MAX_RAGE
	if "wounded" in OS.get_cmdline_user_args():
		var who: Fighter3D = foe if view == "taken" else hero     # for what changes at low health
		who.hp = who.max_hp * 0.4
	if "press" in OS.get_cmdline_user_args():     # as the player: the button lights up, then he presses it
		await get_tree().create_timer(0.8).timeout
		print("B3D ULT waits for the button: casts=%d" % ult_count)
		press_ult()
	else:
		ult_auto = true     # "taken": the opponent's falls on us
	if view.begins_with("run"):
		# the opponent runs across while the ultimate comes: the beast must still find him
		if view == "runside":
			dev_cam = Vector3(9.5, 4.0, -2.2)
		var flee := create_tween()
		flee.tween_interval(0.25)
		flee.tween_property(foe.holder, "position", Vector3(-4.0, 0, -6.0), 1.5)
	if view == "jump":
		while not is_instance_valid(volley.get(hero)) or String(volley[hero].phase) != "charge":
			await get_tree().process_frame
		foe.jump(Vector3.ZERO)       # over the blow: nothing may be lost
	for i in 4:
		await get_tree().create_timer(0.45).timeout
		await _snap("ult_%d" % i, save)
	await get_tree().create_timer(0.5).timeout
	await _snap("ult_after", save)
	if ult_of(hero.id).get("sign", "") == "aegis":
		await _demo_aegis(view)
	elif ult_of(hero.id).get("sign", "") == "fort":
		await _demo_fort()
	elif ult_of(hero.id).get("sign", "") in ["volley", "battery"]:
		await _demo_volley()
	elif ult_of(hero.id).get("sign", "") in ["sword", "dial", "ships", "straw", "frost", "duels", "dawn", "chains", "fjord", "aurora", "stone", "crescent", "peaks", "thunder", "arrows", "cavalry", "scroll", "yi", "raid", "khanjar", "great_hammer", "muster", "phalanx", "horse"]:
		await _demo_stays(view)
	elif view == "taken":
		while is_instance_valid(volley.get(foe)):
			await get_tree().process_frame
	print("B3D ULT casts=%d hurt=%d foe_state=%s rage=%d hero_state=%s" % [ult_count, int(hp0 - foe.hp), foe.state, int(hero.rage), hero.state])
	await get_tree().create_timer(1.5).timeout
	print("B3D ULT end hero_state=%s" % hero.state)
	if save:
		get_tree().quit()

func demo_new(save: bool) -> void:
	await get_tree().create_timer(0.8).timeout
	ai_off = true
	foe.holder.position = Vector3(0, 0, -2.2)
	hero.holder.position = Vector3(0, 0, 0.1)
	hero.energy = 0.0
	await get_tree().create_timer(0.4).timeout
	hero.energy = Fighter3D.MAX_ENERGY
	await get_tree().create_timer(0.3).timeout
	await _snap("new_ready", save)
	await get_tree().create_timer(0.9).timeout
	for step in [["strike", false], ["heavy", false], ["strike", true]]:
		while not hero.can_act() or not foe.can_act():
			await get_tree().process_frame
		foe.steady = 0.0
		foe.guard = step[1]
		var hp0 := foe.hp
		act(step[0])
		while foe.hp == hp0 and hero.state == "attack":
			await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		await _snap("new_pop_%s%s" % [step[0], "_blocked" if step[1] else ""], save)
		await get_tree().create_timer(0.8).timeout
	foe.guard = false
	while not hero.can_act() or not foe.can_act():
		await get_tree().process_frame
	var hp1 := hero.hp
	var at0 := hero.holder.position
	foe.attack("strike")
	# jump so that the blow comes in the middle of the leap
	var fa := foe.anim.get_animation(foe.anim.current_animation)
	while foe.anim.current_animation_position < fa.length * 0.4 - 0.45:
		await get_tree().process_frame
	print("B3D NEW foe move=", foe.anim.current_animation, " len=", fa.length, " at=", foe.anim.current_animation_position)
	jump()
	var was_air := false
	var high := 0.0
	var skel := Char3D._skel(hero.holder)
	while hero.state == "jump":
		await get_tree().process_frame
		if hero.airborne() and not was_air and hero.busy < hero.jump_all * 0.42:
			was_air = true
			await _snap("new_jump", save)
		if skel != null:
			high = maxf(high, (skel.global_transform * skel.get_bone_global_pose(Char3D.bone(skel, "Hips")).origin).y)
	while not hero.can_act():
		await get_tree().process_frame
	stick_vec = Vector2(1, 0)
	jump()
	stick_vec = Vector2.ZERO
	await get_tree().create_timer(0.55).timeout
	await _snap("new_leap", save)
	while hero.state == "jump":
		await get_tree().process_frame
	print("B3D NEW voice=", voice_who, " entry_said=", voice_said)
	print("B3D NEW can_jump=", can_jump(), " air=", was_air, " hips_top=", snappedf(high, 0.01), " moved=", snappedf(hero.holder.position.distance_to(at0), 0.01), " hurt=", hp1 - hero.hp, " gap=", snappedf(hero.holder.position.distance_to(foe.holder.position), 0.01))
	await get_tree().create_timer(1.2).timeout
	get_tree().quit()

var seen_zones := {}
var skills := 0
var blocks := 0
var broke := 0                # jars and crates of the castle yard broken in this fight

func _snap(nm: String, save: bool) -> void:
	if not save:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_%s.png" % nm)

# ---------------- online Arena (Dec 23) ----------------
## A duel between two phones through the arena server (scripts/online.gd). Each phone plays
## its own commander; the other one is a puppet that follows the "st" messages (place,
## facing, life) and replays the "act" messages (blows, moves, arrows, jumps). A fighter's
## life is decided on HIS phone: what the puppet's blows do to my commander here is what
## counts. The server only relays, and counts rounds: best of three, as in the 2D Arena.
## Both phones share one arena: the host stands at HERO_AT, the guest at FOE_AT.
var net := false
var net_host := false
var net_go := false
var net_to := {}
var net_acts: Array = []
var net_round := 1
var net_wins := [0, 0]      # rounds won: me, the other
var net_decided := false    # this round is over, the next has not begun
var net_ko_sent := 0
var net_next := -1.0        # seconds until the next round begins
var net_arrow := false
var banner := ""
var banner_t := 0.0
var stats := {"p": {"dmg": 0, "potions": 0, "crits": 0, "hits": 0, "uses": {}}, "e": {"dmg": 0, "potions": 0, "crits": 0, "hits": 0, "uses": {}}}
var fight_t := 0.0

## One more use of a move, for the result page ("p" = me, "e" = the other).
func _used(side: String, nm: String, sp: Dictionary) -> void:
	var key: String = String(sp.get("n", "Move")) if not sp.is_empty() else String({"strike": "Strike", "strike2": "Strike", "strike3": "Strike", "strike4": "Strike", "strike5": "Strike", "heavy": "Heavy", "skill1": "Skill"}.get(nm, nm))
	var uses: Dictionary = stats[side]["uses"]
	uses[key] = int(uses.get(key, 0)) + 1
	if side == "p" and not sp.is_empty():
		Meta.track("skill")

func _net_spot(mine: bool) -> Array:
	return [HERO_AT, PI] if mine == net_host else [FOE_AT, 0.0]

func _net_place() -> void:
	var a := _net_spot(true)
	var b := _net_spot(false)
	hero.reset(a[0], a[1])
	foe.reset(b[0], b[1])
	# the camera looks from behind my commander at the other one
	yaw = 0.0 if net_host else PI
	yaw_t = yaw
	piv = hero.holder.position

func _net_begin() -> void:
	foe.hold = true
	if not Online.net.is_connected(_on_net):
		Online.net.connect(_on_net)
		Online.match_go.connect(_on_net_go)
		Online.match_end.connect(_on_net_end)
	net_go = Online.going
	if not net_go:
		say("WAITING FOR OPPONENT", 60.0)
	else:
		say("ROUND 1", 1.6)
	Online.ready_to_fight()

func _on_net_go() -> void:
	if net and not net_go:
		net_go = true
		say("ROUND 1", 1.6)

## Words across the middle of the screen for a moment.
var banner_age := 0.0     # seconds the word has stood: the count's numbers punch in (Hud3D)
func say(txt: String, sec := 1.6) -> void:
	banner = txt
	banner_t = sec
	banner_age = 0.0

## Online: nobody moves before the server says go, nor between two rounds.
func _net_wait() -> bool:
	return (net and (not net_go or net_decided)) or (tnet and not t_go)

func _net_tick(dt: float) -> void:
	banner_t = maxf(0.0, banner_t - dt)
	if over != "":
		return
	emote_cd = maxf(0.0, emote_cd - dt)
	# my passives, told to the other phone now and again (a lost message costs nothing)
	pas_tell -= dt
	if net_go and pas_tell <= 0.0 and not hero.pas.is_empty():
		pas_tell = 4.0
		Online.send_act("pas", {"p": hero.pas})
	for i in 2:
		emote_t[i] = maxf(0.0, emote_t[i] - dt)
	if net_go and not net_decided:
		fight_t += dt
		net_clock = maxf(0.0, net_clock - dt)
		# the clock ran out: the host's phone gives the round to whoever has more life left
		if net_clock <= 0.0 and net_time_sent != net_round:
			net_time_sent = net_round
			say("TIME IS UP", 2.0)
			if net_host:
				var mine := hero.hp / maxf(1.0, hero.max_hp)
				var his := foe.hp / maxf(1.0, foe.max_hp)
				Online.send_ko("me" if mine < his else "you", net_round)
	if net_go:
		var hp := hero.holder.position
		Online.send_state({"x": snappedf(hp.x, 0.01), "z": snappedf(hp.z, 0.01), "ry": snappedf(hero.holder.rotation.y, 0.01),
			"mv": 0 if not hero.can_act() or hero_speed < 0.3 else (2 if hero_speed > SPEED * 1.3 else 1),
			"hp": snappedf(hero.hp / maxf(1.0, hero.max_hp), 0.001), "en": int(hero.energy), "g": hero.guard, "r": net_round})
	# my commander fell: tell the server, which gives the round to the other
	if not hero.alive() and not net_decided and net_ko_sent != net_round:
		net_ko_sent = net_round
		Online.send_ko("me", net_round)
	if net_next > 0.0:
		net_next -= dt
		if net_next <= 0.0:
			_net_next_round()

## Stage 2 (Dec 24): the round's clock, the other commander's glide between two
## of his messages, and a few words the players can say to each other.
const NET_ROUND_T := 60.0
const NET_AHEAD := 0.3          # how long he keeps going his way with no news (s)
const NET_WEAK := 1.5           # no news for this long: the screen says so
const EMOTES := ["GOOD LUCK", "WELL PLAYED", "NICE HIT", "OOPS"]
const EMOTE_T := 2.4
## A commander's own animated stickers (Yahya's Gemini GIFs, Dec 24), by 3D
## character id: assets/art/b3d/emoji/<id>/<name>.png, EMOJI_N frames in EMOJI_COLS
## columns. A commander without a set says the four plain faces.
const EMOJI := {
	"saladin": ["laugh", "thumbs", "cool", "love", "cry", "angry", "shock", "dizzy", "sleep"],
	"baybars": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"thutmose_iii": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"robert_bruce": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"cleopatra": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"kusunoki": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"antarah_ibn_shaddad": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"eulji_mundeok": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"lu_bu": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"cao_cao": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"bali_bey": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"digenes": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"hwang_jin": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"zir_salim": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"gorgo": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"sejong": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"gang_gamchan": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"harald": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"jing_ke": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
	"taabbata": ["laugh", "thumbs", "cool", "love", "cry", "angry"],
}
const EMOJI_SHOW := 4      # the half circle holds four: the ones the player chose
const EMOJI_N := 30
const EMOJI_COLS := 6
const EMOJI_FPS := 10.0
const EMOJI_T := 3.0
const EMOTE_WAIT := 3.0
var net_clock := NET_ROUND_T
var net_time_sent := 0
var net_vel := Vector3.ZERO
var net_age := 0.0
var emote_say := ["", ""]       # the words over my head, over his
var emote_t := [0.0, 0.0]
var emote_set := ["", ""]       # whose sticker set is showing ("" = the plain faces)
var emote_id := [-1, -1]

var stickers: Array = []        # the player's four ("saladin/laugh"), set by the game

## Every sticker the game has, as "set/name".
## `own` (the player's won stickers) leaves out event and level stickers he has not got;
## without it every sticker is listed.
static func sticker_keys(own = null) -> Array:
	var out := []
	for k in EMOJI:
		for nm in EMOJI[k]:
			var key := "%s/%s" % [k, nm]
			if own is Array and (EMOJI_EVENT.has(key) or sticker_level(key) != 0) and not (own as Array).has(key):
				continue
			out.append(key)
	return out

## Stickers that only weekend events give (Yahya, Dec 25).
const EMOJI_EVENT := ["saladin/shock", "saladin/dizzy", "saladin/sleep"]
## Every commander's stickers open with the player's level, from level 5 on (Yahya, Dec 29);
## only Saladin's belong to everyone. Every level here is one of main.LV_MILESTONES, so the
## level page shows the new stickers.
const EMOJI_LEVEL := {"laugh": 5, "thumbs": 10, "cool": 15, "love": 20, "cry": 25, "angry": 30}
const EMOJI_FREE := ["saladin"]
## The season commander's stickers are a Battle Pass prize (level 50): no player level opens them.
const EMOJI_PASS := ["baybars", "musashi", "harald", "jing_ke", "taabbata"]

## The player level that opens a sticker ("set/name"), 0 = no level needed, -1 = no level opens it.
static func sticker_level(key: String) -> int:
	if EMOJI_FREE.has(key.get_slice("/", 0)):
		return 0
	if EMOJI_PASS.has(key.get_slice("/", 0)):
		return -1
	return int(EMOJI_LEVEL.get(key.get_slice("/", 1), 5))

## The level stickers a player of this level has.
static func level_stickers(lvl: int) -> Array:
	return sticker_keys().filter(func(k): return sticker_level(k) > 0 and lvl >= sticker_level(k))

## A chosen list made safe: only stickers that exist, no repeats, filled up to four.
static func clean_stickers(want, own = null) -> Array:
	var all := sticker_keys(own)
	var out := []
	if want is Array:
		for k in want:
			if all.has(k) and not out.has(k) and out.size() < EMOJI_SHOW:
				out.append(k)
	for k in all:
		if out.size() >= EMOJI_SHOW:
			break
		if not out.has(k):
			out.append(k)
	return out

## What the sticker button offers: the player's four, else the four plain lines.
func emote_keys() -> Array:
	if stickers.is_empty() and not sticker_keys().is_empty():
		stickers = clean_stickers([])
	return stickers

func emote_n() -> int:
	return emote_keys().size() if not emote_keys().is_empty() else EMOTES.size()
var emote_cd := 0.0

## Online: say one of the short lines; the other phone shows it over my commander.
func emote(i: int) -> void:
	if not net or not net_go or emote_cd > 0.0 or i < 0 or i >= emote_n():
		return
	emote_cd = EMOTE_WAIT
	if not emote_keys().is_empty():
		var kp: PackedStringArray = String(emote_keys()[i]).split("/")
		emote_set[0] = kp[0]
		emote_id[0] = (EMOJI[kp[0]] as Array).find(kp[1])
		emote_say[0] = kp[1].to_upper()
		emote_t[0] = EMOJI_T
		Online.send({"t": "emote", "id": emote_id[0], "set": kp[0]})
	else:
		emote_set[0] = ""
		emote_say[0] = EMOTES[i]
		emote_t[0] = EMOTE_T
		Online.send({"t": "emote", "id": i})
	Sfx.play("drop")

var hero_speed := 0.0
var _hero_was := Vector3.ZERO

func _on_net(d: Dictionary) -> void:
	if not net or hero == null:
		return
	match String(d.get("t", "")):
		"st":
			if int(d.get("r", net_round)) != net_round:
				return
			# where he is heading, from his last two places: he keeps gliding that
			# way until the next message comes, so a slow line does not make him jerk
			var np := Vector3(float(d.get("x", 0.0)), 0, float(d.get("z", 0.0)))
			if not net_to.is_empty() and net_age > 0.001 and net_age < 0.5:
				var op := Vector3(float(net_to.get("x", 0.0)), 0, float(net_to.get("z", 0.0)))
				net_vel = ((np - op) / net_age).limit_length(SPEED * 1.8)
			else:
				net_vel = Vector3.ZERO
			net_age = 0.0
			net_to = d
			if not net_decided and over == "":
				foe.hp = clampf(float(d.get("hp", 1.0)), 0.0, 1.0) * foe.max_hp
				foe.hp = maxf(1.0, foe.hp)
				foe.energy = float(d.get("en", foe.energy))
		"act":
			if String(d.get("a", "")) == "pas":
				foe.pas = clean_pas(d.get("p", {}))
				return
			net_acts.append(d)
		"emote":
			var ei := int(d.get("id", -1))
			# the set's name comes from the other phone: only one this game knows
			var es := String(d.get("set", ""))
			if EMOJI.has(es) and ei >= 0 and ei < EMOJI[es].size():
				emote_set[1] = es
				emote_id[1] = ei
				emote_say[1] = String(EMOJI[es][ei]).to_upper()
				emote_t[1] = EMOJI_T
			elif es == "" and ei >= 0 and ei < EMOTES.size():
				emote_set[1] = ""
				emote_say[1] = EMOTES[ei]
				emote_t[1] = EMOTE_T
		"round":
			_net_round(int(d.get("r", 0)), String(d.get("loser", "")))

## The server decided a round: "me" = my commander lost it, "you" = the other did.
func _net_round(r: int, loser: String) -> void:
	if r != net_round or net_decided or over != "":
		return
	net_decided = true
	var mine := loser != "me"
	net_wins[0 if mine else 1] += 1
	var lose: Fighter3D = foe if mine else hero
	var keep: Fighter3D = hero if mine else foe
	# both fell at once on the two phones: the server's word stands
	if not keep.alive():
		keep.reset(keep.holder.position, keep.holder.rotation.y)
		keep.hp = 1.0
	lose.hold = false
	lose.fall()
	hero.guard = false
	keep.win()
	skill_hunt = false
	ticks.clear()
	Sfx.play("win" if mine else "lose")
	say("ROUND WON" if mine else "ROUND LOST", 2.4)
	if net_wins[0] < 2 and net_wins[1] < 2:
		net_next = 3.2

func _net_next_round() -> void:
	net_round += 1
	net_decided = false
	for f in [hero, foe]:
		f.hits_n = 0
		f.taken_n = 0
	move_cd = [0.0, 0.0]
	net_clock = NET_ROUND_T
	net_vel = Vector3.ZERO
	net_age = 0.0
	net_to = {}
	net_acts.clear()
	_clear_arrows()
	fx_was = {}
	fx_fall = {}
	ticks.clear()
	_net_place()
	foe.hold = true
	say("ROUND %d" % net_round, 1.6)

## The other commander follows his phone, and his moves are played here as they arrive.
func _net_foe(dt: float) -> void:
	hero_speed = lerpf(hero_speed, hero.holder.position.distance_to(_hero_was) / maxf(0.001, dt), minf(1.0, dt * 10.0))
	_hero_was = hero.holder.position
	if not foe.alive() or net_decided:
		return
	if not net_to.is_empty():
		net_age += dt
		foe.guard = bool(net_to.get("g", false)) and foe.can_act()
		if foe.can_act() and not foe.cheer:
			var to := Vector3(float(net_to.get("x", 0.0)), 0, float(net_to.get("z", 0.0)))
			if int(net_to.get("mv", 0)) != 0:
				to += net_vel * minf(net_age, NET_AHEAD)
				if to.length() > WALK_R:
					to = to.normalized() * WALK_R
			var v := to - foe.holder.position
			foe.holder.position = to if v.length() > 6.0 else foe.holder.position + v * (1.0 - exp(-dt * 12.0))
			foe.holder.rotation.y = lerp_angle(foe.holder.rotation.y, float(net_to.get("ry", 0.0)), minf(1.0, dt * 12.0))
			var mv := int(net_to.get("mv", 0))
			if mv == 0 and v.length() < 0.25:
				foe.play("guard" if foe.guard else "idle")
			elif foe.guard and foe.anim != null and foe.anim.has_animation("guard"):
				foe.play("guard")
			elif mv == 2:
				foe.play("run", 1.0 if foe.anim != null and foe.anim.has_animation("run") else 1.7)
			else:
				foe.play("walk", 1.15)
	while not net_acts.is_empty():
		_net_act(net_acts.pop_front())

func _net_act(d: Dictionary) -> void:
	var a := String(d.get("a", ""))
	match a:
		"strike", "heavy", "skill1", "move":
			# his phone already paid for the move and found him free to make it
			if foe.state in ["attack", "hurt"]:
				foe.state = "free"
				foe.busy = 0.0
			foe.next_strike(String(d.get("k", "")))
			foe.energy = Fighter3D.MAX_ENERGY
			var sp: Dictionary = d.get("sp", {}) if typeof(d.get("sp")) == TYPE_DICTIONARY else {}
			if not net_to.is_empty():
				foe.holder.rotation.y = float(net_to.get("ry", foe.holder.rotation.y))
			if a == "skill1":
				foe.lone = 0.0     # his phone knows how many discs he has
			if foe.attack("skill1" if a == "move" else a, sp):
				_used("e", a, sp)
		"arrow":
			var to: Array = d.get("to", [])
			if to.size() == 3:
				net_arrow = true
				_loose(foe, Vector3(float(to[0]), float(to[1]), float(to[2])), bool(d.get("h", false)), float(d.get("dmg", 0.0)), float(d.get("side", 0.0)), bool(d.get("st", false)))
				net_arrow = false
		"jump":
			var jd: Array = d.get("d", [0, 0])
			foe.state = "free"
			foe.busy = 0.0
			_jump_go(foe, foe_id, Vector3(float(jd[0]), 0, float(jd[1])) if jd.size() == 2 else Vector3.ZERO)
		"dash":
			_dash_from(foe, foe_id, d)
		"jump2":
			_jump2(foe, foe_id, d)
		"potion":
			stats["e"]["potions"] = int(stats["e"]["potions"]) + 1
			Sfx.play("potion_heal")
			Bits3D.rise(world, foe.holder.global_position, Color(0.4, 1.0, 0.5), 26, 0.8)
		"roll":
			if foe.roll_up(true):
				_rolled(foe)
		"slip":
			if is_instance_valid(volley.get(hero)) and volley[hero] is Frost3D and foe.alive():
				volley[hero].fell(foe)
		"mark":
			var mk: Array = d.get("to", [])
			if mk.size() == 2 and is_instance_valid(volley.get(foe)):
				volley[foe].marks.append(Vector3(float(mk[0]), 0, float(mk[1])))
		"ult":
			if has_ult(foe.id) and foe.alive():
				foe.state = "free"
				foe.busy = 0.0
				_ult_told(foe, d)
				_ult_cast(foe)

## The server closed the match: two rounds won, or the other player left or gave up.
func _on_net_end(d: Dictionary) -> void:
	if not net or over != "" or hero == null:
		return
	var win := bool(d.get("win", false))
	var reason := String(d.get("reason", ""))
	over = "win" if win else "lose"
	over_t = 0.0
	net_next = -1.0
	hero.guard = false
	if reason != "ko":
		var txt := {"left": "OPPONENT LEFT", "quit": "OPPONENT GAVE UP", "lost_connection": "CONNECTION LOST", "no_show": "OPPONENT DID NOT COME", "time": "TIME IS UP"}
		say(String(txt.get(reason, "MATCH OVER")), 2.6)
		if win and foe.alive():
			foe.hold = false
			foe.fall()
			hero.win()
	else:
		say("VICTORY" if win else "DEFEATED", 2.6)

## What the result page shows about the duel (the shape of the 2D duel's match_stats).
func match_stats() -> Dictionary:
	var out := stats.duplicate(true)
	out["secs"] = fight_t
	out["broke"] = broke
	out["rounds"] = [net_wins[0], net_wins[1]]
	for sd in ["p", "e"]:
		var f: Fighter3D = hero if sd == "p" else foe
		out[sd]["hp"] = maxi(0, int(round(f.hp)))
		out[sd]["max"] = int(round(f.max_hp))
		out[sd]["name"] = f.name()
		out[sd]["cls"] = net_cls[0 if sd == "p" else 1]
	return out

var net_cls := ["knight", "knight"]   # the two players' classes, for the result page

## dev (the two-copy Arena test): the commander walks up to the other and fights by himself.
var net_auto := false
var _auto_t := 0.0

func _net_auto(dt: float) -> Vector3:
	if _net_wait() or over != "" or not foe.alive():
		return Vector3.ZERO
	var d := foe.holder.position - hero.holder.position
	d.y = 0.0
	_auto_t -= dt
	if hero.style == "bow":
		if _auto_t <= 0.0 and hero.can_act():
			_auto_t = 1.6
			var want := atan2(-d.x, -d.z)
			yaw = want
			yaw_t = want
			act("strike")
		return Vector3.ZERO
	if d.length() > 2.3:
		return d.normalized()
	if _auto_t <= 0.0 and hero.can_act():
		_auto_t = randf_range(0.7, 1.3)
		act("skill1" if hero.energy >= Fighter3D.SKILL_COST and hero.lone <= 0.0 else ("heavy" if randf() < 0.3 else "strike"))
	return Vector3.ZERO

## Dev: `-- --battle3d saytest`: a picture of each of the duel's words (b3d_say_<name>.png).
func demo_say() -> void:
	ai_off = true
	for w in hud.SAY_ART.keys():
		banner = w
		banner_t = 5.0
		for i in 8:
			await get_tree().process_frame
		await _snap("say_" + String(hud.SAY_ART[w]), true)
	get_tree().quit()

## Dev: the rising lights of a charged skill (hero) and of a heal (foe), shot once.
func demo_rise() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	Bits3D.rise(world, hero.holder.global_position, hero.holder.get_meta("trail_color", Color(0.45, 0.75, 1.0)))
	Bits3D.rise(world, foe.holder.global_position, Color(0.4, 1.0, 0.5), 26, 0.8)
	await get_tree().create_timer(0.6).timeout
	await _snap("rise", true)
	get_tree().quit()

## Dev: each element's move effect landing on the opponent, shot from two sides.
func demo_movefx() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	foe.holder.position = Vector3(0, 0, -3.5)
	hero.holder.position = Vector3(0, 0, 1.0)
	for view in [["", Vector3.ZERO], ["_side", Vector3(7.5, 2.6, -3.0)]]:
		dev_cam = view[1]
		dev_look = Vector3(0, 2.2, -3.5) if view[0] != "" else Vector3.ZERO
		for el in ["lightning", "fire", "ice", ""]:
			await get_tree().create_timer(0.9).timeout
			Bits3D.move_fx(world, foe.holder.global_position, el, "spot")
			await get_tree().create_timer(0.28 if el == "fire" else 0.1).timeout
			await _snap("movefx_%s%s" % [el if el != "" else "plain", view[0]], true)
			if el == "ice":
				await get_tree().create_timer(0.25).timeout
				await _snap("movefx_ice2%s" % view[0], true)
	get_tree().quit()

## Dev: `-- --battle3d hero=chakram foe=saladin disc`: the thrown disc, two throws from
## behind him aimed by the camera as a player does it, then three from the side, at seven metres. Prints what each one did and when the disc was back in his hand.
func demo_disc() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	for i in 5:
		var mv: String = ["strike", "heavy", "strike", "strike", "heavy"][i]
		hero.holder.position = Vector3(0, 0, 3.5)
		foe.holder.position = Vector3(0, 0, -3.5)
		dev_cam = Vector3.ZERO
		yaw_t = 0.0
		_demo_aim("chest")
		if i > 1:
			dev_cam = Vector3(6.6, 2.0, 1.6)
			dev_look = Vector3(0, 1.1, 0.0)
			dev_aim = foe.chest()
		await get_tree().create_timer(0.4).timeout
		var was := foe.hp
		var t := 0.0
		var out := -1.0
		var back := -1.0
		act(mv)
		while hero.state == "attack" or not arrows.is_empty():
			ai_cd = 999.0
			await get_tree().process_frame
			t += get_process_delta_time()
			if i < 2 and out < 0.0:
				_demo_aim("chest")       # a player keeps the crosshair on him
			if out < 0.0 and not arrows.is_empty():
				out = t
			if out >= 0.0 and back < 0.0 and arrows.is_empty():
				back = t
		print("DISC %s: thrown at %.2f, back at %.2f, took %.0f life" % [hero.move_now, out, back, was - foe.hp])
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()

## Dev: `-- --battle3d hero=chakram foe=saladin disc skill`: the disc that stays in the enemy, bleeds
## him and breaks, then one-handed blows; then the same against a raised guard; prints the numbers.
func demo_disc_skill(save: bool) -> void:
	ai_off = true
	await get_tree().create_timer(0.8).timeout
	hud.visible = false
	for guarded in [false, true]:
		while not hero.can_act() or not arrows.is_empty():
			await get_tree().process_frame     # the last round's throw is over
		_clear_arrows()
		foe.rage = 0.0
		hero.holder.position = Vector3(0, 0, 3.0)
		foe.holder.position = Vector3(0, 0, -3.0)
		hero.face_to(foe.holder.position, 1.0, 99.0)
		foe.face_to(hero.holder.position, 1.0, 99.0)
		foe.hp = Fighter3D.MAX_HP
		foe.guard = guarded
		hero.energy = 100.0
		dev_cam = Vector3(5.4, 2.0, 0.6)
		dev_look = Vector3(0, 1.1, 0.0)
		dev_aim = foe.chest()
		await get_tree().create_timer(0.4).timeout
		hero.attack("skill1")
		var t := 0.0
		var shots := {0.9: "windup", 1.25: "fly", 1.6: "in", 4.0: "bleed", 6.9: "tremble", 7.52: "break", 7.7: "bits"}
		var struck := false
		while t < (3.0 if guarded else 21.0):
			await get_tree().process_frame
			t += get_process_delta_time()
			foe.guard = guarded
			hero.energy = 100.0
			if not stuck.is_empty() and not struck:
				struck = true
				print("STICK in at %.2f, life %.0f" % [t, foe.hp])
				dev_cam = foe.holder.position + Vector3(2.4, 1.7, 2.6)
				dev_look = foe.holder.position + Vector3(0, 1.2, 0)
			if struck and stuck.is_empty():
				struck = false
				print("STICK broke at %.2f, life %.0f, one disc for %.1f s, his energy %.0f" % [t, foe.hp, hero.lone, foe.energy])
				dev_from = t
			if dev_from > 0.0 and t > dev_from + 1.6:
				foe.hp = maxf(foe.hp, 60.0)
				dev_cam = Vector3(5.4, 2.0, 0.6)
				dev_look = Vector3(0, 1.1, 0.0)
				if hero.can_act():
					if hero.lone > 0.0:
						assert(not hero.attack("skill1"))
					hero.attack("strike")
					print("STICK then %s, left hand %s" % [hero.move_now, "empty" if hero.lone > 0.0 else "armed"])
			for k in shots.keys():
				if save and t >= k and not guarded:
					var nm: String = shots[k]
					shots.erase(k)
					await _snap("stick_" + nm, true)
		print("STICK end: life %.0f of %.0f, his own %.0f" % [foe.hp, Fighter3D.MAX_HP, hero.hp])
		if guarded:
			print("STICK guarded: life %.0f, in him %d, lone %.1f, left disc back %s" % [foe.hp, stuck.size(), hero.lone, hero.holder.get_meta("attach_shield").visible])
		dev_from = 0.0
	get_tree().quit()

var dev_from := 0.0
var dev_auto := false     # duelshow: a shooter played by the computer aims at the chest, not by the camera

## Dev: `steps`: the stick pulled back, left, right and pushed ahead, from behind him, from the
## side and from the front: he must keep facing the enemy. `steps grip`: his blows close by, at half speed.
func demo_steps(grip: bool) -> void:
	ai_off = true
	await get_tree().create_timer(0.6).timeout
	hud.visible = false
	hero.holder.rotation = Vector3(0, PI, 0)
	if grip:
		for i in 4:
			hero.holder.position = Vector3(0, 0, 1.1)
			foe.holder.position = Vector3(0, 0, -1.1)
			dev_cam = [Vector3(2.9, 1.7, -0.6), Vector3(-2.9, 1.7, -0.6), Vector3(2.6, 1.9, -1.2), Vector3(-3.3, 1.8, -0.4)][i]
			dev_look = Vector3(0, 1.25, 0.6)
			await get_tree().create_timer(0.7).timeout
			Engine.time_scale = 0.5
			hero.alt = i == 0
			hero.energy = Fighter3D.MAX_ENERGY
			hero.attack(["strike", "strike", "heavy", "skill1"][i])
			while hero.state == "attack":
				await get_tree().process_frame
			Engine.time_scale = 1.0
		get_tree().quit()
		return
	for view in 3:
		hero.holder.position = Vector3(0, 0, 2.0)
		foe.holder.position = Vector3(0, 0, -2.0)
		yaw_t = 0.0
		for go in [[Vector2(0, 1), 1.3], [Vector2(-1, 0), 1.5], [Vector2(1, 0), 1.5], [Vector2(0, -1), 0.7], [Vector2.ZERO, 0.4]]:
			var t := 0.0
			var turned := 0.0
			var seen := {}
			while t < float(go[1]):
				stick_vec = go[0]
				if view == 1:
					dev_cam = hero.holder.position + Vector3(4.2, 1.7, -1.6)
					dev_look = hero.holder.position + Vector3(0, 1.0, -0.4)
				if view == 2:            # from the front, past the enemy
					dev_cam = Vector3(1.6, 1.5, -2.3)
					dev_look = hero.holder.position * Vector3(0.6, 0, 1) + Vector3(0, 0.95, 0)
				await get_tree().process_frame
				t += get_process_delta_time()
				seen[hero.cur] = true
				turned = maxf(turned, rad_to_deg(hero.forward().angle_to((foe.holder.position - hero.holder.position).normalized())))
			print("STEPS stick %s: plays %s, turned away from the enemy at most %.0f degrees" % [go[0], seen.keys(), turned])
	get_tree().quit()

## Dev: `-- --battle3d hero=war_scythe foe=saladin hook`: the pull of the hooked blade, in the
## game's own view, then from the side at half speed, then through a raised guard.
func demo_hook() -> void:
	ai_off = true
	await get_tree().create_timer(0.6).timeout
	hero.holder.rotation = Vector3(0, PI, 0)
	hud.visible = false
	for view in 4:
		hero.holder.position = Vector3(0, 0, 1.8)
		foe.holder.position = Vector3(0, 0, -1.8)
		yaw_t = 0.0
		dev_cam = [Vector3.ZERO, Vector3(4.3, 1.7, 0.3), Vector3(-3.4, 2.0, -1.6), Vector3(4.3, 1.7, 0.3)][view]
		dev_look = Vector3(0, 1.1, 0.1)
		await get_tree().create_timer(0.5).timeout
		foe.guard = view == 3
		foe.hp = foe.max_hp
		Engine.time_scale = 1.0 if view == 0 else 0.5
		var from := foe.holder.position.z
		var near := 9.0
		act("heavy")
		while hero.state == "attack":
			foe.guard = view == 3 and foe.can_act()
			near = minf(near, hero.holder.position.distance_to(foe.holder.position))
			await get_tree().process_frame
		Engine.time_scale = 1.0
		print("HOOK view %d: he came %.2f m, nearest %.2f m, lost %.1f life, open %.2f s more" % [view, foe.holder.position.z - from, near, foe.max_hp - foe.hp, foe.busy])
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()

## Dev: real sword blows on the opponent (light then heavy), at game speed then slowed, to
## see the hit star where the blade lands.
func demo_starhit() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	hero.holder.position = Vector3(0, 0, 0.1)
	hero.holder.rotation = Vector3.ZERO
	foe.holder.position = Vector3(0, 0, 0.1 - Fighter3D.stand(hero, foe))
	dev_cam = Vector3(4.6, 1.7, -1.2)
	dev_look = Vector3(0, 1.15, -1.2)
	if "quarter" in OS.get_cmdline_user_args():
		# over the shoulder, as in a fight, but far enough aside to see the blow
		dev_cam = Vector3(2.7, 2.1, 1.9)
		dev_look = Vector3(0, 1.0, -1.3)
	for slow in [1.0]:
		Engine.time_scale = slow
		for mv in ["strike", "block1", "heavy", "block", "kill"]:
			while not hero.can_act() or not foe.can_act():
				ai_cd = 999.0
				await get_tree().process_frame
			if foe.state == "dead":
				break
			foe.hp = Fighter3D.MAX_HP if mv != "kill" else 5.0
			foe.steady = 0.0
			foe.guard = mv.begins_with("block")
			if mv == "block1":
				mv = "strike"
			if mv == "block" or mv == "kill":
				mv = "heavy"
			hero.holder.position = Vector3(0, 0, 0.1)
			foe.holder.position = Vector3(0, 0, 0.1 - Fighter3D.stand(hero, foe))
			await get_tree().create_timer(0.3 * slow).timeout
			act(mv)
			while hero.state == "attack":
				ai_cd = 999.0
				await get_tree().process_frame
			await get_tree().create_timer(0.5 * slow).timeout
	Engine.time_scale = 1.0
	print("STARHIT hits=", hits)
	get_tree().quit()

## Dev: every self-made hit version side by side, slowed: sword, spear, heavy, arrow,
## armour sparks and the wind, first full, then the light versions.
func demo_fxset() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	hero.holder.position = Vector3(0, 0, 11.0)
	foe.holder.position = Vector3(9, 0, -9)
	dev_cam = Vector3(0, 1.7, 4.3)
	dev_look = Vector3(0, 1.3, 0)
	var col := Color(1.0, 0.72, 0.35)
	Engine.time_scale = 0.3
	for l in [false, true]:
		Bits3D.lite = l
		for rep in 2:
			await get_tree().create_timer(0.25).timeout
			var x := -2.7
			for shape in ["sword", "spear", "heavy", "arrow"]:
				Bits3D.star(world, Vector3(x, 1.3, 0), Vector3(0.5, 0, 1), col, 0.6 if shape == "arrow" else 1.0, Vector3.DOWN, false, shape)
				x += 1.8
		for rep in 2:
			await get_tree().create_timer(0.25).timeout
			Bits3D.metal(world, Vector3(-1.5, 1.3, 0), Vector3(0.3, 0, 1), col)
			Bits3D.gale(world, Vector3(0.6, 1.2, 0), Vector3(1, 0, 0.25), col, 1.0, 1.8)
	Bits3D.lite = false
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.6).timeout
	get_tree().quit()

## Dev: the solid hit star (Bits3D.star) on the opponent's chest, at game speed then slowed.
func demo_star() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	hero.holder.position = Vector3(0, 0, 1.2)
	foe.holder.position = Vector3(0, 0, -1.0)
	dev_cam = Vector3(4.2, 1.9, 0.6)
	dev_look = Vector3(0, 1.3, -0.6)
	var at := foe.holder.global_position + Vector3(0, 1.35, 0.35)
	for slow in [1.0, 0.25]:
		Engine.time_scale = slow
		for c in [Color(1.0, 0.72, 0.35), Color(0.35, 0.9, 1.0), Color(1.0, 0.3, 0.25)]:
			await get_tree().create_timer(0.6 * slow).timeout
			Bits3D.star(world, at, Vector3(0, 0.2, 1), c, 1.0)
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.6).timeout
	get_tree().quit()

## Dev: the Vanish dash (Dash3D) three times in a row, from behind his shoulder, then from
## the side. Record with --write-movie.
func demo_dash(view := "both") -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	foe.holder.position = Vector3(9, 0, -9)
	for v in (["back", "side"] if view == "both" else [view]):
		hero.holder.position = Vector3(0, 0, 7.5)
		hero.holder.rotation = Vector3.ZERO
		if hero.forward().dot(Vector3(0, 0, -1)) < 0.0:
			hero.holder.rotation.y = PI
		# from behind: the game's own camera, which follows him
		dev_cam = Vector3.ZERO if v == "back" else Vector3(8.0, 2.2, 0.0)
		dev_look = Vector3(0, 1.2, 0.0)
		await get_tree().create_timer(0.7).timeout
		for i in 3:
			Dash3D.start(hero, world, 5.0)
			await get_tree().create_timer(Dash3D.LEN + Dash3D.TAIL + 0.75).timeout
		await get_tree().create_timer(0.6).timeout
	get_tree().quit()

## Dev: the DASH button pressed in a real battle view (run with dash=<level>).
func demo_dashbtn() -> void:
	ai_off = true
	await get_tree().create_timer(1.2).timeout
	dash()
	await get_tree().create_timer(1.6).timeout
	get_tree().quit()

## Dev: the jump and the dash aimed at the opponent and at the wall: where he ends up.
func demo_flipsafe() -> void:
	ai_off = true
	dash_lvl = 3
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	dev_cam = Vector3(8.5, 3.0, 1.0)
	dev_look = Vector3(0, 1.5, 1.0)
	for c in [["foe", Vector3(0, 0, 4.0), Vector3(0, 0, 0.5)], ["wall", Vector3(0, 0, -WALK_R + 1.5), Vector3(9, 0, 9)]]:
		for how in ["jump2", "dash"]:
			foe.holder.position = c[2]
			hero.holder.position = c[1]
			dash_cd = 0.0
			await get_tree().create_timer(0.5).timeout
			if how == "jump2":
				hero.jump(Vector3(0, 0, -1))
				_jump_fx(hero, char_id)
				while not hero.airborne() or 1.0 - hero.busy / hero.jump_all < 0.48:
					await get_tree().process_frame
				_jump2(hero, char_id, {"d": [0, -1]})
			else:
				hero.holder.rotation.y = PI if hero.forward().z > 0.0 else hero.holder.rotation.y
				_dash_go(hero, char_id, Vector3(0, 0, -1), Dash3D.FAR)
			await get_tree().create_timer(Flip3D.LEN + 0.8).timeout
			var hp := hero.holder.position
			print("SAFE %s %s: from centre %.2f (limit %.1f), from the opponent %.2f (limit %.1f), height %.2f, state %s" % [c[0], how, Vector2(hp.x, hp.z).length(), WALK_R, hp.distance_to(foe.holder.position), Fighter3D.BODY, hp.y, hero.state])
	get_tree().quit()

## Dev: a shooter's second jump (the roll, then the draw and the arrow in the air).
## The shooters have no jump clip yet, so the first jump is faked here.
func demo_bowflip() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	hero.holder.position = Vector3(0, 0, 4.0)
	hero.holder.rotation = Vector3.ZERO
	if hero.forward().dot(Vector3(0, 0, -1)) < 0.0:
		hero.holder.rotation.y = PI
	foe.holder.position = Vector3(0, 0, -5.0)
	dev_cam = Vector3(8.0, 2.6, 1.0)
	dev_look = Vector3(0, 1.9, 0.0)
	var was := foe.hp
	await get_tree().create_timer(0.6).timeout
	# a plain jump first (code-made when he has no jump clip), then a jump with the second press
	var top := 0.0
	print("BOWFLIP can_jump=", can_jump(), " own clip=", hero.anim.has_animation("jump"))
	jump()
	while hero.state == "jump":
		top = maxf(top, hero.holder.position.y)
		await get_tree().process_frame
	print("BOWFLIP plain jump top=%.2f end y=%.2f state=%s" % [top, hero.holder.position.y, hero.state])
	await get_tree().create_timer(0.5).timeout
	jump()
	while hero.state == "jump" and 1.0 - hero.busy / maxf(0.01, hero.jump_all) < 0.5:
		await get_tree().process_frame
	jump()
	await get_tree().create_timer(Flip3D.LEN + 1.6).timeout
	print("BOWFLIP opponent life %.0f -> %.0f, arrows in flight %d, state %s" % [was, foe.hp, arrows.size(), hero.state])
	get_tree().quit()

## Dev: the double jump in the four directions against the opponent (forward, to his
## right, to his left, backwards). view "game" = the game's own camera.
func demo_dirs(view := "side") -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	if view != "game":
		dev_cam = Vector3(5.5, 3.2, 6.8)
		dev_look = Vector3(0, 1.5, -0.3)
	for c in [["forward", Vector3(0, 0, -1)], ["right", Vector3(-1, 0, 0)], ["left", Vector3(1, 0, 0)], ["back", Vector3(0, 0, 1)]]:
		foe.holder.position = Vector3(0, 0, -4.5 if c[0] == "forward" else -2.3)
		foe.hp = foe.max_hp
		hero.holder.position = Vector3(0, 0, 2.0 if c[0] == "forward" else 0.0)
		hero.holder.rotation.y = 0.0
		if hero.forward().z > 0.0:
			hero.holder.rotation.y = PI
		await get_tree().create_timer(0.7).timeout
		var at0 := hero.holder.position
		_jump_go(hero, char_id, c[1])
		while hero.state == "jump" and 1.0 - hero.busy / maxf(0.01, hero.jump_all) < 0.48:
			await get_tree().process_frame
		_jump2(hero, char_id, {"d": [c[1].x, c[1].z]})
		var w: Array = [hero_flip.kind if hero_flip != null else "?"]
		await get_tree().create_timer(Flip3D.LEN + 1.0).timeout
		var hp := hero.holder.position
		var to := (foe.holder.position - hp).normalized()
		print("DIRS %s: kind at the second press %s, moved %.2f, apart %.2f, faces opponent %.2f, height %.2f, state %s, opponent life %.0f/%.0f" % [c[0], w[0], hp.distance_to(at0), hp.distance_to(foe.holder.position), hero.forward().dot(to), hp.y, hero.state, foe.hp, foe.max_hp])
	get_tree().quit()

## Dev: the computer opponent left to himself with the player standing far off:
## does he dash in and leap with the second jump?
func demo_aimoves() -> void:
	await get_tree().create_timer(1.0).timeout
	dev_cam = Vector3(9.5, 3.2, 0.0)
	dev_look = Vector3(0, 1.4, 0.0)
	hero.holder.position = Vector3(0, 0, 6.0)
	foe.holder.position = Vector3(0, 0, -5.0)
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	ai_mv["dash"] = 0.0
	ai_mv["jump"] = 0.0
	var seen := {}
	var t := 0.0
	while t < 9.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		hero.holder.position = Vector3(0, 0, 6.0)
		for ch in world.get_children():
			if ch is Dash3D and not seen.has("dash"):
				seen["dash"] = snappedf(t, 0.1)
			if ch is Flip3D and not seen.has("flip"):
				seen["flip"] = snappedf(t, 0.1)
		if seen.has("flip") and not seen.has("stop"):
			seen["stop"] = t
		if seen.has("stop") and t - float(seen["stop"]) > 2.0:
			break
	print("AIMOVES ", seen, " hero life left ", hero.hp, " apart ", snappedf(hero.holder.position.distance_to(foe.holder.position), 0.01))
	get_tree().quit()

## Dev: `-- --battle3d hero=baybars foe=saladin duelshow [seed=N] [film=<folder>]`: one whole
## duel, both played by the computer, from the first step to the win move. film= also saves
## every frame of a second camera that stands still at the side of the arena (f_00001.jpg ...),
## so with --write-movie the same duel is filmed from behind the commander and from the side
## (near: the side camera stays close and goes along with them).
func demo_duelshow(sd: int, film := "") -> void:
	ult_auto = true
	seed(sd)
	dev_auto = true
	var side: SubViewport = null
	var scam := Camera3D.new()
	if film != "":
		DirAccess.make_dir_recursive_absolute(film)
		side = SubViewport.new()
		side.size = Vector2i(1280, 720)
		side.world_3d = vp.find_world_3d()
		side.msaa_3d = Viewport.MSAA_2X
		side.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(side)
		side.add_child(scam)
		scam.fov = 47.0
		scam.position = Vector3(9.4, 2.9, 0.0)
		scam.look_at(Vector3(0, 0.9, 0.0), Vector3.UP)
		scam.make_current()
		var n := [0]
		RenderingServer.frame_post_draw.connect(func():
			n[0] += 1
			side.get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [film, n[0]], 0.92))
	var mv := {"dash": 99.0, "jump": 99.0, "flip": false, "side": 1.0}
	var cd := 0.4
	var block := 0.0
	var away := 7.0      # until he next springs back and leaps in again
	var leap := false
	var wide := 0.0
	var t := 0.0
	while over == "" and t < 100.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		cd -= dt
		block -= dt
		away -= dt
		wide = maxf(wide, hero.holder.position.length())
		if side != null and "near" in OS.get_cmdline_user_args():
			# the side camera close by, going along with the two of them
			var mid := (hero.holder.position + foe.holder.position) * 0.5
			var off := clampf(hero.holder.position.distance_to(foe.holder.position) * 0.75 + 2.6, 4.6, 8.5)
			scam.position = scam.position.lerp(Vector3(mid.x + off, 1.9, mid.z), minf(1.0, dt * 3.0))
			scam.look_at(Vector3(scam.position.x - off, 1.15, scam.position.z), Vector3.UP)
		var to: Vector3 = foe.holder.position - hero.holder.position
		to.y = 0
		var dist := to.length()
		if hero.style == "bow":     # a shooter's camera does not follow the enemy by itself
			yaw_t = yaw + angle_difference(yaw, atan2(-to.x, -to.z)) * minf(1.0, dt * 5.0)
			yaw = yaw_t
		var near: bool = foe.state == "attack" and foe.ev_p < 0.2 and dist < Fighter3D.REACH + 0.4
		if near and block <= 0.0 and hero.can_act() and randf() < dt * 9.0:
			block = 0.7
		if hero.hp < hero.max_hp * 0.45:
			drink()
		set_guard(block > 0.0)
		stick_vec = Vector2.ZERO
		if hero.guard or _bot_moves(hero, char_id, mv, foe, dt) or not hero.can_act():
			continue
		if away < 0.0:
			away = randf_range(9.0, 13.0)
			leap = true
			# back or aside, whichever keeps the duel near the middle of the arena
			var out := -to.normalized()
			for a in [1.2, -1.2]:
				var o2 := (-to.normalized()).rotated(Vector3.UP, a)
				if (hero.holder.position + o2 * 3.6).length() < (hero.holder.position + out * 3.6).length():
					out = o2
			if _dash_go(hero, char_id, out, 3.6) > 0.0:
				bot_used["dash"] += 1
			continue
		if leap and dist > 3.4 and dist < 7.0:
			leap = false
			if _jump_go(hero, char_id, to.normalized()):
				mv["flip"] = true
				bot_used["jump"] += 1
				continue
		var go := to.normalized()
		var shooter := hero.style == "bow"
		if dist <= (8.5 if shooter else maxf(2.1, Fighter3D.stand(hero, foe) + 0.2)):
			go = go.cross(Vector3.UP) * float(mv["side"]) * 0.45 - (go * 0.8 if shooter and dist < 5.0 else Vector3.ZERO)
			hero.face_to(foe.holder.position, dt, 10.0)
			if cd <= 0.0:
				cd = randf_range(0.15, 0.6)
				if randf() < 0.3:
					mv["side"] = -float(mv["side"])
				if hero.energy >= Fighter3D.SKILL_COST and randf() < 0.75:
					act("m%d" % (randi() % 2) if not move(0).is_empty() else "skill1")
				else:
					act("heavy" if randf() < 0.35 else "strike")
				continue
		var loc := go.rotated(Vector3.UP, -yaw)
		stick_vec = Vector2(loc.x, loc.z)
	stick_vec = Vector2.ZERO
	set_guard(false)
	print("DUELSHOW over=%s t=%.1f life %.0f / %.0f hits=%s blocks=%s moves=%s ults=%s farthest from the middle %.1f" % [over, t, hero.hp, foe.hp, hits, blocks, bot_used, ult_count, wide])
	await get_tree().create_timer(_end_wait() + 0.6).timeout
	get_tree().quit()

## Dev: the second jump coming down beside the opponent: the chop lands.
func demo_fliphit() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	dev_cam = Vector3(7.5, 2.6, -1.0)
	dev_look = Vector3(0, 1.6, -1.0)
	hero.holder.position = Vector3(0, 0, 4.0)
	hero.holder.rotation = Vector3.ZERO
	foe.holder.position = Vector3(0, 0, -2.6)
	foe.holder.rotation.y = 0.0
	var was := foe.hp
	await get_tree().create_timer(0.7).timeout
	hero.jump(Vector3(0, 0, -1))
	_jump_fx(hero, char_id)
	while not hero.airborne() or 1.0 - hero.busy / hero.jump_all < 0.48:
		await get_tree().process_frame
	_jump2(hero, char_id, {"d": [0, -1]})
	await get_tree().create_timer(Flip3D.LEN + 1.3).timeout
	print("FLIPHIT opponent life %.0f -> %.0f, apart %.2f" % [was, foe.hp, hero.holder.position.distance_to(foe.holder.position)])
	get_tree().quit()

## Dev: the second jump with its somersault (Flip3D), from the side then from behind.
func demo_flip(view := "both") -> void:
	ai_off = true
	if not can_jump():
		print("NOJUMP ", char_id, " has no jump clip")
		get_tree().quit()
		return
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	foe.holder.position = Vector3(9, 0, -9)
	for v in (["side", "back"] if view == "both" else [view]):
		hero.holder.position = Vector3(0, 0, 4.0)
		hero.holder.rotation = Vector3.ZERO
		dev_cam = Vector3.ZERO if v == "back" else Vector3(6.2, 2.2, 1.6)
		dev_look = Vector3(0, 1.9, 1.6)
		await get_tree().create_timer(0.7).timeout
		for i in 2:
			hero.jump(Vector3(0, 0, -1))
			_jump_fx(hero, char_id)
			while not hero.airborne() or 1.0 - hero.busy / hero.jump_all < 0.48:
				await get_tree().process_frame
			_jump2(hero, char_id, {"d": [0, -1]})
			await get_tree().create_timer(Flip3D.LEN + 0.9).timeout
			hero.holder.position = Vector3(0, 0, 4.0)
		await get_tree().create_timer(0.4).timeout
	get_tree().quit()

## Dev: the leap and two ground slams (Slam3D) on the hero, at game speed then slowly.
func demo_slam(view := "side") -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = view == "game"
	for sp in ([1.0] if view == "game" else [1.0, 0.4]):
		hero.holder.position = Vector3(0, 0, 0)
		hero.holder.rotation = Vector3.ZERO
		foe.holder.position = Vector3(0.9, 0, 3.9)     # near the first blow
		foe.holder.rotation = Vector3(0, PI, 0)
		if view != "game":
			dev_cam = Vector3(0.2, 5.5, 4.8) if view == "top" else (Vector3(3.3, 1.3, 2.2) if view == "near" else Vector3(5.3, 2.2, 2.0))
			dev_look = Vector3(0, 0.6, 2.0) if view == "near" else Vector3(0, 1.45, 2.0)
		await get_tree().create_timer(0.6).timeout
		var hp0: float = foe.hp
		var sl := slam(hero, Vector3(0, 0, 1))
		sl.on_end = func(_at: Vector3) -> void:
			print("SLAM ended; opponent lost ", hp0 - foe.hp, " and stands at ", foe.holder.position)
		if sp < 1.0:
			Engine.time_scale = sp
		await get_tree().create_timer(Slam3D.total() + 1.6).timeout
		Engine.time_scale = 1.0
	print("SLAM done")
	get_tree().quit()

## Dev: the Earth Ripper combo (Combo3D) on the hero, filmed from the side then from the
## front. Record with --write-movie. `view` = side / front / both.
func demo_combo(view := "both") -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	for v in (["side", "front"] if view == "both" else [view]):
		hero.holder.position = Vector3(0, 0, 2.2)
		hero.holder.rotation = Vector3.ZERO
		foe.holder.position = Vector3(0, 0, -2.2)
		if hero.forward().dot(foe.holder.position - hero.holder.position) < 0.0:
			hero.holder.rotation.y = PI
		hud.visible = false
		foe.hp = foe.max_hp
		dev_cam = Vector3(7.4, 2.5, 0.0) if v == "side" else Vector3(3.4, 2.6, -7.6)
		dev_look = Vector3(0, 1.7, 0.0)
		await get_tree().create_timer(0.5).timeout
		var c := Combo3D.start(hero, world, 4.4)
		c.on_hit = func(stage: String, _at: Vector3):
			foe.steady = 0.0
			foe.take(14.0 if stage == "rip" else 30.0, hero)
		await get_tree().create_timer(Combo3D.LEN + 3.4).timeout
	get_tree().quit()

## Dev: the passives by numbers (blows straight into take()), and a move's wait.
func demo_pas() -> void:
	ai_off = true
	await get_tree().create_timer(0.8).timeout
	foe.holder.position = Vector3(0, 0, -2)
	var out := []
	hero.pas = clean_pas({"first_hit": 100, "every3": 50, "leech": 8, "bogus": 5, "dr": 99})
	out.append("clean=%s" % str(hero.pas))
	hero.hp = 100.0
	for i in 3:
		var h0 := foe.hp
		foe.steady = 9.0
		foe.take(10.0, hero)
		out.append("blow%d=%.1f" % [i + 1, h0 - foe.hp])
	out.append("leech_hp=%.1f" % hero.hp)
	foe.pas = {"thorns": 10.0}
	foe.take(10.0, hero)
	out.append("thorns_hp=%.1f" % hero.hp)
	foe.pas = {}
	hero.pas = {"first_taken": 60.0, "dr": 8.0}
	hero.hp = 160.0
	hero.steady = 9.0
	hero.take(10.0, foe)
	hero.take(10.0, foe)
	out.append("taken=%.2f" % (160.0 - hero.hp))
	hero.pas = {"crit": 100.0}
	hero.energy = 100.0
	await get_tree().create_timer(0.3).timeout
	act("m1")
	out.append("cd=%.1f blocked_again=%s" % [move_cd[1], str(move_cd[1] > 0.0)])
	await get_tree().create_timer(0.9).timeout
	await _snap("pas_cd", true)
	print("B3D PAS ", " ".join(out))
	get_tree().quit()

## Dev: a World Boss fight: the giant, the shared bar, the damage count and the clock's end.
func demo_boss() -> void:
	await get_tree().create_timer(1.2).timeout
	await _snap("boss_start", true)
	hero.holder.position = Vector3(0, 0, 1.6)
	foe.holder.position = Vector3(0, 0, -1.6)
	ai_off = true
	for i in 4:
		act("strike")
		await get_tree().create_timer(0.9).timeout
	await _snap("boss_fight", true)
	var mid := boss_score()
	# the slam: once standing in the circle, once walked out of it
	var h0 := hero.hp
	slam_cd = 0.0
	await get_tree().create_timer(1.0).timeout
	await _snap("boss_slam", true)
	await get_tree().create_timer(0.62).timeout
	await _snap("boss_rocks", true)
	await get_tree().create_timer(0.3).timeout
	var caught := slam_hit
	var lost := h0 - hero.hp
	slam_cd = 0.0
	# wait for the next circle to appear, then walk out of it
	for i in 80:
		if slam_t >= 0.0:
			break
		await get_tree().create_timer(0.1).timeout
	hero.holder.position += Vector3(4.5, 0, 0)
	await get_tree().create_timer(1.8).timeout
	boss_clock = BOSS_RAGE_T
	await get_tree().create_timer(0.32).timeout
	await _snap("boss_rage", true)
	print("B3D SLAM rage=%s caught=%s lost=%.1f (each landing prints its own line)" % [str(boss_rage), str(caught), lost])
	boss_clock = 0.4
	await get_tree().create_timer(1.2).timeout
	await _snap("boss_time", true)
	print("B3D BOSS mid=%d score=%d over=%s bar=%.0f/%.0f" % [mid, boss_score(), over, foe.hp * boss_k, boss_max])
	get_tree().quit()

## Dev: the seats seen from high over the sand, to check where the crowd sits.
func demo_crowd() -> void:
	ai_off = true
	await get_tree().create_timer(0.8).timeout
	var i := 0
	for v in [[Vector3(0, 9.0, 6.0), Vector3(0, 6.0, -24.0)], [Vector3(-6.0, 12.0, 0.0), Vector3(22.0, 5.0, 18.0)], [Vector3(0, 30.0, 0.1), Vector3(0, 0, 0)]]:
		dev_cam = v[0]
		dev_look = v[1]
		crowd_cheer = 1.0 if i == 1 else 0.0
		await get_tree().create_timer(0.3).timeout
		await _snap("crowd_%d" % i, true)
		i += 1
	get_tree().quit()


# ---------------- team battles: 2 against 2, 4 against 4 (Yahya, Dec 26) ----------------
## Stage 1: against the computer, with computer team-mates. The player is `hero`;
## `foe` is always the rival he is fighting now (the nearest one), so everything the
## duel already does (the opponent's brain, the camera lock, the two big bars) keeps
## working. Every other fighter is driven by the small brain below. A side loses when
## all its fighters are down; after TEAM_T seconds the side with more health left wins.
const TEAM_T := 180.0
var team_n := 1               # fighters a side; set before the node enters the tree
var team_ids: Array = []      # the player's team-mates' characters (filled from what exists)
var rival_ids: Array = []     # the other side's characters, the first is `foe_id`
var mates: Array = []         # Fighter3D: the player's team-mates
var rivals: Array = []        # Fighter3D: the whole other side, `foe` among them
var team_clock := TEAM_T
var bot := {}                 # Fighter3D -> {"cd": seconds to the next decision, "guard", "side"}

func team_on() -> bool:
	return team_n > 1 and not rivals.is_empty()

## No commander twice on a side, as far as the models go; with fewer models than
## places the list starts again.
static func team_pick(n: int, first: String, pool: Array) -> Array:
	var out := [first]
	var rest: Array = pool.filter(func(x): return String(x) != first)
	var i := 0
	while out.size() < n:
		out.append(String(rest[i % rest.size()]) if not rest.is_empty() else first)
		i += 1
	return out

func _team_start() -> void:
	var pool: Array = Char3D.ids().filter(func(x): return Char3D.def(String(x)).get("style", "melee") != "" and not Char3D.def(String(x)).get("soldier", false) and String(x) != "boss_viking" and not BattlePass.coming(String(x)))
	if team_ids.is_empty():
		team_ids = team_pick(team_n, char_id, pool).slice(1)
	if rival_ids.is_empty():
		rival_ids = team_pick(team_n, foe_id, pool)
	rivals = [foe]
	for i in range(1, team_n):
		var off := (float(i) - float(team_n - 1) * 0.5) * 3.4
		var m := _team_add(String(team_ids[(i - 1) % team_ids.size()]), HERO_AT + Vector3(off + 1.7, 0, 1.2), PI)
		mates.append(m)
		var r := _team_add(String(rival_ids[i % rival_ids.size()]), FOE_AT + Vector3(off + 1.7, 0, -1.2), 0.0)
		r.max_hp = foe.max_hp
		r.hp = r.max_hp
		r.power = foe.power
		rivals.append(r)
	for f in [hero] + mates:
		_team_ring(f, Color("#3d9bff"))
	for f in rivals:
		_team_ring(f, Color("#ff4a3a"))
	team_clock = TEAM_T

func _team_add(id: String, at: Vector3, face: float) -> Fighter3D:
	var f := Fighter3D.new(id, world, at, face)
	f.set_meta("char", id)
	f.on_blow = _on_blow
	f.on_shoot = _shoot
	f.on_swing = _on_swing
	f.on_skill = _on_skill
	f.on_dodge = _on_dodge
	SwordTrail3D.setup(f)
	Polish3D.rim(f.holder, f.holder.get_meta("trail_color", Color(1.0, 0.82, 0.55)))
	f.set_meta("at", at)
	f.set_meta("face", face)
	bot[f] = {"cd": randf_range(0.8, 1.8), "guard": 0.0, "side": 1.0 if randf() < 0.5 else -1.0}
	return f

## A solid coloured ring on the sand under a fighter: blue = the player's side, red = the other.
func _team_ring(f: Fighter3D, col: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.74
	tm.rings = 28
	tm.ring_segments = 6
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.6
	ring.material_override = mat
	ring.scale = Vector3(1, 0.25, 1)
	ring.position = Vector3(0, 0.04, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.holder.add_child(ring)
	f.set_meta("ring", ring)

func team_side(f: Fighter3D) -> Array:
	return rivals if f in rivals else [hero] + mates

func team_other(f: Fighter3D) -> Array:
	return ([hero] + mates) if f in rivals else rivals

func _team_near(f: Fighter3D, among: Array) -> Fighter3D:
	var best: Fighter3D = null
	var bd := 1e9
	for o in among:
		if not (o as Fighter3D).alive():
			continue
		var d: float = (o.holder.position - f.holder.position).length()
		# crowding one rival leaves the others free: a taken target counts as further away
		for mate in team_side(f):
			if mate != f and mate.alive() and mate.foe == o:
				d += 2.5
		if d < bd:
			bd = d
			best = o
	return best

## The player fights the rival nearest to him; it becomes `foe`. He keeps his rival
## until another one is clearly nearer, so the bars and the camera do not flicker.
func _team_aim() -> void:
	if over != "":
		return
	if foe.foe != hero and not _ult_locked(foe):
		foe.foe = hero
	if _ult_locked(hero):
		return      # his ultimate belongs to the one he called it on
	var want: Fighter3D = null
	var bd := 1e9
	for o in rivals:
		if not o.alive():
			continue
		var d: float = (o.holder.position - hero.holder.position).length()
		if o == foe:
			d -= 1.6
		if d < bd:
			bd = d
			want = o
	if want != null and want != foe:
		if not bot.has(foe):
			bot[foe] = {"cd": 1.0, "guard": 0.0, "side": ai_side}
		foe.guard = false
		foe = want
		hero.foe = foe
		if not _ult_locked(foe):
			foe.foe = hero
		ai_cd = maxf(ai_cd, 0.6)

func _team_tick(dt: float) -> void:
	var all: Array = [hero] + mates + rivals
	for f in mates + rivals:
		if f == foe:
			continue   # the duel's own brain moves him
		if tnet and not _t_own(f):
			_tnet_puppet(f, dt)   # another phone plays him
			f.tick(dt)
			SwordTrail3D.tick(f)
			continue
		if over == "" and f.alive() and not _net_wait():
			if _ult_locked(f):
				pass
			elif f.foe == null or not f.foe.alive() or f.foe in team_side(f):
				f.foe = _team_near(f, team_other(f))
			elif randf() < dt * 0.5:
				f.foe = _team_near(f, team_other(f))
			_team_bot(f, dt)
		elif f.alive() and not f.cheer:
			f.guard = false
			f.walk(Vector3.ZERO, dt, 0.0)
		f.tick(dt)
		SwordTrail3D.tick(f)
	# bodies are solid for everyone
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Fighter3D = all[i]
			var b: Fighter3D = all[j]
			if (a == hero and b == foe) or not a.alive() or not b.alive():
				continue
			var away: Vector3 = a.holder.position - b.holder.position
			away.y = 0
			var room := Fighter3D.gap(a, b) if a.foe == b or b.foe == a else Fighter3D.BODY
			if away.length() < room:
				var n := away.normalized() if away.length() > 0.01 else Vector3.RIGHT
				var push := (room - away.length()) * 0.5
				if away.length() >= Fighter3D.BODY:
					push *= 0.3
				a.holder.position += n * push
				b.holder.position -= n * push
	for f in all:
		if f.has_meta("ring"):
			(f.get_meta("ring") as Node3D).visible = f.alive()
		var flat := Vector2(f.holder.position.x, f.holder.position.z).limit_length(WALK_R)
		f.holder.position = Vector3(flat.x, 0, flat.y)

# ---- ultimates with four or eight on the field (Yahya, Jan 1): they must not get tangled
## 1. One at a time: who asks while another runs waits in line, and his goes off by itself.
##    The side that did not have the last one goes first.
## 2. A ring on the sand says whose it is: blue the player's side, red the other.
## 3. It belongs to the one it was called on (full damage); another rival inside the ring takes
##    half and is not thrown. Team-mates are never touched.
## 4. Who was hit by one is spared by the next for ULT_REST seconds; the next one waits for it
##    rather than being wasted on him.
## 5. He falls before the blow: it is called off (Ult3D.ended, _ult_hit).
const ULT_REST := 3.0
const ULT_NEAR := 2.6         # round the one a summoned beast falls on
const SIDE_BLUE := Color("#3d9bff")
const SIDE_RED := Color("#ff4a3a")
var ult_queue: Array = []
var ult_who: Fighter3D = null        # who has it, or had the last one
var ult_rest := {}                   # Fighter3D -> [whose ultimate hit him, until when]
var ult_clock := 0.0
var ult_from := 0.0                  # when the last one began

func ult_busy() -> bool:
	if ult_t > 0.0:
		return true
	if ult_clock - ult_from > 14.0:
		return false       # longer than any of them: the line never stands still for one
	for who in volley:
		if is_instance_valid(volley[who]):
			return true
	return false

## His ultimate is on the field: he keeps the one he called it on.
func _ult_locked(f: Fighter3D) -> bool:
	return f.foe != null and f.foe.alive() and (is_instance_valid(volley.get(f)) or (f == ult_who and ult_t > 0.0))

func _ult_line(dt: float) -> void:
	ult_clock += dt
	var all: Array = [hero] + mates + rivals
	for f: Fighter3D in all:
		_ult_pick(f)
		var asks := f.alive() and has_ult(f.id) and f.rage >= Fighter3D.MAX_RAGE and not is_instance_valid(volley.get(f))
		if tnet and not _t_own(f):
			asks = false      # his own phone says when
		if f == hero and f.ult_key != "" and not f in ult_queue:
			asks = asks and (ult_ask > 0.0 or ult_auto)
		if asks and not f in ult_queue:
			ult_queue.append(f)
		elif not asks:
			ult_queue.erase(f)
	if ult_queue.is_empty() or ult_busy():
		return
	var last: Array = team_side(ult_who) if ult_who != null else []
	for turn: bool in [false, true]:
		for f: Fighter3D in ult_queue:
			if (f in last) != turn or not f.can_act() or f.airborne() or f.aegis > 0.0 or f.foe == null or not f.foe.alive() or f.foe in team_side(f):
				continue
			var rest: Array = ult_rest.get(f.foe, [])
			if not rest.is_empty() and ult_clock + float(ult_for(f)["hit"]) < float(rest[1]):
				continue
			ult_queue.erase(f)
			_ult_cast(f)
			if tnet:
				var d := {"to": int(t_slot.get(f.foe, -1))}
				if not ult_keys(f.id).is_empty():
					d["u"] = f.ult_past[-1]
				Online.team_act(int(t_slot.get(f, t_me)), "ult", d)
			return

func _ult_spared(f: Fighter3D, victim: Fighter3D) -> bool:
	var r: Array = ult_rest.get(victim, [])
	return team_on() and not r.is_empty() and r[0] != f and ult_clock < float(r[1])

func _ult_spare(f: Fighter3D, victim: Fighter3D) -> void:
	if team_on():
		ult_rest[victim] = [f, ult_clock + ULT_REST]

## The other rivals who stand inside it take half.
func ult_splash(f: Fighter3D, at: Vector3, rad: float, mult: float) -> void:
	for o: Fighter3D in team_other(f):
		if o == f.foe or over != "" or not o.alive() or o.downed() or o.state == "cast" or _ult_spared(f, o):
			continue
		var to := o.holder.global_position - at
		to.y = 0
		if to.length() > rad:
			continue
		if o.airborne():
			_on_dodge(o)
			continue
		if o.aegis_stops(f):
			continue
		o.guard = false
		beast_blow = true
		o.take(float(Fighter3D.DMG["strike"]) * mult * 0.5, f)
		beast_blow = false
		_ult_spare(f, o)

func side_color(f: Fighter3D) -> Color:
	return SIDE_RED if f in rivals else SIDE_BLUE

## The ring under the one a summoned beast is coming for.
func _ult_ring(f: Fighter3D, victim: Fighter3D, sec: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 44
	tm.ring_segments = 5
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = side_color(f)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_method(func(k: float):
		if is_instance_valid(victim.holder):
			ring.global_position = victim.holder.global_position * Vector3(1, 0, 1) + Vector3(0, 0.06, 0)
			ring.scale = Vector3(1, 0.5, 1) * ULT_NEAR * lerpf(1.7, 1.0, k), 0.0, 1.0, sec)
	tw.tween_callback(ring.queue_free)

## One computer fighter: walks to his target, strikes, sometimes guards or circles.
func _team_bot(f: Fighter3D, dt: float) -> void:
	var t: Fighter3D = f.foe
	var st: Dictionary = bot[f]
	st["guard"] = maxf(0.0, float(st["guard"]) - dt)
	f.guard = float(st["guard"]) > 0.0
	if t == null:
		f.walk(Vector3.ZERO, dt, 0.0)
		return
	var to := t.holder.position - f.holder.position
	to.y = 0
	var dist := to.length()
	if f.state == "attack" and f.style == "bow":
		f.face_to(t.holder.position, dt, 14.0)
	# the dash and the double jump (not yet when phones share the battle: a bot's
	# moves are not sent to the other phones)
	if not tnet and _bot_moves(f, String(f.get_meta("char", "")), st, t, dt):
		return
	if not f.can_act():
		return
	f.face_to(t.holder.position, dt)
	var n := to.normalized()
	var side := n.cross(Vector3.UP) * float(st["side"])
	st["cd"] = float(st["cd"]) - dt
	if f.style == "bow":
		if float(st["cd"]) <= 0.0:
			st["cd"] = randf_range(1.5, 2.6)
			if randf() < 0.85:
				f.attack("heavy" if randf() < 0.2 else "strike")
			else:
				st["side"] = -float(st["side"])
		elif dist < 6.0:
			f.walk(-n * 0.8 + side * 0.4, dt, FOE_SPEED, false)
		elif dist > 12.0:
			f.walk(n, dt, FOE_SPEED, false)
		else:
			f.walk(side * 0.5, dt, FOE_SPEED, false)
		return
	if t.state == "attack" and t.foe == f and t.ev_p < 0.15 and dist < Fighter3D.REACH + 0.4 and float(st["guard"]) <= 0.0 and randf() < 0.25 * dt * 20.0:
		st["guard"] = 0.8
	if dist > Fighter3D.stand(f, t) + 0.1:
		f.walk(n, dt, FOE_SPEED, false)
		return
	if float(st["cd"]) <= 0.0:
		st["cd"] = randf_range(1.0, 2.1)
		var r := randf()
		if f.energy >= Fighter3D.SKILL_COST and r < 0.6 and f.attack("skill1"):
			pass
		elif r < 0.62:
			f.attack("strike")
		elif r < 0.82:
			f.attack("heavy")
		elif r < 0.92:
			st["guard"] = 0.9
		else:
			st["side"] = -float(st["side"])
		return
	f.walk(side * 0.5, dt, FOE_SPEED, false)

func team_left(side: Array) -> int:
	var n := 0
	for f in side:
		if f.alive():
			n += 1
	return n

func team_health(side: Array) -> float:
	var h := 0.0
	for f in side:
		h += maxf(0.0, f.hp) / f.max_hp
	return h / maxf(1.0, float(side.size()))

## Who the camera follows: the player, or a team-mate still standing once he is down.
func _cam_who() -> Fighter3D:
	if hero.alive() or not team_on() or over != "":
		return hero
	for m in mates:
		if m.alive():
			return m
	return hero

func _team_end(dt: float) -> void:
	if over != "":
		return
	var mine: Array = [hero] + mates
	team_clock = maxf(0.0, team_clock - dt)
	var a := team_left(mine)
	var b := team_left(rivals)
	if a > 0 and b > 0 and team_clock > 0.0:
		return
	var won := b == 0 if (a == 0 or b == 0) else team_health(mine) >= team_health(rivals)
	if a > 0 and b > 0:
		say("TIME!", 2.0)
		Sfx.play("gong")
	over = "win" if won else "lose"
	over_t = 0.0
	hero.guard = false
	for f in (mine if won else rivals):
		if f.alive():
			f.guard = false
			f.win()
	if won:
		_later(0.5, func(): Sfx.play("roar"))
	Sfx.play("win" if won else "lose")

## Dev: -- --battle3d team=2 teamtest : the computer plays every fighter, fast, and
## the result is printed.
func demo_team() -> void:
	await get_tree().create_timer(1.5).timeout
	await _snap("team_start", true)
	net_auto = false
	var t := 0.0
	var shot := false
	Engine.time_scale = 3.0
	while over == "" and t < 240.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		# the player's fighter is played for him: walk at his rival and strike
		if hero.alive() and foe.alive():
			var d := foe.holder.position - hero.holder.position
			d.y = 0
			if d.length() > 2.2:
				hero.holder.position += d.normalized() * 1.2
			hero.face_to(foe.holder.position, 1.0, 20.0)
			act("strike")
		if not shot and t >= 6.0:
			shot = true
			Engine.time_scale = 1.0
			await _snap("team_fight", true)
			Engine.time_scale = 3.0
		if t >= 40.0 and team_clock > 6.0:
			team_clock = 6.0   # the clock decides, so the run always ends
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.5).timeout
	await _snap("team_end", true)
	print("B3D TEAM n=%d over=%s mine=%d/%d rivals=%d/%d clock=%.0f ids=%s vs %s" % [team_n, over, team_left([hero] + mates), team_n, team_left(rivals), team_n, team_clock, str([char_id] + team_ids), str(rival_ids)])
	print("B3D TEAM bot moves ", bot_used)
	get_tree().quit()

## Dev: -- --battle3d team=2 teamult : all four are full of rage at once and the rules of the
## line are checked: one at a time, half for the second rival, nothing for a team-mate.
func demo_team_ult() -> void:
	await get_tree().create_timer(0.9).timeout
	ai_off = true
	ult_auto = true
	var all: Array = [hero] + mates + rivals
	var spots := [Vector3(0, 0, 0.1), Vector3(1.9, 0, -3.4), Vector3(0, 0, -4.5), Vector3(-1.5, 0, -4.6)]
	for i in 4:
		(all[i] as Fighter3D).holder.position = spots[i]
		bot[all[i]] = {"cd": 99.0, "guard": 0.0, "side": 1.0}
		all[i].max_hp *= 4.0
		all[i].hp = all[i].max_hp
		all[i].rage = Fighter3D.MAX_RAGE
	var seen := 0
	var both := 0
	var t := 0.0
	var hp := all.map(func(f): return f.hp)
	while over == "" and t < 34.0 and (seen < 4 or ult_busy()):
		await get_tree().process_frame
		t += get_process_delta_time()
		for f in all:
			if bot.has(f):
				bot[f]["cd"] = 99.0
		# the second rival keeps beside the first, and the player's mate too
		rivals[1].holder.position = rivals[0].holder.position + Vector3(-1.4, 0, 0)
		mates[0].holder.position = rivals[0].holder.position + Vector3(1.4, 0, 0.4)
		var up := 0
		for who in volley:
			up += int(is_instance_valid(volley[who]))
		both += int(up > 1)
		if ult_count > seen:
			seen = ult_count
			print("B3D LINE %.1f s: %s on %s, waiting %s" % [t, ult_who.id, ult_who.foe.id, str(ult_queue.map(func(f): return f.id))])
		if int(t) != int(t - get_process_delta_time()) and "why" in OS.get_cmdline_user_args():
			print("B3D LINE     %.0f ult_t %.1f %s %s" % [t, ult_t, str(volley.values().filter(func(v): return is_instance_valid(v)).map(func(v): return [v.u.get("sign"), v.get("crew").size() if v.get("crew") != null else -1, v.get("fixed"), v.get("phase"), v.get("clock")])), str(all.map(func(f): return [f.state, f.can_act(), int(f.rage), f.foe.id]))])
		for i in 4:
			if all[i].hp < hp[i] - 0.5:
				print("B3D LINE   %.1f s: %s loses %d (by %s)" % [t, all[i].id, int(hp[i] - all[i].hp), ult_who.id])
			hp[i] = all[i].hp
	print("B3D LINE end casts=%d two_at_once=%d" % [ult_count, both])
	get_tree().quit()

# ================= team rooms: real players (Dec 26) =================
## A team battle played in a server room. Every phone builds all the fighters, by their
## place in the room. A phone OWNS its player's commander, and the host phone also owns
## the computer fighters: it moves them, counts their life and says when they fall. All
## other fighters are puppets here: they glide to where their own phone says they are,
## repeat the attacks it reports, and take their life from it. A puppet's blow that
## lands on a fighter this phone owns counts here, as in the online duel. The server
## ends the battle (a side all down, or the clock) and its word is the result.
var tnet := false
var t_room := {}             # the server's "team_match": slots, you, host, seed, time
var t_go := false
var t_me := 0                # my place in the room
var t_by: Array = []         # place -> Fighter3D
var t_slot := {}             # Fighter3D -> place
var t_to := {}               # place -> the last state from its phone
var t_age := {}              # place -> seconds since that state
var t_vel := {}              # place -> where he was heading
var t_acts := {}             # place -> acts waiting to be played
var t_atk := {}              # Fighter3D -> attacks already told
var t_was := {}              # Fighter3D -> where he stood last frame
var t_down := {}             # place -> his fall was told / heard
var t_time_at := 0.0
var t_go_ms := 0

func _t_host() -> bool:
	return int(t_room.get("host", -1)) == t_me

func _t_bot(place: int) -> bool:
	var sl: Array = t_room.get("slots", [])
	return place >= 0 and place < sl.size() and bool(sl[place].get("bot", false))

## Does this phone play him?
func _t_own(f: Fighter3D) -> bool:
	if not tnet or f == hero:
		return true
	return _t_host() and _t_bot(int(t_slot.get(f, -1)))

## Where a place stands when the battle opens: side 0 at the player's gate of the duel,
## side 1 at the other, so every phone sees the same arena.
func _t_spot(place: int) -> Array:
	var side := 0 if place < team_n else 1
	var i := place % team_n
	var off := (float(i) - float(team_n - 1) * 0.5) * 3.4
	return [(HERO_AT if side == 0 else FOE_AT) + Vector3(off, 0, 0), PI if side == 0 else 0.0]

func _tnet_begin() -> void:
	t_me = int(t_room.get("you", 0))
	var my_side := 0 if t_me < team_n else 1
	t_by.resize(team_n * 2)
	var mi := 0
	var ri := 0
	for place in team_n * 2:
		var f: Fighter3D
		if place == t_me:
			f = hero
		elif (0 if place < team_n else 1) == my_side:
			f = mates[mi]
			mi += 1
		else:
			f = rivals[ri]
			ri += 1
		t_by[place] = f
		t_slot[f] = place
		var sp := _t_spot(place)
		f.set_meta("at", sp[0])
		f.set_meta("face", sp[1])
		f.reset(sp[0], sp[1])
		# free play: everyone has the same life and strength
		f.max_hp = Fighter3D.MAX_HP
		f.hp = f.max_hp
		f.power = 1.0
		var card = t_room["slots"][place].get("card")
		if card is Dictionary and f != hero:
			f.label = String(card.get("name", ""))
		if not bot.has(f):
			bot[f] = {"cd": randf_range(0.8, 1.8), "guard": 0.0, "side": 1.0 if randf() < 0.5 else -1.0}
		t_atk[f] = f.atk_n
		t_was[f] = f.holder.position
	_t_holds()
	yaw = 0.0 if my_side == 0 else PI
	yaw_t = yaw
	piv = hero.holder.position
	team_clock = float(t_room.get("time", TEAM_T))
	if not Online.team_net.is_connected(_on_tnet):
		Online.team_net.connect(_on_tnet)
		Online.team_go.connect(_on_tnet_go)
		Online.team_end.connect(_on_tnet_end)
	t_go = Online.team_going
	say("FIGHT!" if t_go else "WAITING FOR PLAYERS", 1.6 if t_go else 60.0)
	Online.team_ready()

## A puppet cannot die here before its own phone says so.
func _t_holds() -> void:
	for f in t_by:
		(f as Fighter3D).hold = not _t_own(f) and not t_down.has(int(t_slot[f]))

func _on_tnet_go() -> void:
	if tnet and not t_go:
		t_go = true
		say("FIGHT!", 1.6)

func _on_tnet(d: Dictionary) -> void:
	if not tnet or hero == null or t_by.is_empty():
		return
	var place := int(d.get("s", -1))
	if place < 0 or place >= t_by.size():
		return
	var f: Fighter3D = t_by[place]
	match String(d.get("t", "")):
		"tst":
			if _t_own(f) or t_down.has(place):
				return
			var np := Vector3(float(d.get("x", 0.0)), 0, float(d.get("z", 0.0)))
			var age := float(t_age.get(place, 9.0))
			if t_to.has(place) and age > 0.001 and age < 0.5:
				var old: Dictionary = t_to[place]
				t_vel[place] = ((np - Vector3(float(old.get("x", 0.0)), 0, float(old.get("z", 0.0)))) / age).limit_length(SPEED * 1.8)
			else:
				t_vel[place] = Vector3.ZERO
			t_age[place] = 0.0
			t_to[place] = d
			if over == "":
				f.hp = maxf(1.0, clampf(float(d.get("hp", 1.0)), 0.0, 1.0) * f.max_hp)
				f.energy = float(d.get("en", f.energy))
		"tact":
			if not _t_own(f):
				if not t_acts.has(place):
					t_acts[place] = []
				t_acts[place].append(d)
		"team_down":
			t_down[place] = true
			if f.alive():
				f.hold = false
				f.hp = 0.0
				f.fall()
		"team_left":
			# his player went: a computer takes him over, on the host's phone
			var sl: Array = t_room.get("slots", [])
			if place < sl.size():
				sl[place]["bot"] = true
			t_room["host"] = int(d.get("host", t_room.get("host", 0)))
			t_to.erase(place)
			t_acts.erase(place)
			_t_holds()
			for o in t_by:
				t_atk[o] = (o as Fighter3D).atk_n

## One puppet: glide to where its phone says it is, then play what it reported.
func _tnet_puppet(f: Fighter3D, dt: float) -> void:
	var place := int(t_slot.get(f, -1))
	if not f.alive():
		return
	if t_to.has(place):
		var to_d: Dictionary = t_to[place]
		t_age[place] = float(t_age.get(place, 0.0)) + dt
		f.guard = bool(to_d.get("g", false)) and f.can_act()
		if f.can_act() and not f.cheer:
			var to := Vector3(float(to_d.get("x", 0.0)), 0, float(to_d.get("z", 0.0)))
			var mv := int(to_d.get("mv", 0))
			if mv != 0:
				to += (t_vel.get(place, Vector3.ZERO) as Vector3) * minf(float(t_age[place]), NET_AHEAD)
				if to.length() > WALK_R:
					to = to.normalized() * WALK_R
			var v := to - f.holder.position
			f.holder.position = to if v.length() > 6.0 else f.holder.position + v * (1.0 - exp(-dt * 12.0))
			f.holder.rotation.y = lerp_angle(f.holder.rotation.y, float(to_d.get("ry", 0.0)), minf(1.0, dt * 12.0))
			if mv == 0 and v.length() < 0.25:
				f.play("guard" if f.guard else "idle")
			elif f.guard and f.anim != null and f.anim.has_animation("guard"):
				f.play("guard")
			elif mv == 2:
				f.play("run", 1.0 if f.anim != null and f.anim.has_animation("run") else 1.7)
			else:
				f.play("walk", 1.15)
	var acts: Array = t_acts.get(place, [])
	while not acts.is_empty():
		_tnet_act(f, acts.pop_front())

func _tnet_act(f: Fighter3D, d: Dictionary) -> void:
	var a := String(d.get("a", ""))
	match a:
		"strike", "heavy", "skill1":
			var to := int(d.get("to", -1))
			if to >= 0 and to < t_by.size() and t_by[to] != f:
				f.foe = t_by[to]
			if f.state in ["attack", "hurt"]:
				f.state = "free"
				f.busy = 0.0
			f.next_strike(String(d.get("k", "")))
			f.energy = Fighter3D.MAX_ENERGY   # his phone already paid for the move
			var sp: Dictionary = d.get("sp", {}) if typeof(d.get("sp")) == TYPE_DICTIONARY else {}
			var place := int(t_slot.get(f, -1))
			if t_to.has(place):
				f.holder.rotation.y = float(t_to[place].get("ry", f.holder.rotation.y))
			if a == "skill1":
				f.lone = 0.0
			f.attack(a, sp)
		"jump":
			var jd: Array = d.get("d", [0, 0])
			f.state = "free"
			f.busy = 0.0
			_jump_go(f, String(f.get_meta("char", "")), Vector3(float(jd[0]), 0, float(jd[1])) if jd.size() == 2 else Vector3.ZERO)
		"dash":
			_dash_from(f, String(f.get_meta("char", "")), d)
		"jump2":
			_jump2(f, String(f.get_meta("char", "")), d)
		"roll":
			if f.roll_up(true):
				_rolled(f)
		"potion":
			Sfx.play("potion_heal")
			Bits3D.rise(world, f.holder.global_position, Color(0.4, 1.0, 0.5), 26, 0.8)
		"ult":
			if has_ult(f.id) and f.alive():
				f.state = "free"
				f.busy = 0.0
				_ult_told(f, d)
				var on := int(d.get("to", -1))
				if on >= 0 and on < t_by.size() and t_by[on] != f:
					f.foe = t_by[on]
				_ult_cast(f)

## Every frame of a team room: tell the others about the fighters this phone plays.
func _tnet_tick(dt: float) -> void:
	banner_t = maxf(0.0, banner_t - dt)
	if over != "" or not t_go:
		return
	fight_t += dt
	# the wall clock, not the frames: a slow phone must not run a longer round
	if t_go_ms == 0:
		t_go_ms = Time.get_ticks_msec()
	team_clock = maxf(0.0, float(t_room.get("time", TEAM_T)) - float(Time.get_ticks_msec() - t_go_ms) / 1000.0)
	for place in t_by.size():
		var f: Fighter3D = t_by[place]
		var at: Vector3 = f.holder.position
		var speed: float = at.distance_to(t_was.get(f, at)) / maxf(0.001, dt)
		t_was[f] = at
		if not _t_own(f):
			t_atk[f] = f.atk_n
			continue
		if f.alive():
			Online.team_state(place, {"x": snappedf(at.x, 0.01), "z": snappedf(at.z, 0.01), "ry": snappedf(f.holder.rotation.y, 0.01),
				"mv": 0 if not f.can_act() or speed < 0.3 else (2 if speed > SPEED * 1.3 else 1),
				"hp": snappedf(f.hp / maxf(1.0, f.max_hp), 0.001), "en": int(f.energy), "g": f.guard})
			if f.atk_n != int(t_atk.get(f, 0)):
				t_atk[f] = f.atk_n
				var ex := {"to": int(t_slot.get(f.foe, -1))}
				if not f.spec.is_empty():
					ex["sp"] = f.spec
				elif f.atk_name == "strike":
					ex["k"] = f.move_now      # which of his normal blows came up
				Online.team_act(place, f.atk_name, ex)
		elif not t_down.has(place):
			t_down[place] = true
			Online.team_fell(place)
	# the clock: the host tells the server, with the life left on each side
	if team_clock <= 0.0 and _t_host():
		t_time_at -= dt
		if t_time_at <= 0.0:
			t_time_at = 2.0
			var hp := [0.0, 0.0]
			for place in t_by.size():
				var f2: Fighter3D = t_by[place]
				hp[0 if place < team_n else 1] += maxf(0.0, f2.hp) / f2.max_hp if f2.alive() else 0.0
			Online.team_time([snappedf(hp[0], 0.001), snappedf(hp[1], 0.001)])

## The server closed the room.
func _on_tnet_end(d: Dictionary) -> void:
	if not tnet or over != "" or hero == null:
		return
	var won: bool = d.get("win") == true
	var reason := String(d.get("reason", ""))
	if reason == "time":
		say("TIME!" if d.get("win") != null else "TIME! A DRAW", 2.0)
		Sfx.play("gong")
	over = "win" if won else "lose"
	over_t = 0.0
	hero.guard = false
	var win_side: int = int(d.get("side", -1)) if d.get("side") != null else -1
	for place in t_by.size():
		var f: Fighter3D = t_by[place]
		f.hold = false
		if f.alive() and (0 if place < team_n else 1) == win_side:
			f.guard = false
			f.win()
	if won:
		_later(0.5, func(): Sfx.play("roar"))
	Sfx.play("win" if won else "lose")
	if reason == "lost_connection":
		say("CONNECTION LOST", 2.0)

## Dev: `breathshow`: the last tenth of a life, seen from every side, then a potion.
func demo_breath() -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hero.hp = hero.max_hp * 0.2
	foe.hp = foe.max_hp * 0.2
	hero.holder.position = Vector3(0, hero.holder.position.y, 1.3)
	foe.holder.position = Vector3(0, foe.holder.position.y, -1.3)
	hero.holder.rotation.y = PI
	foe.holder.rotation.y = 0.0
	await get_tree().create_timer(1.2).timeout
	hero.hp = hero.max_hp * 0.09
	foe.hp = foe.max_hp * 0.09
	await get_tree().create_timer(3.0).timeout
	hud.visible = false
	for v in [[Vector3(1.6, 1.5, 1.2), Vector3(0, 1.05, -1.3)], [Vector3(-1.5, 1.5, -0.9), Vector3(0, 1.05, 1.3)],
			[Vector3(3.6, 1.6, 0), Vector3(0, 0.9, 0)]]:
		dev_cam = v[0]
		dev_look = v[1]
		await get_tree().create_timer(1.6).timeout
	for i in 3:
		set_guard(true)
		foe.attack("strike")
		await get_tree().create_timer(1.3).timeout
		hero.hp = hero.max_hp * 0.09
	set_guard(false)
	dev_cam = Vector3.ZERO
	dev_look = Vector3.INF
	hud.visible = true
	await get_tree().create_timer(1.6).timeout
	hero.hp = hero.max_hp * 0.6      # a potion: all of it goes
	await get_tree().create_timer(1.8).timeout
	print("BREATH end screen=%.2f %s" % [screen_k, [hero, foe].map(func(f): return snappedf(_breath_of(f).k, 0.01) if _breath_of(f) != null else -1.0)])
	get_tree().quit()

## Dev: both fighters fall and get up again, seen from the side (Tumble3D).
func demo_fall(quick := false, again := false) -> void:
	ai_off = true
	await get_tree().create_timer(1.0).timeout
	hud.visible = quick
	hero.holder.position = Vector3(1.4, hero.holder.position.y, 0)
	foe.holder.position = Vector3(-1.4, foe.holder.position.y, 0)
	hero.holder.rotation.y = 0.0
	foe.holder.rotation.y = PI * 0.5
	dev_cam = Vector3(5.2, 1.7, 2.6)
	dev_look = Vector3(0, 0.75, 0.2)
	if quick:
		# beside the buttons: JUMP lights up when the moment is there
		dev_cam += Vector3(0.63, 0, -1.35)
		dev_look += Vector3(0.63, 0, -1.35)
	for i in 3:
		await get_tree().create_timer(0.3).timeout
		hero.knock(1.9)
		foe.knock(1.9)
		if quick:
			while not hero.can_roll():
				await get_tree().process_frame
			await get_tree().create_timer(0.16).timeout
			print("FALL quick: %s %s" % [hero.roll_up(), foe.roll_up()])
			await get_tree().create_timer(2.0).timeout
			print("FALL quick: hero %s at %.2f" % [hero.state, hero.tumble.at])
			continue
		if not again:
			await get_tree().create_timer(2.8).timeout
			continue
		await get_tree().create_timer(1.1).timeout
		var at := foe.tumble.at
		foe.knock(1.7)      # struck again on the ground
		await get_tree().process_frame
		print("FALL again: from %.2f to %.2f" % [at, foe.tumble.at])
		await get_tree().create_timer(2.2).timeout
	get_tree().quit()
