class_name MapPrizes
## The set prize of every map stage (the ghost story, 100 stages in ten chapters), on top of the
## duel's own gold, XP and spoils. Yahya, Jan 2 2027: for now gold, refine blueprints, awakening
## stones, star shards, gold heads, chest keys, and a few gems: 200 gems over all hundred stages.
## A stage is won once (the map has no replay), so nothing here is paid twice.

const SLOTS := ["helmet", "chest", "sword", "gloves", "knee", "boots"]
const GEMS_MID := 6       # stage 5 of a chapter
const GEMS_BOSS := 12     # stage 10 of a chapter
const GEMS_LAST := 20     # stage 100, on top of its boss gems: 10 x (6 + 12) + 20 = 200

## What stage n pays: any of gold, gems, heads, shards, bp {slot: n}, res {tier: n}, keys {id: n}.
static func at(n: int) -> Dictionary:
	if n < 1 or n > 100:
		return {}
	var c := (n - 1) / 10 + 1          # chapter 1..10
	var p := (n - 1) % 10 + 1          # place in the chapter 1..10
	var tier: String = Cmdrs.RES_TIERS[clampi((c - 1) / 2, 0, Cmdrs.RES_TIERS.size() - 1)]
	var slot: String = SLOTS[(c + p) % SLOTS.size()]
	match p:
		1: return {"bp": {slot: 2}}
		2: return {"res": {tier: 2}}
		3: return {"shards": 2 + c / 2}
		4: return {"heads": 1 + c / 3}
		5: return {"gold": 200 * c, "gems": GEMS_MID, "keys": {"silver": 1}}
		6: return {"bp": {slot: 3}}
		7: return {"res": {tier: 3}}
		8: return {"shards": 3 + c / 2}
		9: return {"heads": 2 + c / 3}
	var d := {"gold": 500 * c, "gems": GEMS_BOSS, "keys": {"gold": 1}, "shards": 5 + c, "heads": 3, "res": {tier: 4}}
	if n == 100:
		d["gems"] = GEMS_BOSS + GEMS_LAST
	return d

## Pays stage n's prize to the player and returns it (for the result page).
static func grant(n: int) -> Dictionary:
	var d := at(n)
	if d.is_empty() or Data.S == null:
		return d
	if d.has("gold"):
		Data.S["gold"] = int(Data.S["gold"]) + int(d["gold"])
	if d.has("gems"):
		Store.add_gems(int(d["gems"]))
	if d.has("heads"):
		Cmdrs.add_heads(int(d["heads"]))
	if d.has("shards"):
		Cmdrs.add_shards(Cmdrs.main_id(), int(d["shards"]))
	for k: String in d.get("bp", {}):
		Cmdrs.add_bp(k, int(d["bp"][k]))
	for k: String in d.get("res", {}):
		Cmdrs.add_res(k, int(d["res"][k]))
	for k: String in d.get("keys", {}):
		Tavern.add_key(k, int(d["keys"][k]))
	return d

## One line for the result page.
static func text(d: Dictionary) -> String:
	var out := PackedStringArray()
	if d.has("gold"):
		out.append("+%d gold" % int(d["gold"]))
	if d.has("gems"):
		out.append("+%d gems" % int(d["gems"]))
	if d.has("shards"):
		out.append("+%d star shards" % int(d["shards"]))
	if d.has("heads"):
		out.append("+%d gold heads" % int(d["heads"]))
	for k: String in d.get("bp", {}):
		out.append("+%d %s blueprints" % [int(d["bp"][k]), k])
	for k: String in d.get("res", {}):
		out.append("+%d %s awakening stones" % [int(d["res"][k]), k])
	for k: String in d.get("keys", {}):
		out.append("+%d %s key" % [int(d["keys"][k]), k])
	return ", ".join(out)

## The whole table's sums (a check: gems must be 200).
static func totals() -> Dictionary:
	var t := {"gold": 0, "gems": 0, "heads": 0, "shards": 0, "bp": 0, "res": 0, "keys": 0}
	for n in range(1, 101):
		var d := at(n)
		for k: String in ["gold", "gems", "heads", "shards"]:
			t[k] += int(d.get(k, 0))
		for k: String in ["bp", "res", "keys"]:
			for j: String in d.get(k, {}):
				t[k] += int(d[k][j])
	return t
