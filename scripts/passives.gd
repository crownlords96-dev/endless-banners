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
	"foe_arslan": [["Lion's Bite", "every3"], ["Crimson Mane", "low_hp_dr"], ["Lion's Roar", "foe_slow"]],
	"foe_osman": [["Founder's Blade", "crit"], ["Roots of the Dream Tree", "regen"], ["Gift of the Tribes", "potion"]],
	"foe_tarkhan_attila": [["Hunt the Wounded", "execute"], ["Steppe Rider", "dodge"], ["Ashen Sky", "drain"]],
	"foe_caesar": [["I Came, I Saw", "first_hit"], ["Legion Shield", "dr"], ["Imperial Command", "en_hit"]],
	"foe_cassian_scipio": [["Eagle Strike", "crit"], ["Testudo", "low_hp_dr"], ["Tactics of Zama", "foe_slow"]],
	"foe_kazenori": [["Exile's Edge", "execute"], ["Mountain Spirits", "dodge"], ["Wind Step", "en_hit"]],
	"foe_master_wenwu": [["The Unseen Tide", "vs_guard"], ["Still Water", "regen"], ["Art of War", "drain"]],
	"foe_pelias": [["Spear of Thessaly", "every3"], ["Hoplite Shield", "first_taken"], ["Spartan Glare", "drain"]],
	"foe_philip_ii": [["Macedonian Push", "first_hit"], ["Scar of Methone", "low_hp_dr"], ["Gold of Macedon", "potion"]],
	"foe_yi_seong_gye": [["Hundred-Step Shot", "crit"], ["Royal Armor", "dr"], ["Dawn of Joseon", "en_hit"]],
	# the classic class heroes
	"cls:knight": [["Lance Charge", "first_hit"], ["Plate Armor", "dr"], ["Battle Cry", "en_hit"]],
	"cls:infantry": [["Blade Rhythm", "every3"], ["Soldier's Grit", "leech"], ["Shield Bash", "drain"]],
	"cls:spears": [["Long Reach", "vs_guard"], ["Raised Shield", "first_taken"], ["Hold the Line", "foe_slow"]],
	"cls:shooters": [["Steady Aim", "crit"], ["Light Feet", "dodge"], ["Pinning Shot", "drain"]],
	"cls:armored": [["Last Fury", "low_hp_dmg"], ["Spiked Plate", "thorns"], ["Iron Rations", "potion"]],
}

static func list(id: String) -> Array:
	if PAS.has(id):
		return PAS[id]
	return PAS.get("cls:" + Cmdrs.cmdr_cls(id), PAS["cls:knight"])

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

static func icon(id: String, i: int) -> String:
	var own := "res://assets/art/commanders/pas_%s_%d.png" % [id.replace(":", "_"), i]
	if ResourceLoader.exists(own):
		return own
	return "res://assets/art/commanders/talent_%s.png" % String(KINDS[kind(id, i)]["ic"])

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
