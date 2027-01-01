class_name Crown3D
extends RefCounted
## Harald's oath on his 3D body (Battle Pass season three): the hair that grows with the weeks
## (BattlePass.hair_stage), and in the end the king: hair cut, gold armour, crown. The pieces are
## tools/b3d_hair.py's skinned meshes on his own skeleton, the gold is another picture of the body.

const DIR := "res://assets/3d/chars/%s_%s"
const PIECE := ["", "hair1", "hair2", "crown"]

static func dress(holder: Node3D, id: String, stage := -2) -> void:
	if stage == -2:
		stage = BattlePass.hair_stage(id)
	id = id.trim_prefix("foe_")
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if stage < 0 or sk == null or not ResourceLoader.exists(DIR % [id, "hair.glb"]):
		return
	for c in sk.get_children():
		if c.has_meta("oath"):
			sk.remove_child(c)
			c.queue_free()
	for m in sk.find_children("*", "MeshInstance3D", false, false):
		_paint(m, id, stage == 3)
	if PIECE[stage] == "":
		return
	var src: Node = (load(DIR % [id, "hair.glb"]) as PackedScene).instantiate()
	var from := src.find_child(PIECE[stage], true, false) as MeshInstance3D
	if from != null:
		var mi := MeshInstance3D.new()
		mi.name = PIECE[stage]
		mi.mesh = from.mesh
		mi.skin = from.skin
		mi.set_meta("oath", stage)
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
	src.free()

## The king's gold over the same body, or his first armour back.
static func _paint(m: MeshInstance3D, id: String, king: bool) -> void:
	for i in m.mesh.get_surface_count():
		if not king:
			if m.has_meta("king"):
				m.set_surface_override_material(i, null)
				m.remove_meta("king")
			continue
		var was: Material = m.get_surface_override_material(i)
		var base := (was if was != null else m.mesh.surface_get_material(i)) as BaseMaterial3D
		if base == null or m.has_meta("king"):
			continue
		var gold := base.duplicate() as BaseMaterial3D
		gold.albedo_texture = load(DIR % [id, "king.jpg"])
		m.set_meta("king", true)
		m.set_surface_override_material(i, gold)
