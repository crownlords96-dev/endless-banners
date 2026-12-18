extends Control
## The lobby's leader (Yahya, Dec 15): the chosen commander's rig (rig_id) standing in his idle pose in the
## middle of the lobby, a soft shadow under his feet and a warm glow behind him.

var rig_id := "foe_saladin"
var face_right := true
var rig: Rig
var t := 0.0
## the civilization's podium under the commander (assets/art/civs/platform_<civ>.png), null = none
var platform: Texture2D = null
## where the podium's flat top is, as a part of the picture's height from its top edge
const PLAT_TOP := 0.2

## podium rect (bottom of the stage, centred) and the feet point on its top
func _plat_rect() -> Rect2:
	var w := minf(size.y * 0.72, size.x * 0.98)
	var h := w * platform.get_height() / float(platform.get_width())
	return Rect2(size.x * 0.5 - w * 0.5, size.y - h, w, h)

## where the feet go, as a fraction of the height, when there is no podium picture (-1 = near the bottom)
var feet_y := -1.0

func _feet() -> Vector2:
	if platform == null and feet_y > 0.0:
		return Vector2(size.x * 0.5, size.y * feet_y)
	if platform == null:
		return Vector2(size.x * 0.5, size.y * 0.97)
	var r := _plat_rect()
	return Vector2(size.x * 0.5, r.position.y + r.size.y * PLAT_TOP)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rig = Rig.new()
	rig.build(rig_id)
	add_child(rig)

func _process(delta: float) -> void:
	if rig == null or size.y <= 0.0:
		return
	t += delta
	var ft := _feet()
	# the head stays where it was; standing on a podium makes him a little smaller
	var sc := (ft.y - size.y * 0.11) / rig.height
	rig.scale = Vector2(sc if face_right else -sc, sc)
	rig.position = ft
	rig.pose("idle", 0.0, t)
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.45)
	# warm glow behind the leader
	for i in 8:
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
