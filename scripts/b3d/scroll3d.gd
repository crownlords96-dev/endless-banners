class_name Scroll3D
extends Ult3D
## Jing Ke's first ultimate, "The Map Unrolls": in 227 BC he brought the king of Qin a rolled
## map, and the dagger lay in its last turn. A roll of parchment as wide as a road runs over the
## ground and under the opponent ("cut"). Where it ends, the dagger comes out of it, tall as a
## gate, turns over in the air and nails the map to the ground ("mult", "down").

const CATCH := 3.0
const WIDE := 4.2
const BACK := 3.6       # how far before the ring the map begins...
const ON := 4.3         # ...and how far behind it ends
const ROLL := 0.6       # it runs open
const LIFT := 0.5       # the dagger rises out of the last turn, and turns over
const HUSH := 0.3       # it hangs
const FALL := 0.16
const STAND := 0.75     # it stands in the map, then all of it goes
const TALL := 6.6
const INK := Color(1.0, 0.36, 0.18)
const DUSK := {"back": Color(0.16, 0.1, 0.12), "amb": Color(0.8, 0.62, 0.55), "amb_e": 0.42,
	"fog": Color(0.42, 0.25, 0.2), "sun": Color(1.0, 0.72, 0.52), "sun_e": 0.72, "ring": Color(0.5, 0.3, 0.26)}

# old parchment with an ink map on it (hills, a river, a road, no letters); `glow` heats the ink
const PAPER := "shader_type spatial;
render_mode cull_disabled;
uniform float open = 0.0;      // how much of it lies open (UV.y)
uniform float glow = 0.0;
uniform float gone = 0.0;
uniform float long = 8.0;
uniform float wide = 4.0;
uniform vec2 pin = vec2(0.5, 0.45);
varying vec2 q;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void vertex() {
	q = vec2(UV.x * wide, UV.y * long);
	VERTEX.y += 0.035 * sin(q.y * 2.1 + q.x) + 0.05 * pow(abs(UV.x - 0.5) * 2.0, 6.0);
}
void fragment() {
	float torn = 0.1 + 0.16 * n(q * 3.0) + 0.06 * n(q * 11.0);
	float rim = min(min(q.x, wide - q.x), min(q.y, long - q.y));
	if (rim < torn || UV.y > open) discard;
	if (gone > 0.0 && n(q * 2.6) * 0.8 + 0.2 * n(q * 9.0) < gone) discard;
	float age = n(q * 0.9) * 0.6 + n(q * 4.0) * 0.4;
	vec3 c = mix(vec3(0.72, 0.62, 0.44), vec3(0.86, 0.80, 0.64), age);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.32, rim - torn));
	c *= 0.93 + 0.07 * sin(q.y * 9.0 + n(q * 2.0) * 5.0);
	float ink = 0.0;
	// the river runs the whole length
	float river = wide * 0.5 + 0.75 * sin(q.y * 0.9) + 0.22 * sin(q.y * 2.3 + 1.0);
	ink = max(ink, line(abs(q.x - river) - 0.16, 0.05));
	// hills on both banks, row behind row
	vec2 g = vec2(q.x / 0.95, q.y / 0.8);
	vec2 id = floor(g);
	vec2 l = fract(g) - vec2(0.5 + 0.2 * (h(id) - 0.5), 0.3);
	if (h(id + 7.0) > 0.42 && abs((id.x + 0.5) * 0.95 - river) > 0.62) {
		float peak = 0.44 - abs(l.x) * 1.35;
		ink = max(ink, line(l.y - peak, 0.075) * step(abs(l.x), 0.36) * step(0.0, l.y + 0.1));
		ink = max(ink, line(l.y - peak * 0.35, 0.05) * step(0.02, l.x) * step(l.x, 0.24) * 0.7);
	}
	// the road to the palace, dashed
	float road = wide * 0.5 - 0.95 * sin(q.y * 0.9 + 0.5);
	ink = max(ink, line(q.x - road, 0.05) * step(0.45, fract(q.y * 2.2)));
	c = mix(c, vec3(0.2, 0.11, 0.07), ink * 0.85);
	// red cracks of light run out from where the dagger will stand
	float far = length((UV - pin) * vec2(wide, long));
	float hot = glow * smoothstep(3.6, 0.4, far);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = vec3(1.0, 0.3, 0.1) * ink * hot * 1.8 + c * vec3(0.42, 0.46, 0.5)
		+ vec3(1.0, 0.45, 0.12) * smoothstep(0.1, 0.0, n(q * 2.6) * 0.8 + 0.2 * n(q * 9.0) - gone) * step(0.001, gone) * 1.6;
}"

# the closed roll: the same parchment, its turns seen at the ends
const TURNS := "shader_type spatial;
uniform float gone = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec3 c = mix(vec3(0.74, 0.56, 0.33), vec3(0.92, 0.78, 0.54), 0.5 + 0.5 * sin(atan(p.z, p.x) * 3.0 + p.y * 1.3));
	float turn = length(p.xz) * 34.0 + atan(p.z, p.x);
	if (abs(p.y) > 0.495) c = mix(vec3(0.3, 0.19, 0.1), vec3(0.9, 0.75, 0.5), smoothstep(-0.2, 0.5, sin(turn)));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * 0.3;
	float near = smoothstep(3.0, 1.4, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

var pt := Vector3.ZERO
var way := Vector3.FORWARD      # the way it unrolls
var fixed := false
var dark := 0.0
var paper: ShaderMaterial
var sheet: MeshInstance3D
var roll: MeshInstance3D
var blade: Node3D
var ran := false
var struck := false
var out := false

static func unroll(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Scroll3D:
	var s := Scroll3D.new()
	s.tint = INK
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s._make()
	who.cast(s.show_t + ROLL + LIFT + HUSH + FALL + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

## The dagger of a fighter, copied as large as needed (tip up, its middle at the origin).
static func big_blade(who: Fighter3D, tall: float) -> Node3D:
	var d: Dictionary = (who.holder.get_meta("def", {}) as Dictionary).get("attach", {}).get("weapon", {})
	var path := String(d.get("file", ""))
	if not ResourceLoader.exists(path):
		path = "res://assets/3d/chars/bc_china_blade.glb"
	var n: Node3D = load(path).instantiate()
	n.scale = Vector3.ONE * tall
	var box := Node3D.new()
	box.add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null:
				m = m.duplicate()
				m.emission_enabled = true
				m.emission_texture = m.albedo_texture
				m.emission = Color(1, 1, 1)
				m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				m.emission_energy_multiplier = 0.55
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m.distance_fade_min_distance = 1.2
				m.distance_fade_max_distance = 3.0
				mi.set_surface_override_material(i, m)
	return box

func _make() -> void:
	paper = Ships3D._mat("map_paper", PAPER)
	paper.set_shader_parameter("long", BACK + ON)
	paper.set_shader_parameter("wide", WIDE)
	paper.set_shader_parameter("pin", Vector2(0.5, BACK / (BACK + ON)))
	sheet = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(WIDE, BACK + ON)
	pm.subdivide_width = 12
	pm.subdivide_depth = 28
	sheet.mesh = pm
	sheet.material_override = paper
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.visible = false
	add_child(sheet)
	roll = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 1.0
	cm.radial_segments = 18
	cm.rings = 1
	roll.mesh = cm
	roll.material_override = Ships3D._mat("map_roll", TURNS)
	roll.visible = false
	add_child(roll)
	blade = big_blade(f, TALL)
	blade.visible = false
	add_child(blade)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "roll", "rise", "fall"]:
		unmark()
		blade.visible = false
		roll.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"roll":
			_run()
		"rise":
			_rise()
		"fall":
			_fall()
		"stand":
			blade.rotation.z = PI + 0.05 * sin(clock * 46.0) * exp(-clock * 7.0)
			paper.set_shader_parameter("glow", 1.0)
			if clock > STAND:
				go("leave")
				var tw := blade.create_tween()
				tw.tween_property(blade, "position:y", -TALL * 0.6, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(func(): blade.visible = false)
		"leave":
			paper.set_shader_parameter("gone", clampf(clock * 1.5, 0.0, 1.0))
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.4:
		dark = move_toward(dark, 0.0, dt * 1.4)
	day(DUSK, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
				var d := pt - at_me()
				way = d.normalized() if d.length() > 0.3 else f.forward()
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("roll")
		f.cur = ""
		f.play("skill1", 1.3, 0.1)
		Sfx.play("map_roll")
		sheet.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP), pt + way * (ON - BACK) * 0.5 + Vector3(0, 0.07, 0))
		sheet.visible = true
		roll.visible = true

## Where the map is open to: k 0..1 along it.
func _along(k: float) -> Vector3:
	return pt + way * lerpf(-BACK, ON, k)

func _run() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / ROLL, 0.0, 1.0)
	k = lerpf(k, 1.0 - (1.0 - k) * (1.0 - k), 0.6)
	paper.set_shader_parameter("open", k)
	var r := lerpf(0.62, 0.34, k)
	var side := way.cross(Vector3.UP).normalized()
	# its axis lies across the road, and it turns as it runs
	var b := Basis(way, side, way.cross(side)).orthonormalized()
	b = Basis(side, -k * (BACK + ON) / 0.5) * b
	roll.global_transform = Transform3D(b.scaled_local(Vector3(r * 2.0, WIDE * 0.97, r * 2.0)), _along(k) + Vector3(0, r, 0))
	if Engine.get_process_frames() % 4 == 0:
		Bits3D.dirt(world, _along(k) + side * randf_range(-2.0, 2.0), 4, 0.7)
	if not ran and k >= BACK / (BACK + ON):
		ran = true
		war.shake = maxf(war.shake, 0.35)
		war._volley_hits(f, pt, CATCH * 0.9, float(u["cut"]))
	if clock >= ROLL:
		go("rise")
		blade.visible = true
		Sfx.play("map_blade")
		Bits3D.flash(world, _along(0.96) + Vector3(0, 1.2, 0), INK, 5.0, 0.35)
		Bits3D.sparks(world, _along(0.96) + Vector3(0, 0.8, 0), Vector3.UP, Color(1.0, 0.7, 0.4), 22, 8.0)

## Out of the last turn, point first, over in the air, and it hangs over the ring.
func _rise() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / LIFT, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.2)
	var from := _along(0.94) + Vector3(0, -TALL * 0.42, 0)
	var top := pt + Vector3(0, TALL * 0.5 + 1.7, 0)
	var at := from.lerp(top, smoothstep(0.25, 1.0, k))
	at.y = lerpf(from.y, top.y, e)
	var side := way.cross(Vector3.UP).normalized()
	var wait := clampf((clock - LIFT) / HUSH, 0.0, 1.0)
	# it turns over across the picture, like a thrown knife
	var spin := PI * smoothstep(0.3, 1.0, k)
	var face := Basis(side, Vector3.UP, side.cross(Vector3.UP)).orthonormalized() * Basis(Vector3.UP, 0.5)
	blade.global_transform = Transform3D(Basis(way, spin) * face, at + Vector3(0, 0.35 * sin(wait * PI * 0.5), 0))
	paper.set_shader_parameter("glow", smoothstep(0.0, 1.0, wait))
	# the empty roll falls open
	roll.scale = roll.scale.lerp(Vector3.ONE * 0.01, k * 0.3)
	roll.visible = k < 0.6
	if clock >= LIFT + HUSH * 0.5 and not struck:
		struck = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("swing_heavy")
	if clock >= LIFT + HUSH:
		go("fall")

func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	blade.global_position = pt + Vector3(0, lerpf(TALL * 0.5 + 2.05, TALL * 0.5 - 1.15, k * k), 0)
	if k >= 1.0:
		_blow()
		go("stand")

func _blow() -> void:
	unmark()
	Sfx.play("map_nail")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.95)
	Bits3D.flash(world, pt + Vector3(0, 1.2, 0), INK, 6.0, 0.4)
	Bits3D.sparks(world, pt + Vector3(0, 0.4, 0), Vector3.UP, Color(1.0, 0.72, 0.4), 28, 9.0)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), INK, CATCH * 1.25, 0.4)
	for i in 6:
		var d := TAU * i / 6.0
		Bits3D.dirt(world, pt + Vector3(cos(d), 0, sin(d)) * 1.2, 9, 1.3)
	# torn pieces of the map, thick enough to be seen from the side
	var toward := (at_me() - pt).normalized()
	for i in (12 if Bits3D.lite else 24):
		var a := TAU * i / 24.0 * (2.0 if Bits3D.lite else 1.0) + randf() * 0.2
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.5:
			o = -o
		_fling(_scrap(), _scrap_mat(), pt + o * 0.9 + Vector3(0, 0.2, 0), o * randf_range(2.0, 5.5) + Vector3(0, randf_range(3.5, 7.5), 0), randf_range(0.35, 0.8))
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

static var _scraps: Array = []
static var _scrap_m: StandardMaterial3D

static func _scrap_mat() -> StandardMaterial3D:
	if _scrap_m == null:
		_scrap_m = StandardMaterial3D.new()
		_scrap_m.albedo_color = Color(0.9, 0.74, 0.48)
		_scrap_m.roughness = 0.95
		_scrap_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_scrap_m.emission_enabled = true
		_scrap_m.emission = Color(0.9, 0.5, 0.25)
		_scrap_m.emission_energy_multiplier = 0.18
		_scrap_m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_scrap_m.distance_fade_min_distance = 1.5
		_scrap_m.distance_fade_max_distance = 3.2
	return _scrap_m

## A torn, curled piece of parchment.
static func _scrap() -> ArrayMesh:
	if _scraps.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 227
		for s in 4:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			var pts: Array = []
			for i in 7:
				var a := TAU * i / 7.0
				var r := rng.randf_range(0.3, 0.62)
				var v := Vector3(cos(a) * r, 0, sin(a) * r)
				v.y = v.x * v.x * 0.9
				pts.append(v)
			for i in 7:
				st.add_vertex(Vector3.ZERO)
				st.add_vertex(pts[i])
				st.add_vertex(pts[(i + 1) % 7])
			st.generate_normals()
			_scraps.append(st.commit())
	return _scraps[randi() % _scraps.size()]

func _exit_tree() -> void:
	day(DUSK, 0.0)
