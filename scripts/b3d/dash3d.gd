class_name Dash3D
extends Node3D
## "Vanish": a dash straight ahead, built after a reference clip Yahya sent (Dec 28). Only
## the idea is taken: for a blink the fighter turns into a body of light and is suddenly
## several metres further on. What is drawn, all of it solid shapes in the arena:
##   - his own body, lit from inside and half see-through while he moves
##   - afterimages: copies of his body in the pose he had there, left behind and fading
##   - streaks of light along the way, at the heights of his body
##   - dust where he pushes off and where he stops, and a scuff along the sand

const LEN := 0.26            # seconds on the way
const TAIL := 0.22           # ...and settling after it
const GHOSTS := 4
const COL := Color(1.0, 0.7, 0.2)   # gold (Yahya, Dec 28)
# the pose he holds on the way: the legs bent and still, the back bowed a little
const POSE := {"LeftUpLeg": 0.95, "LeftLeg": -1.15, "RightUpLeg": 0.4, "RightLeg": -0.95, "Spine": 0.16, "Spine1": 0.16, "Spine2": 0.14, "Neck": -0.2}
const DROP := 0.16           # the bent legs bring him this much nearer the sand

const TALENT := "s_vanish"   # learnt in the talent tree (Skill branch)
const FAR := 5.0             # metres
const WAITS := [10.0, 7.0, 4.0]   # seconds between two dashes at talent level 1, 2, 3
## Each commander's own light (Yahya: gold for Saladin). Others take OTHER.
const COLS := {"saladin": Color(1.0, 0.7, 0.2), "attila": Color(1.0, 0.3, 0.18),
	"yi_seong_gye": Color(0.25, 0.95, 0.6), "antarah": Color(0.75, 0.45, 1.0),
	"baybars": Color(0.95, 0.6, 0.1), "robert_bruce": Color(0.9, 0.2, 0.12),
	"thutmose_iii": Color(0.1, 0.75, 0.75), "eulji_mundeok": Color(0.25, 0.5, 1.0), "antarah_ibn_shaddad": Color(0.95, 0.2, 0.15),
	"cleopatra": Color(0.15, 0.8, 0.8),
	"kusunoki": Color(0.1, 0.72, 0.5)}
const OTHER := Color(0.3, 0.85, 1.0)

static func wait(lvl: int) -> float:
	return float(WAITS[clampi(lvl, 1, WAITS.size()) - 1])

static func colour_of(id: String) -> Color:
	return COLS.get(id.trim_prefix("foe_"), OTHER)

var f: Fighter3D
var world: Node3D
var on_end := Callable()     # (place): he has arrived
var t := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var yaw := 0.0
var col := COL
var _meshes: Array = []
var _was: Array = []
var _left := 0
var _lit: StandardMaterial3D

## Sends a fighter `dist` metres the way he faces (or along `dir`).
static func start(fighter: Fighter3D, into: Node3D, dist := 5.0, dir := Vector3.ZERO, colour := COL) -> Dash3D:
	var d := Dash3D.new()
	d.f = fighter
	d.world = into
	d.col = colour
	var way := dir if dir.length() > 0.01 else fighter.forward()
	way.y = 0.0
	way = way.normalized()
	d.from = fighter.holder.position
	d.to = d.from + way * dist
	d.yaw = fighter.holder.rotation.y
	d.process_priority = 10
	into.add_child(d)
	fighter.guard = false
	fighter.state = "cast"
	fighter.busy = LEN + TAIL + 0.1
	fighter.spec = {}
	fighter.cur = ""
	d._hold_pose()
	d._light_up()
	d._streaks(way, dist)
	Bits3D.dirt(into, d.from, 16, 1.5)
	if Kiku3D.of(fighter):      # he leaves a man of straw behind
		Kiku3D.double(into, d.from, d.yaw, 0.38)
	return d

static func _glow(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# a deep colour with a pale edge: full light would burn out to a white shape
	m.albedo_color = Color(c.r * 0.9, c.g * 0.8, c.b * 0.7, alpha)
	m.emission_enabled = true
	m.emission = Color(c.r * 0.8, c.g * 0.7, c.b * 0.6)
	m.emission_energy_multiplier = 0.5
	m.rim_enabled = true
	m.rim = 1.0
	m.rim_tint = 0.2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## He does not run: his clip is stopped and the legs are folded, the back bowed. The
## clip that plays when he arrives sets every bone again.
func _hold_pose() -> void:
	f.play("idle", 1.0, 0.0)
	if f.anim != null:
		f.anim.advance(0.0)
		f.anim.pause()
	var skel := f.holder.get_meta("skel", null) as Skeleton3D
	if skel == null:
		return
	for nm in POSE:
		var i := Char3D.bone(skel, nm)
		if i >= 0:
			skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, float(POSE[nm])))

## His own body (and what he carries) turns to light for the dash.
func _light_up() -> void:
	_lit = _glow(col, 0.62)
	for mi in f.holder.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		_meshes.append(mi)
		_was.append(mi.material_override)
		mi.material_override = _lit

func _restore() -> void:
	for i in _meshes.size():
		if is_instance_valid(_meshes[i]):
			_meshes[i].material_override = _was[i]
	_meshes.clear()

## A copy of his body as it is this instant, left standing where he was; it fades.
func _afterimage(k: float) -> void:
	var m := _glow(col, 0.5 * (0.45 + 0.55 * k))
	var holder := Node3D.new()
	world.add_child(holder)
	for mi in _meshes:
		if not is_instance_valid(mi):
			continue
		var copy := MeshInstance3D.new()
		if mi.skin != null and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
			var baked := ArrayMesh.new()
			mi.bake_mesh_from_current_skeleton_pose(baked)
			copy.mesh = baked
			copy.global_transform = (mi.get_node(mi.skeleton) as Skeleton3D).global_transform
		else:
			copy.mesh = mi.mesh
			copy.global_transform = mi.global_transform
		copy.material_override = m
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(copy)
		copy.global_transform = copy.global_transform   # keep the place now that it has a parent
	var tw := holder.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.34)
	tw.parallel().tween_property(m, "emission_energy_multiplier", 0.0, 0.34)
	tw.tween_callback(holder.queue_free)

## Thin bars of light along the way, long ones at chest and waist, short ones low.
func _streaks(way: Vector3, dist: float) -> void:
	var side := way.cross(Vector3.UP).normalized()
	for i in 9:
		var b := BoxMesh.new()
		var long := dist * randf_range(0.35, 0.8)
		var thick := randf_range(0.03, 0.08)
		b.size = Vector3(thick, thick, long)
		var mi := MeshInstance3D.new()
		mi.mesh = b
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col.lerp(Color.WHITE, 0.25), 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		var at := from + way * (long * 0.5 + randf_range(0.0, dist - long)) + side * randf_range(-0.42, 0.42) + Vector3(0, randf_range(0.25, 1.75), 0)
		mi.look_at_from_position(at, at + way, Vector3.UP)
		mi.scale = Vector3(1, 1, 0.05)
		var tw := mi.create_tween()
		tw.tween_interval(LEN * 0.25 * randf())
		tw.tween_property(mi, "scale", Vector3.ONE, LEN * 0.5).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.2)
		tw.parallel().tween_property(mi, "scale", Vector3(0.2, 0.2, 1.0), 0.2)
		tw.tween_callback(mi.queue_free)
	# the scuff he leaves on the sand
	var sc := BoxMesh.new()
	sc.size = Vector3(0.5, 0.01, dist)
	var smi := MeshInstance3D.new()
	smi.mesh = sc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.3, 0.2, 0.12, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smi.material_override = sm
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(smi)
	var mid := from + way * dist * 0.5 + Vector3(0, 0.03, 0)
	smi.look_at_from_position(mid, mid + way, Vector3.UP)
	var tw2 := smi.create_tween()
	tw2.tween_interval(0.5)
	tw2.tween_property(sm, "albedo_color:a", 0.0, 0.8)
	tw2.tween_callback(smi.queue_free)

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f.holder) or not f.alive():
		_restore()
		queue_free()
		return
	t += dt
	var k := clampf(t / LEN, 0.0, 1.0)
	# almost all of the way at once, then a short glide in
	var e := 1.0 - pow(1.0 - k, 2.4)
	var pos := from.lerp(to, e)
	var lean := -0.3 * sin(PI * minf(1.0, k * 1.15))
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean)
	f.holder.transform = Transform3D(b, pos - Vector3(0, DROP * (1.0 - k * k * k), 0))
	while _left < GHOSTS and k >= float(_left) / float(GHOSTS) * 0.8:
		_afterimage(float(_left) / float(GHOSTS))
		_left += 1
	if k >= 1.0 and not _meshes.is_empty():
		_restore()
		Bits3D.dirt(world, to, 20, 1.6)
		f.play("idle", 1.0, 0.12)
		if on_end.is_valid():
			on_end.call(to)
	if t >= LEN + TAIL:
		f.holder.transform = Transform3D(Basis(Vector3.UP, yaw), to)
		f.state = "free"
		f.busy = 0.0
		f.cur = ""
		queue_free()
