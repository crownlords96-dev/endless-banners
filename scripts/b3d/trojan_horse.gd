class_name TrojanHorse
extends Node3D
## The wooden horse on its cart (Yahya's picture, Jan 1 2027), modelled by tools/trojan_blender.py:
## the carved horse, the cart and four wheels are pieces of their own. It knows its place on the roads; the driver gives `gas`.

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
