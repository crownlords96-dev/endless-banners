class_name TrojanShield
extends SkeletonModifier3D
## A shield never cuts through its owner (Yahya, Jan 2 2027). The moves of real people know nothing of the plate
## on his arm: after every other bend of the body this one looks where the plate is, and where his head, shoulders,
## arms, chest and legs are; what would come through the plate pushes the arm, then the plate, away from him.

const LIMBS := ["Head", "Neck", "Spine2", "Spine1", "Spine", "Hips", "LeftShoulder", "LeftArm", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightShoulder", "RightUpLeg"]
const MOST := 0.2              # metres the plate may leave his arm
const WIDE := {"t/kick": 1.4}     # the leg comes up where the plate is: the arm is out of its way from the start
## Whose own stance holds the plate flat over his knee: his arm is carried as in this other clip of his instead
const CARRY := {"sejong": "walk"}
const CARRIED := ["idle", "idle3", "strike", "strike2", "heavy", "skill1"]
const ARM := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand"]
const GAP := 0.012
const DEEP := 0.65             # what stands further before the plate is not cut by it, it is beyond it

static var _known := {}        # commander -> {"plate", "skin": [[bone, middle, radius, points]]}

var holder: Node3D
var pivot: Node3D
var ap: AnimationPlayer
var bi := -1                   # the bone the plate hangs on
var home := Transform3D()      # where it hangs when nothing is in its way
var metre := 1.0               # a unit of the pivot's space in metres
var pl := {}
var skin := []
var off := 0.0                 # metres it is pushed out now
var arm := -1
var carry := []                # [bone, turn] of that other arm
var carried := 0.0
var open := 0.0                # how far the arm is swung aside (radians)
var put_by := 0.0
var awake := true              # far from the camera nobody sees it

static func put(holder_: Node3D) -> TrojanShield:
	if not has(holder_):
		return null
	var m := TrojanShield.new()
	m.holder = holder_
	m.pivot = holder_.get_meta("attach_shield")
	var sk: Skeleton3D = holder_.get_meta("skel")
	m.bi = Char3D.bone(sk, (m.pivot.get_parent() as BoneAttachment3D).bone_name)
	m.home = m.pivot.transform
	m.arm = Char3D.bone(sk, "LeftArm")
	m.metre = (Char3D._chain(sk, holder_) * sk.get_bone_global_rest(m.bi) * m.home).basis.get_scale().x
	m.ap = holder_.get_meta("anim") if holder_.has_meta("anim") else null
	var id := String((holder_.get_meta("def", {}) as Dictionary).get("id", holder_.name))
	if not _known.has(id):
		_known[id] = _learn(holder_, sk, m)
	m.pl = _known[id]["plate"]
	if CARRY.has(id):
		for n: String in ARM:
			var i := Char3D.bone(sk, n)
			if i >= 0:
				m.carry.append([i, _still(m.ap, sk, i, CARRY[id]).basis.get_rotation_quaternion()])
	m.skin = _known[id]["skin"]
	if m.pl.is_empty():
		m.free()
		return null
	m.name = "TrojanShield"
	sk.add_child(m)              # the last of all
	return m

static func _learn(holder_: Node3D, sk: Skeleton3D, m: TrojanShield) -> Dictionary:
	var ap: AnimationPlayer = holder_.get_meta("anim") if holder_.has_meta("anim") else null
	# outward is away from his chest when he stands
	var pose := func(i: int) -> Transform3D:
		var x := Transform3D()
		var q := i
		while q >= 0:
			x = _still(ap, sk, q) * x
			q = sk.get_bone_parent(q)
		return x
	var chest: Vector3 = ((pose.call(m.bi) as Transform3D) * m.home).affine_inverse() * (pose.call(Char3D.bone(sk, "Spine2")) as Transform3D).origin
	return {"plate": plate(m.pivot, chest), "skin": _skin(sk)}

static func _still(ap: AnimationPlayer, sk: Skeleton3D, i: int, clip := "idle") -> Transform3D:
	var r := sk.get_bone_rest(i)
	var a := ap.get_animation(clip) if ap != null and ap.has_animation(clip) else null
	if a != null:
		for t in a.get_track_count():
			if String(a.track_get_path(t)).get_slice(":", 1) == sk.get_bone_name(i) and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				return Transform3D(Basis(a.rotation_track_interpolate(t, 0.0)).scaled(r.basis.get_scale()), r.origin)
	return r

## A few points of his skin for every limb, in its bone's space, as far apart as they can be.
static func _skin(sk: Skeleton3D) -> Array:
	var by := {}
	for n: String in LIMBS:
		var i := Char3D.bone(sk, n)
		if i >= 0:
			by[i] = []
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var ar := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			if ar[Mesh.ARRAY_BONES] == null or vs.is_empty():
				continue
			var bs: PackedInt32Array = PackedInt32Array(ar[Mesh.ARRAY_BONES])
			var ws: PackedFloat32Array = PackedFloat32Array(ar[Mesh.ARRAY_WEIGHTS])
			var per := bs.size() / vs.size()
			for i in range(0, vs.size(), maxi(1, vs.size() / 3000)):
				var best := i * per
				for q in per:
					if ws[i * per + q] > ws[best]:
						best = i * per + q
				var bone := mi.skin.get_bind_bone(bs[best])
				if bone < 0:
					bone = sk.find_bone(mi.skin.get_bind_name(bs[best]))
				if by.has(bone):
					(by[bone] as Array).append(mi.skin.get_bind_pose(bs[best]) * vs[i])
	var out := []
	for bone: int in by:
		var all: Array = by[bone]
		if all.is_empty():
			continue
		var mid := Vector3.ZERO
		for v: Vector3 in all:
			mid += v / all.size()
		var picked := PackedVector3Array()
		var near := []
		near.resize(all.size())
		near.fill(INF)
		var next := 0
		for i in all.size():
			if mid.distance_to(all[i]) > mid.distance_to(all[next]):
				next = i
		var r := mid.distance_to(all[next])
		for k in mini(10, all.size()):
			picked.append(all[next])
			var far := 0
			for i in all.size():
				near[i] = minf(near[i], (all[i] as Vector3).distance_to(all[next]))
				if near[i] > near[far]:
					far = i
			next = far
		out.append([bone, mid, r, picked])
	return out

## How far the plate must go out (metres) so that nothing of him comes through.
func need(sk: Skeleton3D) -> float:
	var to := (sk.get_bone_global_pose(bi) * home).affine_inverse()
	var o: Vector3 = pl["o"]
	var n: Vector3 = pl["n"]
	var lo: Array = pl["in"]
	var deep := DEEP / metre
	var gap := GAP / metre
	var wide := maxf(pl["ra"], pl["rb"])
	var most := 0.0
	for l: Array in skin:
		var x := to * sk.get_bone_global_pose(l[0])
		var c := x * (l[1] as Vector3) - o
		var r: float = float(l[2]) * x.basis.get_scale().x
		var h := c.dot(n)
		if h + r < 0.0 or h - r > deep or (c - n * h).length() > wide + r:
			continue
		var back := INF
		var top := -INF
		for v: Vector3 in l[3]:
			var p := x * v - o
			var z := p.dot(n)
			back = minf(back, z)
			var at := Vector2(p.dot(pl["a"]) / float(pl["ra"]), p.dot(pl["b"]) / float(pl["rb"])).length()
			if at < 1.0:
				top = maxf(top, z - float(lo[mini(5, int(at * 6.0))]))
		if top > -INF and back < 0.12 / metre:
			most = maxf(most, top + gap)
	return most * metre

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(pivot):
		return
	var dt := minf(get_process_delta_time(), 0.1)
	if not awake or not pivot.visible:
		off = 0.0
		open = 0.0
		lay()
		return
	if not carry.is_empty():
		carried = move_toward(carried, 1.0 if ap.assigned_animation in CARRIED else 0.0, dt * 7.0)
		hold(sk)
	var was := open
	# out at once, back gently
	settle(sk)
	open = maxf(open, was - dt * 2.5)
	if open > 0.0:
		_swing(sk, open - put_by)
	var want := minf(need(sk), MOST)
	off = lerpf(off, want, minf(1.0, dt * (30.0 if want > off else 6.0)))
	lay()

## The arm opens to the side, by as little as leaves the plate near his arm; `put_by` is what the bone has turned.
func settle(sk: Skeleton3D) -> void:
	open = 0.0
	put_by = 0.0
	var best := need(sk)
	var at: float = WIDE.get(ap.assigned_animation, 0.0) if ap != null else 0.0
	if (best <= MOST and at <= 0.0) or arm < 0:
		return
	var own := sk.get_bone_pose_rotation(arm)
	for k in (6 if at <= 0.0 else 0):
		put_by = 0.0
		sk.set_bone_pose_rotation(arm, own)
		_swing(sk, 0.25 * (k + 1))
		var n := need(sk)
		if n < best - 0.01:
			best = n
			at = 0.25 * (k + 1)
		if n <= MOST:
			break
	sk.set_bone_pose_rotation(arm, own)
	put_by = 0.0
	open = at
	if at > 0.0:
		_swing(sk, at)

func hold(sk: Skeleton3D) -> void:
	for c: Array in carry:
		sk.set_bone_pose_rotation(c[0], sk.get_bone_pose_rotation(c[0]).slerp(c[1], carried))

func _swing(sk: Skeleton3D, much: float) -> void:
	if absf(much) < 0.001:
		return
	put_by += much
	var up := sk.get_bone_parent(arm)
	var x := (Char3D._chain(sk, holder) * sk.get_bone_global_pose(up)).basis.orthonormalized()
	var turn := x.inverse() * Basis(Vector3.UP, much) * x
	sk.set_bone_pose_rotation(arm, (turn.get_rotation_quaternion() * sk.get_bone_pose_rotation(arm)).normalized())

func lay() -> void:
	pivot.transform = Transform3D(home.basis, home.origin + home.basis * (pl["n"] as Vector3) * (off / metre))

static func has(holder_: Node3D) -> bool:
	return holder_.has_meta("attach_shield") and not bool((holder_.get_meta("def", {}) as Dictionary).get("two_swords", false))

## The plate in its pivot's space: {"o": middle, "n": outward, "a", "b": the axes across, "ra", "rb": half sizes,
## "out": [how high the outer face is, by distance from the middle], "in": the inner face}.
static func plate(piv: Node3D, chest: Vector3) -> Dictionary:
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in piv.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh is ImmediateMesh:
			continue
		var x := Char3D._chain(mi, piv)
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				pts.append(x * v)
	if pts.is_empty():
		return {}
	var box := AABB(pts[0], Vector3.ZERO)
	for v in pts:
		box = box.expand(v)
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	ax.sort_custom(func(p, q): return box.size.dot(p) < box.size.dot(q))
	var o := box.get_center()
	var n: Vector3 = ax[0]
	if n.dot(chest - o) > 0.0:
		n = -n
	var d := {"o": o, "n": n, "a": ax[1], "b": ax[2], "ra": box.size.dot(ax[1]) * 0.5, "rb": box.size.dot(ax[2]) * 0.5}
	var up := []
	var lo := []
	up.resize(6)
	lo.resize(6)
	up.fill(-INF)
	lo.fill(INF)
	for v in pts:
		var q := v - o
		var r := Vector2(q.dot(ax[1]) / d["ra"], q.dot(ax[2]) / d["rb"]).length()
		var i := clampi(int(r * 6.0), 0, 5)
		up[i] = maxf(up[i], q.dot(n))
		lo[i] = minf(lo[i], q.dot(n))
	for i in range(1, 6):
		if up[i] == -INF:
			up[i] = up[i - 1]
			lo[i] = lo[i - 1]
	d["out"] = up
	d["in"] = lo
	return d
