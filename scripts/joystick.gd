extends Node2D
## On-screen virtual joystick for walking in the village.
## The stick is fixed at the bottom centre of the screen and never moves. Press on it and
## drag: the hero walks in that direction (all 360 degrees). While held it turns more
## transparent so the village behind it stays easy to see.

const R_BASE := 46.0   # base ring radius in screen pixels
const R_KNOB := 20.0
const DEAD := 0.18     # dead zone as a fraction of the radius

var enabled := false
var held := false
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var vec := Vector2.ZERO    # output: length 0..1
var travel := 0.0
var press_t := 0
var fade := 0.0

func rest_pos() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(vs.x * 0.5, vs.y - 230.0)

func release() -> void:
	held = false
	vec = Vector2.ZERO
	queue_redraw()

## Called by the hub for a press that no button took. Returns true if it landed on the stick.
func press(p: Vector2) -> bool:
	if not enabled or p.distance_to(rest_pos()) > R_BASE * 1.35:
		return false
	held = true
	travel = 0.0
	press_t = Time.get_ticks_msec()
	_begin(rest_pos())
	_drag(p)
	return true

## Motion while held. Returns the new direction.
func drag(p: Vector2) -> void:
	if held:
		travel = maxf(travel, p.distance_to(origin))
		_drag(p)

## Ends the drag. Returns true when it was a quick tap (no real drag).
func lift() -> bool:
	var tap := held and travel < 10.0 and Time.get_ticks_msec() - press_t < 350
	release()
	return tap

func _begin(p: Vector2) -> void:
	origin = p
	knob = p
	vec = Vector2.ZERO
	queue_redraw()

func _drag(p: Vector2) -> void:
	var d := p - origin
	knob = origin + d.limit_length(R_BASE)
	var v := d / R_BASE
	vec = Vector2.ZERO if v.length() < DEAD else v.limit_length(1.0)
	queue_redraw()

func _process(delta: float) -> void:
	var want := 1.0 if enabled else 0.0
	fade = move_toward(fade, want, delta * 4.0)
	visible = fade > 0.01
	if not enabled and held:
		release()
	if visible:
		queue_redraw()

func _draw() -> void:
	var c := rest_pos()
	var k := knob if held else c
	var a := fade * (0.35 if held else 0.85)
	draw_circle(c, R_BASE, Color(0.05, 0.06, 0.12, 0.35 * a))
	draw_arc(c, R_BASE, 0.0, TAU, 48, Color(1, 1, 1, 0.55 * a), 3.0)
	draw_arc(c, R_BASE - 6.0, 0.0, TAU, 48, Color(1, 0.85, 0.3, 0.25 * a), 1.5)
	# direction ticks
	for i in 4:
		var ang := i * PI * 0.5
		var dv := Vector2(cos(ang), sin(ang))
		var tip := c + dv * (R_BASE - 10.0)
		draw_colored_polygon(PackedVector2Array([tip + dv * 5.0, tip + dv.orthogonal() * 4.0, tip - dv.orthogonal() * 4.0]), Color(1, 1, 1, 0.45 * a))
	draw_circle(k + Vector2(0, 3), R_KNOB, Color(0, 0, 0, 0.3 * a))
	draw_circle(k, R_KNOB, Color(1.0, 0.82, 0.28, 0.95 * a))
	draw_circle(k, R_KNOB - 5.0, Color(1.0, 0.93, 0.6, 0.95 * a))
	draw_arc(k, R_KNOB, 0.0, TAU, 32, Color(0.35, 0.2, 0.05, a), 2.0)
