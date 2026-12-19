extends "res://scripts/skills_tutorial.gd"
## Moves lesson (Yahya, Dec 13): once tier I moves open (level 3) after the Skills lesson and a
## point is free, Sir Alden shows the Moves list under the talent web once: the two equipped
## slots, LEARN a move, EQUIP it, then BACK. Data.S["tut_moves"], skippable.

var eq0 := ""

static func should_run_moves(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--moves-lesson-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_moves", false)) or not bool(Data.S.get("tut_skills", false)):
		return false
	if Moves.champ() == "" and Moves.tree(String(Data.S["cls"])).is_empty():
		return false
	return false  # Yahya, Dec 19: the old skills page is merged into the commander page

func _dev_flag() -> String:
	return "--moves-lesson-shots"

func _skip() -> void:
	Data.S["tut_moves"] = true
	Data.save_game()
	_end()

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("New moves are open! Tap SKILLS to learn your first special attack.", false, "tab")
			else:
				_say("Tap SKILLS to come back to your moves.", false, "tab")
			started = true
		1:
			_say("Under the talent web are your MOVES. The two slots here become round buttons in battle.", true, "slots")
		2:
			spent0 = Meta.points_spent()
			if _find("learn") == null:
				_say("Tap LEARN on a move to spend a skill point on it.", true, "slots")
				return
			_say("Tap LEARN to spend a skill point on this move.", false, "learn")
		3:
			eq0 = str(Moves.equipped())
			if _find("equip") == null:
				_go(4)
				return
			_say("Now tap EQUIP to put it in a slot. Try it in your next duel!", false, "equip")
		4:
			Data.S["tut_moves"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Your move sits in a slot, ready for battle. Upgrade it as you level up. Tap BACK when you are done.", false, "back")
		5:
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step == 1:
		_go(2)
	elif step == 2:
		_go(3)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "skills":
				_go(1)
		1, 2, 3:
			if panel != "skills":
				_go(0)
			elif step == 2 and Meta.points_spent() > spent0:
				_go(3)
			elif step == 3 and str(Moves.equipped()) != eq0:
				_go(4)
		4:
			if panel != "skills":
				_go(5)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Skills" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"slots":
			return _find_ctrl(wb, func(c: Control): return c is PanelContainer and c.get_child_count() > 0 and c.get_child(0) is VBoxContainer and c.get_child(0).get_child_count() > 0 and c.get_child(0).get_child(0) is Label and (c.get_child(0).get_child(0) as Label).text == "EQUIPPED")
		"learn":
			return _find_button(wb, func(b: Button): return b.text == "LEARN" and not b.disabled)
		"equip":
			return _find_button(wb, func(b: Button): return b.text == "EQUIP" and not b.disabled)
		"back":
			return _find_button(wb, func(b: Button): return b.text == "BACK")
	return null
