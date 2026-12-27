extends Control
## The Lucky Wheel's win page (Yahya, Dec 27): after the wheel stops, his Gemini film of
## the prize plays over the whole screen (a closed chest that shakes, leaks light and
## bursts open on the prize), then the prize's name shows over its still
## end and it waits for a tap. A prize with no film yet gets the same page on a dark
## screen with the prize's icon. One tap during the film shows the words at once; a tap
## after the words shuts the page.

signal done

const WIN := "res://assets/art/wheel/win/win_%s.ogv"
const GOLD := Color("#f2cf7a")
const CREAM := Color("#f6e3b4")
const OUT := Color("#1a0d05")
## seconds into the film when the prize is out and still (the words come in here)
const SHOWN_AT := 6.4
## the film is stopped this long before its end, so its last picture stays up
const HOLD_BEFORE_END := 0.25

var key := ""         # grand, gold_s, gold_l, key_s, key_g, book, shards, shooter, gems, effect
var prize := ""       # "1,500 Gold"
var grand := false
var icon := ""
var sound := true

var _film: VideoStreamPlayer
var _words: Control
var _t := 0.0
var _len := 0.0
var _said := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.02, 0.01, 1.0 if ResourceLoader.exists(WIN % key) else 0.97)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	if ResourceLoader.exists(WIN % key):
		_film = VideoStreamPlayer.new()
		_film.stream = load(WIN % key)
		_film.expand = true
		_film.volume_db = 0.0 if sound else -80.0
		_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_film)
		_film.play()
		_len = _film.get_stream_length()
		if _len <= 0.0:
			_len = 10.0
	else:
		# no film for this prize yet: its icon, large, in the middle
		if ResourceLoader.exists(icon):
			var pic := TextureRect.new()
			pic.name = "Icon"
			pic.texture = load(icon)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(pic)
		_said = true
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.modulate.a = 0.0
	add_child(_words)
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	if _film == null:
		_say()

## The film covers the screen (cut at the sides or top on other shapes, never bars);
## the words sit in the dark top and bottom the film leaves empty.
func _fit() -> void:
	var k := maxf(size.x / 960.0, size.y / 540.0)
	if _film != null:
		_film.size = Vector2(960, 540) * k
		_film.position = (size - _film.size) * 0.5
	var pic := get_node_or_null("Icon") as TextureRect
	if pic != null:
		var s := size.y * 0.36
		pic.size = Vector2(s, s)
		pic.position = (size - pic.size) * 0.5
	for c in _words.get_children():
		c.queue_free()
	var u := size.y / 1125.0
	if grand:   # Yahya, Dec 27: no "YOU WON" over an ordinary prize
		_label("GRAND PRIZE!", size.y * 0.13, int(96 * u), GOLD, true)
	_label(prize, size.y * 0.865, int(64 * u), CREAM, true)
	_label("Tap to continue", size.y * 0.955, int(30 * u), Color(CREAM, 0.8), false)

func _label(s: String, y: float, px: int, col: Color, head: bool) -> void:
	var l := Label.new()
	l.set_meta("hs", true)
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres") if head else load("res://assets/fonts/alegreya_sans_bold.ttf"))
	var f: Font = l.get_theme_font("font")
	while px > 16 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x * 0.86:
		px -= 2
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(6, px / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(size.x, px * 1.5)
	l.position = Vector2(0, y - l.size.y * 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(l)

func _say() -> void:
	_said = true
	create_tween().tween_property(_words, "modulate:a", 1.0, 0.35)

func _process(dt: float) -> void:
	if _film == null:
		return
	_t += dt
	if not _said and _t >= minf(SHOWN_AT, _len - 1.0):
		_say()
	if not _film.paused and _t >= _len - HOLD_BEFORE_END:
		_film.paused = true

func _gui_input(e: InputEvent) -> void:
	if not ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		return
	accept_event()
	press()

## One tap: the words now; the next: shut.
func press() -> void:
	if not _said:
		_say()
		return
	if _words.modulate.a < 0.6:
		return
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func():
		done.emit()
		queue_free())
