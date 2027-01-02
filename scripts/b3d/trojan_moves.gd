class_name TrojanMoves
extends RefCounted
## The four movements Yahya asked for on Jan 2 2027, for the hero and the computer's men alike:
##   save   a fallen man lies on his back; a team-mate kneels at his side, gives him the drink while he lies, then
##          presses on his chest; he gets up where he fell with half his health. A blow stops the one who saves.
##   roll   a dodge: nothing finds him while he rolls, then he waits
##   push   up to three hands on the back of the cart while their driver rides (looks only: the escort's speed
##          is counted as before)
##   bare   a shield that has stopped too many blows breaks; the next one waits in his castle
## The bodies are TrojanPose's.

const REACH := 2.4           # metres from the fallen man within which he can be saved
const KNEEL_T := 0.8         # seconds: down on his knees, his things on the ground
const LIFT_T := 1.2          # the head is lifted
const DRINK_T := 2.9         # the drink is given until here
const DOWN_T := 3.3          # the head lies again
const PRESS_T := 5.7         # the chest is pressed until here
const SAVE_T := 6.2          # he breathes
const BEAT := 0.48           # from one press to the next
const SAVED := 0.5           # share of his health he gets up with
const LATE := 0.6            # with less than this left before his return nobody begins
const ROLL_T := 0.72
const ROLL_FAR := 4.3
const ROLL_LEAST := 2.2        # with less room than this he does not throw himself at all
const ROLL_WAIT := 3.0
const SPOTS := [Vector2(0.0, -3.66), Vector2(-0.98, -3.66), Vector2(0.98, -3.66)]   # behind the cart: across, along
const EDGE := Vector2(1.12, -2.99)   # the beam under their hands: how high, how far back

var host: Trojan3D
var said := {"save": 0, "stop": 0, "roll": 0, "break": 0, "push": 0}

func _init(h: Trojan3D) -> void:
	host = h
	for u in host.units:
		u.merge({"pose": TrojanPose.put((u["f"] as Fighter3D).holder), "plate": TrojanShield.put((u["f"] as Fighter3D).holder), "aid": {}, "aid_t": 0.0, "by_aid": {}, "roll_cd": 0.0, "roll_t": -1.0,
			"roll_v": Vector2.ZERO, "roll_far": 0.0, "push": -1, "still": 0.0, "ease": 0.0, "bare": false, "stow": "", "kit": [], "flask": null, "help": {}, "hands": false}, true)

func busy(u: Dictionary) -> bool:
	return not (u["aid"] as Dictionary).is_empty() or float(u["roll_t"]) >= 0.0

## On his knees or at the cart: nobody shoves him about.
func fixed(u: Dictionary) -> bool:
	return not (u["aid"] as Dictionary).is_empty() or int(u["push"]) >= 0

# ---------------------------------------------------------------- what he holds

## Weapon and shield: in his hands, laid on the ground beside him, or on his back.
func stow(u: Dictionary, where: String) -> void:
	if u["stow"] != where:
		for n in u["kit"]:
			if is_instance_valid(n):
				n.queue_free()
		u["kit"] = []
		u["stow"] = where
		var h: Node3D = (u["f"] as Fighter3D).holder
		if where != "":
			for slot in ["weapon", "shield"]:
				if h.has_meta("attach_" + slot) and not (slot == "shield" and u["bare"]):
					_lay(u, slot, where)
	_hands(u)

func _hands(u: Dictionary) -> void:
	var h: Node3D = (u["f"] as Fighter3D).holder
	if h.has_meta("attach_weapon"):
		(h.get_meta("attach_weapon") as Node3D).visible = u["stow"] == ""
	if h.has_meta("attach_shield"):
		(h.get_meta("attach_shield") as Node3D).visible = u["stow"] == "" and not u["bare"]
	if u["spear"] is Node3D:
		(u["spear"] as Node3D).visible = u["stow"] == ""

## A plain copy of what he holds, its longest side along y and its thinnest along z.
static func copy(pivot: Node3D) -> Array:
	var root := Node3D.new()
	var mid := Node3D.new()
	root.add_child(mid)
	var inv := pivot.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh is ImmediateMesh:      # the blade's trail is no part of it
			continue
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.material_override = mi.material_override
		for i in mi.get_surface_override_material_count():
			c.set_surface_override_material(i, mi.get_surface_override_material(i))
		mid.add_child(c)
		c.transform = inv * mi.global_transform
		var bb := c.transform * mi.mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var s := pivot.global_transform.basis.get_scale().x
	var ax := [0, 1, 2]
	ax.sort_custom(func(p, q): return box.size[p] > box.size[q])
	var e := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	e[ax[0]] = Vector3.UP
	e[ax[2]] = Vector3.BACK
	e[ax[1]] = (e[ax[0]] as Vector3).cross(e[ax[2]])
	var r := Basis(e[0], e[1], e[2])
	if r.determinant() < 0.0:
		e[ax[1]] = -e[ax[1]]
		r = Basis(e[0], e[1], e[2])
	mid.transform = Transform3D(r.scaled(Vector3.ONE * s), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -box.get_center())
	# ...and the way its flat side +z looks just now
	var z := Vector3.ZERO
	z[ax[2]] = 1.0
	return [root, Vector3(box.size[ax[1]], box.size[ax[0]], box.size[ax[2]]) * s, (pivot.global_basis * z).normalized(), pivot.global_transform * box.get_center()]

func _lay(u: Dictionary, slot: String, where: String) -> void:
	var f: Fighter3D = u["f"]
	var h := f.holder
	var got := copy(h.get_meta("attach_" + slot))
	var n: Node3D = got[0]
	var size: Vector3 = got[1]
	var side := 1.0 if slot == "shield" else -1.0
	var far: Vector3 = (got[3] as Vector3) - f.chest()
	far.y = 0
	var out_z := slot == "shield" and (got[2] as Vector3).dot(far) > 0.0
	if where == "ground":
		host.world.add_child(n)
		var b := Basis(h.global_basis.y.normalized(), randf_range(-0.3, 0.3)) * h.global_basis.orthonormalized()
		var out := 0.75 + size.x * 0.5
		if not (u["aid"] as Dictionary).is_empty():      # the one who saves lays them at his side, the fallen man's lie by his feet
			var away := Vector3(u["aid_side"].x, 0, u["aid_side"].y)
			var at: Vector3 = (u["aid"]["pose"] as TrojanPose).spots["chest"] + away * (1.35 + size.x * 0.4) + away.cross(Vector3.UP) * side * out * 0.75
			n.global_transform = Transform3D(Basis.looking_at(-away, Vector3.UP).rotated(Vector3.UP, randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(at.x, h.global_position.y + 0.02 + size.z * 0.5, at.z))
		else:
			n.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), h.global_position + b.x * side * (0.5 + size.x * 0.5) + b.z * (0.55 + size.y * 0.3) + Vector3(0, 0.02 + size.z * 0.5, 0))
	else:
		var sk: Skeleton3D = h.get_meta("skel")
		var ba := BoneAttachment3D.new()
		sk.add_child(ba)
		ba.bone_name = sk.get_bone_name(Char3D.bone(sk, "Spine2"))
		ba.add_child(n)
		ba.global_transform = sk.global_transform * sk.get_bone_global_pose(Char3D.bone(sk, "Spine2"))
		var b := h.global_basis.orthonormalized()
		var off := 0.2 if slot == "weapon" else 0.3
		n.global_transform = Transform3D(b * (Basis(Vector3.BACK, 0.6) if slot == "weapon" else Basis.IDENTITY), ba.global_position - b.z * (off + size.z * 0.5) + Vector3(0, -0.05, 0))
	# the painted face of a shield is the one that looked away from him, and it stays in sight
	if out_z:
		n.transform = n.transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	if where != "ground":
		n = n.get_parent()
	(u["kit"] as Array).append(n)

# ---------------------------------------------------------------- down, and saved

func down(u: Dictionary) -> void:
	var f: Fighter3D = u["f"]
	_leave(u)
	stop_save(u)
	u["roll_t"] = -1.0
	u["by_aid"] = {}
	f.dodge_t = 0.0
	f.cur = ""
	f.play("idle", 1.0, 0.05)
	if u["pose"] != null:
		(u["pose"] as TrojanPose).start("down")

## Back in his castle: whole again, with a new shield.
func clear(u: Dictionary) -> void:
	for o in host.units:
		if not (o["aid"] as Dictionary).is_empty() and o["aid"]["f"] == u["f"]:
			stop_save(o)
	stop_save(u)
	_leave(u)
	u["by_aid"] = {}
	u["bare"] = false
	u["roll_t"] = -1.0
	u["roll_cd"] = 0.0
	u["ease"] = 0.0
	stow(u, "")
	if u["pose"] != null:
		(u["pose"] as TrojanPose).stop(true)

## The fallen team-mate he could save from where he stands, or {}.
func fallen(u: Dictionary, far := REACH) -> Dictionary:
	var best := {}
	if not host.alive(u) or host.riding(u):
		return best
	for o in host.units:
		if can_save(u, o) and host.flat(u).distance_to(host.flat(o)) < far and (best.is_empty() or host.flat(u).distance_to(host.flat(o)) < host.flat(u).distance_to(host.flat(best))):
			best = o
	return best

func can_save(u: Dictionary, o: Dictionary) -> bool:
	return o["team"] == u["team"] and o["f"] != u["f"] and float(o["dead_t"]) > LATE and not (o["f"] as Fighter3D).alive() and o["pose"] != null and u["pose"] != null \
		and (o["by_aid"] as Dictionary).is_empty() and absf(float(o["y"]) - float(u["y"])) < 0.6 and (o["pose"] as TrojanPose).go >= 1.0

func save(u: Dictionary, o: Dictionary) -> bool:
	if o.is_empty() or not can_save(u, o) or busy(u) or not (u["f"] as Fighter3D).can_act():
		return false
	_leave(u)
	u["aid"] = o
	u["aid_t"] = 0.0
	u["mount"] = 0.0
	o["by_aid"] = u
	(u["f"] as Fighter3D).guard = false
	# from the side he stands on, unless the cart is there
	var spots: Dictionary = (o["pose"] as TrojanPose).spots
	var side := Vector2(_right(o).x, _right(o).z)
	var mid := Vector2(spots["chest"].x, spots["chest"].z)
	if (host.flat(u) - mid).dot(side) < 0.0:
		side = -side
	if TrojanCart.gap(mid + side, host.horse.flat(), host.horse.rotation.y) < TrojanCart.WIDE:
		side = -side
	u["aid_side"] = side
	(u["pose"] as TrojanPose).start("kneel")
	(u["pose"] as TrojanPose).one = randf() < 0.5 and not host.kinds.off
	stow(u, "ground")
	stow(o, "ground")
	u["flask"] = _flask()
	Sfx.at((u["f"] as Fighter3D).holder.global_position, "tkneel")
	return true

func _right(o: Dictionary) -> Vector3:
	return (o["f"] as Fighter3D).holder.global_basis.x.normalized()

func stop_save(u: Dictionary) -> void:
	var o: Dictionary = u["aid"]
	if o.is_empty():
		return
	u["aid"] = {}
	u["aid_t"] = 0.0
	o["by_aid"] = {}
	if is_instance_valid(u["flask"]):
		(u["flask"] as Node3D).queue_free()
	u["flask"] = null
	stow(u, "")
	if u["pose"] != null:
		(u["pose"] as TrojanPose).stop()
	if o["pose"] != null:
		(o["pose"] as TrojanPose).nod = 0.0
		(o["pose"] as TrojanPose).press = 0.0

func _save_tick(u: Dictionary, dt: float) -> void:
	var o: Dictionary = u["aid"]
	var f: Fighter3D = u["f"]
	if not f.alive() or not f.can_act() or float(u["hit_t"]) < 0.15 or float(o["dead_t"]) <= 0.0 or host.over != "" or f.guard:
		said["stop"] += 1
		stop_save(u)
		return
	var was: float = u["aid_t"]
	u["aid_t"] = was + dt
	var t: float = u["aid_t"]
	var p: TrojanPose = u["pose"]
	var q: TrojanPose = o["pose"]
	f.walk(Vector3.ZERO, dt, 0.0)
	# at his side, facing him: beside the head for the drink, over the chest for the presses
	var chest: Vector3 = q.spots["chest"]
	var mouth: Vector3 = q.spots["mouth"]
	var side: Vector2 = u["aid_side"]
	var high := smoothstep(DRINK_T, DOWN_T + 0.1, t) * (1.0 - smoothstep(PRESS_T, SAVE_T, t))
	var over := chest.lerp(mouth, 0.45 * (1.0 - high))
	# short arms, or a flat chest: he bends down until his hands lie on it
	if high < 0.1:
		p.stoop = 0.0
	elif high > 0.6 and maxf(p.short("al"), p.short("ar")) > 0.06:
		p.stoop = minf(0.6, p.stoop + dt * 1.1)
	var stand := Vector2(over.x, over.z) + side * p.tall * lerpf(0.84, 0.6, high)
	var now := host.flat(u).lerp(stand, 1.0 - exp(-dt * 7.0))
	f.holder.position.x = now.x
	f.holder.position.z = now.y
	f.holder.rotation.y = lerp_angle(f.holder.rotation.y, atan2(-side.x, -side.y), 1.0 - exp(-dt * 9.0))
	p.go = high
	# the hands: one under his neck and one with the flask, then both on his chest
	var lift := smoothstep(KNEEL_T, LIFT_T, t) * (1.0 - smoothstep(DRINK_T, DOWN_T, t))
	q.nod = lift
	var left := f.holder.global_basis.x.normalized()
	var toward: Vector3 = (q.spots["head"] - chest).normalized()
	var near_head := "al" if left.dot(toward) > 0.0 else "ar"      # the hand on the side of his head holds it
	var other := "ar" if near_head == "al" else "al"
	var tip := smoothstep(LIFT_T, LIFT_T + 0.35, t) * (1.0 - smoothstep(DRINK_T - 0.25, DRINK_T, t))
	var beat := 0.0
	if t > DOWN_T and t < PRESS_T:
		var c := fmod(t - DOWN_T, BEAT) / BEAT
		beat = smoothstep(0.0, 0.3, c) * (1.0 - smoothstep(0.42, 0.95, c))
		if int((t - DOWN_T) / BEAT) != int((was - DOWN_T) / BEAT) or was <= DOWN_T:
			Sfx.at(chest, "tpress")
	q.press = beat if t < PRESS_T else exp(-(t - PRESS_T) * 5.0) * 1.6
	if high < 0.5:
		var give := mouth + Vector3(0, 0.05, 0) * p.tall + Vector3(side.x, 0, side.y) * 0.16 - toward * 0.03
		var ready := chest + Vector3(side.x, 0, side.y) * 0.3 + Vector3(0, 0.32, 0) * p.tall
		p.hands = {near_head: [q.spots["neck"] + Vector3(side.x, 0, side.y) * 0.07 - Vector3(0, 0.02, 0), lift], other: [ready.lerp(give + Vector3(0, 0.07 * tip, 0), smoothstep(KNEEL_T, LIFT_T + 0.1, t)), smoothstep(0.3, KNEEL_T, t) * (1.0 - high * 2.0)]}
	else:
		var at := chest + Vector3(0, 0.05 - 0.075 * beat, 0) * p.tall
		p.hands = {"al": [at + left * 0.035, high], "ar": [at - left * 0.035 + Vector3(0, 0.035, 0), high]}
	# the flask tips as he drinks, and the green sinks in it
	var fl: Node3D = u["flask"]
	if is_instance_valid(fl):
		fl.visible = t > 0.35 and t < DRINK_T + 0.25
		var hand := _hand(p, other)
		var lie := Vector3(-side.x, 0, -side.y)
		var mouthward := (mouth - hand).normalized() if mouth.distance_to(hand) > 0.02 else lie
		var up := Vector3.UP.slerp((mouthward + Vector3(0, -0.45, 0)).normalized(), tip * 0.95).normalized()
		var x := up.cross(toward).normalized()
		fl.global_transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * 1.5), hand + up * 0.06)
		(fl.get_node("drink") as Node3D).scale.y = clampf(1.0 - smoothstep(LIFT_T + 0.3, DRINK_T - 0.2, t) * 0.9, 0.05, 1.0)
	for g in [LIFT_T + 0.35, LIFT_T + 0.8, LIFT_T + 1.25]:
		if was < g and t >= g:
			Sfx.at(mouth, "tgulp")
			if host.cam.global_position.distance_to(mouth) < 20.0:
				_drops(mouth, toward)
	if was < PRESS_T and t >= PRESS_T:
		Sfx.at(mouth, "tgasp")
	if t >= SAVE_T:
		stop_save(u)
		rise(o, u)

func _hand(p: TrojanPose, k: String) -> Vector3:
	return p.spots.get(k, p.holder.global_position + Vector3(0, 1, 0))

## He is saved: up from where he lies, with half his health.
func rise(o: Dictionary, by: Dictionary) -> void:
	var f: Fighter3D = o["f"]
	said["save"] += 1
	o["dead_t"] = 0.0
	o["by"] = {}
	o["by_aid"] = {}
	o["hit_t"] = 9.0
	stow(o, "")
	f.hp = f.max_hp * SAVED
	f.state = "hurt"
	f.cur = ""
	f.play("idle", 1.0, 0.05)
	var kind: String = host.kinds.rise(o)
	if kind != "":
		f.cur = ""
		f.styles["rise"] = "t/" + kind
		f.play("rise", float(TrojanMotion.info(kind)["long"]) / TrojanKinds.RISE_T, 0.0)
		f.busy = TrojanKinds.RISE_T
		f.dodge_t = f.busy          # nobody strikes him while he gets up
	else:
		if f.tumble != null:
			f.tumble.at = 1.0
			f.tumble.roll = -1.0
			f.down_t = f.rise_t() + 0.1
		f.busy = f.rise_t() + 0.1
	f.was_down = true
	f.steady = f.busy + 1.0
	(o["pose"] as TrojanPose).stop()
	(o["pose"] as TrojanPose).slowly = kind != ""
	host.bump.clear(o)
	Bits3D.rise(host.world, f.holder.global_position, Color(0.4, 1.0, 0.5), 22, 0.9)
	Sfx.at(f.holder.global_position, "potion_heal")
	host.tell("%s saved %s" % [by["name"], o["name"]], o["team"])

## A few green drops run off his lips.
func _drops(mouth: Vector3, back: Vector3) -> void:
	for i in 3:
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = randf_range(0.01, 0.018)
		m.height = m.radius * 2.6
		m.radial_segments = 6
		m.rings = 3
		mi.mesh = m
		var s := StandardMaterial3D.new()
		s.albedo_color = Color("#35d86a")
		s.emission_enabled = true
		s.emission = Color("#35d86a")
		mi.material_override = s
		host.world.add_child(mi)
		var at := mouth + Vector3(randf_range(-0.03, 0.03), 0.03, randf_range(-0.03, 0.03))
		mi.global_position = at
		var v := back.cross(Vector3.UP) * randf_range(-0.5, 0.5) + Vector3(0, randf_range(0.3, 0.8), 0) - back * randf_range(0.0, 0.3)
		var tw := mi.create_tween()
		tw.tween_method(func(q: float): mi.global_position = at + v * q + Vector3(0, -4.9 * q * q, 0), 0.0, 0.34, 0.34)
		tw.tween_callback(mi.queue_free)

## A little clay-green bottle with a neck and a gold ring.
func _flask() -> Node3D:
	var n := Node3D.new()
	var put := func(into: Node3D, r0: float, r1: float, h: float, y: float, c: Color, glow := 0.0, metal := 0.0) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = r1
		m.bottom_radius = r0
		m.height = h
		m.radial_segments = 12
		m.rings = 1
		mi.mesh = m
		var s := StandardMaterial3D.new()
		s.albedo_color = c
		s.roughness = 0.25
		s.metallic = metal
		if c.a < 1.0:
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			s.emission_enabled = true
			s.emission = c
			s.emission_energy_multiplier = glow
		mi.material_override = s
		mi.position.y = y
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(mi)
		return mi
	n.scale = Vector3.ONE * 1.5        # a little larger than life, so that it is seen from behind
	var glass := Color(0.75, 0.95, 0.85, 0.35)
	put.call(n, 0.045, 0.062, 0.05, -0.055, glass)
	put.call(n, 0.062, 0.03, 0.07, 0.005, glass)
	put.call(n, 0.022, 0.022, 0.06, 0.07, glass)
	put.call(n, 0.03, 0.03, 0.014, 0.045, Color("#d9a63a"), 0.0, 0.8)
	put.call(n, 0.03, 0.03, 0.014, 0.1, Color("#d9a63a"), 0.0, 0.8)
	var d := Node3D.new()
	d.name = "drink"
	d.position.y = -0.078
	n.add_child(d)
	put.call(d, 0.042, 0.057, 0.045, 0.024, Color("#35d86a"), 1.2)
	put.call(d, 0.056, 0.032, 0.05, 0.072, Color("#35d86a"), 1.2)
	n.visible = false
	host.world.add_child(n)
	return n

# ---------------------------------------------------------------- the dodge

func can_roll(u: Dictionary) -> bool:
	return host.alive(u) and not host.riding(u) and float(u["roll_cd"]) <= 0.0 and not busy(u) and (u["f"] as Fighter3D).can_act() and u["pose"] != null

## How far he can throw himself that way; under ROLL_LEAST the button is out (Yahya, Jan 2 2027).
func room(u: Dictionary, way: Vector2) -> float:
	return TrojanMap.room(host.flat(u), way, float(u["y"]), int(u["team"]), ROLL_FAR, float(host.gates[u["team"]]))

## `front`: where his eyes are; the kind of dodge goes by it (TrojanKinds).
func roll(u: Dictionary, way: Vector2, front := Vector2.ZERO) -> bool:
	if not can_roll(u):
		return false
	_leave(u)
	var f: Fighter3D = u["f"]
	if way.length() < 0.2:
		way = Vector2(f.forward().x, f.forward().z)
	way = way.normalized()
	var far := room(u, way)
	if far < ROLL_LEAST:
		return false
	u["roll_far"] = far
	u["roll_v"] = way
	u["roll_t"] = 0.0
	var kind: String = host.kinds.dodge(u, way, front if front.length() > 0.1 else way)
	var long := float(TrojanKinds.DODGES[kind][0])
	u["roll_kind"] = kind
	u["roll_long"] = long
	u["roll_face"] = atan2(way.x, way.y) + (PI if kind == "flip_back" else 0.0)
	u["roll_cd"] = host.traits.roll_wait(u) + long
	u["mount"] = 0.0
	f.guard = false
	f.holder.rotation.y = u["roll_face"]
	f.state = "hurt"
	f.busy = long
	f.cur = ""
	if kind == "roll":
		f.play("idle", 1.0, 0.08)
		(u["pose"] as TrojanPose).start("roll")
	else:
		f.styles["dodge"] = "t/" + kind
		f.play("dodge", float(TrojanMotion.info(kind)["long"]) * float(TrojanKinds.DODGES[kind][1]) / long, 0.1)
	f.dodge_t = ROLL_T * 0.9          # the same mercy for every kind
	said["roll"] += 1
	Sfx.at(f.holder.global_position, "troll")
	return true

func _roll_tick(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	var was: float = float(u["roll_t"]) / float(u["roll_long"])
	u["roll_t"] = float(u["roll_t"]) + dt
	var now := minf(1.0, float(u["roll_t"]) / float(u["roll_long"]))
	var v: Vector2 = u["roll_v"] * float(u["roll_far"]) * (sin(now * PI * 0.5) - sin(was * PI * 0.5)) * (0.62 if TrojanMap.in_river(host.flat(u)) else 1.0)
	f.holder.position += Vector3(v.x, 0, v.y)
	f.holder.rotation.y = lerp_angle(f.holder.rotation.y, u["roll_face"], 0.5)
	if u["roll_kind"] == "roll":
		(u["pose"] as TrojanPose).go = now
	if was < 0.4 and now >= 0.4 and float(u["y"]) < 0.3 and host.cam.global_position.distance_to(f.holder.global_position) < 24.0:
		Bits3D.dirt(host.world, f.holder.global_position, 7, 0.6)
	if now > 0.94:
		(u["pose"] as TrojanPose).want = 0.0
	if now >= 1.0:
		u["roll_t"] = -1.0

# ---------------------------------------------------------------- hands on the cart

func spot(i: int) -> Vector2:
	return _on_cart(SPOTS[i].x, SPOTS[i].y)

func _on_cart(across: float, along: float) -> Vector2:
	var a := host.horse.rotation.y
	return host.horse.flat() + Vector2(cos(a), -sin(a)) * across + Vector2(sin(a), cos(a)) * along

func free_spot(u: Dictionary, far: float) -> int:
	if host.rider.is_empty() or host.rider["team"] != u["team"] or host.riding(u) or float(u["y"]) > 1.2 or u["pose"] == null or u["spear"] != null:
		return -1
	var best := -1
	for i in SPOTS.size():
		if host.units.any(func(o): return int(o["push"]) == i):
			continue
		var d := host.flat(u).distance_to(spot(i))
		if d < far and (best < 0 or d < host.flat(u).distance_to(spot(best))):
			best = i
	return best

func lean(u: Dictionary, i: int) -> void:
	u["push"] = i
	said["push"] += 1
	(u["pose"] as TrojanPose).start("push")
	var kind: String = host.kinds.push(u)
	if kind != "":
		(u["pose"] as TrojanPose).bend = 0.0
	host.kinds.wear(u, "walk", kind)
	stow(u, "back")
	Sfx.at((u["f"] as Fighter3D).holder.global_position, "tkneel")

func _leave(u: Dictionary) -> void:
	u["still"] = 0.0
	if int(u["push"]) < 0:
		return
	u["push"] = -1
	u["ease"] = 0.8
	stow(u, "")
	(u["pose"] as TrojanPose).stop()

func leave(u: Dictionary) -> void:
	_leave(u)

func _push_tick(u: Dictionary, dt: float) -> void:
	var f: Fighter3D = u["f"]
	if host.rider.is_empty() or host.rider["team"] != u["team"] or not host.alive(u) or not f.can_act() or f.guard or float(u["hit_t"]) < 0.3 or host.over != "":
		_leave(u)
		return
	var to := spot(int(u["push"]))
	var p := host.flat(u).lerp(to, 1.0 - exp(-dt * 8.0))
	f.holder.position.x = p.x
	f.holder.position.z = p.y
	var a := host.horse.rotation.y
	f.holder.rotation.y = lerp_angle(f.holder.rotation.y, a, 1.0 - exp(-dt * 10.0))
	var v := host.horse.pace.length()
	if u["push_kind"] != "":      # the legs of a man who really pushes; they stop when the cart stops
		f.play("walk", clampf(v / float(f.styles.get("walk_pace", 1.0)), 0.45, 1.6) if v > 0.12 else 0.04, 0.3)
	else:
		f.play("walk" if v > 0.12 else "idle", clampf(v / 1.52 * 1.35, 0.45, 1.4) if v > 0.12 else 1.0, 0.25)
	var x := (SPOTS[int(u["push"])] as Vector2).x
	var y := host.horse.position.y + EDGE.x
	var l := _on_cart(x + 0.23, EDGE.y - 0.05)
	var r := _on_cart(x - 0.23, EDGE.y - 0.05)
	(u["pose"] as TrojanPose).hands = {"al": [Vector3(l.x, y, l.y), 1.0], "ar": [Vector3(r.x, y, r.y), 1.0]}

# ---------------------------------------------------------------- the computer's men

## With every thought: is there a mate to save, is there room at the cart?
func plan(u: Dictionary, foes: Array) -> void:
	u["help"] = {}
	u["hands"] = false
	if not u["bot"] or host.riding(u):
		return
	var p := host.flat(u)
	var near := host._nearest(foes, p)
	if near.is_empty() or host.flat(near).distance_to(p) > 7.0:
		for o in host.units:
			if not can_save(u, o) or host.flat(o).distance_to(p) > 13.0 or float(o["dead_t"]) < host.flat(o).distance_to(p) / 5.0 + 1.0:
				continue
			var by := host._nearest(foes, host.flat(o))
			if by.is_empty() or host.flat(by).distance_to(host.flat(o)) > 7.0:
				if not host.units.any(func(x): return x["f"] != u["f"] and x["team"] == u["team"] and not (x["help"] as Dictionary).is_empty() and x["help"]["f"] == o["f"]):
					u["help"] = o
					return
	u["hands"] = not host.rider.is_empty() and host.rider["team"] == u["team"] and not host.shooter(u) and (near.is_empty() or host.flat(near).distance_to(p) > 10.0) \
		and host.units.filter(func(x): return int(x["push"]) >= 0 and x["bot"]).size() < 2

## Before he fights or walks. True when this takes his moment.
func bot(u: Dictionary, dt: float) -> bool:
	var f: Fighter3D = u["f"]
	if not (u["aid"] as Dictionary).is_empty() or float(u["roll_t"]) >= 0.0:
		return true
	f.guard = false
	var near: Dictionary = u["foe"]
	var d := 99.0 if near.is_empty() or not host.alive(near) else host.flat(near).distance_to(host.flat(u))
	if int(u["push"]) >= 0:
		if d > 8.0:
			return true
		_leave(u)
	# a blow on its way: one in three slips aside, one without a shield far more often
	if d < 3.4 and can_roll(u):
		var ff: Fighter3D = near["f"]
		if ff.state == "attack" and ff.foe == f and host.rng.randf() < dt * (3.0 if u["bare"] else 0.9):
			var v := (host.flat(u) - host.flat(near)).normalized()
			return roll(u, v.orthogonal() * float(u["strafe"]) + v * 0.5, -v)
	var o: Dictionary = u["help"]
	if not o.is_empty():
		if d < 5.0 or not can_save(u, o):
			u["help"] = {}
		elif host.flat(u).distance_to(host.flat(o)) < 1.9:
			u["help"] = {}
			return save(u, o)
		else:
			host._go(u, host.flat(o), dt)
			return true
	if u["hands"] and d > 10.0:
		var i := free_spot(u, 30.0)
		if i >= 0:
			if host.flat(u).distance_to(spot(i)) < 1.4:
				lean(u, i)
			else:
				host._go(u, _on_cart((SPOTS[i] as Vector2).x, -4.4), dt)
			return true
	return false

# ---------------------------------------------------------------- the shield

## It has stopped too much: it flies apart along its cracks.
var break_as := -1              # tests and films: this way of breaking
var broke_as := [0, 0, 0]
func shatter(u: Dictionary, from: Vector3) -> void:
	var f: Fighter3D = u["f"]
	if u["bare"] or not has_shield(f):
		return
	said["break"] += 1
	u["bare"] = true
	f.guard = false
	var pivot: Node3D = f.holder.get_meta("attach_shield")
	if host.cam.global_position.distance_to(pivot.global_position) < 40.0 and pivot.is_visible_in_tree():
		# in pieces, split in two, or struck whole out of his hand
		var way := randi() % 3 if not host.kinds.off else 0
		if break_as >= 0:
			way = break_as
		broke_as[way] += 1
		_shards(pivot, f.forward(), from, [4 if Bits3D.lite else 6, 2, 1][way])
	_hands(u)
	Sfx.at(pivot.global_position, "tshield_break")
	host.kinds.react(u, ["hit_chest", "hit_head", "hit_back"][randi() % 3] if not host.kinds.off else "")
	f.stun(0.5)
	if u["f"] == host.me["f"]:
		host.shake = maxf(host.shake, 0.5)
		host.say("YOUR SHIELD IS BROKEN", 2.0)

static func has_shield(f: Fighter3D) -> bool:
	return f.holder.has_meta("attach_shield") and not bool((f.holder.get_meta("def", {}) as Dictionary).get("two_swords", false))

const SHARD := """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 mid;
uniform vec3 ax;
uniform vec3 ay;
uniform float from_a;
uniform float to_a;
uniform float far;
varying vec2 q;
void vertex() { vec3 p = VERTEX - mid; q = vec2(dot(p, ax), dot(p, ay)) / far; }
void fragment() {
	float r = length(q);
	float a = atan(q.y, q.x) + 0.16 * sin(r * 13.0) + 0.1 * sin(r * 31.0 + 2.0);
	a = mod(a, 6.28318);
	if (from_a < to_a ? (a < from_a || a > to_a) : (a < from_a && a > to_a)) discard;
	vec3 c = texture(tex, UV).rgb * tint.rgb;
	float e = min(abs(a - from_a), abs(a - to_a)) * r;
	c = mix(vec3(0.42, 0.27, 0.14), c, smoothstep(0.02, 0.06, e));
	ALBEDO = FRONT_FACING ? c : vec3(0.3, 0.19, 0.1);
	ROUGHNESS = 0.7;
}"""

static var _shard_sh: Shader

func _shards(pivot: Node3D, ahead: Vector3, from: Vector3, n := 6) -> void:
	if _shard_sh == null:
		_shard_sh = Shader.new()
		_shard_sh.code = SHARD
	var cuts := []
	for i in n:
		cuts.append(fmod(TAU * i / n + randf_range(-0.3, 0.3) + TAU, TAU))
	cuts.sort()
	for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh is ImmediateMesh:      # the blade's trail is no part of it
			continue
		var box := mi.mesh.get_aabb()
		var ax := [0, 1, 2]
		ax.sort_custom(func(p, q): return box.size[p] > box.size[q])
		if box.size[ax[0]] * mi.global_transform.basis.get_scale().x < 0.25:
			continue
		var m: Material = mi.get_active_material(0)
		var e := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for i in n:
			var c := MeshInstance3D.new()
			c.mesh = mi.mesh
			var s := ShaderMaterial.new()
			s.shader = _shard_sh
			if m is BaseMaterial3D:
				if (m as BaseMaterial3D).albedo_texture != null:
					s.set_shader_parameter("tex", (m as BaseMaterial3D).albedo_texture)
				s.set_shader_parameter("tint", (m as BaseMaterial3D).albedo_color)
			s.set_shader_parameter("mid", box.get_center())
			s.set_shader_parameter("ax", e[ax[0]])
			s.set_shader_parameter("ay", e[ax[1]])
			s.set_shader_parameter("far", box.size[ax[0]] * 0.5)
			s.set_shader_parameter("from_a", cuts[i])
			s.set_shader_parameter("to_a", cuts[(i + 1) % n])
			c.material_override = s
			host.world.add_child(c)
			c.global_transform = mi.global_transform
			var a: float = (cuts[i] + cuts[(i + 1) % n] + (TAU if i == n - 1 else 0.0)) * 0.5
			var out: Vector3 = mi.global_transform.basis * (e[ax[0]] * cos(a) + e[ax[1]] * sin(a))
			_fly(c, out.normalized() * randf_range(1.4, 2.6) - from * randf_range(0.2, 0.8) + ahead * randf_range(0.2, 1.0) + Vector3(0, randf_range(1.0, 2.4), 0), box.get_center())

func _fly(c: MeshInstance3D, v: Vector3, mid: Vector3) -> void:
	var t0 := c.global_transform
	var at := t0 * mid
	var axis := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
	var spin := randf_range(5.0, 11.0)
	var floor_y := TrojanMap.height(Vector2(at.x, at.z)) + 0.06
	var land := (v.y + sqrt(maxf(0.0, v.y * v.y + 2.0 * 9.8 * maxf(0.0, at.y - floor_y)))) / 9.8
	var tw := c.create_tween()
	tw.tween_method(func(s: float):
		var k := minf(s, land)
		var p := at + v * k + Vector3(0, -4.9 * k * k, 0)
		c.global_transform = Transform3D(Basis(axis, spin * k), p) * Transform3D(Basis.IDENTITY, -at) * t0, 0.0, land + 2.5, land + 2.5)
	tw.tween_property(c, "scale", c.scale * 0.01, 0.4)
	tw.tween_callback(c.queue_free)

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	for u in host.units:
		if is_instance_valid(u["plate"]):
			(u["plate"] as TrojanShield).awake = host.cam.global_position.distance_to((u["f"] as Fighter3D).holder.global_position) < 24.0
		if not is_instance_valid(u["pose"]):      # (the tests change bodies under way)
			u["pose"] = null
			continue
		var p: TrojanPose = u["pose"]
		u["roll_cd"] = maxf(0.0, float(u["roll_cd"]) - dt)
		u["ease"] = move_toward(float(u["ease"]), 0.0, dt * 1.6)
		if p.mode == "down":
			p.go = minf(1.4, p.go + dt / (0.62 if p.go < 1.0 else 1.1))
		if float(u["roll_t"]) >= 0.0:
			if (u["f"] as Fighter3D).alive():
				_roll_tick(u, dt)
			else:
				u["roll_t"] = -1.0
		if not (u["aid"] as Dictionary).is_empty():
			_save_tick(u, dt)
		if int(u["push"]) >= 0:
			_push_tick(u, dt)
		if u["bare"] and host.alive(u) and host.safe(u):
			mend(u)
		p.live(dt)

## At home a new shield waits for him.
func mend(u: Dictionary) -> void:
	u["bare"] = false
	var w: TrojanWounds = host.hurt.wounds.get(u["f"])
	if w != null:
		w.wear = 0.0
		w.sh_step = 0
	_hands(u)
	Sfx.at((u["f"] as Fighter3D).holder.global_position, "guard_up")
	if u["f"] == host.me["f"]:
		host.say("A NEW SHIELD", 1.6)
