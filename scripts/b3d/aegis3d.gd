class_name Aegis3D
extends Node3D
## Gorgo's ultimate, "Shield of Sparta": a shield taller than she is comes down before her
## and goes where she goes. While it stands (Fighter3D.aegis seconds) nothing gets through
## from the front; it swings aside while she strikes, and her back is open. At the end she
## hurls it at the opponent. Both phones run the same clock, so nothing is sent for it.

const HOLD := 8.0          # seconds it stands before her
const AHEAD := 1.25        # metres before her
const HIGH := 1.42         # its middle above the sand
const THROW := 7.5         # metres it is hurled
const THROW_T := 0.42
const WIDE := 1.75         # how far to the side the hurled shield still catches him

const SHADER := "shader_type spatial;
render_mode cull_back, depth_prepass_alpha;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap;
uniform float metal = 0.35;
uniform float rough = 0.42;
uniform sampler2D front : source_color, filter_linear_mipmap;   // the face, for the back
uniform float see = 0.0;      // the one behind it looks through: the face's sun and ring stay as gold and red light
uniform float flash = 0.0;    // a blow rings on it
uniform float gone = 0.0;
uniform vec3 glow : source_color = vec3(1.0, 0.75, 0.35);
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	vec4 c = texture(pic, UV);
	vec4 g = texture(front, UV);
	float sun = smoothstep(0.26, 0.42, (g.g - g.b) / (g.r + 0.02)) * (1.0 - smoothstep(0.66, 0.70, r));
	float red = smoothstep(0.35, 0.6, (g.r - g.g) / (g.r + 0.02)) * smoothstep(0.60, 0.66, r);
	c.rgb = mix(c.rgb, g.rgb, see);
	ALBEDO = c.rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	float rim = smoothstep(0.80, 0.90, r);
	float wave = exp(-pow((r - flash * 1.1) * 7.0, 2.0)) * flash * (1.0 - flash) * 4.0;
	EMISSION = c.rgb * mix(0.34, 0.4, see) + glow * (wave * 0.9 + (rim * 0.25 + sun * 0.3) * see);
	float clear = max(max(0.10, rim * 0.9), max(sun * 0.42, red * 0.5));
	ALPHA = mix(1.0, clear, see) * (1.0 - gone) + wave * 0.3 * (1.0 - gone);
}"

var war: Node                 # the battle
var f: Fighter3D
var world: Node3D
var body: Node3D
var mats: Array[ShaderMaterial] = []
var behind: Array[ShaderMaterial] = []   # those of its back
var see := 0.0
var own := false
var face: Texture2D = null
var t := 0.0
var land := 0.75
var phase := "fall"           # fall / hold / throw / gone
var flash_t := 1.0
var aside := 0.0
var from_at := Vector3.ZERO
var dir := Vector3.ZERO
var hit_done := false
var flown := 0.0
var puff := 0.4               # metres until it throws up sand again

static func raise(battle: Node, into: Node3D, who: Fighter3D, u: Dictionary, mine: bool) -> Aegis3D:
	var s := Aegis3D.new()
	s.war = battle
	s.world = into
	s.f = who
	s.own = mine
	s.land = float(u["hit"])
	into.add_child(s)
	s.body = (load(String(u["model"])) as PackedScene).instantiate()
	s.body.scale = Vector3.ONE * float(u["span"]) * 0.5
	s.add_child(s.body)
	var sh := Shader.new()
	sh.code = SHADER
	for n in s.body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("pic", was.albedo_texture)
			if was.normal_texture != null:
				m.set_shader_parameter("bumps", was.normal_texture)
			else:
				m.set_shader_parameter("metal", 0.1)
				m.set_shader_parameter("rough", 0.75)
			mi.set_surface_override_material(i, m)
			s.mats.append(m)
			if was.normal_texture == null:
				s.behind.append(m)
			elif s.face == null:
				s.face = was.albedo_texture
	for m in s.behind:
		m.set_shader_parameter("front", s.face)
	s.dir = who.forward()
	s._place(0.0, 9.0)
	return s

func _all(k: String, v: float) -> void:
	for m in mats:
		m.set_shader_parameter(k, v)

func _see(v: float) -> void:
	see = v
	for m in behind:
		m.set_shader_parameter("see", v)

## Before her, facing the way she faces; "up" lifts it (the fall).
func _place(side: float, up: float) -> void:
	var left := Vector3(dir.z, 0, -dir.x)
	global_position = f.holder.global_position + dir * (AHEAD - 0.35 * side) + left * 1.55 * side + Vector3(0, HIGH + up + 0.25 * side, 0)
	rotation = Vector3(-0.06, atan2(dir.x, dir.z) + 0.5 * side, 0.0)

func _process(dt: float) -> void:
	t += dt
	flash_t = minf(1.0, flash_t + dt * 2.6)
	_all("flash", flash_t if flash_t < 1.0 else 0.0)
	if phase in ["fall", "hold"] and (not f.alive() or String(war.over) != ""):
		_end()
	match phase:
		"fall":
			var k := clampf((t - land + 0.4) / 0.4, 0.0, 1.0)
			visible = k > 0.0
			dir = f.forward()
			_place(0.0, 8.0 * (1.0 - k * k))
			if t >= land:
				_down()
		"hold":
			f.aegis = maxf(0.0, f.aegis - dt)
			var want := f.forward()
			dir = dir.slerp(want, minf(1.0, dt * 14.0)).normalized() if dir.dot(want) > -0.95 else want
			aside = move_toward(aside, 1.0 if f.state == "attack" else 0.0, dt * (7.0 if f.state == "attack" else 4.5))
			_place(smoothstep(0.0, 1.0, aside), 0.0)
			if own:
				_see(minf(1.0, see + dt * 3.0))
			# its last two seconds: it rings by itself, faster and faster
			if f.aegis < 2.0 and flash_t >= 1.0 and fmod(f.aegis, 0.5) < dt:
				flash_t = 0.0
			if f.aegis <= 0.0:
				_hurl()
		"throw":
			flown += dt / THROW_T
			var k := minf(1.0, flown)
			var far := THROW * (1.0 - (1.0 - k) * (1.0 - k))
			global_position = from_at + dir * far + Vector3(0, -0.12 * k, 0)
			rotation.x = -0.06 + 0.22 * sin(k * PI)
			if far > puff:
				puff += 1.3
				Bits3D.dirt(world, Vector3(global_position.x, 0.0, global_position.z), 8, 1.1)
			if not hit_done:
				hit_done = war._aegis_hits(f, from_at, dir, far)
				if hit_done:
					flash_t = 0.0
			if k >= 1.0:
				_end()
		"gone":
			flown += dt / 0.5
			_all("gone", minf(1.0, flown))
			position.y -= dt * 0.9
			rotation.x += dt * 0.9
			if flown >= 1.0:
				queue_free()

## It strikes the sand.
func _down() -> void:
	phase = "hold"
	f.aegis = HOLD
	flash_t = 0.0
	var foot := Vector3(global_position.x, 0.0, global_position.z)
	Bits3D.dirt(world, foot, 22, 1.5)
	Sfx.play("quake")
	Sfx.play("ult_shield")
	war.shake = maxf(war.shake, 0.35)

func _hurl() -> void:
	phase = "throw"
	from_at = f.holder.global_position + dir * AHEAD + Vector3(0, HIGH, 0)
	dir = f.forward()
	_see(see * 0.5)
	flown = 0.0
	Sfx.play("wind")
	if f.can_act():
		f.attack("heavy")

func _end() -> void:
	phase = "gone"
	f.aegis = 0.0
	flown = 0.0

## A blow, an arrow or a skill meets it: it rings.
func ring(at: Vector3) -> void:
	flash_t = 0.0
	var p := global_position + dir * 0.3
	p.y = clampf(at.y, 0.5, 2.4)
	Bits3D.flash(world, p, Color(1.0, 0.8, 0.4), 3.0, 0.3)
	Bits3D.metal(world, p, dir, Color(1.0, 0.72, 0.35), 1.5, f.holder.get_meta("fx_pal", []))
	Bits3D.sparks(world, p, dir, Color(1.0, 0.8, 0.4), 16, 6.0)

## An ultimate breaks on it, and it breaks with it.
func shatter() -> void:
	if phase != "hold":
		return
	ring(global_position)
	Bits3D.dirt(world, Vector3(global_position.x, 0, global_position.z), 18, 1.4)
	_end()
