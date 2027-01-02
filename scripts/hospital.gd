class_name Hospital
extends RefCounted
## Arena injuries and the Hospital (Yahya, Dec 19).
##
## Every commander has its own health bar, 0..100 percent. Only online Arena duels
## hurt it (a win takes WIN_HURT, a loss LOSS_HURT); World map battles never do.
## The injury does not weaken the commander: it only keeps it out of the Arena
## once the bar is empty. The Hospital page (scripts/hospital_page.gd, lobby button
## "Hospital") heals with gold, or for free by watching a rewarded ad (FREE_ADS a day).
##
## Save data: Data.S["hosp"] = {"hp": {commander id: percent}, "day": "YYYY-MM-DD", "ads": n}

## Hidden for now (Yahya, Dec 19: "keep it for a later update, hide it now").
## false = no lobby button, no injuries, the Arena is never blocked. Set true to switch it on.
const ENABLED := false

const WIN_HURT := 5
const LOSS_HURT := 10
## The Arena opens while the bar is above this (0 = any health left).
const MIN_TO_FIGHT := 0
## Free heals a day by watching an ad; each one heals AD_HEAL percent.
const FREE_ADS := 3
const AD_HEAL := 100
## Gold for each missing percent: BASE + commander level x PER_LVL.
const GOLD_BASE := 2.0
const GOLD_PER_LVL := 0.3
## The lobby button shows its alert dot at or below this.
const ALERT_AT := 30

static func _st() -> Dictionary:
	var s = Data.S
	if s == null:
		return {"hp": {}, "day": "", "ads": 0}
	if not s.has("hosp") or not (s["hosp"] is Dictionary):
		s["hosp"] = {"hp": {}, "day": "", "ads": 0}
	var h: Dictionary = s["hosp"]
	if not h.has("hp"):
		h["hp"] = {}
	var today := Time.get_date_string_from_system()
	if String(h.get("day", "")) != today:
		h["day"] = today
		h["ads"] = 0
	return h

## Health of a commander in percent (new commanders start healthy).
static func hp(id: String = "") -> int:
	if id == "":
		id = Cmdrs.main_id()
	return clampi(int(_st()["hp"].get(id, 100)), 0, 100)

static func set_hp(id: String, v: int) -> void:
	_st()["hp"][id] = clampi(v, 0, 100)

## Can this commander go into the Arena?
static func can_fight(id: String = "") -> bool:
	return not ENABLED or hp(id) > MIN_TO_FIGHT

## An Arena duel is over: hurt the commander that fought. Returns the percent lost.
static func hurt(won: bool, id: String = "") -> int:
	if not ENABLED:
		return 0
	if id == "":
		id = Cmdrs.main_id()
	var before := hp(id)
	set_hp(id, before - (WIN_HURT if won else LOSS_HURT))
	return before - hp(id)

## Gold to heal a commander fully (0 when healthy).
static func heal_cost(id: String) -> int:
	var miss := 100 - hp(id)
	if miss <= 0:
		return 0
	var lvl := int(Cmdrs.get_c(id).get("lvl", 1))
	return int(ceil(miss * (GOLD_BASE + lvl * GOLD_PER_LVL)))

## Heals with gold. Returns false when the player has too little gold.
static func heal_gold(id: String) -> bool:
	var c := heal_cost(id)
	if c <= 0 or int(Data.S["gold"]) < c:
		return false
	Data.S["gold"] = int(Data.S["gold"]) - c
	set_hp(id, 100)
	Analytics.event("hospital_heal", {"how": "gold", "gold": c})
	Data.save_game()
	return true

static func ads_left() -> int:
	return maxi(0, FREE_ADS - int(_st().get("ads", 0)))

## The free heal after a watched ad.
static func heal_ad(id: String) -> void:
	var h := _st()
	h["ads"] = int(h.get("ads", 0)) + 1
	set_hp(id, hp(id) + AD_HEAL)
	Analytics.event("hospital_heal", {"how": "ad"})
	Data.save_game()

## Should the lobby's Hospital button show its alert dot?
static func alert() -> bool:
	return ENABLED and hp() <= ALERT_AT

## Colour of a health bar: green, yellow, then red.
static func color_of(v: int) -> Color:
	if v > 60:
		return Color("#5fd35a")
	if v > 30:
		return Color("#f2c23a")
	return Color("#e8483a")

static func status_of(v: int) -> String:
	if v <= MIN_TO_FIGHT:
		return "Too hurt for the Arena"
	if v <= ALERT_AT:
		return "Badly hurt"
	if v < 100:
		return "Lightly hurt"
	return "Healthy"
