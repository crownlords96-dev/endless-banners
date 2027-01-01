extends Control
## The lobby's leader (Yahya, Dec 15): the chosen commander's rig (rig_id) standing in his idle pose in the
## middle of the lobby, a soft shadow under his feet and a warm glow behind him.

var rig_id := "foe_saladin"
var face_right := true
var t := 0.0
## which page he stands on: "lobby", "skills" or "tree" (the 3D Studio keeps a stand for each)
var page := "lobby"
## the commander as a 3D model (Yahya, Dec 21), when the 3D Studio has him; else nobody stands there
var id3d := ""
var box3d: SubViewportContainer
var vp3d: SubViewport
var cam3d: Camera3D
var holder3d: Node3D
## the civilization's podium under the commander (assets/art/civs/platform_<civ>.png), null = none
var platform: Texture2D = null
## where the podium's flat top is, as a part of the picture's height from its top edge
## (each civ's podium is drawn differently: LobbyBgCfg "plat_top")
var plat_top := 0.2
## the living lobby background (scripts/lobby_bg.gd): tells where its terrace floor is
var bg: Control = null

## the background's stand line in this stage's coordinates, -1 = none
func _stand(podium: bool) -> float:
	if bg == null or not is_instance_valid(bg) or not bg.has_method("stand_y"):
		return -1.0
	var y: float = bg.stand_y(podium)
	if y < 0.0:
		return -1.0
	return y + bg.global_position.y - global_position.y

## podium rect (bottom of the stage, centred) and the feet point on its top
func _plat_rect() -> Rect2:
	var w := minf(size.y * 0.72, size.x * 0.98)
	var h := w * platform.get_height() / float(platform.get_width())
	var bot := _stand(true)
	if bot < 0.0:
		bot = size.y
	return Rect2(size.x * 0.5 - w * 0.5, bot - h, w, h)

## where the feet go, as a fraction of the height, when there is no podium picture (-1 = near the bottom)
var feet_y := -1.0
## the warm light behind him (off on pages whose scene has its own light)
var glow := true
## the weapon look to show, when the page names one ("" = only the leader wears his)
var look := ""

func _feet() -> Vector2:
	if platform == null and feet_y > 0.0:
		return Vector2(size.x * 0.5, size.y * feet_y)
	if platform == null:
		var fy := _stand(false)
		return Vector2(size.x * 0.5, fy if fy >= 0.0 else size.y * 0.97)
	var r := _plat_rect()
	return Vector2(size.x * 0.5, r.position.y + r.size.y * plat_top)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a page may name the 3D model itself (the event boss is nobody's commander)
	if id3d == "" or not Char3D.ids().has(id3d):
		id3d = Char3D.for_commander(rig_id)
	if id3d != "" and _build_3d():
		return
	# no 3D model yet: the stage stays empty (the 2D characters are gone, Yahya Dec 21)
	id3d = ""

## His model in a see-through 3D window that fills the stage. The camera has no
## perspective, so his feet and head land exactly where the page wants them.
func _build_3d() -> bool:
	holder3d = Char3D.build(id3d)
	var stand := Char3D.page_idle(holder3d, page)
	if stand == "":
		holder3d.free()
		holder3d = null
		return false
	# the player's own commander shows the weapon look he wears
	if look != "":
		WeaponLook3D.wear(holder3d, look)
	elif Data.S != null and id3d == Char3D.for_commander(String(Data.S.get("cmdr", ""))):
		WeaponLook3D.wear(holder3d, WeaponLook3D.mine())
	box3d = SubViewportContainer.new()
	box3d.stretch = true
	box3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box3d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box3d)
	vp3d = SubViewport.new()
	vp3d.own_world_3d = true
	vp3d.transparent_bg = true
	vp3d.msaa_3d = Viewport.MSAA_4X
	box3d.add_child(vp3d)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffe2b8")
	env.ambient_light_energy = 0.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	var we := WorldEnvironment.new()
	we.environment = env
	vp3d.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_energy = 1.15
	sun.light_color = Color("#fff3df")
	vp3d.add_child(sun)
	cam3d = Camera3D.new()
	cam3d.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam3d.near = 0.1
	cam3d.far = 40.0
	vp3d.add_child(cam3d)
	vp3d.add_child(holder3d)
	# a little turned, so the body has depth
	holder3d.rotation.y = 0.42 if face_right else -0.42
	var ap: AnimationPlayer = holder3d.get_meta("anim")
	ap.speed_scale = Char3D.speed_of(holder3d, stand)
	ap.play(stand)
	stands = Char3D.page_idles(holder3d, page)
	stand_i = maxi(0, stands.find(stand))
	stand_t = 0.0
	return true

## His standing moves take turns (Yahya, Dec 22): the next one every Char3D.PAGE_TURN seconds.
var stands: Array = []
var stand_i := 0
var stand_t := 0.0
var turn_every := Char3D.PAGE_TURN

func _turn_stand(delta: float) -> void:
	if stands.size() < 2 or holder3d == null:
		return
	stand_t += delta
	if stand_t < turn_every:
		return
	stand_t = 0.0
	stand_i = (stand_i + 1) % stands.size()
	var ap: AnimationPlayer = holder3d.get_meta("anim")
	ap.speed_scale = Char3D.speed_of(holder3d, stands[stand_i])
	ap.play(stands[stand_i], 0.6)

func _process(delta: float) -> void:
	if size.y <= 0.0:
		return
	t += delta
	var ft := _feet()
	if id3d != "":
		_turn_stand(delta)
		var h := float(holder3d.get_meta("def", {}).get("height", 2.2))
		var ppm := maxf(1.0, (ft.y - size.y * 0.11) / h)    # screen pixels per metre
		cam3d.size = size.y / ppm
		cam3d.position = Vector3((size.x * 0.5 - ft.x) / ppm, (ft.y - size.y * 0.5) / ppm, 12.0)
		queue_redraw()
		return
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.45)
	# warm glow behind the leader
	for i in (8 if glow else 0):
		var k := 1.0 - i / 8.0
		draw_circle(c, size.y * 0.42 * k, Color(1.0, 0.78, 0.4, 0.035))
	if platform != null:
		draw_texture_rect(platform, _plat_rect(), false)
	# ground shadow, breathing a little with the idle
	var f := _feet() - Vector2(0, size.y * 0.005)
	var w := size.y * (0.34 if platform == null else 0.2) * (1.0 + 0.02 * sin(t * 2.0))
	for i in 5:
		var k2 := 1.0 - i / 5.0
		draw_set_transform(f, 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, w * k2, Color(0.08, 0.04, 0.01, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
