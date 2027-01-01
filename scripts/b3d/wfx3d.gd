class_name Wfx3D
extends RefCounted
## The player's weapon effect (Treasury "wfx_*": the shop, and the Battle Pass prizes of level
## 20 and 40) in the 3D battles: it paints the blade's trail and the hits in its own colours,
## and every cut that lands throws its own small solid pieces: petals, ice, embers...
## "aurora" (Northern Lights, season three) drifts from green to blue to violet and leaves
## little curtains of light standing where it struck.

## shape, how heavy it falls (minus = it rises), how fast it is thrown, how long it lives
const KIND := {
	"petals": ["petal", 1.6, 2.6, 1.3], "blossom": ["petal", 1.6, 2.6, 1.4], "feathers": ["petal", 1.2, 2.4, 1.3],
	"frost": ["crystal", 8.0, 3.6, 0.7], "aurora": ["curtain", 0.0, 0.0, 1.1],
	"spirit": ["shard", -1.6, 2.2, 0.9], "mist": ["shard", -1.2, 1.8, 1.0], "ember": ["shard", -1.8, 2.6, 0.9],
	"dunefury": ["shard", 6.0, 3.8, 0.6], "desert": ["shard", 6.0, 3.4, 0.6], "molten": ["shard", 9.0, 4.4, 0.6],
	# season four: the fifth is its bright handful, another shape with its own flight
	"coldriver": ["crystal", 7.0, 4.0, 0.7, ["gust", 0.3, 3.0, 0.95]],
	"desertnight": ["shard", 4.5, 3.6, 0.8, ["star", -0.7, 1.7, 1.5]],
}
const AURORA := [Color(0.25, 1.0, 0.55), Color(0.2, 0.85, 1.0), Color(0.62, 0.4, 1.0)]
const CURTAIN := "shader_type spatial;\nrender_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float k = 0.0;\nuniform float seed = 0.0;\nuniform vec3 low : source_color = vec3(0.25, 1.0, 0.55);\nuniform vec3 high : source_color = vec3(0.62, 0.4, 1.0);\nvoid vertex() {\n\tfloat a = VERTEX.x * 5.0 + seed + TIME * 2.2;\n\tVERTEX.z += sin(a) * 0.10 + sin(a * 2.3 + 1.0) * 0.04;\n\tVERTEX.y *= 0.35 + 0.65 * smoothstep(0.0, 0.35, k);\n}\nvoid fragment() {\n\tfloat ray = 0.55 + 0.45 * sin(UV.x * 34.0 + seed * 3.0 + TIME * 3.0) * sin(UV.x * 13.0 - TIME * 1.7);\n\tfloat up = 1.0 - UV.y;\n\tfloat a = smoothstep(0.0, 0.10, up) * pow(1.0 - up, 1.3);\n\ta *= smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);\n\ta *= smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.45, 1.0, k));\n\tALBEDO = mix(low, high, smoothstep(0.1, 0.8, up)) * (0.75 + 0.6 * ray);\n\tALPHA = clamp(a * (0.45 + 0.55 * ray) * 1.25, 0.0, 0.92);\n}\n"
static var _curtain: Shader
static var dev := ""
static var _mesh := {}

## The effect the player chose and owns, "" = none (then the commander's own colours stay).
static func mine() -> String:
	if dev != "":
		return dev
	if Data.S == null:
		return ""
	var id := String(Data.S.get("wfx", ""))
	return id if Treasury.EFFECTS.has(id) and Treasury.owns("wfx_" + id) else ""

static func wear(f: Fighter3D, id: String) -> void:
	if Treasury.EFFECTS.has(id):
		f.holder.set_meta("wfx", id)

static func of(f: Fighter3D) -> String:
	return String(f.holder.get_meta("wfx")) if f.holder.has_meta("wfx") else ""

## [main, dark, third], as Bits3D and Sign3D take a commander's palette.
static func pal(id: String) -> Array[Color]:
	var c := Treasury.fx_pal(id)
	return [c[2], c[3], c[1]]

## Now's colour of the northern lights.
static func aurora(t: float) -> Color:
	var k := fposmod(t * 0.45, 3.0)
	return (AURORA[int(k)] as Color).lerp(AURORA[(int(k) + 1) % 3], smoothstep(0.2, 0.8, fposmod(k, 1.0)))

## Each frame, from SwordTrail3D.tick: only the northern lights change their colour.
static func tick(f: Fighter3D) -> void:
	if of(f) != "aurora":
		return
	var t := Time.get_ticks_msec() * 0.001
	var c := aurora(t)
	f.holder.set_meta("trail_color", c)
	f.holder.set_meta("fx_pal", [c, aurora(t + 1.6).darkened(0.35), aurora(t + 3.2).lightened(0.3)] as Array[Color])
	if f.glow_mat != null:
		f.glow_mat.set_shader_parameter("col", c)
	if f.holder.has_meta("trails"):
		for tr in f.holder.get_meta("trails"):
			if is_instance_valid(tr):
				SwordTrail3D.paint(tr, c)

## A cut landed at `at`; `way` is the way the blade was moving.
static func burst(into: Node3D, f: Fighter3D, at: Vector3, way: Vector3, big := 1.0) -> void:
	var id := of(f)
	if id == "":
		return
	var kind: Array = KIND.get(id, ["shard", 5.0, 3.6, 0.6])
	if String(kind[0]) == "curtain":
		_curtains(into, at, way, big, float(kind[3]))
		return
	var c := Treasury.fx_pal(id)
	var n := int((5 if Bits3D.lite else 9) * big)
	var base := kind
	for i in 2:   # a bright handful and a dark one
		kind = base[4] if i == 0 and base.size() > 4 else base
		var m := Bits3D._hot_mat(c[2] if i == 0 else c[3], c[1] if i == 0 else c[2], 0.0)
		m.set_shader_parameter("glow", 1.15)
		var p := CPUParticles3D.new()
		p.mesh = _shape(String(kind[0]))
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = maxi(3, n)
		p.lifetime = float(kind[3])
		p.direction = (way.normalized() + Vector3.UP * 0.7).normalized()
		p.spread = 62.0
		p.initial_velocity_min = float(kind[2]) * 0.45
		p.initial_velocity_max = float(kind[2])
		p.gravity = Vector3(0, -float(kind[1]), 0)
		p.damping_min = 0.8
		p.damping_max = 1.8
		p.particle_flag_align_y = true
		p.scale_amount_min = 1.2 * big
		p.scale_amount_max = 2.1 * big
		var cu := Curve.new()
		cu.add_point(Vector2(0.0, 0.5))
		cu.add_point(Vector2(0.15, 1.0))
		cu.add_point(Vector2(0.65, 0.9))
		cu.add_point(Vector2(1.0, 0.0))
		p.scale_amount_curve = cu
		p.position = into.to_local(at) if into.is_inside_tree() else at   # before add_child, or it fires at the world's middle
		into.add_child(p)
		p.emitting = true
		into.get_tree().create_timer(p.lifetime * 1.3 + 0.2).timeout.connect(p.queue_free)

static func _shape(what: String) -> Mesh:
	if _mesh.has(what):
		return _mesh[what]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3):
		for v in [a, b, c]:
			st.add_vertex(v)
	if what == "petal":   # a small folded leaf, notched at its tip like a cherry petal
		var a := Vector3(0, -0.05, 0)
		var tip := Vector3(0, 0.04, 0.012)
		for s in [-1.0, 1.0]:
			var w := Vector3(0.032 * s, 0.005, -0.012)
			var t := Vector3(0.018 * s, 0.055, 0.0)
			tri.call(a, w, tip)
			tri.call(w, t, tip)
	elif what == "star":   # four long rays and a thick heart
		var ring := []
		for i in 8:
			var a := i * TAU / 8.0
			var far := (0.062 if i % 4 == 0 else 0.042) if i % 2 == 0 else 0.013
			ring.append(Vector3(sin(a) * far, cos(a) * far, 0))
		for i in 8:
			tri.call(ring[i], ring[(i + 1) % 8], Vector3(0, 0, 0.014))
			tri.call(ring[(i + 1) % 8], ring[i], Vector3(0, 0, -0.014))
	elif what == "gust":   # a curl of wind: a bent blade, thick in the middle, sharp at both ends
		var rows := []
		for i in 9:
			var k := i / 8.0
			var a := lerpf(-1.25, 1.25, k)
			var w := sin(k * PI) * 0.011
			var at := Vector3(cos(a) * 0.075 - 0.05, sin(a) * 0.12, 0)
			var out := Vector3(cos(a), sin(a) * 0.6, 0)
			rows.append([at - out * w, at + Vector3(0, 0, w * 0.7), at + out * w, at - Vector3(0, 0, w * 0.7)])
		for i in 8:
			for j in 4:
				tri.call(rows[i][j], rows[i + 1][j], rows[i][(j + 1) % 4])
				tri.call(rows[i][(j + 1) % 4], rows[i + 1][j], rows[i + 1][(j + 1) % 4])
	else:   # a long four-sided splinter; ice is fatter
		var r := 0.017 if what == "crystal" else 0.011
		var h := 0.075 if what == "crystal" else 0.055
		var ring := [Vector3(r, -h * 0.2, 0), Vector3(0, -h * 0.2, r), Vector3(-r, -h * 0.2, 0), Vector3(0, -h * 0.2, -r)]
		for i in 4:
			tri.call(ring[i], Vector3(0, h, 0), ring[(i + 1) % 4])
			tri.call(ring[(i + 1) % 4], Vector3(0, -h * 0.6, 0), ring[i])
	st.generate_normals()
	_mesh[what] = st.commit()
	return _mesh[what]

## Three small curtains of light that stand up out of the cut, wave, and go out.
static func _curtains(into: Node3D, at: Vector3, way: Vector3, big: float, life: float) -> void:
	if _curtain == null:
		_curtain = Shader.new()
		_curtain.code = CURTAIN
	if not _mesh.has("curtain"):
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(1.0, 1.0)
		pm.subdivide_width = 18
		pm.center_offset = Vector3(0, 0.5, 0)
		_mesh["curtain"] = pm
	var flat := Vector3(way.x, 0, way.z)
	var yaw := atan2(-flat.z, flat.x) if flat.length() > 0.05 else randf() * TAU
	for i in (2 if Bits3D.lite else 3):
		var m := ShaderMaterial.new()
		m.shader = _curtain
		m.set_shader_parameter("seed", randf() * 10.0)
		m.set_shader_parameter("low", AURORA[0] if i != 1 else AURORA[1])
		m.set_shader_parameter("high", AURORA[2] if i != 2 else AURORA[1])
		var mi := Bits3D._part(into, _mesh["curtain"], m)
		mi.global_position = at + Vector3(randf_range(-0.1, 0.1), -0.12 - 0.05 * i, randf_range(-0.1, 0.1))
		mi.rotation.y = yaw + (i - 1) * 0.55
		mi.scale = Vector3(0.75 + 0.2 * i, 0.7 + 0.15 * i, 1.0) * big
		var tw := mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 0.0, 1.0, life + 0.12 * i)
		tw.parallel().tween_property(mi, "position:y", mi.position.y + 0.3 * big, life + 0.12 * i)
		tw.tween_callback(mi.queue_free)
