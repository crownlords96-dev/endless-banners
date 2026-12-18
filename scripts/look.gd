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
	# Crown Treasury leaders (scripts/treasury.gd)
	"dawn": ["Dawnbreaker Plate", "#f4ead2", "#8a6a3a", "#f6d77a", "ldr_aldric"],
	"storm": ["Stormrider Mail", "#2e4a7a", "#1e2a44", "#cfe4ff", "ldr_valka"],
	"lion": ["Lionheart Tabard", "#b8282e", "#4a2a1a", "#f2c84a", "ldr_tariq"],
	"jade": ["Jade Gate Silk", "#2fa86a", "#1e3a2a", "#ffc8e0", "ldr_mei"],
	"dune": ["Sandstorm Robes", "#d8a85a", "#6a4a2a", "#3a8ad8", "ldr_harun"],
	"glacier": ["Frostspear Furs", "#bfe4ff", "#3a5a8a", "#ffffff", "ldr_ingrid"],
	"falcon": ["Falcon-Eye Leathers", "#6a8a3a", "#3a2a1a", "#e8d8a0", "ldr_saba"],
	"nightshade": ["Nightshade Hood", "#3a2a4e", "#16121e", "#c58cff", "ldr_rook"],
	"ironking": ["Iron King Plate", "#7a808e", "#3a3a44", "#f2c84a", "ldr_bastion"],
	"obsidian": ["Obsidian Shell", "#221c2e", "#0e0a14", "#d84ae8", "ldr_obsidian"],
}
# cloak: light, dark
const CLOAKS := {
	"none": ["No cloak", "", "", ""],
	"brown": ["Traveller's Cloak", "#8a6239", "#5a3a22", ""],
	"red": ["Royal Red Cloak", "#c8343a", "#7e1e26", "royal"],
	"night": ["Night Cloak", "#3a2e5a", "#1e1830", "shadow"],
	"fur": ["White Fur Cloak", "#f4f4f8", "#b8c0d0", "frost"],
	"gold": ["Golden Cloak", "#f2c84a", "#b07a1e", "crown96"],
	"dawn": ["Sunrise Cloak", "#e8443a", "#a8281e", "ldr_aldric"],
	"storm": ["Thunderhead Cloak", "#4c6aa8", "#26345a", "ldr_valka"],
	"lion": ["Lion's Mane Cloak", "#d89a3a", "#8a5a1e", "ldr_tariq"],
	"jade": ["Blossom Sash", "#ff9ac8", "#c8588a", "ldr_mei"],
	"dune": ["Dune Mantle", "#f2dca8", "#b0864a", "ldr_harun"],
	"glacier": ["Snowfall Cloak", "#e8f6ff", "#9ab8d8", "ldr_ingrid"],
	"falcon": ["Falcon Feather Cape", "#8a6a3a", "#4a3a22", "ldr_saba"],
	"nightshade": ["Nightshade Cloak", "#2a1e3a", "#120c1a", "ldr_rook"],
	"ironking": ["Kingsguard Cloak", "#8a2a2a", "#4a1414", "ldr_bastion"],
	"void": ["Void Cloak", "#4a2a7a", "#1e0e3a", "ldr_obsidian"],
}
const ACCS := {
	"none": ["None", ""],
	"scarf": ["Red Scarf", "starter"],
	"crown": ["Gold Crown", "royal"],
	"circlet": ["Frost Circlet", "frost"],
	"mask": ["Shadow Mask", "shadow"],
	"crown96": ["Crown of 96", "crown96"],
	"sun_crown": ["Sun Crown", "ldr_aldric"],
	"storm_circlet": ["Storm Circlet", "ldr_valka"],
	"lion_crown": ["Lion Crown", "ldr_tariq"],
	"jade_circlet": ["Jade Circlet", "ldr_mei"],
	"sand_circlet": ["Desert Circlet", "ldr_harun"],
	"ice_crown": ["Ice Crown", "ldr_ingrid"],
	"feather_circlet": ["Falcon Circlet", "ldr_saba"],
	"night_circlet": ["Night Circlet", "ldr_rook"],
	"iron_crown": ["Iron Crown", "ldr_bastion"],
	"void_crown": ["Void Crown", "ldr_obsidian"],
}
# drawn head pieces on the painted art: shape, main, dark, gem
const ACC_ART := {
	"crown": ["crown", "#f2c84a", "#b07a1e", "#d8343a"],
	"crown96": ["crown", "#ffe27a", "#b07a1e", "#7fd6ff"],
	"circlet": ["circlet", "#bfe8ff", "#5aa8e8", "#7fd6ff"],
	"sun_crown": ["crown", "#fff6c8", "#d8a02a", "#ff8a2a"],
	"storm_circlet": ["circlet", "#e8f4ff", "#4c6aa8", "#fff27a"],
	"lion_crown": ["crown", "#f2c84a", "#8a4a10", "#c8343a"],
	"jade_circlet": ["circlet", "#a8f0c8", "#2fa86a", "#ff9ac8"],
	"sand_circlet": ["circlet", "#f2dca8", "#b0864a", "#3a8ad8"],
	"ice_crown": ["crown", "#ffffff", "#7fb8e8", "#a8e4ff"],
	"feather_circlet": ["circlet", "#e8d8a0", "#6a8a3a", "#5fd16a"],
	"night_circlet": ["circlet", "#7a5aa8", "#2a1a4a", "#c58cff"],
	"iron_crown": ["crown", "#c8ccd8", "#5a5e6a", "#f2c84a"],
	"void_crown": ["crown", "#4a2a7a", "#16081e", "#ff5ad8"],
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

# face: features of the hero's people (drawn art per class); hair colour that suits it
const FACES := {
	"western": ["Western", "ginger"],
	"arab": ["Arab", "black"],
	"persian": ["Persian", "black"],
	"somali": ["Somali", "black"],
	"chinese": ["Chinese", "black"],
	"russian": ["Russian", "blond"],
}
const FACE_ORDER := ["arab", "persian", "somali", "chinese", "russian", "western"]
# faces drawn with fair skin, which the skin colour choice can tint
const FAIR_FACES := ["western", "russian", "chinese"]
const BEARDS := {
	"none": ["No beard", ""],
	"stubble": ["Stubble", ""],
	"goatee": ["Goatee", ""],
	"short": ["Short beard", ""],
	"full": ["Full beard", ""],
}

static func default_look() -> Dictionary:
	return {"hair": "short", "hairc": "ginger", "skin": "fair", "outfit": "teal", "cloak": "none", "acc": "none", "helm": true, "face": "western", "beard": "none"}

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
		return unit_art("hero_knight")
	var eq: Dictionary = Data.S["eq"]
	var gear := {}
	for sl in ["weapon", "armor", "helm", "charm"]:
		gear[sl] = -1 if eq.get(sl) == null else int(eq[sl]["rar"])
	return build(String(Data.S["cls"]), get_look(), gear)

const ART := "res://assets/art/units/%s.png"

## Drawn high-resolution art of a unit ("hero_knight", "foe_spears"...), cached.
## the enemy of a class for one battle: its own foe_<cls>, or a character Yahya
## put in the game from the Rig Editor ("In the game: Enemy", RigTweaks "_game")
static func foe_art(cls: String) -> Texture2D:
	var own := "foe_" + cls
	var pool := []
	if String(EditIO.tweaks().get(own, {}).get("_game", {}).get("role", "enemy")) != "off":
		pool.append(own)
	for id in EditIO.tweaks():
		var g: Dictionary = EditIO.tweaks()[id].get("_game", {})
		if id != own and g.get("role", "") == "enemy" and g.get("cls", "") == cls and RigData.RIGS.has(id):
			pool.append(id)
	if pool.is_empty():
		pool.append(own)
	var id: String = pool.pick_random()
	if ResourceLoader.exists(ART % id):
		return unit_art(id)
	return rig_art(id)


## A named character's picture: its drawn art if there is one, else its rig.
static func char_art(id: String) -> Texture2D:
	if ResourceLoader.exists(ART % id):
		return unit_art(id)
	return rig_art(id)


## a stand-in picture for a rig-only character (no portrait art): the puppet
## sees art_id and draws the rig
static func rig_art(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var tex := ImageTexture.create_from_image(Image.create(256, 256, false, Image.FORMAT_RGBA8))
	tex.set_meta("art_id", id)
	_cache[id] = tex
	return tex


static func unit_art(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var tex: Texture2D = load(ART % id)
	if tex != null:
		tex.set_meta("art_id", id)
	_cache[id] = tex
	return tex

# Beards are painted once on the knight (beard_<style>.png, cut at BEARD_FIT.beards)
# and fitted onto each face: a knight pixel p lands at p * s + (dx, dy), at[id] = [dx, dy, s].
const BEARD_FIT := {
	"beards": {"stubble": [186, 60], "goatee": [200, 58], "short": [186, 56], "full": [186, 48]},
	"at": {
		"hero_infantry": [-68.0, 0.0, 1.0],
		"hero_infantry_arab": [-71.0, 0.0, 1.0],
		"hero_infantry_chinese": [-69.0, 0.0, 1.0],
		"hero_infantry_persian": [-71.0, 0.0, 1.0],
		"hero_infantry_russian": [-59.25, 1.4, 0.95],
		"hero_infantry_somali": [-70.0, 0.0, 1.0],
		"hero_knight": [0.0, 0.0, 1.0],
		"hero_knight_arab": [0.0, 0.0, 1.0],
		"hero_knight_chinese": [0.0, 0.0, 1.0],
		"hero_knight_persian": [-2.0, 0.0, 1.0],
		"hero_knight_russian": [0.0, 0.0, 1.0],
		"hero_knight_somali": [0.0, 0.0, 1.0],
		"hero_shooters": [3.75, 17.4, 0.95],
		"hero_shooters_arab": [8.25, 17.96, 0.93],
		"hero_shooters_chinese": [8.25, 17.96, 0.93],
		"hero_shooters_persian": [8.25, 17.96, 0.93],
		"hero_shooters_russian": [8.25, 17.96, 0.93],
		"hero_shooters_somali": [8.25, 17.96, 0.93],
		"hero_spears": [11.25, -1.4, 1.05],
		"hero_spears_arab": [21.0, 1.0, 1.0],
		"hero_spears_chinese": [21.0, 2.0, 1.0],
		"hero_spears_persian": [11.25, -1.4, 1.05],
		"hero_spears_russian": [10.25, -2.4, 1.05],
		"hero_spears_somali": [15.75, 0.16, 1.03],
	},
}

static func _beard_fit() -> Dictionary:
	return BEARD_FIT

## the display picture Yahya set in the Rig Editor (Display picture...), or null
static func display_art(id: String) -> Texture2D:
	var p := "res://assets/art/display/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null


## One-piece card picture (character + hall drawn together in Gemini),
## assets/art/display/<id>_card.png: replaces the hall and the figure on commander cards.
static func card_art(id: String) -> Texture2D:
	var p := "res://assets/art/display/%s_card.png" % id
	return load(p) if ResourceLoader.exists(p) else null


static func has_art(id: String) -> bool:
	return ResourceLoader.exists(ART % id)

static func build(cls: String, look: Dictionary, gear: Dictionary) -> Texture2D:
	if has_art("hero_" + cls):
		return _build_art(cls, look, gear)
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

# typical colours in the drawn hero art, matched by hue (hue range, min sat, value ref)
const ART_TUNIC := [0.42, 0.56, 0.18, 0.5]
const ART_PANTS := [0.70, 0.93, 0.15, 0.45]

## Recolour drawn art by hue (tunic, trousers, trim, hair, skin), tint visible
## Armory signature weapons (not infantry) that are swords and show in the rig's hand.
const RIG_BLADES := ["sunforged_longsword"]

## gear by rarity and put crowns on the head.
## The other player's hero in an online duel, from the Arena server's hero card
## (look, gear, cmdr, sig, wsk): drawn like this phone draws its own hero, but
## with the other player's commander, signature weapon and weapon finish.
static var who: Dictionary = {}
static func opp_texture(cls: String, hero: Dictionary) -> Texture2D:
	var look = hero.get("look", {})
	if typeof(look) != TYPE_DICTIONARY or (look as Dictionary).is_empty():
		look = default_look()
	var gear := {}
	var g0 = hero.get("gear", {})
	for sl in ["weapon", "armor", "helm", "charm"]:
		gear[sl] = int(g0.get(sl, -1)) if typeof(g0) == TYPE_DICTIONARY else -1
	who = {"cls": cls, "cmdr": String(hero.get("cmdr", "")), "sig": String(hero.get("sig", "")), "wsk": String(hero.get("wsk", ""))}
	var t := build(cls, look, gear)
	who = {}
	return t

static func _build_art(cls: String, look: Dictionary, gear: Dictionary) -> Texture2D:
	# the infantry's chosen civilisation sword goes into the rig's hand
	var blade := ""
	if not who.is_empty():
		var sid := String(who.get("sig", ""))
		var sw: Dictionary = Data.arm_find(sid) if sid != "" and Data.arm_cls(sid) == cls else {}
		if not sw.is_empty() and (cls == "infantry" or sid in RIG_BLADES or sw.get("hand", false)):
			blade = Data.arm_icon(sw)
	elif Data.S != null and cls == "infantry":
		var sw: Dictionary = Data.sword()
		if not sw.is_empty():
			blade = Data.sword_icon(sw)
	elif Data.S != null and (Data.sig_id(cls) in RIG_BLADES or Data.sig(cls).get("hand", false)):
		# signature swords drawn upright go into the rig's hand too
		# ("hand" is set in the Rig Editor's Weapons list)
		blade = Data.arm_icon(Data.sig(cls))
	# Crown Treasury weapon finish for this class
	var wsk := String(look["wsk"]) if look.has("wsk") else Treasury.skin_of(cls)
	if not who.is_empty() and not look.has("wsk"):
		wsk = String(who.get("wsk", "")) if Treasury.WSKINS.has(String(who.get("wsk", ""))) else ""
	# the player's own commander is part of the key too: a hero made earlier in the
	# same session (another commander, or none) kept showing in battle (Yahya, Dec 18)
	var own := ""
	if who.is_empty() and Data.S != null and String(Data.S.get("cls", "")) == cls:
		own = "me:%s:%s" % [String(Data.S.get("cmdr", "")), String(look.get("leader", ""))]
	var key := "art|%s|%s|%s|%s|%s|%s" % [cls, str(look), str(gear), blade, wsk, String(who.get("cmdr", "-")) if not who.is_empty() else own]
	if _cache.has(key):
		return _cache[key]
	# an Ascendant champion is a whole drawn hero with their own rig and weapon
	var champ := Treasury.champ_for(look, cls)
	if not who.is_empty():
		# the other player's phone already checked they own this champion
		var lid := String(look.get("leader", ""))
		champ = lid if Treasury.is_champ(lid) and String(Treasury.LEADERS[lid]["cls"]) == cls else ""
	if champ != "":
		var crig := Treasury.rig_of(champ)
		if has_art(crig):
			return unit_art(crig)
		if Rig.has_rig(crig):
			return rig_art(crig)
	# the account's civilization commander (a Rig Editor character, role "hero")
	var cid := ""
	if not who.is_empty():
		cid = String(who.get("cmdr", ""))
	elif Data.S != null and String(Data.S.get("cls", "")) == cls:
		cid = String(Data.S.get("cmdr", ""))
	if cid != "":
		if has_art(cid):
			return unit_art(cid)
		if Rig.has_rig(cid):
			return rig_art(cid)
	var face := String(look.get("face", "western"))
	var aid := "hero_" + cls
	if face != "western" and has_art("hero_%s_%s" % [cls, face]):
		aid = "hero_%s_%s" % [cls, face]
	var rig_tex: Texture2D = null
	if aid == "hero_" + cls and Rig.has_rig(aid):
		rig_tex = _rig_art(aid, look, gear, wsk)
	var im := unit_art(aid).get_image()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	# beard: painted once on the knight, fitted onto each face (beard_fit.json),
	# in hair colour (recoloured below with the hair)
	var beard := String(look.get("beard", "none"))
	var fit := _beard_fit()
	if beard != "none" and has_art("beard_" + beard) and fit.get("at", {}).has(aid):
		var bl := unit_art("beard_" + beard).get_image()
		bl.convert(Image.FORMAT_RGBA8)
		var at: Array = fit["at"][aid]
		var org: Array = fit["beards"][beard]
		var sc := float(at[2])
		if not is_equal_approx(sc, 1.0):
			bl.resize(maxi(1, roundi(bl.get_width() * sc)), maxi(1, roundi(bl.get_height() * sc)), Image.INTERPOLATE_BILINEAR)
		if String(look.get("hairc", "ginger")) != "ginger":
			var hcol := Color(HAIR_COLORS.get(String(look.get("hairc", "ginger")), HAIR_COLORS["ginger"])[1])
			for by in bl.get_height():
				for bx in bl.get_width():
					var bc := bl.get_pixel(bx, by)
					if bc.a > 0.0:
						var nb := _shift(hcol, bc.s / 0.8, bc.v / 0.85)
						nb.a = bc.a
						bl.set_pixel(bx, by, nb)
		var pos := Vector2i(roundi(float(org[0]) * sc + float(at[0])), roundi(float(org[1]) * sc + float(at[1])))
		im.blend_rect(bl, Rect2i(Vector2i.ZERO, bl.get_size()), pos)
	var hc: Array = HAIR_COLORS.get(String(look.get("hairc", "ginger")), HAIR_COLORS["ginger"])
	var sk: Array = SKINS.get(String(look.get("skin", "fair")), SKINS["fair"])
	var of: Array = OUTFITS.get(String(look.get("outfit", "teal")), OUTFITS["teal"])
	var do_hair := String(look.get("hairc", "ginger")) != "ginger"
	var do_skin := String(look.get("skin", "fair")) != "fair" and face in FAIR_FACES
	var do_fit := String(look.get("outfit", "teal")) != "teal"
	var rar := {"weapon": int(gear.get("weapon", -1)), "armor": int(gear.get("armor", -1)), "helm": int(gear.get("helm", -1))}
	var do_metal := int(rar["weapon"]) >= 1 or int(rar["armor"]) >= 1 or int(rar["helm"]) >= 1
	if do_hair or do_skin or do_fit or do_metal or wsk != "":
		var tun := Color(of[1])
		var pan := Color(of[2])
		var trm := Color(of[3])
		var hair := Color(hc[1])
		var skin := Color(sk[1])
		# darker faces have orange-brown skin close to the orange hair: keep the
		# hair colour off the face, using the fair-skinned art of the class as a map
		var face_mask := PackedByteArray()
		if do_hair and not face in FAIR_FACES:
			face_mask = _face_mask(cls, w, h)
		for y in h:
			for x in w:
				var c := im.get_pixel(x, y)
				if c.a < 0.05:
					continue
				var hh := c.h
				var ss := c.s
				var vv := c.v
				var fy := float(y) / h
				var nc := c
				if do_fit and ss > ART_TUNIC[2] and hh > ART_TUNIC[0] and hh < ART_TUNIC[1]:
					nc = _shift(tun, ss / 0.6, vv / ART_TUNIC[3])
				elif do_fit and ss > ART_PANTS[2] and hh > ART_PANTS[0] and hh < ART_PANTS[1]:
					nc = _shift(pan, ss / 0.5, vv / ART_PANTS[3])
				elif do_fit and hh > 0.09 and hh < 0.18 and ss > 0.12 and ss < 0.5 and vv > 0.72:
					nc = _shift(trm, ss / 0.3, vv / 0.9)
				elif do_hair and fy < 0.32 and (hh < 0.11 or hh > 0.97) and ss > 0.68 and vv > 0.42 and (face_mask.is_empty() or face_mask[y * w + x] == 0):
					nc = _shift(hair, ss / 0.8, vv / 0.85)
				elif do_skin and fy < 0.4 and hh > 0.03 and hh < 0.12 and ss > 0.18 and ss <= 0.5 and vv > 0.62:
					nc = _shift(skin, ss / 0.38, vv / 0.93)
				elif wsk != "" and ss < 0.14 and vv > 0.4 and float(x) / w > 0.62 and fy >= 0.3:
					nc = Treasury.skin_pixel(c, wsk)
				elif do_metal and ss < 0.14 and vv > 0.4:
					var part := "armor"
					if float(x) / w > 0.62:
						part = "weapon"
					elif fy < 0.3:
						part = "helm"
					var r: int = rar[part]
					if r >= 1:
						var rc := Color(RAR_METAL[mini(4, r)][1])
						nc = Color.from_hsv(rc.h, minf(1.0, rc.s * 0.7 + ss), vv, c.a)
				if nc != c:
					nc.a = c.a
					im.set_pixel(x, y, nc)
	_art_acc(im, String(look.get("acc", "none")))
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	tex.set_meta("art_id", aid)
	if rig_tex != null:
		tex.set_meta("rig_tex", rig_tex)
		# village walk views wear the same colours
		for v in ["f", "b"]:
			var vid := "%s_%s" % [aid, v]
			if Rig.has_rig(vid):
				tex.set_meta("rig_tex_" + v, _rig_art(vid, look, gear, wsk))
		if blade != "" and ResourceLoader.exists(blade):
			tex.set_meta("rig_weapon", Treasury.skin_texture(load(blade), wsk))
	_cache[key] = tex
	return tex

## The hero's cut-out rig atlas with the same recolours as the picture: here
## every part is known, so hair is only changed on the head and the rarity
## metal goes by part (weapon, head = helm, the rest = armour).
static func _rig_art(aid: String, look: Dictionary, gear: Dictionary, wsk := "") -> Texture2D:
	var base: Texture2D = load("res://assets/art/rigs/%s.png" % aid)
	var hc: Array = HAIR_COLORS.get(String(look.get("hairc", "ginger")), HAIR_COLORS["ginger"])
	var sk: Array = SKINS.get(String(look.get("skin", "fair")), SKINS["fair"])
	var of: Array = OUTFITS.get(String(look.get("outfit", "teal")), OUTFITS["teal"])
	var do_hair := String(look.get("hairc", "ginger")) != "ginger"
	var do_skin := String(look.get("skin", "fair")) != "fair"
	var do_fit := String(look.get("outfit", "teal")) != "teal"
	var rar := {"weapon": int(gear.get("weapon", -1)), "armor": int(gear.get("armor", -1)), "helm": int(gear.get("helm", -1))}
	var do_metal := int(rar["weapon"]) >= 1 or int(rar["armor"]) >= 1 or int(rar["helm"]) >= 1
	if not (do_hair or do_skin or do_fit or do_metal or wsk != ""):
		return base
	var im := base.get_image()
	im.convert(Image.FORMAT_RGBA8)
	var tun := Color(of[1])
	var pan := Color(of[2])
	var trm := Color(of[3])
	var hair := Color(hc[1])
	var skin := Color(sk[1])
	for p in RigData.RIGS[aid]["parts"]:
		var n := String(p["n"])
		var r: Array = p["rect"]
		var metal := "weapon" if n == "weapon" else ("helm" if n == "head" else "armor")
		var mr: int = rar[metal]
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				var c := im.get_pixel(x, y)
				if c.a < 0.05:
					continue
				var hh := c.h
				var ss := c.s
				var vv := c.v
				var nc := c
				if wsk != "" and n == "weapon":
					nc = Treasury.skin_pixel(c, wsk)
				elif do_hair and n == "head" and (hh < 0.11 or hh > 0.97) and ss > 0.62 and vv > 0.35:
					nc = _shift(hair, ss / 0.8, vv / 0.85)
				elif do_skin and n == "head" and hh > 0.03 and hh < 0.12 and ss > 0.18 and ss <= 0.55 and vv > 0.6:
					nc = _shift(skin, ss / 0.38, vv / 0.93)
				elif do_fit and n != "weapon" and n != "head" and ss > ART_TUNIC[2] and hh > ART_TUNIC[0] and hh < ART_TUNIC[1]:
					nc = _shift(tun, ss / 0.6, vv / ART_TUNIC[3])
				elif do_fit and n != "weapon" and ss > ART_PANTS[2] and hh > ART_PANTS[0] and hh < ART_PANTS[1]:
					nc = _shift(pan, ss / 0.5, vv / ART_PANTS[3])
				elif do_fit and n != "weapon" and n != "head" and hh > 0.09 and hh < 0.18 and ss > 0.12 and ss < 0.5 and vv > 0.72:
					nc = _shift(trm, ss / 0.3, vv / 0.9)
				elif mr >= 1 and ss < 0.14 and vv > 0.4:
					var rc := Color(RAR_METAL[mini(4, mr)][1])
					nc = Color.from_hsv(rc.h, minf(1.0, rc.s * 0.7 + ss), vv, c.a)
				if nc != c:
					nc.a = c.a
					im.set_pixel(x, y, nc)
	return ImageTexture.create_from_image(im)

## 1 where the face (skin) of this class's art is, grown by a few pixels.
static func _face_mask(cls: String, w: int, h: int) -> PackedByteArray:
	var key := "mask|%s|%d" % [cls, w]
	if _cache.has(key):
		return _cache[key]
	var m := PackedByteArray()
	m.resize(w * h)
	var rid := "hero_%s_chinese" % cls
	if not has_art(rid):
		rid = "hero_" + cls
	var ref := unit_art(rid).get_image()
	ref.convert(Image.FORMAT_RGBA8)
	var ox := (ref.get_width() - w) / 2
	var lim := int(h * 0.4)
	var hits: Array[Vector2i] = []
	for y in mini(lim, ref.get_height()):
		for x in w:
			var rx := x + ox
			if rx < 0 or rx >= ref.get_width():
				continue
			var c := ref.get_pixel(rx, y)
			if c.a > 0.5 and c.h > 0.02 and c.h < 0.13 and c.s > 0.12 and c.s < 0.55 and c.v > 0.55:
				hits.append(Vector2i(x, y))
	for p in hits:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var qx := p.x + dx
				var qy := p.y + dy
				if qx >= 0 and qy >= 0 and qx < w and qy < h:
					m[qy * w + qx] = 1
	_cache[key] = m
	return m

## Target colour with the source pixel's shading (saturation and value ratios).
static func _shift(t: Color, sk: float, vk: float) -> Color:
	return Color.from_hsv(t.h, clampf(t.s * sk, 0.0, 1.0), clampf(t.v * vk, 0.0, 1.0))

static func _art_acc(im: Image, id: String) -> void:
	if not ACC_ART.has(id):
		return
	var aa: Array = ACC_ART[id]
	var w := im.get_width()
	var h := im.get_height()
	# top of the head: first rows with something in the middle of the picture
	var top := -1
	var sx := 0.0
	var n := 0
	for y in int(h * 0.4):
		for x in range(int(w * 0.25), int(w * 0.75)):
			if im.get_pixel(x, y).a > 0.5:
				if top < 0:
					top = y
				if y < top + 8:
					sx += x
					n += 1
		if top >= 0 and y >= top + 8:
			break
	if n == 0:
		return
	var cx := int(sx / n)
	var cw := int(w * 0.17)
	var o := Color("#3a2410")
	if String(aa[0]) == "circlet":
		var by := top + int(h * 0.06)
		for x in range(cx - cw / 2, cx + cw / 2):
			for y in range(by, by + 3):
				_px(im, x, y, Color(String(aa[1])) if y == by else Color(String(aa[2])))
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if absi(dx) + absi(dy) <= 3:
					_px(im, cx + dx, by + 1 + dy, Color(String(aa[3])) if absi(dx) + absi(dy) < 3 else o)
		return
	var g := Color(String(aa[1]))
	var gd := Color(String(aa[2]))
	var ch := int(h * 0.045)
	var base := top + 2
	var x0 := cx - cw / 2
	for x in range(x0 - 1, x0 + cw + 1):
		for y in range(base - ch - 1, base + 2):
			var lx := x - x0
			var inside := lx >= 0 and lx < cw and y <= base
			# three spikes on top of the band
			var spike := false
			for sp in [0, cw / 2, cw - 1]:
				var d := absi(lx - sp)
				if y < base - ch / 2 and d <= (y - (base - ch)) / 2:
					spike = true
			if inside and (y >= base - ch / 2 or spike):
				_px(im, x, y, gd if y == base or y == base - ch / 2 else g)
	var gem := Color(String(aa[3]))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_px(im, cx + dx, base - ch / 4 + dy, gem)
