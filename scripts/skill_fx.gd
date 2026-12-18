class_name SkillFx
extends RefCounted
## Picture effects of a character's moves (Yahya's sprite strips, e.g. Osman's fire):
## a strip of frames side by side on black, played with additive blending so the
## black disappears. Set in the Rig Editor's "Skill effects..." page
## (tools/skill_fx_editor.gd) and saved in scripts/skill_fx_edits.gd:
##   F = {who: {<move id>: {<slot>: {"p": strip png, "n": frames, "fps": 16,
##                                   "size": game px tall, "x": 0, "y": 0}, "rep": true}}}
## slots: "cast" at the weapon on each swing, "hit" on the foe when a hit lands,
##        "aura" under the hero's feet as the move starts.
## rep  = the picture replaces the move's built-in swing effect.
## who  = the player's character, as for voice lines (VoiceLines.who()).

const EDITS_PATH := "res://scripts/skill_fx_edits.gd"
const DIR := "res://assets/art/fx/chars"
const SLOTS := ["cast", "hit", "aura"]
const DEF := {"cast": {"size": 60.0, "x": 10.0, "y": 0.0}, "hit": {"size": 52.0, "x": 0.0, "y": 0.0},
	"aura": {"size": 40.0, "x": 0.0, "y": 6.0}}

static var _f = null
static var _tex := {}

static func edits() -> Dictionary:
	if _f == null:
		_f = {}
		if ResourceLoader.exists(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				var m: Dictionary = sc.get_script_constant_map()
				if m.get("F") is Dictionary:
					_f = (m["F"] as Dictionary).duplicate(true)
	return _f

static func use(f: Dictionary) -> void:
	_f = f
	_tex.clear()

## The move's settings for this character ({} = no pictures).
static func move_cfg(who: String, move: String) -> Dictionary:
	var c = edits().get(who, {})
	if not c is Dictionary:
		return {}
	var m = c.get(move, {})
	return m if m is Dictionary else {}

static func slot(who: String, move: String, s: String) -> Dictionary:
	var d = move_cfg(who, move).get(s, {})
	return d if d is Dictionary and String(d.get("p", "")) != "" else {}

static func replaces(who: String, move: String) -> bool:
	return not slot(who, move, "cast").is_empty() and bool(move_cfg(who, move).get("rep", true))

## The strip as a texture: the imported one, or straight from the file (just added).
static func tex(path: String) -> Texture2D:
	if EditIO.has_override(path):  # saved in the iPad editor (web build)
		return EditIO.tex(path)
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null and FileAccess.file_exists(path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			t = ImageTexture.create_from_image(im)
	_tex[path] = t
	return t

## Plays one slot's strip at pos (parent's space). sc = game px to screen; dir = facing.
static func play(parent: Node, d: Dictionary, pos: Vector2, sc: float, dir: float, z := 4) -> Sprite2D:
	var t := tex(String(d.get("p", "")))
	if t == null:
		return null
	var n := maxi(1, int(d.get("n", 8)))
	var s := Sprite2D.new()
	s.texture = t
	s.hframes = n
	# black-floor strips glow (add); painted strips on clear ground ("blend": "mix") draw as they are
	if String(d.get("blend", "add")) == "add":
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = mat
	s.z_index = z
	s.flip_h = dir < 0.0
	s.scale = Vector2.ONE * (float(d.get("size", 50.0)) * sc / float(t.get_height()))
	s.position = pos + Vector2(dir * float(d.get("x", 0.0)), -float(d.get("y", 0.0))) * sc
	parent.add_child(s)
	var tw := s.create_tween()
	var dur := float(n) / maxf(1.0, float(d.get("fps", 16.0)))
	tw.tween_method(func(v: float): s.frame = mini(n - 1, int(v)), 0.0, float(n), dur)
	tw.tween_callback(s.queue_free)
	return s
