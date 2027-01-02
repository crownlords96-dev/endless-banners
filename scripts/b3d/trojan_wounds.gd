class_name TrojanWounds
extends LastBreath3D
## What a fight leaves on one fighter of the Trojan Horse (Yahya, Jan 2 2027): LastBreath3D's looks, but growing
## step by step and each for its own reason:
##   - body: blood and dirt grow as his health falls, a red light runs over him when a blow lands; at the last
##     tenth his heart beats on his edges, his back bends and he drips, as in the duel
##   - weapon: bloodied by the blows it lands (it dries in time), white-hot for a blink when it strikes
##   - shield: every blow it stops sends a wave of light over its face, throws chips and deepens its cracks

const DRY := 0.022         # how fast blood leaves the blade, a second
const SEE := 17.0          # metres from the camera within which it is drawn
const FROM := 0.75         # share of his health at which the first wounds show

var gore := 0.0            # the three, 0 to 1
var blood := 0.0
var wear := 0.0
var flash := {"body": 0.0, "weapon": 0.0, "shield": 0.0}
var parts: Array = []      # [mesh, material, which]
var shown := false
var pulse := 0.0
var sh_step := 0

static func make(who: Fighter3D, into: Node3D) -> TrojanWounds:
	var sk = who.holder.get_meta("skel") if who.holder.has_meta("skel") else null
	if not sk is Skeleton3D:
		return null
	var b := TrojanWounds.new()
	b.name = "Wounds"
	b.f = who
	b.world = into
	b.active = false
	b.last_at = who.holder.global_position
	sk.add_child(b)
	sk.move_child(b, 0)
	for nm in BACK:
		var i := Char3D.bone(sk, nm)
		if i >= 0:
			b._axis_bones.append([i, float(BACK[nm])])
	b._dress()
	for p in b.mats:
		var sh: Shader = (p[1] as ShaderMaterial).shader
		var which := "body" if sh == shader(BODY) else "shield" if sh == shader(SHIELD) else "weapon"
		(p[1] as ShaderMaterial).shader = shader(_lit(which))
		b.parts.append([p[0], p[1], which])
	return b

## The duel's three shaders with one light more: the blink after a blow.
static func _lit(which: String) -> String:
	var code: String = {"body": BODY, "weapon": WEAPON, "shield": SHIELD}[which]
	code = code.replace("uniform float beat = 0.0;\n", "uniform float beat = 0.0;\nuniform float flash = 0.0;\n")
	if which == "shield":      # finer cracks and no blood: this shield is still held up
		code = code.replace("0.05 + 0.07 * n2", "0.016 + 0.05 * n2").replace("fb(p * 6.0 + 11.0)", "0.0")
	var add: String = {
		"body": "	float fl = flash * (0.16 + 1.1 * rim);\n	EMISSION += vec3(1.0, 0.2, 0.1) * fl * 1.6;\n	ALPHA = clamp(max(ALPHA, fl * 0.75), 0.0, 1.0);\n}\n",
		"weapon": "	float fl = flash * smoothstep(0.35, 0.0, abs(t - (1.15 - flash * 1.15))) * smoothstep(0.05, 0.2, t);\n	EMISSION += vec3(1.0, 0.82, 0.5) * fl * 2.2;\n	ALPHA = clamp(max(ALPHA, fl), 0.0, 1.0);\n}\n",
		"shield": "	float fl = flash * smoothstep(0.16, 0.0, abs(length(p) * 1.9 - (1.0 - flash) * 1.25));\n	EMISSION += vec3(1.0, 0.72, 0.3) * fl * 2.4;\n	ALPHA = clamp(max(ALPHA, fl), 0.0, 1.0);\n}\n"}[which]
	return code.substr(0, code.rfind("}")) + add

## All of it goes: he comes back whole.
func heal() -> void:
	gore = 0.0
	blood = 0.0
	wear = 0.0
	sh_step = 0
	k = 0.0
	active = false
	_wear_all(false)

func struck() -> void:
	flash["body"] = 1.0

func cut(big: bool) -> void:
	flash["weapon"] = 1.0
	blood = minf(1.0, blood + (0.3 if big else 0.18))

## True when the shield has just cracked deeper.
func stopped(big: bool) -> bool:
	flash["shield"] = 1.0
	flash["weapon"] = maxf(flash["weapon"], 0.01)
	wear = minf(1.0, wear + (0.2 if big else 0.12))
	var st := 0 if wear < 0.3 else 1 if wear < 0.6 else 2 if wear < 0.95 else 3
	var deeper := st > sh_step
	sh_step = st
	return deeper

func _amount(which: String) -> float:
	return gore if which == "body" else blood if which == "weapon" else wear

func _wear_all(on: bool) -> void:
	shown = false
	for p in parts:
		var need: bool = on and (_amount(p[2]) > 0.03 or float(flash[p[2]]) > 0.02)
		_put(p[0], p[1], need)
		shown = shown or need

static func _put(mi: MeshInstance3D, m: Material, on: bool) -> void:
	if not is_instance_valid(mi):
		return
	var o := mi.material_overlay
	if on:
		if o == null:
			mi.material_overlay = m
		elif o != m and o.next_pass == null:       # the glow of his rage is on it already
			o.next_pass = m
	elif o == m:
		mi.material_overlay = null
	elif o != null and o.next_pass == m:
		o.next_pass = null

## Every frame. `far` metres from the camera; beyond SEE nothing of it is drawn.
func live(dt: float, far: float) -> void:
	var share := clampf(f.hp / f.max_hp, 0.0, 1.0)
	var dead := not f.alive()
	gore = move_toward(gore, clampf((FROM - share) / (FROM - LINE), 0.0, 1.0) * 0.95 + (0.05 if share <= LINE else 0.0), dt * 1.3)
	blood = maxf(0.0, blood - dt * DRY)
	for w in flash:
		flash[w] = maxf(0.0, float(flash[w]) - dt * (4.5 if w == "body" else 3.0))
	k = move_toward(k, 1.0 if low(f) else 0.0, dt * 1.6)
	active = k > 0.0 and not dead and far < SEE
	t += dt
	var p := fmod(t, BEAT) / BEAT
	beat = 0.0 if dead else maxf(exp(-p * 9.0), 0.7 * exp(-absf(p - 0.27) * 14.0)) * k
	if far > SEE:
		if shown:
			_wear_all(false)
		return
	_wear_all(true)
	for q in parts:
		var m: ShaderMaterial = q[1]
		m.set_shader_parameter("k", _amount(q[2]))
		# under zero the duel's glow of a dying man stays dark
		m.set_shader_parameter("beat", lerpf(-0.33 if q[2] == "body" else -0.17, beat, k))
		m.set_shader_parameter("flash", flash[q[2]])
	if dead or Bits3D.lite or k <= 0.0:
		return
	drop_t -= dt
	if drop_t <= 0.0:
		drop_t = randf_range(0.2, 0.45)
		_drop(f.chest() + Vector3(randf_range(-0.22, 0.22), randf_range(-0.35, 0.1), randf_range(-0.22, 0.22)))

## Drops thrown by a blow, along `way`.
func spray(at: Vector3, way: Vector3, n: int) -> void:
	for i in n:
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = randf_range(0.018, 0.045)
		m.height = m.radius * randf_range(2.0, 3.4)
		m.radial_segments = 6
		m.rings = 3
		mi.mesh = m
		mi.material_override = _blood_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		_fly(mi, at, way * randf_range(0.8, 3.4) + Vector3(randf_range(-1.3, 1.3), randf_range(0.6, 2.8), randf_range(-1.3, 1.3)), randf_range(0.5, 0.9))
