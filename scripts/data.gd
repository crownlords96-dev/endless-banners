extends Node
## Game data, formulas and save file. Autoloaded as "Data".

const SAVE_PATH := "user://save.json"
const PACKMAX := 16
const POTMAX := 5

const CL := {
	"knight": {"n": "Knight", "hp": 110, "atk": 16, "def": 7, "crit": 8, "g": [12.0, 2.6, 1.1], "sk": "Charge",
		"skd": "A mounted charge for 260% damage that breaks through guard.", "tag": "Fast, hard-hitting cavalry.",
		"wt": "Lance", "wp": ["Lance", "War Lance", "Destrier Lance"], "spd": 0.9, "unit": "Rider"},
	"infantry": {"n": "Infantry", "hp": 125, "atk": 13, "def": 9, "crit": 6, "g": [14.0, 2.2, 1.3], "sk": "Rally",
		"skd": "Heal 30% of your health and gain +30% attack for 3 turns.", "tag": "Steady soldiers who outlast foes.",
		"wt": "Sword", "wp": ["Shortsword", "Arming Sword", "Broadsword"], "spd": 1.4, "unit": "Footman"},
	"spears": {"n": "Spears", "hp": 110, "atk": 14, "def": 8, "crit": 7, "g": [12.0, 2.4, 1.2], "sk": "Brace",
		"skd": "Guard this turn and strike back for 150% when hit.", "tag": "Patient pikes that punish attackers.",
		"wt": "Spear", "wp": ["Spear", "Pike", "Halberd"], "spd": 1.15, "unit": "Spearman"},
	"shooters": {"n": "Shooters", "hp": 92, "atk": 15, "def": 5, "crit": 18, "g": [10.0, 2.7, 0.8], "sk": "Volley",
		"skd": "Loose three arrows for 80% damage each. Each can crit.", "tag": "Fragile archers with deadly crits.",
		"wt": "Bow", "wp": ["Shortbow", "Longbow", "Crossbow"], "spd": 1.6, "unit": "Archer"},
	"armored": {"n": "Armored", "hp": 150, "atk": 11, "def": 13, "crit": 4, "g": [17.0, 1.9, 1.7], "sk": "Iron Wall",
		"skd": "Take no damage this turn, then bash for 130%.", "tag": "Walls of steel that refuse to fall.",
		"wt": "Hammer", "wp": ["Mace", "Warhammer", "Maul"], "spd": 0.85, "unit": "Ironclad"},
}
const ORDER := ["knight", "infantry", "spears", "shooters", "armored"]
const BEATS := {"spears": "knight", "knight": "shooters", "shooters": "infantry", "infantry": "armored", "armored": "spears"}
const LOSES := {"knight": "spears", "shooters": "knight", "infantry": "shooters", "armored": "infantry", "spears": "armored"}
const RAR := [
	{"n": "Common", "c": "#d6d0c2", "m": 1.0},
	{"n": "Rare", "c": "#5fb4ff", "m": 1.3},
	{"n": "Epic", "c": "#c58cff", "m": 1.65},
	{"n": "Legendary", "c": "#f2b03a", "m": 2.1},
	{"n": "Ancient Legendary", "c": "#ff7444", "m": 2.6},
]
const SLOTS := {"weapon": "Weapon", "armor": "Armor", "helm": "Helm", "charm": "Accessory"}
const SLOT_ORDER := ["weapon", "armor", "helm", "charm"]
const BASES := {"armor": ["Gambeson", "Mail Hauberk", "Plate Cuirass"], "helm": ["Cap", "Sallet", "Great Helm"],
	"charm": ["Ring", "Amulet", "Banner Pin", "Signet", "War Horn"]}
const PRE := [["Worn", "Plain", "Sturdy"], ["Fine", "Tempered", "Keen"], ["Runed", "Gilded", "Valiant"]]
const UNIQ := ["Emberfall", "Thornwake", "Duskpiercer", "Galeheart", "Ironvow", "Starwhisper", "Ashen Promise",
	"Kingsfall", "Hollowsong", "Sunder", "Brightmarrow", "Wolfsbane Oath"]
const AFF_KEYS := ["str", "cc", "cd", "hp", "def", "gold", "xp", "leech", "skill", "guard", "start"]
const AFF_GROUP := {"str": "p", "cc": "p", "cd": "p", "hp": "b", "def": "b", "gold": "b", "xp": "b", "leech": "b",
	"skill": "s", "guard": "s", "start": "s"}
const REG := [
	{"n": "Greenmarch Fields", "sky": ["#6fb2e8", "#bfe3f5"], "m": ["#7d9fc0", "#5d8a6e"], "gr": "#5c9e44", "dt": "#8a6a44"},
	{"n": "Ashen Plains", "sky": ["#6e5f72", "#d99a72"], "m": ["#8a6a68", "#5e4a48"], "gr": "#7a6a4a", "dt": "#5e4a38"},
	{"n": "Frostfang Pass", "sky": ["#7aa8d8", "#e6f0f8"], "m": ["#b6c8dc", "#8aa2ba"], "gr": "#dfe9f0", "dt": "#9aaabb"},
	{"n": "Sunken Marsh", "sky": ["#4f6e64", "#b8c690"], "m": ["#4a6658", "#36503f"], "gr": "#4f6a3a", "dt": "#3e4a2c"},
	{"n": "Red Canyon", "sky": ["#d8744c", "#f6d090"], "m": ["#b45a3a", "#86402c"], "gr": "#b0703e", "dt": "#7a4a2a"},
	{"n": "Moonlit Ruins", "sky": ["#141a3a", "#4a4c80"], "m": ["#30345e", "#22264a"], "gr": "#3a4a5a", "dt": "#262f3e"},
]
## Civilizations (Yahya, Dec 14): the account picks one at the start, then one of its
## fixed commanders. Commanders are Rig Editor characters with RigTweaks "_game"
## {"role": "hero", "cls": <class>, "civ": <civ id>}; the five classic heroes stand in
## for every civilization until Yahya has drawn its own.
const CIVS := [
	{"id": "spain", "n": "Spain", "c": "#c8372d", "d": "Castles of the high plains and the iron squares of the tercios."},
	{"id": "china", "n": "China", "c": "#d8402a", "d": "Dragon banners along the great wall and the jade rivers."},
	{"id": "japan", "n": "Japan", "c": "#e86f8e", "d": "Cherry blossom castles and the blades of the samurai."},
	{"id": "korea", "n": "Korea", "c": "#3a6fd0", "d": "Mountain palaces, white tigers and turtle-armoured ships."},
	{"id": "arabia", "n": "Arabia", "c": "#2f9a5a", "d": "Desert riders, golden domes and the oasis cities of the sands."},
	{"id": "ottomans", "n": "Ottomans", "c": "#e0303a", "d": "Tulip gardens, great domes and the janissaries of the sultans."},
	{"id": "byzantium", "n": "Byzantium", "c": "#8a4ad0", "d": "The golden city of the double-headed eagle and its cataphracts."},
	{"id": "sparta", "n": "Sparta", "c": "#b8262a", "d": "Lacedaemon of the bronze shields, the red cloaks and the hoplite phalanx."},
	{"id": "egypt", "n": "Egypt", "c": "#1f5fae", "d": "Pyramids over the Nile, the sun banners of Thebes and the bronze khopesh."},
	{"id": "scotland", "n": "Scotland", "c": "#d39a24", "d": "Misty highlands and grey castles, the red lion banner and the long war axe."},
]
## account level at which the commander can be changed
const CMDR_LVL := 10

const ADJ := ["Bandit", "Rogue", "Hired", "Feral", "Grim", "Hollow", "Ember", "Exiled"]
const BOSSN := ["Varn", "Osric", "Maelis", "Thorne", "Kaida", "Brann", "Yselde", "Morrow", "Halvar", "Sabine"]
const BOSST := ["the Grim", "Ironjaw", "of the Red Vale", "the Unbowed", "Stormcaller", "the Pale"]
const NAMES := ["Aldric", "Seren", "Tamsin", "Rook", "Idris", "Nadia", "Corvin", "Leira", "Bastian", "Zara", "Hakim", "Elowen"]
# Unique effects carried by Legendary and Ancient Legendary items.
# Infantry signature swords: picked when the hero is created (or later in the Hero window).
# A permanent bonus that stays whatever weapon is equipped. "st": stats, "uq": unique effect,
# "el": element used when the equipped weapon has none. Icons: assets/art/swords/sword_NN.png.
const SWORDS := [
	{"id": "dawn", "n": "Dawnblade of Ra", "civ": "Ancient Egypt", "c": "#f2c14e", "st": {"atk": 6, "skill": 6}, "el": "fire",
		"fx": "Solar Flame", "fd": "Hits can set the foe ablaze (Fire), and your skill is 6% stronger.",
		"d": "Gilded bronze carried by the temple guards of Thebes. It is said to hold the first light of the sun."},
	{"id": "gladius", "n": "Legion Gladius", "civ": "Roman Empire", "c": "#d9d9e0", "st": {"atk": 4, "guard": 12}, "uq": "ward",
		"fx": "Testudo", "fd": "The first hit you take in every battle is fully blocked, and Guard blocks 12% more.",
		"d": "The short steel of the legions, made for fighting shoulder to shoulder behind a wall of shields."},
	{"id": "jian", "n": "Jade Serpent Jian", "civ": "Han China", "c": "#4fb38a", "st": {"atk": 4, "crit": 5, "leech": 8},
		"fx": "Serpent's Kiss", "fd": "Heal for 8% of the damage you deal.",
		"d": "A scholar-general's straight sword with a jade-green blade, light and quick as a striking snake."},
	{"id": "oath", "n": "Oathkeeper", "civ": "Frankish Kingdom", "c": "#e0e4ea", "st": {"atk": 7, "hp": 30}, "uq": "execute",
		"fx": "Final Judgement", "fd": "Deal 40% more damage to foes below 30% health.",
		"d": "A broad blade with a crimson cross-guard, sworn upon by the paladins of the Franks."},
	{"id": "damascus", "n": "Damascene Crescent", "civ": "Damascus", "c": "#c8a24a", "st": {"atk": 5, "crit": 8}, "uq": "bleed",
		"fx": "Watered Steel", "fd": "Critical hits make the foe bleed, and +8% critical chance.",
		"d": "Folded Damascus steel with flowing water patterns, sharp enough to cut silk in the air."},
	{"id": "xiphos", "n": "Xiphos of the Three Hundred", "civ": "Sparta", "c": "#d33a2c", "st": {"atk": 5, "def": 6}, "uq": "second",
		"fx": "Never Yield", "fd": "Once per battle, survive a killing blow with 1 health.",
		"d": "A Spartan blade with a red-bound grip. Its bearers came home with their shields, or on them."},
	{"id": "mist", "n": "Mistblade of the Druids", "civ": "Celtic Tribes", "c": "#3f8a5a", "st": {"atk": 4, "cd": 15}, "uq": "fervor",
		"fx": "Druid's Rhythm", "fd": "Critical hits restore 1 energy, and critical damage +15%.",
		"d": "A green-tinged blade quenched in a sacred spring, whispered over by druids at the full moon."},
	{"id": "frostfang", "n": "Frostfang", "civ": "Norse Vikings", "c": "#8fd3ff", "st": {"atk": 6, "hp": 20}, "el": "ice",
		"fx": "Winter's Bite", "fd": "Hits can chill the foe (Ice) and drain their energy.",
		"d": "Forged in a smithy at the edge of the ice. Frost creeps along the blade even in summer."},
	{"id": "stars", "n": "Shamshir of the Starry Court", "civ": "Sassanid Persia", "c": "#5b8cff", "st": {"atk": 5, "skill": 10}, "el": "lightning",
		"fx": "Storm of Stars", "fd": "Hits can shock the foe (Lightning), and your skill is 10% stronger.",
		"d": "A blade of the royal guard of Ctesiphon, its gold-and-teal guard set with a star sapphire."},
	{"id": "spatha", "n": "Imperial Spatha", "civ": "Byzantine Empire", "c": "#e0b44a", "st": {"atk": 6, "def": 4}, "uq": "overpower",
		"fx": "Greek Fire Edge", "fd": "Every 3rd hit you land deals 45% more damage.",
		"d": "The long sword of the Varangian and palace guards of Constantinople, gold on the hilt and red on the grip."},
	{"id": "moon", "n": "Moonshadow Blade", "civ": "Feudal Japan", "c": "#f0f0f0", "st": {"atk": 5, "cd": 30},
		"fx": "Single Cut", "fd": "Critical hits deal 30% more damage.",
		"d": "Polished until it reflects the moon, made by a swordsmith who forged only one blade a year."},
	{"id": "steppe", "n": "Steppe Wind Saber", "civ": "Mongol Empire", "c": "#6a7a8a", "st": {"atk": 5, "start": 1, "crit": 3},
		"fx": "Horse Archer's Charge", "fd": "Start every battle with +1 energy.",
		"d": "A curved rider's blade from the endless grasslands. It favours whoever strikes first."},
	{"id": "toledo", "n": "Toledo Blade of Cordoba", "civ": "Al-Andalus", "c": "#5fd1c4", "st": {"atk": 5, "def": 5}, "uq": "thorns",
		"fx": "Mirror of Cordoba", "fd": "Attackers take 20% of the damage they deal to you.",
		"d": "Fine Andalusian steel from the workshops of Toledo, with a turquoise pommel from the markets of Cordoba."},
	{"id": "kilij", "n": "Golden Kilij of the Sultans", "civ": "Ottoman Empire", "c": "#ffd24a", "st": {"atk": 7, "gold": 15}, "uq": "giant",
		"fx": "Conqueror's Crown", "fd": "Deal 25% more damage to bosses, and find 15% more gold.",
		"d": "A ceremonial blade of the palace, covered in gold leaf, carried by the champions of the Sultan."},
	# Crown Treasury gold swords: bought only in the Store with gold, Infantry only.
	# Never offered at hero creation, as a free pick or as a boss drop.
	{"id": "cenotaph", "n": "Crimson Cenotaph", "civ": "Crown Treasury", "c": "#e0303a", "st": {"atk": 11, "crit": 6, "leech": 4}, "el": "fire", "uq": "overpower",
		"shop": true, "gold": 12000,
		"fx": "Ember Core", "fd": "Hits can set the foe ablaze (Fire), every 3rd hit deals 45% more damage, and heal for 4% of the damage you deal.",
		"d": "A tombstone of black iron with a burning crystal edge, forged for the fallen kings of the Crown. Only a foot soldier can lift it."},
	{"id": "prismbound", "n": "Prismbound Edge", "civ": "Crown Treasury", "c": "#5adcfa", "st": {"atk": 8, "crit": 8, "cd": 15}, "el": "lightning", "uq": "fervor",
		"shop": true, "gold": 9000,
		"fx": "Summoned Prism", "fd": "Hits can shock the foe (Lightning), critical hits restore 1 energy, and critical damage +15%.",
		"d": "A blade of living crystal, called out of the air by the court mages. It hums in every colour of the sky."},
	{"id": "glacier", "n": "Glacier Crown", "civ": "Crown Treasury", "c": "#a0d2fa", "st": {"atk": 7, "def": 6, "guard": 10}, "el": "ice", "uq": "ward",
		"shop": true, "gold": 6000,
		"fx": "Winter Ward", "fd": "Hits can chill the foe (Ice), the first hit you take in each battle is fully blocked, and Guard blocks 10% more.",
		"d": "Ice-blue steel under a crown of curled gold, forged for the guards of the northern throne."},
]


# Armory: signature weapons for the other four classes (Infantry use SWORDS above).
# Same fields as SWORDS. Icons: assets/art/armory/<id>.png, drawn by tools/draw_armory.py.
const ARMORY := {
	"knight": [
		{"id": "hussar", "n": "Winged Hussar Lance", "civ": "Polish-Lithuanian Commonwealth", "c": "#e8443a", "st": {"atk": 6, "start": 1},
			"fx": "Thunder of Wings", "fd": "Start every battle with +1 energy.",
			"d": "A hollow lance painted red and white, carried by riders with feathered wings that roared as they charged."},
		{"id": "kontos", "n": "Cataphract Kontos", "civ": "Parthian Empire", "c": "#a7b2c2", "st": {"atk": 5, "def": 6}, "uq": "ward",
			"fx": "Iron Horseman", "fd": "The first hit you take in every battle is fully blocked.",
			"d": "A long two-handed lance of the armoured horsemen of the east, rider and horse both clad in scales of iron."},
		{"id": "mamluk", "n": "Mamluk Sun Lance", "civ": "Mamluk Sultanate", "c": "#f2c14e", "st": {"atk": 6, "gold": 10}, "el": "fire",
			"fx": "Desert Sun", "fd": "Hits can set the foe ablaze (Fire), and +10% gold find.",
			"d": "Gold and crimson, it flew the banner of the Cairo citadel. Its riders trained every morning in the hippodrome."},
		{"id": "rajput", "n": "Rajput Thunder Lance", "civ": "Rajput Kingdoms", "c": "#ff9a3a", "st": {"atk": 5, "skill": 10}, "el": "lightning",
			"fx": "Monsoon Charge", "fd": "Hits can shock the foe (Lightning), and your skill is 10% stronger.",
			"d": "Saffron-wrapped and set with a sapphire, raised by warriors who swore never to retreat from the field."},
		{"id": "tourney", "n": "Tourney Lance of the Lion", "civ": "Kingdom of England", "c": "#3a6ae8", "st": {"atk": 6, "hp": 30}, "uq": "overpower",
			"fx": "Lists Champion", "fd": "Every 3rd hit you land deals 45% more damage.",
			"d": "Striped blue and gold for the great tournaments. Champions broke three of these before a winner was named."},
		{"id": "jineta", "n": "Jineta Lance of Granada", "civ": "Al-Andalus", "c": "#5fd1c4", "st": {"atk": 5, "crit": 6}, "uq": "bleed",
			"fx": "Swift Rider", "fd": "Critical hits make the foe bleed, and +6% critical chance.",
			"d": "A light lance of the nimble riders of Granada, who struck and wheeled away before the foe could turn."},
		{"id": "novgorod", "n": "Frost Lance of Novgorod", "civ": "Kievan Rus'", "c": "#8fd3ff", "st": {"atk": 6, "hp": 20}, "el": "ice",
			"fx": "Winter Road", "fd": "Hits can chill the foe (Ice) and drain their energy.",
			"d": "Carried by the druzhina across frozen rivers. The steel never thaws, even by the fire."},
		{"id": "seljuk", "n": "Seljuk Falcon Lance", "civ": "Seljuk Empire", "c": "#c8a24a", "st": {"atk": 7, "crit": 3}, "uq": "giant",
			"fx": "Falcon Dive", "fd": "Deal 25% more damage to bosses.",
			"d": "Its hooked head was made to pull great champions from the saddle, swift as a falcon on a heron."},
		# first weapon drawn by Yahya in Gemini (Dec 12); the knight carries it in hand
		{"id": "sunforged_longsword", "n": "Sunforged Longsword", "civ": "Crown Forge", "c": "#ffc234", "st": {"atk": 8, "crit": 5}, "el": "fire", "gold": 2600,
			"fx": "Noon Blaze", "fd": "Hits can set the foe ablaze (Fire), and +5% critical chance.",
			"d": "Steel folded with a vein of gold and crowned by a sun-ray guard. Smiths say it was quenched at high noon."},
	],
	"spears": [
		{"id": "dory", "n": "Dory of the Phalanx", "civ": "Ancient Greece", "c": "#e0a050", "st": {"atk": 5, "def": 6}, "uq": "thorns",
			"fx": "Wall of Bronze", "fd": "Attackers take 20% of the damage they deal to you.",
			"d": "A bronze-tipped spear with a spike at the butt, held in rows so tight no enemy could find a gap."},
		{"id": "iklwa", "n": "Iklwa of the Impi", "civ": "Zulu Kingdom", "c": "#a0643a", "st": {"atk": 7, "crit": 5}, "uq": "bleed",
			"fx": "Horns of the Buffalo", "fd": "Critical hits make the foe bleed, and +5% critical chance.",
			"d": "A short stabbing spear with a broad blade, named for the sound it made. Made for the close charge."},
		{"id": "yari", "n": "Yari of the Ashigaru", "civ": "Feudal Japan", "c": "#e04848", "st": {"atk": 5, "cd": 25},
			"fx": "Straight Thrust", "fd": "Critical hits deal 25% more damage.",
			"d": "A straight, triangular blade on a black lacquered shaft, wrapped in red cord by the castle smiths."},
		{"id": "guandao", "n": "Green Dragon Crescent Blade", "civ": "Three Kingdoms China", "c": "#3fa36a", "st": {"atk": 7, "hp": 25}, "uq": "overpower",
			"fx": "Dragon's Sweep", "fd": "Every 3rd hit you land deals 45% more damage.",
			"d": "A heavy curved blade on a green shaft. Legends say only the bravest general could lift it."},
		{"id": "swiss", "n": "Halberd of the Cantons", "civ": "Old Swiss Confederacy", "c": "#e8443a", "st": {"atk": 6, "def": 4}, "uq": "execute",
			"fx": "Pike Square", "fd": "Deal 40% more damage to foes below 30% health.",
			"d": "Axe, spike and hook in one. Mountain farmers used it to bring down armoured knights."},
		{"id": "tepoz", "n": "Obsidian Tepoztopilli", "civ": "Aztec Empire", "c": "#7a5cff", "st": {"atk": 6, "leech": 8},
			"fx": "Obsidian Edge", "fd": "Heal for 8% of the damage you deal.",
			"d": "A broad wooden spearhead edged with obsidian, sharper than any steel, carried by jaguar warriors."},
		{"id": "trident", "n": "Trident of Carthage", "civ": "Carthage", "c": "#5b8cff", "st": {"atk": 5, "skill": 8}, "el": "lightning",
			"fx": "Sea Storm", "fd": "Hits can shock the foe (Lightning), and your skill is 8% stronger.",
			"d": "A three-pronged spear of the harbour guard, blessed by sailors before every storm season."},
		{"id": "aksum", "n": "Golden Spear of Aksum", "civ": "Kingdom of Aksum", "c": "#ffd24a", "st": {"atk": 6, "gold": 10}, "el": "fire",
			"fx": "Highland Sun", "fd": "Hits can set the foe ablaze (Fire), and +10% gold find.",
			"d": "Gilded for the royal guard of the stone obelisks, it shines like the sun over the highlands."},
	],
	"shooters": [
		{"id": "ash", "n": "Ash Hunting Bow", "civ": "Anglo-Saxon England", "c": "#a08070", "st": {"atk": 4, "hp": 15},
			"fx": "Forest Patience", "fd": "+15 Health that grows with your level.",
			"d": "Cut from a young ash in the king's forest. Simple, light and always ready."},
		{"id": "elm", "n": "Elm Warbow of Gwent", "civ": "Welsh Kingdoms", "c": "#8a6a5a", "st": {"atk": 5, "crit": 3},
			"fx": "Valley Archer", "fd": "+3% critical chance.",
			"d": "The hill archers of Gwent shot so hard their arrows pinned mail to the saddle."},
		{"id": "hun", "n": "Sinew Bow of the Huns", "civ": "Hunnic Empire", "c": "#a89090", "st": {"atk": 5, "start": 1},
			"fx": "Riders of the Storm", "fd": "Start every battle with +1 energy.",
			"d": "Short and strong, layered with sinew. The first arrow always flew before the enemy was ready."},
		{"id": "bone", "n": "Bone Bow of the Steppe", "civ": "Scythia", "c": "#e8e0d0", "st": {"atk": 5, "cd": 15},
			"fx": "Bone Whistle", "fd": "Critical hits deal 15% more damage.",
			"d": "Pale horn and bone, carved with running deer. Its arrows whistle as they fly."},
		{"id": "frost", "n": "Frostwind Bow", "civ": "Norse Vikings", "c": "#bfeaff", "st": {"atk": 6, "hp": 20}, "el": "ice",
			"fx": "Fjord Wind", "fd": "Hits can chill the foe (Ice) and drain their energy.",
			"d": "Bent from ash found under the ice. Its string hums like the north wind."},
		{"id": "night", "n": "Nightfall Bow of Samarkand", "civ": "Timurid Empire", "c": "#4a5ab0", "st": {"atk": 6, "crit": 6}, "uq": "bleed",
			"fx": "Blue Dusk", "fd": "Critical hits make the foe bleed, and +6% critical chance.",
			"d": "Dark lacquer and blue tile-work, made in the city of turquoise domes."},
		{"id": "condor", "n": "Condor Feather Bow", "civ": "Inca Empire", "c": "#c8f0e8", "st": {"atk": 5, "skill": 10}, "el": "lightning",
			"fx": "Andes Wind", "fd": "Hits can shock the foe (Lightning), and your skill is 10% stronger.",
			"d": "Crowned with silver feathers, carried by the messengers of the mountain roads."},
		{"id": "amber", "n": "Amber Horn Bow of the Khans", "civ": "Mongol Empire", "c": "#f0a050", "st": {"atk": 6, "gold": 10}, "uq": "giant",
			"fx": "Great Hunt", "fd": "Deal 25% more damage to bosses, and +10% gold find.",
			"d": "Horn the colour of honey. The khans used it in the great hunts that lasted for weeks."},
		{"id": "jade", "n": "Jade Viper Bow", "civ": "Han China", "c": "#8fd040", "st": {"atk": 5, "leech": 8},
			"fx": "Viper's Bite", "fd": "Heal for 8% of the damage you deal.",
			"d": "Green as spring jade and curved like a striking snake."},
		{"id": "crimson", "n": "Crimson Bow of the Janissaries", "civ": "Ottoman Empire", "c": "#e04848", "st": {"atk": 5, "crit": 8}, "uq": "fervor",
			"fx": "Red Banner", "fd": "Critical hits restore 1 energy, and +8% critical chance.",
			"d": "Painted red for the palace corps. Its archers trained from childhood."},
		{"id": "serpent", "n": "Feathered Serpent Bow", "civ": "Aztec Empire", "c": "#3fa36a", "st": {"atk": 6, "def": 3}, "uq": "execute",
			"fx": "Serpent's Eye", "fd": "Deal 40% more damage to foes below 30% health.",
			"d": "A coiled green serpent with a watching eye, made for the eagle warriors."},
		{"id": "kush", "n": "Ember Bow of Kush", "civ": "Kingdom of Kush", "c": "#d06040", "st": {"atk": 5, "leech": 5}, "el": "fire",
			"fx": "Land of the Bow", "fd": "Hits can set the foe ablaze (Fire), and heal for 5% of the damage you deal.",
			"d": "Ancient Egypt called Kush the Land of the Bow. Its archers were feared on the Nile."},
		{"id": "corsair", "n": "Skull Bow of the Corsairs", "civ": "Barbary Coast", "c": "#5fb4ff", "st": {"atk": 7, "hp": 10}, "uq": "second",
			"fx": "Death Defied", "fd": "Once per battle, survive a killing blow with 1 health.",
			"d": "A bone skull on the grip and sea-blue string. Its owner swore the sea would never take him."},
		{"id": "sun", "n": "Sunstone Bow of the Mughals", "civ": "Mughal Empire", "c": "#ff9a3a", "st": {"atk": 6, "skill": 8}, "uq": "overpower",
			"fx": "Sunstone", "fd": "Every 3rd hit you land deals 45% more damage, and your skill is 8% stronger.",
			"d": "A glowing orange stone set in the riser, gifted by the emperor to his best archer."},
		{"id": "peacock", "n": "Peacock Bow of the Immortals", "civ": "Achaemenid Persia", "c": "#40c0b0", "st": {"atk": 6, "def": 5}, "uq": "ward",
			"fx": "Ten Thousand", "fd": "The first hit you take in every battle is fully blocked.",
			"d": "Teal and green like a peacock's tail, carried by the king's guard of ten thousand."},
		{"id": "purple", "n": "Imperial Purple Bow", "civ": "Byzantine Empire", "c": "#b060d0", "st": {"atk": 6, "cd": 20}, "uq": "thorns",
			"fx": "Purple Thorns", "fd": "Attackers take 20% of the damage they deal to you, and crits deal 20% more.",
			"d": "Only the emperor's guard could wear purple. Its thorny riser bites back."},
	],
	"armored": [
		{"id": "shishpar", "n": "Shishpar of Isfahan", "civ": "Safavid Persia", "c": "#5fd1c4", "st": {"atk": 5, "def": 6}, "uq": "thorns",
			"fx": "Six Feathers", "fd": "Attackers take 20% of the damage they deal to you.",
			"d": "A flanged mace with six steel feathers, turquoise-handled, carried by the Shah's guard."},
		{"id": "jarl", "n": "Thunder Hammer of the Jarls", "civ": "Norse Vikings", "c": "#8fd3ff", "st": {"atk": 6, "hp": 30}, "el": "lightning",
			"fx": "Storm Strike", "fd": "Hits can shock the foe (Lightning).",
			"d": "Every strike on the anvil that made it was timed with the thunder of a winter storm."},
		{"id": "corbin", "n": "Bec de Corbin", "civ": "Kingdom of France", "c": "#3a6ae8", "st": {"atk": 6, "def": 4}, "uq": "overpower",
			"fx": "Raven's Beak", "fd": "Every 3rd hit you land deals 45% more damage.",
			"d": "A hammer with a crow's beak on the back, made to punch through the plate of other knights."},
		{"id": "bohemia", "n": "Morning Star of Bohemia", "civ": "Kingdom of Bohemia", "c": "#8a8fa0", "st": {"atk": 6, "crit": 5}, "uq": "bleed",
			"fx": "Iron Dawn", "fd": "Critical hits make the foe bleed, and +5% critical chance.",
			"d": "A spiked iron ball on an oak haft, the weapon of the wagon-fort defenders."},
		{"id": "dane", "n": "Bearded Axe of the Danes", "civ": "Danish Vikings", "c": "#d8e0ea", "st": {"atk": 7, "hp": 15}, "uq": "giant",
			"fx": "Hook the Shield", "fd": "Deal 25% more damage to bosses.",
			"d": "Its long beard hooks a shield away, leaving the giant behind it open to the next blow."},
		{"id": "gada", "n": "Golden Gada of Vijayanagara", "civ": "Vijayanagara Empire", "c": "#ffd24a", "st": {"atk": 7, "gold": 15},
			"fx": "City of Victory", "fd": "Find 15% more gold.",
			"d": "A great golden mace carried in the festival parades of the City of Victory."},
		{"id": "kanabo", "n": "Iron-Studded Kanabo", "civ": "Feudal Japan", "c": "#e04848", "st": {"atk": 8, "def": 3}, "uq": "second",
			"fx": "Unbreakable", "fd": "Once per battle, survive a killing blow with 1 health.",
			"d": "A long oak club covered in iron studs. The saying goes: like giving an iron club to a demon."},
		{"id": "lionmace", "n": "Lion Mace of Nineveh", "civ": "Assyria", "c": "#e0a050", "st": {"atk": 6, "def": 5}, "uq": "ward",
			"fx": "Lion Hunt", "fd": "The first hit you take in every battle is fully blocked.",
			"d": "Bronze, shaped like a lion's head, from the palace where kings were carved hunting lions."},
	],
}
const ARM_KIND := {"knight": "Lances", "infantry": "Swords", "spears": "Spears", "shooters": "Bows", "armored": "Hammers"}
## Classes whose Armory tiles are hidden while their weapons are redrawn.
const ARM_HIDDEN := ["spears"]
const MASTERY_MAX := 10
## Classes whose signature weapon is chosen once and kept for good (no buying or switching).
const ONE_PICK := ["shooters"]

## Weapons as the game uses them: SWORDS and ARMORY above, with Yahya's changes
## from the Rig Editor's Weapons list (scripts/weapon_edits.gd: "edit" changes
## fields of a weapon by id, "add" adds new weapons with a "cls", "hide" keeps
## weapons out of the Armory, hero creation and boss drops).
var SW: Array = []
var ARM: Dictionary = {}
const WEAPON_EDITS := "res://scripts/weapon_edits.gd"

func weapon_edits() -> Dictionary:
	if not ResourceLoader.exists(WEAPON_EDITS):
		return {}
	var sc = EditIO.load_script(WEAPON_EDITS)
	if sc == null:
		return {}
	var m: Dictionary = sc.get_script_constant_map()
	return m.get("W", {})

## Build SW and ARM. ed: the edits to use (the Rig Editor passes its unsaved ones).
func build_weapons(ed = null) -> void:
	if ed == null:
		ed = weapon_edits()
	var edit: Dictionary = ed.get("edit", {})
	var hide: Array = ed.get("hide", [])
	var fix := func(w: Dictionary) -> Dictionary:
		var o := w.duplicate(true)
		var id := String(o["id"])
		if edit.has(id):
			for k in edit[id]:
				if edit[id][k] == null:
					o.erase(k)
				else:
					o[k] = edit[id][k]
		if id in hide:
			o["hide"] = true
		return o
	SW = []
	for w in SWORDS:
		SW.append(fix.call(w))
	ARM = {}
	for c in ARMORY:
		ARM[c] = []
		for w in ARMORY[c]:
			ARM[c].append(fix.call(w))
	for w in ed.get("add", []):
		var c := String(w.get("cls", ""))
		var o: Dictionary = fix.call(w)
		o.erase("cls")
		if c == "infantry":
			SW.append(o)
		elif ARM.has(c):
			ARM[c].append(o)
	# Yahya's Shop page: gold price, name and words of the Store gold swords
	for o in SW:
		if o.get("shop", false):
			var spid := "gold_" + String(o["id"])
			o["gold"] = int(ShopCfg.val(spid, "price", o.get("gold", 0)))
			o["n"] = String(ShopCfg.val(spid, "n", o["n"]))
			o["d"] = String(ShopCfg.val(spid, "d", o.get("d", "")))

## The old drawn signature weapons are out of sight (Yahya, Jan 1 2027): no list, no pick at
## the start, no sale, no boss drop. The one a player carries still counts in his numbers.
const OLD_ARMS := false

## A class without one gets its first for free, unseen.
func give_arm() -> void:
	if S != null and sig().is_empty() and not arm_list(String(S["cls"])).is_empty():
		arm_buy(String(arm_list(String(S["cls"]))[0]["id"]))

func one_pick(cls: String) -> bool:
	return cls in ONE_PICK and not sig(cls).is_empty()

## The weapons a class can pick, buy in the Armory or get from a boss.
## Store-only gold swords are left out unless all is true.
func arm_list(cls: String, all := false) -> Array:
	if SW.is_empty():
		build_weapons()
	if cls != "infantry":
		if all:
			return ARM.get(cls, [])
		return ARM.get(cls, []).filter(func(w: Dictionary) -> bool: return not w.get("hide", false))
	if all:
		return SW
	return SW.filter(func(w: Dictionary) -> bool: return not w.get("shop", false) and not w.get("hide", false))

## The Armory list: the normal weapons plus any Store sword the hero owns.
func arm_shown(cls: String) -> Array:
	var out := arm_list(cls).duplicate()
	for w in arm_list(cls, true):
		if (w.get("shop", false) or w.get("hide", false)) and arm_owned(String(w["id"])) and not out.has(w):
			out.append(w)
	return out

## Crown Treasury swords sold for gold (Infantry only).
func shop_swords() -> Array:
	return arm_list("infantry", true).filter(func(w: Dictionary) -> bool: return w.get("shop", false) and not w.get("hide", false))

## Buy a Store gold sword: Infantry heroes only, carried at once.
func shop_buy(id: String) -> bool:
	var w := arm_find(id)
	if w.is_empty() or not w.get("shop", false) or arm_owned(id):
		return false
	if String(S["cls"]) != "infantry":
		return false
	var cost := int(w["gold"])
	if int(S["gold"]) < cost:
		return false
	S["gold"] = int(S["gold"]) - cost
	_own(id)
	carry(id)
	save_game()
	return true

func arm_cls(id: String) -> String:
	for c in ORDER:
		for w in arm_list(c, true):
			if w["id"] == id:
				return c
	return ""

func arm_find(id: String) -> Dictionary:
	var c := arm_cls(id)
	if c == "":
		return {}
	for w in arm_list(c, true):
		if w["id"] == id:
			return w
	return {}

func arm_icon(w: Dictionary) -> String:
	if w.has("icon"):
		return String(w["icon"])
	if arm_cls(String(w["id"])) == "infantry":
		return sword_icon(w)
	return "res://assets/art/armory/%s.png" % w["id"]

## Gold price in the Armory: later weapons in a list cost more.
func arm_price(w: Dictionary) -> int:
	if w.has("gold"):
		return int(w["gold"])
	var c := arm_cls(String(w["id"]))
	var i := arm_list(c).find(w)
	# weapons with a fixed price (added later) don't change the others' prices
	var n := 0
	for x in arm_list(c):
		if not (x as Dictionary).has("gold"):
			n += 1
	var step := 250 if n <= 8 else 150
	return 500 + i * step

## Carried signature weapon id per class (Infantry keep S["sword"] from before).
func sig_id(cls := "") -> String:
	if S == null:
		return ""
	if cls == "":
		cls = String(S["cls"])
	if cls == "infantry":
		return String(S.get("sword", ""))
	return String(S.get("sig", {}).get(cls, ""))

func sig(cls := "") -> Dictionary:
	if S == null:
		return {}
	if cls == "":
		cls = String(S["cls"])
	var id := sig_id(cls)
	if id == "" or arm_cls(id) != cls:
		return {}
	return arm_find(id)

func arm_owned(id: String) -> bool:
	if S == null:
		return false
	if S.get("arms", {}).has(id):
		return true
	return id == String(S.get("sword", "")) or id in S.get("sig", {}).values()

func mastery(id: String) -> int:
	if S == null or not arm_owned(id):
		return 1
	return clampi(int(S.get("arms", {}).get(id, 1)), 1, MASTERY_MAX)

## Each mastery level adds 12% to the weapon's numbers (level 10 = x2.08).
func mastery_mult(id: String) -> float:
	return 1.0 + (mastery(id) - 1) * 0.12

func mastery_cost(id: String) -> int:
	return int(roundf(250.0 * pow(float(mastery(id)), 1.6)))

func _own(id: String, lvl := 1) -> void:
	if not S.has("arms") or typeof(S["arms"]) != TYPE_DICTIONARY:
		S["arms"] = {}
	if not S["arms"].has(id):
		S["arms"][id] = maxi(lvl, mastery(id))

func carry(id: String) -> void:
	var c := arm_cls(id)
	if c == "" or (one_pick(c) and sig_id(c) != id):
		return
	_own(id)
	if c == "infantry":
		S["sword"] = id
	else:
		if not S.has("sig") or typeof(S["sig"]) != TYPE_DICTIONARY:
			S["sig"] = {}
		S["sig"][c] = id
	save_game()

## Buy a weapon (free if the class has none yet). Returns false when gold is short.
func arm_buy(id: String) -> bool:
	var w := arm_find(id)
	if w.is_empty() or arm_owned(id) or one_pick(arm_cls(id)):
		return false
	if w.get("shop", false):
		return shop_buy(id)
	var cost := 0 if sig(arm_cls(id)).is_empty() else arm_price(w)
	if int(S["gold"]) < cost:
		return false
	S["gold"] = int(S["gold"]) - cost
	_own(id)
	if sig(arm_cls(id)).is_empty():
		carry(id)
	save_game()
	return true

func arm_upgrade(id: String) -> bool:
	if not arm_owned(id) or mastery(id) >= MASTERY_MAX:
		return false
	var cost := mastery_cost(id)
	if int(S["gold"]) < cost:
		return false
	S["gold"] = int(S["gold"]) - cost
	S["arms"][id] = mastery(id) + 1
	save_game()
	return true

## Bosses can drop a signature weapon of the hero's class that they do not own yet.
func arm_drop() -> String:
	if String(S["cls"]) in ONE_PICK:
		return ""
	var pool := []
	for w in arm_list(String(S["cls"])):
		if not arm_owned(String(w["id"])):
			pool.append(String(w["id"]))
	if pool.is_empty():
		return ""
	var id: String = pick(pool)
	_own(id)
	if sig_id() == "":
		carry(id)
	return id

func sword() -> Dictionary:
	if S == null or String(S["cls"]) != "infantry":
		return {}
	var id := String(S.get("sword", ""))
	for w in arm_list("infantry", true):
		if w["id"] == id:
			return w
	return {}

func sword_icon(w: Dictionary) -> String:
	if w.has("icon"):
		return String(w["icon"])
	var i := 0
	for x in SWORDS:
		i += 1
		if x["id"] == w["id"]:
			return "res://assets/art/swords/sword_%02d.png" % i
	return "res://assets/art/swords/sword_01.png"

## Signature weapon stats grow a little with the hero's level and with Armory mastery.
func sword_stat(w: Dictionary, k: String, lvl := -1) -> float:
	var v := float(w["st"].get(k, 0))
	if lvl < 0:
		lvl = 1 if S == null else int(S["lvl"])
	if k in ["atk", "hp", "def"]:
		v *= 1.0 + (lvl - 1) * 0.06
	if k != "start":
		v *= mastery_mult(String(w["id"]))
	return v

const UQ := {
	"bleed": {"n": "Bloodthirst", "d": "Critical hits make the foe bleed for 30% of the hit each turn for 3 turns."},
	"overpower": {"n": "Overpower", "d": "Every 3rd hit you land deals 45% more damage."},
	"ward": {"n": "Ward", "d": "The first hit you take in each duel is fully blocked."},
	"fervor": {"n": "Fervor", "d": "Critical hits restore 1 energy."},
	"execute": {"n": "Executioner", "d": "Deal 40% more damage to foes below 30% health."},
	"giant": {"n": "Giant Slayer", "d": "Deal 25% more damage to bosses."},
	"second": {"n": "Second Wind", "d": "Once per duel, survive a killing blow with 1 health."},
	"thorns": {"n": "Thorns", "d": "Attackers take 20% of the damage they deal to you."},
}
# Runes (internally "gems") go into item sockets at the Blacksmith. Three of a kind combine into the next tier.
const GEMS := {
	"ruby": {"n": "Ruby", "c": "#ff5a5a", "k": "str", "v": [6.0, 16.0, 36.0]},
	"sapphire": {"n": "Sapphire", "c": "#5fb4ff", "k": "cc", "v": [1.5, 3.0, 5.0]},
	"emerald": {"n": "Emerald", "c": "#4ce06a", "k": "hp", "v": [30.0, 80.0, 180.0]},
	"topaz": {"n": "Topaz", "c": "#f2d03a", "k": "gold", "v": [5.0, 10.0, 18.0]},
	"amethyst": {"n": "Amethyst", "c": "#c58cff", "k": "leech", "v": [1.0, 2.0, 3.5]},
}
const GEM_ORDER := ["ruby", "sapphire", "emerald", "topaz", "amethyst"]
const GEM_TIER := ["Chipped", "Flawless", "Royal"]
const STAT_NAMES := {"hp": "Health", "atk": "Attack", "def": "Defense", "crit": "Crit chance"}

# Elements: Fire melts Ice, Ice grounds Lightning, Lightning scorches Fire.
const ELEM := {
	"fire": {"n": "Fire", "c": "#ff8a3d", "beats": "ice", "fx": "Burns the foe for 3 turns."},
	"ice": {"n": "Ice", "c": "#7fd6ff", "beats": "lightning", "fx": "Chills: the foe loses 1 energy."},
	"lightning": {"n": "Lightning", "c": "#ffe14a", "beats": "fire", "fx": "Shock: a bonus jolt of damage."},
}
const ELEM_ORDER := ["fire", "ice", "lightning"]

# Gear sets: wear 2 or 4 pieces of the same set for a bonus (4 adds to the 2-piece bonus).
const SETS := {
	"lion": {"n": "Lionheart", "c": "#f2b03a", "b2": {"atkp": 8.0}, "b4": {"cd": 30.0, "crit": 5.0},
		"d2": "+8% Attack", "d4": "+30% Critical damage, +5% Critical hit chance"},
	"frost": {"n": "Frostwall", "c": "#7fd6ff", "b2": {"defp": 10.0}, "b4": {"guard": 15.0, "hpp": 10.0},
		"d2": "+10% Defense", "d4": "Guard blocks 15% more, +10% Health"},
	"storm": {"n": "Stormcaller", "c": "#ffe14a", "b2": {"crit": 4.0}, "b4": {"start": 1.0, "skill": 25.0},
		"d2": "+4% Critical hit chance", "d4": "Start duels with +1 energy, +25% Skill damage"},
	"blood": {"n": "Bloodoath", "c": "#ff5a6a", "b2": {"leech": 4.0}, "b4": {"hpp": 12.0, "atkp": 6.0},
		"d2": "+4% Life steal", "d4": "+12% Health, +6% Attack"},
}
const SET_ORDER := ["lion", "frost", "storm", "blood"]
const SECOND_LVL := 30      # level that unlocks a second class
const REBIRTH_STAGE := 100  # stage that unlocks Rebirth

var S = null  # the save, a Dictionary, or null when there is no hero yet
var sound_on := true
## True while the Rig Editor's page preview runs: the real save is never touched.
var no_save := false
var vib_on := true   # phone vibration on heavy blows (Settings)

## Short phone buzz for a heavy blow. Does nothing on desktop or when the
## player turned vibration off in Settings.
func buzz(ms: int, amp := -1.0) -> void:
	if not vib_on or not OS.has_feature("mobile"):
		return
	Input.vibrate_handheld(clampi(ms, 10, 400), amp)
var stats_on := true  # anonymous usage stats (Settings > Usage stats)
## Light effects for weak phones (Settings > Light effects): -1 the game decides (it turns
## them on by itself, fx_auto, when a fight runs slowly), 0 off, 1 on.
var fx_lite := -1
var fx_auto := false

func fx_lite_on() -> bool:
	return fx_auto if fx_lite == -1 else fx_lite == 1
## Battle controls: {"swap": joystick on the right, "pos": {control: [x / width, px from bottom]}}
var ctrl := {"swap": false, "pos": {}}

func _ready() -> void:
	randomize()
	load_game()

# ---------------- helpers ----------------
func r1(v: float) -> float:
	return round(v * 10.0) / 10.0

func rcol(rar) -> Color:
	return Color(RAR[int(rar)]["c"])

func region(n) -> Dictionary:
	return REG[int((int(n) - 1) / 10) % REG.size()]

func xp_need(l) -> int:
	return int(round(50.0 * pow(float(l), 1.4)))

func pick(a: Array):
	return a[randi() % a.size()]

# ---------------- items ----------------
func aff_val(k: String, l: float, m: float) -> float:
	match k:
		"str": return (2.0 + l * 0.6) * m
		"cc": return minf(10.0, 1.5 + m * 1.6)
		"cd": return (8.0 + l * 0.4) * m
		"hp": return (8.0 + l * 4.0) * m
		"def": return (1.0 + l * 0.4) * m
		"gold", "xp": return 4.0 + m * 5.0
		"leech": return 1.0 + m * 1.5
		"skill": return 3.0 + m * 5.0
		"guard": return 3.0 + m * 3.0
	return 1.0

func line_for(k: String, v) -> String:
	match k:
		"str": return "+%s Strength" % fmt(v)
		"cc": return "+%s%% Critical hit chance" % fmt(v)
		"cd": return "Critical damage increased by %s%%" % fmt(v)
		"hp": return "+%s Health" % fmt(v)
		"def": return "+%s Armor" % fmt(v)
		"gold": return "Find %s%% more gold" % fmt(v)
		"xp": return "Gain %s%% more experience" % fmt(v)
		"leech": return "Heal for %s%% of damage dealt" % fmt(v)
		"skill": return "+%s%% Skill damage" % fmt(v)
		"guard": return "+%s%% Guard strength" % fmt(v)
		"start": return "Start duels with +1 energy"
	return k

func fmt(v) -> String:
	var f := float(v)
	if is_equal_approx(f, round(f)):
		return str(int(round(f)))
	return "%.1f" % f

func mk_item(slot: String, l: int, rar: int, cls: String, keep = null) -> Dictionary:
	var m: float = RAR[rar]["m"]
	var tier := mini(2, int(l / 12.0))
	var st := {}
	var base := []
	match slot:
		"weapon":
			st["dps"] = r1((4.0 + l * 1.5) * m)
			base = ["dps"]
		"armor":
			st["def"] = round((2.0 + l * 0.7) * m)
			st["hp"] = round((10.0 + l * 5.0) * m)
			base = ["def", "hp"]
		"helm":
			st["def"] = round((1.0 + l * 0.45) * m)
			st["hp"] = round((6.0 + l * 3.0) * m)
			base = ["def", "hp"]
		_:
			st["cc"] = r1(minf(15.0, (2.0 + l * 0.2) * m))
			st["str"] = round((1.0 + l * 0.5) * m)
			base = ["cc", "str"]
	var pool := []
	for k in AFF_KEYS:
		if not st.has(k):
			pool.append(k)
	pool.shuffle()
	var aff := pool.slice(0, rar)
	for k in aff:
		var v := aff_val(k, l, m)
		st[k] = r1(v) if (k == "cc" or k == "leech") else round(v)
	var nm := ""
	if rar >= 3:
		nm = pick(UNIQ)
	else:
		var b := ""
		if slot == "weapon":
			b = CL[cls]["wp"][tier]
		elif slot == "charm":
			b = pick(BASES["charm"])
		else:
			b = BASES[slot][tier]
		nm = pick(PRE[rar]) + " " + b
	var type := "Accessory"
	if slot == "weapon":
		type = CL[cls]["wt"]
	elif slot == "armor":
		type = "Body Armor"
	elif slot == "helm":
		type = "Helm"
	var id := str(Time.get_ticks_usec()) + str(randi() % 100000)
	var plus := 0
	if keep != null:
		id = str(keep["id"])
		plus = int(keep.get("plus", 0))
	var socks: int = [0, 1 if randf() < 0.3 else 0, 1, 1, 2][rar]
	var sock := []
	for i in socks:
		sock.append("")
	var uq := ""
	if rar >= 3:
		uq = pick(UQ.keys())
	var gset := ""
	if rar >= 1 and randf() < (0.3 if rar < 3 else 0.4):
		gset = pick(SET_ORDER)
	var el := ""
	if slot == "weapon" and rar >= 1 and randf() < 0.5:
		el = pick(ELEM_ORDER)
	if keep != null:
		sock = keep.get("sock", sock)
		uq = String(keep.get("uq", uq))
		el = String(keep.get("el", el))
		gset = String(keep.get("set", gset))
	return {"v": 3, "id": id, "slot": slot, "name": nm, "type": type, "rar": rar, "lvl": l, "plus": plus,
		"st": st, "base": base, "aff": aff, "spd": float(CL[cls]["spd"]) if slot == "weapon" else 0.0, "sock": sock, "uq": uq, "el": el, "set": gset,
		"dur": int(keep.get("dur", DUR_MAX)) if keep != null else DUR_MAX}

func roll_rar(boss: bool) -> int:
	var r := randf() * 100.0 - (12.0 if boss else 0.0)
	if r < 1.5: return 4
	if r < 5.0: return 3
	if r < 16.0: return 2
	if r < 46.0: return 1
	return 0

func val(it: Dictionary, k: String) -> float:
	var x := float(it["st"][k])
	if k == "start":
		return x
	var v := x * (1.0 + 0.12 * float(it["plus"]))
	if k == "dps" or k == "cc" or k == "leech":
		return r1(v)
	return round(v)

func req_lvl(it: Dictionary) -> int:
	return 1 + int(float(it["lvl"]) * 0.22)

func can_equip(it: Dictionary) -> bool:
	return int(S["lvl"]) >= req_lvl(it)

func item_power(it: Dictionary) -> int:
	var ip := (20.0 + float(it["lvl"]) * 9.0) * sqrt(float(RAR[int(it["rar"])]["m"])) + float(it["plus"]) * 12.0
	for g in it.get("sock", []):
		if String(g) != "":
			ip += 10.0 * (1 + gem_tier(g))
	return int(round(ip))

func speed_name(spd: float) -> String:
	if spd < 0.95: return "Slow"
	if spd < 1.3: return "Normal"
	if spd < 1.5: return "Fast"
	return "Very Fast"

# ---------------- gems ----------------
## A gem id is "type:tier", for example "ruby:1".
func gem_type(g: String) -> String:
	return g.get_slice(":", 0)

func gem_tier(g: String) -> int:
	return int(g.get_slice(":", 1))

func gem_name(g: String) -> String:
	return GEM_TIER[gem_tier(g)] + " " + String(GEMS[gem_type(g)]["n"]) + " Rune"

func gem_stat(g: String) -> Array:
	var d: Dictionary = GEMS[gem_type(g)]
	return [String(d["k"]), float(d["v"][gem_tier(g)])]

func gem_line(g: String) -> String:
	var gs := gem_stat(g)
	return line_for(gs[0], gs[1])

func gem_icon(g: String) -> String:
	return "res://assets/icons/gem_%s.png" % gem_type(g)

func add_gem(g: String, count := 1) -> void:
	var bag: Dictionary = S.get("gems", {})
	bag[g] = int(bag.get(g, 0)) + count
	if int(bag[g]) <= 0:
		bag.erase(g)
	S["gems"] = bag

func gem_count(g: String) -> int:
	return int(S.get("gems", {}).get(g, 0))

func roll_gem(n: int) -> String:
	var tier := 0 if n < 25 else (1 if n < 60 else 2)
	return "%s:%d" % [pick(GEM_ORDER), tier]

func socket_cost(it: Dictionary) -> int:
	return 20 + int(it["lvl"]) * 4

func socket(it: Dictionary, i: int, g: String) -> void:
	add_gem(g, -1)
	it["sock"][i] = g
	save_game()

func combine_cost(g: String) -> int:
	return 60 * (1 + gem_tier(g) * 3)

func combine(g: String) -> void:
	add_gem(g, -3)
	add_gem("%s:%d" % [gem_type(g), gem_tier(g) + 1])
	save_game()

func forge_cost(it: Dictionary) -> int:
	return int(round(18.0 * (float(it["lvl"]) + 1.0) * pow(1.35, float(it["plus"]))))

# ---------- weapon wear and repairs ----------
## Weapons wear down a little in every duel. At 0 a weapon is broken: it still
## works, at half its stats, until the Blacksmith repairs it for gold and materials.
const DUR_MAX := 100
const WEAR_WIN := 3
const WEAR_LOSS := 5
const WEAR_BOSS := 2      # extra wear in a boss fight
const BROKEN_MULT := 0.5
const MATS := {
	"stone": {"n": "Stone", "c": "#b9b2a4"},
	"wood": {"n": "Wood", "c": "#c98d4e"},
	"iron": {"n": "Iron", "c": "#9fb4c8"},
	"silver": {"n": "Silver", "c": "#e8eef6"},
}
const MAT_ORDER := ["stone", "wood", "iron", "silver"]
## Materials for a full repair (0 -> 100) by rarity; a partial repair takes its share.
const REPAIR_MATS := [
	{"stone": 2, "wood": 2},
	{"stone": 3, "wood": 2, "iron": 1},
	{"stone": 3, "wood": 2, "iron": 3},
	{"wood": 2, "iron": 4, "silver": 1},
	{"stone": 2, "iron": 5, "silver": 3},
]

func dur(it) -> int:
	if it == null or String(it.get("slot", "")) != "weapon":
		return DUR_MAX
	return clampi(int(it.get("dur", DUR_MAX)), 0, DUR_MAX)

func broken(it) -> bool:
	return it != null and String(it.get("slot", "")) == "weapon" and dur(it) <= 0

func dur_mult(it) -> float:
	return BROKEN_MULT if broken(it) else 1.0

## Wears the equipped weapon after a duel; returns {before, after} (empty without a weapon).
func wear(won: bool, boss: bool) -> Dictionary:
	var w = S["eq"].get("weapon")
	if w == null:
		return {}
	var before := dur(w)
	var after := maxi(0, before - (WEAR_WIN if won else WEAR_LOSS) - (WEAR_BOSS if boss else 0))
	w["dur"] = after
	if won:
		w["stain"] = "bones" if boss else "blood"
	if after < 90:
		w.erase("fresh")
	return {"before": before, "after": after}

## Which drawn state the weapon is in: broken, blood, bones, worn, repaired or "".
## live_stain is the stain picked up in the duel being fought.
func weapon_state(it, live_stain := "") -> String:
	if it == null:
		return ""
	if broken(it):
		return "broken"
	var st := live_stain if live_stain != "" else String(it.get("stain", ""))
	if st != "":
		return st
	if dur(it) < 65:
		return "worn"
	if bool(it.get("fresh", false)):
		return "repaired"
	return ""

func mat_count(k: String) -> int:
	return int(S.get("mats", {}).get(k, 0))

func add_mat(k: String, n := 1) -> void:
	if not S.has("mats") or typeof(S["mats"]) != TYPE_DICTIONARY:
		S["mats"] = {}
	S["mats"][k] = mat_count(k) + n

## Materials found after a won duel at stage n; bosses always give more and some silver.
func roll_mats(n: int, boss: bool) -> Dictionary:
	var got := {}
	got["stone"] = randi_range(1, 2) + (2 if boss else 0)
	var wd := randi_range(0, 2) + (2 if boss else 0)
	if wd > 0:
		got["wood"] = wd
	if boss or randf() < 0.3 + minf(0.2, n * 0.005):
		got["iron"] = (2 if boss else 1)
	if boss or (n >= 10 and randf() < 0.08):
		got["silver"] = 1
	for k in got:
		add_mat(k, int(got[k]))
	return got

## What a repair to full costs now: {"gold": int, "mats": {kind: n}}.
func repair_cost(it: Dictionary) -> Dictionary:
	var miss := DUR_MAX - dur(it)
	if miss <= 0:
		return {"gold": 0, "mats": {}}
	var f := float(miss) / DUR_MAX
	var r := clampi(int(it["rar"]), 0, REPAIR_MATS.size() - 1)
	var mats := {}
	for k in REPAIR_MATS[r]:
		mats[k] = maxi(1, int(ceil(float(REPAIR_MATS[r][k]) * f)))
	var gold := maxi(1, int(round((10.0 + int(it["lvl"]) * 3.0) * (1.0 + r * 0.6) * (1.0 + int(it["plus"]) * 0.1) * f)))
	return {"gold": gold, "mats": mats}

func can_repair(it: Dictionary) -> bool:
	var c := repair_cost(it)
	if c["mats"].is_empty() or int(S["gold"]) < int(c["gold"]):
		return false
	for k in c["mats"]:
		if mat_count(k) < int(c["mats"][k]):
			return false
	return true

func repair(it: Dictionary) -> bool:
	if not can_repair(it):
		return false
	var c := repair_cost(it)
	S["gold"] = int(S["gold"]) - int(c["gold"])
	for k in c["mats"]:
		S["mats"][k] = mat_count(k) - int(c["mats"][k])
	it["dur"] = DUR_MAX
	it["shine"] = true   # the next time it is seen in a duel, it gleams
	it["fresh"] = true   # polished look until it wears again
	it.erase("stain")    # the smith cleans it too
	return true

func sell_val(it: Dictionary) -> int:
	return int(round((5.0 + float(it["lvl"]) * 3.0) * (1.0 + float(it["rar"])) * (1.0 + float(it["plus"]) * 0.3)))

# ---------- whetstones ----------
## A whetstone restores some durability to a weapon anywhere, no Smith needed.
## Bought from the Merchant; bosses sometimes drop one.
const WHET_DUR := 25
const WHET_MAX := 5

func whets() -> int:
	return int(S.get("whet", 0))

func whet_cost() -> int:
	return 30 + int(S["stage"]) * 2

func buy_whet() -> bool:
	var c := whet_cost()
	if int(S["gold"]) < c or whets() >= WHET_MAX:
		return false
	S["gold"] = int(S["gold"]) - c
	S["whet"] = whets() + 1
	return true

func can_whet(it) -> bool:
	return it != null and whets() > 0 and dur(it) < DUR_MAX

## Whetstones needed to bring a weapon back to full (each +WHET_DUR).
func whet_need(it) -> int:
	if it == null:
		return 0
	return ceili(float(DUR_MAX - dur(it)) / float(WHET_DUR))

## Sharpen a weapon: +25 durability (a broken one works again once above 0).
func use_whet(it) -> bool:
	if not can_whet(it):
		return false
	it["dur"] = mini(DUR_MAX, dur(it) + WHET_DUR)
	S["whet"] = whets() - 1
	return true

func pot_cost() -> int:
	return 15 + int(S["stage"]) * 3

func icon_path(it: Dictionary) -> String:
	return "res://assets/icons/%s_%d.png" % [String(it["type"]).to_lower().replace(" ", "_"), int(it["rar"])]

# ---------------- hero ----------------
func stats() -> Dictionary:
	var c: Dictionary = CL[S["cls"]]
	var l := float(int(S["lvl"]) - 1)
	var s := {"hp": c["hp"] + c["g"][0] * l, "atk": c["atk"] + c["g"][1] * l, "def": c["def"] + c["g"][2] * l,
		"crit": float(c["crit"]), "cd": 60.0, "gold": 0.0, "xp": 0.0, "leech": 0.0, "skill": 0.0, "guard": 0.0, "start": 0.0}
	var mp := {"dps": "atk", "str": "atk", "cc": "crit"}
	for k in S["eq"]:
		var it = S["eq"][k]
		if it == null:
			continue
		var wm := dur_mult(it)
		for t in it["st"]:
			var key: String = mp.get(t, t)
			s[key] = float(s.get(key, 0.0)) + val(it, t) * wm
		for g in it.get("sock", []):
			if String(g) != "":
				var gs := gem_stat(g)
				var gk: String = mp.get(gs[0], gs[0])
				s[gk] = float(s.get(gk, 0.0)) + gs[1]
	var sw := sig()
	for k in sw.get("st", {}):
		s[k] = float(s.get(k, 0.0)) + sword_stat(sw, k)
	var sk: Dictionary = Meta.bonuses().duplicate()
	for k in set_bonus():
		sk[k] = float(sk.get(k, 0.0)) + float(set_bonus()[k])
	# second class: 15% of its base stats
	var c2 := second_cls()
	if c2 != "":
		s["hp"] += CL[c2]["hp"] * 0.15
		s["atk"] += CL[c2]["atk"] * 0.15
		s["def"] += CL[c2]["def"] * 0.15
	# crowns from Rebirth: each one +3% Attack and Health, +2% Defense, +5% Gold find
	var cr := crowns()
	if cr > 0:
		sk["atkp"] = float(sk.get("atkp", 0.0)) + cr * 3.0
		sk["hpp"] = float(sk.get("hpp", 0.0)) + cr * 3.0
		sk["defp"] = float(sk.get("defp", 0.0)) + cr * 2.0
		sk["gold"] = float(sk.get("gold", 0.0)) + cr * 5.0
	# the player's commander: level/stars percents + gear (scripts/commanders.gd)
	var cb: Dictionary = Cmdrs.stat_bonus()
	for k in cb:
		sk[k] = float(sk.get(k, 0.0)) + float(cb[k])
	for t in sk:
		if t in ["atkp", "hpp", "defp"]:
			continue
		s[t] = float(s.get(t, 0.0)) + float(sk[t])
	s["atk"] = float(s["atk"]) * (1.0 + float(sk.get("atkp", 0.0)) / 100.0)
	s["hp"] = float(s["hp"]) * (1.0 + float(sk.get("hpp", 0.0)) / 100.0)
	s["def"] = float(s["def"]) * (1.0 + float(sk.get("defp", 0.0)) / 100.0)
	for t in s:
		s[t] = int(round(s[t]))
	var uq := {}
	for k in S["eq"]:
		if S["eq"][k] != null and String(S["eq"][k].get("uq", "")) != "":
			uq[String(S["eq"][k]["uq"])] = true
	if String(sw.get("uq", "")) != "":
		uq[String(sw["uq"])] = true
	s["uq"] = uq
	s["crit"] = mini(60, s["crit"])
	s["leech"] = mini(25, s["leech"])
	s["guard"] = mini(60, s["guard"])
	s["start"] = mini(3, s["start"])   # base 2 energy + 3 = a full bar at most
	return s

## One number for the hero's overall strength, shown on the home screen.
func power() -> int:
	var s := stats()
	return int(s["hp"] + s["atk"] * 6 + s["def"] * 4 + s["crit"] * 5 + s["cd"] + s["skill"] + s["leech"] * 5)

# ---------------- gear sets ----------------
func set_count(k: String) -> int:
	var n := 0
	for sl in S["eq"]:
		var it = S["eq"][sl]
		if it != null and String(it.get("set", "")) == k:
			n += 1
	return n

func set_bonus() -> Dictionary:
	var b := {}
	for k in SET_ORDER:
		var n := set_count(k)
		var parts := []
		if n >= 2:
			parts.append(SETS[k]["b2"])
		if n >= 4:
			parts.append(SETS[k]["b4"])
		for part in parts:
			for st in part:
				b[st] = float(b.get(st, 0.0)) + float(part[st])
	return b

# ---------------- second class ----------------
## The chosen second class, "" until level 30 and a choice is made.
func second_cls() -> String:
	if int(S["lvl"]) < SECOND_LVL:
		return ""
	return String(S.get("cls2", ""))

func can_pick_second() -> bool:
	return int(S["lvl"]) >= SECOND_LVL and String(S.get("cls2", "")) == ""

# ---------------- rebirth (prestige) ----------------
func crowns() -> int:
	return int(S.get("crowns", 0))

func can_rebirth() -> bool:
	return int(S["best"]) >= REBIRTH_STAGE

func rebirth_crowns() -> int:
	return maxi(1, int(int(S["best"]) / 25.0))

## Start over at stage 1 and level 1 with permanent crowns. Keeps name, class, second class choice,
## gems, crowns and cosmetics; gear, gold, skill points and stage progress reset.
func rebirth() -> int:
	var gain := rebirth_crowns()
	S["crowns"] = crowns() + gain
	S["rebirths"] = int(S.get("rebirths", 0)) + 1
	S["best_ever"] = maxi(int(S.get("best_ever", 0)), int(S["best"]))
	S["lvl"] = 1
	S["xp"] = 0
	S["stage"] = 1
	S["best"] = 0
	S["gold"] = 40 + crowns() * 60
	S["potions"] = 2
	S["sk"] = {}
	S["inv"] = []
	S["loot"] = null
	S["eq"] = {"weapon": mk_item("weapon", 1, 1, S["cls"]), "armor": null, "helm": null, "charm": null}
	S["foe"] = mk_foe(1)
	save_game()
	return gain

## Rank title shown next to the hero name, by crowns.
func crown_title() -> String:
	var c := crowns()
	if c <= 0:
		return ""
	var t := ["Crowned", "Twice-Crowned", "High Crown", "Crown Lord", "Crown King", "Crown 96"]
	var i := mini(t.size() - 1, int(c / 4.0))
	if c >= 96:
		i = t.size() - 1
	elif i == t.size() - 1:
		i -= 1
	return t[i]

func mk_foe(n: int) -> Dictionary:
	var boss := n % 5 == 0
	var cls: String = pick(ORDER)
	# one stage in five past chapter 1's oasis is the land's Bladecaster, besides those drawn
	if n > 10 and n % 5 == 2:
		cls = "shooters"
	var c: Dictionary = CL[cls]
	var f := (0.8 + 0.15 * (n - 1)) * pow(1.02, n - 1)
	var fd := (0.8 + 0.12 * (n - 1)) * pow(1.01, n - 1)
	var nm: String = (pick(BOSSN) + " " + pick(BOSST)) if boss else (pick(ADJ) + " " + ("Bladecaster" if StoryData.bladecaster(n, cls) != "" else c["unit"]))
	return {"stage": n, "boss": boss, "cls": cls, "name": nm,
		"hp": int(round(c["hp"] * f * (1.35 if boss else 1.0))), "atk": int(round(c["atk"] * f * (1.1 if boss else 1.0))),
		"def": int(round(c["def"] * fd)), "crit": int(c["crit"]) + (5 if boss else 0), "rar": 3 if boss else mini(3, int(n / 12.0)),
		"el": pick(ELEM_ORDER) if (boss or n >= 3) else ""}

# ---------------- elements ----------------
## The element that is strong against el ("" if none).
func weak_to(el: String) -> String:
	for k in ELEM:
		if ELEM[k]["beats"] == el:
			return k
	return ""

## Damage multiplier for an attack of element a against a target of element b.
func elem_mult(a: String, b: String) -> float:
	if a == "" or b == "":
		return 1.0
	if ELEM[a]["beats"] == b:
		return 1.35
	if a == b:
		return 0.75
	return 1.0

func weapon_el() -> String:
	var w = S["eq"].get("weapon")
	var el := "" if w == null else String(w.get("el", ""))
	if el == "":
		el = String(sig().get("el", ""))
	return el

func el_name(el: String) -> String:
	return "None" if el == "" else String(ELEM[el]["n"])

func el_bb(el: String) -> String:
	return "[color=#a9a293]None[/color]" if el == "" else "[color=%s]%s[/color]" % [ELEM[el]["c"], ELEM[el]["n"]]

func imbue_cost() -> int:
	return 60 + int(S["stage"]) * 12

func matchup(a: String, b: String) -> Dictionary:
	if BEATS[a] == b:
		return {"k": "good", "t": "%s beat %s: you deal +30%% damage." % [CL[a]["n"], CL[b]["n"]]}
	if BEATS[b] == a:
		return {"k": "bad", "t": "%s beat %s: you deal 20%% less." % [CL[b]["n"], CL[a]["n"]]}
	return {"k": "", "t": "Even matchup: no class bonus."}

func civ(id: String) -> Dictionary:
	for c in CIVS:
		if c["id"] == id:
			return c
	return {}

## Commanders of a civilization: [{"id": rig id or "", "cls", "n"}]; id "" = classic class hero
## (named after its class).
## Commanders won only on the Lucky Wheel (Yahya, Dec 27: Saladin leaves the commander
## choice at release). WHEEL_ONLY_ON stays false until Arabia has another commander
## with a 3D model: today Saladin is its only one.
const WHEEL_ONLY := ["foe_saladin"]
const WHEEL_ONLY_ON := false

func commanders(civ_id: String, all_of_them := false) -> Array:
	var out := []
	for id in EditIO.tweaks():
		var g: Dictionary = EditIO.tweaks()[id].get("_game", {})
		if String(g.get("role", "")) == "hero" and String(g.get("civ", "")) == civ_id and CL.has(String(g.get("cls", ""))):
			# a wheel-only commander is not offered until the player has won him
			if not all_of_them and WHEEL_ONLY_ON and String(id) in WHEEL_ONLY and not Cmdrs.owned(String(id)):
				continue
			# a Battle Pass commander shows only to players who own him
			if not all_of_them and BattlePass.only(String(id)) and not Cmdrs.owned(String(id)):
				continue
			out.append({"id": String(id), "cls": String(g["cls"]), "n": cmdr_name(String(id))})
	for k in ORDER:
		out.append({"id": "", "cls": k, "n": String(CL[k]["n"])})
	return out

## "foe_saladin" -> "Saladin"
func cmdr_name(id: String) -> String:
	var nm := String(BattlePass.real(id).get("n", RigTweaks.T.get(id, {}).get("_game", {}).get("n", "")))
	if nm != "":
		return nm  # a name set by hand, e.g. "Philip II"
	for pre in ["foe_", "hero_", "ldr_", "npc_"]:
		if id.begins_with(pre):
			id = id.substr(pre.length())
	return id.replace("_", " ").capitalize()

## "Two Heavens": the line under his name, "" = none.
func cmdr_title(id: String) -> String:
	return String(BattlePass.real(id).get("t", EditIO.tweaks().get(id, {}).get("_game", {}).get("t", "")))

func cmdr_can_change() -> bool:
	return S != null and int(S["lvl"]) >= CMDR_LVL

func new_hero(name: String, cls: String) -> void:
	S = {"v": 2, "name": name, "cls": cls, "lvl": 1, "xp": 0, "gold": 40, "stage": 1, "best": 0, "wins": 0, "potions": 2,
		"eq": {"weapon": mk_item("weapon", 1, 0, cls), "armor": null, "helm": null, "charm": null}, "inv": [], "loot": null, "gems": {}, "mats": {}}
	S["born"] = Time.get_unix_time_from_system()  # Mail: server letters marked old_only skip newer heroes
	S["foe"] = mk_foe(1)
	save_game()
	Analytics.event("hero_created", {"cls": cls})

func find_item(id: String) -> Dictionary:
	for k in S["eq"]:
		var it = S["eq"][k]
		if it != null and str(it["id"]) == id:
			return {"it": it, "eq": true}
	for it in S["inv"]:
		if str(it["id"]) == id:
			return {"it": it, "eq": false}
	return {}

func all_items() -> Array:
	var out := []
	for k in SLOT_ORDER:
		if S["eq"].get(k) != null:
			out.append(S["eq"][k])
	out.append_array(S["inv"])
	return out

func equip(id: String) -> void:
	for i in S["inv"].size():
		var it = S["inv"][i]
		if str(it["id"]) == id:
			S["inv"].remove_at(i)
			var old = S["eq"].get(it["slot"])
			if old != null:
				S["inv"].append(old)
			S["eq"][it["slot"]] = it
			save_game()
			return

## Smelting at the Blacksmith: a spare item (in the bag, not worn) becomes materials.
## Metal by rarity, weapons also give wood (the haft), forging adds iron, and gems
## set in it go back to the pouch.
const SMELT := [
	{"stone": 1, "iron": 1},
	{"stone": 1, "iron": 2},
	{"iron": 3},
	{"iron": 4, "silver": 1},
	{"iron": 5, "silver": 2},
]

func smelt_yield(it: Dictionary) -> Dictionary:
	var r := clampi(int(it["rar"]), 0, SMELT.size() - 1)
	var y: Dictionary = SMELT[r].duplicate()
	if String(it["slot"]) == "charm":
		# accessories are mostly precious metal
		y = {"stone": 1} if r < 2 else {"silver": r - 1}
	elif String(it["slot"]) == "weapon":
		y["wood"] = 1
	var extra := int(floor(int(it.get("plus", 0)) / 3.0))
	if extra > 0:
		y["iron"] = int(y.get("iron", 0)) + extra
	return y

## Smelts a bag item; returns what it gave (empty if the id is not in the bag).
func smelt(id: String) -> Dictionary:
	for i in S["inv"].size():
		var it: Dictionary = S["inv"][i]
		if str(it["id"]) != id:
			continue
		var y := smelt_yield(it)
		for k in y:
			add_mat(k, int(y[k]))
		for g in it.get("sock", []):
			if String(g) != "":
				add_gem(String(g))
		S["inv"].remove_at(i)
		return y
	return {}

func sell(id: String) -> void:
	for i in S["inv"].size():
		if str(S["inv"][i]["id"]) == id:
			S["gold"] = int(S["gold"]) + sell_val(S["inv"][i])
			S["inv"].remove_at(i)
			save_game()
			return

# ---------------- save ----------------
func save_game() -> void:
	if S == null or no_save:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"save": S, "sound": sound_on, "vib": vib_on, "stats": stats_on, "ctrl": ctrl, "fxl": fx_lite, "fxa": fx_auto}))
	PlayGames.on_local_saved()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	sound_on = bool(d.get("sound", true))
	vib_on = bool(d.get("vib", true))
	stats_on = bool(d.get("stats", true))
	fx_lite = clampi(int(d.get("fxl", -1)), -1, 1)
	fx_auto = bool(d.get("fxa", false))
	var c = d.get("ctrl")
	if typeof(c) == TYPE_DICTIONARY:
		ctrl = {"swap": bool(c.get("swap", false)), "pos": c.get("pos", {}) if typeof(c.get("pos")) == TYPE_DICTIONARY else {}}
	S = d.get("save")
	# the old 3x3 skill grid became the skill web: its points come back free
	SkillWeb.migrate()
	# victory poses for levels already reached
	Emotes.sync_level()
	# two currencies (Dec 17): old Crown Shards become gems, one for one (Store.gems())
	if S != null and S.has("shards"):
		S["gem_bal"] = int(S.get("gem_bal", 0)) + int(S["shards"])
		S.erase("shards")
	# weapon wear: old saves start with no materials and fully repaired weapons
	if S != null and typeof(S.get("mats")) != TYPE_DICTIONARY:
		S["mats"] = {}
	if S != null and not S["eq"].has("armor"):
		for k in SLOT_ORDER:
			if not S["eq"].has(k):
				S["eq"][k] = null

func wipe() -> void:
	S = null
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
