extends Node
## Tiny chiptune sound effects, generated at start-up. Autoloaded as "Sfx".

const RATE := 22050
var streams := {}
var players: Array = []
var idx := 0
var music_player: AudioStreamPlayer
var music_name := ""
var music_cache := {}
var jingle_player: AudioStreamPlayer
var music_tw: Tween
const MUSIC_DB := -9.0

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -9.0
	add_child(music_player)
	jingle_player = AudioStreamPlayer.new()
	jingle_player.volume_db = -6.0
	jingle_player.finished.connect(_jingle_done)
	add_child(jingle_player)
	_load_bank()
	_guard_master()
	for i in 28:   # three layers a blow, and two fighters
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		players.append(pl)
	streams["swing"] = _mk([[900, 200, 0.10, "saw", 0.35, 0.0]])
	streams["hit"] = _mk([[170, 40, 0.16, "sq", 0.6, 0.0]])
	streams["crit"] = _mk([[220, 50, 0.20, "sq", 0.6, 0.0], [1300, 600, 0.14, "tri", 0.4, 0.0]])
	streams["bow"] = _mk([[700, 250, 0.10, "tri", 0.5, 0.0]])
	streams["block"] = _mk([[1500, 1200, 0.10, "tri", 0.4, 0.0]])
	streams["heal"] = _mk([[400, 900, 0.25, "sin", 0.6, 0.0]])
	streams["win"] = _mk([[523, 523, 0.16, "sq", 0.35, 0.0], [659, 659, 0.16, "sq", 0.35, 0.11], [784, 784, 0.16, "sq", 0.35, 0.22], [1046, 1046, 0.2, "sq", 0.35, 0.33]])
	streams["lose"] = _mk([[392, 350, 0.25, "tri", 0.5, 0.0], [330, 297, 0.25, "tri", 0.5, 0.18], [262, 236, 0.3, "tri", 0.5, 0.36]])
	streams["coin"] = _mk([[988, 988, 0.07, "sq", 0.3, 0.0], [1319, 1319, 0.14, "sq", 0.3, 0.07]])
	streams["click"] = _mk([[600, 500, 0.04, "sq", 0.2, 0.0]])
	streams["warn"] = _mk([[520, 520, 0.07, "sq", 0.25, 0.0], [520, 520, 0.07, "sq", 0.25, 0.11]])
	streams["dodge"] = _mk([[300, 1400, 0.12, "saw", 0.22, 0.0]])
	streams["step"] = _mk([[120, 90, 0.03, "tri", 0.15, 0.0]])
	streams["loot"] = _mk([[1568, 1568, 0.12, "tri", 0.3, 0.0], [2093, 2093, 0.12, "tri", 0.3, 0.06], [2637, 2637, 0.18, "tri", 0.3, 0.12], [3136, 3136, 0.3, "sin", 0.25, 0.18]])
	streams["gem"] = _mk([[2349, 2349, 0.2, "sin", 0.35, 0.0], [3136, 3136, 0.3, "sin", 0.3, 0.08]])
	# skill learned: a quick rising sparkle over a soft thump
	streams["learn"] = _mk([[160, 90, 0.14, "tri", 0.5, 0.0], [784, 1568, 0.18, "sin", 0.35, 0.02], [1175, 2349, 0.22, "tri", 0.25, 0.08], [2093, 3136, 0.3, "sin", 0.22, 0.14]])
	streams["anvil"] = _mk([[1800, 1700, 0.25, "tri", 0.45, 0.0], [2600, 2500, 0.2, "sin", 0.25, 0.02]])

func _mk(parts: Array) -> AudioStreamWAV:
	var total := 0.0
	for pt in parts:
		total = maxf(total, pt[2] + pt[5])
	var nsamp := int(total * RATE) + 64
	var buf := PackedFloat32Array()
	buf.resize(nsamp)
	for pt in parts:
		var f1: float = pt[0]
		var f2: float = pt[1]
		var dur: float = pt[2]
		var kind: String = pt[3]
		var vol: float = pt[4]
		var start := int(pt[5] * RATE)
		var phase := 0.0
		var cnt := int(dur * RATE)
		for i in cnt:
			var k := float(i) / cnt
			var f := f1 * pow(f2 / f1, k)
			phase += f / RATE
			var ph := fmod(phase, 1.0)
			var v := 0.0
			match kind:
				"sq": v = 1.0 if ph < 0.5 else -1.0
				"saw": v = ph * 2.0 - 1.0
				"tri": v = 1.0 - 4.0 * absf(ph - 0.5)
				_: v = sin(phase * TAU)
			var env := pow(1.0 - k, 2.0)
			if start + i < nsamp:
				buf[start + i] += v * vol * env * 0.5
	var bytes := PackedByteArray()
	bytes.resize(nsamp * 2)
	for i in nsamp:
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w

## Battle sounds in assets/sfx/<name>_<n>.ogg, generated with Higgsfield (ElevenLabs,
## trimmed + peak-normalised), 1-3 takes each; play() picks one at random with a small
## pitch change so repeated hits never sound the same.
const BANK := ["swing_sword", "swing_spear", "whirl_spear", "swing_heavy", "dodge",
	"hit_sword", "hit_spear", "hit_heavy", "hit_arrow", "crit", "block", "bow", "fall", "drop",
	# Dec 13: skill/element/body sounds (same pipeline)
	"thunder", "fire", "ice", "water", "beam", "skill", "wind", "shield", "power", "potion",
	"quake", "horn", "stun", "death", "roar", "grunt", "heartbeat", "step", "slide",
	# victory poses: Coin Shower clinks, Minstrel Step song
	"coin_clink", "coin_toss", "sing",
	# Dec 28: the second jump (ring of light, the blade's wheel, the landing)
	"jump_ring", "jump_wind", "flip_blade", "jump_land", "hit_star",
	# Dec 17: Arena result page (stats slam in, rank up chime, Gemini plate button click)
	"stat_reveal", "rank_up", "plate_click",
	# Dec 19: potion drink (cork pop + gulps) and the heal shimmer, vidIQ sound library
	"potion_heal",
	# Dec 19: commander ultimates (scripts/ultimate.gd): summon rise, the big blow, the shield
	"ult_rise", "ult_boom", "ult_shield",
	# Dec 31: Tariq's ship and walking in its sea (tools/ship_sounds.py)
	"sea_in", "sea_out", "water_step", "water_splash", "ship_creak", "ship_crash", "ship_blast",
	"fire_catch", "fire_burn",
	# Dec 31: the straw army, the bow over the Nile, the great battery (tools/ult_sounds.py)
	"straw_rise", "straw_volley", "straw_fire", "straw_blast",
	"nile_rise", "nile_burst", "bow_draw", "bow_giant", "arrow_big", "arrow_giant",
	"cannon_roll", "cannon_fire", "cannon_charge", "cannon_giant", "cannon_quake",
	# Dec 31: the storm sword, the towers' Greek fire, night and sun, the flood (tools/sky_sounds.py)
	"storm_rise", "sky_fall", "sword_quake", "storm_bolt", "storm_far", "storm_out",
	"greek_throw", "greek_land", "night_fall", "star_tick", "sun_rise", "sun_strike",
	"flood_rise", "flood_break",
	# Dec 31: Lu Bu's horse (Higgsfield sound effects)
	"hare_neigh", "hare_gallop", "hare_sweep",
	# Dec 25: weekend events (World Boss fight, event page), Higgsfield sound effects
	"boss_roar", "boss_rage", "boss_slam", "boss_rocks", "boss_warn", "boss_hurt", "boss_step",
	"event_horn", "war_drums", "gong", "prize",
	# Jan 1: the chains of Baybars' second ultimate (tools/chain_sounds.py)
	"chains_rise", "chains_snap",
	# Jan 1: the stone of Al-Zir Salim (tools/stone_sounds.py)
	"stone_rise", "stone_cut", "stone_fall",
	# Jan 1: the steel crescent of Bali Bey (tools/crescent_sounds.py)
	"crescent_fall", "crescent_land", "crescent_shut",
	# Jan 2: Jing Ke (tools/jingke_sounds.py)
	"map_roll", "map_blade", "map_nail", "yi_wind", "yi_river", "yi_freeze", "yi_knives", "yi_burst",
	# Jan 1: the five peaks of Digenes Akritas (tools/peaks_sounds.py)
	"peaks_rise", "peaks_grip",
	# Jan 1: the iron ball of Hwang Jin (tools/thunder_sounds.py)
	"thunder_fall", "thunder_land", "thunder_hiss", "thunder_burst",
	# Jan 1: the great arrows of Antarah (tools/storm_sounds.py)
	"storm_shot", "storm_wind", "storm_one", "storm_fall", "storm_land",
	# Jan 1: the horsemen of Cao Cao (tools/cavalry_sounds.py)
	"cavalry_come", "cavalry_charge", "cavalry_trample",
	# Jan 1: the great hammer of Zaid (tools/hammer_sounds.py)
	"hammer_form", "hammer_lift", "hammer_swing", "hammer_slam", "hammer_crumble",
	# Jan 2: what the old commanders build and send (tools/muster_sounds.py)
	"muster_build", "muster_whole", "muster_go", "muster_hit", "muster_apart",
	"phalanx_march", "phalanx_lower", "phalanx_run", "phalanx_raise",
	# Dec 24: the arena crowd cheering a heavy blow or the end (Higgsfield, Mirelo SFX)
	"crowd",
	# Dec 30: a mace's own sounds (Baybars, Higgsfield): a dull blow on the body, iron on
	# iron when a shield or a sword stops it (Yahya)
	"swing_mace", "hit_mace", "hit_mace_heavy", "block_mace",
	# an axe: its cut and its weight (Bruce), mixed from the sword's and the mace's own files
	"swing_axe", "hit_axe", "hit_axe_heavy", "block_axe",
	# Dec 31 (Yahya: more effects): the sword leaves its sheath, the shield goes up, blood on
	# the sand, the crowd's gasp, a fallen man's weapon, the weapon taking light
	"draw", "guard_up", "blood", "crowd_gasp", "clatter", "glow", "shield_crack",
	# Jan 2 2027: the Trojan Horse field (tools/trojan_field_sound.py)
	"tstep_grass", "tstep_stone", "tstep_wood", "tbump", "tcart", "tarrow_wood", "tarrow_ground", "tpot", "tplank", "tbarrel",
	# ...and its movements (tools/trojan_move_sound.py)
	"tkneel", "tgulp", "tpress", "tgasp", "troll", "tshield_break"]
const BANK_VARS := 3
const BANK_DB := {"tkneel": -9.0, "tgulp": -3.0, "tpress": -3.0, "tgasp": -4.0, "troll": -5.0, "tshield_break": 0.0, "tstep_grass": -15.0, "tstep_stone": -14.0, "tstep_wood": -13.0, "tbump": -3.0, "tcart": -5.0, "tarrow_wood": -6.0,
	"tarrow_ground": -9.0, "tpot": -5.0, "tplank": -4.0, "tbarrel": -8.0, "sea_in": -2.0, "sea_out": -7.0, "water_step": -9.0, "water_splash": -4.0,
	"ship_creak": -8.0, "fire_catch": -2.0, "crowd": -7.0, "crowd_gasp": -7.0, "draw": -8.0, "guard_up": -11.0, "blood": -9.0,
	"clatter": -7.0, "glow": -8.0, "shield_crack": -5.0, "fall": 2.0, "drop": -3.0, "dodge": -4.0, "whirl_spear": -2.0,
	"step": -12.0, "heartbeat": -4.0, "grunt": -5.0, "horn": -4.0, "wind": -3.0, "skill": -3.0,
	"straw_rise": -5.0, "straw_volley": -4.0, "nile_rise": -4.0, "bow_draw": -9.0, "bow_giant": -6.0, "cannon_roll": -5.0, "cannon_charge": -4.0,
	"storm_rise": -4.0, "sky_fall": -6.0, "storm_far": -8.0, "storm_out": -7.0, "storm_bolt": -2.0,
	"greek_throw": -6.0, "greek_land": -3.0, "night_fall": -5.0, "star_tick": -11.0, "sun_rise": -5.0, "flood_rise": -3.0,
	"coin_clink": -7.0, "coin_toss": -4.0, "stat_reveal": -4.0, "rank_up": -3.0, "plate_click": -2.0,
	"boss_rocks": -3.0, "boss_warn": -4.0, "boss_hurt": -5.0, "boss_step": -8.0, "event_horn": -5.0,
	"war_drums": -4.0, "gong": -3.0, "prize": -3.0}
## sounds that never get a pitch change (voices would sound chipmunky)
const NO_JITTER := ["horn", "heartbeat", "sing", "rank_up", "boss_roar", "boss_rage", "event_horn",
	"war_drums", "gong", "prize"]
const GAP := 0.07
## A mode with a wide field (the Trojan Horse) puts itself here: what is played while `here` holds a
## place sounds from that place, and is not heard at all from too far (TrojanSound.hears / out).
var field: Node = null
var here := Vector3.INF
var _dice := RandomNumberGenerator.new()     # its own, so sound never shifts what the game rolls
var last_at := {}

## Dec 31 (Yahya): a battle sound is three layers played together, each picked at random from
## its own takes, so 3 x 3 x 3 mixes before one repeats. Layer 1 is the sound itself (BANK or a
## commander's own file); this table gives the other two: what gives it weight, and the detail
## that comes a blink later. [take name, dB, delay in seconds]
const LAYERS := {
	"swing": [["lay_air", -9.0, 0.0], ["lay_cloth", -9.0, 0.02]],
	"hit": [["lay_thump", -6.0, 0.0], ["lay_armor", -9.0, 0.035]],
	"hit_big": [["lay_thump", -3.0, 0.0], ["lay_dirt", -8.0, 0.08]],
	"block": [["lay_shield", -5.0, 0.0], ["lay_ring", -10.0, 0.03]],
	"bow": [["lay_string", -7.0, 0.0], ["lay_hiss", -11.0, 0.03]],
	"arrow": [["lay_thump", -9.0, 0.0], ["lay_quiver", -8.0, 0.03]],
	"step": [["lay_sand", -13.0, 0.0], ["lay_armor", -22.0, 0.02]],
	"head": [["lay_helmet", -5.0, 0.0], ["lay_thump", -6.0, 0.0]],
	"body": [["lay_dirt", -9.0, 0.02], ["lay_gear", -8.0, 0.0]],
	"move": [["lay_gear", -10.0, 0.0], ["lay_sand", -14.0, 0.03]]}
## which pair a sound gets; the ones not named here stay as they are
const LAYER_OF := {"swing_sword": "swing", "swing_spear": "swing", "swing_heavy": "swing", "swing_mace": "swing",
	"swing_axe": "swing", "hit_sword": "hit", "hit_spear": "hit", "hit_mace": "hit", "hit_axe": "hit",
	"hit_heavy": "hit_big", "hit_mace_heavy": "hit_big", "hit_axe_heavy": "hit_big",
	"block": "block", "block_mace": "block", "block_axe": "block", "bow": "bow", "hit_arrow": "arrow", "step": "step",
	"crit": "head", "fall": "body", "jump_land": "body", "drop": "move", "dodge": "move", "tbump": "move", "jump_wind": "move"}
## the same for a commander's own sounds
const OWN_LAYERS := {"swing": "swing", "heavy": "swing", "hit": "hit", "block": "block"}
var last_take := {}
var bank := {}

func _load_bank() -> void:
	var names := BANK.duplicate()
	for k in LAYERS:
		for l in LAYERS[k]:
			if not l[0] in names:
				names.append(l[0])
	for n in names:
		var arr: Array = []
		for v in BANK_VARS:
			var path := "res://assets/sfx/%s_%d.ogg" % [n, v + 1]
			if ResourceLoader.exists(path):
				arr.append(load(path))
		if not arr.is_empty():
			bank[n] = arr

func play(name: String) -> void:
	if not Data.sound_on or _far():
		return
	var st = null
	var pitch := 1.0
	var db := 0.0
	# the same sound twice in a blink (stacked effects) plays once
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_at.get(name, -1.0)) < GAP:
		return
	last_at[name] = now
	if bank.has(name):
		st = _take(name)
		pitch = 1.0 if name in NO_JITTER else _dice.randf_range(0.93, 1.07)
		db = float(BANK_DB.get(name, 0.0))
	elif streams.has(name):
		st = streams[name]
	else:
		return
	_voice_out(st, db, pitch)
	if LAYER_OF.has(name):
		_layers(String(LAYER_OF[name]))

## One of a sound's takes, never the one that played last.
func _take(name: String) -> AudioStream:
	var arr: Array = bank[name]
	var n := _dice.randi() % arr.size()
	if arr.size() > 1 and n == int(last_take.get(name, -1)):
		n = (n + 1 + _dice.randi() % (arr.size() - 1)) % arr.size()
	last_take[name] = n
	return arr[n]

## A sound that comes from a place of the field.
func at(place: Vector3, name: String) -> void:
	here = place
	play(name)
	here = Vector3.INF

func _far() -> bool:
	return here != Vector3.INF and is_instance_valid(field) and not field.hears(here)

func _voice_out(st: AudioStream, db: float, pitch: float, at := here) -> void:
	if at != Vector3.INF and is_instance_valid(field):
		field.out(st, db, pitch, at)
		return
	var pl: AudioStreamPlayer = players[idx]
	idx = (idx + 1) % players.size()
	pl.stream = st
	pl.pitch_scale = pitch
	pl.volume_db = db
	pl.play()

## The second and third layer: own take, own pitch, own loudness, a hair apart in time.
func _layers(kind: String) -> void:
	for l in LAYERS[kind]:
		if not bank.has(l[0]):
			continue
		var st := _take(l[0])
		var db := float(l[1]) + _dice.randf_range(-2.0, 1.5)
		var pitch := _dice.randf_range(0.88, 1.12)
		var wait := float(l[2]) + _dice.randf_range(0.0, 0.012)
		if float(l[2]) <= 0.0:
			_voice_out(st, db, pitch)
		else:
			get_tree().create_timer(wait).timeout.connect(_voice_out.bind(st, db, pitch, here))

## Several layers at once must not crackle: the master bus never goes over -1 dB.
func _guard_master() -> void:
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, lim)


## A commander's own sounds (Dec 31, Baybars first): assets/sfx/chars/<his id>/<key>.ogg, keys
## swing, heavy, hit, block, ult, hurt, death, win. False when he has no such file, so the
## caller plays the shared sound of the bank instead.
const OWN_FLAT := ["ult", "hurt", "death", "win"]      # voices and long sounds keep their pitch
var own_bank := {}

func own(id: String, key: String) -> bool:
	var path := "res://assets/sfx/chars/%s/%s.ogg" % [id, key]
	if not own_bank.has(path):
		own_bank[path] = load(path) if id != "" and ResourceLoader.exists(path) else null
	var st: AudioStream = own_bank[path]
	if st == null:
		return false
	if _far():
		return true
	var now := Time.get_ticks_msec() / 1000.0
	if Data.sound_on and now - float(last_at.get(path, -1.0)) >= GAP:
		last_at[path] = now
		play_stream(st, 0.0, 1.0 if key in OWN_FLAT else _dice.randf_range(0.93, 1.07))
		if OWN_LAYERS.has(key):
			_layers(String(OWN_LAYERS[key]))
	return true

## Play a loaded sound once (a button's own MP3 from the Rig Editor's Buttons page).
func play_stream(st: AudioStream, db := 0.0, pitch := 1.0) -> void:
	if Data.sound_on and st != null:
		_voice_out(st, db, pitch)

# ---------------- music ----------------
## Looping background tracks in assets/music (made with Higgsfield / ElevenLabs Music,
## loop seams crossfaded): title, village, map, duel, boss. Short stingers victory/defeat
## play once over a ducked loop via jingle().
func music(name: String) -> void:
	if name == music_name and music_player.playing:
		return
	music_name = name
	if not Data.sound_on:
		music_player.stop()
		return
	var st = _track(name, true)
	if st == null:
		return
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	if music_player.playing:
		music_tw.tween_property(music_player, "volume_db", -40.0, 0.35)
	music_tw.tween_callback(func():
		music_player.stream = st
		music_player.volume_db = -40.0 if jingle_player.playing else MUSIC_DB
		music_player.play())

func _track(name: String, looped: bool):
	if not music_cache.has(name):
		var st = load("res://assets/music/%s.ogg" % name)
		if st == null:
			return null
		st.loop = looped
		music_cache[name] = st
	return music_cache[name]

## One-shot stinger (victory/defeat): the loop dips while it plays, then swells back.
func jingle(name: String) -> void:
	if not Data.sound_on:
		return
	var st = _track(name, false)
	if st == null:
		return
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	music_tw.tween_property(music_player, "volume_db", -40.0, 0.25)
	jingle_player.stream = st
	jingle_player.play()

func _jingle_done() -> void:
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	music_tw.tween_property(music_player, "volume_db", MUSIC_DB, 1.5)

# ---------------- voice ----------------
## The guide's spoken line: one at a time (a new line cuts the last), music dips while he talks.
## voice(null) stops him. db: loudness of this line (a character's voice lines, VoiceLines).
var voice_player: AudioStreamPlayer
const VOICE_DUCK_DB := -20.0

func voice(st: AudioStream, db := 0.0) -> void:
	if voice_player == null:
		voice_player = AudioStreamPlayer.new()
		voice_player.volume_db = 0.0
		voice_player.finished.connect(_voice_done)
		add_child(voice_player)
	voice_player.stop()
	if st == null or not Data.sound_on:
		_voice_done()
		return
	voice_player.stream = st
	voice_player.volume_db = db
	voice_player.play()
	if not jingle_player.playing:
		if music_tw != null and music_tw.is_valid():
			music_tw.kill()
		music_tw = create_tween()
		music_tw.tween_property(music_player, "volume_db", VOICE_DUCK_DB, 0.2)

func _voice_done() -> void:
	if jingle_player.playing or music_player.volume_db >= MUSIC_DB - 0.01:
		return
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	music_tw.tween_property(music_player, "volume_db", MUSIC_DB, 0.6)

func music_toggle() -> void:
	if Data.sound_on:
		var n := music_name
		music_name = ""
		music(n)
	else:
		music_player.stop()
		jingle_player.stop()
		if voice_player != null:
			voice_player.stop()
