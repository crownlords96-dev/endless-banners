extends "res://scripts/mask_reveal.gd"
## The end of season four: the map of the envoy unrolls on the ground, the dagger comes out of
## its end, Jing Ke catches it and throws it. It passes beside Ta'abbata Sharran, who draws his
## own from under his arm. Then both stand with their real names.
## Same stage and rules as the mask scene of season two; here two men share it.

const OPEN := [0.5, 2.1]       # the map unrolls
const RISE := [2.2, 2.85]      # the dagger leaves it, and is in his hand
const THROW := 3.15            # his arm goes
const GONE := 3.62             # the dagger leaves the hand
const PASS_BY := 4.15          # it passes the other man's ear
const DRAW := 4.8             # his own dagger shows
const BACK := [5.5, 6.7]       # the camera goes back to both
const LAST := 9.0
const MAP_L := 1.9             # the map's length on the ground
const AT := Vector3(-1.15, 0.0, 0.0)       # Jing Ke
const AT2 := Vector3(1.15, 0.0, -0.35)     # Ta'abbata

var hero2 := "taabbata"
var title2 := "TA'ABBATA SHARRAN"
var under2 := ""
var _two: Node3D
var _head2: BoneAttachment3D
var _paper: MeshInstance3D
var _roll: MeshInstance3D
var _blade: Node3D
var _spin: Node3D
var _name2: Label
var _sub2: Label
var _mist: Snow
var _step := 0

func _init() -> void:
	sky_pic = "res://assets/art/pass/bg_missions_4.jpg"
	sky_cut = Rect2(0, 0, 2000, 1125)
	glow = Color("#ff9a5a")
	haze = Color("#aebbd6")
	word = Color("#ffb27a")

func _weather() -> void:
	_mist = Snow.new()
	_mist.count = 46
	add_child(_mist)

## The body of a commander, or his land's Bladecaster while his own is not in the game.
static func _body_of(id: String, civ: String) -> String:
	return id if Char3D.BUILTIN.has(id) else "bc_" + civ

func _arms(who: Node3D, right: bool, left: bool) -> void:
	for a in [["attach_weapon", right], ["attach_shield", left]]:
		if who.has_meta(a[0]):
			(who.get_meta(a[0]) as Node3D).visible = a[1]

func _clip(who: Node3D, clip: String, speed := 1.0, blend := 0.2) -> void:
	var ap: AnimationPlayer = who.get_meta("anim")
	ap.speed_scale = 1.0
	ap.play(clip, blend, speed)

func _ready() -> void:
	hero = _body_of(hero, "china")
	super()
	_holder.position = AT
	_holder.rotation.y = 0.45
	_clip(_holder, "idle", 1.0, 0.0)
	_arms(_holder, false, false)
	_two = Char3D.build(_body_of(hero2, "arabia"))
	_vp.add_child(_two)
	_two.position = AT2
	_two.rotation.y = -0.3
	_clip(_two, "idle", 0.9, 0.0)
	_arms(_two, false, false)
	var sk: Skeleton3D = _two.get_meta("skel")
	_head2 = BoneAttachment3D.new()
	sk.add_child(_head2)
	_head2.bone_name = _head.bone_name
	_ground()
	_map()
	# the dagger of the map: a copy of the one he fights with, spinning about its middle
	var own: Node3D = _holder.get_meta("attach_weapon")
	_blade = Node3D.new()
	_spin = Node3D.new()
	_blade.add_child(_spin)
	var lay := Node3D.new()
	lay.rotation.z = -PI * 0.5          # its point to the right, as it lies in the map
	lay.scale = Vector3.ONE * 0.72 / maxf(0.000001, float(own.get_meta("longest", 1.0)))
	_spin.add_child(lay)
	lay.add_child(own.get_child(0).duplicate())
	_vp.add_child(_blade)
	_blade.visible = false
	_name2 = _label("cinzel", 40, Color("#fff3ea"))
	_name2.text = title2
	_sub2 = _label("cinzel", 20, word)
	_sub2.text = under2
	_name.set_meta("px", 40)
	_under.set_meta("px", 20)
	for l in [_name, _under, _name2, _sub2, _tap]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place()

func _dress() -> void:
	pass

func _place() -> void:
	super()
	if _name2 == null:
		return
	var k := size.y / 540.0
	for l in [_name2, _sub2]:
		var px := int(int(l.get_meta("px")) * k)
		l.add_theme_font_size_override("font_size", px)
		l.add_theme_constant_override("outline_size", maxi(4, px / 6))
	for p in [[_name, 0.02, 0.76], [_under, 0.02, 0.86], [_name2, 0.52, 0.76], [_sub2, 0.52, 0.86], [_tap, 0.27, 0.94]]:
		p[0].size = Vector2(size.x * 0.46, 10)
		p[0].position = Vector2(size.x * p[1], size.y * p[2])
	_clue.position = Vector2(size.x * 0.06, size.y * 0.10)

## Dark wet ground that fades away into the picture behind it.
func _ground() -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	m.mesh = pm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, depth_draw_opaque, shadows_disabled;
varying vec3 w;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = noise(w.xz * 5.0) * 0.5 + noise(w.xz * 17.0) * 0.3 + noise(w.xz * 43.0) * 0.2;
	float feet = 1.0;
	for (int i = 0; i < 2; i++) {
		vec2 c = i == 0 ? vec2(-1.15, 0.0) : vec2(1.15, -0.35);
		feet *= mix(0.42, 1.0, smoothstep(0.12, 0.62, length(w.xz - c)));
	}
	ALBEDO = mix(vec3(0.055, 0.06, 0.085), vec3(0.20, 0.17, 0.16), n) * feet;
	ALPHA = smoothstep(5.2, 2.0, length(w.xz));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	m.material_override = mat
	_vp.add_child(m)

## The map of the pass page, drawn once and laid on the ground before him.
func _map() -> void:
	var v := SubViewport.new()
	v.size = Vector2i(1024, 300)
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	MapRoll.put(v, Rect2(0, 0, 1024, 300), 1.0, false)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pic : source_color, filter_linear_mipmap;
uniform float open = 0.0;
void fragment() {
	if (UV.x > open) { discard; }
	vec4 c = texture(pic, vec2(0.055 + UV.x * 0.86, 0.11 + UV.y * 0.78));
	ALBEDO = c.rgb * (1.0 - 0.5 * smoothstep(open - 0.10, open, UV.x));
	ROUGHNESS = 0.9;
	EMISSION = c.rgb * 0.16;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pic", v.get_texture())
	_paper = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MAP_L, 0.5)
	_paper.mesh = pm
	_paper.material_override = mat
	_paper.position = Vector3(AT.x + 0.35, 0.012, 0.95)
	_vp.add_child(_paper)
	_roll = MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.07
	cy.bottom_radius = 0.07
	cy.height = 0.5
	_roll.mesh = cy
	var pa := StandardMaterial3D.new()
	pa.albedo_color = Color("#d9bd84")
	_roll.material_override = pa
	_roll.rotation.x = PI * 0.5
	_vp.add_child(_roll)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#5a2c1a")
	for s in [-1.0, 1.0]:      # the rod's ends
		var k := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.032
		c.bottom_radius = 0.032
		c.height = 0.10
		k.mesh = c
		k.material_override = wood
		k.position.y = 0.3 * s
		_roll.add_child(k)

func _once(n: int, at: float) -> bool:
	if _step == n and t >= at:
		_step += 1
		return true
	return false

func _process(dt: float) -> void:
	t += dt
	var far := _ease(OPEN[0], OPEN[1])
	(_paper.material_override as ShaderMaterial).set_shader_parameter("open", far)
	var fat := lerpf(1.0, 0.45, far)
	_roll.position = Vector3(_paper.position.x - MAP_L * 0.5 + MAP_L * far + 0.04 * fat, 0.07 * fat, _paper.position.z)
	_roll.scale = Vector3(fat, 1, fat)
	_roll.rotation.z = -far * 16.0
	var face := _head.global_position + Vector3(0, 0.10, 0)
	var face2 := _head2.global_position + Vector3(0, 0.10, 0)
	var hand: Vector3 = (_holder.get_meta("attach_weapon") as Node3D).global_position
	var lies := _paper.position + Vector3(MAP_L * 0.5 - 0.42, 0.05, 0.0)
	if _once(0, OPEN[0]):
		Sfx.play("plate_click")
	if _once(1, 1.75):
		_blade.visible = true
	if _once(2, RISE[0]):
		Sfx.play("wind")
	if _once(3, RISE[1]):
		_blade.visible = false
		_arms(_holder, true, false)
		Sfx.play("ice")
	if _once(4, THROW):
		_clip(_holder, "strike", 1.0, 0.12)
	if _once(5, GONE):
		_arms(_holder, false, false)
		_blade.visible = true
		_blade.set_meta("from", hand)
		Sfx.play("coin_toss")
	if _once(6, PASS_BY):
		Sfx.play("wind")
		_clip(_two, "strike", 0.3, 0.6)      # his arm goes back for the blade
	if _once(7, DRAW):
		_clip(_two, "idle2", 0.08, 0.35)
		_arms(_two, true, false)
		Sfx.play("ice")
		_fire.global_position = (_two.get_meta("attach_weapon") as Node3D).global_position + Vector3(0, 0, 0.35)
	if _once(8, BACK[0]):
		_blade.visible = false
		_paper.visible = false      # the names stand there
		_roll.visible = false
		_clip(_holder, "idle2", 0.05, 0.4)
		_arms(_holder, true, true)
	if _once(9, BACK[0] + 0.3):
		_arms(_two, true, true)
		Sfx.play("gong")
	# the dagger: in the map, up into the hand, then across
	if t < RISE[1]:
		var k := _ease(RISE[0], RISE[1])
		_blade.position = lies.lerp(hand, k) + Vector3(0, sin(k * PI) * 0.55, sin(k * PI) * 0.25)
		_spin.rotation = Vector3(0, 0, k * TAU * 1.0 + k * PI * 0.5)
	elif t >= GONE and t < BACK[0]:
		var k := (t - GONE) / (PASS_BY - GONE)
		var ear := face2 + Vector3(-0.02, 0.02, 0.30)
		var from: Vector3 = _blade.get_meta("from")
		_blade.position = from + (ear - from) * k
		_blade.rotation.y = -atan2(ear.z - from.z, ear.x - from.x)
		_spin.rotation = Vector3(t * 9.0, 0, 0)
	# the camera: over the map, up to his face, along with the dagger to the other, back to both
	var up := _ease(RISE[0] - 0.1, RISE[1] + 0.2)
	var over := _ease(GONE - 0.05, PASS_BY + 0.25)
	var back := _ease(BACK[0], BACK[1])
	var eye := [Vector3(_roll.position.x - 0.35, 1.45, 3.0), face + Vector3(0.55, -0.02, 2.0), face2 + Vector3(-0.5, 0.02, 1.75), Vector3(0, 1.2, 4.7)]
	var look := [Vector3(_roll.position.x - 0.25, 0.25, 0.75), face + Vector3(0.22, -0.2, 0), face2 + Vector3(-0.12, -0.18, 0), Vector3(0, 0.92, 0)]
	var e: Vector3 = (eye[0] as Vector3).lerp(eye[1], up).lerp(eye[2], over).lerp(eye[3], back)
	var l: Vector3 = (look[0] as Vector3).lerp(look[1], up).lerp(look[2], over).lerp(look[3], back)
	e.z += sin(over * PI) * 1.1                       # wide enough for the flight
	if t > RISE[0] and t < RISE[1] + 0.4:              # the eye goes with the dagger
		l = l.lerp(_blade.position, 0.75 * sin(clampf((t - RISE[0]) / (RISE[1] + 0.4 - RISE[0]), 0.0, 1.0) * PI))
	_cam.position = e
	_cam.look_at(l)
	(_sky.material as ShaderMaterial).set_shader_parameter("zoom", 1.15 + 0.08 * sin(t * 0.3))
	var spark := exp(-(t - DRAW) * 5.0) if t >= DRAW else 0.0
	var gong := exp(-(t - BACK[0] - 0.3) * 4.0) if t >= BACK[0] + 0.3 else 0.0
	_flash.color = Color(1.0, 0.94, 0.84, 0.30 * spark + 0.35 * gong)
	_fire.light_energy = 2.4 * spark
	_mist.gust = clampf(1.0 - absf(t - 2.5) * 0.7, 0.0, 1.0)
	_clue.modulate.a = _ease(0.2, 0.8) * (1.0 - _ease(1.9, 2.4))
	_name.modulate.a = _ease(BACK[1] - 0.3, BACK[1] + 0.3)
	_under.modulate.a = _ease(BACK[1] + 0.1, BACK[1] + 0.7)
	_name2.modulate.a = _ease(BACK[1] + 0.2, BACK[1] + 0.8)
	_sub2.modulate.a = _ease(BACK[1] + 0.6, BACK[1] + 1.2)
	_tap.modulate.a = _ease(BACK[1] + 1.4, LAST) * (0.7 + 0.3 * sin(t * 3.0))
