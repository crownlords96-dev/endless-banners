extends "res://scripts/skills_tutorial.gd"
## Repair lesson (Yahya, Dec 13): the first time the equipped weapon is worn to half (weapon
## wear, Smith Repair and Smelt tabs), Sir Alden shows them once: open the Smith, the REPAIR
## tab, repair with materials and gold, the SMELT tab for materials, then LEAVE.
## Data.S["tut_repair"], skippable. Waits until the game has weapon wear (Data.dur).

const WORN := 50

var dur0 := 0

static func should_run_repair(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--repair-shots" in args:
		return Data.has_method("dur")
	if "--smoke" in args or "--shots" in args or Data.S == null or not Data.has_method("dur"):
		return false
	if bool(Data.S.get("tut_repair", false)) or not bool(Data.S.get("tut_smith", false)):
		return false
	var w = Data.S["eq"].get("weapon")
	return w is Dictionary and int(Data.call("dur", w)) <= WORN

func _dev_flag() -> String:
	return "--repair-shots"

func _skip() -> void:
	Data.S["tut_repair"] = true
	Data.save_game()
	_end()

func _weapon() -> Dictionary:
	var w = Data.S["eq"].get("weapon")
	return w if w is Dictionary else {}

func _dur() -> int:
	return int(Data.call("dur", _weapon()))

func _tab() -> String:
	return String(main.get("smith_tab"))

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("Your weapon is wearing down from all those duels! Tap SMITH.", false, "smith")
			else:
				_say("Tap SMITH to come back to the forge.", false, "smith")
			started = true
		1:
			if _tab() == "repair":
				_go(2)
				return
			_say("Tap the REPAIR tab.", false, "tab_repair")
		2:
			dur0 = _dur()
			if _find("repair") == null:
				_say("Every duel wears your weapon. At 0 it gets weaker, but it is never lost. Repairs take materials: win duels and beat bosses for stone, wood, iron and silver.", true, "mats")
				return
			_say("Every duel wears your weapon. At 0 it gets weaker, but it is never lost. Tap REPAIR to fix it with materials and gold.", false, "repair")
		3:
			if _find("tab_smelt") == null:
				_go(5)
				return
			_say("Short on materials? Tap the SMELT tab.", false, "tab_smelt")
		4:
			_say("Melt down gear you don't need here, and it turns into materials for repairs.", true, "smelt")
		5:
			Data.S["tut_repair"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Keep your blade sharp, champion! Tap LEAVE.", false, "leave")
		6:
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step == 2:
		_go(3)
	elif step == 4:
		_go(5)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "smith":
				_go(1)
		1, 2, 3, 4:
			if panel != "smith":
				_go(0)
			elif step == 1 and _tab() == "repair":
				_go(2)
			elif step == 2 and _dur() > dur0:
				_go(3)
			elif step == 3 and _tab() == "smelt":
				_go(4)
		5:
			if panel != "smith":
				_go(6)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"smith":
			return _find_button(main, func(b: Button): return b.text == "Smith" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"tab_repair":
			return _find_button(wb, func(b: Button): return b.text == "REPAIR" and b.icon != null)
		"tab_smelt":
			return _find_button(wb, func(b: Button): return b.text == "SMELT" and b.icon != null)
		"repair":
			return _find_button(wb, func(b: Button): return b.text.begins_with("REPAIR ·") and not b.disabled)
		"mats":
			return _find_button(wb, func(b: Button): return b.text.begins_with("REPAIR ·"))
		"smelt":
			var sb := _find_button(wb, func(b: Button): return b.text.begins_with("SMELT ALL"))
			if sb != null:
				return sb
			sb = _find_button(wb, func(b: Button): return b.text == "SMELT" and b.icon == null)
			if sb != null:
				return sb
			# the first spare item in the bag
			return _find_button(wb, func(b: Button): return b.tooltip_text != "" and b.custom_minimum_size == Vector2(58, 58))
		"leave":
			return _find_button(wb, func(b: Button): return b.text == "LEAVE")
	return null
