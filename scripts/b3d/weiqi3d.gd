class_name Weiqi3D
extends Ult3D
## Cao Cao's ultimate, "The Last Liberty". He was known for his weiqi (Go), where a stone dies
## when every point beside it is taken. Here the sand under the opponent is the board and he is
## the stone: four black ones come down beside him, tock, tock, tock, tock, and the last move is
## a huge white one on his own point. The board breaks under it.

const CATCH := 3.0
const MOVE := 0.15      # from one black stone to the next...
const DROP := 0.11      # ...each comes down this fast
const HUSH := 0.34      # the board is silent, the shadow on him grows...
const FALL := 0.2       # ...and the white one is there
const REST := 0.1       # it lies on him for a breath before all breaks
const GRID := 1.5       # from line to line
const HALF := 3.55      # of the board
const JADE := Color(0.86, 0.95, 0.9)
const INK := {"back": Color(0.1, 0.11, 0.14), "amb": Color(0.72, 0.74, 0.8), "amb_e": 0.42,
	"fog": Color(0.3, 0.32, 0.36), "sun": Color(0.92, 0.95, 1.0), "sun_e": 0.7, "ring": Color(0.33, 0.35, 0.41)}
const BESIDE := [Vector3(0, 0, -GRID), Vector3(GRID, 0, 0), Vector3(-GRID, 0, 0), Vector3(0, 0, GRID)]
# stones of the game before, far from him: x, z in lines, 1 = white
const PLAYED := [[-2, -2, 1], [2, -1, 0], [2, -2, 1], [-2, 1, 0], [-1, 2, 1], [2, 2, 0]]

# honey wood with black lines cut into it, worn at the edge
const WOOD := "shader_type spatial;
uniform float grid = 1.5;
uniform float half = 3.55;
uniform float lit = 0.0;
varying vec3 p;
varying float top;
float h(vec2 v) { return fract(sin(dot(v, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 v) { vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { p = VERTEX; top = step(0.5, NORMAL.y); }
void fragment() {
	float grain = n(vec2(p.x * 1.3, (p.z + p.y) * 16.0 + n(p.xz * 0.8) * 7.0));
	vec3 c = mix(vec3(0.5, 0.29, 0.12), vec3(0.8, 0.54, 0.26), grain * 0.75 + n(p.xz * 2.0) * 0.25);
	vec2 g = abs(fract(p.xz / grid + 0.5) - 0.5) * grid;
	float inside = step(max(abs(p.x), abs(p.z)), grid * 2.0 + 0.04);
	float line = top * inside * smoothstep(0.05, 0.03, min(g.x, g.y));
	float dot_ = top * smoothstep(0.17, 0.14, length(p.xz));
	float rim = top * smoothstep(half - 0.16, half - 0.12, max(abs(p.x), abs(p.z)));
	c = mix(c, vec3(0.3, 0.05, 0.03), rim);
	c = mix(c, vec3(0.05, 0.04, 0.04), max(line, dot_));
	// the four lines that lead away from him, while they are still open
	float lead = line * smoothstep(grid * 1.1, 0.2, length(p.xz));
	ALBEDO = c;
	ROUGHNESS = 0.55;
	EMISSION = c * 0.06 + vec3(1.0, 0.78, 0.35) * lead * lit;
}"

# black slate and white shell: both polished, the shell with its fine bent lines
const STONE := "shader_type spatial;
uniform float white = 0.0;
uniform float hot = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float lines = 0.5 + 0.5 * sin((p.x + 0.35 * p.z * p.z) * 46.0);
	vec3 c = mix(vec3(0.045, 0.05, 0.065), mix(vec3(0.86, 0.85, 0.8), vec3(0.68, 0.66, 0.6), lines * 0.7), white);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.6);
	ALBEDO = c;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = mix(vec3(0.4, 0.5, 0.65) * rim * 0.9, vec3(0.9, 0.95, 1.0) * (0.03 + rim * 0.22), white) + vec3(0.9, 0.97, 0.92) * hot;
	float near = smoothstep(2.4, 1.2, length(VERTEX));
	if (near > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < near) discard;
}"

static var _lens: SphereMesh
var pt := Vector3.ZERO
var fixed := false
var dark := 0.0
var wood: ShaderMaterial
var black: ShaderMaterial
var white: ShaderMaterial
var board: Node3D
var stones: Array = []          # the four beside him
var last: MeshInstance3D
var down := 0
var closed := false
var struck := false
var lies := false

static func set_out(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Weiqi3D:
	var s := Weiqi3D.new()
	s.tint = JADE
	s.begin(battle, into, who, def, mine, far)
	s.pt = s.at_foe()
	s.day_find()
	s.wood = Ships3D._mat("cao_wood", WOOD)
	s.black = Ships3D._mat("cao_black", STONE)
	s.white = Ships3D._mat("cao_white", STONE)
	s.white.set_shader_parameter("white", 1.0)
	s._lay()
	who.cast(s.show_t + MOVE * 4.0 + HUSH + FALL + REST + 0.35)
	who.play("guard", 1.0, 0.18)
	return s

func _process(dt: float) -> void:
	clock += dt
	if not is_instance_valid(f.holder) or not is_instance_valid(f.foe.holder):
		queue_free()
		return
	if ended() and phase in ["come", "moves", "hush"]:
		unmark()
		board.visible = false
		go("leave")
	match phase:
		"come":
			_come(dt)
		"moves":
			_moves()
		"hush":
			_hush()
		"leave":
			if clock > 1.5:
				queue_free()
	if phase != "leave":
		dark = move_toward(dark, 1.0, dt * 1.5)
	elif clock > 0.6:
		dark = move_toward(dark, 0.0, dt * 1.4)
	day(INK, dark)

func _come(dt: float) -> void:
	var k := clampf(clock / show_t, 0.0, 1.0)
	if not fixed:
		pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(12.0, 3.0, k)))
		if k >= 0.55:
			var to := settle(pt, clock - show_t * 0.55)
			if to != Vector3.INF:
				pt = to
				fixed = true
				var d := at_me() - pt
				board.rotation.y = (atan2(d.x, d.z) if d.length() > 0.3 else f.holder.global_rotation.y) + 0.35
				board.visible = true
				Sfx.play("weiqi_board")
				for i in 8:
					var a := TAU * i / 8.0
					Bits3D.dirt(world, pt + Vector3(cos(a), 0, sin(a)) * HALF, 9, 1.3)
	if fixed:
		var b := clampf((k - 0.55) / 0.35, 0.0, 1.0)
		board.global_position = pt + Vector3(0, lerpf(-0.5, 0.0, 1.0 - pow(1.0 - b, 3.0)), 0)
	mark(pt, CATCH, k)
	if k >= 1.0 and fixed:
		go("moves")
		unmark()
		f.cur = ""
		f.play("skill1", 1.2, 0.1)

static func _put(r: float, flat: float) -> Vector3:
	return Vector3(r, r * flat, r)

func _lay() -> void:
	if _lens == null:
		_lens = SphereMesh.new()
		_lens.radius = 1.0
		_lens.height = 2.0
		_lens.radial_segments = 30
		_lens.rings = 16
	board = Node3D.new()
	add_child(board)
	board.visible = false
	var b := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(HALF * 2.0, 0.34, HALF * 2.0)
	b.mesh = bx
	b.material_override = wood
	b.position.y = -0.13          # its face just over the sand
	board.add_child(b)
	wood.set_shader_parameter("lit", 0.0)
	for g: Array in PLAYED:
		_stone(Vector3(g[0], 0, g[1]) * GRID + Vector3(0, 0.26, 0), _put(0.58, 0.4), white if g[2] == 1 else black)
	for at: Vector3 in BESIDE:
		var s := _stone(at, _put(0.7, 0.5), black)
		s.visible = false
		stones.append(s)
	last = _stone(Vector3.ZERO, _put(2.0 if own else 1.7, 0.64), white)
	last.visible = false

func _stone(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _lens
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	board.add_child(mi)
	return mi

func _moves() -> void:
	wood.set_shader_parameter("lit", clampf(clock / 0.1, 0.0, 1.0) * 1.3)
	for i in 4:
		var k := clampf((clock - MOVE * i) / DROP, 0.0, 1.0)
		var s: MeshInstance3D = stones[i]
		s.visible = k > 0.0
		s.position = (BESIDE[i] as Vector3) + Vector3(0, 0.38 + 7.0 * (1.0 - k * k), 0)
		if k >= 1.0 and down <= i:
			down = i + 1
			Sfx.play("weiqi_tock")
			war.shake = maxf(war.shake, 0.22 + 0.08 * i)
			Bits3D.ring(world, s.global_position * Vector3(1, 0, 1) + Vector3(0, 0.1, 0), JADE, 1.3, 0.25)
			if i == 3:
				war._volley_hits(f, pt, CATCH, float(u["cut"]))
				go("hush")
				return

func _hush() -> void:
	# no line leads away any more; the white one hangs, turns slowly, and is down
	var k := clampf(clock / HUSH, 0.0, 1.0)
	var d := clampf((clock - HUSH) / FALL, 0.0, 1.0)
	wood.set_shader_parameter("lit", 1.3 * (1.0 - k))
	mark(pt, 1.9 if own else 1.5, k)
	last.visible = true
	var high := lerpf(9.0, 5.6 if own else 5.0, smoothstep(0.0, 1.0, k))
	last.position = Vector3(0, lerpf(high, 1.38, d * d), 0)
	last.rotation = Vector3(0.5 * (1.0 - d), clock * 1.5, 0.35 * (1.0 - d))
	if not struck and k >= 1.0:
		struck = true
		f.cur = ""
		f.play("heavy", 2.0, 0.05)
		f.anim.seek(0.3, true)
		Sfx.play("weiqi_last")
		Sfx.play("swing_heavy")
	if d >= 1.0 and not lies:
		lies = true
		war.shake = maxf(war.shake, 0.8)
		Bits3D.ring(world, pt + Vector3(0, 0.1, 0), JADE, 2.6, 0.25)
	if clock >= HUSH + FALL + REST:
		_blow()
		go("leave")

func _blow() -> void:
	unmark()
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 1.1)
	var mid := pt + Vector3(0, 0.9, 0)
	Bits3D.flash(world, mid + Vector3(0, 0.8, 0), JADE, 7.0, 0.4)
	Bits3D.sparks(world, mid, Vector3.UP, Color(0.95, 0.98, 1.0), 22, 8.0)
	Bits3D.ring(world, pt + Vector3(0, 0.1, 0), JADE, CATCH * 1.5, 0.45)
	var toward := at_me() - pt
	toward = toward.normalized() if toward.length() > 0.2 else Vector3.BACK
	# the board goes up in squares, the stones jump off it, the white one is in pieces
	var bx := BoxMesh.new()
	bx.size = Vector3(1.0, 0.26, 1.0)
	var n := 14 if Bits3D.lite else 26
	for i in n:
		var a := TAU * i / n + randf() * 0.2
		var r := randf_range(0.8, HALF)
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.5:
			o = -o              # not into the eyes of the one who is hit
		_fling(bx, wood, pt + o * r + Vector3(0, 0.2, 0), o * randf_range(1.0, 3.5) + Vector3(0, randf_range(4.0, 8.5) * (1.15 - 0.16 * r), 0), randf_range(0.45, 1.0) * (1.0 if own else 0.7))
	for s: MeshInstance3D in board.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D and (c as MeshInstance3D).mesh == _lens and c != last):
		var o := s.global_position - pt
		o.y = 0
		o = o.normalized()
		if not own and o.dot(-toward) > 0.5:
			o = -o
		_fling(_pebble(), s.material_override, s.global_position, o * randf_range(2.5, 5.0) + Vector3(0, randf_range(4.0, 7.0), 0), 0.55 if own else 0.38)
	if Thunder3D._shard == null:
		Thunder3D._shard = Thunder3D._plate()
	var bits := Ships3D._mat("cao_bits", STONE)
	bits.set_shader_parameter("white", 1.0)
	bits.set_shader_parameter("hot", 0.3)
	create_tween().tween_property(bits, "shader_parameter/hot", 0.0, 0.35)
	for i in (7 if Bits3D.lite else 14):
		var a := TAU * i / 14.0 + randf() * 0.4
		var o := Vector3(cos(a), 0, sin(a))
		if not own and o.dot(-toward) > 0.3:
			o = -o
		_fling(Thunder3D._shard, bits, mid + o * 0.8, o * randf_range(2.0, 5.5) + Vector3(0, randf_range(3.0, 7.0), 0), randf_range(0.5, 1.1) * (1.0 if own else 0.55))
	board.visible = false
	war._volley_hits(f, pt, CATCH, float(u["mult"]), float(u["down"]))

static var _peb: SphereMesh
static func _pebble() -> SphereMesh:
	if _peb == null:
		_peb = SphereMesh.new()
		_peb.radius = 1.0
		_peb.height = 0.9
		_peb.radial_segments = 20
		_peb.rings = 9
	return _peb

func _exit_tree() -> void:
	day(INK, 0.0)
