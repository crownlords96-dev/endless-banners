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
## Frames a second the move is worked out at on the rig.
const RATE := 30.0
## The lowest the body may come: just on top of the sand.
const GROUND := 0.015
## How far the last baked move had to be lifted at its worst frame (metres), for checks.
static var last_lift := 0.0
static var debug := false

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
## "reach" sends a hand, with
## what it holds ("tool": "attach_shield" / "attach_weapon"), to a named target point given
## to bake() in world space. "aim" points a bone along a direction in the fighter's own space (x his right, y up,
## z ahead of him); it is used for arms, where bends are hard to guess. "rest": true says
## he kneels or lies ON the sand in that key: the baker settles him exactly onto it.
const FINISH_A := [
	{"t": 0.0},
	{"t": 0.28, "hips": Vector3(0, -0.08, -0.08), "bend": {
		"Spine": Vector3(0.1, 0.5, 0), "LeftUpLeg": Vector3(0.2, 0, 0), "LeftLeg": Vector3(-0.4, 0, 0),
		"RightUpLeg": Vector3(0.15, 0, 0), "RightLeg": Vector3(-0.4, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.8, -0.2, -0.4), "LeftForeArm": Vector3(-0.3, 0.3, 0.6),
			"RightArm": Vector3(0.6, -0.6, -0.3), "RightForeArm": Vector3(0.5, -0.6, 0.3)}},
	{"t": 0.5, "hips": Vector3(0, -0.1, 0.4), "bend": {
		"Spine": Vector3(0.55, -0.45, 0), "LeftUpLeg": Vector3(0.45, 0, 0), "LeftLeg": Vector3(-0.5, 0, 0),
		"RightUpLeg": Vector3(-0.45, 0, 0), "RightLeg": Vector3(-0.25, 0, 0)},
		"reach": {"LeftHand": {"to": "head", "pole": Vector3(-1, 0.3, -0.2)}},
		"aim": {"RightArm": Vector3(0.6, -0.5, -0.5), "RightForeArm": Vector3(0.6, -0.7, 0.0)}},
	{"t": 0.8, "hips": Vector3(0, -0.1, 0.4), "bend": {
		"Spine": Vector3(0.5, -0.4, 0), "LeftUpLeg": Vector3(0.45, 0, 0), "LeftLeg": Vector3(-0.5, 0, 0),
		"RightUpLeg": Vector3(-0.45, 0, 0), "RightLeg": Vector3(-0.25, 0, 0)},
		"reach": {"LeftHand": {"to": "head", "pole": Vector3(-1, 0.3, -0.2)}},
		"aim": {"RightArm": Vector3(0.6, -0.4, -0.5), "RightForeArm": Vector3(0.6, -0.5, 0.2)}},
	{"t": 1.2, "hips": Vector3(0, 0.02, 0.2), "bend": {
		"Spine": Vector3(-0.3, 0.3, 0), "LeftUpLeg": Vector3(0.5, 0, 0), "LeftLeg": Vector3(-0.4, 0, 0),
		"RightUpLeg": Vector3(-0.35, 0, 0), "RightLeg": Vector3(-0.2, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.85, 0.1, 0.4), "LeftForeArm": Vector3(-0.5, 0.2, 0.8),
			"RightArm": Vector3(0.3, 0.95, -0.15), "RightForeArm": Vector3(0.05, 0.85, -0.5)}},
	{"t": 1.42, "hips": Vector3(0, -0.2, 0.3), "bend": {
		"Spine": Vector3(0.45, -0.25, 0), "LeftUpLeg": Vector3(0.6, 0, 0), "LeftLeg": Vector3(-0.7, 0, 0),
		"RightUpLeg": Vector3(-0.4, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"reach": {"RightHand": {"to": "cut", "tool": "attach_weapon", "dir": Vector3(-0.1, -0.5, 0.86), "pole": Vector3(1, 0.2, -0.4)}},
		"aim": {"LeftArm": Vector3(-0.75, -0.55, -0.3), "LeftForeArm": Vector3(-0.6, -0.5, 0.4)}},
	{"t": 1.9, "hips": Vector3(0, -0.24, 0.3), "bend": {
		"Spine": Vector3(0.5, -0.25, 0), "LeftUpLeg": Vector3(0.6, 0, 0), "LeftLeg": Vector3(-0.7, 0, 0),
		"RightUpLeg": Vector3(-0.4, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.75, -0.55, -0.3), "LeftForeArm": Vector3(-0.6, -0.5, 0.4),
			"RightArm": Vector3(0.2, -0.6, 0.75), "RightForeArm": Vector3(0.0, -0.85, 0.5)}},
	{"t": 2.5, "hips": Vector3(0, 0, 0.1), "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"RightArm": Vector3(0.5, -0.8, 0.1), "RightForeArm": Vector3(0.3, -0.8, 0.5)}},
	{"t": 3.0},
]
const FINISH_V := [
	{"t": 0.0},
	{"t": 0.3, "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.7, -0.65, 0.15), "LeftForeArm": Vector3(-0.4, -0.7, 0.55)}},
	{"t": 0.5, "bend": {"Spine": Vector3(0.1, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.7, -0.65, 0.15), "LeftForeArm": Vector3(-0.4, -0.7, 0.55)}},
	{"t": 0.68, "hips": Vector3(0, -0.05, -0.12), "bend": {
		"Spine": Vector3(-0.45, 0, 0), "Head": Vector3(-0.5, 0, 0),
		"LeftUpLeg": Vector3(0.3, 0, 0), "LeftLeg": Vector3(-0.5, 0, 0), "RightUpLeg": Vector3(0.3, 0, 0), "RightLeg": Vector3(-0.5, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.85, -0.3, 0.1), "LeftForeArm": Vector3(-0.6, -0.2, 0.6),
			"RightArm": Vector3(0.8, -0.3, -0.3), "RightForeArm": Vector3(0.7, -0.6, 0.0)}},
	{"t": 1.1, "rest": true, "hips": Vector3(0, -0.46, -0.12), "bend": {
		"Spine": Vector3(0.45, 0, 0), "Head": Vector3(0.4, 0, 0),
		"LeftUpLeg": Vector3(0.25, 0, 0), "LeftLeg": Vector3(-1.75, 0, 0), "RightUpLeg": Vector3(0.25, 0, 0), "RightLeg": Vector3(-1.75, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.6, -0.75, -0.1), "LeftForeArm": Vector3(-0.35, -0.9, 0.2),
			"RightArm": Vector3(0.5, -0.85, 0.0), "RightForeArm": Vector3(0.3, -0.9, 0.2)}},
	{"t": 1.45, "rest": true, "hips": Vector3(0, -0.48, -0.12), "bend": {
		"Spine": Vector3(0.55, 0, 0), "Head": Vector3(0.5, 0, 0),
		"LeftUpLeg": Vector3(0.25, 0, 0), "LeftLeg": Vector3(-1.75, 0, 0), "RightUpLeg": Vector3(0.25, 0, 0), "RightLeg": Vector3(-1.75, 0, 0)},
		"aim": {"LeftArm": Vector3(-0.6, -0.75, -0.1), "LeftForeArm": Vector3(-0.35, -0.9, 0.2),
			"RightArm": Vector3(0.5, -0.85, 0.0), "RightForeArm": Vector3(0.3, -0.9, 0.2)}},
	{"t": 1.68, "hips": Vector3(0, -0.5, -0.4), "bend": {"Head": Vector3(-0.2, 0, 0)},
		"aim": {"Hips": Vector3(0, 0.75, -0.65), "LeftUpLeg": Vector3(-0.15, 0.55, 0.85), "LeftLeg": Vector3(-0.1, -0.75, 0.6),
			"RightUpLeg": Vector3(0.15, 0.5, 0.85), "RightLeg": Vector3(0.1, -0.8, 0.55),
			"LeftArm": Vector3(-0.8, 0.3, 0.3), "LeftForeArm": Vector3(-0.5, 0.5, 0.5),
			"RightArm": Vector3(0.8, 0.2, 0.2), "RightForeArm": Vector3(0.6, 0.4, 0.4)}},
	{"t": 1.98, "rest": true, "hips": Vector3(0, -0.66, -0.5), "bend": {"Neck": Vector3(-0.22, 0, 0), "Head": Vector3(-0.2, 0.3, 0)},
		"aim": {"Hips": Vector3(0, 0.03, -1), "LeftUpLeg": Vector3(-0.2, 0.0, 1), "LeftLeg": Vector3(-0.2, 0.05, 1),
			"RightUpLeg": Vector3(0.14, 0.0, 1), "RightLeg": Vector3(0.1, 0.25, 1),
			"LeftArm": Vector3(-0.85, 0.0, -0.5), "LeftForeArm": Vector3(-0.9, 0.0, 0.2),
			"RightArm": Vector3(0.8, 0.0, -0.6), "RightForeArm": Vector3(0.6, 0.0, -0.8)}},
	{"t": 3.0, "rest": true, "hips": Vector3(0, -0.66, -0.5), "bend": {"Neck": Vector3(-0.22, 0, 0), "Head": Vector3(-0.2, 0.3, 0)},
		"aim": {"Hips": Vector3(0, 0.03, -1), "LeftUpLeg": Vector3(-0.2, 0.0, 1), "LeftLeg": Vector3(-0.2, 0.05, 1),
			"RightUpLeg": Vector3(0.14, 0.0, 1), "RightLeg": Vector3(0.1, 0.25, 1),
			"LeftArm": Vector3(-0.85, 0.0, -0.5), "LeftForeArm": Vector3(-0.9, 0.0, 0.2),
			"RightArm": Vector3(0.8, 0.0, -0.6), "RightForeArm": Vector3(0.6, 0.0, -0.8)}},
]

## Bakes `keys` into a clip called `nm` in the fighter's AnimationPlayer. Returns false when
## the fighter has no skeleton, no player or no base clip.
static func bake(holder: Node3D, nm: String, keys: Array, base := "idle", targets := {}) -> bool:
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
		out.track_set_interpolation_type(nt, Animation.INTERPOLATION_LINEAR)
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
	# what each hand holds, as a point in that hand's own space (measured now, standing)
	var tool_off := {}
	for slot in ["attach_weapon", "attach_shield"]:
		if not holder.has_meta(slot):
			continue
		var hb: String = "RightHand" if slot == "attach_weapon" else "LeftHand"
		if not idx.has(hb):
			continue
		for mi in (holder.get_meta(slot) as Node3D).find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh != null:
				var mid: Vector3 = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb().get_center()
				tool_off[slot] = (skel.global_transform * skel.get_bone_global_pose(idx[hb])).affine_inverse() * mid
				break
	var kp := []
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
			var kid: int = kids[0]
			if b == "Hips":      # the hips point along the spine, not along a leg
				for c in kids:
					if _short(skel.get_bone_name(c)).begins_with("Spine"):
						kid = c
			var now := (skel.get_bone_global_pose(kid).origin - g.origin).normalized()
			if now.length() < 0.5 or want.length() < 0.01:
				continue
			var gb := g.basis.orthonormalized()
			if b == "Hips":
				# a fighting stance stands half turned: square the hips up as they tip over,
				# or he would come down rolled onto one side
				var up_s := (to_skel * Vector3.UP).normalized()
				var ahead := (to_skel * Vector3(0, 0, FWD)).normalized()
				var fz := gb.z - up_s * gb.z.dot(up_s)
				if fz.length() > 0.2:
					var yaw := fz.normalized().signed_angle_to(ahead, up_s)
					var tip := clampf(1.0 - want.normalized().dot(up_s), 0.0, 1.0)
					gb = Basis(up_s, yaw * tip) * gb
					now = (Basis(up_s, yaw * tip) * now).normalized()
			var turned := Basis(Quaternion(now, want.normalized())) * gb
			var par := skel.get_bone_parent(i)
			var pb := skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
			var q := (pb.inverse() * turned).get_rotation_quaternion()
			skel.set_bone_pose_rotation(i, q)
			pose[b] = q
		var off: Vector3 = k.get("hips", Vector3.ZERO)
		var key_hp: Vector3 = hip_base + (to_skel * Vector3(-off.x * FWD, off.y, off.z * FWD)) * unit
		var reach: Dictionary = k.get("reach", {})
		if not reach.is_empty() and idx.has("Hips"):
			skel.set_bone_pose_position(idx["Hips"], key_hp)
		for hand_name in reach:
			# a hand, with what it holds, goes to a real point: the arm is solved from
			# the shoulder (two bones, the elbow kept to the side the pole says)
			var r: Dictionary = reach[hand_name]
			if not idx.has(hand_name) or not targets.has(r.get("to", "")):
				continue
			var hand: int = idx[hand_name]
			var fore := skel.get_bone_parent(hand)
			var arm := skel.get_bone_parent(fore)
			var fb := _short(skel.get_bone_name(fore))
			var ab := _short(skel.get_bone_name(arm))
			if not rot_of.has(fb) or not rot_of.has(ab):
				continue
			var goal: Vector3 = skel.global_transform.affine_inverse() * (targets[r["to"]] as Vector3)
			var held_off: Vector3 = tool_off.get(r.get("tool", ""), Vector3.ZERO)
			var pole: Vector3 = r.get("pole", Vector3(-1.0 if hand_name.begins_with("Left") else 1.0, -0.6, -0.2))
			var pole_s := (to_skel * Vector3(-pole.x * FWD, pole.y, pole.z * FWD)).normalized()
			# "dir": the held thing must POINT this way when it lands (a blade coming down
			# on him): the hand goes to the place that puts its middle on the target
			var want_dir := Vector3.ZERO
			if r.has("dir") and held_off.length() > 0.001:
				var dv0: Vector3 = r["dir"]
				want_dir = (to_skel * Vector3(-dv0.x * FWD, dv0.y, dv0.z * FWD)).normalized()
				goal -= want_dir * held_off.length()
			var tip_off := held_off
			if want_dir != Vector3.ZERO:
				held_off = Vector3.ZERO
			var aim_at := goal
			var best := INF
			var best_a: Quaternion = pose[ab]
			var best_f: Quaternion = pose[fb]
			for it in 28:
				var sh := skel.get_bone_global_pose(arm).origin
				var l1 := (skel.get_bone_global_pose(fore).origin - sh).length()
				var l2 := (skel.get_bone_global_pose(hand).origin - skel.get_bone_global_pose(fore).origin).length()
				var dv := aim_at - sh
				var d := clampf(dv.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
				var nrm := dv.normalized()
				var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
				var hgt := sqrt(maxf(0.0, l1 * l1 - a * a))
				var side := pole_s - nrm * pole_s.dot(nrm)
				side = side.normalized() if side.length() > 0.01 else nrm.cross(Vector3.UP).normalized()
				var elbow := sh + nrm * a + side * hgt
				pose[ab] = _point(skel, arm, fore, elbow - sh)
				pose[fb] = _point(skel, fore, hand, sh + nrm * d - elbow)
				var held_at: Vector3 = skel.get_bone_global_pose(hand) * held_off
				var err := (goal - held_at).length()
				if err < best:
					best = err
					best_a = pose[ab]
					best_f = pose[fb]
				aim_at += (goal - held_at) * 0.45
			pose[ab] = best_a
			pose[fb] = best_f
			skel.set_bone_pose_rotation(arm, best_a)
			skel.set_bone_pose_rotation(fore, best_f)
			if want_dir != Vector3.ZERO and rot_of.has(hand_name):
				var hg := skel.get_bone_global_pose(hand)
				var now_d := (hg.basis.orthonormalized() * tip_off).normalized()
				var hb2 := Basis(Quaternion(now_d, want_dir)) * hg.basis.orthonormalized()
				var hq := (skel.get_bone_global_pose(fore).basis.orthonormalized().inverse() * hb2).get_rotation_quaternion()
				skel.set_bone_pose_rotation(hand, hq)
				pose[hand_name] = hq
				held_off = tip_off
				goal += want_dir * tip_off.length()
			if debug:
				var miss := ((skel.get_bone_global_pose(hand) * held_off) - goal).length() * skel.global_transform.basis.get_scale().y
				var far := (goal - skel.get_bone_global_pose(arm).origin).length() * skel.global_transform.basis.get_scale().y
				print("KEYPOSE reach ", nm, " t ", at, " ", hand_name, " -> ", r["to"], " misses by ", snappedf(miss, 0.01), " m; shoulder to goal ", snappedf(far, 0.01), " held off ", snappedf(held_off.length() * skel.global_transform.basis.get_scale().y, 0.01))
		kp.append({"t": at, "pose": pose, "rest": 1.0 if k.get("rest", false) else 0.0, "hp": key_hp})
	# Walk the move frame by frame ON THE RIG: stand the skeleton in the in-between pose,
	# measure the real body (its skinned mesh) and lift the hips by whatever is under the
	# sand, so no head, knee or shin goes into the ground between two key poses either.
	var cloud := _cloud(holder, skel)
	if debug:
		var cn := 0
		for cb in cloud:
			cn += (cloud[cb] as PackedVector3Array).size()
		print("KEYPOSE cloud bones ", cloud.size(), " points ", cn)
	var hips_i: int = idx.get("Hips", -1)
	var frames := maxi(1, int(ceil(out.length * RATE)))
	var worst := 0.0
	for fi in frames + 1:
		var at := minf(out.length, fi / RATE)
		var seg := 0
		while seg < kp.size() - 2 and at > float(kp[seg + 1]["t"]):
			seg += 1
		var k0: Dictionary = kp[seg]
		var k1: Dictionary = kp[mini(seg + 1, kp.size() - 1)]
		var span := float(k1["t"]) - float(k0["t"])
		var u := smoothstep(0.0, 1.0, clampf((at - float(k0["t"])) / span, 0.0, 1.0)) if span > 0.0001 else 1.0
		var now_pose := {}
		for b in k0["pose"]:
			var q0: Quaternion = k0["pose"][b]
			var q1: Quaternion = k1["pose"].get(b, q0)
			now_pose[b] = q0.slerp(q1, u)
			if idx.has(b):
				skel.set_bone_pose_rotation(idx[b], now_pose[b])
		var hp: Vector3 = (k0["hp"] as Vector3).lerp(k1["hp"], u)
		if hips_i >= 0:
			skel.set_bone_pose_position(hips_i, hp)
			var low := _lowest(holder, skel, cloud)
			var rest := lerpf(float(k0["rest"]), float(k1["rest"]), u)
			if low < GROUND:
				worst = maxf(worst, GROUND - low)
				hp += to_holder.basis.inverse() * Vector3(0, GROUND - low, 0)
			elif rest > 0.0:
				# a key marked "rest" lies or kneels ON the sand: bring him down onto it
				hp -= to_holder.basis.inverse() * Vector3(0, (low - GROUND) * rest, 0)
		for b in now_pose:
			out.rotation_track_insert_key(rot_of[b], at, now_pose[b])
		if hip_track >= 0:
			out.position_track_insert_key(hip_track, at, hp)
	last_lift = worst
	if debug:
		skel.set_bone_pose_position(hips_i, out.position_track_interpolate(hip_track, out.length))
		var mm := holder.global_transform.affine_inverse() * skel.global_transform
		var line := ""
		for nm3 in ["Hips", "Spine2", "Head", "HeadTop_End", "LeftArm", "LeftForeArm", "LeftHand", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightLeg", "RightFoot"]:
			if idx.has(nm3):
				var o := (mm * skel.get_bone_global_pose(idx[nm3])).origin
				line += "%s y%.2f z%.2f  " % [nm3, o.y, o.z]
		var per := ""
		for cb in cloud:
			var t2: Transform3D = mm * skel.get_bone_global_pose(cb)
			var lo := INF
			for v in (cloud[cb] as PackedVector3Array):
				lo = minf(lo, (t2 * v).y)
			if lo < 0.12:
				per += "%s %.2f  " % [_short(skel.get_bone_name(cb)), lo]
		print("KEYPOSE low parts: ", per)
		print("KEYPOSE end ", nm, ": ", line, " mesh low ", snappedf(_lowest(holder, skel, cloud), 0.001))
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

## Turns bone i so that it points at its child `kid` along `want` (skeleton space).
static func _point(skel: Skeleton3D, i: int, kid: int, want: Vector3) -> Quaternion:
	var g := skel.get_bone_global_pose(i)
	var now := (skel.get_bone_global_pose(kid).origin - g.origin).normalized()
	var q := skel.get_bone_pose_rotation(i)
	if now.length() < 0.5 or want.length() < 0.0001:
		return q
	var turned := Basis(Quaternion(now, want.normalized())) * g.basis.orthonormalized()
	var par := skel.get_bone_parent(i)
	var pb := skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	q = (pb.inverse() * turned).get_rotation_quaternion()
	skel.set_bone_pose_rotation(i, q)
	return q

## Where a bone is in the world at time t of one of his clips (to aim another fighter's
## blow at it). Leaves him standing in that pose until his next clip plays.
static func where(holder: Node3D, clip: String, t: float, bone: String) -> Vector3:
	var anim: AnimationPlayer = holder.get_meta("anim")
	var skel: Skeleton3D = holder.get_meta("skel")
	anim.play(clip)
	anim.seek(t, true)
	for i in skel.get_bone_count():
		if _short(skel.get_bone_name(i)) == bone:
			return skel.global_transform * skel.get_bone_global_pose(i).origin
	return holder.global_position

## How near two fighters' bodies come at time t of their clips: the smallest distance
## between their body joints (arms and hands aside), with the two joints' names.
const BODY_JOINTS := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftUpLeg", "RightUpLeg",
	"LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]
static func gap(a: Node3D, clip_a: String, b: Node3D, clip_b: String, t: float) -> Array:
	var best := [INF, "", ""]
	var pa := {}
	var pb := {}
	for j in BODY_JOINTS:
		pa[j] = where(a, clip_a, t, j)
		pb[j] = where(b, clip_b, t, j)
	# points along the bones too, so a shin through a thigh is seen
	var segs := [["Hips", "Head"], ["LeftUpLeg", "LeftLeg"], ["LeftLeg", "LeftFoot"], ["RightUpLeg", "RightLeg"], ["RightLeg", "RightFoot"]]
	for sa in segs:
		for sb in segs:
			for i in 5:
				var qa: Vector3 = (pa[sa[0]] as Vector3).lerp(pa[sa[1]], i / 4.0)
				for k in 5:
					var qb: Vector3 = (pb[sb[0]] as Vector3).lerp(pb[sb[1]], k / 4.0)
					var d := qa.distance_to(qb)
					if d < best[0]:
						best = [d, sa[0] + ">" + sa[1], sb[0] + ">" + sb[1]]
	return best

## His body as points that ride on the bones: every third point of the skinned mesh, kept
## in the space of the bone that moves it most. (Godot's own pose-baked mesh lags a frame
## behind poses set from code, so the skin is worked out here.)
static func _cloud(holder: Node3D, skel: Skeleton3D) -> Dictionary:
	var out := {}
	for n in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or mi.mesh == null:
			continue
		var bone_of := []
		for i in mi.skin.get_bind_count():
			var bi := mi.skin.get_bind_bone(i)
			if bi < 0:
				bi = skel.find_bone(mi.skin.get_bind_name(i))
			bone_of.append(bi)
		for sidx in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(sidx)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bs = arr[Mesh.ARRAY_BONES]
			var ws = arr[Mesh.ARRAY_WEIGHTS]
			if bs == null or ws == null or vs.is_empty():
				continue
			var per: int = bs.size() / vs.size()
			var j := 0
			while j < vs.size():
				var best := 0
				for c in per:
					if ws[j * per + c] > ws[j * per + best]:
						best = c
				var bind: int = bs[j * per + best]
				var bone: int = bone_of[bind] if bind < bone_of.size() else -1
				if bone >= 0:
					var pts: PackedVector3Array = out.get(bone, PackedVector3Array())
					pts.append(mi.skin.get_bind_pose(bind) * vs[j])
					out[bone] = pts
				j += 3
	return out

## The lowest point of the fighter in his own space, in the pose the skeleton stands in
## now: his real skinned body, and the joints (hands a little thicker, for what they hold).
static func _lowest(holder: Node3D, skel: Skeleton3D, cloud: Dictionary) -> float:
	var inv := holder.global_transform.affine_inverse()
	var low := INF
	var m := inv * skel.global_transform
	for i in skel.get_bone_count():
		var y := (m * skel.get_bone_global_pose(i)).origin.y
		var nm := _short(skel.get_bone_name(i))
		low = minf(low, y - (0.1 if nm.contains("Hand") or nm.contains("ForeArm") else 0.03))
	for bone in cloud:
		var t: Transform3D = m * skel.get_bone_global_pose(bone)
		var ry := Vector3(t.basis.x.y, t.basis.y.y, t.basis.z.y)
		var oy := t.origin.y
		for v in (cloud[bone] as PackedVector3Array):
			low = minf(low, ry.dot(v) + oy)
	return low

static func _short(bone: String) -> String:
	var b := bone.get_slice(":", bone.get_slice_count(":") - 1)
	if b.to_lower().begins_with("mixamorig"):
		b = b.substr(9).lstrip("0123456789").lstrip("_:")
	return b
