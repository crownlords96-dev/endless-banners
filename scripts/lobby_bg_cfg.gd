class_name LobbyBgCfg
## Where the living things of each civilization's lobby background go
## (scripts/lobby_bg.gd). Positions are in the 960x540 lobby picture.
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
	"sun": [480, 190, 150], "wind": -1, "fx": [], "birds": 2, "particles": 10,
	"water": [], "mover": {},
}

const C := {
	"ottomans": {"water": [250, 330, 460, 70], "mover": {"y": 345, "s": 0.6, "speed": 9.0, "fps": 2.0, "layer": "mid"}},
	"byzantium": {"water": [220, 340, 520, 60], "mover": {"y": 352, "s": 0.6, "speed": 11.0, "fps": 2.0, "layer": "mid"}},
	"arabia": {"particles": 14, "mover": {"y": 380, "s": 0.5, "speed": 7.0, "fps": 6.0, "layer": "mid"}},
	"spain": {"mover": {"y": 140, "s": 0.6, "speed": 14.0, "fps": 7.0, "layer": "far"}},
	"china": {"water": [300, 360, 380, 40], "mover": {"y": 372, "s": 0.5, "speed": 6.0, "fps": 3.0, "layer": "mid"}},
	"japan": {"particles": 18, "wind": 1},
	"korea": {"water": [330, 365, 300, 35], "mover": {"y": 370, "s": 0.5, "speed": 6.0, "fps": 2.0, "layer": "mid"}},
	"sparta": {},
}

static func of(civ: String) -> Dictionary:
	var d: Dictionary = DEFAULT.duplicate(true)
	var c: Dictionary = C.get(civ, {})
	for k in c:
		d[k] = c[k]
	return d
