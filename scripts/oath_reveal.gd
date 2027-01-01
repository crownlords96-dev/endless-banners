extends "res://scripts/mask_reveal.gd"
## The end of season three: Harald keeps his oath. Three cuts and the hair of nine weeks falls,
## the gold goes over his armour, the crown comes down, and his real name stands beside him.
## Same stage, camera and rules as the mask scene of season two.

const CUTS := [2.3, 2.6, 2.9]
const GOLD := 3.9
const CROWN := [4.5, 5.6]      # it starts to fall, it sits
const LAST := 9.0

var _snow: Snow
var _blade: Polygon2D
var _fall := []                # {n, v, w}: locks in the air
var _crown: MeshInstance3D
var _cut := 0
var _king := false
var _sat := false

func _init() -> void:
	sky_pic = "res://assets/art/pass/bg_pass_3_r.jpg"
	sky_cut = Rect2(0, 0, 960, 540)
	glow = Color("#4fe0c0")
	haze = Color("#a9c4d8")
	word = Color("#7fdcff")

func _weather() -> void:
	_snow = Snow.new()
	_snow.count = 90
	add_child(_snow)

func _dress() -> void:
	Crown3D.dress(_holder, hero, 2)
	for n in _holder.find_children("*", "", true, false):     # nothing before his face
		if String(n.name).to_lower().contains("shield"):
			n.visible = false

func _ready() -> void:
	super()
	(_holder.get_meta("anim") as AnimationPlayer).play("idle")
	_blade = Polygon2D.new()
	_blade.visible = false
	add_child(_blade)

## One cut: a white edge crosses behind his neck, and locks fall.
func _slash(n: int) -> void:
	Sfx.play("ice")
	var up: float = size.y * [0.50, 0.56, 0.46][n]
	var way := -1.0 if n == 1 else 1.0
	var mid := Vector2(size.x * 0.60, up)
	var d := Vector2(size.x * 0.20 * way, -size.y * 0.06)
	var w := Vector2(0, size.y * 0.007)
	_blade.polygon = PackedVector2Array([mid - d, mid + w, mid + d, mid - w])
	_blade.visible = true
	_blade.color = Color(0.93, 0.98, 1.0, 1.0)
	create_tween().tween_property(_blade, "color:a", 0.0, 0.22)
	var at := _head.global_position
	for i in 12:
		var m := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.026, randf_range(0.14, 0.3), 0.014)
		m.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(["#ebcf93", "#dab975", "#c19c5a"][i % 3])
		m.material_override = mat
		_vp.add_child(m)
		var a := randf_range(-2.4, 2.4)
		m.global_position = at + Vector3(sin(a) * 0.19, randf_range(-0.22, 0.02), cos(a) * 0.12)
		m.rotation = Vector3(PI + randf_range(-0.3, 0.3), a, randf_range(-0.3, 0.3))
		_fall.append({"n": m, "v": Vector3(sin(a) * 0.35 + way * 0.25, randf_range(0.1, 0.5), cos(a) * 0.3), "w": Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))})

func _process(dt: float) -> void:
	t += dt
	_holder.scale.y = _tall * (1.0 + 0.0035 * sin(t * 1.9))
	var face := _head.global_position + Vector3(0, 0.12, 0)
	_fire.global_position = face + Vector3(0, 0.1, 0.6)
	while _cut < CUTS.size() and t >= CUTS[_cut]:
		_slash(_cut)
		_cut += 1
		if _cut == CUTS.size():
			Crown3D.dress(_holder, hero, 0)       # short again, as nine weeks ago
			_snow.gust = 1.0
	for f in _fall:
		f["v"].y -= 3.2 * dt
		f["n"].position += f["v"] * dt
		f["n"].rotation += f["w"] * dt
	if t >= GOLD and not _king:
		_king = true
		Crown3D.dress(_holder, hero, 3)
		var sk: Skeleton3D = _holder.get_meta("skel")
		for c in sk.get_children():
			if c.has_meta("oath"):                 # the crown waits above him first
				_crown = MeshInstance3D.new()
				_crown.mesh = c.mesh
				c.visible = false
				_crown.set_meta("worn", c)
				_head.add_child(_crown)
				_crown.transform = sk.get_bone_global_rest(sk.find_bone(_head.bone_name)).affine_inverse()
				_crown.visible = false
				_crown.set_meta("at", _crown.global_position)
		Sfx.play("ult_rise")
	if _king and not _sat:
		var k := clampf((t - CROWN[0]) / (CROWN[1] - CROWN[0]), 0.0, 1.0)
		_crown.visible = t >= CROWN[0] - 0.2
		_crown.global_position = (_crown.get_meta("at") as Vector3) + Vector3(0, 0.62 * (1.0 - k) * (1.0 - k), 0)
		if k >= 1.0:
			_sat = true
			_crown.visible = false
			(_crown.get_meta("worn") as MeshInstance3D).visible = true
			Sfx.play("gong")
	var near := _ease(0.2, 2.2)
	var back := _ease(GOLD, CROWN[1])
	var dist := lerpf(lerpf(3.4, 1.45, near), 2.55, back)
	var side := lerpf(lerpf(0.34, 0.16, near), 0.34, back) * dist / 2.4
	var look := face + Vector3(-side, lerpf(lerpf(-0.22, -0.05, near), -0.14, back), 0)
	var shake := 0.012 * exp(-(t - CROWN[1]) * 5.0) if _sat else 0.0
	_cam.position = look + Vector3(0, 0.03, dist) + Vector3(sin(t * 47.0), cos(t * 53.0), 0) * shake
	_cam.look_at(look)
	(_sky.material as ShaderMaterial).set_shader_parameter("zoom", lerpf(lerpf(1.04, 1.2, near), 1.1, back))
	var gold := 0.85 * exp(-(t - GOLD) * 4.0) if t >= GOLD else 0.0
	var crown := 0.45 * exp(-(t - CROWN[1]) * 4.0) if _sat else 0.0
	_flash.color = Color(1.0, 0.93, 0.74, maxf(gold, crown))
	_fire.light_energy = maxf(0.0, 2.2 * maxf(gold, crown))
	_snow.gust = maxf(0.0, _snow.gust - dt * 0.6)
	_clue.modulate.a = _ease(0.3, 1.0) * (1.0 - _ease(1.7, 2.3))
	_name.modulate.a = _ease(CROWN[1] + 0.4, CROWN[1] + 1.2)
	_under.modulate.a = _ease(CROWN[1] + 1.1, CROWN[1] + 1.9)
	_tap.modulate.a = _ease(CROWN[1] + 2.4, LAST) * (0.7 + 0.3 * sin(t * 3.0))
