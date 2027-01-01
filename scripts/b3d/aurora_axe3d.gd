class_name AuroraAxe3D
extends Ult3D
## Harald's second ultimate, "Axe of the Northern Lights": the polar night comes down, the lights
## unroll over the arena and an axe as long as a ship takes shape out of them. He throws it: it
## wheels through the ring, climbs into the lights, and falls blade first on the second ring. The
## sand splits, and the lights stand in the crack for a moment.

const CATCH := 2.6
const FLY := 0.34        # from his hand through the first ring...
const CLIMB := 0.62      # ...up into the sky...
const HUSH := 0.4        # ...a breath...
const FALL := 0.2
const STAY := 1.0
const TOP := 3.9
const GREEN := Color(0.3, 1.0, 0.62)
const VIOLET := Color(0.62, 0.42, 1.0)
const NIGHT := {"back": Color(0.05, 0.08, 0.2), "amb": Color(0.56, 0.66, 0.95), "amb_e": 0.62,
	"fog": Color(0.14, 0.22, 0.36), "sun": Color(0.66, 0.76, 1.0), "sun_e": 0.65, "ring": Color(0.2, 0.3, 0.46)}

# the lights over the arena: a long folded curtain
const LIGHTS := "shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
uniform float seed = 0.0;
void vertex() {
	float a = UV.x * 16.0 + seed + TIME * 0.7;
	vec3 o = normalize(vec3(VERTEX.x, 0.0, VERTEX.z));
	VERTEX += o * (sin(a) * 1.0 + sin(a * 2.3 + 1.0) * 0.4);
	VERTEX.y += sin(a * 0.6 + 2.0) * 0.7;
}
void fragment() {
	float up = 1.0 - UV.y;
	float ray = 0.5 + 0.5 * sin(UV.x * 90.0 + seed * 3.0 + TIME * 1.6) * sin(UV.x * 37.0 - TIME);
	float a = smoothstep(0.0, 0.14, up) * pow(1.0 - up, 1.2);
	a *= smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	a *= smoothstep(UV.x - 0.15, UV.x + 0.15, k * 1.3 - 0.15);
	vec3 c = mix(vec3(0.16, 0.95, 0.55), vec3(0.55, 0.32, 1.0), smoothstep(0.15, 0.75, up + 0.15 * sin(UV.x * 9.0 + seed)));
	ALBEDO = c * (0.8 + 0.5 * ray);
	ALPHA = clamp(a * (0.4 + 0.6 * ray) * 0.95, 0.0, 0.8);
}"

# what glows on the axe: its edges, in the colours of the lights
const EDGE := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float k = 1.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.7);
	float run = 0.5 + 0.5 * sin(p.y * 14.0 - TIME * 7.0);
	vec3 c = mix(vec3(0.2, 1.0, 0.55), vec3(0.5, 0.35, 1.0), run);
	ALBEDO = c * (rim * 0.75 + 0.05) * k;
	ALPHA = 1.0;
}"

const CRACK := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float k = 0.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	if (UV.y > k * 1.6 || k <= 0.0 || x > 1.0) discard;
	vec3 c = mix(vec3(0.9, 1.0, 0.95), vec3(0.12, 0.75, 0.5), smoothstep(0.1, 0.65, x));
	ALBEDO = mix(c, vec3(0.05, 0.06, 0.1), smoothstep(0.7, 0.85, x));
	ALPHA = 1.0 - smoothstep(0.75, 1.0, k);
}"

var pt := Vector3.ZERO
var fixed := false
var fixed2 := false
var line := Vector3.FORWARD
var across := Vector3.LEFT     # the way it chops: over the picture, so its shape is always seen
var axe: Node3D
var body: MeshInstance3D
var edge: ShaderMaterial
var lights: Array = []
var dark := 0.0
var size := 8.4
var from := Vector3.ZERO
var ghost_t := 0.0
var cut := false
var chop := false

static func call_down(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> AuroraAxe3D:
	var s := AuroraAxe3D.new()
	s.tint = GREEN
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	var d := s.at_foe() - s.at_me()
	s.line = d.normalized() if d.length() > 0.3 else who.forward()
	s._aim()
	s.size = 6.8 if mine else 4.6
	s.day_find()
	s._unroll()
	s._forge()
	who.cast(s.show_t + FLY + CLIMB + HUSH + FALL + 0.35)
	who.play("guard", 1.0, 0.18)
	Sfx.play("wind")
	Sfx.play("glow")
	return s

func _aim() -> void:
	var left := Vector3(line.z, 0, -line.x)
	across = (left * (1.0 if own else -1.0) + line * (0.35 if own else -0.35)).normalized()

## Three curtains over the far side of the arena, ahead of the one who watches.
func _unroll() -> void:
	var ahead := line if own else -line
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := 40 if Bits3D.lite else 72
		var r := 17.2 - i * 1.6
		for j in n + 1:
			var t := float(j) / n
			var a := lerpf(-1.25, 1.25, t) + (i - 1) * 0.3
			for v in 2:
				st.set_uv(Vector2(t, 1.0 - v))
				st.add_vertex(Vector3(sin(a) * r, (5.2 + i * 1.3) + v * (6.5 - i * 0.8), cos(a) * r))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := Ships3D._mat("aurora_sky", LIGHTS)
		m.set_shader_parameter("seed", i * 2.7)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = Vector3.ZERO
		mi.rotation.y = atan2(ahead.x, ahead.z)
		lights.append(m)

## His own axe, as long as a ship. The pivot is in its middle; along +y the head, the edge to -x.
func _forge() -> void:
	axe = Node3D.new()
	add_child(axe)
	var n: Node3D = load("res://assets/3d/chars/harald_axe.glb").instantiate()
	axe.add_child(n)
	body = n.find_children("*", "MeshInstance3D", true, false)[0]
	edge = Ships3D._mat("aurora_edge", EDGE)
	body.material_overlay = edge
	n.position = Vector3(-0.09, 0, 0)
	axe.scale = Vector3.ONE * 0.01
	axe.visible = false

## a 0: the head up, the edge ahead; it chops forward as a grows (PI/2: the edge is down).
func _turn(at: Vector3, a: float, big: float) -> void:
	var y := Vector3.UP * cos(a) + across * sin(a)
	var x := -(across * cos(a) - Vector3.UP * sin(a))
	axe.visible = true
	axe.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * maxf(0.01, big)), at)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "fly", "climb"]:
		unmark()
		axe.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"fly":
			_fly(dt)
		"climb":
			_climb(dt)
		"stay":
			if clock > STAY:
				_shatter()
				go("leave")
		"leave":
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.2)
	elif clock > 0.35:
		dark = move_toward(dark, 0.0, dt * 1.1)
	day(NIGHT, dark)
	for m: ShaderMaterial in lights:
		m.set_shader_parameter("k", dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.75:
			var to := settle(pt, clock - show_t * 0.75)
			if to != Vector3.INF:
				pt = to
				fixed = true
	mark(pt, CATCH, k)
	# out of the lights, over him, it grows and leans back for the throw
	from = at_me() + Vector3(0, 4.0 if own else 3.1, 0) + line * (1.4 if own else 0.4)
	var g := smoothstep(0.25, 0.9, k)
	_turn(from + Vector3(0, 1.6 * (1.0 - g), 0), -0.75 * g + (1.0 - g) * 2.0, size * 0.72 * g)
	if k >= 1.0 and fixed:
		var d := pt - at_me()
		if d.length() > 0.3:
			line = Vector3(d.x, 0, d.z).normalized()
			f.holder.rotation.y = atan2(line.x, line.z)
			_aim()
		go("fly")
		f.cur = ""
		f.play("heavy", 1.8, 0.08)
		Sfx.play("swing_heavy")
		Sfx.play("whirl_spear")

func _fly(dt: float) -> void:
	var k := clampf(clock / FLY, 0.0, 1.0)
	var low := pt + Vector3(0, 2.3, 0) - (Vector3.ZERO if own else line * 1.6)
	_turn(from.lerp(low, k), -0.75 + k * TAU * 1.0 + k * 0.75, size * 0.72)
	_ghost(dt)
	mark(pt, CATCH, 1.0)
	if k >= 0.85 and not cut:
		cut = true
		unmark()
		Sfx.play("hit_heavy")
		war.shake = maxf(war.shake, 0.35)
		Bits3D.sparks(world, pt + Vector3(0, 1.0, 0), line, GREEN, 18, 7.0)
		Bits3D.dirt(world, pt, 14, 1.3)
		war._volley_hits(f, pt, CATCH, float(u["cut"]))
	if k >= 1.0:
		from = low
		go("climb")
		Sfx.play("wind")

func _climb(dt: float) -> void:
	var k := clampf(clock / CLIMB, 0.0, 1.0)
	var fall := clampf((clock - CLIMB - HUSH) / FALL, 0.0, 1.0)
	if not fixed2:
		pt = at_foe() if clock < 0.1 else pt.lerp(at_foe(), minf(1.0, dt * 6.0))
		if clock >= CLIMB * 0.75:
			var to := settle(pt, clock - CLIMB * 0.75)
			if to != Vector3.INF:
				pt = to
				fixed2 = true
	mark(pt, CATCH, clock / (CLIMB + HUSH))
	var top := pt - across * (size * 0.3) + line * (1.0 if own else -4.0) + Vector3(0, TOP if own else TOP * 0.8, 0)
	var e := 1.0 - pow(1.0 - k, 2.0)
	var way := from.lerp(from + line * (4.0 if own else -3.0) + Vector3(0, 2.5, 0), e).lerp(top, e)
	var a := lerpf(0.75 + TAU, -0.35 + TAU * 2.0, e)
	var big := size * lerpf(0.72, 1.0, e)
	edge.set_shader_parameter("k", lerpf(1.0, 2.1, smoothstep(CLIMB * 0.6, CLIMB + HUSH, clock)))
	if fall <= 0.0 or not fixed2:
		_turn(way + Vector3(0, 0.1 * sin(clock * 30.0) * k, 0), a - 0.35 * smoothstep(CLIMB, CLIMB + HUSH, clock), big)
		if k < 1.0:
			_ghost(dt)
		return
	if not chop:
		chop = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.42, true)
		Sfx.play("swing_heavy")
	# the edge ends in the sand on the ring, the haft leans up to the side
	var end := pt - across * (size * 0.3) + Vector3(0, size * 0.27, 0)
	if not own:
		end -= line * 1.4
	_turn(top.lerp(end, fall * fall), TAU * 2.0 + lerpf(-0.7, 2.05, fall), big)
	_ghost(dt)
	if fall >= 1.0:
		_blow()
		go("stay")

func _blow() -> void:
	unmark()
	Sfx.play("ult_boom")
	Sfx.play("hit_axe_heavy")
	Sfx.play("thunder")
	war.shake = maxf(war.shake, 0.85)
	Bits3D.flash(world, pt + Vector3(0, 1.2, 0), GREEN, 6.0, 0.45)
	Bits3D.rocks(world, pt, 2.4, 10 if own else 7)
	Bits3D.shell(world, pt + Vector3(0, 0.3, 0), GREEN, 3.2, 0.45)
	Bits3D.sparks(world, pt + Vector3(0, 0.6, 0), Vector3.UP, VIOLET, 22, 9.0)
	Bits3D.dirt(world, pt, 22, 1.8)
	_split()
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

## The sand opens along the edge, and the lights stand in it.
func _split() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 16
	for i in n + 1:
		var t := float(i) / n
		var off := randf_range(-0.28, 0.28) * sin(t * PI)
		var w := (0.12 + 0.42 * sin(t * PI)) * randf_range(0.75, 1.2)
		for s in 2:
			st.set_uv(Vector2(s, absf(t - 0.4) * 1.4))
			st.add_vertex(Vector3(off + (s * 2 - 1) * w, 0, lerpf(-3.4, 5.0, t)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Ships3D._mat("aurora_crack", CRACK)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = pt + Vector3(0, 0.05, 0) - (Vector3.ZERO if own else line * 1.4)
	mi.rotation.y = atan2(across.x, across.z)
	var tw := mi.create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("k", k), 0.0, 1.0, 2.0)
	tw.tween_callback(mi.queue_free)
	for i in 5:
		var z := lerpf(-2.6, 4.2, i / 4.0)
		var q := QuadMesh.new()
		q.size = Vector2(2.1, randf_range(2.2, 3.6))
		q.subdivide_width = 14
		q.center_offset = Vector3(0, q.size.y * 0.5, 0)
		var c := MeshInstance3D.new()
		c.mesh = q
		var cm := Ships3D._mat("aurora_stand", Wfx3D.CURTAIN)
		cm.set_shader_parameter("seed", randf() * 9.0)
		c.material_override = cm
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(c)
		c.global_position = pt + across * z + Vector3(0, 0.03, 0) + line * (0.15 if own else -1.6)
		c.rotation.y = atan2(across.x, across.z) + PI * 0.5 + randf_range(-0.35, 0.35)
		var t2 := c.create_tween()
		t2.tween_method(func(k: float): cm.set_shader_parameter("k", k), 0.0, 1.0, randf_range(1.3, 1.8))
		t2.tween_callback(c.queue_free)

## While it wheels it leaves its own shape behind, in light.
func _ghost(dt: float) -> void:
	ghost_t -= dt
	if ghost_t > 0.0:
		return
	ghost_t = 0.06 if Bits3D.lite else 0.032
	var g := MeshInstance3D.new()
	g.mesh = body.mesh
	var m := Ships3D._mat("aurora_edge", EDGE)
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(g)
	g.global_transform = body.global_transform
	var tw := g.create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("k", k), 0.6, 0.0, 0.2)
	tw.tween_callback(g.queue_free)

## It goes back to the lights: a burst of cold splinters along the haft.
func _shatter() -> void:
	Sfx.play("glow")
	var up := axe.global_basis.y
	for i in 5:
		var p := axe.global_position + up * lerpf(-0.45, 0.45, i / 4.0)
		Bits3D.sparks(world, p, Vector3.UP, GREEN if i % 2 == 0 else VIOLET, 9, 5.0)
	Bits3D.rise(world, pt, GREEN, 26, 1.4)
	var tw := axe.create_tween()
	tw.tween_property(axe, "scale", axe.scale * 0.01, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): axe.visible = false)

func _exit_tree() -> void:
	day(NIGHT, 0.0)
