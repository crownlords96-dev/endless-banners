class_name Slam3D
extends Node
## A heavy two-blow move on his own: he leaps high with a back somersault, comes down and
## slams his weapon into the sand ahead (the ground breaks into raised slabs), holds, then
## drags the weapon round and slams it into the sand on his other side.
##
## Works on the fighter's skeleton like Flip3D does: the idle pose is held and the legs,
## spine and arms are turned from here; the lowest foot is kept on the sand.

const CROUCH_T := 0.26    # he dips before the leap
const AIR_T := 0.92       # in the air (he hangs at the top, then drops fast)
const HOLD_T := 0.62      # in the lunge with the weapon in the ground
const TURN_T := 0.46      # the weapon is dragged round to his other side
const HOLD2_T := 0.55
const SETTLE := 0.3
const RISE := 2.5         # metres
const FAR := 2.0          # metres the leap carries him
const REACH := 1.25       # how far ahead of his feet the weapon lands
const MID := 1.0
const ROLL := [0.08, 0.8]
const TUCK := {"LeftUpLeg": 1.2, "RightUpLeg": 1.45, "LeftLeg": -1.7, "RightLeg": -1.9, "Spine": 0.25}
const LUNGE := {"LeftUpLeg": 1.25, "LeftLeg": -1.75, "RightUpLeg": 0.35, "RightLeg": -1.5, "Spine": 0.5}
# the weapon arm, as [upper arm, forearm] directions in his own space (x to his side,
# y up, z ahead): held high behind his head, and driven into the ground ahead
const HIGH := [Vector3(0.25, 0.95, -0.2), Vector3(0.1, 0.8, -0.6)]
const LOW := [Vector3(0.2, -0.45, 0.87), Vector3(0.05, -0.72, 0.69)]
const DRAG := [Vector3(0.75, -0.6, 0.25), Vector3(0.7, -0.7, -0.1)]
const OTHER := [[Vector3(0.5, 0.15, 0.6), Vector3(-0.6, 0.5, 0.6)], [Vector3(0.8, -0.3, -0.3), Vector3(0.6, -0.6, 0.3)],
	[Vector3(0.12, 0.95, -0.15), Vector3(-0.3, 0.8, -0.5)]]   # 2 = up beside the weapon hand: both hands on the hilt

var f: Fighter3D
var world: Node3D
var col := Color.WHITE
var height := 0.0
var on_slam := Callable()   # (place, which 0 / 1): the weapon hits the sand
var on_end := Callable()
var t := 0.0
var from := Vector3.ZERO
var way := Vector3.ZERO
var yaw := 0.0
var _skel: Skeleton3D
var _base := {}      # bone -> its held turn
var _feet: Array = []
var _foot_y := 0.0
var _arms: Array = []   # [upper, fore, hand, side sign, is the weapon arm, base upper, base fore]
var _hit := [false, false]
var _puff := [false, false, false]   # dust: the take-off, the blade pulled out of each hole
var _ribbon: Combo3D.Ribbon
var _hand := -1            # the hand that holds the weapon
var _hand_base := Quaternion.IDENTITY
var _blade := Vector3.ZERO # the middle of the weapon, in that hand's own space

static func start(fighter: Fighter3D, into: Node3D, dir := Vector3.ZERO, colour := Dash3D.COL) -> Slam3D:
	var c := Slam3D.new()
	c.f = fighter
	c.world = into
	c.col = colour
	var d := Vector3(dir.x, 0, dir.z)
	c.way = d.normalized() if d.length() > 0.01 else Vector3(sin(fighter.holder.rotation.y), 0, cos(fighter.holder.rotation.y))
	c.process_priority = 10
	into.add_child(c)
	c._take_over()
	return c

static func total() -> float:
	return CROUCH_T + AIR_T + HOLD_T + TURN_T + HOLD2_T + SETTLE

func _take_over() -> void:
	_skel = f.holder.get_meta("skel", null) as Skeleton3D
	f.guard = false
	f.state = "cast"
	f.busy = total() + 0.1
	f.spec = {}
	f.cur = ""
	f.play("idle", 1.0, 0.0)
	if f.anim != null:
		f.anim.advance(0.0)
		f.anim.pause()
	f.hop_y = 0.0
	from = Vector3(f.holder.position.x, 0, f.holder.position.z)
	yaw = atan2(way.x, way.z)
	f.holder.rotation.y = yaw
	if _skel == null:
		return
	for nm in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "Spine"]:
		var i := Char3D.bone(_skel, nm)
		if i >= 0:
			_base[nm] = [i, _skel.get_bone_pose_rotation(i)]
	for nm in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		var fi := Char3D.bone(_skel, nm)
		if fi >= 0:
			_feet.append(fi)
	_foot_y = _lowest()
	var blade := "Right"
	var n: Node = (f.holder.get_meta("attach_weapon") as Node3D) if f.holder.has_meta("attach_weapon") else null
	while n != null and n != f.holder:
		if n is BoneAttachment3D:
			if "Left" in String(n.bone_name):
				blade = "Left"
			break
		n = n.get_parent()
	var into_body := (f.holder.global_transform.affine_inverse() * _skel.global_transform)
	for side in ["Right", "Left"]:
		var up := Char3D.bone(_skel, side + "Arm")
		var fore := Char3D.bone(_skel, side + "ForeArm")
		var hand := Char3D.bone(_skel, side + "Hand")
		if up < 0 or fore < 0 or hand < 0:
			continue
		var sx := signf((into_body * _skel.get_bone_global_pose(up)).origin.x)
		_arms.append([up, fore, hand, sx if sx != 0.0 else 1.0, side == blade,
			_skel.get_bone_pose_rotation(up), _skel.get_bone_pose_rotation(fore)])
	# where the middle of the weapon is, seen from the hand that holds it
	var pivot: Node3D = (f.holder.get_meta("attach_weapon") as Node3D) if f.holder.has_meta("attach_weapon") else null
	for arm in _arms:
		if arm[4] and pivot != null:
			_hand = arm[2]
			_hand_base = _skel.get_bone_pose_rotation(_hand)
			var hand_w := _skel.global_transform * _skel.get_bone_global_pose(_hand)
			for mi in pivot.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh != null:
					_blade = hand_w.affine_inverse() * (m.global_transform * m.get_aabb().get_center())
					break
	_ribbon = Combo3D.Ribbon.new()
	_ribbon.setup(f)
	_ribbon.col = col.lightened(0.3)
	_ribbon.keep = 14
	_ribbon.thin = 0.25
	world.add_child(_ribbon)
	Flip3D.gust(world, from, 0.8)

func _lowest() -> float:
	var low := INF
	for i in _feet:
		low = minf(low, _skel.get_bone_global_pose(i).origin.y)
	return low if low != INF else 0.0

func _legs(pose: Dictionary, w: float) -> void:
	for nm in _base:
		var a: float = float(pose.get(nm, 0.0)) * w
		_skel.set_bone_pose_rotation(_base[nm][0], _base[nm][1] * Quaternion(Vector3.RIGHT, a))

func _aim(i: int, child: int, want: Vector3, base: Quaternion, w: float) -> void:
	_skel.set_bone_pose_rotation(i, base)
	var g := _skel.get_bone_global_pose(i)
	var now := (_skel.get_bone_global_pose(child).origin - g.origin).normalized()
	if now.length() < 0.5 or want.length() < 0.5:
		return
	var turned := Basis(Quaternion(now, want.normalized())) * g.basis.orthonormalized()
	var par := _skel.get_bone_parent(i)
	var pb := _skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	var q := (pb.inverse() * turned).get_rotation_quaternion()
	_skel.set_bone_pose_rotation(i, base.slerp(q, clampf(w, 0.0, 1.0)))

## The weapon arm goes to `pose` ([upper, fore] directions), the other arm to OTHER[other].
func _arms_to(pose: Array, other: int, w: float) -> void:
	var to_skel := (f.holder.global_transform.affine_inverse() * _skel.global_transform).basis.orthonormalized().inverse()
	for arm in _arms:
		var p: Array = pose if arm[4] else OTHER[other]
		for part in 2:
			var d: Vector3 = p[part]
			d.x *= float(arm[3])
			_aim(arm[part], arm[part + 1], to_skel * d, arm[5 + part], w)

## The blow lands: the weapon arm reaches straight for `at` (a place on the sand) and the
## hand turns so the blade runs on along that line into the ground. w = how much.
func _drive(at: Vector3, w: float) -> void:
	if _hand < 0 or w <= 0.0:
		return
	var goal := _skel.global_transform.affine_inverse() * at
	for arm in _arms:
		if not arm[4]:
			continue
		var sh := _skel.get_bone_global_pose(arm[0]).origin
		_aim(arm[0], arm[1], goal - sh, _skel.get_bone_pose_rotation(arm[0]), w)
		var el := _skel.get_bone_global_pose(arm[1]).origin
		_aim(arm[1], arm[2], goal - el, _skel.get_bone_pose_rotation(arm[1]), w)
	var hg := _skel.get_bone_global_pose(_hand)
	var now := (hg.basis.orthonormalized() * _blade).normalized()
	var want := (goal - hg.origin).normalized()
	if now.length() < 0.5 or want.length() < 0.5:
		return
	var turned := Basis(Quaternion(now, want)) * hg.basis.orthonormalized()
	var pb := _skel.get_bone_global_pose(_skel.get_bone_parent(_hand)).basis.orthonormalized()
	var q := (pb.inverse() * turned).get_rotation_quaternion()
	_skel.set_bone_pose_rotation(_hand, _skel.get_bone_pose_rotation(_hand).slerp(q, clampf(w, 0.0, 1.0)))

func _hand_free() -> void:
	if _hand >= 0:
		_skel.set_bone_pose_rotation(_hand, _hand_base)

static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k)]

func _stand(pos: Vector3, face: float) -> void:
	# bent legs lift his feet: the body comes down until the lowest foot is on the sand
	pos.y = -(_lowest() - _foot_y) * f.holder.scale.y
	f.holder.transform = Transform3D(Basis(Vector3.UP, face).scaled_local(f.holder.scale), pos)

func _slam(i: int, at: Vector3, dir: Vector3) -> void:
	if _hit[i]:
		return
	_hit[i] = true
	Slam3D.slabs(world, at, dir, 1.0 if i == 0 else 0.85)
	Bits3D.dirt(world, at, 18, 1.5)
	Flip3D.gust(world, at, 1.2, true)
	if on_slam.is_valid():
		on_slam.call(at, i)

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f.holder) or _skel == null:
		_drop()
		queue_free()
		return
	t += dt
	var s := f.holder.scale
	var land := from + way * FAR
	var t1 := CROUCH_T
	var t2 := t1 + AIR_T
	var t3 := t2 + HOLD_T
	var t4 := t3 + TURN_T
	var t5 := t4 + HOLD2_T
	if t < t1:
		var k := t / t1
		_legs(LUNGE, 0.0)
		_legs({"LeftUpLeg": 0.7, "LeftLeg": -1.3, "RightUpLeg": 0.7, "RightLeg": -1.3, "Spine": 0.3}, sin(k * PI * 0.5))
		_hand_free()
		_arms_to(_mix(LOW, HIGH, k), 2 if k > 0.5 else 0, k)
		_stand(from, yaw)
		return
	if t < t2:
		var k := (t - t1) / AIR_T
		if not _puff[0]:
			_puff[0] = true
			Bits3D.dirt(world, from, 14, 1.2)
			Flip3D.gust(world, from, 1.0, true)
		var rk := smoothstep(ROLL[0], ROLL[1], k)
		var tuck := pow(sin(PI * rk), 0.6) if rk > 0.0 and rk < 1.0 else 0.0
		_legs(TUCK, tuck)
		# the weapon stays high behind him and starts down just before he lands
		_hand_free()
		_arms_to(_mix(HIGH, LOW, smoothstep(0.84, 1.0, k)), 2 if k < 0.9 else 0, 1.0)
		# up fast, a held breath at the top, then down hard
		if k < 0.42:
			height = RISE * pow(sin(k / 0.42 * PI * 0.5), 0.8)
		elif k < 0.64:
			height = RISE
		else:
			height = RISE * (1.0 - pow((k - 0.64) / 0.36, 2.3))
		var pos := from + way * FAR * k + Vector3(0, height, 0)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -TAU * rk)
		var mid := pos + Vector3(0, MID * s.y, 0)
		f.holder.transform = Transform3D(b.scaled_local(s), mid - b * Vector3(0, MID * s.y, 0))
		return
	height = 0.0
	if t < t3:
		var k := clampf((t - t2) / 0.1, 0.0, 1.0)
		_legs(LUNGE, k)
		_hand_free()
		_arms_to(LOW, 0, 1.0)
		_stand(land, yaw)
		_drive(land + way * REACH, 1.0)
		_slam(0, land + way * REACH, way)
		return
	if t < t4:
		# he rises a little, drags the weapon out to his side and round behind him as he
		# turns about, lifts it and brings it down on the other side
		var k := (t - t3) / TURN_T
		if k > 0.12 and not _puff[1]:
			_puff[1] = true      # the blade comes out of the ground
			Bits3D.dirt(world, land + way * REACH, 10, 1.0)
		var turn := smoothstep(0.05, 0.75, k) * PI
		_legs(LUNGE, 1.0 - 0.55 * sin(k * PI))
		var pose := _mix(LOW, DRAG, smoothstep(0.0, 0.35, k))
		pose = _mix(pose, HIGH, smoothstep(0.35, 0.7, k))
		pose = _mix(pose, LOW, smoothstep(0.78, 1.0, k))
		_hand_free()
		_arms_to(pose, 1, 1.0)
		_stand(land, yaw + turn)
		# out of the first hole, and into the second as the turn ends
		_drive(land + way * REACH, 1.0 - smoothstep(0.0, 0.25, k))
		_drive(land - way * REACH, smoothstep(0.8, 1.0, k))
		return
	if t < t5:
		_legs(LUNGE, 1.0)
		_hand_free()
		_arms_to(LOW, 1, 1.0)
		_stand(land, yaw + PI)
		_drive(land - way * REACH, 1.0)
		_slam(1, land - way * REACH, -way)
		return
	if t < t5 + SETTLE:
		var k := (t - t5) / SETTLE
		_legs(LUNGE, 1.0 - k)
		_hand_free()
		_arms_to(LOW, 1, 1.0 - k)
		_stand(land, yaw + PI)
		_drive(land - way * REACH, 1.0 - smoothstep(0.0, 0.6, k))
		if k > 0.3:
			_drop()
			if not _puff[2]:
				_puff[2] = true
				Bits3D.dirt(world, land - way * REACH, 10, 1.0)
		return
	for nm in _base:
		_skel.set_bone_pose_rotation(_base[nm][0], _base[nm][1])
	for arm in _arms:
		_skel.set_bone_pose_rotation(arm[0], arm[5])
		_skel.set_bone_pose_rotation(arm[1], arm[6])
	_hand_free()
	f.holder.transform = Transform3D(Basis(Vector3.UP, yaw + PI).scaled_local(s), land)
	_drop()
	if f.alive():
		f.state = "free"
		f.busy = 0.0
		f.play("idle", 1.0, 0.14)
		if on_end.is_valid():
			on_end.call(land)
	queue_free()

func _drop() -> void:
	if _ribbon != null and is_instance_valid(_ribbon):
		_ribbon.fade_out()
	_ribbon = null

# ---------------- the ground breaks ----------------

## The sand breaks where a heavy weapon lands: thick slabs of the ground tip up around
## the place (their far edges lifted), a dark hollow shows under them, and chunks fly.
## All solid shapes in the ground's own colours. `dir` = the way the blow came.
static func slabs(into: Node3D, at: Vector3, dir: Vector3, big := 1.0, stay := 2.6) -> void:
	if into == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var top := _mat(Combo3D.SAND.darkened(0.16))
	var top2 := _mat(Combo3D.SAND.darkened(0.26))
	var soil := _mat(Combo3D.SOIL)
	var fwd := Vector3(dir.x, 0, dir.z).normalized() if Vector3(dir.x, 0, dir.z).length() > 0.01 else Vector3.BACK
	var root := Node3D.new()
	into.add_child(root)
	root.position = Vector3(at.x, 0, at.z)
	# the hollow
	var pit := CylinderMesh.new()
	pit.top_radius = 0.75 * big
	pit.bottom_radius = 0.75 * big
	pit.height = 0.02
	pit.radial_segments = 9
	var pm := MeshInstance3D.new()
	pm.mesh = pit
	pm.material_override = _mat(Combo3D.CRACK)
	pm.position.y = 0.012
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pm)
	pm.scale = Vector3(0.1, 1, 0.1)
	var ptw := pm.create_tween()
	ptw.tween_property(pm, "scale", Vector3.ONE, 0.08)
	var n := 9
	for i in n:
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(sin(a), 0, cos(a))
		# longer slabs along the way of the blow
		var along := absf(out.dot(fwd))
		var len := rng.randf_range(0.7, 1.05) * big * (0.8 + 0.35 * along)
		var wide := rng.randf_range(0.5, 0.8) * big
		var thick := rng.randf_range(0.13, 0.2)
		var hinge := Node3D.new()      # sits on the slab's near edge; the slab tips about it
		root.add_child(hinge)
		hinge.position = out * rng.randf_range(0.3, 0.5) * big + Vector3(0, -thick * 0.5, 0)
		hinge.rotation.y = atan2(out.x, out.z) + rng.randf_range(-0.25, 0.25)
		var box := BoxMesh.new()
		box.size = Vector3(wide, thick, len)
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = top if i % 2 == 0 else top2
		mi.position = Vector3(0, 0, len * 0.5)
		hinge.add_child(mi)
		# its broken underside
		var under := BoxMesh.new()
		under.size = Vector3(wide * 0.92, thick * 0.5, len * 0.94)
		var um := MeshInstance3D.new()
		um.mesh = under
		um.material_override = soil
		um.position = Vector3(0, -thick * 0.55, len * 0.5)
		hinge.add_child(um)
		var tip := -rng.randf_range(0.35, 0.75)      # the far edge lifts
		var tw := hinge.create_tween()
		tw.tween_interval(0.012 * i)
		tw.tween_property(hinge, "rotation:x", tip * 1.25, 0.09).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(hinge, "position:y", thick * 0.2, 0.09)
		tw.tween_property(hinge, "rotation:x", tip, 0.14).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(stay + rng.randf_range(0.0, 0.3))
		tw.tween_property(hinge, "rotation:x", 0.0, 0.5).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(hinge, "position:y", -thick * 1.6, 0.6).set_ease(Tween.EASE_IN)
	# chunks thrown out, most of them the way the blow went
	for i in 16:
		var sz := rng.randf_range(0.1, 0.3) * big
		var b := BoxMesh.new()
		b.size = Vector3(sz, sz * rng.randf_range(0.5, 0.9), sz * rng.randf_range(0.7, 1.3))
		var a2 := rng.randf() * TAU
		var o2 := (Vector3(sin(a2), 0, cos(a2)) + fwd * 0.7).normalized()
		var ch := MeshInstance3D.new()
		ch.mesh = b
		ch.material_override = soil if i % 3 == 0 else (top if i % 2 == 0 else top2)
		root.add_child(ch)
		var p0 := o2 * rng.randf_range(0.2, 0.6) * big + Vector3(0, 0.1, 0)
		var p2 := p0 + o2 * rng.randf_range(0.8, 2.4) * big
		var p1 := (p0 + p2) * 0.5 + Vector3(0, rng.randf_range(0.7, 1.9), 0)
		ch.position = p0
		ch.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var tt := rng.randf_range(0.2, 0.34)
		var tw2 := ch.create_tween()
		tw2.tween_property(ch, "position", p1, tt).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw2.parallel().tween_property(ch, "rotation", ch.rotation + Vector3(4, 3, 2), tt * 2.0)
		tw2.tween_property(ch, "position", Vector3(p2.x, sz * 0.3, p2.z), tt).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw2.tween_interval(stay * 0.8)
		tw2.tween_property(ch, "scale", Vector3.ONE * 0.01, 0.3)
	var end := root.create_tween()
	end.tween_interval(stay + 1.2)
	end.tween_callback(root.queue_free)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
