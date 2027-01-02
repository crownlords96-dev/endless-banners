class_name Kiku3D
extends Node3D
## Kusunoki's sign, a half chrysanthemum floating on water, as solid shapes:
## `tail` = two strands of jade water wound behind his arrow (this node, a child of the arrow),
## `bloom` = the half flower that opens where the arrow goes in, over a splash,
## `great` = the whole flower that opens on the sand under his ultimate.
## Chosen by the def key "arrow_sign": "kiku".

const WATER := [Color(0.16, 0.78, 0.66), Color(0.02, 0.2, 0.22), Color(0.95, 0.85, 0.55)]
const LONG := 1.5
static var _petal: ArrayMesh
static var _strand: ArrayMesh

var _m: ShaderMaterial
var _was := Vector3.INF
var _age := 0.0
var _end := -1.0

static func of(f: Fighter3D) -> bool:
	return String((f.holder.get_meta("def", {}) as Dictionary).get("arrow_sign", "")) == "kiku"

# ---- the water behind the arrow

static func tail(arrow: Node3D, heavy := false, thin := 1.0) -> Kiku3D:
	var k := Kiku3D.new()
	arrow.add_child(k)
	k._m = Sign3D._water_mat(WATER, 0.85)
	for i in 2:
		var s := Bits3D._part(k, _strand_mesh(), k._m)
		s.rotation.z = PI * i
		s.scale = Vector3.ONE * (1.4 if heavy else 1.0) * Vector3(thin, thin, 1.0)
	k.scale = Vector3(1, 1, 0.02)
	return k

func _process(dt: float) -> void:
	_age += dt
	rotation.z += dt * 15.0
	var still := _was != Vector3.INF and global_position.distance_to(_was) < 0.01
	_was = global_position
	if _end < 0.0:
		# it grows out of the bow, so nothing stands in the shooter's face
		scale.z = clampf(_age / 0.12, 0.02, 1.0)
		if still:
			_end = 0.0
		return
	_end += dt
	scale.z = maxf(0.02, 1.0 - _end / 0.2)
	_m.set_shader_parameter("fade", clampf(_end / 0.2, 0.0, 1.0))
	if _end >= 0.2:
		queue_free()

## One strand: a soft cord, thin at both ends, wound once and a half round the arrow's line (+z).
static func _strand_mesh() -> ArrayMesh:
	if _strand == null:
		var rows := []
		var vs := []
		var n := 30
		for i in n + 1:
			var t := float(i) / n
			var a := t * TAU * 1.5
			var r := 0.03 + 0.11 * sin(PI * pow(t, 0.7))
			var c := Vector3(cos(a) * r, sin(a) * r, 0.2 + LONG * t)
			var fat := 0.036 * sin(PI * clampf(t * 0.94 + 0.05, 0.0, 1.0)) + 0.003
			var out := Vector3(cos(a), sin(a), 0)
			var row := []
			for j in 7:
				var b := TAU * (j % 6) / 6.0
				row.append(c + out * cos(b) * fat + Vector3(0, 0, 1) * sin(b) * fat * 1.9)
			rows.append(row)
			vs.append(0.9 - 0.75 * t)
		_strand = Sign3D._skin(rows, vs)
	return _strand

# ---- the flower

## One petal: along +y from its root, 1 long, hollow like a spoon, its front to +z.
static func _petal_mesh() -> ArrayMesh:
	if _petal == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 7
		var w := [0.05, 0.1, 0.145, 0.17, 0.175, 0.15, 0.09, 0.0]
		for face in 2:
			var grid := []
			for i in n + 1:
				var t := float(i) / n
				var row := []
				for j in 5:
					var x := j / 2.0 - 1.0
					var edge := 1.0 - x * x
					var z := 0.10 * t * t - 0.05 * edge * sin(PI * t) + (0.022 if face == 0 else -0.022) * edge
					row.append(Vector3(x * float(w[i]), t, z))
				grid.append(row)
			for i in n:
				for j in 4:
					var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
					if face == 1:
						q.reverse()
					for p: Array in q:
						var t := float(p[0]) / n
						var c := Color(0.92, 0.45, 0.06).lerp(Color(1.0, 0.82, 0.4), smoothstep(0.1, 0.65, t))
						c = c.lerp(Color(0.97, 1.0, 0.9), smoothstep(0.72, 1.0, t) * 0.9)
						st.set_color(c)
						st.add_vertex(grid[p[0]][p[1]])
		st.generate_normals()
		_petal = st.commit()
	return _petal

static func _petal_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.45
	m.rim_enabled = true
	m.rim = 0.6
	m.emission_enabled = true
	m.emission = Color(1.0, 0.82, 0.45)
	m.emission_energy_multiplier = 0.34
	return m


## The petals of one ring. `tilt` from shut (along the axis) to open; they live under `r`, whose
## +z is the flower's axis and +y its top.
static func _ring_of(r: Node3D, n: int, from: float, to: float, long: float, z: float, m: Material) -> Array:
	var all := []
	for i in n:
		var hub := Node3D.new()
		r.add_child(hub)
		hub.rotation.z = lerpf(from, to, (i + 0.5) / n)
		hub.position = Vector3(0, 0, z)
		var mi := Bits3D._part(hub, _petal_mesh(), m)
		mi.scale = Vector3.ONE * long
		all.append(mi)
	return all

static func _tilt(all: Array, deg: float) -> void:
	for p: MeshInstance3D in all:
		p.rotation.x = deg_to_rad(deg)

## The half flower where the arrow went in; `dir` looks back at the shooter.
static func bloom(into: Node3D, at: Vector3, dir: Vector3, big := 1.0) -> void:
	var r := Sign3D._root(into, at + dir * 0.12, 0.95)
	var flat := Vector3(dir.x, 0, dir.z)
	r.rotation.y = atan2(flat.x, flat.z)
	var m := _petal_mat()
	var long := 0.62 * big
	var outer := _ring_of(r, 9, -1.72, 1.72, long, 0.0, m)
	var inner := _ring_of(r, 6, -1.5, 1.5, long * 0.62, 0.05, m)
	_tilt(outer, 82.0)
	_tilt(inner, 88.0)
	r.scale = Vector3.ONE * 0.3
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(d: float) -> void: _tilt(outer, d), 82.0, 14.0, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(d: float) -> void: _tilt(inner, d), 88.0, 34.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	r.create_tween().tween_callback(func() -> void: _shed(into, outer + inner, m, dir, 2.4)).set_delay(0.46)
	Sign3D._splash(into, at + Vector3(0, -0.12, 0), dir, WATER, 0.62 * big, false)

## The petals come off and fall.
static func _shed(into: Node3D, all: Array, m: StandardMaterial3D, dir: Vector3, power: float) -> void:
	for i in all.size():
		var p: MeshInstance3D = all[i]
		if not is_instance_valid(p) or (Bits3D.lite and i % 2 == 1):
			continue
		var g := p.global_transform
		var out := g.basis.y.normalized()
		p.visible = false
		var mi := Bits3D._part(into, p.mesh, m)
		mi.global_transform = g
		var v := out * randf_range(0.5, 1.0) * power + dir * randf_range(0.2, 0.9) + Vector3(0, randf_range(0.6, 1.6), 0)
		var spin := Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
		var life := 0.95
		var fly := func(t: float) -> void:
			var at := g.origin + v * t + Vector3(0, -3.2 * t * t, 0)
			at.y = maxf(at.y, 0.03)
			var s := 1.0 - smoothstep(0.55, 1.0, t / life)
			mi.global_transform = Transform3D(Basis.from_euler(spin * t) * g.basis * maxf(0.02, s), at)
		var tw := mi.create_tween()
		tw.tween_method(fly, 0.0, life, life)
		tw.tween_callback(mi.queue_free)

## The whole flower on the sand, `rad` wide, and the water that carries it.
## `near` = it opens under the one who looks: the water stays low.
static func great(into: Node3D, at: Vector3, rad: float, near := false) -> void:
	var r := Sign3D._root(into, at + Vector3(0, 0.12, 0), 1.7)
	r.rotation.x = -PI * 0.5      # its axis looks up
	var m := _petal_mat()
	var outer := _ring_of(r, 14, 0.0, TAU, rad, 0.0, m)
	var mid := _ring_of(r, 12, 0.2, TAU + 0.2, rad * 0.72, 0.06, m)
	var inner := _ring_of(r, 8, 0.0, TAU, rad * 0.42, 0.12, m)
	r.scale = Vector3.ONE * 0.15
	var open := func(k: float) -> void:
		_tilt(outer, lerpf(86.0, 9.0, k))
		_tilt(mid, lerpf(88.0, 24.0, k))
		_tilt(inner, lerpf(89.0, 46.0, k))
	open.call(0.0)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3.ONE, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(open, 0.0, 1.0, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	r.create_tween().tween_callback(func() -> void: _shed(into, outer + mid, m, Vector3.UP, 2.6)).set_delay(1.15)
	r.create_tween().tween_property(r, "scale", Vector3.ONE * 0.01, 0.3).set_delay(1.35)
	# a crown of water thrown up round it, twice, and a ring that runs out over the sand
	for i in (1 if Bits3D.lite else 2):
		var wm := Sign3D._water_mat(WATER, 0.8)
		var c := Bits3D._part(into, Sign3D._crown_mesh(), wm)
		c.global_position = at
		c.rotation.y = i * 0.4
		var w := rad * (1.2 - 0.45 * i) * (0.85 if near else 1.0)
		var h := rad * (0.34 + 0.24 * i) * (0.6 if near else 1.0)
		c.scale = Vector3(w * 0.3, h * 0.1, w * 0.3)
		var t := c.create_tween().set_parallel(true)
		t.tween_property(c, "scale", Vector3(w, h, w), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.chain().tween_property(c, "scale", Vector3(w * 1.25, h * 0.35, w * 1.25), 0.4).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(c.queue_free)
		Sign3D._burn(c, wm, 0.16 + 0.06 * i, 0.3)
	Bits3D.ring(into, at + Vector3(0, 0.08, 0), (WATER[0] as Color).lerp(Color(0.7, 1.0, 0.9), 0.4), rad * 2.1, 0.55)
	var foam := Color(0.92, 1.0, 0.97)
	Sign3D._grains(into, at + Vector3(0, 0.3, 0), Vector3.UP, [foam, WATER[0], foam], 30 if Bits3D.lite else 60, 7.0, Vector3(0.05, 0.08, 0), 0.9, 50.0, 11.0, false, 0.9)

# ---- the man of straw

## He was not there: a straw man in his armour stands in his place, and falls apart.
static func double(into: Node3D, at: Vector3, yaw: float, stand := 0.45) -> void:
	var path := "res://assets/3d/fx/kusunoki_ult_straw.glb"
	if not ResourceLoader.exists(path):
		return
	var n := Sign3D._root(into, Vector3(at.x, 0, at.z), stand + 0.5)
	n.rotation.y = yaw
	var body: Node3D = (load(path) as PackedScene).instantiate()
	n.add_child(body)
	var s := Straw3D.TALL * 1.15
	body.scale = Vector3.ONE * s
	Straw3D.stalks(into, n.global_position, 16, 2.0)
	var tw := body.create_tween()
	tw.tween_property(body, "rotation:x", -0.12, stand * 0.5)
	tw.tween_property(body, "rotation:x", 0.1, stand * 0.5)
	tw.tween_callback(func() -> void:
		Straw3D.stalks(into, n.global_position, 46, 3.6)
		Sfx.play("wind"))
	tw.tween_property(body, "scale", Vector3(s * 1.35, 0.01, s * 1.35), 0.2).set_ease(Tween.EASE_IN)
	tw.tween_callback(body.hide)
