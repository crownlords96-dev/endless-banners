class_name TrojanCover
extends Node3D
## The big bushes of the Trojan Horse field (Yahya, Jan 2 2027: "make them bigger, and the character
## vanishes when he goes in"). Whoever stands in one is gone for the other side: no body, no ring, no
## name, and the computer's men lose him. His own side still sees him, and the bush he himself stands in
## turns thin before his eyes. A blow he gives or takes shows him for a moment, and so does a foe who
## comes right up to him or into the same bush. Leaves fly and rustle as he goes in, moves and comes out.
## Models: tools/trojan_blender.py (thicket). Places: TrojanLayout.BUSHES.

const IN := 1.5               # he is inside when his middle is this near to the bush's
const OUT := 1.8              # and out again only beyond this, so the edge does not flicker
const SEEN_FOR := 2.0         # seconds he stays seen after a blow
const NOTICE := 2.4           # a foe this near finds him anyway
const SETTLE := 0.3           # seconds until the leaves close behind him
const THIN := 0.34            # how many of its leaves are left round the hero

var host: Trojan3D
var bushes := []              # {at, n, shake, thin, pivot}
var leaf: ArrayMesh
var leaf_mat: StandardMaterial3D
var calm := {}                # mesh -> its material while nothing happens
var heard := {}               # dev: what rustled
var torn: Array[Vector2] = []      # bushes a great blow has torn apart: nobody hides there any more

func setup(h: Trojan3D) -> void:
	host = h
	host.world.add_child(self)
	for u in host.units:
		u["bush"] = -1
		u["bush_t"] = 0.0
		u["shown"] = 0.0
		u["leaf_way"] = 0.0
		u["foot_way"] = 0.0
		u["foot_at"] = host.flat(u)
		u["bush_at"] = host.flat(u)
	leaf_mat = StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 1.0
	leaf = _leaf()
	for i in TrojanLayout.BUSHES.size():
		var p: Vector2 = TrojanLayout.BUSHES[i]
		var n: Node3D = (load(TrojanMap.DIR + "thicket_%d.glb" % (i / 2 % 2)) as PackedScene).instantiate()
		n.position = Vector3(p.x, TrojanMap.height(p), p.y)
		n.rotation.y = i * 2.4
		n.scale = Vector3(1, 1, 1) * (0.96 + 0.05 * (i / 2 % 4))
		add_child(n)
		var parts: Array = n.find_children("*", "MeshInstance3D", true, false)
		for m: MeshInstance3D in parts:
			m.material_override = null
			for k in m.mesh.get_surface_count():
				m.set_surface_override_material(k, _coat(0))
		bushes.append({"at": p, "n": n, "parts": parts, "shake": 0.0, "thin": 1.0, "own": null})

static var _code: Shader

## Leaves with the wind in them. `shake`: somebody moves inside. `thin`: how many of its leaves are left
## to see. Every leaf has its lot (UV.x), the dark heart (2) goes first; round every one the light falls
## as on one big ball, so the bush reads as a mass and not as a heap of splinters.
func _coat(which: int) -> ShaderMaterial:
	if which == 0 and calm.has(0):
		return calm[0]
	if _code == null:
		_code = Shader.new()
		_code.code = "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float shake = 0.0;
uniform float thin = 1.0;
varying float far;
varying vec3 out_;
void vertex() {
	out_ = normalize(mat3(MODEL_MATRIX) * normalize(VERTEX - vec3(0.0, 0.5, 0.0)) * vec3(1.0, 0.9, 1.0) + vec3(0.0, 0.25, 0.0));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = smoothstep(0.0, 2.4, VERTEX.y);
	VERTEX.x += up * (sin(TIME * 1.3 + w.x * 0.7 + w.z) * 0.035 + shake * sin(TIME * 23.0 + w.y * 5.0 + w.z * 3.0) * 0.10);
	VERTEX.z += up * (sin(TIME * 1.1 + w.z * 0.8) * 0.03 + shake * cos(TIME * 19.0 + w.y * 4.0 + w.x * 3.0) * 0.10);
	far = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	float near = smoothstep(1.3, 4.2, far);
	float t = min(thin, near);
	float left = UV.x > 1.5 ? smoothstep(0.72, 1.0, t) : clamp((t - UV.x) * 9.0 + 1.0, 0.0, 1.0);
	if (left < 0.995 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > left) discard;
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(out_, 0.0)).xyz), 0.8));
	ALBEDO = COLOR.rgb * 1.15;
	ROUGHNESS = 1.0;
}"
	var m := ShaderMaterial.new()
	m.shader = _code
	if which == 0:
		calm[0] = m
	return m

func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-0.13, 0, 0), Vector3(0, 0.025, 0.05), Vector3(0.13, 0, 0), Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), Vector3(0, 0.025, -0.05)]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# ---------------------------------------------------------------- who sees whom

## The bush he stands in, or -1.
func inside(u: Dictionary) -> int:
	return int(u["bush"])

## Gone for whoever does not stand close.
func hidden(u: Dictionary) -> bool:
	return int(u["bush"]) >= 0 and float(u["bush_t"]) >= SETTLE and float(u["shown"]) <= 0.0 and host.alive(u) and not host.riding(u)

func sees(u: Dictionary, o: Dictionary) -> bool:
	if u["team"] == o["team"] or not hidden(o):
		return true
	return u["bush"] == o["bush"] or host.flat(u).distance_to(host.flat(o)) < NOTICE

## A blow given or taken.
func reveal(u: Dictionary) -> void:
	u["shown"] = SEEN_FOR

func _at(p: Vector2, now: int) -> int:
	if now >= 0 and p.distance_to(bushes[now]["at"]) < OUT:
		return now
	for i in bushes.size():
		if p.distance_squared_to(bushes[i]["at"]) < IN * IN:
			return i
	return -1

# ---------------------------------------------------------------- the frame

func tick(dt: float) -> void:
	for u in host.units:
		var f: Fighter3D = u["f"]
		var p := host.flat(u)
		_feet(u, p, dt)
		u["shown"] = maxf(0.0, float(u["shown"]) - dt)
		u["bush_t"] = float(u["bush_t"]) + dt
		var was: int = u["bush"]
		var now := _at(p, was) if float(u["y"]) < 2.0 and not host.riding(u) else -1
		var went := p.distance_to(u["bush_at"])
		u["bush_at"] = p
		if now != was:
			u["bush"] = now
			u["bush_t"] = 0.0
			u["leaf_way"] = 0.0
			if went < 4.0:       # not when he was set down somewhere else
				_rustle(now if now >= 0 else was, f.chest(), true)
		elif now >= 0 and went > 0.004:
			bushes[now]["shake"] = maxf(float(bushes[now]["shake"]), minf(0.3, went / dt * 0.09))
			u["leaf_way"] = float(u["leaf_way"]) + went
			if float(u["leaf_way"]) > 0.9:
				u["leaf_way"] = 0.0
				_rustle(now, f.chest(), false)
		if float(u["shown"]) > SEEN_FOR - dt * 1.5 and now >= 0:
			bushes[now]["shake"] = 0.8
		# the other side's man is not drawn at all: body, arms, ring and what hangs on him
		var there := sees(host.me, u)
		if f.holder.visible != there:
			f.holder.visible = there
	var mine := inside(host.me) if not host.me.is_empty() and host.film.is_empty() else -1
	for i in bushes.size():
		var b: Dictionary = bushes[i]
		b["shake"] = move_toward(float(b["shake"]), 0.0, dt * 1.3)
		b["thin"] = move_toward(float(b["thin"]), THIN if i == mine or _between(b["at"]) else 1.0, dt * 3.0)
		var busy: bool = float(b["shake"]) > 0.0 or float(b["thin"]) < 1.0
		if busy == (b["own"] != null):
			if not busy:
				continue
		else:
			b["own"] = _coat(1) if busy else null
			for m: MeshInstance3D in b["parts"]:
				for k in m.mesh.get_surface_count():
					m.set_surface_override_material(k, b["own"] if busy else _coat(0))
		if busy:
			(b["own"] as ShaderMaterial).set_shader_parameter("shake", b["shake"])
			(b["own"] as ShaderMaterial).set_shader_parameter("thin", b["thin"])

## Does this bush stand between the lens and the hero?
func _between(at: Vector2) -> bool:
	if host.me.is_empty() or not host.film.is_empty() or host.riding(host.me):
		return false
	var c := Vector2(host.cam.global_position.x, host.cam.global_position.z)
	var p := host.flat(host.me)
	return Geometry2D.get_closest_point_to_segment(at, c, p).distance_to(at) < 1.7 and at.distance_to(c) < c.distance_to(p) + 0.5

## Torn apart: its leaves fly and what is left is a low tangle that hides nobody.
func tear(i: int) -> void:
	var b: Dictionary = bushes[i]
	torn.append(b["at"])
	b["at"] = Vector2(9999, 9999)
	b["shake"] = 1.0
	var n: Node3D = b["n"]
	var tw := n.create_tween()
	tw.tween_property(n, "scale", n.scale * Vector3(1.18, 0.20, 1.18), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- leaves

func _rustle(i: int, at: Vector3, big: bool) -> void:
	heard["tbush" if big else "tleaves"] = int(heard.get("tbush" if big else "tleaves", 0)) + 1
	if big:
		bushes[i]["shake"] = 1.0
	if host.cam.global_position.distance_to(at) > 44.0:
		return
	Sfx.at(at, "tbush" if big else "tleaves")
	leaves(at, host.rng.randi_range(22, 30) if big else 5, 0.75, big)

## Every step through a bush, or over what is left of one, throws leaves up from under his foot, behind him and to
## the side, and they sail down again (Yahya, Jan 2 2027).
const STEP := 0.55
func _feet(u: Dictionary, p: Vector2, dt: float) -> void:
	var go: Vector2 = p - (u["foot_at"] as Vector2)
	u["foot_at"] = p
	if go.length() < 0.004 or go.length() > 1.5 or float(u["y"]) > 1.0 or host.riding(u) or not (u["f"] as Fighter3D).alive():
		return
	var near := false
	for b: Dictionary in bushes:
		near = near or p.distance_squared_to(b["at"]) < 2.0 * 2.0
	for q in torn:
		near = near or p.distance_squared_to(q) < 2.2 * 2.2
	if not near:
		return
	u["foot_way"] = float(u["foot_way"]) + go.length()
	if float(u["foot_way"]) < STEP:
		return
	u["foot_way"] = 0.0
	u["foot"] = -float(u.get("foot", 1.0))
	heard["step"] = int(heard.get("step", 0)) + 1
	var d := go.normalized()
	var at := Vector3(p.x, 0.12, p.y) + Vector3(-d.y, 0, d.x) * 0.2 * float(u["foot"]) - Vector3(d.x, 0, d.y) * 0.15
	if host.cam.global_position.distance_to(at) > 30.0:
		return
	var c := leaves(at + Vector3(0, 0.05, 0), 12 if Bits3D.lite else 24, 0.34, true, true)
	var fast := clampf(go.length() / maxf(dt, 0.001) / 4.0, 0.6, 1.3)
	c.direction = Vector3(-d.x * 0.5 - d.y * 0.6 * float(u["foot"]), 1.2, -d.y * 0.5 + d.x * 0.6 * float(u["foot"]))
	c.spread = 48.0
	c.initial_velocity_min = 2.8 * fast
	c.initial_velocity_max = 6.4 * fast
	c.damping_min = 1.2
	c.damping_max = 2.4
	c.scale_amount_min = 1.6
	c.scale_amount_max = 3.4

func leaves(at: Vector3, n: int, wide: float, big := true, torn_off := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = leaf
	p.material_override = leaf_mat
	p.amount = n
	p.lifetime = 1.7 if big else 1.2
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 1.2 if big else 0.6
	p.initial_velocity_max = 4.2 if big else 1.8
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.gravity = Vector3(0.3, -3.4, 0.1)
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	p.scale_amount_min = 1.3 if torn_off else 0.7      # whole twigs of them when a tree goes down
	p.scale_amount_max = 3.0 if torn_off else 1.5
	p.color_initial_ramp = _greens(torn_off)
	add_child(p)
	p.global_position = at + Vector3(0, 0.35, 0)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

var _ramp := {}
func _greens(light := false) -> Gradient:
	if not _ramp.has(light):
		var g := Gradient.new()
		g.set_color(0, Color(0.13, 0.27, 0.05) if light else Color(0.06, 0.13, 0.03))
		g.set_color(1, Color(0.66, 0.78, 0.22) if light else Color(0.47, 0.58, 0.14))
		g.add_point(0.5, Color(0.32, 0.52, 0.10) if light else Color(0.17, 0.31, 0.06))
		_ramp[light] = g
	return _ramp[light]
