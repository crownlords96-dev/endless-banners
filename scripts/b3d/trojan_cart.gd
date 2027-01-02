class_name TrojanCart
extends Node3D
## What lives round the cart of the Trojan Horse (Yahya, Jan 2 2027): the ring nobody may step over,
## the wheel marks and grit it leaves on the road (no two alike), and its own sounds.

const FRONT := 4.2            # the ring is a long round: its axis runs from behind the cart
const REAR := -1.6            # to the yoke in front of it
const WIDE := 2.6             # and no body comes nearer to that axis than this
const MARKS := 300
const STAY := 45.0            # how long a wheel mark lasts
const GRIT := 48

var horse: TrojanHorse
var ring: MeshInstance3D
var mat: ShaderMaterial
var hits: Array[Vector4] = []
var col := Color("#d2fff0")
var marks: MultiMesh
var mark_mat: ShaderMaterial
var mark_i := 0
var since := [0.0, 0.0]
var was := Vector2.ZERO
var now := 0.0
var grit: MultiMesh
var bits: Array = []          # [position, speed, axis, angle, spin, size, life]
var sand: CPUParticles3D
var next_grit := 0.0
var roll: AudioStreamPlayer
var creak: AudioStreamPlayer
var creaks: Array = []
var next_creak := 1.0

## How far a point is from the cart's axis.
static func gap(p: Vector2, at: Vector2, turn: float) -> float:
	var ax := Vector2(sin(turn), cos(turn))
	return (p - at - ax * clampf((p - at).dot(ax), REAR, FRONT)).length()

## The same point, outside the ring; `more` for a body that lies down.
static func outside(p: Vector2, at: Vector2, turn: float, more := 0.0) -> Vector2:
	var ax := Vector2(sin(turn), cos(turn))
	var on := at + ax * clampf((p - at).dot(ax), REAR, FRONT)
	var v := p - on
	if v.length() >= WIDE + more:
		return p
	return on + (v.normalized() if v.length() > 0.01 else ax.orthogonal()) * (WIDE + more)

func setup(h: TrojanHorse, world: Node3D) -> void:
	horse = h
	h.add_child(self)
	_ring()
	_marks(world)
	_grit(world)
	roll = AudioStreamPlayer.new()
	var st: AudioStream = load("res://assets/sfx/trojan_wheels.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	roll.stream = st
	roll.volume_db = -80
	add_child(roll)
	creak = AudioStreamPlayer.new()
	add_child(creak)
	for i in 3:
		creaks.append(load("res://assets/sfx/trojan_creak_%d.ogg" % (i + 1)))

# ---------------------------------------------------------------- the ring

func _edge(k: float, r: float) -> Vector3:
	# k 0..1 once round the long round
	var half := PI * r
	var side := FRONT - REAR
	var d := k * (half + side) * 2.0
	if d < half:
		var a := d / r
		return Vector3(cos(a) * r, 0, FRONT + sin(a) * r)
	d -= half
	if d < side:
		return Vector3(-r, 0, FRONT - d)
	d -= side
	if d < half:
		var a := PI + d / r
		return Vector3(cos(a) * r, 0, REAR + sin(a) * r)
	return Vector3(r, 0, REAR + d - half)

func _ring() -> void:
	const N := 96
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := WIDE - 0.3
	# UV.x round the ring in steps, UV.y up the wall; UV2.x 1 on the solid rail on the ground
	var wall := [[0.0, 0.0], [0.0, 1.05]]
	var rail := [[-0.07, 0.02], [-0.04, 0.12], [0.04, 0.12], [0.07, 0.02]]
	for part in 2:
		var prof: Array = wall if part == 0 else rail
		for i in N:
			for j in prof.size() - 1:
				var q := []
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var pr: Array = prof[j + int(c.y)]
					var e := _edge((i + c.x) / N, r + float(pr[0]))
					q.append([e + Vector3(0, pr[1], 0), Vector2(i + c.x, float(j) + c.y)])
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_uv(q[k][1])
					st.set_uv2(Vector2(part, 0))
					st.add_vertex(q[k][0])
	ring = MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 0.4;
uniform vec4 hits[6];
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float near = 0.0;
	for (int i = 0; i < 6; i++) {
		float age = hits[i].w;
		if (age < 1.0) {
			float d = distance(p.xz, hits[i].xz);
			near += (1.0 - age) * (smoothstep(1.3, 0.0, d) + 0.8 * smoothstep(0.35, 0.0, abs(d - age * 3.2)));
		}
	}
	vec3 c = tint.rgb;
	float a;
	if (UV2.x > 0.5) {
		// the rail: links of light that walk round it
		float k = fract(UV.x / 4.0 - TIME * 0.35);
		float link = step(0.14, k);
		c *= 0.45 + 0.75 * link * (0.55 + 0.45 * power) + near;
		a = 0.95;
	} else {
		// the wall: slanting bands, strong at the foot, gone at the top
		float up = UV.y;
		float band = smoothstep(0.35, 0.5, abs(fract(UV.x / 3.0 + up * 0.55 - TIME * 0.18) - 0.5) + 0.06);
		float foot = pow(1.0 - up, 1.7);
		a = foot * (0.16 + 0.30 * band) * (0.35 + 0.65 * power) + near * (1.0 - up) * 0.75;
		c = mix(c, vec3(1.0, 0.97, 0.88), clamp(near * 0.6, 0.0, 0.8));
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 0.95);
}"
	mat = ShaderMaterial.new()
	mat.shader = s
	ring.material_override = mat
	add_child(ring)
	for i in 6:
		hits.append(Vector4(0, 0, 0, 2))

## Somebody leans on the ring here.
func touch(at: Vector2) -> void:
	var l := (at - horse.flat()).rotated(horse.rotation.y)
	var old := 0
	for i in hits.size():
		if hits[i].w < 0.3 and Vector2(hits[i].x, hits[i].z).distance_to(l) < 0.9:
			return
		if hits[i].w > hits[old].w:
			old = i
	hits[old] = Vector4(l.x, 0, l.y, 0.0)

# ---------------------------------------------------------------- marks on the road

func _marks(world: Node3D) -> void:
	marks = MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_custom_data = true
	var b := PlaneMesh.new()
	b.size = Vector2.ONE
	marks.mesh = b
	marks.instance_count = MARKS
	for i in MARKS:
		marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float now = 0.0;
varying vec4 d;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = smoothstep(0.0, 1.0, fract(v)); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { d = INSTANCE_CUSTOM; }
void fragment() {
	// a print pressed into the dust: torn edges, each from its own seed
	vec2 u = UV * 2.0 - 1.0;
	float r = n(UV * vec2(3.0, 5.0) + d.y * 91.0);
	float edge = 1.0 - max(smoothstep(0.35 + r * 0.45, 0.62 + r * 0.45, abs(u.x)), smoothstep(0.45 + r * 0.5, 0.75 + r * 0.5, abs(u.y)));
	float tread = d.z > 0.5 ? 0.55 + 0.45 * smoothstep(0.15, 0.4, abs(fract(UV.y * 3.0 + u.x * d.w) - 0.5)) : 0.75 + 0.25 * r;
	float age = clamp((now - d.x) / 45.0, 0.0, 1.0);
	ALBEDO = mix(vec3(0.16, 0.085, 0.035), vec3(0.3, 0.18, 0.08), r);
	ALPHA = edge * tread * (1.0 - age * age) * 0.62;
}"
	mark_mat = ShaderMaterial.new()
	mark_mat.shader = s
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = marks
	mi.material_override = mark_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-110, -2, -60), Vector3(220, 5, 120))
	world.add_child(mi)

func _print_mark(w: int, way: float) -> void:
	var at := horse.to_global(Vector3(horse.wheels[w].position.x, 0.02, horse.wheels[w].position.z))
	if TrojanMap.in_river(Vector2(at.x, at.z)) and not TrojanMap.on_bridge(Vector2(at.x, at.z)):
		return
	at += Vector3(randf_range(-0.05, 0.05), 0.012 + randf() * 0.01, randf_range(-0.05, 0.05))
	var b := Basis.from_euler(Vector3(0, way + randf_range(-0.13, 0.13), 0)) * Basis.from_scale(Vector3(randf_range(0.26, 0.5), 1, randf_range(0.35, 0.95)))
	marks.set_instance_transform(mark_i, Transform3D(b, at))
	marks.set_instance_custom_data(mark_i, Color(now - randf() * 12.0, randf(), randf(), randf_range(-1.2, 1.2)))
	mark_i = (mark_i + 1) % MARKS

# ---------------------------------------------------------------- grit off the wheels

func _grit(world: Node3D) -> void:
	# one chipped pebble, never the same size, turn or flight
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(0.5, -0.1, 0.1), Vector3(-0.35, 0.05, 0.45), Vector3(-0.3, -0.15, -0.5), Vector3(0.05, 0.42, -0.05), Vector3(0.0, -0.38, 0.08)]
	for f in [[0, 3, 1], [1, 3, 2], [2, 3, 0], [0, 1, 4], [1, 2, 4], [2, 0, 4]]:
		for i in f:
			st.add_vertex(v[i])
	st.generate_normals()
	grit = MultiMesh.new()
	grit.transform_format = MultiMesh.TRANSFORM_3D
	grit.use_colors = true
	grit.mesh = st.commit()
	grit.instance_count = GRIT
	for i in GRIT:
		grit.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
		bits.append([Vector3.ZERO, Vector3.ZERO, Vector3.UP, 0.0, 0.0, 0.0, 0.0])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = grit
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-110, -2, -60), Vector3(220, 8, 120))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	# and the finest of it: grains that drift off low behind the wheels
	sand = CPUParticles3D.new()
	var g := BoxMesh.new()
	g.size = Vector3(0.05, 0.03, 0.05)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.material = gm
	sand.mesh = g
	sand.amount = 70
	sand.lifetime = 1.5
	sand.lifetime_randomness = 0.6
	sand.local_coords = false
	sand.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sand.emission_box_extents = Vector3(1.75, 0.05, 0.5)
	sand.position = Vector3(0, 0.12, -2.2)
	sand.direction = Vector3(0, 0.45, -1)
	sand.spread = 50
	sand.initial_velocity_min = 0.3
	sand.initial_velocity_max = 1.5
	sand.gravity = Vector3(0.3, -0.7, 0)
	sand.damping_min = 0.4
	sand.damping_max = 1.2
	sand.angle_max = 360
	sand.scale_amount_min = 0.4
	sand.scale_amount_max = 1.8
	var gr := Gradient.new()
	gr.set_color(0, Color(0.9, 0.74, 0.5, 0.85))
	gr.set_color(1, Color(0.95, 0.82, 0.6, 0.0))
	sand.color_ramp = gr
	sand.emitting = false
	add_child(sand)

func _throw() -> void:
	var w := randi() % 4
	var at := horse.wheels[w].global_position - Vector3(0, 0.66, 0)
	var back := -horse.global_basis.z * horse.going
	for n in randi_range(1, 3):
		for b: Array in bits:
			if float(b[6]) > 0.0:
				continue
			var side := horse.global_basis.x * (1.0 if horse.wheels[w].position.x > 0 else -1.0)
			b[0] = at + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
			b[1] = back * randf_range(-0.3, 1.4) + side * randf_range(-0.2, 1.3) + Vector3.UP * randf_range(0.7, 2.6)
			b[2] = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
			b[3] = randf() * TAU
			b[4] = randf_range(4.0, 16.0)
			b[5] = randf_range(0.05, 0.17) * (1.6 if randf() < 0.12 else 1.0)
			b[6] = randf_range(1.2, 3.5)
			var i := bits.find(b)
			grit.set_instance_color(i, Color(0.52, 0.36, 0.2).lerp(Color(0.74, 0.62, 0.42), randf()))
			break

# ---------------------------------------------------------------- every frame

func tick(dt: float, team: int, cam: Vector3, sound: bool) -> void:
	now += dt
	# the ring wears the colour of the side that drives
	var want: Color = Color("#d2fff0") if team < 0 else (Color("#5aa6ff") if team == 0 else Color("#ff6a50"))
	col = col.lerp(want, minf(1.0, dt * 4.0))
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("power", 0.45 if team < 0 else 0.6 + 0.4 * horse.moving)
	for i in hits.size():
		hits[i].w += dt * 1.9
	mat.set_shader_parameter("hits", hits)
	mark_mat.set_shader_parameter("now", now)
	var here := horse.flat()
	var step := was.distance_to(here)
	was = here
	var moving := step > 0.002 and step < 1.0
	sand.emitting = moving
	if moving:
		for w in 2:
			since[w] = float(since[w]) - step
			if float(since[w]) <= 0.0:
				since[w] = randf_range(0.28, 0.7)
				if randf() > 0.12:            # here and there the wheel finds hard ground
					_print_mark(w, horse.rotation.y)
		next_grit -= dt
		if next_grit <= 0.0:
			next_grit = randf_range(0.06, 0.45)
			_throw()
	for i in bits.size():
		var b: Array = bits[i]
		if float(b[6]) <= 0.0:
			continue
		b[6] = float(b[6]) - dt
		var v: Vector3 = b[1]
		var p: Vector3 = b[0]
		v.y -= 9.0 * dt
		p += v * dt
		if p.y < 0.03 and v.y < 0.0:
			p.y = 0.03
			v = Vector3(v.x * 0.45, -v.y * 0.3 if v.y < -0.8 else 0.0, v.z * 0.45)
			b[4] = float(b[4]) * 0.4
		b[0] = p
		b[1] = v
		b[3] = float(b[3]) + float(b[4]) * dt
		var k := float(b[5]) * clampf(float(b[6]) * 4.0, 0.001, 1.0)
		grit.set_instance_transform(i, Transform3D(Basis(b[2], b[3]).scaled(Vector3.ONE * k), p))
	_sounds(dt, moving, cam, sound)

func _sounds(dt: float, moving: bool, cam: Vector3, on: bool) -> void:
	var far := cam.distance_to(horse.global_position)
	var loud := clampf(1.0 - (far - 6.0) / 44.0, 0.0, 1.0)
	loud = loud * loud * (1.0 if on else 0.0)
	var v := db_to_linear(roll.volume_db)
	v = move_toward(v, loud * 0.5 * (horse.moving if moving else 0.0), dt * 0.8)
	roll.volume_db = linear_to_db(maxf(v, 0.0001))
	if v > 0.003 and not roll.playing:
		roll.play(randf() * 4.0)
	elif v <= 0.003 and roll.playing:
		roll.stop()
	next_creak -= dt * (1.0 if moving else 0.12)
	if next_creak <= 0.0:
		next_creak = randf_range(0.9, 3.6)
		if loud > 0.01:
			creak.stream = creaks[randi() % creaks.size()]
			creak.pitch_scale = randf_range(0.78, 1.2)
			creak.volume_db = linear_to_db(loud * randf_range(0.25, 0.6))
			creak.play()
