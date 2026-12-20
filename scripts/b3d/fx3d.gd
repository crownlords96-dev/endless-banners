class_name Fx3D
extends RefCounted
## Battle effects of the 3D arena: Yahya's Gemini sheets (one row of 8 frames,
## cut by tools/fx3d_from_gemini.py into assets/art/b3d/fx/<name>.png) placed
## as real objects inside the arena (never stuck to the camera).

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

## Play effect `nm` once at `at` (world place), standing IN the arena: it is a
## real object there, seen from every side and hidden by whatever is in front
## of it. `face` is the direction the effect looks along (the blow's direction).
## shape "plane": one flat picture whose face looks along `face`, rolled by `roll`.
## shape "blade": the picture lies in the plane of a sword sweep that goes out
##   along `face` (its left edge leads), tilted `roll` radians from level.
## shape "burst": three pictures crossed at right angles, so it has body from
##   any side (sparks, hit stars).
## Returns the node, or null if its picture is not in the game yet.
static func play(into: Node3D, nm: String, at: Vector3, face := Vector3.FORWARD, shape := "burst", roll := 0.0, scale := 1.0) -> Node3D:
	var tex := _load(nm)
	if tex == null or into == null:
		return null
	var d: Dictionary = SHEETS[nm]
	var n := int(d["n"])
	var f := face
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var right := f.cross(Vector3.UP).normalized()
	var root := Node3D.new()
	into.add_child(root)
	root.global_position = at
	var bases: Array = []
	match shape:
		"blade":
			# picture x = back along the sweep (so its left edge leads), y = across it
			var across := (right * cos(roll) + Vector3.UP * sin(roll)).normalized()
			bases.append(Basis(-f, across, (-f).cross(across).normalized()))
		"plane":
			var b := Basis(right, Vector3.UP, right.cross(Vector3.UP).normalized())
			bases.append(b.rotated(b.z, roll))
		_:
			var b0 := Basis(right, Vector3.UP, right.cross(Vector3.UP).normalized())
			bases.append(b0)
			bases.append(b0.rotated(Vector3.UP, PI * 0.5))
			bases.append(b0.rotated(right, PI * 0.5))
	var sprites: Array[Sprite3D] = []
	for b in bases:
		var s := Sprite3D.new()
		s.texture = tex
		s.hframes = n
		s.frame = 0
		s.shaded = false
		s.double_sided = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD   # solid faceted shapes: sorted by depth like any object
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		s.pixel_size = float(d["size"]) * scale / float(tex.get_height())
		root.add_child(s)
		s.basis = b
		sprites.append(s)
	var tw := root.create_tween()
	tw.tween_method(func(v: float) -> void:
		for s in sprites:
			s.frame = mini(n - 1, int(v)), 0.0, float(n), float(d["t"]))
	tw.tween_callback(root.queue_free)
	count += 1
	return root
