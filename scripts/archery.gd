class_name Archery
## The midweek event (Yahya, Dec 27): the Archery Range. Open on Tuesday and
## Wednesday, three tries a day, only for players who own a shooter commander.
## One try is 60 seconds of shooting moving targets (scripts/b3d/range3d.gd);
## the score pays prizes that feed the weapons: repair materials, whetstones,
## gold and a sword blueprint at the top.

const TRIES := 3
const TIME := 60.0
## Reached by score, best first. mats = Data.add_mat, whet = whetstones, bp = sword blueprints.
const TIERS := [
	{"at": 700, "n": "Master Archer", "gold": 1500, "whet": 2, "bp": 2, "mats": {"iron": 8, "silver": 5}},
	{"at": 450, "n": "Sharpshooter", "gold": 900, "whet": 1, "bp": 0, "mats": {"iron": 6, "silver": 2}},
	{"at": 220, "n": "Marksman", "gold": 500, "whet": 1, "bp": 0, "mats": {"stone": 5, "wood": 5, "iron": 3}},
	{"at": 0, "n": "Recruit", "gold": 200, "whet": 0, "bp": 0, "mats": {"stone": 3, "wood": 3}},
]

static func _st() -> Dictionary:
	if not Data.S.has("range"):
		Data.S["range"] = {"day": -1, "used": 0, "best": 0}
	var s: Dictionary = Data.S["range"]
	if int(s.get("day", -1)) != Wheel.today():
		s["day"] = Wheel.today()
		s["used"] = 0
	return s

## Day 0 (Jan 1 1970) was a Thursday: 5 = Tuesday, 6 = Wednesday.
static func is_open() -> bool:
	return posmod(Wheel.today(), 7) in [5, 6]

static func days_to_open() -> int:
	return 0 if is_open() else posmod(5 - Wheel.today(), 7)

## Seconds until the event shuts (while open: the end of Wednesday) or opens (while
## shut: the start of Tuesday), by the phone's own clock.
static func secs_to_turn() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var into := int(posmod(int(Time.get_unix_time_from_system()) + bias, 86400))
	var d := posmod(Wheel.today(), 7)
	var days := (7 - d) if is_open() else posmod(5 - d, 7)
	return days * 86400 - into

## "1d 05h 12m", "05h 12m" or "12m 40s".
static func clock_text(secs: int) -> String:
	secs = maxi(0, secs)
	if secs >= 86400:
		return "%dd %02dh %02dm" % [secs / 86400, (secs % 86400) / 3600, (secs % 3600) / 60]
	if secs >= 3600:
		return "%02dh %02dm" % [secs / 3600, (secs % 3600) / 60]
	return "%02dm %02ds" % [secs / 60, secs % 60]

## A number that fits its box: whole up to `whole` digits' worth, then 12.3k, 4.5M
## (Yahya, Dec 27).
static func short(n: int, whole := 9999) -> String:
	if n <= whole:
		return str(n)
	var v := n / 1000000.0 if n >= 1000000 else n / 1000.0
	var unit := "M" if n >= 1000000 else "k"
	var t := ("%.1f" % (floor(v * 10.0) / 10.0)) if v < 100.0 else str(int(v))
	return t.trim_suffix(".0") + unit

static func tries_left() -> int:
	return maxi(0, TRIES - int(_st().get("used", 0)))

static func best() -> int:
	return int(_st().get("best", 0))

## Shooter commanders the player owns.
static func shooters() -> Array:
	var out := []
	for id in RigTweaks.T:
		var g = RigTweaks.T[id].get("_game") if RigTweaks.T[id] is Dictionary else null
		if g is Dictionary and String(g.get("role", "")) == "hero" and String(g.get("cls", "")) == "shooters" and Cmdrs.owned(String(id)):
			out.append(String(id))
	return out

## The 3D model that shoots: the chosen commander if he is a shooter, else the first
## owned shooter with a model. "" = no owned shooter has a 3D model yet.
static func model() -> String:
	var own := shooters()
	var mine := String(Data.S.get("cmdr", ""))
	if mine in own and Char3D.for_commander(mine) != "":
		return Char3D.for_commander(mine)
	for id in own:
		if Char3D.for_commander(id) != "":
			return Char3D.for_commander(id)
	return ""

## "" when the player may shoot now, else the reason shown to him.
static func why_not() -> String:
	if not is_open():
		return "The range opens on Tuesday and Wednesday."
	if shooters().is_empty():
		return "Only players who own a shooter commander may enter."
	if model() == "":
		return "Your shooter commander has no 3D model yet."
	if tries_left() <= 0:
		return "No tries left today."
	return ""

static func use_try() -> void:
	var s := _st()
	s["used"] = int(s.get("used", 0)) + 1
	Data.save_game()

static func tier(score: int) -> Dictionary:
	for t in TIERS:
		if score >= int(t["at"]):
			return t
	return TIERS[TIERS.size() - 1]

static func prize_text(t: Dictionary) -> String:
	var parts := ["%d Gold" % int(t["gold"])]
	for k in t["mats"]:
		parts.append("%d %s" % [int(t["mats"][k]), String(Data.MATS[k]["n"])])
	if int(t["whet"]) > 0:
		parts.append("%d Whetstone%s" % [int(t["whet"]), "" if int(t["whet"]) == 1 else "s"])
	if int(t["bp"]) > 0:
		parts.append("%d Sword Blueprints" % int(t["bp"]))
	return ", ".join(parts)

## One try is over: pays its tier and returns it.
static func pay(score: int) -> Dictionary:
	var t := tier(score)
	var s := _st()
	s["best"] = maxi(int(s.get("best", 0)), score)
	Data.S["gold"] = int(Data.S["gold"]) + int(t["gold"])
	for k in t["mats"]:
		Data.add_mat(String(k), int(t["mats"][k]))
	if int(t["whet"]) > 0:
		Data.S["whet"] = Data.whets() + int(t["whet"])   # a prize may pass the shop's cap
	if int(t["bp"]) > 0:
		Cmdrs.add_bp("sword", int(t["bp"]))
	Data.save_game()
	return t
