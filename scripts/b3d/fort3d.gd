class_name Fort3D
extends Node3D
## Constantine's ultimate, "Walls of the New Rome": a castle of four walls and four towers
## rises out of the sand around him. For HOLD seconds nothing gets in, no blow and no arrow,
## and his health comes back a little every second; then the walls fall outward onto whoever
## stands before them. Another ultimate brings them down early, and they hurt nobody then.
## Both phones run the same clock, so nothing is sent for it.

const HOLD := 10.0
const HEAL := 0.005          # of his whole health, every second
const D := 2.73              # from the middle to the outer face of a wall
const ROOM := 2.0            # how far from the middle he may walk inside
const TOWER := 2.5           # a tower's middle, both ways
const TALL := 4.4
const REACH := 6.1           # how far from the middle the falling walls strike
const FALL_T := 0.62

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

var war: Node
var f: Fighter3D
var world: Node3D
var own := false
var sides: Array = []        # {"n": Node3D, "mesh", "solid", "ghost", "see", "out": Vector3}
var t := 0.0
var land := 0.9
var phase := "rise"          # rise / hold / fall / gone
var clock := 0.0
var beat := 0.0
var strikes := true          # the falling walls hurt
var flash_t := 1.0

static func raise(battle: Node, into: Node3D, who: Fighter3D, u: Dictionary, mine: bool) -> Fort3D:
	var s := Fort3D.new()
	s.war = battle
	s.world = into
	s.f = who
	s.own = mine
	s.land = float(u["hit"])
	into.add_child(s)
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
	var scene := load(String(u["model"])) as PackedScene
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
	Sfx.play("quake")
	battle.shake = maxf(battle.shake, 0.3)
	return s

func _process(dt: float) -> void:
	t += dt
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
			if clock > 2.8:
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

func _drop() -> void:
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
