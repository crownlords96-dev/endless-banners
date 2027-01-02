class_name Dial3D
extends Ult3D
## Sejong's ultimate, "The King's Hour": his sundial opens over the sand. Its shadow goes once
## round in HOLD seconds, and whoever is his enemy moves at half speed on it (Fighter3D.slow).
## With the hour the day goes: night falls over the arena, and the stars turn with the lines of
## his own star chart between them. When the hour is full a sun rises over the opponent and
## comes down on him, if he is still on the dial, and it is day again.

const WIDE := 6.4            # metres from its middle to its rim
const HOLD := 6.0
const SLOW := 0.5
const HIT := 2.7
const WARN := 1.7
const LOCK := 0.6            # seconds before it is down its place is settled
const DROP := 0.26           # its fall
const HIGH := 6.4
const SUN := Color(1.0, 0.86, 0.45)

const FACE := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float open = 0.0;
uniform float hour = 0.0;
uniform float gone = 0.0;
uniform float night = 0.0;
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
	EMISSION = gold * (hand * 2.2 + edge * 2.5 + cell * 0.22) + c * past * 0.12 + gold * gone * 1.2
		+ gold * night * (cell * 0.5 + 0.16 * past * smoothstep(0.25, 0.6, c.r) + smoothstep(0.03, 0.0, abs(r - 0.965)) * 0.9);
	ALPHA = step(r, open) * smoothstep(1.0, 0.985, r) * (1.0 - gone);
}"
# the sun itself: boiling gold, white where the camera looks straight at it
const ORB := "shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform float k = 1.0;
varying vec3 o;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { o = VERTEX; }
void fragment() {
	float b = n(o * 3.2 + vec3(0.0, -TIME * 0.9, TIME * 0.4)) * 0.65 + n(o * 7.0 - TIME * 1.1) * 0.35;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = mix(vec3(1.0, 0.42, 0.06), vec3(1.0, 0.82, 0.32), smoothstep(0.3, 0.62, b));
	ALBEDO = mix(c, vec3(1.0, 0.97, 0.82), face * face * 0.75) * k;
}"
# its light round it, thinning outward
const GLORY := "shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.6, 0.16) * pow(face, 3.0) * 0.85;
}"
static var _face: Shader = null

var disc: MeshInstance3D
var m: ShaderMaterial
var pt := Vector3.ZERO
var hours := 0
var fixed := false
var slowed := false
var night := 0.0
var orb: Node3D
var rays: Node3D
var lamp: OmniLight3D
var struck := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Dial3D:
	var s := Dial3D.new()
	s.tint = Color(1.0, 0.36, 0.1)     # its ring has to stand out on a golden dial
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
	Sfx.play("night_fall")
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
	_dark(dt)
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
				Sfx.play("star_tick")
				if slowed:
					Bits3D.rise(world, at_foe(), SUN, 7, 0.8)
			var left := HOLD - clock
			if left < WARN:
				if orb == null:
					_dawn()
				if not fixed:
					pt = at_foe() if clock - dt < HOLD - WARN else pt.lerp(at_foe(), minf(1.0, dt * 8.0))
					if left < LOCK:
						var to := settle(pt, LOCK - left)
						if to != Vector3.INF:
							pt = to
							fixed = true
				if on_it(pt):
					mark(pt, HIT, 1.0 - left / WARN)
				else:
					unmark()
				var up := smoothstep(0.0, 0.75, 1.0 - left / WARN) if on_it(pt) else 0.0
				var down := pow(clampf(1.0 - left / DROP, 0.0, 1.0), 2.0)
				orb.visible = up > 0.01
				if own and up > 0.0:
					war.look_up = true
				orb.scale = Vector3.ONE * maxf(0.01, up * (1.0 + 0.04 * sin(clock * 21.0)))
				orb.global_position = pt + Vector3(0, lerpf(lerpf(HIGH - 1.6, HIGH, up), 0.8, down), 0)
				if not own:
					# he whom it is for sees it too: it rises before him and falls slanting on him
					var way := (at_me() - pt).limit_length(1.0) * 5.0
					orb.global_position += way * (1.0 - down) + Vector3(0, -1.9 * (1.0 - down), 0)
				var eye := get_viewport().get_camera_3d()
				if eye != null and orb.visible:
					rays.global_basis = eye.global_basis * Basis(Vector3.BACK, clock * 0.7) * Basis.from_scale(orb.scale * (1.0 + 0.05 * sin(clock * 9.0)))
				lamp.light_energy = 3.0 * up
			if clock >= HOLD:
				unmark()
				if orb != null:
					orb.queue_free()
				if on_it(pt):
					struck = true
					_sun()
				go("leave")
		"leave":
			_hold_back(false)
			var k := clampf(clock / 0.7, 0.0, 1.0)
			m.set_shader_parameter("gone", k)
			if k >= 1.0:
				queue_free()

## Night comes over the first half of the hour, the stars turn, and the strike makes it day.
func _dark(dt: float) -> void:
	var to := 0.0
	if phase == "stand":
		to = smoothstep(0.02, 0.36, clock / HOLD)
	night = move_toward(night, to, dt * (6.0 if struck else 1.4))
	m.set_shader_parameter("night", night)
	var sky := Sky3D.of(world)
	sky.ask("night", night)
	sky.turn((clock / HOLD if phase == "stand" else 1.0) * 0.9)
	if struck and phase == "leave":
		sky.ask("noon", 1.0 - clock / 0.7)

## The sun is born over him.
func _dawn() -> void:
	Sfx.play("sun_rise")
	orb = Node3D.new()
	add_child(orb)
	var ball := SphereMesh.new()
	ball.radius = 1.25
	ball.height = 2.5
	for one: Array in [[ORB, "orb", 1.0], [GLORY, "glory", 1.75]]:
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = Sky3D._mat(one[1], one[0])
		mi.scale = Vector3.ONE * float(one[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.add_child(mi)
	rays = Node3D.new()
	orb.add_child(rays)
	# a ring of flat rays, long and short in turn, always facing the camera
	var cone := PrismMesh.new()
	cone.size = Vector3(0.62, 1.0, 0.1)
	var gold := Bits3D._glow(Color(1.0, 0.74, 0.24, 1.0), false)
	for i in 16:
		var d := Vector3(sin(TAU * i / 16.0), cos(TAU * i / 16.0), 0)
		var long := 0.95 if i % 2 == 0 else 0.5
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = gold
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rays.add_child(mi)
		mi.position = d * (1.4 + long * 0.5)
		mi.rotation.z = -TAU * i / 16.0
		mi.scale = Vector3(1.0 if i % 2 == 0 else 0.7, long, 1.0)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.35)
	lamp.omni_range = 13.0
	lamp.light_energy = 0.0
	orb.add_child(lamp)

## A pillar of sunlight on him.
func _sun() -> void:
	_hold_back(false)
	Sfx.play("sun_strike")
	Sfx.play("ult_boom")
	war.shake = maxf(war.shake, 1.0)
	var parts: Array[StandardMaterial3D] = []
	for i in 2:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 1.2 if i == 0 else 2.3
		if not own:      # it stands before his own eyes: he must still see the fight
			cm.bottom_radius *= 0.45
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
	Bits3D.flash(world, pt + Vector3(0, 1.4, 0), SUN, 14.0, 0.7)
	Bits3D.ring(world, pt, SUN, 9.0, 0.7)
	Bits3D.shell(world, pt + Vector3(0, 0.4, 0), SUN, 3.8, 0.45)
	Bits3D.sparks(world, pt + Vector3(0, 0.4, 0), Vector3.UP, SUN, 40, 10.0)
	Bits3D.dirt(world, pt, 34, 2.6)
	Bits3D.rocks(world, pt, 2.8, 12)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	if slowed and f != null and f.foe != null:
		f.foe.pace(1.0)
