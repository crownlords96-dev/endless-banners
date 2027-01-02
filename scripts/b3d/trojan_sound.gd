class_name TrojanSound
extends Node3D
## What the Trojan Horse field sounds like (Yahya, Jan 2 2027): every blow, step and fall comes from its own
## place, louder near and silent far off; feet sound of grass, stone, wood or water; the wind and the
## gulls, the river, the fires at the gates, and the iron of a fight somewhere else.

const HEAR := 44.0            # metres from the camera: beyond it nothing is played at all
const POOL := 26
const STRIDE := {"run": 1.75, "walk": 1.05}
const LOOPS := {"tfield_loop": -15.0, "triver_loop": -8.0, "tfire_loop": -9.0, "tfar_loop": -60.0}

var host: Trojan3D
var pool: Array[AudioStreamPlayer3D] = []
var ix := 0
var loops := {}
var walked := {}              # fighter -> metres since his last step
var fires: Array[Vector3] = []
var far := 0.0
var count := {}               # dev: what was played, by name of the ground

func setup(h: Trojan3D) -> void:
	host = h
	h.world.add_child(self)
	h.vp.audio_listener_enable_3d = true
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = HEAR + 6.0
		p.max_db = 3.0
		p.attenuation_filter_db = -14.0      # far iron loses its edge
		p.attenuation_filter_cutoff_hz = 4200.0
		p.panning_strength = 1.15
		add_child(p)
		pool.append(p)
	for m in [-1.0, 1.0]:
		for z in [-5.9, 5.9]:
			fires.append(Vector3(m * 82.6, 1.7, z))
	for nm: String in LOOPS:
		var st: AudioStream = load("res://assets/sfx/%s.ogg" % nm)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		var l: Node
		if nm in ["triver_loop", "tfire_loop"]:
			var q := AudioStreamPlayer3D.new()
			q.unit_size = 5.0
			q.max_distance = 30.0
			l = q
		else:
			l = AudioStreamPlayer.new()
		l.set("stream", st)
		l.set("volume_db", LOOPS[nm])
		add_child(l)
		l.call("play", randf() * 5.0)
		loops[nm] = l
	Sfx.field = self

func _exit_tree() -> void:
	if Sfx.field == self:
		Sfx.field = null
		Sfx.here = Vector3.INF

## Sfx asks before it plays anything from a place.
func hears(at: Vector3) -> bool:
	return host.cam.global_position.distance_squared_to(at) < HEAR * HEAR

func out(st: AudioStream, db: float, pitch: float, at: Vector3) -> void:
	var p := pool[ix]
	ix = (ix + 1) % POOL
	p.stream = st
	p.volume_db = db
	p.pitch_scale = pitch
	p.position = at
	p.play()

## The ground under his feet.
static func ground(p: Vector2, y: float) -> String:
	if y > 0.25 or TrojanMap.on_bridge(p):
		return "tstep_wood" if y < TrojanMap.TOP - 0.3 or TrojanMap.on_bridge(p) else "tstep_stone"
	if TrojanMap.in_river(p):
		return "water_step"
	if TrojanMap.in_castle(p) >= 0 or p.length() < 11.5:
		return "tstep_stone"
	return "tstep_grass"

func tick(dt: float) -> void:
	for l: Node in loops.values():
		l.set("stream_paused", not Data.sound_on)
	var ear := host.cam.global_position
	var fight := 0
	for u in host.units:
		var f: Fighter3D = u["f"]
		if not host.alive(u) or host.riding(u):
			continue
		var at := host.flat(u)
		if float(u["hit_t"]) < 1.5 and ear.distance_to(f.holder.global_position) > 26.0:
			fight += 1
		if f.cur in ["run", "walk", "walk_l", "walk_r", "walk_back"]:
			var k: float = walked.get(f, 0.6) + at.distance_to(u.get("trod", at))
			if k >= float(STRIDE["run" if f.cur == "run" else "walk"]):
				k = 0.0
				var g := ground(at, u["y"])
				count[g] = int(count.get(g, 0)) + 1
				if hears(f.holder.global_position):
					Sfx.at(f.holder.global_position, g)
			walked[f] = k
		u["trod"] = at
	far = move_toward(far, clampf(fight / 4.0, 0.0, 1.0), dt * 0.35)
	(loops["tfar_loop"] as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, far * 0.22))
	# the wind drops when the evening drums begin
	(loops["tfield_loop"] as AudioStreamPlayer).volume_db = float(LOOPS["tfield_loop"]) - (5.0 if host.clock < TrojanDusk.FROM else 0.0)
	var best := 1e9
	var eye := Vector2(ear.x, ear.z)
	var line := TrojanLayout.RIVER
	for i in line.size() - 1:
		for m in [-1.0, 1.0]:
			var q := Geometry2D.get_closest_point_to_segment(eye, Vector2(line[i].x * m, line[i].y), Vector2(line[i + 1].x * m, line[i + 1].y))
			if q.distance_to(eye) < best:
				best = q.distance_to(eye)
				(loops["triver_loop"] as AudioStreamPlayer3D).position = Vector3(q.x, 0, q.y)
	var near := fires[0]
	for f in fires:
		if f.distance_to(ear) < near.distance_to(ear):
			near = f
	(loops["tfire_loop"] as AudioStreamPlayer3D).position = near

## A sound of the hand on the map, a button: not from a place.
static func tap(nm := "ttap", db := -6.0) -> void:
	Sfx.play_stream(load("res://assets/sfx/%s.ogg" % nm), db)
