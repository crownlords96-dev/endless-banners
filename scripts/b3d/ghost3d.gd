class_name Ghost3D
extends RefCounted
## The map's black ghosts: soldiers who lost their banner. Any built fighter becomes one:
## a smoke-black body that frays into mist at the legs, two eyes of one cold colour, no
## emblem and no colour of his own. They come up out of the black mist one after another.

const EYE := Color(0.72, 0.9, 1.0)
const HIT := Color(0.62, 0.56, 0.86)          # what his blows throw off: shades of this only
const RISE_T := 1.1
const DEPTH := 2.3

const CODE := "shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
uniform vec3 rim_col : source_color = vec3(0.45, 0.42, 0.62);
uniform float feet = 0.0;
uniform float fade = 0.0;
varying float h;
varying vec3 wp;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = wp.y - feet;
}
void fragment() {
	// the legs fray into smoke: more and more of him is missing towards the ground
	float gone = 1.0 - smoothstep(0.05, 0.75, h + 0.12 * sin(wp.x * 9.0 + TIME * 2.0) * sin(wp.z * 8.0 - TIME * 1.6));
	gone = max(gone * 0.85, fade);
	if (hash(wp * 46.0 + vec3(0.0, TIME * 7.0, 0.0)) < gone) discard;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	ALBEDO = vec3(0.012, 0.012, 0.018);
	ROUGHNESS = 1.0;
	EMISSION = rim_col * rim * 0.55;
}
"
static var _code: Shader = null

## Dresses a built fighter (Char3D.build's holder) as a ghost.
static func dress(holder: Node3D, size := 1.0) -> ShaderMaterial:
	if _code == null:
		_code = Shader.new()
		_code.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _code
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.material_overlay = null
	holder.scale *= size
	holder.set_meta("trail_color", HIT)
	holder.set_meta("fx_pal", [HIT, HIT.darkened(0.35), HIT.lightened(0.3)])
	holder.set_meta("ghost_mat", m)
	_eyes(holder)
	return m

## Two small solid eyes on his head bone, both the one colour.
static func _eyes(holder: Node3D) -> void:
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk == null:
		return
	var head := -1
	var top := -1
	for i in sk.get_bone_count():
		var n := String(sk.get_bone_name(i))
		var plain := n.get_slice(":", n.get_slice_count(":") - 1).trim_prefix("mixamorig_")
		if plain == "Head":
			head = i
		elif plain == "HeadTop_End":
			top = i
	if head < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "GhostEyes"
	sk.add_child(ba)
	ba.bone_name = sk.get_bone_name(head)
	var rest := sk.get_bone_global_rest(head)
	# how tall the head is, in the skeleton's own units
	var tall := 0.2
	if top >= 0:
		tall = maxf(0.02, (sk.get_bone_global_rest(top).origin - rest.origin).length())
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = EYE
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	for side: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = em
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ba.add_child(e)
		# placed in the skeleton's rest space (he faces +Z there), then brought to the bone
		var at := rest.origin + Vector3(side * tall * 0.2, tall * 0.42, tall * 0.5)
		e.transform = rest.affine_inverse() * Transform3D(Basis().scaled(Vector3(tall * 0.15, tall * 0.09, tall * 0.1)), at)

## He comes up out of the ground in a swell of black mist.
static func rise(host: Node, world: Node3D, holder: Node3D, at: Vector3) -> void:
	holder.position = Vector3(at.x, -DEPTH * holder.scale.y, at.z)
	var m: ShaderMaterial = holder.get_meta("ghost_mat") if holder.has_meta("ghost_mat") else null
	var tw := host.create_tween()
	tw.tween_property(holder, "position:y", 0.0, RISE_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if m != null:
		m.set_shader_parameter("fade", 0.0)
	swell(host, world, at, 1.0)

## ...and goes back down into it when he falls.
static func sink(host: Node, world: Node3D, holder: Node3D) -> void:
	var m: ShaderMaterial = holder.get_meta("ghost_mat") if holder.has_meta("ghost_mat") else null
	var tw := host.create_tween().set_parallel(true)
	if m != null:
		tw.tween_method(func(v: float): m.set_shader_parameter("fade", v), 0.0, 1.0, 1.0).set_delay(0.5)
	tw.tween_property(holder, "position:y", -0.6, 1.0).set_delay(0.5)
	tw.chain().tween_callback(func(): holder.visible = false)
	swell(host, world, holder.position, 0.7)

## A swell of black mist on the ground: solid dark lumps that well up, spread and thin out.
static func swell(host: Node, world: Node3D, at: Vector3, k: float) -> void:
	var n := 5 if Bits3D.lite else 11
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	for i in n:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.03, 0.03, 0.045, 0.78)
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var p := MeshInstance3D.new()
		p.mesh = ball
		p.material_override = mm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(p)
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.1, 0.5) * k
		p.position = at + Vector3(cos(a) * r, 0.1, sin(a) * r)
		p.scale = Vector3.ONE * 0.2
		var big := rng.randf_range(0.9, 1.6) * k
		var out := at + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.9, 1.9) * k + Vector3(0, rng.randf_range(0.25, 1.1), 0)
		var d := rng.randf_range(0.0, 0.35)
		var tw := host.create_tween().set_parallel(true)
		tw.tween_property(p, "scale", Vector3(big, big * 0.55, big), 1.5).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position", out, 1.9).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mm, "albedo_color:a", 0.0, 1.1).set_delay(d + 0.8)
		tw.chain().tween_callback(p.queue_free)

## How many ghosts stand in a stage of the first chapter, the last one of stage 10 its boss.
static func count(stage: int) -> int:
	if stage % 10 == 0:
		return 3
	return 2 if stage % 10 <= 4 else 3
