class_name SwordTrail3D
extends RefCounted
## Live sword trails behind a melee fighter's blade (Dec 23): the free "Sword Slash VFX
## Pack" by Rigmatik (addons/rigmatik_sword_slash_vfx, CC BY 4.0: credit "VFX by Rigmatik,
## rigmatik.com"). The ribbon is built in the arena from the blade's real path, so it is
## seen from every side. One trail scene per kind of blow hangs on the weapon; its Trail
## node is switched on while the blade travels.

const BASE := "res://addons/rigmatik_sword_slash_vfx/"
## kind of blow -> effect of the pack
const KINDS := {"strike": "sword_slash", "heavy": "fire_trail", "skill": "arcane_trail"}
const ON_FROM := 0.12    # part of the move's time before the ribbon starts
const ON_PAST := 0.16    # seconds it keeps drawing after the hit moment

static func kind_of(move: String) -> String:
	return "skill" if move.begins_with("skill") else ("strike" if move.begins_with("strike") else "heavy")

## Hangs the trails on the fighter's weapon. False when he has none (archers, bare hands).
static func setup(f: Fighter3D) -> bool:
	if f.style == "bow" or not f.holder.has_meta("attach_weapon"):
		return false
	var pivot: Node3D = f.holder.get_meta("attach_weapon")
	var half := float(pivot.get_meta("longest", 1.0)) * 0.5
	# the blade runs along the weapon's longest side; the hilt is the end nearer the hand
	var box := AABB()
	var first := true
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b: AABB = Char3D._chain(mi, pivot) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return false
	var ax := Vector3.RIGHT if box.size.x >= box.size.y and box.size.x >= box.size.z else (Vector3.UP if box.size.y >= box.size.z else Vector3.BACK)
	var hand := pivot.transform.affine_inverse() * Vector3.ZERO
	var to_tip := -ax if hand.dot(ax) > 0.0 else ax
	var trails := {}
	for k in KINDS:
		var path: String = BASE + KINDS[k] + "/" + KINDS[k] + ".tscn"
		if not ResourceLoader.exists(path):
			continue
		var fx: Node3D = load(path).instantiate()
		fx.set("autoplay", false)
		pivot.add_child(fx)
		var obje := fx.get_node_or_null("Obje") as Node3D
		var tip := fx.get_node_or_null("Obje/Uc") as Node3D
		var list: Array = []
		if obje != null:
			for c in obje.get_children():
				if c is MeshInstance3D and "emitting" in c:
					list.append(c)
		if obje == null or tip == null or list.is_empty():
			fx.queue_free()
			continue
		# the ribbon starts a little above the hilt and ends at the point
		obje.position = to_tip * half * -0.35
		tip.position = to_tip * half - obje.position
		trails[k] = list
	f.holder.set_meta("trails", trails)
	return not trails.is_empty()

## Each frame: the ribbon of the blow being struck is on from early in the move until
## just past its hit moment.
static func tick(f: Fighter3D) -> void:
	if not f.holder.has_meta("trails"):
		return
	var trails: Dictionary = f.holder.get_meta("trails")
	var on := ""
	if f.state == "attack" and f.anim != null and f.anim.is_playing():
		var len := maxf(0.01, f.anim.current_animation_length)
		var p := f.anim.current_animation_position / len
		var ad: Dictionary = (f.holder.get_meta("def", {}) as Dictionary).get("anims", {}).get(f.move_now, {})
		var hs: Array = ad.get("hits", [ad.get("hit", 0.5)])
		var hit := float(hs[-1]) if not hs.is_empty() else 0.5
		var past := ON_PAST * maxf(0.1, f.anim.speed_scale) / len
		if p >= ON_FROM and p <= minf(0.95, hit + past):
			on = kind_of(f.move_now)
			if not trails.has(on):
				on = "strike" if trails.has("strike") else ""
	for k in trails:
		for t in trails[k]:
			if is_instance_valid(t) and bool(t.get("emitting")) != (k == on):
				t.set("emitting", k == on)
