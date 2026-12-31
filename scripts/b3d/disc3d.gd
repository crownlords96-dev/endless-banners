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

static func in_hand(f: Fighter3D, on: bool) -> void:
	if is_instance_valid(f.holder) and f.holder.has_meta("attach_weapon"):
		(f.holder.get_meta("attach_weapon") as Node3D).visible = on

static func hand(f: Fighter3D) -> Vector3:
	return (f.holder.get_meta("attach_weapon") as Node3D).global_position

## The disc for the air: "ring" (its first child) is what spins.
static func make(f: Fighter3D, heavy: bool) -> Node3D:
	var pivot: Node3D = f.holder.get_meta("attach_weapon")
	var at: Dictionary = (f.holder.get_meta("def", {}) as Dictionary).get("attach", {}).get("weapon", {})
	var root := Node3D.new()
	var ring := Node3D.new()
	root.add_child(ring)
	var lay := Node3D.new()          # the model stands up: lay it flat
	lay.rotation.x = -PI * 0.5
	lay.scale = Vector3.ONE * float(at.get("size", 0.7)) / maxf(0.000001, float(pivot.get_meta("longest"))) * (1.2 if heavy else 1.0)
	ring.add_child(lay)
	lay.add_child(pivot.get_child(0).duplicate())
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
	var to := hand(f) - (a["pos"] as Vector3)
	var left := AIR - float(a["age"])
	var sp := clampf(to.length() / maxf(0.03, left), BACK[0], BACK[1])
	if to.length() <= sp * dt + 0.15:
		return true
	a["vel"] = to.normalized() * sp
	a["pos"] += a["vel"] * dt
	return false
