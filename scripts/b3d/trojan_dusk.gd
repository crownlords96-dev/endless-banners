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
	h = clamp(VERTEX.y / 1.25, 0.0, 1.0);
	float w = TIME * 5.5 + s * 40.0;
	VERTEX.x += (sin(w + h * 5.0) * 0.16 + sin(w * 1.7 + h * 8.0) * 0.07) * h;
	VERTEX.z += (cos(w * 0.9 + h * 6.0) * 0.14) * h;
	VERTEX.y *= 0.82 + 0.2 * sin(w * 1.3) + 0.1 * sin(w * 2.9);
	VERTEX *= lit;
}
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c = mix(vec3(1.0, 0.86, 0.42), vec3(1.0, 0.42, 0.08), clamp(h * 0.9 + rim * 0.55, 0.0, 1.0));
	ALBEDO = pow(mix(c, vec3(0.85, 0.16, 0.04), smoothstep(0.62, 1.0, h)), vec3(2.2)) * 1.25;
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
	var fm := SphereMesh.new()
	fm.radius = 0.34
	fm.height = 0.68
	fm.radial_segments = 10
	fm.rings = 8
	var mesh := ArrayMesh.new()
	var arr := fm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size():             # a ball drawn up to a tongue
		var v := vs[i]
		var h := clampf(v.y / 0.68 + 0.5, 0.0, 1.0)
		vs[i] = Vector3(v.x * (1.0 - h * 0.55), pow(h, 1.35) * 1.25, v.z * (1.0 - h * 0.55))
	arr[Mesh.ARRAY_VERTEX] = vs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	flames = _many(mesh, FLAME)
	var pl := PlaneMesh.new()
	pl.size = Vector2(13, 13)
	pools = _many(pl, POOL)
	for i in spots.size():
		var s := 0.85 + fposmod(i * 0.37, 0.4)
		flames.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(spots[i].x, 1.62, spots[i].y)))
		pools.set_instance_transform(i, Transform3D(Basis(), Vector3(spots[i].x, 0.16, spots[i].y)))
	_light()
	drum = AudioStreamPlayer.new()
	var st: AudioStream = load("res://assets/sfx/trojan_drums.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	drum.stream = st
	drum.volume_db = -60
	add_child(drum)

func _many(mesh: Mesh, code: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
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
