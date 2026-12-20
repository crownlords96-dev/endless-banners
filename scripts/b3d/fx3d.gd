class_name Fx3D
extends RefCounted
## Battle effects of the 3D arena: Yahya's Gemini sheets (one row of 8 frames,
## cut by tools/fx3d_from_gemini.py into assets/art/b3d/fx/<name>.png) played
## as pictures that always face the camera.

const DIR := "res://assets/art/b3d/fx/"
## name -> frames, seconds, size in metres
const SHEETS := {
	"slash": {"n": 8, "t": 0.30, "size": 1.8},
	"heavy_slash": {"n": 8, "t": 0.42, "size": 2.3},
	"hit": {"n": 8, "t": 0.34, "size": 1.3},
	"block": {"n": 8, "t": 0.38, "size": 1.5},
	"clash": {"n": 8, "t": 0.36, "size": 1.1},
}

static var _tex := {}
static var count := 0      # effects played so far (dev checks)

static func has(nm: String) -> bool:
	return _load(nm) != null

static func _load(nm: String) -> Texture2D:
	if not _tex.has(nm):
		var p := DIR + nm + ".png"
		_tex[nm] = load(p) if SHEETS.has(nm) and ResourceLoader.exists(p) else null
	return _tex[nm]

## Play effect `nm` once at `at` (world place). Returns the node, or null if
## its picture is not in the game yet.
static func play(into: Node3D, nm: String, at: Vector3, flip := false, scale := 1.0) -> Sprite3D:
	var tex := _load(nm)
	if tex == null or into == null:
		return null
	var d: Dictionary = SHEETS[nm]
	var n := int(d["n"])
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = n
	s.frame = 0
	s.flip_h = flip
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.double_sided = true
	s.no_depth_test = true          # a hit must not hide inside the body it lands on
	s.render_priority = 5
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	s.pixel_size = float(d["size"]) * scale / float(tex.get_height())
	into.add_child(s)
	s.global_position = at
	var tw := s.create_tween()
	tw.tween_method(func(v: float) -> void: s.frame = mini(n - 1, int(v)), 0.0, float(n), float(d["t"]))
	tw.tween_callback(s.queue_free)
	count += 1
	return s
