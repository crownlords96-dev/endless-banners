class_name Fx3D
extends RefCounted
## Battle effects of the 3D arena: Yahya's Gemini sheets (one row of 8 frames,
## cut by tools/fx3d_from_gemini.py into assets/art/b3d/fx/<name>.png) placed
## as real objects inside the arena (never stuck to the camera).

const DIR := "res://assets/art/b3d/fx/"
## name -> t seconds, size metres, shape (see play), and optionally:
##   "lead": "right" = the drawn blade leads with its right edge (mirrored for "blade")
##   "base": true = the picture stands on its bottom edge (dust, pillars)
const N := 8
const SHEETS := {
	# blows
	"slash": {"t": 0.30, "size": 1.8, "shape": "blade"},
	"heavy_slash": {"t": 0.42, "size": 2.3, "shape": "blade"},
	"hit": {"t": 0.34, "size": 1.3, "shape": "burst"},
	"block": {"t": 0.38, "size": 1.5, "shape": "plane"},
	"clash": {"t": 0.36, "size": 1.1, "shape": "burst"},
	"blood": {"t": 0.45, "size": 1.5, "shape": "stand"},
	"blood_ground": {"t": 0.0, "size": 1.1, "shape": "floor"},   # 8 different stains, not a film
	"stun": {"t": 0.9, "size": 1.0, "shape": "floor"},
	# ground and body
	"step_dust": {"t": 0.40, "size": 0.9, "shape": "stand", "base": true},
	"land_dust": {"t": 0.45, "size": 1.8, "shape": "stand", "base": true},
	"skid": {"t": 0.45, "size": 1.8, "shape": "stand", "base": true},
	"death_dust": {"t": 0.7, "size": 2.6, "shape": "stand", "base": true},
	"smoke_puff": {"t": 0.6, "size": 1.6, "shape": "stand"},
	"ground_crack": {"t": 0.5, "size": 2.6, "shape": "floor"},
	"shock_ring": {"t": 0.42, "size": 3.0, "shape": "floor"},
	"stone_spikes": {"t": 0.7, "size": 2.4, "shape": "stand", "base": true},
	"skill_ready": {"t": 0.75, "size": 1.5, "shape": "ring", "ring": 1.05, "base": true},
	"heal": {"t": 0.7, "size": 2.2, "shape": "stand", "base": true},
	# elements
	"fire_burst": {"t": 0.6, "size": 2.2, "shape": "burst"},
	"lightning": {"t": 0.45, "size": 3.2, "shape": "stand", "base": true},
	"light_pillar": {"t": 0.55, "size": 3.4, "shape": "stand", "base": true},
	"gold_bolt": {"t": 0.5, "size": 3.0, "shape": "beam"},
	"water_crescent": {"t": 0.5, "size": 2.4, "shape": "blade", "lead": "right"},
	"whirlpool": {"t": 0.8, "size": 2.8, "shape": "floor"},
	# infantry moves
	"inf_crescent_tide": {"t": 0.55, "size": 2.4, "shape": "blade", "lead": "right"},
	"inf_rising_fang": {"t": 0.5, "size": 2.6, "shape": "beam"},
	"inf_heaven_splitter": {"t": 0.7, "size": 3.2, "shape": "beam", "base": true},
	"inf_riptide_spin": {"t": 0.6, "size": 3.2, "shape": "floor"},
	"inf_static_edge": {"t": 0.45, "size": 3.0, "shape": "beam"},
	"inf_maelstrom": {"t": 0.6, "size": 3.4, "shape": "stand", "base": true},
	# knight moves
	"kni_crescent_ride": {"t": 0.55, "size": 2.6, "shape": "blade", "lead": "right"},
	"kni_storm_lance": {"t": 0.5, "size": 2.6, "shape": "beam"},
	"kni_thunder_fan": {"t": 0.7, "size": 3.2, "shape": "floor"},
	"kni_tidal_trample": {"t": 0.6, "size": 2.8, "shape": "beam"},
	"kni_skyfall": {"t": 0.55, "size": 3.0, "shape": "beam"},
	"kni_maelstrom_gallop": {"t": 0.6, "size": 3.4, "shape": "stand", "base": true},
	# spear moves
	"spe_charging_thrust": {"t": 0.45, "size": 1.6, "shape": "burst"},
	"spe_cyclone_twirl": {"t": 0.55, "size": 2.8, "shape": "beam"},
	"spe_heavens_spear": {"t": 0.6, "size": 3.2, "shape": "beam"},
	"spe_sky_plunge": {"t": 0.6, "size": 2.6, "shape": "burst"},
	"spe_sunbolt_sweep": {"t": 0.65, "size": 2.8, "shape": "stand", "base": true},
	"spe_thunder_pike": {"t": 0.5, "size": 2.6, "shape": "beam"},
	# armoured moves
	"arm_ground_slam": {"t": 0.7, "size": 2.8, "shape": "stand", "base": true},
	"arm_iron_spin": {"t": 0.6, "size": 3.0, "shape": "floor"},
	"arm_quake_wave": {"t": 0.75, "size": 3.0, "shape": "beam", "base": true},
	"arm_titans_roar": {"t": 0.6, "size": 2.4, "shape": "beam"},
	"arm_meteor_hammer": {"t": 0.7, "size": 3.0, "shape": "beam"},
	"arm_shield_bash": {"t": 0.45, "size": 2.0, "shape": "beam"},
	# shooter moves (so far)
	"sho_storm_arrow": {"t": 0.7, "size": 3.0, "shape": "stand", "base": true},
	"sho_eagle_shot": {"t": 0.6, "size": 2.4, "shape": "beam"},
	"sho_arrow_hit": {"t": 0.4, "size": 1.1, "shape": "burst"},
	"sho_fan_volley": {"t": 0.45, "size": 3.0, "shape": "beam"},
	"sho_fire_rain": {"t": 0.8, "size": 3.0, "shape": "stand", "base": true},
	# more elements
	"fire_loop": {"t": 0.6, "size": 2.0, "shape": "beam"},
	"frost_burst": {"t": 0.7, "size": 2.4, "shape": "stand", "base": true},
	# Saladin's ultimate
	"saladin_ult_summon": {"t": 1.7, "size": 6.1, "shape": "wall", "base": true, "alpha": 0.62},
	"saladin_ult_shield": {"t": 1.1, "size": 3.4, "shape": "stand", "base": true},
	# ready films from the Brackeys VFX Bundle (CC0): grids of 6 x 5 pictures in
	# assets/art/b3d/bits/. They play for the equipped moves (battle3d._move_fx).
	"flip_explosion": {"t": 0.8, "size": 3.4, "shape": "stand", "base": true, "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_fire_ring": {"t": 0.9, "size": 5.0, "shape": "floor", "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_electric_ring": {"t": 0.8, "size": 5.0, "shape": "floor", "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_vortex": {"t": 0.9, "size": 5.0, "shape": "floor", "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_big_hit": {"t": 0.55, "size": 2.8, "shape": "burst", "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_lightstreaks": {"t": 0.8, "size": 3.6, "shape": "stand", "base": true, "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
	"flip_star_explosion": {"t": 0.7, "size": 3.0, "shape": "stand", "base": true, "grid": [6, 5], "dir": "res://assets/art/b3d/bits/"},
}

## Yahya (Dec 24): the Gemini pictures for the sword and for the fighter himself
## are out of the battle; live trails and flying bits took their place. Their
## art stays in the game files, so a name taken off this list plays again.
const OFF := ["slash", "heavy_slash", "hit", "block", "clash", "skill_ready", "step_dust", "land_dust", "death_dust", "stun", "heal"]

static var _tex := {}
static var slow := 1.0     # dev: play every film this many times slower
static var count := 0      # effects played so far (dev checks)

static func has(nm: String) -> bool:
	return _load(nm) != null

static func _load(nm: String) -> Texture2D:
	if not _tex.has(nm):
		var p := String(SHEETS.get(nm, {}).get("dir", DIR)) + nm + ".png"
		_tex[nm] = load(p) if SHEETS.has(nm) and ResourceLoader.exists(p) else null
	return _tex[nm]

## Play effect `nm` once at `at` (world place), standing IN the arena: it is a
## real object there, seen from every side and hidden by whatever is in front
## of it. `face` is the direction the effect looks along (the blow's direction).
## shape "" = the sheet's own:
##   "plane": one flat picture whose face looks along `face`.
##   "blade": the picture lies in the plane of a sword sweep that goes out along
##            `face`, tilted `roll` radians from level.
##   "beam":  upright pictures along `face` (the drawing's right = forward): bolts, waves.
##   "burst": three pictures crossed at right angles (sparks, hit stars).
##   "stand": two upright pictures crossed (dust, pillars, smoke).
##   "floor": flat on the ground.
## `frame` >= 0 shows that one picture for `hold` seconds instead of the film.
## Returns the node, or null if its picture is not in the game yet.
const RING_N := 6

static func play(into: Node3D, nm: String, at: Vector3, face := Vector3.FORWARD, shape := "", roll := 0.0, scale := 1.0, frame := -1, hold := 0.0) -> Node3D:
	if nm in OFF:
		return null
	var tex := _load(nm)
	if tex == null or into == null:
		return null
	var d: Dictionary = SHEETS[nm]
	var n := N
	var grid: Array = d.get("grid", [N, 1])
	n = int(grid[0]) * int(grid[1])
	if shape == "":
		shape = String(d.get("shape", "burst"))
	var size := float(d["size"]) * scale
	var f := face
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var right := f.cross(Vector3.UP).normalized()
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at + (Vector3(0, size * 0.5, 0) if d.get("base", false) else Vector3.ZERO)
	var mirror := false
	var bases: Array = []
	# a picture seen from the attacker's right side shows `face` going to its right
	var side := Basis(f, Vector3.UP, f.cross(Vector3.UP).normalized())
	var front := Basis(right, Vector3.UP, right.cross(Vector3.UP).normalized())
	match shape:
		"blade":
			# picture x = back along the sweep (so its left edge leads), y = across it
			var across := (right * cos(roll) + Vector3.UP * sin(roll)).normalized()
			bases.append(Basis(-f, across, (-f).cross(across).normalized()))
			mirror = String(d.get("lead", "left")) == "right"
		"plane":
			bases.append(front.rotated(front.z, roll))
		"beam":
			bases.append(side)
			bases.append(side.rotated(f, PI * 0.5))
		"stand":
			bases.append(front)
			bases.append(side)
		"wall":
			# one picture standing across the line of the fight
			bases.append(front)
		"ring":
			# panels standing in a circle round the spot, so the effect rises round
			# a fighter standing there instead of through him
			for i in RING_N:
				bases.append(front.rotated(Vector3.UP, TAU * float(i) / RING_N))
		"floor":
			bases.append(Basis(right, -f, right.cross(-f).normalized()))
		_:
			bases.append(front)
			bases.append(side)
			bases.append(front.rotated(right, PI * 0.5))
	var sprites: Array[Sprite3D] = []
	for b in bases:
		var s := Sprite3D.new()
		s.texture = tex
		s.hframes = int(grid[0])
		s.vframes = int(grid[1])
		s.frame = maxi(0, frame)
		s.flip_h = mirror
		s.shaded = false
		s.double_sided = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD   # solid faceted shapes: sorted by depth like any object
		if float(d.get("alpha", 1.0)) < 1.0:
			# a see-through effect: what stands inside it stays clear to see
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			s.modulate.a = float(d["alpha"])
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		s.pixel_size = size / (float(tex.get_height()) / float(grid[1]))
		if d.has("grid"):
			# soft glowing films: no hard cut-out edge
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		root.add_child(s)
		s.basis = b
		if shape == "ring":
			s.position = b.z * float(d.get("ring", 1.0)) * scale
		sprites.append(s)
	var tw := root.create_tween()
	if frame >= 0:
		tw.tween_interval(maxf(0.1, hold))
		tw.tween_property(root, "scale", Vector3.ONE * 0.01, 0.4)
	else:
		tw.tween_method(func(v: float) -> void:
			for s in sprites:
				s.frame = mini(n - 1, int(v))
				if shape == "ring":   # it widens as it rises
					s.position = s.basis.z * float(d.get("ring", 1.0)) * scale * (0.8 + 0.45 * v / float(n)), 0.0, float(n), float(d["t"]) * slow)
	tw.tween_callback(root.queue_free)
	count += 1
	return root
