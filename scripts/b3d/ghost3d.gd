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
## The chapter's boss keeps the look he was drawn with: his own picture, darkened, with the
## same fraying, and everything of him under `cut` (metres over his feet) is not there, so
## the rider grows out of his horse's back.
const CODE_OWN := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 rim_col : source_color = vec3(0.56, 0.52, 0.78);
uniform float cut = -9.0;
uniform float soft = 0.5;
uniform float fade = 0.0;
varying float h;
varying vec3 wp;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = wp.y - NODE_POSITION_WORLD.y;
}
void fragment() {
	float gone = 1.0 - smoothstep(cut, cut + soft, h + 0.1 * sin(wp.x * 9.0 + TIME * 2.0) * sin(wp.z * 8.0 - TIME * 1.6));
	gone = max(gone, fade);
	if (hash(wp * 46.0 + vec3(0.0, TIME * 7.0, 0.0)) < gone) discard;
	vec3 t = texture(tex, UV).rgb;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// his eyes are the one bright cold colour in the picture: they shine by themselves
	float eye = smoothstep(0.16, 0.4, t.b - t.r) * smoothstep(0.45, 0.7, t.b);
	ALBEDO = t * 1.15 + vec3(0.01);
	ROUGHNESS = 1.0;
	EMISSION = t * 0.12 + rim_col * rim * 0.8 + vec3(0.6, 0.88, 1.0) * eye * 1.6;
}
"
const BOSS_ID := "keeper_well"
const HORSE := "res://assets/3d/chars/keeper_well_horse.glb"
const HORSE_LEN := 2.75        # metres, nose to tail
const SEAT := 0.42             # how far the rider is lifted so his hips sit on the horse's back
static var _code: Shader = null
static var _code_own: Shader = null

static func _own_mat(mi: MeshInstance3D, cut: float, soft: float) -> ShaderMaterial:
	if _code_own == null:
		_code_own = Shader.new()
		_code_own.code = CODE_OWN
	var m := ShaderMaterial.new()
	m.shader = _code_own
	var sm := mi.get_active_material(0) as BaseMaterial3D
	if sm != null:
		m.set_shader_parameter("tex", sm.albedo_texture)
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("soft", soft)
	mi.material_override = m
	mi.material_overlay = null
	return m

## The Keeper of the Well: the rider (a built "keeper_well" fighter) on his ghost horse.
## The horse has no bones: it glides on the smoke its legs fray into.
static func mount(holder: Node3D) -> void:
	var mats: Array = []
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var body := mi.skin != null
		mats.append(_own_mat(mi, -9.0, 0.3))
	# a rider has no legs to stand on: they are folded away into his hips, whatever move he plays
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk != null:
		var lh := LegHide.new()
		for i in sk.get_bone_count():
			var n := String(sk.get_bone_name(i))
			if n.ends_with("LeftUpLeg") or n.ends_with("RightUpLeg"):
				lh.legs.append(i)
			elif n.ends_with("Hips"):
				lh.hips = i
		sk.add_child(lh)
	for c in holder.get_children():
		if c is Node3D:
			(c as Node3D).position.y += SEAT
	var ps := load(HORSE) as PackedScene
	if ps != null:
		var horse: Node3D = ps.instantiate()
		horse.name = "Horse"
		holder.add_child(horse)
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
			var b := (horse.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
			mats.append(_own_mat(mi, 0.03, 0.4))
		var k := HORSE_LEN / maxf(0.01, maxf(box.size.x, box.size.z))
		horse.scale = Vector3.ONE * k
		horse.position = Vector3(0.0, -box.position.y * k, 0.12)
		# the shader measures height from the mesh's own middle, which is this far up
		for mi: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
			(mi.material_override as ShaderMaterial).set_shader_parameter("cut", 0.03 + box.position.y * k)
		var life := Horse.new()
		if life.setup(horse, holder):
			horse.add_child(life)
		# he never stands still: the horse rides its smoke up and down a little
		var y0 := horse.position.y
		var tw := horse.create_tween().set_loops()
		tw.tween_property(horse, "position:y", y0 + 0.07, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(horse, "position:y", y0, 0.9).set_trans(Tween.TRANS_SINE)
	holder.set_meta("trail_color", HIT)
	holder.set_meta("fx_pal", [HIT, HIT.darkened(0.35), HIT.lightened(0.3)])
	holder.set_meta("ghost_mats", mats)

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
	holder.set_meta("ghost_mats", [m])
	_eyes(holder)
	return m

class LegHide extends SkeletonModifier3D:
	var legs: PackedInt32Array = []
	var hips := -1
	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for b in legs:
			sk.set_bone_pose_scale(b, Vector3.ONE * 0.001)
		if hips >= 0:
			# he stays in the saddle: a lunge leans him, it does not drop him into the horse
			var rest := sk.get_bone_rest(hips).origin
			var now := sk.get_bone_pose_position(hips)
			sk.set_bone_pose_position(hips, Vector3(lerpf(rest.x, now.x, 0.35), rest.y, lerpf(rest.z, now.z, 0.35)))

## The horse's own life: its legs trot as fast as it is carried over the ground, its neck
## nods and its tail sways. The bones come from tools/b3d_horse_rig.py.
class Horse extends Node:
	const LEGS := {"FL": 0.0, "HR": 0.0, "FR": PI, "HL": PI}   # a trot: the diagonal pairs together
	var sk: Skeleton3D
	var holder: Node3D
	var last := Vector3.ZERO
	var ph := 0.0
	var gait := 0.0
	var t := 0.0
	var idx := {}
	var rest := {}
	var side := {}
	var fwd := {}

	func setup(root: Node3D, of: Node3D) -> bool:
		holder = of
		var found := root.find_children("*", "Skeleton3D", true, false)
		if found.is_empty():
			return false
		sk = found[0]
		for n: String in ["Neck", "Tail", "FLUp", "FLLow", "FRUp", "FRLow", "HLUp", "HLLow", "HRUp", "HRLow"]:
			var i := sk.find_bone(n)
			if i < 0:
				return false
			idx[n] = i
			rest[n] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
			var gb := sk.get_bone_global_rest(i).basis.orthonormalized().inverse()
			side[n] = (gb * Vector3.RIGHT).normalized()
			fwd[n] = (gb * Vector3.BACK).normalized()
		last = holder.global_position
		return true

	func _turn(n: String, axis: Vector3, ang: float) -> void:
		sk.set_bone_pose_rotation(idx[n], rest[n] * Quaternion(axis, ang))

	func _process(dt: float) -> void:
		if sk == null or not is_instance_valid(holder) or dt <= 0.0:
			return
		t += dt
		var p := holder.global_position
		var v := Vector2(p.x - last.x, p.z - last.z).length() / dt
		last = p
		gait = lerpf(gait, clampf(v / 3.2, 0.0, 1.0), 1.0 - exp(-dt * 7.0))
		ph += dt * (3.0 + 8.0 * gait) * (1.0 if gait > 0.04 else 0.0)
		for leg: String in LEGS:
			var a: float = ph + float(LEGS[leg])
			var hind := leg.begins_with("H")
			# standing, a hoof paws the ground now and then
			var paw := 0.0
			if gait < 0.05 and leg == "FL":
				paw = maxf(0.0, sin(t * 0.9)) * maxf(0.0, sin(t * 5.0)) * 0.35
			_turn(leg + "Up", side[leg + "Up"], -sin(a) * 0.5 * gait - paw)
			var bend := maxf(0.0, cos(a)) * 0.85 * gait + paw * 1.6
			_turn(leg + "Low", side[leg + "Low"], bend * (-0.7 if hind else 1.0))
		_turn("Neck", side["Neck"], sin(t * 0.8) * 0.035 + sin(ph * 2.0) * 0.05 * gait)
		_turn("Tail", fwd["Tail"], sin(t * 1.4) * 0.14 + sin(t * 3.1) * 0.05)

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
	var tw := host.create_tween()
	tw.tween_property(holder, "position:y", 0.0, RISE_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	swell(host, world, at, 1.3 if holder.has_node("Horse") else 1.0)

## ...and goes back down into it when he falls.
static func sink(host: Node, world: Node3D, holder: Node3D) -> void:
	var mats: Array = holder.get_meta("ghost_mats", [])
	var tw := host.create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("fade", v), 0.0, 1.0, 1.0).set_delay(0.5)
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
