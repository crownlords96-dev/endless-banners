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

var f: Fighter3D
var world: Node3D
var on_end := Callable()   # (place): his feet are back on the sand
var t := 0.0
var from := Vector3.ZERO
var way := Vector3.ZERO
var far := 0.0
var yaw := 0.0
var y0 := 0.0
var col := Color.WHITE
var _skel: Skeleton3D
var _base := {}            # bone index -> its turn in the held pose

static func start(fighter: Fighter3D, into: Node3D, dir := Vector3.ZERO, dist := FAR, colour := Dash3D.COL) -> Flip3D:
	var c := Flip3D.new()
	c.f = fighter
	c.world = into
	c.col = colour
	c.way = dir.normalized() if dir.length() > 0.2 else Vector3.ZERO
	c.far = dist if c.way != Vector3.ZERO else 0.0
	into.add_child(c)
	c.process_priority = 10
	c._take_over()
	return c

## From his jump clip to a held standing pose at the same height: from here on the
## height, the roll and the tuck are ours.
func _take_over() -> void:
	_skel = f.holder.get_meta("skel", null) as Skeleton3D
	var hip := Char3D.bone(_skel, "Hips") if _skel != null else -1
	var up := _hip_y(hip)
	f.guard = false
	f.state = "cast"
	f.busy = LEN + 0.2
	f.spec = {}
	f.cur = ""
	f.play("idle", 1.0, 0.0)
	if f.anim != null:
		f.anim.advance(0.0)
		f.anim.pause()
	y0 = clampf(f.holder.position.y + (up - _hip_y(hip)) * f.holder.scale.y, 0.0, 3.0)
	from = Vector3(f.holder.position.x, 0, f.holder.position.z)
	if way != Vector3.ZERO:
		f.holder.rotation.y = atan2(way.x, way.z)
	yaw = f.holder.rotation.y
	if _skel != null:
		for nm in TUCK:
			var i := Char3D.bone(_skel, nm)
			if i >= 0:
				_base[i] = [_skel.get_bone_pose_rotation(i), float(TUCK[nm])]
	_step(from + Vector3(0, y0, 0))
	_place(0.0)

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
		ring.scale = Vector3(0.5, 0.3, 0.5)
		world.add_child(ring)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(1.7, 0.3, 1.7) * (1.0 - 0.25 * k), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(ring, "position:y", maxf(0.06, at.y - 1.3 - 0.3 * k), 0.6).set_ease(Tween.EASE_IN)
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
	var rk := smoothstep(ROLL[0], ROLL[1], k)
	var tuck := pow(sin(PI * rk), 0.6) if rk > 0.0 and rk < 1.0 else 0.0
	for i in _base:
		_skel.set_bone_pose_rotation(i, _base[i][0] * Quaternion(Vector3.RIGHT, float(_base[i][1]) * tuck))
	var y := y0 * (1.0 - k * k) + RISE * 4.0 * k * (1.0 - k)
	var pos := from + way * far * k + Vector3(0, maxf(0.0, y), 0)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, TAU * rk)
	var s := f.holder.scale
	var mid := pos + Vector3(0, MID * s.y, 0)
	f.holder.transform = Transform3D(b.scaled_local(s), mid - b * Vector3(0, MID * s.y, 0))

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f.holder):
		queue_free()
		return
	t += dt
	var k := clampf(t / LEN, 0.0, 1.0)
	_place(k)
	if k < 1.0 and f.alive():
		return
	var at := from + way * far
	var s := f.holder.scale
	f.holder.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(s), at)
	for i in _base:
		_skel.set_bone_pose_rotation(i, _base[i][0])
	Bits3D.dirt(world, at, 22, 1.5)
	if f.alive():
		f.state = "free"
		f.busy = 0.0
		f.play("idle", 1.0, 0.14)
		if on_end.is_valid():
			on_end.call(at)
	queue_free()
