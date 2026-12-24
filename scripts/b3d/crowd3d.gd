class_name Crowd3D
extends RefCounted
## The people on the arena's seats: many small low-poly figures drawn as one
## object (a MultiMesh), so a full house costs a phone almost nothing. They
## sway where they sit, and jump with their arms up when `cheer` rises (a heavy
## blow, the end of the duel). Stand-in figures built in code until Yahya's own
## spectator model arrives.

const SHADER := "
shader_type spatial;
render_mode cull_disabled;
uniform float cheer = 0.0;
const vec3 SKIN = vec3(0.86, 0.66, 0.5);
varying float part;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.283;
	part = UV.y;
	// everyone sways a little; a cheer lifts them off the seat, each in his own time
	float mood = clamp(cheer * (0.55 + INSTANCE_CUSTOM.y), 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.3 + ph) * 0.03 * VERTEX.y;
	VERTEX.y += abs(sin(TIME * (6.0 + INSTANCE_CUSTOM.y * 3.0) + ph)) * 0.3 * mood;
	if (UV.x > 0.5) {
		// arms: down at his sides, thrown up when he cheers
		VERTEX.y += (0.42 + 0.08 * sin(TIME * 11.0 + ph)) * mood;
	}
}
void fragment() {
	ALBEDO = mix(COLOR.rgb, SKIN * (0.75 + 0.25 * COLOR.r), part);
	ROUGHNESS = 1.0;
}
"

const TUNICS := [Color("#b9382f"), Color("#d9a441"), Color("#e8dcc0"), Color("#3f6f8f"), Color("#7a4a2a"), Color("#5c7d46"), Color("#8c4f7a"), Color("#c96f2e")]

static func _box(st: SurfaceTool, c: Vector3, s: Vector3, uv: Vector2) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
	]
	for f in faces:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv)
			st.add_vertex(c + Vector3(f[i]) * h)

## One seated spectator, about 0.95 m from seat to crown: body, head, two arms.
## UV.x marks the arms, UV.y the skin.
static func figure() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.33, 0), Vector3(0.44, 0.66, 0.3), Vector2(0, 0))
	_box(st, Vector3(0, 0.81, 0), Vector3(0.26, 0.28, 0.26), Vector2(0, 1))
	_box(st, Vector3(-0.29, 0.4, 0), Vector3(0.11, 0.46, 0.13), Vector2(1, 0))
	_box(st, Vector3(0.29, 0.4, 0), Vector3(0.11, 0.46, 0.13), Vector2(1, 0))
	st.generate_normals()
	return st.commit()

## Fills rows of seats. Each row: {"r": radius, "y": seat height}. `gap` metres
## between neighbours, `full` the share of seats taken. Returns the material
## (set its "cheer" 0..1) or null.
static func build(into: Node3D, rows: Array, gap := 0.95, full := 0.78) -> ShaderMaterial:
	if into == null or rows.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	var spots: Array = []
	for row in rows:
		var r := float(row["r"])
		var n := int(TAU * r / gap)
		for i in n:
			if rng.randf() > full:
				continue
			var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / n
			spots.append([a, r, float(row["y"])])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = figure()
	mm.instance_count = spots.size()
	for i in spots.size():
		var a: float = spots[i][0]
		var at := Vector3(sin(a) * spots[i][1], spots[i][2], -cos(a) * spots[i][1])
		var k := rng.randf_range(0.9, 1.12)
		# he faces the middle of the arena
		var b := Basis(Vector3.UP, atan2(-at.x, -at.z)).scaled(Vector3(k, k, k))
		mm.set_instance_transform(i, Transform3D(b, at))
		var c: Color = TUNICS[rng.randi() % TUNICS.size()]
		mm.set_instance_color(i, c.darkened(rng.randf_range(0.0, 0.25)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 2.0
	into.add_child(node)
	return mat
