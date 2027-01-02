class_name Char3D
extends RefCounted
## 3D characters of the 3D remake. A character is a folder res://assets/3d/studio/<id>/:
##   char.json    {"id","name","height","model":"model.fbx","anims":{slot:{"file","speed","hit"}}}
##   model.<ext>  the rigged model (a Mixamo FBX "with skin", or a GLB)
##   anim_<slot>.<ext>  one file per animation slot
## The 3D Studio (scripts/b3d/studio3d.gd) writes these through EditIO, so it also works
## in the browser. Files are read raw at run time (FBXDocument / GLTFDocument), or as the
## imported scene when the game is exported.

const DIR := "res://assets/3d/studio/"
const INDEX := "res://assets/3d/studio/index.json"
const SLOTS := ["idle", "walk", "run", "strike", "heavy", "guard", "hit", "death", "jump", "drink", "victory", "skill1", "skill2", "skill3",
	"idle_lobby", "idle_skills", "idle_tree", "idle2", "idle3", "strike2", "strike3", "strike4", "strike5", "walk_back", "walk_l", "walk_r"]
## How he stands on the game's pages (Yahya, Dec 21): one file each, his own for every
## character. A page without a file uses the battle "idle".
const PAGE_SLOTS := ["idle_lobby", "idle_skills", "idle_tree"]
const LOOPS := ["idle", "walk", "run", "guard", "idle_lobby", "idle_skills", "idle_tree", "idle2", "idle3", "walk_back", "walk_l", "walk_r"]
## Every standing move a character has (Yahya, Dec 22): on the game's pages they take
## turns, a new one every PAGE_TURN seconds.
const IDLES := ["idle", "idle2", "idle3", "idle_lobby", "idle_skills", "idle_tree"]
const PAGE_TURN := 60.0
const SLOT_HINT := {
	"idle": "standing, breathing", "walk": "walk forward (In Place)", "walk_back": "step back, facing the enemy (In Place)", "walk_l": "step to his left, facing the enemy (In Place)", "walk_r": "step to his right, facing the enemy (In Place)", "strike": "normal attack / shot",
	"heavy": "strong attack", "guard": "block / hold shield", "hit": "taking a hit", "death": "dying",
	"jump": "jump", "drink": "drinking a potion", "victory": "win pose",
	"skill1": "skill 1", "skill2": "skill 2", "skill3": "skill 3",
	"idle_lobby": "standing on the main page (lobby)", "idle_skills": "standing on the Skills page",
	"idle_tree": "standing beside the skill tree",
	"idle2": "another standing move (takes turns on the pages)", "idle3": "another standing move (takes turns on the pages)",
	"strike2": "second normal attack (alternates with the first)",
	"strike3": "one more normal attack (with three or more they come in no fixed order)", "strike4": "one more normal attack", "strike5": "one more normal attack",
}
## The Bladecasters share the chakram soldier's moves (tools/b3d_pole.py, disc=1 dual=1).
const BC_MAP := {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
	"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump",
	"walk_back": "walk_back", "walk_l": "walk_l", "walk_r": "walk_r"}
const BC_ANIMS := {"strike": {"hit": 0.35}, "strike2": {"hit": 0.35}, "heavy": {"hit": 0.515}, "skill1": {"hit": 0.547}}
## the first test character, kept as one imported GLB
const BUILTIN := {
	"attila": {"id": "attila", "name": "Attila", "height": 2.2, "style": "bow", "builtin": "res://assets/3d/chars/attila.glb",
		"map": {"idle": "idle", "walk": "walk", "strike": "draw", "hit": "react", "death": "death"}},
	# Saladin (Dec 20): Yahya's Tripo model rigged in Mixamo, "Sword And Shield" animations
	"saladin": {"id": "saladin", "name": "Saladin", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/saladin.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			# Dec 22: Block Idle = the real guard, a second idle, a second strike, the win pose
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		# hit moments measured on the sword hand's fastest frames; the skill is a three-cut combo
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"attach": {"weapon": {"file": "res://assets/3d/chars/saladin_sword.glb", "size": 1.25, "pos": [0, 0.1, -0.45], "rot": [-90, 0, 0]},
			"shield": {"file": "res://assets/3d/chars/saladin_shield.glb", "size": 0.95, "pos": [0, 0.12, -0.2], "rot": [90, 90, 0],
				"face": [1, 0, 0], "up": [0, -1, 0]}},
		# his sword's live trail (one per character, none shared; its colour is read off the sword)
		"trail": {"fx": "sword_slash"}},
	# Philip II (Dec 22): Yahya's Tripo model bound to Saladin's Mixamo skeleton with
	# Blender (Mixamo's rigger does not work by touch on his iPad), so he shares
	# Saladin's moves; the spear is held in the right hand, point forward
	"philip_ii": {"id": "philip_ii", "name": "Philip II", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/philip_ii.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump", "strike3": "strike3", "strike4": "strike4", "strike5": "strike5"},
		"weapon": "spear",     # his thrusts: tools/b3d_spear.py, both hands on the shaft
		"anims": {"strike": {"hit": 0.37}, "heavy": {"hit": 0.56}, "skill1": {"hits": [0.12, 0.38, 0.72], "speed": 1.15},
			"strike2": {"hit": 0.42}, "strike3": {"hit": 0.38}, "strike4": {"hit": 0.38}, "strike5": {"hit": 0.43}},
		"attach": {"weapon": {"file": "res://assets/3d/chars/philip_ii_spear.glb", "size": 2.1, "pos": [0.2132, 0.2268, -0.4542], "rot": [41.5, -142.1, 64.6]}}},
	# Baybars (Dec 29): made from Yahya's Gemini picture by Meshy (through Higgsfield) with its
	# own skeleton; Saladin's moves are put on it by tools/b3d_retarget.py, his hands are closed
	# by tools/b3d_fist.py and tools/b3d_fit_held.py gives the numbers under "attach"
	"baybars": {"id": "baybars", "name": "Baybars", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/baybars.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		# measured: his mace reaches this much further than a sword, and his shield and broad
		# body stand this much further out (Fighter3D.gap keeps the room for both)
		"swing_more": 0.35, "front_more": 0.3,
		# his effects are black and gold with a little silver (Yahya, Dec 30)
		"fx_colors": {"main": [0.95, 0.6, 0.1], "dark": [0.03, 0.028, 0.03], "third": [0.8, 0.8, 0.82]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/baybars_mace.glb", "raw": true, "size": 1.1, "pos": [-0.0547, 0.098, 0.2356], "rot": [-34.4, -88.9, -88.0]},
			"shield": {"file": "res://assets/3d/chars/baybars_shield.glb", "raw": true, "size": 1.0, "pos": [-0.1027, 0.1808, -0.0517], "rot": [0, -116.7, -90.1]}}},
	# Yi Seong-gye (Dec 22): second archer, bound to Attila's skeleton the same way and
	# sharing his bow moves; his own bow in the left hand
	"yi_seong_gye": {"id": "yi_seong_gye", "name": "Yi Seong-gye", "height": 2.2, "style": "bow", "builtin": "res://assets/3d/chars/yi_seong_gye.glb",
		"map": {"idle": "idle", "walk": "walk", "strike": "draw", "hit": "react", "death": "death"},
		"attach": {"weapon": {"file": "res://assets/3d/chars/yi_seong_gye_bow.glb", "bone": "LeftForeArm", "raw": true, "size": 1.25, "pos": [0.137, 0.535, -0.017], "rot": [-120, -125, 0],
			"string": {"a": [0.0033, 0.3438, -0.0966], "b": [0.0048, -0.3511, -0.0896], "hand": "RightHand", "grab": [-0.113, 0.123, -0.252], "from": 0.44, "pull": [0.02, 0.28, -0.02]}}},
		"anims": {"strike": {"hit": 0.58}}},
	# Dec 30: three more made from Yahya's Gemini pictures the same way (Meshy body and weapons).
	# Their hands are closed by tools/b3d_grip.py and tools/b3d_fit_all.py gives the numbers
	# under "attach". Effect colours come from each one's own armour and weapon.
	# the map's first boss, the Keeper of the Well: the rider alone (Ghost3D.mount adds his horse)
	"keeper_well": {"id": "keeper_well", "name": "Keeper of the Well", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/keeper_well.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"weapon": "spear",   # real spear moves (tools/b3d_spear.py)
		"anims": {"strike": {"hit": 0.37}, "heavy": {"hit": 0.51}, "skill1": {"hits": [0.12, 0.37, 0.7], "speed": 1.15},
			"strike2": {"hit": 0.39}},
		"swing_more": 0.9, "front_more": 0.6,
		"fx_colors": {"main": [0.62, 0.56, 0.86], "dark": [0.1, 0.09, 0.16], "third": [0.72, 0.9, 1.0]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/keeper_well_spear.glb", "raw": true, "size": 2.7, "pos": [-0.1465, 0.0908, 0.1208], "rot": [-16.1, -124.1, -71.3]}}},
	"robert_bruce": {"id": "robert_bruce", "name": "Robert the Bruce", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/robert_bruce.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.15,
		"fx_sign": "cleave", "fx_colors": {"main": [0.86, 0.13, 0.1], "dark": [0.2, 0.02, 0.02], "third": [1.0, 0.75, 0.2]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/robert_bruce_axe.glb", "raw": true, "size": 1.1, "pos": [-0.1497, 0.2929, 0.1376], "rot": [-23.5, -143.9, -63.9]},
			"shield": {"file": "res://assets/3d/chars/robert_bruce_shield.glb", "raw": true, "size": 1.05, "pos": [-0.096, 0.1541, 0.0235], "rot": [0, -76.2, -90.1]}}},
	# Harald (Battle Pass season three): his hair and crown are Crown3D pieces, the king's gold
	# armour is only another picture on the same body
	"harald": {"id": "harald", "name": "Harald the Oathbound", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/harald.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1", "guard": "guard", "idle2": "guard", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35}, "strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.1,
		"fx_sign": "cleave", "fx_colors": {"main": [0.25, 0.72, 1.0], "dark": [0.05, 0.14, 0.34], "third": [0.92, 0.97, 1.0]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/harald_axe.glb", "raw": true, "size": 1.1, "pos": [-0.101, 0.3561, 0.1467], "rot": [-16.3, -128.2, -65.9]},
			"shield": {"file": "res://assets/3d/chars/harald_shield.glb", "raw": true, "size": 1.05, "pos": [-0.1348, 0.1627, 0.0188], "rot": [0, -82.1, -90.1]}}},
	"thutmose_iii": {"id": "thutmose_iii", "name": "Thutmose III", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/thutmose_iii.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.15,
		"fx_sign": "sun", "fx_colors": {"main": [0.1, 0.68, 0.7], "dark": [0.02, 0.1, 0.25], "third": [1.0, 0.74, 0.28]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/thutmose_iii_khopesh.glb", "raw": true, "size": 1.1, "pos": [-0.1923, 0.2221, 0.2211], "rot": [-25.0, -131.7, -80.7]},
			"shield": {"file": "res://assets/3d/chars/thutmose_iii_shield.glb", "raw": true, "size": 1.15, "pos": [-0.1181, 0.1474, 0.019], "rot": [0, -80.9, -90.1]}}},
	# Dec 31: four more with two swords and no shield (tools/b3d_dual.py)
	"bali_bey": {"id": "bali_bey", "name": "Bali Bey", "height": 2.25, "style": "melee", "builtin": "res://assets/3d/chars/bali_bey.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.1,
		"fx_colors": {"main": [0.75, 0.8, 0.9], "dark": [0.16, 0.02, 0.04], "third": [0.86, 0.12, 0.14]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bali_bey_kilij.glb", "raw": true, "size": 1.12, "pos": [-0.1975, 0.238, 0.2485], "rot": [-16.7, -125.8, -77.5]},
			"shield": {"file": "res://assets/3d/chars/bali_bey_kilij.glb", "bone": "LeftHand", "raw": true, "size": 1.12, "pos": [0.1802, 0.2425, 0.2571], "rot": [-9.3, 117.0, 75.9]}}},
	"digenes": {"id": "digenes", "name": "Digenes Akritas", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/digenes.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.15,
		"fx_colors": {"main": [1.0, 0.74, 0.26], "dark": [0.12, 0.03, 0.2], "third": [0.55, 0.24, 0.85]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/digenes_sword.glb", "raw": true, "size": 1.12, "pos": [-0.2082, 0.2214, 0.2144], "rot": [-24.0, -133.6, -76.4]},
			"shield": {"file": "res://assets/3d/chars/digenes_sword.glb", "bone": "LeftHand", "raw": true, "size": 1.12, "pos": [0.2058, 0.22, 0.2181], "rot": [-22.4, 131.5, 76.7]}}},
	"hwang_jin": {"id": "hwang_jin", "name": "Hwang Jin", "height": 2.25, "style": "melee", "builtin": "res://assets/3d/chars/hwang_jin.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.1,
		"fx_colors": {"main": [0.3, 0.6, 1.0], "dark": [0.02, 0.06, 0.2], "third": [0.94, 0.97, 1.0]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/hwang_jin_blade.glb", "raw": true, "size": 1.12, "pos": [-0.123, 0.276, 0.1889], "rot": [-15.6, -119.9, -63.9]},
			"shield": {"file": "res://assets/3d/chars/hwang_jin_blade.glb", "bone": "LeftHand", "raw": true, "size": 1.12, "pos": [0.1242, 0.2729, 0.1925], "rot": [-15.5, 119.4, 64.7]}}},
	# Antarah (Jan 1): the first of the old commanders with his new body. An archer, held as Cleopatra's (#393)
	"antarah_ibn_shaddad": {"id": "antarah_ibn_shaddad", "name": "Antarah", "height": 2.3, "style": "bow", "muzzle": [-0.1, 1.86, 0.47], "arrow": "res://assets/3d/chars/antarah_arrow.glb", "builtin": "res://assets/3d/chars/antarah_ibn_shaddad.glb",
		"map": {"idle": "idle", "walk": "walk", "strike": "draw", "hit": "react", "death": "death"},
		"fx_colors": {"main": [0.9, 0.14, 0.12], "dark": [0.13, 0.03, 0.05], "third": [1.0, 0.78, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/antarah_bow.glb", "bone": "LeftHand", "raw": true, "size": 1.45, "pos": [0.0584, 0.1005, -0.0264], "rot": [9.5, -62.7, -71.1],
			"string": {"a": [0.079, 0.405, 0], "b": [0.079, -0.405, 0], "hand": "RightHand", "grab": [-0.0385, 0.1501, -0.0005], "from": 0.44, "pull": [0.087, 0.02, 0.19], "elbow": [-1, -0.25, -0.7], "rest": [-0.035, 0.04, 0.014], "arrow": "res://assets/3d/chars/antarah_arrow.glb"}}},
		"anims": {"strike": {"hit": 0.58}}},
	"zir_salim": {"id": "zir_salim", "name": "Al-Zir Salim", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/zir_salim.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.1,
		"fx_colors": {"main": [1.0, 0.42, 0.12], "dark": [0.1, 0.03, 0.02], "third": [1.0, 0.78, 0.36]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/zir_salim_sword.glb", "raw": true, "size": 1.12, "pos": [-0.1314, 0.2807, 0.2152], "rot": [-14.7, -118.4, -67.5]},
			"shield": {"file": "res://assets/3d/chars/zir_salim_sword.glb", "bone": "LeftHand", "raw": true, "size": 1.12, "pos": [0.13, 0.2817, 0.2148], "rot": [-13.9, 117.3, 67.2]}}},
	"eulji_mundeok": {"id": "eulji_mundeok", "name": "Eulji Mundeok", "height": 2.25, "style": "melee", "builtin": "res://assets/3d/chars/eulji_mundeok.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.15,
		"fx_sign": "tide", "fx_colors": {"main": [0.2, 0.42, 0.95], "dark": [0.03, 0.05, 0.16], "third": [1.0, 0.78, 0.3]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/eulji_mundeok_sword.glb", "raw": true, "size": 1.2, "pos": [-0.126, 0.2741, 0.1486], "rot": [-23.4, -137.6, -59.5]},
			"shield": {"file": "res://assets/3d/chars/eulji_mundeok_shield.glb", "raw": true, "size": 0.95, "pos": [-0.0955, 0.1607, 0.0045], "rot": [0, -87.3, -90.1]}}},
	# Cleopatra (Dec 31): an archer. The bow sits in the left fist itself, the stave's back to the target
	"cleopatra": {"id": "cleopatra", "name": "Cleopatra", "height": 2.1, "style": "bow", "muzzle": [-0.1, 1.7, 0.43], "arrow": "res://assets/3d/chars/cleopatra_arrow.glb", "builtin": "res://assets/3d/chars/cleopatra.glb",
		"map": {"idle": "idle", "walk": "walk", "strike": "draw", "hit": "react", "death": "death"},
		"fx_colors": {"main": [0.12, 0.72, 0.74], "dark": [0.02, 0.12, 0.2], "third": [1.0, 0.76, 0.25]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/cleopatra_bow.glb", "bone": "LeftHand", "raw": true, "size": 1.35, "pos": [0.0566, 0.0719, -0.0151], "rot": [15.5, -63.6, -66.3],
			"string": {"a": [0.072, 0.383, 0], "b": [0.072, -0.387, 0], "hand": "RightHand", "grab": [-0.0385, 0.1501, -0.0005], "from": 0.44, "pull": [0.087, 0.02, 0.19], "elbow": [-1, -0.25, -0.7], "rest": [-0.035, 0.04, 0.014], "arrow": "res://assets/3d/chars/cleopatra_arrow.glb"}}},
		"anims": {"strike": {"hit": 0.58}}},
	# the bow sits in the left fist itself (his own skeleton), the stave's back to the target
	"kusunoki": {"id": "kusunoki", "name": "Kusunoki Masashige", "arrow_sign": "kiku", "height": 2.2, "style": "bow", "muzzle": [-0.1, 1.78, 0.45], "arrow": "res://assets/3d/chars/kusunoki_arrow.glb", "builtin": "res://assets/3d/chars/kusunoki.glb",
		"map": {"idle": "idle", "walk": "walk", "strike": "draw", "hit": "react", "death": "death"},
		"fx_colors": {"main": [0.45, 0.8, 0.55], "dark": [0.03, 0.1, 0.06], "third": [0.95, 0.85, 0.55]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/kusunoki_bow.glb", "bone": "LeftHand", "raw": true, "size": 1.5, "pos": [0.0394, 0.1176, -0.0065], "rot": [14.3, -48.0, -64.8],
			"string": {"a": [0.0559, 0.4475, 0], "b": [0.0559, -0.448, 0], "hand": "RightHand", "grab": [-0.0385, 0.1501, -0.0005], "from": 0.44, "pull": [0.087, 0.02, 0.19], "elbow": [-1, -0.25, -0.7], "rest": [-0.03, 0.035, 0.012], "arrow": "res://assets/3d/chars/kusunoki_arrow.glb"}}},
		"anims": {"strike": {"hit": 0.58}}},
	# Dec 30: more from Yahya's Gemini pictures, made the same way. Sejong's trident uses the
	# sword's moves until spear moves exist.
	"gorgo": {"id": "gorgo", "name": "Gorgo", "height": 2.15, "style": "melee", "builtin": "res://assets/3d/chars/gorgo.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.05, "front_more": 0.05,
		"fx_colors": {"main": [0.78, 0.12, 0.1], "dark": [0.16, 0.02, 0.02], "third": [0.95, 0.68, 0.3]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/gorgo_sword.glb", "raw": true, "size": 0.95, "pos": [-0.1869, 0.1425, 0.2155], "rot": [-17.9, -125.4, -81.0]},
			"shield": {"file": "res://assets/3d/chars/gorgo_shield.glb", "raw": true, "size": 0.95, "pos": [-0.143, 0.1401, 0.0268], "rot": [0.0, -79.4, -90.1]}}},
	"sejong": {"id": "sejong", "name": "Sejong the Great", "height": 2.25, "style": "melee", "builtin": "res://assets/3d/chars/sejong.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump", "strike3": "strike3", "strike4": "strike4", "strike5": "strike5"},
		# Dec 31: real spear moves (text-to-motion clips put on him by tools/b3d_spear.py)
		"weapon": "spear",
		"anims": {"strike": {"hit": 0.37}, "heavy": {"hit": 0.56}, "skill1": {"hits": [0.12, 0.38, 0.72], "speed": 1.15},
			"strike2": {"hit": 0.42}, "strike3": {"hit": 0.38}, "strike4": {"hit": 0.38}, "strike5": {"hit": 0.43}},
		"swing_more": 0.3, "front_more": 0.1,
		"fx_colors": {"main": [0.85, 0.12, 0.12], "dark": [0.05, 0.12, 0.1], "third": [0.25, 0.75, 0.55]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/sejong_trident.glb", "raw": true, "size": 1.9, "pos": [-0.1602, 0.3006, 0.2278], "rot": [-12.3, -120.9, -67.2]},
			"shield": {"file": "res://assets/3d/chars/sejong_shield.glb", "raw": true, "size": 0.95, "pos": [-0.109, 0.1596, 0.0143], "rot": [-0.0, -82.5, -90.1]}}},
	# Dec 31: Lu Bu's crescent halberd cuts with the sword's moves; the word "halberd" stays out of
	# the file name because it would give his cuts the narrow burst of a thrust.
	"lu_bu": {"id": "lu_bu", "name": "Lu Bu", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/lu_bu.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump", "strike3": "strike3", "strike4": "strike4", "strike5": "strike5"},
		"weapon": "spear",     # his thrusts: tools/b3d_spear.py
		"anims": {"strike": {"hit": 0.37}, "heavy": {"hit": 0.56}, "skill1": {"hits": [0.12, 0.38, 0.72], "speed": 1.15},
			"strike2": {"hit": 0.42}, "strike3": {"hit": 0.38}, "strike4": {"hit": 0.38}, "strike5": {"hit": 0.43}},
		"swing_more": 0.35, "front_more": 0.1,
		"fx_colors": {"main": [0.9, 0.12, 0.08], "dark": [0.14, 0.02, 0.02], "third": [1.0, 0.68, 0.26]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/lu_bu_crescent.glb", "raw": true, "size": 2.1, "pos": [-0.0472, 0.2672, 0.0649], "rot": [-15.7, -125.3, -70.1]},
			"shield": {"file": "res://assets/3d/chars/lu_bu_shield.glb", "raw": true, "size": 0.98, "pos": [-0.1334, 0.1506, 0.0162], "rot": [-0.0, -83.1, -90.1]}}},
	"gang_gamchan": {"id": "gang_gamchan", "name": "Gang Gam-chan", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/gang_gamchan.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.25, "front_more": 0.2,
		"fx_colors": {"main": [1.0, 0.76, 0.25], "dark": [0.05, 0.09, 0.24], "third": [0.85, 0.92, 1.0]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/gang_gamchan_sword.glb", "raw": true, "size": 1.25, "pos": [-0.2851, 0.227, 0.2876], "rot": [-24.6, -134.1, -83.1]},
			"shield": {"file": "res://assets/3d/chars/gang_gamchan_shield.glb", "raw": true, "size": 1.15, "pos": [-0.1018, 0.16, 0.0244], "rot": [0.0, -76.5, -90.1]}}},
	"belisarius": {"id": "belisarius", "name": "Belisarius", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/belisarius.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.2,
		"fx_colors": {"main": [0.62, 0.1, 0.16], "dark": [0.12, 0.03, 0.12], "third": [1.0, 0.76, 0.3]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/belisarius_sword.glb", "raw": true, "size": 1.2, "pos": [-0.1177, 0.3113, 0.3229], "rot": [-6.4, -104.6, -65.1]},
			"shield": {"file": "res://assets/3d/chars/belisarius_shield.glb", "raw": true, "size": 1.0, "pos": [-0.1277, 0.1625, -0.0101], "rot": [0.0, -94.5, -90.1]}}},
	"selim": {"id": "selim", "name": "Selim I", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/selim.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.35, "front_more": 0.2,
		"fx_colors": {"main": [0.1, 0.55, 0.28], "dark": [0.01, 0.12, 0.06], "third": [1.0, 0.76, 0.28]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/selim_hammer.glb", "raw": true, "size": 1.1, "pos": [-0.1328, 0.3063, 0.1538], "rot": [-23.9, -137.3, -56.5]},
			"shield": {"file": "res://assets/3d/chars/selim_shield.glb", "raw": true, "size": 0.95, "pos": [-0.1264, 0.16, -0.0034], "rot": [-0.0, -91.5, -90.1]}}},
	"foe_tariq": {"id": "foe_tariq", "name": "Tariq ibn Ziyad", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/tariq.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.1,
		"fx_colors": {"main": [0.12, 0.48, 0.72], "dark": [0.02, 0.1, 0.18], "third": [0.92, 0.72, 0.42]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/tariq_sword.glb", "raw": true, "size": 1.15, "pos": [-0.2229, 0.2667, 0.2185], "rot": [-17.1, -135.0, -67.0]},
			"shield": {"file": "res://assets/3d/chars/tariq_shield.glb", "raw": true, "size": 0.95, "pos": [-0.1163, 0.1544, 0.0335], "rot": [0.0, -73.9, -90.1]}}},
	"imhotep": {"id": "imhotep", "name": "Imhotep", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/imhotep.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump", "strike3": "strike3", "strike4": "strike4", "strike5": "strike5"},
		"weapon": "spear",     # his thrusts: tools/b3d_spear.py
		"anims": {"strike": {"hit": 0.37}, "heavy": {"hit": 0.56}, "skill1": {"hits": [0.12, 0.38, 0.72], "speed": 1.15},
			"strike2": {"hit": 0.42}, "strike3": {"hit": 0.38}, "strike4": {"hit": 0.38}, "strike5": {"hit": 0.43}},
		"swing_more": 0.3, "front_more": 0.1,
		"fx_colors": {"main": [1.0, 0.74, 0.26], "dark": [0.03, 0.08, 0.3], "third": [0.22, 0.42, 0.95]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/imhotep_staff.glb", "raw": true, "size": 1.85, "pos": [-0.1192, 0.2594, 0.141], "rot": [-15.9, -126.0, -66.0]},
			"shield": {"file": "res://assets/3d/chars/imhotep_shield.glb", "raw": true, "size": 1.15, "pos": [-0.1243, 0.1544, 0.0159], "rot": [-0.0, -82.7, -90.1]}}},
	# two swords: tools/b3d_dual.py
	"cao_cao": {"id": "cao_cao", "name": "Cao Cao", "height": 2.3, "style": "melee", "builtin": "res://assets/3d/chars/cao_cao.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.15,
		"fx_colors": {"main": [0.85, 0.14, 0.14], "dark": [0.05, 0.03, 0.04], "third": [1.0, 0.74, 0.25]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/cao_cao_sword.glb", "raw": true, "size": 1.1, "pos": [-0.2012, 0.3154, 0.1559], "rot": [-25.1, -150.2, -61.7]},
			"shield": {"file": "res://assets/3d/chars/cao_cao_sword.glb", "bone": "LeftHand", "raw": true, "size": 1.1, "pos": [0.2048, 0.3079, 0.1659], "rot": [-22.5, 144.8, 63.8]}}},
	"liu_che": {"id": "liu_che", "name": "Liu Che", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/liu_che.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.1, "front_more": 0.1,
		"fx_colors": {"main": [1.0, 0.76, 0.25], "dark": [0.18, 0.02, 0.03], "third": [0.8, 0.14, 0.14]},
		"attach": {}},
	"el_cid": {"id": "el_cid", "name": "El Cid", "height": 2.25, "style": "melee", "builtin": "res://assets/3d/chars/el_cid.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.42}},
		"swing_more": 0.2, "front_more": 0.15,
		"fx_colors": {"main": [0.85, 0.16, 0.16], "dark": [0.18, 0.03, 0.03], "third": [1.0, 0.78, 0.3]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/el_cid_sword.glb", "raw": true, "size": 1.2, "pos": [-0.17, 0.2397, 0.2584], "rot": [-17.2, -120.3, -79.2]},
			"shield": {"file": "res://assets/3d/chars/el_cid_shield.glb", "raw": true, "size": 1.15, "pos": [-0.1288, 0.1681, 0.0077], "rot": [0.0, -86.6, -90.1]}}},
	# a soldier with a new kind of weapon (Dec 31): moves from tools/b3d_pole.py.
	# "soldier": not a commander, so he is not drawn among the bots of the team battles
	"chakram": {"id": "chakram", "name": "Chakram Bladecaster", "soldier": true, "kind": "bladecaster", "height": 2.2, "style": "bow", "throws": true, "builtin": "res://assets/3d/chars/chakram.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump",
			"walk_back": "walk_back", "walk_l": "walk_l", "walk_r": "walk_r"},
		"anims": {"strike": {"hit": 0.35}, "strike2": {"hit": 0.35}, "heavy": {"hit": 0.515}, "skill1": {"hit": 0.547}},
		"two_swords": true,
		"fx_colors": {"main": [0.25, 0.85, 0.8], "dark": [0.03, 0.2, 0.22], "third": [1.0, 0.85, 0.45]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/chakram_ring.glb", "raw": true, "size": 0.75, "pos": [0.0584, 0.3033, -0.0485], "rot": [-16.8, -134.5, 21.2]},
			"shield": {"file": "res://assets/3d/chars/chakram_ring.glb", "bone": "LeftHand", "raw": true, "size": 0.75, "pos": [-0.0223, 0.3191, -0.0002], "rot": [-16.2, 129.1, -8.8]}}},
	# Jan 2: two Bladecasters are the commanders of Battle Pass season four (same body and blades)
	"jing_ke": {"id": "jing_ke", "name": "The Envoy of Yan", "kind": "bladecaster", "civ": "china", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_china.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [1, 0.35, 0.25], "dark": [0.28, 0.04, 0.03], "third": [1, 0.8, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_china_blade.glb", "raw": true, "size": 0.78, "pos": [-0.0877, 0.1733, 0.0515], "rot": [17.3, 46.3, 65.5]},
			"shield": {"file": "res://assets/3d/chars/bc_china_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.78, "pos": [0.0996, 0.1553, 0.0779], "rot": [-15.3, 126.1, 77.2]}}},
	"taabbata": {"id": "taabbata", "name": "Thabit of Fahm", "kind": "bladecaster", "civ": "arabia", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_arabia.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.3, 0.85, 0.45], "dark": [0.04, 0.2, 0.1], "third": [1, 0.85, 0.45]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_arabia_blade.glb", "raw": true, "size": 0.7, "pos": [-0.1078, 0.1501, 0.1173], "rot": [16.1, 59.5, 66.9]},
			"shield": {"file": "res://assets/3d/chars/bc_arabia_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.7, "pos": [0.0966, 0.1582, 0.1126], "rot": [-15.9, 120.5, 66.3]}}},
	# Jan 1: a Bladecaster for every civilization (Yahya's pictures, tools/b3d_blade.py for the weapons)
	"bc_arabia": {"id": "bc_arabia", "name": "Arabian Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "arabia", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_arabia.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.3, 0.85, 0.45], "dark": [0.04, 0.2, 0.1], "third": [1, 0.85, 0.45]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_arabia_blade.glb", "raw": true, "size": 0.7, "pos": [-0.1078, 0.1501, 0.1173], "rot": [16.1, 59.5, 66.9]},
			"shield": {"file": "res://assets/3d/chars/bc_arabia_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.7, "pos": [0.0966, 0.1582, 0.1126], "rot": [-15.9, 120.5, 66.3]}}},
	"bc_japan": {"id": "bc_japan", "name": "Japanese Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "japan", "height": 2.2, "style": "bow", "throws": true, "flight": "star", "builtin": "res://assets/3d/chars/bc_japan.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [1, 0.4, 0.6], "dark": [0.25, 0.04, 0.12], "third": [0.8, 0.85, 1]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_japan_blade.glb", "raw": true, "size": 0.6, "pos": [0.002, 0.2299, -0.0247], "rot": [-15.2, -117.7, 13.8]},
			"shield": {"file": "res://assets/3d/chars/bc_japan_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.6, "pos": [-0.0022, 0.246, -0.0223], "rot": [-14.6, 116.6, -12.8]}}},
	"bc_china": {"id": "bc_china", "name": "Chinese Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "china", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_china.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [1, 0.35, 0.25], "dark": [0.28, 0.04, 0.03], "third": [1, 0.8, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_china_blade.glb", "raw": true, "size": 0.78, "pos": [-0.0877, 0.1733, 0.0515], "rot": [17.3, 46.3, 65.5]},
			"shield": {"file": "res://assets/3d/chars/bc_china_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.78, "pos": [0.0996, 0.1553, 0.0779], "rot": [-15.3, 126.1, 77.2]}}},
	"bc_korea": {"id": "bc_korea", "name": "Korean Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "korea", "height": 2.2, "style": "bow", "throws": true, "flight": "dart", "builtin": "res://assets/3d/chars/bc_korea.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.3, 0.5, 1], "dark": [0.04, 0.08, 0.3], "third": [1, 0.85, 0.45]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_korea_blade.glb", "raw": true, "size": 0.8, "pos": [-0.0925, 0.1647, 0.0595], "rot": [16.5, 47.4, 68.8]},
			"shield": {"file": "res://assets/3d/chars/bc_korea_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.8, "pos": [0.0882, 0.1696, 0.063], "rot": [-14.8, 130.1, 68.9]}}},
	"bc_ottomans": {"id": "bc_ottomans", "name": "Ottoman Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "ottomans", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_ottomans.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.25, 0.9, 0.85], "dark": [0.25, 0.03, 0.05], "third": [1, 0.8, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_ottomans_blade.glb", "raw": true, "size": 0.7, "pos": [-0.1128, 0.2114, 0.1012], "rot": [16.0, 49.0, 68.9]},
			"shield": {"file": "res://assets/3d/chars/bc_ottomans_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.7, "pos": [0.1077, 0.2128, 0.1067], "rot": [-14.4, 128.6, 69.2]}}},
	"bc_byzantium": {"id": "bc_byzantium", "name": "Byzantine Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "byzantium", "height": 2.2, "style": "bow", "throws": true, "flight": "dart", "builtin": "res://assets/3d/chars/bc_byzantium.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.7, 0.35, 1], "dark": [0.16, 0.04, 0.28], "third": [1, 0.82, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_byzantium_blade.glb", "raw": true, "size": 0.85, "pos": [-0.0759, 0.1972, 0.1317], "rot": [9.0, 74.6, 72.7]},
			"shield": {"file": "res://assets/3d/chars/bc_byzantium_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.85, "pos": [0.0723, 0.1969, 0.1323], "rot": [-8.9, 104.4, 76.8]}}},
	"bc_sparta": {"id": "bc_sparta", "name": "Spartan Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "sparta", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_sparta.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [1, 0.6, 0.25], "dark": [0.28, 0.05, 0.04], "third": [1, 0.3, 0.25]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_sparta_blade.glb", "raw": true, "size": 0.7, "pos": [-0.128, 0.179, 0.1095], "rot": [16.6, 52.5, 76.8]},
			"shield": {"file": "res://assets/3d/chars/bc_sparta_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.7, "pos": [0.1258, 0.1752, 0.122], "rot": [-16.5, 127.0, 78.2]}}},
	"bc_egypt": {"id": "bc_egypt", "name": "Egyptian Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "egypt", "height": 2.2, "style": "bow", "throws": true, "flight": "disc", "builtin": "res://assets/3d/chars/bc_egypt.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.3, 0.65, 1], "dark": [0.04, 0.1, 0.28], "third": [1, 0.82, 0.35]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_egypt_blade.glb", "raw": true, "size": 0.85, "pos": [-0.0626, 0.4354, 0.1842], "rot": [-22.1, -139.6, -80.8]},
			"shield": {"file": "res://assets/3d/chars/bc_egypt_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.85, "pos": [-0.0055, 0.4816, 0.0924], "rot": [16.2, -41.8, -66.8]}}},
	"bc_spain": {"id": "bc_spain", "name": "Spanish Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "spain", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_spain.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [1, 0.75, 0.2], "dark": [0.3, 0.05, 0.04], "third": [1, 0.3, 0.25]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_spain_blade.glb", "raw": true, "size": 0.7, "pos": [-0.0995, 0.2311, 0.1158], "rot": [15.4, 58.3, 66.4]},
			"shield": {"file": "res://assets/3d/chars/bc_spain_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.7, "pos": [0.1066, 0.207, 0.1384], "rot": [-15.8, 118.1, 77.4]}}},
	"bc_scotland": {"id": "bc_scotland", "name": "Scottish Bladecaster", "soldier": true, "kind": "bladecaster", "civ": "scotland", "height": 2.2, "style": "bow", "throws": true, "flight": "knife", "builtin": "res://assets/3d/chars/bc_scotland.glb",
		"map": BC_MAP, "anims": BC_ANIMS, "two_swords": true, "fx_colors": {"main": [0.3, 0.8, 0.5], "dark": [0.04, 0.14, 0.12], "third": [1, 0.7, 0.25]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/bc_scotland_blade.glb", "raw": true, "size": 0.72, "pos": [-0.1135, 0.2113, 0.1016], "rot": [15.9, 52.4, 67.7]},
			"shield": {"file": "res://assets/3d/chars/bc_scotland_blade.glb", "bone": "LeftHand", "raw": true, "size": 0.72, "pos": [0.1061, 0.2204, 0.0968], "rot": [-14.7, 125.9, 67.1]}}},
	# Dec 31: Musashi, two katanas and no shield
	"musashi": {"id": "musashi", "name": "The Masked Ronin", "height": 2.2, "style": "melee", "builtin": "res://assets/3d/chars/musashi.glb",
		"map": {"idle": "idle", "walk": "walk", "run": "run", "strike": "strike", "heavy": "heavy", "hit": "hit", "death": "death", "skill1": "skill1",
			"guard": "guard", "idle2": "idle2", "idle3": "guard", "strike2": "strike2", "victory": "victory", "jump": "jump"},
		"anims": {"strike": {"hit": 0.4}, "heavy": {"hit": 0.43}, "skill1": {"hits": [0.2, 0.36, 0.7], "speed": 1.35},
			"strike2": {"hit": 0.4}},
		"two_swords": true, "swing_more": 0.2, "front_more": 0.1,
		"fx_colors": {"main": [0.9, 0.12, 0.2], "dark": [0.07, 0.03, 0.05], "third": [0.86, 0.88, 0.93]},
		"attach": {"weapon": {"file": "res://assets/3d/chars/musashi_katana.glb", "raw": true, "size": 1.12, "pos": [-0.1952, 0.2482, 0.1998], "rot": [-16.8, -135.7, -67.3]},
			"shield": {"file": "res://assets/3d/chars/musashi_katana.glb", "bone": "LeftHand", "raw": true, "size": 1.12, "pos": [0.1951, 0.2469, 0.2016], "rot": [-16.4, 135.0, 67.6]}}},
}

## Part 2 (Dec 20): things held in the hands, hit zones, events on the animations.
## char.json also keeps:
##   "attach": {"weapon": {"file": "attach_weapon.glb", "size": 1.0, "pos": [x,y,z], "rot": [x,y,z]}, "shield": {...}}
##   "zones":  {"head": {"r": 0.17, "up": 0.08, "fwd": 0.0}, "chest": {...}, "legs": {...}}
##   anims[slot]["events"]: [{"t": 0.4, "kind": "sound", "name": "swing"}]
const ATTACH := {"weapon": "RightHand", "shield": "LeftForeArm"}
const ATTACH_HINT := {"weapon": "held in the right hand", "shield": "strapped to the left forearm"}
const ZONES := ["head", "chest", "legs"]
const ZONE_BONES := {
	"head": ["Head"],
	"chest": ["Spine2", "Spine"],
	"legs": ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]}
const ZONE_DEF := {
	"head": {"r": 0.17, "up": 0.09, "fwd": 0.0},
	"chest": {"r": 0.27, "up": 0.0, "fwd": 0.0},
	"legs": {"r": 0.16, "up": 0.0, "fwd": 0.0}}
const ZONE_COL := {"head": Color(1, 0.25, 0.2, 0.38), "chest": Color(1, 0.8, 0.15, 0.3), "legs": Color(0.25, 0.6, 1, 0.33)}
const ATTACKS := ["strike", "strike2", "strike3", "strike4", "strike5", "heavy", "skill1", "skill2", "skill3"]
const EVENT_KINDS := ["sound", "step"]
## How he fights: "melee" blows land on whoever is close and in front; "bow" attacks
## let an arrow fly to where the player aims. char.json "style".
const STYLES := ["melee", "bow"]

static func _text(path: String) -> String:
	if EditIO.has_override(path):
		return FileAccess.get_file_as_string(EditIO.override_path(path))
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

## EditIO writes straight into res:// on a computer: the folder must be there first
static func ensure_dir(id: String) -> void:
	if not EditIO.web():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + id))

static func ids() -> Array:
	var out: Array = BUILTIN.keys()
	var txt := _text(INDEX)
	var j = JSON.parse_string(txt) if txt != "" else null
	if j is Array:
		for id in j:
			if not id in out:
				out.append(String(id))
	return out

static func def(id: String) -> Dictionary:
	var txt := _text(DIR + id + "/char.json")
	var j = JSON.parse_string(txt) if txt != "" else null
	if BUILTIN.has(id):
		# a built-in character is fixed, except for his page stands
		var b: Dictionary = BUILTIN[id].duplicate(true)
		if not b.has("anims"):
			b["anims"] = {}
		if j is Dictionary and j.get("anims") is Dictionary:
			for slot in PAGE_SLOTS:
				if j["anims"].has(slot):
					b["anims"][slot] = j["anims"][slot]
		b["name"] = String(BattlePass.real(id).get("n", b.get("name", id)))
		return b
	if j is Dictionary:
		return j
	return {"id": id, "name": id.capitalize(), "height": 2.2, "model": "", "anims": {}}

static func save_def(d: Dictionary) -> bool:
	var id := String(d["id"])
	if BUILTIN.has(id):
		var keep := {}
		for slot in PAGE_SLOTS:
			if d.get("anims", {}).has(slot):
				keep[slot] = d["anims"][slot]
		ensure_dir(id)
		return EditIO.save_text(DIR + id + "/char.json", JSON.stringify({"id": id, "anims": keep}, "\t"))
	var all := ids()
	var mine := []
	for i in all:
		if not BUILTIN.has(i):
			mine.append(i)
	if not id in mine:
		mine.append(id)
	ensure_dir(id)
	EditIO.save_text(INDEX, JSON.stringify(mine))
	return EditIO.save_text(DIR + id + "/char.json", JSON.stringify(d, "\t"))

## A model or animation file as a scene. path = res:// file of a character, or a picked file.
static func scene_from(path: String) -> Node3D:
	var bytes := PackedByteArray()
	if EditIO.has_override(path):
		bytes = FileAccess.get_file_as_bytes(EditIO.override_path(path))
	elif path.begins_with("res://") and ResourceLoader.exists(path):
		var ps = load(path)
		return ps.instantiate() if ps is PackedScene else null
	elif FileAccess.file_exists(path):
		bytes = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var n: Node = null
	# by class name: a build without the FBX module must still load this script
	var fbx := path.get_extension().to_lower() == "fbx"
	var doc_c := "FBXDocument" if fbx else "GLTFDocument"
	var st_c := "FBXState" if fbx else "GLTFState"
	if not ClassDB.class_exists(doc_c) or not ClassDB.can_instantiate(doc_c):
		push_warning("Char3D: this build cannot read ." + path.get_extension())
		return null
	var doc = ClassDB.instantiate(doc_c)
	var st = ClassDB.instantiate(st_c)
	if doc.append_from_buffer(bytes, "", st) == OK:
		n = doc.generate_scene(st)
	return n as Node3D

static func _skel(n: Node) -> Skeleton3D:
	for c in n.find_children("*", "Skeleton3D", true, false):
		return c
	return null

static func _has_skin(n: Node) -> bool:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		if c.skin != null:
			return true
	return false

## "mixamorig3_LeftArm" / "mixamorig:LeftArm" -> "leftarm"
static func _plain(bone: String) -> String:
	var b := bone.to_lower()
	if b.begins_with("mixamorig"):
		b = b.substr(9).lstrip("0123456789").lstrip("_:")
	return b

static func _player(n: Node) -> AnimationPlayer:
	for c in n.find_children("*", "AnimationPlayer", true, false):
		return c
	return null

## the longest animation in a file (Mixamo files hold one; some add a short T-pose)
static func _clip(n: Node) -> Animation:
	var ap := _player(n)
	var best: Animation = null
	if ap != null:
		for nm in ap.get_animation_list():
			var a := ap.get_animation(nm)
			if best == null or a.length > best.length:
				best = a
	return best

## The animation of a file, kept in memory until the file changes (opening a file
## again and again made the Studio slow).
static var _clips := {}
static func clip_of(path: String) -> Animation:
	var real := EditIO.override_path(path) if EditIO.has_override(path) else path
	var stamp := "%s|%d" % [real, FileAccess.get_modified_time(real) if FileAccess.file_exists(real) else 0]
	if _clips.has(path) and _clips[path][0] == stamp:
		return _clips[path][1]
	var src := scene_from(path)
	if src == null:
		return null
	var a := _clip(src)
	if a != null:
		a = a.duplicate(true)
	src.free()
	_clips[path] = [stamp, a]
	return a

## Builds the character: a holder Node3D, feet on the ground, scaled to its height, with
## one AnimationPlayer whose animations are named by slot. Meta: "anim", "def".
static func build(id: String) -> Node3D:
	var d := def(id)
	var holder := Node3D.new()
	holder.set_meta("def", d)
	var model: Node3D = null
	var src_anims := {}   # slot -> Animation
	if d.has("builtin"):
		model = scene_from(d["builtin"])
		if model != null:
			var ap0 := _player(model)
			for slot in d["map"]:
				if ap0 != null and ap0.has_animation(d["map"][slot]):
					src_anims[slot] = ap0.get_animation(d["map"][slot])
			for slot in PAGE_SLOTS:
				var pf := String(d.get("anims", {}).get(slot, {}).get("file", ""))
				if pf != "":
					var pa := clip_of(DIR + id + "/" + pf)
					if pa != null:
						src_anims[slot] = pa
	elif String(d.get("model", "")) != "":
		model = scene_from(DIR + id + "/" + d["model"])
		for slot in d.get("anims", {}):
			var f := String(d["anims"][slot].get("file", ""))
			if f == "":
				continue
			var a := _clip(model) if f == d["model"] else clip_of(DIR + id + "/" + f)
			if a != null:
				src_anims[slot] = a
	if model == null:
		return holder
	# The model must be the RIGGED one. If the picked file has no bones (the file sent to
	# Mixamo instead of the one that came back), take the body from an animation file
	# that was downloaded "With Skin".
	if _skel(model) == null and not d.has("builtin"):
		for slot in SLOTS:
			var f2 := String(d.get("anims", {}).get(slot, {}).get("file", ""))
			if f2 == "" or f2 == d["model"]:
				continue
			var cand := scene_from(DIR + id + "/" + f2)
			if cand != null and _skel(cand) != null and _has_skin(cand):
				model.free()
				model = cand
				holder.set_meta("model_from", f2)
				break
			if cand != null:
				cand.free()
	holder.add_child(model)
	# one clean player with slot names
	var skel := _skel(model)
	if skel == null and not src_anims.is_empty():
		holder.set_meta("problem", "no_bones")
	var old := _player(model)
	if old != null:
		model.remove_child(old) if old.get_parent() == model else old.get_parent().remove_child(old)
		old.queue_free()
	var ap := AnimationPlayer.new()
	ap.name = "Anim"
	model.add_child(ap)
	var lib := AnimationLibrary.new()
	var skel_path := String(model.get_path_to(skel)) if skel != null else ""
	# Mixamo sometimes numbers its bone prefix (mixamorig1_Hips in one file, mixamorig_Hips
	# in another): match bones by their plain name
	var by_plain := {}
	if skel != null:
		for i in skel.get_bone_count():
			by_plain[_plain(skel.get_bone_name(i))] = skel.get_bone_name(i)
	var hit_tracks := 0
	for slot in src_anims:
		var a: Animation = src_anims[slot].duplicate(true)
		if skel_path != "":
			for t in a.get_track_count():
				var bone := a.track_get_path(t).get_concatenated_subnames()
				if bone != "":
					if skel.find_bone(bone) < 0 and by_plain.has(_plain(bone)):
						bone = by_plain[_plain(bone)]
					if skel.find_bone(bone) >= 0:
						hit_tracks += 1
					a.track_set_path(t, NodePath(skel_path + ":" + bone))
		# walks and attacks stay on the spot (the game moves the fighter): a clip that
		# travels would slide away and jump back when it ends
		# (a move that steps out and comes back by itself says "travels")
		if slot in LOOPS or (slot in ATTACKS and not bool((d.get("anims", {}).get(slot, {}) as Dictionary).get("travels", false))):
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with("Hips") and a.track_get_key_count(t) > 0:
					# "up" in the hips' own space is wherever the hips rest above the root:
					# some files stand along Y, others (merged in Blender) along Z
					var up := 1
					if skel != null:
						var hb := skel.find_bone(a.track_get_path(t).get_concatenated_subnames())
						if hb >= 0 and skel.get_bone_rest(hb).origin.length() > 0.001:
							up = skel.get_bone_rest(hb).origin.abs().max_axis_index()
					var p0: Vector3 = a.track_get_key_value(t, 0)
					for k in a.track_get_key_count(t):
						var v: Vector3 = a.track_get_key_value(t, k)
						var keep := p0
						keep[up] = v[up]
						a.track_set_key_value(t, k, keep)
		a.loop_mode = Animation.LOOP_LINEAR if slot in LOOPS else Animation.LOOP_NONE
		lib.add_animation(slot, a)
	ap.add_animation_library("", lib)
	holder.set_meta("anim", ap)
	if skel != null and not src_anims.is_empty() and hit_tracks == 0:
		holder.set_meta("problem", "other_bones")
	# materials: image-to-3D models come a little metallic, which greys the colours
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				var mm: BaseMaterial3D = m.duplicate()
				mm.metallic = 0.0
				mm.roughness = 0.9
				mm.metallic_specular = 0.2
				mi.set_surface_override_material(i, mm)
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != holder:
			if n is Node3D:
				xf = n.transform * xf
			n = n.get_parent()
		var b: AABB = xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	# a skinned mesh's own box is in bind space (often lying down, in cm): measure the
	# skeleton instead, toes to top of the head
	if skel != null and skel.get_bone_count() > 5:
		var sx := Transform3D.IDENTITY
		var sn: Node = skel
		while sn != null and sn != holder:
			if sn is Node3D:
				sx = sn.transform * sx
			sn = sn.get_parent()
		var lo := INF
		var hi := -INF
		for i in skel.get_bone_count():
			var y: float = (sx * skel.get_bone_global_rest(i).origin).y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if hi - lo > 0.001:
			box = AABB(Vector3(0, lo, 0), Vector3(0, hi - lo, 0))
			first = false
	if not first and box.size.y > 0.001:
		var k := float(d.get("height", 2.2)) / box.size.y
		model.scale *= k
		model.position = model.position * k - Vector3(0, box.position.y * k, 0)
	if skel != null:
		holder.set_meta("skel", skel)
		Steps3D.add(holder, id, skel, ap)      # his steps back and aside
		_attach_all(holder, d, id, skel)
		Crown3D.dress(holder, id)
		if BattlePass.secret(id) == "mask" and BattlePass.masked(id):   # Musashi's face is a secret until the season's last week
			Mask3D.put(holder, BattlePass.mask_cracks(id))
	return holder

## The transform from a node up to (not including) the holder.
static func _chain(n: Node, holder: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != holder:
		if n is Node3D:
			xf = n.transform * xf
		n = n.get_parent()
	return xf

## The first bone whose name ends with this (Mixamo names: mixamorig_RightHand ...).
static func bone(skel: Skeleton3D, suffix: String) -> int:
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).ends_with(suffix):
			return i
	return -1

## Weapon in the right hand, shield on the left forearm: each its own model file, sized
## in metres and nudged into the grip by "pos" (metres) and "rot" (degrees).
static func _attach_all(holder: Node3D, d: Dictionary, id: String, skel: Skeleton3D) -> void:
	var ks := _chain(skel, holder).basis.get_scale().y
	if ks < 0.000001:
		return
	for slot in ATTACH:
		var at: Dictionary = d.get("attach", {}).get(slot, {})
		var f := String(at.get("file", ""))
		if f == "":
			continue
		var bi := bone(skel, String(at.get("bone", ATTACH[slot])))   # a bow sits in the LEFT hand
		if bi < 0:
			continue
		var item := scene_from(f if f.begins_with("res://") else DIR + id + "/" + f)
		if item == null:
			continue
		var ba := BoneAttachment3D.new()
		ba.name = "Attach_" + slot
		skel.add_child(ba)
		ba.bone_name = skel.get_bone_name(bi)
		var pivot := Node3D.new()
		ba.add_child(pivot)
		pivot.add_child(item)
		var box := AABB()
		var first := true
		for mi in item.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			var b: AABB = _chain(mi, pivot) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var longest := maxf(box.size.x, maxf(box.size.y, box.size.z)) if not first else 1.0
		var sc := float(at.get("size", 1.0)) / maxf(0.000001, longest)
		# the model's own middle sits on the bone, then "pos" moves it into the grip
		item.position -= box.get_center()
		pivot.scale = Vector3.ONE * (sc / ks)
		# "raw": pos is already in the bone's own units (measured on the model by the rig tool)
		pivot.position = _v3(at.get("pos", [0, 0, 0])) / (1.0 if at.get("raw", false) else ks)
		pivot.rotation_degrees = _v3(at.get("rot", [0, 0, 0]))
		pivot.set_meta("ks", ks)
		pivot.set_meta("longest", longest)
		# a bow's string is drawn by the game, so the other hand can pull it
		if at.has("string"):
			var bs := BowString3D.new()
			item.add_child(bs)
			bs.setup(at["string"], skel, holder, float(d.get("anims", {}).get("strike", {}).get("hit", 0.5)))
		# "up": the emblem's top in the pivot's space; the shield then keeps it upright
		if at.has("up"):
			var keep := Upright3D.new()
			keep.top = _v3(at["up"])
			keep.face = _v3(at.get("face", [1, 0, 0]))
			pivot.add_child(keep)
			item.reparent(keep, false)
		holder.set_meta("attach_" + slot, pivot)
		# a sword or a mace never sinks into the ground, whatever the move does
		if skel.get_bone_name(bi).ends_with("Hand") and not at.has("string"):
			BladeFloor3D.add(holder, skel, bi, pivot)

## The weapon this move strikes with: def "two_swords" holds a second sword in the shield's
## place, and strike2 is the left hand's cut. null = nothing in his hand.
static func striker(holder: Node3D, move: String) -> Node3D:
	if move == "strike2" and holder.has_meta("attach_shield") and bool((holder.get_meta("def", {}) as Dictionary).get("two_swords", false)):
		return holder.get_meta("attach_shield")
	return holder.get_meta("attach_weapon") if holder.has_meta("attach_weapon") else null

## Size / place / turn of a held thing, without building the character again.
static func place_attach(holder: Node3D, slot: String, at: Dictionary) -> void:
	if not holder.has_meta("attach_" + slot):
		return
	var pivot: Node3D = holder.get_meta("attach_" + slot)
	var ks: float = pivot.get_meta("ks")
	pivot.scale = Vector3.ONE * (float(at.get("size", 1.0)) / maxf(0.000001, pivot.get_meta("longest")) / ks)
	pivot.position = _v3(at.get("pos", [0, 0, 0])) / ks
	pivot.rotation_degrees = _v3(at.get("rot", [0, 0, 0]))

static func _v3(a) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO

## A hit zone's numbers: the saved ones, or the defaults for this character's height.
static func zone_def(d: Dictionary, z: String) -> Dictionary:
	var k := float(d.get("height", 2.2)) / 1.8
	var base: Dictionary = ZONE_DEF[z]
	var out := {"r": base["r"] * k, "up": base["up"] * k, "fwd": base["fwd"] * k}
	var saved: Dictionary = d.get("zones", {}).get(z, {})
	for key in saved:
		out[key] = float(saved[key])
	return out

## Where the hit zones are right now (the character must be in the scene): balls that
## follow the bones. [{"zone", "pos", "r"}]
static func zones(holder: Node3D) -> Array:
	var out := []
	if not holder.has_meta("skel") or not holder.is_inside_tree():
		return out
	var skel: Skeleton3D = holder.get_meta("skel")
	var d: Dictionary = holder.get_meta("def", {})
	var gb := holder.global_basis
	for z in ZONES:
		var zd := zone_def(d, z)
		var off: Vector3 = gb.y.normalized() * zd["up"] + gb.z.normalized() * zd["fwd"]
		var seen := false
		for nm in ZONE_BONES[z]:
			var bi := bone(skel, nm)
			if bi < 0:
				continue
			# the chest is one ball: the first spine bone found
			if z == "chest" and seen:
				break
			seen = true
			out.append({"zone": z, "pos": skel.global_transform * skel.get_bone_global_pose(bi).origin + off, "r": zd["r"]})
	return out

## Which zone a straight shot or blade path from a to b touches first ("" = a miss).
static func zone_hit(holder: Node3D, a: Vector3, b: Vector3) -> String:
	var best := ""
	var best_d := INF
	for z in zones(holder):
		var hit := Geometry3D.segment_intersects_sphere(a, b, z["pos"], z["r"])
		if hit.size() > 0 and a.distance_to(hit[0]) < best_d:
			best_d = a.distance_to(hit[0])
			best = z["zone"]
	return best

## What happens between two moments (0..1) of a slot's animation: the saved events, and
## {"kind": "hit"} when an attack reaches its hit moment.
static func events_in(holder: Node3D, slot: String, p0: float, p1: float) -> Array:
	var out := []
	var a: Dictionary = holder.get_meta("def", {}).get("anims", {}).get(slot, {})
	if p1 < p0:   # a looping animation went round
		return events_in(holder, slot, p0, 1.0001) + events_in(holder, slot, -0.0001, p1)
	if slot in ATTACKS:
		# a combo lands more than once: "hits" [0.2, 0.36 ...] instead of one "hit"
		for hv in a.get("hits", [a.get("hit", 0.5)]):
			var h := float(hv)
			if h > p0 and h <= p1:
				out.append({"kind": "hit", "t": h})
	for e in a.get("events", []):
		var t := float(e.get("t", 0.0))
		if t > p0 and t <= p1:
			out.append(e)
	return out

## Where a clip stops and waits (0..1), or -1: a guard made of a one-shot block move.
static func hold_of(holder: Node3D, slot: String) -> float:
	var d: Dictionary = holder.get_meta("def", {})
	return float(d.get("anims", {}).get(slot, {}).get("hold", -1.0))

static func speed_of(holder: Node3D, slot: String) -> float:
	var d: Dictionary = holder.get_meta("def", {})
	return float(d.get("anims", {}).get(slot, {}).get("speed", 1.0))

## The stand of a game page ("lobby", "skills", "tree"): his own file for that page,
## or the battle idle when the Studio has none yet. "" = he cannot stand at all.
static func page_idle(holder: Node3D, page: String) -> String:
	var ap: AnimationPlayer = holder.get_meta("anim") if holder.has_meta("anim") else null
	if ap == null:
		return ""
	for nm in ["idle_" + page, "idle"]:
		if ap.has_animation(nm):
			return nm
	return ""

## All his standing moves for a page, the page's own first: they take turns there.
static func page_idles(holder: Node3D, page: String) -> Array:
	var ap: AnimationPlayer = holder.get_meta("anim") if holder.has_meta("anim") else null
	var out: Array = []
	if ap == null:
		return out
	for nm in ["idle_" + page] + IDLES:
		if ap.has_animation(nm) and not out.has(nm):
			out.append(nm)
	return out

## The 3D character that stands for a game commander (its 2D rig id or commander id), or "".
static func for_commander(who: String) -> String:
	for id in ids():
		if who.to_lower().contains(id):
			return id
	return ""
