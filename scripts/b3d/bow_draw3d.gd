class_name BowDraw3D
extends SkeletonModifier3D
## Brings the archer's pulling hand onto the string while he draws. A borrowed draw clip
## rarely puts the hand where this character's bow is, so after the animation the arm
## (upper arm + forearm) is turned until the fingers hook at `pull` from the shoulder, and
## the hand is turned so the fingers point at the bow. `w` 0..1 is how much.

var up_b := -1
var lo_b := -1
var hand_b := -1
var grab := Vector3.ZERO      # where the fingers hook, in the hand bone's space
var pull := Vector3.ZERO      # full draw: the hook, from the pulling shoulder (skeleton space)
var aim := Vector3.ZERO       # the middle of the string at rest (skeleton space)
var elbow := Vector3.ZERO     # where the elbow points at full draw (skeleton space); zero = as in the clip
var w := 0.0
var hook := Vector3.ZERO      # where the fingers are now (skeleton space)

func bones(sk: Skeleton3D, hand: int) -> void:
	hand_b = hand
	lo_b = sk.get_bone_parent(hand) if hand >= 0 else -1
	up_b = sk.get_bone_parent(lo_b) if lo_b >= 0 else -1

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or up_b < 0:
		return
	var tu := sk.get_bone_global_pose(up_b)
	var tl := sk.get_bone_global_pose(lo_b)
	var th := sk.get_bone_global_pose(hand_b)
	hook = th * grab
	if w <= 0.001:
		return
	var a := tu.origin
	var b := tl.origin
	var c := th.origin
	# the fingers point from the hook at the bow; the wrist lies behind the hook on that line
	var g := a + pull
	var reach := th.basis * grab
	var f := (aim - g).normalized()
	var turn := Quaternion().slerp(Quaternion(reach.normalized(), f), w)
	var hb := Basis(turn) * th.basis
	var t := c.lerp(g - f * reach.length(), w)
	var l1 := (b - a).length()
	var l2 := (c - b).length()
	var d := clampf((t - a).length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := (t - a).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var out := sqrt(maxf(0.0, l1 * l1 - along * along))
	# the elbow keeps the side it bends to in the clip
	var pole := (b - a) - dir * (b - a).dot(dir)
	if elbow != Vector3.ZERO:
		var want := elbow - dir * elbow.dot(dir)
		pole = pole.normalized().slerp(want.normalized(), w) if pole.length() > 0.0001 else want
	pole = pole.normalized() if pole.length() > 0.0001 else Vector3.DOWN
	var b2 := a + dir * along + pole * out
	var c2 := a + dir * d
	var r1 := Quaternion((b - a).normalized(), (b2 - a).normalized())
	var r2 := Quaternion((r1 * (c - b)).normalized(), (c2 - b2).normalized())
	sk.set_bone_global_pose(up_b, Transform3D(Basis(r1) * tu.basis, a))
	sk.set_bone_global_pose(lo_b, Transform3D(Basis(r2 * r1) * tl.basis, b2))
	sk.set_bone_global_pose(hand_b, Transform3D(hb, c2))
	hook = c2 + hb * grab
