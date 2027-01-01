class_name Disc3D
## A thrown ring blade (the Chakram thrower, Dec 31): it leaves his hand flat and spinning,
## flies straight at the mark, cuts whoever it meets, turns round and comes back into his hand.
## A character throws when his def says "throws": true (his style stays "bow": he keeps his
## distance and aims like an archer). The disc in the air is a copy of the one in his hand,
## which is hidden until it is back.

const SPEED := 27.0          # out
const BACK := [13.0, 36.0]   # back: as fast as it must to be there for his catch, within this
const AIR := 0.72            # seconds from the throw to his catching move (tools/b3d_pole.py, disc=1)
const FAR := 22.0            # it turns round here if it met nothing
const HALF := 0.25           # half its cutting width
const SPIN := 26.0           # radians a second

static func throws(f: Fighter3D) -> bool:
	return bool((f.holder.get_meta("def", {}) as Dictionary).get("throws", false)) and f.holder.has_meta("attach_weapon")

static func two(f: Fighter3D) -> bool:
	return throws(f) and f.holder.has_meta("attach_shield")

## He holds two: "weapon" is the right hand's, "shield" the left hand's (def "two_swords").
## The left one flies on every other strike and on the skill.
static func slot_of(f: Fighter3D) -> String:
	if f.move_now in ["strike2", "skill1"] and f.lone <= 0.0 and f.holder.has_meta("attach_shield"):
		return "shield"
	return "weapon"

## How his weapon flies (def "flight"): "disc" spins flat and comes back (ring, throwing stick);
## "star" spins flat, "knife" turns over and over, "dart" goes straight on its point. These three
## stay where they strike and he draws a new one, in the same moment a disc would be back.
static func flight(f: Fighter3D) -> String:
	return str((f.holder.get_meta("def", {}) as Dictionary).get("flight", "disc"))

static func size(f: Fighter3D, slot: String) -> float:
	return float((f.holder.get_meta("def", {}) as Dictionary).get("attach", {}).get(slot, {}).get("size", 0.7))

## Turns the thing in the air for this frame.
static func turn(a: Dictionary, dt: float) -> void:
	var node: Node3D = a["node"]
	if node.get_child_count() == 0:
		return
	var ring := node.get_child(0) as Node3D
	match flight(a["from"]):
		"knife":
			node.look_at_from_position(node.global_position, node.global_position + (a["vel"] as Vector3), Vector3.UP)
			ring.rotate_x(-SPIN * 0.7 * dt)
		"dart":
			node.look_at_from_position(node.global_position, node.global_position + (a["vel"] as Vector3), Vector3.UP)
			ring.rotate_z(9.0 * dt)
		_:
			ring.rotate_y(SPIN * dt)

## It has struck (or missed) and does not come back: from here on only his hand waits for the new
## one. In a body it drops to the sand, in a wall or the sand it stays on its point for a moment.
static func spent(a: Dictionary, into: Node3D, body: bool) -> void:
	var node: Node3D = a["node"]
	var at := node.global_position
	var dir := (a["vel"] as Vector3).normalized()
	for c in node.get_children():
		if c is CPUParticles3D:
			c.emitting = false
		elif c is OmniLight3D:
			c.visible = false
	var ring := node.get_child(0) as Node3D
	var tw := node.create_tween()
	if body:
		var back := -Vector3(dir.x, 0, dir.z).normalized() * randf_range(0.3, 0.8)
		var land := sqrt(maxf(0.05, at.y - 0.04) * 2.0 / 11.0)
		var spin := Vector3(randf_range(-8, 8), randf_range(-8, 8), 0)
		var was := ring.rotation
		tw.tween_method(func(t: float) -> void:
			node.global_position = Vector3(at.x, at.y - 5.5 * t * t, at.z) + back * (t / land)
			ring.rotation = was + spin * t, 0.0, land, land)
		tw.tween_callback(func() -> void:
			node.rotation = Vector3(0, randf() * TAU, 0)
			ring.rotation = Vector3.ZERO)
	else:
		if absf(dir.y) < 0.98:
			node.look_at_from_position(at - dir * size(a["from"], a["slot"]) * 0.32, at + dir, Vector3.UP)
		ring.rotation = Vector3(0, 0, PI * 0.5 if flight(a["from"]) == "star" else 0.0)
		tw.tween_interval(0.01)
	tw.tween_interval(2.2)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(node.queue_free)
	var none := Node3D.new()
	into.add_child(none)
	a["node"] = none
	a["new"] = true

static func in_hand(f: Fighter3D, on: bool, slot := "weapon") -> void:
	if is_instance_valid(f.holder) and f.holder.has_meta("attach_" + slot):
		(f.holder.get_meta("attach_" + slot) as Node3D).visible = on and not (slot == "shield" and f.lone > 0.0)

static func hand(f: Fighter3D, slot := "weapon") -> Vector3:
	return (f.holder.get_meta("attach_" + slot) as Node3D).global_position

## The disc for the air: "ring" (its first child) is what spins.
static func make(f: Fighter3D, heavy: bool, slot := "weapon") -> Node3D:
	var pivot: Node3D = f.holder.get_meta("attach_" + slot)
	var at: Dictionary = (f.holder.get_meta("def", {}) as Dictionary).get("attach", {}).get(slot, {})
	var root := Node3D.new()
	var ring := Node3D.new()
	root.add_child(ring)
	var lay := Node3D.new()          # the model stands up: lay it flat
	lay.rotation.x = -PI * 0.5
	lay.scale = Vector3.ONE * float(at.get("size", 0.7)) / maxf(0.000001, float(pivot.get_meta("longest"))) * (1.2 if heavy else 1.0)
	ring.add_child(lay)
	lay.add_child(pivot.get_child(0).duplicate())
	if flight(f) in ["disc", "star"]:
		root.rotation.z = -0.22
	if heavy:
		var gl := OmniLight3D.new()
		gl.light_color = f.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))
		gl.light_energy = 1.6
		gl.omni_range = 2.4
		root.add_child(gl)
	return root

## One frame on the way back. True when it is in his hand again.
static func home(a: Dictionary, dt: float) -> bool:
	var f: Fighter3D = a["from"]
	var to := hand(f, a["slot"]) - (a["pos"] as Vector3)
	var left := AIR - float(a["age"])
	var sp := clampf(to.length() / maxf(0.03, left), BACK[0], BACK[1])
	if to.length() <= sp * dt + 0.15:
		return true
	a["vel"] = to.normalized() * sp
	a["pos"] += a["vel"] * dt
	return false

# ---------------- the skill: a disc that stays in the enemy (Yahya, Jan 1) ----------------
## It bites, stays in his body and bleeds him until it breaks; the thrower fights on with the
## other one until he has a new one.
const BITE := 12.0           # the hit itself
const BLEED := 4.0           # life a second while it is in him
const HOLD := 6.0            # seconds until it breaks
const BURST := 8.0           # the last bit, as it breaks
const MEND := 10.0           # seconds with one disc after that; 0 = none until the next round

## What each civilization's weapon does of its own (def "civ"); what is not written is as above.
## Each takes about 40 life in all, so none is simply better than another.
const TRAITS := {
	"arabia": {"bleed": 10.0, "hold": 3.0, "burst": 4.0},                    # bleeds fast
	"japan": {"stars": 3, "bite": 5.0, "bleed": 1.0, "burst": 4.0},         # three at once, each of these
	"china": {"burst": 4.0, "mend": 4.0},                                    # a new one soon
	"korea": {"bleed": 3.5, "burst": 6.0, "drag": 0.6},                      # he walks slowly
	"ottomans": {"burst": 4.0, "leech": 0.5},                                # half the bleeding heals the thrower
	"byzantium": {"bite": 10.0, "burst": 6.0, "pierce": true},               # a raised guard does not keep it out
	"sparta": {"bite": 26.0, "bleed": 2.0, "hold": 5.0},                     # a hard blow, little bleeding
	"egypt": {"bite": 16.0, "twice": true},                                  # goes through, cuts again on its way home
	"spain": {"bleed": 3.0, "burst": 6.0, "drain": 6.0},                     # takes his energy, a second
	"scotland": {"bite": 10.0, "bleed": 2.0, "hold": 5.0, "burst": 24.0},    # breaks with a hard burst
}
const PLAIN := {"stars": 1, "bite": BITE, "bleed": BLEED, "hold": HOLD, "burst": BURST, "mend": MEND,
	"drag": 1.0, "leech": 0.0, "pierce": false, "twice": false, "drain": 0.0}
const THROUGH := 2.4         # how far behind him the throwing stick turns round

static func own(f: Fighter3D, key: String):
	var civ := str((f.holder.get_meta("def", {}) as Dictionary).get("civ", ""))
	return (TRAITS.get(civ, {}) as Dictionary).get(key, PLAIN[key])

## Leaves the disc `node` in `victim` where it met his `zone`, flying along `vel`.
static func stick(node: Node3D, from: Fighter3D, victim: Fighter3D, zone: String, vel: Vector3) -> Dictionary:
	var skel: Skeleton3D = victim.holder.get_meta("skel")
	var dir := vel.normalized()
	var p := node.global_position
	# the part of him nearest to the disc's way
	var best := -1
	var mid := p
	var near := INF
	for nm in Char3D.ZONE_BONES[zone]:
		var bi := Char3D.bone(skel, nm)
		if bi < 0:
			continue
		var c := (skel.global_transform * skel.get_bone_global_pose(bi)).origin
		var d := (c - p).slide(dir).length()
		if d < near:
			near = d
			best = bi
			mid = c
	if best < 0:
		return {}
	var off := (p - mid).slide(dir).limit_length(0.12)
	for c in node.get_children():
		if c is CPUParticles3D:
			c.emitting = false
		elif c is OmniLight3D:
			c.light_energy = 0.3      # so near his chest its light would wash everything out
	# on its edge, a third of it inside him
	var b := Basis.looking_at(dir, Vector3.UP).rotated(dir, 0.75)
	var deep := 0.42
	if flight(from) in ["knife", "dart"]:
		b = Basis.looking_at(dir, Vector3.UP)      # on its point, the handle sticks out
		deep = size(from, "shield") * 0.6 - 0.06
		(node.get_child(0) as Node3D).rotation = Vector3.ZERO
	elif flight(from) == "star" or size(from, "shield") < 0.7:
		deep = size(from, "shield") * 0.5
	var pose := Transform3D(b, mid + off - dir * deep)
	var bone := (skel.global_transform * skel.get_bone_global_pose(best)).orthonormalized()
	return {"node": node, "from": from, "victim": victim, "bone": best, "rel": bone.affine_inverse() * pose, "t": 0.0, "drip": 0.0}

## Keeps it in the wound as he moves.
static func follow(s: Dictionary) -> void:
	var skel: Skeleton3D = s["victim"].holder.get_meta("skel")
	var bone := (skel.global_transform * skel.get_bone_global_pose(s["bone"])).orthonormalized()
	(s["node"] as Node3D).global_transform = bone * (s["rel"] as Transform3D)
	# it trembles before it breaks
	var left := float(own(s["from"], "hold")) - float(s["t"])
	if left < 1.2:
		(s["node"] as Node3D).global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012 * (1.2 - left)

## The disc flies to pieces: bits of its ring fall and lie on the sand for a moment.
static func shatter(into: Node3D, node: Node3D, col: Color, line := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.74, 0.78).lerp(col, 0.15)
	m.metallic = 0.7
	m.roughness = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := 7
	for i in n:
		var a0 := TAU * i / n + randf() * 0.15
		var a1 := a0 + TAU / n * randf_range(0.6, 0.9)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var am := (a0 + a1) * 0.5
		var c := Vector3(cos(am), 0, sin(am)) * 0.32
		var mid := Vector3(0, 0, lerpf(-0.45, 0.45, (i + 0.5) / n) * line) if line > 0.0 else c
		for k in 3:
			var q := [lerpf(a0, a1, k / 3.0), lerpf(a0, a1, (k + 1) / 3.0)]
			var v := []
			for r in [0.26, 0.375]:
				for w in q:
					v.append(Vector3(cos(w), 0, sin(w)) * r - c)
			if line > 0.0:            # a blade breaks across: bits in a row, not round a ring
				var e := line / n
				for x in 2:
					for y in 2:
						v[x * 2 + y] = Vector3(0.045 * (x * 2 - 1), 0, e * ((k + y) / 3.0 - 0.5) + 0.02 * (x if k + y in [0, 3] else 0))
			var top := Vector3(0, 0.012, 0)
			for tri in [[0, 2, 1], [1, 2, 3]]:
				for t in tri:
					st.add_vertex(v[t] + (top if t < 2 else Vector3.ZERO))
				for t in [tri[0], tri[2], tri[1]]:
					st.add_vertex(v[t] - (top if t < 2 else Vector3.ZERO))
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		into.add_child(mi)
		mi.global_transform = Transform3D(node.global_basis.orthonormalized(), node.global_transform * mid)
		var from := mi.global_position
		var v0 := (node.global_basis.orthonormalized() * (mid + Vector3(0, 0.05, 0))).normalized() * randf_range(1.6, 3.2) + Vector3(0, randf_range(1.0, 2.6), 0)
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var turn := mi.rotation
		# when it is down on the sand
		var land := (v0.y + sqrt(v0.y * v0.y + 2.0 * 11.0 * maxf(0.0, from.y - 0.04))) / 11.0
		var tw := mi.create_tween()
		tw.tween_method(func(t: float) -> void:
			mi.global_position = from + v0 * t + Vector3(0, -5.5 * t * t, 0)
			mi.rotation = turn + spin * t, 0.0, land, land)
		tw.tween_callback(func() -> void: mi.rotation = Vector3(randf_range(-0.12, 0.12), mi.rotation.y, 0.0))
		tw.tween_interval(2.5)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.4)
		tw.tween_callback(mi.queue_free)
