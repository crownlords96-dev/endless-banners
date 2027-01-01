class_name TrojanHorse
extends Node3D
## The wooden horse on its cart (Yahya's picture, Jan 1 2027): planks, carved legs, four wheels.
## Made in code until he sends a model. It knows its place on the roads; the driver gives `gas`.

const SEAT := Vector3(0, 4.75, -0.15)
const FWD := 1.0
const BACK := 0.5

var key := "C>J0"            # the road it stands on
var d := 0.0                 # metres along it
var wheels: Array[Node3D] = []
var body: Node3D
var moving := 0.0
var pick := ""               # the road the driver wants at the next fork

func _init() -> void:
	var wood := TrojanMap.skin("wood", Color("#b98046"), 1.5, true)
	var dark := TrojanMap.skin("wood", Color("#7a4c2a"), 1.0, true)
	var pale := TrojanMap.skin("wood", Color("#d3a063"), 1.1, true)
	var iron := TrojanMap.skin("", Color("#4a4038"))
	var gold := TrojanMap.skin("", Color("#e0b04a"))
	var box := TrojanMap.box()
	var cyl := Oasis3D._mesh("cyl8")
	# the cart
	var cart := TrojanMap.Melt.new()
	cart.put(dark, box, Vector3(0, 1.02, 0), Vector3(2.7, 0.3, 5.4))
	for x in [-1.3, 1.3]:
		cart.put(pale, box, Vector3(x, 1.28, 0), Vector3(0.24, 0.26, 5.6))
	for z in [-1.85, 1.85]:
		cart.put(iron, cyl, Vector3(0, 0.78, z), Vector3(0.24, 3.5, 0.24), Vector3(0, 0, PI * 0.5))
	for s in [-1.0, 1.0]:
		cart.put(dark, box, Vector3(s * 0.5, 0.95, 3.7), Vector3(0.18, 0.18, 2.4), Vector3(0.05, -s * 0.12, 0))
	cart.put(dark, box, Vector3(0, 0.95, 4.9), Vector3(1.5, 0.2, 0.2))
	cart.done(self)
	for z in [-1.85, 1.85]:
		for x in [-1.55, 1.55]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.78, z)
			add_child(w)
			var wm := TrojanMap.Melt.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.58
			ring.outer_radius = 0.8
			ring.rings = 18
			ring.ring_segments = 5
			wm.put(dark, ring, Vector3.ZERO, Vector3(1, 1.3, 1), Vector3(0, 0, PI * 0.5))
			for i in 4:
				wm.put(pale, box, Vector3.ZERO, Vector3(0.14, 1.3, 0.16), Vector3(PI * i / 4.0, 0, 0))
			wm.put(iron, cyl, Vector3.ZERO, Vector3(0.36, 0.4, 0.36), Vector3(0, 0, PI * 0.5))
			wm.done(w)
			wheels.append(w)
	# the horse
	body = Node3D.new()
	add_child(body)
	var h := TrojanMap.Melt.new()
	h.put(wood, loft([[Vector3(0, 3.5, -2.0), 0.35, 0.4], [Vector3(0, 3.6, -1.75), 0.85, 0.85], [Vector3(0, 3.6, -1.1), 1.05, 1.0], [Vector3(0, 3.5, 0), 1.0, 0.95],
		[Vector3(0, 3.55, 1.0), 1.0, 1.02], [Vector3(0, 3.7, 1.6), 0.82, 0.9], [Vector3(0, 3.8, 1.95), 0.3, 0.45]]), Vector3.ZERO)
	h.put(wood, loft([[Vector3(0, 3.9, 1.1), 0.68, 0.85], [Vector3(0, 4.7, 1.6), 0.5, 0.68], [Vector3(0, 5.5, 1.88), 0.36, 0.5], [Vector3(0, 6.2, 2.02), 0.28, 0.4]]), Vector3.ZERO)
	h.put(pale, loft([[Vector3(0, 6.42, 1.72), 0.2, 0.26], [Vector3(0, 6.36, 1.95), 0.34, 0.46], [Vector3(0, 6.22, 2.35), 0.33, 0.42], [Vector3(0, 6.0, 2.85), 0.24, 0.28], [Vector3(0, 5.84, 3.25), 0.22, 0.25], [Vector3(0, 5.76, 3.45), 0.14, 0.15]]), Vector3.ZERO)
	for s in [-1.0, 1.0]:
		h.put(dark, Oasis3D._mesh("cone6"), Vector3(s * 0.25, 6.95, 1.85), Vector3(0.24, 0.55, 0.16), Vector3(0, 0, -s * 0.18))
		h.put(gold, Oasis3D._mesh("ball"), Vector3(s * 0.31, 6.32, 2.3), Vector3(0.14, 0.2, 0.2))
		# a bridle and a saddle strap
		h.put(gold, box, Vector3(s * 0.235, 5.98, 2.85), Vector3(0.05, 0.56, 0.1), Vector3(0.5, 0, 0))
		# legs carved from beams, a knee and a hoof
		for z in [-1.3, 1.15]:
			var back: bool = z < 0
			h.put(wood, loft([[Vector3(s * 0.66, 3.5, z), 0.42, 0.55], [Vector3(s * 0.7, 2.7, z + (0.12 if back else 0.05)), 0.3, 0.36],
				[Vector3(s * 0.7, 2.2, z + (-0.16 if back else 0.08)), 0.23, 0.26], [Vector3(s * 0.7, 1.55, z + (-0.1 if back else 0.0)), 0.18, 0.2]], true), Vector3.ZERO)
			h.put(dark, cyl, Vector3(s * 0.7, 1.36, z + (-0.08 if back else 0.03)), Vector3(0.56, 0.4, 0.62))
			h.put(iron, cyl, Vector3(s * 0.7, 2.2, z + (-0.16 if back else 0.08)), Vector3(0.5, 0.1, 0.56))
	# the mane: a row of boards
	for i in 8:
		var k := i / 7.0
		h.put(dark, box, Vector3(0, lerpf(4.75, 6.75, k), lerpf(0.78, 1.55, k)), Vector3(0.18, 0.42, 0.72), Vector3(-0.5 - k * 0.2, 0, 0))
	# the tail
	h.put(dark, loft([[Vector3(0, 4.0, -1.9), 0.18, 0.2], [Vector3(0, 3.7, -2.5), 0.24, 0.26], [Vector3(0, 2.8, -2.75), 0.22, 0.24], [Vector3(0, 2.1, -2.7), 0.08, 0.08]]), Vector3.ZERO)
	# bands of bronze round the barrel, the driver's saddle
	for z in [-0.85, 0.75]:
		var t := TorusMesh.new()
		t.inner_radius = 0.98
		t.outer_radius = 1.08
		t.rings = 20
		t.ring_segments = 4
		h.put(gold, t, Vector3(0, 3.55, z), Vector3(1.02, 1.0, 1.0), Vector3(PI * 0.5, 0, 0))
	h.put(TrojanMap.skin("", Color("#7a2230")), box, Vector3(0, 4.5, 0.0), Vector3(1.1, 0.16, 1.2))
	h.put(dark, box, Vector3(0, 4.68, -0.6), Vector3(1.0, 0.44, 0.16))
	h.done(body)

## A tube through rings [centre, half width, half height]; flat faces, as if cut with an axe.
static func loft(rings: Array, flat_y := false) -> ArrayMesh:
	const N := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var loops := []
	for i in rings.size():
		var c: Vector3 = rings[i][0]
		var dir: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var side := Vector3.RIGHT
		var up := dir.cross(side).normalized() if not flat_y else Vector3.BACK
		var loop := []
		for j in N:
			var a := TAU * (j + 0.5) / N
			loop.append(c + side * cos(a) * float(rings[i][1]) + up * sin(a) * float(rings[i][2]))
		loops.append(loop)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, mid: Vector3):
		# always wound so the face looks outward
		if (b - a).cross(c - a).dot((a + b + c) / 3.0 - mid) > 0:
			for v in [a, c, b]:
				st.add_vertex(v)
		else:
			for v in [a, b, c]:
				st.add_vertex(v)
	for i in loops.size() - 1:
		var mid: Vector3 = (rings[i][0] + rings[i + 1][0]) * 0.5
		for j in N:
			var j2 := (j + 1) % N
			tri.call(loops[i][j], loops[i + 1][j], loops[i + 1][j2], mid)
			tri.call(loops[i][j], loops[i + 1][j2], loops[i][j2], mid)
	for e in [0, loops.size() - 1]:
		var mid2: Vector3 = rings[1 if e == 0 else loops.size() - 2][0]
		for j in range(1, N - 1):
			tri.call(loops[e][0], loops[e][j], loops[e][j + 1], mid2)
	st.generate_normals()
	return st.commit()

func flat() -> Vector2:
	return Vector2(position.x, position.z)

func seat() -> Vector3:
	return body.global_transform * SEAT

## The fork the horse is coming to for this driver, if he is less than `near` metres from it:
## {"node", "ways"}; empty when the road just goes on.
func fork(team: int, back: bool, near := 4.5) -> Dictionary:
	var e := _ahead(team, back)
	if e.is_empty():
		return {}
	var w := TrojanMap.ways(e["node"], team, back)
	if w.size() < 2 or float(e["left"]) > near:
		return {}
	return {"node": e["node"], "ways": w}

## The end of the present road that this way leads to, and how far it is.
func _ahead(team: int, back: bool) -> Dictionary:
	var a := key.get_slice(">", 0)
	var b := key.get_slice(">", 1)
	if a == "C" and d < 0.01:
		return {"node": "C", "left": 0.0, "b": false}       # the start: every road is open
	var l := TrojanMap.length(TrojanMap.roads[key])
	var t := 1 - team if back else team
	var end := b if TrojanMap._node_home(b, t) < TrojanMap._node_home(a, t) else a
	# the short roads north and south of the plaza: forward is outward for both sides
	for n in ["N", "S"]:
		if (a == "C" and b == n) or (a == n and b == "C"):
			end = "C" if back else n
	if back and end.begins_with("H"):
		return {"node": end, "left": 0.0, "b": end == b}    # never backwards into the enemy's castle
	return {"node": end, "left": l - d if end == b else d, "b": end == b}

## One moment of driving. gas 1 forward (toward his castle), -1 back. Returns metres moved.
func drive(team: int, gas: float, dt: float) -> float:
	if absf(gas) < 0.2:
		moving = move_toward(moving, 0.0, dt * 2.0)
		return 0.0
	var back := gas < 0
	moving = move_toward(moving, 1.0, dt * 1.2)
	var go := (BACK if back else FWD) * moving * dt
	var e := _ahead(team, back)
	if go >= float(e["left"]) - 0.001:
		var w := TrojanMap.ways(e["node"], team, back)
		if w.is_empty():
			return 0.0
		var to: String = pick if pick in w else w[0]
		key = "%s>%s" % [e["node"], to]
		d = maxf(go, 0.02)
		pick = ""
	else:
		d += go if e["b"] else -go
	var was := flat()
	_place()
	var v := flat() - was
	if v.length() > 0.0005:
		var f := v.normalized() * (-1.0 if back else 1.0)
		rotation.y = lerp_angle(rotation.y, atan2(f.x, f.y), minf(1.0, dt * 1.8))
	for wh in wheels:
		wh.rotation.x += (-1.0 if back else 1.0) * v.length() / 0.8
	body.position.y = sin(Time.get_ticks_msec() * 0.006) * 0.025 * moving
	body.rotation.z = sin(Time.get_ticks_msec() * 0.0043) * 0.008 * moving
	return v.length()

func _place() -> void:
	var p := TrojanMap.at(TrojanMap.roads[key], d)
	position = Vector3(p.x, 0.2 if TrojanMap.on_bridge(p) else 0.0, p.y)
