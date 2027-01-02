class_name TitleScene
extends Control
## The start page picture: Baybars before the desert city at sunset, one wide
## picture from Yahya (Gemini, Dec 30). He stands on the right; the left side
## is calm for the logo and the menu (main.v_title puts them there).
## Small life on top: the sun breathes and dust drifts in the wind.
##
## The loading picture (boot_baybars.png, set in project.godot) is the same
## picture cut to 20:9 from its top edge, so on a phone the loading screen
## turns into this page without a jump. Change both together.

## The picture of each Battle Pass season (by its id); 0 = every other day.
## sun = the bright spot, face = who stays in view on upright screens (shares of the picture),
## duel = two fighters, one on each side: main.v_title puts logo and menu between them.
const PICS := {
	0: {"pic": "res://assets/art/title_baybars.jpg", "sun": Vector2(0.56, 0.62), "face": 0.70, "duel": false},
	# season two (Yahya, Jan 2 2027): Baybars against the Masked Ronin
	2: {"pic": "res://assets/art/title_season2.jpg", "sun": Vector2(0.86, 0.46), "face": 0.71, "duel": true},
}
const DUST := 34

var t := 0.0
var now := {}                            # the entry of PICS on show
var _pic: Texture2D
var _dust: Array = []                    # {p (share of the screen), v, r, ph, a}
var _glow: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pick()
	_glow = _make_glow()
	for i in DUST:
		_dust.append({"p": Vector2(randf(), randf_range(0.35, 1.0)), "v": Vector2(randf_range(0.012, 0.04), randf_range(-0.012, 0.004)),
			"r": randf_range(1.5, 4.0), "ph": randf() * TAU, "a": randf_range(0.25, 0.6)})

## Takes the picture of the running season (main.v_title asks each time the page opens).
func pick() -> void:
	var want: Dictionary = PICS.get(int(BattlePass.season().get("id", 0)), PICS[0])
	if want != now:
		now = want
		_pic = load(String(now["pic"]))
		queue_redraw()

func duel() -> bool:
	return bool(now["duel"])

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	for d in _dust:
		d["p"] += d["v"] * delta
		if d["p"].x > 1.03 or d["p"].y < 0.2:
			d["p"] = Vector2(-0.03 if randf() < 0.6 else randf(), randf_range(0.5, 1.02))
	queue_redraw()

## The picture fills the screen. A wider screen loses the bottom only (never
## the helmet); a narrower one loses the sides.
func pic_rect() -> Rect2:
	var s := _pic.get_size()
	var k := maxf(size.x / s.x, size.y / s.y)
	var full := s * k
	var x := (size.x - full.x) * 0.5
	if size.y > size.x:
		x = clampf(size.x * 0.5 - full.x * float(now["face"]), size.x - full.x, 0.0)
	return Rect2(Vector2(x, 0.0), full)

func _draw() -> void:
	var r := pic_rect()
	draw_texture_rect(_pic, r, false)
	var sun := r.position + r.size * (now["sun"] as Vector2)
	var g := r.size.y * (0.36 + 0.02 * sin(t * 0.9))
	draw_texture_rect(_glow, Rect2(sun - Vector2(g, g), Vector2(g, g) * 2.0), false, Color(1.0, 0.86, 0.5, 0.13 + 0.06 * sin(t * 0.9)))
	for d in _dust:
		var p: Vector2 = d["p"] * size + Vector2(0, sin(t * 0.8 + d["ph"]) * 5.0)
		var a: float = d["a"] * (0.55 + 0.45 * sin(t * 1.3 + d["ph"]))
		var q: float = d["r"]
		draw_texture_rect(_glow, Rect2(p - Vector2(q, q), Vector2(q, q) * 2.0), false, Color(1.0, 0.93, 0.72, a))

func _make_glow() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex
