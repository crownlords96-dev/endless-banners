class_name WeaponLook3D
extends RefCounted

## What a weapon and its shield wear (Yahya, Jan 1): the grip's wrapping, an engraving along
## the blade, a medallion where blade and grip meet, and light that runs in the engraving and
## flares with a blow. A look only: nothing here touches damage, speed or any skill.
## Two kinds of look:
##   "north", "kingsgold"   the two of Battle Pass season three, for every weapon and shield
##   the store's finishes   (Treasury.WSKINS) steel and trim in their own colours, light in the edge
## The weapon's own shape stays. Its picture is repainted by a shader that knows, along the
## weapon (0 = the pommel, 1 = the tip), where the grip is and where the blade is.

const ART := "res://assets/art/looks/"

## The pass looks. steel = [bright, middle, dark], trim = what was gold on it, ink = the
## engraving, light = what runs in it, bits = the specks that leave the blade.
const LOOKS := {
	"north": {"steel": [Color("#aabdd3"), Color("#58718f"), Color("#1c2a3f")], "trim": Color("#b4c4d8"), "ink": Color("#f2f8ff"),
		"light": Color("#62c8ff"), "bits": Color("#bfe9ff"), "art": "north"},
	"kingsgold": {"steel": [Color("#cfcac6"), Color("#7f7a80"), Color("#2e2b34")], "trim": Color("#f2b53a"), "ink": Color("#eda52c"),
		"light": Color("#ffb640"), "bits": Color("#ffd780"), "art": "king", "turns": Vector3(1, 5, 1.5)},
}

## Along each weapon: grip = the wrapping, blade = one or two engraved lengths, medal = where
## the medallion sits (and, for an axe, the length whose middle is the haft's), r = its radius.
## All in parts of the weapon's own length.
const PLACE := {
	"saladin_sword": {"grip": [0.07, 0.17], "blade": [0.29, 0.9], "medal": 0.232, "r": 0.046},
	"eulji_mundeok_sword": {"grip": [0.145, 0.325], "blade": [0.41, 0.9], "medal": 0.355, "r": 0.05},
	"gang_gamchan_sword": {"grip": [0.1, 0.305], "blade": [0.38, 0.88], "medal": 0.345, "r": 0.05},
	"gorgo_sword": {"grip": [0.115, 0.275], "blade": [0.37, 0.9], "medal": 0.318, "r": 0.046, "yellow": 0.5},
	"musashi_katana": {"grip": [0.03, 0.285], "blade": [0.34, 0.93], "medal": 0.305, "r": 0.036},
	"thutmose_iii_khopesh": {"grip": [0.06, 0.235], "blade": [0.37, 0.88], "medal": 0.29, "r": 0.046, "yellow": 0.38},
	"baybars_mace": {"grip": [0.05, 0.315], "blade": [0.34, 0.6], "medal": 0.655, "r": 0.046},
	"harald_axe": {"grip": [0.1, 0.42], "blade": [0.66, 0.96], "head": true, "medal": 0.885, "haft": 0.6, "r": 0.052},
	"robert_bruce_axe": {"grip": [0.055, 0.35], "blade": [0.66, 0.98], "head": true, "medal": 0.76, "haft": 0.6, "r": 0.046},
	"philip_ii_spear": {"grip": [0.3, 0.5], "blade": [0.8, 0.97], "blade2": [0.52, 0.66], "medal": 0.735, "r": 0.03},
	"sejong_trident": {"grip": [0.26, 0.5], "blade": [0.56, 0.67], "blade2": [0.08, 0.21], "medal": 0.7, "r": 0.03},
	"yi_seong_gye_bow": {"grip": [0.44, 0.56], "blade": [0.13, 0.25], "blade2": [0.74, 0.87], "medal": 0.5, "r": 0.034, "yellow": 0.5},
	"cao_cao_sword": {"grip": [0.065, 0.265], "blade": [0.38, 0.88], "medal": 0.31, "r": 0.05},
	"bali_bey_kilij": {"grip": [0.075, 0.21], "blade": [0.33, 0.9], "medal": 0.256, "r": 0.042},
	"digenes_sword": {"grip": [0.085, 0.245], "blade": [0.36, 0.9], "medal": 0.287, "r": 0.046},
	"hwang_jin_blade": {"grip": [0.08, 0.31], "blade": [0.37, 0.92], "medal": 0.338, "r": 0.036},
	"zir_salim_sword": {"grip": [0.08, 0.265], "blade": [0.37, 0.9], "medal": 0.305, "r": 0.046},
	"bc_arabia_blade": {"grip": [0.15, 0.36], "blade": [0.5, 0.92], "medal": 0.43, "r": 0.05},
	"bc_china_blade": {"grip": [0.14, 0.37], "blade": [0.5, 0.9], "medal": 0.435, "r": 0.046},
	"antarah_bow": {"grip": [0.44, 0.56], "blade": [0.13, 0.25], "blade2": [0.74, 0.87], "medal": 0.5, "r": 0.034, "yellow": 0.5},
	"cleopatra_bow": {"grip": [0.44, 0.56], "blade": [0.13, 0.25], "blade2": [0.74, 0.87], "medal": 0.5, "r": 0.034, "yellow": 0.5},
	"kusunoki_bow": {"grip": [0.44, 0.56], "blade": [0.13, 0.25], "blade2": [0.74, 0.87], "medal": 0.5, "r": 0.034, "yellow": 0.5},
}

const CODE := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D band : filter_linear_mipmap, repeat_enable;
uniform sampler2D wrap : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D line : filter_linear, repeat_disable;   // a weapon: its middle and half width; a shield: its edge all round
uniform vec3 mid;
uniform float len = 1.0;
uniform vec3 wide = vec3(1.0, 0.0, 0.0);
uniform vec3 thin = vec3(0.0, 0.0, 1.0);
uniform vec2 grip = vec2(-1.0);
uniform vec4 blade = vec4(-1.0);
uniform float fill = 0.72;      // how much of the blade's width the engraving takes
uniform float rep = 6.0;
uniform bool shield = false;
uniform bool head = false;      // an axe's head: only its steel is engraved
uniform float medal_y = -1.0;  // the iron collar round the medallion
uniform vec3 turns = vec3(2.0, 9.0, 1.0);  // the grip's picture: times round, times along, how bright
uniform float bare = 0.0;       // an axe: half the haft's thickness, left as it is
uniform float stem = 0.0;       // and its middle
uniform float yellow = 0.62;    // how yellow its gold is: under this it is wood or leather
uniform bool carved = true;     // false: a store finish, colours and a lit edge only
uniform vec3 hi : source_color;
uniform vec3 md : source_color;
uniform vec3 lo : source_color;
uniform vec3 trim : source_color;
uniform vec3 ink : source_color;
uniform vec3 light : source_color;
uniform float power = 0.0;
varying vec3 at;
varying vec3 face;
void vertex() { at = (VERTEX - mid) / len; face = NORMAL; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float v = max(c.r, max(c.g, c.b));
	float s = (v - min(c.r, min(c.g, c.b))) / max(v, 0.001);
	float steel = 1.0 - smoothstep(0.2, 0.42, s);
	// gold and bright brass: redder than green, greener than blue, and light
	float brass = smoothstep(0.42, 0.55, s) * smoothstep(0.36, 0.5, v) * smoothstep(yellow, yellow + 0.07, c.g / max(c.r, 0.001)) * step(c.b, c.g) * step(c.g, c.r);
	float u = at.y + 0.5;
	float x = dot(at, wide);
	float z = dot(at, thin);
	float flat_on = smoothstep(0.35, 0.6, abs(dot(normalize(face), thin)));
	float m = 0.0;
	float run = 0.0;
	float hold = shield ? 0.0 : step(grip.x, u) * step(u, grip.y);
	if (bare > 0.0) {
		float off = smoothstep(bare * 1.15, bare * 1.4, abs(x - stem));
		float top = max(smoothstep(0.55, 0.6, u) * off, step(u, grip.x));
		top = max(top, step(medal_y - 0.05, u) * step(u, medal_y + 0.05));
		brass *= top;
		steel *= top;
	}
	vec3 tone = v < 0.45 ? mix(lo, md, v / 0.45) : mix(md, hi, (v - 0.45) / 0.55);
	// a shield's field and crest stay its people's own: only the rim changes
	float own = 1.0 - hold;
	if (shield) {
		float e = length(vec2(x, at.y)) / max(texture(line, vec2(atan(x, at.y) / 6.28318 + 0.5, 0.5)).r, 0.01);
		own = smoothstep(0.75, 0.79, e);
	}
	c = mix(c, tone, steel * 0.85 * own);
	c = mix(c, trim * (0.35 + 0.75 * v), brass * own);
	if (carved) {
		if (shield) {
			float a = atan(x, at.y) / 6.28318 + 0.5;
			float r = length(vec2(x, at.y)) / max(texture(line, vec2(a, 0.5)).r, 0.01);
			float y = (r - 0.875) / 0.085;
			m = texture(band, vec2(a * rep, y * 0.5 + 0.5)).r * step(abs(y), 1.0) * flat_on;
			run = a * 3.0;
			float bed = smoothstep(1.35, 1.05, abs(y)) * flat_on;
			c = mix(c, lo * 0.8, bed * 0.75);
		} else {
			vec2 l = texture(line, vec2(u, 0.5)).rg;
			float y = (x - l.r) / max(l.g * fill, 0.001);
			float on = max(smoothstep(blade.x, blade.x + 0.012, u) * smoothstep(blade.y, blade.y - 0.012, u), smoothstep(blade.z, blade.z + 0.012, u) * smoothstep(blade.w, blade.w - 0.012, u));
			on *= step(abs(y), 1.0) * flat_on * (head ? steel : 1.0);
			m = texture(band, vec2(u * rep, y * 0.5 + 0.5)).r * on;
			run = u * 2.0;
			if (hold > 0.0) {
				float turn = atan(x - l.r, z) / 6.28318;
				c = min(texture(wrap, vec2(turn * turns.x, u * turns.y)).rgb * turns.z, vec3(1.0));
			}
		}
		m = smoothstep(0.3, 0.6, m);
		c = mix(c, ink, m);
	}
	// the light in it: a low glow, and a brighter stretch that travels to the tip
	float wave = pow(0.5 + 0.5 * cos((run - TIME * 0.45) * 6.28318), 7.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * (1.0 - hold) * steel;
	// the metal round it takes the colour too, so it reads from any side; it is darkened
	// first, or the sun would wash the colour out to white
	vec3 hue = pow(light, vec3(1.7));
	float soak = carved ? max(steel, brass) * own * (shield ? 0.5 : 1.0) * clamp(0.6 * wave + 0.85 * power, 0.0, 0.9) : 0.0;
	c = mix(c, hue * 0.45, soak);
	ALBEDO = c;
	EMISSION = light * m * (0.25 + 1.1 * wave + 1.8 * power) + hue * (soak * 0.7 + edge * (0.3 + 0.9 * power));
	ROUGHNESS = mix(0.85, 0.42, max(steel, brass) * (1.0 - hold));
	SPECULAR = mix(0.2, 0.55, max(steel, brass) * (1.0 - hold));
}"

static var dev := ""            # dev: this look, whatever he owns ("look=kingsgold")
static var _shader: Shader = null
static var _lines := {}         # mesh -> its profile picture
static var _medal := {}

static func has(id: String) -> bool:
	return LOOKS.has(id) or Treasury.WSKINS.has(id)

## What the player's own commander carries now.
static func mine() -> String:
	if dev != "":
		return dev
	return Treasury.skin_of("leader") if Data.S != null and Data.S.has("cls") else ""

static func colors(id: String) -> Dictionary:
	if LOOKS.has(id):
		return LOOKS[id]
	var s: Dictionary = Treasury.WSKINS[id]
	var m: Array = s["m"]
	var a := Color(String(s["a"]))
	return {"steel": [Color(String(m[0])), Color(String(m[1])), Color(String(m[2]))], "trim": Color(String(m[1])).lerp(a, 0.5), "ink": a, "light": a, "bits": a, "art": ""}

## Dress what he holds. "" or an unknown id leaves it as it is.
static func wear(holder: Node3D, id: String) -> void:
	if holder == null or not has(id):
		return
	var d: Dictionary = holder.get_meta("def", {})
	var two := bool(d.get("two_swords", false))
	var mats: Array[ShaderMaterial] = []
	for slot in ["weapon", "shield"]:
		if not holder.has_meta("attach_" + slot):
			continue
		var pivot: Node3D = holder.get_meta("attach_" + slot)
		var file := String((d.get("attach", {}) as Dictionary).get(slot, {}).get("file", "")).get_file().get_basename()
		for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.has_meta("medal"):
				continue
			var base := mi.get_active_material(0) as BaseMaterial3D
			if base == null or base.albedo_texture == null:   # a bow's string is no picture
				continue
			mats.append(_paint(mi, base, file, id, slot == "shield" and not two))
	if mats.is_empty():
		return
	holder.set_meta("look", id)
	holder.set_meta("look_mats", mats)

static func _paint(mi: MeshInstance3D, base: BaseMaterial3D, file: String, id: String, shield: bool) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var k := colors(id)
	var box := mi.mesh.get_aabb()
	var len := maxf(0.0001, box.size.y)
	var side := box.size.x >= box.size.z
	var wide := Vector3(1, 0, 0) if side else Vector3(0, 0, 1)
	var thin := Vector3(0, 0, 1) if side else Vector3(1, 0, 0)
	var mid := box.get_center()
	# a weapon he has no row for (his own model): the usual sword
	var p: Dictionary = PLACE.get(file, {"grip": [0.06, 0.2], "blade": [0.34, 0.9], "medal": -1.0})
	var m := ShaderMaterial.new()
	m.shader = _shader
	var line := _line(mi.mesh, mid, len, wide, shield)
	m.set_shader_parameter("tex", base.albedo_texture)
	m.set_shader_parameter("line", line["tex"])
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("len", len)
	m.set_shader_parameter("wide", wide)
	m.set_shader_parameter("thin", thin)
	m.set_shader_parameter("shield", shield)
	for i in 3:
		m.set_shader_parameter(["hi", "md", "lo"][i], k["steel"][i])
	for c in ["trim", "ink", "light"]:
		m.set_shader_parameter(c, k[c])
	var art := String(k["art"])
	m.set_shader_parameter("carved", art != "")
	if art != "":
		m.set_shader_parameter("band", load(ART + art + "_band.png"))
		m.set_shader_parameter("wrap", load(ART + art + "_grip.png"))
		if k.has("turns"):
			m.set_shader_parameter("turns", k["turns"])
		if shield:
			m.set_shader_parameter("rep", 12.0)
			# on the rim, at the top: the crest in the middle stays his people's own
			_pin(mi, art, mid + Vector3(0, 0.875 * (line["edge"] as PackedFloat32Array)[32] * len, 0), thin, 0.085 * len, len)
		else:
			m.set_shader_parameter("grip", Vector2(p["grip"][0], p["grip"][1]))
			var b: Array = p["blade"]
			var b2: Array = p.get("blade2", [-1.0, -1.0])
			m.set_shader_parameter("blade", Vector4(b[0], b[1], b2[0], b2[1]))
			m.set_shader_parameter("yellow", float(p.get("yellow", 0.62)))
			m.set_shader_parameter("head", bool(p.get("head", false)))
			if p.has("haft"):
				m.set_shader_parameter("bare", (line["half"] as PackedFloat32Array)[int(float(p["haft"]) * 63.0)])
				m.set_shader_parameter("stem", (line["mid"] as PackedFloat32Array)[int(float(p["haft"]) * 63.0)])
				m.set_shader_parameter("medal_y", float(p["medal"]))
			# the strip keeps its shape (21:9) whatever the blade's width
			var half := 0.0
			for i in 9:
				half += (line["half"] as PackedFloat32Array)[int(lerpf(b[0], b[1], i / 8.0) * 63.0)] / 9.0
			m.set_shader_parameter("rep", roundf(1.0 / maxf(0.05, half * 2.0 * 0.72 * 2.33)))
			var u := float(p["medal"])
			if u >= 0.0:
				var v: float = (line["mid"] as PackedFloat32Array)[int(float(p.get("haft", u)) * 63.0)]
				_pin(mi, art, mid + Vector3(0, (u - 0.5) * len, 0) + wide * v * len, thin, float(p["r"]) * len, len)
	mi.set_surface_override_material(0, m)
	return m

## The medallion, on both faces.
static func _pin(mi: MeshInstance3D, art: String, at: Vector3, thin: Vector3, r: float, len: float) -> void:
	# a medallion with its own outline (points round it): a thin plate cut by its alpha, on a smaller disc
	var pic: Texture2D = load(ART + art + "_medal.png")
	var cut := pic.has_alpha()
	if not _medal.has(cut):
		_medal[cut] = _medal_mesh([[0.0, 0.32], [1.0, 0.32], [0.84, 0.28], [0.84, 0.0]] if cut else [[0.0, 0.34], [0.8, 0.34], [1.0, 0.22], [1.0, 0.0]])
	if cut:
		r *= 1.15
	var far := {1.0: 0.0, -1.0: 0.0}
	for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var o := v - at
		var z := o.dot(thin)
		if (o - thin * z).length() < r * 0.9:
			far[signf(z) if z != 0.0 else 1.0] = maxf(far[signf(z) if z != 0.0 else 1.0], absf(z))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = pic
	if cut:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	mat.roughness = 0.45
	mat.metallic_specular = 0.5
	mat.emission_enabled = true
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.18
	for s: float in [1.0, -1.0]:
		var one := MeshInstance3D.new()
		one.mesh = _medal[cut]
		one.material_override = mat
		one.set_meta("medal", true)
		mi.add_child(one)
		var z := thin * s
		one.transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z) * r, at + z * (far[s] - r * 0.12))

## A disc of radius 1 that faces +z: a flat face, a bevel, a side.
## rows = [radius, height] from the middle of the face out and down.
static func _medal_mesh(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	st.set_smooth_group(-1)
	for i in n:
		for r in 3:
			var q := []
			for e: Array in [[r, i], [r, i + 1], [r + 1, i], [r + 1, i + 1]]:
				var a: float = TAU * float(e[1]) / n
				var row: Array = rows[e[0]]
				q.append(Vector3(sin(a) * row[0], cos(a) * row[0], row[1]))
			for j: int in ([0, 2, 1, 1, 2, 3] if r > 0 else [0, 2, 3]):
				var v: Vector3 = q[j]
				st.set_uv(Vector2(0.5 + v.x * 0.49, 0.5 - v.y * 0.49))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## The outline, read once per model. A weapon: the middle and half width at 64 heights, so the
## engraving follows a curved blade. A shield: how far its edge is, all round.
static func _line(mesh: Mesh, mid: Vector3, len: float, wide: Vector3, shield: bool) -> Dictionary:
	if _lines.has(mesh):
		return _lines[mesh]
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	lo.resize(64)
	hi.resize(64)
	lo.fill(9.0)
	hi.fill(-9.0)
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
	for t in range(0, ix.size() - 2, 3):
		for e in 3:
			var a := (vs[ix[t + e]] - mid) / len
			var b := (vs[ix[t + (e + 1) % 3]] - mid) / len
			var steps := clampi(int(a.distance_to(b) * 100.0), 1, 90)
			for i in steps + 1:
				var q := a.lerp(b, float(i) / steps)
				var x := q.dot(wide)
				var n: int
				if shield:
					n = int(fposmod(atan2(x, q.y) / TAU + 0.5, 1.0) * 63.99)
					x = Vector2(x, q.y).length()
				else:
					n = clampi(int((q.y + 0.5) * 64.0), 0, 63)
				lo[n] = minf(lo[n], x)
				hi[n] = maxf(hi[n], x)
	var im := Image.create(64, 1, false, Image.FORMAT_RGF)
	var m := PackedFloat32Array()
	var h := PackedFloat32Array()
	for i in 64:
		if hi[i] < -8.0:   # nothing there: as its neighbour
			hi[i] = hi[i - 1] if i > 0 else 0.1
			lo[i] = lo[i - 1] if i > 0 else -0.1
		m.append((lo[i] + hi[i]) * 0.5)
		h.append((hi[i] - lo[i]) * 0.5)
	for i in 64:
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, 63)
		im.set_pixel(i, 0, Color(hi[i], 0, 0) if shield else Color((m[a] + m[i] + m[b]) / 3.0, (h[a] + h[i] + h[b]) / 3.0, 0))
	_lines[mesh] = {"tex": ImageTexture.create_from_image(im), "mid": m, "half": h, "edge": hi}
	return _lines[mesh]

## A blow: the engraving flares, then dies down. k = how hard.
static func flare(holder: Node3D, k: float) -> void:
	if holder != null and holder.has_meta("look"):
		holder.set_meta("look_k", maxf(float(holder.get_meta("look_k", 0.0)), k))

## Each frame: the flare dies, and now and then a speck of light leaves the blade.
static func tick(holder: Node3D, world: Node3D, dt: float) -> void:
	if holder == null or not holder.has_meta("look"):
		return
	var k := float(holder.get_meta("look_k", 0.0))
	if k > 0.0 or not holder.has_meta("look_lit"):
		holder.set_meta("look_lit", true)
		for m: ShaderMaterial in holder.get_meta("look_mats"):
			m.set_shader_parameter("power", k)
		holder.set_meta("look_k", maxf(0.0, k - dt * 2.2))
	if Bits3D.lite or world == null or randf() > dt * (4.0 + 26.0 * k):
		return
	_speck(holder, world)

static var _bit: Mesh = null

static func _speck(holder: Node3D, world: Node3D) -> void:
	var pivot := Char3D.striker(holder, "strike")
	if pivot == null or not pivot.is_visible_in_tree():
		return
	for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("medal") or not (mi.get_surface_override_material(0) is ShaderMaterial):
			continue
		var box := mi.mesh.get_aabb()
		var at := mi.global_transform * (box.get_center() + Vector3(0, box.size.y * randf_range(-0.12, 0.46), 0))
		if _bit == null:
			var sp := SphereMesh.new()   # four sides and two points: a tiny cut stone
			sp.radius = 0.011
			sp.height = 0.04
			sp.radial_segments = 4
			sp.rings = 1
			_bit = sp
		var c: Color = colors(String(holder.get_meta("look")))["bits"]
		var one := MeshInstance3D.new()
		one.mesh = _bit
		one.material_override = Bits3D._glow(c)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(one)
		one.global_position = at
		var t := randf_range(0.5, 0.95)
		var tw := one.create_tween().set_parallel()
		tw.tween_property(one, "global_position", at + Vector3(randf_range(-0.14, 0.14), randf_range(0.12, 0.4), randf_range(-0.14, 0.14)), t)
		tw.tween_property(one, "rotation:y", 5.0, t)
		tw.tween_property(one, "scale", Vector3.ONE * 0.05, t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.chain().tween_callback(one.queue_free)
		return
