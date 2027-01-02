class_name Ghost3D
extends RefCounted
## The map's black ghosts: soldiers who lost their banner. Any built fighter becomes one:
## a smoke-black body that frays into mist at the legs, two eyes of one cold colour, no
## emblem and no colour of his own. They come up out of the black mist one after another.

const EYE := Color(0.72, 0.9, 1.0)
const HIT := Color(0.62, 0.56, 0.86)          # what his blows throw off: shades of this only
const RISE_T := 1.1
const DEPTH := 2.3

const CODE := "shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
uniform vec3 rim_col : source_color = vec3(0.45, 0.42, 0.62);
uniform float feet = 0.0;
uniform float fade = 0.0;
varying float h;
varying vec3 wp;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = wp.y - feet;
}
void fragment() {
	// the legs fray into smoke: more and more of him is missing towards the ground
	float gone = 1.0 - smoothstep(0.05, 0.75, h + 0.12 * sin(wp.x * 9.0 + TIME * 2.0) * sin(wp.z * 8.0 - TIME * 1.6));
	gone = max(gone * 0.85, fade);
	if (hash(wp * 46.0 + vec3(0.0, TIME * 7.0, 0.0)) < gone) discard;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	ALBEDO = vec3(0.012, 0.012, 0.018);
	ROUGHNESS = 1.0;
	EMISSION = rim_col * rim * 0.55;
}
"
## The chapter's boss keeps the look he was drawn with: his own picture, darkened, with the
## same fraying, and everything of him under `cut` (metres over his feet) is not there, so
## the rider grows out of his horse's back.
const CODE_OWN := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 rim_col : source_color = vec3(0.56, 0.52, 0.78);
uniform float cut = -9.0;
uniform float soft = 0.5;
uniform float fade = 0.0;
uniform float eye_k = 1.0;
varying float h;
varying vec3 wp;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = wp.y - NODE_POSITION_WORLD.y;
}
void fragment() {
	float gone = 1.0 - smoothstep(cut, cut + soft, h + 0.1 * sin(wp.x * 9.0 + TIME * 2.0) * sin(wp.z * 8.0 - TIME * 1.6));
	gone = max(gone, fade);
	if (hash(wp * 46.0 + vec3(0.0, TIME * 7.0, 0.0)) < gone) discard;
	vec3 t = texture(tex, UV).rgb;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// his eyes are the one bright cold colour in the picture: they shine by themselves
	float eye = smoothstep(0.16, 0.4, t.b - t.r) * smoothstep(0.45, 0.7, t.b);
	ALBEDO = t * 1.15 + vec3(0.01);
	ROUGHNESS = 1.0;
	EMISSION = t * 0.12 + rim_col * rim * 0.8 + vec3(0.6, 0.88, 1.0) * eye * 1.6 * eye_k;
}
"
const BOSS_ID := "keeper_well"
const HORSE := "res://assets/3d/chars/keeper_well_horse.glb"
const HORSE_LEN := 2.75        # metres, nose to tail
const SEAT := 0.42             # how far the rider is lifted so his hips sit on the horse's back
static var _code: Shader = null
static var _code_own: Shader = null

static func _own_mat(mi: MeshInstance3D, cut: float, soft: float) -> ShaderMaterial:
	if _code_own == null:
		_code_own = Shader.new()
		_code_own.code = CODE_OWN
	var m := ShaderMaterial.new()
	m.shader = _code_own
	var sm := mi.get_active_material(0) as BaseMaterial3D
	if sm != null:
		m.set_shader_parameter("tex", sm.albedo_texture)
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("soft", soft)
	mi.material_override = m
	mi.material_overlay = null
	return m

## The Keeper of the Well: the rider (a built "keeper_well" fighter) on his ghost horse.
## The horse has no bones: it glides on the smoke its legs fray into.
static func mount(holder: Node3D, rider = null) -> void:
	var mats: Array = []
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var body := mi.skin != null
		mats.append(_own_mat(mi, -9.0, 0.3))
	# a rider has no legs to stand on: they are folded away into his hips, whatever move he plays
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk != null:
		var lh := LegHide.new()
		for i in sk.get_bone_count():
			var n := String(sk.get_bone_name(i))
			if n.ends_with("LeftUpLeg") or n.ends_with("RightUpLeg"):
				lh.legs.append(i)
			elif n.ends_with("Hips"):
				lh.hips = i
			elif n.ends_with("Spine1"):
				lh.chest = i
			elif n.ends_with("Neck"):
				lh.neck = i
		sk.add_child(lh)
		holder.set_meta("seat", lh)
	for c in holder.get_children():
		if c is Node3D:
			(c as Node3D).position.y += SEAT
	var ps := load(HORSE) as PackedScene
	if ps != null:
		var horse: Node3D = ps.instantiate()
		horse.name = "Horse"
		holder.add_child(horse)
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
			var b := (horse.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
			mats.append(_own_mat(mi, 0.03, 0.4))
		var k := HORSE_LEN / maxf(0.01, maxf(box.size.x, box.size.z))
		horse.scale = Vector3.ONE * k
		horse.position = Vector3(0.0, -box.position.y * k, 0.12)
		# the shader measures height from the mesh's own middle, which is this far up
		for mi: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
			(mi.material_override as ShaderMaterial).set_shader_parameter("cut", 0.03 + box.position.y * k)
		var life := Horse.new()
		if life.setup(horse, holder):
			life.rider = rider
			horse.add_child(life)
			if holder.has_meta("seat"):
				holder.get_meta("seat").horse = life
			holder.set_meta("horse", life)
	holder.set_meta("trail_color", HIT)
	holder.set_meta("fx_pal", [HIT, HIT.darkened(0.35), HIT.lightened(0.3)])
	holder.set_meta("ghost_mats", mats)
	# a ghost's own ways, as the grey soldiers have them: he flickers, his eyes flare before a blow,
	# his head stays on his foe, and under a quarter of his health he is coming apart
	var ways := Rider.new()
	ways.holder = holder
	ways.who = rider
	ways.mats = mats
	ways.seat = holder.get_meta("seat") if holder.has_meta("seat") else null
	holder.add_child(ways)
	holder.set_meta("ways", ways)

## The grey soldier (Yahya's design, Jan 2 2027): his own greys, read from the colours on
## his faces' corners, each facet flat; legs fray into ash below the knee; the eyes shine.
const SOLDIER_ID := "ghost_soldier"
const WARDEN_ID := "ghost_warden"     # the boss of the temple on the Nile
const GREY := Color(0.74, 0.76, 0.8)
const CODE_GREY := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 rim_col : source_color = vec3(0.7, 0.78, 0.9);
uniform float cut = 0.12;
uniform float soft = 0.42;
uniform float fade = 0.0;
uniform float eye_k = 1.0;
uniform float tone = 1.0;
uniform float wave = 0.012;
uniform float dark = 0.0;
varying float h;
varying vec3 wp;
varying vec3 vc;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = wp.y - NODE_POSITION_WORLD.y;
	// the corner colours arrive darker than they were painted (made linear twice on the way in)
	vc = pow(COLOR.rgb, vec3(0.4545));
	// cloth (the warm greys) stirs in the air: more the lower it hangs. Moved in the world, by place, so a
	// corner shared by two facets goes one way.
	float cloth = smoothstep(0.015, 0.05, vc.r - vc.b) * smoothstep(1.9, 0.5, h);
	float ph = wp.x * 3.1 + wp.z * 2.7 + wp.y * 4.0;
	vec3 off = vec3(sin(TIME * 2.3 + ph), 0.25 * sin(TIME * 3.1 + ph * 1.7), cos(TIME * 1.9 + ph * 1.3)) * wave * cloth;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp + off, 1.0)).xyz;
}
void fragment() {
	float gone = 1.0 - smoothstep(cut, cut + soft, h + 0.07 * sin(wp.x * 9.0 + TIME * 2.0) * sin(wp.z * 8.0 - TIME * 1.6));
	gone = max(gone * 0.92, fade);
	if (hash(wp * 52.0 + vec3(0.0, TIME * 6.0, 0.0)) < gone) discard;
	// flat facets: the face's own normal, not the smoothed one
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(fn, VIEW) < 0.0) fn = -fn;
	NORMAL = fn;
	float rim = pow(1.0 - clamp(abs(dot(fn, VIEW)), 0.0, 1.0), 3.0);
	float eye = smoothstep(0.2, 0.45, vc.b - vc.r);
	vec3 body = mix(vc * tone, vc, eye);
	ALBEDO = body;
	ROUGHNESS = 1.0;
	// he carries a little light of his own, so he stays grey under the eclipse and at night
	EMISSION = (body * 0.3 + rim_col * rim * 0.2) * (1.0 - 0.9 * dark) + vec3(0.45, 0.85, 1.0) * eye * 2.2 * eye_k;
}
"
static var _code_grey: Shader = null
static var ash := false     # the grey soldier's mist is pale ash, not black
static func dress_grey(holder: Node3D, size := 1.0, who = null) -> ShaderMaterial:
	if _code_grey == null:
		_code_grey = Shader.new()
		_code_grey.code = CODE_GREY
	var m := ShaderMaterial.new()
	m.shader = _code_grey
	# what he holds is whole: the fray is measured from a piece's own place, and his sword's place is his hand,
	# so with the body's material everything under the hand was eaten away and he seemed to hold nothing
	var held: ShaderMaterial = m.duplicate()
	held.set_shader_parameter("cut", -50.0)
	held.set_shader_parameter("wave", 0.0)
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m if mi.skin != null else held
		mi.material_overlay = null
	holder.scale *= size
	ash = true
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk != null:
		var w := Wraith.new()
		w.name = "Wraith"
		w.holder = holder
		w.who = who
		w.mat = m
		w.held = held
		w.find(sk)
		# no two of them alike: his size, his grey, how he carries his head, and now and then an arm he has lost
		if size < 1.2:
			holder.scale *= randf_range(0.93, 1.08)
			w.lost_arm = randf() < 0.28
		m.set_shader_parameter("tone", randf_range(0.78, 1.1))
		m.set_shader_parameter("wave", 0.04 if size >= 1.4 else 0.014)   # the Warden's long cloak stirs more
		w.head_set = Vector3(randf_range(-0.06, 0.1), randf_range(-0.25, 0.25), randf_range(-0.3, 0.3))
		w.hunch = randf_range(-0.03, 0.12)
		sk.add_child(w)
		holder.set_meta("wraith", w)
	holder.set_meta("trail_color", GREY)
	holder.set_meta("fx_pal", [GREY, GREY.darkened(0.4), GREY.lightened(0.25)])
	holder.set_meta("ghost_mats", [m, held])
	return m

## Dresses a built fighter (Char3D.build's holder) as a ghost.
static func dress(holder: Node3D, size := 1.0) -> ShaderMaterial:
	if _code == null:
		_code = Shader.new()
		_code.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _code
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.material_overlay = null
	holder.scale *= size
	ash = false
	holder.set_meta("trail_color", HIT)
	holder.set_meta("fx_pal", [HIT, HIT.darkened(0.35), HIT.lightened(0.3)])
	holder.set_meta("ghost_mats", [m])
	_eyes(holder)
	return m

## How a ghost moves (Yahya, Jan 2 2027: "motions of their own, not like a human"). It
## works on top of the soldier's clips, every frame:
## - he does not walk: he hangs in the air, rising and falling, and his legs trail behind
##   him like rags, further the faster he is carried;
## - his whole body leans into the way he drifts, hunched, swaying like a thing on a string;
## - his head lolls to one side and now and then snaps to another angle; in a blow it
##   turns right round once, as no neck can;
## - his shield arm hangs dead and swings after him;
## - every few seconds he flickers: half of him is not there and he stands a hand's
##   breadth aside for a moment; when he is hurt he shudders.
## All of it is random in time and size, so two ghosts never move alike.
class Wraith extends SkeletonModifier3D:
	var holder: Node3D
	var who = null                 # his Fighter3D (state, guard), or null in a film
	var mat: ShaderMaterial
	var held: ShaderMaterial       # his sword's material: the same, without the fray

	func _fade(v: float) -> void:
		mat.set_shader_parameter("fade", v)
		if held != null:
			held.set_shader_parameter("fade", v)
	var b := {}                    # bone name -> index
	var t := 0.0
	var seed_t := 0.0
	var last_at := Vector3.ZERO
	var vel := Vector3.ZERO        # in his own frame: x to his side, z ahead
	var twitch := Vector3.ZERO     # the head's snapped angle, easing back
	var twitch_in := 2.0
	var flick := 0.0               # seconds left of a flicker
	var flick_in := 3.0
	var flick_side := 0.0
	var atk := 9.0                 # seconds since his blow began
	var was := ""
	var arm_w := 1.0
	var blow := 0                  # this blow's own shape: 0 the head turns round, 1 he drops from the air, 2 his whole body spins
	var blink_in := 4.0
	var blink := 0.0               # seconds left of a blink step
	var blink_to := Vector3.ZERO
	var blinked := false
	var bal := 1.0
	var lost_arm := false          # this one has no shield forearm
	var head_set := Vector3.ZERO   # how this one carries his head
	var hunch := 0.0
	var ash_in := 0.3
	var weak := false
	var frail := 0.0               # 0 whole .. 1 at a quarter of his health and under
	var eye_base := 1.0            # a copy's eyes are dimmer than the true one's
	var dark := 0.0                # 0..1: the place is dark, only his eyes show
	var pose := ""                 # a skill's own pose: "reach" (an arm out at the ground), "raise" (blade to the sun), "plant" (bowed over his blade)
	var pose_w := 0.0
	var last_hp := -1.0
	var split := 0.0               # seconds left of his upper half standing apart from the lower
	var split_side := 0.0
	var smoke := 0.0               # 0..1: in his guard he is smoke
	var bow := 0.0                 # 0..1: his foe is down, he bows over him and his eyes go out
	var drag_in := 0.0
	var drag_last := Vector3.ZERO
	var smoked := false
	var pose_was := ""

	func find(sk: Skeleton3D) -> void:
		for i in sk.get_bone_count():
			var n := String(sk.get_bone_name(i))
			b[n.get_slice(":", n.get_slice_count(":") - 1).trim_prefix("mixamorig_")] = i
		seed_t = randf() * 40.0
		twitch_in = randf_range(0.8, 3.5)
		flick_in = randf_range(2.0, 6.0)
		last_at = holder.global_position

	## Turns bone `name` by `ang` about `axis`, given in HIS frame (x side, y up, z ahead).
	func _turn(sk: Skeleton3D, name: String, axis: Vector3, ang: float, m: Basis) -> void:
		if not b.has(name) or absf(ang) < 0.0005:
			return
		var g := sk.get_bone_global_pose(b[name])
		g.basis = Basis((m * axis).normalized(), ang) * g.basis
		sk.set_bone_global_pose(b[name], g)

	func _rest(sk: Skeleton3D, name: String) -> void:
		if b.has(name):
			sk.set_bone_pose_rotation(b[name], sk.get_bone_rest(b[name]).basis.get_rotation_quaternion())

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null or holder == null or not is_instance_valid(holder):
			return
		var dt := minf(get_process_delta_time(), 0.05)
		t += dt
		var tt := t + seed_t
		# his frame -> the skeleton's frame
		var m := sk.global_transform.basis.orthonormalized().inverse() * holder.global_transform.basis.orthonormalized()
		var now := holder.global_position
		var v := holder.global_transform.basis.orthonormalized().inverse() * ((now - last_at) / maxf(dt, 0.001))
		last_at = now
		v.y = 0.0
		if v.length() > 20.0:
			v = Vector3.ZERO           # he was put somewhere, not carried
		vel = vel.lerp(v, clampf(dt * 5.0, 0.0, 1.0))
		var speed := vel.length()
		var state := String(who.state) if who != null else "free"
		if state == "dead":
			return
		if state == "attack" and was != "attack":
			atk = 0.0
			blow = [0, 1, 1, 2, 2][randi() % 5]
		# ---- the blink step: far from his foe he goes out, and is there beside him
		if who != null and who.foe != null and is_instance_valid(who.foe.holder):
			var gap: Vector3 = who.foe.holder.position - holder.position
			gap.y = 0.0
			if blink > 0.0:
				blink -= dt
				if mat != null:
					_fade(clampf(1.0 - absf(blink - 0.16) / 0.16, 0.0, 1.0) * 0.92)
				if blink <= 0.16 and not blinked:
					blinked = true
					Ghost3D.shed(self, holder.get_parent(), holder.position, 6, 0.9)
					Ghost3D.sound("ghost_blink", -4.0)
					holder.position = blink_to
					last_at = holder.global_position
					Ghost3D.shed(self, holder.get_parent(), blink_to, 6, 0.9)
				if blink <= 0.0 and mat != null:
					_fade(0.0)
			elif state == "free" and gap.length() > 5.5:
				blink_in -= dt
				if blink_in <= 0.0:
					blink_in = randf_range(3.5, 7.0)
					blink = 0.32
					blinked = false
					var off := (-gap.normalized()).rotated(Vector3.UP, randf_range(-0.9, 0.9)) * randf_range(2.6, 3.2)
					blink_to = who.foe.holder.position + off
					blink_to.y = holder.position.y
					if Vector2(blink_to.x, blink_to.z).length() > 13.0:
						var fl := Vector2(blink_to.x, blink_to.z).normalized() * 13.0
						blink_to.x = fl.x
						blink_to.z = fl.y
		was = state
		atk += dt
		# ---- under a quarter of his health he is coming apart: more flicker, more of him gone, plates falling as ash
		var low: bool = who != null and float(who.hp) < float(who.max_hp) * 0.25
		if low and not weak:
			weak = true
			Ghost3D.shed(self, holder.get_parent(), holder.position, 12, 1.1, 1.6 * holder.scale.y)
			Ghost3D.sound("ghost_ash", -6.0)
		frail = move_toward(frail, 1.0 if low else 0.0, dt * 1.5)
		if mat != null:
			mat.set_shader_parameter("cut", 0.12 + 0.4 * frail)
			# his eyes burn up a moment before his blade comes: the player's sign to guard
			var flare := 1.0
			if state == "attack" and atk < 0.45:
				flare = 2.0 + 2.5 * sin(minf(atk / 0.3, 1.0) * PI * 0.5) + 0.8 * sin(atk * 60.0)
			mat.set_shader_parameter("eye_k", (flare * eye_base + 5.0 * dark) * (1.0 - bow))
			mat.set_shader_parameter("dark", dark)
		# ---- ash falls from him as he drifts, never the same twice
		ash_in -= dt * (1.0 + 2.0 * frail) * clampf(speed / 1.5, 0.15 + 0.5 * frail, 1.6)
		if ash_in <= 0.0:
			ash_in = randf_range(0.12, 0.55)
			Ghost3D.shed(self, holder.get_parent(), holder.position + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15)), 1 + randi() % (2 + int(frail * 2.0)), randf_range(0.2, 0.5), randf_range(0.3, 0.7))
		# ---- the flicker and the shudder
		flick_in -= dt * (1.0 + 2.5 * frail)
		if flick_in <= 0.0:
			flick_in = randf_range(2.5, 7.0)
			flick = randf_range(0.07, 0.16)
			flick_side = randf_range(0.08, 0.2) * (1.0 if randf() < 0.5 else -1.0)
		var side := 0.0
		if flick > 0.0:
			flick -= dt
			side = flick_side
			if mat != null:
				_fade(0.5 if flick > 0.0 else 0.0)
		# ---- his guard is not a raised shield: he is smoke for the moment and the blade goes through
		var guarding: bool = who != null and who.guard
		smoke = move_toward(smoke, 1.0 if guarding else 0.0, dt * 7.0)
		if mat != null and flick <= 0.0 and blink <= 0.0 and smoke > 0.01:
			_fade(smoke * (0.55 + 0.12 * sin(tt * 23.0)))
			smoked = true
		elif mat != null and smoked and flick <= 0.0 and blink <= 0.0:
			smoked = false
			_fade(0.0)
		# ---- a heavy blow takes him apart at the waist for a moment
		if who != null:
			var hp_now := float(who.hp)
			if last_hp > 0.0 and last_hp - hp_now > float(who.max_hp) * 0.11 and hp_now > 0.0:
				split = 0.32
				split_side = randf_range(0.1, 0.22) * (1.0 if randf() < 0.5 else -1.0)
				Ghost3D.shed(self, holder.get_parent(), holder.position, 7, 0.8, 1.2 * holder.scale.y)
			last_hp = hp_now
			# his foe is down: no cheer. He bows over him and the light in his eyes goes out
			var won: bool = who.foe != null and not who.foe.alive()
			bow = move_toward(bow, 1.0 if won else 0.0, dt * 0.7)
		split = maxf(0.0, split - dt)
		pose_w = move_toward(pose_w, 1.0 if pose != "" else 0.0, dt * 5.0)
		var shake := Vector3.ZERO
		if state == "hurt":
			shake = Vector3(randf_range(-0.035, 0.035), randf_range(-0.02, 0.02), randf_range(-0.035, 0.035))
		# ---- the body hangs in the air and leans into its way
		if b.has("Hips"):
			var lift := 0.11 + 0.055 * sin(tt * 1.7) + 0.02 * sin(tt * 3.1)
			if state == "attack":
				# his own blows: he climbs the air and comes down with the blade, or only lifts a little
				lift += (0.75 if blow == 1 else 0.1) * sin(pow(minf(atk / 0.55, 1.0), 0.7) * PI)
			var p := sk.get_bone_pose_position(b["Hips"])
			sk.set_bone_pose_position(b["Hips"], p + m * (Vector3(side, lift, 0.0) + shake))
			# balanced: whatever the clip does, his back stands nearly upright, with only a small lean into his way
			var want := clampf(vel.z * 0.025, -0.08, 0.1)
			var hold := 0.0 if state == "attack" else 1.0
			bal = move_toward(bal, hold, dt * 4.0)
			if b.has("Head") and bal > 0.01:
				var up: Vector3 = m.inverse() * (sk.get_bone_global_pose(b["Head"]).origin - sk.get_bone_global_pose(b["Hips"]).origin)
				want = (want - atan2(up.z, up.y)) * bal
			_turn(sk, "Hips", Vector3.RIGHT, want, m)
			if state == "attack" and blow == 2:
				# the whole of him turns once round with the blade out
				_turn(sk, "Hips", Vector3.UP, TAU * smoothstep(0.05, 0.5, atk), m)
			_turn(sk, "Hips", Vector3.BACK, clampf(-vel.x * 0.1, -0.4, 0.4) + 0.05 * sin(tt * 0.9), m)
		# ---- the legs do not step: they hang and trail
		var trail := 0.22 + 0.55 * clampf(speed / 3.0, 0.0, 1.0) * signf(vel.z + 0.001) + 0.0
		for sd: Array in [["Left", 0.0], ["Right", 1.9]]:
			var n: String = sd[0]
			_rest(sk, n + "UpLeg")
			_rest(sk, n + "Leg")
			_rest(sk, n + "Foot")
			var sway: float = 0.12 * sin(tt * 2.1 + sd[1]) + 0.05 * sin(tt * 3.7 + sd[1])
			_turn(sk, n + "UpLeg", Vector3.RIGHT, trail * 0.45 + sway, m)
			_turn(sk, n + "UpLeg", Vector3.BACK, clampf(-vel.x * 0.12, -0.4, 0.4), m)
			_turn(sk, n + "Leg", Vector3.RIGHT, 0.22 + absf(trail) * 0.35 + sway * 0.8, m)
			_turn(sk, n + "Foot", Vector3.RIGHT, 0.7, m)
		# ---- hunched, swaying like a thing on a string
		_turn(sk, "Spine1", Vector3.RIGHT, 0.05 + hunch * bal + 0.04 * sin(tt * 1.3), m)
		_turn(sk, "Spine1", Vector3.BACK, 0.07 * sin(tt * 1.1 + 0.8), m)
		if split > 0.0 and b.has("Spine"):
			var k := sin(split / 0.32 * PI)
			var sp := sk.get_bone_pose_position(b["Spine"])
			sk.set_bone_pose_position(b["Spine"], sp + m * Vector3(split_side * k, 0.34 * k, 0.0) / maxf(0.01, holder.scale.y))
		if bow > 0.01:
			_turn(sk, "Spine", Vector3.RIGHT, 0.32 * bow, m)
			_turn(sk, "Spine2", Vector3.RIGHT, 0.3 * bow, m)
		if pose != "":
			pose_was = pose
		if pose_w > 0.01:
			if pose_was == "plant":
				_turn(sk, "Spine", Vector3.RIGHT, 0.3 * pose_w, m)
				_turn(sk, "Spine2", Vector3.RIGHT, 0.25 * pose_w, m)
			elif pose_was == "raise":
				_turn(sk, "Spine2", Vector3.RIGHT, -0.22 * pose_w, m)
				_turn(sk, "RightArm", Vector3.BACK, -1.5 * pose_w, m)
			elif pose_was == "reach":
				_turn(sk, "Spine2", Vector3.RIGHT, 0.2 * pose_w, m)
		# ---- the head: lolling, snapping, and once right round in a blow
		twitch_in -= dt
		if twitch_in <= 0.0:
			twitch_in = randf_range(1.0, 4.5)
			twitch = Vector3(randf_range(-0.3, 0.3), randf_range(-0.7, 0.7), randf_range(-0.55, 0.55))
		twitch = twitch.lerp(Vector3.ZERO, clampf(dt * 2.2, 0.0, 1.0))
		_turn(sk, "Head", Vector3.BACK, 0.28 * sin(tt * 0.7) + twitch.z + head_set.z, m)
		_turn(sk, "Head", Vector3.RIGHT, 0.03 + twitch.x + head_set.x, m)
		var spin := 0.0
		if state == "attack" and blow == 0 and atk < 0.38:
			spin = TAU * smoothstep(0.0, 0.38, atk)
		# his head keeps to his foe whatever way his body turns
		var look := 0.0
		if who != null and who.foe != null and is_instance_valid(who.foe.holder) and state != "attack":
			var lv: Vector3 = holder.global_transform.basis.orthonormalized().inverse() * (who.foe.holder.global_position - holder.global_position)
			look = clampf(atan2(lv.x, lv.z), -1.9, 1.9)
		_turn(sk, "Head", Vector3.UP, twitch.y + spin + head_set.y * (1.0 - bow) + look, m)
		if bow > 0.01:
			_turn(sk, "Head", Vector3.RIGHT, 0.45 * bow, m)
		if lost_arm and b.has("LeftForeArm"):
			sk.set_bone_pose_scale(b["LeftForeArm"], Vector3.ONE * 0.001)
		# ---- the shield arm hangs dead and swings after him (not in his guard or his blows' own clips)
		var free: bool = state == "free" and not (who != null and who.guard) and pose != "reach"
		if pose_w > 0.01 and pose_was == "reach" and b.has("LeftArm"):
			_turn(sk, "LeftArm", Vector3.BACK, 0.5 * pose_w, m)
			_turn(sk, "LeftArm", Vector3.UP, -1.1 * pose_w, m)
		# ---- between blows his blade hangs and its point draws a line in the sand behind him
		if state == "free" and pose == "" and not guarding and b.has("RightHand"):
			_turn(sk, "RightForeArm", Vector3.RIGHT, 0.45, m)
			drag_in -= dt
			var tip := holder.global_position + holder.global_transform.basis.orthonormalized() * Vector3(-0.42, 0.0, -0.55) * holder.scale.y
			tip.y = 0.012
			if drag_in <= 0.0 and speed > 0.35 and drag_last.distance_to(tip) > 0.16 and drag_last.distance_to(tip) < 1.2:
				drag_in = 0.05
				Ghost3D.scratch(self, holder.get_parent(), drag_last, tip)
			if drag_last.distance_to(tip) > 0.16:
				drag_last = tip
		arm_w = move_toward(arm_w, 1.0 if free else 0.0, dt * 5.0)
		if arm_w > 0.01 and b.has("LeftArm"):
			var qa := sk.get_bone_pose_rotation(b["LeftArm"])
			var qf := sk.get_bone_pose_rotation(b["LeftForeArm"]) if b.has("LeftForeArm") else Quaternion.IDENTITY
			_rest(sk, "LeftArm")
			_rest(sk, "LeftForeArm")
			_turn(sk, "LeftArm", Vector3.RIGHT, 0.2 + clampf(vel.z * 0.16, -0.5, 0.7) + 0.14 * sin(tt * 1.9), m)
			_turn(sk, "LeftArm", Vector3.BACK, 0.18 + 0.08 * sin(tt * 1.3), m)
			_turn(sk, "LeftForeArm", Vector3.RIGHT, -0.25 + 0.1 * sin(tt * 2.3), m)
			if arm_w < 0.99:
				sk.set_bone_pose_rotation(b["LeftArm"], qa.slerp(sk.get_bone_pose_rotation(b["LeftArm"]), arm_w))
				if b.has("LeftForeArm"):
					sk.set_bone_pose_rotation(b["LeftForeArm"], qf.slerp(sk.get_bone_pose_rotation(b["LeftForeArm"]), arm_w))

## The rider's seat. His legs are folded away, and his body rides the horse under him:
## it takes what the horse does (Horse.lean, Horse.post) in the hips and the waist, half
## each, while his head stays level and on his enemy.
class LegHide extends SkeletonModifier3D:
	var legs: PackedInt32Array = []
	var hips := -1
	var chest := -1
	var neck := -1
	var horse: Horse = null
	var look := 0.0                # his head's turn towards his foe, about his own up (radians)
	func _lean(sk: Skeleton3D, b: int, r: Basis) -> void:
		if b >= 0:
			var g := sk.get_bone_global_pose(b)
			g.basis = r * g.basis
			sk.set_bone_global_pose(b, g)
	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for b in legs:
			sk.set_bone_pose_scale(b, Vector3.ONE * 0.001)
		if hips >= 0:
			# he stays in the saddle: a lunge leans him, it does not drop him into the horse
			var rest := sk.get_bone_rest(hips).origin
			var now := sk.get_bone_pose_position(hips)
			sk.set_bone_pose_position(hips, Vector3(lerpf(rest.x, now.x, 0.35), rest.y + (horse.post if horse != null else 0.0), lerpf(rest.z, now.z, 0.35)))
		if horse != null:
			var l := horse.lean
			var half := Basis(Vector3.RIGHT, l.x * 0.5) * Basis(Vector3.BACK, l.z * 0.5) * Basis(Vector3.UP, l.y * 0.5)
			_lean(sk, hips, half)
			_lean(sk, chest, half)
			_lean(sk, neck, Basis(Vector3.RIGHT, -l.x * 0.7) * Basis(Vector3.BACK, -l.z * 0.75))
		if absf(look) > 0.002 and neck >= 0:
			# the world's up, in the skeleton's own frame
			_lean(sk, neck, Basis((sk.global_transform.basis.orthonormalized().inverse() * Vector3.UP).normalized(), look))

## The Keeper's ghost ways (Yahya, Jan 2 2027: the first boss takes the ghosts' own motions).
class Rider extends Node:
	var holder: Node3D
	var who = null                 # his Fighter3D, or null in a film
	var mats: Array = []
	var seat: LegHide = null
	var look_at_node: Node3D = null   # his foe: the head stays on him
	var veil := 0.0                # 0..1 set by the fight: he is passing through the mist (the blink ride)
	var flick := 0.0
	var flick_in := 3.0
	var eye := 1.0
	var was := ""
	var shed_in := 0.4
	var look := 0.0
	func _process(dt0: float) -> void:
		if holder == null or not is_instance_valid(holder):
			return
		var dt := minf(dt0, 0.05)
		var state := String(who.state) if who != null else "free"
		if state == "dead":
			return
		var low: bool = who != null and float(who.hp) < float(who.max_hp) * 0.25
		# the eyes flare as his blow begins
		if state == "attack" and was != "attack":
			eye = 3.4
		was = state
		eye = lerpf(eye, 1.35 if low else 1.0, clampf(dt * 3.2, 0.0, 1.0))
		# a flicker now and then: for a moment half of him and his horse is not there
		flick_in -= dt
		if flick_in <= 0.0:
			flick = randf_range(0.08, 0.2) * (1.6 if low else 1.0)
			flick_in = randf_range(0.7, 2.0) if low else randf_range(2.5, 6.5)
		flick = maxf(0.0, flick - dt)
		var f := maxf(veil, (randf_range(0.35, 0.7) if flick > 0.0 else 0.0) + (0.12 if low else 0.0))
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("fade", f)
			m.set_shader_parameter("eye_k", eye)
		# coming apart: plates of ash fall from him and his horse
		if low:
			shed_in -= dt
			if shed_in <= 0.0:
				shed_in = randf_range(0.35, 0.8)
				Ghost3D.shed(self, holder.get_parent() as Node3D, holder.global_position + Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.0), randf_range(-0.8, 0.8)), 2, 0.5, 0.6)
		# his head stays on his foe, whichever way the horse turns
		var want := 0.0
		if look_at_node != null and is_instance_valid(look_at_node):
			var to := look_at_node.global_position - holder.global_position
			if Vector2(to.x, to.z).length() > 0.6:
				want = clampf(angle_difference(holder.global_rotation.y, atan2(to.x, to.z)), -1.25, 1.25)
		look = lerp_angle(look, want, clampf(dt * 5.0, 0.0, 1.0))
		if seat != null:
			seat.look = look

## The horse's own life. Its legs trot as fast as it is carried over the ground, forwards
## or backwards; carried sideways it turns its body into the way it goes, as a horse must;
## its head nods, tosses and looks where it turns, its tail swings and lifts; and it rears
## up on its hind legs when it comes out of the mist, before its rider's heavy blow and
## when he has won. The bones come from tools/b3d_horse_rig.py.
class Horse extends Node:
	const LEGS := {"FL": 0.0, "HR": 0.0, "FR": PI, "HL": PI}   # a trot: the diagonal pairs together
	signal stomped(at: Vector3)    # both forehooves came down hard, here
	const REAR_UP := 0.62          # radians its body lifts
	const HIND := -0.62            # where the hind hooves stand, metres behind the rider's middle
	var sk: Skeleton3D
	var holder: Node3D
	var horse: Node3D
	var rider                      # the Fighter3D on its back, when the fight gave one
	var carried: Array = []        # [node, its place at rest]: the rider's own nodes, lifted with the horse
	var base := Vector3.ZERO
	var size := Vector3.ONE
	var last := Vector3.ZERO
	var vel := Vector3.ZERO        # in the rider's own frame: z forwards, x to his left
	var ph := 0.0
	var gait := 0.0
	var turn := 0.0
	var t := 0.0
	var rear_t := 0.0
	var rear_all := 0.0
	var was_move := ""
	var was_cheer := false
	var toss := 0.0
	var next_toss := 3.0
	## What its head (and for "prance" its forelegs) does on the move, one at a time, drawn
	## at random: shake = shakes its head, low = drops it and swings it over the ground,
	## high = throws it up and looks aside, bob = deep nods with the steps, roll = tilts it,
	## prance = neck arched, knees lifted high.
	const ACTS := ["shake", "low", "high", "bob", "roll", "prance"]
	const ACT_SEC := {"shake": 0.9, "low": 1.8, "high": 1.5, "bob": 2.0, "roll": 1.2, "prance": 2.2}
	## For the rider's seat: how far his body leans (x forward, y twist, z to his side) and
	## how far he is lifted out of the saddle, this frame.
	var lean := Vector3.ZERO
	var post := 0.0
	var jolt := 0.0
	var was_turn := 0.0
	var act := ""
	var act_t := 0.0
	var act_all := 1.0
	var act_dir := 1.0
	var next_act := 1.2
	var stomp := false             # this rearing ends in a stomp
	var was_lift := 0.0
	var flinch_t := 0.0
	var breath := 1.0
	var leg_len := {}
	var leg_was := {}
	var hoof_at := 0.0
	var idx := {}
	var rest := {}
	var side := {}
	var fwd := {}
	var up := {}

	func setup(root: Node3D, of: Node3D) -> bool:
		holder = of
		horse = root
		base = root.position
		size = root.scale
		var found := root.find_children("*", "Skeleton3D", true, false)
		if found.is_empty():
			return false
		sk = found[0]
		for n: String in ["Neck", "Tail", "FLUp", "FLLow", "FRUp", "FRLow", "HLUp", "HLLow", "HRUp", "HRLow"]:
			var i := sk.find_bone(n)
			if i < 0:
				return false
			idx[n] = i
			rest[n] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
			var gb := sk.get_bone_global_rest(i).basis.orthonormalized().inverse()
			side[n] = (gb * Vector3.RIGHT).normalized()
			fwd[n] = (gb * Vector3.BACK).normalized()
			up[n] = (gb * Vector3.UP).normalized()
		for leg: String in LEGS:
			leg_len[leg] = (sk.get_bone_global_rest(idx[leg + "Low"]).origin - sk.get_bone_global_rest(idx[leg + "Up"]).origin).length()
		for c in holder.get_children():
			if c is Node3D and c != root:
				carried.append([c, (c as Node3D).position])
		last = holder.global_position
		return true

	## Up on the hind legs for `sec` seconds, then down again; `hard` = it comes down with
	## both forehooves as a blow (stomped).
	func rear(sec := 1.5, hard := false, loud := true) -> void:
		if rear_t <= 0.0:
			rear_t = sec
			rear_all = sec
			stomp = hard
			if loud:
				Ghost3D.sound("keeper_neigh")

	## A hard blow landed on its rider: it throws its head up and half rears for a moment.
	func flinch() -> void:
		if rear_t <= 0.0 and flinch_t <= 0.0:
			flinch_t = 0.5
			toss = 1.0
			Ghost3D.sound("keeper_snort")

	## Start one of ACTS now.
	func do_act(n: String) -> void:
		act = n
		act_all = float(ACT_SEC.get(n, 1.5)) * randf_range(0.85, 1.2)
		act_t = act_all
		act_dir = 1.0 if randf() < 0.5 else -1.0
		if n == "shake":
			Ghost3D.sound("keeper_snort", -4.0)

	## Where a hoof is now, in the world.
	func hoof(leg: String) -> Vector3:
		var low: int = idx[leg + "Low"]
		return sk.global_transform * (sk.get_bone_global_pose(low) * Vector3(0.0, float(leg_len[leg]), 0.0))

	## Where its nostrils are, and which way they blow.
	func nose() -> Array:
		var g := sk.global_transform * sk.get_bone_global_pose(idx["Neck"])
		return [g * Vector3(0.0, 0.62, 0.0), (g.basis * Vector3(0.0, 1.0, 0.0)).normalized()]

	func _turn(n: String, q: Quaternion) -> void:
		sk.set_bone_pose_rotation(idx[n], rest[n] * q)

	func _process(dt: float) -> void:
		if sk == null or not is_instance_valid(holder) or dt <= 0.0:
			return
		t += dt
		var p := holder.global_position
		var w := Vector3(p.x - last.x, 0.0, p.z - last.z) / dt
		last = p
		var k := 1.0 - exp(-dt * 7.0)
		vel = vel.lerp(holder.global_transform.basis.orthonormalized().inverse() * w, k)
		var speed := Vector2(vel.x, vel.z).length()
		gait = lerpf(gait, clampf(speed / 3.2, 0.0, 1.0), k)
		var back := vel.z < -0.25 and absf(vel.z) > absf(vel.x) * 0.6
		# carried to one side, it turns its body that way and walks there (backing: the other way)
		var want := 0.0
		if speed > 0.3:
			want = clampf(atan2(vel.x, absf(vel.z) + 0.6), -1.0, 1.0) * (-0.7 if back else 1.0)
		turn = lerp_angle(turn, want, 1.0 - exp(-dt * 4.0))
		ph += dt * (3.0 + 8.0 * gait) * (0.0 if gait < 0.04 else (-0.75 if back else 1.0))
		# his rider's heavy blow and his win bring it up on its hind legs
		if rider != null:
			var mv := String(rider.move_now) if rider.state == "attack" else ""
			if mv == "heavy" and was_move != "heavy":
				rear(1.15, true)
			was_move = mv
			if rider.cheer and not was_cheer:
				rear(2.4)
			was_cheer = rider.cheer
		var lift := 0.0
		if rear_t > 0.0:
			rear_t -= dt
			var x := 1.0 - clampf(rear_t / rear_all, 0.0, 1.0)
			# quick up, a held moment with the hooves striking the air, then down
			lift = smoothstep(0.0, 0.28, x) * (1.0 - smoothstep(0.72, 1.0, x))
		if flinch_t > 0.0:
			flinch_t -= dt
			lift = maxf(lift, sin(clampf(1.0 - flinch_t / 0.5, 0.0, 1.0) * PI) * 0.3)
		# the forehooves come down: a blow on the ground when it reared to strike
		if was_lift > 0.12 and lift <= 0.12 and rear_all > 0.0 and rear_t <= rear_all * 0.3:
			var at := (hoof("FL") + hoof("FR")) * 0.5
			at.y = 0.0
			Ghost3D.sound("keeper_stomp" if stomp else "keeper_hoof")
			jolt = 1.0
			if stomp:
				stomp = false
				stomped.emit(at)
		was_lift = lift
		# on the move its head is never still for long: every few seconds another habit
		var e := 0.0
		if act_t > 0.0:
			act_t -= dt
			var ax := 1.0 - clampf(act_t / act_all, 0.0, 1.0)
			e = smoothstep(0.0, 0.25, ax) * (1.0 - smoothstep(0.7, 1.0, ax)) * (1.0 - lift)
		elif gait > 0.12 and lift < 0.01 and rear_t <= 0.0:
			next_act -= dt
			if next_act <= 0.0:
				next_act = randf_range(1.0, 3.2)
				var pick: String = ACTS.pick_random()
				if pick == act:
					pick = ACTS.pick_random()
				do_act(pick)
		var pr := e if act == "prance" else 0.0
		# --- the rider keeps his balance on all of this
		jolt = maxf(0.0, jolt - dt * 3.0)
		var fl := sin(clampf(1.0 - flinch_t / 0.5, 0.0, 1.0) * PI) if flinch_t > 0.0 else 0.0
		var turning := clampf((turn - was_turn) / dt, -2.5, 2.5)
		was_turn = turn
		var fast := clampf(speed / 9.0, 0.0, 1.0)
		var want_lean := Vector3.ZERO
		# forward into speed, low over the neck in a charge; back when the horse backs;
		# forward against the rearing, so he stays upright while the horse stands;
		# thrown forward as the hooves land, thrown back when the horse shies
		want_lean.x = 0.1 * gait + 0.3 * fast - (0.16 * gait if back else 0.0) + 0.5 * lift \
			+ sin(jolt * PI) * 0.22 - fl * 0.28 - 0.1 * pr + sin(ph * 2.0 + 0.7) * (0.035 * gait + 0.03 * pr)
		# his shoulders swing against the steps, and open toward the side the horse turns
		want_lean.y = sin(ph) * 0.05 * gait + turn * 0.2
		# his weight goes from side to side with the steps and into a turn; jostled when it shakes its head
		want_lean.z = sin(ph + 0.5) * 0.045 * gait - turning * 0.09 - turn * 0.12 * gait \
			+ (sin(t * 15.0) * 0.035 * e if act == "shake" else 0.0)
		lean = lean.lerp(want_lean, 1.0 - exp(-dt * 10.0))
		# at a trot he rises out of the saddle a little with every beat, a moment late
		post = lerpf(post, maxf(0.0, sin(ph * 2.0 - 0.6)) * (0.035 * gait + 0.03 * pr) + sin(jolt * PI) * -0.03, 1.0 - exp(-dt * 14.0))
		var world := holder.get_parent() as Node3D
		var ang := -REAR_UP * lift
		var bob := sin(t * 3.5) * 0.035 * (1.0 - lift) + absf(sin(ph)) * (0.05 * gait + 0.05 * pr)
		# the whole horse, and the rider on it, swing up round the hind hooves
		var pivot := Vector3(0.0, 0.0, HIND)
		var rot := Basis(Vector3.RIGHT, ang)
		horse.basis = rot * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -turn * 0.12 * gait) * Basis.from_scale(size)
		horse.position = pivot + rot * (base - pivot) + Vector3(0.0, bob, 0.0)
		for c: Array in carried:
			var n: Node3D = c[0]
			if is_instance_valid(n):
				var at: Vector3 = c[1]
				n.position = pivot + rot * (at - pivot) + Vector3(0.0, bob, 0.0)
				n.rotation.x = ang
		for leg: String in LEGS:
			var a: float = ph + float(LEGS[leg])
			var hind := leg.begins_with("H")
			# standing, a hoof paws the ground now and then
			var paw := 0.0
			if gait < 0.05 and leg == "FL" and lift < 0.01:
				paw = maxf(0.0, sin(t * 0.9)) * maxf(0.0, sin(t * 5.0)) * 0.35
			# each hoof that lands kicks a lump of black smoke out of the ground
			var down := sin(a) < 0.0
			if down and not bool(leg_was.get(leg, true)) and gait > 0.12 and lift < 0.05 and world != null:
				var hp := hoof(leg)
				Ghost3D.hoofprint(self, world, Vector3(hp.x, 0.0, hp.z), holder.global_rotation.y + turn, 0.8 + 0.5 * gait)
				if t - hoof_at > 0.16:
					hoof_at = t
					Ghost3D.sound("keeper_hoof", -9.0 + 5.0 * gait)
			leg_was[leg] = down
			var stride := 0.5 * gait * (0.6 if back else 1.0)
			var upper := -sin(a) * stride - paw
			var bend := maxf(0.0, cos(a) * (-1.0 if back else 1.0)) * 0.85 * gait + paw * 1.6
			if not hind:
				# prancing: short steps, the knees thrown up high
				upper -= maxf(0.0, cos(a)) * 0.3 * pr
				bend += maxf(0.0, cos(a)) * 1.0 * pr
			if hind:
				# reared: the hind legs stay under it, straight down to the ground
				upper = lerpf(upper, -ang, lift)
				bend *= 1.0 - lift
			else:
				# reared: the forelegs tuck up and strike at the air
				var strike := sin(t * 11.0 + (0.0 if leg == "FL" else 2.0)) * 0.3
				upper = lerpf(upper, -0.75 + strike * 0.5, lift)
				bend = lerpf(bend, 1.35 + strike, lift)
			_turn(leg + "Up", Quaternion(side[leg + "Up"], upper))
			_turn(leg + "Low", Quaternion(side[leg + "Low"], bend * (-0.7 if hind else 1.0)))
		# the head: nods with each step, lifts when it backs or rears, looks into its turn,
		# and now and then it tosses
		next_toss -= dt
		if next_toss <= 0.0:
			next_toss = randf_range(3.5, 7.0)
			toss = 1.0
		toss = maxf(0.0, toss - dt * 1.6)
		var nod := sin(t * 0.8) * 0.05 + sin(ph * 2.0) * 0.1 * gait - (0.16 if back else 0.0) * gait
		nod += -0.3 * lift - sin(toss * PI * 2.0) * 0.22 * toss
		var look := turn * 0.45 + sin(t * 0.5) * 0.06
		var tilt := 0.0
		match act if e > 0.0 else "":
			"shake":
				look += sin(t * 15.0) * 0.34 * e
				tilt = sin(t * 15.0 + 1.0) * 0.14 * e
			"low":
				nod += 0.42 * e
				look += sin(t * 2.4) * 0.26 * e
			"high":
				nod -= 0.34 * e
				look += 0.5 * act_dir * e
			"bob":
				nod += sin(ph * 2.0) * (0.14 + 0.2 * gait) * e
			"roll":
				tilt = 0.38 * act_dir * e
				nod += 0.1 * e
			"prance":
				nod += (0.22 + sin(ph * 2.0) * 0.08) * e
		_turn("Neck", Quaternion(side["Neck"], nod) * Quaternion(up["Neck"], look) * Quaternion(fwd["Neck"], tilt))
		# its breath: cold smoke the colour of its eyes, from the nostrils, more of it reared
		breath -= dt * (3.0 if lift > 0.2 else 1.0)
		if breath <= 0.0 and world != null:
			breath = randf_range(1.3, 2.2)
			var ns := nose()
			for i in 2:
				Ghost3D.puff(self, world, ns[0] + ns[1] * (0.05 + 0.12 * float(i)), Color(0.72, 0.9, 1.0, 0.42), 0.16 + 0.07 * float(i), 0.35, ns[1] * 0.9)
		# the tail: swings from side to side, streams out behind at a trot, whips when it rears
		var sway := sin(t * 1.7) * 0.22 + sin(t * 4.3) * 0.08 + sin(ph) * 0.25 * gait + sin(t * 13.0) * 0.3 * lift
		if act == "shake":
			sway += sin(t * 15.0) * 0.3 * e
		var out := -0.45 * gait * (0.3 if back else 1.0) - 0.25 * lift + sin(t * 2.6) * 0.05 - 0.35 * pr
		_turn("Tail", Quaternion(fwd["Tail"], sway) * Quaternion(side["Tail"], out))

## Two small solid eyes on his head bone, both the one colour.
static func _eyes(holder: Node3D) -> void:
	var sk: Skeleton3D = holder.get_meta("skel") if holder.has_meta("skel") else null
	if sk == null:
		return
	var head := -1
	var top := -1
	for i in sk.get_bone_count():
		var n := String(sk.get_bone_name(i))
		var plain := n.get_slice(":", n.get_slice_count(":") - 1).trim_prefix("mixamorig_")
		if plain == "Head":
			head = i
		elif plain == "HeadTop_End":
			top = i
	if head < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "GhostEyes"
	sk.add_child(ba)
	ba.bone_name = sk.get_bone_name(head)
	var rest := sk.get_bone_global_rest(head)
	# how tall the head is, in the skeleton's own units
	var tall := 0.2
	if top >= 0:
		tall = maxf(0.02, (sk.get_bone_global_rest(top).origin - rest.origin).length())
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = EYE
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	for side: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = em
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ba.add_child(e)
		# placed in the skeleton's rest space (he faces +Z there), then brought to the bone
		var at := rest.origin + Vector3(side * tall * 0.2, tall * 0.42, tall * 0.5)
		e.transform = rest.affine_inverse() * Transform3D(Basis().scaled(Vector3(tall * 0.15, tall * 0.09, tall * 0.1)), at)

## He comes up out of the ground in a swell of black mist.
static func rise(host: Node, world: Node3D, holder: Node3D, at: Vector3) -> void:
	holder.position = Vector3(at.x, -DEPTH * holder.scale.y, at.z)
	var tw := host.create_tween()
	tw.tween_property(holder, "position:y", 0.0, RISE_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if holder.has_meta("wraith"):
		# the grey soldier stands up out of a heap of ash, which he takes into himself
		var heap := pile(world, at, 1.25 * holder.scale.y)
		var th := host.create_tween()
		th.tween_property(heap, "scale", Vector3(0.2, 0.02, 0.2), RISE_T * 1.1).set_delay(RISE_T * 0.35).set_ease(Tween.EASE_IN)
		th.tween_callback(heap.queue_free)
		shed(host, world, at, 8, 1.1)
		sound("ghost_rise", -3.0)
		return
	if holder.has_meta("horse"):
		var heap2 := pile(world, at, 2.1)
		var th2 := host.create_tween()
		th2.tween_property(heap2, "scale", Vector3(0.2, 0.02, 0.2), RISE_T * 1.2).set_delay(RISE_T * 0.4).set_ease(Tween.EASE_IN)
		th2.tween_callback(heap2.queue_free)
		shed(host, world, at, 14, 1.8, 1.4)
		sound("ghost_rise", -2.0)
	else:
		swell(host, world, at, 1.0)
	if holder.has_meta("horse"):
		# out of the mist and straight up on its hind legs
		var h: Horse = holder.get_meta("horse")
		host.get_tree().create_timer(RISE_T * 0.75).timeout.connect(func():
			if is_instance_valid(h):
				h.rear(1.7, false))

## ...and goes back down into it when he falls.
static func sink(host: Node, world: Node3D, holder: Node3D) -> void:
	var mats: Array = holder.get_meta("ghost_mats", [])
	if holder.has_meta("wraith") or holder.has_meta("horse"):
		# a ghost does not lie down: he comes apart into ash where he is (the rider with his horse)
		var at := holder.position
		var big := 1.7 if holder.has_meta("horse") else 1.0
		if holder.has_meta("ways"):
			(holder.get_meta("ways") as Node).set_process(false)
		var tf := host.create_tween()
		tf.tween_method(func(v: float):
			for m: ShaderMaterial in mats:
				m.set_shader_parameter("fade", v), 0.0, 1.0, 0.45)
		tf.tween_callback(func(): holder.visible = false)
		shed(host, world, at, int((22 if not Bits3D.lite else 10) * big), 1.5 * holder.scale.y * big, 1.9 * holder.scale.y * big)
		sound("ghost_ash", -2.0)
		var heap := pile(world, Vector3(at.x, 0.0, at.z), 1.0 * holder.scale.y * big)
		heap.scale = Vector3(0.1, 0.02, 0.1)
		_ashes.append(Vector3(at.x, 0.0, at.z))
		var th := host.create_tween()
		th.tween_property(heap, "scale", Vector3.ONE, 0.7).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		th.tween_property(heap, "scale", Vector3(1.3, 0.02, 1.3), 2.5).set_delay(2.5)
		th.tween_callback(heap.queue_free)
		return
	var tw := host.create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("fade", v), 0.0, 1.0, 1.0).set_delay(0.5)
	tw.tween_property(holder, "position:y", -0.6, 1.0).set_delay(0.5)
	tw.chain().tween_callback(func(): holder.visible = false)
	swell(host, world, holder.position, 0.7)

static var _shoe: ArrayMesh = null
## Where a hoof lands it brands the ground: a horseshoe of cold light that burns for a
## moment, thin tongues of cold flame standing up out of it, and chips kicked back.
static func hoofprint(host: Node, world: Node3D, at: Vector3, yaw: float, big := 1.0) -> void:
	if _shoe == null:
		# the horseshoe: a flat arc, open at the back, with a little thickness
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 14
		for i in n:
			var a0 := deg_to_rad(-40.0 + 260.0 * float(i) / float(n))
			var a1 := deg_to_rad(-40.0 + 260.0 * float(i + 1) / float(n))
			var w0 := 0.045 + 0.02 * sin(PI * float(i) / float(n))
			var w1 := 0.045 + 0.02 * sin(PI * float(i + 1) / float(n))
			var q := [Vector3(cos(a0), 0, sin(a0)) * (0.13 - w0), Vector3(cos(a0), 0, sin(a0)) * 0.13,
				Vector3(cos(a1), 0, sin(a1)) * 0.13, Vector3(cos(a1), 0, sin(a1)) * (0.13 - w1)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(q[k] + Vector3(0, 0.02, 0))
		_shoe = st.commit()
	var root := Node3D.new()
	world.add_child(root)
	root.position = at + Vector3(0, 0.03, 0)
	root.rotation.y = yaw - PI * 0.5 + randf_range(-0.35, 0.35)
	# no two steps alike: each one draws its own mix, sizes and timing
	big *= randf_range(0.7, 1.35)
	var col := HIT.lerp(Color(0.9, 0.96, 1.0), randf_range(0.0, 0.45)).darkened(randf_range(0.0, 0.25))
	var lite := Bits3D.lite
	var want_brand := randf() < 0.65
	var want_flames := randf() < 0.45
	var want_sparks := randf() < 0.35
	var want_cracks := randf() < 0.28
	var want_thread := randf() < 0.2
	if not (want_brand or want_flames or want_sparks or want_cracks or want_thread):
		want_brand = true
	var life := 0.5
	# the brand: white-hot first, then his colour, then a dark scorch that fades
	if want_brand:
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var faint := randf() < 0.35          # some land lightly: only a dim mark
		bm.albedo_color = Color(0.95, 0.98, 1.0, 0.45 if faint else 1.0)
		var shoe := MeshInstance3D.new()
		shoe.mesh = _shoe
		shoe.material_override = bm
		shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoe.scale = Vector3(randf_range(1.2, 1.8), 1.0, randf_range(1.2, 1.8)) * big
		root.add_child(shoe)
		var burn := randf_range(0.4, 1.1)
		var stay := randf_range(0.5, 2.2)
		var tw := host.create_tween()
		tw.tween_property(bm, "albedo_color", Color(col.r, col.g, col.b, 0.4 if faint else 0.95), randf_range(0.1, 0.25))
		tw.tween_property(bm, "albedo_color", Color(0.03, 0.03, 0.06, 0.35 if faint else 0.7), burn)
		tw.tween_property(bm, "albedo_color:a", 0.0, stay)
		life = maxf(life, burn + stay + 0.3)
	# tongues of cold flame: thin three-sided blades that leap up and die
	if want_flames:
		var nf := randi_range(1, 3) if lite else randi_range(2, 7)
		var tall := randf_range(0.6, 1.6)
		for i in nf:
			var fm := StandardMaterial3D.new()
			fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fm.albedo_color = Color(col.r, col.g, col.b, 0.85) if randf() < 0.6 else Color(0.9, 0.96, 1.0, 0.9)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = randf_range(0.025, 0.06)
			cone.height = 1.0
			cone.radial_segments = 3
			cone.rings = 1
			var f := MeshInstance3D.new()
			f.mesh = cone
			f.material_override = fm
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(f)
			var a := randf() * TAU
			var base := Vector3(cos(a), 0, sin(a)) * randf_range(0.03, 0.2) * big
			var h := randf_range(0.25, 0.8) * big * tall
			f.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
			f.scale = Vector3(1.0, 0.05, 1.0) * big
			f.position = base
			var d := randf_range(0.0, 0.2)
			var dur := randf_range(0.3, 0.6)
			var leap := func(x: float) -> void:
				var hh := maxf(0.02, sin(minf(x * 1.6, 1.0) * PI * 0.5) * h * (1.0 - x * 0.35))
				f.scale = Vector3(big * (1.0 - 0.7 * x), hh, big * (1.0 - 0.7 * x))
				f.position = base + Vector3(0, hh * 0.5 + x * 0.25, 0)
			var tf := host.create_tween().set_parallel(true)
			tf.tween_method(leap, 0.0, 1.0, dur).set_delay(d)
			tf.tween_property(fm, "albedo_color:a", 0.0, dur * 0.45).set_delay(d + dur * 0.55)
		life = maxf(life, 0.9)
	# sparks: small bright shards struck off the ground, each on its own arc
	if want_sparks:
		var ns := randi_range(2, 4) if lite else randi_range(4, 10)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(0.92, 0.97, 1.0).lerp(col, randf_range(0.0, 0.6))
		for i in ns:
			var pm := PrismMesh.new()
			var sz := randf_range(0.02, 0.05) * big
			pm.size = Vector3(sz, sz * randf_range(1.5, 3.5), sz)
			var c := MeshInstance3D.new()
			c.mesh = pm
			c.material_override = sm
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(c)
			var a := randf() * TAU
			var dir := Vector3(cos(a), 0, sin(a))
			var far := randf_range(0.2, 1.1) * big
			var high := randf_range(0.25, 1.0) * big
			var spin := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
			var fly := func(x: float) -> void:
				c.position = dir * far * x + Vector3(0, sin(x * PI) * high, 0)
				c.rotation = spin * x
				c.scale = Vector3.ONE * (1.0 - 0.85 * x)
			var tc := host.create_tween()
			tc.tween_method(fly, 0.0, 1.0, randf_range(0.25, 0.6))
			tc.tween_callback(c.queue_free)
		life = maxf(life, 0.7)
	# cracks: the ground splits under the hoof in a few jagged lines, lit from below
	if want_cracks:
		var nc := randi_range(2, 5)
		for i in nc:
			var a := randf() * TAU
			var from := Vector3.ZERO
			for seg in randi_range(2, 3):
				var ln := randf_range(0.12, 0.32) * big
				a += randf_range(-0.7, 0.7)
				var to := from + Vector3(cos(a), 0, sin(a)) * ln
				var km := StandardMaterial3D.new()
				km.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				km.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				km.albedo_color = Color(col.r, col.g, col.b, 0.95)
				var bx := BoxMesh.new()
				bx.size = Vector3(ln, 0.012, randf_range(0.025, 0.05) * big / float(seg + 1))
				var k := MeshInstance3D.new()
				k.mesh = bx
				k.material_override = km
				k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(k)
				k.position = (from + to) * 0.5 + Vector3(0, 0.005, 0)
				k.rotation.y = -a
				k.scale = Vector3(0.05, 1, 1)
				var tk := host.create_tween()
				tk.tween_interval(0.04 * float(seg))
				tk.tween_property(k, "scale", Vector3.ONE, 0.08)
				tk.tween_property(km, "albedo_color", Color(0.03, 0.03, 0.06, 0.8), randf_range(0.3, 0.7))
				tk.tween_property(km, "albedo_color:a", 0.0, randf_range(0.8, 1.6))
				from = to
		life = maxf(life, 2.6)
	# a thread of cold light: small blades climbing in a twist
	if want_thread:
		var nt := randi_range(4, 7)
		var turn_k := randf_range(2.0, 5.0) * (1.0 if randf() < 0.5 else -1.0)
		var rise_h := randf_range(0.7, 1.5) * big
		var wide := randf_range(0.06, 0.16) * big
		for i in nt:
			var tm := StandardMaterial3D.new()
			tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tm.albedo_color = Color(col.r, col.g, col.b, 0.8)
			var pm := PrismMesh.new()
			pm.size = Vector3(0.03, 0.12, 0.03) * big
			var c := MeshInstance3D.new()
			c.mesh = pm
			c.material_override = tm
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(c)
			c.scale = Vector3.ONE * 0.01
			var ph0 := randf() * 0.4
			var d := 0.07 * float(i)
			var climb := func(x: float) -> void:
				var ang := (x + ph0) * turn_k
				c.position = Vector3(cos(ang) * wide * (1.0 + x), x * rise_h, sin(ang) * wide * (1.0 + x))
				c.scale = Vector3.ONE * sin(x * PI)
				c.rotation.y = ang
			var tt := host.create_tween().set_parallel(true)
			tt.tween_method(climb, 0.0, 1.0, randf_range(0.6, 0.9)).set_delay(d)
			tt.tween_property(tm, "albedo_color:a", 0.0, 0.3).set_delay(d + 0.45)
		life = maxf(life, 1.6)
	# chips of dark earth kicked back: sometimes none, sometimes a handful
	if not lite:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.1, 0.095, 0.12)
		cm.roughness = 1.0
		for i in [0, 0, 1, 2, 3, 5].pick_random():
			var pm := PrismMesh.new()
			var sz := randf_range(0.03, 0.1) * big
			pm.size = Vector3(sz, sz, sz)
			var c := MeshInstance3D.new()
			c.mesh = pm
			c.material_override = cm
			root.add_child(c)
			var dir := Vector3(-1.0, 0, randf_range(-0.7, 0.7)).normalized()
			var far := randf_range(0.2, 0.9) * big
			var high := randf_range(0.15, 0.6) * big
			var spin := Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
			var fly := func(x: float) -> void:
				c.position = dir * far * x + Vector3(0, sin(x * PI) * high, 0)
				c.rotation = spin * x
				c.scale = Vector3.ONE * (1.0 - 0.6 * x)
			var tc := host.create_tween()
			tc.tween_method(fly, 0.0, 1.0, randf_range(0.3, 0.55))
			tc.tween_callback(c.queue_free)
	var te := host.create_tween()
	te.tween_interval(life + 0.2)
	te.tween_callback(root.queue_free)

## One solid lump of smoke that swells, drifts and thins out.
static func puff(host: Node, world: Node3D, at: Vector3, col: Color, size: float, rise: float, push := Vector3.ZERO) -> void:
	if Bits3D.lite and randf() < 0.5:
		return
	var mm := StandardMaterial3D.new()
	mm.albedo_color = col
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	var p := MeshInstance3D.new()
	p.mesh = ball
	p.material_override = mm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(p)
	p.global_position = at
	p.scale = Vector3.ONE * size * 0.35
	var to := at + push + Vector3(randf_range(-0.15, 0.15), rise, randf_range(-0.15, 0.15))
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(p, "scale", Vector3(size, size * 0.7, size), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "global_position", to, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mm, "albedo_color:a", 0.0, 0.55).set_delay(0.35)
	tw.chain().tween_callback(p.queue_free)

## A stomp: a wave that stands up out of the ground and runs outward, a flat hoop under
## it, clods of dark earth thrown up, and a scorched round left on the sand for a while.
static func ring(host: Node, world: Node3D, at: Vector3, reach: float) -> void:
	for i in 2:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(HIT.r, HIT.g, HIT.b, 0.6) if i == 0 else Color(0.03, 0.03, 0.05, 0.8)
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		# the standing wave: an open tube, taller in the middle of its run
		var tube := CylinderMesh.new()
		tube.top_radius = 0.93
		tube.bottom_radius = 1.0
		tube.height = 1.0
		tube.radial_segments = 36
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		var w := MeshInstance3D.new()
		w.mesh = tube
		w.material_override = mm
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(w)
		var d := 0.07 * float(i)
		var top := 0.9 - 0.35 * float(i)
		var k := reach * (1.0 - 0.1 * float(i))
		w.position = at
		w.scale = Vector3(0.3, 0.05, 0.3)
		var run := func(x: float) -> void:
			var r := lerpf(0.3, k, 1.0 - pow(1.0 - x, 2.0))
			var h := maxf(0.03, sin(minf(x * 1.25, 1.0) * PI) * top)
			w.scale = Vector3(r, h, r)
			w.position = at + Vector3(0, h * 0.5, 0)
		var tw := host.create_tween().set_parallel(true)
		tw.tween_method(run, 0.0, 1.0, 0.55).set_delay(d)
		tw.tween_property(mm, "albedo_color:a", 0.0, 0.25).set_delay(d + 0.32)
		tw.chain().tween_callback(w.queue_free)
		# the flat hoop under it
		var hm := mm.duplicate() as StandardMaterial3D
		var tm := TorusMesh.new()
		tm.inner_radius = 0.8
		tm.outer_radius = 1.0
		tm.rings = 40
		tm.ring_segments = 6
		var r2 := MeshInstance3D.new()
		r2.mesh = tm
		r2.material_override = hm
		r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(r2)
		r2.position = at + Vector3(0, 0.06 + 0.04 * float(i), 0)
		r2.scale = Vector3(0.4, 0.4, 0.4)
		var t2 := host.create_tween().set_parallel(true)
		t2.tween_property(r2, "scale", Vector3(k, 0.2, k), 0.5).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t2.tween_property(hm, "albedo_color:a", 0.0, 0.3).set_delay(d + 0.25)
		t2.chain().tween_callback(r2.queue_free)
	# the scorched round it leaves
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.02, 0.02, 0.035, 0.0)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 28
	var sc := MeshInstance3D.new()
	sc.mesh = disc
	sc.material_override = sm
	sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sc)
	sc.position = at + Vector3(0, 0.035, 0)
	sc.scale = Vector3(0.9, 1.0, 0.9)
	var ts := host.create_tween()
	ts.tween_property(sm, "albedo_color:a", 0.5, 0.1)
	ts.tween_interval(1.6)
	ts.tween_property(sm, "albedo_color:a", 0.0, 1.2)
	ts.tween_callback(sc.queue_free)
	# clods of earth thrown up and out
	var n := 6 if Bits3D.lite else 14
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.09, 0.085, 0.1)
	cm.roughness = 1.0
	for i in n:
		var bm := BoxMesh.new()
		var sz := randf_range(0.09, 0.22)
		bm.size = Vector3(sz, sz * randf_range(0.6, 1.0), sz * randf_range(0.7, 1.2))
		var c := MeshInstance3D.new()
		c.mesh = bm
		c.material_override = cm
		world.add_child(c)
		var a := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var from := at + dir * randf_range(0.3, 0.8)
		var far := randf_range(1.2, reach * 0.95)
		var high := randf_range(0.9, 2.1)
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		c.position = from
		var fly := func(x: float) -> void:
			c.position = from + dir * far * x + Vector3(0, sin(x * PI) * high + 0.05, 0)
			c.rotation = spin * x
		var tc := host.create_tween()
		tc.tween_method(fly, 0.0, 1.0, randf_range(0.55, 0.85))
		tc.tween_property(c, "scale", Vector3.ONE * 0.01, 0.5).set_delay(0.5)
		tc.tween_callback(c.queue_free)
	swell(host, world, at, 1.0)
	for i in 6:
		var a := TAU * float(i) / 6.0
		puff(host, world, at + Vector3(cos(a), 0.05, sin(a)) * reach * 0.55, Color(0.03, 0.03, 0.045, 0.55), 0.8, 0.5, Vector3(cos(a), 0, sin(a)) * 0.8)

static var _snd := {}
## One of the horse's own sounds (tools/keeper_sound.py).
static func sound(name: String, db := 0.0) -> void:
	if not _snd.has(name):
		var path := "res://assets/sfx/%s.ogg" % name
		_snd[name] = load(path) if ResourceLoader.exists(path) else null
	if _snd[name] != null:
		Sfx.play_stream(_snd[name], db, randf_range(0.94, 1.06))

## A stroke of the line his dragging blade leaves: a thin dark cut lying on the sand, gone after a while.
static func scratch(host: Node, world: Node3D, a: Vector3, c: Vector3) -> void:
	if world == null:
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(randf_range(0.025, 0.05), 0.012, a.distance_to(c) * randf_range(1.0, 1.25))
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.2, 0.17, 0.14).lightened(randf() * 0.12)
	mm.roughness = 1.0
	var p := MeshInstance3D.new()
	p.mesh = bm
	p.material_override = mm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(p)
	p.look_at_from_position((a + c) * 0.5, c + Vector3(0, 0.0001, 0), Vector3.UP)
	var tw := host.create_tween()
	tw.tween_property(p, "scale:x", 0.05, 1.5).set_delay(randf_range(3.5, 5.5))
	tw.tween_callback(p.queue_free)

## The sign of a skill on the ground: a broken hoop of ash shards round `at`, which stays `sec` seconds.
static func mark(host: Node, world: Node3D, at: Vector3, wide: float, sec: float) -> void:
	var n := 14
	for i in n:
		if randf() < 0.2:
			continue
		var a := TAU * float(i) / float(n) + randf_range(-0.12, 0.12)
		var pr := PrismMesh.new()
		pr.size = Vector3(randf_range(0.16, 0.34), randf_range(0.1, 0.3), randf_range(0.06, 0.12))
		var mm := StandardMaterial3D.new()
		mm.albedo_color = GREY.darkened(randf_range(0.15, 0.55))
		mm.roughness = 1.0
		var p := MeshInstance3D.new()
		p.mesh = pr
		p.material_override = mm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(p)
		p.position = Vector3(at.x + cos(a) * wide, 0.0, at.z + sin(a) * wide)
		p.rotation.y = -a + randf_range(-0.4, 0.4)
		p.scale = Vector3.ONE * 0.05
		var tw := host.create_tween()
		tw.tween_property(p, "scale", Vector3.ONE, 0.18).set_delay(randf_range(0.0, 0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(maxf(0.05, sec - 0.4))
		tw.tween_property(p, "scale", Vector3.ONE * 0.02, 0.25)
		tw.tween_callback(p.queue_free)

## Hands of ash come up out of the ground round `at` and close: each a forearm and three crooked fingers,
## no two the same. They stand `hold` seconds, then fall to shards.
static func hands(host: Node, world: Node3D, at: Vector3, hold: float) -> void:
	var n := 5 if not Bits3D.lite else 3
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.35, 0.35)
		var root := Node3D.new()
		world.add_child(root)
		var r := randf_range(0.28, 0.5)
		root.position = Vector3(at.x + cos(a) * r, -0.75, at.z + sin(a) * r)
		root.rotation = Vector3(randf_range(-0.12, 0.12), -a + PI * 0.5, 0.0)
		var col := GREY.darkened(randf_range(0.15, 0.45))
		var mm := StandardMaterial3D.new()
		mm.albedo_color = col
		mm.roughness = 1.0
		var arm := MeshInstance3D.new()
		var am := PrismMesh.new()
		var tall := randf_range(0.55, 0.85)
		am.size = Vector3(randf_range(0.11, 0.16), tall, randf_range(0.09, 0.13))
		am.left_to_right = randf_range(0.3, 0.7)
		arm.mesh = am
		arm.material_override = mm
		arm.position.y = tall * 0.5
		arm.rotation.x = PI       # the wide end up: a wrist that spreads into the palm
		root.add_child(arm)
		for fI in 3:
			var fg := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.035, randf_range(0.16, 0.26), 0.035)
			fg.mesh = fm
			fg.material_override = mm
			fg.position = Vector3((fI - 1) * 0.05, tall + 0.06, -0.05)
			fg.rotation = Vector3(-randf_range(0.5, 1.1), 0.0, (fI - 1) * 0.25)   # curled in toward the one they hold
			root.add_child(fg)
		# leaning in over the feet
		root.rotation.z = 0.0
		root.rotate_object_local(Vector3.RIGHT, -randf_range(0.25, 0.5))
		var tw := host.create_tween()
		tw.tween_property(root, "position:y", randf_range(-0.12, 0.0), randf_range(0.12, 0.22)).set_delay(randf_range(0.0, 0.08)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(hold)
		tw.tween_callback(func():
			Ghost3D.shed(host, world, root.position, 4, 0.6, 0.8)
			root.queue_free())

## Where ghosts came apart in this fight: the light of the ending climbs from these places.
static var _ashes: Array = []

## The place is freed: what was ash turns to light, and the lights climb to the sun.
static func ascend(host: Node, world: Node3D, sun: Vector3) -> void:
	var from: Array = _ashes.duplicate()
	_ashes.clear()
	while from.size() < 5:
		var a := randf() * TAU
		from.append(Vector3(cos(a), 0.0, sin(a)) * randf_range(2.0, 9.0))
	var n := 6 if Bits3D.lite else 12
	for at: Vector3 in from:
		for i in n:
			var pr := PrismMesh.new()
			pr.size = Vector3(randf_range(0.14, 0.38), randf_range(0.2, 0.6), randf_range(0.05, 0.14))
			pr.left_to_right = randf()
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.albedo_color = GREY.darkened(randf_range(0.1, 0.4))
			var p := MeshInstance3D.new()
			p.mesh = pr
			p.material_override = mm
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(p)
			var a := randf() * TAU
			p.position = at + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.0, 0.7) + Vector3(0, 0.05, 0)
			p.rotation = Vector3(randf(), randf(), randf()) * TAU
			var d := randf_range(0.0, 1.6)
			var lift := p.position + Vector3(randf_range(-0.6, 0.6), randf_range(1.2, 3.2), randf_range(-0.6, 0.6))
			var end := lift.lerp(sun, randf_range(0.3, 0.55))
			var warm := Color(1.0, randf_range(0.82, 0.95), randf_range(0.45, 0.7))
			var tw := host.create_tween()
			# grey ash lifts, takes light, and goes to the sun, each at its own pace and turn
			tw.tween_interval(d)
			tw.tween_property(p, "position", lift, randf_range(0.9, 1.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(mm, "albedo_color", warm, 1.0)
			tw.parallel().tween_property(p, "rotation", p.rotation + Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)), 1.2)
			tw.tween_property(p, "position", end, randf_range(2.2, 3.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(p, "scale", Vector3.ONE * randf_range(2.0, 4.0), 2.2)
			tw.tween_callback(p.queue_free)

## A low heap of ash on the ground: a real faceted mound, each one cut differently.
static func pile(world: Node3D, at: Vector3, wide: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 7 + randi() % 3
	var top := Vector3(randf_range(-0.1, 0.1), randf_range(0.2, 0.32), randf_range(-0.1, 0.1)) * wide
	var rim: Array = []
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.25, 0.25)
		rim.append(Vector3(cos(a), 0.0, sin(a)) * wide * randf_range(0.42, 0.68))
	for i in n:
		var c := Color(0.62, 0.61, 0.6).darkened(randf() * 0.28)
		for v: Vector3 in [top, rim[(i + 1) % n], rim[i]]:
			st.set_color(c)
			st.add_vertex(v)
	st.generate_normals()
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.roughness = 1.0
	var p := MeshInstance3D.new()
	p.mesh = st.commit()
	p.material_override = mm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(p)
	p.position = Vector3(at.x, 0.01, at.z)
	p.rotation.y = randf() * TAU
	return p

## Grey flakes of him: small solid shards thrown out, each its own size, spin and fall, settling on the ground.
static func shed(host: Node, world: Node3D, at: Vector3, n: int, reach: float, tall := 1.0) -> void:
	if world == null:
		return
	for i in n:
		var pr := PrismMesh.new()
		pr.size = Vector3(randf_range(0.05, 0.16), randf_range(0.05, 0.2), randf_range(0.02, 0.07))
		pr.left_to_right = randf()
		var mm := StandardMaterial3D.new()
		mm.albedo_color = GREY.darkened(randf_range(0.05, 0.5))
		mm.roughness = 1.0
		var p := MeshInstance3D.new()
		p.mesh = pr
		p.material_override = mm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(p)
		var a := randf() * TAU
		p.position = Vector3(at.x, 0.0, at.z) + Vector3(cos(a) * 0.2, randf_range(0.15, tall), sin(a) * 0.2)
		p.rotation = Vector3(randf(), randf(), randf()) * TAU
		var far := randf_range(0.25, 1.0) * reach
		var end := Vector3(at.x + cos(a) * far, 0.03, at.z + sin(a) * far)
		var d := randf_range(0.0, 0.18)
		var air := randf_range(0.45, 0.95)
		var tw := host.create_tween().set_parallel(true)
		tw.tween_property(p, "position:x", end.x, air).set_delay(d).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position:z", end.z, air).set_delay(d).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position:y", 0.03, air).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(p, "rotation", p.rotation + Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), air).set_delay(d)
		tw.chain().tween_property(p, "scale", Vector3.ONE * 0.01, 0.8).set_delay(randf_range(1.2, 2.6))
		tw.chain().tween_callback(p.queue_free)

## A swell of black mist on the ground: solid dark lumps that well up, spread and thin out.
static func swell(host: Node, world: Node3D, at: Vector3, k: float) -> void:
	var n := 5 if Bits3D.lite else 11
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	for i in n:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.66, 0.64, 0.6, 0.5).darkened(rng.randf() * 0.2) if ash else Color(0.03, 0.03, 0.045, 0.78)
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var p := MeshInstance3D.new()
		p.mesh = ball
		p.material_override = mm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(p)
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.1, 0.5) * k
		p.position = at + Vector3(cos(a) * r, 0.1, sin(a) * r)
		p.scale = Vector3.ONE * 0.2
		var big := rng.randf_range(0.9, 1.6) * k
		var out := at + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.9, 1.9) * k + Vector3(0, rng.randf_range(0.25, 1.1), 0)
		var d := rng.randf_range(0.0, 0.35)
		var tw := host.create_tween().set_parallel(true)
		tw.tween_property(p, "scale", Vector3(big, big * 0.55, big), 1.5).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position", out, 1.9).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mm, "albedo_color:a", 0.0, 1.1).set_delay(d + 0.8)
		tw.chain().tween_callback(p.queue_free)

## How many ghosts stand in a stage of the first chapter, the last one of stage 10 its boss.
static func count(stage: int) -> int:
	if stage % 10 == 0:
		return 3
	return 2 if stage % 10 <= 4 else 3
