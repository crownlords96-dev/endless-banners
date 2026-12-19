## Cut-out character with bones (Spine/Rive style): head, torso, cape, two arms
## (upper + forearm), two legs (thigh + shin), the held item and an off-hand
## shield. The parts come from assets/art/rigs/<id>.png, laid out by
## tools/build_rig.py (RigData).
## Angles are radians relative to the parent bone, positive = clockwise.
## A held item is drawn with its business end pointing down from the grip, so
## its world angle w points that end along (-sin w, cos w): -PI/2 = forward.
## The rig faces right; its origin is the ground point between the feet.
class_name Rig
extends Node2D

const BACK := Color(0.74, 0.74, 0.82)
## A sword leaves the fist across the forearm (thumb side forward), so the
## hand closes round the handle: blade angle relative to the forearm.
const GRIP_REL := -PI / 2.0
const WRIST := 0.6
const ELBOW_BACK := 0.05
const BODY := ["head", "torso", "thigh_f", "thigh_b", "shin_f", "shin_b"]

var parts := {}      # name -> {spr, pivot, parent, at, size}
var order: Array = []  # parents before children
var ang := {}
var kind := "sword"
var size := 1.0
## Set by Puppet when the rig is drawn in its own pixel canvas: the rig's
## real transform on screen (for facing, wind and the springs).
var outer := Transform2D.IDENTITY
var outer_on := false
## Drawn small (pixel canvas): textures get mipmaps so they shrink cleanly.
var mipmaps := false
static var _mips := {}

func _mip(tex: Texture2D) -> Texture2D:
	if not mipmaps or tex == null:
		return tex
	if tex is ImageTexture:
		var im0 := tex.get_image()
		if im0 != null and im0.has_mipmaps():
			return tex
	if _mips.has(tex):
		return _mips[tex]
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	img.decompress()
	img.clear_mipmaps()  # rebuilt by _mip after the edits below
	img.generate_mipmaps()
	var it := ImageTexture.create_from_image(img)
	if tex.resource_path != "":
		_mips[tex] = it
	return it
var swing := 0       # which blow of a sword chain: 0 chop, 1 rising slash, 2 jump smash, 3 charged thrust
var sig := ""        # an Ascendant champion's signature strike (RigData "sig")
var height := 1.0    # rest height in atlas pixels (soles to top of head)
var ground := 0.0
var _wrist := 0.6     # how far the wrist bends this pose
var _wt := {}        # held items: wanted world angle
## side (profile, battle) or front / back (village walk views, see _pose_fb)
var view := "side"
var rig_id := ""      # the RigData id this rig was built from
var plant_pal: Array = []   # emote weapon-plant burst colours (Emotes.plant_pal); empty = gold
## the RigData id this rig was built from
var rig_name := ""
var _sy := {}        # front/back views: part -> height scale (foreshortening)
var _flat := false   # lying or kneeling: the lowest body point sits on the ground
var _quiet := false  # no motion smear (falls, deaths)
var _drop := {}      # dropped items: name -> [u 0..1, ground x, rotation, squash]
var _clang := 0.0    # parry flash 0..1 at _clang_pt
var _clang_pt := Vector2.ZERO
var _clang_node: Node2D
var _glow_back: Node2D   # additive light behind the body
var _glow_front: Node2D  # additive light over the body
var _back_node: Node2D   # drawn behind the body (emote props, dragon shadow)

static func has_rig(id: String) -> bool:
	return RigData.RIGS.has(id) and ResourceLoader.exists("res://assets/art/rigs/%s.png" % id)

## Capes whose clasp and top fold sit over the chest while the rest hangs
## behind: rows of the cape art (from its top) cut off into "cape_top".
const CAPE_TOP := {"hero_armored": 30}

func _split_cape(id: String) -> void:
	if not CAPE_TOP.has(id) or not parts.has("cape") or not parts.has("torso"):
		return
	var c: Dictionary = parts["cape"]
	var cs: Sprite2D = c["spr"]
	var s := Sprite2D.new()
	s.texture = cs.texture
	s.texture_filter = cs.texture_filter
	s.centered = false
	s.region_enabled = true
	var r := cs.region_rect
	s.region_rect = Rect2(r.position, Vector2(r.size.x, float(CAPE_TOP[id])))
	s.offset = cs.offset
	s.flip_h = cs.flip_h
	s.modulate = cs.modulate
	add_child(s)
	move_child(s, (parts["torso"]["spr"] as Node).get_index() + 1)
	parts["cape_top"] = {"spr": s, "pivot": c["pivot"], "parent": "torso", "at": c["at"], "size": Vector2(r.size.x, float(CAPE_TOP[id]))}

## Rig Editor layer picks: a part sent to the very front or back of the rig.
## the Rig Editor applies its own unsaved picks instead
static var no_layers := false
## the Rig Editor's unsaved tweaks, used while no_layers is on
static var editor_tw := {}

func apply_layers(lay: Dictionary = {}, force := false) -> void:
	if no_layers and not force:
		return
	if lay.is_empty() and not force:
		lay = EditIO.tweaks().get(tw_id, {}).get("_layer", {})
	var first := -1
	for n in parts:
		var i: int = (parts[n]["spr"] as Node).get_index()
		first = i if first < 0 else mini(first, i)
	# a full order from the Rig Editor list, front first
	var ord: Array = (editor_tw if no_layers else EditIO.tweaks()).get(tw_id, {}).get("_order", [])
	if not ord.is_empty():
		var slots := []
		var names := []
		for n in ord:
			if parts.has(n):
				names.append(n)
				slots.append((parts[n]["spr"] as Node).get_index())
		slots.sort()
		names.reverse()
		for j in names.size():
			move_child(parts[names[j]]["spr"], slots[j])
	for n in lay:
		if not parts.has(n):
			continue
		var s: Node = parts[n]["spr"]
		if lay[n] == "front":
			move_child(s, get_child_count() - 1)
		elif lay[n] == "back":
			move_child(s, maxi(first, 0))

## where the hurt pieces sit, moved in the Rig Editor ("_hurt_at": {part: [dx, dy]});
## used while the wounded atlas (<id>_w1.png, set_wound) is worn
var _hurt_at := {}


## a Gemini hurt atlas made in the Rig Editor ("Hurt look...")
static func has_hurt(id: String) -> bool:
	return ResourceLoader.exists("res://assets/art/rigs/%s_w1.png" % id)


## The hurt character: its own Rig Editor settings (poses for walk, attack,
## idle, jump..., part places, pivots, layers) kept under "<id>_hurt" in
## RigTweaks, so fixing the hurt look never moves the healthy one. Worn with
## the hurt atlas (<id>_w1.png) from the first wound on.
static func hurt_id(id: String) -> String:
	return id + "_hurt"

static func has_hurt_rig(id: String) -> bool:
	return (editor_tw if no_layers else EditIO.tweaks()).has(hurt_id(id))

## Rig Editor preview of the hurt look (the battle uses set_wound)
func set_hurt(on: bool) -> void:
	_hurt_at = (editor_tw if no_layers else EditIO.tweaks()).get(tw_id, {}).get("_hurt_at", {})
	set_wound(1 if on else 0)

## the Rig Editor settings that pose this rig: its own, or the hurt character's
var tw_id := ""

## Switch to another set of Rig Editor settings on a built rig (healthy <-> hurt):
## pivots, flips, part places, hides, sizes, grips, turns and layers.
func retweak(tid: String) -> void:
	if tid == tw_id or not RigData.RIGS.has(rig_name):
		return
	tw_id = tid
	var src: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(tid, {})
	_hurt_at = src.get("_hurt_at", {})
	for p in RigData.RIGS[rig_name]["parts"]:
		var n := String(p["n"])
		if not parts.has(n):
			continue
		var s: Sprite2D = parts[n]["spr"]
		var r: Array = p["rect"]
		var pv := Vector2(p["pivot"][0], p["pivot"][1])
		var pvd: Array = src.get("_pivot", {}).get(n, [])
		var pmove := Vector2(pvd[0], pvd[1]) if pvd.size() == 2 else Vector2.ZERO
		pv += pmove
		s.flip_h = bool(src.get("_flip", {}).get(n, false))
		s.offset = -pv
		if s.flip_h:
			s.offset.x = -(float(r[2]) - pv.x)
		if DYN.has(n) and s.material != null:
			s.offset = -pv - Vector2(FLOW_PAD, FLOW_PAD)
		var at := Vector2(p["at"][0], p["at"][1]) + pmove
		var tw: Array = src.get(n, [])
		if tw.size() == 2:
			at += Vector2(tw[0], tw[1])
		var info: Dictionary = parts[n]
		info["pivot"] = pv
		info["at"] = at
		for pair in [["_hide", "hide"], ["_scale", "zoom"], ["_grip", "grip"], ["_rot", "rot"]]:
			info.erase(pair[1])
		if src.get("_hide", {}).get(n, false):
			info["hide"] = true
		if src.get("_scale", {}).has(n):
			info["zoom"] = float(src["_scale"][n])
		if src.get("_grip", {}).has(n):
			info["grip"] = float(src["_grip"][n])
		if src.get("_rot", {}).has(n):
			info["rot"] = deg_to_rad(float(src["_rot"][n]))
		if n == "cape" and parts.has("cape_top"):
			parts["cape_top"]["pivot"] = pv
			parts["cape_top"]["at"] = at
			(parts["cape_top"]["spr"] as Sprite2D).offset = s.offset
			(parts["cape_top"]["spr"] as Sprite2D).flip_h = s.flip_h
	_sp.clear()
	apply_layers()


func build(id: String, tex: Texture2D = null) -> void:
	for c in get_children():
		c.queue_free()
	parts.clear()
	order.clear()
	_wound_mats.clear()
	lost.clear()
	_caps = null
	_base_tex = null
	wound = 0
	rig_id = id
	_clipped = false
	_palm_full.clear()
	_cols.clear()
	_drum_fit = []
	if tex == null:
		tex = load("res://assets/art/rigs/%s.png" % id)
	tex = _mip(tex)
	rig_name = id
	tw_id = id
	_hurt_at = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_hurt_at", {})
	var d: Dictionary = RigData.RIGS[id]
	kind = String(d.get("kind", "sword"))
	sig = String(d.get("sig", ""))
	size = float(d.get("size", 1.0))
	view = String(d.get("view", "side"))
	_sy.clear()
	for p in d["parts"]:
		var s := Sprite2D.new()
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if mipmaps else CanvasItem.TEXTURE_FILTER_LINEAR
		s.centered = false
		s.region_enabled = true
		var r: Array = p["rect"]
		s.region_rect = Rect2(r[0], r[1], r[2], r[3])
		var pv := Vector2(p["pivot"][0], p["pivot"][1])
		# Rig Editor "Pivot": the joint moved inside the piece; "at" moves with it so
		# the piece stays put and only turns around the new point
		var pvd: Array = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_pivot", {}).get(String(p["n"]), [])
		var pmove := Vector2(pvd[0], pvd[1]) if pvd.size() == 2 else Vector2.ZERO
		pv += pmove
		s.offset = -pv
		var n := String(p["n"])
		# Rig Editor "Flip": the piece mirrored around its joint
		var flips: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_flip", {})
		if flips.get(n, false):
			s.flip_h = true
			s.offset.x = -(float(r[2]) - pv.x)
		if view == "side" and (n.ends_with("_b") or n == "shield"):
			s.modulate = BACK if n != "shield" else Color(0.9, 0.9, 0.94)
		if DYN.has(n):
			_flow_setup(s, Rect2(r[0], r[1], r[2], r[3]), pv, DYN[n], tex)
		add_child(s)
		var at := Vector2(p["at"][0], p["at"][1]) + pmove
		# hand-placed nudges from the Rig Editor (tools/rig_editor.tscn)
		var tw: Array = EditIO.tweaks().get(id, {}).get(n, [])
		if tw.size() == 2:
			at += Vector2(tw[0], tw[1])
		parts[n] = {"spr": s, "pivot": pv, "parent": String(p["parent"]), "at": at, "size": Vector2(r[2], r[3])}
		var hides: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_hide", {})
		if hides.get(n, false):
			parts[n]["hide"] = true
		var zooms: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_scale", {})
		if zooms.has(n):
			parts[n]["zoom"] = float(zooms[n])
		var grips: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_grip", {})
		if grips.has(n):
			parts[n]["grip"] = float(grips[n])
		var rots: Dictionary = (editor_tw if no_layers else EditIO.tweaks()).get(id, {}).get("_rot", {})
		if rots.has(n):
			parts[n]["rot"] = deg_to_rad(float(rots[n]))
	_split_cape(id)
	apply_layers()
	var left: Array = parts.keys()
	while not left.is_empty():
		for n in left.duplicate():
			var par: String = parts[n]["parent"]
			if par == "" or order.has(par):
				order.append(n)
				left.erase(n)
	ang.clear()
	for n in order:
		ang[n] = 0.0
	_sp.clear()
	# rest pose: height from the body alone (a spear hanging down does not count)
	var w := _solve(Vector2.ZERO)
	var top := INF
	var bot := -INF
	for n in BODY:
		if not parts.has(n):
			continue
		var info: Dictionary = parts[n]
		var pos: Vector2 = w[n][0]
		top = minf(top, pos.y - info["pivot"].y)
		bot = maxf(bot, pos.y - info["pivot"].y + info["size"].y)
	ground = bot
	height = (bot - top) / size
	_str.clear()
	_layer = null
	_smoke = null
	_hands.clear()
	if view != "side":
		pass # walk views: plain pictures, no bowstring / spear layers
	elif kind == "bow" and parts.has("weapon"):
		_prep_bow(tex)
	elif kind == "spear" and parts.has("weapon"):
		_layer = Node2D.new()
		add_child(_layer)
		_layer.draw.connect(_draw_spear)
		# smoke under the feet sits behind the body
		_smoke = Node2D.new()
		add_child(_smoke)
		move_child(_smoke, 0)
		_smoke.draw.connect(_draw_smoke)
		_cut_hands(id, tex)
	_add_smear()
	_back_node = Node2D.new()
	add_child(_back_node)
	move_child(_back_node, 0)
	_back_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_back_node.draw.connect(_draw_back)
	# additive light layers (emote lighting): one behind everything, one on top
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_back = Node2D.new()
	_glow_back.material = add_mat
	add_child(_glow_back)
	move_child(_glow_back, 0)
	_glow_back.draw.connect(_draw_glow_back)
	_glow_front = Node2D.new()
	_glow_front.material = add_mat
	_clang_node = Node2D.new()
	_clang_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_clang_node)
	_clang_node.draw.connect(_draw_clang)
	add_child(_glow_front)
	_glow_front.draw.connect(_draw_glow_front)

## The motion smear follows the held weapon (not bows or potions).
func _add_smear() -> void:
	if not parts.has("weapon") or kind == "bow" or kind == "potion":
		return
	var sm := Smear.new()
	add_child(sm)
	sm.setup(parts["weapon"]["spr"], kind)

## Put another blade in the hand (an Armory sword icon drawn hilt up, blade
## down). It is sized to the drawn weapon and held at the middle of its handle.
func set_weapon(tex: Texture2D, as_key := "") -> void:
	if tex == null or not parts.has("weapon"):
		return
	var img := tex.get_image()
	if img == null:
		return
	img = img.duplicate()
	img.decompress()
	var key := tex.resource_path.get_file().get_basename() if as_key == "" else as_key
	if as_key == "":
		weapon_key = key
		_wbase = tex
		_wstate = ""
	var known: Array = BLADE_GRIP.get(key, [])
	var down := (not known.is_empty() and bool(known[0])) or (known.is_empty() and not _hilt_up(img))
	if down:
		img.flip_y()
		tex = ImageTexture.create_from_image(img)
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var grip := sword_grip(img)
	if not known.is_empty():
		var gy: int = int(known[1])
		if down:
			gy = img.get_height() - 1 - gy
		grip = Vector2(_row_mid(img, gy), gy)
	var k: float = info["size"].y / float(img.get_height())
	spr.texture = _mip(tex)
	spr.region_enabled = false
	spr.offset = -grip
	spr.scale = Vector2(k, k)
	info["pivot"] = grip * k
	info["size"] = Vector2(img.get_width(), img.get_height()) * k

# ---------- weapon state pictures ----------
## Some swords have drawn pictures for each state (Yahya's Gemini art):
## assets/art/swords/states/<sword>_<state>.png, same canvas as the sword.
const STATE_DIR := "res://assets/art/swords/states/"
var weapon_key := ""
var _wbase: Texture2D = null
var _wstate := ""

static func state_art(key: String, st: String) -> String:
	if key == "" or st == "":
		return ""
	var path := STATE_DIR + key + "_" + st + ".png"
	return path if ResourceLoader.exists(path) else ""

## Show the drawn picture for this state, or the plain sword ("" or no picture).
## Returns true when a drawn picture is showing.
func set_weapon_state(st: String) -> bool:
	var path := state_art(weapon_key, st)
	var want := st if path != "" else ""
	if want != _wstate and _wbase != null:
		if want == "":
			set_weapon(_wbase, weapon_key)
		else:
			set_weapon(load(path), weapon_key)
		_wstate = want
	return want != ""

# ---------- weapon wear look ----------
## A worn weapon looks dull, grey and rusty; a broken one also shows cracks.
## After a repair the blade catches a bright gleam that sweeps across it once.
const WEAR_SHADER := """
shader_type canvas_item;
uniform float wear = 0.0;     // 0 like new .. 1 badly worn
uniform float broken = 0.0;   // 1 = cracked
uniform float gleam = -1.0;   // sweep position, <0 off
uniform vec4 reg = vec4(0.0, 0.0, 1.0, 1.0);  // the weapon's region in the texture (UV)
uniform float grip = 0.5;     // grip position along the length (local v)
uniform float tip = 1.0;      // 1 = the tip is at v = 1, 0 = at v = 0

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
// distance to the nearest Voronoi edge: thin crack lines
float edge(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float d1 = 8.0; float d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + h22(i + g) - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return d2 - d1;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec2 lv = (UV - reg.xy) / reg.zw;
	if (broken > 0.5) {
		// snapped: the far half of the blade is gone, with a jagged break
		float along = tip > 0.5 ? lv.y : 1.0 - lv.y;
		float g = tip > 0.5 ? grip : 1.0 - grip;
		float jag = (h21(vec2(floor(lv.x * 9.0), 3.0)) - 0.5) * 0.06;
		if (along > g + (1.0 - g) * 0.62 + jag) {
			c.a = 0.0;
		}
	}
	if (c.a > 0.01) {
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		// dull: lose colour and shine
		c.rgb = mix(c.rgb, vec3(l), wear * 0.85);
		c.rgb *= 1.0 - 0.38 * wear;
		// rust patches
		float n = vnoise(px * 0.09) * 0.7 + vnoise(px * 0.23) * 0.3;
		float rust = smoothstep(0.6 - wear * 0.4, 0.78 - wear * 0.3, n) * min(1.0, wear * 1.3);
		c.rgb = mix(c.rgb, vec3(0.55, 0.28, 0.12) * (0.55 + l), clamp(rust * 1.2 + wear * 0.2, 0.0, 1.0));
		// cracks
		if (broken > 0.5) {
			float e = edge(px * 0.07);
			c.rgb *= mix(0.25, 1.0, smoothstep(0.02, 0.07, e));
		}
		// repair gleam: a bright diagonal band sweeping across
		if (gleam >= 0.0) {
			float d = lv.x * 0.5 + lv.y - gleam;
			c.rgb += vec3(1.0, 0.95, 0.8) * smoothstep(0.12, 0.0, abs(d)) * 1.1;
		}
	}
	COLOR = c;
}
"""
static var _wear_sh: Shader = null
var _gleam_tw: Tween = null

## dur_frac 1 = like new, 0 = broken. Wear shows from 60% down.
func set_wear(dur_frac: float, is_broken: bool) -> void:
	if not parts.has("weapon"):
		return
	var spr: Sprite2D = parts["weapon"]["spr"]
	var w := clampf((0.65 - dur_frac) / 0.5, 0.0, 1.0)
	if w <= 0.0 and not is_broken:
		if spr.material != null and spr.material.has_meta("wear"):
			spr.material = null
		return
	var m := spr.material as ShaderMaterial
	if m == null or not m.has_meta("wear"):
		if _wear_sh == null:
			_wear_sh = Shader.new()
			_wear_sh.code = WEAR_SHADER
		m = ShaderMaterial.new()
		m.shader = _wear_sh
		m.set_meta("wear", true)
		spr.material = m
	m.set_shader_parameter("wear", maxf(w, 1.0 if is_broken else 0.0))
	m.set_shader_parameter("broken", 1.0 if is_broken else 0.0)
	_wear_axis(m)

## Where the weapon sits in its texture and which end is the tip (the end
## farther from the grip), so a broken blade can be snapped in the right place.
func _wear_axis(m: ShaderMaterial) -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var reg := Vector4(0, 0, 1, 1)
	if spr.region_enabled and spr.texture != null:
		var ts := Vector2(spr.texture.get_width(), spr.texture.get_height())
		var r := spr.region_rect
		reg = Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y)
	var sz: Vector2 = info["size"]
	var g := clampf(float(info["pivot"].y) / maxf(1.0, sz.y), 0.0, 1.0)
	m.set_shader_parameter("reg", reg)
	m.set_shader_parameter("grip", g)
	m.set_shader_parameter("tip", 1.0 if g < 0.5 else 0.0)

## A one-off gleam along the weapon (after a repair).
func gleam_weapon(delay := 0.4) -> void:
	if not parts.has("weapon"):
		return
	var spr: Sprite2D = parts["weapon"]["spr"]
	if _wear_sh == null:
		_wear_sh = Shader.new()
		_wear_sh.code = WEAR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _wear_sh
	m.set_meta("wear", true)
	spr.material = m
	if _gleam_tw != null:
		_gleam_tw.kill()
	_gleam_tw = create_tween()
	_gleam_tw.tween_interval(delay)
	_gleam_tw.tween_method(func(v: float): m.set_shader_parameter("gleam", v), -0.2, 2.2, 0.9)
	_gleam_tw.tween_interval(0.25)
	_gleam_tw.tween_method(func(v: float): m.set_shader_parameter("gleam", v), -0.2, 2.2, 0.9)
	_gleam_tw.tween_callback(func():
		if is_instance_valid(spr):
			spr.material = null)

## Armory sword icons, measured by hand: [hilt drawn at the bottom, row of
## the middle of the handle in the icon as drawn].
const BLADE_GRIP := {
	"sword_01": [true, 157], "sword_02": [true, 150], "sword_03": [true, 143],
	"sword_04": [true, 157], "sword_05": [true, 158], "sword_06": [true, 155],
	"sword_07": [true, 156], "sword_08": [true, 157], "sword_09": [true, 160],
	"sword_10": [true, 156], "sword_11": [true, 165], "sword_12": [true, 160],
	"sword_13": [false, 62], "sword_14": [true, 168],
	"sword_15": [false, 25], "sword_16": [false, 20], "sword_17": [true, 153],
}

## Centre of the opaque pixels on a row, or the nearest row that has any
## (wrapped handles are drawn dashed).
static func _row_mid(img: Image, y0: int) -> float:
	for d in 8:
		for y in [y0 - d, y0 + d]:
			if y < 0 or y >= img.get_height():
				continue
			var sx := 0.0
			var n := 0
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.4:
					sx += x
					n += 1
			if n > 0:
				return sx / n + 0.5
	return img.get_width() * 0.5

static func _row_widths(img: Image) -> PackedInt32Array:
	var widths := PackedInt32Array()
	widths.resize(img.get_height())
	for y in img.get_height():
		var c := 0
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.4:
				c += 1
		widths[y] = c
	return widths

## Icons are drawn point up or point down. The blade is the wide side of the
## cross-guard, the handle the thin one.
static func _hilt_up(img: Image) -> bool:
	var wd := _row_widths(img)
	var h := wd.size()
	var g := 0
	for y in h:
		if wd[y] > wd[g]:
			g = y
	var above := 0.0
	var below := 0.0
	var na := 0
	var nb := 0
	for y in h:
		if wd[y] == 0 or absi(y - g) < 6:
			continue
		if y < g:
			above += wd[y]
			na += 1
		else:
			below += wd[y]
			nb += 1
	# the blade is clearly the longer side; if not, the wider one
	if nb > na * 1.4:
		return true
	if na > nb * 1.4:
		return false
	return below / maxf(1.0, nb) >= above / maxf(1.0, na)

## Middle of a sword's handle: the narrow run between the pommel and the
## cross-guard (the widest row in the top part of the picture).
static func sword_grip(img: Image) -> Vector2:
	var w := img.get_width()
	var h := img.get_height()
	var widths := PackedInt32Array()
	widths.resize(h)
	var t0 := -1
	for y in h:
		var c := 0
		for x in w:
			if img.get_pixel(x, y).a > 0.4:
				c += 1
		widths[y] = c
		if c > 0 and t0 < 0:
			t0 = y
	if t0 < 0:
		return Vector2(w * 0.5, h * 0.15)
	var lim := t0 + int((h - t0) * 0.6)
	var guard := t0
	for y in range(t0, lim):
		if widths[y] > widths[guard]:
			guard = y
	# the guard is a band: take its top edge
	while guard > t0 and widths[guard - 1] >= widths[guard] * 0.7:
		guard -= 1
	var minw := 9999
	for y in range(t0, guard):
		if widths[y] > 0:
			minw = mini(minw, widths[y])
	var lo := guard - 1
	while lo > t0 and widths[lo] > minw * 1.8 + 1:
		lo -= 1
	var hi := lo
	while lo > t0 and widths[lo - 1] <= minw * 1.8 + 1:
		lo -= 1
	var gy := (lo + hi) * 0.5 if hi > t0 else (t0 + guard) * 0.5
	# a long two-hand hilt: hold it just under the guard
	gy = maxf(gy, hi - h * 0.08)
	var sx := 0.0
	var n := 0
	for x in w:
		if img.get_pixel(x, int(gy)).a > 0.4:
			sx += x
			n += 1
	return Vector2(sx / maxf(1.0, n) + 0.5, gy)

func _solve(root_pos: Vector2) -> Dictionary:
	var w := {}
	for n in order:
		var info: Dictionary = parts[n]
		var par: String = info["parent"]
		if n == "cape_top" and w.has("cape"):
			# rides with the cape (plus any Rig Editor nudge)
			var tw0: Array = w["torso"]
			w[n] = [w["cape"][0] + (Vector2(info["at"]) - Vector2(parts["cape"]["at"])).rotated(tw0[1]), w["cape"][1]]
			continue
		if par == "":
			w[n] = [root_pos, ang[n]]
		else:
			var pw: Array = w[par]
			var pinfo: Dictionary = parts[par]
			var at0: Vector2 = info["at"]
			var atw := _anim_tw(n)
			if atw.size() >= 2:
				at0 += Vector2(atw[0], atw[1])
			if wound > 0 and _hurt_at.has(n):
				at0 += Vector2(_hurt_at[n][0], _hurt_at[n][1])
			var rel: Vector2 = ((at0 - pinfo["pivot"]) * Vector2(1.0, float(_sy.get(par, 1.0)))).rotated(pw[1])
			var aa: float = ang[n]
			if _wt.has(n):
				aa = float(_wt[n]) - pw[1]
			elif n == "weapon" and kind == "sword" and view == "side":
				aa += GRIP_REL
			if kind == "sword" and view == "side":
				if n == "farm_f" and _wt.has("weapon"):
					# the wrist bends only so far: turn the forearm so the blade
					# leaves the fist across it, never along the arm
					var fw: float = pw[1] + aa
					var want: float = float(_wt["weapon"]) - GRIP_REL
					fw = want + clampf(wrapf(fw - want, -PI, PI), -_wrist, _wrist)
					aa = fw - pw[1]
				elif n == "weapon":
					aa = GRIP_REL + clampf(wrapf(aa - GRIP_REL, -PI, PI), -_wrist, _wrist)
			if n == "farm_f" or n == "farm_b":
				# an elbow only folds forward, never backward
				aa = clampf(wrapf(aa, -PI, PI), -2.7, ELBOW_BACK)
			# Rig Editor turn: the piece tilted on its joint (weapon tip up / down)
			aa += float(info.get("rot", 0.0))
			if atw.size() >= 3:
				aa += deg_to_rad(float(atw[2]))
			w[n] = [pw[0] + rel, pw[1] + aa]
	return w

func _sole(w: Dictionary, n: String) -> float:
	if not w.has(n):
		return 0.0
	var info: Dictionary = parts[n]
	var sz: Vector2 = info["size"]
	var lo := -INF
	for c in [Vector2(0, sz.y), Vector2(sz.x, sz.y), Vector2(sz.x * 0.5, sz.y)]:
		var p: Vector2 = w[n][0] + (c - info["pivot"]).rotated(w[n][1])
		lo = maxf(lo, p.y)
	return lo

func _a(n: String, v: float) -> void:
	if ang.has(n):
		ang[n] = v

## The held item (or shield) at this world angle, whatever the arm does.
func _w(n: String, world: float) -> void:
	if ang.has(n):
		_wt[n] = world

## Arms and the held item for this kind of weapon. s = walk swing (-1..1),
## br = breathing.
func _arms_idle(s: float, br: float) -> void:
	match kind:
		"spear":
			_a("uarm_f", -0.15 + 0.08 * s + 0.03 * br)
			_a("farm_f", -1.25)
			_w("weapon", -1.42 + 0.03 * s)
			_a("uarm_b", -0.75 - 0.08 * s)
			_a("farm_b", -0.9)
		"hammer":
			_a("uarm_f", -0.25 + 0.15 * s + 0.03 * br)
			_a("farm_f", -1.15)
			_w("weapon", -2.75 + 0.06 * s)
			_a("uarm_b", 0.15 - 0.35 * s)
			_a("farm_b", -0.35 - 0.2 * maxf(0.0, s))
		"bow":
			_a("uarm_f", -0.25 + 0.3 * s + 0.03 * br)
			_a("farm_f", -0.55)
			_w("weapon", 0.2)
			_a("uarm_b", 0.1 - 0.4 * s)
			_a("farm_b", -0.4 - 0.25 * maxf(0.0, s))
		"potion":
			_a("uarm_f", -0.55 + 0.05 * br)
			_a("farm_f", -1.35 + 0.06 * sin(br * 2.0))
			_w("weapon", 0.0)
			_a("uarm_b", 0.12 - 0.3 * s)
			_a("farm_b", -0.3)
		_:
			_a("uarm_f", -0.3 + 0.2 * s + 0.04 * br)
			_a("farm_f", -1.0 - 0.15 * maxf(0.0, -s))
			_w("weapon", -2.1)
			_a("uarm_b", 0.18 - 0.45 * s - 0.03 * br)
			_a("farm_b", -0.4 - 0.3 * maxf(0.0, s))
	if parts.has("shield"):
		_a("uarm_b", -0.55 - 0.1 * s)
		_a("farm_b", -1.1)
		_w("shield", 0.0)
	match sig:
		"twin":
			# a sickle in each fist, blades hanging forward and down
			_w("weapon", -2.0 + 0.06 * s)
			_a("uarm_b", 0.1 - 0.3 * s)
			_a("farm_b", -0.9)
			_w("shield", -2.2 - 0.06 * s)
		"orb":
			# the eye-staff stands upright beside her
			_a("uarm_f", -0.35 + 0.1 * s + 0.03 * br)
			_a("farm_f", -1.25)
			_w("weapon", -3.05 + 0.04 * s)
			_a("uarm_b", 0.12 - 0.35 * s)
			_a("farm_b", -0.35 - 0.2 * maxf(0.0, s))
		"comet":
			# the glaive in one hand, tip raised a little, the butt dipping
			# below the fist (Yahya, Dec 13); the free arm hangs and swings
			_a("farm_f", -1.05)
			_w("weapon", -1.85 + 0.03 * s)
			_a("uarm_b", 0.12 - 0.35 * s - 0.03 * br)
			_a("farm_b", -0.4 - 0.25 * maxf(0.0, s))

## anim: idle | walk | attack | hit | cheer | die (same names as Puppet).
## the animation being posed, for Rig Editor tweaks made for one animation
## (a victory's inner "cheer" keeps its own win_* name)
var cur_anim := ""

## where in its loop the animation is, 0..1 (frame = phase * frames_of(anim))
var cur_phase := 0.0
## Rig Editor keys used to sit on 12 frames for every animation; keys saved
## without a "_key_n" count are on that old grid
const OLD_KEY_FRAMES := 12
## the game draws 60 pictures a second: the Rig Editor shows one frame each
const GAME_FPS := 60.0
## seconds each one-shot move lasts in battle (scripts/battle.gd), so the
## Rig Editor counts its frames and previews it at game speed. Looping
## animations (walk, idle, cheer, victories) take one loop of _LOOP_RATE.
const MOVE_SECS := {"attack": 0.34, "attack_spear": 1.0, "hit": 0.42, "parry": 0.86,
	"charge": 1.6, "rush": 1.3, "leap": 1.5, "twirl": 1.5, "twirl_win": 2.4,
	"thrust": 0.42, "cast": 0.4, "spin": 0.7, "whirl": 0.38, "flame": 0.38,
	"rise": 0.38, "slam": 0.38, "jump": 1.15, "slide": 0.55,
	"throw": 0.6, "pickup": 0.7, "bash": 0.42, "pull": 0.5,
	"drink": 0.8, "drink_shield": 1.3}

## How long animation a lasts in the game (one loop for looping ones).
## spear: a spear rig's plain attack is the slow whirl and lunge (SPEAR_T).
static func anim_secs(a: String, spear := false) -> float:
	var r := _rate(a)
	if r > 0.0:
		return TAU / r
	if a == "attack" and spear:
		return float(MOVE_SECS["attack_spear"])
	return float(MOVE_SECS.get(a, 0.4))

## How many game frames animation a has: its time in battle x 60.
static func frames_of(a: String, spear := false) -> int:
	return maxi(4, roundi(anim_secs(a, spear) * GAME_FPS))

## frames this rig's own animation a has
func key_frames(a: String) -> int:
	return maxi(4, roundi(secs_of(a) * GAME_FPS))

## How long animation a lasts for this rig: the potion drink takes longer
## when a shield has to be planted first and picked up after.
func secs_of(a: String) -> float:
	if a == "drink":
		return drink_secs()
	return anim_secs(a, kind == "spear")

func drink_secs() -> float:
	return float(MOVE_SECS["drink_shield" if parts.has("shield") else "drink"])

## Where in the drink (0..1 of drink_secs) the potion goes down and heals.
func drink_heal_k() -> float:
	return DRINK_A + (1.0 - DRINK_A - DRINK_B) * DRINK_SIP if parts.has("shield") else DRINK_SIP
const _LOOP_RATE := {"walk": 10.5, "idle": 2.4, "cheer": 2.4}

static func _rate(a: String) -> float:
	if a.begins_with("win_"):
		return 2.4
	return float(_LOOP_RATE.get(a, 0.0))

static func phase_of(a: String, k: float, time: float) -> float:
	var r := _rate(a)
	return fposmod(time * r / TAU, 1.0) if r > 0.0 else clampf(k, 0.0, 1.0)

## [k, time] that put animation a at the given phase
static func time_for(a: String, phase: float) -> Array:
	var r := _rate(a)
	return [phase, phase * TAU / r] if r > 0.0 else [phase, phase]

func _anim_tw(n: String) -> Array:
	if cur_anim == "":
		return []
	var src: Dictionary = editor_tw if no_layers else EditIO.tweaks()
	var keys: Dictionary = src.get(tw_id, {}).get("_key", {}).get(cur_anim, {}).get(n, {})
	if keys.is_empty():
		return src.get(tw_id, {}).get("_anim", {}).get(cur_anim, {}).get(n, [])
	# keyed frames, eased straight between them around the loop. The keys sit
	# on the frame grid they were saved on ("_key_n"; old saves: 12 frames).
	var nk := float(src.get(tw_id, {}).get("_key_n", {}).get(cur_anim, OLD_KEY_FRAMES))
	var fs := []
	for f in keys:
		fs.append(float(f))
	fs.sort()
	var at := {}
	for f in keys:
		at[float(f)] = f
	if fs.size() == 1:
		return keys[at[fs[0]]]
	var x := cur_phase * nk
	var a: float = fs[fs.size() - 1]
	var b: float = fs[0]
	for f in fs:
		if f <= x + 0.0001:
			a = f
	for i in range(fs.size() - 1, -1, -1):
		if fs[i] > x + 0.0001:
			b = fs[i]
	var span := fposmod(b - a, nk)
	var u := 0.0 if span < 0.001 else fposmod(x - a, nk) / span
	var va: Array = keys[at[a]]
	var vb: Array = keys[at[b]]
	return [lerpf(va[0], vb[0], u), lerpf(va[1], vb[1], u), lerpf(va[2], vb[2], u)]

func pose(a: String, k: float, time: float) -> void:
	if not (a == "cheer" and cur_anim.begins_with("win_")):
		cur_anim = a
		cur_phase = phase_of(a, k, time)
	if view != "side":
		_pose_fb(a, time)
		return
	_hold = false
	_nocked = false
	_sk = -1.0
	_wk = -1.0
	_ck = -1.0
	_rk = -1.0
	_lk = -1.0
	_tk = -1.0
	_snap = 0.0
	_roll_hands(0.0, 0.0)
	_palms(false)
	_unclip()
	_flex(0.0)
	for n in ang:
		ang[n] = 0.0
	_wt.clear()
	_wrist = WRIST
	_flat = false
	_quiet = false
	_drop.clear()
	_clang = 0.0
	_dust = 0.0
	_push = Vector2.ZERO
	_sky = -1.0
	_quake = -1.0
	_coin_on = false
	_emo_id = ""
	_stuck = false
	_drink_on = false
	var lean := 0.0
	var lift := 0.0
	var dx := 0.0
	match a:
		"idle":
			var br := sin(time * 2.4)
			_a("torso", -0.03 + 0.015 * br)
			_a("head", 0.02 - 0.02 * br)
			_a("thigh_f", -0.12)
			_a("shin_f", 0.12)
			_a("thigh_b", 0.14)
			_a("shin_b", 0.05)
			_arms_idle(0.0, br)
			_a("cape", 0.06 + 0.03 * sin(time * 1.7))
		"walk":
			# walk cycle keyed like a classic 8-pose cycle: contact, down,
			# passing, up for each leg; arms swing against the legs and the
			# head follows a beat late
			var u := fposmod(time * 10.5 / TAU, 1.0)
			var lf := _leg(u)
			var lb := _leg(fposmod(u + 0.5, 1.0))
			_a("thigh_f", lf.x)
			_a("shin_f", lf.y)
			_a("thigh_b", lb.x)
			_a("shin_b", lb.y)
			var sw := sin(u * TAU)
			_arms_idle(sw, 0.0)
			var bob := cos(u * TAU * 2.0)
			_a("torso", -0.06 + 0.015 * bob)
			_a("head", 0.03 + 0.025 * cos(u * TAU * 2.0 - 0.9))
			_a("cape", 0.2 + 0.08 * sin(u * TAU * 2.0 - 0.6))
			_a("quiver", 0.05 * sw)
			_a("pack", 0.04 * sw)
		"attack":
			_attack(k)
			lean = _lean
			dx = _dx
			lift = _lift
		"stagger":
			# a heavy blow (Yahya's hit-reaction sheet): flinch, skid back on
			# one leg, stagger, back to guard by k 0.5; a crushing one carries
			# on to a knee drop and a push back up
			var r4 := _stagger(clampf(k, 0.0, 1.0))
			dx = r4.x
			lift = r4.y
		"shoved":
			# Yahya: a skill drives him back, knees bent and chest down, the
			# feet skidding through the floor, then he stands back up
			var r5 := _shoved(clampf(k, 0.0, 1.0))
			dx = r5.x
			lift = r5.y
		"hit":
			# one strong impact frame, then a slow recover; the head and the
			# arms lag a beat behind the body, the knees give a little
			var h := Rig.impact(k)
			var lag := Rig.impact(maxf(0.0, k - 0.1)) if k >= IMPACT_K else 0.4
			_arms_idle(0.0, 0.0)
			lean = 0.24 * h
			dx = -6.0 * h
			_a("head", 0.3 * lag)
			_a("uarm_f", ang["uarm_f"] + 0.7 * lag if ang.has("uarm_f") else 0.0)
			_a("uarm_b", ang.get("uarm_b", 0.0) - 0.4 * lag)
			_a("thigh_f", -0.12 - 0.22 * h)
			_a("thigh_b", 0.14 + 0.12 * h)
			_a("shin_b", 0.05 + 0.35 * h)
		"cheer":
			var j := absf(sin(time * 6.0))
			lift = j * 14.0
			_a("uarm_f", -2.9 + 0.15 * sin(time * 12.0))
			_a("farm_f", -0.2)
			_w("weapon", -3.0 if kind != "bow" else -0.1)
			_a("uarm_b", -0.6)
			_a("farm_b", -1.2)
			if parts.has("shield"):
				_w("shield", 0.0)
			_a("thigh_f", -0.25 * j)
			_a("shin_f", 0.4 * j)
			_a("thigh_b", 0.2 * j)
			_a("shin_b", 0.5 * j)
			_a("head", -0.1)
			_a("cape", 0.15 + 0.2 * j)
		"die":
			_fall_roll(a, k)
			var r := _die(clampf(k, 0.0, 1.0))
			dx = r.x
			lift = r.y
		"knock":
			_fall_roll(a, k)
			var r2 := _knock(clampf(k, 0.0, 1.0))
			dx = 0.0 if knock_still else r2.x
			lift = r2.y
		"parry":
			dx = _parry(clampf(k, 0.0, 1.0))
		"slide":
			var r3 := _slide(clampf(k, 0.0, 1.0), time)
			dx = r3.x
			lift = r3.y
		"jump":
			var rj := _jump(clampf(k, 0.0, 1.0), time)
			lean = rj.x
			lift = rj.y
		_:
			_arms_idle(0.0, 0.0)
	if kind == "bow" and a in ["attack", "idle", "walk"]:
		var lg := _archer_legs(a)
		dx += lg.x
		lift += lg.y
	_a("torso", ang.get("torso", 0.0) + lean)
	_place(dx, lift)

## Legs of an archer holding the draw: a shorter walk cycle while he walks
## (aim_walk), then the recoil step back after the loose (aim_step).
## Returns the body (dx, lift) it adds.
func _archer_legs(a: String) -> Vector2:
	var dx := 0.0
	var lift := 0.0
	if a == "attack" and aim_walk >= 0.0:
		var u := fposmod(aim_walk, 1.0)
		var lf := _leg(u)
		var lb := _leg(fposmod(u + 0.5, 1.0))
		_a("thigh_f", lf.x * 0.8)
		_a("shin_f", lf.y * 0.8)
		_a("thigh_b", lb.x * 0.8)
		_a("shin_b", lb.y * 0.8)
		lift += 0.6 * cos(u * TAU * 2.0)
	if aim_step >= 0.0 and aim_step < 1.0:
		# back foot slides back, front knee gives, then he settles
		var s := sin(aim_step * PI)
		dx -= 5.0 * s
		lift -= 1.2 * s
		_a("thigh_f", ang.get("thigh_f", 0.0) - 0.22 * s)
		_a("shin_f", ang.get("shin_f", 0.0) + 0.3 * s)
		_a("thigh_b", ang.get("thigh_b", 0.0) + 0.32 * s)
		_a("shin_b", ang.get("shin_b", 0.0) + 0.22 * s)
		_a("torso", ang.get("torso", 0.0) + 0.05 * s)
	return Vector2(dx, lift)

var _lean := 0.0
var _dx := 0.0
var _lift := 0.0

# ---------------- the jump (swords and bows, Moves.JUMP) ----------------
## k 0..1 over the whole jump: crouch, spring up, tuck in the air, land in a
## crouch and stand. battle moves the fighter along the ground meanwhile.
## jump_atk is set by battle before each pose: -1 = no air attack, else the
## attack's own progress 0..1 (a sword cuts down from over the head, a bow
## draws and looses in mid-air).
const JUMP_UP := Vector2(0.14, 0.86)   # take-off and touch-down k
const JUMP_H := 70.0                    # rig px at the top of the arc
var jump_atk := -1.0
## battle lifts the whole fighter for the jump itself (it goes far higher
## than this rig's own canvas has room for), so the pose stays on the ground
var jump_out := false
## the knockdown stays on his spot (battle moves the fighter itself, e.g. an ultimate's throw)
var knock_still := false

## Aim (Yahya, Dec 17): the face turns on the neck to look at the foe. look =
## world angle to the foe's head (+ = down, as the rig faces right), look_w
## 0..1 how much of it is used (battle fades it in and out). Added on top of
## the pose and turning at most LOOK_MAX from it, so the head piece (which
## carries its own collar) always stays seated on the torso: no gap, no
## overlap.
var look := 0.0
var look_w := 0.0
const LOOK_MAX := 0.5
## Headshot (archer aim, Dec 17): the head snaps back by this angle (- = chin
## up), set by battle and easing back to 0.
var head_kick := 0.0
## Hold-to-aim (Dec 18): both bow arms turn by this angle (+ = down, as the
## rig faces right) so the drawn bow points where the archer aims.
var bow_tilt := 0.0
## Archer legs (Yahya, Dec 18): walking while the bow is held drawn, the legs
## step through the walk cycle at this phase (cycles, - = off; it runs backward
## when he backs away), and after each loose a small recoil step back (0..1, - = off).
var aim_walk := -1.0
var aim_step := -1.0

static func jump_lift(k: float) -> float:
	if k <= JUMP_UP.x or k >= JUMP_UP.y:
		return 0.0
	var u := (k - JUMP_UP.x) / (JUMP_UP.y - JUMP_UP.x)
	# a quick rise, a short hang at the top, a slightly faster fall
	if u < 0.5:
		return JUMP_H * (1.0 - pow(1.0 - u / 0.5, 2.0))
	return JUMP_H * (1.0 - pow((u - 0.5) / 0.5, 2.2))

## Returns (lean, lift).
func _jump(k: float, time: float) -> Vector2:
	var crouch := 0.0
	if k < JUMP_UP.x:
		crouch = sin(k / JUMP_UP.x * PI * 0.5)           # sink, then spring
	elif k > JUMP_UP.y:
		crouch = sin((1.0 - (k - JUMP_UP.y) / (1.0 - JUMP_UP.y)) * PI * 0.5)  # land, rise
	var air := 0.0
	if k > JUMP_UP.x and k < JUMP_UP.y:
		air = sin((k - JUMP_UP.x) / (JUMP_UP.y - JUMP_UP.x) * PI)
	var lean := 0.18 * crouch + 0.08 * air
	_arms_idle(0.0, 0.0)
	var atk := jump_atk
	if atk >= 0.0 and atk <= 1.0:
		if kind == "bow":
			_bow_shot(atk)
			lean = _lean * 0.6 + 0.05 * air
		else:
			# the jump smash's arms: blade over the head, then down and through
			var wind := clampf(atk / 0.35, 0.0, 1.0)
			var hit := clampf((atk - 0.35) / 0.25, 0.0, 1.0)
			var back := clampf((atk - 0.8) / 0.2, 0.0, 1.0)
			_a("uarm_f", lerpf(lerpf(-0.3, -3.1, wind), -0.5, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.2, wind), -0.05, hit))
			_w("weapon", lerpf(lerpf(-2.1, -4.2, wind), -0.7, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1, back))
			_a("uarm_b", -0.75 if parts.has("shield") else -0.9)
			lean += 0.4 * hit * (1.0 - back)
	elif kind != "bow" and air > 0.0:
		# the free jump: the blade lifts a little, ready to cut
		_a("uarm_f", lerpf(-0.3, -1.2, air))
		_a("farm_f", lerpf(-1.0, -0.7, air))
		_w("weapon", lerpf(-2.1, -2.9, air))
		_a("uarm_b", lerpf(0.0, -0.8, air))
	# legs: crouched on the ground, tucked up in the air
	_a("thigh_f", -0.12 - 1.0 * crouch - 0.9 * air - lean)
	_a("shin_f", 0.12 + 1.3 * crouch + 1.3 * air)
	_a("thigh_b", 0.14 + 0.45 * crouch - 0.1 * air - lean)
	_a("shin_b", 0.05 + 1.1 * crouch + 1.2 * air)
	_a("head", 0.06 * crouch - 0.05 * air)
	_a("cape", 0.15 + 0.5 * air + 0.04 * sin(time * 9.0))
	return Vector2(lean, 0.0 if jump_out else jump_lift(k))

## Take-hit timing (Yahya's death / take-hit sheet): the impact is ONE frame
## and the strongest, overshooting past the pose; then the body recovers
## slowly back to idle (ease-out). k 0..1 over the whole reaction.
const IMPACT_K := 0.07
static func impact(k: float) -> float:
	if k < 0.0 or k >= 1.0:
		return 0.0
	if k < IMPACT_K:
		return 1.25            # the single impact frame, overshot
	var q := (k - IMPACT_K) / (1.0 - IMPACT_K)
	return pow(1.0 - q, 2.4)    # slow settle back to idle

## Squash on impact, conserving mass: wider by as much as it gets shorter.
static func squash(k: float) -> Vector2:
	var h := impact(k)
	if h <= 0.0:
		return Vector2.ONE
	var sy := 1.0 - 0.09 * minf(h, 1.25) * (1.0 if k < IMPACT_K else 0.5)
	return Vector2(1.0 / sy, sy)

## The weapon's own strike: sword and hammer chop over the shoulder, the spear
## thrusts, the bow draws and looses.
func _attack(k: float) -> void:
	var wind := clampf(k / 0.35, 0.0, 1.0)
	var hit := clampf((k - 0.35) / 0.25, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	var st := hit * (1.0 - back)
	_lift = 0.0
	_arms_idle(0.0, 0.0)
	if sig == "twin":
		_twin_cut(k)
		return
	if sig == "orb":
		_orb_cast(k)
		return
	match kind:
		"spear":
			# the whole whirl: spin overhead, cock, deep lunge (Yahya's pick)
			var r := _whirl(k)
			_lean = r.x
			_dx = r.y
			return
		"bow":
			_bow_shot(k)
			return
		"sword" when swing == 3:
			# charged heavy: the blade drawn back along the chest, then a
			# long lunging thrust (Yahya's combo sheet, row 3)
			var rs := _stab(k)
			_lean = rs.x
			_dx = rs.y
			return
		"sword" when swing == 1:
			# second blow of the chain: a rising slash from low behind up
			# past the head, the body lifting with it
			_a("uarm_f", lerpf(lerpf(-0.3, 0.55, wind), -2.7, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.3, wind), -0.1, hit))
			_w("weapon", lerpf(lerpf(-2.1, -0.25, wind), -3.6, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1, back))
			_a("uarm_b", -0.55 if parts.has("shield") else lerpf(0.2, -0.6, st))
			_lean = lerpf(0.16 * wind, -0.12, hit) * (1.0 - back)
			_dx = lerpf(-2.0 * wind, 9.0, hit) * (1.0 - back)
		"sword" when swing == 2:
			# chain finisher: a leap with the blade over the head, then a
			# smash into the ground landing in a deep crouch
			var air := sin(clampf(k / 0.58, 0.0, 1.0) * PI)
			var land := clampf((k - 0.5) / 0.1, 0.0, 1.0) * (1.0 - back)
			_a("uarm_f", lerpf(lerpf(-0.3, -3.1, wind), -0.5, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.2, wind), -0.05, hit))
			_w("weapon", lerpf(lerpf(-2.1, -4.2, wind), -0.7, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1, back))
			_a("uarm_b", -0.75 if parts.has("shield") else -0.9)
			_lift = 40.0 * air
			_lean = lerpf(0.1 * wind, 0.45, hit) * (1.0 - back)
			_dx = lerpf(3.0 * wind, 12.0, hit) * (1.0 - back)
			_a("thigh_f", lerpf(-0.12 - 0.8 * air, -1.1, land) - _lean)
			_a("shin_f", lerpf(0.12 + 1.1 * air, 1.4, land))
			_a("thigh_b", lerpf(0.14 + 0.1 * air, 0.5, land) - _lean)
			_a("shin_b", lerpf(0.05 + 0.9 * air, 1.1, land))
			_a("cape", 0.3 + 0.4 * air)
			return
		"sword":
			# overhead chop: the arm rises over the front, the blade cocked
			# back over the head, then cuts down and forward; the blade stays
			# across the fist all the way
			_a("uarm_f", lerpf(lerpf(-0.3, -2.25, wind), -0.4, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.05, wind), -0.05, hit))
			_w("weapon", lerpf(lerpf(-2.1, -3.75, wind), -1.3, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1, back))
			_a("uarm_b", lerpf(0.2, -0.6, st) if not parts.has("shield") else -0.55)
			_lean = lerpf(0.08 * wind, -0.2, hit) * (1.0 - back)
			_dx = lerpf(-4.0 * wind, 10.0, hit) * (1.0 - back)
		_:
			var heavy := 1.0 if kind == "hammer" else 0.0
			_a("uarm_f", lerpf(lerpf(-0.3, -3.4, wind), -1.25 + 0.4 * heavy, hit))
			_a("farm_f", lerpf(lerpf(-1.0, -0.9, wind), -0.15, hit))
			_w("weapon", lerpf(lerpf(-2.1 - 0.65 * heavy, -3.75, wind), -1.1 + 0.5 * heavy, hit))
			if back > 0.0:
				_a("uarm_f", lerpf(ang["uarm_f"], -0.3, back))
				_a("farm_f", lerpf(ang["farm_f"], -1.0, back))
				_w("weapon", lerpf(float(_wt.get("weapon", -2.1)), -2.1 if heavy == 0.0 else -2.75, back))
			_a("uarm_b", lerpf(0.2, -0.6, st) if not parts.has("shield") else -0.55)
			_lean = lerpf(0.08 * wind, -0.2 - 0.08 * heavy, hit) * (1.0 - back)
			_dx = lerpf(-4.0 * wind, 10.0, hit) * (1.0 - back)
	_a("thigh_f", -0.12 - 0.45 * st)
	_a("shin_f", 0.12 + 0.62 * st)  # knee over a planted front foot, not a kick
	_a("thigh_b", 0.14 + 0.35 * st)
	_a("shin_b", 0.05 + 0.06 * st)  # back leg stays long and pushes
	_a("cape", 0.1 + 0.3 * st)

## Ashkar: the front sickle cuts down, then the back one crosses it (an X).
func _twin_cut(k: float) -> void:
	var w1 := clampf(k / 0.25, 0.0, 1.0)
	var h1 := clampf((k - 0.25) / 0.2, 0.0, 1.0)
	var w2 := clampf((k - 0.2) / 0.25, 0.0, 1.0)
	var h2 := clampf((k - 0.45) / 0.2, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	_a("uarm_f", lerpf(lerpf(lerpf(-0.3, -2.4, w1), -0.35, h1), -0.3, back))
	_a("farm_f", lerpf(lerpf(-1.0, -0.2, w1), -0.1, h1) * (1.0 - back) - 1.0 * back)
	_w("weapon", lerpf(lerpf(lerpf(-2.0, -3.9, w1), -1.0, h1), -2.0, back))
	_a("uarm_b", lerpf(lerpf(lerpf(0.1, -2.2, w2), -0.7, h2), 0.1, back))
	_a("farm_b", lerpf(lerpf(-0.9, -0.3, w2), -0.2, h2) * (1.0 - back) - 0.9 * back)
	_w("shield", lerpf(lerpf(lerpf(-2.2, -3.8, w2), -0.9, h2), -2.2, back))
	var st := maxf(h1, h2) * (1.0 - back)
	_lean = lerpf(0.06 * w1, -0.18, st)
	_dx = lerpf(-3.0 * w1, 12.0, st)
	_a("thigh_f", -0.12 - 0.45 * st)
	_a("shin_f", 0.12 + 0.62 * st)
	_a("thigh_b", 0.14 + 0.35 * st)
	_a("shin_b", 0.05 + 0.06 * st)
	_a("cape", 0.1 + 0.3 * st)

## Sable: the staff lifts, the eye turns to the foe and looses its orb at k 0.6.
func _orb_cast(k: float) -> void:
	var lift := clampf(k / 0.4, 0.0, 1.0)
	var push := clampf((k - 0.45) / 0.15, 0.0, 1.0)
	var back := clampf((k - 0.8) / 0.2, 0.0, 1.0)
	var st := push * (1.0 - back)
	_a("uarm_f", lerpf(lerpf(-0.35, -1.9, lift), -1.45, st) * (1.0 - back) - 0.35 * back)
	_a("farm_f", lerpf(lerpf(-1.25, -0.5, lift), -0.15, st) * (1.0 - back) - 1.25 * back)
	_w("weapon", lerpf(lerpf(-3.05, -3.4, lift), -2.25, st) * (1.0 - back) - 3.05 * back)
	_a("uarm_b", lerpf(0.1, -1.3, maxf(lift * 0.5, st)))
	_a("farm_b", lerpf(-0.4, -0.1, st))
	_lean = lerpf(0.1 * lift, -0.12, st)
	_dx = lerpf(-2.0 * lift, 4.0, st)
	_a("thigh_f", -0.1 - 0.25 * st)
	_a("shin_f", 0.1 + 0.3 * st)
	_a("thigh_b", 0.1 + 0.2 * st)
	_a("cape", 0.15 + 0.25 * lift)

## Special moves (battle skills): spin, rise, thrust, slam, cast. k = 0..1.
func move_pose(m: String, k: float, time: float) -> void:
	cur_anim = m
	cur_phase = phase_of(m, k, time)
	_hold = false
	_nocked = false
	_sk = -1.0
	_wk = -1.0
	_ck = -1.0
	_rk = -1.0
	_lk = -1.0
	_tk = -1.0
	_snap = 0.0
	_roll_hands(0.0, 0.0)
	_palms(false)
	_unclip()
	_flex(0.0)
	for n in ang:
		ang[n] = 0.0
	_wt.clear()
	_wrist = WRIST
	_flat = false
	_quiet = false
	_drop.clear()
	_clang = 0.0
	_dust = 0.0
	_push = Vector2.ZERO
	_sky = -1.0
	_quake = -1.0
	_coin_on = false
	_emo_id = ""
	_stuck = false
	_drink_on = false
	_arms_idle(0.0, 0.0)
	var s := sin(k * PI)
	var lean := 0.0
	var lift := 0.0
	var dx := 0.0
	match m:
		"charge" when kind == "spear":
			_ck = k
			var rc := _keyed(CHARGE, k, 3)
			lean = rc.x
			dx = rc.y
			# while it charges the body sinks and rises with the crackle
			var b := _charge_bob(k)
			_a("thigh_f", ang["thigh_f"] - 0.55 * b)
			_a("shin_f", ang["shin_f"] + 1.0 * b)
			_a("thigh_b", ang["thigh_b"] - 0.45 * b)
			_a("shin_b", ang["shin_b"] + 0.9 * b)
			lean += 0.1 * b
			_a("head", 0.08 * b)
		"leap" when kind == "spear":
			var rl := _leap(k)
			lean = rl.x
			dx = rl.y
			lift = _leap_lift(k)
		"rush" when kind == "spear":
			var rr := _rush(k)
			lean = rr.x
			dx = rr.y
		"whirl" when kind == "spear":
			var r := _whirl(k)
			lean = r.x
			dx = r.y
		"twirl" when kind == "spear":
			var rt := _twirl(k, TWIRL, 1)
			lean = rt.x
			dx = rt.y
		"throw":
			# the spear throw (Yahya, Dec 17): cocked back over the shoulder,
			# whipped over and let go at k 0.5 (battle.gd hides the spear then)
			var rw := _keyed(THROW, k, -1)
			lean = rw.x
			dx = rw.y
		"pickup":
			# down on one knee, the hand closes on the shaft, up again with it
			var rp := _keyed(PICKUP, k, -1)
			lean = rp.x
			dx = rp.y
		"pull":
			# the spear is stuck in the foe: grab it and wrench it out
			var ru := _keyed(PULL, k, -1)
			lean = ru.x
			dx = ru.y
		"bash":
			# no spear in hand: a shove with the shield (or the fist)
			var rb := _keyed(BASH, k, -1)
			lean = rb.x
			dx = rb.y
		"drink":
			# the potion (Yahya, Dec 18): raised and sipped with the free
			# (back) hand; a shield is planted in front first
			lean = _drink(clampf(k, 0.0, 1.0))
		"emote_shrug", "emote_flex", "emote_coins", "emote_dust", "emote_herald", "emote_minstrel", "emote_taunt", "emote_banner", "emote_drum", "emote_dragon":
			var re := _emote(m.substr(6), k, time)
			dx = re.x
			lift = re.y
		"win_knight", "win_infantry", "win_spears", "win_shooters", "win_armored":
			if sig != "" or not WIN.has(m.substr(4)):
				pose("cheer", 0.0, time)
				return
			var rv := _win(m.substr(4), k, time)
			dx = rv.x
			lift = rv.y
		"twirl_win" when kind == "spear":
			# the victory loop: twirl, then plant the spear upright and hold
			var rw := _twirl(fposmod(k, 1.0), TWIRL_WIN, 1)
			lean = rw.x
			dx = rw.y
		"thrust" when kind == "sword":
			var r := _stab(k)
			lean = r.x
			dx = r.y
		"flame" when kind == "sword":
			var r2 := _flame(k)
			lean = r2.x
			dx = r2.y
		"thrust":
			# hand drawn back at the hip, then the arm drives the point
			# straight forward (the wrist turns further for a stab)
			_wrist = 1.0
			_a("uarm_f", lerpf(0.4, -1.0, s))
			_a("farm_f", lerpf(-0.9, 0.0, s))
			_w("weapon", -1.6)
			lean = -0.25 * s
			dx = 20.0 * s
			_a("thigh_f", -0.6 * s)
			_a("shin_f", 0.75 * s)
			_a("thigh_b", 0.45 * s)
		"rise":
			_a("uarm_f", lerpf(0.4, -2.8, k))
			_a("farm_f", -0.3)
			_w("weapon", lerpf(-0.5, -3.1, k))
			lift = 24.0 * s
			lean = lerpf(0.1, -0.1, k)
			_a("thigh_f", -0.5 * s)
			_a("shin_f", 0.8 * s)
			_a("shin_b", 0.6 * s)
		"slam":
			var up := clampf(k / 0.45, 0.0, 1.0)
			var down := clampf((k - 0.45) / 0.2, 0.0, 1.0)
			_a("uarm_f", lerpf(lerpf(-0.3, -3.3, up), -1.0, down))
			_a("uarm_b", lerpf(lerpf(0.1, -3.0, up), -0.8, down))
			_a("farm_f", -0.3)
			_a("farm_b", -0.4)
			_w("weapon", lerpf(lerpf(-2.1, -4.0, up), -0.6, down))
			lift = 18.0 * sin(up * PI) * (1.0 - down)
			lean = -0.25 * down
			_a("thigh_f", -0.6 * down)
			_a("shin_f", 0.7 * down)
			_a("thigh_b", 0.4 * down)
			_a("shin_b", 0.15 * down)
		"cast":
			_a("uarm_f", lerpf(-0.3, -2.3, s))
			_a("farm_f", lerpf(-1.0, -0.4, s))
			_a("uarm_b", lerpf(0.1, -2.0, s))
			_a("farm_b", -0.6)
			_a("head", -0.15 * s)
			lift = 6.0 * s
			_a("cape", 0.4 * s)
		"spin":
			_attack(fmod(k * 1.4, 1.0))
			lean = _lean
			_a("cape", 0.6)
		_:
			pose("attack", k, time)
			return
	_a("torso", ang.get("torso", 0.0) + lean)
	_place(dx, lift)

## One leg through the walk cycle, u = 0..1 starting at its heel contact.
## Returns (thigh, shin) angles. The foot on the ground always moves back.
const LEG_KEYS := [
	# thigh, shin
	[-0.45, 0.05],  # contact: heel lands, leg straight
	[-0.33, 0.32],  # down: the knee takes the weight
	[-0.05, 0.14],  # passing: leg under the body
	[0.25, 0.05],   # up: pushes the body to its highest
	[0.45, 0.2],    # contact (back): toe-off
	[0.32, 0.75],   # down: heel lifts, knee bends
	[-0.12, 1.1],   # passing: knee forward, foot tucked
	[-0.45, 0.35],  # up: reaching forward
]

func _leg(u: float) -> Vector2:
	var n := LEG_KEYS.size()
	var f := u * n
	var i := int(f) % n
	var t := f - floorf(f)
	var p0: Array = LEG_KEYS[(i + n - 1) % n]
	var p1: Array = LEG_KEYS[i]
	var p2: Array = LEG_KEYS[(i + 1) % n]
	var p3: Array = LEG_KEYS[(i + 2) % n]
	var out := Vector2.ZERO
	for j in 2:
		var a := float(p0[j])
		var b := float(p1[j])
		var c := float(p2[j])
		var d := float(p3[j])
		# Catmull-Rom: smooth through every key
		out[j] = 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (-a + 3.0 * b - 3.0 * c + d) * t * t * t)
	return out

## Fire on the blade, 0..1, read by the Smear node; it only counts while it
## is fresh, so any other pose puts the fire out without a reset.
var fire := 0.0
var fire_ms := 0
var fire_arc := false

func set_fire(v: float) -> void:
	fire = v
	fire_ms = Time.get_ticks_msec()

## Flame slash (from Yahya's reference): the blade burns low behind the hero,
## rises over the head, then comes round over the top in one great arc down
## to the front, into a deep crouch; the fire arc it leaves breaks into
## embers. Returns (lean, dx).
func _flame(k: float) -> Vector2:
	var keys := [
		# k,  uarm_f, farm_f, blade, thigh_f, shin_f, thigh_b, shin_b, lean, dx
		[0.0,  0.3, -0.35, 0.9, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
		[0.24, -2.85, -0.55, 2.4, -0.2, 0.15, 0.2, 0.08, 0.06, -3.0],
		[0.32, -2.9, -0.5, 2.5, -0.22, 0.2, 0.22, 0.1, 0.07, -3.0],
		[0.46, -0.55, -0.1, 5.55, -0.75, 1.15, 0.6, 0.0, -0.22, 14.0],
		[0.78, -0.55, -0.1, 5.5, -0.75, 1.15, 0.6, 0.0, -0.22, 14.0],
		[1.0,  0.3, -0.35, 0.9 + TAU, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
	]
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var t := clampf((k - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0)
	# the strike itself snaps; the rest eases
	if i == 2:
		t = 1.0 - pow(1.0 - t, 3.0)
	else:
		t = t * t * (3.0 - 2.0 * t)
	var v := []
	for j in range(1, a.size()):
		v.append(lerpf(float(a[j]), float(b[j]), t))
	_wrist = PI
	_a("uarm_f", v[0])
	_a("farm_f", v[1])
	_w("weapon", v[2])
	_a("thigh_f", v[3] - v[7])
	_a("shin_f", v[4])
	_a("thigh_b", v[5] - v[7])
	_a("shin_b", v[6])
	var reach := clampf(-v[7] / 0.2, 0.0, 1.0)
	if parts.has("shield"):
		_a("uarm_b", ang["uarm_b"] - 0.12 * reach)
	else:
		_a("uarm_b", -0.3 - 0.15 * reach)
		_a("farm_b", -1.8 + 0.1 * reach)
	_a("head", 0.9 * v[7])
	_a("cape", 0.5 * reach)
	set_fire(clampf(k / 0.08, 0.0, 1.0) * clampf((1.0 - k) / 0.1, 0.0, 1.0))
	fire_arc = k > 0.3 and k < 0.8
	return Vector2(v[7], v[8])

## Sword stab (from Yahya's reference): the blade points at the foe's chest
## the whole time; the arm bends to draw it straight back, then a deep lunge
## with the sword arm straight and the blade in line with it, the other arm
## flung back. Returns (lean, dx).
func _stab(k: float) -> Vector2:
	# thighs are world angles (the lean is taken off below), so both soles
	# stay on the ground: the knees bend down, never lift
	var keys := [
		# k,   uarm_f, farm_f, blade, uarm_b, farm_b, thigh_f, shin_f, thigh_b, shin_b, lean, dx
		[0.0,  -0.35, -1.15, -1.55, 0.15, -0.3, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
		[0.2,  0.95, -2.5, -1.55, -0.2, -0.6, -0.4, 0.8, 0.4, 0.0, -0.12, -4.0],
		[0.38, 1.0, -2.55, -1.55, -0.2, -0.6, -0.42, 0.84, 0.42, 0.0, -0.13, -5.0],
		[0.5,  -1.32, 0.0, -1.55, 1.45, 0.0, -0.75, 1.15, 0.6, 0.0, -0.2, 22.0],
		[0.72, -1.32, 0.0, -1.55, 1.45, 0.0, -0.75, 1.15, 0.6, 0.0, -0.2, 22.0],
		[1.0,  -0.35, -1.15, -1.55, 0.15, -0.3, -0.3, 0.2, 0.25, 0.1, 0.0, 0.0],
	]
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var t := clampf((k - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var v := []
	for j in range(1, a.size()):
		var x0 := float(a[j])
		var x1 := float(b[j])
		v.append(lerpf(x0, x1, t))
	# the blade keeps its line on the chest: drawn straight back with the
	# arm bent, then driven out along the same line
	_wrist = PI
	_a("uarm_f", v[0])
	_a("farm_f", v[1])
	_w("weapon", v[2])
	# the other hand: a shield stays up in its guard, only easing forward a
	# little with the lunge; a free hand stays folded close to the chest
	var reach := clampf(-v[9] / 0.2, 0.0, 1.0)
	if parts.has("shield"):
		_a("uarm_b", ang["uarm_b"] - 0.12 * reach)
		_a("farm_b", ang["farm_b"] + 0.05 * reach)
	else:
		_a("uarm_b", -0.3 - 0.15 * reach)
		_a("farm_b", -1.8 + 0.1 * reach)
	_a("thigh_f", v[5] - v[9])
	_a("shin_f", v[6])
	_a("thigh_b", v[7] - v[9])
	_a("shin_b", v[8])
	_a("cape", 0.5 * maxf(0.0, -v[9]) / 0.22)
	# the neck reaches forward with the strike, eyes on the target
	_a("head", 0.9 * v[9])
	return Vector2(v[9], v[10])

## Put the root so the lower sole touches the ground (y = 0), then lay out.
func _place(dx: float, lift: float) -> void:
	if look_w > 0.0 and ang.has("head") and ang.has("torso") and view == "side":
		# turn the head toward the foe: what it needs on top of the torso's
		# own tilt, eased in, never past the collar's reach
		var h0 := float(ang["head"])
		var want := clampf(look - float(ang["torso"]), -LOOK_MAX, LOOK_MAX)
		ang["head"] = h0 + clampf(want - h0, -LOOK_MAX, LOOK_MAX) * look_w * 0.9
	if head_kick != 0.0 and ang.has("head"):
		ang["head"] = float(ang["head"]) + head_kick
		if ang.has("torso"):
			ang["torso"] = float(ang["torso"]) + head_kick * 0.25
	if bow_tilt != 0.0 and kind == "bow":
		for n in ["uarm_f", "uarm_b"]:
			if ang.has(n):
				ang[n] = float(ang[n]) + bow_tilt
	var w := _solve(Vector2.ZERO)
	var low := maxf(_sole(w, "shin_f"), _sole(w, "shin_b"))
	if _flat:
		for n in BODY:
			low = maxf(low, _lowest(w, n))
	if low == 0.0:
		low = ground
	w = _solve(Vector2(dx, -low - lift))
	for n in order:
		var s: Sprite2D = parts[n]["spr"]
		s.position = w[n][0]
		s.rotation = w[n][1]
		s.scale = Vector2.ONE * float(parts[n].get("zoom", 1.0))
		if parts[n].get("hide", false):
			s.visible = false
	for n in _drop:
		_place_drop(n, _drop[n])
	if _stuck:
		_place_stuck()
		if _emo_id in ["banner", "drum", "dragon"]:
			_shield_aside()
	_shield_back(_stuck and _emo_id in ["minstrel", "taunt"])
	_place_drink()
	_flow_tick()
	if _caps != null:
		_caps.queue_redraw()
	if _clang_node != null:
		_clang_node.queue_redraw()
	if _back_node != null:
		_back_node.queue_redraw()
	if _glow_back != null:
		_glow_back.queue_redraw()
		_glow_front.queue_redraw()
	if _layer != null:
		_layer.queue_redraw()
	if _smoke != null:
		_smoke.queue_redraw()

# ---------------- the bow shot ----------------
## The painted bowstring is lifted off the bow picture and drawn live, so the
## back hand can pull it: reach to the quiver, nock, draw to the cheek, loose
## (the string snaps and shivers), then ease back.
var _str := {}        # top, bot (bow picture px), col, w
var _layer: Node2D
var _hold := false    # the back hand holds the string
var _nocked := false  # an arrow sits on the string
var _snap := 0.0      # string shiver after the loose
var _sk := -1.0       # where the shot is (k), -1 = not shooting
var _trail_h: Array = []  # back hand path while pulling an arrow from the quiver
var _trail_b: Array = []  # bow tip path while the bow swings up
var _last_k := -1.0

## Bow shot keys: [k, uarm_f, farm_f, bow, uarm_b, farm_b, lean, dx]
const SHOT := [
	[0.0, -0.25, -0.55, 0.2, 0.1, -0.4, 0.0, 0.0],
	[0.16, -0.75, -0.5, -0.45, -2.9, -2.5, 0.02, 0.0],
	[0.32, -1.5, -0.1, 0.05, -1.35, -0.55, 0.0, 0.0],
	[0.44, -1.6, -0.04, 0.0, -0.45, -1.8, 0.03, -0.5],
	[0.56, -1.62, -0.02, 0.0, 0.45, -2.9, 0.06, -1.0],
	[0.62, -1.56, -0.02, 0.0, 0.8, -2.95, 0.1, -3.0],
	[0.76, -1.48, -0.05, 0.0, 0.6, -2.6, 0.06, -2.0],
	[1.0, -0.25, -0.55, 0.2, 0.1, -0.4, 0.0, 0.0],
]
const LOOSE := 0.6

func _bow_shot(k: float) -> void:
	var i := 0
	while i < SHOT.size() - 2 and k > float(SHOT[i + 1][0]):
		i += 1
	var a: Array = SHOT[i]
	var b: Array = SHOT[i + 1]
	var u := smoothstep(float(a[0]), float(b[0]), k)
	_a("uarm_f", lerpf(a[1], b[1], u))
	_a("farm_f", lerpf(a[2], b[2], u))
	_w("weapon", lerpf(a[3], b[3], u))
	_a("uarm_b", lerpf(a[4], b[4], u))
	_a("farm_b", lerpf(a[5], b[5], u))
	_lean = lerpf(a[6], b[6], u)
	_dx = lerpf(a[7], b[7], u)
	_hold = k > 0.3 and k < LOOSE
	_nocked = k > 0.3 and k < LOOSE
	_sk = k
	if k >= LOOSE and k < LOOSE + 0.3:
		# the string shivers after the loose, the limbs shaking with it
		var q := (k - LOOSE) / 0.3
		_snap = sin(q * 30.0) * pow(1.0 - q, 1.6)
	else:
		_snap = 0.0
	# the limbs bend as the string is drawn, and spring back on the loose
	var draw := smoothstep(0.32, 0.56, k) if k < LOOSE else 0.0
	_flex(draw - 0.45 * _snap)
	# braced while aiming
	var e := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.8, 1.0, k))
	# feet planted straight under the body, only a slight lean
	_a("thigh_f", -0.12 - 0.1 * e)
	_a("shin_f", 0.12 + 0.06 * e)
	_a("thigh_b", 0.14 + 0.08 * e)
	_a("shin_b", 0.05 + 0.03 * e)
	_a("head", 0.06 * e)
	_a("cape", 0.1 + 0.15 * e)

## Lift the painted string off the bow: on each row, a thin run on the string
## side, set apart from the limb by a clear gap.
func _prep_bow(tex: Texture2D) -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var r := Rect2i(spr.region_rect)
	img = img.get_region(r)
	# a recoloured hero atlas carries mipmaps: drop them, or the pixel view
	# (which samples the small levels) shows the old, uncut picture - or none
	img.clear_mipmaps()
	var pv: Vector2 = info["pivot"]
	var ys: Array = []
	var xs := 0.0
	var wsum := 0.0
	var col := Color(0, 0, 0, 0)
	var cn := 0.0
	for y in img.get_height():
		var x0 := -1
		var x1 := -1
		for x in int(pv.x) - 8:
			if img.get_pixel(x, y).a > 0.08:
				if x0 < 0:
					x0 = x
				x1 = x
			elif x0 >= 0:
				break
		if x0 < 0 or x1 - x0 > 5:
			continue
		# the limb must start after a gap, or this is the bow tip itself
		var gap := true
		for x in range(x1 + 1, mini(x1 + 3, img.get_width())):
			if img.get_pixel(x, y).a > 0.08:
				gap = false
		var far := false
		for x in range(x1 + 3, img.get_width()):
			if img.get_pixel(x, y).a > 0.08:
				far = true
				break
		if not gap or not far:
			continue
		ys.append(y)
		for x in range(x0, x1 + 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.9:
				col += c
				cn += 1.0
			img.set_pixel(x, y, Color(0, 0, 0, 0))
		xs += (x0 + x1) * 0.5
		wsum += 1.0
	if ys.size() < img.get_height() / 3:
		return
	var it := _mip(ImageTexture.create_from_image(img))
	spr.texture = it
	spr.region_enabled = false
	var sx := xs / wsum
	_str = {"top": Vector2(sx, float(ys[0]) - 2.0), "bot": Vector2(sx, float(ys[ys.size() - 1]) + 2.0),
		"col": (col / maxf(1.0, cn)) if cn > 0.0 else Color("#c9c0a8"), "len": float(img.get_height())}
	_str["col"].a = 1.0
	_layer = Node2D.new()
	add_child(_layer)
	# under the bow and the fist that holds it: the arrow rests behind the hand
	move_child(_layer, (parts["weapon"]["spr"] as Node).get_index())
	_layer.draw.connect(_draw_string)

## Bend the bow: drawn (1) it grows deeper and a little shorter, so its tips
## come in towards the string; below 0 it is flung the other way.
func _flex(f: float) -> void:
	if kind != "bow" or not parts.has("weapon"):
		return
	(parts["weapon"]["spr"] as Sprite2D).scale = Vector2(1.0 + 0.3 * f, 1.0 - 0.09 * f)

func _bow_pt(p: Vector2) -> Vector2:
	var spr: Sprite2D = parts["weapon"]["spr"]
	return spr.transform * (p + spr.offset)

## Where the back hand pinches the string: near the end of the forearm.
func _hand_pt() -> Vector2:
	var info: Dictionary = parts["farm_b"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	return spr.transform * (Vector2(sz.x * 0.5, sz.y * 0.86) + spr.offset)

func _draw_string() -> void:
	if _str.is_empty() or not parts.has("farm_b"):
		return
	var top := _bow_pt(_str["top"])
	var bot := _bow_pt(_str["bot"])
	var grip: Vector2 = (parts["weapon"]["spr"] as Sprite2D).position
	var ln: float = _str["len"]
	var mid := (top + bot) * 0.5
	var hand := _hand_pt()
	_trails(hand, top)
	var n := mid
	var w := maxf(1.2, ln / 150.0)
	if _hold:
		n = hand
		_layer.draw_polyline(PackedVector2Array([top, n, bot]), _str["col"], w, true)
	elif _snap != 0.0:
		# a shivering string bows in a curve, through and past the bow
		var nd := (mid - grip).normalized()
		var pts := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			pts.append(top.lerp(bot, t) + nd * _snap * ln * 0.11 * sin(t * PI))
		_layer.draw_polyline(pts, _str["col"], w, true)
		# a faint ghost of the string's last swing
		var gpts := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			gpts.append(top.lerp(bot, t) - nd * _snap * ln * 0.08 * sin(t * PI))
		_layer.draw_polyline(gpts, Color(_str["col"], 0.3 * absf(_snap)), w, true)
	else:
		_layer.draw_polyline(PackedVector2Array([top, n, bot]), _str["col"], w, true)
	if _sk > 0.1 and _sk <= 0.3:
		# the arrow just pulled from the quiver rides in the hand, point first
		var fa: Sprite2D = parts["farm_b"]["spr"]
		var dir := Vector2(-sin(fa.rotation), cos(fa.rotation))
		var t := smoothstep(0.1, 0.3, _sk)
		# out of the quiver the point trails back, then it swings to the bow
		var ad := (-dir).lerp((grip - hand).normalized(), t).normalized()
		_arrow(hand - ad * ln * 0.1, hand + ad * ln * 0.36, ln)
	if _nocked:
		var d := (grip - n).normalized()
		var tail := n
		if tail.distance_to(grip) < ln * 0.2:
			tail = grip - d * ln * 0.22
		_arrow(tail, grip + d * ln * 0.14, ln)
	if _sk >= LOOSE and _sk < LOOSE + 0.14:
		_loose_flash(mid, grip, ln, (_sk - LOOSE) / 0.14)

var _own_arrow: Texture2D = null   # the character's own arrow picture (pointing right), if drawn
var _own_arrow_for := "-"

func _arrow(tail: Vector2, tip: Vector2, ln: float) -> void:
	if _own_arrow_for != rig_id:
		_own_arrow_for = rig_id
		var ap := "res://assets/art/fx/chars/%s/arrow.png" % rig_id
		_own_arrow = load(ap) if ResourceLoader.exists(ap) else null
	if _own_arrow != null:
		var L := tail.distance_to(tip) * 1.08
		var H := L * float(_own_arrow.get_height()) / float(_own_arrow.get_width())
		_layer.draw_set_transform((tail + tip) * 0.5, (tip - tail).angle())
		_layer.draw_texture_rect(_own_arrow, Rect2(-L * 0.5, -H * 0.5, L, H), false)
		_layer.draw_set_transform(Vector2.ZERO)
		return
	var d := (tip - tail).normalized()
	var aw := maxf(1.5, ln / 105.0)
	_layer.draw_line(tail, tip, Color("#8a5a2b"), aw, true)
	var hs := ln * 0.045
	var side := Vector2(-d.y, d.x)
	Smear.fan(_layer, PackedVector2Array([tip + d * hs, tip + side * hs * 0.5, tip - side * hs * 0.5]), PackedColorArray([Color("#c8ccd4")]))
	for sgn in [-1.0, 1.0]:
		_layer.draw_line(tail + d * hs * 0.4, tail - d * hs * 0.6 + side * sgn * hs * 0.5, Color("#e8e2d0"), aw * 0.8, true)

## Motion smears: the hand's sweep out of the quiver and the bow tip swinging
## up, kept for a few frames and drawn as fading ribbons.
func _trails(hand: Vector2, tip: Vector2) -> void:
	if _sk < 0.0 or _sk < _last_k:
		_trail_h.clear()
		_trail_b.clear()
	_last_k = _sk
	if _sk >= 0.08 and _sk <= 0.3:
		_trail_h.append(hand)
	if _sk >= 0.12 and _sk <= 0.34:
		_trail_b.append(tip)
	var ln: float = _str["len"]
	var fade := 1.0 - smoothstep(0.32, 0.46, _sk)
	for tr in [_trail_h, _trail_b]:
		while tr.size() > 14:
			tr.pop_front()
		_streaks(_smooth(tr), ln, fade)

## Catmull-Rom through the recorded points, so a few frames still make a
## round, even sweep.
func _smooth(tr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if tr.size() < 2:
		return out
	for i in tr.size() - 1:
		var p0: Vector2 = tr[maxi(0, i - 1)]
		var p1: Vector2 = tr[i]
		var p2: Vector2 = tr[i + 1]
		var p3: Vector2 = tr[mini(tr.size() - 1, i + 2)]
		for j in 6:
			var t := float(j) / 6.0
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3))
	out.append(tr[tr.size() - 1])
	return out

## A bundle of thin parallel speed lines along the path: the middle ones run
## the whole way, the outer ones are shorter and fainter, all fading at the tail.
func _streaks(path: PackedVector2Array, ln: float, fade: float, col := Color(0.9, 0.93, 1.0)) -> void:
	var n := path.size()
	if n < 3 or fade <= 0.0:
		return
	var gap := ln * 0.011
	for s in range(-4, 5):
		var o := absf(float(s)) / 4.0
		var start := int(float(n) * (0.1 + 0.45 * o))
		var end := n - 1 - int(float(n) * 0.08 * o)
		for i in range(maxi(1, start), end):
			var tg := (path[i] - path[i - 1]).normalized()
			var nm := Vector2(-tg.y, tg.x)
			var q := float(i - start) / float(maxi(1, end - start))
			var al := (0.65 - 0.45 * o) * q * fade
			_layer.draw_line(path[i - 1] + nm * gap * float(s), path[i] + nm * gap * float(s), Color(col, al), maxf(1.0, ln / 260.0), true)

## The loose: the arrow leaves as fading echoes of itself, and rings of air
## burst off it and roll forward, with a soft puff at the string.
func _loose_flash(mid: Vector2, grip: Vector2, ln: float, q: float) -> void:
	var d := (grip - mid).normalized()
	var side := Vector2(-d.y, d.x)
	var a := 1.0 - q
	var aw := maxf(1.5, ln / 105.0)
	# arrow echoes running ahead of the bow
	var head := grip + d * ln * (0.14 + 0.9 * q)
	for i in 4:
		var t := head - d * ln * 0.26 * float(i)
		var al := (0.75 - 0.17 * float(i)) * a
		var body := ln * 0.34
		_layer.draw_line(t - d * body, t, Color(0.95, 0.97, 1.0, al), aw * (1.0 - 0.15 * float(i)), true)
		var hs := ln * 0.04
		Smear.fan(_layer, PackedVector2Array([t + d * hs, t + side * hs * 0.45, t - side * hs * 0.45]), PackedColorArray([Color(1, 1, 1, al)]))
	# rings of air bursting off the arrow, rolling forward and opening up
	for i in 3:
		var rq := clampf(q * 1.4 - float(i) * 0.18, 0.0, 1.0)
		if rq <= 0.0 or rq >= 1.0:
			continue
		var c := grip + d * ln * (0.16 + 0.3 * rq + 0.16 * float(i))
		var ry := ln * (0.08 + 0.2 * rq)
		var rx := ry * 0.38
		var pts := PackedVector2Array()
		for j in 15:
			var ang := lerpf(-1.25, 1.25, float(j) / 14.0)
			pts.append(c - d * rx * cos(ang) * -1.0 + side * ry * sin(ang))
		_layer.draw_polyline(pts, Color(0.9, 0.95, 1.0, 0.7 * (1.0 - rq)), maxf(1.2, ln / 120.0) * (1.6 - rq), true)
	# soft puff of air at the string
	for i in 5:
		var ang := float(i) / 4.0 * 2.2 - 1.1
		var v := (-d).rotated(ang)
		var pc := mid + v * ln * (0.03 + 0.1 * q)
		_layer.draw_circle(pc, ln * (0.018 + 0.03 * q), Color(1, 1, 1, 0.35 * a), true, -1.0, true)

# ---------------- the spear whirl ----------------
## From Yahya's spear reference: from guard the spear goes up and spins twice
## over the head in a low crouch, is cocked above the shoulder, then driven
## forward in a deep lunge with the cape flying, held, and brought back.
## Keys: [k, uarm_f, farm_f, spear, uarm_b, farm_b, lean, dx, thigh_f, shin_f,
## thigh_b, shin_b, cape]. The spear angle is unwrapped so it can spin.
const WHIRL := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.1, -2.5, -0.5, -2.3, -0.3, -0.6, -0.03, 0.0, -0.4, 0.55, 0.35, 0.3, 0.3],
	[0.42, -2.9, -0.25, -2.3 - 4.0 * PI, 0.6, -0.8, -0.06, 0.0, -0.7, 0.95, 0.5, 0.45, 0.6],
	[0.5, -2.7, -1.1, -1.75 - 4.0 * PI, -0.9, -0.4, -0.18, -4.0, -0.5, 0.7, 0.4, 0.35, 0.4],
	[0.58, -1.6, -0.05, -1.57 - 4.0 * PI, 1.1, -0.2, 0.36, 24.0, -1.0, 1.0, 0.85, 0.1, 0.9],
	[0.8, -1.58, -0.05, -1.57 - 4.0 * PI, 1.0, -0.2, 0.32, 23.0, -0.95, 0.95, 0.8, 0.1, 0.7],
	[1.0, -0.15, -1.25, -1.42 - 4.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
var _wk := -1.0           # where the whirl is (k), -1 = not whirling
var _trail_s: Array = []  # spear tip path

func _whirl(k: float) -> Vector2:
	_wk = k
	var r := _keyed(WHIRL, k, 1)
	_a("head", 0.1 * sin(clampf(k / 0.45, 0.0, 1.0) * PI))
	return r

## Spear twirl (planned like Yahya's animation-planning sheet: still frame =
## the idle guard, rough timing, keyframes, then in-betweens and extra spin
## frames): both hands bring the shaft to the chest, the spear spins three
## times round its middle in front of the body, then snaps forward at the foe
## and comes back to guard. The back hand stays on the shaft by the front one.
## Keys: [k, uarm_f, farm_f, spear, uarm_b, farm_b, lean, dx, thigh_f, shin_f,
## thigh_b, shin_b, cape]; segment 1 is the even-speed spin.
const TWIRL := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.12, -0.55, -1.35, -1.0, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.25],
	[0.74, -0.55, -1.35, -1.0 - 6.0 * PI, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.45],
	[0.84, -1.45, -0.1, -1.57 - 6.0 * PI, 0.9, -0.3, 0.26, 14.0, -0.8, 0.9, 0.7, 0.15, 0.7],
	[0.9, -1.45, -0.1, -1.57 - 6.0 * PI, 0.9, -0.3, 0.24, 13.0, -0.75, 0.85, 0.65, 0.15, 0.6],
	[1.0, -0.15, -1.25, -1.42 - 6.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
## Victory: two spins, then the spear is planted upright at the side, held.
const TWIRL_WIN_T := 2.4
const TWIRL_WIN := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.08, -0.55, -1.35, -1.0, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.25],
	[0.48, -0.55, -1.35, -1.0 - 4.0 * PI, -0.2, -1.55, -0.04, 0.0, -0.3, 0.45, 0.3, 0.35, 0.45],
	[0.58, -0.35, -0.6, -3.14 - 4.0 * PI, -0.5, -1.4, -0.06, 0.0, -0.1, 0.1, 0.12, 0.05, 0.2],
	[0.92, -0.35, -0.6, -3.14 - 4.0 * PI, -0.5, -1.4, -0.06, 0.0, -0.1, 0.1, 0.12, 0.05, 0.15],
	[1.0, -0.15, -1.25, -1.42 - 4.0 * PI, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
var _tk := -1.0           # spin speed blur 0..1 while twirling, -1 = not twirling
var _tk_tbl: Array = []

func _twirl(k: float, tbl: Array, spin: int) -> Vector2:
	var r := _keyed(tbl, k, spin)
	var a0 := float(tbl[spin][0])
	var a1 := float(tbl[spin + 1][0])
	# blur only while the spear really spins (in-between "extra spin frames")
	_tk = clampf(minf((k - a0) / 0.05, (a1 - k) / 0.05), 0.0, 1.0) if k > a0 and k < a1 else -1.0
	if k > a0 and k < a1:
		# a light bounce in the knees with every turn
		var b := absf(sin((k - a0) / (a1 - a0) * PI * 3.0))
		_a("thigh_f", ang["thigh_f"] - 0.12 * b)
		_a("shin_f", ang["shin_f"] + 0.22 * b)
		_a("thigh_b", ang["thigh_b"] - 0.1 * b)
		_a("shin_b", ang["shin_b"] + 0.2 * b)
		_a("head", 0.06 * b)
		# the hands roll over each other with the shaft: forearms circle a
		# little, wrists turn and the fingers loosen and close on every turn
		var ph := float(_wt.get("weapon", 0.0))
		_a("farm_f", ang["farm_f"] + 0.16 * sin(ph))
		_a("uarm_f", ang["uarm_f"] + 0.08 * cos(ph))
		_a("farm_b", ang["farm_b"] + 0.16 * sin(ph + PI))
		_a("uarm_b", ang["uarm_b"] + 0.08 * cos(ph + PI))
		_roll_hands(ph, maxf(_tk, 0.0))
	return r

## Spear hands cut off the forearm art: wrist (the fist) and fingers, so the
## twirl can turn them on their own. The forearm keeps the rest.
## Row where the cuff ends and the fist starts, per rig (atlas pixels from the
## top of the forearm); other spear rigs cut at HAND_AT of the forearm.
const HAND_CUT := {"hero_spears": 82.0, "foe_spears": 86.0}
const HAND_AT := 0.72
var _hands := {}   # forearm name -> {hand, fingers, full, cut}

func _cut_hands(id: String, tex: Texture2D) -> void:
	for fa in ["farm_f", "farm_b"]:
		if not parts.has(fa):
			continue
		var info: Dictionary = parts[fa]
		var spr: Sprite2D = info["spr"]
		var full := spr.region_rect
		var pv: Vector2 = info["pivot"]
		var cut := float(HAND_CUT.get(id, full.size.y * HAND_AT))
		var fcut := cut + (full.size.y - cut) * 0.48   # knuckles
		var hand := Sprite2D.new()
		hand.texture = tex
		hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hand.centered = false
		hand.region_enabled = true
		hand.region_rect = Rect2(full.position.x, full.position.y + cut, full.size.x, fcut - cut)
		hand.offset = Vector2(-pv.x, 0.0)
		hand.position = Vector2(0.0, cut - pv.y)
		hand.visible = false
		var fing := Sprite2D.new()
		fing.texture = tex
		fing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		fing.centered = false
		fing.region_enabled = true
		fing.region_rect = Rect2(full.position.x, full.position.y + fcut, full.size.x, full.size.y - fcut)
		fing.offset = Vector2(-pv.x, -1.0)   # one row of overlap at the knuckles
		fing.position = Vector2(0.0, fcut - cut)
		hand.add_child(fing)
		spr.add_child(hand)
		_hands[fa] = {"hand": hand, "fingers": fing, "full": full, "cut": cut}

## Turn the spear hands with the spin: ph = the shaft's world angle, a = how
## much (0 = the painted forearm as it is). The wrist rocks and rolls (the fist
## narrows edge-on and darkens on the palm side); the fingers open a little
## each time the shaft runs through them and close again.
func _roll_hands(ph: float, a: float) -> void:
	for fa in _hands:
		var h: Dictionary = _hands[fa]
		var spr: Sprite2D = parts[fa]["spr"]
		var hand: Sprite2D = h["hand"]
		var fing: Sprite2D = h["fingers"]
		var full: Rect2 = h["full"]
		var grip := float(parts[fa].get("grip", 0.0))
		if a <= 0.0 and absf(grip) > 0.001:
			# Rig Editor hand: + opens the fingers, - closes them tighter
			if not hand.visible:
				hand.visible = true
				spr.region_rect = Rect2(full.position, Vector2(full.size.x, float(h["cut"]) + 1.0))
			hand.rotation = 0.0
			hand.scale = Vector2.ONE
			hand.self_modulate = Color.WHITE
			fing.self_modulate = Color.WHITE
			fing.rotation = deg_to_rad(grip)
			fing.scale = Vector2(1.0, 1.0 - 0.004 * absf(grip))
			continue
		if a <= 0.0:
			if hand.visible:
				hand.visible = false
				spr.region_rect = full
			continue
		if not hand.visible:
			hand.visible = true
			spr.region_rect = Rect2(full.position, Vector2(full.size.x, float(h["cut"]) + 1.0))
		var p := ph + (PI if fa == "farm_b" else 0.0)
		var c := cos(p)
		# the fist turns on the wrist: narrower edge-on, never flat
		hand.rotation = a * 0.22 * sin(p)
		hand.scale = Vector2(lerpf(1.0, 0.74 + 0.26 * absf(c), a), 1.0 + a * 0.05 * (1.0 - absf(c)))
		# palm side a shade darker
		var dk := lerpf(1.0, 0.82, a * clampf(-c * 3.0, 0.0, 1.0))
		hand.self_modulate = Color(dk, dk, dk)
		fing.self_modulate = Color(dk, dk, dk)
		# the fingers ease open as the shaft rolls through and grip again
		var op := maxf(0.0, sin(p * 2.0))
		fing.rotation = a * 0.16 * op
		fing.scale = Vector2(1.0, 1.0 - a * 0.12 * op)

## Interpolates a key table; segment `spin` turns the spear at an even speed.
func _keyed(keys: Array, k: float, spin: int) -> Vector2:
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var lin := clampf((k - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var u := smoothstep(float(a[0]), float(b[0]), k)
	var names := ["uarm_f", "farm_f", "", "uarm_b", "farm_b"]
	for j in names.size():
		if names[j] != "":
			_a(names[j], lerpf(a[j + 1], b[j + 1], u))
	_w("weapon", lerpf(a[3], b[3], lin if i == spin else u))
	# leg angles are kept in the world: the thighs take off the body's lean
	var ln := lerpf(a[6], b[6], u)
	var legs := ["thigh_f", "shin_f", "thigh_b", "shin_b", "cape"]
	for j in legs.size():
		_a(legs[j], lerpf(a[8 + j], b[8 + j], u) - (ln if legs[j].begins_with("thigh") else 0.0))
	return Vector2(ln, lerpf(a[7], b[7], u))

func _spear_tip() -> Vector2:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	return spr.transform * (Vector2(info["pivot"].x, sz.y - 2.0) + spr.offset)

## Speed lines behind the spear point while it spins and while it drives in.
func _draw_spear() -> void:
	if _lk >= 0.0:
		_draw_leap()
		return
	if _rk >= 0.0:
		_draw_rush()
		return
	if _ck >= 0.0:
		_draw_charge()
		return
	if _tk >= 0.0:
		_draw_twirl()
		return
	if _wk < 0.0 or _wk < _last_k:
		_trail_s.clear()
	_last_k = _wk
	if _wk < 0.0:
		return
	var tip := _spear_tip()
	if (_wk >= 0.08 and _wk <= 0.46) or (_wk >= 0.5 and _wk <= 0.6):
		_trail_s.append(tip)
	elif _wk > 0.46 and _wk < 0.5:
		_trail_s.clear()
	while _trail_s.size() > 10:
		_trail_s.pop_front()
	var ln: float = parts["weapon"]["size"].y
	var fade := 1.0 - smoothstep(0.62, 0.72, _wk) if _wk > 0.5 else 1.0 - smoothstep(0.44, 0.5, _wk)
	var path := _smooth(_trail_s)
	# a soft glow under the speed lines, then the lines themselves
	if path.size() > 2 and fade > 0.0:
		var n := path.size()
		for i in range(1, n):
			var q := float(i) / float(n)
			_layer.draw_line(path[i - 1], path[i], Color(0.75, 0.88, 1.0, 0.16 * q * fade), ln * 0.09 * q + 2.0, true)
	_streaks(path, ln * 1.5, fade)
	_streaks(path, ln * 0.7, fade * 0.8)
	if _wk >= 0.52 and _wk < 0.72:
		_thrust_fx(tip, ln, (_wk - 0.52) / 0.2)

## The twirl's spin blur: a pale disc where the shaft sweeps, and arcs of
## speed lines behind both ends.
func _draw_twirl() -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var hub := spr.position
	var tip := _spear_tip()
	var butt := spr.transform * (Vector2(info["pivot"].x, 2.0) + spr.offset)
	var rt := tip.distance_to(hub)
	var rb := butt.distance_to(hub)
	var a := _tk
	_layer.draw_circle(hub, maxf(rt, rb), Color(0.85, 0.92, 1.0, 0.07 * a))
	_layer.draw_arc(hub, rt * 0.98, 0.0, TAU, 48, Color(0.92, 0.96, 1.0, 0.22 * a), maxf(1.5, sz.y * 0.012), true)
	var at := (tip - hub).angle()
	var ab := (butt - hub).angle()
	# speed arcs trail behind each end (the spin turns the angle down)
	for i in 4:
		var w := maxf(1.2, sz.y * (0.018 - i * 0.003))
		var col := Color(1, 1, 1, (0.75 - i * 0.16) * a)
		_layer.draw_arc(hub, rt * (1.0 - i * 0.07), at, at + 1.1 - i * 0.18, 12, col, w, true)
		_layer.draw_arc(hub, rb * (1.0 - i * 0.07), ab, ab + 1.1 - i * 0.18, 12, col, w, true)

## The drive: long lines running on ahead of the point, rings of air bursting
## off it and a glint on the blade.
func _thrust_fx(tip: Vector2, ln: float, q: float, col := Color(0.92, 0.96, 1.0)) -> void:
	var spr: Sprite2D = parts["weapon"]["spr"]
	var d := (tip - spr.position).normalized()
	var side := Vector2(-d.y, d.x)
	var a := 1.0 - q
	var w := maxf(1.2, ln / 180.0)
	for i in 7:
		var o := float(i) - 3.0
		var off := side * o * ln * 0.022
		var st := tip + d * ln * (0.02 + 0.12 * q + 0.04 * absf(o)) + off
		var l := ln * (0.42 - 0.05 * absf(o))
		_layer.draw_line(st, st + d * l, Color(col, (0.85 - 0.18 * absf(o)) * a), w, true)
	for i in 3:
		var rq := clampf(q * 1.5 - float(i) * 0.2, 0.0, 1.0)
		if rq <= 0.0 or rq >= 1.0:
			continue
		var c := tip + d * ln * (0.05 + 0.3 * rq + 0.1 * float(i))
		var ry := ln * (0.05 + 0.13 * rq)
		var pts := PackedVector2Array()
		for j in 15:
			var ang := lerpf(-1.25, 1.25, float(j) / 14.0)
			pts.append(c + d * ry * 0.38 * cos(ang) + side * ry * sin(ang))
		_layer.draw_polyline(pts, Color(col, 0.75 * (1.0 - rq)), w * (1.8 - rq), true)
	# glint on the point
	var g := sin(clampf(q * 2.0, 0.0, 1.0) * PI)
	if g > 0.0:
		var r := ln * 0.06 * g
		_layer.draw_line(tip - d * r, tip + d * r, Color(1, 1, 1, g), w * 1.5, true)
		_layer.draw_line(tip - side * r * 0.6, tip + side * r * 0.6, Color(1, 1, 1, g), w * 1.5, true)

# ---------------- Spear throw, pick-up, shield bash ----------------
## Same columns as WHIRL: [k, uarm_f, farm_f, spear, uarm_b, farm_b, lean, dx,
## thigh_f, shin_f, thigh_b, shin_b, cape]. The spear leaves the hand at
## THROW_LET (battle.gd), and is back in it from PICKUP_GRAB.
const THROW_LET := 0.5
const PICKUP_GRAB := 0.45
const THROW := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.34, -3.7, 0.55, -2.0, -1.45, -0.35, -0.16, -4.0, -0.45, 0.35, 0.5, 0.25, 0.3],
	[0.42, -3.75, 0.6, -2.05, -1.5, -0.3, -0.18, -4.0, -0.45, 0.35, 0.5, 0.25, 0.3],
	[0.5, -2.3, -0.25, -1.8, -0.6, -0.7, 0.24, 7.0, -0.65, 0.7, 0.5, 0.15, 0.6],
	[0.68, -1.35, -0.15, -1.45, 0.25, -0.8, 0.3, 9.0, -0.7, 0.8, 0.55, 0.15, 0.7],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const PICKUP := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.3, -0.85, -0.3, -0.25, -0.55, -0.9, 0.3, 3.0, -1.5, 1.6, -0.35, 1.55, 0.35],
	[0.45, -0.9, -0.25, -0.2, -0.55, -0.9, 0.32, 3.0, -1.5, 1.6, -0.35, 1.55, 0.35],
	[0.65, -0.5, -0.9, -1.0, -0.7, -0.9, 0.2, 1.5, -0.8, 0.95, 0.25, 0.8, 0.3],
	[0.85, -1.0, -1.5, -2.5, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.2],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const PULL := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.35, -1.45, -0.15, -1.5, -0.75, -0.9, 0.22, 5.0, -0.6, 0.6, 0.45, 0.15, 0.3],
	[0.45, -1.4, -0.2, -1.5, -0.75, -0.9, 0.2, 5.0, -0.6, 0.6, 0.45, 0.15, 0.3],
	[0.62, -0.2, -1.3, -1.0, -0.9, -0.8, -0.2, -4.0, -0.2, 0.25, 0.4, 0.35, 0.5],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const BASH := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.3, 0.2, -1.4, -1.42, -0.2, -1.5, -0.1, -3.0, -0.3, 0.3, 0.3, 0.2, 0.2],
	[0.48, 0.1, -1.4, -1.42, -1.5, -0.2, 0.3, 10.0, -0.75, 0.75, 0.55, 0.1, 0.6],
	[0.65, 0.1, -1.4, -1.42, -1.45, -0.25, 0.28, 9.0, -0.75, 0.75, 0.55, 0.1, 0.5],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]

# ---------------- the potion drink ----------------
## Yahya (Dec 18): a quick raise and a sip with the free back hand (the left
## one: shooters, armored, and anyone without a shield). A shield holder first
## plants the shield in front of him, drinks, then takes it up again. The
## battle heals once, at drink_heal_k(); a hit before that knocks the flask
## out of the hand (knock_flask) and the potion is not spent.
const DRINK_A := 0.22    # shield: 0..A sets it down (of drink_shield's time)
const DRINK_B := 0.2     # shield: the last B picks it up again
const DRINK_SIP := 0.6   # of the drink itself: the gulp that heals
const FLASK_H := 0.15    # flask height, share of the body height
const FLASK_TIP := -2.0  # flask turned this far for the gulp (neck to the lips)
const MOUTH := Vector2(0.74, 0.52)  # the mouth on the head picture (share of w, h)
const FLASK_TEX := preload("res://assets/art/fx/potion_flask.png")
var _drink_on := false
var _drink_d := 0.0      # 0..1 through the drink itself (without the shield)
var _drink_sh := 0.0     # 0..1 how far the shield is set down
var _flask: Sprite2D
var _fly := {}           # the knocked-away flask: {t0, p, v, r}

## Poses the drink; the torso's lean is set here (returns 0).
func _drink(k: float) -> float:
	var sh := parts.has("shield")
	var d := clampf((k - DRINK_A) / (1.0 - DRINK_A - DRINK_B), 0.0, 1.0) if sh else k
	_drink_on = true
	_drink_d = d
	_drink_sh = (smoothstep(0.04, DRINK_A * 0.8, k) * (1.0 - smoothstep(1.0 - DRINK_B * 0.8, 0.97, k))) if sh else 0.0
	var raise := _drink_raise(d)
	var sip := _drink_sip(d)
	var lean := -0.05 * raise - 0.1 * sip
	var dip := 0.0
	if sh:
		# bending to set the shield down / take it up again
		dip = maxf(_bump(k, 0.0, DRINK_A), _bump(k, 1.0 - DRINK_B, 1.0))
		lean += 0.28 * dip
	_a("torso", float(ang.get("torso", 0.0)) + lean)
	# head thrown back for the gulp
	_a("head", 0.04 * raise - 0.45 * sip)
	# legs: world angles, the thighs take off the body's lean
	_a("thigh_f", -0.12 - 0.4 * dip - lean)
	_a("shin_f", 0.12 + 0.6 * dip)
	_a("thigh_b", 0.14 - 0.1 * dip - lean)
	_a("shin_b", 0.05 + 0.45 * dip)
	if ang.has("cape"):
		_a("cape", 0.06 + 0.1 * dip)
	# the back arm: the hand reaches low for the shield, then the flask is
	# brought up in front of the chin and tipped to the lips (two-bone reach
	# to the mouth, so every body shape finds its own mouth)
	var ub := float(ang.get("uarm_b", 0.0))
	var fb := float(ang.get("farm_b", 0.0))
	if sh:
		ub = lerpf(ub, -0.8, dip)
		fb = lerpf(fb, -0.3, dip)
	var ik := _drink_arm(sip)
	if ik.is_empty():
		ik = [-1.3 - 0.4 * sip, -2.4]
	_a("uarm_b", ub + wrapf(float(ik[0]) - ub, -PI, PI) * raise)
	_a("farm_b", lerpf(fb, float(ik[1]), raise))
	return 0.0

static func _drink_raise(d: float) -> float:
	return smoothstep(0.0, 0.32, d) * (1.0 - smoothstep(0.8, 1.0, d))

static func _drink_sip(d: float) -> float:
	return smoothstep(0.32, 0.46, d) * (1.0 - smoothstep(0.7, 0.84, d))

## The flask's tilt: upright as it comes up, tipped to the lips to drink.
static func _flask_rot(sip: float) -> float:
	return lerpf(-0.25, FLASK_TIP, sip)

## The mouth, from the head piece (MOUTH = share of its picture).
func _mouth(w: Dictionary) -> Vector2:
	var info: Dictionary = parts["head"]
	var sz: Vector2 = info["size"]
	return w["head"][0] + (Vector2(sz.x * MOUTH.x, sz.y * MOUTH.y) - info["pivot"]).rotated(w["head"][1])

## [uarm_b, farm_b] angles that put the back hand where the flask meets the
## mouth (sip 1) or just in front of the chin (sip 0); [] when it can't.
func _drink_arm(sip: float) -> Array:
	for n in ["head", "torso", "uarm_b", "farm_b"]:
		if not parts.has(n):
			return []
	var w := _solve(Vector2.ZERO)
	var H := height * size
	var mouth := _mouth(w)
	var fh := FLASK_H * H
	var up := Vector2(0.0, -1.0).rotated(_flask_rot(sip))
	var at_lips := mouth - up * fh * 0.42
	var by_chin := mouth + Vector2(0.1, 0.1) * H
	var T := by_chin.lerp(at_lips, sip)
	var ui: Dictionary = parts["uarm_b"]
	var fi: Dictionary = parts["farm_b"]
	var bone1: Vector2 = Vector2(fi["at"]) - Vector2(ui["pivot"])
	var L1 := bone1.length()
	var L2 := (float(fi["size"].y) - float(fi["pivot"].y)) * 0.9
	var S: Vector2 = w["uarm_b"][0]
	var v := T - S
	var dd := clampf(v.length(), absf(L1 - L2) + 0.01, L1 + L2 - 0.01)
	var base := v.angle()
	var c1 := clampf((L1 * L1 + dd * dd - L2 * L2) / (2.0 * L1 * dd), -1.0, 1.0)
	# elbow down: the upper arm points below the line to the hand
	var a1 := base + acos(c1)
	var elbow := S + Vector2.from_angle(a1) * L1
	var a2 := (T - elbow).angle()
	# a sprite at rotation r points along (-sin r, cos r): r = angle - PI/2;
	# the upper arm's own picture may lean, so take off its rest offset
	var off1 := Vector2.DOWN.angle_to(bone1)
	var r1 := a1 - PI * 0.5 - off1
	var r2 := a2 - PI * 0.5
	var tor: float = w["torso"][1]
	return [wrapf(r1 - tor, -PI, PI), wrapf(r2 - r1, -PI, PI)]

## 0 -> 1 -> 0 across a..b.
static func _bump(k: float, a: float, b: float) -> float:
	if k <= a or k >= b:
		return 0.0
	return sin((k - a) / (b - a) * PI)

## The shield stands on its rim in front of the feet while the potion is drunk.
func _shield_plant() -> void:
	if not parts.has("shield") or _drink_sh <= 0.0:
		return
	var info: Dictionary = parts["shield"]
	var s: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var rot := -0.08
	var c := (sz * 0.5 - pv).rotated(rot)
	var at := Vector2(64.0 * size - c.x, -(c.y + sz.y * 0.5 * cos(rot)))
	s.position = s.position.lerp(at, _drink_sh)
	s.rotation = lerp_angle(s.rotation, rot, _drink_sh)

## The flask in the back hand, or flying away after a hit.
func _place_drink() -> void:
	if _drink_on and parts.has("shield"):
		_shield_plant()
	var show := _drink_on and parts.has("farm_b") and _drink_d > 0.03 and _drink_d < 0.95
	if _flask == null:
		if not show and _fly.is_empty():
			return
		_flask = Sprite2D.new()
		_flask.texture = FLASK_TEX
		add_child(_flask)
	var sc := FLASK_H * height * size / float(FLASK_TEX.get_height())
	_flask.scale = Vector2(sc, sc)
	if not _fly.is_empty():
		_flask.visible = true
		var age := (Time.get_ticks_msec() - int(_fly["t0"])) / 1000.0
		var g := 1400.0 * size
		var v: Vector2 = _fly["v"]
		var p0: Vector2 = _fly["p"]
		var p := p0 + v * age + Vector2(0.0, 0.5 * g * age * age)
		var rest := -FLASK_TEX.get_width() * sc * 0.5
		if p.y > rest:
			# on the ground: it rolls a little and lies on its side
			var t_land := age
			var a2 := v.y * v.y + 2.0 * g * (rest - p0.y)
			if a2 >= 0.0:
				t_land = (-v.y + sqrt(a2)) / g
			p = Vector2(p0.x + v.x * (t_land + minf(age - t_land, 0.25) * 0.3), rest)
			_flask.rotation = PI * 0.5 * signf(v.x) * -1.0
		else:
			_flask.rotation = float(_fly["r"]) + age * 14.0 * -signf(v.x)
		_flask.position = p
		_flask.modulate.a = 1.0 - clampf((age - 1.1) / 0.5, 0.0, 1.0)
		if age > 1.6:
			_fly.clear()
		move_child(_flask, get_child_count() - 1)
		return
	_flask.visible = show
	if not show:
		return
	var s: Sprite2D = parts["farm_b"]["spr"]
	var sip := _drink_sip(_drink_d)
	var raise := _drink_raise(_drink_d)
	# held by its belly: upright while it rises, then tipped to the lips.
	# Drawn over the face so the lips meet it (the hand stays behind the head)
	_flask.rotation = lerp_angle(s.rotation * 0.3, _flask_rot(sip), raise)
	_flask.position = _hand_of("farm_b")
	_flask.modulate.a = 1.0
	move_child(_flask, get_child_count() - 1 if raise > 0.5 else s.get_index() + 1)

## A blow lands while drinking: the flask leaves the hand, spins away and
## falls (the potion is not drunk). Returns true when one was in the hand.
func knock_flask() -> bool:
	if _flask == null or not _flask.visible or not _fly.is_empty():
		return false
	_fly = {"t0": Time.get_ticks_msec(), "p": _flask.position, "v": Vector2(-170.0, -380.0) * size, "r": _flask.rotation}
	return true

# ---------------- Sunbolt Sweep (spear move, tier 1) ----------------
## From Yahya's spear skill reference: the spear is raised up and back while
## golden lightning crackles round its head and butt, then it sweeps over the
## top in a great golden crescent, whirls once in front and is driven through
## the foe in a lunge, bolts running down the line. Same columns as WHIRL.
const CHARGE := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.08, -0.7, -1.5, -3.78, -2.3, -0.5, -0.08, -2.0, -0.5, 0.6, 0.55, 0.35, 0.3],
	[0.34, -0.75, -1.45, -3.82, -2.35, -0.5, -0.1, -2.0, -0.52, 0.62, 0.56, 0.36, 0.35],
	[0.48, -1.0, -0.3, -1.1, -0.6, -0.5, 0.25, 8.0, -0.7, 0.8, 0.6, 0.2, 0.7],
	[0.62, -1.4, -0.2, -1.1 + TAU, -0.4, -0.5, 0.1, 6.0, -0.7, 0.8, 0.6, 0.2, 0.6],
	[0.74, -1.6, -0.05, -1.57 + TAU, 1.1, -0.2, 0.36, 26.0, -1.0, 1.0, 0.85, 0.1, 0.9],
	[0.88, -1.58, -0.05, -1.57 + TAU, 1.0, -0.2, 0.32, 25.0, -0.95, 0.95, 0.8, 0.1, 0.7],
	[1.0, -0.15, -1.25, -1.42 + TAU, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const GOLD := Color(1.0, 0.86, 0.45)
const GOLD_HI := Color(1.0, 0.97, 0.82)
var _ck := -1.0               # where Sunbolt Sweep is (k), -1 = not playing
var _sweep_t: Array = []      # tip path of the sweep
var _sweep_m: Array = []      # a point down the shaft, for the crescent's inner edge

var _smoke: Node2D           # smoke at the feet (behind the body)
const BOBS := 3.0             # how many times the body sinks while charging

## 0 = standing, 1 = deepest crouch; three even sinks while the spear charges.
static func _charge_bob(k: float) -> float:
	if k < 0.08 or k > 0.4:
		return 0.0
	var env := smoothstep(0.08, 0.12, k) * (1.0 - smoothstep(0.34, 0.4, k))
	var ph := (k - 0.08) / 0.3 * BOBS
	return env * (0.5 - 0.5 * cos(ph * TAU))

## Dust and smoke rolling out from the feet while the spear charges: a puff
## each time the body sinks, plus a steady drift, tinted by the gold light.
func _draw_smoke() -> void:
	if _ck < 0.04 or _ck > 0.62 or not parts.has("weapon"):
		return
	var ln: float = parts["weapon"]["size"].y
	var fx := 0.0
	for n in ["shin_f", "shin_b"]:
		fx += (parts[n]["spr"] as Sprite2D).position.x * 0.5
	var life := 0.2
	for i in 26:
		# births: the first 3 x 6 come in bursts at the bottom of each sink
		var born: float
		var burst := i < 18
		if burst:
			var bi := floorf(float(i) / 6.0)
			born = 0.08 + (bi + 0.5) / BOBS * 0.3 - 0.01 + 0.02 * _rnd(float(i) * 1.3)
		else:
			born = 0.06 + 0.32 * float(i - 18) / 8.0
		var age := (_ck - born) / life
		if age < 0.0 or age > 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var r0 := _rnd(float(i) * 7.1)
		var spread := ln * (0.12 + 0.5 * age) * (1.0 if burst else 0.55) * (0.7 + 0.6 * r0)
		var p := Vector2(fx + side * spread, -ln * (0.01 + (0.08 if burst else 0.18) * age * (0.6 + 0.6 * _rnd(float(i) * 3.7))))
		var rad := ln * (0.035 + 0.08 * age) * (0.8 + 0.5 * r0)
		var al := (1.0 - age) * minf(1.0, age * 6.0) * (0.22 if burst else 0.14)
		var grey := 0.6 + 0.2 * r0
		# a soft, flat cloud of a few lobes
		for j in 4:
			var o := Vector2((float(j) - 1.5) * rad * 0.7, -absf(float(j) - 1.5) * rad * -0.15 - rad * 0.2 * _rnd(float(i * 4 + j)))
			var rr := rad * (0.75 + 0.35 * _rnd(float(i * 4 + j) + 0.5))
			_smoke.draw_circle(p + o, rr, Color(grey, grey * 0.95, grey * 0.88, al), true, -1.0, true)
		_smoke.draw_circle(p + Vector2(0, -rad * 0.35), rad * 0.5, Color(1.0, 0.93, 0.72, al * 0.6), true, -1.0, true)

static func _rnd(n: float) -> float:
	var v := sin(n * 12.9898) * 43758.5453
	return v - floorf(v)

## A jagged bolt from p, about len long, heading roughly along dir.
func _bolt(p: Vector2, dir: Vector2, len: float, seed: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array([p])
	var side := Vector2(-dir.y, dir.x)
	var q := p
	for i in 5:
		q += dir * len / 5.0 + side * (_rnd(seed + float(i) * 7.1) - 0.5) * len * 0.5
		pts.append(q)
	_layer.draw_polyline(pts, col, w, true)

func _crackle(c: Vector2, ln: float, k: float, a: float) -> void:
	var f := floorf(k * 60.0)
	var w := maxf(1.6, ln / 120.0)
	# a jagged ring of lightning round the point, redrawn every few frames
	var ring := PackedVector2Array()
	var r0 := ln * 0.2
	for i in 15:
		var ang := float(i) / 14.0 * TAU
		var rr := r0 * (0.65 + 0.7 * _rnd(f * 1.7 + float(i) * 3.3))
		ring.append(c + Vector2(cos(ang), sin(ang)) * rr)
	_layer.draw_polyline(ring, Color(1, 1, 1, 0.55 * a), w * 2.2, true)
	_layer.draw_polyline(ring, Color(GOLD_HI if int(f) % 2 == 0 else GOLD, a), w, true)
	# bolts flying out of it
	for i in 8:
		var sd := f * 3.1 + float(i) * 11.7
		var ang := _rnd(sd) * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var len := ln * (0.18 + 0.2 * _rnd(sd + 1.0))
		_bolt(c + dir * r0 * 0.5, dir, len, sd, Color(1, 1, 1, 0.45 * a), w * 2.0)
		_bolt(c + dir * r0 * 0.5, dir, len, sd, Color(GOLD_HI if int(f + float(i)) % 3 == 0 else GOLD, a), w)
	_layer.draw_circle(c, ln * 0.05, Color(GOLD_HI, 0.6 * a), true, -1.0, true)

func _draw_charge() -> void:
	var info: Dictionary = parts["weapon"]
	var spr: Sprite2D = info["spr"]
	var ln: float = info["size"].y
	var tip := _spear_tip()
	var butt := spr.transform * (Vector2(info["pivot"].x, 2.0) + spr.offset)
	var mid := spr.position.lerp(tip, 0.72)
	if _ck < _last_k:
		_sweep_t.clear()
		_sweep_m.clear()
		_trail_s.clear()
	_last_k = _ck
	# charge: lightning round the head and the butt
	if _ck >= 0.06 and _ck < 0.4:
		var a := smoothstep(0.06, 0.12, _ck) * (1.0 - smoothstep(0.36, 0.4, _ck))
		a *= 0.7 + 0.3 * _charge_bob(_ck) / maxf(0.01, smoothstep(0.08, 0.12, _ck) * (1.0 - smoothstep(0.34, 0.4, _ck)))
		_crackle(tip, ln, _ck, a)
		_crackle(butt, ln * 0.8, _ck + 0.5, a * 0.9)
		# bolts running along the shaft
		var sd2 := floorf(_ck * 60.0)
		var sh := (tip - butt)
		for i in 4:
			var p0 := butt + sh * (0.15 + 0.2 * float(i))
			var side := Vector2(-sh.y, sh.x).normalized() * (1.0 if i % 2 == 0 else -1.0)
			_bolt(p0, (sh.normalized() + side * 0.6).normalized(), ln * 0.22, sd2 + float(i) * 9.0, Color(GOLD, 0.85 * a), maxf(1.4, ln / 150.0))
	# the sweep: a filled golden crescent between the tip and the shaft
	if _ck >= 0.34 and _ck <= 0.5:
		_sweep_t.append(tip)
		_sweep_m.append(mid)
	if _sweep_t.size() > 2 and _ck < 0.6:
		var fade := 1.0 - smoothstep(0.5, 0.6, _ck)
		var outer := _smooth(_sweep_t)
		var inner := _smooth(_sweep_m)
		# brightest at the head of the swing, fading towards its tail
		var n := mini(outer.size(), inner.size())
		for i in range(1, n):
			var q := float(i) / float(n)
			var c := GOLD.lerp(GOLD_HI, q)
			Smear.fan(_layer, PackedVector2Array([outer[i - 1], outer[i], inner[i], inner[i - 1]]), PackedColorArray([Color(c, 0.7 * q * q * fade)]))
		for i in range(1, outer.size()):
			var q2 := float(i) / float(outer.size())
			_layer.draw_line(outer[i - 1], outer[i], Color(1, 1, 1, 0.95 * q2 * fade), maxf(2.0, ln / 60.0) * q2 + 1.0, true)
		for i in range(2, outer.size(), 3):
			var od := (outer[i] - outer[i - 1]).normalized()
			for sgi in 2:
				var sgn := -1.0 if sgi == 0 else 1.0
				var sd3 := float(i) * 2.0 + sgn + floorf(_ck * 50.0)
				_bolt(outer[i], od.rotated(-1.2 * sgn + 0.4), ln * (0.12 + 0.12 * _rnd(sd3)), sd3, Color(1, 1, 1, 0.5 * fade), maxf(2.4, ln / 90.0))
				_bolt(outer[i], od.rotated(-1.2 * sgn + 0.4), ln * (0.12 + 0.12 * _rnd(sd3)), sd3, Color(GOLD, 0.95 * fade), maxf(1.4, ln / 150.0))
	# the whirl in front: golden speed lines
	if _ck >= 0.48 and _ck <= 0.66:
		_trail_s.append(tip)
		while _trail_s.size() > 12:
			_trail_s.pop_front()
	if _ck >= 0.48 and _ck < 0.74:
		var f2 := 1.0 - smoothstep(0.66, 0.74, _ck)
		var path := _smooth(_trail_s)
		_streaks(path, ln * 1.5, f2, GOLD)
		_streaks(path, ln * 0.7, f2 * 0.8, GOLD_HI)
		for i in range(4, path.size(), 8):
			var pd := (path[i] - path[i - 1]).normalized()
			var sd4 := float(i) + floorf(_ck * 50.0)
			_bolt(path[i], pd.rotated(1.3 if i % 16 == 4 else -1.3), ln * 0.2, sd4, Color(GOLD, 0.9 * f2), maxf(1.4, ln / 150.0))
		if _ck < 0.66:
			_crackle(tip, ln * 0.7, _ck, 0.8)
	# the drive: lines, rings and bolts down the line
	if _ck >= 0.68 and _ck < 0.9:
		var q := (_ck - 0.68) / 0.22
		_thrust_fx(tip, ln, q, GOLD_HI)
		var d := (tip - spr.position).normalized()
		for i in 7:
			var bd := d.rotated((float(i) - 3.0) * 0.28)
			var sd5 := floorf(_ck * 50.0) + float(i) * 5.0
			_bolt(tip + d * ln * 0.04 * float(i % 3), bd, ln * (0.3 + 0.3 * q), sd5, Color(1, 1, 1, 0.45 * (1.0 - q)), maxf(2.4, ln / 90.0))
			_bolt(tip + d * ln * 0.04 * float(i % 3), bd, ln * (0.3 + 0.3 * q), sd5, Color(GOLD_HI if i % 2 == 0 else GOLD, 0.95 * (1.0 - q)), maxf(1.4, ln / 150.0))
		if q < 0.6:
			_crackle(tip, ln * 0.8, _ck, 1.0 - q / 0.6)


# ---------------- falls, deaths and the parry ----------------
## Lowest point of one part (all four corners).
func _lowest(w: Dictionary, n: String) -> float:
	if not w.has(n) or not parts.has(n):
		return -INF
	var info: Dictionary = parts[n]
	var sz: Vector2 = info["size"]
	var lo := -INF
	for c in [Vector2.ZERO, Vector2(sz.x, 0.0), Vector2(0.0, sz.y), sz]:
		var p: Vector2 = w[n][0] + (c - info["pivot"]).rotated(w[n][1])
		lo = maxf(lo, p.y)
	return lo

## Key tables: each row is [k, values...]; smoothstep from row to row.
static func _key_at(keys: Array, k: float) -> PackedFloat32Array:
	var i := 0
	while i < keys.size() - 2 and k > float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var u := clampf((k - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var out := PackedFloat32Array()
	for j in range(1, a.size()):
		out.append(lerpf(float(a[j]), float(b[j]), u))
	return out

## A whole-body row: torso, head, upper arms and thighs as WORLD angles
## (0 = down, -PI/2 = forward), forearms and shins relative (bends).
## Columns: torso, head, uarm_f, farm_f, uarm_b, farm_b, thigh_f, shin_f,
## thigh_b, shin_b, dx, lift. Returns (dx, lift).
func _body_row(v: PackedFloat32Array, arms: float) -> Vector2:
	var tor := v[0]
	_a("torso", tor)
	_a("head", v[1])
	if arms > 0.0:
		for pr in [["uarm_f", 2, "farm_f", 3], ["uarm_b", 4, "farm_b", 5]]:
			var un: String = pr[0]
			var fn: String = pr[2]
			if ang.has(un):
				var cur: float = ang[un]
				ang[un] = cur + wrapf(v[int(pr[1])] - tor - cur, -PI, PI) * arms
			if ang.has(fn):
				ang[fn] = lerpf(ang[fn], v[int(pr[3])], arms)
	_a("thigh_f", v[6] - tor)
	_a("shin_f", v[7])
	_a("thigh_b", v[8] - tor)
	_a("shin_b", v[9])
	var lay := smoothstep(0.7, 1.4, absf(tor))
	_a("cape", lerpf(0.15 + 0.5 * absf(tor), 0.05 * signf(tor), lay))
	return Vector2(v[10], v[11])

const IDLE_ROW := [-0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0]

## Heavy hit reaction (Yahya's knight sheet, row 4). k 0..0.5: flinch with
## the head thrown back, skid on the back foot with the front leg up, a
## stagger, back to guard. k 0.5..1: knee drop with the blade on the ground,
## then pushed back up into the guard.
const STAGGER := [
	[0.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0],
	[0.05, -0.45, -0.55, 0.5, -0.6, -0.9, -0.5, -0.45, 0.5, 0.25, 0.1, -4.0, 0.0],
	[0.18, -0.38, -0.35, 0.7, -0.4, -1.1, -0.6, -0.75, 0.3, 0.35, 0.25, -8.0, 0.0],
	[0.32, -0.15, 0.1, 0.2, -0.9, -0.5, -0.8, -0.4, 0.6, 0.3, 0.5, -5.0, 0.0],
	[0.5, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0],
	[0.62, 0.35, 0.2, -0.5, -0.6, -0.4, -0.9, -1.35, 1.45, 0.15, 1.55, 0.0, 0.0],
	[0.75, 0.4, 0.15, -0.45, -0.6, -0.4, -0.9, -1.35, 1.45, 0.15, 1.55, 0.0, 0.0],
	[0.88, 0.2, -0.0, -0.35, -0.8, -0.2, -0.7, -0.8, 0.9, 0.25, 0.7, 0.0, 0.0],
	[1.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0],
]
const STAGGER_W := [[0.0, -2.1], [0.05, -3.5], [0.18, -3.3], [0.32, -2.6], [0.5, -2.1], [0.62, -1.15], [0.75, -1.15], [0.88, -1.6], [1.0, -2.1]]

## Shoved back by a skill: impact, a deep crouch with the knees bent and the
## chest bowed while the feet skid, held, then up into the guard.
## Columns as STAGGER (torso, head, arms, legs, dx, lift).
const SHOVED := [
	[0.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0],
	[0.12, 0.25, 0.35, -0.1, -0.8, -0.5, -0.8, -0.4, 0.0, -0.3, 0.78, -4.0, 0.0],
	[0.25, 0.45, 0.22, 0.1, -0.7, -0.7, -0.9, -0.72, 0.0, -0.6, 1.43, -6.0, 0.0],
	[0.62, 0.42, 0.2, 0.05, -0.7, -0.65, -0.9, -0.7, 0.0, -0.58, 1.4, -5.0, 0.0],
	[0.85, 0.15, 0.08, -0.2, -0.9, -0.2, -0.6, -0.3, 0.0, -0.2, 0.58, -2.0, 0.0],
	[1.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0],
]
const SHOVED_W := [[0.0, -2.1], [0.12, -1.7], [0.25, -1.5], [0.62, -1.55], [0.85, -1.9], [1.0, -2.1]]

func _shoved(k: float) -> Vector2:
	_flat = true
	_arms_idle(0.0, 0.0)
	var r := _body_row(_key_at(SHOVED, k), 1.0)
	if kind != "bow":
		_wrist = PI
		_w("weapon", _key_at(SHOVED_W, k)[0])
	return r

func _stagger(k: float) -> Vector2:
	_flat = true
	_arms_idle(0.0, 0.0)
	var r := _body_row(_key_at(STAGGER, k), 1.0)
	if kind != "bow":
		_wrist = PI
		_w("weapon", _key_at(STAGGER_W, k)[0])
	return r

## Knocked down by a skill in the middle of a fight (Yahya's reference):
## a white flash, thrown back through the air, a hard landing on the back
## with a bounce, a moment on the ground, then up through a kneel.
func _knock(k: float) -> Vector2:
	var keys := [
		[0.0] + IDLE_ROW,
		[0.08, -0.4, -0.45, -1.6, -0.4, -1.2, -0.5, -0.5, 0.5, 0.2, 0.6, -10.0, 6.0],
		[0.22, -1.1, -0.3, -2.4, -0.3, -2.0, -0.4, -1.6, 0.9, -1.2, 1.3, -30.0, 26.0],
		[0.34, -1.68, -0.1, -3.0, -0.2, -1.8, -0.3, -2.3, 0.6, -1.9, 0.9, -42.0, 4.0],
		[0.40, -1.58, 0.15, -4.9, -0.1, -1.0, -0.1, -1.9, 0.3, -1.6, 0.4, -46.0, 0.0],
		[0.47, -1.5, 0.0, -4.7, -0.2, -1.4, -0.2, -2.2, 0.6, -1.85, 0.7, -48.0, 6.0],
		[0.56, -1.6, 0.2, -5.0, -0.1, -1.0, -0.1, -1.7, 0.2, -1.6, 0.3, -49.0, 0.0],
		[0.70, -1.57, 0.18, -5.0, -0.1, -1.0, -0.1, -1.7, 0.25, -1.6, 0.3, -49.0, 0.0],
		[0.80, -0.55, 0.3, -5.68, -0.2, 0.7, -0.2, -1.4, 1.5, -1.3, 1.9, -46.0, 0.0],
		[0.90, 0.3, 0.1, -6.88, -0.9, -0.4, -0.8, -1.3, 1.4, 0.2, 1.5, -30.0, 0.0],
		[1.0] + IDLE_ROW,
	]
	_flat = true
	_quiet = true
	_arms_idle(0.0, 0.0)
	var back := smoothstep(0.9, 1.0, k)
	var r := _body_row(_key_at(keys, k), 1.0 - back)
	# sword and shield fly out of the hands, then come back as he rises
	var up := clampf((0.93 - k) / 0.13, 0.0, 1.0)
	if kind != "bow":
		_drop_item("weapon", (k - 0.05) / 0.45, -380.0, PI / 2.0 + 0.1, 1.0, 220.0, -2.0, 1.0 - up)
	_drop_item("shield", (k - 0.06) / 0.42, 190.0, 0.0, 0.42, 150.0, 1.0, 1.0 - up)
	if back < 0.5:
		_wt.erase("shield")
		# the blade flails behind, lies flat over the head, then swings
		# back round into the guard as the body rises
		var wk := [[0.0, -2.1], [0.08, -3.3], [0.22, -3.7], [0.40, -4.45], [0.70, -4.45], [0.80, -6.0], [0.90, -7.0], [1.0, -8.38]]
		_w("weapon", _key_at(wk, k)[0])
		_wrist = PI
	return r

## Defeat. Swords (Yahya's swordsman reference): staggers, drops to the
## knees as sword and shield fall away, sits back on the heels, then slumps
## forward face down. Other weapons: thrown back, the knees give, and the
## body falls flat on its back with a small bounce; the weapon flies loose.
func _die(k: float) -> Vector2:
	_flat = true
	_quiet = true
	_arms_idle(0.0, 0.0)
	_wt.erase("weapon")
	_wt.erase("shield")
	var keys: Array
	if kind == "sword":
		keys = [
			[0.0] + IDLE_ROW,
			[0.10, -0.3, -0.45, -1.0, -0.4, -0.9, -0.5, -0.35, 0.3, 0.3, 0.4, -8.0, 2.0],
			[0.30, 0.05, 0.3, 0.1, -0.3, 0.0, -0.3, -0.4, 1.85, -0.2, 1.7, -10.0, 0.0],
			[0.45, 0.25, 0.5, 0.15, -0.1, 0.05, -0.1, -1.2, 2.6, -1.1, 2.55, -10.0, 0.0],
			[0.62, 0.32, 0.62, 0.12, -0.1, 0.05, -0.1, -1.2, 2.6, -1.1, 2.55, -10.0, 0.0],
			[0.80, 1.15, 0.35, -0.6, -0.2, -0.4, -0.2, -0.4, 2.0, -0.3, 1.9, -4.0, 0.0],
			[0.90, 1.62, 0.0, -1.4, -0.1, -1.7, -0.1, 1.45, 0.15, 1.5, 0.1, 6.0, 3.0],
			[1.0, 1.57, 0.15, -1.5, -0.05, -1.75, -0.05, 1.5, 0.05, 1.55, 0.0, 6.0, 0.0],
		]
		_drop_item("weapon", (k - 0.2) / 0.35, 150.0, -PI / 2.0, 1.0, 60.0, 0.25)
		_drop_item("shield", (k - 0.24) / 0.35, -90.0, 0.0, 0.42, 50.0, -0.25)
	else:
		keys = [
			[0.0] + IDLE_ROW,
			[0.10, -0.35, -0.5, -1.4, -0.3, -1.0, -0.4, -0.4, 0.3, 0.3, 0.5, -8.0, 2.0],
			[0.28, -0.15, 0.35, 0.2, -0.2, 0.3, -0.2, -1.1, 1.6, -0.6, 1.7, -10.0, 0.0],
			[0.45, -0.7, 0.1, -0.6, -0.2, -0.3, -0.1, -1.3, 1.3, -1.0, 1.4, -14.0, 0.0],
			[0.62, -1.62, -0.05, 1.1, -0.1, -1.3, -0.1, -1.9, 0.9, -1.6, 1.0, -20.0, 0.0],
			[0.72, -1.5, 0.1, 1.3, -0.1, -1.4, 0.0, -2.1, 0.7, -1.8, 0.8, -21.0, 4.0],
			[0.85, -1.6, 0.25, 1.4, -0.05, -1.5, 0.0, -1.75, 0.35, -1.6, 0.3, -22.0, 0.0],
			[1.0, -1.58, 0.25, 1.4, -0.05, -1.5, 0.0, -1.72, 0.3, -1.6, 0.25, -22.0, 0.0],
		]
		if kind != "bow":
			_drop_item("weapon", (k - 0.06) / 0.55, -190.0, PI / 2.0 + 0.1, 1.0, 230.0, 2.0)
		_drop_item("shield", (k - 0.08) / 0.5, 120.0, 0.0, 0.42, 160.0, -1.0)
	return _body_row(_key_at(keys, k), 1.0)

## How heavy each thing is: heavy ones fly lower and shorter, spin slower
## and bounce less; light ones skip along the ground.
const WEIGHT := {"sword": 1.0, "spear": 1.3, "hammer": 2.3, "bow": 0.6, "potion": 0.5, "shield": 1.7}

## Wind over the duel ground (world x, -1..1), set per backdrop by the battle;
## it bends hair and capes and carries light things a little further.
static var wind := 0.15

var _fall_a := ""
var _fall_k := 0.0
var _fall_seed := 0.0

## A new fall picks a new throw (where things land, how they spin).
func _fall_roll(a: String, k: float) -> void:
	if a != _fall_a or k < _fall_k - 0.05:
		_fall_seed = randf() * 1000.0
	_fall_a = a
	_fall_k = k

func _facing() -> float:
	if outer_on:
		return signf(outer.x.x + 0.0001)
	if is_inside_tree():
		return signf(get_global_transform().x.x + 0.0001)
	return 1.0

## u 0..1 = in the hand .. at rest on the ground (the last part is bounces);
## hop = height of the throw (atlas px), turns = whole spins in the air,
## back 0..1 = picked up again (flies back to the hand).
func _drop_item(n: String, u: float, x: float, rot: float, squash: float, hop := 40.0, turns := 0.0, back := 0.0) -> void:
	if not parts.has(n) or u <= 0.0:
		return
	var wt: float = WEIGHT.get(n if n == "shield" else kind, 1.0)
	var h := absf(sin(_fall_seed * 12.9898 + n.length() * 78.233) * 43758.5453)
	var r1 := fmod(h, 1.0)
	var r2 := fmod(h * 7.31, 1.0)
	var r3 := fmod(h * 3.17, 1.0)
	x *= lerpf(0.85, 1.25, r1) / pow(wt, 0.3)
	x += wind * _facing() * 70.0 / wt
	hop *= lerpf(0.75, 1.3, r2) / pow(wt, 0.7)
	turns = roundf((turns + (r3 - 0.5)) / wt)   # whole turns: it still lands flat
	if n == "weapon" and r3 > 0.6:
		rot += PI              # lands pointing the other way
	rot += (r2 - 0.5) * 0.3
	var bounces := clampi(int(round(3.6 - 1.1 * wt)), 1, 3)
	var rest := clampf(0.42 / sqrt(wt), 0.15, 0.55)
	_drop[n] = [minf(1.0, u), x * size, rot, squash, hop, turns, bounces, rest, back]

## A dropped item leaves the hand, spins through the air, hits the ground,
## bounces a few times (lower each time, by its weight) and settles; a shield
## lies as a flattened disc.
func _place_drop(n: String, d: Array) -> void:
	if not parts.has(n):
		return
	var info: Dictionary = parts[n]
	var s: Sprite2D = info["spr"]
	var u: float = d[0]
	var H: float = float(d[4]) * size
	var nb: int = d[6]
	var rest: float = d[7]
	var start := s.position
	var srot := s.rotation
	const F := 0.58
	var a := minf(1.0, u / F)
	var ea := 1.0 - (1.0 - a) * (1.0 - a)
	var rot := lerp_angle(srot, float(d[2]), a) + TAU * float(d[5]) * a
	var sq := lerpf(1.0, float(d[3]), ea)
	var hop := sin(a * PI) * H
	var px := 0.82 * a
	if u > F:
		# the bounces: each lower and shorter than the last
		var b := (u - F) / (1.0 - F)
		var tot := 0.0
		for i in nb:
			tot += sqrt(pow(rest, i + 1))
		var acc := 0.0
		hop = 0.0
		for i in nb:
			var seg := sqrt(pow(rest, i + 1)) / tot
			if b <= acc + seg:
				var c := (b - acc) / seg
				var hh := H * pow(rest, i + 1)
				hop = sin(c * PI) * hh
				rot += sin(c * PI) * 0.5 * pow(rest, i + 1) * (1.0 if i % 2 == 0 else -1.0)
				break
			acc += seg
		px = 0.82 + 0.18 * b
	var sz: Vector2 = info["size"]
	var lo := -INF
	for c2 in [Vector2.ZERO, Vector2(sz.x, 0.0), Vector2(0.0, sz.y), sz]:
		lo = maxf(lo, ((c2 - info["pivot"]) * Vector2(1.0, sq)).rotated(rot).y)
	var to := Vector2(float(d[1]), -lo)
	var y := lerpf(start.y, to.y, ea) if u < F else to.y
	var pos := Vector2(lerpf(start.x, to.x, px), y - hop)
	var back: float = d[8]
	if back > 0.0:
		# picked up: from where it lies, back up into the hand
		var eb := back * back * (3.0 - 2.0 * back)
		pos = pos.lerp(start, eb) - Vector2(0.0, sin(back * PI) * H * 0.35)
		rot = lerp_angle(rot, srot, eb)
		sq = lerpf(sq, 1.0, eb)
	s.position = pos
	s.rotation = rot
	s.scale = Vector2(1.0, sq)

## Parry (the Guard): the blade comes up across the body (or the shield
## up to the face), takes the blow with a bright clang and a short skid
## back, holds, then lowers. k 0.15..0.4 is the impact. Returns dx.
func _parry(k: float) -> float:
	_arms_idle(0.0, 0.0)
	var up := smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.75, 1.0, k))
	var hit := 0.0
	if k > 0.15 and k < 0.5:
		hit = sin((k - 0.15) / 0.35 * PI)
	var tor := -0.03 - 0.07 * up - 0.12 * hit
	_a("torso", tor)
	_a("head", 0.02 + 0.06 * up - 0.12 * hit)
	_a("thigh_f", lerpf(-0.15, -0.38, up) - 0.1 * hit - tor)
	_a("shin_f", lerpf(0.12, 0.38, up) + 0.1 * hit)
	_a("thigh_b", lerpf(0.11, 0.32, up) + 0.05 * hit - tor)
	_a("shin_b", lerpf(0.05, 0.2, up) + 0.1 * hit)
	_a("cape", 0.1 + 0.3 * hit)
	var pt := ""
	if parts.has("shield"):
		# shield up to the face, weapon drawn back low and ready
		_a("uarm_b", lerpf(ang["uarm_b"], -1.25, up))
		_a("farm_b", lerpf(ang["farm_b"], -0.55, up))
		_w("shield", -0.2 * hit)
		pt = "shield"
	elif parts.has("weapon"):
		var w0: float = _wt.get("weapon", 0.0)
		var wg := PI + 0.25 + 0.35 * hit
		if kind == "spear" or kind == "hammer":
			wg = PI + 0.95 + 0.25 * hit       # haft across the body
		elif kind == "bow":
			wg = PI - 0.2 + 0.2 * hit
		_a("uarm_f", lerpf(ang["uarm_f"], -1.15 + 0.15 * hit - tor, up))
		_a("farm_f", lerpf(ang["farm_f"], -1.05 - 0.1 * hit, up))
		_w("weapon", lerp_angle(w0, wg, up))
		_wrist = 0.4
		if ang.has("uarm_b"):
			_a("uarm_b", lerpf(ang["uarm_b"], 0.1, up))
			_a("farm_b", lerpf(ang["farm_b"], -1.7, up))
		pt = "weapon"
	_quiet = true
	_clang = 0.0
	if k > 0.15 and k < 0.42:
		_clang = 1.0 - (k - 0.15) / 0.27
		_clang_part = pt
	return -12.0 * size * smoothstep(0.15, 0.3, k) * (1.0 - smoothstep(0.6, 1.0, k))

var _clang_part := ""

## The clang of a parried blow: a white-gold star, a ring and sparks.
func _draw_clang() -> void:
	_draw_dust()
	_draw_win_fx()
	if _clang <= 0.0 or not parts.has(_clang_part):
		return
	var info: Dictionary = parts[_clang_part]
	var s: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var p: Vector2
	if _clang_part == "shield":
		p = s.position + (sz * 0.5 - info["pivot"]).rotated(s.rotation) + Vector2(sz.x * 0.3, 0.0)
	else:
		var ln: float = sz.y - info["pivot"].y
		p = s.position + Vector2(-sin(s.rotation), cos(s.rotation)) * ln * 0.55
	_clang_pt = p
	var c := _clang
	var g := 1.0 - c
	var gold := Color(1.0, 0.84, 0.4, c)
	var white := Color(1.0, 1.0, 0.95, c)
	_clang_node.draw_circle(p, (10.0 + 50.0 * g) * size, Color(1.0, 0.9, 0.6, 0.25 * c))
	_clang_node.draw_arc(p, (18.0 + 60.0 * g) * size, 0.0, TAU, 24, gold, 4.0 * size * c + 1.0)
	for i in 8:
		var a := i * TAU / 8.0 + 0.2
		var ln2 := 70.0 if i % 2 == 0 else 40.0
		var d := Vector2(cos(a), sin(a))
		var q := PackedVector2Array([p + d * 6.0 * size, p + d.rotated(PI / 2.0) * 5.0 * size, p + d * ln2 * size * (0.5 + 0.8 * g), p + d.rotated(-PI / 2.0) * 5.0 * size])
		Smear.fan(_clang_node, q, PackedColorArray([white if i % 2 == 0 else gold]))
	for i in 10:
		var a2 := i * 2.39996 + 0.5
		var d2 := Vector2(cos(a2), sin(a2) * 0.8 - 0.3).normalized()
		var r0 := (30.0 + 110.0 * g) * size * (0.6 + 0.4 * float(i % 3) / 2.0)
		var a0: Vector2 = p + d2 * r0 + Vector2(0.0, 60.0 * g * g * size)
		_clang_node.draw_line(a0, a0 - d2 * 16.0 * size, Color(1.0, 0.75, 0.3, c), 3.0 * size)
	_clang_node.draw_circle(p, (14.0 * c + 3.0) * size, white)


# ---------------- hair, cape and cloth in motion ----------------
## Parts whose loose ends trail behind the motion: [weight starts (0 top ..
## 1 bottom of the part), full weight at, most it can move (part fraction),
## flutter].
const DYN := {
	"head": [0.6, 0.0, 0.13, 0.6, 1.0],     # hair (in locks), plume, bangs
	"cape": [0.0, 1.0, 0.32, 1.2, 0.0],
	"torso": [0.62, 1.0, 0.1, 0.8, 0.0],    # tunic hem, belt flaps
}
const FLOW_PAD := 24.0
## Seconds per pose call when set (previews render at a fixed step).
var dyn_dt := 0.0
var _sp := {}         # part -> [offset, velocity, last position]
var _last_ms := 0
var _last_g := Vector2.INF

static var _flow_shader: Shader

static func _flow() -> Shader:
	if _flow_shader == null:
		_flow_shader = Shader.new()
		_flow_shader.code = """
shader_type canvas_item;
// Cloth and hair in the wind (after Yahya's fabric/hair wind sheet): the
// wave starts small at the attached edge and grows, longer and wider, toward
// the free end; hair moves as separate locks; strong wind gives fast tight
// ripples, calm air slow wide ones.
uniform vec4 reg;          // the part's own rect, in texture UV
uniform vec2 flow;         // how far the loose end trails, in part sizes
uniform float amp = 0.0;   // ripple size at the free end
uniform float y0 = 0.0;    // attached edge
uniform float y1 = 1.0;    // free end
uniform float seed = 0.0;
uniform float locks = 0.0; // 1 = hair: locks out of step, bangs flow
uniform float wspd = 0.0;  // wind strength 0..1
varying vec4 vc;
void vertex() { vc = COLOR; }
void fragment() {
	vec2 r = (UV - reg.xy) / reg.zw;
	float d = clamp((r.y - y0) / (y1 - y0), 0.0, 1.0);
	float w = d * d * (3.0 - 2.0 * d);
	float lane = r.x * 3.0;
	float lp = locks * (sin(lane * 2.3 + seed) * 1.6 + sin(lane * 5.1) * 0.6);
	float ls = 1.0 + locks * 0.35 * sin(lane * 1.7 + seed * 0.5);
	float spd = (3.0 + 10.0 * wspd) * ls;
	float kk = 4.5 + 8.0 * wspd;
	float ph = pow(d, 0.65) * kk - TIME * spd + seed + lp;
	float a = amp * pow(d, 1.6);
	float wave = sin(ph) * a + sin(ph * 1.9 + 1.3) * a * 0.3;
	float bang = locks * smoothstep(0.6, 0.85, r.x) * smoothstep(0.12, 0.28, r.y) * (1.0 - smoothstep(0.42, 0.58, r.y));
	wave += bang * sin(TIME * spd * 0.8 + r.y * 9.0 + seed) * (amp * 0.35 + 0.003);
	vec2 sr = r - flow * (w + bang * 0.3) - vec2(wave, wave * 0.25);
	vec4 c = vec4(0.0);
	if (sr.x >= 0.0 && sr.y >= 0.0 && sr.x <= 1.0 && sr.y <= 1.0) {
		c = texture(TEXTURE, reg.xy + sr * reg.zw);
	}
	COLOR = c * vc;
}
"""
	return _flow_shader

## Grow the sprite past its part (so a trailing end has room) and give it
## the flow material.
func _flow_setup(s: Sprite2D, r: Rect2, pv: Vector2, d: Array, tex: Texture2D) -> void:
	var ts := Vector2(tex.get_width(), tex.get_height())
	s.region_rect = r.grow(FLOW_PAD)
	s.offset = -pv - Vector2(FLOW_PAD, FLOW_PAD)
	var m := ShaderMaterial.new()
	m.shader = _flow()
	m.set_shader_parameter("reg", Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y))
	m.set_shader_parameter("y0", float(d[0]))
	m.set_shader_parameter("y1", float(d[1]))
	m.set_shader_parameter("seed", randf() * TAU)
	m.set_shader_parameter("locks", float(d[4]))
	s.material = m

## Springs: each loose end is pushed against the way its part moves (and
## hangs toward the ground when the body lies down), overshoots and settles.
func _flow_tick() -> void:
	var now := Time.get_ticks_msec()
	var dt := dyn_dt
	if dt <= 0.0:
		dt = clampf((now - _last_ms) / 1000.0, 0.001, 0.1)
	_last_ms = now
	var gx := outer if outer_on else (get_global_transform() if is_inside_tree() else Transform2D.IDENTITY)
	var g := gx.origin
	var move := Vector2.ZERO
	if _last_g != Vector2.INF and is_inside_tree():
		move = gx.affine_inverse().basis_xform(g - _last_g)
	_last_g = g
	var basis_wind := Vector2(wind * _facing(), 0.0)
	for n in DYN:
		if not parts.has(n):
			continue
		var info: Dictionary = parts[n]
		var spr: Sprite2D = info["spr"]
		var m := spr.material as ShaderMaterial
		if m == null:
			continue
		var d: Array = DYN[n]
		var sz: Vector2 = info["size"]
		if not _sp.has(n):
			_sp[n] = [Vector2.ZERO, Vector2.ZERO, spr.position]
		var st: Array = _sp[n]
		var vel: Vector2 = (spr.position - st[2] + move) / dt + _push
		if vel.length() > 6000.0:
			vel = Vector2.ZERO          # a jump to a new pose, not motion
		st[2] = spr.position
		var lv := vel.rotated(-spr.rotation) / sz
		var down := Vector2(0.0, 1.0).rotated(-spr.rotation) - Vector2(0.0, 1.0)
		var mx: float = d[2]
		# wind in the part's own frame, with gusts
		var gust := 0.75 + 0.25 * sin(now * 0.0021 + n.length()) + 0.15 * sin(now * 0.0073)
		var wl := basis_wind.rotated(-spr.rotation) * gust
		var want := (-lv * 0.045 + down * 0.6 * mx + wl * 0.7 * mx).limit_length(mx)
		var off: Vector2 = st[0]
		var v: Vector2 = st[1]
		v += ((want - off) * 140.0 - v * 13.0) * dt
		off = (off + v * dt).limit_length(mx * 1.3)
		st[0] = off
		st[1] = v
		m.set_shader_parameter("flow", off)
		var ws := clampf(absf(wind) * gust, 0.0, 1.0)
		m.set_shader_parameter("wspd", ws)
		m.set_shader_parameter("amp", float(d[3]) * (0.01 + 0.08 * ws + 0.03 * clampf(lv.length() / 3.0, 0.0, 1.0)))


# ---------------- the slide ----------------
var _dust := 0.0     # slide dust 0..1, behind the front foot
## Motion the pose itself implies (rig px/s), for hair and cloth: a slide
## streams them back even where the unit is not really moving (previews).
var _push := Vector2.ZERO
var _dust_t := 0.0

## Slide (from Yahya's slide/roll/dash sheet), feet first the way it faces:
## one frame to prepare (drop low, already leaning back), a short loop
## almost lying on the ground (both elbows bent in, sword straight up, the
## left arm folded tighter; front leg straight along the ground, back leg
## folded flat, a small shudder), then two frames to recover: sit up over bent knees, then rise
## overshooting forward before the idle. Dust and speed streaks
## while it slides. Returns (dx, lift).
func _slide(k: float, time: float) -> Vector2:
	var keys := [
		[0.0] + IDLE_ROW,
		[0.10, -0.4, 0.25, -1.3, -0.6, 0.5, -0.2, -1.0, 1.3, -0.1, 1.7, 6.0, 0.0],
		[0.20, -1.2, 0.6, -1.25, -1.25, 0.15, -2.1, -1.5, 0.05, -1.25, 2.6, 12.0, 0.0],
		[0.60, -1.15, 0.55, -1.2, -1.3, 0.1, -2.15, -1.47, 0.08, -1.2, 2.6, 14.0, 0.0],
		[0.75, -0.25, 0.15, -1.0, -0.8, 0.4, -0.3, -1.35, 1.6, -0.9, 2.4, 10.0, 0.0],
		[0.88, 0.2, 0.0, -0.5, -1.0, 0.2, -0.5, -0.6, 0.8, 0.15, 0.5, 6.0, 0.0],
		[1.0] + IDLE_ROW,
	]
	_flat = true
	_quiet = true
	_arms_idle(0.0, 0.0)
	var v := _key_at(keys, k)
	var loop := smoothstep(0.12, 0.2, k) * (1.0 - smoothstep(0.6, 0.7, k))
	v[0] += sin(time * 55.0) * 0.025 * loop
	var r := _body_row(v, 1.0)
	# both elbows bent in, the sword held straight up (the left arm folds
	# tighter than the sword arm)
	var up := smoothstep(0.06, 0.2, k) * (1.0 - smoothstep(0.7, 0.9, k))
	if up > 0.0 and parts.has("weapon"):
		var w0: float = _wt.get("weapon", -2.1)
		_w("weapon", lerp_angle(w0, PI + 0.08, up))
		_wrist = lerpf(_wrist, 0.9, up)
	# the rush of air: hair streams back, the cape trails low behind, fast
	var rush := smoothstep(0.06, 0.18, k) * (1.0 - smoothstep(0.62, 0.85, k))
	_push = Vector2(2600.0 * rush * size, -300.0 * rush * size)
	if ang.has("cape"):
		_a("cape", lerpf(ang["cape"], 2.15 + 0.12 * sin(time * 38.0), rush))
	_dust = loop
	_dust_t = time
	return r

## Dust kicked up behind the front heel and speed streaks behind the body.
func _draw_dust() -> void:
	if _dust <= 0.0 or not parts.has("shin_f") or not parts.has("torso"):
		return
	var info: Dictionary = parts["shin_f"]
	var sh: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var heel: Vector2 = sh.position + Vector2(0.0, sz.y - pv.y).rotated(sh.rotation)
	heel.x = minf(heel.x, (parts["torso"]["spr"] as Sprite2D).position.x)   # from where the body rides the ground
	heel.y = 0.0
	for i in 9:
		var ph := fmod(_dust_t * 3.2 + i * 0.37, 1.0)
		var x := heel.x - ph * 170.0 * size - i * 6.0 * size
		var y := -ph * (30.0 + 12.0 * float(i % 3)) * size
		var rad := (10.0 + 26.0 * ph) * size
		_clang_node.draw_circle(Vector2(x, y), rad, Color(0.86, 0.8, 0.68, 0.45 * (1.0 - ph) * _dust))
	# grit thrown up by the slide
	for i in 7:
		var ph2 := fmod(_dust_t * 2.6 + i * 0.29, 1.0)
		var px := heel.x - ph2 * (120.0 + 30.0 * float(i % 3)) * size
		var py := -sin(ph2 * PI) * (40.0 + 15.0 * float(i % 2)) * size
		var gs := (5.0 + 2.0 * float(i % 3)) * size
		_clang_node.draw_rect(Rect2(Vector2(px, py) - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), Color(0.45, 0.36, 0.26, (1.0 - ph2) * _dust))
	var tor: Sprite2D = parts["torso"]["spr"]
	for j in 5:
		var y2 := tor.position.y - (20.0 + 26.0 * j) * size
		var ln := (90.0 + 50.0 * float((j * 7) % 3)) * size
		var x2 := tor.position.x - 70.0 * size - fmod(_dust_t * 900.0 + j * 41.0, 60.0) * size
		_clang_node.draw_line(Vector2(x2, y2), Vector2(x2 - ln, y2), Color(1, 1, 1, 0.28 * _dust), 4.0 * size)

# ---------------- front / back walk views (village) ----------------
## Seen from the front or the back, limbs cannot swing in the screen plane.
## A leg that steps is lifted by foreshortening: thigh and shin get shorter
## (the knee comes toward or away from the camera), the body bobs, the arms
## counter-swing a little and the weapon hangs at the side. 4 key frames
## like a classic 3/4 top-down walk: pass, left up, pass, right up.
const FB_FRAMES := 4
func _pose_fb(a: String, time: float) -> void:
	for n in ang:
		ang[n] = 0.0
	_wt.clear()
	_sy.clear()
	_drop.clear()
	var bob := 0.0
	var fwd_f := 0.0 # how far the weapon-side leg is lifted (0..1)
	var fwd_b := 0.0
	if a == "walk":
		var u := fposmod(time * 10.5 / TAU, 1.0)
		var fr := int(u * FB_FRAMES) % FB_FRAMES
		# frames 0 and 2 = passing, 1 = left leg up, 3 = right leg up
		match fr:
			1:
				fwd_b = 1.0
			3:
				fwd_f = 1.0
		bob = -6.0 if fr == 1 or fr == 3 else 0.0
	elif a == "cheer":
		bob = -absf(sin(time * 6.0)) * 12.0
	else:
		bob = -2.0 * (0.5 + 0.5 * sin(time * 2.4))
	var flip := -1.0 if view == "front" else 1.0
	# legs: the stepping one is shorter (foreshortened), the planted one straight
	_sy["thigh_f"] = 1.0 - 0.22 * fwd_f
	_sy["shin_f"] = 1.0 - 0.12 * fwd_f
	_sy["thigh_b"] = 1.0 - 0.22 * fwd_b
	_sy["shin_b"] = 1.0 - 0.12 * fwd_b
	# arms swing against the legs: the forward arm looks shorter, turns in a little
	var arm_f := fwd_b
	var arm_b := fwd_f
	_sy["uarm_f"] = 1.0 - 0.1 * arm_f
	_sy["farm_f"] = 1.0 - 0.14 * arm_f
	_sy["uarm_b"] = 1.0 - 0.1 * arm_b
	_sy["farm_b"] = 1.0 - 0.14 * arm_b
	_a("uarm_f", -flip * (0.1 - 0.05 * arm_f + 0.04 * arm_b))
	_a("uarm_b", flip * (0.1 - 0.05 * arm_b + 0.04 * arm_f))
	_a("farm_f", 0.0)
	_a("farm_b", 0.0)
	_a("head", 0.0)
	_a("cape", 0.0)
	_place_fb(bob)

func _place_fb(bob: float) -> void:
	var w := _solve(Vector2.ZERO)
	# stand on the straight (planted) legs at rest
	var low := ground
	w = _solve(Vector2(0.0, -low + bob))
	for n in order:
		var s: Sprite2D = parts[n]["spr"]
		s.position = w[n][0]
		s.rotation = w[n][1]
		s.scale = Vector2(1.0, float(_sy.get(n, 1.0))) * float(parts[n].get("zoom", 1.0))
	_flow_tick()


# ---------------- victory poses ----------------
## Each class wins in its own way (Yahya, Dec 12): the move plays once, then
## the last key is held, breathing. k = seconds since the win / WIN_T, so
## past 1 is the hold. Rows: [k] + a body row (torso, head, uarm_f, farm_f,
## uarm_b, farm_b, thigh_f, shin_f, thigh_b, shin_b, dx, lift; see
## _body_row) + the weapon's and the shield's world angles.
const WIN_T := 2.8
const WIN := {
	# Knight's Oath: the blade raised upright before the face in salute, then
	# swept down and planted point first, both hands resting on the pommel
	"knight": [
		[0.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0, -2.1, 0.0],
		[0.12, 0.05, 0.06, 0.15, -0.5, 0.2, -0.6, -0.2, 0.28, 0.16, 0.22, 0.0, 0.0, -0.8, 0.0],
		[0.30, -0.05, -0.1, -0.45, -2.05, -0.15, -2.0, -0.04, 0.02, 0.04, 0.02, 0.0, 0.0, -3.12, 0.0],
		[0.55, -0.05, -0.12, -0.45, -2.05, -0.15, -2.0, -0.04, 0.02, 0.04, 0.02, 0.0, 0.0, -3.12, 0.0],
		[0.70, 0.04, 0.02, -1.15, -0.3, 0.1, -0.8, -0.12, 0.12, 0.1, 0.06, 0.0, 0.0, -1.2, 0.0],
		[0.84, 0.03, 0.08, -0.4, -1.05, -0.35, -1.05, -0.14, 0.06, 0.14, 0.06, 0.0, 0.0, -0.02, 0.0],
		[1.0, 0.0, -0.06, -0.38, -1.08, -0.33, -1.08, -0.14, 0.06, 0.14, 0.06, 0.0, 0.0, -0.02, 0.0],
	],
	# Shield Clash: the sword beats twice on the shield, then a roar with the
	# blade raised high and the shield swung wide
	"infantry": [
		[0.0, -0.03, 0.02, -0.33, -1.0, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0, -2.1, 0.0],
		[0.10, -0.04, 0.0, -2.3, -0.7, -1.2, -0.5, -0.3, 0.25, 0.25, 0.2, 0.0, 0.0, -3.7, -0.1],
		[0.18, 0.08, 0.06, -1.25, -0.6, -1.2, -0.5, -0.3, 0.3, 0.25, 0.25, 0.0, 0.0, -1.7, -0.1],
		[0.28, -0.04, 0.0, -2.3, -0.7, -1.2, -0.5, -0.3, 0.25, 0.25, 0.2, 0.0, 0.0, -3.7, -0.1],
		[0.36, 0.08, 0.06, -1.25, -0.6, -1.2, -0.5, -0.3, 0.3, 0.25, 0.25, 0.0, 0.0, -1.7, -0.1],
		[0.48, 0.12, 0.1, -0.9, -0.5, -0.6, -0.6, -0.4, 0.6, 0.35, 0.5, 0.0, -2.0, -1.0, 0.0],
		[0.62, -0.1, -0.25, -2.95, -0.15, 0.6, -0.4, -0.45, 0.3, 0.4, 0.25, 0.0, 12.0, -3.05, 0.5],
		[0.76, -0.06, -0.2, -2.9, -0.15, 0.55, -0.4, -0.4, 0.35, 0.35, 0.3, 0.0, 0.0, -3.05, 0.5],
		[1.0, -0.05, -0.15, -2.85, -0.2, 0.5, -0.45, -0.35, 0.25, 0.3, 0.2, 0.0, 0.0, -3.05, 0.45],
	],
	# Banner Lift: the spear raised overhead in both hands and pumped twice,
	# then planted upright at the side, chin up
	"spears": [
		[0.0, -0.03, 0.02, -0.15, -1.25, -0.75, -0.9, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0, -1.42, 0.0],
		[0.12, 0.1, 0.1, -0.6, -1.2, -0.9, -0.9, -0.3, 0.5, 0.25, 0.45, 0.0, -1.5, -1.5, 0.0],
		[0.26, -0.06, -0.15, -2.75, -0.35, -2.95, -0.25, -0.2, 0.1, 0.15, 0.05, 0.0, 8.0, -1.57, 0.0],
		[0.36, 0.0, -0.05, -2.3, -0.6, -2.5, -0.5, -0.25, 0.35, 0.2, 0.3, 0.0, 0.0, -1.57, 0.0],
		[0.46, -0.06, -0.18, -2.8, -0.3, -3.0, -0.2, -0.2, 0.1, 0.15, 0.05, 0.0, 10.0, -1.57, 0.0],
		[0.58, 0.0, -0.05, -2.3, -0.6, -2.5, -0.5, -0.25, 0.35, 0.2, 0.3, 0.0, 0.0, -1.57, 0.0],
		[0.74, -0.03, -0.1, -0.7, -1.3, 0.3, -1.7, -0.1, 0.08, 0.1, 0.05, 0.0, 0.0, -3.14, 0.0],
		[1.0, -0.04, -0.12, -0.7, -1.3, 0.3, -1.7, -0.1, 0.06, 0.1, 0.04, 0.0, 0.0, -3.14, 0.0],
	],
	# Sky Arrow: an arrow loosed high into the sky (drawn by _win), then the
	# bow raised overhead while it bursts
	"shooters": [
		[0.0, 0.08, 0.04, -2.05, -0.1, -0.1, -2.45, -0.12, 0.15, 0.2, 0.06, 0.0, 0.0, -0.72, 0.0],
		[0.18, -0.04, -0.15, -2.9, -0.15, 0.35, -1.9, -0.25, 0.15, 0.25, 0.1, 0.0, 0.0, -1.55, 0.0],
		[1.0, -0.04, -0.15, -2.85, -0.18, 0.35, -1.9, -0.25, 0.15, 0.25, 0.1, 0.0, 0.0, -1.55, 0.0],
	],
	# Earthshaker: the hammer heaved overhead and slammed into the ground (a
	# quake ring and stones), then rested on the shoulder, fist on the hip
	"armored": [
		[0.0, -0.03, 0.02, -0.25, -1.15, 0.15, -0.35, -0.15, 0.12, 0.11, 0.05, 0.0, 0.0, -2.75, 0.0],
		[0.22, -0.12, -0.1, -2.95, -0.35, -2.85, -0.45, -0.4, 0.25, 0.4, 0.2, 0.0, 0.0, -3.9, 0.0],
		[0.32, 0.4, 0.15, -0.9, -0.1, -0.8, -0.2, -0.8, 0.95, 0.45, 0.6, 6.0, -6.0, -0.15, 0.0],
		[0.50, 0.38, 0.15, -0.88, -0.1, -0.78, -0.2, -0.78, 0.92, 0.45, 0.58, 6.0, -6.0, -0.15, 0.0],
		[0.72, -0.04, -0.12, -0.2, -2.4, 0.35, -1.9, -0.25, 0.12, 0.25, 0.08, 0.0, 0.0, -3.75, 0.0],
		[1.0, -0.05, -0.15, -0.2, -2.4, 0.35, -1.9, -0.25, 0.12, 0.25, 0.08, 0.0, 0.0, -3.75, 0.0],
	],
}
const SKY_K := 0.5        # shooters: the shot takes this much of the win
var _sky := -1.0          # the victory arrow's flight 0..1, -1 = none
var _quake := -1.0        # the hammer's quake 0..1, -1 = none
var _win_aim := Vector2.ZERO

func _win(cls: String, k: float, time: float) -> Vector2:
	var hold := clampf(k - 1.0, 0.0, 1.0)
	var kk := clampf(k, 0.0, 1.0)
	_quiet = true
	_wrist = PI
	if cls == "shooters" and kk < SKY_K:
		# the normal bow shot, aimed up at the sky
		var q := kk / SKY_K
		_bow_shot(q * 0.8)
		var up := -0.75 * smoothstep(0.0, 0.35, q)
		_a("torso", 0.1 * up)
		_a("uarm_f", ang["uarm_f"] + up)
		_a("uarm_b", ang["uarm_b"] + up)
		_w("weapon", float(_wt.get("weapon", 0.0)) + up)
		var aim := -1.6 + up - 0.1 * up
		_win_aim = Vector2(-sin(aim), cos(aim))
		var lk := SKY_K * LOOSE / 0.8
		if kk >= lk:
			_sky = (kk - lk) / (SKY_K - lk) * 0.5
		return Vector2(_dx, 0.0)
	var keys: Array = WIN[cls]
	if cls == "shooters":
		kk = (kk - SKY_K) / (1.0 - SKY_K)
		_sky = 0.5 + 0.5 * kk if kk < 1.0 else -1.0
	var v := _key_at(keys, kk)
	# the hold breathes, the cape stirs
	v[0] += 0.015 * sin(time * 2.4) * hold
	v[1] += 0.02 * sin(time * 2.4 - 0.6) * hold
	var r := _body_row(v.slice(0, 12), 1.0)
	_w("weapon", v[12])
	if parts.has("shield"):
		_w("shield", v[13])
	if ang.has("cape"):
		_a("cape", ang["cape"] + 0.06 * sin(time * 1.7))
	match cls:
		"infantry":
			# the clang of each beat on the shield
			for c0 in [0.18, 0.36]:
				if kk >= c0 and kk < c0 + 0.08:
					_clang = 1.0 - (kk - c0) / 0.08
					_clang_part = "shield"
		"armored":
			if kk >= 0.32 and kk < 0.7:
				_quake = (kk - 0.32) / 0.38
	return r

## The victory's own effects: the arrow climbing into the sky and its burst,
## the hammer's quake ring and flying stones.
func _draw_win_fx() -> void:
	_draw_coins()
	if _emo_id != "":
		_draw_emote_fx()
	if _sky >= 0.0 and parts.has("weapon"):
		var s: Sprite2D = parts["weapon"]["spr"]
		var top := s.position + _win_aim * 300.0 * size
		if _sky < 0.5:
			var f := _sky / 0.5
			var head := s.position.lerp(top, f)
			var tail := s.position.lerp(top, maxf(0.0, f - 0.25))
			_clang_node.draw_line(tail, head, Color(1.0, 0.95, 0.75, 0.7), 5.0 * size)
			_clang_node.draw_line(head - _win_aim * 18.0 * size, head, Color(1, 1, 1, 0.95), 4.0 * size)
		else:
			# a gold star bursts where the arrow tops out
			var g := (_sky - 0.5) / 0.5
			var c := 1.0 - g
			var gold := Color(1.0, 0.84, 0.4, c)
			_clang_node.draw_circle(top, (8.0 + 30.0 * g) * size, Color(1.0, 0.95, 0.7, 0.4 * c))
			_clang_node.draw_arc(top, (14.0 + 70.0 * g) * size, 0.0, TAU, 28, gold, 3.0 * size * c + 1.0)
			for i in 12:
				var a := i * TAU / 12.0
				var d := Vector2(cos(a), sin(a))
				var p := top + d * (20.0 + 90.0 * g) * size + Vector2(0.0, 50.0 * g * g * size)
				_clang_node.draw_circle(p, (4.0 * c + 1.0) * size, Color(1.0, 0.9 if i % 2 == 0 else 0.7, 0.45, c))
	if _quake >= 0.0 and parts.has("weapon"):
		var s2: Sprite2D = parts["weapon"]["spr"]
		var info: Dictionary = parts["weapon"]
		var ln: float = float(info["size"].y) - float(info["pivot"].y)
		var hit := s2.position + Vector2(-sin(s2.rotation), cos(s2.rotation)) * ln * 0.9
		var g2 := _quake
		var c2 := 1.0 - g2
		var gy := 0.0
		for j in 2:
			var rr := (30.0 + 220.0 * clampf(g2 * 1.4 - j * 0.3, 0.0, 1.0)) * size
			_clang_node.draw_arc(Vector2(hit.x, gy), rr, PI, TAU, 32, Color(0.95, 0.82, 0.55, 0.7 * c2), (5.0 - 2.0 * j) * size)
		_clang_node.draw_circle(Vector2(hit.x, gy - 10.0 * size), (20.0 + 60.0 * g2) * size, Color(0.86, 0.8, 0.68, 0.4 * c2))
		for i in 9:
			var a2 := PI + 0.25 + i * (PI - 0.5) / 8.0
			var d2 := Vector2(cos(a2), sin(a2))
			var sp := (80.0 + 40.0 * float(i % 3)) * size
			var p2 := Vector2(hit.x, gy) + d2 * sp * g2 * 1.6 + Vector2(0.0, 260.0 * g2 * g2 * size)
			var gs := (7.0 + 3.0 * float(i % 2)) * size
			_clang_node.draw_rect(Rect2(p2 - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), Color(0.45, 0.36, 0.26, c2))


# ---------------- collectible victory emotes ----------------
## Original victory emotes won as daily / level rewards (Yahya, Dec 13; ideas
## from his emote sheet, made our own). The weapon is stuck in the ground
## ahead (STUCK) so both hands are free. k loops 0..1 over EMOTE_T seconds.
## Rows: [k] + a body row without dx (torso, head, uarm_f, farm_f, uarm_b,
## farm_b, thigh_f, shin_f, thigh_b, shin_b, lift; see _body_row).
const EMOTE_T := {"shrug": 2.2, "flex": 2.0, "coins": 2.6, "dust": 2.4, "herald": 2.4,
	"minstrel": 2.4, "taunt": 2.4, "banner": 2.6, "drum": 2.6, "dragon": 3.0}
const EMOTES := {
	# Shrug of Kings: open palms up, shoulders raised, laughing (Yahya: open
	# fingers and a laugh); the shoulders shake with the laugh
	"shrug": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.15, -0.1, -0.3, 0.05, -2.2, 0.2, -2.1, -0.12, 0.08, 0.12, 0.05, 4.0],
		[0.22, -0.14, -0.42, 0.08, -2.3, 0.24, -2.2, -0.12, 0.08, 0.12, 0.05, 7.0],
		[0.28, -0.08, -0.26, 0.04, -2.15, 0.2, -2.05, -0.12, 0.08, 0.12, 0.05, 3.0],
		[0.34, -0.14, -0.42, 0.08, -2.3, 0.24, -2.2, -0.12, 0.08, 0.12, 0.05, 7.0],
		[0.4, -0.08, -0.26, 0.04, -2.15, 0.2, -2.05, -0.12, 0.08, 0.12, 0.05, 3.0],
		[0.46, -0.14, -0.42, 0.08, -2.3, 0.24, -2.2, -0.12, 0.08, 0.12, 0.05, 7.0],
		[0.52, -0.08, -0.26, 0.04, -2.15, 0.2, -2.05, -0.12, 0.08, 0.12, 0.05, 3.0],
		[0.6, -0.1, -0.3, 0.05, -2.2, 0.2, -2.1, -0.12, 0.08, 0.12, 0.05, 4.0],
		[0.74, -0.03, 0.05, -0.1, -0.6, 0.15, -0.5, -0.15, 0.12, 0.11, 0.05, 0.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Iron Flex: the near arm curls up, fist on the hip, chest out, twice
	"flex": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.15, -0.12, -0.15, -1.6, -2.4, 0.4, -1.9, -0.25, 0.1, 0.2, 0.05, 0.0],
		[0.3, -0.08, -0.1, -1.45, -1.8, 0.4, -1.9, -0.25, 0.15, 0.2, 0.1, 0.0],
		[0.45, -0.15, -0.2, -1.65, -2.55, 0.4, -1.9, -0.25, 0.1, 0.2, 0.05, 2.0],
		[0.8, -0.14, -0.18, -1.62, -2.5, 0.4, -1.9, -0.25, 0.1, 0.2, 0.05, 2.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Coin Shower: a hand to the purse, then gold thrown high three times
	"coins": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.4, -1.9, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.1, 0.08, 0.12, 0.3, -1.5, 0.4, -1.9, -0.2, 0.2, 0.15, 0.1, 0.0],
		[0.2, -0.1, -0.2, -2.9, -0.2, 0.4, -1.9, -0.2, 0.05, 0.15, 0.05, 4.0],
		[0.3, 0.08, 0.12, 0.3, -1.5, 0.4, -1.9, -0.2, 0.2, 0.15, 0.1, 0.0],
		[0.4, -0.1, -0.2, -2.9, -0.2, 0.4, -1.9, -0.2, 0.05, 0.15, 0.05, 4.0],
		[0.5, 0.08, 0.12, 0.3, -1.5, 0.4, -1.9, -0.2, 0.2, 0.15, 0.1, 0.0],
		[0.6, -0.12, -0.25, -3.0, -0.15, 0.4, -1.9, -0.2, 0.05, 0.15, 0.05, 6.0],
		[0.9, -0.06, -0.2, -2.6, -0.4, 0.4, -1.9, -0.18, 0.1, 0.13, 0.05, 0.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.4, -1.9, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Dust Off (Yahya): a dip, the arm folds, open hand high on the chest, one
	# wipe down to the waist leaning into it, a flick with a little hop, then
	# chest out with the other fist on the hip
	"dust": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.08, 0.08, 0.1, -0.2, -1.6, 0.25, -0.6, -0.2, 0.25, 0.18, 0.2, -3.0],
		[0.17, 0.0, 0.16, -0.45, -2.75, 0.2, -0.5, -0.15, 0.12, 0.11, 0.05, 1.0],
		[0.3, -0.02, 0.2, -0.42, -2.8, 0.2, -0.5, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.36, 0.06, 0.22, -0.38, -2.6, 0.28, -0.6, -0.2, 0.2, 0.16, 0.15, -1.5],
		[0.52, 0.12, 0.26, 0.12, -1.8, 0.35, -0.7, -0.28, 0.22, 0.2, 0.15, -1.5],
		[0.6, -0.04, -0.1, -0.5, -0.4, 0.3, -0.6, -0.18, 0.1, 0.12, 0.05, 4.0],
		[0.66, -0.06, -0.15, -0.3, -0.4, 0.4, -1.2, -0.2, 0.2, 0.15, 0.15, -1.0],
		[0.76, -0.15, -0.28, 0.05, -0.35, 0.5, -2.0, -0.18, 0.1, 0.14, 0.05, 1.0],
		[0.9, -0.13, -0.24, 0.0, -0.4, 0.5, -2.0, -0.16, 0.1, 0.13, 0.05, 0.5],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Herald's Point: point at the fallen foe, hand on hip, then at the sky
	"herald": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.15, 0.06, 0.1, -1.35, -0.05, 0.5, -2.0, -0.42, 0.15, 0.22, 0.05, 0.0],
		[0.45, 0.07, 0.12, -1.3, -0.05, 0.5, -2.0, -0.42, 0.15, 0.22, 0.05, 0.0],
		[0.6, -0.12, -0.32, -2.75, -0.1, 0.5, -2.0, -0.35, 0.12, 0.2, 0.05, 2.0],
		[0.85, -0.12, -0.3, -2.7, -0.1, 0.5, -2.0, -0.35, 0.12, 0.2, 0.05, 2.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Minstrel Step: knee lifts left and right with swinging arms, a flourish
	"minstrel": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.12, -0.08, -0.05, -0.8, -1.4, 0.5, -1.6, -1.2, 1.4, 0.15, 0.05, 4.0],
		[0.24, -0.02, 0.05, -0.2, -1.0, 0.2, -1.0, -0.15, 0.1, 0.12, 0.05, 0.0],
		[0.36, 0.04, 0.08, 0.45, -1.2, -0.7, -1.4, -0.05, 0.05, -0.9, 1.4, 4.0],
		[0.48, -0.02, 0.05, -0.2, -1.0, 0.2, -1.0, -0.15, 0.1, 0.12, 0.05, 0.0],
		[0.6, -0.08, -0.05, -0.8, -1.4, 0.5, -1.6, -1.2, 1.4, 0.15, 0.05, 4.0],
		[0.72, -0.02, 0.05, -0.2, -1.0, 0.2, -1.0, -0.15, 0.1, 0.12, 0.05, 0.0],
		[0.86, -0.12, -0.25, -2.5, -0.6, 0.6, -0.5, -0.35, 0.1, 0.3, 0.05, 2.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Arena Taunt: both hands beckon the crowd three times, knee up, stamp
	"taunt": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.12, -0.1, -0.1, -1.7, -0.25, -1.5, -0.3, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.22, -0.12, -0.12, -1.6, -1.9, -1.4, -1.9, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.32, -0.1, -0.1, -1.7, -0.25, -1.5, -0.3, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.42, -0.12, -0.12, -1.6, -1.9, -1.4, -1.9, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.52, -0.1, -0.1, -1.7, -0.25, -1.5, -0.3, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.62, -0.12, -0.12, -1.6, -1.9, -1.4, -1.9, -0.3, 0.1, 0.2, 0.05, 0.0],
		[0.72, -0.08, -0.05, -2.2, -0.6, -2.0, -0.6, -0.8, 0.9, 0.15, 0.05, 4.0],
		[0.8, -0.05, 0.05, -2.4, -0.4, -2.2, -0.4, -0.3, 0.1, 0.18, 0.05, 0.0],
		[0.92, -0.14, -0.2, -2.5, -0.3, -2.3, -0.3, -0.3, 0.1, 0.18, 0.05, 0.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Banner Wave: both hands on the pole (top hand high, low hand at the
	# chest), raised, swept forward and back twice, then held up proud
	"banner": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.12, 0.06, 0.06, -1.2, -0.7, -0.4, -1.1, -0.25, 0.25, 0.2, 0.2, -2.0],
		[0.24, -0.08, -0.15, -2.7, -0.15, -0.75, -1.3, -0.3, 0.1, 0.25, 0.05, 2.0],
		[0.36, 0.02, -0.05, -2.2, -0.35, -0.6, -1.2, -0.32, 0.14, 0.24, 0.08, 0.0],
		[0.48, -0.18, -0.12, -2.8, 0.05, -0.85, -1.35, -0.28, 0.08, 0.26, 0.04, 1.0],
		[0.6, 0.02, -0.05, -2.2, -0.35, -0.6, -1.2, -0.32, 0.14, 0.24, 0.08, 0.0],
		[0.72, -0.18, -0.12, -2.8, 0.05, -0.85, -1.35, -0.28, 0.08, 0.26, 0.04, 1.0],
		[0.84, -0.1, -0.2, -2.75, -0.12, -0.75, -1.3, -0.3, 0.1, 0.25, 0.05, 1.5],
		[0.92, -0.1, -0.2, -2.75, -0.12, -0.75, -1.3, -0.3, 0.1, 0.25, 0.05, 1.5],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# War Drum: a drum at the belt, struck left-right-left-right, then BOOM
	"drum": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.1, 0.02, 0.1, -0.7, -2.2, -0.3, -1.2, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.15, 0.04, 0.12, -0.55, -1.25, -0.6, -2.0, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.175, 0.04, 0.12, -0.55, -1.25, -0.6, -2.0, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.3, 0.04, 0.12, -0.7, -2.2, -0.5, -1.25, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.325, 0.04, 0.12, -0.7, -2.2, -0.5, -1.25, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.45, 0.04, 0.12, -0.55, -1.25, -0.6, -2.0, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.475, 0.04, 0.12, -0.55, -1.25, -0.6, -2.0, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.6, 0.04, 0.12, -0.7, -2.2, -0.5, -1.25, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.625, 0.04, 0.12, -0.7, -2.2, -0.5, -1.25, -0.25, 0.2, 0.2, 0.1, 0.0],
		[0.7, -0.15, -0.25, -2.4, -1.2, -2.2, -1.2, -0.3, 0.2, 0.2, 0.1, 3.0],
		[0.76, 0.08, 0.15, -0.55, -1.25, -0.62, -1.04, -0.35, 0.35, 0.25, 0.25, -2.0],
		[0.785, 0.08, 0.15, -0.55, -1.25, -0.62, -1.04, -0.35, 0.35, 0.25, 0.25, -2.0],
		[0.9, 0.04, 0.05, -0.8, -1.2, -0.4, -1.2, -0.25, 0.2, 0.2, 0.1, 0.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
	# Dragon Roar: crouch, rise with arms flung wide and roar at the sky while a
	# dragon's shadow spreads its wings behind
	"dragon": [
		[0.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
		[0.2, 0.25, 0.2, 0.35, -1.8, 0.4, -1.9, -0.7, 1.1, 0.1, 0.9, -6.0],
		[0.34, -0.28, -0.5, -2.2, -0.3, 2.55, 0.1, -0.35, 0.15, 0.3, 0.1, 2.0],
		[0.6, -0.3, -0.52, -2.25, -0.35, 2.6, 0.12, -0.35, 0.15, 0.3, 0.1, 2.0],
		[0.85, -0.28, -0.48, -2.2, -0.3, 2.55, 0.1, -0.35, 0.15, 0.3, 0.1, 2.0],
		[1.0, -0.03, 0.02, -0.1, -0.5, 0.15, -0.4, -0.15, 0.12, 0.11, 0.05, 0.0],
	],
}
const EMOTE_THROWS := {"coins": [0.19, 0.39, 0.59]}
## While an emote plays the weapon stands stuck in the ground in front of the
## hero, freeing both hands: [rotation, how far past the grip it sinks (0..1
## of the blade side), x ahead of the feet (atlas px)].
const STUCK := {
	"sword": [0.12, 0.72, 70.0],
	"spear": [PI - 0.08, 0.0, 70.0],
	"hammer": [0.15, 0.95, 75.0],
	"bow": [0.3, 1.0, 75.0],
}
var _stuck := false
var _emo_id := ""     # emote playing now ("" = none): props and effects
var _emo_k := 0.0
var _emo_T := 2.0
var _dust_pts: Array = []   # Dust Off: [k, pos] puffs left along the wipe
var _dust_k := 0.0
var _coin_on := false
var _coin_throws: Array = []   # [time thrown, hand pos, seed]
var _coin_t := 0.0
var _coin_pend := false
var _coin_k := -1.0
var _coin_prev := 0.0      # _coin_t at the last draw (landing sounds)
var _clink_at := -9.0
var _sing_at := -99.0

func _emote(id: String, k: float, time: float) -> Vector2:
	var T: float = EMOTE_T.get(id, 2.0)
	var kk := fposmod(time / T, 1.0) if k < 0.0 else fposmod(k, 1.0)
	_quiet = true
	_wrist = PI
	var v: PackedFloat32Array = _key_at(EMOTES[id], kk)
	var row := PackedFloat32Array([v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9], 0.0, v[10]])
	var r := _body_row(row, 1.0)
	_stuck = parts.has("weapon")
	if parts.has("shield"):
		_w("shield", 0.0)
	if ang.has("cape"):
		_a("cape", ang["cape"] + 0.06 * sin(time * 1.7))
	_emo_id = id
	_emo_k = kk
	_emo_T = T
	if (id == "shrug" and kk > 0.08 and kk < 0.72) or (id == "dust" and kk > 0.1 and kk < 0.6) \
			or (id == "herald" and kk > 0.1 and kk < 0.52) \
			or (id == "coins" and _coin_open(kk)):
		_palms(true)
	# coins leave the hand at each throw (drawn by _draw_coins)
	if id == "drum" and _drum_fit.is_empty():
		_fit_drum()
		_body_row(row, 1.0)
	# Minstrel Step: the bard's song (Higgsfield) starts with the dance and
	# again on the next loop that begins after it has ended
	if id == "minstrel" and kk < 0.1 and (time - _sing_at > 5.4 or time < _sing_at):
		_sing_at = time
		_sfx("sing")
	_coin_on = id == "coins"
	_coin_t = time
	if _coin_on:
		for th in EMOTE_THROWS["coins"]:
			if _coin_k >= 0.0 and _coin_k < float(th) and kk >= float(th):
				_coin_pend = true
		_coin_k = kk
	return r

## Coin Shower: the hand is open from each release until it reaches back for
## the next handful (and stays open after the last throw).
func _coin_open(kk: float) -> bool:
	return (kk > 0.185 and kk < 0.27) or (kk > 0.385 and kk < 0.47) or (kk > 0.585 and kk < 0.9)

func _hand_b() -> Vector2:
	if not parts.has("farm_f"):
		return Vector2.ZERO
	var s: Sprite2D = parts["farm_f"]["spr"]
	var info: Dictionary = parts["farm_f"]
	var ln: float = float(info["size"].y) - float(info["pivot"].y)
	return s.position + Vector2(-sin(s.rotation), cos(s.rotation)) * ln * 0.9

func _draw_coins() -> void:
	if _coin_pend:
		_coin_pend = false
		_coin_throws.append([_coin_t, _hand_b(), randi() % 1000])
		_sfx("coin_toss")
	if _coin_prev > _coin_t:   # the pose restarted
		_coin_prev = _coin_t
	var lands := 0
	# landed coins stay on the ground for the rest of the scene (Yahya);
	# clear_coins() takes them away once the reward page is up
	_coin_throws = _coin_throws.filter(func(c): return _coin_t >= float(c[0]))
	if _coin_throws.size() > 6:
		_coin_throws = _coin_throws.slice(_coin_throws.size() - 6)
	var g := 3600.0 * size   # fall acceleration (y grows downward, ground = y 0)
	var ch := 28.0 * size    # coin height
	for c in _coin_throws:
		var dt := _coin_t - float(c[0])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(c[2])
		for i in 12:
			var a := -PI * 0.5 + rng.randf_range(-0.7, 0.9)
			var sp := rng.randf_range(620.0, 980.0) * size
			var v := Vector2(cos(a), sin(a)) * sp
			var h0: Vector2 = c[1]
			# when the coin's rim reaches the ground
			var y0 := h0.y + ch * 0.5
			var tl := (-v.y + sqrt(maxf(0.0, v.y * v.y - 2.0 * g * y0))) / g
			if dt < tl:
				var p := h0 + v * dt + Vector2(0.0, 0.5 * g * dt * dt)
				_coin_frame(_clang_node, p, ch, int(dt * 16.0 + i * 1.7) % 6)
				continue
			if _coin_prev < float(c[0]) + tl:
				lands += 1
			_coin_land(h0 + v * tl + Vector2(0.0, 0.5 * g * tl * tl), v.x, dt - tl, ch, g, i)
	# one clink per landing, spaced so a shower rings instead of buzzing
	if lands > 0 and _coin_t - _clink_at > 0.045:
		_clink_at = _coin_t
		_sfx("coin_clink")
	_coin_prev = _coin_t

## Play a game sound when the Sfx autoload is there (previews run without it).
func _sfx(n: String) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s != null:
		s.call("play", n)

## Take the landed coins away (call when the reward page opens).
func clear_coins() -> void:
	_coin_throws.clear()
	_crack_on = false
	if _clang_node != null:
		_clang_node.queue_redraw()

## A coin after it hits the ground: impact sparks and dust, one small bounce,
## a wobble as it settles flat, then it stays there.
func _coin_land(at: Vector2, vx: float, q: float, ch: float, g: float, i: int) -> void:
	var ci := _clang_node
	var gy := 0.0
	# 1) impact: white flash star + dust puffs + gold sparks
	if q < 0.28:
		var e := q / 0.28
		var star := (1.0 - e) * ch * 0.6
		var sc := Color(1.0, 0.97, 0.75, 1.0 - e)
		ci.draw_line(Vector2(at.x - star, gy - ch * 0.15), Vector2(at.x + star, gy - ch * 0.15), sc, 2.0 * size)
		ci.draw_line(Vector2(at.x, gy - ch * 0.15 - star * 0.7), Vector2(at.x, gy - ch * 0.15 + star * 0.4), sc, 2.0 * size)
		for k in 3:
			var dx := (float(k) - 1.0) * ch * 0.55 * (0.4 + e)
			ci.draw_circle(Vector2(at.x + dx, gy - ch * 0.12 - e * ch * 0.25), ch * (0.12 + 0.18 * e), Color(0.78, 0.68, 0.52, 0.55 * (1.0 - e)))
		for k in 4:
			var sa := -PI * 0.5 + (float(k) - 1.5) * 0.55
			var sp := Vector2(cos(sa), sin(sa)) * ch * 2.6 * e
			var pp := Vector2(at.x, gy - ch * 0.2) + sp + Vector2(0.0, 0.5 * g * 0.15 * (q * q) * 4.0)
			ci.draw_rect(Rect2(pp - Vector2(1.5, 1.5) * size, Vector2(3.0, 3.0) * size), Color(1.0, 0.85, 0.3, 1.0 - e))
	# 2) one small bounce, still spinning
	var bt := 0.22
	var x := at.x + vx * 0.12 * minf(q, bt)
	if q < bt:
		var up := ch * 0.9 * 4.0 * (q / bt) * (1.0 - q / bt)
		_coin_frame(ci, Vector2(x, gy - ch * 0.5 - up), ch, int(q * 22.0 + i) % 6)
		return
	# 3) settle: the coin tips over and wobbles flat, a glint, then fades
	var r := q - bt
	var tip := smoothstep(0.0, 0.18, r)
	var wob := 1.0 + sin(r * 40.0) * 0.12 * maxf(0.0, 1.0 - r / 0.4)
	var hh := lerpf(ch, ch * 0.32, tip) * wob
	var fade := 1.0
	var w := ch / 37.0 * 40.0
	ci.draw_texture_rect_region(COIN_TEX, Rect2(Vector2(x - w * 0.5, gy - hh), Vector2(w, hh)), Rect2(0, 0, 40, 40), Color(1, 1, 1, fade))
	if r > 0.3 and r < 0.6:
		var gl := sin((r - 0.3) / 0.3 * PI)
		var gp := Vector2(x - w * 0.15, gy - hh * 0.7)
		ci.draw_line(gp - Vector2(ch * 0.25 * gl, 0), gp + Vector2(ch * 0.25 * gl, 0), Color(1, 1, 1, gl * fade), 2.0 * size)
		ci.draw_line(gp - Vector2(0, ch * 0.25 * gl), gp + Vector2(0, ch * 0.25 * gl), Color(1, 1, 1, gl * fade), 2.0 * size)

## Yahya's Gemini coin (assets/art/fx/coin_spin.png, 4 frames of 40 px):
## front, turned, edge, back. Spin order ping-pongs 0 1 2 3 2 1.
const DRAGON_TEX := preload("res://assets/art/fx/dragon_spirit.png")
const ROAR_TEX := preload("res://assets/art/fx/roar_arcs.png")
const EMBER_TEX := preload("res://assets/art/fx/embers.png")
const NOTES_TEX := preload("res://assets/art/fx/music_notes.png")
const TWINKLE_TEX := preload("res://assets/art/fx/twinkle.png")
const DUST_TEX := preload("res://assets/art/fx/step_dust.png")
const STOMP_TEX := preload("res://assets/art/fx/stomp_dust.png")
const RING_TEX := preload("res://assets/art/fx/shock_ring.png")
const CRACK_TEX := preload("res://assets/art/fx/ground_crack.png")
var _crack_on := false
var _crack_x := 0.0
const DRUM_TEX := preload("res://assets/art/fx/war_drum.png")
const BANNER_TEX := preload("res://assets/art/fx/banner_cloth.png")
const COIN_TEX := preload("res://assets/art/fx/coin_spin.png")
const COIN_SPIN := [0, 1, 2, 3, 2, 1]

static func _coin_frame(ci: CanvasItem, p: Vector2, h: float, fr: int) -> void:
	var f: int = COIN_SPIN[fr % COIN_SPIN.size()]
	var w := h / 37.0 * 40.0
	ci.draw_texture_rect_region(COIN_TEX, Rect2(p - Vector2(w, w) * 0.5, Vector2(w, w)), Rect2(f * 40, 0, 40, 40))

## The weapon stuck in the ground ahead of the feet (ground = y 0).
func _place_stuck() -> void:
	var info: Dictionary = parts["weapon"]
	var s: Sprite2D = info["spr"]
	var st: Array = STUCK.get(kind, STUCK["sword"])
	var r: float = st[0]
	var pv: Vector2 = info["pivot"]
	var sz: Vector2 = info["size"]
	# distance from the grip to the end that touches the ground
	var down := (sz.y - pv.y) * float(st[1]) if absf(wrapf(r, -PI, PI)) < PI * 0.5 else pv.y
	s.rotation = r
	s.position = Vector2(float(st[2]) * size, -down * absf(cos(r)))
	# a pose starts by driving the weapon down into the ground
	var age := _emo_k * _emo_T if _emo_id != "" else 1.0
	if age < PLANT_T:
		var f := age / PLANT_T
		s.position.y -= (1.0 - f * f) * height * size * 0.45
	_clip_ground(s)

## Banner Wave / War Drum: the shield is set down on its rim, leaning beside the planted
## sword, so both hands can hold the pole; it is picked up again at the end.
func _shield_aside() -> void:
	if not parts.has("shield"):
		return
	var info: Dictionary = parts["shield"]
	var s: Sprite2D = info["spr"]
	var sz: Vector2 = info["size"]
	var pv: Vector2 = info["pivot"]
	var f := smoothstep(0.03, 0.13, _emo_k) * (1.0 - smoothstep(0.9, 0.99, _emo_k))
	if f <= 0.0:
		return
	var rot := 0.22
	var c := (sz * 0.5 - pv).rotated(rot)
	var ground_pos := Vector2((float(STUCK["sword"][2]) + 26.0) * size, -(c.y + sz.y * 0.5 * cos(rot)))
	# a little hop as it is set down
	ground_pos.y -= sin(clampf((_emo_k - 0.03) / 0.1, 0.0, 1.0) * PI) * 4.0 * size
	s.position = s.position.lerp(ground_pos, f)
	s.rotation = lerp_angle(s.rotation, rot, f)

## Minstrel Step (Yahya): the shield is slung on the back, turned over and
## drawn behind the body, so it does not hang off the dancing arm.
var _shield_idx := -1
func _shield_back(on: bool) -> void:
	if not parts.has("shield"):
		return
	var s: Sprite2D = parts["shield"]["spr"]
	if on and _shield_idx < 0:
		_shield_idx = s.get_index()
		move_child(s, (parts["torso"]["spr"] as Node).get_index())
	elif not on and _shield_idx >= 0:
		move_child(s, _shield_idx)
		_shield_idx = -1
	if not on:
		return
	var sz: Vector2 = parts["shield"]["size"]
	var pv: Vector2 = parts["shield"]["pivot"]
	var tz: Vector2 = parts["torso"]["size"]
	var ts: Sprite2D = parts["torso"]["spr"]
	var target := _part_pt("torso", Vector2(tz.x * 0.22, tz.y * 0.42))
	var rot := ts.rotation - 0.35
	s.scale = Vector2(-1.0, 1.0)
	s.rotation = rot
	var q := sz * 0.5 - pv
	s.position = target - Vector2(-q.x, q.y).rotated(rot)

## Cut off the part of the stuck weapon that is under the ground (y > 0).
var _clip_full := Rect2()
var _clip_off := Vector2.ZERO
var _clipped := false
func _clip_ground(s: Sprite2D) -> void:
	if not _clipped:
		_clip_full = s.region_rect
		_clip_off = s.offset
		_clipped = true
	var full := _clip_full
	var r := s.rotation
	var cr := cos(r)
	if absf(cr) < 0.05:
		return
	var xc := full.size.x * 0.5 + _clip_off.x
	var qy := (-s.position.y - xc * sin(r)) / cr - _clip_off.y
	if cr > 0.0:
		s.region_rect = Rect2(full.position, Vector2(full.size.x, clampf(qy, 1.0, full.size.y)))
		s.offset = _clip_off
	else:
		var cut := clampf(qy, 0.0, full.size.y - 1.0)
		s.region_rect = Rect2(full.position + Vector2(0, cut), Vector2(full.size.x, full.size.y - cut))
		s.offset = _clip_off + Vector2(0, cut)

func _unclip() -> void:
	if not _clipped or not parts.has("weapon"):
		_clipped = false
		return
	var s: Sprite2D = parts["weapon"]["spr"]
	s.region_rect = _clip_full
	s.offset = _clip_off
	_clipped = false

# ---------------- emote props and effects ----------------
## Progress 0..1 of an effect that starts at emote k `at` and lasts `dur`
## seconds, or -1 outside it.
func _ev(at: float, dur: float) -> float:
	var age := (_emo_k - at) * _emo_T
	return age / dur if age >= 0.0 and age < dur else -1.0

func _hand_of(fa: String) -> Vector2:
	if not parts.has(fa):
		return Vector2.ZERO
	var s: Sprite2D = parts[fa]["spr"]
	var info: Dictionary = parts[fa]
	var ln: float = float(info["size"].y) - float(info["pivot"].y)
	return s.position + Vector2(-sin(s.rotation), cos(s.rotation)) * ln * 0.9

func _dir_of(fa: String) -> Vector2:
	if not parts.has(fa):
		return Vector2.DOWN
	var r: float = parts[fa]["spr"].rotation
	return Vector2(-sin(r), cos(r))

func _part_pos(n: String) -> Vector2:
	return parts[n]["spr"].position if parts.has(n) else Vector2.ZERO

func _head_c() -> Vector2:
	if not parts.has("head"):
		return Vector2(0, -height * size * 0.85)
	var info: Dictionary = parts["head"]
	var s: Sprite2D = info["spr"]
	var up := Vector2(sin(s.rotation), -cos(s.rotation))
	return s.position + up * float(info["size"].y) * 0.45

func _puff(ci: CanvasItem, c: Vector2, q: float, r: float, col := Color(0.92, 0.87, 0.76)) -> void:
	for k in 4:
		var a := float(k) / 4.0 * TAU + 0.6
		var p := c + Vector2(cos(a), sin(a) * 0.6) * r * (0.4 + q * 1.4) + Vector2(0, -r * q)
		ci.draw_circle(p, r * (0.45 + 0.5 * q), Color(col.r, col.g, col.b, 0.8 * (1.0 - q)))

func _ring(ci: CanvasItem, c: Vector2, q: float, r: float, col: Color, flat := 0.5) -> void:
	var pts := PackedVector2Array()
	for k in 25:
		var a := float(k) / 24.0 * TAU
		pts.append(c + Vector2(cos(a), sin(a) * flat) * r * (0.3 + q))
	ci.draw_polyline(pts, Color(col.r, col.g, col.b, col.a * (1.0 - q)), maxf(1.0, 4.0 * size * (1.0 - q)))

func _glint(ci: CanvasItem, c: Vector2, q: float, r: float) -> void:
	var g := sin(q * PI)
	var col := Color(1.0, 0.97, 0.75, g)
	ci.draw_line(c - Vector2(r * g, 0), c + Vector2(r * g, 0), col, 3.0 * size)
	ci.draw_line(c - Vector2(0, r * g), c + Vector2(0, r * g), col, 3.0 * size)
	ci.draw_circle(c, r * 0.18 * g, Color(1, 1, 1, g))

func _draw_emote_fx() -> void:
	var ci := _clang_node
	var H := height * size
	if _stuck:
		_draw_plant(ci, H)
	match _emo_id:
		"shrug":
			if _emo_k > 0.08 and _emo_k < 0.72:
				_open_palm(_clang_node, "farm_f")
				_laugh_face(ci)
			for at in [0.2, 0.32, 0.44]:
				var q := _ev(at, 0.45)
				if q >= 0.0:
					_ha(ci, _head_c() + Vector2(H * (0.12 + 0.04 * float(int(at * 10.0) % 2)), -H * (0.12 + 0.1 * q)), q, H)
		"dust":
			if _emo_k > 0.14 and _emo_k < 0.58:
				_face(ci, "smug")
			elif _emo_k >= 0.6 and _emo_k < 0.95:
				_face(ci, "proud")
			# open hand laid flat on the chest for the wipe
			if _emo_k > 0.1 and _emo_k < 0.6:
				_open_palm(ci, "farm_f", 0.06, Vector2.ZERO, Vector2(-0.35, -1.0))
			# the wipe leaves puffs where the hand passed
			if _emo_k < _dust_k:
				_dust_pts.clear()
			for ke in [0.31, 0.35, 0.39, 0.43, 0.47, 0.51]:
				if _dust_k < ke and _emo_k >= ke:
					_dust_pts.append([ke, _hand_of("farm_f") + Vector2(H * 0.02, 0)])
			_dust_k = _emo_k
			for dp in _dust_pts:
				var q := (_emo_k - float(dp[0])) * _emo_T / 0.7
				if q >= 0.0 and q < 1.0:
					_puff(ci, dp[1] + Vector2(H * 0.06 * q, H * 0.02 * q), q, H * 0.045)
			var qf := _ev(0.56, 0.5)
			if qf >= 0.0:
				_puff(ci, _hand_of("farm_f"), qf, H * 0.06)
			# the wiped chest shines
			for gi in 2:
				var qg := _ev(0.62 + 0.1 * gi, 0.45)
				if qg >= 0.0 and parts.has("torso"):
					var tsz: Vector2 = parts["torso"]["size"]
					var cp := _part_pt("torso", Vector2(tsz.x * (0.66 + 0.08 * gi), tsz.y * (0.3 + 0.12 * gi)))
					_glint(ci, cp, qg, H * (0.09 - 0.02 * gi))
		"coins":
			# the fingers spring open at the top of each throw
			if _coin_open(_emo_k):
				_open_palm(ci, "farm_f", 0.25)
		"herald":
			# index finger out while pointing; the fist closes again for the raise
			if _emo_k > 0.1 and _emo_k < 0.52:
				_point_hand(ci, "farm_f")
				_face(ci, "smug")
			elif _emo_k > 0.58 and _emo_k < 0.92:
				_face(ci, "proud")
			var tip := _hand_of("farm_f") + _dir_of("farm_f") * H * (0.075 if _emo_k > 0.1 and _emo_k < 0.52 else 0.03)
			for at in [0.17, 0.66]:
				var q := _ev(at, 0.5)
				if q >= 0.0:
					_glint(ci, tip, q, H * 0.08)
			var q2 := _ev(0.62, 0.7)
			if q2 >= 0.0:
				for k in 6:
					var a := -PI * 0.5 + (float(k) - 2.5) * 0.35
					var p := tip + Vector2(cos(a), sin(a)) * H * (0.05 + 0.3 * q2)
					ci.draw_rect(Rect2(p - Vector2(2, 2) * size, Vector2(4, 4) * size), Color(1.0, 0.85, 0.35, 1.0 - q2))
		"minstrel":
			if _emo_k > 0.05 and _emo_k < 0.95:
				_sing_face(ci)
			# Yahya's Gemini notes float up from the head on every step
			var ats := [0.08, 0.2, 0.32, 0.44, 0.56, 0.68, 0.84]
			for j in ats.size():
				var q := _ev(float(ats[j]), 1.0)
				if q >= 0.0:
					var side := 1.0 if j % 2 == 0 else -0.6
					var p := _head_c() + Vector2(H * (0.06 * side + 0.04 * sin(q * 8.0 + j)), -H * (0.08 + 0.32 * q))
					var a := minf(1.0, q * 6.0) * (1.0 - smoothstep(0.6, 1.0, q))
					var sc := H * 0.15 / 40.0 * lerpf(0.7, 1.0, minf(1.0, q * 4.0))
					_tex_cell(ci, NOTES_TEX, (j * 3) % 8, 8, p, 0.25 * sin(q * 6.0 + j), sc, a)
			# a gold twinkle on each knee lift and on the closing flourish
			for at in [0.12, 0.36, 0.6]:
				var q := _ev(at, 0.3)
				if q >= 0.0:
					var kn := "shin_f" if at != 0.36 else "shin_b"
					_tex_cell(ci, TWINKLE_TEX, mini(5, int(q * 6.0)), 6, _part_pos(kn), 0.0, H * 0.16 / 48.0, 1.0)
			var qf := _ev(0.84, 0.35)
			if qf >= 0.0:
				_tex_cell(ci, TWINKLE_TEX, mini(5, int(qf * 6.0)), 6, _hand_of("farm_f"), 0.0, H * 0.22 / 48.0, 1.0)
			# dust where each foot lands
			for at in [0.24, 0.48, 0.72]:
				var q := _ev(at, 0.4)
				if q >= 0.0:
					var ft := "shin_f" if at != 0.48 else "shin_b"
					var sc := H * 0.42 / 72.0
					_tex_cell(ci, DUST_TEX, mini(5, int(q * 6.0)), 6, Vector2(_hand_of(ft).x, -40.0 * sc * 0.5), 0.0, sc, 1.0)
		"taunt":
			# the stomp: Yahya's Gemini shock ring cracks the floor, then the
			# dust explosion rolls out over it
			var fx := _hand_of("shin_f").x
			var qr := _ev(0.8, 0.4)
			if qr >= 0.0:
				var rs := H * 0.75 / 104.0
				_tex_cell(ci, RING_TEX, mini(5, int(qr * 6.0)), 6, Vector2(fx, 0.0), 0.0, rs, 1.0)
				if qr >= 0.5 and not _crack_on:
					_crack_on = true   # the cracks stay in the floor (_draw_back)
					_crack_x = fx
			var q := _ev(0.8, 0.55)
			if q >= 0.0:
				var ds := H * 0.65 / 111.0
				_tex_cell(ci, STOMP_TEX, mini(7, int(q * 8.0)), 8, Vector2(fx, -56.0 * ds * 0.5 + H * 0.01), 0.0, ds, 1.0)
			for at in [0.22, 0.42, 0.62]:
				var q2 := _ev(at, 0.3)
				if q2 >= 0.0:
					_glint(ci, _hand_of("farm_f"), q2, H * 0.04)
		"drum":
			var dc := _drum_c(H)
			for at in [0.15, 0.3, 0.45, 0.6]:
				var q := _ev(at, 0.4)
				if q >= 0.0:
					_ring(ci, dc + Vector2(0, -_drum_dh(H) * (1.0 - DRUM_SKIN.y)), q, H * 0.2, Color(1.0, 0.85, 0.5, 0.9), 0.35)
			var qb := _ev(0.76, 0.7)
			if qb >= 0.0:
				_ring(ci, dc + Vector2(0, -_drum_dh(H) * (1.0 - DRUM_SKIN.y)), qb, H * 0.6, Color(1.0, 0.75, 0.35, 1.0), 0.4)
				_ring(ci, dc + Vector2(0, -_drum_dh(H) * (1.0 - DRUM_SKIN.y)), minf(1.0, qb * 1.4), H * 0.35, Color(1.0, 1.0, 0.85, 0.9), 0.4)
				_puff(ci, Vector2(dc.x - H * 0.1, -H * 0.02), qb, H * 0.07)
				_puff(ci, Vector2(dc.x + H * 0.15, -H * 0.02), qb, H * 0.07)
		"dragon":
			if _emo_k > 0.32 and _emo_k < 0.86:
				_laugh_face(ci)
			# roar waves (Gemini arcs) fly from the mouth, up toward the sky
			var m := _head_c() + Vector2(H * 0.06, -H * 0.05)
			var dir := Vector2(cos(-0.75), sin(-0.75))
			for at in [0.36, 0.48, 0.6, 0.72]:
				var q := _ev(at, 0.55)
				if q >= 0.0:
					for j in 3:
						var qj := q - 0.12 * j
						if qj < 0.0:
							continue
						var p := m + dir * H * (0.12 + 0.5 * qj)
						var sc := (0.22 + 0.5 * qj) * H / 140.0
						_tex_cell(ci, ROAR_TEX, j, 3, p, dir.angle(), sc, 0.9 * (1.0 - qj))
			# embers drift up around the hero and the dragon
			if _emo_k > 0.3 and _emo_k < 0.95:
				var t := _emo_k * _emo_T
				for i in 16:
					var h := fmod(absf(sin(float(i) * 12.9898) * 43758.5453), 1.0)
					var h2 := fmod(h * 7.31, 1.0)
					var life := fmod(t * (0.6 + 0.5 * h2) + h, 1.0)
					var p := Vector2((h - 0.5) * H * 1.3, -H * (0.15 + 0.2 * h2) - life * H * 0.75)
					p.x += sin(t * 3.0 + float(i)) * H * 0.03
					var fade := minf(1.0, (_emo_k - 0.3) / 0.06) * minf(1.0, (0.95 - _emo_k) / 0.08)
					_tex_cell(ci, EMBER_TEX, i % 8, 8, p, 0.0, size * (1.2 + 0.8 * h2), (1.0 - life) * fade)

## A soft round light (radial gradient), shared by every rig.
static var _radial: Texture2D
static func _light_tex() -> Texture2D:
	if _radial == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_radial = t
	return _radial

func _light(ci: CanvasItem, p: Vector2, r: Vector2, col: Color) -> void:
	if col.a <= 0.0:
		return
	ci.draw_texture_rect(_light_tex(), Rect2(p - r, r * 2.0), false, col)

## Emote lighting behind the body (additive).
func _draw_glow_back() -> void:
	if _emo_id != "dragon":
		return
	var H := height * size
	var a := smoothstep(0.26, 0.4, _emo_k) * (1.0 - smoothstep(0.82, 0.97, _emo_k))
	if a <= 0.0:
		return
	var t := _emo_k * _emo_T
	var fl := 0.85 + 0.1 * sin(t * 13.0) + 0.05 * sin(t * 31.0)
	# the dragon's own fire lights the air around it
	_light(_glow_back, Vector2(-H * 0.1, -H * 0.95), Vector2(H * 0.95, H * 0.85), Color(1.0, 0.45, 0.12, 0.55 * a * fl))
	_light(_glow_back, Vector2(H * 0.25, -H * 1.3), Vector2(H * 0.3, H * 0.3), Color(1.0, 0.75, 0.3, 0.5 * a * fl))
	# warm pool of light on the ground
	_light(_glow_back, Vector2(0, -H * 0.01), Vector2(H * 0.75, H * 0.12), Color(1.0, 0.5, 0.15, 0.6 * a * fl))

## Emote lighting over the body (additive): firelight on the hero, a flash
## at each roar.
func _draw_glow_front() -> void:
	if _emo_id != "dragon":
		return
	var H := height * size
	var a := smoothstep(0.26, 0.4, _emo_k) * (1.0 - smoothstep(0.82, 0.97, _emo_k))
	var t := _emo_k * _emo_T
	var fl := 0.85 + 0.1 * sin(t * 13.0) + 0.05 * sin(t * 31.0)
	# rim of firelight from behind and above, on the hero's back and head
	_light(_glow_front, Vector2(-H * 0.12, -H * 0.75), Vector2(H * 0.38, H * 0.55), Color(1.0, 0.42, 0.1, 0.18 * a * fl))
	for at in [0.36, 0.48, 0.6, 0.72]:
		var q := _ev(at, 0.35)
		if q >= 0.0:
			var f := (1.0 - q) * (1.0 - q)
			var m := _head_c() + Vector2(H * 0.06, -H * 0.05)
			_light(_glow_front, m, Vector2(H * 0.5, H * 0.5) * (0.6 + 0.6 * q), Color(1.0, 0.65, 0.25, 0.32 * f))

## Behind the body: the drum and the dragon's shadow.
func _draw_back() -> void:
	if _emo_id == "":
		return
	var ci := _back_node
	var H := height * size
	if _stuck:
		_draw_plant_glow(ci, H)
	# Arena Taunt: the stomp cracks stay in the floor until the reward page (Yahya)
	if _crack_on:
		_tex_cell(ci, CRACK_TEX, 0, 1, Vector2(_crack_x, 0.0), 0.0, H * 0.75 / 104.0, 1.0)
	if _emo_id == "shrug" and _emo_k > 0.08 and _emo_k < 0.72:
		_open_palm(ci, "farm_b")
	if _emo_id == "banner" and _emo_k > 0.1 and _emo_k < 0.95:
		_banner(ci, H)
	if _emo_id == "drum" and _emo_k > 0.03 and _emo_k < 0.97:
		var c := _drum_c(H)
		var hit := 0.0
		for at in [0.15, 0.3, 0.45, 0.6, 0.76]:
			var q := _ev(at, 0.15)
			if q >= 0.0:
				hit = maxf(hit, 1.0 - q)
		# Yahya's crimson war drum (Gemini art); it flashes on a hit
		var sq := 1.0
		var dw := H * 0.26
		var dh := dw * float(DRUM_TEX.get_height()) / float(DRUM_TEX.get_width()) * sq
		var bright := 1.0 + 0.45 * hit
		ci.draw_texture_rect(DRUM_TEX, Rect2(c + Vector2(-dw * 0.5, -dh), Vector2(dw, dh)), false, Color(bright, bright, bright * 0.95))
	if _emo_id == "dragon":
		var a := smoothstep(0.26, 0.4, _emo_k) * (1.0 - smoothstep(0.82, 0.97, _emo_k))
		if a > 0.0:
			_dragon_spirit(ci, Vector2(-H * 0.12, -H * 0.91), H, a)

## Where the drum stands (bottom centre). The drum head is placed so the
## fists land exactly on the middle of the skin: _fit_drum measured where the
## bottom of each fist is at its strike key, relative to the hip.
const DRUM_SKIN := Vector2(0.5, 0.31)   # middle of the skin oval in the art
var _drum_fit := []
func _drum_c(H: float) -> Vector2:
	var hip := _part_pos("thigh_f")
	var dw := H * 0.26
	var dh := dw * float(DRUM_TEX.get_height()) / float(DRUM_TEX.get_width())
	if _drum_fit.is_empty():
		return Vector2(hip.x + H * 0.2, hip.y + H * 0.17)
	var hit: Vector2 = _drum_fit[0]
	return hip + hit + Vector2(0.0, dh * (1.0 - DRUM_SKIN.y))

func _drum_dh(H: float) -> float:
	return H * 0.26 * float(DRUM_TEX.get_height()) / float(DRUM_TEX.get_width())

## Pose the rig at each strike key, find the bottom of the striking fist
## relative to the hip, and keep the mean as the drum head's contact point.
func _fit_drum() -> void:
	var saved := ang.duplicate()
	var keys: Array = EMOTES["drum"]
	var sum := Vector2.ZERO
	var cnt := 0
	# key 2 = front-hand strike (0.15), key 4 = back-hand strike (0.3)
	for ki in [[2, "farm_f"], [4, "farm_b"]]:
		var v: Array = keys[int(ki[0])]
		var row := PackedFloat32Array([v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9], v[10], 0.0, v[11]])
		_body_row(row, 1.0)
		var w := _solve(Vector2.ZERO)
		var fa: String = ki[1]
		if not parts.has(fa) or not w.has(fa) or not w.has("thigh_f"):
			continue
		var spr: Sprite2D = parts[fa]["spr"]
		var sz: Vector2 = parts[fa]["size"]
		var r: Rect2 = _palm_full[fa] if _palm_full.has(fa) else spr.region_rect
		var pad := (r.size - sz) * 0.5
		var tip: Vector2 = w[fa][0] + (Vector2(sz.x * 0.5, sz.y) + pad + spr.offset).rotated(float(w[fa][1]))
		sum += tip - (w["thigh_f"][0] as Vector2)
		cnt += 1
	ang = saved
	if cnt > 0:
		_drum_fit = [sum / float(cnt)]

## A banner on a pole: the pole runs along the raised forearm, the cloth flaps.
## The banner pole runs through both fists (drawn behind them, on the back
## node); the cloth hangs from the top and trails back, lagging the sweep.
func _banner(ci: CanvasItem, H: float) -> void:
	var hf := _grip_of("farm_f")
	var hb := _grip_of("farm_b")
	var d := (hf - hb).normalized()
	if d.y > 0.0:
		d = -d
	var bot := hb - d * H * 0.14
	var top := hf + d * H * 0.6
	var a := clampf((_emo_k - 0.1) / 0.06, 0.0, 1.0)
	var w := 6.5 * size
	ci.draw_line(bot, top, Color("#2a160c", a), w)
	ci.draw_line(bot, top, Color("#8a5a2b", a), w * 0.55)
	ci.draw_line(bot + Vector2(-w * 0.12, 0), top + Vector2(-w * 0.12, 0), Color("#b07a40", a), w * 0.18)
	ci.draw_circle(bot, w * 0.45, Color("#2a160c", a))
	ci.draw_circle(top, w * 0.9, Color("#2a160c", a))
	ci.draw_circle(top, w * 0.7, Color("#d9a441", a))
	# cloth trails behind the hero
	var n := Vector2(-d.y, d.x)
	if n.x > 0.0:
		n = -n
	_bn = [top - d * H * 0.05, d, n, H, _emo_k * _emo_T, d.x]
	# Yahya's crimson crown standard (Gemini art), laid on a waving grid;
	# u runs along the fly (0 = the gold sleeve at the pole), v down the drop
	var NU := 8
	var NV := 6
	for i in NU:
		for j in NV:
			var u0 := float(i) / NU
			var u1 := float(i + 1) / NU
			var v0 := float(j) / NV
			var v1 := float(j + 1) / NV
			var pts := PackedVector2Array([_bn_pt(Vector2(u0, v0)), _bn_pt(Vector2(u1, v0)), _bn_pt(Vector2(u1, v1)), _bn_pt(Vector2(u0, v1))])
			var uvs := PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
			var cols := PackedColorArray()
			for uv in uvs:
				cols.append(_bn_shade(uv.x, a))
			ci.draw_polygon(pts, cols, uvs, BANNER_TEX)

var _bn := []

## Light and dark folds that ride the wave (vertex colour on the cloth).
func _bn_shade(u: float, a: float) -> Color:
	var sh := 0.5 + 0.5 * sin(float(_bn[4]) * 10.0 - u * 5.5 - 1.2)
	var l := 1.0 - 0.3 * sh * smoothstep(0.0, 0.25, u)
	return Color(l, l, l, a)

## A point on the waving standard: u along the fly (0 = pole), v down the hoist.
func _bn_pt(uv: Vector2) -> Vector2:
	var top: Vector2 = _bn[0]
	var d: Vector2 = _bn[1]
	var n: Vector2 = _bn[2]
	var H: float = _bn[3]
	var t: float = _bn[4]
	var lean: float = _bn[5]
	var L := H * 0.25
	var W := H * 0.36
	var f := uv.x
	var wv := sin(t * 10.0 - f * 5.5) * H * 0.04 * f
	var sag := Vector2(0, H * 0.06 * f * f) + Vector2(0, -lean * H * 0.12 * f)
	return top + n * L * f + sag - d * (W * uv.y * (1.0 + 0.08 * f)) + d * wv

## The centre of the painted fist (where a held pole passes through).
func _grip_of(fa: String) -> Vector2:
	if not parts.has(fa):
		return Vector2.ZERO
	var sz: Vector2 = parts[fa]["size"]
	var r: Rect2 = parts[fa]["spr"].region_rect
	if _palm_full.has(fa):
		return _hand_of(fa)
	return _part_pt(fa, Vector2(sz.x * 0.45, sz.y * 0.86)) if r.size.y > 0.0 else _hand_of(fa)

## A music note (for Minstrel Step).
func _note(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(p, s * 0.45, col)
	ci.draw_line(p + Vector2(s * 0.4, 0), p + Vector2(s * 0.4, -s * 1.6), col, 2.5 * size)
	ci.draw_line(p + Vector2(s * 0.4, -s * 1.6), p + Vector2(s * 1.1, -s * 1.1), col, 2.5 * size)

## The dragon's shadow behind the roaring hero: wings spread, head raised,
## glowing eyes. Original silhouette, dark crimson and see-through.
## One cell of a horizontal strip texture, centred at p, rotated and scaled.
func _tex_cell(ci: CanvasItem, tex: Texture2D, i: int, n: int, p: Vector2, rot: float, sc: float, a: float) -> void:
	if a <= 0.0:
		return
	var cw := float(tex.get_width()) / float(n)
	var ch := float(tex.get_height())
	ci.draw_set_transform(p, rot, Vector2(sc, sc))
	ci.draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), Rect2(cw * float(i), 0, cw, ch), Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Yahya's flame spirit dragon (Gemini art, side view facing the hero's way)
## rising behind the roaring hero: it swells in, its wings beat and
## it breathes with a slow glow.
func _dragon_spirit(ci: CanvasItem, c: Vector2, H: float, a: float) -> void:
	var t := _emo_k * _emo_T
	var grow := lerpf(0.55, 1.0, smoothstep(0.0, 1.0, a))
	var w := H * 1.0 * grow
	var h := w * float(DRAGON_TEX.get_height()) / float(DRAGON_TEX.get_width())
	var flap := sin(t * 5.5) * H * 0.07
	var glow := 0.8 + 0.2 * sin(t * 3.0)
	var NU := 10
	var NV := 6
	for i in NU:
		for j in NV:
			var uvs := PackedVector2Array([Vector2(float(i) / NU, float(j) / NV), Vector2(float(i + 1) / NU, float(j) / NV),
				Vector2(float(i + 1) / NU, float(j + 1) / NV), Vector2(float(i) / NU, float(j + 1) / NV)])
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for uv in uvs:
				# side view: the wings (upper left) beat about their root
				var side := clampf((0.55 - uv.x) / 0.55, 0.0, 1.0) * clampf((0.6 - uv.y) / 0.6, 0.0, 1.0)
				var lift := -flap * side * 1.6
				pts.append(c + Vector2((uv.x - 0.5) * w, (uv.y - 0.5) * h + lift))
				cols.append(Color(glow + 0.2, glow, glow, 0.9 * a))
			ci.draw_polygon(pts, cols, uvs, DRAGON_TEX)

func _dragon_shadow(ci: CanvasItem, c: Vector2, H: float, a: float) -> void:
	var spread := smoothstep(0.0, 1.0, a)
	var t := _emo_k * _emo_T
	var flap := sin(t * 5.0) * 0.08
	var col := Color(0.3, 0.02, 0.06, 0.62 * a)
	var rim := Color(1.0, 0.4, 0.15, 0.45 * a)
	H *= 0.85
	for sd in [-1.0, 1.0]:
		var root := c + Vector2(sd * H * 0.08, 0)
		var tipv := Vector2(sd * cos(0.55 + flap), -sin(0.55 + flap)) * H * 0.95 * spread
		var wing := PackedVector2Array([root, root + tipv * 0.45 + Vector2(0, -H * 0.18), root + tipv,
			root + tipv * 0.82 + Vector2(0, H * 0.22), root + tipv * 0.6 + Vector2(0, H * 0.12),
			root + tipv * 0.42 + Vector2(0, H * 0.3), root + tipv * 0.22 + Vector2(0, H * 0.18), root + Vector2(0, H * 0.32)])
		ci.draw_colored_polygon(wing, col)
		var edge := PackedVector2Array([root, root + tipv * 0.45 + Vector2(0, -H * 0.18), root + tipv])
		ci.draw_polyline(edge, rim, 3.0 * size)
	# body, long neck and horned head
	var body := PackedVector2Array([c + Vector2(-H * 0.14, H * 0.1), c + Vector2(-H * 0.1, -H * 0.15), c + Vector2(H * 0.04, -H * 0.3),
		c + Vector2(H * 0.14, -H * 0.5), c + Vector2(H * 0.3, -H * 0.6), c + Vector2(H * 0.36, -H * 0.55), c + Vector2(H * 0.24, -H * 0.46),
		c + Vector2(H * 0.14, -H * 0.24), c + Vector2(H * 0.14, H * 0.12)])
	ci.draw_colored_polygon(body, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(H * 0.25, -H * 0.6), c + Vector2(H * 0.2, -H * 0.72), c + Vector2(H * 0.29, -H * 0.62)]), col)
	ci.draw_circle(c + Vector2(H * 0.3, -H * 0.575), H * 0.012, Color(1.0, 0.85, 0.3, a))

# ---------------- open palms and a laughing face (Shrug of Kings) ----------------
const PALM_AT := 0.68   # where the painted fist starts on a forearm (0..1)
## Painted face spots in head-atlas px: [eye, mouth]. Heroes in a closed
## helm have none (they laugh with the body only).
const FACES := {
	# eye centre measured from the painted white of the eye in each head
	"hero_knight": [Vector2(64, 60), Vector2(73, 81)],
	"hero_infantry": [Vector2(62, 55), Vector2(70, 79)],
	"hero_spears": [Vector2(68, 60), Vector2(77, 80)],
	"hero_shooters": [Vector2(90, 65), Vector2(98, 80)],
}
var _palm_full := {}   # forearm -> its full region while the fist is hidden
var _cols := {}        # cached colours sampled from the atlas

## Padding around a part's painted rect inside its sprite region.
func _pad(n: String) -> Vector2:
	var spr: Sprite2D = parts[n]["spr"]
	var r: Rect2 = _palm_full[n] if _palm_full.has(n) else spr.region_rect
	return (r.size - Vector2(parts[n]["size"])) * 0.5

## Rig-space position of a point given in the part's painted-rect pixels.
func _part_pt(n: String, p: Vector2) -> Vector2:
	var spr: Sprite2D = parts[n]["spr"]
	return spr.transform * (p + _pad(n) + spr.offset)

## Hide (or bring back) the painted fists so open hands can be drawn there.
func _palms(on: bool) -> void:
	for fa in ["farm_f", "farm_b"]:
		if not parts.has(fa) or (_hands.has(fa) and _hands[fa]["hand"].visible):
			continue
		var spr: Sprite2D = parts[fa]["spr"]
		if on and not _palm_full.has(fa):
			var pad := (spr.region_rect.size - Vector2(parts[fa]["size"])) * 0.5
			_palm_full[fa] = spr.region_rect
			var full: Rect2 = _palm_full[fa]
			spr.region_rect = Rect2(full.position, Vector2(full.size.x, pad.y + float(parts[fa]["size"].y) * PALM_AT))
		elif not on and _palm_full.has(fa):
			spr.region_rect = _palm_full[fa]
			_palm_full.erase(fa)

## A colour from the part's painted rect at (u, v) (0..1), cached.
func _sample(n: String, uv: Vector2) -> Color:
	var key := n + str(uv)
	if _cols.has(key):
		return _cols[key]
	var c := Color("#8a5a3a")
	if parts.has(n):
		var spr: Sprite2D = parts[n]["spr"]
		var r: Rect2 = _palm_full[n] if _palm_full.has(n) else spr.region_rect
		var img: Image = spr.texture.get_image() if spr.texture != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			var sz: Vector2 = parts[n]["size"]
			var p := Vector2i(r.position + _pad(n) + sz * uv)
			p = p.clamp(Vector2i.ZERO, Vector2i(img.get_width() - 1, img.get_height() - 1))
			c = img.get_pixelv(p)
			c.a = 1.0
	_cols[key] = c
	return c

## An open hand with spread fingers at the end of a forearm, in the glove or
## skin colour painted on that fist.
func _open_palm(ci: CanvasItem, fa: String, spread := 0.3, toward := Vector2.ZERO, fixed := Vector2.ZERO) -> void:
	if not parts.has(fa) or not _palm_full.has(fa):
		return
	var spr: Sprite2D = parts[fa]["spr"]
	var sz: Vector2 = parts[fa]["size"]
	var d := Vector2(-sin(spr.rotation), cos(spr.rotation))
	var d0 := d
	# the palm starts a little inside the cuff so no gap shows at the wrist
	var wrist := _part_pt(fa, Vector2(sz.x * 0.45, sz.y * (PALM_AT - 0.04)))
	if fixed != Vector2.ZERO:
		d = fixed.normalized()          # the hand keeps one direction (laid on the body)
	elif toward != Vector2.ZERO:
		d = (d + toward).normalized()   # the wrist bends the hand that way
	var nrm := Vector2(-d.y, d.x)
	var hl := sz.y * (1.0 - PALM_AT) * 1.15
	var hw := sz.x * 0.36
	var col := _sample(fa, Vector2(0.45, 0.86))
	var out := col.darkened(0.6)
	var lite := col.lightened(0.18)
	var pc := wrist + d * hl * 0.32
	var palm := PackedVector2Array([wrist + nrm * hw * 0.8, wrist - nrm * hw * 0.8, pc - nrm * hw + d * hl * 0.25, pc + nrm * hw + d * hl * 0.25])
	var tips := []
	for k in 4:
		var a := (float(k) - 1.5) * spread
		var fd := d.rotated(a)
		var base := pc + d * hl * 0.22 + nrm * (float(k) - 1.5) * hw * (0.55 if spread > 0.15 else 0.42)
		tips.append([base, base + fd * hl * (0.62 if k in [1, 2] else 0.52)])
	var tb := wrist + d * hl * 0.2 + nrm * hw * 0.9
	tips.append([tb, tb + d.rotated(-1.1) * hl * 0.45])
	var fw := hw * 0.42
	# outline pass, then fill; a round wrist joint links cuff and palm
	var wj := wrist + d0 * hl * 0.02
	var wr := hw * 0.95
	ci.draw_circle(wj, wr + 1.5, out)
	var grow := PackedVector2Array()
	for p in palm:
		grow.append(pc + (p - pc) * 1.25)
	ci.draw_colored_polygon(grow, out)
	for f in tips:
		ci.draw_line(f[0], f[1], out, fw + 3.0)
		ci.draw_circle(f[1], fw * 0.5 + 1.5, out)
	ci.draw_circle(wj, wr, col)
	ci.draw_colored_polygon(palm, col)
	for f in tips:
		ci.draw_line(f[0], f[1], col, fw)
		ci.draw_circle(f[1], fw * 0.5, col)
		ci.draw_line(f[0].lerp(f[1], 0.3), f[1], lite, fw * 0.3)

## A pointing hand over the cut forearm: folded fingers, thumb tucked,
## index finger straight out along the forearm.
func _point_hand(ci: CanvasItem, fa: String) -> void:
	if not parts.has(fa) or not _palm_full.has(fa):
		return
	var spr: Sprite2D = parts[fa]["spr"]
	var sz: Vector2 = parts[fa]["size"]
	var d := Vector2(-sin(spr.rotation), cos(spr.rotation))
	var nrm := Vector2(-d.y, d.x)
	var wrist := _part_pt(fa, Vector2(sz.x * 0.45, sz.y * (PALM_AT - 0.04)))
	var hl := sz.y * (1.0 - PALM_AT) * 1.15
	var hw := sz.x * 0.36
	var col := _sample(fa, Vector2(0.45, 0.86))
	var out := col.darkened(0.6)
	var lite := col.lightened(0.18)
	var dark := col.darkened(0.25)
	var wj := wrist + d * hl * 0.02
	var wr := hw * 0.95
	var pc := wrist + d * hl * 0.36
	# the side of the hand the index sits on (the top of the fist)
	var side := -1.0 if nrm.y > 0.0 else 1.0
	var fist := PackedVector2Array([wrist + nrm * hw * 0.85, wrist - nrm * hw * 0.85,
		pc - nrm * hw * 0.95 + d * hl * 0.2, pc + nrm * hw * 0.95 + d * hl * 0.2])
	var ib := pc + d * hl * 0.12 + nrm * side * hw * 0.55
	var it := ib + d * hl * 0.8
	var fw := hw * 0.46
	ci.draw_circle(wj, wr + 1.5, out)
	var grow := PackedVector2Array()
	for p in fist:
		grow.append(pc + (p - pc) * 1.22)
	ci.draw_colored_polygon(grow, out)
	ci.draw_line(ib, it, out, fw + 3.0)
	ci.draw_circle(it, fw * 0.5 + 1.5, out)
	ci.draw_circle(wj, wr, col)
	ci.draw_colored_polygon(fist, col)
	# curled finger knuckles across the front of the fist
	for k in 3:
		var kp := pc + d * hl * 0.2 + nrm * (side * hw * 0.1 - side * hw * 0.42 * float(k))
		ci.draw_circle(kp, fw * 0.48, dark)
		ci.draw_circle(kp - d * fw * 0.12, fw * 0.36, col)
	# thumb tucked over the curled fingers
	var tb := wrist + d * hl * 0.15 + nrm * side * hw * 0.7
	ci.draw_line(tb, tb + (d - nrm * side * 0.9).normalized() * hl * 0.42, dark, fw * 0.75)
	ci.draw_line(ib, it, col, fw)
	ci.draw_circle(it, fw * 0.5, col)
	ci.draw_line(ib.lerp(it, 0.25), it, lite, fw * 0.3)

func _head_pt(p: Vector2) -> Vector2:
	return _part_pt("head", p)

## Face expressions drawn over the painted face: "smug" (half-lidded eye,
## one-sided smirk) or "proud" (closed smiling eye, wide smile).
## True when the front arm passes over point p (so a face drawn there would
## show on top of the arm).
func _arm_over(p: Vector2) -> bool:
	for n in ["uarm_f", "farm_f"]:
		if not parts.has(n):
			continue
		var spr: Sprite2D = parts[n]["spr"]
		var sz: Vector2 = parts[n]["size"]
		var a := _part_pt(n, Vector2(sz.x * 0.5, sz.y * (0.55 if n == "uarm_f" else 0.0)))
		var b := _part_pt(n, Vector2(sz.x * 0.5, sz.y))
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < sz.x * 0.4 * absf(spr.scale.x):
			return true
	return false

func _face(ci: CanvasItem, mode: String) -> void:
	if not FACES.has(rig_id) or not parts.has("head"):
		return
	var f: Array = FACES[rig_id]
	var eye: Vector2 = f[0]
	var mo: Vector2 = f[1]
	var hs: Vector2 = parts["head"]["size"]
	if _arm_over(_head_pt(eye)) or _arm_over(_head_pt(mo)):
		return
	var skin := _sample("head", (eye + Vector2(-5, 12)) / hs)
	var ink := Color("#3a1a10")
	if mode == "smug":
		# the upper lid drops over half the eye
		var lid := PackedVector2Array([_head_pt(eye + Vector2(-6, -5)), _head_pt(eye + Vector2(5, -5)), _head_pt(eye + Vector2(5, 0.5)), _head_pt(eye + Vector2(-6, -0.5))])
		ci.draw_colored_polygon(lid, skin)
		ci.draw_line(_head_pt(eye + Vector2(-6, -0.5)), _head_pt(eye + Vector2(5, 0.5)), ink, 2.2)
		# brow raised a touch, smirk turned up at the corner
		ci.draw_line(_head_pt(eye + Vector2(-5, -8)), _head_pt(eye + Vector2(4, -9.5)), ink, 1.8)
		ci.draw_polyline(PackedVector2Array([_head_pt(mo + Vector2(-5, 0)), _head_pt(mo + Vector2(-1, 0.8)), _head_pt(mo + Vector2(2, -1.5))]), ink, 1.8)
	else:
		_cover_eye(ci, eye, skin)
		ci.draw_polyline(PackedVector2Array([_head_pt(eye + Vector2(-5.5, 1)), _head_pt(eye + Vector2(0, -3)), _head_pt(eye + Vector2(4.5, 1))]), ink, 2.4)
		ci.draw_polyline(PackedVector2Array([_head_pt(mo + Vector2(-5, -1)), _head_pt(mo + Vector2(-1, 1.5)), _head_pt(mo + Vector2(2.5, -1))]), ink, 2.0)
		ci.draw_line(_head_pt(eye + Vector2(-3, 9)), _head_pt(eye + Vector2(-1, 13)), skin.darkened(0.3), 1.4)

## Paint skin over the whole painted eye (lashes, iris and white) so a drawn
## expression never shows the old eye beside it; the brow stays.
func _cover_eye(ci: CanvasItem, eye: Vector2, skin: Color) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		pts.append(_head_pt(eye + Vector2(cos(a) * 7.5, sin(a) * 5.5 + 0.5)))
	ci.draw_colored_polygon(pts, skin)

## Closed happy eye and an open laughing mouth over the painted face.
func _laugh_face(ci: CanvasItem) -> void:
	if not FACES.has(rig_id) or not parts.has("head"):
		return
	var f: Array = FACES[rig_id]
	var eye: Vector2 = f[0]
	var mo: Vector2 = f[1]
	var hs: Vector2 = parts["head"]["size"]
	var skin := _sample("head", (eye + Vector2(-5, 12)) / hs)
	var ink := Color("#3a1a10")
	# cover the open eye with skin, draw a ^ shaped closed eye
	_cover_eye(ci, eye, skin)
	var a := _head_pt(eye + Vector2(-5.5, 2))
	var b := _head_pt(eye + Vector2(0, -3.5))
	var c := _head_pt(eye + Vector2(4.5, 2))
	ci.draw_polyline(PackedVector2Array([a, b, c]), ink, 2.6)
	# open mouth: dark D with a tongue
	var shake := sin(_emo_k * _emo_T * 34.0) * 0.6
	var m := PackedVector2Array([_head_pt(mo + Vector2(-5, -2)), _head_pt(mo + Vector2(2, -3)), _head_pt(mo + Vector2(3, 1 + shake)),
		_head_pt(mo + Vector2(0, 4 + shake)), _head_pt(mo + Vector2(-4, 3 + shake))])
	var grow := PackedVector2Array()
	var mc := _head_pt(mo)
	for p in m:
		grow.append(mc + (p - mc) * 1.3)
	ci.draw_colored_polygon(grow, ink)
	ci.draw_colored_polygon(m, Color("#7a1e22"))
	ci.draw_circle(_head_pt(mo + Vector2(-1, 2 + shake)), 2.0, Color("#e2737a"))
	ci.draw_line(_head_pt(mo + Vector2(-4, -2)), _head_pt(mo + Vector2(2, -2.5)), Color(1, 1, 1, 0.9), 1.4)
	# laugh line on the cheek
	ci.draw_line(_head_pt(eye + Vector2(-3, 9)), _head_pt(eye + Vector2(-1, 13)), skin.darkened(0.3), 1.4)

## Singing (Minstrel Step): closed happy eye, raised brow and a round open
## mouth that opens wide on each beat and narrows between them.
func _sing_face(ci: CanvasItem) -> void:
	if not FACES.has(rig_id) or not parts.has("head"):
		return
	var f: Array = FACES[rig_id]
	var eye: Vector2 = f[0]
	var mo: Vector2 = f[1]
	var hs: Vector2 = parts["head"]["size"]
	if _arm_over(_head_pt(eye)) or _arm_over(_head_pt(mo)):
		return
	var skin := _sample("head", (eye + Vector2(-5, 12)) / hs)
	var ink := Color("#3a1a10")
	_cover_eye(ci, eye, skin)
	ci.draw_polyline(PackedVector2Array([_head_pt(eye + Vector2(-5.5, 1.5)), _head_pt(eye + Vector2(0, -3)), _head_pt(eye + Vector2(4.5, 1.5))]), ink, 2.4)
	ci.draw_line(_head_pt(eye + Vector2(-5, -8.5)), _head_pt(eye + Vector2(4, -10)), ink, 1.8)
	# the mouth opens on every beat (8 beats per loop)
	var beat := fposmod(_emo_k * 8.0, 1.0)
	var op := lerpf(0.45, 1.0, pow(1.0 - beat, 1.5))
	var rx := 3.2 * lerpf(1.0, 0.8, op)
	var ry := 4.6 * op
	var c := mo + Vector2(-0.5, 1.5)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		outer.append(_head_pt(c + Vector2(cos(a) * (rx + 1.2), sin(a) * (ry + 1.2))))
		inner.append(_head_pt(c + Vector2(cos(a) * rx, sin(a) * ry)))
	ci.draw_colored_polygon(outer, ink)
	ci.draw_colored_polygon(inner, Color("#7a1e22"))
	ci.draw_circle(_head_pt(c + Vector2(0, ry * 0.5)), rx * 0.6, Color("#e2737a"))
	ci.draw_line(_head_pt(eye + Vector2(-3, 9)), _head_pt(eye + Vector2(-1, 13)), skin.darkened(0.3), 1.4)

## A "HA!" popping up beside the head.
func _ha(ci: CanvasItem, p: Vector2, q: float, H: float) -> void:
	var fnt := ThemeDB.fallback_font
	var fs := int(H * 0.08)
	var sc := 0.6 + 0.5 * smoothstep(0.0, 0.25, q)
	var col := Color(1.0, 0.92, 0.55, 1.0 - smoothstep(0.6, 1.0, q))
	ci.draw_set_transform(p, -0.15, Vector2(sc, sc))
	ci.draw_string_outline(fnt, Vector2.ZERO, "HA!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.25, 0.1, 0.05, col.a))
	ci.draw_string(fnt, Vector2.ZERO, "HA!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------------- planting the weapon (every emote) ----------------
const PLANT_T := 0.14   # seconds the weapon takes to drive into the ground

func _plant_cols() -> Array:
	return plant_pal if plant_pal.size() >= 3 else [Color("#fff6c8"), Color("#ffd24a"), Color("#f28a1e")]

func _plant_pt() -> Vector2:
	var st: Array = STUCK.get(kind, STUCK["sword"])
	return Vector2(float(st[2]) * size, 0.0)

## Impact when the weapon bites the ground: flash, a ring on the ground,
## cracks, sparks flying out, then small embers rising from the spot.
func _draw_plant(ci: CanvasItem, H: float) -> void:
	var cols := _plant_cols()
	var c0: Color = cols[0]
	var c1: Color = cols[1]
	var c2: Color = cols[2]
	var g := _plant_pt()
	var age := _emo_k * _emo_T - PLANT_T
	if age < 0.0:
		# streak above the falling weapon
		var f := (_emo_k * _emo_T) / PLANT_T
		ci.draw_line(g + Vector2(0, -H * (0.95 - 0.45 * f)), g + Vector2(0, -H * (0.55 - 0.45 * f)), Color(c0.r, c0.g, c0.b, 0.6), 5.0 * size)
		return
	if age < 0.12:
		var f := 1.0 - age / 0.12
		ci.draw_circle(g + Vector2(0, -H * 0.03), H * (0.06 + 0.1 * (1.0 - f)), Color(c0.r, c0.g, c0.b, 0.85 * f))
	if age < 0.6:
		var q := age / 0.6
		_ring(ci, g, q, H * 0.45, Color(c1.r, c1.g, c1.b, 0.9), 0.22)
		_ring(ci, g, minf(1.0, q * 1.6), H * 0.25, Color(c0.r, c0.g, c0.b, 0.9), 0.22)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for i in 22:
			var a := -PI * 0.5 + rng.randf_range(-1.3, 1.3)
			var sp := rng.randf_range(0.5, 1.1) * H * 1.6
			var p := g + Vector2(cos(a), sin(a)) * sp * age + Vector2(0, H * 2.2 * age * age)
			var col: Color = (c0 if i % 3 == 0 else c1).lerp(c2, q)
			col.a = 1.0 - q
			ci.draw_rect(Rect2(p - Vector2(3.5, 3.5) * size, Vector2(7, 7) * size), col)
	# a column of light shoots up from the spot
	if age < 0.35:
		var f := 1.0 - age / 0.35
		var w := H * 0.07 * f
		ci.draw_rect(Rect2(g + Vector2(-w, -H * 0.9), Vector2(w * 2.0, H * 0.9)), Color(c1.r, c1.g, c1.b, 0.35 * f))
		ci.draw_rect(Rect2(g + Vector2(-w * 0.4, -H * 0.9), Vector2(w * 0.8, H * 0.9)), Color(c0.r, c0.g, c0.b, 0.6 * f))
	# cracks stay a while, then fade
	var cf := 1.0 - smoothstep(1.2, 1.8, age)
	if cf > 0.0:
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 31
		var grow := smoothstep(0.0, 0.15, age)
		for i in 5:
			var dx := (float(i) - 2.0) * 0.5 + rng2.randf_range(-0.2, 0.2)
			var p0 := g + Vector2(0, -2.0 * size)
			var p1 := p0 + Vector2(dx * H * 0.12, rng2.randf_range(-1.0, 1.5) * size) * grow
			var p2 := p1 + Vector2(dx * H * 0.07, rng2.randf_range(-1.0, 1.5) * size) * grow
			ci.draw_polyline(PackedVector2Array([p0, p1, p2]), Color(c2.r * 0.4, c2.g * 0.3, c2.b * 0.3, 0.8 * cf), 2.5 * size)
			ci.draw_polyline(PackedVector2Array([p0, p1]), Color(c1.r, c1.g, c1.b, 0.7 * cf * (1.0 - smoothstep(0.3, 1.0, age))), 1.5 * size)
	_rock_pile(ci, g, H, age, c1)
	# embers rising from the spot while the weapon stands
	for i in 6:
		var ph := fposmod(age * 0.7 + float(i) / 6.0, 1.0)
		var x := g.x + sin(float(i) * 2.3 + age * 3.0) * H * 0.05
		var p := Vector2(x, g.y - H * 0.04 - ph * H * 0.35)
		var col: Color = c1 if i % 2 == 0 else c0
		col.a = 0.8 * (1.0 - ph) * smoothstep(0.0, 0.3, age)
		ci.draw_rect(Rect2(p - Vector2(1.5, 1.5) * size, Vector2(3, 3) * size), col)

## A soft glow on the ground behind the stuck weapon, pulsing.
func _draw_plant_glow(ci: CanvasItem, H: float) -> void:
	var age := _emo_k * _emo_T - PLANT_T
	if age < 0.0:
		return
	var cols := _plant_cols()
	var c1: Color = cols[1]
	var g := _plant_pt()
	var pulse := 0.75 + 0.25 * sin(age * 6.0)
	var a := smoothstep(0.0, 0.1, age) * pulse
	for k in 4:
		var r := H * (0.16 - 0.03 * k)
		var pts := PackedVector2Array()
		for j in 17:
			var t := float(j) / 16.0 * TAU
			pts.append(g + Vector2(cos(t) * r, sin(t) * r * 0.25))
		ci.draw_colored_polygon(pts, Color(c1.r, c1.g, c1.b, 0.12 * a))

## A heap of broken stones round the planted weapon, tinted with the effect
## colour, glowing in the cracks; it pops up on impact.
func _rock_pile(ci: CanvasItem, g: Vector2, H: float, age: float, tint: Color) -> void:
	var pop := smoothstep(0.0, 0.08, age)
	var bounce := 1.0 + 0.25 * sin(clampf(age / 0.18, 0.0, 1.0) * PI)
	var base := Color("#7d7468").lerp(tint, 0.5)
	var dark := base.darkened(0.45)
	var lite := base.lightened(0.3)
	var out := Color("#241a14")
	# [x offset, size, height] of each stone, back row first
	var stones := [[-0.075, 0.05, 0.035], [0.07, 0.048, 0.03], [-0.02, 0.06, 0.045], [0.035, 0.055, 0.04],
		[-0.1, 0.035, 0.02], [0.105, 0.035, 0.02], [-0.045, 0.045, 0.025], [0.015, 0.05, 0.028]]
	for i in stones.size():
		var st: Array = stones[i]
		var w: float = float(st[1]) * H * pop * 1.5
		var h: float = float(st[2]) * H * pop * bounce * 1.6
		var cx: float = g.x + float(st[0]) * H * 1.4
		var pts := PackedVector2Array([Vector2(cx - w, g.y + 2.0 * size), Vector2(cx - w * 0.8, g.y - h * 0.7), Vector2(cx - w * 0.2, g.y - h),
			Vector2(cx + w * 0.5, g.y - h * 0.85), Vector2(cx + w, g.y - h * 0.3), Vector2(cx + w * 0.9, g.y + 2.0 * size)])
		var grow := PackedVector2Array()
		var cc := Vector2(cx, g.y - h * 0.4)
		for p in pts:
			grow.append(cc + (p - cc) * 1.12)
		ci.draw_colored_polygon(grow, out)
		ci.draw_colored_polygon(pts, base if i % 2 == 0 else base.darkened(0.12))
		# lit top-left face and a shaded lower right
		ci.draw_colored_polygon(PackedVector2Array([pts[1], pts[2], pts[3], cc]), lite)
		ci.draw_colored_polygon(PackedVector2Array([cc, pts[4], pts[5], Vector2(cx, g.y + 2.0 * size)]), dark)
	# glowing seams between the stones
	var gl := (0.55 + 0.35 * sin(age * 6.0)) * pop
	for i in 3:
		var x := g.x + (float(i) - 1.0) * H * 0.065
		ci.draw_line(Vector2(x, g.y), Vector2(x + H * 0.012, g.y - H * 0.045), Color(tint.r, tint.g, tint.b, gl), 2.5 * size)

# ---------------- Charging Thrust (spear move, tier II) ----------------
## Yahya's spear idea 1: crouch with the spear drawn back at the hip, then run
## at the foe with the point levelled, pierce it and drive it back. The run
## itself (moving the fighter) is battle._rush_move; the rig plays the legs.
## Same columns as WHIRL / TWIRL.
const RUSH := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.16, 0.35, -1.7, -1.57, -0.3, -1.3, -0.12, -6.0, -0.65, 1.0, 0.55, 0.45, 0.3],
	[0.3, 0.38, -1.72, -1.57, -0.3, -1.3, -0.14, -7.0, -0.68, 1.05, 0.58, 0.48, 0.35],
	[0.36, 0.3, -1.65, -1.57, -0.25, -1.3, 0.28, -4.0, -0.4, 0.5, 0.4, 0.4, 0.8],
	[0.6, 0.32, -1.66, -1.57, -0.25, -1.3, 0.3, -4.0, -0.4, 0.5, 0.4, 0.4, 0.9],
	[0.66, -1.6, -0.05, -1.57, 1.1, -0.2, 0.36, 20.0, -1.0, 1.0, 0.85, 0.1, 0.9],
	[0.84, -1.58, -0.05, -1.57, 1.0, -0.2, 0.32, 19.0, -0.95, 0.95, 0.8, 0.1, 0.7],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const RUSH_RUN := Vector2(0.33, 0.62)   # k window of the run (legs cycle)
const RUSH_HIT := 0.66                  # k of the pierce
var _rk := -1.0                        # where Charging Thrust is (k), -1 = not playing

func _rush(k: float) -> Vector2:
	_rk = k
	var r := _keyed(RUSH, k, -1)
	if k > RUSH_RUN.x and k < RUSH_RUN.y:
		# sprinting: a fast leg cycle (2.5 strides) with a deep forward lean
		var u := (k - RUSH_RUN.x) / (RUSH_RUN.y - RUSH_RUN.x)
		var ease := minf(1.0, minf(u, 1.0 - u) / 0.12)
		var lf := _leg(fposmod(u * 2.5, 1.0))
		var lb := _leg(fposmod(u * 2.5 + 0.5, 1.0))
		_a("thigh_f", lerpf(ang["thigh_f"], lf.x * 1.3 - r.x, ease))
		_a("shin_f", lerpf(ang["shin_f"], lf.y * 1.3, ease))
		_a("thigh_b", lerpf(ang["thigh_b"], lb.x * 1.3 - r.x, ease))
		_a("shin_b", lerpf(ang["shin_b"], lb.y * 1.3, ease))
		_a("head", 0.12)
		return Vector2(r.x, r.y - 2.5 * absf(sin(u * 2.5 * TAU)) * ease)
	if k > 0.1 and k < 0.32:
		_a("head", 0.08)  # eyes on the target while it winds up
	return r

## Speed lines streaming back from the point during the run, a glint at the
## tip in the wind-up, and the pierce burst at the hit.
func _draw_rush() -> void:
	if _rk < _last_k:
		_trail_s.clear()
	_last_k = _rk
	var tip := _spear_tip()
	var ln: float = parts["weapon"]["size"].y
	var spr: Sprite2D = parts["weapon"]["spr"]
	var d := (tip - spr.position).normalized()
	var side := Vector2(-d.y, d.x)
	var w := maxf(1.2, ln / 180.0)
	# wind-up glint on the point
	if _rk > 0.14 and _rk < 0.34:
		var g := sin((_rk - 0.14) / 0.2 * PI)
		var r := ln * 0.09 * g
		_layer.draw_line(tip - d * r, tip + d * r, Color(GOLD_HI, g), w * 1.6, true)
		_layer.draw_line(tip - side * r * 0.7, tip + side * r * 0.7, Color(GOLD_HI, g), w * 1.6, true)
	# run: gold speed lines trailing back along the shaft and the body
	if _rk > RUSH_RUN.x and _rk < RUSH_HIT + 0.04:
		var a := minf(1.0, (_rk - RUSH_RUN.x) / 0.05)
		for i in 9:
			var o := float(i) - 4.0
			var seed := fposmod(float(i) * 0.37 + _rk * 7.0, 1.0)
			var st := tip - d * ln * (0.1 + 0.9 * seed) + side * o * ln * 0.05
			var l := ln * (0.35 + 0.25 * fposmod(float(i) * 0.61, 1.0))
			var c := GOLD if i % 3 else GOLD_HI
			_layer.draw_line(st, st - d * l, Color(c, (0.75 - 0.12 * absf(o)) * a), w, true)
	# the pierce
	if _rk >= RUSH_HIT - 0.02 and _rk < 0.86:
		_thrust_fx(tip, ln, clampf((_rk - RUSH_HIT + 0.02) / 0.2, 0.0, 1.0), GOLD_HI)

# ---------------- Sky Plunge (spear move, tier III) ----------------
## Yahya's spear idea 2: crouch, leap high with the spear raised overhead,
## then drive the point down into the ground before the foe: dust wave, cracks
## and a heavy screen shake (battle._leap_move moves the fighter through the
## air). Same columns as WHIRL / TWIRL; the height comes from _leap_lift.
const LEAP := [
	[0.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
	[0.14, -0.6, -1.4, -1.2, -0.5, -1.4, 0.15, -2.0, -0.75, 1.2, 0.6, 0.6, 0.3],
	[0.3, -2.4, -0.5, -0.9, -2.2, -0.6, -0.05, 2.0, -0.6, 1.1, 0.1, 0.9, 0.9],
	[0.46, -2.7, -0.4, -0.7, -2.5, -0.5, -0.1, 4.0, -0.7, 1.3, 0.0, 1.0, 1.0],
	[0.58, -0.9, -0.35, -0.3, -0.7, -0.6, 0.35, 8.0, -0.8, 1.2, 0.7, 0.4, 0.6],
	[0.82, -0.9, -0.35, -0.3, -0.7, -0.6, 0.33, 8.0, -0.8, 1.2, 0.7, 0.4, 0.4],
	[1.0, -0.15, -1.25, -1.42, -0.75, -0.9, 0.0, 0.0, -0.12, 0.12, 0.14, 0.05, 0.1],
]
const LEAP_UP := Vector2(0.16, 0.58)   # k from take-off to the landing
const LEAP_HIT := 0.58
const LEAP_H := 170.0                  # rig px at the top of the jump (about half the hero)
var _lk := -1.0                        # where Sky Plunge is (k), -1 = not playing
var _leap_t: Array = []                # tip path while it falls
var crack: Array = [Color(0.3, 0.2, 0.1), GOLD_HI]  # crack colours of this ground (battle.GROUND)

func _leap(k: float) -> Vector2:
	_lk = k
	return _keyed(LEAP, k, -1)

static func _leap_lift(k: float) -> float:
	if k <= LEAP_UP.x or k >= LEAP_UP.y:
		return 0.0
	var u := (k - LEAP_UP.x) / (LEAP_UP.y - LEAP_UP.x)
	# up fast, a short hang at the top, then down hard
	var peak := 0.55
	if u < peak:
		var a := u / peak
		return LEAP_H * (1.0 - (1.0 - a) * (1.0 - a))
	var b := (u - peak) / (1.0 - peak)
	return LEAP_H * (1.0 - b * b * b)

## Speed lines above the point as it falls, a flash and gold cracks where it
## bites the ground, a glint on the point at the top of the jump.
func _draw_leap() -> void:
	if _lk < _last_k:
		_leap_t.clear()
	_last_k = _lk
	var tip := _spear_tip()
	var ln: float = parts["weapon"]["size"].y
	var w := maxf(1.2, ln / 180.0)
	if _lk > 0.4 and _lk < 0.5:
		var g := sin((_lk - 0.4) / 0.1 * PI)
		var r := ln * 0.09 * g
		_layer.draw_line(tip + Vector2(-r, 0), tip + Vector2(r, 0), Color(GOLD_HI, g), w * 1.6, true)
		_layer.draw_line(tip + Vector2(0, -r), tip + Vector2(0, r), Color(GOLD_HI, g), w * 1.6, true)
	if _lk > 0.46 and _lk < LEAP_HIT + 0.02:
		_leap_t.append(tip)
		while _leap_t.size() > 8:
			_leap_t.pop_front()
		var path := _smooth(_leap_t)
		_streaks(path, ln * 1.2, 1.0, GOLD_HI)
		for i in 7:
			var o := (float(i) - 3.0) * ln * 0.035
			var l := ln * (0.5 + 0.3 * fposmod(float(i) * 0.61, 1.0))
			_layer.draw_line(tip + Vector2(o, -ln * 0.1), tip + Vector2(o * 1.4, -ln * 0.1 - l), Color(GOLD if i % 2 else GOLD_HI, 0.7 - 0.08 * absf(float(i) - 3.0)), w, true)
	if _lk >= LEAP_HIT and _lk < 0.9:
		var q := (_lk - LEAP_HIT) / (0.9 - LEAP_HIT)
		var a := 1.0 - q
		# flash
		if q < 0.3:
			var fr := ln * (0.08 + 0.3 * q)
			_layer.draw_circle(tip, fr, Color(1, 0.97, 0.85, 0.8 * (1.0 - q / 0.3)))
		# cracks running out along the ground, both ways (none when the
		# floor has its painted crack strip: battle.GFX)
		for side in ([] if crack.is_empty() else [-1.0, 1.0]):
			for c in 3:
				var p := tip
				var reach := ln * (0.25 + 0.15 * float(c)) * minf(1.0, q * 4.0)
				var steps := 4
				for j in steps:
					var f := float(j + 1) / float(steps)
					var nx: float = tip.x + side * reach * f
					var ny: float = tip.y + (float(c) - 1.0) * ln * 0.02 * f + (_rnd(float(c * 7 + j) + side) - 0.5) * ln * 0.03
					var np := Vector2(nx, ny)
					# the crack in the ground's own dark, a thin glow running along it
					_layer.draw_line(p, np, Color(crack[0], a * (0.95 - 0.2 * f)), w * (2.4 - f), true)
					_layer.draw_line(p, np, Color(crack[1], a * (0.7 - 0.2 * f) * (1.0 if c == 1 else 0.6)), w * (1.0 - 0.4 * f), true)
					p = np


# ---------------- wounds (scripts/wounds.gd) ----------------
## Yahya, Dec 14: a fighter looks hurt at half and at a quarter of its health,
## and can lose an arm or a leg. The battle decides when (Wounds); the rig only
## shows it: cuts painted over the head, torso and cape, hidden cut-off parts
## and a raw stump where they were.
var wound := 0              # 0 healthy, 1 half health, 2 quarter health
var lost := {}              # part -> true: cut off (hidden, the stump shows)
var _wound_mats := {}       # part -> overlay sprite
var _caps: Node2D           # stump ends, drawn just over their parent part
var _base_tex: Texture2D    # the healthy atlas while a hurt one is shown
const STUMP_OF := {"farm_b": "uarm_b", "farm_f": "uarm_f", "shin_b": "thigh_b", "shin_f": "thigh_f",
	"thigh_b": "torso", "thigh_f": "torso"}
const WOUND_PARTS := ["head", "torso", "cape", "uarm_f", "uarm_b", "thigh_f", "thigh_b"]
static var _wound_shader: Shader

const WOUND_SHADER := """
shader_type canvas_item;
// cuts and grime painted only where the part has pixels (scripts/rig.gd set_wound)
uniform vec4 reg;          // the part's rect in the atlas, as UV
uniform float stage = 0.0; // 1 half health, 2 quarter health
uniform float seed = 0.0;
uniform float cuts = 2.0;
uniform vec4 area = vec4(0.2, 0.2, 0.6, 0.6); // where cuts may start (x, y, w, h of the part)
float h(float x) { return fract(sin(x) * 43758.5453); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = (UV - reg.xy) / reg.zw;
	float m = 0.0;
	float edge = 0.0;
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		if (fi >= cuts) { break; }
		vec2 c0 = area.xy + vec2(h(seed + fi * 12.9), h(seed + fi * 78.2)) * area.zw;
		float an = -0.9 + h(seed + fi * 3.7) * 0.8;
		vec2 d = vec2(cos(an), sin(an));
		vec2 q = p - c0;
		float al = dot(q, d);
		float ac = dot(q, vec2(-d.y, d.x));
		float ln = 0.07 + 0.08 * h(seed + fi * 5.1);
		float w = 0.016 * (1.0 - smoothstep(0.0, ln, abs(al)));
		if (abs(al) < ln && abs(ac) < w * 2.2 + 0.006) { edge = max(edge, 1.0); }
		if (abs(al) < ln && abs(ac) < w) { m = max(m, 1.0 - abs(ac) / w); }
	}
	// grime and bruising: soft dark blotches that grow with the stage
	float g = h(floor(p.x * 9.0) * 7.0 + floor(p.y * 9.0) * 13.0 + seed);
	float dirt = step(1.0 - 0.16 * stage, g) * 0.35;
	vec3 col = vec3(0.0);
	float a = dirt;
	if (edge > 0.0) { col = vec3(0.12, 0.02, 0.02); a = 0.85; }
	if (m > 0.0) { col = mix(vec3(0.45, 0.04, 0.04), vec3(0.85, 0.12, 0.08), m); a = 1.0; }
	COLOR = vec4(col, a * step(0.5, c.a));
}
"""

## 0 healthy, 1 half health (a few cuts), 2 quarter health (many cuts, grime).
## When Yahya's Gemini damage sheet is in (assets/art/rigs/<id>_w<stage>.png,
## same layout as the rig atlas) the hurt pictures replace the parts instead.
func set_wound(stage: int) -> void:
	wound = stage
	# the hurt character's own poses and part places (Rig Editor), when made
	var want := hurt_id(rig_name) if stage > 0 and has_hurt_rig(rig_name) and has_hurt(rig_name) else rig_name
	if want != tw_id:
		retweak(want)
	# Yahya's Gemini damage art (tools/build_wounds.py): whole hurt atlases
	var alt: Texture2D = null
	for st in range(stage, 0, -1):
		var alt_path := "res://assets/art/rigs/%s_w%d.png" % [rig_name, st]
		if ResourceLoader.exists(alt_path):
			alt = _mip(load(alt_path))
			break
	if alt != null or (stage == 0 and _base_tex != null):
		if _base_tex == null and parts.has("torso"):
			_base_tex = (parts["torso"]["spr"] as Sprite2D).texture
		for n in parts:
			var ps := parts[n]["spr"] as Sprite2D
			# a bow already lifted off the atlas (_prep_bow) keeps its own picture
			if not ps.region_enabled:
				continue
			ps.texture = alt if alt != null else _base_tex
		if alt != null:
			return
	stage = mini(stage, 2)
	if _wound_shader == null:
		_wound_shader = Shader.new()
		_wound_shader.code = WOUND_SHADER
	for n in WOUND_PARTS:
		if not parts.has(n):
			continue
		var base: Sprite2D = parts[n]["spr"]
		var ov: Sprite2D = null
		if _wound_mats.has(n) and is_instance_valid(_wound_mats[n]):
			ov = _wound_mats[n]
		if stage <= 0:
			if ov != null:
				ov.visible = false
			continue
		if ov == null:
			ov = Sprite2D.new()
			ov.texture = base.texture
			ov.texture_filter = base.texture_filter
			ov.centered = false
			ov.region_enabled = true
			var pv: Vector2 = parts[n]["pivot"]
			var sz: Vector2 = parts[n]["size"]
			var r := base.region_rect
			if base.material != null and DYN.has(n):
				r = r.grow(-FLOW_PAD)  # the flow shader's padding is not picture
			ov.region_rect = r
			ov.offset = -pv
			ov.flip_h = base.flip_h
			if base.flip_h:
				ov.offset.x = -(sz.x - pv.x)
			var m := ShaderMaterial.new()
			m.shader = _wound_shader
			var ts := Vector2(base.texture.get_width(), base.texture.get_height())
			m.set_shader_parameter("reg", Vector4(r.position.x / ts.x, r.position.y / ts.y, r.size.x / ts.x, r.size.y / ts.y))
			m.set_shader_parameter("seed", randf() * 100.0)
			if n == "head":
				# the cheek and brow (side view facing right), not the mouth or hair
				m.set_shader_parameter("area", Vector4(0.5, 0.3, 0.25, 0.2))
			ov.material = m
			base.add_child(ov)
			_wound_mats[n] = ov
		ov.visible = true
		var mat := ov.material as ShaderMaterial
		mat.set_shader_parameter("stage", float(stage))
		# the face gets fewer cuts than the chest
		var cuts := (1.0 if n == "head" else 2.0) * float(stage)
		if n.begins_with("thigh") or n.begins_with("uarm"):
			cuts = float(stage) - 1.0
		mat.set_shader_parameter("cuts", cuts)

## Cut a limb off: the part (and what it holds) hides, a stump shows on its parent.
func cut_off(n: String) -> void:
	if not parts.has(n) or lost.has(n):
		return
	# the part and everything hanging from it (a thigh takes the shin and foot)
	var gone := [n]
	var grew := true
	while grew:
		grew = false
		for c in parts:
			if not gone.has(c) and gone.has(String(parts[c]["parent"])):
				gone.append(c)
				grew = true
	for c in gone:
		(parts[c]["spr"] as Sprite2D).visible = false
		lost[c] = true
	if _caps == null:
		_caps = Node2D.new()
		add_child(_caps)
		_caps.draw.connect(_draw_caps)
	# the stump sits in the cut part's own layer (a hip stump stays behind the tabard)
	move_child(_caps, (parts[n]["spr"] as Node).get_index())

## Everything back as it was (a new duel).
func heal_wounds() -> void:
	set_wound(0)
	if bow_snapped:
		bow_snapped = false
		if parts.has("weapon"):
			(parts["weapon"]["spr"] as Sprite2D).visible = true
		if _layer != null:
			_layer.visible = true
	for n in lost:
		if parts.has(n):
			(parts[n]["spr"] as Sprite2D).visible = true
	lost.clear()
	if _caps != null:
		_caps.queue_free()
		_caps = null

## The bow snaps as its archer falls (Wounds drops the two halves Yahya drew):
## the bow and its string are hidden until heal_wounds.
var bow_snapped := false

func snap_bow() -> void:
	if kind != "bow":
		return
	snap_weapon()

## Any weapon broken in two (a sword snapping as its owner falls): hidden until heal_wounds.
func snap_weapon() -> void:
	if not parts.has("weapon") or bow_snapped:
		return
	bow_snapped = true
	(parts["weapon"]["spr"] as Sprite2D).visible = false
	if _layer != null:
		_layer.visible = false

## Where a hidden (cut) part's joint is, in the rig's canvas.
func joint_global(n: String) -> Vector2:
	if not parts.has(n):
		return Vector2.ZERO
	return (parts[n]["spr"] as Sprite2D).global_position

func _draw_caps() -> void:
	for n in STUMP_OF:
		if not lost.has(n) or not parts.has(n):
			continue
		var s: Sprite2D = parts[n]["spr"]
		if lost.has(String(parts[n]["parent"])):
			continue  # a stump only where the cut was, not on parts that went with it
		var w: float = (parts[n]["size"] as Vector2).x * 0.42
		_caps.draw_set_transform(s.position, s.rotation, Vector2(1.0, 0.45))
		_caps.draw_circle(Vector2.ZERO, w, Color(0.22, 0.02, 0.02))
		_caps.draw_circle(Vector2(0, 1.0), w * 0.78, Color(0.62, 0.06, 0.05))
		_caps.draw_circle(Vector2(-w * 0.15, -0.5), w * 0.35, Color(0.86, 0.16, 0.1))
		_caps.draw_circle(Vector2(w * 0.1, 0.0), w * 0.2, Color(0.93, 0.88, 0.8))
		_caps.draw_set_transform(Vector2.ZERO)

## A part's own rect in the atlas (without the flow shader's padding).
func part_rect(n: String) -> Rect2:
	var s: Sprite2D = parts[n]["spr"]
	if DYN.has(n):
		return s.region_rect.grow(-FLOW_PAD)
	return s.region_rect
