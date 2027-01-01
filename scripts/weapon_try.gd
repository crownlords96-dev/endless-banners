extends SubViewportContainer
## The Weapons page's TRY: the commander steps on the podium and strikes a straw dummy with
## his weapon, in the look and the effect that are being tried on, owned or not. Two blows
## and a heavy one (arrows for an archer), again and again until the player cancels. It fills
## the screen; the page hides everything else (Yahya, Jan 2).

const STRAW := "res://assets/3d/fx/kusunoki_ult_straw.glb"
const ARROW := "res://assets/3d/chars/arrow.glb"
const MOVES := ["strike", "strike", "heavy"]
const PX := 140.0           # page pixels for one metre: both stay on the podium while he lunges
const TILT := 0.2           # the podium in the picture is seen from this far above
const SHOT := 11.0          # an arrow's metres a second: slower than in a fight, to be seen

var world: Node3D
var man: Fighter3D
var straw: Node3D
var shots := []
var stuck := []
var step := 0
var wait := 0.45
var clock := 0.0
var lean := 0.0             # how far the dummy is knocked back, and how fast it swings
var lean_v := 0.0
var was := Vector3.ZERO     # the blade a moment ago, for the way it cuts
var way := Vector3.DOWN
var tip: Node3D
var cam: Camera3D
var front := Vector3.BACK   # from the dummy to the eye

## rig: his 3D character.
func setup(rig: String, look: String, fx: String, room: SubViewport) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(room)
	world = Node3D.new()
	room.add_child(world)
	var far := String(Char3D.def(rig).get("style", "melee")) == "bow"
	var gap := 1.85 if far else 1.55
	man = Fighter3D.new(rig, world, Vector3(0.2 - gap * 0.5, 0, 0), PI * 0.5)
	man.on_swing = _swing
	man.on_shoot = _shoot
	Wfx3D.wear(man, fx)
	SwordTrail3D.setup(man)
	WeaponLook3D.wear(man.holder, look)
	Polish3D.rim(man.holder, _col())
	# over a see-through room the rim light would paint the ribbon's empty parts black
	for t in man.holder.get_meta("trails", []):
		(t as MeshInstance3D).material_overlay = null
	straw = Node3D.new()
	straw.position = Vector3(0.2 + gap * 0.5, 0, 0)    # his lunge reaches further back
	world.add_child(straw)
	var s: Node3D = load(STRAW).instantiate()
	s.scale = Vector3.ONE * 1.6
	s.rotation.y = 0.9        # its bow points away from him, to the front
	straw.add_child(s)
	Polish3D.shade(straw)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 30.0
	world.add_child(cam)

## The podium's middle stands `at` this place of the screen, one page pixel is `k` of it.
func layout(at: Vector2, k: float) -> void:
	var m := 1.0 / (PX * k)
	cam.size = maxf(0.1, size.y * m)
	var b := Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -TILT)
	front = Vector3(b.z.x, 0, b.z.z).normalized()
	cam.transform = Transform3D(b, b.y * (at.y - size.y * 0.5) * m - b.x * (at.x - size.x * 0.5) * m + b.z * 8.0)

func _col() -> Color:
	return man.holder.get_meta("trail_color", Color(1.0, 0.72, 0.35))

func _process(dt: float) -> void:
	if man == null or cam == null:
		return
	dt = minf(dt, 0.05)
	clock += dt
	man.tick(dt)
	SwordTrail3D.tick(man)
	WeaponLook3D.tick(man.holder, world, dt)
	_blade()
	_fly(dt)
	# the dummy swings back up like a spring
	lean_v += (-lean * 90.0 - lean_v * 7.0) * dt
	lean += lean_v * dt
	straw.rotation.z = -lean
	if man.busy > 0.0 or not shots.is_empty():
		return
	wait -= dt
	if wait > 0.0:
		return
	if man.attack(MOVES[step]):
		step = (step + 1) % MOVES.size()
		wait = 0.3 if step > 0 else 1.1

func _blade() -> void:
	if tip == null:
		for mi in _meshes():
			tip = mi
			break
	if tip == null or not is_instance_valid(tip):
		return
	var at: Vector3 = tip.global_transform * (tip as MeshInstance3D).get_aabb().get_center()
	if was != Vector3.ZERO and at.distance_to(was) > 0.004:
		way = (at - was).normalized()
	was = at

func _meshes() -> Array:
	var p := Char3D.striker(man.holder, man.move_now)
	return p.find_children("*", "MeshInstance3D", true, false) if p != null else []

func _swing(_f: Fighter3D, move: String) -> void:
	var big := move == "heavy"
	var at := straw.global_position + front * 0.3 + Vector3(-0.12, clampf(was.y, 0.85, 1.15), 0)
	_hurt(at, way, 1.0 if big else 0.72, "hit_mace_heavy" if man.blunt() else ("hit_axe_heavy" if man.axe() else "hit_sword"))

func _hurt(at: Vector3, sweep: Vector3, big: float, snd: String) -> void:
	var out := Vector3(-1, 0, 0.35).normalized()
	var pal: Array = man.holder.get_meta("fx_pal", [])
	var sig := Sign3D.kind_of(man)
	Fx3D.play(world, "hit", at, out, "burst", 0.0, big)
	Bits3D.sparks(world, at, out, _col(), 12 if big >= 1.0 else 7, 4.0)
	Bits3D.sparks(world, at, out, Color("#d9b25a"), 9, 2.6)       # bits of straw
	if man.style == "bow":
		Bits3D.star(world, at, out, _col(), 0.6, Vector3.ZERO, false, "sword" if Disc3D.throws(man) else "arrow")
	elif sig != "" and pal.size() == 3:
		Sign3D.play(world, sig, at, straw.global_position, out, sweep, pal, big * 0.8)
	else:
		Bits3D.star(world, at, out, _col(), big * 0.8, sweep, false, _kind(), pal)
	# the northern lights stand up behind his whole body, not over his head; the rest flies off the wound
	if Wfx3D.of(man) == "aurora":
		Wfx3D.burst(world, man, straw.global_position - front * 0.22 + Vector3(0, -0.02, 0), front.cross(Vector3.UP), big * 1.8)
	else:
		Wfx3D.burst(world, man, at, sweep, big)
	WeaponLook3D.flare(man.holder, big + 0.1)
	lean_v += 3.4 * big
	if not Sfx.own(man.id, "hit"):
		Sfx.play(snd)

func _kind() -> String:
	if man.blunt() or man.axe():
		return "heavy"
	var d: Dictionary = man.holder.get_meta("def", {})
	var w := (String(d.get("weapon", "")) + String(d.get("attach", {}).get("weapon", {}).get("file", ""))).to_lower()
	return "spear" if w.contains("spear") or w.contains("trident") else "sword"

func _shoot(_f: Fighter3D, heavy: bool) -> void:
	var node: Node3D
	if Disc3D.throws(man):
		node = Disc3D.make(man, heavy)
	else:
		node = Node3D.new()
		var file := String(man.holder.get_meta("def", {}).get("arrow", ARROW))
		if ResourceLoader.exists(file):
			node.add_child((load(file) as PackedScene).instantiate())
	world.add_child(node)
	var from := man.muzzle()
	var to := straw.global_position + Vector3(-0.1, [1.15, 0.95, 1.3][(step + 2) % 3], 0.0)
	node.global_position = from
	node.look_at(to)
	Bits3D.arrow_trail(node, heavy)
	shots.append({"node": node, "to": to, "heavy": heavy})

func _fly(dt: float) -> void:
	for s: Dictionary in shots.duplicate():
		var n: Node3D = s["node"]
		n.global_position = n.global_position.move_toward(s["to"], SHOT * dt)
		if n.global_position.distance_to(s["to"]) > 0.05:
			continue
		shots.erase(s)
		_hurt(s["to"] + Vector3(-0.1, 0, 0), Vector3.RIGHT, 1.0 if s["heavy"] else 0.72, "hit_arrow")
		if Disc3D.throws(man):
			n.queue_free()
		else:
			# it stays in the straw, its head a little inside
			n.reparent(straw)
			stuck.append(n)
			if stuck.size() > 3:
				(stuck.pop_front() as Node3D).queue_free()
			n.translate_object_local(Vector3(0, 0, -0.22))
