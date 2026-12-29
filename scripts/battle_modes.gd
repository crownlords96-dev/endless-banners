extends Control
## The SELECT BATTLE MODE page (Yahya, Dec 25): it opens every time the lobby's
## BATTLE button is tapped. Four cards: Map Battle, Arena, the World Boss
## (Jarl of the North) and the Civilization War. A weekend event that is not
## running shows its chained card ("EVENT ENDED", LOCKED) with a live countdown
## to its next battle.
## The art is Yahya's own page picture, cut by tools/cut_battle_modes.py into
## assets/art/modes/: page.jpg (all cards open) and lock_boss.jpg / lock_civ.jpg
## laid over it. Every place below is in the picture's own 2576x1449 pixels.

signal pick(id: String)   # "map", "arena", "boss", "civ", "back", "settings", "gold", "gems"

const ART := "res://assets/art/modes/"
const SIZE := Vector2(2576, 1449)
const LOCKS := {"boss": Rect2(1296, 340, 596, 964), "civ": Rect2(1918, 340, 576, 964)}
const HIT := {
	"map": Rect2(110, 366, 528, 940), "arena": Rect2(720, 366, 528, 940),
	"boss": Rect2(1310, 356, 572, 950), "civ": Rect2(1942, 366, 532, 940),
	"back": Rect2(0, 0, 196, 196), "settings": Rect2(2450, 10, 116, 116),
	"gold": Rect2(1880, 24, 260, 84), "gems": Rect2(2156, 24, 276, 84),
}
const WAIT_AT := {"boss": Vector2(1596, 997), "civ": Vector2(2210, 997)}
const GOLD_AT := Vector2(2039, 64)
const GEMS_AT := Vector2(2324, 64)
const CREAM := Color("#fbe9c4")
const OUT := Color("#2a1608")

## Asked every second: {"gold": "40", "gems": "0", "arena": bool (open),
## "arena_note": String, "boss": {"open": bool, "wait": String}, "civ": {...}}
var state_cb: Callable
var _stage: Control
var _locks := {}
var _waits := {}
var _gold: Label
var _gems: Label
var _arena_dim: Control
var _arena_note: Label
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var page: Texture2D = load(ART + "page.jpg")
	# wider or taller screens: the same picture fills the edges, darkened
	var fill := TextureRect.new()
	fill.texture = page
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.modulate = Color(0.13, 0.1, 0.08)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.add_child(_pic(page, Rect2(Vector2.ZERO, SIZE)))
	for k in LOCKS:
		var l := _pic(load(ART + "lock_%s.jpg" % k), LOCKS[k])
		_stage.add_child(l)
		_locks[k] = l
		var w := _text(WAIT_AT[k], 404, 37)
		_stage.add_child(w)
		_waits[k] = w
	# the Arena before it is unlocked: dimmed, with what opens it
	_arena_dim = ColorRect.new()
	(_arena_dim as ColorRect).color = Color(0.05, 0.03, 0.02, 0.62)
	_arena_dim.position = Vector2(748, 420)
	_arena_dim.size = Vector2(468, 600)
	_arena_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_arena_dim)
	_arena_note = _text(Vector2(982, 720), 440, 38)
	_arena_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arena_note.position.y -= 80
	_arena_note.size.y = 200
	_stage.add_child(_arena_note)
	_gold = _text(GOLD_AT, 140, 40)
	_stage.add_child(_gold)
	_gems = _text(GEMS_AT, 140, 40)
	_stage.add_child(_gems)
	for id in HIT:
		_stage.add_child(_hit(id, HIT[id]))
	resized.connect(_fit)
	_fit()
	refresh()

func _pic(tex: Texture2D, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## A centred line of text around `at`.
func _text(at: Vector2, w: float, px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_bold.ttf"))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", OUT)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, px * 1.5)
	l.position = at - l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A see-through button over a card or a corner button; it lights up while held.
func _hit(id: String, r: Rect2) -> Button:
	var b := Button.new()
	b.name = "Mode_" + id
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1.0, 0.92, 0.7, 0.16)
	lit.set_corner_radius_all(int(minf(r.size.x, r.size.y) * (0.5 if id in ["back", "settings"] else 0.06)))
	b.add_theme_stylebox_override("pressed", lit)
	b.pressed.connect(func(): pick.emit(id))
	return b

func _fit() -> void:
	var k := minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.scale = Vector2(k, k)
	_stage.position = ((size - SIZE * k) * 0.5).round()

func _process(dt: float) -> void:
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		refresh()

func refresh() -> void:
	if not state_cb.is_valid():
		return
	var s: Dictionary = state_cb.call()
	CountUp.put(_gold, String(s.get("gold", "")), "gold")
	CountUp.put(_gems, String(s.get("gems", "")), "gems")
	var arena_on := bool(s.get("arena", true))
	_arena_dim.visible = not arena_on
	_arena_note.visible = not arena_on
	_arena_note.text = String(s.get("arena_note", ""))
	for k in LOCKS:
		var e: Dictionary = s.get(k, {})
		var open := bool(e.get("open", false))
		_locks[k].visible = not open
		_waits[k].visible = not open
		_waits[k].text = String(e.get("wait", ""))
