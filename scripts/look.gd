class_name Look
## Hero appearance: recolours the 40x24 hero sprite (hair, skin, outfit) and draws
## hair styles, cloaks, accessories and the equipped gear on top of it, so what the
## hero wears shows on the hero. Textures are cached by their look.
##
## Data.S["look"] = {"hair": style, "hairc": colour id, "skin": id, "outfit": id,
##                   "cloak": id, "acc": id, "helm": true/false (show helm)}
## Data.S["owned"] = cosmetic ids unlocked by bundles.

# source colours in the hero sprites
const SRC_HAIR := ["#e0782a", "#a8501c"]
const SRC_SKIN := ["#f2c29a", "#d99a73"]
const SRC_TUNIC := "#2f8a83"
const SRC_PANTS := "#3b3550"
const SRC_TRIM := "#efe0a8"
const SRC_METAL := ["#e6ecf0", "#b9c2ca", "#9aa6b0", "#7d8690"]
const OUT := "#24161a"

# id -> [name, light, dark, premium id or ""]
const HAIR_COLORS := {
	"ginger": ["Ginger", "#e0782a", "#a8501c", ""],
	"brown": ["Brown", "#8a5a34", "#5a3a22", ""],
	"black": ["Black", "#3a3346", "#221d2c", ""],
	"blond": ["Blond", "#f2cf5a", "#c09a2a", ""],
	"red": ["Red", "#d8443a", "#8e2626", ""],
	"white": ["White", "#e8e6ee", "#a9a6b8", ""],
	"silver": ["Silver", "#b9c8e8", "#7484a8", "shadow"],
	"flame": ["Flame", "#ffb12a", "#e8402a", "crown96"],
	"azure": ["Azure", "#5ab8ff", "#2a62c8", "starter"],
}
const SKINS := {
	"fair": ["Fair", "#f2c29a", "#d99a73"],
	"tan": ["Tan", "#d9a272", "#b27a50"],
	"brown": ["Brown", "#a8704a", "#7e4e30"],
	"deep": ["Deep", "#6e4630", "#4e2e1e"],
}
const HAIR_STYLES := {
	"short": ["Short", ""],
	"long": ["Long", ""],
	"spiky": ["Spiky", ""],
	"ponytail": ["Ponytail", "starter"],
}
# outfit: tunic, pants, trim
const OUTFITS := {
	"teal": ["Teal Tunic", "#2f8a83", "#3b3550", "#efe0a8", ""],
	"crimson": ["Crimson Tunic", "#b8343a", "#3b3550", "#efe0a8", ""],
	"forest": ["Forest Tunic", "#3f7a3a", "#4a3a2a", "#d8c890", ""],
	"navy": ["Navy Tunic", "#34508e", "#2a2a3e", "#d8d8e8", ""],
	"royal": ["Royal Garb", "#6a3aa8", "#2a1a4a", "#f2c84a", "royal"],
	"shadow": ["Shadow Garb", "#2a2836", "#16141e", "#8a5ad8", "shadow"],
	"frost": ["Frost Lord Garb", "#dff2ff", "#5a7aa8", "#7fd6ff", "frost"],
	"gold96": ["Crown 96 Regalia", "#e8b43a", "#6a2a2a", "#fff2b0", "crown96"],
}
# cloak: light, dark
const CLOAKS := {
	"none": ["No cloak", "", "", ""],
	"brown": ["Traveller's Cloak", "#8a6239", "#5a3a22", ""],
	"red": ["Royal Red Cloak", "#c8343a", "#7e1e26", "royal"],
	"night": ["Night Cloak", "#3a2e5a", "#1e1830", "shadow"],
	"fur": ["White Fur Cloak", "#f4f4f8", "#b8c0d0", "frost"],
	"gold": ["Golden Cloak", "#f2c84a", "#b07a1e", "crown96"],
}
const ACCS := {
	"none": ["None", ""],
	"scarf": ["Red Scarf", "starter"],
	"crown": ["Gold Crown", "royal"],
	"circlet": ["Frost Circlet", "frost"],
	"mask": ["Shadow Mask", "shadow"],
	"crown96": ["Crown of 96", "crown96"],
}
# rarity tints for visible gear (light, mid, dark)
const RAR_METAL := [
	["#e6ecf0", "#b9c2ca", "#7d8690"],
	["#d8ecff", "#7fb0e8", "#3e6aa8"],
	["#f0dcff", "#b07ae8", "#6a3aa8"],
	["#fff2b0", "#f2b03a", "#a86a10"],
	["#ffd0c0", "#ff6a4a", "#a8281e"],
]

static var _cache := {}

static func default_look() -> Dictionary:
	return {"hair": "short", "hairc": "ginger", "skin": "fair", "outfit": "teal", "cloak": "none", "acc": "none", "helm": true}

static func get_look() -> Dictionary:
	if Data.S == null:
		return default_look()
	if not Data.S.has("look") or typeof(Data.S["look"]) != TYPE_DICTIONARY:
		Data.S["look"] = default_look()
	var l: Dictionary = Data.S["look"]
	for k in default_look():
		if not l.has(k):
			l[k] = default_look()[k]
	return l

## Which bundle unlocks a cosmetic ("" = free).
static func needs(kind: String, id: String) -> String:
	var tbl: Dictionary = {"hairc": HAIR_COLORS, "hair": HAIR_STYLES, "outfit": OUTFITS, "cloak": CLOAKS, "acc": ACCS}.get(kind, {})
	if not tbl.has(id):
		return ""
	var row: Array = tbl[id]
	return String(row[row.size() - 1])

static func owned(kind: String, id: String) -> bool:
	var b := needs(kind, id)
	if b == "":
		return true
	return Data.S != null and b in Data.S.get("owned", [])

static func clear_cache() -> void:
	_cache.clear()

## The hero texture for the current save (class, gear and look).
static func hero_texture() -> Texture2D:
	if Data.S == null:
		return load("res://assets/sprites/hero_knight_h1_w0.png")
	var eq: Dictionary = Data.S["eq"]
	var gear := {}
	for sl in ["weapon", "armor", "helm", "charm"]:
		gear[sl] = -1 if eq.get(sl) == null else int(eq[sl]["rar"])
	return build(String(Data.S["cls"]), get_look(), gear)

static func build(cls: String, look: Dictionary, gear: Dictionary) -> Texture2D:
	var key := "%s|%s|%s" % [cls, str(look), str(gear)]
	if _cache.has(key):
		return _cache[key]
	var helm_on: bool = int(gear.get("helm", -1)) >= 0 and bool(look.get("helm", true))
	var base: Texture2D = load("res://assets/sprites/hero_%s_h%d_w0.png" % [cls, 1 if helm_on else 0])
	var im := base.get_image()
	im.convert(Image.FORMAT_RGBA8)
	# materials (skin, hair, metal...) read from the source colours for the HD pass
	var mat := Hd.guess_map(im)
	var w := im.get_width()
	var h := im.get_height()
	var hc: Array = HAIR_COLORS.get(String(look.get("hairc", "ginger")), HAIR_COLORS["ginger"])
	var sk: Array = SKINS.get(String(look.get("skin", "fair")), SKINS["fair"])
	var of: Array = OUTFITS.get(String(look.get("outfit", "teal")), OUTFITS["teal"])
	var map := {
		SRC_HAIR[0]: hc[1], SRC_HAIR[1]: hc[2],
		SRC_SKIN[0]: sk[1], SRC_SKIN[1]: sk[2],
		SRC_TUNIC: of[1], SRC_PANTS: of[2], SRC_TRIM: of[3],
	}
	var mc := {}
	for k in map:
		mc[Color(k).to_html(false)] = Color(map[k])
	var metal_src := []
	for m in SRC_METAL:
		metal_src.append(Color(m).to_html(false))
	var armor_r := int(gear.get("armor", -1))
	var weap_r := int(gear.get("weapon", -1))
	var helm_r := int(gear.get("helm", -1))
	for y in h:
		for x in w:
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var hx := c.to_html(false)
			if mc.has(hx):
				# hair and skin colours only on the head and body (not on weapons)
				im.set_pixel(x, y, mc[hx])
				continue
			var mi := metal_src.find(hx)
			if mi >= 0:
				# visible gear: metal takes the rarity colour of what is equipped there
				var r := -1
				if x >= 21:
					r = weap_r
				elif y <= 14:
					r = helm_r
				elif y >= 15 and y <= 19:
					r = armor_r
				if r >= 1:
					var pal: Array = RAR_METAL[mini(4, r)]
					var pi := 0 if mi == 0 else (1 if mi <= 1 else 2)
					im.set_pixel(x, y, Color(pal[pi]).lerp(c, 0.25))
	var pre := im.duplicate() as Image
	# chest plate when body armour is worn (classes whose sprite has no plate yet)
	if armor_r >= 0:
		var pal2: Array = RAR_METAL[mini(4, armor_r)]
		for x in range(12, 18):
			var c2 := im.get_pixel(x, 18)
			if c2.a > 0.5 and c2.to_html(false) == Color(of[1]).to_html(false):
				im.set_pixel(x, 18, Color(pal2[1]))
		for x in range(12, 18):
			var c3 := im.get_pixel(x, 16)
			if c3.a > 0.5 and c3.to_html(false) == Color(of[1]).to_html(false):
				im.set_pixel(x, 16, Color(pal2[0]))
	_cloak(im, String(look.get("cloak", "none")))
	if not helm_on:
		_hair(im, String(look.get("hair", "short")), hc)
	_acc(im, String(look.get("acc", "none")), helm_on)
	# charm: a small pendant on the chest
	var ch := int(gear.get("charm", -1))
	if ch >= 0:
		_px(im, 15, 16, Color(RAR_METAL[mini(4, ch)][1]))
	# pixels the overlays drew get a material from their colour
	var hair_cols := [Color(hc[1]).to_html(false), Color(hc[2]).to_html(false)]
	for y in h:
		for x in w:
			var c4 := im.get_pixel(x, y)
			if c4.is_equal_approx(pre.get_pixel(x, y)):
				continue
			mat[y * w + x] = Hd.HAIR if c4.to_html(false) in hair_cols else Hd.guess(c4)
	var tex := ImageTexture.create_from_image(Hd.upscale(im, mat))
	_cache[key] = tex
	return tex

static func _px(im: Image, x: int, y: int, c: Color, only_empty := false) -> void:
	if x < 0 or y < 0 or x >= im.get_width() or y >= im.get_height():
		return
	if only_empty and im.get_pixel(x, y).a > 0.5:
		return
	im.set_pixel(x, y, c)

static func _cloak(im: Image, id: String) -> void:
	if id == "none" or not CLOAKS.has(id):
		return
	var a := Color(CLOAKS[id][1])
	var d := Color(CLOAKS[id][2])
	var o := Color(OUT)
	# hangs from the shoulders down the hero's back (behind the body)
	for y in range(15, 23):
		var spread := (y - 15) / 3
		for x in range(9 - spread, 11):
			_px(im, x, y, d if x == 9 - spread + 1 else a, true)
		_px(im, 8 - spread, y, o, true)
	for x in range(6, 11):
		_px(im, x, 23, o, true)

static func _hair(im: Image, style: String, hc: Array) -> void:
	var a := Color(hc[1])
	var d := Color(hc[2])
	var o := Color(OUT)
	match style:
		"long":
			for y in range(13, 18):
				_px(im, 9, y, a if y < 17 else d)
				_px(im, 8, y, o, true)
				_px(im, 10, y, d, true)
			_px(im, 9, 18, o, true)
		"spiky":
			for sx in [11, 14, 17]:
				_px(im, sx, 4, a)
				_px(im, sx + 1, 4, d)
				_px(im, sx, 3, o, true)
				_px(im, sx + 1, 3, o, true)
				_px(im, sx - 1, 4, o, true)
		"ponytail":
			for p in [Vector2i(7, 8), Vector2i(6, 9), Vector2i(6, 10), Vector2i(5, 11), Vector2i(5, 12), Vector2i(6, 13)]:
				_px(im, p.x, p.y, a)
				_px(im, p.x - 1, p.y, o, true)
				_px(im, p.x, p.y + 1, d, true)
			_px(im, 8, 8, d)

static func _acc(im: Image, id: String, helm_on: bool) -> void:
	var o := Color(OUT)
	match id:
		"scarf":
			for x in range(11, 21):
				_px(im, x, 15, Color("#d8343a") if x % 3 else Color("#a82028"))
			for y in range(16, 19):
				_px(im, 10, y, Color("#d8343a"))
				_px(im, 9, y, o, true)
		"crown", "crown96":
			if helm_on:
				return
			var g := Color("#f2c84a") if id == "crown" else Color("#ffe27a")
			var gd := Color("#b07a1e")
			for x in range(12, 19):
				_px(im, x, 5, g)
				_px(im, x, 4, gd if x % 2 else g)
			for x in [12, 15, 18]:
				_px(im, x, 3, g)
				_px(im, x, 2, o, true)
			_px(im, 15, 4, Color("#d8343a") if id == "crown" else Color("#7fd6ff"))
			if id == "crown96":
				_px(im, 12, 4, Color("#ff6a4a"))
				_px(im, 18, 4, Color("#8fe08a"))
		"circlet":
			if helm_on:
				return
			for x in range(10, 21):
				_px(im, x, 7, Color("#bfefff") if x % 2 else Color("#7fd6ff"))
			_px(im, 16, 6, Color("#ffffff"))
			_px(im, 16, 5, Color("#7fd6ff"))
		"mask":
			for x in range(13, 21):
				for y in [13, 14]:
					var c := im.get_pixel(x, y)
					if c.a > 0.5 and c.to_html(false) != Color(OUT).to_html(false):
						_px(im, x, y, Color("#2a2836") if y == 13 else Color("#3a3846"))
