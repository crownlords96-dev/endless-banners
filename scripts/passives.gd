## Commander passive skills (Yahya approved Dec 19): every commander has 3 passives of
## its own, drawn from its story: one ATTACK, one DEFENSE, one TACTIC. They work by
## themselves in battle (no button), only for the commander leading the army.
## They open with commander LEVEL (PAS_LVL) and rank up to 5 with gold heads
## (Cmdrs.RANK_COST, same as the moves). Saved in the commander's "sk" under "p0".."p2".
## Battle side: battle.gd reads unit()["pas"] = {kind: value} (see KINDS).
## Icons: assets/art/commanders/pas_<commander id>_<0..2>.png (Gemini, prompt in
## crown96-commanders/PASSIVE_SKILLS.md); until then a talent icon of the same feel.
class_name Passives

const SLOTS := 3
const PAS_LVL := [10, 30, 50]
const BRANCH := ["Attack", "Defense", "Tactic"]
const BRANCH_C := ["#e0603a", "#4f8fd6", "#b36ad8"]

## kind -> values for ranks 1..5, a sentence with %s for the value, fallback icon.
const KINDS := {
	"low_hp_dmg": {"v": [10, 13, 16, 20, 25], "d": "+%s%% damage while your health is under half.", "ic": "a_wrath"},
	"first_hit": {"v": [40, 55, 70, 85, 100], "d": "Your first hit of every duel deals +%s%% damage.", "ic": "a_edge"},
	"crit": {"v": [4, 5, 6, 8, 10], "d": "+%s%% critical hit chance.", "ic": "a_eye"},
	"execute": {"v": [15, 20, 25, 30, 40], "d": "+%s%% damage against a foe under 30%% health.", "ic": "a_exec"},
	"every3": {"v": [20, 25, 30, 40, 50], "d": "Every third hit deals +%s%% damage.", "ic": "a_relent"},
	"vs_guard": {"v": [15, 20, 25, 30, 40], "d": "+%s%% damage against a guarding foe.", "ic": "a_pierce"},
	"first_taken": {"v": [30, 38, 45, 52, 60], "d": "The first hit you take each duel is reduced by %s%%.", "ic": "d_wall"},
	"low_hp_dr": {"v": [8, 10, 12, 15, 18], "d": "Take %s%% less damage while your health is under half.", "ic": "d_bitter"},
	"dr": {"v": [4, 5, 6, 7, 8], "d": "Take %s%% less damage from every hit.", "ic": "d_plate"},
	"regen": {"v": [1.0, 1.2, 1.5, 1.8, 2.0], "d": "Heal %s%% of your health every 5 seconds.", "ic": "d_heart"},
	"leech": {"v": [3, 4, 5, 6, 8], "d": "Heal %s%% of the damage you deal.", "ic": "a_blood"},
	"thorns": {"v": [8, 10, 12, 15, 18], "d": "Return %s%% of the damage you take to the attacker.", "ic": "d_eye"},
	"dodge": {"v": [4, 5, 6, 8, 10], "d": "%s%% chance to dodge a hit completely.", "ic": "s_flow"},
	"drain": {"v": [10, 12, 15, 18, 22], "d": "%s%% chance that your hit takes 1 energy from the foe.", "ic": "s_thunder"},
	"en_hit": {"v": [10, 12, 15, 18, 22], "d": "%s%% chance to gain 1 energy when your hit lands.", "ic": "s_rage"},
	"foe_slow": {"v": [1.0, 1.5, 2.0, 2.5, 3.0], "d": "The foe's first attack comes %s seconds later.", "ic": "s_calm"},
	"potion": {"v": [10, 15, 20, 25, 30], "d": "Potions heal %s%% more.", "ic": "s_spirit"},
}

## commander id -> [attack, defense, tactic] as [name, kind].
const PAS := {
	"foe_antarah_ibn_shaddad": [["Black Knight's Fury", "low_hp_dmg"], ["Swift as Abjar", "dodge"], ["Poet's Taunt", "drain"]],
	"foe_saladin": [["Charge of Hattin", "first_hit"], ["Patient Sultan", "first_taken"], ["Desert Supply", "potion"]],
	"foe_zaid_ibn_tariq": [["Iron Advance", "vs_guard"], ["Mountain Wall", "dr"], ["Steady Breath", "en_hit"]],
	"foe_baybars": [["Breaker of Krak", "every3"], ["From Slave to Sultan", "low_hp_dr"], ["Swift Post of Cairo", "en_hit"]],
	"foe_arslan": [["Lion's Bite", "every3"], ["Crimson Mane", "low_hp_dr"], ["Lion's Roar", "foe_slow"]],
	"foe_osman": [["Founder's Blade", "crit"], ["Roots of the Dream Tree", "regen"], ["Gift of the Tribes", "potion"]],
	"foe_tarkhan_attila": [["Hunt the Wounded", "execute"], ["Steppe Rider", "dodge"], ["Ashen Sky", "drain"]],
	"foe_caesar": [["I Came, I Saw", "first_hit"], ["Legion Shield", "dr"], ["Imperial Command", "en_hit"]],
	"foe_cassian_scipio": [["Eagle Strike", "crit"], ["Testudo", "low_hp_dr"], ["Tactics of Zama", "foe_slow"]],
	"foe_kazenori": [["Exile's Edge", "execute"], ["Mountain Spirits", "dodge"], ["Wind Step", "en_hit"]],
	"foe_master_wenwu": [["The Unseen Tide", "vs_guard"], ["Still Water", "regen"], ["Art of War", "drain"]],
	"foe_pelias": [["Spear of Thessaly", "every3"], ["Hoplite Shield", "first_taken"], ["Spartan Glare", "drain"]],
	"foe_philip_ii": [["Macedonian Push", "first_hit"], ["Scar of Methone", "low_hp_dr"], ["Gold of Macedon", "potion"]],
	"foe_thutmose_iii": [["Road of Aruna", "first_hit"], ["Siege Wall of Megiddo", "thorns"], ["Seventeen Campaigns", "drain"]],
	"foe_cleopatra": [["Cobra's Kiss", "crit"], ["Daughter of Isis", "regen"], ["Nine Tongues", "drain"]],
	"foe_imhotep": [["Measured Strike", "every3"], ["First Pyramid", "dr"], ["Healer's Scroll", "potion"]],
	"foe_constantine": [["Milvian Bridge", "first_hit"], ["Walls of the New City", "first_taken"], ["One Empire", "en_hit"]],
	"foe_belisarius": [["Trench of Dara", "vs_guard"], ["Last of the Legions", "low_hp_dr"], ["Ride to Carthage", "foe_slow"]],
	"foe_eulji_mundeok": [["No Way Back", "execute"], ["Mountain Fortress", "dr"], ["Poem to the General", "drain"]],
	"foe_kusunoki": [["Falling Logs", "first_hit"], ["Straw Double", "dodge"], ["Flowing Flower", "en_hit"]],
	"foe_cao_cao": [["Strike the Camp", "first_hit"], ["Old Warhorse", "regen"], ["Plums Beyond the Hill", "potion"]],
	"foe_el_cid": [["Champion's Duel", "crit"], ["Rides After Death", "low_hp_dr"], ["My Lord of Two Banners", "en_hit"]],
	"foe_lu_bu": [["Matchless Halberd", "low_hp_dmg"], ["Tiger of the Gate", "thorns"], ["One Arrow Peace", "foe_slow"]],
	"foe_selim": [["Thunder of Chaldiran", "first_hit"], ["Five Days of Sand", "dr"], ["The Grim Order", "foe_slow"]],
	"foe_tariq": [["Night Crossing", "first_hit"], ["Sea Behind Us", "low_hp_dr"], ["Road to Toledo", "en_hit"]],
	"foe_bali_bey": [["Border Raider", "execute"], ["Wolf Skin", "dodge"], ["Faster than News", "en_hit"]],
	"foe_digenes": [["Lion Hunter", "vs_guard"], ["Border Tower", "first_taken"], ["Two Bloods", "leech"]],
	"foe_hwang_jin": [["Twin Blades from the Sea", "every3"], ["Hold the Wall", "low_hp_dr"], ["The Envoy's Warning", "foe_slow"]],
	"foe_zir_salim": [["Brother's Blood", "low_hp_dmg"], ["Night of No Sleep", "leech"], ["Song of Basus", "drain"]],
	"foe_gang_gamchan": [["The River Released", "every3"], ["Seventy Winters", "regen"], ["Storm at Their Back", "foe_slow"]],
	"foe_sejong": [["Six Forts of the North", "vs_guard"], ["Hall of Worthies", "dr"], ["Rain Gauge", "en_hit"]],
	"foe_gorgo": [["Queen's Reply", "crit"], ["With It or On It", "first_taken"], ["Under the Wax", "drain"]],
	"foe_liu_che": [["Beyond the Pass", "crit"], ["Jade Gate", "first_taken"], ["Silk Road", "potion"]],
	"foe_musashi": [["Oar of Ganryu", "first_hit"], ["Sixty Duels", "dodge"], ["Five Rings", "en_hit"]],
	"foe_leonidas": [["Spear Broken, Sword Drawn", "low_hp_dmg"], ["The Hot Gates", "dr"], ["Fight in the Shade", "foe_slow"]],
	"foe_ramesses": [["Alone at Kadesh", "every3"], ["King of Stone", "thorns"], ["The First Peace", "potion"]],
	"foe_paredes": [["Strength of Samson", "vs_guard"], ["Iron Belly", "dr"], ["Tavern Legend", "potion"]],
	"foe_wallace": [["Stirling Bridge", "first_hit"], ["Thistle Skin", "thorns"], ["Horn of the Hills", "en_hit"]],
	"foe_harald": [["Unshorn Oath", "every3"], ["Shield of the Fjord", "dr"], ["Crown of the North", "foe_slow"]],
	"foe_robert_bruce": [["One Blow at Bannockburn", "vs_guard"], ["Schiltron Wall", "first_taken"], ["Patience of the Spider", "regen"]],
	"foe_yi_seong_gye": [["Hundred-Step Shot", "crit"], ["Royal Armor", "dr"], ["Dawn of Joseon", "en_hit"]],
	# the classic class heroes
	"cls:knight": [["Lance Charge", "first_hit"], ["Plate Armor", "dr"], ["Battle Cry", "en_hit"]],
	"cls:infantry": [["Blade Rhythm", "every3"], ["Soldier's Grit", "leech"], ["Shield Bash", "drain"]],
	"cls:spears": [["Long Reach", "vs_guard"], ["Raised Shield", "first_taken"], ["Hold the Line", "foe_slow"]],
	"cls:shooters": [["Steady Aim", "crit"], ["Light Feet", "dodge"], ["Pinning Shot", "drain"]],
	"cls:armored": [["Last Fury", "low_hp_dmg"], ["Spiked Plate", "thorns"], ["Iron Rations", "potion"]],
}

## Yahya's own edits from the Rig Editor's "Commander passives" page
## (tools/passive_editor.gd -> scripts/passive_edits.gd): per commander id, per slot
## "0".."2": {"n": name, "k": kind}. Icons he adds go to EDIT_DIR/pas_<id>_<i>.png.
const EDITS_PATH := "res://scripts/passive_edits.gd"
const EDIT_DIR := "res://assets/art/passives"
static var _e = null

static func edits() -> Dictionary:
	if _e == null:
		_e = {}
		if ResourceLoader.exists(EDITS_PATH) or EditIO.has_override(EDITS_PATH):
			var sc = EditIO.load_script(EDITS_PATH)
			if sc != null:
				_e = (sc.get_script_constant_map().get("E", {}) as Dictionary).duplicate(true)
	return _e

static func use(e: Dictionary) -> void:
	_e = e

## The game's own 3 passives of a commander (before Yahya's edits).
static func base(id: String) -> Array:
	if PAS.has(id):
		return PAS[id]
	return PAS.get("cls:" + Cmdrs.cmdr_cls(id), PAS["cls:knight"])

static func list(id: String) -> Array:
	var b := base(id)
	var ed: Dictionary = edits().get(id, {})
	if ed.is_empty():
		return b
	var out := []
	for i in SLOTS:
		var e: Dictionary = ed.get(str(i), {})
		var n := String(e.get("n", ""))
		var k := String(e.get("k", ""))
		out.append([n if n != "" else String(b[i][0]), k if KINDS.has(k) else String(b[i][1])])
	return out

static func pname(id: String, i: int) -> String:
	return String(list(id)[i][0])

static func kind(id: String, i: int) -> String:
	return String(list(id)[i][1])

static func is_open(id: String, i: int) -> bool:
	return Cmdrs.owned(id) and int(Cmdrs.get_c(id)["lvl"]) >= int(PAS_LVL[i])

static func rank(id: String, i: int) -> int:
	if not is_open(id, i):
		return 0
	return clampi(int(Cmdrs.get_c(id)["sk"].get("p%d" % i, 1)), 1, Cmdrs.MAX_RANK)

static func cost(id: String, i: int) -> int:
	var r := rank(id, i)
	if r <= 0 or r >= Cmdrs.MAX_RANK:
		return 0
	return int(Cmdrs.RANK_COST[r - 1])

static func rank_up(id: String, i: int) -> bool:
	var c := cost(id, i)
	if c <= 0 or Cmdrs.heads() < c:
		return false
	Cmdrs.add_heads(-c)
	Cmdrs.get_c(id)["sk"]["p%d" % i] = rank(id, i) + 1
	return true

static func value(k: String, r: int) -> float:
	if r <= 0 or not KINDS.has(k):
		return 0.0
	return float(KINDS[k]["v"][clampi(r, 1, 5) - 1])

static func fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else ("%.1f" % v)

static func desc(id: String, i: int, r := -1) -> String:
	var k := kind(id, i)
	if r < 0:
		r = maxi(1, rank(id, i))
	return String(KINDS[k]["d"]) % fmt(value(k, r))

static func desc_kind(k: String, r: int) -> String:
	return String(KINDS[k]["d"]) % fmt(value(k, r)) if KINDS.has(k) else ""

static func icon_file(id: String, i: int) -> String:
	return "%s/pas_%s_%d.png" % [EDIT_DIR, id.replace(":", "_"), i]

static func icon(id: String, i: int) -> String:
	var mine := icon_file(id, i)   # added in the Rig Editor
	if EditIO.exists(mine):
		return mine
	var own := "res://assets/art/commanders/pas_%s_%d.png" % [id.replace(":", "_"), i]
	if ResourceLoader.exists(own):
		return own
	return "res://assets/art/commanders/talent_%s.png" % String(KINDS[kind(id, i)]["ic"])

## The icon as a texture: also a picture just added in the editor (not imported yet,
## or saved in the iPad's browser).
static func tex(id: String, i: int) -> Texture2D:
	return PageCfg.tex(icon(id, i))

## Cut a Gemini sheet of 3 icons on green (3 columns x 1 row) into 3 round icons.
## Returns [] when 3 squares can't be found.
static func cut_sheet(im: Image) -> Array:
	if im == null or im.is_empty():
		return []
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_width()
	var h := im.get_height()
	var green := func(c: Color) -> bool: return c.g > 0.7 and c.r < 0.47 and c.b < 0.47
	var runs := []
	var st := -1
	for x in w:
		var n := 0
		for y in range(0, h, 2):
			if not green.call(im.get_pixel(x, y)):
				n += 1
		var on := n > h / 2 * 0.3
		if on and st < 0:
			st = x
		elif not on and st >= 0:
			if x - st > w / 12:
				runs.append([st, x])
			st = -1
	if st >= 0 and w - st > w / 12:
		runs.append([st, w])
	if runs.size() != SLOTS:
		return []
	var out := []
	for r in runs:
		var x0: int = r[0]
		var x1: int = r[1]
		var y0 := -1
		var y1 := -1
		for y in h:
			var n := 0
			for x in range(x0, x1, 2):
				if not green.call(im.get_pixel(x, y)):
					n += 1
			if n > (x1 - x0) / 2 * 0.5:
				if y0 < 0:
					y0 = y
				y1 = y + 1
		if y0 < 0:
			return []
		var m := 6
		var c := im.get_region(Rect2i(x0 + m, y0 + m, x1 - x0 - 2 * m, y1 - y0 - 2 * m))
		out.append(round_icon(c))
	return out

## A square picture as a 128 px round icon (soft edge).
static func round_icon(src: Image) -> Image:
	var c := src.duplicate() as Image
	c.convert(Image.FORMAT_RGBA8)
	var s := mini(c.get_width(), c.get_height())
	c = c.get_region(Rect2i((c.get_width() - s) / 2, (c.get_height() - s) / 2, s, s))
	c.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	for y in 128:
		for x in 128:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(64, 64))
			var a := clampf(64.0 - d, 0.0, 1.0)
			var px := c.get_pixel(x, y)
			px.a *= a
			c.set_pixel(x, y, px)
	return c

## The leading commander's passives for the battle: {kind: value}.
static func battle() -> Dictionary:
	var out := {}
	if Data.S == null:
		return out
	var id := Cmdrs.main_id()
	for i in SLOTS:
		var r := rank(id, i)
		if r > 0:
			var k := kind(id, i)
			out[k] = float(out.get(k, 0.0)) + value(k, r)
	return out
