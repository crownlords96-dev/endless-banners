extends Control
## Touch controls of the 3D battle test: a fixed stick on the left, camera drag on the
## rest of the screen, SHOOT (test) and EXIT. Multi-touch; the mouse works on a PC.

var host
var stick_c := Vector2.ZERO
var knob := Vector2.ZERO
var font: Font
var touched := false   # a real finger was seen: ignore every mouse event from then on

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = load("res://assets/fonts/cinzel_bold.tres")
	resized.connect(queue_redraw)

func _r() -> float:
	return host.R_STICK * size.y / 540.0

func _stick_pos() -> Vector2:
	return Vector2(size.y * 0.27, size.y * 0.72)

func _btn(i: int) -> Rect2:
	var s := size.y / 540.0
	if i == 0:   # SHOOT
		return Rect2(size.x - 150 * s, size.y - 170 * s, 110 * s, 110 * s)
	return Rect2(size.x - 118 * s, 16 * s, 100 * s, 40 * s)   # EXIT

func _down(id: int, p: Vector2) -> void:
	if _btn(1).has_point(p):
		host.close()
		return
	if _btn(0).has_point(p):
		host.act("strike")
		return
	if host.stick_id == -99 and p.distance_to(_stick_pos()) < _r() * 1.7:
		host.stick_id = id
		_move(id, p, Vector2.ZERO)
	elif host.look_id == -99:
		host.look_id = id

func _move(id: int, p: Vector2, rel: Vector2) -> void:
	if id == host.stick_id:
		var d := (p - _stick_pos()) / _r()
		knob = d.limit_length(1.0)
		host.stick_vec = Vector2.ZERO if d.length() < 0.16 else knob
		queue_redraw()
	elif id == host.look_id:
		host.turn_cam(rel * 540.0 / size.y)

func _up(id: int) -> void:
	if id == host.stick_id:
		host.stick_id = -99
		host.stick_vec = Vector2.ZERO
		knob = Vector2.ZERO
		queue_redraw()
	elif id == host.look_id:
		host.look_id = -99

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		touched = true
	elif touched and e is InputEventMouse:
		accept_event()
		return
	if e is InputEventScreenTouch:
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position, e.relative)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.pressed: _down(-1, e.position)
		else: _up(-1)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_move(-1, e.position, e.relative)
	accept_event()

func _draw() -> void:
	if size.y < 50.0:
		return
	var c := _stick_pos()
	var r := _r()
	draw_circle(c, r, Color(0.16, 0.09, 0.03, 0.45))
	draw_arc(c, r, 0, TAU, 48, Color("#e8c877"), 3.0, true)
	draw_circle(c + knob * r, r * 0.42, Color("#e8c877cc"))
	draw_arc(c + knob * r, r * 0.42, 0, TAU, 32, Color("#5a3a12"), 2.0, true)
	var b := _btn(0)
	draw_circle(b.get_center(), b.size.x * 0.5, Color(0.16, 0.09, 0.03, 0.55))
	draw_arc(b.get_center(), b.size.x * 0.5, 0, TAU, 48, Color("#e8c877"), 3.0, true)
	_label("SHOOT", b, 18)
	var x := _btn(1)
	draw_rect(x, Color(0.16, 0.09, 0.03, 0.6))
	draw_rect(x, Color("#e8c877"), false, 2.0)
	_label("EXIT", x, 16)
	var s := size.y / 540.0
	draw_string(font, Vector2(18 * s, 34 * s), "3D TEST  -  phase 0", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), Color("#fff3d0"))
	draw_string(font, Vector2(18 * s, 54 * s), "Left stick: walk    Drag: turn camera", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color("#fff3d0cc"))

func _label(t: String, r: Rect2, px: int) -> void:
	var fs := int(px * size.y / 540.0)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.get_center().x - w * 0.5, r.get_center().y + fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff3d0"))
