class_name TrojanPose
extends Tumble3D
## The bodies of the four movements of the Trojan Horse (Yahya, Jan 2 2027), made of limb directions like the
## fall, so they fit every commander whatever his skeleton:
##   down   he falls and lies on his back until he returns or a team-mate saves him; his head lifts to drink, his
##          chest gives under the hands
##   kneel  the one who saves: on both knees, low to give the drink (at 0), high over the chest to press (at 1)
##   roll   a dodge: a roll over the shoulders, ahead
##   push   both hands on the cart, the back bent into it; the legs keep walking
## Hands find their place by `hands` (a point in the world for each), whatever the length of the arms.

const LIE := [
	{"at": 1.0, "lean": 1.52, "curl": 0.1, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.22, 0.02, 1.0), Vector3(0.1, -0.05, 1.0)], "lr": [Vector3(-0.22, 0.6, 0.8), Vector3(-0.05, -0.45, 0.88)],
		"al": [Vector3(0.95, 0.0, 0.25), Vector3(0.7, 0.15, 0.6)], "ar": [Vector3(-0.95, -0.02, -0.1), Vector3(-0.85, 0.02, -0.4)]},
	{"at": 1.4, "lean": 1.56, "curl": 0.02, "high": 0.0, "back": 0.3,
		"ll": [Vector3(0.2, 0.02, 1.0), Vector3(0.12, -0.03, 1.0)], "lr": [Vector3(-0.2, 0.16, 1.0), Vector3(-0.1, -0.16, 1.0)],
		"al": [Vector3(0.5, -0.06, 0.85), Vector3(0.28, 0.02, 1.0)], "ar": [Vector3(-0.5, -0.06, 0.85), Vector3(-0.3, 0.02, 1.0)]},
]
## ...and on one knee, the other foot set down beside him
const KNEEL_ONE := [
	{"at": 0.0, "lean": -0.5, "curl": 0.5, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.5, -0.1, 1.0), Vector3(0.05, -1.0, 0.0)], "lr": [Vector3(-0.3, -0.75, 0.6), Vector3(-0.04, -0.3, -1.0)],
		"al": [Vector3(0.3, -0.7, 0.6), Vector3(-0.1, -0.3, 0.9)], "ar": [Vector3(-0.3, -0.7, 0.6), Vector3(0.1, -0.3, 0.9)]},
	{"at": 1.0, "lean": -0.75, "curl": 0.42, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.45, -0.3, 1.0), Vector3(0.05, -1.0, -0.1)], "lr": [Vector3(-0.26, -1.0, 0.16), Vector3(-0.04, -0.12, -1.0)],
		"al": [Vector3(0.1, -0.9, 0.4), Vector3(-0.15, -0.9, 0.3)], "ar": [Vector3(-0.1, -0.9, 0.4), Vector3(0.15, -0.9, 0.3)]},
]
const KNEEL := [
	{"at": 0.0, "lean": -0.34, "curl": 0.42, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.3, -0.75, 0.6), Vector3(0.04, -0.3, -1.0)], "lr": [Vector3(-0.3, -0.75, 0.6), Vector3(-0.04, -0.3, -1.0)],
		"al": [Vector3(0.3, -0.7, 0.6), Vector3(-0.1, -0.3, 0.9)], "ar": [Vector3(-0.3, -0.7, 0.6), Vector3(0.1, -0.3, 0.9)]},
	{"at": 1.0, "lean": -0.5, "curl": 0.3, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.26, -1.0, 0.16), Vector3(0.04, -0.12, -1.0)], "lr": [Vector3(-0.26, -1.0, 0.16), Vector3(-0.04, -0.12, -1.0)],
		"al": [Vector3(0.1, -0.9, 0.4), Vector3(-0.15, -0.9, 0.3)], "ar": [Vector3(-0.1, -0.9, 0.4), Vector3(0.15, -0.9, 0.3)]},
]
## "own" keys turn with the body; the lean goes all the way round, ahead.
const AHEAD := [
	{"at": 0.0, "lean": -0.15, "curl": 0.2, "high": 0.9, "back": 0.0,
		"ll": [Vector3(0.15, -0.9, 0.35), Vector3(0.0, -1.0, -0.3)], "lr": [Vector3(-0.15, -1.0, 0.0), Vector3(0.0, -0.9, -0.5)],
		"al": [Vector3(0.45, -0.6, 0.6), Vector3(0.0, 0.0, 1.0)], "ar": [Vector3(-0.45, -0.6, 0.6), Vector3(0.0, 0.0, 1.0)]},
	{"at": 0.16, "lean": -1.0, "curl": 0.7, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.15, -0.55, 0.85), Vector3(0.0, -0.9, -0.55)], "lr": [Vector3(-0.15, -0.9, 0.1), Vector3(0.0, -0.6, -0.8)],
		"al": [Vector3(0.4, -0.5, 0.8), Vector3(0.0, -0.8, 0.5)], "ar": [Vector3(-0.4, -0.5, 0.8), Vector3(0.0, -0.8, 0.5)]},
	{"at": 0.36, "lean": -2.3, "curl": 1.3, "high": 0.0, "back": 0.0, "own": true,
		"ll": [Vector3(0.18, 0.45, 0.9), Vector3(0.0, -0.9, 0.05)], "lr": [Vector3(-0.18, 0.3, 0.95), Vector3(0.0, -0.9, -0.1)],
		"al": [Vector3(0.6, 0.1, 0.75), Vector3(-0.1, 0.5, 0.7)], "ar": [Vector3(-0.6, 0.1, 0.75), Vector3(0.1, 0.5, 0.7)]},
	{"at": 0.58, "lean": -3.9, "curl": 1.2, "high": 0.0, "back": 0.0, "own": true,
		"ll": [Vector3(0.18, 0.55, 0.85), Vector3(0.0, -0.85, -0.15)], "lr": [Vector3(-0.18, 0.55, 0.85), Vector3(0.0, -0.85, -0.15)],
		"al": [Vector3(0.55, -0.35, 0.75), Vector3(-0.2, 0.0, 0.9)], "ar": [Vector3(-0.55, -0.35, 0.75), Vector3(0.2, 0.0, 0.9)]},
	{"at": 0.78, "lean": -5.25, "curl": 0.9, "high": 0.0, "back": 0.0, "own": true,
		"ll": [Vector3(0.18, 0.3, 0.95), Vector3(0.0, -0.95, -0.2)], "lr": [Vector3(-0.18, 0.1, 0.95), Vector3(0.0, -0.95, -0.3)],
		"al": [Vector3(0.6, -0.1, 0.8), Vector3(0.0, 0.1, 0.95)], "ar": [Vector3(-0.6, -0.1, 0.8), Vector3(0.0, 0.1, 0.95)]},
	{"at": 0.92, "lean": -6.75, "curl": 0.5, "high": 0.0, "back": 0.0,
		"ll": [Vector3(0.2, -0.6, 0.8), Vector3(0.03, -1.0, -0.3)], "lr": [Vector3(-0.2, -0.95, 0.15), Vector3(-0.05, -0.75, -0.7)],
		"al": [Vector3(0.7, -0.5, 0.4), Vector3(0.3, -0.1, 0.9)], "ar": [Vector3(-0.7, -0.5, 0.4), Vector3(-0.3, -0.1, 0.9)]},
	{"at": 1.0, "lean": -6.4, "curl": 0.1, "high": 0.95, "back": 0.0,
		"ll": [Vector3(0.16, -1.0, 0.25), Vector3(0.0, -1.0, -0.15)], "lr": [Vector3(-0.16, -1.0, -0.05), Vector3(0.0, -1.0, -0.3)],
		"al": [Vector3(0.5, -0.8, 0.25), Vector3(0.2, -0.2, 0.9)], "ar": [Vector3(-0.5, -0.8, 0.25), Vector3(-0.2, -0.2, 0.9)]},
]

var mode := ""
var stoop := 0.0             # how much deeper he bends over the fallen man
var go := 0.0                # the place in the mode's keys
var near := 0.0              # how much of the pose is on him now, 0..1
var want := 0.0
var hands := {}              # "al" / "ar": [point in the world, how much]
var nod := 0.0               # the head lifted to drink
var press := 0.0             # the chest under the hands
var spots := {}              # where his head, mouth, neck and chest are, in the world
var loose: Array[int] = []   # the hands and their fingers
var tall := 1.0              # his hips' height when he stands

static func put(holder_: Node3D) -> TrojanPose:
	var was := Tumble3D.add(holder_)
	if was == null:
		return null
	var m := TrojanPose.new()
	m.holder = holder_
	m.b = was.b
	var sk := was.get_skeleton() if was.get_skeleton() != null else was.get_parent() as Skeleton3D
	for n in ["Neck", "LeftHandMiddle1", "RightHandMiddle1"]:
		m.b[n] = Char3D.bone(sk, n)
	for i in sk.get_bone_count():
		var q := i
		while q >= 0 and q != int(m.b["LeftHand"]) and q != int(m.b["RightHand"]):
			q = sk.get_bone_parent(q)
		if q >= 0:
			m.loose.append(i)
	sk.remove_child(was)
	was.free()
	m.name = "TrojanPose"
	sk.add_child(m)
	sk.move_child(m, 1)          # right after the fall, before the head's look and the feet
	m.tall = (holder_.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_rest(m.b["Hips"]).origin).y
	return m

var one := false              # kneeling: on one knee this time
var bend := 1.0              # pushing: how much of the bend is added to what the legs already do
var slowly := false          # he comes out of it slowly (into a real rise)

func start(what: String, quick := false) -> void:
	one = false
	bend = 1.0
	slowly = false
	mode = what
	go = 0.0
	want = 1.0
	if quick:
		near = 1.0
	hands = {}
	nod = 0.0
	press = 0.0

func stop(quick := false) -> void:
	want = 0.0
	hands = {}
	if quick:
		near = 0.0
		mode = ""

func live(dt: float) -> void:
	near = move_toward(near, want, dt * (3.2 if slowly else 12.0 if mode in ["down", "roll"] else 4.0))
	if near <= 0.0 and want <= 0.0:
		mode = ""

func _process_modification() -> void:
	var sk := get_skeleton()
	if mode == "" or near <= 0.0 or sk == null or not is_instance_valid(holder):
		return
	X = holder.global_transform.affine_inverse() * sk.global_transform
	XB = X.basis.orthonormalized()
	w = smoothstep(0.0, 1.0, near)
	if mode == "push":
		_bend(sk)
	else:
		var ks: Array = KNEEL_ONE if one else KNEEL
		if mode == "roll":
			ks = AHEAD
		elif mode == "down":
			ks = FALL if go < 1.0 else LIE
		var i := 0
		while i < ks.size() - 2 and go > float(ks[i + 1]["at"]):
			i += 1
		var a: Dictionary = ks[i]
		var c: Dictionary = ks[i + 1]
		var t := clampf((go - float(a["at"])) / (float(c["at"]) - float(a["at"])), 0.0, 1.0)
		if mode == "kneel" or go >= 1.0:
			t = smoothstep(0.0, 1.0, t)
		if mode == "down" and (nod > 0.0 or press > 0.0):
			a = a.duplicate()
			c = c.duplicate()
			for q: Dictionary in [a, c]:
				q["curl"] = float(q["curl"]) + nod * 0.5 + press * 0.12
		if mode == "kneel":
			_square(sk, "Hips", "LeftUpLeg", "RightUpLeg")
		_pose(sk, a, c, t, Basis.IDENTITY)
	if mode == "down":                # open hands beside him, not the fists that held his arms
		var k := w * smoothstep(0.6, 1.1, go)
		for i: int in loose:
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(sk.get_bone_rest(i).basis.get_rotation_quaternion(), k))
	if mode in ["kneel", "push"]:
		_square(sk, "Spine1", "LeftArm", "RightArm")
	if mode == "kneel" and stoop > 0.0:
		for n in ["Spine", "Spine1"]:
			_turn(sk, n, Basis(Vector3.RIGHT, stoop * 0.5 * w))
	for k: String in hands:
		_reach(sk, k, hands[k][0], float(hands[k][1]) * w)
	if int(b["Neck"]) >= 0:
		if mode == "down":
			_turn(sk, "Neck", Basis(Vector3.RIGHT, (nod * 0.55 - press * 0.16) * w))
		elif mode == "kneel":
			_turn(sk, "Neck", Basis(Vector3.RIGHT, 0.1 * w))
		elif mode == "push":
			_turn(sk, "Neck", Basis(Vector3.RIGHT, -0.3 * bend * w))
	var H := holder.global_transform
	var head := _pos(sk, "Head")
	var breast := _pos(sk, "Spine2")
	var up := (head - (_pos(sk, "Neck") if int(b["Neck"]) >= 0 else breast)).normalized()
	var face := Vector3.RIGHT.cross(up).normalized()
	spots = {"head": H * head, "mouth": H * (head + up * tall * 0.03 + face * tall * 0.15), "neck": H * head.lerp(breast, 0.25),
		"chest": H * (breast.lerp(head, 0.12) + Vector3(0, tall * 0.14, 0)),
		"al": H * _pos(sk, "LeftHand"), "ar": H * _pos(sk, "RightHand")}

## A fighter's stance stands sideways: here both shoulders (or hips) look at the work.
func _square(sk: Skeleton3D, n: String, l: String, r: String) -> void:
	var v := _pos(sk, l) - _pos(sk, r)
	_turn(sk, n, Basis(Vector3.UP, Vector3(v.x, 0, v.z).signed_angle_to(Vector3.RIGHT, Vector3.UP) * w))

## Into the push: the back bends from the hips, the legs stay with the walk.
func _bend(sk: Skeleton3D) -> void:
	for n in ["Spine", "Spine1", "Spine2"]:
		_turn(sk, n, Basis(Vector3.RIGHT, 0.2 * bend * w))

## Shoulder and elbow turned so that the hand comes to `to`; the elbow hangs down and outward.
func _reach(sk: Skeleton3D, k: String, to: Vector3, much: float) -> void:
	if much <= 0.0:
		return
	var l: Array = LIMBS[k]
	var was := [sk.get_bone_pose_rotation(b[l[0]]), sk.get_bone_pose_rotation(b[l[1]]), sk.get_bone_pose_rotation(b[l[2]])]
	var s := _pos(sk, l[0])
	var e := _pos(sk, l[1])
	var h := _pos(sk, l[2])
	var l1 := s.distance_to(e)
	var l2 := e.distance_to(h)
	var goal := holder.global_transform.affine_inverse() * to
	var v := goal - s
	var d := clampf(v.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.995)
	var n := v.normalized()
	var out := Vector3(0.7 if k == "al" else -0.7, -0.7, 0.0)
	out = (out - n * out.dot(n)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var bow := sqrt(maxf(0.0, l1 * l1 - along * along))
	_aim(sk, l[0], l[1], n * along + out * bow)
	_aim(sk, l[1], l[2], s + n * d - _pos(sk, l[1]))
	# the palm lies on what it touches, the fingers go on ahead
	var f := "LeftHandMiddle1" if k == "al" else "RightHandMiddle1"
	if int(b.get(f, -1)) >= 0:
		_aim(sk, l[2], f, Vector3(-0.25 if k == "al" else 0.25, 0.75, 0.6) if mode == "push" else Vector3(-0.35 if k == "al" else 0.35, -0.15, 0.9))
	for i in 3:
		sk.set_bone_pose_rotation(b[l[i]], (was[i] as Quaternion).slerp(sk.get_bone_pose_rotation(b[l[i]]), clampf(much, 0.0, 1.0)))

## How far this hand is from its place (for the checks). The skeleton itself forgets the pose once it is drawn,
## so the places are read while it holds.
func short(k: String) -> float:
	return (spots[k] as Vector3).distance_to(hands[k][0]) if hands.has(k) and spots.has(k) else 9.0
