## Cut-out "puppet" for the unit sprites: 40x24 game pixels, drawn from
## HD textures with RES texture pixels per game pixel (see Hd).
## The sprite is split into parts (back leg, front leg, body, weapon arm, head)
## that move on whole pixels, so the art stays crisp, and the weapon arm
## swings around its shoulder. Animations are computed from time, so the
## caller just says which one to show and how far along it is.
class_name Puppet
extends Node2D

const RES := Hd.SCALE

# name -> [region, pivot] in game pixels; drawn in this order (back to front)
const PARTS := [
	["leg_b", Rect2(0, 20, 15, 4), Vector2(12, 20)],
	["leg_f", Rect2(15, 20, 25, 4), Vector2(17, 20)],
	["body", Rect2(0, 14, 21, 6), Vector2(15, 20)],
	["weapon", Rect2(21, 14, 19, 6), Vector2(21, 17)],
	["head", Rect2(0, 0, 40, 14), Vector2(15, 14)],
]

var parts := {}
var flipped := false
## Village walking: "side" (profile), "front" (toward the camera) or "back".
## Heroes with a front/back rig (hero_<cls>_f / _b) turn to match.
var walk_view := "side"
var anim := "idle"

## Drawn (high-resolution) unit art: one picture, feet at the bottom centre,
## animated as a whole (lean, lunge, bob, fall) instead of cut-out parts.
const ART_H := 36.0 # game pixels tall (the old pixel sprites were 24)
var art := Sprite2D.new()
var art_on := false
var art_k := 1.0
## Cut-out rig (scripts/rig.gd) used instead of the single picture when the
## art has one: arms and legs bend at the joints.
var rig: Rig
var rig_id := ""
var rig_src: Texture2D
var rig_wpn: Texture2D
## Pixel look (Yahya, Dec 12): the rig is drawn into its own small canvas
## where the body is PIX_H pixels tall, then shown at the usual size with
## hard pixels and a dark outline, so the units read as pixel art next to
## the painted backgrounds (about 2 unit pixels per background pixel).
## Free pixel (Yahya, Dec 18): off, so rigs draw straight at full resolution
## with smooth motion. Set true to bring the old pixel look back.
static var pixel := false
const PIX_H := 165.0
const VP := Vector2i(512, 320)
const FEET := Vector2(256.0, 250.0)
var vp: SubViewport
var view: Sprite2D
static var _px_shader: Shader

func _init() -> void:
	for d in PARTS:
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		var rg: Rect2 = d[1]
		var pv: Vector2 = d[2]
		rg = Rect2(rg.position * RES, rg.size * RES)
		pv *= RES
		s.region_rect = rg
		s.offset = rg.position - pv
		s.position = pv
		add_child(s)
		parts[d[0]] = s
	art.centered = false
	art.visible = false
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(art)

func set_texture(tex: Texture2D) -> void:
	if tex == null:
		return
	var is_art := tex.get_height() >= 128
	var rid := String(tex.get_meta("art_id", "")) if tex.has_meta("art_id") else ""
	var turned := false
	if walk_view != "side" and is_art and rid.begins_with("hero_"):
		# village walk views: the class's front / back rig (plain colours)
		var fid := "hero_%s_%s" % [rid.get_slice("_", 1), "f" if walk_view == "front" else "b"]
		if Rig.has_rig(fid):
			rid = fid
			turned = true
	if is_art and rid != "" and Rig.has_rig(rid):
		if rig == null:
			rig = Rig.new()
			if pixel:
				_make_view()
				rig.mipmaps = true
				vp.add_child(rig)
			else:
				add_child(rig)
		var rtex: Texture2D = tex.get_meta("rig_tex") if tex.has_meta("rig_tex") and not turned else null
		if turned:
			var mk := "rig_tex_" + rid.right(1)
			rtex = tex.get_meta(mk) if tex.has_meta(mk) else null
		var wtex: Texture2D = tex.get_meta("rig_weapon") if tex.has_meta("rig_weapon") and not turned else null
		if rig_id != rid or rig_src != rtex or rig_wpn != wtex:
			rig_id = rid
			rig_src = rtex
			rig_wpn = wtex
			rig.build(rid, rtex)
			if wtex != null:
				rig.set_weapon(wtex)
		rig.visible = true
		if view != null:
			view.visible = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		art.visible = false
		art_on = true
		for s in parts.values():
			(s as Sprite2D).visible = false
		pose(anim, 0.0, 0.0)
		return
	if rig != null and rig.visible:
		rig.visible = false
		if view != null:
			view.visible = false
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		rig_id = ""
		art_on = not is_art
	if is_art:
		if art.texture != tex:
			art.texture = tex
			art.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
			art_k = ART_H * RES / float(tex.get_height())
	else:
		for s in parts.values():
			(s as Sprite2D).texture = tex
	if is_art != art_on:
		art_on = is_art
		art.visible = art_on
		for s in parts.values():
			(s as Sprite2D).visible = not art_on
		pose(anim, 0.0, 0.0)

## Place the puppet so the body's left edge (column 8 of the sprite, or the
## mirrored edge when flipped) lands at x = body_left, top row at y = top.
func place(body_left: float, top: float, sc: float, flip: bool) -> void:
	flipped = flip
	if flip:
		scale = Vector2(-sc, sc) / RES
		position = Vector2(body_left + 22.0 * sc, top)
	else:
		scale = Vector2(sc, sc) / RES
		position = Vector2(body_left - 8.0 * sc, top)

func _part(part: String, dx: float, dy: float, rot: float = 0.0) -> void:
	var s: Sprite2D = parts[part]
	var base: Vector2 = s.region_rect.position - s.offset
	# offsets are in game pixels; the HD texture lets them move in half steps
	s.position = base + Vector2(roundf(dx * RES), roundf(dy * RES))
	s.rotation = rot

## anim: idle | attack | hit | walk | cheer | die. k = 0..1 progress for
## one-shot animations, time = seconds for looping ones.
func pose(a: String, k: float, time: float) -> void:
	if not has_rig():
		# the knockdown and the parry are drawn by rigs only
		if a == "knock":
			a = "hit"
			k = minf(1.0, k * 3.0)
		elif a == "stagger" or a == "shoved":
			a = "hit"
			k = minf(1.0, k * 2.0)
		elif a == "parry":
			a = "idle"
		elif a == "slide" or a == "jump":
			a = "walk"
	anim = a
	if art_on:
		_art_pose(a, k, time)
		return
	var head := Vector2.ZERO
	var body := Vector2.ZERO
	var wpn := Vector2.ZERO
	var rot := 0.0
	var lb := Vector2.ZERO
	var lf := Vector2.ZERO
	match a:
		"idle":
			var b := 1.0 if fmod(time, 1.4) > 0.7 else 0.0
			head.y = b
			wpn.y = 1.0 if fmod(time + 0.35, 1.4) > 0.7 else 0.0
			rot = sin(time * 2.2) * 0.05
		"attack":
			# wind up (raise the weapon back), then strike through
			if k < 0.35:
				var q := k / 0.35
				rot = -0.9 * q
				head.x = -1.0 * q
				body.x = -1.0 * q
			else:
				var q2 := minf(1.0, (k - 0.35) / 0.3)
				rot = lerpf(-0.9, 0.55, q2)
				head.x = 2.0 * q2
				body.x = 1.0 * q2
				wpn.x = 2.0 * q2
				if k > 0.8:
					var back := (k - 0.8) / 0.2
					rot = lerpf(0.55, 0.0, back)
					head.x = 2.0 * (1.0 - back)
					body.x = 1.0 - back
					wpn.x = 2.0 * (1.0 - back)
		"hit":
			var s := Rig.impact(k)
			head.x = -roundf(2.0 * s)
			body.x = -roundf(1.0 * s)
			wpn.x = -roundf(1.0 * s)
			rot = -0.35 * s
		"walk":
			var ph := sin(time * 14.0)
			lb.y = -1.0 if ph > 0.0 else 0.0
			lf.y = -1.0 if ph <= 0.0 else 0.0
			lb.x = 1.0 if ph > 0.0 else 0.0
			lf.x = -1.0 if ph <= 0.0 else 0.0
			head.y = 1.0 if absf(ph) < 0.5 else 0.0
			rot = ph * 0.15
		"cheer":
			var j := absf(sin(time * 6.0))
			var up := -roundf(j * 3.0)
			head.y = up
			body.y = up
			wpn.y = up
			lb.y = up
			lf.y = up
			rot = -1.3 + sin(time * 12.0) * 0.15
		"die":
			head.y = roundf(k * 3.0)
			head.x = -roundf(k * 2.0)
			rot = 0.9 * k
			wpn.y = roundf(k * 2.0)
	_part("head", head.x, head.y)
	_part("body", body.x, body.y)
	_part("weapon", wpn.x, wpn.y, rot)
	_part("leg_b", lb.x, lb.y)
	_part("leg_f", lf.x, lf.y)

## Whole-body animation for drawn art. Offsets in game pixels, pivot at the feet.
func _art_pose(a: String, k: float, time: float) -> void:
	if rig != null and rig.visible:
		var sq := Rig.squash(k) if a == "hit" else Vector2.ONE
		_rig_xf(sq)
		rig.pose(a, k, time)
		return

	var off := Vector2.ZERO
	var rot := 0.0
	var sy := 1.0
	match a:
		"idle":
			var br := sin(time * 2.6)
			sy = 1.0 + 0.014 * br
			rot = 0.01 * sin(time * 1.3)
		"attack":
			if k < 0.35:
				var q := k / 0.35
				rot = -0.1 * q
				off.x = -1.5 * q
				sy = 1.0 - 0.03 * q
			else:
				var q2 := minf(1.0, (k - 0.35) / 0.3)
				rot = lerpf(-0.1, 0.14, q2)
				off.x = lerpf(-1.5, 5.0, q2)
				if k > 0.8:
					var back := (k - 0.8) / 0.2
					rot = lerpf(0.14, 0.0, back)
					off.x = lerpf(5.0, 0.0, back)
		"hit":
			var s := Rig.impact(k)
			off.x = -3.0 * s
			rot = -0.12 * s
			sy = Rig.squash(k).y
		"walk":
			var ph := sin(time * 14.0)
			off.y = -absf(ph) * 1.2
			rot = ph * 0.04
		"cheer":
			var j := absf(sin(time * 6.0))
			off.y = -j * 4.0
			sy = 1.0 + 0.04 * j
			rot = sin(time * 6.0) * 0.03
		"die":
			rot = -1.45 * k
			off.y = k * 2.0
	art.position = Vector2(15.0, 24.0) * RES + off * RES
	art.rotation = rot
	# squash conserves mass: as wide as it got shorter
	art.scale = Vector2(art_k / sy if a == "hit" else art_k, art_k * sy)

## Special skill moves (spin, rise, thrust, slam, cast), k = 0..1. Drawn
## pictures fall back to the plain attack.
func move_pose(m: String, k: float, time: float) -> void:
	anim = "attack"
	if rig != null and rig.visible:
		# a spin turns the body round: squash through the side view
		var sx := cos(k * TAU) if m == "spin" else 1.0
		_rig_xf(Vector2(sx if absf(sx) > 0.15 else signf(sx + 0.0001) * 0.15, 1.0))
		rig.move_pose(m, k, time)
		return
	pose("attack", k, time)


## True when this unit is drawn by a bone rig (falls, parry, dropped weapons).
func has_rig() -> bool:
	return art_on and rig != null and rig.visible

## Place the rig: feet at the sprite's foot point, sq = extra squash/stretch.
func _rig_xf(sq: Vector2) -> void:
	var rk := ART_H * RES / rig.height
	if view == null:
		rig.position = Vector2(15.0, 24.0) * RES
		rig.rotation = 0.0
		rig.scale = Vector2(rk * sq.x, rk * sq.y)
		rig.outer_on = false
		return
	var pk := PIX_H / rig.height
	rig.position = FEET
	rig.rotation = 0.0
	rig.scale = Vector2(pk, pk)
	var vk := ART_H * RES / PIX_H
	view.position = Vector2(15.0, 24.0) * RES
	view.scale = Vector2(vk * sq.x, vk * sq.y)
	# the rig's springs, wind and dropped weapons need its place on screen
	rig.outer_on = is_inside_tree()
	if rig.outer_on:
		rig.outer = view.get_global_transform() * Transform2D(0.0, view.offset) * rig.transform

## A point in the rig's canvas (its global coordinates) as a canvas point.
func rig_point(p: Vector2) -> Vector2:
	if view == null:
		return p
	return view.to_global(p + view.offset)

func _make_view() -> void:
	vp = SubViewport.new()
	vp.size = VP
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	view = Sprite2D.new()
	view.centered = false
	view.offset = -FEET
	view.texture = vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _px_shader == null:
		_px_shader = Shader.new()
		_px_shader.code = PX_SHADER
	var m := ShaderMaterial.new()
	m.shader = _px_shader
	view.material = m
	add_child(view)

## Hard pixels: solid where the body covers at least half a pixel, a dark
## outline just outside it, see-through effects (smears, sparks) kept soft.
const PX_SHADER := """
shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
vec4 at(sampler2D t, vec2 uv) { return texture(t, uv); }
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	vec4 o;
	if (c.a >= 0.5) {
		o = vec4(c.rgb / c.a, 1.0);
	} else {
		vec3 acc = vec3(0.0);
		float n = 0.0;
		vec4 s;
		s = texture(TEXTURE, UV + vec2(px.x, 0.0)); if (s.a >= 0.5) { acc += s.rgb / s.a; n += 1.0; }
		s = texture(TEXTURE, UV - vec2(px.x, 0.0)); if (s.a >= 0.5) { acc += s.rgb / s.a; n += 1.0; }
		s = texture(TEXTURE, UV + vec2(0.0, px.y)); if (s.a >= 0.5) { acc += s.rgb / s.a; n += 1.0; }
		s = texture(TEXTURE, UV - vec2(0.0, px.y)); if (s.a >= 0.5) { acc += s.rgb / s.a; n += 1.0; }
		if (n > 0.0) {
			o = vec4(acc / n * 0.28, 1.0);
		} else if (c.a >= 0.08) {
			o = vec4(c.rgb / c.a, c.a);
		} else {
			o = vec4(0.0);
		}
	}
	COLOR = o * tint;
}
"""

# ---------------- golden outline (a commander's ultimate, Yahya Dec 19) ----------------
## a = 0..1 strength of a golden glowing edge round the whole body (rig only).
## The rig is drawn through a CanvasGroup once a glow is asked for, so the edge
## follows the body's outline, not each limb.
var _glow_cg: CanvasGroup
var _glow_mat: ShaderMaterial
static var _glow_shader: Shader
const GLOW_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 line_color : source_color = vec4(1.0, 0.86, 0.4, 1.0);
uniform float strength = 0.0;
uniform float width = 2.0;
void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) { c.rgb /= c.a; }
	if (strength <= 0.001) {
		COLOR = c;
	} else {
		// a bright gold line hugging the body, then a soft halo fading outwards
		vec2 d = SCREEN_PIXEL_SIZE * width;
		float line = 0.0;
		float halo = 0.0;
		for (int i = 0; i < 16; i++) {
			float an = float(i) * 0.3927;
			vec2 off = vec2(cos(an), sin(an));
			line = max(line, textureLod(screen_texture, SCREEN_UV + off * d, 0.0).a);
			halo = max(halo, textureLod(screen_texture, SCREEN_UV + off * d * 2.5, 0.0).a * 0.55);
			halo = max(halo, textureLod(screen_texture, SCREEN_UV + off * d * 4.5, 0.0).a * 0.25);
		}
		float edge = max(line, halo);
		edge = clamp(edge - c.a, 0.0, 1.0) * strength;
		// the body itself catches a little of the light near its rim
		vec3 body = c.rgb + line_color.rgb * 0.18 * strength * (1.0 - c.a * 0.4);
		vec3 rgb = mix(body, line_color.rgb * 1.15, edge / max(c.a + edge, 0.0001));
		COLOR = vec4(rgb, clamp(c.a + edge, 0.0, 1.0));
	}
}
"""

func set_glow(a: float) -> void:
	if rig == null or view != null:
		return
	if _glow_cg == null:
		if a <= 0.0:
			return
		if _glow_shader == null:
			_glow_shader = Shader.new()
			_glow_shader.code = GLOW_SHADER
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = _glow_shader
		_glow_cg = CanvasGroup.new()
		_glow_cg.fit_margin = 16.0
		_glow_cg.clear_margin = 16.0
		_glow_cg.material = _glow_mat
		add_child(_glow_cg)
		move_child(_glow_cg, rig.get_index())
		rig.reparent(_glow_cg, false)
	_glow_mat.set_shader_parameter("strength", clampf(a, 0.0, 1.0))

