class_name TrojanHorse
extends Node3D
## The wooden horse on its cart (Yahya's picture, Jan 1 2027), modelled by tools/trojan_blender.py:
## the carved horse, the cart and four wheels are pieces of their own. It knows its place on the roads; the driver gives `gas`.

const SEAT := Vector3(0, 4.75, -0.15)
const FORD := 0.55             # of its speed through the stream, once the bridge is gone
const FWD := 0.75             # with the full escort 1.05 (see Trojan3D.ESCORT)
const BACK := 0.5
const AXLE := 2.6             # half the stretch of road the cart feels

var key := "C>J0"            # the road it stands on
var d := 0.0                 # metres along it
var wheels: Array[Node3D] = []
var body: Node3D
var moving := 0.0
var going := 1.0             # 1 forward, -1 back
var turn := 0.0              # how fast it is turning now
var sway := 0.0              # seconds it has rolled
var push := 1.0              # the shoulders of his team-mates
var pick := ""               # the road the driver wants at the next fork

func _init() -> void:
	add_child(TrojanMap.piece("cart"))
	for z in [-1.85, 1.85]:
		for x in [-1.62, 1.62]:
			var w := TrojanMap.piece("wheel")
			w.position = Vector3(x, 0.78, z)
			add_child(w)
			wheels.append(w)
	body = TrojanMap.piece("horse")
	add_child(body)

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

var pace := Vector2.ZERO        # metres a second, for those who aim at the driver

## One moment of driving. gas 1 forward (toward his castle), -1 back. Returns metres moved.
func drive(team: int, gas: float, dt: float) -> float:
	if absf(gas) < 0.2 or (moving > 0.05 and signf(gas) != going):
		# the weight rolls on for a moment before it stands or turns round
		moving = move_toward(moving, 0.0, dt * 2.0)
		if moving < 0.05:
			moving = 0.0
			pace = Vector2.ZERO
			turn *= exp(-5.0 * dt)
			rotation.y += turn * dt
			return 0.0
	else:
		going = signf(gas)
		moving = move_toward(moving, 1.0, dt * 1.2)
	var back := going < 0
	var go := (BACK if back else FWD) * push * moving * dt * (FORD if TrojanMap.in_river(flat()) else 1.0)
	var e := _ahead(team, back)
	var on_way: bool = e["b"]          # toward the end of the road that is written last
	if go >= float(e["left"]) - 0.001:
		var w := TrojanMap.ways(e["node"], team, back)
		if w.is_empty():
			return 0.0
		var to: String = pick if pick in w else w[0]
		key = "%s>%s" % [e["node"], to]
		d = maxf(go, 0.02)
		on_way = true
		pick = ""
	else:
		d += go if e["b"] else -go
	var was := flat()
	var on := TrojanMap.at(TrojanMap.roads[key], d)
	# he rounds the corner where two roads meet instead of cutting it square
	var p := was.lerp(on, 1.0 - exp(-dt / 0.55)) if was.distance_to(on) < 2.5 else on
	var wet := TrojanMap.in_river(p)      # the bridge is broken: through the stream, slowly
	position = Vector3(p.x, move_toward(position.y, 0.2 if TrojanMap.on_bridge(p) else -0.38 if wet else 0.0, dt * 0.35), p.y)
	_steer(on_way != back, dt)
	var v := flat() - was
	pace = v / maxf(dt, 0.001)
	for i in wheels.size():
		wheels[i].rotation.x += (-1.0 if back else 1.0) * v.length() / 0.8
		if i >= 2:                       # the front pair leads into the bend
			wheels[i].rotation.y = clampf(turn * 1.3, -0.42, 0.42) * (-1.0 if back else 1.0)
	sway += dt
	body.position.y = sin(sway * 6.0) * 0.025 * moving
	body.rotation.z = sin(sway * 4.3) * 0.008 * moving + clampf(turn * 0.07, -0.03, 0.03)
	return v.length()

## Turns the cart toward the road as it lies under its whole length, like a weight on a spring: the
## speed of the turn itself grows and fades, so no bend begins or ends with a jerk.
func _steer(along: bool, dt: float) -> void:
	var line: PackedVector2Array = TrojanMap.roads[key]
	var l := TrojanMap.length(line)
	var way := TrojanMap.at(line, minf(l, d + AXLE)) - TrojanMap.at(line, maxf(0.0, d - AXLE))
	if not along:
		way = -way
	var off := wrapf(atan2(way.x, way.y) - rotation.y, -PI, PI)
	const STIFF := 2.4
	var left := dt
	while left > 0.0:                    # small steps: the same turn on a slow phone
		var h := minf(left, 0.02)
		left -= h
		turn += clampf(off * STIFF * STIFF - turn * 2.0 * STIFF, -1.5, 1.5) * h
		turn = clampf(turn, -0.8, 0.8)
		off -= turn * h
		rotation.y += turn * h

func _place() -> void:
	var p := TrojanMap.at(TrojanMap.roads[key], d)
	position = Vector3(p.x, 0.2 if TrojanMap.on_bridge(p) else 0.0, p.y)
