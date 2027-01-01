class_name ArenaTasks
## Three daily Arena tasks (Yahya, Jan 2): block blows, win duels, break a jar or a crate
## in the castle yard. Counted from every fight started on the Arena page, new each day,
## each pays gold once. Kept in Data.S["arena_tasks"].

const GOLD := 120     # per task; Yahya named no amount, this is a first guess
const TASKS := [
	{"id": "block", "t": "Block 5 blows", "need": 5},
	{"id": "win", "t": "Win 2 duels", "need": 2},
	{"id": "jar", "t": "Break a jar or a crate", "need": 1},
]

static func _d() -> Dictionary:
	var d: Dictionary = Data.S.get("arena_tasks", {})
	var t: String = Meta.today()
	if String(d.get("day", "")) != t:
		d = {"day": t, "have": [0, 0, 0], "claimed": [false, false, false]}
		Data.S["arena_tasks"] = d
	return d

## What the Arena page shows: one line per task.
static func list() -> Array:
	var d := _d()
	var out := []
	for i in TASKS.size():
		var need := int(TASKS[i]["need"])
		out.append({"t": String(TASKS[i]["t"]), "need": need, "have": mini(need, int(d["have"][i])),
			"gold": GOLD, "claimed": bool(d["claimed"][i])})
	return out

## Tasks done and not yet paid.
static func ready() -> int:
	var n := 0
	for r in list():
		if int(r["have"]) >= int(r["need"]) and not bool(r["claimed"]):
			n += 1
	return n

static func done() -> int:
	var n := 0
	for r in list():
		if int(r["have"]) >= int(r["need"]):
			n += 1
	return n

## After an Arena fight: `ms` is Battle3D.match_stats().
static func note(ms: Dictionary, won: bool) -> void:
	var d := _d()
	var h: Array = d["have"]
	h[0] = int(h[0]) + int((ms.get("p", {}) as Dictionary).get("blocked", 0))
	h[1] = int(h[1]) + (1 if won else 0)
	h[2] = int(h[2]) + int(ms.get("broke", 0))
	Data.S["arena_tasks"] = d

## Pays task i once; returns the gold given (0 = not ready or already paid).
static func claim(i: int) -> int:
	var d := _d()
	if i < 0 or i >= TASKS.size() or bool(d["claimed"][i]) or int(d["have"][i]) < int(TASKS[i]["need"]):
		return 0
	d["claimed"][i] = true
	Data.S["gold"] = int(Data.S["gold"]) + GOLD
	Data.S["arena_tasks"] = d
	Data.save_game()
	return GOLD
