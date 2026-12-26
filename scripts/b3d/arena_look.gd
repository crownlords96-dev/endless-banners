class_name ArenaLook
extends RefCounted
## The arena's light and surfaces (Yahya, Dec 26): filmic tone mapping, bloom on
## glowing parts, dusty haze, a rim of light on the fighters, soft sun shadows,
## a dark patch where bodies meet the sand, and noise-made grain, bumps and
## roughness on the sand.
##
## The game draws with the Compatibility renderer (phones and the web build), which
## has no volumetric fog, screen-space ambient occlusion or subsurface scattering.
## Those three are stood in for here: height + distance haze, a soft ground patch
## under every fighter, and (for cloth later) a back-light term.

## Dev only: draw the arena the old way (for before / after pictures).
static var off := false
static var _blob_tex: GradientTexture2D
static var _noise := {}

## Tone mapping, bloom and haze on the arena's Environment.
static func env(e: Environment) -> void:
	if off:
		return
	# ACES filmic: bright sand and effects roll off softly instead of burning white
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.0
	e.tonemap_white = 3.2
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.42
	e.adjustment_contrast = 1.14
	# emissive bloom: only parts brighter than the lit sand glow (fire, steel sparks, lightning)
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.glow_strength = 1.0
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.35
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# dust haze: thicker near the sand, thinning with height, warm toward the sun
	e.fog_enabled = true
	e.fog_light_color = Color("#f0b684")
	e.fog_density = 0.006
	e.fog_height = 3.2
	e.fog_height_density = 0.025
	e.fog_sun_scatter = 0.25
	e.fog_aerial_perspective = 0.0

## Soft-edged sun shadows that hold the fighters on the ground.
static func sun(s: DirectionalLight3D) -> void:
	if off:
		return
	s.shadow_enabled = true
	s.shadow_blur = 1.6
	s.shadow_bias = 0.06
	s.shadow_normal_bias = 1.4
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	s.directional_shadow_blend_splits = true
	s.directional_shadow_fade_start = 0.85

static func _noise_tex(key: String, freq: float, as_normal: bool, bump := 4.0) -> NoiseTexture2D:
	if _noise.has(key):
		return _noise[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 4
	n.seed = 96
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.as_normal_map = as_normal
	if key == "sand_d":
		# grain only shades a little: from 82% to full brightness
		var g := Gradient.new()
		g.set_color(0, Color(0.82, 0.8, 0.78))
		g.set_color(1, Color(1, 1, 1))
		t.color_ramp = g
	t.bump_strength = bump
	_noise[key] = t
	return t

## Sand: noise grain breaks the flat colour, a noise normal map gives ripples that
## catch the sun, and a roughness map lets packed patches shine a little.
static func sand(m: StandardMaterial3D) -> void:
	if off:
		return
	m.normal_enabled = true
	m.normal_texture = _noise_tex("sand_n", 0.09, true, 3.0)
	m.normal_scale = 0.45
	m.roughness_texture = _noise_tex("sand_r", 0.02, false)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.35
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _noise_tex("sand_d", 0.05, false)
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1

## A fighter: a thin warm rim of light along the outline (Fresnel) so the body
## stands out from the sand, and a soft dark patch at the feet.
static func fighter(holder: Node3D, rim := 0.5) -> void:
	if holder == null or off:
		return
	for n in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src := mi.get_active_material(si) as StandardMaterial3D
			if src == null or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.rim_enabled = true
			m.rim = rim
			m.rim_tint = 0.35
			mi.set_surface_override_material(si, m)
	if holder.get_node_or_null("GroundShade") == null:
		holder.add_child(_blob())

static func _blob() -> MeshInstance3D:
	if _blob_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.5))
		g.set_color(1, Color(0, 0, 0, 0.0))
		g.add_point(0.55, Color(0, 0, 0, 0.22))
		_blob_tex = GradientTexture2D.new()
		_blob_tex.gradient = g
		_blob_tex.fill = GradientTexture2D.FILL_RADIAL
		_blob_tex.fill_from = Vector2(0.5, 0.5)
		_blob_tex.fill_to = Vector2(1.0, 0.5)
		_blob_tex.width = 64
		_blob_tex.height = 64
	var q := PlaneMesh.new()
	q.size = Vector2(1.5, 1.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _blob_tex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.render_priority = -1
	var mi := MeshInstance3D.new()
	mi.name = "GroundShade"
	mi.mesh = q
	mi.material_override = m
	mi.position.y = 0.025
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
