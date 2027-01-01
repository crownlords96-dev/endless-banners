class_name Lion3D
extends Ult3D
## Arslan's ultimate, "Lion of Manzikert" (his name means lion): dusk falls, a lion made of
## living fire grows out of the sand beside him, as tall as two men, roars, leaps high over the
## field and comes down on the opponent. Where it lands the sand burns, then it goes up in flames.
##
## The body and its clips are the beast of assets/3d/fx/bruce_ult_lion.glb; what makes it fire
## is here: the surface is molten, two shells of flame lick over it, and tongues of Blaze3D
## stand in its mane, along its back and on its tail.

const CATCH := 2.9
const SIZE := 2.6             # the model is 1.9 long: five metres
const FEET := 0.57            # from its middle down to the sand
const ROAR := 0.55            # it stands and roars...
const CROUCH := 0.28          # ...gathers itself...
const LEAP := 0.5             # ...flies...
const STAY := 0.95            # ...and stands over him burning
const FIRE := Color(1.0, 0.5, 0.14)
const DUSK := {"back": Color(0.03, 0.035, 0.09), "amb": Color(0.44, 0.5, 0.78), "amb_e": 0.36,
	"fog": Color(0.1, 0.11, 0.22), "sun": Color(0.66, 0.74, 1.0), "sun_e": 0.42, "ring": Color(0.14, 0.15, 0.3)}

## CUSTOM0 is where the point sits on the still model (the noise must not swim as it moves)
## and how much mane is there. "grown" 0..1 from the paws up, "leave" 0..1 eats it from the paws.
const NOISE := "
uniform float grown = 0.0;
uniform float leave = 0.0;
varying vec3 q;
varying float mane;
varying float far;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1130, 0.0973)); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
// how far inside the burning edge this point is: below 0 there is no lion
float edge(float n) {
	float y = (q.y + 0.57) / 1.15;
	return min(grown * 1.35 - y - n * 0.3, y + n * 0.3 - leave * 1.45 + 0.02);
}
bool close_by(vec2 px) { return fract(52.98 * fract(dot(px, vec2(0.0671, 0.00584)))) >= smoothstep(1.4, 3.6, far); }
"
const BODY := "shader_type spatial;
render_mode cull_back;
uniform sampler2D pic : source_color;
" + NOISE + "
void vertex() {
	q = CUSTOM0.xyz;
	mane = CUSTOM0.w;
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	float n = n3(q * 9.0 - vec3(0.0, TIME * 1.1, 0.0)) * 0.6 + n3(q * 21.0 - vec3(0.0, TIME * 2.2, 0.0)) * 0.4;
	float e = edge(n);
	if (e < 0.0 || close_by(FRAGCOORD.xy)) discard;
	float lum = dot(texture(pic, UV).rgb, vec3(0.3, 0.55, 0.15));
	float shape = smoothstep(0.1, 0.6, lum);
	vec3 nn = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	float lit = 0.5 + 0.5 * dot(nn, normalize(vec3(0.3, 0.85, 0.2)));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	// dark coal in the folds, thin veins of molten gold, the edge of it aflame
	float vein = smoothstep(0.035, 0.0, abs(n - 0.5));
	float hot = shape * (0.15 + 0.5 * lit) + vein * 0.3 + rim * 0.42 + mane * 0.1 * lit + smoothstep(0.1, 0.0, e) * 0.9;
	vec3 c = mix(vec3(0.07, 0.006, 0.004), vec3(0.62, 0.07, 0.0), smoothstep(0.2, 0.5, hot));
	c = mix(c, vec3(1.0, 0.3, 0.02), smoothstep(0.52, 0.78, hot));
	c = mix(c, vec3(1.0, 0.66, 0.14), smoothstep(0.82, 1.1, hot));
	c = mix(c, vec3(1.0, 0.93, 0.62), smoothstep(1.15, 1.5, hot));
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	EMISSION = c * 1.15;
}"
## Flame that stands off the body: each shell a little further out, torn by noise that climbs.
const FUR := "shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float out_by = 0.05;
uniform float cut = 0.5;
" + NOISE + "
void vertex() {
	q = CUSTOM0.xyz;
	mane = CUSTOM0.w;
	float n = n3(q * 7.0 - vec3(0.0, TIME * 2.4, 0.0) + out_by * 40.0);
	float reach = out_by * (0.3 + 0.2 * mane) * (0.35 + 1.3 * n);
	VERTEX += NORMAL * reach + (inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0)) * reach * 1.5;
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	float n = n3(vec3(q.x * 17.0, q.y * 5.0 - TIME * 3.0, q.z * 17.0)) * 0.6 + n3(vec3(q.x * 36.0, q.y * 10.0 - TIME * 5.0, q.z * 36.0) + 5.0) * 0.4;
	float left = n - cut - 0.1 * (1.0 - mane);
	if (left < 0.0 || edge(n) < 0.0 || close_by(FRAGCOORD.xy)) discard;
	vec3 c = mix(vec3(0.8, 0.1, 0.0), vec3(1.0, 0.33, 0.01), smoothstep(0.02, 0.07, left));
	c = mix(c, vec3(1.0, 0.62, 0.08), smoothstep(0.11, 0.17, left));
	c = mix(c, vec3(1.0, 0.9, 0.5), smoothstep(0.23, 0.3, left));
	ALBEDO = c * 1.15;
}"

## The mane, the tuft of the tail and the back stand in licks of flame: thin solid locks that
## wave, yellow at the root and red at the tip. UV.y runs from root (0) to tip (1).
const LICK := "shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float k = 0.0;
varying float y;
varying float seed;
varying float far;
void vertex() {
	seed = INSTANCE_CUSTOM.x * 61.0;
	y = UV.y;
	float t = TIME * 1.15;
	float live = 0.72 + 0.28 * sin(t * 11.0 + seed) * sin(t * 6.3 + seed * 1.7);
	VERTEX.x += (sin(t * 9.0 + seed - y * 4.2) * 0.2 + sin(t * 15.0 + seed * 2.0 - y * 7.0) * 0.09) * y * y;
	VERTEX.z += sin(t * 7.7 + seed * 1.3 - y * 3.6) * 0.18 * y * y;
	VERTEX.y *= live;
	VERTEX *= k;
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	if (fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) >= smoothstep(1.4, 3.6, far)) discard;
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float hot = (1.0 - y) * 0.95 + face * 0.3 - 0.12;
	vec3 c = mix(vec3(0.6, 0.05, 0.0), vec3(1.0, 0.24, 0.01), smoothstep(0.1, 0.35, hot));
	c = mix(c, vec3(1.0, 0.55, 0.05), smoothstep(0.45, 0.7, hot));
	c = mix(c, vec3(1.0, 0.86, 0.4), smoothstep(0.85, 1.05, hot));
	ALBEDO = c * 1.15;
}"

static var _locks: Array = []    # [bone, place, way, length] on the still model
static var _lock: ArrayMesh
static var _mesh: ArrayMesh      # the beast with CUSTOM0
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var home := Vector3.ZERO
var land := Vector3.ZERO
var root: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var mats: Array = []
var bones: Array = []         # [bone, place in the bone]
var tongues: MultiMeshInstance3D
var tongue_m: ShaderMaterial
var light: OmniLight3D
var ground: Blaze3D           # the sand that burns where it landed
var trail := 0.0
var roared := false
var was := Vector3.ZERO
var drift := Vector3.ZERO     # the flames lag behind it
var hum: AudioStreamPlayer
var eyes: Array = []
var def_eyes: Array = []

static func wake(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Lion3D:
	var s := Lion3D.new()
	s.tint = Color(1.0, 0.36, 0.1)
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.def_eyes = (battle.ULTS["robert_bruce"] as Dictionary).get("eyes", [])
	s._make(String(def["model"]))
	who.cast(s.show_t + ROAR + CROUCH + LEAP + 0.2)
	who.play("guard", 1.0, 0.18)
	Sfx.play("fire_catch")
	return s

static func _with_places(src: Mesh) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c := PackedFloat32Array()
	c.resize(v.size() * 4)
	for i in v.size():
		var p := v[i]
		# the mane: a thick collar round the neck and over the head, not the face, legs or belly
		var m := smoothstep(0.08, 0.26, p.z) * (1.0 - smoothstep(0.5, 0.62, p.z)) * smoothstep(-0.16, 0.02, p.y)
		m = maxf(m, 0.55 * smoothstep(0.34, 0.46, p.y) * (1.0 - smoothstep(-0.6, -0.5, p.z)))     # the tuft of the tail
		c[i * 4] = p.x
		c[i * 4 + 1] = p.y
		c[i * 4 + 2] = p.z
		c[i * 4 + 3] = m
	a[Mesh.ARRAY_CUSTOM0] = c
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bo.size() / v.size()
	_locks.clear()
	var step := 131      # a prime: points from everywhere, the same on every phone
	for j in v.size():
		var i := (j * step) % v.size()
		var p := v[i]
		var tail := p.z < -0.5 and p.y > 0.36
		var back := absf(p.x) < 0.05 and p.y > 0.02 and p.z < 0.1 and p.z > -0.45 and nor[i].y > 0.6
		if not (c[i * 4 + 3] > 0.5 or back) or p.z > 0.56:
			continue
		var clear := true
		for l: Array in _locks:
			if (l[1] as Vector3).distance_to(p) < (0.055 if tail else 0.1 if back else 0.085):
				clear = false
				break
		if not clear:
			continue
		var top := i * per
		for w in per:
			if we[i * per + w] > we[top]:
				top = i * per + w
		var way := (nor[i] + Vector3(0, 0.25, -0.75)).normalized() if not tail else (nor[i] * 0.7 + Vector3(0, 0.6, -0.5)).normalized()
		_locks.append([bo[top], p - nor[i] * 0.02, way, 0.19 if tail else 0.1 if back else lerpf(0.24, 0.38, smoothstep(-0.1, 0.4, p.y))])
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out

## A lock of flame, 1 long: round and thick near the root, bent, sharp at the tip.
static func _lick() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, 0.1], [0.12, 0.17], [0.3, 0.19], [0.5, 0.145], [0.7, 0.085], [0.87, 0.035], [1.0, 0.0]]
	for r in rows.size():
		var y := float(rows[r][0])
		for i in 9:
			var a := TAU * i / 8.0
			st.set_uv(Vector2(i / 8.0, y))
			st.add_vertex(Vector3(cos(a) * float(rows[r][1]) + 0.16 * y * y, y, sin(a) * float(rows[r][1]) * 0.75))
	for r in rows.size() - 1:
		for i in 8:
			var o := r * 9 + i
			for x: int in [o, o + 9, o + 1, o + 1, o + 9, o + 10]:
				st.add_index(x)
	st.generate_normals()
	return st.commit()

func _make(path: String) -> void:
	root = (load(path) as PackedScene).instantiate()
	root.visible = false
	root.scale = Vector3.ONE * SIZE
	add_child(root)
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	ap = root.find_children("*", "AnimationPlayer", true, false)[0]
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var pic: Texture2D = (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	if _mesh == null:
		_mesh = _with_places(mi.mesh)
	mi.mesh = _mesh
	var body := Blaze3D.mat("lion_body", BODY)
	body.set_shader_parameter("pic", pic)
	mi.material_override = body
	mi.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	mats.append(body)
	for s: Array in [[0.035, 0.47], [0.085, 0.56]].slice(0, 1 if Bits3D.lite else 2):
		var fur := Blaze3D.mat("lion_fur", FUR)
		fur.set_shader_parameter("out_by", s[0])
		fur.set_shader_parameter("cut", s[1])
		var shell := MeshInstance3D.new()
		shell.mesh = _mesh
		shell.skin = mi.skin
		shell.material_override = fur
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.custom_aabb = mi.custom_aabb
		mi.get_parent().add_child(shell)
		shell.transform = mi.transform
		shell.skeleton = shell.get_path_to(sk)
		mats.append(fur)
	tongue_m = Blaze3D.mat("lion_lick", LICK)
	tongue_m.set_shader_parameter("k", 0.0)
	if _lock == null:
		_lock = _lick()
	var few := 2 if Bits3D.lite else 1
	for i in range(0, _locks.size(), few):
		var l: Array = _locks[i]
		var g := sk.get_bone_global_rest(l[0]).affine_inverse()
		bones.append([l[0], g * (l[1] as Vector3), g.basis * (l[2] as Vector3), float(l[3]) * (1.0 if few == 1 else 1.25)])
	tongues = Blaze3D.many(self, _lock, tongue_m, bones.size())
	tongues.custom_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 16, 32))
	for i in bones.size():
		tongues.multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 0, 0, 0))
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.97, 0.8)
	for at: Vector3 in def_eyes:
		var n := Sign3D._on_head(root, at)
		var ball := SphereMesh.new()
		ball.radius = 0.026
		ball.height = 0.04
		ball.radial_segments = 8
		ball.rings = 4
		Bits3D._part(n, ball, hot)
		eyes.append(n)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.18)
	light.omni_range = 9.0
	light.light_energy = 0.0
	light.light_specular = 0.2
	add_child(light)
	hum = Blaze3D.hum(self)

func _clip(n: String, secs: float, blend := 0.12) -> void:
	ap.play(n, blend, ap.get_animation(n).length / secs)

func _grown(k: float, gone := 0.0) -> void:
	for e: Node3D in eyes:
		e.visible = k > 0.85 and gone < 0.4
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("grown", k)
		m.set_shader_parameter("leave", gone)

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "roar", "crouch", "leap"]:
		unmark()
		go("fade")
	match phase:
		"come":
			_come(dt)
		"roar":
			_roar()
		"crouch":
			mark(pt, CATCH, 1.0)
			if clock >= CROUCH:
				go("leap")
				_clip("leap", LEAP, 0.06)
				Sfx.play("wind")
				Bits3D.dirt(world, home, 16, 1.5)
		"leap":
			_leap(dt)
		"stay":
			_grown(1.0)
			if clock >= STAY:
				go("fade")
		"fade":
			var k := clampf(clock / 0.6, 0.0, 1.0)
			_grown(1.0, k)
			tongue_m.set_shader_parameter("k", 1.0 - k)
			light.light_energy = 3.2 * (1.0 - k)
			if k >= 1.0:
				root.visible = false
				go("leave")
		"leave":
			if clock > 1.1:
				queue_free()
	if ground != null:
		ground.warm(clampf(1.0 - clock / 1.0, 0.0, 1.0) if phase == "leave" else 1.0)
	_flames(dt)
	if phase != "leave" and phase != "fade":
		dark = move_toward(dark, 1.0, dt * 1.7)
	else:
		dark = move_toward(dark, 0.0, dt * 1.1)
	day(DUSK, dark)

func _flames(dt: float) -> void:
	if not root.visible:
		return
	if was == Vector3.ZERO:
		was = root.global_position
	var v := (root.global_position - was) / maxf(dt, 0.001)
	was = root.global_position
	drift = drift.lerp(v, minf(1.0, dt * 9.0))
	var into := global_transform.affine_inverse()
	var blown := Vector3.UP * 0.35 - drift * 0.07
	var body := sk.global_transform
	for i in bones.size():
		var pose := body * sk.get_bone_global_pose(bones[i][0])
		var p: Vector3 = pose * (bones[i][1] as Vector3)
		var up := ((pose.basis * (bones[i][2] as Vector3)).normalized() + blown).normalized()
		var h := float(bones[i][3]) * SIZE * (1.0 + drift.length() * 0.035)
		var w := float(bones[i][3]) * SIZE * 0.72
		var x := up.cross(Vector3(0.1, 0.03, 1.0)).normalized()
		tongues.multimesh.set_instance_transform(i, into * Transform3D(Basis(x * w, up * h, x.cross(up) * w), p))
	light.global_position = root.global_position + Vector3(0, 1.2, 0)
	if hum != null:
		hum.volume_db = lerpf(-34.0, -6.0, clampf(light.light_energy / 3.2, 0.0, 1.0))

## Where it grows: at his left, a little ahead of him, clear of his camera and of the wall.
func _home() -> void:
	var line := pt - at_me()
	line.y = 0.0
	line = line.normalized() if line.length() > 0.3 else f.forward()
	var side := Vector3(line.z, 0, -line.x)
	var best := -INF
	for s: float in [1.0, -1.0]:
		var p := at_me() + side * 3.0 * s + line * 0.4
		var score := -maxf(0.0, p.length() - 11.0) * 4.0 + (0.5 if s > 0.0 else 0.0)
		if score > best:
			best = score
			home = p
	if home.length() > 11.0:
		home = home.normalized() * 11.0
	_face(pt)
	root.global_position = home + Vector3(0, FEET * SIZE, 0)

func _face(to: Vector3, tip := 0.0) -> void:
	var d := to - home
	root.basis = (Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, tip)).scaled(Vector3.ONE * SIZE)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 1.0:
			var to := settle(pt, clock - show_t)
			if to != Vector3.INF:
				pt = to
				fixed = true
	if not root.visible and k > 0.12:
		root.visible = true
		_home()
		_clip("gather", show_t * 0.9, 0.0)
		Bits3D.ring(world, home + Vector3(0, 0.1, 0), FIRE, 3.4, 0.5)
	if root.visible:
		var g := clampf((k - 0.12) / 0.8, 0.0, 1.0)
		_face(pt)
		_grown(g)
		tongue_m.set_shader_parameter("k", smoothstep(0.35, 1.0, g))
		light.light_energy = 3.2 * g
		# fire runs together out of the sand under it
		trail -= dt
		if trail <= 0.0 and g < 0.9:
			trail = 0.05
			var a := randf() * TAU
			Blaze3D.wisp(world, home + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.4, 2.1), randf_range(0.5, 1.0), 0.4)
	mark(pt, CATCH, k)
	war.shake = maxf(war.shake, 0.14 * k)
	if k >= 1.0 and fixed:
		go("roar")
		_clip("proud", 3.0, 0.15)

func _roar() -> void:
	_grown(1.0)
	mark(pt, CATCH, 1.0)
	if not roared:
		roared = true
		Sfx.play("roar")
		f.cur = ""
		f.play("skill1", 1.2, 0.1)
		war.shake = maxf(war.shake, 0.5)
		var d := (pt - home).normalized()
		for i in 7:       # its breath
			Blaze3D.wisp(world, home + d * (2.7 + 0.35 * i) + Vector3(randf_range(-0.3, 0.3), 2.0, randf_range(-0.3, 0.3)), 0.5 + 0.12 * i, 0.3 + 0.05 * i)
	if clock >= ROAR:
		go("crouch")
		_clip("gather", CROUCH, 0.1)
		land = pt - (pt - home).normalized() * 0.9

func _leap(dt: float) -> void:
	var k := clampf(clock / LEAP, 0.0, 1.0)
	var at := home.lerp(land, k)
	at.y = FEET * SIZE + sin(PI * k) * 3.1
	root.global_position = at
	_face(pt, lerpf(-0.5, 0.55, k))
	mark(pt, CATCH, 1.0)
	trail -= dt
	if trail <= 0.0:
		trail = 0.04
		Blaze3D.wisp(world, at - (pt - home).normalized() * 1.6 + Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), randf_range(-0.5, 0.5)), randf_range(0.9, 1.5), 0.4)
	if k >= 1.0:
		_land()
		go("stay")

func _land() -> void:
	unmark()
	home = land
	root.global_position = land + Vector3(0, FEET * SIZE, 0)
	_face(pt + (pt - land).normalized())
	_clip("proud", 2.6, 0.18)
	Sfx.play("ult_boom")
	Sfx.play("fire")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.15)
	Bits3D.flash(world, pt + Vector3(0, 1.2, 0), FIRE, 5.0, 0.4)
	Bits3D.ring(world, pt + Vector3(0, 0.12, 0), FIRE, 4.4, 0.5)
	Blaze3D.fireball(world, pt + Vector3(0, 0.2, 0), 0.48)
	for i in 8:
		var a := TAU * i / 8.0
		Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * 1.5, 10, 1.7)
	# the sand burns in a ring round him
	var spots: Array = []
	for i in 14:
		var a := TAU * i / 14.0 + randf_range(-0.15, 0.15)
		spots.append([Vector3(cos(a), 0, sin(a)) * randf_range(2.1, 2.8), randf_range(0.5, 0.8), randf_range(0.6, 1.2)])
	ground = Blaze3D.lit(self, pt, spots, Vector3(2.4, 0.9, 2.4), 6, 30)
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

func _exit_tree() -> void:
	day(DUSK, 0.0)
