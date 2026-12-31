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
	_ring_m.albedo_color = tint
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
