class_name Flip3D
extends Node3D
## The second jump (Yahya, Dec 28: press Jump again in the air). A ring of light
## opens under his feet like a step, he kicks up off it, turns one tucked
## somersault forward and comes down on his feet. Built from stills of Yahya's
## reference clip: only the idea of the motion, on our own commanders.
## Everything is a solid shape in the arena: the ring, its sparks, the dust.

const LEN := 0.95        # seconds from the second press to the landing
const RISE := 1.9        # metres the second jump adds
const FAR := 3.0         # metres it carries him along his leap
const MID := 1.0         # the height of the point he rolls about
const ROLL := [0.2, 0.86]   # the part of the move the somersault takes
const TUCK := {"LeftUpLeg": 1.75, "RightUpLeg": 1.75, "LeftLeg": -2.0, "RightLeg": -2.0,
	"Spine": 0.3, "Spine1": 0.3, "Spine2": 0.3, "Neck": 0.2}

const SLIDE_T := 0.42     # seconds he slides on in a low crouch after he touches the sand
const SLIDE_FAR := 0.9    # metres of that slide (taken out of the leap, so the end place is the same)
## the low crouch of the slide: one knee forward and up, the other folded under him
const CROUCH := {"LeftUpLeg": 1.3, "LeftLeg": -2.05, "RightUpLeg": 0.5, "RightLeg": -1.95, "Spine": 0.12}
const SETTLE := 0.26     # seconds on the sand while the arms come back to his stance
## The arms through the move, as directions in his own body (x = out to that arm's
## side, y = up, z = forward): [upper arm, forearm] at the kick, in the roll and at
## the landing. The sword arm carries the blade overhead so the roll swings it round
## in a full wheel, then chops down; the shield arm folds the shield onto the chest,
## then pushes it out in front.
const SWORD := [[Vector3(0.3, 0.9, 0.25), Vector3(0.15, 1.0, 0.1)],
	[Vector3(0.25, 0.85, 0.45), Vector3(0.1, 0.95, 0.3)],
	[Vector3(0.3, -0.25, 0.9), Vector3(0.1, -0.55, 0.85)]]
## A shooter's arms as he draws in the air: the bow arm straight at the target below,
## the string hand back by the cheek.
const BOW_ARM := [Vector3(0.22, -0.22, 0.95), Vector3(0.05, -0.28, 0.96)]
const DRAW_ARM := [Vector3(0.75, 0.1, -0.4), Vector3(-0.55, 0.05, 0.8)]
const BOW_ROLL := [0.06, 0.5]
const BOW_AIM := [0.5, 0.62, 0.7, 0.9]   # arms come up, the arrow goes, arms come down
const SHIELD := [[Vector3(0.5, 0.15, 0.6), Vector3(-0.6, 0.5, 0.6)],
	[Vector3(0.22, -0.92, 0.22), Vector3(-0.75, 0.5, 0.42)],
	[Vector3(0.4, -0.1, 0.9), Vector3(-0.35, 0.35, 0.9)]]

var f: Fighter3D
var world: Node3D
var height := 0.0          # how high his feet are now (the camera follows it)
var roll := ROLL           # the part of the move the somersault takes
var kind := "front"        # front / side / back somersault, by where he leaps against his opponent
var face := Vector3.ZERO   # side and back: he keeps looking this way
var _side := 1.0
var _end_yaw := INF
var bow := false           # a shooter: he rolls early, then draws and looses in the air
var aim_at := Vector3.INF  # ...at this place
var on_shot := Callable()  # (): the arrow leaves the string
var _shot := false
var _arms: Array = []      # [[upper, fore, hand, side sign, poses, base upper, base fore], ...]
var _ribbon: Combo3D.Ribbon
var _down := false
var on_land := Callable()  # (place): his feet touch the sand, the chop comes down
var on_end := Callable()   # (place): he stands in his stance again
var t := 0.0
var from := Vector3.ZERO
var way := Vector3.ZERO
var far := 0.0
var yaw := 0.0
var y0 := 0.0
var col := Color.WHITE
var _skel: Skeleton3D
var slide := 0.0           # metres he slides after the landing
var _low := {}             # bone index -> [its turn in the held pose, crouch angle]
var _feet: Array = []      # foot and toe bones: the lowest of them stays on the sand
var _foot_y := 0.0
var _dust := 0.0
var _base := {}            # bone index -> its turn in the held pose

static func start(fighter: Fighter3D, into: Node3D, dir := Vector3.ZERO, dist := FAR, colour := Dash3D.COL, how := "front", look := Vector3.ZERO) -> Flip3D:
	var c := Flip3D.new()
	c.f = fighter
	c.world = into
	c.col = colour
	c.way = dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	c.far = dist if c.way != Vector3.ZERO else 0.0
	# the last part of the way is slid on the sand, not flown
	c.slide = minf(SLIDE_FAR, c.far * 0.3) if c.far > 0.8 else 0.0
	c.far -= c.slide
	c.kind = how if c.way != Vector3.ZERO and look.length() > 0.2 else "front"
	c.face = look
	into.add_child(c)
	c.process_priority = 10
	c._take_over()
	return c

## From his jump clip to a held standing pose at the same height: from here on the
## height, the roll and the tuck are ours.
func _take_over() -> void:
	bow = f.style == "bow"
	if bow:
		roll = BOW_ROLL
	_skel = f.holder.get_meta("skel", null) as Skeleton3D
	var hip := Char3D.bone(_skel, "Hips") if _skel != null else -1
	var up := _hip_y(hip)
	f.guard = false
	f.state = "cast"
	f.busy = LEN + SLIDE_T + SETTLE + 0.2
	f.spec = {}
	f.cur = ""
	f.play("idle", 1.0, 0.0)
	if f.anim != null:
		f.anim.advance(0.0)
		f.anim.pause()
	y0 = clampf(maxf(f.holder.position.y, f.hop_y) + (up - _hip_y(hip)) * f.holder.scale.y, 0.0, 3.0)
	f.hop_y = 0.0
	from = Vector3(f.holder.position.x, 0, f.holder.position.z)
	if kind != "front":
		f.holder.rotation.y = atan2(face.x, face.z)
	elif way != Vector3.ZERO:
		f.holder.rotation.y = atan2(way.x, way.z)
	yaw = f.holder.rotation.y
	# which of his sides the leap goes to (his own +X)
	_side = 1.0 if way.rotated(Vector3.UP, -yaw).x >= 0.0 else -1.0
	if _skel != null:
		for nm in TUCK:
			var i := Char3D.bone(_skel, nm)
			if i >= 0:
				_base[i] = [_skel.get_bone_pose_rotation(i), float(TUCK[nm])]
	if _skel != null:
		for nm in CROUCH:
			var ci := Char3D.bone(_skel, nm)
			if ci >= 0:
				_low[ci] = [_skel.get_bone_pose_rotation(ci), float(CROUCH[nm])]
		for nm in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
			var fi := Char3D.bone(_skel, nm)
			if fi >= 0:
				_feet.append(fi)
		_foot_y = _lowest()
	_find_arms()
	_step(from + Vector3(0, y0, 0))
	gust(world, from + Vector3(0, y0, 0), 0.8)
	if kind != "front":
		_bars()
	_place(0.0)

## Side and back leaps: bars of light drawn along the way he goes, at three heights.
func _bars() -> void:
	if far < 0.3:
		return
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.09, 1.0)
		bar.mesh = bm
		var m := _mat(col.lightened(0.15 + 0.15 * (i % 2)), 0.85)
		bar.material_override = m
		var h := y0 + 0.35 + 0.42 * i
		var off: Vector3 = way.cross(Vector3.UP) * (0.25 if i % 2 == 0 else -0.25)
		var a: Vector3 = from + off + Vector3(0, h, 0)
		bar.position = a
		bar.quaternion = Quaternion(Vector3.BACK, way)
		bar.scale = Vector3(1, 1, 0.05)
		world.add_child(bar)
		var long: float = far * randf_range(0.7, 1.0)
		var tw := bar.create_tween().set_parallel(true)
		tw.tween_property(bar, "scale:z", long, LEN * 0.55).set_delay(0.04 * i).set_ease(Tween.EASE_OUT)
		tw.tween_property(bar, "position", a + way * long * 0.5 + Vector3(0, RISE * 0.5, 0), LEN * 0.55).set_delay(0.04 * i).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, LEN * 0.5).set_delay(LEN * 0.5)
		tw.chain().tween_callback(bar.queue_free)

## The slide after a landing: two dark scrapes in the sand along the slide, and sand thrown on.
func _skid(at: Vector3) -> void:
	for sgn in [-1.0, 1.0]:
		var sc := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 0.02, 1.0)
		sc.mesh = bm
		var m := _mat(Color(0.25, 0.16, 0.08), 0.7)
		sc.material_override = m
		var a: Vector3 = at + way.cross(Vector3.UP) * 0.22 * sgn + Vector3(0, 0.03, 0)
		sc.position = a
		sc.quaternion = Quaternion(Vector3.BACK, way)
		sc.scale = Vector3(1, 1, 0.1)
		world.add_child(sc)
		var tw := sc.create_tween().set_parallel(true)
		tw.tween_property(sc, "scale:z", maxf(0.5, slide * 1.4), SLIDE_T * 0.8).set_ease(Tween.EASE_OUT)
		tw.tween_property(sc, "position", a + way * maxf(0.25, slide * 0.7), SLIDE_T * 0.8).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, 1.2).set_delay(0.8)
		tw.chain().tween_callback(sc.queue_free)
	for i in 3:
		Bits3D.dirt(world, at + way * (0.4 + 0.4 * i), 8, 1.0)

## The height of his lowest foot or toe bone above the holder's floor (holder space).
func _lowest() -> float:
	if _skel == null or _feet.is_empty():
		return 0.0
	var m := f.holder.global_transform.affine_inverse() * _skel.global_transform
	var y := INF
	for i in _feet:
		y = minf(y, (m * _skel.get_bone_global_pose(i)).origin.y)
	return y

func _hip_y(i: int) -> float:
	if i < 0:
		return 0.0
	return (f.holder.global_transform.affine_inverse() * _skel.global_transform * _skel.get_bone_global_pose(i)).origin.y

static func _mat(c: Color, a := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, a)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## The step of light: two rings that widen and sink away under him, and sparks.
func _step(at: Vector3) -> void:
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.5 - 0.2 * k
		tm.outer_radius = 0.66 - 0.24 * k
		tm.rings = 32
		tm.ring_segments = 8
		ring.mesh = tm
		var m := _mat(col.lightened(0.35 * k), 0.95)
		ring.material_override = m
		ring.position = at
		# front: flat under his feet. side: standing, he pushes off it sideways. back: tilted.
		var axis := Vector3.UP
		var sink := Vector3(0, maxf(0.06, at.y - 1.3 - 0.3 * k) - at.y, 0)
		if kind == "side":
			axis = way
			ring.position = at + Vector3(0, 0.9, 0)
			sink = -way * (1.2 + 0.3 * k)
		elif kind == "back":
			axis = (Vector3.UP - way * 0.9).normalized()
			sink = -way * 0.9 + Vector3(0, -minf(at.y - 0.06, 0.8), 0)
		if axis != Vector3.UP:
			ring.quaternion = Quaternion(Vector3.UP, axis)
		ring.scale = Vector3(0.5, 0.3, 0.5)
		world.add_child(ring)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(1.7, 0.3, 1.7) * (1.0 - 0.25 * k), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(ring, "position", ring.position + sink, 0.6).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(ring.queue_free)
	for i in 10:
		var bit := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * randf_range(0.05, 0.1)
		bit.mesh = bm
		var m2 := _mat(col.lightened(0.4), 1.0)
		bit.material_override = m2
		var a := TAU * i / 10.0 + randf() * 0.4
		bit.position = at + Vector3(cos(a), 0, sin(a)) * 0.45
		bit.rotation = Vector3(randf(), randf(), randf()) * TAU
		world.add_child(bit)
		var tw2 := bit.create_tween().set_parallel(true)
		tw2.tween_property(bit, "position", at + Vector3(cos(a) * randf_range(0.9, 1.5), -minf(at.y - 0.05, randf_range(0.5, 1.4)), sin(a) * randf_range(0.9, 1.5)), 0.5).set_ease(Tween.EASE_OUT)
		tw2.tween_property(m2, "albedo_color:a", 0.0, 0.5)
		tw2.chain().tween_callback(bit.queue_free)

func _place(k: float) -> void:
	var rk := smoothstep(roll[0], roll[1], k)
	var tuck := pow(sin(PI * rk), 0.6) if rk > 0.0 and rk < 1.0 else 0.0
	if kind == "side":
		tuck *= 0.45
	for i in _base:
		_skel.set_bone_pose_rotation(i, _base[i][0] * Quaternion(Vector3.RIGHT, float(_base[i][1]) * tuck))
	_pose_arms(k, 1.0)
	var y := y0 * (1.0 - k * k) + RISE * 4.0 * k * (1.0 - k)
	height = maxf(0.0, y)
	var pos := from + way * far * k + Vector3(0, height, 0)
	var face := yaw
	if (bow or kind != "front") and aim_at != Vector3.INF:
		# out of the roll he turns to his target
		var d := aim_at - pos
		face = lerp_angle(yaw, atan2(d.x, d.z), smoothstep(roll[1] - 0.05, BOW_AIM[1], k) if bow else smoothstep(0.45, 0.95, k))
		_end_yaw = face
	var turn := Basis(Vector3.RIGHT, TAU * rk)
	if kind == "back":
		turn = Basis(Vector3.RIGHT, -TAU * rk)
	elif kind == "side":
		turn = Basis(Vector3.BACK, -_side * TAU * rk)   # a wheel to that side, chest to the opponent
	var b := Basis(Vector3.UP, face) * turn
	var s := f.holder.scale
	var mid := pos + Vector3(0, MID * s.y, 0)
	f.holder.transform = Transform3D(b.scaled_local(s), mid - b * Vector3(0, MID * s.y, 0))

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f.holder):
		_drop_ribbon()
		queue_free()
		return
	t += dt
	var k := clampf(t / LEN, 0.0, 1.0)
	if k < 1.0 and f.alive():
		_place(k)
		if _ribbon != null:
			_ribbon.on = k > roll[0] * 0.6
		if bow and not _shot and k >= BOW_AIM[1] + 0.03:
			_shot = true
			if on_shot.is_valid():
				on_shot.call()
		return
	var at := from + way * far
	if not _down:
		_down = true
		var s := f.holder.scale
		height = 0.0
		if _end_yaw != INF:
			yaw = _end_yaw
		f.holder.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(s), at)
		Bits3D.dirt(world, at, 22, 1.5)
		if kind == "back":
			# a way out, not a blow: a smaller crack
			Combo3D.ground_rip(world, at, Vector3(sin(yaw), 0, cos(yaw)), 0.9, true, 1.4)
		else:
			Combo3D.ground_rip(world, at, Vector3(sin(yaw), 0, cos(yaw)), 1.5, true, 1.8)
		if slide > 0.0:
			_skid(at)
		gust(world, at, 0.7, true)
		_drop_ribbon()
		if on_land.is_valid() and f.alive():
			on_land.call(at + way * slide)   # the blow reaches as far as the slide will carry him
	# on the sand he slides on in a low crouch, then rises and his arms ease back to his stance
	var st := SLIDE_T if slide > 0.0 else 0.0
	var since := t - LEN
	if since < st + SETTLE and f.alive() and _skel != null:
		var low := 0.0
		var arms := 1.0
		var pos := at + way * slide
		if since < st:
			var q := since / st
			low = smoothstep(0.0, 0.18, q)
			var go := 1.0 - (1.0 - q) * (1.0 - q)
			pos = at + way * slide * go
			_dust -= dt
			if _dust <= 0.0 and q < 0.85:
				_dust = 0.05
				Bits3D.dirt(world, pos - way * 0.2, 5, 0.8)
		else:
			var sk := (since - st) / SETTLE
			low = (1.0 - smoothstep(0.0, 0.9, sk)) if st > 0.0 else sin(PI * sk) * 0.17
			arms = 1.0 - smoothstep(0.25, 1.0, sk)
		for i in _low:
			_skel.set_bone_pose_rotation(i, _low[i][0] * Quaternion(Vector3.RIGHT, float(_low[i][1]) * low))
		_pose_arms(1.0, arms)
		# folded legs lift his feet: the whole body comes down until the lowest foot is on the sand
		pos.y = -(_lowest() - _foot_y) * f.holder.scale.y
		f.holder.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(f.holder.scale), pos)
		return
	at += way * slide
	if _skel != null:
		for i in _low:
			_skel.set_bone_pose_rotation(i, _low[i][0])
		f.holder.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(f.holder.scale), at)
	if _skel != null:
		for i in _base:
			_skel.set_bone_pose_rotation(i, _base[i][0])
		for arm in _arms:
			_skel.set_bone_pose_rotation(arm[0], arm[5])
			_skel.set_bone_pose_rotation(arm[1], arm[6])
	if f.alive():
		f.state = "free"
		f.busy = 0.0
		f.play("idle", 1.0, 0.14)
		if on_end.is_valid():
			on_end.call(at)
	queue_free()

func _drop_ribbon() -> void:
	if _ribbon != null and is_instance_valid(_ribbon):
		_ribbon.fade_out()
	_ribbon = null

## Which arm holds the blade (the bone his weapon hangs on), and each arm's bones.
func _find_arms() -> void:
	if _skel == null:
		return
	var blade := "Right"
	var pivot: Node3D = (f.holder.get_meta("attach_weapon") as Node3D) if f.holder.has_meta("attach_weapon") else null
	var n: Node = pivot
	while n != null and n != f.holder:
		if n is BoneAttachment3D:
			if "Left" in String(n.bone_name):
				blade = "Left"
			break
		n = n.get_parent()
	if pivot == null:
		if not bow:
			return
		blade = "Left"     # a bow that is part of his body: held in the left hand
	var into_body := (f.holder.global_transform.affine_inverse() * _skel.global_transform)
	for side in ["Right", "Left"]:
		var up := Char3D.bone(_skel, side + "Arm")
		var fore := Char3D.bone(_skel, side + "ForeArm")
		var hand := Char3D.bone(_skel, side + "Hand")
		if up < 0 or fore < 0 or hand < 0:
			continue
		var sx := signf((into_body * _skel.get_bone_global_pose(up)).origin.x)
		var poses: Array = (BOW_ARM if side == blade else DRAW_ARM) if bow else (SWORD if side == blade else SHIELD)
		_arms.append([up, fore, hand, sx if sx != 0.0 else 1.0, poses,
			_skel.get_bone_pose_rotation(up), _skel.get_bone_pose_rotation(fore)])
	f.busy = LEN + (SLIDE_T if slide > 0.0 else 0.0) + SETTLE + 0.2
	if bow:
		return
	_ribbon = Combo3D.Ribbon.new()
	_ribbon.setup(f)
	_ribbon.col = col.lightened(0.3)
	_ribbon.keep = 14
	_ribbon.thin = 0.25
	world.add_child(_ribbon)
	f.busy = LEN + (SLIDE_T if slide > 0.0 else 0.0) + SETTLE + 0.2

## Turn one bone so that it points along `want` (a direction in the skeleton's space),
## mixed with its own held turn by w.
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

func _pose_arms(k: float, w: float) -> void:
	if _arms.is_empty():
		return
	var to_skel := (f.holder.global_transform.affine_inverse() * _skel.global_transform).basis.orthonormalized().inverse()
	if bow:
		var bw := smoothstep(BOW_AIM[0], BOW_AIM[1], k) * (1.0 - smoothstep(BOW_AIM[2], BOW_AIM[3], k)) * w
		for arm in _arms:
			for part in 2:
				var bd: Vector3 = arm[4][part]
				bd.x *= float(arm[3])
				_aim(arm[part], arm[part + 1], to_skel * bd, arm[5 + part], bw)
		return
	# from the kick to the roll, then from the roll to the landing
	var a := smoothstep(ROLL[0] * 0.5, ROLL[0] + 0.12, k)
	var b := smoothstep(ROLL[1] - 0.16, 0.99, k)
	var into := smoothstep(0.0, 0.1, k) * w
	for arm in _arms:
		var poses: Array = arm[4]
		for part in 2:
			var d: Vector3 = poses[0][part].lerp(poses[1][part], a).lerp(poses[2][part], b)
			d.x *= float(arm[3])
			_aim(arm[part], arm[part + 1], to_skel * d, arm[5 + part], into)

# ---------------- wind, leg lines (both jumps) ----------------
const WIND := Color(1.0, 0.97, 0.88)

## A gust of wind as solid ribbons: curled strips that wind up around him, widen and
## thin out (take-off), or lie low and rush outward (landing).
static func gust(into: Node3D, at: Vector3, k := 1.0, flat := false) -> void:
	if into == null:
		return
	var n := 6
	for j in n:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var a0 := TAU * j / n + randf() * 0.5
		var r0 := randf_range(0.35, 0.6)
		var turn := randf_range(2.6, 3.6)
		var tall := randf_range(0.25, 0.4) if flat else randf_range(1.2, 1.9)
		for i in 19:
			var u := i / 18.0
			var a := a0 + turn * u
			var r := r0 + (1.3 if flat else 0.55) * u
			var c := Vector3(cos(a) * r, tall * u, sin(a) * r)
			var w := sin(PI * u) * 0.075
			st.add_vertex(c + Vector3(0, w, 0))
			st.add_vertex(c - Vector3(0, w, 0))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := _mat(WIND, 0.0)
		mi.material_override = m
		mi.position = at + Vector3(0, 0.08, 0)
		mi.scale = Vector3.ONE * 0.55 * k
		into.add_child(mi)
		var life := randf_range(0.42, 0.6)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(1.5, 1.0 if flat else 1.25, 1.5) * k, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, "rotation:y", -randf_range(1.6, 2.4), life).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.6, life * 0.25)
		tw.tween_property(m, "albedo_color:a", 0.0, life * 0.6).set_delay(life * 0.4)
		tw.chain().tween_callback(mi.queue_free)

## Lines of light from his lower legs for the whole jump, up and down. Also sees a
## plain jump come down (no second jump) and cracks the sand a little there.
static func trails(fighter: Fighter3D, into: Node3D, colour: Color) -> void:
	var tr := Trails.new()
	tr.f = fighter
	tr.world = into
	tr.col = colour
	tr.process_priority = 11
	into.add_child(tr)

class Trails extends MeshInstance3D:
	const KEEP := 9
	const WIDE := 0.06
	var f: Fighter3D
	var world: Node3D
	var col := Color.WHITE
	var _skel: Skeleton3D
	var _feet: Array = []
	var _pts: Array = [[], []]
	var _air := false
	var _done := -1.0     # seconds since he left the jump; the lines die out
	var _t := 0.0
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		mesh = _im
		material_override = Flip3D._mat(col.lightened(0.25), 0.8)
		_skel = f.holder.get_meta("skel", null) as Skeleton3D
		if _skel != null:
			for nm in ["LeftFoot", "RightFoot"]:
				var i := Char3D.bone(_skel, nm)
				if i >= 0:
					_feet.append(i)

	func _process(dt: float) -> void:
		if f == null or not is_instance_valid(f.holder) or _skel == null or _feet.is_empty():
			queue_free()
			return
		_t += dt
		var on: bool = f.alive() and f.state in ["jump", "cast"] and _t < 4.0
		if _done < 0.0:
			if f.state == "jump":
				if f.airborne():
					_air = true
				elif _air:
					# a plain jump is back on the sand
					_air = false
					var at := Vector3(f.holder.position.x, 0, f.holder.position.z)
					Combo3D.ground_rip(world, at, f.forward(), 0.9, true, 1.4)
					Flip3D.gust(world, at, 0.5, true)
					Bits3D.dirt(world, at, 12, 1.0)
			if not on:
				_done = 0.0
		else:
			_done += dt
			if _done > 0.25:
				queue_free()
				return
		for k in _feet.size():
			var p: Vector3 = (_skel.global_transform * _skel.get_bone_global_pose(_feet[k])).origin
			var list: Array = _pts[k]
			if _done < 0.0:
				list.push_front(p)
			if list.size() > KEEP or (_done >= 0.0 and not list.is_empty()):
				list.pop_back()
		_im.clear_surfaces()
		for k in _feet.size():
			var list2: Array = _pts[k]
			if list2.size() < 3:
				continue
			# two ribbons at right angles: a line with a body from every side
			for side in [Vector3.RIGHT, Vector3.BACK]:
				_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
				for i in list2.size():
					var w := WIDE * (1.0 - float(i) / (list2.size() - 1))
					_im.surface_add_vertex(to_local(list2[i] + side * w))
					_im.surface_add_vertex(to_local(list2[i] - side * w))
				_im.surface_end()

## A first jump made in code, for a commander with no jump clip of his own: the knees
## fold, he springs up, tucks his legs a little and gives at the knees on the sand.
## It bends his standing pose every frame, after the animation has set it.
static func hop(fighter: Fighter3D) -> void:
	var h := Hop.new()
	h.f = fighter
	h.process_priority = 9
	fighter.holder.add_child(h)

class Hop extends Node:
	const LEN := 0.9       # seconds, crouch to standing again
	const HIGH := 1.15     # metres at the top
	const LEGS := ["LeftUpLeg", "RightUpLeg"]
	const SHINS := ["LeftLeg", "RightLeg"]
	var f: Fighter3D
	var _skel: Skeleton3D
	var _hip := -1

	func _ready() -> void:
		_skel = f.holder.get_meta("skel", null) as Skeleton3D
		if _skel != null:
			_hip = Char3D.bone(_skel, "Hips")

	func _process(_dt: float) -> void:
		if f == null or f.state != "jump" or _skel == null or f.jump_all <= 0.0:
			if f != null:
				f.hop_y = 0.0 if f.state != "cast" else f.hop_y
			queue_free()
			return
		var p := clampf(1.0 - f.busy / f.jump_all, 0.0, 1.0)
		var a0: float = Fighter3D.JUMP_AIR[0]
		var a1: float = Fighter3D.JUMP_AIR[1]
		var bend := 0.0    # how far the knees fold (thigh angle)
		var sink := 0.0    # the same fold while his feet are on the sand: the hips come down
		var y := 0.0
		if p < a0:
			sink = sin(PI * 0.5 * p / a0) * 0.75
			if p > a0 * 0.75:
				sink *= 1.0 - (p - a0 * 0.75) / (a0 * 0.25)
		elif p <= a1:
			var u := (p - a0) / (a1 - a0)
			y = HIGH * 4.0 * u * (1.0 - u)
			bend = sin(PI * u) * 0.8
		else:
			sink = sin(PI * (p - a1) / (1.0 - a1)) * 0.55
		var a := bend + sink
		for nm in LEGS:
			var i := Char3D.bone(_skel, nm)
			if i >= 0:
				_skel.set_bone_pose_rotation(i, _skel.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, a))
		for nm in SHINS:
			var i2 := Char3D.bone(_skel, nm)
			if i2 >= 0:
				_skel.set_bone_pose_rotation(i2, _skel.get_bone_pose_rotation(i2) * Quaternion(Vector3.RIGHT, -2.0 * a))
		var sp := Char3D.bone(_skel, "Spine")
		if sp >= 0:
			_skel.set_bone_pose_rotation(sp, _skel.get_bone_pose_rotation(sp) * Quaternion(Vector3.RIGHT, sink * 0.35 - bend * 0.12))
		if _hip >= 0 and sink > 0.0:
			var hp := _skel.get_bone_pose_position(_hip)
			hp.y *= cos(sink)
			_skel.set_bone_pose_position(_hip, hp)
		f.hop_y = y
		f.holder.position.y = y
