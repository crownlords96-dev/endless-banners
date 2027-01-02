class_name LastBreath3D extends SkeletonModifier3D
## The last tenth of a fighter's life (Yahya, Dec 31). While his health is at 10% or less:
##   - his body: blood and dirt on him, a red light on his edges that beats like his heart,
##     his back bends and he breathes hard, drops fall and stain the sand where he walks
##   - his weapon: blood runs along it and drips off its tip, its edges glow with each beat
##   - his shield: it cracks through, embers beat in the cracks; every blow it still stops
##     throws splinters off it (battle3d._on_blow)
## A potion that lifts him over the line takes all of it away again. The player's own screen
## is LastBreath3D.SCREEN (battle3d._breath_tick).

const LINE := 0.10          # share of his full health
const BEAT := 0.62          # seconds from one heartbeat to the next
const STOOP := 0.30         # how far he bends, radians over the whole back
const BACK := {"Spine": 0.34, "Spine1": 0.33, "Spine2": 0.33, "Head": -0.55}   # the head stays up

const NOISE := "float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fb(vec2 x) { return n2(x) * 0.55 + n2(x * 2.3 + 7.1) * 0.3 + n2(x * 5.1 + 3.7) * 0.15; }
"
const HEAD := "shader_type spatial;\nrender_mode blend_mix, depth_draw_never, shadows_disabled;\nuniform float k = 0.0;\nuniform float beat = 0.0;\n"

## Skin and armour: the pattern sits on the texture's own map, so it moves with the body.
const BODY := HEAD + NOISE + "void fragment() {
	float n = fb(UV * 17.0);
	float wet = smoothstep(0.74 - 0.13 * k, 0.77 - 0.13 * k, n);
	float dirt = smoothstep(0.35, 0.75, fb(UV * 5.0 + 20.0)) * 0.26;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = mix(vec3(0.11, 0.07, 0.05), mix(vec3(0.34, 0.012, 0.01), vec3(0.16, 0.0, 0.0), n2(UV * 60.0)), wet);
	ROUGHNESS = mix(0.95, 0.28, wet);
	SPECULAR = 0.5 * wet;
	float glow = rim * (0.25 + 0.75 * beat);
	EMISSION = vec3(1.0, 0.07, 0.03) * glow * 1.5 * k;
	ALPHA = clamp(max(max(dirt, wet * 0.93), glow * 0.8) * k, 0.0, 1.0);
}
"
## A blade, a mace, a spear: t runs from the hand (0) to the tip (1).
const WEAPON := HEAD + "uniform vec3 grip;\nuniform vec3 along = vec3(0.0, 1.0, 0.0);\nuniform float far = 1.0;\nvarying vec3 lp;\n" + NOISE + "void vertex() { lp = VERTEX; }
void fragment() {
	vec3 v = (lp - grip) / far;
	float t = dot(v, along);
	vec3 off = v - along * t;
	float side = (off.x + off.y * 1.7 + off.z * 2.3) * 26.0;
	float n = fb(vec2(side, t * 5.0));
	float where_ = smoothstep(0.12, 0.42, t);
	float wet = smoothstep(0.60 - 0.16 * where_, 0.64 - 0.16 * where_, n) * where_;
	float run = smoothstep(0.75, 1.0, sin((t - TIME * 0.35) * 14.0 + side)) * wet;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(0.42, 0.015, 0.012), vec3(0.2, 0.0, 0.0), n);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	float glow = (rim * 0.8 + 0.25) * where_ * (0.15 + 0.85 * beat);
	EMISSION = (vec3(1.0, 0.16, 0.04) * glow * 1.3 + vec3(0.35, 0.02, 0.01) * run) * k;
	ALPHA = clamp(max(wet * 0.95, glow * 0.75) * k, 0.0, 1.0);
}
"
## A shield: cracks over its whole face (the lines between cells), embers in them.
const SHIELD := HEAD + "uniform vec3 mid;\nuniform vec3 ax = vec3(1.0, 0.0, 0.0);\nuniform vec3 ay = vec3(0.0, 1.0, 0.0);\nuniform float far = 1.0;\nvarying vec3 lp;\n" + NOISE + "void vertex() { lp = VERTEX; }
void fragment() {
	vec2 p = vec2(dot(lp - mid, ax), dot(lp - mid, ay)) / far;
	vec2 q = p * 5.2 + (vec2(fb(p * 9.0), fb(p * 9.0 + 5.0)) - 0.5) * 0.7;
	vec2 c = floor(q);
	float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = c + vec2(float(x), float(y));
		float d = length(g + vec2(h2(g), h2(g + 17.0)) - q);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	float line = b - a;
	float wide = 0.05 + 0.07 * n2(p * 7.0 + 3.0);
	float crack = 1.0 - smoothstep(wide * k, wide * k + 0.03, line);
	float core = 1.0 - smoothstep(0.0, wide * 0.7, line);
	float heat = (1.0 - smoothstep(0.0, 0.3, line)) * beat;
	float wet = smoothstep(0.68, 0.71, fb(p * 6.0 + 11.0));
	ALBEDO = mix(vec3(0.3, 0.01, 0.01), vec3(0.03, 0.015, 0.01), crack);
	ROUGHNESS = mix(0.3, 1.0, crack);
	EMISSION = vec3(1.0, 0.26, 0.05) * (core * (0.35 + 1.9 * beat) + heat * 0.45) * k;
	ALPHA = clamp(max(max(crack, wet * 0.9), heat * 0.35) * k, 0.0, 1.0);
}
"
## The player's screen: colour drains, blood creeps in from the edges like veins, and the
## picture gives a small pull with each beat. It covers the arena only, never the buttons.
const SCREEN := "shader_type canvas_item;\nuniform float k = 0.0;\nuniform float beat = 0.0;\n" + NOISE + "void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c * vec2(1.05, 1.15)) * 1.55;
	vec2 uv = 0.5 + c * (1.0 - 0.012 * beat * k);
	float s = 0.0035 * beat * k * r;
	vec3 col = vec3(texture(TEXTURE, uv + c * s).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - c * s).b);
	float g = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(g) * vec3(1.06, 0.93, 0.9), 0.5 * k);
	vec2 a = c * vec2(1.78, 0.8);
	float n = fb(a * 7.0);
	float vein = 1.0 - smoothstep(0.0, 0.055, abs(fb(a * 9.0 + 31.0) - 0.5));
	float edge = smoothstep(0.80 - 0.10 * beat, 1.42, r + (n - 0.5) * 0.42);
	float blood = clamp(edge * 0.95 + vein * edge * 0.75 * (1.0 - edge) * 2.0, 0.0, 1.0) * k;
	col = mix(col, mix(vec3(0.42, 0.0, 0.0), vec3(0.13, 0.0, 0.0), clamp(edge + n * 0.4 - 0.2, 0.0, 1.0)), blood * 0.92);
	COLOR = vec4(col, 1.0);
}
"
static var _codes := {}

var f: Fighter3D
var world: Node3D
var k := 0.0
var beat := 0.0
var t := 0.0
var drop_t := 0.0
var walked := 0.0
var last_at := Vector3.ZERO
var cracked := false
var mats: Array = []          # [mesh, material]
var tip: Node3D = null        # the weapon's mesh, and where its tip is on it
var tip_at := Vector3.ZERO
var _axis_bones: Array = []   # [bone, share]

static func shader(code: String) -> Shader:
	if not _codes.has(code):
		var sh := Shader.new()
		sh.code = code
		_codes[code] = sh
	return _codes[code]

## The first use of a shader makes a phone stumble: each is drawn once, unseen, at the start.
static func warm(into: Node3D, at: Vector3, box: CanvasItem) -> void:
	var scr := ShaderMaterial.new()
	scr.shader = shader(SCREEN)
	box.material = scr
	var holder := Node3D.new()
	into.add_child(holder)
	holder.global_position = at
	for code in [BODY, WEAPON, SHIELD]:
		var mi := MeshInstance3D.new()
		mi.mesh = QuadMesh.new()
		(mi.mesh as QuadMesh).size = Vector2.ONE * 0.02
		var m := ShaderMaterial.new()
		m.shader = shader(code)
		mi.material_override = m
		holder.add_child(mi)
	holder.create_tween().tween_callback(func():
		if box.material == scr:
			box.material = null
		holder.queue_free()).set_delay(0.3)

static func low(who: Fighter3D) -> bool:
	return who != null and who.alive() and who.hp <= who.max_hp * LINE

static func add(who: Fighter3D, into: Node3D) -> LastBreath3D:
	var sk = who.holder.get_meta("skel") if who.holder.has_meta("skel") else null
	if not sk is Skeleton3D:
		return null
	var b := LastBreath3D.new()
	b.name = "LastBreath"
	b.f = who
	b.world = into
	b.last_at = who.holder.global_position
	sk.add_child(b)
	sk.move_child(b, 0)      # before the gaze and the blade's own floor, which work on the result
	for nm in BACK:
		var i := Char3D.bone(sk, nm)
		if i >= 0:
			b._axis_bones.append([i, float(BACK[nm])])
	b._dress()
	return b

func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code)
	return m

## One overlay for each mesh he is made of: body, weapon, shield.
func _dress() -> void:
	var held := {}
	for slot in ["weapon", "shield"]:
		if not f.holder.has_meta("attach_" + slot):
			continue
		var pivot: Node3D = f.holder.get_meta("attach_" + slot)
		var two: bool = slot == "shield" and bool((f.holder.get_meta("def", {}) as Dictionary).get("two_swords", false))
		for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
			held[mi] = true
			if mi.mesh == null:
				continue
			var box := mi.mesh.get_aabb()
			var m: ShaderMaterial
			if slot == "weapon" or two:
				m = _mat(WEAPON)
				var hand := mi.global_transform.affine_inverse() * (pivot.get_parent() as Node3D).global_position
				var long := box.get_longest_axis()
				var a := box.get_center() + long * box.get_longest_axis_size() * 0.5
				var c := box.get_center() - long * box.get_longest_axis_size() * 0.5
				var end := a if a.distance_to(hand) > c.distance_to(hand) else c
				var way := long if end == a else -long
				var from := end - way * absf((end - hand).dot(way))
				m.set_shader_parameter("grip", from)
				m.set_shader_parameter("along", way)
				m.set_shader_parameter("far", maxf(0.0001, end.distance_to(from)))
				if slot == "weapon":
					tip = mi
					tip_at = end
			else:
				m = _mat(SHIELD)
				var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
				ax.remove_at(box.size.min_axis_index())
				m.set_shader_parameter("mid", box.get_center())
				m.set_shader_parameter("ax", ax[0])
				m.set_shader_parameter("ay", ax[1])
				m.set_shader_parameter("far", maxf(0.0001, box.get_longest_axis_size()))
			mats.append([mi, m])
	for mi: MeshInstance3D in f.holder.find_children("*", "MeshInstance3D", true, false):
		if not held.has(mi) and mi.skin != null:
			mats.append([mi, _mat(BODY)])

func _show(on: bool) -> void:
	for p in mats:
		var mi: MeshInstance3D = p[0]
		if not is_instance_valid(mi):
			continue
		var o := mi.material_overlay
		if not on:
			if o == p[1]:
				mi.material_overlay = null
			elif o != null and o.next_pass == p[1]:
				o.next_pass = null
		elif o == null:
			mi.material_overlay = p[1]
		elif o != p[1] and o.next_pass == null:     # the ultimate's glow is on it already
			o.next_pass = p[1]

## Every frame of the fight. False when nothing of it is on him.
func step(dt: float) -> bool:
	var on := low(f)
	var dead := not f.alive() and k > 0.0
	k = move_toward(k, 1.0 if on or dead else 0.0, dt * 1.6)
	if k <= 0.0:
		if cracked:
			cracked = false
			_show(false)
		active = false
		return false
	active = not dead
	t += dt
	var p := fmod(t, BEAT) / BEAT
	# two knocks close together, then a rest
	beat = 0.0 if dead else maxf(exp(-p * 9.0), 0.7 * exp(-absf(p - 0.27) * 14.0))
	if not cracked:
		cracked = true
		_show(true)
		splinter(1.6)
		Sfx.play("shield_crack")
	else:
		_show(true)
	for m in mats:
		m[1].set_shader_parameter("k", k)
		m[1].set_shader_parameter("beat", beat)
	if dead or Bits3D.lite or world == null:
		return true
	drop_t -= dt
	if drop_t <= 0.0:
		drop_t = randf_range(0.16, 0.34)
		if tip != null and is_instance_valid(tip) and randf() < 0.6:
			_drop(tip.global_transform * tip_at)
		else:
			_drop(f.chest() + Vector3(randf_range(-0.22, 0.22), randf_range(-0.35, 0.1), randf_range(-0.22, 0.22)))
	walked += last_at.distance_to(f.holder.global_position)
	last_at = f.holder.global_position
	if walked > 0.55:
		walked = 0.0
		stain(last_at + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), randf_range(0.14, 0.3))
	return true

## Chips off the shield (or off the armour of a man without one).
func splinter(big := 1.0) -> void:
	if world == null or not f.holder.is_inside_tree():
		return
	var at := f.chest() + f.forward() * 0.45
	if f.holder.has_meta("attach_shield"):
		at = (f.holder.get_meta("attach_shield") as Node3D).global_position + f.forward() * 0.12
	for i in (4 if Bits3D.lite else int(9 * big)):
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(randf_range(0.03, 0.07), randf_range(0.06, 0.16), 0.02)
		mi.mesh = m
		var c := StandardMaterial3D.new()
		c.albedo_color = Color(0.36, 0.22, 0.11).lerp(Color(0.6, 0.56, 0.5), randf())
		mi.material_override = c
		world.add_child(mi)
		_fly(mi, at, f.forward() * randf_range(0.8, 2.6) + Vector3(randf_range(-1.8, 1.8), randf_range(1.2, 3.4), randf_range(-1.8, 1.8)), 1.6)

func _drop(at: Vector3) -> void:
	if at.y < 0.05:
		return
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = randf_range(0.012, 0.024)
	m.height = m.radius * 3.2
	m.radial_segments = 6
	m.rings = 3
	mi.mesh = m
	mi.material_override = _blood_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = at
	var fall := sqrt(2.0 * at.y / 9.8)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position:y", 0.02, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if randf() < 0.5:
			stain(Vector3(at.x, 0, at.z), randf_range(0.05, 0.11))
		mi.queue_free())

static var _bm: StandardMaterial3D = null
static func _blood_mat() -> StandardMaterial3D:
	if _bm == null:
		_bm = StandardMaterial3D.new()
		_bm.albedo_color = Color(0.27, 0.012, 0.01)
		_bm.roughness = 0.2
	return _bm

## A flat drop of blood on the sand; it dries away.
func stain(at: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 0.004
	m.radial_segments = 9
	m.rings = 1
	mi.mesh = m
	mi.material_override = _blood_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = Vector3(at.x, 0.022, at.z)
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(0.3, 1, 0.3 * randf_range(0.6, 1.0))
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.0, 1.0, randf_range(0.55, 0.95)), 0.18)
	tw.tween_interval(5.0)
	tw.tween_property(mi, "scale", Vector3(0.01, 1.0, 0.01), 1.6)
	tw.tween_callback(mi.queue_free)

func _fly(mi: MeshInstance3D, at: Vector3, v: Vector3, life: float) -> void:
	mi.global_position = at
	var spin := Vector3(randf(), randf(), randf()) * 14.0
	var tw := mi.create_tween()
	tw.tween_method(func(s: float):
		var q := at + v * s + Vector3(0, -4.9 * s * s, 0)
		if q.y > 0.03:
			mi.global_position = q
			mi.rotation = spin * s
		else:
			mi.global_position.y = 0.03, 0.0, life, life)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(mi.queue_free)

## The bent back and the hard breath, on top of whatever move he plays.
func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or k <= 0.0 or f == null or not f.alive():
		return
	# a blow, a leap or an ultimate keeps its own shape: he only stoops between them
	if f.downed():
		return
	var calm := 1.0 if f.state == "free" else 0.35
	var bend := (STOOP + 0.075 * sin(t * TAU / 1.05)) * k * calm
	var ax := (sk.global_basis.inverse() * f.holder.global_basis.x).normalized()
	for b in _axis_bones:
		var i: int = b[0]
		var g := sk.get_bone_global_pose(i)
		var par := sk.get_bone_parent(i)
		var pg := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
		var turned := Basis(ax, bend * float(b[1])) * g.basis.orthonormalized()
		sk.set_bone_pose_rotation(i, (pg.orthonormalized().inverse() * turned).get_rotation_quaternion())
