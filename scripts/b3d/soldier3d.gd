class_name Soldier3D
extends SkeletonModifier3D
## A soldier of Pelias' phalanx: a real body whose legs walk, run and stand by their clips, while
## this, after the clip, puts his left arm behind his shield and his right hand on his spear.
## The spear goes from upright (march) to level (charge), is thrust, and is raised when it is won.

const BODY := "bc_sparta"

var holder: Node3D
var anim: AnimationPlayer
var shield: Node3D            # both belong to who made him; they are only placed here
var spear: Node3D
var level := 0.0              # 0 upright, 1 level
var thrust := 0.0
var cheer := 0.0
var in_hand := 0.0            # 0 they still fly (Phalanx3D), 1 he holds them
var shield_at := Transform3D.IDENTITY
var spear_at := Transform3D.IDENTITY
var chest := -1
var left: Array = []          # arm, forearm, hand
var right: Array = []
var form := Vector3.ONE       # he grows out of the light and goes as a beam of it
var glow: StandardMaterial3D

static var _first := {}       # what the first one was made of: the rest share it, and cost little

static func make(into: Node3D) -> Soldier3D:
	var h: Node3D
	var skel: Skeleton3D
	if _first.is_empty():
		h = Char3D.build(BODY)
		skel = h.get_meta("skel") if h.has_meta("skel") else null
		if skel == null:
			h.queue_free()
			return null
		for c in skel.get_children():      # what he carries otherwise
			if c is BoneAttachment3D or c is BladeFloor3D:
				skel.remove_child(c)
				c.queue_free()
		var own: AnimationPlayer = h.get_meta("anim")
		_first = {"lib": own.get_animation_library(""), "at": (own.get_parent() as Node3D).transform, "skin": []}
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			_first["skin"].append(mi.get_surface_override_material(0))
	else:
		h = Node3D.new()
		var body := Char3D.scene_from(Char3D.BUILTIN[BODY]["builtin"])
		body.transform = _first["at"]
		h.add_child(body)
		skel = Char3D._skel(body)
		var old := Char3D._player(body)
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
		var ap := AnimationPlayer.new()
		body.add_child(ap)
		ap.add_animation_library("", _first["lib"])
		h.set_meta("anim", ap)
		var all := h.find_children("*", "MeshInstance3D", true, false)
		for i in mini(all.size(), _first["skin"].size()):
			(all[i] as MeshInstance3D).set_surface_override_material(0, _first["skin"][i])
	into.add_child(h)
	var s := Soldier3D.new()
	s.holder = h
	s.anim = h.get_meta("anim")
	s.chest = Char3D.bone(skel, "Spine2")
	for b: String in ["Arm", "ForeArm", "Hand"]:
		s.left.append(Char3D.bone(skel, "Left" + b))
		s.right.append(Char3D.bone(skel, "Right" + b))
	s.glow = StandardMaterial3D.new()
	s.glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = s.glow
	s.there(0.0, 1.0)
	skel.add_child(s)
	return s

## How much of him is there (0..1) and how much light is on him.
func there(k: float, light: float, leaves := false) -> void:
	holder.visible = k > 0.01
	form = Vector3(maxf(0.05, k), 1.0 + 0.25 * (1.0 - k), maxf(0.05, k)) if leaves else Vector3(lerpf(0.7, 1.0, k), maxf(0.05, k), lerpf(0.7, 1.0, k))
	glow.albedo_color = Color(1.0, 0.66, 0.24, light)

func act(clip: String, speed := 1.0, blend := 0.15, from := 0.0) -> void:
	if anim != null and anim.has_animation(clip):
		anim.play(clip, blend, speed)
		if from > 0.0:
			anim.seek(from * anim.get_animation(clip).length)

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or chest < 0 or not is_instance_valid(holder):
		return
	var xf := skel.global_transform
	var on := holder.global_basis.z.normalized()
	var side := on.cross(Vector3.UP).normalized()
	var mid: Vector3 = xf * skel.get_bone_global_pose(chest).origin
	# the left forearm lies behind the shield, the shield before chest and belly
	var l := mid + on * (0.4 + 0.08 * level) - side * 0.2 + Vector3.UP * (-0.12 + 0.06 * level)
	l = l.lerp(mid + on * 0.3 - side * 0.45 - Vector3.UP * 0.25, cheer)
	var march := mid + side * 0.46 + on * 0.24 - Vector3.UP * 0.16
	var ready := mid + side * 0.42 + on * (-0.12 + 0.55 * thrust) + Vector3.UP * (0.16 - 0.06 * thrust)
	var r := march.lerp(ready, level).lerp(mid + side * 0.4 + on * 0.12 + Vector3.UP * 0.62, cheer)
	_reach(skel, xf, left, l, mid - side * 0.9 - Vector3.UP * 0.7)
	_reach(skel, xf, right, r, mid + side * 1.0 - Vector3.UP * (0.8 - 0.5 * level) - on * 0.5)
	l = xf * skel.get_bone_global_pose(left[2]).origin
	r = xf * skel.get_bone_global_pose(right[2]).origin
	var face := (on + Vector3.UP * 0.04 - side * 0.12 * (1.0 - level)).normalized()
	shield_at = Transform3D(Basis.looking_at(face, Vector3.UP) * Basis.from_scale(Vector3.ONE * 0.76), l + on * 0.12 + side * 0.08)
	var tilt := lerpf(deg_to_rad(86.0), deg_to_rad(-3.0), level * (1.0 - cheer))
	spear_at = Transform3D(Basis.looking_at(on * cos(tilt) + Vector3.UP * sin(tilt), Vector3.UP * cos(tilt) - on * sin(tilt)) * Basis.from_scale(Vector3.ONE * 0.78), r)
	if in_hand >= 1.0:
		if is_instance_valid(shield):
			shield.global_transform = shield_at
		if is_instance_valid(spear):
			spear.global_transform = spear_at

## The arm bends so that the hand comes to `to`, its elbow towards `elbow` (both in the world).
func _reach(skel: Skeleton3D, xf: Transform3D, arm: Array, to: Vector3, elbow: Vector3) -> void:
	var inv := xf.affine_inverse()
	var t := inv * to
	var e := inv * elbow
	var a := skel.get_bone_global_pose(arm[0]).origin
	var b := skel.get_bone_global_pose(arm[1]).origin
	var c := skel.get_bone_global_pose(arm[2]).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var d := clampf(a.distance_to(t), absf(la - lb) * 1.05, (la + lb) * 0.985)
	var x := (t - a).normalized()
	var y := e - a
	y = (y - x * y.dot(x)).normalized()
	var co := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	_turn(skel, arm[0], b - a, x * co + y * sqrt(1.0 - co * co))
	b = skel.get_bone_global_pose(arm[1]).origin
	c = skel.get_bone_global_pose(arm[2]).origin
	_turn(skel, arm[1], c - b, a + x * d - b)

func _turn(skel: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.00001 or to.length() < 0.00001:
		return
	var q := Basis(Quaternion(from.normalized(), to.normalized()))
	var g := skel.get_bone_global_pose(bone)
	var up := skel.get_bone_parent(bone)
	var over := skel.get_bone_global_pose(up).basis if up >= 0 else Basis.IDENTITY
	skel.set_bone_pose_rotation(bone, (over.inverse() * (q * g.basis)).orthonormalized().get_rotation_quaternion())
