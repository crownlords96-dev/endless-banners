extends Control
## The hero's rig playing a victory pose, for the Victory Poses window.

var id := ""          # emote id; "" = idle
var cls := "knight"
var rig: Rig
var t := 0.0

func _ready() -> void:
	clip_contents = true
	rig = Rig.new()
	rig.build("hero_" + cls)
	rig.plant_pal = Emotes.plant_pal()
	add_child(rig)

func show_pose(new_id: String) -> void:
	id = new_id
	t = 0.0
	if rig != null:
		rig.clear_coins()

func _process(delta: float) -> void:
	if rig == null or size.y <= 0.0:
		return
	t += delta
	var sc := size.y * 0.55 / rig.height
	rig.scale = Vector2(sc, sc)
	rig.position = Vector2(size.x * 0.4, size.y * 0.95)
	if id == "":
		rig.pose("idle", 0.0, t)
	else:
		rig.move_pose("emote_" + id, -1.0, t)
