class_name Rime3D
extends Node
## White frost on a fighter who fell on Gang Gam-chan's ice: it creeps over his armour and
## shield, thicker with every fall, and his breath steams. It melts when the ice is gone.

const MELT := 0.35      # how much of it goes in a second off the ice
const CODE := "shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
varying vec3 up;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { VERTEX += NORMAL * 0.0025; up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	// a thin dusting: most on what looks up and on the edges, fine grain, soft borders
	float c = n(UV * 60.0) * 0.4 + n(UV * 160.0) * 0.35 + n(UV * 420.0) * 0.25;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float grow = k * (0.2 + 0.55 * smoothstep(-0.1, 0.9, up.y) + 0.45 * rim);
	float a = smoothstep(0.66 - grow, 1.18 - grow, c + 0.15);
	ALBEDO = vec3(0.68, 0.82, 0.93);
	ROUGHNESS = 0.4;
	ALPHA = a * 0.85 * smoothstep(0.0, 0.5, k);
}"
static var _code: Shader = null

var f: Fighter3D
var k := 0.0            # the frost now, and what it is growing to
var to := 0.0
var puff := 0.6
var m: ShaderMaterial
var on: Array = []

## One more fall on the ice.
static func fell(who: Fighter3D) -> void:
	if who.rime == null:
		if _code == null:
			_code = Shader.new()
			_code.code = CODE
		var r := Rime3D.new()
		r.f = who
		r.m = ShaderMaterial.new()
		r.m.shader = _code
		for mi: MeshInstance3D in who.holder.find_children("*", "MeshInstance3D", true, false):
			if mi.material_overlay == null and mi.visible:
				mi.material_overlay = r.m
				r.on.append(mi)
		who.holder.add_child(r)
		who.rime = r
	who.rime.to = minf(1.0, who.rime.to + 0.55)

func _process(dt: float) -> void:
	if not f.ice:
		to = maxf(0.0, to - MELT * dt)
	k = move_toward(k, to, dt * (0.9 if k < to else 1.2))
	m.set_shader_parameter("k", k)
	puff -= dt
	if puff <= 0.0 and f.ice and f.alive() and f.gaze != null and (not f.downed() or f.tumble.at > 1.2):
		puff = 1.1
		var way := (f.gaze.at - f.gaze.face()).normalized() if f.gaze.want else f.forward()
		Bits3D.breath(f.holder, f.gaze.face() + way * 0.18 - Vector3(0, 0.02, 0), way)
	if k <= 0.0 and to <= 0.0:
		for mi in on:
			if is_instance_valid(mi) and mi.material_overlay == m:
				mi.material_overlay = null
		f.rime = null
		queue_free()
