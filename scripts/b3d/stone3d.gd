class_name Stone3D
extends Ult3D
## Al-Zir Salim's ultimate, "No Peace". His dying brother Kulayb wrote it on a rock with his
## own blood: make no peace. The sky turns to a violet dusk, the rock rises out of the sand behind the
## opponent, the two words burn up on it, he cuts it crosswise with his two swords, there is a
## breath of silence, and the pieces come down on the closing ring.
## His revenge: under half of his health the rock is larger, blood burns in all its cracks, the
## sky goes almost black, and the last blow is a quarter heavier.
## The one who is hit sees the rock rise behind Al-Zir Salim, as he looks that way.

const CATCH := 3.0
const RISE := 0.5       # the rock comes up...
const WRITE := 0.75     # ...the words burn up on it...
const CUTS := 0.26      # ...one sword, then the other
const HUSH := 0.42      # ...nothing moves...
const FALL := 0.36      # ...and it comes down
const WIDE := 2.3       # half of its width
const MID := 3.25       # the middle of the cross, metres over the sand
const UP := 2.75        # from there to its top
const DOWN := 4.1       # and to its foot, under the sand
const THICK := 0.62
const LEAN := 0.86      # the angle of the two cuts from level
const BLOOD := Color(1.0, 0.2, 0.1)
const DUSK := {"back": Color(0.2, 0.15, 0.3), "amb": Color(0.6, 0.56, 0.8), "amb_e": 0.42,
	"fog": Color(0.38, 0.28, 0.44), "sun": Color(0.78, 0.68, 1.0), "sun_e": 0.5, "ring": Color(0.46, 0.34, 0.56)}

const WRATH_SKY := {"back": Color(0.1, 0.03, 0.08), "amb": Color(0.5, 0.42, 0.64), "amb_e": 0.36,
	"fog": Color(0.26, 0.13, 0.22), "sun": Color(0.72, 0.6, 0.95), "sun_e": 0.42, "ring": Color(0.36, 0.14, 0.24)}
const WRATH := 1.25

# desert rock. COLOR.r marks the faces the swords opened: they glow. The words are cut
# into the front and fill with light from right to left, the upper word first.
const ROCK := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D words : hint_default_black, filter_linear, repeat_disable;
uniform float lit = 0.0;      // how much is written
uniform float cut1 = 0.0;     // how far each sword has gone across
uniform float cut2 = 0.0;
uniform float heat = 1.0;     // of the cuts
uniform float gone = 0.0;
uniform float lean = 0.86;
uniform float seed = 0.0;
uniform float wrath = 0.0;    // his revenge: blood burns in the cracks
varying vec3 p;
float h(vec3 v) { return fract(sin(dot(v, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n(vec3 v) { vec3 i = floor(v); vec3 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; }
float seam(float a, float done) {
	vec2 along = vec2(cos(a), sin(a));
	float far = dot(p.xy, along) / 3.6;      // -1 at one end, 1 at the other
	float off = abs(dot(p.xy, vec2(-along.y, along.x))) + (n(p * 9.0) - 0.5) * 0.03;
	return smoothstep(0.07, 0.015, off) * step(far, done * 2.2 - 1.1);
}
void fragment() {
	vec3 q = p + seed;
	float big = n(q * 1.3);
	float fine = n(q * vec3(5.0, 9.0, 5.0));
	float bands = n(vec3(q.x * 0.5, q.y * 3.2 + big * 1.4, q.z * 0.5));
	vec3 c = mix(vec3(0.46, 0.38, 0.36), vec3(0.74, 0.62, 0.53), bands * 0.65 + fine * 0.35);
	c *= 0.78 + 0.34 * big;
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(n(q * 1.9 + 4.0) - 0.5));
	c *= 1.0 - 0.45 * crack;
	vec3 glow = vec3(0.0);
	if (wrath > 0.0) {
		float vein = 1.0 - smoothstep(0.0, 0.055, abs(n(q * 1.9 + 4.0) - 0.5));
		float beat = 0.65 + 0.35 * sin(TIME * 7.0 - p.y * 1.6);
		float climb = smoothstep(-0.4, 0.4, wrath * 8.5 - 4.6 - p.y);       // from the foot to the top
		glow = mix(vec3(0.85, 0.05, 0.02), vec3(1.0, 0.5, 0.14), vein * vein) * vein * beat * climb * 1.25;
		c *= 1.0 - 0.3 * climb;
	}
	float rough = 0.9;
	if (COLOR.r > 0.5) {
		float deep = n(q * 3.4);
		c = mix(c, vec3(0.3, 0.05, 0.03), 0.6);
		glow += mix(vec3(0.75, 0.05, 0.02), vec3(1.0, 0.45, 0.12), deep) * (0.35 + deep) * heat;
	} else if (p.z > 0.0) {
		vec2 uv = vec2(p.x / 3.9 + 0.5, 0.5 - (p.y - 0.5 + 0.35 * wrath) / 3.9);
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			// the burning cracks fade behind the words
			vec2 mid = smoothstep(vec2(0.0), vec2(0.16), uv) * smoothstep(vec2(1.0), vec2(0.84), uv);
			glow *= 1.0 - 0.85 * mid.x * mid.y * smoothstep(0.0, 0.3, lit);
			// the blood runs down a little under the strokes
			float run = 0.0;
			float col = h(vec3(floor(uv.x * 46.0), 3.0, seed));
			for (int i = 1; i < 7; i++) {
				float d = float(i) * 0.014;
				run = max(run, texture(words, uv - vec2(0.0, d)).r * step(d, (col - 0.55 + 0.08 * wrath) * 0.2 * smoothstep(0.5, 1.0, lit)));
			}
			float edge = texture(words, uv + vec2(0.006, -0.008)).r;
			float ink = max(texture(words, uv).r, run * 0.8);
			float line = uv.y < 0.39 ? 0.0 : 1.0;
			float when = (line + (1.0 - uv.x)) * 0.5;
			float on = smoothstep(when - 0.01, when + 0.05, lit * 1.06);
			float tip = smoothstep(0.12, 0.0, abs(lit * 1.06 - when - 0.03)) * step(lit, 0.99);
			c = mix(c, c * 0.35, clamp(edge - ink, 0.0, 1.0) * on);          // the upper lip of the cut throws a shade
			c = mix(c, vec3(0.3, 0.01, 0.01), ink * on);
			glow += ink * on * (vec3(0.95, 0.07, 0.03) * (0.72 + 0.4 * n(vec3(uv * 9.0, TIME * 1.3))) + vec3(1.0, 0.55, 0.2) * tip * 1.3);
			rough = mix(rough, 0.3, ink * on);
		}
		float s = max(seam(lean, cut1), seam(3.14159265 - lean, cut2));
		glow += vec3(1.0, 0.62, 0.3) * s * 1.6 * heat;
	}
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	EMISSION = glow + vec3(0.6, 0.5, 0.9) * rim * 0.2;
	// thins out before the eyes of the one who is hit
	float near = smoothstep(3.2, 1.5, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
	if (gone > 0.0 && n(q * 4.0) < gone) discard;
}"

static var _quarters: Array = []     # the four meshes, built once
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var rock: ShaderMaterial
var stone: Node3D               # stands at the middle of the cross; +z looks at the ring
var parts: Array = []           # top, left, foot, right: {n, home}
var out_ := 0.0
var wrath := false              # settled when the place is
var wrath_k := 0.0
var cuts := 0
var blades: Array = []          # the light of each sword across the rock
var dropped := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Stone3D:
	var s := Stone3D.new()
	s.tint = BLOOD
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.rock = Ships3D._mat("zir_rock", ROCK)
	s.rock.set_shader_parameter("words", preload("res://assets/3d/fx/zir_salim_stone.png"))
	s.rock.set_shader_parameter("lean", LEAN)
	who.cast(s.show_t * 0.55 + RISE + WRITE + CUTS * 2.0 + HUSH + FALL + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "write", "cut"]:
		unmark()
		go("leave")
		dropped = true
	match phase:
		"come":
			_come(dt)
		"write":
			mark(pt, CATCH, 1.0)
			rock.set_shader_parameter("lit", clampf(clock / WRITE, 0.0, 1.0))
			if clock >= WRITE:
				go("cut")
		"cut":
			_cut()
		"fall":
			_fall()
		"leave":
			_leave()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.4)
	elif clock > 0.7:
		dark = move_toward(dark, 0.0, dt * 1.4)
	if wrath_k > 0.0:
		var sky := {}
		for k: String in DUSK:
			sky[k] = lerp(DUSK[k], WRATH_SKY[k], wrath_k)
		day(sky, dark)
	else:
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
				_stand()
	mark(pt, CATCH, k)
	if fixed:
		out_ = minf(1.0, out_ + dt / RISE)
		var up := 1.0 - pow(1.0 - out_, 2.6)
		stone.position.y = lerpf(-UP - 0.4, MID, up) * stone.scale.y
		if wrath:
			wrath_k = out_
			rock.set_shader_parameter("wrath", wrath_k)
		stone.rotation.z = 0.012 * sin(clock * 60.0) * (1.0 - out_)
		if out_ >= 1.0:
			go("write")

## Behind the ring as the one who looks sees it, inside the wall.
func _stand() -> void:
	wrath = f.hp < f.max_hp * 0.5
	var way := pt - at_me()
	way = way.normalized() if way.length() > 0.3 else f.forward()
	var far := CATCH * 0.5 + 1.5
	if not own:
		far = maxf((pt - at_me()).length() + 1.9, 5.0)
		way = -way
	var best := pt + way * far
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var p := pt + way.rotated(Vector3.UP, a) * far
		if Vector2(p.x, p.z).length() < float(war.ARENA_R) - 3.0:
			best = p
			break
	stone = Node3D.new()
	add_child(stone)
	stone.scale = Vector3.ONE * (1.22 if own else 1.0) * (1.12 if wrath else 1.0)     # he sees it from further away
	stone.global_position = Vector3(best.x, (-UP - 0.4) * stone.scale.y, best.z)
	stone.rotation.y = atan2(pt.x - best.x, pt.z - best.z)
	var turn := [LEAN, PI - LEAN, PI + LEAN, TAU - LEAN, TAU + LEAN]
	if _quarters.is_empty():
		for i in 4:
			_quarters.append(_wedge(turn[i], turn[i + 1]))
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = _quarters[i]
		mi.material_override = rock
		# each turns round its own middle when it falls
		var a: float = (float(turn[i]) + float(turn[i + 1])) * 0.5
		var mid := Vector3(cos(a) * WIDE * 0.55, sin(a) * UP * 0.55, 0)
		var n := Node3D.new()
		stone.add_child(n)
		n.position = mid
		n.add_child(mi)
		mi.position = -mid
		parts.append({"n": n, "home": mid})
	Sfx.play("stone_rise")
	if wrath:
		Sfx.play("quake")
	war.shake = maxf(war.shake, 0.55 if wrath else 0.35)
	var side := (pt - best).normalized().cross(Vector3.UP)
	for i in 5:
		Bits3D.dirt(world, best + side * (i - 2) * 1.0, 12, 1.6)
	Bits3D.rocks(world, Vector3(best.x, 0, best.z), 2.0, 6)

## How far the rock reaches from the middle of the cross that way, rough at the edge.
static func _reach(a: float) -> float:
	var h := UP if sin(a) > 0.0 else DOWN
	var w := WIDE * (1.0 - 0.1 * sin(a))
	var r := 1.0 / pow(pow(absf(cos(a)) / w, 4.0) + pow(absf(sin(a)) / h, 4.0), 0.25)
	return r * (1.0 + 0.035 * sin(a * 7.0 + 1.0) + 0.03 * sin(a * 13.0 + 2.0))

static func _bump(x: float, y: float) -> float:
	return 0.07 * sin(x * 3.3 + 1.0) * sin(y * 2.9 + 0.4) + 0.045 * sin(x * 7.1 + y * 5.3)

## One quarter of the rock between two cuts, flat faces, the faces of the cut marked red.
static func _wedge(a0: float, a1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var deep := [0.0, 0.34, 0.66, 0.9, 1.0]
	var at := func(a: float, j: int, front: bool) -> Vector3:
		var r := _reach(a) * float(deep[j])
		var x := cos(a) * r
		var y := sin(a) * r
		var z := THICK + _bump(x, y) - (0.3 if j == 4 else 0.0)
		return Vector3(x, y, z if front else -THICK + _bump(y, x) + (0.25 if j == 4 else 0.0))
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		# wound so that it looks the way of `out`
		for t: Array in [[a, b, c], [a, c, d]]:
			var nn := ((t[2] as Vector3) - (t[0] as Vector3)).cross((t[1] as Vector3) - (t[0] as Vector3))
			if nn.length() < 0.00001:
				continue
			st.add_vertex(t[0])
			st.add_vertex(t[1] if nn.dot(out) > 0.0 else t[2])
			st.add_vertex(t[2] if nn.dot(out) > 0.0 else t[1])
	var n := 9
	st.set_color(Color.BLACK)
	for i in n:
		var b0 := lerpf(a0, a1, float(i) / n)
		var b1 := lerpf(a0, a1, float(i + 1) / n)
		for j in 4:
			quad.call(at.call(b0, j, true), at.call(b0, j + 1, true), at.call(b1, j + 1, true), at.call(b1, j, true), Vector3.BACK)
			quad.call(at.call(b0, j, false), at.call(b0, j + 1, false), at.call(b1, j + 1, false), at.call(b1, j, false), Vector3.FORWARD)
		var m := (b0 + b1) * 0.5
		quad.call(at.call(b0, 4, true), at.call(b0, 4, false), at.call(b1, 4, false), at.call(b1, 4, true), Vector3(cos(m), sin(m), 0))
	st.set_color(Color.RED)
	for e: Array in [[a0, -1.0], [a1, 1.0]]:
		var a: float = e[0]
		var out := Vector3(-sin(a), cos(a), 0) * float(e[1])
		for j in 4:
			quad.call(at.call(a, j, true), at.call(a, j + 1, true), at.call(a, j + 1, false), at.call(a, j, false), out)
	st.generate_normals()
	return st.commit()

func _cut() -> void:
	mark(pt, CATCH, 1.0)
	if cuts < 2 and clock >= CUTS * cuts:
		cuts += 1
		f.cur = ""
		f.play("strike" if cuts == 1 else "strike2", 1.9, 0.06)
		f.anim.seek(0.2, true)
		Sfx.play("swing_heavy")
		Sfx.play("stone_cut")
		war.shake = maxf(war.shake, 0.4)
		blades.append(_light(LEAN if cuts == 1 else PI - LEAN))
		war._volley_hits(f, pt, CATCH, float(u["cut"]))
	for i in blades.size():
		var k := clampf((clock - CUTS * i) / 0.16, 0.0, 1.0)
		rock.set_shader_parameter("cut%d" % (i + 1), k)
		var b: MeshInstance3D = blades[i]["n"]
		var a: float = blades[i]["a"]
		b.visible = k < 1.0
		b.position = Vector3(cos(a), sin(a), 0) * lerpf(-3.6, 3.6, k) + Vector3(0, 0, THICK + 0.3)
	if clock >= CUTS * 2.0 and clock < CUTS * 2.0 + HUSH:
		# the two halves settle a finger's breadth apart
		var g := smoothstep(0.0, HUSH, clock - CUTS * 2.0) * 0.11
		for i in [0, 1, 3]:
			var h: Vector3 = parts[i]["home"]
			(parts[i]["n"] as Node3D).position = h + Vector3(h.x, maxf(0.0, h.y), 0).normalized() * g
	if clock >= CUTS * 2.0 + HUSH:
		go("fall")
		f.cur = ""
		f.play("heavy", 1.6, 0.08)
		f.anim.seek(0.3, true)
		Sfx.play("swing_heavy")

## A sword's light: a long thin lens that runs along the cut.
func _light(a: float) -> Dictionary:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.93, 0.8)
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stone.add_child(mi)
	mi.rotation.z = a
	mi.scale = Vector3(1.7, 0.1, 0.1)
	return {"n": mi, "a": a}

## The three loose quarters tip over towards the ring and come down on it; the foot stands.
func _fall() -> void:
	mark(pt, CATCH, 1.0)
	var k := clampf(clock / FALL, 0.0, 1.0)
	var to := stone.to_local(pt + Vector3(0, 0.45, 0))
	var less := 1.0 if own else 0.8
	for i in [0, 1, 3]:
		var n: Node3D = parts[i]["n"]
		var h: Vector3 = parts[i]["home"]
		var late := 0.0 if i == 0 else 0.12
		var t := clampf((k - late) / (1.0 - late), 0.0, 1.0)
		var land := to + Vector3(h.x * 0.55, 0, 0.0 if i == 0 else -0.5)
		var p := h.lerp(land, t)
		p.y = lerpf(h.y, land.y, t * t) + (0.7 if own else 1.6) * sin(t * PI)
		n.position = p
		n.rotation = Vector3(1.45 * t, 0, -signf(h.x) * 0.5 * t)
		n.scale = Vector3.ONE * lerpf(1.0, less, t)
	if k >= 1.0:
		dropped = true
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("stone_fall")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.95)
	Bits3D.flash(world, pt + Vector3(0, 1.0, 0), BLOOD, 5.0, 0.35)
	Bits3D.sparks(world, pt + Vector3(0, 0.6, 0), Vector3.UP, BLOOD, 18, 8.0)
	Bits3D.ring(world, pt + Vector3(0, 0.08, 0), Color(1.0, 0.72, 0.5), CATCH * 1.2, 0.4)
	for i in 6:
		var a := TAU * i / 6.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.5, 12, 1.7)
	# the quarters break: the same wedges, small, their open faces still hot
	var hot := Ships3D._mat("zir_rock", ROCK)
	hot.set_shader_parameter("seed", 5.0)
	hot.set_shader_parameter("heat", 1.0)
	hot.set_shader_parameter("wrath", 1.0 if wrath else 0.0)
	create_tween().tween_property(hot, "shader_parameter/heat", 0.15, 1.2)
	var toward := at_me() - pt
	toward = toward.normalized() if toward.length() > 0.2 else Vector3.BACK
	var n := 8 if Bits3D.lite else 14
	for i in n:
		var a := TAU * i / n + randf_range(-0.15, 0.15)
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.55:
			continue          # not into the eyes of the one who is hit
		var big := i % 3 == 0
		_fling(_quarters[i % 4], hot, pt + o * 0.9 + Vector3(0, 0.6, 0),
			o * randf_range(2.0, 5.0) + Vector3(0, randf_range(3.0, 7.0), 0), randf_range(0.26, 0.34) if big else randf_range(0.13, 0.22))
	# his passive under half health counts already: together they come to a quarter more
	var more := maxf(1.0, WRATH / (1.0 + float(f.pas.get("low_hp_dmg", 0.0)) / 100.0)) if wrath else 1.0
	war._volley_hits(f, pt, CATCH, float(u["mult"]) * more, float(u["down"]) + (0.3 if wrath else 0.0))

func _leave() -> void:
	if stone != null:
		for i in parts.size():
			if i != 2 or not dropped:
				(parts[i]["n"] as Node3D).visible = not (phase == "leave" and i != 2)
		# the foot stands a moment with its glowing cut, then goes back into the sand
		rock.set_shader_parameter("heat", clampf(1.1 - clock * 0.8, 0.0, 1.0))
		if clock > 0.8:
			stone.position.y = lerpf(MID, MID - 4.2, smoothstep(0.8, 1.7, clock)) * stone.scale.y if fixed else stone.position.y
	if clock > 1.8:
		queue_free()

func _exit_tree() -> void:
	day(DUSK, 0.0)
