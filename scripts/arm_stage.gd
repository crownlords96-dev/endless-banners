extends Control
## Armory centre stage: the selected weapon standing over a glowing pedestal.
## Each weapon enters with its own motion (picked from its element or special
## effect), then floats gently. Tapping the stage emits `opened`.

signal opened

const MOTIONS := ["drop", "spin", "slide", "flash", "rise", "frost", "slam", "swing"]
const BY_EL := {"fire": "rise", "ice": "frost", "lightning": "flash"}
const BY_UQ := {"ward": "drop", "execute": "slam", "giant": "slam", "bleed": "swing", "overpower": "spin",
	"fervor": "spin", "second": "rise", "thorns": "frost"}

var col := Color.WHITE
var tex_rect: TextureRect
var motion := ""
var t := 0.0          # time since the weapon arrived
var bob := true
var flash_a := 0.0
var ring_a := 0.0     # shockwave
var parts: Array = [] # {p, v, l, c, s}
var shake := 0.0
var tw: Tween

static func motion_for(w: Dictionary) -> String:
	if w.has("mo"):
		return String(w["mo"])
	if w.has("el"):
		return String(BY_EL.get(String(w["el"]), "drop"))
	if w.has("uq"):
		return String(BY_UQ.get(String(w["uq"]), "drop"))
	return MOTIONS[absi(hash(String(w["id"]))) % MOTIONS.size()]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	tex_rect = TextureRect.new()
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex_rect)
	resized.connect(_layout)
	gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			opened.emit())

func _rest() -> Rect2:
	var h := size.y * 0.86
	var w := h * 0.36
	return Rect2(Vector2((size.x - w) * 0.5, size.y * 0.02), Vector2(w, h))

func _layout() -> void:
	if tex_rect == null:
		return
	var r := _rest()
	tex_rect.size = r.size
	tex_rect.pivot_offset = r.size * Vector2(0.5, 0.6)
	if tw == null or not tw.is_running():
		tex_rect.position = r.position

## Show a weapon. animate=false places it at once (used when the window is rebuilt).
func show_weapon(texture: Texture2D, w: Dictionary, animate := true) -> void:
	if tex_rect == null:
		_ready()
	col = Color(String(w.get("c", "#ffffff")))
	tex_rect.texture = texture
	motion = motion_for(w)
	_layout()
	if tw != null:
		tw.kill()
	var r := _rest()
	tex_rect.position = r.position
	tex_rect.rotation = 0.0
	tex_rect.scale = Vector2.ONE
	tex_rect.modulate = Color.WHITE
	t = 0.0
	if not animate or not is_inside_tree():
		t = 2.0
		return
	tw = create_tween()
	var p0 := r.position
	match motion:
		"drop":   # falls from above and bounces on the pedestal
			tex_rect.position = p0 + Vector2(0, -size.y * 0.7)
			tex_rect.modulate.a = 0.0
			tw.tween_property(tex_rect, "modulate:a", 1.0, 0.12)
			tw.parallel().tween_property(tex_rect, "position", p0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_callback(_burst.bind(14, 1.0))
		"spin":   # whirls in while growing
			tex_rect.scale = Vector2(0.2, 0.2)
			tex_rect.rotation = -TAU
			tw.tween_property(tex_rect, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(tex_rect, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_callback(_burst.bind(10, 0.6))
		"slide":  # dashes in from the side with a tilt
			tex_rect.position = p0 + Vector2(-size.x * 0.8, 0)
			tex_rect.rotation = 0.5
			tw.tween_property(tex_rect, "position", p0, 0.38).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(tex_rect, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"flash":  # lightning: white flash, jolt
			tex_rect.modulate = Color(3, 3, 3, 0)
			flash_a = 1.0
			shake = 7.0
			tw.tween_property(tex_rect, "modulate", Color.WHITE, 0.35)
			tw.tween_callback(_burst.bind(16, 1.4))
		"rise":   # fire: rises from the pedestal in embers
			tex_rect.position = p0 + Vector2(0, size.y * 0.5)
			tex_rect.modulate = Color(1.6, 0.9, 0.5, 0.0)
			tw.tween_property(tex_rect, "position", p0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(tex_rect, "modulate", Color.WHITE, 0.6)
			for i in 18:
				_part(Vector2(size.x * 0.5 + randf_range(-40, 40), size.y * 0.9), Vector2(randf_range(-15, 15), randf_range(-160, -60)), 0.9, Color("#ffb347"))
		"frost":  # ice: grows out of a frost burst, blue tint fades
			tex_rect.scale = Vector2(0.6, 0.6)
			tex_rect.modulate = Color(0.6, 0.85, 1.6, 0.0)
			tw.tween_property(tex_rect, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(tex_rect, "modulate", Color.WHITE, 0.7)
			_burst(18, 1.1, Color("#bfeaff"))
		"slam":   # heavy: drops fast, shockwave and shake
			tex_rect.position = p0 + Vector2(0, -size.y * 0.35)
			tex_rect.scale = Vector2(1.35, 1.35)
			tex_rect.modulate.a = 0.0
			tw.tween_property(tex_rect, "modulate:a", 1.0, 0.08)
			tw.parallel().tween_property(tex_rect, "position", p0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(tex_rect, "scale", Vector2.ONE, 0.18)
			tw.tween_callback(_impact)
		"swing":  # swings like a pendulum and settles
			tex_rect.rotation = -1.1
			tex_rect.modulate.a = 0.0
			tw.tween_property(tex_rect, "modulate:a", 1.0, 0.15)
			tw.parallel().tween_property(tex_rect, "rotation", 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(_burst.bind(8, 0.7))

func _impact() -> void:
	ring_a = 1.0
	shake = 9.0
	_burst(20, 1.3)

func _burst(n: int, power: float, c: Color = Color(0, 0, 0, 0)) -> void:
	var cc := col if c.a == 0.0 else c
	var o := Vector2(size.x * 0.5, size.y * 0.86)
	for i in n:
		var a := randf() * TAU
		_part(o, Vector2(cos(a) * 1.6, sin(a) * 0.6 - 0.5) * randf_range(60, 150) * power, randf_range(0.5, 0.9), cc.lightened(0.3))

func _part(p: Vector2, v: Vector2, life: float, c: Color) -> void:
	parts.append({"p": p, "v": v, "l": life, "m": life, "c": c, "s": randf_range(2.0, 4.0)})

func _process(delta: float) -> void:
	t += delta
	flash_a = maxf(0.0, flash_a - delta * 3.0)
	ring_a = maxf(0.0, ring_a - delta * 1.8)
	shake = maxf(0.0, shake - delta * 30.0)
	for p in parts:
		p["p"] += p["v"] * delta
		p["v"] *= 0.96
		p["l"] -= delta
	parts = parts.filter(func(p): return p["l"] > 0.0)
	if tex_rect != null and tex_rect.texture != null:
		var settled: bool = tw == null or not tw.is_running()
		if settled:
			var r := _rest()
			tex_rect.position = r.position + Vector2(randf_range(-shake, shake), sin(t * 2.0) * 5.0)
		# a few idle sparkles rising around the weapon
		if randf() < delta * 6.0:
			_part(Vector2(size.x * 0.5 + randf_range(-60, 60), size.y * randf_range(0.3, 0.85)), Vector2(0, -25), 1.2, col.lightened(0.5))
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.88)
	var rx := minf(size.x * 0.42, 150.0)
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	# soft back glow
	for i in 6:
		var k := 1.0 - i / 6.0
		_ellipse(Vector2(size.x * 0.5, size.y * 0.5), rx * (0.4 + i * 0.12), size.y * (0.18 + i * 0.05), Color(col, 0.035 * k))
	# pedestal rings
	_ellipse(c, rx, rx * 0.22, Color(col, 0.16 + 0.08 * pulse))
	_ring(c, rx, rx * 0.22, Color(col.lightened(0.4), 0.8), 2.5)
	_ring(c, rx * 0.72, rx * 0.16, Color(1, 1, 1, 0.35), 1.5)
	_ring(c, rx * (1.05 + 0.06 * pulse), rx * (0.24 + 0.015 * pulse), Color(col, 0.35), 1.5)
	if ring_a > 0.0:
		var e := 1.0 - ring_a
		_ring(c, rx * (1.0 + e * 0.9), rx * 0.22 * (1.0 + e * 0.9), Color(col.lightened(0.5), ring_a), 3.0)
	for p in parts:
		var a: float = clampf(float(p["l"]) / float(p["m"]), 0.0, 1.0)
		draw_circle(p["p"], float(p["s"]) * a, Color(p["c"], a))
	if flash_a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash_a * 0.5))

func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _ring(c: Vector2, rx: float, ry: float, color: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, color, w, true)
