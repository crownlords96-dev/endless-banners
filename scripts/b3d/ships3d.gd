class_name Ships3D
extends Ult3D
## Tariq's ultimate, "No Way Back": his own burning ships close round both fighters. The fire
## between them keeps everybody inside and burns the opponent who touches it; inside, Tariq's
## blows are harder (Fighter3D.fury). At the end the fire runs from the ships to the middle:
## the opponent has to jump over it.

const N := 6
const FAR := 8.6             # the ring of fire at first...
const NEAR := 4.4            # ...and at last, metres from the middle
const OUT := 1.45            # the ships lie this much further out
const HOLD := 8.0
const SIZE := 2.25
const DEEP := 4.4
const BEAT := 0.5
const RUN := 0.75            # the last wave
const FIRE := Color(1.0, 0.45, 0.12)

const RING := "shader_type spatial;
render_mode blend_mix, unshaded, shadows_disabled, depth_draw_never, cull_disabled;
uniform float rad = 8.0;
uniform float k = 0.0;
varying vec3 q;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { q = VERTEX; }
void fragment() {
	float a = (UV.x) * rad * 6.2831;
	float y = 1.0 - UV.y;
	float t = TIME;
	// whole tongues, flat colours: the game's own cartoon fire
	float w = n(vec2(a * 1.5, t * 1.6)) * 0.55 + n(vec2(a * 3.4 + 7.0, y * 1.5 - t * 3.2)) * 0.45;
	float top = 0.25 + 0.75 * w;
	float v = top * k - y;
	vec3 c = mix(vec3(0.95, 0.2, 0.03), vec3(1.0, 0.52, 0.06), step(0.12, v));
	c = mix(c, vec3(1.0, 0.86, 0.35), step(0.3, v));
	ALBEDO = c;
	ALPHA = step(0.0, v) * mix(0.5, 0.92, step(0.12, v));
}"
static var _ring_sh: Shader = null

var ships: Array = []        # {"n", "a", "m", "fires", "see"}
var wall: MeshInstance3D
var wall_m: ShaderMaterial
var rad := FAR
var beat := 0.0
var hit := false
var aflame := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Ships3D:
	var s := Ships3D.new()
	s.tint = FIRE
	s.begin(battle, into, who, def, mine, far)
	# the middle lies between the two, all of the ring inside the arena
	var mid := s.at_me().lerp(s.at_foe(), 0.5)
	if s.at_me().distance_to(s.at_foe()) > FAR * 1.5:
		mid = s.at_me().move_toward(s.at_foe(), FAR * 0.7)
	var flat := Vector2(mid.x, mid.z).limit_length(battle.ARENA_R - FAR - 3.4)
	s.global_position = Vector3(flat.x, 0, flat.y)
	var scene := load(String(def["model"])) as PackedScene
	var first := who.holder.rotation.y + PI / N
	for i in N:
		var n := Node3D.new()
		s.add_child(n)
		var body: Node3D = scene.instantiate()
		body.scale = Vector3.ONE * SIZE
		n.add_child(body)
		var mi := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var m := mi.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		mi.set_surface_override_material(0, m)
		var fires: Array = []
		for p: Vector3 in [Vector3(0.1, 1.25, 1.5), Vector3(-0.2, 1.05, -1.3), Vector3(0, 3.0, -0.3), Vector3(0.35, 0.9, 0.4)]:
			var had := n.get_child_count()
			Bits3D.torch(n, Vector3.ZERO)
			for c in range(had, n.get_child_count()):
				var q := n.get_child(c) as CPUParticles3D
				q.position = p
				q.scale_amount_min *= 2.6
				q.scale_amount_max *= 2.6
				q.initial_velocity_max *= 1.8
				fires.append(q)
		s.ships.append({"n": n, "a": first + i * TAU / N, "m": m, "mesh": mi, "fires": fires, "see": 1.0})
	if _ring_sh == null:
		_ring_sh = Shader.new()
		_ring_sh.code = RING
	s.wall_m = ShaderMaterial.new()
	s.wall_m.shader = _ring_sh
	s.wall = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 72
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	s.wall.mesh = cm
	s.wall.material_override = s.wall_m
	s.wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(s.wall)
	s._stand(0.0, 0.0)
	Sfx.play("quake")
	Sfx.play("war_drums")
	battle.shake = maxf(battle.shake, 0.3)
	return s

func _stand(up: float, dt: float) -> void:
	wall.scale = Vector3(rad, 1.9, rad)
	wall.position.y = 0.95
	wall_m.set_shader_parameter("rad", rad)
	var eye: Vector3 = war.cam.global_position if war.cam != null else Vector3(0, 99, 0)
	var me := f if own else f.foe
	var look: Vector3 = me.holder.global_position
	for i in N:
		var s: Dictionary = ships[i]
		var a := float(s["a"])
		var n: Node3D = s["n"]
		var rock := sin(clock * 1.7 + i * 1.3) * 0.05
		n.position = Vector3(sin(a), 0, cos(a)) * (rad + OUT) + Vector3(0, -DEEP * (1.0 - up) - 0.25, 0)
		n.rotation = Vector3(rock * 0.6, a + PI * 0.5, rock)
		# a ship between the camera and the fighters lets them be seen
		var at := n.global_position
		var d := Vector2(look.x - eye.x, look.z - eye.z)
		var to := Vector2(at.x - eye.x, at.z - eye.z)
		var along := to.dot(d.normalized())
		var near := along < d.length() + 0.6 and to.length() < 9.0
		var want := 0.0 if near else 1.0
		s["see"] = want if dt <= 0.0 else move_toward(float(s["see"]), want, dt * 4.0)
		var see := float(s["see"])
		var m: StandardMaterial3D = s["m"]
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if see > 0.98 else BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = see
		(s["mesh"] as MeshInstance3D).visible = see > 0.02
		for q in s["fires"]:
			q.visible = see > 0.5

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "stand"]:
		go("leave")
	match phase:
		"come":
			var k := clampf(clock / show_t, 0.0, 1.0)
			_stand(1.0 - pow(1.0 - k, 3.0), dt)
			wall_m.set_shader_parameter("k", k)
			beat -= dt
			if beat <= 0.0:
				beat = 0.1
				var s: Dictionary = ships[randi() % N]
				Bits3D.dirt(world, (s["n"] as Node3D).global_position * Vector3(1, 0, 1), 8, 1.4)
			if k >= 1.0:
				f.fury = float(u["fury"])
				aflame = true
				go("stand")
				Sfx.play("fire")
		"stand":
			rad = lerpf(FAR, NEAR, smoothstep(0.0, 1.0, clock / HOLD))
			_stand(1.0, dt)
			_keep(dt)
			if clock >= HOLD:
				go("wave")
				Sfx.play("fire")
				Sfx.play("ult_boom")
				war.shake = maxf(war.shake, 0.45)
		"wave":
			# the fire runs together: a jump clears it
			var k := clampf(clock / RUN, 0.0, 1.0)
			_stand(1.0 - smoothstep(0.2, 1.0, k), dt)
			var r := NEAR * (1.0 - k)
			wall.scale = Vector3(maxf(r, 0.05), 1.0, maxf(r, 0.05))
			wall.position.y = 0.5
			if not hit and at_foe().distance_to(global_position) > r - 0.35:
				hit = true
				war._volley_hits(f, at_foe(), 1.0, float(u["mult"]), float(u["down"]))
			if k >= 1.0:
				if not hit:
					hit = true
					war._volley_hits(f, global_position, 1.0, float(u["mult"]), float(u["down"]))
				Bits3D.blaze(world, global_position, FIRE, 1.6)
				Sfx.play("quake")
				wall.visible = false
				go("leave")
		"leave":
			f.fury = 1.0
			var k := clampf(clock / 0.8, 0.0, 1.0)
			if wall.visible:
				_stand(1.0 - k, dt)
				wall_m.set_shader_parameter("k", 1.0 - k)
			for s in ships:
				for q in s["fires"]:
					q.emitting = false
			if k >= 1.0:
				queue_free()

## Nobody leaves the ring; the opponent burns while he touches it.
func _keep(dt: float) -> void:
	beat -= dt
	for who: Fighter3D in [f, f.foe]:
		var p := who.holder.global_position
		var to := Vector2(p.x - global_position.x, p.z - global_position.z)
		var lim := rad - 0.75
		if to.length() <= lim:
			continue
		var w := to.limit_length(maxf(lim, to.length() - dt * 9.0))
		who.holder.global_position = Vector3(global_position.x + w.x, p.y, global_position.z + w.y)
		if who == f.foe and beat <= 0.0:
			beat = BEAT
			Sfx.play("fire")
			war._volley_poison(f)

func _exit_tree() -> void:
	if f != null:
		f.fury = 1.0
