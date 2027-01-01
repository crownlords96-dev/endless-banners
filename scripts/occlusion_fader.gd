class_name OcclusionFader
extends Node
## Whatever stands between the camera and the one it follows is seen through, and comes back when
## he walks on (Yahya, Jan 2 2027). Put it beside a Camera3D, call setup(), then watch() every large
## thing that may get in the way. It never touches what stops the fighters: the shapes it makes for
## its own rays live alone on LAYER and nothing collides with them.
##
## GeometryInstance3D.transparency works only in the Forward+ renderer and this game runs on the
## Compatibility one (phones), so the same number is put on a see-through twin of each material.

const LAYER := 1 << 19         # a layer of its own for the rays
const SEEN_THROUGH := 0.75     # the transparency of what is in the way
const RESTORE := 0.25          # seconds it stays so after it has left the line, so it does not flicker
const EVERY := 0.08            # seconds between two looks
const FADE_IN := 0.16          # seconds to fade, and to come back
const FADE_OUT := 0.3
const WIDE := 0.4              # half the width of a man
const LOW := 0.65             # below his chest
const DEEP := 4                # how many things behind one another are looked through

var cam: Camera3D
var target := Callable()       # gives the place to keep in sight; Vector3.INF when there is none
var left := {}                 # MeshInstance3D -> seconds until it may come back
var clear := {}                # MeshInstance3D -> its transparency now
var twins := {}                # MeshInstance3D -> [[material it wears, its see-through twin], ...]
var wait := 0.0
var looks := 0

func setup(camera: Camera3D, where: Callable) -> void:
	cam = camera
	target = where

## `mesh` may be looked through. `shape`: a plain shape for the ray if the mesh itself is too fine.
func watch(mesh: MeshInstance3D, shape: Shape3D = null, at := Transform3D.IDENTITY) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = LAYER
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = shape if shape != null else mesh.mesh.create_trimesh_shape()
	if c.shape is ConcavePolygonShape3D:
		(c.shape as ConcavePolygonShape3D).backface_collision = true
	c.transform = at
	b.add_child(c)
	b.set_meta("mesh", mesh)
	mesh.add_child(b)

func _physics_process(dt: float) -> void:
	wait -= dt
	if wait <= 0.0:
		wait = EVERY
		_look()
	for m: MeshInstance3D in left.keys():
		if not is_instance_valid(m):
			left.erase(m)
			clear.erase(m)
			twins.erase(m)
			continue
		left[m] = float(left[m]) - dt
		var to := SEEN_THROUGH if float(left[m]) > 0.0 else 0.0
		var k := move_toward(float(clear.get(m, 0.0)), to, dt * SEEN_THROUGH / (FADE_IN if to > 0.0 else FADE_OUT))
		if k != float(clear.get(m, -1.0)):
			clear[m] = k
			_wear(m, k)
		if k <= 0.0 and to <= 0.0:
			left.erase(m)
			clear.erase(m)

func _look() -> void:
	if cam == null or not cam.is_inside_tree() or not target.is_valid():
		return
	var to: Vector3 = target.call()
	if to == Vector3.INF:
		return
	looks += 1
	# two rays a look, in turn to his chest and knees, his one shoulder and the other: beams and rails
	# are thinner than he is, and what hides his legs alone hides him too
	var across := cam.global_basis.x * WIDE
	for off: Vector3 in ([Vector3.ZERO, across] if looks % 2 == 0 else [Vector3(0, -LOW, 0), -across]):
		_ray(to + off)

func _ray(to: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, to, LAYER)
	q.hit_from_inside = true
	var not_these: Array[RID] = []
	for i in DEEP:
		q.exclude = not_these
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return
		not_these.append(hit["rid"])
		var m: MeshInstance3D = (hit["collider"] as Node).get_meta("mesh")
		left[m] = RESTORE

## The see-through twins while it fades, its own materials again when it is whole.
func _wear(m: MeshInstance3D, k: float) -> void:
	for x in m.get_meta("goes_along", []):        # its flame, say
		if is_instance_valid(x):
			x.visible = k < 0.3
	if not twins.has(m):
		var l := []
		for i in m.mesh.get_surface_count():
			var own := m.get_surface_override_material(i)
			var base := m.get_active_material(i)
			var twin: Material = null
			if base is BaseMaterial3D:
				var t: BaseMaterial3D = base.duplicate()
				t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				t.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS    # its far side does not show through its near one
				twin = t
			elif base is ShaderMaterial:
				twin = base.duplicate()                    # a shader of ours fades by its uniform "see_through"
			l.append([own, twin])
		twins[m] = l
	for i in (twins[m] as Array).size():
		var p: Array = twins[m][i]
		m.set_surface_override_material(i, p[1] if k > 0.0 and p[1] != null else p[0])
		if p[1] is BaseMaterial3D:
			(p[1] as BaseMaterial3D).albedo_color.a = 1.0 - k
		elif p[1] is ShaderMaterial:
			(p[1] as ShaderMaterial).set_shader_parameter("see_through", k)

func _exit_tree() -> void:
	for m: MeshInstance3D in clear:
		if is_instance_valid(m):
			_wear(m, 0.0)
