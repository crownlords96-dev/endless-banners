extends Control
## The daily tasks window (Yahya, Jan 2): opened from the Events page. Yahya's Gemini
## design is one picture with empty plates (tools/cut_tasks_window.py); the game writes
## the words and numbers on it, fills the three bars and lights the button of a task
## whose prize waits. The X or a tap outside the board closes it.

signal claim(i: int)

const ART := "res://assets/art/events/"
const SIZE := Vector2(2000, 1125)
const CREAM := Color("#fbe9c4")
const INK := Color("#4a2a0c")
const OUT := Color("#2a1608")
const ROW_Y := [406.0, 610.0, 815.0]          # the middle of each row's button and coin plate
const BAR := Rect2(712, 428, 332, 26)          # row 1's groove; the others are ROW_Y apart
const BTN := Rect2(1268, 350, 240, 116)        # row 1's button patch
const BOARD := Rect2(390, 110, 1230, 920)

var _stage: Control
var _rows := []      # per task: {"t", "n", "fill", "gold", "btn", "pic", "word"}
var _left: Label
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.015, 0.0, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_stage = Control.new()
	_stage.size = SIZE
	add_child(_stage)
	var pic := TextureRect.new()
	pic.texture = load(ART + "tasks_window.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(pic)
	# anywhere outside the board closes; the board itself swallows taps
	var shut := _clear_btn(Rect2(Vector2.ZERO, SIZE))
	shut.pressed.connect(queue_free)
	var hold := Control.new()
	hold.position = BOARD.position
	hold.size = BOARD.size
	hold.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.add_child(hold)
	var x := _clear_btn(Rect2(1530, 170, 110, 110))
	x.name = "Tasks_close"
	x.pressed.connect(queue_free)
	_stage.add_child(_text("DAILY TASKS", Vector2(1000, 188), 560, 58, CREAM, OUT))
	var full: Texture2D = load(ART + "tasks_bar_full.png")
	for i in 3:
		var dy: float = ROW_Y[i] - ROW_Y[0]
		var t := _text("", Vector2.ZERO, 300, 34, CREAM, OUT, HORIZONTAL_ALIGNMENT_LEFT)
		t.position = Vector2(700, 352 + dy)
		_stage.add_child(t)
		var n := _text("", Vector2.ZERO, 100, 30, CREAM, OUT, HORIZONTAL_ALIGNMENT_RIGHT)
		n.position = Vector2(948, 384 + dy)
		_stage.add_child(n)
		# the groove, empty, then the golden fill cut to the task's share
		var empty := TextureRect.new()
		empty.texture = load(ART + "tasks_bar_empty.png")
		empty.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		empty.position = BAR.position + Vector2(0, dy)
		empty.size = BAR.size
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(empty)
		var clip := Control.new()
		clip.clip_contents = true
		clip.position = empty.position
		clip.size = Vector2(0, BAR.size.y)
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(clip)
		var fill := TextureRect.new()
		fill.texture = full
		fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fill.size = BAR.size
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(fill)
		var g := _text("", Vector2(1204, ROW_Y[i] + 1), 90, 30, INK, Color(0, 0, 0, 0))
		_stage.add_child(g)
		var bp := TextureRect.new()
		bp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bp.position = BTN.position + Vector2(0, dy)
		bp.size = BTN.size
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(bp)
		var w := _text("", Vector2(1388, ROW_Y[i]), 200, 32, Color.WHITE, OUT)
		_stage.add_child(w)
		var b := _clear_btn(Rect2(bp.position, bp.size))
		b.name = "Task_%d" % i
		b.pressed.connect(func(): claim.emit(i))
		_rows.append({"t": t, "n": n, "fill": clip, "gold": g, "btn": b, "pic": bp, "word": w})
	_left = _text("", Vector2(1038, 981), 170, 28, INK, Color(0, 0, 0, 0))
	_stage.add_child(_left)
	resized.connect(_fit)
	_fit()
	refresh()

func _clear_btn(r: Rect2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "disabled", "pressed"]:
		b.add_theme_stylebox_override(st, none)
	b.position = r.position
	b.size = r.size
	_stage.add_child(b)
	return b

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = ((size - SIZE * k) * 0.5).round()

func _text(s: String, at: Vector2, w: float, px: int, col: Color, out: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_bold.ttf"))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if out.a > 0.0:
		l.add_theme_color_override("font_outline_color", out)
		l.add_theme_constant_override("outline_size", maxi(6, px / 5))
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.4)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _process(dt: float) -> void:
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		_clock()

## Time until the new day's tasks.
func _clock() -> void:
	var d := Time.get_datetime_dict_from_system()
	var left := 86400 - (int(d["hour"]) * 3600 + int(d["minute"]) * 60 + int(d["second"]))
	_left.text = "%dh %02dm" % [left / 3600, (left % 3600) / 60]

func refresh() -> void:
	_clock()
	var tasks := ArenaTasks.list()
	for i in mini(tasks.size(), _rows.size()):
		var tk: Dictionary = tasks[i]
		var row: Dictionary = _rows[i]
		var have := int(tk["have"])
		var need := maxi(1, int(tk["need"]))
		var full := have >= need
		var paid := bool(tk["claimed"])
		(row["t"] as Label).text = String(tk["t"])
		(row["n"] as Label).text = "%d/%d" % [have, need]
		(row["fill"] as Control).size.x = BAR.size.x * have / need
		(row["gold"] as Label).text = str(int(tk["gold"]))
		(row["word"] as Label).text = "DONE" if paid else "CLAIM"
		(row["word"] as Label).modulate = Color.WHITE if (full and not paid) else Color(0.8, 0.8, 0.8)
		(row["pic"] as TextureRect).texture = load(ART + ("tasks_btn_on.png" if (full and not paid) else "tasks_btn_off.png"))
		(row["btn"] as Button).disabled = paid or not full
