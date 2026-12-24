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

## Where people can sit on one block of seats, read off the model itself: every
## spot lies on a real step (a level face of the mesh, below the roof). Points
## are in the block's own space. `gap_x`, `rows_z`: spacing along and across it.
static func seats(block: Node3D, gap_x: float, rows_z: Array, roof_y: float) -> Array:
	var tris: Array = []
	for mi in block.find_children("*", "MeshInstance3D", true, false) + ([block] if block is MeshInstance3D else []):
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != block:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var cnt := idx.size() if idx.size() > 0 else vs.size()
			for t in range(0, cnt - 2, 3):
				var a := xf * vs[idx[t] if idx.size() > 0 else t]
				var b := xf * vs[idx[t + 1] if idx.size() > 0 else t + 1]
				var c := xf * vs[idx[t + 2] if idx.size() > 0 else t + 2]
				var n := (b - a).cross(c - a)
				if n.length() > 0.0 and absf(n.normalized().y) > 0.9 and maxf(a.y, maxf(b.y, c.y)) < roof_y:
					tris.append([a, b, c])
	var box := AABB()
	var first := true
	for t in tris:
		for v in t:
			box = AABB(v, Vector3.ZERO) if first else box.expand(v)
			first = false
	var out: Array = []
	if tris.is_empty():
		return out
	var x := box.position.x + gap_x * 0.5
	while x < box.end.x - gap_x * 0.25:
		for z in rows_z:
			var best := -INF
			for t in tris:
				if Geometry2D.point_is_inside_triangle(Vector2(x, z), Vector2(t[0].x, t[0].z), Vector2(t[1].x, t[1].z), Vector2(t[2].x, t[2].z)):
					best = maxf(best, (t[0].y + t[1].y + t[2].y) / 3.0)
			if best > -INF:
				out.append(Vector3(x, best, float(z)))
		x += gap_x
	return out

## Seats people on the given world spots (each looks at the arena's middle);
## `full` is the share of seats taken. Returns the material (set its "cheer"
## 0..1) or null.
static func build(into: Node3D, places: Array, full := 0.8) -> ShaderMaterial:
	if into == null or places.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 96
	var spots: Array = []
	for at in places:
		if rng.randf() <= full:
			spots.append(at)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = figure()
	mm.instance_count = spots.size()
	for i in spots.size():
		var at: Vector3 = spots[i]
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
