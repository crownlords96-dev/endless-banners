extends Control
## "Archers only" pop-up (Yahya, Dec 27): a player with no shooter commander still sees
## the Archery Range button; pressing it opens this instead of the page. It says the
## event is for shooters and where shooter commanders come from. Built from the range
## page's own parts. Any tap on GOT IT or outside the board shuts it.

const ART := "res://assets/art/range/"
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#f6e3b4")
const GOLD := Color("#f2cf7a")
const OUT := Color("#1a0d05")
const WAYS := ["Open chests in the Tavern", "Spin the Lucky Wheel on Friday", "Buy one in the Store"]
## a picture beside each way, so it is known at a glance
const WAY_PIC := ["res://assets/art/tavern/chest_silver.png", "res://assets/art/wheel/disc.png", "res://assets/art/store/gems_2.png"]

var _stage: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var pw := 760.0
	var ph := pw * 673.0 / 640.0
	var px := (SIZE.x - pw) * 0.5
	var py := 130.0
	_pic("panel", Rect2(px, py, pw, ph), false)
	_text("ARCHERS ONLY", Vector2(1000, py + ph * 0.135), 430, 38, GOLD, true)
	_pic("icon_bow", Rect2(1000 - 70, py + ph * 0.255, 140, 140))
	_text("This event is for shooter commanders.", Vector2(1000, py + ph * 0.49), 620, 32, CREAM)
	_text("Get a shooter commander to enter:", Vector2(1000, py + ph * 0.545), 620, 28, GOLD)
	for i in WAYS.size():
		var r := Rect2(px + pw * 0.11, py + ph * (0.60 + i * 0.108), pw * 0.78, ph * 0.098)
		var n := NinePatchRect.new()
		n.texture = load(ART + "tier.png")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			n.set_patch_margin(side, 34)
		n.position = r.position
		n.size = r.size
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(n)
		var ic := TextureRect.new()
		ic.texture = load(WAY_PIC[i])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size = Vector2(54, 54)
		ic.position = Vector2(r.position.x + 40, r.get_center().y - 27)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(ic)
		if i == 1:   # the wheel = its disc, lit, with the golden hub on it
			ic.modulate = Color(2.0, 1.8, 1.5)
			var hub: TextureRect = ic.duplicate()
			hub.modulate = Color.WHITE
			hub.texture = load("res://assets/art/wheel/hub.png")
			hub.size = Vector2(22, 22)
			hub.position = ic.position + Vector2(16, 16)
			_stage.add_child(hub)
		_text(WAYS[i], r.get_center() + Vector2(34, 0), r.size.x - 190, 28, CREAM)
	var br := Rect2(1000 - 250, py + ph + 14, 500, 103)
	_pic("res://assets/art/buttons/main.png", br, false)
	_text("GOT IT", br.get_center() - Vector2(0, 4), 260, 44, Color.WHITE, true)
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - SIZE * k) * 0.5

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		accept_event()
		queue_free()

func _pic(nm: String, r: Rect2, keep := true) -> void:
	var t := TextureRect.new()
	t.texture = load(nm if nm.begins_with("res://") else ART + nm + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(t)

func _text(s: String, at: Vector2, w: float, px: int, col: Color, head := false) -> void:
	var l := Label.new()
	l.text = s
	l.set_meta("hs", true)
	l.add_theme_font_override("font", load("res://assets/fonts/cinzel_bold.tres") if head else load("res://assets/fonts/alegreya_sans_bold.ttf"))
	var f: Font = l.get_theme_font("font")
	var size_px := px
	while size_px > 16 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > w * (0.86 if head else 1.0):
		size_px -= 2
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", maxi(5, size_px / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(w, px * 1.5)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(l)
