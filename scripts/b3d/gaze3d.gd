class_name Gaze3D
extends SkeletonModifier3D
## His face stays on his opponent (Yahya, Dec 31: in every skill of every commander, only the
## face). After the animation the head, and the neck with it, turns to the opponent's face as
## far as a neck can; the body keeps the move. It lets go when he lies down, rolls through
## the air, celebrates, or has the opponent right behind him.

const SIDE := 1.15           # radians the head turns from the chest...
const TALL := 0.55           # ...and up or down
const BEHIND := 2.2          # further round than this he cannot see him
const NECK := 0.45           # the neck's share of the turn

var holder: Node3D
var neck := -1
var head := -1
var chest := -1
var want := false            # Fighter3D.tick says
var at := Vector3.ZERO       # the opponent's face, in the world
var w := 0.0
var yaw := 0.0
var tilt := 0.0

static func add(holder_: Node3D) -> Gaze3D:
	var sks := holder_.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk := sks[0] as Skeleton3D
	var g := Gaze3D.new()
	g.holder = holder_
	g.head = Char3D.bone(sk, "Head")
	g.neck = Char3D.bone(sk, "Neck")
	g.chest = Char3D.bone(sk, "Spine2")
	if g.head < 0 or g.neck < 0 or g.chest < 0:
		g.free()
		return null
	g.name = "Gaze"
	sk.add_child(g)
	return g

## Where the face is, for the one who looks at it.
func face() -> Vector3:
	var sk := get_skeleton()
	return sk.global_transform * sk.get_bone_global_pose(head).origin

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(holder):
		return
	var dt := minf(get_process_delta_time(), 0.1)
	# everything as the fighter himself has it: z ahead, y up
	var X: Transform3D = holder.global_transform.affine_inverse() * sk.global_transform
	var xb := X.basis.orthonormalized()
	var h: Transform3D = X * sk.get_bone_global_pose(head)
	var body: Basis = (X.basis * sk.get_bone_global_pose(chest).basis).orthonormalized() * (xb * sk.get_bone_global_rest(chest).basis.orthonormalized()).inverse()
	var ahead := body.z
	var to: Vector3 = holder.global_transform.affine_inverse() * at - h.origin
	var sees := want and body.y.y > 0.25 and Vector2(to.x, to.z).length() > 0.25
	var mine := atan2(ahead.x, ahead.z)
	var off := wrapf(atan2(to.x, to.z) - mine, -PI, PI)
	if absf(off) > BEHIND:
		sees = false
	w = move_toward(w, 1.0 if sees else 0.0, dt * (5.0 if sees else 7.0))
	if w <= 0.001:
		yaw = mine
		tilt = 0.0
		return
	if sees:
		var k := 1.0 - exp(-14.0 * dt)
		yaw += wrapf(mine + clampf(off, -SIDE, SIDE) - yaw, -PI, PI) * k
		tilt += (clampf(atan2(to.y, Vector2(to.x, to.z).length()), -TALL, TALL) - tilt) * k
	var goal := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt) * xb * sk.get_bone_global_rest(head).basis.orthonormalized()
	var now := h.basis.orthonormalized()
	var s := w * w * (3.0 - 2.0 * w)
	var end := now.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), s)
	var turn := end * now.get_rotation_quaternion().inverse()
	var n: Transform3D = X * sk.get_bone_global_pose(neck)
	n.basis = Basis(Quaternion.IDENTITY.slerp(turn, NECK)) * n.basis
	var back := X.affine_inverse()
	sk.set_bone_global_pose(neck, back * n)
	var size := h.basis.get_scale()
	h = X * sk.get_bone_global_pose(head)
	h.basis = Basis(end).scaled_local(size)
	sk.set_bone_global_pose(head, back * h)
