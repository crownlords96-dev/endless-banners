extends Control
## The lobby's leader (Yahya, Dec 15): the chosen commander's rig (rig_id) standing in his idle pose in the
## middle of the lobby, a soft shadow under his feet and a warm glow behind him.

var rig_id := "foe_saladin"
var face_right := true
var rig: Rig
var t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rig = Rig.new()
	rig.build(rig_id)
	add_child(rig)

func _process(delta: float) -> void:
	if rig == null or size.y <= 0.0:
		return
	t += delta
	var sc := size.y * 0.86 / rig.height
	rig.scale = Vector2(sc if face_right else -sc, sc)
	rig.position = Vector2(size.x * 0.5, size.y * 0.97)
	rig.pose("idle", 0.0, t)
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.45)
	# warm glow behind the leader
	for i in 8:
		var k := 1.0 - i / 8.0
		draw_circle(c, size.y * 0.42 * k, Color(1.0, 0.78, 0.4, 0.035))
	# ground shadow, breathing a little with the idle
	var w := size.y * 0.34 * (1.0 + 0.02 * sin(t * 2.0))
	var f := Vector2(size.x * 0.5, size.y * 0.965)
	for i in 5:
		var k2 := 1.0 - i / 5.0
		draw_set_transform(f, 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, w * k2, Color(0.08, 0.04, 0.01, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
