class_name Polish3D
## Small touches that make the arena read as a place (Yahya, Dec 31):
##   stone()   normal mapping: cracks cut into the stone of walls, gates, towers and rocks
##   shade()   a soft dark patch under a fighter where his body meets the sand
##   rim()     a thin line of light in the commander's colour round his outline
##   halo()    a warm ball of light round a torch flame and its pool on the sand
## Every picture here is made in code, none is a file. All but the shade are skipped
## with light effects on; the dev word "polishoff" shows the arena without them.

static func off() -> bool:
	return "polishoff" in OS.get_cmdline_user_args()

# ------------------------------------------------------------- soft shadows

## Soft directional shadows: the sun's shadow keeps its shape but loses its hard,
## stepped edge, so a fighter sits on the sand instead of being pasted on it.
## The shadow picture is spent on the fighting ground only (nearer far edge, two
## splits), then its edge is blurred and filtered, and it is let a little light so
## the sand's grain shows through it. Light effects keep the plain hard shadow.
static func sun(light: DirectionalLight3D) -> void:
	if light == null or off() or "softoff" in OS.get_cmdline_user_args():
		return
	if Bits3D.lite:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		return
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_split_1 = 0.3
	light.directional_shadow_blend_splits = true
	light.directional_shadow_max_distance = 34.0
	light.directional_shadow_fade_start = 0.85
	light.shadow_blur = 2.6
	light.shadow_opacity = 0.8
	light.shadow_bias = 0.06
	light.shadow_normal_bias = 1.2

# ---------------------------------------------------------------- stone cracks

static var _crack := {}

## {"normal": the grooves as a normal map, "mask": white with the cracks dark}.
## A cell noise gives a net of lines; a second, wide noise keeps only stretches of
## it, so the stone shows separate cracks and not a paving pattern; a fine noise
## roughens the face between them.
static func crack_tex() -> Dictionary:
	if not _crack.is_empty():
		return _crack
	const N := 512
	var cells := FastNoiseLite.new()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.cellular_jitter = 1.0
	cells.frequency = 0.012
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	cells.domain_warp_enabled = true
	cells.domain_warp_amplitude = 26.0
	cells.domain_warp_frequency = 0.02
	cells.seed = 11
	var keep := FastNoiseLite.new()
	keep.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	keep.frequency = 0.006
	keep.seed = 3
	var fine := FastNoiseLite.new()
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fine.frequency = 0.045
	fine.fractal_octaves = 4
	fine.seed = 5
	var a := cells.get_seamless_image(N, N)
	var b := keep.get_seamless_image(N, N)
	var c := fine.get_seamless_image(N, N)
	a.convert(Image.FORMAT_L8)
	b.convert(Image.FORMAT_L8)
	c.convert(Image.FORMAT_L8)
	var da := a.get_data()
	var db := b.get_data()
	var dc := c.get_data()
	var high := PackedByteArray()
	high.resize(N * N)
	var dark := PackedByteArray()
	dark.resize(N * N)
	for i in N * N:
		var line := 1.0 - smoothstep(0.0, 0.085, da[i] / 255.0)        # 1 on a cell edge
		line *= smoothstep(0.42, 0.6, db[i] / 255.0)                    # only where kept
		var rough := dc[i] / 255.0
		high[i] = int(clampf(0.72 + 0.28 * rough - 0.72 * line, 0.0, 1.0) * 255.0)
		dark[i] = int(clampf((0.9 + 0.1 * rough) * (1.0 - 0.6 * line), 0.0, 1.0) * 255.0)
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_L8, high)
	hi.convert(Image.FORMAT_RGBA8)
	hi.bump_map_to_normal_map(11.0)
	hi.generate_mipmaps()
	var mk := Image.create_from_data(N, N, false, Image.FORMAT_L8, dark)
	mk.convert(Image.FORMAT_RGB8)
	mk.generate_mipmaps()
	_crack = {"normal": ImageTexture.create_from_image(hi), "mask": ImageTexture.create_from_image(mk)}
	return _crack

static var _stone_of := {}
static var _only := {}

## A model's one picture paints its stone, its cloth banners and its wood together.
## This reads that picture and answers white where it is stone and black where it
## is red cloth, so no crack runs across a banner.
static func stone_only(pic: Texture2D) -> Texture2D:
	var key := pic.get_instance_id()
	if _only.has(key):
		return _only[key]
	var img := pic.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var d := img.get_data()
	var out := PackedByteArray()
	out.resize(256 * 256)
	for i in 256 * 256:
		var c := Color8(d[i * 3], d[i * 3 + 1], d[i * 3 + 2])
		# red and orange-red cloth sits below a hue of about 25 degrees; sandstone above
		var cloth := (1.0 - smoothstep(0.055, 0.085, c.h)) * smoothstep(0.35, 0.55, c.s)
		if c.h > 0.93:
			cloth = smoothstep(0.35, 0.55, c.s)
		out[i] = int((1.0 - cloth) * 255.0)
	var mk := Image.create_from_data(256, 256, false, Image.FORMAT_L8, out)
	mk.generate_mipmaps()
	_only[key] = ImageTexture.create_from_image(mk)
	return _only[key]


## Cuts the cracks into every stone surface under `piece`. The pictures lie on the
## world (three-sided), so they do not stretch with a piece's scale and run on
## unbroken from one wall block to the next. `size` = metres one picture covers.
static func stone(piece: Node, size := 5.0, depth := 1.0) -> void:
	if piece == null or Bits3D.lite or off():
		return
	for c in piece.find_children("*", "MeshInstance3D", true, false) + ([piece] if piece is MeshInstance3D else []):
		var mi: MeshInstance3D = c
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var old: Material = mi.get_active_material(si)
			if not (old is BaseMaterial3D):
				continue
			var key := "%d:%s:%s" % [old.get_instance_id(), size, depth]
			if not _stone_of.has(key):
				_stone_of[key] = cracked(old as BaseMaterial3D, size, depth)
			mi.set_surface_override_material(si, _stone_of[key])

static func cracked(old: BaseMaterial3D, size := 5.0, depth := 1.0) -> BaseMaterial3D:
	var m: BaseMaterial3D = old.duplicate()
	if Bits3D.lite or off():
		return m
	var t := crack_tex()
	m.detail_enabled = true
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.uv2_triplanar = true
	m.uv2_world_triplanar = true
	m.uv2_scale = Vector3.ONE / size
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = t["mask"]
	m.detail_normal = t["normal"]
	if m.albedo_texture != null:
		m.detail_mask = stone_only(m.albedo_texture)
	m.normal_enabled = true          # the detail normal needs the normal pass on
	m.normal_scale = depth
	m.roughness = maxf(m.roughness, 0.9)
	return m

# ------------------------------------------------------------- contact shade

static var _shade_mat: StandardMaterial3D = null

class Shade extends MeshInstance3D:
	var who: Node3D = null
	var bones: Skeleton3D = null
	var hips := -1
	var mat: StandardMaterial3D = null

	func _process(_dt: float) -> void:
		if who == null or not is_instance_valid(who):
			queue_free()
			return
		var p := who.global_position
		var up := maxf(p.y, 0.0)
		if bones != null and hips >= 0:
			var h: Vector3 = (bones.global_transform * bones.get_bone_global_pose(hips)).origin
			p = Vector3(h.x, p.y, h.z)
			up = maxf(up, h.y - 1.15)
		global_position = Vector3(p.x, 0.03, p.z)
		# off the sand the patch widens and thins out
		var k := clampf(1.0 - up / 2.2, 0.0, 1.0)
		scale = Vector3.ONE * (1.0 + (1.0 - k) * 0.6)
		mat.albedo_color.a = k * k
		visible = who.visible and k > 0.02

static func shade(holder: Node3D, wide := 1.25) -> void:
	if holder == null or off() or holder.get_parent() == null:
		return
	var g := Gradient.new()
	g.set_color(0, Color(0.1, 0.06, 0.03, 0.62))
	g.set_color(1, Color(0.1, 0.06, 0.03, 0.0))
	g.add_point(0.45, Color(0.1, 0.06, 0.03, 0.34))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gt
	m.disable_receive_shadows = true
	m.render_priority = 1
	var q := QuadMesh.new()
	q.size = Vector2(wide, wide)
	q.orientation = PlaneMesh.FACE_Y
	var s := Shade.new()
	s.mesh = q
	s.mat = m
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.who = holder
	for sk in holder.find_children("*", "Skeleton3D", true, false):
		s.bones = sk
		for i in s.bones.get_bone_count():
			if s.bones.get_bone_name(i).to_lower().ends_with("hips"):
				s.hips = i
				break
		break
	holder.get_parent().add_child(s)

# ------------------------------------------------------------------ rim light

static var _rim_code: Shader = null

## A thin line of light in his own colour round the fighter's outline, so he stands
## clear of the sand and the wall behind him. Weapons keep their own glow overlay.
static func rim(holder: Node3D, col: Color, k := 0.2) -> void:
	if holder == null or Bits3D.lite or off():
		return
	if _rim_code == null:
		_rim_code = Shader.new()
		_rim_code.code = "shader_type spatial;\nrender_mode unshaded, blend_add, shadows_disabled;\nuniform vec3 col : source_color = vec3(1.0, 0.8, 0.5);\nuniform float k = 0.5;\nvoid fragment() {\n\tfloat rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.5);\n\tALBEDO = col * rim * k;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = _rim_code
	# a pale shade of his colour: a full one tints the whole figure
	m.set_shader_parameter("col", col.lerp(Color.WHITE, 0.2))
	m.set_shader_parameter("k", k)
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if mi.material_overlay == null:
			mi.material_overlay = m
	holder.set_meta("rim_mat", m)

# ---------------------------------------------------------------- torch glow

static var _halo_code: Shader = null

## Warm light round one torch flame: a ball that is bright in the middle and fades
## to nothing at its edge (a solid shape, not a picture card), flickering, and a
## pool of the same light on the sand under it. The arena's own light is untouched.
static func halo(into: Node3D, at: Vector3, n := 0) -> void:
	if into == null or Bits3D.lite or off():
		return
	if _halo_code == null:
		_halo_code = Shader.new()
		_halo_code.code = "shader_type spatial;\nrender_mode unshaded, blend_add, shadows_disabled, depth_draw_never, fog_disabled;\nuniform vec3 col : source_color = vec3(1.0, 0.62, 0.22);\nuniform float k = 0.5;\nuniform float phase = 0.0;\nvoid fragment() {\n\tfloat core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);\n\tfloat fl = 0.82 + 0.12 * sin(TIME * 9.0 + phase) + 0.06 * sin(TIME * 23.0 + phase * 2.3);\n\tALBEDO = col * core * k * fl;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = _halo_code
	m.set_shader_parameter("phase", float(n) * 1.7)
	m.set_shader_parameter("k", 0.42)
	var ball := SphereMesh.new()
	ball.radius = 0.62
	ball.height = 1.24
	ball.radial_segments = 16
	ball.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	mi.global_position = at + Vector3(0, 0.18, 0)
	# the pool on the sand
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.6, 0.22, 0.3))
	g.set_color(1, Color(1.0, 0.45, 0.12, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = gt
	var q := QuadMesh.new()
	q.size = Vector2(4.2, 4.2)
	q.orientation = PlaneMesh.FACE_Y
	var pool := MeshInstance3D.new()
	pool.mesh = q
	pool.material_override = pm
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(pool)
	pool.global_position = Vector3(at.x, 0.035, at.z) * Vector3(0.96, 1.0, 0.96)
