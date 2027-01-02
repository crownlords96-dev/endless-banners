class_name TrojanMotion
## Real people's movements for the Trojan Horse mode (Yahya, Jan 2 2027: several kinds of every move). One small
## file (assets/3d/trojan/motion.res, made by tools/trojan_motion.py) says how each limb turns from a T-pose;
## here a move is fitted to one commander's own skeleton, his sizes and his feet, the first time it is needed.
## On his player the moves are called "t/walk_march" and so on.

const FILE := "res://assets/3d/trojan/motion.res"
const LIB := "t"
const NEXT := {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
	"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}

static var _res: Resource
static var _bodies := {}        # commander -> his fitted moves, shared by everyone who wears him

static func all() -> Array:
	return (_file().get_meta("clips") as Dictionary).keys()

static func info(nm: String) -> Dictionary:
	return (_file().get_meta("clips") as Dictionary)[nm]

static func _file() -> Resource:
	if _res == null:
		_res = load(FILE)
	return _res

## The mode is over: nothing stays in memory.
static func drop() -> void:
	_bodies.clear()
	_res = null

## The name his player knows the move by, fitted now if it was not yet. "" if he cannot.
static func of(f: Fighter3D, nm: String) -> String:
	var ap := f.anim
	if ap == null or not f.holder.has_meta("skel"):
		return ""
	if not _bodies.has(f.id):
		_bodies[f.id] = _body(f.holder, ap)
	var b: Dictionary = _bodies[f.id]
	if b.is_empty():
		return ""
	if not ap.has_animation_library(LIB):
		# a player must not be given moves while he plays one (Godot 4.5 keeps pointers into the list: it crashes),
		# so he gets them all now, empty, and each is filled when it is first needed
		var was := f.cur
		ap.stop(true)
		ap.add_animation_library(LIB, b["lib"])
		if was != "":
			f.cur = ""
			f.play(was, 1.0, 0.0)
	if not (b["ready"] as Dictionary).has(nm):
		b["ready"][nm] = true
		_fit(b, nm, (b["lib"] as AnimationLibrary).get_animation(nm))
	return LIB + "/" + nm

## How far a walk carries him in one second at its own speed (metres), for his size.
static func pace(f: Fighter3D, nm: String) -> float:
	var i := info(nm)
	return float(i["far"]) * float(_bodies[f.id]["hip"]) / float(i["long"]) if _bodies.has(f.id) else 1.5

## What does not change from move to move: his bones at rest and how they differ from the T-pose.
static func _body(holder: Node3D, ap: AnimationPlayer) -> Dictionary:
	var sk: Skeleton3D = holder.get_meta("skel")
	var idle := ap.get_animation("idle") if ap.has_animation("idle") else null
	if idle == null:
		return {}
	var x := Char3D._chain(sk, holder)
	var turn := x.basis.orthonormalized().get_rotation_quaternion()
	var b := {"lib": AnimationLibrary.new(), "x": x, "turn": turn, "bones": [], "count": sk.get_bone_count(), "shield": TrojanShield.has(holder)}
	var names: PackedStringArray = _file().get_meta("bones")
	var at := {}
	for nm in names:
		at[nm] = Char3D.bone(sk, nm)
	if int(at["Hips"]) < 0 or int(at["LeftFoot"]) < 0 or int(at["RightHand"]) < 0:
		return {}
	var spot := func(i: int) -> Vector3: return x * sk.get_bone_global_rest(i).origin
	var fix := {}
	for nm: String in NEXT:
		var d: Vector3 = (spot.call(at[NEXT[nm]]) as Vector3) - (spot.call(at[nm]) as Vector3)
		var ideal := Vector3.DOWN if "Leg" in nm else Vector3.RIGHT if nm.begins_with("Left") else Vector3.LEFT
		fix[nm] = Quaternion(d.normalized(), ideal)
	fix["LeftHand"] = fix["LeftForeArm"]
	fix["RightHand"] = fix["RightForeArm"]
	var path := ""
	var still := {}
	for t in idle.get_track_count():
		var p := idle.track_get_path(t)
		path = String(p.get_concatenated_names())
		if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D and idle.track_get_key_count(t) > 0:
			still[sk.find_bone(p.get_concatenated_subnames())] = idle.track_get_key_value(t, 0)
	b["path"] = path
	var other := String(TrojanShield.CARRY.get(String((holder.get_meta("def", {}) as Dictionary).get("id", "")), ""))
	if other != "" and ap.has_animation(other):        # the plate is carried as in this clip of his
		for n: String in TrojanShield.ARM:
			var i := Char3D.bone(sk, n)
			if i >= 0:
				still[i] = TrojanShield._still(ap, sk, i, other).basis.get_rotation_quaternion()
	# parents first
	var order := []
	for i in sk.get_bone_count():
		order.append(i)
	for i: int in order:
		var k := -1
		for n in names.size():
			if int(at[names[n]]) == i:
				k = n
		var r := sk.get_bone_rest(i)
		var q: Quaternion = turn * sk.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
		(b["bones"] as Array).append({"name": sk.get_bone_name(i), "up": sk.get_bone_parent(i), "src": k, "rest": r, "still": still.get(i, r.basis.get_rotation_quaternion()),
			"to": (fix[names[k]] as Quaternion) * q if k >= 0 and fix.has(names[k]) else q, "hand": k >= 0 and names[k].ends_with("Hand"), "toe": k >= 0 and names[k].ends_with("ToeBase")})
	for nm: String in all():
		var a := Animation.new()
		a.length = float(info(nm)["long"])
		a.loop_mode = Animation.LOOP_LINEAR if info(nm)["loop"] else Animation.LOOP_NONE
		(b["lib"] as AnimationLibrary).add_animation(nm, a)
	b["ready"] = {}
	b["hips"] = at["Hips"]
	b["feet"] = [at["LeftFoot"], at["RightFoot"], at["LeftToeBase"], at["RightToeBase"]]
	var flat := []
	for i: int in b["feet"]:
		flat.append((spot.call(i) as Vector3).y if i >= 0 else INF)
	b["flat"] = flat
	b["tips"] = [at["LeftHand"], at["RightHand"]] + ([at["Head"]] if int(at["Head"]) >= 0 else [])
	b["floor"] = minf(flat[2], flat[3]) if int(at["LeftToeBase"]) >= 0 else 0.02
	b["hip"] = (spot.call(at["Hips"]) as Vector3).y - float(b["floor"])
	b["hip_at"] = spot.call(at["Hips"])
	return b

static func _fit(b: Dictionary, nm: String, a: Animation) -> void:
	var i := info(nm)
	var data: PackedByteArray = _file().get_meta("data")
	var nb: int = (_file().get_meta("bones") as PackedStringArray).size()
	var n := int(i["frames"])
	var at := int(i["at"])
	var long := float(i["long"])
	var bones: Array = b["bones"]
	var tracks := []
	for bo: Dictionary in bones:
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, "%s:%s" % [b["path"], bo["name"]])
		tracks.append(t)
	var hips := int(b["hips"])
	var ht := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(ht, "%s:%s" % [b["path"], bones[hips]["name"]])
	var x: Transform3D = b["x"]
	var hip := float(b["hip"])
	var more := at + n * nb * 8
	var world := []
	var place := []
	world.resize(bones.size())
	place.resize(bones.size())
	var fk := []              # the bones from his hips to his feet
	for e: int in b["feet"]:
		var q := e
		while q >= 0 and q != hips:
			if not fk.has(q):
				fk.append(q)
			q = int(bones[q]["up"])
	fk.sort()
	var high := []            # and to his hands and his head, which never go into the ground either
	for e: int in b["tips"]:
		var q := e
		while q >= 0 and q != hips:
			if not fk.has(q) and not high.has(q):
				high.append(q)
			q = int(bones[q]["up"])
	high.sort()
	var arm := []
	if b.get("shield", false):
		for k in bones.size():
			for e in ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand"]:
				if String(bones[k]["name"]).ends_with(e):
					arm.append(k)
	for f in n:
		var time := long * f / (n - 1)
		for k in bones.size():
			var bo: Dictionary = bones[k]
			var up := int(bo["up"])
			var pw: Quaternion = world[up] if up >= 0 else b["turn"]
			var local: Quaternion = bo["still"]
			if int(bo["src"]) >= 0 and not bo["toe"]:
				var o := at + (f * nb + int(bo["src"])) * 8
				var d := Quaternion(data.decode_s16(o), data.decode_s16(o + 2), data.decode_s16(o + 4), data.decode_s16(o + 6)).normalized()
				var want := (pw.inverse() * d * (bo["to"] as Quaternion)).normalized()
				if arm.has(k):        # the shield is carried his own way: the man the move comes from had none
					local = want.slerp(local, 0.82)
				else:
					local = local.slerp(want, 0.4) if bo["hand"] else want       # his own grip, moved a little
			elif bo["toe"]:
				local = (bo["rest"] as Transform3D).basis.get_rotation_quaternion()
			world[k] = pw * local
			a.rotation_track_insert_key(tracks[k], time, local)
		var s := more + f * 16
		var low := data.decode_float(s + 12) * hip
		var p := Vector3((b["hip_at"] as Vector3).x + data.decode_float(s) * hip, float(b["floor"]) + data.decode_float(s + 4) * hip,
			(b["hip_at"] as Vector3).z + data.decode_float(s + 8) * hip)
		# his lower foot is as high as the man's it was taken from
		place[hips] = p
		for k: int in fk:
			var up := int(bones[k]["up"])
			place[k] = (place[up] as Vector3) + (world[up] as Quaternion) * ((bones[k]["rest"] as Transform3D).origin * x.basis.get_scale().x)
		var mine := INF
		for e in 4:
			if int(b["feet"][e]) >= 0:
				mine = minf(mine, (place[b["feet"][e]] as Vector3).y - float(b["flat"][e]))
		p.y += (low - mine) * (1.0 - smoothstep(0.15 * hip, 0.5 * hip, low))
		p.y = maxf(p.y, 0.13 * hip)
		place[hips] = p
		for k: int in high:
			var up := int(bones[k]["up"])
			place[k] = (place[up] as Vector3) + (world[up] as Quaternion) * ((bones[k]["rest"] as Transform3D).origin * x.basis.get_scale().x)
		for e in (b["tips"] as Array).size():
			p.y = maxf(p.y, p.y + float(b["floor"]) + 0.07 * hip - (place[b["tips"][e]] as Vector3).y)
		var pu := int(bones[hips]["up"])
		var px := x
		if pu >= 0:
			var chain: Transform3D = bones[pu]["rest"]
			var g := int(bones[pu]["up"])
			while g >= 0:
				chain = (bones[g]["rest"] as Transform3D) * chain
				g = int(bones[g]["up"])
			px = x * chain
		a.position_track_insert_key(ht, time, px.affine_inverse() * p)
