class_name StickerView
extends Control
## One animated sticker on a page (the Settings "Edit stickers" page): it plays
## its sheet from assets/art/b3d/emoji/<key>.png and tells when it is tapped.

signal tapped

const N := 30
const COLS := 6
const FPS := 10.0

var key := ""          # "saladin/laugh"; "" = an empty slot
var picked := false    # the gold ring round it
var mark := ""         # a small number in its corner (its place on the arc)
var lock := ""         # "LV 5": not his yet, drawn dark with this written on it
var t := 0.0
var tx: Texture2D

func setup(k: String, px := 84.0) -> StickerView:
	key = k
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var p := "res://assets/art/b3d/emoji/%s.png" % k
	tx = load(p) if k != "" and ResourceLoader.exists(p) else null
	t = randf() * 3.0
	return self

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		tapped.emit()
		accept_event()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var c := r.get_center()
	var rad := minf(size.x, size.y) * 0.5
	draw_circle(c, rad, Color(0.1, 0.06, 0.03, 0.55))
	draw_arc(c, rad - 1.5, 0, TAU, 40, Color("#ffd76a") if picked else Color(0.6, 0.45, 0.2, 0.6), 4.0 if picked else 1.5, true)
	if tx != null:
		var f := int(t * FPS) % N
		var cw := float(tx.get_width()) / COLS
		var side := rad * 1.5
		draw_texture_rect_region(tx, Rect2(c - Vector2.ONE * side * 0.5, Vector2.ONE * side), Rect2(cw * (f % COLS), cw * (f / COLS), cw, cw), Color(0.3, 0.3, 0.34, 0.75) if lock != "" else Color.WHITE)
	if lock != "":
		var lf: Font = load("res://assets/fonts/cinzel_bold.tres")
		var at := Vector2(0, c.y + rad * 0.85)
		draw_string_outline(lf, at, lock, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 6, Color(0.1, 0.05, 0.02))
		draw_string(lf, at, lock, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("#ffd76a"))
	if mark != "":
		var font: Font = load("res://assets/fonts/cinzel_bold.tres")
		draw_circle(Vector2(rad * 0.3, rad * 0.3), 11.0, Color("#ffd76a"))
		draw_string(font, Vector2(rad * 0.3 - 5.0, rad * 0.3 + 5.5), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.2, 0.1, 0.02))
