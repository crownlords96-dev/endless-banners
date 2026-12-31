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
	"foe_cleopatra": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Rome sends soldiers. I send one arrow."
			},
			"entry_2": {
				"f": "",
				"t": "I am the Nile. You are only sand."
			},
			"entry_3": {
				"f": "",
				"t": "Bow now, and I may forget your name."
			},
			"piercing_arrow": {
				"f": "",
				"t": "Straight to the heart!"
			},
			"fan_volley": {
				"f": "",
				"t": "The hood opens!"
			},
			"fire_rain": {
				"f": "",
				"t": "Burn like the harbour!"
			},
			"frost_snare": {
				"f": "",
				"t": "Sleep, little serpent."
			},
			"storm_arrow": {
				"f": "",
				"t": "The sea wind is mine!"
			},
			"eagle_shot": {
				"f": "",
				"t": "From the top of the lighthouse!"
			},
			"ult": {
				"f": "",
				"t": "Night of the cobra!"
			}
		}
	},
	"foe_eulji_mundeok": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Your plans are clever. Be content, and go home."
			},
			"entry_2": {
				"f": "",
				"t": "You chased me this far. Did you ask why?"
			},
			"entry_3": {
				"f": "",
				"t": "The river is low today. Come and cross."
			},
			"crescent_tide": {
				"f": "",
				"t": "The water rises!"
			},
			"rising_fang": {
				"f": "",
				"t": "Tiger, leap!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn in the current!"
			},
			"static_edge": {
				"f": "",
				"t": "Lightning on the river!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Every wave is mine!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "The mountain falls!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Blue flame of the north!"
			},
			"ult": {
				"f": "",
				"t": "Open the river!"
			}
		}
	},
	"foe_gang_gamchan": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I am seventy. You have no excuse."
			},
			"entry_2": {
				"f": "",
				"t": "Young man, look at the river behind you."
			},
			"entry_3": {
				"f": "",
				"t": "I waited all winter for you."
			},
			"ground_slam": {
				"f": "",
				"t": "The hill moves!"
			},
			"shield_bash": {
				"f": "",
				"t": "Mind the old man!"
			},
			"quake_wave": {
				"f": "",
				"t": "Open the dam!"
			},
			"iron_spin": {
				"f": "",
				"t": "Still quick enough!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Down, like the rain!"
			},
			"titans_roar": {
				"f": "",
				"t": "Wake the mountains!"
			},
			"ult": {
				"f": "",
				"t": "Fall, my star!"
			}
		}
	},
	"foe_sejong": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I wrote a book about this. You should have read it."
			},
			"entry_2": {
				"f": "",
				"t": "A king who learns every day is hard to beat."
			},
			"entry_3": {
				"f": "",
				"t": "Come. The lesson is short."
			},
			"sunbolt_sweep": {
				"f": "",
				"t": "Read this line!"
			},
			"cyclone_twirl": {
				"f": "",
				"t": "Turn the page!"
			},
			"thunder_pike": {
				"f": "",
				"t": "Thunder, by design!"
			},
			"charging_thrust": {
				"f": "",
				"t": "Straight to the point!"
			},
			"heavens_spear": {
				"f": "",
				"t": "As I calculated!"
			},
			"sky_plunge": {
				"f": "",
				"t": "From the top shelf!"
			},
			"ult": {
				"f": "",
				"t": "Rocket carts, light the fuses!"
			}
		}
	},
	"foe_gorgo": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Come back with your shield. Or do not come back."
			},
			"entry_2": {
				"f": "",
				"t": "I read men faster than letters."
			},
			"entry_3": {
				"f": "",
				"t": "You talk too long for Sparta."
			},
			"crescent_tide": {
				"f": "",
				"t": "Short answer!"
			},
			"rising_fang": {
				"f": "",
				"t": "Stand up straight!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn and learn!"
			},
			"static_edge": {
				"f": "",
				"t": "Hold the line!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "No second warning!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Sparta answers!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Look closer!"
			},
			"ult": {
				"f": "",
				"t": "Lion of Laconia, hunt!"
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
