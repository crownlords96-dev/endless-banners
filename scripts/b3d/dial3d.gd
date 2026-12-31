class_name Dial3D
extends Ult3D
## Sejong's ultimate, "The King's Hour": his sundial opens over the sand. Its shadow goes once
## round in HOLD seconds, and whoever is his enemy moves at half speed on it (Fighter3D.slow).
## When the hour is full the sun comes down on him, if he is still on the dial.

const WIDE := 6.4            # metres from its middle to its rim
const HOLD := 6.0
const SLOW := 0.5
const HIT := 1.7
const WARN := 0.9
const SUN := Color(1.0, 0.86, 0.45)

const FACE := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float open = 0.0;
uniform float hour = 0.0;
uniform float gone = 0.0;
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	vec2 uv = q * 0.5 + 0.5;
	float r = length(q);
	float a = atan(q.x, -q.y) / TAU;      // 0 straight ahead of the king, round to the right
	a = a < 0.0 ? a + 1.0 : a;
	vec3 c = texture(pic, uv).rgb;
	float past = step(a, hour);
	float hand = smoothstep(0.012 / max(r, 0.12), 0.0, abs(a - hour)) * step(0.16, r) * step(r, 0.93);
	float cell = step(floor(a * 12.0) + 0.5, hour * 12.0) * step(0.46, r) * step(r, 0.84);
	ALBEDO = c * mix(0.62, 1.0, past);
	ROUGHNESS = 0.42;
	METALLIC = 0.25;
	NORMAL_MAP = texture(bumps, uv).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	float edge = smoothstep(0.05, 0.0, abs(r - open)) * step(open, 0.999);
	vec3 gold = vec3(1.0, 0.72, 0.25);
	EMISSION = gold * (hand * 2.2 + edge * 2.5 + cell * 0.22) + c * past * 0.12 + gold * gone * 1.2;
	ALPHA = step(r, open) * smoothstep(1.0, 0.985, r) * (1.0 - gone);
}"
static var _face: Shader = null

var disc: MeshInstance3D
var m: ShaderMaterial
var pt := Vector3.ZERO
var hours := 0
var fixed := false
var slowed := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Dial3D:
	var s := Dial3D.new()
	s.tint = SUN
	s.begin(battle, into, who, def, mine, far)
	s.global_position = s.at_me()
	s.rotation.y = who.holder.rotation.y + PI
	if _face == null:
		_face = Shader.new()
		_face.code = FACE
	s.m = ShaderMaterial.new()
	s.m.shader = _face
	s.m.set_shader_parameter("pic", load(String(def["model"])))
	s.m.set_shader_parameter("bumps", load(String(def["model"]).replace(".jpg", "_normal.jpg")))
	s.disc = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	s.disc.mesh = pm
	s.disc.material_override = s.m
	s.disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.disc.scale = Vector3(WIDE, 1, WIDE)
	s.disc.position.y = 0.035
	s.add_child(s.disc)
	Sfx.play("ult_rise")
	Bits3D.ring(into, s.at_me(), SUN, WIDE, 0.9)
	return s

func on_it(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < WIDE

func _hold_back(yes: bool) -> void:
	if yes != slowed:
		slowed = yes
		f.foe.pace(SLOW if yes else 1.0)

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "stand"]:
		unmark()
		go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			m.set_shader_parameter("open", 1.0 - pow(1.0 - k, 2.0))
			if k >= 1.0:
				go("stand")
		"stand":
			_hold_back(on_it(at_foe()) and f.foe.alive())
			var k := clampf(clock / HOLD, 0.0, 1.0)
			m.set_shader_parameter("open", 1.0)
			m.set_shader_parameter("hour", k)
			if int(k * 12.0) > hours:
				hours = int(k * 12.0)
				Sfx.play("coin_clink")
				if slowed:
					Bits3D.rise(world, at_foe(), SUN, 7, 0.8)
			var left := HOLD - clock
			if left < WARN:
				if not fixed:
					pt = at_foe()
					if left < WARN * 0.45:
						var to := settle(pt, WARN * 0.45 - left)
						if to != Vector3.INF:
							pt = to
							fixed = true
				if on_it(pt):
					mark(pt, HIT, 1.0 - left / WARN)
				else:
					unmark()
			if clock >= HOLD:
				unmark()
				if on_it(pt):
					_sun()
				go("leave")
		"leave":
			_hold_back(false)
			var k := clampf(clock / 0.7, 0.0, 1.0)
			m.set_shader_parameter("gone", k)
			if k >= 1.0:
				queue_free()

## A pillar of sunlight on him.
func _sun() -> void:
	_hold_back(false)
	Sfx.play("gong")
	Sfx.play("ult_boom")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.55)
	var parts: Array[StandardMaterial3D] = []
	for i in 2:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 0.75 if i == 0 else 1.5
		cm.top_radius = cm.bottom_radius * 0.75
		cm.height = 18.0
		cm.cap_top = false
		mi.mesh = cm
		var sm := Bits3D._glow(Color(1.0, 0.97, 0.85, 1.0) if i == 0 else Color(1.0, 0.75, 0.25, 0.55), i == 1)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		mi.global_position = pt + Vector3(0, 9, 0)
		mi.scale = Vector3(0.2, 1, 0.2)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.08)
		tw.tween_interval(0.16)
		tw.tween_property(mi, "scale", Vector3(0.02, 1, 0.02), 0.3)
		tw.tween_callback(mi.queue_free)
		parts.append(sm)
	Bits3D.flash(world, pt + Vector3(0, 1.4, 0), SUN, 9.0, 0.6)
	Bits3D.ring(world, pt, SUN, 4.6, 0.55)
	Bits3D.shell(world, pt + Vector3(0, 0.4, 0), SUN, 2.6, 0.4)
	Bits3D.sparks(world, pt + Vector3(0, 0.4, 0), Vector3.UP, SUN, 26, 8.0)
	Bits3D.dirt(world, pt, 16, 1.6)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	if slowed and f != null and f.foe != null:
		f.foe.pace(1.0)
