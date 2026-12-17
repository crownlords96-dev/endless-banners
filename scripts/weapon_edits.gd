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
