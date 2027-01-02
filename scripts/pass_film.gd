extends Control
## The season's opening film (Yahya, Jan 2 2027): plays once, the first time the player opens
## the Battle Pass in a season, over the page. SKIP ends it. The film carries no words: the
## season's name is written here, on the empty left half of its last shot.
## Films: FILM % season id, made from his MP4 by tools/pass_film.sh. No film = nothing plays.

signal done

const FILM := "res://assets/art/pass/film_%d.ogv"
const TITLE_LAST := 4.5      # seconds before the end when the name appears
const SKIP_AT := 1.0
const GOLD := Color("f2cc6b")
const CREAM := Color("f6ead2")
const OUT := Color("1a0f08")
const ORD := ["ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX"]

var season := {}
var sound := true

var _film: VideoStreamPlayer
var _words: Control
var _skip: Button
var _t := 0.0
var _len := 0.0
var _shut := false

static func has_film(s: Dictionary) -> bool:
	return not s.is_empty() and ResourceLoader.exists(FILM % int(s["id"]))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_film = VideoStreamPlayer.new()
	_film.stream = load(FILM % int(season["id"]))
	_film.expand = true
	_film.volume_db = 0.0 if sound else -80.0
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.finished.connect(shut)
	add_child(_film)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.modulate.a = 0.0
	add_child(_words)
	_skip = Button.new()
	_skip.text = "SKIP"
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.modulate.a = 0.0
	_skip.pressed.connect(shut)
	add_child(_skip)
	resized.connect(_fit)
	_fit()
	_film.play()
	_len = _film.get_stream_length()

## The film covers the screen on every shape, never bars.
func _fit() -> void:
	var k := maxf(size.x / 16.0, size.y / 9.0)
	_film.size = Vector2(16, 9) * k
	_film.position = (size - _film.size) * 0.5
	for c in _words.get_children():
		c.queue_free()
	var n := int(season["id"])
	_line("SEASON %s" % (ORD[n - 1] if n <= ORD.size() else str(n)), size.y * 0.40, int(size.y * 0.042), CREAM)
	_line(String(season["n"]).to_upper(), size.y * 0.49, int(size.y * 0.085), GOLD)
	_skip.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres"))
	_skip.add_theme_font_size_override("font_size", int(size.y * 0.042))
	_skip.add_theme_color_override("font_color", CREAM)
	_skip.add_theme_color_override("font_outline_color", OUT)
	_skip.add_theme_constant_override("outline_size", int(size.y * 0.012))
	_skip.size = Vector2(size.y * 0.24, size.y * 0.12)   # a wide target for a thumb
	_skip.position = Vector2(size.x - _skip.size.x - size.y * 0.05, size.y * 0.03)

func _line(s: String, y: float, px: int, col: Color) -> void:
	var l := Label.new()
	l.text = s
	var f: Font = load("res://assets/fonts/cinzel_bold.tres")
	while px > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x * 0.48:
		px -= 1
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(4, px / 6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(size.x * 0.5, px * 1.5)
	l.position = Vector2(size.x * 0.05, y - l.size.y * 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(l)

func _process(dt: float) -> void:
	_t += dt
	_skip.modulate.a = clampf((_t - SKIP_AT) * 3.0, 0.0, 0.85)
	if _len > 0.0:
		_words.modulate.a = clampf((_film.stream_position - (_len - TITLE_LAST)) * 1.6, 0.0, 1.0)

func shut() -> void:
	if _shut or (_skip.modulate.a <= 0.0 and _film.is_playing()):
		return
	_shut = true
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_property(_film, "volume_db", -50.0, 0.35)
	tw.chain().tween_callback(func():
		done.emit()
		queue_free())
