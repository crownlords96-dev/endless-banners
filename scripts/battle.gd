extends Node2D
## The duel: pixel battlefield, two fighters, turn logic with telegraphed enemy intent.

signal changed
signal finished(win: bool)

var active := false
var busy := false
var n := 1
var turn_no := 1
var log_lines: Array = []
var p: Dictionary = {}
var e: Dictionary = {}

var cam: Camera2D
var spr_p: Puppet
var spr_e: Puppet
var float_layer: CanvasLayer
var PS := 2.0
var VW := 200.0
var VH := 300.0
var t := 0.0
var arrows: Array = []
var sparks: Array = []
var hills: Array = []
var font: Font
var revived := false
var beams: Array = []  # loot shown as rarity-coloured light beams after a win
var beam_t := 0.0
var icon_cache := {}
var vfx: Node2D           # pixel effects layer (scripts/vfx.gd)
var cur_act := ""        # move being resolved, for effects
var shake := 0.0          # screen shake strength in world pixels, decays every frame
var kill_flash := -100.0  # time of the killing blow (white flash)
var ts_base := 1.0       # normal game speed (the smoke test runs faster)
var combo_now := ""       # name of the combo used this turn, for the log and the UI

# Combos: the hero's last moves followed by this move. Longest first.
const COMBOS := [
	{"seq": ["strike", "strike", "heavy"], "n": "Whirlwind", "d": "Strike, Strike, then Heavy: the blow hits twice."},
	{"seq": ["guard", "heavy"], "n": "Riposte", "d": "Guard, then Heavy: +40% damage and it breaks guard."},
	{"seq": ["guard", "skill"], "n": "Focus", "d": "Guard, then your skill: skill +35% power."},
	{"seq": ["heavy", "strike"], "n": "Follow-up", "d": "Heavy, then Strike: +40% critical chance."},
]

func _ready() -> void:
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	spr_e = _mk_sprite()
	spr_p = _mk_sprite()
	vfx = load("res://scripts/vfx.gd").new()
	vfx.z_index = 3
	add_child(vfx)
	float_layer = CanvasLayer.new()
	float_layer.layer = 5
	add_child(float_layer)
	font = load("res://assets/fonts/pixelify.woff2")

func _mk_sprite() -> Puppet:
	var s := Puppet.new()
	s.z_index = 2
	add_child(s)
	return s

func show_battle(on: bool) -> void:
	active = on
	visible = on
	float_layer.visible = on
	if on:
		cam.make_current()

# ---------------- setup ----------------
func start(foe: Dictionary) -> void:
	var s := Data.stats()
	var S = Data.S
	n = int(foe["stage"])
	turn_no = 1
	log_lines = ["Stage %d: %s blocks the road." % [n, foe["name"]]]
	p = _mk_unit({"name": S["name"], "cls": S["cls"], "hp": s["hp"], "atk": s["atk"], "def": s["def"], "crit": s["crit"],
		"cd": s["cd"], "leech": s["leech"], "skill": s["skill"], "guardB": s["guard"], "start": s["start"],
		"helm": S["eq"].get("helm") != null, "boss": false, "uq": s.get("uq", {}), "el": Data.weapon_el(), "cls2": Data.second_cls()}, "p")
	e = _mk_unit({"name": foe["name"], "cls": foe["cls"], "hp": foe["hp"], "atk": foe["atk"], "def": foe["def"],
		"crit": foe["crit"], "cd": 60, "leech": 0, "skill": 0, "guardB": 0, "start": 0, "helm": true, "boss": foe["boss"], "uq": {}, "arena": int(foe.get("arena", 0)), "el": String(foe.get("el", ""))}, "e")
	e["intent"] = ai_pick(e)
	busy = false
	revived = false
	combo_now = ""
	vfx.fx.clear()
	shake = 0.0
	Engine.time_scale = ts_base
	beams = []
	arrows.clear()
	sparks.clear()
	for c in float_layer.get_children():
		c.queue_free()
	spr_p.set_texture(Look.hero_texture())
	spr_e.set_texture(load("res://assets/sprites/foe_%s.png" % e["cls"]))
	_build_hills()
	queue_redraw()
	changed.emit()

func _mk_unit(o: Dictionary, side: String) -> Dictionary:
	o["side"] = side
	o["max"] = int(o["hp"])
	o["hp"] = int(o["hp"])
	o["en"] = 2 + int(o["start"])
	o["guard"] = false
	o["immune"] = false
	o["brace"] = false
	o["buff"] = 0
	o["lunge"] = -100.0
	o["ld"] = 20.0
	o["flash"] = -100.0
	o["dead"] = -1.0
	o["hits"] = 0
	o["warded"] = false
	o["second"] = false
	o["bleed"] = 0
	o["bleed_d"] = 0
	o["burn"] = 0
	o["burn_d"] = 0
	o["critB"] = 0
	o["seq"] = []
	if not o.has("el"):
		o["el"] = ""
	return o

## The combo this move would finish for unit u ({} if none).
func combo_for(a: String, u: Dictionary = {}) -> Dictionary:
	if u.is_empty():
		u = p
	if u.is_empty():
		return {}
	var seq: Array = u.get("seq", [])
	for c in COMBOS:
		var need: Array = c["seq"]
		if need[need.size() - 1] != a or seq.size() < need.size() - 1:
			continue
		var ok := true
		for i in need.size() - 1:
			if seq[seq.size() - (need.size() - 1) + i] != need[i]:
				ok = false
				break
		if ok:
			return c
	return {}

func weakness_tip() -> String:
	var el: String = e.get("el", "")
	if el == "":
		return ""
	return "%s foe · weak to %s" % [Data.el_name(el), Data.el_name(Data.weak_to(el))]

func _build_hills() -> void:
	hills = []
	for x in 1200:
		hills.append([absf(sin(x * 0.035 + 0.0)) * 22.0 + sin(x * 0.11) * 3.0, absf(sin(x * 0.07 + 3.0)) * 10.0 + sin(x * 0.11 + 1.0) * 3.0])

# ---------------- AI and rules ----------------
func ai_pick(u: Dictionary) -> String:
	var r := randf()
	if u["en"] >= 4 and r < (0.6 if u["boss"] else 0.45):
		return "skill"
	if u["en"] >= 2 and r < 0.7:
		return "heavy" if randf() < 0.55 else "strike"
	if randf() < (0.35 if u["en"] < 2 else 0.15):
		return "guard"
	return "strike"

func act_name(u: Dictionary, a: String) -> String:
	if a == "skill":
		return Data.CL[u["cls"]]["sk"]
	if a == "skill2":
		return Data.CL[String(u.get("cls2", u["cls"]))]["sk"] if String(u.get("cls2", "")) != "" else "Skill"
	return {"strike": "Strike", "heavy": "Heavy Blow", "guard": "Guard", "potion": "Potion"}[a]

func intent_tip() -> String:
	var a: String = e["intent"]
	if a == "heavy": return "A big hit is coming. Guard!"
	if a == "guard": return "They will guard. Build energy or use your skill."
	if a == "strike": return "A normal attack. Hit hard now."
	return {"knight": "Charge breaks guard. Strike first!", "infantry": "They will heal. Press the attack.",
		"spears": "They counter any attack. Guard and wait.", "shooters": "Three arrows incoming. Guard!",
		"armored": "Untouchable this turn. Guard and build energy."}[e["cls"]]

func can_act(a: String) -> bool:
	if busy or p.is_empty() or p["hp"] <= 0 or e["hp"] <= 0:
		return false
	if a == "heavy": return p["en"] >= 2
	if a == "skill": return p["en"] >= 4
	if a == "skill2": return String(p.get("cls2", "")) != "" and p["en"] >= 5
	if a == "potion": return int(Data.S["potions"]) > 0 and p["hp"] < p["max"]
	return true

func _stance(u: Dictionary, a: String) -> void:
	match a:
		"strike": u["en"] = mini(5, u["en"] + 1)
		"heavy": u["en"] -= 2
		"guard":
			u["en"] = mini(5, u["en"] + 2)
			u["guard"] = true
		"potion":
			Meta.track("potion")
			Data.S["potions"] = int(Data.S["potions"]) - 1
			var h := mini(u["max"] - u["hp"], int(round(u["max"] * 0.4)))
			u["hp"] += h
			_float(u, "+%d" % h, Color("#8fe08a"), true)
			_fx("heal", u)
			Sfx.play("heal")
		"skill":
			if u["side"] == "p":
				Meta.track("skill")
			u["en"] -= 4
			if u["cls"] == "spears":
				u["guard"] = true
				u["brace"] = true
				_fx("shield", u)
			elif u["cls"] == "armored":
				u["immune"] = true
				_fx("shield", u, {"c": "#f2b03a"})
			elif u["cls"] == "infantry":
				var h2 := mini(u["max"] - u["hp"], int(round(u["max"] * 0.3 * (1.0 + u["skill"] / 100.0))))
				u["hp"] += h2
				u["buff"] = 4
				_float(u, "+%d" % h2, Color("#8fe08a"), true)
				_fx("heal", u)
				_fx("aura", u, {}, "chest")
				Sfx.play("heal")

func _offensive(u: Dictionary, a: String) -> bool:
	return a == "strike" or a == "heavy" or (a == "skill" and u["cls"] != "infantry")

func _dmg(a: Dictionary, tg: Dictionary, mult: float, ignore_guard: bool) -> Dictionary:
	var d: float = a["atk"] * (1.3 if a["buff"] > 0 else 1.0) * mult * 60.0 / (60.0 + tg["def"] * 1.5) * randf_range(0.9, 1.1)
	if Data.BEATS[a["cls"]] == tg["cls"]:
		d *= 1.3
	elif Data.BEATS[tg["cls"]] == a["cls"]:
		d *= 0.8
	var em := Data.elem_mult(String(a.get("el", "")), String(tg.get("el", "")))
	d *= em
	var crit: bool = randf() * 100.0 < a["crit"] + a.get("critB", 0)
	if crit:
		d *= 1.0 + a["cd"] / 100.0
	var au: Dictionary = a.get("uq", {})
	var tu: Dictionary = tg.get("uq", {})
	var note := ""
	if em > 1.0:
		note = "Weak!"
	elif em < 1.0:
		note = "Resist"
	a["hits"] += 1
	if au.has("overpower") and a["hits"] % 3 == 0:
		d *= 1.45
		note = "Overpower"
	if au.has("execute") and tg["hp"] < tg["max"] * 0.3:
		d *= 1.4
	if au.has("giant") and tg["boss"]:
		d *= 1.25
	var blocked: bool = tg["immune"]
	if tu.has("ward") and not tg["warded"]:
		tg["warded"] = true
		blocked = true
	if blocked:
		d = 0.0
	elif tg["guard"] and not ignore_guard:
		d *= maxf(0.12, 0.4 * (1.0 - tg["guardB"] / 100.0))
	var di := 0 if blocked else maxi(1, int(round(d)))
	tg["hp"] = maxi(0, tg["hp"] - di)
	if tg["hp"] <= 0 and tu.has("second") and not tg["second"]:
		tg["second"] = true
		tg["hp"] = 1
		_float(tg, "Second Wind", Color("#6fc3ff"), true)
	if a["leech"] > 0 and di > 0:
		var h := mini(a["max"] - a["hp"], int(round(di * a["leech"] / 100.0)))
		if h > 0:
			a["hp"] += h
	if di > 0 and crit and a["side"] == "p":
		Meta.track("crit")
	if di > 0 and crit:
		if au.has("fervor"):
			a["en"] = mini(5, a["en"] + 1)
		if au.has("bleed"):
			tg["bleed"] = 3
			tg["bleed_d"] = maxi(1, int(round(di * 0.3)))
	# element effects (25% on any landed hit)
	var ael := String(a.get("el", ""))
	if di > 0 and ael != "" and tg["hp"] > 0 and randf() < 0.25:
		match ael:
			"fire":
				tg["burn"] = 3
				tg["burn_d"] = maxi(1, int(round(di * 0.15)))
				_float(tg, "Burn", Color(Data.ELEM["fire"]["c"]), false)
				_fx("flame", tg)
			"ice":
				if tg["en"] > 0:
					tg["en"] -= 1
				_float(tg, "Chilled", Color(Data.ELEM["ice"]["c"]), false)
				_fx("frost", tg)
			"lightning":
				var jolt := mini(tg["hp"], maxi(1, int(round(di * 0.3))))
				tg["hp"] -= jolt
				_float(tg, "Shock %d" % jolt, Color(Data.ELEM["lightning"]["c"]), false)
				_fx("bolt", tg)
	if di > 0 and tu.has("thorns") and a["hp"] > 1:
		var th := mini(a["hp"] - 1, maxi(1, int(round(di * 0.2))))
		a["hp"] -= th
		_float(a, "Thorns %d" % th, Color("#c58cff"), false)
	return {"d": di, "crit": crit, "note": note}

func _impact(tg: Dictionary, r: Dictionary, label := "") -> void:
	tg["flash"] = t
	if r["d"] == 0:
		_float(tg, "Blocked", Color("#f2b03a"), false)
		Sfx.play("block")
		return
	if label == "" and String(r.get("note", "")) != "":
		label = String(r["note"])
	var txt := (label + " " if label != "" else "") + str(r["d"]) + ("!" if r["crit"] else "")
	_float(tg, txt, Color("#f2b03a") if r["crit"] else Color.WHITE, r["crit"])
	var pos := _unit_pos(tg["side"])
	for i in 16:
		sparks.append({"p": Vector2(pos.x, pos.y - 10 * pos.z), "v": Vector2(randf_range(-2, 2), randf_range(-3, -0.5)), "l": 28, "c": Color("#f2b03a") if r["crit"] else Color("#ffe0c0")})
	var att: Dictionary = p if tg["side"] == "e" else e
	var ael := String(att.get("el", ""))
	var scol: String = Data.ELEM[ael]["c"] if ael != "" else "#ffffff"
	_fx("slash", tg, {"c": scol, "dir": 1.0 if att["side"] == "p" else -1.0})
	if r["crit"]:
		_fx("burst", tg, {"c": "#ffd24a"})
	if cur_act == "heavy" or (cur_act == "skill" and att["cls"] == "armored"):
		_fx("ring", tg, {}, "feet")
	Sfx.play("crit" if r["crit"] else "hit")
	shake = maxf(shake, 5.0 if r["crit"] else 2.5)
	if r["crit"] and tg["hp"] > 0:
		_hitstop(0.07)
	if tg["hp"] <= 0:
		tg["dead"] = t
		_fx("smoke", tg)
		_slowmo()
	changed.emit()

## Spawn a pixel effect on a unit. at: "chest" or "feet".
func _fx(kind: String, u: Dictionary, opts := {}, at := "chest") -> void:
	var pos := _unit_pos(u["side"])
	var sc := pos.z * (1.2 if u["boss"] else 1.0)
	var y := pos.y - (10.0 * sc if at == "chest" else sc)
	if not opts.has("dir"):
		opts["dir"] = 1.0 if u["side"] == "p" else -1.0
	vfx.spawn(kind, Vector2(pos.x, y), pos.z, opts)

## Freeze the action for a blink so a big hit lands with weight.
func _hitstop(real_s: float) -> void:
	Engine.time_scale = ts_base * 0.05
	await get_tree().create_timer(real_s, true, false, true).timeout
	if Engine.time_scale < ts_base and t - kill_flash > 0.8:
		Engine.time_scale = ts_base

## Killing blow: white flash, heavy shake and a moment of slow motion.
func _slowmo() -> void:
	kill_flash = t
	shake = 9.0
	Engine.time_scale = ts_base * 0.25
	await get_tree().create_timer(0.75 / ts_base, true, false, true).timeout
	Engine.time_scale = ts_base

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _attack(a: Dictionary, tg: Dictionary, act: String) -> void:
	var c: String = a["cls"]
	var mult := 1.9 if act == "heavy" else 1.0
	var hits := 1
	var ig := false
	var dealt := 0
	if act == "skill":
		if c == "knight":
			mult = 2.6
			ig = true
		elif c == "shooters":
			mult = 0.8
			hits = 3
		elif c == "armored":
			mult = 1.3
		mult *= 1.0 + a["skill"] / 100.0
	if a["side"] == "p":
		match combo_now:
			"Riposte":
				mult *= 1.4
				ig = true
			"Focus":
				mult *= 1.35
			"Whirlwind":
				hits = 2
				mult *= 0.8
			"Follow-up":
				a["critB"] = 40
	var pa := _unit_pos(a["side"])
	var pt := _unit_pos(tg["side"])
	cur_act = act
	if act == "skill":
		match c:
			"knight": _fx("dash", a)
			"shooters": _fx("arrows", tg, {"dir": 1.0 if a["side"] == "p" else -1.0})
		if a["boss"]:
			_fx("meteor", tg, {"dir": 1.0 if a["side"] == "p" else -1.0})
			await _wait(0.25)
	if a["side"] == "p":
		match combo_now:
			"Whirlwind": _fx("whirl", a)
			"Focus": _fx("aura", a)
			"Riposte": _fx("chain", tg, {"c": "#ffffff", "from": Vector2(-(pt.x - pa.x) / pa.z, 0)})
			"Follow-up": _fx("ring", a, {"c": "#ffd24a"}, "feet")
	for i in hits:
		if tg["hp"] <= 0:
			break
		if c == "shooters":
			var dirx := 8.0 if a["side"] == "p" else -8.0
			arrows.append({"a": Vector2(pa.x + dirx * pa.z, pa.y - 6 * pa.z), "b": Vector2(pt.x, pt.y - 8 * pt.z), "t0": t, "d": 0.28})
			Sfx.play("bow")
			await _wait(0.28)
		else:
			a["ld"] = absf(pt.x - pa.x) - (22.0 if (c == "knight" or c == "spears") else 14.0) * pa.z
			a["lunge"] = t
			Sfx.play("swing")
			await _wait(0.17)
		var r := _dmg(a, tg, mult, ig)
		dealt += r["d"]
		_impact(tg, r, combo_now if (a["side"] == "p" and combo_now != "" and i == 0) else "")
		await _wait(0.14 if hits > 1 else 0.3)
	a["critB"] = 0
	cur_act = ""
	if tg["brace"] and tg["hp"] > 0 and a["hp"] > 0 and dealt > 0:
		log_lines.append("%s counters from a braced stance!" % tg["name"])
		tg["ld"] = absf(pt.x - pa.x) - 22.0 * pt.z
		tg["lunge"] = t
		await _wait(0.17)
		var r2 := _dmg(tg, a, 1.5, true)
		_impact(a, r2, "Counter")
		await _wait(0.32)

func do_turn(act: String) -> void:
	if not can_act(act):
		return
	var ea: String = e["intent"]
	busy = true
	# second-class skill: costs 5 energy and is resolved as that class's skill
	var main_cls: String = p["cls"]
	if act == "skill2":
		p["en"] -= 1
		p["cls"] = p["cls2"]
		act = "skill"
	for u in [p, e]:
		u["guard"] = false
		u["immune"] = false
		u["brace"] = false
	var cb := combo_for(act)
	combo_now = String(cb.get("n", ""))
	_stance(p, act)
	if combo_now == "Focus" and p["cls"] == "infantry":
		var fh := mini(p["max"] - p["hp"], int(round(p["max"] * 0.1)))
		p["hp"] += fh
	_stance(e, ea)
	log_lines.append("Turn %d: you use %s, the foe uses %s." % [turn_no, act_name(p, act), act_name(e, ea)])
	if combo_now != "":
		log_lines.append("Combo: %s!" % combo_now)
		Meta.track("combo")
		_float(p, combo_now + "!", Color("#ffd24a"), true)
	p["seq"].append(act if act != "potion" else "")
	if p["seq"].size() > 3:
		p["seq"].pop_front()
	if combo_now != "":
		p["seq"] = []
	changed.emit()
	if _offensive(p, act):
		await _attack(p, e, act)
	p["cls"] = main_cls
	if e["hp"] > 0 and p["hp"] > 0 and _offensive(e, ea):
		await _attack(e, p, ea)
	for u in [p, e]:
		if u["buff"] > 0:
			u["buff"] -= 1
		if u["bleed"] > 0 and u["hp"] > 0 and p["hp"] > 0 and e["hp"] > 0:
			u["bleed"] -= 1
			u["hp"] = maxi(0, u["hp"] - u["bleed_d"])
			_float(u, "Bleed %d" % u["bleed_d"], Color("#ff5a5a"), false)
			log_lines.append("%s bleeds for %d." % [u["name"], u["bleed_d"]])
			if u["hp"] <= 0:
				u["dead"] = t
			changed.emit()
		if u["burn"] > 0 and u["hp"] > 0 and p["hp"] > 0 and e["hp"] > 0:
			u["burn"] -= 1
			u["hp"] = maxi(0, u["hp"] - u["burn_d"])
			_float(u, "Burn %d" % u["burn_d"], Color(Data.ELEM["fire"]["c"]), false)
			log_lines.append("%s burns for %d." % [u["name"], u["burn_d"]])
			if u["hp"] <= 0:
				u["dead"] = t
				_slowmo()
			changed.emit()
	turn_no += 1
	if e["hp"] <= 0 or p["hp"] <= 0:
		if e["hp"] <= 0 and p["hp"] > 0:
			_fx("levelup", p)
		await _wait(0.7)
		busy = false
		finished.emit(e["hp"] <= 0)
		return
	e["intent"] = ai_pick(e)
	busy = false
	changed.emit()

# ---------------- drawing ----------------
func _unit_pos(side: String) -> Vector3:
	var gy := roundf(VH * 0.62)
	var sc := clampf(floor(minf(VH * 0.22 / 18.0, VW * 0.23 / 14.0)), 2.0, 6.0)
	return Vector3(round(VW * (0.3 if side == "p" else 0.7)), gy + 3, sc)

func _float(u: Dictionary, txt: String, col: Color, big: bool) -> void:
	var pos := _unit_pos(u["side"])
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 26 if big else 20)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#0b0e14"))
	l.add_theme_constant_override("outline_size", 6)
	# stack labels that pop at nearly the same moment so they never overlap
	var key := "fl_" + String(u["side"])
	var stack := 0
	if t - float(get_meta(key + "_t", -9.0)) < 0.35:
		stack = int(get_meta(key + "_n", 0)) + 1
	set_meta(key + "_t", t)
	set_meta(key + "_n", stack)
	l.position = Vector2(pos.x * PS - 30 + randf_range(-10, 10), (pos.y - 22 * pos.z) * PS - (stack % 4) * 26)
	float_layer.add_child(l)
	# pop in, arc up and drift sideways, then fade
	l.pivot_offset = Vector2(30, 14)
	l.scale = Vector2(0.4, 0.4)
	var side := -1.0 if u["side"] == "p" else 1.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2(1.35, 1.35) if big else Vector2(1.1, 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 56, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:x", l.position.x + side * randf_range(8, 22), 1.1)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)

func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	var vis := get_viewport().get_visible_rect().size
	PS = clampf(round(minf(vis.x / 190.0, vis.y / 150.0)), 2.0, 5.0)
	VW = vis.x / PS
	VH = vis.y / PS
	cam.zoom = Vector2(PS, PS)
	cam.position = Vector2.ZERO
	shake = maxf(0.0, shake - delta * 30.0)
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round() if shake > 0.3 else Vector2.ZERO
	if p.is_empty():
		return
	for pair in [[p, spr_p], [e, spr_e]]:
		var u: Dictionary = pair[0]
		var s: Puppet = pair[1]
		var pos := _unit_pos(u["side"])
		var sc := pos.z * (1.2 if u["boss"] else 1.0)
		var f := 1.0 if u["side"] == "p" else -1.0
		var dx := 0.0
		var k: float = (t - u["lunge"]) / 0.34
		if k >= 0.0 and k < 1.0:
			dx = sin(k * PI) * u["ld"]
		var sh := 0.0
		if t - u["flash"] < 0.26:
			sh = round(sin(t * 120.0) * 2.0)
		var dead := 0.0
		if u["hp"] <= 0 and u["dead"] >= 0.0:
			dead = minf(1.0, (t - u["dead"]) / 0.45)
		# puppet animation: what is this unit doing right now?
		var other: Dictionary = e if u["side"] == "p" else p
		var ft: float = t - u["flash"]
		if u["hp"] <= 0:
			s.pose("die", dead, t)
		elif k >= 0.0 and k < 1.0:
			s.pose("attack", k, t)
		elif ft >= 0.0 and ft < 0.3:
			s.pose("hit", ft / 0.3, t)
		elif other["hp"] <= 0:
			s.pose("cheer", 0.0, t)
		else:
			s.pose("idle", 0.0, t + (0.5 if u["side"] == "e" else 0.0))
		# body is 14 px wide, its left edge sits 7 px left of the unit's centre
		s.place(round(pos.x + dx * f - 7 * sc + sh), round(pos.y - 23 * sc + dead * 6 * sc), sc, u["side"] == "e")
		s.modulate = Color(8, 8, 8, 1) if t - u["flash"] < 0.1 else Color(1, 1, 1, 1.0 - dead * 0.6)
	for sp in sparks:
		sp["p"] = sp["p"] + sp["v"]
		sp["v"] = sp["v"] + Vector2(0, 0.15)
		sp["l"] -= 1
	sparks = sparks.filter(func(x): return x["l"] > 0)
	arrows = arrows.filter(func(x): return t - x["t0"] < x["d"])
	queue_redraw()

func _draw() -> void:
	if p.is_empty():
		return
	var w := ceilf(VW) + 1
	var h := ceilf(VH) + 1
	var gy := roundf(h * 0.62)
	if e.get("boss", false):
		_draw_dungeon(w, h, gy)
	else:
		_draw_field(w, h, gy)
	_draw_units()
	_draw_beams(w, gy)
	var kf := t - kill_flash
	if kf >= 0.0 and kf < 0.18:
		draw_rect(Rect2(-20, -20, w + 40, h + 40), Color(1, 1, 1, 0.55 * (1.0 - kf / 0.18)))

func _draw_field(w: float, h: float, gy: float) -> void:
	var rg := Data.region(n)
	var a := Color(rg["sky"][0])
	var b := Color(rg["sky"][1])
	for i in 6:
		draw_rect(Rect2(0, floor(gy * i / 6.0), w, ceil(gy / 6.0) + 1), a.lerp(b, i / 5.0))
	draw_rect(Rect2(round(w * 0.78), round(h * 0.12), 12, 12), Color("#fff6d0"))
	draw_rect(Rect2(round(w * 0.78) - 2, round(h * 0.12) + 2, 16, 8), Color("#fff6d0"))
	for i in 3:
		var cx := fposmod(t * 6.0 * (i + 1) + i * w * 0.4, w + 60) - 30
		var cy := roundf(h * (0.1 + i * 0.07))
		draw_rect(Rect2(round(cx), cy, 24, 4), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(round(cx) + 5, cy - 3, 14, 3), Color(1, 1, 1, 0.35))
	for L in 2:
		var col := Color(rg["m"][L])
		for x in int(w):
			var hv: float = hills[x % hills.size()][L]
			var y := roundf(gy - (14.0 if L == 1 else 34.0) - hv)
			draw_rect(Rect2(x, y, 1, gy - y), col)
	var tree_a := Color("#3f8a42")
	var tree_b := Color("#2a6a30")
	var x0 := -6
	while x0 < w:
		var r := 6
		draw_circle(Vector2(x0 + 5, gy - r + 1), r, tree_b)
		draw_circle(Vector2(x0 + 4, gy - r), r - 2, tree_a)
		x0 += 11
	draw_rect(Rect2(0, gy, w, h - gy), Color(rg["dt"]))
	draw_rect(Rect2(0, gy, w, 4), Color(rg["gr"]))
	for x in range(0, int(w), 3):
		draw_rect(Rect2(x, gy + 4, 1, 1 + (x * 7) % 3), Color(rg["gr"]))
	for i in int(w * (h - gy) / 40.0):
		draw_rect(Rect2(int(abs(sin(i * 12.9898) * 43758.5453)) % int(w), gy + 6 + int(abs(sin(i * 78.233) * 12345.678)) % maxi(1, int(h - gy - 6)), 2, 1), Color(0, 0, 0, 0.13))

func _draw_units() -> void:
	# shadows and guard rings
	for u in [p, e]:
		var pos := _unit_pos(u["side"])
		var sc := pos.z
		var f := 1.0 if u["side"] == "p" else -1.0
		draw_rect(Rect2(pos.x - 6 * sc, pos.y - sc, 12 * sc, 2 * sc), Color(0, 0, 0, 0.3))
		if u["guard"] or u["immune"]:
			var gc := Color(0.95, 0.69, 0.23, 0.45) if u["immune"] else Color(0.56, 0.83, 1.0, 0.4)
			var gx := pos.x + f * 9 * sc
			for j in range(-8, 9):
				draw_rect(Rect2(gx + f * round(cos(j / 8.0) * 3 * sc) - sc, pos.y - 10 * sc + j * sc, sc, sc), gc)
		if u["buff"] > 0:
			draw_rect(Rect2(pos.x - 8 * sc, pos.y - 21 * sc, 16 * sc, 22 * sc), Color(0.95, 0.69, 0.23, 0.18))
	for ar in arrows:
		var k: float = (t - ar["t0"]) / ar["d"]
		var q: Vector2 = ar["a"].lerp(ar["b"], k)
		q.y -= sin(k * PI) * 12.0
		var d := signf(ar["b"].x - ar["a"].x)
		draw_rect(Rect2(round(q.x - (8 if d > 0 else 0)), round(q.y), 8, 1), Color("#c9a26b"))
		draw_rect(Rect2(round(q.x + (0 if d > 0 else -2)), round(q.y) - 1, 2, 3), Color.WHITE)
	for sp in sparks:
		draw_rect(Rect2(round(sp["p"].x), round(sp["p"].y), 1, 1), sp["c"])

## Rewarded-ad revive after a defeat: back on your feet with half health.
func revive() -> void:
	revived = true
	p["hp"] = int(round(p["max"] * 0.5))
	p["dead"] = -1.0
	p["en"] = maxi(p["en"], 2)
	e["intent"] = ai_pick(e)
	log_lines.append("%s rises again!" % p["name"])
	_float(p, "Revived", Color("#8fe08a"), true)
	Sfx.play("heal")
	busy = false
	changed.emit()

# ---------------- boss dungeon ----------------
func _hash(i: int) -> float:
	return absf(sin(i * 12.9898) * 43758.5453) - floorf(absf(sin(i * 12.9898) * 43758.5453))

func _draw_dungeon(w: float, h: float, gy: float) -> void:
	# back wall of stone bricks
	draw_rect(Rect2(0, 0, w, gy), Color("#2b241f"))
	var bh := 8
	var row := 0
	var y := int(gy) - bh
	while y > -bh:
		var off := 0 if row % 2 == 0 else 8
		var x := -off
		while x < w:
			var shade := 0.85 + _hash(row * 97 + x) * 0.3
			draw_rect(Rect2(x + 1, y + 1, 14, bh - 1), Color("#3a312a") * Color(shade, shade, shade))
			draw_rect(Rect2(x + 1, y + 1, 14, 1), Color("#4a3f35"))
			x += 16
		y -= bh
		row += 1
	# arched doorway at the back
	var dx := roundf(w * 0.5)
	var dw := 34.0
	var dtop := gy - 62.0
	draw_rect(Rect2(dx - dw / 2 - 3, dtop, dw + 6, gy - dtop), Color("#4a3f35"))
	draw_circle(Vector2(dx, dtop), dw / 2 + 3, Color("#4a3f35"))
	draw_rect(Rect2(dx - dw / 2, dtop, dw, gy - dtop), Color("#0d0a0c"))
	draw_circle(Vector2(dx, dtop), dw / 2, Color("#0d0a0c"))
	# hanging crown banner
	var bx := dx - 9
	var by := 6.0
	draw_rect(Rect2(bx - 3, by - 2, 24, 2), Color("#6b4a2a"))
	draw_rect(Rect2(bx, by, 18, 30), Color("#7a1e28"))
	for i in 3:
		draw_rect(Rect2(bx + i * 6, by + 30, 6, 3 + (i % 2) * 3), Color("#7a1e28"))
	draw_rect(Rect2(bx + 1, by, 1, 30), Color("#c89a3a"))
	draw_rect(Rect2(bx + 16, by, 1, 30), Color("#c89a3a"))
	var cx := bx + 4
	var cy := by + 10
	draw_rect(Rect2(cx, cy + 4, 10, 4), Color("#f2b03a"))
	draw_rect(Rect2(cx, cy, 2, 4), Color("#f2b03a"))
	draw_rect(Rect2(cx + 4, cy - 1, 2, 5), Color("#f2b03a"))
	draw_rect(Rect2(cx + 8, cy, 2, 4), Color("#f2b03a"))
	# floor: stone tiles and a red carpet
	draw_rect(Rect2(0, gy, w, h - gy), Color("#3b342e"))
	var ty := gy
	var trow := 0
	while ty < h:
		var th := 6.0 + trow * 2.0
		draw_rect(Rect2(0, ty, w, 1), Color("#26201c"))
		var tx := float(trow % 2) * 10.0
		while tx < w:
			draw_rect(Rect2(tx, ty, 1, th), Color("#26201c"))
			tx += 20.0
		ty += th
		trow += 1
	draw_rect(Rect2(dx - 26, gy, 52, h - gy), Color("#6a1f24"))
	draw_rect(Rect2(dx - 26, gy, 2, h - gy), Color("#c89a3a"))
	draw_rect(Rect2(dx + 24, gy, 2, h - gy), Color("#c89a3a"))
	draw_rect(Rect2(0, gy, w, 2), Color("#1c1714"))
	# treasure chests by the walls
	_draw_chest(Vector2(roundf(w * 0.08), gy + 8))
	_draw_chest(Vector2(roundf(w * 0.92) - 14, gy + 8))
	# torches with flickering light
	for tx2 in [w * 0.16, w * 0.84, w * 0.36, w * 0.64]:
		_draw_torch(Vector2(roundf(tx2), gy - 44), tx2)
	# vignette
	for i in 6:
		var a := 0.07 * (6 - i)
		draw_rect(Rect2(0, 0, 3 + i * 3, h), Color(0, 0, 0, a * 0.5))
		draw_rect(Rect2(w - 3 - i * 3, 0, 3 + i * 3, h), Color(0, 0, 0, a * 0.5))

func _draw_torch(pos: Vector2, seed: float) -> void:
	var fl := sin(t * 11.0 + seed) * 0.5 + sin(t * 17.0 + seed * 2.0) * 0.5
	for i in 5:
		draw_circle(pos + Vector2(0, -3), 34.0 - i * 6.0 + fl * 2.0, Color(1.0, 0.55, 0.2, 0.05))
	draw_rect(Rect2(pos.x - 1, pos.y, 3, 9), Color("#5a3a22"))
	draw_rect(Rect2(pos.x - 3, pos.y, 7, 2), Color("#7a5a3a"))
	var fh := 6.0 + roundf(fl * 1.5)
	draw_rect(Rect2(pos.x - 2, pos.y - fh, 5, fh), Color("#e8591c"))
	draw_rect(Rect2(pos.x - 1, pos.y - fh + 2, 3, fh - 2), Color("#f2b03a"))
	draw_rect(Rect2(pos.x, pos.y - fh + 3, 1, fh - 4), Color("#fff3c0"))

func _draw_chest(pos: Vector2) -> void:
	draw_rect(Rect2(pos.x, pos.y + 3, 14, 8), Color("#6b4423"))
	draw_rect(Rect2(pos.x, pos.y, 14, 4), Color("#8a5a2e"))
	draw_rect(Rect2(pos.x, pos.y + 3, 14, 1), Color("#c89a3a"))
	draw_rect(Rect2(pos.x + 6, pos.y + 3, 2, 3), Color("#f2d03a"))
	draw_rect(Rect2(pos.x - 1, pos.y + 11, 16, 1), Color(0, 0, 0, 0.35))

# ---------------- loot beams ----------------
func show_beams(items: Array) -> void:
	beams = items
	beam_t = t
	Sfx.play("loot")

func _icon(path: String) -> Texture2D:
	if not icon_cache.has(path):
		icon_cache[path] = load(path)
	return icon_cache[path]

func _draw_beams(w: float, gy: float) -> void:
	if beams.is_empty():
		return
	var k := clampf((t - beam_t) / 0.5, 0.0, 1.0)
	for i in beams.size():
		var it: Dictionary = beams[i]
		var c := Data.rcol(it["rar"])
		var x := roundf(w * (0.5 + (i - (beams.size() - 1) / 2.0) * 0.2))
		var y := gy + 14.0
		var pulse := 0.8 + sin(t * 5.0 + i) * 0.2
		var top := y - (y + 10.0) * k
		var ws := [14.0, 9.0, 5.0, 2.0]
		var al := [0.12, 0.18, 0.3, 0.7]
		for j in 4:
			var bw: float = ws[j] * (0.6 + 0.4 * float(it["rar"]) / 4.0)
			draw_rect(Rect2(x - bw / 2.0, top, bw, y - top), Color(c.r, c.g, c.b, al[j] * pulse * k))
		draw_circle(Vector2(x, y), 9.0 * k, Color(c.r, c.g, c.b, 0.35 * pulse))
		for s2 in 3:
			var sy := y - fposmod(t * 30.0 + s2 * 23.0 + i * 11.0, 60.0)
			draw_rect(Rect2(x - 4 + s2 * 3, sy, 1, 1), Color(1, 1, 1, 0.8 * k))
		if k >= 1.0:
			var tx := _icon(Data.icon_path(it))
			draw_texture_rect(tx, Rect2(x - 8, y - 18 + roundf(sin(t * 3.0 + i) * 1.5), 16, 16), false)
