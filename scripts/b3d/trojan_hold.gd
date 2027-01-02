class_name TrojanHold
extends Node3D
## The half-way line of each side (Yahya, Jan 2 2027): once the horse is driven through a side's posts
## the enemy cannot take it back through them for 30 seconds: bronze bollards stand up in the road.

const TIME := 30.0
const PAST := 7.5            # the posts stand this far behind the line, so the whole cart is through
const ROWS := [-3.2, -1.6, 0.0, 1.6, 3.2]

var half := [0.0, 0.0]       # metres from home where each side's line runs
var left := [0.0, 0.0]       # seconds each line still holds
var was := [true, true]      # the horse is on the far side of the line
var rows := [[], []]         # the bollards of each side
var up := [0.0, 0.0]
var poles: Array[Dictionary] = []      # the flags beside the lines: {at, n, tall, team, i}
var cloth: MultiMesh
var closed := [[], []]       # what they add to TrojanMap.blocks

## The bollards' places of one side, one list entry for each: [place, radius].
func rows_at(t: int) -> Array:
	return closed[t]

func setup(world: Node3D) -> void:
	world.add_child(self)
	var tops := []
	for t in 2:
		half[t] = TrojanMap.to_home("C>J%d" % t, 0.0, t) * 0.5
		for n in ["C", "N", "S"]:
			var line: PackedVector2Array = TrojanMap.roads["%s>J%d" % [n, t]]
			var d: float = TrojanMap.length(line) - (half[t] + PAST - TrojanMap._node_home("J%d" % t, t))
			var p := TrojanMap.at(line, d)
			var way := (TrojanMap.at(line, d + 0.6) - TrojanMap.at(line, d - 0.6)).normalized()
			var side := way.orthogonal()
			var yaw := atan2(way.x, way.y)
			# a sill of stone across the road with the bollards asleep in it
			var sill := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(8.0, 0.1, 0.9)
			sill.mesh = b
			sill.material_override = _plain(Color("#b9a27c"))
			sill.position = Vector3(p.x, -0.02, p.y)
			sill.rotation.y = yaw
			add_child(sill)
			var band := MeshInstance3D.new()
			var b2 := BoxMesh.new()
			b2.size = Vector3(8.0, 0.1, 0.22)
			band.mesh = b2
			band.material_override = _plain(TrojanMap.BLUE if t == 0 else TrojanMap.RED)
			band.position = Vector3(p.x, -0.005, p.y)
			band.rotation.y = yaw
			add_child(band)
			for x: float in ROWS:
				var o := TrojanMap.piece("bollard")
				var q: Vector2 = p + side * x
				o.position = Vector3(q.x, -1.5, q.y)
				add_child(o)
				rows[t].append(o)
				closed[t].append([q, 0.28])
			for m in [-1.0, 1.0]:
				var q: Vector2 = p + side * float(m) * 4.9
				var pole := MeshInstance3D.new()
				var c := CylinderMesh.new()
				c.top_radius = 0.06
				c.bottom_radius = 0.1
				c.height = 4.6
				c.radial_segments = 8
				pole.mesh = c
				pole.material_override = _plain(Color("#6b4526"))
				pole.position = Vector3(q.x, 2.3, q.y)
				add_child(pole)
				var foot := MeshInstance3D.new()
				var c2 := CylinderMesh.new()
				c2.top_radius = 0.3
				c2.bottom_radius = 0.42
				c2.height = 0.5
				c2.radial_segments = 8
				foot.mesh = c2
				foot.material_override = _plain(Color("#cdb891"))
				foot.position = Vector3(q.x, 0.25, q.y)
				add_child(foot)
				TrojanMap.blocks.append([q, 0.45])
				poles.append({"at": q, "n": pole, "tall": 4.6, "team": t, "i": tops.size()})
				tops.append(Vector4(q.x, 4.55, q.y, t))
	cloth = TrojanLife.flags(self, tops, 1.9).multimesh

func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

## Is the way out of this side's half shut for the other side's driver?
func shut(team: int, horse: TrojanHorse) -> bool:
	return left[team] > 0.0 and TrojanMap.to_home(horse.key, horse.d, team) >= half[team] - 0.1

## Returns the side whose line the horse has just crossed for home, or -1.
func tick(dt: float, horse: TrojanHorse, driver: int) -> int:
	var said := -1
	for t in 2:
		var d := TrojanMap.to_home(horse.key, horse.d, t)
		if was[t] and d <= half[t] and driver == t:
			was[t] = false
			left[t] = TIME
			TrojanMap.blocks.append_array(closed[t])
			said = t
		elif d > half[t] + 3.0:
			was[t] = true
		if left[t] > 0.0:
			left[t] = maxf(0.0, left[t] - dt)
			if left[t] == 0.0:
				for c in closed[t]:
					TrojanMap.blocks.erase(c)
		up[t] = move_toward(up[t], 1.0 if left[t] > 0.0 else 0.0, dt * 2.5)
		for i in rows[t].size():
			# one after another, with a small jump at the top
			var k := clampf(up[t] * 1.6 - (i % 5) * 0.15, 0.0, 1.0)
			(rows[t][i] as Node3D).position.y = -1.5 + 1.5 * k + sin(k * PI) * 0.12
			(rows[t][i] as Node3D).visible = k > 0.0         # asleep under the sill they cost nothing
	return said
