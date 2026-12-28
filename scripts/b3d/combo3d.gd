class_name Combo3D
extends Node3D
## "Earth Ripper": a sword combo built after a reference clip Yahya sent (Dec 28). Only the
## motion idea is taken; the fighter, the sword and every shape here are our own.
##   1. a low turn all the way round, the blade dragging over the sand: the ground is
##      ripped up in a crescent in front of him (ground_rip)
##   2. a short crouch, then a leap straight up
##   3. four fast forward rolls in the air, each one a cut with a white ribbon
##   4. a dive onto the foe, sword first
##   5. the landing: two turns, the ground cracking all round (ground_rip, round)
## The body is moved as a whole (turns, rolls, the leap); his own clips play inside it.
## Everything drawn is a solid mesh in the arena: slabs, cracks, shards, the ribbon.

const SAND := Color(0.8, 0.6, 0.36)
const SOIL := Color(0.34, 0.24, 0.15)
const CRACK := Color(0.12, 0.08, 0.05)
const MID := 1.0             # his middle above his feet: rolls turn about it
const TOP := 3.3             # how high the leap carries him
const LEN := 4.4
const HIP := 1.75            # the thigh's turn in a full tuck
const KNEE_K := 1.15         # the knee folds this much of it back
const HIP_SIGN := 1.0
const KNEE_SIGN := -1.0
const LEANS := [0.0, 0.55, -0.55, 0.0]   # each roll's axis: straight, then tipped either way

var f: Fighter3D
var world: Node3D
var on_hit := Callable()     # (stage "rip" / "land", place): the battle deals the blow
var t := 0.0
var from := Vector3.ZERO
var yaw0 := 0.0
var fwd := Vector3.FORWARD
var reach := 2.6             # metres the dive carries him forward
var _done := {}
var _ribbon: Ribbon
var _clip := ""
var _skel: Skeleton3D
var _bone := {}             # name -> bone number
var _wrote := {}            # bone number -> [the clip's own turn, what was written over it]
var _leg := 0.9             # hip height standing: how far a bend lowers him
## The arena's own sand (battle3d sets it): the slabs are cut out of the same ground.
static var sand_mat: StandardMaterial3D

## Starts the combo on a fighter. dist: how far in front of him the foe stands.
static func start(fighter: Fighter3D, into: Node3D, dist := 2.6) -> Combo3D:
	var c := Combo3D.new()
	c.f = fighter
	c.world = into
	c.from = fighter.holder.position
	c.yaw0 = fighter.holder.rotation.y
	c.fwd = fighter.forward()
	c.reach = clampf(dist - 1.6, 0.0, 5.0)
	into.add_child(c)
	fighter.guard = false
	fighter.state = "cast"
	fighter.busy = LEN + 0.2
	fighter.spec = {}
	fighter.cur = ""
	c.process_priority = 10      # after the AnimationPlayer: the bends go on top of his clip
	var sk := fighter.holder.find_children("*", "Skeleton3D", true, false)
	if not sk.is_empty():
		c._skel = sk[0]
		for nm in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "Spine", "Spine1", "Spine2", "Neck"]:
			for i in c._skel.get_bone_count():
				if String(c._skel.get_bone_name(i)).ends_with(nm):
					c._bone[nm] = i
					break
		if c._bone.has("LeftUpLeg"):
			var hip: Vector3 = (fighter.holder.global_transform.affine_inverse() * c._skel.global_transform * c._skel.get_bone_global_rest(c._bone["LeftUpLeg"])).origin
			c._leg = clampf(hip.y, 0.4, 1.4)
	c._ribbon = Ribbon.new()
	c._ribbon.setup(fighter)
	into.add_child(c._ribbon)
	return c

func _once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true

func _play(nm: String, speed: float, again := false) -> void:
	if f.anim == null:
		return
	var s := f.slot(nm)
	if s == "":
		return
	if again or _clip != nm:
		_clip = nm
		f.anim.stop()
		f.anim.play(s, 0.06)
	f.anim.speed_scale = speed

## A turn added to one bone on top of what his clip gives it this frame.
func _bend(nm: String, ang: float) -> void:
	if _skel == null or not _bone.has(nm):
		return
	var i: int = _bone[nm]
	var now := _skel.get_bone_pose_rotation(i)
	# the clip did not write this frame (it ended): build on its last own turn, not on ours
	if _wrote.has(i) and now.is_equal_approx(_wrote[i][1]):
		now = _wrote[i][0]
	var q := now * Quaternion(Vector3.RIGHT, ang)
	_wrote[i] = [now, q]
	_skel.set_bone_pose_rotation(i, q)

## Knees drawn up and the back curled: 0 = as the clip has him, 1 = a tight ball.
## Returns how far his feet come up (so a crouch can lower the body by that much).
func _tuck(k: float, back := 0.3) -> float:
	var h := HIP * k
	for side in ["Left", "Right"]:
		_bend(side + "UpLeg", h * HIP_SIGN)
		_bend(side + "Leg", h * KNEE_K * KNEE_SIGN)
	for nm in ["Spine", "Spine1", "Spine2"]:
		_bend(nm, back * k)
	_bend("Neck", back * k * 0.6)
	return _leg * (1.0 - cos(minf(h, 1.2)))

## The whole body: place, facing, a roll forward (about his middle, the roll's axis
## leaning by `lean`) and a crouch that lowers him.
func _pose(pos: Vector3, yaw: float, roll := 0.0, lean := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT.rotated(Vector3.BACK, lean), roll)
	var mid := pos + Vector3(0, MID, 0)
	f.holder.transform = Transform3D(b, mid - b * Vector3(0, MID, 0))

static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f.holder) or not f.alive():
		_end()
		return
	t += dt
	var land := from + fwd * reach
	if t < 0.6:
		# 1. the low turn: once round, fast at first
		var k := _ease(t / 0.55)
		_play("heavy", 1.5)
		var low := sin(PI * minf(1.0, t / 0.55))
		var d1 := _tuck(0.42 * low, 0.5)
		_pose(from - Vector3(0, d1, 0), yaw0 - TAU * k, -0.2 * low)
		_ribbon.on = t > 0.05 and t < 0.5
		if t > 0.16 and _once("rip"):
			ground_rip(world, from + fwd * 1.5, fwd, 2.3, false)
			if on_hit.is_valid():
				on_hit.call("rip", from + fwd * 1.8)
	elif t < 1.05:
		# 2. gathered low, waiting
		_play("guard", 1.0)
		var d2 := _tuck(0.5 * smoothstep(0.6, 0.8, t), 0.45)
		_pose(from - Vector3(0, d2, 0), yaw0, -0.12)
		_ribbon.on = false
	elif t < 1.35:
		# ...and up
		var k2 := _ease((t - 1.05) / 0.3)
		_play("jump", 1.6)
		_pose(from + Vector3(0, TOP * k2, 0), yaw0, 0.0)
		if _once("leap"):
			Bits3D.dirt(world, from, 18, 1.4)
			_spike(world, from)
	elif t < 2.95:
		# 3. four rolls in the air, a cut in each
		var u := (t - 1.35) / 0.4
		var n := int(u)
		var k3 := u - float(n)
		if _once("roll%d" % n):
			_play("strike" if n % 2 == 0 else "heavy", 2.4, true)
		var drift := fwd * reach * 0.25 * ((t - 1.35) / 1.6)
		# a ball while he turns, opening a little as the cut comes round
		_tuck(0.95 - 0.35 * sin(PI * k3), 0.35)
		_pose(from + drift + Vector3(0, TOP + 0.25 * sin(u * PI), 0), yaw0, -TAU * (k3 * 0.6 + 0.4 * _ease(k3)), LEANS[mini(n, 3)])
		_ribbon.on = k3 > 0.05 and k3 < 0.9
	elif t < 3.3:
		# 4. the dive, sword first
		var k4 := (t - 2.95) / 0.35
		k4 = k4 * k4
		_play("heavy", 1.2)
		var a := from + fwd * reach * 0.25 + Vector3(0, TOP, 0)
		_pose(a.lerp(land, k4), yaw0, -0.95 * (1.0 - k4 * 0.6))
		_ribbon.on = true
	elif t < 3.95:
		# 5. the landing: the ground breaks all round, he turns with the blade out
		var k5 := _ease((t - 3.3) / 0.6)
		_play("strike", 1.3)
		var d5 := _tuck(0.5 * (1.0 - k5), 0.4)
		_pose(land - Vector3(0, d5, 0), yaw0 - TAU * 2.0 * k5, -0.15 * (1.0 - k5))
		_ribbon.on = k5 < 0.85
		if _once("land"):
			ground_rip(world, land + fwd * 0.4, fwd, 2.7, true)
			Bits3D.dirt(world, land, 30, 1.8)
			if on_hit.is_valid():
				on_hit.call("land", land + fwd * 1.2)
	elif t < LEN:
		_play("guard", 1.0)
		_pose(land, yaw0, 0.0)
		_ribbon.on = false
	else:
		_end()

func _end() -> void:
	if f != null and is_instance_valid(f.holder) and f.alive():
		var p := f.holder.position
		f.holder.transform = Transform3D(Basis(Vector3.UP, yaw0), Vector3(p.x, 0.0, p.z))
		f.state = "free"
		f.busy = 0.0
		f.cur = ""
		f.play("idle")
	if is_instance_valid(_ribbon):
		_ribbon.fade_out()
	queue_free()

# ---------------- the ground ----------------

static func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	return m

## A slab of ground: an uneven flat stone, sand on top and dark soil on its sides.
static func _slab(rad: float, thick: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var n := rng.randi_range(5, 7)
	var pts: Array[Vector3] = []
	for i in n:
		var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(n)
		var r := rad * rng.randf_range(0.65, 1.0)
		pts.append(Vector3(cos(a) * r, 0.0, sin(a) * r * rng.randf_range(0.6, 0.9)))
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var p0 := pts[i]
		var p1 := pts[(i + 1) % n]
		top.set_normal(Vector3.UP)
		top.add_vertex(Vector3.ZERO)
		top.add_vertex(p1)
		top.add_vertex(p0)
	var mesh: ArrayMesh = top.commit()
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := Vector3(0, -thick, 0)
	for i in n:
		var p0 := pts[i]
		var p1 := pts[(i + 1) % n]
		var nm := (p1 - p0).cross(Vector3.UP).normalized()
		for v in [p0, p1, p1 * 0.7 + low, p0, p1 * 0.7 + low, p0 * 0.7 + low]:
			side.set_normal(nm)
			side.add_vertex(v)
		# the underside
		side.set_normal(Vector3.DOWN)
		side.add_vertex(low)
		side.add_vertex(p0 * 0.7 + low)
		side.add_vertex(p1 * 0.7 + low)
	side.commit(mesh)
	return mesh

## A crack lying on the sand: a jagged dark strip from a to b, wide in its middle.
static func _crack(a: Vector3, b: Vector3, wide: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var dir := (b - a)
	var sidev := dir.cross(Vector3.UP).normalized()
	var steps := maxi(3, int(dir.length() / 0.35))
	for i in steps + 1:
		var k := float(i) / float(steps)
		var p := a.lerp(b, k) + sidev * rng.randf_range(-0.16, 0.16) * (0.0 if i == 0 or i == steps else 1.0)
		var w := wide * sin(PI * clampf(k, 0.04, 0.96)) * rng.randf_range(0.6, 1.0)
		st.set_normal(Vector3.UP)
		st.add_vertex(p - sidev * w)
		st.set_normal(Vector3.UP)
		st.add_vertex(p + sidev * w)
	return st.commit()

static func _put(into: Node3D, at: Vector3, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	into.add_child(mi)
	mi.global_position = at
	return mi

## The ground torn open. Not round: a crescent in front, opened from one end to the other
## as a blade dragged across it. Round: a ring of broken ground from one blow in its middle.
## Slabs tilt up out of the sand along dark cracks, shards fly, then it all settles and sinks.
static func ground_rip(into: Node3D, at: Vector3, fwd: Vector3, rad := 2.3, round := false, stay := 2.2) -> void:
	if into == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var top := _mat(SAND)
	if sand_mat != null:
		# the floor's own picture, laid by place in the arena: a slab carries the sand it lay in
		top = sand_mat.duplicate()
		top.uv1_triplanar = true
		top.uv1_world_triplanar = true
	var soil := _mat(SOIL)
	var dark := _mat(CRACK)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var base := atan2(fwd.x, fwd.z)          # the angle of "in front"
	var span := TAU if round else PI * 0.95
	var n := 16 if round else 11
	var centre := at - (Vector3.ZERO if round else fwd * rad * 0.55)
	var sweep := 0.0 if round else 0.3      # seconds the blade takes from end to end
	var holder := Node3D.new()
	into.add_child(holder)
	# the cracks: one long one along the arc, short ones running outward
	var prev := Vector3.ZERO
	for i in n + 1:
		var k := float(i) / float(n)
		var a := base - span * 0.5 + span * k
		var p := centre + Vector3(sin(a), 0, cos(a)) * rad * rng.randf_range(0.9, 1.05)
		p.y = 0.03
		if i > 0:
			var seg := _put(holder, Vector3.ZERO, _crack(prev, p, 0.17, rng))
			seg.material_override = dark
			_grow(seg, sweep * k, stay)
		if i % 2 == 0:
			var out := p + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.7, 1.7)
			out += Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			out.y = 0.03
			var br := _put(holder, Vector3.ZERO, _crack(p, out, 0.1, rng))
			br.material_override = dark
			_grow(br, sweep * k + 0.04, stay)
		prev = p
	# the slabs: two rows along the arc, each tipping up away from the middle
	for row in 2:
		for i in n:
			var k2 := (float(i) + 0.5) / float(n)
			var a2 := base - span * 0.5 + span * k2 + rng.randf_range(-0.06, 0.06)
			var r := rad * (0.82 if row == 0 else 1.28) * rng.randf_range(0.93, 1.07)
			var size := (0.5 if row == 0 else 0.36) * rng.randf_range(0.8, 1.25)
			var mesh := _slab(size, size * 0.42, rng)
			mesh.surface_set_material(0, top)
			mesh.surface_set_material(1, soil)
			var out_dir := Vector3(sin(a2), 0, cos(a2))
			var mi := _put(holder, centre + out_dir * r + Vector3(0, -0.02, 0), mesh)
			mi.rotation.y = rng.randf() * TAU
			# it tips about a line across the arc: the inner edge rises
			var axis := out_dir.cross(Vector3.UP).normalized()
			var tilt := rng.randf_range(0.35, 0.8) * (1.0 if row == 0 else 0.6)
			var up := Basis(axis, -tilt) * mi.basis
			var lift := Vector3(0, size * sin(tilt) * 0.75 + 0.03, 0)
			var flat := mi.basis
			var home := mi.position
			var tw := mi.create_tween()
			mi.scale = Vector3.ONE * 0.9
			mi.visible = false
			tw.tween_interval(sweep * k2 + 0.03 * row)
			tw.tween_callback(mi.set_visible.bind(true))
			tw.tween_method(func(v: float):
				if is_instance_valid(mi):
					mi.basis = flat.slerp(up, v)
					mi.position = home + lift * v, 0.0, 1.0, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.tween_interval(stay + rng.randf_range(0.0, 0.3))
			tw.tween_method(func(v: float):
				if is_instance_valid(mi):
					mi.basis = flat.slerp(up, 1.0 - v)
					mi.position = home + lift * (1.0 - v) + Vector3(0, -size * 0.5 * v, 0), 0.0, 1.0, 0.7).set_ease(Tween.EASE_IN)
			tw.tween_callback(mi.queue_free)
	# shards thrown up and outward
	for i in (22 if round else 14):
		var a3 := base - span * 0.5 + span * rng.randf()
		var out3 := Vector3(sin(a3), 0, cos(a3))
		var sz := rng.randf_range(0.08, 0.26)
		var b := BoxMesh.new()
		b.size = Vector3(sz, sz * rng.randf_range(0.35, 0.7), sz * rng.randf_range(0.8, 1.6))
		var start := centre + out3 * rad * rng.randf_range(0.8, 1.1) + Vector3(0, 0.1, 0)
		var far := start + out3 * rng.randf_range(0.6, 2.6)
		var peak := (start + far) * 0.5 + Vector3(0, rng.randf_range(0.9, 2.6), 0)
		var ch := _put(holder, start, b)
		ch.material_override = soil if i % 3 != 0 else top
		ch.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		ch.visible = false
		var tt := rng.randf_range(0.26, 0.4)
		var tw2 := ch.create_tween()
		tw2.tween_interval(sweep * rng.randf())
		tw2.tween_callback(ch.set_visible.bind(true))
		tw2.tween_property(ch, "position", peak, tt).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw2.parallel().tween_property(ch, "rotation", ch.rotation + Vector3(5, 3, 4), tt * 2.0)
		tw2.tween_property(ch, "position", Vector3(far.x, sz * 0.25, far.z), tt).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw2.tween_interval(stay * 0.8)
		tw2.tween_property(ch, "scale", Vector3.ONE * 0.01, 0.3)
		tw2.tween_callback(ch.queue_free)
	Bits3D.dirt(into, centre + fwd * rad * (0.0 if round else 0.9), 22, 1.5)
	var end := holder.create_tween()
	end.tween_interval(stay + 2.0)
	end.tween_callback(holder.queue_free)

## A crack opens along its length, stays, then closes.
static func _grow(mi: MeshInstance3D, wait: float, stay: float) -> void:
	mi.visible = false
	var tw := mi.create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(mi.set_visible.bind(true))
	tw.tween_interval(stay + 0.5)
	tw.tween_property(mi, "transparency", 1.0, 0.6)
	tw.tween_callback(mi.queue_free)

## Where he leaves the ground: a few sharp stone splinters thrown outward.
static func _spike(into: Node3D, at: Vector3) -> void:
	var soil := _mat(SOIL)
	for i in 7:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.09
		c.height = randf_range(0.7, 1.3)
		c.radial_segments = 4
		c.rings = 1
		var a := TAU * float(i) / 7.0 + randf_range(-0.2, 0.2)
		var mi := _put(into, at + Vector3(cos(a), 0, sin(a)) * 0.45, c)
		mi.material_override = soil
		mi.rotation = Vector3(sin(a) * 1.0, 0, -cos(a) * 1.0)
		mi.scale = Vector3(1, 0.05, 1)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE, 0.07)
		tw.tween_interval(0.25)
		tw.tween_property(mi, "scale", Vector3(1, 0.02, 1), 0.3)
		tw.tween_callback(mi.queue_free)


## The white ribbon the blade leaves: a strip of mesh through the places the sword has
## just been (hilt to point), fading toward its tail. It lives in the arena, not on a card.
class Ribbon extends MeshInstance3D:
	const KEEP := 8
	const SUB := 4
	var pivot: Node3D
	var hilt := Vector3.ZERO
	var tip := Vector3.UP
	var on := false
	var pts: Array = []
	var im := ImmediateMesh.new()
	var col := Color(1, 1, 1)
	var keep := KEEP     # how many past places the trail runs through
	var thin := 0.68     # where along the blade the trail's inner edge starts (0 = the hilt)

	func setup(fighter: Fighter3D) -> void:
		mesh = im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not fighter.holder.has_meta("attach_weapon"):
			return
		pivot = fighter.holder.get_meta("attach_weapon")
		var half := float(pivot.get_meta("longest", 1.0)) * 0.5
		var box := AABB()
		var first := true
		for mi in pivot.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			var b: AABB = Char3D._chain(mi, pivot) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var ax := Vector3.RIGHT if box.size.x >= box.size.y and box.size.x >= box.size.z else (Vector3.UP if box.size.y >= box.size.z else Vector3.BACK)
		var hand := pivot.transform.affine_inverse() * Vector3.ZERO
		var to_tip := -ax if hand.dot(ax) > 0.0 else ax
		hilt = to_tip * half * 0.1
		tip = to_tip * half * 1.25

	func fade_out() -> void:
		on = false
		var tw := create_tween()
		tw.tween_interval(0.3)
		tw.tween_callback(queue_free)

	func _process(_dt: float) -> void:
		if pivot == null or not is_instance_valid(pivot):
			return
		if on:
			pts.push_front([pivot.global_transform * hilt, pivot.global_transform * tip])
		elif not pts.is_empty():
			pts.pop_back()
		while pts.size() > keep:
			pts.pop_back()
		im.clear_surfaces()
		if pts.size() < 2:
			return
		global_transform = Transform3D.IDENTITY
		# a smooth curve through the places the blade was (the frames are far apart in a fast turn)
		var fine: Array = []
		for i in pts.size() - 1:
			var p0: Array = pts[maxi(i - 1, 0)]
			var p1: Array = pts[i]
			var p2: Array = pts[i + 1]
			var p3: Array = pts[mini(i + 2, pts.size() - 1)]
			for j in SUB:
				var u := float(j) / float(SUB)
				fine.append([(p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], u), (p1[1] as Vector3).cubic_interpolate(p2[1], p0[1], p3[1], u)])
		fine.append(pts[-1])
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in fine.size():
			var k := float(i) / float(fine.size() - 1)
			var a: Vector3 = fine[i][0]
			var b: Vector3 = fine[i][1]
			# a crescent: widest just behind the blade, a point at its tail
			a = a.lerp(b, thin + (1.0 - thin) * k)
			im.surface_set_color(Color(col.r, col.g, col.b, 0.25 * (1.0 - k)))
			im.surface_add_vertex(a)
			im.surface_set_color(Color(col.r, col.g, col.b, 0.95 * (1.0 - k * k)))
			im.surface_add_vertex(b)
		im.surface_end()
