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
		"seljuk"
	]
}
