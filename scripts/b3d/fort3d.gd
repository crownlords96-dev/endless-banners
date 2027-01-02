class_name Fort3D
extends Ult3D
## Constantine's ultimate, "Walls of the New Rome": a castle of four walls and four towers
## rises out of the sand around him. For HOLD seconds nothing gets in, no blow and no arrow,
## and his health comes back a little every second. Fire burns on the four towers, and the one
## nearest to the opponent throws it at him every few seconds (Greek fire, the city's own
## weapon): the ring shows where, and it burns there a while. Then the walls fall outward onto
## whoever stands before them. Another ultimate brings them down early, and they hurt nobody
## then. Both phones run the same clock; only the places of the fire are sent.

const HOLD := 10.0
const HEAL := 0.005          # of his whole health, every second
const D := 2.73              # from the middle to the outer face of a wall
const ROOM := 2.0            # how far from the middle he may walk inside
const TOWER := 2.5           # a tower's middle, both ways
const TALL := 4.4
const TOP := 4.5             # where the fires burn on the towers
const REACH := 6.1           # how far from the middle the falling walls strike
const FALL_T := 0.62
const THROWS := [1.0, 3.3, 5.6, 7.9]   # seconds into the hold
const AIM := 0.45            # it still follows him
const FLY := 0.85
const FIRE_R := 1.6
const BURN := 2.3

const HEAD := "shader_type spatial;
render_mode cull_back, %s;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap;
uniform float clear = 1.0;
uniform float flash = 0.0;
uniform vec3 from = vec3(0.0);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(pic, UV).rgb;
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.9;
	NORMAL_MAP = texture(bumps, UV).rgb;
	float ring = exp(-pow((distance(w, from) - flash * 4.0) * 2.2, 2.0)) * (1.0 - flash) * step(0.001, flash);
	EMISSION = c * 0.12 + vec3(1.0, 0.72, 0.3) * ring * 0.9;
	%s
}"

static var _solid: Shader = null
static var _ghost: Shader = null

var sides: Array = []        # {"n": Node3D, "mesh", "solid", "ghost", "see", "out": Vector3}
var t := 0.0
var land := 0.9
# phase: rise / hold / fall / gone
var torches: Blaze3D
var shot := -1.0             # seconds into the present throw, -1 between two
var shots := 0
var fixed := false
var pt := Vector3.ZERO
var burns: Array = []        # [Blaze3D, seconds, next bite]
var beat := 0.0
var strikes := true          # the falling walls hurt
var flash_t := 1.0

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Fort3D:
	var s := Fort3D.new()
	s.tint = Color(1.0, 0.5, 0.15)
	s.begin(battle, into, who, def, mine, far)
	s.phase = "rise"
	s.land = float(def["hit"])
	var at := who.holder.global_position
	# all of it inside the arena
	var flat := Vector2(at.x, at.z).limit_length(battle.WALK_R - 3.2)
	s.global_position = Vector3(flat.x, 0, flat.y)
	s.rotation.y = who.holder.rotation.y
	if _solid == null:
		_solid = Shader.new()
		_solid.code = HEAD % ["depth_draw_opaque", ""]
		_ghost = Shader.new()
		_ghost.code = HEAD % ["blend_mix, depth_draw_never", "ALPHA = clamp(clear + ring * 0.5, 0.0, 1.0);"]
	var scene := load(String(def["model"])) as PackedScene
	for i in 4:
		var hinge := Node3D.new()
		s.add_child(hinge)
		hinge.rotation.y = i * PI * 0.5
		var out := Vector3(sin(i * PI * 0.5), 0, cos(i * PI * 0.5))
		hinge.position = out * D + Vector3(0, -TALL - 0.3, 0)
		var body: Node3D = scene.instantiate()
		hinge.add_child(body)
		var mi := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var was := mi.mesh.surface_get_material(0) as StandardMaterial3D
		var ms := []
		for sh: Shader in [_solid, _ghost]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("pic", was.albedo_texture)
			m.set_shader_parameter("bumps", was.normal_texture)
			ms.append(m)
		mi.set_surface_override_material(0, ms[0])
		s.sides.append({"n": hinge, "body": body, "mesh": mi, "solid": ms[0], "ghost": ms[1], "see": 1.0, "out": out})
	# a fire on each tower
	var spots := []
	for x: float in [-TOWER, TOWER]:
		for z: float in [-TOWER, TOWER]:
			for i in 3:
				var a := TAU * i / 3.0
				spots.append([Vector3(x + sin(a) * 0.22, 0, z + cos(a) * 0.22), 0.4, 0.95])
	s.torches = Blaze3D.lit(s, s.global_position, spots, Vector3(0.1, 0.1, 0.1), 1, 1, false)
	s.torches.position = Vector3(0, TOP, 0)
	s.torches.fires.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 4, 8))
	Sfx.play("quake")
	battle.shake = maxf(battle.shake, 0.3)
	return s

func _process(dt: float) -> void:
	t += dt
	torches.warm(move_toward(torches.heat, 1.0 if phase == "hold" else 0.0, dt * (1.6 if phase == "hold" else 4.0)))
	_torches_near()
	_burning(dt)
	if flash_t < 1.0:
		flash_t = minf(1.0, flash_t + dt * 2.2)
		for s in sides:
			for k in ["solid", "ghost"]:
				s[k].set_shader_parameter("flash", flash_t if flash_t < 1.0 else 0.0)
	if phase in ["rise", "hold"] and (not f.alive() or String(war.over) != ""):
		strikes = false
		_drop()
	match phase:
		"rise":
			for i in 4:
				# one wall after the other, each with a small overshoot
				var k := clampf((t - 0.09 * i) / (land - 0.27), 0.0, 1.0)
				var e := 1.0 - pow(1.0 - k, 3.0)
				sides[i]["n"].position.y = lerpf(-TALL - 0.3, 0.0, e) + sin(k * PI) * 0.12 * k
			beat -= dt
			if beat <= 0.0:
				beat = 0.12
				for i in 4:
					var o: Vector3 = sides[i]["out"]
					var along := Vector3(o.z, 0, -o.x) * randf_range(-2.4, 2.4)
					Bits3D.dirt(world, to_global(o * D + along), 7, 1.0)
			if t >= land:
				phase = "hold"
				clock = 0.0
				beat = 0.95
				f.aegis = HOLD
				f.fort = true
				Sfx.play("ult_shield")
				Sfx.play("horn")
				war.shake = maxf(war.shake, 0.4)
				ring(global_position + Vector3(0, 1.0, 0), false)
		"hold":
			clock += dt
			f.aegis = maxf(0.0, HOLD - clock)
			beat -= dt
			if beat <= 0.0:
				beat += 1.0
				war._fort_heal(f, HEAL)
			_throw(dt)
			if f.aegis <= 0.0:
				_drop()
		"fall":
			clock += dt
			var k := clampf(clock / FALL_T, 0.0, 1.0)
			for i in 4:
				sides[i]["n"].basis = Basis(Vector3.UP, i * PI * 0.5) * Basis(Vector3.RIGHT, k * k * PI * 0.5)
			if k >= 1.0:
				_crash()
		"gone":
			clock += dt
			for s in sides:
				s["n"].position.y -= dt * 0.75 * smoothstep(0.7, 1.2, clock)
			if clock > 2.8 and burns.is_empty():
				queue_free()
	if phase != "gone":
		_look_through(dt)

## The one inside sees out: the walls between his camera and him nearly vanish, those before
## him are glass. The opponent sees solid stone, unless his camera stands in it.
func _look_through(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := to_local(cam.global_position)
	for s in sides:
		var o: Vector3 = s["out"]
		var far := c.dot(o) - D
		var want := 1.0
		if own and phase != "fall" and war.dev_cam == Vector3.ZERO:
			want = 0.05 if far > -0.6 else 0.55
		elif far > -1.2 and far < 2.2 and absf(c.dot(Vector3(o.z, 0, -o.x))) < 4.2 and c.y < TALL:
			want = 0.14
		if phase == "rise":
			want = lerpf(1.0, want, smoothstep(land * 0.6, land, t))
		s["see"] = move_toward(float(s["see"]), want, dt * 3.0)
		var solid: bool = float(s["see"]) > 0.99
		var m: ShaderMaterial = s["solid"] if solid else s["ghost"]
		if s["mesh"].get_surface_override_material(0) != m:
			s["mesh"].set_surface_override_material(0, m)
		if not solid:
			m.set_shader_parameter("clear", float(s["see"]))

## Keeps him inside and the opponent out.
func fence(who: Fighter3D, dt: float) -> void:
	if phase == "gone" or phase == "fall":
		return
	var p := to_local(who.holder.global_position)
	p.y = 0
	var to := p
	if who == f:
		to = p.limit_length(ROOM)
	else:
		var half := D + 0.55
		if absf(p.x) < half and absf(p.z) < half:
			if absf(p.x) > absf(p.z):
				to.x = half * (1.0 if p.x > 0.0 else -1.0)
			else:
				to.z = half * (1.0 if p.z >= 0.0 else -1.0)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var c := Vector3(sx * TOWER, 0, sz * TOWER)
				if to.distance_to(c) < 1.5:
					to = c + (to - c).normalized() * 1.5
	if to == p:
		return
	# the rising stone shoves him out; once it stands nobody moves it
	var step := to - p
	if phase == "rise":
		step = step.limit_length(dt * 9.0)
	var w := to_global(p + step)
	who.holder.global_position = Vector3(w.x, who.holder.global_position.y, w.z)

func inside(p: Vector3) -> bool:
	var q := to_local(p)
	return phase == "hold" and absf(q.x) < D + 0.1 and absf(q.z) < D + 0.1 and q.y < 3.4

## A blow or an arrow meets the stone.
func ring(at: Vector3, chips := true) -> void:
	flash_t = 0.02
	for s in sides:
		for k in ["solid", "ghost"]:
			s[k].set_shader_parameter("from", at)
	if chips:
		var q := to_local(at)
		q.y = 0
		var o := q.normalized() * D
		var p := to_global(o) + Vector3(0, 1.3, 0)
		Bits3D.dirt(world, p, 9, 0.8)
		Bits3D.sparks(world, p, (at - global_position).normalized(), Color(1.0, 0.8, 0.45), 8, 4.0)

func shatter() -> void:
	if phase == "hold":
		strikes = false
		_drop()

## His own view stands close behind two of the towers: their fires sink there, or they would
## hang before his eyes with the tower under them seen through.
func _torches_near() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not torches.visible:
		return
	var mm := torches.fires.multimesh
	for i in mm.instance_count:
		var tr := mm.get_instance_transform(i)
		var d := cam.global_position.distance_to(torches.to_global(tr.origin))
		var k := smoothstep(5.0, 8.5, d) if own else smoothstep(2.0, 4.0, d)
		tr.basis = Basis.from_scale(Vector3(0.4, 0.95, 0.4) * maxf(k, 0.01))
		mm.set_instance_transform(i, tr)

## The next throw: the ring runs after him, stops, and the fire comes over the wall into it.
func _throw(dt: float) -> void:
	if shot < 0.0:
		if shots < THROWS.size() and clock >= float(THROWS[shots]) and f.foe.alive():
			shots += 1
			shot = 0.0
			fixed = false
			pt = at_foe()
		return
	shot += dt
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * 9.0))
		if shot >= AIM:
			var to := settle(pt, shot - AIM)
			if to != Vector3.INF:
				pt = to
				fixed = true
				shot = AIM
				_hurl(to)
	mark(pt, FIRE_R, shot / (AIM + FLY))
	if fixed and shot >= AIM + FLY:
		unmark()
		shot = -1.0

func _hurl(to: Vector3) -> void:
	var from := Vector3.INF
	for x: float in [-TOWER, TOWER]:
		for z: float in [-TOWER, TOWER]:
			var p := to_global(Vector3(x, TOP + 0.5, z))
			if from == Vector3.INF or p.distance_to(to) < from.distance_to(to):
				from = p
	Sfx.play("greek_throw")
	Bits3D.sparks(world, from, (to - from).normalized(), Color(1.0, 0.7, 0.3), 18, 7.0)
	var ball := Blaze3D.comet(world, 0.42)
	var peak := 1.5 + from.distance_to(to) * 0.12
	var last := [0.0]
	var fly := func(k: float) -> void:
		ball.global_position = from.lerp(to, k) + Vector3(0, peak * 4.0 * k * (1.0 - k), 0)
		var way := ((to - from) + Vector3(0, peak * 4.0 * (1.0 - 2.0 * k), 0)).normalized()
		ball.global_basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT)
		if k - float(last[0]) > 0.06:
			last[0] = k
			Blaze3D.wisp(world, ball.global_position - way * 0.4, randf_range(0.6, 0.95), 0.45)
	fly.call(0.0)
	var tw := ball.create_tween()
	tw.tween_method(fly, 0.0, 1.0, FLY)
	tw.tween_callback(func():
		ball.queue_free()
		if is_instance_valid(self) and is_inside_tree():
			_lands(to))

func _lands(at: Vector3) -> void:
	Sfx.play("greek_land")
	war.shake = maxf(war.shake, 0.5)
	Blaze3D.fireball(world, at + Vector3(0, 0.3, 0), 0.6 if own else 0.42)
	Bits3D.dirt(world, at, 18, 1.7)
	Bits3D.ring(world, at + Vector3(0, 0.08, 0), Color(1.0, 0.5, 0.15), 3.8, 0.4)
	war._volley_hits(f, at, FIRE_R, float(u["fire"]))
	var spots := []
	for i in 9:
		var a := TAU * i / 8.0 + randf() * 0.4
		var r := 0.0 if i == 8 else randf_range(0.6, 1.25)
		spots.append([Vector3(sin(a) * r, 0, cos(a) * r), randf_range(0.5, 0.75), randf_range(0.9, 1.5)])
	var b := Blaze3D.lit(world, at, spots, Vector3(FIRE_R * 0.8, 0.8, FIRE_R * 0.8), 5, 18)
	b.warm(1.0)
	burns.append([b, 0.0, 0.5])

## What lies burning on the sand; twice a second it bites whoever stands in it.
func _burning(dt: float) -> void:
	for one: Array in burns.duplicate():
		var b: Blaze3D = one[0]
		one[1] = float(one[1]) + dt
		b.warm(1.0 - smoothstep(BURN - 0.6, BURN, float(one[1])))
		if float(one[1]) >= float(one[2]) and float(one[1]) < BURN - 0.3:
			one[2] = float(one[2]) + 0.5
			if at_foe().distance_to(b.global_position) < FIRE_R and not f.foe.airborne():
				war._volley_poison(f)
		if float(one[1]) >= BURN:
			b.queue_free()
			burns.erase(one)

func _exit_tree() -> void:
	for one: Array in burns:
		if is_instance_valid(one[0]):
			one[0].queue_free()

func _drop() -> void:
	unmark()
	shot = -1.0
	phase = "fall"
	clock = 0.0
	f.aegis = 0.0
	f.fort = false
	Sfx.play("boss_rocks")
	Sfx.play("wind")

func _crash() -> void:
	phase = "gone"
	clock = 0.0
	Sfx.play("ult_boom")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.7)
	for s in sides:
		var o: Vector3 = s["out"]
		var side := Vector3(o.z, 0, -o.x)
		for i in 5:
			Bits3D.dirt(world, to_global(o * (D + randf_range(0.6, 3.4)) + side * (i - 2) * 1.1), 9, 1.5)
	Bits3D.ring(world, global_position, Color(0.95, 0.8, 0.5), 7.0, 0.6)
	if strikes:
		war._fort_hits(f, global_position)
