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
			"entry": {"f": "", "t": "I am Salah ad-Din. Victory is but an hour of patience."},
			"storm_lance": {"f": "", "t": "Like lightning at Hattin!"},
			"crescent_ride": {"f": "", "t": "Ride! The desert is ours!"},
			"thunder_fan": {"f": "", "t": "Egypt and Syria strike as one!"},
			"tidal_trample": {"f": "", "t": "No water for you, as at Hattin!"},
			"skyfall_charge": {"f": "", "t": "The Horns of Hattin fall upon you!"},
			"maelstrom_gallop": {"f": "", "t": "Surround them! None escape!"},
			"azure_wrath": {"f": "", "t": "Mercy for the fallen. Steel for the proud."}
		}
	}
}
