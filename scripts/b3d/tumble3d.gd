class_name Tumble3D
extends SkeletonModifier3D
## How he falls and gets up again (Fighter3D.knock). The feet go from under him, he lands on
## his seat, then on his back; he sits up behind his shield, comes to one knee and stands,
## unsure for a moment. The poses are directions of the limbs, so every commander can do it,
## and the lowest part of the body always lies on the ground.
## Space: the fighter's own, z ahead, x to his left, y up.

## at: place in the fall (0..1), then in the rise (1..2). lean: the back's lean (1.57 = lying).
## curl: how far the chest bends forward. high: the hips at least this high (1 = standing).
## back: the hips behind where he stood. The limbs: upper, lower, for left and right.
const FALL := [
	{"at": 0.0, "lean": 0.1, "curl": 0.0, "high": 0.95, "back": 0.0,
		"ll": [Vector3(0.12, -0.9, 0.4), Vector3(0.0, -1.0, 0.1)], "lr": [Vector3(-0.12, -0.8, 0.6), Vector3(0.0, -0.9, 0.3)],
		"al": [Vector3(0.9, -0.1, 0.2), Vector3(0.7, 0.5, 0.3)], "ar": [Vector3(-0.9, -0.1, 0.2), Vector3(-0.7, 0.5, 0.3)]},
	{"at": 0.35, "lean": 0.6, "curl": 0.25, "high": 0.66, "back": 0.1,
		"ll": [Vector3(0.15, -0.25, 1.0), Vector3(0.05, -0.45, 0.9)], "lr": [Vector3(-0.15, 0.1, 1.0), Vector3(-0.05, 0.0, 1.0)],
		"al": [Vector3(0.8, 0.5, 0.2), Vector3(0.5, 0.8, 0.3)], "ar": [Vector3(-0.8, 0.5, 0.2), Vector3(-0.5, 0.8, 0.2)]},
	{"at": 0.62, "lean": 0.95, "curl": 0.35, "high": 0.0, "back": 0.25,
		"ll": [Vector3(0.18, 0.35, 0.9), Vector3(0.05, 0.0, 1.0)], "lr": [Vector3(-0.18, 0.55, 0.8), Vector3(-0.05, 0.3, 0.95)],
		"al": [Vector3(0.85, 0.1, -0.2), Vector3(0.6, 0.5, 0.3)], "ar": [Vector3(-0.8, -0.2, -0.5), Vector3(-0.6, -0.1, -0.6)]},
	{"at": 0.82, "lean": 1.55, "curl": 0.05, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.18, 0.7, 0.7), Vector3(0.05, 0.25, 0.95)], "lr": [Vector3(-0.2, 0.8, 0.6), Vector3(-0.05, 0.1, 1.0)],
		"al": [Vector3(0.95, 0.15, -0.1), Vector3(0.8, 0.35, -0.3)], "ar": [Vector3(-0.95, 0.0, -0.3), Vector3(-0.7, 0.05, -0.7)]},
	{"at": 1.0, "lean": 1.52, "curl": 0.1, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.22, 0.02, 1.0), Vector3(0.1, -0.05, 1.0)], "lr": [Vector3(-0.22, 0.6, 0.8), Vector3(-0.05, -0.45, 0.88)],
		"al": [Vector3(0.95, 0.0, 0.25), Vector3(0.7, 0.15, 0.6)], "ar": [Vector3(-0.95, -0.02, -0.1), Vector3(-0.85, 0.02, -0.4)]},
]
## Where every way up ends.
const STAND := {"at": 2.0, "lean": -0.12, "curl": 0.12, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.18, -0.95, 0.3), Vector3(0.03, -1.0, -0.15)], "lr": [Vector3(-0.2, -1.0, 0.0), Vector3(-0.05, -0.95, -0.25)],
		"al": [Vector3(0.7, -0.65, 0.3), Vector3(0.3, -0.1, 0.9)], "ar": [Vector3(-0.7, -0.65, 0.2), Vector3(-0.4, -0.1, 0.9)]}
## The way up of most fighters.
const RISE := [
	{"at": 1.3, "lean": 0.75, "curl": 0.5, "high": 0.0, "back": 0.28,
		"ll": [Vector3(0.2, 0.62, 0.75), Vector3(0.05, -0.6, 0.55)], "lr": [Vector3(-0.45, 0.2, 0.85), Vector3(0.5, -0.35, 0.3)],
		"al": [Vector3(0.45, -0.3, 0.85), Vector3(-0.1, 0.35, 0.9)], "ar": [Vector3(-0.55, -0.7, -0.45), Vector3(-0.25, -0.9, -0.1)]},
	{"at": 1.58, "lean": -0.3, "curl": 0.3, "high": 0.0, "back": 0.12,
		"ll": [Vector3(0.18, -0.05, 1.0), Vector3(0.03, -1.0, 0.0)], "lr": [Vector3(-0.15, -1.0, 0.05), Vector3(0.0, -0.2, -1.0)],
		"al": [Vector3(0.5, -0.5, 0.75), Vector3(-0.2, 0.2, 0.95)], "ar": [Vector3(-0.5, -0.85, 0.2), Vector3(-0.2, -0.8, 0.5)]},
	{"at": 1.82, "lean": -0.42, "curl": 0.25, "high": 0.0, "back": 0.05,
		"ll": [Vector3(0.2, -0.75, 0.65), Vector3(0.03, -1.0, -0.2)], "lr": [Vector3(-0.2, -0.95, 0.15), Vector3(-0.05, -0.8, -0.55)],
		"al": [Vector3(0.85, -0.35, 0.35), Vector3(0.5, 0.0, 0.8)], "ar": [Vector3(-0.85, -0.45, 0.2), Vector3(-0.7, 0.0, 0.7)]},
	STAND,
	]
## A heavy one: his first try fails, he sinks back, then the knee, and he rests on it.
const RISE_HEAVY := [
	{"at": 1.17, "lean": 1.05, "curl": 0.5, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.22, 0.3, 0.95), Vector3(0.08, -0.4, 0.8)], "lr": [Vector3(-0.3, 0.45, 0.85), Vector3(0.1, -0.5, 0.7)],
		"al": [Vector3(0.6, -0.1, 0.8), Vector3(0.1, 0.3, 0.9)], "ar": [Vector3(-0.7, -0.55, -0.35), Vector3(-0.4, -0.7, -0.4)]},
	{"at": 1.3, "lean": 1.35, "curl": 0.3, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.22, 0.4, 0.9), Vector3(0.08, -0.5, 0.75)], "lr": [Vector3(-0.3, 0.5, 0.8), Vector3(0.1, -0.6, 0.6)],
		"al": [Vector3(0.8, 0.0, 0.5), Vector3(0.3, 0.3, 0.8)], "ar": [Vector3(-0.8, -0.35, -0.35), Vector3(-0.6, -0.4, -0.5)]},
	{"at": 1.48, "lean": 0.6, "curl": 0.6, "high": 0.0, "back": 0.28,
		"ll": [Vector3(0.22, 0.6, 0.75), Vector3(0.05, -0.65, 0.5)], "lr": [Vector3(-0.45, 0.2, 0.85), Vector3(0.5, -0.35, 0.3)],
		"al": [Vector3(0.45, -0.3, 0.85), Vector3(-0.1, 0.35, 0.9)], "ar": [Vector3(-0.55, -0.7, -0.45), Vector3(-0.25, -0.9, -0.1)]},
	{"at": 1.66, "lean": -0.45, "curl": 0.5, "high": 0.0, "back": 0.12,
		"ll": [Vector3(0.18, -0.05, 1.0), Vector3(0.03, -1.0, 0.0)], "lr": [Vector3(-0.15, -1.0, 0.05), Vector3(0.0, -0.2, -1.0)],
		"al": [Vector3(0.4, -0.6, 0.75), Vector3(-0.3, 0.0, 0.95)], "ar": [Vector3(-0.45, -0.85, 0.35), Vector3(-0.1, -0.9, 0.35)]},
	{"at": 1.78, "lean": -0.5, "curl": 0.55, "high": 0.0, "back": 0.1,
		"ll": [Vector3(0.18, -0.08, 1.0), Vector3(0.03, -1.0, 0.0)], "lr": [Vector3(-0.15, -1.0, 0.05), Vector3(0.0, -0.2, -1.0)],
		"al": [Vector3(0.4, -0.65, 0.7), Vector3(-0.3, 0.0, 0.95)], "ar": [Vector3(-0.45, -0.85, 0.35), Vector3(-0.1, -0.9, 0.35)]},
	{"at": 1.92, "lean": -0.4, "curl": 0.25, "high": 0.0, "back": 0.04,
		"ll": [Vector3(0.2, -0.8, 0.55), Vector3(0.03, -1.0, -0.2)], "lr": [Vector3(-0.2, -0.95, 0.12), Vector3(-0.05, -0.85, -0.45)],
		"al": [Vector3(0.8, -0.4, 0.35), Vector3(0.4, 0.0, 0.8)], "ar": [Vector3(-0.8, -0.5, 0.2), Vector3(-0.6, 0.0, 0.7)]},
	STAND]
## A shooter: he draws his legs up over him, whips them down and springs to his feet.
const RISE_LIGHT := [
	{"at": 1.3, "lean": 2.0, "curl": 0.5, "high": 0.0, "back": 0.34,
		"ll": [Vector3(0.15, 0.95, -0.25), Vector3(0.05, 0.75, -0.6)], "lr": [Vector3(-0.15, 0.95, -0.15), Vector3(-0.05, 0.7, -0.6)],
		"al": [Vector3(0.75, -0.3, -0.5), Vector3(0.4, -0.4, -0.8)], "ar": [Vector3(-0.75, -0.3, -0.5), Vector3(-0.4, -0.4, -0.8)]},
	{"at": 1.48, "lean": 1.0, "curl": -0.2, "high": 0.42, "back": 0.2,
		"ll": [Vector3(0.16, 0.05, 1.0), Vector3(0.05, -0.75, 0.6)], "lr": [Vector3(-0.16, 0.15, 1.0), Vector3(-0.05, -0.7, 0.6)],
		"al": [Vector3(0.9, 0.2, -0.3), Vector3(0.7, 0.5, 0.1)], "ar": [Vector3(-0.9, 0.2, -0.3), Vector3(-0.7, 0.5, 0.1)]},
	{"at": 1.66, "lean": -0.45, "curl": 0.35, "high": 0.0, "back": 0.1,
		"ll": [Vector3(0.28, -0.35, 0.95), Vector3(0.03, -1.0, -0.4)], "lr": [Vector3(-0.28, -0.5, 0.85), Vector3(-0.05, -1.0, -0.5)],
		"al": [Vector3(0.85, -0.1, 0.4), Vector3(0.5, 0.1, 0.8)], "ar": [Vector3(-0.85, -0.2, -0.3), Vector3(-0.7, 0.2, 0.3)]},
	STAND]
## The quick way up (JUMP at the right moment): knees to the chest, back over the shoulders
## and onto the feet. "own": these limbs are given in the body's own space and turn with it.
const ROLL := [
	{"at": 0.0, "lean": 1.52, "curl": 0.1, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.22, 0.02, 1.0), Vector3(0.1, -0.05, 1.0)], "lr": [Vector3(-0.22, 0.6, 0.8), Vector3(-0.05, -0.45, 0.88)],
		"al": [Vector3(0.95, 0.0, 0.25), Vector3(0.7, 0.15, 0.6)], "ar": [Vector3(-0.95, -0.02, -0.1), Vector3(-0.85, 0.02, -0.4)]},
	{"at": 0.26, "lean": 2.2, "curl": 0.9, "high": 0.0, "back": 0.32, "own": true,
		"ll": [Vector3(0.18, 0.5, 0.85), Vector3(0.0, -0.85, -0.1)], "lr": [Vector3(-0.18, 0.5, 0.85), Vector3(0.0, -0.85, -0.1)],
		"al": [Vector3(0.55, -0.4, 0.7), Vector3(-0.2, 0.0, 0.9)], "ar": [Vector3(-0.55, -0.4, 0.7), Vector3(0.1, 0.1, 0.9)]},
	{"at": 0.52, "lean": 3.5, "curl": 1.0, "high": 0.0, "back": 0.3, "own": true,
		"ll": [Vector3(0.18, 0.55, 0.8), Vector3(0.0, -0.8, -0.2)], "lr": [Vector3(-0.18, 0.55, 0.8), Vector3(0.0, -0.8, -0.2)],
		"al": [Vector3(0.6, 0.3, 0.7), Vector3(0.0, 0.6, 0.6)], "ar": [Vector3(-0.6, 0.3, 0.7), Vector3(0.0, 0.6, 0.6)]},
	{"at": 0.78, "lean": 5.0, "curl": 0.7, "high": 0.0, "back": 0.16, "own": true,
		"ll": [Vector3(0.18, 0.2, 0.95), Vector3(0.0, -0.95, -0.25)], "lr": [Vector3(-0.18, 0.2, 0.95), Vector3(0.0, -0.95, -0.25)],
		"al": [Vector3(0.7, 0.4, 0.6), Vector3(0.1, 0.4, 0.8)], "ar": [Vector3(-0.7, 0.4, 0.6), Vector3(-0.1, 0.4, 0.8)]},
	{"at": 1.0, "lean": 5.86, "curl": 0.25, "high": 0.0, "back": 0.05,
		"ll": [Vector3(0.2, -0.75, 0.65), Vector3(0.03, -1.0, -0.2)], "lr": [Vector3(-0.2, -0.95, 0.15), Vector3(-0.05, -0.8, -0.55)],
		"al": [Vector3(0.85, -0.35, 0.35), Vector3(0.5, 0.0, 0.8)], "ar": [Vector3(-0.85, -0.45, 0.2), Vector3(-0.7, 0.0, 0.7)]},
]
const HEAVY := ["baybars", "gang_gamchan", "selim"]   # the armoured ones
const RISE_T := {"": 1.15, "heavy": 1.6, "light": 0.85}   # seconds each way up takes
## The parts that can touch the ground: bone, and its thickness (1 = the hips' height).
const SOLID := {"Hips": 0.13, "Spine2": 0.16, "Head": 0.08, "LeftLeg": 0.07, "RightLeg": 0.07,
	"LeftFoot": 0.09, "RightFoot": 0.09, "LeftToeBase": 0.03, "RightToeBase": 0.03,
	"LeftForeArm": 0.06, "RightForeArm": 0.06, "LeftHand": 0.05, "RightHand": 0.05}
const LIMBS := {"ll": ["LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase"], "lr": ["RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"],
	"al": ["LeftArm", "LeftForeArm", "LeftHand", ""], "ar": ["RightArm", "RightForeArm", "RightHand", ""]}

var holder: Node3D
var at := -1.0          # the place in his keys, -1 = he is not down
var roll := -1.0        # the quick way up, 0..1; -1 = none
var build := ""          # how he gets up: "", heavy or light
var keys: Array = []
var spin := 0.0         # on the ice he turns this far while he slides on his back
var w := 0.0
var b := {}             # bone name -> index
var X: Transform3D
var XB: Basis

static func add(holder_: Node3D) -> Tumble3D:
	var sks := holder_.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var m := Tumble3D.new()
	m.holder = holder_
	for n in SOLID.keys() + ["LeftUpLeg", "RightUpLeg", "LeftArm", "RightArm", "Spine", "Spine1"]:
		m.b[n] = Char3D.bone(sks[0], n)
		if int(m.b[n]) < 0 and not String(n).ends_with("ToeBase"):
			m.free()
			return null
	var def: Dictionary = holder_.get_meta("def", {})
	if String(def.get("id", "")) in HEAVY:
		m.build = "heavy"
	elif String(def.get("style", "")) == "bow":
		m.build = "light"
	m.keys = FALL + (RISE_HEAVY if m.build == "heavy" else (RISE_LIGHT if m.build == "light" else RISE))
	m.name = "Tumble"
	sks[0].add_child(m)
	sks[0].move_child(m, 0)
	return m

func _pos(sk: Skeleton3D, n: String) -> Vector3:
	return X * sk.get_bone_global_pose(b[n]).origin

## Turn a bone (and all that hangs on it) by a rotation given in the fighter's space.
func _turn(sk: Skeleton3D, n: String, r: Basis) -> void:
	var g := sk.get_bone_global_pose(b[n])
	var s := g.basis.get_scale()
	var o := XB.inverse() * r * XB * g.basis.orthonormalized()
	sk.set_bone_global_pose(b[n], Transform3D(o.scaled_local(s), g.origin))

func _aim(sk: Skeleton3D, n: String, child: String, to: Vector3) -> void:
	var d := (_pos(sk, child) - _pos(sk, n)).normalized()
	_turn(sk, n, Basis(Quaternion(d, to.normalized())))

func _mix(k: String, i: int, a: Dictionary, c: Dictionary, t: float, turn: Basis, body: Basis) -> Vector3:
	var p: Vector3 = a[k][i]
	var q: Vector3 = c[k][i]
	if a.has("own"):
		p = body * p
	if c.has("own"):
		q = body * q
	return turn * p.normalized().slerp(q.normalized(), t)

func _process_modification() -> void:
	var sk := get_skeleton()
	if at < 0.0 or sk == null or not is_instance_valid(holder):
		return
	X = holder.global_transform.affine_inverse() * sk.global_transform
	XB = X.basis.orthonormalized()
	var ks: Array = ROLL if roll >= 0.0 else keys
	var pl := roll if roll >= 0.0 else at
	var i := 0
	while i < ks.size() - 2 and pl > float(ks[i + 1]["at"]):
		i += 1
	var a: Dictionary = ks[i]
	var c: Dictionary = ks[i + 1]
	var t := clampf((pl - float(a["at"])) / (float(c["at"]) - float(a["at"])), 0.0, 1.0)
	if roll < 0.0 and i >= 4:
		t = smoothstep(0.0, 1.0, t)     # the rise goes from pose to pose, the fall does not wait
	w = 1.0 if roll >= 0.0 else smoothstep(0.0, 0.22, at) * (1.0 - smoothstep(1.86, 2.0, at))
	_pose(sk, a, c, t, Basis(Vector3.UP, spin * smoothstep(0.6, 1.0, at) * (1.0 - smoothstep(1.1, 1.65, at)) * (1.0 - smoothstep(0.0, 0.6, roll))))

## The body between two keys, `t` of the way, over what the animation does (by `w`).
func _pose(sk: Skeleton3D, a: Dictionary, c: Dictionary, t: float, turn: Basis) -> void:
	var was := {}
	for n in b:
		if int(b[n]) >= 0:
			was[n] = sk.get_bone_pose_rotation(b[n])
	var hip0 := sk.get_bone_pose_position(b["Hips"])
	var tall := _pos(sk, "Hips").y

	var lean := lerpf(a["lean"], c["lean"], t)
	var curl := lerpf(a["curl"], c["curl"], t)
	var body := Basis(Vector3.RIGHT, -lean)
	_turn(sk, "Hips", turn * body)
	var across := turn * Vector3.RIGHT
	for n in ["Spine", "Spine1", "Spine2"]:
		_turn(sk, n, Basis(across, curl / 3.0))
	for k in LIMBS:
		var l: Array = LIMBS[k]
		var up := _mix(k, 0, a, c, t, turn, body)
		var low := _mix(k, 1, a, c, t, turn, body)
		_aim(sk, l[0], l[1], up)
		if l[3] != "" and int(b[l[3]]) >= 0:
			# the knee looks the way it bends
			var side := -(low - up * low.dot(up))
			var toe := _pos(sk, l[3]) - _pos(sk, l[2])
			toe -= up * toe.dot(up)
			if side.length() > 0.05 and toe.length() > 0.01:
				var ang := toe.normalized().signed_angle_to(side.normalized(), up)
				_turn(sk, l[0], Basis(up, ang * smoothstep(0.1, 0.45, side.length())))
		_aim(sk, l[1], l[2], low)

	# from what the animation does into this, and back
	for n in was:
		sk.set_bone_pose_rotation(b[n], (was[n] as Quaternion).slerp(sk.get_bone_pose_rotation(b[n]), w))
	# the hips: as high as the pose says, and nothing goes into the ground
	var hip := _pos(sk, "Hips")
	hip.y = tall * lerpf(1.0, lerpf(a["high"], c["high"], t), w)
	hip.z -= tall * lerpf(a["back"], c["back"], t) * w
	var g := sk.get_bone_global_pose(b["Hips"])
	var dy := hip.y - _pos(sk, "Hips").y
	var least := -INF
	for n in SOLID:
		if int(b[n]) >= 0:
			least = maxf(least, tall * float(SOLID[n]) - _pos(sk, n).y)
	hip.y += maxf(least, dy) - dy
	g.origin = X.affine_inverse() * hip
	sk.set_bone_global_pose(b["Hips"], g)
	if w <= 0.0:
		sk.set_bone_pose_position(b["Hips"], hip0)
