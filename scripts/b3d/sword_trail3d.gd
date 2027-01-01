class_name SwordTrail3D
extends RefCounted
## Live sword trails behind a melee fighter's blade (Dec 23): the free "Sword Slash VFX
## Pack" by Rigmatik (addons/rigmatik_sword_slash_vfx, CC BY 4.0: credit "VFX by Rigmatik,
## rigmatik.com"). The ribbon is built in the arena from the blade's real path, so it is
## seen from every side. The trail hangs on the weapon and is switched on while the blade
## travels.

const BASE := "res://addons/rigmatik_sword_slash_vfx/"
const ON_FROM := 0.12    # part of the move's time before the ribbon starts
const ON_PAST := 0.16    # seconds it keeps drawing after the hit moment

## Hangs the character's trail on his sword. Each character has ONE trail of his own for
## every blow (Yahya, Dec 23): char.json "trail" {"fx": effect of the pack, "color": [r, g, b]
## or nothing = a colour of the sword itself}. No "trail" = no ribbon (spears, bows).
static func setup(f: Fighter3D) -> bool:
	_palette(f)
	var td = (f.holder.get_meta("def", {}) as Dictionary).get("trail")
	if typeof(td) != TYPE_DICTIONARY or f.style == "bow" or not f.holder.has_meta("attach_weapon"):
		return false
	var fx_name := String(td.get("fx", "sword_slash"))
	var path := BASE + fx_name + "/" + fx_name + ".tscn"
	if not ResourceLoader.exists(path):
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
	if bool(td.get("flip", false)):
		to_tip = -to_tip     # a pole held past its middle, nearer the blade
	var col := sword_color(pivot)
	var ca: Array = td.get("color", [])
	if ca.size() == 3:
		col = Color(float(ca[0]), float(ca[1]), float(ca[2]))
	if Wfx3D.of(f) != "":   # the player's weapon effect paints it
		col = Wfx3D.pal(Wfx3D.of(f))[0]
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
		return false
	# the ribbon starts a little above the hilt and ends at the point ("from": -1 = the butt,
	# 1 = the point; a pole has its blade only at the end)
	obje.position = to_tip * half * float(td.get("from", -0.35))
	tip.position = to_tip * half - obje.position
	for t in list:
		paint(t, col)
	f.holder.set_meta("trails", list)
	f.holder.set_meta("trail_color", col)
	print("B3D trail ", f.id, " ", fx_name, " color=", col.to_html(false))
	return true

## The ribbon in one colour: deeper at its root, paler at the point.
static func paint(t: Node, col: Color) -> void:
	for m in t.get("_mats"):
		m.set_shader_parameter("intensity", 0.8)
		m.set_shader_parameter("color", col.darkened(0.3))
		m.set_shader_parameter("mid_color", col)
		m.set_shader_parameter("tip_color", col.lerp(Color.WHITE, 0.3))

## A commander with several effect colours (def "fx_colors" {"main", "dark", "third"}):
## Bits3D paints his hits, sparks and wind with all of them, everything else with "main".
static func _palette(f: Fighter3D) -> void:
	if Wfx3D.of(f) != "":
		var own := Wfx3D.pal(Wfx3D.of(f))
		f.holder.set_meta("trail_color", own[0])
		f.holder.set_meta("fx_pal", own)
		return
	var c = (f.holder.get_meta("def", {}) as Dictionary).get("fx_colors")
	if not c is Dictionary:
		return
	var pal: Array[Color] = []
	for k in ["main", "dark", "third"]:
		var a = (c as Dictionary).get(k)
		if not a is Array or (a as Array).size() != 3:
			return
		pal.append(Color(float(a[0]), float(a[1]), float(a[2])))
	f.holder.set_meta("trail_color", pal[0])
	f.holder.set_meta("fx_pal", pal)

## A colour of the sword itself: the strongest colour painted on it (the gold of a hilt,
## the blue of a jewel), or its plain steel when nothing on it is coloured.
static func sword_color(pivot: Node3D) -> Color:
	var bins := {}
	var grey := Color(0, 0, 0)
	var grey_n := 0.0
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var img := mat.albedo_texture.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			img.resize(48, 48, Image.INTERPOLATE_BILINEAR)
			for y in 48:
				for x in 48:
					var c := img.get_pixel(x, y)
					if c.a < 0.5 or c.v < 0.25:
						continue
					if c.s < 0.3:
						grey += c
						grey_n += 1.0
						continue
					var k := int(c.h * 12.0) % 12
					var e: Array = bins.get(k, [Color(0, 0, 0), 0.0])
					var w := c.s * c.v
					bins[k] = [e[0] + c * w, e[1] + w]
	var best := -1
	for k in bins:
		if best < 0 or bins[k][1] > bins[best][1]:
			best = k
	if best >= 0 and bins[best][1] > 20.0:
		var c2: Color = bins[best][0] / bins[best][1]
		return Color.from_hsv(c2.h, clampf(c2.s * 1.15, 0.0, 0.9), maxf(c2.v, 0.85))
	if grey_n > 0.0:
		return (grey / grey_n).lightened(0.3)
	return Color(0.85, 0.9, 0.95)

## Each frame: the ribbon is on from early in a blow until just past its hit moment.
static func tick(f: Fighter3D) -> void:
	Wfx3D.tick(f)
	if not f.holder.has_meta("trails"):
		return
	var on := false
	if f.state == "attack" and f.anim != null and f.anim.is_playing():
		var len := maxf(0.01, f.anim.current_animation_length)
		var p := f.anim.current_animation_position / len
		var ad: Dictionary = (f.holder.get_meta("def", {}) as Dictionary).get("anims", {}).get(f.move_now, {})
		var hs: Array = ad.get("hits", [ad.get("hit", 0.5)])
		var hit := float(hs[-1]) if not hs.is_empty() else 0.5
		var past := ON_PAST * maxf(0.1, f.anim.speed_scale) / len
		on = p >= ON_FROM and p <= minf(0.95, hit + past)
	for t in f.holder.get_meta("trails"):
		if is_instance_valid(t) and bool(t.get("emitting")) != on:
			t.set("emitting", on)
