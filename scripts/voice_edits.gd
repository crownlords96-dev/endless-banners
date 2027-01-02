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
				"f": "res://assets/voice/chars/foe_baybars/entry.mp3",
				"t": "They called your army unbeatable. So was the last one."
			},
			"entry_2": {
				"f": "",
				"t": "I was sold for a few coins. Now I guard an empire."
			},
			"entry_3": {
				"f": "res://assets/voice/chars/foe_baybars/entry_3.mp3",
				"t": "Run, if you like. The trap is already closed."
			},
			"ground_slam": {
				"f": "res://assets/voice/chars/foe_baybars/ground_slam.mp3",
				"t": "Feel the weight of Cairo!"
			},
			"shield_bash": {
				"f": "",
				"t": "Break against the Mamluks!"
			},
			"quake_wave": {
				"f": "res://assets/voice/chars/foe_baybars/quake_wave.mp3",
				"t": "The earth of Ain Jalut!"
			},
			"iron_spin": {
				"f": "res://assets/voice/chars/foe_baybars/iron_spin.mp3",
				"t": "No ring holds me!"
			},
			"meteor_hammer": {
				"f": "res://assets/voice/chars/foe_baybars/meteor_hammer.mp3",
				"t": "Down come your walls!"
			},
			"titans_roar": {
				"f": "res://assets/voice/chars/foe_baybars/titans_roar.mp3",
				"t": "Hear the panther!"
			},
			"ult": {
				"f": "res://assets/voice/chars/foe_baybars/ult.mp3",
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
	"foe_imhotep": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I measured this ground. You will fall right there."
			},
			"entry_2": {
				"f": "",
				"t": "Kings are forgotten. Stone remembers."
			},
			"entry_3": {
				"f": "",
				"t": "I can heal you. After I defeat you."
			},
			"sunbolt_sweep": {
				"f": "",
				"t": "One clean line!"
			},
			"cyclone_twirl": {
				"f": "",
				"t": "Turn with the stars!"
			},
			"thunder_pike": {
				"f": "",
				"t": "The sky has weight!"
			},
			"charging_thrust": {
				"f": "",
				"t": "Straight as a plumb line!"
			},
			"heavens_spear": {
				"f": "",
				"t": "Reach for heaven!"
			},
			"sky_plunge": {
				"f": "",
				"t": "Down like a capstone!"
			},
			"ult": {
				"f": "",
				"t": "Rise, eternal stair!"
			}
		}
	},
	"foe_constantine": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "The sky already told me how this ends."
			},
			"entry_2": {
				"f": "",
				"t": "Four men shared the empire. I ended the sharing."
			},
			"entry_3": {
				"f": "",
				"t": "I build cities. You only burn them."
			},
			"crescent_tide": {
				"f": "",
				"t": "Over the bridge!"
			},
			"rising_fang": {
				"f": "",
				"t": "Rise with the sun!"
			},
			"riptide_spin": {
				"f": "",
				"t": "The river takes you!"
			},
			"static_edge": {
				"f": "",
				"t": "Feel the storm of Rome!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Hold nothing back!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Light, break the clouds!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Sun and steel!"
			},
			"ult": {
				"f": "",
				"t": "In this light, I win!"
			}
		}
	},
	"foe_belisarius": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Count your men. Then count them again after me."
			},
			"entry_2": {
				"f": "",
				"t": "I took Rome with less than this."
			},
			"entry_3": {
				"f": "",
				"t": "Stand behind the trench. It will not help you."
			},
			"ground_slam": {
				"f": "",
				"t": "The ground is my ally!"
			},
			"shield_bash": {
				"f": "",
				"t": "Iron first!"
			},
			"quake_wave": {
				"f": "",
				"t": "Hear a thousand hooves!"
			},
			"iron_spin": {
				"f": "",
				"t": "Ring of iron!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Down on your walls!"
			},
			"titans_roar": {
				"f": "",
				"t": "For the last legion!"
			},
			"ult": {
				"f": "",
				"t": "Cataphracts, charge!"
			}
		}
	},
	"foe_kusunoki": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "You counted a thousand men. Most of them are straw."
			},
			"entry_2": {
				"f": "",
				"t": "A small castle. A very long siege."
			},
			"entry_3": {
				"f": "",
				"t": "Seven lives, one loyalty."
			},
			"piercing_arrow": {
				"f": "",
				"t": "One breath, one arrow!"
			},
			"fan_volley": {
				"f": "",
				"t": "From every wall!"
			},
			"fire_rain": {
				"f": "",
				"t": "Fire on the slope!"
			},
			"frost_snare": {
				"f": "",
				"t": "Winter in the pass!"
			},
			"storm_arrow": {
				"f": "",
				"t": "Thunder over Chihaya!"
			},
			"eagle_shot": {
				"f": "",
				"t": "The crow sees all!"
			},
			"ult": {
				"f": "",
				"t": "Straw army, rise!"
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
	"foe_bali_bey": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "The border begins where I stand."
			},
			"entry_2": {
				"f": "",
				"t": "You heard hooves? That was an hour ago."
			},
			"entry_3": {
				"f": "",
				"t": "Two sabres. Count your steps."
			},
			"crescent_tide": {
				"f": "",
				"t": "Crescent, cut!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, wolf!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn with the wind!"
			},
			"static_edge": {
				"f": "",
				"t": "Teeth and steel!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Circle them!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Down from the hills!"
			},
			"azure_wrath": {
				"f": "",
				"t": "The river is ours!"
			},
			"ult": {
				"f": "",
				"t": "The crescent closes!"
			}
		}
	},
	"foe_digenes": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "My father was an emir, my mother a Roman. You are only lost."
			},
			"entry_2": {
				"f": "",
				"t": "This border has one guard. It is enough."
			},
			"entry_3": {
				"f": "",
				"t": "I fought a lion before breakfast."
			},
			"crescent_tide": {
				"f": "",
				"t": "One for my father!"
			},
			"rising_fang": {
				"f": "",
				"t": "One for my mother!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Both together!"
			},
			"static_edge": {
				"f": "",
				"t": "Run, little sparks!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "The river turns!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Even death must knock!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Two bloods, one blade!"
			},
			"ult": {
				"f": "",
				"t": "Five peaks, one fist!"
			}
		}
	},
	"foe_hwang_jin": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I saw this war three years ago."
			},
			"entry_2": {
				"f": "",
				"t": "You will not cross this wall."
			},
			"entry_3": {
				"f": "",
				"t": "Two blades. No step back."
			},
			"crescent_tide": {
				"f": "",
				"t": "River, rise!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, tiger!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Both edges, turn!"
			},
			"static_edge": {
				"f": "",
				"t": "Hold the line!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Close the gate!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "From the top of the wall!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For Jinju!"
			},
			"ult": {
				"f": "",
				"t": "Come closer. Look at it."
			}
		}
	},
	"foe_zir_salim": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Give me back my brother, and I will give you peace."
			},
			"entry_2": {
				"f": "",
				"t": "I was a poet. You made me this."
			},
			"entry_3": {
				"f": "",
				"t": "Forty years. I am not tired."
			},
			"crescent_tide": {
				"f": "",
				"t": "Rise, sand!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up from the dune!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Both blades, one grief!"
			},
			"static_edge": {
				"f": "",
				"t": "Sting!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "The desert turns!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Split the red moon!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For Kulayb!"
			},
			"ult": {
				"f": "",
				"t": "He wrote it in blood: no peace!"
			}
		}
	},
	"foe_musashi": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I am late. You are already angry. Good."
			},
			"entry_2": {
				"f": "",
				"t": "Sixty men stood where you stand."
			},
			"entry_3": {
				"f": "",
				"t": "Two swords. One mind."
			},
			"crescent_tide": {
				"f": "",
				"t": "Flow like water!"
			},
			"rising_fang": {
				"f": "",
				"t": "Rise!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn, both blades!"
			},
			"static_edge": {
				"f": "",
				"t": "Four rings!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "No beginning, no end!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Cut the sky!"
			},
			"azure_wrath": {
				"f": "",
				"t": "The void answers!"
			},
			"ult": {
				"f": "",
				"t": "Two heavens, one path!"
			}
		}
	},
	"foe_harald": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "You laughed too. So did she."
			},
			"entry_2": {
				"f": "",
				"t": "Kneel now. It is warmer than the sea."
			},
			"entry_3": {
				"f": "",
				"t": "My hair grows. So does my kingdom."
			},
			"crescent_tide": {
				"f": "",
				"t": "Break the shield wall!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, from the cold!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Clear the deck!"
			},
			"static_edge": {
				"f": "",
				"t": "Hold this!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "The sea turns!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "By my oath!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For the North!"
			},
			"ult": {
				"f": "",
				"t": "No one leaves this fjord!"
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
				"t": "River, close your gates!"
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
				"t": "Your hour is over!"
			}
		}
	},
	"foe_lu_bu": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Three of you? Bring three more."
			},
			"entry_2": {
				"f": "",
				"t": "Lords come and go. I am still standing."
			},
			"entry_3": {
				"f": "",
				"t": "Do you hear hooves? That is your warning."
			},
			"sunbolt_sweep": {
				"f": "",
				"t": "Out of my reach!"
			},
			"cyclone_twirl": {
				"f": "",
				"t": "The wind has a blade!"
			},
			"thunder_pike": {
				"f": "",
				"t": "Sky, strike!"
			},
			"charging_thrust": {
				"f": "",
				"t": "Too slow!"
			},
			"heavens_spear": {
				"f": "",
				"t": "Heaven, lend me your spear!"
			},
			"sky_plunge": {
				"f": "",
				"t": "Look up!"
			},
			"ult": {
				"f": "",
				"t": "Red Hare, run!"
			}
		}
	},
	"foe_selim": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I crossed a desert for this. Do not waste my time."
			},
			"entry_2": {
				"f": "",
				"t": "My guards are tired. I am not."
			},
			"entry_3": {
				"f": "",
				"t": "You smile a lot for a man in my way."
			},
			"ground_slam": {
				"f": "",
				"t": "The ground obeys!"
			},
			"shield_bash": {
				"f": "",
				"t": "Step back!"
			},
			"quake_wave": {
				"f": "",
				"t": "Feel the guns!"
			},
			"iron_spin": {
				"f": "",
				"t": "Around me, nothing stands!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Iron from the sky!"
			},
			"titans_roar": {
				"f": "",
				"t": "I gave an order!"
			},
			"ult": {
				"f": "",
				"t": "Grand battery, fire!"
			}
		}
	},
	"foe_tariq": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "The sea is behind me. You are in front. Easy choice."
			},
			"entry_2": {
				"f": "",
				"t": "We came by night. We stay by day."
			},
			"entry_3": {
				"f": "",
				"t": "A few men and one good reason. That is enough."
			},
			"crescent_tide": {
				"f": "",
				"t": "Like the tide!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up from the shore!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn with the sea!"
			},
			"static_edge": {
				"f": "",
				"t": "No way back!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Break the wave!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Split the sky!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Forward, always forward!"
			},
			"ult": {
				"f": "",
				"t": "Rise, my mountain!"
			}
		}
	},
	"foe_liu_che": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "The road ends where I say it ends."
			},
			"entry_2": {
				"f": "",
				"t": "I sent a man for horses. He came back with the world."
			},
			"entry_3": {
				"f": "",
				"t": "One sword. I need nothing else."
			},
			"crescent_tide": {
				"f": "",
				"t": "Clear the road!"
			},
			"rising_fang": {
				"f": "",
				"t": "Rise, dragon!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Every side is mine!"
			},
			"static_edge": {
				"f": "",
				"t": "Not one more step!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Ride the storm!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Heaven agrees with me!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Beyond the horizon!"
			},
			"ult": {
				"f": "",
				"t": "Heavenly horses, descend!"
			}
		}
	},
	"foe_leonidas": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Come and take them."
			},
			"entry_2": {
				"f": "",
				"t": "This pass is narrow. So is your future."
			},
			"entry_3": {
				"f": "",
				"t": "My spear is broken. I still have two answers."
			},
			"crescent_tide": {
				"f": "",
				"t": "Strike the wave!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, bronze!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn, Sparta!"
			},
			"static_edge": {
				"f": "",
				"t": "Sparks for the gods!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "Hold the pass!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "From the cliff!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For the three hundred!"
			},
			"ult": {
				"f": "",
				"t": "Stand with me, one last time!"
			}
		}
	},
	"foe_ramesses": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I am the sun. You are standing in my light."
			},
			"entry_2": {
				"f": "",
				"t": "My army ran. I did not."
			},
			"entry_3": {
				"f": "",
				"t": "Carve this day into the stone."
			},
			"crescent_tide": {
				"f": "",
				"t": "River of gold!"
			},
			"rising_fang": {
				"f": "",
				"t": "Rise, cobra!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Both blades to the sun!"
			},
			"static_edge": {
				"f": "",
				"t": "Four stone kings!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "The Nile turns!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Fall, horizon!"
			},
			"azure_wrath": {
				"f": "",
				"t": "For Thebes!"
			},
			"ult": {
				"f": "",
				"t": "Lions, drive!"
			}
		}
	},
	"foe_paredes": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "One of me on the bridge. How many of you?"
			},
			"entry_2": {
				"f": "",
				"t": "They say I am strong. Please check."
			},
			"entry_3": {
				"f": "",
				"t": "Two swords, because one keeps breaking."
			},
			"ground_slam": {
				"f": "",
				"t": "Down, stones!"
			},
			"shield_bash": {
				"f": "",
				"t": "Move, little wall!"
			},
			"quake_wave": {
				"f": "",
				"t": "The river shakes!"
			},
			"iron_spin": {
				"f": "",
				"t": "Around we go!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Catch this!"
			},
			"titans_roar": {
				"f": "",
				"t": "Hear Spain roar!"
			},
			"ult": {
				"f": "",
				"t": "This bridge is closed!"
			}
		}
	},
	"foe_wallace": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "I have no crown. I have a country."
			},
			"entry_2": {
				"f": "",
				"t": "You came over a very narrow bridge."
			},
			"entry_3": {
				"f": "",
				"t": "Ask the hills who I am."
			},
			"ground_slam": {
				"f": "",
				"t": "Break the bridge!"
			},
			"shield_bash": {
				"f": "",
				"t": "Out of our hills!"
			},
			"quake_wave": {
				"f": "",
				"t": "The ground is ours!"
			},
			"iron_spin": {
				"f": "",
				"t": "Both blades, turn!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Fall like the rain!"
			},
			"titans_roar": {
				"f": "",
				"t": "Roar, highlands!"
			},
			"ult": {
				"f": "",
				"t": "Freedom has thorns!"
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
				"t": "Come and break my shield!"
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
	},
	"foe_cao_cao": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "You brought an army. I only need its bread."
			},
			"entry_2": {
				"f": "",
				"t": "The old horse still dreams of a thousand miles."
			},
			"entry_3": {
				"f": "",
				"t": "Fight well, and I will hire you."
			},
			"ground_slam": {
				"f": "",
				"t": "The ground answers me!"
			},
			"shield_bash": {
				"f": "",
				"t": "Out of my road!"
			},
			"quake_wave": {
				"f": "",
				"t": "Like waves on the stone shore!"
			},
			"iron_spin": {
				"f": "",
				"t": "Clear the field!"
			},
			"meteor_hammer": {
				"f": "",
				"t": "Fall, mountain!"
			},
			"titans_roar": {
				"f": "",
				"t": "The north is awake!"
			},
			"ult": {
				"f": "",
				"t": "Ride them down!"
			}
		}
	},
	"foe_el_cid": {
		"chance": 40,
		"cd": 10,
		"db": 0,
		"lines": {
			"entry": {
				"f": "",
				"t": "Send your champion. I am mine."
			},
			"entry_2": {
				"f": "",
				"t": "My king sent me away. My sword stayed."
			},
			"entry_3": {
				"f": "",
				"t": "Friends call me Cid. You may call me trouble."
			},
			"crescent_tide": {
				"f": "",
				"t": "Cut the wave!"
			},
			"rising_fang": {
				"f": "",
				"t": "Up, blade!"
			},
			"riptide_spin": {
				"f": "",
				"t": "Turn and strike!"
			},
			"static_edge": {
				"f": "",
				"t": "Stand still!"
			},
			"maelstrom_blade": {
				"f": "",
				"t": "For Valencia!"
			},
			"heaven_splitter": {
				"f": "",
				"t": "Heaven, open!"
			},
			"azure_wrath": {
				"f": "",
				"t": "Burn bright, my sword!"
			},
			"ult": {
				"f": "",
				"t": "Ride with me, one last time!"
			}
		}
	},
}
