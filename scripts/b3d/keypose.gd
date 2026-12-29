class_name KeyPose
## Moves written as KEY POSES and baked into real clips.
##
## A move is a short list of keys. Each key says, at a time in seconds, how far some bones
## bend away from the base pose (the first frame of a clip he already has, "idle" by
## default) and how far the hips shift. bake() turns the list into an Animation in the
## fighter's own AnimationPlayer, so it plays, blends and scales like an imported clip.
##
##   KeyPose.bake(holder, "kick", KeyPose.KICK)
##   anim.play("kick")
##
## Bends are radians around the bone's own X, Y, Z (Mixamo names without the prefix):
## UpLeg +X lifts the knee forward, Leg -X folds the shin, Spine +X leans forward.

## Sample move: a front kick with the right leg, written as six key poses.
const KICK := [
	{"t": 0.0},
	{"t": 0.16, "hips": Vector3(0, -0.06, 0), "bend": {
		"LeftUpLeg": Vector3(0.25, 0, 0), "LeftLeg": Vector3(-0.45, 0, 0),
		"RightUpLeg": Vector3(0.2, 0, 0), "RightLeg": Vector3(-0.5, 0, 0), "Spine": Vector3(0.12, 0, 0)}},
	{"t": 0.32, "bend": {
		"LeftUpLeg": Vector3(0.1, 0, 0), "LeftLeg": Vector3(-0.2, 0, 0),
		"RightUpLeg": Vector3(1.45, 0, 0), "RightLeg": Vector3(-1.9, 0, 0), "Spine": Vector3(-0.05, 0, 0)}},
	{"t": 0.42, "bend": {
		"LeftUpLeg": Vector3(-0.1, 0, 0), "LeftLeg": Vector3(-0.1, 0, 0),
		"RightUpLeg": Vector3(1.6, 0, 0), "RightLeg": Vector3(-0.1, 0, 0), "Spine": Vector3(-0.28, 0, 0)}},
	{"t": 0.56, "bend": {
		"LeftUpLeg": Vector3(-0.1, 0, 0), "LeftLeg": Vector3(-0.1, 0, 0),
		"RightUpLeg": Vector3(1.5, 0, 0), "RightLeg": Vector3(-0.25, 0, 0), "Spine": Vector3(-0.24, 0, 0)}},
	{"t": 0.74, "bend": {
		"RightUpLeg": Vector3(0.7, 0, 0), "RightLeg": Vector3(-1.3, 0, 0), "Spine": Vector3(0.0, 0, 0)}},
	{"t": 0.95},
]

## Bakes `keys` into a clip called `nm` in the fighter's AnimationPlayer. Returns false when
## the fighter has no skeleton, no player or no base clip.
static func bake(holder: Node3D, nm: String, keys: Array, base := "idle") -> bool:
	var anim: AnimationPlayer = holder.get_meta("anim") if holder.has_meta("anim") else null
	var skel: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if anim == null or skel == null or keys.is_empty():
		return false
	var src_name := base
	if not anim.has_animation(src_name):
		return false
	var src := anim.get_animation(src_name)
	var out := Animation.new()
	out.length = float(keys[keys.size() - 1].get("t", 0.0))
	# every track of the base clip, held at its first frame, so no bone is left loose
	var rot_of := {}     # bone name -> track in `out`
	var base_rot := {}
	var hip_track := -1
	var hip_base := Vector3.ZERO
	for t in src.get_track_count():
		var path := src.track_get_path(t)
		var kind := src.track_get_type(t)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_SCALE_3D:
			continue
		var bone := _short(path.get_concatenated_subnames())
		var nt := out.add_track(kind)
		out.track_set_path(nt, path)
		out.track_set_interpolation_type(nt, Animation.INTERPOLATION_CUBIC)
		if kind == Animation.TYPE_ROTATION_3D:
			var q: Quaternion = src.rotation_track_interpolate(t, 0.0)
			rot_of[bone] = nt
			base_rot[bone] = q
			out.rotation_track_insert_key(nt, 0.0, q)
		elif kind == Animation.TYPE_POSITION_3D:
			var p: Vector3 = src.position_track_interpolate(t, 0.0)
			out.position_track_insert_key(nt, 0.0, p)
			if bone == "Hips":
				hip_track = nt
				hip_base = p
		else:
			out.scale_track_insert_key(nt, 0.0, src.scale_track_interpolate(t, 0.0))
	# bones named in any key get a key at EVERY key time (no bend = the base pose)
	var used := {}
	for k in keys:
		for b in k.get("bend", {}):
			used[b] = true
	var unit := 1.0
	if hip_track >= 0:
		# the hips track is in the model's own units (Mixamo bodies are often 100 to a metre)
		unit = 1.0 / maxf(0.0001, skel.global_transform.basis.get_scale().y)
	for k in keys:
		var at := float(k.get("t", 0.0))
		var bend: Dictionary = k.get("bend", {})
		for b in used:
			if not rot_of.has(b):
				continue
			var e: Vector3 = bend.get(b, Vector3.ZERO)
			var q2: Quaternion = base_rot[b] * Quaternion.from_euler(e)
			out.rotation_track_insert_key(rot_of[b], at, q2)
		if hip_track >= 0:
			var off: Vector3 = k.get("hips", Vector3.ZERO)
			out.position_track_insert_key(hip_track, at, hip_base + off * unit)
	var lib_name := ""
	for ln in anim.get_animation_library_list():
		if anim.get_animation_library(ln).has_animation(src_name):
			lib_name = ln
			break
	var lib := anim.get_animation_library(lib_name)
	if lib.has_animation(nm):
		lib.remove_animation(nm)
	lib.add_animation(nm, out)
	return true

static func _short(bone: String) -> String:
	var b := bone.get_slice(":", bone.get_slice_count(":") - 1)
	if b.to_lower().begins_with("mixamorig"):
		b = b.substr(9).lstrip("0123456789").lstrip("_:")
	return b
