extends "res://scripts/skills_tutorial.gd"
## Daily lesson (Yahya, Dec 13): after the Shop lesson, when no other lesson is on, Sir Alden
## shows the Daily window once: claim the login reward, the three daily quests and their
## bonus gem, then close. Data.S["tut_daily"], skippable.

static func should_run_daily(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--daily-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_daily", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 2

func _dev_flag() -> String:
	return "--daily-shots"

func _skip() -> void:
	Data.S["tut_daily"] = true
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
				_say("Gifts wait for you every day. Tap DAILY.", false, "tab")
			else:
				_say("Tap DAILY to come back to your gifts.", false, "tab")
			started = true
		1:
			if not Meta.login_ready():
				_say("Log in every day for a reward. Miss a day and the streak starts again.", true, "days")
				return
			_say("Log in every day for a reward, and it grows with your streak. Tap CLAIM to take today's!", false, "claim")
		2:
			_say("Three new quests come every day. Finish all three for a bonus rune!", true, "quests")
		3:
			_say("Tap the gold coin to close. See you tomorrow!", false, "close")
		4:
			Data.S["tut_daily"] = true
			Data.save_game()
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
			if panel == "quests":
				_go(1)
		1, 2:
			if panel != "quests":
				_go(0)
			elif step == 1 and not hint_lbl.visible and not Meta.login_ready():
				_go(2)
		3:
			if panel != "quests":
				_go(4)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Daily" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"claim":
			return _find_button(wb, func(b: Button): return b.text.begins_with("CLAIM DAY"))
		"days":
			return _find_ctrl(wb, func(c: Control): return c is HBoxContainer and c.get_child_count() >= 5 and c.get_parent() == wb)
		"quests":
			return _find_ctrl(wb, func(c: Control): return c is HBoxContainer and c.get_child_count() == 2 and c.get_child(0) is Label and (c.get_child(0) as Label).text.begins_with("Finish all three"))
		"close":
			return _find_ctrl(wb, func(c: Control): return c is TextureButton)
	return null
