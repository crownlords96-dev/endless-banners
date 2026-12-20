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
var yaw_t := 0.0           # where the finger asked the camera to be; yaw eases to it
var pitch_t := 0.12
var cur := ""
var piv := Vector3.ZERO
var busy := 0.0            # seconds left of a one-shot animation
var stick_id := -99
var stick_vec := Vector2.ZERO
var look_id := -99
var hud: Control
var char_id := "attila"   # set before the node enters the tree (3D Studio test)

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
	hero = _spawn(char_id, Vector3(0, 0, 5.0), PI)
	hero_anim = _anim_of(hero)
	foe = _spawn("attila", Vector3(0, 0, -4.0), 0.0)
	_play_on(_anim_of(foe), "idle")
	_play("idle")
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 200.0
	world.add_child(cam)
	cam.make_current()
	piv = hero.position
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
	env.ambient_light_color = Color("#ffe2b8")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.15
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
	fm.albedo_color = Color(0.8, 0.66, 0.5)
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
func _spawn(id: String, at: Vector3, face: float) -> Node3D:
	var holder := Char3D.build(id)
	holder.position = at
	holder.rotation.y = face
	world.add_child(holder)
	return holder

func _anim_of(n: Node) -> AnimationPlayer:
	return n.get_meta("anim") if n.has_meta("anim") else null

func _play_on(ap: AnimationPlayer, nm: String, speed := 1.0) -> void:
	if ap != null and ap.has_animation(nm):
		ap.play(nm, 0.2, speed)

func _play(nm: String, speed := 1.0) -> void:
	if cur == nm:
		if hero_anim != null:
			hero_anim.speed_scale = speed * Char3D.speed_of(hero, nm)
		return
	cur = nm
	if hero_anim != null and hero_anim.has_animation(nm):
		hero_anim.speed_scale = speed * Char3D.speed_of(hero, nm)
		hero_anim.play(nm, 0.18)

## One-shot move (the SHOOT test button): the commander stops and plays it once.
func act(nm: String) -> void:
	if busy > 0.0 or hero_anim == null or not hero_anim.has_animation(nm):
		return
	busy = hero_anim.get_animation(nm).length / maxf(0.1, Char3D.speed_of(hero, nm))
	cur = ""
	_play(nm)

# ---------------- events of the animations (3D Studio) ----------------
var ev_slot := ""
var ev_p := 0.0

func _events() -> void:
	if hero_anim == null or cur == "" or not hero_anim.has_animation(cur) or hero_anim.current_animation != cur:
		ev_slot = ""
		return
	var p := hero_anim.current_animation_position / maxf(0.01, hero_anim.get_animation(cur).length)
	if ev_slot != cur:
		ev_slot = cur
		ev_p = -0.0001
	for e in Char3D.events_in(hero, cur, ev_p, p):
		_fire(e)
	ev_p = p

func _fire(e: Dictionary) -> void:
	match String(e.get("kind", "")):
		"sound":
			Sfx.play(String(e.get("name", "")))
		"step":
			Sfx.play(String(e.get("name", "step")) if String(e.get("name", "")) != "" else "step")
		"hit":
			# the blow lands now: the other fighter flinches if he is close and in front
			var to := foe.position - hero.position
			to.y = 0
			if to.length() < 2.8 and to.normalized().dot(hero.global_basis.z.normalized()) > 0.4:
				var fa := _anim_of(foe)
				if fa != null and fa.has_animation("hit"):
					fa.play("hit", 0.08)
					fa.queue("idle")
				Sfx.play("hit")
				hits += 1

var hits := 0

# ---------------- every frame ----------------
func _process(dt: float) -> void:
	_events()
	# finger moves arrive in uneven bursts: ease to them so the turn is even
	var ek := 1.0 - exp(-dt * 22.0)
	yaw = lerp(yaw, yaw_t, ek)
	pitch = lerp(pitch, pitch_t, ek)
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
	_place_cam(1.0 - exp(-dt * 18.0))

func _place_cam(k: float) -> void:
	# The camera is rigid to a smoothed pivot: it stands and looks from the same
	# point, so walking while turning the camera cannot make the picture shake.
	piv = piv.lerp(hero.position, k)
	var pivot := piv + Vector3(0, 1.75, 0)
	var b := Basis.from_euler(Vector3(-pitch, yaw, 0))
	var want := pivot + b * CAM_OFF
	want.y = maxf(want.y, 0.35)
	var flat := Vector2(want.x, want.z).limit_length(ARENA_R - 0.6)
	want = Vector3(flat.x, want.y, flat.y)
	cam.position = want
	cam.look_at(pivot + b * Vector3(CAM_OFF.x, 0, -6.0), Vector3.UP)

func turn_cam(rel: Vector2) -> void:
	yaw_t -= rel.x * 0.0052
	pitch_t = clampf(pitch_t + rel.y * 0.004, -0.15, 0.7)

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
		yaw_t += st[2]
		await get_tree().create_timer(st[3]).timeout
		_snap(st[0], save)
	stick_vec = Vector2.ZERO
	# stand in front of the other fighter and strike: he must flinch at the hit moment
	hero.position = foe.position + Vector3(0, 0, 1.8)
	hero.rotation.y = PI
	act("strike")
	await get_tree().create_timer(busy + 0.3).timeout
	_snap("shoot", save)
	print("B3D OK hits=", hits, " zone=", Char3D.zone_hit(foe, foe.position + Vector3(0, 1.3, 3), foe.position + Vector3(0, 1.3, -3)), " pos=", hero.position, " anims=", hero_anim.get_animation_list() if hero_anim != null else [])
	get_tree().quit()

func _snap(nm: String, save: bool) -> void:
	if not save:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_%s.png" % nm)
