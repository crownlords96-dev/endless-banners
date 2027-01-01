class_name Ships3D
extends Ult3D
## Tariq's ultimate, "No Way Back": the sea runs into the arena, one huge ship of his fleet
## rises at its edge behind the opponent, rides a wave and rams the place the closing ring
## shows. There she strands and burns: her hull bars the way back, her fire burns who touches
## it, and Tariq's blows are harder (Fighter3D.fury). At last the wreck blows up.

const SIZE := 4.8            # the model is 2 long: almost 10 metres of ship
const G := SIZE / 4.1        # her fire and wave were laid out at that size
const HALF := Vector2(2.05, 4.7)   # the hull's half width and length
const RUN := 1.45            # from the edge to the blow
const LOCK := 0.72           # after this part of the run the place no longer follows him
const HIT := 2.0
const BURN := 5.6
const WARN := 1.1
const BLAST := 5.0
const BEAT := 0.5
const SEA := 18.6
const LEVEL := Water3D.LEVEL
const FIRE := Color(1.0, 0.45, 0.12)
const FOAM := Color(0.86, 0.96, 1.0)


const BOW := "shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform float k = 0.0;       // how high it stands
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { VERTEX.y *= k * (1.0 + 0.22 * sin(UV.x * 34.0 + TIME * 9.0) * UV.y); }
void fragment() {
	float s = abs(UV.x - 0.5);
	float flow = n(vec2(s * 26.0 - TIME * 7.0, UV.y * 2.5));
	float crest = UV.y + (n(vec2(UV.x * 30.0, TIME * 5.0)) - 0.5) * 0.35;
	float foam = max(step(0.7, crest), step(0.68, flow) * step(0.2, UV.y));
	vec3 c = mix(vec3(0.0, 0.24, 0.52), vec3(0.03, 0.5, 0.76), step(0.4, UV.y + flow * 0.25));
	ALBEDO = mix(c, vec3(0.85, 0.96, 1.0), foam) * 0.7;
	EMISSION = c * 0.2;
	ROUGHNESS = 0.3;
	if (crest > 1.08 || k < 0.03) discard;
}"


var dir := Vector3.FORWARD   # the way she sails
var from := Vector3.ZERO
var pt := Vector3.ZERO
var fixed := false
var ship: Node3D
var hull: MeshInstance3D
var wood: StandardMaterial3D
var water: Water3D
var bow: MeshInstance3D
var bow_m: ShaderMaterial
var fires: MultiMeshInstance3D
var fire_m: ShaderMaterial
var smoke: MultiMeshInstance3D
var smoke_m: ShaderMaterial
var embers: MultiMeshInstance3D
var ember_m: ShaderMaterial
var haze: MeshInstance3D
var haze_m: ShaderMaterial
var char_m: ShaderMaterial
var light: OmniLight3D
var burn_snd: AudioStreamPlayer
var creak := 0.0
var see := 1.0
var heat := 0.0
var beat := 0.0
var spray := 0.0
var rest := Vector3.ZERO     # where she strands


## The other ultimates (Chains3D and later ones) ask here for their materials.
static func _mat(name: String, code: String) -> ShaderMaterial:
	return Blaze3D.mat(name, code)

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Ships3D:
	var s := Ships3D.new()
	s.tint = FIRE
	s.begin(battle, into, who, def, mine, far)
	s._course()
	s.water = Water3D.lay(s, into, who, SEA, s.wet)
	s.water.m.set_shader_parameter("dir", Vector2(s.dir.x, s.dir.z))
	s._ship(load(String(def["model"])) as PackedScene)
	Sfx.play("sea_in")
	Sfx.play("war_drums")
	battle.shake = maxf(battle.shake, 0.25)
	return s

## The player always sees her come: his own ship from behind the opponent, the opponent's from
## behind the opponent too (that is, from ahead). Online both phones need one and the same
## course, so there she comes from the side.
func _course() -> void:
	pt = at_foe()
	var to := at_me() - pt
	if to.length() < 0.3:
		to = -f.forward()
	to = to.normalized()
	var best := -1.0
	var ways := [0.6, -0.6, 1.0, -1.0] if own else [2.35, -2.35, 2.0, -2.0]
	if bool(war.net):
		ways = [1.5, -1.5]
	for a: float in ways:
		var d := to.rotated(Vector3.UP, a)
		# how far back from him the arena's edge is
		var b := -pt.dot(d)
		var room := minf(15.0, -b + sqrt(maxf(0.0, b * b + 14.6 * 14.6 - pt.length_squared()))) if pt.length() < 14.6 else 6.0
		room = maxf(room, 6.0) - absf(absf(a) - absf(ways[0])) * 4.0
		if room > best + 0.4:
			best = room
			dir = d
			from = pt - d * (room + absf(absf(a) - absf(ways[0])) * 4.0)


func _ship(scene: PackedScene) -> void:
	ship = Node3D.new()
	add_child(ship)
	var body: Node3D = scene.instantiate()
	body.scale = Vector3.ONE * SIZE
	ship.add_child(body)
	hull = body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	wood = hull.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	hull.set_surface_override_material(0, wood)
	char_m = Blaze3D.mat("char", Blaze3D.CHAR)
	char_m.set_shader_parameter("k", 0.0)
	hull.material_overlay = char_m
	bow_m = Blaze3D.mat("bow", BOW)
	bow_m.set_shader_parameter("k", 0.0)
	bow = MeshInstance3D.new()
	bow.mesh = _bow_mesh()
	bow.material_override = bow_m
	bow.scale = Vector3.ONE * G
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bow)
	fire_m = Blaze3D.mat("flame", Blaze3D.FLAME)
	fire_m.set_shader_parameter("k", 0.0)
	# big fires on the deck, tongues along both rails, up the sail, burning oil on the water.
	# [place, width, height]
	var spots: Array = []
	for i in 3:
		spots.append([Vector3(randf_range(-0.2, 0.2), 1.3, lerpf(-2.3, 2.3, i / 2.0)), 1.9, 3.4 + 0.5 * randf()])
	for i in 6:
		var z := lerpf(-3.4, 3.3, i / 5.0)
		var y := 1.75 + absf(z) * 0.2
		for side: float in [1.0, -1.0]:
			spots.append([Vector3(side * (1.25 - absf(z) * 0.14), y, z + side * 0.25), 0.85, 1.5 + 0.8 * randf()])
	for at: Vector3 in [Vector3(0.0, 3.6, 0.2), Vector3(0.5, 4.6, 0.3), Vector3(-0.6, 5.0, 0.2), Vector3(0.0, 6.0, 0.1)]:
		spots.append([at, 0.7, 1.7])
	for i in 10:
		var a := i * TAU / 10.0 + 0.3
		spots.append([Vector3(sin(a) * 2.25, 0.35, cos(a) * 4.45), 0.7 + 0.3 * randf(), 0.8 + 0.7 * randf()])
	if Bits3D.lite:     # weak phones: every second tongue
		spots = spots.filter(func(x): return spots.find(x) % 2 == 0)
	fires = _many(Blaze3D.tongue(), fire_m, spots.size())
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var w := float(spots[i][1])
		fires.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, float(spots[i][2]), w)), at))
		fires.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	smoke_m = Blaze3D.mat("smoke", Blaze3D.SMOKE)
	smoke_m.set_shader_parameter("k", 0.0)
	var ball := SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 14
	ball.rings = 8
	smoke = _many(ball, smoke_m, 7 if Bits3D.lite else 14)
	for i in smoke.multimesh.instance_count:
		smoke.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(randf_range(-0.7, 0.7), 3.0, randf_range(-2.8, 2.8))))
		smoke.multimesh.set_instance_custom_data(i, Color(float(i) / smoke.multimesh.instance_count, 0, 0, 0))
	smoke.custom_aabb = AABB(Vector3(-5, 0, -6), Vector3(10, 14, 12))
	fires.custom_aabb = AABB(Vector3(-5, 0, -7), Vector3(10, 11, 14))
	ember_m = Blaze3D.mat("ember", Blaze3D.EMBER)
	ember_m.set_shader_parameter("k", 0.0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.07, 0.11, 0.07)
	embers = _many(bit, ember_m, 24 if Bits3D.lite else 60)
	for i in embers.multimesh.instance_count:
		embers.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(randf_range(-1.2, 1.2), randf_range(1.5, 3.4), randf_range(-3.4, 3.4))))
		embers.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	embers.custom_aabb = AABB(Vector3(-5, 0, -7), Vector3(10, 14, 14))
	haze_m = Blaze3D.mat("haze", Blaze3D.HAZE)
	haze_m.set_shader_parameter("k", 0.0)
	haze = MeshInstance3D.new()
	var glow := SphereMesh.new()
	glow.radius = 1.0
	glow.height = 2.0
	haze.mesh = glow
	haze.material_override = haze_m
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.scale = Vector3(4.2, 5.0, 6.4)
	haze.position = Vector3(0, 3.2, 0)
	ship.add_child(haze)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = 11.0
	light.light_energy = 0.0
	light.light_specular = 0.0
	light.position = Vector3(0, 3.6, 2.0)
	ship.add_child(light)
	_place(0.0, 0.0)

func _many(mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	mi.scale = Vector3.ONE * G
	ship.add_child(mi)
	return mi

## A turned shape from a list of [radius, height] (the thunder ball uses it too).
static func _lathe(prof: Array, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in prof:
		for i in seg + 1:
			var a := i * TAU / seg
			st.set_uv(Vector2(float(i) / seg, p[1]))
			st.add_vertex(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
	for r in prof.size() - 1:
		for i in seg:
			var a := r * (seg + 1) + i
			var b := a + seg + 1
			for v: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

## The wave she pushes: a wall of water bent round the bow, curling outward. +z is ahead.
static func _bow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 40
	var nv := 7
	for i in nu + 1:
		var u := i * 2.0 / nu - 1.0
		var mid := Vector3(u * 3.7, 0, 4.7 - pow(absf(u), 1.35) * 6.2)
		var out := Vector3(u * 1.1, 0, 1.0 - absf(u) * 0.35).normalized()
		var tall := 2.2 * pow(1.0 - absf(u), 0.55) + 0.05
		for j in nv + 1:
			var v := float(j) / nv
			st.set_uv(Vector2(i / float(nu), v))
			st.add_vertex(mid + out * (0.9 * (1.0 - v) * (1.0 - v) + 0.75 * v * v * v) * (0.4 + 0.6 * tall / 2.2) + Vector3(0, sin(v * 1.75) * tall, 0))
	for i in nu:
		for j in nv:
			var a := i * (nv + 1) + j
			var b := a + nv + 1
			for v: int in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

## Where she is: `up` out of the water (0..1), `k` along her run. Stranded, she leans over.
func _place(up: float, k: float, lean := 0.0) -> void:
	var stop := pt - dir * (HALF.y - 0.2)
	var at := from.lerp(stop, k * k * (1.6 - 0.6 * k))
	var ride := sin(minf(k, 1.0) * PI) * 0.9
	ship.global_position = at + Vector3(0, -9.0 * (1.0 - up) - 0.35 + ride * (1.0 - lean) - 0.25 * lean, 0)
	var yaw := atan2(dir.x, dir.z)
	var nose := lerpf(-0.75 * (1.0 - up) - 0.1 - 0.12 * ride, -0.07, lean)
	ship.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, 0.19 * lean + sin(clock * 5.0) * 0.03 * (1.0 - lean))
	bow.global_position = at + Vector3(0, LEVEL - 0.1, 0)
	bow.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * G)

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "sail", "burn"]:
		unmark()
		f.fury = 1.0
		go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			water.m.set_shader_parameter("front", lerpf(-1.15, 1.25, k))
			var up := smoothstep(0.35, 1.0, k)
			_place(up, 0.0)
			bow_m.set_shader_parameter("k", up * 0.5)
			if up > 0.0:
				_spray(from, dt, 2.2)
			if k >= 1.0:
				go("sail")
				Sfx.play("horn")
				Sfx.play("ship_creak")
		"sail":
			var k := clampf(clock / RUN, 0.0, 1.0)
			if not fixed:
				pt = pt.lerp(at_foe(), minf(1.0, dt * 7.0))
				if k >= LOCK:
					var to := settle(pt, clock - RUN * LOCK)
					if to != Vector3.INF:
						pt = to
						fixed = true
			mark(pt + Vector3(0, LEVEL + 0.05, 0), HIT, k)
			_place(1.0, k)
			bow_m.set_shader_parameter("k", lerpf(0.5, 1.15, smoothstep(0.0, 0.5, k)))
			war.shake = maxf(war.shake, 0.3 * k)
			_spray(ship.global_position + dir * HALF.y, dt, 1.8)
			if k >= 1.0 and fixed:
				_rammed()
		"burn":
			_burn(dt)
		"leave":
			var k := clampf(clock / 1.1, 0.0, 1.0)
			heat = move_toward(heat, 0.0, dt * 1.6)
			if clock - dt < 0.35 and clock >= 0.35:
				Sfx.play("sea_out")
			water.sheet.position.y = lerpf(LEVEL, 0.02, k)
			water.m.set_shader_parameter("gone", k)
			bow_m.set_shader_parameter("k", 0.0)
			if hull.visible:
				ship.global_position.y -= dt * (3.0 + 8.0 * k)
			if k >= 1.0:
				queue_free()
	_look(dt)

func _rammed() -> void:
	unmark()
	go("burn")
	rest = Vector3(ship.global_position.x, 0, ship.global_position.z)
	Sfx.play("ship_crash")
	Sfx.play("water_splash")
	war.shake = maxf(war.shake, 0.8)
	var at := pt + Vector3(0, 0.3, 0)
	Bits3D.ring(world, at, FOAM, 6.5, 0.6)
	Bits3D.sparks(world, at + Vector3(0, 0.6, 0), Vector3.UP, FOAM, 30, 8.0)
	_planks(pt + Vector3(0, 1.4, 0) - dir * 0.6, 14, 1.0)
	water.splash(pt, 22)
	water.crown(pt, 3.4)
	for i in 3:
		water.ripple(pt, 1.6 - 0.3 * i)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))
	f.fury = float(u["fury"])

func _burn(dt: float) -> void:
	_place(1.0, 1.0, smoothstep(0.0, 0.35, clock))
	bow_m.set_shader_parameter("k", 1.15 * (1.0 - smoothstep(0.0, 0.4, clock)))
	if clock > 0.25 and heat <= 0.0:
		Sfx.play("fire_catch")
		burn_snd = Blaze3D.hum(self)
	creak -= dt
	if creak <= 0.0:
		creak = randf_range(1.3, 2.1)
		if clock > 0.8 and clock < BURN - 0.6:
			Sfx.play("ship_creak")
	heat = move_toward(heat, 1.0 if clock > 0.25 else 0.0, dt * 1.8)
	wood.albedo_color = Color(1, 1, 1, wood.albedo_color.a).lerp(Color(0.62, 0.5, 0.44, wood.albedo_color.a), heat * clampf(clock / BURN, 0.0, 1.0))
	_bar(dt)
	var left := BURN - clock
	if left < WARN:
		mark(rest + dir * 1.0 + Vector3(0, LEVEL + 0.05, 0), BLAST, 1.0 - left / WARN)
		fire_m.set_shader_parameter("k", heat * (1.0 + 0.35 * (1.0 - left / WARN)))
	if left <= 0.0:
		_blown()

func _blown() -> void:
	unmark()
	f.fury = 1.0
	var at := rest + Vector3(0, 1.2, 0)
	Sfx.play("ship_blast")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.7)
	Bits3D.shell(world, at, FIRE, 5.2, 0.45)
	Bits3D.shell(world, at, Color(1.0, 0.85, 0.4), 3.4, 0.35)
	Bits3D.ring(world, rest + Vector3(0, LEVEL + 0.1, 0), FIRE, 8.0, 0.6)
	Bits3D.sparks(world, at, Vector3.UP, FIRE, 40, 10.0)
	Bits3D.flash(world, at, FIRE, 9.0, 0.5)
	_planks(at, 26, 1.5)
	Blaze3D.fireball(world, at)
	hull.visible = false
	war._volley_hits(f, rest + dir * 1.0, BLAST, float(u["blast"]), 0.0)
	go("leave")

## The hull bars the way; who leans on her fire burns (the opponent only).
func _bar(dt: float) -> void:
	beat -= dt
	var side := Vector3(dir.z, 0, -dir.x)
	for who: Fighter3D in [f, f.foe]:
		var p := who.holder.global_position
		var d := Vector3(p.x - rest.x, 0, p.z - rest.z)
		var x := d.dot(side)
		var z := d.dot(dir)
		var wide := HALF.x * sqrt(maxf(0.0, 1.0 - pow(z / (HALF.y + 0.35), 2.0))) + 0.35
		if absf(z) > HALF.y + 0.35 or absf(x) > wide + 0.5:
			continue
		if absf(x) < wide and not who.downed():
			# out by the nearer way: along the side, or past the bow
			var by := side * signf(x if x != 0.0 else 1.0) if absf(x) > 0.5 or z < HALF.y * 0.7 else dir
			who.holder.global_position += by * minf(dt * 6.0, wide - absf(x) + 0.05)
		if who == f.foe and beat <= 0.0 and heat > 0.5 and not who.downed():
			beat = BEAT
			Sfx.play("fire")
			war._volley_poison(f)

## What every picture needs: fighters' rings on the water, fire, light, and a ship that
## fades while she stands between the camera and the fighters.
func _look(dt: float) -> void:
	var a := at_me()
	var b := at_foe()
	water.wade(dt)
	if burn_snd != null:
		burn_snd.volume_db = lerpf(-40.0, -5.0, sqrt(clampf(heat, 0.0, 1.0)))
	var s := ship.global_position
	var shown := ship.visible and hull.visible and s.y > -4.0
	water.m.set_shader_parameter("ship", Vector4(s.x if shown else 99.0, s.z if shown else 99.0, dir.x, dir.z))
	water.m.set_shader_parameter("afire", heat)
	var want := 1.0
	if war.cam != null:
		var eye: Vector3 = war.cam.global_position
		var side := Vector3(dir.z, 0, -dir.x)
		for i in 9:
			var q := eye.lerp((a if own else b) + Vector3(0, 1.0, 0), i / 9.0) - s
			if absf(q.dot(side)) < HALF.x + 0.7 and absf(q.dot(dir)) < HALF.y + 0.5 and q.y < 7.0:
				want = 0.16
				break
	see = move_toward(see, want, dt * 5.0)
	bow.visible = see > 0.6
	wood.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if see > 0.98 else BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	wood.albedo_color.a = see
	var open := heat * smoothstep(0.4, 1.0, see)
	fires.visible = open > 0.02
	smoke.visible = fires.visible
	embers.visible = fires.visible
	haze.visible = fires.visible
	ember_m.set_shader_parameter("k", open)
	haze_m.set_shader_parameter("k", open)
	char_m.set_shader_parameter("see", see)
	char_m.set_shader_parameter("k", clampf(clock / BURN, 0.0, 1.0) * 0.62 + 0.12 * heat if phase == "burn" else 0.0)
	if phase == "leave" and not hull.visible:
		# the last blaze leaps up, then dies
		fire_m.set_shader_parameter("k", (1.35 + 0.9 * smoothstep(0.0, 0.12, clock)) * (1.0 - smoothstep(0.12, 0.6, clock)))
	elif phase != "burn" or clock < BURN - WARN:
		fire_m.set_shader_parameter("k", open)
	smoke_m.set_shader_parameter("k", open)
	light.light_energy = heat * (2.6 + 0.5 * sin(clock * 17.0) + 0.3 * sin(clock * 29.0))


## Is this place under water now?
func wet(p: Vector3) -> bool:
	if phase == "leave" and clock > 0.7:
		return false
	var d := Vector2(p.x, p.z) - Vector2(global_position.x, global_position.z)
	var run := d.dot(Vector2(dir.x, dir.z)) / SEA
	return phase != "come" or run < lerpf(-1.15, 1.25, clampf(clock / show_t, 0.0, 1.0)) - 0.04

func _spray(at: Vector3, dt: float, wide: float) -> void:
	spray -= dt
	if spray > 0.0:
		return
	spray = 0.07
	var side := Vector3(dir.z, 0, -dir.x) * (1.0 if randf() < 0.5 else -1.0)
	water.drop(Vector3(at.x, LEVEL, at.z) + side * randf() * wide, side * randf_range(1.0, 3.0) + Vector3(0, randf_range(3.0, 5.5), 0) + dir * 2.0, randf_range(0.06, 0.17))

static var _wood_m: StandardMaterial3D
func _planks(at: Vector3, n: int, power: float) -> void:
	if _wood_m == null:
		_wood_m = StandardMaterial3D.new()
		_wood_m.albedo_color = Color(0.36, 0.2, 0.1)
		_wood_m.roughness = 0.9
	for i in (n / 2 if Bits3D.lite else n):
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.14, 0.3), 0.07, randf_range(0.6, 1.5))
		var a := randf() * TAU
		var v := Vector3(sin(a), 0, cos(a)) * randf_range(2.0, 5.5) * power + Vector3(0, randf_range(4.0, 8.0) * power, 0)
		Blaze3D.throw(world, bm, _wood_m, at + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.8), randf_range(-0.8, 0.8)), v, true)


func _exit_tree() -> void:
	if f != null:
		f.fury = 1.0
