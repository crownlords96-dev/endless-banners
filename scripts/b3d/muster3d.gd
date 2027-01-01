class_name Muster3D
extends Ult3D
## The ultimates of the old commanders. Something huge that belongs to him comes together beside
## him out of its own parts, which fly in round and round among golden ribbons. It draws back,
## goes at the opponent in one straight line, strikes once, and falls apart into the same parts.
## Who it is says what is built ("make" in the ULTS row):
##   "ram"    Philip's ram on four wheels, with the golden lion of Chaeronea for a head
##   "moons"  Osman's shield of crescents, as tall as a house; it turns flat, spins and is thrown
##   "wall"   Pelias' line of armour with nobody in it: three shields, three helmets, five spears
##   "gates"  Wenwu's shield as a gate of two leaves round the opponent, and it slams shut on him
##   "bow"    Arslan's bow, the sign of the Seljuks: it is drawn and looses one arrow like a mast

const CATCH := 2.7
const AIM := 0.34        # whole, it draws back...
const GO := 0.24         # ...and it is there
const STOP := 0.34       # it stands in the blow before it falls apart
const CANT := 0.95       # how far the bow leans over
const GOLD := Color(1.0, 0.76, 0.3)
const FIRE := Color(1.0, 0.36, 0.08)
# a cooler, quieter day, so that gold stands out on the sand
const DUSK := {"back": Color(0.3, 0.4, 0.56), "amb": Color(0.66, 0.74, 0.9), "amb_e": 0.5,
	"fog": Color(0.42, 0.5, 0.62), "sun": Color(1.0, 0.94, 0.86), "sun_e": 0.72, "ring": Color(0.55, 0.64, 0.78)}

# COLOR the paint, alpha 1 = metal. "hot" 1 = a part still made of light
const PAINT := "shader_type spatial;
render_mode cull_disabled;
uniform float hot = 0.0;
uniform float close = 2.0;
varying vec3 p;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	float metal = step(0.9, COLOR.a);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float grain = n(vec2(p.x * 22.0 + p.y * 22.0, p.z * 2.5)) * 0.6 + n(vec2(p.x * 50.0 + p.y * 40.0, p.z * 6.0)) * 0.4;
	c *= mix(0.62 + 0.7 * grain, 0.86 + 0.28 * n(p.xy * 12.0 + p.z * 9.0), metal);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
	ALBEDO = mix(c, vec3(0.95, 0.56, 0.16) * (0.35 + 0.9 * dot(c, vec3(0.5))), hot * 0.85);
	METALLIC = metal * 0.3;
	ROUGHNESS = mix(0.85, 0.36, metal);
	EMISSION = c * 0.14 + vec3(1.0, 0.6, 0.16) * (hot * 0.3 + rim * (0.14 + hot * 1.2));
	float near = smoothstep(close, close * 0.5, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"
# a ribbon of light: a flat tube, UV.y along it; it is there between "tail" and "head"
const RIBBON := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float head = 0.0;
uniform float tail = 0.0;
uniform vec3 a : source_color = vec3(1.0, 0.95, 0.6);
uniform vec3 b : source_color = vec3(1.0, 0.36, 0.08);
void vertex() {
	float k = clamp((UV.y - tail) / max(head - tail, 0.001), 0.0, 1.0);
	float w = UV.y > head || UV.y < tail ? 0.0 : sin(pow(k, 1.7) * 3.1416);
	VERTEX = mix(CUSTOM0.xyz, VERTEX, w);
}
void fragment() {
	float k = clamp((UV.y - tail) / max(head - tail, 0.001), 0.0, 1.0);
	if (UV.y > head || UV.y < tail) discard;
	ALBEDO = mix(b, a, smoothstep(0.25, 0.95, k)) * 1.5;
}"
# the sand under it glows
const SEAL := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
uniform float k = 0.0;
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) discard;
	float turn = 0.5 + 0.5 * sin(atan(q.y, q.x) * 3.0 + r * 9.0 - TIME * 9.0);
	float ring = smoothstep(0.1, 0.0, abs(r - 0.86)) * 0.9 + smoothstep(0.95, 0.2, r) * (0.25 + 0.3 * turn);
	ALBEDO = mix(vec3(1.0, 0.62, 0.18), vec3(1.0, 0.25, 0.04), smoothstep(0.9, 0.2, r)) * ring * k;
}"
# what stands out of a blow, and the streaks behind it: bright at the root, red at the tip
const SPIKE := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float k = 0.0;      // 0..1 its whole life
void vertex() {
	float grow = smoothstep(0.0, 0.22, k);
	float thin = 1.0 - smoothstep(0.35, 1.0, k);
	VERTEX = vec3(VERTEX.x * thin, VERTEX.y * grow + smoothstep(0.3, 1.0, k) * 0.35, VERTEX.z * thin);
}
void fragment() { ALBEDO = mix(vec3(1.0, 0.95, 0.66), mix(vec3(1.0, 0.55, 0.1), vec3(0.75, 0.08, 0.02), UV.y), smoothstep(0.0, 0.55, UV.y + k * 0.4)) * 1.4; }"

static var _kits := {}        # what is built: {make: [[mesh, rest, spin]...]}
static var _spike: ArrayMesh
static var _bands: Array = []

var pt := Vector3.ZERO
var fixed := false
var parts: Array = []         # [node, rest, start angle, when it comes, its paint, spin]
var body: Node3D              # the whole of it
var bands: Array = []         # [node, paint, when]
var seal: MeshInstance3D
var seal_m: ShaderMaterial
var line := Vector3.FORWARD   # its way
var here := Vector3.ZERO      # where it stands while it is built
var reach := 2.4              # from its middle to its front
var rolled := 0.0
var size := 1.0
var dark := 0.0
var mode := "run"           # "run", "spin", "gates" or "bow"
var tip := Vector3.ZERO      # where the string is tied to the bow
var leaves: Array = []        # the two halves of the gate

static func build(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Muster3D:
	var s := Muster3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + AIM + GO + 0.45)
	who.play("guard", 1.0, 0.18)
	Sfx.play("muster_build")
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "aim"]:
		unmark()
		_apart(0.35)
	match phase:
		"come":
			_come(dt)
		"aim":
			var k := clampf(clock / AIM, 0.0, 1.0)
			mark(pt, CATCH, 1.0)
			if mode == "gates":
				_leaf(lerpf(74.0, 97.0, sin(k * PI * 0.5)))
			elif mode == "bow":
				_put(here, 0.0, k)
				_draw_bow(sin(k * PI * 0.5), 0.0)
			else:
				_put(here - line * 0.55 * sin(k * PI * 0.5) * size, -4.0 * k, k)
			_heat(0.55 * k * k)
			if k >= 1.0:
				go("go")
				unmark()
				f.cur = ""
				f.play("heavy", 2.0, 0.05)
				Sfx.play("muster_go")
				if mode != "gates":
					_streaks()
		"go":
			var k := clampf(clock / GO, 0.0, 1.0)
			var from := here - line * 0.55 * size
			var to := _end()
			if mode == "gates":
				_leaf(lerpf(97.0, 9.0, k * k))
			elif mode == "bow":
				_draw_bow(maxf(0.0, 1.0 - k * 5.0), k)
			else:
				_put(from.lerp(to, k * k), 26.0 * k, 1.0)
			_heat(0.55 + 0.35 * k)
			if k >= 1.0:
				_crash()
				go("stop")
		"stop":
			var k := clampf(clock / STOP, 0.0, 1.0)
			if mode == "gates":
				_leaf(9.0 + 7.0 * sin(k * PI) * (1.0 - k))
			elif mode == "bow":
				_draw_bow(0.0, 1.0 + 0.03 * (1.0 - pow(1.0 - k, 3.0)))
			else:
				_put(_end() + line * 0.5 * (1.0 - pow(1.0 - k, 3.0)), 4.0 if mode == "run" else 20.0 * (1.0 - k), 1.0)
			_heat(0.9 * (1.0 - k))
			if k >= 1.0:
				_apart(1.0)
		"leave":
			if clock > 1.6:
				queue_free()
	_glow(dt)
	dark = move_toward(dark, 1.0 if phase != "leave" else 0.0, dt * (1.8 if phase != "leave" else 1.0))
	day(DUSK, dark)

func _exit_tree() -> void:
	day(DUSK, 0.0)

func _end() -> Vector3:
	return pt - line * (reach * size - 0.55)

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
	# it is built at his left hand, far enough back to run
	var way := pt - at_me()
	way = way.normalized() if way.length() > 0.3 else f.forward()
	var left := Vector3.UP.cross(way).normalized()
	var base := at_me() + left * ((1.75 if mode != "bow" else 2.2) if own else (2.5 if mode != "bow" else -2.9)) * size
	line = (pt - base).normalized()
	here = pt - line * maxf(pt.distance_to(base), reach * size + 1.5)
	if mode == "gates":      # its hinge stands behind him for who looks
		line = way if own else -way
		here = pt + line * 1.05 * size
		_leaf(74.0)
	if k < 1.0 or not fixed:
		_put(here, 0.0)
	for p: Array in parts:
		var q := clampf((clock / show_t - float(p[3])) / 0.42, 0.0, 1.0)
		var node: Node3D = p[0]
		node.visible = q > 0.0
		if q <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - q, 2.6)
		var rest: Transform3D = p[1]
		var a: float = float(p[2]) + (1.0 - e) * 5.2
		var far := (1.0 - e) * 3.1
		var at := rest.origin * e + Vector3(cos(a) * far, (1.0 - e) * 1.5 + sin(a * 1.3) * (1.0 - e) * 0.9 + rest.origin.y * (1.0 - e), sin(a) * far)
		node.transform = Transform3D(rest.basis * Basis(Vector3(0.5, 0.8, 0.33).normalized(), (1.0 - e) * 7.0) * Basis.from_scale(Vector3.ONE * lerpf(0.35, 1.0, e)), at)
		var hot := 1.0 - smoothstep(0.55, 1.0, q) * 0.75 - smoothstep(0.0, 0.16, clock / show_t - float(p[3]) - 0.42) * 0.25
		(p[4] as ShaderMaterial).set_shader_parameter("hot", hot)
	if mode == "bow":
		_draw_bow(0.0, 0.0)
	if k >= 1.0 and fixed:
		for p: Array in parts:
			(p[0] as Node3D).visible = true
			(p[0] as Node3D).transform = p[1]
		if mode == "bow":
			_draw_bow(0.0, 0.0)
		go("aim")
		Sfx.play("muster_whole")
		Bits3D.flash(world, here + Vector3(0, 1.5, 0), GOLD, 4.0, 0.3)
		Bits3D.sparks(world, here + Vector3(0, 1.2, 0), Vector3.UP, GOLD, 16, 5.0)

func _put(at: Vector3, roll: float, flat := 0.0) -> void:
	rolled += roll * get_process_delta_time()
	var b := Basis.looking_at(line, Vector3.UP)
	if mode == "spin":       # its face to who looks, then it lies down and turns
		var to := -line if own else line
		var t := flat * deg_to_rad(66.0)
		b = Basis.looking_at(to * cos(t) + Vector3.UP * sin(t), Vector3.UP * cos(t) - to * sin(t)) * Basis(Vector3.BACK, rolled)
		at.y = lerpf(1.75, 1.15, flat) * size
	if mode == "bow":        # it leans over, so that whoever stands behind it sees its curve
		if not own:          # the other sees only the edge of a bow that aims at him: it turns to him late
			var off := 1.05 * (1.0 if phase == "come" else 1.0 - smoothstep(0.45, 1.0, flat))
			b = Basis.looking_at(line * cos(off) + Vector3.UP.cross(line) * sin(off), Vector3.UP)
		b = b * Basis(Vector3.BACK, CANT if own else -0.45)
		at.y = (1.75 if own else 2.05) * size
	body.global_transform = Transform3D(b * Basis.from_scale(Vector3.ONE * size), at)
	for p: Array in parts:
		if bool(p[5]) and phase != "come":
			var rest: Transform3D = p[1]
			(p[0] as Node3D).transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, -rolled), rest.origin)

## Both leaves stand `deg` off the line that runs from the hinge to him.
func _leaf(deg: float) -> void:
	leaves[0].rotation.y = deg_to_rad(deg - 90.0)
	leaves[1].rotation.y = deg_to_rad(90.0 - deg)

## The string comes back by `pull` with the arrow on it; `gone` 0..1 is the arrow's way to him.
func _draw_bow(pull: float, gone: float) -> void:
	var back := 1.05 * pull
	leaves[0].scale = Vector3(1.0, 1.0 - 0.08 * pull, 1.0)
	var nock := Vector3(0, 0, 0.2 + back)
	var way := _end() - here
	var from := body.global_transform * nock
	var to := here + way * gone
	to.y = lerpf(from.y, 1.15 * size, clampf(gone, 0.0, 1.0))
	if gone <= 0.0:
		to = from
	leaves[1].global_transform = Transform3D(body.global_basis, to)
	for i in 2:
		var p: Array = parts[parts.size() - 1 - i]
		var t := Vector3(0, tip.y * (1.0 if i == 0 else -1.0), tip.z)
		var d := Vector3(0, 0, nock.z) - t
		var y := d.normalized()
		var x := Vector3.RIGHT
		var k := 1.0 if phase != "come" else smoothstep(float(p[3]), float(p[3]) + 0.3, clock / show_t)
		(p[0] as Node3D).transform = Transform3D(Basis(x, y * d.length() * k, x.cross(y)), t)

func _heat(k: float) -> void:
	for p: Array in parts:
		(p[4] as ShaderMaterial).set_shader_parameter("hot", k)

func _glow(_dt: float) -> void:
	var t := clock / show_t if phase == "come" else (1.0 + clock if phase in ["aim"] else 9.0)
	for b: Array in bands:
		var node: MeshInstance3D = b[0]
		var s := (t - float(b[2])) / 0.62
		node.visible = s > 0.0 and s < 1.6
		if node.visible:
			node.global_position = here
			node.rotation.y = float(b[3]) + t * 2.4
			(b[1] as ShaderMaterial).set_shader_parameter("head", minf(1.0, s * 1.15))
			(b[1] as ShaderMaterial).set_shader_parameter("tail", clampf(s * 1.15 - 0.5, 0.0, 1.0))
	var g := 0.0
	if phase == "come":
		g = smoothstep(0.0, 0.25, clock / show_t)
	elif phase == "aim":
		g = 1.0
	elif phase == "go":
		g = 1.0 - clampf(clock / 0.3, 0.0, 1.0)
	seal.visible = g > 0.0
	seal.global_position = Vector3(here.x, 0.05, here.z)
	seal_m.set_shader_parameter("k", g)

func _spikes_at(at: Vector3, on: Vector3, n: int, wide: float, long: Vector2, fat: float, t: float) -> void:
	var m := Ships3D._mat("muster_spike", SPIKE)
	var all: Array = []
	on = on.normalized()
	var side := on.cross(line.cross(Vector3.UP)).normalized()
	var up := side.cross(on).normalized()
	for i in n:
		var a := TAU * (i + randf() * 0.5) / n
		var w := wide * (0.55 if i % 2 == 0 else 1.0)
		var d := (on * cos(w) + (side * cos(a) + up * sin(a)) * sin(w)).normalized()
		if at.y + d.y * long.y < 0.1:
			d.y = absf(d.y) * 0.4
			d = d.normalized()
		var x := d.cross(Vector3(0.3, 0.9, 0.2)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = _spike
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		var l := randf_range(long.x, long.y)
		mi.global_transform = Transform3D(Basis(x * fat, d * l, x.cross(d) * fat), at)
		all.append(mi)
	var tw: Tween = (all[0] as Node).create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("k", k), 0.0, 1.0, t)
	tw.tween_callback(func():
		for mi: Node in all:
			mi.queue_free())

## Long thin lights behind it, as long as its way.
func _streaks() -> void:
	var m := Ships3D._mat("muster_spike", SPIKE)
	var long := here.distance_to(_end()) + 1.6
	var side := line.cross(Vector3.UP)
	var all: Array = []
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = _spike
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		var at := _end() + side * (float(i % 3) - 1.0) * 0.62 * size + Vector3(0, 0.25 + 0.62 * (i / 3) + randf() * 0.2, 0) * size
		var fat := randf_range(0.05, 0.11)
		mi.global_transform = Transform3D(Basis(side * fat, -line * long * randf_range(0.6, 1.0), side.cross(-line) * fat), at)
		all.append(mi)
	var tw: Tween = (all[0] as Node).create_tween()
	tw.tween_interval(GO * 0.5)
	tw.tween_method(func(k: float): m.set_shader_parameter("k", k), 0.0, 1.0, 0.75)
	tw.tween_callback(func():
		for mi: Node in all:
			mi.queue_free())

func _crash() -> void:
	var at := pt + Vector3(0, 1.15 * size, 0) - line * (0.3 if mode != "gates" else 1.0)
	Sfx.play("muster_hit")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.15)
	Bits3D.flash(world, at, GOLD, 7.0, 0.35)
	if own:
		_spikes_at(at, line * 0.5 + Vector3.UP * 0.85, 20 if not Bits3D.lite else 11, 1.25, Vector2(2.2, 4.6), 0.55, 0.55)
	else:      # not into his eyes
		_spikes_at(at - line * 0.6, Vector3.UP, 15 if not Bits3D.lite else 9, 1.1, Vector2(1.6, 3.0), 0.36, 0.5)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), GOLD, CATCH * 1.4, 0.45)
	Bits3D.sparks(world, at, line + Vector3.UP * 0.5, GOLD, 26, 9.0)
	for i in 4:
		Bits3D.dirt(world, pt + line * (0.5 + i * 0.5), 9, 1.4)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## It falls into the parts it was made of.
func _apart(power: float) -> void:
	go("leave")
	Sfx.play("muster_apart")
	for p: Array in parts:
		var node: Node3D = p[0]
		if not node.visible:
			continue
		var mi := node as MeshInstance3D
		var v := (line * (randf_range(1.0, 3.4) if own else randf_range(-2.4, -0.4)) + Vector3(randf_range(-2.2, 2.2), randf_range(2.6, 5.6), randf_range(-2.2, 2.2))) * power
		v.y = maxf(v.y, 1.0)
		var at := mi.global_position
		var s := mi.global_basis.get_scale().x
		(p[4] as ShaderMaterial).set_shader_parameter("hot", 0.0)
		_fling(mi.mesh, p[4], at, v, s)
		mi.visible = false
	var chip := Peaks3D._rock(0.3, 0.1, 0.07, 9, true)
	var wood := StandardMaterial3D.new()   # what it was made of: steel, bronze or wood
	wood.albedo_color = {"moons": Color(0.62, 0.66, 0.72), "wall": Color(0.72, 0.47, 0.2)}.get(String(u["make"]), Color(0.36, 0.21, 0.11))
	for i in 6 if Bits3D.lite or not own else 14:
		_fling(chip, wood, body.global_position + Vector3(randf_range(-0.7, 0.7), randf_range(0.4, 1.8), randf_range(-0.7, 0.7)), (line * randf_range(0.5, 4.0) * (1.0 if own else -0.7) + Vector3(randf_range(-3, 3), randf_range(2.5, 6.0), randf_range(-3, 3))) * power, randf_range(0.5, 1.1))

# ---- what it is made of

func _make() -> void:
	var what := String(u["make"])
	if not _kits.has(what):
		_kits[what] = Kit3D.make(what)
	if _spike == null:
		_spike = _thorn()
		for i in 3:
			_bands.append(_band(1.9 + 0.35 * i, 0.5 + 0.55 * i, 1.0 if i % 2 == 0 else -1.0))
	var kit: Dictionary = _kits[what]
	reach = float(kit["reach"])
	size = float(kit["size"]) * (1.12 if own else 1.0)
	mode = String(kit.get("mode", "run"))
	if mode == "bow" and not own:
		size *= 1.2
	tip = kit.get("tip", Vector3.ZERO)
	body = Node3D.new()
	add_child(body)
	for i in 2:
		var leaf := Node3D.new()
		body.add_child(leaf)
		leaves.append(leaf)
	var all: Array = kit["parts"]
	for i in all.size():
		var mi := MeshInstance3D.new()
		mi.mesh = all[i][0]
		var m := Ships3D._mat("muster_paint", PAINT)
		m.set_shader_parameter("close", 2.0 if own else 3.4)
		mi.material_override = m
		mi.visible = false
		(leaves[int(all[i][3])] if all[i].size() > 3 else body).add_child(mi)
		parts.append([mi, all[i][1], TAU * i * 0.381, 0.52 * i / all.size(), m, all[i][2]])
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _bands[i]
		var m := Ships3D._mat("muster_ribbon", RIBBON)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		bands.append([mi, m, 0.04 + 0.22 * i, TAU * i / 3.0])
	seal = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 5.4 * size
	seal.mesh = q
	seal_m = Ships3D._mat("muster_seal", SEAL)
	seal.material_override = seal_m
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seal)

## Four flat sides, 1 long, up +y; UV.y along it.
static func _thorn() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, 0.16], [0.3, 0.5], [1.0, 0.0]]
	for i in 2:
		for s in 5:
			var a := TAU * s / 5.0
			var b := TAU * (s + 1) / 5.0
			var q := [[a, i], [b, i], [b, i + 1], [a, i], [b, i + 1], [a, i + 1]]
			for v: Array in q:
				var r: Array = rows[v[1]]
				st.set_uv(Vector2(0, r[0]))
				st.add_vertex(Vector3(cos(float(v[0])) * float(r[1]), r[0], sin(float(v[0])) * float(r[1])))
	return st.commit()

## One and a half turns round, rising; flat like a belt but with a body.
static func _band(rad: float, high: float, way: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var n := 54
	var last: Array = []
	for i in n + 1:
		var t := float(i) / n
		var a := way * TAU * 1.5 * t
		var mid := Vector3(cos(a) * rad, high + 0.9 * t + 0.35 * sin(a * 2.0), sin(a) * rad)
		var out := Vector3(cos(a), 0, sin(a))
		var ring := [mid + Vector3(0, 0.17, 0), mid + out * 0.045, mid - Vector3(0, 0.17, 0), mid - out * 0.045, mid + Vector3(0, 0.17, 0)]
		if i > 0:
			for s in 4:
				var q := [[last[0][s], 0], [ring[s], 1], [ring[s + 1], 1], [last[0][s], 0], [ring[s + 1], 1], [last[0][s + 1], 0]]
				for v: Array in q:
					var now := int(v[1]) == 1
					var c: Vector3 = mid if now else last[1]
					st.set_custom(0, Color(c.x, c.y, c.z))
					st.set_uv(Vector2(0, t if now else t - 1.0 / n))
					st.add_vertex(v[0])
		last = [ring, mid]
	return st.commit()
