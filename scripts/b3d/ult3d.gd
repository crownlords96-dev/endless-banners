class_name Ult3D
extends Node3D
## What the ultimates that stay on the field for some seconds share: who made it, the phase it
## is in, and the ring that closes on the sand before something comes down ("mark").
## battle3d keeps the running one in `volley`; the opponent's phone gets the places through
## `marks`, so both see the blow in the same spot.

var war: Node
var f: Fighter3D
var world: Node3D
var own := false             # on this phone's side
var remote := false          # an online opponent: wait for his places
var marks: Array = []
var u := {}
var tint := Color(1.0, 0.8, 0.4)
var clock := 0.0
var phase := "come"
var show_t := 0.9
var _rings: Array = []
var _ring_m: StandardMaterial3D

func begin(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> void:
	war = battle
	world = into
	f = who
	u = def
	own = mine
	remote = far
	show_t = float(def["hit"])
	into.add_child(self)
	_ring_m = StandardMaterial3D.new()
	_ring_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_m.albedo_color = war.side_color(who) if war.team_on() else tint     # teams: whose it is
	for i in 2:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.93
		tm.outer_radius = 1.0
		tm.rings = 44
		tm.ring_segments = 5
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = _ring_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_rings.append(mi)

## His own feet, or the opponent's, on the sand.
func at_foe() -> Vector3:
	var p: Vector3 = f.foe.holder.global_position
	return Vector3(p.x, 0.0, p.z)

# ---- the daylight, for an ultimate that changes it: day(LOOK, 0..1) every frame, day(LOOK, 0) at the end
var day_env: Environment
var day_sun: DirectionalLight3D

func day_find() -> void:
	for c in world.get_children():
		if c is WorldEnvironment:
			day_env = c.environment
		elif c is DirectionalLight3D and day_sun == null:
			day_sun = c
	if day_env != null and not day_env.has_meta("day"):
		var sky := _sky()
		day_env.set_meta("day", {"back": day_env.background_color, "amb": day_env.ambient_light_color, "amb_e": day_env.ambient_light_energy,
			"fog": day_env.fog_light_color, "sun": day_sun.light_color if day_sun != null else Color.WHITE,
			"sun_e": day_sun.light_energy if day_sun != null else 1.0, "ring": sky.albedo_color if sky != null else Color.WHITE})

func _sky() -> StandardMaterial3D:
	var r: Variant = war.get("sky_ring")
	return (r as MeshInstance3D).material_override as StandardMaterial3D if is_instance_valid(r) else null

func day(look: Dictionary, k: float) -> void:
	if day_env == null or not day_env.has_meta("day"):
		return
	var d: Dictionary = day_env.get_meta("day")
	day_env.background_color = (d["back"] as Color).lerp(look["back"], k)
	day_env.ambient_light_color = (d["amb"] as Color).lerp(look["amb"], k)
	day_env.ambient_light_energy = lerpf(d["amb_e"], look["amb_e"], k)
	day_env.fog_light_color = (d["fog"] as Color).lerp(look["fog"], k)
	if is_instance_valid(day_sun):
		day_sun.light_color = (d["sun"] as Color).lerp(look["sun"], k)
		day_sun.light_energy = lerpf(d["sun_e"], look["sun_e"], k)
	var sky := _sky()
	if sky != null:
		sky.albedo_color = (d["ring"] as Color).lerp(look["ring"], k)

func at_me() -> Vector3:
	var p: Vector3 = f.holder.global_position
	return Vector3(p.x, 0.0, p.z)

func go(p: String) -> void:
	phase = p
	clock = 0.0

func ended() -> bool:
	return not f.alive() or String(war.over) != ""

## The outer ring closes on the inner one: when they meet, the blow is there.
func mark(at: Vector3, rad: float, k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	for i in 2:
		var m: MeshInstance3D = _rings[i]
		m.visible = true
		m.global_position = at + Vector3(0, 0.06, 0)
		var w := rad * (lerpf(1.8, 1.0, k) if i == 0 else 1.0)
		m.scale = Vector3(w, 0.5, w)
	_ring_m.albedo_color.a = 0.35 + 0.65 * k

func unmark() -> void:
	for m in _rings:
		m.visible = false

## The place the blow goes to: his own phone says it, the other one waits for it a moment.
## INF while it is still waited for.
func settle(at: Vector3, late: float) -> Vector3:
	if not marks.is_empty():
		return marks.pop_front()
	if remote and late < 0.7:
		return Vector3.INF
	if own:
		war._volley_mark(f, at)
	return at

## Up, down, and it lies on the sand a moment while it cools.
func _fling(mesh: Mesh, mat: Material, at: Vector3, v: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	world.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * size
	mi.rotation = Vector3(randf(), randf(), randf()) * TAU
	var spin := Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))
	var r0 := mi.rotation
	var t := (v.y + sqrt(v.y * v.y + 28.0 * maxf(at.y, 0.0))) / 14.0
	var tw := mi.create_tween()
	tw.tween_method(func(x: float):
		mi.global_position = at + v * x + Vector3(0, -7.0 * x * x + 0.08, 0)
		mi.rotation = r0 + spin * x, 0.0, t, t)
	tw.tween_interval(randf_range(0.5, 1.1))
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(mi.queue_free)
