class_name Moves
extends RefCounted
## Hero moves: every class has its own move tree of six special combat moves in
## three tiers. A move is learned (and ranked up to 3) with skill points, then put
## into one of the two move buttons of the battle pad ("m1", "m2").
## Ranks live in Data.S["sk"] as "m:<id>", so Meta.points_spent() and the skill
## reset already count them. The two equipped moves are Data.S["moves"].
##
## kind (how the move hits, see battle.gd _move_attack):
##   arc   wide crescent in front          fan   several quick cuts in a fan
##   dash  rush to the foe, sure hit        spin  hits all around the hero
##   wave  rolls along the ground lane      rise  rising cut that stuns
##   sky   bolt from the sky, sure hit      beam  piercing line along the lane
##   slam  overhead blow with a wide ring
##   charge  posed weapon move drawn by the rig (Rig.move_pose("charge")):
##           charge up, sweep (hit 1), drive through (hit 2)
##   twirl   spear spun round in both hands (Rig.move_pose("twirl")): a hit per
##           turn, then a snap forward; also the victory pose once learned
##   rush    spear sprint (Rig.move_pose("rush")): wind-up, run at the foe point
##           first, one pierce that shoves it back (battle._rush_move)
##   leap    spear jump (Rig.move_pose("leap")): leap high, the point is driven
##           into the ground before the foe, a blast that stuns (battle._leap_move)
##   combo   store move (SHOP): chop, rising cut, leap smash, then the sword is
##           thrown, spins in a ring on the foe and flies back (battle._combo_move)
## fx: "water", "storm" or "gold" (the look of the effect); el: element of the hits.
## Original moves and art, inspired by the reference sheets Yahya sends.
## Every weapon has its own moves: the blue water and lightning moves are for the
## sword (Knight, Infantry). Spear, bow and hammer moves come from their own sheets.

## Yahya, Dec 19: the six tree moves sit in the commander's skill slots 2-7
## (Cmdrs.move_at). A slot opens with the commander's stars and the move is then
## rank 1; ranks 2-5 cost gold commander heads (Cmdrs.rank_up). Their ranks are the
## leading commander's. Store moves keep their own rank (bought = 1, heads after).
## The Jump is a fixed battle button, free from player level JUMP_LVL.
const TIER_LVL := [3, 12, 25]
const MAX_RANK := 5
const RANK_BONUS := 0.2   # +20% power per rank after the first

# Store moves: bought in the Store (product id "pid", kept in Data.S["owned"]),
# for the classes in "cls" only. Owning one gives rank 1 without skill points
# (a skill reset keeps it); ranks 2-3 cost points like any move.
const SHOP := [
	{"id": "azure_wrath", "n": "Azure Wrath", "pid": "mv_azure_wrath", "cls": ["knight", "infantry"], "tier": -1, "shop": true, "kind": "combo", "fx": "azure", "el": "ice", "mult": 0.7, "hits": 6, "cost": 5, "cd": 12.0, "stun": 0.8, "d": "Store move. A blue crescent chop, a rising cut and a leaping smash, then the sword is thrown, spins in a ring of light on the foe and flies back."},
]

## The jump (Yahya, Dec 14): sword fighters (knight, infantry) and archers
## (shooters) only. Learned once in the Moves list with a skill point (ranks
## 1-3, +20% air damage per rank), it puts its own Jump button on the battle
## pad (not one of the two move buttons). Strike in the air = an air attack:
## swords cut down on landing, spears thrust down (Yahya, Dec 17: every
## class but Armored jumps), bows loose an arrow from mid-air.
## Rank stored like a move, Data.S["sk"]["m:jump"] (1 point per rank).
const JUMP := {"id": "jump", "n": "Jump", "cls": ["knight", "infantry", "spears", "shooters"], "tier": -1, "kind": "jump", "fx": "gold", "el": "", "mult": 1.5, "hits": 1, "cost": 0, "cd": 1.4, "d": ""}
const JUMP_LVL := 2
const JUMP_MULT := {"sword": 1.5, "bow": 1.2}

static func jump_cls(cls: String) -> bool:
	return cls in JUMP["cls"]

static func jump_bow(cls: String) -> bool:
	return cls == "shooters"

## The air attack's name, per weapon.
static func jump_attack_name(cls: String) -> String:
	if cls == "spears":
		return "Air Thrust"
	return "Air Shot" if jump_bow(cls) else "Air Slash"

## Has the hero learned the jump (and can their weapon use it)?
static func has_jump() -> bool:
	if Data.S == null:
		return false
	return jump_cls(String(Data.S["cls"])) and rank("jump") > 0

static func can_learn_jump() -> bool:
	return false  # the Jump comes free at JUMP_LVL (Yahya, Dec 19)

static func learn_jump() -> void:
	pass

## Damage multiplier of the air attack at the current rank.
static func jump_mult(cls: String) -> float:
	var base := float(JUMP_MULT["bow" if jump_bow(cls) else "sword"])
	return base * (1.0 + RANK_BONUS * maxi(0, rank("jump") - 1))

static func jump_desc(cls: String) -> String:
	var r := maxi(1, rank("jump"))
	var base := float(JUMP_MULT["bow" if jump_bow(cls) else "sword"])
	var dmg := roundi(base * (1.0 + RANK_BONUS * (r - 1)) * 100.0)
	if jump_bow(cls):
		return "Leap into the air: blows along the ground pass under you. Press Strike in the air to loose an arrow down at the foe for %d%% damage. No energy." % dmg
	if cls == "spears":
		return "Leap into the air: blows along the ground pass under you. Press Strike in the air to drive the spear down at the foe for %d%% damage. No energy." % dmg
	return "Leap into the air: blows along the ground pass under you. Press Strike in the air to slash down at the foe for %d%% damage. No energy." % dmg

const TREES := {
	"knight": [
		{"id": "storm_lance", "n": "Storm Lance", "tier": 0, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Charge through the foe on a streak of lightning."},
		{"id": "crescent_ride", "n": "Crescent Ride", "tier": 0, "kind": "arc", "fx": "water", "el": "ice", "mult": 1.15, "hits": 2, "cost": 3, "cd": 5.0, "d": "Two wide crescents of water from the saddle."},
		{"id": "thunder_fan", "n": "Thunder Fan", "tier": 1, "kind": "fan", "fx": "storm", "el": "lightning", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Four crackling cuts spread like a fan."},
		{"id": "tidal_trample", "n": "Tidal Trample", "tier": 1, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "A wave rolls down your lane and crashes into the foe."},
		{"id": "skyfall_charge", "n": "Skyfall Charge", "tier": 2, "kind": "dash", "fx": "storm", "el": "lightning", "mult": 3.5, "hits": 1, "cost": 5, "cd": 9.0, "stun": 1.0, "sky": true, "d": "Charge in as lightning falls on the foe. Stuns."},
		{"id": "maelstrom_gallop", "n": "Maelstrom Gallop", "tier": 2, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.85, "hits": 5, "cost": 5, "cd": 9.0, "d": "Circle in a whirlpool that hits five times."},
	],
	"infantry": [
		{"id": "crescent_tide", "n": "Crescent Tide", "tier": 0, "kind": "arc", "fx": "water", "el": "ice", "mult": 1.15, "hits": 2, "cost": 3, "cd": 5.0, "d": "Two great crescents of water from your blade."},
		{"id": "rising_fang", "n": "Rising Fang", "tier": 0, "kind": "rise", "fx": "storm", "el": "lightning", "mult": 2.0, "hits": 1, "cost": 3, "cd": 6.0, "stun": 1.2, "d": "A rising cut wrapped in lightning. Stuns."},
		{"id": "riptide_spin", "n": "Riptide Spin", "tier": 1, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Spin inside a ring of water, hitting all around."},
		{"id": "static_edge", "n": "Static Edge", "tier": 1, "kind": "fan", "fx": "storm", "el": "lightning", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Four fast cuts that leave sparks in the air."},
		{"id": "maelstrom_blade", "n": "Maelstrom Blade", "tier": 2, "kind": "spin", "fx": "water", "el": "ice", "mult": 0.75, "hits": 6, "cost": 5, "cd": 9.0, "heal": 0.12, "d": "A roaring whirlpool, six hits. Heals you a little."},
		{"id": "heaven_splitter", "n": "Heaven Splitter", "tier": 2, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Raise your sword and split the sky over the foe."},
	],
	"spears": [
		{"id": "sunbolt_sweep", "n": "Sunbolt Sweep", "tier": 0, "kind": "charge", "fx": "gold", "el": "lightning", "mult": 1.5, "hits": 2, "cost": 3, "cd": 7.0, "stun": 0.8, "d": "Charge the spear with golden lightning, sweep a great crescent, then drive it through. Stuns."},
		{"id": "cyclone_twirl", "n": "Cyclone Twirl", "tier": 0, "kind": "twirl", "fx": "gold", "el": "", "mult": 0.75, "hits": 4, "cost": 3, "cd": 6.0, "d": "Spin the spear in both hands: three turns that each strike the foe, then snap it forward. Once learned, your hero twirls it after every victory."},
		{"id": "thunder_pike", "n": "Thunder Pike", "tier": 1, "kind": "beam", "fx": "gold", "el": "lightning", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "Thrust the spear and a bolt of golden lightning flies on down the lane."},
		{"id": "charging_thrust", "n": "Charging Thrust", "tier": 1, "kind": "rush", "fx": "gold", "el": "", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "Lower the spear and sprint at the foe: run it through and drive it back across the field."},
		{"id": "heavens_spear", "n": "Heaven's Spear", "tier": 2, "kind": "sky", "fx": "gold", "el": "lightning", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Point the spear at the sky and a spear of light falls on the foe. Stuns."},
		{"id": "sky_plunge", "n": "Sky Plunge", "tier": 2, "kind": "leap", "fx": "gold", "el": "", "mult": 3.6, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Leap high and drive the spear into the ground before the foe: the blast hits, shakes the earth and stuns."},
	],
	"shooters": [
		{"id": "piercing_arrow", "n": "Piercing Arrow", "tier": 0, "kind": "beam", "fx": "jade", "el": "", "mult": 2.2, "hits": 1, "cost": 3, "cd": 5.0, "d": "Loose one arrow so hard it flies straight through the foe."},
		{"id": "fan_volley", "n": "Fan Volley", "tier": 0, "kind": "fan", "fx": "jade", "el": "", "mult": 0.6, "hits": 5, "cost": 3, "cd": 6.0, "ranged": true, "d": "Five arrows at once, spread like a fan."},
		{"id": "fire_rain", "n": "Fire Rain", "tier": 1, "kind": "sky", "fx": "ember", "el": "fire", "mult": 1.0, "hits": 3, "cost": 4, "cd": 7.0, "d": "Shoot into the sky and burning arrows rain down on the foe."},
		{"id": "frost_snare", "n": "Frost Snare", "tier": 1, "kind": "wave", "fx": "water", "el": "ice", "mult": 2.2, "hits": 1, "cost": 4, "cd": 7.0, "stun": 1.2, "d": "An arrow into the ground: ice bursts up and freezes the foe in place. Stuns."},
		{"id": "storm_arrow", "n": "Storm Arrow", "tier": 2, "kind": "sky", "fx": "storm", "el": "lightning", "mult": 3.0, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.6, "d": "Shoot into the storm clouds: the arrow comes back down as a bolt of lightning. Stuns."},
		{"id": "eagle_shot", "n": "Eagle Shot", "tier": 2, "kind": "beam", "fx": "jade", "el": "", "mult": 3.4, "hits": 1, "cost": 5, "cd": 10.0, "d": "A fully charged arrow that flies like a swooping eagle of light and tears through the foe."},
	],
	"armored": [
		{"id": "ground_slam", "n": "Ground Slam", "tier": 0, "kind": "slam", "fx": "ember", "el": "", "mult": 2.0, "hits": 1, "cost": 3, "cd": 6.0, "stun": 0.8, "d": "Bring the hammer down and crack the ground under the foe. Stuns."},
		{"id": "shield_bash", "n": "Shield Bash", "tier": 0, "kind": "dash", "fx": "ember", "el": "", "mult": 1.8, "hits": 1, "cost": 3, "cd": 6.0, "stun": 1.0, "d": "Charge shield-first and slam it into the foe. Stuns."},
		{"id": "quake_wave", "n": "Quake Wave", "tier": 1, "kind": "wave", "fx": "ember", "el": "", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "Strike the earth and a line of stone spikes bursts down your lane."},
		{"id": "iron_spin", "n": "Iron Spin", "tier": 1, "kind": "spin", "fx": "ember", "el": "", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Swing the hammer around you in a storm of dust, hitting four times."},
		{"id": "meteor_hammer", "n": "Meteor Hammer", "tier": 2, "kind": "sky", "fx": "ember", "el": "fire", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Hurl the hammer skyward and it falls on the foe like a burning meteor. Stuns."},
		{"id": "titans_roar", "n": "Titan's Roar", "tier": 2, "kind": "beam", "fx": "ember", "el": "", "mult": 2.8, "hits": 1, "cost": 5, "cd": 9.0, "stun": 1.5, "heal": 0.1, "d": "A roar that shakes the foe to a standstill and steels you. Stuns and heals a little."},
	],
}

# Ascendant champions (Treasury) bring their own tree in place of the class tree
# while the hero wears them, and a trait that is always on. fx "fx:<effect>" draws
# the move in the champion's Treasury effect colours. Learned ranks are kept per
# move, and the champion's two move buttons are kept apart (S["cmoves"][champ]).
const CHAMP_TREES := {
	"ashkar": [
		{"id": "spirit_cross", "n": "Spirit Cross", "tier": 0, "kind": "arc", "fx": "fx:spirit", "el": "fire", "mult": 1.2, "hits": 2, "cost": 3, "cd": 5.0, "d": "Both sickles cut at once and leave a burning X of spirit-fire."},
		{"id": "ghostfire_rush", "n": "Ghostfire Rush", "tier": 0, "kind": "dash", "fx": "fx:spirit", "el": "fire", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Vanish into teal flame and reappear blades-first at the foe."},
		{"id": "reapers_whirl", "n": "Reaper's Whirl", "tier": 1, "kind": "spin", "fx": "fx:spirit", "el": "fire", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Spin with both sickles out, a wheel of ghost-light."},
		{"id": "soul_harvest", "n": "Soul Harvest", "tier": 1, "kind": "fan", "fx": "fx:spirit", "el": "fire", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "heal": 0.1, "d": "Four quick reaping cuts that pull life back into you."},
		{"id": "twin_moon_execution", "n": "Twin Moon Execution", "tier": 2, "kind": "rise", "fx": "fx:spirit", "el": "fire", "mult": 3.6, "hits": 1, "cost": 5, "cd": 9.0, "stun": 1.0, "d": "Hook the foe with both moons and rip upward. Stuns."},
		{"id": "thousand_ghosts", "n": "Thousand Ghosts", "tier": 2, "kind": "fan", "fx": "fx:spirit", "el": "fire", "mult": 0.7, "hits": 6, "cost": 5, "cd": 9.0, "d": "Six cuts so fast the spirits of the shrine seem to cut with you."},
	],
	"nox": [
		{"id": "comet_thrust", "n": "Comet Thrust", "tier": 0, "kind": "beam", "fx": "fx:comet", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 5.0, "d": "Thrust and a comet flies on down the lane."},
		{"id": "starfall_lunge", "n": "Starfall Lunge", "tier": 0, "kind": "dash", "fx": "fx:comet", "el": "lightning", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Leap at the foe like a falling star."},
		{"id": "orbit_glaive", "n": "Orbit Glaive", "tier": 1, "kind": "spin", "fx": "fx:comet", "el": "lightning", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "The glaive circles you like a moon in orbit."},
		{"id": "meteor_rise", "n": "Meteor Rise", "tier": 1, "kind": "rise", "fx": "fx:comet", "el": "lightning", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "stun": 1.2, "d": "Hurl the foe skyward on the glaive's tip. Stuns."},
		{"id": "supernova_pierce", "n": "Supernova Pierce", "tier": 2, "kind": "beam", "fx": "fx:comet", "el": "lightning", "mult": 1.3, "hits": 3, "cost": 5, "cd": 9.0, "d": "Three thrusts that burst like a dying star."},
		{"id": "falling_star", "n": "Falling Star", "tier": 2, "kind": "sky", "fx": "fx:comet", "el": "lightning", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "stun": 0.8, "d": "Point the glaive at the sky and pull a star down on the foe."},
	],
	"sable": [
		{"id": "crimson_gaze", "n": "Crimson Gaze", "tier": 0, "kind": "beam", "fx": "fx:bloodmoon", "el": "fire", "mult": 2.2, "hits": 1, "cost": 3, "cd": 5.0, "d": "The eye on the staff opens and stares a red beam through the lane."},
		{"id": "blood_rain", "n": "Blood Rain", "tier": 0, "kind": "sky", "fx": "fx:bloodmoon", "el": "fire", "mult": 2.0, "hits": 1, "cost": 3, "cd": 5.0, "d": "Red moonlight falls on the foe like rain."},
		{"id": "moonlit_fan", "n": "Moonlit Fan", "tier": 1, "kind": "fan", "fx": "fx:bloodmoon", "el": "fire", "mult": 0.65, "hits": 5, "cost": 4, "cd": 7.0, "ranged": true, "d": "Five blood-moon orbs spread in a fan."},
		{"id": "eye_of_ruin", "n": "Eye of Ruin", "tier": 1, "kind": "sky", "fx": "fx:bloodmoon", "el": "fire", "mult": 2.8, "hits": 1, "cost": 4, "cd": 7.0, "stun": 0.6, "d": "A great eye opens above the foe and strikes. Stuns."},
		{"id": "red_eclipse", "n": "Red Eclipse", "tier": 2, "kind": "beam", "fx": "fx:bloodmoon", "el": "fire", "mult": 3.7, "hits": 1, "cost": 5, "cd": 9.0, "d": "The moon goes dark and its whole light pours through the lane."},
		{"id": "blood_moon_rising", "n": "Blood Moon Rising", "tier": 2, "kind": "sky", "fx": "fx:bloodmoon", "el": "fire", "mult": 1.3, "hits": 3, "cost": 5, "cd": 9.0, "heal": 0.1, "d": "Three strikes of moonlight. Each one feeds you."},
	],
	"morvane": [
		{"id": "grave_reap", "n": "Grave Reap", "tier": 0, "kind": "arc", "fx": "fx:venom", "el": "ice", "mult": 1.15, "hits": 2, "cost": 3, "cd": 5.0, "d": "Two wide reaps of the scythe, cold as the grave."},
		{"id": "venom_charge", "n": "Venom Charge", "tier": 0, "kind": "dash", "fx": "fx:venom", "el": "ice", "mult": 2.2, "hits": 1, "cost": 3, "cd": 6.0, "d": "Glide at the foe in a cloud of green poison."},
		{"id": "withering_fan", "n": "Withering Fan", "tier": 1, "kind": "fan", "fx": "fx:venom", "el": "ice", "mult": 0.8, "hits": 4, "cost": 4, "cd": 7.0, "d": "Four cuts that wilt whatever they touch."},
		{"id": "blooming_tomb", "n": "Blooming Tomb", "tier": 1, "kind": "wave", "fx": "fx:venom", "el": "ice", "mult": 2.6, "hits": 1, "cost": 4, "cd": 7.0, "d": "Poison flowers burst out of the ground down your lane."},
		{"id": "pale_harvest", "n": "Pale Harvest", "tier": 2, "kind": "spin", "fx": "fx:venom", "el": "ice", "mult": 0.85, "hits": 5, "cost": 5, "cd": 9.0, "heal": 0.12, "d": "Reap all around you five times and drink what you gather."},
		{"id": "garden_of_graves", "n": "Garden of Graves", "tier": 2, "kind": "slam", "fx": "fx:venom", "el": "ice", "mult": 3.4, "hits": 1, "cost": 5, "cd": 9.0, "stun": 1.0, "d": "Drive the scythe into the earth and the dead hold the foe. Stuns."},
	],
	"tharok": [
		{"id": "sand_breaker", "n": "Sand Breaker", "tier": 0, "kind": "wave", "fx": "fx:dunefury", "el": "fire", "mult": 2.0, "hits": 1, "cost": 3, "cd": 5.0, "d": "Smash the ground and a dune rolls down your lane."},
		{"id": "fang_cyclone", "n": "Fang Cyclone", "tier": 0, "kind": "spin", "fx": "fx:dunefury", "el": "fire", "mult": 0.75, "hits": 3, "cost": 3, "cd": 6.0, "d": "Whirl the bone cleaver in a storm of burning sand."},
		{"id": "sunhide_charge", "n": "Sunhide Charge", "tier": 1, "kind": "dash", "fx": "fx:dunefury", "el": "fire", "mult": 2.4, "hits": 1, "cost": 4, "cd": 7.0, "stun": 1.2, "d": "Charge like the sand-wyrm he hunted. Stuns."},
		{"id": "quake_slam", "n": "Quake Slam", "tier": 1, "kind": "slam", "fx": "fx:dunefury", "el": "fire", "mult": 2.8, "hits": 1, "cost": 4, "cd": 7.0, "d": "An overhead blow that cracks the earth in a ring."},
		{"id": "dune_fury", "n": "Dune Fury", "tier": 2, "kind": "wave", "fx": "fx:dunefury", "el": "fire", "mult": 1.9, "hits": 2, "cost": 5, "cd": 9.0, "d": "Two great dunes of fire-sand crash into the foe."},
		{"id": "burning_sun", "n": "Burning Sun", "tier": 2, "kind": "sky", "fx": "fx:dunefury", "el": "fire", "mult": 3.0, "hits": 1, "cost": 5, "cd": 9.0, "immune": 1.5, "d": "Call down the desert sun and stand untouchable in its light."},
	],
}

# Champion traits: always on while the champion is worn (battle.gd reads p["trait"]).
const TRAITS := {
	"ashkar": {"n": "Twin Fury", "d": "Every Strike cuts twice: the second sickle follows for 50% more damage."},
	"nox": {"n": "Starfall", "d": "Every fourth Strike calls a falling star down on the foe."},
	"sable": {"n": "Blood Moon", "d": "Your hits heal you for 8% of the damage they deal."},
	"morvane": {"n": "Grave Venom", "d": "Your hits deal 25% more damage to foes below half health."},
	"tharok": {"n": "Sunhide", "d": "You take 15% less damage from every hit."},
}

static func tree(cls: String) -> Array:
	return TREES.get(cls, [])

## The moves of the commander skill slots 2-7, in tier order: the leading
## commander uses the active tree (a worn champion's), others their weapon's.
static func slot_moves(leading: bool, cls: String) -> Array:
	var src: Array = (CHAMP_TREES[champ()] if leading and champ() != "" else tree(cls))
	var out: Array = src.filter(func(m): return not m.get("shop", false))
	out.sort_custom(func(a, b): return int(a["tier"]) < int(b["tier"]))
	return out.slice(0, 6)

## Commander skill slot (1-6) of an active tree move, 0 when not a slot move.
static func slot_of(id: String) -> int:
	var ms := slot_moves(true, String(Data.S["cls"]) if Data.S != null else "knight")
	for i in ms.size():
		if String(ms[i]["id"]) == id:
			return i + 1
	return 0

## Heads for the next rank of a store move (same price list as the commander skills).
static func shop_rank_cost(id: String) -> int:
	var r := rank(id)
	if r <= 0 or r >= MAX_RANK:
		return 0
	return int(Cmdrs.RANK_COST[r - 1])

## The champion whose tree is active ("" = the class tree).
static func champ() -> String:
	if Data.S == null:
		return ""
	var ch := Treasury.champion()
	return ch if CHAMP_TREES.has(ch) else ""

## The tree the hero uses now: the worn champion's, or the class tree.
static func active_tree() -> Array:
	var ch := champ()
	if ch != "":
		return CHAMP_TREES[ch]
	if Data.S == null:
		return []
	var out: Array = tree(String(Data.S["cls"])).duplicate()
	for m in shop_for(String(Data.S["cls"])):
		if owns(String(m["id"])):
			out.append(m)
	return out

## Store moves a class can use (owned or not).
static func shop_for(cls: String) -> Array:
	return SHOP.filter(func(m): return cls in m["cls"])

## Is this a store move the player has bought? (false for tree moves)
static func owns(id: String) -> bool:
	var m := find(id)
	if not m.get("shop", false) or Data.S == null:
		return false
	return String(m["pid"]) in Data.S.get("owned", [])

## The store move sold under a product id, {} if none.
static func by_pid(pid: String) -> Dictionary:
	for m in SHOP:
		if m["pid"] == pid:
			return m
	return {}

## After a purchase: put the new store move into an empty move button.
static func on_bought(pid: String) -> void:
	var m := by_pid(pid)
	if m.is_empty() or Data.S == null or not in_active(String(m["id"])):
		return
	var eq := equipped()
	if not eq.has(m["id"]):
		for i in eq.size():
			if eq[i] == "":
				eq[i] = m["id"]
				break
		_store(eq)
	Data.save_game()

## The move's main colour: water blue, storm yellow, or the champion effect's hit colour.
static func color(id: String) -> Color:
	var fx := String(find(id).get("fx", "storm"))
	if fx.begins_with("fx:"):
		return Treasury.fx_hit(fx.substr(3))
	if fx == "azure":
		return Color("#7fc8ff")
	return Color("#8fd8ff") if fx == "water" else Color("#fff27a")

## Pad button colours (edge, middle) for a move.
static func pad_cols(id: String) -> Array:
	var fx := String(find(id).get("fx", "storm"))
	if fx.begins_with("fx:"):
		var pal := Treasury.fx_pal(fx.substr(3))
		return [(pal[3] as Color).darkened(0.35), pal[2]]
	if fx == "water":
		return [Color(0.03, 0.12, 0.3), Color(0.2, 0.52, 0.95)]
	if fx == "gold":
		return [Color(0.36, 0.22, 0.04), Color(0.95, 0.72, 0.25)]
	if fx == "jade":
		return [Color(0.03, 0.24, 0.2), Color(0.31, 0.84, 0.69)]
	if fx == "ember":
		return [Color(0.34, 0.12, 0.03), Color(1.0, 0.54, 0.23)]
	if fx == "azure":
		return [Color(0.02, 0.1, 0.36), Color(0.45, 0.8, 1.0)]
	return [Color(0.1, 0.12, 0.32), Color(0.55, 0.78, 1.0)]

static func in_active(id: String) -> bool:
	for m in active_tree():
		if m["id"] == id:
			return true
	return false

static func in_tree(cls: String, id: String) -> bool:
	for m in tree(cls):
		if m["id"] == id:
			return true
	return false

static func find(id: String) -> Dictionary:
	for c in TREES:
		for m in TREES[c]:
			if m["id"] == id:
				return m
	for c in CHAMP_TREES:
		for m in CHAMP_TREES[c]:
			if m["id"] == id:
				return m
	for m in SHOP:
		if m["id"] == id:
			return m
	if id == JUMP["id"]:
		return JUMP
	return {}

## Give back points spent on moves that no longer exist (moves are reworked per weapon).
static func prune() -> void:
	if Data.S == null:
		return
	var sk: Dictionary = Data.S.get("sk", {})
	for k in sk.keys():
		if String(k).begins_with("m:") and find(String(k).substr(2)).is_empty():
			sk.erase(k)

static func rank(id: String) -> int:
	if Data.S == null:
		return 0
	if id == JUMP["id"]:
		return clampi(int(Data.S.get("sk", {}).get("m:jump", 0)), 1 if int(Data.S["lvl"]) >= JUMP_LVL else 0, MAX_RANK)
	var sl := slot_of(id)
	if sl > 0:
		return Cmdrs.rank(Cmdrs.main_id(), sl)
	var r := int(Data.S.get("sk", {}).get("m:" + id, 0))
	if owns(id):
		r += 1  # a bought store move starts at rank 1
	return mini(r, MAX_RANK)

## A tier is open when one of its moves' commander slots is open.
static func tier_open(tier: int) -> bool:
	for m in active_tree():
		if int(m["tier"]) == tier and rank(m["id"]) > 0:
			return true
	return false

static func can_learn(id: String) -> bool:
	var m := find(id)
	if m.is_empty() or not in_active(id) or rank(id) <= 0 or rank(id) >= MAX_RANK:
		return false
	var sl := slot_of(id)
	var cost := Cmdrs.rank_cost(Cmdrs.main_id(), sl) if sl > 0 else shop_rank_cost(id)
	return cost > 0 and Cmdrs.heads() >= cost

## Upgrade a move one rank with gold heads (it must be open first).
static func learn(id: String) -> void:
	if not can_learn(id):
		return
	var sl := slot_of(id)
	if sl > 0:
		Cmdrs.rank_up(Cmdrs.main_id(), sl)
	else:
		var sk: Dictionary = Data.S.get("sk", {})
		Data.S["cm_heads"] = Cmdrs.heads() - shop_rank_cost(id)
		sk["m:" + id] = int(sk.get("m:" + id, 0)) + 1
		Data.S["sk"] = sk
	# the first moves learned go straight into empty buttons
	var eq := equipped()
	if not eq.has(id):
		for i in eq.size():
			if eq[i] == "":
				eq[i] = id
				break
		_store(eq)
	Data.save_game()

## Put open moves into empty battle buttons (after a star opens a commander slot).
static func fill_buttons() -> void:
	if Data.S == null:
		return
	var eq := equipped()
	if not eq.has(""):
		return
	for m in slot_moves(true, String(Data.S["cls"])):
		var id := String(m["id"])
		if rank(id) > 0 and not eq.has(id):
			var e := eq.find("")
			if e < 0:
				break
			eq[e] = id
	_store(eq)

## Save the two move buttons where the active tree keeps them.
static func _store(eq: Array) -> void:
	var ch := champ()
	if ch == "":
		Data.S["moves"] = eq
		return
	if not Data.S.has("cmoves") or typeof(Data.S["cmoves"]) != TYPE_DICTIONARY:
		Data.S["cmoves"] = {}
	Data.S["cmoves"][ch] = eq

## The two move buttons, "" when empty. Moves of another class or no longer learned are dropped.
static func equipped() -> Array:
	var out := ["", ""]
	if Data.S == null:
		return out
	var cur: Array = Data.S.get("moves", [])
	var ch := champ()
	if ch != "":
		var cm = Data.S.get("cmoves", {})
		cur = cm.get(ch, []) if typeof(cm) == TYPE_DICTIONARY else []
	for i in mini(2, cur.size()):
		var id := String(cur[i])
		if rank(id) > 0 and in_active(id):
			out[i] = id
	return out

## Put a move into button slot (0 or 1). A move already in the other slot swaps over.
static func equip(id: String, slot: int) -> void:
	var eq := equipped()
	var other := 1 - slot
	if eq[other] == id:
		eq[other] = eq[slot]
	eq[slot] = id
	_store(eq)
	Data.save_game()

static func power(id: String) -> float:
	var m := find(id)
	return float(m.get("mult", 1.0)) * (1.0 + RANK_BONUS * maxi(0, rank(id) - 1))

static func desc(id: String) -> String:
	var m := find(id)
	var r := maxi(1, rank(id))
	var dmg := roundi(float(m["mult"]) * float(m["hits"]) * (1.0 + RANK_BONUS * (r - 1)) * 100.0)
	var hits := "" if int(m["hits"]) == 1 else " over %d hits" % int(m["hits"])
	return "%s %d%% damage%s · %d energy · %ss" % [String(m["d"]), dmg, hits, int(m["cost"]), Data.fmt(float(m["cd"]))]
