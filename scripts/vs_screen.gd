class_name VsScreen
extends Control
## The Arena VS screen, drawn on Yahya's art (assets/art/ui/vs_screen.jpg, a
## 1125x2000 picture split by a gold lightning seam: crimson top-left, steel-blue
## bottom-right, a gold VS emblem in the middle, two empty name plates).
## The two halves slam in from the sides, the seam flashes, both fighters slide
## in, the VS emblem pops and the names appear on the plates.

signal done

const ART := "res://assets/art/ui/vs_screen.jpg"
const SIZE := Vector2(1125, 2000)
## the lightning seam, in picture UV: from the top edge to the bottom-left
const SEAM_A := Vector2(0.978, 0.0)
const SEAM_B := Vector2(0.0, 0.975)
const EMBLEM := Rect2(280, 700, 570, 580)
const PLATE_TOP := Rect2(105, 425, 450, 100)   # inner dark part of the top-left plate (champion)
const PLATE_LOW := Rect2(560, 1480, 455, 100)  # and of the bottom-right one (hero)
const LEN := 2.0

const HALF_SHADER := """
shader_type canvas_item;
uniform float side = 1.0;
uniform vec2 a;
uniform vec2 b;
void fragment() {
	vec2 d = b - a;
	vec2 p = UV - a;
	float c = d.x * p.y - d.y * p.x;
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= side > 0.0 ? step(0.0, c) : step(c, 0.0);
}
"""

const EMBLEM_SHADER := """
shader_type canvas_item;
void fragment() {
	COLOR = texture(TEXTURE, UV);
	float r = length((UV - vec2(0.5)) * 2.0);
	COLOR.a *= 1.0 - smoothstep(0.78, 1.0, r);
}
"""

var art: Control
var flash: ColorRect

static func has_art() -> bool:
	return ResourceLoader.exists(ART)

## p_cls / e_cls pick the drawn heroes; face is the hero's face style ("western"...).
func setup(p_name: String, p_cls: String, face: String, e_name: String, e_cls: String, font: Font) -> void:
	position = Vector2.ZERO
	var vs := get_viewport().get_visible_rect().size
	size = vs
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("#0b0e14")
	bg.size = vs
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# everything below is laid out in picture pixels, scaled to cover the screen
	var k := maxf(vs.x / SIZE.x, vs.y / SIZE.y)
	art = Control.new()
	art.size = SIZE
	art.scale = Vector2(k, k)
	art.position = (vs - SIZE * k) * 0.5
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var tex: Texture2D = load(ART)
	var sh := Shader.new()
	sh.code = HALF_SHADER
	var halves: Array[TextureRect] = []
	for side in [1.0, -1.0]:
		var h := TextureRect.new()
		h.texture = tex
		h.size = SIZE
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("side", side)
		m.set_shader_parameter("a", SEAM_A)
		m.set_shader_parameter("b", SEAM_B)
		h.material = m
		h.position.x = -SIZE.x * side
		art.add_child(h)
		halves.append(h)
	# the fighters stand in opposite corners, clear of the emblem: the hero
	# bottom-left beside the lower plate, the champion top-right beside the upper
	var fp := _fighter(_hero_tex(p_cls, face), false, Vector2(250, 1985), 690.0)
	var fe := _fighter(_foe_tex(e_cls), true, Vector2(870, 695), 640.0)
	# the emblem is drawn again on top of them, so it can pop
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = EMBLEM
	var em := TextureRect.new()
	em.texture = at
	em.size = EMBLEM.size
	em.position = EMBLEM.position
	em.pivot_offset = EMBLEM.size * 0.5
	em.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var esh := Shader.new()
	esh.code = EMBLEM_SHADER
	var emat := ShaderMaterial.new()
	emat.shader = esh
	em.material = emat
	em.modulate.a = 0.0
	art.add_child(em)
	# each name on the plate at its fighter's height
	var lp := _plate_label(p_name, PLATE_LOW, Color("#cfe6ff"), font)
	var le := _plate_label(e_name, PLATE_TOP, Color("#ffe1a0"), font)
	flash = ColorRect.new()
	flash.color = Color(1.0, 0.95, 0.75, 0.0)
	flash.size = vs
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	# the timeline
	var tw := create_tween()
	tw.set_parallel(true)
	for h in halves:
		tw.tween_property(h, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		Sfx.play("crit")
		flash.color.a = 0.85
		_shake(14.0))
	tw.chain().set_parallel(true)
	tw.tween_property(flash, "color:a", 0.0, 0.35)
	var fpx := fp.position.x
	var fex := fe.position.x
	fp.position.x -= 500.0
	fe.position.x += 500.0
	tw.tween_property(fp, "position:x", fpx, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(fe, "position:x", fex, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(fp, "modulate:a", 1.0, 0.15)
	tw.tween_property(fe, "modulate:a", 1.0, 0.15)
	em.scale = Vector2(2.4, 2.4)
	tw.tween_property(em, "scale", Vector2.ONE, 0.3).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(em, "modulate:a", 1.0, 0.12).set_delay(0.12)
	tw.tween_property(lp, "modulate:a", 1.0, 0.25).set_delay(0.3)
	tw.tween_property(le, "modulate:a", 1.0, 0.25).set_delay(0.3)
	# the emblem throbs once while the names show
	tw.chain().tween_property(em, "scale", Vector2(1.08, 1.08), 0.18)
	tw.chain().tween_property(em, "scale", Vector2.ONE, 0.22)
	tw.chain().tween_interval(LEN - 1.6)
	tw.chain().tween_property(self, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func():
		done.emit()
		queue_free())

func _fighter(tex: Texture2D, flip: bool, feet: Vector2, h: float) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	if tex != null:
		r.texture = tex
		var w := h * float(tex.get_width()) / float(tex.get_height())
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.size = Vector2(w, h)
		r.flip_h = flip
		r.position = Vector2(feet.x - w * 0.5, feet.y - h)
	art.add_child(r)
	return r

func _hero_tex(cls: String, face: String) -> Texture2D:
	var base := "res://assets/art/units/hero_" + cls
	if face != "" and face != "western" and ResourceLoader.exists(base + "_" + face + ".png"):
		return load(base + "_" + face + ".png")
	return load(base + ".png") if ResourceLoader.exists(base + ".png") else null

func _foe_tex(cls: String) -> Texture2D:
	var path := "res://assets/art/units/foe_" + cls + ".png"
	return load(path) if ResourceLoader.exists(path) else null

func _plate_label(txt: String, r: Rect2, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 56)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#1a0d05"))
	l.add_theme_constant_override("outline_size", 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.position = r.position
	l.size = r.size
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(l)
	return l

func _shake(amt: float) -> void:
	var base := art.position
	var tw := create_tween()
	for i in 6:
		var a := amt * (1.0 - i / 6.0)
		tw.tween_property(art, "position", base + Vector2(randf_range(-a, a), randf_range(-a, a)), 0.03)
	tw.tween_property(art, "position", base, 0.03)
