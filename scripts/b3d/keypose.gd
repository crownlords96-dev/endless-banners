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

## Which way "ahead" is along the fighter's z (he looks along +z).
const FWD := 1.0
## No joint may go lower than this above the sand (a lying body has thickness), feet aside.
const FLOOR := 0.16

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

## A paired finisher studied from a reference clip: shield bash to the head, the sword
## comes up, then chops down on the kneeling opponent. Two clips, one for each fighter.
## "aim" points a bone along a direction in the fighter's own space (x his right, y up,
## z ahead of him); it is used for arms, where bends are hard to guess.
const FINISH_A := [
	{"t": 0.0},
	{"t": 0.28, "hips": Vector3(0, -0.08, -0.08), "bend": {
		"Spine": Vector3(0.1, 0.5, 0), "LeftUpLeg": Vector3(0.2, 0, 0), "LeftLeg": Vector3(-0.4, 0, 0),
		"RightUpLeg": Vector3(0.15, 0, 0), "RightLeg": Vector3(-0.4, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.8, -0.2, -0.4), "LeftForeArm": Vector3(-0.3, 0.3, 0.6),
			"RightArm": Vector3(0.6, -0.6, -0.3), "RightForeArm": Vector3(0.5, -0.6, 0.3)}},
	{"t": 0.5, "hips": Vector3(0, -0.1, 0.3), "bend": {
		"Spine": Vector3(0.3, -0.45, 0), "LeftUpLeg": Vector3(0.75, 0, 0), "LeftLeg": Vector3(-0.7, 0, 0),
		"RightUpLeg": Vector3(-0.45, 0, 0), "RightLeg": Vector3(-0.25, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.15, 0.45, 0.9), "LeftForeArm": Vector3(0.25, 0.5, 0.8),
			"RightArm": Vector3(0.6, -0.5, -0.5), "RightForeArm": Vector3(0.6, -0.7, 0.0)}},
	{"t": 0.8, "hips": Vector3(0, -0.1, 0.3), "bend": {
		"Spine": Vector3(0.25, -0.4, 0), "LeftUpLeg": Vector3(0.75, 0, 0), "LeftLeg": Vector3(-0.7, 0, 0),
		"RightUpLeg": Vector3(-0.45, 0, 0), "RightLeg": Vector3(-0.25, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.2, 0.4, 0.9), "LeftForeArm": Vector3(0.2, 0.45, 0.85),
			"RightArm": Vector3(0.6, -0.4, -0.5), "RightForeArm": Vector3(0.6, -0.5, 0.2)}},
	{"t": 1.2, "hips": Vector3(0, 0.02, 0.25), "bend": {
		"Spine": Vector3(-0.3, 0.3, 0), "LeftUpLeg": Vector3(0.5, 0, 0), "LeftLeg": Vector3(-0.4, 0, 0),
		"RightUpLeg": Vector3(-0.35, 0, 0), "RightLeg": Vector3(-0.2, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.85, 0.1, 0.4), "LeftForeArm": Vector3(-0.5, 0.2, 0.8),
			"RightArm": Vector3(0.3, 0.95, -0.15), "RightForeArm": Vector3(0.05, 0.85, -0.5)}},
	{"t": 1.42, "hips": Vector3(0, -0.2, 0.35), "bend": {
		"Spine": Vector3(0.6, -0.25, 0), "LeftUpLeg": Vector3(0.95, 0, 0), "LeftLeg": Vector3(-1.0, 0, 0),
		"RightUpLeg": Vector3(-0.4, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.8, -0.2, 0.2), "LeftForeArm": Vector3(-0.5, 0.0, 0.8),
			"RightArm": Vector3(0.15, -0.35, 0.92), "RightForeArm": Vector3(-0.05, -0.6, 0.8)}},
	{"t": 1.9, "hips": Vector3(0, -0.2, 0.35), "bend": {
		"Spine": Vector3(0.55, -0.25, 0), "LeftUpLeg": Vector3(0.95, 0, 0), "LeftLeg": Vector3(-1.0, 0, 0),
		"RightUpLeg": Vector3(-0.4, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.8, -0.2, 0.2), "LeftForeArm": Vector3(-0.5, 0.0, 0.8),
			"RightArm": Vector3(0.15, -0.4, 0.9), "RightForeArm": Vector3(-0.05, -0.65, 0.75)}},
	{"t": 2.5, "hips": Vector3(0, 0, 0.1), "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"RightArm": Vector3(0.5, -0.8, 0.1), "RightForeArm": Vector3(0.3, -0.8, 0.5)}},
	{"t": 3.0},
]
const FINISH_V := [
	{"t": 0.0},
	{"t": 0.3, "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.3, 0.1, 0.9), "LeftForeArm": Vector3(0.4, 0.6, 0.6)}},
	{"t": 0.5, "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.3, 0.1, 0.9), "LeftForeArm": Vector3(0.4, 0.6, 0.6)}},
	{"t": 0.68, "hips": Vector3(0, -0.05, -0.2), "bend": {
		"Spine": Vector3(-0.45, 0, 0), "Head": Vector3(-0.5, 0, 0),
		"LeftUpLeg": Vector3(0.3, 0, 0), "LeftLeg": Vector3(-0.5, 0, 0), "RightUpLeg": Vector3(0.3, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.8, -0.1, 0.5), "LeftForeArm": Vector3(-0.3, 0.3, 0.8),
			"RightArm": Vector3(0.8, -0.3, -0.3), "RightForeArm": Vector3(0.7, -0.6, 0.0)}},
	{"t": 1.1, "hips": Vector3(0, -0.46, -0.25), "bend": {
		"Spine": Vector3(0.45, 0, 0), "Head": Vector3(0.4, 0, 0),
		"LeftUpLeg": Vector3(0.25, 0, 0), "LeftLeg": Vector3(-1.75, 0, 0), "RightUpLeg": Vector3(0.25, 0, 0), "RightLeg": Vector3(-1.75, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.4, -0.5, 0.7), "LeftForeArm": Vector3(0.2, 0.1, 0.9),
			"RightArm": Vector3(0.5, -0.85, 0.0), "RightForeArm": Vector3(0.3, -0.9, 0.2)}},
	{"t": 1.45, "hips": Vector3(0, -0.48, -0.25), "bend": {
		"Spine": Vector3(0.55, 0, 0), "Head": Vector3(0.5, 0, 0),
		"LeftUpLeg": Vector3(0.25, 0, 0), "LeftLeg": Vector3(-1.75, 0, 0), "RightUpLeg": Vector3(0.25, 0, 0), "RightLeg": Vector3(-1.75, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.4, -0.5, 0.7), "LeftForeArm": Vector3(0.2, 0.1, 0.9),
			"RightArm": Vector3(0.5, -0.85, 0.0), "RightForeArm": Vector3(0.3, -0.9, 0.2)}},
	{"t": 1.85, "hips": Vector3(0, -0.72, -0.45), "bend": {
		"Hips": Vector3(-1.45, 0, 0), "Spine": Vector3(-0.05, 0, 0), "Head": Vector3(0.1, 0.5, 0),
		"LeftUpLeg": Vector3(0.0, 0, 0), "LeftLeg": Vector3(-0.15, 0, 0), "RightUpLeg": Vector3(0.0, 0, 0), "RightLeg": Vector3(-0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.9, 0.0, -0.3), "LeftForeArm": Vector3(-0.8, 0.0, -0.6),
			"RightArm": Vector3(0.9, 0.0, -0.2), "RightForeArm": Vector3(0.7, 0.0, -0.7)}},
	{"t": 3.0, "hips": Vector3(0, -0.72, -0.45), "bend": {
		"Hips": Vector3(-1.45, 0, 0), "Spine": Vector3(-0.05, 0, 0), "Head": Vector3(0.1, 0.5, 0),
		"LeftUpLeg": Vector3(0.0, 0, 0), "LeftLeg": Vector3(-0.15, 0, 0), "RightUpLeg": Vector3(0.0, 0, 0), "RightLeg": Vector3(-0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.9, 0.0, -0.3), "LeftForeArm": Vector3(-0.8, 0.0, -0.6),
			"RightArm": Vector3(0.9, 0.0, -0.2), "RightForeArm": Vector3(0.7, 0.0, -0.7)}},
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
	var aimed := {}
	for k in keys:
		for b in k.get("bend", {}):
			used[b] = true
		for b in k.get("aim", {}):
			used[b] = true
			aimed[b] = true
	# bone numbers, for aiming
	var idx := {}
	for i in skel.get_bone_count():
		idx[_short(skel.get_bone_name(i))] = i
	var held := []
	for i in skel.get_bone_count():
		held.append(skel.get_bone_pose_rotation(i))
	var to_holder := holder.global_transform.affine_inverse() * skel.global_transform
	var hip_held := skel.get_bone_pose_position(idx["Hips"]) if idx.has("Hips") else Vector3.ZERO
	var to_skel := (holder.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized().inverse()
	var unit := 1.0
	if hip_track >= 0:
		# the hips track is in the model's own units (Mixamo bodies are often 100 to a metre)
		unit = 1.0 / maxf(0.0001, skel.global_transform.basis.get_scale().y)
	for k in keys:
		var at := float(k.get("t", 0.0))
		var bend: Dictionary = k.get("bend", {})
		var aim: Dictionary = k.get("aim", {})
		var pose := {}
		for b in used:
			if not rot_of.has(b):
				continue
			var e: Vector3 = bend.get(b, Vector3.ZERO)
			pose[b] = base_rot[b] * Quaternion.from_euler(e)
		# stand the skeleton in this key's pose, then turn the aimed bones (parents first)
		for b in base_rot:
			if idx.has(b):
				skel.set_bone_pose_rotation(idx[b], pose.get(b, base_rot[b]))
		for i in skel.get_bone_count():
			var b := _short(skel.get_bone_name(i))
			if not aim.has(b) or not pose.has(b):
				continue
			var kids := skel.get_bone_children(i)
			if kids.is_empty():
				continue
			var want: Vector3 = to_skel * Vector3(-aim[b].x * FWD, aim[b].y, aim[b].z * FWD)
			var g := skel.get_bone_global_pose(i)
			var now := (skel.get_bone_global_pose(kids[0]).origin - g.origin).normalized()
			if now.length() < 0.5 or want.length() < 0.01:
				continue
			var turned := Basis(Quaternion(now, want.normalized())) * g.basis.orthonormalized()
			var par := skel.get_bone_parent(i)
			var pb := skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
			var q := (pb.inverse() * turned).get_rotation_quaternion()
			skel.set_bone_pose_rotation(i, q)
			pose[b] = q
		for b in pose:
			out.rotation_track_insert_key(rot_of[b], at, pose[b])
		if hip_track >= 0 and idx.has("Hips"):
			var off: Vector3 = k.get("hips", Vector3.ZERO)
			var hp: Vector3 = hip_base + (to_skel * Vector3(-off.x * FWD, off.y, off.z * FWD)) * unit
			# keep the whole body on top of the sand: lift the hips by what sinks
			skel.set_bone_pose_position(idx["Hips"], hp)
			var lift := 0.0
			for i in skel.get_bone_count():
				var nm2 := _short(skel.get_bone_name(i))
				if nm2.contains("Foot") or nm2.contains("Toe"):
					continue
				lift = maxf(lift, FLOOR - (to_holder * skel.get_bone_global_pose(i)).origin.y)
			hp += to_holder.basis.inverse() * Vector3(0, lift, 0)
			out.position_track_insert_key(hip_track, at, hp)
	for i in skel.get_bone_count():
		skel.set_bone_pose_rotation(i, held[i])
	if idx.has("Hips"):
		skel.set_bone_pose_position(idx["Hips"], hip_held)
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
