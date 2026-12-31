class_name Mask3D
extends Node3D
## The mask of a Battle Pass commander whose name is a secret until the season's last week
## (Yahya, Dec 31: Musashi). The mask is its own model over his real face, made by
## tools/b3d_mask.py from Yahya's picture, already cut along its cracks into nine pieces.
## Every week one more crack opens (grey in the crack picture = the week x 25), and
## shatter() lets the pieces fly off in the reveal scene.

const DIR := "res://assets/3d/chars/%s_mask%s"
const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D face : source_color, filter_linear_mipmap;
uniform sampler2D cracks : filter_nearest;
uniform float week = 0.0;
uniform float heat = 1.3;
uniform float split = 0.0;
void fragment() {
	vec4 c = texture(face, UV);
	float v = texture(cracks, UV).r * 255.0;
	float open = step(12.0, v) * step(v, week * 25.0 + 6.0);
	float pulse = 0.78 + 0.22 * sin(TIME * 2.1);
	ALBEDO = FRONT_FACING ? mix(c.rgb, vec3(0.02, 0.0, 0.004), open) : vec3(0.045, 0.03, 0.03);
	ROUGHNESS = 0.42;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	EMISSION = vec3(1.0, 0.06, 0.05) * open * (heat * pulse + split * 5.0);
}
"""

var pieces: Array = []          # MeshInstance3D p0..p8
var mat: ShaderMaterial
var fly: Array = []             # {n, v, w} while they are in the air
var pace := 1.0                 # how fast time runs for them

static func has(id: String) -> bool:
	return ResourceLoader.exists(DIR % [id, ".glb"])

## Puts the mask on a built commander (Char3D.build), `week` cracks open. null = he has none.
static func put(holder: Node3D, week: int) -> Mask3D:
	var id := String(holder.get_meta("def", {}).get("id", ""))
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk == null or not has(id):
		return null
	take_off(holder)
	var head := -1
	for i in sk.get_bone_count():
		if String(sk.get_bone_name(i)).get_slice(":", 1) == "Head" or String(sk.get_bone_name(i)) in ["Head", "mixamorig_Head"]:
			head = i
			break
	if head < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = "MaskBone"
	sk.add_child(ba)
	ba.bone_name = sk.get_bone_name(head)
	var m := Mask3D.new()
	ba.add_child(m)
	# the mask was modelled on his head: undo the head's rest pose and it sits where it was made
	m.transform = sk.get_bone_global_rest(head).affine_inverse()
	m._load(id, week)
	holder.set_meta("mask", m)
	return m

static func take_off(holder: Node3D) -> void:
	if not holder.has_meta("mask"):
		return
	var m = holder.get_meta("mask")
	if is_instance_valid(m):
		m.get_parent().queue_free()
	holder.remove_meta("mask")

func _load(id: String, week: int) -> void:
	var src: Node = (load(DIR % [id, ".glb"]) as PackedScene).instantiate()
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CODE
	mat.shader = sh
	mat.set_shader_parameter("cracks", load(DIR % [id, "_cracks.png"]))
	mat.set_shader_parameter("week", float(week))
	for n in src.find_children("*", "MeshInstance3D", true, false):
		var mi := MeshInstance3D.new()
		var from := n as MeshInstance3D
		mi.mesh = from.mesh
		mi.name = from.name
		var sm := from.mesh.surface_get_material(0) as BaseMaterial3D
		if sm != null and mat.get_shader_parameter("face") == null:
			mat.set_shader_parameter("face", sm.albedo_texture)
		mi.material_override = mat
		add_child(mi)
		pieces.append(mi)
	src.free()
	set_process(false)

func cracks(week: float) -> void:
	mat.set_shader_parameter("week", week)

## 0..1: how hard the cracks glow, just before it breaks.
func strain(k: float) -> void:
	mat.set_shader_parameter("split", k)

## The pieces leave the face: out from its middle, forward, then down. They land in `on`,
## so the head can move freely under them.
func shatter(on: Node3D, floor_y: float, power := 1.0) -> void:
	if not fly.is_empty():
		return
	var mid := Vector3.ZERO
	var at := []
	for p in pieces:
		var c: Vector3 = (p as MeshInstance3D).global_transform * (p as MeshInstance3D).mesh.get_aabb().get_center()
		at.append(c)
		mid += c / pieces.size()
	var front := (get_parent().get_parent() as Node3D).global_transform.basis.z.normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in pieces.size():
		var p: MeshInstance3D = pieces[i]
		var gt := p.global_transform
		var piv := Node3D.new()
		on.add_child(piv)
		piv.global_position = at[i]
		p.get_parent().remove_child(p)
		piv.add_child(p)
		p.global_transform = gt
		var out: Vector3 = at[i] - mid
		var v := out * 7.0 * power + front * rng.randf_range(0.7, 1.3) * power + Vector3.UP * rng.randf_range(0.5, 1.3) * power
		fly.append({"n": piv, "v": v, "w": Vector3(rng.randf_range(-7, 7), rng.randf_range(-6, 6), rng.randf_range(-7, 7)), "y": floor_y + 0.012})
	set_process(true)

func _process(dt: float) -> void:
	dt *= pace
	for f in fly:
		var n: Node3D = f["n"]
		if not is_instance_valid(n) or f["v"] == Vector3.ZERO:
			continue
		f["v"] += Vector3.DOWN * 6.5 * dt
		n.global_position += f["v"] * dt
		var w: Vector3 = f["w"]
		if w.length() > 0.01:
			n.global_rotate(w.normalized(), w.length() * dt)
		if n.global_position.y < float(f["y"]):
			n.global_position.y = float(f["y"])
			var v: Vector3 = f["v"]
			if v.length() < 0.7:
				f["v"] = Vector3.ZERO
			else:
				f["v"] = Vector3(v.x * 0.45, -v.y * 0.3, v.z * 0.45)
				f["w"] = w * 0.4
