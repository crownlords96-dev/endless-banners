class_name HeroIntro
extends Control
## The hero's own entrance before an Arena duel (Yahya): a short drawn clip made
## with Higgsfield from the class art, one per class, played full screen with a
## Skip button. Frames live in assets/intros/<cls>_1.jpg and <cls>_2.jpg: each a
## 5x4 grid of 252x448 frames (40 frames at 8 fps, 5 seconds).

signal done

const DIR := "res://assets/intros/"
const FW := 252
const FH := 448
const COLS := 5
const ROWS := 4
const FPS := 8.0
const FADE := 0.35

var sheets: Array[Texture2D] = []
var frames := 0
var clock := 0.0
var finished := false
var pic: TextureRect
var atlas: AtlasTexture
var plate: Label

static func has_intro(cls: String) -> bool:
	return ResourceLoader.exists(DIR + cls + "_1.jpg")

func setup(cls: String, hero_name: String, font: Font) -> void:
	# under a CanvasLayer the anchors alone leave it 0x0: size it to the screen
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in [1, 2]:
		var path := DIR + "%s_%d.jpg" % [cls, i]
		if ResourceLoader.exists(path):
			sheets.append(load(path))
	frames = sheets.size() * COLS * ROWS
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	atlas = AtlasTexture.new()
	pic = TextureRect.new()
	pic.texture = atlas
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	# the hero's name rises in over the last second and a half
	plate = Label.new()
	plate.text = hero_name
	plate.add_theme_font_override("font", font)
	plate.add_theme_font_size_override("font_size", 30)
	plate.add_theme_color_override("font_color", Color("#ffd24a"))
	plate.add_theme_color_override("font_outline_color", Color("#2a1608"))
	plate.add_theme_constant_override("outline_size", 9)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_top = -150.0
	plate.offset_bottom = -110.0
	plate.modulate.a = 0.0
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var skip := Button.new()
	skip.text = "Skip"
	skip.add_theme_font_override("font", font)
	skip.add_theme_font_size_override("font_size", 18)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -96.0
	skip.offset_right = -14.0
	skip.offset_top = 18.0
	skip.offset_bottom = 54.0
	skip.pressed.connect(finish)
	add_child(skip)
	_show(0)

func _show(i: int) -> void:
	if sheets.is_empty():
		return
	var per := COLS * ROWS
	var s := clampi(i / per, 0, sheets.size() - 1)
	var k := i - s * per
	atlas.atlas = sheets[s]
	atlas.region = Rect2((k % COLS) * FW, (k / COLS) * FH, FW, FH)

func _process(delta: float) -> void:
	if finished:
		return
	clock += delta
	var i := int(clock * FPS)
	if i >= frames:
		finish()
		return
	_show(i)
	var left := frames / FPS - clock
	plate.modulate.a = clampf((1.5 - left) / 0.4, 0.0, 1.0)
	modulate.a = clampf(left / FADE, 0.0, 1.0) if left < FADE else minf(1.0, clock / 0.2)

func finish() -> void:
	if finished:
		return
	finished = true
	done.emit()
	queue_free()
