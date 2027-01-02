class_name Khanjar3D
extends Ult3D
## Ta'abbata Sharran's second ultimate, "The Hidden Khanjar" (Yahya's choice, Jan 2 2027, in place
## of a ghoul): the khanjar he hid is under the ground itself. A bent crack glows round the
## opponent, and a khanjar as tall as a gate breaks up through the floor ("cut"). It tears itself
## free, turns over in the air, hangs still, and comes down on him to the guard ("mult", "down").

const CATCH := 3.1
const TALL := 6.0
const OUT := 0.13       # the first thrust, half the blade
const STUCK := 0.26     # it shakes in the hole
const RISE := 0.62      # free, up and over
const HUSH := 0.34
const FALL := 0.15
const STAND := 0.75
const GOLD := Color(1.0, 0.74, 0.3)
const DUSK := {"back": Color(0.05, 0.03, 0.09), "amb": Color(0.52, 0.44, 0.74), "amb_e": 0.36,
	"fog": Color(0.16, 0.1, 0.2), "sun": Color(1.0, 0.7, 0.5), "sun_e": 0.5, "ring": Color(0.26, 0.14, 0.28)}

# light in a crack of the floor: thin at its end, torn at its edges, it runs from its root
const CRACK := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float show = 0.0;
uniform float cool = 0.0;
varying vec2 w;
void vertex() { w = UV; }
void fragment() {
	float a = abs(w.y - 0.5) * 2.0;
	float wide = (1.0 - w.x * 0.85) * (1.0 - cool) + 0.12 * cool;
	if (w.x > show || a > wide) discard;
	vec3 hot = mix(vec3(1.0, 0.95, 0.72), vec3(1.0, 0.5, 0.1), smoothstep(0.15, 1.0, a / wide));
	ALBEDO = mix(hot, vec3(0.09, 0.055, 0.04), max(smoothstep(0.25, 1.0, cool), smoothstep(0.85, 1.0, a / wide)));
}"

# broken floor: a light face, dark broken sides; some of its light is its own, for the dusk
const STONE := "shader_type spatial;
varying vec3 up;
void vertex() { up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 c = vec3(0.7, 0.56, 0.45) * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = c * (0.06 + 0.3 * pow(clamp(up.y * 0.6 + up.x * 0.35 + up.z * 0.25 + 0.3, 0.0, 1.0), 2.0));
}"

# what the air shows of the fall: torn threads over the blade
const STREAK := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float show = 0.0;
varying vec2 w;
void vertex() { w = UV; }
void fragment() {
	float row = floor(w.x * 16.0);
	float own = fract(sin(row * 12.99) * 437.5);
	float thin = abs(fract(w.x * 16.0) - 0.5) * 2.0;
	float len = show * (0.35 + 0.65 * own);
	if (w.y > len || thin > 0.5 * (1.0 - w.y / max(len, 0.001)) * (0.4 + 0.6 * fract(own * 7.3))) discard;
	ALBEDO = mix(vec3(1.0, 0.96, 0.8), vec3(1.0, 0.62, 0.2), w.y);
}"

static var _slabs: Array = []
var pt := Vector3.ZERO
var way := Vector3.FORWARD
var hole := Vector3.ZERO
var tall := TALL
var fixed := false
var dark := 0.0
var blade: Node3D
var skins: Array = []        # [material, its own emission]
var bent: MeshInstance3D
var cracks: Array = []
var lids: Array = []         # the floor round the hole: [node, outward, how far it is lifted]
var streak: MeshInstance3D
var stone: ShaderMaterial
var spin := 1.0
var rumble := 0.0

static func rise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Khanjar3D:
	var s := Khanjar3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.spin = -1.0 if randf() < 0.5 else 1.0
	s._make()
	who.cast(s.show_t + OUT + STUCK + RISE + HUSH + FALL + 0.3)
	who.play("guard", 1.0, 0.18)
	Sfx.play("khanjar_rumble")
	return s

func _make() -> void:
	tall = TALL if own else TALL * 0.72       # so that the one below it sees all of it
	blade = Scroll3D.big_blade(f, tall)
	blade.visible = false
	add_child(blade)
	for mi: MeshInstance3D in blade.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as BaseMaterial3D
			if m != null:
				m.emission = Color(1.0, 0.82, 0.52)
				m.emission_energy_multiplier = 1.1
				skins.append([m, 1.1])
	stone = Ships3D._mat("khanjar_stone", STONE)
	streak = MeshInstance3D.new()
	streak.mesh = _tube()
	streak.material_override = Ships3D._mat("khanjar_streak", STREAK)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.visible = false
	add_child(streak)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "out", "stuck", "rise", "hush", "fall"]:
		unmark()
		go("leave")
	if phase in ["out", "stuck", "rise", "hush", "fall"]:
		mark(pt, CATCH, 1.0)
	match phase:
		"come":
			_come(dt)
		"out":
			var k := clampf(clock / OUT, 0.0, 1.0)
			_blade(hole, lerpf(-0.56, 0.02, 1.0 - pow(1.0 - k, 2.0)) * tall, 0.0)
			_lids(k)
			if k >= 1.0:
				go("stuck")
		"stuck":
			_blade(hole, 0.02 * tall, 0.045 * sin(clock * 70.0) * (1.0 - clock / STUCK))
			if clock >= STUCK:
				go("rise")
				Sfx.play("khanjar_turn")
				f.cur = ""
				f.play("heavy", 0.8, 0.1)
				_dust(hole, 8, 1.0, 1.5)
		"rise":
			_over(clampf(clock / RISE, 0.0, 1.0))
		"hush":
			var k := clampf(clock / HUSH, 0.0, 1.0)
			_blade(pt, _high() + 0.25 * sin(k * PI * 0.5), PI)
			_shine(0.9 * sin(k * PI))
			if k >= 1.0:
				go("fall")
				Sfx.play("khanjar_fall")
				f.cur = ""
				f.play("heavy", 2.2, 0.03)
				f.anim.seek(0.45, true)
		"fall":
			var k := clampf(clock / FALL, 0.0, 1.0)
			_blade(pt, lerpf(_high() + 0.25, _deep(), k * k), PI)
			streak.visible = true
			streak.global_position = blade.global_position + Vector3(0, tall * 0.1, 0)
			(streak.material_override as ShaderMaterial).set_shader_parameter("show", k)
			if k >= 1.0:
				_blow()
				go("stand")
		"stand":
			_blade(pt, _deep(), PI + 0.05 * sin(clock * 46.0) * exp(-clock * 7.0))
			(streak.material_override as ShaderMaterial).set_shader_parameter("show", clampf(1.0 - clock * 4.0, 0.0, 1.0))
			_shine(0.8 * exp(-clock * 5.0))
			_cool(clampf(clock * 4.0, 0.0, 1.0), 0.0)
			if clock >= STAND:
				go("leave")
		"leave":
			_leave(dt)
	if phase not in ["stand", "leave"]:
		dark = move_toward(dark, 1.0, dt * 1.6)
	elif phase == "leave" and clock > 0.2:
		dark = move_toward(dark, 0.0, dt * 1.3)
	day(DUSK, dark)

func _high() -> float:
	return tall * 0.5 + (2.2 if own else 1.3)

## The middle of it when it stands in the floor to the guard, the handle above it.
func _deep() -> float:
	return tall * 0.22

## Its middle at this height over a place; turned in its own plane, flat side to the one who looks.
func _blade(at: Vector3, y: float, turn: float) -> void:
	var side := Vector3.UP.cross(way).normalized()
	blade.global_transform = Transform3D(Basis(side, Vector3.UP, way) * Basis(Vector3.BACK, turn), at + Vector3(0, y, 0))

func _shine(k: float) -> void:
	for s: Array in skins:
		(s[0] as BaseMaterial3D).emission_energy_multiplier = float(s[1]) + k

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.5:
			var to := settle(pt, clock - show_t * 0.5)
			if to != Vector3.INF:
				pt = to
				fixed = true
				var d := pt - at_me()
				way = d.normalized() if d.length() > 0.3 else f.forward()
				# behind the opponent and to one side for the one who calls it, before the eyes of the one it is for
				hole = pt + way * (1.1 if own else -1.9) + Vector3.UP.cross(way).normalized() * (1.3 * spin if own else 0.0)
				_bend()
	else:
		(bent.material_override as ShaderMaterial).set_shader_parameter("show", clampf((k - 0.5) / 0.45, 0.0, 1.0))
		rumble -= dt
		if rumble <= 0.0:
			rumble = 0.09
			var a := randf() * TAU
			Bits3D.dirt(world, hole + Vector3(cos(a), 0, sin(a)) * randf_range(0.2, 1.3), 4, 0.8)
		war.shake = maxf(war.shake, 0.14)
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("out")
		_burst()

func _line(pts: PackedVector3Array, wide: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size() - 1
	for i in n:
		for v: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var j: int = i + v[0]
			var d := (pts[mini(j + 1, n)] - pts[maxi(j - 1, 0)]).normalized().cross(Vector3.UP)
			st.set_uv(Vector2(float(j) / n, v[1]))
			st.add_vertex(pts[j] + d * wide * (float(v[1]) - 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Ships3D._mat("khanjar_crack", CRACK)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## The crack has the bend of the khanjar that lies under it.
func _bend() -> void:
	var side := Vector3.UP.cross(way).normalized()
	var pts := PackedVector3Array()
	for i in 15:
		var a := lerpf(-1.25, 1.25, i / 14.0) * spin
		pts.append(side * sin(a) * 2.3 + way * ((cos(a) - 1.0) * 1.5) + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)))
	bent = _line(pts, 0.5)
	bent.global_position = hole + Vector3(0, 0.05, 0)

func _burst() -> void:
	Sfx.play("khanjar_burst")
	war.shake = maxf(war.shake, 0.7)
	_blade(hole, -0.56 * tall, 0.0)
	blade.visible = true
	Bits3D.flash(world, hole + Vector3(0, 1.0, 0), GOLD, 5.0, 0.3)
	Bits3D.sparks(world, hole + Vector3(0, 0.6, 0), Vector3.UP, GOLD, 22, 8.0)
	_dust(hole, 8, 1.0, 1.9)
	# the floor is pushed up in plates that lean away from the blade
	var n := 8
	for i in n:
		var a := TAU * (i + randf_range(-0.25, 0.25)) / n
		var o := Vector3(cos(a), 0, sin(a))
		var mi := MeshInstance3D.new()
		mi.mesh = _slab()
		mi.material_override = stone
		add_child(mi)
		mi.scale = Vector3.ONE * randf_range(0.85, 1.3)
		lids.append([mi, o, randf_range(0.5, 1.05), randf() * TAU, randf_range(0.75, 1.15)])
	_lids(0.0)
	_throw(hole, 6 if Bits3D.lite else 12)
	war._volley_hits(f, pt, CATCH, float(u["cut"]))

func _lids(k: float) -> void:
	for l: Array in lids:
		var n: Node3D = l[0]
		var o: Vector3 = l[1]
		var ax := Vector3.UP.cross(o).normalized()
		var s := n.scale.x
		n.global_transform = Transform3D((Basis(ax, float(l[2]) * k) * Basis(Vector3.UP, float(l[3]))).scaled(Vector3.ONE * s), hole + o * (0.85 + 0.45 * k) * float(l[4]) + Vector3(0, -0.15 + 0.4 * k * float(l[2]), 0))

## Up out of the hole, one and a half turns, to hang over him with its point down.
func _over(k: float) -> void:
	var e := k * k * (3.0 - 2.0 * k)
	var up := 1.0 - pow(1.0 - k, 2.2)
	_blade(hole.lerp(pt, e), lerpf(0.02 * tall, _high(), up), PI * 3.0 * smoothstep(0.18, 1.0, k) * spin)
	if Engine.get_process_frames() % 3 == 0:
		Bits3D.dirt(world, blade.global_position, 3, 0.5)
	if k >= 1.0:
		go("hush")
		Sfx.play("khanjar_hush")
		Bits3D.sparks(world, pt + Vector3(0, _high() - tall * 0.45, 0), Vector3.DOWN, GOLD, 10, 3.0)

func _blow() -> void:
	unmark()
	Sfx.play("khanjar_land")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.1)
	Bits3D.flash(world, pt + Vector3(0, 1.3, 0), GOLD, 7.0, 0.4)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), GOLD, CATCH * 1.45, 0.45)
	Bits3D.sparks(world, pt + Vector3(0, 0.6, 0), Vector3.UP, Color(1.0, 0.88, 0.6), 30, 9.0)
	_dust(pt, 12, 1.6, 2.1)
	_throw(pt, 8 if Bits3D.lite else 18)
	var n := 9
	for i in n:
		var a := TAU * (i + randf_range(-0.3, 0.3)) / n
		var far := randf_range(1.9, 4.2)
		var pts := PackedVector3Array()
		var o := Vector3(cos(a), 0, sin(a))
		for j in 8:
			pts.append(o * (0.25 + far * j / 7.0) + o.cross(Vector3.UP) * randf_range(-0.22, 0.22) * minf(1.0, j))
		var c := _line(pts, randf_range(0.3, 0.55))
		c.global_position = pt + Vector3(0, 0.05 + 0.002 * i, 0)
		cracks.append(c)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _cool(show: float, cool: float) -> void:
	for c: MeshInstance3D in cracks:
		var m := c.material_override as ShaderMaterial
		m.set_shader_parameter("show", show)
		m.set_shader_parameter("cool", cool)
	if is_instance_valid(bent):
		(bent.material_override as ShaderMaterial).set_shader_parameter("cool", maxf(cool, 0.5))

func _dust(at: Vector3, n: int, rad: float, power: float) -> void:
	for i in n:
		var a := TAU * i / n
		Bits3D.dirt(world, at + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 1.0) * rad, 11, power)

## Broken floor, thrown out; never into the eyes of the one who looks.
func _throw(at: Vector3, n: int) -> void:
	var back := (at - at_me()).normalized()
	for i in n:
		var a := randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		if (o.dot(back) > 0.4) != own and absf(o.dot(back)) > 0.4:
			o = -o
		_fling(_slab(), stone, at + o * 0.7 + Vector3(0, 0.4, 0), o * randf_range(2.0, 5.5) + Vector3(0, randf_range(3.5, 7.5), 0), randf_range(0.3, 0.75))

## The khanjar goes back under the floor and the plates sink after it.
func _leave(dt: float) -> void:
	if phase == "leave" and is_instance_valid(blade):
		blade.global_position.y -= dt * (2.0 + clock * 12.0)
	streak.visible = false
	for l: Array in lids:
		(l[0] as Node3D).global_position.y -= dt * 0.7
	_cool(1.0, clampf(clock * 1.6, 0.0, 1.0))
	if clock > 0.9:
		for c: MeshInstance3D in cracks + ([bent] if is_instance_valid(bent) else []):
			c.global_position.y -= dt * 0.2
	if clock > 1.5:
		queue_free()

## Plates of the floor: four to six corners, none like the other.
static func _slab() -> ArrayMesh:
	if _slabs.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 96
		for s in 6:
			var n := rng.randi_range(4, 6)
			var top := PackedVector3Array()
			var low := PackedVector3Array()
			for i in n:
				var a := TAU * (i + rng.randf_range(-0.28, 0.28)) / n
				var r := rng.randf_range(0.5, 0.95)
				top.append(Vector3(cos(a) * r, 0.14 + rng.randf_range(-0.03, 0.03), sin(a) * r))
				low.append(Vector3(cos(a) * r * 0.8, -0.16 + rng.randf_range(-0.1, 0.06), sin(a) * r * 0.8))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			for i in n:
				var j := (i + 1) % n
				var all := [Vector3(0, 0.15, 0), top[i], top[j], Vector3(0, -0.2, 0), low[j], low[i], top[i], low[i], top[j], top[j], low[i], low[j]]
				for v in 12:
					var c := (0.78 + 0.07 * s) if v < 3 else 0.45
					st.set_color(Color(c, c, c))
					st.add_vertex(all[v])
			st.generate_normals()
			_slabs.append(st.commit())
	return _slabs[randi() % _slabs.size()]

static func _tube() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		for v: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var a: float = TAU * (i + v[0]) / n
			var r := lerpf(0.5, 0.8, v[1])
			st.set_uv(Vector2(float(i + v[0]) / n, v[1]))
			st.add_vertex(Vector3(cos(a) * r, 7.0 * v[1], sin(a) * r))
	return st.commit()

func _exit_tree() -> void:
	day(DUSK, 0.0)
