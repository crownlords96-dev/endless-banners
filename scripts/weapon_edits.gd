## Written by the Rig Editor's Weapons list (tools/weapon_editor.gd). Data.build_weapons
## applies it on top of Data.SWORDS and Data.ARMORY. Edit it there, not by hand.
extends RefCounted

const W := {
	"edit": {

	},
	"add": [
		{
			"id": "new_sword",
			"cls": "infantry",
			"n": "CASER",
			"c": "#d0d0d8",
			"st": {
				"atk": 4,
				"cd": 1
			},
			"fx": "",
			"fd": "",
			"d": "",
			"icon": "res://assets/art/weapons_custom/new_sword.png",
			"civ": "BYZANTIUM",
			"uq": "overpower"
		},
		{
			"id": "new_sword_2",
			"cls": "infantry",
			"n": "osman",
			"civ": "ottomans",
			"c": "#a06e29",
			"st": {
				"atk": 4,
				"def": 2,
				"guard": 1,
				"gold": 1
			},
			"fx": "",
			"fd": "",
			"d": "Curved sabers (kilij / shamshir), composite recurve bows, lances, and round steel buckler shields (kalkan).",
			"icon": "res://assets/art/weapons_custom/new_sword_2.png",
			"uq": "bleed",
			"mo": "flash"
		},
		{
			"id": "new_sword_3",
			"cls": "infantry",
			"n": "ZAID IBN TARIQ",
			"civ": "ARABIA",
			"c": "#90989b",
			"st": {
				"atk": 8,
				"def": -2,
				"cd": 1,
				"guard": 1,
				"leech": 10,
				"start": 1
			},
			"fx": "",
			"fd": "",
			"d": "",
			"icon": "res://assets/art/weapons_custom/new_sword_3.png",
			"el": "ice",
			"uq": "bleed",
			"mo": "drop"
		},
		{
			"id": "antarah_bow",
			"cls": "shooters",
			"n": "Bow of Antarah",
			"civ": "ARABIA",
			"c": "#d4a24a",
			"st": {
				"atk": 7,
				"crit": 8
			},
			"fx": "Lion of Abs",
			"fd": "Hits can set the foe ablaze (Fire), critical hits make the foe bleed, and +8% critical chance.",
			"d": "The gold-capped desert bow of Antarah ibn Shaddad, the black knight of the tribe of Abs, who won his freedom with his arrows.",
			"icon": "res://assets/art/weapons_custom/antarah_bow.png",
			"el": "fire",
			"uq": "bleed",
			"mo": "flash"
		},
		{
			"id": "yi_seong_gye_bow",
			"cls": "shooters",
			"n": "Horn Bow of Taejo",
			"civ": "KOREA",
			"c": "#b8322a",
			"st": {
				"atk": 7,
				"crit": 7
			},
			"fx": "Undefeated General",
			"fd": "Hits can set the foe ablaze (Fire), critical hits make the foe bleed, and +7% critical chance.",
			"d": "The red horn bow of Yi Seong-gye, the frontier general who never lost a battle and founded Joseon as King Taejo.",
			"icon": "res://assets/art/weapons_custom/yi_seong_gye_bow.png",
			"el": "fire",
			"uq": "bleed",
			"mo": "flash"
		},
		{
			"id": "pelias_spear",
			"cls": "spears",
			"n": "Spear of Phthia",
			"civ": "SPARTA",
			"c": "#f0b43c",
			"st": {
				"atk": 7,
				"crit": 6
			},
			"fx": "Solar Gold",
			"fd": "Hits can set the foe ablaze (Fire), every 3rd hit you land deals 45% more damage, and +6% critical chance.",
			"d": "A long ash spear with a fluted leaf blade of golden bronze, carried by Pelias of Phthia at the head of his oath-bound spearmen.",
			"icon": "res://assets/art/weapons_custom/pelias_spear.png",
			"el": "fire",
			"uq": "overpower",
			"mo": "flash"
		},
		{
			"id": "kazenori_katana",
			"cls": "knight",
			"n": "Gale Saber of Kazenori",
			"civ": "JAPAN",
			"c": "#bfe3f2",
			"st": {
				"atk": 7,
				"crit": 6,
				"cd": 12
			},
			"fx": "Exile's Gale",
			"fd": "Hits can chill the foe (Ice), critical hits make the foe bleed, +6% critical chance and +12% critical damage.",
			"d": "The long, deeply curved cavalry saber of Kazenori, the Exile Blade, raised by mountain spirits and hunted by his own brother. It cuts with the howl of a mountain gale.",
			"icon": "res://assets/art/weapons_custom/kazenori_katana.png",
			"el": "ice",
			"uq": "bleed",
			"mo": "flash"
		},
		{
			"id": "wenwu_tide",
			"cls": "infantry",
			"n": "Unseen Tide",
			"civ": "CHINA",
			"c": "#c8a24a",
			"st": {
				"atk": 6,
				"def": 3,
				"guard": 10
			},
			"fx": "Foresight",
			"fd": "The first hit you take in every battle is fully blocked, and Guard blocks 10% more.",
			"d": "Master Wenwu's wide, double-edged bronze ritual broadsword. He ended a ten-year war without drawing it.",
			"icon": "res://assets/art/weapons_custom/wenwu_tide_sword.png",
			"uq": "ward"
		},
		{
			"id": "philip_sarissa",
			"cls": "spears",
			"n": "Sarissa of Philip",
			"civ": "MACEDON",
			"c": "#d8a84a",
			"st": {
				"atk": 6,
				"def": 5,
				"crit": 4
			},
			"fx": "Macedonian Phalanx",
			"fd": "Hits can shock the foe (Lightning), attackers take 20% of the damage they deal to you, and +4% critical chance.",
			"d": "The great two-handed pike of Philip II of Macedon, gold-banded and wrapped in royal purple. His phalanx held it in rows no army could break.",
			"icon": "res://assets/art/weapons_custom/philip_sarissa.png",
			"el": "lightning",
			"uq": "thorns",
			"mo": "flash"
		},
		{
			"id": "arslan_kilij",
			"cls": "knight",
			"n": "Sunmane Kilij",
			"civ": "OTTOMANS",
			"c": "#f2c14e",
			"st": {
				"atk": 7,
				"def": 4
			},
			"fx": "Lion Banner",
			"fd": "Hits can set the foe ablaze (Fire), once per duel you survive a killing blow with 1 health, and +4 defence.",
			"d": "The gilded kilij of Arslan, The Crimson Mane, its edge wreathed in solar-gold fire. He raised the Lion Banner with it and held the mountain passes.",
			"icon": "res://assets/art/weapons_custom/arslan_kilij.png",
			"el": "fire",
			"uq": "second",
			"mo": "flash"
		},
		{
			"id": "attila_bow",
			"cls": "shooters",
			"n": "Ashen Sky Bow",
			"civ": "OTTOMANS",
			"c": "#e0602a",
			"st": {
				"atk": 7,
				"crit": 6
			},
			"fx": "Sky-Forged Embers",
			"fd": "Hits can set the foe ablaze (Fire), every 3rd hit deals 45% more damage, and +6% critical chance.",
			"d": "The horn-and-sinew war bow of Tarkhan Attila, the Ashen Sky-Khan. Its arrows catch fire in the steppe wind and leave trails of ash.",
			"icon": "res://assets/art/weapons_custom/attila_bow.png",
			"el": "fire",
			"uq": "overpower",
			"mo": "flash"
		}
	],
	"hide": [
		"hussar",
		"kontos",
		"mamluk",
		"rajput",
		"tourney",
		"jineta",
		"novgorod",
		"seljuk",
		"dawn",
		"gladius",
		"jian",
		"oath",
		"damascus",
		"xiphos",
		"mist",
		"frostfang",
		"stars",
		"spatha",
		"moon",
		"steppe",
		"kilij",
		"dory",
		"iklwa",
		"yari",
		"guandao",
		"swiss",
		"tepoz",
		"trident",
		"gada",
		"kanabo",
		"lionmace",
		"corbin",
		"jarl",
		"shishpar",
		"purple",
		"peacock",
		"sun",
		"corsair",
		"serpent",
		"kush",
		"jade",
		"amber",
		"condor",
		"night",
		"frost",
		"bone",
		"hun",
		"elm",
		"ash"
	]
}
