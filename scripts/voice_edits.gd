## Written by the Rig Editor's Voice lines page (tools/voice_editor.gd). VoiceLines
## reads it: each character's battle entry line and move lines (MP3 files).
## Edit it there, not by hand.
extends RefCounted

const V := {
	"foe_saladin": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "res://assets/voice/chars/foe_saladin/entry.mp3",
				"t": "I am Salah ad-Din. Victory is but an hour of patience."
			},
			"storm_lance": {
				"f": "res://assets/voice/chars/foe_saladin/storm_lance.mp3",
				"t": "Like lightning at Hattin!"
			},
			"crescent_ride": {
				"f": "res://assets/voice/chars/foe_saladin/crescent_ride.mp3",
				"t": "Ride! The desert is ours!"
			},
			"thunder_fan": {
				"f": "res://assets/voice/chars/foe_saladin/thunder_fan.mp3",
				"t": "Egypt and Syria strike as one!"
			},
			"tidal_trample": {
				"f": "res://assets/voice/chars/foe_saladin/tidal_trample.mp3",
				"t": "No water for you, as at Hattin!"
			},
			"skyfall_charge": {
				"f": "res://assets/voice/chars/foe_saladin/skyfall_charge.mp3",
				"t": "The Horns of Hattin fall upon you!"
			},
			"maelstrom_gallop": {
				"f": "res://assets/voice/chars/foe_saladin/maelstrom_gallop.mp3",
				"t": "Surround them! None escape!"
			},
			"azure_wrath": {
				"f": "res://assets/voice/chars/foe_saladin/azure_wrath.mp3",
				"t": "Mercy for the fallen. Steel for the proud."
			},
			"ult": {
				"f": "res://assets/voice/chars/foe_saladin/ult.mp3",
				"t": "By the sword of Hattin!"
			}
		}
	},
	"foe_baybars": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "They called your army unbeatable. So was the last one."
			},
			"entry_2": {
				"f": "",
				"t": "I was sold for a few coins. Now I guard an empire."
			},
			"entry_3": {
				"f": "",
				"t": "Run, if you like. The trap is already closed."
			},
			"ground_slam": {
				"f": "",
				"t": "Feel the weight of Cairo!"
			},
			"shield_bash": {
				"f": "",
				"t": "Break against the Mamluks!"
			},
			"quake_wave": {
				"f": "",
				"t": "The earth of Ain Jalut!"
			},
			"iron_spin": {
				"f": "",
				"t": "No ring holds me!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Down come your walls!"
			},
			"titans_roar": {
				"f": "",
				"t": "Hear the panther!"
			},
			"ult": {
				"f": "",
				"t": "Close the trap!"
			}
		}
	},
	"foe_osman": {
		"chance": 40,
		"cd": 5,
		"db": 0,
		"lines": {
			"entry": {
				"f": "res://assets/voice/chars/foe_osman/entry.mp3",
				"t": ""
			},
			"crescent_tide": {
				"f": "res://assets/voice/chars/foe_osman/crescent_tide.mp3",
				"t": ""
			},
			"rising_fang": {
				"f": "res://assets/voice/chars/foe_osman/rising_fang.mp3",
				"t": ""
			},
			"entry_2": {
				"f": "res://assets/voice/chars/foe_osman/entry_2.mp3",
				"t": ""
			},
			"entry_3": {
				"f": "res://assets/voice/chars/foe_osman/entry_3.mp3",
				"t": ""
			},
			"entry_4": {
				"f": "res://assets/voice/chars/foe_osman/entry_4.mp3",
				"t": ""
			}
		}
	},
	"foe_robert_bruce": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Scotland is not yours to take."
			},
			"entry_2": {
				"f": "",
				"t": "I have fallen before. I always rise."
			},
			"entry_3": {
				"f": "",
				"t": "One blow of this axe is enough."
			},
			"crescent_tide": {
				"f": "",
				"t": "The loch rises!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, lion!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Feel the highland storm!"
			},
			"static_edge": {
				"f": "",
				"t": "Thunder over the glen!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Break their line!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Split them like de Bohun!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For the crown of Scone!"
			},
			"ult": {
				"f": "",
				"t": "Bannockburn!"
			}
		}
	},
	"foe_thutmose_iii": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Take this field, and we take a thousand cities."
			},
			"entry_2": {
				"f": "",
				"t": "The narrow road brought me to you."
			},
			"entry_3": {
				"f": "",
				"t": "Kneel to the falcon of the Two Lands."
			},
			"crescent_tide": {
				"f": "",
				"t": "The Nile rises!"
			},
			"rising_fang": {
				"f": "",
				"t": "Strike, cobra!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Drown in the flood!"
			},
			"static_edge": {
				"f": "",
				"t": "The sky answers me!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Seventeen storms!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "By the light of Ra!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Blue fire of Thebes!"
			},
			"ult": {
				"f": "",
				"t": "Megiddo falls today!"
			}
		}
	}
}
