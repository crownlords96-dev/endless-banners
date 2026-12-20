extends CanvasLayer
## 3D battle, phase 0 (Yahya, Dec 20): the base of the 3D remake.
## A real 3D arena, an over-the-shoulder camera and one commander who walks freely.
##   left stick  = walk (relative to the camera), the commander turns to where he walks
##   drag on the rest of the screen = turn the camera
##   SHOOT       = plays the draw animation (test only, no damage yet)
## Everything lives in its own SubViewport on a high CanvasLayer, so the 2D game below
## is untouched; EXIT frees it.

signal closed

const ARENA_R := 19.0      # wall radius in metres
const WALK_R := 13.5       # how far from the centre the commander may walk
const SPEED := 3.4         # walk speed, m/s
const CHAR_SCALE := 1.22
const CAM_OFF := Vector3(0.6, 0.3, 3.2)   # right, up, back from the shoulder pivot
const R_STICK := 62.0

var vp: SubViewport
var world: Node3D
var cam: Camera3D
var hero: Node3D
var hero_anim: AnimationPlayer
var foe: Node3D
var yaw := 0.0             # camera yaw; 0 looks toward -z
var pitch := 0.12
var cur := ""
var busy := 0.0            # seconds left of a one-shot animation
var stick_id := -99
var stick_vec := Vector2.ZERO
var look_id := -99
var hud: Control

func _ready() -> void:
	layer = 120
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	_build_arena()
	hero = _spawn("res://assets/3d/chars/attila.glb", Vector3(0, 0, 5.0), PI)
	hero_anim = _anim_of(hero)
	foe = _spawn("res://assets/3d/chars/attila.glb", Vector3(0, 0, -4.0), 0.0)
	_play_on(_anim_of(foe), "idle")
	_play("idle")
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 200.0
	world.add_child(cam)
	cam.make_current()
	_place_cam(1.0)
	hud = load("res://scripts/b3d/hud3d.gd").new()
	hud.host = self
	add_child(hud)

# ---------------- arena ----------------
func _build_arena() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd4f5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff1dc")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color("#f3d7a6")
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.95
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	world.add_child(sun)
	# sand floor
	var floor_m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = ARENA_R + 1.0
	disc.bottom_radius = ARENA_R + 1.0
	disc.height = 0.02
	disc.radial_segments = 48
	floor_m.mesh = disc
	floor_m.position.y = -0.01
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/3d/arena/sand_tile.jpg")
	fm.uv1_triplanar = true
	fm.uv1_scale = Vector3(0.22, 0.22, 0.22)
	fm.roughness = 1.0
	fm.albedo_color = Color(0.9, 0.84, 0.74)
	floor_m.material_override = fm
	floor_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(floor_m)
	# Gemini panorama as a ring wall: the picture runs once and mirrors back, so the
	# ring closes with no seam and the camera can look all the way round
	var tex: Texture2D = load("res://assets/3d/arena/wall_desert.jpg")
	var h := PI * ARENA_R * float(tex.get_height()) / float(tex.get_width())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 96
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var u0 := _mirror_u(float(i) / n)
		var u1 := _mirror_u(float(i + 1) / n)
		var p0 := Vector3(sin(a0) * ARENA_R, 0, -cos(a0) * ARENA_R)
		var p1 := Vector3(sin(a1) * ARENA_R, 0, -cos(a1) * ARENA_R)
		var up := Vector3(0, h, 0)
		for v in [[p0, Vector2(u0, 1)], [p0 + up, Vector2(u0, 0)], [p1 + up, Vector2(u1, 0)],
				[p0, Vector2(u0, 1)], [p1 + up, Vector2(u1, 0)], [p1, Vector2(u1, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var wall := MeshInstance3D.new()
	wall.mesh = st.commit()
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = tex
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.disable_fog = true
	wall.material_override = wm
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(wall)

## 0..1 round the ring -> picture u: 0..1 on the first half, back 1..0 on the second.
## The picture's middle (the big gate) faces the hero at the start.
func _mirror_u(t: float) -> float:
	var x := fposmod(t + 0.25, 1.0) * 2.0
	return x if x <= 1.0 else 2.0 - x

# ---------------- characters ----------------
func _spawn(path: String, at: Vector3, face: float) -> Node3D:
	var ps: PackedScene = load(path)
	var n: Node3D = ps.instantiate()
	var holder := Node3D.new()
	holder.add_child(n)
	n.scale = Vector3.ONE * CHAR_SCALE
	holder.position = at
	holder.rotation.y = face
	world.add_child(holder)
	var ap := _anim_of(holder)
	if ap != null:
		for nm in ap.get_animation_list():
			var a := ap.get_animation(nm)
			a.loop_mode = Animation.LOOP_LINEAR if nm in ["idle", "walk"] else Animation.LOOP_NONE
	return holder

func _anim_of(n: Node) -> AnimationPlayer:
	for c in n.find_children("*", "AnimationPlayer", true, false):
		return c
	return null

func _play_on(ap: AnimationPlayer, nm: String, speed := 1.0) -> void:
	if ap != null and ap.has_animation(nm):
		ap.play(nm, 0.2, speed)

func _play(nm: String, speed := 1.0) -> void:
	if cur == nm:
		if hero_anim != null:
			hero_anim.speed_scale = speed
		return
	cur = nm
	if hero_anim != null and hero_anim.has_animation(nm):
		hero_anim.speed_scale = speed
		hero_anim.play(nm, 0.18)

## One-shot move (the SHOOT test button): the commander stops and plays it once.
func act(nm: String) -> void:
	if busy > 0.0 or hero_anim == null or not hero_anim.has_animation(nm):
		return
	busy = hero_anim.get_animation(nm).length
	cur = ""
	_play(nm)

# ---------------- every frame ----------------
func _process(dt: float) -> void:
	var mv := stick_vec
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb.length() > 0.1:
		mv = kb
	if busy > 0.0:
		busy -= dt
		mv = Vector2.ZERO
		if busy <= 0.0:
			cur = ""
	if mv.length() > 0.05:
		# stick up = away from the camera
		var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw)
		var p := hero.position + dir * SPEED * dt
		var flat := Vector2(p.x, p.z).limit_length(WALK_R)
		# never walk through the other fighter
		var away := flat - Vector2(foe.position.x, foe.position.z)
		if away.length() < 1.0:
			flat = Vector2(foe.position.x, foe.position.z) + (away.normalized() if away.length() > 0.01 else Vector2.DOWN) * 1.0
		hero.position = Vector3(flat.x, 0, flat.y)
		var want := atan2(dir.x, dir.z)
		hero.rotation.y = lerp_angle(hero.rotation.y, want, minf(1.0, dt * 10.0))
		_play("walk", clampf(mv.length(), 0.45, 1.0) * 1.15)
	elif busy <= 0.0:
		_play("idle")
	_place_cam(minf(1.0, dt * 12.0))

func _place_cam(k: float) -> void:
	var pivot := hero.position + Vector3(0, 1.75, 0)
	var b := Basis.from_euler(Vector3(-pitch, yaw, 0))
	var want := pivot + b * CAM_OFF
	want.y = maxf(want.y, 0.35)
	var flat := Vector2(want.x, want.z).limit_length(ARENA_R - 0.6)
	want = Vector3(flat.x, want.y, flat.y)
	cam.position = cam.position.lerp(want, k)
	cam.look_at(pivot + b * Vector3(CAM_OFF.x, 0, -6.0), Vector3.UP)

func turn_cam(rel: Vector2) -> void:
	yaw -= rel.x * 0.0052
	pitch = clampf(pitch + rel.y * 0.004, -0.15, 0.7)

func close() -> void:
	closed.emit()
	queue_free()

# ---------------- dev: godot -- --battle3d [shot] ----------------
## Walks the commander round by itself and saves pictures to user://shots/b3d_*.png.
func demo_shots(save: bool) -> void:
	var steps := [
		["idle", Vector2.ZERO, 0.0, 0.8],
		["walk_fwd", Vector2(0, -1), 0.0, 1.6],
		["walk_right", Vector2(1, 0), 0.0, 1.2],
		["turn_cam", Vector2(0, -1), -1.9, 1.5],
		["walk_back", Vector2(0, 1), 0.0, 1.0],
	]
	for st in steps:
		stick_vec = st[1]
		yaw += st[2]
		await get_tree().create_timer(st[3]).timeout
		_snap(st[0], save)
	stick_vec = Vector2.ZERO
	act("draw")
	await get_tree().create_timer(0.6).timeout
	_snap("shoot", save)
	print("B3D OK pos=", hero.position, " anims=", hero_anim.get_animation_list() if hero_anim != null else [])
	get_tree().quit()

func _snap(nm: String, save: bool) -> void:
	if not save:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_%s.png" % nm)
