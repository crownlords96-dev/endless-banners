extends Control
## The end of season two (Yahya, Dec 31): the mask breaks and shows who the commander is.
## About eight seconds under the red sky of his picture: the camera comes closer, the last
## cracks run over the mask, it bursts, and his name stands beside his open face.
## It plays by itself the first time the pass page opens in the last week, for everybody,
## and again from the button on that page. A tap closes it.

signal done

const SKY := """
shader_type canvas_item;
uniform float zoom = 1.0;
void fragment() {
	vec2 uv = (UV - 0.5) / zoom + 0.5;
	vec4 c = vec4(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * vec2(0.0022, 0.0038);
		c += texture(TEXTURE, uv + o) / 9.0;
	}
	float d = distance(UV, vec2(0.62, 0.42));
	COLOR = vec4(c.rgb * (0.92 - 0.55 * smoothstep(0.3, 0.95, d)), 1.0);
}
"""
const HIT := 3.5            # seconds: the mask bursts
const END := 8.0

var hero := "musashi"
var title := "MIYAMOTO MUSASHI"
var under := "Two Heavens"
var clue := ""
## The picture behind him, cut to the part without him, and the colour of its light.
var sky_pic := "res://assets/art/pass/bg_pass_2.jpg"
var sky_cut := Rect2(0, 60, 1130, 636)      # the tree, the wall and the ghosts
var glow := Color("#ff3b45")
var haze := Color("#d9a7ad")
var word := Color("#ff5a62")
var t := 0.0
var _holder: Node3D
var _mask: Mask3D
var _cam: Camera3D
var _head: BoneAttachment3D
var _sky: TextureRect
var _vp: SubViewport
var _petals: Petals
var _flash: ColorRect
var _name: Label
var _under: Label
var _clue: Label
var _tap: Label
var _fire: OmniLight3D
var _cracked := 0
var _burst := false
var _tall := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 20
	_sky = TextureRect.new()
	var at := AtlasTexture.new()
	at.atlas = load(sky_pic)
	at.region = sky_cut
	_sky.texture = ImageTexture.create_from_image(at.get_image())
	_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SKY
	_sky.material = ShaderMaterial.new()
	(_sky.material as ShaderMaterial).shader = sh
	add_child(_sky)
	_weather()
	_stage()
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.86, 0.84, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_clue = _label("cinzel", 26, Color("#e9d8c2"))
	_clue.text = clue
	_name = _label("cinzel", 58, Color("#fff3ea"))
	_name.text = title
	_under = _label("cinzel", 24, word)
	_under.text = under
	_tap = _label("cinzel", 15, Color("#cdbfb4"))
	_tap.text = "TAP TO CONTINUE"
	resized.connect(_place)
	_place()
	Sfx.play("wind")

func _weather() -> void:
	_petals = Petals.new()
	_petals.count = 26
	add_child(_petals)

func _label(font: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://assets/fonts/%s.ttf" % font))
	l.set_meta("px", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.03, 0.9))
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l

func _place() -> void:
	var k := size.y / 540.0
	for l in [_name, _under, _clue, _tap]:
		var px := int(int(l.get_meta("px")) * k)
		l.add_theme_font_size_override("font_size", px)
		l.add_theme_constant_override("outline_size", maxi(4, px / 6))
		l.size = Vector2(size.x * 0.46, 10)
	_clue.position = Vector2(size.x * 0.06, size.y * 0.40)
	_name.position = Vector2(size.x * 0.06, size.y * 0.32)
	_under.position = Vector2(size.x * 0.065, size.y * 0.62)
	_tap.position = Vector2(size.x * 0.065, size.y * 0.88)

func _stage() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = haze
	env.ambient_light_energy = 0.42
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var moon := DirectionalLight3D.new()     # from his right, over the camera
	moon.rotation_degrees = Vector3(-30, 34, 0)
	moon.light_energy = 1.05
	moon.light_color = Color("#f4e9f2")
	_vp.add_child(moon)
	var red := DirectionalLight3D.new()      # the red sky on his back
	red.rotation_degrees = Vector3(-14, -140, 0)
	red.light_energy = 1.5
	red.light_color = glow
	_vp.add_child(red)
	_fire = OmniLight3D.new()
	_fire.light_color = glow
	_fire.light_energy = 0.0
	_fire.omni_range = 1.6
	_vp.add_child(_fire)
	_cam = Camera3D.new()
	_cam.fov = 30
	_cam.near = 0.05
	_vp.add_child(_cam)
	_holder = Char3D.build(hero)
	_vp.add_child(_holder)
	_tall = _holder.scale.y
	_holder.rotation.y = 0.46
	_dress()
	var ap: AnimationPlayer = _holder.get_meta("anim")
	ap.play("idle2")          # its first moment: both swords wide, nothing before his face
	ap.speed_scale = 0.008
	var sk: Skeleton3D = _holder.get_meta("skel")
	_head = BoneAttachment3D.new()
	sk.add_child(_head)
	for i in sk.get_bone_count():
		if String(sk.get_bone_name(i)).ends_with("Head"):
			_head.bone_name = sk.get_bone_name(i)

func _dress() -> void:
	_mask = Mask3D.put(_holder, 7)

func _ease(a: float, b: float) -> float:
	return smoothstep(a, b, t)

func _process(dt: float) -> void:
	# the burst itself runs slowly
	var pace := 1.0
	if _burst:
		pace = lerpf(0.28, 1.0, clampf((t - HIT) / 1.3, 0.0, 1.0))
	t += dt
	if _mask != null:
		if t < HIT:
			_mask.cracks(8.0 if t > 1.7 else 7.0)
			var s := _ease(1.5, HIT)
			_mask.strain(s * s * (0.8 + 0.2 * sin(t * 31.0)))
			_fire.light_energy = 1.6 * s * s
			for at in [1.7, 2.5, 3.05]:
				if t >= at and _cracked < [1.7, 2.5, 3.05].find(at) + 1:
					_cracked += 1
					Sfx.play("ice")
		_mask.pace = pace
	_holder.scale.y = _tall * (1.0 + 0.0035 * sin(t * 1.9))      # he breathes
	var face := _head.global_position + Vector3(0, 0.12, 0)
	_fire.global_position = face + Vector3(0, 0, 0.45)
	if t >= HIT and not _burst:
		_burst = true
		_mask.strain(0.35)
		_mask.shatter(_holder, 0.0)
		Sfx.play("ice")
		Sfx.play("gong")
	# far, then close on the mask, then back until the swords show
	var near := _ease(0.2, HIT)
	var back := _ease(HIT + 1.3, HIT + 3.4)
	var dist := lerpf(lerpf(3.4, 1.25, near), 2.55, back)
	var shake := (0.006 * _ease(2.2, HIT) if t < HIT else 0.02 * exp(-(t - HIT) * 4.0))
	# he stands right of the middle: the words have the left side
	var side := lerpf(lerpf(0.34, 0.12, near), 0.34, back) * dist / 2.4
	var look := face + Vector3(-side, lerpf(lerpf(-0.22, 0.0, near), -0.16, back), 0)
	_cam.position = look + Vector3(0, 0.03, dist) + Vector3(sin(t * 47.0), cos(t * 53.0), 0) * shake
	_cam.look_at(look)
	(_sky.material as ShaderMaterial).set_shader_parameter("zoom", lerpf(lerpf(1.04, 1.2, near), 1.1, back))
	_flash.color.a = 0.75 * exp(-(t - HIT) * 5.5) if t >= HIT else 0.0
	if t >= HIT:
		_fire.light_energy = 3.0 * exp(-(t - HIT) * 3.0)
	_petals.gust = exp(-(t - HIT) * 0.9) if t >= HIT else 0.12 * near
	_clue.modulate.a = _ease(0.3, 1.0) * (1.0 - _ease(2.3, 3.0))
	_name.modulate.a = _ease(HIT + 1.5, HIT + 2.3)
	_under.modulate.a = _ease(HIT + 2.2, HIT + 3.0)
	_tap.modulate.a = _ease(HIT + 3.4, END) * (0.7 + 0.3 * sin(t * 3.0))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and t > 1.0:
		accept_event()
		done.emit()
		queue_free()
