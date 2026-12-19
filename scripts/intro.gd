extends CanvasLayer
## Opening intro: plays once per launch over the title screen, tap anywhere to skip.
## Base video frames (12 fps, 360x640, nearest filter) come from 4x2 sprite sheets in
## assets/intro. The Crown 96 logo and its effects (pop-in, shadow, pulsing glow, shine
## sweep, gem sparkles) are drawn live on top of the sun.

signal done

const FPS := 12.0
const FRAMES := 121
const FW := 360.0
const FH := 640.0
const LOGO_AT := 6.0         # seconds: logo starts popping in
const HOLD := 2.0            # seconds on the last frame
const FADE := 0.5
# logo in 360x640 stage coords (spec: 600x403 at (60,215) in 720x1280)
const LOGO_POS := Vector2(30, 107.5)
const LOGO_SIZE := Vector2(300, 201.5)
# red gems on the 600x403 logo, for sparkles
const GEMS := [Vector2(91, 18), Vector2(290, 62), Vector2(245, 128), Vector2(335, 128), Vector2(150, 78),
	Vector2(48, 192), Vector2(290, 185), Vector2(543, 192), Vector2(178, 275), Vector2(410, 275), Vector2(295, 350)]

const SHADER := """
shader_type canvas_item;
uniform int mode = 0;            // 0 logo + shine, 1 shadow, 2 glow
uniform float shine = -1.0;      // band centre, 0..1 across the logo (outside = off)
uniform float blur = 0.0;        // blur radius in texels for shadow/glow
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	if (mode == 0) {
		vec4 c = texture(TEXTURE, UV);
		float d = (UV.x + UV.y * 0.45) / 1.45 - shine;
		float band = smoothstep(0.07, 0.0, abs(d));
		float gold = clamp((c.r + c.g) * 0.5 - c.b, 0.0, 1.0);
		c.rgb = mix(c.rgb, vec3(1.0, 1.0, 0.92), band * (0.35 + gold) * 0.8);
		COLOR = c;
	} else {
		float a = 0.0;
		float n = 0.0;
		for (int x = -2; x <= 2; x++) {
			for (int y = -2; y <= 2; y++) {
				a += texture(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * blur).a;
				n += 1.0;
			}
		}
		COLOR = vec4(tint.rgb, tint.a * a / n);
	}
}
"""

var t := 0.0
var finished := false
var stage: Control
var frame_rect: TextureRect
var sheets: Array[Texture2D] = []
var atlas := AtlasTexture.new()
var logo_box: Control
var logo: TextureRect
var glow: TextureRect
var shadow: TextureRect
var sparks: Control
var fader: ColorRect
var hint: Label

func _ready() -> void:
	layer = 90
	for i in range(1, 17):
		sheets.append(load("res://assets/intro/s_%02d.jpg" % i))
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(_on_input)
	add_child(bg)
	stage = Control.new()
	stage.size = Vector2(FW, FH)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(stage)
	frame_rect = TextureRect.new()
	frame_rect.texture = atlas
	frame_rect.size = Vector2(FW, FH)
	frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
	frame_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(frame_rect)
	_build_logo()
	hint = Label.new()
	hint.text = "Tap to skip"
	hint.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint.add_theme_constant_override("outline_size", 4)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(hint)
	fader = ColorRect.new()
	fader.color = Color(0, 0, 0, 0)
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fader)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_show_frame(0)

func _build_logo() -> void:
	var tex: Texture2D = load("res://assets/intro/logo.png")
	var sh := Shader.new()
	sh.code = SHADER
	logo_box = Control.new()
	logo_box.size = LOGO_SIZE
	logo_box.position = LOGO_POS
	logo_box.pivot_offset = LOGO_SIZE * 0.5
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_box.visible = false
	stage.add_child(logo_box)
	glow = _logo_layer(tex, sh, 2, 3.0, Color(1.0, 0.78, 0.25, 1.0))
	glow.position = -LOGO_SIZE * 0.04
	glow.size = LOGO_SIZE * 1.08
	shadow = _logo_layer(tex, sh, 1, 1.5, Color(0.05, 0.02, 0.05, 0.55))
	shadow.position = Vector2(4, 6)
	logo = _logo_layer(tex, sh, 0, 0.0, Color.WHITE)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sparks = Control.new()
	sparks.size = LOGO_SIZE
	sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sparks.draw.connect(_draw_sparks)
	logo_box.add_child(sparks)

func _logo_layer(tex: Texture2D, sh: Shader, mode: int, blur: float, tint: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = LOGO_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("blur", blur)
	m.set_shader_parameter("tint", tint)
	r.material = m
	logo_box.add_child(r)
	return r

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := maxf(vs.x / FW, vs.y / FH)
	stage.scale = Vector2(s, s)
	stage.position = (vs - Vector2(FW, FH) * s) * 0.5
	hint.position = Vector2(vs.x - 96, vs.y - 34)

func _show_frame(i: int) -> void:
	i = clampi(i, 0, FRAMES - 1)
	var sheet := i / 8
	var k := i % 8
	atlas.atlas = sheets[sheet]
	atlas.region = Rect2((k % 4) * FW, (k / 4) * FH, FW, FH)

func _process(delta: float) -> void:
	if finished:
		return
	t += delta
	var end := FRAMES / FPS
	_show_frame(int(t * FPS))
	if t >= LOGO_AT:
		_animate_logo(t - LOGO_AT)
	if t >= end + HOLD:
		fader.color.a = clampf((t - end - HOLD) / FADE, 0.0, 1.0)
		if t >= end + HOLD + FADE:
			_finish()

func _animate_logo(lt: float) -> void:
	logo_box.visible = true
	var p := clampf(lt / 0.9, 0.0, 1.0)
	# ease-out-back from 0 to 1, overshooting to about 1.08
	var c := 1.70158 * 0.75
	var e := 1.0 + (c + 1.0) * pow(p - 1.0, 3) + c * pow(p - 1.0, 2)
	logo_box.scale = Vector2.ONE * maxf(e, 0.001)
	logo_box.modulate.a = clampf(lt / 0.45, 0.0, 1.0)
	var ga := 0.35 + 0.35 * (0.5 + 0.5 * sin(lt * TAU / 1.6))
	(glow.material as ShaderMaterial).set_shader_parameter("tint", Color(1.0, 0.78, 0.25, ga))
	var sp := fmod(lt, 2.4) / 0.9   # sweep takes 0.9 s, then rests
	(logo.material as ShaderMaterial).set_shader_parameter("shine", -0.2 + sp * 1.4 if sp <= 1.0 else -1.0)
	sparks.queue_redraw()

func _draw_sparks() -> void:
	var lt := t - LOGO_AT
	if lt < 0.6:
		return
	var k := LOGO_SIZE.x / 600.0
	for i in GEMS.size():
		var ph := fmod(lt * 0.9 + float(i) * 0.37, 1.6)
		if ph > 0.5:
			continue
		var a := sin(ph / 0.5 * PI)
		var p: Vector2 = GEMS[i] * k
		var r := 1.0 + 4.0 * a
		var col := Color(1, 1, 0.9, a)
		sparks.draw_rect(Rect2(p.x - r, p.y - 0.5, r * 2.0, 1.0), col)
		sparks.draw_rect(Rect2(p.x - 0.5, p.y - r, 1.0, r * 2.0), col)
		sparks.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 2.0, 2.0), Color(1, 1, 1, a))

func _on_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		_finish()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not finished:
		_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	done.emit()
	queue_free()

## Test helper: jump to a time (seconds) and draw that moment.
func seek(sec: float) -> void:
	t = sec
	_show_frame(int(t * FPS))
	if t >= LOGO_AT:
		_animate_logo(t - LOGO_AT)
