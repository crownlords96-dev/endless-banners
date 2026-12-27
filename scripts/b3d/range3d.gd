class_name Range3D
extends RefCounted
## The Archery Range inside the 3D arena (Yahya, Dec 27): round straw targets that
## move, real 3D objects built from simple shapes until his own target models arrive.
## The battle asks aim() for the crosshair and hit() for every arrow step.

const RED := Color("#b8262a")
const GOLD := Color("#f2c84b")
const STRAW := Color("#e9d9a6")
const WOOD := Color("#7a5230")
const BULL := 0.36          # inner part of the radius that counts double
const DOWN := 1.3           # seconds a struck target stays away

## kind: where it stands (base), which way it slides (axis) and how far and fast.
const ROWS := [
	{"base": Vector3(-4.5, 1.5, -3.0), "axis": Vector3(1, 0, 0), "amp": 1.8, "speed": 1.0, "r": 0.6, "pts": 10},
	{"base": Vector3(0.0, 1.5, -3.0), "axis": Vector3(1, 0, 0), "amp": 1.8, "speed": 1.3, "r": 0.6, "pts": 10},
	{"base": Vector3(4.5, 1.5, -3.0), "axis": Vector3(1, 0, 0), "amp": 1.8, "speed": 1.0, "r": 0.6, "pts": 10},
	{"base": Vector3(-3.0, 1.7, -8.0), "axis": Vector3(1, 0, 0), "amp": 4.5, "speed": 1.2, "r": 0.5, "pts": 20},
	{"base": Vector3(3.0, 1.7, -8.0), "axis": Vector3(1, 0, 0), "amp": 4.5, "speed": 1.5, "r": 0.5, "pts": 20},
	{"base": Vector3(-8.0, 2.4, -6.0), "axis": Vector3(0, 1, 0), "amp": 1.3, "speed": 1.8, "r": 0.5, "pts": 20},
	{"base": Vector3(8.0, 2.4, -6.0), "axis": Vector3(0, 1, 0), "amp": 1.3, "speed": 1.8, "r": 0.5, "pts": 20},
	{"base": Vector3(0.0, 3.6, -12.0), "axis": Vector3(1, 0, 0), "amp": 8.0, "speed": 1.9, "r": 0.36, "pts": 50},
]

var world: Node3D
var targets: Array = []     # {"node", "row", "pos", "phase", "down"}
var t := 0.0
var score := 0
var hits := 0
var bulls := 0
var last := ""              # the words of the last hit, for the HUD

func _init(w: Node3D) -> void:
	world = w
	for i in ROWS.size():
		var row: Dictionary = ROWS[i]
		var node := _target(float(row["r"]), int(row["pts"]) >= 50, row["axis"] == Vector3(1, 0, 0) and float(row["base"].y) < 2.0, float(row["base"].y))
		world.add_child(node)
		targets.append({"node": node, "row": row, "pos": row["base"], "phase": i * 1.7, "down": 0.0})
	tick(0.0)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

static func _disc(r: float, deep: float, c: Color, z: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = deep
	mesh.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.rotation.x = PI * 0.5      # the round face looks along z, at the shooter
	mi.position.z = z
	return mi

## A straw target: three rings, and a wooden post under the ones that stand on the sand.
static func _target(r: float, gold: bool, post: bool, tall: float) -> Node3D:
	var n := Node3D.new()
	n.add_child(_disc(r, 0.16, GOLD if gold else STRAW, 0.0))
	n.add_child(_disc(r * 0.68, 0.16, RED, 0.02))
	n.add_child(_disc(r * BULL, 0.16, STRAW if gold else GOLD, 0.04))
	if post:
		var box := BoxMesh.new()
		box.size = Vector3(0.14, tall, 0.14)
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _mat(WOOD)
		mi.position = Vector3(0, -tall * 0.5, -0.1)
		n.add_child(mi)
	return n

func tick(dt: float) -> void:
	t += dt
	for g in targets:
		var row: Dictionary = g["row"]
		g["pos"] = row["base"] + row["axis"] * float(row["amp"]) * sin(float(g["phase"]) + t * float(row["speed"]))
		var node: Node3D = g["node"]
		node.position = g["pos"]
		if float(g["down"]) > 0.0:
			g["down"] = float(g["down"]) - dt
			# struck: it falls back, then stands up again
			var k := clampf(float(g["down"]) / DOWN, 0.0, 1.0)
			node.rotation.x = -PI * 0.5 * minf(1.0, k * 3.0)
		else:
			node.rotation.x = 0.0

## The first standing target on the line a..b, or b.
func aim(a: Vector3, b: Vector3) -> Vector3:
	var best := b
	var best_d := INF
	for g in targets:
		if float(g["down"]) > 0.0:
			continue
		var hit := Geometry3D.segment_intersects_sphere(a, b, g["pos"], float(g["row"]["r"]))
		if hit.size() > 0 and a.distance_to(hit[0]) < best_d:
			best_d = a.distance_to(hit[0])
			best = hit[0]
	return best

## An arrow moved from p0 to p1: the points it won (0 = it struck nothing).
func hit(p0: Vector3, p1: Vector3) -> int:
	for g in targets:
		if float(g["down"]) > 0.0:
			continue
		var c: Vector3 = g["pos"]
		var r := float(g["row"]["r"])
		var near := Geometry3D.get_closest_point_to_segment(c, p0, p1)
		var d := near.distance_to(c)
		if d > r:
			continue
		var pts := int(g["row"]["pts"])
		var bull := d <= r * BULL * 1.25
		if bull:
			pts *= 2
			bulls += 1
		hits += 1
		score += pts
		last = ("BULLSEYE +%d" if bull else "+%d") % pts
		g["down"] = DOWN
		Bits3D.sparks(world, c, Vector3(0, 0.4, 1), GOLD if bull else STRAW, 14 if bull else 8, 4.0)
		return pts
	return 0
