class_name Flood3D
extends Ult3D
## The water of Eulji's ultimate, "Flood of the Salsu". The wave itself is Sign3D's; this is the
## river that feeds it: it comes from behind him, past his legs and into the wave, follows it
## over the opponent to the far wall, stands on the field a while and runs off again. It hurts
## nobody: the wave has done that.

const SEA := 18.6
const RUSH := 0.4            # the wave's run, the same as in Sign3D._flood
const STAY := 3.4

var water: Water3D
var dir := Vector3.FORWARD
var front := -1.2
var from := 0.0              # where the wave rears up, where the opponent is: metres along dir
var to := 0.0
var spray := 0.0
var broke := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Flood3D:
	var s := Flood3D.new()
	s.begin(battle, into, who, def, mine, far)
	s.dir = who.forward()
	s.dir.y = 0
	s.dir = s.dir.normalized()
	s.from = s.at_me().dot(s.dir) + 0.6
	s.to = s.at_foe().dot(s.dir)
	s.water = Water3D.lay(s, into, who, SEA, s._under)
	s.water.m.set_shader_parameter("dir", Vector2(s.dir.x, s.dir.z))
	s.water.m.set_shader_parameter("deep", Vector3(0.0, 0.29, 0.44))
	s.water.m.set_shader_parameter("clear", Vector3(0.05, 0.46, 0.66))
	Sfx.play("flood_rise")
	return s

func _under(p: Vector3) -> bool:
	return phase != "leave" and Vector2(p.x, p.z).length() < SEA and p.dot(dir) / SEA < front

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase == "stand":
		go("leave")
	match phase:
		"come":
			var start := show_t - RUSH
			if clock < start:
				front = lerpf(-1.15, from / SEA, smoothstep(0.0, 0.85, clock / start))
			else:
				var k := clampf((clock - start) / RUSH, 0.0, 1.0)
				front = lerpf(from, to, k * k) / SEA
			# it breaks against his legs as it comes by
			spray -= dt
			if spray <= 0.0 and front * SEA > at_me().dot(dir) - 0.5:
				spray = 0.16
				water.splash(at_me() - dir * 0.3, 5)
				water.ripple(at_me(), 0.9)
			war.shake = maxf(war.shake, 0.22 * clampf(clock / show_t, 0.0, 1.0))
			if clock >= show_t:
				go("stand")
				_broke()
		"stand":
			front = move_toward(front, 1.25, dt * 1.5)
			if clock > STAY:
				go("leave")
				Sfx.play("sea_out")
		"leave":
			var k := clampf(clock / 1.2, 0.0, 1.0)
			water.sheet.position.y = lerpf(Water3D.LEVEL, 0.02, k)
			water.m.set_shader_parameter("gone", k)
			if k >= 1.0:
				queue_free()
	water.m.set_shader_parameter("front", front)
	water.wade(dt)

func _broke() -> void:
	var at := at_foe()
	Sfx.play("flood_break")
	war.shake = maxf(war.shake, 0.9)
	water.crown(at, 3.2)
	water.splash(at, 20)
	for i in 3:
		water.ripple(at + dir * 0.6 * i, 1.7 - 0.3 * i)
	var side := dir.cross(Vector3.UP)
	for i in 4:
		water.crown(at + dir * randf_range(0.5, 3.0) + side * (i - 1.5) * 2.6, randf_range(1.0, 1.7))
