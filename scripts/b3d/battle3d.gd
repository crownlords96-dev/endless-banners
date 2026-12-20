extends CanvasLayer
## 3D battle, phase 0 (Yahya, Dec 20): the base of the 3D remake.
## A real 3D arena, an over-the-shoulder camera and one commander who walks freely.
##   left stick  = walk (relative to the camera), the commander turns to where he walks
##   drag on the rest of the screen = turn the camera
## Phase 2: a real duel. ATTACK / HEAVY / GUARD (hold), health for both, an opponent
## who fights by himself (Fighter3D), and a result with AGAIN.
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
var hero: Fighter3D
var foe: Fighter3D
var yaw := 0.0             # camera yaw; 0 looks toward -z
var pitch := 0.12
var yaw_t := 0.0           # where the finger asked the camera to be; yaw eases to it
var pitch_t := 0.12
var piv := Vector3.ZERO
var stick_id := -99
var stick_vec := Vector2.ZERO
var look_id := -99
var hud: Control
var char_id := "attila"   # set before the node enters the tree (3D Studio test)
var foe_id := "attila"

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
	_start_fight()
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 200.0
	world.add_child(cam)
	cam.make_current()
	piv = hero.holder.position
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

# ---------------- the fight ----------------
const HERO_AT := Vector3(0, 0, 5.0)
const FOE_AT := Vector3(0, 0, -4.0)
const FOE_SPEED := 2.5

var ai_cd := 1.2           # seconds until the opponent's next decision
var ai_guard := 0.0        # seconds the opponent still holds his guard
var ai_side := 1.0
var over := ""             # "" while fighting, then "win" / "lose"
var over_t := 0.0
var shake := 0.0
var hits := 0

func _start_fight() -> void:
	hero = Fighter3D.new(char_id, world, HERO_AT, PI)
	foe = Fighter3D.new(foe_id, world, FOE_AT, 0.0)
	hero.foe = foe
	foe.foe = hero
	hero.on_blow = _on_blow
	foe.on_blow = _on_blow

func restart() -> void:
	hero.reset(HERO_AT, PI)
	foe.reset(FOE_AT, 0.0)
	over = ""
	over_t = 0.0
	ai_cd = 1.2
	ai_guard = 0.0
	yaw_t = 0.0
	hud.queue_redraw()

func _on_blow(_from: Fighter3D, victim: Fighter3D, dmg: float, blocked: bool) -> void:
	hits += 1
	if victim == hero and not blocked:
		shake = 0.18
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(40)
	hud.blow(victim == foe, dmg, blocked)
	if victim == foe:
		ai_cd = minf(ai_cd, 0.35)   # he answers a blow quickly

## The player's buttons.
func act(nm: String) -> void:
	if over == "":
		hero.attack(nm)

func set_guard(on: bool) -> void:
	hero.guard = on and hero.alive()

## The opponent: walks up, circles a little, strikes when close, sometimes guards.
func _ai(dt: float) -> void:
	if not foe.alive():
		return
	if not hero.alive():
		foe.guard = false
		foe.walk(Vector3.ZERO, dt, 0.0)
		return
	var to := hero.holder.position - foe.holder.position
	to.y = 0
	var dist := to.length()
	ai_guard = maxf(0.0, ai_guard - dt)
	foe.guard = ai_guard > 0.0
	if not foe.can_act():
		return
	foe.face_to(hero.holder.position, dt)
	# he sees the blow coming: one time in three he raises his guard
	if hero.state == "attack" and hero.ev_p < 0.15 and dist < Fighter3D.REACH + 0.4 and ai_guard <= 0.0 and randf() < 0.33 * dt * 20.0:
		ai_guard = 0.8
	if dist > 2.0:
		foe.walk(to.normalized(), dt, FOE_SPEED, false)
		return
	ai_cd -= dt
	if ai_cd <= 0.0:
		ai_cd = randf_range(0.9, 1.9)
		var r := randf()
		if r < 0.6:
			foe.attack("strike")
		elif r < 0.8:
			foe.attack("heavy")
		elif r < 0.9:
			ai_guard = 0.9
		else:
			ai_side = -ai_side
		return
	# between blows he circles
	var side := to.normalized().cross(Vector3.UP) * ai_side
	foe.walk(side * 0.5, dt, FOE_SPEED, false)

func _keep_apart() -> void:
	for f in [hero, foe]:
		var flat := Vector2(f.holder.position.x, f.holder.position.z).limit_length(WALK_R)
		f.holder.position = Vector3(flat.x, 0, flat.y)
	var away: Vector3 = hero.holder.position - foe.holder.position
	away.y = 0
	if away.length() < 1.0:
		var n := away.normalized() if away.length() > 0.01 else Vector3.BACK
		var push := (1.0 - away.length()) * 0.5
		if hero.alive() and foe.alive():
			hero.holder.position += n * push
			foe.holder.position -= n * push

# ---------------- every frame ----------------
func _process(dt: float) -> void:
	# finger moves arrive in uneven bursts: ease to them so the turn is even
	var ek := 1.0 - exp(-dt * 22.0)
	yaw = lerp(yaw, yaw_t, ek)
	pitch = lerp(pitch, pitch_t, ek)
	var mv := stick_vec
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb.length() > 0.1:
		mv = kb
	if hero.alive():
		# stick up = away from the camera
		hero.walk(Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw) if mv.length() > 0.05 else Vector3.ZERO, dt, SPEED)
	_ai(dt)
	hero.tick(dt)
	foe.tick(dt)
	_keep_apart()
	if over == "" and (not hero.alive() or not foe.alive()):
		over = "win" if hero.alive() else "lose"
		over_t = 0.0
		hero.guard = false
		Sfx.play("win" if over == "win" else "lose")
	if over != "":
		over_t += dt
	shake = maxf(0.0, shake - dt)
	_place_cam(1.0 - exp(-dt * 18.0))
	hud.queue_redraw()

func _place_cam(k: float) -> void:
	# The camera is rigid to a smoothed pivot: it stands and looks from the same
	# point, so walking while turning the camera cannot make the picture shake.
	piv = piv.lerp(hero.holder.position, k)
	var pivot := piv + Vector3(0, 1.75, 0)
	var b := Basis.from_euler(Vector3(-pitch, yaw, 0))
	var want := pivot + b * CAM_OFF
	want.y = maxf(want.y, 0.35)
	var flat := Vector2(want.x, want.z).limit_length(ARENA_R - 0.6)
	want = Vector3(flat.x, want.y, flat.y)
	cam.position = want + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.35
	cam.look_at(pivot + b * Vector3(CAM_OFF.x, 0, -6.0), Vector3.UP)

func turn_cam(rel: Vector2) -> void:
	yaw_t -= rel.x * 0.0052
	pitch_t = clampf(pitch_t + rel.y * 0.004, -0.15, 0.7)

func close() -> void:
	closed.emit()
	queue_free()

# ---------------- dev: godot -- --battle3d [shot] ----------------
## Plays a fight by itself and saves pictures to user://shots/b3d_*.png.
func demo_shots(save: bool) -> void:
	stick_vec = Vector2(0, -1)
	await get_tree().create_timer(1.2).timeout
	_snap("walk_fwd", save)
	# walk up to the opponent and trade blows until someone falls
	var t := 0.0
	var shot_fight := false
	var shot_guard := false
	var guard_t := 0.0
	while over == "" and t < 90.0:
		var to: Vector3 = foe.holder.position - hero.holder.position
		yaw_t = atan2(-to.x, -to.z)
		stick_vec = Vector2(0, -1) if to.length() > 2.0 else Vector2.ZERO
		if to.length() <= 2.3:
			hero.face_to(foe.holder.position, 0.2)
			if hits >= 5 and guard_t < 2.5:
				guard_t += 0.1
				set_guard(true)
				if not shot_guard and guard_t > 1.5:
					shot_guard = true
					_snap("guard", save)
			else:
				set_guard(false)
				act("heavy" if randf() < 0.3 else "strike")
			if not shot_fight and hits >= 2:
				shot_fight = true
				_snap("fight", save)
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	stick_vec = Vector2.ZERO
	await get_tree().create_timer(2.2).timeout
	_snap("result", save)
	await get_tree().create_timer(0.3).timeout
	print("B3D OK over=", over, " hits=", hits, " hp=", hero.hp, "/", foe.hp, " t=", t, " zone=", Char3D.zone_hit(foe.holder, foe.holder.position + Vector3(0, 1.3, 3), foe.holder.position + Vector3(0, 1.3, -3)))
	get_tree().quit()

func _snap(nm: String, save: bool) -> void:
	if not save:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/b3d_%s.png" % nm)
