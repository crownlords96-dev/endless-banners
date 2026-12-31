class_name Steps3D
extends RefCounted
## The steps back and aside of every character, made from his own forward walk when he is
## built (Yahya, Dec 31: "the walk is right, use it for all the characters"). No clips to
## download and nothing to do for a new commander: whoever has a "walk" gets them.
##   walk_l / walk_r: the feet of his walk carry him sideways (one passes ahead of the other),
##     the toes and the hips turn part of the way, the back untwists and the chest, the arms
##     and whatever they hold stay as in his walk, on the enemy.
##   walk_back: his walk the other way round.
## A character with clips of his own in these slots keeps them.

const TOES := 58.0       # degrees the toes turn to where he goes
const HIPS := 46.0       # ...and the hips
const STRIDE := 0.92     # his sideways step beside his forward one
const FPS := 30.0
const LEGS := ["upleg", "leg", "foot", "toebase"]

static var made := {}    # id -> {slot: Animation, "pace": {slot: metres a second}} (built-in ones only)

static func add(holder: Node3D, id: String, skel: Skeleton3D, ap: AnimationPlayer) -> void:
	if skel == null or ap == null or not ap.has_animation("walk") or ap.has_animation("walk_l"):
		return
	var got: Dictionary = made.get(id, {})
	if got.is_empty():
		got = make(skel, ap.get_animation("walk"), Char3D._chain(skel, holder))
		if got.is_empty():
			return
		if Char3D.BUILTIN.has(id):
			made[id] = got
	var lib := ap.get_animation_library("")
	for slot in ["walk_back", "walk_l", "walk_r"]:
		lib.add_animation(slot, got[slot])
	holder.set_meta("step_pace", got["pace"])

## x along the first, y the part of the second across it.
static func _cols(x: Vector3, y: Vector3) -> Basis:
	x = x.normalized()
	y = (y - x * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y))

static func make(skel: Skeleton3D, walk: Animation, xf: Transform3D) -> Dictionary:
	var n := skel.get_bone_count()
	var bone := {}
	for i in n:
		bone[Char3D._plain(skel.get_bone_name(i))] = i
	for k in ["hips", "spine", "spine1", "spine2"]:
		if not bone.has(k):
			return {}
	for side in ["left", "right"]:
		for k in LEGS:
			if not bone.has(side + k):
				return {}
	var turn := xf.basis.orthonormalized()                  # skeleton space -> the holder's
	var ks := xf.basis.get_scale().y
	var rot := {}
	var pos := {}
	for t in walk.get_track_count():
		var b := skel.find_bone(walk.track_get_path(t).get_concatenated_subnames())
		if b >= 0 and walk.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot[b] = t
		elif b >= 0 and walk.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos[b] = t
	var chain := []                                         # only the bones that count here
	for k in ["hips", "spine", "spine1", "spine2", "leftupleg", "leftleg", "leftfoot", "lefttoebase", "rightupleg", "rightleg", "rightfoot", "righttoebase"]:
		chain.append(bone[k])
	var up_of := func(b: int) -> Transform3D:
		var out := Transform3D.IDENTITY
		var q := skel.get_bone_parent(b)
		while q >= 0:
			out = skel.get_bone_rest(q) * out
			q = skel.get_bone_parent(q)
		return out
	var root: Transform3D = up_of.call(bone["hips"])        # what stands above the hips never moves
	# --- his walk, frame by frame, in the holder's space
	var frames := maxi(8, int(round(walk.length * FPS)))
	var film := []
	for f in frames + 1:
		var at := walk.length * f / frames
		var g := {}
		for b in chain:
			var rest := skel.get_bone_rest(b)
			var l := Transform3D(Basis(walk.rotation_track_interpolate(rot[b], at)) if rot.has(b) else rest.basis,
				walk.position_track_interpolate(pos[b], at) if pos.has(b) else rest.origin)
			var p := skel.get_bone_parent(b)
			g[b] = (g[p] if g.has(p) else root) * l
		film.append(g)
	var where := func(g: Dictionary, b: int) -> Vector3: return xf * (g[b] as Transform3D).origin
	var way := func(g: Dictionary, b: int) -> Basis: return turn * (g[b] as Transform3D).basis.orthonormalized()
	var hips: int = bone["hips"]
	var mid := Vector3.ZERO
	for g in film:
		mid += where.call(g, hips) / film.size()
	# how fast a planted foot slides back under him
	var low := INF
	for g in film:
		for side in ["left", "right"]:
			low = minf(low, (where.call(g, bone[side + "foot"]) as Vector3).y)
	var slid := []
	for f in frames:
		for side in ["left", "right"]:
			var a: Vector3 = where.call(film[f], bone[side + "foot"])
			var b2: Vector3 = where.call(film[f + 1], bone[side + "foot"])
			if a.y < low + 0.05 and b2.y < low + 0.05 and b2.z < a.z:
				slid.append((a.z - b2.z) * frames / walk.length)
	slid.sort()
	var pace: float = slid[slid.size() / 2] if not slid.is_empty() else 1.7
	var out := {"pace": {"walk_back": pace, "walk_l": pace * STRIDE, "walk_r": pace * STRIDE}, "miss": 0.0}
	# --- back: the same steps in the other order
	var back := Animation.new()
	back.length = walk.length
	back.loop_mode = Animation.LOOP_LINEAR
	for t in walk.get_track_count():
		var type := walk.track_get_type(t)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var nt := back.add_track(type)
		back.track_set_path(nt, walk.track_get_path(t))
		for f in frames + 1:
			var at := walk.length * f / frames
			if type == Animation.TYPE_ROTATION_3D:
				back.rotation_track_insert_key(nt, at, walk.rotation_track_interpolate(t, walk.length - at))
			else:
				back.position_track_insert_key(nt, at, walk.position_track_interpolate(t, walk.length - at))
	out["walk_back"] = back
	# --- aside
	var fwd := Vector3.BACK                                 # he faces +z, his left is +x
	var limb := {}
	for side in ["left", "right"]:
		var r := []
		for k in LEGS:
			r.append(turn * skel.get_bone_global_rest(bone[side + k]).basis.orthonormalized())
			r.append(xf * skel.get_bone_global_rest(bone[side + k]).origin)
		var u: Vector3 = r[3] - r[1]
		var v: Vector3 = r[5] - r[3]
		limb[side] = [u.length(), v.length(), _cols(u, fwd).inverse() * r[0], _cols(v, fwd).inverse() * r[2]]
	var tall: float = (limb["left"][0] + limb["left"][1]) / 0.85     # against a body of 1.8 m
	for slot in ["walk_l", "walk_r"]:
		var sg := 1.0 if slot == "walk_l" else -1.0
		var go := Basis(Vector3.UP, sg * PI / 2.0)
		var toes := Basis(Vector3.UP, sg * deg_to_rad(TOES))
		var an := Animation.new()
		an.length = walk.length
		an.loop_mode = Animation.LOOP_LINEAR
		var track := {}
		for t in walk.get_track_count():
			walk.copy_track(t, an)
		for b in chain:
			if rot.has(b):
				track[b] = rot[b]
				while an.track_get_key_count(rot[b]) > 0:
					an.track_remove_key(rot[b], 0)
			else:
				track[b] = an.add_track(Animation.TYPE_ROTATION_3D)
				an.track_set_path(track[b], NodePath(String(walk.track_get_path(rot[hips])).get_slice(":", 0) + ":" + skel.get_bone_name(b)))
		var ht: int = pos[hips] if pos.has(hips) else -1
		if ht >= 0:
			while an.track_get_key_count(ht) > 0:
				an.track_remove_key(ht, 0)
		for f in frames + 1:
			var at := walk.length * f / frames
			var g: Dictionary = film[f]
			var w := {}                                     # each bone's turn in the holder's space
			for e in [["hips", HIPS], ["spine", HIPS * 0.62], ["spine1", HIPS * 0.28], ["spine2", 0.0]]:
				w[bone[e[0]]] = Basis(Vector3.UP, sg * deg_to_rad(e[1])) * way.call(g, bone[e[0]])
			var hp: Vector3 = where.call(g, hips)
			var hn := Vector3(mid.x, mid.y + (hp.y - mid.y) * 0.7 - 0.045 * tall, mid.z) + go * Vector3(hp.x - mid.x, 0, 0) * 0.7
			for side in ["left", "right"]:
				var a: int = bone[side + "upleg"]
				var l: Array = limb[side]
				var top: Vector3 = hn + (w[hips] as Basis) * ((way.call(g, hips) as Basis).inverse() * (where.call(g, a) - hp))
				var fp: Vector3 = where.call(g, bone[side + "foot"])
				var to := Vector3(mid.x, fp.y, mid.z) + go * Vector3(fp.x - mid.x, 0, (fp.z - mid.z) * STRIDE)
				var d := to - top
				var r := minf(d.length(), (l[0] + l[1]) * 0.998)
				out["miss"] = maxf(out["miss"], d.length() - r)
				d = d.normalized()
				var c := clampf((l[0] * l[0] + r * r - l[1] * l[1]) / (2.0 * l[0] * r), -1.0, 1.0)
				var knee_way: Vector3 = toes * fwd
				knee_way = (knee_way - d * knee_way.dot(d)).normalized()
				var knee: Vector3 = top + d * (l[0] * c) + knee_way * (l[0] * sqrt(maxf(0.0, 1.0 - c * c)))
				w[a] = _cols(knee - top, knee_way) * l[2]
				w[bone[side + "leg"]] = _cols(top + d * r - knee, knee_way) * l[3]
				w[bone[side + "foot"]] = toes * way.call(g, bone[side + "foot"])
				w[bone[side + "toebase"]] = toes * way.call(g, bone[side + "toebase"])
			for b in chain:
				var p := skel.get_bone_parent(b)
				var over: Basis = w[p] if w.has(p) else turn * root.basis.orthonormalized()
				an.rotation_track_insert_key(track[b], at, (over.inverse() * w[b]).orthonormalized().get_rotation_quaternion())
			if ht >= 0:
				an.position_track_insert_key(ht, at, root.affine_inverse() * (xf.affine_inverse() * hn))
		out[slot] = an
	return out
