class_name Slip3D
extends SkeletonModifier3D
## How he keeps his balance on the ice (Fighter3D.skate): the body leans against the way it
## slides and sways, both arms come out to the sides, more and more until he falls.

var f: Fighter3D
var holder: Node3D
var spine: Array[int] = []
var arms: Array[int] = []
var w := 0.0
var fear := 0.0              # 0 to 1: how near he is to falling (Frost3D)
var t := 0.0
var lean := Vector3.ZERO

static func add(f_: Fighter3D) -> Slip3D:
	var sks := f_.holder.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk := sks[0] as Skeleton3D
	var s := Slip3D.new()
	s.f = f_
	s.holder = f_.holder
	for b in ["Spine", "Spine1"]:
		s.spine.append(Char3D.bone(sk, b))
	for b in ["LeftArm", "RightArm"]:
		s.arms.append(Char3D.bone(sk, b))
	if s.spine.has(-1) or s.arms.has(-1):
		s.free()
		return null
	s.name = "Slip"
	sk.add_child(s)
	sk.move_child(s, 0)      # the face and the weapon are put right after it
	return s

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or f == null or not is_instance_valid(holder):
		return
	var dt := minf(get_process_delta_time(), 0.1)
	var go := f.skate.length()
	var on := f.ice and f.state == "free" and go > 0.4
	w = move_toward(w, clampf(go / 1.8, 0.0, 1.0) if on else 0.0, dt * 4.0)
	if w <= 0.001:
		return
	t += dt * (6.0 + 5.0 * fear)
	var X: Transform3D = holder.global_transform.affine_inverse() * sk.global_transform
	var back := X.affine_inverse()
	var way := holder.global_basis.inverse() * f.skate
	lean = lean.lerp(way.normalized(), minf(1.0, dt * 6.0))
	var sway := sin(t) * (0.1 + 0.16 * fear)
	# the upper body falls behind the feet
	var tip := Vector3.UP.cross(-lean) * (0.32 + 0.2 * fear) + Vector3(0, 0, 1) * sway + Vector3(1, 0, 0) * sin(t * 0.7) * 0.08 * fear
	if tip.length() > 0.001:
		var part := Basis(tip.normalized(), tip.length() * 0.5 * w)
		for b in spine:
			var p: Transform3D = X * sk.get_bone_global_pose(b)
			p.basis = part * p.basis
			sk.set_bone_global_pose(b, back * p)
	for i in 2:
		var p: Transform3D = X * sk.get_bone_global_pose(arms[i])
		var elbow := sk.get_bone_children(arms[i])[0]
		var now: Vector3 = ((X * sk.get_bone_global_pose(elbow)).origin - p.origin).normalized()
		var side := 1.0 if i == 0 else -1.0
		var out := Vector3(side, -0.12 + 0.45 * sin(t + i * PI) * (0.4 + 0.6 * fear), 0.25).normalized()
		p.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, out), 0.7 * w)) * p.basis
		sk.set_bone_global_pose(arms[i], back * p)
		# and the forearm opens with it
		var e: Transform3D = X * sk.get_bone_global_pose(elbow)
		var wrist := sk.get_bone_children(elbow)[0]
		now = ((X * sk.get_bone_global_pose(wrist)).origin - e.origin).normalized()
		out = (out + Vector3(0, 0.35 + 0.3 * sin(t * 1.3 + i * PI), 0.3)).normalized()
		e.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, out), 0.75 * w)) * e.basis
		sk.set_bone_global_pose(elbow, back * e)
