class_name BladeFloor3D
extends SkeletonModifier3D
## Keeps a held weapon out of the ground (Yahya, Dec 31: the swords went into the map's
## floor at the end of the skill and in the victory pose). The moves come from fighters with
## other arms and other weapons, so this looks at the real weapon every frame, after the
## animation: when its lowest point would be under the sand, the wrist turns the blade up just
## enough to lie on it, and a fist that is on the sand itself is lifted by the elbow.

const GAP := 0.05        # metres left between the weapon and the sand
const STEPS := 10

var holder: Node3D
var hand := -1
var arm := -1
var elbow := -1
var pivot: Node3D
var tip := Vector3.UP            # the weapon's far end, in the hand's own space
var pts := PackedVector3Array()  # its outermost points, in the hand's own space

static func add(holder_: Node3D, skel: Skeleton3D, hand_bone: int, pivot_: Node3D) -> void:
	var m := BladeFloor3D.new()
	m.holder = holder_
	m.hand = hand_bone
	m.pivot = pivot_
	m.arm = Char3D.bone(skel, "LeftArm" if skel.get_bone_name(hand_bone).ends_with("LeftHand") else "RightArm")
	m.elbow = skel.get_bone_parent(hand_bone)
	var all := PackedVector3Array()
	for mi in pivot_.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			all.append_array((Char3D._chain(mi, pivot_.get_parent()) as Transform3D) * (mi.mesh as Mesh).get_faces())
	if all.is_empty() or m.arm < 0:
		m.free()
		return
	# the points that stick out furthest in 26 directions are enough to find the lowest one
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				var d := pivot_.basis.orthonormalized() * Vector3(x, y, z)
				if d == Vector3.ZERO:
					continue
				var best := all[0]
				for p in all:
					if p.dot(d) > best.dot(d):
						best = p
				if not m.pts.has(best):
					m.pts.append(best)
	for p in m.pts:
		if p.length() > m.tip.length() or m.tip == Vector3.UP:
			m.tip = p
	m.name = "BladeFloor_%d" % hand_bone
	skel.add_child(m)

func _low(b: Basis, at: Vector3) -> float:
	var lo := INF
	for p in pts:
		lo = minf(lo, (b * p).y)
	return lo + at.y

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(holder) or not is_instance_valid(pivot) or not holder.is_inside_tree() or not sk.is_inside_tree() or not pivot.is_visible_in_tree():
		return
	# everything in metres above the fighter's own feet
	var X: Transform3D = holder.global_transform.affine_inverse() * sk.global_transform
	var h: Transform3D = X * sk.get_bone_global_pose(hand)
	var low := _low(h.basis, h.origin) - GAP
	if low >= 0.0:
		return
	# the wrist first: from where the blade points now towards the same heading, a little upwards
	var d := (h.basis * tip).normalized()
	var flat := Vector3(d.x, 0.0, d.z) + Vector3(0, 0, 0.3)
	if flat.length() < 0.01:
		flat = Vector3(0, 0, 1)
	var up := (flat.normalized() + Vector3(0, 0.3, 0)).normalized()
	var turn := Quaternion(d, up)
	var was := h.basis
	var best := 0.0
	var best_low := low
	var bad := 0.0
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		var l := _low(Basis(Quaternion.IDENTITY.slerp(turn, t)) * was, h.origin) - GAP
		if l > best_low:
			best_low = l
			best = t
		if l >= 0.0:
			for k in 6:      # the smallest turn that is enough
				var m := (bad + best) * 0.5
				if _low(Basis(Quaternion.IDENTITY.slerp(turn, m)) * was, h.origin) - GAP < 0.0:
					bad = m
				else:
					best = m
			best_low = 0.0
			break
		bad = t
	h.basis = Basis(Quaternion.IDENTITY.slerp(turn, best)) * was
	# a fist on the sand itself: the elbow bends and lifts it by what is still missing
	if best_low < 0.0:
		h.origin.y -= best_low
		_reach(sk, X, h.origin)
	h.basis = h.basis.orthonormalized().scaled(was.get_scale())
	sk.set_bone_global_pose(hand, X.affine_inverse() * h)

## Two-bone reach: the wrist comes to this place, the elbow stays on its own side.
func _reach(sk: Skeleton3D, X: Transform3D, to: Vector3) -> void:
	var a: Transform3D = X * sk.get_bone_global_pose(arm)
	var e: Transform3D = X * sk.get_bone_global_pose(elbow)
	var w: Vector3 = (X * sk.get_bone_global_pose(hand)).origin
	var l1 := (e.origin - a.origin).length()
	var l2 := (w - e.origin).length()
	var v := to - a.origin
	var n := clampf(v.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	v = v.normalized()
	var side := (e.origin - a.origin)
	side -= v * side.dot(v)
	side += Vector3(0, 0, -0.02)      # a straight arm bends its elbow backwards
	side = (side - v * side.dot(v)).normalized()
	var c := (l1 * l1 + n * n - l2 * l2) / (2.0 * n)
	var knee := a.origin + v * c + side * sqrt(maxf(0.0, l1 * l1 - c * c))
	a.basis = Basis(Quaternion((e.origin - a.origin).normalized(), (knee - a.origin).normalized())) * a.basis
	sk.set_bone_global_pose(arm, X.affine_inverse() * a)
	e = X * sk.get_bone_global_pose(elbow)
	w = (X * sk.get_bone_global_pose(hand)).origin
	e.basis = Basis(Quaternion((w - e.origin).normalized(), (a.origin + v * n - e.origin).normalized())) * e.basis
	sk.set_bone_global_pose(elbow, X.affine_inverse() * e)
