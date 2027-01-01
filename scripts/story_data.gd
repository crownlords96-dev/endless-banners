class_name StoryData
extends RefCounted
## Map mission stories (Yahya, Dec 16): ONE world map for every civilization, and
## every 30 stages a new civilization's chapter starts (Arabia first). Each stage
## opens with a short scene: a Gemini background, our rigged characters standing
## on it, and written dialogue (voices come later from the Rig Editor's Voice lines
## page, key "story_<stage>_<line>", see scripts/story_scene.gd).
##
## CAST: id -> {n: shown name, rig: Rig Editor character ("" = voice only, no body)}
##   "hero" is the player's own first hero; "{hero}" in a line = the account name.
##   "narrator" has no name ribbon and no body.
## SCENES: stage -> {
##   n: title, bg: background id (BGS), night: darker light,
##   left: cast ids standing on the left (facing right), right: cast on the right,
##   foe: {cast: cast id | n: name, cls: class or "same" (the hero's own class), rig: optional,
##         caster: true = the land's Bladecaster fights, whatever the class},
##   lines: [[who, words], ...]  shown before the duel,
##   win: [[who, words], ...]    shown after the duel is won (optional) }
## A speaker who is not in left/right speaks off screen (name ribbon only).

const CHAPTER_LEN := 30

## Chapter order on the one world map (my proposal, following the shards' trail:
## north from Arabia, west across the sea, then east along the Silk Road).
const CHAPTERS := [
	{"civ": "arabia", "n": "Sands of the First Shard"},
	{"civ": "ottomans", "n": "Banners of the North"},
	{"civ": "byzantium", "n": "The Golden City"},
	{"civ": "sparta", "n": "The Bronze Wall"},
	{"civ": "spain", "n": "Fire Across the Sea"},
	{"civ": "china", "n": "The Silk Road Shard"},
	{"civ": "korea", "n": "Turtle Ships"},
	{"civ": "japan", "n": "The Last Island"},
]

## Scene places: Gemini layers in assets/art/story/<id>/ (tools/story_bg_from_gemini.py),
## or one picture assets/art/story/<id>.png; a coloured sky until any art is in.
## life (story_bg.gd), in the 960x540 layer picture:
##   particles: how many, p_area [x,y,w,h] where they drift, p_vel [vx,vy] px/s, p_scale, p_alpha
##   sparkles: how many twinkles in s_area on layer s_layer
##   birds: true/false, bird_y; mover: {y, speed, dir 1/-1, fall, layer, s, wait}
## fx: fixed animations once the art is in: [anim name, x, y (bottom centre), scale, layer, flip, alpha]
##   cloud_y [top, bottom] band the clouds are spread over, cloud_s their scale
const BGS := {
	"oasis": {"n": "Desert oasis", "sky": ["#f0a860", "#ffe2a8"], "ground": "#d9b070",
		# Yahya's Gemini art (Dec 18): ripples on the pond, dust puffs on the sand, sand + palm leaves drifting
		"fx": [["ripple", 440, 352, 0.4, "mid", false, 0.35], ["ripple", 600, 340, 0.32, "mid", false, 0.3], ["ripple", 515, 364, 0.3, "mid", false, 0.3]],
		"floor": 0.86, "life": {"particles": 10, "p_area": [0, 250, 960, 260], "p_vel": [38, -3], "p_scale": 0.33, "sparkles": 4, "s_area": [120, 395, 720, 100], "s_layer": "near",
			"s_scale": 0.7, "birds": false, "cloud_y": [10, 140], "cloud_s": 0.7}},
	"dunes": {"n": "Sea of dunes", "sky": ["#e8915a", "#ffd9a0"], "ground": "#e0a866", "fx": [],
		"life": {"particles": 40, "p_area": [0, 250, 960, 290], "p_vel": [110, -6], "sparkles": 6, "s_area": [0, 330, 960, 80], "s_layer": "far",
			"birds": true, "bird_y": 70, "mover": {"y": 420, "speed": 40, "dir": 1, "layer": "mid", "s": 0.8, "wait": 5}}},
	"fortress": {"n": "Fortress of Saladin", "sky": ["#6fa8dc", "#f6e2b4"], "ground": "#b89060", "fx": [],
		"life": {"particles": 12, "p_area": [0, 150, 960, 330], "p_vel": [12, -5], "p_alpha": 0.6, "sparkles": 6, "s_area": [100, 150, 760, 150], "s_layer": "mid",
			"birds": true, "bird_y": 80, "mover": {"y": 70, "speed": 25, "dir": -1, "layer": "sky", "s": 0.7, "wait": 8}}},
	"fortress_night": {"n": "Fortress at night", "sky": ["#141a3a", "#4a3c60"], "ground": "#4a3a34", "fx": [],
		"life": {"particles": 16, "p_area": [0, 120, 960, 400], "p_vel": [8, -30], "sparkles": 24, "s_area": [0, 10, 960, 170], "s_layer": "sky",
			"birds": true, "bird_y": 100, "mover": {"y": 40, "speed": 260, "dir": -1, "fall": 60, "layer": "sky", "s": 0.6, "wait": 9}}},
	"souq": {"n": "Market of Zahra", "sky": ["#7ab4e0", "#f8e6c0"], "ground": "#c09868", "fx": [],
		"life": {"particles": 14, "p_area": [0, 260, 960, 270], "p_vel": [18, -8], "p_alpha": 0.7, "sparkles": 8, "s_area": [60, 160, 840, 200], "s_layer": "mid",
			"birds": true, "bird_y": 70, "mover": {"y": 60, "speed": 14, "dir": 1, "layer": "sky", "s": 0.6, "wait": 10}}},
	"canyon": {"n": "The Rose Canyon", "sky": ["#d8744c", "#f6d090"], "ground": "#b0603e", "fx": [],
		"life": {"particles": 22, "p_area": [0, 0, 960, 520], "p_vel": [6, 55], "sparkles": 6, "s_area": [380, 170, 200, 120], "s_layer": "far",
			"birds": true, "bird_y": 60, "mover": {"y": 110, "speed": 35, "dir": 1, "layer": "mid", "s": 0.9, "wait": 7}}},
	"salt_flats": {"n": "Salt Flats at night", "sky": ["#0e1430", "#3a4a78"], "ground": "#9aa8c0", "fx": [],
		"life": {"particles": 20, "p_area": [0, 360, 960, 170], "p_vel": [30, -3], "p_alpha": 0.7, "sparkles": 34, "s_area": [0, 10, 960, 230], "s_layer": "sky",
			"birds": false, "mover": {"y": 30, "speed": 300, "dir": 1, "fall": 70, "layer": "sky", "s": 0.6, "wait": 6}}},
	"port": {"n": "Harbor of Mirsa", "sky": ["#5a8ec8", "#f0c890"], "ground": "#8a6a48", "fx": [],
		"life": {"particles": 14, "p_area": [0, 300, 960, 230], "p_vel": [25, -12], "p_alpha": 0.6, "sparkles": 16, "s_area": [0, 330, 960, 90], "s_layer": "far",
			"birds": true, "bird_y": 110, "mover": {"y": 360, "speed": 10, "dir": -1, "layer": "far", "s": 0.7, "wait": 6}}},
	"iram": {"n": "Iram, City of Pillars", "sky": ["#141a3a", "#5a4a80"], "ground": "#6a5a6a", "fx": [],
		"life": {"particles": 26, "p_area": [0, 100, 960, 430], "p_vel": [4, -22], "sparkles": 26, "s_area": [0, 10, 960, 320], "s_layer": "far",
			"birds": true, "bird_y": 90, "mover": {"y": 160, "speed": 18, "dir": 1, "layer": "mid", "s": 0.7, "wait": 6}}},
}

const CAST := {
	"hero": {"n": "{hero}", "rig": "hero"},
	"narrator": {"n": "Narrator", "rig": ""},
	"veil": {"n": "Iron Veil soldiers", "rig": ""},   # voice of every nameless foe
	# Arabia
	"saladin": {"n": "Saladin", "rig": "foe_saladin"},
	"zaid": {"n": "Zaid ibn Tariq", "rig": "foe_zaid_ibn_tariq"},
	"hamid": {"n": "Old Hamid", "rig": ""},      # map-only story character (no body yet)
	"barber": {"n": "Barber the Sandflayer", "rig": "foe_barber"},
	"aber": {"n": "Aber the Pikebreaker", "rig": "foe_aber"},
	"caspar": {"n": "Caspar the Black Lance", "rig": "foe_caspar"},
	"warden": {"n": "The Iron Warden", "rig": "foe_armored"},
	"qadir": {"n": "Vizier Qadir", "rig": "foe_crown_knight"},
	"sarrak": {"n": "Captain Sarrak", "rig": ""},   # placeholder: a random Shooters foe
}

const SCENES := {
	# ---------------- Chapter I: Arabia, Sands of the First Shard ----------------
	1: {"n": "The Oasis Road", "bg": "oasis", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Raider", "cls": "infantry"},
		"lines": [
			["narrator", "The Crown of Ages broke into ninety-six shards. The first one fell into the sands of Arabia."],
			["zaid", "Keep your blade up, traveler. Masked riders have circled this oasis since dawn."],
			["hero", "I am {hero}. I came for the crown shard, not for trouble."],
			["zaid", "Then trouble came for you. Here they are!"],
			["foe", "The Iron Veil takes this water. Hand it over, or die thirsty!"],
		]},
	2: {"n": "Zaid's Question", "bg": "oasis", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Scout", "cls": "spears"},
		"lines": [
			["zaid", "You fight well for a stranger. I am Zaid ibn Tariq, the shield of the desert."],
			["zaid", "These masked dogs carry the mark of a broken crown. Who sends them?"],
			["hero", "The Iron Veil. Whoever leads them wants the same shard I do."],
			["foe", "There is the stranger who cut down our raiders. Get them!"],
		]},
	3: {"n": "The Raider's Map", "bg": "oasis", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Archer", "cls": "shooters"},
		"lines": [
			["narrator", "Among the fallen raiders lies a torn map, marked with a crown."],
			["zaid", "This mark... the City of Pillars. Iram, the lost city under the sand."],
			["hero", "So the shard sleeps in Iram. And the Veil knows the way."],
			["zaid", "Arrows on the ridge! Get down!"],
			["foe", "No one leaves this oasis with that map!"],
		]},
	4: {"n": "Sea of Dunes", "bg": "dunes", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Rider", "cls": "knight"},
		"lines": [
			["zaid", "Three days across the dunes to the Fortress of Saladin. Drink little, speak less."],
			["hero", "Riders on the dune crest. They followed our tracks."],
			["foe", "The Vizier pays gold for every head. Yours will do nicely!"],
			["zaid", "The Vizier? So the snake has a name now."],
		]},
	5: {"n": "The Sandflayer", "bg": "dunes", "left": ["hero", "zaid"], "right": ["barber"],
		"foe": {"cast": "barber", "cls": "infantry"},
		"lines": [
			["narrator", "A sandstorm rises. Out of it walks the captain of the raiders."],
			["barber", "I am Barber the Sandflayer. I skin those who steal from the Iron Veil."],
			["zaid", "We stole nothing. You hunted us like goats."],
			["barber", "Give me the map, stranger, and I will make it quick."],
			["hero", "Come and take it."],
		],
		"win": [
			["barber", "You fight like the old champions... The Vizier will not forgive this."],
			["zaid", "The Vizier again. Saladin must hear of this."],
		]},
	6: {"n": "Fortress of Saladin", "bg": "fortress", "left": ["hero", "zaid"], "right": ["saladin", "foe"],
		"foe": {"n": "Fortress Champion", "cls": "armored"},
		"lines": [
			["saladin", "Zaid, my old friend. And who walks beside you?"],
			["zaid", "{hero}, a stranger who brought down the Sandflayer."],
			["saladin", "Then let my champion test your strength. A friendly duel, nothing more."],
			["foe", "Do not hold back. I will not."],
		]},
	7: {"n": "Shadows on the Walls", "bg": "fortress_night", "night": true, "left": ["hero"], "right": ["foe"],
		"foe": {"n": "Veil Spy", "cls": "shooters"},
		"lines": [
			["saladin", "Someone opened our small gate last night. A traitor hides among my guards."],
			["hero", "Leave it to me. I will watch the walls tonight."],
			["narrator", "At midnight, a cloaked figure lights a signal fire on the tower."],
			["foe", "You saw too much, outsider!"],
		]},
	8: {"n": "Night Assault", "bg": "fortress_night", "night": true, "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Veil Raider", "cls": "infantry"},
		"lines": [
			["zaid", "The signal fire brought them! Ladders on the east wall!"],
			["saladin", "Every blade to the wall! {hero}, hold the stairs!"],
			["hero", "None of them will pass."],
		]},
	9: {"n": "The Vizier's Secret", "bg": "fortress", "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Traitor Guard", "cls": "knight"},
		"lines": [
			["saladin", "The spy wore my own colors. He served Qadir, my old vizier."],
			["saladin", "Qadir read the old scrolls. He believes whoever holds all ninety-six shards rules every land under the sun."],
			["hero", "Then he must never find the first one."],
			["foe", "Long live the Vizier! This fortress falls tonight!"],
		]},
	10: {"n": "Siege of the Gate", "bg": "fortress", "left": ["hero", "saladin", "zaid"], "right": ["aber"],
		"foe": {"cast": "aber", "cls": "spears"},
		"lines": [
			["narrator", "At dawn, the army of the Iron Veil stands before the gate. At its head walks a giant with a spear."],
			["aber", "I am Aber the Pikebreaker. Open the gate, Saladin, and your people live."],
			["saladin", "My people stand behind me, not behind a gate."],
			["hero", "Let me answer him."],
		],
		"win": [
			["aber", "Qadir went ahead... to the city of Zahra... to buy the road to Iram..."],
			["saladin", "Then we ride to Zahra. {hero}, from today you ride with us."],
		]},
	11: {"n": "The Market of Zahra", "bg": "souq", "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Market Thug", "cls": "infantry"},
		"lines": [
			["zaid", "Zahra, the city of a thousand stalls. Every secret here has a price."],
			["saladin", "We need Old Hamid, the mapmaker. He drew every road in the desert."],
			["foe", "Strangers asking for Hamid? That will cost you your purses... and your teeth."],
		]},
	12: {"n": "Thieves' Alley", "bg": "souq", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Guild Slinger", "cls": "shooters"},
		"lines": [
			["narrator", "A thief snatches the raider's map and runs into the alleys."],
			["hero", "The map! Stop!"],
			["foe", "The Thieves' Guild thanks you for the gift!"],
			["zaid", "Go! I will cut through the side street!"],
		]},
	13: {"n": "Rooftop Chase", "bg": "souq", "left": ["hero"], "right": ["foe"],
		"foe": {"n": "Guild Spearman", "cls": "spears"},
		"lines": [
			["zaid", "Up on the roofs! The thief runs for the old tower!"],
			["hero", "I have the map back. But who waits at the top?"],
			["foe", "The Guild Master wants a word with you. A sharp word."],
		]},
	14: {"n": "Old Hamid", "bg": "souq", "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Veil Assassin", "cls": "knight", "caster": true},
		"lines": [
			["hamid", "Put down your swords, children. I am Hamid, and I drew that map forty years ago."],
			["hamid", "Iram sleeps beyond the Rose Canyon and the Salt Flats. Only the Seal of Sela opens its door."],
			["saladin", "Then we go to Sela, the Rose City."],
			["hamid", "Careful. The Vizier's men came here an hour ago. They are still in my house."],
			["foe", "The old man talks too much. Silence him!"],
		]},
	15: {"n": "The Black Lance", "bg": "souq", "left": ["hero", "zaid"], "right": ["caspar"],
		"foe": {"cast": "caspar", "cls": "knight"},
		"lines": [
			["narrator", "In the great square of Zahra, a black knight blocks the road."],
			["caspar", "Caspar the Black Lance. Never beaten in a hundred duels."],
			["caspar", "Qadir promised me a kingdom when the crown is whole. You stand between me and my throne."],
			["hero", "Then today you lose your first duel."],
		],
		"win": [
			["caspar", "This is not the end. Caspar always comes back."],
			["zaid", "He ran like a jackal. We ride for Sela."],
		]},
	16: {"n": "The Rose Canyon", "bg": "canyon", "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Scout", "cls": "spears"},
		"lines": [
			["saladin", "Sela, the Rose City. Its halls are carved into the mountain itself."],
			["zaid", "Beautiful. And a perfect place for an ambush."],
			["foe", "Signal the Warden! They are in the canyon!"],
		]},
	17: {"n": "Falcon Watchers", "bg": "canyon", "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Veil Falconer", "cls": "shooters"},
		"lines": [
			["hero", "Falcons above us. They are watching every step."],
			["saladin", "The Veil trains them to carry messages. Bring down their master."],
			["foe", "My birds see everything. And now they will see you fall."],
		]},
	18: {"n": "The Riddle of the Seal", "bg": "canyon", "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Canyon Guardian", "cls": "armored"},
		"lines": [
			["narrator", "Above the great carved gate, old words are cut into the stone."],
			["saladin", "\"Only one who fights for others may carry the Seal.\""],
			["hero", "Then I fight for everyone who lives in these lands."],
			["narrator", "The stone door shakes. A guardian of old steps out to test those words."],
		]},
	19: {"n": "Zaid Falls", "bg": "canyon", "left": ["hero", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Lancer", "cls": "knight"},
		"lines": [
			["narrator", "A rockslide crashes down. Zaid is trapped under the stones."],
			["zaid", "My leg... Go on, {hero}. I will only slow you down."],
			["hero", "I am not leaving you here."],
			["foe", "Two for the price of one! The Warden will be pleased."],
		]},
	20: {"n": "The Iron Warden", "bg": "canyon", "left": ["hero", "zaid"], "right": ["warden"],
		"foe": {"cast": "warden", "cls": "armored"},
		"lines": [
			["warden", "I am the Iron Warden. No one has ever passed my gate."],
			["warden", "The Seal of Sela belongs to Qadir now. Come and take it from my iron hands."],
			["zaid", "Break him, {hero}! Do it for both of us!"],
		],
		"win": [
			["narrator", "The Iron Warden falls. In his gauntlet lies the Seal of Sela, a stone sun glowing with golden light."],
			["saladin", "The Seal is ours. Now the Salt Flats, and then Iram."],
		]},
	21: {"n": "The Salt Flats", "bg": "salt_flats", "night": true, "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Rider", "cls": "knight"},
		"lines": [
			["saladin", "The Salt Flats. By day the sun burns. By night the cold bites."],
			["zaid", "My leg holds. I would not miss the end of this story."],
			["foe", "Riders, circle them! No fire, no water, no mercy!"],
		]},
	22: {"n": "Mirage", "bg": "salt_flats", "night": true, "left": ["hero"], "right": ["foe"],
		"foe": {"n": "Shadow of {hero}", "cls": "same"},
		"lines": [
			["narrator", "Under the moon the salt begins to shine. The first shard is close, and its power wakes."],
			["hero", "Zaid? Saladin? Where did you go?"],
			["qadir", "Do you see yourself, {hero}? The shard shows every warrior their own shadow."],
			["foe", "I am everything you fear to become."],
		]},
	23: {"n": "Riders of the Veil", "bg": "salt_flats", "night": true, "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Captain", "cls": "knight"},
		"lines": [
			["saladin", "{hero}! You were gone for an hour, fighting the empty air."],
			["hero", "It was the shard. Qadir is using its power."],
			["zaid", "Then we must hurry. Look, the Veil army marches to the coast."],
			["foe", "Stop them before they reach the harbor!"],
		]},
	24: {"n": "Harbor of Mirsa", "bg": "port", "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Sailor", "cls": "infantry"},
		"lines": [
			["zaid", "Ships with black sails. Qadir brought an army by sea."],
			["saladin", "If they land, they reach Iram before us. We must burn the fleet."],
			["foe", "Strangers on the dock! Cut them down!"],
		]},
	25: {"n": "Captain of the Black Sails", "bg": "port", "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"cast": "sarrak", "cls": "shooters"},
		"lines": [
			["foe", "Captain Sarrak of the Black Sails. My arrows never miss twice."],
			["foe", "Qadir waits in Iram. He crowns himself when the moon is full. That is tonight."],
			["hero", "Then I have no time to waste on you."],
		],
		"win": [
			["narrator", "The black ships burn. The Iron Veil has lost its fleet."],
			["saladin", "To Iram. Tonight we end this."],
		]},
	26: {"n": "Iram, City of Pillars", "bg": "iram", "night": true, "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Guard", "cls": "spears"},
		"lines": [
			["narrator", "The Seal of Sela glows. The sand opens, and a lost city rises under the full moon."],
			["zaid", "Iram... My grandfather told me tales of this place. I never believed him."],
			["saladin", "Stay close. Qadir has turned this city into a fortress."],
			["foe", "No one disturbs the Vizier's crowning!"],
		]},
	27: {"n": "Guardians of Stone", "bg": "iram", "night": true, "left": ["hero", "saladin"], "right": ["foe"],
		"foe": {"n": "Stone Guardian", "cls": "armored"},
		"lines": [
			["narrator", "The shard's power wakes the old guardians of Iram."],
			["hero", "The statues... they are moving!"],
			["saladin", "They do not serve Qadir. They serve the shard. Show them who is worthy!"],
		]},
	28: {"n": "Zaid Holds the Gate", "bg": "iram", "night": true, "left": ["hero", "saladin", "zaid"], "right": ["foe"],
		"foe": {"n": "Veil Elite", "cls": "knight", "caster": true},
		"lines": [
			["zaid", "The whole Veil army is behind us! I will hold this gate."],
			["saladin", "Zaid, you are hurt!"],
			["zaid", "A shield of the desert does not need two good legs. Go, both of you!"],
			["foe", "Crush the old shield and chase the rest!"],
		]},
	29: {"n": "Caspar Returns", "bg": "iram", "night": true, "left": ["hero", "saladin"], "right": ["caspar"],
		"foe": {"cast": "caspar", "cls": "knight"},
		"lines": [
			["caspar", "I told you. Caspar always comes back."],
			["caspar", "Qadir is a madman. But a madman with a kingdom to give."],
			["hero", "There is no kingdom in a broken crown. Step aside."],
			["caspar", "Never!"],
		]},
	30: {"n": "The Hollow Crown", "bg": "iram", "night": true, "left": ["hero", "saladin"], "right": ["qadir"],
		"foe": {"cast": "qadir", "cls": "infantry"},
		"lines": [
			["narrator", "At the heart of Iram, Qadir stands in armor of black gold. The first shard burns on his brow."],
			["qadir", "Saladin, my old master. You are just in time to kneel."],
			["saladin", "The shard is eating you alive, Qadir. Put it down."],
			["qadir", "Ninety-six shards. One crown. One king. And it begins with me!"],
			["hero", "It ends with you."],
		],
		"win": [
			["narrator", "The black armor cracks. The first shard falls into your hand, warm as the desert sun."],
			["qadir", "Ninety-five more... and the others are already hunting them..."],
			["saladin", "You fought for my people like one of us, {hero}. Arabia stands with your banner."],
			["zaid", "North, past the mountains, the Ottoman banners are moving. The second shard has woken."],
			["narrator", "Shard 1 of 96. Chapter I complete."],
		]},
}

## The chapter a stage belongs to (0-based), -1 past the last written chapter.
static func chapter_of(stage: int) -> int:
	var c := int((stage - 1) / CHAPTER_LEN)
	return c if c >= 0 and c < CHAPTERS.size() else -1

## Whose land a stage is in: the chapters in their order, then Egypt and Scotland, then
## round again.
static func civ_of(stage: int) -> String:
	var order: Array = CHAPTERS.map(func(c): return String(c["civ"])) + ["egypt", "scotland"]
	return String(order[int(maxi(0, stage - 1) / CHAPTER_LEN) % order.size()])

## The land's Bladecaster (Yahya, Jan 1) stands where the stage's foe is a shooter: "" on
## every other stage, on the boss stages and in chapter 1's oasis, which the ghosts hold.
static func bladecaster(stage: int, cls: String) -> String:
	var f: Dictionary = scene(stage).get("foe", {})
	if stage <= 10 or stage % 5 == 0 or String(f.get("cls", "")) == "same":
		return ""
	if cls != "shooters" and not f.get("caster", false):
		return ""
	var id := "bc_" + civ_of(stage)
	return id if Char3D.BUILTIN.has(id) else ""

static func scene(stage: int) -> Dictionary:
	var s = SCENES.get(stage, {})
	return s if s is Dictionary else {}

static func has(stage: int, part := "lines") -> bool:
	return not (scene(stage).get(part, []) as Array).is_empty()

## The voice key of a line, for the Rig Editor's Voice lines page.
static func voice_key(stage: int, part: String, i: int) -> String:
	return "story_%d_%s%d" % [stage, "w" if part == "win" else "", i + 1]

## Who records a line: the speaker's rig id, or story_<cast id> for voice-only cast.
## The hero has no fixed voice (empty): every player's hero is different.
static func voice_who(stage: int, who: String) -> String:
	if who == "hero":
		return ""
	if who == "foe":
		var f: Dictionary = scene(stage).get("foe", {})
		if f.has("cast"):
			who = String(f["cast"])
		else:
			who = "veil"   # nameless soldiers share one voice
	var c: Dictionary = CAST.get(who, {})
	var r := String(c.get("rig", ""))
	return r if r != "" and r != "hero" else "story_" + who

## Every story line a voice belongs to: [[key, stage, words], ...], for the Voice lines page.
static func lines_of(voice: String) -> Array:
	var out := []
	var stages := SCENES.keys()
	stages.sort()
	for st in stages:
		for part in ["lines", "win"]:
			var ls: Array = scene(st).get(part, [])
			for i in ls.size():
				if voice_who(st, String(ls[i][0])) == voice:
					out.append([voice_key(st, part, i), st, String(ls[i][1])])
	return out

## Voice-only story characters (no rig), for the Voice lines page list.
static func voice_only() -> Array:
	var out := []
	for id in CAST:
		if String(CAST[id].get("rig", "")) == "":
			out.append({"id": "story_" + String(id), "n": String(CAST[id]["n"])})
	return out
