class_name BowString3D
extends MeshInstance3D
## The string of a bow, drawn by the game so the archer's hand can pull it. The bow model
## comes without its string (tools/b3d_bow_unstring.py); this node sits inside the bow and
## runs from one limb to the other, through the pulling hand while he draws.
## Attach entry: "string": {"a": [x,y,z], "b": [x,y,z]  ends in the bow model's own space,
##   "hand": "RightHand", "grab": [x,y,z] where the fingers hook, in that bone's space,
##   "from": 0.42 the part of the "strike" clip where the hand takes the string,
##   "pull": [x,y,z] full draw: where the fingers hold the string, from the pulling shoulder,
##     in the skeleton's space; the arm is brought there (BowDraw3D),
##   "elbow": [x,y,z] where that arm's elbow points at full draw (left out: as in the clip),
##   "rest": [x,y,z] where the arrow lies on the bow (its own space): with it an arrow is seen
##     on the string from the moment he takes it until it flies,
##   "arrow": another arrow model than the shared one,
##   "r": 0.004, "color": "#d9cfb8"}. It lets go at the clip's hit moment.

var a := Vector3.ZERO
var b := Vector3.ZERO
var grab := Vector3.ZERO
var from := 0.42
var let_go := 0.5
var r := 0.004
var skel: Skeleton3D = null
var hand := -1
var holder: Node3D = null
var k := 0.0   # 0 = at rest, 1 = on the hand
var arm: BowDraw3D = null
var rest := Vector3.ZERO     # where the arrow lies on the bow
var nocked: Node3D = null    # the arrow on the string while he draws

func setup(cfg: Dictionary, sk: Skeleton3D, hold: Node3D, hit: float) -> void:
	a = Char3D._v3(cfg.get("a", [0, 0.34, 0]))
	b = Char3D._v3(cfg.get("b", [0, -0.34, 0]))
	grab = Char3D._v3(cfg.get("grab", [0, 0, 0]))
	from = float(cfg.get("from", 0.42))
	r = float(cfg.get("r", 0.004))
	let_go = hit
	skel = sk
	holder = hold
	hand = Char3D.bone(sk, String(cfg.get("hand", "RightHand")))
	if cfg.has("pull") and hand >= 0:
		arm = BowDraw3D.new()
		arm.pull = Char3D._v3(cfg["pull"])
		arm.elbow = Char3D._v3(cfg.get("elbow", [0, 0, 0]))
		arm.bones(sk, hand)
		arm.grab = grab
		sk.add_child(arm)
	if cfg.has("rest"):
		rest = Char3D._v3(cfg["rest"])
		nocked = load(String(cfg.get("arrow", "res://assets/3d/chars/arrow.glb"))).instantiate()   # 1 m long on z, head at -z
		nocked.visible = false
		add_child(nocked)
	mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(String(cfg.get("color", "#d9cfb8")))
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw(1.0 / 60.0)

func _process(dt: float) -> void:
	_draw(dt)

func _draw(dt: float) -> void:
	var mid := (a + b) * 0.5
	var want := 0.0
	var at := mid
	var ap: AnimationPlayer = holder.get_meta("anim") if holder != null and holder.has_meta("anim") else null
	if ap != null and skel != null and hand >= 0 and is_inside_tree() and ap.assigned_animation == "strike":
		var p := ap.current_animation_position / maxf(0.01, ap.get_animation("strike").length)
		if p >= from and p < let_go:
			want = 1.0
		if arm != null:
			# the hand comes up to the string a little before it takes it, and stays a
			# moment after the arrow has gone
			arm.aim = skel.global_transform.affine_inverse() * (global_transform * mid)
			var up := smoothstep(from - 0.16, from, p) * (1.0 - smoothstep(let_go + 0.06, let_go + 0.22, p))
			arm.w = up
		at = to_local(skel.global_transform * (arm.hook if arm != null else skel.get_bone_global_pose(hand) * grab))
	elif arm != null:
		arm.w = move_toward(arm.w, 0.0, dt * 6.0)
	# the hand takes the string quickly; let go, it snaps straight
	k = move_toward(k, want, dt * (9.0 if want > k else 30.0))
	var e := k * k * (3.0 - 2.0 * k)
	var apex := mid.lerp(at, e)
	if nocked != null:
		nocked.visible = want > 0.0 and k > 0.35
		if nocked.visible:
			var tail := global_transform * apex
			var way := (global_transform * rest - tail).normalized()
			nocked.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP).scaled(Vector3.ONE * 0.95), tail + way * 0.475)
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(im, a, apex)
	_tube(im, apex, b)
	im.surface_end()

func _tube(im: ImmediateMesh, p: Vector3, q: Vector3) -> void:
	var d := q - p
	if d.length() < 0.0001:
		return
	var u := d.cross(Vector3.RIGHT if absf(d.normalized().x) < 0.9 else Vector3.UP).normalized() * r
	var v := d.cross(u).normalized() * r
	var ring := [u, v, -u, -v]
	for i in 4:
		var c0: Vector3 = ring[i]
		var c1: Vector3 = ring[(i + 1) % 4]
		var n := (c0 + c1).normalized()
		for pt in [p + c0, q + c0, q + c1, p + c0, q + c1, p + c1]:
			im.surface_set_normal(n)
			im.surface_add_vertex(pt)
