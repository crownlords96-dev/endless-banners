class_name Duels3D
extends Ult3D
## Musashi's ultimate, "Two Heavens": the shades of the men he was in his sixty duels stand up
## round the opponent and cross him one after the other; every cut stays hanging in the air.
## Each shade that has struck burns up into one giant of him, who grows out of the sand while
## the arena goes dark. Everything is still for a moment, then the giant brings both swords
## down in a cross and all the cuts break at once. The ring shows the place: leave it, or be
## in the air. The giant always stands across from whoever is watching, on either phone.

const HIT := 2.3
const HIT_BIG := 3.3         # the giant's cross reaches further; the ring grows to say so
const FAR := 4.3             # metres from the middle where a shade stands
const SHADES := 6
const EVERY := 0.25          # between two shades
const DASH := 0.26           # one shade from side to side
const HUSH := 0.42           # dark and still before the blow
const FLY := 0.22            # the crescents on their way
const BLOW := 0.62           # seconds into his heavy blow when the swords are down
const TALL := 3.7            # the giant, times a man, for his own player
const TALL_FAR := 3.4        # for the one who is hit, who stands closer to him
const AWAY := 6.2            # the giant from the middle of the ring
# what the dark does to the arena
const DUSK := {"back": Color(0.035, 0.01, 0.02), "amb": Color(0.72, 0.42, 0.5), "amb_e": 0.26,
	"fog": Color(0.13, 0.03, 0.055), "sun": Color(1.0, 0.6, 0.64), "sun_e": 0.3, "ring": Color(0.17, 0.05, 0.075)}
const CRIMSON := Color(0.95, 0.1, 0.2)
const INK := Color(0.06, 0.03, 0.05)
const STEEL := Color(0.9, 0.93, 1.0)

const SHADE := "shader_type spatial;
render_mode cull_back;
uniform vec3 ink : source_color = vec3(0.03, 0.012, 0.022);
uniform vec3 edge : source_color = vec3(0.95, 0.08, 0.16);
uniform float gone = 1.0;     // 1 not there, 0 whole
uniform float steel = 0.0;
uniform float feet = 0.0;
uniform float tall = 1.0;
uniform float glow = 1.0;
uniform float lit = 0.0;
varying vec3 w;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// near a player's own eyes it thins out to nothing
	ivec2 px = ivec2(FRAGCOORD.xy) % 4;
	float grid = float((px.x * 7 + px.y * 5 + px.x * px.y * 3) % 16) / 16.0;
	if (smoothstep(1.2, 3.2, length(VERTEX)) <= grid) discard;
	// it grows out of the sand and burns away from the head down
	float n = n3(w * 7.0 / sqrt(tall)) * 0.6 + (w.y - feet) / tall * 0.28;
	float cut = mix(-0.05, 1.45, 1.0 - gone);
	if (n > cut) discard;
	float brim = smoothstep(cut - 0.12, cut, n) * step(0.02, gone);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = mix(ink, vec3(0.5, 0.52, 0.58), steel);
	ROUGHNESS = mix(0.8, 0.3, steel);
	SPECULAR = 0.2;
	EMISSION = edge * glow * (rim * mix(1.5, 0.7, steel) + brim * 2.5) + vec3(1.0, 0.42, 0.5) * steel * lit * 1.3;
}"

const PETAL := "shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float heat = 0.0;
uniform float t = 0.0;
varying float r0;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	r0 = c.w;
	float a = c.x * 6.2832 + t * (1.1 + c.y * 1.3);
	float r = 1.3 + c.z * 4.2;
	float y = fract(c.w + t * (0.12 + 0.1 * c.y)) * 3.6;
	float s = t * (3.0 + 4.0 * c.y) + c.x * 20.0;
	mat3 ry = mat3(vec3(cos(s), 0.0, -sin(s)), vec3(0.0, 1.0, 0.0), vec3(sin(s), 0.0, cos(s)));
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(s * 0.7), sin(s * 0.7)), vec3(0.0, -sin(s * 0.7), cos(s * 0.7)));
	mat3 m = ry * rx;
	float big = heat * smoothstep(0.0, 0.4, y) * smoothstep(3.6, 2.9, y);
	VERTEX = m * VERTEX * big + vec3(sin(a) * r, y + 0.05, cos(a) * r);
	NORMAL = m * NORMAL;
}
void fragment() {
	vec3 dark = vec3(0.12, 0.012, 0.035);
	vec3 red = vec3(0.62, 0.03, 0.12);
	ALBEDO = mix(dark, red, step(0.55, fract(r0 * 7.0)) * 0.8 + 0.1);
	EMISSION = ALBEDO * 0.55;
	ROUGHNESS = 0.7;
}"

static var _codes := {}

var crew: Array = []         # {"n": holder, "ap", "mats", "dir", "gone", "t", "cut"}
var cuts: Array = []         # [mesh, material, middle, along]
var petals: MultiMeshInstance3D
var petal_m: ShaderMaterial
var moons: Array = []
var pt := Vector3.ZERO
var from := Vector3.ZERO
var dir := Vector3.FORWARD
var fixed := false
var turn := 0.0
var swung := false
var struck := false
var giant: Node3D
var giant_ap: AnimationPlayer
var giant_m: Array = []
var giant_gone := 1.0
var tall := TALL
var giant_at := Vector3.ZERO
var dark := 0.0
var env: Environment
var sun: DirectionalLight3D

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Duels3D:
	var s := Duels3D.new()
	s.tint = CRIMSON
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.dir = who.forward()
	s.turn = atan2(s.dir.x, s.dir.z)
	s._petals()
	s._find_day()
	who.cast(float(def["hit"]) + EVERY * SHADES + 0.55 + HUSH)
	who.play("guard", 1.0, 0.18)
	Sfx.play("gong")
	return s

static func _mat(key: String, code: String) -> ShaderMaterial:
	if not _codes.has(key):
		var sh := Shader.new()
		sh.code = code
		_codes[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _codes[key]
	return m

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder):
		queue_free()
		return
	if ended() and phase in ["come", "duels", "cross"]:
		unmark()
		go("leave")
	# the petals hang still in the hush
	var wind := 2.2 if phase == "duels" else (0.06 if phase == "cross" and clock < HUSH else 1.0)
	petal_m.set_shader_parameter("t", float(petal_m.get_shader_parameter("t")) + dt * wind)
	petal_m.set_shader_parameter("heat", move_toward(float(petal_m.get_shader_parameter("heat")), 0.0 if phase == "leave" else 1.0, dt * 1.8))
	petals.global_position = pt
	match phase:
		"come":
			_come(dt)
		"duels":
			_duels()
		"cross":
			_cross()
		"leave":
			if clock > 1.5:
				queue_free()
	_shades(dt)
	_giant(dt)
	_dusk(dt)

## They stand up one by one while the ring closes (one body a frame at most, for the phone).
func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.82:
			var to := settle(pt, clock - show_t * 0.82)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, HIT, k)
	var many := 4 if Bits3D.lite else SHADES
	if crew.size() < many and clock > 0.05 + crew.size() * show_t * 0.11:
		_shade(crew.size(), many)
	elif crew.size() == many and fixed and giant == null:
		_grow()
	if k >= 1.0 and giant != null:
		go("duels")

func _shade(i: int, many: int) -> void:
	var n := Char3D.build(f.id)
	add_child(n)
	# the first comes from the side, so that the fight stays open to see
	var a := turn + PI * 0.5 + TAU * (float(i) / many) * (1.0 if i % 2 == 0 else -1.0) + 0.26
	var mats := _ink(n)
	var ap: AnimationPlayer = n.get_meta("anim")
	ap.play("guard" if i % 2 == 0 else "idle")
	ap.seek(randf() * 0.5, true)
	var s := {"n": n, "ap": ap, "mats": mats, "dir": Vector3(sin(a), 0, cos(a)), "gone": 1.0, "t": -1.0, "cut": false}
	crew.append(s)
	_place(s, -1.0)
	Bits3D.dirt(world, n.global_position, 7, 1.0)
	Sfx.play("lay_cloth")

## Dresses a copy of him in shadow; gives the materials back.
func _ink(n: Node3D) -> Array:
	var mats: Array = []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := _mat("shade", SHADE)
		var held := false
		for slot in ["weapon", "shield"]:
			if n.has_meta("attach_" + slot) and (n.get_meta("attach_" + slot) as Node).is_ancestor_of(mi):
				held = true
		m.set_shader_parameter("steel", 1.0 if held else 0.0)
		m.set_shader_parameter("gone", 1.0)
		mi.material_override = m
		mats.append(m)
	return mats

## k -1: where he stands; 1: on the other side of the ring.
func _place(s: Dictionary, k: float) -> void:
	var d: Vector3 = s["dir"]
	var p := pt - d * FAR * k
	var flat := Vector2(p.x, p.z).limit_length(13.2)
	(s["n"] as Node3D).global_position = Vector3(flat.x, 0, flat.y)
	(s["n"] as Node3D).rotation.y = atan2(-d.x, -d.z)

func _duels() -> void:
	var i := int(clock / EVERY)
	if i < crew.size() and float(crew[i]["t"]) < 0.0:
		var s: Dictionary = crew[i]
		s["t"] = 0.0
		var ap: AnimationPlayer = s["ap"]
		var clip := "strike" if i % 2 == 0 else "strike2"
		ap.play(clip, 0.05)
		# the blow of the clip falls in the middle of the ring
		var L := ap.get_animation(clip).length
		ap.speed_scale = 2.2
		ap.seek(maxf(0.0, L * 0.4 - DASH * 0.5 * 2.2), true)
		Sfx.play("dodge" if i % 2 == 0 else "swing")
	if clock > EVERY * crew.size() + DASH * 0.5:
		go("cross")
		from = at_me()
		dir = pt - from
		dir = dir.normalized() if dir.length() > 0.3 else f.forward()
		f.cur = ""
		f.play("heavy", 0.75, 0.15)
		Sfx.play("draw")

func _shades(dt: float) -> void:
	for s: Dictionary in crew:
		if not is_instance_valid(s["n"]):
			continue
		if float(s["t"]) >= 0.0:
			s["t"] = float(s["t"]) + dt
			var k := clampf(float(s["t"]) / DASH, 0.0, 1.0)
			_place(s, lerpf(-1.0, 1.0, k))
			if k >= 0.5 and not s["cut"]:
				s["cut"] = true
				_one_cut(s["dir"])
			if k >= 1.0:
				s["gone"] = move_toward(float(s["gone"]), 1.0, dt * 2.6)
				if float(s["gone"]) >= 1.0:
					(s["n"] as Node3D).queue_free()
		elif phase == "leave":
			s["gone"] = move_toward(float(s["gone"]), 1.0, dt * 2.6)
		else:
			s["gone"] = move_toward(float(s["gone"]), 0.0, dt * 3.4)
			_place(s, -1.0)
		for m: ShaderMaterial in s["mats"]:
			m.set_shader_parameter("gone", s["gone"])

## A shade crossed the middle: its cut hangs there, a thin solid blade of light.
func _one_cut(d: Vector3) -> void:
	var at := pt + Vector3(0, 1.0 + 0.16 * (cuts.size() % 4), 0)
	var tilt := (0.3 if cuts.size() % 2 == 0 else -0.34)
	var along := (d + Vector3.UP * tilt).normalized()
	var m := Bits3D._hot_mat(STEEL, CRIMSON, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _needle()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at
	mi.global_basis = Basis(Quaternion(Vector3.UP, along))
	mi.scale = Vector3(1, 0.05, 1)
	mi.create_tween().tween_property(mi, "scale", Vector3.ONE, 0.07)
	cuts.append([mi, m, at, along])
	Bits3D.sparks(world, at, along, CRIMSON, 10, 7.0)
	war.shake = maxf(war.shake, 0.18)
	Sfx.play("hit_sword")
	war._volley_hits(f, pt, HIT, float(u["cut"]))

## A long thin four-sided blade, sharp at both ends.
static func _needle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 2.9, 0)
	var side := [Vector3(0.075, 0, 0), Vector3(0, 0, 0.03), Vector3(-0.075, 0, 0), Vector3(0, 0, -0.03)]
	for i in 4:
		var q: Vector3 = side[i]
		var r: Vector3 = side[(i + 1) % 4]
		for v: Vector3 in [tip, r, q, -tip, q, r]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _cross() -> void:
	if not struck:
		mark(pt, lerpf(HIT, HIT_BIG, minf(1.0, clock / HUSH)), 1.0)
	if not swung and clock > HUSH:
		swung = true
		_moons()
		Sfx.play("swing_heavy")
	if swung and not struck:
		var k := clampf((clock - HUSH) / FLY, 0.0, 1.0)
		var go_to := pt - giant_at
		go_to.y = 0.0
		var d := go_to.normalized()
		var at := (giant_at + Vector3(0, 3.6, 0)).lerp(pt + Vector3(0, 1.7, 0), k)
		for i in moons.size():
			var mi: MeshInstance3D = moons[i]
			mi.global_position = at - d * 2.6
			mi.basis = Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.BACK, 0.85 if i == 0 else -0.85) * Basis(Vector3.RIGHT, lerpf(-0.5, 0.25, k))
			mi.scale = Vector3.ONE * lerpf(0.5, 1.0, minf(1.0, k * 1.6))
		if k >= 1.0:
			struck = true
			_strike()
	if clock > HUSH + FLY + 0.12:
		go("leave")

func _moons() -> void:
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _moon(5.0 if own else 3.7, 1.25 if own else 0.8)
		mi.material_override = Bits3D._hot_mat(STEEL, CRIMSON)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		moons.append(mi)

## The giant: across from the one who watches, inside the wall.
func _grow() -> void:
	var out := dir if own else -dir
	# behind himself for the one who is hit, so that he is not hidden
	var away := AWAY if own else clampf(at_me().distance_to(pt) + 3.2, AWAY, 9.0)
	tall = TALL if own else TALL_FAR
	giant_at = pt + out * away
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var p := pt + out.rotated(Vector3.UP, a) * away
		if Vector2(p.x, p.z).length() < 12.0:
			giant_at = p
			break
	giant = Char3D.build(f.id)
	add_child(giant)
	giant.scale = Vector3.ONE * tall
	giant.global_position = giant_at
	giant.rotation.y = atan2(pt.x - giant_at.x, pt.z - giant_at.z)
	giant_m = _ink(giant)
	for m: ShaderMaterial in giant_m:
		m.set_shader_parameter("tall", tall)
		m.set_shader_parameter("glow", 1.7)
		m.set_shader_parameter("lit", 1.0)
	giant_ap = giant.get_meta("anim")
	giant_ap.play("guard")
	giant_ap.speed_scale = 0.5

func _giant(dt: float) -> void:
	if giant == null:
		return
	var to := 1.0
	if phase == "duels":
		to = 1.0 - float(cuts.size()) / maxf(1.0, crew.size())
	elif phase == "cross" or (phase == "leave" and struck and clock < 0.35):
		to = 0.0
	giant_gone = move_toward(giant_gone, to, dt * (2.6 if phase != "leave" else 1.7))
	giant.visible = giant_gone < 1.0
	for m: ShaderMaterial in giant_m:
		m.set_shader_parameter("gone", giant_gone)
	if phase == "cross" and giant_ap.current_animation != "heavy":
		# slowly up through the hush, then down with the crescents
		giant_ap.play("heavy", 0.2)
		giant_ap.speed_scale = BLOW * 0.62 / HUSH
	elif phase == "cross" and swung and not struck:
		giant_ap.speed_scale = BLOW * 0.38 / FLY
	elif struck:
		giant_ap.speed_scale = 0.8

func _find_day() -> void:
	for c in world.get_children():
		if c is WorldEnvironment:
			env = c.environment
		elif c is DirectionalLight3D and sun == null:
			sun = c
	if env != null and not env.has_meta("day"):
		var sky := _sky()
		env.set_meta("day", {"back": env.background_color, "amb": env.ambient_light_color, "amb_e": env.ambient_light_energy,
			"fog": env.fog_light_color, "sun": sun.light_color if sun != null else Color.WHITE,
			"sun_e": sun.light_energy if sun != null else 1.0, "ring": sky.albedo_color if sky != null else Color.WHITE})

func _sky() -> StandardMaterial3D:
	var r: Variant = war.get("sky_ring")
	return (r as MeshInstance3D).material_override as StandardMaterial3D if is_instance_valid(r) else null

## The day goes out with every cut, is gone in the hush, and comes back after the blow.
func _dusk(dt: float) -> void:
	var to := 0.0
	if phase == "duels":
		to = 0.75 * float(cuts.size()) / maxf(1.0, crew.size())
	elif phase == "cross" and not struck:
		to = 1.0
	elif phase == "leave" and struck and clock < 0.25:
		to = 0.8
	dark = move_toward(dark, to, dt * (3.0 if to > dark else 1.3))
	_day(dark)

func _day(k: float) -> void:
	if env == null or not env.has_meta("day"):
		return
	var d: Dictionary = env.get_meta("day")
	env.background_color = (d["back"] as Color).lerp(DUSK["back"], k)
	env.ambient_light_color = (d["amb"] as Color).lerp(DUSK["amb"], k)
	env.ambient_light_energy = lerpf(d["amb_e"], DUSK["amb_e"], k)
	env.fog_light_color = (d["fog"] as Color).lerp(DUSK["fog"], k)
	if is_instance_valid(sun):
		sun.light_color = (d["sun"] as Color).lerp(DUSK["sun"], k)
		sun.light_energy = lerpf(d["sun_e"], DUSK["sun_e"], k)
	var sky := _sky()
	if sky != null:
		sky.albedo_color = (d["ring"] as Color).lerp(DUSK["ring"], k)

func _exit_tree() -> void:
	if dark > 0.0:
		_day(0.0)

func _strike() -> void:
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("hit_heavy")
	Sfx.play("crit")
	war.shake = maxf(war.shake, 0.7)
	var c := pt + Vector3(0, 1.2, 0)
	Bits3D.flash(world, c, CRIMSON, 5.0, 0.4)
	Bits3D.ring(world, pt, CRIMSON, 6.0, 0.5)
	Bits3D.dirt(world, pt, 26, 2.0)
	Bits3D.rocks(world, pt, 1.9, 9)
	# the cross stays cut into the sand
	var d := (pt - giant_at)
	var side := atan2(d.x, d.z)
	for i in 2:
		var a := side + (0.78 if i == 0 else -0.78)
		var along := Vector3(sin(a), 0, cos(a))
		for hot in [false, true]:
			var mi := MeshInstance3D.new()
			mi.mesh = _needle()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m: Material
			if hot:
				m = Bits3D._hot_mat(STEEL, CRIMSON, 0.0)
			else:
				m = StandardMaterial3D.new()
				m.albedo_color = Color(0.1, 0.03, 0.03)
				m.roughness = 1.0
			mi.material_override = m
			add_child(mi)
			mi.global_position = pt + Vector3(0, 0.02, 0)
			mi.global_basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(2.4 if hot else 4.2, 1.55, 1.5 if hot else 0.6))
			var tw := mi.create_tween()
			if hot:
				tw.tween_method(func(x: float): (m as ShaderMaterial).set_shader_parameter("fade", x), 0.0, 1.0, 0.9)
			else:
				tw.tween_interval(0.9)
				tw.tween_property(mi, "scale:x", 0.01, 0.5)
		for e: float in [-3.2, 3.2]:
			Bits3D.dirt(world, pt + along * e, 10, 1.4)
	# every hanging cut breaks
	for q: Array in cuts:
		var mi: MeshInstance3D = q[0]
		var m: ShaderMaterial = q[1]
		for e in [-1.6, 0.0, 1.6]:
			Bits3D.sparks(world, (q[2] as Vector3) + (q[3] as Vector3) * e, Vector3.UP, STEEL if e == 0.0 else CRIMSON, 6, 8.0)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(2.6, 1.15, 2.6), 0.07)
		tw.tween_method(func(x: float): m.set_shader_parameter("fade", x), 0.0, 1.0, 0.2)
		tw.tween_callback(mi.hide)
	for mi: MeshInstance3D in moons:
		var m: ShaderMaterial = mi.material_override
		var tw := mi.create_tween()
		tw.tween_property(mi, "position", mi.position + dir * 1.8, 0.2)
		tw.parallel().tween_method(func(x: float): m.set_shader_parameter("fade", x), 0.0, 1.0, 0.24)
		tw.tween_callback(mi.hide)
	war._volley_hits(f, pt, HIT_BIG, float(u["mult"]), float(u["down"]))

## Dark cherry petals that go round the place.
func _petals() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# five points, bent like a shell
	var ps := [Vector3(0, 0.03, -0.1), Vector3(0.062, 0.0, 0.0), Vector3(0.03, 0.03, 0.085), Vector3(0, 0.02, 0.06), Vector3(-0.03, 0.03, 0.085), Vector3(-0.062, 0.0, 0.0)]
	for i in range(1, 5):
		for p: Vector3 in [ps[0], ps[i], ps[i + 1]]:
			st.add_vertex(p + Vector3(0, absf(p.x) * 0.4, 0))
	st.generate_normals()
	petal_m = _mat("petal", PETAL)
	petal_m.set_shader_parameter("t", randf() * 9.0)
	petal_m.set_shader_parameter("heat", 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = 60 if Bits3D.lite else 150
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	petals = MultiMeshInstance3D.new()
	petals.multimesh = mm
	petals.material_override = petal_m
	petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	petals.custom_aabb = AABB(Vector3(-6, 0, -6), Vector3(12, 4, 12))
	add_child(petals)

## A solid crescent lying flat: 200 degrees, thick in the middle, sharp at both ends.
static func _moon(r: float, wide: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n + 1:
		var k := float(i) / n
		var a := lerpf(-1.75, 1.75, k)
		var w := wide * pow(sin(PI * k), 0.7) + 0.004
		var h := 0.13 * sin(PI * k) + 0.003
		var out := Vector3(sin(a), 0, cos(a))
		for p: Array in [[r, 0.0, 0.0], [r - w * 0.4, h, 0.5], [r - w, 0.0, 1.0], [r - w * 0.4, -h, 0.5]]:
			st.set_uv(Vector2(k, p[2]))
			st.set_color(Color(1, 1, 1).lerp(CRIMSON, float(p[2])))
			st.add_vertex(out * float(p[0]) + Vector3(0, float(p[1]), 0))
	for i in n:
		for j in 4:
			var a := i * 4 + j
			var b := i * 4 + (j + 1) % 4
			for v: int in [a, b, a + 4, b, b + 4, a + 4]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()
