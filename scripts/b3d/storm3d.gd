class_name Storm3D
extends Ult3D
## Antarah's ultimate, "Arrow Storm": three great arrows leave his side, climb and wheel over
## the opponent, turn their heads down, wind round each other into ONE arrow as tall as a
## tower, and that one comes down. The arrow is the one Yahya drew for him: steel head, brown
## shaft, rope, torn red feathers.

const CATCH := 2.7
const JOIN := 0.6       # the three wind into one...
const DRAW := 0.34      # ...it is drawn back like on a string...
const FALL := 0.2       # ...and comes down
const STAND := 1.5      # it stands in the ground
const HIGH := 2.3       # the heads over the ground while they wheel
const SMALL := 3.3      # metres, one of the three
const GREAT := 7.0      # and the one
const FAT := 1.75         # thicker than a real arrow: it has to be seen on a phone
const RED := Color(1.0, 0.2, 0.14)
const DUSK := {"back": Color(0.05, 0.06, 0.13), "amb": Color(0.52, 0.6, 0.82), "amb_e": 0.42,
	"fog": Color(0.16, 0.18, 0.3), "sun": Color(0.78, 0.86, 1.0), "sun_e": 0.62, "ring": Color(0.2, 0.23, 0.4)}

# COLOR is the paint, its alpha says steel (1), wood (0.6), rope (0.3), feather (0)
const PAINT := "shader_type spatial;
render_mode cull_disabled;
uniform float heat = 0.0;
varying vec3 p;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	float steel = step(0.9, COLOR.a);
	float wood = step(0.5, COLOR.a) - steel;
	float a = atan(p.z, p.x);
	float grain = n(vec2(a * 5.0, p.y * 9.0)) * 0.6 + n(vec2(a * 13.0, p.y * 30.0)) * 0.4;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	c *= mix(1.0, 0.55 + 0.9 * grain, wood);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	ALBEDO = c;
	METALLIC = steel * 0.35;
	ROUGHNESS = mix(0.85, 0.3, steel);
	EMISSION = c * 0.24 + vec3(1.0, 0.2, 0.08) * (rim * (0.25 + 1.3 * heat) + heat * 0.16)
		+ vec3(1.0, 0.45, 0.16) * wood * heat * smoothstep(0.62, 0.8, grain) * 1.6;
}"

static var _one: ArrayMesh
static var _tri: ArrayMesh
static var _tail: ArrayMesh
static var _slab: ArrayMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var three: Array = []
var tails: Array = []
var tail_m: StandardMaterial3D
var paint: ShaderMaterial
var hot: ShaderMaterial
var great: Node3D
var spot := Vector3.ZERO      # where the great one goes into the ground
var lean := Basis.IDENTITY
var flown := 0
var slabs: Array = []
var turn0 := 0.0

static func loose(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Storm3D:
	var s := Storm3D.new()
	s.tint = RED
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.turn0 = who.holder.global_rotation.y
	s.paint = Ships3D._mat("antarah_paint", PAINT)
	s.hot = Ships3D._mat("antarah_paint", PAINT)
	s._make()
	who.cast(s.show_t + JOIN + DRAW + FALL + 0.3)
	who.play("guard", 1.0, 0.18)
	return s

func _make() -> void:
	if _one == null:
		_one = _arrow(false)
		_tri = _arrow(true)
		_tail = _streak()
		_slab = Thunder3D._plate()
	tail_m = StandardMaterial3D.new()
	tail_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail_m.albedo_color = Color(0.86, 0.1, 0.08)
	for i in 3:
		var a := MeshInstance3D.new()
		a.mesh = _one
		a.material_override = paint
		a.visible = false
		add_child(a)
		three.append(a)
		var t := MeshInstance3D.new()
		t.mesh = _tail
		t.material_override = tail_m
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(t)
		tails.append(t)
	great = Node3D.new()
	great.visible = false
	add_child(great)
	var g := MeshInstance3D.new()
	g.mesh = _tri
	g.material_override = hot
	great.add_child(g)

# ---- the arrow, 1 long: its point at 0, its feathers at +y

static func _quad(st: SurfaceTool, c: Color, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	st.set_color(c)
	for v: Vector3 in [a, b, d, a, d, e]:
		st.add_vertex(v)

## A rod along `path` (Callable t -> Vector3), `r` thick, with `n` sides.
static func _rod(st: SurfaceTool, c: Color, path: Callable, r: float, steps: int, n: int) -> void:
	var last: Array = []
	for i in steps + 1:
		var t := float(i) / steps
		var at: Vector3 = path.call(t)
		var on: Vector3 = ((path.call(minf(1.0, t + 0.01)) as Vector3) - (path.call(maxf(0.0, t - 0.01)) as Vector3)).normalized()
		var side := on.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var up := side.cross(on)
		var ring: Array = []
		for s in n + 1:
			var a := TAU * s / n
			ring.append(at + (side * cos(a) + up * sin(a)) * r)
		if i > 0:
			for s in n:
				_quad(st, c, last[s], ring[s], ring[s + 1], last[s + 1])
		last = ring

static func _arrow(tri: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var steel := Color(0.72, 0.76, 0.82, 1.0)
	var edge := Color(0.9, 0.93, 0.97, 1.0)
	var wood := Color(0.66, 0.4, 0.24, 0.6)
	var cord := Color(0.78, 0.62, 0.36, 0.3)
	var red := Color(0.95, 0.15, 0.13, 0.0)
	var deep := Color(0.74, 0.08, 0.1, 0.0)
	# the head: a leaf of four blades with a ridge on each, and its socket
	var fat := 1.35 if tri else 1.25
	for i in 4:
		var a := PI * 0.5 * i
		var b := a + PI * 0.25
		var o := Vector3(cos(a), 0, sin(a))
		var o2 := Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5))
		var mid := Vector3(cos(b), 0, sin(b))
		var w := 0.046 * fat if i % 2 == 0 else 0.026 * fat
		var w2 := 0.026 * fat if i % 2 == 0 else 0.046 * fat
		var tip := Vector3.ZERO
		var wide := Vector3(0, 0.125, 0)
		var neck := Vector3(0, 0.158, 0)
		_quad(st, steel, tip, wide + o * w, wide + mid * 0.017 * fat, tip)
		_quad(st, edge, tip, wide + mid * 0.017 * fat, wide + o2 * w2, tip)
		_quad(st, edge, wide + o * w, neck + o * 0.016 * fat, neck + mid * 0.016 * fat, wide + mid * 0.017 * fat)
		_quad(st, steel, wide + mid * 0.017 * fat, neck + mid * 0.016 * fat, neck + o2 * 0.016 * fat, wide + o2 * w2)
	var r := 0.0145 if not tri else 0.0135
	_rod(st, steel, func(t: float) -> Vector3: return Vector3(0, 0.15 + 0.035 * t, 0), 0.018 * fat, 1, 8)
	# the shaft; in the great one three shafts are wound round each other
	if tri:
		for i in 3:
			var ph := TAU * i / 3.0
			_rod(st, wood, func(t: float) -> Vector3:
				var w := ph + t * TAU * 1.6
				var out := 0.0155 * smoothstep(0.0, 0.06, t) * smoothstep(1.0, 0.94, t) + 0.002
				return Vector3(cos(w) * out, 0.17 + 0.82 * t, sin(w) * out), r, 40, 7)
	else:
		_rod(st, wood, func(t: float) -> Vector3: return Vector3(0, 0.17 + 0.82 * t, 0), r, 1, 8)
	# the rope: under the head, over and under the feathers
	var thick := 0.026 if tri else 0.0165
	for band: Array in [[0.187, 0.235, 5.0], [0.752, 0.782, 3.5], [0.952, 0.972, 2.5]]:
		_rod(st, cord, func(t: float) -> Vector3:
			var w := t * TAU * float(band[2])
			return Vector3(cos(w) * thick, lerpf(band[0], band[1], t), sin(w) * thick), 0.0042, int(float(band[2]) * 9.0), 4)
	# four feathers of five torn barbs each, thick in the middle
	for i in 4:
		var a := PI * 0.5 * i + PI * 0.25
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		for j in 5:
			var y0 := 0.79 + 0.031 * j
			var y1 := y0 + 0.0285
			var out: float = [0.045, 0.058, 0.064, 0.068, 0.072][j]
			var drop := 0.032           # the barb points back
			var in0 := o * 0.01 + Vector3(0, y0, 0)
			var in1 := o * 0.01 + Vector3(0, y1, 0)
			var out0 := o * out * 0.9 + Vector3(0, y0 + drop * (0.6 if j > 0 else 1.0), 0)
			var out1 := o * out + Vector3(0, y1 + drop, 0)
			for s: float in [1.0, -1.0]:
				var t := side * 0.0036 * s
				_quad(st, red if (j + int(s > 0.0)) % 2 == 0 else deep, in0 + t, out0 + t * 0.3, out1 + t * 0.3, in1 + t)
			var t2 := side * 0.0036
			_quad(st, deep, in1 + t2, out1 + t2 * 0.3, out1 - t2 * 0.3, in1 - t2)
			_quad(st, deep, in0 + t2, in0 - t2, out0 - t2 * 0.3, out0 + t2 * 0.3)
	st.generate_normals()
	return st.commit()

## The streak behind a flying arrow: three solid needles.
static func _streak() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := TAU * i / 3.0
		var o := Vector3(cos(a), 0, sin(a)) * 0.055
		var y := 0.99 + 0.05 * i
		for s in 4:
			var p := o + Vector3(cos(PI * 0.5 * s), 0, sin(PI * 0.5 * s)) * 0.0085 + Vector3(0, y + 0.12, 0)
			var q := o + Vector3(cos(PI * 0.5 * (s + 1)), 0, sin(PI * 0.5 * (s + 1))) * 0.0085 + Vector3(0, y + 0.12, 0)
			for v: Vector3 in [o + Vector3(0, y, 0), p, q, p, o + Vector3(0, y + 0.62 + 0.14 * i, 0), q]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# ---- the flight

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "join", "draw", "fall"]:
		unmark()
		for a: Node3D in three:
			a.visible = false
		great.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"join":
			_join()
		"draw":
			_draw_back()
		"fall":
			_fall()
		"stand":
			_stand()
		"leave":
			if clock > 0.8:
				queue_free()
	if phase != "leave" and not (phase == "stand" and clock > 0.8):
		dark = move_toward(dark, 1.0, dt * 1.6)
	else:
		dark = move_toward(dark, 0.0, dt * 1.3)
	day(DUSK, dark)

## Where arrow `i` is when its flight is `k` done: out of his side, up in a wide bow, and into
## the ring over the opponent.
func _way(i: int, k: float) -> Vector3:
	var from := at_me() + Vector3(0, 1.3, 0) + Vector3((i - 1) * 0.5, 0, 0).rotated(Vector3.UP, turn0)
	var w := turn0 + TAU * i / 3.0 + 4.6 * k
	var goal := pt + Vector3(cos(w) * 1.35, HIGH, sin(w) * 1.35)
	var e := k * k * (3.0 - 2.0 * k)
	var at := from.lerp(goal, e)
	return at + Vector3(0, sin(PI * k) * 3.0, 0)

func _aim(a: Node3D, at: Vector3, dir: Vector3, size: float, roll := 0.0) -> void:
	var y := -dir.normalized()
	var x := y.cross(Vector3(0.05, 0.02, 1.0)).normalized()
	a.global_transform = Transform3D(Basis(x, y, x.cross(y)).rotated(y, roll) * Basis.from_scale(Vector3(FAT, 1, FAT) * size), at)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.6:
			var to := settle(pt, clock - show_t * 0.6)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	for i in 3:
		var t := clampf((k - 0.1 * i) / 0.78, 0.0, 1.0)
		if t <= 0.0:
			continue
		var a: Node3D = three[i]
		if flown <= i:
			flown = i + 1
			a.visible = true
			Sfx.play("storm_shot")
			f.cur = ""
			f.play("strike", 1.8, 0.05)
			Bits3D.sparks(world, _way(i, 0.0), Vector3.UP, Color(1.0, 0.5, 0.35), 8, 4.0)
		var dir := (_way(i, minf(1.0, t + 0.02)) - _way(i, t - 0.02)).normalized()
		dir = dir.lerp(Vector3.DOWN, smoothstep(0.62, 0.97, t))
		_aim(a, _way(i, t), dir, SMALL * lerpf(0.55, 1.0, minf(1.0, t * 3.0)), t * 9.0)
		(tails[i] as Node3D).scale = Vector3(1, clampf(1.4 * sin(PI * t), 0.01, 1.0), 1)
	if k >= 1.0 and fixed:
		go("join")
		Sfx.play("storm_wind")

## Faster and faster round one middle, closer and closer, and there is one.
func _join() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / JOIN, 0.0, 1.0)
	paint.set_shader_parameter("heat", k)
	for i in 3:
		var w := turn0 + TAU * i / 3.0 + 4.6 + 11.0 * k * k + 1.4 * k
		var r := 1.35 * (1.0 - k * k)
		var at := pt + Vector3(cos(w) * r, HIGH + 0.3 * k, sin(w) * r)
		# they lean into the turn, like strands of one rope
		var dir := Vector3.DOWN + Vector3(sin(w), 0, -cos(w)) * 0.75 * sin(PI * k)
		_aim(three[i], at, dir, SMALL * lerpf(1.0, 1.5, k), 9.0 + 8.0 * k)
		(tails[i] as Node3D).scale = Vector3.ONE * 0.01
	if k >= 1.0:
		go("draw")
		for a: Node3D in three:
			a.visible = false
		great.visible = true
		var away := pt - at_me()
		away.y = 0
		away = away.normalized() if away.length() > 0.3 else Vector3.FORWARD
		# its head goes in close behind him, the feathers lean back to the archer's side a little
		spot = pt + away * 0.95 + away.cross(Vector3.UP) * 0.55
		var dir := (Vector3.DOWN + away * 0.2 - away.cross(Vector3.UP) * 0.1).normalized()
		_aim(great, spot, dir, 1.0)
		lean = great.global_basis.orthonormalized()
		_great(HIGH * 0.9, SMALL * 1.5, 0.0)
		Bits3D.flash(world, pt + Vector3(0, HIGH + 1.6, 0), RED, 7.0, 0.35)
		Bits3D.ring(world, pt + Vector3(0, HIGH + 1.2, 0), RED, 3.2, 0.3)
		Bits3D.sparks(world, pt + Vector3(0, HIGH + 1.2, 0), Vector3.UP, Color(1.0, 0.6, 0.4), 20, 7.0)
		Sfx.play("storm_one")

func _draw_back() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / DRAW, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	hot.set_shader_parameter("heat", 1.0)
	_great(HIGH * 0.9 + 1.3 * e, lerpf(SMALL * 1.5, GREAT, e), 4.0 * k)
	if k >= 1.0:
		go("fall")
		f.cur = ""
		f.play("heavy", 1.8, 0.05)
		Sfx.play("storm_fall")

func _great(up: float, size: float, roll: float) -> void:
	great.global_transform = Transform3D(lean.rotated(lean.y, roll) * Basis.from_scale(Vector3(FAT, 1, FAT) * size), spot + lean.y * up)

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	_great(lerpf(HIGH * 0.9 + 1.3, -GREAT * 0.13, k * k), GREAT, 4.0 + 9.0 * k)
	if k >= 1.0:
		_land()
		go("stand")

func _land() -> void:
	unmark()
	Sfx.play("storm_land")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.1)
	Bits3D.flash(world, spot + Vector3(0, 0.8, 0), RED, 9.0, 0.45)
	Bits3D.ring(world, spot + Vector3(0, 0.08, 0), RED, CATCH * 1.5, 0.45)
	Bits3D.sparks(world, spot + Vector3(0, 0.3, 0), Vector3.UP, Color(1.0, 0.7, 0.45), 28, 9.0)
	# the floor breaks up round it like a crater
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.56, 0.43, 0.29)
	stone.roughness = 0.95
	if not Bits3D.lite and not Polish3D.off():
		stone = Polish3D.cracked(stone, 1.6, 1.4)
	var many := 8 if Bits3D.lite else 13
	for i in many:
		var a := TAU * i / many + randf_range(-0.14, 0.14)
		var o := Vector3(cos(a), 0, sin(a))
		var far := randf_range(0.95, 1.2) if i % 2 == 0 else randf_range(1.6, 2.0)
		var mi := MeshInstance3D.new()
		mi.mesh = _slab
		mi.material_override = stone
		add_child(mi)
		var big := randf_range(1.0, 1.45) * (0.85 if i % 2 == 0 else 1.1)
		mi.scale = Vector3(big, big * 1.5, big)
		mi.global_position = spot + o * far + Vector3(0, -0.5, 0)
		mi.rotation = Vector3(o.z * 0.2, randf() * TAU, -o.x * 0.2)
		slabs.append([mi, mi.global_position, randf_range(0.55, 0.9), o.cross(Vector3.UP).normalized() * -randf_range(0.45, 0.8), mi.basis, i * 0.006])
		if i % 2 == 0:
			_fling(_slab, stone, spot + o * 0.6 + Vector3(0, 0.3, 0), o * randf_range(2.0, 5.0) + Vector3(0, randf_range(3.5, 7.0), 0), randf_range(0.2, 0.45))
	for i in 5:
		var a := TAU * i / 5.0
		Bits3D.dirt(world, spot + Vector3(cos(a), 0.05, sin(a)) * 0.9, 12, 2.3)
	Bits3D.feathers(world, spot + Vector3(0, GREAT * 0.75, 0), Color(0.85, 0.13, 0.13), 14)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## It trembles in the ground, cools, and sinks away with the broken floor.
func _stand() -> void:
	var t := clock
	hot.set_shader_parameter("heat", maxf(0.0, 1.0 - t * 1.3))
	var sink := smoothstep(STAND - 0.5, STAND, t)
	var shiver := 0.055 * exp(-t * 4.2) * sin(t * 62.0)
	var b := Basis(Vector3(0, 0, 1).rotated(Vector3.UP, turn0), shiver) * lean
	great.global_transform = Transform3D(b.rotated(b.y, 13.0) * Basis.from_scale(Vector3(FAT, 1, FAT) * GREAT), spot - lean.y * (GREAT * 0.13 + sink * GREAT * 1.05))
	for s: Array in slabs:
		var mi: MeshInstance3D = s[0]
		var k := clampf((t - float(s[5])) / 0.13, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 2.0)
		mi.global_position = (s[1] as Vector3) + Vector3(0, float(s[2]) * k - sink * 1.1, 0)
		mi.basis = Basis((s[3] as Vector3).normalized(), (s[3] as Vector3).length() * k) * (s[4] as Basis)
	if t >= STAND:
		great.visible = false
		for s: Array in slabs:
			(s[0] as Node3D).visible = false
		go("leave")

func _exit_tree() -> void:
	day(DUSK, 0.0)
