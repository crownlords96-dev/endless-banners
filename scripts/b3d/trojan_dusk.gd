class_name TrojanDusk
extends Node3D
## The last two minutes (Yahya approved it on Jan 2 2027): the sun goes down red, drums beat under
## the field, and the fires along the roads are lit one after another.

const FROM := 120.0
const FADE := 16.0
const FLAME := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying float h;
varying float lit;
void vertex() {
	float s = INSTANCE_CUSTOM.x;
	lit = INSTANCE_CUSTOM.y;
	h = UV.y;                       // along the tongue, 0 in the coals
	float w = TIME * (4.2 + UV.x * 1.6) + s * 40.0 + UV.x * 6.3;
	VERTEX.x += (sin(w + h * 4.0) * 0.10 + sin(w * 1.9 + h * 7.0) * 0.05) * h;
	VERTEX.z += (cos(w * 0.9 + h * 5.0) * 0.09) * h;
	VERTEX.y *= 0.86 + 0.14 * sin(w * 1.3) + 0.07 * sin(w * 2.9);
	VERTEX *= lit;
}
void fragment() {
	// gold in the heart, orange on the rims and the tips, as in Yahya's picture
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c = mix(vec3(1.0, 0.90, 0.48), vec3(1.0, 0.63, 0.16), smoothstep(0.18, 0.68, h + rim * 0.30));
	c = mix(c, vec3(0.98, 0.50, 0.13), smoothstep(0.55, 1.05, h + rim * 0.30));
	ALBEDO = pow(c, vec3(2.2)) * 1.3;
}"
const POOL := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying float lit;
varying float s;
void vertex() { lit = INSTANCE_CUSTOM.y; s = INSTANCE_CUSTOM.x; }
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float f = 0.86 + 0.14 * sin(TIME * 9.0 + s * 40.0) * sin(TIME * 5.3 + s * 17.0);
	ALBEDO = vec3(0.50, 0.20, 0.05) * pow(max(0.0, 1.0 - d), 1.7) * f * lit;
}"

var k := 0.0                   # 0 the afternoon, 1 the dusk
var spots: Array[Vector2] = []
var flames: MultiMesh
var pools: MultiMesh
var drum: AudioStreamPlayer
var env: Environment
var sun: DirectionalLight3D
var dome: ShaderMaterial
var was := {}

func setup(world: Node3D) -> void:
	world.add_child(self)
	env = world.get_meta("env")
	sun = world.get_meta("sun")
	dome = world.get_meta("dome")
	was = {"back": env.background_color, "amb": env.ambient_light_color, "amb_e": env.ambient_light_energy, "fog": env.fog_light_color, "fog_d": env.fog_density, "sun": sun.light_color, "sun_e": sun.light_energy, "turn": sun.rotation_degrees.x}
	_place()
	flames = many(self, flame(), FLAME, spots.size())
	var pl := PlaneMesh.new()
	pl.size = Vector2(13, 13)
	pools = many(self, pl, POOL, spots.size())
	for i in spots.size():
		var s := 0.85 + fposmod(i * 0.37, 0.4)
		flames.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(spots[i].x, 1.2, spots[i].y)))
		pools.set_instance_transform(i, Transform3D(Basis(), Vector3(spots[i].x, 0.16, spots[i].y)))
	for mi in get_children():
		if mi is MultiMeshInstance3D and mi.multimesh in [flames, pools]:
			mi.visible = false
	_light()
	drum = AudioStreamPlayer.new()
	var st: AudioStream = load("res://assets/sfx/trojan_drums.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	drum.stream = st
	drum.volume_db = -60
	add_child(drum)

## Five bent tongues of fire, each a solid round body that runs to a point.
static func flame() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tongues := [[0.0, 0.0, 1.25, 0.24, 0.10], [0.17, 0.07, 0.86, 0.17, -0.16], [-0.18, 0.05, 0.98, 0.17, 0.15], [0.04, -0.18, 0.74, 0.16, 0.14], [-0.05, 0.19, 0.66, 0.16, -0.13], [0.26, -0.10, 0.48, 0.11, 0.12], [-0.27, -0.09, 0.44, 0.11, -0.10]]
	for k in tongues.size():
		var g: Array = tongues[k]
		var rings := 7
		for i in rings:
			for j in 7:
				for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					var u := float(c[0]) / rings
					var a := TAU * float(c[1]) / 7.0
					var r := float(g[3]) * 1.55 * pow(u + 0.10, 0.35) * pow(1.0 - u, 0.85)
					st.set_normal(Vector3(cos(a), 0.35, sin(a)).normalized())
					st.set_uv(Vector2(k / 7.0, u * (0.55 + 0.45 * float(g[2]) / 1.25)))
					st.add_vertex(Vector3(float(g[0]) + sin(u * 4.6) * float(g[4]) * 0.8 + cos(a) * r, u * float(g[2]), float(g[1]) + cos(u * 3.4) * float(g[4]) * 0.5 + sin(a) * r))
	return st.commit()

static func many(into: Node3D, mesh: Mesh, code: String, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	return mm

## Cold fire bowls beside the three roads, the same on both halves.
func _place() -> void:
	for key in ["C>J0", "C>N", "C>S", "N>J0", "S>J0", "J0>N", "J0>S"]:
		if not TrojanMap.roads.has(key):
			continue
		var line: PackedVector2Array = TrojanMap.roads[key]
		var l := TrojanMap.length(line)
		var d := 9.0
		var side := 1.0
		while d < l - 5.0:
			var a := TrojanMap.at(line, d)
			var n := (TrojanMap.at(line, d + 1.0) - a).normalized().orthogonal()
			for m: float in [side, -side]:
				var p := a + n * m * 5.2
				if _free(p):
					spots.append(p)
					spots.append(Vector2(-p.x, p.y))
					break
			side = -side
			d += 15.0
	var at: Array[Transform3D] = []
	for p in spots:
		at.append(Transform3D(Basis(), Vector3(p.x, 0, p.y)))
		TrojanMap.blocks.append([p, 0.5])
	TrojanMap.crowd_of("brazier", at, self)

func _free(p: Vector2) -> bool:
	if TrojanLayout.BUSHES.any(func(b): return p.distance_to(b) < 3.4):      # no fire in the leaves
		return false
	if absf(p.x) > 78.0 or absf(p.x) < 4.0 or absf(p.y) > 50.0 or TrojanMap.near_road(p) < 4.4 or TrojanMap.height(p) > 0.05:
		return false
	for e in [Vector2.ZERO, Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
		if TrojanMap.in_river(p + e) or TrojanMap.on_bridge(p + e):
			return false
	for b: Array in TrojanMap.blocks:
		if (b[0] as Vector2).distance_to(p) < float(b[1]) + 1.7:
			return false
	for list in [TrojanMap.RUNES, TrojanMap.RACKS, TrojanMap.TOWERS]:
		for c: Vector2 in list:
			if c.distance_to(p) < 7.0:
				return false
	for c in spots:
		if c.distance_to(p) < 9.0:
			return false
	return true

func _light() -> void:
	for i in spots.size():
		# from the middle outward, one after another
		var on := clampf(k * 2.6 - absf(spots[i].x) / 78.0 * 1.4, 0.0, 1.0)
		var c := Color(fposmod(i * 0.618, 1.0), on, 0, 0)
		flames.set_instance_custom_data(i, c)
		pools.set_instance_custom_data(i, c)

func tick(dt: float, clock: float, live: bool, sound: bool) -> void:
	var to := 1.0 if clock <= FROM else 0.0
	if k != to:
		k = move_toward(k, to, dt / FADE)
		var e := smoothstep(0.0, 1.0, k)
		for mi in get_children():
			if mi is MultiMeshInstance3D and mi.multimesh in [flames, pools]:
				mi.visible = k > 0.0
		env.background_color = (was["back"] as Color).lerp(Color("#b0705c"), e)
		env.ambient_light_color = (was["amb"] as Color).lerp(Color("#8a8cc0"), e)
		env.ambient_light_energy = lerpf(was["amb_e"], 0.6, e)
		env.fog_light_color = (was["fog"] as Color).lerp(Color("#a87880"), e)
		env.fog_density = lerpf(was["fog_d"], 0.0030, e)
		sun.light_color = (was["sun"] as Color).lerp(Color("#ffa468"), e)
		sun.light_energy = lerpf(was["sun_e"], 0.9, e)
		sun.rotation_degrees.x = lerpf(was["turn"], -15.0, e)
		dome.set_shader_parameter("late", e)
		_light()
	var loud := k > 0.0 and live and sound
	if loud and not drum.playing:
		drum.play()
	drum.volume_db = move_toward(drum.volume_db, -7.0 if loud else -60.0, dt * 14.0)
	if not loud and drum.playing and drum.volume_db <= -59.0:
		drum.stop()
	drum.pitch_scale = 1.0 if clock > 30.0 else 1.18       # the last half minute hurries
