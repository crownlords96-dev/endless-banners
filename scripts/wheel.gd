class_name Wheel
## The Lucky Wheel (Yahya, Dec 27): open on FRIDAYS only, each Friday for one
## civilization, and every player may spin. One free spin a Friday; more spins
## cost a ticket (won by winning battles on any day) or gems. The grand prize is
## that civilization's wheel commander (Arabia: Saladin, who is won only here).
## The chance of every prize is shown on the page before a spin (store rule).
## State: Data.S["wheel"] = {"tickets", "free" (day number of the last free spin),
## "dry" (spins since the grand prize), "day" + "won" (tickets won today)}.

const GEM_COST := 30
const TICKET_MAX := 20
const TICKETS_PER_DAY := 5
## After this many spins without the grand prize the next spin gives it.
const PITY := 60
## Which civilization each Friday belongs to, in turn (Arabia on Jan 1, 2027).
const TURN := ["arabia", "japan", "ottomans", "china", "spain", "korea", "byzantium", "sparta", "egypt", "scotland"]
const FIRST_DAY := 20819   # Jan 1, 2027, counted in days since 1970
## The wheel commander of each civilization ("" = not made yet: gems instead).
const HERO := {"arabia": "foe_saladin"}
const NO_HERO_GEMS := 300
const DUP_SHARDS := 30

## The nine wedges, clockwise from the top. w = chances in 1000.
const WEDGES := [
	{"id": "grand", "w": 10},
	{"id": "gold_s", "w": 230, "rw": {"gold": 500}},
	{"id": "key_s", "w": 120, "rw": {"keys": {"silver": 1}}},
	{"id": "book", "w": 230, "rw": {"items": {"xp_m": 1}}},
	{"id": "shards", "w": 120},   # half this Friday's hero, half a shooter commander (SHOOTER_W)
	{"id": "gold_l", "w": 150, "rw": {"gold": 1500}},
	{"id": "key_g", "w": 40, "rw": {"keys": {"gold": 1}}},
	{"id": "gems", "w": 80, "rw": {"gems": 20}},
	{"id": "effect", "w": 20},
]

## Of the shards wedge's weight, the part that pays SHOOTER_SHARDS shards of a shooter
## commander instead (Yahya, Dec 27: shooters also come from the wheel; they open the
## Archery Range). Written on the page as its own line of the odds.
const SHOOTER_W := 60
const SHOOTER_SHARDS := 5

## Every shooter commander of the game (owned or not).
static func shooter_ids() -> Array:
	var out := []
	for id in RigTweaks.T:
		var g = RigTweaks.T[id].get("_game") if RigTweaks.T[id] is Dictionary else null
		if g is Dictionary and String(g.get("role", "")) == "hero" and String(g.get("cls", "")) == "shooters":
			out.append(String(id))
	out.sort()
	return out

## Tests can set the day (days since 1970) instead of the clock.
static var day_override := -1

static func _st() -> Dictionary:
	if Data.S == null:
		return {}
	if not Data.S.has("wheel"):
		Data.S["wheel"] = {"tickets": 0, "free": -1, "dry": 0, "day": -1, "won": 0}
	return Data.S["wheel"]

## Today as days since 1970, by the phone's own clock and time zone.
static func today() -> int:
	if day_override >= 0:
		return day_override
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return int(floor((Time.get_unix_time_from_system() + bias) / 86400.0))

## Jan 1, 1970 was a Thursday: day 1 was a Friday.
static func is_open() -> bool:
	return posmod(today() - 1, 7) == 0

static func days_to_open() -> int:
	return posmod(1 - today(), 7)

## The civilization of this Friday (or of the next one while the wheel is shut).
static func civ() -> String:
	var friday := today() + days_to_open()
	return TURN[posmod((friday - FIRST_DAY) / 7, TURN.size())]

static func hero() -> String:
	return String(HERO.get(civ(), ""))

static func tickets() -> int:
	return int(_st().get("tickets", 0))

static func free_left() -> bool:
	return is_open() and int(_st().get("free", -1)) != today()

## A battle was won: one ticket, at most TICKETS_PER_DAY a day. Returns true when given.
static func win_ticket() -> bool:
	var st := _st()
	if st.is_empty():
		return false
	if int(st.get("day", -1)) != today():
		st["day"] = today()
		st["won"] = 0
	if int(st["won"]) >= TICKETS_PER_DAY or tickets() >= TICKET_MAX:
		return false
	st["won"] = int(st["won"]) + 1
	st["tickets"] = tickets() + 1
	return true

## What the next spin costs: "free", "ticket", "gems" or "" (shut, or no gems).
static func pay_with() -> String:
	if not is_open():
		return ""
	if free_left():
		return "free"
	if tickets() > 0:
		return "ticket"
	if Store.gems() >= GEM_COST:
		return "gems"
	return ""

## What each wedge gives this Friday: {id, name, icon, w, rw}.
static func wedges() -> Array:
	var h := hero()
	var out := []
	for wd in WEDGES:
		var d: Dictionary = wd.duplicate(true)
		match String(wd["id"]):
			"grand":
				if h != "":
					d["name"] = Data.cmdr_name(h)
					d["icon"] = "res://assets/art/settings/icon_crown.png"
				else:
					d["name"] = "%d Gems" % NO_HERO_GEMS
					d["icon"] = "res://assets/icons/gem_currency.png"
					d["rw"] = {"gems": NO_HERO_GEMS}
			"shards":
				if h != "":
					d["name"] = "%s Shards x3" % Data.cmdr_name(h)
					d["icon"] = "res://assets/icons/hero.png"
					d["rw"] = {"items": {"shard:" + h: 3}}
				else:
					d["name"] = "50 Gems"
					d["icon"] = "res://assets/icons/gem_currency.png"
					d["rw"] = {"gems": 50}
			"gold_s":
				d["name"] = "500 Gold"
				d["icon"] = "res://assets/icons/gold.png"
			"gold_l":
				d["name"] = "1,500 Gold"
				d["icon"] = "res://assets/icons/gold.png"
			"key_s":
				d["name"] = "Silver Key"
				d["icon"] = "res://assets/art/tavern/key_silver.png"
			"key_g":
				d["name"] = "Gold Key"
				d["icon"] = "res://assets/art/tavern/key_gold.png"
			"book":
				d["name"] = "XP Book"
				d["icon"] = "res://assets/icons/skills.png"
			"gems":
				d["name"] = "20 Gems"
				d["icon"] = "res://assets/icons/gem_currency.png"
			"effect":
				d["name"] = "Weapon Effect"
				d["icon"] = "res://assets/icons/armory.png"
		# Yahya's own wheel icons (tools/wheel_art.py) replace the stand-ins
		var own := "res://assets/art/wheel/icon_%s.png" % String(wd["id"])
		if ResourceLoader.exists(own):
			d["icon"] = own
		out.append(d)
	return out

## The chance of each wedge in percent, as written on the page.
static func odds() -> Array:
	var out := []
	for d in wedges():
		if String(d["id"]) == "shards" and not shooter_ids().is_empty():
			out.append({"name": String(d["name"]), "icon": d.get("icon", ""), "pct": float(int(d["w"]) - SHOOTER_W) / 10.0})
			out.append({"name": "Shooter Shards x%d" % SHOOTER_SHARDS, "icon": "res://assets/art/range/icon_bow.png", "pct": float(SHOOTER_W) / 10.0})
		else:
			out.append({"name": String(d["name"]), "icon": d.get("icon", ""), "pct": float(d["w"]) / 10.0})
	return out

## One spin: pays, picks a wedge and gives its prize.
## Returns {} when it cannot be paid, else {"i": wedge index, "text": what was won, "grand": bool}.
static func spin(rng: RandomNumberGenerator = null) -> Dictionary:
	var how := pay_with()
	if how == "":
		return {}
	var st := _st()
	match how:
		"free": st["free"] = today()
		"ticket": st["tickets"] = tickets() - 1
		"gems": Store.add_gems(-GEM_COST)
	var list := wedges()
	var i := 0
	var shooter := false
	if int(st.get("dry", 0)) + 1 >= PITY:
		i = 0
	else:
		var roll := rng.randi_range(0, 999) if rng != null else randi() % 1000
		var acc := 0
		for k in list.size():
			acc += int(list[k]["w"])
			if roll < acc:
				i = k
				# the last SHOOTER_W of the shards wedge are the shooter's shards
				shooter = String(list[k]["id"]) == "shards" and roll >= acc - SHOOTER_W and not shooter_ids().is_empty()
				break
	var d: Dictionary = list[i]
	var text := String(d["name"])
	var grand := String(d["id"]) == "grand"
	st["dry"] = 0 if grand else int(st.get("dry", 0)) + 1
	if grand and hero() != "":
		var h := hero()
		var c := Cmdrs.get_c(h)
		if int(c["st"]) < 1:
			c["st"] = 1
			Cmdrs._auto_equip(c)
			text = "%s joins you!" % Data.cmdr_name(h)
		else:
			Cmdrs.add_shards(h, DUP_SHARDS)
			text = "%s again: %d shards" % [Data.cmdr_name(h), DUP_SHARDS]
	elif shooter:
		# a shooter the player does not own yet first, so the shards lead to a new commander
		var all := shooter_ids()
		var want := all.filter(func(x): return not Cmdrs.owned(x))
		if want.is_empty():
			want = all
		var sid: String = want[(rng.randi() if rng != null else randi()) % want.size()]
		Cmdrs.add_shards(sid, SHOOTER_SHARDS)
		text = "%s Shards x%d" % [Data.cmdr_name(sid), SHOOTER_SHARDS]
	elif String(d["id"]) == "effect":
		var free := []
		for id in Treasury.EFFECTS:
			if not Store.owns("wfx_" + String(id)):
				free.append(String(id))
		if free.is_empty():
			Store.add_gems(100)
			text = "100 Gems (you own every effect)"
		else:
			var pickd: String = free[(rng.randi() if rng != null else randi()) % free.size()]
			Store._grant("wfx_" + pickd)
			text = "Weapon effect: %s" % String(Treasury.EFFECTS[pickd].get("n", pickd.capitalize()))
	else:
		Online.grant_reward(d.get("rw", {}))
	Data.save_game()
	return {"i": i, "text": text, "grand": grand, "paid": how,
		"key": "shooter" if shooter else String(d["id"]),
		"icon": "res://assets/art/range/icon_bow.png" if shooter else String(d.get("icon", ""))}
