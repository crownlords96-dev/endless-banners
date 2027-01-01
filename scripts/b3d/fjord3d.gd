class_name Fjord3D
extends Ult3D
## Harald's ultimate "Chains of the Fjord": at Hafrsfjord the ships were bound together and the
## fight went from deck to deck. Dark water comes in, two longships sail past him left and right,
## and chains run from ship to ship before and behind: the opponent cannot leave, Harald's blows
## are harder (Fighter3D.fury). At last the chains tear loose, rise and come down on the ring.

const WIDE := 3.7        # from the middle to where a ship's side begins
const LONG := 4.8        # ...and to the chains
const BEAM := 1.35       # half a ship, with her shields
const RUN := 1.5         # sailing in
const HOLD := 7.0
const WARN := 1.0
const FALL := 0.17
const CATCH := 2.3
const LINK := 0.3
const ICE := Color(0.5, 0.85, 1.0)
const NORTH := {"back": Color(0.12, 0.2, 0.34), "amb": Color(0.56, 0.7, 0.9), "amb_e": 0.72,
	"fog": Color(0.3, 0.42, 0.56), "sun": Color(0.74, 0.86, 1.0), "sun_e": 0.85, "ring": Color(0.4, 0.52, 0.72)}

# a sheet of cold water: spreads from the middle, foam on its edge, slow glints, two wakes
const WATER := "shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float front = 0.0;
uniform vec4 wake[2];
varying vec3 p;
varying vec2 l;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { l = VERTEX.xz; p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(l) + (n(p.xz * 1.3 + TIME * 0.4) - 0.5) * 1.3;
	if (r > front) discard;
	float a = n(p.xz * 1.1 + vec2(TIME * 0.5, TIME * 0.3));
	float b = n(p.xz * 2.7 - vec2(TIME * 0.6, TIME * 0.2));
	float w = a * 0.6 + b * 0.4;
	vec3 c = mix(vec3(0.025, 0.1, 0.15), vec3(0.05, 0.19, 0.25), smoothstep(0.25, 0.8, w));
	float foam = smoothstep(front - 0.7, front - 0.1, r);
	for (int i = 0; i < 2; i++) {
		vec2 d = l - wake[i].xy;
		float side = abs(dot(d, vec2(wake[i].w, -wake[i].z)));
		float along = dot(d, wake[i].zw);
		float hull = side / 1.25 + pow(abs(along) / 5.0, 2.6);
		foam = max(foam, smoothstep(1.35, 1.0, hull + (b - 0.5) * 0.5));
	}
	float glint = smoothstep(0.62, 0.68, b * 0.55 + a * 0.45) * 0.5;
	ALBEDO = mix(c, vec3(0.85, 0.95, 1.0), clamp(foam * (0.55 + b * 0.6), 0.0, 1.0));
	EMISSION = vec3(0.35, 0.75, 0.8) * glint * 0.45;
	ROUGHNESS = 0.25;
	ALPHA = 0.86 + 0.14 * foam;
}"

var pt := Vector3.ZERO           # the middle of the ring
var fwd := Vector3.FORWARD       # the way the ships sail: from him to the opponent
var side := Vector3.RIGHT
var fixed := false
var blow := Vector3.ZERO
var aimed := false
var ships: Array = []            # {node, sail, x}
var sea: MeshInstance3D
var sea_m: ShaderMaterial
var iron: ShaderMaterial
var strands: Array = []          # {mm, z, y, shake}
var linked := 0.0
var dark := 0.0
var beat := 0.0
var hewn := false

static func sail_in(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Fjord3D:
	var s := Fjord3D.new()
	s.tint = ICE
	s.begin(battle, into, who, def, mine, far)
	var d := s.at_foe() - s.at_me()
	s.fwd = d.normalized() if d.length() > 0.3 else who.forward()
	s.pt = s.at_foe()
	s.day_find()
	who.cast(s.show_t + 0.7)
	who.play("guard", 1.0, 0.18)
	Sfx.play("sea_in")
	Sfx.play("horn")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase != "leave":
		_let_go()
	match phase:
		"come":
			if not fixed:
				var to := settle(_middle(), clock)
				if to != Vector3.INF:
					pt = to
					fixed = true
					_build()
					clock = 0.0
			else:
				_sail(clampf(clock / RUN, 0.0, 1.0))
				if clock >= RUN:
					go("hold")
					Sfx.play("chains_rise")
					Sfx.play("ship_creak")
		"hold":
			_hold(dt)
		"hew":
			_hew()
		"leave":
			var k := clampf(clock / 1.5, 0.0, 1.0)
			for i in ships.size():
				var s: Dictionary = ships[i]
				(s["node"] as Node3D).global_position += fwd * dt * 5.0 * k + Vector3(0, -dt * 4.2 * k, 0)
			sea_m.set_shader_parameter("front", lerpf(9.0, 0.0, k * k))
			iron.set_shader_parameter("gone", clampf(clock * 3.0, 0.0, 1.0))
			if clock > 1.9:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.2)
	elif clock > 0.5:
		dark = move_toward(dark, 0.0, dt * 1.1)
	day(NORTH, dark)
	if fixed:
		_rock()
		_clear(dt)

## The ring lies round the opponent, a little toward Harald, and clear of the arena's wall.
func _middle() -> Vector3:
	var p := at_foe() - fwd * 1.6
	p.y = 0
	return p.limit_length(6.0) if war.ARENA_R < 100.0 else p     # an open field has no wall

func _build() -> void:
	side = Vector3(-fwd.z, 0, fwd.x)
	sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(26, 26)
	sea.mesh = pm
	sea_m = Ships3D._mat("fjord_water", WATER)
	sea.material_override = sea_m
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	sea.global_position = pt + Vector3(0, 0.1, 0)
	var scene: PackedScene = load(String(u["model"]))
	for i in 2:
		var n: Node3D = scene.instantiate()
		add_child(n)
		n.rotation.y = atan2(fwd.x, fwd.z)
		n.visible = false
		var skins: Array = []
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for j in m.mesh.get_surface_count():
				var mat: StandardMaterial3D = m.mesh.surface_get_material(j).duplicate()
				# thins out right before the camera
				mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				mat.distance_fade_min_distance = 1.6
				mat.distance_fade_max_distance = 4.2
				mat.rim_enabled = true
				mat.rim = 0.35
				m.set_surface_override_material(j, mat)
				skins.append(mat)
		ships.append({"node": n, "skins": skins, "see": 1.0, "sail": n.find_child("Sail*", true, false), "x": (WIDE + BEAM) * (1.0 if i == 0 else -1.0)})
	# his own steel, only colder: what glows is frost
	iron = Ships3D._mat("chain_ice", Chains3D.IRON.replace("vec3(0.75, 0.06, 0.0), vec3(1.0, 0.38, 0.06)", "vec3(0.0, 0.2, 0.5), vec3(0.35, 0.85, 1.0)").replace("vec3(0.3, 0.05, 0.01)", "vec3(0.08, 0.25, 0.34)"))
	var link := Chains3D._link()
	for z: float in [LONG, -LONG]:
		for y: float in [1.5, 0.95]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = link
			mm.instance_count = 54
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = iron
			mi.custom_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 14, 18))
			add_child(mi)
			mi.global_position = pt
			strands.append({"mm": mm, "z": z, "y": y, "shake": 0.0})

func _sail(k: float) -> void:
	var e := 1.0 - pow(1.0 - k, 2.2)
	for i in ships.size():
		var s: Dictionary = ships[i]
		var n: Node3D = s["node"]
		n.visible = true
		# up out of the deep behind him, and past
		n.global_position = pt + side * float(s["x"]) + fwd * lerpf(-13.0, 0.0, e) + Vector3(0, lerpf(-6.5, 0.0, smoothstep(0.0, 0.42, k)), 0)
		if s["sail"] != null:
			(s["sail"] as Node3D).scale.y = lerpf(0.12, 1.0, smoothstep(0.3, 0.75, k))
	sea_m.set_shader_parameter("front", 11.0 * smoothstep(0.0, 0.7, k))
	war.shake = maxf(war.shake, 0.1 * (1.0 - k))

## They ride the water, and the wakes follow them.
func _rock() -> void:
	var w: Array = []
	for i in ships.size():
		var n: Node3D = ships[i]["node"]
		n.rotation.z = 0.035 * sin(war_t() * 1.3 + i * 2.0)
		n.rotation.x = 0.02 * sin(war_t() * 1.7 + i)
		var d := n.global_position - pt
		var up := n.visible and n.global_position.y > -1.2 and float(ships[i]["see"]) > 0.4
		w.append(Vector4(d.x if up else 99.0, d.z if up else 99.0, fwd.x, fwd.z))
	sea_m.set_shader_parameter("wake", w)

## A ship that comes between the camera and the fighters furls her sail and thins out.
func _clear(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := cam.global_position
	for i in ships.size():
		var s: Dictionary = ships[i]
		var n: Node3D = s["node"]
		var want := 1.0
		for who: Vector3 in [at_me(), at_foe()]:
			for j in 10:
				var q := c.lerp(who + Vector3(0, 1.0, 0), j / 10.0) - n.global_position
				if absf(q.dot(side)) < BEAM + 1.1 and absf(q.dot(fwd)) < 5.4 and q.y < 6.0:
					want = 0.0
		s["see"] = move_toward(float(s["see"]), want, dt * 3.5)
		var see := float(s["see"])
		for m: StandardMaterial3D in s["skins"]:
			m.distance_fade_min_distance = lerpf(5.0, 1.6, see)
			m.distance_fade_max_distance = lerpf(34.0, 4.2, see)
		if phase != "come" and s["sail"] != null:
			(s["sail"] as Node3D).scale.y = lerpf(0.12, 1.0, see)

func war_t() -> float:
	return Time.get_ticks_msec() * 0.001

func _hold(dt: float) -> void:
	var was := linked
	linked = move_toward(linked, 1.0, dt / 0.4)
	if linked >= 1.0 and was < 1.0:
		f.fury = float(u["fury"])
		war.shake = maxf(war.shake, 0.35)
		Sfx.play("block_axe")
		war._volley_hits(f, pt, LONG, float(u["cut"]))
		for z: float in [LONG, -LONG]:
			for x: float in [WIDE, -WIDE]:
				Bits3D.sparks(world, pt + fwd * z + side * x + Vector3(0, 1.4, 0), Vector3.UP, ICE, 9, 5.0)
	if linked >= 1.0:
		_bar(dt)
	iron.set_shader_parameter("heat", clampf((clock - HOLD + WARN) / WARN, 0.0, 1.0))
	_string(0.0, 0.0)
	if clock > HOLD - WARN:
		# the last blow looks for him, then stays where it is
		var k := (clock - HOLD + WARN) / WARN
		if not aimed:
			blow = at_foe() if k < 0.05 else blow.lerp(at_foe(), minf(1.0, dt * 9.0))
			if k >= 0.45:
				var to := settle(blow, (k - 0.45) * WARN)
				if to != Vector3.INF:
					blow = to
					aimed = true
		mark(blow, CATCH, k)
		_string(smoothstep(0.25, 0.95, k), 0.0)
		if k >= 1.0 and aimed:
			go("hew")

## The chains stand over the ring like a wave, then they are down.
func _hew() -> void:
	var k := clampf(clock / FALL, 0.0, 1.0)
	if not hewn:
		hewn = true
		if f.can_act():
			f.cur = ""
			f.play("heavy", 2.0, 0.05)
			f.anim.seek(0.42, true)
		Sfx.play("swing_heavy")
	_string(1.0, k * k)
	if k < 1.0:
		return
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("chains_snap")
	Sfx.play("water_splash")
	war.shake = maxf(war.shake, 0.8)
	Bits3D.flash(world, blow + Vector3(0, 1.0, 0), ICE, 6.0, 0.4)
	Bits3D.shell(world, blow + Vector3(0, 0.4, 0), ICE, 3.0, 0.4)
	Bits3D.spikes(world, blow, ICE, 9, 1.25)
	Bits3D.rocks(world, blow, 2.2, 7)
	Bits3D.sparks(world, blow + Vector3(0, 0.6, 0), Vector3.UP, ICE, 20, 8.0)
	war._volley_hits(f, blow, CATCH, float(u["mult"]), float(u["down"]))
	_let_go()

func _let_go() -> void:
	unmark()
	f.fury = 1.0
	if not fixed:
		queue_free()
	Sfx.play("sea_out")
	go("leave")

## Each chain from ship to ship. `up` lifts its middle over the marked ring, `down` drops it there.
func _string(up: float, down: float) -> void:
	for i in strands.size():
		var s: Dictionary = strands[i]
		s["shake"] = move_toward(float(s["shake"]), 0.0, 0.03)
		var a := fwd * float(s["z"]) + side * (WIDE + BEAM - 0.1) + Vector3(0, float(s["y"]) + 0.05, 0)
		var b := a - side * (WIDE + BEAM - 0.1) * 2.0
		var sag := a.lerp(b, 0.5) + Vector3(0, -0.75, 0)
		var rad := (blow - pt)
		var peak := sag.lerp(rad + Vector3(0, 0, 0), 0.62) + Vector3(0, 9.0 + i * 0.5, 0)
		var hit := rad * 2.0 - a.lerp(b, 0.5) + Vector3(0, -float(s["y"]), 0)     # the curve's middle is then on the ring
		var mid := sag.lerp(peak, up).lerp(hit, down)
		var mm: MultiMesh = s["mm"]
		var length := a.distance_to(mid) * 0.5 + mid.distance_to(b) * 0.5 + a.distance_to(b) * 0.5
		var n := clampi(int(ceil(length / LINK)), 2, mm.instance_count)
		var step := maxf(1.0, length / (LINK * n))       # a long way: the links are drawn out a little
		var shown := int(ceil(n * linked))
		mm.visible_instance_count = shown
		for j in shown:
			var t := float(j) / (n - 1)
			if i % 2 == 1:
				t = 1.0 - t
			var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
			var d := (mid - a).lerp(b - mid, t).normalized()
			p.y += sin(clock * 60.0 + j * 1.1) * (0.02 * up + float(s["shake"])) * sin(t * PI)
			p.y = maxf(p.y, 0.1)
			var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
			var bas := Basis(x, d, x.cross(d))
			if j % 2 == 1:
				bas = bas * Basis(Vector3.UP, PI * 0.5)
			mm.set_instance_transform(j, Transform3D(bas.scaled_local(Vector3(0.66, 0.66 * step, 0.66)), p))

## The hulls stop both of them; the chains only the opponent (Harald steps over his own).
func _bar(dt: float) -> void:
	beat -= dt
	for who: Fighter3D in [f, f.foe]:
		var p := who.holder.global_position
		var d := Vector3(p.x - pt.x, 0, p.z - pt.z)
		var x := d.dot(side)
		var z := d.dot(fwd)
		if who != f and d.length() > LONG + 5.0:
			continue                 # a field of many: this one never was in the ring
		var nx := x
		var nz := z
		if who == f.foe:
			nx = clampf(x, -WIDE + 0.4, WIDE - 0.4)
			nz = clampf(z, -LONG + 0.4, LONG - 0.4)
		elif absf(z) < LONG + 0.3 and absf(x) > WIDE - 0.4 and absf(x) < WIDE + BEAM * 2.0 + 0.4:
			nx = signf(x) * (WIDE - 0.4 if absf(x) < WIDE + BEAM else WIDE + BEAM * 2.0 + 0.4)
		if nx == x and nz == z:
			continue
		var out := side * (nx - x) + fwd * (nz - z)
		who.holder.global_position += out.limit_length(dt * 9.0)
		if who == f.foe and beat <= 0.0 and absf(nz - z) > 0.01:
			beat = 0.8
			Sfx.play("clatter")
			for s: Dictionary in strands:
				if signf(float(s["z"])) == signf(z):
					s["shake"] = 0.12
			Bits3D.sparks(world, who.chest(), out.normalized(), ICE, 8, 4.0)

func _exit_tree() -> void:
	day(NORTH, 0.0)
	if is_instance_valid(f):
		f.fury = 1.0
