class_name LobbyBgCfg
## Where the living things of each civilization's lobby background go
## (scripts/lobby_bg.gd). Positions are in the 960x540 lobby picture.
##   sky_y:     moves the sky picture up (negative) so its sun sits above the far hills
##   cloud_band:[top, bottom] the clouds are spread between (the open sky)
##   cloud_s:   cloud size (1 = as drawn on the sheet)
##   feet_y:    terrace line the commander's feet stand on when the civ has no podium
##   podium_y:  terrace line the podium's base sits on
##   plat_top:  where the feet go on the podium picture, from its top (0..1)
##   sun:       [x, y, radius]   a soft warm glow that breathes (behind the far layer)
##   wind:      -1 = to the left, 1 = to the right (clouds, particles, flags facing)
##   fx:        [{a: anim name, x, y (frame's bottom centre), s: scale, fps,
##               layer: "far"/"mid"/"near" (drawn just after that layer), flip}]
##   birds:     how many birds cross the sky at a time (bird_<n> frames)
##   particles: how many particles float in front of the scene (particle_<n>)
##   water:     [x, y, w, h] where sparkles twinkle (sparkle_<n>), [] = none
##   mover:     {y, s, speed (picture px/s), fps, layer} something crossing slowly
##              (a ship, a boat, a camel...), [] = none
## A civ without its folder in assets/art/lobby/ keeps its old city card picture.

const DEFAULT := {
	"sky_y": 0, "cloud_band": [6, 120], "cloud_s": 0.6, "feet_y": 430, "podium_y": 452, "plat_top": 0.3, "sun": [480, 120, 150], "wind": -1, "fx": [], "birds": 2, "particles": 10,
	"water": [], "mover": {},
}

const C := {
	"ottomans": {"sky_y": -62, "plat_top": 0.3, "sun": [215, 112, 120], "wind": 1, "cloud_band": [4, 100],
		"fx": [
			{"a": "flag", "x": 151, "y": 350, "s": 0.9, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 806, "y": 350, "s": 0.9, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 262, "y": 352, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 693, "y": 352, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
		],
		"water": [700, 255, 220, 110], "mover": {"y": 268, "s": 0.32, "speed": 5.0, "fps": 0.0, "layer": "far"}},
	"byzantium": {"sky_y": -180, "sun": [282, 151, 110], "wind": 1, "cloud_band": [4, 100], "particles": 14,
		"fx": [
			{"a": "flag", "x": 290, "y": 370, "s": 1.0, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 700, "y": 370, "s": 1.0, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 98, "y": 262, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 862, "y": 262, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
		],
		"water": [600, 218, 330, 35], "mover": {"y": 246, "s": 0.3, "speed": 5.0, "fps": 1.5, "layer": "far"}},
	"arabia": {"sky_y": -146, "sun": [607, 185, 110], "wind": 1, "cloud_band": [4, 100], "particles": 12,
		"fx": [
			{"a": "flag", "x": 168, "y": 327, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 792, "y": 327, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 112, "y": 262, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 848, "y": 262, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
		],
		"water": [624, 250, 290, 70], "mover": {}},
	"spain": {"sky_y": -190, "sun": [480, 163, 120], "wind": 1, "cloud_band": [4, 100], "birds": 1, "particles": 10,
		"fx": [
			{"a": "flag", "x": 326, "y": 337, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 693, "y": 337, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 129, "y": 250, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 828, "y": 250, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
		],
		"water": [], "mover": {"y": 110, "s": 0.4, "speed": 14.0, "fps": 7.0, "layer": "far"}},
	"china": {"sky_y": -55, "sun": [480, 185, 120], "wind": 1, "cloud_band": [4, 100], "particles": 12,
		"fx": [
			{"a": "flag", "x": 289, "y": 345, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 726, "y": 345, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 98, "y": 345, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 893, "y": 352, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
			{"a": "mover", "x": 812, "y": 342, "s": 0.5, "fps": 4.0, "layer": "near"},
			{"a": "mover", "x": 918, "y": 318, "s": 0.5, "fps": 4.0, "layer": "near"},
		],
		"water": [330, 300, 420, 40], "mover": {}},
	"japan": {"sky_y": -80, "sun": [621, 191, 110], "wind": 1, "cloud_band": [4, 100], "particles": 18,
		"fx": [
			{"a": "flag", "x": 314, "y": 388, "s": 0.85, "fps": 6.0, "layer": "near"},
			{"a": "flag", "x": 652, "y": 388, "s": 0.85, "fps": 6.0, "layer": "near"},
			{"a": "mover", "x": 164, "y": 203, "s": 0.5, "fps": 4.0, "layer": "near"},
			{"a": "mover", "x": 793, "y": 225, "s": 0.5, "fps": 4.0, "layer": "near"},
		],
		"water": [400, 330, 200, 50], "mover": {}},
	"korea": {"sun": [364, 179, 110], "wind": 1, "cloud_band": [4, 100], "particles": 12,
		"fx": [
			{"a": "flag", "x": 330, "y": 362, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 758, "y": 362, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "mover", "x": 182, "y": 482, "s": 0.75, "fps": 6.0, "layer": "near"},
		],
		"water": [600, 385, 320, 25], "mover": {}},
	"sparta": {"sky_y": -24, "plat_top": 0.2, "sun": [377, 163, 120], "wind": 1, "cloud_band": [4, 100], "particles": 9,
		"fx": [
			{"a": "flag", "x": 263, "y": 326, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "flag", "x": 757, "y": 326, "s": 0.85, "fps": 7.0, "layer": "near"},
			{"a": "torch", "x": 140, "y": 250, "s": 0.55, "fps": 9.0, "layer": "near"},
			{"a": "torch", "x": 820, "y": 250, "s": 0.55, "fps": 9.0, "layer": "near", "flip": true},
			{"a": "mover", "x": 893, "y": 392, "s": 0.8, "fps": 6.0, "layer": "near"},
		],
		"water": [], "mover": {}},
}

static func of(civ: String) -> Dictionary:
	var d: Dictionary = DEFAULT.duplicate(true)
	var c: Dictionary = C.get(civ, {})
	for k in c:
		d[k] = c[k]
	return d
