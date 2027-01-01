class_name Spear3D
extends Ult3D
## Pelias' ultimate, "Throw of the Champion". A wreath of golden laurel, the prize of the games,
## opens leaf by leaf over the opponent. His spear of light grows over his shoulder, he throws it,
## it climbs, takes fire, turns over as long as a ship's mast, and comes down slanting through the
## wreath: the ground breaks, the golden leaves fly, and the spear stands there burning.
## The spear is the one Yahya drew for him: bronze blade and butt, brown shaft, red grip.

const CATCH := 2.9
const FLY := 0.5         # from his hand up to where it turns over...
const HANG := 0.3        # ...the fire swells...
const FALL := 0.17       # ...and it comes
const STAND := 1.45
const LONG := 6.4
const FAT := 2.1
const HOOP := 2.35       # the wreath over the ground
const WIDE := 1.35
const SUN := Color(1.0, 0.62, 0.16)
const DUSK := {"back": Color(0.06, 0.05, 0.16), "amb": Color(0.5, 0.52, 0.8), "amb_e": 0.4,
	"fog": Color(0.17, 0.15, 0.32), "sun": Color(0.82, 0.8, 1.0), "sun_e": 0.55, "ring": Color(0.24, 0.2, 0.42)}

const LAUREL := "shader_type spatial;
render_mode cull_disabled;
uniform float grow = 0.0;
uniform float heat = 0.0;
void vertex() {
	float w = clamp((grow - INSTANCE_CUSTOM.x) / 0.16, 0.0, 1.0);
	VERTEX *= w * (2.0 - w) * (1.0 + 0.5 * sin(w * 3.1416));
}
void fragment() {
	float rib = smoothstep(0.1, 0.02, abs(UV.x - 0.5));
	vec3 c = mix(vec3(0.72, 0.4, 0.07), vec3(1.0, 0.8, 0.34), UV.y * 0.7 + rib * 0.3);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = c;
	METALLIC = 0.4;
	ROUGHNESS = 0.32;
	EMISSION = c * (0.25 + 0.5 * rim + heat * 0.9);
}"

static var _spear: ArrayMesh
static var _leaf: ArrayMesh
static var _slab: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var spear: Node3D
var paint: ShaderMaterial
var flame: ShaderMaterial
var laurel: ShaderMaterial
var wreath: MultiMeshInstance3D
var glow: OmniLight3D
var ground: Blaze3D
var slabs: Array = []
var from := Vector3.ZERO       # his hand
var dir0 := Vector3.FORWARD
var top := Vector3.ZERO        # where the point is when it turns over
var dir1 := Vector3.DOWN       # and how it comes down
var spot := Vector3.ZERO
var trail := 0.0

static func throw_it(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Spear3D:
	var s := Spear3D.new()
	s.tint = SUN
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + FLY + HANG + FALL + 0.3)
	who.play("guard", 1.0, 0.18)
	Sfx.play("spear_grow")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "fly", "hang", "fall"]:
		unmark()
		spear.visible = false
		wreath.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"fly":
			_fly(dt)
		"hang":
			_hang()
		"fall":
			_fall()
		"stand":
			_stand()
		"leave":
			if clock > 1.2:
				queue_free()
	if phase != "leave" and not (phase == "stand" and clock > 0.9):
		dark = move_toward(dark, 1.0, dt * 1.6)
	else:
		dark = move_toward(dark, 0.0, dt * 1.2)
	day(DUSK, dark)

## Its point at `at`, flying along `d`, `size` metres long.
func _aim(at: Vector3, d: Vector3, size: float, roll := 0.0) -> void:
	var y := -d.normalized()
	var x := y.cross(Vector3(0.05, 0.02, 1.0)).normalized()
	spear.global_transform = Transform3D(Basis(x, y, x.cross(y)).rotated(y, roll) * Basis.from_scale(Vector3(FAT, 1, FAT) * maxf(size, 0.02)), at)
	glow.global_position = at + y * size * 0.25

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	_hoop(clampf((k - 0.1) / 0.75, 0.0, 1.0) * 1.2, pt + Vector3(0, HOOP, 0))
	# the spear of light over his right shoulder, its point to the sky over the opponent
	var line := pt - at_me()
	line.y = 0.0
	line = line.normalized() if line.length() > 0.3 else f.forward()
	var right := line.cross(Vector3.UP)
	var grow := smoothstep(0.12, 0.95, k)
	var shake := Vector3(sin(clock * 71.0), cos(clock * 83.0), 0) * 0.012 * k
	from = f.holder.global_position + Vector3(0, 2.05, 0) + right * 0.7 + shake
	dir0 = (line + Vector3(0, 0.34, 0)).normalized()
	_aim(from + dir0 * 1.5 * grow, dir0, 3.2 * grow, clock * 2.0)
	paint.set_shader_parameter("heat", 1.6 * (1.0 - 0.5 * grow))
	flame.set_shader_parameter("k", 0.35 * grow)
	glow.light_energy = 1.6 * grow
	if k >= 1.0 and fixed:
		go("fly")
		f.cur = ""
		f.play("heavy", 2.0, 0.06)
		from += dir0 * 1.5
		# it turns over high at the right hand of who looks and comes down across the field
		var side := right if own else -right
		dir1 = (Vector3.DOWN - side * (0.62 if own else 0.4) + line * (0.16 if own else 0.95)).normalized()
		spot = pt + (line if own else -line) * 0.55
		top = spot - dir1 * 4.3
		Sfx.play("spear_throw")
		Bits3D.ring(world, at_me(), SUN, 2.2, 0.35)
		Bits3D.flash(world, from, SUN, 4.0, 0.3)

func _fly(dt: float) -> void:
	mark(pt, CATCH, 1.0)
	_hoop(1.2, pt + Vector3(0, HOOP, 0))
	var k := clampf(clock / FLY, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 1.8)
	# a bow through the air: out along his throw, over, and its point down
	var mid := from.lerp(top, 0.55) + Vector3(0, 2.6, 0)
	var at := from.lerp(mid, e).lerp(mid.lerp(top, e), e)
	var d := dir0.slerp(dir1, smoothstep(0.25, 1.0, e))
	_aim(at, d, lerpf(3.2, LONG, e), 6.0 * e)
	paint.set_shader_parameter("heat", 0.3)
	flame.set_shader_parameter("k", lerpf(0.35, 0.62, e))
	glow.light_energy = 2.4
	trail -= dt
	if trail <= 0.0:
		trail = 0.03
		Blaze3D.wisp(world, at - d * lerpf(2.0, 5.0, e), randf_range(0.5, 0.9), 0.4)
	if k >= 1.0:
		go("hang")
		Sfx.play("spear_hang")

func _hang() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / HANG, 0.0, 1.0)
	_hoop(1.2, pt + Vector3(0, HOOP, 0), k)
	_aim(top - dir1 * 0.7 * sin(k * PI * 0.5), dir1, LONG, 6.0 + 5.0 * k * k)
	flame.set_shader_parameter("k", 0.62 + 0.25 * k)
	paint.set_shader_parameter("heat", 0.3 + 0.35 * k)
	glow.light_energy = 2.0 + 1.5 * k
	if k >= 1.0:
		go("fall")
		Sfx.play("spear_fall")

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	_aim((top - dir1 * 0.7).lerp(spot + dir1 * LONG * 0.13, k * k), dir1, LONG, 11.0 + 7.0 * k)
	if k >= 1.0:
		_land()
		go("stand")

func _land() -> void:
	unmark()
	wreath.visible = false
	Sfx.play("spear_land")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.15)
	Bits3D.flash(world, spot + Vector3(0, 1.0, 0), SUN, 7.0, 0.45)
	Bits3D.ring(world, spot + Vector3(0, 0.08, 0), SUN, CATCH * 1.5, 0.45)
	Bits3D.sparks(world, spot + Vector3(0, 0.4, 0), Vector3.UP, Color(1.0, 0.75, 0.4), 26, 9.0)
	Blaze3D.fireball(world, spot + Vector3(0, 0.2, 0), 0.42)
	var back := at_me() - pt
	back = back.normalized() if back.length() > 0.3 else Vector3.BACK
	# the golden leaves of the wreath
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.74, 0.26)
	gold.metallic = 0.4
	gold.roughness = 0.35
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.6, 0.15)
	gold.emission_energy_multiplier = 0.45
	var n := 12 if Bits3D.lite else 30
	for i in n:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0, sin(a))
		_fling(_leaf, gold, pt + o * WIDE + Vector3(0, HOOP * 0.8, 0), o * randf_range(1.5, 4.5) + Vector3(0, randf_range(1.5, 5.0), 0), randf_range(0.4, 0.65))
	# the floor breaks up round it
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.36, 0.25)
	stone.roughness = 0.95
	if not Bits3D.lite and not Polish3D.off():
		stone = Polish3D.cracked(stone, 1.6, 1.4)
	var many := 7 if Bits3D.lite else 12
	for i in many:
		var a := TAU * i / many + randf_range(-0.16, 0.16)
		var o := Vector3(cos(a), 0, sin(a))
		var far := randf_range(0.9, 1.15) if i % 2 == 0 else randf_range(1.55, 1.95)
		var mi := MeshInstance3D.new()
		mi.mesh = _slab
		mi.material_override = stone
		add_child(mi)
		mi.global_position = spot + o * far + Vector3(0, -0.5, 0)
		var size := randf_range(0.8, 1.25) * (1.0 if i % 2 == 0 else 0.75)
		mi.basis = Basis(o.cross(Vector3.UP).normalized(), randf_range(0.35, 0.75)) * Basis(Vector3.UP, a + randf()) * Basis.from_scale(Vector3(size, 0.9, size))
		mi.create_tween().tween_property(mi, "global_position:y", 0.34, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slabs.append(mi)
		Bits3D.dirt(world, spot + o * 1.4, 7, 2.2)
	var spots: Array = []
	for i in 10:
		var a := TAU * i / 10.0 + randf_range(-0.2, 0.2)
		spots.append([Vector3(cos(a), 0, sin(a)) * randf_range(1.9, 2.6), randf_range(0.45, 0.75), randf_range(0.6, 1.1)])
	ground = Blaze3D.lit(self, spot, spots, Vector3(2.2, 0.8, 2.2), 5, 26)
	ground.warm(1.0)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _stand() -> void:
	# it hums in the ground, burns, and burns up
	var hum := sin(clock * 62.0) * 0.045 * exp(-clock * 5.0)
	var go_ := smoothstep(STAND - 0.45, STAND, clock)
	_aim(spot + dir1 * LONG * 0.13 * (1.0 + go_ * 3.0), (dir1 + dir1.cross(Vector3.UP).normalized() * hum).normalized(), LONG * (1.0 - 0.35 * go_), 18.0)
	flame.set_shader_parameter("k", lerpf(0.85, 0.5, minf(1.0, clock * 1.6)) * (1.0 - go_ * 0.9))
	paint.set_shader_parameter("heat", maxf(0.25, 0.8 - clock * 1.2) + go_ * 2.0)
	glow.light_energy = 2.2 * (1.0 - go_)
	ground.warm(1.0 - go_)
	for s: Node3D in slabs:
		s.global_position.y = lerpf(0.34, -0.9, go_) if clock > 0.3 else s.global_position.y
	if go_ >= 1.0:
		spear.visible = false
		ground.warm(0.0)
		go("leave")

func _hoop(grow: float, at: Vector3, heat := 0.0) -> void:
	wreath.global_position = at + Vector3(0, sin(clock * 3.0) * 0.05, 0)
	wreath.rotation.y = atan2(at_me().x - pt.x, at_me().z - pt.z)
	wreath.scale = Vector3.ONE * (1.0 - 0.12 * heat)
	laurel.set_shader_parameter("grow", grow)
	laurel.set_shader_parameter("heat", heat)

func _exit_tree() -> void:
	day(DUSK, 0.0)

# ---- what it is made of

func _make() -> void:
	if _spear == null:
		_spear = _forge()
		_leaf = Tree3D._make_blade()
		_slab = Thunder3D._plate()
	paint = Ships3D._mat("antarah_paint", Storm3D.PAINT)
	flame = Blaze3D.mat("flame", Blaze3D.FLAME)
	laurel = Ships3D._mat("pelias_laurel", LAUREL)
	spear = Node3D.new()
	add_child(spear)
	var b := MeshInstance3D.new()
	b.mesh = _spear
	b.material_override = paint
	spear.add_child(b)
	# tongues along it, blown back to its tail; 1 long like the spear itself
	var n := 12 if Bits3D.lite else 24
	var fire := Blaze3D.many(spear, Blaze3D.tongue(), flame, n)
	fire.custom_aabb = AABB(Vector3(-0.5, -0.3, -0.5), Vector3(1, 2, 1))
	for i in n:
		var t := float(i) / n
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a))
		var up := (Vector3.UP + o * 0.3).normalized()
		var w := lerpf(0.06, 0.05, t) / FAT * 1.35
		var x := up.cross(o).normalized()
		fire.multimesh.set_instance_transform(i, Transform3D(Basis(x * w, up * lerpf(0.2, 0.3, t), x.cross(up) * w), o * 0.014 + Vector3(0, 0.27 + t * 0.66, 0)))
		fire.multimesh.set_instance_custom_data(i, Color(randf(), 0, 0))
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.25)
	glow.omni_range = 6.0
	glow.light_specular = 0.2
	glow.light_energy = 0.0
	add_child(glow)
	# two boughs of laurel that meet in front
	var pairs := 15
	wreath = Blaze3D.many(self, _leaf, laurel, pairs * 2 * 3)
	wreath.custom_aabb = AABB(Vector3.ONE * -2.5, Vector3.ONE * 5.0)
	var k := 0
	for s: float in [-1.0, 1.0]:
		for i in pairs:
			var t := float(i) / pairs
			var a := s * (0.12 + t * (PI - 0.2)) + PI * 0.5 + PI
			var o := Vector3(cos(a), 0, sin(a))
			var on := Vector3(-sin(a), 0, cos(a)) * s
			for j in 3:
				var d: Vector3 = (on + [o * 0.75, -o * 0.75, Vector3.UP * 0.8][j]).normalized()
				var x := d.cross([Vector3.UP, Vector3.UP, o][j]).normalized()
				var long := lerpf(0.62, 0.42, t)
				wreath.multimesh.set_instance_transform(k, Transform3D(Basis(x, d, x.cross(d)) * Basis.from_scale(Vector3.ONE * long), o * WIDE))
				wreath.multimesh.set_instance_custom_data(k, Color(t, 0, 0))
				k += 1

## The spear, 1 long: its point at 0, its butt at +y. Flat cut faces like in the picture.
static func _forge() -> ArrayMesh:
	var bronze := Color(0.93, 0.68, 0.32, 1.0)
	var wood := Color(0.5, 0.36, 0.27, 0.6)
	var red := Color(0.82, 0.13, 0.15, 0.0)
	# how far along, half as wide, half as thick, colour from here on
	var prof := [[0.0, 0.0, 0.0, bronze], [0.07, 0.026, 0.012, bronze], [0.176, 0.038, 0.016, bronze], [0.197, 0.018, 0.013, bronze], [0.222, 0.027, 0.022, bronze],
		[0.237, 0.016, 0.015, bronze], [0.27, 0.019, 0.019, bronze], [0.283, 0.02, 0.02, wood], [0.284, 0.0135, 0.0135, wood], [0.43, 0.0135, 0.0135, red]]
	for i in 7:       # the wound grip
		prof.append([0.431 + 0.025 * i, 0.0175, 0.0175, red])
		prof.append([0.449 + 0.025 * i, 0.0175, 0.0175, red])
		prof.append([0.4525 + 0.025 * i, 0.0145, 0.0145, red])
	prof.append_array([[0.606, 0.0135, 0.0135, wood], [0.893, 0.0135, 0.0135, bronze], [0.894, 0.019, 0.019, bronze], [0.905, 0.019, 0.019, bronze],
		[0.915, 0.013, 0.013, bronze], [0.932, 0.027, 0.027, bronze], [1.0, 0.0, 0.0, bronze]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for s in 8:
			var q := TAU * s / 8.0
			var r := TAU * (s + 1) / 8.0
			Storm3D._quad(st, a[3], Vector3(cos(q) * a[1], a[0], sin(q) * a[2]), Vector3(cos(r) * a[1], a[0], sin(r) * a[2]),
				Vector3(cos(r) * b[1], b[0], sin(r) * b[2]), Vector3(cos(q) * b[1], b[0], sin(q) * b[2]))
	st.generate_normals()
	return st.commit()
